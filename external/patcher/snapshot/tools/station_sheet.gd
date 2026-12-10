extends SceneTree
## Before/after pictures of the stations, their ports and the ships' insides as ECurve quad cages (station_ec.gd -
## track D2), to look them over (a development tool): each built the old way and as cages, side by side - one
## picture a view: old | cages | cages with their quads drawn over them. In a window (its pictures are drawn):
##   godot --path . -s tools/station_sheet.gd -- --bot --mute --out=DIR [stations ports yours traders spaceports fields]
##   (and empire names to keep to those: athens sparta minoa mycenae ionia cyclades pirates plain)
## Stations from two sides; a port, your ship's insides and a trader's (each empire's big design) in plan - cut just
## under their ceilings, looking down - and from an angle; a city's spaceport and a town's landing field from above.

var SEC: GDScript
const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates", ""]

var _out := "user://station_sheet"
var _kinds: Array = []
var _emps: Array = []
var _vp: SubViewport
var _cam: Camera3D
var _times: Array = []
var K := {}   # (the class_name scripts, loaded at run time: naming them in a -s script fails its compile)
const K_PATHS := {"HangarLook": "res://scripts/world/looks/hangar_look.gd", "ShipInteriorLook": "res://scripts/world/looks/ship_interior_look.gd", "EmpireHulls": "res://scripts/world/models/empire_hulls.gd", "TraderInteriorLook": "res://scripts/world/looks/trader_interior_look.gd", "LandingFieldLook": "res://scripts/world/looks/landing_field_look.gd", "CosmosTown": "res://scripts/world/life/cosmos_town.gd", "EmpireKit": "res://scripts/world/models/empire_kit.gd"}


func _initialize() -> void:
	_run()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a in ["stations", "ports", "yours", "traders", "spaceports", "fields"]:
			_kinds.append(a)
		elif not a.begins_with("--"):
			_emps.append("" if a == "plain" else a)
	if _kinds.is_empty():
		_kinds = ["stations", "ports", "yours", "traders", "spaceports", "fields"]
	if _emps.is_empty():
		_emps = EMPIRES.duplicate()
	DirAccess.make_dir_recursive_absolute(_out)
	SEC = load("res://scripts/world/models/station_ec.gd")
	for k in K_PATHS:
		K[k] = load(K_PATHS[k])
	for i in 3:
		await process_frame
	var cosmos: GDScript = load("res://scripts/world/space/cosmos.gd")
	cosmos.call("start_noise")
	while cosmos.call("noise_ready") == null:
		await process_frame
	_stage()
	for kind: String in _kinds:
		for emp: String in (["minoa"] if kind == "yours" else _emps):
			if kind in ["spaceports", "fields"] and emp == "":
				continue
			var base := "%s_%s" % [kind.trim_suffix("s"), emp if emp != "" else "plain"]
			var panels := {}
			for mode in [0, 1, 2]:   # old, cages, cages + wire
				SEC.set_on(mode > 0)
				var holder := Node3D.new()
				_vp.add_child(holder)
				var t0 := Time.get_ticks_usec()
				var got: Dictionary = await _make(holder, kind, emp)
				if mode < 2:
					_times.append("%s %s: %.1f ms" % [base, "cages" if mode == 1 else "old", (Time.get_ticks_usec() - t0) / 1000.0])
				if mode == 2:
					_wire(holder, got.get("ecm", {}))
				for view: Array in got.get("views", []):
					_cam.projection = Camera3D.PROJECTION_ORTHOGONAL if view[2] > 0.0 else Camera3D.PROJECTION_PERSPECTIVE
					if view[2] > 0.0:
						_cam.size = view[2]
					_cam.near = 0.05
					_cam.far = 200.0 if view[2] > 0.0 else 20000.0   # (the wire's depth bias: a plan's near far plane keeps it on top)
					_cam.global_transform = view[1]
					for i in 3:
						await process_frame
					await RenderingServer.frame_post_draw
					if not panels.has(view[0]):
						panels[view[0]] = []
					(panels[view[0]] as Array).append(_vp.get_texture().get_image())
				holder.queue_free()
				await process_frame
			for v: String in panels:
				_side_by_side(panels[v]).save_png(_out.path_join("%s_%s.png" % [base, v]))
	SEC.set_on(false)
	var f := FileAccess.open(_out.path_join("times.txt"), FileAccess.WRITE)
	f.store_string("\n".join(_times) + "\n")
	quit()


