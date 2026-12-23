class_name CreatureLook
extends RefCounted
## The animals' kit (CosmosCreature builds a species with it - CosmosFauna's table - and walks it, swings its legs,
## bends their knees, folds and beats its wings): a torso shaped by its body plan (a deep chest and a tucked waist,
## a barrel, a serpent's coils, a jelly's bell), a neck flaring into the shoulders, a skull and a muzzle or a beak,
## eyes (iris, pupil, a wet glint), ears, horns that sweep or spiral, tusks, antlers, legs in two parts with their
## joints and hooves, paws or toes, a tail (a whip, a brush, a fan of feathers), wings, a shell, a mushroom cap,
## quills, a mane, moss and mushrooms, a pack - CreatureMesh's shapes hung on the pivots the gait turns, joined
## into a mesh a pivot (the game: made on a worker once a species, shared by its herd) in the species' coat
## (creature.gdshader: fur, wool, scales, chitin, hide, feathers, jelly, rock - its colours, markings, glow).
## (The fox, the mushroom mammoth, the dragonfly and the aeromanta have models of their own.)
## Edited live in Morpheas (Talos): this file is the "Animals' kit" entry's source.
## Its properties (AssetProps, AssetParts): the kit's skin, eyes and stance (PROPS) and each part's own (PARTS - the
## body, the neck, the head, each horn, each leg, the tail: every entity a part of its own, "legs#FL", "horns#L");
## the defaults are the species as the game makes it (the game passes none). prepared() puts a build's values into
## its species (the proportions CosmosCreature reads too), dress() reads the rest (k["look"]).

const SHADER := preload("res://shaders/world/creature.gdshader")
const EYE_GLOW := 2.5
const SEEN := 220.0             # m: a part drawn within this
const BLENDER := preload("res://scripts/world/looks/skin_blend.gd")
const FLESH := ["torso", "neck", "skull", "muzzle", "limb", "leg", "tail", "ball",
	"form:bird_head", "form:boar_head", "form:bug_head", "form:goat_head", "form:hare_head", "form:owl_body", "form:owl_head", "form:slug_neck",
	"form:wolf_head"]   # (not the hooded snake's: made to meet as they are, their markings drawn by their own normals)   # (the shapes that are its body: grown into each other - _blend)
const BLEND := 0.5             # (how far the blend reaches: a share of the thinner piece's thickness)
const KEPT := 64                # species' meshes kept (the game's)

## What a piece is made of (creature.gdshader - COLOR g).
enum {COAT, HORN, CLAW, SKIN, EYE, MEMBRANE, SHELL, CAP, GLOWCAP, PLUME, FEATHER, PACK, EAR, CRYSTAL, VENT}
const COATS := {"fur": 0, "wool": 1, "scales": 2, "chitin": 3, "hide": 4, "feathers": 5, "jelly": 6, "rock": 7}
## What each body plan (CosmosFauna.PLANS) is made of, stands on, trails and looks out of - a species' own
## ("coat", "foot", "tail_kind", "iris", "pupil") over them.
const PLAN_COAT := {"hoof": "fur", "small": "fur", "canine": "fur", "heavy": "hide", "serpent": "scales", "shell": "scales", "insect": "chitin", "bird": "feathers", "flyer": "chitin", "drift": "jelly", "grub": "jelly"}
const PLAN_FOOT := {"hoof": "hoof", "small": "paw", "canine": "paw", "heavy": "pillar", "shell": "pillar", "bird": "bird", "insect": "insect", "grub": "insect"}
const PLAN_TAIL := {"hoof": "whip", "canine": "brush", "small": "puff", "bird": "fan"}
const PLAN_IRIS := {"hoof": Color(0.55, 0.38, 0.14), "canine": Color(0.85, 0.6, 0.14), "bird": Color(0.95, 0.68, 0.1), "serpent": Color(0.8, 0.7, 0.2), "small": Color(0.28, 0.17, 0.08), "heavy": Color(0.32, 0.2, 0.09), "shell": Color(0.4, 0.3, 0.12)}
const PLAN_PUPIL := {"hoof": 1, "serpent": 2, "insect": 3, "flyer": 3, "grub": 3, "drift": 3}
const DARK_EYE := Color(0.1, 0.08, 0.05)
## A drakaina's motion: its coils at rest (how far its heading swings at the tail - radians; the wave's number along
## it - radians a body length), going (likewise); how high it rears, how far it strikes (x its body's length).
const DRAGON_COIL := Vector2(1.2, 13.0)
const DRAGON_GO := Vector2(1.0, 10.0)
const DRAGON_REAR := 0.26
const DRAGON_LUNGE := 0.14

const PROPS := [
	["Skin", [
		["skin_pattern", 0, ["the species' own", "plain", "stripes", "spots"], "The skin's markings."],
		["skin_hue", 0.0, -0.5, 0.5, "The skin's two colours turned round the colour wheel."],
		["skin_brightness", 1.0, 0.3, 2.0, "How light the skin is (x its own)."],
		["skin_contrast", 1.0, 0.0, 2.0, "How far the markings' colour stands from the coat's (x its own)."],
		["skin_glow", 0.0, 0.0, 3.0, "A glow in the skin, on top of the species' own."],
	]],
	["Eyes", [
		["eye_glow", 1.0, 0.0, 4.0, "How brightly the eyes shine (x their own)."],
		["eye_hue", 0.0, -0.5, 0.5, "The eyes' colour turned round the colour wheel."],
	]],
	["Stance", [
		["kit_scale", 1.0, 0.3, 3.0, "The animal's size (x its species')."],
		["crouch", 0.0, -0.5, 0.5, "The body lowered (over 0) or raised on its legs (body heights)."],
		["lean", 0.0, -30.0, 30.0, "The whole animal pitched forward (over 0) or back (degrees)."],
	]],
]

## The kit's parts - each separate entity its own instance: "body", "neck", "head", "horns#L" / "horns#R" (and the
## antlers, "horns#antlerL"), "legs#FL", "legs#FR", "legs#HL", "legs#HR" (six or eight: "legs#L1"..., wings
## "legs#wingL", tentacles "legs#tentacle1"...), "tail".
const PARTS := [
	["body", "Body", "Animal bodies", [
		["Frame", [
			["body_length", 1.0, 0.5, 2.0, "The body's length (x the species' own)."],
			["body_width", 1.0, 0.5, 2.0, "The body's width (x the species' own)."],
			["body_depth", 1.0, 0.5, 2.0, "The body's depth, back to belly (x the species' own)."],
			["body_lift", 0.0, -0.3, 0.3, "The body raised (over 0) or lowered between its hips (body heights)."],
			["body_tilt", 0.0, -30.0, 30.0, "The body pitched nose down (under 0) or up (degrees)."],
			["body_detail", 16, 6, 32, "Sides round the body's round, a smoother or a cruder shape."],
		]],
		["Build", [
			["hump", 0.0, 0.0, 1.0, "A hump on the back (its size)."],
			["belly", 0.0, 0.0, 1.0, "A full belly hanging under it (its size)."],
			["chest", 0.0, 0.0, 1.0, "A deep chest at the front (its size)."],
			["rump", 0.0, 0.0, 1.0, "Heavy haunches at the back (their size)."],
		]],
		["Covering", [
			["crest_type", 0, ["the species' own", "none", "a crest", "a ridge of spikes"], "What runs along its back."],
			["shell", 0.0, 0.0, 1.5, "A shell over its back, on top of the species' own (its height)."],
			["cap", 0.0, 0.0, 1.5, "A mushroom cap on its back, on top of the species' own (its size)."],
			["back_spines", 0, 0, 12, "Spines along its back."],
			["back_plates", 0, 0, 8, "Armour plates along its back."],
			["mane", 0.0, 0.0, 1.0, "A mane of tufts round its shoulders (their length)."],
		]],
	]],
	["neck", "Neck", "Animal necks", [
		["Neck", [
			["neck_length", 1.0, 0.3, 2.5, "How long the neck is (x the species' own) - the head carried with it."],
			["neck_thickness", 1.0, 0.3, 2.5, "How thick the neck is (x its own)."],
			["neck_flat", 1.0, 0.4, 2.0, "The neck flattened side to side (under 1) or deepened (over 1)."],
			["neck_angle", 0.0, -40.0, 40.0, "The neck leaning forward (over 0) or held upright (degrees)."],
			["neck_roll", 0.0, -30.0, 30.0, "The neck leaning to one side (degrees)."],
			["neck_lift", 0.0, -0.3, 0.3, "The neck's root higher (over 0) or lower on the body (body heights)."],
			["neck_segments", 1, 1, 5, "The neck in this many pieces, like a bird's or a serpent's."],
			["neck_detail", 14, 3, 24, "Sides round the neck."],
			["neck_rings", 5, 1, 8, "Rings along the neck's round."],
		]],
		["Features", [
			["neck_folds", 0, 0, 6, "Folds of skin round the neck."],
			["dewlap", 0.0, 0.0, 1.0, "A dewlap hanging under the neck (its size)."],
			["neck_mane", 0.0, 0.0, 1.0, "A mane along the back of the neck (its length)."],
			["neck_bulge", 0.0, 0.0, 1.0, "A swelling in the neck's middle (its size)."],
			["collar", 0.0, 0.0, 1.0, "A collar of muscle where the neck meets the body (its size)."],
			["neck_spines", 0, 0, 8, "Spines along the back of the neck."],
		]],
	]],
	["head", "Head", "Animal heads", [
		["Skull", [
			["head_size", 1.0, 0.4, 2.5, "The head's size (x the species' own)."],
			["head_width", 1.0, 0.5, 2.0, "The head's width (x its own)."],
			["head_height", 1.0, 0.5, 2.0, "The head's height (x its own)."],
			["head_length", 1.0, 0.5, 2.0, "The head's length (x its own)."],
			["head_detail", 14, 6, 32, "Sides round the head's round."],
		]],
		["Snout", [
			["snout_length", 1.0, 0.3, 3.0, "How far the snout reaches (x the species' own)."],
			["snout_width", 1.0, 0.4, 2.0, "The snout's width (x its own)."],
			["snout_height", 1.0, 0.4, 2.0, "The snout's height (x its own)."],
			["snout_drop", 0.0, -0.4, 0.6, "The snout lower (over 0) or higher on the face (head sizes)."],
			["nose", 0.0, 0.0, 1.0, "A nose at the snout's tip (its size)."],
			["jaw", 0.0, 0.0, 1.0, "A heavy lower jaw (its size)."],
			["beard", 0.0, 0.0, 1.0, "A beard under the chin (its length)."],
		]],
		["Face", [
			["eye_size", 1.0, 0.3, 3.0, "How big the eyes are (x their own)."],
			["eye_spacing", 1.0, 0.4, 2.0, "How far apart the eyes are (x their own)."],
			["eye_height", 0.0, -0.3, 0.3, "The eyes higher (over 0) or lower on the head (head sizes)."],
			["ear_type", 0, ["the species' own", "none", "pointed", "long", "round"], "Its ears."],
			["brow", 0.0, 0.0, 1.0, "A heavy brow over the eyes (its size)."],
			["cheeks", 0.0, 0.0, 1.0, "Full cheeks (their size)."],
		]],
	]],
	["horns", "Horns", "Animal horns", [
		["Horns", [
			["horn_type", 0, ["the species' own", "none", "one", "a pair", "two pairs"], "How many horns it has."],
			["horn_length", 1.0, 0.3, 3.0, "How long the horns are (x their own)."],
			["horn_thickness", 1.0, 0.3, 3.0, "How thick the horns are (x their own)."],
			["horn_flat", 1.0, 0.3, 2.0, "The horns flattened (under 1) or deepened (over 1) front to back."],
			["horn_spread", 1.0, -1.0, 3.0, "How far the horns lean out to the sides (x their own)."],
			["horn_rake", 0.0, -60.0, 60.0, "The horns swept back (under 0) or forward (degrees)."],
			["horn_twist", 0.0, -90.0, 90.0, "The horns turned about their own length (degrees)."],
			["horn_apart", 1.0, 0.3, 2.5, "How far apart the horns' roots are (x their own)."],
			["horn_root", 0.0, -0.3, 0.3, "The horns' roots higher (over 0) or lower on the head (head sizes)."],
		]],
		["Shape", [
			["horn_segments", 1, 1, 6, "The horns in this many pieces, each turned by the curl."],
			["horn_curl", 0.0, -60.0, 60.0, "How much each piece of a horn curls back (degrees)."],
			["horn_detail", 8, 3, 24, "Sides round each horn."],
			["horn_rings", 0, 0, 6, "Ridged rings round each horn."],
			["horn_knob", 0.0, 0.0, 1.0, "A knob at each horn's tip (its size)."],
			["antlers", 0.0, 0.0, 2.0, "Antlers, on top of the species' own (their size)."],
		]],
	]],
	["legs", "Limbs", "Animal limbs", [
		["Legs", [
			["leg_length", 1.0, 0.3, 2.5, "How long the legs are (x the species' own) - the body raised with them."],
			["leg_thickness", 1.0, 0.3, 3.0, "How thick the legs are (x the species' own)."],
			["leg_pairs", 0, -2, 3, "Pairs of legs more (or fewer) than the species' own."],
			["leg_spread", 1.0, 0.3, 2.5, "How far out to the sides the hips are (x their own)."],
			["leg_spacing", 1.0, 0.3, 1.5, "How far apart along the body the pairs of legs are (x their own)."],
			["leg_forward", 0.0, -0.3, 0.3, "All the legs further forward (over 0) or back (body lengths)."],
			["hip_height", 0.0, -0.4, 0.4, "The hips higher (over 0) or lower on the body (body heights)."],
			["leg_stance", 0, ["the species' own", "upright", "splayed"], "The legs straight down, or out to the sides like an insect's."],
			["leg_angle", 0.0, -40.0, 40.0, "The legs leaning out (over 0) or in, on top of their stance (degrees)."],
			["leg_rake", 0.0, -40.0, 40.0, "The legs sloping forward (over 0) or back from the hip (degrees)."],
			["leg_detail", 12, 3, 24, "Sides round each leg."],
		]],
		["Joints and feet", [
			["knees", 0.0, 0.0, 1.0, "Knobbly knees (their size)."],
			["thighs", 0.0, 0.0, 1.0, "Thick thighs at the hips (their size)."],
			["feet", 0, ["the species' own", "hooves", "paws", "claws"], "What the legs end in."],
		]],
		["Wings and tentacles", [
			["wings", 0.0, 0.0, 3.0, "Wings, on top of the species' own (their span)."],
			["tentacles", 0, 0, 8, "Tentacles under it, on top of the species' own."],
		]],
	]],
	["tail", "Tail", "Animal tails", [
		["Tail", [
			["tail_length", 1.0, 0.25, 3.0, "How long the tail is (x the species' own)."],
			["tail_thickness", 1.0, 0.3, 3.0, "How thick the tail is at its root (x its own)."],
			["tail_flat", 1.0, 0.3, 2.0, "The tail flattened (under 1) or deepened (over 1)."],
			["tail_angle", 0.0, -60.0, 60.0, "The tail held up (under 0) or down (degrees)."],
			["tail_bend", 0.0, -45.0, 45.0, "The tail carried to one side (degrees)."],
			["tail_height", 0.0, -0.4, 0.4, "The tail's root higher (over 0) or lower (body heights)."],
			["tail_back", 0.0, -0.2, 0.3, "The tail's root further back (over 0) or forward (body lengths)."],
			["tail_segments", 1, 1, 6, "The tail in this many pieces, each turned by the droop."],
			["tail_droop", 0.0, -40.0, 40.0, "How much each piece of the tail droops (degrees)."],
			["tail_detail", 12, 3, 24, "Sides round the tail."],
		]],
		["Tip and root", [
			["tail_tuft", 0.0, 0.0, 1.0, "A tuft at the tail's tip (its size)."],
			["tail_club", 0.0, 0.0, 1.0, "A club at the tail's tip (its size)."],
			["tail_fin", 0.0, 0.0, 1.0, "A fin along the tail (its size)."],
			["tail_spikes", 0, 0, 8, "Spikes along the tail."],
			["tail_root", 0.0, 0.0, 1.0, "A thick root where the tail leaves the body (its size)."],
		]],
	]],
]

