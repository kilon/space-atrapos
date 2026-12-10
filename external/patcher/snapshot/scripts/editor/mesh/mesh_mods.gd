class_name MeshMods
extends Node
## The solids' modifier stacks (no UI since 2026-12-10 - a saved stack still worked out and shown). Any solid - an ECurve object,
## a mesh object, a generator's part - carries a list of modifiers worked out in order on top of its own mesh, which
## stays as it is and is edited as ever:
##   Boolean - Intersect, Union or Difference with another solid (its operand: hidden when picked, its eye in the card);
##   Mirror  - across the solid's own X / Y / Z (clipping at the seam, merging the points on it).
## The stack is the part's meta "modifiers": [{type, name, on, open, ...its fields}]. The result is worked out on a
## worker (MeshBool - the engine's CSG - for booleans) whenever the solid, an operand or the stack changes, and drawn
## in the solid's place (a stand-in in the view; the solid itself drawn only while it's edited). A stack of mirrors
## only is drawn as the mirrored copies it always was (live, no worker). Saving writes the result as the model's mesh
## (what the game draws); the stack goes in the part's extras, its own mesh and hidden operands beside the model
## (<file>.mods.scn) - opened again, it's all as it was.

const MeshBool := preload("res://scripts/editor/mesh/mesh_bool.gd")
const EditMesh := preload("res://scripts/editor/mesh/edit_mesh.gd")
const META := "modifiers"
const SIDE := ".mods.scn"
const OPS := ["intersection", "union", "difference"]
const OP_LABEL := {"intersection": "Intersect", "union": "Union", "difference": "Difference"}
## The kinds there are: [type, its name, icon, what it does].
const TYPES := [
	["boolean", "Boolean", "m_difference", "Another ECurve object (the operand) taken away from this one, joined to it, or only what both share -\nlive: move or reshape either and the result follows."],
	["mirror", "Mirror", "m_mirror_x", "The ECurve object mirrored across its own X / Y / Z: you shape one side, the other follows."],
]
const CHECK_S := 0.03            # how often the stacks are looked over for changes (a cutter dragged: the next cut starts soon)
const SETTLE_S := 0.25           # a stack unchanged this long after a quick (preview) result: worked out in full

var ed: Node                     # MeshEditor
var picking := {}                # the eyedropper: {part, index} - the next solid clicked is the operand
var _results := {}               # part -> {mesh, sig, errors: {index: text}, quick: a preview, at: when it was done}
var _shown := {}                 # part -> its stand-in MeshInstance3D (in the view)
var _job := {}                   # the stack being worked out: {part, sig, inputs, prep, frame}
var _task := -1
var _out := []
var _check_at := 0.0

signal changed(part: MeshInstance3D)   # a stack or its result changed (the panel draws it again)


## (LiveLink) Whether a stack is being worked out on a worker now: a script reload waits till it's done.
func live_busy() -> bool:
	return _task >= 0


func setup(editor: Node) -> void:
	add_to_group("live_settle")   # (LiveLink asks live_busy before it hot reloads scripts)
	ed = editor


func _exit_tree() -> void:
	if _task >= 0:   # (waited for once it's done, not now: the solver on the worker syncs with this thread - blocking here hangs)
		MorpheasBuild.wait_later(_task)
		_task = -1
	if _job.has("prep"):
		for r in MeshBool.take(_job["prep"]):
			r.free()
	_job = {}


# --- the stack ------------------------------------------------------------------------------

## The modifiers of `p` (its meta; [] - none). Don't change it in place: set_stack().
static func stack_of(p: Node) -> Array:
	return p.get_meta(META, []) if p != null and is_instance_valid(p) else []


## A new modifier of `type` with its fields' defaults.
static func fresh(type: String) -> Dictionary:
	var m := {"type": type, "name": type_name(type), "on": true, "open": true}
	match type:
		"boolean":
			m.merge({"op": "difference", "object": ""})
		"mirror":
			m.merge({"axes": [true, false, false], "clip": true, "merge": 0.001})
	return m


static func type_name(type: String) -> String:
	for t in TYPES:
		if t[0] == type:
			return t[1]
	return type.capitalize()


static func type_icon(m: Dictionary) -> String:
	if str(m.get("type", "")) == "boolean":
		return {"intersection": "m_intersect", "union": "m_union"}.get(str(m.get("op", "")), "m_difference")
	return "m_mirror_x"


## Has `p` an enabled boolean (its result drawn by a stand-in - a mirror alone is drawn by its copies)?
static func has_boolean(p: Node) -> bool:
	for m: Dictionary in stack_of(p):
		if m.get("on", true) and str(m.get("type", "")) == "boolean":
			return true
	return false


