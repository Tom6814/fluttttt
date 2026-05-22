import json
import os
import re
import time
import uuid
from datetime import datetime, timedelta, timezone

from altfe.interface.root import interRoot


@interRoot.bind("api/picsive/do/dl_batch/", "PLUGIN")
class DoDownloadBatch(interRoot):
    def __init__(self):
        self.code = 1

    def run(self, cmd):
        try:
            args = self.STATIC.arg.getArgs("dlBatch", ["kt", "items"], "POST")
        except:
            return {"code": 0, "msg": "missing parameters"}

        return {
            "code": self.code,
            "msg": {
                "way": "do",
                "args": args,
                "rst": self.dl_batch(args["ops"], args["fun"].copy()),
            },
        }

    def dl_batch(self, opsArg, funArg):
        kt = funArg["kt"]
        try:
            items = json.loads(funArg["items"])
        except Exception:
            self.code = 0
            return "bad items"
        if type(items) is not list:
            self.code = 0
            return "bad items"

        queued = 0
        failed = 0
        results = []

        for raw in items:
            try:
                illust = None
                if type(raw) is str or type(raw) is int:
                    illust = self.__fetch_illust(str(raw))
                elif type(raw) is dict:
                    if "all" in raw and type(raw["all"]) is dict:
                        illust = raw["all"]
                    else:
                        illust = raw
                    if self.__need_fetch(illust):
                        illust = self.__fetch_illust(str(illust.get("id", "")))
                else:
                    failed += 1
                    continue

                if not illust:
                    failed += 1
                    continue

                key = str(illust["id"])
                if key in self.CORE.dl.tasks:
                    key = f"{key}-{uuid.uuid4().hex[:4]}"
                status = self.__build_status(kt, illust, key)
                if not status:
                    failed += 1
                    continue

                self.CORE.dl.add(key, status)
                queued += 1
                results.append({"id": illust["id"], "key": key, "status": "queued"})
            except Exception:
                failed += 1

        return {"queued": queued, "failed": failed, "results": results}

    def __need_fetch(self, r):
        if "type" not in r:
            return True
        if r["type"] == "ugoira":
            return True
        if "meta_single_page" in r and type(r["meta_single_page"]) is dict:
            if r["meta_single_page"].get("original_image_url"):
                return False
        if "meta_pages" in r and type(r["meta_pages"]) is list and len(r["meta_pages"]) > 0:
            mp = r["meta_pages"][0]
            if type(mp) is dict and "image_urls" in mp and type(mp["image_urls"]) is dict:
                if mp["image_urls"].get("original"):
                    return False
        return True

    def __fetch_illust(self, work_id):
        if not work_id:
            return None
        r = self.CORE.biu.api.illust_detail(work_id)
        if "illust" not in r:
            return None
        return r["illust"]

    def __build_status(self, kt, r, group_key):
        if r["type"] != "illust" and r["type"] != "manga" and r["type"] != "ugoira":
            return False

        is_single = len(r.get("meta_pages", [])) == 0

        root_uri = (
            self.CORE.biu.sets["biu"]["download"]["saveURI"]
            .replace("{ROOTPATH}", self.getENV("rootPath"))
            .replace("{HOMEPATH}", os.path.expanduser("~") + "/")
            .replace("{KT}", self.pure_name(kt))
        )
        root_uri = self.format_name(root_uri, r)
        if root_uri[-1] != "/":
            root_uri = root_uri + "/"

        image_save_name = self.pure_name(
            self.format_name(self.CORE.biu.sets["biu"]["download"]["saveFileName"], r)
        )
        if (
            not self.CORE.biu.sets["biu"]["download"]["deterPaths"]
            and "{work_id}" not in self.CORE.biu.sets["biu"]["download"]["saveFileName"]
        ):
            image_save_name = f"{image_save_name}_{r['id']}"

        status = []
        if r["type"] != "ugoira" and is_single:
            url = r["meta_single_page"]["original_image_url"]
            suf = url.split("?")[0].split(".")[-1]
            name2 = image_save_name
            if not self.CORE.biu.sets["biu"]["download"]["deterPaths"]:
                name2 = self._unique_file_name(root_uri, name2, f".{suf}")
            status.append(
                self.get_download_args(
                    url, folder=root_uri, name=name2, suf=f".{suf}", file_type="file"
                )
            )
        elif r["type"] != "ugoira" and not is_single:
            extra = ""
            file_type = "file"
            url_hash = None
            cache_name = None
            urls = [x["image_urls"]["original"] for x in r["meta_pages"]]
            if self.CORE.biu.sets["biu"]["download"]["autoArchive"]:
                if self.CORE.biu.sets["biu"]["download"]["deterPaths"]:
                    extra = image_save_name + "/"
                else:
                    extra = self._unique_folder_name(root_uri, image_save_name) + "/"
                file_type = "folder"
                url_hash = self.STATIC.file.md5(StringList=urls)
                cache_name = uuid.uuid1().hex
            for index in range(len(urls)):
                image_url = urls[index]
                suf = image_url.split("?")[0].split(".")[-1]
                sign = "-1"
                if self.CORE.biu.sets["biu"]["download"]["autoArchive"]:
                    sign = group_key if (index + 1 == len(r["meta_pages"])) else "%not_last%"
                name2 = f"{image_save_name}_{str(index+1).zfill(len(str(len(urls))))}"
                if (
                    not self.CORE.biu.sets["biu"]["download"]["deterPaths"]
                    and not self.CORE.biu.sets["biu"]["download"]["autoArchive"]
                ):
                    name2 = self._unique_file_name(root_uri, name2, f".{suf}")
                status.append(
                    self.get_download_args(
                        image_url,
                        folder=f"{root_uri}{extra}",
                        name=name2,
                        suf=f".{suf}",
                        file_type=file_type,
                        sign=sign,
                        url_hash=url_hash,
                        cache_name=cache_name,
                    )
                )
        else:
            zip_url, r_ = self.get_ugoira_download_url(r["id"])
            folder = f"{root_uri}{image_save_name}/"
            if not self.CORE.biu.sets["biu"]["download"]["deterPaths"]:
                folder = f"{root_uri}{self._unique_folder_name(root_uri, image_save_name)}/"
            temp = self.get_download_args(
                zip_url,
                folder=folder,
                name="ugoira",
                suf=".zip",
                file_type="folder",
                sign=group_key,
                callback=self.__callback_convert_ugoira,
            )
            temp["dlArgs"]["@ugoira"] = {"r": r_, "name": image_save_name}
            status.append(temp)
        return status

    def format_name(self, name, data):
        time_zone_local = time.strftime("%z")
        try:
            image_time_local = datetime.strptime(data["create_date"], "%Y-%m-%dT%H:%M:%S%z").astimezone(
                timezone(timedelta(hours=int(time_zone_local[1:3]), minutes=int(time_zone_local[3:5])))
            )
            image_time_local_str = image_time_local.strftime("%Y-%m-%d")
        except:
            image_time_local_str = "unknown"
        now_time_local_str = time.strftime("%Y-%m-%d", time.localtime())
        return (
            name.replace("{title}", self.pure_name(data["title"]))
            .replace("{work_id}", self.pure_name(data["id"]))
            .replace("{user_name}", self.pure_name(data["user"]["name"]))
            .replace("{user_id}", self.pure_name(data["user"]["id"]))
            .replace("{type}", self.pure_name(data["type"]))
            .replace("{date_image}", image_time_local_str)
            .replace("{date_today}", now_time_local_str)
        )

    def get_ugoira_download_url(self, id_):
        try:
            r = self.CORE.biu.api.ugoira_metadata(id_)
            r = r["ugoira_metadata"]
        except:
            return False
        url = r["zip_urls"]["medium"].replace("600x600", "1920x1080")
        return url, r

    def get_download_args(
        self,
        url,
        folder,
        name,
        suf="",
        sign="-1",
        callback=None,
        file_type="file",
        url_hash=None,
        cache_name=None,
    ):
        folder = folder.replace("\\\\", "/").replace("\\", "/").replace("//", "/")
        r = {
            "url": url.replace("https://i.pximg.net", self.CORE.biu.pximgURL),
            "folder": folder,
            "name": name + suf,
            "dlArgs": {
                "_headers": {"referer": "https://app-api.pixiv.net/", "user-agent": "Picsive Client"},
                "@requests": {"proxies": {"https": self.CORE.biu.proxy}},
                "@aria2": {
                    "referer": "https://app-api.pixiv.net/",
                    "user-agent": "Picsive Client",
                    "all-proxy": self.CORE.biu.proxy,
                },
                "@others": {"groupSign": sign},
            },
            "callback": [self.__callback_check],
        }
        if callback is not None:
            r["callback"].append(callback)
        if self.CORE.biu.sets["biu"]["download"]["deterPaths"]:
            if url_hash is None:
                url_hash = self.STATIC.file.md5(StringList=[url])
            cache_name = (uuid.uuid1().hex if cache_name is None else cache_name) + ".part"
            name_extra = url_hash[7:12]
            name_extra2 = f"{url_hash[7:12]}_{str(int(time.time()))}"
            deter_paths = {"type": file_type}
            if file_type == "folder":
                r.update({"folder": "/".join(folder[:-1].split("/")[:-1]) + "/" + cache_name + "/"})
                deter_paths.update(
                    {
                        "ori": r["folder"],
                        "dst": folder,
                        "maybe": f"{folder[:-1]}_{name_extra}/",
                        "impossible": f"{folder[:-1]}_{name_extra2}/",
                    }
                )
            else:
                r.update({"name": cache_name})
                deter_paths.update(
                    {
                        "ori": f"{folder}{r['name']}",
                        "dst": f"{folder}{name}{suf}",
                        "maybe": f"{folder}{name}_{name_extra}{suf}",
                        "impossible": f"{folder}{name}_{name_extra2}{suf}",
                    }
                )
            r["dlArgs"].update({"@deterPaths": deter_paths})
            r["callback"].append(self.__callback_deter)
        return r

    def __callback_check(self, this):
        if self.CORE.dl.modName == "aria2":
            return None
        group_sign = this._dlArgs["@others"]["groupSign"]
        if group_sign == "%not_last%":
            return True
        elif group_sign == "-1":
            if this.status(self.CORE.dl.mod.CODE_BAD):
                self.STATIC.file.rm(this._dlSaveUri)
        else:
            status_arr = ["running"]
            while "running" in status_arr:
                status_arr = self.CORE.dl.status(group_sign)
                time.sleep(0.5)
            if "failed" in status_arr:
                this.status(self.CORE.dl.mod.CODE_BAD, True)
                self.STATIC.file.clearDIR(this._dlSaveDir, nothing=True)
        return True

    def __callback_deter(self, this):
        if not this.status(self.CORE.dl.mod.CODE_GOOD_SUCCESS):
            return None
        if not this._dlSaveUri or (".zip" not in this._dlSaveName and not os.path.exists(this._dlSaveUri)):
            return False
        group_sign = this._dlArgs["@others"]["groupSign"]
        if group_sign == "%not_last%":
            return True
        func_md5 = self.STATIC.file.md5
        func_remove = self.STATIC.file.rm
        if this._dlArgs["@deterPaths"]["type"] == "folder":
            func_md5 = self.STATIC.file.folderMD5
            func_remove = lambda path: self.STATIC.file.clearDIR(path, nothing=True)
        md5_ori = func_md5(this._dlArgs["@deterPaths"]["ori"])
        md5_dst = func_md5(this._dlArgs["@deterPaths"]["dst"])
        if md5_dst is None:
            return self.STATIC.file.rename(this._dlArgs["@deterPaths"]["ori"], this._dlArgs["@deterPaths"]["dst"])
        dst = this._dlArgs["@deterPaths"]["maybe"]
        if func_md5(dst) is not None:
            dst = this._dlArgs["@deterPaths"]["impossible"]
            if func_md5(dst) is not None:
                salt = uuid.uuid4().hex[:8]
                if this._dlArgs["@deterPaths"]["type"] == "folder":
                    dst = f"{dst[:-1]}_{salt}/"
                else:
                    ext = os.path.splitext(dst)[1]
                    base = dst[:-len(ext)] if ext else dst
                    dst = f"{base}_{salt}{ext}"
        return self.STATIC.file.rename(this._dlArgs["@deterPaths"]["ori"], dst)

    def __callback_convert_ugoira(self, this):
        if not this.status(self.CORE.dl.mod.CODE_GOOD_SUCCESS):
            return None
        if not this._dlSaveUri or not os.path.exists(this._dlSaveUri):
            return False
        frames = this._dlArgs["@ugoira"]["r"]["frames"]
        pl = []
        dl = []
        for x in frames:
            pl.append(os.path.join(this._dlSaveDir, "./data", x["file"]))
            dl.append(x["delay"])
        self.STATIC.file.unzip(os.path.join(this._dlSaveDir, "./data"), os.path.join(this._dlSaveDir, "ugoira.zip"))
        self.STATIC.file.rm(os.path.join(this._dlSaveDir, "ugoira.zip"))
        name = os.path.join(this._dlSaveDir, this._dlArgs["@ugoira"]["name"])
        if self.CORE.biu.sets["biu"]["download"]["whatsUgoira"] == "gif":
            self.STATIC.file.cov2gif(name + ".gif", pl, dl)
        else:
            self.STATIC.file.cov2webp(name + ".webp", pl, dl)
        return True

    @staticmethod
    def pure_name(name, dest="_"):
        return re.sub(r'[/\\:*?"<>|]', dest, str(name))

    def _unique_file_name(self, folder, name, suf):
        base = name
        ext = suf
        candidate = f"{base}{ext}"
        if not os.path.exists(f"{folder}{candidate}"):
            return base
        for i in range(1, 10000):
            cand = f"{base}_{i}{ext}"
            if not os.path.exists(f"{folder}{cand}"):
                return f"{base}_{i}"
        return f"{base}_{int(time.time())}"

    def _unique_folder_name(self, root_uri, base_name):
        if not os.path.exists(f"{root_uri}{base_name}/"):
            return base_name
        for i in range(1, 10000):
            cand = f"{base_name}_{i}"
            if not os.path.exists(f"{root_uri}{cand}/"):
                return cand
        return f"{base_name}_{int(time.time())}"
