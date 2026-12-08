extends VBoxContainer
## Morpheas's References tab (Tools, the picture icon): the pictures the open asset was designed from - its
## reference sheets (external/images: the empires' ships and stations, the megaship, the monsters, the characters...),
## listed per asset in data/asset_refs.json: entry id -> {group: [files]}, a group "" (always), an empire (shown in that
## empire's look) or "<knob>=<value>" (shown while that knob has that value); a folder stands for all its pictures.
## Thumbnails here (read and shrunk on a worker); a click shows the picture over the viewport, beside the model -
## drag it to move it (it snaps to the viewport's corners and its sides' middles, the frame lit while it does), its handles (the squares at its edges and corners) to size it; the wheel zooms the picture inside
## its frame (about the pointer; the frame stays), the middle button dragged pans it, a middle click puts it back whole;
## Crop (the frame icon)
## to make the handles crop the picture instead (kept per picture: user://morpheas_ref_crops.json; Uncrop shows it all
## again), Opacity (the slider) to see the model through it, Behind to put it behind the model (a picture in the 3D
## view, past the model, following the panel - the model drawn over it), double-click for the whole viewport, Esc or X
## to close.
## Add picture: one from anywhere (copied into external/images when it's outside the game's folder), kept for the asset
## (in the empire's group when it has looks, else for all); Remove: the picked one off the list (the file isn't touched).
## No class name (loaded by path: a hot reload over a running Morpheas); Morpheas makes it if missing.

const FILE := "res://data/asset_refs.json"
const THUMB := 160          # (a thumbnail's longest side, px)
const EXTS := ["png", "jpg", "jpeg", "webp"]
const CROPS := "user://morpheas_ref_crops.json"   # (each picture's crop: absolute path -> [x, y, w, h], 0..1 of the picture)
const MAX_ZOOM := 16.0     # (the wheel's zoom inside the frame: 1 = the whole (cropped) picture)
const SNAP := 18.0         # (moved or sized within this of a place it snaps to: it snaps - px)
const SNAP_GAP := 8.0      # (the places: the viewport's corners and its sides' middles, this far in)
const HANDLE := 10.0        # (a handle's square, px; grabbed within HANDLE of it)
const MIN_CROP := 16.0      # (the smallest crop, picture px)
## The handles' directions (x, y: -1 the left / top edge, 1 the right / bottom, 0 the middle): corners, then edges.
const DIRS := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]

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
			_overlay.set_meta("full", tex)
			_show_cropped()
	_tasks = left
	_follow_behind()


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
	if _overlay and is_instance_valid(_overlay) and _overlay.find_child("TitleBar", true, false) == null:
		_overlay.queue_free()   # (made by an older version of this script: made again)
		_overlay = null
	if _overlay == null or not is_instance_valid(_overlay):
		_overlay = _make_overlay()
		host.add_child(_overlay)
		_overlay.size = Vector2(host.size.x * 0.4, host.size.y * 0.5)
		_overlay.position = Vector2(host.size.x - _overlay.size.x - 12, 48)
	_overlay.visible = true
	_overlay.set_meta("file", p)
	_reset_view(false)
	(_overlay.find_child("Title", true, false) as Label).text = p.get_file()
	var tr := _overlay.find_child("Pic", true, false) as TextureRect
	var c: Array = _thumbs.get(p, [])
	_overlay.set_meta("full", c[1] if not c.is_empty() else null)   # (the thumbnail till the whole picture's read)
	_show_cropped()
	if tr.texture and not _overlay.has_meta("was"):   # (the panel the picture's shape: its width kept)
		var aspect := float(tr.texture.get_width()) / maxf(1.0, tr.texture.get_height())
		_overlay.size = Vector2(_overlay.size.x, _overlay.size.x / aspect + 68)
	_read(p, "full")


