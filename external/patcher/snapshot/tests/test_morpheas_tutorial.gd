extends TestCase
## Morpheas's tutorial on changing a character (morpheas_tutorial.gd, the header's TutorialButton): it opens and
## closes from the header; every step has a title, a text and a control to outline (found in Morpheas's UI);
## a step only counts when it's done (opening a character ticks the first); its text is never under 14 px;
## the header shows the model's actions (variants, save as) while a model of yours is open.

const SCENE := "res://scenes/editor/morpheas.tscn"
const TUT := "res://scripts/editor/morpheas/morpheas_tutorial.gd"
const ModelOverride := preload("res://scripts/world/models/model_override.gd")


func teardown() -> void:
	ModelOverride.dir = ModelOverride.DIR


func _wait(cond: Callable, frames := 600) -> bool:
	for i in frames:
		if cond.call():
			return true
		await tree.process_frame
	return cond.call()


func _open() -> Control:
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty())
	return m


func test_steps_and_their_controls() -> void:
	ModelOverride.dir = "user://test_tutorial_overrides/"   # (never the game's art/overrides)
	var m := await _open()
	check(await _wait(func(): return m.find_child("TutorialButton", true, false) != null, 60), "the header has the tutorial's button")
	var t: Node = m.toggle_tutorial()
	check(t != null and t.get_parent() == m and t.visible, "it opens over Morpheas")
	await tree.process_frame
	var steps: Array = (load(TUT) as GDScript).get_script_constant_map()["STEPS"]
	check(steps.size() >= 6, "its steps (%d)" % steps.size())
	for s: Array in steps:
		check(str(s[1]) != "" and str(s[2]).length() > 40, "%s: a title and a text" % s[0])
		var c: Control = t.target_of(str(s[0]))
		check(c != null and is_instance_valid(c), "%s: its control found (%s)" % [s[0], c])
	check(not t.is_done("open") and not t.is_done("variant") and not t.is_done("save"), "nothing done before you do it")
	for l: Label in t.find_children("*", "Label", true, false):
		check(l.get_theme_font_size("font_size") >= 14, "%s: text at 14 px or more" % l.name)
	# Doing the first step ticks it; the header shows the model's actions (the variants).
	var ed: Control = m.model.ed
	ed.open_now("res://art/player_3d/player.glb")
	await _wait(func(): return str(ed.path) == "res://art/player_3d/player.glb", 300)
	await tree.process_frame
	m.model.shown_tools()
	check(t.is_done("open"), "opening the automaton ticks step 1")
	check((m.find_child("ModelActions", true, false) as Control).visible and not (m.find_child("CodeActions", true, false) as Control).visible, "a model open: the header's actions are the model's (variants, save as)")
	check(t.target_of("variant").is_visible_in_tree(), "Add variant is on screen")
	t.go(1)
	check(t.step == 1 and t.find_child("TutorialTitle", true, false).text == str(steps[1][1]), "Skip / go: the next step shown")
	t.close()
	check(not t.visible, "closed")
	check(m.toggle_tutorial() == t and t.visible and t.step == 1, "opened again where it was")
	ed.dirty = false
	m.free()
