extends RefCounted
## What the dinosaurs' models share (cosmos_triceratops.gd, cosmos_trex.gd): an ECurve look (scripts/world/looks/) put
## on a skeleton and moved by a rig, the way the fox's and the mammoth's kits are.
##   build(look, BONES, bind, level) -> {mesh, tris, verts, objects, ms}   (any thread: a worker's)
##     the look's model built, every cage point given its bones (`bind`: Callable(layer id, object name, point) ->
##     [bone index, weight, ...] - up to 4), meshed by the one mesher (ec_mesher: the weights blended over each face)
##     and merged into ONE surface; CUSTOM1 / CUSTOM2 keep each vertex's rest place and normal - the skin's patterns
##     are laid out there (ec_material_rest.gdshader), so the scales bend with the skin and never swim over it.
##   skeleton(BONES) / skin(BONES) / material()      - BONES: [[name, parent, rest place (model metres)]...]
##   chain(x, spans)                                  - weights along a spine: each bone its span, blended at the joints
##   ik(...) / reach(...)                             - a two-bone leg to its foot's place; how high its hip can ride
## Godot's own skinning (Skeleton3D, Skin, bone weights) - only the cage-to-weights step is ours: the look's cages are
## made by code on a worker, and no importer runs there.
## No class_name (loaded by path - live code). Static, plain data.

const Mesher := preload("res://scripts/world/ecurve/ec_mesher.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const MATS := "res://scripts/world/ecurve/ec_materials.gd"
const REST_SHADER := "res://shaders/world/ecurve/ec_material_rest.gdshader"

static var _mat: ShaderMaterial


static func build(look: Script, bones: Array, bind: Callable, level := 1) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var names := PackedStringArray()
	for b: Array in bones:
		names.append(str(b[0]))
	var got: Dictionary = look.call("build", 0, {})
	var layers := []
	var nobj := 0
	for L: Dictionary in ECM.flatten(got["model"]):
		var objs := []
		for o: Dictionary in L["objects"]:
			objs.append(_bound(o, str(L["id"]), names, bind))
		var L2 := L.duplicate()
		L2["objects"] = objs
		layers.append(Mesher.mesh_layer(L2, {"level": level, "bones": names}))
		nobj += objs.size()
	var mesh := ArrayMesh.new()
	var tris := 0
	var verts := 0
	var rest := (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	for s: Dictionary in Mesher.merge(layers)["surfaces"]:
		var a: Array = (s["arrays"] as Array).duplicate()
		var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if vp.is_empty() or a[Mesh.ARRAY_BONES] == null:
			continue
		var bl: Array = preload("res://scripts/world/looks/skin_blend.gd").mesh(vp, a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX], 0.22, 700, 0.16)   # (its legs and head grown out of its body: no crease, no seam)
		vp = bl[0]
		a[Mesh.ARRAY_VERTEX] = vp
		a[Mesh.ARRAY_NORMAL] = bl[1]
		a[Mesh.ARRAY_CUSTOM1] = _floats(vp)
		a[Mesh.ARRAY_CUSTOM2] = _floats(a[Mesh.ARRAY_NORMAL])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], s.get("lods", {}), int(s.get("format", Mesher.FORMAT)) | rest)
		mesh.surface_set_name(mesh.get_surface_count() - 1, str(s["family"]))
		tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		verts += vp.size()
	return {"mesh": mesh, "tris": tris, "verts": verts, "objects": nobj, "size": got.get("size", Vector3.ONE), "ms": Time.get_ticks_msec() - t0}


## The look's model with every object's cage points on their bones (`bind`, as build's) - what the editors show and the
## Animation editor rigs (CreatureRig: the weights already on the script's BONES).
static func bound_model(look: Script, bones: Array, bind: Callable) -> Dictionary:
	var names := PackedStringArray()
	for b: Array in bones:
		names.append(str(b[0]))
	var m: Dictionary = (look.call("build", 0, {})["model"] as Dictionary).duplicate()
	var layers := []
	for L: Dictionary in m["layers"]:
		var L2 := L.duplicate()
		var objs := []
		for o: Dictionary in L["objects"]:
			objs.append(_bound(o, str(L["id"]), names, bind))
		L2["objects"] = objs
		layers.append(L2)
	m["layers"] = layers
	return m


