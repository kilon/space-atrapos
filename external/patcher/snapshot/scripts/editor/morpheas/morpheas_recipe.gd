class_name MorpheasRecipe
extends RefCounted
## Morpheas's recipes: the open asset as a stack of steps (Recipes - the format, the runner, the game's side).
##   base     a generator's code (the scene's base collection - MorpheasModel) or, with no generator, the
##            open ECurve model itself
##   steps    in order: "layer" - your ECurves layer (your solids, curves, taken parts; what you did to the
##            base's parts); "code" - a modifier (a script: PARAMS, static modify(parts, seed, params, guides))
## The scene keeps its steps (meta "morpheas_recipe": {steps, layer_for}); saving the model writes the whole
## recipe beside it (<model>.recipe.json: the base, the steps, the layer's record, the guides) and opening it
## again rebuilds the base from the generator and runs the steps (open()).
## Where the steps run:
##   - before your layer (and with no layer step, all of them): on the generator's build, on its worker
##     (MorpheasBuild.work, given pre_job()) - the base's parts shown are their result;
##   - after your layer: on the scene as it is (the base's parts as you left them, your parts as ECurves
##     bakes them - plain meshes), on a worker of their own (after_*): what they add or change is drawn
##     over the scene (an overlay in the view's world, not a part of the scene), the parts they changed or
##     dropped not drawn meanwhile (their layers off). Picking the layer step (or the base) shows the scene
##     as it is under them (at_layer) - the overlay off - to model.
## Each code step's result is cached by what went into it: an edit reruns from the first step it changes.
## Guides: the scene's curves no solid is made from (ECurves' free curves), by name - given to the generator
## (MorpheasGuides) and to every modifier; editing one reruns what uses them (paced, on the workers).

const META := "morpheas_recipe"
const DIR := "res://scripts/world/assets/modifiers/"
## How often the guides and your layer are looked at for changes (s).
const LOOK_EVERY := 0.15

var m: Node                      # Morpheas
var at_layer := false            # (the overlay off: the scene as it is under the steps after your layer)
var guides_now := {}             # the last guides given (name -> guide)
var base_asked: Array = []       # the guides the generator asked for in its last build
var errors := {}                 # step index -> the last error it gave
var unmatched: Array = []        # the layer's records no part of the last build matched
var _gsig: Array = []
var _lsig := 0
var _t_look := 0.0
var _task := -1
var _out := {}
var _want := false
var _due := 0
var _cache := {}                 # (the steps after your layer: Recipes.run_steps's cache)
var _overlay: Node3D
var _shadowed: Array = []        # [node, its layers before]
var _scripts := {}               # path -> the last compiled copy (its PARAMS for the Steps panel)


func _init(host: Node) -> void:
	m = host


# --- The scene's steps ---------------------------------------------------------------------

func ed() -> Control:
	if m == null or not is_instance_valid(m) or m.model == null or not is_instance_valid(m.model.ed):
		return null   # (Morpheas or ECurves gone - being freed)
	return m.model.ed


## The scene's recipe record ({steps, layer_for}) - made (your layer as its one step) when asked to.
func rec(make := false) -> Dictionary:
	var e := ed()
	if e == null or e.model == null:
		return {}
	if not e.model.has_meta(META):
		if not make:
			return {}
		e.model.set_meta(META, {"steps": Recipes.default_steps() if m.model.base_root() != null else [], "layer_for": ""})
	return e.model.get_meta(META)


## The steps (a generator's scene with none yet: your layer).
func steps() -> Array:
	var r := rec(m.model.base_root() != null)
	return r.get("steps", [])


## The base: {kind: "code", ...the generator's info} | {kind: "ecurve", model, variant} | {} (an empty scene).
func base() -> Dictionary:
	var bi: Dictionary = m.model.base_info()
	if not bi.is_empty():
		var b := bi.duplicate(true)
		b["kind"] = "code"
		return b
	var e := ed()
	if e != null and e.model != null and (not e.parts().is_empty() or e.path != ""):
		return {"kind": "ecurve", "model": e.path, "variant": int(e.variant)}
	return {}


func is_code_base() -> bool:
	return m.model.base_root() != null


## Where your layer step is (steps.size(): none).
func layer_index() -> int:
	var s := steps()
	for i in s.size():
		if str(s[i].get("kind", "")) == "layer":
			return i
	return s.size()