## The stack of `p` made `st` - one undo step named `label` (`also` / `also_undo`: more done with it, e.g. an
## operand hidden).
func set_stack(p: MeshInstance3D, st: Array, label: String, also := Callable(), also_undo := Callable()) -> void:
	var old: Array = stack_of(p).duplicate(true)
	var new := st.duplicate(true)
	var part := _finder(p)   # (a generator's part: found again after a build replaced it)
	ed._do(label, func():
		_put(part.call(), new)
		if also.is_valid():
			also.call(),
		func():
		_put(part.call(), old)
		if also_undo.is_valid():
			also_undo.call())


## `p` as an undo step finds it later: itself, or - a generator's part, its node replaced by every build - the part at
## its place in the build now (null: none).
func _finder(p: MeshInstance3D) -> Callable:
	var box := [p]   # (in an array: a freed node in a lambda's captures is an error when it's called)
	var path := ""
	if MorpheasModel.is_base(p) and ed.host and "view" in ed.host and ed.host.view.placed():
		path = str(ed.host.view.root.get_path_to(p))
	return func() -> MeshInstance3D:
		if is_instance_valid(box[0]):
			return box[0]
		var h = ed.host
		if path == "" or not is_instance_valid(h) or not h.view.placed():
			return null
		return h.view.root.get_node_or_null(NodePath(path)) as MeshInstance3D


func _put(p: MeshInstance3D, st: Array) -> void:
	if not is_instance_valid(p):
		return
	if st.is_empty():
		p.remove_meta(META)
	else:
		p.set_meta(META, st.duplicate(true))
	sync_mirror(p)
	ed._make_ghosts(p)
	_check_at = 0.0   # (looked at now)
	_show(p)
	changed.emit(p)
	ed.view.request()


## The part's "mesh_mirror" (what edit mode's clipping and the mirrored copies read): its first enabled mirror.
static func sync_mirror(p: Node) -> void:
	for m: Dictionary in stack_of(p):
		if m.get("on", true) and str(m.get("type", "")) == "mirror" and (m.get("axes", []) as Array).has(true):
			p.set_meta("mesh_mirror", {"axes": (m["axes"] as Array).duplicate(), "clip": bool(m.get("clip", true)), "merge": float(m.get("merge", 0.001))})
			return
	p.remove_meta("mesh_mirror")


## A modifier of `type` added at the end of the stack of `p` (a generator's part keeps it live: your layer records it,
## and every build - a reroll, new knobs, its code changed - gets it again, worked out on the new part). Its index
## (-1: none).
func add(p: MeshInstance3D, type: String, fields := {}) -> int:
	if p == null:
		return -1
	var m := fresh(type)
	m.merge(fields, true)
	var names := stack_of(p).map(func(x): return str(x.get("name", "")))
	var nm := str(m["name"])
	var k := 2
	while nm in names:
		nm = "%s.%03d" % [m["name"], k - 1]
		k += 1
	m["name"] = nm
	var st := stack_of(p).duplicate(true)
	st.append(m)
	var q := operand_named(p, str(m.get("object", "")))
	if q and q.visible:
		set_stack(p, st, "Add %s" % type_name(type), func(): q.visible = false; ed._fill_parts(), func(): q.visible = true; ed._fill_parts())
	else:
		set_stack(p, st, "Add %s" % type_name(type))
	return st.size() - 1


## A boolean modifier on `a` with `b` its operand (hidden) - `op` intersection, union or difference. `now`: its
## result worked out here and now (else on a worker). False: it can't (and why is said).
func boolean(a: MeshInstance3D, b: MeshInstance3D, op: String, now := false) -> bool:
	if a == null or b == null or a == b:
		ed._say("A boolean needs two ECurve objects: select the operand, then Ctrl+click the ECurve object it works on (that one last).")
		return false
	if not op in OPS:
		return false
	for q in [a, b]:
		if _skinned(q):
			ed._say("%s is skinned to a skeleton: a boolean would lose its weights - unbind it first (Unbind, in the right-click menu)." % q.name)
			return false
	if ed.mode == "edit":
		ed._leave_edit(true)
	b = _own(b)   # (a generator's part as the operand: a copy of it, yours - the stack names it, and the build renames its own)
	if add(a, "boolean", {"op": op, "object": str(b.name)}) < 0:
		return false
	ed.select_part(a)
	if now:
		refresh_now(a)
	var r: Dictionary = _results.get(a, {})
	ed._say("%s: a Boolean modifier (%s with %s)%s - in the Modifiers tab." % [a.name, OP_LABEL[op], b.name,
		(": can't - " + str((r.get("errors", {}) as Dictionary).values()[0])) if now and not (r.get("errors", {}) as Dictionary).is_empty() else ""])
	return true


