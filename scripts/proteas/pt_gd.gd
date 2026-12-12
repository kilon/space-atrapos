extends RefCounted
## GDScript read into Proteas's tree (the one both printers - pt_out.gd - share). No class_name (loaded by path).
##   parse(src) -> {items: [...], toks, error}
## The tree keeps the source's lines: every statement its line's indentation (ws) or `same` (after a ; or on its
## block header's line), comments (tc: at a line's end, hc: after a block header's colon), blank and comment-only lines
## as items, and inside an expression the line breaks (pre: [{c: comment before it or null, ws, bs}] on the element
## after the break; cpre on a closing bracket) - so Proteas's text has a line for each line of GDScript.
## Anything it can't read whole becomes a "raw" item: the GDScript lines as they are.
##
## Expressions: {k: name v} {k: num v} {k: str v q p} {k: node v} {k: arr items trail cpre} {k: dict items: [[key, val,
## sep]] trail cpre} {k: paren e} {k: un op e} {k: bin op l r opre} {k: tern a c b} {k: field e n} {k: call recv n
## args trail cpre} (recv null: no receiver) {k: sub e i} {k: lambda params ret body inline} - each may carry pre.
## Statements: expr assign(t op v) var(n type op v static annos) const(n type op v) ret(e) pass break continue
## breakpoint if(branches: [{c body ws hc inline}], else) while(c body) for(v type it body) match(e branches: [{pats
## guard body ws hc inline}]) func(n params ret body static annos abstract) signal(n params) enum(n items) class(n ext
## body) classname(n ext) extends(v) anno(annos) raw(lines) blank cmt(v) - with ws, same, tc, hc, l0 / l1 (lines).

const LAMBDA_END := [")", "]", "}", ","]

var T: Array = []
var i := 0
var depth := 0
var pend: Array = []
var err := ""
var lines: PackedStringArray
var acc_ws: Variant = null   # (a property's accessors' indent: set(v): / get: read there as accessors)


static func parse(src: String) -> Dictionary:
	var p = load("res://scripts/proteas/pt_gd.gd").new()
	p.lines = src.replace("\r\n", "\n").split("\n")
	p.T = load("res://scripts/proteas/pt_lex.gd").gd(src)
	p.i = 1
	var items: Array = p.stmts("", false)
	return {"items": items, "toks": p.T, "error": p.err, "ends_nl": src.ends_with("\n")}


# --- tokens ---------------------------------------------------------------------------------------------------------

func tk(o := 0) -> Dictionary:
	var j := i + o
	return T[j] if j < T.size() else T[-1]


func adv() -> Dictionary:
	var t := tk()
	if i < T.size() - 1:
		i += 1
	return t


func is_op(v: String, o := 0) -> bool:
	var t := tk(o)
	return t["t"] == "op" and t["v"] == v


func is_n(v: String, o := 0) -> bool:
	var t := tk(o)
	return t["t"] == "n" and t["v"] == v


func fail(why: String) -> void:
	if err == "":
		err = "%s (line %d)" % [why, int(tk()["l"]) + 1]


func expect_op(v: String) -> bool:
	if is_op(v):
		adv()
		return true
	fail("expected '%s', found '%s'" % [v, tk()["v"]])
	return false


## Line breaks where a line may break (inside brackets; a backslash anywhere) - kept for the next element.
func soft() -> void:
	while true:
		var t := tk()
		if t["t"] == "nl" and (depth > 0 or t["bs"]):
			pend.append({"c": null, "ws": t["ws"], "bs": t["bs"]})
			adv()
		elif t["t"] == "cm" and depth > 0 and tk(1)["t"] == "nl":
			pend.append({"c": t["v"], "ws": tk(1)["ws"], "bs": tk(1)["bs"]})
			adv()
			adv()
		else:
			return


func take() -> Array:
	var p := pend
	pend = []
	return p


func put(node: Dictionary, pre: Array) -> Dictionary:
	if not pre.is_empty():
		node["pre"] = pre
	return node


# --- statements -----------------------------------------------------------------------------------------------------

## The ws of the line the token at `j` starts (the "nl" before it, when it's the line's first token) - null when it isn't.
func line_ws(j: int) -> Variant:
	if j > 0 and T[j - 1]["t"] == "nl":
		return T[j - 1]["ws"]
	return null


