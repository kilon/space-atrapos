extends SceneTree
## Pictures of the towns built the old way and as ECurve quad cages (track D3 - town_ec.gd), side by side, to look them
## over (a development tool): each empire's town (a city: every kind of building in it) seen whole and close up at each
## kind of building - the palace, a house, a garden, the shrine, the storehouse, the logistics house, an office, a
## square, a park, a canal, the temple, a civic hall - by day and by night (its lamps lit). A PNG a view into --out,
## panels: old | cages | cages with their quads drawn over (| cages in the ECurve shader with --ec-shader).
## In a window (its pictures are drawn):
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/town_sheet.gd -- --bot --mute --out=DIR
##       [minoa athens ...] [--village] [--seed=N] [--views=overview,palace,...] [--ec-shader] [--no-night]
##   ... -- --bot --mute --out=DIR --dungeon   (the dungeons instead: dungeon, cave, labyrinth - dungeon_look.gd; inside,
##       by their torches: old | cages | cages + wire)

const KINDS := ["overview", "palace", "houses", "gardens", "shrine", "storehouse", "logistics", "offices", "plazas",
	"parks", "canals", "temple", "civic", "street", "lamps"]
const NIGHT := ["overview", "houses", "plazas", "street", "lamps", "palace"]

var _out := "user://town_sheet"
var _want: Array = []
var _kind := "city"
var _seed := 1234
var _views: Array = []
var _ec_shader := false
var _night := true
var _emp := "minoa"
var _dungeon := false


