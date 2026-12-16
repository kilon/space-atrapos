class_name MorpheasShader
extends RefCounted
## Morpheas's shaders: the .gdshader and .gdshaderinc files open in its code editor
## (MorpheasCode), coloured, completed and outlined as shader code (the statics
## below), and live - each edit (after DEBOUNCE s of quiet) compiled on a worker
## into a new Shader of its own (the game's resource untouched till Ctrl+S) and put
## on the preview's materials that use that shader, or include an edited
## .gdshaderinc - only those, each as a copy (the game's shared materials stay as
## they are). The copy's code has its includes inlined (flatten: the edited texts,
## and a map of each line back to its file and line - Godot 4.7 reports an error in
## a shader that includes files at its #include line, not its own). The compiler's
## errors come in through a Logger and are marked on their lines; a shader that
## doesn't compile leaves the last good one in the preview.
## Also: where a material's parameter comes from, to write an edit back (a
## literal in the generator's code - set_shader_parameter("c", Color(...)), a
## const, a preload path - or a uniform's default in the shader).
##
##   var live := MorpheasShader.new()
##   live.code = code; live.roots = func(): return [view.root]
##   code.edited -> live.edited(path); each frame live.poll(); a build shown -> live.apply()

const EXT := ["gdshader", "gdshaderinc"]
const DEBOUNCE := 0.3

## path -> Shader: the edited code's last good compile (what the preview's copies run).
var live := {}
## The code editor (its texts, its error gutters); the preview's nodes to walk (a Callable -> [Node]).
var code: MorpheasCode
var roots: Callable
## A word for the screen's note bar (Callable(String)).
var say: Callable

var _want := false
var _due := 0
var _task := -1
var _out := {}
var _includers := {}   # include path -> [shader paths that include it] (the game's, scanned once)

static var _lock := Mutex.new()
static var _err_lock := Mutex.new()
static var _thread := -1
static var _errs: Array = []        # [file, line, message] of the compile running
static var _logger: Capture


static func is_shader(path: String) -> bool:
	return path.get_extension() in EXT


# --- Live -------------------------------------------------------------------------------------

## A shader file's text changed (typed, reverted, rewritten by the inspector): a compile soon.
func edited(_path: String) -> void:
	_want = true
	_due = Time.get_ticks_msec() + int(DEBOUNCE * 1000.0)


func busy() -> bool:
	return _want or _task >= 0


## Each frame: a finished compile applied, a due one started.
func poll() -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_finish(_out)
	if _want and _task < 0 and Time.get_ticks_msec() >= _due:
		_start()


## (Leaving) the compile waited for as it finishes, never blocking.
func stop() -> void:
	MorpheasBuild.wait_later(_task)
	_task = -1


## The game's own text of a shader file (its loaded resource: what the game runs now).
static func game_text(path: String) -> String:
	if not ResourceLoader.exists(path):
		return ""
	var r: Resource = load(path)
	if r is Shader:
		return (r as Shader).code
	if r is ShaderInclude:
		return (r as ShaderInclude).code
	return ""


## The shader files open whose text isn't the game's: {path: text}.
func edited_files() -> Dictionary:
	var out := {}
	if code == null:
		return out
	for p in code.order:
		if is_shader(p):
			var t := code.text_of(p)
			if t != game_text(p):
				out[p] = t
	return out


func _text(p: String) -> String:
	return code.text_of(p) if code and code.docs.has(p) else FileAccess.get_file_as_string(EditTarget.read_path(p))


func _start() -> void:
	_want = false
	var edits := edited_files()
	var incs: Array = edits.keys().filter(func(p): return str(p).ends_with(".gdshaderinc"))
	# The shaders to compile: the edited ones, and every one the preview uses (or, for an
	# include nobody in the preview uses, one of the game's) that includes an edited include.
	var targets := {}
	for p in edits:
		if str(p).ends_with(".gdshader"):
			targets[p] = true
	var used := used_shaders()
	for s in used:
		if not incs.is_empty() and includes_any(s, incs):
			targets[s] = true
	for i in incs:
		if not targets.keys().any(func(s): return includes_any(s, [i])):
			var by := includers_of(i)
			if not by.is_empty():
				targets[by[0]] = true
	for p in live.keys():
		if not targets.has(p):
			live.erase(p)   # (back to the game's: no longer edited)
	var job := {"shaders": {}, "files": incs.duplicate()}
	for s in targets:
		job["shaders"][s] = flatten(s, _text(s), _text)
	if job["shaders"].is_empty():
		_out = {"shaders": {}, "errors": {}, "files": incs}
		_finish(_out)
		return
	var out := {}
	_out = out
	_task = WorkerThreadPool.add_task(func(): out.merge(compile_set(job)), false, "morpheas shader")


