extends RefCounted
## Proteas (Pharo's syntax) read into the tree pt_ph.gd prints (the one pt_gd.gd reads GDScript into). No class_name.
##   parse(src, code := false) -> {items, error, line}   (code: statements - the REPL's - not a class's declarations)
## Statements end with a full stop (or a closing bracket); line breaks inside one are kept (pre / cpre / opre) so the
## GDScript printed from it has the same lines. Brackets Pharo needs are dropped (GDScript's printer adds the ones its
## precedence needs); others stay GDScript's; ((x)) - GDScript's own round what Pharo brackets anyway.

const PH := preload("res://scripts/proteas/pt_ph.gd")
const BUILTIN := PH.BUILTIN
const OPS := {"+": "+", "-": "-", "*": "*", "/": "/", "%": "%", "**": "**", "<": "<", ">": ">", "<=": "<=",
	">=": ">=", "=": "==", "==": "==", "~=": "!=", "<<": "<<", ">>": ">>", "->": "->"}
const KWOP := {"and": "and", "or": "or", "bitAnd": "&", "bitOr": "|", "bitXor": "^", "includes": "in",
	"excludes": "not in", "isKindOf": "is", "isNotKindOf": "is not", "as": "as"}
const UNOP := {"not": "not", "negated": "-", "bitInvert": "~", "await": "await"}
const COMPOUND := ["+", "-", "*", "/", "%", "**", "&", "|", "^", "<<", ">>"]

var T: Array = []
var i := 0
var pend: Array = []
var err := ""
var err_line := -1
var no_assoc := false   # (a match's patterns: -> ends them)


static func parse(src: String, code := false) -> Dictionary:
	var p = load("res://scripts/proteas/pt_read.gd").new()
	p.T = load("res://scripts/proteas/pt_lex.gd").pt(src)
	p.i = 1
	var items: Array = p.items("code" if code else "decl", false)
	if p.err == "" and p.tk()["t"] != "eof":
		p.fail("unexpected '%s'" % p.tk()["v"])
	if p.err == "":
		clean(items)
	return {"items": items, "error": p.err, "line": p.err_line}


## One expression (the REPL's echo).
static func parse_expr(src: String) -> Dictionary:
	var p = load("res://scripts/proteas/pt_read.gd").new()
	p.T = load("res://scripts/proteas/pt_lex.gd").pt(src)
	p.i = 1
	var e: Dictionary = p.kwexpr()
	if p.err == "" and p.tk()["t"] != "eof":
		p.fail("unexpected '%s'" % p.tk()["v"])
	if p.err == "":
		clean(e)
	return {"e": e, "error": p.err}


## The reader's marks gone (keys starting _), the blocks that are GDScript lambdas given their return.
static func clean(x: Variant) -> void:
	if x is Dictionary:
		var d: Dictionary = x
		if d.get("k", "") == "lambda" and d.has("_raw"):
			var body: Array = d["body"]
			for j in range(body.size() - 1, -1, -1):
				var s: Dictionary = body[j]
				if s["k"] in ["blank", "cmt"]:
					continue
				if not s.has("_dot"):
					if s["k"] == "expr":
						s["k"] = "ret"
					elif s["k"] == "pass" and s.has("_nil"):
						s["k"] = "ret"
						s["e"] = {"k": "name", "v": "null"}
				break
		for key in d.keys():
			if str(key).begins_with("_"):
				d.erase(key)
		for v in d.values():
			if v is Dictionary or v is Array:
				clean(v)
	elif x is Array:
		for v in x:
			if v is Dictionary or v is Array:
				clean(v)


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


func at_end() -> bool:
	var t := tk()
	return t["t"] in ["nl", "eof", "cm"] or (t["t"] == "op" and t["v"] in [".", "]", ")"])


## The line breaks (and their comments) here.
func soft() -> void:
	while true:
		var t := tk()
		if t["t"] == "nl":
			pend.append({"c": null, "ws": t["ws"], "bs": false})
			adv()
		elif t["t"] == "cm" and tk(1)["t"] == "nl":
			pend.append({"c": t["v"], "ws": tk(1)["ws"], "bs": false})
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


