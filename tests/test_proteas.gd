extends TestCase
## Proteas: GDScript <-> Proteas line for line, .cpc compiling, saving an edited view back, the REPL.

const P := preload("res://scripts/proteas/proteas.gd")


func _round(gd: String) -> void:
	var r: Dictionary = P.to_pt(gd)
	check(r["error"] == "", "converts whole: " + str(r["error"]))
	check(int(r["raw"]) == 0, "no lines kept as GDScript in:\n" + str(r["text"]))
	var back: Dictionary = P.to_gd(r["text"])
	check(back["error"] == "", "reads back: " + str(back["error"]))
	check(P.same_code(back["text"], gd), "the same GDScript again:\n%s\n---\n%s" % [back["text"], gd])
	check(str(r["text"]).count("\n") == gd.count("\n"), "a line for a line")


func test_syntax_round_trips() -> void:
	_round("extends Node\n## doc\nconst A := 1\nvar b: int = 2\nsignal hit(n: int)\nenum E { X, Y = 2 }\n\n\nfunc f(a, c: float = 1.0) -> int:\n\tvar d := [1, 2]\n\tif a > 1:\n\t\treturn 1\n\telif a < 0:\n\t\treturn -1\n\telse:\n\t\tpass\n\tfor x in d:\n\t\tprint(x)\n\twhile c > 0:\n\t\tc -= 1\n\tmatch a:\n\t\t1, 2:\n\t\t\treturn 3\n\t\t_:\n\t\t\treturn 4\n\treturn {\"k\": Vector3(1, 2, 3)}\n")
	_round("extends RefCounted\n\n\nstatic func g(xs: Array) -> Array:\n\treturn xs.map(func(v): return v * 2).filter(func(v): return v > 2)\n")
	_round("extends Node\nvar view: Control:\n\tset(v):\n\t\tview = v\n\t\tadd_child(v)\n\tget:\n\t\treturn view\nvar e := true: set = set_e\n\n\nfunc set_e(v: bool) -> void:\n\te = v\n")
	_round("extends Node\n\n\nfunc h() -> void:\n\tvar t := 1; var u := 2\n\tif t == 1 \\\n\t\t\tand u == 2:\n\t\tpass\n\tvar s := \"\"\"Doc \"string\"\nhere\"\"\"\n\tprint(\"it's\", &\"name\", ^\"path\", $Node, %Unique)\n")
	_round("extends Node\n\n\nclass Inner extends RefCounted:\n\tvar x := 1\n\n\tfunc y() -> int:\n\t\treturn (x + 1) * 2\n")


func test_proteas_reads_as_documented() -> void:
	var r: Dictionary = P.to_gd("f: a with: b <int> ^<int> [\n\t| c := a + b |\n\tc > 2 ifTrue: [ ^c ] ifFalse: [ ^0 ] ]\n")
	check(r["error"] == "", str(r["error"]))
	var t: String = r["text"]
	check(t.contains("func f(a, b: int) -> int:"), t)
	check(t.contains("var c := a + b"), t)
	check(t.contains("if c > 2:"), t)
	# keyword names after the first are the reader's: GDScript passes the arguments in order
	var r2: Dictionary = P.to_gd("go [ Game give: 'ore' count: 5 ]\n")
	check(str(r2["text"]).contains("Game.give(\"ore\", 5)"), str(r2["text"]))


func test_save_keeps_untouched_lines() -> void:
	var gd := "extends Node\nvar a = 1   # one\n\n\nfunc f():\n\treturn  a\n"
	var pt: String = P.to_pt(gd)["text"]
	var edited := pt.replace("^a", "^a + 1")
	var r: Dictionary = P.save_gd(gd, pt, edited)
	check(r["error"] == "", str(r["error"]))
	var lines: PackedStringArray = str(r["text"]).split("\n")
	check(lines[1] == "var a = 1   # one", "an untouched line kept as written: " + lines[1])
	check(lines[5].strip_edges() == "return a + 1", "the edited line compiled: " + lines[5])


func test_cpc_compiles_beside() -> void:
	var dir := "user://proteas_test"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("hello.cpc")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("<extends: RefCounted>\n\nrun ^<int> [\n\t^6 * 7 ]\n")
	f.close()
	var r: Dictionary = P.compile_cpc(path)
	check(r["error"] == "", str(r["error"]))
	check(FileAccess.file_exists(dir.path_join("hello.gd")), "the .gd beside it")
	var R: GDScript = load("res://scripts/proteas/pt_run.gd")
	check(R.run_file(path) == 42, "runs")