static var _bakes := {}          # (the game's species' meshes: a species' hash -> Baked; the main thread's)
static var _made_frame := -1     # (the frame a species' meshes were last made in: one species a frame)


## A piece of an animal: a shape (CreatureMesh's, by its key) hung on a pivot, placed, turned and sized - the part
## it belongs to, what it's made of (its kind), its mask and tone over the shape's own (under 0: the shape's).
class Piece:
	var g := 0
	var part := ""
	var key := ""
	var position := Vector3.ZERO
	var rotation := Vector3.ZERO
	var scale := Vector3.ONE
	var kind := 0
	var mask := -1.0
	var tone := -1.0


## An animal being dressed: its pieces and the pivots they hang on (in order: a species' the same every time);
## `skip` - its meshes are made already, the pivots alone are wanted.
class Kit:
	var pieces: Array = []
	var groups: Array = []
	var skip := false
	var dummy := Piece.new()


## A species' meshes: joined on a worker (`bins`, when `done`), made on the main thread after (ready()) -
## [[pivot index, part id, mesh, casts a shadow]...].
class Baked:
	var bins: Array = []
	var meshes: Array = []
	var done := false
	var made := false
	var task := -1


## A species `params.kind` (CosmosFauna.species) built standing (a node, off the tree). With properties
## (params.props - Morpheas): the species prepared() with them, crouched and leaning as they say.
static func build(_seed: int, params: Dictionary) -> Node3D:
	var k: Dictionary = params["kind"]
	if params.has("props"):
		k = prepared(k, params["props"])
	var s: float = float(k["size"]) * float(k["scale"])
	var root := Node3D.new()
	root.name = str(k.get("name", "Creature"))
	var holder := Node3D.new()
	holder.scale = Vector3.ONE * s
	if float(_lk(k, "lean", 0.0)) != 0.0:
		holder.rotation.x = -deg_to_rad(float(_lk(k, "lean", 0.0)))
	root.add_child(holder)
	var b: Vector3 = k["body"]
	var body := Node3D.new()
	body.position.y = (float(k["leg_len"]) if int(k["legs"]) > 0 else b.y * 0.45) + b.y * 0.35
	if float(_lk(k, "crouch", 0.0)) != 0.0:
		body.position.y -= b.y * float(_lk(k, "crouch", 0.0))
	holder.add_child(body)
	dress(body, k, material(k))
	return root


## (Morpheas) Species `k` shaped by properties `vals` (AssetProps.values - the kit's parts' own and an asset's): a copy
## with the proportions and features they set (what CosmosCreature reads too: its body, legs, neck, head), its skin
## and eyes, the rest kept as k["look"] for dress(). Each only when moved (the species as it is at their defaults).
static func prepared(k: Dictionary, vals: Dictionary) -> Dictionary:
	var o := k.duplicate()
	o["look"] = vals
	var f := func(key: String, def: float) -> float: return float(vals.get(key, def))
	var b: Vector3 = o["body"]
	if f.call("body_length", 1.0) != 1.0 or f.call("body_width", 1.0) != 1.0 or f.call("body_depth", 1.0) != 1.0:
		o["body"] = Vector3(b.x * f.call("body_width", 1.0), b.y * f.call("body_depth", 1.0), b.z * f.call("body_length", 1.0))
	for e in [["neck", "neck_length"], ["head", "head_size"], ["snout", "snout_length"], ["tail", "tail_length"], ["leg_len", "leg_length"], ["leg_w", "leg_thickness"]]:
		if f.call(e[1], 1.0) != 1.0:
			o[e[0]] = float(o.get(e[0], 0.0)) * f.call(e[1], 1.0)
	if int(vals.get("leg_pairs", 0)) != 0:
		o["legs"] = maxi(0, int(o["legs"]) + 2 * int(vals["leg_pairs"]))
		if int(o["legs"]) > 0 and float(o["leg_len"]) <= 0.0:
			o["leg_len"] = maxf(b.y * 0.6, 0.2)
	match int(vals.get("leg_stance", 0)):
		1: o["splay"] = false
		2: o["splay"] = true
	match int(vals.get("crest_type", 0)):
		1, 3: o["crest"] = false
		2: o["crest"] = true
	for e in [["shell", "shell"], ["cap", "cap"], ["antlers", "antlers"], ["wings", "wings"]]:
		if f.call(e[1], 0.0) != 0.0:
			o[e[0]] = float(o.get(e[0], 0.0)) + f.call(e[1], 0.0)
	if int(vals.get("tentacles", 0)) != 0:
		o["tentacles"] = int(o.get("tentacles", 0)) + int(vals["tentacles"])
	var et := int(vals.get("ear_type", 0))
	if et != 0:
		o["ears"] = [0.0, 0.0, 0.3, 0.6, 0.25][et]
		o["ear_kind"] = ["", "", "leaf", "long", "round"][et]
	var ht := int(vals.get("horn_type", 0))
	if ht != 0:
		o["horns"] = [0, 0, 1, 2, 4][ht]
	# (the kit's own skin and eyes - the Animals' kit entry's PROPS)
	if int(vals.get("skin_pattern", 0)) != 0:
		o["pattern"] = int(vals["skin_pattern"]) - 1
	if f.call("skin_hue", 0.0) != 0.0 or f.call("skin_brightness", 1.0) != 1.0 or f.call("skin_contrast", 1.0) != 1.0:
		var c1: Color = o["c1"]
		var c2: Color = o["c2"]
		c2 = c1.lerp(c2, f.call("skin_contrast", 1.0))
		o["c1"] = Color.from_hsv(fposmod(c1.h + f.call("skin_hue", 0.0), 1.0), c1.s, clampf(c1.v * f.call("skin_brightness", 1.0), 0.0, 1.0))
		o["c2"] = Color.from_hsv(fposmod(c2.h + f.call("skin_hue", 0.0), 1.0), clampf(c2.s, 0.0, 1.0), clampf(c2.v * f.call("skin_brightness", 1.0), 0.0, 1.0))
	if f.call("skin_glow", 0.0) != 0.0:
		o["glow"] = float(o.get("glow", 0.0)) + f.call("skin_glow", 0.0)
	if f.call("eye_hue", 0.0) != 0.0:
		var ec: Color = o["eyes"]
		o["eyes"] = Color.from_hsv(fposmod(ec.h + f.call("eye_hue", 0.0), 1.0), maxf(ec.s, 0.5), maxf(ec.v, 0.1))
	if f.call("kit_scale", 1.0) != 1.0:
		o["scale"] = float(o["scale"]) * f.call("kit_scale", 1.0)
	return o


## A look value of a prepared species (its default: none set - the game's).
## (A species' own - CosmosFauna's extras, "own": any of the kit's part properties, a hump, a brow, spines... -
## under what Morpheas sets.)
static func _lk(k: Dictionary, key: String, def: Variant) -> Variant:
	var l: Variant = k.get("look")
	if l is Dictionary and (l as Dictionary).has(key):
		return (l as Dictionary)[key]
	var o: Variant = k.get("own")
	return (o as Dictionary).get(key, def) if o is Dictionary else def


## The body plan a species is built on (CosmosFauna.PLANS - its "plan"; a made-up species': told by its limbs).
static func plan_of(k: Dictionary) -> String:
	if k.has("plan"):
		return str(k["plan"])
	var legs := int(k.get("legs", 4))
	if legs == 0:
		return "drift" if int(k.get("tentacles", 0)) > 0 else ("flyer" if float(k.get("wings", 0.0)) > 0.0 else "serpent")
	if legs == 2:
		return "bird"
	return "insect" if legs >= 6 else "hoof"


