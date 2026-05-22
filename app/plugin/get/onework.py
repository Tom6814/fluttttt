from altfe.interface.root import interRoot
import time

_CACHE = {}
_CACHE_ORDER = []
_CACHE_TTL = 300
_CACHE_MAX = 200


@interRoot.bind("api/picsive/get/onework/", "PLUGIN")
class getRank(interRoot):
    def __init__(self):
        self.code = 1

    def run(self, cmd):
        try:
            args = self.STATIC.arg.getArgs(
                "oneWork", ["workID", "&totalPage=all", "&groupIndex=all"])
        except:
            return {"code": 0, "msg": "missing parameters"}

        return {
            "code": self.code,
            "msg": {
                "way": "get",
                "args": args,
                "rst": self.one(args["ops"].copy(), args["fun"].copy()),
            },
        }

    def one(self, opsArg, funArg):
        work_id = str(funArg["workID"])
        now = time.time()
        hit = _CACHE.get(work_id)
        if hit is not None:
            ts, val = hit
            if now - ts < _CACHE_TTL:
                return val
            _CACHE.pop(work_id, None)
        try:
            r = self.CORE.biu.api.illust_detail(work_id)
        except Exception as e:
            self.STATIC.localMsger.error(e)
            self.code = 0
            return "error"

        if "illust" not in r:
            self.code = 0
            return "error"
        r = [r["illust"]]

        self.CORE.biu.app_works_purer(r)

        if len(r[0]["all"]["meta_pages"]) > 0:
            num = len(r[0]["all"]["meta_pages"])
            for i in range(1, num):
                r += [r[0].copy()]
                del r[i]['image_urls']
                r[i]['image_urls'] = {}
                r[i]["image_urls"]["small"] = r[i]["all"]["meta_pages"][i]["image_urls"][
                    "square_medium"
                ]
                r[i]["image_urls"]["medium"] = r[i]["all"]["meta_pages"][i]["image_urls"][
                    "medium"
                ]
                r[i]["image_urls"]["large"] = r[i]["all"]["meta_pages"][i]["image_urls"][
                    "large"
                ]
                r[i]['title'] = '~' + str(i)

        val = {"api": "app", "data": r}
        _CACHE[work_id] = (now, val)
        _CACHE_ORDER.append(work_id)
        if len(_CACHE_ORDER) > _CACHE_MAX:
            old = _CACHE_ORDER.pop(0)
            if old != work_id:
                _CACHE.pop(old, None)
        return val
