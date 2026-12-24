class_name WeatherLook
extends RefCounted
## The weather's look round you (CosmosWeatherFx plays it): rain, snow, ash and the
## rain's splashes as GPU particles in a box over the camera, and a storm's bolt of
## lightning (a jagged ribbon turned to the eye, a branch or two off it).
## Edited live in Morpheas (Talos): this file is the "Weather" entry's source
## (build: a kind falling, or a bolt). Its properties (PROPS) change what falls -
## how much, where, how fast, how big, what colour; at their defaults (the game sets
## none) each kind is as it always was.

const FX := preload("res://scripts/world/fx/fx_ec.gd")   # (ECurve cages)
const BOX := 26.0               # m round the camera: where it falls
const KINDS := ["rain", "snow", "ash", "splash", "hail", "hop"]
const LOOK := 3                 # (what falls made again in a running game when this moves on: WeatherFx)
const RAIN := preload("res://shaders/world/rain.gdshader")
const SPLASH := preload("res://shaders/world/rain_splash.gdshader")
const HOP := preload("res://shaders/world/hail_hop.gdshader")
const VEIL := preload("res://shaders/world/rain_veil.gdshader")

## What the weather's like (AssetProps): every kind's own values, moved.
const PROPS := [
	["Amount and life", [
		["amount", 1.0, 0.1, 3.0, "How much falls: the drops or flakes at once (x the kind's own)."],
		["lifetime", 1.0, 0.2, 4.0, "How long each lives (x its own): how far it falls before it's gone."],
		["preprocess", 1.0, 0.0, 3.0, "How long it has already been falling when it starts (x its own): the air full at once."],
		["burstiness", 0.0, 0.0, 1.0, "Falling in gusts (towards 1) rather than evenly."],
		["randomness", 0.0, 0.0, 1.0, "How uneven the falling is in time."],
		["lifetime_random", 0.0, 0.0, 1.0, "How much shorter some live than others."],
	]],
	["Area", [
		["area_width", 1.0, 0.2, 3.0, "The area it falls in, across (x its own)."],
		["area_depth", 1.0, 0.2, 3.0, "The area it falls in, front to back (x its own)."],
		["area_height", 1.0, 0.2, 4.0, "The area's height it starts in (x its own)."],
		["fall_height", 8.0, 0.0, 40.0, "How high over you it starts (m)."],
		["area_shape", 0, ["the kind's own box", "a ball", "a ring"], "Where it starts: a box over you, a ball round you, or a ring round you."],
	]],
	["Motion", [
		["speed", 1.0, 0.0, 4.0, "How fast it falls at first (x its own)."],
		["speed_spread", 1.0, 0.0, 3.0, "How different their speeds are (x its own)."],
		["gravity", 1.0, 0.0, 4.0, "How hard it's pulled down (x its own)."],
		["wind_x", 0.0, -20.0, 20.0, "A wind blowing it sideways (m/s each second)."],
		["wind_z", 0.0, -20.0, 20.0, "A wind blowing it towards or away from you (m/s each second)."],
		["spread", 0.0, 0.0, 90.0, "Degrees added to how far from straight down it starts off."],
		["turbulence", 0.0, 0.0, 4.0, "Gusts tossing it about as it falls (added to its own)."],
		["drag", 0.0, 0.0, 20.0, "Air slowing it down (m/s each second)."],
		["swirl", 0.0, 0.0, 10.0, "A whirl round you: it circles as it falls."],
		["alignment", 0, ["the kind's own", "along its fall", "facing you"], "Each drop or flake turned along its fall, or facing you."],
	]],
	["Look", [
		["size", 1.0, 0.2, 4.0, "Each drop's or flake's size (x its own)."],
		["size_spread", 0.0, 0.0, 2.0, "Some bigger than others (added to its own largest)."],
		["streak_length", 1.0, 0.2, 4.0, "A drop's streak, or a flake, longer (x its own)."],
		["streak_width", 1.0, 0.2, 6.0, "A drop's streak, or a flake, wider (x its own)."],
		["spin", 0.0, 0.0, 360.0, "Tumbling as it falls (degrees a second, either way)."],
		["tumble", 0.0, 0.0, 180.0, "Turned every which way to start with (degrees either way)."],
	]],
	["Colour", [
		["tint_red", 1.0, 0.0, 2.0, "Its colour's red (x its own)."],
		["tint_green", 1.0, 0.0, 2.0, "Its colour's green (x its own)."],
		["tint_blue", 1.0, 0.0, 2.0, "Its colour's blue (x its own)."],
		["opacity", 1.0, 0.0, 3.0, "How solid it looks (x its own)."],
		["brightness", 1.0, 0.0, 4.0, "How bright (x its own colour)."],
		["glow", 0.0, 0.0, 4.0, "A glow of its own (embers, glowing rain): how bright."],
		["near_fade", 1.0, 0.0, 4.0, "How far from your eye it fades away (x its own: rain's 0.8 to 4 m)."],
		["fade_out", 0, ["the kind's own", "fades out", "shrinks away"], "How each ends: as the kind does, fading out, or shrinking away."],
		["in_fog", 0, ["clear of the fog (its own)", "in the fog"], "Whether the fog veils it too."],
		["shading", 0, ["unlit (its own)", "lit"], "Lit by the sun and the lamps, or its own colour always."],
	]],
]


