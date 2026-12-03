class_name CyBlocks
## A GDScript file in blocks, for Cyclops: each function, each inner class (its header and its data), each run of
## constants, of variables, of signals, each enum - what Cyclops explains (not line by line). Each block has an
## `id` ("func build", "const SIZE" - a run named by its first, "Mesher.func add" - an inner class's) and a `hash` of
## its code (comments and spacing aside) that written notes (CyNotes) are matched to. For the pictures: a
## function's flow (its body's top-level steps: loops, branches, returns) and its links (who calls it, what it
## calls); a data run's rows. And, for blocks no note explains yet, words worked out from the code (short).

const LOOPS := ["for", "while"]
const BRANCHES := ["if", "match"]
const FLOW_MAX := 12   # nodes in a flow picture (simple steps run together past it)


## The blocks of a file's statements (CyCode.statements): [{id, kind (func/class/data/event), word, name, from, to
## (statement indices), line, end, indent, doc, inner ("" or the inner class's name), parent (block index, -1)}].
static func split(sts: Array) -> Array:
	var out: Array = []
	var cls := ""
	var cls_ind := -1
	var cls_block := -1
	var i := 0
	while i < sts.size():
		var st: Dictionary = sts[i]
		var ind := int(st["indent"])
		if cls != "" and ind <= cls_ind:
			cls = ""
			cls_ind = -1
			cls_block = -1
		var member := cls_ind + 1 if cls != "" else 0
		if ind != member:
			i += 1
			continue
		var w := CyLesson.first_word_of(st)
		var nm := _name_in(CyCode.st_tokens(st), w)
		var pre := cls + "." if cls != "" else ""
		match w:
			"func":
				var j := i + 1
				while j < sts.size() and int(sts[j]["indent"]) > ind:
					j += 1
				out.append(_block(sts, pre + "func " + nm, "func", w, nm, i, j - 1, cls, cls_block))
				i = j
			"class":
				var j := i + 1
				while j < sts.size() and int(sts[j]["indent"]) > ind and not (int(sts[j]["indent"]) == ind + 1 and CyLesson.first_word_of(sts[j]) == "func"):
					j += 1
				out.append(_block(sts, pre + "class " + nm, "class", w, nm, i, j - 1, cls, cls_block))
				cls = nm
				cls_ind = ind
				cls_block = out.size() - 1
				i = j
			"const", "var", "signal":
				var j := i + 1
				while j < sts.size():
					var sj: Dictionary = sts[j]
					if int(sj["indent"]) > ind:
						j += 1   # (a property's setter / getter)
					elif int(sj["indent"]) == ind and CyLesson.first_word_of(sj) == w and not _section_break(sj):
						j += 1
					else:
						break
				out.append(_block(sts, pre + w + " " + nm, "event" if w == "signal" else "data", w, nm, i, j - 1, cls, cls_block))
				i = j
			"enum":
				out.append(_block(sts, pre + "enum " + nm, "data", w, nm, i, i, cls, cls_block))
				i += 1
			_:
				i += 1   # (the file's header: class_name, extends, @tool)
	# Ids made unique (two runs could start alike).
	var seen := {}
	for b in out:
		var id := str(b["id"])
		if seen.has(id):
			seen[id] = int(seen[id]) + 1
			b["id"] = "%s #%d" % [id, int(seen[id])]
		else:
			seen[id] = 1
	return out


static func _block(sts: Array, id: String, kind: String, word: String, nm: String, a: int, z: int, inner: String, parent: int) -> Dictionary:
	return {"id": id, "kind": kind, "word": word, "name": nm, "from": a, "to": z, "line": int(sts[a]["line"]), "end": int(sts[z]["end"]),
		"indent": int(sts[a]["indent"]), "doc": str(sts[a]["doc"]), "inner": inner, "parent": parent, "hash": hash_of(sts, a, z, kind == "class")}


## A section heading above a statement ("# --- Drawing ---") ends a run of constants or variables.
static func _section_break(st: Dictionary) -> bool:
	for n in st.get("notes", []):
		if str(n).begins_with("-") or str(n).begins_with("="):
			return true
	return false


static func _name_after(text: String, w: String) -> String:
	return _name_in(CyCode.code_tokens(CyCode.tokens(text)), w)


static func _name_in(ct: Array, w: String) -> String:
	for j in ct.size():
		if str(ct[j]["s"]) == w and j + 1 < ct.size():
			return str(ct[j + 1]["s"])
	return ""


## The block's code (its statements' tokens, comments and spacing aside) hashed - what a note is matched to.
## An inner class's block: its header and its own data (its functions are blocks of their own).
static func hash_of(sts: Array, a: int, z: int, header_only := false) -> String:
	var parts := PackedStringArray()
	var top := int(sts[a]["indent"])
	for k in range(a, z + 1):
		if header_only and k > a and int(sts[k]["indent"]) > top + 1:
			continue
		for t in CyCode.st_tokens(sts[k]):
			parts.append(str(t["s"]))
	return " ".join(parts).md5_text().substr(0, 12)


