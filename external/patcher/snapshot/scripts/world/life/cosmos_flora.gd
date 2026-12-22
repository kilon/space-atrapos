class_name CosmosFlora
extends RefCounted
## A planet's plants in the 3D game: species designed from the planet's seed
## and type, each its own small mesh built here, and the rules for where it
## grows. The green (ocean) worlds read as Greece: olive trees with gnarled,
## twisted trunks and silver-green crowns, dark columns of cypress, umbrella
## stone pines and leaning Aleppo pines, plane trees by the water, holm oaks,
## carobs and figs, firs on the heights, palms on warm shores, a dead snag
## now and then; the maquis (lentisk and kermes oak mounds, broom, oleander by
## the shore, rockrose) and the phrygana's grey-green cushions of thyme and
## sage; short green turf in the lowlands, golden dry grass on the hillsides,
## tufts and reeds; poppies, daisies, asphodels, anemones and thistles in the
## meadows. The other worlds keep their alien flora (glowing, crystalline,
## fungal trees, crystals, fungi, cacti).
##
## Meshes: trees are real branching geometry - recursive trunk and limb tubes
## (tapered, lobed and twisted where gnarled, bark streaked or mottled) with
## foliage clumps clustered at the limbs' tips, shaded as one crown (their
## normals bent toward the crown's, darker inside and below). One surface a
## species: wood and leaves in one mesh (vertex colours; UV2.x 1 marks leaves -
## translucent, fluttering; UV2.y > 0 a draw distance the plant shrinks away
## at - grass and flowers fade out, not pop). Each species has a far mesh too
## (the same tree: no twigs, coarser clumps); the trees and shrubs a whole chain
## of levels of detail down to an impostor, drawn to the horizon (FloraLods).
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
##   var species := CosmosFlora.design(shape, seed, type)   # [{kind, design, arrays, far, ...}]

const KINDS_BY_TYPE := {
	"ocean": ["tree", "bush", "grass", "flower"],
	"ice": ["spire", "crystal", "grass"],
	"volcanic": ["crystal"],   # (a lava world: no plant life - mineral growths only)
	"moon": ["crystal"],
	"rocky": ["cactus", "fungus", "grass"],
}

## Each world type's designs: [always] + [a few of these].
const GREEK_TREES := ["stone_pine", "aleppo_pine", "plane", "oak", "carob", "fig", "fir", "palm"]
const GREEK_BUSHES := ["broom", "oleander", "rockrose"]
const GREEK_FLOWERS := ["poppy", "daisy", "asphodel", "anemone", "thistle"]
const ALIEN := {
	"ice": [["fir", "crystaltree", "crystal", "tuft", "phrygana"], ["snag", "glowtree"], 1],
	"volcanic": [["crystaltree", "crystal"], [], 0],   # (no plant can live on a lava world: only crystal spires and clusters)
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
	"grove_olive": "tree", "grove_fig": "tree", "pomegranate": "tree", "almond": "tree",   # (the farms' orchards': farm_plants.gd groves - never wild)
}
## A plant's properties (AssetProps - Morpheas's Properties tab: _species's `p`), each at a default that is the
## plant as the game makes it (the game passes none): its colours here, its parts' own in PARTS. They shape the
## broadleaf trees (olive, oak, plane, carob, fig, the pines, the snag, the glow tree - TREE and _broadleaf);
## the colours every plant.
const PROPS := [
	["Colours", [
		["leaf_hue", 0.0, -0.5, 0.5, "The leaves' colour turned round the colour wheel."],
		["leaf_saturation", 1.0, 0.0, 2.0, "How rich the leaves' colour is (x its own): grey-green .. vivid."],
		["leaf_brightness", 0.0, -0.5, 0.5, "The leaves lighter (over 0) or darker (under 0)."],
		["bark_tone", 0.0, -0.5, 0.5, "The bark lighter (over 0) or darker (under 0)."],
		["bark_warmth", 0.0, -1.0, 1.0, "The bark warmer, redder (over 0) or colder, greyer (under 0)."],
	]],
]

## Its parts (AssetParts): the trunk (each stem its own - "trunk#<n>" when there are more), the branches (each limb
## its own: "branches#<n>", joined to the trunk or the limb it grows from) and the foliage (each clump of leaves at a
## limb's tip its own, with its twigs: "foliage#<n>"). Plants with no limbs: their stems and their leaves.
const PARTS := [
	["trunk", "Trunk", "Tree trunks", [
		["Form", [
			["trunk_height", 1.0, 0.3, 3.0, "How tall the trunk is up to where it forks (x its own)."],
			["trunk_girth", 1.0, 0.3, 3.0, "How thick the trunk is (x its own)."],
			["stems", 0, 0, 5, "How many stems grow from the root (0: the design's own)."],
			["trunk_lean", 1.0, 0.0, 3.0, "How far the trunk leans (x its own)."],
			["trunk_heading", 0.0, -180.0, 180.0, "The way the trunk leans (degrees round)."],
			["trunk_sinuous", 1.0, 0.0, 4.0, "How much the trunk winds as it rises (x its own)."],
			["trunk_rise", 1.0, 0.0, 6.0, "How hard the trunk straightens towards the sky as it rises (x its own)."],
			["trunk_bends", 4, 2, 10, "The bends up the trunk: a few straight runs, or a smooth curve."],
		]],
		["Bark", [
			["trunk_flare", 1.0, 0.0, 3.0, "How much the trunk flares out at its foot (x its own)."],
			["trunk_taper", 1.0, 0.0, 2.5, "How much it narrows to where it forks (x its own)."],
			["trunk_sides", 0, -4, 9, "More (over 0) or fewer sides round the trunk."],
			["trunk_lobes", 1.0, 0.0, 4.0, "How gnarled the trunk is: ridges standing out of it (x its own)."],
			["trunk_twist", 1.0, 0.0, 4.0, "How much its ridges twist round it as they rise (x their own)."],
			["trunk_ridges", 3.0, 1.0, 9.0, "How many ridges run round the trunk."],
			["bark_streaks", 1.0, 0.0, 3.0, "How streaked the bark is, light and dark down its length (x its own)."],
			["trunk_mottle", 0.0, 0.0, 0.6, "Patches of paler bark, flaking off it."],
		]],
		["Fork", [
			["forks", 0, -1, 5, "More (over 0) or fewer limbs where the trunk forks."],
			["fork_angle", 1.0, 0.2, 2.5, "How wide the limbs spread from the fork (x their own)."],
		]],
	]],
	["branches", "Branches", "Tree branches", [
		["Limbs", [
			["branch_length", 1.0, 0.3, 2.5, "How long the limbs are (x their own)."],
			["branch_levels", 0, -1, 1, "More (over 0) or fewer times the limbs branch again."],
			["branch_kids", 0, -1, 3, "More (over 0) or fewer limbs off each limb."],
			["branch_spread", 1.0, 0.2, 2.5, "How wide the limbs spread from one another (x their own)."],
			["branch_rise", 1.0, -2.0, 5.0, "How hard the limbs turn upwards (x their own; under 0 they droop)."],
			["branch_wiggle", 1.0, 0.0, 3.0, "How crooked the limbs are (x their own)."],
			["branch_shrink", 1.0, 0.6, 1.4, "How long each limb is against the one it grows from (x its own)."],
			["branch_from", 0.0, -0.4, 0.5, "Limbs growing from further out (over 0) or further in (under 0) along their limb."],
			["branch_turn", 1.0, 0.0, 3.0, "How far round each next limb grows from the one before (x its own)."],
			["branch_jitter", 1.0, 0.0, 3.0, "How unevenly the limbs are set round their limb (x its own)."],
		]],
		["Wood", [
			["branch_girth", 1.0, 0.3, 2.5, "How thick the limbs are where they leave the trunk (x their own)."],
			["kid_girth", 1.0, 0.4, 1.3, "How thick each limb is against the one it grows from (x its own)."],
			["branch_taper", 1.0, 0.2, 1.6, "How thick the limbs are at their ends (x their own)."],
			["branch_segments", 0, -2, 5, "More (over 0) or fewer bends along each limb."],
			["branch_sides", 0, -2, 6, "More (over 0) or fewer sides round the limbs."],
			["branch_lobes", 1.0, 0.0, 4.0, "How gnarled the limbs are (x their own)."],
			["branch_twist", 1.0, 0.0, 4.0, "How much the limbs' ridges twist along them (x their own)."],
		]],
	]],
	["foliage", "Foliage", "Tree foliage", [
		["Crown", [
			["crown_size", 1.0, 0.3, 2.5, "How big the clumps of leaves are (x their own)."],
			["crown_flatness", 1.0, 0.3, 2.0, "How tall the clumps are against their width (x their own)."],
			["crown_fill", 0, -3, 6, "More (over 0) or fewer clumps filling the crown's middle."],
			["crown_clumps", 16, 3, 40, "The most clumps the crown has (the limbs' tips gathered into so many)."],
			["clump_variety", 1.0, 0.0, 3.0, "How different the clumps' sizes are (x their own)."],
			["clump_lift", 1.0, -1.0, 4.0, "How far the clumps sit out beyond the limbs' tips (x their own)."],
			["clump_weight", 1.0, 0.0, 3.0, "How much bigger the clumps gathered from many tips are (x their own)."],
			["fill_spread", 1.0, 0.0, 2.0, "How far the filling clumps spread through the crown (x their own)."],
			["crown_tint", 1.0, 0.0, 4.0, "How much the clumps' colours vary (x their own)."],
			["fill_shade", 1.0, 0.0, 5.0, "How much darker the clumps inside the crown are (x their own)."],
			["clump_lumps", 1.0, 0.0, 3.0, "How lumpy the clumps are seen from afar (x their own)."],
		]],
		["Leaves", [
			["leaf_shape", 0, ["the design's own", "lance", "oval", "broad", "needles", "fan"], "The leaves' shape."],
			["leaf_size", 1.0, 0.3, 2.5, "How big the leaves are (x their own)."],
			["leaf_count", 1.0, 0.2, 3.0, "How many leaves each clump has (x its own)."],
			["leaf_width", 1.0, 0.3, 2.5, "How wide the leaves are (x their own)."],
			["leaf_length", 1.0, 0.3, 2.5, "How long the leaves are (x their own)."],
			["leaf_spread", 1.0, 0.0, 1.5, "How far out to the clump's skin the leaves grow (x their own): a full crown, or a ball of twigs."],
			["leaf_scatter", 1.0, 0.0, 1.6, "How every way the leaves point, against along their twigs (x their own)."],
			["leaf_flatness", 1.0, 0.0, 1.4, "How flat the leaves lie, facing out of the crown (x their own)."],
			["leaf_base", 1.0, 0.0, 2.5, "How far back along their twigs the leaves are set (x their own)."],
			["leaf_light", 1.0, 0.0, 2.0, "How much lighter the leaves on top of the crown are (x their own)."],
			["leaf_variation", 1.0, 0.0, 3.0, "How much each leaf's shade varies (x its own)."],
			["leaf_fleck", 1.0, 0.0, 4.0, "How many leaves are flecked paler (x their own)."],
			["fleck_colour", 0, ["the design's own", "white", "gold", "pink", "purple"], "The flecks' colour: pale undersides, or blossom."],
		]],
		["Twigs", [
			["twig_count", 5, 1, 12, "The twigs through each clump."],
			["twig_girth", 1.0, 0.2, 3.0, "How thick the twigs are (x their own)."],
			["twig_length", 1.0, 0.3, 2.0, "How far the twigs reach through their clump (x their own)."],
			["twig_rise", 1.0, -2.0, 4.0, "How hard the twigs turn upwards (x their own)."],
		]],
	]],
]
const FLECKS := [Color(0.95, 0.95, 0.92), Color(0.95, 0.78, 0.2), Color(0.95, 0.6, 0.72), Color(0.6, 0.38, 0.72)]

const GRASS_FADE := 44.0     # m: grass shrinks away by here (and isn't drawn past it)
const FLOWER_FADE := 36.0


