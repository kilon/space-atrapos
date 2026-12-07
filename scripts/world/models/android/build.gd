extends RefCounted
## A character put together (build.py's model() and export(), without Blender): its skin's parts (kit.gd) merged and
## skinned to the rig's bones, the clips (moves.gd) solved and baked (rig.gd), and the facts model.json held - as the
## node tree the old .glb imported as: root Node3D <id> > "Rig" > "Skeleton3D" > "Body" (+ "Detail") MeshInstance3Ds,
## and "AnimationPlayer" (its clips in the default library, tracks "Rig/Skeleton3D:<bone>" position / rotation
## (/ scale)). Its gear (the rifle, the labrys) as scenes of their own: the same skeleton, its mesh, no clips.
##
##   const Build := preload("res://scripts/world/models/android/build.gd")
##   Build.build(id, skin_script = null) -> {"scene": PackedScene, "info": Dictionary, "gear": {gear_id: {"scene", "info"}}}
##       id: an art id ("player" - the automaton - "pirate", "minoan"...; a gear id builds its owner and gives the
##       gear's; skin_script: its skin's code to use instead of the file's - Morpheas's copy as edited). Safe on a
##       worker thread: nodes made off the tree, packed at the end.
##   Build.motion(skin_name, skin, rig = null) -> {"rig", "clips", "frames", "anims", "facts"} - the clips alone.
## No class_name.

const Bones := preload("res://scripts/world/models/android/bones.gd")
const Rig := preload("res://scripts/world/models/android/rig.gd")
const Moves := preload("res://scripts/world/models/android/moves.gd")
const SRC := "res://scripts/world/models/android/"

## The art id -> its skin (build.py's {"automaton": "player"} the other way); every other id is its skin's name.
const SKIN_OF := {"player": "automaton"}
const GEAR_OWNER := {"rifle": "player", "minotaur_labrys": "minotaur"}
const ELEVATION := 22.0
const MUZZLE := Vector3(0.0, 0.785, 0.08)     # (the rifle's muzzle, the gun bone's axes)


static func skin_name(id: String) -> String:
	return SKIN_OF.get(id, id)


static func load_skin(name: String) -> Object:
	var path := SRC + "skins/" + name + ".gd"
	if not ResourceLoader.exists(path):
		return null
	return load(path).new()


# ---------------------------------------------------------------- the whole character

