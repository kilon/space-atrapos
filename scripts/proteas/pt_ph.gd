extends RefCounted
## Proteas in Pharo's syntax: the printer of the tree pt_gd.gd reads GDScript into (pt_read.gd reads the text back
## into the same tree), and the rules the two share. No class_name (loaded by path).
##
## Line for line: a statement starts on its own line in both languages (or after a full stop - GDScript's ;), an
## expression breaks where its source did, blank and comment lines stay - line n of one is line n of the other.
##
## The mapping (the Archive's Proteas book has it whole):
##   a.f()  a f            a.f(x, y)  a f: x with: y      f(x)  self f: x       self.f()  (self) f
##   a.b    a b (b a field: data/proteas_fields.json, or capitalised)   else (a instVarNamed: #b) / (a perform: #f)
##   Vector3(1, 2)  Vector3 new: 1 with: 2                Node3D.new()  Node3D new
##   x = 1  x := 1.        a.b = 1  a b: 1.               a[i] = 1  a at: i put: 1.      a[i]  a at: i
##   x += 1  x := x + 1.   return x  ^x.                  pass  nil.      break  self break.      breakpoint  self halt.
##   var x := 1  | x | x := 1.     var x = 1  | x ":any" | x := 1.     var x: int = 1  | x ":int" | x := 1.
##   [1, 2]  {1. 2}        {"a": 1}  {'a' -> 1} asDictionary       "s"  's'     &"n"  #n     ^"p"  'p' asNodePath
##   $Node  (self childNode: 'Node')   %U  (self uniqueNode: 'U')    null  nil   # note  " note"
##   a == b  a = b    a != b  a ~= b    a and b  a and: [b]    a or b  a or: [b]    not a  a not    -a  a negated
##   a & b  a bitAnd: b   a | b  a bitOr: b   a ^ b  a bitXor: b   ~a  a bitInvert   await s  s await
##   x in y  y includes: x   x not in y  y excludes: x   x is T  x isKindOf: T   x as T  x as: T
##   a if c else b  c ifTrue: [a] ifFalse: [b]           func(x): return x * 2  [:x | x * 2]
##   if / elif / else   c ifTrue: [ ... ] ifFalse: [ d ifTrue: [ ... ] ifFalse: [ ... ] ].
##   for x in xs   xs do: [:x | ... ].    while c   [c] whileTrue: [ ... ].    match x   x match: [ 1, 2 -> [ ... ] ].
##   func f(a, b: int = 2) -> int:   Klass >> f: a with: b [ <arg: #b type: #int default: 2> <returns: #int>
##   static func   Klass class >> f [      @export var x   <export> | x |      @tool  <tool>
##   extends X  <extends: #X>    class_name Y  <class_name: #Y>    signal s(a)  <signal: #s args: #('a')>
##   enum E {A, B = 2}  <enum: #E values: #(#A #(#B 2))>    const X := 1  <const> | X | X := 1.
##   class Foo extends Bar:  Bar subclass: #Foo [           a line kept as GDScript  <gdscript: '...'>
## Binary messages read left to right, all of one precedence (unary > binary > keyword): the brackets Pharo needs are
## written, the ones GDScript needs are added back by its printer (pt_out.gd).

## The built-in types: `T(...)` constructs one (Proteas: T new: ...); any other `T.new(...)`.
const BUILTIN := ["bool", "int", "float", "String", "StringName", "NodePath", "Vector2", "Vector2i", "Vector3", "Vector3i",
	"Vector4", "Vector4i", "Rect2", "Rect2i", "Transform2D", "Transform3D", "Plane", "Quaternion", "AABB", "Basis",
	"Projection", "Color", "RID", "Callable", "Signal", "Dictionary", "Array", "PackedByteArray", "PackedInt32Array",
	"PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedStringArray", "PackedVector2Array",
	"PackedVector3Array", "PackedColorArray", "PackedVector4Array"]

## GDScript's precedences (pt_gd.gd's).
const BIN := {
	"or": 2, "||": 2, "and": 4, "&&": 4, "in": 8, "not in": 8,
	"<": 10, ">": 10, "==": 10, "!=": 10, "<=": 10, ">=": 10,
	"|": 12, "^": 14, "&": 16, "<<": 18, ">>": 18, "+": 20, "-": 20, "*": 22, "/": 22, "%": 22,
	"**": 26, "is": 28, "is not": 28, "as": 28,
}
const UNPREC := {"not": 6, "!": 6, "-": 24, "+": 24, "~": 24, "await": 30}