## The species of a planet (its PlanetShape, seed and type).
## `stop` [true]: given up part way (its world gone - CosmosPlanet's exit waits for this).
static func design(shape: PlanetShape, seed: int, type: String, stop: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 7
	var L := shape.look
	if shape.sea == 3:
		type = "volcanic"   # (a world with lava seas, whatever its type: a lava world's - no plants)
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
		(load("res://scripts/world/life/plant_clips.gd") as GDScript).call("pack", sp)   # (its meshes' UV.y: the species' row - the wind clip the game plays)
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


## One species: its mesh (and far mesh), where and how thick it grows, its sizes.
##   density: plants a 100 m2 where it grows best; size: its scale range (giants
##   and saplings beyond); band: its heights [lo, hi] (x the relief's amp);
##   wood: +1 in the woods, -1 in the open, 0 either; group: its territories' size (m);
##   green: 1 only on the green lowlands, -1 the drier hills; shore: by the sea only.
## `p`: its properties (AssetProps.values - none: as the game makes it; Morpheas's) - with them each mesh's
## entities too (M.ents: its parts - Morpheas's).
static func _species(dname: String, rng: RandomNumberGenerator, L: Dictionary, type: String, p := {}) -> Dictionary:
	var kind: String = KIND_OF.get(dname, "tree")
	var sp := {"kind": kind, "design": dname, "color": Color(0.3, 0.45, 0.2), "density": 1.0, "min_h": 0.04, "max_h": 1.6,
		"max_slope": 0.4, "size": Vector2(0.8, 1.2), "solid": 0.0, "glow": 0.0, "range": 0.0, "wood": 0.0,
		"group": 200.0, "green": 0.0, "shore": false, "tilt": 0.05, "tall": 6.0, "lone": 0.05}
	var alien := type != "ocean"
	var hue := Color.from_hsv(rng.randf(), rng.randf_range(0.45, 0.8), rng.randf_range(0.5, 0.85))
	var seed := rng.randi()
	var mk := func(lod: int) -> Array: return _make(dname, seed, lod, sp, L)
	match dname:
		"olive":
			sp.merge({"color": _tint(Color(0.57, 0.62, 0.5), L, rng, 0.1), "bark": Color(0.52, 0.41, 0.29), "density": 1.1,
				"size": Vector2(0.6, 1.25), "solid": 0.5, "wood": 0.6, "band": [0.03, 0.9], "group": 260.0, "tilt": 0.1, "tall": 5.0, "lone": 0.12}, true)
		"grove_olive":   # (an orchard's: pruned low and open, never wild)
			sp.merge({"color": Color(0.6, 0.66, 0.52), "bark": Color(0.5, 0.42, 0.32), "solid": 0.35, "tall": 4.5}, true)
		"grove_fig":
			sp.merge({"color": Color(0.27, 0.4, 0.13), "bark": Color(0.6, 0.57, 0.52), "solid": 0.3, "tall": 4.0}, true)
		"pomegranate":
			sp.merge({"color": Color(0.24, 0.38, 0.1), "bark": Color(0.5, 0.4, 0.3), "solid": 0.3, "tall": 3.5}, true)
		"almond":   # (in blossom)
			sp.merge({"color": Color(0.98, 0.8, 0.83), "bark": Color(0.36, 0.27, 0.22), "solid": 0.3, "tall": 4.5}, true)
		"cypress":
			sp.merge({"color": _tint(Color(0.12, 0.27, 0.14), L, rng, 0.1), "bark": Color(0.33, 0.25, 0.2), "density": 0.7,
				"size": Vector2(0.55, 1.2), "solid": 0.4, "wood": 0.2, "band": [0.04, 1.3], "group": 120.0, "tilt": 0.03, "tall": 15.0, "lone": 0.15}, true)
		"stone_pine":
			sp.merge({"color": _tint(Color(0.36, 0.47, 0.14), L, rng), "bark": Color(0.42, 0.31, 0.23), "density": 0.7,
				"size": Vector2(0.6, 1.2), "solid": 0.45, "wood": 0.8, "band": [0.02, 0.8], "group": 220.0, "tilt": 0.08, "tall": 12.0}, true)
		"aleppo_pine":
			sp.merge({"color": _tint(Color(0.4, 0.48, 0.22), L, rng), "bark": Color(0.42, 0.38, 0.34), "density": 1.3,
				"size": Vector2(0.55, 1.2), "solid": 0.4, "wood": 1.0, "band": [0.02, 1.1], "group": 300.0, "tilt": 0.18, "tall": 10.0}, true)
		"plane":
			sp.merge({"color": _tint(Color(0.47, 0.53, 0.18), L, rng), "bark": Color(0.58, 0.52, 0.42), "density": 0.6,
				"size": Vector2(0.6, 1.25), "solid": 0.7, "wood": 0.3, "band": [0.02, 0.35], "group": 160.0, "tilt": 0.04, "tall": 17.0, "lowland": true}, true)
		"oak":
			sp.merge({"color": _tint(Color(0.34, 0.41, 0.18), L, rng), "bark": Color(0.42, 0.33, 0.24), "density": 1.0,
				"size": Vector2(0.6, 1.25), "solid": 0.55, "wood": 0.9, "band": [0.1, 1.4], "group": 240.0, "tall": 9.0}, true)
		"carob":
			sp.merge({"color": _tint(Color(0.24, 0.38, 0.15), L, rng), "bark": Color(0.4, 0.33, 0.27), "density": 0.8,
				"size": Vector2(0.65, 1.2), "solid": 0.5, "wood": 0.3, "band": [0.03, 0.6], "group": 180.0, "tall": 7.0, "lone": 0.12}, true)
		"fig":
			sp.merge({"color": _tint(Color(0.38, 0.5, 0.24), L, rng), "bark": Color(0.52, 0.5, 0.46), "density": 0.5,
				"size": Vector2(0.6, 1.2), "solid": 0.45, "wood": -0.2, "band": [0.03, 0.5], "group": 120.0, "tall": 5.0, "lone": 0.15}, true)
		"fir":
			sp.merge({"color": _tint(Color(0.2, 0.3, 0.2), L, rng, 0.1) if not alien else hue.darkened(0.3), "bark": Color(0.3, 0.24, 0.2),
				"density": 1.6, "size": Vector2(0.55, 1.2), "solid": 0.4, "wood": 1.0, "band": [0.9, 2.6] if not alien else [0.0, 1.8],
				"group": 260.0, "tall": 13.0, "max_slope": 0.5, "frost": alien}, true)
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
				"band": [-0.3, 1.4], "group": 180.0, "tall": 8.0, "glow": 0.5 if rng.randf() < 0.5 else 0.0}, true)
		"crystaltree":
			var cc := Color.from_hsv(rng.randf(), rng.randf_range(0.5, 0.9), 0.95)
			if type == "volcanic":
				cc = L.get("lava_color", Color(1.0, 0.4, 0.1))
			sp.merge({"color": cc, "density": 0.7, "size": Vector2(0.5, 1.4), "solid": 0.35, "wood": 0.3, "band": [-0.3, 2.0],
				"group": 200.0, "tall": 6.0, "glow": 1.0, "max_slope": 0.6}, true)
		"maquis":
			sp.merge({"color": _tint(Color(0.29, 0.42, 0.2), L, rng), "flower": Color(0.8, 0.82, 0.5), "density": 3.0, "size": Vector2(0.5, 1.4),
				"wood": 0.0, "band": [0.03, 1.3], "group": 90.0, "range": 160.0, "tall": 1.6, "lone": 0.2}, true)
		"phrygana":
			sp.merge({"color": _tint(Color(0.4, 0.5, 0.36), L, rng, 0.1), "density": 6.0, "size": Vector2(0.6, 1.4), "wood": -1.0,
				"band": [0.15, 2.2] if not alien else [-0.2, 2.0], "group": 70.0, "range": 75.0, "green": -1.0 if not alien else 0.0,
				"max_slope": 0.55, "lone": 0.15, "flecks": Color(0.62, 0.42, 0.72) if rng.randf() < 0.6 else Color(0.92, 0.9, 0.85)}, true)
		"broom":
			sp.merge({"color": _tint(Color(0.26, 0.38, 0.14), L, rng), "flower": Color(0.98, 0.82, 0.12), "density": 1.6,
				"size": Vector2(0.6, 1.3), "wood": -0.5, "band": [0.1, 1.2], "group": 80.0, "range": 90.0, "lone": 0.1}, true)
		"oleander":
			sp.merge({"color": _tint(Color(0.26, 0.42, 0.2), L, rng), "flower": [Color(0.95, 0.45, 0.62), Color(0.98, 0.92, 0.94), Color(0.88, 0.3, 0.42)][rng.randi() % 3],
				"density": 3.0, "size": Vector2(0.6, 1.3), "band": [0.0, 0.14], "shore": true, "group": 60.0, "range": 140.0, "tall": 2.4}, true)
		"rockrose":
			sp.merge({"color": _tint(Color(0.34, 0.42, 0.28), L, rng), "flower": Color(0.92, 0.55, 0.75) if rng.randf() < 0.6 else Color(0.97, 0.96, 0.92),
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
			sp.merge({"color": Color(0.85, 0.08, 0.05), "stem": Color(0.3, 0.44, 0.18), "density": 7.0, "wood": -1.0, "band": [0.05, 0.9], "green": 0.5,
				"group": 45.0, "range": FLOWER_FADE + 10.0, "lone": 0.05}, true)
		"daisy":
			sp.merge({"color": Color(0.97, 0.96, 0.9), "stem": Color(0.3, 0.44, 0.18), "density": 8.0, "wood": -1.0, "band": [0.05, 0.9], "green": 0.6,
				"group": 40.0, "range": FLOWER_FADE + 10.0, "lone": 0.05}, true)
		"asphodel":
			sp.merge({"color": Color(0.95, 0.88, 0.86), "stem": Color(0.34, 0.42, 0.2), "density": 3.5, "wood": -1.0, "band": [0.08, 1.4],
				"group": 60.0, "range": FLOWER_FADE + 10.0, "lone": 0.08}, true)
		"anemone":
			sp.merge({"color": [Color(0.75, 0.08, 0.12), Color(0.45, 0.2, 0.62), Color(0.92, 0.9, 0.95)][rng.randi() % 3], "stem": Color(0.3, 0.44, 0.18),
				"density": 5.0, "wood": -0.6, "band": [0.05, 1.0], "group": 40.0, "range": FLOWER_FADE + 10.0, "lone": 0.05}, true)
		"thistle":
			sp.merge({"color": Color(0.62, 0.3, 0.68), "stem": Color(0.5, 0.56, 0.44), "density": 2.5, "wood": -1.0, "band": [0.15, 1.6], "green": -0.5,
				"group": 50.0, "range": FLOWER_FADE + 10.0, "lone": 0.1}, true)
		"crystal":
			var cc := Color.from_hsv(rng.randf(), rng.randf_range(0.5, 0.9), 0.95)
			if type == "volcanic":
				cc = L.get("lava_color", Color(1.0, 0.4, 0.1))
			sp.merge({"color": cc, "density": 0.8, "size": Vector2(0.5, 2.0), "glow": 1.6, "band": [-0.3, 2.5], "max_slope": 0.7,
				"solid": 0.3, "wood": 0.0, "group": 150.0, "tall": 1.5, "lone": 0.3}, true)
		"fungus":
			sp.merge({"color": Color.from_hsv(rng.randf(), 0.6, 0.85), "stem": Color(0.85, 0.8, 0.7), "density": 2.0, "size": Vector2(0.6, 2.2),
				"glow": 0.6 if rng.randf() < 0.5 else 0.0, "band": [-0.3, 1.6], "group": 90.0, "range": 100.0, "wood": 0.3, "lone": 0.15}, true)
		"cactus":
			sp.merge({"color": hue.lerp(L.get("land_mid", hue), 0.5).darkened(0.15), "density": 0.9, "size": Vector2(0.6, 1.5), "solid": 0.35,
				"band": [-0.3, 1.6], "group": 150.0, "wood": -0.4, "tall": 3.0, "lone": 0.2}, true)
	if not p.is_empty():
		sp["props"] = p
		_coloured(sp, p)
	var band: Array = sp.get("band", [0.04, 1.6])
	sp["min_h"] = float(band[0])
	sp["max_h"] = float(band[1])
	sp["arrays"] = mk.call(1)
	sp["far"] = mk.call(2) if float(sp["solid"]) > 0.0 else sp["arrays"]
	if dname in SHRUBS:
		sp["far"] = mk.call(2)
	if LEAVES.has(dname) or dname in ["cypress", "fir"] or dname in SHRUBS:   # (up close: every branch and leaf)
		sp["near"] = mk.call(0)
		sp["cards"] = true   # (leaf cards: drawn with leaf_flora.gdshader, which cuts them)
	if FloraLods.is_stand(sp):   # (the trees, shrubs and the like: their chain of meshes down to the impostor - FloraLods)
		FloraLods.chain(sp)
	if sp["kind"] in ["tree", "spire"]:
		_stand(sp)
	return sp


const STAND_H := 5.0      # m: a tree taller than this is a large one (_stand)
const STAND_LOW := 0.4    # its trunk below this share of its height never moves
const STAND_TOP := 0.8    # the sway height at its very top, whatever its height (the shader's hs: ~5 cm in a gale)

## A large tree isn't bent by the wind: every one of its meshes given the same sway - none up to STAND_LOW of its height,
## then eased up to STAND_TOP at its top (the far meshes swayed by a plain average over the height: 40 cm at a pine's top,
## 18 cm at an oak's foot). Its leaves still rustle (flora.gdshaderinc). The small trees keep their designs' own.
static func _stand(sp: Dictionary) -> void:
	var all: Array = []
	for key in ["arrays", "far", "near"]:
		if sp.get(key) is Array:
			all.append(sp[key])
	for e: Array in sp.get("lods", []):
		all.append(e[0])
	var h := 0.0
	for q: Vector3 in sp["near" if sp.has("near") else "arrays"][Mesh.ARRAY_VERTEX]:
		h = maxf(h, q.y)
	if h <= STAND_H:
		return
	for a: Array in all:
		if a.size() < Mesh.ARRAY_MAX or not a[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			if uv[i].y > 0.0:   # (what never swayed - a glow, a crystal - stays so)
				var t := clampf((v[i].y / h - STAND_LOW) / (1.0 - STAND_LOW), 0.0, 1.0)
				uv[i].y = minf(uv[i].y, STAND_TOP * t * t * (3.0 - 2.0 * t))
		a[Mesh.ARRAY_TEX_UV] = uv


## A species' colours moved by its properties (the leaves' hue, richness, brightness; the bark's tone, warmth).
static func _coloured(sp: Dictionary, p: Dictionary) -> void:
	var c: Color = sp["color"]
	var hue := float(p.get("leaf_hue", 0.0))
	var sat := float(p.get("leaf_saturation", 1.0))
	if hue != 0.0 or sat != 1.0:
		c = Color.from_hsv(fposmod(c.h + hue, 1.0), clampf(c.s * sat, 0.0, 1.0), c.v, c.a)
	var lb := float(p.get("leaf_brightness", 0.0))
	if lb != 0.0:
		c = c.lightened(lb) if lb > 0.0 else c.darkened(-lb)
	sp["color"] = c
	if sp.has("bark"):
		var b: Color = sp["bark"]
		var bt := float(p.get("bark_tone", 0.0))
		if bt != 0.0:
			b = b.lightened(bt) if bt > 0.0 else b.darkened(-bt)
		var bw := float(p.get("bark_warmth", 0.0))
		if bw != 0.0:
			var to := Color(0.55, 0.3, 0.2) if bw > 0.0 else Color(0.45, 0.46, 0.48)
			b = Color(lerpf(b.r, to.r, absf(bw) * 0.6), lerpf(b.g, to.g, absf(bw) * 0.6), lerpf(b.b, to.b, absf(bw) * 0.6), b.a)
		sp["bark"] = b


static func _make(dname: String, seed: int, lod: int, sp: Dictionary, L: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m: M = _new_m()
	m.lod = lod
	m.far = lod == 2
	m.p = sp.get("props", {})
	m.track = not m.p.is_empty()
	var c: Color = sp["color"]
	m.plates = 0.07 * float(BARK_OF.get(dname, 0))
	m.mass = MASS_OF.get(dname, 1.0)
	match dname:
		"olive", "plane", "oak", "carob", "fig", "aleppo_pine", "stone_pine", "snag", "glowtree", "grove_olive", "grove_fig", "pomegranate", "almond":
			_broadleaf(m, rng, dname, sp)
		"cypress":
			_cypress(m, rng, c, sp["bark"])
		"fir":
			_fir(m, rng, c, sp["bark"], bool(sp.get("frost", false)))
		"palm":
			_palm(m, rng, c, sp["bark"])
		"fungustree":
			_fungus_tree(m, rng, c, sp["bark"], float(sp["glow"]))
		"crystaltree":
			_crystal_tree(m, rng, c)
		"maquis":
			_shrub(m, rng, c, sp["flower"], {"n": Vector2i(4, 6), "size": 0.95, "flat": 0.85, "leaves": "oval", "leaf": 0.62, "flowers": 14, "flower": 0.05, "eye": Color(0.9, 0.85, 0.4)})
		"phrygana":
			_shrub(m, rng, c, sp["flecks"], {"n": Vector2i(3, 4), "size": 0.32, "flat": 0.8, "leaves": "lance", "leaf": 0.34, "spikes": 15})
		"rockrose":
			_shrub(m, rng, c, sp["flower"], {"n": Vector2i(3, 4), "size": 0.42, "flat": 0.85, "leaves": "oval", "leaf": 0.36, "flowers": 15, "flower": 0.07, "eye": Color(0.98, 0.78, 0.15)})
		"broom":
			_broom(m, rng, c, sp["flower"])
		"oleander":
			_oleander(m, rng, c, sp["flower"])
		"turf":
			_grass_clump(m, rng, c, 56, 0.8, Vector2(0.14, 0.4), 0.3, false)
		"golden":
			_grass_clump(m, rng, c, 40, 0.6, Vector2(0.4, 0.95), 0.35, true)
		"tuft":
			_grass_clump(m, rng, c, 26, 0.18, Vector2(0.3, 0.65), 0.55, false)
		"reeds":
			_reeds(m, rng, c)
		"poppy", "anemone":
			_cup_flowers(m, rng, c, sp["stem"], 5 if dname == "poppy" else 6, dname == "anemone")
		"daisy":
			_daisies(m, rng, c, sp["stem"])
		"asphodel":
			_asphodel(m, rng, c, sp["stem"])
		"thistle":
			_thistle(m, rng, c, sp["stem"])
		"crystal":
			return _crystal(rng, c, sp, lod)
		"fungus":
			return _fungus(rng, c, sp["stem"], float(sp["glow"]), sp, lod)
		"cactus":
			return _cactus(rng, c, sp, lod)
	_knit(m)
	sp["bark%d" % lod] = m.bark_uv
	sp["parts%d" % lod] = [m.el, m.els, m.ent] if m.track else [m.el, m.els]   # (its parts: FloraLods.organic)
	if m.track and lod == 0 or m.track and not sp.has("ents"):
		sp["ents"] = m.ents   # (its entities: Morpheas's parts - the near mesh's, else the mid one's)
	_ec_keep(m, sp, dname, lod)
	return m.arrays()


## A plant's builder: flora_ec.gd's FRec - a CosmosFlora.M that keeps its faces as a quad cage.
static func _new_m(track := false) -> M:
	if not track and not (load("res://scripts/world/ecurve/ec_edited.gd") as GDScript).call("cages"):
		return M.new()   # (the game: the plain builder - the quad cage is recorded only in Morpheas / for an edited plant, ec_edited.gd)
	var r: RefCounted = (load("res://scripts/world/life/flora_ec.gd") as GDScript).get("FRec").new()
	if r is M:
		return r
	return M.new()   # (Morpheas's copy of this script compiled on the side has an M of its own - FRec extends the game's: plain here)


## A recorded plant's cage into `sp` ("cage<lod>" - its ECM, "strays<lod>" - triangles left unpaired) when it's edited
## (Morpheas: its properties) or asked for (Engine meta "nature_ec_cages" - the tests, the sheets).
static func _ec_keep(m: M, sp: Dictionary, dname: String, lod: int) -> void:
	if not m.has_method("cage"):
		return   # (a plain M - Morpheas's side-compiled copy: no cage)
	if m.track or bool(Engine.get_meta("nature_ec_cages", false)):
		sp["cage%d" % lod] = m.call("cage", dname)
		if bool(Engine.get_meta("plant_rig", false)):
			sp["rec%d" % lod] = m   # (plant_rig.gd: the rig's source - kept only when it's asked for)
		m.call("_flush")
		sp["strays%d" % lod] = int(m.get("strays"))


# --- The mesh builder --------------------------------------------------------------

## Packed arrays (indexed), smooth normals set here. UV.x the glow (> 0.9: rigid),
## UV.y how far the vertex sways; UV2.x 1 on leaves, UV2.y the fade distance.
class M:
	extends RefCounted
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	var far := false
	var lod := 1        # 0 near: twigs and leaves; 1 the crown as clumps; 2 far: no twigs, coarse clumps
	var leaf_k := 1.0      # (its leaf cards' size, x a tree's - a shrub's smaller)
	var leaf_shape := ""   # (near: the clumps' leaves - LEAVES)
	var bark := Color(0.35, 0.3, 0.25)
	var silver := false # (leaves pale beneath: olive)
	var sway := 1.0     # (UV.y = height x this)
	var stiff := 0.0    # m: no sway below this (a big tree's trunk - the wind bends its crown; flora.gdshaderinc moves the trunk only in a gale)
	var leaf := 0.0
	var plates := 0.0   # (its bark: 0.07 x BARK_OF - UV2.x on its wood)
	var mass := 1.0     # (its crown's clumps' foliage - UV2.x on them: MASS_OF)
	var bark_uv := PackedFloat32Array()   # (4 a vertex: where on its limb - the cosine and sine round it, up it in the picture's heights, the pictures round it; w 0: none. FloraLods' CUSTOM1)
	var on_limb := Vector4.ZERO
	var fade := 0.0
	var glow := 0.0
	# The tree's parts (FloraLods.organic - its levels of detail): each vertex's part
	# (el; -1 the body: trunk, the big limbs, a spire's column), each part
	# {kind: branch / twig / card / clump, at: where it grows from, ...}.
	var el := PackedInt32Array()
	var els: Array = []
	var cur := -1
	# Its properties (CosmosFlora.PROPS / PARTS: AssetProps.values - none: as the game makes it) and, with them, its
	# entities (Morpheas's parts): each vertex's (ent; -1 none), each {kind: trunk / branches / foliage, at, dir,
	# parent (an entity, -1 none)}; the tips' limbs (tip_ents: as the tips).
	var p := {}
	var track := false
	var ent := PackedInt32Array()
	var ents: Array = []
	var cur_ent := -1
	var tip_ents: Array = []

	## Property `key` (its default `d`: not set).
	func k(key: String, d: float) -> float:
		return float(p.get(key, d))

	## A new entity from here on (tracking): its index (-1 not tracking).
	func entity(kind: String, at: Vector3, dir: Vector3, parent: int) -> int:
		if not track:
			return -1
		ents.append({"kind": kind, "at": at, "dir": dir, "parent": parent})
		cur_ent = ents.size() - 1
		return cur_ent

	## A new part from here on (its vertices): its index.
	func part(kind: String, at: Vector3, extra := {}) -> int:
		var e := extra.duplicate()
		e["kind"] = kind
		e["at"] = at
		els.append(e)
		cur = els.size() - 1
		return cur

	func add(q: Vector3, n: Vector3, col: Color) -> int:
		el.append(cur)
		bark_uv.append(on_limb.x); bark_uv.append(on_limb.y); bark_uv.append(on_limb.z); bark_uv.append(on_limb.w)
		if track:
			ent.append(cur_ent)
		v.append(q)
		nr.append(n)
		c.append(col)
		uv.append(Vector2(glow, maxf(q.y - stiff, 0.0) * sway))
		uv2.append(Vector2(leaf if leaf > 0.0 else plates, fade))
		return v.size() - 1

	## A triangle wound to face its vertices' normals (Godot's front faces wind clockwise).
	func tri(a: int, b: int, d: int) -> void:
		var out := nr[a] + nr[b] + nr[d]
		if (v[d] - v[a]).cross(v[b] - v[a]).dot(out) >= 0.0:
			ix.append(a); ix.append(b); ix.append(d)
		else:
			ix.append(a); ix.append(d); ix.append(b)

	func quad(a: int, b: int, d: int, e: int) -> void:
		tri(a, b, d)
		tri(a, d, e)

	## A loft: `n` rings of `sides` vertices from `base` (ring after ring), quads between them. FRec keeps it as a
	## lofted cage object (rings of 8 on arcs).
	func loft(base: int, n: int, sides: int) -> void:
		for i in n - 1:
			for s in sides:
				var a := base + i * sides + s
				var b := base + i * sides + (s + 1) % sides
				quad(a, b, b + sides, a + sides)

	## A leaf card: a quad from `at` along `up` (`l` long, `w` wide across `side`)
	## the shader cuts into leaves of `type` (CARD_*) - UV2.x 3 + u (5 + u: pale
	## beneath), UV2.y -(1 + 2 type + v).
	func card(at: Vector3, side: Vector3, up: Vector3, w: float, l: float, n: Vector3, col: Color, type: int) -> void:
		var base := v.size()
		var ux := 5.0 if silver else 3.0
		for i in 4:
			el.append(cur)
			bark_uv.append(0.0); bark_uv.append(0.0); bark_uv.append(0.0); bark_uv.append(0.0)
			if track:
				ent.append(cur_ent)
			var u := float(i == 1 or i == 2)
			var t := float(i >= 2)
			var pt := at + side * (u - 0.5) * w + up * t * l
			v.append(pt)
			nr.append(n)
			c.append(col * (0.8 + 0.25 * t))
			uv.append(Vector2(glow, maxf(pt.y - stiff, 0.0) * sway))
			uv2.append(Vector2(ux + u * 0.999, -(1.0 + 2.0 * type + t * 0.999)))
		quad(base, base + 1, base + 2, base + 3)

	func arrays() -> Array:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nr
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = ix
		return arr


static func _perp(ax: Vector3) -> Vector3:
	return ax.cross(Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.FORWARD).normalized()


static func _rdir(rng: RandomNumberGenerator) -> Vector3:
	return Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()


## A smooth tube along `pts` (radii `rs`), `sides` round: lobes (a gnarled
## trunk's ridges, twisting up it), bark streaks, mottled patches.
static func _tube(m: M, seed: int, pts: PackedVector3Array, rs: PackedFloat32Array, sides: int, col: Color,
		lobe := 0.0, twist := 0.0, mottle := 0.0, patch := Color(), ridges := 3.0, streaks := 1.0) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	if pts.size() < 2:
		return
	# Both ends closed by a dome of rings (quads to a tiny ring - no holes: a twig's tip, the trunk's top under its
	# forks, a limb's foot inside its parent - nothing open to see into); `bend` tilts a dome ring's normals along the tube.
	pts = pts.duplicate()
	rs = rs.duplicate()
	var bend := PackedFloat32Array()
	bend.resize(pts.size())
	var t0 := (pts[0] - pts[1]).normalized()
	var t1 := (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()
	var r0 := rs[0]
	var r1 := rs[rs.size() - 1]
	for e in [[0.35, 0.72, 0.7], [0.6, 0.004, 1.0]]:   # (out along the end's direction by e0 x its radius, the ring e1 of it, normals e2 along)
		if r1 > 0.02:   # (an end already a point - a crystal's, a reed's tip - closed as it is)
			pts.append(pts[pts.size() - 1] + t1 * r1 * (float(e[0]) - (0.35 if float(e[0]) > 0.4 else 0.0)))
			rs.append(maxf(r1 * float(e[1]), 0.004))
			bend.append(float(e[2]))
		if r0 > 0.02:
			pts.insert(0, pts[0] + t0 * r0 * (float(e[0]) - (0.35 if float(e[0]) > 0.4 else 0.0)))
			rs.insert(0, maxf(r0 * float(e[1]), 0.004))
			bend.insert(0, -float(e[2]))
	var n := pts.size()
	for i in n:   # (an end of radius 0 a tiny ring - no zero-length edges in the cage)
		rs[i] = maxf(rs[i], 0.004)
	var streak := PackedFloat32Array()
	for s in sides:
		var st := r.randf_range(0.78, 1.12)
		streak.append(st if streaks == 1.0 else maxf(0.95 + (st - 0.95) * streaks, 0.05))
	var ph := r.randf() * TAU
	var p := _perp((pts[1] - pts[0]).normalized())
	var base := m.v.size()
	# (its bark laid round it: whole pictures about, as many as the thickest of it takes, and up it as they're wide there)
	var fat := 0.0
	for q in rs:
		fat = maxf(fat, q)
	var about := maxf(roundf(TAU * fat * 0.8 / BARK_M), 1.0)
	var up := r.randf()
	for i in n:
		if i > 0:
			up += pts[i].distance_to(pts[i - 1]) * about / (TAU * maxf((rs[i] + rs[i - 1]) * 0.5, fat * 0.25))
		var tan: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		p = (p - tan * p.dot(tan)).normalized()
		var q := tan.cross(p)
		var tt := float(i) / (n - 1)
		for s in sides:
			var a := TAU * s / sides
			var dv := p * cos(a) + q * sin(a)
			var k := 1.0 + lobe * sin(ridges * a + twist * tt + ph) + lobe * 0.5 * sin(5.0 * a - twist * tt * 1.3)
			var cc := col * (streak[s] * r.randf_range(0.92, 1.05))
			if mottle > 0.0 and r.randf() < mottle:
				cc = patch * r.randf_range(0.9, 1.08)
			cc.a = 1.0
			var nv := dv if bend[i] == 0.0 else (dv * (1.0 - absf(bend[i])) + tan * bend[i]).normalized()
			m.on_limb = Vector4(cos(a), sin(a), up, about)
			m.add(pts[i] + dv * rs[i] * k, nv, cc)
	m.on_limb = Vector4.ZERO
	m.loft(base, n, sides)
	if fat > 0.045 and not m.far:   # (its thicker limbs: grown into each other when it's done - _knit)
		m.set_meta("tubes", (m.get_meta("tubes", []) as Array) + [[base, m.v.size(), fat]])


## A tree's trunk, thick limbs and roots grown into each other (SkinBlend): no crease where one leaves another, and near a
## join each point's bark says so - its limb's number of pictures (CUSTOM1.w, whole) and up to 0.45 more: there the bark is
## laid through the whole tree, not round the limb (flora.gdshaderinc), so it runs on from one to the other.
static func _knit(m: M) -> void:
	var tubes: Array = m.get_meta("tubes", [])
	if tubes.size() < 2:
		return
	var parts: Array = []
	for t: Array in tubes:
		parts.append({"v": m.v.slice(t[0], t[1]), "n": m.nr.slice(t[0], t[1]), "k": minf(float(t[2]) * 0.8, 0.3), "j": PackedFloat32Array()})
	preload("res://scripts/world/looks/skin_blend.gd").run(parts)
	for q in tubes.size():
		var at: int = tubes[q][0]
		var j: PackedFloat32Array = parts[q]["j"]
		if j.is_empty():
			continue
		for i in j.size():
			m.v[at + i] = parts[q]["v"][i]
			m.nr[at + i] = parts[q]["n"][i]
			if m.bark_uv[(at + i) * 4 + 3] > 0.0:
				m.bark_uv[(at + i) * 4 + 3] += 0.45 * j[i]


## A limb (and its limbs, `depth` deep): a bending tube from `at` along `dir`;
## its tips (where the leaves go) appended to `tips` as [point, direction, length]. Grown out of its parent (`tan` the way
## that goes there, `rp` how thick it is): its foot starts inside it, going its way, and bends out thick - a fork, no stub.
static func _limb(m: M, rng: RandomNumberGenerator, at: Vector3, dir: Vector3, length: float, r0: float, depth: int,
		P: Dictionary, tips: Array, col: Color, sides: int, tan0 := Vector3.ZERO, rp := 0.0) -> void:
	var segs: int = P.get("segs", 3)
	var pts := PackedVector3Array([at])
	var rs := PackedFloat32Array([r0])
	var d := dir
	var cur := at
	var taper: float = P.get("taper", 0.55)
	for s in segs:
		d = (d + _rdir(rng) * float(P.get("wiggle", 0.3)) + Vector3.UP * float(P.get("rise", 0.2))).normalized()
		cur += d * length / segs
		pts.append(cur)
		rs.append(lerpf(r0, r0 * taper, float(s + 1) / segs))
	var seed := rng.randi()
	var was := m.cur
	var was_ent := m.cur_ent
	var me := m.entity("branches", at, dir, was_ent)   # (each limb its own: Morpheas's parts)
	if depth <= 1:   # (the small limbs: parts that go with distance - the bigger ones the body)
		m.part("branch", at, {"depth": depth, "len": length})
	if not (m.lod >= 1 and depth == 0):   # (the twigs: only up close - inside the clumps further off)
		var tp := pts
		var tr := rs
		if rp > 0.0 and depth >= 1 and not m.far and not P.get("hard", false):
			var u := (pts[1] - at).normalized()
			var on := minf(rp * 1.8, at.distance_to(pts[1]) * 0.6)
			var foot := minf(rp * 0.94, r0 * 1.55)
			tp = pts.slice(1)
			tr = rs.slice(1)
			for e: Array in [[at + u * on, r0 * 1.04], [at + (tan0 * 0.35 + u * 0.65) * on * 0.5, lerpf(r0, foot, 0.5)], [at - tan0 * rp * 0.5, foot]]:
				tp.insert(0, e[0])
				tr.insert(0, e[1])
		_tube(m, seed, tp, tr, sides, col, float(P.get("lobe", 0.0)) * (1.0 if depth >= int(P.get("depth", 2)) else 0.4),
			float(P.get("twist", 0.0)), float(P.get("mottle", 0.0)), P.get("patch", col))
	m.cur = was
	if depth <= 0:
		tips.append([cur, d, length])
		if m.track:
			m.tip_ents.append(me)
		m.cur_ent = was_ent
		return
	var kids := maxi(rng.randi_range(int(P.get("kids", Vector2i(2, 3)).x), int(P.get("kids", Vector2i(2, 3)).y)) + int(P.get("more_kids", 0)), 1)
	var from: float = P.get("from", 0.45)
	var turn0 := rng.randf() * TAU
	for k in kids:
		var t := rng.randf_range(from, 1.0) if k < kids - 1 else 1.0
		var fi := t * segs
		var i0 := mini(int(fi), segs - 1)
		var f := fi - i0
		var pt := pts[i0].lerp(pts[i0 + 1], f)
		var tan := (pts[i0 + 1] - pts[i0]).normalized()
		var rr := lerpf(rs[i0], rs[i0 + 1], f)
		var side := _perp(tan).rotated(tan, turn0 + k * float(P.get("turn_step", 2.4)) + rng.randf_range(-0.4, 0.4) * float(P.get("turn_jit", 1.0)))
		var sa: float = float(P.get("spread", 0.7)) * rng.randf_range(0.75, 1.2)
		var kd := (tan * cos(sa) + side * sin(sa)).normalized()
		if kd.y < 0.15 and pt.y < 2.6:   # (low on the tree: up and out, never down to the ground)
			kd = Vector3(kd.x, 0.15 + 0.25 * absf(kd.y), kd.z).normalized()
		_limb(m, rng, pt, kd, length * float(P.get("shrink", 0.7)) * rng.randf_range(0.8, 1.15), rr * float(P.get("kid_r", 0.75)),
			depth - 1, P, tips, col, maxi(sides - 1, 3), tan, rr)
	m.cur_ent = was_ent


## A foliage clump: a lumpy ellipsoid at `c` (radii `r`), its normals bent
## toward the crown's (centre `cc`, radii `cr`) - the crown shaded as one -
## darker inside and below; leaf sprays (small triangles) breaking its outline.
static func _clump(m: M, seed: int, c: Vector3, r: Vector3, col: Color, cc: Vector3, cr: Vector3, sprays := 16, fleck := 0.0, fleck_col := Color()) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = seed
	if m.lod == 0 and m.leaf_shape != "":
		var was := m.cur
		m.part("clump", c, {"r": r, "col": col, "mass": m.mass, "cc": cc, "cr": cr, "seed": seed, "fleck": fleck, "fleck_col": fleck_col, "ent": m.cur_ent})
		_leaf_cloud(m, rr, c, r, col, cc, cr, fleck, fleck_col)
		m.cur = was
		return
	var ico: Array = (load("res://scripts/world/life/flora_ec.gd") as GDScript).call("ball", 0 if m.far or (m.leaf_shape != "" and sprays > 0) else 1)   # (a quad ball; a tree's crown: coarse lumps, its leaf cards make the shape)
	var vs: Array = ico[0]
	var fs: Array = ico[1]
	var base := m.v.size()
	var ph := Vector3(rr.randf() * TAU, rr.randf() * TAU, rr.randf() * TAU)
	var lumpy := rr.randf_range(0.14, 0.26) * m.k("clump_lumps", 1.0)
	m.leaf = m.mass
	for u: Vector3 in vs:
		var k := 1.0 + lumpy * (sin(u.x * 3.1 + ph.x) * sin(u.y * 2.7 + ph.y) + 0.6 * sin(u.z * 4.3 + ph.z + u.x * 2.0))
		var p := c + u * r * k
		var own := (u / r).normalized()
		var cn := ((p - cc) / cr)
		var depth := clampf(cn.length(), 0.0, 1.2)
		var n := own.lerp(cn.normalized(), 0.55).normalized()
		var hy := clampf((p.y - (cc.y - cr.y)) / (2.0 * cr.y), 0.0, 1.0)
		var shade := lerpf(1.0, (0.45 + 0.45 * pow(hy, 0.8)) * (0.7 + 0.32 * minf(depth, 1.0)), CROWN_SHADE) * (0.92 + 0.16 * clampf(u.y, -1.0, 1.0))
		var cl := col * shade
		if fleck > 0.0 and rr.randf() < fleck:   # (a patch of it: half way to it, shaded as the rest - as its leaf cards' mix looks from afar)
			cl = cl.lerp(fleck_col * shade, 0.45)
		cl.a = 1.0
		m.add(p, n, cl)
	for f in fs:
		if f.size() == 4:
			if m.has_method("quad_ccw"):
				m.call("quad_ccw", base + f[0], base + f[1], base + f[2], base + f[3])
			else:
				m.quad(base + f[0], base + f[1], base + f[2], base + f[3])
		else:
			m.tri(base + f[0], base + f[1], base + f[2])
	if not m.far and m.leaf_shape == "":   # (a bush's: leaf sprays on its skin, tilted out - a ragged outline)
		for i in sprays:
			var u: Vector3 = vs[rr.randi() % vs.size()]
			var p := c + u * r * rr.randf_range(0.9, 1.05)
			var t1 := _perp(u).rotated(u, rr.randf() * TAU)
			var t2 := u.cross(t1)
			var tilt := rr.randf_range(0.5, 0.9)
			var a1 := (t1 * cos(tilt) + u * sin(tilt)).normalized()
			var len := minf(r.x, r.z) * rr.randf_range(0.22, 0.36)
			var n := ((p - cc) / cr).normalized().lerp(u, 0.4).normalized()
			var hy := clampf((p.y - (cc.y - cr.y)) / (2.0 * cr.y), 0.0, 1.0)
			var cl := col * ((0.55 + 0.55 * hy) * rr.randf_range(0.85, 1.15))
			if fleck > 0.0 and rr.randf() < fleck:
				cl = fleck_col * (0.85 + 0.2 * hy)
			cl.a = 1.0
			var a := m.add(p - a1 * len * 0.3, n, cl * 0.85)
			var b := m.add(p + t2 * len * 0.35, n, cl)
			var e := m.add(p + a1 * len, n, cl * 1.08)
			var f := m.add(p - t2 * len * 0.35, n, cl)
			m.quad(a, b, e, f)
	elif not m.far:   # (a tree's: leaf cards on its skin, tilted out - a leafy outline)
		var type: int = CARD_OF.get(m.leaf_shape, CARD_OVAL)
		for i in sprays:
			var u: Vector3 = vs[rr.randi() % vs.size()]
			var p := c + u * r * rr.randf_range(0.85, 1.0)
			var out := u
			var t1 := _perp(out).rotated(out, rr.randf() * TAU)
			var tilt := rr.randf_range(0.4, 0.9)
			var up := (t1 * cos(tilt) + out * sin(tilt)).normalized()
			var n := ((p - cc) / cr).normalized().lerp(out, 0.4).normalized()
			var side := n.cross(up).normalized()
			var len := minf(minf(r.x, r.z) * rr.randf_range(0.5, 0.75), 1.0)
			var hy := clampf((p.y - (cc.y - cr.y)) / (2.0 * cr.y), 0.0, 1.0)
			var cl := col * ((0.55 + 0.55 * hy) * rr.randf_range(0.85, 1.15))
			if fleck > 0.0 and rr.randf() < fleck:
				cl = cl.lerp(fleck_col, 0.5)
			cl.a = 1.0
			m.card(p - up * len * 0.3, side, up, len, len, n, cl, type)
	m.leaf = 0.0


## Clumps at the tips, shaded as one crown.
static func _crown(m: M, rng: RandomNumberGenerator, tips: Array, size: Vector2, flat: float, col: Color, extra: int,
		fleck := 0.0, fleck_col := Color(), sprays := 11) -> void:
	if tips.is_empty():
		return
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := -lo
	for t in tips:
		lo = lo.min(t[0])
		hi = hi.max(t[0])
	var rad := rng.randf_range(size.x, size.y) * m.k("crown_size", 1.0)
	var cc := (lo + hi) * 0.5
	var was_ent := m.cur_ent
	var variety := m.k("clump_variety", 1.0)
	var weight := 0.4 * m.k("clump_weight", 1.0)
	var lift := 0.3 * m.k("clump_lift", 1.0)
	var tint := 0.07 * m.k("crown_tint", 1.0)
	if m.far and tips.size() > MAX_CLUMPS:   # (far: a crown of so many clumps at most)
		tips = tips.duplicate()
		for i in tips.size():
			var j := rng.randi() % tips.size()
			var tmp = tips[i]
			tips[i] = tips[j]
			tips[j] = tmp
		tips.resize(MAX_CLUMPS)
	var cr := ((hi - lo) * 0.5 + Vector3.ONE * rad).max(Vector3.ONE * 0.5)
	for t in tips:
		var rv := rng.randf_range(0.75, 1.2)
		if variety != 1.0:
			rv = maxf(0.975 + (rv - 0.975) * variety, 0.1)
		var r := rad * rv * (minf(pow(float(t[3]), weight), 1.7) if t.size() > 3 else 1.0)
		var seed := rng.randi()
		var tl := col.lightened(rng.randf_range(-tint, tint))
		var at: Vector3 = t[0] + (t[1] as Vector3) * r * lift
		m.entity("foliage", at, t[1], int(t[4]) if t.size() > 4 else was_ent)   # (each clump its own: Morpheas's parts)
		_clump(m, seed, at, Vector3(r, r * flat, r), tl, cc, cr, sprays, fleck, fleck_col)
	# (fill: clumps inside the crown - no see-through holes)
	var fs := m.k("fill_spread", 1.0)
	for i in maxi(extra + int(m.k("crown_fill", 0.0)), 0):
		var p := cc + Vector3(rng.randf_range(-0.6, 0.6) * fs * (cr.x - rad), rng.randf_range(-0.2, 0.5) * fs * (cr.y - rad * flat), rng.randf_range(-0.6, 0.6) * fs * (cr.z - rad))
		var r := rad * rng.randf_range(0.9, 1.3)
		var seed := rng.randi()
		if m.track:   # (on the limb of the nearest tip)
			var near := was_ent
			var nd := INF
			for t in tips:
				if t.size() > 4 and p.distance_to(t[0]) < nd:
					nd = p.distance_to(t[0])
					near = int(t[4])
			m.entity("foliage", p, (p - cc).normalized() if p != cc else Vector3.UP, near)
		_clump(m, seed, p, Vector3(r, r * flat, r), col.darkened(0.08 * m.k("fill_shade", 1.0)), cc, cr, sprays / 2, fleck, fleck_col)
	m.cur_ent = was_ent


# --- Leaves (the near meshes) -------------------------------------------------------

const CARD_LANCE := 0     # (the leaf cards' shapes - flora.gdshader cuts them)
const CARD_OVAL := 1
const CARD_BROAD := 2
const CARD_NEEDLES := 3
const CARD_FAN := 4
const CARD_FIR := 5
const CROWN_SHADE := 0.6  # (how much darker a crown is inside and beneath: the sun's shadow and the sky's light do the rest)
const CARD_BLOSSOM := 10  # (a twig in flower)
const CARD_FROND := 8     # (a palm's whole frond along its strip)
const BARK_M := 1.4       # (m round a limb a bark picture spans: tools/make_tree_textures.py SIZE)
## Each tree's bark (tools/make_tree_textures.py BARKS: 0 ridged, 1 gnarled, 2 plates, 3 flaking, 4 smooth, 5 a palm's, 6 strips).
const BARK_OF := {"olive": 1, "snag": 1, "aleppo_pine": 2, "stone_pine": 2, "fir": 2, "plane": 3, "fig": 4, "carob": 4, "palm": 5, "cypress": 6,
	"grove_olive": 1, "grove_fig": 4, "pomegranate": 1, "almond": 0}
## The foliage on a crown's clumps where it isn't leaves (UV2.x: 1 leaves, 1.4 needles, 1.8 a cypress's; a petal 0.6: none).
const MASS_OF := {"aleppo_pine": 1.4, "stone_pine": 1.4, "fir": 1.4, "cypress": 1.8}
const CARD_OF := {"lance": CARD_LANCE, "oval": CARD_OVAL, "broad": CARD_BROAD, "needles": CARD_NEEDLES, "fan": CARD_FAN, "fir": CARD_FIR, "blossom": CARD_BLOSSOM}

## Each tree's leaves: lance (olive: narrow, silver beneath), oval (oak, carob),
## broad (plane, fig: lobed, palm-veined), needles (pines: tufts).
const SHRUBS := ["maquis", "phrygana", "rockrose", "oleander"]   # (leafy up close too: _shrub, _oleander)
const LEAVES := {"olive": "lance", "oak": "oval", "carob": "oval", "plane": "broad", "fig": "broad",
	"aleppo_pine": "needles", "stone_pine": "needles", "grove_olive": "lance", "grove_fig": "broad", "pomegranate": "oval", "almond": "blossom"}


## A clump up close: twigs out through it, and along them cards of leaves -
## sprays of single leaves the shader cuts out (each leaf its own shade), pine
## needles in crossed tufts; turned every way, facing out of the crown.
static func _leaf_cloud(m: M, rr: RandomNumberGenerator, c: Vector3, r: Vector3, col: Color, cc: Vector3, cr: Vector3, fleck: float, fleck_col: Color) -> void:
	var type: int = CARD_OF.get(m.leaf_shape, CARD_OVAL)
	var shape := int(m.k("leaf_shape", 0.0))
	if shape > 0:
		type = [CARD_LANCE, CARD_OVAL, CARD_BROAD, CARD_NEEDLES, CARD_FAN][shape - 1]
	var twigs := int(m.k("twig_count", 5.0 if m.leaf_k == 1.0 else 3.0))
	var t_rise := 0.3 * m.k("twig_rise", 1.0)
	var t_len := 0.7 * m.k("twig_length", 1.0)
	var t_girth := 0.035 * m.k("twig_girth", 1.0)
	var starts: Array = []
	var ends: Array = []
	var twig_el: Array = []
	var clump := m.cur
	var clump_ent := m.cur_ent
	var out0 := ((c - cc) / cr)
	for k in twigs:
		var d := (_rdir(rr) + Vector3.UP * t_rise + out0 * 0.8).normalized()
		var a := c - d * minf(r.x, r.y) * 0.4
		var e := c + d * r * t_len
		starts.append(a)
		ends.append(e)
		twig_el.append(m.part("twig", a, {"clump": clump}))
		if m.track and clump_ent >= 0:   # (each twig its own: a small branch on the clump's limb - Morpheas's parts)
			m.entity("branches", a, d, int(m.ents[clump_ent]["parent"]))
		_tube(m, rr.randi(), PackedVector3Array([a, e]), PackedFloat32Array([t_girth * minf(r.x, 2.0), 0.012]), 3, m.bark)
		m.cur_ent = clump_ent
	var size: float = float({CARD_LANCE: 0.6, CARD_OVAL: 0.62, CARD_BROAD: 0.72, CARD_NEEDLES: 0.62}.get(type, 0.6)) * m.k("leaf_size", 1.0) * m.leaf_k * (clampf(minf(r.x, r.z) * 0.95, 1.2, 1.75) if m.leaf_k == 1.0 else 1.0)   # (a wide clump's cards bigger: its skin covered)
	var cards := int(clampf(r.x * r.z * (26.0 if type != CARD_LANCE else 44.0), 20.0 if type != CARD_LANCE else 34.0, 64.0 if type != CARD_NEEDLES else 40.0)) if m.leaf_k == 1.0 else 34
	var lc_k := m.k("leaf_count", 1.0)
	if lc_k != 1.0:
		cards = maxi(int(round(cards * lc_k)), 1)
	var l_spread := 0.65 * m.k("leaf_spread", 1.0)
	var l_scatter := 0.6 * m.k("leaf_scatter", 1.0)
	var l_flat := 0.7 * m.k("leaf_flatness", 1.0)
	var l_base := 0.35 * m.k("leaf_base", 1.0)
	var l_light := 0.55 * m.k("leaf_light", 1.0)
	var l_var := m.k("leaf_variation", 1.0)
	var l_w := m.k("leaf_width", 1.0)
	var l_l := m.k("leaf_length", 1.0)
	m.leaf = m.mass
	for s in cards:
		var k := s % twigs
		var t := rr.randf_range(0.25, 1.0)
		var at: Vector3 = (starts[k] as Vector3).lerp(ends[k], t)
		# (out to the clump's skin, mostly: a full crown, not a ball of twigs)
		var off := _rdir(rr)
		at = at.lerp(c + off * r * rr.randf_range(0.55, 1.0), l_spread)
		var cn := ((at - cc) / cr)
		var hy := clampf((at.y - (cc.y - cr.y)) / (2.0 * cr.y), 0.0, 1.0)
		var shade := lerpf(1.0, (0.55 + l_light * pow(hy, 0.8)) * (0.72 + 0.32 * minf(cn.length(), 1.0)), CROWN_SHADE)
		var lv := rr.randf_range(0.88, 1.12)
		if l_var != 1.0:
			lv = maxf(1.0 + (lv - 1.0) * l_var, 0.05)
		var lc := col * shade * lv
		if fleck > 0.0 and rr.randf() < fleck * 0.5:
			lc = lc.lerp(fleck_col, 0.4)
		lc.a = 1.0
		var nrm := cn.normalized().lerp(off, 0.3).lerp(Vector3.UP, 0.25).normalized()
		var up := ((ends[k] - starts[k]) as Vector3).normalized().lerp(off, l_scatter).normalized()
		up = (up - nrm * up.dot(nrm) * l_flat).normalized()
		var side := nrm.cross(up).normalized().rotated(up, rr.randf_range(-0.95, 0.95))   # (each turned about its stalk its own way: some always face you, none a flat shell)
		var l := size * rr.randf_range(0.8, 1.2)
		var p0 := at - up * l * l_base
		m.part("card", p0, {"twig": twig_el[k], "clump": clump, "area": l * l})
		m.card(p0, side, up, l * l_w, l * l_l, nrm, lc, type)
		if type == CARD_NEEDLES and s % 2 == 0:   # (a tuft: two cards crossed - one part)
			m.card(p0, (up.cross(side) - nrm * 0.0).normalized(), up, l, l, nrm, lc * 0.92, type)
	# (a dark leafy heart inside the clump: the crown full, not seen through - gone as its far clump comes)
	m.part("branch", c, {"depth": 1, "len": r.x})
	var heart: Array = (load("res://scripts/world/life/flora_ec.gd") as GDScript).call("ball", 0)
	var hb := m.v.size()
	for u: Vector3 in heart[0]:
		var q := c + u * r * (0.46 + 0.06 * sin(u.x * 5.0 + c.x * 3.0))
		var hy := clampf((q.y - (cc.y - cr.y)) / (2.0 * cr.y), 0.0, 1.0)
		var hc := col * ((0.5 if m.leaf_shape != "lance" else 0.6) + 0.25 * hy)   # (a silvery crown's heart lighter)
		hc.a = 1.0
		m.add(q, ((q - cc) / cr).normalized().lerp(u, 0.6).normalized(), hc)
	for f: Array in heart[1]:
		if m.has_method("quad_ccw"):
			m.call("quad_ccw", hb + f[0], hb + f[1], hb + f[2], hb + f[3])
		else:
			m.quad(hb + f[0], hb + f[1], hb + f[2], hb + f[3])
	m.leaf = 0.0
	m.cur = clump


# --- Trees -----------------------------------------------------------------------

const MAX_CLUMPS := 15
const TIP_BUDGET := 16    # (a crown's clumps at most: the nearest tips' clumps merged into bigger ones)


## Tips merged, nearest first, down to `budget` - each [point, direction, length, weight] (+ its limb's entity,
## `ents` given: the heavier one's).
static func _merge_tips(tips: Array, budget: int, ents: Array = []) -> Array:
	var out: Array = []
	for i in tips.size():
		var t: Array = tips[i]
		out.append([t[0], t[1], t[2], 1.0, ents[i]] if ents.size() == tips.size() and not ents.is_empty() else [t[0], t[1], t[2], 1.0])
	while out.size() > budget:
		var best := INF
		var bi := 0
		var bj := 1
		for i in out.size():
			for j in range(i + 1, out.size()):
				var d: float = (out[i][0] as Vector3).distance_squared_to(out[j][0])
				if d < best:
					best = d
					bi = i
					bj = j
		var a: Array = out[bi]
		var b: Array = out[bj]
		var w: float = a[3] + b[3]
		out[bi] = [(a[0] * a[3] + b[0] * b[3]) / w, ((a[1] as Vector3) + (b[1] as Vector3)).normalized(), maxf(a[2], b[2]), w]
		if a.size() > 4:
			out[bi].append(a[4] if a[3] >= b[3] else b[4])
		out.remove_at(bj)
	return out

const TREE := {
	# trunk: height, radius, lean, stems; limbs (P); crown: clump radius, flatness, fill, sprays
	"olive": {"h": Vector2(1.5, 2.3), "r": Vector2(0.4, 0.56), "lean": 0.35, "roots": 6, "stems": Vector2i(1, 3), "crown": Vector2(0.85, 1.15), "flat": 0.72, "fill": 3,
		"P": {"depth": 2, "kids": Vector2i(2, 3), "spread": 0.75, "rise": 0.12, "wiggle": 0.5, "shrink": 0.72, "len": 2.2, "from": 0.4,
			"lobe": 0.22, "twist": 5.0, "taper": 0.6, "segs": 3}, "fleck": 0.3, "fleck_col": Color(0.72, 0.77, 0.66)},
	"plane": {"h": Vector2(2.4, 3.4), "r": Vector2(0.46, 0.62), "lean": 0.08, "roots": 5, "stems": Vector2i(1, 1), "crown": Vector2(1.8, 2.4), "flat": 0.8, "fill": 4,
		"P": {"depth": 2, "kids": Vector2i(3, 4), "spread": 0.8, "rise": 0.2, "wiggle": 0.25, "shrink": 0.7, "len": 5.5, "from": 0.35,
			"mottle": 0.35, "patch": Color(0.62, 0.6, 0.5), "taper": 0.55, "segs": 3}, "fleck": 0.22, "fleck_col": Color(0.74, 0.7, 0.24)},
	"oak": {"h": Vector2(1.8, 2.8), "r": Vector2(0.42, 0.56), "lean": 0.1, "roots": 5, "stems": Vector2i(1, 1), "crown": Vector2(1.5, 2.0), "flat": 0.78, "fill": 4,
		"P": {"depth": 2, "kids": Vector2i(3, 4), "spread": 0.85, "rise": 0.25, "wiggle": 0.4, "shrink": 0.68, "len": 3.4, "from": 0.35,
			"lobe": 0.08, "twist": 2.0, "taper": 0.55, "segs": 3}},
	"carob": {"h": Vector2(0.9, 1.4), "r": Vector2(0.28, 0.38), "lean": 0.15, "stems": Vector2i(1, 2), "crown": Vector2(1.5, 1.9), "flat": 0.75, "fill": 4,
		"P": {"depth": 2, "kids": Vector2i(3, 4), "spread": 1.0, "rise": 0.1, "wiggle": 0.35, "shrink": 0.66, "len": 2.6, "from": 0.3,
			"lobe": 0.1, "twist": 2.0, "taper": 0.55, "segs": 3}},
	"fig": {"h": Vector2(0.5, 0.9), "r": Vector2(0.16, 0.24), "lean": 0.5, "stems": Vector2i(3, 4), "crown": Vector2(1.1, 1.4), "flat": 0.8, "fill": 2,
		"P": {"depth": 2, "kids": Vector2i(2, 3), "spread": 0.8, "rise": 0.18, "wiggle": 0.35, "shrink": 0.7, "len": 2.0, "from": 0.4,
			"taper": 0.6, "segs": 3}},
	"aleppo_pine": {"h": Vector2(4.5, 7.0), "r": Vector2(0.24, 0.34), "lean": 0.22, "stems": Vector2i(1, 1), "crown": Vector2(1.1, 1.5), "flat": 0.55, "fill": 1,
		"P": {"depth": 2, "kids": Vector2i(3, 5), "spread": 1.05, "rise": 0.12, "wiggle": 0.35, "shrink": 0.62, "len": 3.2, "from": 0.55,
			"lobe": 0.05, "taper": 0.5, "segs": 3}, "sinuous": 0.35},
	"stone_pine": {"h": Vector2(6.5, 9.5), "r": Vector2(0.3, 0.42), "lean": 0.1, "stems": Vector2i(1, 1), "crown": Vector2(2.0, 2.6), "flat": 0.36, "fill": 4,
		"P": {"depth": 2, "kids": Vector2i(3, 4), "spread": 0.75, "rise": 0.05, "wiggle": 0.2, "shrink": 0.6, "len": 2.6, "from": 0.8,
			"taper": 0.55, "segs": 3}, "fork": Vector2i(3, 5), "fork_spread": 0.55},
	"snag": {"h": Vector2(2.5, 4.0), "r": Vector2(0.24, 0.34), "lean": 0.2, "stems": Vector2i(1, 1), "crown": Vector2.ZERO, "flat": 1.0, "fill": 0,
		"P": {"depth": 2, "kids": Vector2i(2, 3), "spread": 0.7, "rise": 0.25, "wiggle": 0.45, "shrink": 0.62, "len": 3.0, "from": 0.4,
			"lobe": 0.12, "twist": 4.0, "taper": 0.35, "segs": 3}},
	# The orchards' (farm_plants.gd groves): pruned to an open cup on a short trunk, a few small clumps apart - light through them;
	# "fruit": [how many, radius (m), colour, colour at its eye], hung about the clumps' skins.
	"grove_olive": {"h": Vector2(1.0, 1.35), "r": Vector2(0.24, 0.31), "lean": 0.22, "roots": 5, "stems": Vector2i(1, 2), "crown": Vector2(0.58, 0.74), "flat": 0.8, "fill": 0,
		"P": {"depth": 2, "kids": Vector2i(2, 3), "spread": 0.95, "rise": 0.3, "wiggle": 0.45, "shrink": 0.7, "len": 1.35, "from": 0.45,
			"lobe": 0.2, "twist": 5.0, "taper": 0.6, "segs": 3}, "fork": Vector2i(3, 4), "fleck": 0.3, "fleck_col": Color(0.76, 0.81, 0.7),
		"fruit": [44, 0.022, Color(0.14, 0.13, 0.12), Color(0.3, 0.36, 0.14)]},
	"grove_fig": {"h": Vector2(0.55, 0.8), "r": Vector2(0.16, 0.21), "lean": 0.4, "stems": Vector2i(2, 3), "crown": Vector2(0.72, 0.92), "flat": 0.8, "fill": 1,
		"P": {"depth": 2, "kids": Vector2i(2, 3), "spread": 0.9, "rise": 0.22, "wiggle": 0.4, "shrink": 0.7, "len": 1.35, "from": 0.4,
			"taper": 0.6, "segs": 3}, "fruit": [34, 0.036, Color(0.25, 0.1, 0.24), Color(0.36, 0.42, 0.16)]},
	"pomegranate": {"h": Vector2(0.5, 0.75), "r": Vector2(0.14, 0.18), "lean": 0.35, "stems": Vector2i(3, 4), "crown": Vector2(0.55, 0.7), "flat": 0.9, "fill": 1,
		"P": {"depth": 2, "kids": Vector2i(2, 3), "spread": 0.75, "rise": 0.3, "wiggle": 0.4, "shrink": 0.7, "len": 1.15, "from": 0.4,
			"taper": 0.6, "segs": 3}, "fruit": [30, 0.062, Color(0.8, 0.13, 0.07), Color(0.86, 0.42, 0.14)]},
	"almond": {"h": Vector2(1.0, 1.3), "r": Vector2(0.15, 0.2), "lean": 0.15, "stems": Vector2i(1, 1), "crown": Vector2(0.55, 0.72), "flat": 0.8, "fill": 0,
		"P": {"depth": 2, "kids": Vector2i(2, 3), "spread": 0.85, "rise": 0.34, "wiggle": 0.35, "shrink": 0.7, "len": 1.45, "from": 0.4,
			"taper": 0.55, "segs": 3}, "fork": Vector2i(3, 4), "fleck": 0.35, "fleck_col": Color(1.0, 0.95, 0.96), "blossom": 90},
	"glowtree": {"h": Vector2(2.5, 4.0), "r": Vector2(0.14, 0.22), "lean": 0.25, "stems": Vector2i(1, 2), "crown": Vector2(0.45, 0.7), "flat": 1.2, "fill": 0,
		"P": {"depth": 2, "kids": Vector2i(2, 3), "spread": 0.6, "rise": 0.35, "wiggle": 0.55, "shrink": 0.75, "len": 2.2, "from": 0.5,
			"lobe": 0.15, "twist": 8.0, "taper": 0.5, "segs": 4}},
}


static func _broadleaf(m: M, rng: RandomNumberGenerator, dname: String, sp: Dictionary) -> void:
	var D: Dictionary = TREE[dname]
	var P: Dictionary = (D["P"] as Dictionary).duplicate()
	var bark: Color = sp.get("bark", sp["color"])
	if dname == "snag":
		bark = sp["color"]
	var leaf: Color = sp["color"]
	m.sway = 0.3
	m.bark = bark
	m.leaf_shape = LEAVES.get(dname, "")
	m.silver = dname in ["olive", "grove_olive"]
	# (the trunk's own, then the limbs' - their properties: none moved, the design's)
	var t_lobe := float(P.get("lobe", 0.0)) * 1.4 * m.k("trunk_lobes", 1.0)
	var t_twist := float(P.get("twist", 0.0)) * m.k("trunk_twist", 1.0)
	var t_mottle := float(P.get("mottle", 0.0)) + m.k("trunk_mottle", 0.0)
	var t_patch: Color = P.get("patch", bark if m.k("trunk_mottle", 0.0) == 0.0 else bark.lightened(0.35))
	if not m.p.is_empty():
		_limb_props(P, m)
	var h := rng.randf_range(D["h"].x, D["h"].y) * m.k("trunk_height", 1.0)
	var r0 := rng.randf_range(D["r"].x, D["r"].y) * m.k("trunk_girth", 1.0)
	var stems := rng.randi_range(D["stems"].x, D["stems"].y)
	m.stiff = h * 0.85 if r0 >= 0.24 else 0.0   # (a big trunk: still - its crown sways from where the limbs leave it)
	if m.k("stems", 0.0) > 0.0:
		stems = int(m.k("stems", 0.0))
	var tips: Array = []
	var fine := m.lod == 0 and stems < 3   # (rounder up close - a clump of thin stems as it is)
	var sides := 5 if m.far else (9 if fine else 7)
	var t_sides := maxi(sides + (3 if fine else 0) + int(m.k("trunk_sides", 0.0)), 3)
	var b_sides := maxi(sides - 2 + int(m.k("branch_sides", 0.0)), 3)
	var turn := rng.randf() * TAU + deg_to_rad(m.k("trunk_heading", 0.0))
	var flare := 1.45 if m.k("trunk_flare", 1.0) == 1.0 else 1.0 + 0.45 * m.k("trunk_flare", 1.0)
	var t_top := 0.72 if m.k("trunk_taper", 1.0) == 1.0 else 1.0 - 0.28 * m.k("trunk_taper", 1.0)
	var rise := 0.05 * m.k("trunk_rise", 1.0)
	var sinuous := float(D.get("sinuous", 0.12)) * m.k("trunk_sinuous", 1.0)
	for s in stems:
		var lean: float = float(D["lean"]) * m.k("trunk_lean", 1.0) * (1.0 if stems > 1 else rng.randf_range(0.2, 1.0))
		var away := Vector3(cos(turn + s * TAU / stems), 0, sin(turn + s * TAU / stems))
		var dir := (Vector3.UP + away * lean).normalized()
		var rs := r0 / sqrt(float(stems))
		# The trunk: a bending tube, flared at its foot.
		var pts := PackedVector3Array([Vector3.ZERO + away * rs * 0.5 * float(stems > 1)])
		var rad := PackedFloat32Array([rs * flare])
		var cur: Vector3 = pts[0]
		var d := dir
		var n := int(m.k("trunk_bends", 4.0))
		for i in n:
			d = (d + _rdir(rng) * sinuous + Vector3.UP * rise).normalized()
			cur += d * h / n
			pts.append(cur)
			rad.append(rs * lerpf(1.0, t_top, float(i + 1) / n))
		rad[1] = rs * 1.08
		cur -= d * rad[n] * 0.9   # (the limbs from inside its head: no step where they leave it)
		var seed := rng.randi()
		m.entity("trunk", pts[0], dir, -1)   # (each stem its own: Morpheas's parts)
		_tube(m, seed, pts, rad, t_sides, bark, t_lobe, t_twist, t_mottle, t_patch, m.k("trunk_ridges", 3.0), m.k("bark_streaks", 1.0))
		if D.has("roots") and not m.far:
			_roots(m, seed + 1, pts[0], rs, maxi(int(D["roots"]) / stems, 3), bark, t_lobe)
		# The limbs: from the top (and up the trunk), spreading.
		var forks: int = maxi(rng.randi_range(D.get("fork", Vector2i(2, 3)).x, D.get("fork", Vector2i(2, 3)).y) + int(m.k("forks", 0.0)), 1)
		var fa := m.k("fork_angle", 1.0)
		var b_r := m.k("branch_girth", 1.0)
		if dname == "stone_pine":
			for k in forks:
				var side := _perp(d).rotated(d, k * TAU / forks + rng.randf_range(-0.3, 0.3))
				var a: float = float(D["fork_spread"]) * rng.randf_range(0.8, 1.2) * fa
				_limb(m, rng, cur, (d * cos(a) + side * sin(a)).normalized(), float(P["len"]) * rng.randf_range(0.8, 1.2), rad[n] * 0.86 * b_r,
					int(P["depth"]), P, tips, bark, b_sides, d, rad[n])
		else:
			for k in forks:
				var side := _perp(d).rotated(d, k * TAU / forks + rng.randf_range(-0.4, 0.4))
				var a: float = float(P["spread"]) * rng.randf_range(0.4, 0.9) * fa
				_limb(m, rng, cur, (d * cos(a) + side * sin(a)).normalized(), float(P["len"]) * rng.randf_range(0.8, 1.15), rad[n] * 0.9 * b_r,
					int(P["depth"]), P, tips, bark, b_sides, d, rad[n])
			if dname == "aleppo_pine":   # (its limbs up the trunk too)
				for k in rng.randi_range(2, 3):
					var t := rng.randf_range(0.55, 0.85)
					var at := pts[0].lerp(cur, t)
					var side := _perp(d).rotated(d, rng.randf() * TAU)
					_limb(m, rng, at, (side + Vector3.UP * 0.35).normalized(), float(P["len"]) * 0.7, rs * 0.4 * b_r, 1, P, tips, bark, b_sides, Vector3.UP, rs)
		m.cur_ent = -1
	match dname:
		"snag":
			return
		"glowtree":
			m.glow = 0.85
			if tips.size() > MAX_CLUMPS:
				tips.resize(MAX_CLUMPS)
			for i in tips.size():
				var t: Array = tips[i]
				var seed := rng.randi()
				var r := rng.randf_range(D["crown"].x, D["crown"].y) * m.k("crown_size", 1.0)
				if m.track:
					m.entity("foliage", t[0], t[1], int(m.tip_ents[i]) if i < m.tip_ents.size() else -1)
				_clump(m, seed, t[0], Vector3(r, r * 1.3 * m.k("crown_flatness", 1.0), r), leaf.lightened(rng.randf_range(-0.1, 0.15)), t[0], Vector3.ONE * r, 4)
			m.cur_ent = -1
			m.glow = 0.0
		_:
			var fleck_col: Color = D.get("fleck_col", leaf)
			var fc := int(m.k("fleck_colour", 0.0))
			if fc > 0:
				fleck_col = FLECKS[fc - 1]
			if dname in ["olive", "grove_olive"]:   # (its crown above the trunk's head, never hung down its side)
				for t: Array in tips:
					var tp: Vector3 = t[0]
					t[0] = Vector3(tp.x, maxf(tp.y, h * 1.4), tp.z)
			_crown(m, rng, _merge_tips(tips, int(m.k("crown_clumps", float(TIP_BUDGET))), m.tip_ents if m.track else []), D["crown"], float(D["flat"]) * m.k("crown_flatness", 1.0),
				leaf, int(D["fill"]), float(D.get("fleck", 0.0)) * m.k("leaf_fleck", 1.0), fleck_col)
			if m.lod == 0 and (D.has("fruit") or D.has("blossom")):
				_bears(m, rng, D)


## What an orchard's tree bears, about its clumps' skins (up close): fruit hung under its twigs, or blossom - each a part of
## its twig's (it goes with it - FloraLods).
static func _bears(m: M, rng: RandomNumberGenerator, D: Dictionary) -> void:
	var twigs := {}   # (clump -> its twigs)
	for i in m.els.size():
		var e: Dictionary = m.els[i]
		if e["kind"] == "twig":
			twigs.get_or_add(int(e["clump"]), []).append(i)
	var keys: Array = twigs.keys()
	if keys.is_empty():
		return
	var was := m.cur
	for k in (int(D["fruit"][0]) if D.has("fruit") else int(D["blossom"])):
		var ci: int = keys[k % keys.size()]
		var cl: Dictionary = m.els[ci]
		var r: Vector3 = cl["r"]
		var d := _rdir(rng)
		if D.has("fruit"):
			d = (d + Vector3.DOWN * 0.35).normalized()
		var at: Vector3 = (cl["at"] as Vector3) + d * r * rng.randf_range(0.8, 1.02)
		var tw: Array = twigs[ci]
		m.part("card", at, {"twig": tw[rng.randi() % tw.size()], "clump": ci, "area": 0.01})
		if D.has("blossom"):
			_flower5(m, at, (d + Vector3.UP * 0.3).normalized(), rng.randf_range(0.035, 0.05), Color(1.0, 0.86, 0.89), Color(0.8, 0.22, 0.36), rng.randf() * TAU)
			continue
		var fr: Array = D["fruit"]
		var fs := float(fr[1]) * rng.randf_range(0.8, 1.15)
		var c0: Color = (fr[2] as Color).lerp(fr[3], rng.randf() * rng.randf())
		m.leaf = 0.6
		var rings: Array = []
		for j in 5:   # (a round of rings, a little crown at its eye)
			var th: float = PI * [0.06, 0.3, 0.55, 0.8, 0.96][j]
			var ring: Array = []
			for i in 6:
				var a := TAU * i / 6.0
				var n := Vector3(sin(th) * cos(a), cos(th), sin(th) * sin(a))
				var c := c0.lerp(fr[3], 0.35 if j == 0 else 0.0) * (1.0 if j < 4 else 0.7)
				c.a = 1.0
				ring.append(m.add(at + n * fs * (Vector3(1, 1.05, 1)), n, c))
			rings.append(ring)
		for j in 4:
			for i in 6:
				m.quad(rings[j][i], rings[j][(i + 1) % 6], rings[j + 1][(i + 1) % 6], rings[j + 1][i])
		m.leaf = 0.0
	m.cur = was


## A trunk's roots: gnarled ribs out of its foot (`at`, its radius `r`), running down into the ground.
static func _roots(m: M, seed: int, at: Vector3, r: float, n: int, bark: Color, lobe: float) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = seed
	var turn := rr.randf() * TAU
	var was := m.cur
	m.part("branch", at, {"depth": 1, "len": r})   # (gone with the bigger limbs, far off)
	for i in n:
		var a := turn + TAU * i / n + rr.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * r * rr.randf_range(-0.7, 0.7)
		var k := rr.randf_range(0.8, 1.25)
		_tube(m, rr.randi(), PackedVector3Array([at + d * r * 0.3 + Vector3(0, r * 2.4 * k, 0), at + d * r * 0.95 + Vector3(0, r * 0.95, 0), at + d * r * 1.6 * k + side * 0.5 + Vector3(0, r * 0.12, 0), at + d * r * 2.5 * k + side + Vector3(0, -r * 0.45, 0)]),
			PackedFloat32Array([r * 0.26, r * 0.5, r * 0.4, r * 0.2]), 5, bark, lobe * 0.5)
	m.cur = was


## A broadleaf tree's limbs (P) moved by their properties (`m.p`: the branches' - none moved: as they were).
static func _limb_props(P: Dictionary, m: M) -> void:
	for e in [["len", "branch_length"], ["spread", "branch_spread"], ["rise", "branch_rise"], ["wiggle", "branch_wiggle"], ["shrink", "branch_shrink"],
			["taper", "branch_taper"], ["kid_r", "kid_girth"], ["lobe", "branch_lobes"], ["twist", "branch_twist"]]:
		var v := m.k(e[1], 1.0)
		if v != 1.0:
			P[e[0]] = float(P.get(e[0], {"spread": 0.7, "rise": 0.2, "wiggle": 0.3, "shrink": 0.7, "taper": 0.55, "kid_r": 0.75}.get(e[0], 0.0))) * v
	if m.k("branch_from", 0.0) != 0.0:
		P["from"] = clampf(float(P.get("from", 0.45)) + m.k("branch_from", 0.0), 0.0, 0.95)
	if m.k("branch_levels", 0.0) != 0.0:
		P["depth"] = maxi(int(P.get("depth", 2)) + int(m.k("branch_levels", 0.0)), 0)
	if m.k("branch_kids", 0.0) != 0.0:
		P["more_kids"] = int(m.k("branch_kids", 0.0))
	if m.k("branch_segments", 0.0) != 0.0:
		P["segs"] = maxi(int(P.get("segs", 3)) + int(m.k("branch_segments", 0.0)), 1)
	if m.k("branch_turn", 1.0) != 1.0:
		P["turn_step"] = 2.4 * m.k("branch_turn", 1.0)
	if m.k("branch_jitter", 1.0) != 1.0:
		P["turn_jit"] = m.k("branch_jitter", 1.0)


## Mediterranean cypress: a tall dark flame of a column on a short trunk.
static func _cypress(m: M, rng: RandomNumberGenerator, col: Color, bark: Color) -> void:
	m.sway = 0.18
	var h := rng.randf_range(11.0, 16.0)
	var w := rng.randf_range(0.75, 1.15)
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.03
	var seed := rng.randi()
	_tube(m, seed, PackedVector3Array([Vector3.ZERO, Vector3(0, 1.0, 0)]), PackedFloat32Array([0.3, 0.24]), 6, bark)
	var prof := func(t: float) -> float: return w * pow(sin(PI * clampf(pow(t, 0.75), 0.0, 1.0)), 0.55) * (1.0 - 0.15 * t)
	_lathe(m, rng, col, Vector3(0, 0.6, 0), h - 0.6, prof, lean, 0.18, 0.0, 9 if m.far else 18, 8 if m.far else 26, 1.6)


## A Greek fir: a dark cone of drooping tiers.
static func _fir(m: M, rng: RandomNumberGenerator, col: Color, bark: Color, frost: bool) -> void:
	m.sway = 0.3
	var h := rng.randf_range(10.0, 15.0)
	var w := h * rng.randf_range(0.2, 0.26)
	var seed := rng.randi()
	_tube(m, seed, PackedVector3Array([Vector3.ZERO, Vector3(0, h * 0.25, 0)]), PackedFloat32Array([0.32, 0.26]), 6, bark)
	var tiers := rng.randi_range(6, 9)
	var prof := func(t: float) -> float: return w * (1.0 - t) * (0.72 + 0.28 * fmod(t * tiers, 1.0)) + 0.05
	_lathe(m, rng, col, Vector3(0, h * 0.12, 0), h * 0.88, prof, Vector3.ZERO, 0.14, 0.4 if frost else 0.0, 8 if m.far else 14, tiers * (2 if m.far else 4), -0.25)


## A surface of revolution round a rising (leaning) axis, ruffled - with
## leaf sprays; `frost` whitens its tops.
static func _lathe(m: M, rng: RandomNumberGenerator, col: Color, at: Vector3, h: float, prof: Callable, lean: Vector3,
		ruffle: float, frost: float, sides: int, rings: int, upright := 0.0) -> void:
	m.leaf = m.mass
	var base := m.v.size()
	var ph := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	var bend := rng.randf_range(-0.4, 0.4)
	for j in rings + 1:
		var t := float(j) / rings
		var axis := at + Vector3(0, h * t, 0) + lean * h * t + Vector3(sin(t * 3.0 + ph) * 0.12, 0, cos(t * 2.0 + ph) * 0.12) * bend
		var r: float = prof.call(t)
		r = maxf(r, 0.004)   # (a spire's point a tiny ring - no zero-length edges)
		var r2: float = prof.call(minf(t + 0.02, 1.0))
		var slope := (r - r2) / (h * 0.02)
		for i in sides:
			var a := TAU * i / sides + t * 0.7
			var dv := Vector3(cos(a), 0, sin(a))
			var k := 1.0 + ruffle * (sin(a * 5.0 + t * 23.0 + ph) * 0.6 + sin(a * 9.0 - t * 41.0 + ph2) * 0.4) + rng.randf_range(-ruffle, ruffle) * 0.5
			var p := axis + dv * r * k
			var n := (dv + Vector3.UP * clampf(slope, -1.0, 2.0) * 0.6).normalized()
			var shade := (0.55 + 0.55 * pow(t, 0.6)) * (0.8 + 0.3 * clampf(k - 0.9, 0.0, 1.0)) * rng.randf_range(0.9, 1.1)
			var cl := col * shade
			if frost > 0.0 and rng.randf() < frost * (0.4 + 0.6 * clampf(slope, 0.0, 1.0)):
				cl = Color(0.86, 0.9, 0.95)
			cl.a = 1.0
			m.add(p, n, cl)
	m.loft(base, rings + 1, sides)
	if not m.far:   # (sprays off its sides: a ragged outline - up close, many: its scale-leaf sprays)
		for i in rings * (14 if m.lod == 0 else 3):
			var t := rng.randf_range(0.05, 0.95)
			var r: float = prof.call(t)
			var a := rng.randf() * TAU
			var dv := Vector3(cos(a), 0, sin(a))
			var p := at + Vector3(0, h * t, 0) + lean * h * t + dv * r * 0.95
			var out := (dv + Vector3(0, rng.randf_range(-0.3, 0.6) + upright, 0)).normalized()
			var side := dv.cross(Vector3.UP).normalized().rotated(out, rng.randf_range(-0.6, 0.6))
			var len := maxf(r, 0.4) * rng.randf_range(0.5, 0.8) * ((1.1 if upright > 1.0 else 0.7) if m.lod == 0 else 1.0)
			var cl := col * ((0.75 + 0.5 * t) * rng.randf_range(0.85, 1.35))
			cl.a = 1.0
			var n := (dv + Vector3.UP * 0.4).normalized()
			var was := m.cur
			m.part("card", p - out * len * 0.3, {"twig": -1, "clump": -1, "area": len * len * 0.8})
			m.card(p - out * len * 0.3, side, out, len * 0.8, len, n, cl, CARD_FAN if upright > 1.0 else CARD_FIR)
			m.cur = was
	m.leaf = 0.0


## A palm: a curving ringed trunk, a crown of arching fronds.
static func _palm(m: M, rng: RandomNumberGenerator, col: Color, bark: Color) -> void:
	m.sway = 0.4
	var h := rng.randf_range(5.5, 8.0)
	var curve := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.6, 1.6)
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	var n := 6 if m.far else 14
	for i in n + 1:
		var t := float(i) / n
		pts.append(Vector3(0, h * t, 0) + curve * t * t)
		rs.append((0.24 - 0.06 * t) * (1.0 + (0.0 if m.far else 0.1 * float(i % 2))) + (0.12 if i == 0 else 0.0))
	var seed := rng.randi()
	_tube(m, seed, pts, rs, 5 if m.far else 7, bark)
	var top: Vector3 = pts[n]
	var fronds := rng.randi_range(11, 15)
	m.leaf = 0.6
	for f in fronds:
		var a := TAU * f / fronds + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var up := rng.randf_range(0.2, 0.9)
		var length := rng.randf_range(2.6, 3.6)
		var segs := 4 if m.far else 8
		var prev := top
		var dir := (out + Vector3.UP * up).normalized()
		var side := out.cross(Vector3.UP).normalized()
		var tint := col.lightened(rng.randf_range(-0.08, 0.08))
		for s in segs:
			var t := float(s + 1) / segs
			dir = (dir - Vector3.UP * 0.28).normalized()
			var nxt := prev + dir * length / segs
			var w := length * 0.28 * sin(PI * minf(t * 1.1, 1.0)) + 0.05
			var droop := Vector3.DOWN * w * 0.45
			var nn := side.cross(dir).normalized()
			if nn.y < 0.0:
				nn = -nn
			var cl := tint * (0.7 + 0.4 * t)
			cl.a = 1.0
			if not m.far:   # (a strip of the frond's picture, folded down along its rib)
				var sag := Vector3.DOWN * length * 0.09
				var fb := m.v.size()
				for e in 2:
					var c0 := prev if e == 0 else nxt
					for q: float in [0.0, 0.5, 1.0]:
						m.add(c0 + side * (q * 2.0 - 1.0) * length * 0.2 + sag * absf(q * 2.0 - 1.0) * (0.4 + t), nn, cl)
						m.uv2[m.uv2.size() - 1] = Vector2(3.0 + q * 0.999, -(1.0 + 2.0 * CARD_FROND + (float(s + e) / segs) * 0.999))
				m.quad(fb, fb + 1, fb + 4, fb + 3)
				m.quad(fb + 1, fb + 2, fb + 5, fb + 4)
				prev = nxt
				continue
			var i0 := m.add(prev, nn, cl)
			var i1 := m.add(nxt, nn, cl)
			var l := m.add(prev.lerp(nxt, 0.5) + side * w + droop, nn, cl * 0.9)
			var r := m.add(prev.lerp(nxt, 0.5) - side * w + droop, nn, cl * 0.9)
			m.tri(i0, i1, l)
			m.tri(i0, r, i1)
			prev = nxt
	m.leaf = 0.0


## A giant fungus: a pale stalk with stacked, spotted caps.
static func _fungus_tree(m: M, rng: RandomNumberGenerator, cap: Color, stem: Color, glow: float) -> void:
	m.sway = 0.2
	var h := rng.randf_range(5.0, 8.0)
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	var bend := _rdir(rng) * Vector3(1, 0, 1) * 0.8
	for i in 6:
		var t := i / 5.0
		pts.append(Vector3(0, h * t, 0) + bend * sin(t * 2.0))
		rs.append(lerpf(0.55, 0.28, t))
	var seed := rng.randi()
	_tube(m, seed, pts, rs, 6 if m.far else 10, stem, 0.08, 3.0)
	var caps := rng.randi_range(2, 4)
	for k in caps:
		var t := 1.0 - k * rng.randf_range(0.18, 0.26)
		var at := pts[mini(int(t * 5.0), 4)].lerp(pts[mini(int(t * 5.0), 4) + 1], t * 5.0 - mini(int(t * 5.0), 4))   # (on the stem, however it bends)
		var r := rng.randf_range(1.6, 2.6) * (1.0 - 0.2 * k)
		var cs := rng.randi()
		m.glow = glow
		_clump(m, cs, at, Vector3(r, r * 0.28, r), cap.lightened(rng.randf_range(-0.1, 0.1)), at + Vector3(0, r * 0.2, 0), Vector3(r, r * 0.4, r), 0, 0.15, cap.lightened(0.5))
		m.glow = 0.0
		if not m.far:   # (the stem spreading into the cap it carries)
			var sr := lerpf(0.55, 0.28, t)
			_tube(m, cs + 1, PackedVector3Array([at - Vector3(0, r * 0.75, 0) + (pts[0] - pts[5]) * Vector3(1, 0, 1) * 0.06, at - Vector3(0, r * 0.45, 0), at - Vector3(0, r * 0.28, 0), at - Vector3(0, r * 0.14, 0)]),
				PackedFloat32Array([sr * 0.8, sr * 1.04, minf(sr * 1.35, r * 0.4), minf(sr * 2.0, r * 0.55)]), 10, stem, 0.05, 1.0)


## A tree of crystal: branching prisms, shards at the tips (glowing, rigid).
static func _crystal_tree(m: M, rng: RandomNumberGenerator, col: Color) -> void:
	m.sway = 0.0
	m.glow = 1.0
	var tips: Array = []
	var P := {"depth": 2, "kids": Vector2i(2, 3), "spread": 0.5, "rise": 0.25, "wiggle": 0.1, "shrink": 0.66, "from": 0.5, "taper": 0.7, "segs": 1, "hard": true}
	_limb(m, rng, Vector3.ZERO, Vector3.UP, rng.randf_range(2.5, 3.5), 0.3, 2, P, tips, col.darkened(0.2), 5)
	for t in tips:
		var at: Vector3 = t[0]
		var d: Vector3 = t[1]
		var len: float = t[2] * 0.7
		var seed := rng.randi()
		_tube(m, seed, PackedVector3Array([at, at + d * len]), PackedFloat32Array([0.12, 0.0]), 4, col.lightened(0.15))
	m.glow = 0.0


# --- Low plants --------------------------------------------------------------------

## A mound shrub (lentisk and kermes oak, thyme and sage cushions, rockrose):
## lumps of foliage on the ground, flecked with flowers.
static func _mound(m: M, rng: RandomNumberGenerator, col: Color, lo: int, hi: int, size: float, flat: float, fleck: float, fleck_col: Color) -> void:
	m.sway = 0.4
	var n := rng.randi_range(lo, hi)
	var lumps: Array = []
	for i in n:
		var r := rng.randf_range(0.55, 1.0) * size
		var at := Vector3(rng.randf_range(-0.7, 0.7) * size, r * flat * 0.6, rng.randf_range(-0.7, 0.7) * size)
		lumps.append([at, r])
	var cc := Vector3(0, size * flat * 0.6, 0)
	var cr := Vector3(size * 1.5, size * flat, size * 1.5)
	if size > 0.7 and not m.far:   # (a few stems under the bigger ones)
		for i in 3:
			var a := rng.randf() * TAU
			var seed := rng.randi()
			_tube(m, seed, PackedVector3Array([Vector3.ZERO, Vector3(cos(a) * 0.4, size * 0.8, sin(a) * 0.4)]), PackedFloat32Array([0.07, 0.04]), 4, Color(0.3, 0.25, 0.2))
	for l in lumps:
		var seed := rng.randi()
		var r: float = l[1]
		_clump(m, seed, l[0], Vector3(r, r * flat, r), col.lightened(rng.randf_range(-0.07, 0.07)), cc, cr, 8, fleck, fleck_col)


## Broom: a fan of green rods, yellow with flowers along their upper half.
static func _broom(m: M, rng: RandomNumberGenerator, col: Color, flower: Color) -> void:
	m.sway = 1.0
	var rods := rng.randi_range(11, 15)
	for i in rods:
		var a := rng.randf() * TAU
		var tilt := rng.randf_range(0.1, 0.5)
		var len := rng.randf_range(0.9, 1.6)
		var d := (Vector3.UP + Vector3(cos(a), 0, sin(a)) * tilt).normalized()
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.15)
		var tip := base + d * len
		var seed := rng.randi()
		_tube(m, seed, PackedVector3Array([base, base.lerp(tip, 0.5) + Vector3(0, 0, 0), tip]), PackedFloat32Array([0.025, 0.018, 0.008]), 3, col)
		m.leaf = 0.6
		for k in 4:
			var t := rng.randf_range(0.45, 1.0)
			var p := base.lerp(tip, t)
			var s := rng.randi()
			_blossom(m, s, p, 0.09, flower, d)
		m.leaf = 0.0


## Oleander: stems fanned from its foot, sprays of long leaves up them, bunches of five-petalled flowers at their tips.
static func _oleander(m: M, rng: RandomNumberGenerator, col: Color, flower: Color) -> void:
	m.sway = 0.6
	m.leaf_shape = "lance"
	m.leaf_k = 0.85
	m.bark = Color(0.4, 0.33, 0.22)
	var tips: Array = []
	var n := rng.randi_range(6, 8)
	var turn := rng.randf() * TAU
	for i in n:
		var a := turn + i * 2.4
		var d := (Vector3.UP + Vector3(cos(a), 0, sin(a)) * (0.12 if i == 0 else rng.randf_range(0.45, 0.85))).normalized()
		var len := rng.randf_range(1.5, 2.1)
		var mid := d * len * 0.5 + Vector3(0, 0.08, 0)
		_tube(m, rng.randi(), PackedVector3Array([Vector3.ZERO, mid, d * len]), PackedFloat32Array([0.04, 0.03, 0.018]), 4, m.bark)
		tips.append([d * len * 0.9, d, len])
		if i % 2 == 0:
			tips.append([d * len * 0.5, d, len])
	_crown(m, rng, tips, Vector2(0.42, 0.52), 1.15, col if not m.far else col.lerp(flower, 0.18), 1)
	if m.far:
		return
	for i in n:   # (each stem's bunch)
		var t: Array = tips[mini(i + (i + 1) / 2, tips.size() - 1)]
		for k in 5:
			var o := (_rdir(rng) + (t[1] as Vector3) * 0.9).normalized()
			_flower5(m, (t[0] as Vector3) + (t[1] as Vector3) * 0.2 + o * rng.randf_range(0.26, 0.38), (o + Vector3.UP * 0.3).normalized(), rng.randf_range(0.1, 0.14), flower, flower.lerp(Color(1.0, 0.85, 0.55), 0.6), rng.randf() * TAU)


## A shrub: leafy clumps heaped round its stems; five-petalled flowers over its skin ("flowers", each "flower" m) or
## flower spikes standing out of it ("spikes" - lavender, thyme). `S`: its numbers.
static func _shrub(m: M, rng: RandomNumberGenerator, col: Color, flower: Color, S: Dictionary) -> void:
	m.sway = 0.4
	m.leaf_shape = str(S["leaves"])
	m.leaf_k = float(S["leaf"])
	m.bark = Color(0.36, 0.29, 0.21)
	var size: float = S["size"]
	var flat: float = S["flat"]
	var n := rng.randi_range((S["n"] as Vector2i).x, (S["n"] as Vector2i).y)
	var turn := rng.randf() * TAU
	var lumps: Array = []
	for i in n:   # (one in the middle, the tallest; the others round it)
		var r := size * (0.85 if i == 0 else rng.randf_range(0.5, 0.72))
		var a := turn + TAU * i / maxi(n - 1, 1)
		lumps.append([Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else size * rng.randf_range(0.6, 0.85)) + Vector3(0, r * flat * (0.75 if i == 0 else 0.62), 0), r])
	var cc := Vector3(0, size * flat * 0.6, 0)
	var cr := Vector3(size * 1.45, size * flat * 1.05, size * 1.45)
	for l: Array in lumps:
		var r: float = l[1]
		_clump(m, rng.randi(), l[0], Vector3(r, r * flat, r), (col if not m.far else col.lerp(flower, 0.14)).lightened(rng.randf_range(-0.05, 0.08)), cc, cr, 10)
	if m.far:
		return
	for i in int(S.get("flowers", 0)):
		var l: Array = lumps[i % n]
		var o := (_rdir(rng) + Vector3.UP * 0.4).normalized()
		o.y = absf(o.y)
		var at := (l[0] as Vector3) + o * Vector3(0.92, flat * 0.5, 0.92) * float(l[1])
		_flower5(m, at, (o + Vector3.UP * 0.15).normalized(), float(S["flower"]) * rng.randf_range(0.8, 1.2), flower, S["eye"], rng.randf() * TAU)
	for i in int(S.get("spikes", 0)):
		var a := i * 2.4
		var f := sqrt((i + 0.5) / float(S["spikes"]))
		var d := Vector3(cos(a) * f * 0.75, 1.0, sin(a) * f * 0.75).normalized()
		var b := Vector3(cos(a), 0, sin(a)) * f * size * 0.8 + Vector3(0, size * 0.4, 0)
		var h := size * rng.randf_range(1.25, 1.75) * (1.0 - 0.25 * f)
		_tube(m, rng.randi(), PackedVector3Array([b, b + d * h * 0.62]), PackedFloat32Array([0.006, 0.005]), 3, col.darkened(0.1))
		m.leaf = 0.6
		_tube(m, rng.randi(), PackedVector3Array([b + d * h * 0.56, b + d * h * 0.7, b + d * h * 0.86, b + d * h]), PackedFloat32Array([0.007, 0.019, 0.015, 0.004]), 4, flower)
		m.leaf = 0.0


## A five-petalled flower at `at` facing `n`, `r` big, its middle `eye`.
static func _flower5(m: M, at: Vector3, n: Vector3, r: float, col: Color, eye: Color, turn: float) -> void:
	var p := _perp(n).rotated(n, turn)
	var q := n.cross(p)
	m.leaf = 0.6
	for i in 5:
		var a := TAU * i / 5.0
		var o := p * cos(a) + q * sin(a)
		var w := (q * cos(a) - p * sin(a)) * r * 0.42
		var c0 := eye
		var c1 := col * (0.94 + 0.05 * (i % 3))
		var c2 := col.lightened(0.18)
		c1.a = 1.0
		var v0 := m.add(at - n * r * 0.12, n, c0)
		var v1 := m.add(at + o * r * 0.62 + w + n * r * 0.12, n, c1)
		var v2 := m.add(at + o * r + n * r * 0.04, n, c2)
		var v3 := m.add(at + o * r * 0.62 - w + n * r * 0.12, n, c1)
		m.quad(v0, v1, v2, v3)
	m.leaf = 0.0


## A tiny blossom: a little five-pointed star.
static func _blossom(m: M, seed: int, at: Vector3, r: float, col: Color, up: Vector3) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = seed
	var n := (up + _rdir(rr) * 0.6).normalized()
	var p := _perp(n)
	var q := n.cross(p)
	var cl := col * rr.randf_range(0.9, 1.08)
	cl.a = 1.0
	var hx: Array = []   # (a hexagon of 2 quads, its middle a little raised)
	for i in 6:
		var a := TAU * i / 6.0
		hx.append(m.add(at + (p * cos(a) + q * sin(a)) * r + n * (0.0 if i % 3 else r * 0.05), n, cl * 0.95))
	m.quad(hx[0], hx[1], hx[2], hx[3])
	m.quad(hx[3], hx[4], hx[5], hx[0])


## A clump of grass blades (a carpet when many): each blade bent in two,
## darker at its foot; golden grass with seed heads; normals turned up -
## lit like the ground under it.
static func _grass_clump(m: M, rng: RandomNumberGenerator, col: Color, blades: int, spread: float, hh: Vector2, lean: float, heads: bool) -> void:
	m.sway = 3.5
	m.fade = GRASS_FADE
	m.leaf = 0.6
	if m.far:
		blades /= 2
	blades = floori(blades * (0.68 if heads else 0.75))   # (a blade 2 quads: fewer of them)
	for i in blades:
		var a := rng.randf() * TAU
		var rad := spread * sqrt(rng.randf())
		var base := Vector3(cos(a), 0, sin(a)) * rad + Vector3(0, -0.03, 0)
		var out := Vector3(cos(a + rng.randf_range(-0.6, 0.6)), 0, sin(a + rng.randf_range(-0.6, 0.6)))
		var h := rng.randf_range(hh.x, hh.y)
		var l := lean * rng.randf_range(0.4, 1.2) * (0.5 + rad / maxf(spread, 0.01))
		var side := Vector3(-out.z, 0, out.x) * rng.randf_range(0.012, 0.022) * (1.0 + h)
		var mid := base + out * l * h * 0.3 + Vector3(0, h * 0.55, 0)
		var tip := base + out * l * h + Vector3(0, h, 0) - out * 0.0
		var cl := col.lightened(rng.randf_range(-0.1, 0.12))
		if rng.randf() < 0.12:
			cl = cl.lerp(Color(0.72, 0.64, 0.36), 0.5)   # (a dry blade here and there)
		var nb := side.cross(tip - base).normalized()
		var n := Vector3.UP.lerp(nb if nb.y >= 0.0 else -nb, 0.3).normalized()
		var dark := cl * 0.55
		dark.a = 1.0
		cl.a = 1.0
		var b0 := m.add(base - side, n, dark)
		var b1 := m.add(base + side, n, dark)
		var m0 := m.add(mid - side * 0.7, n, cl * 0.85)
		var m1 := m.add(mid + side * 0.7, n, cl * 0.85)
		m.quad(b0, b1, m1, m0)
		var t0 := m.add(tip - side * 0.12, n, cl * 1.1)
		var t1 := m.add(tip + side * 0.12, n, cl * 1.1)
		m.quad(m0, m1, t1, t0)
		if heads and rng.randf() < 0.45:
			var hc := cl.lightened(0.18)
			var hd := (tip - mid).normalized()
			var hs := Vector3(-hd.z, 0, hd.x).normalized() * 0.025
			var h0 := m.add(tip - hs, n, hc)
			var h1 := m.add(tip + hs, n, hc)
			var h2 := m.add(tip + hd * 0.12, n, hc)
			m.quad(m.add(tip - hd * 0.03, n, hc), h1, h2, h0)   # (a seed head a slim diamond)
	m.leaf = 0.0
	m.fade = 0.0


## Reeds by the shore: tall stems with long leaves, a plume on top.
static func _reeds(m: M, rng: RandomNumberGenerator, col: Color) -> void:
	m.sway = 1.6
	for i in rng.randi_range(7, 11):
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.6)
		var h := rng.randf_range(1.6, 2.8)
		var d := (Vector3.UP + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.15)).normalized()
		var seed := rng.randi()
		_tube(m, seed, PackedVector3Array([base, base + d * h]), PackedFloat32Array([0.03, 0.012]), 3, col.darkened(0.1))   # (the straight stem one span)
		m.leaf = 0.6
		for k in (1 if m.far else 4):
			var t := rng.randf_range(0.15, 0.8)
			var at := base + d * h * t
			var b := rng.randf() * TAU
			var out := Vector3(cos(b), 0, sin(b))
			var len := rng.randf_range(0.5, 0.9)
			var tip := at + out * len * 0.7 + Vector3(0, len * 0.25, 0)
			var side := Vector3(-out.z, 0, out.x) * 0.035
			var n := Vector3.UP
			var cl := col.lightened(rng.randf_range(-0.05, 0.1))
			cl.a = 1.0
			var i0 := m.add(at - side, n, cl * 0.8)
			var i1 := m.add(at + side, n, cl * 0.8)
			m.quad(i0, i1, m.add(tip + side * 0.15, n, cl), m.add(tip - side * 0.15, n, cl))   # (a leaf a quad - its tip a little wide)
		var s := rng.randi()
		_tube(m, s, PackedVector3Array([base + d * h, base + d * (h + 0.2) + Vector3(0.05, 0, 0), base + d * (h + 0.45) + Vector3(0.12, -0.05, 0)]),
			PackedFloat32Array([0.04, 0.06, 0.0]), 3, Color(0.7, 0.6, 0.48))
		m.leaf = 0.0


