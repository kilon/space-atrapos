class_name CyCode
extends RefCounted
## Cyclops's reading of GDScript - text only, the code never run: a statement's tokens (tokens()), a file's
## statements (statements(): each logical line - continuation lines joined - with the "##" doc and the "#"
## notes just above it, its trailing comment) and an expression's tree (parse()). Every token and tree node
## keeps where it is in its statement's text (`at`; a node's a0..a1), so the overlay can point at it.
##   var sts := CyCode.statements(src)         # [{line, end, indent, lead, text, doc, notes, tail}]
##   var toks := CyCode.tokens(sts[3]["text"])  # [{k, s, at}]  k: id kw num str sname npath node anno op p comment
##   var tree := CyCode.parse(toks)              # {k: bin / un / call / attr / index / name / num / ...}

const KEYWORDS := ["if", "elif", "else", "for", "while", "match", "when", "break", "continue", "pass", "return", "class", "class_name",
	"extends", "is", "in", "as", "self", "super", "signal", "func", "static", "const", "enum", "var", "breakpoint", "preload", "await",
	"yield", "assert", "void", "not", "and", "or", "true", "false", "null"]
## Operators, longest first (the rest are one character).
const OPS := ["**=", "<<=", ">>=", "**", "<<", ">>", "==", "!=", "<=", ">=", "&&", "||", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=",
	":=", "->", ".."]
const PUNCT := ["(", ")", "[", "]", "{", "}", ",", ":", ";", "."]
const ASSIGN_OPS := ["=", "+=", "-=", "*=", "/=", "%=", "**=", "&=", "|=", "^=", "<<=", ">>="]


static func _alpha(ch: String) -> bool:
	return ch == "_" or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or ch.unicode_at(0) > 127


static func _digit(ch: String) -> bool:
	return ch >= "0" and ch <= "9"


static func _alnum(ch: String) -> bool:
	return _alpha(ch) or _digit(ch)


## A value comes next (a "%" there is a unique node's name, not the remainder).
static func _value_next(out: Array) -> bool:
	if out.is_empty():
		return true
	var l: Dictionary = out[-1]
	if l["k"] == "p":
		return not str(l["s"]) in [")", "]", "}"]
	if l["k"] == "op":
		return true
	return l["k"] == "kw" and not str(l["s"]) in ["true", "false", "null", "self", "super"]


## The tokens of `text` (a statement, its lines joined by "\n"): [{k, s, at}] - `at` the offset in `text`.
static func tokens(text: String) -> Array:
	var out: Array = []
	var i := 0
	var n := text.length()
	while i < n:
		var ch := text[i]
		if ch == " " or ch == "\t" or ch == "\n" or ch == "\r":
			i += 1
			continue
		if ch == "\\" and i + 1 < n and (text[i + 1] == "\n" or text[i + 1] == "\r"):
			i += 2
			continue
		if ch == "#":
			var e := text.find("\n", i)
			if e < 0:
				e = n
			out.append({"k": "comment", "s": text.substr(i, e - i), "at": i})
			i = e
			continue
		var pre := ""
		if (ch == "&" or ch == "^" or ch == "r") and i + 1 < n and (text[i + 1] == "\"" or text[i + 1] == "'") and _value_next(out):
			pre = ch
		if ch == "\"" or ch == "'" or pre != "":
			var j := i + pre.length()
			var q := text[j]
			var close := q + q + q if text.substr(j, 3) == q + q + q else q
			j += close.length()
			while j < n:
				if text[j] == "\\" and pre != "r":
					j += 2
					continue
				if text.substr(j, close.length()) == close:
					j += close.length()
					break
				j += 1
			j = mini(j, n)
			out.append({"k": "sname" if pre == "&" else ("npath" if pre == "^" else "str"), "s": text.substr(i, j - i), "at": i})
			i = j
			continue
		if _digit(ch) or (ch == "." and i + 1 < n and _digit(text[i + 1]) and _value_next(out)):
			var j := i
			if ch == "0" and i + 1 < n and text[i + 1] in "xXbB":
				j += 2
				while j < n and _alnum(text[j]):
					j += 1
			else:
				while j < n and (_digit(text[j]) or text[j] == "_"):
					j += 1
				if j < n and text[j] == "." and not (j + 1 < n and text[j + 1] == "."):
					j += 1
					while j < n and (_digit(text[j]) or text[j] == "_"):
						j += 1
				if j < n and text[j] in "eE":
					var k := j + 1
					if k < n and text[k] in "+-":
						k += 1
					if k < n and _digit(text[k]):
						j = k
						while j < n and _digit(text[j]):
							j += 1
			out.append({"k": "num", "s": text.substr(i, j - i), "at": i})
			i = j
			continue
		if _alpha(ch):
			var j := i
			while j < n and _alnum(text[j]):
				j += 1
			var w := text.substr(i, j - i)
			out.append({"k": "kw" if w in KEYWORDS else "id", "s": w, "at": i})
			i = j
			continue
		if ch == "@":
			var j := i + 1
			while j < n and _alnum(text[j]):
				j += 1
			out.append({"k": "anno", "s": text.substr(i, j - i), "at": i})
			i = j
			continue
		if ch == "$" or (ch == "%" and _value_next(out) and i + 1 < n and (_alpha(text[i + 1]) or text[i + 1] == "\"")):
			var j := i + 1
			if j < n and (text[j] == "\"" or text[j] == "'"):
				var q := text[j]
				j += 1
				while j < n and text[j] != q:
					j += 1
				j = mini(j + 1, n)
			else:
				while j < n and (_alnum(text[j]) or text[j] == "/"):
					j += 1
			out.append({"k": "node", "s": text.substr(i, j - i), "at": i})
			i = j
			continue
		var op := ""
		for o in OPS:
			if text.substr(i, o.length()) == o:
				op = o
				break
		if op == "":
			op = ch
		out.append({"k": "p" if op in PUNCT else "op", "s": op, "at": i})
		i += op.length()
	return out


