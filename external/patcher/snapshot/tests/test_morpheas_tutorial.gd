extends TestCase
## Morpheas's tutorial on changing a character (morpheas_tutorial.gd, the header's TutorialButton): it opens and
## closes from the header; every step has a title, a text and a control to outline (found in Morpheas's UI);
## a step only counts when it's done (opening a character's code ticks the first, a colour typed the next, a part's line the next); its text is never under 14 px.

const SCENE := "res://scenes/editor/morpheas.tscn"
const TUT := "res://scripts/editor/morpheas/morpheas_tutorial.gd"


func _wait(cond: Callable, frames := 600) -> bool:
	for i in frames:
		if cond.call():
			return true
		await tree.process_frame
	return cond.call()


func _open() -> Control:
	Engine.set_meta("morpheas_auto_cage", false)   # (the generated parts kept: the ship's cages tested in test_ship_opens_as_cages)
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty())
	return m


func test_steps_and_their_controls() -> void:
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
	check(t.target_of("clip").name == "AnimBar", "the clip step outlines the motion bar")
	check(not t.is_done("colour") and not t.is_done("part") and not t.is_done("save"), "nothing done before you do it")
	for l: Label in t.find_children("*", "Label", true, false):
		check(l.get_theme_font_size("font_size") >= 14, "%s: text at 14 px or more" % l.name)
	# Doing the first step ticks it: the automaton's entry, its skin's code open.
	m.select(t.CHARACTER)
	await _wait(func(): return m._task < 0 and not m._want, 900)
	check(t.is_done("open"), "opening the automaton ticks step 1")
	var src := str(m.adapter.get("source", ""))
	check(src.ends_with("skins/automaton.gd") and m.code.current == src, "its skin's code shown (%s)" % src)
	check(not t.is_done("colour") and not t.is_done("part"), "opened, not yet changed")
	var c: CodeEdit = m.code.edit()
	var was := c.text
	c.text = was.replace("\"AUT_Armor\", \"#e8cc9c\"", "\"AUT_Armor\", \"#5a8fd0\"")
	check(t.is_done("colour") and not t.is_done("part"), "a colour typed in ticks the colour step")
	c.text = c.text.replace("\tdetail()\n", "\tdetail()\n\tk.bone(\"head\")\n\tk.box(\"MyCrest\", Vector3(0.02, 0.14, 0.07), Vector3(0, 0.02, 1.93), {\"mat\": \"red\"})\n")
	check(t.is_done("part"), "a maker's line added ticks the part step")
	check(not t.is_done("save"), "not saved: the save step waits")
	c.text = was   # (never saved: the game's skin untouched)
	m.code.revert(src)
	t.go(1)
	check(t.step == 1 and t.find_child("TutorialTitle", true, false).text == str(steps[1][1]), "Skip / go: the next step shown")
	t.close()
	check(not t.visible, "closed")
	check(m.toggle_tutorial() == t and t.visible and t.step == 1, "opened again where it was")
	m.free()