func test_repl() -> void:
	var R: GDScript = load("res://scripts/proteas/pt_run.gd")
	R.env.clear()
	var a: Dictionary = await R.eval("3 + 4")
	check(a["ok"] and a["value"] == 7, str(a))
	var b: Dictionary = await R.eval("| x := 10 |\nx * 2")
	check(b["ok"] and b["value"] == 20, str(b))
	var c: Dictionary = await R.eval("x := x + 1.\nx")
	check(c["ok"] and c["value"] == 11, "a workspace variable lasts: " + str(c))
	var d: Dictionary = await R.eval("{1. 2. 3} map: [:v | ^v * x]")
	check(d["ok"] and d["value"] == [11, 22, 33], str(d))
	var e: Dictionary = await R.eval("1 +")
	check(not e["ok"] and e["error"] != "", "an error said: " + str(e))
	var g: Dictionary = await R.eval("Game help")
	check(g["ok"] and str(g["value"]).contains("Game credits"), "the Game API answers")


func test_blocks() -> void:
	var E: GDScript = load("res://scripts/editor/proteas_editor.gd")
	var b: Array = E.blocks_of("<extends: Node>\n\n| a := 1 |\n| b := 2 |\n\n\"# does f\"\nf [\n\t^a ]\n\ng: x [\n\t^x ]\n")
	check(b.size() == 4, "class, state, f, g: " + str(b))
	check(str(b[1][2]) == "State" and int(b[1][0]) == 2 and int(b[1][1]) == 3, str(b[1]))
	check(str(b[2][2]) == "f" and int(b[2][0]) == 5 and int(b[2][1]) == 7, "the comment above with its method: " + str(b[2]))
	check(str(b[3][2]) == "g:", str(b[3]))


func test_editor_and_console_open() -> void:
	var ed: Control = (load("res://scenes/editor/proteas_editor.tscn") as PackedScene).instantiate()
	tree.root.add_child(ed)
	await tree.process_frame
	ed.call("open_file", "res://scripts/proteas/pt_game.gd")
	var g: Array = ed.call("gd_now")
	check(str(g[1]) == "", "the view compiles: " + str(g[1]))
	check(P.same_code(str(g[0]), FileAccess.get_file_as_string("res://scripts/proteas/pt_game.gd")), "and gives the file back")
	check((ed.get("_blocks") as Array).size() > 10, "blocks found")
	ed.queue_free()
	var con: Control = load("res://scripts/ui/proteas_console.gd").new()
	tree.root.add_child(con)
	await con.call("run", "6 * 7")
	var lines: Array = con.get_script().get("lines")
	check(str(lines[-1]).contains("42"), "the REPL answers: " + str(lines[-1]))
	con.queue_free()


func test_book() -> void:
	var A: GDScript = load("res://scripts/ui/archive.gd")
	var books: Array = A.BOOKS.map(func(b): return b["id"])
	check("proteas" in books, "the Archive has the Proteas book")
	var arc: Control = A.new()
	var toc: Array = arc.call("contents", "proteas")
	check(toc.size() >= 4, "its chapters: " + str(toc.size()))
	arc.free()
	EditorDocs.use("res://data/docs/proteas.md")
	check(EditorDocs.body("pt-api-you").contains("Game credits"), "the Game API's page")
	EditorDocs.use(EditorDocs.FILE)
	# every Game message the book names is in Game's own list
	var G: GDScript = load("res://scripts/proteas/pt_game.gd")
	for h: Array in G.HELP:
		var sel := str(h[0]).trim_prefix("Game ").get_slice(":", 0).get_slice(" ", 0)
		check(G.new().has_method(sel) or sel == "help", "Game answers " + sel)


static func _files(d: String, out: Array) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd"):
			out.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_files(d.path_join(s), out)


## Every 25th script of the game shown in Proteas (the whole codebase takes minutes): each converts, under 5% of its
## lines kept as GDScript, and the view compiles back to the very same GDScript.
func test_codebase_sample() -> void:
	var files: Array = []
	_files("res://scripts", files)
	files.sort()
	var lines := 0
	var raw := 0
	for k in range(0, files.size(), 25):
		var src := FileAccess.get_file_as_string(files[k])
		var r: Dictionary = P.to_pt(src)
		check(r["error"] == "", "%s converts: %s" % [files[k], r["error"]])
		var back: Dictionary = P.to_gd(r["text"])
		check(back["error"] == "" and P.same_code(back["text"], src), "%s compiles back the same" % files[k])
		lines += src.count("\n")
		raw += int(r["raw"])
	check(raw * 20 < lines, "under 5%% kept as GDScript: %d of %d" % [raw, lines])