## `v`'s properties that aren't at their defaults ({} - none: the kind as it is).
static func moved(v: Dictionary) -> Dictionary:
	var out := {}
	for c: Array in PROPS:
		for d: Array in c[1]:
			if v.has(d[0]) and v[d[0]] != d[1]:
				out[d[0]] = v[d[0]]
	return out


## Property `k`'s value in `m` (moved()) or its default.
static func val(m: Dictionary, k: String) -> Variant:
	if m.has(k):
		return m[k]
	for c: Array in PROPS:
		for d: Array in c[1]:
			if d[0] == k:
				return d[1]
	return null


## The preview / a kind's look (any thread, off the tree): params {kind: one of KINDS or "lightning"}.
static func build(seed: int, params: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Weather"
	var kind := str(params.get("kind", "rain"))
	var m := moved(params)
	if kind == "lightning":
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var mi := MeshInstance3D.new()
		mi.name = "Bolt"
		mi.mesh = bolt_mesh(Vector3(0, 60, 0), Vector3(8, 0, 0), Vector3(0, 20, 80), rng, m)
		mi.material_override = bolt_mat() if m.is_empty() else _bolt_mat_of(m)
		root.add_child(mi)
		return root
	var gp := make_particles(kind, m)
	gp.position = Vector3(0, float(val(m, "fall_height")), 0)
	gp.emitting = true
	root.add_child(gp)
	return root


static var _mats := {}


## The particles of `kind` ("rain", "snow", "ash"): a box of them over the camera (`m`: properties moved - moved()).
static func make_particles(kind: String, m := {}) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = kind.capitalize()
	gp.set_meta("look", LOOK)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 3.0
	var q: Mesh = QuadMesh.new()
	match kind:
		"rain":
			gp.amount = 13000
			gp.lifetime = 1.0
			pm.emission_box_extents = Vector3(BOX * 0.7, 1.0, BOX * 0.7)   # (close round you: beyond, the rain's veil has it)
			pm.initial_velocity_min = 14.0
			pm.initial_velocity_max = 18.0
			pm.gravity = Vector3(0, -22, 0)
			pm.particle_flag_align_y = true   # (its Y along its fall: a streak the way it falls)
			q = rain_mesh()
		"hail":   # (stones of ice, coming down hard)
			gp.amount = 2600
			gp.lifetime = 0.95
			gp.preprocess = 0.95
			pm.emission_box_extents = Vector3(BOX * 0.7, 1.0, BOX * 0.7)
			pm.initial_velocity_min = 17.0
			pm.initial_velocity_max = 22.0
			pm.gravity = Vector3(0, -22, 0)
			pm.scale_min = 0.5
			pm.scale_max = 1.5
			(q as QuadMesh).size = Vector2(0.026, 0.026)
		"hop":   # (a stone hopping once off the ground where it lands)
			gp.amount = 900
			gp.lifetime = 0.42
			pm.emission_box_extents = Vector3(11.0, 0.02, 11.0)
			pm.direction = Vector3(0, 1, 0)
			pm.spread = 32.0
			pm.initial_velocity_min = 1.0
			pm.initial_velocity_max = 2.4
			pm.gravity = Vector3(0, -9.8, 0)
			pm.scale_min = 0.5
			pm.scale_max = 1.4
			(q as QuadMesh).size = Vector2(0.032, 0.032)
		"snow":
			gp.amount = 22000
			gp.lifetime = 9.0
			gp.preprocess = 9.0   # (the air full of it at once, not a front coming down)
			pm.emission_box_extents = Vector3(BOX * 0.55, 7.0, BOX * 0.55)   # (all round you, not just overhead: slow flakes don't fall far - and near: the fog has the rest)
			pm.initial_velocity_min = 0.8
			pm.initial_velocity_max = 1.6
			pm.gravity = Vector3(0, -1.2, 0)
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 1.2
			pm.turbulence_noise_scale = 4.0
			pm.turbulence_influence_min = 0.05
			pm.turbulence_influence_max = 0.15
			pm.scale_min = 0.35   # (flakes small and large, tumbling as they drift)
			pm.scale_max = 1.6
			pm.angle_min = -180.0
			pm.angle_max = 180.0
			pm.angular_velocity_min = -90.0
			pm.angular_velocity_max = 90.0
			(q as QuadMesh).size = Vector2(0.045, 0.045)
		"splash":   # (a drop's splash on the ground: a ring running out and a crown of droplets - rain_splash.gdshader)
			gp.amount = 2600
			gp.lifetime = 0.34
			pm.emission_box_extents = Vector3(13.0, 0.01, 13.0)
			pm.spread = 0.0
			pm.initial_velocity_min = 0.0
			pm.initial_velocity_max = 0.0
			pm.gravity = Vector3.ZERO
			pm.scale_min = 0.45
			pm.scale_max = 1.25
			q = splash_mesh()
		_:   # (ash: grey flakes drifting down, embers among them)
			gp.amount = 4000
			gp.lifetime = 9.0
			gp.preprocess = 9.0
			pm.emission_box_extents = Vector3(BOX, 9.0, BOX)
			pm.initial_velocity_min = 0.4
			pm.initial_velocity_max = 1.0
			pm.gravity = Vector3(0, -0.8, 0)
			pm.turbulence_enabled = true
			pm.turbulence_noise_strength = 0.8
			pm.turbulence_noise_scale = 3.0
			pm.scale_min = 0.5
			pm.scale_max = 1.6
			(q as QuadMesh).size = Vector2(0.08, 0.08)
	if kind == "rain" and not m.is_empty():
		q = _rain_mesh_of(m)   # (its own: the shared streak keeps the game's material)
	elif q is QuadMesh and (m.has("streak_length") or m.has("streak_width")):
		(q as QuadMesh).size *= Vector2(float(val(m, "streak_width")), float(val(m, "streak_length")))
	if q is QuadMesh:   # (ECurve: the draw pass a card cage of its own - the particles stay particles)
		q = FX.own_card((q as QuadMesh).size)
	var mat := particle_mat(kind) if m.is_empty() else _mat_of(kind, m)
	if q is PrimitiveMesh:
		(q as PrimitiveMesh).material = mat
	else:
		(q as ArrayMesh).surface_set_material(0, mat)
	gp.process_material = pm
	gp.draw_pass_1 = q
	gp.local_coords = false
	gp.visibility_aabb = AABB(Vector3(-BOX - 10, -40, -BOX - 10), Vector3(BOX * 2 + 20, 60, BOX * 2 + 20))
	if kind == "rain":
		gp.preprocess = 1.0
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.emitting = false
	if not m.is_empty():
		_moved_onto(gp, pm, m)
	return gp


## The properties moved (`m`) onto particles `gp` made as their kind's.
static func _moved_onto(gp: GPUParticles3D, pm: ParticleProcessMaterial, m: Dictionary) -> void:
	var f := func(k: String) -> float: return float(val(m, k))
	gp.amount = maxi(1, roundi(gp.amount * f.call("amount")))
	gp.lifetime = maxf(0.02, gp.lifetime * f.call("lifetime"))
	gp.preprocess *= f.call("preprocess")
	gp.explosiveness = f.call("burstiness")
	gp.randomness = f.call("randomness")
	pm.lifetime_randomness = f.call("lifetime_random")
	var ext: Vector3 = pm.emission_box_extents * Vector3(f.call("area_width"), f.call("area_height"), f.call("area_depth"))
	pm.emission_box_extents = ext
	match int(val(m, "area_shape")):
		1:
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = maxf(ext.x, ext.z)
		2:
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			pm.emission_ring_axis = Vector3.UP
			pm.emission_ring_radius = maxf(ext.x, ext.z)
			pm.emission_ring_inner_radius = maxf(ext.x, ext.z) * 0.6
			pm.emission_ring_height = ext.y * 2.0
	var mid: float = (pm.initial_velocity_min + pm.initial_velocity_max) * 0.5 * f.call("speed")
	var half: float = (pm.initial_velocity_max - pm.initial_velocity_min) * 0.5 * f.call("speed") * f.call("speed_spread")
	pm.initial_velocity_min = maxf(0.0, mid - half)
	pm.initial_velocity_max = mid + half
	pm.gravity = pm.gravity * f.call("gravity") + Vector3(f.call("wind_x"), 0, f.call("wind_z"))
	pm.spread = minf(180.0, pm.spread + f.call("spread"))
	if f.call("turbulence") > 0.0:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength += f.call("turbulence")
		pm.turbulence_influence_max = maxf(pm.turbulence_influence_max, 0.1)
	pm.damping_min += f.call("drag")
	pm.damping_max += f.call("drag")
	pm.tangential_accel_min += f.call("swirl")
	pm.tangential_accel_max += f.call("swirl")
	match int(val(m, "alignment")):
		1:
			pm.particle_flag_align_y = true
		2:
			pm.particle_flag_align_y = false
	pm.scale_min *= f.call("size")
	pm.scale_max = pm.scale_max * f.call("size") + f.call("size_spread")
	pm.angular_velocity_min -= f.call("spin")
	pm.angular_velocity_max += f.call("spin")
	pm.angle_min -= f.call("tumble")
	pm.angle_max += f.call("tumble")
	match int(val(m, "fade_out")):
		1:
			var ramp := GradientTexture1D.new()
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 1))
			g.set_color(1, Color(1, 1, 1, 0))
			ramp.gradient = g
			pm.color_ramp = ramp
		2:
			var sc := CurveTexture.new()
			var cv := Curve.new()
			cv.add_point(Vector2(0, 1.0))
			cv.add_point(Vector2(1, 0.0))
			sc.curve = cv
			pm.scale_curve = sc


