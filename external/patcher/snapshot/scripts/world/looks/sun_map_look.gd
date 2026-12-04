class_name SunMapLook
extends RefCounted
## A sun as the maps draw it (StarGen: shaders/star.gdshader on a canvas): its template's
## parameters, the seed its variant - then this file's properties (PROPS) moving them: its
## surface, colours, corona, field and beams. Edited live in Morpheas (Talos): this file is the
## "Suns (maps)" entry's source - generate() calls the game's StarGen.generate with the values.
## At their defaults (the game sets none) the sun is the game's.

## The shader's own values (shaders/star.gdshader) for what a template leaves out.
const BASE := {"disc": 0.3, "seed": 0.0, "spin": 0.02, "tilt": 0.2, "gran_scale": 5.0, "contrast": 1.0, "filaments": 0.35,
	"active": 0.6, "spots": 0.2, "banded": 0.0, "band_count": 8.0, "limb": 0.4, "corona": 0.8, "glow": 0.8, "glow_size": 1.0,
	"prominences": 0.5, "prom_size": 1.0, "loops": 0.0, "loop_density": 1.0, "loop_extent": 5.0, "axis": 0.6, "beam": 0.0,
	"beam_width": 0.12, "beam_wobble": 0.0,
	"c_dark": Color(0.55, 0.2, 0.02), "c_mid": Color(1.0, 0.55, 0.08), "c_hot": Color(1.0, 0.92, 0.6), "c_corona": Color(1.0, 0.7, 0.25),
	"loop_color": Color(0.3, 0.6, 1.0), "loop_color2": Color(0.3, 0.6, 1.0), "beam_color": Color(0.75, 0.88, 1.0)}

## Each property: what it moves - [the parameters, how: "mul" (x), "add" (+), "hue" (turned round the colour
## wheel), "sat" (x saturation), "val" (x brightness)].
const MOVES := {
	"disc_size": [["disc"], "mul"], "pattern": [["seed"], "add"], "spin": [["spin"], "mul"], "tilt": [["tilt"], "add"],
	"granulation": [["gran_scale"], "mul"], "contrast": [["contrast"], "mul"], "filaments": [["filaments"], "add"],
	"active": [["active"], "add"], "spots": [["spots"], "add"], "bands": [["banded"], "add"], "band_count": [["band_count"], "mul"],
	"limb": [["limb"], "add"],
	"surface_hue": [["c_dark", "c_mid", "c_hot"], "hue"], "surface_saturation": [["c_dark", "c_mid", "c_hot"], "sat"],
	"dark_brightness": [["c_dark"], "val"], "main_brightness": [["c_mid"], "val"], "hot_brightness": [["c_hot"], "val"],
	"corona_hue": [["c_corona"], "hue"], "corona_brightness": [["c_corona"], "val"],
	"corona": [["corona"], "mul"], "glow": [["glow"], "mul"], "glow_size": [["glow_size"], "mul"],
	"prominences": [["prominences"], "add"], "prom_size": [["prom_size"], "mul"],
	"loops": [["loops"], "add"], "loop_density": [["loop_density"], "mul"], "loop_reach": [["loop_extent"], "mul"],
	"loop_hue": [["loop_color", "loop_color2"], "hue"], "loop_brightness": [["loop_color", "loop_color2"], "val"],
	"axis": [["axis"], "add"], "beams": [["beam"], "add"], "beam_width": [["beam_width"], "mul"],
	"precession": [["beam_wobble"], "add"], "beam_hue": [["beam_color"], "hue"], "beam_brightness": [["beam_color"], "val"],
	"temperature": [["c_dark", "c_mid", "c_hot", "c_corona"], "warm"],
}

