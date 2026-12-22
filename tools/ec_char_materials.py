#!/usr/bin/env python3
"""The characters' ECurve materials (design §5; ec_materials.gd "char.*"): every material the android kit's skins and
weapons name (k.mat_toon / k.mat_glow in scripts/world/models/android/) -> data/ecurve/char_materials.json, and their
ids appended to data/ecurve/material_ids.json (append-only: numbers never change).

- An id is "char.<name in lower case>" ("char.aut_armor").
- The recolour slots (AUT_Armor / AUT_Red / AUT_Glow..., the rifle's - their colour differs a skin) are palette slots:
  CHAR_SLOTS below; each skin's colours for them are its palette ("palettes": {skin: {slot: [r, g, b]}}, sRGB).
- The rest: their colour (sRGB, as the skin gives it) and kind (toon / glow + strength).
Run it after a skin adds a material: `python3 tools/ec_char_materials.py` (tests/test_ec_materials.gd checks it's current).
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "scripts/world/models/android")
OUT = os.path.join(ROOT, "data/ecurve/char_materials.json")
IDS = os.path.join(ROOT, "data/ecurve/material_ids.json")

# (keep in step with ec_materials.gd CHAR_SLOTS)
CHAR_SLOTS = {"AUT_Armor": "main", "AUT_Armor2": "second", "AUT_Red": "accent", "AUT_Red2": "iron", "AUT_Glow": "lamp",
              "AUT_GlowY": "screen", "MIN_RifleBody": "steel", "MIN_RifleDark": "emblem_ground", "MIN_RifleGold": "gold",
              "MIN_RifleGlow": "emblem_ink"}
CALL = re.compile(r'mat_(toon|glow)\("(\w+)",\s*"#([0-9a-fA-F]{6})"(?:,\s*([0-9.]+))?')


def hexc(h):
    return [round(int(h[i:i + 2], 16) / 255.0, 4) for i in (0, 2, 4)]


def scan():
    mats = {}
    palettes = {}
    for f in sorted(glob.glob(os.path.join(SRC, "**/*.gd"), recursive=True)):
        rel = os.path.relpath(f, SRC)
        skin = os.path.splitext(os.path.basename(f))[0] if rel.startswith("skins") else ""
        for m in CALL.finditer(open(f, encoding="utf-8").read()):
            kind, name, hx, strength = m.group(1), m.group(2), m.group(3), m.group(4)
            if name in CHAR_SLOTS:
                if skin:
                    palettes.setdefault(skin, {})[CHAR_SLOTS[name]] = hexc(hx)
                if name in mats:
                    continue
            if name in mats:
                continue
            rec = {"kind": kind, "color": hexc(hx)}
            if kind == "glow":
                rec["strength"] = float(strength) if strength else 1.6
            mats[name] = rec
    return mats, palettes


def main():
    mats, palettes = scan()
    # (a paint no skin names any more is kept as it last was: its number is for good, and a saved model may wear it)
    if os.path.exists(OUT):
        for k, rec in json.load(open(OUT, encoding="utf-8"))["materials"].items():
            if k not in mats:
                mats[k] = dict(rec, retired=True)
    data = {"v": 1, "note": "made by tools/ec_char_materials.py from the android kit's skins - don't edit by hand",
            "materials": {k: mats[k] for k in sorted(mats)}, "palettes": {k: palettes[k] for k in sorted(palettes)}}
    text = json.dumps(data, indent=1) + "\n"
    if "--check" in sys.argv:
        cur = open(OUT, encoding="utf-8").read() if os.path.exists(OUT) else ""
        sys.exit(0 if cur == text else 1)
    open(OUT, "w", encoding="utf-8").write(text)
    ids = json.load(open(IDS, encoding="utf-8"))
    n = max(int(v) for v in ids["ids"].values() if int(v) < 4096) + 1
    added = 0
    for k in sorted(mats):
        cid = "char." + k.lower()
        if cid not in ids["ids"]:
            ids["ids"][cid] = n
            n += 1
            added += 1
    open(IDS, "w", encoding="utf-8").write(json.dumps(ids, indent=1) + "\n")
    print("%d materials, %d palettes, %d ids added" % (len(mats), len(palettes), added))


if __name__ == "__main__":
    main()
