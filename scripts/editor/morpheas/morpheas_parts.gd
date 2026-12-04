class_name MorpheasParts
extends RefCounted
## Morpheas's parts (AssetParts): the asset browser's Parts tab (MorpheasPartsBrowser), a part added from it - made by
## its asset's generator on a worker, put where it's dropped, snapped onto a socket of its kind if one's near - and
## each one's own properties (the Properties tab, when it's selected: changed, it's made again where it stands).
## A part on its own is a mesh object carrying meta "asset_part" (its id), "asset_ref" ({adapter, source, emp, seed,
## params}: how to make it again) and "asset_sockets" (its sockets, its own space). Parts snap after every move too
## (MeshEditor.confirm_transform -> snap_after_move): its plug onto a mount of its kind, or its mount under a plug.

const SNAP_REACH := 0.03     # (x the moved part's size: how near a socket it snaps - right up to it)
const SNAP_MIN := 0.05       # (m: never nearer than this)
const SNAP_MAX := 0.4        # (m: never further)


## How near a socket `node` must come to snap (m): a small part a few centimetres, a big one up to SNAP_MAX.
static func reach_of(node: Node3D) -> float:
	var size := 1.0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		size = (node as MeshInstance3D).mesh.get_aabb().size.length() * node.global_transform.basis.get_scale().x
	return clampf(size * SNAP_REACH, SNAP_MIN, SNAP_MAX)

var m: Node          # Morpheas
var ed: Control      # ECurves
var browser: MorpheasPartsBrowser
var _jobs: Array = []   # [{task, out, node?, at, entry}]
var _listed := -1       # (how many assets the Parts tab was filled from: again when that changes)


func setup(morpheas: Node, editor: Control) -> void:
	m = morpheas
	ed = editor


func build_tab() -> void:
	if ed == null or not ed.has_method("add_left_tab"):
		return
	browser = MorpheasPartsBrowser.new()
	browser.thumbs = m.gen_thumbs()
	browser.add_part.connect(func(e: Dictionary, at: Vector3): add(e, at))
	ed.add_left_tab("parts", "parts", "Parts", "Every generated asset's parts, one by one, by category - a ship's hull, cockpit, wings,\nengines; an animal's body, head, legs... Drag one into the view: it snaps onto a socket of its\nkind there, joined with no gap; double-click one to add it. Selected, its own properties are in\nthe Properties tab.", browser, 2)



## Part `e` (a browser entry) made and added at `at` (the scene's space; INF - the middle) - on a worker; it's put in
## once made (poll).
func add(e: Dictionary, at := Vector3.INF) -> void:
	var ref := {"adapter": str(e["adapter"]), "source": str(e["source"]), "emp": "", "seed": 1, "params": {}}
	var a := MorpheasAdapters.find(m.adapters, ref["adapter"])
	if a.is_empty():
		return
	var es: Array = a.get("empires", [])
	ref["emp"] = str(m.emp) if str(m.emp) in es else (str(es[0]) if not es.is_empty() else "")
	ref["params"] = MorpheasAdapters.defaults(a)
	_start(ref, str(e["part"]), null, at)


## The part `node` made again with its property `k` at `v` (where it stands, as it's turned).
func set_prop(node: Node3D, k: String, v: Variant, undoable := true) -> void:
	var ref: Dictionary = (node.get_meta("asset_ref", {}) as Dictionary).duplicate(true)
	if ref.is_empty():
		return
	ref["params"][k] = v
	node.set_meta("asset_ref", ref)
	_start(ref, str(node.get_meta("asset_part")), node, Vector3.INF, undoable)


func _start(ref: Dictionary, part: String, node: Node3D, at: Vector3, undoable := true) -> void:
	var a := MorpheasAdapters.find(m.adapters, str(ref["adapter"]))
	var out := {}
	var ctx := {"seed": int(ref["seed"]), "emp": str(ref["emp"]), "params": (ref["params"] as Dictionary).duplicate(true), "anim": {}, "guides": {}, "pre": []}
	var build: Callable = a["build"]
	var src := str(ref["source"])
	var fresh := node == null   # (a new one: where it's found - an empire's, a type's that has it - noted in its ref)
	var task := WorkerThreadPool.add_task(func():
		if fresh:
			var r := make_any(a, part, str(ref["emp"]))
			if r.has("emp"):
				ref["emp"] = r["emp"]
				ref["params"] = r["params"]
			out["r"] = r
		else:
			out["r"] = make(load(src), build, ctx, part), false, "Morpheas: a part")
	_jobs.append({"task": task, "out": out, "node": node, "at": at, "ref": ref, "part": part, "undo": undoable})


