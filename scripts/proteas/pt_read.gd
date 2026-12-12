extends RefCounted
## Proteas read into the tree pt_out.gd prints (the same one pt_gd.gd reads GDScript into). No class_name.
##   parse(src, code := false) -> {items, error}   (code: statements - the REPL's - not a class's declarations)
## Statements end with a full stop (or a closing bracket); line breaks inside one are kept (pre / cpre / opre) so the
## GDScript printed from it has the same lines. `...` lines are GDScript kept as they are.

const RESERVED := ["and", "or", "not", "in", "is", "as", "if", "else", "when", "await"]
const BIN := {
	"or": 2, "||": 2, "and": 4, "&&": 4, "in": 8, "not in": 8,
	"<": 10, ">": 10, "==": 10, "!=": 10, "<=": 10, ">=": 10,
	"|": 12, "^": 14, "&": 16, "<<": 18, ">>": 18, "+": 20, "-": 20, "*": 22, "/": 22, "%": 22,
	"**": 26, "is": 28, "is not": 28, "as": 28,
}
const PREFIX := {"not": 6, "!": 6, "-": 24, "+": 24, "~": 24, "await": 30}
const ASSIGN := [":=", "+=", "-=", "*=", "/=", "%=", "**=", "&=", "|=", "^=", "<<=", ">>="]
const BUILTIN := preload("res://scripts/proteas/pt_out.gd").BUILTIN

var T: Array = []
var i := 0
var pend: Array = []
var err := ""
var err_line := -1
var no_bar := false     # (inside | ... |: a | ends it)


static func parse(src: String, code := false) -> Dictionary:
	var p = load("res://scripts/proteas/pt_read.gd").new()
	p.T = load("res://scripts/proteas/pt_lex.gd").pt(src)
	p.i = 1
	var items: Array = p.items("code" if code else "decl", false)
	if p.err == "" and p.tk()["t"] != "eof":
		p.fail("unexpected '%s'" % p.tk()["v"])
	return {"items": items, "error": p.err, "line": p.err_line}


func tk(o := 0) -> Dictionary:
	var j := i + o
	return T[j] if j < T.size() and j >= 0 else T[-1]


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


func is_kw(v: String, o := 0) -> bool:
	var t := tk(o)
	return t["t"] == "kw" and t["v"] == v


func fail(why: String) -> void:
	if err == "":
		err = why
		err_line = int(tk()["l"]) + 1


func expect_op(v: String) -> bool:
	if is_op(v):
		adv()
		return true
	fail("expected '%s' but found '%s'" % [v, tk()["v"]])
	return false


func line_ws(j: int) -> Variant:
	if j > 0 and T[j - 1]["t"] == "nl":
		return T[j - 1]["ws"]
	return null


## The line breaks (and their comments) here - always taken: inside a statement a line break is only a break.
func soft() -> void:
	while true:
		var t := tk()
		if t["t"] == "nl":
			pend.append({"c": null, "ws": t["ws"], "bs": t.get("bs", false)})
			adv()
		elif t["t"] == "cm" and tk(1)["t"] == "nl":
			pend.append({"c": t["v"], "ws": tk(1)["ws"], "bs": tk(1).get("bs", false)})
			adv()
			adv()
		else:
			return


## The token after any line breaks here (the breaks not taken).
func peek_past() -> Dictionary:
	var j := i
	while j < T.size():
		if T[j]["t"] == "nl":
			j += 1
		elif T[j]["t"] == "cm" and j + 1 < T.size() and T[j + 1]["t"] == "nl":
			j += 2
		else:
			break
	return T[mini(j, T.size() - 1)]


func take() -> Array:
	var p := pend
	pend = []
	return p


## A message sent to `e`: the line breaks before `e` go before the message (it starts where `e` does).
func send_to(e: Dictionary, n: String) -> Dictionary:
	var pre: Array = e.get("pre", [])
	var r := e
	if not pre.is_empty():
		r = e.duplicate()
		r.erase("pre")
	var c := builtin({"k": "call", "recv": recv_of(r), "n": n, "args": [], "trail": false})
	return put(c, pre)