## GDScript's operators that stay binary messages.
const OPS := {"==": "=", "!=": "~=", "+": "+", "-": "-", "*": "*", "/": "/", "%": "%", "**": "**",
	"<": "<", ">": ">", "<=": "<=", ">=": ">=", "<<": "<<", ">>": ">>"}
## ... and the ones that become keyword messages.
const KWBIN := {"and": "and", "&&": "and", "or": "or", "||": "or", "&": "bitAnd", "|": "bitOr", "^": "bitXor",
	"in": "includes", "not in": "excludes", "is": "isKindOf", "is not": "isNotKindOf", "as": "as"}
const UNSEL := {"not": "not", "!": "not", "-": "negated", "~": "bitInvert", "await": "await"}

## Selectors with a meaning of their own: a method of the game's with one of these names is sent with perform:.
const RESERVED := ["not", "negated", "bitInvert", "await", "asDictionary", "asNodePath", "halt", "break", "continue",
	"and", "or", "includes", "excludes", "isKindOf", "isNotKindOf", "as", "bitAnd", "bitOr", "bitXor", "at",
	"ifTrue", "ifFalse", "whileTrue", "do", "match", "perform", "instVarNamed", "childNode", "uniqueNode", "subclass",
	"when", "put"]

static var _fields: Dictionary = {}

var buf: PackedStringArray = []
var _dot := -1        # (where the last full stop went - a closing bracket right after takes its place)
var _tc := ""         # (a comment that ends the line: written at its end - after any closing brackets)
var klass: Array = ["Script"]
var _acc := ""        # (the property whose accessors are being written)


# --- the shared rules -----------------------------------------------------------------------------------------------

## The names a unary message reads as a field (data/proteas_fields.json - tools/proteas_fields.gd makes it).
static func fields() -> Dictionary:
	if _fields.is_empty():
		var t: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/proteas_fields.json"))
		if t is Array:
			for n in t:
				_fields[str(n)] = true
		_fields["x"] = true
	return _fields


static func is_field(n: String) -> bool:
	if n == "":
		return false
	var c := n[0]
	return (c != c.to_lower()) or fields().has(n)


## A unary message `n` sent to `r` reads as a field (Game's are all calls: the Game API).
static func field_of(r: Variant, n: String) -> bool:
	if r is Dictionary and r["k"] == "name" and r["v"] == "Game":
		return false
	return is_field(n)


## A field that must be written (a instVarNamed: #b) - its name would read as a call.
static func forced_field(e: Dictionary) -> bool:
	return not field_of(e["e"], str(e["n"])) or str(e["n"]) in RESERVED


## A call that must be written (a perform: #f with: ...) - its name would read as a field or as one of Proteas's own.
static func forced_call(e: Dictionary) -> bool:
	var n: String = e["n"]
	var r: Variant = e["recv"]
	if r == null:
		return not (n in BUILTIN) and n in RESERVED
	if n in RESERVED or field_of(r, n):
		return true
	return n == "new" and r["k"] == "name" and str(r["v"]) in BUILTIN


static func neg_lit(e: Dictionary) -> bool:
	return e["k"] == "un" and e["op"] == "-" and e["e"]["k"] == "num" and not e["e"].has("pre") \
		and not str(e["e"]["v"]).begins_with("-")


## How tightly an expression binds as Pharo writes it: 1 keyword message, 2 binary, 3 unary, 4 primary.
static func plevel(e: Dictionary) -> int:
	match e["k"]:
		"bin":
			return 1 if KWBIN.has(e["op"]) else 2
		"assoc":
			return 2
		"un":
			return 4 if neg_lit(e) else 3
		"tern", "sub":
			return 1
		"field":
			return 4 if forced_field(e) else 3
		"call":
			if forced_call(e):
				return 4
			return 3 if (e["args"] as Array).is_empty() else 1
		"dict":
			return 3
		"str":
			return 3 if e.get("p", "") == "^" else 4
	return 4


