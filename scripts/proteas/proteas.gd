extends RefCounted
## Proteas: a Smalltalk for the game - each line of GDScript a line of Proteas and back (pt_out.gd has the mapping;
## the Archive's Proteas book teaches it). No class_name (load by path: const PROTEAS := preload(...)).
##   to_pt(gd_src) -> {text, raw: lines kept as GDScript, error}       a .gd shown in Proteas
##   to_gd(pt_src, code := false) -> {text, error, line}               Proteas compiled (code: statements, not a class)
##   save_gd(gd_old, pt_old, pt_new) -> {text, error, line}            an edited view back into its .gd - the lines
##                                                                      left as they were keep their GDScript as written
##   same_code(a, b) -> bool                                           two GDScripts the same token for token
##   compile_cpc(path) -> {gd_path, error, line}                       a .cpc (Proteas's own file) to the .gd beside it
## Every statement of to_pt is checked: its Proteas read back must give its GDScript again - when it doesn't, its lines
## stay GDScript (`...` lines) - so the view never changes what the code does.

const GD := preload("res://scripts/proteas/pt_gd.gd")
const OUT := preload("res://scripts/proteas/pt_out.gd")
const READ := preload("res://scripts/proteas/pt_read.gd")
const LEX := preload("res://scripts/proteas/pt_lex.gd")

## Proteas's own file type.
const EXT := "cpc"

## (tests: why statements were kept as GDScript - [{l0, pt, error, gd}])
static var why: Array = []
static var collect_why := false
static var _klass := "Script"


## The name methods are written under (Klass >> f): the script's class_name, else its file's name in CamelCase.
static func klass_of(items: Array, path := "") -> String:
	for it: Dictionary in items:
		if it["k"] == "classname":
			return str(it["n"])
	if path != "":
		var b := path.get_file().get_basename().to_pascal_case()
		if b.is_valid_identifier():
			return b
	return "Script"


static func to_pt(gd_src: String, path := "") -> Dictionary:
	var src := gd_src.replace("\r\n", "\n")
	var r: Dictionary = GD.parse(src)
	var lines := src.split("\n")
	var items: Array = r["items"]
	_klass = klass_of(items, path)
	_hoist(items)
	items = _verify(items, lines, "decl")
	var text: String = OUT.pt(items, src.ends_with("\n"), _klass)
	# the whole file once more (a statement checked alone may still differ among the others)
	var back := to_gd(text)
	if back["error"] != "" or not same_code(back["text"], src):
		var all_raw: Array = []
		var ls := src.split("\n")
		if src.ends_with("\n"):
			ls.remove_at(ls.size() - 1)
		for l in ls.size():
			all_raw.append({"k": "raw", "lines": [ls[l]], "ws": ""})
		var why_text := str(back["error"])
		if why_text == "":
			var a := src.split("\n")
			var b := str(back["text"]).split("\n")
			for l in mini(a.size(), b.size()):
				if not same_code(a[l], b[l]):
					why_text = "line %d: %s  /  %s" % [l + 1, a[l].strip_edges(), b[l].strip_edges()]
					break
			if why_text == "":
				why_text = "%d lines, %d back" % [a.size(), b.size()]
		return {"text": OUT.pt(all_raw, src.ends_with("\n"), _klass), "raw": ls.size(), "error": "kept as GDScript: " + why_text}
	return {"text": text, "raw": _count_raw(items), "error": ""}


static func to_gd(pt_src: String, code := false) -> Dictionary:
	var r: Dictionary = READ.parse(pt_src, code)
	if r["error"] != "":
		return {"text": "", "error": r["error"], "line": r["line"]}
	return {"text": OUT.gd(r["items"], pt_src.ends_with("\n")), "error": "", "line": -1}


static func _count_raw(items: Array) -> int:
	var n := 0
	for it: Dictionary in items:
		if it["k"] == "raw":
			n += (it["lines"] as Array).size()
		for b in _bodies(it):
			n += _count_raw(b)
	return n