## Modifier `i` of `p`: its field `key` set to `v` (one undo step).
func set_field(p: MeshInstance3D, i: int, key: String, v) -> void:
	var st := stack_of(p).duplicate(true)
	if i < 0 or i >= st.size() or st[i].get(key) == v:
		return
	st[i][key] = v
	if key == "object":
		var q := operand_named(p, str(v))
		if q and q.visible:   # (a new operand: hidden, as it's now part of this solid)
			set_stack(p, st, "Boolean operand", func(): q.visible = false; ed._fill_parts(), func(): q.visible = true; ed._fill_parts())
			return
	set_stack(p, st, {"on": "Show modifier", "op": "Boolean operation", "object": "Boolean operand", "axes": "Mirror axes",
		"clip": "Mirror clipping", "merge": "Mirror merge", "name": "Rename modifier"}.get(key, "Modifier"))


## The card's fold (not an undo step: only how it's shown).
func set_open(p: MeshInstance3D, i: int, open: bool) -> void:
	var st: Array = stack_of(p)
	if i >= 0 and i < st.size():
		st[i]["open"] = open
		changed.emit(p)


## Modifier `i` moved up (-1) or down (+1).
func move(p: MeshInstance3D, i: int, d: int) -> void:
	var st := stack_of(p).duplicate(true)
	var j := i + d
	if i < 0 or i >= st.size() or j < 0 or j >= st.size():
		return
	var m = st[i]
	st.remove_at(i)
	st.insert(j, m)
	set_stack(p, st, "Move modifier")


func remove(p: MeshInstance3D, i: int) -> void:
	var st := stack_of(p).duplicate(true)
	if i < 0 or i >= st.size():
		return
	var q := operand_named(p, str(st[i].get("object", ""))) if str(st[i].get("type", "")) == "boolean" else null
	st.remove_at(i)
	if q and not q.visible and not _used_elsewhere(q, p, st):   # (its operand shown again: it's a solid of its own once more)
		set_stack(p, st, "Delete modifier", func(): q.visible = true; ed._fill_parts(), func(): q.visible = false; ed._fill_parts())
	else:
		set_stack(p, st, "Delete modifier")


func duplicate_mod(p: MeshInstance3D, i: int) -> void:
	var st := stack_of(p).duplicate(true)
	if i < 0 or i >= st.size():
		return
	var m: Dictionary = st[i].duplicate(true)
	var names := st.map(func(x): return str(x.get("name", "")))
	var base := str(m["name"])
	var k := 1
	while names.has("%s.%03d" % [base, k]):
		k += 1
	m["name"] = "%s.%03d" % [base, k]
	st.insert(i + 1, m)
	set_stack(p, st, "Duplicate modifier")


## Modifier `i` made part of the solid's own mesh (worked out on it alone, as if first - as a modeller does) and
## taken off the stack. An ECurve object becomes a mesh object (its mesh no longer what its edges make). One undo step.
func apply(p: MeshInstance3D, i: int) -> void:
	var st := stack_of(p).duplicate(true)
	if i < 0 or i >= st.size():
		return
	if ed.mode == "edit":
		ed._leave_edit(true)
	var m: Dictionary = st[i].duplicate(true)
	if not m.get("on", true):
		ed._say("Apply %s: it's switched off - switch it on first." % m["name"])
		return
	var r := run(_inputs(p, [m]), [])
	var errs: Dictionary = r["errors"]
	if not errs.is_empty():
		ed._say("Apply %s: can't - %s." % [m["name"], errs.values()[0]])
		return
	var after: Mesh = r["mesh"]
	st.remove_at(i)
	# a generator's part: copied into your layer first (as any edit of its geometry) and the result put on the copy -
	# applied to the part itself, the cut would be gone with the next build (the layer records a live stack, not a
	# generated part's mesh); the part, hidden now, gives its stack up to the copy. One undo step for both, that holds
	# through a rebuild: the generator's part found again by its path (a build replaces it - its old node freed)
	var src_st: Array = stack_of(p).duplicate(true)
	var gen_now := Callable()   # (the generator's part, found again after a build)
	var take := {}     # (the copy's own undo step, folded into this one)
	if MorpheasModel.is_base(p):
		gen_now = _finder(p)
		var n: int = ed._undo.size()
		p = _own(p)
		if ed._undo.size() == n + 1:
			take = ed._undo.pop_back()
	var before: Mesh = p.mesh
	var old_st: Array = stack_of(p).duplicate(true)
	var curves: Dictionary = p.get_meta("curve_solid", {})
	var key = p.get_meta("curve_solid_key", "")
	var was_obj := p.has_meta("mesh_object")
	var shape: Dictionary = p.get_meta("mesh_shape", {})
	var first := [true]
	var do_it := func():
		if not take.is_empty() and not first[0]:
			(take["redo"] as Callable).call()
		first[0] = false
		p.mesh = after
		p.remove_meta("curve_solid")
		p.remove_meta("curve_solid_key")
		p.remove_meta("mesh_shape")
		p.set_meta("mesh_object", true)   # (its mesh its own from now on: edited as a mesh)
		var g: MeshInstance3D = gen_now.call() if gen_now.is_valid() else null
		if g:
			g.visible = false
			g.set_meta("morpheas_taken", true)
			_put(g, [])
		_put(p, st)
		ed._fill_parts()
		ed.select_part(p)
	var undo_it := func():
		p.mesh = before
		if not curves.is_empty():
			p.set_meta("curve_solid", curves)
			p.set_meta("curve_solid_key", key)
		if not shape.is_empty():
			p.set_meta("mesh_shape", shape)
		if not was_obj:
			p.remove_meta("mesh_object")
		_put(p, old_st)
		var g: MeshInstance3D = gen_now.call() if gen_now.is_valid() else null
		if not take.is_empty():
			(take["undo"] as Callable).call()   # (the copy out, the part no longer "taken")
		if g:
			g.visible = true
			g.remove_meta("morpheas_taken")
			_put(g, src_st)
		ed._fill_parts()
		ed.select_part(g if g else p)
	ed._do("Apply " + str(m["name"]), do_it, undo_it, take.get("nodes", []))
	ed._say("%s applied to %s%s." % [m["name"], p.name, "" if i == 0 else " (worked out on its own mesh, as if it were first)"])