func _stage() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(1280, 800)
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.31, 0.34)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -2.3, 0)
	sun.light_energy = 1.4
	_vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(0.9, 0.8, 0)
	fill.light_energy = 0.35
	_vp.add_child(fill)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.far = 20000.0
	_vp.add_child(_cam)


static func _look(from: Vector3, at: Vector3) -> Transform3D:
	var up := Vector3.UP if absf((at - from).normalized().y) < 0.95 else Vector3(0, 0, -1)
	return Transform3D(Basis(), from).looking_at(at, up)


## Plan: looking straight down from `y` over `mid`, `size` across.
static func _plan(mid: Vector3, y: float, size: float) -> Array:
	return ["plan", Transform3D(Basis.looking_at(Vector3.DOWN, Vector3(0, 0, -1)), Vector3(mid.x, y, mid.z)), size]


func _mesh_node(holder: Node3D, mesh: Mesh, mat: Material, xf := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	holder.add_child(mi)
	return mi


static func _arrays_mesh(a: Variant) -> ArrayMesh:
	var m := ArrayMesh.new()
	if a is Array and (a as Array).size() == Mesh.ARRAY_MAX and a[Mesh.ARRAY_VERTEX] != null and not (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## `kind` of `emp`'s built into `holder`: {ecm, views: [[name, camera transform, ortho size (0 perspective)]...]}.
func _make(holder: Node3D, kind: String, emp: String) -> Dictionary:
	match kind:
		"stations":
			var st: Node3D = load("res://scripts/world/space/cosmos_station.gd").new()
			st.setup({"id": "sheet-" + emp, "name": "Station", "empire": emp})
			holder.add_child(st)
			st.rotation = Vector3.ZERO
			var t := 0
			while st.get_node_or_null("Body") == null and t < 2000:
				await process_frame
				t += 1
			var r: float = st.get("reach")
			var palace := st.has_meta("palace")
			var mid := Vector3.ZERO
			if palace:
				r = 2200.0
			return {"ecm": st.get_meta("ec_model", {}), "views": [["front", _look(Vector3(-0.9, 0.55, -1.25).normalized() * r * 2.3, mid), 0.0],
				["side", _look(Vector3(1.2, 0.25, 0.4).normalized() * r * 2.1, mid), 0.0],
				["close", _look(Vector3(-0.5, 0.35, -1.0).normalized() * r * 0.9 + Vector3(0, r * 0.1, 0), Vector3(0, 0, 0)), 0.0]]}
		"ports":
			var port: Object = K["HangarLook"].plan(emp, 80.0, 175.0)
			port.call("make", [[-100.0, 90.0], [0.0, 90.0], [100.0, 90.0]], 7)
			_mesh_node(holder, port.get("mesh"), K["EmpireKit"].mat("inside", emp))
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(100, 5, 0)
			lamp.omni_range = 80.0
			holder.add_child(lamp)
			var xr: float = port.get("xr")
			return {"ecm": port.get_meta("ec_model", {}), "views": [_plan(Vector3((-80.0 + xr) * 0.5, 0, 0), float(port.get("room_h")) - 0.3, 380.0),
				["rooms", _plan(Vector3(xr - 14.0, 0, -40.0), float(port.get("room_h")) - 0.3, 70.0)[1], 70.0],
				["hall", _look(Vector3(-60, 22, -120), Vector3(40, 0, 0)), 0.0]]}
		"yours":
			var out: Dictionary = K["ShipInteriorLook"].build(0, {})
			_mesh_node(holder, _arrays_mesh(out["rooms"]), K["EmpireKit"].mat("inside", "minoa"))
			_mesh_node(holder, out["door"], K["EmpireKit"].mat("hull"), Transform3D(Basis(), Vector3(0, float(K["ShipInteriorLook"].FLOOR), float(K["ShipInteriorLook"].RAMP[1]))))
			return {"ecm": out.get("ecm", {}), "views": [["upper", _plan(Vector3(0, 0, -3), float(K["ShipInteriorLook"].UP) + 2.3, 40.0)[1], 40.0],
				["lower", _plan(Vector3(0, 0, 4), float(K["ShipInteriorLook"].LOW) - 0.15, 40.0)[1], 40.0],
				["bridge", _look(Vector3(0, float(K["ShipInteriorLook"].UP) + 1.7, -9.5), Vector3(0, float(K["ShipInteriorLook"].UP) + 0.8, -18.0)), 0.0]]}
		"traders":
			var dz: Dictionary = K["EmpireHulls"].design(emp, true, 0, float(K["EmpireHulls"].BIG))
			var lay: Dictionary = dz["lay"]
			var door: Dictionary = lay["door"]
			var o: Dictionary = K["TraderInteriorLook"].make([dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]), lay.get("hatch", {}), lay.get("ports", []), lay.get("canopy", {})], {}, true)
			if o.is_empty():
				return {}
			var mesh: Mesh = o["mesh"]
			_mesh_node(holder, mesh, K["EmpireKit"].mat("inside", emp))
			var bb := mesh.get_aabb()
			var sill := float(door["sill"])
			var zc := bb.get_center().z
			return {"ecm": mesh.get_meta("ec_model", {}), "views": [["plan", _plan(Vector3(0, 0, zc), sill + 2.0, maxf(bb.size.z, bb.size.x) * 1.05)[1], maxf(bb.size.z, bb.size.x) * 1.05],
				["inside", _look(Vector3(0, sill + 1.6, bb.end.z - 1.5), Vector3(0, sill + 1.0, zc)), 0.0]]}
		"spaceports":
			var L: GDScript = load("res://scripts/world/looks/spaceport_look.gd")
			var out: Dictionary = L.call("build", 0, {"site": {"kind": "city", "empire": emp}})
			_mesh_node(holder, _arrays_mesh(out["body"]), K["EmpireKit"].mat("hull", emp))
			_mesh_node(holder, _arrays_mesh(out["lamps"]), K["CosmosTown"].material(emp))
			return {"ecm": out.get("ecm", {}), "views": [["above", _look(Vector3(60, 90, 110), Vector3(135, 0, -10)), 0.0],
				["terminal", _look(Vector3(130, 14, 20), Vector3(165, 4, -10)), 0.0]]}
		"fields":
			var out: Dictionary = K["LandingFieldLook"].make({"kind": "city", "seed": 3, "r": 175.0, "empire": emp, "name": "Sheet"})
			_mesh_node(holder, _arrays_mesh(out["deck"]), K["EmpireKit"].mat("hull", emp))
			_mesh_node(holder, _arrays_mesh(out["lamps"]), K["CosmosTown"].material(emp))
			var bb := AABB()
			for s: AABB in out["solids"]:
				bb = s if bb.size == Vector3.ZERO else bb.merge(s)
			var c := bb.get_center()
			return {"ecm": out.get("ecm", {}), "views": [["above", _look(c + Vector3(-bb.size.x * 0.5, maxf(bb.size.x, bb.size.z) * 0.6, bb.size.z * 0.7), c), 0.0]]}
	return {}


