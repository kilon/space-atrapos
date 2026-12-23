extends RefCounted
## Morpheas's open scene IS an ECurve model (design external/reports/ecurve_quads/design.md §4.3, §4.4, §9.1, §9.3; the
## metas: contracts_changes.md "L"): under the MeshEditor's model, the ECM's root (meta "ec_model": the ECM's own keys;
## a generated asset's also "ec_gen" - the look's model as built, before your recipe - and "ec_asset") holds the layers,
## bottom first - Node3Ds, meta "ec_layer" (the ECL without its objects; the node's transform its xf, its visibility its
## eye) - and each layer its objects - MeshInstance3Ds, meta "eco" (the ECO; the node's transform is its xf) and
## "eco_key" (what its mesh was made from). A look that isn't ported: its meshes are reference objects (meta
## "ec_reference") in a "reference" layer - shown, never edited.
## Here: the scene made from an ECM (build) and read back (to_ecm); every object meshed on a worker by the one mesher
## (ec_mesher.gd, through ec_cache.gd - the game draws the same); a layer's booleans (positive / negative objects:
## ec_bool.gd) drawn live in its "Booleans" view, the operands' own drawing hidden; the layer weights (shape keys -
## ec_model.gd blend) shown on the objects they blend; the recipe (format 2: what you changed on a generated asset, for
## every seed - Recipes) worked out from the scene, and an object put back as generated (Revert to generated).
## poll(ed) each frame (MorpheasModel.poll) notices edits - an object's ECO or place changed, a layer's eye or weight -
## and re-meshes what they touch, a little at a time, never blocking: jobs are plain dictionaries in the editor's meta
## "ec_jobs"; settle(ed) waits for them (LiveLink, before a hot reload). Static; no class name (live code):
## `const MECM := preload("res://scripts/editor/morpheas/morpheas_ecm.gd")`.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const Mesher := preload("res://scripts/world/ecurve/ec_mesher.gd")
const Cache := preload("res://scripts/world/ecurve/ec_cache.gd")
const EB := preload("res://scripts/world/ecurve/ec_bool.gd")
const MATS := "res://scripts/world/ecurve/ec_materials.gd"

const ROOT_META := "ec_model"
const GEN_META := "ec_gen"
const ASSET_META := "ec_asset"
const LAYER_META := "ec_layer"
const OBJ_META := "eco"
const KEY_META := "eco_key"
## An object node drawn as the game draws it (its mesh at ship_cage.GAME_LEVEL at most): not yet made a full ECurve object -
## that is done when it enters Edit mode (make_full) or an edit re-meshes it.
const LIGHT_META := "ec_light"
const REF_META := "ec_reference"
## A layer's boolean result: a MeshInstance3D child of the layer, never an object (ed.parts() leaves it out).
const VIEW_META := "ec_view"
const BOOL_NODE := "Booleans"
const REFERENCE := "reference"
## How often edits are looked for (s).
const CHECK_EVERY := 0.2
## Jobs started a check (the rest wait for the next).
const JOBS_MAX := 24


# --- What's what ------------------------------------------------------------------------------------

## Mesh objects (morpheas_mesh_obj.gd): ECurve objects whose cage is a plain polygon mesh.
static func MO() -> GDScript:
	return load("res://scripts/editor/morpheas/morpheas_mesh_obj.gd")


static func is_layer(n: Variant) -> bool:
	return n is Node3D and is_instance_valid(n) and (n as Node).has_meta(LAYER_META)


static func is_object(n: Variant) -> bool:
	return n is MeshInstance3D and is_instance_valid(n) and (n as Node).has_meta(OBJ_META)


static func is_reference(n: Variant) -> bool:
	return n is Node and is_instance_valid(n) and (n as Node).has_meta(REF_META)


## The ECM root under the editor's model (null: none - the scene has no ECurve model yet).
static func root_of(ed: Node) -> Node3D:
	if ed == null or not is_instance_valid(ed) or ed.get("model") == null:
		return null
	var mdl: Node3D = ed.model
	if mdl.has_meta(ROOT_META):
		return mdl
	for c in mdl.get_children():
		if c is Node3D and c.has_meta(ROOT_META) and not c.is_queued_for_deletion():
			return c
	return null


## The root, made when missing (your own model: a child "ECM" of the editor's model, one "body" layer in it).
static func ensure_root(ed: Node) -> Node3D:
	var r := root_of(ed)
	if r != null or ed == null or ed.get("model") == null:
		return r
	r = Node3D.new()
	r.name = "ECM"
	r.set_meta(ROOT_META, {"format": "ecm", "v": ECM.V, "name": "", "guides": [], "rig": {}})
	r.set_meta("extras", {"atrapos_group": true})
	(ed.model as Node3D).add_child(r)
	r.owner = ed.model
	add_layer(r, ECM.layer("body", "Body"))
	return r


## Every layer in the scene, bottom first (an ECM's and the reference one).
static func layers(ed: Node) -> Array:
	if ed == null or not is_instance_valid(ed) or ed.get("model") == null:
		return []
	var out: Array = []
	for n in (ed.model as Node).find_children("*", "Node3D", true, false):
		if is_layer(n) and not n.is_queued_for_deletion() and not (n.get_parent() != null and layer_of(n.get_parent()) != null):
			out.append(n)
	return out


## A layer's objects, in order (the reference layer: its meshes).
static func objects(layer: Node) -> Array:
	var out: Array = []
	if layer == null or not is_instance_valid(layer):
		return out
	if is_ref_layer(layer):
		for n in layer.find_children("*", "MeshInstance3D", true, false):
			if not n.has_meta(VIEW_META) and (n as MeshInstance3D).mesh != null:
				out.append(n)
		return out
	for c in layer.get_children():
		if is_object(c) and not c.is_queued_for_deletion():
			out.append(c)
	return out


## The layer node `n` is in (or is) - null: none.
static func layer_of(n: Node) -> Node3D:
	var q := n
	while q != null:
		if is_layer(q):
			return q
		q = q.get_parent()
	return null


## The layer new objects go into: Layers' active one (meta ec_active_layer on the editor's model - the layer node's
## name), else the top one that isn't the reference, else a model made for them (ensure_root). (ct_base.target_layer.)
static func active_layer(ed: Node) -> Node3D:
	if ed == null or not is_instance_valid(ed) or ed.get("model") == null:
		return null
	var want := str((ed.model as Node).get_meta("ec_active_layer", ""))
	var ls: Array = layers(ed).filter(func(l): return not is_ref_layer(l) and not panel_hidden(l))
	for l in ls:
		if str((l as Node).name) == want:
			return l
	if not ls.is_empty():
		return ls[ls.size() - 1]
	var r := ensure_root(ed)
	for l in layers(ed):
		if not is_ref_layer(l) and r != null and r.is_ancestor_of(l):
			return l
	if r != null and r.has_meta(CODE_SRC):   # (the model made by a Tab - only the code's layers: your objects get one of their own)
		var lid := "layer"
		var k := 2
		while not generated_layer(r, lid).is_empty() or tree_layers(r).any(func(x): return str(info(x).get("id", "")) == lid):
			lid = "layer_%d" % k
			k += 1
		return add_layer(r, ECM.layer(lid, "Layer"))
	return null


## Every object of a look's model marked as the look's (`gen` = the asset's id, design §1.2) where the look left it
## blank - before any recipe is put on it (your own objects stay unmarked). In place; returns `ecm`.
static func stamp_gen(ecm: Dictionary, asset: String) -> Dictionary:
	if asset == "":
		return ecm
	for o: Dictionary in ECM.objects(ecm):
		if str(o.get("gen", "")) == "":
			o["gen"] = asset
	return ecm


## (Main thread) The material table made now, before any key is worked out: making it moves ec_materials' version, which
## salts every mesh key - keys made before it (a build's, on its worker) would never match the ones after.
static func warm_table() -> void:
	var mats: Script = load(MATS)
	if mats != null and mats.can_instantiate() and OS.get_thread_caller_id() == OS.get_main_thread_id():
		mats.call("table")


## Sub-layers (design: layers nest - a node's child layers): layer `ln`'s own, in order.
static func sublayers(ln: Node) -> Array:
	if ln == null or not is_instance_valid(ln):
		return []
	return ln.get_children().filter(func(c): return is_layer(c) and not c.is_queued_for_deletion())


## Every layer under `root` (the ECM's - not the reference), parents before their sub-layers.
static func tree_layers(root: Node) -> Array:
	var out: Array = []
	if root == null:
		return out
	for c in root.get_children():
		if is_layer(c) and not is_ref_layer(c) and not c.is_queued_for_deletion():
			out.append(c)
			out.append_array(tree_layers(c))
	return out


## The layer layer `ln` sits in (null: a top layer).
static func parent_layer(ln: Node) -> Node3D:
	var p := ln.get_parent() if ln else null
	return p if is_layer(p) else null


## Whether layer `ln` is meshed - its booleans worked out - on its own: a top layer, a group folder's layer, or one with
## a part of its own (a moving part); else it's organising only, its objects with its parent's.
static func is_unit(ln: Node) -> bool:
	var p := parent_layer(ln)
	if p == null:
		return true
	var part := str(info(ln).get("part", ""))
	return str(info(p).get("id", "")).begins_with("group:") or (part != "" and part != str(info(p).get("part", "")))


static func unit_of(ln: Node) -> Node3D:
	var q: Node = ln
	while q != null and not is_unit(q):
		q = parent_layer(q)
	return q


## A unit's objects: its own and those of its sub-layers that aren't units.
static func unit_objects(ln: Node) -> Array:
	var out := objects(ln)
	for c in sublayers(ln):
		if not is_unit(c):
			out.append_array(unit_objects(c))
	return out


## Node `n`'s place in `top`'s space (the layers between them: theirs).
static func xf_in(n: Node3D, top: Node3D) -> Transform3D:
	var t := n.transform
	var q := n.get_parent() as Node3D
	while q != null and q != top:
		t = q.transform * t
		q = q.get_parent() as Node3D
	return t


## Whether layer `ln` shows: its eye and all its parents'.
static func shown(ln: Node) -> bool:
	var q: Node = ln
	while is_layer(q):
		if not (q as Node3D).visible:
			return false
		q = q.get_parent()
	return true


## Layer `ln`'s weight with its parents' (they cascade: multiplied).
static func eff_weight(ln: Node) -> float:
	var w := 1.0
	var q: Node = ln
	while is_layer(q):
		w *= ECM.weight_of(info(q))
		q = q.get_parent()
	return w


## The ECL record of layer `l` (a copy: change it with set_layer_info).
static func info(l: Node) -> Dictionary:
	var v: Variant = l.get_meta(LAYER_META, {}) if l != null else {}
	if v is String:   # (the game's nodes carry just the id)
		return {"id": v, "name": v}
	return (v as Dictionary).duplicate(true) if v is Dictionary else {}


