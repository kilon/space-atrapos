class_name MorpheasDebug
extends RefCounted
## Morpheas's debugger: in-process, on the build's worker thread. A debug build
## runs the edited generator compiled from an instrumented copy of its source
## (instrument()): before each statement - on the same line, before it, after a
## ";" - a hook call
##     MorpheasDebug.armed(12) and MorpheasDebug.stop(12, {"seed": seed, "m": m}, self); <the statement>
## so line numbers stay the file's own (errors, the gutter, the stack). armed()
## is one look-up (a breakpoint there? stepping?); only when it says so is the
## dictionary of the locals in scope built (params and the `var`s declared above,
## block by block) and stop() called: it counts the hit, checks the condition, and
## stops - the worker waits on a semaphore while the screen (the main thread: the
## frame never waits) shows the stack, the variables, the watches, evaluates, and
## steps or continues. Each function's first line takes a frame token too
##     var __mf7 = MorpheasDebug.enter(&"Body._cetus", 7, self); ...
## whose end (the function returning: the token freed) pops the call stack - so
## step over / out know the depth. A build without breakpoints compiles the plain
## source: full speed. Cancel (stop, a new build, leaving) sets the flag and posts
## the semaphore: the build runs on to its end with every hook off, and is waited for.
## Trace builds (trace_on) record, statement by statement, how many triangles each
## builder object had (a Mesher, a town's Builder, a monster's Body, a plant's M):
## which line made which part (the inspector's Ctrl+click).
## Output: prints, warnings and errors from the build's thread (a Logger), runtime
## errors with their stack - read with drain().

enum { RUN, STEP_INTO, STEP_OVER, STEP_OUT, PAUSE }

## The source being debugged's lines (1-based) with a breakpoint: line -> {cond, hit_at, hits, on}.
static var breakpoints := {}
## A debug build is running (instrumented code may stop).
static var active := false
## Stopped at a hook (the worker waiting); read by the main thread.
static var stopped := false
## Where it stopped: {line, frames: [{fn, line, locals, obj}] (innermost first), reason}.
static var at := {}
## Set by the main thread before it lets the worker go on.
static var mode := RUN
static var step_depth := 0
static var to_line := -1
## Cancelled: every hook off, the worker released.
static var cancel := false
## Record which line made which triangles (see the header).
static var trace_on := false
static var trace: Array = []          # [builder id, triangles, line]
static var _trace_last := {}          # builder id -> triangles at its last record
static var _trace_prev := 0           # the statement before this one
static var _trace_line := {}          # builder id -> the last statement that had it among its locals
static var _frames: Array = []        # Frame tokens, outermost first (the worker's)
static var _dropping := false         # (the stack being let go of: the tokens' ends don't touch it)
static var _bp := PackedByteArray()   # line -> 1: a breakpoint (the fast look-up)
static var _sem := Semaphore.new()
static var _lock := Mutex.new()
## The build's worker thread (OS.get_thread_caller_id): its prints are the asset's output.
static var build_thread := -1
## Runtime errors in a compiled copy's code off the build's thread (the preview playing an animal's
## Rig.step on the main thread): counted, so the preview's animation stops on one (MorpheasAnim).
static var copy_errors := 0
static var _out: Array = []           # [kind, text, line, stack]
static var _logger: Capture


## A frame of the call stack (kept in _frames).
class Frame:
	extends RefCounted
	var fn := ""
	var line := 0
	var locals := {}
	var obj: Object = null


## A function's token (its local): when the function returns it's freed and its frame (and
## any left inside it) popped. (It holds only its depth: the stack holding it would keep it alive.)
class Token:
	extends RefCounted
	var depth := 0

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			MorpheasDebug._pop(depth)


# --- The hooks (called from the instrumented code, on the build's worker) -------------

static func enter(fn: StringName, line: int, obj: Object) -> Token:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		return null   # (a debugged copy's code run by the screen - an animal's Rig.step played in the preview: never on the stack)
	var f := Frame.new()
	f.fn = str(fn)
	f.line = line
	f.obj = obj
	var t := Token.new()
	t.depth = _frames.size()
	_frames.append(f)
	return t