## The "##" lines right under the file's first lines (class_name, extends, @tool...): what the file is for.
## [text, the first line's index (0-based), the last's] - ["", -1, -1] none.
static func file_doc(src: String) -> Array:
	var lines := src.split("\n")
	var got: Array = []
	var first := -1
	var last := -1
	for i in lines.size():
		var t: String = lines[i].strip_edges()
		if first < 0 and (t.begins_with("class_name") or t.begins_with("extends") or (t.begins_with("@") and not t.begins_with("@export") and not t.begins_with("@onready"))):
			continue
		if t.begins_with("##"):
			if first < 0:
				first = i
			got.append(t.substr(2).strip_edges())
			last = i
			continue
		break
	return ["\n".join(got), first, last]


## Each statement of `src` (blank lines and comment lines aren't): [{line, end (1-based, its last line), indent
## (levels), lead (the first line's indent as written), text (its lines; the first without `lead`), doc (the "##"
## lines just above it, "\n"-joined), notes (the "#" lines just above it), tail (its trailing comment, "")}].
static func statements(src: String) -> Array:
	var lines := src.split("\n")
	var fd := file_doc(src)
	var out: Array = []
	var depth := 0
	var in_str := ""
	var cont := false
	var cur := {}
	var doc: Array = []
	var notes: Array = []
	for i in lines.size():
		var s: String = lines[i]
		var starts := depth == 0 and in_str == "" and not cont
		if starts:
			var t := s.strip_edges()
			if i >= int(fd[1]) and i <= int(fd[2]):
				continue   # (the file's own doc: the lesson's first step)
			if t == "":
				doc = []
				notes = []
				cur = {}
				continue
			if t.begins_with("##"):
				doc.append(t.substr(2).strip_edges())
				cur = {}
				continue
			if t.begins_with("#"):
				notes.append(t.substr(1).strip_edges())
				cur = {}
				continue
		# (where strings and brackets stand at the line's end; its comment, if any)
		var j := 0
		var n := s.length()
		var tail := ""
		while j < n:
			var ch := s[j]
			if in_str != "":
				if ch == "\\" and in_str.length() == 1:
					j += 2
					continue
				if s.substr(j, in_str.length()) == in_str:
					j += in_str.length()
					in_str = ""
					continue
				j += 1
				continue
			if ch == "#":
				tail = s.substr(j + 1).strip_edges()
				break
			if ch == "\"" or ch == "'":
				in_str = ch + ch + ch if s.substr(j, 3) == ch + ch + ch else ch
				j += in_str.length()
				continue
			if ch in "([{":
				depth += 1
			elif ch in ")]}":
				depth = maxi(depth - 1, 0)
			j += 1
		# (a "..." string may run on over lines - GDScript allows it: still in it, the statement goes on)
		var code_part := s.substr(0, j).strip_edges(false, true) if tail != "" else s.strip_edges(false, true)
		cont = code_part.ends_with("\\")
		if starts:
			var ws := s.length() - s.lstrip(" \t").length()
			var lead := s.substr(0, ws)
			cur = {"line": i + 1, "end": i + 1, "indent": lead.count("\t") + lead.count(" ") / 4, "lead": lead, "text": s.substr(ws),
				"doc": "\n".join(doc), "notes": notes, "tail": tail}
			doc = []
			notes = []
			out.append(cur)
		elif not cur.is_empty():
			cur["end"] = i + 1
			cur["text"] = str(cur["text"]) + "\n" + s
			if tail != "" and str(cur["tail"]) == "":
				cur["tail"] = tail
	return out