## Poppies and anemones: thin stems, a cup of petals each, leaves at their feet.
static func _cup_flowers(m: M, rng: RandomNumberGenerator, col: Color, stem: Color, petals: int, dark_eye: bool) -> void:
	m.sway = 2.5
	m.fade = FLOWER_FADE
	for i in rng.randi_range(8, 13):
		var at := Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45))
		var h := rng.randf_range(0.22, 0.5)
		var top := at + Vector3(rng.randf_range(-0.06, 0.06), h, rng.randf_range(-0.06, 0.06))
		var seed := rng.randi()
		_tube(m, seed, PackedVector3Array([at, top]), PackedFloat32Array([0.008, 0.006]), 3, stem)
		m.leaf = 0.6
		var r := rng.randf_range(0.06, 0.09)
		var cl := col.lightened(rng.randf_range(-0.08, 0.08))
		cl.a = 1.0
		var eye := m.add(top, Vector3.UP, Color(0.08, 0.06, 0.06) if dark_eye or col.r > 0.7 else Color(0.9, 0.8, 0.2))
		var ring: Array = []
		for k in petals * 2:
			var a := TAU * k / (petals * 2)
			var rr := r * (1.0 if k % 2 == 0 else 0.7)
			ring.append(m.add(top + Vector3(cos(a) * rr, r * 0.55, sin(a) * rr), Vector3(cos(a), 1.5, sin(a)).normalized(), cl))
		for k in ring.size():
			m.tri(eye, ring[k], ring[(k + 1) % ring.size()])
		m.leaf = 0.0
	_leaves_low(m, rng, stem, 5, 0.15)
	m.fade = 0.0


