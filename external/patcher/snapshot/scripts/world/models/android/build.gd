extends RefCounted
## A character put together (build.py's model() and export(), without Blender): its skin's parts (kit.gd) merged and
## skinned to the rig's bones, the clips (moves.gd) solved and baked (rig.gd), and the facts model.json held - as the
## node tree the old .glb imported as: root Node3D <id> > "Rig" > "Skeleton3D" > "Body" (+ "Detail") MeshInstance3Ds,
## and "AnimationPlayer" (its clips in the default library, tracks "Rig/Skeleton3D:<bone>" position / rotation
## (/ scale)).
## Its gear - every weapon and carried piece (GEAR: the rifles, the bow, the quiver, the labryses) - is an asset of its
## own, made apart from the character by a maker of its own (weapons/<name>.gd) with its wearer's palette and makers:
## root Node3D <gear id> > "Rig" > "Skeleton3D" (its OWN bones: the root - "grip", where it's held - and its moving
## pieces: a magazine, a stock, a bow's limbs and string, an axe's head) > its mesh, in the weapon's space (the root at
## the origin: x its side, y the muzzle / haft, z its top), and "AnimationPlayer" with its own clips (fold, reload,
## draw). The game puts it on a character at run time on a socket bone (its facts' "socket": "gun" in the hands, "chest"
## on the back, the Minotaur's "labrys") - CosmosModels.gear_parts: the root on the socket, a piece on the wearer's bone
## of the same name if it has one (the automaton's folding rifle), else riding the socket.
##
##   const Build := preload("res://scripts/world/models/android/build.gd")
##   Build.build(id, skin_script = null, maker = null) -> {"scene": PackedScene, "info": Dictionary}
##       id: an art id ("player" - the automaton - "pirate", "minoan"...) or a gear id ("rifle", "minoan_bow"...);
##       skin_script: its skin's code to use instead of the file's - Morpheas's copy as edited; maker: a gear's
##       maker (weapons/<name>.gd) as edited. Safe on a worker thread: nodes made off the tree, packed at the end.
##   Build.gear_of(id) -> the gear a character carries.
##   Build.motion(skin_name, skin, rig = null) -> {"rig", "clips", "frames", "anims", "facts"} - the clips alone.
## No class_name.

const Bones := preload("res://scripts/world/models/android/bones.gd")
const Rig := preload("res://scripts/world/models/android/rig.gd")
const Moves := preload("res://scripts/world/models/android/moves.gd")
const SRC := "res://scripts/world/models/android/"

## The art id -> its skin (build.py's {"automaton": "player"} the other way); every other id is its skin's name.
const SKIN_OF := {"player": "automaton"}
## Every gear: [its maker (weapons/<name>.gd), the art id it's made for - whose skin's palette and makers it's made
## with, and who carries it]. (Characters.GEAR_OF: the same, gear -> wearer.)
const GEAR := {
	"rifle": ["rifle", "player"],
	"pirate_rifle": ["pirate_rifle", "pirate"],
	"minotaur_labrys": ["minotaur_labrys", "minotaur"],
	"minoan_rifle": ["minoan_rifle", "minoan"], "minoan_bow": ["minoan_bow", "minoan"],
	"minoan_quiver": ["minoan_quiver", "minoan"], "minoan_axe": ["minoan_axe", "minoan"],
	"guard_rifle": ["minoan_rifle", "guard"], "athenian_rifle": ["minoan_rifle", "athenian"],
	"spartan_rifle": ["minoan_rifle", "spartan"], "mycenaean_rifle": ["minoan_rifle", "mycenaean"],
	"ionian_rifle": ["minoan_rifle", "ionian"], "cycladic_rifle": ["minoan_rifle", "cycladic"],
	"fishing_rod": ["fishing_rod", "player", "held"],
}
const ELEVATION := 22.0
const MUZZLE := Vector3(0.0, 0.785, 0.08)     # (the rifle's muzzle, the gun bone's axes)


static func skin_name(id: String) -> String:
	return SKIN_OF.get(id, id)


## The gear character `id` carries (GEAR's for it - not what it only holds now and then: held_of), sorted.
static func gear_of(id: String) -> Array:
	var out: Array = []
	for g in GEAR:
		if str(GEAR[g][1]) == id and not _held(g):
			out.append(g)
	out.sort()
	return out


