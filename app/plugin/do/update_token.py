from altfe.interface.root import interRoot


@interRoot.bind("api/picsive/do/update_token/", "PLUGIN")
class doUpdateToken(interRoot):
    def run(self, cmd):
        ok = False
        err = ""
        if getattr(self.CORE.biu, "api", None) is None:
            return {"code": 0, "msg": {"updated": False, "error": "not logged in"}}
        try:
            ok = bool(self.CORE.biu.update_token())
        except Exception as e:
            err = str(e) or "error"
        return {"code": 1 if err == "" else 0, "msg": {"updated": ok, "error": err}}
