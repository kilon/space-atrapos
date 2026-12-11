extends RefCounted
## The Animation editor's control models MOVING as the game does (2026-12-11, animation-control track G): the stand-ins of
## ambient_town / ambient_nature (a lamp's flame, a hover vehicle, a patch of sea, a cloud, fronds), fx_rain / fx_snow, fish_school
## (a school, a ray, an eel and a jelly - the game's own meshes and underwater_life.gdshader), radar_turn, glowworms (the cavern's
## own meshes and glowworm.gdshader) and arachne_web (the web's own mesh and arachne.gdshader) built by `stand_in` and moved each
## frame by `animate` from the control values at the playhead (the editor calls it every frame while one of these is shown).
## The clocks are the model's own (meta "pm_t"); a pace control's integral lives in meta "pm_s". Only the editor runs this.
## No class_name: load by path. Static functions only.

const GWL := "res://scripts/world/looks/glowworm_look.gd"
const ARL := "res://scripts/world/looks/arachne_look.gd"
const ULK := "res://scripts/world/looks/underwater_look.gd"
const BOB_SHOW := 12.0       # the hover vehicle's real bob is 3 cm: drawn this many times larger
const LIVE := ["ambient_town", "ambient_nature", "fx_rain", "fx_snow", "fish_school", "radar_turn", "glowworms", "arachne_web", "fx_thrust", "fx_thrust_boots"]
const TOWN_VEHICLE := 0.3    # the vehicle's size in the preview

const SEA_SHADER := "shader_type spatial;\nuniform float amp = 1.0;\nuniform float t = 0.0;\nuniform vec3 shallow : source_color = vec3(0.15, 0.45, 0.65);\nuniform vec3 deep : source_color = vec3(0.05, 0.1, 0.35);\nvarying float v_h;\nvoid vertex() {\n\tfloat h = sin(VERTEX.x * 1.7 + t * 0.9) * 0.5 + sin(VERTEX.z * 2.3 - t * 0.7) * 0.35 + sin((VERTEX.x + VERTEX.z) * 3.1 + t * 1.3) * 0.15;\n\tfloat dx = cos(VERTEX.x * 1.7 + t * 0.9) * 0.5 * 1.7 + cos((VERTEX.x + VERTEX.z) * 3.1 + t * 1.3) * 0.15 * 3.1;\n\tfloat dz = -cos(VERTEX.z * 2.3 - t * 0.7) * 0.35 * 2.3 * -1.0 + cos((VERTEX.x + VERTEX.z) * 3.1 + t * 1.3) * 0.15 * 3.1;\n\tVERTEX.y += h * 0.12 * amp;\n\tNORMAL = normalize(vec3(-dx * 0.12 * amp, 1.0, -dz * 0.12 * amp));\n\tv_h = h;\n}\nvoid fragment() {\n\tALBEDO = mix(deep, shallow, 0.5 + 0.5 * v_h);\n\tROUGHNESS = 0.12;\n\tSPECULAR = 0.6;\n}\n"


static func live(id: String) -> bool:
	return LIVE.has(id)