## The species' skin: its colours and markings, its coat, its eyes, its moss and ornaments, its size.
static func material(k: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var plan := plan_of(k)
	var b: Vector3 = k["body"]
	var legged := int(k["legs"]) > 0
	var base := (float(k["leg_len"]) if legged else b.y * 0.45) + b.y * 0.35
	m.set_shader_parameter("c1", k["c1"])
	m.set_shader_parameter("c2", k["c2"])
	m.set_shader_parameter("c3", k.get("c3", k["c2"]))
	m.set_shader_parameter("saddle", float(k.get("saddle", 0.0)))
	m.set_shader_parameter("c4", k.get("c4", k["c1"]))
	m.set_shader_parameter("bare", k.get("bare", Color(0.85, 0.6, 0.2) if plan == "bird" else Color(0.12, 0.1, 0.09)))
	m.set_shader_parameter("pattern", int(k["pattern"]))
	m.set_shader_parameter("coat", int(COATS.get(str(k.get("coat", PLAN_COAT.get(plan, "fur"))), 0)))
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	m.set_shader_parameter("glow", float(k.get("glow", 0.0)))
	# Its eyes: lit ones (a glowing species', a made-up one's) in their colour, else an iris of its kind.
	var ec: Color = k["eyes"]
	var eg := float(_lk(k, "eye_glow", 1.0))
	if ec.v > 0.3:
		m.set_shader_parameter("eye", ec)
		m.set_shader_parameter("eye_glow", EYE_GLOW * 0.6 * eg)
	else:
		var iris: Color = k.get("iris", PLAN_IRIS.get(plan, Color(0.2, 0.1, 0.05)))
		if not ec.is_equal_approx(DARK_EYE):   # (turned in Morpheas: its own colour)
			iris = Color.from_hsv(ec.h, ec.s, maxf(ec.v, 0.5))
		m.set_shader_parameter("eye", iris)
		m.set_shader_parameter("eye_glow", EYE_GLOW * maxf(eg - 1.0, 0.0))
	m.set_shader_parameter("pupil", int(k.get("pupil", PLAN_PUPIL.get(plan, 0))))
	m.set_shader_parameter("moss", float(k.get("moss", 0.0)))
	m.set_shader_parameter("ornament", float(k.get("ornament", 0.0)))
	m.set_shader_parameter("eyespot", float(k.get("eyespots", 0.0)))
	m.set_shader_parameter("orn", Vector4(-b.z * 0.3, b.z * 0.3, base + b.y * 0.05, b.y * 0.42))
	m.set_shader_parameter("unit", float(k["size"]) * float(k["scale"]))
	m.set_shader_parameter("tall", base + b.y * 0.5)
	m.set_shader_parameter("dusty", float(k.get("dusty", 0.0)) if legged and float(k.get("alt", 0.0)) <= 0.0 else 0.0)   # (a clean coat unless a species asks)
	m.set_shader_parameter("wet", float(k.get("wet", 0.0)))
	m.set_shader_parameter("molten", float(k.get("molten", 0.0)))
	m.set_shader_parameter("spot_size", float(k.get("spot_size", 1.0)))
	m.set_shader_parameter("scale_size", float(k.get("scale_size", 1.0)))
	m.set_shader_parameter("horn_c", k.get("horn_c", Color(0.78, 0.68, 0.5)))
	m.set_shader_parameter("slither", b.x * 0.16 if plan == "serpent" and not k.get("dragon", 0) else 0.0)
	if k.get("dragon", 0):
		_dragon_material(m, k, base)
	if str(k.get("form", "")) == "hooded_snake":
		cobra_material(m, k)
	return m


## The skin animals of kind `k` share (Engine meta "creature_mats"): one material a look, so the renderer draws a herd's
## same parts together, as instances. For the kinds whose motion is their pivots' alone; one that needs its own (hit: its
## flash) takes a copy (CosmosCreature._own_skin). null: this kind's each have their own.
static func shared_material(k: Dictionary) -> ShaderMaterial:
	if plan_of(k) == "serpent" or k.get("dragon", 0) or str(k.get("form", "")) == "hooded_snake" or Cosmos.noise_ready() == null:
		return null
	if not Engine.has_meta("creature_mats"):
		Engine.set_meta("creature_mats", {})
	var all: Dictionary = Engine.get_meta("creature_mats")
	var key := hash(k)
	if not all.has(key):
		if all.size() > 200:   # (looks turned in Morpheas, one after another)
			all.clear()
		all[key] = material(k)
	return all[key]


## A hooded snake's strike (creature.gdshader's `cobra`; CosmosCreature drives it): where its neck stands, how far it
## throws itself, its jaw's hinge.
static func cobra_material(m: ShaderMaterial, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs := float(k["head"])
	var base := b.y * 0.45 + b.y * 0.35
	m.set_shader_parameter("cobra", Vector4(0.0, 0.0, 0.25, 0.0))
	m.set_shader_parameter("cobra_c", Vector4(base - 0.22, 0.62, 0.17, 0.0))
	m.set_shader_parameter("cobra_jaw", Vector4(0.0, base + b.y * (0.25 + float(k.get("head_y", 0.0))) - hs * 0.09, -b.z * 0.5 + hs * 0.12, hs))


## A drakaina's skin and motion (creature.gdshader's `dragon`): its scales laid round its body (bigger on its back,
## smaller down its flanks, plates under its belly), where its neck is - the head before it rigid, the body behind
## winding (`snake`: the wave's phase, its heading's swing at the tail, how tight, its lean; CosmosCreature drives it -
## here its coils at rest), how high it rears, how far it strikes, where its jaw's hinge is.
static func _dragon_material(m: ShaderMaterial, k: Dictionary, base: float) -> void:
	var b: Vector3 = k["body"]
	var hs := float(k["head"])
	var span := dragon_span(k)
	var z0 := span.x
	var t0 := hs * 0.7 / b.z
	m.set_shader_parameter("dragon", 1.0)
	m.set_shader_parameter("snake", Vector4(0.0, DRAGON_COIL.x, DRAGON_COIL.y / b.z, dragon_lean(DRAGON_COIL.x, DRAGON_COIL.y / b.z, 0.0, span.y)))
	m.set_shader_parameter("snake_body", Vector4(z0, span.y, b.z * DRAGON_REAR, b.z * DRAGON_LUNGE))
	m.set_shader_parameter("snake_c", Vector4(base + CreatureMesh.serpent_at(t0, b.x, b.y).y, base + CreatureMesh.serpent_at(0.3, b.x, b.y).y, maxf((0.14 - t0) * b.z, 0.05), -b.z * 0.5 + hs * 0.62))
	var circ := TAU * sqrt((pow(0.42 * b.x, 2.0) + pow(0.42 * b.y, 2.0)) * 0.5)
	m.set_shader_parameter("snake_scale", Vector4(circ * float(k.get("scale_size", 1.0)), TAU * hs * 0.24 * float(k.get("scale_size", 1.0)), 0.0, 0.0))
	m.set_shader_parameter("jaw_hinge", Vector3(0.0, base + b.y * 0.25 - hs * 0.08, -b.z * 0.5 + hs * 0.36))


## A species' parts into its `body` (a node at its hips' height): {legs [[pivot, gait phase, knee pivot or null,
## its side when splayed (else 0)]], head, tail (or null), wings [[pivot, side]], tentacles [[pivot, angle]]}.
## Its pieces are joined into meshes hung on its pivots, each tagged with its part (meta "asset_part"): a mesh a
## part, made here and now - or, the `game`'s, a mesh a pivot, made once a species on a worker ("kit": the Baked
## being made, "groups": its pivots - attach() them when it's done; neither when they're made already and hung).
## A prepared species' (Morpheas) also its joints (the body's meta "asset_joints", in the space of the node it's
## built under).
static func dress(body: Node3D, k: Dictionary, mat: Material, game := false) -> Dictionary:
	var kit := Kit.new()
	var baked: Baked = null
	var sig := 0
	if game:
		sig = k.hash()
		_sweep()
		baked = _bakes.get(sig)
		kit.skip = baked != null
	var lk := func(key: String, def: Variant) -> Variant: return _lk(k, key, def)
	var plan := plan_of(k)
	var b: Vector3 = k["body"]
	var legs: Array = []
	var wings: Array = []
	var tentacles: Array = []
	var joints: Array = []
	var head: Node3D
	var tail: Node3D = null
	var ll: float = k["leg_len"]
	var grounded := int(k["legs"]) == 0 and float(k.get("alt", 0.0)) <= 0.0 and plan in ["serpent", "grub"]
	var bm := _part(kit, "torso:%s:%d" % [str(k.get("torso", plan)), int(lk.call("body_detail", 16))], body, Vector3.ZERO, b, "body")
	if plan == "serpent":   # (its coils made at their true size)
		bm.key += ":%.3f:%.3f:%.3f" % [b.x, b.y, b.z] + (":d" if k.get("dragon", 0) else "")   # (a drakaina's straight: its shader winds it)
		bm.scale = Vector3.ONE
	if float(lk.call("body_lift", 0.0)) != 0.0:
		bm.position.y += b.y * float(lk.call("body_lift", 0.0))
	if float(lk.call("body_tilt", 0.0)) != 0.0:
		bm.rotation.x = deg_to_rad(float(lk.call("body_tilt", 0.0)))
	var dragon := bool(k.get("dragon", 0)) and plan == "serpent"
	if dragon and k["crest"]:   # (a drakaina's: a ridge of spines down its back)
		_dragon_ridge(body, k, kit, b)
	elif k["crest"]:
		if grounded:   # (a frill behind its head)
			_part(kit, "crest:6", body, Vector3(0, b.y * 0.2, -b.z * 0.45), Vector3(0.1, b.y * 0.8, b.z * 0.1), "body#crest", PLUME)
		else:
			_part(kit, "crest:6", body, Vector3(0, b.y * 0.5, 0), Vector3(0.12, b.y * 0.6, b.z * 0.6), "body#crest", PLUME)
	_body_extras(body, k, kit, b)
	# Legs: pairs along the body (each its own part) - a thigh on its hip pivot, a shin on its knee's.
	var pairs: int = int(k["legs"]) / 2
	var sides := int(lk.call("leg_detail", 12))
	var foot := str(k.get("foot", PLAN_FOOT.get(plan, "paw")))
	var lw: float = k["leg_w"]
	var sp := float(lk.call("leg_spacing", 1.0))
	var rake := deg_to_rad(float(lk.call("leg_rake", 0.0)))
	var tilt := deg_to_rad(float(lk.call("leg_angle", 0.0)))
	var rb := Basis.from_euler(Vector3(rake, 0, 0))
	var drop := ll + b.y * 0.35 + b.y * float(lk.call("hip_height", 0.0))   # (a hip above the ground)
	var lspan: Vector2 = k.get("leg_span", Vector2(-0.32, 0.32))   # (where along the body its legs are: a spider's all at its front)
	var fan := float(k.get("leg_fan", 0.0))                        # (its legs fanned out: the front ones forward, the hind ones back)
	for i in pairs:
		var z := 0.0 if pairs == 1 else lerpf(b.z * lspan.x * sp, b.z * lspan.y * sp, float(i) / (pairs - 1))
		if float(lk.call("leg_forward", 0.0)) != 0.0:
			z -= b.z * float(lk.call("leg_forward", 0.0))
		var which := "hind" if pairs < 2 or i >= pairs / 2 else "fore"
		for side in [-1.0, 1.0]:
			var id := "legs#" + _leg_name(pairs, i, side)
			var piv := Node3D.new()
			piv.position = Vector3(side * b.x * (0.38 if k.get("splay", false) else 0.32) * float(lk.call("leg_spread", 1.0)), 0.0, z)
			if float(lk.call("hip_height", 0.0)) != 0.0:
				piv.position.y += b.y * float(lk.call("hip_height", 0.0))
			if fan != 0.0 and pairs > 1:   # (turned about its hip, under the pivot the gait swings)
				var hold := Node3D.new()
				hold.position = piv.position
				hold.rotation.y = side * fan * (1.0 - 2.0 * float(i) / (pairs - 1))
				piv.position = Vector3.ZERO
				body.add_child(hold)
				hold.add_child(piv)
			else:
				body.add_child(piv)
			if k.get("splay", false):   # (an insect's: out to the side, then down - one piece on its hip, its knee stiff)
				var lean := 1.15
				var thigh := drop * 0.55
				piv.rotation.z = side * lean
				_part(kit, "leg:insect:mid:up:%d:%.4f:%.4f" % [sides, lw, thigh], piv, Vector3.ZERO, Vector3.ONE, id)
				var shin := _part(kit, "leg:insect:mid:lo:%d:%.4f:%.4f" % [sides, lw, (drop - thigh * cos(lean)) / cos(0.15)], piv, Vector3(0, -thigh, 0), Vector3.ONE, id)
				shin.rotation.z = -side * (lean - 0.15)
				legs.append([piv, PI * ((i + (1 if side > 0.0 else 0)) % 2), null, side])
			else:
				var knee := Node3D.new()
				piv.add_child(knee)
				var kf := Vector2(0.5, 0.0) if foot == "insect" else CreatureMesh.knee(foot, which)
				var len_key := "%.4f:%.4f" % [lw, drop * 0.5 if foot == "insect" else drop]
				knee.position = rb * Vector3(0, -kf.x * drop, kf.y * drop)
				var up := _part(kit, "leg:%s:%s:up:%d:%s" % [foot, which, sides, len_key], piv, Vector3.ZERO, Vector3.ONE, id)
				var lo := _part(kit, "leg:%s:%s:lo:%d:%s" % [foot, which, sides, len_key], knee, Vector3.ZERO, Vector3.ONE, id)
				if rake != 0.0:   # (sloping from the hip)
					up.rotation.x = rake
					lo.rotation.x = rake
				legs.append([piv, (0.0 if side < 0 else PI) + i * PI * 0.5, knee, 0.0])
			if tilt != 0.0:
				piv.rotation.z += side * tilt
			_leg_extras(piv, k, kit, ll, b, id, rb)
			joints.append(["body", id, (piv.get_parent() as Node3D).position if piv.get_parent() != body else piv.position, piv.basis * Vector3.DOWN, Vector3.FORWARD])
	# Neck and head (forward is -z).
	var neck: float = k["neck"]
	var hs: float = k["head"]
	head = Node3D.new()
	head.position = Vector3(0, b.y * 0.25 + neck * 0.7, -b.z * 0.5 - neck * 0.3)
	if grounded and plan == "grub":
		head.position.y = -b.y * 0.42 + hs * 0.2
	head.position += Vector3(0, b.y * float(k.get("head_y", 0.0)), b.z * float(k.get("head_z", 0.0)))   # (a species' own: tucked low, pushed out)
	body.add_child(head)
	var has_neck := neck > 0.15
	if has_neck:
		_neck(body, k, kit, head.position, b, hs, joints)
	var hp := "neck" if has_neck else "body"
	var hdir := (head.position - Vector3(0, b.y * 0.25, -b.z * 0.4)).normalized() if has_neck else Vector3.FORWARD
	joints.append([hp, "head", head.position - hdir * hs * 0.5, hdir, Vector3.UP])
	var round_head := plan in ["bird", "insect", "flyer"]
	var hsh: Vector3 = k.get("head_shape", Vector3.ONE)   # (a species' own skull: a mantis's wide and flat, a toad's broad)
	if dragon:   # (a drakaina's head: a dragon's - its own skull, jaw, brows, horns, frills; no other muzzle, eyes or horns)
		_dragon_head(head, k, kit, hs)
	else:
		_part(kit, "skull:%s:%d" % ["round" if round_head else "beast", int(lk.call("head_detail", 14))], head, Vector3.ZERO,
			Vector3(hs * hsh.x * float(lk.call("head_width", 1.0)), hs * 0.85 * hsh.y * float(lk.call("head_height", 1.0)), hs * 1.1 * hsh.z * float(lk.call("head_length", 1.0))), "head")
	if float(k["snout"]) > 0.1 and not dragon:
		var mz := str(k.get("muzzle", {"hoof": "hoof", "heavy": "heavy", "bird": "bird", "serpent": "serpent", "shell": "serpent", "grub": "serpent"}.get(plan, "canine")))
		var beak := mz == "bird"
		var ms := Vector3(hs * (0.36 if beak else 0.7) * (1.0 if beak else hsh.x) * float(lk.call("snout_width", 1.0)), hs * (0.42 if beak else 0.66) * (1.0 if beak else hsh.y) * float(lk.call("snout_height", 1.0)), float(k["snout"]) * (1.0 if beak else 0.85) + hs * (0.08 if beak else 0.32))
		var sn := _part(kit, "muzzle:%s:10" % mz, head, Vector3(0, -hs * (0.1 + float(lk.call("snout_drop", 0.0))), -hs * 0.38 - ms.z * 0.3 if beak else -hs * 0.55), ms, "head")
		if beak:
			sn.kind = CLAW
			sn.mask = 1.0
		elif mz in ["hoof", "canine"]:   # (its nose: bare, wet)
			_part(kit, "ball:8", head, sn.position + Vector3(0, sn.scale.y * (0.06 if mz == "canine" else -0.06), -sn.scale.z * 0.475), Vector3(sn.scale.x * (0.3 if mz == "canine" else 0.4), sn.scale.y * 0.26, sn.scale.z * 0.07), "head", SKIN)
	# Its eyes: out to the sides (what's hunted) or to the front (what hunts), each turned to look out.
	var front := plan in ["canine", "bird", "insect", "flyer"] or bool(k.get("eyes_front", false))
	var es := hs * 0.24 * float(lk.call("eye_size", 1.0)) * float(k.get("eye_size", 1.0)) * (1.45 if plan in ["insect", "flyer"] else 1.0)
	var stalk := float(k.get("eye_stalks", 0.0)) * hs   # (eyes on stalks: a slug's, a crab's)
	for side in ([] if dragon else [-1.0, 1.0]):
		var at := Vector3(side * hs * 0.3, hs * 0.18, -hs * 0.42) if front else Vector3(side * hs * 0.4, hs * 0.14, -hs * 0.2)
		at = Vector3(at.x * hsh.x * float(lk.call("eye_spacing", 1.0)), at.y * hsh.y + hs * (float(lk.call("eye_height", 0.0)) + float(k.get("eye_up", 0.0))), at.z * hsh.z)
		var dir := (Vector3(side * 0.5, 0.15, -0.85) if front else Vector3(side * 0.88, 0.15, -0.45)).normalized()
		if stalk > 0.0:
			var sfoot := Vector3(side * hs * 0.2, hs * 0.25, -hs * 0.2)
			var tip := sfoot + Vector3(side * 0.22, 1.0, -0.12).normalized() * stalk
			var st := _part(kit, "limb:6:1", head, (sfoot + tip) * 0.5, Vector3(es * 0.42, (stalk + es) * 0.5, es * 0.42), "head")
			st.rotation = _aim((tip - sfoot).normalized(), Vector3.BACK)
			at = tip + dir * es * 0.2
		var e := _part(kit, "eye:8", head, at - dir * es * (0.18 if front else 0.32), Vector3.ONE * es, "head#eye" + ("L" if side < 0 else "R") if hs > 0.0 else "", EYE)
		e.rotation = _aim(dir, Vector3.UP)
		# (a spider's: more of them, smaller, in rows above and beside)
		for j in (int(k.get("eyes_n", 2)) - 2) / 2:
			var d2 := (Vector3(side * (0.25 + 0.35 * j), 0.5 + 0.15 * j, -0.8 + 0.25 * j)).normalized()
			var e2 := _part(kit, "eye:6", head, d2 * Vector3(hs * 0.47 * hsh.x, hs * 0.4 * hsh.y, hs * 0.52 * hsh.z), Vector3.ONE * es * (0.62 - 0.1 * j), "head#eye%s%d" % ["L" if side < 0 else "R", j + 2], EYE)
			e2.rotation = _aim(d2, Vector3.UP)
	if float(k.get("ears", 0.0)) > 0.0:
		var el: float = k["ears"]
		var ek := str(k.get("ear_kind", "long" if el > hs * 1.2 else "leaf"))
		for side in [-1.0, 1.0]:
			var rot := Vector3(0.3, -side * 0.6, -side * (0.22 if ek == "long" else 0.5))
			var root := Vector3(side * hs * 0.3, hs * 0.26, hs * 0.18)
			var ear := _part(kit, "ear:%s:6" % ek, head, root + Basis.from_euler(rot) * Vector3(0, el * 0.5, 0),
				Vector3(el * 0.24 if ek == "long" else maxf(hs * 0.26, el * 0.4), el, hs * 0.16), "head#ear" + ("L" if side < 0 else "R"), EAR)
			ear.rotation = rot
	if float(k.get("tufts", 0.0)) > 0.0:   # (an owl's ear tufts, an eagle's crest feathers)
		var tl: float = k["tufts"]
		for side in [-1.0, 1.0]:
			var rot := Vector3(0.5, 0, -side * 0.45)
			var tf := _part(kit, "blade:4", head, Vector3(side * hs * 0.26, hs * 0.3, hs * 0.1) + Basis.from_euler(rot) * Vector3(0, tl * 0.5, 0), Vector3(tl * 0.34, tl, tl * 0.1), "head#tuft" + ("L" if side < 0 else "R"), PLUME)
			tf.rotation = rot
	var feel := float(k.get("antenna", 1.0 if plan in ["insect", "flyer"] else 0.0))   # (feelers: a species' own length, none - a spider's)
	if (plan in ["insect", "flyer"] or feel > 0.0) and hs > 0.0:   # (feelers, jaws)
		for side in [-1.0, 1.0]:
			var s := "L" if side < 0 else "R"
			var rot := Vector3(-0.9, 0, -side * 0.5)
			if feel > 0.0:
				var an := _part(kit, "cone:5", head, Vector3(side * hs * 0.14 * hsh.x, hs * 0.3 * hsh.y, -hs * 0.3 * hsh.z) + Basis.from_euler(rot) * Vector3(0, hs * 0.6 * feel, 0), Vector3(hs * 0.07, hs * 1.2 * feel, hs * 0.07), "head#antenna" + s)
				an.rotation = rot
			if plan == "insect":
				var rj := Vector3(-1.45, 0, side * 0.45)
				var jw := _part(kit, "cone:5", head, Vector3(side * hs * 0.2, -hs * 0.2, -hs * 0.45) + Basis.from_euler(rj) * Vector3(0, hs * 0.2, 0), Vector3(hs * 0.14, hs * 0.45, hs * 0.1), "head#jaw" + s, CLAW)
				jw.rotation = rj
				jw.mask = 0.0
	if float(k.get("antlers", 0.0)) > 0.0:
		var a: float = k["antlers"]
		for side in [-1.0, 1.0]:
			var aid := "horns#antler" + ("L" if side < 0 else "R")
			_part(kit, "antler:5:%.4f" % a, head, Vector3(side * hs * 0.22, hs * 0.34, hs * 0.2), Vector3(side, 1, 1), aid, CRYSTAL if str(k.get("antler_kind", "")) == "crystal" else HORN)
			joints.append(["head", aid, head.position + Vector3(side * hs * 0.3, hs * 0.45, hs * 0.2), Vector3(side * 0.5, 1, 0.3).normalized(), Vector3.FORWARD])
	if float(k.get("shell", 0.0)) > 0.0:
		var sh: float = k["shell"]
		var shp := _part(kit, "shell:14", body, Vector3(0, b.y * (-0.3 if grounded else 0.2), 0), Vector3(b.x * 1.18, b.y * (0.6 + 0.5 * sh), b.z * 1.08), "body#shell", SHELL)
		shp.mask = {"bands": 1.0, "leaf": 0.5}.get(str(k.get("shell_kind", "")), -1.0)
		if float(k.get("pronotum", 0.0)) > 0.0:   # (a beetle's: a shield over its shoulders, ahead of its wing cases)
			_part(kit, "shell:12", body, Vector3(0, b.y * 0.16, -b.z * 0.42), Vector3(b.x * 0.98, b.y * (0.5 + 0.4 * sh), b.z * 0.4) * float(k["pronotum"]), "body#pronotum", SHELL)
	if float(k.get("cap", 0.0)) > 0.0:
		if grounded:   # (a slug's: a mushroom grown from the middle of its back - a stalk, a dome)
			_part(kit, "cap:14", body, Vector3(0, b.y * 0.42, b.z * 0.04), Vector3(b.x * 1.5, b.y * 1.5, b.x * 1.5) * float(k["cap"]), "body#cap", CAP)
		else:
			_part(kit, "cap:14", body, Vector3(0, b.y * 0.55, b.z * float(k.get("cap_z", 0.0))), Vector3(b.x * 1.8, 0.35 + b.y * 0.3, b.z * 1.15) * float(k["cap"]), "body#cap", CAP)
	if float(k.get("wings", 0.0)) > 0.0:
		var span: float = k["wings"]
		var wk := str(k.get("wing_kind", "feather" if plan == "bird" else "moth"))
		for side in [-1.0, 1.0]:
			var wid := "legs#wing" + ("L" if side < 0 else "R")
			var piv := Node3D.new()
			piv.position = Vector3(side * b.x * 0.35, b.y * 0.2, -b.z * 0.05)
			body.add_child(piv)
			var wl := span * (0.62 if wk == "feather" else 1.0)   # (a feathered wing: broad, set back from its leading edge)
			var chord := b.z * (1.5 if wk == "moth" else (0.95 if wk == "feather" else 1.7)) * float(k.get("wing_chord", 1.0))
			_part(kit, "wing:%s:8" % wk, piv, Vector3(side * wl * 0.5, 0, chord * 0.36 if wk == "feather" else 0.0), Vector3(side * wl, 0.5 if wk != "moth" else 0.35, chord), wid,
				FEATHER if wk == "feather" else (MEMBRANE if wk == "moth" else COAT))
			wings.append([piv, side])
			joints.append(["body", wid, piv.position, Vector3(side, 0, 0), Vector3.UP])
	for i in int(k.get("tentacles", 0)):
		var a := TAU * i / float(k["tentacles"])
		var tid := "legs#tentacle%d" % (i + 1)
		var piv := Node3D.new()
		piv.position = Vector3(cos(a) * b.x * 0.3, -b.y * 0.2, sin(a) * b.z * 0.3)
		body.add_child(piv)
		var tlen := float(k.get("tentacle_len", 0.6)) * (0.85 + 0.3 * fposmod(i * 0.618, 1.0))
		if str(k.get("tentacle_kind", "")) == "ribbon":   # (a ribbon: flat, waving, turned to face out)
			_part(kit, "ribbon:5", piv, Vector3(0, -tlen, 0), Vector3(0.11, tlen, 0.1), tid).rotation.y = PI * 0.5 - a
		else:
			_part(kit, "tentacle:6", piv, Vector3(0, -tlen, 0), Vector3(0.09, tlen, 0.09), tid)
		tentacles.append([piv, a])
		joints.append(["body", tid, piv.position, Vector3.DOWN, Vector3.FORWARD])
	for i in int(k.get("frill", 0)):   # (a jelly's mouth arms: short ruffled ribbons under the middle of its bell)
		var a := TAU * (i + 0.5) / float(k["frill"])
		var fl := float(k.get("tentacle_len", 0.6)) * 0.55
		var fr := _part(kit, "ribbon:5", body, Vector3(cos(a) * b.x * 0.1, -b.y * 0.2 - fl, sin(a) * b.z * 0.1), Vector3(0.2, fl, 0.16), "body#frill%d" % (i + 1))
		fr.rotation.y = PI * 0.5 - a
		fr.tone = 0.8
	if not dragon:
		_horns(head, k, kit, hs, joints)
	_head_extras(head, k, kit, hs)
	if float(k["tail"]) > 0.15:
		tail = Node3D.new()
		tail.position = Vector3(0, -b.y * 0.68 if grounded else b.y * 0.1, b.z * 0.5)
		if float(lk.call("tail_height", 0.0)) != 0.0 or float(lk.call("tail_back", 0.0)) != 0.0:
			tail.position += Vector3(0, b.y * float(lk.call("tail_height", 0.0)), b.z * float(lk.call("tail_back", 0.0)))
		body.add_child(tail)
		var dirn := _tail(tail, k, kit, b, grounded)
		if dragon and k["crest"]:
			_dragon_ridge(tail, k, kit, b, true)
		joints.append(["body", "tail", tail.position, dirn, Vector3.UP])
		if float(k.get("stinger", 0.0)) > 0.0:   # (at its tail's end: a sting)
			var stl := b.z * 0.22 * float(k["stinger"])
			var stg := _part(kit, "cone:6", tail, dirn * (float(k["tail"]) * 0.92 + stl * 0.5), Vector3(b.x * 0.16, stl, b.x * 0.16), "tail#sting", CLAW)
			stg.rotation = _aim(dirn, Vector3.UP)
			stg.mask = 0.0
	_species_extras(body, head, k, kit, b, hs, grounded)
	if k.has("form"):   # (sculpted after its reference: creature_forms.gd)
		(load("res://scripts/world/looks/creature_forms.gd") as GDScript).call("rework", kit, body, {"legs": legs, "head": head, "tail": tail, "wings": wings}, k)
	if k.has("look"):   # (Morpheas: where its parts meet, in the space it's built in)
		_piece_joints(body, joints, kit)
		var xf := Transform3D.IDENTITY
		var n: Node = body
		while n != null and n.get_parent() != null:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for j: Array in joints:
			j[2] = xf * (j[2] as Vector3)
			j[3] = (xf.basis * (j[3] as Vector3)).normalized()
			j[4] = (xf.basis * (j[4] as Vector3)).normalized()
		body.set_meta("asset_joints", joints)
	var out := {"legs": legs, "head": head, "tail": tail, "wings": wings, "tentacles": tentacles}
	if not game:
		var rests := _rests(kit.groups, body)
		var bins := _join(kit.pieces, rests, true)
		body.set_meta("ec_model", ec_model(bins, rests, str(k.get("name", "creature"))))   # (its ECurve cages: a layer a part - Morpheas, the tests)
		attach(kit.groups, _meshes(bins), mat)
		return out
	if baked == null:   # (the first of its species: its meshes made on a worker, kept for the rest)
		baked = Baked.new()
		var pieces := kit.pieces
		var rests := _rests(kit.groups, body)
		var bk := baked
		_bakes[sig] = baked
		baked.task = WorkerThreadPool.add_task(_bake_task.bind(bk, pieces, rests), false, "creature kit")
	if ready(baked):
		attach(kit.groups, baked.meshes, mat)
	else:
		out["kit"] = baked
		out["groups"] = kit.groups
	return out


## The meshes `made` (_bake's: [[pivot index, part id, mesh, casts a shadow]...]) hung on their pivots `groups`.
static func attach(groups: Array, made: Array, mat: Material) -> void:
	var dv: Variant = (mat as ShaderMaterial).get_shader_parameter("dragon") if mat is ShaderMaterial else null
	var wound := dv != null and float(dv) > 0.5   # (a drakaina: its shader winds it out past its straight mesh's bounds)
	for m: Array in made:
		var g: Variant = groups[int(m[0])] if int(m[0]) < groups.size() else null
		if not is_instance_valid(g):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m[2]
		mi.material_override = mat
		mi.visibility_range_end = SEEN
		if wound:
			mi.extra_cull_margin = 2.0
		if not bool(m[3]):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if str(m[1]) != "":
			mi.set_meta("asset_part", str(m[1]))
		(g as Node3D).add_child(mi)


## `pieces` joined into meshes, here and now: _join(), then _meshes().
static func _bake(pieces: Array, rests: Array, by_part: bool) -> Array:
	return _meshes(_join(pieces, rests, by_part))


## The ECurve model of joined pieces `bins` (_join's, by part; their shapes' cages placed - `rests` each pivot's
## place): a layer a part (the body's "body"), every object neutral, in the space the body hangs in.
static func ec_model(bins: Array, rests: Array, name: String) -> Dictionary:
	var objs: Array = []
	for e: Array in bins:
		var bin: CreatureMesh.Bin = e[2]
		var part := str(e[1])
		for c: Array in bin.get_meta("ec_cages", []):
			var o: Dictionary = (c[0] as Dictionary).duplicate()
			o["part"] = part
			o["id"] = (part if part != "" else "body") + "/" + str(o["id"]).get_file()
			objs.append([o, (rests[int(e[0])] as Transform3D) * (c[1] as Transform3D)])
	return preload("res://scripts/world/life/creature_ec.gd").model(name, objs)


## (Any thread) `pieces` joined ([[pivot index, part id, CreatureMesh.Bin]...]): one a pivot - or, `by_part`, one
## a pivot and part; each vertex with where it rests in the animal (`rests`: each pivot's place over the ground,
## standing).
static func _join(pieces: Array, rests: Array, by_part: bool) -> Array:
	var bins := {}
	var flesh: Array = []
	var order: Array = []
	var fine := _fine(pieces, rests)   # (its body's pieces, finer where they run into each other)
	for at in pieces.size():
		var p = pieces[at]
		var id: String = (str(p.g) + "|" + p.part) if by_part else str(p.g)
		if not bins.has(id):
			bins[id] = [p.g, p.part if by_part else "", CreatureMesh.Bin.new()]
			order.append(id)
		var bin: CreatureMesh.Bin = bins[id][2]
		var base := bin.v.size()
		bin.add(fine.get(at, CreatureMesh.shape(p.key)), Transform3D(Basis.from_euler(p.rotation) * Basis.from_scale(p.scale), p.position), rests[p.g], p.kind, p.mask, p.tone)
		if _is_flesh(p):
			flesh.append([bin, base, bin.v.size(), rests[p.g], _give(p)])
	_blend(flesh)
	var out: Array = []
	for id: String in order:
		out.append(bins[id])
	return out


static func _is_flesh(p) -> bool:
	var f: String = p.key.get_slice(":", 0)
	return p.kind == COAT and ((f + ":" + p.key.get_slice(":", 1)) if f == "form" else f) in FLESH


## Piece `p`'s share of the blend: its head's small forms kept, the head itself grown well into its neck.
static func _give(p) -> float:
	return 1.0 if not p.part.begins_with("head") else (0.6 if p.key.begins_with("skull") or p.key.begins_with("form") else 0.45)


## The body's pieces' shapes made finer about their joins (skin_blend.gd refine): {the piece's place in `pieces`: its shape}.
static func _fine(pieces: Array, rests: Array) -> Dictionary:
	var parts: Array = []
	var who: Array = []
	for at in pieces.size():
		var p = pieces[at]
		if not _is_flesh(p):
			continue
		var s: Array = CreatureMesh.shape(p.key)
		var xf: Transform3D = (rests[p.g] as Transform3D) * Transform3D(Basis.from_euler(p.rotation) * Basis.from_scale(p.scale), p.position)
		var nb := xf.basis.inverse().transposed()
		var v: PackedVector3Array = xf * (s[0] as PackedVector3Array)
		var n: PackedVector3Array = (s[1] as PackedVector3Array).duplicate()
		for i in n.size():
			n[i] = (nb * n[i]).normalized()
		parts.append({"v": v, "n": n, "idx": s[4], "k": _reach(v, _give(p))})
		who.append(at)
	var out := {}
	var made: Array = BLENDER.refine(parts)
	for j in made.size():
		var born: Array = made[j]["born"]
		if born.is_empty():
			continue
		var s: Array = (CreatureMesh.shape(pieces[who[j]].key) as Array).duplicate()
		var v := (s[0] as PackedVector3Array).duplicate()
		var n := (s[1] as PackedVector3Array).duplicate()
		var uv := (s[2] as PackedVector2Array).duplicate()
		var c := (s[3] as PackedColorArray).duplicate()
		for e: Array in born:
			v.append((v[e[0]] + v[e[1]]) * 0.5)
			var m := n[e[0]] + n[e[1]]
			n.append(m.normalized() if m.length_squared() > 1e-6 else n[e[0]])
			uv.append((uv[e[0]] + uv[e[1]]) * 0.5)
			c.append(c[e[0]].lerp(c[e[1]], 0.5))
		s[0] = v
		s[1] = n
		s[2] = uv
		s[3] = c
		if s.size() < 6:
			s.append([])
		s.append(s[4])   # (from afar: CreatureMesh.Bin's "far")
		s[4] = made[j]["idx"]
		out[who[j]] = s
	return out


## How far a skin's blend reaches: a share of how thick it is.
static func _reach(v: PackedVector3Array, give: float) -> float:
	var box := AABB(v[0], Vector3.ZERO) if not v.is_empty() else AABB()
	for q in v:
		box = box.expand(q)
	var s := [box.size.x, box.size.y, box.size.z]
	s.sort()
	return float(s[1]) * BLEND * give


## The pieces of one body (`flesh`: [its Bin, its first vertex, past its last, its pivot's place, its
## share of the blend]...) grown into each
## other: no crease where a leg leaves the body or the head its neck (skin_blend.gd).
static func _blend(flesh: Array) -> void:
	var parts: Array = []
	for f: Array in flesh:
		var bin: CreatureMesh.Bin = f[0]
		var xf: Transform3D = f[3]
		var v := bin.v.slice(f[1], f[2])
		var n := bin.n.slice(f[1], f[2])
		for i in v.size():
			v[i] = xf * v[i]
			n[i] = (xf.basis * n[i]).normalized()
		var masks := PackedColorArray()   # (what paints it: its pale tips, its bare skin - run into each other's too)
		masks.resize(v.size())
		for i in v.size():
			var col := bin.c[int(f[1]) + i]
			masks[i] = Color(col.r, col.a, 0.0, 1.0)
		parts.append({"v": v, "n": n, "k": _reach(v, float(f[4])), "c": masks})
	BLENDER.run(parts)
	var wide := 0.0
	for p: Dictionary in parts:
		wide = maxf(wide, p["k"])
	var way: Array = BLENDER.facing(parts, maxf(wide * 0.45, 0.02))
	for j in flesh.size():
		var bin: CreatureMesh.Bin = flesh[j][0]
		if not bin.has_meta("face"):
			var none := PackedFloat32Array()
			none.resize(bin.rest.size())
			bin.set_meta("face", none)
		var face: PackedFloat32Array = bin.get_meta("face")
		var back := (flesh[j][3] as Transform3D).affine_inverse()
		var at: int = flesh[j][1]
		var v: PackedVector3Array = parts[j]["v"]
		var n: PackedVector3Array = parts[j]["n"]
		for i in v.size():
			bin.v[at + i] = back * v[i]
			bin.n[at + i] = (back.basis * n[i]).normalized()
			var s: Vector3 = way[j][i]
			for q in 3:   # (what paints it: where it now rests, the way its skin faces there - the same on both sides of a join)
				bin.rest[(at + i) * 3 + q] = v[i][q]
				face[(at + i) * 3 + q] = s[q]
			var mk: Color = parts[j]["c"][i]
			bin.c[at + i] = Color(mk.r, bin.c[at + i].g, bin.c[at + i].b, mk.g)
		bin.set_meta("face", face)


## (The main thread: the renderer's) The joined pieces as meshes: [[pivot index, part id, mesh, casts a shadow]...].
static func _meshes(bins: Array) -> Array:
	var out: Array = []
	for e: Array in bins:
		var mesh := (e[2] as CreatureMesh.Bin).mesh()
		out.append([e[0], e[1], mesh, mesh.get_aabb().size.length() > 0.4])
	return out


## A worker's: a species' pieces joined (the long part - its shapes made, every vertex placed).
static func _bake_task(baked: Baked, pieces: Array, rests: Array) -> void:
	baked.bins = _join(pieces, rests, false)
	baked.done = true


## Each pivot's place standing, from the ground under the animal (the body's own height kept).
static func _rests(groups: Array, body: Node3D) -> Array:
	var out: Array = []
	for g: Node3D in groups:
		var xf := Transform3D.IDENTITY
		var n: Node3D = g
		while n != body and n != null:
			xf = n.transform * xf
			n = n.get_parent() as Node3D
		out.append(Transform3D(Basis.IDENTITY, Vector3(0, body.position.y, 0)) * xf)
	return out


## (The main thread) Workers' finished meshes collected (every task waited for); too many species kept: let go.
static func _sweep() -> void:
	var pending := 0
	for b: Baked in _bakes.values():
		if b.task != -1:
			if b.done:
				WorkerThreadPool.wait_for_task_completion(b.task)
				b.task = -1
			else:
				pending += 1
	if _bakes.size() > KEPT and pending == 0:
		_bakes.clear()


## Whether a species' meshes (dress()'s "kit") are made: its worker's task collected, then its meshes made of what
## it joined - one species a frame (a moment each: nothing waits on a worker, nothing piles into one frame).
static func ready(baked: Baked) -> bool:
	if baked.made:
		return true
	if not baked.done:
		return false
	if baked.task != -1:
		WorkerThreadPool.wait_for_task_completion(baked.task)
		baked.task = -1
	var frame := Engine.get_process_frames()
	if frame == _made_frame:
		return false
	_made_frame = frame
	baked.meshes = _meshes(baked.bins)
	baked.bins = []
	baked.made = true
	return true


## The turn (Euler angles) that points a piece's +y along `dir`, its +z as near `up` as it can be.
static func _aim(dir: Vector3, up: Vector3) -> Vector3:
	var z := up - dir * up.dot(dir)
	if z.length() < 0.01:
		z = Vector3.BACK - dir * Vector3.BACK.dot(dir)
	z = z.normalized()
	return Basis(dir.cross(z), dir, z).get_euler()


## Each separate piece no joint names yet (an eye, an ear, a spine, a claw...) joined to the part whose id begins
## its own ("head#eyeL" on "head", "legs#FLclaw1" on "legs#FL") where it sits, along its own axis.
static func _piece_joints(body: Node3D, joints: Array, kit: Kit) -> void:
	var done := {}
	for j: Array in joints:
		done[str(j[1])] = true
	var ids := {"body": true}
	for p in kit.pieces:
		if p.part != "":
			ids[p.part] = true
	var rests := _rests(kit.groups, body)
	for p in kit.pieces:
		var id: String = p.part
		if id == "" or id == "body" or done.has(id):   # (the body: the root, joined to nothing)
			continue
		var parent := "body"
		for o: String in ids:
			if o != id and id.begins_with(o) and o.length() > parent.length():
				parent = o
		var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, -body.position.y, 0)) * (rests[p.g] as Transform3D) * Transform3D(Basis.from_euler(p.rotation), p.position)
		var ax := (xf.basis * Vector3.UP).normalized()
		joints.append([parent, id, xf.origin, ax if ax.length() > 0.5 else Vector3.UP, Vector3.FORWARD if absf(ax.z) < 0.9 else Vector3.UP])
		done[id] = true