## Does GDScript need brackets round `c` - the `side` child of `p` - to read it back the same?
static func need_gd(p: Dictionary, side: String, c: Dictionary) -> bool:
	var ck: String = c["k"]
	match p["k"]:
		"bin":
			var op: String = p["op"]
			if side == "r" and op in ["is", "is not", "as"]:
				return false
			var P: int = BIN[op]
			match ck:
				"bin":
					var C: int = BIN[c["op"]]
					if side == "l":
						return C < P or (C == P and op == "**")
					return C < P or (C == P and op != "**")
				"un":
					if side == "r" and neg_lit(c):
						return false
					return UNPREC[c["op"]] < P
				"tern", "lambda":
					return true
			return false
		"un":
			match ck:
				"bin":
					return BIN[c["op"]] <= UNPREC[p["op"]]
				"tern", "lambda":
					return true
			return false
		"tern":
			if side in ["a", "c"]:
				return ck in ["tern", "lambda"]
			return false
		"call", "field", "sub":
			if side == "recv":
				return ck in ["bin", "un", "tern", "lambda"]
			return false
	return false


static func sym(t: String) -> String:
	if t.is_valid_identifier():
		return "#" + t
	return "#'" + t.replace("'", "''") + "'"


static func quote(t: String) -> String:
	return "'" + t.replace("'", "''") + "'"


# --- printing -------------------------------------------------------------------------------------------------------

static func pt(items: Array, ends_nl := true, klass_name := "Script") -> String:
	var o = load("res://scripts/proteas/pt_ph.gd").new()
	o.klass = [klass_name]
	o.body(items)
	return o.done(ends_nl)


## One expression as text (the REPL's echo).
static func expr_text(e: Dictionary) -> String:
	var o = load("res://scripts/proteas/pt_ph.gd").new()
	o.ex(e, 1)
	o._flush()
	return "".join(o.buf)


func done(ends_nl: bool) -> String:
	_flush()
	var s := "".join(buf)
	if s.begins_with("\n"):
		s = s.substr(1)
	return s + ("\n" if ends_nl else "")


func w(s: String) -> void:
	# right after a line break the break's own indent stands for the space before what follows
	if s.begins_with(" ") and not buf.is_empty() and buf[-1].begins_with("\n") and buf[-1].strip_edges() == "":
		s = s.substr(1)
	buf.append(s)


## Something Proteas can't say: the reader stops at it (the statement stays GDScript).
func bad(what: String) -> void:
	w(" `" + what + "` ")


func line_comment(c: String) -> void:
	_tc += " " + comment(c)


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
		if last.ends_with(" ") and not last.strip_edges(true, false).begins_with("\""):
			buf[-1] = last.rstrip(" ")
	buf.append("\n" + ws)


## The line breaks before an element (their comments with them).
func breaks(pre: Variant) -> void:
	if pre == null:
		return
	for b: Dictionary in pre:
		if b["c"] != null:
			line_comment(str(b["c"]))
		nl(str(b["ws"]))


func comment(c: String) -> String:
	return "\"" + c.replace("\"", "\"\"") + "\""


# --- statements -----------------------------------------------------------------------------------------------------

func body(items: Array) -> void:
	for it: Dictionary in items:
		stmt(it)


func line_start(it: Dictionary) -> void:
	if it.get("same", false):
		if not buf.is_empty() and buf[-1] == " |":
			w(".")   # (| x |. y := 2 - the declaration ended)
		w(" ")
	else:
		nl(str(it.get("ws", "")))


