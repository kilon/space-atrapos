extends RefCounted
## Proteas's GDScript printer over the one tree (pt_gd.gd's, pt_read.gd's); the Proteas printer is pt_ph.gd (pt() here
## hands it over). Line for line: a statement starts on its own line (or after a ;), an expression breaks where its
## source did (a backslash outside brackets), blank and comment lines stay. The brackets GDScript's precedence needs
## are added (Proteas's own are Pharo's). No class_name (loaded by path).

const PH := preload("res://scripts/proteas/pt_ph.gd")
const BUILTIN := PH.BUILTIN

var buf: PackedStringArray = []
var _tc := ""         # (a comment that ends the line: written at its end)
var depth := 0        # (brackets open: a line break outside them takes a backslash)


static func pt(items: Array, ends_nl := true, klass := "Script") -> String:
	return PH.pt(items, ends_nl, klass)


static func gd(items: Array, ends_nl := true) -> String:
	var o = load("res://scripts/proteas/pt_out.gd").new()
	o.body(items)
	return o.done(ends_nl)


## One expression as text (the REPL's echo).
static func expr_text(e: Dictionary, language: String) -> String:
	if language == "pt":
		return PH.expr_text(e)
	var o = load("res://scripts/proteas/pt_out.gd").new()
	o.depth = 1
	o.ex(e)
	o._flush()
	return "".join(o.buf)


func done(ends_nl: bool) -> String:
	_flush()
	var s := "".join(buf)
	if s.begins_with("\n"):
		s = s.substr(1)
	return s + ("\n" if ends_nl else "")


func w(s: String) -> void:
	if s.begins_with(" ") and not buf.is_empty() and buf[-1].begins_with("\n") and buf[-1].strip_edges() == "":
		s = s.substr(1)
	buf.append(s)


func line_comment(c: String) -> void:
	_tc += " #" + c


func _flush() -> void:
	if _tc != "":
		# (a comment on a line of its own: no space before it)
		if not buf.is_empty() and buf[-1].begins_with("\n") and buf[-1].strip_edges() == "":
			_tc = _tc.substr(1)
		buf.append(_tc)
		_tc = ""


func nl(ws: String) -> void:
	_flush()
	if not buf.is_empty():
		var last := buf[-1]
		if last.ends_with(" ") and not last.strip_edges(true, false).begins_with("#"):
			buf[-1] = last.rstrip(" ")
	buf.append("\n" + ws)


func breaks(pre: Variant) -> void:
	if pre == null:
		return
	for b: Dictionary in pre:
		if b["c"] != null:
			line_comment(str(b["c"]))
		elif depth == 0:
			w(" \\")
		nl(str(b["ws"]))


# --- statements -----------------------------------------------------------------------------------------------------

func body(items: Array) -> void:
	for it: Dictionary in items:
		stmt(it)


func line_start(it: Dictionary) -> void:
	if it.get("same", false):
		w("; " if not it.get("first_in_block", false) else " ")
	else:
		nl(str(it.get("ws", "")))


