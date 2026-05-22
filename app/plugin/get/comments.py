from altfe.interface.root import interRoot


@interRoot.bind("api/picsive/get/comments/", "PLUGIN")
class getComments(interRoot):
    def run(self, cmd):
        try:
            args = self.STATIC.arg.getArgs(
                "comments", ["workID", "&include_total_comments=1"]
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
        try:
            data = self.CORE.biu.api.illust_comments(
                funArg["workID"], include_total_comments=opsArg["include_total_comments"]
            )
            return {"api": "app", "data": data.get("comments", [])}
        except Exception as e:
            self.STATIC.localMsger.error(e)
            return {"api": "app", "data": []}

