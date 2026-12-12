extends RefCounted
## Proteas's two printers over one tree (pt_gd.gd's, pt_read.gd's): pt(items) - the Proteas text, gd(items) - the
## GDScript. Line for line: a statement starts on its own line in both (or after a ; - a full stop in Proteas), an
## expression breaks where its source did, blank and comment lines stay - so line n of one is line n of the other
## (breakpoints, errors and the stack need no mapping). No class_name (loaded by path).
##
## The mapping (the Archive's Proteas book has it whole):
##   a.f()            a f                       f()               self f
##   a.f(x, y)        a f: x with: y            self.f()          (self) f
##   Vector3(1, 2)    Vector3 new: 1 with: 2    Node3D.new()      Node3D new
##   a.b              a.b                       a[i]              a[i]
##   x = 1            x := 1.                   return x          ^x.
##   var x := 1       | x := 1 |                var x: int = 1    | x <int> = 1 |
##   [1, 2]           {1. 2}                    {"a": 1}          #{'a' -> 1}
##   "text"           'text'                    &"name"           #name
##   ^"path"          @'path'                   # note            " note"
##   func(x): x * 2   [:x | x * 2]              null              nil
##   if c: ... elif d: ... else: ...   c ifTrue: [ ... ] ifFalse: d ifTrue: [ ... ] ifFalse: [ ... ].
##   for x in xs: ...                  xs do: [:x | ... ].
##   while c: ...                      [c] whileTrue: [ ... ].
##   match x: 1, 2: ...                x match: [ 1, 2 -> [ ... ] ].
##   func f(a, b: int = 2) -> T: ...   f: a with: b <int> = 2 ^<T> [ ... ]
##   @export var / @tool / extends X / class_name Y      <export> | ... | / <tool> / <extends: X> / <class_name: Y>
## Operators (+ - * / % ** and or not in is as == != < > <= >= & | ^ ~ << >> await, the if-else expression) are
## GDScript's, with its precedence; a keyword message inside one takes parentheses.

## The built-in types: `T(...)` constructs one (Proteas: T new: ...); any other `T.new(...)`.
const BUILTIN := ["bool", "int", "float", "String", "StringName", "NodePath", "Vector2", "Vector2i", "Vector3", "Vector3i",
	"Vector4", "Vector4i", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis",
	"Projection", "Color", "RID", "Callable", "Signal", "Dictionary", "Array", "PackedByteArray", "PackedInt32Array",
	"PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array",
	"PackedVector3Array", "PackedColorArray", "PackedVector4Array"]

var buf: PackedStringArray = []
var lang := "pt"
var _dot := -1        # (pt: where the last full stop went - a closing bracket right after takes its place)
var _tc := ""         # (a comment that ends the line: written at its end - after any closing brackets)


static func pt(items: Array, ends_nl := true) -> String:
	var o = load("res://scripts/proteas/pt_out.gd").new()
	o.lang = "pt"
	o.body(items, true)
	return o.done(ends_nl)


static func gd(items: Array, ends_nl := true) -> String:
	var o = load("res://scripts/proteas/pt_out.gd").new()
	o.lang = "gd"
	o.body(items, true)
	return o.done(ends_nl)


## One expression as text (the REPL's echo).
static func expr_text(e: Dictionary, language: String) -> String:
	var o = load("res://scripts/proteas/pt_out.gd").new()
	o.lang = language
	o.ex(e)
	return "".join(o.buf)


func done(ends_nl: bool) -> String:
	_flush()
	var s := "".join(buf)
	if s.begins_with("\n"):
		s = s.substr(1)
	return s + ("\n" if ends_nl else "")


func w(s: String) -> void:
	# right after a line break the break's own indent stands for the space before an operator
	if s.begins_with(" ") and not buf.is_empty() and buf[-1].begins_with("\n") and buf[-1].strip_edges() == "":
		s = s.substr(1)
	buf.append(s)


## A comment that ends this line (written when the line ends).
func line_comment(c: String) -> void:
	_tc += " " + comment(c)