static func is_ref_layer(l: Node) -> bool:
	return l != null and bool(info(l).get("reference", false))


## Layer `l`'s record with `changes` merged in, and the node following it (its eye, its lock, its name).
static func set_layer_info(l: Node3D, changes: Dictionary) -> void:
	var d := info(l)
	d.merge(changes, true)
	l.set_meta(LAYER_META, d)
	l.visible = bool(d.get("visible", true))
	if bool(d.get("locked", false)):
		l.set_meta("no_select", true)
	else:
		l.remove_meta("no_select")
	var nm := str(d.get("name", d.get("id", "")))
	if nm != "" and str(l.name) != nm.validate_node_name():
		l.name = nm.validate_node_name()


## Object `mi`'s ECO (the scene's own: never change it in place - set_eco a new one).
static func eco(mi: Node) -> Dictionary:
	var v: Variant = mi.get_meta(OBJ_META, {}) if mi != null else {}
	return v if v is Dictionary else {}


## An edit to object `mi`: its new ECO put on it (a new dictionary - undo keeps the old) - eye, lock and name followed, the
## object and its layer re-meshed on a worker.
static func set_eco(mi: MeshInstance3D, o: Dictionary) -> void:
	mi.set_meta(OBJ_META, o)
	if mi.has_meta(LIGHT_META) and not _same_shape(o, mi):
		mi.remove_meta(LIGHT_META)   # (an edited object is a full ECurve object from now on)
	_follow(mi, o)
	remesh(mi)
	var l := unit_of(layer_of(mi)) if layer_of(mi) else null
	if l != null:
		l.remove_meta("ec_bool_sig")   # (its booleans worked out again at the next check)


## Whether `o` draws the same as what object node `mi` shows (only its place, name, eye... changed: LINK_SHAPE's fields alike).
static func _same_shape(o: Dictionary, mi: Node) -> bool:
	var k := str(mi.get_meta(KEY_META, ""))
	return k != "" and key_of(o, true) == k


static func _follow(mi: MeshInstance3D, o: Dictionary) -> void:
	mi.visible = not bool(o.get("hidden", false))
	if bool(o.get("locked", false)):
		mi.set_meta("no_select", true)
	else:
		mi.remove_meta("no_select")
	var nm := str(o.get("name", "")).validate_node_name()
	if nm != "" and str(mi.name) != nm:
		mi.name = nm


## A new ECO: `o` with `changes`.
static func with(o: Dictionary, changes: Dictionary) -> Dictionary:
	var c := ECO.copy(o) if o.has("p") else o.duplicate(true)
	c.merge(changes, true)
	return c


# --- The scene from a model, and back ----------------------------------------------------------------

## The layers of `ecm` put under `root` (its old layers gone - freed: call it on a fresh root or a rebuild's), each object
## a MeshInstance3D: its mesh from `meshes` ({key: Mesh} - made on the build's worker) or the cache, else made on a
## worker (poll). `palette`: the materials' (an empire's - ec_materials.palette_mat).
static func build(root: Node3D, ecm: Dictionary, meshes := {}, palette := "minoa", light := false) -> void:
	var own: Dictionary = ecm.duplicate()
	own.erase("layers")
	root.set_meta(ROOT_META, own)
	root.set_meta("ec_palette", palette)
	for c in root.get_children():
		if is_layer(c):
			root.remove_child(c)
			c.queue_free()
	for l: Dictionary in ecm.get("layers", []):
		var ln := add_layer(root, l)
		for o: Dictionary in l.get("objects", []):
			add_object(ln, o, meshes, light)


## A layer node for ECL `l` (its objects not added) at the top of `root`.
static func add_layer(root: Node3D, l: Dictionary) -> Node3D:
	var ln := Node3D.new()
	var d: Dictionary = l.duplicate(true)
	d.erase("objects")
	d.erase("xf")
	ln.name = str(l.get("name", l.get("id", "Layer"))).validate_node_name()
	ln.transform = l.get("xf", Transform3D.IDENTITY)
	var host: Node3D = root
	var pid := str(l.get("parent", ""))
	if pid != "":
		for c in tree_layers(root):
			if str(info(c).get("id", "")) == pid:
				host = c
				break
	host.add_child(ln, true)
	ln.owner = root.owner if root.owner else root
	set_layer_info(ln, d)
	return ln


## An object node for ECO `o` in layer `ln` (its mesh: `meshes`' or the cache's for its key, else made on a worker).
static func add_object(ln: Node3D, o: Dictionary, meshes := {}, light := false) -> MeshInstance3D:
	return _add_object_as(ln, o, MeshInstance3D.new(), meshes, light)


static func _add_object_as(ln: Node3D, o: Dictionary, mi: MeshInstance3D, meshes := {}, light := false) -> MeshInstance3D:
	if light:
		mi.set_meta(LIGHT_META, true)
	mi.name = str(o.get("name", o.get("id", "Object"))).validate_node_name()
	mi.transform = o.get("xf", Transform3D.IDENTITY)
	mi.set_meta(OBJ_META, o)
	ln.add_child(mi, true)
	mi.owner = ln.owner
	_follow(mi, o)
	var k := key_of(o, light)
	var m: Variant = meshes.get(k)
	if m == null:
		m = Cache.peek(k)
	if m is Mesh:
		_put_mesh(mi, m, k)
	else:
		mi.mesh = ArrayMesh.new()   # (empty till its worker's done: it's a part of the scene from now - selectable)
		remesh(mi)
	return mi


## The scene read back as an ECM (copies; each object's xf its node's place, its eye its node's; the reference layer left
## out).
static func to_ecm(root: Node3D) -> Dictionary:
	var own: Dictionary = (root.get_meta(ROOT_META, {}) as Dictionary).duplicate(true) if root else {}
	var ecm := ECM.make(str(own.get("name", "")))
	for k in own:
		if k != "layers":
			ecm[k] = own[k]
	ecm["format"] = "ecm"
	ecm["v"] = ECM.V
	if root == null:
		return ecm
	for ln in tree_layers(root):
		ecm["layers"].append(layer_record(ln))
	return ecm


## Layer node `ln` as an ECL (its objects copied, placed where their nodes are).
static func layer_record(ln: Node3D) -> Dictionary:
	var l := info(ln)
	l["xf"] = ln.transform
	l["visible"] = ln.visible
	var pl := parent_layer(ln)
	if pl != null:
		l["parent"] = str(info(pl).get("id", ""))
	else:
		l.erase("parent")
	var objs: Array = []
	for mi in objects(ln):
		objs.append(object_record(mi))
	l["objects"] = objs
	if not l.has("part"):
		l["part"] = ""
	if not l.has("pivot"):
		l["pivot"] = {}
	return l


## Object node `mi` as an ECO (a copy; its xf its node's, hidden its node's eye).
static func object_record(mi: Node3D) -> Dictionary:
	var o := ECO.copy(eco(mi)) if eco(mi).has("p") else eco(mi).duplicate(true)
	o["xf"] = mi.transform
	if mi.visible:
		o.erase("hidden")
	else:
		o["hidden"] = true
	return o


# --- Meshing -----------------------------------------------------------------------------------------

## The mesh key of ECO `o` as an object node draws it (its own space).
## `light`: as the game draws it (light_level), not at the object's own subdivision level.
static func key_of(o: Dictionary, light := false) -> String:
	if not o.has("p"):
		return ""
	return Mesher.key(o, _opts(o, light))


static func _opts(o: Dictionary, light := false) -> Dictionary:
	var oo := Mesher.object_opts(o)
	oo.erase("xf")
	if light:
		oo["level"] = light_level(o)
	return oo


## The level an object is drawn at while light: its own, at most the game's (ship_cage.GAME_LEVEL: 4x fewer triangles).
static func light_level(o: Dictionary) -> int:
	var gl: int = (load("res://scripts/world/models/ship_cage.gd") as GDScript).get_script_constant_map()["GAME_LEVEL"]
	return mini(int(o.get("level", 2)), gl)


static func is_light(mi: Node) -> bool:
	return mi != null and bool(mi.get_meta(LIGHT_META, false))


## Object node `mi` made a full ECurve object: its mesh at its own level (on a worker), the light mark gone. Returns whether
## it was light.
static func make_full(mi: MeshInstance3D) -> bool:
	if not is_light(mi):
		return false
	mi.remove_meta(LIGHT_META)
	remesh(mi)
	return true


## The jobs running for editor `ed` ([{task, out, kind, node, key}]).
static func _jobs(ed: Node) -> Array:
	if ed == null:
		return []
	if not ed.has_meta("ec_jobs"):
		ed.set_meta("ec_jobs", [])
	return ed.get_meta("ec_jobs")


static func _ed_of(n: Node) -> Node:
	var q := n
	while q != null:
		if q.get("model") is Node3D and q.has_method("selected_parts"):
			return q
		q = q.get_parent()
	return null


## Object `mi` meshed again (its shown cage - its own, or a layer weight's blend of it: shown_eco) on a worker; nothing to
## do when its mesh is that cage's already. Off the tree (a test, a build being put together): done here.
static func remesh(mi: MeshInstance3D) -> void:
	if not is_object(mi):
		return
	var o := shown_eco(mi)
	if o.is_empty():
		_mask(mi, true)   # (a layer weight leaves it out: its drawing hidden, still there to pick)
		return
	_mask(mi, bool(mi.get_meta("ec_operand_hidden", false)))
	var lt := is_light(mi)
	var k := key_of(o, lt)
	if k == "" or (str(mi.get_meta(KEY_META, "")) == k and mi.mesh != null and mi.mesh.get_surface_count() > 0):
		return
	var hit: Resource = Cache.peek(k)
	if hit is Mesh:
		_put_mesh(mi, hit, k)
		return
	var ed := _ed_of(mi)
	if ed == null or not mi.is_inside_tree():
		_put_mesh(mi, Cache.get_or_build(k, func() -> Resource: return _mesh_of(o, lt)), k)
		return
	var js := _jobs(ed)
	for j: Dictionary in js:
		if j["kind"] == "object" and j["node"] == mi:
			return   # (on its way - or an older shape's: when that's done, _finish meshes what it is by then. One job an
			# object at a time: a drag's preview and the check never both mesh it)
	var out := {}
	var task := WorkerThreadPool.add_task(func(): out["mesh"] = Cache.get_or_build(k, func() -> Resource: return _mesh_of(o, lt)), false, "ECurve object")
	js.append({"task": task, "out": out, "kind": "object", "node": mi, "key": k})


## (Worker) ECO `o` meshed in its own space.
static func _mesh_of(o: Dictionary, light := false) -> Resource:
	o = ECO.copy(o)   # (the mesher may fill in what it works out - on its own copy: the object's key stays)
	var r := Mesher.mesh_object(o, _opts(o, light))
	return Mesher.to_mesh(r.get("surfaces", []))


