extends VBoxContainer
## Morpheas's References tab (Tools, the picture icon): the pictures the open asset was designed from - its
## reference sheets (external/images: the empires' ships and stations, the megaship, the monsters, the characters...),
## listed per asset in data/asset_refs.json: entry id -> {group: [files]}, a group "" (always), an empire (shown in that
## empire's look) or "<knob>=<value>" (shown while that knob has that value); a folder stands for all its pictures.
## Thumbnails here (read and shrunk on a worker); a click shows the picture over the viewport, beside the model -
## drag it to move it, the wheel to size it, double-click for the whole viewport, Esc or X to close.
## Add picture: one from anywhere (copied into external/images when it's outside the game's folder), kept for the asset
## (in the empire's group when it has looks, else for all); Remove: the picked one off the list (the file isn't touched).
## No class name (loaded by path: a hot reload over a running Morpheas); Morpheas makes it if missing.

const FILE := "res://data/asset_refs.json"
const THUMB := 160          # (a thumbnail's longest side, px)
const EXTS := ["png", "jpg", "jpeg", "webp"]

static var _thumbs := {}    # absolute path -> [mtime, Texture2D]

var m: Control              # Morpheas
var _key := "?"
var _t := 0.0
var _files: Array = []      # [[absolute path, the json entry it came from, group]]
var _sel := -1
var _tasks: Array = []      # [task id, holder [Image], path, kind ("thumb" / "full")]
var _grid: HFlowContainer
var _note: Label
var _remove: Button
var _overlay: PanelContainer
var _drag := false


