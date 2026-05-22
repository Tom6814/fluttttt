import logging
import os
import sys
import traceback
import webbrowser

from flask import Flask, jsonify, render_template, request, Response
import requests

from altfe import bridge, handle
from altfe.interface.root import classRoot

rootPath = os.path.split(os.path.realpath(sys.argv[0]))[0] + "/"
rootPathFrozen = sys._MEIPASS + "/" if getattr(sys, "frozen", False) else rootPath

app = Flask(
    __name__,
    template_folder=rootPath + "usr/templates",
    static_folder=rootPath + "usr/static",
)


@app.after_request
def add_cors_headers(response):
    response.headers['Access-Control-Allow-Origin'] = '*'
    response.headers['Access-Control-Allow-Methods'] = 'GET, POST, OPTIONS, PUT, DELETE'
    response.headers['Access-Control-Allow-Headers'] = 'Content-Type, Authorization'
    return response


# 路由
@app.route("/")
def home():
    return render_template("%s/index.html" % (SETS["sys"]["theme"]))


@app.route("/api/picsive/proxy/image/", methods=["GET", "OPTIONS"])
def proxy_image():
    if request.method == "OPTIONS":
        return Response()
    url = request.args.get("url")
    if not url:
        return "Missing URL", 400

    headers = {
        "Referer": "https://app-api.pixiv.net/",
        "User-Agent": "PixivIOSApp/7.13.3 (iOS 14.6; iPhone13,2)",
    }

    try:
        biu = classRoot.osGet("LIB_CORE", "biu")
        host = getattr(biu, "pximgURL", "") if biu else ""
        if host and host != "https://i.pximg.net":
            url = url.replace("https://i.pximg.net", host)
            
        proxy = getattr(biu, "proxy", "") if biu else ""
        proxies = {"http": proxy, "https": proxy} if proxy else None
        
        r = requests.get(url, headers=headers, proxies=proxies, stream=True, timeout=10)
        return Response(r.iter_content(chunk_size=1024), content_type=r.headers.get("content-type"))
    except Exception as e:
        return str(e), 500


@app.route("/<path:path>", methods=["GET", "POST", "OPTIONS"])
def api(path):
    if request.method == "OPTIONS":
        return Response()
    return jsonify(handle.handleRoute.do(path))


if __name__ == "__main__":
    # Altfe 框架初始化
    classRoot.setENV("rootPath", rootPath)
    classRoot.setENV("rootPathFrozen", rootPathFrozen)
    bridge.bridgeInit().run(hint=True)

    # 加载配置项
    SETS = classRoot.osGet("LIB_INS", "conf").dict("biu_default")
    port_env = os.environ.get("PORT")
    if port_env:
        host_value = str(SETS.get("sys", {}).get("host", "127.0.0.1:4001"))
        if ":" in host_value:
            host_part, _ = host_value.split(":", 1)
        else:
            host_part = host_value
        if host_part in ("127.0.0.1", "localhost"):
            host_part = "0.0.0.0"
        SETS["sys"]["host"] = f"{host_part}:{port_env}"
        SETS["sys"]["autoOpen"] = False

    # 调整日志等级
    if not SETS["sys"]["debug"]:
        cli = sys.modules["flask.cli"]
        cli.show_server_banner = lambda *x: None
        logging.getLogger("werkzeug").setLevel(logging.ERROR)

    # 启动
    try:
        if SETS["sys"]["autoOpen"]:
            webbrowser.open("http://" + SETS["sys"]["host"])
        app.run(
            host=SETS["sys"]["host"].split(":")[0],
            port=SETS["sys"]["host"].split(":")[1],
            debug=SETS["sys"]["debug"],
            threaded=True,
            use_reloader=False,
        )
    except UnicodeDecodeError:
        print("您的计算机名可能存在特殊字符，程序无法正常运行。")
        print(
            "若是 Windows 系统，可以尝试进入「计算机-属性-高级系统设置-计算机名-更改」，修改计算机名，只可含有 ASCII 码支持的字符。"
        )
        input("按任意键退出...")
    except Exception:
        print(traceback.format_exc())
