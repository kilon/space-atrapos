#!/usr/bin/env python3
"""Cyclops's engine reference: what every engine class, method and global function is, in a sentence.

Cyclops (Morpheas's / Proteas's code tutorial) explains a line by what it calls. Its own glossary
(scripts/editor/cyclops/cy_glossary.gd) words the common ones by hand; everything else of the engine comes
from here - the class reference of the very Godot the game runs on (the XML of godotengine/godot's doc/classes
and modules/*/doc_classes at the engine's version tag), distilled into data/cyclops/engine_docs.json:

    {"version": "4.7.2", "classes": {Class: brief}, "inherits": {Class: Base},
     "methods": {Class: {method: first sentence}}, "globals": {function: first sentence}}

Run it after upgrading Godot (tests/test_cyclops.gd fails while the file is for another version):

    python3 tools/cyclops_docs.py            # fetch the reference for `godot --version` (once), write the file
    python3 tools/cyclops_docs.py --src DIR  # from a checkout of the engine you already have

The reference is fetched (a sparse, shallow git clone: the docs folders only, ~16 MB) into
~/.cache/space-atrapos-godot-docs/<version>/.
"""
import json
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "data", "cyclops", "engine_docs.json")
CACHE = os.path.expanduser("~/.cache/space-atrapos-godot-docs")
MAX = 220   # characters a sentence


def engine_version() -> str:
    out = subprocess.run(["godot", "--version"], capture_output=True, text=True).stdout.strip()
    m = re.match(r"(\d+)\.(\d+)(?:\.(\d+))?", out)
    if not m:
        sys.exit("can't read `godot --version`: %r" % out)
    return "%s.%s.%s" % (m.group(1), m.group(2), m.group(3) or "0")


def fetch(version: str) -> str:
    """The engine's docs folders at its tag (fetched once a version)."""
    tag = version[:-2] if version.endswith(".0") else version
    tag += "-stable"
    dest = os.path.join(CACHE, version)
    if os.path.isdir(os.path.join(dest, "doc", "classes")):
        return dest
    os.makedirs(CACHE, exist_ok=True)
    subprocess.run(["git", "clone", "-q", "--depth", "1", "--filter=blob:none", "--sparse", "-b", tag,
                    "https://github.com/godotengine/godot.git", dest], check=True)
    subprocess.run(["git", "-C", dest, "sparse-checkout", "set", "--no-cone", "/doc/classes/", "/modules/*/doc_classes/"],
                   check=True)
    return dest


_TAGS = [
    (re.compile(r"\[codeblocks?\].*?\[/codeblocks?\]", re.S), ""),
    (re.compile(r"\[(gdscript|csharp)[^\]]*\].*?\[/\1\]", re.S), ""),
    (re.compile(r"\[url=[^\]]*\](.*?)\[/url\]", re.S), r"\1"),
    (re.compile(r"\[method ([\w.@]+)\]"), lambda m: m.group(1).split(".")[-1] + "()"),
    (re.compile(r"\[(?:member|signal|constant|enum|param|theme_item|annotation|operator) ([\w.@]+)\]"),
     lambda m: m.group(1).split(".")[-1]),
    (re.compile(r"\[/?(?:code|b|i|u|kbd|br|center|lb|rb)\]"), ""),
    (re.compile(r"\[([A-Z@][\w.]*)\]"), r"\1"),
]


def plain(text: str) -> str:
    t = text or ""
    for rx, rep in _TAGS:
        t = rx.sub(rep, t)
    t = t.replace("[lb]", "[").replace("[rb]", "]")
    t = re.sub(r"\s+", " ", t).strip()
    return t


def first_sentence(text: str) -> str:
    t = plain(text)
    if t.startswith("Note:") or t.startswith("Deprecated"):
        return ""
    m = re.search(r"(?<!e\.g)(?<!i\.e)(?<!etc)\.(\s|$)", t)
    s = t[: m.start() + 1] if m else t
    if len(s) > MAX:
        cut = s[:MAX].rsplit(" ", 1)[0]
        s = cut.rstrip(",;:") + "..."
    return s


def main() -> None:
    args = sys.argv[1:]
    version = engine_version()
    src = args[args.index("--src") + 1] if "--src" in args else fetch(version)
    files = []
    for base, _dirs, names in os.walk(src):
        if base.endswith(os.path.join("doc", "classes")) or base.endswith("doc_classes"):
            files += [os.path.join(base, n) for n in names if n.endswith(".xml")]
    classes, inherits, methods, globals_ = {}, {}, {}, {}
    for f in sorted(files):
        root = ET.parse(f).getroot()
        name = root.get("name", "")
        if not name:
            continue
        brief = first_sentence(root.findtext("brief_description") or "") or first_sentence(root.findtext("description") or "")
        ms = {}
        for m in root.iter("method"):
            d = first_sentence(m.findtext("description") or "")
            if d and not m.get("name", "").startswith("_"):
                ms[m.get("name")] = d
        if name in ("@GlobalScope", "@GDScript"):
            globals_.update(ms)
            continue
        if brief:
            classes[name] = brief
        if root.get("inherits"):
            inherits[name] = root.get("inherits")
        if ms:
            methods[name] = ms
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as fh:
        json.dump({"version": version, "classes": classes, "inherits": inherits, "methods": methods, "globals": globals_},
                  fh, ensure_ascii=False, separators=(",", ":"), sort_keys=True)
    n = sum(len(v) for v in methods.values())
    print("%s: Godot %s - %d classes, %d methods, %d global functions (%d KB)" % (
        os.path.relpath(OUT, ROOT), version, len(classes), n, len(globals_), os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    main()