func _flush() -> void:
	if _tc != "":
		buf.append(_tc)
		_tc = ""


func nl(ws: String) -> void:
	_flush()
	if not buf.is_empty():
		var last := buf[-1]
		var lead := last.strip_edges(true, false)
		if last.ends_with(" ") and not lead.begins_with("#") and not lead.begins_with("\"") and not lead.begins_with("`"):
			buf[-1] = last.rstrip(" ")
	buf.append("\n" + ws)


## The line breaks before an element (its comments with them).
func breaks(pre: Variant) -> void:
	if pre == null:
		return
	for b: Dictionary in pre:
		if b["c"] != null:
			line_comment(str(b["c"]))
		elif b["bs"]:
			w(" \\")
		nl(str(b["ws"]))


func comment(c: String) -> String:
	if lang == "gd":
		return "#" + c
	return "\"" + c.replace("\"", "\"\"") + "\""


# --- statements -----------------------------------------------------------------------------------------------------

## A list of statements (a file's, a block's). `top`: the file's (its first line has no break before it).
func body(items: Array, top := false) -> void:
	for it: Dictionary in items:
		stmt(it)


func line_start(it: Dictionary) -> void:
	if it.get("same", false):
		if lang == "gd":
			w("; " if not it.get("first_in_block", false) else " ")
		else:
			if not buf.is_empty() and buf[-1] == " |" and it["k"] != "var":
				w(".")   # (| x := 1 |. x += 2 - the bar would read as an or)
			w(" ")
	else:
		nl(str(it.get("ws", "")))


func term() -> void:
	if lang == "pt":
		_dot = buf.size()
		w(".")


## A closing bracket: a full stop right before it gives way.
func close(s := " ]") -> void:
	if _dot >= 0 and _dot == buf.size() - 1:
		buf[_dot] = ""
	_dot = -1
	w(s)