func term() -> void:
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
				var s := str(ls[j])
				if j == 0 and it.get("same", false):
					w(" <gdscript: " + quote(s.strip_edges(true, false)) + ">")
					continue
				_flush()
				var ind := s.substr(0, s.length() - s.strip_edges(true, false).length())
				buf.append("\n" + ind + "<gdscript: " + quote(s.substr(ind.length())) + ">")
			return
	line_start(it)
	match k:
		"expr":
			var e: Dictionary = it["e"]
			if e["k"] == "tern" or (e["k"] == "name" and e["v"] == "null"):
				bad("expr")
			ex(e, 1)
			term()
		"assign":
			assign(it)
			term()
		"var", "const":
			decl(it)
		"acc":
			accessor(it)
		"ret":
			var r: Variant = it["e"]
			if r == null:
				w("^self")   # (Pharo's: nothing in particular)
			elif r["k"] == "name" and r["v"] == "self" and not r.has("pre"):
				w("^(self)")
			else:
				w("^")
				ex(r, 1)
			term()
		"pass":
			w("nil")
			term()
		"break", "continue":
			w("self " + k)
			term()
		"breakpoint":
			w("self halt")
			term()
		"signal":
			w("<signal: " + sym(str(it["n"])))
			var ps: Variant = it["params"]
			if ps != null:
				var names: Array = []
				for p: Dictionary in ps:
					if p.has("pre") or p["op"] != "":
						bad("signal")
					names.append(quote(str(p["n"]) + (":" + str(p["type"]) if p["type"] != null else "")))
				w(" args: #(" + " ".join(names) + ")")
			w(">")
		"enum":
			w("<enum: " + (sym(str(it["n"])) if it["n"] != "" else "nil") + " values: #(")
			var items: Array = it["items"]
			for j in items.size():
				var kv: Array = items[j]
				breaks(kv[0].get("pre"))
				if j > 0:
					w(" ")
				if kv[2] == "=":
					w("#(" + sym(str(kv[0]["v"])) + " ")
					ex(kv[1], 3)
					w(")")
				else:
					w(sym(str(kv[0]["v"])))
			breaks(it.get("cpre"))
			w(")>")
		"classname":
			w("<class_name: " + sym(str(it["n"])))
			if it["ext"] != null:
				w(" extends: " + sym(str(it["ext"])))
			w(">")
		"extends":
			if it["v"] != null:
				w("<extends: " + sym(str(it["v"])) + ">")
			else:
				w("<extends: " + quote(str(it["path"])) + ">")
		"anno":
			prag(it["annos"])
			if not buf.is_empty() and buf[-1] == " ":
				buf[-1] = ""
		"class":
			if it.has("path"):
				bad("class path")
			var ext: Variant = it["ext"]
			w(("nil" if ext == null else " ".join(str(ext).split("."))) + " subclass: " + sym(str(it["n"])) + " [")
			klass.append(str(it["n"]))
			block_body(it, false)
			klass.pop_back()
		"func":
			func_stmt(it)
		"if":
			if_stmt(it)
		"while":
			w("[")
			ex(it["c"], 1)
			w("] whileTrue: [")
			block_body(it, true)
		"for":
			ex(it["it"], 2)
			w(" do: [:" + str(it["v"]))
			if it["type"] != null:
				w(" \":" + str(it["type"]) + "\"")
			w(" |")
			block_body(it, true)
		"match":
			match_stmt(it)
		_:
			bad(k)
	if it.has("tc"):
		line_comment(str(it["tc"]))


## Pragmas on a line (each followed by a space).
func prag(list: Array) -> void:
	for a: Dictionary in list:
		w("<" + str(a["n"]))
		if a["args"] != null:
			var args: Array = a["args"]["args"]
			if args.is_empty():
				w(":")
			for j in args.size():
				w(": " if j == 0 else " with: ")
				ex(args[j], 3)
		w("> ")


func decl(it: Dictionary) -> void:
	prag(it.get("annos", []))
	if it["k"] == "const":
		w("<const> ")
	if it.get("static", false):
		w("<static> ")
	if it.has("acc_names"):
		var parts: Array = []
		for a: Array in it["acc_names"]:
			parts.append("%ster: %s" % [a[0], sym(str(a[1]))])
		w("<" + " ".join(parts) + "> ")
	var n: String = it["n"]
	w("| " + n)
	if it["type"] != null:
		w(" \":" + str(it["type"]) + "\"")
	elif it["op"] == "=":
		w(" \":any\"")
	w(" |")
	if it["op"] != "":
		w(" " + n + " := ")
		ex(it["v"], 1)
		if not it.has("body"):
			term()
	if it.has("body"):
		w(" [")
		_acc = n
		block_body(it, false)


## A property's set / get: Klass >> x: v [ <setter> / Klass >> x [ <getter>.
func accessor(it: Dictionary) -> void:
	w(str(klass[-1]) + " >> " + _acc)
	if it["p"] != null:
		w(": " + str(it["p"]))
	w(" [ <" + ("setter" if it["n"] == "set" else "getter") + ">")
	if it["ptype"] != null:
		w(" <arg: " + sym(str(it["p"])) + " type: " + sym(str(it["ptype"])) + ">")
	block_body(it, false)