func put(node: Dictionary, pre: Array) -> Dictionary:
	if not pre.is_empty():
		node["pre"] = pre + (node.get("pre", []) as Array)
	return node


# --- statements -----------------------------------------------------------------------------------------------------

func items(ctx: String, closer: bool) -> Array:
	var out: Array = []
	while err == "":
		var t := tk()
		if t["t"] == "eof":
			break
		if t["t"] == "op" and t["v"] == "]":
			if closer:
				break
			fail("a ] with no [")
			break
		if t["t"] == "nl":
			if T[i - 1]["t"] == "nl":
				out.append({"k": "blank", "ws": T[i - 1]["ws"]})
			adv()
			continue
		var w: Variant = line_ws(i)
		if t["t"] == "cm" and w != null and (tk(1)["t"] in ["nl", "eof"] or (closer and is_op("]", 1))):
			out.append({"k": "cmt", "v": t["v"], "ws": w})
			adv()
			if tk()["t"] == "nl":
				adv()
			continue
		if t["t"] == "esc":
			var r := {"k": "raw", "lines": [str(w if w != null else "") + str(t["v"])], "ws": w if w != null else ""}
			if w == null:
				r["same"] = true
			out.append(r)
			adv()
			continue
		var st := stmt(ctx)
		if err != "":
			break
		if w == null:
			st["same"] = true
		else:
			st["ws"] = w
		if is_op("."):
			adv()
		# its line's comment
		if tk()["t"] == "cm" and tk(1)["t"] in ["nl", "eof"]:
			st["tc"] = adv()["v"]
		out.append(st)
	return out


## [ statements ] - the body (the "[" read here): {body, inline, hc, close_ws}.
func block(ctx := "code") -> Dictionary:
	var out := {"body": [], "inline": false}
	expect_op("[")
	if tk()["t"] == "cm" and tk(1)["t"] == "nl":
		out["hc"] = adv()["v"]
	out["inline"] = tk()["t"] != "nl"
	out["body"] = items(ctx, true)
	out["close_ws"] = line_ws(i)
	expect_op("]")
	# a comment ending the line after the bracket: the block's last statement's
	if tk()["t"] == "cm" and tk(1)["t"] in ["nl", "eof"]:
		var body: Array = out["body"]
		for j in range(body.size() - 1, -1, -1):
			if not (body[j]["k"] in ["blank", "cmt", "raw"]):
				if not body[j].has("tc"):
					body[j]["tc"] = adv()["v"]
				break
	return out


