#!/usr/bin/env python3
"""Calendar feed for the island.

Usage: cal.py [YYYY-MM] | add (URL on stdin) | test
Reads iCal URLs (one per line, '#' comments) from ~/.local/share/island/calendars.txt
(kept out of ~/.config so a dotfiles push can't leak the secret URLs),
caches each feed in ~/.cache/island/, and prints JSON:
  {"month": "YYYY-MM", "busy": ["YYYY-MM-DD", ...], "today": [...], "tomorrow": [...], "error": ""}
Each event: {"title", "start": "HH:MM" or "", "end", "allDay", "cal"} with cal = feed index.
"""
import datetime as dt, hashlib, json, os, re, sys, urllib.parse, urllib.request
from dateutil import rrule, tz

CONF = os.path.expanduser("~/.local/share/island/calendars.txt")
CACHE = os.path.expanduser("~/.cache/island")
LOCAL = tz.tzlocal()


def unfold(text):
    return re.sub(r"\r?\n[ \t]", "", text).splitlines()


def parse_dt(value, params):
    """-> (aware datetime, all_day)"""
    if params.get("VALUE") == "DATE" or re.fullmatch(r"\d{8}", value):
        d = dt.datetime.strptime(value[:8], "%Y%m%d")
        return d.replace(tzinfo=LOCAL), True
    d = dt.datetime.strptime(value.rstrip("Z")[:15], "%Y%m%dT%H%M%S")
    if value.endswith("Z"):
        return d.replace(tzinfo=tz.UTC), False
    return d.replace(tzinfo=tz.gettz(params.get("TZID")) or LOCAL), False


def events(text):
    """Yield dicts for each VEVENT: uid, summary, start, end, allday, rrule, exdates, recid, cancelled."""
    ev = None
    for line in unfold(text):
        if line == "BEGIN:VEVENT":
            ev = {"exdates": [], "rrule": None, "recid": None, "summary": "", "end": None, "cancelled": False}
            continue
        if ev is None:
            continue
        if line == "END:VEVENT":
            if "start" in ev:
                yield ev
            ev = None
            continue
        if ":" not in line:
            continue
        head, value = line.split(":", 1)
        name, *ps = head.split(";")
        params = dict(p.split("=", 1) for p in ps if "=" in p)
        if name == "SUMMARY":
            ev["summary"] = value.replace("\\,", ",").replace("\\;", ";").replace("\\n", " ").replace("\\\\", "\\")
        elif name == "UID":
            ev["uid"] = value
        elif name == "DTSTART":
            ev["start"], ev["allday"] = parse_dt(value, params)
        elif name == "DTEND":
            ev["end"] = parse_dt(value, params)[0]
        elif name == "RRULE":
            ev["rrule"] = value
        elif name == "EXDATE":
            ev["exdates"] += [parse_dt(v, params)[0] for v in value.split(",")]
        elif name == "RECURRENCE-ID":
            ev["recid"] = parse_dt(value, params)[0]
        elif name == "STATUS" and value == "CANCELLED":
            ev["cancelled"] = True


def expand(e, lo, hi):
    """Recurrence starts in [lo, hi). Expanded in wall-clock time of DTSTART's zone
    (keeps 9:00 at 9:00 across DST, and accepts date-only UNTIL as Google writes it)."""
    zone = e["start"].tzinfo
    naive = lambda d: d.astimezone(zone).replace(tzinfo=None)
    rule = rrule.rrulestr(re.sub(r"(UNTIL=\d{8}(T\d{6})?)Z", r"\1", e["rrule"]),
                          dtstart=naive(e["start"]), forceset=True)
    for x in e["exdates"]:
        rule.exdate(naive(x))
    return [s.replace(tzinfo=zone) for s in rule.between(naive(lo), naive(hi), inc=True)]


def occurrences(text, lo, hi):
    """Expand recurring events; yield (start, end, allday, summary) overlapping [lo, hi)."""
    evs = list(events(text))
    overridden = {(e.get("uid"), e["recid"]) for e in evs if e["recid"]}
    for e in evs:
        dur = (e["end"] - e["start"]) if e["end"] else dt.timedelta(days=1 if e["allday"] else 0)
        if e["rrule"] and not e["recid"]:
            starts = expand(e, lo - dur - dt.timedelta(days=1), hi)
        else:
            starts = [e["start"]]
        for s in starts:
            if e["rrule"] and (e.get("uid"), s) in overridden:
                continue
            if e["cancelled"]:
                continue
            end = s + dur
            if s < hi and (end > lo or (dur == dt.timedelta(0) and s >= lo)):
                yield s, end, e["allday"], e["summary"]


