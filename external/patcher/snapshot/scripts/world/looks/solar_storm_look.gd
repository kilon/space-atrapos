class_name SolarStormLook
extends RefCounted
## A solar storm's look on a world without air (CosmosStorms plays it): the sky
## (solar_sky.gdshader on a shell round the camera: the horizon glowing towards
## the star, curtains of light, the star's glare, flecks of the stream crossing
## the black), the stream itself round you (GPU particles: thin bright streaks
## flying from the star's side), glints where it strikes the ground at your feet
## (GPU particles), and the static on your eyes (solar_static.gdshader on a quad
## over the whole view: grain, pixels struck bright, particles' tracks).
## Edited live in Morpheas (Talos): this file is the "Solar storm" entry's source.
## Its properties (PROPS) change each part; at their defaults (the game sets none)
## it's the storm the game draws.

const BOX := 24.0               # m round the camera: where the stream flies
const SKY_R := 4000.0           # m: the sky shell's radius (nearer things hide it)
const STREAM := 900             # streaks at once
const GLINTS := 420             # glints at once
const STREAM_SPEED := 120.0     # m/s
const SKY := preload("res://shaders/world/solar_sky.gdshader")
const STATIC := preload("res://shaders/world/solar_static.gdshader")
const FX := preload("res://scripts/world/fx/fx_ec.gd")   # (ECurve cages - switched off: fx_ec.on())

const PROPS := [
	["Sky", [
		["sky_strength", 1.0, 0.0, 3.0, "The whole sky's light (x its own)."],
		["glow", 1.0, 0.0, 4.0, "The glow along the horizon (x its own)."],
		["glow_height", 0.16, 0.03, 0.8, "How high the horizon's glow stands."],
		["curtains", 1.0, 0.0, 4.0, "The curtains of light rising from the horizon (x their own)."],
		["curtain_count", 2.4, 0.5, 8.0, "How many curtains stand round the horizon."],
		["curtain_speed", 1.0, 0.0, 6.0, "How fast the curtains waver."],
		["curtain_height", 0.42, 0.1, 1.2, "How high the curtains reach."],
		["flecks", 1.0, 0.0, 4.0, "The flecks of the stream racing across the sky (x their own)."],
		["fleck_lanes", 110.0, 20.0, 300.0, "How many lanes of flecks fan out from the star."],
		["fleck_speed", 1.0, 0.0, 5.0, "How fast the flecks race outward."],
		["fleck_length", 0.1, 0.02, 0.5, "How long each fleck is."],
		["corona", 1.0, 0.0, 4.0, "The star's swollen glare (x its own)."],
		["sky_flicker", 0.3, 0.0, 1.0, "How much the sky's light wavers."],
	]],
	["Colour", [
		["low_hue", 0.0, -0.5, 0.5, "The glow's colour at the horizon, turned round the colour wheel."],
		["high_hue", 0.0, -0.5, 0.5, "The curtains' colour high up, turned round the colour wheel."],
		["sky_saturation", 1.0, 0.0, 1.6, "How vivid the sky's colours are (x their own)."],
		["fleck_brightness", 1.0, 0.0, 4.0, "How bright the flecks in the sky are."],
	]],
	["Stream", [
		["stream_amount", 1.0, 0.05, 3.0, "How many streaks fly round you (x their own)."],
		["stream_speed", 1.0, 0.1, 4.0, "How fast they fly (x their own)."],
		["stream_spread", 4.0, 0.0, 40.0, "How far from one line they fly (degrees)."],
		["stream_life", 1.0, 0.2, 4.0, "How long each lives (x its own): how far it flies."],
		["stream_length", 1.0, 0.2, 5.0, "How long each streak is (x its own)."],
		["stream_width", 1.0, 0.2, 6.0, "How wide each streak is (x its own)."],
		["stream_box", 1.0, 0.3, 3.0, "The space round you they fill (x its own)."],
		["stream_brightness", 1.0, 0.0, 4.0, "How bright the streaks are (x their own)."],
		["stream_opacity", 1.0, 0.0, 3.0, "How solid the streaks are (x their own)."],
		["stream_turbulence", 0.0, 0.0, 4.0, "Gusts in the stream tossing the streaks about."],
	]],
	["Glints", [
		["glint_amount", 1.0, 0.05, 3.0, "How many glints flash on the ground round you (x their own)."],
		["glint_size", 1.0, 0.2, 5.0, "How big each glint is (x its own)."],
		["glint_life", 1.0, 0.2, 5.0, "How long each glint lasts (x its own)."],
		["glint_area", 1.0, 0.2, 3.0, "How far round you the glints flash (x their own)."],
		["glint_brightness", 1.0, 0.0, 4.0, "How bright the glints are (x their own)."],
	]],
	["Static", [
		["static_strength", 1.0, 0.0, 3.0, "The static on your eyes (x its own)."],
		["grain", 1.0, 0.0, 4.0, "The fine grain over the picture."],
		["speckles", 1.0, 0.0, 6.0, "The single pixels struck bright."],
		["tracks", 1.0, 0.0, 6.0, "The short bright tracks of particles crossing your eyes."],
		["track_length", 0.34, 0.05, 0.5, "How long those tracks are."],
		["bands", 1.0, 0.0, 6.0, "The band of interference rolling down the picture."],
		["grain_size", 2.0, 1.0, 6.0, "How coarse the grain is (pixels)."],
		["static_rate", 24.0, 6.0, 60.0, "How many times a second the static changes."],
	]],
]


