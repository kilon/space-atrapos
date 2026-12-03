class_name CyLesson
extends RefCounted
## A GDScript file as Cyclops's lesson - in pages, a few to a block, not a line at a time: first the file's
## architecture (where it sits among the game's layers and what it's linked to; its own blocks and how they call
## each other; how to change it), then each block (CyBlocks: a function, an inner class, a run of constants...) in
## short pages - its role, how it runs, why it matters, how to change it - each with an interactive picture
## (CyGraphic). The words are the written notes (CyNotes) where there are some, else worked out from the code.
## Each page knows its block (`block`, `line`..`end`) and `block_end` (the next block's first page: Skip).
##   var L := CyLesson.make(path, src, index)    # L.steps (the pages), L.blocks, L.chapters

var path := ""
var src := ""
var cls_name := ""
var base := ""
var doc := ""
var index: GdIndex
var steps: Array = []
var chapters: Array = []          # [{title, step, kind}]
var consts := {}                  # name -> {line, value}
var vars := {}                    # name -> {line}
var funcs := {}                   # name -> {line, ret, doc, params}
var ms := 0.0                     # how long it took to make
var blocks: Array = []            # CyBlocks.split
var sts: Array = []               # the statements (CyCode.statements)
var notes := {}                   # CyNotes.of
var links: Array = []             # a block's {calls, callers, flow, tunables, rows}
var _lines: PackedStringArray
var _files := {}                  # path -> its lines (the game's other files read for their docs)


static func make(p: String, text: String, idx: GdIndex = null) -> CyLesson:
	var t0 := Time.get_ticks_usec()
	var L := CyLesson.new()
	L.path = p
	L.src = text
	L.index = idx
	L._lines = text.split("\n")
	var fd := CyCode.file_doc(text)
	L.doc = str(fd[0])
	L.sts = CyCode.statements(text)
	L._symbols(L.sts)
	L.notes = CyNotes.of(p)
	L._make_steps(L.sts)
	L.ms = (Time.get_ticks_usec() - t0) / 1000.0
	return L


## The file's own names: constants, variables, functions (at its top level).
func _symbols(sts: Array) -> void:
	for st in sts:
		if int(st["indent"]) != 0:
			continue
		var ct := CyCode.st_tokens(st).duplicate()
		while not ct.is_empty() and str(ct[0]["k"]) == "anno":
			ct = ct.slice(1)
			if not ct.is_empty() and str(ct[0]["s"]) == "(":
				var d := 0
				while not ct.is_empty():
					var c := str(ct[0]["s"])
					ct = ct.slice(1)
					if c == "(":
						d += 1
					elif c == ")":
						d -= 1
						if d == 0:
							break
		if not ct.is_empty() and str(ct[0]["s"]) == "static":
			ct = ct.slice(1)
		if ct.size() < 2:
			continue
		var w := str(ct[0]["s"])
		var nm := str(ct[1]["s"])
		match w:
			"class_name":
				cls_name = nm
			"extends":
				base = "".join(ct.slice(1).map(func(t): return str(t["s"])))
			"const":
				var v := ""
				for j in ct.size():
					if str(ct[j]["s"]) in ["=", ":="]:
						v = CyCode.span(str(st["text"]), int(ct[j + 1]["at"]) if j + 1 < ct.size() else 0, str(st["text"]).length()) if j + 1 < ct.size() else ""
						break
				consts[nm] = {"line": int(st["line"]), "value": v}
			"var":
				vars[nm] = {"line": int(st["line"])}
			"func":
				var ret := ""
				for j in ct.size():
					if str(ct[j]["s"]) == "->" and j + 1 < ct.size():
						ret = str(ct[j + 1]["s"])
				var ps := CyExplain._params(ct, 2, str(st["text"]))
				funcs[nm] = {"line": int(st["line"]), "ret": ret, "doc": str(st["doc"]), "params": ps}


const LAYERS := [
	["core", "Core services", "Engine-level services the whole game shares - settings, saves, sound, mods. Autoloads: always there, before anything else."],
	["sim", "The rules", "The game's rules and data - galaxy, economy, items, missions. No visuals: it would run without a screen."],
	["world", "The 3D world", "Space, planets, ships, life - built a piece a frame in the background, never freezing the game."],
	["ui", "Menus and HUD", "What you read and click - one theme (NeonTheme), one typeface, text never under 14 px."],
	["editor", "The editors", "Talos and its tools - they change the game's own code and data, live, while it runs."]]
