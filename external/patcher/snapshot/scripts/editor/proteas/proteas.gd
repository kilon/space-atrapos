class_name Proteas
extends Control
## Proteas: the game's own code, edited (a Talos tool, after Animation). Left, a browser of every GDScript file
## of the game (its folders, a filter); in the middle the code editor (MorpheasCode: files as tabs, outline, find /
## replace, completion and go to definition across the game - GdIndex -, comment toggle, several carets); under it the
## problems (each file checked by GDScript's own compiler as you type - MorpheasCompile, on a worker - marked in the
## gutter and listed) and find in files. Save (Ctrl+S) writes it - into the game, or the mod being made (EditTarget) -
## and the running game hot reloads it (LiveLink). New script makes one from a template.

const ACCENT := Color(0.55, 0.85, 1.0)
## Where the browser looks for scripts (the game's own - not the tools' outside Godot, not the 2D backup).
const ROOTS := ["res://scripts", "res://tests", "res://tools"]
const NEW_TEMPLATE := "extends RefCounted\n## What this script is for.\n\n\nfunc _init() -> void:\n\tpass\n"
const CHECK_AFTER := 0.6   # (seconds after the last key: the file checked)

var embedded := false
var code: MorpheasCode
var index := GdIndex.new()
var dirty: bool:
	get:
		return code != null and code.any_dirty()
var _tree: Tree
var _filter: LineEdit
var _problems: ItemList
var _find: LineEdit
var _find_results: ItemList
var _dock: TabContainer
var _note: Label
var _index_task := -1
var _find_task := -1
var _find_out: Array = []
var _check_task: MorpheasCompile.Task
var _check_path := ""
var _check_text := ""
var _typed := -1.0


## (The header's Undo / Redo - TalosNav) The open file's own history (its code editor's).
func undo_steps() -> Array:
	var c: CodeEdit = code.edit() if code else null
	return ["typing" if c and c.has_undo() else null, "typing" if c and c.has_redo() else null]


func undo() -> void:
	var c: CodeEdit = code.edit() if code else null
	if c:
		c.undo()


func redo() -> void:
	var c: CodeEdit = code.edit() if code else null
	if c:
		c.redo()


func _ready() -> void:
	_build()
	var ix := index
	_index_task = WorkerThreadPool.add_task(func(): ix.build(), false, "proteas index")
	_fill_tree()