## The gear made for character `id` that's only in its hands now and then (GEAR's third word "held": the fishing
## rod) - never merged onto it; the game puts it in the hand while it's used (cosmos_fishing.gd).
static func held_of(id: String) -> Array:
	var out: Array = []
	for g in GEAR:
		if str(GEAR[g][1]) == id and _held(g):
			out.append(g)
	out.sort()
	return out


static func _held(g: String) -> bool:
	return (GEAR[g] as Array).size() > 2 and str(GEAR[g][2]) == "held"


## A gear's maker (weapons/<name>.gd).
static func weapon_script(gid: String) -> GDScript:
	return load(SRC + "weapons/%s.gd" % GEAR[gid][0]) if GEAR.has(gid) else null


static func load_skin(name: String) -> Object:
	var path := SRC + "skins/" + name + ".gd"
	if not ResourceLoader.exists(path):
		return null
	return load(path).new()


# ---------------------------------------------------------------- the whole character

static func build(id: String, skin_script: GDScript = null, maker: GDScript = null) -> Dictionary:
	if GEAR.has(id):
		return build_gear(id, maker, skin_script)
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
	var meshes: Dictionary = k.export_meshes(made)   # (its gear: assets of their own - build_gear)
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
	var ec := {}   # (the ECurve quad cages - char_ec.gd, switched off by default: layer id -> [name, cage])
	var bn := node_of("Body", id + "_Body", body, bone_index, skn, mats, k.MATS, "body", ec)
	sk.add_child(bn)
	for m in body.mats:
		used[m] = true
	var tris := triangles(body) if ec.is_empty() else int(ec["body"][1]["stats"]["tris"])
	if meshes.get("Detail") != null:
		var det = meshes["Detail"]
		var dn := node_of("Detail", id + "_Detail", det, bone_index, skn, mats, k.MATS, "detail", ec)
		sk.add_child(dn)
		for m in det.mats:
			used[m] = true
		info["detail"] = triangles(det) if ec.is_empty() else int(ec["detail"][1]["stats"]["tris"])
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
	var gl := gear_of(id)
	if not gl.is_empty():
		info["gear"] = gl
	var hl := held_of(id)
	if not hl.is_empty():
		info["held"] = hl
	times["meshes"] = Time.get_ticks_usec() - t2
	times["all"] = Time.get_ticks_usec() - t0
	info["build_us"] = times
	if not ec.is_empty():
		info["ec"] = _ec_facts(ec)
		return {"scene": ps, "info": info, "ecm": _ec_model(id, ec, r.ORDER)}
	return {"scene": ps, "info": info}


# ---------------------------------------------------------------- a gear (a weapon, a quiver): an asset of its own