func stmt(it: Dictionary) -> void:
	var k: String = it["k"]
	match k:
		"blank":
			nl(str(it.get("ws", "")))
			return
		"cmt":
			nl(str(it.get("ws", "")))
			w("#" + str(it["v"]))
			return
		"raw":
			var ls: Array = it["lines"]
			for j in ls.size():
				if j == 0 and it.get("same", false):
					w(" " + str(ls[j]).strip_edges(true, false))
				else:
					_flush()
					buf.append("\n" + str(ls[j]))
			return
	line_start(it)
	match k:
		"expr":
			ex(it["e"])
		"assign":
			ex(it["t"])
			w(" " + str(it["op"]) + " ")
			ex(it["v"])
		"var":
			annos(it.get("annos", []))
			if it.get("static", false):
				w("static ")
			w("var " + str(it["n"]))
			if it["type"] != null:
				w(": " + str(it["type"]))
			if it["op"] != "":
				w(" " + str(it["op"]) + " ")
				ex(it["v"])
			if it.has("acc_names"):
				var ns: Array = []
				for a: Array in it["acc_names"]:
					ns.append("%s = %s" % [a[0], a[1]])
				w(": " + ", ".join(ns))
			elif it.has("body"):
				w(":")
				block_body(it)
		"acc":
			w(str(it["n"]))
			if it["p"] != null:
				w("(" + str(it["p"]) + (": " + str(it["ptype"]) if it["ptype"] != null else "") + ")")
			w(":")
			block_body(it)
		"const":
			w("const " + str(it["n"]))
			if it["type"] != null:
				w(": " + str(it["type"]))
			w(" " + str(it["op"]) + " ")
			ex(it["v"])
		"ret":
			w("return")
			if it["e"] != null:
				w(" ")
				ex(it["e"])
		"pass", "break", "continue", "breakpoint":
			w(k)
		"signal":
			w("signal " + str(it["n"]))
			if it["params"] != null:
				w("(")
				depth += 1
				param_list(it["params"])
				depth -= 1
				w(")")
		"enum":
			w("enum " + (str(it["n"]) + " " if it["n"] != "" else ""))
			ex_inner(it)
		"classname":
			w("class_name " + str(it["n"]))
			if it["ext"] != null:
				w(" extends " + str(it["ext"]))
		"extends":
			w("extends " + (str(it["v"]) if it["v"] != null else "\"" + str(it["path"]) + "\""))
		"anno":
			annos(it["annos"])
			if not buf.is_empty() and buf[-1] == " ":
				buf[-1] = ""
		"class":
			w("class " + str(it["n"]))
			if it["ext"] != null:
				w(" extends " + ("\"" + str(it["path"]) + "\"" if it.has("path") else "") + str(it["ext"]))
			w(":")
			block_body(it)
		"func":
			annos(it.get("annos", []))
			if it.get("static", false):
				w("static ")
			w("func " + str(it["n"]) + "(")
			depth += 1
			param_list(it["params"])
			depth -= 1
			w(")")
			if it["ret"] != null:
				w(" -> " + str(it["ret"]))
			if not it.get("abstract", false):
				w(":")
				block_body(it)
		"if":
			var brs: Array = it["branches"]
			for j in brs.size():
				var b: Dictionary = brs[j]
				if j > 0:
					nl(str(b["ws"]))
				w("if " if j == 0 else "elif ")
				ex(b["c"])
				w(":")
				block_body(b)
			if it["else"] != null:
				nl(str(it["else"]["ws"]))
				w("else:")
				block_body(it["else"])
		"while":
			w("while ")
			ex(it["c"])
			w(":")
			block_body(it)
		"for":
			w("for " + str(it["v"]))
			if it["type"] != null:
				w(": " + str(it["type"]))
			w(" in ")
			ex(it["it"])
			w(":")
			block_body(it)
		"match":
			w("match ")
			ex(it["e"])
			w(":")
			if it.has("hc"):
				line_comment(str(it["hc"]))
			for b2: Dictionary in it["branches"]:
				for l: Dictionary in b2.get("lead", []):
					stmt(l)
				nl(str(b2["ws"]))
				var ps: Array = b2["pats"]
				for q in ps.size():
					if q > 0:
						w(", ")
					var p: Dictionary = ps[q]
					if p["k"] == "pvar":
						w("var " + str(p["n"]))
					elif p["k"] == "rest":
						w("..")
					else:
						ex(p)
				if b2["guard"] != null:
					w(" when ")
					ex(b2["guard"])
				w(":")
				block_body(b2)
		_:
			w("?" + k)
	if it.get("semi", false):
		w(";")
	if it.has("tc"):
		line_comment(str(it["tc"]))


func annos(list: Array) -> void:
	for a: Dictionary in list:
		w("@" + str(a["n"]))
		if a["args"] != null:
			w("(")
			depth += 1
			arg_list(a["args"])
			depth -= 1
			w(")")
		w(" ")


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
			ex(p["v"])