## A generator's part (Morpheas) copied into your layer first - a modifier on it stays through a rebuild.
func _own(p: MeshInstance3D) -> MeshInstance3D:
	if p and p.has_meta("morpheas_part") and ed.host and ed.host.has_method("base_to_layer"):
		return ed.host.base_to_layer(p)
	return p


static func _skinned(q: MeshInstance3D) -> bool:
	return q.skin != null or (q.mesh != null and q.mesh.get_surface_count() > 0 and LodKit.fmt(q.mesh, 0) & Mesh.ARRAY_FORMAT_BONES)


## Is `q` an operand of an enabled boolean of a solid other than `p` (or of `p`'s stack `st`)?
func _used_elsewhere(q: MeshInstance3D, p: MeshInstance3D, st: Array) -> bool:
	for o: MeshInstance3D in ed.parts():
		for m: Dictionary in (st if o == p else stack_of(o)):
			if str(m.get("type", "")) == "boolean" and m.get("on", true) and str(m.get("object", "")) == str(q.name):
				return true
	return false


## The solid named `nm` in the model (not `p` itself; null: none).
func operand_named(p: Node, nm: String) -> MeshInstance3D:
	if nm == "" or ed.model == null:
		return null
	for q: MeshInstance3D in ed.parts():
		if q != p and str(q.name) == nm:
			return q
	return null


## Every solid used as an operand by some stack.
func operands() -> Array:
	var out := []
	for p: MeshInstance3D in ed.parts():
		for m: Dictionary in stack_of(p):
			var q := operand_named(p, str(m.get("object", ""))) if str(m.get("type", "")) == "boolean" else null
			if q and not q in out:
				out.append(q)
	return out


## A solid renamed `old` -> `new`: the stacks that named it as an operand follow.
func renamed(old: String, new: String) -> void:
	for p: MeshInstance3D in ed.parts():
		var st: Array = stack_of(p)
		for m: Dictionary in st:
			if str(m.get("type", "")) == "boolean" and str(m.get("object", "")) == old:
				m["object"] = new
				changed.emit(p)


# --- working it out -------------------------------------------------------------------------

## What working out the stack of `p` takes (on this thread): its mesh, and each modifier's fields - an operand's
## mesh (what it draws: its own stack's result) and where it is in `p`'s space. `st`: these modifiers (else its own).
func _inputs(p: MeshInstance3D, st := []) -> Dictionary:
	if st.is_empty():
		st = stack_of(p)
	var steps := []
	for m: Dictionary in st:
		var s := m.duplicate(true)
		if str(m.get("type", "")) == "boolean" and m.get("on", true):
			var q := operand_named(p, str(m.get("object", "")))
			s["mesh"] = drawn_mesh(q) if q else null
			s["xf"] = p.global_transform.affine_inverse() * q.global_transform if q and q.is_inside_tree() and p.is_inside_tree() else Transform3D()
		steps.append(s)
	return {"base": p.mesh, "steps": steps, "name": str(p.name)}


## The mesh `q` draws (its stack's result when it has one, else its mesh mirrored as its mirror says).
func drawn_mesh(q: MeshInstance3D) -> Mesh:
	var r: Dictionary = _results.get(q, {})
	if not stack_of(q).is_empty() and r.get("mesh") != null:
		return r["mesh"]
	return ed.mirrored_mesh(q) if q.has_meta("mesh_mirror") else q.mesh


