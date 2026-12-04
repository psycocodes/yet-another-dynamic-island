#!/usr/bin/env python3
"""Today/Later tasks in the Obsidian vault, for the island.

Usage: tasks.py list | add TEXT | toggle N | delete N | later N | test
Only the "## Today" section of Daily/YYYY-MM-DD.md is touched; the rest of the
note stays byte-identical. N is the index into the `tasks` list printed by `list`.
"""
import json, os, re, sys, tempfile, datetime

VAULT = os.environ.get("ISLAND_VAULT", "")  # your Obsidian vault; unset = tasks card shows a hint
MAX = 3  # the "max 3 a day" rule from the daily template
TASK = re.compile(r"^- \[( |x|X)\] ?(.*)$")


def note_path(vault, day):
    return os.path.join(vault, "Daily", day + ".md")


def write_atomic(path, text):
    # the vault is synced (Syncthing), so never leave a half-written file behind
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".island-")
    with os.fdopen(fd, "w") as f:
        f.write(text)
    os.replace(tmp, path)


def create_note(vault, day):
    """Same as obsidian-note.sh: copy Templates/Daily.md with the date filled in."""
    path = note_path(vault, day)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    try:
        tpl = open(os.path.join(vault, "Templates", "Daily.md")).read()
    except FileNotFoundError:
        tpl = "# {{date:YYYY-MM-DD}}\n\n## Today (max 3)\n- [ ] \n\n## Notes\n\n\n## End of day\n"
    write_atomic(path, tpl.replace("{{date:YYYY-MM-DD}}", day))


def today_section(lines):
    """(start, end) line indexes of the body under '## Today', or None."""
    start = next((i + 1 for i, l in enumerate(lines) if l.startswith("## Today")), None)
    if start is None:
        return None
    end = next((i for i in range(start, len(lines)) if lines[i].startswith("#")), len(lines))
    return start, end


def parse(text):
    """-> (lines, section, tasks); a task is (line_index, done, text). Blank '- [ ] ' slots are skipped."""
    lines = text.split("\n")
    sec = today_section(lines)
    tasks = []
    if sec:
        for i in range(*sec):
            m = TASK.match(lines[i])
            if m and m.group(2).strip():
                tasks.append((i, m.group(1) != " ", m.group(2).strip()))
    return lines, sec, tasks


def load(vault, day):
    try:
        return open(note_path(vault, day)).read()
    except FileNotFoundError:
        return None


def listing(vault, day):
    text = load(vault, day)
    tasks = parse(text)[2] if text is not None else []
    return {"date": day, "exists": text is not None, "max": MAX,
            "tasks": [{"text": t, "done": d} for _, d, t in tasks]}


def run(cmd, arg, vault, day):
    path = note_path(vault, day)
    if cmd == "list":
        return listing(vault, day)
    if cmd == "add":
        arg = " ".join(arg.split())  # one line, no newlines smuggled into the note
        if not arg:
            raise SystemExit("empty task")
        if load(vault, day) is None:
            create_note(vault, day)
        lines, sec, tasks = parse(load(vault, day))
        if len(tasks) >= MAX:
            raise SystemExit(f"already {MAX} tasks today")
        if sec is None:  # note without a Today section: add one at the end
            lines += ["", "## Today (max 3)", ""]
            sec = (len(lines) - 1, len(lines))
        # fill the first blank slot, else insert after the last task line
        blank = next((i for i in range(*sec) if TASK.match(lines[i]) and not TASK.match(lines[i]).group(2).strip()), None)
        if blank is not None:
            lines[blank] = "- [ ] " + arg
        else:
            at = tasks[-1][0] + 1 if tasks else sec[0]
            lines.insert(at, "- [ ] " + arg)
        write_atomic(path, "\n".join(lines))
        return listing(vault, day)
    # the rest take an index
    text = load(vault, day)
    if text is None:
        raise SystemExit("no note today")
    lines, _, tasks = parse(text)
    n = int(arg)
    if not 0 <= n < len(tasks):
        raise SystemExit("no such task")
    i, done, t = tasks[n]
    if cmd == "toggle":
        lines[i] = ("- [ ] " if done else "- [x] ") + t
    elif cmd in ("delete", "later"):
        del lines[i]
        if cmd == "later":  # append to Later.md first, so a crash can't lose the task
            lp = os.path.join(vault, "Later.md")
            old = open(lp).read() if os.path.exists(lp) else ""
            write_atomic(lp, old + ("" if old.endswith("\n") or not old else "\n") + "- " + t + "\n")
    else:
        raise SystemExit("unknown command " + cmd)
    write_atomic(path, "\n".join(lines))
    return listing(vault, day)


def selftest():
    d = tempfile.mkdtemp()
    os.makedirs(os.path.join(d, "Templates"))
    open(os.path.join(d, "Templates", "Daily.md"), "w").write(
        "# {{date:YYYY-MM-DD}}\n\n## Today (max 3)\n- [ ] \n- [ ] \n- [ ] \n\n## Notes\nkeep me\n\n## End of day\nbye\n")
    open(os.path.join(d, "Later.md"), "w").write("*header*")
    day = "2026-01-02"
    assert run("list", None, d, day) == {"date": day, "exists": False, "max": 3, "tasks": []}
    r = run("add", "write  tests\nnow", d, day)
    assert r["tasks"] == [{"text": "write tests now", "done": False}], r
    run("add", "b", d, day); run("add", "c", d, day)
    try:
        run("add", "d", d, day); assert False, "4th task allowed"
    except SystemExit:
        pass
    assert run("toggle", "1", d, day)["tasks"][1]["done"]
    assert not run("toggle", "1", d, day)["tasks"][1]["done"]
    assert [t["text"] for t in run("later", "0", d, day)["tasks"]] == ["b", "c"]
    assert open(os.path.join(d, "Later.md")).read() == "*header*\n- write tests now\n"
    assert [t["text"] for t in run("delete", "1", d, day)["tasks"]] == ["b"]
    body = open(note_path(d, day)).read()
    assert body.endswith("## Notes\nkeep me\n\n## End of day\nbye\n"), body  # untouched
    # note without heading and with no blank slots (like 2026-11-24.md)
    open(note_path(d, "x"), "w").write("\n## Today (max 3)\n- [ ] a\n\n## Notes\n")
    assert run("add", "z", d, "x")["tasks"][1]["text"] == "z"
    assert open(note_path(d, "x")).read() == "\n## Today (max 3)\n- [ ] a\n- [ ] z\n\n## Notes\n"
    print("ok")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "test":
        selftest()
    else:
        day = datetime.date.today().isoformat()
        if not VAULT:
            print(json.dumps({"error": "set ISLAND_VAULT to your Obsidian vault path"}))
            sys.exit(1)
        try:
            print(json.dumps(run(cmd, sys.argv[2] if len(sys.argv) > 2 else None, VAULT, day)))
        except SystemExit as e:
            print(json.dumps({"error": str(e)}))
            sys.exit(1)