## A leg's name: a pair "L" / "R", two pairs front and hind ("FL", "HR"), more numbered from the front ("L1", "R3").
static func _leg_name(pairs: int, i: int, side: float) -> String:
	var s := "L" if side < 0.0 else "R"
	if pairs == 1:
		return s
	if pairs == 2:
		return ("F" if i == 0 else "H") + s
	return s + str(i + 1)


## The body's own extras (none at their defaults): a hump, a belly, a chest, haunches, a ridge, spines, plates, a mane.
static func _body_extras(body: Node3D, k: Dictionary, kit: Kit, b: Vector3) -> void:
	var ball := "ball:14"
	var cone := "cone:8"
	var v := func(key: String) -> float: return float(_lk(k, key, 0.0))
	if v.call("hump") > 0.0:
		_part(kit, ball, body, Vector3(0, b.y * 0.45, -b.z * 0.1), Vector3(b.x * 0.6, b.y * 0.6, b.z * 0.4) * v.call("hump"), "body")
	if v.call("belly") > 0.0:
		_part(kit, ball, body, Vector3(0, -b.y * 0.3, 0), Vector3(b.x * 0.9, b.y * 0.6, b.z * 0.6) * v.call("belly"), "body")
	if v.call("chest") > 0.0:
		_part(kit, ball, body, Vector3(0, -b.y * 0.05, -b.z * 0.32), Vector3(b.x * 0.95, b.y * 0.9, b.z * 0.4) * v.call("chest"), "body")
	if v.call("rump") > 0.0:
		_part(kit, ball, body, Vector3(0, b.y * 0.05, b.z * 0.32), Vector3(b.x * 1.0, b.y * 0.85, b.z * 0.4) * v.call("rump"), "body")
	if int(_lk(k, "crest_type", 0)) == 3:
		for i in 6:
			var c := _part(kit, cone, body, Vector3(0, b.y * 0.5, lerpf(-b.z * 0.35, b.z * 0.35, i / 5.0)), Vector3(0.08, b.y * 0.35, 0.08), "body#ridge%d" % (i + 1), HORN)
			c.rotation.x = 0.3
	var ns := int(_lk(k, "back_spines", 0))
	for i in ns:
		var c := _part(kit, cone, body, Vector3(0, b.y * 0.48, lerpf(-b.z * 0.3, b.z * 0.3, (i + 0.5) / ns)), Vector3(0.05, b.y * 0.3, 0.05), "body#spine%d" % (i + 1), HORN)
		c.rotation.x = 0.5
	var np := int(_lk(k, "back_plates", 0))
	for i in np:
		var p := _part(kit, ball, body, Vector3(0, b.y * 0.47, lerpf(-b.z * 0.35, b.z * 0.35, (i + 0.5) / np)), Vector3(b.x * 0.7, b.y * 0.12, b.z * 0.9 / np), "body#plate%d" % (i + 1), SHELL)
		p.rotation.x = 0.15
	if v.call("mane") > 0.0:
		for i in 9:
			var a := PI * (0.1 + 0.8 * i / 8.0)
			var c := _part(kit, cone, body, Vector3(cos(a) * b.x * 0.45, sin(a) * b.y * 0.45, -b.z * 0.3), Vector3(0.06, b.y * 0.4 * v.call("mane"), 0.06), "body#mane")
			c.rotation = Vector3(-0.4, 0, a - PI * 0.5)


