class_name CyCalls
## Who in the game calls what - for Cyclops's "where it's used": every script under res://scripts read for its
## calls (`name(`, `Thing.name(`, `obj.name(`) and the functions it hands on by name (`.connect(name)`,
## `call_deferred("name")`, `Callable(obj, "name")`), each with the line and the function it's in. Kept current:
## each time it's asked, files changed since (their modified time) are read again - from any thread.
##   CyCalls.callers("build", "res://scripts/world/looks/ship_look.gd", "ShipLook")   # [[path, line, in_func], ...]

const ROOT := "res://scripts"
## A function name defined in more files than this is too common to follow through an object of unknown type.
const COMMON := 2

static var _files := {}       # path -> {t: modified time, cls: class_name, base: extends, calls: [[name, line, in_func, recv]], defs: [names]}
static var _lock := Mutex.new()
static var _by_name := {}     # name -> [[path, line, in_func, recv]] (made again when a file changed)
static var _defs := {}        # name -> how many files define a function of that name
static var _fam := {}         # path -> its family (_family), cached
static var _names := {}       # class_name -> path
static var _checked := -100000   # when the files were last looked at (ms)
## How often the files are looked at again (ms): a lesson asks many times in a row.
const RECHECK_MS := 2000
static var _re: RegEx
static var _re_named: RegEx
static var _re_cls: RegEx


## Reads the files changed since the last time (all of them, the first time).
static func refresh() -> void:
	_lock.lock()
	if Time.get_ticks_msec() - _checked < RECHECK_MS and not _by_name.is_empty():
		_lock.unlock()
		return
	_checked = Time.get_ticks_msec()
	if _re == null:
		_re = RegEx.create_from_string("\\b([A-Za-z_]\\w*)\\s*\\(")
		_re_cls = RegEx.create_from_string("\\b([A-Z][A-Za-z0-9_]*)\\b")
		_re_named = RegEx.create_from_string("(?:\\.connect\\(\\s*|call_deferred\\(\\s*\"|\\bcall\\(\\s*\"|Callable\\(\\s*\\w+\\s*,\\s*\")([A-Za-z_]\\w*)")
	var seen := {}
	var changed := false
	var stack: Array = [ROOT]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for d in DirAccess.get_directories_at(dir):
			stack.append(dir.path_join(d))
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var p := dir.path_join(f)
			seen[p] = true
			var t := FileAccess.get_modified_time(p)
			if not _files.has(p) or int(_files[p]["t"]) != t:
				_files[p] = _scan(p, t)
				changed = true
	for p in _files.keys():
		if not seen.has(p):
			_files.erase(p)
			changed = true
	if changed or _by_name.is_empty():
		_by_name.clear()
		_defs.clear()
		_fam.clear()
		_names.clear()
		for p in _files:
			var f: Dictionary = _files[p]
			if str(f["cls"]) != "":
				_names[str(f["cls"])] = p
			for d in f["defs"]:
				_defs[d] = int(_defs.get(d, 0)) + 1
			for c in f["calls"]:
				var nm := str(c[0])
				if not _by_name.has(nm):
					_by_name[nm] = []
				(_by_name[nm] as Array).append([p, c[1], c[2], c[3]])
	_lock.unlock()


static func _scan(p: String, t: int) -> Dictionary:
	var out := {"t": t, "cls": "", "base": "", "calls": [], "defs": [], "uses": {}, "doc": "", "lines": 0}
	var in_func := ""
	var lines := FileAccess.get_file_as_string(p).split("\n")
	out["lines"] = lines.size()
	var doc: Array = []
	for i in lines.size():
		var st := lines[i].strip_edges()
		if st.begins_with("##"):
			doc.append(st.substr(2).strip_edges())
		elif not doc.is_empty() or (st != "" and not st.begins_with("class_name") and not st.begins_with("extends") and not st.begins_with("@") and not st.begins_with("#")):
			break
	out["doc"] = " ".join(doc)
	for i in lines.size():
		var l := lines[i]
		var h := _comment_at(l)
		var c := l.substr(0, h) if h >= 0 else l
		var s := c.strip_edges()
		if s == "":
			continue
		if s.begins_with("class_name "):
			out["cls"] = s.substr(11).split(" ")[0].strip_edges()
		elif s.begins_with("extends ") and str(out["base"]) == "":
			out["base"] = s.substr(8).strip_edges().trim_prefix("\"").trim_suffix("\"")
		var fs := s.trim_prefix("static ").trim_prefix("@abstract ").trim_prefix("static ")
		if fs.begins_with("func "):
			var nm := fs.substr(5).split("(")[0].strip_edges()
			in_func = nm
			(out["defs"] as Array).append(nm)
			c = c.substr(c.find("(") + 1)   # (its own name isn't a call)
		for m in _re.search_all(c):
			var nm2 := m.get_string(1)
			if nm2 in ["if", "elif", "while", "for", "match", "return", "and", "or", "not", "in", "func", "await", "assert", "preload", "load", "print", "str", "int", "float", "range", "len"]:
				continue
			(out["calls"] as Array).append([nm2, i + 1, in_func, _receiver(c, m.get_start(1))])
		for m in _re_cls.search_all(c):
			(out["uses"] as Dictionary)[m.get_string(1)] = true
		for m in _re_named.search_all(c):
			(out["calls"] as Array).append([m.get_string(1), i + 1, in_func, ""])
	return out