## A stack worked out (`inputs` from _inputs; `roots`: MeshBool's, one for each boolean - on a worker): {mesh, errors:
## {modifier's index: why it was skipped}}. A modifier that can't be worked out is skipped (said in its card). `quick`: a
## preview while something is being dragged - booleans painted roughly (MeshBool.run's quick), not remembered.
static func run(inputs: Dictionary, roots: Array, quick := false) -> Dictionary:
	var m: Mesh = inputs["base"]
	var errors := {}
	var k := 0
	var steps: Array = inputs["steps"]
	for i in steps.size():
		var s: Dictionary = steps[i]
		if not s.get("on", true) or m == null:
			continue
		var memo := _memo_key(m, s)
		_memo_lock.lock()
		var was: Variant = _memo.get(memo)
		_memo_lock.unlock()
		if was != null:   # (this step, on this very mesh, as it was last time: its result again - a later cutter dragged)
			if str(s.get("type", "")) == "boolean":
				var root: Node = roots[k] if k < roots.size() else null
				k += 1
				if root:
					root.free()
			if str(was[2]) != "":
				errors[i] = str(was[2])
			else:
				m = was[1]
			continue
		var m_in := m
		var why := ""
		match str(s.get("type", "")):
			"mirror":
				var axes: Array = s.get("axes", [false, false, false])
				if not axes.has(true):
					continue
				var e = EditMesh.from_mesh(m)
				e.apply_mirror(axes, float(s.get("merge", 0.001)), bool(s.get("clip", true)))
				m = e.to_mesh()
			"boolean":
				var root: Node = roots[k] if k < roots.size() else null
				k += 1
				if s.get("mesh") == null:
					errors[i] = "no operand picked" if str(s.get("object", "")) == "" else "%s isn't in the model" % s.get("object", "")
					if root:
						root.free()
					continue
				var r := MeshBool.run(m, s["mesh"], s.get("xf", Transform3D()), str(s.get("op", "difference")), [root] if root else [],
					[str(inputs.get("name", "the ECurve object")), str(s.get("object", "the operand"))], quick)
				if str(r.get("error", "")) != "":
					why = str(r["error"])
					errors[i] = why
				else:
					var ms: Array = r["meshes"]
					m = ms[ms.size() - 1]
		if quick:
			continue
		_memo_lock.lock()
		_memo[memo] = [m_in, m, why, s.get("mesh")]   # (the meshes held: their ids aren't reused while they're in a key)
		while _memo.size() > MEMO_N:
			_memo.erase(_memo.keys()[0])
		_memo_lock.unlock()
	for j in range(k, roots.size()):
		(roots[j] as Node).free()
	return {"mesh": m, "errors": errors}


## Each step's result lately, by what it was worked out from (_memo_key) -> [its mesh in, its result, its error, its
## operand's mesh]: a stack run again with only a later step changed (its cutter dragged) takes the earlier steps' results
## as they were - and the mesh the changed step gets is the same, its pieces known (MeshBool's cache).
static var _memo := {}
static var _memo_lock := Mutex.new()
const MEMO_N := 16


## What step `s`'s result on mesh `m` depends on: the mesh and its contents, the step's settings (not its fold or name),
## its operand's mesh and contents, and place - and the code that works it out.
static func _memo_key(m: Mesh, s: Dictionary) -> String:
	var c := s.duplicate()
	c.erase("open")
	c.erase("name")
	var op: Variant = c.get("mesh")
	c.erase("mesh")
	return "%d %d %d %d %s %d" % [m.get_instance_id(), _content(m), op.get_instance_id() if op is Object else 0,
		_content(op) if op is Mesh else 0, var_to_str(c), _code()]   # (contents hashed: a mesh changed in place is another key)


## The code that works the steps out, as a number: changed and reloaded (live coding), nothing remembered from before counts.
static func _code() -> int:
	return hash([(MeshBool as GDScript).source_code, (EditMesh as GDScript).source_code])


## A hash of everything in `m`: every surface's arrays (corners, colours, normals, UVs...) and material.
static func _content(m: Mesh) -> int:
	var h := []
	for sf in m.get_surface_count():
		var mat := m.surface_get_material(sf)
		h.append([hash(m.surface_get_arrays(sf)), mat.get_instance_id() if mat else 0])
	return hash(h)


## A stack recorded in a recipe (its booleans' operands placed by their "xf" - [12 numbers] or a Transform3D) worked out
## on `base` - the game's recipes, on any thread: `operands` the operands' meshes by name. {mesh, errors}.
static func run_recorded(base: Mesh, st: Array, operands: Dictionary, name: String) -> Dictionary:
	var steps := []
	for m: Dictionary in st:
		var s := m.duplicate(true)
		if str(m.get("type", "")) == "boolean" and m.get("on", true):
			s["mesh"] = operands.get(str(m.get("object", "")))
			var t: Variant = m.get("xf", Transform3D())
			s["xf"] = t if t is Transform3D else Recipes.xf_of(t)
		steps.append(s)
	var inputs := {"base": base, "steps": steps, "name": name}
	var roots: Variant = MeshBool.roots_here(_bools(inputs))
	if roots == null:
		return {"mesh": base, "errors": {0: "the solver couldn't start (the main thread was busy)"}}
	return run(inputs, roots)


