class_name TwisterLook
extends RefCounted
## A twister's look (CosmosStorms places and plays it): the funnel from the cloud
## base to the ground - one mesh of three shells (its body, a haze round it, the
## skirt of dust at its foot), a column of unit height whose radius is in units of
## the funnel's own at the ground: the node's scale makes it its size, and
## twister.gdshader bends, boils and streaks it - and what it carries: GPU
## particles (twister_debris.gdshader: dust boiling round its foot, debris flung
## round and up it; each a quad turned to the eye - twister_mote.gdshader).
## Its kinds (KINDS): a twister, a waterspout, a fire whirl, a snow devil, a dust
## devil - one shape, each its own colours and thickness.
## Edited live in Morpheas (Talos): this file is the "Twister" entry's source.
## Its properties (PROPS) change its shape and what it carries; at their defaults
## (the game sets none) it's the twister the game draws.

const FX := preload("res://scripts/world/fx/fx_ec.gd")   # (ECurve cages - switched off: fx_ec.on())
const MOTES := 520              # particles a twister
const TAPER := 1.6              # how much it widens up its height (funnel radii)
const FLARE := 9.0              # how far it flares into the cloud (funnel radii)
const FLARE_SHARP := 5.0        # how late that flare starts (a power of its height)
const FOOT := 0.55              # its radius where it touches the ground (x its own)
const HAZE := 1.35              # the haze shell's size (x the body's)
const SKIRT_W := 4.5            # the dust skirt's reach at the ground (funnel radii)
const SKIRT_H := 3.6            # ... and its height
const SEGMENTS := 40
const RINGS := 56
const SHADER := preload("res://shaders/world/twister.gdshader")
const DEBRIS := preload("res://shaders/world/twister_debris.gdshader")
const MOTE := preload("res://shaders/world/twister_mote.gdshader")

## Each kind's colours (linear: the light on it multiplies them) and thickness: tint (the funnel), dust (its skirt and puffs), debris (the bits it carries),
## density, haze, glow (its own light), its width (x a twister's), dust_share (how many of its motes are dust).
const KINDS := {
	"twister": {"tint": Color(0.42, 0.42, 0.44), "dust": Color(0.48, 0.41, 0.34, 0.5), "debris": Color(0.09, 0.08, 0.07, 0.95),
		"density": 1.0, "haze": 0.32, "glow": Color(0, 0, 0), "glow_k": 0.0, "width": 1.0, "dust_share": 0.42},
	"waterspout": {"tint": Color(0.62, 0.66, 0.7), "dust": Color(0.86, 0.9, 0.94, 0.42), "debris": Color(0.9, 0.93, 0.97, 0.7),
		"density": 0.78, "haze": 0.24, "glow": Color(0, 0, 0), "glow_k": 0.0, "width": 0.7, "dust_share": 0.6},
	"fire whirl": {"tint": Color(0.2, 0.17, 0.15), "dust": Color(0.2, 0.17, 0.16, 0.55), "debris": Color(1.0, 0.5, 0.12, 0.95),
		"density": 0.95, "haze": 0.4, "glow": Color(1.0, 0.36, 0.06), "glow_k": 2.6, "width": 0.85, "dust_share": 0.35},
	"snow devil": {"tint": Color(0.84, 0.88, 0.94), "dust": Color(0.95, 0.97, 1.0, 0.45), "debris": Color(0.97, 0.98, 1.0, 0.85),
		"density": 0.62, "haze": 0.3, "glow": Color(0, 0, 0), "glow_k": 0.0, "width": 0.9, "dust_share": 0.6},
	"dust devil": {"tint": Color(0.6, 0.48, 0.34), "dust": Color(0.66, 0.54, 0.38, 0.5), "debris": Color(0.3, 0.24, 0.17, 0.9),
		"density": 0.6, "haze": 0.38, "glow": Color(0, 0, 0), "glow_k": 0.0, "width": 0.75, "dust_share": 0.6},
}

