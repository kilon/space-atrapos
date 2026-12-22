extends RefCounted
## An item's picture taken of its own 3D model (2026-12-22 - before, flat drawings): the things you find and trade
## (loot_items_look), your weapons, helmets and arm guards (weapon_look / equipment_look, the automaton's rifle), the
## fitted devices and tools (device_look) - each under the same three lamps, cut out, on a faint glow of its kind's
## colour. Taken once: in a small viewport of its own world, one a frame, kept on disk (user://cache/item_pics) under a
## signature of the looks' code. Items.draw_icon asks picture(id): null till it's taken (or with no renderer) - the old
## drawing stands in, and the slots are told to draw again when it's in. No class_name (loaded by path: hot-reloaded).

const VERSION := 3
## The rifles share the automaton's rifle: each its own casing and light (material name's start -> which).
const RIFLES := {"pulse_carbine": [Color(0.3, 0.42, 0.52), Color(0.3, 0.9, 1.0)], "plasma_rifle": [Color(0.32, 0.16, 0.12), Color(1.0, 0.3, 0.1)],
	"rail_rifle": [Color(0.36, 0.38, 0.42), Color(0.75, 0.85, 1.0)], "cryo_rifle": [Color(0.62, 0.76, 0.86), Color(0.4, 0.75, 1.0)]}
## The fighting skills: the automaton itself at the height of the move - [clip, how far in (0..1), turned (degrees), how much of it from
## the top is shown (1: all)].
const MOVES := {"pygmachia": ["cross", 0.42, 48.0, 0.56], "pankration": ["knee", 0.5, 62.0], "laktisma": ["round", 0.5, 30.0], "sweep": ["sweep", 0.45, 40.0],
	"comet": ["flykick", 0.5, 65.0], "guard": ["guard", 0.5, 26.0, 0.56], "leap": ["leap", 0.4, 60.0]}
const PX := 384            # taken this big...
const OUT := 192           # ... cut to the thing and kept this big
const STALL := 4000
const MARGIN := 0.03       # (of the picture, round the thing)
const DIR := "user://cache/item_pics/"
const LOOT := "res://scripts/world/looks/loot_items_look.gd"
const DEVICE := "res://scripts/world/looks/device_look.gd"
const SIGNED := [LOOT, DEVICE, "res://scripts/world/looks/weapon_look.gd", "res://scripts/world/looks/equipment_look.gd",
	"res://scripts/world/ecurve/ec_materials.gd", "res://scripts/ui/item_render.gd"]
const GLOWING := ["cell", "chip", "coil", "canister", "orb", "gun", "vial"]
const RIFLE_TINT := ["laser_rifle", "pulse_carbine", "plasma_rifle", "rail_rifle", "cryo_rifle"]

static var _pics := {}       # what's pictured ("loot:vial|<colours>", "gear:labrys"...) -> Texture2D / null while it's made
static var _ask := {}        # the same -> the item ids waiting for it
static var _queue: Array = []
static var _busy := false
static var _sig := ""
static var _beat := 0        # (ms: the taking's last sign of life)


static func can() -> bool:
	return DisplayServer.get_name() != "headless"


## Item `id`'s picture, or null (not yet, or none).
static func picture(id: String) -> Texture2D:
	if not can():
		return null
	var key := key_of(id)
	if key == "":
		return null
	if _pics.has(key):
		if _pics[key] == null:
			_start()   # (a live reload cut it off: on again)
		if _pics[key] == null and _ask.has(key) and not (_ask[key] as Array).has(id):
			_ask[key].append(id)
		return _pics[key]
	var f := _file(key)
	if FileAccess.file_exists(f):
		Icons.CJ.touch(f)
		var img := Image.load_from_file(f)
		if img and not img.is_empty():
			img.generate_mipmaps()
			_pics[key] = ImageTexture.create_from_image(img)
			return _pics[key]
	_pics[key] = null
	_ask[key] = [id]
	_queue.append([key, id])
	_start()
	return null


## The taking under way - begun again when it stopped half way (its script reloaded under it: no sign of it for STALL ms).
static func _start() -> void:
	var now := Time.get_ticks_msec()
	if _busy and now - _beat < STALL:
		return
	if _busy:
		for key in _ask:
			if not _queue.any(func(j): return j[0] == key):
				_queue.append([key, _ask[key][0]])
	_busy = true
	_beat = now
	_work.call_deferred()