static func _pop(depth: int) -> void:
	if _dropping:
		return
	if depth < _frames.size():
		_frames.resize(depth)   # (it and any inner one left over)


## Stop here? (cheap: only then is the locals' dictionary made)
static func armed(line: int) -> bool:
	if cancel or not active:
		return false
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		return false   # (the main thread never stops: the preview's animation runs the copy's code there - the build's own steps, on the worker, do)
	if not _frames.is_empty():
		(_frames[-1] as Frame).line = line
	if trace_on or mode != RUN or line == to_line:
		return true
	_lock.lock()
	var hit := line < _bp.size() and _bp[line] != 0
	_lock.unlock()
	return hit


static func stop(line: int, locals: Dictionary, obj: Object) -> bool:
	if cancel:
		return true
	if not _frames.is_empty():
		var f: Frame = _frames[-1]
		f.line = line
		f.locals = locals
	if trace_on:
		_trace_rec(line, locals, obj)   # (what changed since the last statement that had the builder in hand: that one's doing)
		_trace_prev = line
	var depth := _frames.size()
	var why := ""
	match mode:
		STEP_INTO:
			why = "step"
		PAUSE:
			why = "paused"
		STEP_OVER:
			if depth <= step_depth:
				why = "step"
		STEP_OUT:
			if depth < step_depth:
				why = "step"
	if line == to_line:
		why = "run to cursor"
	_lock.lock()
	var bp: Dictionary = breakpoints.get(line, {})
	_lock.unlock()
	if not bp.is_empty() and bool(bp.get("on", true)):
		var ok := true
		var cond := str(bp.get("cond", "")).strip_edges()
		if cond != "":
			var r := evaluate(cond, locals, obj)
			ok = r[0] and bool(r[1])
		if ok:
			bp["hits"] = int(bp.get("hits", 0)) + 1
			var want := int(bp.get("hit_at", 0))
			if want <= 0 or int(bp["hits"]) == want:
				why = "breakpoint"
	if why == "":
		return true
	_pause_here(line, why)
	return true


static func _pause_here(line: int, why: String) -> void:
	var frames: Array = []
	for i in range(_frames.size() - 1, -1, -1):
		var f: Frame = _frames[i]
		frames.append({"fn": f.fn, "line": f.line, "locals": f.locals, "obj": f.obj})
	_lock.lock()
	at = {"line": line, "frames": frames, "reason": why, "depth": _frames.size()}
	stopped = true
	_lock.unlock()
	_sem.wait()
	_lock.lock()
	stopped = false
	_lock.unlock()


## (Trace builds; at statement `line`) A builder's triangles changed since its last record: the last statement
## that had it in hand made them (its own frame's - not one of a function it called back into meanwhile:
## a paint scheme's lambda run by the kit while it lofts a hull).
static func _trace_rec(line: int, locals: Dictionary, obj: Object) -> void:
	var seen := {}
	for v in [obj] + locals.values():
		if typeof(v) != TYPE_OBJECT or not is_instance_valid(v) or seen.has(v.get_instance_id()):
			continue
		seen[v.get_instance_id()] = true
		var n := tris_of(v)
		if n < 0:
			continue
		var id: int = v.get_instance_id()
		if int(_trace_last.get(id, 0)) != n:
			_trace_last[id] = n
			trace.append([id, n, int(_trace_line.get(id, _trace_prev))])
		_trace_line[id] = line


## A builder object's triangles so far (-1: not a builder): a Mesher's count, else its index array's.
static func tris_of(v: Object) -> int:
	if not v is RefCounted:
		return -1
	var n = v.get("n")
	if n is int and v.get("st") is RefCounted:   # (a SurfaceTool, or the native code's gatherer)
		return n
	for k in ["idx", "ix"]:
		var a = v.get(k)
		if a is PackedInt32Array:
			return (a as PackedInt32Array).size() / 3
	return -1


# --- The main thread's side ---------------------------------------------------------

