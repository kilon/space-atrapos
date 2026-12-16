extends RefCounted
## Proteas run in the game: the console's REPL (eval - GDScript statements; the last one's value given back; a top-level
## `var x := 1` a workspace variable that lasts from one run to the next), scripts (run_file - a .cpc or .gd's run / main),
## syntax checks (check - a file's compile errors), and debugged runs (debug_file - on a worker, through MorpheasDebug's
## hooks: breakpoints, steps, the stack and its locals; the Game API waits for the main thread). No class_name (load by path).

const P := preload("res://scripts/proteas/proteas.gd")
const HEAD := "extends RefCounted\nconst Game := preload(\"res://scripts/proteas/pt_game.gd\")\nvar __env: Dictionary\n\nfunc run():\n"
## The lines before the snippet's first in the script made of it (errors' lines given back as the snippet's).
const HEAD_LINES := 5
## A statement starting with one of these gives no value (the REPL echoes the last statement's - an expression's).
const STATEMENTS := ["var", "const", "if", "elif", "else", "for", "while", "match", "return", "pass", "break", "continue",
	"func", "class", "signal", "enum", "static", "extends", "class_name", "assert", "breakpoint", "when"]
const ASSIGN := ["=", ":=", "+=", "-=", "*=", "/=", "%=", "**=", "&=", "|=", "^=", "<<=", ">>="]
const OPS3 := ["**=", "<<=", ">>=", "..."]
const OPS2 := ["**", "<<", ">>", "->", ":=", "==", "!=", "<=", ">=", "&&", "||", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^="]

## The REPL's workspace: its variables (name -> value).
static var env := {}
## Every script made here kept: freeing one whose code made lambdas crashes Godot 4.7 (LiveLink's note).
static var _keep: Array = []
static var _catch: Catch = null


## GDScript statements run now (on the main thread). -> {ok, value, error, line (the snippet's, 1-based; -1), gd}
static func eval(src: String) -> Dictionary:
	var body := workspace_code(src)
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


## The REPL's snippet as the body of its run(): each top-level `var x := e` becomes `__env["x"] = e` (the workspace),
## every use of a workspace name reads __env, and the last top-level statement, an expression, is returned. Same lines.
static func workspace_code(src: String) -> String:
	src = src.replace("\r\n", "\n")
	var toks := tokens(src)
	var names := {}
	for k in env:
		names[str(k)] = true
	var edits: Array = []   # [from, to, text]
	var starts: Array = []  # the top-level statements' first tokens
	var depth := 0
	var top := false
	var first := true
	var j := 0
	while j < toks.size():
		var t: Dictionary = toks[j]
		if t["t"] == "nl":
			if depth == 0:
				first = true
			j += 1
			continue
		if t["t"] == "cm":
			j += 1
			continue
		if first and depth == 0:
			top = int(t["col"]) == 0
			if top:
				starts.append(j)
		elif top and depth == 0 and j > 0 and toks[j - 1]["t"] == "op" and toks[j - 1]["v"] == ";":
			starts.append(j)
		first = false
		if t["t"] == "op":
			if t["v"] in ["(", "[", "{"]:
				depth += 1
			elif t["v"] in [")", "]", "}"]:
				depth = maxi(0, depth - 1)
		j += 1
	# top-level var / const: the workspace's
	for s: int in starts:
		var t: Dictionary = toks[s]
		if not (t["t"] == "n" and t["v"] in ["var", "const"]) or s + 1 >= toks.size() or toks[s + 1]["t"] != "n":
			continue
		var nm := str(toks[s + 1]["v"])
		names[nm] = true
		var k := s + 2
		var d := 0
		while k < toks.size():
			var u: Dictionary = toks[k]
			if d == 0 and (u["t"] == "nl" or (u["t"] == "op" and (u["v"] in ["=", ":=", ";"]))):
				break
			if u["t"] == "op" and u["v"] in ["(", "[", "{"]:
				d += 1
			elif u["t"] == "op" and u["v"] in [")", "]", "}"]:
				d -= 1
			k += 1
		var target := "__env[\"%s\"]" % nm
		if k < toks.size() and toks[k]["t"] == "op" and toks[k]["v"] in ["=", ":="]:
			edits.append([int(t["at"]), int(toks[k]["end"]), target + " ="])
		else:
			var e: int = int(toks[k - 1]["end"])
			edits.append([int(t["at"]), e, target + " = null"])
	# every use of a workspace name
	for i in toks.size():
		var t: Dictionary = toks[i]
		if t["t"] != "n" or not names.has(str(t["v"])):
			continue
		if i > 0 and ((toks[i - 1]["t"] == "op" and toks[i - 1]["v"] == ".") or (toks[i - 1]["t"] == "n" and toks[i - 1]["v"] in ["var", "const", "for", "func", "signal", "class", "enum"])):
			continue
		if edits.any(func(e): return int(t["at"]) >= int(e[0]) and int(t["at"]) < int(e[1])):
			continue
		edits.append([int(t["at"]), int(t["end"]), "__env[\"%s\"]" % t["v"]])
	# the last statement's value
	if not starts.is_empty():
		var s: int = starts[-1]
		var t: Dictionary = toks[s]
		var value: bool = not (t["t"] == "n" and t["v"] in STATEMENTS)
		var d2 := 0
		var k2 := s
		while value and k2 < toks.size():
			var u: Dictionary = toks[k2]
			if d2 == 0 and (u["t"] == "nl" or (u["t"] == "op" and u["v"] == ";")):
				break
			if u["t"] == "op":
				if u["v"] in ["(", "[", "{"]:
					d2 += 1
				elif u["v"] in [")", "]", "}"]:
					d2 -= 1
				elif d2 == 0 and (u["v"] in ASSIGN or u["v"] == ":"):
					value = false
			k2 += 1
		if value:
			edits.append([int(t["at"]), int(t["at"]), "return "])
	edits.sort_custom(func(a, b): return int(a[0]) > int(b[0]) or (int(a[0]) == int(b[0]) and int(a[1]) > int(b[1])))
	var out := src
	for e in edits:
		out = out.substr(0, int(e[0])) + str(e[2]) + out.substr(int(e[1]))
	return out


## GDScript's tokens, enough to read statements: {t (n name, num, str, op, cm comment, nl), v, at, end (offsets), col
## (the column it starts at), line (0-based)}. A backslash line continuation is no line end.
static func tokens(src: String) -> Array:
	var out: Array = []
	var n := src.length()
	var i := 0
	var line := 0
	var ls := 0   # (the line's start)
	while i < n:
		var c := src[i]
		if c == "\n":
			out.append({"t": "nl", "v": "", "at": i, "end": i + 1, "col": i - ls, "line": line})
			line += 1
			i += 1
			ls = i
			continue
		if c == " " or c == "\t" or c == "\r":
			i += 1
			continue
		if c == "\\" and i + 1 < n and src[i + 1] == "\n":
			i += 2
			line += 1
			ls = i
			continue
		var at := i
		if c == "#":
			var e := src.find("\n", i)
			i = n if e < 0 else e
			out.append({"t": "cm", "v": src.substr(at, i - at), "at": at, "end": i, "col": at - ls, "line": line})
			continue
		var qi := i
		if (c == "&" or c == "^" or c == "r") and i + 1 < n and (src[i + 1] == "\"" or src[i + 1] == "'") \
				and not (c == "r" and i > 0 and _name_char(src[i - 1])):
			qi = i + 1
		if src[qi] == "\"" or src[qi] == "'":
			var q := src[qi]
			var col0 := at - ls
			var l0 := line
			if src.substr(qi, 3) == q + q + q:
				q = q + q + q
			var k := qi + q.length()
			while k < n and src.substr(k, q.length()) != q:
				if src[k] == "\\" and qi == i:
					k += 1
				elif src[k] == "\n":
					line += 1
					ls = k + 1
				k += 1
			i = mini(n, k + q.length())
			out.append({"t": "str", "v": src.substr(at, i - at), "at": at, "end": i, "col": col0, "line": l0})
			continue
		if _name_char(c) and not (c >= "0" and c <= "9"):
			while i < n and _name_char(src[i]):
				i += 1
			out.append({"t": "n", "v": src.substr(at, i - at), "at": at, "end": i, "col": at - ls, "line": line})
			continue
		if c >= "0" and c <= "9":
			while i < n and (_name_char(src[i]) or (src[i] == "." and i + 1 < n and src[i + 1] >= "0" and src[i + 1] <= "9")):
				i += 1
			out.append({"t": "num", "v": src.substr(at, i - at), "at": at, "end": i, "col": at - ls, "line": line})
			continue
		var op := c
		if src.substr(i, 3) in OPS3:
			op = src.substr(i, 3)
		elif src.substr(i, 2) in OPS2:
			op = src.substr(i, 2)
		i += op.length()
		out.append({"t": "op", "v": op, "at": at, "end": i, "col": at - ls, "line": line})
	return out


static func _name_char(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_" or c.unicode_at(0) > 127


## The compile errors of a file's text (GDScript, or Proteas - translated first) - [[message, line (1-based)]...],
## [] when it compiles. Compiled on the side (a scratch copy: the loaded script untouched).
static func check(src: String, path := "") -> Array:
	var r: Dictionary = P.translate(src)
	if str(r["error"]) != "":
		return [[str(r["error"]), int(r["line"]) + 1]]
	var LL: GDScript = load("res://scripts/core/live_link.gd")
	var s := GDScript.new()
	s.source_code = LL.trial_source(str(r["text"]))
	if path != "":
		s.take_over_path(path.get_basename() + ".gd::proteas_check")
	_listen(true)
	var e := s.reload()
	var errs := _listen(false)
	if e == OK:
		return []
	if errs.is_empty():
		return [["doesn't compile (%s)" % error_string(e), -1]]
	return errs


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


## The logger let go (at quit: a script logger still in place when the scripts are freed crashes the exit).
static func unhook() -> void:
	if _catch != null:
		OS.remove_logger(_catch)
		_catch = null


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
		for bt in script_backtraces if not function.ends_with("reload") else []:   # (a compile error: its own line)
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
		var r: Dictionary = P.translate(src)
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


## A debugged run of `path` on a worker (breakpoints: MorpheasDebug.breakpoints, its lines the file's - a .cpc's and
## its translation's the same). -> {task, error}; then each frame: MorpheasDebug.is_stopped() / .at, resume(...);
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