## Daisies (chamomile): white rays round a yellow eye, many to a clump.
static func _daisies(m: M, rng: RandomNumberGenerator, col: Color, stem: Color) -> void:
	m.sway = 2.5
	m.fade = FLOWER_FADE
	for i in rng.randi_range(10, 16):
		var at := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		var top := at + Vector3(0, rng.randf_range(0.1, 0.3), 0)
		var seed := rng.randi()
		_tube(m, seed, PackedVector3Array([at, top]), PackedFloat32Array([0.006, 0.005]), 3, stem)
		m.leaf = 0.6
		_blossom(m, rng.randi(), top, rng.randf_range(0.04, 0.06), col, Vector3.UP * 3.0)
		var ey: Array = []   # (the eye a quad - a domed square)
		for k in 4:
			var a := TAU * k / 4.0 + 0.4
			ey.append(m.add(top + Vector3(cos(a) * 0.011, 0.006, sin(a) * 0.011), Vector3.UP, Color(0.95, 0.78, 0.15)))
		m.quad(ey[0], ey[1], ey[2], ey[3])
		m.leaf = 0.0
	_leaves_low(m, rng, stem, 6, 0.12)
	m.fade = 0.0


## Asphodels: tall stalks of white-pink starry flowers over grassy leaves.
static func _asphodel(m: M, rng: RandomNumberGenerator, col: Color, stem: Color) -> void:
	m.sway = 1.6
	m.fade = FLOWER_FADE
	for i in rng.randi_range(1, 3):
		var at := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
		var h := rng.randf_range(0.7, 1.2)
		var top := at + Vector3(rng.randf_range(-0.1, 0.1), h, rng.randf_range(-0.1, 0.1))
		var seed := rng.randi()
		_tube(m, seed, PackedVector3Array([at, top]), PackedFloat32Array([0.014, 0.008]), 3, stem)
		m.leaf = 0.6
		for k in (3 if m.far else 9):
			var t := rng.randf_range(0.55, 1.0)
			_blossom(m, rng.randi(), at.lerp(top, t) + _rdir(rng) * 0.03, 0.03, col, Vector3.UP)
		m.leaf = 0.0
	_leaves_low(m, rng, stem, 9, 0.4)
	m.fade = 0.0