func put(node: Dictionary, pre: Array) -> Dictionary:
	if not pre.is_empty():
		node["pre"] = pre + (node.get("pre", []) as Array)
	return node


## `e`'s line breaks moved onto `node` (it stands where `e` started).
func moved(node: Dictionary, e: Dictionary) -> Dictionary:
	if e.has("pre") and node != e:
		var pre: Array = e["pre"]
		e.erase("pre")
		put(node, pre)
	return node


## Brackets Pharo needs here (where it wants level `R` - pt_ph.gd's plevel) dropped.
func unwrap(x: Dictionary, R: int) -> Dictionary:
	if x.get("k", "") == "paren" and x.has("_p") and not x.has("_kept") and not x.has("cpre") and PH.plevel(x["e"]) < R:
		return put(x["e"], x.get("pre", []))
	return x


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
		var st := stmt(ctx)
		if err != "":
			break
		if w == null:
			st["same"] = true
		else:
			st["ws"] = w
			if st["k"] == "raw":
				st["lines"][0] = str(w) + str(st["lines"][0])
		if is_op("."):
			adv()
			st["_dot"] = true
		if tk()["t"] == "cm" and tk(1)["t"] in ["nl", "eof"]:
			st["tc"] = adv()["v"]
		out.append(st)
	return out


## [ statements ] - a body (the "[" read here): {body, inline, hc}; `prag`: the pragmas on its first line read first.
func block(ctx := "code", prag := false) -> Dictionary:
	var out := {"body": [], "inline": false, "prag": []}
	expect_op("[")
	while prag and is_op("<") and tk(1)["t"] in ["n", "kw"] and err == "":
		out["prag"].append(pragma())
	if tk()["t"] == "cm" and tk(1)["t"] == "nl":
		out["hc"] = adv()["v"]
	out["inline"] = tk()["t"] != "nl"
	out["body"] = items(ctx, true)
	expect_op("]")
	if not prag:
		out.erase("prag")
	return out


func stmt(ctx: String) -> Dictionary:
	var annos: Array = []
	var fl := {}
	while is_op("<") and tk(1)["t"] in ["n", "kw"] and err == "":
		var r := pragma()
		if err != "":
			return {}
		match r["kind"]:
			"stmt":
				if not annos.is_empty() or not fl.is_empty():
					fail("a pragma before " + str(r["node"]["k"]))
				return r["node"]
			"flag":
				fl.merge(r["flag"])
			"anno":
				annos.append(r["anno"])
			_:
				fail("that pragma belongs in a method")
				return {}
		if at_end():
			if not fl.is_empty():
				fail("a declaration's pragma without one")
			return {"k": "anno", "annos": annos}
	if is_op("|"):
		return decl(annos, fl)
	if not fl.is_empty():
		fail("a declaration's pragma without one")
		return {}
	if ctx in ["decl", "acc"] and tk()["t"] == "n" and (is_op(">>", 1) or (is_n("class", 1) and is_op(">>", 2))):
		return method(annos, ctx)
	if not annos.is_empty():
		fail("a pragma before a statement")
		return {}
	if ctx == "decl" and tk()["t"] == "n":
		var save := i
		var r2 := binary()
		if err == "" and is_kw("subclass") and tk(1)["t"] == "sym" and is_op("[", 2):
			adv()
			var cl := {"k": "class", "n": adv()["v"], "ext": null}
			if not (r2["k"] == "name" and r2["v"] == "null"):
				cl["ext"] = type_of(r2)
			cl.merge(block("decl"))
			return cl
		i = save
		pend = []
		err = ""
	if is_op("^"):
		adv()
		if at_end():
			return {"k": "ret", "e": null}
		var e0 := kwexpr()
		if bare(e0) and not e0.has("pre"):
			return {"k": "ret", "e": null}   # ^self: GDScript's bare return
		return {"k": "ret", "e": e0}
	var e := kwexpr(true)
	if err != "":
		return {}
	if e.has("_stmt"):
		e.erase("_stmt")
		return e
	if e["k"] == "_ctl":
		return {"k": e["v"]}
	if is_op(":="):
		adv()
		return assign(e, kwexpr())
	if e["k"] == "name" and e["v"] == "null" and not e.has("pre"):
		return {"k": "pass", "_nil": true}
	return {"k": "expr", "e": e}


