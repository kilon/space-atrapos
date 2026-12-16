#!/usr/bin/env python3
"""ChatGPT prompts for an asset's reference helpers, written for the user to paste by hand (the asset-from-reference skill).
No browser automation, no API: the user pastes each prompt into ChatGPT with the reference sheet attached and saves the
image into the asset's gpt/ folder under the name given. The templates are in tools/gpt_prompts.json.

  python3 tools/gpt_prompts.py <asset> [jobs...] [--subject "a triceratops"] [--kind creature]
      -> external/refs/<asset>/gpt/prompts.md (and printed): each job's prompt, the file to attach, where to save the
         result, and the command that imports it.
Jobs: sheet (the reference itself - the first prompt, nothing attached), lines, parts, depth, albedo, closeups, ortho
(default: all, in order). --details "..." adds what the asset must have (to the sheet prompt); --closeups "..." asks for
other close-ups (a character's hand, a ship's engine...).
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ORDER = ["sheet", "lines", "parts", "depth", "albedo", "closeups", "ortho"]
VIEW_NAMES = {"left": "left side", "right": "right side", "front": "front", "back": "back", "top": "top (seen from above)",
              "bottom": "bottom", "34": "three-quarter"}


def main():
    a = sys.argv[1:]
    if not a or a[0] in ("-h", "--help"):
        sys.exit(__doc__)
    opts = {}
    for k in ("--subject", "--kind", "--details", "--closeups"):
        if k in a:
            i = a.index(k)
            opts[k] = a[i + 1]
            del a[i:i + 2]
    asset, jobs = a[0], a[1:] or ORDER
    d = os.path.join(ROOT, "external", "refs", asset)
    cf = os.path.join(d, "asset.json")
    # (before the workspace exists - the first prompt, "sheet", makes its reference: the views it asks for)
    cfg = json.load(open(cf)) if os.path.exists(cf) else {"refs": {"left": "refs/%s_sheet.png" % asset,
        "front": "refs/%s_sheet.png" % asset, "top": "refs/%s_sheet.png" % asset}}
    tpl = json.load(open(os.path.join(ROOT, "tools", "gpt_prompts.json")))
    subject = opts.get("--subject", "a " + asset.replace("_", " "))
    kind = opts.get("--kind", "creature")
    files = sorted({v.split("@")[0].split(":")[0] for v in cfg["refs"].values()})
    views = ", ".join("%s%s" % (VIEW_NAMES.get(v, v), " (upside down: head toward the bottom)" if ":rot180" in s else "")
                      for v, s in cfg["refs"].items())
    gd = os.path.join(d, "gpt")
    os.makedirs(gd, exist_ok=True)
    out = ["# ChatGPT prompts - %s" % asset, "",
           "For each one: a NEW chat, attach the file named, paste the prompt, save the image ChatGPT makes under the",
           "name given (into %s), then tell Claude (or run the import line)." % os.path.relpath(gd, ROOT), ""]
    for n, j in enumerate(jobs, 1):
        if j not in tpl:
            sys.exit("no job '%s' (jobs: %s)" % (j, ", ".join(ORDER)))
        save = os.path.join(gd, "%s.png" % j)
        det = opts.get("--details", "")
        prompt = tpl[j]["prompt"].format(subject=subject, kind=kind, views=views,
                                         details=(det[:1].upper() + det[1:].rstrip(". ") + ". ") if det else "",
                                         closeup_extra=(opts["--closeups"].rstrip(". ") + ". ") if "--closeups" in opts else "")
        if j == "sheet" and not os.path.exists(os.path.join(d, "refs", "%s_sheet.png" % asset)):
            save = os.path.join(d, "refs", "%s_sheet.png" % asset)   # (one there already: never overwritten - gpt/sheet.png)
        imp = tpl[j].get("import", "").format(asset=asset, image=os.path.relpath(save, ROOT))
        out += ["## %d. %s" % (n, j), "",
                "Attach: %s" % ("nothing (this prompt makes the reference)" if j == "sheet" else
                                ", ".join(os.path.join(d, f) for f in files)),
                "Save as: %s" % save,
                "Import: %s" % (imp or "(Claude reads it by eye for now)"), "",
                "```", prompt, "```", ""]
    text = "\n".join(out)
    open(os.path.join(gd, "prompts.md"), "w").write(text)
    print(text)


if __name__ == "__main__":
    main()