## The cage's quads drawn as lines over it (pulled a hair toward the eye).
func _wire(holder: Node3D, ecm: Dictionary) -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	im.surface_add_vertex(Vector3.ZERO)
	im.surface_add_vertex(Vector3.ZERO)
	for L: Dictionary in ecm.get("layers", []):
		var lx: Transform3D = L.get("xf", Transform3D())
		for o: Dictionary in L.get("objects", []):
			var xf: Transform3D = lx * (o.get("xf", Transform3D()) as Transform3D)
			var p: PackedVector3Array = o["p"]
			var f: PackedInt32Array = o["f"]
			for k in f.size() / 4:
				for j in 4:
					im.surface_add_vertex(xf * p[f[4 * k + j]])
					im.surface_add_vertex(xf * p[f[4 * k + (j + 1) % 4]])
	im.surface_end()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\nvoid vertex() { POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0); POSITION.z += 0.002 * POSITION.w; }\nvoid fragment() { ALBEDO = vec3(0.1, 1.0, 0.75); }\n"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st := holder.get_child(0) as Node3D if holder.get_child_count() > 0 and holder.get_child(0) is Node3D and not (holder.get_child(0) is MeshInstance3D) else holder
	st.add_child(mi)


## Panels in a row: one picture.
func _side_by_side(imgs: Array) -> Image:
	var w := 0
	var h := 0
	var small: Array = []
	for im: Image in imgs:
		var c := im.duplicate() as Image
		c.convert(Image.FORMAT_RGB8)
		c.resize(c.get_width() * 2 / 3, c.get_height() * 2 / 3, Image.INTERPOLATE_LANCZOS)
		small.append(c)
		w += c.get_width()
		h = maxi(h, c.get_height())
	var out := Image.create(w + 4 * (small.size() - 1), h, false, Image.FORMAT_RGB8)
	out.fill(Color(0.3, 0.3, 0.3))
	var x := 0
	for c: Image in small:
		out.blit_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i(x, 0))
		x += c.get_width() + 4
	return out