# --- A function's flow ----------------------------------------------------------------------------------

## The top-level steps of a function's body: [{line, end, kind (do/var/loop/branch/give/wait/stop), label, inner
## (statements inside it), sts: [indices] (its statement and those inside)}] - else/elif joined to their if;
## runs of simple steps joined when there are more than FLOW_MAX.
static func flow(sts: Array, b: Dictionary) -> Array:
	var nodes: Array = []
	var body := int(b["indent"]) + 1
	var k := int(b["from"]) + 1
	var z := int(b["to"])
	while k <= z:
		var st: Dictionary = sts[k]
		if int(st["indent"]) != body:
			k += 1
			continue
		var w := CyLesson.first_word_of(st)
		var j := k + 1
		while j <= z and (int(sts[j]["indent"]) > body or (int(sts[j]["indent"]) == body and w in ["if", "match"] and CyLesson.first_word_of(sts[j]) in ["elif", "else"])):
			j += 1
		var kind := "do"
		if w in LOOPS:
			kind = "loop"
		elif w in BRANCHES:
			kind = "branch"
		elif w == "return":
			kind = "give"
		elif w in ["break", "continue", "pass"]:
			kind = "stop"
		elif w == "var" or w == "const":
			kind = "var"
		elif str(st["text"]).contains("await "):
			kind = "wait"
		var idx: Array = []
		for q in range(k, j):
			idx.append(q)
		var ways := 1
		for q in range(k + 1, j):
			if int(sts[q]["indent"]) == body:
				ways += 1
		nodes.append({"line": int(st["line"]), "end": int(sts[j - 1]["end"]), "kind": kind, "label": _label(str(st["text"])), "inner": j - k - 1, "ways": ways, "sts": idx})
		k = j
	# Too many: runs of simple steps (do / var) joined.
	var simple := func(n): return str(n["kind"]) in ["do", "var"]
	while nodes.size() > FLOW_MAX:
		var best := -1
		for q in nodes.size() - 1:
			if simple.call(nodes[q]) and simple.call(nodes[q + 1]):
				best = q
				break
		if best < 0:
			break
		var a: Dictionary = nodes[best]
		var c: Dictionary = nodes[best + 1]
		var n := int(a.get("group", 1)) + int(c.get("group", 1))
		a["end"] = c["end"]
		a["sts"] = (a["sts"] as Array) + (c["sts"] as Array)
		a["group"] = n
		a["inner"] = int(a["inner"]) + int(c["inner"]) + 1
		a["kind"] = "do"
		a["label"] = "%d steps (lines %d-%d)" % [n, int(a["line"]), int(a["end"])]
		nodes.remove_at(best + 1)
	return nodes


static func _label(text: String) -> String:
	var t := text.split("\n")[0].strip_edges()
	if t.ends_with(":"):
		t = t.substr(0, t.length() - 1)
	return CyExplain._short(t, 46)


# --- A function's links ---------------------------------------------------------------------------------

## What a block calls: [{name, k (file / game / engine / make), about, line}] - this file's functions, other game
## classes' (`Cls.f`), the engine's (meaning from the glossary or the reference), classes made (`.new()`); in order
## of first use, each once.
static func calls(sts: Array, b: Dictionary, L: CyLesson) -> Array:
	var out: Array = []
	var seen := {}
	for k in range(int(b["from"]) + 1, int(b["to"]) + 1):
		var t := CyCode.st_tokens(sts[k])
		for q in t.size() - 1:
			if str(t[q]["k"]) != "id" or str(t[q + 1]["s"]) != "(":
				continue
			var nm := str(t[q]["s"])
			var dot := q > 0 and str(t[q - 1]["s"]) == "."
			var recv := str(t[q - 2]["s"]) if dot and q > 1 and str(t[q - 2]["k"]) == "id" else ("?" if dot else "")
			var e := {}
			if dot and nm == "new":
				e = {"name": recv, "k": "make", "about": CyExplain.class_words(recv) if recv != "?" else ""}
				if e["about"] == "" and L.is_known_class(recv):
					e["about"] = CyExplain.first_sentence(L.class_about(recv), 140)
			elif not dot and L.funcs.has(nm):
				e = {"name": nm, "k": "file", "about": CyExplain.first_sentence(str(L.funcs[nm]["doc"]), 140), "to": int(L.funcs[nm]["line"])}
			elif dot and recv != "?" and recv[0] == recv[0].to_upper() and L.is_known_class(recv) and CyEngine.class_about(recv) == "":
				e = {"name": recv + "." + nm, "k": "game", "about": CyExplain.first_sentence(L.doc_of(nm, recv), 140), "cls": recv, "fn": nm}
			elif not dot and CyGlossary.FUNCS.has(nm):
				e = {"name": nm, "k": "engine", "about": str(CyGlossary.FUNCS[nm][1])}
			elif not dot and CyEngine.func_about(nm) != "":
				e = {"name": nm, "k": "engine", "about": CyEngine.func_about(nm)}
			elif not dot and CyExplain.class_words(nm) != "":
				e = {"name": nm, "k": "make", "about": CyExplain.class_words(nm)}
			elif dot and CyGlossary.METHODS.has(nm):
				e = {"name": "." + nm, "k": "engine", "about": str(CyGlossary.METHODS[nm][1])}
			elif dot:
				var em := CyEngine.method_about(nm, recv if CyEngine.class_about(recv) != "" else "")
				if not em.is_empty():
					e = {"name": "." + nm, "k": "engine", "about": "%s (%s)" % [str(em[0]), str(em[1])]}
			if e.is_empty() or seen.has(e["name"]):
				continue
			seen[e["name"]] = true
			e["line"] = int(sts[k]["line"])
			out.append(e)
	return out