## What a call at `at` of `c` is made on: "" none (a plain call), the name before the dot, "?" an expression's
## result (`f(x).name(`, `arr[0].name(`).
static func _receiver(c: String, at: int) -> String:
	var k := at - 1
	while k >= 0 and c[k] == " ":
		k -= 1
	if k < 0 or c[k] != ".":
		return ""
	k -= 1
	while k >= 0 and c[k] == " ":
		k -= 1
	var e := k + 1
	while k >= 0 and (c[k] == "_" or c[k].is_valid_identifier() or (c[k] >= "0" and c[k] <= "9")):
		k -= 1
	var r := c.substr(k + 1, e - k - 1)
	return r if r != "" and r.is_valid_identifier() else "?"


## Where a # starts a comment (not inside a string): -1 none.
static func _comment_at(l: String) -> int:
	var q := ""
	for i in l.length():
		var ch := l[i]
		if q != "":
			if ch == "\\":
				continue
			if ch == q:
				q = ""
		elif ch == "\"" or ch == "'":
			q = ch
		elif ch == "#":
			return i
	return -1


## The places that call function `fn` defined in file `def_path` (class `cls`): [[path, line, in_func], ...] -
## by its class's name (`Cls.fn(`), unqualified from its own file and the files built on it (or it on them), and
## through an object (`obj.fn(`) when few files define a function of that name.
static func callers(fn: String, def_path: String, cls := "") -> Array:
	refresh()
	_lock.lock()
	if not _fam.has(def_path):
		_fam[def_path] = _family(def_path)
	var family: Dictionary = _fam[def_path]
	var defined_in := int(_defs.get(fn, 0))
	var out: Array = []
	for c in _by_name.get(fn, []):
		var p := str(c[0])
		var recv := str(c[3])
		var ok := false
		if recv == "":
			ok = family.has(p)
		elif recv == "self" or recv == "super":
			ok = family.has(p)
		elif recv != "?" and recv[0] == recv[0].to_upper() and recv[0] != "_":
			ok = cls != "" and recv == cls
		else:
			ok = defined_in <= COMMON or family.has(p)
		if ok:
			out.append([p, int(c[1]), str(c[2])])
	_lock.unlock()
	return out


## The files of `p`'s chain: itself, the files it's built on, the files built on it (by path or class_name).
static func _family(p: String) -> Dictionary:
	var fam := {p: true}
	var name_of := _names
	# Up: its bases.
	var cur := p
	for k in 12:
		if not _files.has(cur):
			break
		var b := str(_files[cur]["base"])
		var nxt: String = b if b.begins_with("res://") else str(name_of.get(b, ""))
		if nxt == "" or fam.has(nxt):
			break
		fam[nxt] = true
		cur = nxt
	# Down: files built on any of the family (until nothing new).
	var grew := true
	while grew:
		grew = false
		for q in _files:
			if fam.has(q):
				continue
			var b := str(_files[q]["base"])
			var bp: String = b if b.begins_with("res://") else str(name_of.get(b, ""))
			if bp != "" and fam.has(bp):
				fam[q] = true
				grew = true
	return fam


## A file of the game at a glance: {cls, base, doc, lines} ({} if it isn't one).
static func file_info(p: String) -> Dictionary:
	refresh()
	_lock.lock()
	var f: Dictionary = _files.get(p, {})
	var out := {"cls": str(f.get("cls", "")), "base": str(f.get("base", "")), "doc": str(f.get("doc", "")), "lines": int(f.get("lines", 0))} if not f.is_empty() else {}
	_lock.unlock()
	return out


## The game's files `p` uses (their class_name named in it, or built on): and the files that use it -
## {uses: [paths], used_by: [paths]}, each sorted by how often... (by path).
static func links(p: String) -> Dictionary:
	refresh()
	_lock.lock()
	var name_of := {}
	for q in _files:
		if str(_files[q]["cls"]) != "":
			name_of[str(_files[q]["cls"])] = q
	var me: Dictionary = _files.get(p, {})
	var mine := str(me.get("cls", ""))
	var uses: Array = []
	for w in (me.get("uses", {}) as Dictionary):
		if name_of.has(w) and str(name_of[w]) != p:
			uses.append(name_of[w])
	var b := str(me.get("base", ""))
	if b.begins_with("res://") and _files.has(b) and not b in uses:
		uses.append(b)
	var used_by: Array = []
	for q in _files:
		if q == p:
			continue
		var f: Dictionary = _files[q]
		if (mine != "" and (f["uses"] as Dictionary).has(mine)) or str(f["base"]) == p:
			used_by.append(q)
	_lock.unlock()
	uses.sort()
	used_by.sort()
	return {"uses": uses, "used_by": used_by}