## (line, column) of offset `at` in a statement's text: [line (1-based), column (characters)].
static func line_col(st: Dictionary, at: int) -> Array:
	var text := str(st["text"])
	var before := text.substr(0, clampi(at, 0, text.length()))
	var nl := before.count("\n")
	if nl == 0:
		return [int(st["line"]), str(st["lead"]).length() + at]
	return [int(st["line"]) + nl, at - before.rfind("\n") - 1]


## The tokens without comments.
static func code_tokens(toks: Array) -> Array:
	return toks.filter(func(t): return t["k"] != "comment")


## A statement's code tokens (comments out), worked out once and kept on it ("ct") - a lesson reads each
## statement's tokens several times over (names, hashes, flows, calls).
static func st_tokens(st: Dictionary) -> Array:
	if not st.has("ct"):
		st["ct"] = code_tokens(tokens(str(st["text"])))
	return st["ct"]


## `text` from offset a0 to a1, on one line (runs of spaces, tabs and newlines made one space).
static func span(text: String, a0: int, a1: int) -> String:
	var s := text.substr(a0, maxi(a1 - a0, 0))
	var re := RegEx.new()
	re.compile("\\s+")
	return re.sub(s, " ", true).strip_edges()


## The tree of the expression `toks` (comments dropped) - {} if it's none. A node: {k, a0, a1, ...} -
## name/num/str/bool/null/node {s}; group {a}; un {op, a}; bin {op, a, b}; tern {a (if true), c (the test), b};
## call {f, args}; attr {a, s}; index {a, i}; array {items}; dict {items: [[key, value]]}; is / as {a, type, neg};
## await {a}; lambda {}.  `rest` (set on the tree): the token index where the expression ended.
static func parse(toks: Array) -> Dictionary:
	var p := Parser.new()
	p.t = code_tokens(toks)
	var e := p.expr(0)
	if not e.is_empty():
		e["rest"] = p.i
	return e