## Blank and comment lines that end a block moved out after it (the same lines, in the same order - GDScript can't
## tell): Proteas closes a block after its last line of code.
static func _hoist(items: Array) -> void:
	var j := 0
	while j < items.size():
		var it: Dictionary = items[j]
		for b: Array in _bodies(it):
			_hoist(b)
		var last: Variant = _last_body(it)
		var moved: Array = []
		if last is Array:
			while (last as Array).size() > 1 and (last as Array)[-1]["k"] in ["blank", "cmt"]:
				moved.push_front((last as Array).pop_back())
		for m in moved.size():
			items.insert(j + 1 + m, moved[m])
		if not moved.is_empty() and it.has("l1"):
			it["l1"] = int(it["l1"]) - moved.size()
		j += 1


## The body printed last in a statement (the one Proteas's closing bracket ends) - null: none.
static func _last_body(it: Dictionary) -> Variant:
	match it["k"]:
		"func", "class", "while", "for", "var", "acc":
			return it["body"] if it.has("body") and not it.get("inline", false) else null
		"if":
			var last: Dictionary = it["else"] if it["else"] != null else it["branches"][-1]
			return last["body"] if not last.get("inline", false) else null
		"match":
			if (it["branches"] as Array).is_empty():
				return null
			var lb: Dictionary = it["branches"][-1]
			return lb["body"] if not lb.get("inline", false) else null
	return null


## The statement lists inside a statement (a function's, a class's, each branch's).
static func _bodies(it: Dictionary) -> Array:
	var out: Array = []
	match it["k"]:
		"func", "class", "while", "for", "var", "acc":
			if it.has("body") and not it.get("inline", false):
				out.append(it["body"])
		"if":
			for b: Dictionary in it["branches"]:
				if not b.get("inline", false):
					out.append(b["body"])
			if it["else"] != null and not it["else"].get("inline", false):
				out.append(it["else"]["body"])
		"match":
			for b2: Dictionary in it["branches"]:
				if not b2.get("inline", false):
					out.append(b2["body"])
	return out


## Each statement (with those after it on its line) checked: Proteas -> GDScript gives its own lines again. Failing:
## its blocks' statements checked one by one, and if it still fails - its lines kept as GDScript.
static func _verify(items: Array, lines: PackedStringArray, ctx: String) -> Array:
	var out: Array = []
	var j := 0
	while j < items.size():
		var it: Dictionary = items[j]
		if it["k"] in ["blank", "cmt", "raw"] or not it.has("l0"):
			out.append(it)
			j += 1
			continue
		var group: Array = [it]
		var k := j + 1
		while k < items.size() and (items[k] as Dictionary).get("same", false) and items[k]["k"] != "raw":
			group.append(items[k])
			k += 1
		if not _ok(group, lines, ctx):
			var fixed := false
			if group.size() == 1:
				var inner_ctx := "decl" if it["k"] == "class" else ("acc" if it["k"] == "var" else "code")
				var bs := _bodies(it)
				if not bs.is_empty():
					for b: Array in bs:
						var nb := _verify(b, lines, inner_ctx)
						b.clear()
						b.append_array(nb)
					fixed = _ok(group, lines, ctx)
			if not fixed:
				var ls: Array = []
				for l in range(int(it["l0"]), mini(int(it["l1"]) + 1, lines.size())):
					ls.append(lines[l])
				group = [{"k": "raw", "lines": ls, "ws": it.get("ws", ""), "l0": it["l0"], "l1": it["l1"]}]
		out.append_array(group)
		j = k
	return out


static func _ok(group: Array, lines: PackedStringArray, ctx: String) -> bool:
	var pt_text: String = OUT.pt(group, false, _klass)
	var r: Dictionary = READ.parse(pt_text, ctx == "code")
	var it: Dictionary = group[0]
	if r["error"] != "":
		if collect_why:
			why.append({"l0": it["l0"], "pt": pt_text, "error": r["error"], "gd": ""})
		return false
	var back: String = OUT.gd(r["items"], false)
	var src := "\n".join(lines.slice(int(it["l0"]), int(group[-1].get("l1", it["l1"])) + 1))
	var ok := same_code(back, src)
	if not ok and collect_why:
		why.append({"l0": it["l0"], "pt": pt_text, "error": "differs", "gd": back, "src": src})
	return ok