## Draws item `id` (its glow, its picture) in `rect`: false - no picture (yet).
static func draw(ci: CanvasItem, id: String, rect: Rect2, dim := false) -> bool:
	var t := picture(id)
	if t == null:
		return false
	var s := minf(rect.size.x, rect.size.y)
	var r := Rect2(rect.get_center() - Vector2(s, s) * 0.5, Vector2(s, s))
	var g := glow_of(id)
	ci.draw_texture_rect(_halo(), r.grow(s * 0.06), false, Color(g, 0.12 if dim else 0.42))
	ci.draw_texture_rect(t, r, false, Color(0.5, 0.48, 0.46, 0.55) if dim else Color.WHITE)
	return true


static func glow_of(id: String) -> Color:
	if Gear.is_gear(id):
		return Gear.QUALITY_COLORS[Gear.quality(id)]
	if Skills.is_skill(id):
		return Skills.school_color(Skills.id_of(id))
	if _is_loot(id):
		return (load(LOOT) as GDScript).call("glow_of", id)
	return NeonTheme.CYAN


static func _halo() -> Texture2D:
	if not _pics.has("|halo"):
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 0.9))
		gr.set_color(1, Color(1, 1, 1, 0.0))
		gr.add_point(0.5, Color(1, 1, 1, 0.32))
		var t := GradientTexture2D.new()
		t.gradient = gr
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_pics["|halo"] = t
	return _pics["|halo"]


## What's pictured for `id`: items alike share one ("" - it has no model).
static func key_of(id: String) -> String:
	if NavReports.is_report(id):
		return ""
	if MOVES.has(id.trim_prefix("skill:")) and Skills.is_skill(id):
		return "move:" + id.trim_prefix("skill:")
	var dev: GDScript = load(DEVICE)
	var sh := str(dev.call("shape_of", id))
	if sh != "":
		return "dev:%s:%s" % [sh, _cols(dev.call("colours_of", id))]
	if Gear.is_gear(id):
		var k := Gear.kind_of(id)
		if RIFLE_TINT.has(k) or load("res://scripts/world/looks/equipment_look.gd").has_look(k):
			return "gear:" + k
		return ""
	if id == "tool:rifle":
		return "gear:laser_rifle"
	if _is_loot(id):
		var look: GDScript = load(LOOT)
		return "loot:%s:%s" % [look.call("shape_of", id), _cols(look.call("colours_of", id))]
	return ""


## A thing with a loot model: the trade goods, the plain items, and the guns' rounds (added to the catalogue at run time).
static func _is_loot(id: String) -> bool:
	return TradeGoods.GOODS.has(id) or Items.BASE_ITEMS.has(id) or id == "credits" or id.begins_with("frag:") \
		or str((Items.ITEMS.get(id, {}) as Dictionary).get("kind", "")) == "ammo"


static func _cols(a: Array) -> String:
	return "%s:%s" % [(a[0] as Color).to_html(false), (a[1] as Color).to_html(false)]


static func _file(key: String) -> String:
	if _sig == "":
		var s := str(VERSION)
		for p: String in SIGNED:
			s += FileAccess.get_md5(p) if FileAccess.file_exists(p) else str(ProjectSettings.get_setting("application/config/version", ""))
		_sig = s.md5_text().substr(0, 10)
	return "%s%s_%s.png" % [DIR, _sig, key.md5_text().substr(0, 16)]


## The code of a look changed (a live edit): every picture taken again.
static func clear() -> void:
	_sig = ""
	_pics.clear()
	_ask.clear()


# --- Taking them ----------------------------------------------------------------------------

static func _work() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		_busy = false
		return
	var old := tree.root.get_node_or_null("ItemStudio")
	if old:
		old.free()
	var vp := SubViewport.new()
	vp.name = "ItemStudio"
	vp.size = Vector2i(PX, PX)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_studio(vp)
	tree.root.add_child(vp)
	var stage: Node3D = vp.get_node("Stage")
	var again := 0
	while not _queue.is_empty():
		_beat = Time.get_ticks_msec()
		var j: Array = _queue.pop_front()
		var holder := Node3D.new()
		stage.add_child(holder)
		var st := _model(holder, str(j[0]), str(j[1]))   # (1: there; 0: still being made on a worker; -1: none)
		if st <= 0:
			holder.free()
			if st == 0:
				_queue.append(j)
				again += 1
				if again >= _queue.size():
					again = 0
					await tree.create_timer(0.05).timeout
			continue
		again = 0
		_frame(vp.get_node("Stage/Cam"), holder)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw   # (its materials' shader in, its reflections)
		var img := vp.get_texture().get_image()
		var shown := float(holder.get_meta("shown", 1.0))
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		holder.queue_free()
		if img and not img.is_empty():
			var key := str(j[0])
			var f := _file(key)
			Icons.tasks.append(WorkerThreadPool.add_task(func():
				var out := _cut(img, shown)
				DirAccess.make_dir_recursive_absolute(DIR)
				out.save_png(f)
				out.generate_mipmaps()
				_done.call_deferred(key, out)))
	vp.queue_free()
	_busy = false