class Parser:
	var t: Array = []
	var i := 0
	const BIN := {"or": 2, "||": 2, "and": 3, "&&": 3, "in": 5, "not in": 5, "==": 5, "!=": 5, "<": 5, ">": 5, "<=": 5, ">=": 5, "is": 5,
		"|": 6, "^": 7, "&": 8, "<<": 9, ">>": 9, "+": 10, "-": 10, "*": 11, "/": 11, "%": 11, "**": 13, "as": 14}

	func peek(o := 0) -> Dictionary:
		return t[i + o] if i + o < t.size() else {}

	func is_s(s: String, o := 0) -> bool:
		var x := peek(o)
		return not x.is_empty() and str(x["s"]) == s and not str(x["k"]) in ["str", "sname", "npath", "comment"]

	func take() -> Dictionary:
		var x := peek()
		i += 1
		return x

	func _end_of(k: int) -> int:
		var x: Dictionary = t[clampi(k, 0, t.size() - 1)]
		return int(x["at"]) + str(x["s"]).length()

	func _span(n: Dictionary, t0: int) -> Dictionary:
		if t.is_empty():
			return n
		n["a0"] = int(t[clampi(t0, 0, t.size() - 1)]["at"])
		n["a1"] = _end_of(i - 1)
		return n

	func expr(minp: int) -> Dictionary:
		var t0 := i
		var left := unary()
		if left.is_empty():
			return {}
		while true:
			var x := peek()
			if x.is_empty() or not str(x["k"]) in ["op", "kw"]:
				break
			var s := str(x["s"])
			if s == "if" and minp <= 1:
				var save := i
				take()
				var c := expr(2)
				if c.is_empty() or not is_s("else"):
					i = save
					break
				take()
				var other := expr(1)
				if other.is_empty():
					i = save
					break
				left = _span({"k": "tern", "a": left, "c": c, "b": other}, t0)
				continue
			var op := s
			if s == "not" and is_s("in", 1):
				op = "not in"
			if not BIN.has(op):
				break
			var pr: int = BIN[op]
			if pr < minp:
				break
			take()
			if op == "not in":
				take()
			if op == "as" or op == "is":
				var neg := false
				if op == "is" and is_s("not"):
					take()
					neg = true
				var ty := ""
				while not peek().is_empty() and (str(peek()["k"]) in ["id", "kw"] or is_s(".")):
					ty += str(take()["s"])
					if is_s("["):   # (Array[int])
						var d := 0
						while not peek().is_empty():
							var y := take()
							ty += str(y["s"])
							if str(y["s"]) == "[":
								d += 1
							elif str(y["s"]) == "]":
								d -= 1
								if d == 0:
									break
					if not is_s("."):
						break
				left = _span({"k": op, "a": left, "type": ty, "neg": neg}, t0)
				continue
			var right := expr(pr + (0 if op == "**" else 1))
			if right.is_empty():
				return left
			left = _span({"k": "bin", "op": op, "a": left, "b": right}, t0)
		return left

	func unary() -> Dictionary:
		var x := peek()
		if x.is_empty():
			return {}
		var t0 := i
		var s := str(x["s"])
		if (str(x["k"]) == "op" and s in ["-", "+", "~", "!"]) or (str(x["k"]) == "kw" and s == "not"):
			take()
			var a := expr(4 if s in ["not", "!"] else 12)
			if a.is_empty():
				return {}
			return _span({"k": "un", "op": s, "a": a}, t0)
		if str(x["k"]) == "kw" and s == "await":
			take()
			var a := unary()
			if a.is_empty():
				return {}
			return _span({"k": "await", "a": a}, t0)
		return postfix(primary(), t0)

	func primary() -> Dictionary:
		var t0 := i
		var x := take()
		if x.is_empty():
			return {}
		var s := str(x["s"])
		match str(x["k"]):
			"num":
				return _span({"k": "num", "s": s}, t0)
			"str", "sname", "npath":
				return _span({"k": "str", "s": s}, t0)
			"node":
				return _span({"k": "node", "s": s}, t0)
			"id":
				return _span({"k": "name", "s": s}, t0)
			"kw":
				match s:
					"true", "false":
						return _span({"k": "bool", "s": s}, t0)
					"null":
						return _span({"k": "null", "s": s}, t0)
					"self", "super", "preload", "assert", "void":
						return _span({"k": "name", "s": s}, t0)
					"func":
						return _lambda(t0)
			"p":
				match s:
					"(":
						var e := expr(0)
						if e.is_empty() or not is_s(")"):
							return {}
						take()
						return _span({"k": "group", "a": e}, t0)
					"[":
						var items = _list("]")
						if items == null:
							return {}
						return _span({"k": "array", "items": items}, t0)
					"{":
						var items: Array = []
						while not is_s("}"):
							if peek().is_empty():
								return {}
							var key: Dictionary
							if str(peek()["k"]) == "id" and is_s("=", 1):   # (Lua style: {name = value})
								var kt := take()
								key = {"k": "str", "s": "\"%s\"" % str(kt["s"]), "a0": int(kt["at"]), "a1": int(kt["at"]) + str(kt["s"]).length()}
								take()
							else:
								key = expr(0)
								if key.is_empty() or not is_s(":"):
									return {}
								take()
							var val := expr(0)
							if val.is_empty():
								return {}
							items.append([key, val])
							if is_s(","):
								take()
							elif not is_s("}"):
								return {}
						take()
						return _span({"k": "dict", "items": items}, t0)
		return {}

	## Expressions up to `close` (taken), commas between (a trailing one allowed) - null: broken.
	func _list(close: String) -> Variant:
		var items: Array = []
		while not is_s(close):
			if peek().is_empty():
				return null
			var e := expr(0)
			if e.is_empty():
				return null
			items.append(e)
			if is_s(","):
				take()
			elif not is_s(close):
				return null
		take()
		return items

	func postfix(e: Dictionary, t0: int) -> Dictionary:
		while not e.is_empty():
			if is_s("("):
				take()
				var args = _list(")")
				if args == null:
					return e
				e = _span({"k": "call", "f": e, "args": args}, t0)
			elif is_s(".") and not peek(1).is_empty():
				take()
				var nm := take()
				e = _span({"k": "attr", "a": e, "s": str(nm["s"])}, t0)
			elif is_s("["):
				take()
				var ix := expr(0)
				if ix.is_empty() or not is_s("]"):
					return e
				take()
				e = _span({"k": "index", "a": e, "i": ix}, t0)
			else:
				break
		return e

	## A lambda: everything up to the bracket or comma that closes it.
	func _lambda(t0: int) -> Dictionary:
		var d := 0
		while i < t.size():
			var y: Dictionary = t[i]
			if str(y["k"]) == "p":
				var s := str(y["s"])
				if s in ["(", "[", "{"]:
					d += 1
				elif s in [")", "]", "}"]:
					if d == 0:
						break
					d -= 1
				elif s == "," and d == 0:
					break
			i += 1
		return _span({"k": "lambda"}, t0)
