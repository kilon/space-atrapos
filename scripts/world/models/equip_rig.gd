extends RefCounted
## Equipment on a character's body (the automaton - you - and the people who fight): its weapon and armour pieces
## (gear item ids, Gear.FOOT) as EquipmentLook makes them, skinned onto its skeleton - each piece on its bone
## (helmets on "head", arm guards on "fore.L" / "fore.R", an energy shield's emitter and field on "fore.L",
## weapons on "gun", the bone its clips hold a rifle by): one draw for the solid pieces ("Equipment", in pbr_vc -
## the body's own material, so a person's are in its people's colours), one for a shield's field ("EquipField",
## equip_field.gdshader), and an EquipNode ("Equip", a skeleton modifier) that puts the weapon where it should be
## - in the hand for a blow, slung on the back when it isn't held - and shows the field's charge.
## Meshes made once a wearer and a kit (cached). Loaded by path (no class name: live code).
##   EquipRig.dress(model, "spartan", ["gear:dory_spear:1", "gear:crested_helmet:1"], body_material, npc)

const LOOK := preload("res://scripts/world/looks/equipment_look.gd")
const NODE := preload("res://scripts/world/models/equip_node.gd")
const PBR := preload("res://shaders/pbr_vc.gdshader")
const FIELD := preload("res://shaders/world/equip_field.gdshader")
## Where a slung weapon rides on the back (chest space: Y up, Z forward, X the left): the haft's way - up over the
## right shoulder - and how high its middle sits.
const SLING_WAY := Vector3(-0.55, 1.0, 0.0)
const SLING_UP := 0.1

const PEC := "res://scripts/world/models/props_ec.gd"

static var _looks := {}       # "<wearer>|<kind>" -> EquipmentLook.build's output
static var _meshes := {}      # "<model id>|<kinds>" -> [solid ArrayMesh, field ArrayMesh or null, bone names]
static var _mat: ShaderMaterial
static var _field_mat: ShaderMaterial
static var _grips := {}       # model id -> the gun bone in the right hand's space (as its "fire" clip holds a rifle)


static var _warm_task := -1
static var _warm_got := {}


## (The title: CosmosWarm) `model` (the automaton's, drawn there) dressed in a helmet and a field - their shaders'
## skinned pipelines made - and every piece's look for every wearer made on a worker meanwhile.
static func warm(model: Node) -> void:
	dress(model, "player", ["buckler_field", "bronze_helmet"], null, null)
	if _warm_task >= 0 or _looks.size() > 8:
		return
	if load(PEC).call("use_ec"):
		return   # (the cages: warm_cages makes every look on workers, a job each - this task made them all again, one after
		         # another, and the title's end waited 15 s for it)
	var got := _warm_got
	var kinds: Array = Gear.FOOT.keys().filter(func(k): return LOOK.has_look(str(k)))
	var wearers: Array = LOOK.FIT.keys()
	_warm_task = WorkerThreadPool.add_task(func():
		for w in wearers:
			for k in kinds:
				got[str(w) + "|" + str(k)] = LOOK.build(0, {"item": k, "fit": LOOK.FIT[w]}), false, "EquipRig: the equipment's looks")


## The worker's looks taken in once it's done (`wait`: waited for - leaving the title, quitting).
static func finish(wait := false) -> void:
	if _warm_task < 0:
		return
	if not wait and not WorkerThreadPool.is_task_completed(_warm_task):
		return
	WorkerThreadPool.wait_for_task_completion(_warm_task)
	_warm_task = -1
	for k in _warm_got:
		if not _looks.has(k):
			_looks[k] = _warm_got[k]
	_warm_got = {}


static func _cage_fn(wearer: String, kind: String) -> Callable:
	return func(): return LOOK.build(0, {"item": kind, "fit": LOOK.FIT.get(wearer, LOOK.FIT[""])})


## (props_ec on: its warm()) Every piece's cage look for every wearer started on workers (props_ec.soon).
static func warm_cages() -> void:
	var pec: GDScript = load(PEC)
	for w in LOOK.FIT.keys():
		for k in Gear.FOOT.keys():
			if LOOK.has_look(str(k)):
				pec.call("soon", "equip|%s|%s" % [w, k], _cage_fn(str(w), str(k)))


## The FIT key for a model.
static func wearer_of(model_id: String) -> String:
	return model_id if LOOK.FIT.has(model_id) else ""


