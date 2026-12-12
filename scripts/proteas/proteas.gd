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


static func to_pt(gd_src: String) -> Dictionary:
	var src := gd_src.replace("\r\n", "\n")
	var r: Dictionary = GD.parse(src)
	var lines := src.split("\n")
	var items: Array = r["items"]
	_hoist(items)
	items = _verify(items, lines, "decl")
	var text: String = OUT.pt(items, src.ends_with("\n"))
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
		return {"text": OUT.pt(all_raw, src.ends_with("\n")), "raw": ls.size(), "error": "kept as GDScript: " + why_text}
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
	var pt_text: String = OUT.pt(group, false)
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
	var ka := _keys(LEX.gd(a))
	var kb := _keys(LEX.gd(b))
	return ka == kb


static func _keys(toks: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for t: Dictionary in toks:
		match t["t"]:
			"nl":
				out.append("nl|" + str(t["ws"]) + ("\\" if t["bs"] else ""))
			"cm":
				out.append("cm|" + str(t["v"]).rstrip(" \t"))
			"str":
				var v: String = t["v"]
				var q: String = t["q"]
				if q == "'":
					v = v.replace("\\'", "'")
				elif q == "\"":
					v = v.replace("\\\"", "\"")
				out.append("str|" + str(t["p"]) + ("3" if q.length() == 3 else "1") + "|" + v)
			"eof":
				pass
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