func setup(morpheas: Control) -> void:
	m = morpheas
	name = "References"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 4)
	add_child(EditorIcons.tipped(UI.section("REFERENCES"), EditorIcons.tip("References", "", "The pictures this asset was designed from: click one to see it over the viewport.")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.add_child(m._btn("Add reference picture", "m_ref_image", "", "A picture from anywhere on this computer (png, jpg, webp) kept as one of this asset's references\n(copied into external/images when it's outside the game's folder) - for its look shown now, if it has looks.", _open_dialog))
	_remove = m._btn("Remove reference picture", "delete", "", "Takes the picked picture off this asset's references (the file isn't touched).", _remove_sel)
	row.add_child(_remove)
	add_child(row)
	_note = UI.label("", 14, UI.TEXT_DIM)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid = HFlowContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	sc.add_child(_grid)
	add_child(sc)


func _exit_tree() -> void:
	for t in _tasks:
		WorkerThreadPool.wait_for_task_completion(t[0])
	_tasks.clear()


func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 0.4
		var k := _state_key()
		if k != _key:
			_key = k
			_refresh()
	var left := []
	for t in _tasks:
		if not WorkerThreadPool.is_task_completed(t[0]):
			left.append(t)
			continue
		WorkerThreadPool.wait_for_task_completion(t[0])
		var img: Image = t[1][0]
		if img == null:
			continue
		var tex := ImageTexture.create_from_image(img)
		if t[3] == "thumb":
			_thumbs[t[2]] = [FileAccess.get_modified_time(t[2]), tex]
			_fill_grid()
		elif _overlay and is_instance_valid(_overlay) and _overlay.get_meta("file", "") == t[2]:
			var tr := _overlay.find_child("Pic", true, false) as TextureRect
			tr.texture = tex
	_tasks = left


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and _overlay and is_instance_valid(_overlay) and _overlay.visible:
		close_overlay()
		get_viewport().set_input_as_handled()


# --- which pictures -----------------------------------------------------------------------

## What the list depends on: the entry, its look, its knobs (and the file's mtime: edited by hand - read again).
func _state_key() -> String:
	var a: Dictionary = m.get("adapter") if m.get("adapter") != null else {}
	return "%s|%s|%s|%d" % [str(a.get("id", "")), str(m.get("emp")), str(m.get("params")), FileAccess.get_modified_time(FILE) if FileAccess.file_exists(FILE) else 0]


static func read_all() -> Dictionary:
	if not FileAccess.file_exists(FILE):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return d if d is Dictionary else {}


## A file's path on disk: res:// / user:// / absolute as they are, else from the project's folder.
static func abs_path(f: String) -> String:
	if f.begins_with("res://") or f.begins_with("user://"):
		return ProjectSettings.globalize_path(f)
	if f.is_absolute_path():
		return f
	return ProjectSettings.globalize_path("res://").path_join(f)


## Entry `id`'s pictures for look `emp` and knobs `params`: [[absolute path, entry file, group]] - the ones there.
static func pictures(id: String, emp: String, params: Dictionary, all := {}) -> Array:
	if all.is_empty():
		all = read_all()
	var groups: Dictionary = all.get(id, {}) if all.get(id) is Dictionary else {}
	var out: Array = []
	for g: String in groups:
		var on := g == "" or g == emp
		if g.contains("="):
			on = str(params.get(g.get_slice("=", 0), "")) == g.get_slice("=", 1)
		if not on or not groups[g] is Array:
			continue
		for f in groups[g]:
			var p := abs_path(str(f))
			if DirAccess.dir_exists_absolute(p):
				var names := Array(DirAccess.get_files_at(p))
				names.sort()
				for n: String in names:
					if n.get_extension().to_lower() in EXTS:
						out.append([p.path_join(n), str(f), g])
			elif FileAccess.file_exists(p):
				out.append([p, str(f), g])
	# (the look's own first, then the knob's, then the ones for all)
	out.sort_custom(func(x, y): return _rank(x[2], emp) < _rank(y[2], emp))
	return out


static func _rank(g: String, emp: String) -> int:
	return 0 if g == emp else (1 if g.contains("=") else 2)


func _refresh() -> void:
	var a: Dictionary = m.get("adapter") if m.get("adapter") != null else {}
	var id := str(a.get("id", ""))
	_files = pictures(id, str(m.get("emp")), m.get("params") if m.get("params") is Dictionary else {}) if id != "" else []
	_sel = mini(_sel, _files.size() - 1)
	if _files.is_empty():
		_note.text = "No reference pictures for %s yet - Add reference picture keeps one." % str(a.get("label", "this asset")) if id != "" else "Open an asset to see its references."
	else:
		_note.text = "%d picture%s for %s - click one to see it over the viewport." % [_files.size(), "" if _files.size() == 1 else "s", str(a.get("label", id))]
	for f in _files:
		var p: String = f[0]
		var c: Array = _thumbs.get(p, [])
		if c.is_empty() or int(c[0]) != FileAccess.get_modified_time(p):
			_read(p, "thumb")
	_fill_grid()
	if _overlay and is_instance_valid(_overlay) and _overlay.visible and not _files.any(func(f): return f[0] == _overlay.get_meta("file", "")):
		close_overlay()   # (another asset: its picture goes)


func _fill_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_remove.disabled = _sel < 0
	for i in _files.size():
		var p: String = _files[i][0]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.flat = true
		var c: Array = _thumbs.get(p, [])
		var tr := TextureRect.new()   # (the picture filling the button, its shape kept)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		b.add_child(tr)
		var w := THUMB
		if not c.is_empty():
			tr.texture = c[1]
			b.set_meta("pic", c[1])
		else:
			b.text = "..."
		var tex: Texture2D = tr.texture
		var aspect := float(tex.get_width()) / maxf(1.0, tex.get_height()) if tex else 1.5
		b.custom_minimum_size = Vector2(w, w / clampf(aspect, 0.5, 3.0))
		var sb := StyleBoxFlat.new()   # (the picked one framed in the theme's colour)
		sb.bg_color = Color(0, 0, 0, 0.35)
		sb.border_color = NeonTheme.HEAD if i == _sel else Color(1, 1, 1, 0.12)
		sb.set_border_width_all(2)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		b.tooltip_text = EditorIcons.tip(p.get_file(), "", "%s\nClick: shown over the viewport." % str(_files[i][1]))
		b.pressed.connect(func(): _sel = i; show_picture(p); _fill_grid())
		_grid.add_child(b)


## Reads `p` on a worker: a thumbnail (shrunk there) or the whole picture (the overlay's).
func _read(p: String, kind: String) -> void:
	for t in _tasks:
		if t[2] == p and t[3] == kind:
			return
	var holder := [null]
	var id := WorkerThreadPool.add_task(func():
		var img := Image.load_from_file(p)
		if img == null or img.is_empty():
			return
		if img.is_compressed():
			img.decompress()
		if kind == "thumb":
			var s := float(THUMB) / maxf(img.get_width(), img.get_height())
			if s < 1.0:
				img.resize(maxi(1, int(img.get_width() * s)), maxi(1, int(img.get_height() * s)), Image.INTERPOLATE_LANCZOS)
		else:
			img.generate_mipmaps()
		holder[0] = img, false, "Reference picture")
	_tasks.append([id, holder, p, kind])


# --- over the viewport --------------------------------------------------------------------

## The picture at `p` over the viewport's upper right (its own panel: moved, sized, closed).
func show_picture(p: String) -> void:
	var host: Control = m.get("view")
	if host == null:
		return
	if _overlay == null or not is_instance_valid(_overlay):
		_overlay = _make_overlay()
		host.add_child(_overlay)
		_overlay.size = Vector2(host.size.x * 0.4, host.size.y * 0.5)
		_overlay.position = Vector2(host.size.x - _overlay.size.x - 12, 48)
	_overlay.visible = true
	_overlay.set_meta("file", p)
	(_overlay.find_child("Title", true, false) as Label).text = p.get_file()
	var tr := _overlay.find_child("Pic", true, false) as TextureRect
	var c: Array = _thumbs.get(p, [])
	tr.texture = c[1] if not c.is_empty() else null   # (the thumbnail till the whole picture's read)
	if tr.texture and not _overlay.has_meta("was"):   # (the panel the picture's shape: its width kept)
		var aspect := float(tr.texture.get_width()) / maxf(1.0, tr.texture.get_height())
		_overlay.size = Vector2(_overlay.size.x, _overlay.size.x / aspect + 34)
	_read(p, "full")


func close_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.visible = false
		(_overlay.find_child("Pic", true, false) as TextureRect).texture = null   # (its memory let go)
	_sel = -1
	_fill_grid()


func _make_overlay() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.name = "ReferenceOverlay"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.03, 0.05, 0.85)
	sb.border_color = NeonTheme.HEAD
	sb.set_border_width_all(1)
	sb.set_content_margin_all(4)
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	pc.add_child(v)
	var bar := HBoxContainer.new()
	var title := UI.label("", 14, NeonTheme.HEAD)
	title.name = "Title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	bar.add_child(title)
	bar.add_child(m._btn("Close the picture", "delete", "Esc", "Closes the reference picture (it stays in the list).", close_overlay))
	v.add_child(bar)
	var tr := TextureRect.new()
	tr.name = "Pic"
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tr)
	pc.tooltip_text = EditorIcons.tip("Reference picture", "", "Drag: moves it. Wheel: bigger or smaller. Double-click: the whole viewport, or back.")
	pc.gui_input.connect(_overlay_input)
	return pc