func _build() -> void:
	var col: VBoxContainer
	if embedded:
		col = VBoxContainer.new()
		col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(col)
	else:
		col = TalosNav.wrap(UI.modal(self, ACCENT, Vector2.ZERO, true), "proteas", func(id): TalosNav.go(get_tree(), id, guard))
	col.add_theme_constant_override("separation", 4)
	var hd: Array = TalosNav.header("PROTEAS", "", ACCENT)
	var header: HBoxContainer = hd[0]
	header.name = "Header"
	header.add_theme_constant_override("separation", 4)
	_note = hd[1]
	header.add_child(_icon("New script", "new", Keybinds.ref("talos_new"), "A new GDScript file in the folder of the file shown (or scripts/): named, made from a\nsmall template, opened here.", new_script))
	header.add_child(_icon("Revert", "reload", "", "Drops the unsaved edits of the file shown: back to it as saved.", func(): if code.current != "": code.revert(); _say("reverted")))
	header.add_child(_icon("Check", "accept", "", "Checks the file shown with GDScript's own compiler now (it's checked as you type too):\nits problems marked in the gutter and listed under the code.", func(): _check_now(code.current)))
	var sv := UI.button("", save, 14)
	EditorIcons.dress(sv, "save", EditorIcons.tip("Save", Keybinds.ref("talos_save"), "Writes the file shown - into the game, or your mod in the Mod Editor. The running game\nhot reloads it."), "Save")
	sv.focus_mode = FOCUS_NONE
	header.add_child(EditorIcons.compact(sv, 6))
	col.add_child(header)
	_add_cyclops_button(header)
	var split := HSplitContainer.new()
	split.name = "Split"
	split.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(split)
	# The browser: every script of the game, by folder.
	var left := VBoxContainer.new()
	left.name = "Browser"
	left.custom_minimum_size.x = 260
	left.add_theme_constant_override("separation", 4)
	split.add_child(left)
	_filter = LineEdit.new()
	_filter.name = "Filter"
	_filter.placeholder_text = "Find a script..."
	_filter.add_theme_font_size_override("font_size", 14)
	_filter.clear_button_enabled = true
	EditorIcons.compact_field(_filter)
	_filter.tooltip_text = EditorIcons.tip("Find a script", "", "Narrows the browser to the scripts whose path has these words.")
	_filter.text_changed.connect(func(_t): _fill_tree())
	left.add_child(_filter)
	_tree = Tree.new()
	_tree.name = "Files"
	_tree.hide_root = true
	_tree.size_flags_vertical = SIZE_EXPAND_FILL
	_tree.add_theme_font_size_override("font_size", 14)
	_tree.set_meta("tip_on_tab", true)
	_tree.item_activated.connect(_open_selected)
	_tree.item_selected.connect(_open_selected)
	left.add_child(_tree)
	# The code over the problems and find in files.
	var right := VSplitContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	split.add_child(right)
	code = MorpheasCode.new()
	code.name = "Code"
	code.index = index
	code.ensure_built()
	code.size_flags_vertical = SIZE_EXPAND_FILL
	code.size_flags_stretch_ratio = 3.0
	code.edited.connect(func(_p): _typed = 0.0)
	code.saved.connect(_on_saved)
	code.shown.connect(func(p): _say(p.trim_prefix("res://")))
	code.goto_requested.connect(func(p, l): code.open_file(p, l))
	right.add_child(code)
	_dock = TabContainer.new()
	_dock.name = "Dock"
	_dock.custom_minimum_size.y = 160
	_dock.add_theme_font_size_override("font_size", 14)
	right.add_child(_dock)
	_problems = ItemList.new()
	_problems.name = "Problems"
	_problems.tooltip_text = EditorIcons.tip("Problems", "", "What GDScript's compiler finds wrong in the file shown - click one to go to its line.")
	_problems.add_theme_font_size_override("font_size", 14)
	_problems.item_clicked.connect(func(i, _a, _b): _goto(_problems.get_item_metadata(i)))
	_dock.add_child(_problems)
	_dock.set_tab_tooltip(0, EditorIcons.tip("Problems", "", "What GDScript's compiler finds wrong in the file shown - click one to go to its line."))
	var search := VBoxContainer.new()
	search.name = "Search"
	_find = LineEdit.new()
	_find.name = "FindInFiles"
	_find.placeholder_text = "Find in files"
	_find.add_theme_font_size_override("font_size", 14)
	_find.tooltip_text = EditorIcons.tip("Find in files", Keybinds.ref("code_find_files"), "Searches every script and shader of the game (Enter). Click a result to open it there.")
	_find.text_submitted.connect(find_in_files)
	search.add_child(_find)
	_find_results = ItemList.new()
	_find_results.name = "Results"
	_find_results.size_flags_vertical = SIZE_EXPAND_FILL
	_find_results.add_theme_font_size_override("font_size", 14)
	_find_results.item_clicked.connect(func(i, _a, _b): _goto(_find_results.get_item_metadata(i)))
	search.add_child(_find_results)
	_dock.add_child(search)
	_dock.set_tab_tooltip(1, EditorIcons.tip("Search", Keybinds.ref("code_find_files"), "Find in files: every script and shader of the game."))
	if not embedded:
		UI.scale_fonts(col, "menu", 1.15)


func _icon(title: String, icon: String, keys: String, help: String, cb: Callable) -> Button:
	var b := UI.button("", cb, 14)
	b.name = title.replace(" ", "")
	return EditorIcons.small(b, icon, EditorIcons.tip(title, keys, help))


## Cyclops's eye at the header's right end: the file shown explained, block by block.
func _add_cyclops_button(header: HBoxContainer) -> void:
	set_meta("cy_button", true)
	if header == null:
		return
	var old := header.find_child("CyclopsButton", false, false)
	if old is CyEye:
		return
	if old:
		old.free()
	CyEye.install(header, "A guided tour of the file shown: what each block is for, how it runs, why it matters and how to\nchange it - with pictures you can click. Try your own code beside it: it's checked as you type, the file stays untouched.",
		toggle_cyclops)


## Cyclops on (its panel over the code, the file read-only, its lesson read) or off.
func cyclops() -> Cyclops:
	return Cyclops.of(self)


func toggle_cyclops(on: bool) -> void:
	Cyclops.switch(self, on)


func _say(t: String) -> void:
	if _note:
		_note.text = t


# --- The browser ---------------------------------------------------------------------------

## Every script of the game (ROOTS), by folder - narrowed by the filter's words.
func _fill_tree() -> void:
	_tree.clear()
	var root := _tree.create_item()
	var words: Array = Array(_filter.text.to_lower().split(" ", false))
	for r in ROOTS:
		var files: Array = []
		_walk(r, files)
		files = files.filter(func(p): return words.all(func(w): return str(p).to_lower().contains(w)))
		if files.is_empty():
			continue
		var folders := {r: _folder(root, r.trim_prefix("res://"), r)}
		for p in files:
			var dir := str(p).get_base_dir()
			var parent: TreeItem = _folder_for(folders, dir, r)
			var it := _tree.create_item(parent)
			it.set_text(0, str(p).get_file())
			it.set_metadata(0, p)
			it.set_icon(0, EditorIcons.get_icon("text"))
			it.set_tooltip_text(0, EditorIcons.tip(str(p).get_file(), "click", "%s\nClick: open it in the editor." % p))
	if words.is_empty():
		for c in root.get_children():
			c.collapsed = c.get_text(0) != "scripts"