func close_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.visible = false
		(_overlay.find_child("Pic", true, false) as TextureRect).texture = null   # (its memory let go)
		_overlay.remove_meta("full")
	_behind_quad(false)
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
	var tb := PanelContainer.new()   # (the title bar: the picture's file name, and its close button)
	tb.name = "TitleBar"
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(NeonTheme.HEAD, 0.22)
	tsb.border_color = NeonTheme.HEAD
	tsb.border_width_bottom = 1
	tsb.content_margin_left = 8
	tsb.content_margin_right = 2
	tsb.content_margin_top = 1
	tsb.content_margin_bottom = 1
	tb.add_theme_stylebox_override("panel", tsb)
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE   # (dragged by it like the rest of the panel)
	var trow := HBoxContainer.new()
	tb.add_child(trow)
	var title := UI.label("", 16, NeonTheme.HEAD)
	title.name = "Title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	trow.add_child(title)
	trow.add_child(m._btn("Close the picture", "delete", "Esc", "Closes the reference picture (it stays in the list).", close_overlay))
	v.add_child(tb)
	var bar := HBoxContainer.new()
	var crop: Button = m._btn("Crop", "rect", "", "Crop: the handles crop the picture instead of sizing it (kept for this picture).\nOff: they size the panel.", func(): _set_crop_mode(not bool(_overlay.get_meta("crop_mode", false))))
	crop.name = "CropToggle"
	crop.toggle_mode = true
	bar.add_child(crop)
	bar.add_child(m._btn("Uncrop", "m_revert", "", "The whole picture again (its crop forgotten).", func(): _set_crop(Rect2(0, 0, 1, 1))))
	var op := HSlider.new()
	op.name = "Opacity"
	op.min_value = 0.1
	op.max_value = 1.0
	op.step = 0.05
	op.value = 1.0
	op.custom_minimum_size = Vector2(90, 0)
	op.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	op.focus_mode = Control.FOCUS_NONE
	op.tooltip_text = EditorIcons.tip("Opacity", "", "How solid the picture is: lower it to see the model through it.")
	op.value_changed.connect(func(v): _overlay.set_meta("alpha", v); _apply_look())
	bar.add_child(op)
	var bh: Button = m._btn("Behind the model", "eye", "", "On: the picture behind the model (the model drawn over it - the handles stay on top).\nOff: over the model.", func(): _overlay.set_meta("behind", not bool(_overlay.get_meta("behind", false))); _apply_look(), "Behind")
	bh.name = "BehindToggle"
	bh.toggle_mode = true
	bar.add_child(bh)
	v.add_child(bar)
	var tr := TextureRect.new()
	tr.name = "Pic"
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tr)
	var hl := Control.new()   # (the handles, drawn over the picture - TextureRect isn't a container: placed by hand)
	hl.name = "Handles"
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hl.draw.connect(_draw_handles.bind(hl))
	tr.add_child(hl)
	pc.resized.connect(hl.queue_redraw)
	pc.tooltip_text = EditorIcons.tip("Reference picture", "", "Drag: moves it. The handles at its edges and corners: size it (Crop on: crop the picture).\nWheel: zooms the picture inside its frame. Middle drag: pans it; middle click: the whole picture again.\nDouble-click: the whole viewport, or back.")
	pc.gui_input.connect(_overlay_input)
	return pc