## Folders with principles of their own (shown for a file in them).
const PRINCIPLES := {
	"world/looks": "A look: one static build(seed, params) and the helpers under it, tunables as constants at the top - no AI, placement, saving or per-frame work (the game class keeps those and calls the look). Morpheas edits it live.",
	"world/models": "Models and kits: how ships, stations and characters are put together and dressed - shared meshes, few surfaces, colours as shader parameters.",
	"world/space": "Space: Cosmos (the scene's root, floating origin) and what's in it - planets on a cube-sphere quadtree, stations, gates, rocks, ships.",
	"world/life": "Life: plants, animals, creatures, towns and their people - placed on the ground, built on workers.",
	"world/player": "You: your ship and its insides, you on foot, the camera, the HUD's 3D parts.",
	"editor/cyclops": "Cyclops: explains code - reads a file into blocks, explains each with notes and pictures.",
	"editor/morpheas": "Morpheas: the asset editor - one viewport, live code, recipes, the debugger."}
const KIND_OF := {"func": "func", "data": "data", "class": "class", "event": "event"}
const PAGE_TITLES := {"role": "Its role", "how": "How it runs", "why": "Why it matters", "change": "Changing it"}


## Which layer of the game (and which folder's principles) a script is in: [layer id, sub ("world/looks"), principle].
static func layer_of(p: String) -> Array:
	var rel := p.trim_prefix("res://scripts/")
	var parts := rel.split("/")
	var top := parts[0] if parts.size() > 1 else ""
	var sub := (parts[0] + "/" + parts[1]) if parts.size() > 2 else top
	var pr := str(PRINCIPLES.get(sub, ""))
	if pr == "":
		for l in LAYERS:
			if l[0] == top:
				pr = l[2]
	return [top, sub, pr]


func _make_steps(sts_: Array) -> void:
	blocks = CyBlocks.split(sts_)
	links.clear()
	for b in blocks:
		var lk := {}
		match str(b["kind"]):
			"func":
				lk["flow"] = CyBlocks.flow(sts_, b)
				lk["calls"] = CyBlocks.calls(sts_, b, self)
				lk["callers"] = CyBlocks.callers(b, self)
				lk["tunables"] = CyBlocks.tunables(sts_, b, self)
			"data", "event":
				lk["rows"] = CyBlocks.rows(sts_, b, self)
			"class":
				lk["rows"] = []
		links.append(lk)
	steps = _file_pages()
	chapters = [{"title": "The file", "step": 0, "kind": "file"}]
	var firsts: Array = []
	for bi in blocks.size():
		var b: Dictionary = blocks[bi]
		firsts.append(steps.size())
		chapters.append({"title": _block_title(b), "step": steps.size(), "kind": str(b["kind"])})
		for pg in _block_pages(bi):
			steps.append(pg)
	firsts.append(steps.size())
	for i in steps.size():
		var bi := int(steps[i].get("block", -1))
		steps[i]["block_end"] = int(firsts[bi + 1]) if bi >= 0 else int(firsts[0]) if not blocks.is_empty() else steps.size()
		steps[i]["parent"] = -1


static func _block_title(b: Dictionary) -> String:
	var nm := str(b["name"])
	var pre := str(b["inner"]) + "." if str(b["inner"]) != "" else ""
	match str(b["word"]):
		"func":
			return pre + nm + "()"
		"const":
			return pre + "Constants (" + nm + "...)"
		"var":
			return pre + "Variables (" + nm + "...)"
		"signal":
			return pre + "Signals (" + nm + "...)"
		"enum":
			return pre + "enum " + nm
		"class":
			return "class " + pre + nm
	return pre + nm


