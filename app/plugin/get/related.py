from altfe.interface.root import interRoot


@interRoot.bind("api/picsive/get/related/", "PLUGIN")
class getRelated(interRoot):
    def run(self, cmd):
        try:
            args = self.STATIC.arg.getArgs(
                "related", ["workID", "&totalPage=1", "&groupIndex=0"]
            )
        except:
            return {"code": 0, "msg": "missing parameters"}

        return {
            "code": 1,
            "msg": {
                "way": "get",
                "args": args,
                "rst": self.gank(args["ops"].copy(), args["fun"].copy()),
            },
        }

    def gank(self, opsArg, funArg):
        status_arg = []
        r = []

        grpIdx = int(opsArg["groupIndex"])
        ttlPage = int(opsArg["totalPage"])

        for p in range(grpIdx * ttlPage, (grpIdx + 1) * ttlPage):
            status_arg.append({"work_id": funArg["workID"], "offset": p * 30})

        for x in self.CORE.biu.pool_srh.map(self.__thread_gank, status_arg):
            r += x

        self.CORE.biu.app_works_purer(r)
        return {"api": "app", "data": r}

    def __thread_gank(self, kw):
        try:
            data = self.CORE.biu.api.illust_related(kw["work_id"], offset=kw["offset"])
            return data.get("illusts", [])
        except Exception as e:
            self.STATIC.localMsger.error(e)
        return []