## The preview / the storm (off the tree): params {noise (the shared 3D noise), screen (the static over the whole view -
## the game's; off: a panel, Morpheas's), props (its properties' values - AssetProps.values; none: the game's)}.
## The game: build once, then pose() it every frame.
static func build(_seed: int, params: Dictionary) -> Node3D:
	var P: Dictionary = params.get("props", {})
	var noise: Texture3D = params.get("noise") if params.get("noise") != null else Cosmos.noise_ready()
	var root := Node3D.new()
	root.name = "SolarStorm"
	# The sky.
	var sm := ShaderMaterial.new()
	sm.shader = SKY
	sm.render_priority = 8
	sm.set_shader_parameter("noise_tex", noise)
	var sat := float(P.get("sky_saturation", 1.0))
	sm.set_shader_parameter("col_low", _hue(Color(0.22, 0.85, 0.66), float(P.get("low_hue", 0.0)), sat))
	sm.set_shader_parameter("col_high", _hue(Color(0.55, 0.32, 0.95), float(P.get("high_hue", 0.0)), sat))
	sm.set_shader_parameter("col_streak", Color(0.8, 0.92, 1.0) * float(P.get("fleck_brightness", 1.0)))
	for key: Array in [["glow", "glow_k"], ["glow_height", "glow_height"], ["curtains", "curtain_k"], ["curtain_count", "curtain_scale"],
			["curtain_speed", "curtain_speed"], ["curtain_height", "curtain_height"], ["flecks", "streak_k"], ["fleck_lanes", "streak_count"],
			["fleck_speed", "streak_speed"], ["fleck_length", "streak_len"], ["corona", "corona_k"], ["sky_flicker", "flicker"]]:
		if P.has(key[0]):
			sm.set_shader_parameter(key[1], float(P[key[0]]))
	var sky := MeshInstance3D.new()
	sky.name = "Sky"
	sky.mesh = CosmosPlanet.unit_sphere(64, 32)
	sky.material_override = sm
	sky.scale = Vector3.ONE * SKY_R
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.extra_cull_margin = SKY_R
	root.add_child(sky)
	# The stream round you: streaks flying down the emitter's -Y (pose turns it from the star).
	var gp := GPUParticles3D.new()
	gp.name = "Stream"
	var pm := ParticleProcessMaterial.new()
	var box := BOX * float(P.get("stream_box", 1.0))
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(box, 2.0, box)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = float(P.get("stream_spread", 4.0))
	var sp := STREAM_SPEED * float(P.get("stream_speed", 1.0))
	pm.initial_velocity_min = sp * 0.75
	pm.initial_velocity_max = sp * 1.25
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	if float(P.get("stream_turbulence", 0.0)) > 0.0:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = float(P["stream_turbulence"])
	gp.amount = maxi(4, roundi(STREAM * float(P.get("stream_amount", 1.0))))
	gp.lifetime = 0.4 * float(P.get("stream_life", 1.0))
	gp.preprocess = gp.lifetime
	gp.process_material = pm
	gp.draw_pass_1 = _streak_mesh(float(P.get("stream_length", 1.0)), float(P.get("stream_width", 1.0)),
		_glow_mat(Color(0.7, 0.9, 1.0, clampf(0.5 * float(P.get("stream_opacity", 1.0)), 0.0, 1.0)), float(P.get("stream_brightness", 1.0)), false))
	gp.local_coords = false
	gp.visibility_aabb = AABB(Vector3(-box - 20, -90, -box - 20), Vector3(box * 2 + 40, 120, box * 2 + 40))
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.emitting = true
	root.add_child(gp)
	# The glints on the ground round your feet.
	var gl := GPUParticles3D.new()
	gl.name = "Glints"
	var gm := ParticleProcessMaterial.new()
	var area := 16.0 * float(P.get("glint_area", 1.0))
	gm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	gm.emission_box_extents = Vector3(area, 0.04, area)
	gm.direction = Vector3(0, 1, 0)
	gm.spread = 60.0
	gm.initial_velocity_min = 0.0
	gm.initial_velocity_max = 0.5
	gm.gravity = Vector3.ZERO
	gm.scale_min = 0.4
	gm.scale_max = 1.3
	var ramp := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	ramp.gradient = g
	gm.color_ramp = ramp
	gl.amount = maxi(4, roundi(GLINTS * float(P.get("glint_amount", 1.0))))
	gl.lifetime = 0.16 * float(P.get("glint_life", 1.0))
	gl.process_material = gm
	var gsize := Vector2(0.05, 0.05) * float(P.get("glint_size", 1.0))
	var gmat := _glow_mat(Color(0.75, 1.0, 0.92, 0.9), float(P.get("glint_brightness", 1.0)), true)
	if FX.on():   # (ECurve: the draw pass a card cage of its own - the particles stay particles)
		var gq := FX.own_card(gsize, "fx.glow")
		gq.surface_set_material(0, gmat)
		gl.draw_pass_1 = gq
	else:
		var q := QuadMesh.new()
		q.size = gsize
		q.material = gmat
		gl.draw_pass_1 = q
	gl.local_coords = true   # (they stay where they flashed on the ground - the world under you moves in the system's frame)
	gl.visibility_aabb = AABB(Vector3(-area - 4, -3, -area - 4), Vector3(area * 2 + 8, 6, area * 2 + 8))
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gl.emitting = true
	root.add_child(gl)
	# The static on your eyes.
	var tm := ShaderMaterial.new()
	tm.shader = STATIC
	tm.render_priority = 20
	var screen := bool(params.get("screen", false))
	tm.set_shader_parameter("screen", screen)
	for key2: Array in [["grain", "grain"], ["speckles", "speckles"], ["tracks", "tracks"], ["track_length", "track_len"], ["bands", "bands"],
			["grain_size", "size"], ["static_rate", "rate"]]:
		if P.has(key2[0]):
			tm.set_shader_parameter(key2[1], float(P[key2[0]]))
	var st := MeshInstance3D.new()
	st.name = "Static"
	if FX.on():
		st.mesh = FX.card(Vector2(2.0, 2.0), "fx.glow")
	else:
		var sq := QuadMesh.new()
		sq.size = Vector2(2.0, 2.0)
		st.mesh = sq
	st.material_override = tm
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if screen:
		st.extra_cull_margin = 16000.0   # (over the whole view wherever its node is)
	else:
		st.position = Vector3(0, 6.0, -14.0)
		st.scale = Vector3(8.0, 4.5, 1.0)
	root.add_child(st)
	root.set_meta("sky", sm)
	root.set_meta("static", tm)
	root.set_meta("sky_k", float(P.get("sky_strength", 1.0)))
	root.set_meta("static_k", float(P.get("static_strength", 1.0)))
	pose(root, {"k": 1.0, "on_eyes": 1.0})
	if FX.on():
		root.set_meta("ec_model", FX.model_of(root, "Solar storm"))
	return root


