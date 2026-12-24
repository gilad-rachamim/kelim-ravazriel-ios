# שרת דמה לבדיקות: דפי תשובות במבנה של ravazriel.co.il, מתוך המאגר שבאפליקציה
import html
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROWS = json.load(open("Sources/Data/index.json", encoding="utf-8"))["rows"]


def page(node):
    return "".join(
        f'<details id="q{r[0]}"><summary></summary><p class="q">{html.escape(r[1])}</p>'
        f'<div class="a"><p>תשובה לבדיקה {r[0]}</p><p>פסקה &quot;שניה&quot;</p></div><time>בדיקה</time></details>'
        for r in ROWS if r[3] == node)


class H(BaseHTTPRequestHandler):
    def do_GET(self):
        parts = self.path.strip("/").split("/")
        ok = parts[0] == "ok" and parts[-1].startswith("t-")
        body = (page(parts[-1][2:-5]) if ok else "not found").encode()
        self.send_response(200 if ok else 404)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


ThreadingHTTPServer(("127.0.0.1", 8765), H).serve_forever()