## Statements at `indent` (deeper lines inside them are theirs) till a shallower line, the end - or, in a lambda's
## body, a bracket it doesn't open.
func stmts(indent: String, lam: bool) -> Array:
	var out: Array = []
	var at := {}   # (blank / comment items: the token each began at - a lambda's body gives trailing ones back)
	while true:
		var t := tk()
		if t["t"] == "eof":
			break
		if t["t"] == "nl":   # (a blank line: the nl right after another)
			at[out.size()] = i
			out.append({"k": "blank", "ws": T[i - 1]["ws"] if T[i - 1]["t"] == "nl" else ""})
			adv()
			continue
		var w: Variant = line_ws(i)
		if t["t"] == "cm" and w != null and tk(1)["t"] in ["nl", "eof"]:
			at[out.size()] = i
			out.append({"k": "cmt", "v": t["v"], "ws": w})
			adv()
			if tk()["t"] == "nl":
				adv()
			continue
		if w == null:
			if lam and t["t"] == "op" and t["v"] in LAMBDA_END:
				break
			fail("unexpected '%s'" % t["v"])
			out.append(_raw_from(i))
			continue
		if (w as String).length() < indent.length() or ((w as String).length() == indent.length() and w != indent and indent != ""):
			if lam:   # (the body's done: the line break given back to the expression, with blank / comment lines)
				i -= 1
				while out.size() > 1 and at.has(out.size() - 1):
					i = int(at[out.size() - 1]) - 1
					out.pop_back()
			break
		if indent != "" and (w as String).length() > indent.length() and not lam:
			pass
		var s0 := i
		var e0 := err
		var l0 := int(tk()["l"])
		err = ""
		var st := stmt_line(w)
		if err != "":
			i = s0
			err = e0
			out.append(_raw_from(s0))
			continue
		err = e0
		for x in st:
			out.append(x)
		# the line's end: a comment, then the break (a lambda's body may end on it with a bracket)
		if tk()["t"] == "cm":
			(st[-1] as Dictionary)["tc"] = adv()["v"]
		if tk()["t"] == "nl":
			adv()
		elif tk()["t"] == "eof":
			for x3: Dictionary in st:
				x3["l0"] = l0
				x3["l1"] = int(tk()["l"])
			break
		elif lam and tk()["t"] == "op" and tk()["v"] in LAMBDA_END:
			break
		else:
			# (the statement ended before the line did: the whole line as it is)
			i = s0
			for _x in st:
				out.pop_back()
			out.append(_raw_from(s0))
			continue
		var l1 := int(T[i - 1]["l"]) if i > 0 else l0
		for x2: Dictionary in st:
			x2["l0"] = l0
			x2["l1"] = l1
	return out


## One line's statements (several with ; - and a block statement's whole body).
func stmt_line(w: String) -> Array:
	var out: Array = []
	var st := stmt(w)
	if err != "":
		return out
	st["ws"] = w
	out.append(st)
	while is_op(";"):
		adv()
		if tk()["t"] in ["nl", "cm", "eof"]:
			st["semi"] = true
			break
		var s2 := stmt(w)
		if err != "":
			return out
		s2["same"] = true
		out.append(s2)
		st = s2
	return out


## The GDScript lines from token `s` to its logical line's end (and a block's body under it) - kept as they are.
func _raw_from(s: int) -> Dictionary:
	i = s
	var l0 := int(tk()["l"])
	var w: String = str(line_ws(s)) if line_ws(s) != null else ""
	var d := 0
	var head := false
	while true:
		var t := tk()
		if t["t"] == "eof":
			break
		if t["t"] == "op":
			if t["v"] in ["(", "[", "{"]:
				d += 1
			elif t["v"] in [")", "]", "}"]:
				d = maxi(0, d - 1)
			head = t["v"] == ":"
		elif t["t"] != "cm":
			head = false
		if t["t"] == "nl" and (d == 0 and not t["bs"]):
			adv()
			break
		adv()
	# a block header's body: the deeper lines after it
	if head:
		while tk()["t"] != "eof":
			var w2: Variant = line_ws(i)
			if tk()["t"] == "nl":
				# a blank line: part of it if a deeper line follows
				var j := i
				while j < T.size() and T[j]["t"] == "nl":
					j += 1
				if j < T.size() and T[j]["t"] != "eof" and (T[j - 1]["ws"] as String).length() > w.length():
					while i < j:
						adv()
					continue
				break
			if w2 == null or (w2 as String).length() <= w.length():
				break
			var dd := 0
			while tk()["t"] != "eof":
				var t2 := adv()
				if t2["t"] == "op" and t2["v"] in ["(", "[", "{"]:
					dd += 1
				elif t2["t"] == "op" and t2["v"] in [")", "]", "}"]:
					dd = maxi(0, dd - 1)
				if t2["t"] == "nl" and dd == 0 and not t2["bs"]:
					break
	var l1 := int(T[i - 1]["l"]) if i > 0 else l0
	if T[i - 1]["t"] == "nl" and i - 1 > s:
		l1 = int(T[i - 1]["l"])
	var ls: Array = []
	for l in range(l0, mini(l1 + 1, lines.size())):
		ls.append(lines[l])
	if ls.is_empty():
		ls.append("")
	return {"k": "raw", "lines": ls, "ws": w, "l0": l0, "l1": l0 + ls.size() - 1}