func stmt(ctx: String) -> Dictionary:
	var annos: Array = []
	while is_op("<") and err == "":
		var a := pragma()
		if a.has("k"):
			return a
		annos.append(a)
		if tk()["t"] in ["nl", "eof", "cm"]:
			return {"k": "anno", "annos": annos}
	if ctx == "acc" and annos.is_empty():
		var t0 := tk()
		if (t0["t"] == "kw" and t0["v"] == "set") or (t0["t"] == "n" and t0["v"] == "get" and is_op("[", 1)):
			adv()
			var ac := {"k": "acc", "n": t0["v"], "p": null, "ptype": null}
			if t0["t"] == "kw":
				ac["p"] = adv()["v"]
				if is_op("<"):
					ac["ptype"] = type_text()
			ac.merge(block("code"))
			return ac
	var st := false
	if is_n("static"):
		adv()
		st = true
	if is_op("|"):
		var d := decl()
		d["static"] = st
		d["annos"] = annos
		return d
	var t := tk()
	if t["t"] == "n":
		match t["v"]:
			"const":
				adv()
				var c := {"k": "const", "n": adv()["v"], "type": null, "op": "", "v": null}
				if is_op("<"):
					c["type"] = type_text()
				if is_op(":=") or is_op("="):
					c["op"] = adv()["v"]
					c["v"] = kwexpr()
				else:
					fail("a const needs a value")
				return c
			"signal":
				adv()
				if tk()["t"] == "n":
					var s := {"k": "signal", "n": adv()["v"], "params": null}
					if is_op("(") and is_op(")", 1):
						adv()
						adv()
						s["params"] = []
					return s
				if tk()["t"] == "kw":
					var head := method_head()
					return {"k": "signal", "n": head["n"], "params": head["params"]}
				fail("a signal needs a name")
				return {}
			"enum":
				adv()
				var en := {"k": "enum", "n": ""}
				if tk()["t"] == "n":
					en["n"] = adv()["v"]
				en.merge(enum_items())
				return en
			"class":
				if tk(1)["t"] == "n" and is_op("[", 2):
					adv()
					var cl := {"k": "class", "n": adv()["v"], "ext": null}
					cl.merge(block("decl"))
					return cl
	# a subclass: X subclass: #Name [
	var dots := 0
	var by_path: bool = t["t"] == "str" and t.get("p", "") == ""   # 'res://x.gd'.Inner subclass: #Name [
	while (t["t"] == "n" or by_path) and is_op(".", 1 + dots * 2) and tk(2 + dots * 2)["t"] == "n":
		dots += 1
	if ctx == "decl" and (t["t"] == "n" or by_path) and is_kw("subclass", 1 + dots * 2) and tk(2 + dots * 2)["t"] == "sym":
		var path: String = str(adv()["v"]).replace("''", "'")
		var ext: String = "" if by_path else path
		while is_op(".") and tk(1)["t"] == "n":
			adv()
			ext += "." + adv()["v"]
		adv()
		var cl2 := {"k": "class", "n": adv()["v"], "ext": ext}
		if by_path:
			cl2["path"] = path
		cl2.merge(block("decl"))
		return cl2
	if ctx == "decl" and (t["t"] == "n" or t["t"] == "kw"):
		var f := method_head()
		f["k"] = "func"
		f["static"] = st
		f["annos"] = annos
		f["abstract"] = false
		if is_op("["):
			f.merge(block("code"))
		else:
			f["abstract"] = true
		return f
	if not annos.is_empty() or st:
		fail("a pragma before a statement")
		return {}
	if is_op("^"):
		adv()
		if is_op(".") or is_op("]") or tk()["t"] in ["nl", "eof", "cm"]:
			return {"k": "ret", "e": null}
		return {"k": "ret", "e": kwexpr()}
	if t["t"] == "n" and t["v"] in ["pass", "break", "continue", "breakpoint"] and (tk(1)["t"] in ["nl", "eof", "cm"] or is_op(".", 1) or is_op("]", 1)):
		adv()
		return {"k": t["v"]}
	var e := kwexpr(true)
	if e.has("_stmt"):
		e.erase("_stmt")
		return e
	if tk()["t"] == "op" and tk()["v"] in ASSIGN:
		var op: String = adv()["v"]
		return {"k": "assign", "t": e, "op": "=" if op == ":=" else op, "v": kwexpr()}
	return {"k": "expr", "e": e}


## < name > / < name: a with: b > - an annotation; <class_name: X extends: Y> / <extends: X> - the class's own.
func pragma() -> Dictionary:
	adv()
	var t := adv()
	var n: String = t["v"]
	if t["t"] == "kw" and n == "class_name":
		var cn := {"k": "classname", "n": adv()["v"], "ext": null}
		if is_kw("extends"):
			adv()
			cn["ext"] = type_text_bare()
		expect_op(">")
		return cn
	if t["t"] == "kw" and n == "extends":
		if tk()["t"] == "str":
			var s := adv()
			expect_op(">")
			return {"k": "extends", "v": null, "path": str(s["v"]).replace("''", "'")}
		var ex := {"k": "extends", "v": type_text_bare()}
		expect_op(">")
		return ex
	var a := {"n": n, "args": null}
	if t["t"] == "kw":
		a["args"] = {"args": [], "trail": false}
		if not is_op(">"):
			a["args"]["args"].append(operand(binary(10)))
			while is_kw("with") and err == "":
				adv()
				a["args"]["args"].append(operand(binary(10)))
	expect_op(">")
	return a