func block_body(it: Dictionary) -> void:
	if it.has("hc"):
		line_comment(str(it["hc"]))
	var items: Array = it.get("body", [])
	if it.get("inline", false) and not items.is_empty():
		(items[0] as Dictionary)["first_in_block"] = true
	var d := depth
	depth = 0
	for s: Dictionary in items:
		stmt(s)
	depth = d


# --- expressions ----------------------------------------------------------------------------------------------------

func kid(p: Dictionary, side: String, c: Dictionary) -> void:
	ex(c, PH.need_gd(p, side, c))


## `need`: GDScript's precedence wants brackets round it (a paren already has them).
func ex(e: Dictionary, need := false) -> void:
	breaks(e.get("pre"))
	if need and e["k"] != "paren":
		w("(")
		depth += 1
		ex_inner(e)
		depth -= 1
		w(")")
	else:
		ex_inner(e)


func ex_inner(e: Dictionary) -> void:
	var k: String = e["k"]
	match k:
		"name":
			w(str(e["v"]))
		"num", "node":
			w(str(e["v"]))
		"str":
			w(str(e.get("p", "")) + str(e["q"]) + str(e["v"]) + str(e["q"]))
		"paren":
			w("(")
			depth += 1
			ex(e["e"])
			breaks(e.get("cpre"))
			depth -= 1
			w(")")
		"un":
			var op: String = e["op"]
			w(op + (" " if op in ["not", "await"] else ""))
			kid(e, "e", e["e"])
		"bin":
			kid(e, "l", e["l"])
			breaks(e.get("opre"))
			w(" " + str(e["op"]) + " ")
			kid(e, "r", e["r"])
		"tern":
			kid(e, "a", e["a"])
			breaks(e.get("ipre"))
			w(" if ")
			kid(e, "c", e["c"])
			breaks(e.get("epre"))
			w(" else ")
			kid(e, "b", e["b"])
		"field":
			kid(e, "recv", e["e"])
			w("." + str(e["n"]))
		"sub":
			kid(e, "recv", e["e"])
			w("[")
			depth += 1
			ex(e["i"])
			depth -= 1
			w("]")
		"call":
			if e["recv"] != null:
				kid(e, "recv", e["recv"])
				w(".")
			w(str(e["n"]) + "(")
			depth += 1
			arg_list(e)
			depth -= 1
			w(")")
		"arr":
			w("[")
			depth += 1
			var items: Array = e["items"]
			for j in items.size():
				if j > 0:
					w(", ")
				ex(items[j])
			if e.get("trail", false):
				w(",")
			breaks(e.get("cpre"))
			depth -= 1
			w("]")
		"dict", "enum":
			w("{")
			depth += 1
			var items2: Array = e["items"]
			for j in items2.size():
				var kv: Array = items2[j]
				if j > 0:
					w(", ")
				ex(kv[0])
				if kv[2] == ":":
					w(": ")
					ex(kv[1])
				elif kv[2] == "=":
					w(" = ")
					ex(kv[1])
			if e.get("trail", false):
				w(",")
			breaks(e.get("cpre"))
			depth -= 1
			w("}")
		"lambda":
			w("func(")
			depth += 1
			param_list(e["params"])
			depth -= 1
			w(")")
			if e["ret"] != null:
				w(" -> " + str(e["ret"]))
			w(":")
			if e.has("hc"):
				line_comment(str(e["hc"]))
			var items3: Array = e["body"]
			if e.get("inline", true) and not items3.is_empty():
				(items3[0] as Dictionary)["first_in_block"] = true
			var d := depth
			depth = 0
			for s: Dictionary in items3:
				stmt(s)
			depth = d
		_:
			w("?" + k)


func arg_list(c: Dictionary) -> void:
	var args: Array = c["args"]
	for j in args.size():
		if j > 0:
			w(", ")
		ex(args[j])
	if c.get("trail", false):
		w(",")
	breaks(c.get("cpre"))
