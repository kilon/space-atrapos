class_name CosmosFlora
extends RefCounted
## A planet's plants in the 3D game: its species picked from the planet's seed and type, each one of its fixed
## models (FloraLook: art/models/flora/ - ECurve models, edited in Morpheas) recoloured for the world, and the rules
## for where it grows. The green (ocean) worlds read as Greece: olive trees with gnarled, twisted trunks and
## silver-green crowns, dark columns of cypress, umbrella stone pines and leaning Aleppo pines, plane trees by the
## water, holm oaks, carobs and figs, firs on the heights, palms on warm shores, a dead snag now and then; the maquis
## (lentisk and kermes oak mounds, broom, oleander by the shore, rockrose) and the phrygana's grey-green cushions of
## thyme and sage; short green turf in the lowlands, golden dry grass on the hillsides, tufts and reeds; poppies,
## daisies, asphodels, anemones and thistles in the meadows. The other worlds keep their alien flora (glowing,
## crystalline, fungal trees, crystals, fungi, cacti).
##
## Meshes: each species' model merged into one surface (wood and leaves in one mesh: vertex colours; UV2.x 1 marks
## leaves - translucent, fluttering; UV2.y > 0 a draw distance the plant shrinks away at - grass and flowers fade
## out, not pop), its colours the world's (Greece's own with a little of the planet's palette and its empire's
## tint; an alien world's hue). The trees and shrubs: a chain of levels of detail cut from the model down to an
## impostor, drawn to the horizon (FloraLods).
##
## Placement (scatter - the grass and flowers on the finest patches; the trees
## and shrubs FloraLods.own, the same rules, carried down the quadtree - on
## CosmosPlanet's patch workers): per species a seeded
## candidate count from its density, each kept by chance: woods and open land
## from a low-frequency noise (forests and groves, meadows and clearings, lone
## trees in the open), each species its own territories (the same species near
## each other), its heights (shore, lowland, hills, mountains), slopes, the
## green lowlands for the turf. Sizes skewed to the middle with saplings and
## old giants, each plant turned, tilted and stretched a little its own way.
## Thread-safe: designs are plain data (mesh arrays) and a FastNoiseLite only read.
##   var species := CosmosFlora.design(shape, seed, type)   # [{kind, design, model, arrays, parts, lods...}]

const KINDS_BY_TYPE := {
	"ocean": ["tree", "bush", "grass", "flower"],
	"ice": ["spire", "crystal", "grass"],
	"volcanic": ["crystal", "fungus", "cactus"],
	"moon": ["crystal"],
	"rocky": ["cactus", "fungus", "grass"],
}

## Each world type's designs: [always] + [a few of these].
const GREEK_TREES := ["stone_pine", "aleppo_pine", "plane", "oak", "carob", "fig", "fir", "palm"]
const GREEK_BUSHES := ["broom", "oleander", "rockrose"]
const GREEK_FLOWERS := ["poppy", "daisy", "asphodel", "anemone", "thistle"]
const ALIEN := {
	"ice": [["fir", "crystaltree", "crystal", "tuft", "phrygana"], ["snag", "glowtree"], 1],
	"volcanic": [["crystaltree", "snag", "crystal", "fungus", "cactus"], ["fungustree", "glowtree"], 1],
	"moon": [["crystal", "crystaltree"], [], 0],
	"rocky": [["glowtree", "fungustree", "cactus", "fungus", "tuft"], ["snag", "crystaltree", "phrygana"], 2],
}
const KIND_OF := {
	"olive": "tree", "plane": "tree", "oak": "tree", "carob": "tree", "fig": "tree", "aleppo_pine": "tree",
	"stone_pine": "tree", "snag": "tree", "palm": "tree", "glowtree": "tree", "fungustree": "tree", "crystaltree": "tree",
	"cypress": "spire", "fir": "spire",
	"maquis": "bush", "phrygana": "bush", "broom": "bush", "oleander": "bush", "rockrose": "bush",
	"turf": "grass", "golden": "grass", "tuft": "grass", "reeds": "grass",
	"poppy": "flower", "daisy": "flower", "asphodel": "flower", "anemone": "flower", "thistle": "flower",
	"crystal": "crystal", "fungus": "fungus", "cactus": "cactus",
}
const GRASS_FADE := 44.0     # m: grass shrinks away by here (and isn't drawn past it)
const FLOWER_FADE := 36.0