## A piece's look for a wearer (made once).
static func look_of(wearer: String, kind: String) -> Dictionary:
	var key := wearer + "|" + kind
	if not _looks.has(key):
		finish()
	var pec: GDScript = load(PEC)
	if not _looks.has(key) and pec.call("use_ec") and OS.get_thread_caller_id() == OS.get_main_thread_id():
		# (the cages': made on a worker - props_ec.soon - the old look worn till then, never kept: dress() asks again)
		var v: Variant = pec.call("soon", "equip|" + key, _cage_fn(wearer, kind))
		if v is Dictionary:
			_looks[key] = v
		else:
			return pec.call("old", func(): return LOOK.build(0, {"item": kind, "fit": LOOK.FIT.get(wearer, LOOK.FIT[""])}))
	if not _looks.has(key):
		_looks[key] = LOOK.build(0, {"item": kind, "fit": LOOK.FIT.get(wearer, LOOK.FIT[""])})
	return _looks[key]


## The kinds of `items` (gear item ids or kinds) that have a look.
static func kinds_of(items: Array) -> Array:
	var out := []
	for it in items:
		var k := str(it)
		if k.begins_with(Gear.PREFIX):
			k = Gear.kind_of(k)
		if k != "" and LOOK.has_look(k) and not out.has(k):
			out.append(k)
	out.sort()
	return out


static var _stamp := -1


## The weapons' and the armour's code as it stands (its files' time; 0 in an exported game): changed while playing, their
## meshes forgotten - whoever wears them asks this twice a second and dresses again (live code).
static func stamp() -> int:
	if not OS.has_feature("editor_runtime") and not OS.has_feature("editor"):
		return 0
	var t := 0
	for f in ["res://scripts/world/looks/weapon_look.gd", "res://scripts/world/looks/equipment_look.gd"]:
		t = maxi(t, FileAccess.get_modified_time(f))
	if t != _stamp:
		if _stamp >= 0:
			forget()
		_stamp = t
	return t


## Forgets the meshes made (EquipmentLook edited: made again).
static func forget() -> void:
	_looks.clear()
	_meshes.clear()


## The shared materials: the solid pieces' (pbr_vc, as a merged character's) and the fields'.
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = PBR
	return _mat


static func field_material() -> ShaderMaterial:
	if _field_mat == null:
		_field_mat = ShaderMaterial.new()
		_field_mat.shader = FIELD
		_field_mat.render_priority = 2
	return _field_mat


## Takes off what `model` wore.
static func undress(model: Node) -> void:
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null:
		return
	for nm in ["Equipment", "EquipField", "Equip"]:
		var n := sk.get_node_or_null(nm)
		if n:
			sk.remove_child(n)
			n.queue_free()
	model.remove_meta("equip_kinds")


## Dresses `model` (a character's instance - model_id's - its Skeleton3D under it) in `items` (gear item ids or
## kinds): what it wore taken off first. `mat`: the solid pieces' material (the body's, recoloured; null - the
## plain one). `owner`: who wears it (its shield's charge in its metas / properties - EquipNode). Returns the
## EquipNode (null if nothing to wear).
static func dress(model: Node, model_id: String, items: Array, mat: Material = null, owner: Node = null, opts := {}) -> Node:
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null:
		return null
	undress(model)
	var kinds := kinds_of(items)
	if kinds.is_empty():
		return null
	var wearer := wearer_of(model_id)
	var key := model_id + "|" + ",".join(kinds)
	if not _meshes.has(key):
		_meshes[key] = _build(sk, wearer, kinds)
	var built: Array = _meshes[key]
	for k in kinds:   # (props_ec on: an old look worn while its cage is made - not kept, made again next time)
		if not _looks.has(wearer + "|" + str(k)):
			_meshes.erase(key)
			break
	var bones: Array = built[2]
	var skin := Skin.new()
	for b in bones:
		skin.add_named_bind(str(b), Transform3D.IDENTITY)   # (each piece made in its bone's own space)
	var mi := MeshInstance3D.new()
	mi.name = "Equipment"
	mi.mesh = built[0]
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = skin
	mi.material_override = mat if mat != null else material()
	mi.extra_cull_margin = 2.0
	var fmi: MeshInstance3D = null
	if built[1] != null:
		fmi = MeshInstance3D.new()
		fmi.name = "EquipField"
		fmi.mesh = built[1]
		sk.add_child(fmi)
		fmi.skeleton = NodePath("..")
		fmi.skin = skin
		fmi.material_override = field_material()
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fmi.extra_cull_margin = 2.0
	model.set_meta("equip_kinds", kinds)
	var weapon := ""
	for k in kinds:
		if str(Gear.FOOT.get(k, {}).get("slot", "")) == "weapon":
			weapon = k
	var node: SkeletonModifier3D = NODE.new()
	node.name = "Equip"
	node.owner_node = owner
	node.field = fmi
	node.anim = model.find_child("AnimationPlayer", true, false)
	node.arms = sk.get_node_or_null("Arms")
	node.weapon = weapon
	node.melee = weapon != "" and bool(Gear.FOOT[weapon].get("melee", false))
	node.slung = weapon != "" and bool(opts.get("sling", str(Gear.FOOT[weapon].get("class", "rifle")) != "pistol"))
	node.gun_clips = _gun_clips(model_id)
	node.grip = grip_of(model_id, sk, node.anim)
	if weapon != "":
		var look := look_of(wearer, weapon)
		var span: Array = look.get("span", [0.0, 0.0])
		node.back = sling(LOOK.FIT.get(wearer, LOOK.FIT[""]), (float(span[0]) + float(span[1])) * 0.5)
		node.muzzle = look.get("muzzle", Vector3.ZERO)
	sk.add_child(node)
	return node