## Kind `kind`'s material with the properties moved (`m`): its own, copied and changed (the shared one untouched).
static func _mat_of(kind: String, m: Dictionary) -> Material:
	var own := particle_mat(kind).duplicate() as Material
	if own is ShaderMaterial:   # (the rain, its splashes)
		var sm := own as ShaderMaterial
		sm.set_shader_parameter("tint", Color(0.9 * float(val(m, "tint_red")), 0.95 * float(val(m, "tint_green")), float(val(m, "tint_blue"))))
		for k: Array in [["opacity", "opacity"], ["bright", "brightness"], ["glow", "glow"], ["near", "near_fade"]]:
			sm.set_shader_parameter(k[0], float(val(m, k[1])))
		return sm
	var mat := own as StandardMaterial3D
	var c := mat.albedo_color
	var b := float(val(m, "brightness"))
	mat.albedo_color = Color(c.r * float(val(m, "tint_red")) * b, c.g * float(val(m, "tint_green")) * b, c.b * float(val(m, "tint_blue")) * b,
		clampf(c.a * float(val(m, "opacity")), 0.0, 1.0))
	if float(val(m, "glow")) > 0.0:   # (unlit: its colour past white glows - lit: its own light)
		var g := 1.0 + float(val(m, "glow"))
		mat.albedo_color = Color(mat.albedo_color.r * g, mat.albedo_color.g * g, mat.albedo_color.b * g, mat.albedo_color.a)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = float(val(m, "glow"))
	if m.has("near_fade"):
		mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		mat.distance_fade_min_distance = 0.8 * float(val(m, "near_fade"))
		mat.distance_fade_max_distance = 4.0 * float(val(m, "near_fade"))
	if int(val(m, "in_fog")) == 1:
		mat.disable_fog = false
	if int(val(m, "shading")) == 1:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return mat