## | name <T> := value |
func decl() -> Dictionary:
	adv()
	var d := {"k": "var", "n": adv()["v"], "type": null, "op": "", "v": null}
	if is_op("<"):
		d["type"] = type_text()
	if is_op(":=") or is_op("="):
		d["op"] = adv()["v"]
		var nb := no_bar
		no_bar = true
		d["v"] = kwexpr()
		no_bar = nb
	soft()
	if not take().is_empty():
		fail("a line break before |")
	expect_op("|")
	if (is_kw("set") or is_kw("get")) and tk(1)["t"] == "sym":   # | x | set: #f get: #g
		var names: Array = []
		while (is_kw("set") or is_kw("get")) and tk(1)["t"] == "sym":
			var kind: String = adv()["v"]
			names.append([kind, adv()["v"]])
		d["acc_names"] = names
	elif is_op("["):   # | x | [ set: v [ ... ] get [ ... ] ]
		d.merge(block("acc"))
	return d


## <T> - a type's text.
func type_text() -> String:
	expect_op("<")
	var s := type_text_bare()
	expect_op(">")
	return s


func type_text_bare() -> String:
	var s: String = adv()["v"]
	while is_op(".") and tk(1)["t"] == "n":
		adv()
		s += "." + adv()["v"]
	if is_op("["):
		adv()
		var parts: Array = []
		while not is_op("]") and tk()["t"] != "eof" and err == "":
			parts.append(type_text_bare())
			if is_op(","):
				adv()
		expect_op("]")
		s += "[" + ", ".join(parts) + "]"
	return s


## name / name: a <T> := d with: b ... [^<T>] - a method's (a signal's) head: {n, params, ret}.
func method_head() -> Dictionary:
	var out := {"n": "", "params": [], "ret": null}
	if tk()["t"] == "n":
		out["n"] = adv()["v"]
	else:
		out["n"] = tk()["v"]
		var first := true
		while tk()["t"] == "kw" and err == "":
			var k: String = adv()["v"]
			if not first and k != "with":
				fail("a method's parameters after the first are with:")
				break
			first = false
			soft()
			var pre := take()
			var p := {"n": adv()["v"], "type": null, "op": "", "v": null}
			if not pre.is_empty():
				p["pre"] = pre
			if is_op("<"):
				p["type"] = type_text()
			if is_op(":=") or is_op("="):
				p["op"] = adv()["v"]
				p["v"] = operand(binary(14))
			out["params"].append(p)
	if is_op("^") and is_op("<", 1):
		adv()
		out["ret"] = type_text()
	return out


func enum_items() -> Dictionary:
	var node := {"items": [], "trail": false}
	expect_op("{")
	while err == "":
		soft()
		if is_op("}"):
			break
		var k := put({"k": "name", "v": adv()["v"]}, take())
		var v = null
		var sep := ""
		if is_op("="):
			adv()
			sep = "="
			v = binary(0)
		node["items"].append([k, v, sep])
		soft()
		if is_op("."):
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
	expect_op("}")
	return node


# --- expressions ----------------------------------------------------------------------------------------------------

## A keyword message (or what's under it). `top`: a statement's - its control messages (ifTrue: whileTrue: do: match:)
## become the statements.
func kwexpr(top := false) -> Dictionary:
	soft()
	var pre := take()
	if tk()["t"] == "kw":   # no receiver: self's (or a global function)
		var n: String = tk()["v"]
		var c := {"k": "call", "recv": null, "n": n, "args": [], "trail": false}
		kw_args(c)
		return put(c, pre)
	var recv := binary(0)
	recv = put(recv, pre)
	if tk()["t"] != "kw" or err != "":
		return recv
	var k: String = tk()["v"]
	if top:
		match k:
			"ifTrue":
				return if_chain(recv)
			"whileTrue":
				return while_loop(recv)
			"do":
				if is_op("[", 1) and is_op(":", 2):
					return for_loop(recv)
			"match":
				return match_block(recv)
	var call := send_to(recv, k)
	kw_args(call)
	return call


## The keyword parts and their arguments (the first keyword is the method's name, the rest with:).
func kw_args(c: Dictionary) -> void:
	var first := true
	while tk()["t"] == "kw" and err == "":
		adv()   # (the keywords after the first name its arguments for the reader: GDScript passes them in order)
		first = false
		c["args"].append(operand(binary(0)))
	# the break before the call's closing (GDScript's ")")
	var nx := peek_past()
	if nx["t"] in ["eof"] or (nx["t"] == "op" and nx["v"] in [".", ")", "]", "}"]) and not (nx["t"] == "op" and nx["v"] == "." and false):
		soft()
		var cp := take()
		if not cp.is_empty():
			c["cpre"] = cp