## x := x + e reads as GDScript's x += e.
func assign(t: Dictionary, v: Dictionary) -> Dictionary:
	if not (t["k"] in ["name", "field", "sub"]):
		fail("can't assign to that")
	var op := "="
	if v["k"] == "bin" and v["op"] in COMPOUND and not v.has("opre") and not v.has("pre") and not v["l"].has("pre"):
		var OUT = load("res://scripts/proteas/pt_out.gd")
		if OUT.expr_text(v["l"], "gd") == OUT.expr_text(t, "gd"):
			op = str(v["op"]) + "="
			v = v["r"]
	return {"k": "assign", "t": t, "op": op, "v": v}


## A pragma: {kind: anno, anno} - an annotation; {kind: flag, flag} - a declaration's (static, const, its setter /
## getter); {kind: stmt, node} - a statement of its own (class_name, extends, signal, enum, a GDScript line); a
## method's {kind: arg / returns}.
func pragma() -> Dictionary:
	adv()
	var t := adv()
	var n: String = t["v"]
	if t["t"] == "n":
		expect_op(">")
		if n in ["static", "const"]:
			return {"kind": "flag", "flag": {n: true}}
		return {"kind": "anno", "anno": {"n": n, "args": null}}
	var out: Dictionary
	match n:
		"class_name":
			var cn := {"k": "classname", "n": sym_v(), "ext": null}
			if is_kw("extends"):
				adv()
				cn["ext"] = sym_v()
			out = {"kind": "stmt", "node": cn}
		"extends":
			if tk()["t"] == "str":
				out = {"kind": "stmt", "node": {"k": "extends", "v": null, "path": adv()["v"]}}
			else:
				out = {"kind": "stmt", "node": {"k": "extends", "v": sym_v()}}
		"signal":
			var sg := {"k": "signal", "n": sym_v(), "params": null}
			if is_kw("args"):
				adv()
				sg["params"] = []
				expect_op("#(")
				while tk()["t"] == "str" and err == "":
					var parts := str(adv()["v"]).split(":", true, 1)
					sg["params"].append({"n": parts[0], "type": parts[1] if parts.size() > 1 else null, "op": "", "v": null})
				expect_op(")")
			out = {"kind": "stmt", "node": sg}
		"enum":
			var en := {"k": "enum", "n": "", "items": [], "trail": false}
			if is_n("nil"):
				adv()
			else:
				en["n"] = sym_v()
			if not is_kw("values"):
				fail("an enum's values: missing")
				return {}
			adv()
			expect_op("#(")
			while err == "":
				soft()
				if is_op(")"):
					break
				var pre := take()
				if is_op("#("):
					adv()
					var k := put({"k": "name", "v": sym_v()}, pre)
					var v := unwrap(unary(), 3)
					expect_op(")")
					en["items"].append([k, v, "="])
				else:
					en["items"].append([put({"k": "name", "v": sym_v()}, pre), null, ""])
			var cp := take()
			if not cp.is_empty():
				en["cpre"] = cp
			expect_op(")")
			out = {"kind": "stmt", "node": en}
		"gdscript":
			if tk()["t"] != "str":
				fail("<gdscript: '...'> wants a string")
				return {}
			out = {"kind": "stmt", "node": {"k": "raw", "lines": [adv()["v"]]}}
		"setter", "getter":
			var names: Array = [[n.substr(0, 3), sym_v()]]
			while (is_kw("setter") or is_kw("getter")) and err == "":
				names.append([str(adv()["v"]).substr(0, 3), sym_v()])
			out = {"kind": "flag", "flag": {"acc_names": names}}
		"arg":
			var a := {"n": sym_v(), "type": null, "op": "", "v": null}
			if is_kw("type"):
				adv()
				a["type"] = sym_v()
			if is_kw("default") or is_kw("infer"):
				a["op"] = "=" if adv()["v"] == "default" else ":="
				a["v"] = unwrap(unary(), 3)
			out = {"kind": "arg", "arg": a}
		"returns":
			out = {"kind": "returns", "t": sym_v()}
		_:
			var an := {"n": n, "args": {"args": [], "trail": false}}
			if not is_op(">"):
				an["args"]["args"].append(unwrap(unary(), 3))
				while is_kw("with") and err == "":
					adv()
					an["args"]["args"].append(unwrap(unary(), 3))
			out = {"kind": "anno", "anno": an}
	expect_op(">")
	return out


