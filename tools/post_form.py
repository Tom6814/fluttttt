import json
import sys
from urllib.parse import urlencode
from urllib.request import Request, urlopen


def main():
    if len(sys.argv) < 3:
        print("usage: python tools/post_form.py <url> <json-body|k=v ...>")
        return 2
    url = sys.argv[1]
    body = {}
    raw = sys.argv[2]
    if raw.lstrip().startswith("{"):
        body_json = " ".join(sys.argv[2:])
        for _ in range(6):
            if len(body_json) >= 2 and (
                (body_json[0] == "'" and body_json[-1] == "'")
                or (body_json[0] == '"' and body_json[-1] == '"')
            ):
                body_json = body_json[1:-1]
            else:
                break
        try:
            obj = json.loads(body_json)
            if type(obj) is not dict:
                raise ValueError()
            body = {k: str(v) for k, v in obj.items()}
        except Exception:
            print("invalid json-body, expected object")
            return 2
    else:
        for item in sys.argv[2:]:
            if "=" not in item:
                print("invalid form item, expected k=v")
                return 2
            k, v = item.split("=", 1)
            body[k] = v
    data = urlencode(body).encode("utf-8")
    req = Request(url, data=data, method="POST")
    req.add_header("Content-Type", "application/x-www-form-urlencoded")
    with urlopen(req, timeout=5) as r:
        text = r.read(800).decode("utf-8", errors="replace")
        print(r.status)
        print(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