## A raindrop's streak with the properties moved (`m`): longer, wider.
static func _rain_mesh_of(m: Dictionary) -> ArrayMesh:
	return FX.strips([Vector3(0.0045 * float(val(m, "streak_width")), 0, 0)], 0.45 * float(val(m, "streak_length")))


## The bolt's material with the properties moved (`m`): its colour, its glow.
static func _bolt_mat_of(m: Dictionary) -> StandardMaterial3D:
	var mat: StandardMaterial3D = bolt_mat().duplicate()
	var tint := Color(float(val(m, "tint_red")), float(val(m, "tint_green")), float(val(m, "tint_blue"))) * float(val(m, "brightness"))
	mat.albedo_color *= tint
	mat.emission *= tint
	mat.emission_energy_multiplier *= 1.0 + float(val(m, "glow"))
	return mat


## What falls is drawn after the clouds (1..3) and the air (0): they look at the depth, where a drop leaves nothing - drawn
## before them it's painted over wherever the sky's behind it.
const FALL_PRIORITY := 5


static func particle_mat(kind: String) -> Material:
	var key := "%s %d" % [kind, LOOK]
	if _mats.has(key):
		return _mats[key]
	if kind in ["rain", "splash", "hop"]:
		var sm := ShaderMaterial.new()
		sm.shader = {"rain": RAIN, "splash": SPLASH, "hop": HOP}[kind]
		if kind == "hop":
			sm.set_shader_parameter("stone_tex", _stone())
		if kind != "rain":   # (level till the game gives them the ground - rain_floor.gd; Morpheas: as it is)
			sm.set_shader_parameter("floor_tex", _level())
		sm.render_priority = FALL_PRIORITY
		_mats[key] = sm
		return sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	m.render_priority = FALL_PRIORITY
	m.disable_fog = true   # (within metres of you: not lost in the veil they make - a blizzard's flakes white against its whiteout)
	match kind:
		"snow":
			m.albedo_color = Color(0.86, 0.9, 0.97, 0.8)
			m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # (a flake right by your eye: gone, not a ball across the view)
			m.distance_fade_min_distance = 0.4
			m.distance_fade_max_distance = 1.6
			m.albedo_texture = _dot()
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		"hail":
			m.albedo_color = Color(0.93, 0.96, 1.0, 0.95)
			m.albedo_texture = _stone()
			m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # (none right by your eye)
			m.distance_fade_min_distance = 0.6
			m.distance_fade_max_distance = 2.0
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_:
			m.albedo_color = Color(0.32, 0.3, 0.28, 0.85)
			m.albedo_texture = _dot()
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mats[key] = m
	return m


