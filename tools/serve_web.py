"""Open the exported game on this computer using a loopback HTTP server."""

import argparse
import errno
import functools
import http.client
import os
import re
import socket
import webbrowser
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


class LocalGameServer(ThreadingHTTPServer):
    def server_bind(self):
        # On Windows SO_REUSEADDR permits several old game launchers to share a port.
        if hasattr(socket, "SO_EXCLUSIVEADDRUSE"):
            self.allow_reuse_address = False
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()


class GameHandler(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map, ".wasm": "application/wasm", ".pck": "application/octet-stream"}

    def send_head(self):
        path = Path(self.translate_path(self.path))
        self._audio_file = path.suffix.lower() == ".ogg" and path.is_file()
        self._range_length = None
        if not self._audio_file:
            return super().send_head()

        requested = re.fullmatch(r"bytes=([0-9]*)-([0-9]*)", self.headers.get("Range", "").strip(), re.I)
        if not requested or not any(requested.groups()):
            return super().send_head()
        try:
            source = path.open("rb")
        except OSError:
            return super().send_head()
        stat = os.fstat(source.fileno())
        modified = self.date_time_string(stat.st_mtime)
        if self.headers.get("If-Range", modified) != modified:
            source.close()
            return super().send_head()

        size = stat.st_size
        first, last = requested.groups()
        try:
            start = int(first) if first else max(0, size - int(last))
            end = min(int(last), size - 1) if first and last else size - 1
        except ValueError:
            start, end = size, size - 1
        if start > end:
            source.close()
            self.send_response(416)
            self.send_header("Content-Range", f"bytes */{size}")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return None

        self._range_length = end - start + 1
        source.seek(start)
        self.send_response(206)
        self.send_header("Content-Type", self.guess_type(str(path)))
        self.send_header("Content-Range", f"bytes {start}-{end}/{size}")
        self.send_header("Content-Length", str(self._range_length))
        self.send_header("Last-Modified", modified)
        self.end_headers()
        return source

    def copyfile(self, source, outputfile):
        if self._range_length is None:
            return super().copyfile(source, outputfile)
        remaining = self._range_length
        while remaining:
            block = source.read(min(65536, remaining))
            if not block:
                break
            outputfile.write(block)
            remaining -= len(block)

    def end_headers(self):
        if getattr(self, "_audio_file", False):
            self.send_header("Accept-Ranges", "bytes")
        self.send_header("X-Panmunjom-1976", "web")
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def log_message(self, *args):
        pass


def already_serving(port, data_length):
    connection = http.client.HTTPConnection("127.0.0.1", port, timeout=1)
    try:
        connection.request("HEAD", "/index.pck")
        response = connection.getresponse()
        return (response.status == 200 and response.getheader("X-Panmunjom-1976") == "web"
                and response.getheader("Content-Length") == str(data_length))
    except (OSError, http.client.HTTPException):
        return False
    finally:
        connection.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=Path(__file__).resolve().parents[1] / "build" / "web")
    parser.add_argument("--port", type=int, default=19761)
    parser.add_argument("--open", action="store_true", help="open the game in the default browser")
    args = parser.parse_args()
    folder = args.directory.resolve()
    for name in ("index.html", "index.pck", "index.wasm", "loading-battle.jpg"):
        if not (folder / name).is_file():
            parser.exit(1, f"Missing web game file: {folder / name}\n")
    handler = functools.partial(GameHandler, directory=str(folder))
    for port in range(args.port, args.port + 8):
        url = f"http://127.0.0.1:{port}/"
        try:
            server = LocalGameServer(("127.0.0.1", port), handler)
        except OSError as error:
            # Windows also reports WSAEACCES when an exclusive listener owns the port.
            if error.errno not in (errno.EADDRINUSE, 10048) and getattr(error, "winerror", None) != 10013:
                raise
            if already_serving(port, (folder / "index.pck").stat().st_size):
                if args.open:
                    webbrowser.open(url)
                return
            continue
        with server:
            if args.open:
                webbrowser.open(url)
            try:
                server.serve_forever()
            except KeyboardInterrupt:
                return
    parser.exit(1, "Unable to start a local game server. Choose a different --port.\n")


if __name__ == "__main__":
    main()