## Two GDScripts the same token for token - comments, line breaks and indentation included; spaces inside a line and
## the quotes a string is written with don't count.
static func same_code(a: String, b: String) -> bool:
	var ka := _keys(_compound(LEX.gd(a)))
	var kb := _keys(_compound(LEX.gd(b)))
	return ka == kb


## x = x op e written x op= e (the same code: Proteas has one way, x := x op e) - where nothing in e binds looser than op.
static func _compound(toks: Array) -> Array:
	var BIN: Dictionary = OUT.PH.BIN
	var out: Array = []
	var j := 0
	while j < toks.size():
		var t: Dictionary = toks[j]
		out.append(t)
		j += 1
		if not (t["t"] == "nl" or (t["t"] == "op" and t["v"] == ";")):
			continue
		# the target: names, dots, [...] - up to an = at this line's start
		var k := j
		var d := 0
		while k < toks.size():
			var u: Dictionary = toks[k]
			if u["t"] == "op" and u["v"] in ["[", "("]:
				d += 1
			elif u["t"] == "op" and u["v"] in ["]", ")"]:
				d -= 1
			elif d == 0 and not (u["t"] in ["n", "str", "num"] or (u["t"] == "op" and u["v"] == ".")):
				break
			if u["t"] == "nl" or (u["t"] == "n" and u["v"] in ["var", "const", "if", "for", "while", "return", "func", "match", "elif", "else"]):
				k = -1
				break
			k += 1
		if k <= j or k >= toks.size() or not (toks[k]["t"] == "op" and toks[k]["v"] == "="):
			continue
		var n := k - j
		if k + 1 + n >= toks.size():
			continue
		var same := true
		for q in n:
			var a2: Dictionary = toks[j + q]
			var b2: Dictionary = toks[k + 1 + q]
			if a2["t"] != b2["t"] or str(a2["v"]) != str(b2["v"]):
				same = false
				break
		var op_t: Dictionary = toks[k + 1 + n]
		if not same or op_t["t"] != "op" or not (op_t["v"] in ["+", "-", "*", "/", "%", "**", "&", "|", "^", "<<", ">>"]):
			continue
		var P: int = BIN[op_t["v"]]
		var r := k + 2 + n
		var d2 := 0
		var ok := true
		while r < toks.size():
			var u2: Dictionary = toks[r]
			if u2["t"] == "eof" or (u2["t"] == "nl" and d2 == 0 and not u2["bs"]) or (d2 == 0 and u2["t"] == "op" and u2["v"] == ";"):
				break
			if u2["t"] == "op" and u2["v"] in ["(", "[", "{"]:
				d2 += 1
			elif u2["t"] == "op" and u2["v"] in [")", "]", "}"]:
				d2 -= 1
			elif d2 == 0:
				var o := str(u2["v"])
				if u2["t"] == "n" and o == "not" and r + 1 < toks.size() and toks[r + 1]["t"] == "n" and toks[r + 1]["v"] == "in":
					o = "not in"
				if (u2["t"] == "op" or (u2["t"] == "n" and o in ["and", "or", "in", "not in", "is"])) and BIN.has(o) \
						and int(BIN[o]) <= P and not (o == "-" and r > 0 and not LEX._closes(toks[r - 1])):
					ok = false
				if u2["t"] == "n" and o == "if":
					ok = false
			r += 1
		if not ok:
			continue
		for q in n:
			out.append(toks[j + q])
		out.append({"t": "op", "v": str(op_t["v"]) + "=", "l": op_t["l"], "sp": true})
		j = k + 2 + n
	return out


