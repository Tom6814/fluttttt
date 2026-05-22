import sys
from urllib.request import urlopen


def main():
    if len(sys.argv) < 2:
        print("usage: python tools/ping_server.py <url>")
        return 2
    url = sys.argv[1]
    with urlopen(url, timeout=3) as r:
        data = r.read(400)
        print(r.status)
        print(data.decode("utf-8", errors="replace"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