func _overlay_input(e: InputEvent) -> void:
	var host: Control = _overlay.get_parent()
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not mb.double_click and _handle_at(mb.position) >= 0:
			_overlay.set_meta("grab", _handle_at(mb.position))   # (a handle: sizing or cropping till released)
			_overlay.set_meta("free", Rect2(_overlay.position, _overlay.size))
			_overlay.accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _overlay.has_meta("grab"):
			_overlay.remove_meta("grab")
			_snapped(false)
			if bool(_overlay.get_meta("crop_mode", false)):
				_save_crop()
			_drag = false
			_overlay.accept_event()
			return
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
			_overlay.set_meta("free", Rect2(_overlay.position, _overlay.size))   # (where the pointer has it, unsnapped)
			if not _drag:
				_snapped(false)
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_at(mb.position, 1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:   # (a drag pans; a click without moving puts the picture back whole)
				_overlay.set_meta("pan", 0.0)
			elif _overlay.has_meta("pan"):
				if float(_overlay.get_meta("pan")) < 4.0:
					_reset_view()
				_overlay.remove_meta("pan")
		_overlay.accept_event()
	elif e is InputEventMouseMotion and _overlay.has_meta("pan"):
		var rel := (e as InputEventMouseMotion).relative
		_overlay.set_meta("pan", float(_overlay.get_meta("pan")) + rel.length())
		_pan_by(rel)
		_overlay.accept_event()
	elif e is InputEventMouseMotion and _overlay.has_meta("grab"):
		_pull(int(_overlay.get_meta("grab")), (e as InputEventMouseMotion).relative)
		_overlay.accept_event()
	elif e is InputEventMouseMotion:
		var h := _handle_at((e as InputEventMouseMotion).position)
		_overlay.mouse_default_cursor_shape = _cursor(h) if h >= 0 else (Control.CURSOR_MOVE if _drag else Control.CURSOR_ARROW)
	if e is InputEventMouseMotion and _drag and not _overlay.has_meta("grab"):
		var free: Rect2 = _overlay.get_meta("free", Rect2(_overlay.position, _overlay.size))
		free.position += (e as InputEventMouseMotion).relative
		_overlay.set_meta("free", free)
		_overlay.position = _snap_move(free).clamp(Vector2(-_overlay.size.x + 60, 0), host.size - Vector2(60, 30))
		_overlay.accept_event()


# --- snapping to the viewport: its four corners and its four sides' middles ----------------------

## The places snapped to: the viewport (the panel's parent) less SNAP_GAP each side.
func _snap_area() -> Rect2:
	var host: Control = _overlay.get_parent()
	return Rect2(Vector2(SNAP_GAP, SNAP_GAP), host.size - Vector2(SNAP_GAP, SNAP_GAP) * 2.0)


## The panel moved to `free` (where the pointer has it): its corner or side's middle within SNAP of the viewport's
## matching one (top-left to top-left, the top's middle to the top's middle...) put on it - the nearest.
func _snap_move(free: Rect2) -> Vector2:
	var a := _snap_area()
	var best := SNAP
	var off := Vector2.ZERO
	for d: Vector2 in DIRS:
		var p := free.get_center() + d * free.size * 0.5
		var t := a.get_center() + d * a.size * 0.5
		if p.distance_to(t) < best:
			best = p.distance_to(t)
			off = t - p
	_snapped(off != Vector2.ZERO or best < SNAP)
	return free.position + off


## A sized panel `r` (pulled by a handle the way `d`): each side it moves within SNAP of the viewport's side put on
## it - a corner handle near a corner of the viewport lands on that corner.
func _snap_sides(r: Rect2, d: Vector2) -> Rect2:
	var a := _snap_area()
	var hit := false
	if d.x < 0 and absf(r.position.x - a.position.x) < SNAP:
		r = Rect2(a.position.x, r.position.y, r.end.x - a.position.x, r.size.y)
		hit = true
	elif d.x > 0 and absf(r.end.x - a.end.x) < SNAP:
		r.size.x = a.end.x - r.position.x
		hit = true
	if d.y < 0 and absf(r.position.y - a.position.y) < SNAP:
		r = Rect2(r.position.x, a.position.y, r.size.x, r.end.y - a.position.y)
		hit = true
	elif d.y > 0 and absf(r.end.y - a.end.y) < SNAP:
		r.size.y = a.end.y - r.position.y
		hit = true
	_snapped(hit)
	return r


## Snapped or not: shown by the frame's colour.
func _snapped(on: bool) -> void:
	var sb := _overlay.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.border_color = NeonTheme.INFO if on else NeonTheme.HEAD
		sb.set_border_width_all(2 if on else 1)
	_overlay.set_meta("snapped", on)


# --- handles: sizing the panel, cropping the picture ----------------------------------------

## The rect the handles sit on, in the panel's coordinates: the panel's own, or (cropping) the picture as drawn.
func _handle_rect() -> Rect2:
	if not bool(_overlay.get_meta("crop_mode", false)):
		return Rect2(Vector2.ZERO, _overlay.size)
	return _drawn_rect()


## The picture as drawn in its TextureRect (kept to its shape, centred), in the panel's coordinates.
func _drawn_rect() -> Rect2:
	var tr := _overlay.find_child("Pic", true, false) as TextureRect
	var at := tr.get_global_rect().position - _overlay.get_global_rect().position
	if tr.texture == null:
		return Rect2(at, tr.size)
	var ts := Vector2(tr.texture.get_width(), tr.texture.get_height()).max(Vector2.ONE)
	var k := minf(tr.size.x / ts.x, tr.size.y / ts.y)
	return Rect2(at + (tr.size - ts * k) * 0.5, ts * k)


static func _handle_pos(r: Rect2, d: Vector2) -> Vector2:
	return r.position + r.size * (d * 0.5 + Vector2(0.5, 0.5))


## The handle under `p` (the panel's coordinates), -1: none.
func _handle_at(p: Vector2) -> int:
	var r := _handle_rect()
	for i in DIRS.size():
		if _handle_pos(r, DIRS[i]).distance_to(p) <= HANDLE:
			return i
	return -1


func _cursor(h: int) -> Control.CursorShape:
	var d: Vector2 = DIRS[h]
	if d.x == 0:
		return Control.CURSOR_VSIZE
	if d.y == 0:
		return Control.CURSOR_HSIZE
	return Control.CURSOR_FDIAGSIZE if d.x == d.y else Control.CURSOR_BDIAGSIZE


## Handle `h` pulled by `rel` (screen px): the panel sized, or (cropping) the crop's edge moved.
func _pull(h: int, rel: Vector2) -> void:
	var d: Vector2 = DIRS[h]
	if not bool(_overlay.get_meta("crop_mode", false)):
		var r: Rect2 = _overlay.get_meta("free", Rect2(_overlay.position, _overlay.size))   # (unsnapped: the pointer's)
		var minsz := Vector2(160, 120)
		if d.x < 0:
			var w := maxf(minsz.x, r.size.x - rel.x)
			r.position.x += r.size.x - w
			r.size.x = w
		elif d.x > 0:
			r.size.x = maxf(minsz.x, r.size.x + rel.x)
		if d.y < 0:
			var hh := maxf(minsz.y, r.size.y - rel.y)
			r.position.y += r.size.y - hh
			r.size.y = hh
		elif d.y > 0:
			r.size.y = maxf(minsz.y, r.size.y + rel.y)
		_overlay.set_meta("free", r)
		r = _snap_sides(r, d)
		_overlay.position = r.position
		_overlay.size = r.size
		return
	var full: Texture2D = _overlay.get_meta("full", null)
	var dr := _drawn_rect()
	if full == null or dr.size.x < 1.0:
		return
	var fs := Vector2(full.get_width(), full.get_height())
	var c := _crop_of(str(_overlay.get_meta("file", "")))
	var px := Rect2(c.position * fs, c.size * fs)   # (the crop in the picture's pixels)
	var t := rel * (px.size.x / dr.size.x)          # (screen px -> picture px at the scale it's drawn)
	var lo := px.position
	var hi := px.end
	if d.x < 0:
		lo.x = clampf(lo.x + t.x, 0.0, hi.x - MIN_CROP)
	elif d.x > 0:
		hi.x = clampf(hi.x + t.x, lo.x + MIN_CROP, fs.x)
	if d.y < 0:
		lo.y = clampf(lo.y + t.y, 0.0, hi.y - MIN_CROP)
	elif d.y > 0:
		hi.y = clampf(hi.y + t.y, lo.y + MIN_CROP, fs.y)
	_set_crop(Rect2(lo / fs, (hi - lo) / fs), false)


func _draw_handles(hl: Control) -> void:
	if _overlay == null or not is_instance_valid(_overlay) or not _overlay.visible:
		return
	var crop := bool(_overlay.get_meta("crop_mode", false))
	var off := hl.get_global_rect().position - _overlay.get_global_rect().position   # (handles' rect -> this control)
	var r := _handle_rect()
	var col: Color = NeonTheme.INFO if crop else NeonTheme.HEAD
	if crop:
		hl.draw_rect(Rect2(r.position - off, r.size), col, false, 1.0)
	for d: Vector2 in DIRS:
		var c := _handle_pos(r, d) - off
		var sq := Rect2(c - Vector2(HANDLE, HANDLE) * 0.5, Vector2(HANDLE, HANDLE))
		hl.draw_rect(sq, Color(0.03, 0.03, 0.05, 0.9), true)
		hl.draw_rect(sq, col, false, 1.5)


func _set_crop_mode(on: bool) -> void:
	_overlay.set_meta("crop_mode", on)
	if on:
		_reset_view(false)   # (the handles crop the whole frame: no zoom meanwhile)
	var b := _overlay.find_child("CropToggle", true, false) as Button
	if b:
		b.set_pressed_no_signal(on)
	_show_cropped()


## The open picture's crop (0..1 of it): its kept one, else the whole picture.
func _crop_of(path: String) -> Rect2:
	var all: Dictionary = _overlay.get_meta("crops") if _overlay.has_meta("crops") else _read_crops()
	var a: Array = all.get(path, [])
	return Rect2(a[0], a[1], a[2], a[3]) if a.size() == 4 else Rect2(0, 0, 1, 1)


func _set_crop(c: Rect2, save := true) -> void:
	var path := str(_overlay.get_meta("file", ""))
	var all: Dictionary = _overlay.get_meta("crops") if _overlay.has_meta("crops") else _read_crops()
	if c.is_equal_approx(Rect2(0, 0, 1, 1)):
		all.erase(path)
	else:
		all[path] = [c.position.x, c.position.y, c.size.x, c.size.y]
	_overlay.set_meta("crops", all)
	_show_cropped()
	if save:
		_save_crop()


func _read_crops() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(CROPS)) if FileAccess.file_exists(CROPS) else {}
	d = d if d is Dictionary else {}
	_overlay.set_meta("crops", d)
	return d


