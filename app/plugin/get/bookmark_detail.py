from altfe.interface.root import interRoot


@interRoot.bind("api/picsive/get/bookmark_detail/", "PLUGIN")
class getBookmarkDetail(interRoot):
    def run(self, cmd):
        try:
            args = self.STATIC.arg.getArgs("bookmark_detail", ["workID"])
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
        try:
            data = self.CORE.biu.api.illust_bookmark_detail(funArg["workID"])
            return {"api": "app", "data": data}
        except Exception as e:
            self.STATIC.localMsger.error(e)
            return {"api": "app", "data": {}}