func _folder(parent: TreeItem, label: String, path: String) -> TreeItem:
	var it := _tree.create_item(parent)
	it.set_text(0, label)
	it.set_metadata(0, "")
	it.set_icon(0, EditorIcons.get_icon("open"))
	it.set_tooltip_text(0, EditorIcons.tip(label, "", "%s - its scripts and folders." % path))
	it.set_selectable(0, false)
	return it


func _folder_for(folders: Dictionary, dir: String, root_path: String) -> TreeItem:
	if folders.has(dir):
		return folders[dir]
	var parent: TreeItem = _folder_for(folders, dir.get_base_dir(), root_path) if dir != root_path and dir.begins_with(root_path) else folders[root_path]
	var it := _folder(parent, dir.get_file(), dir)
	it.collapsed = _filter.text == ""
	folders[dir] = it
	return it


static func _walk(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	var subs := d.get_directories()
	subs.sort()
	for s in subs:
		if not s.begins_with("."):
			_walk(dir.path_join(s), out)
	var fs := d.get_files()
	fs.sort()
	for f in fs:
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))


func _open_selected() -> void:
	var it := _tree.get_selected()
	if it and str(it.get_metadata(0)) != "":
		open_file(str(it.get_metadata(0)))


## Opens `path` (at `line`): its problems checked.
func open_file(path: String, line := -1) -> void:
	code.open_file(path, line)
	_check_now(path)


func _goto(meta: Variant) -> void:
	if meta is Array and str(meta[0]) != "":
		code.open_file(str(meta[0]), int(meta[1]))


# --- Checking, saving ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not has_meta("cy_button"):
		_add_cyclops_button(find_child("Header", true, false) as HBoxContainer)   # (a Proteas made before Cyclops)
	if _index_task >= 0 and WorkerThreadPool.is_task_completed(_index_task):
		WorkerThreadPool.wait_for_task_completion(_index_task)
		_index_task = -1
		code.index_ready()
	if _find_task >= 0 and WorkerThreadPool.is_task_completed(_find_task):
		WorkerThreadPool.wait_for_task_completion(_find_task)
		_find_task = -1
		_show_find()
	if _typed >= 0.0:
		_typed += delta
		if _typed > CHECK_AFTER and _check_task == null:
			_typed = -1.0
			_check_now(code.current)
	if _check_task and _check_task.done():
		_check_task.wait()
		var r := _check_task.result
		_check_task = null
		var errs: Array = [] if r.get("ok", false) else r.get("errors", [])
		if code.docs.has(_check_path) and code.text_of(_check_path) == _check_text:
			code.set_errors(_check_path, errs)
			_show_problems(_check_path, errs)


## The file checked by GDScript's compiler, on a worker (a copy - the game's class untouched).
func _check_now(path: String) -> void:
	if path == "" or not path.ends_with(".gd") or _check_task != null:
		return
	_check_path = path
	_check_text = code.text_of(path)
	_check_task = MorpheasCompile.start(path, _check_text)


func _show_problems(path: String, errs: Array) -> void:
	_problems.clear()
	for e in errs:
		var i := _problems.add_item("%s:%d   %s" % [path.get_file(), int(e[0]), str(e[1])])
		_problems.set_item_metadata(i, [path, int(e[0])])
		_problems.set_item_tooltip(i, "%s, line %d - click to go there" % [path, int(e[0])])
	if errs.is_empty():
		var i := _problems.add_item("%s: no problems" % path.get_file())
		_problems.set_item_metadata(i, ["", 0])
		_problems.set_item_tooltip(i, "GDScript's compiler finds nothing wrong in it.")
	_dock.set_tab_title(0, "Problems (%d)" % errs.size() if not errs.is_empty() else "Problems")


func save() -> bool:
	if code.current == "":
		return false
	if not EditTarget.writable():
		_say("can't save here: make a mod (the Mod Editor)")
		return false
	var ok := code.save()
	_say(("saved " + code.current.get_file()) if ok else "couldn't save")
	return ok


func _on_saved(path: String) -> void:
	if not LiveLink.auto_reload and DisplayServer.get_name() != "headless" and not EditTarget.is_mod():
		LiveLink.reload([path])   # (this window's hot reload, when it doesn't watch the files itself)
	_check_now(path)