## The pages of block `bi`: role, how (functions), why, change - each with its words and its picture.
func _block_pages(bi: int) -> Array:
	var b: Dictionary = blocks[bi]
	var lk: Dictionary = links[bi]
	var note: Dictionary = (notes["blocks"] as Dictionary).get(str(b["id"]), {})
	var noted := not note.is_empty() and str(note.get("role", "")) != ""
	var stale := noted and str(note.get("hash", "")) != str(b["hash"])
	var auto := CyBlocks.auto(sts, b, self, lk)
	var kind := str(b["kind"])
	var names: Array = ["role", "how", "why", "change"]
	if kind != "func" and not (noted and str(note.get("how", "")) != ""):
		names = ["role", "change"] if kind != "event" else ["role"]
	var out: Array = []
	var lead := _lines[int(b["line"]) - 1].substr(0, _lines[int(b["line"]) - 1].length() - _lines[int(b["line"]) - 1].strip_edges(true, false).length()) if int(b["line"]) - 1 < _lines.size() else ""
	var text := "\n".join(_lines.slice(int(b["line"]) - 1, int(b["end"])))
	var title := _block_title(b)
	for k in names.size():
		var pg := str(names[k])
		var words := ""
		if noted and str(note.get(pg, "")) != "":
			words = CyNotes.bb(str(note[pg]))
		else:
			words = str(auto.get(pg, ""))
		if stale and k == 0:
			words = "[color=#ffb070]Written for an earlier version of this code - parts may be out of date.[/color]\n\n" + words
		var g := _picture(bi, pg)
		out.append({"line": int(b["line"]), "end": int(b["end"]), "indent": int(b["indent"]), "lead": lead, "text": text,
			"kind": str(KIND_OF.get(kind, "note")), "title": "%s · %s" % [title, PAGE_TITLES[pg]], "body": words, "parts": [],
			"graphic": g, "block": bi, "page": pg, "page_i": k, "pages": names.size(), "id": str(b["id"]), "hash": str(b["hash"]),
			"noted": noted, "stale": stale})
	return out


## A block page's picture spec (CyGraphic).
func _picture(bi: int, pg: String) -> Dictionary:
	var b: Dictionary = blocks[bi]
	var lk: Dictionary = links[bi]
	var nm := str(b["name"])
	match str(b["kind"]):
		"func":
			var f: Dictionary = funcs.get(nm, {})
			var params: Array = f.get("params", [])
			var base := {"name": nm + "()", "params": params, "ret": str(f.get("ret", "")), "path": path, "line": int(b["line"]),
				"callers": lk.get("callers", []), "calls": lk.get("calls", []), "callback": str(CyExplain.CALLBACKS.get(nm, ""))}
			match pg:
				"how":
					base["kind"] = "flow"
					base["flow"] = lk.get("flow", [])
				"why":
					base["kind"] = "links"
					base["focus"] = "callers"
				"change":
					base["kind"] = "tune"
					base["tunables"] = lk.get("tunables", [])
				_:
					base["kind"] = "links"
			return base
		"class":
			return {"kind": "class", "name": nm, "base": _class_base(b)}
	return {"kind": "table", "word": str(b["word"]), "rows": lk.get("rows", []), "path": path, "focus": pg}


func _class_base(b: Dictionary) -> String:
	var t := str(sts[int(b["from"])]["text"])
	var k := t.find("extends")
	return t.substr(k + 7).strip_edges().trim_suffix(":") if k >= 0 else "RefCounted"


