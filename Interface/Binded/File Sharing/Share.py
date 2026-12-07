#!/usr/bin/env python3
import argparse
import collections
import ctypes
import fcntl
import hashlib
import json
import os
import queue
import secrets
import select
import signal
import socket
import socketserver
import ssl
import sys
import threading
import time

CHUNK = 1 << 18
MARK = b"dolphin-share?"
LIMIT = 50000
OUT = threading.Lock()


def now():
    return time.time()


def say(o):
    line = json.dumps(o, ensure_ascii=False) + "\n"
    with OUT:
        sys.stdout.write(line)
        sys.stdout.flush()


def home(p):
    return os.path.realpath(os.path.expanduser(p or "~"))


def addresses():
    out = []
    for target in ("10.255.255.255", "192.168.255.255", "172.31.255.255"):
        try:
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
                s.connect((target, 1))
                ip = s.getsockname()[0]
                if ip and not ip.startswith("127.") and ip not in out:
                    out.append(ip)
        except OSError:
            pass
    return out


class Store:
    def __init__(self, path, name, port):
        self.path = path
        self.name = name
        self.port = port
        self.seen = None
        self.data = None

    def blank(self):
        return {"id": secrets.token_hex(8), "code": "%06d" % secrets.randbelow(10 ** 6), "peers": []}

    def read(self):
        try:
            with open(self.path) as f:
                d = json.load(f)
            if not isinstance(d, dict) or not isinstance(d.get("peers"), list) or not d.get("id"):
                raise ValueError
            d["peers"] = [p for p in d["peers"] if isinstance(p, dict) and p.get("id") and p.get("token")]
            if not d.get("code"):
                d["code"] = "%06d" % secrets.randbelow(10 ** 6)
            return d
        except (OSError, ValueError):
            return None

    def write(self, d):
        os.makedirs(os.path.dirname(self.path), exist_ok=True)
        tmp = self.path + ".new"
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w") as f:
            json.dump(d, f, indent=4, ensure_ascii=False)
            f.write("\n")
        os.replace(tmp, self.path)

    def load(self):
        try:
            stamp = os.stat(self.path).st_mtime_ns
        except OSError:
            stamp = None
        if self.data is None or stamp != self.seen:
            d = self.read() if stamp is not None else None
            if d is None:
                return self.change(lambda x: None)
            self.data = d
            self.seen = stamp
        return self.data

    def change(self, fn):
        os.makedirs(os.path.dirname(self.path), exist_ok=True)
        with open(self.path + ".lock", "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            d = self.read() or self.blank()
            fn(d)
            self.write(d)
            self.data = d
            try:
                self.seen = os.stat(self.path).st_mtime_ns
            except OSError:
                self.seen = None
        return d

    def peer(self, pid):
        for p in self.load()["peers"]:
            if p["id"] == pid:
                return p
        return None

    def put(self, peer):
        def fn(d):
            old = next((p for p in d["peers"] if p["id"] == peer["id"]), None)
            if old:
                old.update(peer)
            else:
                d["peers"].append(peer)
        return self.change(fn)

    def drop(self, pid):
        return self.change(lambda d: d.__setitem__("peers", [p for p in d["peers"] if p["id"] != pid]))

    def touch(self, pid, **kv):
        def fn(d):
            for p in d["peers"]:
                if p["id"] == pid:
                    p.update(kv)
        return self.change(fn)

    def roll(self):
        return self.change(lambda d: d.__setitem__("code", "%06d" % secrets.randbelow(10 ** 6)))


def pair_key(code):
    return hashlib.sha256(b"dolphin-share-pair|" + str(code).encode()).digest()


def client_ctx(identity, key):
    c = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    c.check_hostname = False
    c.verify_mode = ssl.CERT_NONE
    c.minimum_version = ssl.TLSVersion.TLSv1_3
    c.set_psk_client_callback(lambda hint: (identity, key))
    return c


def send_line(s, o):
    s.sendall(json.dumps(o, ensure_ascii=False).encode() + b"\n")


def read_line(f):
    raw = f.readline(1 << 22)
    if not raw.endswith(b"\n"):
        return None
    try:
        o = json.loads(raw)
    except ValueError:
        return None
    return o if isinstance(o, dict) else None


def hidden(name):
    return name.startswith(".") or name.endswith(".part")


def listing(path, dots, root=None):
    items = []
    with os.scandir(path) as it:
        for e in it:
            if not dots and hidden(e.name):
                continue
            if root and e.is_symlink():
                real = os.path.realpath(e.path)
                if real != root and not real.startswith(root.rstrip("/") + "/"):
                    continue
            try:
                d = e.is_dir()
                st = e.stat()
            except OSError:
                continue
            if not d and not e.is_file():
                continue
            items.append({"n": e.name, "d": d, "s": 0 if d else st.st_size, "t": int(st.st_mtime)})
    items.sort(key=lambda i: (not i["d"], i["n"].lower()))
    return items


def walk(path, dots):
    base = os.path.dirname(path.rstrip("/")) or "/"
    files, dirs = [], []
    if os.path.isfile(path):
        return [{"p": os.path.basename(path), "s": os.path.getsize(path), "f": path}], []
    dirs.append(os.path.relpath(path, base))
    for where, sub, names in os.walk(path):
        sub[:] = sorted(d for d in sub if dots or not hidden(d))
        for d in sub:
            dirs.append(os.path.relpath(os.path.join(where, d), base))
        for n in sorted(names):
            full = os.path.join(where, n)
            if (not dots and hidden(n)) or not os.path.isfile(full):
                continue
            files.append({"p": os.path.relpath(full, base), "s": os.path.getsize(full), "f": full})
            if len(files) > LIMIT:
                raise OSError("too many files")
    return files, dirs


def spots(names, root=None):
    out, seen, own = [], set(), home("~")
    for raw in ([root] if root else []) + list(names):
        full = home(raw)
        if not os.path.isdir(full):
            continue
        if root:
            if full != root and not full.startswith(root.rstrip("/") + "/"):
                continue
            where = "/" if full == root else "/" + os.path.relpath(full, root)
        else:
            where = full
        if where in seen:
            continue
        seen.add(where)
        out.append({"n": os.path.basename(full) or "/", "p": where, "h": full == own})
    return out


def gone(s):
    try:
        if not select.select([s], [], [], 0)[0]:
            return False
        s.settimeout(0.05)
        return s.recv(1) == b""
    except (ssl.SSLWantReadError, socket.timeout):
        return False
    except (OSError, ValueError):
        return True


class Meter:
    def __init__(self):
        self.marks = collections.deque()
        self.last = 0

    def due(self, gap):
        t = now()
        if t - self.last < gap:
            return False
        self.last = t
        return True

    def rate(self, done):
        t = now()
        self.marks.append((t, done))
        while len(self.marks) > 2 and t - self.marks[0][0] > 3:
            self.marks.popleft()
        a, b = self.marks[0], self.marks[-1]
        return int((b[1] - a[1]) / (b[0] - a[0])) if b[0] - a[0] > 0.15 else 0


def free_name(folder, name):
    full = os.path.join(folder, name)
    if not os.path.lexists(full):
        return full
    stem, ext = os.path.splitext(name)
    n = 1
    while os.path.lexists(os.path.join(folder, "%s (%d)%s" % (stem, n, ext))):
        n += 1
    return os.path.join(folder, "%s (%d)%s" % (stem, n, ext))


class Server:
    def __init__(self, store, root, dots, confirm, wait, places):
        self.store = store
        self.root = home(root)
        self.dots = dots
        self.confirm = confirm
        self.wait = wait
        self.places = places
        self.fails = []
        self.asks = {}
        self.grants = {}
        self.guard = threading.Lock()

    def under(self, rel, top):
        return rel == top or rel.startswith(top.rstrip("/") + "/")

    def reply(self, key, ok, always):
        with self.guard:
            hold = self.asks.get(key)
        if hold:
            hold["ok"] = ok
            hold["always"] = always
            hold["event"].set()

    def prompt(self, s, key, who, g, names, more):
        hold = {"event": threading.Event(), "ok": False, "always": False}
        with self.guard:
            self.asks[key] = hold
        say({"ev": "ask", "key": key, "id": who, "peer": g["name"], "kind": g["kind"], "count": g["of"], "total": g["total"], "names": names, "more": more, "to": g["to"], "wait": self.wait})
        end, why = now() + self.wait, "no answer"
        try:
            while now() < end and not hold["event"].wait(0.2):
                if gone(s):
                    why = "stopped"
                    break
        finally:
            with self.guard:
                self.asks.pop(key, None)
            s.settimeout(60)
        if hold["event"].is_set():
            why = "allowed" if hold["ok"] else "declined"
            if hold["ok"] and hold["always"]:
                self.store.touch(who, trust=True)
        say({"ev": "ask-end", "key": key, "why": why})
        return why

    def ask(self, s, m, who, peer):
        kind = "get" if m.get("kind") == "get" else "send"
        g = {"peer": who, "name": str(m.get("from") or peer.get("name") or "")[:60], "kind": kind, "until": now() + 30, "busy": 0, "done": 0, "at": 0, "seen": False, "meter": Meter(), "file": "", "to": "", "allow": None}
        extra = {}
        if kind == "get":
            paths = [str(p) for p in (m.get("paths") or [])]
            files, dirs = [], []
            for p in paths:
                a, b = walk(self.inside(p), self.dots)
                files += [{"p": x["p"], "s": x["s"], "f": self.rel(x["f"])} for x in a]
                dirs += b
            g.update(of=len(files), total=sum(f["s"] for f in files), allow={f["f"] for f in files})
            names, more = [p.rstrip("/").rsplit("/", 1)[-1] for p in paths[:6]], max(0, len(paths) - 6)
            extra = {"files": files, "dirs": dirs}
        else:
            g.update(of=max(0, int(m.get("count") or 0)), total=max(0, int(m.get("total") or 0)), to=self.rel(self.inside(m.get("to"))))
            names, more = [str(n)[:120] for n in (m.get("names") or [])][:6], max(0, int(m.get("more") or 0))
        key = secrets.token_hex(8)
        if self.confirm and not peer.get("trust"):
            why = self.prompt(s, key, who, g, names, more)
            if why != "allowed":
                return send_line(s, {"ok": False, "why": why})
        g["until"] = now() + 30
        with self.guard:
            self.grants[key] = g
        send_line(s, dict(extra, ok=True, grant=key))

    def grant(self, m, who, kind, peer):
        key = str(m.get("grant") or "")
        with self.guard:
            g = self.grants.get(key)
            if g and (g["peer"] != who or g["kind"] != kind or (not g["busy"] and now() > g["until"])):
                g = None
            if g:
                g["busy"] += 1
        if g is None and self.confirm and not peer.get("trust"):
            raise OSError("not allowed" if key else "Update Dolphin on this computer")
        return key, g

    def free(self, g, good=True):
        if g:
            with self.guard:
                g["busy"] -= 1
                g["until"] = now() + (20 if good else 5)

    def flow(self, key, g, state="run", force=False):
        if state == "run" and not force and not g["meter"].due(0.2):
            return
        g["seen"] = True
        say({"ev": "flow", "key": key, "id": g["peer"], "peer": g["name"], "kind": g["kind"], "state": state, "at": g["at"], "of": g["of"], "done": g["done"], "total": g["total"], "name": g["file"],
             "rate": g["meter"].rate(g["done"]) if state == "run" else 0})

    def sweep(self):
        while True:
            time.sleep(2)
            dead = []
            with self.guard:
                for k, g in list(self.grants.items()):
                    if not g["busy"] and now() > g["until"]:
                        dead.append((k, self.grants.pop(k)))
            for k, g in dead:
                if g["seen"]:
                    self.flow(k, g, "stop")

    def inside(self, rel):
        rel = str(rel or "/")
        parts = [p for p in rel.replace("\\", "/").split("/") if p not in ("", ".")]
        if any(p == ".." or (not self.dots and hidden(p)) for p in parts):
            raise OSError("not allowed")
        full = os.path.realpath(os.path.join(self.root, *parts))
        if full != self.root and not full.startswith(self.root.rstrip("/") + "/"):
            raise OSError("not allowed")
        return full

    def rel(self, full):
        r = os.path.relpath(full, self.root)
        return "/" if r == "." else "/" + r

    def inviting(self):
        try:
            return now() - os.path.getmtime(self.store.path + ".open") < 15
        except OSError:
            return False

    def locked(self):
        with self.guard:
            t = now()
            self.fails = [x for x in self.fails if t - x < 60]
            return len(self.fails) >= 5

    def failed(self):
        with self.guard:
            self.fails.append(now())

    def key_for(self, hold):
        def cb(identity):
            hold["id"] = identity or ""
            if identity == "pair":
                return pair_key(self.store.load()["code"]) if self.inviting() and not self.locked() else b""
            p = self.store.peer(identity or "")
            try:
                return bytes.fromhex(p["token"]) if p else b""
            except ValueError:
                return b""
        return cb

    def serve(self, conn, addr):
        hold = {"id": ""}
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.minimum_version = ssl.TLSVersion.TLSv1_3
        ctx.set_psk_server_callback(self.key_for(hold))
        conn.settimeout(20)
        try:
            tls = ctx.wrap_socket(conn, server_side=True)
        except (ssl.SSLError, OSError):
            if hold["id"] == "pair":
                self.failed()
            try:
                conn.close()
            except OSError:
                pass
            return
        try:
            tls.settimeout(60)
            f = tls.makefile("rb")
            m = read_line(f)
            if m:
                self.answer(tls, f, m, hold["id"], addr[0])
        except Exception:
            pass
        finally:
            try:
                tls.close()
            except OSError:
                pass

    def answer(self, s, f, m, who, ip):
        op = m.get("op")
        if who == "pair":
            if op != "pair" or not all(isinstance(m.get(k), str) and m.get(k) for k in ("id", "name", "token")) or len(m["token"]) != 64:
                return send_line(s, {"ok": False, "why": "bad request"})
            me = self.store.load()
            if m["id"] == me["id"]:
                return send_line(s, {"ok": False, "why": "this is the same computer"})
            self.store.put({"id": m["id"], "name": m["name"][:60], "host": ip, "port": int(m.get("port") or self.store.port), "token": m["token"]})
            self.store.roll()
            return send_line(s, {"ok": True, "id": me["id"], "name": self.store.name})
        peer = self.store.peer(who)
        if not peer:
            return send_line(s, {"ok": False, "why": "not paired"})
        if peer.get("host") != ip or (m.get("from") and m.get("from") != peer.get("name")):
            self.store.touch(who, host=ip, name=str(m.get("from") or peer.get("name"))[:60])
        try:
            if op == "ping":
                send_line(s, {"ok": True, "name": self.store.name})
            elif op == "unpair":
                self.store.drop(who)
                send_line(s, {"ok": True})
            elif op == "ls":
                full = self.inside(m.get("path"))
                send_line(s, {"ok": True, "path": self.rel(full), "items": listing(full, self.dots, self.root), "places": spots(self.places, self.root)})
            elif op == "ask":
                self.ask(s, m, who, peer)
            elif op == "end":
                key = str(m.get("grant") or "")
                with self.guard:
                    g = self.grants.get(key)
                    g = self.grants.pop(key) if g and g["peer"] == who else None
                if g and g["seen"]:
                    self.flow(key, g, "done" if m.get("state") == "done" else "stop")
                send_line(s, {"ok": True})
            elif op == "walk":
                key, g = self.grant(m, who, "get", peer)
                self.free(g)
                files, dirs = [], []
                for p in m.get("paths") or []:
                    a, b = walk(self.inside(p), self.dots)
                    files += [{"p": x["p"], "s": x["s"], "f": self.rel(x["f"])} for x in a]
                    dirs += b
                send_line(s, {"ok": True, "files": files, "dirs": dirs})
            elif op == "get":
                key, g = self.grant(m, who, "get", peer)
                good = False
                try:
                    self.give(s, m, key, g)
                    good = True
                finally:
                    self.free(g, good)
            elif op == "mkdir":
                key, g = self.grant(m, who, "send", peer)
                try:
                    full = self.inside(m.get("path"))
                    if g and not self.under(self.rel(full), g["to"]):
                        raise OSError("not allowed")
                    os.makedirs(full, exist_ok=True)
                finally:
                    self.free(g)
                send_line(s, {"ok": True})
            elif op == "put":
                key, g = self.grant(m, who, "send", peer)
                good = False
                try:
                    self.take(s, f, m, key, g)
                    good = True
                finally:
                    self.free(g, good)
            else:
                send_line(s, {"ok": False, "why": "unknown request"})
        except OSError as e:
            send_line(s, {"ok": False, "why": e.strerror or str(e)})

    def give(self, s, m, key, g):
        full = self.inside(m.get("path"))
        if g and self.rel(full) not in g["allow"]:
            raise OSError("not allowed")
        size = os.path.getsize(full)
        if g:
            g["file"] = os.path.basename(full)
            self.flow(key, g, force=not g["seen"])
        with open(full, "rb") as src:
            send_line(s, {"ok": True, "size": size, "time": int(os.path.getmtime(full))})
            left = size
            while left > 0:
                buf = src.read(min(CHUNK, left))
                if not buf:
                    raise OSError("file got shorter")
                s.sendall(buf)
                left -= len(buf)
                if g:
                    g["done"] += len(buf)
                    self.flow(key, g)
        if g:
            g["at"] += 1
            self.flow(key, g, force=True)

    def take(self, s, f, m, key, g):
        folder = self.inside(m.get("dir"))
        name = os.path.basename(str(m.get("name") or ""))
        size = int(m.get("size") or 0)
        if not name or (not self.dots and hidden(name)) or size < 0:
            raise OSError("not allowed")
        if g:
            if not self.under(self.rel(folder), g["to"]):
                raise OSError("not allowed")
            g["file"] = name
            self.flow(key, g, force=not g["seen"])
        os.makedirs(folder, exist_ok=True)
        full = os.path.join(folder, name) if m.get("over") else free_name(folder, name)
        part = full + ".part"
        send_line(s, {"ok": True})
        left = size
        try:
            with open(part, "wb") as dst:
                while left > 0:
                    buf = f.read(min(CHUNK, left))
                    if not buf:
                        raise OSError("connection lost")
                    dst.write(buf)
                    left -= len(buf)
                    if g:
                        g["done"] += len(buf)
                        self.flow(key, g)
            if m.get("time"):
                os.utime(part, (int(m["time"]), int(m["time"])))
            os.replace(part, full)
        except OSError:
            try:
                os.remove(part)
            except OSError:
                pass
            raise
        if g:
            g["at"] += 1
            self.flow(key, g, force=True)
        send_line(s, {"ok": True, "name": os.path.basename(full)})


def beacon(store, port):
    try:
        u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        u.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        u.bind(("", port))
    except OSError:
        return
    while True:
        try:
            data, addr = u.recvfrom(64)
            if data == MARK:
                u.sendto(json.dumps({"id": store.load()["id"], "name": store.name, "port": port}).encode(), addr)
        except OSError:
            time.sleep(1)


def serve(a):
    try:
        ctypes.CDLL("libc.so.6").prctl(1, signal.SIGTERM)
    except OSError:
        pass
    store = Store(a.state, a.name, a.port)
    store.load()
    srv = Server(store, a.root, a.hidden, a.confirm, a.wait, a.places)

    def listen():
        for raw in sys.stdin:
            try:
                m = json.loads(raw)
            except ValueError:
                continue
            if isinstance(m, dict) and m.get("cmd") == "answer":
                srv.reply(str(m.get("key")), bool(m.get("ok")), bool(m.get("always")))

    class Handler(socketserver.BaseRequestHandler):
        def handle(self):
            srv.serve(self.request, self.client_address)

    class Listener(socketserver.ThreadingTCPServer):
        allow_reuse_address = True
        daemon_threads = True

    tcp = None
    for _ in range(20):
        try:
            tcp = Listener(("", a.port), Handler)
            break
        except OSError:
            time.sleep(0.5)
    if tcp is None:
        say({"ev": "serve", "ok": False, "why": "port %d is in use" % a.port})
        sys.exit(2)
    threading.Thread(target=beacon, args=(store, a.port), daemon=True).start()
    threading.Thread(target=srv.sweep, daemon=True).start()
    threading.Thread(target=listen, daemon=True).start()
    say({"ev": "serve", "ok": True, "port": a.port})
    signal.signal(signal.SIGTERM, lambda *x: os._exit(0))
    tcp.serve_forever()


class Panel:
    def __init__(self, a):
        self.a = a
        self.store = Store(a.state, a.name, a.port)
        self.jobs = queue.Queue()
        self.stop = threading.Event()
        self.busy = False
        self.dots = a.hidden
        self.waiting = None
        self.grant = ""

    def open(self, peer, timeout=4, key=None, identity=None):
        raw = socket.create_connection((peer["host"], int(peer.get("port") or self.a.port)), timeout=timeout)
        try:
            tls = client_ctx(identity or self.store.load()["id"], key or bytes.fromhex(peer["token"])).wrap_socket(raw)
        except Exception:
            raw.close()
            raise
        tls.settimeout(60)
        return tls

    def ask(self, peer, req, timeout=4):
        req = dict(req)
        req["from"] = self.a.name
        with self.open(peer, timeout) as s:
            send_line(s, req)
            return read_line(s.makefile("rb")) or {"ok": False, "why": "no answer"}

    def probe(self, peer, out):
        state, why = "offline", ""
        try:
            r = self.ask(peer, {"op": "ping"}, 1.5)
            state = "online" if r.get("ok") else "removed"
            if r.get("ok") and r.get("name") and r["name"] != peer.get("name"):
                self.store.touch(peer["id"], name=str(r["name"])[:60])
                peer = dict(peer, name=str(r["name"])[:60])
        except ssl.SSLError:
            state = "removed"
        except OSError as e:
            why = e.strerror or str(e)
        out.append({"id": peer["id"], "name": peer.get("name", ""), "host": peer.get("host", ""), "port": peer.get("port", self.a.port), "state": state, "why": why,
                    "dir": peer.get("dir", ""), "remote": peer.get("remote", "/"), "trust": bool(peer.get("trust"))})

    def scan(self, wait=0.9):
        me = self.store.load()["id"]
        out, seen = [], set()
        try:
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as u:
                u.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
                u.settimeout(0.3)
                targets = {"255.255.255.255"}
                for ip in addresses():
                    targets.add(ip.rsplit(".", 1)[0] + ".255")
                for t in targets:
                    try:
                        u.sendto(MARK, (t, self.a.port))
                    except OSError:
                        pass
                end = now() + wait
                while now() < end:
                    try:
                        data, addr = u.recvfrom(512)
                        o = json.loads(data)
                    except socket.timeout:
                        continue
                    except (OSError, ValueError):
                        continue
                    if not isinstance(o, dict) or not o.get("id") or o["id"] == me or o["id"] in seen:
                        continue
                    seen.add(o["id"])
                    out.append({"id": str(o["id"]), "name": str(o.get("name") or addr[0])[:60], "host": addr[0], "port": int(o.get("port") or self.a.port)})
        except OSError:
            pass
        return out

    def invite(self, on):
        mark = self.store.path + ".open"
        try:
            if on:
                with open(mark, "w"):
                    pass
            elif os.path.exists(mark):
                os.remove(mark)
        except OSError:
            pass

    def peers(self, heal=True):
        d = self.store.load()
        out, threads = [], []
        for p in d["peers"]:
            t = threading.Thread(target=self.probe, args=(p, out), daemon=True)
            t.start()
            threads.append(t)
        for t in threads:
            t.join(3)
        if heal and any(p["state"] == "offline" for p in out):
            found = {f["id"]: f for f in self.scan(0.5)}
            again = []
            for p in out:
                f = found.get(p["id"])
                if p["state"] == "offline" and f and (f["host"] != p["host"] or f["port"] != p["port"]):
                    self.store.touch(p["id"], host=f["host"], port=f["port"])
                    again.append(p["id"])
            if again:
                return self.peers(False)
        order = [p["id"] for p in d["peers"]]
        out.sort(key=lambda p: order.index(p["id"]) if p["id"] in order else 0)
        d = self.store.load()
        say({"ev": "state", "me": {"id": d["id"], "name": self.a.name, "code": d["code"], "port": self.a.port, "addr": addresses()}, "peers": out})

    def add(self, m):
        host, code = str(m.get("host") or "").strip(), "".join(c for c in str(m.get("code") or "") if c.isdigit())
        port = int(m.get("port") or self.a.port)
        if not host or len(code) != 6:
            return say({"ev": "pair", "ok": False, "why": "Type the address and the 6 digit code"})
        me = self.store.load()
        token = secrets.token_hex(32)
        try:
            with self.open({"host": host, "port": port}, 4, pair_key(code), "pair") as s:
                send_line(s, {"op": "pair", "id": me["id"], "name": self.a.name, "port": self.a.port, "token": token})
                r = read_line(s.makefile("rb")) or {}
        except ssl.SSLError:
            return say({"ev": "pair", "ok": False, "why": "Wrong code, or File Sharing is closed on the other computer. After 5 wrong codes, wait one minute"})
        except OSError as e:
            return say({"ev": "pair", "ok": False, "why": "Cannot reach " + host + ": " + (e.strerror or str(e))})
        if not r.get("ok") or not r.get("id"):
            return say({"ev": "pair", "ok": False, "why": str(r.get("why") or "The other computer refused")})
        self.store.put({"id": str(r["id"]), "name": str(r.get("name") or host)[:60], "host": host, "port": port, "token": token})
        say({"ev": "pair", "ok": True, "id": str(r["id"])})
        self.peers()

    def remove(self, m):
        p = self.store.peer(str(m.get("id")))
        if p:
            try:
                self.ask(p, {"op": "unpair"}, 1.5)
            except (OSError, ssl.SSLError):
                pass
            self.store.drop(p["id"])
        self.peers(False)

    def ls(self, m):
        path = home(m.get("path") or self.a.folder)
        try:
            if not os.path.isdir(path):
                path = home("~")
            say({"ev": "ls", "side": "local", "ok": True, "path": path, "items": listing(path, self.dots), "places": spots(self.a.places)})
        except OSError as e:
            say({"ev": "ls", "side": "local", "ok": False, "path": path, "items": [], "why": e.strerror or str(e)})

    def rls(self, m):
        pid, path = str(m.get("id")), str(m.get("path") or "/")
        p = self.store.peer(pid)
        try:
            if not p:
                raise OSError("not paired")
            r = self.ask(p, {"op": "ls", "path": path})
            if not r.get("ok") and path != "/":
                r = self.ask(p, {"op": "ls", "path": "/"})
            if not r.get("ok"):
                raise OSError(str(r.get("why") or "refused"))
            say({"ev": "ls", "side": "remote", "id": pid, "ok": True, "path": r.get("path", "/"), "items": r.get("items") or [], "places": r.get("places") or []})
        except ssl.SSLError:
            say({"ev": "ls", "side": "remote", "id": pid, "ok": False, "path": path, "items": [], "why": "This computer was removed on the other side"})
        except OSError as e:
            say({"ev": "ls", "side": "remote", "id": pid, "ok": False, "path": path, "items": [], "why": e.strerror or str(e)})

    def note(self, kind, state, **kv):
        say(dict({"ev": "job", "kind": kind, "state": state}, **kv))

    def work(self):
        while True:
            m = self.jobs.get()
            self.busy = True
            self.stop.clear()
            self.grant = ""
            kind, p, state, last = m["cmd"], None, "done", {}
            try:
                p = self.store.peer(str(m.get("id")))
                if not p:
                    raise OSError("not paired")
                last = self.send(p, m) if kind == "send" else self.fetch(p, m)
            except ssl.SSLError:
                state = "stop" if self.stop.is_set() else "fail"
                last = {"note": "stopped" if self.stop.is_set() else "This computer was removed on the other side"}
            except OSError as e:
                state = "stop" if self.stop.is_set() else "fail"
                last = {"note": "stopped" if self.stop.is_set() else e.strerror or str(e)}
            if p and self.grant:
                try:
                    self.ask(p, {"op": "end", "grant": self.grant, "state": state}, 2)
                except (OSError, ssl.SSLError):
                    pass
            self.busy = False
            self.note(kind, state, **last)

    def permit(self, p, kind, req):
        self.note(kind, "wait", peer=p.get("name", ""))
        s = self.open(p, 6)
        self.waiting = s
        try:
            s.settimeout(400)
            send_line(s, dict(req, op="ask", kind=kind, **{"from": self.a.name}))
            r = read_line(s.makefile("rb"))
        finally:
            self.waiting = None
            try:
                s.close()
            except OSError:
                pass
        if self.stop.is_set():
            raise OSError("stopped")
        if r is None:
            raise OSError("connection lost")
        if not r.get("ok"):
            why = str(r.get("why") or "refused")
            if why == "unknown request":
                return r
            raise OSError({"declined": "The other computer declined", "no answer": "The other computer did not answer"}.get(why, why))
        self.grant = str(r.get("grant") or "")
        return r

    def halt(self):
        self.stop.set()
        s = self.waiting
        if s:
            try:
                s.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass

    def tick(self, kind, name, at, of, done, total, meter):
        if meter.due(0.1):
            rate = meter.rate(done)
            self.note(kind, "run", name=name, at=at, of=of, done=done, total=total, rate=rate, left=int((total - done) / rate) if rate > 0 else -1)

    def send(self, p, m):
        files, dirs = [], []
        for src in m.get("files") or []:
            a, b = walk(home(src), self.dots)
            files += a
            dirs += b
        to = str(m.get("to") or "/")
        total, done, last = sum(f["s"] for f in files), 0, Meter()
        tops = [os.path.basename(home(x)) for x in (m.get("files") or [])]
        self.permit(p, "send", {"to": to, "count": len(files), "total": total, "names": tops[:6], "more": max(0, len(tops) - 6)})
        self.note("send", "run", name="", at=0, of=len(files), done=0, total=total, rate=0, left=-1)
        for d in dirs:
            r = self.ask(p, {"op": "mkdir", "path": to.rstrip("/") + "/" + d, "grant": self.grant})
            if not r.get("ok"):
                raise OSError(str(r.get("why") or "refused"))
        for i, f in enumerate(files):
            if self.stop.is_set():
                raise OSError("stopped")
            sub = os.path.dirname(f["p"])
            with self.open(p) as s, open(f["f"], "rb") as src:
                rf = s.makefile("rb")
                send_line(s, {"op": "put", "dir": to.rstrip("/") + "/" + sub if sub else to, "name": os.path.basename(f["p"]), "size": f["s"], "time": int(os.path.getmtime(f["f"])), "over": bool(m.get("over")), "from": self.a.name, "grant": self.grant})
                r = read_line(rf) or {}
                if not r.get("ok"):
                    raise OSError(str(r.get("why") or "refused"))
                left = f["s"]
                while left > 0:
                    if self.stop.is_set():
                        raise OSError("stopped")
                    buf = src.read(min(CHUNK, left))
                    if not buf:
                        raise OSError("file got shorter")
                    s.sendall(buf)
                    left -= len(buf)
                    done += len(buf)
                    self.tick("send", f["p"], i + 1, len(files), done, total, last)
                r = read_line(rf) or {}
                if not r.get("ok"):
                    raise OSError(str(r.get("why") or "not saved"))
        return {"at": len(files), "of": len(files), "done": done, "total": total}

    def fetch(self, p, m):
        to = home(m.get("to") or self.a.folder)
        os.makedirs(to, exist_ok=True)
        r = self.permit(p, "get", {"paths": m.get("files") or []})
        if not r.get("ok"):
            r = self.ask(p, {"op": "walk", "paths": m.get("files") or []}, 20)
        if not r.get("ok"):
            raise OSError(str(r.get("why") or "refused"))
        files, dirs = r.get("files") or [], r.get("dirs") or []
        total, done, last = sum(int(f.get("s") or 0) for f in files), 0, Meter()
        self.note("get", "run", name="", at=0, of=len(files), done=0, total=total, rate=0, left=-1)
        for d in dirs:
            parts = [x for x in str(d).split("/") if x not in ("", ".", "..")]
            if parts:
                os.makedirs(os.path.join(to, *parts), exist_ok=True)
        for i, f in enumerate(files):
            if self.stop.is_set():
                raise OSError("stopped")
            parts = [x for x in str(f.get("p")).split("/") if x not in ("", ".", "..")]
            if not parts:
                continue
            folder = os.path.join(to, *parts[:-1])
            os.makedirs(folder, exist_ok=True)
            full = os.path.join(folder, parts[-1]) if m.get("over") else free_name(folder, parts[-1])
            part = full + ".part"
            with self.open(p) as s:
                rf = s.makefile("rb")
                send_line(s, {"op": "get", "path": f.get("f"), "from": self.a.name, "grant": self.grant})
                head = read_line(rf) or {}
                if not head.get("ok"):
                    raise OSError(str(head.get("why") or "refused"))
                left = int(head.get("size") or 0)
                try:
                    with open(part, "wb") as dst:
                        while left > 0:
                            if self.stop.is_set():
                                raise OSError("stopped")
                            buf = rf.read(min(CHUNK, left))
                            if not buf:
                                raise OSError("connection lost")
                            dst.write(buf)
                            left -= len(buf)
                            done += len(buf)
                            self.tick("get", str(f.get("p")), i + 1, len(files), done, total, last)
                    if head.get("time"):
                        os.utime(part, (int(head["time"]), int(head["time"])))
                    os.replace(part, full)
                except OSError:
                    try:
                        os.remove(part)
                    except OSError:
                        pass
                    raise
        return {"at": len(files), "of": len(files), "done": done, "total": total}

    def run(self):
        try:
            ctypes.CDLL("libc.so.6").prctl(1, signal.SIGTERM)
        except OSError:
            pass
        threading.Thread(target=self.work, daemon=True).start()
        signal.signal(signal.SIGTERM, lambda *x: (self.invite(False), os._exit(0)))
        for raw in sys.stdin:
            try:
                m = json.loads(raw)
            except ValueError:
                continue
            if not isinstance(m, dict):
                continue
            c = m.get("cmd")
            try:
                if c == "peers":
                    self.invite(not m.get("away"))
                    threading.Thread(target=self.peers, daemon=True).start()
                elif c == "find":
                    threading.Thread(target=lambda: say({"ev": "found", "list": [f for f in self.scan() if not self.store.peer(f["id"])]}), daemon=True).start()
                elif c == "add":
                    threading.Thread(target=self.add, args=(m,), daemon=True).start()
                elif c == "remove":
                    threading.Thread(target=self.remove, args=(m,), daemon=True).start()
                elif c == "ls":
                    self.ls(m)
                elif c == "rls":
                    threading.Thread(target=self.rls, args=(m,), daemon=True).start()
                elif c == "keep":
                    kv = {k: str(m[k]) for k in ("dir", "remote") if isinstance(m.get(k), str)}
                    if kv and self.store.peer(str(m.get("id"))):
                        self.store.touch(str(m.get("id")), **kv)
                elif c == "trust":
                    if self.store.peer(str(m.get("id"))):
                        self.store.touch(str(m.get("id")), trust=bool(m.get("on")))
                        threading.Thread(target=self.peers, args=(False,), daemon=True).start()
                elif c == "dots":
                    self.dots = bool(m.get("on"))
                elif c in ("send", "get"):
                    if self.busy or not self.jobs.empty():
                        self.note(c, "fail", note="Another transfer is running")
                    else:
                        self.jobs.put(m)
                elif c == "stop":
                    self.halt()
            except (OSError, ValueError) as e:
                say({"ev": "error", "why": str(e)})
        self.invite(False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["serve", "panel"])
    ap.add_argument("--state", required=True)
    ap.add_argument("--port", type=int, default=47800)
    ap.add_argument("--root", default="~")
    ap.add_argument("--folder", default="~/Downloads")
    ap.add_argument("--name", default="")
    ap.add_argument("--hidden", type=int, default=0)
    ap.add_argument("--confirm", type=int, default=1)
    ap.add_argument("--wait", type=int, default=60)
    ap.add_argument("--places", default="[]")
    a = ap.parse_args()
    a.name = (a.name or socket.gethostname() or "computer")[:60]
    a.hidden = bool(a.hidden)
    a.confirm = bool(a.confirm)
    a.wait = max(5, min(300, a.wait))
    try:
        a.places = [str(x) for x in json.loads(a.places)][:24]
    except (ValueError, TypeError):
        a.places = []
    if not hasattr(ssl.SSLContext, "set_psk_server_callback"):
        say({"ev": "serve", "ok": False, "why": "File Sharing needs Python 3.13 or newer"})
        sys.exit(3)
    if a.mode == "serve":
        serve(a)
    else:
        Panel(a).run()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