## Gear `gid` made by its maker (`maker`: as edited, else weapons/<name>.gd) with its wearer's palette and makers
## (`skin_script`: as edited, else the wearer's skin) - on its own skeleton (the maker's ROOT and bones()), in its own
## space (the wearer's SOCKET bone's at rest: its root at the origin), with its own clips (CLIPS, pose()).
## {"scene", "info": {kind "gear", for, socket, root, bones, materials, triangles, fps, clips, weapon}}.
static func build_gear(gid: String, maker: GDScript = null, skin_script: GDScript = null) -> Dictionary:
	if not GEAR.has(gid):
		return {}
	var W: GDScript = maker if maker != null else weapon_script(gid)
	var wearer: String = GEAR[gid][1]
	var skin: Object = skin_script.new() if skin_script != null else load_skin(skin_name(wearer))
	if W == null or skin == null:
		push_error("build_gear: %s can't be made" % gid)
		return {}
	var t0 := Time.get_ticks_usec()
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
	skin.materials(k)
	var socket: String = W.SOCKET
	var root_name: String = W.ROOT
	W.make(skin, k)
	k.bake_decals()
	k.rig_parts()
	# Its parts joined, each on its bone (the socket's parts on the root).
	var pm = k.poly()
	for name in k.OBJECTS.keys():
		var ob = k.OBJECTS[name]
		if not ob.rigged or ob.bone == null:
			continue
		var me = ob.world()
		if me == ob.mesh:
			me = me.copy()
		var b := str(ob.bone)
		me.set_group(root_name if b == socket else b, 1.0)
		pm.append(me)
	# Into its own space: the socket bone's (its rest - Blender's axes and the bone's are the same frame in Godot: the
	# mesh turned back by what surfaces() turns it).
	pm.transform((r.REST[socket] as Transform3D).affine_inverse())
	if W.get_script_method_list().any(func(d): return d["name"] == "weights"):
		W.weights(pm)
	pm.transform(Transform3D(Bones.TO_GODOT.inverse(), Vector3.ZERO))
	var bones: Dictionary = W.bones(skin, r)
	var order := gear_order(root_name, bones)
	var bone_index := {}
	for i in order.size():
		bone_index[order[i]] = i
	var mats := {}
	var root := Node3D.new()
	root.name = gid
	var rig_node := Node3D.new()
	rig_node.name = "Rig"
	root.add_child(rig_node)
	var sk := gear_skeleton(order, bones)
	rig_node.add_child(sk)
	var node_name: String = "".join(Array(gid.split("_")).map(func(w): return str(w).capitalize()))
	var ec := {}
	var gn := node_of(node_name, gid + "_" + node_name, pm, bone_index, gear_skin(order, bones), mats, k.MATS, "part:" + gid, ec)
	sk.add_child(gn)
	var clips: Dictionary = W.CLIPS
	var facts := {}
	if not clips.is_empty():
		root.add_child(gear_player(order, bones, clips, func(c: String, t: float) -> Dictionary: return W.pose(c, t, skin, r)))
		for c in clips:
			facts[c] = {"n": int(round(float(clips[c][0]) * Bones.FPS)) + 1, "loop": bool(clips[c][1]), "gun": false, "marks": {}, "air": [], "points": {}}
	_own(root, root)
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	var used: Array = pm.mats.duplicate()
	used.sort()
	var info := {"kind": "gear", "for": [wearer], "socket": socket, "root": root_name, "bones": order, "weapon": str(GEAR[gid][0]),
			"materials": k.material_table(used), "triangles": triangles(pm) if ec.is_empty() else int(ec["part:" + gid][1]["stats"]["tris"]),
			"fps": Bones.FPS, "clips": facts, "build_us": {"all": Time.get_ticks_usec() - t0}}
	if not ec.is_empty():
		info["ec"] = _ec_facts(ec)
		return {"scene": ps, "info": info, "ecm": _ec_model(gid, ec, order)}
	return {"scene": ps, "info": info}


## A gear's bones in order (its root first, each after its parent): `bones` {name: [parent, pivot]}.
static func gear_order(root_name: String, bones: Dictionary) -> PackedStringArray:
	var order := PackedStringArray([root_name])
	var left: Array = bones.keys()
	while not left.is_empty():
		var moved := false
		for n in left.duplicate():
			if str(bones[n][0]) in order:
				order.append(str(n))
				left.erase(n)
				moved = true
		if not moved:   # (a parent it hasn't: on the root)
			for n in left:
				order.append(str(n))
			break
	return order


## A bone's place in the gear's space (its pivot; the root's the origin).
static func _pivot(bones: Dictionary, name: String) -> Vector3:
	return bones[name][1] if bones.has(name) else Vector3.ZERO


## The gear's Skeleton3D: every bone at its pivot, the gear's own axes (each rest against its parent), posed at rest.
static func gear_skeleton(order: PackedStringArray, bones: Dictionary) -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	for n in order:
		sk.add_bone(n)
	for i in order.size():
		var n := order[i]
		var at := _pivot(bones, n)
		if i > 0:
			var par: String = str(bones[n][0]) if order.has(str(bones[n][0])) else order[0]
			sk.set_bone_parent(i, order.find(par))
			at -= _pivot(bones, par)
		var t := Transform3D(Basis.IDENTITY, at)
		sk.set_bone_rest(i, t)
		sk.set_bone_pose_position(i, at)
		sk.set_bone_pose_rotation(i, Quaternion.IDENTITY)
	return sk


## Its Skin: a bind a bone, by name - the inverse of its rest in the gear's space.
static func gear_skin(order: PackedStringArray, bones: Dictionary) -> Skin:
	var s := Skin.new()
	for n in order:
		s.add_named_bind(n, Transform3D(Basis.IDENTITY, -_pivot(bones, n)))
	return s


