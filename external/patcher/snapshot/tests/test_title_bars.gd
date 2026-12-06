extends TestCase
## The title screen's corners: the background work bar (lower left - TitleWork) and the version and to-do bars
## (right - TitleProgress).


func test_version_is_the_open_one() -> void:
	var v := TitleProgress.version()
	check(not v.is_empty(), "a version found in data/patches")
	var open := ""
	for f in DirAccess.get_files_at("res://data/patches"):
		if f.begins_with("version_"):
			var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/patches/" + f))
			if j.get("open", false):
				open = str(j.id)
				check_eq(int(v.count), (j.patches as Array).size(), "its patch count")
				check_eq(str(v.patch), str(j.patches[-1]), "its newest patch")
	if open != "":
		check_eq(str(v.id), open, "the open version shown")
	check(str(v.patch_title) != "", "the newest patch's title read from its file")
	check(int(v.count) <= TitleProgress.VERSION_SIZE, "no more than %d patches a version" % TitleProgress.VERSION_SIZE)


func test_todo_items_count_their_steps() -> void:
	var items := TitleProgress.todo()
	check(not items.is_empty(), "data/todo.json has items")
	for it: Dictionary in items:
		check(str(it.title) != "", "an item has a title")
		check(int(it.total) > 0, "%s has steps" % it.title)
		check(int(it.done) <= int(it.total), "%s: done no more than all" % it.title)


func test_panel_builds_with_a_bar_each() -> void:
	var p := TitleProgress.new()
	tree.root.add_child(p)
	var bars := p.find_children("*", "ProgressBar", true, false)
	check_eq(bars.size(), 1 + TitleProgress.todo().size(), "a bar for the version and one for each to-do item")
	for l: Label in p.find_children("*", "Label", true, false):
		check(l.get_theme_font_size("font_size") >= Settings.MIN_FONT, "text never under %d px: %s" % [Settings.MIN_FONT, l.text])
	p.free()


func test_work_bar_hides_when_idle() -> void:
	var w := TitleWork.new()
	tree.root.add_child(w)
	var jobs := w.jobs()
	check_eq(w.visible, not jobs.is_empty(), "shown only while something is at work")
	for j: Array in jobs:
		check(int(j[2]) <= int(j[3]) or int(j[3]) == 0, "%s: done no more than all" % j[1])
	w.free()
