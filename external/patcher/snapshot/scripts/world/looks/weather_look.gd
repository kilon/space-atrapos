class_name WeatherLook
extends RefCounted
## The weather's look round you (CosmosWeatherFx plays it): rain, snow, ash and the
## rain's splashes as GPU particles in a box over the camera, and a storm's bolt of
## lightning (a jagged ribbon turned to the eye, a branch or two off it).
## Edited live in Morpheas (Talos): this file is the "Weather" entry's source
## (build: a kind falling, or a bolt).

const BOX := 26.0               # m round the camera: where it falls
const KINDS := ["rain", "snow", "ash", "splash"]


## The preview / a kind's look (any thread, off the tree): params {kind: one of KINDS or "lightning"}.
static func build(seed: int, params: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Weather"
	var kind := str(params.get("kind", "rain"))
	if kind == "lightning":
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var mi := MeshInstance3D.new()
		mi.name = "Bolt"
		mi.mesh = bolt_mesh(Vector3(0, 60, 0), Vector3(8, 0, 0), Vector3(0, 20, 80), rng)
		mi.material_override = bolt_mat()
		root.add_child(mi)
		return root
	var gp := make_particles(kind)
	gp.position = Vector3(0, 8, 0)
	gp.emitting = true
	root.add_child(gp)
	return root


static var _mats := {}


## The particles of `kind` ("rain", "snow", "ash"): a box of them over the camera.
static func make_particles(kind: String) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = kind.capitalize()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 3.0
	var q: Mesh = QuadMesh.new()
	match kind:
		"rain":
			gp.amount = 11000
			gp.lifetime = 1.0
			pm.emission_box_extents = Vector3(BOX, 1.0, BOX)
			pm.initial_velocity_min = 14.0
			pm.initial_velocity_max = 18.0
			pm.gravity = Vector3(0, -22, 0)
			pm.particle_flag_align_y = true   # (its Y along its fall: a streak the way it falls)
			q = rain_mesh()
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
			(q as QuadMesh).size = Vector2(0.14, 0.14)
		"splash":   # (a drop's splash on the ground: a flick of spray up and out, gone in a blink)
			gp.amount = 1600
			gp.lifetime = 0.22
			pm.emission_box_extents = Vector3(16.0, 0.02, 16.0)
			pm.direction = Vector3(0, 1, 0)
			pm.spread = 55.0
			pm.initial_velocity_min = 0.6
			pm.initial_velocity_max = 1.6
			pm.gravity = Vector3(0, -9.8, 0)
			pm.scale_min = 0.4
			pm.scale_max = 1.2
			var sc := CurveTexture.new()
			var cv := Curve.new()
			cv.add_point(Vector2(0, 0.3))
			cv.add_point(Vector2(1, 1.0))
			sc.curve = cv
			pm.scale_curve = sc
			var ramp := GradientTexture1D.new()
			var g := Gradient.new()
			g.set_color(0, Color(1, 1, 1, 0.8))
			g.set_color(1, Color(1, 1, 1, 0.0))
			ramp.gradient = g
			pm.color_ramp = ramp
			q = QuadMesh.new()
			(q as QuadMesh).size = Vector2(0.028, 0.028)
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
	if q is PrimitiveMesh:
		(q as PrimitiveMesh).material = particle_mat(kind)
	else:
		(q as ArrayMesh).surface_set_material(0, particle_mat(kind))
	gp.process_material = pm
	gp.draw_pass_1 = q
	gp.local_coords = false
	gp.visibility_aabb = AABB(Vector3(-BOX - 10, -40, -BOX - 10), Vector3(BOX * 2 + 20, 60, BOX * 2 + 20))
	if kind == "rain":
		gp.preprocess = 1.0
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.emitting = false
	return gp


static func particle_mat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	m.disable_fog = true   # (within metres of you: not lost in the veil they make - a blizzard's flakes white against its whiteout)
	match kind:
		"rain":
			m.albedo_color = Color(0.82, 0.86, 0.93, 0.28)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED   # (two crossed strips: seen from every side)
			m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # (a drop right by your eye: gone, not a white pole across the view)
			m.distance_fade_min_distance = 0.8
			m.distance_fade_max_distance = 4.0
		"snow":
			m.albedo_color = Color(0.97, 0.98, 1.0, 0.9)
			m.albedo_texture = _dot()
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		"splash":
			m.albedo_color = Color(0.85, 0.9, 0.97, 0.4)
			m.albedo_texture = _dot()
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_:
			m.albedo_color = Color(0.32, 0.3, 0.28, 0.85)
			m.albedo_texture = _dot()
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mats[kind] = m
	return m


static var _rain_mesh: ArrayMesh


## A raindrop's streak: two thin strips crossed along Y (0.9 m), no billboard - turned the way it falls (align_y).
static func rain_mesh() -> ArrayMesh:
	if _rain_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var w := 0.008
		var h := 0.5
		for ax in [Vector3(w, 0, 0), Vector3(0, 0, w)]:
			st.add_vertex(-ax + Vector3(0, -h, 0))
			st.add_vertex(ax + Vector3(0, -h, 0))
			st.add_vertex(ax + Vector3(0, h, 0))
			st.add_vertex(-ax + Vector3(0, -h, 0))
			st.add_vertex(ax + Vector3(0, h, 0))
			st.add_vertex(-ax + Vector3(0, h, 0))
		_rain_mesh = st.commit()
	return _rain_mesh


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


## A bolt from `top` to `bottom` (global): a jagged ribbon turned to the eye, a branch or two off it.
static func bolt_mesh(top: Vector3, bottom: Vector3, eye: Vector3, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bolt_line(st, top, bottom, eye, rng, 18, 3.5, 0.32)
	for b in rng.randi_range(1, 3):
		var a := top.lerp(bottom, rng.randf_range(0.2, 0.6))
		var off := (bottom - top).length() * 0.35
		var end := a + (bottom - top).normalized() * off + Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized() * off * 0.6
		_bolt_line(st, a, end, eye, rng, 8, 1.6, 0.4)
	return st.commit()


static func _bolt_line(st: SurfaceTool, a: Vector3, b: Vector3, eye: Vector3, rng: RandomNumberGenerator, n: int, w: float, jag: float) -> void:
	var pts: Array = [a]
	var seg := (b - a) / n
	var L := seg.length()
	for i in range(1, n):
		pts.append(a + seg * i + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * L * jag)
	pts.append(b)
	for i in n:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var side := (p1 - p0).cross(eye - p0).normalized() * w * (1.0 - 0.5 * float(i) / n)
		st.add_vertex(p0 - side)
		st.add_vertex(p0 + side)
		st.add_vertex(p1 + side)
		st.add_vertex(p0 - side)
		st.add_vertex(p1 + side)
		st.add_vertex(p1 - side)