func func_stmt(it: Dictionary) -> void:
	w(str(klass[-1]) + (" class" if it.get("static", false) else "") + " >> ")
	var ps: Array = it["params"]
	if ps.is_empty():
		w(str(it["n"]))
	for j in ps.size():
		var p: Dictionary = ps[j]
		if j == 0:
			w(str(it["n"]) + ":")
			breaks(p.get("pre"))
			w(" " + str(p["n"]))
		else:
			breaks(p.get("pre"))
			w(" with: " + str(p["n"]))
	w(" [")
	var annos: Array = it.get("annos", [])
	if not annos.is_empty():
		w(" ")
		prag(annos)
		buf[-1] = buf[-1].rstrip(" ")
	for p2: Dictionary in ps:
		if p2["type"] == null and p2["op"] == "":
			continue
		w(" <arg: " + sym(str(p2["n"])))
		if p2["type"] != null:
			w(" type: " + sym(str(p2["type"])))
		if p2["op"] != "":
			w(" default: " if p2["op"] == "=" else " infer: ")
			ex(p2["v"], 3)
		w(">")
	if it["ret"] != null:
		w(" <returns: " + sym(str(it["ret"])) + ">")
	if it.get("abstract", false):
		w(" ]")
		return
	block_body(it, false)


## A block's body after its header: the header comment, the statements (inline: on the header's line), and the closing
## bracket after its last line of code (`stmt_term`: a full stop after it - a statement - or not: a declaration).
func block_body(it: Dictionary, stmt_term: bool, closing := true) -> void:
	if it.has("hc"):
		line_comment(str(it["hc"]))
	var items: Array = it.get("body", [])
	var last := -1
	for j in items.size():
		if not (items[j]["k"] in ["blank", "cmt"]):
			last = j
	for j in items.size():
		stmt(items[j])
		if j == last and closing:
			close()
			if stmt_term:
				term()
	if last < 0 and closing:
		close()
		if stmt_term:
			term()


func if_stmt(it: Dictionary) -> void:
	var brs: Array = it["branches"]
	var has_else: bool = it["else"] != null
	for j in brs.size():
		var b: Dictionary = brs[j]
		if j > 0:
			nl(str(b["ws"]))
			w("] ifFalse: [ ")
		ex(b["c"], 2)
		w(" ifTrue: [")
		block_body(b, false, j == brs.size() - 1 and not has_else)
	if has_else:
		var e: Dictionary = it["else"]
		nl(str(e["ws"]))
		w("] ifFalse: [")
		block_body(e, false, true)
	for j in brs.size() - 1:
		w(" ]")
	term()


func match_stmt(it: Dictionary) -> void:
	ex(it["e"], 2)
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
			var p: Dictionary = ps[q]
			if p["k"] in ["pvar", "rest"]:
				bad("pattern")
			else:
				ex(p, 2)
		if b["guard"] != null:
			w(" when: [")
			ex(b["guard"], 1)
			w("]")
		w(" -> [")
		if j == brs.size() - 1:
			block_body(b, false, true)
			close()
			term()
		else:
			block_body(b, true, true)
	if brs.is_empty():
		close()
		term()


func assign(it: Dictionary) -> void:
	var t: Dictionary = it["t"]
	var v: Dictionary = it["v"]
	var op: String = it["op"]
	var comp := op != "="
	if comp:
		var l := t.duplicate()
		l.erase("pre")
		v = {"k": "bin", "op": op.substr(0, op.length() - 1), "l": l, "r": v}
	match t["k"]:
		"name":
			ex(t, 1)
			w(" := ")
			val(v, 1, comp)
		"field":
			if forced_field(t):
				recv_out(t, t["e"], 2)
				w(" instVarNamed: #" + str(t["n"]) + " put: ")
			else:
				recv_out(t, t["e"], 3)
				w(" " + str(t["n"]) + ": ")
			val(v, 2, comp)
		"sub":
			kid(t, "recv", t["e"], 2)
			w(" at: ")
			ex(t["i"], 2)
			w(" put: ")
			val(v, 2, comp)
		_:
			bad("assign")


