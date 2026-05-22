import time
from secrets import token_urlsafe
from urllib.parse import parse_qs, urlparse, urlencode

from flask import request

from altfe.interface.root import interRoot
from app.lib.common.login_helper.token import LOGIN_URL

_SESSIONS = {}


def _extract_code(raw: str) -> str:
    raw = (raw or "").strip()
    if raw == "":
        return ""
    if "code=" not in raw:
        return raw
    try:
        q = urlparse(raw).query
        qs = parse_qs(q)
        code = qs.get("code", [""])[0]
        return (code or "").strip()
    except Exception:
        return ""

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


@interRoot.bind("api/picsive/sys/setup/network_check/", "PLUGIN")
class setupNetworkCheck(interRoot):
    def run(self, cmd):
        proxy = ""
        try:
            args = self.STATIC.arg.getArgs("setup_network", ["&proxy=auto"])
            proxy = str(args["ops"]["proxy"] or "").strip()
        except Exception:
            proxy = "auto"

        sys_proxy = self.STATIC.util.get_system_proxy()
        used_proxy = ""
        ok = False

        if proxy in ("auto", ""):
            if sys_proxy and self.COMMON.loginHelper._test_pixiv_connection(proxy=sys_proxy):
                ok = True
                used_proxy = sys_proxy
            elif self.COMMON.loginHelper._test_pixiv_connection(proxy=""):
                ok = True
                used_proxy = ""
            else:
                ok = False
                used_proxy = sys_proxy or ""
        elif proxy == "no":
            ok = self.COMMON.loginHelper._test_pixiv_connection(proxy="")
            used_proxy = ""
        else:
            ok = self.COMMON.loginHelper._test_pixiv_connection(proxy=proxy)
            used_proxy = proxy

        return {
            "code": 1,
            "msg": {
                "ok": bool(ok),
                "system_proxy": sys_proxy or "",
                "used_proxy": used_proxy or "",
            },
        }


@interRoot.bind("api/picsive/sys/setup/login_begin/", "PLUGIN")
class setupLoginBegin(interRoot):
    def run(self, cmd):
        merged = self.INS.conf.dict("biu_default", reload=True)
        if not _allow_write(merged):
            return {"code": 403, "msg": "forbidden"}

        helper = self.COMMON.loginHelper()
        network_ok = helper.check_network(is_no_proxy=False, is_silent=True)

        session_id = token_urlsafe(18)
        _SESSIONS[session_id] = {
            "created_at": time.time(),
            "token_getter": helper.token_getter,
            "proxy": helper.get_proxy(),
            "auth_host": helper.auth_token_url,
        }

        login_url = "%s?%s" % (
            LOGIN_URL,
            urlencode(helper.token_getter.login_params),
        )

        return {
            "code": 1,
            "msg": {
                "session_id": session_id,
                "login_url": login_url,
                "network_ok": bool(network_ok),
                "proxy": helper.get_proxy(),
            },
        }


@interRoot.bind("api/picsive/sys/setup/login_finish/", "PLUGIN")
class setupLoginFinish(interRoot):
    def run(self, cmd):
        merged = self.INS.conf.dict("biu_default", reload=True)
        if not _allow_write(merged):
            return {"code": 403, "msg": "forbidden"}

        try:
            args = self.STATIC.arg.getArgs("setup_login_finish", ["session_id", "code"], way="POST")
        except Exception:
            return {"code": 0, "msg": "missing parameters"}

        session_id = str(args["fun"]["session_id"] or "").strip()
        raw_code = str(args["fun"]["code"] or "")
        code = _extract_code(raw_code)

        if session_id == "" or session_id not in _SESSIONS:
            return {"code": 0, "msg": "session expired"}
        if code == "":
            return {"code": 0, "msg": "invalid code"}

        session = _SESSIONS.pop(session_id)
        token_getter = session["token_getter"]
        token_getter.code = code

        proxy = session.get("proxy", "")
        kw = (
            {"proxies": {"http": proxy, "https": proxy}}
            if proxy
            else {}
        )

        try:
            access, refresh, user_id = token_getter.login(
                host=session.get("auth_host", ""), kw=kw, newCode=False
            )
            self.CORE.biu.web_login(
                refresh_token=refresh,
                access_token=access,
                user_id=str(user_id),
                proxy=proxy,
            )
            return {"code": 1, "msg": {"ready": True, "user_id": str(user_id)}}
        except Exception as e:
            return {"code": 0, "msg": str(e) or "login failed"}


@interRoot.bind("api/picsive/sys/setup/token_clear/", "PLUGIN")
class setupTokenClear(interRoot):
    def run(self, cmd):
        merged = self.INS.conf.dict("biu_default", reload=True)
        if not _allow_write(merged):
            return {"code": 403, "msg": "forbidden"}

        token_path = self.getENV("rootPath") + "usr/.token"
        self.STATIC.file.rm(token_path)
        try:
            self.CORE.biu.web_logout()
        except Exception:
            pass
        return {"code": 1, "msg": True}