func sym_v() -> String:
	var t := tk()
	if t["t"] == "sym":
		adv()
		return t["v"]
	fail("expected a #symbol but found '%s'" % t["v"])
	return ""


## | x ":T" | x := value  (":any": GDScript's untyped =) - with its accessors [ Klass >> x: v [ <setter> ... ] ].
func decl(annos: Array, fl: Dictionary) -> Dictionary:
	adv()
	if tk()["t"] != "n":
		fail("a declaration needs a name")
		return {}
	var n: String = adv()["v"]
	var d := {"k": "const" if fl.get("const", false) else "var", "n": n, "type": null, "op": "", "v": null}
	var any := false
	if tk()["t"] == "cm" and str(tk()["v"]).begins_with(":"):
		var tt: String = str(adv()["v"]).substr(1)
		if tt == "any":
			any = true
		else:
			d["type"] = tt
	expect_op("|")
	if d["k"] == "var":
		d["static"] = fl.get("static", false)
		d["annos"] = annos
		if fl.has("acc_names"):
			d["acc_names"] = fl["acc_names"]
	if is_n(n) and is_op(":=", 1):
		adv()
		adv()
		d["op"] = "=" if d["type"] != null or any else ":="
		d["v"] = kwexpr()
	elif any:
		fail("\":any\" without a value")
	if d["k"] == "const" and d["op"] == "":
		fail("a const needs a value")
	if d["k"] == "var" and is_op("["):
		d.merge(block("acc"))
	return d


## Klass >> name: a with: b [ <pragmas> statements ] - a method (a property's accessor in its block).
func method(annos: Array, ctx: String) -> Dictionary:
	adv()
	var st := false
	if is_n("class"):
		adv()
		st = true
	adv()   # >>
	var head := {"n": "", "params": []}
	if tk()["t"] == "n":
		head["n"] = adv()["v"]
	else:
		var first := true
		while err == "":
			var pre: Array = []
			if tk()["t"] != "kw":
				if first or peek_past()["t"] != "kw":
					break
				soft()
				pre = take()
			var k: String = adv()["v"]
			if first:
				head["n"] = k
			first = false
			soft()
			pre += take()
			if tk()["t"] != "n":
				fail("a parameter's name")
				return {}
			var p := {"n": adv()["v"], "type": null, "op": "", "v": null}
			if not pre.is_empty():
				p["pre"] = pre
			head["params"].append(p)
	var b := block("code", true)
	var ret: Variant = null
	var kind := ""
	for pr: Dictionary in b["prag"]:
		match pr.get("kind", ""):
			"anno":
				var an: Dictionary = pr["anno"]
				if an["n"] in ["setter", "getter"] and an["args"] == null:
					kind = an["n"]
				else:
					annos.append(an)
			"arg":
				var a: Dictionary = pr["arg"]
				for p2: Dictionary in head["params"]:
					if p2["n"] == a["n"]:
						p2["type"] = a["type"]
						p2["op"] = a["op"]
						p2["v"] = a["v"]
			"returns":
				ret = pr["t"]
			_:
				fail("that pragma in a method")
	b.erase("prag")
	if ctx == "acc":
		var ps: Array = head["params"]
		var ac := {"k": "acc", "n": "set" if kind == "setter" or (kind == "" and not ps.is_empty()) else "get",
			"p": ps[0]["n"] if not ps.is_empty() else null, "ptype": ps[0]["type"] if not ps.is_empty() else null}
		ac.merge(b)
		return ac
	var code := false
	for s: Dictionary in b["body"]:
		if not (s["k"] in ["blank", "cmt"]):
			code = true
	var f := {"k": "func", "n": head["n"], "params": head["params"], "ret": ret, "static": st, "annos": annos,
		"abstract": not code}
	f.merge(b)
	return f