func stmt(w: String) -> Dictionary:
	var t := tk()
	var annos: Array = []
	while is_op("@"):
		adv()
		var a := {"n": adv()["v"], "args": null}
		if is_op("(") and not tk()["sp"]:
			a["args"] = call_args()
		annos.append(a)
		if tk()["t"] in ["nl", "cm", "eof"]:
			return {"k": "anno", "annos": annos}
	t = tk()
	if acc_ws != null and w == acc_ws and annos.is_empty() and t["t"] == "n" and t["v"] in ["set", "get"] \
			and tk(1)["t"] == "op" and tk(1)["v"] in ["(", ":"]:
		adv()
		var ac := {"k": "acc", "n": t["v"], "p": null, "ptype": null}
		if is_op("("):
			adv()
			ac["p"] = adv()["v"]
			if is_op(":"):
				adv()
				ac["ptype"] = type_text()
			expect_op(")")
		var aw: Variant = acc_ws
		acc_ws = null
		_block(ac, w)
		acc_ws = aw
		return ac
	var st := false
	if is_n("static") and tk(1)["t"] == "n" and tk(1)["v"] in ["func", "var"]:
		adv()
		st = true
		t = tk()
	if t["t"] == "n":
		match t["v"]:
			"var":
				var d := decl("var")
				d["static"] = st
				d["annos"] = annos
				if err == "" and is_op(":"):   # a property: var x: T: set(v): ... / get: ... - or set = f, get = g
					if tk(1)["t"] == "n" and tk(1)["v"] in ["set", "get"] and tk(2)["t"] == "op" and tk(2)["v"] == "=":
						adv()
						var names: Array = []
						while tk()["t"] == "n" and tk()["v"] in ["set", "get"]:
							var kind: String = adv()["v"]
							expect_op("=")
							names.append([kind, adv()["v"]])
							if not is_op(","):
								break
							adv()
						d["acc_names"] = names
					else:
						var j0 := i + 1
						if tk(j0 - i)["t"] == "cm":
							j0 += 1
						var aw: Variant = acc_ws
						acc_ws = T[j0]["ws"] if j0 < T.size() and T[j0]["t"] == "nl" else ""
						_block(d, w)
						acc_ws = aw
				return d
			"const":
				return decl("const")
			"func":
				var f := func_def(w)
				f["static"] = st
				f["annos"] = annos
				return f
			"signal":
				adv()
				var sn := {"k": "signal", "n": adv()["v"], "params": null}
				if is_op("("):
					sn["params"] = params()
				return sn
			"enum":
				adv()
				var en := {"k": "enum", "n": "", "items": []}
				if tk()["t"] == "n":
					en["n"] = adv()["v"]
				var dd := dict_or_enum(true)
				en["items"] = dd["items"]
				en["trail"] = dd["trail"]
				if dd.has("cpre"):
					en["cpre"] = dd["cpre"]
				return en
			"class_name":
				adv()
				var cn := {"k": "classname", "n": adv()["v"], "ext": null}
				if is_n("extends"):
					adv()
					cn["ext"] = type_text()
				return cn
			"extends":
				adv()
				if tk()["t"] == "str":
					var s := adv()
					return {"k": "extends", "v": null, "path": s["v"]}
				return {"k": "extends", "v": type_text()}
			"class":
				adv()
				var c := {"k": "class", "n": adv()["v"], "ext": null}
				if is_n("extends"):
					adv()
					if tk()["t"] == "str":   # extends "res://x.gd".Inner
						c["path"] = adv()["v"]
						c["ext"] = ""
						while is_op(".") and tk(1)["t"] == "n":
							adv()
							c["ext"] += "." + adv()["v"]
					else:
						c["ext"] = type_text()
				_block(c, w)
				return c
			"if":
				return if_stmt(w)
			"while":
				adv()
				var wh := {"k": "while", "c": expr()}
				_block(wh, w)
				return wh
			"for":
				adv()
				var fr := {"k": "for", "v": adv()["v"], "type": null}
				if is_op(":"):
					adv()
					fr["type"] = type_text()
				if not is_n("in"):
					fail("for without in")
					return fr
				adv()
				fr["it"] = expr()
				_block(fr, w)
				return fr
			"match":
				return match_stmt(w)
			"return":
				adv()
				if tk()["t"] in ["nl", "cm", "eof"] or (tk()["t"] == "op" and tk()["v"] in [";", ")", "]", "}", ","]):
					return {"k": "ret", "e": null}
				return {"k": "ret", "e": expr()}
			"pass", "break", "continue", "breakpoint":
				adv()
				return {"k": t["v"]}
	if not annos.is_empty() or st:
		fail("annotation before a statement")
		return {}
	var e := expr()
	var t2 := tk()
	if t2["t"] == "op" and t2["v"] in ["=", "+=", "-=", "*=", "/=", "%=", "**=", "&=", "|=", "^=", "<<=", ">>="]:
		adv()
		return {"k": "assign", "t": e, "op": t2["v"], "v": expr()}
	return {"k": "expr", "e": e}