static func build(id: String, skin_script: GDScript = null) -> Dictionary:
	if GEAR_OWNER.has(id):
		return (build(GEAR_OWNER[id]).get("gear", {}) as Dictionary).get(id, {})
	var sname := skin_name(id)
	var skin: Object = skin_script.new() if skin_script != null else load_skin(sname)   # (Morpheas: its code as edited)
	if skin == null:
		push_error("build: no skin %s" % sname)
		return {}
	var times := {}
	var t0 := Time.get_ticks_usec()
	# The rig, then the parts on it (build.py model(): build_rig, the skin's build, bake_decals, rig_parts, merge_parts).
	var r = Rig.for_skin(skin)
	var k = load(SRC + "kit.gd").new()
	k.clear()
	k.REST = r.REST
	k.PARENT = r.PARENT
	var ex := {}
	for n in r.EXTRA:
		ex[n] = Bones.as_array(r.EXTRA[n])
	k.EXTRA = ex
	k.GUN_FOLD = r.GUN_FOLD
	k.POD = r.POD
	skin.build(k)
	k.bake_decals()
	k.rig_parts()
	var made: Array = k.merge_parts()
	if skin.has_method("merged"):       # (weights a skin sets on the merged parts: the Minoan apron, the cape band)
		skin.merged(k, made)
	times["parts"] = Time.get_ticks_usec() - t0
	# The parts the pauldrons are fitted against and the cloth is tried on (kit.py read them from the merged parts).
	for pn in ["Torso", "Arm.L", "Arm.R", r.CLOTH_PART]:
		var p = k.obj(pn)
		if p != null:
			r.set_part(pn, part_data(p.mesh))
	# The clips.
	var t1 := Time.get_ticks_usec()
	var mo := motion(sname, skin, r)
	times["clips"] = Time.get_ticks_usec() - t1
	times["fit"] = r.fit_stats.duplicate()
	# The meshes (build.py export(): the body, the detail layer, the gear - each its own).
	var t2 := Time.get_ticks_usec()
	var gear_def: Dictionary = Rig._sv(skin, "GEAR", {})
	var meshes: Dictionary = k.export_meshes(made, gear_def)
	var bone_index := {}
	for i in r.ORDER.size():
		bone_index[r.ORDER[i]] = i
	var mats := {}
	var ink: String = k.M.get("ink", "")
	var root := Node3D.new()
	root.name = id
	var rig_node := Node3D.new()
	rig_node.name = "Rig"
	root.add_child(rig_node)
	var sk := skeleton(r)
	rig_node.add_child(sk)
	var skn := skin_of(r)
	var used := {}
	var info := {"fps": Bones.FPS, "elevation": ELEVATION, "clips": mo["facts"],
			"overrides": {"parts": {}, "clips": {}, "problems": []}}
	var body = meshes["Body"]
	sk.add_child(mesh_node("Body", id + "_Body", body, bone_index, skn, mats, k.MATS))
	for m in body.mats:
		used[m] = true
	var tris := triangles(body)
	if meshes.get("Detail") != null:
		var det = meshes["Detail"]
		sk.add_child(mesh_node("Detail", id + "_Detail", det, bone_index, skn, mats, k.MATS))
		for m in det.mats:
			used[m] = true
		info["detail"] = triangles(det)
		tris += info["detail"]
	if ink != "":
		used[ink] = true
	var un: Array = used.keys()
	un.sort()
	info["materials"] = k.material_table(un)
	info["triangles"] = tris
	root.add_child(animation_player(mo["anims"]))
	_own(root, root)
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	# The gear: each a scene of its own - the character's skeleton, its mesh, no clips.
	var gear_out := {}
	var regions := {}
	for p in made:
		regions[p.name] = true
	var gids: Array = (meshes.get("gear", {}) as Dictionary).keys()
	gids.sort()
	if not gids.is_empty():
		info["gear"] = gids
	for g in gids:
		var gm = meshes["gear"][g]
		var cap: String = g.substr(0, 1).to_upper() + g.substr(1).to_lower()
		var node_name := cap + "_001" if regions.has(cap) else cap
		var groot := Node3D.new()
		groot.name = g
		var grig := Node3D.new()
		grig.name = "Rig"
		groot.add_child(grig)
		var gsk := skeleton(r)
		grig.add_child(gsk)
		gsk.add_child(mesh_node(node_name, g + "_" + node_name, gm, bone_index, skin_of(r), mats, k.MATS))
		_own(groot, groot)
		var gps := PackedScene.new()
		gps.pack(groot)
		groot.free()
		var gused := {}
		for m in gm.mats:
			gused[m] = true
		if ink != "":
			gused[ink] = true
		var gu: Array = gused.keys()
		gu.sort()
		var gb: Array = gm.groups.keys()
		gb.erase("ink")
		gb.sort()
		gear_out[g] = {"scene": gps, "info": {"kind": "gear", "for": [id], "bones": gb, "materials": k.material_table(gu),
				"triangles": triangles(gm), "fps": Bones.FPS, "clips": {}}}
	times["meshes"] = Time.get_ticks_usec() - t2
	times["all"] = Time.get_ticks_usec() - t0
	info["build_us"] = times
	return {"scene": ps, "info": info, "gear": gear_out}


## A merged part as rig.gd tries things out on it (its rest shape, armature space).
static func part_data(pm) -> Dictionary:
	return {"verts": pm.v, "faces": pm.f, "face_mat": pm.fm, "mat_names": pm.mats, "weights": pm.groups}


## The triangles a mesh draws (Blender's sum of a polygon's corners less 2).
static func triangles(pm) -> int:
	var n := 0
	for p in pm.f:
		n += (p as PackedInt32Array).size() - 2
	return n


