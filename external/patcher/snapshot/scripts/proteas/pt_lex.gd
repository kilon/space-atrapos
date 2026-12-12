extends RefCounted
## Proteas's tokenizers: GDScript's (gd) and Proteas's own (pt). No class_name (loaded by path).
## A token: {t, v, l (0-based line), sp (whitespace before it on its line)} - t:
##   "n" a name / keyword, "num", "str" (+ q: the quote - " ' """ ''' - and p: a prefix - & ^ r $ or ""),
##   "node" ($Path / %Unique, v the whole text), "op", "cm" (a comment: v its text - gd after the #, pt inside the
##   quotes, unescaped), "nl" (a line's end: ws - the next line's leading whitespace, bs - a backslash continuation),
##   "kw" (pt: a keyword part `name:` - v the name), "sym" (pt: #name / #'text' - v the text), "esc" (pt: a line of
##   GDScript kept verbatim - v the line after the backtick), "eof".
## Both start with an "nl" whose ws is the first line's indentation - every line begins after an "nl".

const OPS3 := ["**=", "<<=", ">>=", "..."]
const OPS2 := ["**", "<<", ">>", "->", ":=", "==", "!=", "<=", ">=", "&&", "||", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", ".."]
const OPS1 := "+-*/%<>=!&|^~()[]{},:;.@?"


static func _ws_at(s: String, i: int) -> String:
	var j := i
	while j < s.length() and (s[j] == " " or s[j] == "\t"):
		j += 1
	return s.substr(i, j - i)


static func _is_name_start(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or c == "_" or c.unicode_at(0) > 127


static func _is_name_char(c: String) -> bool:
	return _is_name_start(c) or (c >= "0" and c <= "9")


static func _is_digit(c: String) -> bool:
	return c >= "0" and c <= "9"


## A number at `i` (decimal, 0x hex, 0b binary, _ separators, a fraction, an exponent) - its end.
static func _num_end(s: String, i: int) -> int:
	var n := s.length()
	var j := i
	if s[j] == "0" and j + 1 < n and (s[j + 1] == "x" or s[j + 1] == "X" or s[j + 1] == "b" or s[j + 1] == "B"):
		j += 2
		while j < n and (_is_name_char(s[j])):
			j += 1
		return j
	while j < n and (_is_digit(s[j]) or s[j] == "_"):
		j += 1
	if j < n and s[j] == "." and j + 1 < n and _is_digit(s[j + 1]):
		j += 1
		while j < n and (_is_digit(s[j]) or s[j] == "_"):
			j += 1
	elif j < n and s[j] == "." and (j + 1 >= n or not (_is_name_start(s[j + 1]) or s[j + 1] == ".")) and j > i and _is_digit(s[j - 1]):
		pass   # ("5." - left to the caller: gd reads it as a float, pt as 5 and a full stop)
	if j < n and (s[j] == "e" or s[j] == "E"):
		var k := j + 1
		if k < n and (s[k] == "+" or s[k] == "-"):
			k += 1
		if k < n and _is_digit(s[k]):
			j = k
			while j < n and (_is_digit(s[j]) or s[j] == "_"):
				j += 1
	return j


## A quoted string's end (past the closing quote) - `q` the quote (one or three characters); `bs`: backslash escapes;
## `dbl`: a doubled quote stands for one (pt's '...'). -1: never closed.
static func _str_end(s: String, i: int, q: String, bs: bool, dbl: bool) -> int:
	var n := s.length()
	var j := i
	while j < n:
		if bs and s[j] == "\\":
			j += 2
			continue
		if s.substr(j, q.length()) == q:
			if dbl and q.length() == 1 and j + 1 < n and s[j + 1] == q:
				j += 2
				continue
			return j + q.length()
		j += 1
	return -1


static func _tok(t: String, v: String, l: int, sp: bool) -> Dictionary:
	return {"t": t, "v": v, "l": l, "sp": sp}


## GDScript's tokens.
static func gd(src: String) -> Array:
	var out: Array = []
	var s := src.replace("\r\n", "\n")
	var n := s.length()
	var line := 0
	var ws0 := _ws_at(s, 0)
	out.append({"t": "nl", "v": "", "l": 0, "sp": false, "ws": ws0, "bs": false, "first": true})
	var i := ws0.length()
	var sp := false
	while i < n:
		var c := s[i]
		if c == " " or c == "\t":
			i += 1
			sp = true
			continue
		if c == "\n":
			var w := _ws_at(s, i + 1)
			out.append({"t": "nl", "v": "", "l": line, "sp": sp, "ws": w, "bs": false})
			line += 1
			i += 1 + w.length()
			sp = false
			continue
		if c == "\\" and i + 1 < n and s[i + 1] == "\n":
			var w2 := _ws_at(s, i + 2)
			out.append({"t": "nl", "v": "", "l": line, "sp": sp, "ws": w2, "bs": true})
			line += 1
			i += 2 + w2.length()
			sp = false
			continue
		if c == "#":
			var e := s.find("\n", i)
			if e < 0:
				e = n
			out.append(_tok("cm", s.substr(i + 1, e - i - 1), line, sp))
			i = e
			sp = false
			continue
		if _is_digit(c) or (c == "." and i + 1 < n and _is_digit(s[i + 1]) and not (out.size() > 0 and _closes(out[-1]) and not out[-1]["sp"] and not sp)):
			var e2 := _num_end(s, i) if c != "." else _num_end(s, i + 1)
			if c == "." :
				e2 = _num_end(s, i + 1)
			# a float written "5." - gd's
			if e2 < n and s[e2] == "." and (e2 + 1 >= n or not (_is_name_start(s[e2 + 1]) or s[e2 + 1] == "." or _is_digit(s[e2 + 1]))) and s.substr(i, e2 - i).is_valid_int():
				e2 += 1
			out.append(_tok("num", s.substr(i, e2 - i), line, sp))
			i = e2
			sp = false
			continue
		# strings, with their prefixes
		var pre := ""
		var qi := i
		if (c == "&" or c == "^" or c == "$") and i + 1 < n and (s[i + 1] == "\"" or s[i + 1] == "'"):
			pre = c
			qi = i + 1
		elif c == "r" and i + 1 < n and (s[i + 1] == "\"" or s[i + 1] == "'") and not (out.size() > 0 and out[-1]["t"] == "n" and not sp):
			pre = "r"
			qi = i + 1
		if pre != "" or c == "\"" or c == "'":
			var qc := s[qi]
			var q := qc
			if s.substr(qi, 3) == qc + qc + qc:
				q = qc + qc + qc
			var e3 := _str_end(s, qi + q.length(), q, pre != "r", false)
			if e3 < 0:
				e3 = n
			var raw := s.substr(qi + q.length(), e3 - q.length() - qi - q.length())
			out.append({"t": "str", "v": raw, "l": line, "sp": sp, "q": q, "p": pre})
			line += raw.count("\n")
			i = e3
			sp = false
			continue
		if _is_name_start(c):
			var j := i
			while j < n and _is_name_char(s[j]):
				j += 1
			out.append(_tok("n", s.substr(i, j - i), line, sp))
			i = j
			sp = false
			continue
		if c == "$" or (c == "%" and _prefix_pos(out) and i + 1 < n and (_is_name_start(s[i + 1]) or s[i + 1] == "\"")):
			var j2 := i + 1
			while j2 < n and (_is_name_char(s[j2]) or s[j2] == "/" or (c == "$" and (s[j2] == "%" or s[j2] == "." and j2 + 1 < n and (s[j2 + 1] == "." or s[j2 + 1] == "/")))):
				j2 += 1
			out.append(_tok("node", s.substr(i, j2 - i), line, sp))
			i = j2
			sp = false
			continue
		var op := ""
		for o in OPS3:
			if s.substr(i, 3) == o:
				op = o
				break
		if op == "":
			for o2 in OPS2:
				if s.substr(i, 2) == o2:
					op = o2
					break
		if op == "" and OPS1.contains(c):
			op = c
		if op == "":
			op = c   # (anything else: a token of its own - the parser refuses it)
		out.append(_tok("op", op, line, sp))
		i += op.length()
		sp = false
	out.append({"t": "eof", "v": "", "l": line, "sp": false})
	return out


## The last token ends an operand (a name, a number, a string, a closing bracket): a following % is the operator.
static func _closes(t: Dictionary) -> bool:
	return t["t"] in ["n", "num", "str", "node"] or (t["t"] == "op" and t["v"] in [")", "]", "}"])


static func _prefix_pos(out: Array) -> bool:
	if out.is_empty():
		return true
	var t: Dictionary = out[-1]
	if t["t"] == "n" and t["v"] in ["return", "and", "or", "not", "in", "if", "else", "await", "is", "as"]:
		return true
	return not _closes(t)


## Proteas's tokens.
static func pt(src: String) -> Array:
	var out: Array = []
	var s := src.replace("\r\n", "\n")
	var n := s.length()
	var line := 0
	var ws0 := _ws_at(s, 0)
	out.append({"t": "nl", "v": "", "l": 0, "sp": false, "ws": ws0, "bs": false, "first": true})
	var i := ws0.length()
	var sp := false
	while i < n:
		var c := s[i]
		if c == " " or c == "\t":
			i += 1
			sp = true
			continue
		if c == "\n":
			var w := _ws_at(s, i + 1)
			out.append({"t": "nl", "v": "", "l": line, "sp": sp, "ws": w, "bs": false})
			line += 1
			i += 1 + w.length()
			sp = false
			continue
		if c == "\\" and i + 1 < n and s[i + 1] == "\n":
			var w3 := _ws_at(s, i + 2)
			out.append({"t": "nl", "v": "", "l": line, "sp": sp, "ws": w3, "bs": true})
			line += 1
			i += 2 + w3.length()
			sp = false
			continue
		if c == "`":   # GDScript as it is: `...` (to the line's last backtick)
			var e0 := s.find("\n", i)
			if e0 < 0:
				e0 = n
			var last := s.rfind("`", e0 - 1)
			if last <= i:
				last = e0
			out.append(_tok("esc", s.substr(i + 1, last - i - 1), line, sp))
			i = mini(last + 1, e0)
			sp = false
			continue
		if c == "\"":
			var e := _str_end(s, i + 1, "\"", false, true)
			if e < 0:
				e = n + 1
			var txt := s.substr(i + 1, e - i - 2).replace("\"\"", "\"")
			out.append(_tok("cm", txt, line, sp))
			line += txt.count("\n")
			i = mini(e, n)
			sp = false
			continue
		if _is_digit(c):
			var e2 := _num_end(s, i)
			out.append(_tok("num", s.substr(i, e2 - i), line, sp))
			i = e2
			sp = false
			continue
		var pre := ""
		var qi := i
		if (c == "@" or c == "$" or c == "r" or c == "#" or c == "&" or c == "s") and i + 1 < n and s[i + 1] == "'" and not (c == "r" and out.size() > 0 and out[-1]["t"] == "n" and not sp):
			pre = c
			qi = i + 1
		if (pre == "r" or pre == "s") and out.size() > 0 and out[-1]["t"] == "n" and not sp:
			pre = ""
			qi = i
		if c == "t" and s.substr(i + 1, 3) == "'''" and not (out.size() > 0 and out[-1]["t"] == "n" and not sp):
			pre = "t"   # t'''...''': three quotes whatever follows them
			qi = i + 1
		if pre != "" or c == "'":
			var tri := s.substr(qi, 4) == "'''\n" or pre == "t"
			if pre == "t":
				pre = ""
			var q := "'''" if tri else "'"
			var e3 := _str_end(s, qi + q.length(), q, false, not tri)
			if e3 < 0:
				e3 = n
			var raw := s.substr(qi + q.length(), e3 - q.length() - qi - q.length())
			if pre == "#":
				out.append({"t": "sym", "v": raw.replace("''", "'"), "l": line, "sp": sp, "q": "'"})
			else:
				out.append({"t": "str", "v": raw, "l": line, "sp": sp, "q": q, "p": pre})
			line += raw.count("\n")
			i = e3
			sp = false
			continue
		if c == "#" and i + 1 < n and _is_name_start(s[i + 1]):
			var j0 := i + 1
			while j0 < n and _is_name_char(s[j0]):
				j0 += 1
			out.append({"t": "sym", "v": s.substr(i + 1, j0 - i - 1), "l": line, "sp": sp, "q": ""})
			i = j0
			sp = false
			continue
		if c == "#" and i + 1 < n and s[i + 1] == "{":
			out.append(_tok("op", "#{", line, sp))
			i += 2
			sp = false
			continue
		if _is_name_start(c):
			var j := i
			while j < n and _is_name_char(s[j]):
				j += 1
			var nm := s.substr(i, j - i)
			if j < n and s[j] == ":" and not (j + 1 < n and s[j + 1] == "="):
				out.append(_tok("kw", nm, line, sp))
				i = j + 1
			else:
				out.append(_tok("n", nm, line, sp))
				i = j
			sp = false
			continue
		if c == "$" or (c == "%" and _prefix_pos(out) and i + 1 < n and _is_name_start(s[i + 1])):
			var j2 := i + 1
			while j2 < n and (_is_name_char(s[j2]) or s[j2] == "/" or (c == "$" and (s[j2] == "%" or s[j2] == "." and j2 + 1 < n and (s[j2 + 1] == "." or s[j2 + 1] == "/")))):
				j2 += 1
			out.append(_tok("node", s.substr(i, j2 - i), line, sp))
			i = j2
			sp = false
			continue
		var op := ""
		for o in OPS3:
			if s.substr(i, 3) == o:
				op = o
				break
		if op == "":
			for o2 in OPS2:
				if s.substr(i, 2) == o2:
					op = o2
					break
		if op == "" and OPS1.contains(c):
			op = c
		if op == "":
			op = c
		out.append(_tok("op", op, line, sp))
		i += op.length()
		sp = false
	out.append({"t": "eof", "v": "", "l": line, "sp": false})
	return out