## var / const: name, type (: T), its value (:= / =).
func decl(kind: String) -> Dictionary:
	adv()
	var d := {"k": kind, "n": adv()["v"], "type": null, "op": "", "v": null}
	if is_op(":="):
		adv()
		d["op"] = ":="
		d["v"] = expr()
	else:
		if is_op(":"):
			adv()
			d["type"] = type_text()
		if is_op("="):
			adv()
			d["op"] = "="
			d["v"] = expr()
	if kind == "const" and (is_op(":") or (tk()["t"] == "n" and tk()["v"] in ["set", "get"])):
		fail("properties with get / set")
	return d


## A type as written: Name(.Name)*([Type, ...])? - its text.
func type_text() -> String:
	var s: String = adv()["v"]
	while is_op(".") and tk(1)["t"] == "n":
		adv()
		s += "." + adv()["v"]
	if is_op("[") and not tk()["sp"]:
		adv()
		var parts: Array = []
		while not is_op("]") and tk()["t"] != "eof":
			parts.append(type_text())
			if is_op(","):
				adv()
		expect_op("]")
		s += "[" + ", ".join(parts) + "]"
	return s


## (a: T = d, b := d, c) - the parameters.
func params() -> Array:
	var out: Array = []
	expect_op("(")
	depth += 1
	while not is_op(")") and tk()["t"] != "eof" and err == "":
		soft()
		var pr := take()
		var p := {"n": adv()["v"], "type": null, "op": "", "v": null}
		if not pr.is_empty():
			p["pre"] = pr
		if is_op(":="):
			adv()
			p["op"] = ":="
			p["v"] = expr()
		else:
			if is_op(":"):
				adv()
				p["type"] = type_text()
			if is_op("="):
				adv()
				p["op"] = "="
				p["v"] = expr()
		out.append(p)
		soft()
		if is_op(","):
			adv()
			soft()
		elif not is_op(")"):
			fail("expected , or ) in the parameters")
	if not take().is_empty():
		fail("a break before )")
	depth -= 1
	expect_op(")")
	return out


func func_def(w: String) -> Dictionary:
	adv()
	var f := {"k": "func", "n": adv()["v"], "params": [], "ret": null, "body": [], "abstract": false}
	f["params"] = params()
	if is_op("->"):
		adv()
		f["ret"] = type_text()
	if not is_op(":"):
		f["abstract"] = true   # (@abstract: no body)
		return f
	_block(f, w)
	return f