## The neck: a skin from the shoulders, where it's broad, up to the head, shaped by its own (pieces, sides, folds,
## a dewlap, a mane...).
static func _neck(body: Node3D, k: Dictionary, kit: Kit, hpos: Vector3, b: Vector3, hs: float, joints: Array) -> void:
	var v := func(key: String, def: float) -> float: return float(_lk(k, key, def))
	var p0 := Vector3(0, b.y * (0.08 + v.call("neck_lift", 0.0)), -b.z * 0.34)
	var p1 := hpos + Vector3(0, -hs * 0.1, hs * 0.22)
	var at := (p0 + p1) * 0.5
	var axis := (p1 - p0).normalized()
	if v.call("neck_angle", 0.0) != 0.0 or v.call("neck_roll", 0.0) != 0.0:
		axis = Basis.from_euler(Vector3(-deg_to_rad(v.call("neck_angle", 0.0)), 0, deg_to_rad(v.call("neck_roll", 0.0)))) * axis
	var thick: float = v.call("neck_thickness", 1.0) * float(k.get("neck_fat", 1.0))
	var size := Vector3(hs * 0.62 * thick, (p1 - p0).length() * 0.5, hs * 0.62 * thick * v.call("neck_flat", 1.0))
	var rot := _aim(axis, Vector3(0, 1, 1))
	var n := _part(kit, "neck:%d:%d:%d" % [int(_lk(k, "neck_detail", 14)), int(_lk(k, "neck_rings", 5)), int(_lk(k, "neck_segments", 1))], body, at, size, "neck")
	n.rotation = rot
	joints.append(["body", "neck", at - axis * size.y, axis, Vector3.FORWARD])
	var ball := "ball:14"
	var cone := "cone:8"
	var nf := int(_lk(k, "neck_folds", 0))
	for i in nf:
		var f := _part(kit, ball, body, at + axis * size.y * ((i + 0.5) * 2.0 / nf - 1.0) * 0.8, Vector3(size.x * 2.3, 0.06, size.z * 2.3), "neck")
		f.rotation = rot
	if v.call("dewlap", 0.0) > 0.0:
		_part(kit, ball, body, at + Vector3(0, -size.y * 0.3, -size.z * 0.8), Vector3(size.x * 0.9, size.y * 1.2, size.z * 0.6) * v.call("dewlap", 0.0), "neck")
	if v.call("neck_mane", 0.0) > 0.0:
		for i in 5:
			var c := _part(kit, cone, body, at + axis * size.y * (i / 2.0 - 1.0) * 0.8 + Vector3(0, 0, size.z * 0.9), Vector3(0.05, 0.3 * v.call("neck_mane", 0.0), 0.05), "neck#mane")
			c.rotation.x = 1.0
	if v.call("neck_bulge", 0.0) > 0.0:
		var g := _part(kit, ball, body, at, Vector3(size.x * 2.0, size.y * 1.2, size.z * 2.0) * (0.6 + 0.6 * v.call("neck_bulge", 0.0)), "neck")
		g.rotation = rot
	if v.call("collar", 0.0) > 0.0:
		_part(kit, ball, body, at - axis * size.y * 0.9, Vector3(size.x * 2.6, size.y * 0.6, size.z * 2.6) * (0.6 + 0.6 * v.call("collar", 0.0)), "neck")
	var nsp := int(_lk(k, "neck_spines", 0))
	for i in nsp:
		var c := _part(kit, cone, body, at + axis * size.y * ((i + 0.5) * 2.0 / nsp - 1.0) + Vector3(0, 0, size.z * 0.9), Vector3(0.04, 0.2, 0.04), "neck#spine%d" % (i + 1), HORN)
		c.rotation.x = 1.2