## A level floor for the splashes' map (rain_floor.gdshaderinc).
static func _level() -> ImageTexture:
	return FX.shared("rain_level", func() -> ImageTexture: return ImageTexture.create_from_image(Image.create(32, 32, false, Image.FORMAT_RF)))


## A raindrop's strip (0.9 m; its particle turns its Y along its fall, rain.gdshader turns it to the eye and gives it the
## width and the length it's seen at).
static func rain_mesh() -> ArrayMesh:
	return FX.shared("rain_strip", func() -> ArrayMesh: return FX.strips([Vector3(0.0045, 0, 0)], 0.45))


## A splash's two cards, 18 cm: one flat on the ground (UV2.x 0), one standing in its middle (1) - rain_splash.gdshader's.
static func splash_mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var e := 0.09
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-e, 0, -e), Vector3(e, 0, -e), Vector3(e, 0, e), Vector3(-e, 0, e),
		Vector3(-e, 0, 0), Vector3(e, 0, 0), Vector3(e, e * 2.0, 0), Vector3(-e, e * 2.0, 0)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var u2 := PackedVector2Array()
	for i in 8:
		u2.append(Vector2(0.0 if i < 4 else 1.0, 0))
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


const VEIL_R := [20.0, 36.0, 65.0]   # m: the rings the rain further off is drawn on