func stmt(it: Dictionary) -> void:
	var k: String = it["k"]
	match k:
		"blank":
			nl(str(it.get("ws", "")))
			return
		"cmt":
			nl(str(it.get("ws", "")))
			w(comment(str(it["v"])))
			return
		"raw":
			var ls: Array = it["lines"]
			for j in ls.size():
				if j == 0 and it.get("same", false):
					w(" ")
				else:
					_flush()
					buf.append("\n")
				if lang == "gd":
					w(str(ls[j]))
				else:
					var s := str(ls[j])
					var ind := s.substr(0, s.length() - s.strip_edges(true, false).length())
					w(ind + "`" + s.substr(ind.length()) + "`")
			return
	line_start(it)
	match k:
		"expr":
			ex(it["e"], 0)
			term()
		"assign":
			ex(it["t"], 0)
			w(" " + (":=" if lang == "pt" and it["op"] == "=" else str(it["op"])) + " ")
			ex(it["v"], 0)
			term()
		"var":
			annos(it.get("annos", []))
			if it.get("static", false):
				w("static ")
			if lang == "gd":
				w("var " + str(it["n"]))
				if it["type"] != null:
					w(": " + str(it["type"]))
				if it["op"] != "":
					w(" " + str(it["op"]) + " ")
					ex(it["v"], 0)
				if it.has("acc_names"):
					var ns: Array = []
					for a: Array in it["acc_names"]:
						ns.append("%s = %s" % [a[0], a[1]])
					w(": " + ", ".join(ns))
				elif it.has("body"):
					w(":")
					block_body(it, false)
			else:
				w("| " + str(it["n"]))
				if it["type"] != null:
					w(" <" + str(it["type"]) + ">")
				if it["op"] != "":
					w(" " + str(it["op"]) + " ")
					ex(it["v"], 0)
				w(" |")
				if it.has("acc_names"):
					for a: Array in it["acc_names"]:
						w(" %s: #%s" % [a[0], a[1]])
				elif it.has("body"):
					w(" [")
					block_body(it, false)
		"acc":
			if lang == "gd":
				w(str(it["n"]))
				if it["p"] != null:
					w("(" + str(it["p"]) + (": " + str(it["ptype"]) if it["ptype"] != null else "") + ")")
				w(":")
			else:
				w(str(it["n"]))
				if it["p"] != null:
					w(": " + str(it["p"]) + (" <" + str(it["ptype"]) + ">" if it["ptype"] != null else ""))
				w(" [")
			block_body(it, false)
		"const":
			w("const " + str(it["n"]))
			if it["type"] != null:
				w((": " if lang == "gd" else " <") + str(it["type"]) + ("" if lang == "gd" else ">"))
			w(" " + str(it["op"]) + " ")
			ex(it["v"], 0)
			term()
		"ret":
			if lang == "gd":
				w("return")
				if it["e"] != null:
					w(" ")
					ex(it["e"], 0)
			else:
				w("^")
				if it["e"] != null:
					ex(it["e"], 0)
				term()
		"pass", "break", "continue", "breakpoint":
			w(k)
			term()
		"signal":
			w("signal " if lang == "gd" else "signal ")
			if lang == "gd":
				w(str(it["n"]))
				if it["params"] != null:
					w("(")
					param_list(it["params"])
					w(")")
			else:
				if it["params"] == null:
					w(str(it["n"]))
				elif (it["params"] as Array).is_empty():
					w(str(it["n"]) + "()")
				else:
					kw_params(str(it["n"]), it["params"])
				term()
		"enum":
			w("enum " + (str(it["n"]) + " " if it["n"] != "" else ""))
			ex(it, 0)
		"classname":
			if lang == "gd":
				w("class_name " + str(it["n"]))
				if it["ext"] != null:
					w(" extends " + str(it["ext"]))
			else:
				w("<class_name: " + str(it["n"]))
				if it["ext"] != null:
					w(" extends: " + str(it["ext"]))
				w(">")
		"extends":
			if lang == "gd":
				w("extends " + (str(it["v"]) if it["v"] != null else "\"" + str(it["path"]) + "\""))
			else:
				w("<extends: " + (str(it["v"]) if it["v"] != null else "'" + str(it["path"]).replace("'", "''") + "'") + ">")
		"anno":
			annos(it["annos"], false)
		"class":
			if lang == "gd":
				w("class " + str(it["n"]))
				if it["ext"] != null:
					w(" extends " + ("\"" + str(it["path"]) + "\"" if it.has("path") else "") + str(it["ext"]))
				w(":")
			else:
				if it["ext"] != null:
					w(("'" + str(it["path"]).replace("'", "''") + "'" if it.has("path") else "") + str(it["ext"]) + " subclass: #" + str(it["n"]) + " [")
				else:
					w("class " + str(it["n"]) + " [")
			block_body(it, false)
		"func":
			func_head(it)
			if it.get("abstract", false):
				if lang == "pt":
					term()
				return
			block_body(it, false)
		"if":
			if_stmt(it)
		"while":
			if lang == "gd":
				w("while ")
				ex(it["c"], 0)
				w(":")
			else:
				w("[")
				ex(it["c"], 0)
				w("] whileTrue: [")
			block_body(it, true)
		"for":
			if lang == "gd":
				w("for " + str(it["v"]))
				if it["type"] != null:
					w(": " + str(it["type"]))
				w(" in ")
				ex(it["it"], 0)
				w(":")
			else:
				ex(it["it"], 1)
				w(" do: [:" + str(it["v"]))
				if it["type"] != null:
					w(" <" + str(it["type"]) + ">")
				w(" |")
			block_body(it, true)
		"match":
			match_stmt(it)
		_:
			w("?" + k)
	if it.get("semi", false) and lang == "gd":
		w(";")
	if it.has("tc"):
		line_comment(str(it["tc"]))


func annos(list: Array, inline := true) -> void:
	for a: Dictionary in list:
		if lang == "gd":
			w("@" + str(a["n"]))
			if a["args"] != null:
				w("(")
				arg_list(a["args"])
				w(")")
		else:
			w("<" + str(a["n"]))
			if a["args"] != null:
				var args: Array = a["args"]["args"]
				if args.is_empty():
					w(":")
				for j in args.size():
					w(": " if j == 0 else " with: ")
					ex(args[j], 3)
			w(">")
		w(" ")
	if not inline and not buf.is_empty() and buf[-1] == " ":
		buf[-1] = ""


