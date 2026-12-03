#!/usr/bin/env python3
"""Cyclops's written notes: what each block of a script is for, how it works, why, how to change it.

The notes live in data/cyclops/notes/<script path under res://>.json (CyNotes):

    {"file": {"role": "...", "principles": "...", "change": "..."},
     "blocks": {"func build": {"hash": "...", "role": "...", "how": "...", "why": "...", "change": "..."}, ...}}

Each block note carries the hash of the code it was written for (Cyclops's own cut and hash - CyBlocks, asked
through tools/cyclops_blocks.gd). Change the code and the note goes stale: Cyclops says so, and
tests/test_cyclops.gd fails until it's rewritten and stamped.

    python3 tools/cyclops_notes.py status [SCRIPT...]   # every noted script (or these): missing / stale / orphan notes
    python3 tools/cyclops_notes.py todo SCRIPT          # the blocks to write (missing or stale): their code and hash
    python3 tools/cyclops_notes.py new SCRIPT           # a notes file with an empty entry for every block (kept: what's written)
    python3 tools/cyclops_notes.py stamp SCRIPT ID...   # these notes rewritten for the code as it is now: their hash updated
    python3 tools/cyclops_notes.py stamp SCRIPT --all   # every written note of the script stamped (after reviewing them all)

SCRIPT: res://scripts/... or scripts/... . Data blocks (const / var / enum runs) need role and change; functions,
classes and signals: role, how, why, change.
"""
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NOTES = os.path.join(ROOT, "data", "cyclops", "notes")
FIELDS = ["role", "how", "why", "change"]


def res(p: str) -> str:
    p = p.strip()
    if p.startswith("res://"):
        return p
    return "res://" + os.path.relpath(os.path.abspath(p), ROOT).replace(os.sep, "/")


def note_file(script: str) -> str:
    return os.path.join(NOTES, script[len("res://"):] + ".json")


def blocks(scripts):
    """The blocks of these scripts, from Godot (CyBlocks)."""
    out = subprocess.run(["godot", "--headless", "--path", ROOT, "-s", "tools/cyclops_blocks.gd", "--"] + list(scripts),
                         capture_output=True, text=True, timeout=600).stdout
    for line in out.splitlines():
        if line.startswith("CYCLOPS_BLOCKS "):
            return json.loads(line[len("CYCLOPS_BLOCKS "):])
    sys.exit("tools/cyclops_blocks.gd printed nothing - does the project open? (%s)" % out[-500:])


def needed(b) -> list:
    return ["role", "change"] if b["kind"] == "data" else FIELDS


def load(script: str) -> dict:
    f = note_file(script)
    if not os.path.exists(f):
        return {"file": {}, "blocks": {}}
    with open(f) as fh:
        d = json.load(fh)
    d.setdefault("file", {})
    d.setdefault("blocks", {})
    return d


def save(script: str, d: dict) -> None:
    f = note_file(script)
    os.makedirs(os.path.dirname(f), exist_ok=True)
    with open(f, "w") as fh:
        json.dump(d, fh, indent=1, ensure_ascii=False)
        fh.write("\n")


def check(script: str, bl: list, d: dict) -> dict:
    ids = {b["id"]: b for b in bl}
    st = {"missing": [], "stale": [], "orphan": [], "ok": 0, "file": bool(d["file"].get("role"))}
    for b in bl:
        n = d["blocks"].get(b["id"])
        if not n or any(not str(n.get(k, "")).strip() for k in needed(b)):
            st["missing"].append(b["id"])
        elif n.get("hash") != b["hash"]:
            st["stale"].append(b["id"])
        else:
            st["ok"] += 1
    st["orphan"] = [k for k in d["blocks"] if k not in ids]
    return st


def noted_scripts() -> list:
    out = []
    for base, _d, names in os.walk(NOTES):
        for n in names:
            if n.endswith(".gd.json"):
                rel = os.path.relpath(os.path.join(base, n), NOTES)[:-len(".json")]
                out.append("res://" + rel.replace(os.sep, "/"))
    return sorted(out)


def main() -> None:
    a = sys.argv[1:]
    if not a:
        sys.exit(__doc__)
    cmd = a[0]
    if cmd == "status":
        scripts = [res(x) for x in a[1:]] or noted_scripts()
        if not scripts:
            print("no notes yet")
            return
        allb = blocks(scripts)
        bad = 0
        for s in scripts:
            st = check(s, allb.get(s, []), load(s))
            n = len(allb.get(s, []))
            flag = "" if not (st["missing"] or st["stale"] or st["orphan"]) and st["file"] else "  <-"
            bad += 1 if flag else 0
            print("%-60s %3d/%-3d written%s%s%s%s%s" % (s[len("res://"):], st["ok"], n, flag,
                  "  missing %d" % len(st["missing"]) if st["missing"] else "", "  stale %d" % len(st["stale"]) if st["stale"] else "",
                  "  orphan %d" % len(st["orphan"]) if st["orphan"] else "", "" if st["file"] else "  (no file note)"))
        sys.exit(1 if bad else 0)
    if len(a) < 2:
        sys.exit(__doc__)
    s = res(a[1])
    bl = blocks([s]).get(s, [])
    d = load(s)
    if cmd == "todo":
        st = check(s, bl, d)
        if not d["file"].get("role"):
            print("== file note: role, principles, change (what the file is for; its principles; how to change it safely)\n")
        for b in bl:
            if b["id"] in st["missing"] or b["id"] in st["stale"]:
                print("== %s  (%s, lines %d-%d, hash %s)%s  needs: %s" % (b["id"], b["kind"], b["line"], b["end"], b["hash"],
                      "  STALE - rewrite" if b["id"] in st["stale"] else "", ", ".join(needed(b))))
                print(b["code"])
                print()
        for o in st["orphan"]:
            print("== orphan (no such block now): %s" % o)
    elif cmd == "new":
        d["file"] = {k: d["file"].get(k, "") for k in ["role", "principles", "change"]}
        nb = {}
        for b in bl:
            old = d["blocks"].get(b["id"], {})
            e = {"hash": old.get("hash", b["hash"])}
            for k in needed(b):
                e[k] = old.get(k, "")
            for k in old:
                e.setdefault(k, old[k])
            nb[b["id"]] = e
        d["blocks"] = nb
        save(s, d)
        print(os.path.relpath(note_file(s), ROOT), "-", len(bl), "blocks")
    elif cmd == "stamp":
        ids = a[2:]
        hashes = {b["id"]: b["hash"] for b in bl}
        if ids == ["--all"]:
            ids = [k for k in d["blocks"] if k in hashes]
        for i in ids:
            if i not in hashes:
                sys.exit("no block %r in %s" % (i, s))
            d["blocks"].setdefault(i, {})["hash"] = hashes[i]
        save(s, d)
        print("stamped", len(ids))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
