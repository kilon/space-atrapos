extends TestCase
## Cyclops (Morpheas's eye button): every script of the game read into a lesson - a step each statement,
## each with a title, words and a picture, no step left blank - fast; the tokens, the statements (doc
## comments, continuation lines) and expression trees read right; the explanations name what things are.


const SCENE := "res://scenes/editor/morpheas.tscn"


func teardown() -> void:
	MorpheasDebug.cancel_build()
	MorpheasDebug.end()


func _wait(cond: Callable, frames := 600) -> bool:
	for f in frames:
		if cond.call():
			return true
		await tree.process_frame
	return cond.call()


func _lesson(src: String, path := "res://tests/cy_probe.gd") -> CyLesson:
	return CyLesson.make(path, src, null)


func test_tokens_and_statements() -> void:
	var t := CyCode.tokens("var x := Vector3(1.5, -2, 3) # note")
	check(t.map(func(x): return x["k"]) == ["kw", "id", "op", "id", "p", "num", "p", "op", "num", "p", "num", "p", "comment"], "the tokens' kinds (%s)" % str(t.map(func(x): return x["k"])))
	check(str(t[5]["s"]) == "1.5" and int(t[5]["at"]) == 17, "a number and where it is")
	var t2 := CyCode.tokens("a %= 3; $Body/Head; %Unique; &\"name\"; \"a # b\"")
	check(t2.any(func(x): return x["k"] == "node" and x["s"] == "$Body/Head"), "a node path")
	check(t2.any(func(x): return x["k"] == "node" and x["s"] == "%Unique"), "a unique node's name")
	check(t2.any(func(x): return x["k"] == "sname"), "a string name")
	check(not t2.any(func(x): return x["k"] == "comment"), "a # inside a string isn't a comment")
	var src := "class_name Probe\nextends Node3D\n## What it's for.\n\n## The size.\nconst SIZE := 2.0   # metres\n\n# a note\nfunc f(a: int, b := 2) -> int:\n\tvar s := maxf(a,\n\t\tb)\n\treturn s\n"
	var sts := CyCode.statements(src)
	check(sts.size() == 6, "six statements (%d)" % sts.size())
	check(str(CyCode.file_doc(src)[0]) == "What it's for.", "the file's doc")
	check(str(sts[2]["doc"]) == "The size." and str(sts[2]["tail"]) == "metres", "a constant's doc and its trailing comment")
	check(str(sts[3]["notes"][0]) == "a note", "a note above a function")
	check(int(sts[4]["line"]) == 10 and int(sts[4]["end"]) == 11 and int(sts[4]["indent"]) == 1, "a statement over two lines (%s)" % str(sts[4]))
	check(CyCode.line_col(sts[4], str(sts[4]["text"]).find("b)")) == [11, 2], "an offset in its second line")


func test_expression_trees() -> void:
	var e := CyCode.parse(CyCode.tokens("a + b * 2 if ok else -c.d(1, [2, 3])[0]"))
	check(str(e["k"]) == "tern", "a ternary at the top (%s)" % str(e.get("k")))
	check(str(e["a"]["k"]) == "bin" and str(e["a"]["op"]) == "+" and str(e["a"]["b"]["op"]) == "*", "times before plus")
	check(str(e["b"]["k"]) == "un" and str(e["b"]["a"]["k"]) == "index" and str(e["b"]["a"]["a"]["k"]) == "call", "a minus over an index over a call")
	var e2 := CyCode.parse(CyCode.tokens("x not in arr and y is not Node3D"))
	check(str(e2["op"]) == "and" and str(e2["a"]["op"]) == "not in" and str(e2["b"]["k"]) == "is" and bool(e2["b"]["neg"]), "not in, is not")
	var e3 := CyCode.parse(CyCode.tokens("{\"a\": 1, b = 2}"))
	check(str(e3["k"]) == "dict" and (e3["items"] as Array).size() == 2, "a dictionary (both styles)")
	var e4 := CyCode.parse(CyCode.tokens("arr.filter(func(x): return x > 0).size()"))
	check(str(e4["k"]) == "call" and str(e4["f"]["s"]) == "size", "a lambda inside a call")
	check(CyCode.parse(CyCode.tokens(")")).is_empty(), "not an expression: nothing")