## A type written as an expression (Bar, Outer Inner) - its text.
func type_of(e: Dictionary) -> String:
	if e["k"] == "name":
		return e["v"]
	if e["k"] == "field":
		return type_of(e["e"]) + "." + str(e["n"])
	fail("a type")
	return ""


# --- expressions ----------------------------------------------------------------------------------------------------

## A keyword message (or what's under it). `top`: a statement's - ifTrue: whileTrue: do: match: become statements,
## at:put: and setters assignments.
func kwexpr(top := false) -> Dictionary:
	soft()
	var pre := take()
	var recv := put(binary(), pre)
	if err != "":
		return recv
	var nx := peek_past()
	if nx["t"] != "kw":
		if recv["k"] == "call":
			_cpre(recv)
		return recv
	var kpre: Array = []
	if nx != tk():
		soft()
		kpre = take()
	recv = unwrap(recv, 2)
	if top and is_kw("match") and kpre.is_empty():
		adv()
		return match_block(recv)
	var parts: Array = []
	while err == "":
		var t := tk()
		adv()
		soft()
		var apre := take()
		var a := unwrap(put(binary(), apre), 2)
		parts.append({"k": t["v"], "pre": kpre, "a": a})
		kpre = []
		var nx2 := peek_past()
		if nx2["t"] != "kw":
			break
		if nx2 != tk():
			soft()
			kpre = take()
	if err != "":
		return recv
	var e := build_kw(recv, parts, top)
	if e.get("k", "") == "call":
		_cpre(e)
	return e


## The line breaks before what closes a call (GDScript's ")").
func _cpre(c: Dictionary) -> void:
	var nx := peek_past()
	if nx != tk() and (nx["t"] == "eof" or (nx["t"] == "op" and nx["v"] in [".", ")"])):
		soft()
		var cp := take()
		if not cp.is_empty():
			c["cpre"] = cp


func bare(e: Dictionary) -> bool:
	return e.get("k", "") == "name" and e["v"] == "self" and e.has("_bare")