static func _done(key: String, img: Image) -> void:
	_pics[key] = ImageTexture.create_from_image(img)
	var ids: Array = _ask.get(key, [])
	_ask.erase(key)
	load("res://scripts/sim/items.gd").call("icon_redo", ids)


## The picture cut to what's in it, square, a margin round it.
static func _cut(img: Image, shown := 1.0) -> Image:
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var u := img.get_used_rect()
	if u.size.x < 2 or u.size.y < 2:
		return Image.create(OUT, OUT, false, Image.FORMAT_RGBA8)
	if shown < 1.0:   # (its upper part alone)
		u.size.y = int(u.size.y * shown)
		var up := img.get_region(u)
		var w := up.get_used_rect()
		u = Rect2i(u.position + w.position, w.size)
	var side := maxi(u.size.x, u.size.y)
	side += int(side * MARGIN * 2.0)
	var sq := Image.create(side, side, false, Image.FORMAT_RGBA8)
	sq.blit_rect(img, u, (Vector2i(side, side) - u.size) / 2)
	sq.fix_alpha_edges()
	sq.resize(OUT, OUT, Image.INTERPOLATE_LANCZOS if side > OUT else Image.INTERPOLATE_CUBIC)
	_lift(sq)   # (once it's small: a pixel at a time)
	return sq


## A picture darker than the slots behind it can carry (black guns) brightened to be seen, its darks most.
static func _lift(img: Image) -> void:
	var small := img.duplicate() as Image
	small.resize(32, 32, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	var n := 0.0
	for y in 32:
		for x in 32:
			var c := small.get_pixel(x, y)
			sum += c.get_luminance() * c.a
			n += c.a
	var mean := sum / maxf(n, 0.001)
	if n > 1.0 and mean < 0.34:
		var g := clampf(log(0.4) / log(maxf(mean, 0.02)), 0.45, 1.0)
		var d := img.get_data()
		var lut := PackedByteArray()
		for i in 256:
			lut.append(roundi(pow(i / 255.0, g) * 255.0))
		for i in range(0, d.size(), 4):
			if d[i + 3] > 0:
				d[i] = lut[d[i]]
				d[i + 1] = lut[d[i + 1]]
				d[i + 2] = lut[d[i + 2]]
		img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)


