#!/usr/bin/env python3
"""Minimal loopback SSE Bridge fixture for host checks (no real AI, no accounts)."""
import http.server
import itertools
import json
import os
import sys
import threading
import time

state_dir = sys.argv[1]
mode = sys.argv[2] if len(sys.argv) > 2 else "text"
log_path = os.path.join(state_dir, "requests.jsonl")
log_lock = threading.Lock()
job_counter = itertools.count(1)
stop_event = threading.Event()


def record(entry):
    entry["mode"] = mode
    with log_lock:
        with open(log_path, "a", encoding="utf-8") as handle:
            handle.write(json.dumps(entry) + "\n")
            handle.flush()


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"

    def log_message(self, *args):
        pass

    def send_json(self, status, value):
        body = json.dumps(value).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0"))
        if length:
            self.rfile.read(length)
        with log_lock:
            job_id = f"job-{next(job_counter)}"
        record({"method": "POST", "path": self.path, "job": job_id})
        self.send_json(200, {"job": {"id": job_id, "status": "running"}})

    def do_GET(self):
        record({"method": "GET", "path": self.path})
        if not self.path.endswith("/events"):
            self.send_json(404, {"message": "not_found"})
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        try:
            self.wfile.write(b'data: {"type":"status","status":"running"}\n\n')
            self.wfile.flush()
            if mode == "complete":
                self.wfile.write('data: {"type":"text","text":"完成回答"}\n\n'.encode("utf-8"))
                self.wfile.write(b'data: {"type":"done","status":"completed"}\n\n')
                self.wfile.flush()
                return
            if mode == "text":
                self.wfile.write('data: {"type":"text","text":"部分回答"}\n\n'.encode("utf-8"))
                self.wfile.flush()
            stop_event.wait(20)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def do_DELETE(self):
        record({"method": "DELETE", "path": self.path})
        stop_event.set()
        self.send_json(200, {"job": {"id": self.path.rsplit("/", 1)[-1], "status": "cancelled"}})


class Server(http.server.ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True


server = Server(("127.0.0.1", 0), Handler)
print(server.server_address[1], flush=True)
server.serve_forever()