## The file's pages: where it sits (architecture), inside it (its blocks and their calls), changing it.
func _file_pages() -> Array:
	var who := cls_name if cls_name != "" else path.get_file()
	var fn: Dictionary = notes["file"]
	var la := layer_of(path)
	var lk := CyCalls.links(path)
	var info := func(q: String) -> Dictionary:
		var fi := CyCalls.file_info(q)
		return {"path": q, "label": str(fi.get("cls", "")) if str(fi.get("cls", "")) != "" else q.get_file().get_basename(),
			"layer": str(layer_of(q)[0]), "doc": CyExplain.first_sentence(str(fi.get("doc", "")), 200), "lines": int(fi.get("lines", 0))}
	var arch := {"kind": "arch", "path": path, "label": who, "layer": str(la[0]), "sub": str(la[1]), "principle": str(la[2]),
		"layers": LAYERS, "uses": (lk["uses"] as Array).map(info), "used_by": (lk["used_by"] as Array).map(info), "doc": CyExplain.first_sentence(doc, 200)}
	var b0 := ""
	if str(fn.get("role", "")) != "":
		b0 = CyNotes.bb(str(fn["role"]))
	else:
		b0 = CyExplain.esc(CyExplain.first_sentence(doc, 400)) if doc != "" else "%s - %d lines, no comment at its top says what it's for." % [CyExplain.code(path.get_file()), _lines.size()]
	b0 += "\n\n[color=#9fb4c8]It uses %d of the game's files and %d use it - click one in the picture.[/color]" % [(lk["uses"] as Array).size(), (lk["used_by"] as Array).size()]
	var out: Array = []
	out.append({"line": 1, "end": _lines.size(), "indent": 0, "lead": "", "text": "", "kind": "file", "title": "%s · Where it sits" % who,
		"body": b0, "parts": [], "intro": true, "block": -1, "page": "arch", "page_i": 0, "pages": 3, "graphic": arch})
	# Inside: its blocks, which call which, which are its ways in (called from outside, or by the engine).
	var nodes: Array = []
	var by_line := {}
	for bi in blocks.size():
		var b: Dictionary = blocks[bi]
		var lkb: Dictionary = links[bi]
		var outside: Array = (lkb.get("callers", []) as Array).filter(func(c): return str(c["path"]) != path)
		var entry := outside.size() > 0 or CyExplain.CALLBACKS.has(str(b["name"]))
		nodes.append({"label": _block_title(b), "kind": str(b["kind"]), "line": int(b["line"]), "entry": entry, "outside": outside.size(),
			"about": CyExplain.first_sentence(str(b["doc"]), 160), "to": []})
		if str(b["kind"]) == "func":
			by_line[int(b["line"])] = bi
	for bi in blocks.size():
		for c in links[bi].get("calls", []):
			if str(c["k"]) == "file" and by_line.has(int(c.get("to", -1))):
				(nodes[bi]["to"] as Array).append(by_line[int(c["to"])])
	var entries := nodes.filter(func(n): return n["entry"]).size()
	var b1 := CyNotes.bb(str(fn["principles"])) if str(fn.get("principles", "")) != "" else \
		"%d blocks. The glowing ones are its ways in: %d called from other files or by the engine - the rest are its own helpers, called from inside." % [blocks.size(), entries]
	out.append({"line": 1, "end": _lines.size(), "indent": 0, "lead": "", "text": "", "kind": "file", "title": "%s · Inside it" % who,
		"body": b1, "parts": [], "intro": true, "block": -1, "page": "inside", "page_i": 1, "pages": 3,
		"graphic": {"kind": "inside", "nodes": nodes, "label": who}})
	var b2 := CyNotes.bb(str(fn["change"])) if str(fn.get("change", "")) != "" else \
		("[b]%s[/b] %s\n\nChange the blocks in the lesson's Your code first - it runs on a copy; the file itself stays as it is." % [str(la[1]), CyExplain.esc(str(la[2]))])
	out.append({"line": 1, "end": _lines.size(), "indent": 0, "lead": "", "text": "", "kind": "file", "title": "%s · Changing it" % who,
		"body": b2, "parts": [], "intro": true, "block": -1, "page": "rules", "page_i": 2, "pages": 3, "graphic": arch.merged({"focus": "rules"})})
	return out


## The first word (after annotations and "static").
static func _first_word(text: String) -> String:
	return _first_in(CyCode.code_tokens(CyCode.tokens(text)))


## A statement's first word (its tokens kept on it - CyCode.st_tokens).
static func first_word_of(st: Dictionary) -> String:
	return _first_in(CyCode.st_tokens(st))


static func _first_in(ct: Array) -> String:
	for t in ct:
		if str(t["k"]) == "anno" or str(t["s"]) in ["static", "(", ")"] or str(t["k"]) in ["num", "str"]:
			continue
		return str(t["s"])
	return ""


# --- What the explanations look up -------------------------------------------------------------------

## Each word of the file -> the lines (1-based) it's on; each word followed by "(" -> those lines (made once).
var _words := {}
var _calls := {}


func _index_words() -> void:
	if not _words.is_empty() or _lines.is_empty():
		return
	var re := RegEx.new()
	re.compile("(?<![\\w.])([A-Za-z_]\\w*)(\\s*\\()?|\\.([A-Za-z_]\\w*)(\\s*\\()")
	for i in _lines.size():
		var l := _lines[i]
		var h := l.find("#")
		var code_part := l.substr(0, h) if h >= 0 else l
		if code_part.strip_edges() == "":
			continue
		for m in re.search_all(code_part):
			var w := m.get_string(1)
			if w != "":
				if not _words.has(w):
					_words[w] = []
				if (_words[w] as Array).is_empty() or int(_words[w][-1]) != i + 1:
					(_words[w] as Array).append(i + 1)
				if m.get_string(2) != "":
					_add_call(w, i + 1)
			elif m.get_string(3) != "":
				_add_call(m.get_string(3), i + 1)
	_words["__done"] = []


