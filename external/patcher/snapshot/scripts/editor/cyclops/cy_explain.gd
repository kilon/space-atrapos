class_name CyExplain
extends RefCounted
## Cyclops's explanations: one statement (CyCode.statements) read into a step - what it is (`kind`, its colour),
## a title, what it does in plain words (`body`, BBCode - code in [code]), its parts (`parts`: the overlay's
## labelled brackets over the code - [{a0, a1, label, col}], offsets in the statement's text) and its picture
## (`graphic`: a spec CyGraphic draws - a value, a function's card, a test's fork, a loop, an expression's tree).
## Names are told by what they are in the file (an input, a local set on line 40, a constant and its value, a
## function and its doc) and in the game (a class's doc - GdIndex) - CyLesson keeps those (`L`).

## Each kind's colour (the overlay's frame, the title, the picture's accents).
const KINDS := {"file": Color(0.45, 0.85, 1.0), "class": Color(0.5, 0.65, 1.0), "data": Color(1.0, 0.5, 0.42), "func": Color(0.78, 0.6, 1.0),
	"flow": Color(1.0, 0.78, 0.3), "loop": Color(1.0, 0.6, 0.25), "action": Color(0.45, 0.92, 0.55), "event": Color(1.0, 0.9, 0.35),
	"give": Color(1.0, 0.55, 0.8), "note": Color(0.62, 0.68, 0.78)}
## The parts' label colours.
const PART := {"key": Color(0.45, 0.85, 1.0), "name": Color(1.0, 0.82, 0.4), "type": Color(1.0, 0.55, 0.8), "value": Color(0.45, 0.92, 0.55),
	"test": Color(1.0, 0.78, 0.3), "input": Color(0.78, 0.6, 1.0), "call": Color(0.45, 0.92, 0.55), "how": Color(1.0, 0.6, 0.25)}
## Built-in constants.
const CONSTS := {"PI": "π - half a turn in radians (3.14159...)", "TAU": "τ - a whole turn in radians (6.28318...)", "INF": "infinity",
	"NAN": "not a number", "UP": "(0, 1, 0) - up", "DOWN": "(0, -1, 0) - down", "LEFT": "(-1, 0, 0) - left", "RIGHT": "(1, 0, 0) - right",
	"FORWARD": "(0, 0, -1) - forward (the way a camera looks)", "BACK": "(0, 0, 1) - back", "ZERO": "all zeros", "ONE": "all ones",
	"IDENTITY": "no turn and no move - as it is", "WHITE": "white", "BLACK": "black", "TRANSPARENT": "fully see-through",
	"RED": "red", "GREEN": "green", "BLUE": "blue", "MODEL_FRONT": "(0, 0, 1) - a model's front", "MODEL_TOP": "(0, 1, 0) - a model's top"}
## Functions the engine calls by their name.
const CALLBACKS := {"_init": "runs when an object of this class is made (.new())", "_ready": "runs once the node is in the scene, its children ready",
	"_process": "runs every frame - delta is the seconds since the last one", "_physics_process": "runs every physics tick (60 a second)",
	"_draw": "draws the control or node (queue_redraw asks for it again)", "_input": "gets every key press, click and mouse move first",
	"_unhandled_input": "gets the input nothing else took", "_gui_input": "gets the input over this control",
	"_enter_tree": "runs when the node enters the scene tree", "_exit_tree": "runs when the node leaves the scene tree",
	"_notification": "gets the engine's notifications (what happened to the object)", "_to_string": "how the object is written as text"}


static func esc(s: String) -> String:
	return s.replace("[", "[lb]")


static func code(s: String) -> String:
	return "[code]%s[/code]" % esc(s)


static func _short(s: String, n := 40) -> String:
	return s if s.length() <= n else s.substr(0, n - 1) + "…"


## The first sentence (or two short ones) of a doc.
static func first_sentence(doc: String, n := 260) -> String:
	var d := doc.replace("\n", " ").strip_edges()
	var cut := -1
	for sep in [". ", ": "]:
		var k := d.find(sep)
		if k > 30 and (cut < 0 or k < cut):
			cut = k + 1
	if cut > 0 and cut < d.length():
		d = d.substr(0, cut)
	return _short(d, n)


# --- One statement ---------------------------------------------------------------------------------

## `st` (a statement) explained into a step (the statement's own keys kept). `L`: the lesson (names, docs);
## `fn`: the function it's in ({name, params: {name: type}, locals: {name: line}} - {} at the file's level);
## `parent`: the block header it's under ("" none, else its first word: "match", "if"...).
static func step(st: Dictionary, L: CyLesson, fn: Dictionary, parent := "") -> Dictionary:
	var s := st.duplicate()
	var text := str(st["text"])
	var toks := CyCode.tokens(text)
	var ct := CyCode.code_tokens(toks)
	s["parts"] = []
	s["calls"] = []
	s["block"] = _ends_block(ct)
	var annos: Array = []
	var k := 0
	while k < ct.size() and str(ct[k]["k"]) == "anno":   # (annotations first: @export, @onready...)
		annos.append(str(ct[k]["s"]))
		_part(s, ct[k], ct[k], "note", "key")
		k += 1
		if k < ct.size() and str(ct[k]["s"]) == "(":   # (their arguments)
			var d := 0
			while k < ct.size():
				if str(ct[k]["s"]) == "(":
					d += 1
				elif str(ct[k]["s"]) == ")":
					d -= 1
					if d == 0:
						k += 1
						break
				k += 1
	var rest := ct.slice(k)
	if rest.is_empty():
		_note_only(s, annos)
		return _finish(s, st, annos)
	var w := str(rest[0]["s"]) if str(rest[0]["k"]) == "kw" else ""
	if w == "static" and rest.size() > 1:
		s["static"] = true
		w = str(rest[1]["s"])
		rest = rest.slice(1)
	if parent == "match" and not w in ["if", "for", "while", "match", "return", "var"]:
		_pattern(s, rest, text, L, fn)
		return _finish(s, st, annos)
	match w:
		"extends":
			_extends(s, rest, L)
		"class_name":
			_class_name(s, rest, L)
		"signal":
			_signal(s, rest, text)
		"enum":
			_enum(s, rest, text)
		"const":
			_decl(s, rest, text, L, fn, "const")
		"var":
			_decl(s, rest, text, L, fn, "var")
		"func":
			_func(s, rest, text, L)
		"class":
			_class(s, rest, L)
		"if", "elif":
			_if(s, rest, text, L, fn, w)
		"else":
			_else(s, rest, text, L, fn)
		"for":
			_for(s, rest, text, L, fn)
		"while":
			_while(s, rest, text, L, fn)
		"match":
			_match(s, rest, text, L, fn)
		"return":
			_return(s, rest, text, L, fn)
		"break", "continue", "pass":
			_jump(s, rest, w)
		_:
			_statement(s, rest, text, L, fn)
	return _finish(s, st, annos)