## Who calls a function block: [{path, line, in_func, label}] (CyCalls - kept current), its own file first.
static func callers(b: Dictionary, L: CyLesson) -> Array:
	if str(b["kind"]) != "func":
		return []
	var cls := str(b["inner"]) if str(b["inner"]) != "" else L.cls_name
	var out: Array = []
	var found: Array = []
	# Its own file's calls from the lesson's text (as it is now - unsaved edits too); the others' from CyCalls.
	if str(b["inner"]) == "":
		for l in L.calls_of(str(b["name"]), int(b["line"])):
			var in_fn := ""
			for ob in L.blocks:
				if str(ob["kind"]) == "func" and int(l) >= int(ob["line"]) and int(l) <= int(ob["end"]):
					in_fn = str(ob["name"])
			found.append([L.path, int(l), in_fn])
	for c in CyCalls.callers(str(b["name"]), L.path, cls):
		if str(c[0]) != L.path or str(b["inner"]) != "":
			found.append(c)
	for c in found:
		if str(c[0]) == L.path and int(c[1]) >= int(b["line"]) and int(c[1]) <= int(b["end"]) and str(c[2]) != str(b["name"]):
			continue
		var where := "" if str(c[0]) == L.path else str(c[0]).get_file().get_basename()
		var fn := str(c[2])
		out.append({"path": str(c[0]), "line": int(c[1]), "in_func": fn,
			"label": (where + "." if where != "" else "") + (fn + "()" if fn != "" else "line %d" % int(c[1]))})
	out.sort_custom(func(x, y): return (x["path"] == L.path and y["path"] != L.path) or (x["path"] == y["path"] and int(x["line"]) < int(y["line"])) or (x["path"] != L.path and y["path"] != L.path and str(x["path"]) < str(y["path"])))
	return out


## The constants of the file a block reads: [{name, value, line}].
static func tunables(sts: Array, b: Dictionary, L: CyLesson) -> Array:
	var out: Array = []
	var seen := {}
	for k in range(int(b["from"]), int(b["to"]) + 1):
		for t in CyCode.st_tokens(sts[k]):
			var nm := str(t["s"])
			if str(t["k"]) == "id" and L.consts.has(nm) and not seen.has(nm) and int(L.consts[nm]["line"]) != int(sts[k]["line"]):
				seen[nm] = true
				out.append({"name": nm, "value": str(L.consts[nm]["value"]), "line": int(L.consts[nm]["line"])})
	return out


## A data run's rows: [{name, value, doc, line, uses (lines of the file using it)}].
static func rows(sts: Array, b: Dictionary, L: CyLesson) -> Array:
	var out: Array = []
	for k in range(int(b["from"]), int(b["to"]) + 1):
		var st: Dictionary = sts[k]
		if int(st["indent"]) != int(b["indent"]):
			continue
		var text := str(st["text"])
		var nm := _name_after(text, str(b["word"]))
		var v := ""
		var eq := text.find(":=")
		if eq < 0:
			eq = text.find("=")
			v = text.substr(eq + 1).strip_edges() if eq >= 0 else ""
		else:
			v = text.substr(eq + 2).strip_edges()
		if v == "" and str(b["word"]) in ["var", "signal"]:
			var col := text.find(":")
			v = text.substr(col + 1).strip_edges() if col >= 0 and str(b["word"]) == "var" else text.substr(text.find(nm) + nm.length()).strip_edges()
		var doc := str(st["doc"]) if str(st["doc"]) != "" else str(st["tail"])
		out.append({"name": nm, "value": CyExplain._short(v.split("\n")[0], 60), "doc": doc, "line": int(st["line"]), "uses": L.uses_of(nm, int(st["line"]))})
	return out


