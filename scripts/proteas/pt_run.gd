extends RefCounted
## Proteas run in the game: the console's REPL (eval - statements; the last one's value given back; `| x := 1 |` at the
## top a workspace variable that lasts from one line to the next), scripts (run_file - a .cpc or .gd's run / main), and
## debugged runs (debug_file - on a worker, through MorpheasDebug's hooks: breakpoints, steps, the stack and its locals;
## the Game API waits for the main thread). No class_name (load by path).

const P := preload("res://scripts/proteas/proteas.gd")
const HEAD := "extends RefCounted\nconst Game := preload(\"res://scripts/proteas/pt_game.gd\")\nvar __env: Dictionary\n\nfunc run():\n"
## The lines before the snippet's first in the script made of it (errors' lines given back as the snippet's).
const HEAD_LINES := 5

## The REPL's workspace: its variables (name -> value).
static var env := {}
## Every script made here kept: freeing one whose code made lambdas crashes Godot 4.7 (LiveLink's note).
static var _keep: Array = []
static var _catch: Catch = null


## Proteas statements run now (on the main thread). -> {ok, value, error, line (the snippet's, 1-based; -1), gd}
static func eval(src: String) -> Dictionary:
	var r: Dictionary = P.READ.parse(src, true)
	if r["error"] != "":
		return {"ok": false, "value": null, "error": str(r["error"]), "line": int(r["line"]) + 1, "gd": ""}
	var items: Array = r["items"]
	var names := {}
	for k in env:
		names[k] = true
	for it: Dictionary in items:
		if it["k"] == "var":
			names[str(it["n"])] = true
	_workspace(items, names)
	# the last statement's value is the answer
	for j in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[j]
		if it["k"] in ["blank", "cmt"]:
			continue
		if it["k"] == "expr":
			var ret := {"k": "ret", "e": it["e"]}
			for key in ["ws", "same", "tc"]:
				if it.has(key):
					ret[key] = it[key]
			items[j] = ret
		break
	var body: String = P.OUT.gd(items, false)
	var lines: Array = []
	for l in body.split("\n"):
		lines.append("\t" + l)
	var gd := HEAD + "\n".join(lines) + "\n\treturn null\n"
	var made := _compile(gd)
	if made[0] == null:
		return {"ok": false, "value": null, "error": str(made[1]), "line": maxi(-1, int(made[2]) - HEAD_LINES), "gd": gd}
	var obj: Object = (made[0] as GDScript).new()
	obj.set("__env", env)
	_keep.append([made[0], obj])
	_listen(true)
	var v: Variant = await obj.call("run")
	var errs := _listen(false)
	if not errs.is_empty():
		return {"ok": false, "value": v, "error": str(errs[0][0]), "line": maxi(-1, int(errs[0][1]) - HEAD_LINES), "gd": gd}
	return {"ok": true, "value": v, "error": "", "line": -1, "gd": gd}


## The workspace's variables: a top-level | x := 1 | sets env["x"]; every use of a workspace name reads env.
static func _workspace(items: Array, names: Dictionary) -> void:
	for j in items.size():
		var it: Dictionary = items[j]
		if it["k"] == "var":
			var v: Variant = it["v"] if it["v"] != null else {"k": "name", "v": "null"}
			var a := {"k": "assign", "t": {"k": "name", "v": str(it["n"])}, "op": "=", "v": v}
			for key in ["ws", "same", "tc"]:
				if it.has(key):
					a[key] = it[key]
			items[j] = a
	_rename(items, names)


static func _rename(x: Variant, names: Dictionary) -> void:
	if x is Array:
		for y in x:
			_rename(y, names)
	elif x is Dictionary:
		var d: Dictionary = x
		if d.get("k") == "name" and names.has(str(d.get("v"))):
			var n := str(d["v"])
			d["k"] = "sub"
			d.erase("v")
			d["e"] = {"k": "name", "v": "__env"}
			d["i"] = {"k": "str", "v": n, "q": "\"", "p": ""}
			return
		if d.get("k") == "lambda":   # (its parameters hide workspace names of theirs)
			var inner := names.duplicate()
			for p in d.get("params", []):
				if p is Dictionary:
					inner.erase(str(p.get("n", "")))
			for key in d:
				if key != "params":
					_rename(d[key], inner)
			return
		for key in d:
			_rename(d[key], names)