static func _put_mesh(mi: MeshInstance3D, m: Mesh, k: String) -> void:
	mi.mesh = m
	mi.set_meta(KEY_META, k)
	_dress(mi)
	_as_source(mi, k)


## (a converted reference - adopt) Drawn as the look drew it: its cage as converted (unedited) - the source
## surface itself, its material, colours, UVs, custom channels, normals, culling; edited - the mesher's shape in the
## source surface's material (its culling, its look) - never a stand-in.
static func _as_source(mi: MeshInstance3D, _k: String) -> void:
	var src: Variant = mi.get_meta("ec_source") if mi.has_meta("ec_source") else null
	if not src is Dictionary:
		return
	var mat: Material = (src as Dictionary).get("material")
	if mi.has_meta("outline_was"):
		mi.set_meta("outline_was", (src as Dictionary).get("overlay"))   # (selected: its outline stays on; the source's overlay back when it's let go)
	else:
		mi.material_overlay = (src as Dictionary).get("overlay")
	mi.cast_shadow = int((src as Dictionary).get("shadow", mi.cast_shadow))
	var o := eco(mi)
	if ECO.key(o) == str(src.get("cage", "")) and (src as Dictionary).get("mesh") is Mesh:   # (its cage as converted)
		mi.mesh = src["mesh"]
		mi.material_override = null
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, mat)
	else:
		for i in (mi.mesh.get_surface_count() if mi.mesh else 0):
			mi.set_surface_override_material(i, null)
		mi.material_override = mat