## Does the statement open a block (ends with ":" - not a one-line if / func)?
static func _ends_block(ct: Array) -> bool:
	return not ct.is_empty() and str(ct[-1]["s"]) == ":" and str(ct[-1]["k"]) == "p"


## The author's words, the annotations, the glossary of what it calls - after the explanation.
static func _finish(s: Dictionary, st: Dictionary, annos: Array) -> Dictionary:
	var body := str(s.get("body", ""))
	if not annos.is_empty():
		var said: Array = []
		for a in annos:
			if CyGlossary.ANNOS.has(a):
				said.append("%s: %s" % [code(a), CyGlossary.ANNOS[a]])
		if not said.is_empty():
			body += "\n\n" + "; ".join(said) + "."
	var words: Array = []
	if str(st.get("doc", "")) != "":
		words.append(str(st["doc"]).replace("\n", " "))
	for n in st.get("notes", []):
		words.append(str(n))
	if str(st.get("tail", "")) != "":
		words.append(str(st["tail"]))
	if not words.is_empty():
		body += "\n\n[color=#9fb4c8][i]The author's note:[/i][/color] " + esc(_short(" ".join(words), 600))
	var gl: Array = s.get("gloss", [])
	if not gl.is_empty():
		body += "\n"
		for g in gl.slice(0, 5):
			body += "\n[color=#7f8fa6]•[/color] " + str(g)
	s["body"] = body
	s.erase("gloss")
	if not s.has("graphic"):
		s["graphic"] = {"kind": "note", "text": str(s.get("title", ""))}
	return s


static func _part(s: Dictionary, t0: Dictionary, t1: Dictionary, label: String, role: String) -> void:
	if t0.is_empty() or t1.is_empty():
		return
	(s["parts"] as Array).append({"a0": int(t0["at"]), "a1": int(t1["at"]) + str(t1["s"]).length(), "label": label, "col": PART.get(role, Color.WHITE)})


static func _part_at(s: Dictionary, a0: int, a1: int, label: String, role: String) -> void:
	if a1 > a0:
		(s["parts"] as Array).append({"a0": a0, "a1": a1, "label": label, "col": PART.get(role, Color.WHITE)})


## The tokens from `from` to the ":" that opens the block (the last one at depth 0), and what's after it.
static func _until_colon(ct: Array, from: int) -> Array:
	var d := 0
	var at := -1
	for i in range(from, ct.size()):
		var x: Dictionary = ct[i]
		if str(x["k"]) == "p":
			var c := str(x["s"])
			if c in ["(", "[", "{"]:
				d += 1
			elif c in [")", "]", "}"]:
				d -= 1
			elif c == ":" and d == 0:
				at = i
				break
	if at < 0:
		return [ct.slice(from), []]
	return [ct.slice(from, at), ct.slice(at + 1)]


static func _note_only(s: Dictionary, annos: Array) -> void:
	s["kind"] = "note"
	s["title"] = "An annotation"
	s["body"] = "A mark for what follows (%s)." % ", ".join(annos.map(func(a): return code(str(a))))


# --- Declarations ----------------------------------------------------------------------------------

static func _extends(s: Dictionary, rest: Array, L: CyLesson) -> void:
	s["kind"] = "class"
	var base := "".join(rest.slice(1).map(func(t): return str(t["s"])))
	s["title"] = "Built on %s" % base
	_part(s, rest[0], rest[0], "builds on", "key")
	if rest.size() > 1:
		_part(s, rest[1], rest[-1], "the base", "type")
	var what := class_words(base)
	var b := "[b]extends[/b] says what this script builds on: it is a %s, and has everything a %s has" % [code(base), code(base)]
	b += (" - %s" % esc(what)) if what != "" else (" - %s" % esc(L.class_about(base)) if L.class_about(base) != "" else "")
	s["body"] = b + "."
	s["graphic"] = {"kind": "class", "name": L.cls_name if L.cls_name != "" else L.path.get_file(), "base": base}


static func _class_name(s: Dictionary, rest: Array, L: CyLesson) -> void:
	s["kind"] = "class"
	var nm := str(rest[1]["s"]) if rest.size() > 1 else ""
	s["title"] = "Its name: %s" % nm
	_part(s, rest[0], rest[0], "names it", "key")
	if rest.size() > 1:
		_part(s, rest[1], rest[1], "the class", "name")
	s["body"] = "[b]class_name[/b] gives the script a name the whole game knows: any script can write %s - %s, %s - without loading this file." % [code(nm), code(nm + ".new()"), code(nm + ".some_function()")]
	s["graphic"] = {"kind": "class", "name": nm, "base": L.base}


static func _signal(s: Dictionary, rest: Array, text: String) -> void:
	s["kind"] = "event"
	var nm := str(rest[1]["s"]) if rest.size() > 1 else ""
	s["title"] = "A signal: %s" % nm
	_part(s, rest[0], rest[0], "an event", "key")
	if rest.size() > 1:
		_part(s, rest[1], rest[1], "its name", "name")
	var params := _params(rest, 2, text)
	s["body"] = "A [b]signal[/b] is an event the script can announce: %s. Any other code can hook a function to it (%s) - each time it's sent, those functions run%s." % [code(nm + ".emit(...)"), code(nm + ".connect(f)"),
		(", given " + ", ".join(params.map(func(p): return code(str(p["name"]))))) if not params.is_empty() else ""]
	s["graphic"] = {"kind": "signal", "name": nm, "params": params}


static func _enum(s: Dictionary, rest: Array, text: String) -> void:
	s["kind"] = "data"
	var nm := ""
	var i := 1
	if i < rest.size() and str(rest[i]["k"]) == "id":
		nm = str(rest[i]["s"])
		i += 1
	var items: Array = []
	var expect := true
	for j in range(i, rest.size()):
		var x: Dictionary = rest[j]
		if str(x["s"]) == ",":
			expect = true
		elif expect and str(x["k"]) == "id":
			items.append(str(x["s"]))
			expect = false
	s["title"] = "Named numbers: %s" % (nm if nm != "" else ", ".join(items.slice(0, 3)))
	_part(s, rest[0], rest[0], "names numbers", "key")
	s["body"] = "An [b]enum[/b]: names for numbers - %s stand for 0, 1, 2... (unless set), so the code reads by name, not by number." % ", ".join(items.slice(0, 6).map(func(n): return code(str(n))))
	s["graphic"] = {"kind": "enum", "name": nm, "items": items}