static var _soon := {}         # "<model id>|<kinds>" -> [job, what it made]


## Whether `items` can be put on `model` now without making them in this frame - else they're started on a worker (a
## labrys and a helmet built and merged as their bearer walked in: a stutter of 40-90 ms): asked again till they are.
static func ready(model: Node, model_id: String, items: Array) -> bool:
	var kinds := kinds_of(items)
	var key := model_id + "|" + ",".join(kinds)
	if kinds.is_empty() or _meshes.has(key) or load(PEC).call("use_ec"):
		return true
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null:
		return true
	if not _soon.has(key):
		var wearer := wearer_of(model_id)
		var rests := {}
		for i in sk.get_bone_count():
			rests[sk.get_bone_name(i)] = sk.get_bone_global_rest(i)
		var have := {}
		for k in kinds:
			if _looks.has(wearer + "|" + str(k)):
				have[k] = _looks[wearer + "|" + str(k)]
		var got := {}
		_soon[key] = [Jobs.add(func():
			for k in kinds:
				if not have.has(k):
					have[k] = LOOK.build(0, {"item": k, "fit": LOOK.FIT.get(wearer, LOOK.FIT[""])})
			got["looks"] = have
			got["arrays"] = _gather(have, kinds, rests), false, "equipment"), got]
		return false
	var j: Array = _soon[key]
	if not Jobs.done(int(j[0])):
		return false
	Jobs.wait(int(j[0]))
	_soon.erase(key)
	for k in j[1]["looks"]:
		if not _looks.has(wearer_of(model_id) + "|" + str(k)):
			_looks[wearer_of(model_id) + "|" + str(k)] = j[1]["looks"][k]
	var a: Array = j[1]["arrays"]
	_meshes[key] = [_mesh_of(a[0]), _mesh_of(a[1]) if a[1] != null else null, a[2]]
	return true


## The solid pieces' mesh and the fields' for kinds `kinds` on skeleton `sk`: each part's vertices in its bone's
## space, wholly on that bone; CUSTOM1 the vertex at rest in the model (pbr_vc's fine relief stays put).
static func _build(sk: Skeleton3D, wearer: String, kinds: Array) -> Array:
	var looks := {}
	var rests := {}
	for k in kinds:
		looks[k] = look_of(wearer, k)
	for i in sk.get_bone_count():
		rests[sk.get_bone_name(i)] = sk.get_bone_global_rest(i)
	var a := _gather(looks, kinds, rests)
	return [_mesh_of(a[0]), _mesh_of(a[1]) if a[1] != null else null, a[2]]


## (Any thread) The pieces' arrays: [solid, field or null, the bones they're on] - `rests` each bone's rest in the model.
static func _gather(looks: Dictionary, kinds: Array, rests: Dictionary) -> Array:
	var bones: Array = []
	var solid := []
	var field := []
	for k in kinds:
		for part: Dictionary in looks[k]["parts"]:
			var b := str(part["bone"])
			if not rests.has(b):
				continue
			if not bones.has(b):
				bones.append(b)
			(field if part["field"] else solid).append([bones.find(b), part["arrays"], rests[b]])
	return [_merge(solid), _merge(field) if not field.is_empty() else null, bones]


