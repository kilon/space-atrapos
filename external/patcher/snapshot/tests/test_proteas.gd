extends TestCase
## Proteas, the game's GDScript: the REPL and its workspace, .cpc units compiled beside them, and the IDE (Talos >
## Proteas) - the project tree, tabs, the structure, Code Insight, find, the Object Inspector, event handlers,
## breakpoints.

const P := preload("res://scripts/proteas/proteas.gd")
const DIR := "user://proteas_test"


func _write(p: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_repl() -> void:
	var R: GDScript = load("res://scripts/proteas/pt_run.gd")
	R.env.clear()
	var a: Dictionary = await R.eval("3 + 4")
	check(a["ok"] and a["value"] == 7, str(a))
	var b: Dictionary = await R.eval("var x := 10\nx * 2")
	check(b["ok"] and b["value"] == 20, str(b))
	var c: Dictionary = await R.eval("x += 1\nx")
	check(c["ok"] and c["value"] == 11, "a workspace variable lasts: " + str(c))
	var d: Dictionary = await R.eval("[1, 2, 3].map(func(v): return v * x)")
	check(d["ok"] and d["value"] == [11, 22, 33], str(d))
	expect_errors = ["Expected expression after"]
	var e: Dictionary = await R.eval("1 +")
	check(not e["ok"] and e["error"] != "", "an error said: " + str(e))
	var g: Dictionary = await R.eval("Game.help()")
	check(g["ok"] and str(g["value"]).contains("Game.credits()"), "the Game API answers")
	var h: Dictionary = await R.eval("var s := 0\nfor i in 4:\n\ts += i\ns")
	check(h["ok"] and h["value"] == 6, "blocks, and the last expression's value: " + str(h))
	var k: Dictionary = await R.eval("var y = {\"a\": 1}\ny.a = 5")
	check(k["ok"] and k["value"] == null and (R.env["y"] as Dictionary)["a"] == 5, "an assignment gives nothing: " + str(k))
	check(str(R.workspace_code("var q: int = 3\nq")).contains("__env[\"q\"] = 3"), "a typed var: the workspace's")



## Shortcuts: Game's names (and its objects' members only one has) without Game.; a bare function called; open
## brackets closed.
func test_shortcuts() -> void:
	var R: GDScript = load("res://scripts/proteas/pt_run.gd")
	R.env.clear()
	var W := func(src: String) -> String: return str(R.workspace_code(src))
	check_eq(W.call("collisions()"), "return Game.collisions()", "collisions(): Game's")
	check_eq(W.call("collisions"), "return Game.collisions()", "collisions: called")
	check_eq(W.call("collisions("), "return Game.collisions()", "collisions(: closed")
	check_eq(W.call("Game.collisions"), "return Game.collisions()", "Game.collisions: called")
	check_eq(W.call("Game.collisions()"), "return Game.collisions()", "Game.collisions(): as it was")
	check_eq(W.call("say(\"hi\""), "return Game.say(\"hi\")", "say(\"hi\": closed")
	check_eq(W.call("Player.Credits += 5"), "Game.Player.Credits += 5", "an object without Game.")
	check_eq(W.call("Hull"), "return Game.Ship.Hull", "a member only the ship has")
	check_eq(W.call("Repair"), "return Game.Ship.Repair()", "a method only the ship has: called")
	check_eq(W.call("Ship.Repair"), "return Game.Ship.Repair()", "Ship.Repair: called")
	check(not W.call("Count").contains("Game."), "a member several have: left (%s)" % W.call("Count"))
	check_eq(W.call("var credits := 3\ncredits"), "__env[\"credits\"] = 3\nreturn __env[\"credits\"]", "your own name wins")
	check_eq(W.call("[1].map(func(say): return say)"), "return [1].map(func(say): return say)", "a parameter wins")
	check_eq(W.call("print(Vector3.UP)"), "return print(Vector3.UP)", "the engine's names stay")
	check(not R.shortcuts().has("Settings") and not R.shortcuts().has("print"), "an autoload / GDScript's names: never shortcuts")
	var r: Dictionary = await R.eval("credits")
	check(r["ok"] and r["value"] is int, "credits runs: " + str(r))
	R.env.clear()


func test_game_help_is_gdscript() -> void:
	var G: GDScript = load("res://scripts/proteas/pt_game.gd")
	for h: Array in G.HELP:
		var call := str(h[0])
		check(call.begins_with("Game.") and call.contains("("), "GDScript call syntax: " + call)
		var fn := call.trim_prefix("Game.").get_slice("(", 0)
		check(G.new().has_method(fn), "Game answers " + fn)


func test_cpc_compiles_beside() -> void:
	var path := DIR.path_join("hello.cpc")
	_write(path, "extends RefCounted\n\n\nfunc run() -> int:\n\treturn 6 * 7\n")
	var r: Dictionary = P.compile_cpc(path)
	check(r["error"] == "", str(r["error"]))
	var gd := DIR.path_join("hello.gd")
	check(FileAccess.file_exists(gd), "the .gd beside it")
	var text := FileAccess.get_file_as_string(gd)
	check(text.begins_with(P.HEADER_START) and text.contains("hello.cpc"), "a header line says where it came from")
	check(P.cpc_of(gd) == path, "the .gd knows its .cpc")
	check(P.translate("a\r\nb")["text"] == "a\nb", "translate: GDScript as it is")
	var R: GDScript = load("res://scripts/proteas/pt_run.gd")
	check(R.run_file(path) == 42, "runs")
	# saved again: compiled and reloaded into what's loaded
	var s: GDScript = load(gd)
	var o: Object = s.new()
	check(o.call("run") == 42, "loaded")
	_write(path, "extends RefCounted\n\n\nfunc run() -> int:\n\treturn 7\n")
	P.compile_cpc(path)
	var said := P.reload_into_game(tree, gd)
	check(said.begins_with("reloaded"), said)
	check(o.call("run") == 7, "the loaded script took the new code")
	var LL: GDScript = load("res://scripts/core/live_link.gd")
	check("cpc" in LL.WATCH_EXT, "LiveLink watches .cpc files (edited outside: compiled and reloaded)")
	expect_errors = ["nope_"]
	var errs: Array = R.check("extends RefCounted\nfunc f():\n\treturn nope_\n")
	check(not errs.is_empty() and int(errs[0][1]) == 3, "a syntax check finds the line: " + str(errs))


func _ide() -> Control:
	var ed: Control = (load("res://scenes/editor/proteas_editor.tscn") as PackedScene).instantiate()
	tree.root.add_child(ed)
	return ed


func _done(ed: Control) -> void:
	ed.call("revert_all")
	ed.queue_free()
	await tree.process_frame


func test_ide_project_tabs_structure() -> void:
	var ed := _ide()
	await tree.process_frame
	var files: Array = ed.call("project_files")
	check(files.has("res://scripts/proteas/pt_game.gd"), "the project tree lists the scripts (%d)" % files.size())
	var code: MorpheasCode = ed.get("code")
	check(code.current == "res://scripts/proteas/pt_game.gd", "it opens on the Game API")
	ed.call("open_file", "res://scripts/proteas/pt_run.gd")
	check(code.order.size() == 2 and code.current.ends_with("pt_run.gd"), "a second tab")
	ed.call("refresh_structure")
	var st: Array = ed.call("structure_of", code.current, code.text_of(code.current))
	check(st.any(func(m): return m[0] == "func" and m[1] == "eval"), "the structure lists eval")
	check(st.any(func(m): return m[0] == "class" and m[1] == "Catch"), "and the inner class")
	var root: TreeItem = (ed.get("structure") as Tree).get_root()
	check(root != null and root.get_child_count() > 0, "the structure view filled")
	# Code Insight: the file's members, the Game API, the engine's classes
	var c := code.edit()
	var mem: Array = code.members_of(code.current, c.text, "Game", 0)
	check(mem.any(func(m): return m[0] == "credits"), "Game. completes the Game API")
	var nd: Array = code.members_of(code.current, "var n := Node3D.new()\n", "n", 1)
	check(nd.any(func(m): return m[0] == "position"), "a typed local completes its class's members")
	var sig: String = code.call("call_at", "Game.give(", 10, code.current, c.text, 0)
	check(sig.begins_with("give(") and sig.contains("id"), "a parameter hint: " + sig)
	# find
	code.open_find(false)
	(code.get("_find") as LineEdit).text = "static func"
	var hits: Array = code.matches(code.text_of(code.current))
	check(hits.size() > 3, "find in the unit: %d" % hits.size())
	var ff: Array = ed.call("search_files", "func compile_cpc", "res://scripts/proteas")
	check(ff.any(func(h): return str(h[0]).ends_with("proteas.gd")), "find in files")
	await _done(ed)
	# the console's Proteas tab (its colours come from the IDE's script)
	var con: Control = load("res://scripts/ui/proteas_console.gd").new()
	tree.root.add_child(con)
	await con.call("run", "6 * 7")
	var cl: Array = con.get_script().get("lines")
	check(str(cl[-1]).contains("42"), "the REPL answers: " + str(cl[-1]))
	con.queue_free()


## The speed bar's Structure button hides the Structure (and the left column, when it's alone there - Morpheas's pane)
## and shows it again.
func test_ide_structure_toggle() -> void:
	var ed := _ide()
	await tree.process_frame
	var t := ed.find_child("StructureToggle", true, false) as Button
	check(t != null and t.toggle_mode and t.button_pressed and t.tooltip_text.begins_with("Structure"), "the Structure button, down")
	var sb := ed.find_child("SpeedBar", true, false)
	check(t != null and t.get_index() == sb.get_node("Saveall").get_index() + 1, "after Save all")
	var box := (ed.get("structure") as Tree).get_parent() as Control
	t.button_pressed = false
	check(not box.visible and ed.get("_left").visible, "hidden - the Project Manager kept")
	t.button_pressed = true
	check(box.visible, "shown again")
	await _done(ed)
	var pane: Control = load("res://scripts/editor/proteas_editor.gd").new()
	pane.set_meta("embedded", true)
	tree.root.add_child(pane)
	await tree.process_frame
	var t2 := pane.find_child("StructureToggle", true, false) as Button
	t2.button_pressed = false
	check(not (pane.get("_left") as Control).visible, "embedded: the left column goes with it")
	pane.call("show_structure", true)
	check((pane.get("_left") as Control).visible and t2.button_pressed, "and comes back, the button following")
	pane.queue_free()
	await tree.process_frame


## Peek Definition: the right-click menu's item (and Alt+F12) on a function's name opens a read-only box under the line with
## the function whole (its ## comments, its body); Open goes there; Esc closes it.
func test_ide_peek_definition() -> void:
	var ed := _ide()
	await tree.process_frame
	var code: MorpheasCode = ed.get("code")
	ed.call("open_file", "res://scripts/proteas/pt_run.gd")
	await tree.process_frame
	var c := code.edit()
	var PK: GDScript = load("res://scripts/editor/morpheas/code_peek.gd")
	var menu := c.get_menu()
	check(menu.get_item_index(PK.MENU_ID) >= 0, "Peek Definition in the right-click menu")
	var call_line := -1
	for i in c.get_line_count():
		if c.get_line(i).contains("_compile(") and not c.get_line(i).contains("func _compile"):
			call_line = i
			break
	check(call_line >= 0, "a call of _compile")
	c.set_caret_line(call_line)
	c.set_caret_column(c.get_line(call_line).find("_compile(") + 3)
	var hit: Array = PK.find_at_caret(code, c)
	check(hit.size() == 2 and int(hit[1]) > 0 and c.get_line(int(hit[1]) - 1).contains("func _compile"), "its definition found (%s)" % str(hit))
	menu.about_to_popup.emit()
	check(not menu.is_item_disabled(menu.get_item_index(PK.MENU_ID)), "enabled on a function's name")
	menu.id_pressed.emit(PK.MENU_ID)
	await tree.process_frame
	var p := c.get_node_or_null("Peek")
	check(p != null, "the peek box under the line")
	if p:
		var v := p.find_child("PeekCode", true, false) as CodeEdit
		check(v != null and not v.editable and v.get_line(0).strip_edges().begins_with("##") or v.get_line(0).contains("func _compile"), "the function from its comments (%s)" % v.get_line(0).left(60))
		check(v.text.contains("func _compile") and not v.text.contains("func _listen"), "the function whole, no more")
		var fl := -1
		for i in v.get_line_count():
			if v.get_line(i).contains("func _compile"):
				fl = i
		check(fl >= 0 and v.get_line_gutter_text(fl, 0) == str(hit[1]), "the file's line numbers (%s)" % (v.get_line_gutter_text(fl, 0) if fl >= 0 else "-"))
		check(p.position.y > c.get_rect_at_line_column(call_line, 0).position.y, "under its line")
		var got := []
		code.goto_requested.connect(func(pp, ll): got.append([pp, ll]), CONNECT_ONE_SHOT)
		(p.find_child("PeekOpen", true, false) as Button).pressed.emit()
		check(got.size() == 1 and int(got[0][1]) == int(hit[1]), "Open goes to it")
		await tree.process_frame
		check(c.get_node_or_null("Peek") == null, "and closes the box")
	c.set_caret_line(call_line)
	c.set_caret_column(c.get_line(call_line).find("_compile(") + 3)
	PK.peek_at_caret(code, c)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	check(code.key(esc) and c.get_node_or_null("Peek") == null, "Esc closes it")
	c.set_caret_line(0)
	c.set_caret_column(0)
	menu.about_to_popup.emit()
	await _done(ed)


func test_ide_new_unit_save_breakpoints() -> void:
	var ed := _ide()
	await tree.process_frame
	var dir := DIR.path_join("units")
	var p: String = ed.call("new_unit", dir, "my unit")
	check(p == dir.path_join("my_unit.cpc") and FileAccess.file_exists(p), "a new unit: " + p)
	check(FileAccess.file_exists(dir.path_join("my_unit.gd")), "compiled at once")
	var code: MorpheasCode = ed.get("code")
	check(code.current == p, "opened in a tab")
	var c := code.edit()
	c.text = c.text.replace("return Game.credits()", "return 40 + 2")
	check(ed.get("dirty") == true, "an edit: unsaved")
	check(ed.call("save") == true, "saved")
	check(FileAccess.get_file_as_string(dir.path_join("my_unit.gd")).contains("return 40 + 2"), "the .gd compiled again")
	check(ed.call("run_plain") == 42, "Run without debugging gives run()'s value")
	# breakpoints
	c.set_caret_line(8)
	ed.call("toggle_breakpoint")
	check(code.breakpoints_of(p) == [9], "a breakpoint on the caret's line: " + str(code.breakpoints_of(p)))
	ed.call("toggle_breakpoint")
	check(code.breakpoints_of(p).is_empty(), "and off again")
	# a syntax error: in the Messages, with its line
	expect_errors = ["Expected parameter name", "Expected"]
	c.text = c.text + "\nfunc broken(:\n"
	var errs: Array = ed.call("check_syntax")
	check(not errs.is_empty(), "a syntax error found")
	await _done(ed)


func test_ide_inspector_and_events() -> void:
	var ed := _ide()
	await tree.process_frame
	var probe := Node3D.new()
	probe.name = "ProteasProbe"
	tree.root.add_child(probe)
	var ins: Control = ed.get("inspector")
	ins.call("refresh_scene")
	ins.call("inspect", probe)
	var props: Array = ins.call("properties_of", probe)
	check(props.any(func(x): return x["name"] == "position"), "the inspector lists the properties")
	check(ins.call("set_value", "position", "Vector3(1, 2, 3)") == true and probe.position == Vector3(1, 2, 3), "a property set live")
	check(ins.call("set_value", "visible", "false") == true and not probe.visible, "a bool")
	var ev: Tree = ins.get("events")
	var names: Array = []
	for it in ev.get_root().get_children():
		names.append(str(it.get_metadata(0)))
	check("renamed" in names and "visibility_changed" in names, "Events lists the signals")
	# an event handler written into the open unit and connected
	var p: String = ed.call("new_unit", DIR.path_join("units"), "handlers")
	var fname: String = ed.call("generate_handler", probe, "renamed")
	check(fname == "_on_proteas_probe_renamed", fname)
	var code: MorpheasCode = ed.get("code")
	check(code.text_of(p).contains("func _on_proteas_probe_renamed() -> void:"), "the handler written")
	check(FileAccess.get_file_as_string(p.get_basename() + ".gd").contains("_on_proteas_probe_renamed"), "saved and compiled")
	check(probe.get_signal_connection_list("renamed").any(func(c): return (c["callable"] as Callable).get_method() == fname), "and connected")
	probe.queue_free()
	await _done(ed)


func test_book() -> void:
	var A: GDScript = load("res://scripts/ui/archive.gd")
	var books: Array = A.BOOKS.map(func(b): return b["id"])
	check("proteas" in books, "the Archive has the Proteas book")
	var arc: Control = A.new()
	var toc: Array = arc.call("contents", "proteas")
	check(toc.size() >= 4, "its chapters: " + str(toc.size()))
	arc.free()
	EditorDocs.use("res://data/docs/proteas.md")
	check(EditorDocs.body("pt-api-you").contains("Game.credits()"), "the Game API's page")
	EditorDocs.use(EditorDocs.FILE)


## Nothing of the old Smalltalk left in the game's code, data or docs.
func test_no_smalltalk_left() -> void:
	var bad: Array = []
	for root in ["res://scripts", "res://data/docs", "res://tests"]:
		_scan(root, bad)
	check(bad.is_empty(), "no Smalltalk / Pharo leftovers: " + ", ".join(bad))


func _scan(dir: String, bad: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if not f.get_extension() in ["gd", "md"] or f == "test_proteas.gd":
			continue
		var t := FileAccess.get_file_as_string(dir.path_join(f))
		for w in ["Smalltalk", "Pharo", "pt_read.gd", "pt_ph.gd", "System Browser"]:
			if t.contains(w):
				bad.append("%s (%s)" % [dir.path_join(f), w])
	for d in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(d), bad)


## The Object Inspector never writes a value out whole: a collection that holds itself (or a huge one) is its type and
## size - writing it out froze the game (2026-12-14).
func test_inspector_shows_collections_short() -> void:
	var I: GDScript = load("res://scripts/editor/proteas/pe_inspector.gd")
	var a: Array = [1, 2]
	a.append(a)
	var d := {"x": 1}
	d["self"] = d
	var t0 := Time.get_ticks_msec()
	check_eq(I.shown(a), "Array (3)", "an array holding itself: its size")
	check_eq(I.shown(d), "Dictionary (2)", "a dictionary holding itself: its size")
	check_eq(I.shown(PackedVector3Array([Vector3.ONE])), "PackedVector3Array (1)", "a packed array: its size")
	check_eq(I.shown(Vector3(1, 2, 3)), "Vector3(1, 2, 3)", "a plain value written out")
	check(Time.get_ticks_msec() - t0 < 100, "at once")
	a.clear()
	d.clear()