## const / var: its name, its type, its value - a constant, a variable of the script's, or a local.
static func _decl(s: Dictionary, rest: Array, text: String, L: CyLesson, fn: Dictionary, word: String) -> void:
	var is_const := word == "const"
	var local := not fn.is_empty() and not is_const
	s["kind"] = "data"
	if rest.size() < 2:
		s["title"] = word
		return
	var nm := str(rest[1]["s"])
	_part(s, rest[0], rest[0], "a constant" if is_const else ("a local" if local else "a variable"), "key")
	_part(s, rest[1], rest[1], "name", "name")
	var i := 2
	var ty := ""
	var inferred := false
	if i < rest.size() and str(rest[i]["s"]) == ":=":
		inferred = true
		i += 1
	elif i < rest.size() and str(rest[i]["s"]) == ":":
		var t0 := i + 1
		var j := t0
		var d := 0
		while j < rest.size():
			var c := str(rest[j]["s"])
			if d == 0 and c in ["=", ":"]:
				break
			if c == "[":
				d += 1
			elif c == "]":
				d -= 1
			j += 1
		if j > t0:
			ty = "".join(rest.slice(t0, j).map(func(t): return str(t["s"])))
			_part(s, rest[t0], rest[j - 1], "type", "type")
		i = j
		if i < rest.size() and str(rest[i]["s"]) == "=":
			i += 1
	elif i < rest.size() and str(rest[i]["s"]) == "=":
		i += 1
	var tree: Dictionary = CyCode.parse(rest.slice(i)) if i < rest.size() else {}
	if not tree.is_empty():
		_part_at(s, int(tree["a0"]), int(tree["a1"]), "value", "value")
	var val_code := CyCode.span(text, int(tree["a0"]), int(tree["a1"])) if not tree.is_empty() else ""
	var val := describe(tree, text, L, fn) if not tree.is_empty() else ""
	var ty_words := ""
	if ty != "":
		ty_words = " (%s%s)" % [code(ty), (" - " + str(CyGlossary.TYPES[ty])) if CyGlossary.TYPES.has(ty) else ""]
	elif inferred:
		ty_words = " (its type taken from its value - %s)" % code(":=")
	var b := ""
	if is_const:
		s["title"] = "A constant: %s" % nm
		b = "A [b]constant[/b]: %s%s is %s, fixed - it never changes while the game runs. Change it here (try it in [i]Your code[/i]) and everything that uses it follows." % [code(nm), ty_words, val if val != "" else "set"]
	elif local:
		s["title"] = "A local: %s" % nm
		b = "A [b]local variable[/b]: %s%s holds %s while %s runs - a name for a value, to use in the lines after it (it's gone when the function ends)." % [code(nm), ty_words, val if val != "" else "nothing yet (null, or 0)", code(str(fn.get("name", "the function")) + "()")]
	else:
		s["title"] = "A variable: %s" % nm
		b = "A [b]variable[/b] of the script: %s%s - every function here can read it and change it; it keeps its value between calls. It starts as %s." % [code(nm), ty_words, val if val != "" else "nothing (null, or 0)"]
	var uses := L.uses_of(nm, int(s["line"]))
	if not uses.is_empty():
		b += "\n\nUsed on line%s %s." % ["s" if uses.size() > 1 else "", _lines(uses)]
	s["body"] = b
	s["gloss"] = _gloss(tree, text, L)
	if local:
		(fn["locals"] as Dictionary)[nm] = int(s["line"])
	s["graphic"] = {"kind": "value", "role": "constant" if is_const else ("local" if local else "variable"), "name": nm, "type": ty,
		"value": literal(tree, text), "code": val_code, "tree": viz(tree, text, L, fn)}


static func _lines(ls: Array) -> String:
	var shown := ls.slice(0, 8).map(func(l): return str(l))
	return ", ".join(shown) + ("..." if ls.size() > 8 else "")


## A parameter list from token `from` (the "(" there): [{name, type, def}].
static func _params(rest: Array, from: int, text: String) -> Array:
	var out: Array = []
	if from >= rest.size() or str(rest[from]["s"]) != "(":
		return out
	var d := 0
	var cur: Array = []
	for j in range(from, rest.size()):
		var x: Dictionary = rest[j]
		var c := str(x["s"]) if str(x["k"]) == "p" else ""
		if c in ["(", "[", "{"]:
			d += 1
			if d == 1:
				continue
		elif c in [")", "]", "}"]:
			d -= 1
			if d == 0:
				if not cur.is_empty():
					out.append(_param(cur, text))
				break
		elif c == "," and d == 1:
			out.append(_param(cur, text))
			cur = []
			continue
		cur.append(x)
	return out


static func _param(ts: Array, text: String) -> Dictionary:
	var p := {"name": str(ts[0]["s"]) if not ts.is_empty() else "", "type": "", "def": "", "a0": int(ts[0]["at"]) if not ts.is_empty() else 0,
		"a1": int(ts[-1]["at"]) + str(ts[-1]["s"]).length() if not ts.is_empty() else 0}
	var i := 1
	if i < ts.size() and str(ts[i]["s"]) == ":":
		var j := i + 1
		while j < ts.size() and not str(ts[j]["s"]) in ["=", ":="]:
			j += 1
		p["type"] = "".join(ts.slice(i + 1, j).map(func(t): return str(t["s"])))
		i = j
	if i < ts.size() and str(ts[i]["s"]) in ["=", ":="]:
		p["def"] = CyCode.span(text, int(ts[i + 1]["at"]) if i + 1 < ts.size() else 0, int(p["a1"])) if i + 1 < ts.size() else ""
	return p


static func _func(s: Dictionary, rest: Array, text: String, L: CyLesson) -> void:
	s["kind"] = "func"
	var nm := str(rest[1]["s"]) if rest.size() > 1 else ""
	s["title"] = "Function %s" % nm
	_part(s, rest[0], rest[0], "a function", "key")
	if rest.size() > 1:
		_part(s, rest[1], rest[1], "its name", "name")
	var params := _params(rest, 2, text)
	for p in params:
		_part_at(s, int(p["a0"]), int(p["a1"]), "input", "input")
	var ret := ""
	for j in rest.size():
		if str(rest[j]["s"]) == "->" and j + 1 < rest.size():
			var parts: Array = []
			var k := j + 1
			while k < rest.size() and str(rest[k]["s"]) != ":":
				parts.append(str(rest[k]["s"]))
				k += 1
			ret = "".join(parts)
			_part(s, rest[j], rest[k - 1], "gives back", "type")
			break
	var b := "A [b]function[/b]: %s - a named set of steps, the lines indented under it. They run each time it's called (%s)" % [code(nm), code(nm + "(...)")]
	if bool(s.get("static", false)):
		b += "; [b]static[/b]: called on the class itself, no object needed"
	b += "."
	if CALLBACKS.has(nm):
		b += " The engine calls it by its name: it %s." % CALLBACKS[nm]
	if params.is_empty():
		b += "\n\nIt takes no inputs"
	else:
		var ps: Array = []
		for p in params:
			var one := code(str(p["name"]))
			if str(p["type"]) != "":
				one += " (%s)" % code(str(p["type"]))
			if str(p["def"]) != "":
				one += " - %s if not given" % code(str(p["def"]))
			ps.append(one)
		b += "\n\nIt takes %d input%s: %s" % [params.size(), "s" if params.size() > 1 else "", "; ".join(ps)]
	if ret == "" or ret == "void":
		b += ", and gives nothing back (it does something)." if ret == "void" else "."
	else:
		b += ", and gives back %s%s." % [code(ret), (" - " + str(CyGlossary.TYPES[ret])) if CyGlossary.TYPES.has(ret) else ""]
	var callers := L.calls_of(nm, int(s["line"]))
	if not callers.is_empty():
		b += "\n\nCalled on line%s %s." % ["s" if callers.size() > 1 else "", _lines(callers)]
	s["body"] = b
	s["graphic"] = {"kind": "func", "name": nm, "params": params, "ret": ret, "callers": callers, "static": bool(s.get("static", false))}


