#!/usr/bin/env python3
"""Serve this preview, the comparison reference and approved production textures."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ROUTES = {
    '/assets/in4up-before.webp': (HERE / 'in4up-before.webp', 'image/webp'),
    '/': (HERE / 'index.html', 'text/html; charset=utf-8'),
    '/index.html': (HERE / 'index.html', 'text/html; charset=utf-8'),
    '/style.css': (HERE / 'style.css', 'text/css; charset=utf-8'),
    '/app.js': (HERE / 'app.js', 'text/javascript; charset=utf-8'),
}
for name in ['lotus_boy_origin', 'sara_bodhi_girl', 'bodhi_boy_headset',
             'in4up_fish', 'in4up_fish_body', 'in4up_fish_tail']:
    file = f'mascot_{name}.webp'
    ROUTES[f'/assets/{file}'] = (ROOT / 'assets' / 'icons' / file, 'image/webp')

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        item = ROUTES.get(urlsplit(self.path).path)
        if item is None:
            self.send_error(404)
            return
        file, kind = item
        try:
            data = file.read_bytes()
        except OSError:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header('Content-Type', kind)
        self.send_header('Content-Length', str(len(data)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.end_headers()
        self.wfile.write(data)

if __name__ == '__main__':
    print('Selected Sara portraits live preview ready on 0.0.0.0:8766', flush=True)
    ThreadingHTTPServer(('0.0.0.0', 8766), Handler).serve_forever()