## A block statement's ":" and its body - on the same line (inline) or the deeper lines under it.
func _block(node: Dictionary, w: String) -> void:
	if not expect_op(":"):
		return
	if tk()["t"] == "cm" and tk(1)["t"] == "nl":
		node["hc"] = adv()["v"]
	if tk()["t"] == "nl":
		adv()
		var bw := _body_ws()
		if bw.length() <= w.length():
			fail("an empty block")
			return
		node["body"] = stmts(bw, false)
		# (the line break after the body was the last statement's - stmts stops at the shallower line's first token)
		if tk()["t"] != "eof" and T[i - 1]["t"] == "nl":
			i -= 1
		node["inline"] = false
	else:
		var body: Array = []
		var st := stmt(w)
		if err != "":
			return
		st["same"] = true
		body.append(st)
		while is_op(";"):
			adv()
			if tk()["t"] in ["nl", "cm", "eof"]:
				st["semi"] = true
				break
			var s2 := stmt(w)
			if err != "":
				return
			s2["same"] = true
			body.append(s2)
			st = s2
		node["body"] = body
		node["inline"] = true


## The indentation of the next line with code (blank and comment lines skipped).
func _body_ws() -> String:
	var j := i
	while j < T.size():
		if T[j]["t"] == "nl":
			j += 1
			continue
		if T[j]["t"] == "cm" and j + 1 < T.size() and T[j + 1]["t"] == "nl":
			j += 2
			continue
		break
	return str(T[j - 1]["ws"]) if j > 0 and T[j - 1]["t"] == "nl" else ""


## After a block's lines: is the next code line at `w` an elif / else (or a match's next branch)? Its index, or -1.
func _next_at(w: String) -> int:
	var j := i
	if j < T.size() and T[j]["t"] == "nl":
		j += 1
	while j < T.size():
		if T[j]["t"] == "nl":
			j += 1
			continue
		if T[j]["t"] == "cm" and j + 1 < T.size() and T[j + 1]["t"] == "nl":
			j += 2
			continue
		break
	if j < T.size() and j > 0 and T[j - 1]["t"] == "nl" and T[j - 1]["ws"] == w:
		return j
	return -1


func if_stmt(w: String) -> Dictionary:
	adv()
	var node := {"k": "if", "branches": [], "else": null}
	var br := {"c": expr(), "ws": w}
	_block(br, w)
	node["branches"].append(br)
	while err == "":
		var j := _next_at(w)
		# (only straight after the block: the next line - comments between belong to the body above)
		if j < 0 or not (T[j]["t"] == "n" and T[j]["v"] in ["elif", "else"]):
			break
		if j != i + 1 or T[i]["t"] != "nl":
			break
		i = j
		if is_n("elif"):
			adv()
			var b2 := {"c": expr(), "ws": w}
			_block(b2, w)
			node["branches"].append(b2)
		else:
			adv()
			var eb := {"ws": w}
			_block(eb, w)
			node["else"] = eb
			break
	return node


func match_stmt(w: String) -> Dictionary:
	adv()
	var node := {"k": "match", "e": expr(), "branches": []}
	if not expect_op(":"):
		return node
	if tk()["t"] == "cm" and tk(1)["t"] == "nl":
		node["hc"] = adv()["v"]
	if tk()["t"] != "nl":
		fail("match on one line")
		return node
	adv()
	var bw := _body_ws()
	while err == "":
		# blank / comment lines between branches: kept on the branch after them
		var j0 := i
		var lead: Array = []
		while true:
			if tk()["t"] == "nl":
				lead.append({"k": "blank", "ws": T[i - 1]["ws"]})
				adv()
				continue
			var lw: Variant = line_ws(i)
			if tk()["t"] == "cm" and lw != null and tk(1)["t"] in ["nl", "eof"]:
				lead.append({"k": "cmt", "v": tk()["v"], "ws": lw})
				adv()
				if tk()["t"] == "nl":
					adv()
				continue
			break
		var w2: Variant = line_ws(i)
		if tk()["t"] == "eof" or w2 == null or w2 != bw:
			# (the lines read ahead given back: the statements after the match have them)
			i = j0 - 1
			break
		var b := {"pats": [], "guard": null, "ws": bw, "lead": lead}
		while err == "":
			b["pats"].append(pattern())
			if is_op(","):
				adv()
				continue
			break
		if is_n("when"):
			adv()
			b["guard"] = expr()
		_block(b, bw)
		node["branches"].append(b)
		if tk()["t"] == "nl":
			adv()
		elif tk()["t"] == "cm":
			(b["body"][-1] as Dictionary)["tc"] = adv()["v"]
			if tk()["t"] == "nl":
				adv()
		if tk()["t"] == "eof":
			break
	return node