static func _class(s: Dictionary, rest: Array, L: CyLesson) -> void:
	s["kind"] = "class"
	var nm := str(rest[1]["s"]) if rest.size() > 1 else ""
	var base := ""
	for j in rest.size():
		if str(rest[j]["s"]) == "extends" and j + 1 < rest.size():
			base = str(rest[j + 1]["s"])
	s["title"] = "A class inside: %s" % nm
	_part(s, rest[0], rest[0], "a class", "key")
	if rest.size() > 1:
		_part(s, rest[1], rest[1], "its name", "name")
	s["body"] = "A [b]class[/b] inside this file: %s - a kind of object of its own, with its own variables and functions (indented under it). Made with %s%s." % [code(nm), code(nm + ".new()"),
		(", and built on " + code(base)) if base != "" else ""]
	s["graphic"] = {"kind": "class", "name": nm, "base": base if base != "" else "RefCounted"}


# --- Control flow ----------------------------------------------------------------------------------

static func _if(s: Dictionary, rest: Array, text: String, L: CyLesson, fn: Dictionary, w: String) -> void:
	s["kind"] = "flow"
	var sp := _until_colon(rest, 1)
	var tree := CyCode.parse(sp[0])
	_part(s, rest[0], rest[0], "if" if w == "if" else "or else if", "key")
	if not tree.is_empty():
		_part_at(s, int(tree["a0"]), int(tree["a1"]), "the test", "test")
	var cond := describe(tree, text, L, fn) if not tree.is_empty() else "?"
	s["title"] = ("If " if w == "if" else "Or else, if ") + _short(CyCode.span(text, int(tree.get("a0", 0)), int(tree.get("a1", 0))), 36)
	var b := ""
	if w == "if":
		b = "A [b]test[/b]: if %s, the lines indented under it run; if not, they're skipped (and an %s or %s after it gets its turn)." % [cond, code("elif"), code("else")]
	else:
		b = "[b]elif[/b] - or else, if: only when the tests above it were false, this one's tried. If %s, the lines under it run." % cond
	if not (sp[1] as Array).is_empty():
		b += "\n\nOn the same line, what runs when it's true: %s." % code(CyCode.span(text, int(sp[1][0]["at"]), text.length()))
	s["body"] = b
	s["gloss"] = _gloss(tree, text, L)
	s["graphic"] = {"kind": "branch", "word": w, "cond": viz(tree, text, L, fn), "code": CyCode.span(text, int(tree.get("a0", 0)), int(tree.get("a1", 0)))}


static func _else(s: Dictionary, rest: Array, text: String, L: CyLesson, fn: Dictionary) -> void:
	s["kind"] = "flow"
	s["title"] = "Otherwise"
	_part(s, rest[0], rest[0], "otherwise", "key")
	s["body"] = "[b]else[/b] - otherwise: when none of the tests above it were true, the lines indented under it run."
	s["graphic"] = {"kind": "branch", "word": "else", "cond": {}, "code": ""}


static func _for(s: Dictionary, rest: Array, text: String, L: CyLesson, fn: Dictionary) -> void:
	s["kind"] = "loop"
	var v := str(rest[1]["s"]) if rest.size() > 1 else "it"
	var at_in := -1
	for j in rest.size():
		if str(rest[j]["s"]) == "in" and str(rest[j]["k"]) == "kw":
			at_in = j
			break
	var sp := _until_colon(rest, at_in + 1 if at_in >= 0 else rest.size())
	var tree := CyCode.parse(sp[0])
	_part(s, rest[0], rest[0], "for each", "key")
	if rest.size() > 1:
		_part(s, rest[1], rest[1], "the item", "name")
	if not tree.is_empty():
		_part_at(s, int(tree["a0"]), int(tree["a1"]), "of these", "value")
	var it_code := CyCode.span(text, int(tree.get("a0", 0)), int(tree.get("a1", 0)))
	s["title"] = "For each %s in %s" % [v, _short(it_code, 30)]
	var count := -1
	var b := "A [b]loop[/b]: the lines indented under it run once for each item of %s - %s being that item each time." % [describe(tree, text, L, fn), code(v)]
	if str(tree.get("k", "")) == "call" and str(tree["f"].get("s", "")) == "range":
		var args: Array = tree["args"]
		var lits := args.map(func(a): return _num(a))
		if not args.is_empty() and lits.all(func(x): return x != null):
			var lo := 0.0 if args.size() == 1 else float(lits[0])
			var hi := float(lits[0]) if args.size() == 1 else float(lits[1])
			var stp := float(lits[2]) if args.size() > 2 else 1.0
			if stp != 0.0 and is_equal_approx(stp, roundf(stp)) and is_equal_approx(lo, roundf(lo)) and is_equal_approx(hi, roundf(hi)):
				count = maxi(int(ceil((hi - lo) / stp)), 0)
				b += " Here %s counts %s - %d time%s." % [code(v), ", ".join(range(int(lo), int(hi), int(stp)).slice(0, 4).map(func(x): return str(x))) + (" ... %d" % int(hi - stp) if count > 4 else ""), count, "" if count == 1 else "s"]
		else:
			b += " %s counts from 0 (or the first number) up to, not including, the last." % code(v)
	(fn.get("locals", {}) as Dictionary)[v] = int(s["line"])
	s["body"] = b
	s["gloss"] = _gloss(tree, text, L)
	s["graphic"] = {"kind": "loop", "word": "for", "var": v, "iter": viz(tree, text, L, fn), "code": it_code, "count": count}


static func _while(s: Dictionary, rest: Array, text: String, L: CyLesson, fn: Dictionary) -> void:
	s["kind"] = "loop"
	var sp := _until_colon(rest, 1)
	var tree := CyCode.parse(sp[0])
	_part(s, rest[0], rest[0], "while", "key")
	if not tree.is_empty():
		_part_at(s, int(tree["a0"]), int(tree["a1"]), "the test", "test")
	var c := CyCode.span(text, int(tree.get("a0", 0)), int(tree.get("a1", 0)))
	s["title"] = "While %s" % _short(c, 36)
	s["body"] = "A [b]loop[/b] that goes on while %s: the lines under it run again and again, the test checked before each round - something in them must make it false, or it never ends." % describe(tree, text, L, fn)
	s["gloss"] = _gloss(tree, text, L)
	s["graphic"] = {"kind": "loop", "word": "while", "var": "", "iter": viz(tree, text, L, fn), "code": c, "count": -1}