## Your layer used: a generated base, its layer step there and on (an ECurve model: always - it's the base).
func layer_on() -> bool:
	if not is_code_base():
		return true
	var i := layer_index()
	return i < steps().size() and bool(steps()[i].get("on", true))


## The code steps that run on the generator's build (before your layer), and those after it (on the scene).
func pre_steps() -> Array:
	if not is_code_base():
		return []
	var s := steps()
	var li := layer_index()
	var out: Array = []
	for i in mini(li, s.size()):
		if str(s[i].get("kind", "")) == "code" and bool(s[i].get("on", true)):
			out.append(i)
	return out


func post_steps() -> Array:
	var s := steps()
	var from := layer_index() + 1 if is_code_base() else 0
	var out: Array = []
	for i in range(from, s.size()):
		if str(s[i].get("kind", "")) == "code" and bool(s[i].get("on", true)):
			out.append(i)
	return out


## Is `path` a modifier of the recipe?
func has_script(path: String) -> bool:
	return steps().any(func(s): return str(s.get("script", "")) == path)


## The step whose script is `path` (-1 none).
func step_of(path: String) -> int:
	var s := steps()
	for i in s.size():
		if str(s[i].get("script", "")) == path:
			return i
	return -1


# --- Editing the steps (each a change of the scene: saved with it) ------------------------------------

func _changed(rebuild_base: bool) -> void:
	var e := ed()
	if e:
		e.dirty = true
		e._update_ui()
	_cache.clear()
	if rebuild_base and is_code_base():
		m.request_build(0.05)
	else:
		request_after(0.05)
	if m.has_method("steps_changed"):
		m.steps_changed()


## A modifier step added (after the last step): its file's PARAMS' defaults as its knobs.
func add_code(path: String) -> int:
	var r := rec(true)
	(r["steps"] as Array).append({"kind": "code", "script": path, "params": {}, "on": true})
	_changed(false)
	return (r["steps"] as Array).size() - 1


## Your layer added (at the end) if it isn't there.
func add_layer() -> int:
	var r := rec(true)
	var i := layer_index()
	if i < (r["steps"] as Array).size():
		return i
	(r["steps"] as Array).append({"kind": "layer", "on": true})
	_changed(true)
	return (r["steps"] as Array).size() - 1


func remove(i: int) -> void:
	var s := steps()
	if i < 0 or i >= s.size():
		return
	var was_pre := i in pre_steps() or str(s[i].get("kind", "")) == "layer"
	s.remove_at(i)
	_changed(was_pre)


## Step `i` moved by `d` (-1 up, 1 down).
func move(i: int, d: int) -> void:
	var s := steps()
	var j := i + d
	if i < 0 or j < 0 or i >= s.size() or j >= s.size():
		return
	var a: Variant = s[i]
	s[i] = s[j]
	s[j] = a
	_changed(true)


func toggle(i: int, on: bool) -> void:
	var s := steps()
	if i < 0 or i >= s.size():
		return
	s[i]["on"] = on
	_changed(i <= layer_index() or str(s[i].get("kind", "")) == "layer")


func set_param(i: int, k: String, v: Variant) -> void:
	var s := steps()
	if i < 0 or i >= s.size():
		return
	(s[i]["params"] as Dictionary)[k] = v
	_changed(i in pre_steps())


## A modifier's knobs ([[key, default, ...]...], as an asset's PARAMS): from its last compiled copy, else its file.
func params_of(path: String) -> Array:
	var s: Script = _scripts.get(path)
	if s == null and ResourceLoader.exists(path):
		s = load(path)
	return MorpheasAdapters.params_of(s) if s else []


## The scene a recipe of generator layers can be ("ship", "rock"...) - "" none.
func layer_target() -> String:
	var id := str(m.model.base_info().get("adapter", ""))
	if Recipes.LAYER_GENERATORS.has(id) or id.begins_with("asset:"):
		return id
	return ""


# --- Guides ----------------------------------------------------------------------------

## The scene's guides: ECurves' curves no solid is made from, by name (the first of a name).
func guides() -> Dictionary:
	var e := ed()
	if e == null or e.curve_tools == null or e.model == null:
		return {}
	var ct: Node = e.curve_tools
	var used := {}
	for p in e.parts():
		if p.has_meta("curve_solid"):
			ct._own(p.get_meta("curve_solid"), Transform3D(), used)
	var out := {}
	for c in ct.curves:
		if used.has(int(c.get("id", -1))) or bool(c.get("hidden", false)):
			continue
		var nm := str(c.get("name", ""))
		if nm == "" or out.has(nm):
			continue
		out[nm] = MorpheasGuides.of_curve(c, func(cc): return ct.sample(cc))
	return out


