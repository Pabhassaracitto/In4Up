#!/usr/bin/env python3
"""Serve the conversation mock at /; keep /index.html for its embedded rig."""
from server import LivePreviewHandler, ThreadedServer


class PreliveHandler(LivePreviewHandler):
    def _route(self):
        if self.path.split('?', 1)[0] == '/':
            self.path = '/conversation.html'

    def do_GET(self):
        self._route()
        return super().do_GET()

    def do_HEAD(self):
        self._route()
        return super().do_HEAD()


if __name__ == '__main__':
    with ThreadedServer(('0.0.0.0', 8769), PreliveHandler) as httpd:
        print('Pre-live In4Up listening on 0.0.0.0:8769', flush=True)
        httpd.serve_forever()