## An assignment's value - a compound one's (x += e: x := x + e) right operand with the brackets GDScript has (none
## added: x -= (a - b) keeps them, x -= a - b reads back the same).
func val(v: Dictionary, R: int, comp: bool) -> void:
	if not comp:
		ex(v, R)
		return
	breaks(v.get("pre"))
	var lv := plevel(v)
	if lv < R:
		w("(")
	if KWBIN.has(v["op"]):
		ex_inner(v)
	else:
		kid(v, "l", v["l"], 2)
		w(" " + str(OPS[v["op"]]) + " ")
		ex(v["r"], 3, false)
	if lv < R:
		w(")")


# --- expressions ----------------------------------------------------------------------------------------------------

## `c` printed as the `side` child of `p`, where Pharo needs it at level `R`.
func kid(p: Dictionary, side: String, c: Dictionary, R: int) -> void:
	ex(c, R, c["k"] == "paren" and need_gd(p, side, c["e"]))


## A message's receiver: self written (self) - GDScript's self.f - a bare self is the implicit one (f()).
func recv_out(p: Dictionary, r: Dictionary, R: int) -> void:
	if r["k"] == "name" and r["v"] == "self":
		breaks(r.get("pre"))
		w("(self)")
		return
	kid(p, "recv", r, R)


## `e` where Pharo needs level `R` (brackets when it's looser); `gq`: GDScript needs the brackets of a paren here.
func ex(e: Dictionary, R := 1, gq := false) -> void:
	if e["k"] == "paren":
		breaks(e.get("pre"))
		var inner: Dictionary = e["e"]
		var need := plevel(inner) < R and not e.has("cpre")
		w("(")
		if need and not gq:
			w("(")   # (GDScript's own brackets round what Pharo brackets anyway: doubled)
			ex(inner, 1)
			w(")")
		else:
			ex(inner, 1)
		breaks(e.get("cpre"))
		w(")")
		return
	breaks(e.get("pre"))
	if plevel(e) < R:
		w("(")
		ex_inner(e)
		w(")")
	else:
		ex_inner(e)


func ex_inner(e: Dictionary) -> void:
	var k: String = e["k"]
	match k:
		"name":
			var v: String = e["v"]
			w("nil" if v == "null" else v)
		"num":
			w(num(str(e["v"])))
		"str":
			string(e)
		"node":
			var v2: String = e["v"]
			w("(self " + ("childNode: " if v2.begins_with("$") else "uniqueNode: ") + quote(v2.substr(1)) + ")")
		"un":
			var op: String = e["op"]
			if neg_lit(e):
				w("-" + num(str(e["e"]["v"])))
				return
			if not UNSEL.has(op):
				bad(op)
			kid(e, "e", e["e"], 3)
			w(" " + str(UNSEL.get(op, op)))
		"bin":
			binary(e)
		"tern":
			kid(e, "c", e["c"], 2)
			breaks(e.get("ipre"))
			w(" ifTrue: [")
			kid(e, "a", e["a"], 1)
			w("]")
			breaks(e.get("epre"))
			w(" ifFalse: [")
			kid(e, "b", e["b"], 1)
			w("]")
		"field":
			if forced_field(e):
				w("(")
				recv_out(e, e["e"], 2)
				w(" instVarNamed: #" + str(e["n"]) + ")")
			else:
				recv_out(e, e["e"], 3)
				w(" " + str(e["n"]))
		"sub":
			kid(e, "recv", e["e"], 2)
			w(" at: ")
			ex(e["i"], 2)
		"call":
			send(e)
		"arr":
			w("{")
			var items: Array = e["items"]
			for j in items.size():
				if j > 0:
					w(". ")
				ex(items[j], 1)
			breaks(e.get("cpre"))
			w("}")
		"dict":
			w("{")
			var items2: Array = e["items"]
			for j in items2.size():
				var kv: Array = items2[j]
				if j > 0:
					w(". ")
				if kv[2] != ":":
					bad("dict")
				ex(kv[0], 2)
				w(" -> ")
				ex(kv[1], 3)
			breaks(e.get("cpre"))
			w("} asDictionary")
		"lambda":
			lam(e)
		_:
			bad(k)


