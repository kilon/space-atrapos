class_name MorpheasThumbs
extends RefCounted
## The asset browser's pictures of what's made by code: each generated asset (the Generated tab - its type, its
## empire) and each part of one (the Parts tab) as a turntable, as the static models have (MeshThumbs: made one at a
## time in the background, kept on disk; TurntableHover: the one under the mouse turns). Each is built on a worker as
## the Generated tab's entry builds it (its defaults, seed 1) - a part: that part alone (MorpheasParts.make) - never
## while Morpheas builds, only while its list is shown. Its key carries its generator's file's time: changed, made again.

const MeshThumbs := preload("res://scripts/editor/mesh/mesh_thumbs.gd")
const VERSION := 3   # (in every key: raised when the pictures are made differently - the old ones made again; 3: custom channels)
const TURN := 0.8   # (its first picture three-quarters on: a ship's length seen, not its nose)

var m: Node          # Morpheas
var _lists: Array = []   # [ItemList, key of its item's metadata (Callable), its MeshThumbs] - each list its own queue


func setup(morpheas: Node) -> void:
	m = morpheas


## `list`'s items get their turntables: `key_of(metadata)` -> its key ("" - none). Made only while it's shown.
func attach(list: ItemList, key_of: Callable) -> void:
	var th: Node = MeshThumbs.new()
	th.name = "Turntables" + str(list.name)
	th.set_meta("size", 160)   # (sharp on a big screen)
	th.set_meta("fill", 1.45)  # (framed closer: a long ship's length fills it, turning)
	th.gate = func(): return m._task < 0 and is_instance_valid(list) and list.is_visible_in_tree()
	m.add_child(th)
	var entry := [list, key_of, th]
	_lists.append(entry)
	th.made.connect(func(key: String, tex: Texture2D): _made(entry, key, tex))
	if list.get_node_or_null("TurntableHover") == null:
		TurntableHover.attach(list, func(meta) -> Array:
			var k := str(key_of.call(meta))
			return th.frames(k) if k != "" else [])


func _thumbs(list: ItemList) -> Node:
	for l: Array in _lists:
		if l[0] == list:
			return l[2]
	return null


## Item `i` of `list` (metadata set): its picture if made, else asked for - made by `maker` (a worker).
func icon(list: ItemList, i: int, key: String, maker: Callable) -> void:
	var th := _thumbs(list)
	if key == "" or th == null:
		return
	th.know(key, maker)   # (its turntable, drawn when the mouse is first on it)
	var warm: Node = null   # (the browser's background previews - started by its opening, not here; the one being added counts)
	if m and m.is_inside_tree() and m.get_tree().root.has_meta("AssetPreviews"):
		var w: Variant = m.get_tree().root.get_meta("AssetPreviews")
		if is_instance_valid(w) and w is Node and not (w as Node).is_queued_for_deletion():
			warm = w
	var pre: Texture2D = warm.icon(key) if warm != null and warm.has_method("icon") else null
	if pre:   # (made or read in the background: shown at once - the turntable read from disk when hovered)
		list.set_item_icon(i, pre)
		return
	if warm != null and warm.has_method("want") and warm.want(key):   # (still to come from the background work: first in
		if not list.has_meta("warm_hooked"):                           # its queue, shown the moment it's in - not built twice)
			list.set_meta("warm_hooked", true)
			for l: Array in _lists:
				if l[0] == list:
					warm.connect("pictured", func(k: String, t: Texture2D): _made(l, k, t))
		return
	var tex: Texture2D = th.get_thumb(key)
	if tex:
		list.set_item_icon(i, tex)
	else:
		th.ask_mesh(key, maker)


## `list` filled again: only what it asks for now is made.
func clear_queue(list: ItemList) -> void:
	var th := _thumbs(list)
	if th:
		th.clear_queue()


func _made(l: Array, key: String, tex: Texture2D) -> void:
	if not is_instance_valid(l[0]):
		return   # (its list gone - the browser closed: checked before it's typed, a freed one can't be)
	var list: ItemList = l[0]
	# (where each key stands in the list, kept: working out every row's key again for each picture made cost 25 ms a frame)
	for again in 2:
		var at: Dictionary = list.get_meta("by_key", {})
		if again == 1 or at.is_empty() or int(at["n"]) != list.item_count:
			at = {"n": list.item_count, "ms": Time.get_ticks_msec(), "rows": {}}
			for i in list.item_count:
				(at["rows"].get_or_add(str(l[1].call(list.get_item_metadata(i))), []) as Array).append(i)
			list.set_meta("by_key", at)
			again = 1
		var rows: Array = at["rows"].get(key, [])
		if not rows.is_empty() and rows.all(func(i): return str(l[1].call(list.get_item_metadata(i))) == key):
			for i in rows:
				list.set_item_icon(i, tex)
			return
		if again == 1 or rows.is_empty() and Time.get_ticks_msec() - int(at.get("ms", 0)) < 1000:
			return   # (not in this list - a list filled again with as many rows: looked at anew once a second)