func _add_call(w: String, line: int) -> void:
	if not _calls.has(w):
		_calls[w] = []
	if (_calls[w] as Array).is_empty() or int(_calls[w][-1]) != line:
		(_calls[w] as Array).append(line)


## The lines (1-based) that use `word` (not `skip`, its own; comments aside).
func uses_of(word: String, skip: int) -> Array:
	_index_words()
	return (_words.get(word, []) as Array).filter(func(l): return int(l) != skip)


## The lines (1-based) that call function `fn_name` (or pass it on: a callable).
func calls_of(fn_name: String, skip: int) -> Array:
	_index_words()
	var out: Array = (_calls.get(fn_name, []) as Array).filter(func(l): return int(l) != skip)
	for l in _words.get(fn_name, []):   # (named without a call: connected, bound - a Callable)
		if int(l) != skip and not l in out and not _lines[int(l) - 1].strip_edges().begins_with("func "):
			var t := _lines[int(l) - 1]
			var k := t.find(fn_name)
			var after := t.substr(k + fn_name.length()).strip_edges()
			if after.begins_with(")") or after.begins_with(",") or after.begins_with("."):
				out.append(l)
	out.sort()
	return out


## Is `nm` one of the game's classes (class_name) - or the engine's?
func is_known_class(nm: String) -> bool:
	if nm == "" or not nm[0] == nm[0].to_upper() or nm.contains(" "):
		return false
	var head := nm.split(".")[0]
	return (index != null and index.classes.has(head)) or head == cls_name or ClassDB.class_exists(head)


func _file_lines(p: String) -> PackedStringArray:
	if p == path:
		return _lines
	if not _files.has(p):
		_files[p] = FileAccess.get_file_as_string(p).split("\n") if FileAccess.file_exists(p) else PackedStringArray()
	return _files[p]


## The "##" lines just above line `line` (1-based) of file `p`.
func _doc_above(p: String, line: int) -> String:
	var ls := _file_lines(p)
	var got: Array = []
	var i := line - 2
	while i >= 0 and i < ls.size() and ls[i].strip_edges().begins_with("##"):
		got.push_front(ls[i].strip_edges().substr(2).strip_edges())
		i -= 1
	return " ".join(got)


## What the game's class `nm` is for (its file's doc; an inner class: the doc above it).
func class_about(nm: String) -> String:
	if index == null:
		return ""
	var parts := nm.split(".")
	var p: String = path if parts[0] == cls_name else index.path_of(parts[0])
	if p == "":
		return ""
	if parts.size() == 1:
		return str(CyCode.file_doc("\n".join(_file_lines(p)))[0]).replace("\n", " ")
	for m in index.members(p):
		if str(m["kind"]) == "class" and str(m["name"]) == parts[1]:
			return _doc_above(p, int(m["line"]))
	return ""


## The doc of function `m` called on `recv` (a class of the game's, an inner class of one, this file) - "".
func doc_of(m: String, recv: String) -> String:
	if recv == "self" or recv == "":
		return str(funcs[m]["doc"]) if funcs.has(m) else ""
	if index == null or not is_known_class(recv):
		return ""
	var parts := recv.split(".")
	var p: String = path if parts[0] == cls_name else index.path_of(parts[0])
	if p == "":
		return ""
	var inner := parts[1] if parts.size() > 1 else ""
	for mm in index.members(p, inner):
		if str(mm["name"]) == m and str(mm["kind"]) == "func":
			return _doc_above(p, int(mm["line"]))
	return ""


## The first page of the block a line (1-based) is in (0: the file's).
func step_of_line(line: int) -> int:
	var best := 0
	for i in range(1, steps.size()):
		var s: Dictionary = steps[i]
		if bool(s.get("intro", false)):
			continue
		if int(s["line"]) <= line and int(s.get("page_i", 0)) == 0:
			best = i
		elif int(s["line"]) > line:
			break
	return best


## The lines a page covers: its block's (the file's pages: all of it).
func lines_of(i: int) -> Array:
	var s: Dictionary = steps[i]
	if bool(s.get("intro", false)):
		return [1, _lines.size()]
	return [int(s["line"]), int(s["end"])]