## A skinned MeshInstance3D of a PolyMesh: a surface a material (the PolyMesh's slots in order), 4 bones a vertex.
static func mesh_node(name: String, mesh_name: String, pm, bone_index: Dictionary, skn: Skin, mats: Dictionary,
		records: Dictionary) -> MeshInstance3D:
	var am := ArrayMesh.new()
	am.resource_name = mesh_name
	var surfs: Dictionary = pm.surfaces(bone_index, true)
	for mname in pm.mats:
		if not surfs.has(mname):
			continue
		var s: Dictionary = surfs[mname]
		if (s["index"] as PackedInt32Array).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s["vertex"]
		arr[Mesh.ARRAY_NORMAL] = s["normal"]
		arr[Mesh.ARRAY_BONES] = s["bones"]
		arr[Mesh.ARRAY_WEIGHTS] = s["weights"]
		arr[Mesh.ARRAY_INDEX] = s["index"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var si := am.get_surface_count() - 1
		am.surface_set_name(si, mname)
		if not mats.has(mname):
			mats[mname] = material(mname, records.get(mname, {}))
		am.surface_set_material(si, mats[mname])
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = am
	mi.skin = skn
	mi.skeleton = NodePath("..")
	return mi


# ---------------------------------------------------------------- the clips

static func motion(sname: String, skin: Object, rig = null) -> Dictionary:
	var r = rig if rig != null else Rig.for_skin(skin)
	var mv = Moves.new(r)
	var clips: Dictionary = mv.clips(sname)
	var names: Array = clips.keys()
	var lists := []
	for name in names:
		lists.append(clips[name]["poses"])
	var baked: Array = r.bake_frames_all(lists)
	var frames := {}
	for i in names.size():
		frames[names[i]] = baked[i]
	var keep := keep_tracks(r, frames)
	var anims := {}
	for name in clips:
		anims[name] = r.bake(clips[name]["poses"], frames[name], keep)
	return {"rig": r, "clips": clips, "frames": frames, "anims": anims, "facts": clip_facts(r, clips)}


## The tracks the old export had: a bone's position / rotation / scale where it leaves its rest in some frame of some
## clip (the importer dropped the others).
static func keep_tracks(r, frames: Dictionary) -> Dictionary:
	var rl: Dictionary = r.rest_locals()
	var keep := {}
	for name in r.ORDER:
		var rest: Transform3D = rl[name]
		var rb := rest.basis.orthonormalized()
		var rs := rest.basis.get_scale()
		var extra: bool = r.EXTRA.has(name)
		for clip in frames:
			for fr in frames[clip]:
				var t: Transform3D = fr[name]
				if not keep.has(name + ":p") and t.origin.distance_to(rest.origin) > 1e-5:
					keep[name + ":p"] = true
				if not keep.has(name + ":r") and _turned(t.basis.orthonormalized(), rb, 1e-5):   # (float noise isn't a turn)
					keep[name + ":r"] = true
				if extra and not keep.has(name + ":s") and t.basis.get_scale().distance_to(rs) > 1e-5:
					keep[name + ":s"] = true
	return keep


static func _turned(a: Basis, b: Basis, tol: float) -> bool:
	return (a.x - b.x).length() > tol or (a.y - b.y).length() > tol or (a.z - b.z).length() > tol


static func _r4(v: float) -> float:
	return snappedf(v, 0.0001)


static func _v4(v: Vector3) -> Array:
	return [_r4(v.x), _r4(v.y), _r4(v.z)]


## model.json's clip facts (build.py export): n, loop, gun, marks, air a frame, points - the rifle's muzzle (the last
## frame), the hands at a "cast" / "hit" mark (Blender's axes, m), the crate's middle a frame ([x, up, forward]).
static func clip_facts(r, clips: Dictionary) -> Dictionary:
	var info := {}
	for cname in clips:
		var c: Dictionary = clips[cname]
		var poses: Array = c["poses"]
		var pts := {}
		if c.get("gun", false):
			var p: Dictionary = (poses[-1] as Dictionary).duplicate()
			p["air"] = 0.0
			var g: Transform3D = r.solve(p, false)["gun"]
			pts["muzzle"] = _v4(g * MUZZLE)
		for mark in ["cast", "hit"]:
			if (c.get("marks", {}) as Dictionary).has(mark) and not c.get("gun", false):
				var p: Dictionary = (poses[mini(poses.size() - 1, int(c["marks"][mark]) + 1)] as Dictionary).duplicate()
				p["air"] = 0.0
				var ms: Dictionary = r.solve(p, false)
				var hl: Vector3 = (ms["fingers.L"] as Transform3D).origin
				var hr: Vector3 = (ms["fingers.R"] as Transform3D).origin
				pts["hands"] = _v4((hl + hr) * 0.5)
				pts["handR"] = _v4(hr)
		if c.has("box"):
			var bx := []
			for b in c["box"]:
				bx.append([_r4(b.x), _r4(b.z), _r4(b.y)])
			pts["box"] = bx
		var air := []
		for p in poses:
			air.append(_r4(float(p.get("air", 0.0))))
		info[cname] = {"n": poses.size(), "loop": c.get("loop", false), "gun": c.get("gun", false), "marks": c.get("marks", {}),
				"air": air, "points": pts}
	return info


# ---------------------------------------------------------------- the nodes

## The Skeleton3D as the .glb imported it: the rig's bones in its order, each rest against its parent (a root's in the
## game's axes), posed at rest.
static func skeleton(r) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	var rl: Dictionary = r.rest_locals()
	var order: PackedStringArray = r.ORDER
	for name in order:
		sk.add_bone(name)
	for i in order.size():
		var name := order[i]
		var par: String = r.PARENT[name]
		if par != "":
			sk.set_bone_parent(i, order.find(par))
		var t: Transform3D = rl[name]
		sk.set_bone_rest(i, t)
		sk.set_bone_pose_position(i, t.origin)
		sk.set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())
		sk.set_bone_pose_scale(i, t.basis.get_scale())
	return sk