func _overlay_input(e: InputEvent) -> void:
	var host: Control = _overlay.get_parent()
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.double_click:
				if _overlay.has_meta("was"):
					var r: Rect2 = _overlay.get_meta("was")
					_overlay.remove_meta("was")
					_overlay.position = r.position
					_overlay.size = r.size
				else:
					_overlay.set_meta("was", Rect2(_overlay.position, _overlay.size))
					_overlay.position = Vector2(8, 8)
					_overlay.size = host.size - Vector2(16, 16)
			_drag = mb.pressed
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var f := 1.1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1
			var at := mb.position   # (sized about the pointer)
			var ns := (_overlay.size * f).clamp(Vector2(160, 120), host.size)
			_overlay.position += at - at * (ns / _overlay.size)
			_overlay.size = ns
		_overlay.accept_event()
	elif e is InputEventMouseMotion and _drag:
		_overlay.position = (_overlay.position + (e as InputEventMouseMotion).relative).clamp(Vector2(-_overlay.size.x + 60, 0), host.size - Vector2(60, 30))
		_overlay.accept_event()


# --- adding and removing ---------------------------------------------------------------

func _open_dialog() -> void:
	var a: Dictionary = m.get("adapter") if m.get("adapter") != null else {}
	if str(a.get("id", "")) == "":
		m._say("Open an asset first: its references are kept with it.")
		return
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	fd.title = "Add a reference picture"
	fd.use_native_dialog = true
	m.add_child(fd)
	fd.file_selected.connect(func(f: String):
		fd.queue_free()
		add_picture(str(a["id"]), f))
	fd.canceled.connect(fd.queue_free)
	fd.popup_centered_ratio(0.6)


## Keeps picture `f` (any path) as one of entry `id`'s references: in the look's group if it has looks, else for all.
## A picture outside the game's folder is copied into external/images first. True when kept.
func add_picture(id: String, f: String) -> bool:
	var root := ProjectSettings.globalize_path("res://")
	var rel := f.trim_prefix(root) if f.begins_with(root) else ""
	if rel == "":
		var dest := root.path_join("external/images").path_join(f.get_file())
		if not FileAccess.file_exists(dest) and DirAccess.copy_absolute(f, dest) != OK:
			m._say("Couldn't copy %s into external/images." % f.get_file())
			return false
		rel = "external/images/" + f.get_file()
	var all := read_all()
	var a: Dictionary = m.get("adapter") if m.get("adapter") != null else {}
	var g := str(m.get("emp")) if not (a.get("empires", []) as Array).is_empty() else ""
	var groups: Dictionary = all.get(id, {})
	var list: Array = groups.get(g, [])
	if not rel in list:
		list.append(rel)
	groups[g] = list
	all[id] = groups
	if not _write(all):
		return false
	m._say("%s kept as a reference of %s%s." % [rel.get_file(), str(a.get("label", id)), "" if g == "" else " (%s)" % g])
	_key = "?"
	return true


func _remove_sel() -> void:
	if _sel < 0 or _sel >= _files.size():
		return
	var a: Dictionary = m.get("adapter") if m.get("adapter") != null else {}
	var id := str(a.get("id", ""))
	var entry: String = _files[_sel][1]
	var g: String = _files[_sel][2]
	var all := read_all()
	var groups: Dictionary = all.get(id, {})
	var list: Array = groups.get(g, [])
	if abs_path(entry) != _files[_sel][0]:
		m._say("%s comes from the folder %s: take the folder off by hand (data/asset_refs.json)." % [_files[_sel][0].get_file(), entry])
		return
	list.erase(entry)
	if list.is_empty():
		groups.erase(g)
	else:
		groups[g] = list
	if groups.is_empty():
		all.erase(id)
	else:
		all[id] = groups
	if _write(all):
		close_overlay()
		_key = "?"
		m._say("%s is no longer a reference of %s (the file's still there)." % [entry.get_file(), str(a.get("label", id))])


func _write(all: Dictionary) -> bool:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f == null:
		m._say("Couldn't write %s." % FILE)
		return false
	f.store_string(JSON.stringify(all, "\t", false) + "\n")
	return true
