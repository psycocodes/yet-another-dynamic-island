#!/usr/bin/env python3
"""Shelf for the island: recent files (downloads, screenshots, things the phone sent, files on the
clipboard) and pinned files, for dragging into browsers.

Usage: shelf.py list | pin PATH... | unpin PATH | test
Pinned paths live in ~/.local/share/island/pinned.txt (one per line); missing files are dropped.
"""
import json, os, subprocess, sys, tempfile
from urllib.parse import unquote, urlparse

HOME = os.path.expanduser("~")
SOURCES = [("Downloads", "download"), ("Screenshots", "screenshot"), ("kdeconnect-storage", "phone")]
PINS = os.path.join(HOME, ".local/share/island/pinned.txt")
PARTIAL = (".part", ".crdownload", ".tmp", ".download")
KINDS = {"image": (".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg", ".avif"),
         "video": (".mp4", ".mkv", ".webm", ".mov"), "pdf": (".pdf",),
         "archive": (".zip", ".tar", ".gz", ".xz", ".7z", ".rar", ".zst"),
         "doc": (".doc", ".docx", ".odt", ".txt", ".md", ".ppt", ".pptx", ".xls", ".xlsx", ".csv")}


def kind(path):
    if os.path.isdir(path):
        return "folder"
    ext = os.path.splitext(path)[1].lower()
    return next((k for k, exts in KINDS.items() if ext in exts), "other")


def item(path, source):
    return {"path": path, "name": os.path.basename(path.rstrip("/")), "kind": kind(path),
            "source": source, "mtime": os.path.getmtime(path)}


def clipboard_files():
    """Files currently copied (e.g. Ctrl+C in Nautilus) - text/uri-list on the clipboard."""
    try:
        types = subprocess.run(["wl-paste", "--list-types"], capture_output=True, text=True, timeout=1).stdout.split()
        if "text/uri-list" not in types:
            return []
        out = subprocess.run(["wl-paste", "-t", "text/uri-list", "-n"], capture_output=True, text=True, timeout=1).stdout
    except (OSError, subprocess.TimeoutExpired):
        return []
    paths = [unquote(urlparse(l.strip()).path) for l in out.splitlines() if l.startswith("file://")]
    return [p for p in paths if os.path.exists(p)]


def read_pins(pins=PINS):
    try:
        return [l.rstrip("\n") for l in open(pins) if l.strip()]
    except FileNotFoundError:
        return []


def write_pins(paths, pins=PINS):
    os.makedirs(os.path.dirname(pins), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(pins))
    with os.fdopen(fd, "w") as f:
        f.write("".join(p + "\n" for p in paths))
    os.replace(tmp, pins)


def listing(home=HOME, pins=PINS, clip=None, limit=20):
    pinned = [p for p in read_pins(pins) if os.path.exists(p)]
    recent = []
    for sub, source in SOURCES:
        d = os.path.join(home, sub)
        try:
            names = os.listdir(d)
        except OSError:
            continue
        for n in names:
            p = os.path.join(d, n)
            if n.startswith(".") or n.endswith(PARTIAL):
                continue
            recent.append(item(p, source))
    recent.sort(key=lambda x: -x["mtime"])
    clip = clipboard_files() if clip is None else clip
    seen = set(pinned)
    out = [item(p, "clipboard") for p in clip if p not in seen]
    seen |= {x["path"] for x in out}
    out += [x for x in recent if x["path"] not in seen]
    return {"pinned": [item(p, "pinned") for p in pinned], "recent": out[:limit]}


def selftest():
    h = tempfile.mkdtemp()
    pins = os.path.join(h, "pins.txt")
    for sub in ("Downloads", "Screenshots"):
        os.makedirs(os.path.join(h, sub))
    def touch(rel, t):
        p = os.path.join(h, rel); open(p, "w").close(); os.utime(p, (t, t)); return p
    a = touch("Downloads/a.pdf", 100); b = touch("Screenshots/b.png", 200)
    touch("Downloads/c.zip.part", 300); touch("Downloads/.hidden", 400)
    r = listing(h, pins, clip=[])
    assert [x["name"] for x in r["recent"]] == ["b.png", "a.pdf"], r
    assert r["recent"][0]["kind"] == "image" and r["recent"][1]["kind"] == "pdf"
    write_pins([a, "/nonexistent/x"], pins)
    r = listing(h, pins, clip=[b])
    assert [x["name"] for x in r["pinned"]] == ["a.pdf"]  # missing pin dropped
    assert [(x["name"], x["source"]) for x in r["recent"]] == [("b.png", "clipboard")], r  # pinned not repeated
    print("ok")


if __name__ == "__main__":
    cmd, args = (sys.argv[1] if len(sys.argv) > 1 else "list"), sys.argv[2:]
    if cmd == "test":
        selftest()
        sys.exit()
    if cmd == "pin":
        pins = read_pins()
        for p in args:
            p = unquote(urlparse(p).path) if p.startswith("file://") else p
            if os.path.exists(p) and p not in pins:
                pins.insert(0, p)
        write_pins(pins)
    elif cmd == "unpin":
        write_pins([p for p in read_pins() if p not in args])
    print(json.dumps(listing()))