func _save_crop() -> void:
	var f := FileAccess.open(CROPS, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_overlay.get_meta("crops", {})))


## The picture shown as its crop has it (an AtlasTexture of the read picture - or, cropping, the whole of it with the
## crop framed, so the handles can pull the crop out again).
func _show_cropped() -> void:
	var tr := _overlay.find_child("Pic", true, false) as TextureRect
	var full: Texture2D = _overlay.get_meta("full", null)
	var hl := tr.find_child("Handles", false, false) as Control
	if full == null:
		tr.texture = null
	else:
		var c := _shown_region()
		if c.is_equal_approx(Rect2(0, 0, 1, 1)):
			tr.texture = full
		else:
			var at := AtlasTexture.new()
			at.atlas = full
			var fs := Vector2(full.get_width(), full.get_height())
			at.region = Rect2(c.position * fs, c.size * fs)
			tr.texture = at
	if hl:
		hl.queue_redraw()
	_apply_look()


# --- zoom and pan inside the frame ------------------------------------------------------------

## The part of the crop the frame shows (0..1 of the crop): the view's zoom "vz" and centre "vc" (metas).
func _view_sub() -> Rect2:
	var z := clampf(float(_overlay.get_meta("vz", 1.0)), 1.0, MAX_ZOOM)
	var sz := Vector2.ONE / z
	var c: Vector2 = _overlay.get_meta("vc", Vector2(0.5, 0.5))
	return Rect2((c - sz * 0.5).clamp(Vector2.ZERO, Vector2.ONE - sz), sz)