static func _mat(c: Color, emit := false, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.roughness = 0.6
	if emit:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.0
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _mi(parent: Node3D, name: String, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


static func _cone(r0: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r0
	c.height = h
	c.radial_segments = 12
	return c


static func _mesh_of(arrays: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays.slice(0, Mesh.ARRAY_MAX))
	return am


# --- the stand-ins ----------------------------------------------------------------------------------------------------

## Builds `id`'s stand-ins under `md` (the model's "Model" node): the game's own meshes and shaders where they are cheap.
static func stand_in(md: Node3D, id: String) -> void:
	match id:
		"ambient_town":
			_town(md)
		"ambient_nature":
			_nature(md)
		"fx_rain", "fx_snow":
			_precip(md, id)
		"fish_school":
			_sea(md)
		"glowworms":
			_worms(md)
		"arachne_web":
			_web(md)


static func _town(md: Node3D) -> void:
	_mi(md, "Post", CylinderMesh.new(), Vector3(1.2, 1.0, 0), _mat(Color(0.3, 0.27, 0.25)))
	(md.get_node("Post") as MeshInstance3D).scale = Vector3(0.12, 2.0, 0.12)
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.34
	bowl.bottom_radius = 0.14
	bowl.height = 0.22
	_mi(md, "Bowl", bowl, Vector3(1.2, 2.1, 0), _mat(Color(0.62, 0.5, 0.3), false))
	var fl := Node3D.new()   # (pivots at the flame's foot: the building shader sways its tip, flickers its height)
	fl.name = "Flame"
	fl.position = Vector3(1.2, 2.2, 0)
	md.add_child(fl)
	_mi(fl, "Outer", _cone(0.17, 0.7), Vector3(0, 0.35, 0), _mat(Color(1.0, 0.55, 0.18), true))
	_mi(fl, "Inner", _cone(0.09, 0.45), Vector3(0, 0.23, 0), _mat(Color(1.0, 0.85, 0.4), true))
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = Color(1.0, 0.6, 0.25)
	l.omni_range = 7.0
	l.position = Vector3(0, 0.45, 0)
	fl.add_child(l)
	var veh := Node3D.new()   # (a hover tiller, the farm's own build: its hull and its glow)
	veh.name = "Vehicle"
	veh.position = Vector3(1.2, 0.8, 2.4)
	veh.scale = Vector3.ONE * TOWN_VEHICLE
	md.add_child(veh)
	var made: Dictionary = (load("res://scripts/world/looks/farm_hover_look.gd") as GDScript).call("build", 1234, {"kind": "tiller", "empire": "minoa"})
	for k: String in ["hull", "glow"]:
		var arr = made.get(k)
		if arr is Array and (arr as Array).size() == Mesh.ARRAY_MAX and arr[Mesh.ARRAY_VERTEX] != null and not (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			var mat: Material = EmpireKit.mat("hull", "minoa") if k == "hull" else (load("res://scripts/world/sea/barge_meshes.gd") as GDScript).call("glow_mat")
			var mi := _mi(veh, k.capitalize(), _mesh_of(arr), Vector3.ZERO, mat)
			mi.rotation.y = PI * 0.5
	if veh.get_child_count() == 0:
		var box := BoxMesh.new()
		box.size = Vector3(2.4, 0.6, 6.0)
		_mi(veh, "Hull", box, Vector3.ZERO, _mat(Color(0.55, 0.62, 0.7)))


static func _nature(md: Node3D) -> void:
	var sea := PlaneMesh.new()
	sea.size = Vector2(4.4, 3.2)
	sea.subdivide_width = 48
	sea.subdivide_depth = 34
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = SEA_SHADER
	_mi(md, "Sea", sea, Vector3(1.2, 0.5, -2.4), sm)
	var cloud := Node3D.new()
	cloud.name = "Cloud"
	cloud.position = Vector3(1.2, 3.4, 0)
	md.add_child(cloud)
	var cm := _mat(Color(0.96, 0.97, 1.0), false, 0.9)
	for p: Array in [[0.0, 0.0, 0.0, 0.55], [0.6, -0.1, 0.1, 0.42], [-0.6, -0.12, 0.0, 0.4], [0.2, 0.2, -0.1, 0.38], [-0.25, 0.15, 0.15, 0.34]]:
		var sp := SphereMesh.new()
		sp.radius = float(p[3])
		sp.height = float(p[3]) * 1.5
		_mi(cloud, "Puff", sp, Vector3(p[0], p[1], p[2]), cm)
	var fr := Node3D.new()
	fr.name = "Fronds"
	fr.position = Vector3(1.2, 0.0, 2.4)
	md.add_child(fr)
	for i in 5:
		var pv := Node3D.new()   # (each pivots at its foot)
		pv.name = "Frond%d" % i
		pv.position = Vector3((i - 2) * 0.28, 0.0, (i % 2) * 0.2)
		fr.add_child(pv)
		var f := CylinderMesh.new()
		f.top_radius = 0.015
		f.bottom_radius = 0.07
		f.height = 1.3 + 0.18 * (i % 3)
		f.radial_segments = 6
		_mi(pv, "Blade", f, Vector3(0, f.height * 0.5, 0), _mat(Color(0.2, 0.55 + 0.04 * i, 0.3)))
	_mi(md, "Bed", BoxMesh.new(), Vector3(1.2, -0.05, 2.4), _mat(Color(0.5, 0.45, 0.35)))
	(md.get_node("Bed") as MeshInstance3D).scale = Vector3(2.0, 0.1, 1.2)


static func _precip(md: Node3D, id: String) -> void:
	var snow := id == "fx_snow"
	var gp := GPUParticles3D.new()
	gp.name = "Fall"
	gp.position = Vector3(1.2, 3.6, 0)
	gp.amount = 260
	gp.lifetime = 4.0 if snow else 1.5
	gp.preprocess = gp.lifetime
	gp.visibility_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2.2, 0.05, 2.2)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 3.0 if not snow else 12.0
	pm.initial_velocity_min = 2.0 if snow else 5.0
	pm.initial_velocity_max = 2.6 if snow else 6.0
	pm.gravity = Vector3(0, -0.3, 0) if snow else Vector3(0, -9.0, 0)
	gp.process_material = pm
	var m: Mesh
	if snow:
		var s := SphereMesh.new()
		s.radius = 0.035
		s.height = 0.07
		s.radial_segments = 6
		s.rings = 3
		m = s
	else:
		var q := CylinderMesh.new()
		q.top_radius = 0.008
		q.bottom_radius = 0.008
		q.height = 0.32
		q.radial_segments = 4
		q.rings = 1
		m = q
	var dm := _mat(Color(0.75, 0.85, 1.0) if not snow else Color(1, 1, 1), true, 0.8)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gp.draw_pass_1 = m
	gp.material_override = dm
	md.add_child(gp)
	_mi(md, "Ground", CylinderMesh.new(), Vector3(1.2, -0.02, 0), _mat(Color(0.25, 0.27, 0.3)))
	(md.get_node("Ground") as MeshInstance3D).scale = Vector3(2.4, 0.04, 2.4)


static func _sea(md: Node3D) -> void:
	var UL: GDScript = load(ULK)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var fish: Array = UL.call("_fish", rng, Color(0.85, 0.5, 0.2), Color(0.95, 0.9, 0.8), Color(0.2, 0.2, 0.3), 0.3, true)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _mesh_of(fish)
	mm.instance_count = 14
	for i in 14:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	mm.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	var school := MultiMeshInstance3D.new()
	school.name = "School"
	school.multimesh = mm
	school.material_override = UL.call("life_material", 0, 0.5, 1.8)
	school.position = Vector3(1.2, 1.6, 0.4)
	md.add_child(school)
	var specs: Array = [["Ray", "_ray", 1, Vector3(1.2, 3.1, -2.2), 1.0], ["Eel", "_eel", 2, Vector3(1.2, 0.5, 2.6), 1.0], ["Jelly", "_jelly", 3, Vector3(1.2, 2.9, 2.6), 0.6]]
	for sp: Array in specs:
		var arr: Array
		match str(sp[0]):
			"Ray":
				arr = UL.call("_ray", rng, Color(0.45, 0.5, 0.6))
			"Eel":
				arr = UL.call("_eel", rng, Color(0.35, 0.45, 0.3), Color(0.8, 0.8, 0.6))
			_:
				arr = UL.call("_jelly", rng, Color(0.7, 0.5, 0.9))
		var mi := _mi(md, str(sp[0]), _mesh_of(arr), sp[3], UL.call("life_material", int(sp[2]), float(sp[4]), 0.0))
		mi.extra_cull_margin = 4.0
		if int(sp[2]) == 3:
			mi.mesh.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))


static func _worms(md: Node3D) -> void:
	var GW: GDScript = load(GWL)
	var roof := BoxMesh.new()
	roof.size = Vector3(6.0, 0.4, 3.4)
	_mi(md, "Roof", roof, Vector3(1.2, 4.1, 0), _mat(Color(0.2, 0.19, 0.2)))
	var meshes: Array = [_capsule(), _tube(), _bead()]
	var bufs: Array = [[], [], []]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 6:
		var x := (i - 2.5) * 0.9
		var z := ((i * 7) % 5 - 2) * 0.5
		var len := rng.randf_range(1.4, 2.6)
		var ph := rng.randf()
		var top := Vector3(x, 3.9, z)
		bufs[0].append([Transform3D(Basis(Vector3.UP, Vector3.RIGHT, Vector3(0, 0, -1)), top - Vector3(0, 0.1, 0)), Color(0, ph, len, 0)])
		bufs[1].append([Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, len, 0), Vector3(0, 0, 1)), top - Vector3(0, 0.1 + len * 0.5, 0)), Color(0, ph, len, 0)])
		var nb := 5
		for j in nb:
			var t := (j + 0.5) / nb
			var k := 1.0 + 0.2 * sin(j * 1.7 + i)
			bufs[2].append([Transform3D(Basis(Vector3(k, 0, 0), Vector3(0, k * 1.25, 0), Vector3(0, 0, k)), top - Vector3(0, 0.1 + len * t, 0)), Color(t, ph, len, 0)])
	for m in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes[m]
		mm.instance_count = bufs[m].size()
		for i in bufs[m].size():
			mm.set_instance_transform(i, bufs[m][i][0])
			mm.set_instance_custom_data(i, bufs[m][i][1])
		mm.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(14, 6, 12))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = ["Worms", "Threads", "Beads"][m]
		mmi.multimesh = mm
		mmi.material_override = GW.call("material", m, Vector4(1, 1, 0, 0))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		md.add_child(mmi)
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = Color(0.32, 0.92, 1.0)
	l.omni_range = 8.0
	l.position = Vector3(1.2, 2.6, 0)
	md.add_child(l)


