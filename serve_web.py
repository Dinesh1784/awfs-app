"""Serve build/web locally with no-cache headers so browsers always pick up a new build.
Usage: python3 serve_web.py [port]   (default 5050)"""
import functools, http.server, os, sys

class NoCache(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

port = int(sys.argv[1]) if len(sys.argv) > 1 else 5050
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "build", "web")
http.server.ThreadingHTTPServer(("", port), functools.partial(NoCache, directory=root)).serve_forever()