func save_all() -> void:
	for p in code.order:
		if code.is_dirty(p):
			code.save(p)


func discard() -> void:
	for p in code.order:
		if code.is_dirty(p):
			code.revert(p)


## Asks about unsaved code (save / discard / stay), then `next`.
func guard(next: Callable) -> void:
	if not dirty:
		next.call()
		return
	UI.unsaved(self, "Proteas", save_all, discard, next)


## A new script beside the file shown (scripts/ when none): named by `name` (asked when empty), opened.
func new_script(name := "") -> void:
	var dir := code.current.get_base_dir() if code.current != "" else "res://scripts"
	if name == "":
		_name_dialog("New script in " + dir.trim_prefix("res://"), "my_script.gd", func(n): new_script(n))
		return
	if not name.ends_with(".gd"):
		name += ".gd"
	var path := dir.path_join(name.validate_filename())
	if FileAccess.file_exists(EditTarget.read_path(path)):
		open_file(path)
		return
	var f := FileAccess.open(EditTarget.write_path(path), FileAccess.WRITE)
	if f == null:
		_say("couldn't make " + path)
		return
	f.store_string(NEW_TEMPLATE)
	f.close()
	_fill_tree()
	open_file(path)
	_say("made " + path.trim_prefix("res://"))


func _name_dialog(title: String, fill: String, done: Callable) -> void:
	var pp := PopupPanel.new()
	pp.name = "NameDialog"
	pp.theme = NeonTheme.build()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pp.add_child(box)
	box.add_child(UI.label(title, 18, ACCENT))
	var le := LineEdit.new()
	le.text = fill
	le.custom_minimum_size.x = 360
	le.add_theme_font_size_override("font_size", 16)
	le.tooltip_text = EditorIcons.tip("File name", "Enter", "The new script's file name (.gd added when missing).")
	box.add_child(le)
	var row := HBoxContainer.new()
	var ok := func():
		var t := le.text.strip_edges()
		pp.hide()
		pp.queue_free()
		if t != "":
			done.call(t)
	le.text_submitted.connect(func(_t): ok.call())
	var mk := UI.button("Create", ok, 14)
	EditorIcons.dress(mk, "accept", EditorIcons.tip("Create", "Enter", "Makes the script and opens it."), "Create")
	row.add_child(mk)
	var no := UI.button("Cancel", func(): pp.hide(); pp.queue_free(), 14)
	EditorIcons.dress(no, "close", EditorIcons.tip("Cancel", "Esc", "Makes nothing."), "Cancel")
	row.add_child(no)
	box.add_child(row)
	add_child(pp)
	pp.popup_centered()
	le.grab_focus()
	le.select_all()


func find_in_files(q: String) -> void:
	if q.strip_edges() == "" or _find_task >= 0:
		return
	_dock.current_tab = 1
	var out: Array = []
	_find_out = out
	_find_task = WorkerThreadPool.add_task(func(): out.append_array(MorpheasBuild.search(q, false)), false, "proteas find")


func _show_find() -> void:
	_find_results.clear()
	for m in _find_out:
		var i := _find_results.add_item("%s:%d   %s" % [str(m[0]).trim_prefix("res://"), int(m[1]), str(m[2]).strip_edges().left(160)])
		_find_results.set_item_metadata(i, [m[0], m[1]])
		_find_results.set_item_tooltip(i, "%s, line %d - click to open it there" % [m[0], int(m[1])])
	if _find_out.is_empty():
		var i := _find_results.add_item("nothing found")
		_find_results.set_item_metadata(i, ["", 0])
		_find_results.set_item_tooltip(i, "No script or shader has it.")


# --- Keys ---------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or has_meta("talos_parked") or has_meta("talos_off"):
		return
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	if has_meta("cyclops") and (get_meta("cyclops") as Cyclops).key(k):
		get_viewport().set_input_as_handled()
		return
	var f := get_viewport().gui_get_focus_owner()
	if f is CodeEdit and code.is_ancestor_of(f) and code.key(k):
		get_viewport().set_input_as_handled()
		return
	if k.echo:
		return
	if Keybinds.pressed(k, "talos_save"):   # (Keybinds' actions - Settings > Controls)
		get_viewport().set_input_as_handled()
		save()
	elif Keybinds.pressed(k, "talos_new"):
		get_viewport().set_input_as_handled()
		new_script()
	elif Keybinds.pressed(k, "code_find_files"):
		get_viewport().set_input_as_handled()
		_dock.current_tab = 1
		_find.grab_focus()


func _exit_tree() -> void:
	for t in [_index_task, _find_task]:
		if t >= 0:
			WorkerThreadPool.wait_for_task_completion(t)
	_index_task = -1
	_find_task = -1
	if _check_task:
		_check_task.wait()
		_check_task = null