## (Worker) Part `part` of adapter `a`, from the first build that has it: a type named after its kind (alone, at its own
## origin - not one of a row, whose place its shader would move too), its defaults (empire `emp_first` first), then
## its other empires, then its other types and sizes (a temple fitting is one empire's, a ram one type's), then a
## property that turns it on (an emblem on its back: emblem_back; one at a time, its own empire) - make()'s
## result with the "emp" and "params" it was found with; or the first build's error (none has it: MAX_TRIES builds).
static func make_any(a: Dictionary, part: String, emp_first := "") -> Dictionary:
	var s: Variant = load(str(a["source"])) if ResourceLoader.exists(str(a["source"])) else null
	if not s is Script:
		return {"error": "no generator"}
	var es: Array = a.get("empires", [])
	var emps: Array = [emp_first] if emp_first in es else []
	for e in es:
		if not e in emps:
			emps.append(e)
	if emps.is_empty():
		emps = [""]
	var base := MorpheasAdapters.defaults(a)
	var sets: Array = [[0, {}]]   # [how many knobs moved off their defaults, {knob: value}] - the fewest first
	for d in a.get("params", []):
		if not (d is Array and d.size() >= 3 and d[2] is Array):
			continue
		var more: Array = []
		for st: Array in sets:
			for v in d[2]:
				if v == d[1]:
					continue
				var o: Dictionary = (st[1] as Dictionary).duplicate()
				o[d[0]] = v
				more.append([int(st[0]) + 1, o])
		sets.append_array(more)
	var kind := AssetParts.kind_of(part)
	for d in a.get("params", []):   # (a type named after it - the sea's "ray": it alone, where it's made - first of all)
		if d is Array and d.size() >= 3 and d[2] is Array and kind in d[2] and d[1] != kind:
			sets.append([-1, {str(d[0]): kind}])
	sets.sort_custom(func(x, y): return int(x[0]) < int(y[0]))
	# (then a property that turns it on - an emblem on its back, steps down: its kind's own first, then the asset's -
	# each choice at its other values, each count from none at its most - one at a time, at the defaults)
	var rows: Array = []
	var own_row := AssetParts.part(AssetParts.of(s), part)
	if own_row.size() >= 4 and own_row[3] is Array:
		rows.append_array(own_row[3])
	for e in AssetProps.flat(AssetProps.of(s)):
		rows.append(e[1])
	for d in rows:
		if not (d is Array and d.size() >= 3):
			continue
		if AssetProps.is_choice(d):
			for i in (d[2] as Array).size():   # (a choice's value: its index)
				if i != int(d[1]):
					sets.append([99, {str(d[0]): i}])
		elif d.size() >= 4 and (d[1] is int or d[1] is float) and float(d[1]) == 0.0:
			sets.append([99, {str(d[0]): d[3]}])
	var first := {}
	var tries := 0
	for st: Array in sets:
		for e in (emps if int(st[0]) < 99 else emps.slice(0, 1)):
			if tries >= MAX_TRIES:
				return first
			tries += 1
			var p := base.duplicate()
			p.merge(st[1], true)
			var r := make(s, a["build"], {"seed": 1, "emp": str(e), "params": p, "anim": {}, "guides": {}, "pre": []}, part)
			if not r.has("error"):
				r["emp"] = str(e)
				r["params"] = p
				return r
			if first.is_empty():
				first = r
	return first


const MAX_TRIES := 160