static func _match(s: Dictionary, rest: Array, text: String, L: CyLesson, fn: Dictionary) -> void:
	s["kind"] = "flow"
	var sp := _until_colon(rest, 1)
	var tree := CyCode.parse(sp[0])
	_part(s, rest[0], rest[0], "match", "key")
	if not tree.is_empty():
		_part_at(s, int(tree["a0"]), int(tree["a1"]), "the value", "value")
	var c := CyCode.span(text, int(tree.get("a0", 0)), int(tree.get("a1", 0)))
	s["title"] = "Depending on %s" % _short(c, 36)
	s["body"] = "A [b]match[/b]: a choice by value - %s is compared with each pattern under it, in order; the first that fits runs its lines, the rest are skipped (%s fits anything)." % [describe(tree, text, L, fn), code("_")]
	s["graphic"] = {"kind": "match", "code": c, "patterns": []}


static func _pattern(s: Dictionary, rest: Array, text: String, L: CyLesson, fn: Dictionary) -> void:
	s["kind"] = "flow"
	var sp := _until_colon(rest, 0)
	var c := CyCode.span(text, int(rest[0]["at"]), int(sp[0][-1]["at"]) + str(sp[0][-1]["s"]).length()) if not (sp[0] as Array).is_empty() else "_"
	if not (sp[0] as Array).is_empty():
		_part(s, sp[0][0], sp[0][-1], "a pattern", "test")
	s["title"] = "When it's %s" % _short(c, 36)
	s["body"] = "One of the match's patterns: when the value is %s, the lines under it run%s." % [code(c), " (" + code("_") + " fits anything: what's left)" if c == "_" else ""]
	if not (sp[1] as Array).is_empty():
		s["body"] = str(s["body"]) + "\n\nOn the same line, what runs: %s." % code(CyCode.span(text, int(sp[1][0]["at"]), text.length()))
	s["graphic"] = {"kind": "branch", "word": "when", "cond": {"label": c, "sub": "pattern", "kind": "leaf", "kids": []}, "code": c}


static func _return(s: Dictionary, rest: Array, text: String, L: CyLesson, fn: Dictionary) -> void:
	s["kind"] = "give"
	var tree := CyCode.parse(rest.slice(1))
	_part(s, rest[0], rest[0], "gives back", "key")
	if not tree.is_empty():
		_part_at(s, int(tree["a0"]), int(tree["a1"]), "this", "value")
	var f := str(fn.get("name", "the function"))
	if tree.is_empty():
		s["title"] = "Back to the caller"
		s["body"] = "[b]return[/b]: %s stops here, and the code that called it goes on." % code(f + "()")
	else:
		s["title"] = "Gives back %s" % _short(CyCode.span(text, int(tree["a0"]), int(tree["a1"])), 30)
		s["body"] = "[b]return[/b]: %s stops here and gives back %s - that's the value of the call, where it was called." % [code(f + "()"), describe(tree, text, L, fn)]
	s["gloss"] = _gloss(tree, text, L)
	s["graphic"] = {"kind": "return", "fn": f, "value": viz(tree, text, L, fn) if not tree.is_empty() else {}}


static func _jump(s: Dictionary, rest: Array, w: String) -> void:
	s["kind"] = "flow"
	_part(s, rest[0], rest[0], w, "key")
	match w:
		"break":
			s["title"] = "Out of the loop"
			s["body"] = "[b]break[/b]: leaves the loop now - the lines after the loop go on."
		"continue":
			s["title"] = "Next round"
			s["body"] = "[b]continue[/b]: skips the rest of this round of the loop - on to the next item."
		_:
			s["title"] = "Nothing"
			s["body"] = "[b]pass[/b]: does nothing - it stands where GDScript needs a line."
	s["graphic"] = {"kind": "jump", "word": w}


# --- Statements: assignments, calls ------------------------------------------------------------------

static func _statement(s: Dictionary, rest: Array, text: String, L: CyLesson, fn: Dictionary) -> void:
	# An assignment: the first =, +=... at depth 0.
	var d := 0
	var at := -1
	for j in rest.size():
		var x: Dictionary = rest[j]
		var c := str(x["s"])
		if str(x["k"]) == "p":
			if c in ["(", "[", "{"]:
				d += 1
			elif c in [")", "]", "}"]:
				d -= 1
		elif d == 0 and str(x["k"]) == "op" and c in CyCode.ASSIGN_OPS:
			at = j
			break
	if at > 0:
		_assign(s, rest, at, text, L, fn)
		return
	var tree := CyCode.parse(rest)
	s["kind"] = "action"
	if tree.is_empty():
		s["title"] = "A statement"
		s["body"] = "A statement GDScript runs: %s." % code(_short(CyCode.span(text, 0, text.length()), 80))
		return
	if str(tree["k"]) == "await":
		s["kind"] = "event"
		_part(s, rest[0], rest[0], "waits for", "key")
		s["title"] = "Wait"
		s["body"] = "[b]await[/b]: waits for %s - the game doesn't freeze; the rest of %s goes on afterwards." % [describe(tree["a"], text, L, fn), code(str(fn.get("name", "the function")) + "()")]
		s["gloss"] = _gloss(tree, text, L)
		s["graphic"] = {"kind": "call", "tree": viz(tree, text, L, fn)}
		return
	if str(tree["k"]) == "call":
		var f: Dictionary = tree["f"]
		_part_at(s, int(f["a0"]), int(f["a1"]), "calls", "call")
		for a in tree["args"]:
			_part_at(s, int(a["a0"]), int(a["a1"]), "with", "input")
		var fc := CyCode.span(text, int(f["a0"]), int(f["a1"]))
		s["title"] = "Calls %s" % _short(fc, 34)
	else:
		s["title"] = "Works out %s" % _short(CyCode.span(text, int(tree["a0"]), int(tree["a1"])), 30)
	s["body"] = "Does: %s." % describe(tree, text, L, fn)
	s["gloss"] = _gloss(tree, text, L)
	s["graphic"] = {"kind": "call", "tree": viz(tree, text, L, fn)}


static func _assign(s: Dictionary, rest: Array, at: int, text: String, L: CyLesson, fn: Dictionary) -> void:
	s["kind"] = "action"
	var op := str(rest[at]["s"])
	var target := CyCode.parse(rest.slice(0, at))
	var value := CyCode.parse(rest.slice(at + 1))
	var tc := CyCode.span(text, int(rest[0]["at"]), int(rest[at - 1]["at"]) + str(rest[at - 1]["s"]).length())
	_part(s, rest[0], rest[at - 1], "changes", "name")
	_part(s, rest[at], rest[at], CyGlossary.ASSIGN.get(op, op), "how")
	if not value.is_empty():
		_part_at(s, int(value["a0"]), int(value["a1"]), "to" if op == "=" else "by", "value")
	var role := ""
	if str(target.get("k", "")) == "name":
		role = name_role(str(target["s"]), L, fn)
	elif str(target.get("k", "")) == "attr":
		role = "%s's %s" % [code(CyCode.span(text, int(target["a"]["a0"]), int(target["a"]["a1"]))), code(str(target["s"]))]
	elif str(target.get("k", "")) == "index":
		role = "an item of %s" % code(CyCode.span(text, int(target["a"]["a0"]), int(target["a"]["a1"])))
	s["title"] = "%s %s" % [_short(tc, 26), CyGlossary.ASSIGN.get(op, op)]
	var b := "%s %s %s." % [code(tc), CyGlossary.ASSIGN.get(op, op), describe(value, text, L, fn) if not value.is_empty() else "?"]
	if op != "=":
		b += " (%s is short for %s.)" % [code(tc + " " + op + " x"), code(tc + " = " + tc + " " + op.trim_suffix("=") + " x")]
	if role != "" and str(target.get("k", "")) != "name":
		b += " It changes " + role + "."
	elif role != "":
		b += " " + code(tc) + ": " + role + "."
	s["body"] = b
	s["gloss"] = _gloss(value, text, L)
	s["graphic"] = {"kind": "assign", "target": tc, "op": op, "word": CyGlossary.ASSIGN.get(op, op), "value": viz(value, text, L, fn)}