## Thistles: spiky grey-green leaves, purple globe heads.
static func _thistle(m: M, rng: RandomNumberGenerator, col: Color, stem: Color) -> void:
	m.sway = 1.2
	m.fade = FLOWER_FADE
	_leaves_low(m, rng, stem, 8, 0.3)
	for i in rng.randi_range(1, 3):
		var at := Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))
		var top := at + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.45, 0.8), rng.randf_range(-0.1, 0.1))
		var seed := rng.randi()
		_tube(m, seed, PackedVector3Array([at, top]), PackedFloat32Array([0.015, 0.01]), 3, stem)
		m.leaf = 0.6
		_clump(m, rng.randi(), top, Vector3(0.05, 0.05, 0.05), stem, top, Vector3.ONE * 0.05, 0)
		_clump(m, rng.randi(), top + Vector3(0, 0.05, 0), Vector3(0.045, 0.035, 0.045), col, top, Vector3.ONE * 0.05, 0)
		m.leaf = 0.0
	m.fade = 0.0


## Leaves at a plant's foot: blades splayed low.
static func _leaves_low(m: M, rng: RandomNumberGenerator, col: Color, n: int, len: float) -> void:
	m.leaf = 0.6
	for i in n:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var l := len * rng.randf_range(0.6, 1.1)
		var tip := out * l + Vector3(0, l * 0.35, 0)
		var side := Vector3(-out.z, 0, out.x) * l * 0.15
		var cl := col * rng.randf_range(0.75, 1.0)
		cl.a = 1.0
		var i0 := m.add(-side * 0.3, Vector3.UP, cl * 0.7)
		var i1 := m.add(out * l * 0.4 + side + Vector3(0, l * 0.2, 0), Vector3.UP, cl)
		var i2 := m.add(tip, Vector3.UP, cl)
		var i3 := m.add(out * l * 0.4 - side + Vector3(0, l * 0.2, 0), Vector3.UP, cl)
		m.quad(i0, i1, i2, i3)
	m.leaf = 0.0