func pattern() -> Dictionary:
	if is_n("var"):
		adv()
		return {"k": "pvar", "n": adv()["v"]}
	if is_op(".."):
		adv()
		return {"k": "rest"}
	return expr()


# --- expressions ----------------------------------------------------------------------------------------------------

## Binding powers: [left bp, right bp] of the binary operators (a higher one binds tighter).
const BIN := {
	"or": 2, "||": 2, "and": 4, "&&": 4,
	"in": 8, "not in": 8,
	"<": 10, ">": 10, "==": 10, "!=": 10, "<=": 10, ">=": 10,
	"|": 12, "^": 14, "&": 16, "<<": 18, ">>": 18,
	"+": 20, "-": 20, "*": 22, "/": 22, "%": 22,
	"**": 26, "is": 28, "is not": 28, "as": 28,
}
const PREFIX := {"not": 6, "!": 6, "-": 24, "+": 24, "~": 24, "await": 30}


func expr() -> Dictionary:
	return tern()


func tern() -> Dictionary:
	var a := binary(0)
	soft()
	if is_n("if") and err == "":
		var pre := take()
		adv()
		soft()
		var cp := take()
		var c := binary(0)
		soft()
		var ep := take()
		if not is_n("else"):
			fail("if without else")
			return a
		adv()
		soft()
		var bp := take()
		var b := tern()
		return {"k": "tern", "a": a, "c": put(c, cp), "b": put(b, bp), "ipre": pre, "epre": ep}
	return a


func _bin_op() -> String:
	var t := tk()
	if t["t"] == "op" and BIN.has(t["v"]):
		return t["v"]
	if t["t"] == "n":
		if t["v"] == "not" and is_n("in", 1):
			return "not in"
		if t["v"] == "is" and is_n("not", 1):
			return "is not"
		if t["v"] in ["and", "or", "in", "is", "as"]:
			return t["v"]
	return ""


func binary(min_bp: int) -> Dictionary:
	soft()
	var pre := take()
	var l := unary()
	if not pre.is_empty():
		l = put(l, pre + (l.get("pre", []) as Array))
	while err == "":
		soft()
		var op := _bin_op()
		if op == "" or BIN[op] <= min_bp:
			break
		var opre := take()
		adv()
		if op in ["not in", "is not"]:
			adv()
		soft()
		var rpre := take()
		var r: Dictionary
		if op in ["is", "is not", "as"]:
			r = {"k": "name", "v": type_text()}
		else:
			r = binary(BIN[op] - (1 if op == "**" else 0))
		l = {"k": "bin", "op": op, "l": l, "r": put(r, rpre + (r.get("pre", []) as Array)), "opre": opre}
	return l


func unary() -> Dictionary:
	var t := tk()
	if (t["t"] == "op" or t["t"] == "n") and PREFIX.has(t["v"]) and not (t["t"] == "op" and t["v"] in ["not", "await"]):
		if t["t"] == "n" and not (t["v"] in ["not", "await"]):
			return postfix(primary())
		adv()
		soft()
		var pre := take()
		var e := binary(PREFIX[t["v"]])
		return {"k": "un", "op": t["v"], "e": put(e, pre + (e.get("pre", []) as Array))}
	return postfix(primary())


func primary() -> Dictionary:
	var t := tk()
	match t["t"]:
		"num":
			adv()
			return {"k": "num", "v": t["v"]}
		"str":
			adv()
			return {"k": "str", "v": t["v"], "q": t["q"], "p": t["p"]}
		"node":
			adv()
			return {"k": "node", "v": t["v"]}
		"n":
			if t["v"] == "func":
				return lambda_expr()
			adv()
			return {"k": "name", "v": t["v"]}
		"op":
			match t["v"]:
				"(":
					adv()
					depth += 1
					var e := expr()
					soft()
					var cp := take()
					depth -= 1
					expect_op(")")
					var pn := {"k": "paren", "e": e}
					if not cp.is_empty():
						pn["cpre"] = cp
					return pn
				"[":
					return array_lit()
				"{":
					return dict_or_enum(false)
	fail("unexpected '%s'" % t["v"])
	adv()
	return {"k": "name", "v": "?"}