static func _keys(toks: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for j in toks.size():
		var t: Dictionary = toks[j]
		match t["t"]:
			"nl":
				out.append("nl|" + str(t["ws"]) + ("\\" if t["bs"] else ""))
			"cm":
				out.append("cm|" + str(t["v"]).rstrip(" \t"))
			"str":
				var v: String = t["v"]
				var q: String = t["q"]
				v = v.replace("\\\"", "\"") if q.contains("\"") else v.replace("\\'", "'")
				out.append("str|" + str(t["p"]) + "|" + v)
			"eof":
				pass
			"op":
				var o: String = t["v"]
				# (the same code: && and, || or, ! not; a comma before a closing bracket, a ; ending a line)
				if o == "," or o == ";":
					var k := j + 1
					while k < toks.size() and (toks[k]["t"] == "cm" or (toks[k]["t"] == "nl" and o == ",")):
						k += 1
					var nx: Dictionary = toks[mini(k, toks.size() - 1)]
					if o == "," and nx["t"] == "op" and nx["v"] in [")", "]", "}"]:
						continue
					if o == ";" and (nx["t"] in ["nl", "eof", "cm"] or toks[j + 1]["t"] in ["nl", "eof", "cm"]):
						continue
				out.append({"&&": "n|and", "||": "n|or", "!": "n|not"}.get(o, "op|" + o))
			_:
				out.append(str(t["t"]) + "|" + str(t["v"]))
	# (a file's trailing line breaks don't count)
	while out.size() > 0 and out[-1].begins_with("nl|"):
		out.remove_at(out.size() - 1)
	return out


## An edited Proteas view back into its .gd: the lines that didn't change keep their GDScript as it was written
## (its spacing, its quotes); the changed statements are compiled. Line counts may change (lines added / removed).
static func save_gd(gd_old: String, pt_old: String, pt_new: String) -> Dictionary:
	var r := to_gd(pt_new)
	if r["error"] != "":
		return r
	var compiled: PackedStringArray = (r["text"] as String).split("\n")
	var newl := pt_new.split("\n")
	var oldl := pt_old.split("\n")
	var gdl := gd_old.replace("\r\n", "\n").split("\n")
	if compiled.size() != newl.size() or oldl.size() != gdl.size():
		return r   # (not line for line - the compiled text as it is)
	# lines of the new view equal to the old view's at the matching place keep the old GDScript line
	var m := _match_lines(oldl, newl)
	var out := PackedStringArray()
	for n in newl.size():
		var o: int = m[n]
		if o >= 0 and same_code(gdl[o], compiled[n]):
			out.append(gdl[o])
		else:
			out.append(compiled[n])
	return {"text": "\n".join(out), "error": "", "line": -1}


## For each line of `b` the line of `a` it's the same as (a longest common subsequence), -1 none.
static func _match_lines(a: PackedStringArray, b: PackedStringArray) -> PackedInt32Array:
	var res := PackedInt32Array()
	res.resize(b.size())
	res.fill(-1)
	# the same lines at the start and the end, then an LCS of what's between (small: an edit)
	var s := 0
	while s < a.size() and s < b.size() and a[s] == b[s]:
		res[s] = s
		s += 1
	var ea := a.size() - 1
	var eb := b.size() - 1
	while ea >= s and eb >= s and a[ea] == b[eb]:
		res[eb] = ea
		ea -= 1
		eb -= 1
	var na := ea - s + 1
	var nb := eb - s + 1
	if na <= 0 or nb <= 0 or na * nb > 4000000:
		return res
	var dp: Array = []
	for x in na + 1:
		var row := PackedInt32Array()
		row.resize(nb + 1)
		dp.append(row)
	for x in range(na - 1, -1, -1):
		for y in range(nb - 1, -1, -1):
			if a[s + x] == b[s + y]:
				dp[x][y] = dp[x + 1][y + 1] + 1
			else:
				dp[x][y] = maxi(dp[x + 1][y], dp[x][y + 1])
	var x2 := 0
	var y2 := 0
	while x2 < na and y2 < nb:
		if a[s + x2] == b[s + y2]:
			res[s + y2] = s + x2
			x2 += 1
			y2 += 1
		elif dp[x2 + 1][y2] >= dp[x2][y2 + 1]:
			x2 += 1
		else:
			y2 += 1
	return res


## A .cpc compiled to the .gd beside it (the game runs that one). The .gd says where it came from.
static func compile_cpc(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"gd_path": "", "error": "can't read " + path, "line": -1}
	var src := f.get_as_text()
	f.close()
	var r := to_gd(src)
	var gd_path := path.get_basename() + ".gd"
	if r["error"] != "":
		return {"gd_path": gd_path, "error": r["error"], "line": r["line"]}
	var g := FileAccess.open(gd_path, FileAccess.WRITE)
	if g == null:
		return {"gd_path": gd_path, "error": "can't write " + gd_path, "line": -1}
	g.store_string(r["text"])
	g.close()
	return {"gd_path": gd_path, "error": "", "line": -1}