## What of the whole picture is drawn (0..1 of it): the crop, zoomed and panned (cropping: the crop alone).
func _shown_region() -> Rect2:
	var c := _crop_of(str(_overlay.get_meta("file", "")))
	if bool(_overlay.get_meta("crop_mode", false)):
		return c
	var v := _view_sub()
	return Rect2(c.position + v.position * c.size, v.size * c.size)


## Zoom by `f` about `at` (the panel's coordinates): the point of the picture under it stays there; the frame unchanged.
func _zoom_at(at: Vector2, f: float) -> void:
	if bool(_overlay.get_meta("crop_mode", false)):
		return
	var dr := _drawn_rect()
	var u := ((at - dr.position) / dr.size.max(Vector2.ONE)).clamp(Vector2.ZERO, Vector2.ONE)
	var v := _view_sub()
	var p := v.position + u * v.size   # (the point under the pointer, 0..1 of the crop)
	var z := clampf(float(_overlay.get_meta("vz", 1.0)) * f, 1.0, MAX_ZOOM)
	var sz := Vector2.ONE / z
	_overlay.set_meta("vz", z)
	_overlay.set_meta("vc", p - u * sz + sz * 0.5)
	_settle_view()


## Pan by a mouse move `rel` (px): the picture follows the pointer.
func _pan_by(rel: Vector2) -> void:
	if bool(_overlay.get_meta("crop_mode", false)):
		return
	var dr := _drawn_rect()
	var v := _view_sub()
	_overlay.set_meta("vc", v.get_center() - rel / dr.size.max(Vector2.ONE) * v.size)
	_settle_view()


## The whole (cropped) picture again: no zoom, no pan.
func _reset_view(show := true) -> void:
	_overlay.remove_meta("vz")
	_overlay.remove_meta("vc")
	if show:
		_show_cropped()


## The centre kept where the frame stays on the picture, then shown.
func _settle_view() -> void:
	var v := _view_sub()
	_overlay.set_meta("vc", v.get_center())
	_show_cropped()