## A receiver as GDScript has it: self - none (f()); (self) - self (self.f()); (a keyword message) - the message.
func recv_of(r: Dictionary) -> Variant:
	if r["k"] == "name" and r["v"] == "self" and not r.has("pre"):
		return null
	if r["k"] == "paren" and r.get("syn", false) and not r.has("cpre"):
		return r["e"]
	return r


## Vector3 new: 1 with: 2 -> Vector3(1, 2) (a built-in type's constructor).
func builtin(c: Dictionary) -> Dictionary:
	var r: Variant = c["recv"]
	if c["n"] == "new" and r is Dictionary and r["k"] == "name" and r["v"] in BUILTIN:
		c["recv"] = null
		c["n"] = r["v"]
	return c


## An operand as GDScript has it: (a keyword message) - the message (the parentheses were Proteas's).
func operand(e: Dictionary) -> Dictionary:
	if e["k"] == "paren" and e.get("syn", false) and not e.has("cpre"):
		return put((e["e"] as Dictionary), e.get("pre", []))
	return e


## `e` without its line breaks.
func _bare(e: Dictionary) -> Dictionary:
	if not e.has("pre"):
		return e
	var r := e.duplicate()
	r.erase("pre")
	return r


func if_chain(cond: Dictionary) -> Dictionary:
	var node := {"k": "if", "branches": [], "else": null, "_stmt": true}
	adv()   # ifTrue:
	var b := {"c": operand(cond), "ws": ""}
	b.merge(block())
	node["branches"].append(b)
	while is_kw("ifFalse") and err == "":
		var w: Variant = b.get("close_ws")
		adv()
		if is_op("["):
			var eb := {"ws": w if w != null else ""}
			eb.merge(block())
			node["else"] = eb
			break
		var c2 := operand(binary(0))
		if not is_kw("ifTrue"):
			fail("ifFalse: then a condition needs ifTrue:")
			break
		adv()
		b = {"c": c2, "ws": w if w != null else ""}
		b.merge(block())
		node["branches"].append(b)
	return node


func while_loop(r: Dictionary) -> Dictionary:
	adv()
	if r["k"] != "lambda" or not (r["params"] as Array).is_empty() or (r["body"] as Array).size() != 1 or r["body"][0]["k"] != "expr":
		fail("whileTrue: wants [a condition] before it")
		return {}
	var node := {"k": "while", "c": operand(r["body"][0]["e"]), "_stmt": true}
	node.merge(block())
	return node


func for_loop(it: Dictionary) -> Dictionary:
	adv()   # do:
	expect_op("[")
	expect_op(":")
	var node := {"k": "for", "v": adv()["v"], "type": null, "it": operand(it), "_stmt": true}
	if is_op("<"):
		node["type"] = type_text()
	expect_op("|")
	i -= 1   # (block() reads the "[" - here the "|" stands in for it)
	T[i] = {"t": "op", "v": "[", "l": T[i]["l"], "sp": T[i]["sp"]}
	node.merge(block())
	return node


func match_block(e: Dictionary) -> Dictionary:
	adv()   # match:
	var node := {"k": "match", "e": operand(e), "branches": [], "_stmt": true}
	expect_op("[")
	if tk()["t"] == "cm" and tk(1)["t"] == "nl":
		node["hc"] = adv()["v"]
	while err == "":
		var lead: Array = []
		while true:
			if tk()["t"] == "nl":
				if T[i - 1]["t"] == "nl":
					lead.append({"k": "blank", "ws": T[i - 1]["ws"]})
				adv()
				continue
			var lw: Variant = line_ws(i)
			if tk()["t"] == "cm" and lw != null and tk(1)["t"] == "nl":
				lead.append({"k": "cmt", "v": tk()["v"], "ws": lw})
				adv()
				continue
			break
		if is_op("]") or tk()["t"] == "eof":
			if not lead.is_empty():
				fail("comment lines at a match's end")
			break
		var w: Variant = line_ws(i)
		var b := {"pats": [], "guard": null, "ws": w if w != null else "", "lead": lead}
		while err == "":
			if is_n("var"):
				adv()
				b["pats"].append({"k": "pvar", "n": adv()["v"]})
			elif is_op(".."):
				adv()
				b["pats"].append({"k": "rest"})
			else:
				b["pats"].append(binary(0))
			if is_op(","):
				adv()
				continue
			break
		if is_kw("when"):
			adv()
			b["guard"] = binary(0)
		expect_op("->")
		b.merge(block())
		node["branches"].append(b)
	expect_op("]")
	return node