def fetch(url):
    """Feed text; falls back to the cached copy when offline."""
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, "cal-" + hashlib.sha1(url.encode()).hexdigest()[:12] + ".ics")
    try:
        age = dt.datetime.now().timestamp() - os.path.getmtime(path)
    except OSError:
        age = None
    if age is None or age > 600:  # refetch at most every 10 min
        try:
            with urllib.request.urlopen(url, timeout=10) as r:
                data = r.read().decode("utf-8", "replace")
            with open(path + ".tmp", "w") as f:
                f.write(data)
            os.replace(path + ".tmp", path)
            return data, ""
        except Exception as err:  # noqa: BLE001 - any network error -> use cache
            if age is None:
                return "", f"fetch failed: {type(err).__name__}"
    return open(path).read(), ""


def build(feeds, month, now):
    """Events per day for the month's grid (±1 week) and the next 15 days (schedule view).
    Each day: [{title, allDay, start, end, cal, s, e}] where s/e are minutes into that day (for the week grid)."""
    first = dt.datetime(month.year, month.month, 1, tzinfo=LOCAL)
    nxt = (first + dt.timedelta(days=32)).replace(day=1)
    today = dt.datetime(now.year, now.month, now.day, tzinfo=LOCAL)
    lo = min(first - dt.timedelta(days=7), today)
    hi = max(nxt + dt.timedelta(days=7), today + dt.timedelta(days=15))
    days = {}
    for ci, text in enumerate(feeds):
        for s, e, allday, title in occurrences(text, lo, hi):
            s, e = s.astimezone(LOCAL), e.astimezone(LOCAL)
            d = s.date()
            last = (e - dt.timedelta(seconds=1)).date() if e > s else d
            while d <= last:  # multi-day events appear on every day they cover
                if lo.date() <= d < hi.date():
                    day0 = dt.datetime(d.year, d.month, d.day, tzinfo=LOCAL)
                    days.setdefault(d.isoformat(), []).append({
                        "title": title or "(no title)", "allDay": allday, "cal": ci,
                        "start": "" if allday else s.strftime("%H:%M"),
                        "end": "" if allday else e.strftime("%H:%M"),
                        "s": 0 if allday else max(0, int((s - day0).total_seconds() // 60)),
                        "e": 1440 if allday else min(1440, int((e - day0).total_seconds() // 60))})
                d += dt.timedelta(days=1)
    for evs in days.values():
        evs.sort(key=lambda x: (not x["allDay"], x["s"], x["title"]))
    iso = lambda off: (today + dt.timedelta(days=off)).date().isoformat()
    month_days = sorted(k for k in days if k.startswith(first.strftime("%Y-%m")))
    strip = lambda evs: [{k: v for k, v in x.items() if k not in ("s", "e")} for x in evs]
    return {"month": first.strftime("%Y-%m"), "busy": month_days, "days": days,
            "today": strip(days.get(iso(0), [])), "tomorrow": strip(days.get(iso(1), []))}


# Google Calendar's palette; calendars get these in order until you pick one (tap the dot in the island)
GOOGLE = ["#039be5", "#33b679", "#f4511e", "#8e24aa", "#e67c73", "#f6bf26", "#3f51b5", "#0b8043",
          "#d50000", "#7986cb", "#795548", "#616161"]
COLORS = os.path.expanduser("~/.local/share/island/calendar-colors.json")
HIDDEN = os.path.expanduser("~/.local/share/island/calendar-hidden.json")  # ids toggled off in the island


def cal_id(url):
    m = re.search(r"/ical/([^/]+)/", url)
    return urllib.parse.unquote(m.group(1)) if m else url


def load_hidden():
    try:
        return set(json.load(open(HIDDEN)))
    except (OSError, ValueError):
        return set()


def meta(urls, feeds, colors, hidden=frozenset()):
    """[{id, name, color}] per feed: name from X-WR-CALNAME, colour = saved choice or Google palette."""
    out = []
    for i, (u, text) in enumerate(zip(urls, feeds)):
        m = re.search(r"^X-WR-CALNAME:(.*)$", text, re.M)
        cid = cal_id(u)
        out.append({"id": cid, "name": (m.group(1).strip() if m else cid),
                    "color": colors.get(cid, GOOGLE[i % len(GOOGLE)]), "hidden": cid in hidden})
    return out


def load_colors():
    try:
        return json.load(open(COLORS))
    except (OSError, ValueError):
        return {}


SAMPLE = """BEGIN:VCALENDAR\r
BEGIN:VEVENT\r
UID:a\r
DTSTART;TZID=Asia/Kolkata:20260105T090000\r
DTEND;TZID=Asia/Kolkata:20260105T100000\r
RRULE:FREQ=WEEKLY;BYDAY=MO,WE\r
EXDATE;TZID=Asia/Kolkata:20260107T090000\r
SUMMARY:Class\\, maths\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:a\r
RECURRENCE-ID;TZID=Asia/Kolkata:20260112T090000\r
DTSTART;TZID=Asia/Kolkata:20260112T110000\r
DTEND;TZID=Asia/Kolkata:20260112T120000\r
SUMMARY:Class moved\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:b\r
DTSTART;VALUE=DATE:20260113\r
DTEND;VALUE=DATE:20260115\r
SUMMARY:Trip with a very long\r
  folded name\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:c\r
DTSTART:20260112T033000Z\r
DTEND:20260112T040000Z\r
SUMMARY:UTC call\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:d\r
DTSTART;VALUE=DATE:20260102\r
DTEND;VALUE=DATE:20260103\r
RRULE:FREQ=WEEKLY;UNTIL=20260109\r
SUMMARY:Fri\r
END:VEVENT\r
END:VCALENDAR\r
"""


def add(url, conf=None):
    """Append one iCal URL (validated, de-duplicated) to the calendars file; -> {"ok", "error", "count"}."""
    conf = conf or CONF
    url = url.strip()
    if url.startswith("webcal://"):
        url = "https://" + url[len("webcal://"):]
    if not re.fullmatch(r"https://[^\s]{8,2000}", url) or not re.search(r"ical|\.ics", url, re.I):
        return {"ok": False, "error": "Clipboard isn't an iCal link", "count": 0}
    os.makedirs(os.path.dirname(conf), mode=0o700, exist_ok=True)
    try:
        urls = [l.strip() for l in open(conf) if l.strip() and not l.startswith("#")]
    except FileNotFoundError:
        urls = []
    if url in urls:
        return {"ok": False, "error": "Already added", "count": len(urls)}
    fd = os.open(conf, os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o600)
    with os.fdopen(fd, "a") as f:
        f.write(url + "\n")
    return {"ok": True, "error": "", "count": len(urls) + 1}


def selftest():
    global LOCAL
    LOCAL = tz.gettz("Asia/Kolkata")
    r = build([SAMPLE], dt.date(2026, 1, 1), dt.datetime(2026, 1, 12, 8, 0))
    assert r["days"]["2026-01-12"][0]["s"] == 9 * 60 and r["days"]["2026-01-13"][0]["e"] == 1440, r["days"]
    assert r["busy"] == ["2026-01-02", "2026-01-05", "2026-01-09", "2026-01-12", "2026-01-13", "2026-01-14",
                         "2026-01-19", "2026-01-21", "2026-01-26", "2026-01-28"], r["busy"]  # 7th excluded
    assert [(e["start"], e["title"]) for e in r["today"]] == [("09:00", "UTC call"), ("11:00", "Class moved")], r["today"]
    assert r["tomorrow"] == [{"title": "Trip with a very long folded name", "allDay": True, "start": "", "end": "", "cal": 0}], r["tomorrow"]
    import tempfile
    conf = os.path.join(tempfile.mkdtemp(), "sub", "c.txt")
    assert not add("hello", conf)["ok"]
    assert not add("https://example.com/page", conf)["ok"]
    assert add("webcal://calendar.google.com/calendar/ical/x%40g.com/private-ab/basic.ics", conf) == {"ok": True, "error": "", "count": 1}
    assert add("https://calendar.google.com/calendar/ical/x%40g.com/private-ab/basic.ics\n", conf)["error"] == "Already added"
    assert oct(os.stat(conf).st_mode & 0o777) == "0o600"
    print("ok")


if __name__ == "__main__":
    if sys.argv[1:] == ["test"]:
        selftest()
        sys.exit()
    if sys.argv[1:2] == ["color"] and len(sys.argv) == 4:  # color <calendar id> <#rrggbb>
        if not re.fullmatch(r"#[0-9a-fA-F]{6}", sys.argv[3]):
            sys.exit("bad colour")
        c = load_colors(); c[sys.argv[2]] = sys.argv[3]
        os.makedirs(os.path.dirname(COLORS), exist_ok=True)
        with open(COLORS + ".tmp", "w") as f:
            json.dump(c, f)
        os.replace(COLORS + ".tmp", COLORS)
        sys.exit()
    if sys.argv[1:2] == ["toggle"] and len(sys.argv) == 3:  # toggle <calendar id>: show/hide its events
        h = load_hidden() ^ {sys.argv[2]}
        os.makedirs(os.path.dirname(HIDDEN), exist_ok=True)
        with open(HIDDEN + ".tmp", "w") as f:
            json.dump(sorted(h), f)
        os.replace(HIDDEN + ".tmp", HIDDEN)
        sys.exit()
    if sys.argv[1:] == ["add"]:
        print(json.dumps(add(sys.stdin.read(4096))))
        sys.exit()
    os.umask(0o077)  # cached feeds hold the whole schedule: owner-only
    now = dt.datetime.now()
    month = dt.datetime.strptime(sys.argv[1], "%Y-%m").date() if len(sys.argv) > 1 else now.date()
    urls, err = [], ""
    try:
        urls = [l.strip() for l in open(CONF) if l.strip() and not l.startswith("#")]
    except FileNotFoundError:
        err = "no calendars"
    feeds = []
    for u in urls:
        text, e = fetch(u)
        feeds.append(text)
        err = err or e
    hidden = load_hidden()
    out = build(["" if cal_id(u) in hidden else t for u, t in zip(urls, feeds)], month, now)  # hidden: no events
    out["error"] = err
    out["calendars"] = len(urls)
    out["cals"] = meta(urls, feeds, load_colors(), hidden)
    print(json.dumps(out))