## A debug build starts (before its task): `lines` the source's line count.
static func begin(lines: int, with_trace := false) -> void:
	_lock.lock()
	cancel = false
	active = true
	stopped = false
	at = {}
	mode = RUN
	to_line = -1
	trace_on = with_trace
	trace = []
	_trace_last = {}
	_trace_line = {}
	_trace_prev = 0
	_drop_frames()
	for k in breakpoints:
		breakpoints[k]["hits"] = 0
	_sync_bp(lines)
	_lock.unlock()


## Breakpoints changed: the fast table again (under the lock).
static func _sync_bp(lines := -1) -> void:
	var b := PackedByteArray()
	var n := maxi(lines + 2, _bp.size()) if lines >= 0 else _bp.size()
	for k in breakpoints:
		n = maxi(n, int(k) + 2)
	b.resize(n)
	for k in breakpoints:
		if bool(breakpoints[k].get("on", true)):
			b[int(k)] = 1
	_bp = b


static func set_breakpoint(line: int, on: bool, cond := "", hit_at := 0) -> void:
	_lock.lock()
	if on:
		var old: Dictionary = breakpoints.get(line, {})
		breakpoints[line] = {"cond": cond if cond != "" or old.is_empty() else str(old.get("cond", "")),
			"hit_at": hit_at if hit_at > 0 or old.is_empty() else int(old.get("hit_at", 0)), "hits": int(old.get("hits", 0)), "on": true}
	else:
		breakpoints.erase(line)
	_sync_bp()
	_lock.unlock()


static func set_condition(line: int, cond: String, hit_at: int) -> void:
	_lock.lock()
	if breakpoints.has(line):
		breakpoints[line]["cond"] = cond
		breakpoints[line]["hit_at"] = hit_at
	_lock.unlock()


static func clear_breakpoints() -> void:
	_lock.lock()
	breakpoints = {}
	_sync_bp()
	_lock.unlock()


## Lets the stopped worker go on: `how` RUN (continue), STEP_INTO / OVER / OUT, `line` for run to cursor.
static func resume(how: int, line := -1) -> void:
	_lock.lock()
	if not stopped:
		_lock.unlock()
		if how == PAUSE:
			mode = PAUSE   # (stop at the next statement)
		return
	var depth := int(at.get("depth", 0))
	mode = how
	step_depth = depth
	to_line = line
	stopped = false   # (now: not once the worker wakes - a look before then would see the old stop)
	_lock.unlock()
	_sem.post()


## Stop at the next statement (a running debug build).
static func pause() -> void:
	mode = PAUSE


## Every hook off; a waiting worker let go (then wait for its task).
static func cancel_build() -> void:
	_lock.lock()
	cancel = true
	mode = RUN
	var was := stopped
	stopped = false
	_lock.unlock()
	if was:
		_sem.post()


## The build's done (its task waited for).
static func end() -> void:
	_lock.lock()
	active = false
	stopped = false
	trace_on = false
	_drop_frames()
	_lock.unlock()


static func _drop_frames() -> void:
	_dropping = true
	var old := _frames
	_frames = []
	old.clear()
	_dropping = false


static func is_stopped() -> bool:
	_lock.lock()
	var s := stopped
	_lock.unlock()
	return s


## An expression at a paused frame: [ok, value or error message].
static func evaluate(text: String, locals: Dictionary, obj: Object) -> Array:
	var e := Expression.new()
	var names := PackedStringArray()
	for k in locals.keys():
		names.append(str(k))
	if e.parse(text, names) != OK:
		return [false, e.get_error_text()]
	var v: Variant = e.execute(locals.values(), obj, false)
	if e.has_execute_failed():
		return [false, e.get_error_text()]
	return [true, v]


# --- Output: the build thread's prints and errors -----------------------------------

## The logger let go (at quit: a script logger still in place when the scripts are freed crashes the exit).
static func uninstall_logger() -> void:
	if _logger != null:
		OS.remove_logger(_logger)
		_logger = null


static func install_logger() -> void:
	if _logger == null:
		_logger = Capture.new()
		OS.add_logger(_logger)