## The storm (build's) as it is now: `p` {k (its strength here 0..1), on_eyes (the static: how hard it's hitting you),
## sun_dir (to the star, the world's), up (where you stand), eye (the camera's place, the world's), feet (the ground
## under you, the world's - none: no glints), stream (whether its streaks fly round you)} - any of them.
static func pose(root: Node3D, p: Dictionary) -> void:
	var sm: ShaderMaterial = root.get_meta("sky")
	var tm: ShaderMaterial = root.get_meta("static")
	var sky: MeshInstance3D = root.get_node("Sky")
	var gp: GPUParticles3D = root.get_node("Stream")
	var gl: GPUParticles3D = root.get_node("Glints")
	var st: MeshInstance3D = root.get_node("Static")
	if p.has("k"):
		var k := float(p["k"])
		sm.set_shader_parameter("k", k * float(root.get_meta("sky_k", 1.0)))
		sky.visible = k > 0.003
		gp.amount_ratio = clampf(k, 0.02, 1.0)
		gl.amount_ratio = clampf(k, 0.02, 1.0)
	if p.has("on_eyes"):
		var e := float(p["on_eyes"]) * float(root.get_meta("static_k", 1.0))
		tm.set_shader_parameter("k", e)
		st.visible = e > 0.003
	var up: Vector3 = p.get("up", Vector3.UP)
	if p.has("sun_dir"):
		sm.set_shader_parameter("sun_dir", p["sun_dir"])
		sm.set_shader_parameter("up_dir", up)
	if p.has("eye"):
		var eye: Vector3 = p["eye"]
		sky.global_position = eye
		if bool(tm.get_shader_parameter("screen")):
			st.global_position = eye
		if p.has("sun_dir"):   # (the stream: from the star's side, down its own -Y, through where you are)
			var y: Vector3 = p["sun_dir"]
			var x := y.cross(up if absf(y.dot(up)) < 0.95 else Vector3.RIGHT).normalized()
			gp.global_transform = Transform3D(Basis(x, y, x.cross(y)), eye + y * 20.0)
	var on: bool = p.get("stream", true)
	gp.emitting = on and sky.visible
	gp.visible = on and sky.visible
	if p.has("feet"):
		var f := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		gl.global_transform = Transform3D(Basis(f, up, f.cross(up)), p["feet"])
	gl.emitting = on and sky.visible and p.has("feet")
	gl.visible = gl.emitting


