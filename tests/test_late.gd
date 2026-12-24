extends TestCase
## The start stays quick (scripts/core/late.gd): what the title stands on - the autoloads, the menu, its loading screens -
## never names the 3D world's classes, for naming one compiles all of it (6 MB of script) before the title can show.

const TITLE := ["scripts/ui/main_menu.gd", "scripts/ui/boot_veil.gd", "scripts/ui/load_backdrop.gd", "scripts/ui/boot.gd", "scripts/ui/load_screen.gd", "scripts/ui/title_work.gd",
	"scripts/ui/title_progress.gd", "scripts/ui/starfield.gd"]
const FILES_MAX := 100   # (76 when written)


func test_the_title_never_compiles_the_world() -> void:
	var cls := {}
	for c: Dictionary in ProjectSettings.get_global_class_list():
		cls[str(c["class"])] = str(c["path"]).trim_prefix("res://")
	var start: Array = TITLE.duplicate()
	for p: Dictionary in ProjectSettings.get_property_list():
		var n := str(p["name"])
		if n.begins_with("autoload/"):
			var path := str(ProjectSettings.get_setting(n)).trim_prefix("*").trim_prefix("res://")
			cls[n.trim_prefix("autoload/")] = path
			start.append(path)
	var word := RegEx.create_from_string("(?<![.\\w])[A-Z]\\w+")
	var pre := RegEx.create_from_string("preload\\(\"res://([^\"]+\\.gd)\"")
	var text := RegEx.create_from_string("\"(\\\\.|[^\"\\\\\\n])*\"")
	var note := RegEx.create_from_string("#[^\\n]*")
	var from := {}
	var todo: Array = start.duplicate()
	while not todo.is_empty():
		var f: String = todo.pop_back()
		var src := FileAccess.get_file_as_string("res://" + f)
		var names: Array = pre.search_all(src).map(func(m): return m.get_string(1))
		for m in word.search_all(note.sub(text.sub(src, "\"\"", true), "", true)):
			if cls.has(m.get_string()):
				names.append(cls[m.get_string()])
		for n: String in names:
			if n != f and not from.has(n) and n.begins_with("scripts/"):
				from[n] = f
				todo.append(n)
	for heavy: String in ["scripts/world/space/cosmos.gd", "scripts/world/game/cosmos_game.gd", "scripts/world/space/planet_shape.gd", "scripts/world/models/empire_kit.gd",
			"scripts/world/life/cosmos_town.gd", "scripts/world/models/cosmos_warm.gd"]:
		check(not from.has(heavy), "%s is compiled before the title: named by %s (ask late.gd for it)" % [heavy, from.get(heavy, "")])
	check(from.size() < FILES_MAX, "%d scripts before the title (%d at the most)" % [from.size(), FILES_MAX])


func test_every_late_class_is_there() -> void:
	var late: GDScript = load("res://scripts/core/late.gd")
	for n: String in late.PATHS:
		check(ResourceLoader.exists(late.PATHS[n]) and late.of(n) != null, "late.gd: %s" % n)
	for p: String in late.ORDER:
		check(ResourceLoader.exists(p), "late.gd: %s" % p)
