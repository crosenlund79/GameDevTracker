#!/usr/bin/env python3
"""Minimal in-memory GitHub Issues API for offline GDT tests. Never touches the network.

    python3 tools/mock-github.py PORT OWNER

Supports the calls the reporters make: list/create/get/patch issues, list/create comments.
Fault injection (POST /_fault {"mode": ..., "count": n}):
  fail       answer 503 without applying the request
  timeout    apply the request, then stall longer than the client timeout (an "uncertain" write);
             optional "match": only writes whose path contains this text
  down       refuse with 503 until cleared (count ignored)
POST /_fault {"latency": seconds} delays every API request by that much (like real round trips; 0 clears).
POST /_fault {"mode": null} clears faults. GET /_state dumps everything.
"""
import json, sys, threading, time, re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

PORT, OWNER = int(sys.argv[1]), sys.argv[2]
LOCK = threading.Lock()
DB = {"issues": {}, "comments": {}, "next": 1, "cid": 1, "requests": []}
FAULT = {"mode": None, "count": 0}
STALL = float(sys.argv[3]) if len(sys.argv) > 3 else 4.0


def now():
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())


class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, obj):
        b = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        return json.loads(self.rfile.read(n) or b"{}") if n else {}

    def handle_any(self, method):
        u = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        p = u.path
        if p == "/_fault":
            FAULT.update(self.body()); return self.send(200, FAULT)
        if p == "/_state":
            with LOCK: return self.send(200, DB)
        data = self.body() if method in ("POST", "PATCH") else None
        if FAULT.get("latency"):
            time.sleep(float(FAULT["latency"]))
        mode = FAULT["mode"]
        if mode == "down" or (mode == "fail" and FAULT["count"] > 0):
            if mode == "fail": FAULT["count"] -= 1
            return self.send(503, {"message": "injected"})
        with LOCK:
            DB["requests"].append(f"{method} {p}")
            code, obj = self.route(method, p, q, data)
        if mode == "timeout" and FAULT["count"] > 0 and method in ("POST", "PATCH") and FAULT.get("match", "") in p:
            FAULT["count"] -= 1
            time.sleep(STALL)
        try:
            return self.send(code, obj)
        except (BrokenPipeError, ConnectionResetError):
            pass  # the client gave up (timeout fault): the write was applied anyway

    def route(self, method, p, q, data):
        m = re.fullmatch(r"/repos/([^/]+)/([^/]+)/issues(?:/(\d+))?(/comments)?", p)
        if not m:
            return 404, {"message": "not found"}
        num, comments = m.group(3), m.group(4)
        if num is None:
            if method == "POST":
                n = DB["next"]; DB["next"] += 1
                iss = {"number": n, "title": data["title"], "body": data["body"], "state": "open",
                       "labels": [{"name": l} for l in data.get("labels", [])], "user": {"login": OWNER},
                       "created_at": now(), "updated_at": now()}
                DB["issues"][str(n)] = iss; DB["comments"][str(n)] = []
                return 201, iss
            labels = [l for l in q.get("labels", "").split(",") if l]
            res = [i for i in DB["issues"].values()
                   if all(l in [x["name"] for x in i["labels"]] for l in labels)
                   and (q.get("state", "open") == "all" or i["state"] == q.get("state", "open"))]
            res.sort(key=lambda i: i["number"], reverse=q.get("direction") == "desc")
            per, page = int(q.get("per_page", 30)), int(q.get("page", 1))
            return 200, res[(page - 1) * per: page * per]
        iss = DB["issues"].get(num)
        if not iss:
            return 404, {"message": "not found"}
        if comments:
            if method == "POST":
                c = {"id": DB["cid"], "body": data["body"], "user": {"login": OWNER}, "created_at": now(), "updated_at": now()}
                DB["cid"] += 1; DB["comments"][num].append(c); iss["updated_at"] = c["created_at"]
                return 201, c
            cs = [c for c in DB["comments"][num] if c["updated_at"] >= q.get("since", "")]
            per, page = int(q.get("per_page", 30)), int(q.get("page", 1))
            return 200, cs[(page - 1) * per: page * per]
        if method == "PATCH":
            for k in ("title", "body", "state"):
                if k in data: iss[k] = data[k]
            if "labels" in data: iss["labels"] = [{"name": l} for l in data["labels"]]
            iss["updated_at"] = now()
        return 200, iss

    def do_GET(self): self.handle_any("GET")
    def do_POST(self): self.handle_any("POST")
    def do_PATCH(self): self.handle_any("PATCH")


ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