func param_list(ps: Array) -> void:
	for j in ps.size():
		var p: Dictionary = ps[j]
		if j > 0:
			w(", ")
		breaks(p.get("pre"))
		w(str(p["n"]))
		if p["type"] != null:
			w(": " + str(p["type"]))
		if p["op"] != "":
			w(" " + str(p["op"]) + " ")
			ex(p["v"], 0)


## pt: name: a <T> := d with: b ...
func kw_params(n: String, ps: Array) -> void:
	for j in ps.size():
		var p: Dictionary = ps[j]
		w((n + ": ") if j == 0 else " with: ")
		breaks(p.get("pre"))
		w(str(p["n"]))
		if p["type"] != null:
			w(" <" + str(p["type"]) + ">")
		if p["op"] != "":
			w(" " + str(p["op"]) + " ")
			ex(p["v"], 3)


func func_head(it: Dictionary) -> void:
	annos(it.get("annos", []))
	if it.get("static", false):
		w("static ")
	if lang == "gd":
		w("func " + str(it["n"]) + "(")
		param_list(it["params"])
		w(")")
		if it["ret"] != null:
			w(" -> " + str(it["ret"]))
		if not it.get("abstract", false):
			w(":")
	else:
		if (it["params"] as Array).is_empty():
			w(str(it["n"]))
		else:
			kw_params(str(it["n"]), it["params"])
		if it["ret"] != null:
			w(" ^<" + str(it["ret"]) + ">")
		if not it.get("abstract", false):
			w(" [")


## A block's body after its header: the header comment, the statements (inline: on the header's line), and - pt - the
## closing bracket after its last line of code (`stmt_term`: a full stop after it - a statement - or not: a declaration).
func block_body(it: Dictionary, stmt_term: bool, closing := true) -> void:
	if it.has("hc"):
		line_comment(str(it["hc"]))
	var items: Array = it.get("body", [])
	if it.get("inline", false) and not items.is_empty():
		(items[0] as Dictionary)["first_in_block"] = true
	var last := -1
	for j in items.size():
		if not (items[j]["k"] in ["blank", "cmt"]):
			last = j
	for j in items.size():
		var s: Dictionary = items[j]
		if j == last and closing and lang == "pt":
			stmt(s)   # (its comment waits for the line's end: the bracket goes first)
			close()
			if stmt_term:
				term()
		else:
			stmt(s)
	if last < 0 and closing and lang == "pt":
		close()
		if stmt_term:
			term()


func if_stmt(it: Dictionary) -> void:
	var brs: Array = it["branches"]
	var has_else: bool = it["else"] != null
	for j in brs.size():
		var b: Dictionary = brs[j]
		var final: bool = j == brs.size() - 1 and not has_else
		if lang == "gd":
			if j > 0:
				nl(str(b["ws"]))
			w(("if " if j == 0 else "elif "))
			ex(b["c"], 0)
			w(":")
		else:
			if j > 0:
				nl(str(b["ws"]))
				w("] ifFalse: ")
			ex(b["c"], 1)
			w(" ifTrue: [")
		block_body(b, true, final)
	if has_else:
		var e: Dictionary = it["else"]
		nl(str(e["ws"]))
		w("else:" if lang == "gd" else "] ifFalse: [")
		block_body(e, true, true)


func match_stmt(it: Dictionary) -> void:
	if lang == "gd":
		w("match ")
		ex(it["e"], 0)
		w(":")
	else:
		ex(it["e"], 1)
		w(" match: [")
	if it.has("hc"):
		line_comment(str(it["hc"]))
	var brs: Array = it["branches"]
	for j in brs.size():
		var b: Dictionary = brs[j]
		for l: Dictionary in b.get("lead", []):
			stmt(l)
		nl(str(b["ws"]))
		var ps: Array = b["pats"]
		for q in ps.size():
			if q > 0:
				w(", ")
			pat(ps[q])
		if b["guard"] != null:
			w(" when " if lang == "gd" else " when: ")
			ex(b["guard"], 0)
		w(":" if lang == "gd" else " -> [")
		if lang == "pt" and j == brs.size() - 1:
			# the match's own bracket closes with the last branch's
			var hc0: Variant = b.get("hc")
			block_body(b, false, true)
			close()
			term()
		else:
			block_body(b, false, true)
	if brs.is_empty() and lang == "pt":
		close()
		term()


