class_name PlanetMapLook
extends RefCounted
## A planet as the maps draw it (PlanetGen: shaders/planet.gdshader on a canvas): its template's
## parameters, the seed its variant - then this file's properties (PROPS) moving them: its
## ground's, seas', clouds' and air's looks. Edited live in Morpheas (Talos): this file is the
## "Planets (maps)" entry's source - generate() calls the game's PlanetGen.generate with the
## values. At their defaults (the game sets none) the planet is the game's.

## The shader's own values (shaders/planet.gdshader) for what a template leaves out.
const BASE := {"terrain_scale": 2.2, "warp": 0.5, "ridges": 0.6, "relief": 1.0, "biome": 0.0, "biome_scale": 1.6,
	"water_level": -1.0, "water_glow": 0.0, "ice_cover": 0.0, "craters": 0.0, "crater_scale": 3.0, "lava": 0.0, "lava_scale": 2.5,
	"clouds": 0.0, "cloud_scale": 2.5, "cyclone": 0.0, "band_count": 7.0, "band_turb": 0.5, "storm": 0.0, "storm_size": 0.18,
	"rings": 0.0, "ring_inner": 1.35, "ring_outer": 2.25, "atmo_strength": 0.6, "seed": 0.0, "spin": 0.01, "tilt": 0.3, "incline": 0.35,
	"land_low": Color(0.35, 0.3, 0.22), "land_mid": Color(0.5, 0.4, 0.3), "land_high": Color(0.3, 0.28, 0.27), "land_peak": Color(0.75, 0.73, 0.7),
	"biome_color": Color(0.7, 0.35, 0.15), "water_shallow": Color(0.1, 0.5, 0.6), "water_deep": Color(0.02, 0.1, 0.25),
	"ice_color": Color(0.9, 0.95, 1.0), "lava_color": Color(1.0, 0.3, 0.05), "lava_hot": Color(1.0, 0.85, 0.35), "cloud_color": Color.WHITE,
	"gas_a": Color(0.85, 0.75, 0.6), "gas_b": Color(0.6, 0.45, 0.3), "gas_c": Color(0.95, 0.9, 0.8), "gas_d": Color(0.4, 0.5, 0.65),
	"storm_color": Color(0.85, 0.4, 0.15), "ring_a": Color(0.85, 0.78, 0.65), "ring_b": Color(0.55, 0.5, 0.45), "atmosphere": Color(0.45, 0.7, 1.0),
	"light_dir": Vector3(-0.6, -0.5, 0.65)}

## Each property: what it moves - [the parameters, how: "mul" (x), "add" (+), "hue" (turned round the colour
## wheel), "sat" (x saturation), "val" (x brightness), "turn" (the light turned, degrees)]. A rocky world's
## and a gas giant's alike where they share a meaning (its features' scale: the terrain's or the bands').
const MOVES := {
	"feature_scale": [["terrain_scale", "band_count"], "mul"], "swirl": [["warp", "band_turb"], "mul"],
	"ridges": [["ridges"], "add"], "relief": [["relief"], "mul"], "pattern": [["seed"], "add"],
	"land_hue": [["land_low", "land_mid", "land_high", "land_peak", "gas_a", "gas_b", "gas_c", "gas_d"], "hue"],
	"land_saturation": [["land_low", "land_mid", "land_high", "land_peak", "gas_a", "gas_b", "gas_c", "gas_d"], "sat"],
	"land_brightness": [["land_low", "land_mid", "land_high", "gas_a", "gas_b"], "val"],
	"peak_brightness": [["land_peak", "gas_c"], "val"],
	"biome": [["biome"], "add"], "biome_scale": [["biome_scale"], "mul"], "biome_hue": [["biome_color", "gas_d"], "hue"],
	"sea_level": [["water_level"], "add"], "water_hue": [["water_shallow", "water_deep"], "hue"],
	"water_brightness": [["water_shallow", "water_deep"], "val"], "water_saturation": [["water_shallow", "water_deep"], "sat"],
	"sea_glow": [["water_glow"], "add"], "ice": [["ice_cover"], "add"], "ice_brightness": [["ice_color"], "val"],
	"craters": [["craters"], "add"], "crater_scale": [["crater_scale"], "mul"], "lava": [["lava"], "add"],
	"lava_scale": [["lava_scale"], "mul"], "lava_hue": [["lava_color", "lava_hot"], "hue"],
	"clouds": [["clouds"], "add"], "cloud_scale": [["cloud_scale"], "mul"], "cloud_brightness": [["cloud_color"], "val"],
	"cloud_hue": [["cloud_color", "storm_color"], "hue"], "storm": [["cyclone", "storm"], "add"],
	"rings": [["rings"], "add"], "ring_width": [["ring_outer"], "mul"], "ring_brightness": [["ring_a", "ring_b"], "val"],
	"air_hue": [["atmosphere"], "hue"], "air": [["atmo_strength"], "add"], "air_brightness": [["atmosphere"], "val"],
	"tilt": [["tilt"], "add"], "incline": [["incline"], "add"], "spin": [["spin"], "mul"], "sun_turn": [["light_dir"], "turn"],
}