## Fingerprints of the free curves (looked at a few times a second): [those the generator asked for by name,
## all of them].
func _guides_sig() -> Array:
	var e := ed()
	if e == null or e.curve_tools == null:
		return [0, 0]
	var used := {}
	for p in e.parts():
		if p.has_meta("curve_solid"):
			e.curve_tools._own(p.get_meta("curve_solid"), Transform3D(), used)
	var hb := 0
	var ha := 0
	for c in e.curve_tools.curves:
		if used.has(int(c.get("id", -1))):
			continue
		var h := hash([c.get("name", ""), c.get("ctrl"), c.get("closed", false), c.get("radii"), c.get("hidden", false)])
		ha = hash([ha, h])
		if str(c.get("name", "")) in base_asked:
			hb = hash([hb, h])
	return [hb, ha]


# --- Before your layer: the job the generator's worker runs ---------------------------------------

## The code steps before your layer, for MorpheasBuild.work: [{index, path, src, params, debug}] - the code
## as edited (the open files' text). `debug_path`: the file the debugger is on (instrumented).
func pre_job(debug_path := "") -> Array:
	var out: Array = []
	var s := steps()
	for i in pre_steps():
		var path := str(s[i].get("script", ""))
		var src: String = m.code.text_of(path) if m.code else FileAccess.get_file_as_string(EditTarget.read_path(path))
		out.append({"index": i, "path": path, "src": src, "params": (s[i].get("params", {}) as Dictionary).duplicate(true), "debug": path == debug_path})
	return out


## (A worker) The steps of `job` compiled and run on the generator's surfaces (MorpheasBuild.work, after the
## build): the surfaces back as parts; {surfaces, errors, scripts}.
static func run_pre(surfaces: Array, job: Array, seed: int, guides: Dictionary) -> Dictionary:
	var parts := Recipes.parts_of(surfaces)
	var errs: Array = []
	var scripts := {}
	for j in job:
		var c := MorpheasCompile.compile(str(j["path"]), str(j["src"]), bool(j.get("debug", false)))
		if not c["ok"]:
			errs.append([int(j["index"]), "doesn't compile (line %d): %s" % [int(c["errors"][0][0]), str(c["errors"][0][1])] if not (c["errors"] as Array).is_empty() else "doesn't compile"])
			continue
		MorpheasCompile.keep(c["script"])
		scripts[str(j["path"])] = c["script"]
		var r := Recipes.modify(c["script"], parts, seed, j["params"], guides)
		parts = r[0]
		if str(r[1]) != "":
			errs.append([int(j["index"]), str(r[1])])
	return {"surfaces": parts, "errors": errs, "scripts": scripts}


# --- After your layer: the scene's steps, on a worker ------------------------------------------

func request_after(after := 0.15) -> void:
	_want = true
	_due = Time.get_ticks_msec() + int(after * 1000.0)


func busy() -> bool:
	return _task >= 0 or _want