func test_explanations() -> void:
	var src := "extends Node3D\n\nconst SIZE := 2.0\nconst TINT := Color(1, 0.5, 0.2)\nvar pts: Array = []\n\n\n## Builds it.\nfunc build(n: int) -> int:\n\tvar total := 0\n\tfor i in range(4):\n\t\tif i > n:\n\t\t\tbreak\n\t\ttotal += helper(i) * SIZE\n\tpts.append(Vector3.UP)\n\treturn total\n\n\nfunc helper(x: int) -> int:\n\treturn maxi(x, 1)\n"
	var L := _lesson(src)
	check(L.blocks.map(func(b): return b["id"]) == ["const SIZE", "var pts", "func build", "func helper"], "blocks: a run of constants, the variables, each function (%s)" % str(L.blocks.map(func(b): return b["id"])))
	check(str(L.steps[0]["graphic"]["kind"]) == "arch" and str(L.steps[1]["graphic"]["kind"]) == "inside" and bool(L.steps[2].get("intro", false)), "first the architecture: where it sits, inside it, changing it")
	var pages := L.steps.filter(func(s): return str(s.get("id", "")) == "func build")
	check(pages.map(func(s): return s["page"]) == ["role", "how", "why", "change"], "a function's pages: role, how, why, change")
	check(pages.map(func(s): return s["graphic"]["kind"]) == ["links", "flow", "links", "tune"], "each with its picture")
	check(str(pages[0]["body"]).contains("Builds it."), "its role from its doc (no note written)")
	var fl: Array = pages[1]["graphic"]["flow"]
	check(fl.map(func(n): return n["kind"]) == ["var", "loop", "do", "give"], "the flow's steps: keeps, repeats, does, gives back (%s)" % str(fl.map(func(n): return n["kind"])))
	var calls: Array = pages[0]["graphic"]["calls"]
	check(calls.any(func(c): return c["name"] == "helper" and c["k"] == "file") and calls.any(func(c): return c["name"] == ".append" and c["k"] == "engine"), "what it calls: its helper, the engine (%s)" % str(calls.map(func(c): return c["name"])))
	var hp := L.steps.filter(func(s): return str(s.get("id", "")) == "func helper")
	check((hp[0]["graphic"]["callers"] as Array).any(func(c): return str(c["in_func"]) == "build"), "who calls the helper: build (%s)" % str(hp[0]["graphic"]["callers"]))
	check((pages[3]["graphic"]["tunables"] as Array).any(func(c): return c["name"] == "SIZE"), "the dials: the constant it reads")
	var inside: Array = L.steps[1]["graphic"]["nodes"]
	check((inside[2]["to"] as Array).has(3), "inside the file: build calls helper")
	var data := L.steps.filter(func(s): return str(s.get("id", "")) == "const SIZE")
	check(str(data[0]["graphic"]["kind"]) == "table" and (data[0]["graphic"]["rows"] as Array).size() == 2, "the constants' table")
	check(int(pages[0]["block_end"]) == L.steps.find(hp[0]), "skip: to the next block")
	# The hash: comments and spacing aside, the code itself.
	var L2 := _lesson(src.replace("\tvar total := 0", "\tvar total := 0   # the sum").replace("## Builds it.", "## Builds it, again."))
	var L3 := _lesson(src.replace("range(4)", "range(5)"))
	check(L2.blocks[2]["hash"] == L.blocks[2]["hash"], "a comment changed: the same hash")
	check(L3.blocks[2]["hash"] != L.blocks[2]["hash"], "the code changed: another hash")
	for st in L.steps:
		check(str(st["title"]) != "" and str(st["body"]) != "" and st["graphic"] is Dictionary, "every page said")