## The horns (each its own part): their kind (the species' "horn_kind": a cone, swept back, a ram's spiral, tusks at
## the mouth, a prong; one alone: on the middle of the head - a heavy beast's on its nose), their count, length,
## thickness, lean, pieces and curl, rings and knobs.
static func _horns(head: Node3D, k: Dictionary, kit: Kit, hs: float, joints: Array) -> void:
	var v := func(key: String, def: float) -> float: return float(_lk(k, key, def))
	var sides := int(_lk(k, "horn_detail", 8))
	var segs := int(_lk(k, "horn_segments", 1))
	var curl := deg_to_rad(v.call("horn_curl", 0.0))
	var count := int(k["horns"])
	var hk := str(k.get("horn_kind", "cone"))
	var sn := float(k["snout"])
	if count == 1 and plan_of(k) in ["heavy", "shell"] and not k.has("horn_kind"):
		hk = "nose"
	for h in count:
		var side := -1.0 if h % 2 == 0 else 1.0
		var row := h / 2
		var id := "horns#" + ("L" if side < 0 else "R") + ("" if row == 0 else str(row + 1))
		var out := 0.0 if count == 1 else side      # (one alone: on the middle)
		var hl: float = hs * 0.9 * v.call("horn_length", 1.0) * float(k.get("horn_len", 1.0))
		var rad: float = hs * 0.09 * v.call("horn_thickness", 1.0) * float(k.get("horn_fat", 1.0))
		var root := Vector3(out * hs * 0.26 * v.call("horn_apart", 1.0), hs * (0.36 + v.call("horn_root", 0.0)), hs * 0.1 + hs * 0.35 * row)
		var rot := Vector3(deg_to_rad(v.call("horn_rake", 0.0)), deg_to_rad(v.call("horn_twist", 0.0)), -out * 0.4 * v.call("horn_spread", 1.0))
		if hk == "tusk":      # (out of the mouth's corners, curving up)
			root = Vector3(side * hs * 0.2 * v.call("horn_apart", 1.0), hs * (-0.2 + v.call("horn_root", 0.0)), -hs * 0.45 - sn * 0.5)
			rot = _aim(Vector3(side * 0.8 * v.call("horn_spread", 1.0), 0.1, -0.55).normalized(), Vector3.UP) + Vector3(deg_to_rad(v.call("horn_rake", 0.0)), deg_to_rad(v.call("horn_twist", 0.0)), 0)
		elif hk == "nose":    # (on the snout, leaning forward: short, thick)
			hl *= 0.75
			rad *= 2.0
			root = Vector3(0, hs * (0.16 + v.call("horn_root", 0.0)) - hs * 0.1 * row, -hs * 0.5 - sn * 0.7 + hs * 0.4 * row)
			rot.x -= 0.5
		elif hk == "spiral":
			rot.x += 0.35
		var dir := Basis.from_euler(rot) * Vector3.UP
		var tip: Vector3 = root + dir * hl
		joints.append(["head", id, head.position + root, dir, Vector3.FORWARD])
		if segs <= 1 and curl == 0.0:
			var horn := _part(kit, "horn:%s:%d:%.4f:%.4f:%.3f" % [hk, sides, hl, rad, v.call("horn_flat", 1.0)], head, root, Vector3(-1.0 if side < 0.0 and count > 1 else 1.0, 1, 1), id, HORN)
			horn.rotation = rot
			horn.mask = 1.0 if hk == "tusk" else 0.0
		else:   # (in pieces, each turned further back by the curl: a curving horn)
			var piece: float = hl / segs
			var p := root
			for j in segs:
				var r := rot + Vector3(-curl * (j + 0.5), 0, 0)
				dir = Basis.from_euler(r) * Vector3.UP
				var w := lerpf(1.0, 0.35, float(j) / segs)
				var c := _part(kit, "cone:%d" % sides, head, p + dir * piece * 0.5, Vector3(rad * 2.0 * w, piece * 1.3, rad * 2.0 * w * v.call("horn_flat", 1.0)), id, HORN)
				c.rotation = r
				p += dir * piece
			tip = p
		for i in int(_lk(k, "horn_rings", 0)):
			var rg := _part(kit, "ball:14", head, root.lerp(tip, 0.15 + 0.12 * i), Vector3(rad * 2.4, 0.03, rad * 2.4), id, HORN)
			rg.rotation = rot
		if v.call("horn_knob", 0.0) > 0.0:
			_part(kit, "ball:14", head, tip, Vector3.ONE * hs * 0.2 * v.call("horn_knob", 0.0), id, HORN)


## A drakaina's neck (its z - the head before it held rigid) and its length behind it to its tail's tip (units).
static func dragon_span(k: Dictionary) -> Vector2:
	var b: Vector3 = k["body"]
	var z0 := -b.z * 0.5 + float(k["head"]) * 0.7
	return Vector2(z0, b.z * 0.5 + float(k["tail"]) - z0)


## The lean that lays a drakaina's coils along its way (creature.gdshader's snake.w): its heading's swing (`amp` at the
## tail, `kw` radians a unit, at phase `ph`) summed down its `length`, turned back - its tail not off to one side.
static func dragon_lean(amp: float, kw: float, ph: float, length: float) -> float:
	var swing := 0.0
	var lean := 0.0
	for i in 24:
		var u := (i + 0.5) / 24.0
		swing += amp * smoothstep(0.0, 0.25, u) * (0.6 + 0.4 * u) * sin(ph - kw * u * length)
		lean += smoothstep(0.0, 0.2, u)
	return -swing / maxf(lean, 0.01)