func _finish(out: Dictionary) -> void:
	var bad: Array = []
	for s in out.get("shaders", {}):
		var sh: Variant = out["shaders"][s]
		if sh is Shader:
			live[s] = sh
		else:
			bad.append(s)
	# Errors on their lines: every file compiled (or copied) gets its list, empty if clean.
	var errs: Dictionary = out.get("errors", {})
	var files: Array = (out.get("shaders", {}) as Dictionary).keys() + (out.get("files", []) as Array)
	for f in files:
		if code:
			code.set_errors(str(f), errs.get(f, []))
	for f in errs:
		if code and not f in files:
			code.set_errors(str(f), errs[f])
	var n := apply()
	if say.is_valid():
		if not bad.is_empty():
			var first := ""
			for f in errs:
				if not (errs[f] as Array).is_empty():
					first = "%s line %d: %s" % [str(f).get_file(), int(errs[f][0][0]), str(errs[f][0][1])]
					break
			say.call("the shader doesn't compile (%s) - the preview keeps the last that did" % (first if first != "" else (bad[0] as String).get_file()))
		elif not (out.get("shaders", {}) as Dictionary).is_empty():
			say.call("shader compiled in %d ms - on %d material(s) of the preview" % [int(out.get("ms", 0.0)), n])


## The live shaders put on the preview's materials (copies: the game's stay as they are), and
## materials whose shader is no longer edited given the game's back. Returns how many run edited code.
func apply() -> int:
	var n := 0
	var copies := {}
	for r in _roots():
		for slot in slots(r):
			var m: Material = slot[3]
			var sm := m as ShaderMaterial
			if sm == null or sm.shader == null:
				continue
			var path := str(sm.get_meta("morpheas_shader_path", sm.shader.resource_path))
			if path == "":
				continue
			var want: Shader = live.get(path)
			if want == null:
				if sm.has_meta("morpheas_shader_path") and sm.shader.resource_path != path and ResourceLoader.exists(path):
					sm.shader = load(path)   # (reverted or saved: the game's again)
				continue
			n += 1
			if sm.shader == want:
				continue
			if not sm.has_meta("morpheas_copy"):
				if not copies.has(sm):
					var c := sm.duplicate() as ShaderMaterial
					c.set_meta("morpheas_copy", true)
					c.set_meta("morpheas_orig", sm)
					copies[sm] = c
				sm = copies[sm]
				set_slot(slot, sm)
			sm.set_meta("morpheas_shader_path", path)
			sm.shader = want
	return n


func _roots() -> Array:
	if roots.is_valid():
		return (roots.call() as Array).filter(func(x): return x is Node and is_instance_valid(x))
	return []


## Every material slot under `root`: [node, kind ("override", "surface", "canvas", "sky"), index, material].
static func slots(root: Node) -> Array:
	var out: Array = []
	var all: Array = [root]
	all.append_array(root.find_children("*", "", true, false))
	for n in all:
		if n is GeometryInstance3D:
			var g := n as GeometryInstance3D
			if g.material_override:
				out.append([g, "override", -1, g.material_override])
				continue
			if g is MeshInstance3D and (g as MeshInstance3D).mesh:
				var mi := g as MeshInstance3D
				for i in mi.mesh.get_surface_count():
					var m := mi.get_surface_override_material(i)
					if m == null:
						m = mi.mesh.surface_get_material(i)
					if m:
						out.append([mi, "surface", i, m])
		elif n is CanvasItem and (n as CanvasItem).material:
			out.append([n, "canvas", -1, (n as CanvasItem).material])
		elif n is WorldEnvironment and (n as WorldEnvironment).environment and (n as WorldEnvironment).environment.sky:
			var sky := (n as WorldEnvironment).environment.sky
			if sky.sky_material:
				out.append([n, "sky", -1, sky.sky_material])
	return out


static func set_slot(slot: Array, m: Material) -> void:
	var n: Node = slot[0]
	match str(slot[1]):
		"override":
			(n as GeometryInstance3D).material_override = m
		"surface":
			(n as MeshInstance3D).set_surface_override_material(int(slot[2]), m)
		"canvas":
			(n as CanvasItem).material = m
		"sky":
			(n as WorldEnvironment).environment.sky.sky_material = m


## The shader files the preview's materials use (the game's paths).
func used_shaders() -> Array:
	var out: Array = []
	for r in _roots():
		for slot in slots(r):
			var sm := slot[3] as ShaderMaterial
			if sm and sm.shader:
				var p := str(sm.get_meta("morpheas_shader_path", sm.shader.resource_path))
				if p != "" and not p in out:
					out.append(p)
	return out