## Each surface's material by its family (a palette material: the model's empire).
static func _dress(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	var root := _root_above(mi)
	var pal := str(root.get_meta("ec_palette", "minoa")) if root else "minoa"
	var MS: Script = load(MATS) if ResourceLoader.exists(MATS) else null
	if MS == null or not MS.can_instantiate():
		return
	for s in mi.mesh.get_surface_count():
		var fam: String = (mi.mesh as ArrayMesh).surface_get_name(s) if mi.mesh is ArrayMesh else Mesher.OPAQUE
		mi.set_surface_override_material(s, MS.palette_mat(pal if pal != "" else "minoa", "glass" if fam == Mesher.GLASS else "hull"))


static func _root_above(n: Node) -> Node3D:
	var q := n
	while q != null:
		if q.has_meta(ROOT_META):
			return q
		q = q.get_parent()
	return null


## Node `q`'s own drawing hidden or shown again - at the renderer only (it stays visible, pickable and selectable).
static func _mask(q: Variant, hide: bool) -> void:
	if q == null or not is_instance_valid(q) or not q is VisualInstance3D:
		return
	var vi := q as VisualInstance3D
	vi.set_meta("ec_masked", hide)
	apply_mask(vi)


## The object's own surface drawn or not: hidden under its layer's booleans (ec_masked), or drawn another way by its
## per-object display (Object view: "solid" - a white copy, "wire" - its lines; object_display.gd sets ec_display).
static func apply_mask(vi: VisualInstance3D) -> void:
	if vi == null or not is_instance_valid(vi) or not vi.get_instance().is_valid():
		return
	var off := bool(vi.get_meta("ec_masked", false)) or str(vi.get_meta("ec_display", "")) in ["solid", "wire"]
	RenderingServer.instance_set_layer_mask(vi.get_instance(), 0 if off else vi.layers)


# --- Layer weights (shape keys) ----------------------------------------------------------------------

## The cage object `mi` shows: its own, or - layer weights under 1, or its id in several layers - the blend of the
## stack it's in (ec_model.gd blend: the bottom one shows the mix; a key above it and an object left out by its weight
## show nothing: {}).
static func shown_eco(mi: Node) -> Dictionary:
	var l := layer_of(mi)
	var root := _root_above(mi)
	var o := eco(mi)
	if l == null or root == null:
		return o
	var v: Dictionary = _view(root)
	if v.is_empty():
		return o
	var id := mi.get_instance_id()
	if not v.has(id):
		return o
	return v[id]


## {object node id: shown ECO ({} - its drawing hidden)} for the objects the layer weights change ({} - none do: every
## object its own). Worked out again when the stack changes (the layers' eyes, weights, members, cages).
static func _view(root: Node3D) -> Dictionary:
	var fr := Engine.get_process_frames()
	if int(root.get_meta("ec_view_frame", -1)) == fr and root.has_meta("ec_view"):
		return root.get_meta("ec_view")   # (once a frame: every object asks)
	root.set_meta("ec_view_frame", fr)
	var sig := _view_sig(root)
	if root.has_meta("ec_view_sig") and int(root.get_meta("ec_view_sig")) == sig:
		return root.get_meta("ec_view", {})
	var lns: Array = tree_layers(root)
	var any := false
	var seen := {}
	for ln in lns:
		if not shown(ln):
			continue
		if eff_weight(ln) < 1.0:
			any = true
		for mi in objects(ln):
			var oid := str(eco(mi).get("id", ""))
			if seen.has(oid):
				any = true
			seen[oid] = true
	var out := {}
	if any:
		var ecm := ECM.make()
		var nodes: Array = []
		for ln in lns:
			var l := info(ln)
			l.erase("parent")   # (cascaded here: the root's space, the eyes and weights down the parents)
			l["xf"] = xf_in(ln, root)
			l["visible"] = shown(ln)
			l["weight"] = eff_weight(ln)
			var objs: Array = []
			var ns: Array = []
			for mi in objects(ln):
				var o: Dictionary = eco(mi).duplicate()   # (shallow: blend copies what it changes)
				o["xf"] = (mi as Node3D).transform
				objs.append(o)
				ns.append(mi)
			l["objects"] = objs
			ecm["layers"].append(l)
			nodes.append(ns)
		var b := ECM.blend(ecm)
		for li in lns.size():
			var kept := {}
			for o: Dictionary in b["layers"][li]["objects"]:
				kept[str(o.get("id", ""))] = o
			for mi: Node in nodes[li]:
				var oid := str(eco(mi).get("id", ""))
				if not kept.has(oid):
					out[mi.get_instance_id()] = {}
					continue
				var ko: Dictionary = kept[oid]
				if ko.get("p") != eco(mi).get("p") or ko.get("e") != eco(mi).get("e"):
					var c: Dictionary = ko.duplicate()
					c["xf"] = (mi as Node3D).transform
					out[mi.get_instance_id()] = c
	root.set_meta("ec_view_sig", sig)
	root.set_meta("ec_view", out)
	return out


static func _view_sig(root: Node3D) -> int:
	var parts: Array = []
	for ln in tree_layers(root):
		parts.append([ln.get_instance_id(), shown(ln), eff_weight(ln), (ln as Node3D).transform])
		for mi in objects(ln):
			parts.append([mi.get_instance_id(), str(eco(mi).get("id", "")), int(mi.get_meta("ec_rev", 0))])
	return hash(parts)


# --- Booleans: a layer's positive and negative objects ---------------------------------------------

## Whether layer `ln` has booleans to work out (a visible positive or negative object).
static func has_booleans(ln: Node) -> bool:
	for mi in unit_objects(ln):
		if (mi as Node3D).visible and int(eco(mi).get("state", 0)) != ECO.NEUTRAL:
			return true
	return false


## The layer's boolean drawing (null: none).
static func bool_view(ln: Node) -> MeshInstance3D:
	return ln.get_node_or_null(BOOL_NODE) as MeshInstance3D if ln else null


## Layer `ln`'s booleans worked out again (a worker: its objects meshed in its space, ec_bool.gd layer) and drawn in its
## Booleans view; the operands' own drawing hidden meanwhile (a negative's ghosted)... none left: the view gone, every
## object drawn as it is. Its result's refused / ignored objects (red in Layers) in meta "ec_bool".
static func remesh_layer(ln: Node3D) -> void:
	if ln == null or not is_layer(ln) or is_ref_layer(ln):
		return
	if not is_unit(ln):   # (a sub-layer organises: its objects are its unit's booleans)
		remesh_layer(unit_of(ln))
		return
	var objs := unit_objects(ln)
	if not has_booleans(ln):
		var bv := bool_view(ln)
		if bv:
			ln.remove_child(bv)
			bv.queue_free()
		ln.remove_meta("ec_bool")
		for mi in objs:
			mi.set_meta("ec_operand_hidden", false)
			mi.transparency = 0.0
			remesh(mi)
		return
	var list: Array = []
	var states: Array = []
	var nodes: Array = []
	for mi in objs:
		if not (mi as Node3D).visible:
			continue
		var o := shown_eco(mi)
		if o.is_empty():
			continue
		var c: Dictionary = o.duplicate()
		c["xf"] = xf_in(mi, ln)
		list.append(c)
		states.append(int(eco(mi).get("state", 0)))
		nodes.append(mi)
	var lkey := Mesher.layer_key_of({"objects": list})
	if str(ln.get_meta("ec_bool_key", "")) == lkey and bool_view(ln) != null:
		return
	var ed := _ed_of(ln)
	var out := {}
	var work := func():
		var res: Array = []
		for o: Dictionary in list:
			res.append(Mesher.mesh_object(o, Mesher.object_opts(o)))
		var b := EB.layer(res, states, null)
		out["mesh"] = Mesher.to_mesh(b["surfaces"])
		out["refused"] = b.get("refused", [])
		out["ignored"] = b.get("ignored", [])
		out["error"] = str(b.get("error", ""))
	if ed == null or not ln.is_inside_tree():
		work.call()
		_put_bool(ln, out, nodes, lkey)
		return
	var js := _jobs(ed)
	for j: Dictionary in js:
		if j["kind"] == "layer" and j["node"] == ln and str(j["key"]) == lkey:
			return
	var task := WorkerThreadPool.add_task(work, false, "ECurve booleans")
	js.append({"task": task, "out": out, "kind": "layer", "node": ln, "key": lkey, "nodes": nodes})


static func _put_bool(ln: Node3D, out: Dictionary, nodes: Array, lkey: String) -> void:
	var bv := bool_view(ln)
	if bv == null:
		bv = MeshInstance3D.new()
		bv.name = BOOL_NODE
		bv.set_meta(VIEW_META, true)
		ln.add_child(bv)
	bv.mesh = out.get("mesh")
	var pal := str(_root_above(ln).get_meta("ec_palette", "minoa")) if _root_above(ln) else "minoa"
	var MS: Script = load(MATS) if ResourceLoader.exists(MATS) else null
	if bv.mesh and MS and MS.can_instantiate():
		for s in bv.mesh.get_surface_count():
			bv.set_surface_override_material(s, MS.palette_mat(pal, "glass" if (bv.mesh as ArrayMesh).surface_get_name(s) == Mesher.GLASS else "hull"))
	var refused: Array = []
	var ignored: Array = []
	for i in out.get("refused", []):
		if int(i) < nodes.size():
			refused.append(str(eco(nodes[int(i)]).get("id", "")))
	for i in out.get("ignored", []):
		if int(i) < nodes.size():
			ignored.append(str(eco(nodes[int(i)]).get("id", "")))
	ln.set_meta("ec_bool", {"refused": refused, "ignored": ignored, "error": str(out.get("error", ""))})
	ln.set_meta("ec_bool_key", lkey)
	for mi in unit_objects(ln):
		# (every object is in the view - neutrals too: one drawing a layer; each object's own hidden under it, a cutter
		# ghosted where it is - you can still pick them all)
		var st := int(eco(mi).get("state", 0))
		mi.set_meta("ec_operand_hidden", st != ECO.NEGATIVE)
		_mask(mi, st != ECO.NEGATIVE)
		mi.transparency = 0.8 if st == ECO.NEGATIVE else 0.0


## Why object `mi` can't take part in its layer's booleans ("" - it can, or it's neutral): open (a rim), or refused /
## ignored by the last result.
static func bool_problem(mi: Node) -> String:
	var o := eco(mi)
	var st := int(o.get("state", 0))
	if st == ECO.NEUTRAL or not o.has("f"):
		return ""
	var m: Dictionary = ECO.mirrored(o) if int(o.get("mirror", 0)) != 0 else o
	if not ECO.is_closed(m):
		return "open (it has a rim): only a closed object can be positive or negative"
	var l := unit_of(layer_of(mi)) if layer_of(mi) else null
	var b: Dictionary = l.get_meta("ec_bool", {}) if l else {}
	var oid := str(o.get("id", ""))
	if oid in b.get("refused", []):
		return "refused: %s" % (str(b.get("error", "")) if str(b.get("error", "")) != "" else "it can't take part")
	if oid in b.get("ignored", []):
		return "nothing to cut: no positive object it meets in its layer"
	return ""


# --- Keeping up with edits ---------------------------------------------------------------------------

## (each frame) Finished jobs put in; every CHECK_EVERY: objects whose ECO changed re-meshed, layers whose booleans or
## blends changed worked out again.
static func poll(ed: Node) -> void:
	if ed == null or not is_instance_valid(ed):
		return
	var js := _jobs(ed)
	for j: Dictionary in js.duplicate():
		if not WorkerThreadPool.is_task_completed(int(j["task"])):
			continue
		WorkerThreadPool.wait_for_task_completion(int(j["task"]))
		js.erase(j)
		_finish(j)
	var t := Time.get_ticks_msec()
	if t - int(ed.get_meta("ec_check_t", 0)) < int(CHECK_EVERY * 1000.0):
		return
	ed.set_meta("ec_check_t", t)
	check(ed)


static func _finish(j: Dictionary) -> void:
	var n: Variant = j["node"]
	if not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
		return
	var out: Dictionary = j["out"]
	if j["kind"] == "object":
		var mi := n as MeshInstance3D
		var o := shown_eco(mi)
		if out.get("mesh") is Mesh and not o.is_empty() and key_of(o, is_light(mi)) == str(j["key"]):
			_put_mesh(mi, out["mesh"], str(j["key"]))
		elif not o.is_empty():
			if out.get("mesh") is Mesh:
				_put_mesh(mi, out["mesh"], str(j["key"]))   # (the shape a moment ago - nearer than the one before it)
			remesh(mi)   # (changed again meanwhile: what it is now)
	elif out.has("mesh"):
		_put_bool(n, out, j.get("nodes", []), str(j["key"]))


## What changed since the last look, re-meshed (a few jobs a check: a big model's edits catch up over some frames).
static func check(ed: Node) -> void:
	var started := 0
	var vsigs := {}
	var root0 := root_of(ed)
	sync_links(root0)
	for ln in tree_layers(root0).filter(func(q): return is_unit(q)):
		var bsig: Array = []
		for mi in unit_objects(ln):
			var o := eco(mi)
			var h := hash(o)
			if int(mi.get_meta("ec_hash", 0)) != h:
				mi.set_meta("ec_hash", h)
				mi.set_meta("ec_rev", int(mi.get_meta("ec_rev", 0)) + 1)
				_follow(mi, o)
			bsig.append([h, xf_in(mi, ln), (mi as Node3D).visible and shown(layer_of(mi))])
		bsig.append([shown(ln), eff_weight(ln)])
		var root := _root_above(ln)
		if root:
			if not vsigs.has(root):
				vsigs[root] = _view_sig(root)
			bsig.append(vsigs[root])
		var s := hash(bsig)
		if int(ln.get_meta("ec_bool_sig", 0)) == s:
			continue
		if started >= JOBS_MAX:
			return
		ln.set_meta("ec_bool_sig", s)
		for mi in unit_objects(ln):
			var k := key_of(shown_eco(mi), is_light(mi)) if not shown_eco(mi).is_empty() else ""
			if k == "" or str(mi.get_meta(KEY_META, "")) != k or bool(mi.get_meta("ec_masked", false)) != bool(mi.get_meta("ec_operand_hidden", false)):
				remesh(mi)
				started += 1
		if has_booleans(ln) or bool_view(ln) != null:
			remesh_layer(ln)
			started += 1


## What linked duplicates share (Blender's Alt+D: one mesh): the cage, its edges, materials and level - each keeps its own
## id, name, place, mirror, state, eye and lock.
const LINK_SHAPE := ["p", "pf", "f", "e", "fm", "mats", "fa", "fuv", "wb", "ww", "bones", "level", "smooth", "ng", "ngc", "ngm"]


static func _link_hash(o: Dictionary) -> int:
	return hash(LINK_SHAPE.map(func(k): return o.get(k)))


## The objects under `root` by link id ({link: [objects]}; only links of two or more).
static func link_groups(root: Node3D) -> Dictionary:
	var out := {}
	if root == null:
		return out
	for ln in tree_layers(root):
		for mi in objects(ln):
			var lk := str(eco(mi).get("link", ""))
			if lk != "":
				if not out.has(lk):
					out[lk] = []
				out[lk].append(mi)
	for lk in out.keys():
		if (out[lk] as Array).size() < 2:
			out.erase(lk)
	return out


## Linked duplicates kept one shape: a member whose shape changed since the last look (an edit, a drag's live step, an
## undo) has it copied to the rest of its group - they re-mesh as any changed object does.
static func sync_links(root: Node3D) -> void:
	var gs := link_groups(root)
	for lk in gs:
		var g: Array = gs[lk]
		var src: Node = null
		for mi in g:
			if int(mi.get_meta("ec_link_h", 0)) != _link_hash(eco(mi)):
				src = mi
				break
		if src == null:
			continue
		var sh := eco(src)
		var hs := _link_hash(sh)
		for mi in g:
			if mi != src and _link_hash(eco(mi)) != hs:
				var o: Dictionary = eco(mi).duplicate(true)
				for k in LINK_SHAPE:
					if sh.has(k):
						o[k] = sh[k].duplicate(true) if (sh[k] is Dictionary or sh[k] is Array) else sh[k]
					else:
						o.erase(k)
				mi.set_meta(OBJ_META, o)
			mi.set_meta("ec_link_h", hs)


## Every job waited for (LiveLink before a hot reload, a test, Morpheas closing) and put in.
static func settle(ed: Node) -> void:
	if ed == null or not is_instance_valid(ed) or not ed.has_meta("ec_jobs"):
		return
	var js := _jobs(ed)
	while not js.is_empty():
		var j: Dictionary = js.pop_front()
		WorkerThreadPool.wait_for_task_completion(int(j["task"]))
		_finish(j)


## The jobs let go without waiting (a rebuild or leaving: their nodes are going) - each waited for once it's done
## (MorpheasBuild.wait_later), never on the main thread now: a mesh made on a worker may need the main thread.
static func drop(ed: Node) -> void:
	if ed == null or not is_instance_valid(ed) or not ed.has_meta("ec_jobs"):
		return
	for j: Dictionary in _jobs(ed):
		MorpheasBuild.wait_later(int(j["task"]))
	ed.set_meta("ec_jobs", [])


## Jobs still running.
static func busy(ed: Node) -> bool:
	return ed != null and is_instance_valid(ed) and not (ed.get_meta("ec_jobs", []) as Array).is_empty()


# --- Generated objects: the recipe, reverting --------------------------------------------------------

## The look's object `id` as generated ({} - none: yours).
static func generated(root: Node3D, id: String) -> Dictionary:
	var g: Dictionary = root.get_meta(GEN_META, {}) if root else {}
	if g.is_empty():
		return {}
	var h := ECM.find(g, id)
	return h.get("object", {})


## The generated layer `id`'s record ({} - none: yours).
static func generated_layer(root: Node3D, id: String) -> Dictionary:
	var g: Dictionary = root.get_meta(GEN_META, {}) if root else {}
	return ECM.find_layer(g, id) if not g.is_empty() else {}


## What makes two objects' records differ beyond their state and level (cage, materials, name, place, eye, lock...).
static func _sig(o: Dictionary, xf: Transform3D) -> Array:
	var c := ECO.canonical(o) if o.has("p") else [o]
	if c.size() > 6:
		c[6] = 0   # (the level: its own record)
	return [c, str(o.get("name", "")), str(o.get("part", "")), bool(o.get("hidden", false)), bool(o.get("locked", false)), _xf_round(xf)]


static func _xf_round(t: Transform3D) -> Array:
	var out: Array = []
	for v in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
		out.append(Vector3(snappedf(v.x, 1e-5), snappedf(v.y, 1e-5), snappedf(v.z, 1e-5)))
	return out


## Whether object `mi` differs from what its generator made (it carries an override: edited) - false for yours.
static func edited(mi: Node) -> bool:
	var root := _root_above(mi)
	var o := eco(mi)
	var g := generated(root, str(o.get("id", "")))
	if g.is_empty():
		return false
	var l := layer_of(mi)
	var gl := generated_layer(root, str(info(l).get("id", ""))) if l else {}
	if gl.is_empty():
		return true   # (moved into a layer of yours)
	var here: Transform3D = (gl.get("xf", Transform3D.IDENTITY) as Transform3D).affine_inverse() * (l as Node3D).transform * (mi as Node3D).transform
	var rec := o.duplicate()
	rec["hidden"] = not (mi as Node3D).visible
	return _sig(rec, here) != _sig(g, g.get("xf", Transform3D.IDENTITY)) or int(o.get("state", 0)) != int(g.get("state", 0)) \
		or int(o.get("level", 2)) != int(g.get("level", 2))


## The recipe (format 2) of the scene: what's changed from what the look made - objects edited (overrides: whole), taken
## away (null), state and level alone (states / levels), objects of yours and your layers (added), the layers' eyes, locks,
## order and weights. {} - not a generated asset.
static func recipe_of(root: Node3D) -> Dictionary:
	if root == null or not root.has_meta(GEN_META):
		return {}
	var g: Dictionary = root.get_meta(GEN_META)
	var r := {"format": 2, "asset": str(root.get_meta(ASSET_META, "")), "overrides": {}, "added": [], "states": {}, "levels": {}, "mats": {},
		"layers": {}, "weights": {}}
	var seen := {}
	var unused := _unused_twins(root)   # (parts Tab converted, left as they were: not yours to keep - revert_unused)
	var lns: Array = tree_layers(root)
	var order_gen: Array = (g.get("layers", []) as Array).map(func(l): return str(l.get("id", "")))
	var order_now: Array = []
	for ln: Node3D in lns:
		var li := info(ln)
		var lid := str(li.get("id", ""))
		order_now.append(lid)
		var gl := ECM.find_layer(g, lid)
		if gl.is_empty():
			if objects(ln).filter(func(x): return not unused.has(str(eco(x).get("id", "")))).is_empty() and sublayers(ln).is_empty():
				continue   # (an empty layer of yours - the one made for new objects: nothing to keep)
			var lr := layer_record(ln)
			if lr.get("objects") is Array:
				lr["objects"] = (lr["objects"] as Array).filter(func(x): return not (x is Dictionary and unused.has(str(x.get("id", "")))))
			r["added"].append(lr)
			for mi in objects(ln):
				seen[str(eco(mi).get("id", ""))] = true
			continue
		var lrec := {}
		if ln.visible != bool(gl.get("visible", true)):
			lrec["visible"] = ln.visible
		if bool(li.get("locked", false)) != bool(gl.get("locked", false)):
			lrec["locked"] = bool(li.get("locked", false))
		var pnow := str(info(parent_layer(ln)).get("id", "")) if parent_layer(ln) else ""
		if pnow != str(gl.get("parent", "")):
			lrec["parent"] = pnow
		if not lrec.is_empty():
			r["layers"][lid] = lrec
		var w := ECM.weight_of(li)
		if absf(w - ECM.weight_of(gl)) > 1e-4:
			r["weights"][lid] = w
		var to_gen: Transform3D = (gl.get("xf", Transform3D.IDENTITY) as Transform3D).affine_inverse() * ln.transform
		var mine: Array = []
		for mi in objects(ln):
			var o := object_record(mi)
			var oid := str(o.get("id", ""))
			seen[oid] = true
			if unused.has(oid):
				continue
			var go := ECM.find(g, oid)
			var gobj: Dictionary = go.get("object", {})
			if go.is_empty():
				o["xf"] = to_gen * (o["xf"] as Transform3D)
				mine.append(o)
				continue
			if str(g["layers"][int(go["layer"])].get("id", "")) != lid:
				o["xf"] = to_gen * (o["xf"] as Transform3D)
				mine.append(o)   # (moved here from its own layer: joined to this one - apply_recipe takes it out of the other)
				continue
			o["xf"] = to_gen * (o["xf"] as Transform3D)
			if _sig(o, o["xf"]) != _sig(gobj, gobj.get("xf", Transform3D.IDENTITY)):
				r["overrides"][oid] = o
				continue
			if int(o.get("state", 0)) != int(gobj.get("state", 0)):
				r["states"][oid] = int(o.get("state", 0))
			if int(o.get("level", 2)) != int(gobj.get("level", 2)):
				r["levels"][oid] = int(o.get("level", 2))
		if not mine.is_empty():
			var al: Dictionary = gl.duplicate()
			al["objects"] = mine
			r["added"].append(al)
	var mixed := root.has_meta(CODE_SRC)   # (an asset shown as its code makes it: only the objects made ECurves so far are yours to drop)
	var conv: Dictionary = root.get_meta(CONVERTED, {})
	for go in ECM.objects(g):
		var oid := str(go.get("id", ""))
		if not seen.has(oid) and (not mixed or conv.has(oid)) and not unused.has(oid):
			r["overrides"][oid] = null
	if order_now != order_gen.filter(func(x): return x in order_now) or order_now.size() != order_gen.filter(func(x): return x in order_now).size() + (r["added"] as Array).filter(func(l): return not str(l.get("id", "")) in order_gen).size():
		for i in order_now.size():
			if not (r["layers"] as Dictionary).has(order_now[i]):
				r["layers"][order_now[i]] = {}
			r["layers"][order_now[i]]["order"] = i
	return r


## Object `mi` as its look made it (its override dropped: cage, place, state, level, name): the new ECO ({} - it isn't a
## generated one, or it's as generated already). The node put back in its own layer is the caller's (Layers: one undo step).
static func generated_now(mi: Node) -> Dictionary:
	var root := _root_above(mi)
	var o := eco(mi)
	var g := generated(root, str(o.get("id", "")))
	if g.is_empty() or not edited(mi):
		return {}
	return ECO.copy(g)


## The layer node object `id` belongs in as generated (null: its layer isn't in the scene).
static func generated_home(root: Node3D, id: String) -> Node3D:
	var g: Dictionary = root.get_meta(GEN_META, {}) if root else {}
	var h := ECM.find(g, id) if not g.is_empty() else {}
	if h.is_empty():
		return null
	var lid := str(g["layers"][int(h["layer"])].get("id", ""))
	for c in root.get_children():
		if is_layer(c) and str(info(c).get("id", "")) == lid:
			return c
	return null


# --- Reference objects (a look not ported yet) ------------------------------------------------------

## Generated meshes under `root` (an unported look's build) made reference objects: the root a "reference" layer, its
## meshes shown but never edited (meta ec_reference).
static func mark_reference(root: Node3D) -> void:
	root.set_meta(LAYER_META, {"id": REFERENCE, "name": "Reference", "visible": true, "locked": true, "reference": true, "part": "", "pivot": {}})
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		mi.set_meta(REF_META, true)
	hide_adopted(root)


## A reference built again (a rebuild, a mode change): its meshes that already have a converted twin (an ECurve object
## of that name made from one, in a layer under the same model) taken out - never both drawn in one place.
static func hide_adopted(root: Node3D) -> void:
	var model := root.get_parent()
	if model == null:
		return
	var names := {}
	for q in model.find_children("*", "MeshInstance3D", true, false):
		if q.has_meta("ec_source") and q.has_meta("eco") and not root.is_ancestor_of(q):
			names[str(q.name)] = true
	if names.is_empty():
		return
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if names.has(str(mi.name)):
			_drop_ref(mi)


## Reference meshes `refs` made ECurve objects for editing (the user, 2026-12-10: Edit mode on any look; "every ecurve
## edge to correspond to the edges of the geometry"): each converted exactly (morpheas_exact.gd - every point, every
## side, level 0) into the layer "Converted" of the scene's model, where it stands; the reference hidden. The new nodes.
static func adopt(ed: Node, refs: Array) -> Array:
	var r := ensure_root(ed)
	if r == null:
		return []
	var stash := {}
	var by_code := adopt_code(r, refs, {}, stash)   # (the code's own cages for the parts picked - only those parts: the rest stay plain)
	refs = refs.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion() and x.is_inside_tree())
	var exact := _adopt_exact(ed, r, refs, stash) if not refs.is_empty() else []
	_twins_add(ed, r, stash)
	return by_code + exact