# --- Expressions in words ----------------------------------------------------------------------------

## A number literal's value (a minus sign too) - null if it isn't one.
static func _num(n: Dictionary) -> Variant:
	if str(n.get("k", "")) == "num":
		var t := str(n["s"]).replace("_", "")
		if t.begins_with("0x"):
			return float(t.hex_to_int())
		if t.begins_with("0b"):
			return float(t.bin_to_int())
		return t.to_float()
	if str(n.get("k", "")) == "un" and str(n["op"]) == "-":
		var v = _num(n["a"])
		return -float(v) if v != null else null
	if str(n.get("k", "")) == "group":
		return _num(n["a"])
	return null


## What a name is, here: an input, a local (its line), a constant (its value), a variable, a function, a class.
static func name_role(nm: String, L: CyLesson, fn: Dictionary) -> String:
	if (fn.get("params", {}) as Dictionary).has(nm):
		return "the input %s of %s" % [code(nm), code(str(fn["name"]) + "()")]
	if (fn.get("locals", {}) as Dictionary).has(nm):
		return "the local %s (line %d)" % [code(nm), int(fn["locals"][nm])]
	if L.consts.has(nm):
		return "the constant %s (%s)" % [code(nm), code(_short(str(L.consts[nm]["value"]), 30))]
	if L.vars.has(nm):
		return "the script's variable %s" % code(nm)
	if L.funcs.has(nm):
		return "the function %s (line %d)" % [code(nm), int(L.funcs[nm]["line"])]
	if CONSTS.has(nm):
		return "%s - %s" % [code(nm), CONSTS[nm]]
	if CyGlossary.CLASSES.has(nm) or CyEngine.class_about(nm) != "":
		return "the engine's class %s" % code(nm)
	if L.is_known_class(nm):
		return "the game's class %s" % code(nm)
	if nm == "self":
		return "this object itself"
	return code(nm)


## Expression `n` in plain words (its parts as code - CyGraphic shows the whole tree).
static func describe(n: Dictionary, text: String, L: CyLesson, fn: Dictionary) -> String:
	if n.is_empty():
		return "nothing"
	var c := func(x: Dictionary) -> String:
		var cx := code(_short(CyCode.span(text, int(x["a0"]), int(x["a1"])), 48))
		if str(x.get("k", "")) == "name" and L.consts.has(str(x["s"])):   # (a constant: its value beside it)
			cx += " (%s)" % code(_short(str(L.consts[str(x["s"])]["value"]), 24))
		return cx
	match str(n["k"]):
		"name":
			return name_role(str(n["s"]), L, fn)
		"num":
			return "the number " + code(str(n["s"]))
		"str":
			return "the text " + code(_short(str(n["s"]), 48))
		"bool":
			return code(str(n["s"]))
		"null":
			return code("null") + " (nothing)"
		"group":
			return describe(n["a"], text, L, fn)
		"un":
			if str(n["op"]) in ["not", "!"]:
				return "not " + c.call(n["a"])
			return "minus " + c.call(n["a"]) if str(n["op"]) == "-" else c.call(n)
		"bin":
			var w := str(CyGlossary.OPS.get(str(n["op"]), [str(n["op"])])[0])
			return "%s %s %s" % [c.call(n["a"]), w, c.call(n["b"])]
		"tern":
			return "%s if %s, else %s" % [c.call(n["a"]), c.call(n["c"]), c.call(n["b"])]
		"call":
			return _call_words(n, text, L, fn)
		"attr":
			var a: Dictionary = n["a"]
			var ac := CyCode.span(text, int(a["a0"]), int(a["a1"]))
			var nm := str(n["s"])
			if CONSTS.has(nm) and (CyGlossary.CLASSES.has(ac) or ClassDB.class_exists(ac)):
				return "%s, %s" % [code(ac + "." + nm), CONSTS[nm]]
			if nm in ["x", "y", "z", "w"]:
				return "the %s part of %s" % [nm, code(ac)]
			if nm in ["r", "g", "b", "a"]:
				return "the %s of the colour %s" % [{"r": "red", "g": "green", "b": "blue", "a": "alpha"}[nm], code(ac)]
			if nm == "origin":
				return "where %s is (its origin)" % code(ac)
			if nm == "basis":
				return "how %s is turned (its basis)" % code(ac)
			if L.is_known_class(ac):
				return "%s, from the class %s" % [code(nm), code(ac)]
			return "%s's %s" % [code(ac), code(nm)]
		"index":
			return "item %s of %s" % [c.call(n["i"]), c.call(n["a"])]
		"array":
			var k := (n["items"] as Array).size()
			return "a list of %d item%s: %s" % [k, "" if k == 1 else "s", c.call(n)] if k > 0 else "an empty list " + code("[]")
		"dict":
			var k := (n["items"] as Array).size()
			return "a dictionary of %d entr%s" % [k, "y" if k == 1 else "ies"] if k > 0 else "an empty dictionary " + code("{}")
		"is":
			return "whether %s is%s a %s" % [c.call(n["a"]), " not" if n["neg"] else "", code(str(n["type"]))]
		"as":
			return "%s, taken as a %s" % [c.call(n["a"]), code(str(n["type"]))]
		"await":
			return "waiting for " + c.call(n["a"])
		"lambda":
			return "a small function written right here (a lambda): " + c.call(n)
		"node":
			return "the node " + code(str(n["s"]))
	return c.call(n)


static func _fill(phrase: String, args: Array, recv: String) -> String:
	var out := phrase.replace("{r}", recv)
	for i in 5:
		out = out.replace("{%d}" % i, args[i] if i < args.size() else "…")
	return out