## The Skin: a bind a bone (by name, the skeleton's order), each the inverse of its rest in the game's space.
static func skin_of(r) -> Skin:
	var s := Skin.new()
	for name in r.ORDER:
		s.add_named_bind(name, Bones.to_godot(r.REST[name]).affine_inverse())
	return s


static func animation_player(anims: Dictionary) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	var names: Array = anims.keys()
	names.sort()
	for n in names:
		lib.add_animation(n, anims[n])
	ap.add_animation_library("", lib)
	return ap


## A material as the .glb carried it (the game swaps its own in by name): physically based, the recorded colour
## (sRGB), metal and roughness by name (kit.surface); a glow's emission at its strength.
static func material(name: String, fact: Dictionary) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = name
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var c: Array = fact.get("color", [0.5, 0.5, 0.5])
	var col := Color(c[0], c[1], c[2], 1.0)
	m.albedo_color = col
	if fact.get("kind", "") == "glow":
		m.metallic = 0.0
		m.roughness = 0.3
		var lin := col.srgb_to_linear()
		var s: float = float(fact.get("strength", 1.6)) * 2.0
		var mx := maxf(lin.r * s, maxf(lin.g * s, lin.b * s))
		if mx > 0.0:
			m.emission_enabled = true
			m.emission = Color(lin.r * s / mx, lin.g * s / mx, lin.b * s / mx).linear_to_srgb()
			m.emission_energy_multiplier = mx
	else:
		var mr := surface(name)
		m.metallic = mr.x
		m.roughness = mr.y
	return m


## kit.surface: a part's metal and roughness by its material's name (the same rules as Stage3D.surface_look).
static func surface(name: String) -> Vector2:
	var n := name.to_lower()
	for k in ["bone", "hide", "wing", "skin", "crest"]:
		if k in n:
			return Vector2(0.0, 0.7)
	for k in ["gold", "bronze", "gun", "trim"]:
		if k in n:
			return Vector2(0.9, 0.28)
	if "armor" in n or "armour" in n or "horn" in n or "blade" in n:
		return Vector2(0.55, 0.32)
	if "grey" in n or "red" in n or "navy" in n or "blue" in n:
		return Vector2(0.45, 0.38)
	if "joint" in n or "cable" in n or "claw" in n or "boot" in n:
		return Vector2(0.2, 0.6)
	for k in ["leather", "coat", "cape", "hat", "cloth", "quiver", "haft"]:
		if k in n:
			return Vector2(0.0, 0.75)
	return Vector2(0.4, 0.45)


static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)