static func _merge(parts: Array) -> Array:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var uv := PackedVector2Array()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var ix := PackedInt32Array()
	for p in parts:
		var bi: int = p[0]
		var a: Array = p[1]
		var rest: Transform3D = p[2]
		var base := vs.size()
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		vs.append_array(pv)
		ns.append_array(a[Mesh.ARRAY_NORMAL])
		cs.append_array(a[Mesh.ARRAY_COLOR])
		c0.append_array(a[Mesh.ARRAY_CUSTOM0])
		var puv = a[Mesh.ARRAY_TEX_UV]
		for k in pv.size():
			var r := rest * pv[k]
			c1.append_array([r.x, r.y, r.z])
			bs.append_array([bi, 0, 0, 0])
			ws.append_array([1.0, 0.0, 0.0, 0.0])
			uv.append((puv as PackedVector2Array)[k] if puv != null else Vector2.ZERO)
		for k: int in a[Mesh.ARRAY_INDEX]:
			ix.append(base + k)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_CUSTOM1] = c1
	arr[Mesh.ARRAY_BONES] = bs
	arr[Mesh.ARRAY_WEIGHTS] = ws
	arr[Mesh.ARRAY_INDEX] = ix
	return arr


static func _mesh_of(arr: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	var fmt := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	return out


## Where a weapon is slung (chest space; `mid` its middle along its haft): across the back, up over the right
## shoulder, its blades flat against the back.
static func sling(fit: Dictionary, mid: float) -> Transform3D:
	var y := SLING_WAY.normalized()
	var z := y.cross(Vector3(0, 0, 1)).normalized()
	var x := y.cross(z).normalized()
	var at := Vector3(0.0, SLING_UP + 0.12, -float(fit.get("back", 0.2)))
	return Transform3D(Basis(x, y, z), at - y * mid)


## The clips of `model_id` that hold its gun (model.json's "gun").
static func _gun_clips(model_id: String) -> Dictionary:
	var out := {}
	var clips: Dictionary = Stage3D.info(model_id).get("clips", {}) if Stage3D.has_model(model_id) else {}
	for c in clips:
		if bool((clips[c] as Dictionary).get("gun", false)) or str(c).begins_with("gun_") or c in ["fire", "draw", "holster", "aim"]:
			out[c] = true
	return out


## The gun bone in the right hand's space as model `model_id`'s "fire" clip holds a rifle (its first frame) -
## a weapon taken in the hand for a blow is held so.
static func grip_of(model_id: String, sk: Skeleton3D, anim: AnimationPlayer) -> Transform3D:
	if _grips.has(model_id):
		return _grips[model_id]
	var g := Transform3D(Basis(Vector3(-0.996, 0.06, -0.06), Vector3(0.0, 0.55, 0.83), Vector3(0.08, 0.84, -0.54)).orthonormalized(), Vector3(0.0, 0.08, 0.0))
	if anim and anim.has_animation("fire"):
		var pose := pose_at(sk, anim.get_animation("fire"), 0.0)
		var h := sk.find_bone("hand.R")
		var gb := sk.find_bone("gun")
		if h >= 0 and gb >= 0:
			g = (pose[h] as Transform3D).affine_inverse() * (pose[gb] as Transform3D)
			g.basis = g.basis.orthonormalized()
	_grips[model_id] = g
	return g


## Every bone's pose (skeleton space) in clip `a` at time `t` (its tracks over the rest pose).
static func pose_at(sk: Skeleton3D, a: Animation, t: float) -> Array:
	var loc := []
	for b in sk.get_bone_count():
		loc.append(sk.get_bone_rest(b))
	for i in a.get_track_count():
		var b := sk.find_bone(str(a.track_get_path(i).get_concatenated_subnames()))
		if b < 0:
			continue
		var x: Transform3D = loc[b]
		match a.track_get_type(i):
			Animation.TYPE_ROTATION_3D:
				x.basis = Basis(a.rotation_track_interpolate(i, t))
			Animation.TYPE_POSITION_3D:
				x.origin = a.position_track_interpolate(i, t)
		loc[b] = x
	var glob := []
	for b in sk.get_bone_count():
		var par := sk.get_bone_parent(b)
		glob.append(loc[b] if par < 0 else (glob[par] as Transform3D) * (loc[b] as Transform3D))
	return glob