## Everything said since the last drain: [[kind ("print" / "warning" / "error"), text, line (-1), stack [[file, line, fn]...]]...]
static func drain() -> Array:
	_lock.lock()
	var o := _out
	_out = []
	_lock.unlock()
	return o


static func _say(kind: String, text: String, line: int, stack: Array) -> void:
	_lock.lock()
	if _out.size() < 4000:
		_out.append([kind, text, line, stack])
	_lock.unlock()


class Capture extends Logger:
	func _log_message(message: String, error: bool) -> void:
		if MorpheasDebug.build_thread >= 0 and OS.get_thread_caller_id() == MorpheasDebug.build_thread:
			MorpheasDebug._say("error" if error else "print", message.strip_edges(false, true), -1, [])

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if file.ends_with(MorpheasCompile.SUFFIX) and (code.begins_with("Parse Error") or function.contains("reload") or function.contains("compile")):
			MorpheasCompile._note(line, code.trim_prefix("Parse Error: ") if rationale == "" else rationale)
			return
		var mine := MorpheasDebug.build_thread >= 0 and OS.get_thread_caller_id() == MorpheasDebug.build_thread
		if not mine and not file.ends_with(MorpheasCompile.SUFFIX):
			return
		if not mine and error_type != ERROR_TYPE_WARNING:
			MorpheasDebug.copy_errors += 1
		var stack: Array = []
		for bt in script_backtraces:
			for i in bt.get_frame_count():
				stack.append([bt.get_frame_file(i).replace(MorpheasCompile.SUFFIX, ""), bt.get_frame_line(i), bt.get_frame_function(i)])
		var ln := line if file.ends_with(MorpheasCompile.SUFFIX) else -1
		for s in stack:
			if ln < 0 and str(s[0]) == MorpheasCompile.current_path:
				ln = int(s[1])
		var text := rationale if rationale != "" else code
		if code != "" and rationale != "" and not code.begins_with("Parse Error"):
			text = "%s: %s" % [code, rationale]
		MorpheasDebug._say("warning" if error_type == ERROR_TYPE_WARNING else "error", "%s  (%s:%d %s)" % [text, file.replace(MorpheasCompile.SUFFIX, "").get_file(), line, function], ln, stack)


# --- Instrumenting -------------------------------------------------------------------

## The source's statements: {line (1-based): true} - where a breakpoint can go.
static func statement_lines(src: String) -> Dictionary:
	var out := {}
	for h in _plan(src):
		out[int(h["line"])] = true
	return out


## The source with its hooks (see the header): the same lines, each statement's line
## starting with its hook (and each function's first, its frame token).
static func instrument(src: String) -> String:
	var lines := src.split("\n")
	for h in _plan(src):
		var i: int = int(h["line"]) - 1
		var raw: String = lines[i]
		var ws := raw.length() - raw.lstrip(" \t").length()
		var me := "self" if not h["static"] else "null"
		var pre := ""
		if h["enter"]:
			pre += "var __mf%d = MorpheasDebug.enter(&\"%s\", %d, %s); " % [h["line"], h["fn"], h["line"], me]
		var kv := PackedStringArray()
		for v in h["locals"]:
			kv.append("\"%s\": %s" % [v, v])
		pre += "MorpheasDebug.armed(%d) and MorpheasDebug.stop(%d, {%s}, %s); " % [h["line"], h["line"], ", ".join(kv), me]
		lines[i] = raw.substr(0, ws) + pre + raw.substr(ws)
	return "\n".join(lines)