## What the planet's like (AssetProps).
const PROPS := [
	["Terrain", [
		["feature_scale", 1.0, 0.3, 3.0, "Its continents (a giant's bands) smaller and more of them (over 1), or fewer and broader."],
		["swirl", 1.0, 0.0, 3.0, "Its coasts (a giant's bands) twisted into swirls (x its own)."],
		["ridges", 0.0, -1.0, 1.0, "Rolling hills (under 0) to sharp mountain ranges (over 0), added to its own."],
		["relief", 1.0, 0.0, 3.0, "How strongly the ground's relief is lit (x its own)."],
		["pattern", 0.0, 0.0, 400.0, "Every noise pattern moved on: the same world, other lands."],
	]],
	["Ground", [
		["land_hue", 0.0, -0.5, 0.5, "The ground's colours (a giant's bands) turned round the colour wheel."],
		["land_saturation", 1.0, 0.0, 2.0, "How strong the ground's colours are (x their own)."],
		["land_brightness", 1.0, 0.2, 2.0, "How bright the low and high ground is (x its own)."],
		["peak_brightness", 1.0, 0.2, 2.0, "How bright the peaks (a giant's light zones) are (x their own)."],
		["biome", 0.0, -1.0, 1.0, "More patches of a second ground colour (deserts, rust, moss) - or fewer."],
		["biome_scale", 1.0, 0.3, 3.0, "The patches' size (x their own)."],
		["biome_hue", 0.0, -0.5, 0.5, "The patches' colour turned round the colour wheel."],
	]],
	["Water and ice", [
		["sea_level", 0.0, -1.0, 1.0, "The seas higher (more sea) or lower (more land)."],
		["water_hue", 0.0, -0.5, 0.5, "The seas' colours turned round the colour wheel."],
		["water_brightness", 1.0, 0.2, 2.0, "How bright the seas are (x their own)."],
		["water_saturation", 1.0, 0.0, 2.0, "How strong the seas' colours are (x their own)."],
		["sea_glow", 0.0, 0.0, 1.5, "Glowing shallows, added to its own."],
		["ice", 0.0, -0.5, 1.0, "More snow on the heights and ice at the poles - or less."],
		["ice_brightness", 1.0, 0.3, 1.5, "How bright the snow and ice are (x their own)."],
	]],
	["Craters and lava", [
		["craters", 0.0, 0.0, 1.5, "Impact craters, added to its own."],
		["crater_scale", 1.0, 0.3, 3.0, "The craters smaller and more of them (over 1), or fewer and bigger."],
		["lava", 0.0, 0.0, 1.2, "Glowing lava rivers and pools, added to its own."],
		["lava_scale", 1.0, 0.3, 3.0, "The lava's network finer (over 1) or broader."],
		["lava_hue", 0.0, -0.5, 0.5, "The lava's colours turned round the colour wheel."],
	]],
	["Clouds", [
		["clouds", 0.0, -1.0, 1.0, "More cloud - or less."],
		["cloud_scale", 1.0, 0.3, 3.0, "The cloud systems smaller (over 1) or bigger."],
		["cloud_brightness", 1.0, 0.1, 1.5, "How bright the clouds are: dark for smoke."],
		["cloud_hue", 0.0, -0.5, 0.5, "The clouds' (and a great storm's) colour turned round the colour wheel."],
		["storm", 0.0, -1.0, 1.0, "A stronger spiral storm (a giant's great storm) - or a weaker one."],
	]],
	["Rings and air", [
		["rings", 0.0, 0.0, 1.0, "Rings round it, added to its own."],
		["ring_width", 1.0, 0.6, 1.6, "How far its rings reach (x their own)."],
		["ring_brightness", 1.0, 0.2, 2.0, "How bright its rings are (x their own)."],
		["air_hue", 0.0, -0.5, 0.5, "The air's rim and halo turned round the colour wheel."],
		["air", 0.0, -1.0, 1.0, "A thicker glow of air round it - or thinner."],
		["air_brightness", 1.0, 0.2, 2.0, "How bright the air's rim is (x its own)."],
	]],
	["View", [
		["tilt", 0.0, -1.2, 1.2, "Its axis tilted further (radians, added to its own)."],
		["incline", 0.0, -0.3, 0.8, "Looked down on from higher above its equator (radians, added)."],
		["spin", 1.0, -3.0, 3.0, "How fast it turns (x its own; under 0 the other way)."],
		["sun_turn", 0.0, -180.0, 180.0, "Where its sun is: the light turned round it (degrees)."],
	]],
]


## `v`'s properties that aren't at their defaults ({} - none: the planet as it is).
static func moved(v: Dictionary) -> Dictionary:
	var out := {}
	for c: Array in PROPS:
		for d: Array in c[1]:
			if v.has(d[0]) and v[d[0]] != d[1]:
				out[d[0]] = v[d[0]]
	return out


## A planet's parameters: `template`'s, its `variant` (PlanetGen.generate), moved by its properties (`params`).
static func generate(template: String, variant: int, params := {}) -> Dictionary:
	var p: Dictionary = PlanetGen.generate(template, variant)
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
				"turn":
					p[key] = (cur as Vector3).rotated(Vector3.BACK, deg_to_rad(x))
	return p
