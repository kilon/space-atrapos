#!/usr/bin/env python3
"""Patch tracking for the Patcher (Talos > Patcher): everything changed since
the last published patch, and the code review for the next one.

The baseline is the game as it was at the last published patch:
  external/patcher/snapshot/   a copy of every tracked text file (scripts, scenes,
                       shaders, data, docs, tests, tools, project.godot)
  external/patcher/manifest.json  {"patch", "date", "files": {path: md5}, "mtimes":
                       {path: modified time}} for every tracked file, art and
                       sounds included (the Patcher reads it too)
Changes are found by comparing the project with it - however they were made.
external/patcher/pending.md is the plain-language log of what changed and why.

  python3 tools/patch.py status
      What changed since the last patch: modified / new / deleted files
      (text files with lines added and removed).
  python3 tools/patch.py notes-template <notes.json>
      A notes file to fill in: one entry per changed text file, one
      [title, note] per hunk (with the hunk's header to see which is which).
      A hunk can also get explanation bubbles - [title, note, [[at, text]...]]:
      each points at the first diff line containing `at` (added lines first)
      and explains how that part of the code works (the Patcher draws them
      beside the code, with an arrow). Give the code's key parts bubbles.
  python3 tools/patch.py review <notes.json> data/patches/<id>_<name>.json
      Adds the code review (diffs against the snapshot, each hunk with its
      note) to a patch entry. Changed art / sounds are listed without diffs.
  python3 tools/patch.py baseline <patch id>
      After publishing a patch: it joins the open version (the version file
      with "open": true, else the newest - a page for it, its line in the
      summary; see assign_to_version); then the project as it is now becomes
      the new baseline; pending.md is archived as history/<id>.md and emptied.

  python3 tools/patch.py draft <id> <name> "<title>"
      A patch entry drafted from pending.md (data/patches/<id>_<name>.json):
      a step per logged change (its heading, its first paragraph, a diagram of
      what it touched), a summary from the headings - polish what reads badly.
  python3 tools/patch.py review --auto [<notes.json>] data/patches/<file>.json
      As review, but notes may be missing or empty: a file's explanation then
      comes from the pending.md sections that name it, a hunk's title from the
      function it's in. With no notes file, the entry's own review's notes are
      kept for every hunk that hasn't changed since.
  python3 tools/patch.py publish data/patches/<file>.json
      "publish change" in one go (fast - no tests): checks the entry (3+ steps,
      a one-paragraph summary of 100+ characters, diagrams on the canvas), the
      review brought up to date (--auto: written notes kept), baseline, git add -A, commit (its
      title and summary), git push.

Run from the project folder.
"""
import datetime, difflib, hashlib, json, os, re, shutil, sys

ROOT = "."
TRACK = os.path.join("external", "patcher")
SNAP = os.path.join(TRACK, "snapshot")
MANIFEST = os.path.join(TRACK, "manifest.json")
PENDING = os.path.join(TRACK, "pending.md")
TEXT = (".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc", ".json", ".md", ".cfg", ".py", ".godot", ".txt", ".svg")
BINARY = (".png", ".jpg", ".jpeg", ".webp", ".wav", ".ogg", ".mp3", ".ttf", ".otf")
SKIP_DIRS = {".godot", ".git", ".import", "__pycache__"}
ROOT_SKIP = {"build", "export"}   # (build outputs - only at the project's root: scripts/world/build is code)
SKIP_PATHS = {os.path.join("external", "patcher"), os.path.join("external", "claude"), os.path.join("external", "reports"),
              os.path.join("art", "characters"), os.path.join("tests", "fixtures")}   # (the tracking itself; Claude's memory and settings, the reports written for the user - private, never in a patch;
#  the characters' bake and the tests' fixtures - made by tools/bake_characters.gd, not edited)
# Folders of intermediate files, not changes in themselves: raw renders (rebuilt
# from the .blend in minutes) and backups of replaced art.
SKIP_NAMES = {"renders", "previous_art"}   # (keep scripts/editor/patcher.gd's _tracked_files in step with these rules)