## How many booleans a stack's inputs run (the CSG roots it needs).
static func _bools(inputs: Dictionary) -> int:
	var n := 0
	for s: Dictionary in inputs["steps"]:
		if s.get("on", true) and str(s.get("type", "")) == "boolean":
			n += 1
	return n


## What the result of `p` depends on, as text: the stack, its mesh, each operand's mesh and place.
func _sig(p: MeshInstance3D) -> String:
	var parts := [_stack_sig(stack_of(p)), _mesh_sig(p.mesh)]
	for m: Dictionary in stack_of(p):
		if str(m.get("type", "")) == "boolean" and m.get("on", true):
			var q := operand_named(p, str(m.get("object", "")))
			if q:   # (its own mesh and stack, and its result's - not a mirrored copy made just to look)
				parts.append(_mesh_sig(q.mesh) + _stack_sig(stack_of(q)) + str(_results.get(q, {}).get("sig", "")).md5_text() + str(p.global_transform.affine_inverse() * q.global_transform if q.is_inside_tree() and p.is_inside_tree() else Transform3D()))
			else:
				parts.append("-")
	return "|".join(parts)


## A stack as what its result depends on: its folds and names left out (folding or renaming a card works nothing out again).
static func _stack_sig(st: Array) -> String:
	var k := []
	for m: Dictionary in st:
		var c := m.duplicate()
		c.erase("open")
		c.erase("name")
		k.append(c)
	return JSON.stringify(k)


static func _mesh_sig(m: Mesh) -> String:
	if m == null:
		return "null"
	var n := 0
	if m is ArrayMesh:
		for s in m.get_surface_count():
			n += (m as ArrayMesh).surface_get_array_len(s)
	return "%d %d %d %s" % [m.get_instance_id(), m.get_surface_count(), n, m.get_aabb()]


## The stack of `p` worked out here and now (its result shown).
func refresh_now(p: MeshInstance3D) -> void:
	_finish(p, _sig(p), run(_inputs(p), []))


## The result of `p`'s stack as it is now (worked out here if the last one is out of date) - what's saved.
func result_of(p: MeshInstance3D) -> Mesh:
	if stack_of(p).is_empty():
		return p.mesh
	var r: Dictionary = _results.get(p, {})
	if r.is_empty() or r.get("quick", false) or str(r.get("sig", "")) != _sig(p):
		refresh_now(p)
		r = _results.get(p, {})
	return r.get("mesh", p.mesh)


## Why modifier `i` of `p` was skipped the last time it was worked out ("" - it wasn't).
func error_of(p: MeshInstance3D, i: int) -> String:
	return str((_results.get(p, {}).get("errors", {}) as Dictionary).get(i, ""))


func _process(_dt: float) -> void:
	if ed == null or ed.model == null:
		return
	_pick_operand()
	if _job.has("prep") and Engine.get_process_frames() > int(_job["frame"]):
		var roots := MeshBool.take(_job["prep"])
		_job.erase("prep")
		var inputs: Dictionary = _job["inputs"]
		var quick := bool(_job["quick"])
		var box := []   # (the task fills its own array, not this node: it may finish after the node is gone)
		_out = box
		_task = WorkerThreadPool.add_task(func(): box.append(run(inputs, roots, quick)), false, "Morpheas: modifiers")
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var jp: Variant = _job.get("part")   # (untyped: the part may be gone - another asset opened meanwhile)
		if is_instance_valid(jp) and not _out.is_empty():
			_finish(jp as MeshInstance3D, str(_job["sig"]), _out[0], bool(_job["quick"]))
		_out = []
		_job = {}
	for p in _shown.keys():
		if is_instance_valid(p):
			_place(p)
		else:
			_drop(p)   # (a part freed - its scene closed: its stand-in goes too)
			_results.erase(p)
	var now := Time.get_ticks_msec() / 1000.0
	if now < _check_at or not _job.is_empty():
		return
	_check_at = now + CHECK_S
	for p: MeshInstance3D in ed.parts():
		if stack_of(p).is_empty():
			if _results.has(p) or _shown.has(p):
				_results.erase(p)
				_show(p)
			continue
		_show(p)
		var sig := _sig(p)
		var r: Dictionary = _results.get(p, {})
		var same := str(r.get("sig", "")) == sig
		if same and (not r.get("quick", false) or now - float(r.get("at", 0.0)) < SETTLE_S):
			continue
		# changed: a quick preview (it's likely being dragged); a preview that has held still SETTLE_S: in full
		var inputs := _inputs(p)
		_job = {"part": p, "sig": sig, "inputs": inputs, "prep": MeshBool.prepare(_bools(inputs)), "frame": Engine.get_process_frames(),
			"quick": not same}
		return
	for p in _shown.keys():   # (solids gone from the model: their stand-ins too)
		if not is_instance_valid(p) or not (p as Node).is_inside_tree():
			_drop(p)