## (CosmosWarm) A small mesh of every vertex layout and leaf card the trees use:
## a twig and a card of each shape - drawn once at the title with leaf_flora.gdshader.
static func warm_arrays() -> Array:
	var m := M.new()
	_tube(m, 1, PackedVector3Array([Vector3.ZERO, Vector3(0, 1, 0)]), PackedFloat32Array([0.1, 0.05]), 4, Color(0.4, 0.3, 0.2))
	m.leaf = 0.6
	for t in 5:
		m.silver = t == 0
		m.card(Vector3(t * 0.3 - 0.6, 0.5, 0), Vector3.RIGHT, Vector3.UP, 0.3, 0.3, Vector3.BACK, Color(0.3, 0.45, 0.2), t)
	return m.arrays()


# --- The alien worlds' (older) plants: crystals, fungi, cacti -------------------------

static func _crystal(rng: RandomNumberGenerator, col: Color, sp := {}, lod := 1) -> Array:
	var m: M = _new_m()
	m.glow = 1.0
	m.sway = 0.0
	for i in rng.randi_range(3, 7):
		var dir := Vector3(rng.randf_range(-0.5, 0.5), 1.0, rng.randf_range(-0.5, 0.5)).normalized()
		var h := rng.randf_range(0.5, 1.6)
		var r := rng.randf_range(0.08, 0.22)
		var base := Vector3(rng.randf_range(-0.25, 0.25), -0.1, rng.randf_range(-0.25, 0.25))
		var c := col.lightened(rng.randf_range(-0.15, 0.2))
		_tube(m, rng.randi(), PackedVector3Array([base, base + dir * h]), PackedFloat32Array([r, r]), 6, c)
		_tube(m, rng.randi(), PackedVector3Array([base + dir * h, base + dir * (h + r * 2.2)]), PackedFloat32Array([r, 0.0]), 6, c.lightened(0.2))
	_ec_keep(m, sp, "crystal", lod)
	return m.arrays()


