#!/usr/bin/env python3
"""The Archive's Developer Notes book (data/docs/devnotes.md) made from the reports in external/reports/*.md.

The reports are plain Markdown (headings to ###, tables, code blocks, links); the Archive's books are a small subset
(EditorDocs: "# id | Title" chapters, "## id | Title" sections, **bold**, `code`, "- " lists). Each report becomes a
chapter: its opening its introduction, each "##" a section; "###" a bold line; a table's rows a list (the first cell
bold, the others after their column's name); a code block's lines as code; links as their text. Lines naming scratch
files and a session's screenshots are left out.

    python3 tools/dev_notes.py            # rebuild the book from every report
"""
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPORTS = os.path.join(ROOT, "external", "reports")
OUT = os.path.join(ROOT, "data", "docs", "devnotes.md")
# The order on the shelf (others after, by name), and each one's short id.
ORDER = ["game_improvements", "morpheas_state", "characters_in_code", "morpheas_characters", "morpheas_review_raw"]
SHORT = {"game_improvements": "gi", "morpheas_state": "ms", "characters_in_code": "cc", "morpheas_characters": "mc", "morpheas_review_raw": "mr"}
SKIP = re.compile(r"/tmp/|scratchpad|/home/")


def slug(s: str, n: int = 28) -> str:
    s = re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")
    return s[:n].rstrip("-") or "x"


def inline(s: str) -> str:
    s = re.sub(r"\[([^\]]+)\]\((?!doc:)[^)]*\)", r"\1", s)   # (links out of the book: their text)
    s = re.sub(r"(?<![*\w])\*(?!\*)([^*]+)\*(?!\*)", r"\1", s)  # (italics: plain)
    s = s.replace("→", "->")
    return s


def cells(line: str) -> list:
    return [c.strip() for c in line.strip().strip("|").split("|")]


def convert(name: str, text: str) -> str:
    short = SHORT.get(name, slug(name, 6))
    out = []
    head = None
    lines = text.split("\n")
    i = 0
    used = set()
    in_code = False
    while i < len(lines):
        line = lines[i]
        if line.strip().startswith("```"):
            in_code = not in_code
            i += 1
            continue
        hm = re.match(r"^(#{2,4}) (.*)$", line)
        if hm and not in_code and hm.group(2).lower().startswith("screenshots"):   # (a session's screenshots: skipped to the next heading as high)
            lvl = len(hm.group(1))
            i += 1
            while i < len(lines) and not re.match(r"^#{1,%d} " % lvl, lines[i]):
                i += 1
            continue
        if SKIP.search(line) or (line.strip() == "---" and not in_code):
            i += 1
            continue
        if in_code:
            if line.strip():
                out.append("    `" + line.rstrip().replace("`", "'") + "`")
            i += 1
            continue
        if line.startswith("# ") and head is None:
            head = line[2:].strip()
            out.append("# %s | %s" % (short, inline(head)))
        elif line.startswith("## "):
            t = re.sub(r"^(\d+|[A-Z])\. ", "", inline(line[3:].strip()))   # (the Archive numbers its sections)
            sid = "%s-%s" % (short, slug(t))
            while sid in used:
                sid += "-2"
            used.add(sid)
            out.append("## %s | %s" % (sid, t))
        elif line.startswith("### ") or line.startswith("#### "):
            out.append("")
            out.append("**%s**" % inline(line.lstrip("#").strip()))
        elif line.strip().startswith("|"):
            rows = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                rows.append(cells(lines[i]))
                i += 1
            names = rows[0]
            body = [r for r in rows[1:] if not all(re.fullmatch(r":?-+:?", c or "-") for c in r)]
            for r in body:
                first = r[0] if r else ""
                rest = []
                for k in range(1, len(r)):
                    if r[k] in ("", "-"):
                        continue
                    nm = names[k] if k < len(names) else ""
                    rest.append(("%s: %s" % (nm, r[k])) if nm else r[k])
                first = first if first.startswith("**") else "**%s**" % first
                out.append(inline("- %s - %s" % (first, "; ".join(rest)) if rest else "- " + first))
            continue
        else:
            m = re.match(r"^(\s+)[-*] (.*)$", line)
            if m:   # (a nested list's line)
                out.append("      -  " + inline(m.group(2)))
            elif line.startswith("* "):
                out.append("- " + inline(line[2:]))
            else:
                out.append(inline(line.rstrip()))
        i += 1
    return "\n".join(out).strip() + "\n"


def main() -> None:
    names = [f[:-3] for f in os.listdir(REPORTS) if f.endswith(".md")]
    names.sort(key=lambda n: (ORDER.index(n) if n in ORDER else len(ORDER), n))
    parts = ["# Space Atrapos - developer notes", ""]
    for n in names:
        with open(os.path.join(REPORTS, n + ".md"), encoding="utf-8") as f:
            parts.append(convert(n, f.read()))
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(parts))
    print("%s: %d reports" % (os.path.relpath(OUT, ROOT), len(names)))


if __name__ == "__main__":
    main()