## Each logical line of the source (a statement and its continuation lines): [{line, end, indent, code}].
## `code`: its text with strings blanked and comments cut (continuations joined).
static func _logical(src: String) -> Array:
	var lines := src.split("\n")
	var out: Array = []
	var depth := 0
	var in_str := ""      # the open string's quote ('"', "'", '"""', "'''") across lines
	var cont := false     # the line before ended with a backslash
	var cur: Dictionary = {}
	for i in lines.size():
		var s: String = lines[i]
		var starts_logical := depth == 0 and in_str == "" and not cont
		var code := ""
		var j := 0
		var n := s.length()
		while j < n:
			var ch := s[j]
			if in_str != "":
				if ch == "\\" and in_str.length() == 1:
					j += 2
					continue
				if s.substr(j, in_str.length()) == in_str:
					j += in_str.length()
					in_str = ""
					code += "\"\""
					continue
				j += 1
				continue
			if ch == "#":
				break
			if ch == "\"" or ch == "'":
				var tq := ch + ch + ch
				if s.substr(j, 3) == tq:
					in_str = tq
					j += 3
				else:
					in_str = ch
					j += 1
				continue
			if ch in "([{":
				depth += 1
			elif ch in ")]}":
				depth = maxi(depth - 1, 0)
			code += ch
			j += 1
		if in_str.length() == 1:
			in_str = ""   # (an unclosed one-line string: a broken line - the compile says so)
		var stripped := code.strip_edges(false, true)
		cont = stripped.ends_with("\\")
		if stripped.ends_with("\\"):
			stripped = stripped.substr(0, stripped.length() - 1)
		if starts_logical:
			var ws := s.length() - s.lstrip(" \t").length()
			var lead := s.substr(0, ws)
			var ind := lead.count("\t") + lead.count(" ") / 4
			cur = {"line": i + 1, "end": i + 1, "indent": ind, "code": stripped.strip_edges(), "blank": s.strip_edges() == "" or s.strip_edges().begins_with("#")}
			out.append(cur)
		elif not cur.is_empty():
			cur["end"] = i + 1
			cur["code"] = str(cur["code"]) + " " + stripped.strip_edges()
	return out


static var _re_var: RegEx
static var _re_for: RegEx
static var _re_func: RegEx
static var _re_class: RegEx


static func _res() -> void:
	if _re_var != null:
		return
	_re_var = RegEx.create_from_string("(?:^|;)\\s*(?:var|const)\\s+([A-Za-z_]\\w*)")
	_re_for = RegEx.create_from_string("^for\\s+([A-Za-z_]\\w*)")
	_re_func = RegEx.create_from_string("^(static\\s+)?func\\s+([A-Za-z_]\\w*)\\s*\\(")
	_re_class = RegEx.create_from_string("^class\\s+([A-Za-z_]\\w*)")


## The line opens a lambda's block (`... func(a, b) -> T:` - its body on the lines below),
## not a block whose header merely has an inline lambda in it (`if xs.any(func(o): return o):`).
static func _lambda_head(code: String) -> bool:
	var at_f := maxi(code.rfind("func("), code.rfind("func ("))
	if at_f < 0:
		return false
	var p0 := code.find("(", at_f)
	var depth := 0
	for k in range(p0, code.length()):
		if code[k] == "(":
			depth += 1
		elif code[k] == ")":
			depth -= 1
			if depth == 0:
				var rest := code.substr(k + 1).strip_edges()
				return RegEx.create_from_string("^(->\\s*[\\w.\\[\\]]+\\s*)?:$").search(rest) != null
	return false


## The parameter names of the list after the `(` at `from` in `code`.
static func _params(code: String, from: int) -> Array:
	var depth := 0
	var cur := ""
	var parts: Array = []
	for k in range(from, code.length()):
		var ch := code[k]
		if ch in "([{":
			depth += 1
			if depth == 1:
				continue
		elif ch in ")]}":
			depth -= 1
			if depth == 0:
				parts.append(cur)
				break
		if depth == 1 and ch == ",":
			parts.append(cur)
			cur = ""
			continue
		if depth >= 1:
			cur += ch
	var out: Array = []
	for p in parts:
		var name := str(p).strip_edges().split(":")[0].split("=")[0].strip_edges()
		if name.is_valid_identifier():
			out.append(name)
	return out