static func _fungus(rng: RandomNumberGenerator, cap: Color, stem: Color, glow := 0.5, sp := {}, lod := 1) -> Array:
	var m: M = _new_m()
	m.sway = 0.3
	for i in rng.randi_range(1, 4):
		var at := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
		var h := rng.randf_range(0.4, 1.6)
		var r := rng.randf_range(0.3, 0.8) * h
		_tube(m, rng.randi(), PackedVector3Array([at, at + Vector3(0, h * 0.12, 0), at + Vector3(0, h * 0.6, 0), at + Vector3(0, h - r * 0.3, 0), at + Vector3(0, h - r * 0.1, 0)]),
			PackedFloat32Array([r * 0.3, r * 0.21, r * 0.155, r * 0.21, r * 0.42]), 8, stem)   # (spreading at its foot, and into its cap)
		m.glow = glow
		var top := at + Vector3(0, h, 0)
		_clump(m, rng.randi(), top, Vector3(r, r * 0.45, r), cap.lightened(rng.randf_range(-0.1, 0.1)), top, Vector3(r, r * 0.45, r), 0)
		m.glow = 0.0
	_ec_keep(m, sp, "fungus", lod)
	return m.arrays()


static func _cactus(rng: RandomNumberGenerator, col: Color, sp := {}, lod := 1) -> Array:
	var m: M = _new_m()
	m.sway = 0.0
	var h := rng.randf_range(1.5, 3.5)
	_tube(m, rng.randi(), PackedVector3Array([Vector3.ZERO, Vector3(0, h * 0.5, 0), Vector3(0, h, 0), Vector3(0, h + 0.2, 0)]),
		PackedFloat32Array([0.3, 0.29, 0.26, 0.05]), 10, col, 0.06)
	for i in rng.randi_range(0, 3):
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var y := h * rng.randf_range(0.3, 0.6)
		var elbow := Vector3(0, y, 0) + d * 0.7
		var up := rng.randf_range(0.5, 1.0)
		_tube(m, rng.randi(), PackedVector3Array([Vector3(0, y, 0) + d * 0.1, Vector3(0, y, 0) + d * 0.3, Vector3(0, y, 0) + d * 0.42, Vector3(0, y, 0) + d * 0.55,
			elbow + Vector3(0, 0.05, 0), elbow + d * 0.04 + Vector3(0, 0.2, 0), elbow + d * 0.03 + Vector3(0, up, 0), elbow + d * 0.03 + Vector3(0, up + 0.12, 0)]),
			PackedFloat32Array([0.17, 0.17, 0.165, 0.16, 0.165, 0.165, 0.14, 0.03]), 8, col, 0.06)   # (its elbow round)
	_ec_keep(m, sp, "cactus", lod)
	var arr: Array = m.arrays()
	preload("res://scripts/world/looks/skin_blend.gd").grown(arr, 0.7, 30, 0.22)   # (its arms grown out of its trunk)
	return arr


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