static func _call_words(n: Dictionary, text: String, L: CyLesson, fn: Dictionary) -> String:
	var f: Dictionary = n["f"]
	var args: Array = (n["args"] as Array).map(func(a): return code(_short(CyCode.span(text, int(a["a0"]), int(a["a1"])), 40)))
	var all_args := ", ".join(args)
	if str(f["k"]) == "name":
		var nm := str(f["s"])
		if CyGlossary.FUNCS.has(nm):
			return _fill(str(CyGlossary.FUNCS[nm][0]), args, "")
		if CyGlossary.CLASSES.has(nm) or ClassDB.class_exists(nm) or GdIndex.TYPES.has(nm):
			return "the %s %s" % [code(nm), "(" + all_args + ")" if not args.is_empty() else "(empty)"]
		if L.funcs.has(nm):
			var ret := str(L.funcs[nm].get("ret", ""))
			if ret != "" and ret != "void":
				return "what the function %s (line %d) gives for %s" % [code(nm), int(L.funcs[nm]["line"]), all_args if not args.is_empty() else "no inputs"]
			return "the function %s (line %d) run%s" % [code(nm), int(L.funcs[nm]["line"]), (" with " + all_args) if not args.is_empty() else ""]
		return "%s%s" % [code(nm), "(" + all_args + ")"]
	if str(f["k"]) == "attr":
		var recv := CyCode.span(text, int(f["a"]["a0"]), int(f["a"]["a1"]))
		var m := str(f["s"])
		if m == "new":
			return "a new %s%s" % [code(recv), (" made from " + all_args) if not args.is_empty() else ""]
		if CyGlossary.METHODS.has(m) and not L.is_known_class(recv):
			return _fill(str(CyGlossary.METHODS[m][0]), args, code(_short(recv, 32)))
		var doc := L.doc_of(m, recv)
		if doc != "":
			return "%s's %s%s - %s" % [code(recv), code(m), "(" + all_args + ")", esc(first_sentence(doc, 140))]
		return "%s's %s%s" % [code(_short(recv, 32)), code(m), "(" + all_args + ")"]
	return code(_short(CyCode.span(text, int(n["a0"]), int(n["a1"])), 60))


## What the calls of `n` are (the glossary's meaning, or the game's doc of a function or class) - a line each.
static func _gloss(n: Dictionary, text: String, L: CyLesson) -> Array:
	var out: Array = []
	var seen := {}
	var walk := func(walk: Callable, x: Variant) -> void:
		if not x is Dictionary or (x as Dictionary).is_empty():
			return
		var d: Dictionary = x
		if str(d.get("k", "")) == "call":
			var f: Dictionary = d["f"]
			var key := ""
			var line := ""
			if str(f["k"]) == "name":
				var nm := str(f["s"])
				key = nm
				if CyGlossary.FUNCS.has(nm):
					line = esc(str(CyGlossary.FUNCS[nm][1]))
				elif L.funcs.has(nm):   # (this file's own - its doc's first sentence; never an engine function's words)
					if str(L.funcs[nm].get("doc", "")) != "":
						line = "%s (line %d): %s" % [code(nm + "()"), int(L.funcs[nm]["line"]), esc(first_sentence(str(L.funcs[nm]["doc"])))]
				elif CyEngine.func_about(nm) != "":
					line = "%s: %s" % [code(nm + "()"), esc(CyEngine.func_about(nm))]
				elif class_words(nm) != "":
					line = "%s: %s" % [code(nm), esc(class_words(nm))]
			elif str(f["k"]) == "attr":
				var recv := CyCode.span(text, int(f["a"]["a0"]), int(f["a"]["a1"]))
				var m := str(f["s"])
				key = recv + "." + m
				var doc := L.doc_of(m, recv)
				if m == "new" and L.is_known_class(recv):
					var cd := L.class_about(recv)
					if cd != "":
						line = "%s: %s" % [code(recv), esc(first_sentence(cd))]
					elif CyGlossary.CLASSES.has(recv):
						line = "%s: %s" % [code(recv), esc(str(CyGlossary.CLASSES[recv]))]
				elif m == "new" and class_words(recv) != "":
					line = "%s: %s" % [code(recv), esc(class_words(recv))]
				elif doc != "":
					line = "%s: %s" % [code(recv + "." + m + "()"), esc(first_sentence(doc))]
				elif CyGlossary.METHODS.has(m) and not L.is_known_class(recv):
					line = esc(str(CyGlossary.METHODS[m][1]))
				elif m != "new" and not ((recv == "self" or recv == "") and L.funcs.has(m)):
					# The engine's reference: the receiver's class when it's an engine one, else the usual classes'.
					var em := CyEngine.method_about(m, recv if CyEngine.class_about(recv) != "" else "")
					if not em.is_empty():
						line = "%s: %s [color=#9a8f80](%s)[/color]" % [code(_short(recv, 28) + "." + m + "()"), esc(str(em[0])), esc(str(em[1]))]
			if key != "" and line != "" and not seen.has(key):
				seen[key] = true
				out.append(line)
			walk.call(walk, f)
			for a in d.get("args", []):
				walk.call(walk, a)
			return
		for k in ["a", "b", "c", "i", "f"]:
			if d.has(k):
				walk.call(walk, d[k])
		for it in d.get("items", []):
			if it is Array:
				for y in it:
					walk.call(walk, y)
			else:
				walk.call(walk, it)
	walk.call(walk, n)
	return out


# --- Pictures ---------------------------------------------------------------------------------------

## The picture of a value, when it's a literal one: {t: num / vec / color / array / dict / str / bool / expr, ...}.
static func literal(n: Dictionary, text: String) -> Dictionary:
	if n.is_empty():
		return {"t": "none"}
	var v = _num(n)
	if v != null:
		return {"t": "num", "v": float(v), "s": CyCode.span(text, int(n["a0"]), int(n["a1"]))}
	match str(n["k"]):
		"str":
			return {"t": "str", "s": str(n["s"])}
		"bool":
			return {"t": "bool", "v": str(n["s"]) == "true"}
		"array":
			return {"t": "array", "items": (n["items"] as Array).map(func(x): return CyCode.span(text, int(x["a0"]), int(x["a1"])))}
		"dict":
			return {"t": "dict", "items": (n["items"] as Array).map(func(kv): return [CyCode.span(text, int(kv[0]["a0"]), int(kv[0]["a1"])), CyCode.span(text, int(kv[1]["a0"]), int(kv[1]["a1"]))])}
		"call":
			var f: Dictionary = n["f"]
			var fname := str(f.get("s", "")) if str(f["k"]) == "name" else ""
			var nums: Array = (n["args"] as Array).map(func(a): return _num(a))
			var all_num := not nums.is_empty() and nums.all(func(x): return x != null)
			if fname in ["Vector3", "Vector2", "Vector3i", "Vector2i"] and all_num:
				return {"t": "vec", "v": nums.map(func(x): return float(x)), "s": fname}
			if fname == "Color" and all_num and nums.size() >= 3:
				return {"t": "color", "c": Color(float(nums[0]), float(nums[1]), float(nums[2]), float(nums[3]) if nums.size() > 3 else 1.0)}
			if fname == "Color" and (n["args"] as Array).size() >= 1 and str(n["args"][0].get("k", "")) == "str":
				var hx := str(n["args"][0]["s"]).trim_prefix("\"").trim_suffix("\"")
				return {"t": "color", "c": Color.from_string(hx, Color.MAGENTA)}
			if fname == "Color8" and all_num and nums.size() >= 3:
				return {"t": "color", "c": Color8(int(nums[0]), int(nums[1]), int(nums[2]), int(nums[3]) if nums.size() > 3 else 255)}
		"attr":
			var a: Dictionary = n["a"]
			if str(a.get("k", "")) == "name" and str(a["s"]) == "Color":
				var named := Color.from_string(str(n["s"]).to_lower(), Color(-1, -1, -1))
				if named.r >= 0.0:
					return {"t": "color", "c": named}
	return {"t": "expr"}