## A drakaina's head (its pieces in head sizes - x its width, height, length): a long snout flat on top and a broad
## cranium (one skin), the lower jaw under it on its hinge (riding the jaw - the shader opens it) with a dark mouth
## inside, teeth along both jaws (fangs at the front), nostrils on bosses at the snout's tip, ridged brows over slit
## eyes, a pair of horns swept back and a smaller pair under them, frills of spines webbed at its cheeks, spurs
## under its chin.
static func _dragon_head(head: Node3D, k: Dictionary, kit: Kit, hs: float) -> void:
	var lv := func(key: String, def: float) -> float: return float(_lk(k, key, def))
	var sv := Vector3(hs * lv.call("head_width", 1.0), hs * lv.call("head_height", 1.0), hs * lv.call("head_length", 1.0))
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z) * sv
	var detail := int(lv.call("head_detail", 14))
	_part(kit, "skull:dragon:%d" % maxi(detail, 12), head, Vector3.ZERO, sv, "head")
	_part(kit, "djaw:%d|j" % maxi(detail - 2, 10), head, Vector3.ZERO, sv, "head#jaw")
	_part(kit, "ball:10", head, at.call(0, -0.03, -0.55), Vector3(0.34, 0.05, 1.2) * sv, "head#mouth", SKIN)   # (the roof of its mouth)
	_part(kit, "ball:10|j", head, at.call(0, -0.085, -0.45), Vector3(0.36, 0.05, 1.3) * sv, "head#mouth", SKIN)   # (its floor, its tongue)
	# Teeth along both jaws, pale; fangs at the front.
	for side in [-1.0, 1.0]:
		for i in 7:
			var t := i / 6.0
			var z := lerpf(-1.2, -0.32, t)
			var ln := (0.15 if i == 1 else 0.075 * (1.0 - 0.35 * t)) * sv.y
			var up := _part(kit, "cone:5", head, at.call(side * lerpf(0.14, 0.24, t), lerpf(-0.04, -0.03, t), z) + Vector3(0, -ln * 0.5, 0), Vector3(0.035 * sv.x, ln, 0.04 * sv.z), "head#teeth", HORN)
			up.rotation.x = PI
			up.mask = 1.0
			if i % 2 == 0:
				var lo := _part(kit, "cone:5|j", head, at.call(side * lerpf(0.11, 0.21, t), lerpf(-0.085, -0.07, t), z + 0.06) + Vector3(0, ln * 0.4, 0), Vector3(0.03 * sv.x, ln * 0.8, 0.035 * sv.z), "head#teeth", HORN)
				lo.mask = 1.0
	var sides := ["L", "R"]
	for si in 2:
		var side := -1.0 if si == 0 else 1.0
		var s: String = sides[si]
		# Nostrils: a boss each side of the snout's tip, a dark opening in it.
		var ns := _part(kit, "ball:8", head, at.call(side * 0.075, 0.08, -1.16), Vector3(0.09, 0.075, 0.16) * sv, "head#nostril" + s)
		ns.rotation.y = side * 0.3
		_part(kit, "ball:6", head, at.call(side * 0.09, 0.112, -1.19), Vector3(0.05, 0.03, 0.07) * sv, "head#nostril" + s, SKIN).rotation.y = side * 0.3
		# A slit eye under a ridged brow.
		var es: float = hs * 0.13 * lv.call("eye_size", 1.0)
		var dir := Vector3(side * 0.86, 0.14, -0.48).normalized()
		var e := _part(kit, "eye:12", head, at.call(side * 0.29, 0.165, -0.22) - dir * es * 0.2, Vector3.ONE * es, "head#eye" + s, EYE)
		e.rotation = _aim(dir, Vector3.UP)
		var brow := _part(kit, "ball:10", head, at.call(side * 0.215, 0.275, -0.24), Vector3(0.12, 0.085, 0.58) * sv, "head#brow" + s)
		brow.rotation = Vector3(-0.14, side * 0.2, -side * 0.35)
		var spur := _part(kit, "cone:6", head, at.call(side * 0.26, 0.33, 0.06) + Vector3(side * 0.25, 0.35, 0.9).normalized() * hs * 0.1, Vector3(0.06 * sv.x, hs * 0.2, 0.06 * sv.x), "head#brow" + s, HORN)
		spur.rotation = _aim(Vector3(side * 0.25, 0.35, 0.9).normalized(), Vector3.UP)
		# Horns: a long pair swept back off the cranium, a short pair under them.
		var hl: float = hs * 1.2 * lv.call("horn_length", 1.0) * float(k.get("horn_len", 1.0))
		var hr: float = hs * 0.085 * lv.call("horn_thickness", 1.0) * float(k.get("horn_fat", 1.0))
		var h1 := _part(kit, "horn:cone:8:%.4f:%.4f:1.000" % [hl, hr], head, at.call(side * 0.19, 0.27, 0.2), Vector3.ONE, "horns#" + s, HORN)
		h1.rotation = Vector3(1.0 - deg_to_rad(lv.call("horn_rake", 0.0)), 0.0, -side * 0.32 * lv.call("horn_spread", 1.0))
		h1.mask = 0.0
		var h2 := _part(kit, "horn:cone:6:%.4f:%.4f:1.000" % [hl * 0.5, hr * 0.7], head, at.call(side * 0.29, 0.13, 0.33), Vector3.ONE, "horns#" + s + "2", HORN)
		h2.rotation = Vector3(1.3, 0.0, -side * 0.75)
		h2.mask = 0.0
		# A frill at each cheek: spines fanned back, a web between them.
		var root: Vector3 = at.call(side * 0.31, -0.05, 0.3)
		var mid := Vector3.ZERO
		for j in 4:
			var a := lerpf(-0.55, 0.65, j / 3.0)
			var d := Vector3(side * 0.6, sin(a) * 0.85, 0.75).normalized()
			mid += d
			var ln := hs * 0.5 * (1.0 - 0.25 * absf(j - 1.5) / 1.5)
			var sp := _part(kit, "cone:5", head, root + d * ln * 0.5, Vector3(0.045 * hs, ln, 0.035 * hs), "head#frill" + s, HORN)
			sp.rotation = _aim(d, Vector3.UP)
			sp.mask = 0.0
		mid = mid.normalized()
		var web := _part(kit, "blade:8", head, root + mid * hs * 0.2, Vector3(hs * 0.34, hs * 0.42, hs * 0.012), "head#frill" + s, MEMBRANE)
		web.rotation = _aim(mid, Vector3(-side * 0.75, 0.0, 0.6).normalized())
		# Spurs under its chin (riding the jaw).
		var cd := Vector3(side * 0.3, -0.6, 0.75).normalized()
		var ch := _part(kit, "cone:5|j", head, at.call(side * 0.12, -0.25, 0.05) + cd * hs * 0.08, Vector3(0.04 * hs, hs * 0.17, 0.04 * hs), "head#jaw", HORN)
		ch.rotation = _aim(cd, Vector3.BACK)
		ch.mask = 0.0


## A drakaina's ridge of spines down its back (on its `body` - or along its tail, `on_tail`), leaning back, smaller
## toward its tail's tip.
static func _dragon_ridge(node: Node3D, k: Dictionary, kit: Kit, b: Vector3, on_tail := false) -> void:
	var n := 9 if on_tail else 26
	var tl := float(k["tail"])
	var tr := b.x * 0.35 * float(_lk(k, "tail_thickness", 1.0))   # (the tail's thickness - CreatureLook._tail's)
	for i in n:
		var t := (i + 0.5) / n
		var top: Vector3   # (where on its top: along it, how high)
		var h: float
		if on_tail:
			var r := 0.5 * tr * (lerpf(1.0, 0.0, t) if t > 0.1 else 0.85)   # (the taper's round: ~half its thickness at its root)
			top = Vector3(0.0, r * 0.9, lerpf(0.04, 0.8, t) * tl)
			h = b.y * 0.42 * 0.45 * (1.0 - 0.85 * t)
		else:
			var tb := lerpf(0.1, 0.99, t)
			var at := CreatureMesh.serpent_at(tb, b.x, b.y)
			top = Vector3(0.0, at.y + at.z * 0.92, (tb - 0.5) * b.z)
			h = b.y * 0.42 * (1.0 - 0.55 * tb) * (0.8 + 0.2 * sin(i * 2.1))
		var lean := 0.8
		var sp := _part(kit, "cone:5", node, top + Vector3(0, cos(lean), sin(lean)) * h * 0.5, Vector3(h * 0.28, h, h * 0.5), "tail#ridge" if on_tail else "body#ridge", HORN)
		sp.rotation.x = lean
		sp.mask = 0.0


## The head's own extras (none at their defaults): a nose, a heavy jaw, a beard (a species' own too), a brow, cheeks.
static func _head_extras(head: Node3D, k: Dictionary, kit: Kit, hs: float) -> void:
	var ball := "ball:14"
	var v := func(key: String) -> float: return float(_lk(k, key, 0.0))
	var sn := float(k["snout"])
	if v.call("nose") > 0.0:
		_part(kit, ball, head, Vector3(0, -hs * 0.05, -hs * 0.6 - sn), Vector3(hs * 0.35, hs * 0.25, hs * 0.2) * (0.5 + v.call("nose")), "head", SKIN)
	if v.call("jaw") > 0.0:
		_part(kit, ball, head, Vector3(0, -hs * 0.35, -hs * 0.35), Vector3(hs * 0.7, hs * 0.35, hs * 0.5 + sn * 0.8) * (0.6 + 0.5 * v.call("jaw")), "head")
	var beard: float = v.call("beard") + float(k.get("beard", 0.0))
	if beard > 0.0:
		var bd := _part(kit, "blade:6", head, Vector3(0, -hs * 0.3 - hs * 0.3 * beard, -hs * 0.45 - sn * 0.3), Vector3(hs * 0.3, hs * 0.75 * beard, hs * 0.22), "head#beard")
		bd.rotation.x = PI - 0.25
	if v.call("brow") > 0.0:
		_part(kit, ball, head, Vector3(0, hs * 0.3, -hs * 0.35), Vector3(hs * 0.8, hs * 0.18, hs * 0.3) * (0.6 + 0.6 * v.call("brow")), "head")
	if v.call("cheeks") > 0.0:
		for side in [-1.0, 1.0]:
			_part(kit, ball, head, Vector3(side * hs * 0.38, -hs * 0.1, -hs * 0.15), Vector3.ONE * hs * 0.4 * (0.5 + 0.5 * v.call("cheeks")), "head#cheek" + ("L" if side < 0 else "R"))


## The tail into its node (a whip, a brush, a puff, a fan of feathers, a plume - by its plan or the species'
## "tail_kind" - or pieces drooping in turn) and its extras; its direction out.
static func _tail(tail: Node3D, k: Dictionary, kit: Kit, b: Vector3, level := false) -> Vector3:
	var v := func(key: String, def: float) -> float: return float(_lk(k, key, def))
	var sides := int(_lk(k, "tail_detail", 12))
	var tl := float(k["tail"])
	var tk := str(k.get("tail_kind", PLAN_TAIL.get(plan_of(k), "taper")))
	var size := Vector3(b.x * 0.35 * v.call("tail_thickness", 1.0), tl, b.x * 0.35 * v.call("tail_thickness", 1.0) * v.call("tail_flat", 1.0))
	var rot := Vector3(PI * 0.5 + (0.0 if level else 0.3) + deg_to_rad(v.call("tail_angle", 0.0)), 0, deg_to_rad(v.call("tail_bend", 0.0)))
	var key := "tail:%s:%d" % [tk, sides]
	var kind := COAT
	if tk == "fan":
		size = Vector3(size.x * 2.2, tl, size.z * 0.4)
		kind = FEATHER
	elif tk == "plume":   # (held up, in the accent colour)
		key = "blade:%d" % sides
		size = Vector3(size.x * 2.4, tl * 2.0, size.z * 0.4)
		rot.x -= 1.15
		kind = PLUME
	var segs := int(_lk(k, "tail_segments", 1))
	var droop := deg_to_rad(v.call("tail_droop", 0.0))
	var dir := Basis.from_euler(rot) * Vector3.UP
	var tip: Vector3
	if segs <= 1 and droop == 0.0:
		var t := _part(kit, key, tail, dir * size.y * 0.5, size, "tail", kind)
		t.rotation = rot
		tip = dir * size.y
	else:   # (in pieces, each drooping further)
		var piece := tl / segs
		var p := Vector3.ZERO
		for j in segs:
			var r := rot + Vector3(droop * (j + 0.5), 0, 0)
			var d := Basis.from_euler(r) * Vector3.UP
			var w := lerpf(1.0, 0.4, float(j) / segs)
			var c := _part(kit, "cone:%d" % sides, tail, p + d * piece * 0.5, Vector3(size.x * w, piece * 1.4, size.z * w), "tail", kind)
			c.rotation = r
			p += d * piece
		tip = p
	var ball := "ball:14"
	var cone := "cone:8"
	if v.call("tail_tuft", 0.0) > 0.0:
		_part(kit, ball, tail, tip, Vector3(size.x * 1.2, size.x * 1.2, tl * 0.35) * (0.5 + v.call("tail_tuft", 0.0)), "tail")
	if v.call("tail_club", 0.0) > 0.0:
		_part(kit, ball, tail, tip, Vector3.ONE * size.x * 2.5 * (0.5 + v.call("tail_club", 0.0)), "tail", HORN)
	if v.call("tail_fin", 0.0) > 0.0:
		var fn := _part(kit, ball, tail, dir * tl * 0.5 + Vector3(0, size.x * 0.4, 0), Vector3(0.04, size.x * 2.0, tl * 0.9) * v.call("tail_fin", 0.0), "tail#fin", PLUME)
		fn.rotation.x = rot.x - PI * 0.5
	var ns := int(_lk(k, "tail_spikes", 0))
	for i in ns:
		var c := _part(kit, cone, tail, (tip - dir * tl).lerp(tip, (i + 0.5) / ns) + Vector3(0, size.x * 0.3, 0), Vector3(0.04, size.x * 1.2, 0.04), "tail#spike%d" % (i + 1), HORN)
		c.rotation.x = -0.3
	if v.call("tail_root", 0.0) > 0.0:
		_part(kit, ball, tail, tip - dir * tl, Vector3.ONE * size.x * 1.8 * (0.5 + v.call("tail_root", 0.0)), "tail")
	return dir


## Each leg's extras: a thigh, a knee, its foot (hooves, paws, claws).
static func _leg_extras(piv: Node3D, k: Dictionary, kit: Kit, ll: float, b: Vector3, id: String, rb: Basis) -> void:
	var ball := "ball:14"
	var w := float(k["leg_w"])
	var foot := rb * Vector3(0, -ll - b.y * 0.35, 0)
	if float(_lk(k, "thighs", 0.0)) > 0.0:
		_part(kit, ball, piv, rb * Vector3(0, -ll * 0.15, 0), Vector3(w * 2.2, ll * 0.45, w * 2.2) * (0.5 + float(_lk(k, "thighs", 0.0))), id)
	if float(_lk(k, "knees", 0.0)) > 0.0:
		_part(kit, ball, piv, rb * Vector3(0, -ll * 0.5, 0), Vector3.ONE * w * 1.6 * (0.6 + float(_lk(k, "knees", 0.0))), id)
	match int(_lk(k, "feet", 0)):
		1:
			_part(kit, "limb:8:2", piv, foot + Vector3(0, w * 0.3, 0), Vector3(w * 1.3, w * 0.4, w * 1.3), id + "foot", CLAW).mask = 0.0
		2:
			_part(kit, ball, piv, foot + Vector3(0, w * 0.2, -w * 0.4), Vector3(w * 1.8, w * 0.9, w * 2.4), id + "foot")
		3:
			for c in 3:
				var cl := _part(kit, "cone:8", piv, foot + Vector3((c - 1) * w * 0.5, w * 0.2, -w * 0.9), Vector3(w * 0.3, w * 1.4, w * 0.3), id + "claw%d" % (c + 1), CLAW)
				cl.rotation.x = -1.2
				cl.mask = 0.0