## A generator's key part: its file's time (changed: pictured again).
static func stamp(src: String) -> String:
	var now := Time.get_ticks_msec()
	if now - _stamps_at > 1000:   # (each file's time asked once a second: a browser of 1,400 assets asked 6,000 times)
		_stamps_at = now
		_stamps = {}
	var s: String = _stamps.get(src, "")
	if s == "":
		s = "%d.%s" % [VERSION, str(FileAccess.get_modified_time(src)) if FileAccess.file_exists(src) else "0"]
		_stamps[src] = s
	return s


static var _stamps := {}
static var _stamps_at := -10000


## (Worker) `mesh` as the viewport draws it: plain, or - `custom`, its per-instance data (a plant's size and reach:
## its shader picks its levels by them, none drawn without) - a one-instance MultiMesh carrying it.
static func drawn(mesh: Mesh, custom: Variant = null) -> GeometryInstance3D:
	if not custom is Color:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		return mi
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_custom_data(0, custom)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


## A surface format's custom channels' formats and the flags that go with its arrays (add_surface_from_arrays').
const CUSTOM_BITS := (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
	| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT) | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS


## (Worker) Adapter `a` built as an entry of the Generated tab builds it (`set` its type, `emp` its empire) - the
## whole (part "") or part `part` alone: a Node3D to picture, or null (nothing to see: a texture, an effect).
static func make(a: Dictionary, emp: Variant, set: Dictionary, part := "") -> Variant:
	var s: Variant = load(str(a["source"])) if ResourceLoader.exists(str(a["source"])) else null
	if not s is Script:
		return null
	var p := MorpheasAdapters.defaults(a)
	for k in set:
		p[k] = set[k]
	var es: Array = a.get("empires", [])
	var ctx := {"seed": 1, "emp": str(emp) if emp != null else (str(es[0]) if not es.is_empty() else ""), "params": p, "anim": {}}
	if part != "":
		var pr := MorpheasParts.make_any(a, part, str(ctx["emp"]))   # (built where it's found: an empire's, a type's)
		if not pr.get("mesh") is Mesh:
			return null
		var one := drawn(pr["mesh"], pr.get("custom"))
		one.rotation.y = TURN
		return one
	MorpheasBuild.lock.lock()   # (one generator build at a time)
	var r: Variant = (a["build"] as Callable).call(s, ctx)
	MorpheasBuild.lock.unlock()
	if not r is Dictionary or (r as Dictionary).has("error"):
		return null
	var root := Node3D.new()
	var ts: Array = r.get("textures", [])
	if not ts.is_empty() and ts[0] is Dictionary:   # (a texture: made for its card - an image, a 3D one's slice, or a
		MorpheasTextures.make_texture(ts[0], root)   # viewport drawing it, carried in the picture)
	var am := ArrayMesh.new()
	for sf in r.get("surfaces", []):
		if not sf is Dictionary or sf.get("locked", false):
			continue   # (an insides' see-through hull: not in its picture)
		var xf := Transform3D.IDENTITY
		if sf.get("xform") is Transform3D:
			xf = sf["xform"]
		xf = xf * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(sf.get("scale", 1.0))), Vector3.ZERO)
		var arrs: Array = []   # [arrays, their format's custom channels and flags]
		var fmt := int(sf.get("format", 0))
		if sf.get("arrays") is Array:
			arrs = [[sf["arrays"], fmt]]
		elif sf.get("mesh") is Mesh:   # (a mesh's surfaces: each read back in its own format - its custom channels as bytes)
			for i in (sf["mesh"] as Mesh).get_surface_count():
				var f: int = 0   # (a primitive mesh - SphereMesh... - has no surface_get_format: no custom channels)
				if sf["mesh"] is ArrayMesh:
					f = (sf["mesh"] as ArrayMesh).surface_get_format(i) & CUSTOM_BITS
				arrs.append([(sf["mesh"] as Mesh).surface_get_arrays(i), f])
				fmt |= f
		var own: ArrayMesh = ArrayMesh.new() if sf.has("custom") or fmt != 0 else am   # (its own format or per-instance data: a mesh of its own)
		for af: Array in arrs:
			var ar: Array = af[0]
			if not ar[Mesh.ARRAY_VERTEX] is PackedVector3Array or (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty() or own.get_surface_count() >= 200:
				continue
			var n := own.get_surface_count()
			own.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, AssetParts._to_space(ar, xf), [], {}, int(af[1]))
			if own.get_surface_count() > n:   # (one that didn't take: no material for it)
				own.surface_set_material(n, MorpheasAdapters.material(sf.get("material", "plain")))
		if own != am and own.get_surface_count() > 0:
			root.add_child(drawn(own, sf.get("custom")))
	if am.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = am
		root.add_child(mi)
	if r.get("node") is Node3D:
		root.add_child(r["node"])
	var ecm: Variant = r.get("model")
	if ecm is Dictionary and str((ecm as Dictionary).get("format", "")) == "ecm":   # (a look ported to ECurve objects: its
		var MECM: Script = load("res://scripts/editor/morpheas/morpheas_ecm.gd")   # model is the build - meshed here, laid
		var e := str(ctx["emp"])                                                 # out as the viewport lays it, 2026-12-11)
		MECM.build(root, ecm, MECM.premesh(ecm), e if e != "" else "minoa")
	if root.get_child_count() == 0:
		root.free()
		return null
	root.rotation.y = TURN
	return root
