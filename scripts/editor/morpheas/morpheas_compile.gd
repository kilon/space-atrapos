class_name MorpheasCompile
extends RefCounted
## Morpheas's compiles: the code being edited made a fresh GDScript of its own -
## its source set, reload()ed - on a worker, without touching the file on disk or
## the game's own copy of the class (the one every other script preloads by its
## class_name keeps running until you save: LiveLink then hot reloads it).
## The copy can't take the class's name, so its `class_name` line is blanked and
## the file's references to itself rewritten: as a type (-> X, : X, as X, is X)
## Object, `X.` dropped - `CosmosTown.Builder.new()` is the copy's own `Builder`
## (a reference the copy can't take compiles against the game's class instead:
## the rewrite is tried first, then the plain copy). Siblings it preloads or names
## by class_name are the game's own (saved) scripts. Parse errors (file, line,
## message) come in through MorpheasDebug's logger.
## Scripts whose code has run are kept for the run (`_kept`): freeing a script whose
## code made lambdas crashes Godot 4.7 a run or two later (LiveLink keeps its snippets too).

const SUFFIX := "::morpheas"
## The file being previewed / debugged now (the logger maps stacks to it).
static var current_path := ""
static var _kept: Array = []
static var _errs: Array = []          # [line, message] of the compile running
static var _lock := Mutex.new()


## `src` as a copy that compiles beside the real class (see the header). Inside the file's
## inner classes only its constants and classes (`X.CONST`, `X.Inner`) become the copy's own -
## an inner class can't call its outer class's functions unqualified - so `X.f()` there stays
## the game's (saved) one.
static func trial_source(src: String, rewrite := true) -> String:
	var lines := src.split("\n")
	var own := ""
	for i in lines.size():
		if lines[i].begins_with("class_name "):
			own = lines[i].trim_prefix("class_name ").strip_edges().split(" ")[0]
			lines[i] = ""
	if own == "":
		return "\n".join(lines)
	var re := RegEx.new()
	re.compile("(->\\s*|:\\s*|\\bas\\s+|\\bis\\s+)" + own + "\\b(?!\\.)")
	var r_all := RegEx.new()
	r_all.compile("\\b" + own + "\\.(?!new\\b)")
	var r_inner := RegEx.new()
	r_inner.compile("\\b" + own + "\\.(?=[A-Z])")
	var inner := false
	for i in lines.size():
		var l: String = lines[i]
		if l.begins_with("class "):
			inner = true
		elif l != "" and not l.begins_with("\t") and not l.begins_with(" ") and not l.begins_with("#"):
			inner = false
		l = re.sub(l, "${1}Object", true)
		if rewrite:
			l = (r_inner if inner else r_all).sub(l, "", true)
		lines[i] = l
	return "\n".join(lines)


static func _note(line: int, msg: String) -> void:
	_lock.lock()
	_errs.append([line, msg])
	_lock.unlock()


static func _one(path: String, src: String) -> Array:   # [script or null, errors]
	_lock.lock()
	_errs = []
	_lock.unlock()
	var s := GDScript.new()
	s.source_code = src
	s.take_over_path(path + SUFFIX)
	var ok := s.reload() == OK
	_lock.lock()
	var errs := _errs.duplicate()
	_lock.unlock()
	if ok:
		return [s, []]
	if errs.is_empty():
		errs = [[1, "doesn't compile"]]
	return [null, errs]


## (Any thread) Compiles `src` as file `path`'s copy: {ok, script, errors [[line, message]], ms, debug}.
## `debug`: instrumented (MorpheasDebug.instrument) - falls back to the plain copy if that fails.
static func compile(path: String, src: String, debug := false) -> Dictionary:
	MorpheasDebug.install_logger()
	var t0 := Time.get_ticks_usec()
	var was: Variant = _same.get(path) if not debug else null
	if was is Array and was[0] == src:   # (that very text compiled before: its copy again - an asset opened again, a knob turned)
		return {"ok": true, "script": was[1], "errors": [], "debug": false, "ms": (Time.get_ticks_usec() - t0) / 1000.0}
	var r := _one(path, trial_source(src, true))
	if r[0] == null:
		r = _one(path, trial_source(src, false))
	var out := {"ok": r[0] != null, "script": r[0], "errors": r[1], "debug": false}
	if out["ok"] and debug:
		var d := _one(path, trial_source(MorpheasDebug.instrument(src), true))
		if d[0] == null:
			d = _one(path, trial_source(MorpheasDebug.instrument(src), false))
		if d[0] != null:
			out["script"] = d[0]
			out["debug"] = true
		else:
			out["debug_error"] = "the debugger couldn't instrument this file (%s): built without it" % str(d[1][0][1] if not d[1].is_empty() else "")
	out["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	if out["ok"] and not debug and (out["errors"] as Array).is_empty():
		_same[path] = [src, out["script"]]
	return out


## Each file's last copy that compiled: path -> [its text, the copy]. Let go before a hot reload (forget): a copy holds
## the constants of the scripts it names as they were.
static var _same := {}

static func forget() -> void:
	_same = {}


## A compiled copy about to run: kept for the run (see the header).
static func keep(s: GDScript) -> void:
	if s != null and not s in _kept:
		_kept.append(s)


## A compile on a worker (`done()`, then `result`; `wait()` before leaving).
class Task:
	extends RefCounted
	var id := -1
	var result := {}

	func done() -> bool:
		return id < 0 or WorkerThreadPool.is_task_completed(id)

	func wait() -> void:
		if id >= 0:
			WorkerThreadPool.wait_for_task_completion(id)
			id = -1


static func start(path: String, src: String, debug := false) -> Task:
	var t := Task.new()
	var out := t.result
	t.id = WorkerThreadPool.add_task(func(): out.merge(compile(path, src, debug)), false, "morpheas compile")
	return t