func _finish(p: MeshInstance3D, sig: String, r: Dictionary, quick := false) -> void:
	var had: Dictionary = _results.get(p, {})
	_results[p] = {"mesh": r["mesh"], "sig": sig, "errors": r["errors"], "quick": quick, "at": Time.get_ticks_msec() / 1000.0}
	_show(p)
	if had.get("errors", {}) != r["errors"] or had.is_empty():
		changed.emit(p)
	ed.view.request()


# --- drawing --------------------------------------------------------------------------------

## Is the result of `p` drawn in its place (a boolean in its stack, and it isn't being edited)?
func _wants_stand_in(p: MeshInstance3D) -> bool:
	if not has_boolean(p) or not _results.has(p) or not p.is_inside_tree():
		return false
	var editing: bool = p == ed.part and (ed.mode == "edit" or (ed.curve_tools != null and ed.curve_tools.ec_edit))
	return not editing


## The stand-in of `p` made, updated or taken away as it should be now.
func _show(p: MeshInstance3D) -> void:
	if not is_instance_valid(p):
		_drop(p)
		return
	if not _wants_stand_in(p):
		_drop(p)
		return
	var g: MeshInstance3D = _shown.get(p)
	if g == null or not is_instance_valid(g):
		g = MeshInstance3D.new()
		g.name = "ModifierResult"
		ed.view.sv.add_child(g)
		_shown[p] = g
		if not p.has_meta("mod_layers"):
			p.set_meta("mod_layers", p.layers)
		p.layers = 0   # (the solid itself not drawn: its result is, in its place - it's still there to pick and edit)
	g.mesh = _results[p]["mesh"]
	_place(p)


func _place(p: MeshInstance3D) -> void:
	var g: MeshInstance3D = _shown.get(p)
	if g == null or not is_instance_valid(g) or not is_instance_valid(p):
		return
	if not _wants_stand_in(p):
		_drop(p)
		return
	g.visible = p.is_visible_in_tree()
	g.global_transform = p.global_transform
	g.material_overlay = p.material_overlay   # (the selection's outline)
	g.material_override = p.material_override


func _drop(p) -> void:
	var g = _shown.get(p)
	if g != null and is_instance_valid(g):
		(g as Node).queue_free()
	_shown.erase(p)
	if is_instance_valid(p) and (p as Node).has_meta("mod_layers"):
		(p as MeshInstance3D).layers = int((p as Node).get_meta("mod_layers"))
		(p as Node).remove_meta("mod_layers")


## Every stand-in gone (a model closed, opened).
func clear() -> void:
	for p in _shown.keys():
		_drop(p)
	_results.clear()
	picking = {}


# --- the eyedropper ---------------------------------------------------------------------------

## The eyedropper of boolean `i` of `p`: the next solid clicked in the view (or the solids list) becomes its operand.
func pick_operand(p: MeshInstance3D, i: int) -> void:
	if not picking.is_empty() and picking.get("part") == p and int(picking.get("index", -1)) == i:
		picking = {}
		ed._say("Eyedropper off.")
	else:
		picking = {"part": p, "index": i}
		ed._say("Click the ECurve object to use as %s's operand (click the eyedropper again: off)." % p.name)
	changed.emit(p)


func _pick_operand() -> void:
	if picking.is_empty():
		return
	var p: MeshInstance3D = picking.get("part")
	if not is_instance_valid(p) or not p.is_inside_tree():
		picking = {}
		return
	var q: MeshInstance3D = ed.part
	if q == null or q == p:
		return
	var i := int(picking["index"])
	picking = {}
	ed.select_part(p)
	set_field(p, i, "object", str(q.name))
	ed._say("%s: %s is the operand of %s." % [p.name, q.name, stack_of(p)[i].get("name", "the boolean") if i < stack_of(p).size() else "the boolean"])


# --- saving and opening -----------------------------------------------------------------------

## Before the model is written: each solid with a stack given its result (what the game draws) and its stack put in its
## extras; the operands no solid shows taken out (they're kept beside it). What's needed to put it all back after.
func before_write() -> Dictionary:
	var put := []
	var out := []
	var hidden_ops := []
	for q: MeshInstance3D in operands():
		if not q.visible:
			hidden_ops.append(q)
	for p: MeshInstance3D in ed.parts():
		if stack_of(p).is_empty():
			continue
		var ex: Dictionary = p.get_meta("extras", {}).duplicate()
		ex["atrapos_modifiers"] = stack_of(p).duplicate(true)
		p.set_meta("extras", ex)
		put.append([p, p.mesh, p.layers])
		p.mesh = result_of(p)
		if p.has_meta("mod_layers"):
			p.layers = int(p.get_meta("mod_layers"))
	for q: MeshInstance3D in hidden_ops:
		out.append([q, q.get_parent(), q.get_index()])
	return {"put": put, "out": out}