func _bin_op() -> String:
	var t := tk()
	if t["t"] == "op" and BIN.has(t["v"]):
		if t["v"] == "|" and no_bar:
			var nx: Dictionary = tk(1)
			if nx["t"] in ["nl", "eof", "cm", "esc"] or (nx["t"] == "op" and nx["v"] in [".", "]", "|", "["]) \
					or (nx["t"] == "kw" and nx["v"] in ["set", "get"]):
				return ""
		if t["v"] in ["<", ">"] and false:
			return ""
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
	var l := put(unary(), pre)
	while err == "":
		# a break before an operator: only when an operator follows it
		var nx := peek_past()
		if nx != tk():
			var save := i
			soft()
			var op0 := _bin_op()
			if op0 == "" or BIN[op0] <= min_bp:
				i = save
				pend = []
				break
		var op := _bin_op()
		if op == "" or BIN[op] <= min_bp:
			break
		var opre := take()
		adv()
		if op in ["not in", "is not"]:
			adv()
		var r: Dictionary
		if op in ["is", "is not", "as"]:
			soft()
			var rp := take()
			r = put({"k": "name", "v": type_text_bare()}, rp)
		else:
			r = binary(BIN[op] - (1 if op == "**" else 0))
		var node := {"k": "bin", "op": op, "l": operand(l), "r": operand(r)}
		if not opre.is_empty():
			node["opre"] = opre
		l = node
	# the if-else expression
	if min_bp == 0 and err == "":
		var nx2 := peek_past()
		if nx2["t"] == "n" and nx2["v"] == "if":
			soft()
			var ipre := take()
			adv()
			var c := binary(0)
			var nx3 := peek_past()
			if not (nx3["t"] == "n" and nx3["v"] == "else"):
				fail("if without else")
				return l
			soft()
			var epre := take()
			adv()
			var b := binary(0)
			return {"k": "tern", "a": operand(l), "c": operand(c), "b": operand(b), "ipre": ipre, "epre": epre}
	return l


func unary() -> Dictionary:
	var t := tk()
	if (t["t"] == "op" and t["v"] in ["-", "+", "!", "~"]) or (t["t"] == "n" and t["v"] in ["not", "await"]):
		adv()
		var e := binary(PREFIX[t["v"]])
		return {"k": "un", "op": t["v"], "e": operand(e)}
	return postfix(primary())


func primary() -> Dictionary:
	var t := tk()
	match t["t"]:
		"num":
			adv()
			return {"k": "num", "v": t["v"]}
		"str":
			adv()
			return gd_string(t)
		"sym":
			adv()
			return {"k": "str", "v": str(t["v"]).replace("\"", "\\\""), "q": "\"", "p": "&"}
		"node":
			adv()
			return {"k": "node", "v": t["v"]}
		"n":
			adv()
			return {"k": "name", "v": "null" if t["v"] == "nil" else t["v"]}
		"op":
			match t["v"]:
				"(":
					adv()
					var nb := no_bar
					no_bar = false
					var e := kwexpr()
					no_bar = nb
					soft()
					var cp := take()
					expect_op(")")
					var pn := {"k": "paren", "e": e}
					if e.get("syn", false) and not e.has("cpre"):   # ((a f: x)): GDScript's own brackets round a keyword message
						pn["e"] = put((e["e"] as Dictionary), e.get("pre", []))
					elif (e["k"] == "call" and not (e["args"] as Array).is_empty()) or (e["k"] == "name" and e["v"] == "self" and not e.has("pre")):
						pn["syn"] = true   # (a f: x): Proteas's brackets, gone in GDScript
					if not cp.is_empty():
						pn["cpre"] = cp
					return pn
				"{":
					return array_lit()
				"#{":
					return dict_lit()
				"[":
					return lambda_lit()
	fail("unexpected '%s'" % t["v"])
	adv()
	return {"k": "name", "v": "?"}