func postfix(e: Dictionary) -> Dictionary:
	while err == "":
		var t := tk()
		if t["t"] == "op" and t["v"] == "." and tk(1)["t"] == "n":
			adv()
			var nm: String = adv()["v"]
			if is_op("(") and not tk()["sp"]:
				var c := {"k": "call", "recv": e, "n": nm}
				c.merge(call_args())
				e = c
			else:
				e = {"k": "field", "e": e, "n": nm}
		elif t["t"] == "op" and t["v"] == "(" and not t["sp"] and e["k"] == "name":
			var c2 := {"k": "call", "recv": null, "n": e["v"]}
			c2.merge(call_args())
			e = c2
		elif t["t"] == "op" and t["v"] == "(" and not t["sp"]:
			fail("a call on an expression")
			return e
		elif t["t"] == "op" and t["v"] == "[" and not t["sp"]:
			adv()
			depth += 1
			var ix := expr()
			soft()
			if not take().is_empty():
				fail("a break before ]")
			depth -= 1
			expect_op("]")
			e = {"k": "sub", "e": e, "i": ix}
		else:
			break
	return e


## ( args ) - {args, trail, cpre}.
func call_args() -> Dictionary:
	var out := {"args": [], "trail": false}
	expect_op("(")
	depth += 1
	while err == "":
		soft()
		if is_op(")"):
			break
		var a := expr()
		out["args"].append(a)
		soft()
		if is_op(","):
			adv()
			soft()
			if is_op(")"):
				out["trail"] = true
				break
			continue
		break
	var cp := take()
	if not cp.is_empty():
		out["cpre"] = cp
	depth -= 1
	expect_op(")")
	return out


func array_lit() -> Dictionary:
	var node := {"k": "arr", "items": [], "trail": false}
	expect_op("[")
	depth += 1
	while err == "":
		soft()
		if is_op("]"):
			break
		node["items"].append(expr())
		soft()
		if is_op(","):
			adv()
			soft()
			if is_op("]"):
				node["trail"] = true
				break
			continue
		break
	var cp := take()
	if not cp.is_empty():
		node["cpre"] = cp
	depth -= 1
	expect_op("]")
	return node


## { k: v, k = v } - a dictionary (or an enum's items: names, = values).
func dict_or_enum(is_enum: bool) -> Dictionary:
	var node := {"k": "dict", "items": [], "trail": false}
	expect_op("{")
	depth += 1
	while err == "":
		soft()
		if is_op("}"):
			break
		var k: Dictionary
		if is_enum:
			k = put({"k": "name", "v": adv()["v"]}, take())
		else:
			k = expr()
		soft()
		var sep := ""
		var v = null
		if is_op(":") and not is_enum:
			adv()
			sep = ":"
			soft()
			v = expr()
		elif is_op("="):
			adv()
			sep = "="
			soft()
			v = expr()
		elif not is_enum:
			fail("a dictionary entry without a value")
		node["items"].append([k, v, sep])
		soft()
		if is_op(","):
			adv()
			soft()
			if is_op("}"):
				node["trail"] = true
				break
			continue
		break
	var cp := take()
	if not cp.is_empty():
		node["cpre"] = cp
	depth -= 1
	expect_op("}")
	return node


func lambda_expr() -> Dictionary:
	adv()
	var node := {"k": "lambda", "params": [], "ret": null, "body": [], "inline": true, "name": ""}
	if tk()["t"] == "n":
		node["name"] = adv()["v"]
		fail("a named lambda")
	var d0 := depth
	node["params"] = params()
	if is_op("->"):
		adv()
		node["ret"] = type_text()
	if not expect_op(":"):
		return node
	depth = 0
	if tk()["t"] == "cm" and tk(1)["t"] == "nl":
		node["hc"] = adv()["v"]
	if tk()["t"] == "nl":
		adv()
		var bw := _body_ws()
		var w0: Variant = null
		node["body"] = stmts(bw, true)
		node["inline"] = false
		# (stopped at a bracket on the last line, or before the shallower line's break - that break is the caller's)
	else:
		var body: Array = []
		var st := stmt("")
		if err == "":
			st["same"] = true
			body.append(st)
			while is_op(";") and err == "":
				adv()
				var s2 := stmt("")
				s2["same"] = true
				body.append(s2)
		node["body"] = body
	depth = d0
	return node