static func _hue(c: Color, turn: float, sat: float) -> Color:
	return Color.from_hsv(fposmod(c.h + turn, 1.0), clampf(c.s * sat, 0.0, 1.0), c.v)


## A streak: two thin strips crossed along Y (the way it flies - align_y).
static func _streak_mesh(len_k: float, width_k: float, mat: Material) -> ArrayMesh:
	if FX.on():   # (ECurve: the two strips one cage - fx_ec.strips)
		var em := FX.strips([Vector3(0.012 * width_k, 0, 0), Vector3(0, 0, 0.012 * width_k)], 0.8 * len_k)
		em.surface_set_material(0, mat)
		return em
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.012 * width_k
	var h := 0.8 * len_k
	for ax in [Vector3(w, 0, 0), Vector3(0, 0, w)]:
		st.add_vertex(-ax + Vector3(0, -h, 0))
		st.add_vertex(ax + Vector3(0, -h, 0))
		st.add_vertex(ax + Vector3(0, h, 0))
		st.add_vertex(-ax + Vector3(0, -h, 0))
		st.add_vertex(ax + Vector3(0, h, 0))
		st.add_vertex(-ax + Vector3(0, h, 0))
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m


## A light of its own, added to what's behind it (a streak; `dot`: a glint, turned to the eye).
static func _glow_mat(col: Color, bright: float, dot: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col.r * bright, col.g * bright, col.b * bright, col.a)
	if dot:
		m.albedo_texture = WeatherLook._dot()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	else:
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = 0.6
		m.distance_fade_max_distance = 3.0
	return m
