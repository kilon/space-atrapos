extends TestCase
## The docs books (data/docs/*.md, the Archive): their pages' format - paragraphs justified with the first line
## indented, lists hanging, lines 1.5 apart - and their live examples (DocExample): every `::asset` names an asset
## Morpheas can build, every `::source` a function that's in its file now, every `::demo` one the game draws, every
## ```proteas block compiles - so a page never shows a broken example after the code moves on.

const BOOKS := ["res://data/docs/game.md", "res://data/docs/tutorial.md", "res://data/docs/editor.md",
	"res://data/docs/proteas.md", "res://data/docs/devnotes.md"]
const EX := "res://scripts/ui/doc_example.gd"


func test_paragraphs_justified_indented_lists_hang() -> void:
	var bb := EditorDocs.to_bbcode("A paragraph of **words**.\n- one\n- two\nAnother `code` one.")
	check(bb.contains("[p align=fill]" + EditorDocs.INDENT + "A paragraph of [b]words[/b].[/p]"), "a paragraph: justified, its first line indented: %s" % bb)
	check(bb.contains("[ul bullet=•]one\ntwo[/ul]"), "a list: its items under one bullet list (lines hang): %s" % bb)
	check(bb.contains("[code]code[/code]"), "code spans kept")


func test_blocks_split_text_and_examples() -> void:
	var md := "Text before.\n::asset minoan_ship emp=minoa | Your ship\n```proteas\nGame.credits()\n```\n~ Run it\nText after."
	var b := EditorDocs.blocks_of(md)
	check_eq(b.size(), 4, "text, example, code, text: %s" % str(b))
	check_eq(b[1].get("ex"), "asset", "an example line")
	check_eq(b[1].get("args"), ["minoan_ship", "emp=minoa"], "its arguments")
	check_eq(b[1].get("caption"), "Your ship", "its caption")
	check_eq(b[2].get("lang"), "proteas", "a fenced block's language")
	check_eq(b[2].get("caption"), "Run it", "a code block's caption (~ line)")


func test_source_excerpt_reads_the_file() -> void:
	var t: String = load(EX).excerpt("res://scripts/ui/neon_cursor.gd", "use")
	check(t.contains("static func use(") and t.contains("set_custom_mouse_cursor"), "a function read from its file")
	check(not t.contains("static func image("), "only that function")


## Every example in every book is one the game can show now.
func test_every_example_is_real() -> void:
	var bad: Array = []
	var n := 0
	var R: GDScript = load("res://scripts/proteas/pt_run.gd")
	var demos: Dictionary = (load(EX) as GDScript).get_script_constant_map()["DEMOS"]
	for f in BOOKS:
		if not FileAccess.file_exists(f):
			continue
		EditorDocs.use(f)
		for id in EditorDocs.ids():
			for blk: Dictionary in EditorDocs.blocks(id):
				var where := "%s %s" % [f.get_file(), id]
				var args: Array = blk.get("args", [])
				match str(blk.get("ex", "")):
					"asset":
						n += 1
						if args.is_empty() or load(EX).adapter(str(args[0])).is_empty():
							bad.append("%s: no asset %s" % [where, str(args)])
					"source":
						n += 1
						if args.size() < 2 or load(EX).excerpt(str(args[0]), str(args[1])) == "":
							bad.append("%s: no function %s" % [where, str(args)])
					"demo":
						n += 1
						if args.is_empty() or not demos.has(str(args[0])):
							bad.append("%s: no demo %s" % [where, str(args)])
					"gui":
						n += 1   # its screen and elements: test_gui_elements_found
						if args.is_empty():
							bad.append("%s: a gui with no screen" % where)
					"":
						if str(blk.get("lang", "")) == "proteas":
							n += 1
							var gd: String = R.HEAD + "\n".join(Array(R.workspace_code(str(blk["code"])).split("\n")).map(func(l): return "\t" + l)) + "\n\treturn null\n"
							var made: Array = R._compile(gd)
							if made[0] == null:
								bad.append("%s: Proteas doesn't compile: %s" % [where, made[1]])
					var other:
						n += 1
						bad.append("%s: no example kind \"%s\"" % [where, other])
	EditorDocs.use(EditorDocs.FILE)
	print("  docs examples: %d" % n)
	check(bad.is_empty(), "every example real:\n" + "\n".join(bad))