## A Proteas string as GDScript's: '...' -> "...", s'...' -> '...', #'...' -> &"...", @'...' -> ^"...", '''...''' -> """...""".
func gd_string(t: Dictionary) -> Dictionary:
	var v: String = t["v"]
	var p: String = t.get("p", "")
	if t["q"] == "'''":
		return {"k": "str", "v": v, "q": "\"\"\"", "p": {"#": "&", "@": "^"}.get(p, p)}
	if p == "s":
		return {"k": "str", "v": v.replace("''", "\\'"), "q": "'", "p": ""}
	var gp: String = {"#": "&", "@": "^", "$": "$", "r": "r", "&": "&"}.get(p, "")
	return {"k": "str", "v": v.replace("''", "'").replace("\"", "\\\""), "q": "\"", "p": gp}


func postfix(e: Dictionary) -> Dictionary:
	while err == "":
		var t := tk()
		if t["t"] == "op" and t["v"] == "." and not t["sp"] and tk(1)["t"] == "n" and not tk(1)["sp"]:
			adv()
			e = {"k": "field", "e": operand(e), "n": adv()["v"]}
		elif t["t"] == "n" and not (t["v"] in RESERVED):
			adv()
			e = send_to(e, t["v"])
		elif t["t"] == "op" and t["v"] == "[" and not t["sp"]:
			adv()
			var ix := kwexpr()
			expect_op("]")
			e = {"k": "sub", "e": operand(e), "i": ix}
		else:
			break
	return e


func array_lit() -> Dictionary:
	var nb := no_bar
	no_bar = false
	var node := _array_lit()
	no_bar = nb
	return node


func _array_lit() -> Dictionary:
	var node := {"k": "arr", "items": [], "trail": false}
	expect_op("{")
	while err == "":
		soft()
		if is_op("}"):
			break
		node["items"].append(put(kwexpr(), take()))
		soft()
		if is_op("."):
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
	expect_op("}")
	return node


func dict_lit() -> Dictionary:
	var nb := no_bar
	no_bar = false
	var node := _dict_lit()
	no_bar = nb
	return node


func _dict_lit() -> Dictionary:
	var node := {"k": "dict", "items": [], "trail": false}
	expect_op("#{")
	while err == "":
		soft()
		if is_op("}"):
			break
		var k := operand(put(binary(0), take()))
		var sep := ""
		var v = null
		if is_op("->"):
			adv()
			sep = ":"
			v = kwexpr()
		elif is_op("="):
			adv()
			sep = "="
			v = kwexpr()
		else:
			fail("a dictionary entry needs -> and a value")
		node["items"].append([k, v, sep])
		soft()
		if is_op("."):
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
	expect_op("}")
	return node


## [:a :b <T> ^<R> | statements ] - a block (GDScript's lambda).
func lambda_lit() -> Dictionary:
	var node := {"k": "lambda", "params": [], "ret": null, "body": [], "inline": true, "name": ""}
	var save := i
	adv()
	var has_head := false
	while is_op(":") and err == "":
		adv()
		has_head = true
		var p := {"n": adv()["v"], "type": null, "op": "", "v": null}
		if is_op("<"):
			p["type"] = type_text()
		if is_op(":=") or is_op("="):
			p["op"] = adv()["v"]
			p["v"] = operand(binary(14))
		node["params"].append(p)
	if is_op("^") and is_op("<", 1):
		adv()
		node["ret"] = type_text()
		has_head = true
	if has_head:
		expect_op("|")
	if tk()["t"] == "cm" and tk(1)["t"] == "nl":
		node["hc"] = adv()["v"]
	node["inline"] = tk()["t"] != "nl"
	node["body"] = items("code", true)
	expect_op("]")
	return node