## (Morpheas, each frame) The worker looked at, the guides and your layer looked at (paced), a run started
## when one's wanted and nothing else builds.
func poll(dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_finish(_out)
	_t_look -= dt
	if _t_look <= 0.0:
		_t_look = LOOK_EVERY
		_look()
	if _want and _task < 0 and Time.get_ticks_msec() >= _due and m._task < 0 and not m.view.busy() and not MorpheasDebug.is_stopped():
		_start()


## (paced) The guides changed: the generator rebuilt if it asked for one, the steps run again if there are
## any; your layer changed (an ECurves step): the steps after it run again.
func _look() -> void:
	var e := ed()
	if e == null or e.model == null:
		return
	var gs := _guides_sig()
	if gs != _gsig:
		var base_moved: bool = _gsig.is_empty() or gs[0] != _gsig[0]
		_gsig = gs
		var any_code := steps().any(func(s): return str(s.get("kind", "")) == "code" and bool(s.get("on", true)))
		if (base_moved and not base_asked.is_empty()) or (any_code and not pre_steps().is_empty()):
			m.request_build(0.12)   # (a guide the generator follows, or the steps on its build)
		elif any_code:
			request_after(0.12)
	if post_steps().is_empty() and _overlay == null and _shadowed.is_empty() and layer_on():
		return
	var ls := hash([e._undo.size(), e._redo.size(), e.parts().size(), str(e._undo.back().get("name", "")) if not e._undo.is_empty() else ""])
	if ls != _lsig:
		_lsig = ls
		request_after(0.25)


## The scene's parts as the steps after your layer take them: [{iid, mesh, xform, mats: [per surface],
## name, custom}] (main thread: references - the arrays are taken out on the worker).
func _inputs() -> Array:
	var e := ed()
	var out: Array = []
	var inv: Transform3D = e.model.global_transform.affine_inverse()
	var mine := layer_on()
	for p: MeshInstance3D in e.parts():
		if p.mesh == null or not p.is_visible_in_tree():
			continue
		if not MorpheasModel.is_base(p) and not mine:
			continue   # (your layer off: left out)
		var draw: MultiMeshInstance3D = p.get_meta("morpheas_draw") if p.has_meta("morpheas_draw") and is_instance_valid(p.get_meta("morpheas_draw")) else null
		var mats: Array = []
		for s in p.mesh.get_surface_count():
			var mt: Material = draw.material_override if draw else p.material_override
			if mt == null:
				mt = p.get_surface_override_material(s) if s < p.get_surface_override_material_count() else null
			if mt == null:
				mt = p.mesh.surface_get_material(s)
			mats.append(mt if mt else "plain")
		var e2 := {"iid": p.get_instance_id(), "mesh": p.mesh, "xform": inv * p.global_transform, "mats": mats, "name": str(p.name)}
		if draw and draw.multimesh:
			e2["custom"] = draw.multimesh.get_instance_custom_data(0)
		out.append(e2)
	return out


func _start() -> void:
	_want = false
	var post := post_steps()
	if post.is_empty() or at_layer or ed() == null or ed().model == null:
		_clear_overlay()
		_shade_layer()
		return
	var s := steps()
	var job: Array = []
	var dpath: String = m.dbg_path() if m.has_method("dbg_path") else ""
	var debug: bool = m.debug_on and has_script(dpath)
	for i in post:
		var path := str(s[i].get("script", ""))
		var src: String = m.code.text_of(path)
		job.append({"index": i, "kind": "code", "script": path, "src": src, "src_hash": hash(src), "params": (s[i].get("params", {}) as Dictionary).duplicate(true),
			"on": true, "debug": debug and path == dpath})
	var ins := _inputs()
	var g := guides()
	guides_now = g
	var seed := int(m.seed) if is_code_base() else 0
	var cache := {} if debug else _cache   # (a debugged run runs every step: none from the cache)
	var out := {"t0": Time.get_ticks_usec()}
	_out = out
	if debug:
		var dsrc: String = m.code.text_of(dpath)
		MorpheasDebug.begin(dsrc.count("\n") + 1)
		MorpheasCompile.current_path = dpath
		out["debug"] = true
	_task = WorkerThreadPool.add_task(func(): _work(out, ins, job, seed, g, cache), false, "morpheas steps")
	m._say("the steps after your layer...")


## (Worker) The scene's parts as arrays, the steps compiled and run (from the first one that changed), what
## they added, changed or dropped found.
static func _work(out: Dictionary, ins: Array, job: Array, seed: int, guides: Dictionary, cache: Dictionary) -> void:
	var parts: Array = []
	var orig := {}
	var key := 0
	for e in ins:
		var mesh: Mesh = e["mesh"]
		for s in mesh.get_surface_count():
			if LodKit.prim(mesh, s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var a := mesh.surface_get_arrays(s)
			for c in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				a[c] = null   # (a still part)
			var id := "%d:%d" % [int(e["iid"]), s]
			var fmt := 0
			if mesh is ArrayMesh:
				fmt = (mesh as ArrayMesh).surface_get_format(s) & Recipes._keep_format()
			var p := {"arrays": a, "material": e["mats"][s], "xform": e["xform"], "name": str(e["name"]) if mesh.get_surface_count() == 1 else "%s %d" % [e["name"], s],
				"id": id, "format": fmt}
			if e.has("custom"):
				p["custom"] = e["custom"]
			parts.append(p)
			orig[id] = [a[Mesh.ARRAY_VERTEX], e["xform"], e["mats"][s]]
			key = hash([key, id, (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), e["xform"], hash(a[Mesh.ARRAY_VERTEX])])
	var scripts := {}
	var steps: Array = []
	var errs: Array = []
	for j in job:
		var c := MorpheasCompile.compile(str(j["script"]), str(j["src"]), bool(j.get("debug", false)))
		if not c["ok"]:
			errs.append([int(j["index"]), "doesn't compile (line %d): %s" % [int(c["errors"][0][0]), str(c["errors"][0][1])] if not (c["errors"] as Array).is_empty() else "doesn't compile"])
			continue
		MorpheasCompile.keep(c["script"])
		scripts[str(j["script"])] = c["script"]
		if bool(j.get("debug", false)):
			MorpheasDebug.build_thread = OS.get_thread_caller_id()
		steps.append(j)
	var t0 := Time.get_ticks_usec()
	var r := Recipes.run_steps(parts, steps, seed, guides, scripts, {}, cache, key)
	MorpheasDebug.build_thread = -1
	out["run_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	out["errors"] = _renumber(r["errors"], steps) + errs
	var added: Array = []
	var changed := {}
	var seen := {}
	for p in r["parts"]:
		var id := str(p.get("id", ""))
		if id == "" or not orig.has(id) or seen.has(id):
			added.append(p)
			continue
		seen[id] = true
		var o: Array = orig[id]
		var xf: Transform3D = p.get("xform", Transform3D.IDENTITY) if p.get("xform") is Transform3D else Transform3D.IDENTITY
		var pm: Variant = p.get("material")
		if p["arrays"][Mesh.ARRAY_VERTEX] != o[0] or not xf.is_equal_approx(o[1]) or typeof(pm) != typeof(o[2]) or pm != o[2]:
			changed[id] = p
	var dropped: Array = orig.keys().filter(func(id): return not seen.has(id))
	out["added"] = added
	out["changed"] = changed
	out["dropped"] = dropped
	out["scripts"] = scripts


## run_steps's errors ([index into the steps given, message]) as the recipe's step indices.
static func _renumber(errs: Array, steps: Array) -> Array:
	var out: Array = []
	for e in errs:
		var i := int(e[0])
		out.append([int(steps[i]["index"]) if i >= 0 and i < steps.size() else i, str(e[1])])
	return out


func _finish(out: Dictionary) -> void:
	if bool(out.get("debug", false)):
		MorpheasDebug.end()
		if m.has_method("_clear_stop"):
			m._clear_stop()
	if _want:
		return   # (stale: another run's wanted - it's coming)
	_scripts.merge(out.get("scripts", {}), true)
	errors.clear()
	for e in out.get("errors", []):
		errors[int(e[0])] = str(e[1])
	_clear_overlay()
	if at_layer or post_steps().is_empty():
		_shade_layer()
		return
	var e := ed()
	if e == null or e.model == null:
		return
	_overlay = Node3D.new()
	_overlay.name = "AfterYourLayer"
	e.view.world.add_child(_overlay)
	_overlay.global_transform = e.model.global_transform
	var shown := 0
	for p in out.get("added", []):
		_show_part(p)
		shown += 1
	var ch: Dictionary = out.get("changed", {})
	for id in ch:
		_show_part(ch[id])
		_shade(int(str(id).split(":")[0]))
	for id in out.get("dropped", []):
		_shade(int(str(id).split(":")[0]))
	_shade_layer()
	e.view.request()
	if m.has_method("steps_ran"):
		m.steps_ran(out)
	if not errors.is_empty():
		var k: int = errors.keys()[0]
		m._say("step %d: %s" % [k + 1, errors[k]])
	else:
		m._say("the steps after your layer: %d part%s added, %d changed (%.0f ms)" % [shown, "" if shown == 1 else "s", ch.size(), float(out.get("run_ms", 0.0))])


## A step's part drawn in the overlay (its material; per-instance data: a one-instance MultiMesh).
func _show_part(p: Dictionary) -> void:
	var a: Array = p["arrays"]
	if not a[Mesh.ARRAY_VERTEX] is PackedVector3Array or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, int(p.get("format", 0)))
	var mat := MorpheasAdapters.material(p.get("material", "plain"))
	var x: Transform3D = p["xform"] if p.get("xform") is Transform3D else Transform3D.IDENTITY
	if float(p.get("scale", 1.0)) != 1.0:
		x = x.scaled_local(Vector3.ONE * float(p["scale"]))
	if p.has("custom"):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = am
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, p["custom"])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.transform = x
		_overlay.add_child(mmi)
		return
	var mi := MeshInstance3D.new()
	mi.name = str(p.get("name", "Part")).validate_node_name()
	mi.mesh = am
	mi.material_override = mat
	mi.transform = x
	_overlay.add_child(mi)


## A scene part not drawn (a step after your layer changed or dropped it: the overlay shows what it is now).
func _shade(iid: int) -> void:
	var n := instance_from_id(iid) as MeshInstance3D
	if n == null or not is_instance_valid(n):
		return
	for v in [n, n.get_meta("morpheas_draw") if n.has_meta("morpheas_draw") else null]:
		if v is VisualInstance3D and is_instance_valid(v) and not _shadowed.any(func(s): return s[0] == v):
			_shadowed.append([v, (v as VisualInstance3D).layers])
			(v as VisualInstance3D).layers = 0


## Your layer off (or no layer step): your parts not drawn - the asset is without them.
func _shade_layer() -> void:
	if layer_on() or ed() == null:
		return
	for p in m.model.layer_parts():
		_shade((p as Node).get_instance_id())


func _clear_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	for s in _shadowed:
		if is_instance_valid(s[0]):
			(s[0] as VisualInstance3D).layers = int(s[1])
	_shadowed.clear()
	if ed() and ed().view:
		ed().view.request()


## The overlay's parts (tests, the Steps panel): [MeshInstance3D / MultiMeshInstance3D].
func overlay_parts() -> Array:
	return _overlay.get_children() if _overlay and is_instance_valid(_overlay) else []


## The scene as it is under the steps after your layer (true - to model), or with them (false).
func show_at_layer(on: bool) -> void:
	if at_layer == on:
		return
	at_layer = on
	if on:
		_clear_overlay()
	request_after(0.0)


# --- Saving, opening ---------------------------------------------------------------------

## The whole recipe as Recipes writes it ({} - nothing to keep: no generator, no steps).
func full() -> Dictionary:
	var r := rec()
	var b := base()
	var st: Array = r.get("steps", [])
	if not is_code_base() and st.is_empty():
		return {}
	if b.is_empty():
		return {}
	if is_code_base():
		m.model.record_layer()
		m.model.record_keys()
	var li: Dictionary = m.model.layer_info() if is_code_base() else {}
	return {"base": b, "steps": st.map(func(s): return {"kind": s["kind"], "script": s.get("script", ""), "params": s.get("params", {}), "on": s.get("on", true)} if s["kind"] == "code" else {"kind": "layer", "on": s.get("on", true)}),
		"layer": li, "guides": guides(), "layer_for": str(r.get("layer_for", ""))}


## (ECurves saved the model to `file` - its own path `res_path`) The recipe written beside it.
func saved(res_path: String, file: String) -> void:
	var r := full()
	if not r.is_empty() and str(r["base"].get("kind", "")) == "ecurve":
		r["base"]["model"] = res_path
	Recipes.write(file, r)
	if str(r.get("layer_for", "")) != "":
		Recipes.reload()


## (ECurves opened `res_path`) Its recipe read: the steps, the layer's record (the base's materials you
## gave from the saved parts), then - a generator's - the generator picked again and rebuilt into it.
func opened(res_path: String) -> void:
	_clear_overlay()
	_cache.clear()
	errors.clear()
	unmatched = []
	at_layer = false
	base_asked = []
	var e := ed()
	if e == null or e.model == null or res_path == "":
		return
	var f: String = e._read_source(res_path, res_path.get_file() + Recipes.SUFFIX)
	var r := Recipes.read(res_path, f.trim_suffix(Recipes.SUFFIX))
	if r.is_empty():
		return
	e.model.set_meta(META, {"steps": r["steps"], "layer_for": str(r.get("layer_for", ""))})
	var b: Dictionary = r["base"]
	if str(b.get("kind", "")) != "code":
		request_after(0.1)
		return
	var root: Node3D = m.model.base_root()
	var li: Dictionary = (r["layer"] as Dictionary).duplicate(true)
	var mats := {}
	var lm: Variant = li.get("materials", [])
	for path in ((lm as Dictionary).keys() if lm is Dictionary else lm):
		var n := root.get_node_or_null(NodePath(str(path))) as MeshInstance3D if root else null
		if n and n.material_override:
			mats[str(path)] = {"override": n.material_override, "surfaces": []}
	li["materials"] = mats
	e.model.set_meta(MorpheasModel.LAYER_META, li)
	if root:
		root.set_meta("morpheas_loaded", true)   # (its parts the saved copies: the record's as read, not from them)
	m.open_recipe(b)
