extends SceneTree
## Pictures of the characters and their gear, the old build beside the ECurve quad cages (a development tool - track D7,
## scripts/world/models/android/ec/char_ec.gd): each id built both ways (build.gd, the Engine meta "char_ec" off / on),
## posed in a resting clip and an action clip (gear: at rest and in a clip of its own), three panels a picture - old |
## EC | EC with the cage's quads drawn over it (lines skinned on the same skeleton, so the wire follows the pose) - a
## PNG a pose into --out, and a line of numbers each (times, triangles, the cage) into <out>/numbers.json. In a window:
##   godot --path . -s tools/char_sheet.gd -- --bot --mute --out=DIR [ids...]   (no ids: every character and the gear)

const IDS := ["player", "pirate", "kilon", "minoan", "guard", "athenian", "spartan", "mycenaean", "ionian", "cycladic",
	"skeleton", "demon", "minotaur", "rifle", "minotaur_labrys"]
## [rest clip, action clip] by id (the first that exists).
const REST := ["idle", "guard", "throne_idle"]
const ACTION := {"minotaur": "axe_swing", "demon": "hook", "skeleton": "hook"}
const W := 560
const H := 760

var _out := "user://char_sheet"
var _numbers := {}


func _initialize() -> void:
	_run()


func _run() -> void:
	var want: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif not a.begins_with("--"):
			want.append(a)
	if want.is_empty():
		want = IDS
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 3:
		await process_frame
	var B: GDScript = load("res://scripts/world/models/android/build.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.17, 0.2)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.52, 0.58)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 30, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, 200, 0)
	fill.light_energy = 0.45
	vp.add_child(fill)
	var cam := Camera3D.new()
	cam.fov = 32.0
	vp.add_child(cam)
	cam.current = true
	var holder := Node3D.new()
	vp.add_child(holder)
	for id: String in want:
		Engine.set_meta("char_ec", false)
		var t0 := Time.get_ticks_usec()
		var old: Dictionary = B.build(id)
		var t1 := Time.get_ticks_usec()
		Engine.set_meta("char_ec", true)
		var ec: Dictionary = B.build(id)
		var t2 := Time.get_ticks_usec()
		Engine.set_meta("char_ec", false)
		if old.is_empty() or ec.is_empty():
			printerr("char_sheet: %s couldn't be made" % id)
			continue
		_numbers[id] = {"old_ms": (t1 - t0) / 1000.0, "ec_ms": (t2 - t1) / 1000.0, "old_tris": old["info"]["triangles"],
			"ec_tris": ec["info"]["triangles"], "ec": ec["info"].get("ec", {})}
		print("char_sheet: %s old %.0f ms, ec %.0f ms" % [id, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0])
		var gear := str(old["info"].get("kind", "")) == "gear"
		var clips := _clips(id, old["info"], gear)
		for c: String in clips:
			var panels: Array = []
			for mode in 3:
				var made: Dictionary = old if mode == 0 else ec
				var n: Node3D = (made["scene"] as PackedScene).instantiate()
				holder.add_child(n)
				if mode == 2:
					_wire(n, made["ecm"])
				_pose(n, c)
				await process_frame
				await process_frame
				_frame(cam, n, gear)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				panels.append(vp.get_texture().get_image())
				n.free()
			var img := _side_by_side(panels)
			img.save_png(_out.path_join("%s_%s.png" % [id, c if c != "" else "rest"]))
	var f := FileAccess.open(_out.path_join("numbers.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_numbers, "\t"))
	f.close()
	print("char_sheet: done -> %s" % _out)
	quit(0)


## The clips to pose: a character's rest and action ones; a gear's rest ("") and its first clip.
func _clips(id: String, info: Dictionary, gear: bool) -> Array:
	var have: Dictionary = info.get("clips", {})
	if gear:
		var out := [""]
		if not have.is_empty():
			var ks := have.keys()
			ks.sort()
			out.append(str(ks[0]))
		return out
	var out: Array = []
	for c in REST:
		if have.has(c):
			out.append(c)
			break
	var act: String = ACTION.get(id, "hook")
	out.append(act if have.has(act) else "jab")
	return out


func _pose(n: Node, clip: String) -> void:
	var ap := n.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap == null or clip == "" or not ap.has_animation(clip):
		return
	var a := ap.get_animation(clip)
	ap.play(clip)
	var t := a.length * 0.45
	var mk: Variant = null
	ap.seek(t, true)
	ap.pause()


## The camera on the model's meshes (three-quarters from its front: +Z in Godot).
func _frame(cam: Camera3D, n: Node3D, gear: bool) -> void:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.name == "Wire":
			continue
		var b := mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if gear:
		var c := box.get_center()
		var r := box.size.length() * 0.5
		cam.position = c + Vector3(0.9, 0.5, 1.4).normalized() * r * 3.6
		cam.look_at(c)
	else:
		var c := Vector3(0.0, 0.95, 0.0)
		cam.position = c + Vector3(1.1, 0.35, 3.0).normalized() * 4.4
		cam.look_at(c)


## The cage's quads as lines, skinned on the model's skeleton (each point's bones as the object's), a hair proud.
func _wire(n: Node, ecm: Dictionary) -> void:
	var sk := n.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if sk == null:
		return
	var body: MeshInstance3D = null
	for c in sk.get_children():
		if c is MeshInstance3D:
			body = c
			break
	var order: PackedStringArray = ecm.get("rig", {}).get("bones", PackedStringArray())
	var V := PackedVector3Array()
	var BO := PackedInt32Array()
	var WO := PackedFloat32Array()
	for L: Dictionary in ecm["layers"]:
		for o: Dictionary in L["objects"]:
			var p: PackedVector3Array = o["p"]
			var f: PackedInt32Array = o["f"]
			var nr := PackedVector3Array()
			nr.resize(p.size())
			for fi in f.size() / 4:
				var a := p[f[fi * 4]]
				var nn := (p[f[fi * 4 + 2]] - a).cross(p[f[fi * 4 + 3]] - p[f[fi * 4 + 1]])
				for s in 4:
					nr[f[fi * 4 + s]] += nn
			var rb := order.find(str(o.get("bone", "")))
			var wb: PackedInt32Array = o.get("wb", PackedInt32Array())
			var ww: PackedFloat32Array = o.get("ww", PackedFloat32Array())
			var ob: PackedStringArray = o.get("bones", PackedStringArray())
			var seen := {}
			for fi in f.size() / 4:
				for s in 4:
					var a := f[fi * 4 + s]
					var b := f[fi * 4 + (s + 1) % 4]
					var k := Vector2i(mini(a, b), maxi(a, b))
					if seen.has(k):
						continue
					seen[k] = true
					for x in [a, b]:
						V.append(p[x] + nr[x].normalized() * 0.0012)
						for c in 4:
							if rb >= 0:
								BO.append(rb if c == 0 else 0)
								WO.append(1.0 if c == 0 else 0.0)
							elif wb.size() > x * 4:
								BO.append(maxi(0, order.find(ob[wb[x * 4 + c]])) if wb[x * 4 + c] < ob.size() else 0)
								WO.append(ww[x * 4 + c])
							else:
								BO.append(0)
								WO.append(1.0 if c == 0 else 0.0)
	if V.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_BONES] = BO
	arr[Mesh.ARRAY_WEIGHTS] = WO
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.1, 1.0, 0.45)
	am.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = "Wire"
	mi.mesh = am
	if body != null:
		mi.skin = body.skin
	sk.add_child(mi)
	mi.skeleton = NodePath("..")


func _side_by_side(imgs: Array) -> Image:
	var out := Image.create(W * imgs.size() + 4 * (imgs.size() - 1), H, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.05, 0.05, 0.06))
	for i in imgs.size():
		var im: Image = imgs[i]
		im.convert(Image.FORMAT_RGBA8)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(i * (W + 4), 0))
	return out