# --- Words worked out from the code (no note written yet) ---------------------------------------------------

## A block's four short texts (BBCode): {role, how, why, change}.
static func auto(sts: Array, b: Dictionary, L: CyLesson, links: Dictionary) -> Dictionary:
	var nm := str(b["name"])
	var doc := str(b["doc"])
	var out := {"role": "", "how": "", "why": "", "change": ""}
	match str(b["kind"]):
		"func":
			var f: Dictionary = L.funcs.get(nm, {})
			if doc != "":
				out["role"] = CyExplain.esc(CyExplain.first_sentence(doc, 320))
			elif CyExplain.CALLBACKS.has(nm):
				out["role"] = "An engine callback: it %s." % CyExplain.CALLBACKS[nm]
			else:
				out["role"] = "No comment says what %s is for - its name, what it calls and who calls it are the clues." % CyExplain.code(nm + "()")
			var fl: Array = links.get("flow", [])
			var n_loop := fl.filter(func(x): return x["kind"] == "loop").size()
			var n_branch := fl.filter(func(x): return x["kind"] == "branch").size()
			var bits: Array = ["%d step%s" % [fl.size(), "" if fl.size() == 1 else "s"]]
			if n_loop > 0:
				bits.append("%d loop%s" % [n_loop, "" if n_loop == 1 else "s"])
			if n_branch > 0:
				bits.append("%d choice%s" % [n_branch, "" if n_branch == 1 else "s"])
			var cs: Array = links.get("calls", [])
			var mine := cs.filter(func(x): return x["k"] in ["file", "game"]).map(func(x): return CyExplain.code(str(x["name"])))
			out["how"] = "It runs in " + ", ".join(bits) + "."
			if not mine.is_empty():
				out["how"] += " It hands work to " + ", ".join(mine.slice(0, 4)) + ("" if mine.size() <= 4 else " and %d more" % (mine.size() - 4)) + "."
			var ret := str(f.get("ret", ""))
			if ret != "" and ret != "void":
				out["how"] += " It gives back a %s." % CyExplain.code(ret)
			var who: Array = links.get("callers", [])
			if CyExplain.CALLBACKS.has(nm):
				out["why"] = "The engine calls it: it %s." % CyExplain.CALLBACKS[nm]
			elif who.is_empty():
				out["why"] = "Nothing in the game calls it by name - the engine, a signal or a string may, or it's unused."
			else:
				var files := {}
				for c in who:
					files[c["path"]] = true
				out["why"] = "%d place%s call%s it, in %d file%s - all of them rely on what it does." % [who.size(), "" if who.size() == 1 else "s", "s" if who.size() == 1 else "", files.size(), "" if files.size() == 1 else "s"]
			var tun: Array = links.get("tunables", [])
			var ch: Array = []
			if not tun.is_empty():
				ch.append("Tune it through " + ", ".join(tun.slice(0, 4).map(func(x): return CyExplain.code(str(x["name"])))) + " - constants it reads.")
			if not who.is_empty():
				ch.append("Changing its inputs or what it gives back means updating its %d caller%s." % [who.size(), "" if who.size() == 1 else "s"])
			ch.append("Try a change in Your code first: it runs on a copy.")
			out["change"] = " ".join(ch)
		"data":
			var rs: Array = links.get("rows", [])
			var what: String = {"const": "constants - fixed values the code reads", "var": "variables - the state the object keeps", "enum": "named numbers"}.get(str(b["word"]), "values")
			out["role"] = "%d %s." % [rs.size(), what] + ((" " + CyExplain.esc(CyExplain.first_sentence(doc, 200))) if doc != "" else "")
			out["how"] = "Click a row in the picture: its value, its note and where it's used."
			var used := rs.filter(func(x): return not (x["uses"] as Array).is_empty()).size()
			out["why"] = "%d of them are used elsewhere in the file." % used
			out["change"] = "Change a value here and everything that reads it follows." if str(b["word"]) == "const" else "Their starting values are set here; the code changes them as it runs."
		"event":
			out["role"] = "Signals - announcements other code can listen to (connect)."
			out["how"] = "The class emits them (.emit()) when something happens; whoever connected runs."
			out["why"] = "They let other code react without this class knowing who listens."
			out["change"] = "Renaming one breaks every connect() to it."
		"class":
			out["role"] = CyExplain.esc(CyExplain.first_sentence(doc, 300)) if doc != "" else "An inner class: a type of its own inside this file."
			out["how"] = "Its functions follow - each a block of its own."
			out["why"] = "Code makes one with %s." % CyExplain.code(nm + ".new()")
			out["change"] = "Its functions are where its behaviour is: change those."
	return out