func binary(e: Dictionary) -> void:
	var op: String = e["op"]
	var l: Dictionary = e["l"]
	var r: Dictionary = e["r"]
	if not KWBIN.has(op):
		kid(e, "l", l, 2)
		breaks(e.get("opre"))
		w(" " + str(OPS[op]) + " ")
		kid(e, "r", r, 3)
		return
	var s: String = KWBIN[op]
	match s:
		"and", "or":
			kid(e, "l", l, 2)
			breaks(e.get("opre"))
			w(" " + s + ": [")
			kid(e, "r", r, 1)
			w("]")
		"includes", "excludes":
			kid(e, "r", r, 2)
			breaks(e.get("opre"))
			w(" " + s + ": ")
			kid(e, "l", l, 2)
		"isKindOf", "isNotKindOf", "as":
			kid(e, "l", l, 2)
			breaks(e.get("opre"))
			w(" " + s + ": ")
			var t: String = r["v"] if r["k"] == "name" else ""
			if not t.replace(".", "_").is_valid_identifier():
				bad("type")
			breaks(r.get("pre"))
			w(" ".join(t.split(".")))
		_:
			kid(e, "l", l, 2)
			breaks(e.get("opre"))
			w(" " + s + ": ")
			kid(e, "r", r, 2)


func num(v: String) -> String:
	if v.begins_with("0x") or v.begins_with("0X"):
		return "16r" + v.substr(2)
	if v.begins_with("0b") or v.begins_with("0B"):
		return "2r" + v.substr(2)
	if v.begins_with(".") or v.ends_with("."):
		return "`" + v + "`"
	return v


func string(e: Dictionary) -> void:
	var p: String = e.get("p", "")
	var q: String = e.get("q", "\"")
	var v: String = e["v"]
	if p in ["r", "$"]:
		bad("string")
	var body := v.replace("\\\"", "\"") if q.contains("\"") else v.replace("\\'", "'")
	if p == "&":
		w(sym(body))
		return
	w(quote(body) + (" asNodePath" if p == "^" else ""))


func send(e: Dictionary) -> void:
	var recv: Variant = e["recv"]
	var n: String = e["n"]
	var args: Array = e["args"]
	if forced_call(e):
		w("(")
		if recv == null:
			w("self")
		else:
			recv_out(e, recv, 2)
		w(" perform: #" + n)
		for a: Dictionary in args:
			w(" with: ")
			ex(a, 2)
		breaks(e.get("cpre"))
		w(")")
		return
	if recv == null:
		if n in BUILTIN:
			w(n)
			n = "new"
		else:
			w("self")
	else:
		recv_out(e, recv, 3 if args.is_empty() else 2)
	if args.is_empty():
		w(" " + n)
		breaks(e.get("cpre"))
		return
	for j in args.size():
		w((" " + n + ": ") if j == 0 else " with: ")
		ex(args[j], 2)
	breaks(e.get("cpre"))


## [:a ":int" | "->int" a * 2] - a block: its last statement without a full stop gives the value (GDScript's return).
func lam(e: Dictionary) -> void:
	w("[")
	var ps: Array = e["params"]
	for p: Dictionary in ps:
		w(":" + str(p["n"]))
		if p["type"] != null:
			w(" \":" + str(p["type"]) + "\"")
		if p["op"] != "" or p.has("pre"):
			bad("param")
		w(" ")
	if not ps.is_empty():
		w("|")
	if e["ret"] != null:
		w((" " if not ps.is_empty() else "") + "\"->" + str(e["ret"]) + "\"" + (" |" if ps.is_empty() else ""))
	if e.has("hc"):
		line_comment(str(e["hc"]))
	var items: Array = e["body"]
	var last := -1
	for j in items.size():
		if not (items[j]["k"] in ["blank", "cmt"]):
			last = j
	for j in items.size():
		var s: Dictionary = items[j]
		if j == last and s["k"] == "ret" and s["e"] != null:
			line_start(s)
			var r: Dictionary = s["e"]
			if r["k"] == "tern":
				w("^")
			ex(r, 1)
			if s.has("tc"):
				line_comment(str(s["tc"]))
		else:
			stmt(s)
	_dot = -1
	w("]" if e.get("inline", true) and not ps.is_empty() else " ]")