func _initialize() -> void:
	_run()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a == "--village":
			_kind = "village"
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--views="):
			_views = Array(a.trim_prefix("--views=").split(","))
		elif a == "--ec-shader":
			_ec_shader = true
		elif a == "--dungeon":
			_dungeon = true
		elif a == "--no-night":
			_night = false
		elif not a.begins_with("--"):
			_want.append(a)
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 3:
		await process_frame
	var cosmos: GDScript = load("res://scripts/world/space/cosmos.gd")
	cosmos.call("start_noise")
	while cosmos.call("noise_ready") == null:
		await process_frame
	var T: GDScript = load("res://scripts/world/life/cosmos_town.gd")
	var looks: Dictionary = T.get_script_constant_map()["LOOKS"]
	var emps: Array = _want if not _want.is_empty() else looks.keys().filter(func(k): return str(k) in ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"])
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, -2.2, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 400.0
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.1
	cam.far = 3000.0
	vp.add_child(cam)
	var ground := MeshInstance3D.new()   # (the world's ground round it - the town's paving sits on it)
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	ground.mesh = pm
	ground.position = Vector3(0, -0.02, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.33, 0.24)
	gm.roughness = 1.0
	ground.material_override = gm
	vp.add_child(ground)
	if _dungeon:
		await _dungeons(vp, env, sun, cam, ground)
		quit()
		return
	for emp: String in emps:
		_emp = emp
		var t0 := Time.get_ticks_msec()
		Engine.set_meta("town_ec", false)
		var old: Dictionary = T.call("_make", _kind, _seed, emp)
		Engine.set_meta("town_ec", true)
		Engine.set_meta("town_ec_shader", "building")
		var ec: Dictionary = T.call("_make", _kind, _seed, emp)
		var ecx: Dictionary = {}
		if _ec_shader:
			Engine.set_meta("town_ec_shader", "ec")
			ecx = T.call("_make", _kind, _seed, emp)
			Engine.set_meta("town_ec_shader", "building")
		Engine.set_meta("town_ec", false)
		print("%s: built in %d ms" % [emp, Time.get_ticks_msec() - t0])
		var targets := _targets(ec, T)
		var modes: Array = [[old, false, false], [ec, false, false], [ec, true, false]]
		if _ec_shader:
			modes.append([ecx, false, true])
		var shots := {}   # "view|day" -> [Image...]
		for m: Array in modes:
			var holder := Node3D.new()
			vp.add_child(holder)
			_place(holder, m[0], emp, m[2], T)
			if m[1]:
				_wire(holder, m[0]["ecm"])
			for tg: Array in targets:
				for night: bool in ([false, true] if _night and str(tg[0]) in NIGHT else [false]):
					_light(env, sun, holder, night, m[0], tg)
					cam.position = tg[1]
					cam.look_at(tg[2], Vector3.UP)
					for i in 3:
						await process_frame
					await RenderingServer.frame_post_draw
					var key := "%s|%s" % [tg[0], "night" if night else "day"]
					if not shots.has(key):
						shots[key] = []
					(shots[key] as Array).append(vp.get_texture().get_image())
			holder.queue_free()
			await process_frame
		for key: String in shots:
			var nm := "%s_%s_%s.png" % [emp, key.get_slice("|", 0), key.get_slice("|", 1)]
			_side_by_side(shots[key]).save_png(_out.path_join(nm))
		print("%s: %d views" % [emp, shots.size()])
	quit()


## The views: [name, camera at, looking at] - the whole town from high up, then each kind of building (the first of
## each, by its layer in the cages' model: town_ec.gd's) from a corner above it, a street from a walker's height.
func _targets(ec: Dictionary, T: GDScript) -> Array:
	var boxes := {}   # layer id -> AABB
	for L: Dictionary in ec["ecm"]["layers"]:
		var bb := AABB()
		var first := true
		for o: Dictionary in L["objects"]:
			for q: Vector3 in (o["p"] as PackedVector3Array):
				if first:
					bb = AABB(q, Vector3.ZERO)
					first = false
				else:
					bb = bb.expand(q)
		if not first:
			boxes[str(L["id"])] = bb
	var lay: Dictionary = T.call("layout", _kind)
	var half: float = lay["half"]
	var out: Array = []
	var want := func(v: String) -> bool: return _views.is_empty() or v in _views
	if want.call("overview"):
		out.append(["overview", Vector3(half * 1.25, half * 1.05, half * 1.45), Vector3(half * 0.1, 0, 0)])
	var pick := func(prefix: String, pred := Callable()) -> Variant:
		var best: Variant = null
		for id: String in boxes:
			if id.begins_with(prefix) and (not pred.is_valid() or pred.call(boxes[id])):
				if best == null or (boxes[id] as AABB).get_volume() > (best as AABB).get_volume():
					best = boxes[id]
		return best
	var near := func(name: String, bb: AABB) -> void:
		var c := bb.get_center()
		var r := maxf(bb.size.length() * 0.5, 4.0)
		out.append([name, c + Vector3(0.9, 0.62, 1.15).normalized() * r * 1.75 + Vector3(0, 1.5, 0), c])
	var civic := func(bb: AABB) -> bool: return bb.size.x > 0.0
	for v: String in KINDS:
		if v == "overview" or not want.call(v):
			continue
		var bb: Variant = null
		match v:
			"palace":
				bb = boxes.get("part:houses#palace")
			"houses":
				var hs: Array = boxes.keys().filter(func(k): return str(k).begins_with("part:houses#") and str(k) != "part:houses#palace")
				hs.sort_custom(func(a, b): return (boxes[a] as AABB).get_center().length() < (boxes[b] as AABB).get_center().length())
				bb = boxes[hs[mini(3, hs.size() - 1)]] if not hs.is_empty() else null
			"logistics":
				bb = boxes.get("part:storehouse#logistics")
			"storehouse", "shrine":
				bb = boxes.get("part:" + v)
			"temple", "civic":
				bb = _civic_box(boxes, v, T)
			"street":
				var c: Vector3 = (boxes.get("part:shrine", AABB()) as AABB).get_center()
				out.append(["street", c + Vector3(14, 1.7, 14), c + Vector3(0, 2.5, 0)])
				continue
			"lamps":
				var lm: Array = ec.get("lamps", [])
				if not lm.is_empty():
					var at: Vector3 = (lm[mini(5, lm.size() - 1)] as Array)[0]
					out.append(["lamps", at + Vector3(3.2, 1.0, 3.2), at + Vector3(0, -0.6, 0)])
				continue
			_:
				bb = pick.call("part:" + v + "#")
		if bb is AABB:
			near.call(v, bb)
	return out


## The temple's / a civic hall's box: the houses' layer standing where TownPlaces says it is.
func _civic_box(boxes: Dictionary, v: String, T: GDScript) -> Variant:
	var tp: GDScript = load("res://scripts/world/life/town_places.gd")
	var at := Vector3.INF
	if v == "temple":
		var civ: GDScript = tp.get_script_constant_map()["CIVIC"]
		var tm: GDScript = civ.get_script_constant_map()["TEMPLE"]
		at = tm.call("middle")
	else:
		var plan: Dictionary = tp.call("plan", _kind, _emp, _seed, false)
		var cv: Array = plan.get("civic", [])
		if cv.is_empty():
			return null
		var r: Variant = (cv[0] as Dictionary).get("r")
		if r is Rect2:
			at = Vector3((r as Rect2).get_center().x, 0, (r as Rect2).get_center().y)
	if at == Vector3.INF:
		return null
	var best: Variant = null
	var bd := INF
	for id: String in boxes:
		if not id.begins_with("part:houses#") or id == "part:houses#palace":
			continue
		var d := (boxes[id] as AABB).get_center().distance_to(at)
		if d < bd:
			bd = d
			best = boxes[id]
	return best if bd < 30.0 else null


## The town's meshes into `holder` as the game puts them in (CosmosTown._add_block's materials).
func _place(holder: Node3D, r: Dictionary, emp: String, ecs: bool, T: GDScript) -> void:
	var M: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	for m: ArrayMesh in r["meshes"]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		if m.has_meta("ec"):
			for si in m.get_surface_count():
				mi.set_surface_override_material(si, M.call("palette_mat", emp, "town_glass" if m.surface_get_name(si) == "glass" else "town"))
		else:
			mi.material_override = T.call("material", emp)
		holder.add_child(mi)


## Day (a high sun, a sky's ambient; lamps out) or night (a dim moon, the lamps lit - their lights near the view).
func _light(env: Environment, sun: DirectionalLight3D, holder: Node3D, night: bool, r: Dictionary, tg: Array) -> void:
	for ch in holder.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).set_instance_shader_parameter("lamp_lit", 1.0 if night else 0.0)
		if ch is OmniLight3D:
			ch.queue_free()
	if night:
		env.background_color = Color(0.01, 0.015, 0.03)
		env.ambient_light_color = Color(0.05, 0.06, 0.1)
		env.ambient_light_energy = 1.0
		sun.light_energy = 0.12
		sun.light_color = Color(0.6, 0.7, 1.0)
		var at: Vector3 = tg[2]
		var lm: Array = (r.get("lamps", []) as Array).duplicate()
		lm.sort_custom(func(a, b): return (a[0] as Vector3).distance_to(at) < (b[0] as Vector3).distance_to(at))
		for i in mini(lm.size(), 14):
			var l := OmniLight3D.new()
			l.position = (lm[i] as Array)[2] if (lm[i] as Array).size() > 2 and (lm[i] as Array)[2] is Vector3 else (lm[i] as Array)[0]
			l.light_color = Color(1.0, 0.62, 0.3)
			l.light_energy = 2.2
			l.omni_range = 14.0
			holder.add_child(l)
	else:
		env.background_color = Color(0.45, 0.6, 0.8)
		env.ambient_light_color = Color(0.55, 0.62, 0.72)
		env.ambient_light_energy = 0.55
		sun.light_energy = 2.0
		sun.light_color = Color(1.0, 0.96, 0.88)