# --- Twins: a part converted on Tab and left as it was goes back to plain -------------------------------
# (the user, 2026-12-17: "when I go to edit mode and you convert to e-curves, and I don't change anything, and then go
# back to object mode, delete the e-curves completely ... Only store e-curves that have modified the mesh". Tab sets the
# part's plain pieces aside - out of the scene, kept (never hidden: _drop_ref's reason) - and notes what its new ECurve
# objects were; leaving Edit mode (revert_unused) gives every part whose objects are all as they were made its plain
# pieces back and deletes the objects.)

const TWINS := "ec_twins"   # (on the model's root) [{key, objs, sigs, plain: [[node, parent, index, owner]], ids, mark}]


static func _twin_sig(mi: Node) -> Array:
	var l := layer_of(mi)
	return [eco(mi).hash(), (mi as Node3D).transform, (mi as Node3D).visible, l.get_instance_id() if l else 0]


static func _twins_add(ed: Node, r: Node3D, stash: Dictionary) -> void:
	var tw: Array = r.get_meta(TWINS, [])
	var u: Variant = ed.get("_undo")
	var mark: Variant = (u as Array).back() if u is Array and not (u as Array).is_empty() else null
	for k in stash:
		var e: Dictionary = stash[k]
		var objs: Array = (e.get("objs", []) as Array).filter(func(x): return is_instance_valid(x))
		if objs.is_empty() or (e.get("plain", []) as Array).is_empty():
			for q in e.get("plain", []):   # (nothing made for it: its pieces back where they were)
				_put_back(q)
			continue
		tw.append({"key": k, "objs": objs, "sigs": objs.map(func(x): return _twin_sig(x)), "plain": e["plain"],
			"ids": e.get("ids", objs.map(func(x): return str(eco(x).get("id", "")))), "mark": mark})
	r.set_meta(TWINS, tw)


## A plain piece set aside by Tab ([node, parent, index, owner]) put back in its place.
static func _put_back(q: Array) -> Node:
	var n: Node = q[0]
	var par: Node = q[1]
	if not is_instance_valid(n):
		return null
	if not is_instance_valid(par) or par.is_queued_for_deletion():
		n.free()
		return null
	if n.get_parent() == null:
		par.add_child(n)
		par.move_child(n, mini(int(q[2]), par.get_child_count() - 1))
		if is_instance_valid(q[3]) and (q[3] as Node).is_ancestor_of(n):
			n.owner = q[3]
	return n


## (leaving Edit mode) Every part converted on Tab whose ECurve objects are all as they were made: the objects deleted,
## its plain pieces back. The plain nodes put back.
static func revert_unused(ed: Node) -> Array:
	var r := root_of(ed)
	if r == null or not r.has_meta(TWINS):
		return []
	var keep: Array = []
	var back: Array = []
	var gone: Array = []
	for e: Dictionary in r.get_meta(TWINS):
		var objs: Array = e["objs"]
		var same := objs.all(func(x): return is_instance_valid(x) and not (x as Node).is_queued_for_deletion() and (x as Node).get_parent() != null)
		for i in objs.size():
			if same and _twin_sig(objs[i]) != e["sigs"][i]:
				same = false
		if not same:
			keep.append(e)   # (edited: kept as ECurve objects - its plain pieces kept aside still: Convert back to procedural mesh, to_code)
			continue
		gone.append(e)
	if gone.is_empty():
		return []
	var conv: Dictionary = r.get_meta(CONVERTED, {}).duplicate()
	var layers := {}
	for e: Dictionary in gone:
		for x in e["objs"]:
			var l := layer_of(x)
			if l:
				layers[l] = true
			x.get_parent().remove_child(x)
			x.queue_free()
		for id in e["ids"]:
			conv.erase(id)
		for q in e["plain"]:
			var n := _put_back(q)
			if n:
				back.append(n)
	r.set_meta(CONVERTED, conv)
	for l in layers:   # (the layers they made, left empty: out)
		while l is Node3D and is_instance_valid(l) and is_layer(l) and not is_ref_layer(l) and l != r and objects(l).filter(func(x): return not x.is_queued_for_deletion()).is_empty() and sublayers(l).is_empty():
			var p: Node = l.get_parent()
			p.remove_child(l)
			l.queue_free()
			l = p
	r.set_meta(TWINS, keep)
	_trim_undo(ed, gone, keep)
	return back


