import json

from flask import request

from altfe.interface.root import interRoot
from app.lib.ins.conf.wrapper import ConfigWrapper


def _is_loopback(addr: str | None) -> bool:
    addr = (addr or "").strip()
    return addr in ("127.0.0.1", "::1")


def _get_admin_password(merged: dict) -> str:
    try:
        return str(merged["sys"].get("adminPassword", "") or "")
    except Exception:
        return ""


def _allow_write(merged: dict) -> bool:
    if _is_loopback(getattr(request, "remote_addr", None)):
        return True
    pwd = _get_admin_password(merged)
    if pwd == "":
        return False
    got = (request.form.get("password") or request.args.get("password") or "").strip()
    return got != "" and got == pwd


@interRoot.bind("api/picsive/sys/config/get/", "PLUGIN")
class sysConfigGet(interRoot):
    def run(self, cmd):
        merged = self.INS.conf.dict("biu_default", reload=True)
        custom_path = self.getENV("rootPath") + "config.yml"
        custom = self.loadConfig(custom_path, default={}) or {}
        return {
            "code": 1,
            "msg": {
                "merged": merged,
                "custom": custom,
                "custom_path": custom_path,
            },
        }


@interRoot.bind("api/picsive/sys/config/set/", "PLUGIN")
class sysConfigSet(interRoot):
    def run(self, cmd):
        merged = self.INS.conf.dict("biu_default", reload=True)
        if not _allow_write(merged):
            return {"code": 403, "msg": "forbidden"}

        try:
            args = self.STATIC.arg.getArgs("sys_config_set", ["data"], way="POST")
        except Exception:
            return {"code": 0, "msg": "missing parameters"}

        raw = str(args["fun"]["data"] or "")
        try:
            updates = json.loads(raw)
            if type(updates) is not dict:
                raise Exception()
        except Exception:
            return {"code": 0, "msg": "invalid data"}

        allow_keys = set(
            [
                "sys.host",
                "sys.debug",
                "sys.apiRoute",
                "sys.proxy",
                "sys.language",
                "sys.theme",
                "sys.autoOpen",
                "sys.adminPassword",
                "biu.search.maxThreads",
                "biu.search.loadCacheFirst",
                "biu.search.maxCacheSizeMiB",
                "biu.download.mode",
                "biu.download.aria2Host",
                "biu.download.aria2Secret",
                "biu.download.deterPaths",
                "biu.download.maxDownloading",
                "biu.download.saveURI",
                "biu.download.saveFileName",
                "biu.download.autoArchive",
                "biu.download.whatsUgoira",
                "biu.download.imageHost",
                "secret.key.apiSauceNAO",
            ]
        )

        invalid = []
        custom_path = self.getENV("rootPath") + "config.yml"
        custom = self.loadConfig(custom_path, default={}) or {}

        for k, v in updates.items():
            k = str(k or "").strip()
            if k == "" or k not in allow_keys:
                invalid.append(k)
                continue
            if v is None:
                if k in custom:
                    del custom[k]
                continue
            custom[k] = ConfigWrapper.literal_eval(str(v))

        if len(invalid) > 0:
            return {"code": 0, "msg": {"invalid_keys": invalid}}

        ok = self.STATIC.file.aout(custom_path, custom, dRename=False)
        if not ok:
            return {"code": 0, "msg": "save failed"}

        self.INS.conf.load_config()
        try:
            self.CORE.biu.sets = self.INS.conf.dict("biu_default", reload=True)
        except Exception:
            pass
        try:
            self.CORE.dl.sets = self.INS.conf.dict("biu_default", reload=True)
            self.CORE.dl.auto()
        except Exception:
            pass

        need_restart = []
        if "sys.host" in updates or "sys.debug" in updates:
            need_restart.append("sys.host/sys.debug")

        return {
            "code": 1,
            "msg": {"saved": True, "need_restart": need_restart, "custom_path": custom_path},
        }