## Whether shader file `s` includes (at any depth) one of `incs`.
func includes_any(s: String, incs: Array, seen := {}) -> bool:
	if seen.has(s):
		return false
	seen[s] = true
	for i in includes_of(_text(s)):
		if i in incs or includes_any(i, incs, seen):
			return true
	return false


## The game's shaders (res://shaders) that include `inc` (at any depth).
func includers_of(inc: String) -> Array:
	if _includers.is_empty():
		var files: Array = []
		_scan(["res://shaders"], files)
		for f in files:
			for i in includes_of(FileAccess.get_file_as_string(f)):
				if not _includers.has(i):
					_includers[i] = []
				_includers[i].append(f)
	var out: Array = []
	var todo: Array = [inc]
	while not todo.is_empty():
		var i: String = todo.pop_back()
		for f in _includers.get(i, []):
			if str(f).ends_with(".gdshader"):
				if not f in out:
					out.append(f)
			elif not f in todo:
				todo.append(f)
	return out


static func _scan(dirs: Array, out: Array) -> void:
	for d in dirs:
		var da := DirAccess.open(d)
		if da == null:
			continue
		for f in da.get_files():
			if f.get_extension() in EXT:
				out.append(str(d).path_join(f))
		for s in da.get_directories():
			if not s.begins_with("."):
				_scan([str(d).path_join(s)], out)


## The paths a shader's text includes (`#include "res://..."`).
static func includes_of(text: String) -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("(?m)^\\s*#include\\s+\"([^\"]+)\"")
	for m in re.search_all(text):
		out.append(m.get_string(1))
	return out


## Shader `path`'s code (`text`) with its includes inlined, as the preprocessor would (their texts by
## `text_of`: the edited ones): [code, map - each line's [file, line]].
static func flatten(path: String, text: String, text_of: Callable, depth := 0) -> Array:
	var out := PackedStringArray()
	var map: Array = []
	var re := RegEx.create_from_string("^\\s*#include\\s+\"([^\"]+)\"")
	var lines := text.split("\n")
	for i in lines.size():
		var m := re.search(lines[i])
		if m and depth < 8:
			var inc := m.get_string(1)
			var sub := flatten(inc, str(text_of.call(inc)), text_of, depth + 1)
			out.append_array((sub[0] as String).split("\n"))
			map.append_array(sub[1])
			continue
		out.append(lines[i])
		map.append([path, i + 1])
	return ["\n".join(out), map]


# --- Compiling (any thread) -------------------------------------------------------------------