static func _capsule() -> Mesh:
	var c := CapsuleMesh.new()   # (the game's worm, three times larger)
	c.radius = 0.135
	c.height = 0.96
	c.radial_segments = 8
	c.rings = 3
	return c


static func _tube() -> Mesh:
	var t := CylinderMesh.new()
	t.top_radius = 0.027
	t.bottom_radius = 0.027
	t.height = 1.0
	t.radial_segments = 4
	t.rings = 1
	t.cap_top = false
	t.cap_bottom = false
	return t


static func _bead() -> Mesh:
	var s := SphereMesh.new()
	s.radius = 0.084
	s.height = 0.168
	s.radial_segments = 8
	s.rings = 4
	return s


static func _web(md: Node3D) -> void:
	var AR: GDScript = load(ARL)
	var noise: Texture3D = Cosmos.noise_ready()
	var holder := Node3D.new()
	holder.name = "WebHolder"
	holder.position = Vector3(1.2, 2.2, 0)
	holder.scale = Vector3.ONE * 0.42
	md.add_child(holder)
	var web := MeshInstance3D.new()
	web.name = "Web"
	web.mesh = AR.call("mesh_of", (AR.call("build", 7, {}) as Dictionary)["arrays"], 14.4)
	var mat: ShaderMaterial = AR.call("material", noise)
	mat.set_shader_parameter("fog_m", 100000.0)
	mat.set_shader_parameter("key_dir", Vector3(-0.3, 0.4, 1.0))   # (lit from the camera's side: the silk shows against the dark)
	web.material_override = mat
	web.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	web.set_instance_shader_parameter("shadow", 1.0)
	holder.add_child(web)
	var sp := MeshInstance3D.new()
	sp.name = "Spider"
	sp.mesh = AR.call("mesh_of", (AR.call("spider", 7, {"frame": 0}) as Dictionary)["arrays"], 2.0)
	var smat: ShaderMaterial = AR.call("material", noise)
	smat.render_priority = 6
	smat.set_shader_parameter("fog_m", 100000.0)
	smat.set_shader_parameter("key_dir", Vector3(-0.3, 0.4, 1.0))
	sp.material_override = smat
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.set_instance_shader_parameter("shadow", 1.0)
	sp.set_instance_shader_parameter("eyes", 1.0)
	web.add_child(sp)