## The undo steps made since the reverted parts were converted (steps on objects no longer there) dropped - only when no
## part kept was converted in the same while.
static func _trim_undo(ed: Node, gone: Array, kept: Array) -> void:
	var u: Variant = ed.get("_undo")
	if not u is Array:
		return
	var at := -1
	for e in gone:
		var m: Variant = e["mark"]
		var i := 0 if m == null else (u as Array).find_custom(func(x): return is_same(x, m)) + 1
		if m != null and i == 0:
			i = -1   # (its mark rolled off the stack: nothing to trim safely)
		if i >= 0 and (at < 0 or i < at):
			at = i
	if at < 0 or at >= (u as Array).size():
		return
	for e in kept:   # (a part kept that was converted after that point: its steps stay)
		var m: Variant = e["mark"]
		if m == null or (u as Array).find_custom(func(x): return is_same(x, m)) + 1 >= at:
			return
	(u as Array).resize(at)
	var rd: Variant = ed.get("_redo")
	if rd is Array:
		(rd as Array).clear()


## The ids of the objects of parts Tab converted that are still as they were made (theirs and the ones joined into them).
static func _unused_twins(r: Node) -> Dictionary:
	var out := {}
	for e: Dictionary in r.get_meta(TWINS, []):
		var objs: Array = e["objs"]
		var same := objs.all(func(x): return is_instance_valid(x) and not (x as Node).is_queued_for_deletion() and (x as Node).get_parent() != null)
		for i in objs.size():
			if same and _twin_sig(objs[i]) != e["sigs"][i]:
				same = false
		if same:
			for x in objs:
				out[str(eco(x).get("id", ""))] = true
			for id in e["ids"]:
				out[str(id)] = true
	return out


## Whether ECurve object `n` is a part made by code converted (Tab, or put back by a rebuild with your edits).
static func is_code_twin(n: Node) -> bool:
	if not is_object(n):
		return false
	var r := _root_above(n)
	if r == null or not r.has_meta(CODE_SRC):
		return false
	var id := str(eco(n).get("id", ""))
	return n.has_meta(CODE_AT) or (r.get_meta(CONVERTED, {}) as Dictionary).has(id)


## (Convert back to procedural mesh - the user, 2026-12-17: "discard any eCurve object, any eCurve editing ... revert it
## back to its procedural mesh ... also in the case when the eCurve object has actually edits") ECurve objects `nodes`
## that are code parts given back as their code makes them, every edit dropped: a part converted since the last build -
## its plain piece put back, one undo step; one put back by a build (your saved edits) - the asset built again without
## that part's edits. How many parts.
static func to_code(ed: Node, nodes: Array) -> int:
	var r := root_of(ed)
	if r == null or not r.has_meta(CODE_SRC):
		return 0
	nodes = nodes.filter(func(x): return is_instance_valid(x) and is_code_twin(x))
	var tw: Array = r.get_meta(TWINS, [])
	var hit: Array = tw.filter(func(e): return (e["objs"] as Array).any(func(x): return x in nodes))
	var rest: Array = nodes.filter(func(x): return not hit.any(func(e): return x in (e["objs"] as Array)))
	var n := hit.size()
	if not hit.is_empty():
		var objs: Array = []
		var where: Array = []
		for e in hit:
			for x in e["objs"]:
				if is_instance_valid(x) and (x as Node).get_parent() != null:
					objs.append(x)
					where.append([x, (x as Node).get_parent(), (x as Node).get_index(), (x as Node).owner])
		var plain: Array = []
		for e in hit:
			plain.append_array(e["plain"])
		var ids: Array = []
		for e in hit:
			ids.append_array(e["ids"])
		var do_it := func():
			for w in where:
				if is_instance_valid(w[0]) and (w[0] as Node).get_parent():
					(w[0] as Node).get_parent().remove_child(w[0])
			for q in plain:
				_put_back(q)
			var c: Dictionary = r.get_meta(CONVERTED, {}).duplicate()
			for id in ids:
				c.erase(id)
			r.set_meta(CONVERTED, c)
			r.set_meta(TWINS, (r.get_meta(TWINS, []) as Array).filter(func(e): return not hit.any(func(h): return is_same(h, e))))
			if ed.has_method("select_parts"):
				ed.select_parts(plain.map(func(q): return q[0]).filter(func(x): return is_instance_valid(x)))
		var undo_it := func():
			for q in plain:
				if is_instance_valid(q[0]) and (q[0] as Node).get_parent():
					(q[0] as Node).get_parent().remove_child(q[0])
			for w in where:
				if is_instance_valid(w[0]) and is_instance_valid(w[1]) and (w[0] as Node).get_parent() == null:
					(w[1] as Node).add_child(w[0])
					(w[1] as Node).move_child(w[0], mini(int(w[2]), (w[1] as Node).get_child_count() - 1))
					(w[0] as Node).owner = w[3] if is_instance_valid(w[3]) else null
			var c: Dictionary = r.get_meta(CONVERTED, {}).duplicate()
			for id in ids:
				c[id] = true
			r.set_meta(CONVERTED, c)
			r.set_meta(TWINS, (r.get_meta(TWINS, []) as Array) + hit)
			if ed.has_method("select_parts"):
				ed.select_parts(objs.filter(func(x): return is_instance_valid(x)))
		if ed.has_method("_do"):
			ed._do("Convert back to procedural mesh", do_it, undo_it, objs)
		else:
			do_it.call()
	if not rest.is_empty():
		n += _to_code_rebuild(ed, r, rest)
	return n


## Code parts `rest` put back by a build (no plain piece kept): the asset built again with your recipe less their edits.
static func _to_code_rebuild(ed: Node, r: Node3D, rest: Array) -> int:
	var rec := recipe_of(r)
	var gen: Dictionary = r.get_meta(GEN_META, {})
	var ids := {}
	for x in rest:
		var id := str(eco(x).get("id", ""))
		ids[id] = true
		var h := ECM.find(gen, id)
		var part := str((h.get("object", {}) as Dictionary).get("part", "")) if not h.is_empty() else ""
		if part != "" and not id.begins_with("converted/"):
			for o: Dictionary in ECM.objects(gen):   # (the part's every cage - the ones joined into it too)
				if str(o.get("part", "")) == part:
					ids[str(o.get("id", ""))] = true
	for k in ["overrides", "states", "levels", "mats"]:
		var d: Dictionary = rec.get(k, {})
		for id in ids:
			d.erase(id)
	for l in rec.get("added", []):
		if l is Dictionary and l.get("objects") is Array:
			l["objects"] = (l["objects"] as Array).filter(func(o): return not (o is Dictionary and ids.has(str(o.get("id", "")))))
	rec["added"] = (rec.get("added", []) as Array).filter(func(l): return not (l is Dictionary and (l.get("objects", []) as Array).is_empty() and not (rec.get("layers", {}) as Dictionary).has(str(l.get("id", "")))))
	var mdl: Node = ed.get("model")
	var mo: Variant = _morpheas_of(ed)
	if mdl == null or mo == null:
		return 0
	mdl.set_meta("ec_recipe_load", rec)
	mo.request_build(0.0)
	return rest.size()


static func _morpheas_of(ed: Node) -> Variant:
	var q: Node = ed
	while q != null:
		if q.has_method("request_build") and q.get("model") != null:
			return q
		q = q.get_parent()
	return null


## Parts set aside by Tab and still waiting (a rebuild or the model's root going): their plain pieces freed.
static func free_twins(r: Node) -> void:
	if r == null or not is_instance_valid(r) or not r.has_meta(TWINS):
		return
	for e: Dictionary in r.get_meta(TWINS):
		for q in e["plain"]:
			if is_instance_valid(q[0]) and (q[0] as Node).get_parent() == null:
				(q[0] as Node).free()
	r.remove_meta(TWINS)


## A plain piece set aside for part `key` in `stash` (out of the scene, kept) - null stash: taken out for good.
static func _set_aside(mi: Node, key: String, stash: Variant) -> void:
	if not stash is Dictionary:
		_drop_ref(mi)
		return
	if mi == null or not is_instance_valid(mi) or mi.is_queued_for_deletion() or mi.get_parent() == null:
		return
	var e: Dictionary = (stash as Dictionary).get_or_add(key, {"objs": [], "plain": []})
	var par := mi.get_parent()
	(e["plain"] as Array).append([mi, par, mi.get_index(), mi.owner])
	par.remove_child(mi)


# --- Made by code: the asset's own objects, ECurves only for what you edit -----------------------------
# (the user, 2026-12-17: "the conversion happens only when a specific object of that asset enters edit mode ... only
# that object, not the entire asset, is converted to e-curves ... The rest of the asset is not affected". An asset opens
# in Morpheas as its code makes it - plain meshes, a part an object: the build's collection a reference layer "Made by
# code" (meta CODE_SRC: how to build its cages). Tab on one (adopt) makes that part's ECurve objects from the code's own
# cages - the look built with cages on, once, kept on the collection (CODE_MODEL) - in the scene's ECurve model
# (ensure_root: its layers as the code's), the plain part taken out. A part the code has no cage for: converted exactly
# (_adopt_exact). Only converted objects are the recipe's business (CONVERTED: recipe_of); a rebuild puts your edited
# parts back alone (readopt).)

const CODE_MODEL := "ec_code_model"   # (on the build's collection) the asset's ECurve model as its code makes it
const CODE_SRC := "ec_code_src"       # {id, seed, emp, params, title}: how to build it (on the collection; copied on the model's root)
const CONVERTED := "ec_converted"     # (on the model's root) {object id: true} - the generated objects made ECurve objects so far


## The build's collection `coll` (a plain build: its parts as its code makes them) made the reference layer "Made by
## code"; `src` - how its cages are built when a part is edited.
static func code_scene(coll: Node3D, src: Dictionary) -> void:
	mark_reference(coll)
	set_layer_info(coll, {"name": "Made by code", "locked": false})
	coll.remove_meta("no_select")
	coll.set_meta(CODE_SRC, src)
	var i := 0
	for mi in coll.find_children("*", "MeshInstance3D", true, false):   # (each piece's place: a converted part shown there - panel_twins)
		mi.set_meta(CODE_ORDER, float(i))
		mi.set_meta(CODE_XF, [mi.transform, mi.visible])   # (as built: Revert puts a moved, turned, scaled or hidden piece back)
		i += 1


const CODE_ORDER := "ec_code_order"   # (a plain piece) its place among the code's parts
const CODE_XF := "ec_code_xf"         # (a plain piece) [transform, visible] as the code built it
const CODE_AT := "ec_code_at"         # (an ECurve object Tab made of a part) {order, name}: the place and the name of the piece it stands for