## Expression `n` as a tree to draw: {label, sub (what it is), kind (op / call / leaf...), kids}.
static func viz(n: Dictionary, text: String, L: CyLesson, fn: Dictionary, depth := 0) -> Dictionary:
	if n.is_empty():
		return {}
	var code_of := CyCode.span(text, int(n["a0"]), int(n["a1"]))
	if depth >= 4:
		return {"label": _short(code_of, 22), "sub": "…", "kind": "leaf", "kids": []}
	match str(n["k"]):
		"group":
			return viz(n["a"], text, L, fn, depth)
		"bin":
			return {"label": str(n["op"]), "sub": str(CyGlossary.OPS.get(str(n["op"]), [""])[0]), "kind": "op",
				"kids": [viz(n["a"], text, L, fn, depth + 1), viz(n["b"], text, L, fn, depth + 1)]}
		"un":
			return {"label": str(n["op"]), "sub": "not" if str(n["op"]) in ["not", "!"] else "negative", "kind": "op", "kids": [viz(n["a"], text, L, fn, depth + 1)]}
		"tern":
			return {"label": "if / else", "sub": "pick one", "kind": "op",
				"kids": [_tag(viz(n["a"], text, L, fn, depth + 1), "if true"), _tag(viz(n["c"], text, L, fn, depth + 1), "the test"), _tag(viz(n["b"], text, L, fn, depth + 1), "else")]}
		"call":
			var f: Dictionary = n["f"]
			var kids: Array = []
			var label := ""
			var sub := ""
			if str(f["k"]) == "attr":
				label = "." + str(f["s"]) + "()"
				kids.append(_tag(viz(f["a"], text, L, fn, depth + 1), "on"))
				var m := str(f["s"])
				sub = "new object" if m == "new" else (_caption(str(CyGlossary.METHODS[m][1])) if CyGlossary.METHODS.has(m) else _engine_caption(m))
			else:
				label = CyCode.span(text, int(f["a0"]), int(f["a1"])) + "()"
				var nm := str(f.get("s", ""))
				sub = _caption(str(CyGlossary.FUNCS[nm][1])) if CyGlossary.FUNCS.has(nm) else ("make one" if CyGlossary.CLASSES.has(nm) or ClassDB.class_exists(nm) else ("this file's" if L.funcs.has(nm) else (_caption(CyEngine.func_about(nm)) if CyEngine.func_about(nm) != "" else "call")))
			var args: Array = n["args"]
			for a in args.slice(0, 5):
				kids.append(viz(a, text, L, fn, depth + 1))
			if args.size() > 5:
				kids.append({"label": "+%d more" % (args.size() - 5), "sub": "", "kind": "leaf", "kids": []})
			return {"label": _short(label, 22), "sub": sub, "kind": "call", "kids": kids}
		"attr":
			var a: Dictionary = n["a"]
			if str(a.get("k", "")) in ["name", "attr"] and (code_of.length() <= 22):
				return {"label": code_of, "sub": _leaf_sub(n, text, L, fn), "kind": "leaf", "kids": []}
			return {"label": "." + str(n["s"]), "sub": "part of", "kind": "op", "kids": [viz(a, text, L, fn, depth + 1)]}
		"index":
			return {"label": "[ ]", "sub": "item", "kind": "op", "kids": [viz(n["a"], text, L, fn, depth + 1), _tag(viz(n["i"], text, L, fn, depth + 1), "which")]}
		"array":
			var items: Array = n["items"]
			if items.is_empty() or code_of.length() <= 22:
				return {"label": _short(code_of, 22), "sub": "list", "kind": "leaf", "kids": []}
			var kids: Array = []
			for it in items.slice(0, 5):
				kids.append(viz(it, text, L, fn, depth + 1))
			return {"label": "[ ]", "sub": "list of %d" % items.size(), "kind": "op", "kids": kids}
		"await":
			return {"label": "await", "sub": "wait for", "kind": "op", "kids": [viz(n["a"], text, L, fn, depth + 1)]}
		"is", "as":
			return {"label": str(n["k"]) + " " + str(n["type"]), "sub": "type test" if str(n["k"]) == "is" else "taken as", "kind": "op", "kids": [viz(n["a"], text, L, fn, depth + 1)]}
	return {"label": _short(code_of, 22), "sub": _leaf_sub(n, text, L, fn), "kind": "leaf", "kids": []}


static func _tag(v: Dictionary, tag: String) -> Dictionary:
	if not v.is_empty():
		v["tag"] = tag
	return v


## A class's words: the glossary's, else the engine's reference ("" - neither knows it).
static func class_words(nm: String) -> String:
	return str(CyGlossary.CLASSES.get(nm, "")) if CyGlossary.CLASSES.has(nm) else CyEngine.class_about(nm)


## A method's caption from the engine's reference ("method" - not one of the engine's).
static func _engine_caption(m: String) -> String:
	var em := CyEngine.method_about(m)
	return _caption(str(em[0])) if not em.is_empty() else "method"


static func _caption(meaning: String) -> String:
	var k := meaning.find(": ")
	var c := meaning.substr(k + 2) if k >= 0 else meaning
	for sep in [" - ", " (", ".", ";"]:
		var j := c.find(sep)
		if j > 0:
			c = c.substr(0, j)
	return _short(c, 24)


static func _leaf_sub(n: Dictionary, text: String, L: CyLesson, fn: Dictionary) -> String:
	match str(n["k"]):
		"num":
			return "number"
		"str":
			return "text"
		"bool", "null":
			return "value"
		"dict":
			return "dictionary"
		"lambda":
			return "lambda"
		"node":
			return "node"
		"name":
			var nm := str(n["s"])
			if (fn.get("params", {}) as Dictionary).has(nm):
				return "input"
			if (fn.get("locals", {}) as Dictionary).has(nm):
				return "local"
			if L.consts.has(nm):
				return "= " + _short(str(L.consts[nm]["value"]), 14)
			if L.vars.has(nm):
				return "variable"
			if CONSTS.has(nm):
				return "constant"
			if CyGlossary.CLASSES.has(nm) or L.is_known_class(nm):
				return "class"
			return "name"
		"attr":
			var nm := str(n["s"])
			if CONSTS.has(nm):
				return _short(str(CONSTS[nm]).split(" - ")[0], 16)
			return "part of"
	return ""
