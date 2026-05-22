from altfe.interface.root import interRoot


@interRoot.bind("ready_guard", "PRE")
class preReadyGuard(interRoot):
    def __init__(self):
        self._allow_prefixes = (
            "api/picsive/get/language/",
            "api/picsive/get/outdated/",
            "api/picsive/get/status/",
            "api/picsive/sys/state/",
            "api/picsive/sys/setup/",
            "api/picsive/sys/config/",
            "api/picsive/do/update_token/",
        )

    def run(self, rCMD):
        for p in self._allow_prefixes:
            if rCMD[: len(p)] == p:
                return True
        try:
            return bool(self.CORE.biu.is_ready())
        except Exception:
            return True
