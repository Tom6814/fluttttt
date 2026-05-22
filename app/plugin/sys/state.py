from altfe.interface.root import interRoot


@interRoot.bind("api/picsive/sys/state/", "PLUGIN")
class sysState(interRoot):
    def run(self, cmd):
        token_path = self.getENV("rootPath") + "usr/.token"
        token = self.STATIC.file.ain(token_path)
        state = {}
        try:
            state = self.CORE.biu.get_state()
        except Exception:
            state = {"ready": False, "stage": "unknown", "error": "no core"}
        return {
            "code": 1,
            "msg": {
                "ready": bool(state.get("ready")),
                "stage": state.get("stage", ""),
                "error": state.get("error", ""),
                "proxy": state.get("proxy", ""),
                "api_route": state.get("api_route", ""),
                "user_id": state.get("user_id", ""),
                "token_exists": bool(token),
            },
        }