## The species of a planet (its PlanetShape, seed and type).
## `stop` [true]: given up part way (its world gone - CosmosPlanet's exit waits for this).
static func design(shape: PlanetShape, seed: int, type: String, stop: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 7
	var L := shape.look
	var designs: Array = _designs_of(rng, type)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = seed * 13 + 5
	noise.frequency = 1.0
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	var out: Array = []
	for i in designs.size():
		if not stop.is_empty() and stop[0]:
			return out
		var sp := _species(str(designs[i]), rng, L, type)
		sp["noise"] = noise
		sp["off"] = Vector3(rng.randf_range(-500, 500), rng.randf_range(-500, 500), rng.randf_range(-500, 500))
		out.append(sp)
	return out


static func _designs_of(rng: RandomNumberGenerator, type: String) -> Array:
	var out: Array = []
	if type == "ocean":
		out = ["olive", "cypress"]
		out.append_array(_pick(rng, GREEK_TREES, 4))
		out.append("snag")
		out.append_array(["maquis", "phrygana"])
		out.append_array(_pick(rng, GREEK_BUSHES, 2))
		out.append_array(["turf", "golden", "tuft", "reeds"])
		out.append_array(_pick(rng, GREEK_FLOWERS, 3))
		return out
	var A: Array = ALIEN.get(type, ALIEN["rocky"])
	out = (A[0] as Array).duplicate()
	out.append_array(_pick(rng, A[1], int(A[2])))
	return out


static func _pick(rng: RandomNumberGenerator, from: Array, n: int) -> Array:
	var pool := from.duplicate()
	var out: Array = []
	for i in mini(n, pool.size()):
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out


## Colours: Greece's own, a little of the planet's palette and its empire's tint.
static func _tint(c: Color, L: Dictionary, rng: RandomNumberGenerator, k := 0.2) -> Color:
	var leaf: Color = L.get("land_mid", c)
	var o := c.lerp(leaf, k * 0.4 * rng.randf())
	if L.has("flora"):   # (the empire's land: PlanetShape._empire_tint)
		o = o.lerp(L["flora"], float(L.get("flora_k", 0.0)) * 0.6)
	return o.lightened(rng.randf_range(-0.05, 0.06))


## One species: its model (recoloured), where and how thick it grows, its sizes.
##   density: plants a 100 m2 where it grows best; size: its scale range (giants
##   and saplings beyond); band: its heights [lo, hi] (x the relief's amp);
##   wood: +1 in the woods, -1 in the open, 0 either; group: its territories' size (m);
##   green: 1 only on the green lowlands, -1 the drier hills; shore: by the sea only.
static func _species(dname: String, rng: RandomNumberGenerator, L: Dictionary, type: String) -> Dictionary:
	var kind: String = KIND_OF.get(dname, "tree")
	var sp := {"kind": kind, "design": dname, "color": Color(0.3, 0.45, 0.2), "density": 1.0, "min_h": 0.04, "max_h": 1.6,
		"max_slope": 0.4, "size": Vector2(0.8, 1.2), "solid": 0.0, "glow": 0.0, "range": 0.0, "wood": 0.0,
		"group": 200.0, "green": 0.0, "shore": false, "tilt": 0.05, "tall": 6.0, "lone": 0.05}
	var alien := type != "ocean"
	var hue := Color.from_hsv(rng.randf(), rng.randf_range(0.45, 0.8), rng.randf_range(0.5, 0.85))
	match dname:
		"olive":
			sp.merge({"color": _tint(Color(0.48, 0.5, 0.37), L, rng), "bark": Color(0.36, 0.33, 0.28), "density": 1.1,
				"size": Vector2(0.6, 1.25), "solid": 0.5, "wood": 0.6, "band": [0.03, 0.9], "group": 260.0, "tilt": 0.1, "tall": 5.0, "lone": 0.12}, true)
		"cypress":
			sp.merge({"color": _tint(Color(0.1, 0.17, 0.08), L, rng, 0.1), "bark": Color(0.33, 0.25, 0.2), "density": 0.7,
				"size": Vector2(0.55, 1.2), "solid": 0.4, "wood": 0.2, "band": [0.04, 1.3], "group": 120.0, "tilt": 0.03, "tall": 15.0, "lone": 0.15}, true)
		"stone_pine":
			sp.merge({"color": _tint(Color(0.2, 0.28, 0.15), L, rng), "bark": Color(0.42, 0.31, 0.23), "density": 0.7,
				"size": Vector2(0.6, 1.2), "solid": 0.45, "wood": 0.8, "band": [0.02, 0.8], "group": 220.0, "tilt": 0.08, "tall": 12.0}, true)
		"aleppo_pine":
			sp.merge({"color": _tint(Color(0.34, 0.4, 0.22), L, rng), "bark": Color(0.42, 0.38, 0.34), "density": 1.3,
				"size": Vector2(0.55, 1.2), "solid": 0.4, "wood": 1.0, "band": [0.02, 1.1], "group": 300.0, "tilt": 0.18, "tall": 10.0}, true)
		"plane":
			sp.merge({"color": _tint(Color(0.32, 0.43, 0.2), L, rng), "bark": Color(0.44, 0.42, 0.36), "density": 0.6,
				"size": Vector2(0.6, 1.25), "solid": 0.7, "wood": 0.3, "band": [0.02, 0.35], "group": 160.0, "tilt": 0.04, "tall": 17.0, "lowland": true}, true)
		"oak":
			sp.merge({"color": _tint(Color(0.2, 0.26, 0.15), L, rng), "bark": Color(0.3, 0.27, 0.23), "density": 1.0,
				"size": Vector2(0.6, 1.25), "solid": 0.55, "wood": 0.9, "band": [0.1, 1.4], "group": 240.0, "tall": 9.0}, true)
		"carob":
			sp.merge({"color": _tint(Color(0.17, 0.27, 0.12), L, rng), "bark": Color(0.4, 0.33, 0.27), "density": 0.8,
				"size": Vector2(0.65, 1.2), "solid": 0.5, "wood": 0.3, "band": [0.03, 0.6], "group": 180.0, "tall": 7.0, "lone": 0.12}, true)
		"fig":
			sp.merge({"color": _tint(Color(0.38, 0.5, 0.24), L, rng), "bark": Color(0.52, 0.5, 0.46), "density": 0.5,
				"size": Vector2(0.6, 1.2), "solid": 0.45, "wood": -0.2, "band": [0.03, 0.5], "group": 120.0, "tall": 5.0, "lone": 0.15}, true)
		"fir":
			sp.merge({"color": _tint(Color(0.11, 0.19, 0.14), L, rng, 0.1) if not alien else hue.darkened(0.3), "bark": Color(0.3, 0.24, 0.2),
				"density": 1.6, "size": Vector2(0.55, 1.2), "solid": 0.4, "wood": 1.0, "band": [0.9, 2.6] if not alien else [0.0, 1.8],
				"group": 260.0, "tall": 13.0, "max_slope": 0.5}, true)
		"palm":
			sp.merge({"color": _tint(Color(0.3, 0.44, 0.16), L, rng), "bark": Color(0.45, 0.37, 0.27), "density": 1.4,
				"size": Vector2(0.65, 1.2), "solid": 0.3, "wood": 0.0, "band": [0.0, 0.16], "group": 140.0, "shore": true, "tilt": 0.1, "tall": 8.0}, true)
		"snag":
			sp.merge({"color": Color(0.5, 0.48, 0.44) if type != "volcanic" else Color(0.12, 0.1, 0.09), "density": 0.12,
				"size": Vector2(0.6, 1.2), "solid": 0.3, "wood": 0.0, "band": [0.0, 2.0], "group": 400.0, "tilt": 0.12, "tall": 7.0, "lone": 0.5}, true)
		"glowtree":
			sp.merge({"color": hue, "bark": hue.darkened(0.6), "density": 1.2, "size": Vector2(0.6, 1.3), "solid": 0.4, "wood": 0.6,
				"band": [-0.2, 1.6], "group": 220.0, "tall": 7.0, "glow": 0.8}, true)
		"fungustree":
			sp.merge({"color": hue, "bark": Color(0.82, 0.78, 0.7), "density": 0.9, "size": Vector2(0.5, 1.4), "solid": 0.35, "wood": 0.5,
				"band": [-0.3, 1.4], "group": 180.0, "tall": 8.0, "glow": 0.5}, true)
		"crystaltree":
			var cc := Color.from_hsv(rng.randf(), rng.randf_range(0.5, 0.9), 0.95)
			if type == "volcanic":
				cc = L.get("lava_color", Color(1.0, 0.4, 0.1))
			sp.merge({"color": cc, "density": 0.7, "size": Vector2(0.5, 1.4), "solid": 0.35, "wood": 0.3, "band": [-0.3, 2.0],
				"group": 200.0, "tall": 6.0, "glow": 1.0, "max_slope": 0.6}, true)
		"maquis":
			sp.merge({"color": _tint(Color(0.2, 0.27, 0.15), L, rng), "density": 3.0, "size": Vector2(0.5, 1.4),
				"wood": 0.0, "band": [0.03, 1.3], "group": 90.0, "range": 160.0, "tall": 1.6, "lone": 0.2}, true)
		"phrygana":
			sp.merge({"color": _tint(Color(0.42, 0.47, 0.36), L, rng, 0.1), "density": 6.0, "size": Vector2(0.6, 1.4), "wood": -1.0,
				"band": [0.15, 2.2] if not alien else [-0.2, 2.0], "group": 70.0, "range": 75.0, "green": -1.0 if not alien else 0.0,
				"max_slope": 0.55, "lone": 0.15}, true)
		"broom":
			sp.merge({"color": _tint(Color(0.26, 0.38, 0.14), L, rng), "density": 1.6,
				"size": Vector2(0.6, 1.3), "wood": -0.5, "band": [0.1, 1.2], "group": 80.0, "range": 90.0, "lone": 0.1}, true)
		"oleander":
			sp.merge({"color": _tint(Color(0.2, 0.32, 0.14), L, rng),
				"density": 3.0, "size": Vector2(0.6, 1.3), "band": [0.0, 0.14], "shore": true, "group": 60.0, "range": 140.0, "tall": 2.4}, true)
		"rockrose":
			sp.merge({"color": _tint(Color(0.34, 0.42, 0.28), L, rng),
				"density": 3.0, "size": Vector2(0.6, 1.3), "wood": -0.6, "band": [0.08, 1.4], "group": 60.0, "range": 70.0, "lone": 0.1}, true)
		"turf":
			sp.merge({"color": _tint(Color(0.32, 0.45, 0.19), L, rng, 0.35), "density": 80.0, "size": Vector2(0.7, 1.3), "wood": -0.6,
				"band": [0.05, 0.75], "green": 1.0, "group": 90.0, "range": GRASS_FADE + 14.0, "max_slope": 0.5, "lone": 0.35}, true)
		"golden":
			sp.merge({"color": _tint(Color(0.74, 0.62, 0.36), L, rng, 0.1), "density": 24.0, "size": Vector2(0.7, 1.35), "wood": -0.7,
				"band": [0.25, 1.8], "green": -1.0, "group": 110.0, "range": GRASS_FADE + 14.0, "max_slope": 0.55, "lone": 0.3}, true)
		"tuft":
			sp.merge({"color": _tint(Color(0.38, 0.46, 0.26), L, rng, 0.4) if not alien else hue.lerp(L.get("land_mid", hue), 0.5),
				"density": 5.0, "size": Vector2(0.6, 1.4), "wood": -0.3, "band": [0.04, 2.0] if not alien else [-0.3, 1.6],
				"group": 50.0, "range": GRASS_FADE + 14.0, "max_slope": 0.6, "lone": 0.3}, true)
		"reeds":
			sp.merge({"color": _tint(Color(0.42, 0.5, 0.24), L, rng, 0.1), "density": 9.0, "size": Vector2(0.7, 1.3), "band": [0.0, 0.08],
				"shore": true, "group": 50.0, "range": 90.0, "max_slope": 0.3, "tilt": 0.08}, true)
		"poppy":
			sp.merge({"color": Color(0.85, 0.08, 0.05), "density": 7.0, "wood": -1.0, "band": [0.05, 0.9], "green": 0.5,
				"group": 45.0, "range": FLOWER_FADE + 10.0, "lone": 0.05}, true)
		"daisy":
			sp.merge({"color": Color(0.97, 0.96, 0.9), "density": 8.0, "wood": -1.0, "band": [0.05, 0.9], "green": 0.6,
				"group": 40.0, "range": FLOWER_FADE + 10.0, "lone": 0.05}, true)
		"asphodel":
			sp.merge({"color": Color(0.95, 0.88, 0.86), "density": 3.5, "wood": -1.0, "band": [0.08, 1.4],
				"group": 60.0, "range": FLOWER_FADE + 10.0, "lone": 0.08}, true)
		"anemone":
			sp.merge({"color": Color(0.75, 0.08, 0.12),   # (its flowers' colour: its model's - one of three)
				"density": 5.0, "wood": -0.6, "band": [0.05, 1.0], "group": 40.0, "range": FLOWER_FADE + 10.0, "lone": 0.05}, true)
		"thistle":
			sp.merge({"color": Color(0.62, 0.3, 0.68), "density": 2.5, "wood": -1.0, "band": [0.15, 1.6], "green": -0.5,
				"group": 50.0, "range": FLOWER_FADE + 10.0, "lone": 0.1}, true)
		"crystal":
			var cc := Color.from_hsv(rng.randf(), rng.randf_range(0.5, 0.9), 0.95)
			if type == "volcanic":
				cc = L.get("lava_color", Color(1.0, 0.4, 0.1))
			sp.merge({"color": cc, "density": 0.8, "size": Vector2(0.5, 2.0), "glow": 1.6, "band": [-0.3, 2.5], "max_slope": 0.7,
				"solid": 0.3, "wood": 0.0, "group": 150.0, "tall": 1.5, "lone": 0.3}, true)
		"fungus":
			sp.merge({"color": Color.from_hsv(rng.randf(), 0.6, 0.85), "density": 2.0, "size": Vector2(0.6, 2.2),
				"glow": 0.6, "band": [-0.3, 1.6], "group": 90.0, "range": 100.0, "wood": 0.3, "lone": 0.15}, true)
		"cactus":
			sp.merge({"color": hue.lerp(L.get("land_mid", hue), 0.5).darkened(0.15), "density": 0.9, "size": Vector2(0.6, 1.5), "solid": 0.35,
				"band": [-0.3, 1.6], "group": 150.0, "wood": -0.4, "tall": 3.0, "lone": 0.2}, true)
	var band: Array = sp.get("band", [0.04, 1.6])
	sp["min_h"] = float(band[0])
	sp["max_h"] = float(band[1])
	# Its model: one of its design's (an alien world's fir: frosted), recoloured for this world.
	var model := "fir_frost" if dname == "fir" and alien else dname
	var v := rng.randi() % int(FloraLook.MODELS.get(model, 1))
	var p := FloraLook.plant(model, v)
	sp["model"] = FloraLook.path_of(model, v)
	sp["arrays"] = FloraLook.recoloured(p, {"leaf": sp["color"], "bark": sp.get("bark", sp["color"])})
	sp["parts"] = [p["el"], p["els"]]   # (its parts: FloraLods.organic)
	if bool(p["cards"]):
		sp["cards"] = true   # (leaf cards: drawn with leaf_flora.gdshader, which cuts them)
	if dname in ["fungustree", "fungus"]:   # (the glowing kinds' models glow, the others don't)
		sp["glow"] = (0.5 if dname == "fungustree" else 0.6) if float(p["glow"]) > 0.0 else 0.0
	if FloraLods.is_stand(sp):   # (the trees, shrubs and the like: their chain of meshes down to the impostor - FloraLods)
		FloraLods.chain(sp)
	return sp


# --- Where they grow ---------------------------------------------------------------

## How likely a plant of `sp` is at direction `d` from the land around - before
## its height is known: woods or open land, its own territories (0..1).
static func cluster(sp: Dictionary, d: Vector3, radius: float) -> float:
	var nz: FastNoiseLite = sp["noise"]
	var p := d * radius
	var woods := smoothstep(-0.08, 0.28, nz.get_noise_3dv(p / 340.0))   # (forests and groves; the open land between)
	var wood: float = sp["wood"]
	var lone: float = sp["lone"]
	var here: float
	if wood >= 0.0:
		here = lerpf(1.0, lone + (1.0 - lone) * woods, wood)
	else:
		here = lerpf(1.0, lone + (1.0 - lone) * (1.0 - woods), -wood)
	if here <= 0.001:
		return 0.0
	var own := smoothstep(-0.2, 0.3, nz.get_noise_3dv(p / float(sp["group"]) + (sp["off"] as Vector3)))   # (its territories)
	var keep: float = 0.35 if sp["kind"] == "grass" else 0.08   # (grass: everywhere, thicker in its patches)
	return here * (keep + (1.0 - keep) * own)


## How well it grows `h` m up (slope 0 flat .. 1 sheer) - 0..1.
static func site(sp: Dictionary, shape: PlanetShape, h: float, slope: float) -> float:
	var amp := maxf(shape.amp, 1.0)
	var hn := h / amp
	var lo: float = sp["min_h"]
	var hi: float = sp["max_h"]
	var k := smoothstep(lo - 0.04, lo + 0.05, hn) * (1.0 - smoothstep(hi - 0.12, hi + 0.04, hn))
	var ms: float = sp["max_slope"]
	k *= 1.0 - smoothstep(ms * 0.55, ms, slope)
	if shape.sea > 0:
		if h < 0.6 and sp["kind"] != "crystal":
			return 0.0
		if bool(sp.get("shore", false)):
			k *= 1.0 - smoothstep(amp * 0.05, amp * 0.14, h)
		elif sp["kind"] != "crystal":
			k *= smoothstep(amp * 0.03, amp * 0.07, h)   # (not on the beach's sand)
		if bool(sp.get("lowland", false)):   # (plane trees: down in the valleys, by the shores)
			k *= 1.0 - smoothstep(amp * 0.15, amp * 0.3, h)
	var green: float = sp.get("green", 0.0)
	if green != 0.0:
		var lush := _lush(shape, h)
		k *= lerpf(1.0, lush, green) if green > 0.0 else lerpf(1.0, 1.0 - lush * 0.85, -green)
	return clampf(k, 0.0, 1.0)


## How green the ground is there (0..1): the terrain's mid colour, green, below the hills.
static func _lush(shape: PlanetShape, h: float) -> float:
	var c: Color = shape.look.get("land_mid", Color(0.4, 0.4, 0.3))
	var g := clampf((c.g - maxf(c.r, c.b)) * 5.0, 0.0, 1.0)
	var hl := h / (maxf(shape.amp, 1.0) * 1.8)
	return g * (1.0 - smoothstep(0.32, 0.5, hl))


## Old rule (kept for callers): does it grow there at all.
static func grows(sp: Dictionary, shape: PlanetShape, h: float, slope: float) -> bool:
	return site(sp, shape, h, slope) > 0.0


## A size: most middling, some saplings, now and then an old giant.
static func size_of(sp: Dictionary, rng: RandomNumberGenerator) -> float:
	var s: Vector2 = sp["size"]
	var u := (rng.randf() + rng.randf() + rng.randf()) / 3.0
	var r := rng.randf()
	if r < 0.1:
		return s.x * rng.randf_range(0.3, 0.6)   # (a sapling)
	if r > 0.95:
		return s.y * rng.randf_range(1.1, 1.45)   # (an old giant)
	return lerpf(s.x, s.y, u)


## (Worker) A finest cell's plants: every species' candidates, each kept by
## its cluster and site chances; transforms (relative to `centre`) into
## `out[k]`, the solid ones' trunks into `solids` ([point, radius, height]).
## Each species its own seed - a coarse cell (only the solid ones) puts them
## exactly where its finer cells will.
static func scatter(flora: Array, shape: PlanetShape, radius: float, cell_seed: int, n: Vector3, u: Vector3, v: Vector3,
		a0: float, b0: float, span: float, centre: Vector3, coarse: bool, digs: PackedFloat64Array, out: Dictionary, solids: Array, stands := true) -> void:
	var area := pow(span * radius * 0.9, 2.0) / 100.0   # (densities are a 100 m2)
	var step := 1.2 / radius
	var rng := RandomNumberGenerator.new()
	# (the cell sampled, 3 x 3: each species' best chance in it bounds its candidates -
	# few tried where it hardly grows; a function of the cell, so the same coarse or fine)
	var sd: Array = []
	var sh: Array = []
	for j in 3:
		for i in 3:
			var d := PlanetShape.face_dir(n, u, v, a0 + span * i * 0.5, b0 + span * j * 0.5)
			sd.append(d)
			sh.append(shape.height(d))
	for k in flora.size():
		var sp: Dictionary = flora[k]
		var solid: float = sp["solid"]
		if coarse and solid <= 0.0 or not stands and FloraLods.is_stand(sp):
			continue   # (the trees and shrubs: FloraLods carries them, on every patch)
		var bound := 0.0
		for q in 9:
			bound = maxf(bound, cluster(sp, sd[q], radius) * site(sp, shape, sh[q], 0.0))
		bound = minf(1.0, bound * 1.6 + 0.06)
		rng.seed = hash([cell_seed, k])
		var m := int(float(sp["density"]) * area * bound + rng.randf())
		var list: Array = out.get(k, [])
		var tilt: float = sp["tilt"]
		var tall: float = sp["tall"]
		for i in m:
			# (cheap first: where, and the woods' and its territories' chance - most go here)
			var d := PlanetShape.face_dir(n, u, v, a0 + rng.randf() * span, b0 + rng.randf() * span)
			var pick := rng.randf() * bound
			var ch := cluster(sp, d, radius)
			if pick > ch:
				continue
			if shape.cleared(d) or shape.dug_here(d, digs) or shape.bare(d):
				continue
			var h := shape.height(d)
			var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
			var slope := absf(shape.height((d + t * step).normalized()) - h) / 1.2
			var st := site(sp, shape, h, slope)
			if pick > ch * st:
				continue
			var sc := size_of(sp, rng)
			var turn := rng.randf() * TAU
			var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * tilt
			var squash := Vector3(rng.randf_range(0.88, 1.12), rng.randf_range(0.88, 1.15), rng.randf_range(0.88, 1.12))
			if coarse and sc < float(sp["size"].x) * 0.65:
				continue   # (the saplings: only near)
			var x := t.rotated(d, turn)
			var b := Basis(x, d, x.cross(d))
			b = b * Basis.from_euler(lean) * Basis.from_scale(squash * sc)
			var at := d * (radius + h - 0.06 * sc - slope * 0.4 * sc)
			list.append(Transform3D(b, at - centre))
			if solid > 0.0:
				solids.append([at, solid * sc, tall * sc])
		if not list.is_empty():
			out[k] = list