## What the twister's like (AssetProps): its shape, its motion, its look, what it carries.
const PROPS := [
	["Funnel", [
		["height", 1.0, 0.3, 2.5, "How tall it is, ground to cloud (x its own)."],
		["width", 1.0, 0.3, 3.0, "How wide the funnel is (x its kind's own)."],
		["taper", 1.6, 0.0, 4.0, "How much it widens up its height (funnel radii)."],
		["flare", 9.0, 0.0, 20.0, "How far it flares out into the cloud at its top (funnel radii)."],
		["flare_sharp", 5.0, 2.0, 9.0, "How late that flare starts: low - a wedge all the way up; high - a column that opens only under the cloud."],
		["foot", 0.55, 0.2, 1.5, "Its width where it touches the ground (x its own)."],
		["haze_size", 1.35, 1.05, 2.5, "The haze round the funnel: how much wider than its body."],
		["segments", 40, 12, 64, "How many sides the funnel has round it."],
		["rings", 56, 16, 96, "How many rings up its height: more - smoother bends."],
	]],
	["Dust skirt", [
		["skirt_width", 4.5, 1.5, 9.0, "How far the dust at its foot reaches (funnel radii)."],
		["skirt_height", 3.6, 1.0, 8.0, "How high the dust at its foot stands (funnel radii)."],
		["skirt_density", 0.8, 0.0, 1.5, "How thick the dust at its foot is."],
		["dust_brightness", 1.0, 0.2, 3.0, "How light the dust is (x its kind's own)."],
		["dust_opacity", 1.0, 0.0, 2.0, "How solid the puffs of dust it carries are (x their own)."],
	]],
	["Motion", [
		["strength", 1.0, 0.05, 1.0, "How strong it is: low - a thin rope reaching down; 1 - full grown."],
		["spin_way", 0, ["anticlockwise", "clockwise"], "Which way it turns, seen from above."],
		["turn", 1.0, 0.0, 4.0, "How fast its streaks go round."],
		["bend", 2.4, 0.0, 8.0, "How far it snakes off the straight (funnel radii)."],
		["bends", 4.2, 0.5, 10.0, "How many turns it snakes through along its height."],
		["lean_x", 0.0, -12.0, 12.0, "Its top carried off its foot, sideways (funnel radii)."],
		["lean_z", 0.0, -12.0, 12.0, "Its top carried off its foot, front to back (funnel radii)."],
		["rough", 0.42, 0.0, 1.2, "How ragged and boiling its skin is."],
	]],
	["Look", [
		["density", 1.0, 0.2, 1.6, "How solid the funnel's body is (x its kind's own)."],
		["haze", 1.0, 0.0, 3.0, "How thick the haze round it is (x its kind's own)."],
		["edge", 0.5, 0.1, 1.0, "How soft its outline is: low - a firm edge; high - fading away."],
		["streaks", 1.0, 0.0, 1.5, "How strongly it's streaked the way it spins."],
		["tint_red", 1.0, 0.0, 3.0, "The funnel's colour: its red (x its kind's own)."],
		["tint_green", 1.0, 0.0, 3.0, "The funnel's colour: its green (x its kind's own)."],
		["tint_blue", 1.0, 0.0, 3.0, "The funnel's colour: its blue (x its kind's own)."],
		["brightness", 1.0, 0.2, 3.0, "How light the funnel is (x its kind's own)."],
		["glow", 0.0, 0.0, 4.0, "A fire inside it showing through its streaks (added to its kind's own)."],
	]],
	["Debris", [
		["motes", 1.0, 0.1, 3.0, "How many puffs and bits it carries (x its own)."],
		["dust_share", 1.0, 0.0, 2.0, "How many of them are dust rather than debris (x its kind's own)."],
		["dust_reach", 4.6, 1.5, 9.0, "How far out the dust boils round its foot (funnel radii)."],
		["dust_rise", 3.4, 0.5, 8.0, "How high the dust is carried (funnel radii)."],
		["dust_size", 1.0, 0.3, 3.0, "How big each puff of dust is (x its own)."],
		["debris_reach", 3.2, 1.0, 8.0, "How far out the debris flies (funnel radii)."],
		["debris_rise", 0.34, 0.05, 1.0, "How high up the funnel the debris is carried (of its height)."],
		["debris_size", 1.0, 0.3, 4.0, "How big each bit of debris is (x its own)."],
		["pace", 1.0, 0.1, 4.0, "How fast what it carries goes round and up."],
	]],
]