## The studio: a warm lamp up at the left, a cool fill, a rim light behind, a dim room mirrored in the metal.
static func _studio(vp: SubViewport) -> void:
	var stage := Node3D.new()
	stage.name = "Stage"
	vp.add_child(stage)
	for l in [[Vector3(-42, -38, 0), Color(1.0, 0.95, 0.88), 1.35], [Vector3(-12, 62, 0), Color(0.62, 0.78, 1.0), 0.4], [Vector3(-28, 165, 0), Color(1.0, 0.72, 0.42), 1.9]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		d.shadow_enabled = l[2] == 1.35
		d.directional_shadow_max_distance = 8.0
		stage.add_child(d)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var ps := ProceduralSkyMaterial.new()
	ps.sky_top_color = Color(0.75, 0.74, 0.72)
	ps.sky_horizon_color = Color(0.2, 0.19, 0.19)
	ps.ground_horizon_color = Color(0.16, 0.12, 0.09)
	ps.ground_bottom_color = Color(0.34, 0.22, 0.12)
	sky.sky_material = ps
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.fov = 22.0
	stage.add_child(cam)
	cam.current = true


## The camera so all of `holder` is in the picture, from the front and a little above.
static func _frame(cam: Camera3D, holder: Node3D) -> void:
	var c := Vector3.ZERO
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var pts := PackedVector3Array()
	for n in holder.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := mi.transform
		var p := mi.get_parent()
		while p != holder:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		xf = holder.transform * xf
		var bb := mi.mesh.get_aabb()
		for k in 8:
			var q := xf * bb.get_endpoint(k)
			pts.append(q)
			lo = lo.min(q)
			hi = hi.max(q)
	c = (lo + hi) * 0.5
	var r := 0.001
	for q in pts:
		r = maxf(r, q.distance_to(c))
	var top := float(holder.get_meta("top", 1.0))
	if top < 1.0:   # (only its upper right end)
		c = Vector3(lerpf(hi.x, lo.x, top * 0.5), lerpf(hi.y, lo.y, top * 0.5), c.z)
		r *= top
	var dist := r / sin(deg_to_rad(cam.fov * 0.5)) * 0.98
	var pitch := float(holder.get_meta("pitch", 24.0))
	var dir := Basis(Vector3.RIGHT, deg_to_rad(-pitch)) * Vector3(0, 0, 1)
	cam.position = c + dir * dist
	cam.look_at(c, Vector3.UP)
	cam.near = maxf(0.005, dist * 0.2)
	cam.far = dist * 3.0


## Item `id`'s model under `holder`, turned as it's pictured.
static func _model(holder: Node3D, key: String, id: String) -> int:
	if key.begins_with("move:"):
		return _move(holder, key.substr(5))
	if key.begins_with("gear:"):
		return _gear(holder, key.substr(5))
	var lootm: GDScript = load("res://scripts/world/life/cosmos_loot.gd")
	var sh := key.get_slice(":", 1)
	var dev := key.begins_with("dev:")
	var m: Mesh = lootm.call("item_mesh", sh) if not dev else device_mesh(sh)
	if m == null:
		return 0
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = _lit(lootm.call("item_material", id) if not dev else device_material(id), dev or GLOWING.has(sh))
	holder.add_child(mi)
	var view: Array = load(DEVICE).call("view_of", sh) if dev else [-32.0, 24.0]
	mi.rotation_degrees.y = view[0]
	holder.set_meta("pitch", view[1])
	return 1


## The automaton in a move, no weapon in its hands.
static func _move(holder: Node3D, id: String) -> int:
	var ps := Stage3D.gear_scene("player")
	if ps == null:
		return 0
	var r := ps.instantiate() as Node3D
	holder.add_child(r)
	CosmosModels.apply(r, "player")
	var ap := r.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var mv: Array = MOVES[id]
	if ap:
		for lib in ap.get_animation_list():
			if str(lib).get_file() == str(mv[0]):
				ap.play(lib)
				ap.seek(ap.get_animation(lib).length * float(mv[1]), true)
				ap.pause()
				break
	r.rotation_degrees.y = float(mv[2])
	if mv.size() > 3:
		holder.set_meta("shown", mv[3])
	holder.set_meta("pitch", 10.0)
	return 1


## A weapon / piece of armour: the very model that's worn.
static func _gear(holder: Node3D, kind: String) -> int:
	var turn := Node3D.new()
	holder.add_child(turn)
	if RIFLE_TINT.has(kind):
		var found := false
		for g in Stage3D.info("player").get("gear", []):
			var gid := str(g)
			if str(Stage3D.info(gid).get("socket", "")) != "gun":
				continue
			var ps := Stage3D.gear_scene(gid)
			if ps == null:
				return 0
			var r := ps.instantiate()
			for n in r.find_children("*", "MeshInstance3D", true, false):
				var p := n as MeshInstance3D
				if p.mesh == null:
					continue
				var mi := MeshInstance3D.new()
				mi.mesh = p.mesh
				turn.add_child(mi)
				var mats := Stage3D.materials(gid, p.mesh)
				for i in mats.size():
					mi.set_surface_override_material(i, _rifle_mat(mats[i], p.mesh.surface_get_name(i), kind))
				found = true
			r.free()
			break
		if not found:
			return 0
		_as_gun(holder, turn)
		return 1
	if kind.ends_with("_field"):   # (a field shows full on; its emitter on the arm behind)
		turn.rotation_degrees.y = 62.0
	var look_script: GDScript = load("res://scripts/world/looks/equipment_look.gd")
	var rig: GDScript = load("res://scripts/world/models/equip_rig.gd")
	var look: Dictionary = rig.call("look_of", "player", kind)
	var gun := false
	for part: Dictionary in look.get("parts", []):
		var arr: Array = part["arrays"]
		if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		var fmt := 0
		if arr.size() > Mesh.ARRAY_CUSTOM0 and arr[Mesh.ARRAY_CUSTOM0] != null:
			fmt |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if arr.size() > Mesh.ARRAY_CUSTOM1 and arr[Mesh.ARRAY_CUSTOM1] != null:
			fmt |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = rig.call("field_material") if bool(part.get("field", false)) else rig.call("material")
		var bone := str(part["bone"])
		gun = gun or bone == "gun"
		if bone != "gun":
			var rest: Transform3D = look_script.get("REST").get(bone, Transform3D.IDENTITY)
			mi.transform = rest
			if kind.contains("vambraces"):   # (the pair closer together than on his arms)
				mi.position.x *= 0.42
		turn.add_child(mi)
	if turn.get_child_count() == 0:
		return -1
	if gun:
		_as_gun(holder, turn)
		if kind.ends_with("_spear"):   # (its head and the haft behind it: whole, it's a line)
			holder.set_meta("top", 0.3)
	elif kind.ends_with("_field"):
		holder.set_meta("pitch", 6.0)
	elif kind.contains("vambraces"):
		turn.basis = Basis(Vector3.BACK, 0.5) * Basis(Vector3.UP, -0.5)
		holder.set_meta("pitch", 14.0)
	else:
		turn.rotation_degrees.y = 38.0 if kind.contains("helmet") else -28.0
		holder.set_meta("pitch", 12.0)
	return 1


static func _rifle_mat(m: Material, slot: String, kind: String) -> Material:
	if not RIFLES.has(kind) or not (m is ShaderMaterial):
		return m
	var cs: Array = RIFLES[kind]
	var c := m.duplicate() as ShaderMaterial
	if slot.begins_with("AUT_Armor") or slot.begins_with("AUT_Grey"):
		c.set_shader_parameter("albedo", cs[0])
	elif slot.begins_with("AUT_Glow") or slot.begins_with("AUT_GunOrange") or slot.begins_with("AUT_Red"):
		c.set_shader_parameter("albedo", cs[1])
		if slot.begins_with("AUT_Glow"):
			c.set_shader_parameter("emission", (cs[1] as Color) * 1.2)
	else:
		return m
	return c


## A held thing (the gun bone's space: +Y along the barrel, +Z its top) side on, its muzzle up to the right.
static func _as_gun(holder: Node3D, turn: Node3D) -> void:
	var side := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	turn.basis = Basis(Vector3(0, 0, 1), deg_to_rad(33.0)) * Basis(Vector3(0, 1, 0), deg_to_rad(-24.0)) * side
	holder.set_meta("pitch", 8.0)


## A device's mesh (built on a worker: null till it's in) and its material - as the loot's.
static func device_mesh(shape: String) -> Mesh:
	if not Engine.has_meta("device_meshes"):
		Engine.set_meta("device_meshes", {})
	var all: Dictionary = Engine.get_meta("device_meshes")
	var st: Dictionary = all.get(shape, {})
	if st.has("mesh"):
		return st["mesh"]
	var ecb: GDScript = load("res://scripts/world/ecurve/ec_build.gd")
	if not st.has("job"):
		st["job"] = ecb.call("build", load(DEVICE), 1, {"shape": shape}, {}, {"asset": "devices", "threads": false})
		all[shape] = st
		return null
	if not ecb.call("done", st["job"]):
		return null
	var job: Dictionary = st["job"]
	st["mesh"] = (job["result"] as Dictionary).get("body") if str(job["state"]) == "done" else null
	if st["mesh"] == null:
		push_error("ItemRender: the %s didn't build: %s" % [shape, job["error"]])
		st["mesh"] = BoxMesh.new()
	st.erase("job")
	return st["mesh"]


## The picture's own copy of a material: its light's colour kept (a lamp in the game burns to white on a picture).
static func _lit(m: ShaderMaterial, glowing: bool) -> ShaderMaterial:
	if not glowing:
		return m
	var c := m.duplicate() as ShaderMaterial
	var a: Color = m.get_shader_parameter("p_accent")
	a.s = minf(1.0, a.s * 1.15 + 0.05)
	c.set_shader_parameter("p_accent", Color(a.r * 0.66, a.g * 0.66, a.b * 0.66))
	return c


static func device_material(id: String) -> ShaderMaterial:
	var cs: Array = load(DEVICE).call("colours_of", id)
	var m: ShaderMaterial = load("res://scripts/world/ecurve/ec_materials.gd").call("make_palette", "minoa", "hull")
	m.set_shader_parameter("p_main", cs[0])
	m.set_shader_parameter("p_accent", cs[1])
	m.set_shader_parameter("wear", 0.0)
	return m
