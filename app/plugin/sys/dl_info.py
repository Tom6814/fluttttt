from altfe.interface.root import interRoot


@interRoot.bind("api/picsive/get/dl_info/", "PLUGIN")
class getDlInfo(interRoot):
    def run(self, cmd):
        try:
            args = self.STATIC.arg.getArgs("dl_info", ["key=__all__"])
        except Exception:
            return {"code": 0, "msg": "missing parameters"}

        key = str(args["fun"]["key"])
        if key != "__all__" and key not in self.CORE.dl.tasks:
            return {"code": 0, "msg": "unknown parameters"}

        info = self.CORE.dl.info(key)
        status = self.CORE.dl.status(key)

        return {
            "code": 1,
            "msg": {
                "way": "get",
                "args": args,
                "rst": {"info": info, "status": status},
            },
        }