## (Layers) A layer of a code-made asset's model kept out of sight: the code's own layers (and "Converted") hold the
## objects Tab made, shown in "Made by code" where their parts were (the user, 2026-12-17: "don't mess with its layers
## ... I want to replace the old object ... and still be in the same layer, in the same sub-layer").
static func panel_hidden(l: Node) -> bool:
	var r := _root_above(l)
	if r == null or not r.has_meta(CODE_SRC) or not is_layer(l) or is_ref_layer(l):
		return false
	var id := str(info(l).get("id", ""))
	return id == "converted" or not generated_layer(r, id).is_empty()


## (Layers) The ECurve objects Tab made of `coll`'s parts that are shown in its place (in a hidden layer still).
static func panel_twins(ed: Node) -> Array:
	var r := root_of(ed)
	var out: Array = []
	if r == null or not r.has_meta(CODE_SRC):
		return out
	for l in tree_layers(r):
		if panel_hidden(l):
			for o in objects(l):
				if o.has_meta(CODE_AT):
					out.append(o)
	return out


static func _code_at(mi: Node) -> Dictionary:
	return {"order": float(mi.get_meta(CODE_ORDER, 0.0)), "name": str(mi.name)}


## The asset's model as its code makes it with ECurve cages (`coll`'s CODE_MODEL, built now when missing - the look run
## once with cages on, this thread only): {} when its code makes none.
static func code_model(coll: Node3D) -> Dictionary:
	var gen := _code_model(coll)
	if not gen.is_empty() and not gen.has("levels_met"):
		gen["levels_met"] = true
		_meet_levels(coll, gen)
	return gen


## Each part's cages of `gen` at the level that draws it nearest the resolution of the plain mesh shown (`coll`'s): Tab
## changes nothing you see - the user, 2026-12-23: "Why when I'm going to edit mode, it goes high resolution?". Level 0
## objects (flat faces) as they are.
static func _meet_levels(coll: Node3D, gen: Dictionary) -> void:
	var tris := {}
	for mi in coll.find_children("*", "MeshInstance3D", true, false):
		var pk := str(mi.get_meta("asset_part", ""))
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if pk == "" or mesh == null:
			continue
		for s in mesh.get_surface_count():
			if not mesh is ArrayMesh or (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var ni := (mesh as ArrayMesh).surface_get_array_index_len(s)
			tris[pk] = int(tris.get(pk, 0)) + (ni if ni > 0 else (mesh as ArrayMesh).surface_get_array_len(s)) / 3
	var by := {}
	for o: Dictionary in ECM.objects(gen):
		var p := str(o.get("part", ""))
		var k := p if tris.has(p) else "ec:" + str(o.get("id", ""))
		if tris.has(k):
			(by.get_or_add(k, []) as Array).append(o)
	for k in by:
		var faces := 0
		for o: Dictionary in by[k]:
			faces += ECO.face_count(o)
		if faces == 0:
			continue
		var lv := clampi(roundi(log(float(tris[k]) / (2.0 * faces)) / log(4.0)), 1, 3)
		for o: Dictionary in by[k]:
			if int(o.get("level", 2)) > 0:
				o["level"] = lv


static func _code_model(coll: Node3D) -> Dictionary:
	if coll.has_meta(CODE_MODEL):
		return coll.get_meta(CODE_MODEL)
	var src: Dictionary = coll.get_meta(CODE_SRC, {})
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), str(src.get("id", "")))
	var out := {}
	if not a.is_empty() and a.get("build") is Callable:
		var ctx := {"seed": int(src.get("seed", 0)), "emp": str(src.get("emp", "")), "params": (src.get("params", {}) as Dictionary).duplicate(true)}
		var res: Variant = load("res://scripts/world/ecurve/ec_edited.gd").with_cages(func(): return (a["build"] as Callable).call(load(str(a["source"])), ctx))
		if res is Dictionary and (res as Dictionary).get("model") is Dictionary and str((res["model"] as Dictionary).get("format", "")) == "ecm":
			out = res["model"]
			out.erase("cage_made")
			stamp_gen(out, str(src.get("id", "")))
			ECM.group_by_kind(out, str(src.get("title", "")))
	coll.set_meta(CODE_MODEL, out)
	return out


## The collection plain part `mi` is in (its reference layer with CODE_SRC) - null: none.
static func code_coll(mi: Node) -> Node3D:
	var q := mi
	while q != null:
		if q.has_meta(CODE_SRC):
			return q
		q = q.get_parent()
	return null


## (Tab) Plain parts `refs` that the code has cages for made those ECurve objects in model root `root` - each part's
## every object, in its own layer (made from the model's), the part's plain pieces taken out. `refs` keeps the ones it
## couldn't (in place). `from`: the model with your recipe on it (readopt). The new nodes.
static func adopt_code(root: Node3D, refs: Array, from: Dictionary = {}, stash: Variant = null) -> Array:
	var parts := {}
	var coll: Node3D = null
	for mi in refs:
		if is_reference(mi) and mi.has_meta("asset_part") and str(mi.get_meta("asset_part")) not in ["", "?"] and code_coll(mi) != null:
			parts[str(mi.get_meta("asset_part"))] = true
			coll = code_coll(mi)
	if parts.is_empty() or coll == null:
		return []
	var gen := code_model(coll)
	if gen.is_empty():
		return []
	if not root.has_meta(GEN_META) or not root.has_meta(CODE_SRC):
		_tie(root, coll, gen)
	var src: Dictionary = from if not from.is_empty() else gen
	var at := {}   # part key -> its first plain piece's place
	for mi in coll.find_children("*", "MeshInstance3D", true, false):
		var pk := str(mi.get_meta("asset_part", ""))
		if is_reference(mi) and parts.has(pk) and (not at.has(pk) or float(mi.get_meta(CODE_ORDER, 0.0)) < float(at[pk]["order"])):
			at[pk] = _code_at(mi)
	var done: Dictionary = root.get_meta(CONVERTED, {}).duplicate()
	var made: Array = []
	var got := {}
	var groups := {}   # part key -> its objects made
	var ids := {}      # part key -> their generated ids
	for L: Dictionary in gen.get("layers", []):
		for o: Dictionary in L.get("objects", []):
			var p := str(o.get("part", ""))
			var oid := str(o.get("id", ""))
			var key := "ec:" + oid
			if not parts.has(key):
				key = "ecl:" + str(ECM.unit_of(gen, str(L.get("id", ""))))   # (a layer with booleans: shown as one part)
			if not (parts.has(p) or parts.has(key)) or done.has(oid):
				continue
			done[oid] = true
			got[p if parts.has(p) else key] = true
			var h := ECM.find(src, oid)
			if h.is_empty():
				continue   # (taken away by your recipe)
			var ln := _gen_layer(root, src, str(src["layers"][int(h["layer"])].get("id", "")))
			if ln == null:
				continue
			var nn := add_object(ln, ECO.copy(h["object"]), {}, true)   # (light - drawn as the game draws it; the one you edit made full: ct_pick)
			var pk2 := p if parts.has(p) else key
			if at.has(pk2):
				nn.set_meta(CODE_AT, {"order": float(at[pk2]["order"]), "name": str(at[pk2]["name"])})
			made.append(nn)
			groups.get_or_add(pk2, []).append(nn)
			(ids.get_or_add(pk2, []) as Array).append(oid)
	root.set_meta(CONVERTED, done)
	for pk in groups:   # (one object made by code, one ECurve object - the user, 2026-12-17: "One object that's procedural should always convert to 1 eCurve object")
		var one := _join_part(root, groups[pk], str(at[pk]["name"]) if at.has(pk) else "")
		for x in groups[pk]:
			if x != one:
				made.erase(x)
		groups[pk] = [one]
		if stash is Dictionary:
			var se: Dictionary = (stash as Dictionary).get_or_add(pk, {"objs": [], "plain": []})
			se["objs"] = [one]
			se["ids"] = ids[pk]
	if got.is_empty():
		return []
	for mi in coll.find_children("*", "MeshInstance3D", true, false):   # (the part's every plain piece out: never both drawn)
		if is_reference(mi) and got.has(str(mi.get_meta("asset_part", ""))):
			refs.erase(mi)
			_set_aside(mi, str(mi.get_meta("asset_part", "")), stash)
	return made


## A part's ECurve objects `objs` (made of its code's cages - one a material, a moving piece...) joined into the first
## (ops/join.gd - Join's own: cages brought into its place, materials matched), named `name` (the plain part's); the
## others taken out (their ids stay converted: the recipe gives the first the joined cage, the rest taken away). A part
## whose objects add or cut (a layer's booleans) stays as they are. The one object.
static func _join_part(root: Node3D, objs: Array, name: String) -> Node:
	var one: Node = objs[0]
	var o := eco(one).duplicate()
	if objs.size() > 1 and not objs.any(func(x): return int(eco(x).get("state", 0)) != 0):
		var inv := _to_root(one, root).affine_inverse()
		var J: GDScript = load("res://scripts/editor/ecurve/ops/join.gd")
		var r: Dictionary = J.run(eco(one), objs.slice(1).map(func(x): return [eco(x), inv * _to_root(x, root)]))
		if str(r.get("error", "")) == "":
			o = (r["o"] as Dictionary).duplicate()
			for x in objs.slice(1):
				x.get_parent().remove_child(x)
				x.queue_free()
	if name != "" and objs.size() > 1:
		o["name"] = name
		one.name = name.validate_node_name()
	if o != eco(one):
		set_eco(one, o)
	return one


