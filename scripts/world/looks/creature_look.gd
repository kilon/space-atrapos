class_name CreatureLook
extends RefCounted
## The animals' kit (CosmosCreature builds a species with it - CosmosFauna's table -
## and walks it, swings its legs, flaps its wings): a body, legs on hip pivots, a neck
## and head (glowing eyes, ears, horns, antlers, a crest), a shell or a cap, wings,
## tentacles, a tail - shared unit meshes (a ball, a limb, a cone) scaled, in the
## species' patterned skin (creature.gdshader: c1, c2, pattern, glow).
## (The fox, the mushroom mammoth, the dragonfly and the aeromanta have models of their own.)
## Edited live in Morpheas (Talos): this file is the "Animals' kit" entry's source.
## Its properties (AssetProps, AssetParts): the kit's skin, eyes and stance (PROPS) and each part's own (PARTS - the
## body, the neck, the head, each horn, each leg, the tail: every entity a part of its own, "legs#FL", "horns#L");
## the defaults are the species as the game makes it (the game passes none). prepared() puts a build's values into
## its species (the proportions CosmosCreature reads too), dress() reads the rest (k["look"]).

const SHADER := preload("res://shaders/world/creature.gdshader")
const EYE_GLOW := 2.5
const SEEN := 220.0             # m: a part drawn within this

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
			["body_detail", 14, 6, 32, "Sides round the body's round, a smoother or a cruder shape."],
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
			["neck_detail", 8, 3, 24, "Sides round the neck."],
			["neck_rings", 2, 1, 8, "Rings along the neck's round."],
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
			["leg_detail", 8, 3, 24, "Sides round each leg."],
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
			["tail_detail", 8, 3, 24, "Sides round the tail."],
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

static var _ball: SphereMesh
static var _limb: CapsuleMesh
static var _cone: CylinderMesh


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
static func _lk(k: Dictionary, key: String, def: Variant) -> Variant:
	var l: Variant = k.get("look")
	return (l as Dictionary).get(key, def) if l is Dictionary else def