## The preview / a twister (off the tree): params {kind (KINDS' key), noise (the shared 3D noise), height (m),
## r0 (m: the funnel's radius at the ground), props (its properties' values - AssetProps.values; none: the game's)}.
## The game: build once a twister, then pose() it as it grows, wanders and dies.
static func build(seed: int, params: Dictionary) -> Node3D:
	var P: Dictionary = params.get("props", {})
	var kind := str(params.get("kind", "twister"))
	var K: Dictionary = KINDS.get(kind, KINDS["twister"])
	var noise: Texture3D = params.get("noise") if params.get("noise") != null else Cosmos.noise_ready()
	var root := Node3D.new()
	root.name = "Twister"
	var sd := float(posmod(seed, 1000)) * 0.001
	var tint: Color = K["tint"]
	var br := float(P.get("brightness", 1.0))
	tint = Color(tint.r * float(P.get("tint_red", 1.0)) * br, tint.g * float(P.get("tint_green", 1.0)) * br, tint.b * float(P.get("tint_blue", 1.0)) * br)
	var dust: Color = K["dust"]
	var db := float(P.get("dust_brightness", 1.0))
	dust = Color(dust.r * db, dust.g * db, dust.b * db, clampf(dust.a * float(P.get("dust_opacity", 1.0)), 0.0, 1.0))
	var glow_k := float(K["glow_k"]) + float(P.get("glow", 0.0))
	var glow: Color = K["glow"] if float(K["glow_k"]) > 0.0 else Color(1.0, 0.4, 0.08)
	var spin := -1.0 if int(P.get("spin_way", 0)) == 1 else 1.0
	var k := float(P.get("strength", 1.0))
	var lean := Vector2(float(P.get("lean_x", 0.0)), float(P.get("lean_z", 0.0)))
	# The funnel.
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = 6   # (drawn after the clouds it hangs from: they're behind it)
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("seed", sd)
	m.set_shader_parameter("k", k)
	m.set_shader_parameter("spin", spin)
	m.set_shader_parameter("lean", lean)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("dust", dust)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("glow_k", glow_k)
	m.set_shader_parameter("density", float(K["density"]) * float(P.get("density", 1.0)))
	m.set_shader_parameter("haze_k", float(K["haze"]) * float(P.get("haze", 1.0)))
	for key: Array in [["bend", "bend"], ["bends", "bends"], ["rough", "rough"], ["turn", "turn"], ["streaks", "streaks"], ["edge", "edge"], ["skirt_density", "skirt_k"]]:
		if P.has(key[0]):
			m.set_shader_parameter(key[1], float(P[key[0]]))
	var mi := MeshInstance3D.new()
	mi.name = "Funnel"
	mi.mesh = funnel_mesh(P)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-40, -0.1, -40), Vector3(80, 1.3, 80))   # (bent, flared, leaning: all of it)
	root.add_child(mi)
	# What it carries.
	var pm := ShaderMaterial.new()
	pm.shader = DEBRIS
	pm.set_shader_parameter("seed", sd)
	pm.set_shader_parameter("k", k)
	pm.set_shader_parameter("spin", spin)
	pm.set_shader_parameter("dust", dust)
	pm.set_shader_parameter("debris", K["debris"])
	pm.set_shader_parameter("body", tint)
	pm.set_shader_parameter("dust_share", clampf(float(K["dust_share"]) * float(P.get("dust_share", 1.0)), 0.0, 1.0))
	pm.set_shader_parameter("flicker", 0.6 if glow_k > 0.0 else 0.0)
	for key2 in ["dust_reach", "dust_rise", "dust_size", "debris_reach", "debris_rise", "debris_size", "pace"]:
		if P.has(key2):
			pm.set_shader_parameter(key2, float(P[key2]))
	var mote := ShaderMaterial.new()
	mote.shader = MOTE
	mote.render_priority = 7
	mote.set_shader_parameter("glow_k", glow_k)
	var q: Mesh
	if FX.on():   # (ECurve: the draw pass a card cage of its own - the particles stay particles)
		q = FX.own_card(Vector2(2.0, 2.0))
		(q as ArrayMesh).surface_set_material(0, mote)
	else:
		q = QuadMesh.new()
		(q as QuadMesh).size = Vector2(2.0, 2.0)
		(q as QuadMesh).material = mote
	var gp := GPUParticles3D.new()
	gp.name = "Debris"
	gp.amount = maxi(8, roundi(MOTES * float(P.get("motes", 1.0))))
	gp.lifetime = 30.0
	gp.explosiveness = 1.0   # (all of them at once: each mote's path is the clock's, not its age's)
	gp.process_material = pm
	gp.draw_pass_1 = q
	gp.local_coords = true
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.visibility_aabb = AABB(Vector3(-400, -20, -400), Vector3(800, 700, 800))
	gp.emitting = true
	root.add_child(gp)
	if FX.on():
		root.set_meta("ec_model", FX.model_of(root, "Twister"))
	root.set_meta("mat", m)
	root.set_meta("pm", pm)
	root.set_meta("mote", mote)
	root.set_meta("width", float(K["width"]) * float(P.get("width", 1.0)))
	pose(root, {"height": float(params.get("height", 340.0)) * float(P.get("height", 1.0)), "r0": float(params.get("r0", 16.0)), "k": k, "spin": spin, "lean": lean})
	return root