static func _floats(v: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(v.size() * 3)
	for i in v.size():
		out[i * 3] = v[i].x
		out[i * 3 + 1] = v[i].y
		out[i * 3 + 2] = v[i].z
	return out


## Object `o` with every cage point's bones (a copy: the look's model is left as built).
static func _bound(o: Dictionary, layer: String, names: PackedStringArray, bind: Callable) -> Dictionary:
	var q := o.duplicate()
	var p: PackedVector3Array = o["p"]
	var xf: Transform3D = o.get("xf", Transform3D())
	var nm := str(o.get("name", ""))
	var wb := PackedInt32Array()
	var ww := PackedFloat32Array()
	wb.resize(p.size() * 4)
	ww.resize(p.size() * 4)
	for i in p.size():
		var w: Array = bind.call(layer, nm, xf * p[i])
		var n := mini(w.size() / 2, 4)
		var tot := 0.0
		for k in n:
			tot += float(w[k * 2 + 1])
		for k in n:
			wb[i * 4 + k] = int(w[k * 2])
			ww[i * 4 + k] = float(w[k * 2 + 1]) / maxf(tot, 1e-6)
	q["wb"] = wb
	q["ww"] = ww
	q["bones"] = names
	q["bone"] = ""
	return q


## Weights along a chain of bones at `x` (metres along it): `spans` [[bone, from]...] rising - each bone holds from its
## `from` to the next one's, the first everything before; across each joint the two blend over `soft` of the shorter span.
static func chain(x: float, spans: Array, soft := 0.4) -> Array:
	var n := spans.size()
	var i := 0
	while i < n - 1 and x >= float(spans[i + 1][1]):
		i += 1
	var here := _span_len(spans, i)
	if i > 0:   # (the joint behind)
		var b := float(spans[i][1])
		var h := soft * minf(here, _span_len(spans, i - 1))
		if x < b + h:
			var t := smoothstep(0.0, 1.0, (x - (b - h)) / (2.0 * h))
			return [spans[i][0], t, spans[i - 1][0], 1.0 - t]
	if i < n - 1:   # (the joint ahead)
		var b := float(spans[i + 1][1])
		var h := soft * minf(here, _span_len(spans, i + 1))
		if x > b - h:
			var t := smoothstep(0.0, 1.0, (x - (b - h)) / (2.0 * h))
			return [spans[i + 1][0], t, spans[i][0], 1.0 - t]
	return [spans[i][0], 1.0]


static func _span_len(spans: Array, i: int) -> float:
	var n := spans.size()
	if n < 2:
		return 1.0
	if i <= 0:
		return float(spans[mini(2, n - 1)][1]) - float(spans[1][1]) if n > 2 else 1.0
	if i >= n - 1:
		return float(spans[n - 1][1]) - float(spans[n - 2][1])
	return float(spans[i + 1][1]) - float(spans[i][1])


## Two weight lists [bone, w, ...] mixed: `a` x (1 - t) + `b` x t, the 4 strongest kept.
static func mix(a: Array, b: Array, t: float) -> Array:
	var by := {}
	for k in a.size() / 2:
		by[a[k * 2]] = float(by.get(a[k * 2], 0.0)) + float(a[k * 2 + 1]) * (1.0 - t)
	for k in b.size() / 2:
		by[b[k * 2]] = float(by.get(b[k * 2], 0.0)) + float(b[k * 2 + 1]) * t
	var keys := by.keys()
	keys.sort_custom(func(x, y): return float(by[x]) > float(by[y]))
	var out := []
	for k in mini(keys.size(), 4):
		if float(by[keys[k]]) > 0.001:
			out.append(keys[k])
			out.append(by[keys[k]])
	return out


static func skeleton(bones: Array) -> Skeleton3D:
	var sk := Skeleton3D.new()
	for i in bones.size():
		var b: Array = bones[i]
		sk.add_bone(str(b[0]))
		var p := int(b[1])
		var at: Vector3 = b[2]
		if p >= 0:
			sk.set_bone_parent(i, p)
			at -= bones[p][2] as Vector3
		sk.set_bone_rest(i, Transform3D(Basis(), at))
	sk.reset_bone_poses()
	return sk


static func skin(bones: Array) -> Skin:
	var s := Skin.new()
	for i in bones.size():
		s.add_bind(i, Transform3D(Basis(), -(bones[i][2] as Vector3)))
	return s


## The dinosaurs' one material (shared: their skins are rows of the ECurve materials' table, told apart by each face's
## number - creature.trike_*, creature.trex_*).
static func material() -> ShaderMaterial:
	if _mat == null:
		var MS: GDScript = load(MATS)
		_mat = MS.make_palette("minoa", "hull")
		_mat.shader = load(REST_SHADER)
	if _mat.get_shader_parameter("noise_tex") == null:   # (made before the world's noise was ready: given it now)
		var nz: Variant = Cosmos.noise_ready()
		if nz:
			_mat.set_shader_parameter("noise_tex", nz)
	return _mat


## A bone's place and turn in the skeleton's space: its parent's `pg`, its rest offset from it, its pose's turn.
static func under(pg: Transform3D, bones: Array, b: int, rot: Quaternion) -> Transform3D:
	return pg * Transform3D(Basis(rot), (bones[b][2] as Vector3) - (bones[int(bones[b][1])][2] as Vector3))


## Two-bone IK: the leg from bone `up` (then up + 1, up + 2 the foot) reaching its ankle to `target` (skeleton space),
## the knee or elbow bent toward `pole`, the foot turned to `foot` (skeleton space: flat whatever the body does).
## Returns the ankle's place.
static func ik(sk: Skeleton3D, bones: Array, up: int, parent_g: Transform3D, target: Vector3, pole: Vector3, foot: Quaternion) -> Vector3:
	var a_rest: Vector3 = bones[up][2]
	var b_rest: Vector3 = bones[up + 1][2]
	var c_rest: Vector3 = bones[up + 2][2]
	var a := parent_g * (a_rest - (bones[int(bones[up][1])][2] as Vector3))
	var l1 := (b_rest - a_rest).length()
	var l2 := (c_rest - b_rest).length()
	var to := target - a
	var d := clampf(to.length(), absf(l1 - l2) + 0.001, (l1 + l2) * 0.9995)
	var u := to.normalized()
	var w := (pole - u * pole.dot(u)).normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var b := a + (u * ca + w * sqrt(1.0 - ca * ca)) * l1
	var c := a + u * d
	var r1 := Quaternion((b_rest - a_rest).normalized(), (b - a).normalized())
	var r2 := Quaternion((c_rest - b_rest).normalized(), (c - b).normalized())
	var pq := parent_g.basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(up, pq.inverse() * r1)
	sk.set_bone_pose_rotation(up + 1, r1.inverse() * r2)
	sk.set_bone_pose_rotation(up + 2, r2.inverse() * foot)
	return c


## How far the hip of leg `up` may rise over its rest height with its ankle `dz` before or behind its rest place and
## `lift` off the ground (0 at rest; negative: the body must sink for the leg to reach).
static func reach(bones: Array, up: int, dz: float, lift: float, neutral_z: float) -> float:
	var a: Vector3 = bones[up][2]
	var c: Vector3 = bones[up + 2][2]
	var l := (((bones[up + 1][2] as Vector3) - a).length() + (c - (bones[up + 1][2] as Vector3)).length()) * 0.985
	var dzr := neutral_z + dz - a.z
	return sqrt(maxf(l * l - dzr * dzr, 0.0)) - (a.y - c.y) + lift


## A ray o + dir * s (s up to `limit`) against ellipsoids `bulk` [[centre, radii]...] (model space x `size`): where it
## enters one, or INF.
static func ray_hit(bulk: Array, o: Vector3, dir: Vector3, limit: float, size: float) -> float:
	var best := INF
	for e: Array in bulk:
		var c: Vector3 = (e[0] as Vector3) * size
		var r: Vector3 = (e[1] as Vector3) * size
		var lo := (o - c) / r
		var ld := dir / r
		var a := ld.dot(ld)
		var bq := lo.dot(ld)
		var cq := lo.dot(lo) - 1.0
		var disc := bq * bq - a * cq
		if disc < 0.0:
			continue
		var s := (-bq - sqrt(disc)) / a
		if cq < 0.0:
			s = 0.0   # (starting inside)
		if s >= 0.0 and s < limit:
			best = minf(best, s)
	return best