func pat(p: Dictionary) -> void:
	match p["k"]:
		"pvar":
			w("var " + str(p["n"]))
		"rest":
			w("..")
		_:
			ex(p, 0)


# --- expressions ----------------------------------------------------------------------------------------------------

## The binary operators' precedences (pt_gd.gd's) - for parentheses around keyword messages.
const BIN := {
	"or": 2, "||": 2, "and": 4, "&&": 4, "in": 8, "not in": 8,
	"<": 10, ">": 10, "==": 10, "!=": 10, "<=": 10, ">=": 10,
	"|": 12, "^": 14, "&": 16, "<<": 18, ">>": 18, "+": 20, "-": 20, "*": 22, "/": 22, "%": 22,
	"**": 26, "is": 28, "is not": 28, "as": 28,
}


## A call written as a keyword message in Proteas (it has arguments) - it needs parentheses as an operand.
static func is_kw(e: Dictionary) -> bool:
	return e["k"] == "call" and not (e["args"] as Array).is_empty()


## `ctx`: 0 - free (a statement, an assignment's value, an array item); 1 - an operand / receiver (a keyword message takes
## parentheses); 3 - a keyword message's argument (the same).
func ex(e: Dictionary, ctx := 0) -> void:
	breaks(e.get("pre"))
	var k: String = e["k"]
	if lang == "pt" and ctx > 0 and is_kw(e):
		w("(")
		ex_inner(e)
		w(")")
		return
	ex_inner(e)


func ex_inner(e: Dictionary) -> void:
	var k: String = e["k"]
	match k:
		"name":
			var v: String = e["v"]
			w("nil" if lang == "pt" and v == "null" else ("null" if lang == "gd" and v == "nil" else v))
		"num":
			w(str(e["v"]))
		"str":
			string(e)
		"node":
			w(str(e["v"]))
		"sym":
			w(str(e["v"]))
		"paren":
			w("(")
			if lang == "pt" and (is_kw(e["e"]) or (e["e"]["k"] == "name" and e["e"]["v"] == "self")):
				w("(")
				ex(e["e"], 0)
				w(")")
			else:
				ex(e["e"], 0)
			breaks(e.get("cpre"))
			w(")")
		"un":
			var op: String = e["op"]
			w(op + (" " if op in ["not", "await"] else ""))
			ex(e["e"], 1)
		"bin":
			ex(e["l"], 1)
			breaks(e.get("opre"))
			w(" " + str(e["op"]) + " ")
			ex(e["r"], 1)
		"tern":
			ex(e["a"], 1)
			breaks(e.get("ipre"))
			w(" if ")
			ex(e["c"], 1)
			breaks(e.get("epre"))
			w(" else ")
			ex(e["b"], 1)
		"field":
			ex(e["e"], 1)
			w("." + str(e["n"]))
		"sub":
			ex(e["e"], 1)
			w("[")
			ex(e["i"], 0)
			w("]")
		"call":
			send(e)
		"arr":
			w("[" if lang == "gd" else "{")
			var items: Array = e["items"]
			for j in items.size():
				if j > 0:
					w(", " if lang == "gd" else ". ")
				ex(items[j], 0)
			if e.get("trail", false):
				w("," if lang == "gd" else ".")
			breaks(e.get("cpre"))
			w("]" if lang == "gd" else "}")
		"dict", "enum":
			var is_enum := k == "enum"
			w("{" if lang == "gd" or is_enum else "#{")
			var items2: Array = e["items"]
			for j in items2.size():
				var kv: Array = items2[j]
				if j > 0:
					w(", " if lang == "gd" else ". ")
				ex(kv[0], 0 if lang == "gd" else 1)
				if kv[2] == ":":
					w(": " if lang == "gd" else " -> ")
					ex(kv[1], 0)
				elif kv[2] == "=":
					w(" = ")
					ex(kv[1], 0)
			if e.get("trail", false):
				w("," if lang == "gd" else ".")
			breaks(e.get("cpre"))
			w("}")
		"lambda":
			lam(e)
		_:
			w("?" + k)