## After it's written: every solid as it was (its own mesh back, the hidden operands back where they were).
func after_write(st: Dictionary) -> void:
	for e in st.get("out", []):
		if (e[0] as Node).get_parent() == null:
			(e[1] as Node).add_child(e[0])
			(e[1] as Node).move_child(e[0], mini(int(e[2]), (e[1] as Node).get_child_count() - 1))
			(e[0] as Node).owner = ed.model
	for e in st.get("put", []):
		(e[0] as MeshInstance3D).mesh = e[1]
		(e[0] as MeshInstance3D).layers = int(e[2])
		_drop_extras(e[0])   # (the stack's copy only for the file: an emptied stack never written again)


## The hidden operands taken out of the model for writing (it's written without them).
func take_out(st: Dictionary) -> void:
	for e in st.get("out", []):
		(e[1] as Node).remove_child(e[0])


## Beside the written model `file`: each stacked solid's own mesh and the hidden operands (<file>.mods.scn) - or
## nothing (an old one removed) when there's no stack.
func save_beside(file: String, st: Dictionary) -> void:
	var side := file + SIDE
	if st.get("put", []).is_empty():
		if FileAccess.file_exists(side):
			DirAccess.remove_absolute(side)
		return
	var root := Node3D.new()
	root.name = "Modifiers"
	for e in st["put"]:
		var p: MeshInstance3D = e[0]
		var b := MeshInstance3D.new()
		b.name = "Base%d" % root.get_child_count()
		b.mesh = e[1]
		b.set_meta("base_of", str(ed.model.get_path_to(p)))
		root.add_child(b)
		b.owner = root
	for e in st.get("out", []):
		var q: MeshInstance3D = (e[0] as MeshInstance3D).duplicate()
		q.set_meta("operand_in", str(ed.model.get_path_to(e[1])) if e[1] != ed.model else ".")
		q.set_meta("operand_at", int(e[2]))
		q.layers = 1
		root.add_child(q)
		_own_all(q, root)
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, side)
	root.free()
	if err != OK:
		ed._say("Couldn't save the modifiers beside the model (%s)." % error_string(err))


static func _own_all(n: Node, root: Node) -> void:
	n.owner = root
	for c in n.get_children():
		_own_all(c, root)


## A model just opened from `src`: its solids' stacks back from their extras, their own meshes and the hidden
## operands from beside it (without that file the saved results are kept and the stacks dropped - nothing breaks).
func model_opened(model: Node3D, src: String) -> void:
	clear()
	var side := src + SIDE
	var ps := ResourceLoader.load(side, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene if ResourceLoader.exists(side) else null
	var root: Node = ps.instantiate() if ps else null
	# (the hidden operands back in the model first: they can have stacks of their own, their bases found by path)
	if root:
		for q in root.get_children():
			if q.has_meta("operand_in"):
				var at := model if str(q.get_meta("operand_in")) == "." else model.get_node_or_null(NodePath(str(q.get_meta("operand_in"))))
				if at == null:
					continue
				_own_all(q, null)   # (owned by the model it joins, not the file it came from)
				root.remove_child(q)
				at.add_child(q)
				at.move_child(q, mini(int(q.get_meta("operand_at")), at.get_child_count() - 1))
				q.remove_meta("operand_in")
				q.remove_meta("operand_at")
				_own_all(q, model)
	var stacked := []
	for p in model.find_children("*", "MeshInstance3D", true, false):
		var ex = p.get_meta("extras", {})
		if (ex is Dictionary and ex.get("atrapos_modifiers") is Array) or p.has_meta(META):
			stacked.append(p)
	var based := {}
	if root:
		for b in root.get_children():
			if b.has_meta("base_of"):
				var p := model.get_node_or_null(NodePath(str(b.get_meta("base_of")))) as MeshInstance3D
				if p and p in stacked:
					p.mesh = (b as MeshInstance3D).mesh
					based[p] = true
		root.free()
	for p in stacked:
		var ex = p.get_meta("extras", {})
		var st = ex.get("atrapos_modifiers") if ex is Dictionary and ex.get("atrapos_modifiers") is Array else p.get_meta(META, [])
		if based.has(p) and st is Array and not (st as Array).is_empty():
			p.set_meta(META, (st as Array).duplicate(true))
			sync_mirror(p)
		else:   # (without its base the saved result is kept, the stack dropped - nothing breaks)
			p.remove_meta(META)
		_drop_extras(p)


static func _drop_extras(p: Node) -> void:
	var ex: Dictionary = p.get_meta("extras", {}).duplicate()
	ex.erase("atrapos_modifiers")
	if ex.is_empty():
		p.remove_meta("extras")
	else:
		p.set_meta("extras", ex)