## A twister (build's) as it is now: `p` {height (m, ground to cloud), r0 (m: the funnel's radius at the ground), k
## (its strength 0..1), spin, lean (Vector2: its top carried off its foot, funnel radii), sun_dir (to the star, the
## world's), sun_col, ambient (the light on it), air (Color: the air's veil - its colour, a: how thick a metre)} - any of them.
static func pose(root: Node3D, p: Dictionary) -> void:
	var m: ShaderMaterial = root.get_meta("mat")
	var pm: ShaderMaterial = root.get_meta("pm")
	var mote: ShaderMaterial = root.get_meta("mote")
	var mi: MeshInstance3D = root.get_node("Funnel")
	if p.has("height") or p.has("r0"):
		var r0 := float(p.get("r0", mi.scale.x)) * (float(root.get_meta("width", 1.0)) if p.has("r0") else 1.0)
		var h := float(p.get("height", mi.scale.y))
		mi.scale = Vector3(r0, h, r0)
		pm.set_shader_parameter("r0", r0)
		pm.set_shader_parameter("height", h)
	for key in ["k", "spin"]:
		if p.has(key):
			m.set_shader_parameter(key, p[key])
			pm.set_shader_parameter(key, p[key])
	if p.has("lean"):
		m.set_shader_parameter("lean", p["lean"])
	if p.has("sun_dir"):
		m.set_shader_parameter("sun_dir", p["sun_dir"])
	for key in ["sun_col", "ambient"]:
		if p.has(key):
			m.set_shader_parameter(key, p[key])
			mote.set_shader_parameter(key, p[key])
	if p.has("air"):
		m.set_shader_parameter("air", p["air"])


static var _mesh: ArrayMesh