## Every script of the game: a lesson, every step said, quickly.
func test_every_script_reads() -> void:
	var files: Array = []
	var walk := func(walk: Callable, dir: String) -> void:
		for d in DirAccess.get_directories_at(dir):
			walk.call(walk, dir.path_join(d))
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				files.append(dir.path_join(f))
	walk.call(walk, "res://scripts")
	var t0 := Time.get_ticks_msec()
	CyCalls.refresh()   # (the game-wide index of calls: built once, on the lesson's worker - timed on its own)
	var index_ms := Time.get_ticks_msec() - t0
	check(index_ms < 5000, "the calls index built in under 5 s (%d ms)" % index_ms)
	var steps := 0
	var worst := 0.0
	var worst_file := ""
	var blank := 0
	for p in files:
		var L := CyLesson.make(p, FileAccess.get_file_as_string(p), null)
		steps += L.steps.size()
		if L.ms > worst:
			worst = L.ms
			worst_file = p
		for s in L.steps:
			if str(s.get("title", "")) == "" or str(s.get("body", "")) == "" or not s.get("graphic") is Dictionary:
				blank += 1
				if blank < 4:
					print("blank step: %s line %d: %s" % [p, int(s["line"]), str(s["text"]).left(80)])
	print("cyclops: %d files, %d steps, slowest %.1f ms (%s)" % [files.size(), steps, worst, worst_file])
	check(files.size() > 300 and steps > 20000, "every script read (%d files, %d steps)" % [files.size(), steps])
	check(blank == 0, "no step without a title, words and a picture (%d)" % blank)
	check(worst < 1500.0, "the slowest file under 1.5 s (%.0f ms)" % worst)


