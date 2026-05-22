import shutil
import sys
from pathlib import Path


def main() -> int:
    root = Path(__file__).resolve().parents[1]
    src = root / "flutter_frontend" / "build" / "web"
    dst = root / "usr" / "static" / "flutter_web"
    if not src.exists():
        print(f"missing build output: {src}")
        return 2
    dst.mkdir(parents=True, exist_ok=True)
    for p in dst.iterdir():
        if p.name in (".gitkeep",):
            continue
        if p.is_dir():
            shutil.rmtree(p, ignore_errors=True)
        else:
            try:
                p.unlink()
            except Exception:
                pass
    shutil.copytree(src, dst, dirs_exist_ok=True)
    index_html = dst / "index.html"
    if index_html.exists():
        html = index_html.read_text(encoding="utf-8", errors="ignore")
        if "adoptText" not in html:
            patch = """
  <script>
    (function () {
      try {
        var IntlObj = window.Intl;
        if (!IntlObj || !IntlObj.Segmenter) return;
        var p = IntlObj.Segmenter.prototype;
        if (typeof p.adoptText === "function") return;
        var TXT = "__dartText";
        var BDR = "__dartBoundaries";
        var IDX = "__dartBoundaryIndex";
        p.adoptText = function (t) {
          try {
            this[TXT] = String(t || "");
            var text = this[TXT];
            var boundaries = [0];
            var it = this.segment(text);
            for (var seg of it) {
              var end = (seg.index || 0) + (seg.segment ? seg.segment.length : 0);
              if (boundaries[boundaries.length - 1] !== end) boundaries.push(end);
            }
            if (boundaries[boundaries.length - 1] !== text.length) boundaries.push(text.length);
            this[BDR] = boundaries;
            this[IDX] = 0;
          } catch (e) {
            this[BDR] = [0];
            this[IDX] = 0;
          }
        };
        p.first = function () {
          this[IDX] = 0;
          var b = this[BDR];
          return b && b.length ? b[0] : 0;
        };
        p.next = function () {
          var b = this[BDR];
          if (!b || !b.length) return -1;
          var i = (this[IDX] || 0) + 1;
          if (i >= b.length) {
            this[IDX] = b.length;
            return -1;
          }
          this[IDX] = i;
          return b[i];
        };
        p.current = function () {
          var b = this[BDR];
          if (!b || !b.length) return 0;
          var i = this[IDX] || 0;
          if (i < 0) i = 0;
          if (i >= b.length) return b[b.length - 1];
          return b[i];
        };
      } catch (e) {}
    })();
  </script>
"""
            html = html.replace(
                '<script src="flutter_bootstrap.js" async></script>',
                patch + '  <script src="flutter_bootstrap.js?v=16" async></script>',
            )
            index_html.write_text(html, encoding="utf-8")
    print(str(dst))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