## The job {shaders: {path: [code, map] (flatten's)}} compiled, each shader a new Shader -
## {shaders: {path: Shader or null}, errors: {file: [[line, message]...]}, files (the job's), ms}.
## One at a time (the Logger knows whose errors are whose).
static func compile_set(job: Dictionary) -> Dictionary:
	install_logger()
	var t0 := Time.get_ticks_usec()
	_lock.lock()
	var out := {"shaders": {}, "errors": {}, "files": job.get("files", [])}
	for s in job.get("shaders", {}):
		var fl: Array = job["shaders"][s]
		var r := compile_one(str(s), str(fl[0]), fl[1])
		out["shaders"][s] = r[0]
		for e in r[1]:
			var f := str(e[0])
			if not out["errors"].has(f):
				out["errors"][f] = []
			if not (out["errors"][f] as Array).any(func(x): return int(x[0]) == int(e[1]) and str(x[1]) == str(e[2])):
				out["errors"][f].append([int(e[1]), str(e[2])])
	_lock.unlock()
	out["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	return out


## One shader's code (as file `path`) compiled: [Shader or null, [[file, line, message]...]].
## (Call it under _lock, or through compile_set.)
static func compile_one(path: String, text: String, map: Array = []) -> Array:
	_err_lock.lock()
	_errs = []
	_thread = OS.get_thread_caller_id()
	_err_lock.unlock()
	var sh := Shader.new()
	sh.code = text
	sh.get_shader_uniform_list()   # (its parameters: after the compile, whichever thread runs it)
	_err_lock.lock()
	_thread = -1
	var got := _errs.duplicate()
	_err_lock.unlock()
	var errs: Array = []
	var failed := false
	for e in got:
		if str(e[0]) == "*failed*":
			failed = true
			continue
		var f := str(e[0])
		var l := int(e[1])
		if f == "" and l >= 1 and l <= map.size():
			f = str(map[l - 1][0])   # (the flattened line back to its file and line)
			l = int(map[l - 1][1])
		errs.append([path if f == "" else f, l, str(e[2])])
	if failed or not errs.is_empty():
		if errs.is_empty():
			errs = [[path, 1, "doesn't compile"]]
		return [null, errs]
	sh.set_meta("morpheas_shader_path", path)
	return [sh, []]


## The logger let go (at quit: a script logger still in place when the scripts are freed crashes the exit).
static func uninstall_logger() -> void:
	if _logger != null:
		OS.remove_logger(_logger)
		_logger = null


static func install_logger() -> void:
	if _logger == null:
		_logger = Capture.new()
		OS.add_logger(_logger)


static func _note(file: String, line: int, msg: String) -> void:
	_err_lock.lock()
	if _thread >= 0:   # (any thread: the RenderingServer may compile it on its own - the main one - while the worker waits)
		_errs.append([file, line, msg])
	_err_lock.unlock()


class Capture extends Logger:
	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if MorpheasShader._thread < 0:
			return
		if function == "" and code != "":
			MorpheasShader._note(file, line, code)   # (the shader compiler's: its file - "" the main one - and line)
		elif rationale.contains("Shader compilation failed"):
			MorpheasShader._note("*failed*", 0, rationale)


# --- Writing a parameter back where it comes from -----------------------------------------------

## A value as shader code for a uniform of `type` ("" if it has no literal).
static func glsl_literal(v: Variant, type: String) -> String:
	var f := func(x: float) -> String:
		var t := str(snappedf(x, 0.0001))
		return t if t.contains(".") or t.contains("e") else t + ".0"
	match type:
		"float":
			return f.call(float(v)) if v is float or v is int else ""
		"int", "uint":
			return str(int(v)) if v is float or v is int else ""
		"bool":
			return str(bool(v)).to_lower() if v is bool else ""
		"vec2":
			if v is Vector2:
				return "vec2(%s, %s)" % [f.call(v.x), f.call(v.y)]
		"vec3":
			if v is Color:
				return "vec3(%s, %s, %s)" % [f.call(v.r), f.call(v.g), f.call(v.b)]
			if v is Vector3:
				return "vec3(%s, %s, %s)" % [f.call(v.x), f.call(v.y), f.call(v.z)]
		"vec4":
			if v is Color:
				return "vec4(%s, %s, %s, %s)" % [f.call(v.r), f.call(v.g), f.call(v.b), f.call(v.a)]
			if v is Vector4:
				return "vec4(%s, %s, %s, %s)" % [f.call(v.x), f.call(v.y), f.call(v.z), f.call(v.w)]
	return ""


## Uniform `name`'s declaration in shader `text` with its default now `v`: [line (1-based), text] or [].
static func rewrite_uniform_default(text: String, name: String, v: Variant) -> Array:
	var re := RegEx.create_from_string("^(\\s*(?:global\\s+|instance\\s+)?uniform\\s+(?:(?:lowp|mediump|highp)\\s+)?(\\w+)\\s+" + name + "\\b\\s*(?::[^=;]*)?)(?:=\\s*([^;]+?)\\s*)?(;.*)$")
	var lines := text.split("\n")
	for i in lines.size():
		var m := re.search(lines[i])
		if m:
			var lit := glsl_literal(v, m.get_string(2))
			if lit == "":
				return []
			var head := m.get_string(1)
			if not head.ends_with(" "):
				head += " "
			return [i + 1, head + "= " + lit + m.get_string(4)]
	return []


## Where a material's parameter `name` is set in the generator's code `src`:
## `set_shader_parameter("name", X)` (kind "shader") or `.name = X` (kind "std") on one line -
## [line index, from, to, X] - or why not (a String: "not set in this file's code", several places).
static func locate_code_param(src: String, kind: String, name: String) -> Variant:
	var re: RegEx
	if kind == "shader":
		re = RegEx.create_from_string("set_shader_parameter\\(\\s*&?[\"']" + name + "[\"']\\s*,\\s*")
	else:
		re = RegEx.create_from_string("\\." + name + "\\s*=\\s*(?!=)")
	var lines := src.split("\n")
	var hits: Array = []
	for i in lines.size():
		if lines[i].strip_edges().begins_with("#"):
			continue
		var m := re.search(lines[i])
		if m:
			hits.append([i, m])
	if hits.is_empty():
		return NOT_IN_CODE
	if hits.size() > 1:
		return "set in %d places of the code (lines %s): edit it there" % [hits.size(), ", ".join(hits.map(func(h): return str(int(h[0]) + 1)))]
	var i: int = hits[0][0]
	var from: int = (hits[0][1] as RegExMatch).get_end()
	var to := _arg_end(lines[i], from, kind == "shader")
	return [i, from, to, lines[i].substr(from, to - from).strip_edges()]


const NOT_IN_CODE := "not set in this file's code"


## Whether the value set at `loc` (locate_code_param's) can be rewritten: "" yes, else why not.
static func code_arg_writable(src: String, arg: String, texture: bool) -> String:
	var num := "\\s*-?\\d+(?:\\.\\d*)?(?:e-?\\d+)?\\s*"
	if texture:
		if RegEx.create_from_string("^(preload|load)\\(\\s*\"[^\"]*\"\\s*\\)$").search(arg):
			return ""
		if arg.is_valid_identifier() and RegEx.create_from_string("(?m)^\\s*(?:static\\s+)?(?:const|var)\\s+" + arg + "\\s*(?::\\s*[A-Za-z_][\\w.]*\\s*)?:?=\\s*(?:pre)?load\\(").search(src):
			return ""
		return "the texture comes from code (%s), not a file's path" % arg.left(48)
	if RegEx.create_from_string("^(?:" + num + "|true|false|\"[^\"]*\"|(?:Color|Vector2|Vector3|Vector4)\\((?:" + num + "(?:," + num + ")*)?\\))$").search(arg):
		return ""
	if arg.is_valid_identifier() and RegEx.create_from_string("(?m)^\\s*(?:static\\s+)?const\\s+" + arg + "\\b").search(src):
		return ""
	return "set by code that isn't a plain value (%s)" % arg.left(48)


## Parameter `name` written as `v` where the code sets it: [line (1-based), new text] or why not (a String).
static func rewrite_code_param(src: String, kind: String, name: String, v: Variant) -> Variant:
	var loc: Variant = locate_code_param(src, kind, name)
	if loc is String:
		return loc
	var lines := src.split("\n")
	var i: int = loc[0]
	var from: int = loc[1]
	var to: int = loc[2]
	var arg: String = loc[3]
	var line: String = lines[i]
	var lit := _replacement(arg, v)
	if lit != "":
		return [i + 1, line.substr(0, from) + lit + line.substr(from + line.substr(from, to - from).rstrip(" \t").length())]
	if arg.is_valid_identifier():
		if v is Texture:
			return _rewrite_const_path(src, arg, v)
		var rc := MorpheasInspect.rewrite_const(src, arg, v)
		if not rc.is_empty():
			return rc
		return "set from %s, not a one-line literal: edit it in the code" % arg
	if v is Texture and (v as Texture).resource_path == "":
		return "a texture made by code has no file to write into the code"
	return "set by code that isn't a plain value (%s): edit it there" % arg.left(48)


## The end of the argument starting at `from` (before its `)` / `,` - or the line's end, or a comment).
static func _arg_end(line: String, from: int, in_call: bool) -> int:
	var depth := 0
	var q := ""
	var i := from
	while i < line.length():
		var ch := line[i]
		if q != "":
			if ch == "\\":
				i += 1
			elif ch == q:
				q = ""
		elif ch == "\"" or ch == "'":
			q = ch
		elif ch in "([{":
			depth += 1
		elif ch in ")]}":
			if depth == 0:
				return i
			depth -= 1
		elif ch == "," and depth == 0 and in_call:
			return i
		elif ch == "#" and depth == 0:
			return i
		i += 1
	var e := line.length()
	while e > from and line[e - 1] == " ":
		e -= 1
	return e


## A plain value's text with `v` in its place ("" if `arg` isn't one): numbers, booleans,
## Color(...) / Vector2/3(...) of numbers, strings, preload / load of a texture path.
static func _replacement(arg: String, v: Variant) -> String:
	var num := "\\s*-?\\d+(?:\\.\\d*)?(?:e-?\\d+)?\\s*"
	if v is Texture:
		var p := (v as Texture).resource_path
		var rp := RegEx.create_from_string("^(preload|load)\\(\\s*\"[^\"]*\"\\s*\\)$")
		if p != "" and p.begins_with("res://") and rp.search(arg):
			return "%s(\"%s\")" % [rp.search(arg).get_string(1), p]
		return ""
	var plain := RegEx.create_from_string("^(?:" + num + "|true|false|\"[^\"]*\"|(?:Color|Vector2|Vector3|Vector4)\\((?:" + num + "(?:," + num + ")*)?\\))$")
	if not plain.search(arg):
		return ""
	if v is Vector4:
		return "Vector4(%s, %s, %s, %s)" % [v.x, v.y, v.z, v.w]
	return MorpheasInspect.literal(v)


static func _rewrite_const_path(src: String, name: String, v: Texture) -> Variant:
	var re := RegEx.create_from_string("^(\\s*(?:static\\s+)?(?:const|var)\\s+" + name + "\\s*(?::\\s*[A-Za-z_][\\w.]*\\s*)?:?=\\s*)((?:pre)?load)\\(\\s*\"[^\"]*\"\\s*\\)(.*)$")
	var lines := src.split("\n")
	for i in lines.size():
		var m := re.search(lines[i])
		if m:
			if v.resource_path == "" or not v.resource_path.begins_with("res://"):
				return "a texture made at run time has no path to write"
			return [i + 1, "%s%s(\"%s\")%s" % [m.get_string(1), m.get_string(2), v.resource_path, m.get_string(3)]]
	return "set from %s, not a preload of a file: edit it in the code" % name


# --- The editor: colours, completion, outline, definitions --------------------------------------

const KEYWORDS := ["shader_type", "render_mode", "uniform", "varying", "const", "in", "out", "inout", "if", "else", "for", "while", "do",
	"switch", "case", "default", "break", "continue", "return", "discard", "struct", "global", "instance", "group_uniforms", "precision",
	"lowp", "mediump", "highp", "flat", "smooth", "true", "false", "#include", "#define", "#ifdef", "#ifndef", "#if", "#else", "#elif", "#endif", "#undef"]
const TYPES := ["void", "bool", "bvec2", "bvec3", "bvec4", "int", "ivec2", "ivec3", "ivec4", "uint", "uvec2", "uvec3", "uvec4", "float", "vec2",
	"vec3", "vec4", "mat2", "mat3", "mat4", "sampler2D", "isampler2D", "usampler2D", "sampler2DArray", "isampler2DArray", "usampler2DArray",
	"sampler3D", "isampler3D", "usampler3D", "samplerCube", "samplerCubeArray", "samplerExternalOES"]
const HINTS := ["source_color", "hint_range", "hint_normal", "hint_default_white", "hint_default_black", "hint_default_transparent",
	"hint_anisotropy", "hint_roughness_r", "hint_roughness_g", "hint_roughness_b", "hint_roughness_a", "hint_roughness_normal",
	"hint_roughness_gray", "hint_screen_texture", "hint_depth_texture", "hint_normal_roughness_texture", "filter_nearest", "filter_linear",
	"filter_nearest_mipmap", "filter_linear_mipmap", "filter_nearest_mipmap_anisotropic", "filter_linear_mipmap_anisotropic",
	"repeat_enable", "repeat_disable", "instance_index", "hint_enum", "spatial", "canvas_item", "particles", "sky", "fog",
	"unshaded", "cull_disabled", "cull_back", "cull_front", "blend_mix", "blend_add", "blend_mul", "depth_draw_opaque", "depth_draw_always",
	"depth_draw_never", "depth_prepass_alpha", "depth_test_disabled", "world_vertex_coords", "skip_vertex_transform", "diffuse_burley",
	"diffuse_lambert", "specular_schlick_ggx", "specular_disabled", "shadows_disabled", "ambient_light_disabled", "fog_disabled",
	"vertex_lighting", "use_half_res_pass", "use_quarter_res_pass"]
const BUILTINS := ["VERTEX", "NORMAL", "TANGENT", "BINORMAL", "UV", "UV2", "COLOR", "ALBEDO", "ALPHA", "ALPHA_SCISSOR_THRESHOLD",
	"ALPHA_HASH_SCALE", "METALLIC", "ROUGHNESS", "SPECULAR", "EMISSION", "NORMAL_MAP", "NORMAL_MAP_DEPTH", "RIM", "RIM_TINT",
	"CLEARCOAT", "CLEARCOAT_ROUGHNESS", "ANISOTROPY", "ANISOTROPY_FLOW", "AO", "AO_LIGHT_AFFECT", "SSS_STRENGTH", "BACKLIGHT",
	"TIME", "PI", "TAU", "E", "INSTANCE_CUSTOM", "INSTANCE_ID", "VERTEX_ID", "MODEL_MATRIX", "MODEL_NORMAL_MATRIX", "VIEW_MATRIX",
	"INV_VIEW_MATRIX", "PROJECTION_MATRIX", "INV_PROJECTION_MATRIX", "MODELVIEW_MATRIX", "CAMERA_POSITION_WORLD",
	"CAMERA_DIRECTION_WORLD", "NODE_POSITION_WORLD", "NODE_POSITION_VIEW", "FRAGCOORD", "FRONT_FACING", "SCREEN_UV", "POINT_SIZE",
	"POSITION", "VIEW", "LIGHT", "LIGHT_COLOR", "LIGHT_IS_DIRECTIONAL", "ATTENUATION", "DIFFUSE_LIGHT", "SPECULAR_LIGHT", "CUSTOM0",
	"CUSTOM1", "CUSTOM2", "CUSTOM3", "EYEDIR", "SKY_COORDS", "RADIANCE", "AT_CUBEMAP_PASS", "AT_HALF_RES_PASS", "AT_QUARTER_RES_PASS",
	"HALF_RES_COLOR", "QUARTER_RES_COLOR", "LIGHT0_DIRECTION", "LIGHT0_ENERGY", "LIGHT0_COLOR", "LIGHT0_ENABLED", "LIGHT0_SIZE",
	"TEXTURE", "TEXTURE_PIXEL_SIZE", "SCREEN_PIXEL_SIZE", "SCREEN_TEXTURE", "VIEWPORT_SIZE", "OUTPUT_IS_SRGB", "DEPTH", "VELOCITY",
	"ACTIVE", "RESTART", "LIFETIME", "TRANSFORM", "NUMBER", "INDEX", "DELTA", "WORLD_POSITION", "OBJECT_POSITION", "UVW", "SIZE",
	"SDF", "DENSITY", "fragment", "vertex", "light", "start", "process"]
const FUNCS := ["radians", "degrees", "sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh",
	"pow", "exp", "log", "exp2", "log2", "sqrt", "inversesqrt", "abs", "sign", "floor", "trunc", "round", "roundEven", "ceil", "fract",
	"mod", "modf", "min", "max", "clamp", "mix", "step", "smoothstep", "isnan", "isinf", "fma", "floatBitsToInt", "floatBitsToUint",
	"intBitsToFloat", "uintBitsToFloat", "length", "distance", "dot", "cross", "normalize", "reflect", "refract", "faceforward",
	"matrixCompMult", "outerProduct", "transpose", "determinant", "inverse", "lessThan", "greaterThan", "lessThanEqual",
	"greaterThanEqual", "equal", "notEqual", "any", "all", "not", "textureSize", "texture", "textureProj", "textureLod",
	"textureProjLod", "textureGrad", "textureProjGrad", "texelFetch", "textureGather", "textureQueryLod", "textureQueryLevels",
	"dFdx", "dFdy", "fwidth", "packHalf2x16", "unpackHalf2x16", "packUnorm2x16", "unpackUnorm2x16", "packSnorm4x8", "unpackSnorm4x8",
	"bitfieldExtract", "bitfieldInsert", "bitCount", "findLSB", "findMSB"]


## The colours (the theme's, as the GDScript's): keywords amber, types pale gold, built-ins
## and render modes the heading colour, numbers blue, comments dim.
static func highlighter() -> CodeHighlighter:
	var hl := CodeHighlighter.new()
	hl.number_color = NeonTheme.INFO
	hl.symbol_color = Color(UI.TEXT_DIM, 0.95)
	hl.function_color = NeonTheme.HEAD.lightened(0.2)
	hl.member_variable_color = NeonTheme.TEXT
	hl.add_color_region("//", "", Color(UI.TEXT_DIM, 0.62), true)
	hl.add_color_region("/*", "*/", Color(UI.TEXT_DIM, 0.62))
	hl.add_color_region("\"", "\"", Color(0.62, 0.86, 0.5))
	for k in KEYWORDS:
		if not k.begins_with("#"):
			hl.add_keyword_color(k, NeonTheme.CYAN)
	hl.add_color_region("#", "", NeonTheme.CYAN, true)
	for t in TYPES:
		hl.add_keyword_color(t, NeonTheme.PINK)
	for b in BUILTINS:
		hl.add_keyword_color(b, NeonTheme.HEAD)
	for h in HINTS:
		hl.add_member_keyword_color(h, NeonTheme.PINK.lightened(0.15))
		hl.add_keyword_color(h, NeonTheme.PINK.lightened(0.15))
	return hl


## A shader file's symbols: [{name, kind (func, uniform, varying, const, struct), line, sig}].
static func outline(text: String) -> Array:
	var out: Array = []
	var re_f := RegEx.create_from_string("^(?:\\w+\\s+)?(\\w+)\\s+(\\w+)\\s*\\(([^)]*)\\)\\s*\\{?\\s*$")
	var re_u := RegEx.create_from_string("^\\s*(?:global\\s+|instance\\s+)?(uniform|varying|const)\\s+(?:(?:lowp|mediump|highp|flat|smooth)\\s+)?(\\w+)\\s+(\\w+)")
	var re_s := RegEx.create_from_string("^struct\\s+(\\w+)")
	var lines := text.split("\n")
	for i in lines.size():
		var l: String = lines[i]
		if l.begins_with(" ") or l.begins_with("\t") or l.begins_with("//"):
			continue
		var m := re_u.search(l)
		if m:
			out.append({"name": m.get_string(3), "kind": m.get_string(1), "line": i + 1, "sig": m.get_string(2)})
			continue
		m = re_s.search(l)
		if m:
			out.append({"name": m.get_string(1), "kind": "struct", "line": i + 1, "sig": ""})
			continue
		m = re_f.search(l)
		if m and not m.get_string(1) in ["if", "for", "while", "switch", "return"]:
			out.append({"name": m.get_string(2), "kind": "func", "line": i + 1, "sig": "%s (%s)" % [m.get_string(1), m.get_string(3)]})
	return out


## The symbols of `path`'s text and of what it includes (by `text_of`: the edited texts): [{name, kind, line, sig, path}].
static func symbols(path: String, text: String, text_of: Callable, seen := {}) -> Array:
	if seen.has(path):
		return []
	seen[path] = true
	var out: Array = []
	for s in outline(text):
		s["path"] = path
		out.append(s)
	for i in includes_of(text):
		out.append_array(symbols(i, str(text_of.call(i)), text_of, seen))
	return out


## Completion at the caret: the shader's keywords, types, hints, built-ins and functions, and the
## file's (and its includes') uniforms, functions, varyings, consts and locals.
static func complete(c: CodeEdit, path: String, text_of: Callable) -> void:
	var line := c.get_line(c.get_caret_line())
	var col := c.get_caret_column()
	var s := col
	while s > 0 and (line[s - 1] == "_" or line[s - 1].is_valid_identifier() or line[s - 1].is_valid_int() or line[s - 1] == "#"):
		s -= 1
	var prefix := line.substr(s, col - s).to_lower()
	var seen := {}
	var add := func(kind: int, name: String, insert: String, color: Color) -> void:
		if seen.has(name) or (prefix != "" and not name.to_lower().begins_with(prefix) and not name.to_lower().contains(prefix)):
			return
		seen[name] = true
		c.add_code_completion_option(kind, name, insert, color)
	for sym in symbols(path, c.text, text_of):
		var k: int = CodeEdit.KIND_FUNCTION if sym["kind"] == "func" else (CodeEdit.KIND_CONSTANT if sym["kind"] == "const" else CodeEdit.KIND_MEMBER)
		add.call(k, str(sym["name"]), str(sym["name"]) + ("(" if sym["kind"] == "func" else ""), NeonTheme.HEAD.lightened(0.2) if sym["kind"] == "func" else NeonTheme.TEXT)
	var re_l := RegEx.create_from_string("\\b(?:float|int|uint|bool|[biu]?vec[234]|mat[234])\\s+(\\w+)\\s*[=;,)]")
	for m in re_l.search_all(c.text):
		add.call(CodeEdit.KIND_VARIABLE, m.get_string(1), m.get_string(1), NeonTheme.TEXT)
	for b in BUILTINS:
		add.call(CodeEdit.KIND_CONSTANT, b, b, NeonTheme.HEAD)
	for f in FUNCS:
		add.call(CodeEdit.KIND_FUNCTION, f, f + "(", NeonTheme.HEAD.lightened(0.2))
	for t in TYPES:
		add.call(CodeEdit.KIND_CLASS, t, t, NeonTheme.PINK)
	for k in KEYWORDS:
		add.call(CodeEdit.KIND_PLAIN_TEXT, k, k, NeonTheme.CYAN)
	for h in HINTS:
		add.call(CodeEdit.KIND_PLAIN_TEXT, h, h, NeonTheme.PINK.lightened(0.15))
	c.update_code_completion_options(true)


## Where `word` (at `line`, 0-based, of `text`) is defined: an #include line's file, a function,
## uniform, varying, const or struct of this file or what it includes - [path, line] or [].
static func definition(path: String, text: String, word: String, line: int, text_of: Callable) -> Array:
	var lines := text.split("\n")
	if line >= 0 and line < lines.size():
		var inc := RegEx.create_from_string("^\\s*#include\\s+\"([^\"]+)\"").search(lines[line])
		if inc and FileAccess.file_exists(inc.get_string(1)):
			return [inc.get_string(1), 1]
	for s in symbols(path, text, text_of):
		if str(s["name"]) == word:
			return [str(s["path"]), int(s["line"])]
	return []


## A res:// shader path in a quoted string at (line, col) of a script's code ("" none): Ctrl+click
## on `preload("res://shaders/world/empire.gdshader")` opens the shader.
static func path_at(text_line: String, col: int) -> String:
	var re := RegEx.create_from_string("\"(res://[^\"]+\\.(?:gdshader|gdshaderinc))\"")
	for m in re.search_all(text_line):
		if col >= m.get_start() and col <= m.get_end() and FileAccess.file_exists(m.get_string(1)):
			return m.get_string(1)
	return ""