## The cages' quads drawn as lines over the town (a hair toward the eye).
func _wire(holder: Node3D, ecm: Dictionary) -> void:
	var v := PackedVector3Array()
	for L: Dictionary in ecm.get("layers", []):
		for o: Dictionary in L.get("objects", []):
			var p: PackedVector3Array = o["p"]
			var f: PackedInt32Array = o["f"]
			var n := f.size() / 4
			var base := v.size()
			v.resize(base + n * 8)
			for k in n:
				for j in 4:
					v[base + k * 8 + j * 2] = p[f[4 * k + j]]
					v[base + k * 8 + j * 2 + 1] = p[f[4 * k + (j + 1) % 4]]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	if not v.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, a)
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\nvoid vertex() { POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0); POSITION.z += 0.0015 * POSITION.w; }\nvoid fragment() { ALBEDO = vec3(0.1, 1.0, 0.75); }\n"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.name = "Cage"
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)


## Panels in a row, each scaled down: one picture.
func _side_by_side(imgs: Array) -> Image:
	var w := 0
	var h := 0
	var small: Array = []
	for im: Image in imgs:
		var c := im.duplicate() as Image
		c.convert(Image.FORMAT_RGB8)
		var k := 0.6 if imgs.size() <= 3 else 0.5
		c.resize(int(c.get_width() * k), int(c.get_height() * k), Image.INTERPOLATE_LANCZOS)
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