## The species' skin.
static func material(k: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("c1", k["c1"])
	m.set_shader_parameter("c2", k["c2"])
	m.set_shader_parameter("pattern", int(k["pattern"]))
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	m.set_shader_parameter("glow", float(k.get("glow", 0.0)))
	return m


## The shared unit meshes: [ball, limb, cone] (made once).
static func meshes() -> Array:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = 0.5
		_ball.height = 1.0
		_ball.radial_segments = 14
		_ball.rings = 8
		_limb = CapsuleMesh.new()
		_limb.radius = 0.5
		_limb.height = 2.0
		_limb.radial_segments = 8
		_limb.rings = 2
		_cone = CylinderMesh.new()
		_cone.top_radius = 0.0
		_cone.bottom_radius = 0.5
		_cone.height = 1.0
		_cone.radial_segments = 8
	return [_ball, _limb, _cone]


## A unit mesh with `sides` round (and `rings`): the shared one at its own, else one of its own.
static func _unit(kind: int, sides: int, rings := -1) -> Mesh:
	var ms := meshes()
	var own: Array = [[14, 8], [8, 2], [8, 0]][kind]
	if sides == int(own[0]) and (rings < 0 or rings == int(own[1])):
		return ms[kind]
	var m: PrimitiveMesh = (ms[kind] as PrimitiveMesh).duplicate()
	m.set("radial_segments", sides)
	if kind == 0:
		m.set("rings", maxi(3, int(round(sides * 8.0 / 14.0))))
	elif kind == 1 and rings > 0:
		m.set("rings", rings)
	return m


## A species' parts into its `body` (a node at its hips' height): {legs [[pivot, gait phase]],
## head, tail (or null), wings [[pivot, side]], tentacles [[pivot, angle]]}. Each mesh tagged with its part
## (meta "asset_part"); a prepared species' (Morpheas) also its joints (the body's meta "asset_joints", in the
## space of the node it's built under).
static func dress(body: Node3D, k: Dictionary, mat: Material) -> Dictionary:
	var ms := meshes()
	var ball: Mesh = ms[0]
	var limb: Mesh = ms[1]
	var cone: Mesh = ms[2]
	var lk := func(key: String, def: Variant) -> Variant: return _lk(k, key, def)
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color.BLACK
	eye.emission_enabled = true
	eye.emission = k["eyes"] * EYE_GLOW
	if float(lk.call("eye_glow", 1.0)) != 1.0:
		eye.emission = k["eyes"] * EYE_GLOW * float(lk.call("eye_glow", 1.0))
	var b: Vector3 = k["body"]
	var legs: Array = []
	var wings: Array = []
	var tentacles: Array = []
	var joints: Array = []
	var head: Node3D
	var tail: Node3D = null
	var ll: float = k["leg_len"]
	var bm := _part(mat, _unit(0, int(lk.call("body_detail", 14))), body, Vector3.ZERO, b, "body")
	if float(lk.call("body_lift", 0.0)) != 0.0:
		bm.position.y += b.y * float(lk.call("body_lift", 0.0))
	if float(lk.call("body_tilt", 0.0)) != 0.0:
		bm.rotation.x = deg_to_rad(float(lk.call("body_tilt", 0.0)))
	if k["crest"]:
		_part(mat, cone, body, Vector3(0, b.y * 0.5, 0), Vector3(0.12, b.y * 0.6, b.z * 0.6), "body#crest")
	_body_extras(body, k, mat, b)
	# Legs: pairs along the body (each its own part).
	var pairs: int = int(k["legs"]) / 2
	var lmesh := _unit(1, int(lk.call("leg_detail", 8)))
	var sp := float(lk.call("leg_spacing", 1.0))
	var rake := deg_to_rad(float(lk.call("leg_rake", 0.0)))
	var tilt := deg_to_rad(float(lk.call("leg_angle", 0.0)))
	for i in pairs:
		var z := 0.0 if pairs == 1 else lerpf(-b.z * 0.32 * sp, b.z * 0.32 * sp, float(i) / (pairs - 1))
		if float(lk.call("leg_forward", 0.0)) != 0.0:
			z -= b.z * float(lk.call("leg_forward", 0.0))
		for side in [-1.0, 1.0]:
			var id := "legs#" + _leg_name(pairs, i, side)
			var piv := Node3D.new()
			piv.position = Vector3(side * b.x * 0.38 * float(lk.call("leg_spread", 1.0)), 0.0, z)
			if float(lk.call("hip_height", 0.0)) != 0.0:
				piv.position.y += b.y * float(lk.call("hip_height", 0.0))
			body.add_child(piv)
			var at := Vector3(0, -ll * 0.5 - b.y * 0.1, 0)
			var lm := _part(mat, lmesh, piv, at, Vector3(k["leg_w"], (ll + b.y * 0.3) * 0.5, k["leg_w"]), id)
			if rake != 0.0:   # (sloping from the hip: turned about the pivot)
				lm.rotation.x = rake
				lm.position = Basis.from_euler(Vector3(rake, 0, 0)) * at
			if k.get("splay", false):
				piv.rotation.z = side * 0.75   # (an insect's legs, out to the sides)
			if tilt != 0.0:
				piv.rotation.z += side * tilt
			_leg_extras(piv, k, mat, ll, b, id, Basis.from_euler(Vector3(rake, 0, 0)))
			legs.append([piv, (0.0 if side < 0 else PI) + i * PI * 0.5])
			joints.append(["body", id, piv.position, piv.basis * Vector3.DOWN, Vector3.FORWARD])
	# Neck and head (forward is -z).
	var neck: float = k["neck"]
	var hs: float = k["head"]
	head = Node3D.new()
	head.position = Vector3(0, b.y * 0.25 + neck * 0.7, -b.z * 0.5 - neck * 0.3)
	body.add_child(head)
	var has_neck := neck > 0.15
	if has_neck:
		_neck(body, k, mat, limb, head.position, b, hs, neck, joints)
	var hp := "neck" if has_neck else "body"
	var hdir := (head.position - Vector3(0, b.y * 0.25, -b.z * 0.4)).normalized() if has_neck else Vector3.FORWARD
	joints.append([hp, "head", head.position - hdir * hs * 0.5, hdir, Vector3.UP])
	var hm := _part(mat, _unit(0, int(lk.call("head_detail", 14))), head, Vector3.ZERO, Vector3(hs, hs * 0.85, hs * 1.1), "head")
	if float(lk.call("head_width", 1.0)) != 1.0 or float(lk.call("head_height", 1.0)) != 1.0 or float(lk.call("head_length", 1.0)) != 1.0:
		hm.scale = Vector3(hs * float(lk.call("head_width", 1.0)), hs * 0.85 * float(lk.call("head_height", 1.0)), hs * 1.1 * float(lk.call("head_length", 1.0)))
	if float(k["snout"]) > 0.1:
		var sn := _part(mat, ball, head, Vector3(0, -hs * 0.1, -hs * 0.55), Vector3(hs * 0.6, hs * 0.5, float(k["snout"]) + hs * 0.4), "head")
		if float(lk.call("snout_width", 1.0)) != 1.0 or float(lk.call("snout_height", 1.0)) != 1.0:
			sn.scale = Vector3(hs * 0.6 * float(lk.call("snout_width", 1.0)), hs * 0.5 * float(lk.call("snout_height", 1.0)), sn.scale.z)
		if float(lk.call("snout_drop", 0.0)) != 0.0:
			sn.position.y -= hs * float(lk.call("snout_drop", 0.0))
	for side in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = ball
		e.material_override = eye
		e.position = Vector3(side * hs * 0.3, hs * 0.18, -hs * 0.42)
		e.scale = Vector3.ONE * hs * 0.22
		if float(lk.call("eye_spacing", 1.0)) != 1.0 or float(lk.call("eye_height", 0.0)) != 0.0:
			e.position = Vector3(side * hs * 0.3 * float(lk.call("eye_spacing", 1.0)), hs * (0.18 + float(lk.call("eye_height", 0.0))), -hs * 0.42)
		if float(lk.call("eye_size", 1.0)) != 1.0:
			e.scale = Vector3.ONE * hs * 0.22 * float(lk.call("eye_size", 1.0))
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if hs > 0.0:
			e.set_meta("asset_part", "head#eye" + ("L" if side < 0 else "R"))
		head.add_child(e)
	if float(k.get("ears", 0.0)) > 0.0:
		for side in [-1.0, 1.0]:
			var ear := _part(mat, ball if int(lk.call("ear_type", 0)) == 4 else cone, head, Vector3(side * hs * 0.25, hs * 0.5, hs * 0.15), Vector3(hs * 0.18, float(k["ears"]), hs * 0.1), "head#ear" + ("L" if side < 0 else "R"))
			ear.rotation = Vector3(0.35, 0, -side * 0.25)
	if float(k.get("antlers", 0.0)) > 0.0:
		var a: float = k["antlers"]
		for side in [-1.0, 1.0]:
			var aid := "horns#antler" + ("L" if side < 0 else "R")
			var beam := _part(mat, limb, head, Vector3(side * hs * 0.35, hs * 0.5 + a * 0.35, hs * 0.2), Vector3(0.05, a * 0.4, 0.05), aid)
			beam.rotation = Vector3(0.45, 0, -side * 0.55)
			for t in 3:
				var tine := _part(mat, cone, head, Vector3(side * (hs * 0.35 + a * (0.12 + t * 0.12)), hs * 0.5 + a * (0.3 + t * 0.2), hs * 0.2 + a * 0.1 * t), Vector3(0.06, a * 0.3, 0.06), aid)
				tine.rotation = Vector3(-0.3, 0, -side * 0.2)
			joints.append(["head", aid, head.position + Vector3(side * hs * 0.3, hs * 0.45, hs * 0.2), Vector3(side * 0.5, 1, 0.3).normalized(), Vector3.FORWARD])
	if float(k.get("shell", 0.0)) > 0.0:
		var sh: float = k["shell"]
		_part(mat, ball, body, Vector3(0, b.y * 0.2, 0), Vector3(b.x * 1.18, b.y * (0.6 + 0.5 * sh), b.z * 1.08), "body#shell")
	if float(k.get("cap", 0.0)) > 0.0:
		var cap := MeshInstance3D.new()
		var cm := StandardMaterial3D.new()
		cm.albedo_color = k["c2"]
		cm.roughness = 0.7
		cap.mesh = ball
		cap.material_override = cm
		cap.position = Vector3(0, b.y * 0.55, 0)
		cap.scale = Vector3(b.x * 1.8, 0.35 + b.y * 0.3, b.z * 1.15) * float(k["cap"])
		cap.visibility_range_end = 220.0
		cap.set_meta("asset_part", "body#cap")
		body.add_child(cap)
	if float(k.get("wings", 0.0)) > 0.0:
		var span: float = k["wings"]
		for side in [-1.0, 1.0]:
			var wid := "legs#wing" + ("L" if side < 0 else "R")
			var piv := Node3D.new()
			piv.position = Vector3(side * b.x * 0.35, b.y * 0.2, -b.z * 0.05)
			body.add_child(piv)
			_part(mat, ball, piv, Vector3(side * span * 0.5, 0, 0), Vector3(span, 0.05, b.z * 0.75), wid)
			wings.append([piv, side])
			joints.append(["body", wid, piv.position, Vector3(side, 0, 0), Vector3.UP])
	for i in int(k.get("tentacles", 0)):
		var a := TAU * i / float(k["tentacles"])
		var tid := "legs#tentacle%d" % (i + 1)
		var piv := Node3D.new()
		piv.position = Vector3(cos(a) * b.x * 0.3, -b.y * 0.3, sin(a) * b.z * 0.3)
		body.add_child(piv)
		_part(mat, limb, piv, Vector3(0, -0.6, 0), Vector3(0.05, 0.6, 0.05), tid)
		tentacles.append([piv, a])
		joints.append(["body", tid, piv.position, Vector3.DOWN, Vector3.FORWARD])
	_horns(head, k, mat, cone, ball, hs, joints)
	_head_extras(head, k, mat, ball, cone, hs)
	if float(k["tail"]) > 0.15:
		tail = Node3D.new()
		tail.position = Vector3(0, b.y * 0.1, b.z * 0.5)
		if float(lk.call("tail_height", 0.0)) != 0.0 or float(lk.call("tail_back", 0.0)) != 0.0:
			tail.position += Vector3(0, b.y * float(lk.call("tail_height", 0.0)), b.z * float(lk.call("tail_back", 0.0)))
		body.add_child(tail)
		var dirn := _tail(tail, k, mat, b)
		joints.append(["body", "tail", tail.position, dirn, Vector3.UP])
	if k.has("look"):   # (Morpheas: where its parts meet, in the space it's built in)
		_piece_joints(body, joints)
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
	return {"legs": legs, "head": head, "tail": tail, "wings": wings, "tentacles": tentacles}


## Each separate piece no joint names yet (an eye, an ear, a spine, a claw...) joined to the part whose id begins
## its own ("head#eyeL" on "head", "legs#FLclaw1" on "legs#FL") where it sits, along its own axis.
static func _piece_joints(body: Node3D, joints: Array) -> void:
	var done := {}
	for j: Array in joints:
		done[str(j[1])] = true
	var ids := {"body": true}
	for mi: Node in body.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("asset_part"):
			ids[str(mi.get_meta("asset_part"))] = true
	for mi: Node in body.find_children("*", "MeshInstance3D", true, false):
		var id := str(mi.get_meta("asset_part", ""))
		if id == "" or id == "body" or done.has(id):   # (the body: the root, joined to nothing)
			continue
		var parent := "body"
		for o: String in ids:
			if o != id and id.begins_with(o) and o.length() > parent.length():
				parent = o
		var xf := (mi as Node3D).transform
		var n: Node = mi.get_parent()
		while n != null and n != body:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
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
static func _body_extras(body: Node3D, k: Dictionary, mat: Material, b: Vector3) -> void:
	var ms := meshes()
	var ball: Mesh = ms[0]
	var cone: Mesh = ms[2]
	var v := func(key: String) -> float: return float(_lk(k, key, 0.0))
	if v.call("hump") > 0.0:
		_part(mat, ball, body, Vector3(0, b.y * 0.45, -b.z * 0.1), Vector3(b.x * 0.6, b.y * 0.6, b.z * 0.4) * v.call("hump"), "body")
	if v.call("belly") > 0.0:
		_part(mat, ball, body, Vector3(0, -b.y * 0.3, 0), Vector3(b.x * 0.9, b.y * 0.6, b.z * 0.6) * v.call("belly"), "body")
	if v.call("chest") > 0.0:
		_part(mat, ball, body, Vector3(0, -b.y * 0.05, -b.z * 0.32), Vector3(b.x * 0.95, b.y * 0.9, b.z * 0.4) * v.call("chest"), "body")
	if v.call("rump") > 0.0:
		_part(mat, ball, body, Vector3(0, b.y * 0.05, b.z * 0.32), Vector3(b.x * 1.0, b.y * 0.85, b.z * 0.4) * v.call("rump"), "body")
	if int(_lk(k, "crest_type", 0)) == 3:
		for i in 6:
			var c := _part(mat, cone, body, Vector3(0, b.y * 0.5, lerpf(-b.z * 0.35, b.z * 0.35, i / 5.0)), Vector3(0.08, b.y * 0.35, 0.08), "body#ridge%d" % (i + 1))
			c.rotation.x = 0.3
	var ns := int(_lk(k, "back_spines", 0))
	for i in ns:
		var c := _part(mat, cone, body, Vector3(0, b.y * 0.48, lerpf(-b.z * 0.3, b.z * 0.3, (i + 0.5) / ns)), Vector3(0.05, b.y * 0.3, 0.05), "body#spine%d" % (i + 1))
		c.rotation.x = 0.5
	var np := int(_lk(k, "back_plates", 0))
	for i in np:
		var p := _part(mat, ball, body, Vector3(0, b.y * 0.47, lerpf(-b.z * 0.35, b.z * 0.35, (i + 0.5) / np)), Vector3(b.x * 0.7, b.y * 0.12, b.z * 0.9 / np), "body#plate%d" % (i + 1))
		p.rotation.x = 0.15
	if v.call("mane") > 0.0:
		for i in 9:
			var a := PI * (0.1 + 0.8 * i / 8.0)
			var c := _part(mat, cone, body, Vector3(cos(a) * b.x * 0.45, sin(a) * b.y * 0.45, -b.z * 0.3), Vector3(0.06, b.y * 0.4 * v.call("mane"), 0.06), "body#mane")
			c.rotation = Vector3(-0.4, 0, a - PI * 0.5)


## The neck: a limb from the body up to the head, shaped by its own (pieces, sides, folds, a dewlap, a mane...).
static func _neck(body: Node3D, k: Dictionary, mat: Material, limb: Mesh, hpos: Vector3, b: Vector3, hs: float, neck: float, joints: Array) -> void:
	var v := func(key: String, def: float) -> float: return float(_lk(k, key, def))
	var ms := meshes()
	var mesh := _unit(1, int(_lk(k, "neck_detail", 8)), int(_lk(k, "neck_rings", 2)))
	var at := (hpos + Vector3(0, 0, -b.z * 0.35)) * 0.5
	var size := Vector3(hs * 0.45, neck * 0.45 + 0.1, hs * 0.45)
	var thick: float = v.call("neck_thickness", 1.0)
	if thick != 1.0 or v.call("neck_flat", 1.0) != 1.0:
		size = Vector3(size.x * thick, size.y, size.z * thick * v.call("neck_flat", 1.0))
	if v.call("neck_lift", 0.0) != 0.0:
		at.y += b.y * v.call("neck_lift", 0.0)
	var rot := Vector3(-0.5, 0, 0)
	if v.call("neck_angle", 0.0) != 0.0 or v.call("neck_roll", 0.0) != 0.0:
		rot = Vector3(-0.5 - deg_to_rad(v.call("neck_angle", 0.0)), 0, deg_to_rad(v.call("neck_roll", 0.0)))
	var axis := Basis.from_euler(rot) * Vector3.UP
	var segs := int(_lk(k, "neck_segments", 1))
	if segs <= 1:
		var n := _part(mat, mesh, body, at, size, "neck")
		n.rotation.x = -0.5
		if rot != Vector3(-0.5, 0, 0):
			n.rotation = rot
	else:
		for i in segs:
			var n := _part(mat, mesh, body, at + axis * size.y * ((i + 0.5) * 2.0 / segs - 1.0), Vector3(size.x, size.y / segs * 1.15, size.z), "neck")
			n.rotation = rot
	joints.append(["body", "neck", at - axis * size.y, axis, Vector3.FORWARD])
	var ball: Mesh = ms[0]
	var cone: Mesh = ms[2]
	var nf := int(_lk(k, "neck_folds", 0))
	for i in nf:
		var f := _part(mat, ball, body, at + axis * size.y * ((i + 0.5) * 2.0 / nf - 1.0) * 0.8, Vector3(size.x * 2.3, 0.06, size.z * 2.3), "neck")
		f.rotation = rot
	if v.call("dewlap", 0.0) > 0.0:
		_part(mat, ball, body, at + Vector3(0, -size.y * 0.3, -size.z * 0.8), Vector3(size.x * 0.9, size.y * 1.2, size.z * 0.6) * v.call("dewlap", 0.0), "neck")
	if v.call("neck_mane", 0.0) > 0.0:
		for i in 5:
			var c := _part(mat, cone, body, at + axis * size.y * (i / 2.0 - 1.0) * 0.8 + Vector3(0, 0, size.z * 0.9), Vector3(0.05, 0.3 * v.call("neck_mane", 0.0), 0.05), "neck#mane")
			c.rotation.x = 1.0
	if v.call("neck_bulge", 0.0) > 0.0:
		var g := _part(mat, ball, body, at, Vector3(size.x * 2.0, size.y * 1.2, size.z * 2.0) * (0.6 + 0.6 * v.call("neck_bulge", 0.0)), "neck")
		g.rotation = rot
	if v.call("collar", 0.0) > 0.0:
		_part(mat, ball, body, at - axis * size.y * 0.9, Vector3(size.x * 2.6, size.y * 0.6, size.z * 2.6) * (0.6 + 0.6 * v.call("collar", 0.0)), "neck")
	var nsp := int(_lk(k, "neck_spines", 0))
	for i in nsp:
		var c := _part(mat, cone, body, at + axis * size.y * ((i + 0.5) * 2.0 / nsp - 1.0) + Vector3(0, 0, size.z * 0.9), Vector3(0.04, 0.2, 0.04), "neck#spine%d" % (i + 1))
		c.rotation.x = 1.2


## The horns (each its own part): their count, length, thickness, lean, pieces and curl, rings and knobs.
static func _horns(head: Node3D, k: Dictionary, mat: Material, cone: Mesh, ball: Mesh, hs: float, joints: Array) -> void:
	var v := func(key: String, def: float) -> float: return float(_lk(k, key, def))
	var mesh := _unit(2, int(_lk(k, "horn_detail", 8)))
	var segs := int(_lk(k, "horn_segments", 1))
	var curl := deg_to_rad(v.call("horn_curl", 0.0))
	for h in int(k["horns"]):
		var side := -1.0 if h % 2 == 0 else 1.0
		var row := h / 2
		var id := "horns#" + ("L" if side < 0 else "R") + ("" if row == 0 else str(row + 1))
		var at := Vector3(side * hs * 0.3 * v.call("horn_apart", 1.0), hs * 0.55, 0)
		if v.call("horn_root", 0.0) != 0.0 or row > 0:
			at += Vector3(0, hs * v.call("horn_root", 0.0), hs * 0.35 * row)
		var size := Vector3(hs * 0.18 * v.call("horn_thickness", 1.0), hs * 0.9 * v.call("horn_length", 1.0), hs * 0.18 * v.call("horn_thickness", 1.0) * v.call("horn_flat", 1.0))
		var rot := Vector3(deg_to_rad(v.call("horn_rake", 0.0)), deg_to_rad(v.call("horn_twist", 0.0)), -side * 0.4 * v.call("horn_spread", 1.0))
		var tip := at
		var dir := Vector3.UP
		if segs <= 1 and curl == 0.0:
			var horn := _part(mat, mesh, head, at, size, id)
			horn.rotation.z = -side * 0.4 * v.call("horn_spread", 1.0)
			if rot.x != 0.0 or rot.y != 0.0:
				horn.rotation = rot
			dir = horn.basis.orthonormalized() * Vector3.UP
			tip = at + dir * size.y * 0.5
			joints.append(["head", id, head.position + at - dir * size.y * 0.5, dir, Vector3.FORWARD])
		else:   # (in pieces, each turned further back by the curl: a curving horn)
			var piece := size.y / segs
			var p := at - (Basis.from_euler(rot) * Vector3.UP) * size.y * 0.5
			joints.append(["head", id, head.position + p, Basis.from_euler(rot) * Vector3.UP, Vector3.FORWARD])
			for j in segs:
				var r := rot + Vector3(-curl * (j + 0.5), 0, 0)
				dir = Basis.from_euler(r) * Vector3.UP
				var w := lerpf(1.0, 0.35, float(j) / segs)
				var c := _part(mat, mesh, head, p + dir * piece * 0.5, Vector3(size.x * w, piece * 1.3, size.z * w), id)
				c.rotation = r
				p += dir * piece
			tip = p
		var base := tip - dir * size.y
		for i in int(_lk(k, "horn_rings", 0)):
			var rg := _part(mat, ball, head, base.lerp(tip, 0.15 + 0.12 * i), Vector3(size.x * 0.95, 0.03, size.z * 0.95), id)
			rg.rotation = rot
		if v.call("horn_knob", 0.0) > 0.0:
			_part(mat, ball, head, tip, Vector3.ONE * hs * 0.2 * v.call("horn_knob", 0.0), id)


## The head's own extras (none at their defaults): a nose, a heavy jaw, a beard, a brow, cheeks.
static func _head_extras(head: Node3D, k: Dictionary, mat: Material, ball: Mesh, cone: Mesh, hs: float) -> void:
	var v := func(key: String) -> float: return float(_lk(k, key, 0.0))
	var sn := float(k["snout"])
	if v.call("nose") > 0.0:
		_part(mat, ball, head, Vector3(0, -hs * 0.05, -hs * 0.6 - sn), Vector3(hs * 0.35, hs * 0.25, hs * 0.2) * (0.5 + v.call("nose")), "head")
	if v.call("jaw") > 0.0:
		_part(mat, ball, head, Vector3(0, -hs * 0.35, -hs * 0.35), Vector3(hs * 0.7, hs * 0.35, hs * 0.5 + sn * 0.8) * (0.6 + 0.5 * v.call("jaw")), "head")
	if v.call("beard") > 0.0:
		var bd := _part(mat, cone, head, Vector3(0, -hs * 0.55, -hs * 0.3), Vector3(hs * 0.25, hs * 0.6 * v.call("beard"), hs * 0.2), "head#beard")
		bd.rotation.x = PI
	if v.call("brow") > 0.0:
		_part(mat, ball, head, Vector3(0, hs * 0.3, -hs * 0.35), Vector3(hs * 0.8, hs * 0.18, hs * 0.3) * (0.6 + 0.6 * v.call("brow")), "head")
	if v.call("cheeks") > 0.0:
		for side in [-1.0, 1.0]:
			_part(mat, ball, head, Vector3(side * hs * 0.38, -hs * 0.1, -hs * 0.15), Vector3.ONE * hs * 0.4 * (0.5 + 0.5 * v.call("cheeks")), "head#cheek" + ("L" if side < 0 else "R"))


## The tail into its node (a cone from its root, or pieces drooping in turn) and its extras; its direction out.
static func _tail(tail: Node3D, k: Dictionary, mat: Material, b: Vector3) -> Vector3:
	var v := func(key: String, def: float) -> float: return float(_lk(k, key, def))
	var ms := meshes()
	var mesh := _unit(2, int(_lk(k, "tail_detail", 8)))
	var tl := float(k["tail"])
	var size := Vector3(b.x * 0.35, tl, b.x * 0.35)
	if v.call("tail_thickness", 1.0) != 1.0 or v.call("tail_flat", 1.0) != 1.0:
		size = Vector3(b.x * 0.35 * v.call("tail_thickness", 1.0), tl, b.x * 0.35 * v.call("tail_thickness", 1.0) * v.call("tail_flat", 1.0))
	var rot := Vector3(PI * 0.5 + 0.3, 0, 0)
	if v.call("tail_angle", 0.0) != 0.0 or v.call("tail_bend", 0.0) != 0.0:
		rot = Vector3(PI * 0.5 + 0.3 + deg_to_rad(v.call("tail_angle", 0.0)), 0, deg_to_rad(v.call("tail_bend", 0.0)))
	var segs := int(_lk(k, "tail_segments", 1))
	var droop := deg_to_rad(v.call("tail_droop", 0.0))
	var dir := Basis.from_euler(rot) * Vector3.UP
	var tip: Vector3
	if segs <= 1 and droop == 0.0:
		var t := _part(mat, mesh, tail, Vector3(0, 0, tl * 0.5), size, "tail")
		t.rotation.x = PI * 0.5 + 0.3
		if rot != Vector3(PI * 0.5 + 0.3, 0, 0):
			t.rotation = rot
		tip = Vector3(0, 0, tl * 0.5) + dir * tl * 0.5
	else:   # (in pieces, each drooping further)
		var piece := tl / segs
		var p := Vector3(0, 0, tl * 0.5) - dir * tl * 0.5
		for j in segs:
			var r := rot + Vector3(droop * (j + 0.5), 0, 0)
			var d := Basis.from_euler(r) * Vector3.UP
			var w := lerpf(1.0, 0.4, float(j) / segs)
			var c := _part(mat, mesh, tail, p + d * piece * 0.5, Vector3(size.x * w, piece * 1.4, size.z * w), "tail")
			c.rotation = r
			p += d * piece
		tip = p
	var ball: Mesh = ms[0]
	var cone: Mesh = ms[2]
	if v.call("tail_tuft", 0.0) > 0.0:
		_part(mat, ball, tail, tip, Vector3(size.x * 1.2, size.x * 1.2, tl * 0.35) * (0.5 + v.call("tail_tuft", 0.0)), "tail")
	if v.call("tail_club", 0.0) > 0.0:
		_part(mat, ball, tail, tip, Vector3.ONE * size.x * 2.5 * (0.5 + v.call("tail_club", 0.0)), "tail")
	if v.call("tail_fin", 0.0) > 0.0:
		var fn := _part(mat, ball, tail, Vector3(0, 0, tl * 0.5) + Vector3(0, size.x * 0.4, 0), Vector3(0.04, size.x * 2.0, tl * 0.9) * v.call("tail_fin", 0.0), "tail#fin")
		fn.rotation.x = rot.x - PI * 0.5
	var ns := int(_lk(k, "tail_spikes", 0))
	for i in ns:
		var c := _part(mat, cone, tail, (tip - dir * tl).lerp(tip, (i + 0.5) / ns) + Vector3(0, size.x * 0.3, 0), Vector3(0.04, size.x * 1.2, 0.04), "tail#spike%d" % (i + 1))
		c.rotation.x = -0.3
	if v.call("tail_root", 0.0) > 0.0:
		_part(mat, ball, tail, tip - dir * tl, Vector3.ONE * size.x * 1.8 * (0.5 + v.call("tail_root", 0.0)), "tail")
	return dir


## Each leg's extras: a thigh, a knee, its foot (hooves, paws, claws).
static func _leg_extras(piv: Node3D, k: Dictionary, mat: Material, ll: float, b: Vector3, id: String, rb: Basis) -> void:
	var ms := meshes()
	var ball: Mesh = ms[0]
	var cone: Mesh = ms[2]
	var w := float(k["leg_w"])
	var foot := rb * Vector3(0, -ll - b.y * 0.1, 0)
	if float(_lk(k, "thighs", 0.0)) > 0.0:
		_part(mat, ball, piv, rb * Vector3(0, -ll * 0.15, 0), Vector3(w * 2.2, ll * 0.45, w * 2.2) * (0.5 + float(_lk(k, "thighs", 0.0))), id)
	if float(_lk(k, "knees", 0.0)) > 0.0:
		_part(mat, ball, piv, rb * Vector3(0, -ll * 0.5, 0), Vector3.ONE * w * 1.6 * (0.6 + float(_lk(k, "knees", 0.0))), id)
	match int(_lk(k, "feet", 0)):
		1:
			_part(mat, ms[1], piv, foot + Vector3(0, w * 0.3, 0), Vector3(w * 1.3, w * 0.4, w * 1.3), id + "foot")
		2:
			_part(mat, ball, piv, foot + Vector3(0, w * 0.2, -w * 0.4), Vector3(w * 1.8, w * 0.9, w * 2.4), id + "foot")
		3:
			for c in 3:
				var cl := _part(mat, cone, piv, foot + Vector3((c - 1) * w * 0.5, w * 0.2, -w * 0.9), Vector3(w * 0.3, w * 1.4, w * 0.3), id + "claw%d" % (c + 1))
				cl.rotation.x = -1.2


static func _part(mat: Material, mesh: Mesh, parent: Node3D, at: Vector3, size: Vector3, part := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.scale = size
	mi.visibility_range_end = SEEN
	if size.length() < 0.5:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if part != "" and size.x * size.y * size.z != 0.0:   # (a piece of no size - a species without one - isn't a part)
		mi.set_meta("asset_part", part)
	parent.add_child(mi)
	return mi