## What the sun's like (AssetProps).
const PROPS := [
	["Shape", [
		["disc_size", 1.0, 0.4, 1.4, "The disc's share of its frame (x its own): smaller leaves room for loops, beams and flares."],
		["pattern", 0.0, 0.0, 100.0, "Every noise pattern moved on: the same sun, another surface."],
		["spin", 1.0, -3.0, 3.0, "How fast its surface turns (x its own; under 0 the other way)."],
		["tilt", 0.0, -1.6, 1.6, "Its axis tilted further (radians, added to its own)."],
	]],
	["Surface", [
		["granulation", 1.0, 0.3, 3.0, "Its boiling cells finer (over 1) or coarser (x its own)."],
		["contrast", 1.0, 0.3, 2.0, "The dark lanes against the hot cells (x its own)."],
		["filaments", 0.0, -1.0, 1.0, "More stringy bright and dark lanes - or fewer."],
		["active", 0.0, -1.0, 1.5, "More bright, sparkling active regions - or fewer."],
		["spots", 0.0, -1.0, 1.0, "More dark starspots - or fewer."],
		["bands", 0.0, 0.0, 1.0, "Turbulent bands round it (a brown dwarf's look), added to its own."],
		["band_count", 1.0, 0.3, 2.0, "How many bands (x its own)."],
		["limb", 0.0, -1.0, 1.0, "Its rim darker (over 0) or brighter (under 0) than its middle, added."],
	]],
	["Colours", [
		["temperature", 0.0, -1.0, 1.0, "Hotter and bluer (over 0) or cooler and redder (under 0)."],
		["surface_hue", 0.0, -0.5, 0.5, "The surface's colours turned round the colour wheel."],
		["surface_saturation", 1.0, 0.0, 2.0, "How strong the surface's colours are (x their own)."],
		["dark_brightness", 1.0, 0.0, 2.0, "How bright the dark lanes and spots are (x their own)."],
		["main_brightness", 1.0, 0.2, 2.0, "How bright the main surface is (x its own)."],
		["hot_brightness", 1.0, 0.2, 2.0, "How bright the hottest cells are (x their own)."],
	]],
	["Corona", [
		["corona", 1.0, 0.0, 3.0, "How bright the corona and its rays are (x their own)."],
		["corona_hue", 0.0, -0.5, 0.5, "The corona's and glow's colour turned round the colour wheel."],
		["corona_brightness", 1.0, 0.2, 2.0, "How bright the corona's colour is (x its own)."],
		["glow", 1.0, 0.0, 3.0, "How bright the wide glow is (x its own)."],
		["glow_size", 1.0, 0.3, 2.5, "How far the glow reaches (x its own)."],
		["prominences", 0.0, -1.0, 1.5, "More flaming filaments rising from its rim - or fewer."],
		["prom_size", 1.0, 0.3, 2.0, "How high the prominences reach (x their own)."],
	]],
	["Field and beams", [
		["loops", 0.0, 0.0, 1.5, "Magnetic field lines round it, added to its own."],
		["loop_density", 1.0, 0.3, 3.0, "How many field lines (x their own)."],
		["loop_reach", 1.0, 0.3, 1.5, "How far the field lines reach (x their own)."],
		["loop_hue", 0.0, -0.5, 0.5, "The field lines' colours turned round the colour wheel."],
		["loop_brightness", 1.0, 0.2, 2.0, "How bright the field lines' colours are (x their own)."],
		["axis", 0.0, -3.14, 3.14, "The magnetic axis turned (radians): the loops and beams follow it."],
		["beams", 0.0, 0.0, 1.5, "Twin beams from its poles, added to its own."],
		["beam_width", 1.0, 0.3, 3.0, "How wide the beams are (x their own)."],
		["precession", 0.0, 0.0, 1.0, "How far the beams sweep back and forth, added to their own."],
		["beam_hue", 0.0, -0.5, 0.5, "The beams' colour turned round the colour wheel."],
		["beam_brightness", 1.0, 0.2, 2.0, "How bright the beams' colour is (x its own)."],
	]],
]


## `v`'s properties that aren't at their defaults ({} - none: the sun as it is).
static func moved(v: Dictionary) -> Dictionary:
	var out := {}
	for c: Array in PROPS:
		for d: Array in c[1]:
			if v.has(d[0]) and v[d[0]] != d[1]:
				out[d[0]] = v[d[0]]
	return out


## A sun's parameters: `template`'s, its `variant` (StarGen.generate), moved by its properties (`params`).
static func generate(template: String, variant: int, params := {}) -> Dictionary:
	var p: Dictionary = StarGen.generate(template, variant)
	var m := moved(params)
	for k: String in m:
		var mv: Array = MOVES[k]
		var x := float(m[k])
		for key: String in mv[0]:
			var cur: Variant = p.get(key, BASE.get(key))
			match str(mv[1]):
				"mul":
					p[key] = float(cur) * x
				"add":
					p[key] = float(cur) + x
				"hue":
					var c: Color = cur
					p[key] = Color.from_hsv(fposmod(c.h + x, 1.0), c.s, c.v, c.a)
				"sat":
					var c: Color = cur
					p[key] = Color.from_hsv(c.h, clampf(c.s * x, 0.0, 1.0), c.v, c.a)
				"val":
					var c: Color = cur
					p[key] = Color.from_hsv(c.h, c.s, clampf(c.v * x, 0.0, 1.0), c.a)
				"warm":
					var c: Color = cur
					p[key] = c.lerp(Color(0.75, 0.85, 1.0) if x > 0.0 else Color(1.0, 0.35, 0.1), absf(x) * 0.6)
	if m.has("temperature") or m.has("main_brightness") or m.has("hot_brightness") or m.has("surface_hue") or m.has("surface_saturation"):
		p["color"] = (p["c_mid"] as Color).lerp(p["c_hot"], 0.4)
	return p