## Its clips (`clips` {name: [length s, loops]}), keyed at 30 fps from `pose` (Callable(clip, t) -> {bone: its place
## against its parent}): a position and a rotation track for every bone a clip moves, on "Rig/Skeleton3D:<bone>".
static func gear_player(order: PackedStringArray, bones: Dictionary, clips: Dictionary, pose: Callable) -> AnimationPlayer:
	var anims := {}
	for c in clips:
		var length := float(clips[c][0])
		var n := int(round(length * Bones.FPS)) + 1
		var frames: Array = []
		var moved := {}
		for i in n:
			var p: Dictionary = pose.call(str(c), length * float(i) / float(maxi(n - 1, 1)))
			frames.append(p)
			for b in p:
				moved[b] = true
		var a := Animation.new()
		a.length = length
		a.loop_mode = Animation.LOOP_LINEAR if bool(clips[c][1]) else Animation.LOOP_NONE
		for b in order:
			if not moved.has(b):
				continue
			var par: String = str(bones[b][0]) if bones.has(b) else ""
			var rest := Transform3D(Basis.IDENTITY, _pivot(bones, b) - (_pivot(bones, par) if par != "" else Vector3.ZERO))
			var tp := a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(tp, "Rig/Skeleton3D:" + b)
			var tr := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tr, "Rig/Skeleton3D:" + b)
			for i in n:
				var t := length * float(i) / float(maxi(n - 1, 1))
				var xf: Transform3D = (frames[i] as Dictionary).get(b, rest)
				a.position_track_insert_key(tp, t, xf.origin)
				a.rotation_track_insert_key(tr, t, xf.basis.get_rotation_quaternion())
		anims[str(c)] = a
	return animation_player(anims)


## A merged part as rig.gd tries things out on it (its rest shape, armature space).
static func part_data(pm) -> Dictionary:
	return {"verts": pm.v, "faces": pm.f, "face_mat": pm.fm, "mat_names": pm.mats, "weights": pm.groups}


## The triangles a mesh draws (Blender's sum of a polygon's corners less 2).
static func triangles(pm) -> int:
	var n := 0
	for p in pm.f:
		n += (p as PackedInt32Array).size() - 2
	return n


## mesh_node's - or, with the ECurve cages switched on (ec/char_ec.gd: on()), the PolyMesh recorded as quad cages and
## meshed by the shared mesher (the same names, materials, bones); `ec` gets layer -> [node name, cage].
static func node_of(name: String, mesh_name: String, pm, bone_index: Dictionary, skn: Skin, mats: Dictionary,
		records: Dictionary, layer: String, ec: Dictionary) -> MeshInstance3D:
	var EC: GDScript = load(SRC + "ec/char_ec.gd")
	if not EC.on():
		return mesh_node(name, mesh_name, pm, bone_index, skn, mats, records)
	var order := PackedStringArray()
	order.resize(bone_index.size())
	for b in bone_index:
		order[int(bone_index[b])] = str(b)
	var cg: Dictionary = EC.cage(pm, layer, order, true)
	ec[layer] = [name, cg]
	var mat_of := func(mname: String) -> Material:
		if not mats.has(mname):
			mats[mname] = material(mname, records.get(mname, {}))
		return mats[mname]
	var mi: MeshInstance3D = EC.mesh_node(name, mesh_name, cg, order, skn, pm.mats, mat_of)
	cg["stats"]["mesh_us"] = (mi.get_meta("ec_us") as Array)[0]
	cg["stats"]["surfaces_us"] = (mi.get_meta("ec_us") as Array)[1]
	cg["stats"]["tris"] = int(mi.get_meta("ec_tris"))
	mi.remove_meta("ec_us")
	mi.remove_meta("ec_tris")
	return mi


static func _ec_facts(ec: Dictionary) -> Dictionary:
	var out := {}
	for l in ec:
		out[l] = (ec[l][1] as Dictionary)["stats"].duplicate()
	return out


static func _ec_model(id: String, ec: Dictionary, order) -> Dictionary:
	var EC: GDScript = load(SRC + "ec/char_ec.gd")
	var ls: Array = []
	for l in ec:
		ls.append([l, ec[l][0], ec[l][1], l.trim_prefix("part:") if l.begins_with("part:") else ""])
	return EC.model(id, ls, {"id": id, "bones": PackedStringArray(order)})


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