## The docs' 3D models are kept, the last KEEP shown (DocWarm): a view gets a copy - the same meshes, nothing built
## twice - and the least recently shown is let go past KEEP (so many kept filled the renderer's instance buffer).
func test_models_kept_the_last_few() -> void:
	var W: GDScript = load("res://scripts/ui/doc_warm.gd")
	var keep: int = W.get_script_constant_map()["KEEP"]
	var was_models: Dictionary = W.models.duplicate()
	var was_order: Array = W.order.duplicate()
	W.models.clear()
	W.order.clear()
	var mesh := BoxMesh.new()
	for i in keep + 3:
		var m := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		m.add_child(mi)
		W.models["m%d" % i] = m
		W.order.append("m%d" % i)
	W._trim()
	check_eq(W.order.size(), keep, "the last %d kept" % keep)
	check(not W.models.has("m0") and W.models.has("m%d" % (keep + 2)), "the oldest let go, the newest kept")
	var c: Node3D = W.copy(["m3"])
	check(c != null and c != W.models["m3"], "a view gets a copy")
	check((c.get_child(0) as MeshInstance3D).mesh == mesh, "its mesh shared - nothing built twice")
	check_eq(W.order[-1], "m3", "shown now: kept longest")
	c.free()
	for m in W.models.values():
		m.free()
	W.models = was_models
	W.order = was_order


## Every `::gui` of every book names a screen the game can show and elements that are on it (each found at least once):
## the live screens made as the docs make them (DocGui), the Talos stills too.
func test_gui_elements_found() -> void:
	var G: GDScript = load("res://scripts/ui/doc_gui.gd")
	var wanted := {}   # screen key -> {element: where}
	for f in BOOKS:
		if not FileAccess.file_exists(f):
			continue
		for line in FileAccess.get_file_as_string(f).split("\n"):
			if not line.begins_with("::gui "):
				continue
			var w: Array = G.words(Array(line.substr(6).split("|", true, 1)[0].strip_edges().split(" ", false)))
			if w.is_empty():
				continue
			var key := str(w[0])
			if not wanted.has(key):
				wanted[key] = {}
			for e in w.slice(1):
				wanted[key][str(e)] = f.get_file()
	var bad: Array = []
	for key: String in wanted:
		if not G.SCREENS.has(key.get_slice(":", 0)):
			bad.append("no screen %s" % key)
			continue
		var found := func(e: String) -> bool: return false
		if G.is_still(key):
			var st: Dictionary = G.still(tree, key)
			var t0 := Time.get_ticks_msec()
			while st.is_empty() and Time.get_ticks_msec() - t0 < patience(60000):
				await tree.process_frame
				st = G.still(tree, key)
			if st.is_empty():
				bad.append("%s: its still never made" % key)
				continue
			found = func(e: String) -> bool: return not G.find_in(st["items"], e).is_empty()
		else:
			var vp: SubViewport = G.viewport(tree, key)
			for i in 12:
				await tree.process_frame
			found = func(e: String) -> bool: return not G.find(vp, e).is_empty()
		for e: String in wanted[key]:
			if not found.call(e):
				bad.append("%s (%s): no %s on it" % [key, wanted[key][e], e])
	print("  gui screens: %d" % wanted.size())
	check(bad.is_empty(), "every ::gui element on its screen:\n" + "\n".join(bad))
	var dw := tree.root.get_node_or_null("DocWarm")
	if dw:
		dw.queue_free()
	await tree.process_frame


## The HUD screen (`hud:flight`, `hud:foot`) is made of the game's parts on a stand-in world: it draws, registers the drawn
## parts' regions, and leaves the game's own state alone (the event log's history, the tutorial's state, the groups the game
## looks things up by).
func test_hud_screen_leaves_the_game_alone() -> void:
	var G: GDScript = load("res://scripts/ui/doc_gui.gd")
	var lines: Array[String] = GameLog._lines.duplicate()
	var had_tutor: bool = CosmosGame.extra.has("tutor")
	var groups := ["event_log", "player", "player_data", "cam_solid"]
	var before := groups.map(func(g): return tree.get_nodes_in_group(g).size())
	for key: String in ["hud:flight", "hud:foot"]:
		var vp: SubViewport = G.viewport(tree, key)
		for i in 40:
			await tree.process_frame
		var reg: Dictionary = vp.get_node("Screen").get_meta("regions", {})
		var want: Array = ["Compass", "Sights"] if key == "hud:foot" else ["Compass", "Sights", "VEL", "ALT", "Readout", "Minimap", "MinimapRange"]
		for n: String in want:
			check(reg.has(n) and (reg[n] as Rect2).size.x > 10.0, "%s: region %s" % [key, n])
		for n: String in ["HealthGauge", "EventLog", "InventoryButton", "MapButton", "TutorialButton", "TutorialPanel", "Message"] + (["Toolbar"] if key == "hud:foot" else []):
			check(not G.find(vp, n).is_empty(), "%s: control %s" % [key, n])
	check(GameLog._lines == lines, "the event log's history untouched")
	check(CosmosGame.extra.has("tutor") == had_tutor, "the tutorial's state untouched")
	var now := groups.map(func(g): return tree.get_nodes_in_group(g).size())
	check(now == before, "the game's groups untouched: %s -> %s" % [before, now])
	var dw := tree.root.get_node_or_null("DocWarm")
	if dw:
		dw.queue_free()
	await tree.process_frame