func build_kw(recv: Dictionary, parts: Array, top: bool) -> Dictionary:
	var ks: Array = []
	var args: Array = []
	for p: Dictionary in parts:
		ks.append(p["k"])
		args.append(p["a"])
	var sel := ":".join(ks)
	var a0: Dictionary = args[0]
	var opre: Array = parts[0]["pre"]
	if top and ks[0] == "ifTrue":
		return if_stmt(recv, parts)
	if top and sel == "whileTrue":
		var wl := {"k": "while", "c": block_expr(recv), "_stmt": true}
		wl.merge(blk(a0))
		return wl
	if top and sel == "do" and a0["k"] == "lambda" and a0.has("_raw") and (a0["params"] as Array).size() == 1:
		var fr := {"k": "for", "v": a0["params"][0]["n"], "type": a0["params"][0]["type"], "it": recv, "_stmt": true}
		fr.merge(blk(a0, true))
		return fr
	if KWOP.has(sel):
		var op: String = KWOP[sel]
		var node: Dictionary
		match sel:
			"and", "or":
				node = {"k": "bin", "op": op, "l": recv, "r": block_expr(a0)}
			"includes", "excludes":
				node = {"k": "bin", "op": op, "l": a0, "r": recv}
			"isKindOf", "isNotKindOf", "as":
				node = {"k": "bin", "op": op, "l": recv, "r": moved({"k": "name", "v": type_of(a0)}, a0)}
			_:
				node = {"k": "bin", "op": op, "l": recv, "r": a0}
		if not opre.is_empty():
			node["opre"] = opre
		return node
	if sel == "ifTrue:ifFalse":
		return {"k": "tern", "a": block_expr(a0), "c": recv, "b": block_expr(args[1]), "ipre": opre,
			"epre": parts[1]["pre"]}
	if sel == "at":
		return {"k": "sub", "e": recv, "i": a0}
	if sel == "at:put":
		if not top:
			fail("at:put: is a statement")
		var s := assign({"k": "sub", "e": recv, "i": a0}, args[1])
		s["_stmt"] = true
		return s
	if ks[0] == "perform":
		if not (a0["k"] == "str" and a0["p"] == "&"):
			fail("perform: wants a #symbol")
			return {}
		for j in range(1, ks.size()):
			if ks[j] != "with":
				fail("perform: then with:")
		var pc := {"k": "call", "recv": null if bare(recv) else recv, "n": a0["v"], "args": args.slice(1),
			"trail": false, "_forced": true}
		return moved(pc, recv) if bare(recv) else pc
	if sel == "instVarNamed":
		return {"k": "field", "e": recv, "n": sym_of(a0), "_forced": true}
	if sel == "instVarNamed:put":
		if not top:
			fail("instVarNamed:put: is a statement")
		var s2 := assign({"k": "field", "e": recv, "n": sym_of(a0)}, args[1])
		s2["_stmt"] = true
		return s2
	if sel in ["childNode", "uniqueNode"] and bare(recv) and a0["k"] == "str" and a0["p"] == "":
		var nv: String = ("$" if sel == "childNode" else "%") + str(a0["v"]).replace("\\\"", "\"")
		return moved({"k": "node", "v": nv, "_forced": true}, recv)
	if recv["k"] == "name" and str(recv["v"]) in BUILTIN and not recv.has("_bare") and ks[0] == "new":
		return moved({"k": "call", "recv": null, "n": recv["v"], "args": args, "trail": false}, recv)
	if top and not bare(recv) and ks.size() == 1 and PH.field_of(recv, ks[0]) and not (ks[0] in PH.RESERVED):
		var s3 := assign({"k": "field", "e": recv, "n": ks[0]}, a0)
		s3["_stmt"] = true
		return s3
	if ks[0] in PH.RESERVED:
		fail("%s: is Proteas's own (a method of that name: perform: #%s)" % [ks[0], ks[0]])
	var c := {"k": "call", "recv": null if bare(recv) else recv, "n": ks[0], "args": args, "trail": false}
	return moved(c, recv) if bare(recv) else c


func sym_of(e: Dictionary) -> String:
	if e["k"] == "str" and e["p"] == "&":
		return e["v"]
	fail("a #symbol")
	return ""


## [ statements ] as a statement's body: {body, inline, hc}. (`params`: a do: block's.)
func blk(lam: Dictionary, params := false) -> Dictionary:
	if lam.get("k", "") != "lambda" or not lam.has("_raw") or (not params and not (lam["params"] as Array).is_empty()) \
			or lam["ret"] != null:
		fail("a [ block ] here")
		return {"body": []}
	var out := {"body": lam["body"], "inline": lam["inline"], "_close_ws": lam.get("_close_ws")}
	if lam.has("hc"):
		out["hc"] = lam["hc"]
	return out


## [ an expression ] - its expression.
func block_expr(lam: Dictionary) -> Dictionary:
	if lam.get("k", "") != "lambda" or not lam.has("_raw") or not (lam["params"] as Array).is_empty():
		fail("a [ block ] here")
		return {"k": "name", "v": "?"}
	var code: Array = []
	for s: Dictionary in lam["body"]:
		if not (s["k"] in ["blank", "cmt"]):
			code.append(s)
	if code.size() != 1 or (lam["body"] as Array).size() != 1 or (lam.has("hc") and lam["inline"]):
		fail("one expression in the [ block ]")
		return {"k": "name", "v": "?"}
	var s0: Dictionary = code[0]
	if s0["k"] == "expr" or (s0["k"] == "ret" and s0["e"] != null):
		# [ on its own line: the line break before the expression
		if not lam["inline"] and not s0.has("tc"):
			return put(s0["e"], [{"c": lam.get("hc"), "ws": s0.get("ws", ""), "bs": false}])
		return s0["e"]
	if s0["k"] == "pass" and s0.has("_nil"):
		return {"k": "name", "v": "null"}
	fail("an expression in the [ block ]")
	return {"k": "name", "v": "?"}