## The funnel's mesh (`P`: properties moved - none: the game's, made once and shared): its body, the haze round it,
## the skirt at its foot - unit height, radii in funnel radii; UV (round it, up it), UV2.x: the shell (0, 1, 2).
static func funnel_mesh(P := {}) -> ArrayMesh:
	var own := false
	for key in ["taper", "flare", "flare_sharp", "foot", "haze_size", "segments", "rings", "skirt_width", "skirt_height"]:
		own = own or P.has(key)
	if FX.on():   # (ECurve: each shell one tube cage - fx_ec; the game's shared, a moved one its own)
		return _funnel_ec(P) if own else FX.shared("twister_funnel", func() -> ArrayMesh: return _funnel_ec(P))
	if not own and _mesh != null:
		return _mesh
	var taper := float(P.get("taper", TAPER))
	var flare := float(P.get("flare", FLARE))
	var sharp := float(P.get("flare_sharp", FLARE_SHARP))
	var foot := float(P.get("foot", FOOT))
	var haze := float(P.get("haze_size", HAZE))
	var segs := int(P.get("segments", SEGMENTS))
	var rings := int(P.get("rings", RINGS))
	var sw := float(P.get("skirt_width", SKIRT_W))
	var sh := float(P.get("skirt_height", SKIRT_H))
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	# [shell, rings, segments]
	for shell: Array in [[0, rings, segs], [1, maxi(8, rings * 2 / 3), maxi(8, segs * 4 / 5)], [2, 10, maxi(8, segs * 4 / 5)]]:
		var base := verts.size()
		var nr: int = shell[1]
		var ns: int = shell[2]
		for i in nr + 1:
			var y := float(i) / nr
			var r := 1.0
			var vy := y
			match int(shell[0]):
				0, 1:
					r = (1.0 + taper * y + flare * pow(y, sharp)) * lerpf(foot, 1.0, smoothstep(0.0, 0.08, y))
					if int(shell[0]) == 1:
						r = r * haze + 0.2
				2:
					vy = y * sh
					r = lerpf(sw, 1.3, pow(y, 0.6))
			for j in ns + 1:
				var a := TAU * j / ns
				verts.append(Vector3(cos(a) * r, vy, sin(a) * r))
				uvs.append(Vector2(float(j) / ns, y))
				uv2.append(Vector2(float(shell[0]), 0.0))
		for i in nr:
			for j in ns:
				var a0 := base + i * (ns + 1) + j
				var b0 := a0 + ns + 1
				idx.append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if not own:
		_mesh = mesh
	return mesh


## funnel_mesh as ECurve cages: the same shells, rings and radii, each shell a loop of quads round (open at both ends);
## UV (round it, up it) in each face's corners, UV2.x the shell.
static func _funnel_ec(P: Dictionary) -> ArrayMesh:
	var taper := float(P.get("taper", TAPER))
	var flare := float(P.get("flare", FLARE))
	var sharp := float(P.get("flare_sharp", FLARE_SHARP))
	var foot := float(P.get("foot", FOOT))
	var haze := float(P.get("haze_size", HAZE))
	var segs := int(P.get("segments", SEGMENTS))
	var rings := int(P.get("rings", RINGS))
	var sw := float(P.get("skirt_width", SKIRT_W))
	var sh := float(P.get("skirt_height", SKIRT_H))
	var r := FX.Rec.new("funnel", "fx.glow", 0)
	for shell: Array in [[0, rings, segs], [1, maxi(8, rings * 2 / 3), maxi(8, segs * 4 / 5)], [2, 10, maxi(8, segs * 4 / 5)]]:
		var nr: int = shell[1]
		var ns: int = shell[2]
		var kind: int = shell[0]
		var from := r.face_count()
		FX.grid(r, nr + 1, ns, func(i: int, j: int) -> Vector3:
				var y := float(i) / nr
				var rad := 1.0
				var vy := y
				if kind == 2:
					vy = y * sh
					rad = lerpf(sw, 1.3, pow(y, 0.6))
				else:
					rad = (1.0 + taper * y + flare * pow(y, sharp)) * lerpf(foot, 1.0, smoothstep(0.0, 0.08, y))
					if kind == 1:
						rad = rad * haze + 0.2
				var a := TAU * j / ns
				return Vector3(cos(a) * rad, vy, sin(a) * rad),
			func(i: int, j: int) -> Vector2: return Vector2(float(j) / ns, float(i) / nr), true)
		for q in range(from * 4, r.face_count() * 4):
			r.cu2[q] = Vector2(float(kind), 0.0)
	return r.mesh(["uv", "uv2"])
