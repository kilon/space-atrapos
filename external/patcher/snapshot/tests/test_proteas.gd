extends TestCase
## Proteas: the game's code editor in Talos (after Animation) - a browser of every GDScript file, the code editor,
## each file checked by GDScript's compiler, find in files, new scripts.

const SCENE := "res://scenes/editor/proteas.tscn"


func _wait(cond: Callable, frames := 300) -> bool:
	for i in frames:
		if cond.call():
			return true
		await tree.process_frame
	return cond.call()


func _open() -> Control:
	var p: Control = load(SCENE).instantiate()
	tree.root.add_child(p)
	return p


## On Talos's rail right after Animation, a scene of its own, Ctrl+7.
func test_on_the_rail_after_animation() -> void:
	var ids: Array = []
	for t in TalosNav.TOOLS:
		if t is Array:
			ids.append(t[0])
	check(ids.has("proteas") and ids.find("proteas") == ids.find("anim") + 1, "after Animation (%s)" % str(ids))
	check(TalosNav.SCENES.get("proteas", "") == SCENE and "proteas" in TalosNav.TOOL_IDS, "its own scene")
	check(TalosNav.PAGES.find("proteas") == 6, "Ctrl+7")
	EditorDocs.use(EditorDocs.FILE)
	check(FileAccess.get_file_as_string(EditorDocs.FILE).contains("## proteas |"), "its guide section")


## The browser lists the game's scripts by folder; the filter narrows it; a click opens one, checked.
func test_browser_opens_and_checks() -> void:
	var p := _open()
	await tree.process_frame
	var t: Tree = p._tree
	var files: Array = []
	var stack: Array = [t.get_root()]
	while not stack.is_empty():
		var it: TreeItem = stack.pop_back()
		for c in it.get_children():
			stack.append(c)
			if str(c.get_metadata(0)) != "":
				files.append(str(c.get_metadata(0)))
	check(files.size() > 300 and files.has("res://scripts/world/models/empire_hulls.gd"), "every script listed (%d)" % files.size())
	check(files.all(func(f): return str(f).ends_with(".gd")), "scripts only")
	p._filter.text = "empire hulls"
	p._fill_tree()
	var hit: TreeItem = null
	stack = [t.get_root()]
	var n := 0
	while not stack.is_empty():
		var it: TreeItem = stack.pop_back()
		for c in it.get_children():
			stack.append(c)
			if str(c.get_metadata(0)) != "":
				n += 1
				hit = c
	check(n >= 1 and n < 6 and hit != null and str(hit.get_metadata(0)).ends_with("empire_hulls.gd"), "the filter narrows it (%d)" % n)
	hit.select(0)
	check(p.code.current == "res://scripts/world/models/empire_hulls.gd", "a click opens it (%s)" % p.code.current)
	check(await _wait(func(): return p._check_task == null and p._problems.item_count > 0), "checked")
	check(p._problems.get_item_text(0).contains("no problems"), "no problems in it (%s)" % p._problems.get_item_text(0))
	# A broken edit: listed under the code.
	expect_errors = ["Parse Error", MorpheasCompile.SUFFIX]
	var c: CodeEdit = p.code.edit()
	c.set_line(c.get_line_count() - 1, c.get_line(c.get_line_count() - 1) + "\nfunc _broken( -> void:")
	p._check_now(p.code.current)
	check(await _wait(func(): return p._check_task == null), "checked again")
	check(not p._problems.get_item_text(0).contains("no problems"), "the error listed (%s)" % p._problems.get_item_text(0))
	check(p.dirty, "unsaved")
	p.code.revert()
	check(not p.dirty, "reverted: clean")
	# Find in files.
	p.find_in_files("class_name EmpireHulls")
	check(await _wait(func(): return p._find_task < 0), "searched")
	check(p._find_out.any(func(x): return str(x[0]).ends_with("empire_hulls.gd")), "find in files")
	check(await _wait(func(): return p._index_task < 0), "the index built")
	p.free()


## New script: made from the template beside the file shown, opened.
func test_new_script() -> void:
	var p := _open()
	await tree.process_frame
	var path := "res://tests/_proteas_new_test.gd"
	p.code.open_file("res://tests/test_proteas.gd")
	p.new_script("_proteas_new_test")
	var real := EditTarget.write_path(path)
	check(FileAccess.file_exists(real), "made")
	check(p.code.current == path and p.code.text_of(path) == Proteas.NEW_TEMPLATE, "opened, the template in it")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(real))
	p.free()