func if_stmt(cond: Dictionary, parts: Array) -> Dictionary:
	var node := {"k": "if", "branches": [], "else": null, "_stmt": true}
	var b := {"c": cond, "ws": ""}
	b.merge(blk(parts[0]["a"]))
	var w: Variant = b.get("_close_ws")
	node["branches"].append(b)
	if parts.size() == 1:
		return node
	if parts.size() != 2 or parts[1]["k"] != "ifFalse":
		fail("ifTrue: [ ] ifFalse: [ ]")
		return node
	var eb := blk(parts[1]["a"])
	var code: Array = []
	for s: Dictionary in eb["body"]:
		if not (s["k"] in ["blank", "cmt"]):
			code.append(s)
	if code.size() == 1 and code[0]["k"] == "if" and code[0].get("same", false) and eb["body"].size() == 1:
		var inner: Dictionary = code[0]
		inner["branches"][0]["ws"] = w if w != null else ""
		node["branches"].append_array(inner["branches"])
		node["else"] = inner["else"]
	else:
		eb["ws"] = w if w != null else ""
		node["else"] = eb
	return node


func match_block(e: Dictionary) -> Dictionary:
	var node := {"k": "match", "e": e, "branches": [], "_stmt": true}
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
			no_assoc = true
			b["pats"].append(unwrap(binary(), 2))
			no_assoc = false
			if is_op(","):
				adv()
				continue
			break
		if is_kw("when"):
			adv()
			b["guard"] = block_expr(primary())
		expect_op("->")
		if not is_op("["):
			fail("a branch's [ block ]")
			break
		b.merge(blk(lambda_lit()))
		if is_op("."):
			adv()
		if tk()["t"] == "cm" and tk(1)["t"] in ["nl", "eof"]:
			var bb: Array = b["body"]
			if not bb.is_empty() and not bb[-1].has("tc"):
				bb[-1]["tc"] = adv()["v"]
		node["branches"].append(b)
	expect_op("]")
	return node


func _binop(t: Dictionary) -> bool:
	return t["t"] == "op" and OPS.has(t["v"]) and not (no_assoc and t["v"] == "->")


## Binary messages, left to right.
func binary() -> Dictionary:
	var l := unary()
	while err == "":
		var nx := peek_past()
		if not _binop(nx):
			break
		var opre: Array = []
		if nx != tk():
			soft()
			opre = take()
		var op: String = OPS[adv()["v"]]
		soft()
		var rp := take()
		var r := unwrap(put(unary(), rp), 3)
		l = unwrap(l, 2)
		if op == "->":
			l = moved({"k": "assoc", "l": l, "r": r}, l)
			continue
		var node := {"k": "bin", "op": op, "l": l, "r": r}
		if not opre.is_empty():
			node["opre"] = opre
		l = node
	return l


func unary() -> Dictionary:
	var e := primary()
	while err == "" and tk()["t"] == "n":
		e = unary_msg(unwrap(e, 3), adv()["v"])
	return e


func unary_msg(r: Dictionary, n: String) -> Dictionary:
	if UNOP.has(n):
		return moved({"k": "un", "op": UNOP[n], "e": r}, r)
	if n == "asDictionary" and r["k"] == "arr":
		var d := {"k": "dict", "items": [], "trail": r.get("trail", false)}
		for it: Dictionary in r["items"]:
			if it["k"] != "assoc":
				fail("asDictionary wants {key -> value. ...}")
				return d
			d["items"].append([moved(it["l"], it), it["r"], ":"])
		if r.has("cpre"):
			d["cpre"] = r["cpre"]
		return moved(d, r)
	if n == "asNodePath" and r["k"] == "str" and r["p"] == "":
		r["p"] = "^"
		return r
	if bare(r):
		if n in ["halt", "break", "continue"]:
			return {"k": "_ctl", "v": "breakpoint" if n == "halt" else n}
		if n in PH.RESERVED:
			fail("%s is Proteas's own (a method of that name: self perform: #%s)" % [n, n])
		return moved({"k": "call", "recv": null, "n": n, "args": [], "trail": false}, r)
	if n == "new" and r["k"] == "name" and str(r["v"]) in BUILTIN:
		return moved({"k": "call", "recv": null, "n": r["v"], "args": [], "trail": false}, r)
	if n in PH.RESERVED:
		fail("%s is Proteas's own (a method of that name: perform: #%s)" % [n, n])
	if PH.field_of(r, n):
		return {"k": "field", "e": r, "n": n}
	return {"k": "call", "recv": r, "n": n, "args": [], "trail": false}