# --- the motion ---------------------------------------------------------------------------------------------------------

static func _clock(model: Node, dt: float) -> float:
	var t := float(model.get_meta("pm_t", 0.0)) + dt
	model.set_meta("pm_t", fmod(t, 3600.0))
	return t


## The integral of (pace - 1) x dt for control `c` (a pace changing never jumps the motion).
static func _shift(model: Node, c: String, pace: float, dt: float) -> float:
	var d: Dictionary = model.get_meta("pm_s", {})
	d[c] = fmod(float(d.get(c, 0.0)) + (pace - 1.0) * dt, 3600.0)
	model.set_meta("pm_s", d)
	return float(d[c])


## Moves `model`'s stand-ins by `dt` seconds from the control values `v` (the playhead's).
static func animate(model: Node3D, id: String, v: Dictionary, dt: float) -> void:
	var md: Node3D = model.get_node_or_null("Model")
	if md == null:
		return
	var t := _clock(model, dt)
	match id:
		"ambient_town":
			var gt := t + _shift(model, "flame_pace", float(v.get("flame_pace", 1.0)), dt)
			var fl: Node3D = md.get_node_or_null("Flame")
			if fl:
				var sw := float(v.get("flame_sway", 1.0))
				var fk := float(v.get("flame_flicker", 1.0))
				fl.rotation = Vector3(0.16 * sw * cos(gt * 4.1), 0.0, 0.16 * sw * sin(gt * 5.3))   # (the building shader's: the tip swaying)
				fl.scale = Vector3(1, 1.0 + 0.1 * fk * sin(gt * 9.0), 1)
				var li: OmniLight3D = fl.get_node_or_null("Light")
				if li:
					li.light_energy = 1.0 + 0.3 * fk * sin(gt * 9.0)
			var ve: Node3D = md.get_node_or_null("Vehicle")
			if ve:
				var vt := t + _shift(model, "vehicle_pace", float(v.get("vehicle_pace", 1.0)), dt)
				ve.position.y = 0.8 + sin(vt * 1.6) * 0.03 * float(v.get("vehicle_bob", 1.0)) * BOB_SHOW * TOWN_VEHICLE
		"ambient_nature":
			var se: MeshInstance3D = md.get_node_or_null("Sea")
			if se:
				var m := se.material_override as ShaderMaterial
				m.set_shader_parameter("amp", float(v.get("wave_amp", 1.0)))
				m.set_shader_parameter("t", t + _shift(model, "wave_pace", float(v.get("wave_pace", 1.0)), dt))
			var cl: Node3D = md.get_node_or_null("Cloud")
			if cl:
				var ct := t + _shift(model, "cloud_pace", float(v.get("cloud_pace", 1.0)), dt)
				cl.position.x = 1.2 + fposmod(ct * 0.35, 5.0) - 2.5
			var fr: Node3D = md.get_node_or_null("Fronds")
			if fr:
				var ft := t + _shift(model, "flora_pace", float(v.get("flora_pace", 1.0)), dt)
				var amp := float(v.get("flora_amp", 1.0))
				for i in fr.get_child_count():
					var pv: Node3D = fr.get_child(i)
					var ph := i * 1.9
					pv.rotation = Vector3(cos(ft * 0.63 + ph * 1.3) * 0.22 * amp, 0.0, sin(ft * 0.8 + ph) * 0.22 * amp)
		"fx_rain", "fx_snow":
			var gp: GPUParticles3D = md.get_node_or_null("Fall")
			if gp:
				var pm := gp.process_material as ParticleProcessMaterial
				var snow := id == "fx_snow"
				var sp := maxf(float(v.get("speed", 1.0)), 0.05)
				gp.speed_scale = sp
				gp.amount_ratio = clampf(float(v.get("amount", 1.0)), 0.02, 1.0)
				var sz := maxf(float(v.get("size", 1.0)), 0.05)
				pm.scale_min = sz
				pm.scale_max = sz
				pm.direction = Vector3(float(v.get("slant", 0.0)), -1.0, 0.0).normalized()
				var mat := gp.material_override as StandardMaterial3D
				mat.albedo_color.a = clampf(float(v.get("opacity", 1.0)), 0.0, 1.0) * (0.8 if not snow else 0.9)
		"fish_school":
			var mc: GDScript = load("res://scripts/world/life/more_clips.gd")
			mc.call("_put", "more_school_amp", float(v.get("wiggle", 1.0)))   # (the game's underwater_life.gdshader reads the globals; the game's tick puts them right again)
			mc.call("_put", "more_school_t", _shift(model, "pace", float(v.get("pace", 1.0)), dt))
		"radar_turn":
			var di: Node3D = md.get_node_or_null("Dish")
			if di:
				di.rotation.y = fmod(di.rotation.y + 0.9 * float(v.get("turn", 1.0)) * dt, TAU)
		"glowworms":
			var pt := t + _shift(model, "pulse_pace", float(v.get("pulse_pace", 1.0)), dt)
			var st := t + _shift(model, "dangle_pace", float(v.get("dangle_pace", 1.0)), dt)
			for n: String in ["Worms", "Threads", "Beads"]:
				var mi: GeometryInstance3D = md.get_node_or_null(n)
				if mi:
					var m := mi.material_override as ShaderMaterial
					m.set_shader_parameter("pulse_amp", float(v.get("pulse", 1.0)))
					m.set_shader_parameter("sway_amp", float(v.get("dangle", 1.0)))
					m.set_shader_parameter("clock", pt)
					m.set_shader_parameter("sway_clock", st)
			var li2: OmniLight3D = md.get_node_or_null("Light")
			if li2:
				li2.light_energy = 1.0 + 0.35 * float(v.get("pulse", 1.0)) * sin(pt * 1.3)
		"arachne_web":
			var ph := fposmod(t, 6.0)
			var out_u := clampf((ph - 1.0) / 1.5, 0.0, 1.0)
			var back_u := clampf((ph - 4.0) / 1.5, 0.0, 1.0)
			var u := out_u * (1.0 - back_u)
			var moving := (ph > 1.0 and ph < 2.5) or (ph > 4.0 and ph < 5.5)
			var run := 1.0 - pow(1.0 - u, 2.2)
			var vel := pow(1.0 - (out_u if ph < 4.0 else back_u), 1.2) if moving else exp(-fposmod(ph - 2.5, 3.5) * 2.5) * 0.4 * (1.0 if ph > 2.5 and ph < 4.0 else 0.0)
			var holder: Node3D = md.get_node_or_null("WebHolder")
			var web: MeshInstance3D = holder.get_node_or_null("Web") if holder else null
			if web:
				var AR: GDScript = load(ARL)
				var at := Vector2(0.0, 0.15) + Vector2(1, 0.35).normalized() * 2.8 * run
				var sp: Node3D = web.get_node_or_null("Spider")
				if sp:
					sp.transform = Transform3D(Basis(Vector3(0, 0, 1), atan2(0.35, 1.0) - PI * 0.5 + (PI if ph > 3.2 else 0.0)), Vector3(at.x, at.y, float(AR.call("surf_z", at))))
				var pace := float(v.get("pace", 1.0))
				web.set_instance_shader_parameter("web_move", Vector4(float(v.get("sway", 1.0)), float(v.get("tremble", 1.0)) * vel, t * pace, 0.0))
				web.set_instance_shader_parameter("web_at", at)
		"fx_thrust", "fx_thrust_boots":
			var pl: Node3D = md.get_node_or_null("Plume")
			var gl: Node3D = md.get_node_or_null("Glow")
			var fk2 := float(v.get("flicker", 0.0))
			var jit := 1.0 + fk2 * 0.5 * sin(t * 37.0)
			for n3: Node3D in [pl, gl]:
				if n3:
					var mat3 := (n3 as MeshInstance3D).material_override as StandardMaterial3D
					if mat3:
						mat3.emission_energy_multiplier = 2.0 * float(v.get("brightness", 1.0)) * jit