func string(e: Dictionary) -> void:
	var p: String = e.get("p", "")
	var q: String = e.get("q", "\"")
	var v: String = e["v"]
	if lang == "gd":
		w(p + q + v + q)
		return
	# pt: '...' - a ' doubled, a \" GDScript's plain "; three quotes: '''...''' as it is
	var pp: String = {"": "", "&": "#", "^": "@", "$": "$", "r": "r"}.get(p, p)
	if q.length() == 3:
		if not v.begins_with("\n"):
			pp = "t" if pp == "" else pp + "t"
		w(pp + "'''" + v + "'''")
		return
	if p == "&" and v.is_valid_identifier() and q == "\"":
		w("#" + v)
		return
	var body := v.replace("\\\"", "\"").replace("'", "''") if q == "\"" else v.replace("\\'", "'").replace("'", "''")
	# (a GDScript '...' keeps its quotes: Proteas writes it s'...')
	if q == "'":
		pp = "s" + pp if pp == "" else pp + "s"
	w(pp + "'" + body + "'")


func send(e: Dictionary) -> void:
	var recv: Variant = e["recv"]
	var n: String = e["n"]
	var args: Array = e["args"]
	if lang == "gd":
		if recv != null:
			ex(recv, 1)
			w(".")
		w(n + "(")
		arg_list(e)
		w(")")
		return
	# pt
	if recv == null:
		if n in BUILTIN:
			w(n)
			n = "new"
		elif args.is_empty():
			w("self")
		else:
			# (a message with arguments leaves its receiver out: self, or a global function)
			for j in args.size():
				w((n + ": ") if j == 0 else " with: ")
				ex(args[j], 3)
			if e.get("trail", false):
				w(" ,")
			breaks(e.get("cpre"))
			return
	elif recv["k"] == "name" and recv["v"] == "self":
		w("(self)")
	else:
		ex(recv, 1)
	if args.is_empty():
		w(" " + n)
		breaks(e.get("cpre"))
		return
	for j in args.size():
		w((" " + n + ": ") if j == 0 else " with: ")
		ex(args[j], 3)
	if e.get("trail", false):
		w(" ,")
	breaks(e.get("cpre"))


func arg_list(c: Dictionary) -> void:
	var args: Array = c["args"]
	for j in args.size():
		if j > 0:
			w(", ")
		ex(args[j], 0)
	if c.get("trail", false):
		w(",")
	breaks(c.get("cpre"))


func lam(e: Dictionary) -> void:
	if lang == "gd":
		w("func(")
		param_list(e["params"])
		w(")")
		if e["ret"] != null:
			w(" -> " + str(e["ret"]))
		w(":")
		if e.has("hc"):
			line_comment(str(e["hc"]))
		var items: Array = e["body"]
		if e.get("inline", true) and not items.is_empty():
			(items[0] as Dictionary)["first_in_block"] = true
		for s: Dictionary in items:
			stmt(s)
		return
	w("[")
	var ps: Array = e["params"]
	for p: Dictionary in ps:
		w(":" + str(p["n"]))
		if p["type"] != null:
			w(" <" + str(p["type"]) + ">")
		if p["op"] != "":
			w(" " + str(p["op"]) + " ")
			ex(p["v"], 3)
		w(" ")
	if e["ret"] != null:
		w("^<" + str(e["ret"]) + "> ")
	if not ps.is_empty() or e["ret"] != null:
		w("|")
	if e.has("hc"):
		line_comment(str(e["hc"]))
	var items2: Array = e["body"]
	for s2: Dictionary in items2:
		stmt(s2)
	close()