## Node `n`'s transform in `root`'s space (in the tree or not).
static func _to_root(n: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var q := n
	while q != null and q != root:
		if q is Node3D:
			t = (q as Node3D).transform * t
		q = q.get_parent()
	return t


## (after a rebuild shown as its code makes it - collection `coll`) Recipe `rec` - your edits kept over a knob turned, or
## a recipe / variant loaded - put back in model root `root`: the parts its objects belong to made ECurve objects again
## (with your changes), your own layers and objects added; every other part stays plain.
static func readopt(root: Node3D, coll: Node3D, rec: Dictionary) -> void:
	var gen := code_model(coll)
	if gen.is_empty():
		return
	var applied: Dictionary = Recipes.apply_ecm(gen, rec)
	var ids := {}
	for k in ["overrides", "states", "levels", "mats"]:
		for id in rec.get(k, {}):
			ids[str(id)] = true
	var lids := {}
	for k in ["layers", "weights"]:   # (a layer's own edits - its eye, lock, order, weight: its objects made ECurves again, the layer with them)
		for lid in rec.get(k, {}):
			lids[str(lid)] = true
	for L: Dictionary in gen.get("layers", []):
		var under := false
		var q := str(L.get("id", ""))
		while q != "" and not under:
			under = lids.has(q)
			q = str(ECM.find_layer(gen, q).get("parent", ""))
		if under:
			for o: Dictionary in L.get("objects", []):
				ids[str(o.get("id", ""))] = true
	for l in rec.get("added", []):   # (generated objects moved into another layer: their parts too)
		for o in (l.get("objects", []) if l is Dictionary else []):
			if o is Dictionary and not ECM.find(gen, str(o.get("id", ""))).is_empty():
				ids[str(o.get("id", ""))] = true
	var shown := {}
	for mi in coll.find_children("*", "MeshInstance3D", true, false):
		if is_reference(mi) and mi.has_meta("asset_part"):
			shown[str(mi.get_meta("asset_part"))] = mi
	var refs: Array = []
	for L: Dictionary in gen.get("layers", []):
		for o: Dictionary in L.get("objects", []):
			var oid := str(o.get("id", ""))
			if not ids.has(oid):
				continue
			for k in ["ec:" + oid, str(o.get("part", "")), "ecl:" + str(ECM.unit_of(gen, str(L.get("id", ""))))]:
				if shown.has(k) and not shown[k] in refs:
					refs.append(shown[k])
					break
	if not root.has_meta(GEN_META):
		_tie(root, coll, gen)
	adopt_code(root, refs, applied)
	for L: Dictionary in applied.get("layers", []):   # (your own layers and objects)
		var lid := str(L.get("id", ""))
		var mine: Array = (L.get("objects", []) as Array).filter(func(o): return ECM.find(gen, str(o.get("id", ""))).is_empty())
		if mine.is_empty():
			continue
		var ln := _gen_layer(root, applied, lid)
		for o: Dictionary in mine:
			if ln != null:
				add_object(ln, ECO.copy(o), {}, true)


## Model root `root` made the code's asset's (`gen` its generated model): the empty layer a new root starts with
## (ensure_root's "body" - the code's own layers come in by id) taken out.
static func _tie(root: Node3D, coll: Node3D, gen: Dictionary) -> void:
	root.set_meta(GEN_META, gen)
	root.set_meta(ASSET_META, str((coll.get_meta(CODE_SRC) as Dictionary).get("id", "")))
	root.set_meta(CODE_SRC, coll.get_meta(CODE_SRC))
	for c in root.get_children():
		if is_layer(c) and objects(c).is_empty() and sublayers(c).is_empty():
			root.remove_child(c)
			c.queue_free()


## The generated layer `lid` in the scene (made from `gen`'s record, its parents first, when missing).
static func _gen_layer(root: Node3D, gen: Dictionary, lid: String) -> Node3D:
	for c in tree_layers(root):
		if str(info(c).get("id", "")) == lid:
			return c
	var gl := ECM.find_layer(gen, lid)
	if gl.is_empty():
		return null
	if str(gl.get("parent", "")) != "" and _gen_layer(root, gen, str(gl["parent"])) == null:
		return null
	var l: Dictionary = gl.duplicate()
	l["objects"] = []
	var ln := add_layer(root, l)
	var order: Array = (gen.get("layers", []) as Array).map(func(x): return str(x.get("id", "")))
	var me := order.find(lid)
	for c in ln.get_parent().get_children():   # (in the code's order among the ones made so far: no order change in the recipe)
		if c != ln and is_layer(c) and not is_ref_layer(c) and order.find(str(info(c).get("id", ""))) > me:
			ln.get_parent().move_child(ln, c.get_index())
			break
	return ln


## (Morpheas's build worker) A look that gives an ECurve model, shown as its code makes it: every object (a layer with
## booleans: the layer, worked out as the game does) meshed into a plain part "ec:<object id>" / "ecl:<layer id>" - no
## ECurve object in the scene until one is edited. `res` changed in place: "surfaces" in, "model" out (kept as
## "code_model" - the cages Tab takes the part's from).
static func plain_of_model(res: Dictionary, palette: String, asset: String, title: String) -> void:
	var model: Dictionary = res["model"]
	res.erase("model")
	model.erase("cage_made")
	stamp_gen(model, asset)
	ECM.group_by_kind(model, title)
	res["code_model"] = model
	var MS: Script = load(MATS)
	var MX: GDScript = load("res://scripts/editor/morpheas/morpheas_exact.gd")
	var pal := palette if palette != "" else "minoa"
	var sf: Array = []
	for L: Dictionary in ECM.flatten(model):
		var objs: Array = L["objects"]
		var bools := objs.any(func(o): return int(o.get("state", 0)) != 0)
		var units: Array = [[L, "ecl:" + str(L["id"]), str(L.get("name", L["id"]))]] if bools else objs.map(func(o): return [o, "ec:" + str(o.get("id", "")), str(o.get("name", o.get("id", "")))])
		for u: Array in units:
			var m: ArrayMesh = Mesher.to_mesh(Mesher.mesh_layer(u[0])["surfaces"] if bools else Mesher.mesh_object(ECO.copy(u[0]), _opts(u[0], true)).get("surfaces", []))
			if m == null:
				continue
			var xf: Transform3D = L["xf"] if bools else (L["xf"] as Transform3D) * (u[0].get("xf", Transform3D.IDENTITY) as Transform3D)
			for s in m.get_surface_count():
				var one := ArrayMesh.new()
				one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s), [], {}, MX.keep_format(m, s))
				var fam := m.surface_get_name(s)
				var mat: Material = MS.palette_mat(pal, "glass" if fam == Mesher.GLASS else "hull") if MS != null and MS.can_instantiate() else null
				sf.append({"mesh": one, "material": mat, "name": str(u[2]) + ("" if m.get_surface_count() == 1 else " " + fam), "part": u[1], "xform": xf})
	res["surfaces"] = sf


## (Tab on a look's reference meshes the code has no cage for) Each mesh converted exactly.
static func _adopt_exact(ed: Node, r: Node3D, refs: Array, stash: Variant = null) -> Array:
	var ln: Node3D = null
	for c in tree_layers(r):
		if str(info(c).get("id", "")) == "converted":
			ln = c
	if ln == null:
		ln = add_layer(r, ECM.layer("converted", "Converted"))
	var MX: GDScript = load("res://scripts/editor/morpheas/morpheas_exact.gd")
	var made: Array = []
	for mi in refs:
		if not mi is MeshInstance3D or (mi as MeshInstance3D).mesh == null or not is_reference(mi):
			continue
		var xf: Transform3D = r.global_transform.affine_inverse() * (mi as Node3D).global_transform if (mi as Node3D).is_inside_tree() and r.is_inside_tree() else (mi as Node3D).transform
		var sm: Mesh = (mi as MeshInstance3D).mesh
		var n0 := made.size()
		for si in sm.get_surface_count():   # (an object a surface: its material, its channels kept - _as_source)
			if sm is ArrayMesh and (sm as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr: Array = sm.surface_get_arrays(si)
			var nm := str(mi.name) + ("" if sm.get_surface_count() == 1 else " %d" % (si + 1))
			var em: Dictionary = MX.model_of({"surfaces": [{"arrays": arr, "xform": xf, "name": nm, "part": ""}]}, nm)
			var mat: Material = (mi as MeshInstance3D).material_override
			if mat == null:
				mat = (mi as MeshInstance3D).get_surface_override_material(si)
			if mat == null:
				mat = sm.surface_get_material(si)
			var placed := ArrayMesh.new()   # (the source surface where the object stands: its points and normals placed)
			placed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, MX.placed_full(arr, xf), [], {}, MX.keep_format(sm, si))
			for o: Dictionary in ECM.objects(em):
				MX.economise(o)   # (a spline cage: the fewest points that keep the shape - smooth runs, real corners kept)
				_adopt_one(r, ln, o, made, {"mesh": placed, "material": mat, "overlay": mi.get_meta("outline_was") if mi.has_meta("outline_was") else (mi as MeshInstance3D).material_overlay,
					"shadow": (mi as MeshInstance3D).cast_shadow})
		var xk := "x:%d" % mi.get_instance_id()
		if made.size() - n0 > 1:   # (a surface an object, a piece of one: joined - one object made by code, one ECurve object)
			var mine := made.slice(n0)
			var one := _join_part(r, mine, str(mi.name))
			made = made.slice(0, n0) + [one]
		if mi.has_meta(CODE_ORDER) and made.size() > n0:
			(made[n0] as Node).set_meta(CODE_AT, {"order": float(mi.get_meta(CODE_ORDER)), "name": str(mi.name)})
		if stash is Dictionary:
			(stash as Dictionary).get_or_add(xk, {"objs": [], "plain": []})["objs"] = made.slice(n0)
		_set_aside(mi, xk, stash)   # (the user: "remove the old version ... so we dont have such conflict" - the converted object has its own copy)
	return made


## A reference mesh that has a converted twin taken out of the scene (never hidden: a rebuild or a visibility sync
## showed hidden ones again, two surfaces fighting in one place).
static func _drop_ref(mi: Node) -> void:
	if mi == null or not is_instance_valid(mi) or mi.is_queued_for_deletion():
		return
	if mi.get_parent():
		mi.get_parent().remove_child(mi)
	mi.queue_free()


static func _adopt_one(r: Node3D, ln: Node3D, o: Dictionary, made: Array, src: Dictionary) -> void:
	var taken := {}
	for q in tree_layers(r):
		for x in objects(q):
			taken[str(eco(x).get("id", ""))] = true
	var oid := "converted/" + str(o["id"]).get_file()
	var k := 2
	while taken.has(oid):
		oid = "converted/%s.%d" % [str(o["id"]).get_file(), k]
		k += 1
	o["id"] = oid
	o["gen"] = ""
	var nmi := MeshInstance3D.new()   # (made here so the source is known before its first mesh)
	src["cage"] = ECO.key(o)
	nmi.set_meta("ec_source", src)
	made.append(_add_object_as(ln, o, nmi))


# --- A build's model meshed on its worker ------------------------------------------------------------

## (Worker) Every object of `ecm` meshed (or found in the cache) by its key, in parallel: {key: Mesh} - what build() puts
## on the nodes at once.
static func premesh(ecm: Dictionary, on_step := Callable(), light := false) -> Dictionary:
	var todo := {}
	for o: Dictionary in ECM.objects(ecm):
		var k := key_of(o, light)
		if k != "" and not todo.has(k):
			todo[k] = o
	var ks: Array = todo.keys()
	var got: Array = []
	got.resize(ks.size())
	var one := func(i: int) -> void:
		var o: Dictionary = todo[ks[i]]
		got[i] = Cache.get_or_build(ks[i], func() -> Resource: return _mesh_of(o, light))
	# (one by one, on the build's own thread: the mesher's LODs wait on tasks of their own - a group of meshings each
	# waiting on more tasks, inside a build task, could fill the pool and hang)
	for i in ks.size():
		if on_step.is_valid():
			on_step.call(i, ks.size())   # (the loading bar: which object of how many - Morpheas's build)
		one.call(i)
	var out := {}
	for i in ks.size():
		if got[i] is Mesh:
			out[ks[i]] = got[i]
	return out
