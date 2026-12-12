#!/usr/bin/env python3
"""Phục vụ docs/visual/ cho bản mẫu bấm thử, KHÔNG BAO GIỜ bị proxy cache.

Vì sao cần file này thay cho `python3 -m http.server`:

  SimpleHTTPRequestHandler của Python không gửi `Cache-Control`, `Pragma`
  hay `Expires`. Proxy của môi trường preview thấy thế thì cache nội dung
  theo URL — nên sau mỗi lần sửa HTML, người xem vẫn nhận bản cũ và tưởng
  "không có thay đổi gì". Đã xảy ra thật (2026-12-11): gốc cổng 8090 đã
  đổi thành trang mục lục mà màn hình vẫn hiện trang cũ.

Cách xử lý (ba lớp, không lớp nào phụ thuộc lớp kia):
  1. Mọi response có `Cache-Control: no-store, no-cache, must-revalidate`,
     `Pragma: no-cache`, `Expires: 0`.
  2. HTML được bơm thêm meta cache + `?v=<mtime>` vào mọi link nội bộ,
     để kể cả proxy bỏ qua (1) thì URL tài liệu vẫn đổi khi file đổi.
  3. Mỗi server start sinh một `BUILD` id, nhúng vào HTML và in ra một
     endpoint `/__health` để kiểm tra nhanh đang chạy bản nào.

Chỉ đọc file trong `docs/visual/`, không ghi gì xuống đĩa.
"""

from __future__ import annotations

import html
import os
import re
import sys
import time
import urllib.parse
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "docs", "visual"))
BUILD = time.strftime("%Y%m%d-%H%M%S", time.gmtime())
STARTED = time.time()

NO_STORE = (
    ("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0"),
    ("Pragma", "no-cache"),
    ("Expires", "0"),
)

# Bơm vào <head>: meta cache + dấu build để nhìn được đang chạy bản nào.
HEAD_INJECT = (
    '<meta http-equiv="Cache-Control" content="no-store, no-cache, must-revalidate">\n'
    '<meta http-equiv="Pragma" content="no-cache">\n'
    '<meta http-equiv="Expires" content="0">\n'
    f'<meta name="in4up-preview-build" content="{BUILD}">\n'
)

# Chỉ những đuôi này mới bị thêm ?v= — không đụng ảnh/PDF để giữ URL sạch.
HTML_EXT = (".html", ".htm")
LINK_RE = re.compile(r'(?P<attr>\b(?:href|src)\s*=\s*)(?P<q>["\'])(?P<url>[^"\']+)(?P=q)')


def _mtime_token(path: str) -> str:
    """Mốc sửa file mới nhất của cây thư mục, đủ ngắn để nằm gọn trên URL."""
    try:
        newest = 0.0
        for name in os.listdir(path):
            newest = max(newest, os.path.getmtime(os.path.join(path, name)))
        return format(int(newest), "x")
    except OSError:
        return "0"


ROOT_TOKEN = _mtime_token(ROOT)


def _rewrite_target(url: str) -> str:
    """Thêm ?v=<mtime> cho link nội bộ, bỏ qua anchor / ngoài / data:."""
    if not url or url.startswith(("#", "http:", "https:", "//", "mailto:", "data:", "javascript:")):
        return url
    # URL đã có ?v= rồi thì thôi
    probe = url.split("#", 1)[0].split("?", 1)[0]
    if "?v=" in url:
        return url
    if not probe.endswith(HTML_EXT):
        return url
    sep = "&" if "?" in url else "?"
    return f"{url}{sep}v={ROOT_TOKEN}"


def inject(content: str) -> str:
    """Nhúng meta cache + literal chống cache vào HTML trước khi trả về."""
    if "<head>" in content:
        content = content.replace("<head>", "<head>\n" + HEAD_INJECT, 1)
    else:
        content = HEAD_INJECT + content

    def sub(m: re.Match[str]) -> str:
        new = _rewrite_target(m.group("url"))
        return f'{m.group("attr")}{m.group("q")}{new}{m.group("q")}'

    return LINK_RE.sub(sub, content)


class Handler(SimpleHTTPRequestHandler):
    # Mọi response đi qua đây ⇒ không có đường nào thoát khỏi no-store.
    def end_headers(self) -> None:  # noqa: D102 - kế thừa
        for key, value in NO_STORE:
            self.send_header(key, value)
        self.send_header("X-In4Up-Build", BUILD)
        super().end_headers()

    def send_head(self):  # noqa: D102 - kế thừa
        # /__health: kiểm tra server đang chạy bản nào, phục vụ chẩn đoán.
        if self.path.split("?", 1)[0] == "/__health":
            body = (
                f"build={BUILD}\nroot={ROOT}\nroot_token={ROOT_TOKEN}\n"
                f"uptime={int(time.time() - STARTED)}s\n"
            ).encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return None
        return super().send_head()

    def log_message(self, fmt: str, *args) -> None:  # giữ log gọn, có build id
        sys.stderr.write("%s [%s] %s\n" % (self.log_date_time_string(), BUILD, fmt % args))

    def do_GET(self) -> None:  # noqa: D102 - kế thừa
        path = self.path.split("?", 1)[0]
        if path == "/__health":
            self.send_head()
            return
        # Chỉ HTML mới cần bơm; mọi thứ khác để nguyên byte.
        target = self.translate_path(self.path)
        if os.path.isdir(target):
            index = os.path.join(target, "index.html")
            if os.path.isfile(index):
                target = index
        if target.endswith(HTML_EXT) and os.path.isfile(target):
            with open(target, encoding="utf-8") as handle:
                body = inject(handle.read()).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        super().do_GET()


def main() -> None:
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8090
    os.chdir(ROOT)
    server = ThreadingHTTPServer(("0.0.0.0", port), Handler)
    print(f"In4Up preview · build={BUILD} · root={ROOT} · http://0.0.0.0:{port}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