## (Worker) Part `part` of the asset `s` builds with `ctx`: {mesh (its surfaces, their materials), sockets (the asset's
## space), label} or {error}.
static func make(s: Script, build: Callable, ctx: Dictionary, part: String) -> Dictionary:
	MorpheasBuild.lock.lock()   # (one generator build at a time)
	var r: Variant = build.call(s, ctx)
	if r is Dictionary and not (r as Dictionary).has("error"):
		AssetParts.after_build(s, r, ctx["params"])
	MorpheasBuild.lock.unlock()
	if not r is Dictionary or (r as Dictionary).has("error"):
		return {"error": str((r as Dictionary).get("error", "the build failed")) if r is Dictionary else "the build failed"}
	part = _instance(r, part)   # (a kind, or a kind's entity - "fittings#leg": its first one built)
	var am := ArrayMesh.new()
	var custom: Variant = null   # (a part drawn with per-instance data - a plant's: its size and reach)
	for sf in r.get("surfaces", []):
		if not sf is Dictionary or str(sf.get("part", "")) != part:
			continue
		var xf := Transform3D.IDENTITY
		if sf.get("xform") is Transform3D:
			xf = sf["xform"]
		xf = xf * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(sf.get("scale", 1.0))), Vector3.ZERO)
		var arrs: Array = []
		if sf.get("arrays") is Array:
			arrs = [sf["arrays"]]
		elif sf.get("mesh") is Mesh:
			for i in (sf["mesh"] as Mesh).get_surface_count():
				arrs.append((sf["mesh"] as Mesh).surface_get_arrays(i))
		for a: Array in arrs:
			if not a[Mesh.ARRAY_VERTEX] is PackedVector3Array or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			var b := AssetParts._to_space(a, xf)
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, int(sf.get("format", 0)))
			if sf.has("custom"):
				custom = sf["custom"]
			am.surface_set_material(am.get_surface_count() - 1, MorpheasAdapters.material(sf.get("material", "plain")))
	var n: Variant = r.get("node")
	if n is Node3D:   # (an asset built as nodes: its part's meshes, where they stand in it)
		for mi: MeshInstance3D in (n as Node).find_children("*", "MeshInstance3D", true, false):
			if str(mi.get_meta("asset_part", "")) != part or mi.mesh == null:
				continue
			var xf2 := (n as Node3D).transform * AssetParts._to_root(mi, n)
			for i in mi.mesh.get_surface_count():
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, AssetParts._to_space(mi.mesh.surface_get_arrays(i), xf2))
				var mt: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(i)
				am.surface_set_material(am.get_surface_count() - 1, mt)
		(n as Node).call_deferred("free")   # (made on this worker, never in the tree: freed on the main thread)
	if am.get_surface_count() == 0:
		return {"error": "the asset made no %s" % part}
	return {"mesh": am, "custom": custom, "sockets": (r.get("sockets", {}) as Dictionary).get(part, []), "cage": (r.get("cages", {}) as Dictionary).get(part, {}), "label": AssetParts.label_of(AssetParts.of(s), part), "id": part}


## The instance of a build `r` that `want` names: itself, or the first of that kind (or of that kind's entity).
static func _instance(r: Dictionary, want: String) -> String:
	var ids: Array = []
	for sf in r.get("surfaces", []):
		if sf is Dictionary and sf.has("part"):
			ids.append(str(sf["part"]))
	var n: Variant = r.get("node")
	if n is Node:
		for mi in (n as Node).find_children("*", "MeshInstance3D", true, false):
			if mi.has_meta("asset_part"):
				ids.append(str(mi.get_meta("asset_part")))
	if want in ids:
		return want
	for id: String in ids:
		if ("#" in want and id.begins_with(want)) or id.begins_with(want + "#"):
			return id
	return want


## (Morpheas's frame) Parts made: put in.
func poll() -> void:
	if browser and is_instance_valid(browser) and (m.adapters as Array).size() != _listed:
		_listed = (m.adapters as Array).size()
		browser.set_adapters(m.adapters)
	for j: Dictionary in _jobs.duplicate():
		if not WorkerThreadPool.is_task_completed(int(j["task"])):
			continue
		WorkerThreadPool.wait_for_task_completion(int(j["task"]))
		_jobs.erase(j)
		var r: Dictionary = j["out"].get("r", {})
		if r.has("error") or r.is_empty():
			m._say("the part wasn't made: %s" % str(r.get("error", "no build")))
			continue
		var node: Node3D = j["node"]
		if node != null and is_instance_valid(node):
			_remade(node, r, bool(j.get("undo", true)))
		else:
			_put_new(r, j["ref"], str(r.get("id", j["part"])), j["at"])