## The rain further off: rings round you (rain_veil.gdshader), as wide as they're high.
static func rain_veil(noise: Texture3D) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 48
	for k in range(VEIL_R.size() - 1, -1, -1):   # (the far one first: drawn from the back)
		var r: float = VEIL_R[k]
		for i in N:
			for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u := float(i + int(c[0])) / N
				st.set_uv(Vector2(u, c[1]))
				st.add_vertex(Vector3(cos(u * TAU) * r, r * (1.3 if c[1] == 1 else -0.5), sin(u * TAU) * r))
	var mi := MeshInstance3D.new()
	mi.name = "RainVeil"
	mi.set_meta("look", LOOK)
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = VEIL
	m.render_priority = FALL_PRIORITY - 1
	m.set_shader_parameter("noise_tex", noise)
	mi.material_override = m
	return mi


static var _dot_tex: Texture2D


## A soft round flake.
static func _dot() -> Texture2D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 32
		t.height = 32
		_dot_tex = t
	return _dot_tex


static var _stone_tex: Texture2D


## A hailstone: round and solid, greyer at its rim.
static func _stone() -> Texture2D:
	if _stone_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 0.85, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.9, 0.93, 0.97, 1), Color(0.6, 0.66, 0.74, 1), Color(0.6, 0.66, 0.74, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 32
		t.height = 32
		_stone_tex = t
	return _stone_tex


## The mist round you (WeatherAir moves it): a flat box of Godot's fog, its banks and heights mist.gdshader's.
static func mist_volume(noise: Texture3D) -> FogVolume:
	var v := FogVolume.new()
	v.name = "Mist"
	v.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	v.size = Vector3(230, 26, 230)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world/mist.gdshader")
	m.set_shader_parameter("noise_tex", noise)
	v.material = m
	return v


## The rainbow round you (WeatherAir): a ball 700 m off, what's nearer standing before it.
static func rainbow() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Rainbow"
	var s := SphereMesh.new()
	s.radius = 700.0
	s.height = 1400.0
	s.radial_segments = 48
	s.rings = 24
	mi.mesh = s
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world/rainbow.gdshader")
	m.render_priority = 5   # (after the clouds: it stands in the rain before them)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 700.0
	return mi


static var _bolt_mat: StandardMaterial3D


static func bolt_mat() -> StandardMaterial3D:
	if _bolt_mat == null:
		_bolt_mat = StandardMaterial3D.new()
		_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bolt_mat.albedo_color = Color(0.85, 0.9, 1.0)
		_bolt_mat.emission_enabled = true
		_bolt_mat.emission = Color(0.7, 0.8, 1.0)
		_bolt_mat.emission_energy_multiplier = 6.0
		_bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _bolt_mat


## A bolt from `top` to `bottom` (global): a jagged ribbon turned to the eye, a branch or two off it (`m`: the
## properties moved - wider with the streaks, more jagged with the turbulence).
static func bolt_mesh(top: Vector3, bottom: Vector3, eye: Vector3, rng: RandomNumberGenerator, m := {}) -> ArrayMesh:
	var st: RefCounted = FX.Rec.new("bolt", "fx.glow", 0)   # (each line one ribbon cage)
	var wk := float(val(m, "streak_width")) * float(val(m, "size"))
	var jk := 1.0 + float(val(m, "turbulence")) * 0.25
	_bolt_line(st, top, bottom, eye, rng, 18, 3.5 * wk if m.has("streak_width") or m.has("size") else 3.5, 0.32 * jk if m.has("turbulence") else 0.32)
	for b in rng.randi_range(1, 3):
		var a := top.lerp(bottom, rng.randf_range(0.2, 0.6))
		var off := (bottom - top).length() * 0.35
		var end := a + (bottom - top).normalized() * off + Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized() * off * 0.6
		_bolt_line(st, a, end, eye, rng, 8, 1.6 * wk if m.has("streak_width") or m.has("size") else 1.6, 0.4 * jk if m.has("turbulence") else 0.4)
	return st.call("mesh", [])


static func _bolt_line(st: RefCounted, a: Vector3, b: Vector3, eye: Vector3, rng: RandomNumberGenerator, n: int, w: float, jag: float) -> void:
	var pts: Array = [a]
	var seg := (b - a) / n
	var L := seg.length()
	for i in range(1, n):
		pts.append(a + seg * i + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * L * jag)
	pts.append(b)
	FX.eye_ribbon(st, pts, eye, func(i: int) -> float: return w * (1.0 - 0.5 * float(mini(i, n - 1)) / n))