def tracked():
    """Every tracked file (relative paths): text and binary assets."""
    out = []
    for root, dirs, files in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not d.startswith(".")
                   and not (d in ROOT_SKIP and os.path.samefile(root, ROOT))
                   and not (d in SKIP_NAMES and os.path.relpath(root, ROOT).startswith("external"))
                   and os.path.relpath(os.path.join(root, d), ROOT) not in SKIP_PATHS]
        for f in files:
            if f.endswith(TEXT + BINARY) and not f.endswith(".import"):
                out.append(os.path.relpath(os.path.join(root, f), ROOT))
    return sorted(out)


def md5(path):
    h = hashlib.md5()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def is_text(path):
    return path.endswith(TEXT)


def lines(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        return fh.read().splitlines()


def changes():
    """[(path, "modified" / "new" / "deleted")] since the baseline."""
    man = json.load(open(MANIFEST))["files"]
    now = tracked()
    out = []
    for p in now:
        if p not in man:
            if p.startswith("data/patches/"):
                continue   # (a patch entry being written is the publication, not a change)
            out.append((p, "new"))
        elif md5(p) != man[p]:
            out.append((p, "modified"))
    for p in man:
        if p not in now:
            out.append((p, "deleted"))
    return sorted(out)


def old_lines(path):
    snap = os.path.join(SNAP, path)
    return lines(snap) if os.path.exists(snap) else []


def hunks(old, new):
    out = []
    for g in difflib.SequenceMatcher(None, old, new, autojunk=False).get_grouped_opcodes(3):
        i1, i2, j1, j2 = g[0][1], g[-1][2], g[0][3], g[-1][4]
        ctx = ""
        for l in range(min(j1, len(new) - 1), -1, -1):
            if new[l].startswith(("func ", "class ", "static func ", "# ", "## ")):
                ctx = new[l].split("(")[0][:60]
                break
        head = ["@@ -%d,%d +%d,%d @@ %s" % (i1 + 1, i2 - i1, j1 + 1, j2 - j1, ctx)]
        body, add, rem = [], 0, 0
        for t, a1, a2, b1, b2 in g:
            if t == "equal":
                body += [" " + l for l in old[a1:a2]]
            if t in ("delete", "replace"):
                body += ["-" + l for l in old[a1:a2]]
                rem += a2 - a1
            if t in ("insert", "replace"):
                body += ["+" + l for l in new[b1:b2]]
                add += b2 - b1
        out.append({"diff": "\n".join(head + body), "added": add, "removed": rem})
    return out


def file_hunks(path, kind):
    if not is_text(path):
        return []
    new = [] if kind == "deleted" else lines(path)
    return hunks(old_lines(path), new)


def cmd_status():
    man = json.load(open(MANIFEST))
    ch = changes()
    print("Changes since patch %s (%s): %d files" % (man.get("patch"), man.get("date"), len(ch)))
    for p, kind in ch:
        if is_text(p):
            hs = file_hunks(p, kind)
            print("  %-9s %-55s +%d -%d" % (kind, p, sum(h["added"] for h in hs), sum(h["removed"] for h in hs)))
        else:
            print("  %-9s %s" % (kind, p))
    if os.path.exists(PENDING):
        sections = [l for l in lines(PENDING) if l.startswith("## ")]
        print("pending.md: %d logged change(s)%s" % (len(sections), "".join("\n  " + s[3:] for s in sections)))


def cmd_notes_template(out):
    notes = {"_intro": "", "_assets": ""}
    for p, kind in changes():
        hs = file_hunks(p, kind)
        notes[p] = {"kind": kind, "explanation": "",
                    "hunks": [[h["diff"].split("\n")[0], ""] for h in hs]}
    json.dump(notes, open(out, "w"), indent=1)
    print("wrote", out, "-", sum(len(v["hunks"]) for k, v in notes.items() if not k.startswith("_")), "hunks to describe")


def cmd_review(notes_path, patch_path, auto=False):
    notes = json.load(open(notes_path)) if notes_path else {}
    if auto:   # (the entry's own review kept where its hunks are unchanged: written notes survive later edits)
        prev = json.load(open(patch_path)).get("review") or {}
        if prev and not notes_path:
            notes["_intro"] = prev.get("intro", "")
            for f in prev.get("files", []):
                by = {h["diff"]: h for h in f.get("hunks", [])}
                cur = file_hunks(f["path"], f.get("kind", "modified")) if os.path.exists(f["path"]) or f.get("kind") == "deleted" else []
                hs = []
                for h in cur:
                    o = by.get(h["diff"])
                    hs.append([o["title"], o["note"]] + ([[[x["at"], x["text"]] for x in o["bubbles"]]] if o.get("bubbles") else [])
                              if o else ["", ""])
                notes[f["path"]] = {"explanation": f.get("explanation", ""), "hunks": hs}
        notes = auto_notes(notes)
    files = []
    for p, kind in changes():
        hs = file_hunks(p, kind)
        meta = notes.get(p)
        if meta is None or not meta.get("explanation"):
            sys.exit("%s (%s): no explanation in the notes" % (p, kind))
        if len(meta.get("hunks", [])) != len(hs):
            sys.exit("%s: %d notes for %d hunks" % (p, len(meta.get("hunks", [])), len(hs)))
        for h, n in zip(hs, meta["hunks"]):
            if not n[0] or not n[1] or n[0].startswith("@@"):
                sys.exit("%s: a hunk without its title / note (%s)" % (p, h["diff"].split("\n")[0]))
            h["title"], h["note"] = n[0], n[1]
            if len(n) > 2 and n[2]:
                lines = [l for l in h["diff"].split("\n") if not l.startswith("@@")]
                for at, _text in n[2]:
                    if not any(at in l for l in lines):
                        sys.exit("%s: a bubble's `at` isn't in its hunk: %r" % (p, at))
                h["bubbles"] = [{"at": at, "text": text} for at, text in n[2]]
        files.append({"path": p, "kind": kind, "explanation": meta["explanation"], "hunks": hs,
                      "added": sum(h["added"] for h in hs), "removed": sum(h["removed"] for h in hs)})
    p = json.load(open(patch_path))
    p["review"] = {"intro": notes.get("_intro", ""), "files": files}
    json.dump(p, open(patch_path, "w"), indent=1)
    print("review added to", patch_path, ":", len(files), "files,", sum(len(f["hunks"]) for f in files), "hunks")


PATCHES = os.path.join("data", "patches")


def pending_sections():
    """pending.md's logged changes: [(heading, body text)]."""
    out = []
    if not os.path.exists(PENDING):
        return out
    cur = None
    for l in lines(PENDING):
        if l.startswith("## "):
            cur = [re.sub(r"^\d{4}-\d\d-\d\d\s*[-:]\s*", "", l[3:]).strip(), []]
            out.append(cur)
        elif cur is not None:
            cur[1].append(l)
    return [(h, "\n".join(b).strip()) for h, b in out]


def _clip(t, n):
    t = " ".join(t.split())
    return t if len(t) <= n else t[:n - 3].rstrip(" ,;:-") + "..."


def _first_para(body, n=420):
    paras = [x for x in re.split(r"\n\s*\n", body) if x.strip() and not x.lstrip().startswith(("Files", "**Files", "```", "|"))]
    t = re.sub(r"[*`]", "", paras[0]) if paras else ""
    m = re.search(r"\bDone(?: \([^)]*\))?:\s*", t)
    if t.lstrip().startswith("Asked") and m:   # (what was done, not the request quoted)
        t = t[m.end():]
        t = t[:1].upper() + t[1:]
    if len(" ".join(t.split())) > n:   # (whole sentences, up to n)
        out = ""
        for sen in re.split(r"(?<=[.!?])\s+", " ".join(t.split())):
            if len(out) + len(sen) + 1 > n:
                break
            out += (" " if out else "") + sen
        t = out or _clip(t, n)
    return " ".join(re.sub(r"^\s*[-*]\s+", "", t).split())


def _paths_in(body):
    found = []
    for m in re.finditer(r"[\w.-]+(?:/[\w.-]+)*\.(?:gd|gdshader|tscn|json|py|md|tres|png|wav|ogg)\b", body):
        f = m.group(0)
        if f not in found:
            found.append(f)
    return found


STROKES = ["cyan", "green", "purple", "gold", "blue", "red"]


def _diagram(head, items):
    """A title over up to 6 labelled boxes, two columns (the Patcher's lint: labels inside, 18 px)."""
    d = [{"t": "text", "at": [500, 40], "text": _clip(head.upper(), 52), "size": 22, "color": "gold", "align": "center", "delay": 0.0}]
    for i, it in enumerate(items[:6]):
        x = 40 if i % 2 == 0 else 520
        y = 110 + (i // 2) * 140
        d.append({"t": "box", "rect": [x, y, 440, 90], "stroke": STROKES[i % len(STROKES)], "label": _clip(it, 34), "size": 18,
                  "delay": round(0.1 + i * 0.2, 2)})
    return d


def cmd_draft(pid, name, title):
    secs = pending_sections()
    steps = []
    for h, body in secs:
        files = list(dict.fromkeys(os.path.basename(f) for f in _paths_in(body)))
        nums = re.findall(r"\b\d+(?:\.\d+)?\s?(?:m/s|ms|m|s|fps|FPS|units|tests?|%)(?=[\s,.;)])", body)
        items = files[:4] + [n for n in nums if n not in files][:6 - min(len(files), 4)]
        if not items:
            items = [_clip(x, 34) for x in re.split(r"[.;:]\s+", _first_para(body, 200)) if x.strip()][:4] or [h]
        steps.append({"title": _clip(h, 70), "text": _first_para(body) or h, "diagram": _diagram(h, items)})
    if len(steps) > 12:   # (many small entries: the first ones whole, the rest as one page)
        rest = steps[11:]
        steps = steps[:11] + [{"title": "And more", "text": _clip("; ".join(s["title"] for s in rest) + ".", 420),
                               "diagram": _diagram("And more", [s["title"] for s in rest])}]
    while len(steps) < 3:   # (test_patcher: 3 steps or more)
        ch = changes()
        if len(steps) == len(secs):
            steps.append({"title": "The files", "text": "%d files changed: %s." % (len(ch), _clip(", ".join(os.path.basename(c[0]) for c in ch), 380)),
                          "diagram": _diagram("The files", [os.path.basename(c[0]) for c in ch])})
        else:
            steps.append({"title": "By the numbers", "text": "%d files changed, %d logged changes." % (len(ch), len(secs)),
                          "diagram": _diagram("By the numbers", ["%d files" % len(ch), "%d changes" % len(secs)])})
    heads = [h for h, _ in secs] or [title]
    summary = _clip(title + ": " + "; ".join(h[0].lower() + h[1:] if h else h for h in heads) + ".", 900)
    if len(summary) <= 100:
        summary += " " + _first_para(secs[0][1] if secs else "", 300)
    entry = {"id": pid, "title": title, "date": datetime.date.today().isoformat(), "summary": summary, "steps": steps}
    path = os.path.join(PATCHES, "%s_%s.json" % (pid, name))
    if os.path.exists(path):
        sys.exit("%s exists - not overwritten" % path)
    json.dump(entry, open(path, "w"), indent=1, ensure_ascii=False)
    print("drafted", path, ":", len(steps), "steps from", len(secs), "logged changes - polish the summary")


def auto_notes(notes=None):
    """Notes for every changed file and hunk - the written ones kept, the rest filled in (review --auto)."""
    notes = dict(notes or {})
    secs = pending_sections()
    for p, kind in changes():
        meta = notes.get(p) or {}
        hs = file_hunks(p, kind)
        if not meta.get("explanation") and p.startswith("data/cyclops/notes/"):
            meta["explanation"] = "Cyclops's notes for %s, rewritten for its changed code." % p[len("data/cyclops/notes/"):-len(".json")]
        if not meta.get("explanation"):
            base = os.path.basename(p)
            why = [h for h, body in secs if p in body or base in body]
            meta["explanation"] = ("%s: %s." % ("New" if kind == "new" else "Deleted" if kind == "deleted" else "Changed",
                                                 "; ".join(why))) if why else \
                {"new": "A new file.", "deleted": "Removed."}.get(kind, "Changed with this patch.")
        given = meta.get("hunks") or []
        out = []
        for i, h in enumerate(hs):
            n = list(given[i]) if i < len(given) and isinstance(given[i], list) else []
            head = h["diff"].split("\n")[0]
            ctx = head.split("@@")[-1].strip()
            if len(n) < 1 or not n[0] or n[0].startswith("@@"):
                n = [ctx or "Lines %s" % head.split("+")[1].split(" ")[0]] + n[1:]
            if len(n) < 2 or not n[1]:
                n = n[:1] + ["+%d -%d lines." % (h["added"], h["removed"])] + n[2:]
            out.append(n)
        meta["hunks"] = out
        meta["kind"] = kind
        notes[p] = meta
    return notes


def check_entry(path):
    e = json.load(open(path))
    probs = []
    if len(e.get("steps", [])) < 3:
        probs.append("fewer than 3 steps")
    sm = str(e.get("summary", ""))
    if len(sm) <= 100 or "\n" in sm:
        probs.append("the summary: one paragraph over 100 characters")
    for i, st in enumerate(e.get("steps", [])):
        if not st.get("title") or not st.get("text") or not st.get("diagram"):
            probs.append("step %d: a title, text and diagram" % (i + 1))
        for el in st.get("diagram", []):
            pts = [el.get("at")] if el.get("at") else []
            if el.get("rect"):
                r = el["rect"]
                pts += [[r[0], r[1]], [r[0] + r[2], r[1] + r[3]]]
            if any(not (0 <= q[0] <= 1000 and 0 <= q[1] <= 560) for q in pts if q):
                probs.append("step %d: an element off the 1000 x 560 canvas" % (i + 1))
            if int(el.get("size", 18)) < 16:
                probs.append("step %d: text under 16" % (i + 1))
    return e, probs


def cmd_publish(path):
    import subprocess
    e, probs = check_entry(path)
    if probs:
        sys.exit("not published - %s: %s" % (path, "; ".join(sorted(set(probs)))))
    cmd_review(None, path, auto=True)   # (always up to date: its written notes kept for unchanged hunks)
    cmd_baseline(str(e["id"]))
    subprocess.run(["git", "add", "-A"], check=True)
    msg = "Patch %s - %s\n\n%s\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>\n" % (e["id"], e["title"], e["summary"])
    subprocess.run(["git", "commit", "-q", "-F", "-"], input=msg, text=True, check=True)
    subprocess.run(["git", "push", "-q"], check=True)
    print("published patch %s: committed and pushed (%s)" % (e["id"],
          subprocess.run(["git", "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()))


def open_version():
    """The version new patches go into: the version file marked "open": true,
    else the newest version. (path, data) or (None, None)."""
    best = None
    for f in sorted(os.listdir(PATCHES)):
        if not (f.startswith("version_") and f.endswith(".json")):
            continue
        path = os.path.join(PATCHES, f)
        v = json.load(open(path))
        key = tuple(int(x) for x in str(v.get("id", "0")).split(".") if x.isdigit())
        if v.get("open"):
            return path, v
        if best is None or key > best[0]:
            best = (key, path, v)
    return (best[1], best[2]) if best else (None, None)


VERSION_SIZE = 24   # patches in a version: the 25th starts a new one (the user's rule, 2026-12-03)


def new_version(old_path, old, first_title):
    """The open version is full (VERSION_SIZE patches): a new one after it - id + 0.01, named after its first
    patch, open - and the old one closed. (path, data)."""
    num = round(float(old.get("id", "0")) + 0.01, 2)
    vid = "%.2f" % num
    title = first_title or ("Version " + vid)
    slug = re.sub(r"[^a-z0-9]+", "_", title.lower()).strip("_")
    path = os.path.join(PATCHES, "version_%s_%s.json" % (vid, slug))
    v = {"kind": "version", "id": vid, "title": title, "date": datetime.date.today().isoformat(),
         "summary": "Version %s follows version %s." % (vid, old.get("id", "")), "patches": [], "steps": [], "open": True}
    old.pop("open", None)
    json.dump(old, open(old_path, "w"), indent=1, ensure_ascii=False)
    json.dump(v, open(path, "w"), indent=1, ensure_ascii=False)
    print("version %s full (%d patches): version %s started (%s)" % (old.get("id"), VERSION_SIZE, vid, os.path.basename(path)))
    return path, v


def assign_to_version(patch_id):
    """A patch being published joins the open version (unless it's in a
    version already): its id, a page (its title, its steps as badges, its
    summary's opening), and a line in the version's summary. A version holds
    VERSION_SIZE patches: when the open one is full, a new one is started."""
    patch_file = next((f for f in os.listdir(PATCHES) if f.startswith(patch_id + "_") and f.endswith(".json")), None)
    if patch_file is None:
        return
    for f in os.listdir(PATCHES):
        if f.startswith("version_") and f.endswith(".json"):
            if patch_id in json.load(open(os.path.join(PATCHES, f))).get("patches", []):
                return
    path, v = open_version()
    if path is None:
        return
    p = json.load(open(os.path.join(PATCHES, patch_file)))
    title = p.get("title", patch_id)
    if len(v.get("patches", [])) >= VERSION_SIZE:
        path, v = new_version(path, v, title)
    sentences = p.get("summary", "").replace("\n", " ").split(". ")
    text = ". ".join(sentences[:2]).strip()
    text = text if text.endswith(".") else text + "."
    diagram = [{"t": "box", "rect": [200, 40, 600, 80], "label": "PATCH %s\n%s" % (patch_id, title), "size": 18, "stroke": "gold"}]
    for i, st in enumerate(p.get("steps", [])[:6]):
        diagram.append({"t": "badge", "at": [210 + (i % 3) * 290, 200 + (i // 3) * 90], "text": st.get("title", "")[:34],
                        "color": ["cyan", "green", "purple", "gold", "red", "blue"][i % 6], "size": 15, "delay": 0.3 + 0.15 * i})
    if len(p.get("steps", [])) > 6:
        diagram.append({"t": "text", "at": [500, 400], "text": "... and %d more steps" % (len(p["steps"]) - 6), "size": 15, "color": "dim", "align": "center"})
    v.setdefault("patches", []).append(patch_id)
    v.setdefault("steps", []).append({"patch": patch_id, "title": "Patch %s - %s" % (patch_id, title), "text": text, "diagram": diagram})
    first = len(v["patches"]) == 1
    v["summary"] = v.get("summary", "").rstrip() + (" It starts with %s (patch %s)." if first else " Then %s (patch %s).") % (title[0].lower() + title[1:] if title else title, patch_id)
    json.dump(v, open(path, "w"), indent=1, ensure_ascii=False)
    print("version %s: patch %s added (%s)" % (v.get("id"), patch_id, os.path.basename(path)))


def cmd_baseline(patch_id):
    # Into the open version first (the baseline then includes it).
    assign_to_version(patch_id)
    # The log of what went into this patch is kept: history/<id>.md.
    if os.path.exists(PENDING):
        os.makedirs(os.path.join(TRACK, "history"), exist_ok=True)
        shutil.copy2(PENDING, os.path.join(TRACK, "history", "%s.md" % patch_id))
    if os.path.exists(SNAP):
        shutil.rmtree(SNAP)
    files = {}
    times = {}
    for p in tracked():
        files[p] = md5(p)
        times[p] = int(os.path.getmtime(p))
        if is_text(p):
            dst = os.path.join(SNAP, p)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copy2(p, dst)
    json.dump({"patch": patch_id, "date": datetime.date.today().isoformat(), "files": files, "mtimes": times},
              open(MANIFEST, "w"), indent=0)
    with open(PENDING, "w") as fh:
        fh.write("# Pending changes (since patch %s, %s)\n" % (patch_id, datetime.date.today().isoformat()))
    print("baseline: patch", patch_id, "-", len(files), "files tracked; pending.md emptied")


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a or a[0] not in ("status", "notes-template", "review", "baseline", "draft", "publish"):
        print(__doc__)
        sys.exit(1)
    if a[0] == "review" and "--auto" in a:
        r = [x for x in a[1:] if x != "--auto"]
        cmd_review(r[0] if len(r) > 1 else None, r[-1], auto=True)
    else:
        {"status": lambda: cmd_status(), "notes-template": lambda: cmd_notes_template(a[1]),
         "review": lambda: cmd_review(a[1], a[2]), "baseline": lambda: cmd_baseline(a[1]),
         "draft": lambda: cmd_draft(a[1], a[2], a[3]), "publish": lambda: cmd_publish(a[1])}[a[0]]()