## What a species alone has (CosmosFauna's extras): quills or plates of the accent colour along its back
## ("quills": how many, "quill_size"), a mane of tufts down its neck ("mane"), mushrooms growing on it ("shrooms":
## how many; "shroom_glow": lit), a pack on its back ("pack"); crystals standing on its back ("shards": how many,
## "shard_size" - ice, a fire world's obsidian), vents ("vents"), a leaf or folded wings over its back ("leaf"), a
## mantis's folded arms ("raptor"), a crab's claws ("pincers"), small legs along a long body ("leglets": pairs), a
## ring of teeth round its mouth ("maw"), a sac under its chin ("bubble"), a lamp in its tail ("lamp"), tails behind
## it ("cerci").
static func _species_extras(body: Node3D, head: Node3D, k: Dictionary, kit: Kit, b: Vector3, hs: float, grounded: bool) -> void:
	var top := b.y * ((0.0 if grounded else 0.4) + (0.25 * float(k.get("shell", 0.0)) if float(k.get("shell", 0.0)) > 0.0 else 0.0))
	var floor_y := -((float(k["leg_len"]) if int(k["legs"]) > 0 else b.y * 0.45) + b.y * 0.35)   # (the ground, from the body)
	# Crystals, vents: scattered over its back, leaning out from its middle.
	for e: Array in [["shards", "shard:5", CRYSTAL, "shard", 0.5], ["vents", "vent:7", VENT, "vent", 0.62]]:
		var n := int(k.get(e[0], 0))
		var sz := float(k.get(str(e[3]) + "_size", 1.0))
		for i in n:
			var t := (i + 0.5) / n
			var x := sin(i * 2.4 + 0.5) * b.x * 0.3
			var z := lerpf(-b.z * 0.3, b.z * 0.34, fposmod(t * 3.0 + 0.21 * i, 1.0)) if n > 3 else lerpf(-b.z * 0.26, b.z * 0.3, t)
			var s := b.y * (0.34 + 0.3 * fposmod(i * 0.41 + 0.2, 1.0)) * sz
			var y := (b.y * 0.02 if grounded else maxf(top, b.y * 0.3) * sqrt(maxf(0.1, 1.0 - pow(x / (b.x * 0.56), 2.0) - pow(z / (b.z * 0.6), 2.0)))) - s * 0.2
			var rot := Vector3(z / b.z * 0.9 + sin(i * 1.7) * 0.2, i * 1.3, -x / b.x * 1.5)
			var pc := _part(kit, e[1], body, Vector3(x, y, z) + Basis.from_euler(rot) * Vector3(0, s * 0.5, 0), Vector3(s * float(e[4]), s, s * float(e[4])), "body#%s%d" % [e[3], i + 1], e[2])
			pc.rotation = rot
	if float(k.get("leaf", 0.0)) > 0.0:   # (a leaf over its back, or wings folded flat: veined - SHELL, a 0.5)
		var lf := _part(kit, "leaf:10", body, Vector3(0, top + b.y * 0.04, b.z * 0.12), Vector3(b.x * 1.5, b.y * 0.5, b.z * 1.05) * float(k["leaf"]), "body#leaf", SHELL)
		lf.mask = 0.5
	if float(k.get("raptor", 0.0)) > 0.0:   # (a mantis's arms: held up before it, folded - a thigh, a spined shin)
		var w := float(k["leg_w"]) * 1.7
		var ln := float(k["leg_len"]) * 0.95 * float(k["raptor"])
		for side in [-1.0, 1.0]:
			var id := "legs#arm" + ("L" if side < 0 else "R")
			var at := Vector3(side * b.x * 0.24, b.y * 0.2 + float(k["neck"]) * 0.3, -b.z * 0.44 - float(k["neck"]) * 0.12)
			var d1 := Vector3(side * 0.28, 0.5, -0.82).normalized()
			var el := at + d1 * ln
			var th := _part(kit, "limb:6:2", body, (at + el) * 0.5, Vector3(w, ln * 0.52, w * 1.3), id)
			th.rotation = _aim(d1, Vector3.UP)
			var d2 := Vector3(-side * 0.1, -0.9, 0.42).normalized()
			var sh := _part(kit, "blade:5", body, el + d2 * ln * 0.42, Vector3(w * 1.1, ln * 0.9, w * 0.55), id)
			sh.rotation = _aim(d2, Vector3.FORWARD)
			sh.tone = 0.5
	if float(k.get("pincers", 0.0)) > 0.0:   # (a crab's claws: an arm out and forward, a fist, two fingers)
		var ps := float(k["pincers"])
		for side in [-1.0, 1.0]:
			var id := "legs#claw" + ("L" if side < 0 else "R")
			var at := Vector3(side * b.x * 0.42, -b.y * 0.1, -b.z * 0.34)
			var d1 := Vector3(side * 0.75, -0.1, -0.65).normalized()
			var el := at + d1 * b.x * 0.5 * ps
			var arm := _part(kit, "limb:6:1", body, (at + el) * 0.5, Vector3(b.x * 0.13, b.x * 0.3, b.x * 0.13) * ps, id)
			arm.rotation = _aim(d1, Vector3.UP)
			var d2 := Vector3(-side * 0.25, 0.05, -0.97).normalized()
			var fist := _part(kit, "ball:10", body, el + d2 * b.x * 0.2 * ps, Vector3(b.x * 0.3, b.x * 0.24, b.x * 0.46) * ps, id)
			fist.rotation.y = side * 0.25
			for f in 2:
				var d3 := (d2 + Vector3(-side * (0.3 if f == 0 else -0.12), 0, 0)).normalized()
				var fg := _part(kit, "cone:6", body, el + d2 * b.x * 0.34 * ps + d3 * b.x * 0.13 * ps + Vector3(side * (0.08 if f == 0 else -0.07) * b.x * ps, 0, 0), Vector3(b.x * (0.14 if f == 0 else 0.1), b.x * 0.28, b.x * 0.14) * ps, id, CLAW)
				fg.rotation = _aim(d3, Vector3.UP)
				fg.mask = 0.0
	var nl := int(k.get("leglets", 0))   # (small legs down a long body, between the ones that step)
	for i in nl:
		var z := lerpf(-b.z * 0.4, b.z * 0.42, (i + 0.5) / nl)
		for side in [-1.0, 1.0]:
			var at := Vector3(side * b.x * 0.3, floor_y * 0.45, z)
			var tip := Vector3(side * b.x * 1.0, floor_y, z + b.x * 0.2 * sin(i * 1.9))
			var lg := _part(kit, "cone:5", body, (at + tip) * 0.5, Vector3(float(k["leg_w"]) * 0.8, (tip - at).length(), float(k["leg_w"]) * 0.8), "body#leglet")
			lg.rotation = _aim((tip - at).normalized(), Vector3.UP)
	if float(k.get("maw", 0.0)) > 0.0:   # (a round mouth open at its front, ringed with teeth)
		var mr := hs * 0.36 * float(k["maw"])
		_part(kit, "ball:10", head, Vector3(0, -hs * 0.02, -hs * 0.5), Vector3(mr * 2.0, mr * 2.0, hs * 0.2), "head#maw", GLOWCAP if float(k.get("glow", 0.0)) > 0.0 else SKIN).mask = 1.0
		for i in 10:
			var a := TAU * i / 10.0
			var out := Vector3(cos(a), sin(a), 0.0)
			var d := (Vector3(0, 0, -1.0) - out * 0.35).normalized()
			var tooth := _part(kit, "cone:5", head, Vector3(0, -hs * 0.02, -hs * 0.52) + out * mr + d * hs * 0.13, Vector3(hs * 0.1, hs * 0.3, hs * 0.1), "head#tooth%d" % (i + 1), HORN)
			tooth.rotation = _aim(d, Vector3.UP)
			tooth.mask = 1.0
	if float(k.get("bubble", 0.0)) > 0.0:   # (a sac under its chin, blown up)
		_part(kit, "ball:10", head, Vector3(0, -hs * 0.36, -hs * 0.22), Vector3(hs * 0.82, hs * 0.6, hs * 0.8) * float(k["bubble"]), "head#bubble", MEMBRANE)
	if float(k.get("lamp", 0.0)) > 0.0:   # (the end of its body lit)
		_part(kit, "ball:10", body, Vector3(0, -b.y * 0.04, b.z * 0.36), Vector3(b.x * 0.62, b.y * 0.56, b.z * 0.36) * float(k["lamp"]), "body#lamp", GLOWCAP).mask = 1.0
	if float(k.get("cerci", 0.0)) > 0.0:   # (two tails behind it, apart)
		for side in [-1.0, 1.0]:
			var d := Vector3(side * 0.4, 0.12, 0.9).normalized()
			var cl := b.z * 0.3 * float(k["cerci"])
			var c := _part(kit, "cone:5", body, Vector3(side * b.x * 0.12, floor_y * 0.3 if grounded else 0.0, b.z * 0.46) + d * cl * 0.5, Vector3(float(k["leg_w"]) * 0.8, cl, float(k["leg_w"]) * 0.8), "body#cercus" + ("L" if side < 0 else "R"))
			c.rotation = _aim(d, Vector3.UP)
	var nq := int(k.get("quills", 0))
	var qs := float(k.get("quill_size", 1.0))
	for i in nq:
		var t := (i + 0.5) / nq
		var h := b.y * (0.75 - 0.4 * t) * qs
		var lean := 0.55 + 0.5 * t
		var q := _part(kit, "blade:4", body, Vector3(sin(i * 2.4) * b.x * 0.07, top - h * 0.12, lerpf(-b.z * 0.36, b.z * 0.34, t)) + Vector3(0, cos(lean), sin(lean)) * h * 0.5, Vector3(h * 0.42, h, b.x * 0.06), "body#quill%d" % (i + 1), PLUME)
		q.rotation = Vector3(sin(i * 2.4) * 0.25, PI * 0.5, lean)
	var mane := float(k.get("mane", 0.0))
	if mane > 0.0:
		var p1 := head.position + Vector3(0, hs * 0.35, hs * 0.3)
		var p0 := Vector3(0, top, -b.z * 0.18)
		for i in 7:
			var t := i / 6.0
			var h := (0.22 + 0.2 * sin(PI * t)) * mane * maxf(b.y, 0.4)
			var lean := 0.9 + 0.3 * t
			var m := _part(kit, "blade:4", body, p1.lerp(p0, t) + Vector3(0, cos(lean), sin(lean)) * h * 0.4, Vector3(h * 0.5, h, b.x * 0.05), "neck#mane%d" % (i + 1), PLUME)
			m.rotation = Vector3(sin(i * 1.9) * 0.3, PI * 0.5, lean)
	var nsh := int(k.get("shrooms", 0))
	for i in nsh:
		var t := (i + 0.5) / nsh
		var x := sin(i * 2.1 + 0.7) * b.x * 0.3
		var z := lerpf(-b.z * 0.3, b.z * 0.34, fposmod(t * 2.0 + 0.13 * i, 1.0))
		var s := b.y * (0.2 + 0.14 * fposmod(i * 0.37, 1.0)) * float(k.get("shroom_size", 1.0))
		var y := top * sqrt(maxf(0.05, 1.0 - pow(x / (b.x * 0.52), 2.0) - pow(z / (b.z * 0.56), 2.0))) - s * 0.15
		var sh := _part(kit, "shroom:6", body, Vector3(x, y, z), Vector3(s, s * 1.5, s), "body#shroom%d" % (i + 1), GLOWCAP if float(k.get("shroom_glow", 0.0)) > 0.0 else CAP)
		sh.rotation = Vector3(z / b.z * 0.9, 0, -x / b.x * 1.6)
	if float(k.get("pack", 0.0)) > 0.0:
		var pk: float = k["pack"]
		_part(kit, "shell:14", body, Vector3(0, b.y * 0.3, b.z * 0.02), Vector3(b.x * 1.12, b.y * 0.62, b.z * 0.46) * pk, "body#pack", PACK).mask = 1.0
		for side in [-1.0, 1.0]:
			var bk := _part(kit, "limb:10:2", body, Vector3(side * b.x * 0.56, b.y * 0.14, b.z * 0.02), Vector3(b.x * 0.5, b.y * 0.34, b.z * 0.26) * pk, "body#pack", PACK)
			bk.mask = 0.0
			bk.rotation.z = -side * 0.12


## A piece: shape `key` hung on `parent` at `at`, `size` big, of `part`, made of `kind` - turned, masked or resized
## after by what it returns. (A piece of no size - a species without one - isn't made.)
## (`kit` and the pieces untyped: Morpheas builds this script on the side, a copy whose classes are its own)
static func _part(kit, key: String, parent: Node3D, at: Vector3, size: Vector3, part := "", kind := COAT) -> Piece:
	var g: int = kit.groups.find(parent)
	if g < 0:
		g = kit.groups.size()
		kit.groups.append(parent)
	if kit.skip or size.x * size.y * size.z == 0.0:
		return kit.dummy
	var p := Piece.new()
	p.g = g
	p.part = part
	p.key = key
	p.position = at
	p.scale = size
	p.kind = kind
	kit.pieces.append(p)
	return p