## (`undoable` false: the change is one step of someone else's - the shape curves' - made in place)
func _remade(node: Node3D, r: Dictionary, undoable := true) -> void:
	var mi := node as MeshInstance3D
	if mi == null:
		return
	var old: Mesh = mi.mesh
	var new: Mesh = r["mesh"]
	var ref: Dictionary = node.get_meta("asset_ref")
	var olds: Array = node.get_meta("asset_sockets", [])
	var news: Array = r["sockets"]
	if not (r.get("cage", {}) as Dictionary).is_empty():
		node.set_meta("asset_cage", r["cage"])   # (its mesh in the asset's space: the cage as the build has it)
	if not undoable:
		mi.mesh = new
		node.set_meta("asset_sockets", news)
		ed.view.request()
		return
	ed._do("Part property", func():
		mi.mesh = new
		node.set_meta("asset_sockets", news)
		ed.view.request(),
	func():
		mi.mesh = old
		node.set_meta("asset_sockets", olds)
		ed.view.request())
	node.set_meta("asset_ref", ref)


func _put_new(r: Dictionary, ref: Dictionary, part: String, at: Vector3) -> void:
	if ed.model == null:
		ed.new_model(true)
	var mi := MeshInstance3D.new()
	mi.mesh = r["mesh"]
	mi.name = ed._unique(str(r["label"]).validate_node_name())
	mi.set_meta(ed.MESH_OBJECT, true)
	mi.set_meta("asset_part", part)
	mi.set_meta("asset_ref", ref)
	mi.set_meta("asset_sockets", r["sockets"])
	if not (r.get("cage", {}) as Dictionary).is_empty():
		mi.set_meta("asset_cage", r["cage"])   # (its shape curves: Tab - MorpheasCurves)
	# (where it goes: its plug - where it joins - at the point it's dropped; none: its middle, standing there)
	var plug := Vector3.INF
	for sk: Dictionary in r["sockets"]:
		if bool(sk["plug"]):
			plug = sk["at"]
	var bb := (r["mesh"] as Mesh).get_aabb()
	var anchor := plug if plug != Vector3.INF else Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	var to := at if at != Vector3.INF else Vector3.ZERO
	mi.position = to - anchor
	var md: Node = ed.model
	var add := func():
		md.add_child(mi)
		mi.owner = md
		ed._bind_new(mi)
		ed._fill_parts()
		ed.select_part(mi)
	var remove := func():
		md.remove_child(mi)
		if ed.part == mi:
			ed.part = null
		ed._fill_parts()
		ed._show_part()
		ed._update_ui()
		ed.view.request()
	add.call()
	var snapped := _snap(mi)
	var xf := mi.transform
	ed._do("Add part " + str(r["label"]), func():
		if mi.get_parent() == null:
			add.call()
		mi.transform = xf, remove, [mi])
	m._say("%s added%s" % [str(r["label"]), " - snapped onto its socket" if snapped else ""])


## Every node in the scene with sockets (a part on its own, a generated part).
func socketed() -> Array:
	var out: Array = []
	var root: Node = ed.model
	if root == null:
		return out
	for n in root.find_children("*", "Node3D", true, false):
		if n.has_meta("asset_sockets") and not (n.get_meta("asset_sockets") as Array).is_empty() and (n as Node3D).is_visible_in_tree():
			out.append(n)
	return out


## `node` snapped onto the nearest socket of its kind within reach (true - it was).
func _snap(node: Node3D) -> bool:
	if not node.has_meta("asset_sockets"):
		return false
	var s := AssetParts.snap(node, socketed(), reach_of(node))
	if s.is_empty():
		return false
	node.global_transform = s["xform"]
	return true


## (MeshEditor, as parts are moved - each step of a grab) Each part with sockets snapped where it is now, if it's
## right up to a socket of its kind: it sits there while the mouse stays near, and comes away as it moves on.
func snap_while_moving(nodes: Array) -> void:
	for n in nodes:
		if n is Node3D and (n as Node).has_meta("asset_sockets"):
			_snap(n)


## (MeshEditor.confirm_transform: the parts just moved) Each part with sockets snapped, if one's near.
func snap_after_move(nodes: Array) -> void:
	for n in nodes:
		if n is Node3D and (n as Node).has_meta("asset_sockets"):
			if _snap(n):
				m._say("%s snapped onto its socket" % str((n as Node).name))