# --- opacity, in front of or behind the model ------------------------------------------------

## The picture's opacity and place (in front: the panel's picture faded; behind: the panel's picture hidden, its
## frame and handles kept, the picture drawn in the 3D view instead - _follow_behind).
func _apply_look() -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	var a := float(_overlay.get_meta("alpha", 1.0))
	var behind := bool(_overlay.get_meta("behind", false))
	var tr := _overlay.find_child("Pic", true, false) as TextureRect
	tr.self_modulate.a = 0.0 if behind else a
	var sb := _overlay.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.bg_color.a = 0.0 if behind else 0.85 * a
	var b := _overlay.find_child("BehindToggle", true, false) as Button
	if b:
		b.set_pressed_no_signal(behind)
	_behind_quad(behind and _overlay.visible)
	_follow_behind()


## The 3D picture behind the model (made when missing, in the view's SubViewport): shown or hidden.
func _behind_quad(on: bool) -> MeshInstance3D:
	var v: Control = m.get("view") if m else null
	var vp: SubViewport = v.get("vp") if v else null
	if vp == null:
		return null
	var q := vp.get_node_or_null("ReferenceBehind") as MeshInstance3D
	if q == null:
		if not on:
			return null
		q = MeshInstance3D.new()
		q.name = "ReferenceBehind"
		q.mesh = QuadMesh.new()
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		q.material_override = mt
		vp.add_child(q)
	q.visible = on
	# (the floor, opaque and wide, would cover the picture's lower part: hidden while it's behind, as it was after)
	var ev: Control = v.get("ev")
	var g: MeshInstance3D = ev.get("ground_mi") if ev else null
	if g and is_instance_valid(g):
		if on and not q.has_meta("ground_was"):
			q.set_meta("ground_was", g.visible)
			g.visible = false
		elif not on and q.has_meta("ground_was"):
			g.visible = bool(q.get_meta("ground_was"))
			q.remove_meta("ground_was")
	return q


## (Each frame, behind) The 3D picture laid where the panel shows it: a camera-facing quad past the model, its corners
## on the panel's picture as the camera sees them, cropped by its UVs, faded by its colour.
func _follow_behind() -> void:
	if _overlay == null or not is_instance_valid(_overlay) or not _overlay.visible or not bool(_overlay.get_meta("behind", false)):
		return
	var v: Control = m.get("view")
	var cam: Camera3D = v.get("cam") if v else null
	var q := _behind_quad(true)
	var full: Texture2D = _overlay.get_meta("full", null)
	if cam == null or q == null or full == null or not cam.is_inside_tree():
		return
	var svc := q.get_parent().get_parent() as Control   # (the SubViewportContainer: screen -> the viewport's pixels)
	if svc == null:
		return
	var k := Vector2((q.get_parent() as SubViewport).size) / svc.size.max(Vector2.ONE)
	var dr := _drawn_rect()
	var g := Rect2(_overlay.get_global_rect().position + dr.position - svc.get_global_rect().position, dr.size)
	var r := Rect2(g.position * k, g.size * k)
	var focus := Vector3.ZERO
	var root: Node3D = v.get("root")
	if root and root.is_inside_tree():
		focus = root.global_position
	var dist := cam.global_position.distance_to(focus) + float(v.get("radius")) * 1.5   # (past the model)
	dist = minf(dist, cam.far * 0.95)
	var c := cam.project_position(r.get_center(), dist)
	var w := cam.project_position(Vector2(r.position.x, r.get_center().y), dist).distance_to(cam.project_position(Vector2(r.end.x, r.get_center().y), dist))
	var h := cam.project_position(Vector2(r.get_center().x, r.position.y), dist).distance_to(cam.project_position(Vector2(r.get_center().x, r.end.y), dist))
	var b := cam.global_basis.orthonormalized()
	q.global_transform = Transform3D(Basis(b.x * w, b.y * h, b.z), c)
	var mt := q.material_override as StandardMaterial3D
	var crop := _shown_region()
	mt.albedo_texture = full
	mt.uv1_scale = Vector3(crop.size.x, crop.size.y, 1.0)
	mt.uv1_offset = Vector3(crop.position.x, crop.position.y, 0.0)
	mt.albedo_color = Color(1, 1, 1, float(_overlay.get_meta("alpha", 1.0)))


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