## [GDScript or null, error text, line (1-based; -1)]
static func _compile(gd: String) -> Array:
	var s := GDScript.new()
	s.source_code = gd
	_listen(true)
	var e := s.reload()
	var errs := _listen(false)
	if e != OK:
		if errs.is_empty():
			return [null, "doesn't compile (%s)" % error_string(e), -1]
		return [null, str(errs[0][0]), int(errs[0][1])]
	return [s, "", -1]


## Errors said while listening (on this thread): [[text, line]...] - when it stops.
static func _listen(on: bool) -> Array:
	if _catch == null:
		_catch = Catch.new()
		OS.add_logger(_catch)
	if on:
		_catch.errors = []
		_catch.thread = OS.get_thread_caller_id()
		_catch.on = true
		return []
	_catch.on = false
	return _catch.errors


class Catch extends Logger:
	var on := false
	var thread := -1
	var errors: Array = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if not on or OS.get_thread_caller_id() != thread or error_type == ERROR_TYPE_WARNING:
			return
		var ln := line
		for bt in script_backtraces:
			if bt.get_frame_count() > 0:
				ln = bt.get_frame_line(0)
				break
		var text := rationale if rationale != "" else code
		errors.append([text.trim_prefix("Parse Error: "), ln])


# --- Scripts ---------------------------------------------------------------------------------------------------------

## A .cpc's or .gd's GDScript: the file's (a .gd) or compiled (a .cpc). -> [gd text, error]
static func source_of(path: String) -> Array:
	var src := FileAccess.get_file_as_string(path)
	if path.get_extension() == P.EXT:
		var r: Dictionary = P.to_gd(src)
		if r["error"] != "":
			return ["", "line %d: %s" % [int(r["line"]) + 1, r["error"]]]
		return [r["text"], ""]
	return [src, ""]


## The script at `path` made (from its source as now, `instrumented` with the debugger's hooks) and its run (or main)
## called on the main thread. -> its value, or an error text.
static func run_file(path: String) -> Variant:
	var m := _made(path, false)
	if m[0] == null:
		return "error: " + str(m[1])
	return (m[0] as Object).call(m[2])


## [object, error, method]
static func _made(path: String, instrumented: bool) -> Array:
	var s := source_of(path)
	if s[1] != "":
		return [null, s[1], ""]
	var gd: String = s[0]
	if instrumented:
		gd = MorpheasDebug.instrument(gd)
	var made := _compile(gd)
	if made[0] == null:
		return [null, "line %d: %s" % [int(made[2]), made[1]], ""]
	var sc: GDScript = made[0]
	if not sc.can_instantiate():
		return [null, "it can't be made (an abstract class?)", ""]
	var obj: Object = sc.new()
	_keep.append([sc, obj])
	for m in ["run", "main"]:
		if obj.has_method(m):
			return [obj, "", m]
	return [null, "it has no run or main to call", ""]


## A debugged run of `path` on a worker (breakpoints: MorpheasDebug.breakpoints, its lines the file's - Proteas's and
## GDScript's the same). -> {task, error}; then each frame: MorpheasDebug.is_stopped() / .at, resume(...);
## debug_done(task) once WorkerThreadPool.is_task_completed(task).
static func debug_file(path: String) -> Dictionary:
	var m := _made(path, true)
	if m[0] == null:
		return {"task": -1, "error": str(m[1])}
	var obj: Object = m[0]
	var meth: String = m[2]
	var lines := str(source_of(path)[0]).count("\n") + 1
	MorpheasDebug.install_logger()
	MorpheasDebug.begin(lines)
	var box := {"value": null}
	var task := WorkerThreadPool.add_task(func():
		MorpheasDebug.build_thread = OS.get_thread_caller_id()
		box["value"] = obj.call(meth)
		MorpheasDebug.build_thread = -1)
	return {"task": task, "error": "", "box": box}


static func debug_done(task: int) -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
	MorpheasDebug.end()


static func debug_cancel(task: int) -> void:
	MorpheasDebug.cancel_build()
	debug_done(task)
