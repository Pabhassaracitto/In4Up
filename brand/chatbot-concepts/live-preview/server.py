#!/usr/bin/env python3
import http.server
import mimetypes
import os
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
WEBP_DIR = BASE_DIR.parent / 'mobile-webp'
ICONS_DIR = BASE_DIR.parent.parent.parent / 'assets' / 'icons'

ASSET_MAP = {
    '/assets/in4up-before.webp': BASE_DIR.parent / 'live-selected' / 'in4up-before.webp',
    # 4 official app skins; removed lotus variants must not return
    '/assets/s01.webp': ICONS_DIR / 'mascot_lotus_boy_origin.webp',
    '/assets/s03.webp': ICONS_DIR / 'mascot_sara_bodhi_girl.webp',
    '/assets/s06.webp': ICONS_DIR / 'mascot_bodhi_boy_headset.webp',
    '/assets/m09.webp': ICONS_DIR / 'mascot_in4up_fish.webp',

    # Remaining spirit/bird candidates (10, 12, 13 removed)
    '/assets/m11.webp': WEBP_DIR / 'concept-11-aqua-glass-spirit-512.webp',
    '/assets/m14.webp': WEBP_DIR / 'concept-14-golden-songbird-512.webp',

    # 10 Chest-Up Tutors / Butlers / Guides / Readers (15 - 24)
    '/assets/m15.webp': WEBP_DIR / 'concept-15-tutor-minh-anh-512.webp',
    '/assets/m16.webp': WEBP_DIR / 'concept-16-butler-gentleman-512.webp',
    '/assets/m17.webp': WEBP_DIR / 'concept-17-mentor-scholar-male-512.webp',
    '/assets/m18.webp': WEBP_DIR / 'concept-18-guide-sunny-girl-512.webp',
    '/assets/m19.webp': WEBP_DIR / 'concept-19-concierge-lady-512.webp',
    '/assets/m20.webp': WEBP_DIR / 'concept-20-buddy-coach-boy-512.webp',
    '/assets/m21.webp': WEBP_DIR / 'concept-21-storyteller-warm-mentor-512.webp',
    '/assets/m22.webp': WEBP_DIR / 'concept-22-humanoid-jade-butler-512.webp',
    '/assets/m23.webp': WEBP_DIR / 'concept-23-polyglot-diction-tutor-512.webp',
    '/assets/m24.webp': WEBP_DIR / 'concept-24-wise-kind-professor-512.webp',
}

mimetypes.add_type('image/webp', '.webp')
mimetypes.add_type('text/html; charset=utf-8', '.html')

os.chdir(BASE_DIR)


class LivePreviewHandler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path: str) -> str:
        clean = path.split('?', 1)[0].split('#', 1)[0]
        if clean in ASSET_MAP:
            return str(ASSET_MAP[clean])
        return super().translate_path(path)

    def end_headers(self) -> None:
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0')
        super().end_headers()

    def log_message(self, fmt: str, *args) -> None:
        pass


class ThreadedServer(http.server.ThreadingHTTPServer):
    allow_reuse_address = True
    daemon_threads = True


if __name__ == '__main__':
    with ThreadedServer(('0.0.0.0', 8765), LivePreviewHandler) as httpd:
        print('In4Up Frameless Live Mascot Preview v3 listening on http://0.0.0.0:8765', flush=True)
        httpd.serve_forever()