## The eye opens Cyclops on the generator's code: its lesson, the file read-only, the steps shown and the
## overlay over the code; your code builds a copy (the viewport shows it), the file untouched; errors say
## where; Reset brings the file's build back; closing gives the file back editable.
func test_in_morpheas() -> void:
	expect_errors = ["Parse Error", MorpheasCompile.SUFFIX]   # (the broken line tried on purpose)
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	check(await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty(), 900), "the first asset built")
	await tree.process_frame
	var btn := m.find_child("CyclopsButton", true, false) as Button
	check(btn is CyEye and btn.get_index() == btn.get_parent().get_child_count() - 1, "the eye at the header's right end")
	var outline_was: bool = m.code.get("_outline_box").visible
	m.toggle_cyclops(true)
	check(not m.code.get("_outline_box").visible, "the outline folded at once")
	var cy: Cyclops = m.cyclops()
	check(await _wait(func(): return cy.lesson != null, 600), "the lesson read")
	var path := str(m.adapter["source"])
	check(cy.path == path and m.code.current == path, "on the generator's file")
	var c: CodeEdit = m.code.edit()
	check(not c.editable and m.code.has_meta("cy_locked"), "the file read-only")
	check(c.find_child("CyclopsOverlay", false, false) != null, "the overlay over the code")
	var panel := cy.get_parent() as Control
	check(panel.name == "CyclopsPanel" and panel.get_parent() == c.get_parent() and panel.visible and panel.get_index() > c.get_index(), "Cyclops's panel over the code editor")
	var before: String = c.text
	# A constants block: change a value in Your code.
	var k := -1
	for j in cy.lesson.steps.size():
		var st: Dictionary = cy.lesson.steps[j]
		if str(st.get("id", "")).begins_with("const ") and RegEx.create_from_string(":=\\s*\\d+\\.\\d+").search(str(st["text"])) != null:
			k = j
			break
	check(k > 0, "a block of constants to try")
	cy.go(k)
	var s: Dictionary = cy.lesson.steps[k]
	var num := RegEx.create_from_string("(:=\\s*)(\\d+\\.\\d+)").search(str(cy._snippet.text))
	cy._snippet.text = str(cy._snippet.text).substr(0, num.get_end(2)) + " * 1.5" + str(cy._snippet.text).substr(num.get_end(2))
	cy._commit_snippet()
	check(m.has_meta("cy_src") and str(m.get_meta("cy_src")) != before and m.build_src(path) != before, "your change: the copy's")
	check(c.text == before, "the file unchanged")
	check(await _wait(func(): return not cy._await_build, 900), "your version built")
	check(str(cy._status.get_parsed_text()).contains("built"), "the result said (%s)" % cy._status.get_parsed_text())
	# A broken line: where it's wrong.
	cy._snippet.text = "const = = 3"
	cy._commit_snippet()
	check(await _wait(func(): return not cy._await_build, 900), "the broken version tried")
	check(str(cy._status.get_parsed_text()).contains("your code's line 1"), "the error in your code (%s)" % cy._status.get_parsed_text())
	check(m.code.error_at(path, int(s["line"])) == "", "the file's gutter left alone")
	cy.reset_all()
	check(not m.has_meta("cy_src"), "reset: the copy gone")
	# Navigation.
	cy.go(0)
	cy.next()
	check(cy.i == 1, "next")
	cy.back()
	check(cy.i == 0, "back")
	var fk := -1
	for j in cy.lesson.steps.size():
		if str(cy.lesson.steps[j].get("kind", "")) == "func":
			fk = j
			break
	cy.go(fk)
	cy.skip()
	check(cy.i == int(cy.lesson.steps[fk]["block_end"]) or cy.i == cy.lesson.steps.size() - 1, "skip: past the function")
	cy.set_playing(true)
	for f in 5:
		cy._process(20.0)
	check(cy.i > fk + 1 or cy.i == cy.lesson.steps.size() - 1, "play goes on by itself")
	cy.set_playing(false)
	# The trace: what the lines made.
	check(await _wait(func(): return not cy._line_tris.is_empty(), 900), "the trace's triangles a line")
	m.toggle_cyclops(false)
	check(c.editable and not m.code.has_meta("cy_locked"), "closed: the file editable again")
	check(c.find_child("CyclopsOverlay", false, false) == null, "the overlay gone")
	check(not panel.visible and not m.has_meta("cy_split"), "the panel hidden, the code's width back")
	# Opened and closed before its lesson is read: closing doesn't wait for it (a big file's takes seconds),
	# opening again takes the same lesson back, and it's waited for once done.
	cy._made = []
	m.toggle_cyclops(true)
	var t0 := Time.get_ticks_usec()
	m.toggle_cyclops(false)
	check(cy._orphans.size() == 1 and cy._task < 0, "closed while reading: the lesson let go (%d)" % cy._orphans.size())
	check(Time.get_ticks_usec() - t0 < 100000, "closing didn't wait for the lesson (%.0f ms)" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var task: int = cy._orphans[0][0]
	m.toggle_cyclops(true)
	check(cy._task == task and cy._orphans.is_empty(), "opened again: the same lesson taken back")
	m.toggle_cyclops(false)
	check(await _wait(func(): return cy._orphans.is_empty(), 900), "the let-go lesson waited for once done")
	check(m.code.get("_outline_box").visible == outline_was, "the outline as it was")
	m.free()


## Proteas has the eye too: Cyclops over its code editor, the file shown read-only and explained; your code checked
## (no viewport there), a broken line said where; closing gives the file back editable.
func test_in_proteas() -> void:
	expect_errors = ["Parse Error", MorpheasCompile.SUFFIX]   # (the broken line tried on purpose)
	var p: Control = load("res://scenes/editor/proteas.tscn").instantiate()
	tree.root.add_child(p)
	await tree.process_frame
	var btn := p.find_child("CyclopsButton", true, false) as Button
	check(btn != null and btn.get_parent().name == "Header", "the eye in Proteas's header")
	check(btn is CyEye and btn.get_index() == btn.get_parent().get_child_count() - 1 and btn.custom_minimum_size.x >= 112, "the eye drawn, at the header's right end, four icons wide")
	var file := "res://scripts/sim/stamina.gd"
	p.code.open_file(file)
	btn.button_pressed = true
	var cy: Cyclops = p.cyclops()
	check(await _wait(func(): return cy.lesson != null, 600), "the lesson read")
	check(cy.path == file, "on the file shown")
	var c: CodeEdit = p.code.edit()
	check(not c.editable and p.code.has_meta("cy_locked"), "the file read-only")
	var panel := cy.get_parent() as Control
	check(panel.visible and panel.get_parent() == c.get_parent() and panel.get_index() > c.get_index(), "the panel over the code")
	var before: String = c.text
	cy.go(3)
	cy._snippet.text = "var = = 3"
	cy._commit_snippet()
	check(await _wait(func(): return cy._check == null and str(cy._status.get_parsed_text()).contains("line"), 600), "your code checked")
	check(str(cy._status.get_parsed_text()).contains("your code's line 1"), "the error in your code (%s)" % cy._status.get_parsed_text())
	check(c.text == before, "the file unchanged")
	cy.next()
	check(cy.i == 4, "next")
	# Tooltips: Cyclops's own, in empty space - not the engine's, not over the words or Your code's lines.
	await tree.process_frame
	var play := cy.find_child("CyclopsPlay", true, false) as Control
	check(play.tooltip_text == "" and str(play.get_meta("cy_tip", "")).begins_with("Play"), "the engine's tooltip taken over")
	cy._tip_show(play)
	var tr := cy._tip.get_global_rect()
	var words := cy._body.get_global_rect()
	words.size.y = cy._body.get_content_height()
	var mine := cy._snippet.get_global_rect()
	mine.size.y = cy._snippet.get_line_height() * cy._snippet.get_line_count()
	check(cy._tip.visible and tr.size.x > 100 and not tr.intersects(words) and not tr.intersects(mine) and not tr.intersects(play.get_global_rect()), "the tooltip in empty space (%s)" % str(tr))
	# A file opened while Cyclops is on: read-only too, editable again when it closes.
	p.code.open_file("res://scripts/sim/skills.gd")
	await tree.process_frame
	var c2: CodeEdit = p.code.edit()
	check(c2 != c and not c2.editable, "a file opened later read-only too")
	btn.button_pressed = false
	check(c.editable and c2.editable and not p.code.has_meta("cy_locked") and not panel.visible, "closed: the files editable again")
	p.free()


## Cyclops keeps up with the game: whatever engine function, method or class the game's scripts use - today's or
## added later - Cyclops can say what it is (its glossary, else the engine's reference); and the reference is for
## the Godot the game runs on (after an upgrade: python3 tools/cyclops_docs.py).
func test_explains_everything_the_game_uses() -> void:
	var v := Engine.get_version_info()
	var want := "%d.%d.%d" % [v["major"], v["minor"], v["patch"]]
	check(CyEngine.version() == want, "the engine reference is for Godot %s (it's for %s): run python3 tools/cyclops_docs.py" % [want, CyEngine.version()])
	var files: Array = []
	var walk := func(walk: Callable, dir: String) -> void:
		for d in DirAccess.get_directories_at(dir):
			walk.call(walk, dir.path_join(d))
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				files.append(dir.path_join(f))
	walk.call(walk, "res://scripts")
	var game_funcs := {}
	var re := RegEx.create_from_string("func\\s+(\\w+)")
	var texts := {}
	for p in files:
		texts[p] = FileAccess.get_file_as_string(p)
		for mm in re.search_all(texts[p]):
			game_funcs[mm.get_string(1)] = true
	var engine_methods := {}
	for c in ClassDB.get_class_list():
		for m in ClassDB.class_get_method_list(c, true):
			engine_methods[m["name"]] = true
	var missing := {}
	for p in files:
		var t := CyCode.tokens(texts[p])
		for k in t.size() - 1:
			var x: Dictionary = t[k]
			if x["k"] != "id":
				continue
			var nm := str(x["s"])
			var after_dot: bool = k > 0 and t[k - 1]["s"] == "."
			if t[k + 1]["s"] == "(":
				if after_dot:
					if engine_methods.has(nm) and not game_funcs.has(nm) and nm != "new" and not CyGlossary.METHODS.has(nm) and CyEngine.method_about(nm).is_empty():
						missing["method " + nm] = p
				elif nm in GdIndex.GLOBAL_FUNCS and not CyGlossary.FUNCS.has(nm) and CyEngine.func_about(nm) == "":
					missing["function " + nm] = p
			if not after_dot and ClassDB.class_exists(nm) and nm[0] == nm[0].to_upper() and CyExplain.class_words(nm) == "":
				missing["class " + nm] = p
	var said: Array = missing.keys().slice(0, 12).map(func(k): return "%s (%s)" % [k, str(missing[k]).get_file()])
	check(missing.is_empty(), "%d things the game uses that Cyclops can't explain: %s" % [missing.size(), ", ".join(said)])
	# The words reach the lesson (what a function calls, explained).
	var L := _lesson("extends Node\n\nfunc f() -> void:\n\tvar s := \"a/b.txt\".get_file()\n\tvar r := var_to_str(1.5)\n\tvar d := DirAccess.open(\"res://\")\n")
	var about := "\n".join((L.links[0]["calls"] as Array).map(func(c): return str(c["about"])))
	check(about.contains("returns the file name"), "a String method from the reference (%s)" % about)
	check(about.contains("formatted String"), "a global function from the reference")


## A lesson resumes on the statement it was left at, even when the file changed since (lines added above it).
func test_resumes_after_edits() -> void:
	var src := "extends Node\n\nfunc a() -> void:\n\tpass\n\n\nfunc b() -> void:\n\tprint(1)\n"
	var L := _lesson(src)
	var k := -1
	for j in L.steps.size():
		if str(L.steps[j].get("id", "")) == "func b" and int(L.steps[j]["page_i"]) == 1:
			k = j
	var saved := {"step": k, "id": "func b", "page": 1, "line": int(L.steps[k]["line"]), "text": "func b() -> void:"}
	var L2 := _lesson("extends Node\n\n## New.\nfunc z() -> void:\n\tpass\n\n\nfunc a() -> void:\n\tpass\n\n\nfunc b() -> void:\n\tprint(1)\n")
	var at := Cyclops.resume_step(L2, saved)
	check(str(L2.steps[at]["id"]) == "func b" and int(L2.steps[at]["page_i"]) == 1, "the same block and page found (%s)" % str(L2.steps[at].get("id")))
	check(Cyclops.resume_step(L2, 2) == 2, "an old save (a step's number) still read")


## Cyclops's written notes match the code: every script with notes (data/cyclops/notes/) has its file note and a
## note for each of its blocks - none blank, none for a block that's gone - each written for the code as it is
## (its hash). Code changed: rewrite the note (python3 tools/cyclops_notes.py todo <script>), then stamp it.
func test_notes_current() -> void:
	var notes: Array = []
	var walk := func(walk: Callable, dir: String) -> void:
		for d in DirAccess.get_directories_at(dir):
			walk.call(walk, dir.path_join(d))
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd.json"):
				notes.append(dir.path_join(f))
	if DirAccess.dir_exists_absolute(CyNotes.DIR):
		walk.call(walk, CyNotes.DIR.trim_suffix("/"))
	var problems: Array = []
	var written := 0
	for nf in notes:
		var script := "res://" + str(nf).trim_prefix(CyNotes.DIR).trim_suffix(".json")
		if not FileAccess.file_exists(script):
			problems.append("%s: no such script (its notes left behind)" % script)
			continue
		var d := CyNotes.of(script)
		var bl := CyBlocks.split(CyCode.statements(FileAccess.get_file_as_string(script)))
		if str((d["file"] as Dictionary).get("role", "")).strip_edges() == "":
			problems.append("%s: no file note" % script.get_file())
		var ids := {}
		for b in bl:
			ids[b["id"]] = true
			var n: Dictionary = (d["blocks"] as Dictionary).get(b["id"], {})
			var need: Array = ["role", "change"] if str(b["kind"]) == "data" else ["role", "how", "why", "change"]
			if n.is_empty() or need.any(func(k): return str(n.get(k, "")).strip_edges() == ""):
				problems.append("%s: %s not written" % [script.get_file(), b["id"]])
			elif str(n.get("hash", "")) != str(b["hash"]):
				problems.append("%s: %s stale (its code changed)" % [script.get_file(), b["id"]])
			else:
				written += 1
		for id in (d["blocks"] as Dictionary):
			if not ids.has(id):
				problems.append("%s: a note for %s, no such block now" % [script.get_file(), id])
	print("cyclops notes: %d scripts, %d blocks written for the code as it is" % [notes.size(), written])
	check(problems.is_empty(), "%d notes to write or fix (python3 tools/cyclops_notes.py status): %s" % [problems.size(), "; ".join(problems.slice(0, 10))])