## The dungeons (dungeon_look.gd - the town's builder): each style built both ways, seen inside from its way in and
## from its deepest room, by its torches.
func _dungeons(vp: SubViewport, env: Environment, sun: DirectionalLight3D, cam: Camera3D, ground: Node3D) -> void:
	ground.visible = false
	var DL: GDScript = load("res://scripts/world/looks/dungeon_look.gd")
	var T: GDScript = load("res://scripts/world/life/cosmos_town.gd")
	var TE: GDScript = load("res://scripts/world/life/town_ec.gd")
	for st: String in ["dungeon", "cave", "labyrinth"]:
		Engine.set_meta("town_ec", false)
		var old: Dictionary = DL.call("make", st, 5)
		Engine.set_meta("town_ec", true)
		var ec: Dictionary = DL.call("make", st, 5)
		Engine.set_meta("town_ec", false)
		var start: Vector3 = ec["start"] if ec.get("start") is Vector3 else Vector3.ZERO
		var chest: Vector3 = ec["chest"] if ec.get("chest") is Vector3 else start + Vector3(8, 0, 8)
		var views := [["entry", start + Vector3(0, 1.7, 0), chest + Vector3(0, 1.0, 0)], ["deep", chest + Vector3(2.5, 2.2, 2.5), chest]]
		var shots := {}
		for mode in 3:
			var r: Dictionary = old if mode == 0 else ec
			var holder := Node3D.new()
			vp.add_child(holder)
			for key in ["mesh", "flames"]:
				var mi := MeshInstance3D.new()
				mi.mesh = r[key]
				mi.material_override = T.call("material", "cave" if st == "cave" else "dungeon")
				holder.add_child(mi)
			if mode == 2:
				Engine.set_meta("town_ec", false)
				var b0: Dictionary = DL.call("make", st, 5)
				var src: Array = (b0["mesh"] as ArrayMesh).surface_get_arrays(0)
				var cg: Dictionary = TE.call("cages", src, [], {"threads": true})
				_wire(holder, cg["ecm"])
			for p: Vector3 in r.get("lights", []):
				var l := OmniLight3D.new()
				l.position = p
				l.light_color = Color(1.0, 0.6, 0.3)
				l.light_energy = 2.5
				l.omni_range = 12.0
				holder.add_child(l)
			env.background_color = Color(0.0, 0.0, 0.0)
			env.ambient_light_color = Color(0.25, 0.22, 0.2)
			env.ambient_light_energy = 0.6
			sun.light_energy = 0.0
			for mi in holder.get_children():
				if mi is MeshInstance3D:
					(mi as MeshInstance3D).set_instance_shader_parameter("lamp_lit", 1.0)
			for v: Array in views:
				cam.position = v[1]
				cam.look_at(v[2] if (v[2] as Vector3).distance_to(v[1]) > 0.1 else (v[1] as Vector3) + Vector3(1, 0, 0), Vector3.UP)
				for i in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				if not shots.has(v[0]):
					shots[v[0]] = []
				(shots[v[0]] as Array).append(vp.get_texture().get_image())
			holder.queue_free()
			await process_frame
		for k: String in shots:
			_side_by_side(shots[k]).save_png(_out.path_join("dungeon_%s_%s.png" % [st, k]))
		print("%s: %d views" % [st, shots.size()])