## Where the hooks go: [{line, fn, static, enter, locals}].
static func _plan(src: String) -> Array:
	_res()
	var out: Array = []
	# The blocks open round the line: {indent, kind (class/func/lambda/block/match/pattern), vars, static, fn, entered}
	var stack: Array = []
	var cls := ""
	for lg in _logical(src):
		if lg["blank"]:
			continue
		var ind: int = lg["indent"]
		var code: String = lg["code"]
		if code == "":
			continue
		while not stack.is_empty() and int(stack[-1]["indent"]) >= ind:
			stack.pop_back()
		# The function round it (a lambda's - and its captures - count).
		var fi := -1
		for k in range(stack.size() - 1, -1, -1):
			if stack[k]["kind"] in ["func", "lambda"]:
				fi = k
				break
		var top: Dictionary = stack[-1] if not stack.is_empty() else {}
		var is_pattern: bool = not top.is_empty() and top["kind"] == "match"
		var opens := code.ends_with(":")
		var first := code.split(" ")[0].split("(")[0].split(":")[0]
		var mf := _re_func.search(code)
		var mc := _re_class.search(code)
		var statement := fi >= 0 and not is_pattern and mf == null and mc == null and not first in ["elif", "else"] \
			and not code.begins_with("@") and not code.begins_with("\"\"")
		if fi >= 0 and stack[fi]["kind"] == "lambda" and not bool(stack[fi].get("hooks", true)):
			statement = false
		if statement:
			var names: Array = []
			for k in range(fi, stack.size()):
				for v in stack[k]["vars"]:
					if not v in names:
						names.append(v)
			# (a lambda's outer function's locals: captured)
			if stack[fi]["kind"] == "lambda":
				var skip: Array = stack[fi].get("exclude", [])
				for k in range(0, fi):
					if stack[k]["kind"] in ["func", "lambda", "block", "pattern"]:
						for v in stack[k]["vars"]:
							if not v in names and not v in skip:
								names.append(v)
			var fe: Dictionary = stack[fi]
			out.append({"line": lg["line"], "fn": str(fe["fn"]), "static": bool(fe["static"]), "enter": not bool(fe["entered"]), "locals": names})
			fe["entered"] = true
		# What it declares, for the lines after it.
		var declared: Array = []
		if fi >= 0 and not is_pattern:
			for m in _re_var.search_all(code):
				declared.append(m.get_string(1))
				var into: Dictionary = top
				if not (into["kind"] in ["func", "lambda", "block", "pattern"]):
					continue
				if not m.get_string(1) in into["vars"]:
					into["vars"].append(m.get_string(1))
		if not opens:
			continue
		# The block it opens.
		if mc:
			cls = mc.get_string(1)
			stack.append({"indent": ind, "kind": "class", "vars": [], "static": true, "fn": "", "entered": true, "cls": cls})
		elif mf:
			var owner := ""
			for e in stack:
				if e["kind"] == "class":
					owner = str(e["cls"]) + "."
			var in_class: bool = stack.is_empty() or stack[-1]["kind"] == "class"
			stack.append({"indent": ind, "kind": "func" if in_class else "block", "vars": _params(code, mf.get_end() - 1),
				"static": mf.get_string(1) != "", "fn": owner + mf.get_string(2), "entered": false})
		elif is_pattern:
			stack.append({"indent": ind, "kind": "pattern", "vars": [], "static": false, "fn": "", "entered": true})
		elif first == "match":
			stack.append({"indent": ind, "kind": "match", "vars": [], "static": false, "fn": "", "entered": true})
		elif _lambda_head(code):
			var at_f := maxi(code.rfind("func("), code.rfind("func ("))
			var p0 := code.find("(", at_f)
			var outer: Dictionary = stack[fi] if fi >= 0 else {}
			stack.append({"indent": ind, "kind": "lambda", "vars": _params(code, p0), "static": bool(outer.get("static", true)),
				"fn": str(outer.get("fn", "")) + ".<lambda>", "entered": false, "hooks": fi >= 0, "exclude": declared})
		else:
			var vars: Array = []
			var mfor := _re_for.search(code)
			if mfor:
				vars.append(mfor.get_string(1))
			stack.append({"indent": ind, "kind": "block", "vars": vars, "static": false, "fn": "", "entered": true})
	return out