func gd_num(v: String) -> String:
	var r := v.find("r")
	if r > 0 and v.substr(0, r).is_valid_int():
		var base := v.substr(0, r)
		if base == "16":
			return "0x" + v.substr(r + 1)
		if base == "2":
			return "0b" + v.substr(r + 1)
		fail("numbers in base 16 or 2")
	return v


func primary() -> Dictionary:
	var t := tk()
	match t["t"]:
		"num":
			adv()
			var v: String = t["v"]
			if v.begins_with("-"):
				return {"k": "un", "op": "-", "e": {"k": "num", "v": gd_num(v.substr(1))}}
			return {"k": "num", "v": gd_num(v)}
		"str":
			adv()
			var s: String = t["v"]
			return {"k": "str", "v": s.replace("\"", "\\\""), "q": "\"\"\"" if s.contains("\n") else "\"", "p": ""}
		"sym":
			adv()
			return {"k": "str", "v": str(t["v"]).replace("\"", "\\\""), "q": "\"", "p": "&"}
		"n":
			adv()
			if t["v"] == "self":
				return {"k": "name", "v": "self", "_bare": true}
			return {"k": "name", "v": "null" if t["v"] == "nil" else t["v"]}
		"op":
			match t["v"]:
				"(":
					adv()
					var na := no_assoc
					no_assoc = false
					var e := kwexpr()
					no_assoc = na
					soft()
					var cp := take()
					expect_op(")")
					if cp.is_empty():
						if e.has("_forced"):
							e.erase("_forced")
							return e
						if bare(e) and not e.has("pre"):
							return {"k": "name", "v": "self"}
						if e.get("k", "") == "paren" and e.has("_p") and not e.has("_kept"):
							e["_kept"] = true   # ((x)): GDScript's brackets round what Pharo brackets anyway
							return e
					var pn := {"k": "paren", "e": e, "_p": true}
					if not cp.is_empty():
						pn["cpre"] = cp
					return pn
				"{":
					return array_lit()
				"[":
					return lambda_lit()
	fail("unexpected '%s'" % t["v"])
	adv()
	return {"k": "name", "v": "?"}


func array_lit() -> Dictionary:
	var node := {"k": "arr", "items": [], "trail": false}
	var na := no_assoc
	no_assoc = false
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
	no_assoc = na
	var cp := take()
	if not cp.is_empty():
		node["cpre"] = cp
	expect_op("}")
	return node


## [:a ":int" | "->int" statements ] - a block: a GDScript lambda (its last statement without a full stop its return),
## or a statement's body.
func lambda_lit() -> Dictionary:
	var node := {"k": "lambda", "params": [], "ret": null, "body": [], "inline": true, "name": "", "_raw": true}
	var na := no_assoc
	no_assoc = false
	adv()
	var head := false
	while is_op(":") and tk(1)["t"] == "n" and err == "":
		adv()
		head = true
		var p := {"n": adv()["v"], "type": null, "op": "", "v": null}
		if tk()["t"] == "cm" and str(tk()["v"]).begins_with(":") and tk(1)["t"] != "nl":
			p["type"] = str(adv()["v"]).substr(1)
		node["params"].append(p)
	if not head and tk()["t"] == "cm" and str(tk()["v"]).begins_with("->") and is_op("|", 1):
		node["ret"] = str(adv()["v"]).substr(2)
		head = true
	if head:
		expect_op("|")
	if node["ret"] == null and tk()["t"] == "cm" and str(tk()["v"]).begins_with("->"):
		node["ret"] = str(adv()["v"]).substr(2)
	if tk()["t"] == "cm" and tk(1)["t"] == "nl":
		node["hc"] = adv()["v"]
	node["inline"] = tk()["t"] != "nl"
	node["body"] = items("code", true)
	node["_close_ws"] = line_ws(i)
	expect_op("]")
	no_assoc = na
	return node
