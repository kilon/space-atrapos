class_name MorpheasTextures
extends VBoxContainer
## Morpheas's 2D preview of textures (in the preview's panel, in place of the 3D view):
## a procedural texture adapter's (MorpheasAdaptersTex - its images, a 3D texture's
## slices, a canvas or a sky drawn into a viewport), or a material's texture opened
## from the inspector. Drag to pan, the wheel zooms, F or a double-click fits it;
## Tile repeats it 3 x 3 (its seams show), RGB / R / G / B / A pick the channels
## (one shown as grey), a 3D texture's Slice slider walks its depth. The textures are
## made on the main thread from what the build's worker made (images: an upload each).
## Picker: the project's images (res://, imported) and the procedural textures, to put
## on a material in the inspector.
##
##   A texture's description (from a build): {name, kind: "image" (image) | "3d" (images) |
##   "viewport" (size, make: Callable -> a Node drawn into a SubViewport of its own; world_3d),
##   shader (a shader file it's drawn by, opened by Shader)} - make_texture() gives its Texture.

signal back_to_3d
signal open_shader(path: String)

const CHANNELS := ["RGB", "R", "G", "B", "A"]

var entries: Array = []          # [{name, desc} or {name, tex, shader}]
var current := -1
var tex: Texture                 # what's drawn now (a 3D texture: its slice)
var channel := 0
var tiling := false
var zoom := 1.0
var pan := Vector2.ZERO
var slice := 0

var _which: OptionButton
var _info: Label
var _slice: HSlider
var _slice_box: HBoxContainer
var _shader_btn: Button
var _tile_btn: Button
var _chan_btns: Array = []
var _canvas: Control
var _pic: Control
var _viewports: Array = []       # the SubViewports the shown set draws into
var _images3d: Array = []
var _slice_tex: ImageTexture
var _drag := false
var _auto_fit := true            # (fitted till you zoom or pan: a resize fits it again)

static var _chan_shader: Shader


func _ready() -> void:
	add_theme_constant_override("separation", 2)
	var row := HFlowContainer.new()
	row.name = "TextureBar"
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	add_child(row)
	row.add_child(_btn("3D preview", "ships", "", "Back to the 3D preview of the build.", func(): back_to_3d.emit()))
	_which = OptionButton.new()
	_which.name = "Which"
	_which.focus_mode = FOCUS_NONE
	_which.add_theme_font_size_override("font_size", 14)
	_which.custom_minimum_size.y = 28
	EditorIcons.compact(_which, 6)
	_which.tooltip_text = EditorIcons.tip("Texture", "", "Which of the build's textures is shown.")
	_which.item_selected.connect(func(i): show_entry(i))
	row.add_child(_which)
	var group := ButtonGroup.new()
	for i in CHANNELS.size():
		var b := Button.new()
		b.text = CHANNELS[i]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.custom_minimum_size = Vector2(28, 28)
		EditorIcons.compact(b, 4)
		b.button_pressed = i == 0
		b.tooltip_text = EditorIcons.tip("Channel " + CHANNELS[i], "", "All the colours (and alpha)." if i == 0 else "Only this channel, as grey.")
		var k := i
		b.toggled.connect(func(on): if on: set_channel(k))
		row.add_child(b)
		_chan_btns.append(b)
	_tile_btn = Button.new()
	_tile_btn.name = "Tile"
	_tile_btn.toggle_mode = true
	EditorIcons.small(_tile_btn, "grid", EditorIcons.tip("Tiling", Keybinds.ref("tex_tiling"), "Repeats it 3 x 3: its seams show."))
	_tile_btn.toggled.connect(func(on): tiling = on; _pic.queue_redraw())
	row.add_child(_tile_btn)
	_slice_box = HBoxContainer.new()
	_slice_box.add_child(UI.label("Slice", 14, UI.TEXT_DIM))
	_slice = HSlider.new()
	_slice.name = "Slice"
	_slice.custom_minimum_size.x = 140
	_slice.step = 1
	_slice.tooltip_text = EditorIcons.tip("Slice", "", "The 3D texture's depth: the slice shown.")
	_slice.value_changed.connect(func(v): set_slice(int(v)))
	_slice_box.add_child(_slice)
	_slice_box.visible = false
	row.add_child(_slice_box)
	_shader_btn = _btn("Its shader", "open", "", "Opens the shader that draws it in the code editor (edits apply live).", func():
		var e: Dictionary = entries[current] if current >= 0 and current < entries.size() else {}
		var sp := str(e.get("shader", (e.get("desc", {}) as Dictionary).get("shader", "")))
		if sp != "":
			open_shader.emit(sp))
	_shader_btn.visible = false
	row.add_child(_shader_btn)
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.clip_contents = true
	_canvas.size_flags_vertical = SIZE_EXPAND_FILL
	_canvas.mouse_filter = MOUSE_FILTER_STOP
	_canvas.focus_mode = FOCUS_CLICK
	_canvas.set_meta("no_tip", true)   # (no hover help over the preview)
	_canvas.draw.connect(_draw_checker)
	_canvas.gui_input.connect(_canvas_input)
	_canvas.resized.connect(func():
		if _auto_fit:
			fit()
		_pic.queue_redraw())
	add_child(_canvas)
	_pic = Control.new()
	_pic.name = "Picture"
	_pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_pic.mouse_filter = MOUSE_FILTER_IGNORE
	_pic.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_pic.material = channel_material()
	_pic.draw.connect(_draw_pic)
	_canvas.add_child(_pic)
	_info = UI.label("", 14, UI.TEXT_DIM)
	_info.name = "TextureInfo"
	_info.clip_text = true
	_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_info)


func _btn(title: String, icon: String, keys: String, help: String, cb: Callable) -> Button:
	return EditorIcons.small(UI.button("", cb, 14), icon, EditorIcons.tip(title, keys, help))


## The channel picker's shader (CosmosWarm-style: one, shared; tiny).
static func channel_material() -> ShaderMaterial:
	if _chan_shader == null:
		_chan_shader = Shader.new()
		_chan_shader.code = "shader_type canvas_item;\nuniform int channel = 0;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n\tif (channel == 1) { COLOR = vec4(c.rrr, 1.0); }\n\telse if (channel == 2) { COLOR = vec4(c.ggg, 1.0); }\n\telse if (channel == 3) { COLOR = vec4(c.bbb, 1.0); }\n\telse if (channel == 4) { COLOR = vec4(c.aaa, 1.0); }\n\telse { COLOR = c; }\n}\n"
	var m := ShaderMaterial.new()
	m.shader = _chan_shader
	return m


# --- What's shown ----------------------------------------------------------------------------

## A build's textures (descriptions, made on its worker): their Textures made now (the main
## thread: uploads, viewports), the 3D preview's quads use them too. The last set's viewports go.
func prepare(descs: Array) -> void:
	var again := descs.size() == entries.size() and current >= 0 and entries.all(func(e): return e.has("desc"))   # (the same textures rebuilt: kept where you were)
	var at := current
	for vp in _viewports:
		if is_instance_valid(vp):
			vp.queue_free()
	_viewports.clear()
	entries.clear()
	for d: Dictionary in descs:
		make_texture(d, self)
		if d.get("_vp") is SubViewport:
			_viewports.append(d["_vp"])
		entries.append({"name": str(d.get("name", "texture")), "desc": d})
	_fill_which()
	if not entries.is_empty():
		show_entry(at if again else 0, not again)


## One texture (a material's, from the inspector) shown alone: `shader` the file it's on.
func show_texture(t: Texture, name: String, shader := "") -> void:
	entries = [{"name": name, "tex": t, "shader": shader}]
	_fill_which()
	show_entry(0)


func _fill_which() -> void:
	_which.clear()
	for e in entries:
		_which.add_item(str(e["name"]))
	_which.visible = entries.size() > 1


func show_entry(i: int, refit := true) -> void:
	if i < 0 or i >= entries.size():
		return
	current = i
	_which.select(i)
	var e: Dictionary = entries[i]
	var t: Texture = e.get("tex") if e.has("tex") else (e["desc"] as Dictionary).get("_tex")
	_images3d = []
	if t is Texture3D:
		_images3d = (e["desc"] as Dictionary).get("images", []) if e.has("desc") else []
		if _images3d.is_empty():
			_images3d = (t as Texture3D).get_data()
		_slice.max_value = maxi(_images3d.size() - 1, 0)
		_slice.set_value_no_signal(clampi(slice, 0, int(_slice.max_value)) if slice > 0 else int(_slice.max_value) / 2)
		_slice_box.visible = true
		set_slice(int(_slice.value))
	else:
		_slice_box.visible = false
		tex = t
	_shader_btn.visible = str(e.get("shader", (e.get("desc", {}) as Dictionary).get("shader", ""))) != ""
	if refit:
		fit()
	_pic.queue_redraw()
	_show_info()


func set_slice(z: int) -> void:
	if _images3d.is_empty():
		return
	slice = clampi(z, 0, _images3d.size() - 1)
	var img: Image = _images3d[slice]
	if _slice_tex and _slice_tex.get_size() == Vector2(img.get_size()) and _slice_tex.get_format() == img.get_format():
		_slice_tex.update(img)
	else:
		_slice_tex = ImageTexture.create_from_image(img)
	tex = _slice_tex
	_pic.queue_redraw()
	_show_info()


func set_channel(c: int) -> void:
	channel = c
	(_pic.material as ShaderMaterial).set_shader_parameter("channel", c)
	for i in _chan_btns.size():
		(_chan_btns[i] as Button).set_pressed_no_signal(i == c)
	_pic.queue_redraw()


func set_tiling(on: bool) -> void:
	tiling = on
	_tile_btn.set_pressed_no_signal(on)
	_pic.queue_redraw()


func _show_info() -> void:
	var e: Dictionary = entries[current] if current >= 0 and current < entries.size() else {}
	var t: Texture = e.get("tex") if e.has("tex") else (e.get("desc", {}) as Dictionary).get("_tex")
	_info.text = describe(t) + ("   ·   slice %d of %d" % [slice + 1, _images3d.size()] if not _images3d.is_empty() else "") + \
		("   ·   " + str((e.get("desc", {}) as Dictionary).get("note", "")) if str((e.get("desc", {}) as Dictionary).get("note", "")) != "" else "")


## A texture in words: its kind, size, format, mipmaps, file.
static func describe(t: Texture) -> String:
	if t == null:
		return "no texture"
	var s := ""
	if t is Texture3D:
		var t3 := t as Texture3D
		s = "3D texture %d x %d x %d, %s" % [t3.get_width(), t3.get_height(), t3.get_depth(), _fmt(t3.get_format())]
	elif t is Texture2D:
		var t2 := t as Texture2D
		s = "%d x %d" % [t2.get_width(), t2.get_height()]
		if t is ViewportTexture:
			s += ", drawn live"
		else:
			var img := t2.get_image() if not t is ViewportTexture and t2.get_width() * t2.get_height() <= 4096 * 4096 else null
			if img:
				s += ", %s%s" % [_fmt(img.get_format()), ", mipmaps" if img.has_mipmaps() else ""]
	else:
		s = t.get_class()
	if t.resource_path != "" and not t.resource_path.contains("::"):
		s += "   ·   " + t.resource_path
	return s


static func _fmt(f: int) -> String:
	var names := {Image.FORMAT_L8: "L8", Image.FORMAT_LA8: "LA8", Image.FORMAT_R8: "R8", Image.FORMAT_RG8: "RG8", Image.FORMAT_RGB8: "RGB8",
		Image.FORMAT_RGBA8: "RGBA8", Image.FORMAT_RF: "RF", Image.FORMAT_RGBAF: "RGBAF", Image.FORMAT_RGBAH: "RGBAH", Image.FORMAT_DXT1: "DXT1",
		Image.FORMAT_DXT5: "DXT5", Image.FORMAT_BPTC_RGBA: "BPTC", Image.FORMAT_ETC2_RGBA8: "ETC2"}
	return str(names.get(f, "format %d" % f))


## The SubViewports the shown textures draw into (their materials: MorpheasShader's live edits reach them).
func roots() -> Array:
	return _viewports.filter(func(v): return is_instance_valid(v))


# --- Drawing ------------------------------------------------------------------------------------

## The picture's rect in the canvas (zoom, pan; centred).
func pic_rect() -> Rect2:
	var sz := _tex_size()
	var r := Rect2(_canvas.size * 0.5 + pan - sz * zoom * 0.5, sz * zoom)
	return r


func _tex_size() -> Vector2:
	if tex is Texture2D:
		return Vector2((tex as Texture2D).get_size())
	return Vector2(256, 256)


func fit() -> void:
	var sz := _tex_size()
	var room := _canvas.size if _canvas.size.x > 8 else Vector2(512, 400)
	zoom = clampf(minf(room.x / sz.x, room.y / sz.y) * 0.92, 0.01, 64.0)
	if tiling:
		zoom /= 3.0
	pan = Vector2.ZERO
	_auto_fit = true
	_filter()
	_canvas.queue_redraw()
	_pic.queue_redraw()


func _draw_checker() -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(0.03, 0.025, 0.02))
	var r := pic_rect()
	if tiling:
		r = Rect2(r.position - r.size, r.size * 3.0)
	r = r.intersection(Rect2(Vector2.ZERO, _canvas.size))
	var cell := 12.0
	var y := r.position.y
	var row := 0
	while y < r.end.y:
		var x := r.position.x
		var col := row % 2
		while x < r.end.x:
			_canvas.draw_rect(Rect2(x, y, minf(cell, r.end.x - x), minf(cell, r.end.y - y)), Color(0.16, 0.14, 0.12) if col % 2 == 0 else Color(0.1, 0.09, 0.08))
			x += cell
			col += 1
		y += cell
		row += 1


func _draw_pic() -> void:
	if not tex is Texture2D:
		return
	var r := pic_rect()
	if tiling:
		(_pic as CanvasItem).draw_texture_rect(tex, Rect2(r.position - r.size, r.size * 3.0), true)
		for k in [1, 2]:
			var c := Color(1.0, 0.62, 0.3, 0.35)
			_pic.draw_line(Vector2(r.position.x - r.size.x + r.size.x * k, r.position.y - r.size.y), Vector2(r.position.x - r.size.x + r.size.x * k, r.end.y + r.size.y), c, 1.0)
			_pic.draw_line(Vector2(r.position.x - r.size.x, r.position.y - r.size.y + r.size.y * k), Vector2(r.end.x + r.size.x, r.position.y - r.size.y + r.size.y * k), c, 1.0)
	else:
		_pic.draw_texture_rect(tex, r, false)


func _canvas_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(mb.position, 1.15)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(mb.position, 1.0 / 1.15)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
			_drag = mb.pressed
			if mb.pressed:
				_canvas.grab_focus()
			if mb.pressed and mb.double_click:
				fit()
		_canvas.accept_event()
	var mm := event as InputEventMouseMotion
	if mm and _drag:
		pan += mm.relative
		_auto_fit = false
		_canvas.queue_redraw()
		_pic.queue_redraw()
		_canvas.accept_event()
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		if Keybinds.pressed(k, "tex_fit"):   # (Keybinds' actions - Settings > Controls)
			fit()
			_canvas.accept_event()
		elif Keybinds.pressed(k, "tex_tiling"):
			set_tiling(not tiling)
			_canvas.accept_event()


## Close up the pixels show as they are (nearest), further out smoothed.
func _filter() -> void:
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if zoom >= 2.0 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _zoom_at(at: Vector2, k: float) -> void:
	var c := _canvas.size * 0.5 + pan
	zoom = clampf(zoom * k, 0.01, 64.0)
	_auto_fit = false
	_filter()
	pan += (at - c) * (1.0 - k)
	_canvas.queue_redraw()
	_pic.queue_redraw()


# --- Textures from descriptions (main thread) ----------------------------------------------------

## The Texture of a build's description (made once: desc["_tex"]). A "viewport" one draws into a
## SubViewport put under `host` (desc["_vp"]).
static func make_texture(d: Dictionary, host: Node) -> Texture:
	if d.get("_tex") is Texture:
		return d["_tex"]
	var t: Texture = null
	match str(d.get("kind", "image")):
		"image":
			var img: Image = d.get("image")
			if img and not img.is_empty():
				t = ImageTexture.create_from_image(img)
		"3d":
			var imgs: Array = d.get("images", [])
			if not imgs.is_empty():
				var data: Array[Image] = []
				for im: Image in imgs:
					data.append(im)
				var f: Image = data[0]
				var t3 := ImageTexture3D.new()
				t3.create(f.get_format(), f.get_width(), f.get_height(), data.size(), false, data)
				t = t3
				d["_slice"] = ImageTexture.create_from_image(data[data.size() / 2])
		"viewport":
			var vp := SubViewport.new()
			vp.name = "TextureView"
			vp.size = d.get("size", Vector2i(512, 512))
			vp.transparent_bg = not bool(d.get("world_3d", false))   # (a 3D world's sky is its background)
			vp.own_world_3d = bool(d.get("world_3d", false))
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			var made: Variant = (d["make"] as Callable).call() if d.get("make") is Callable else null
			if made is Node:
				vp.add_child(made)
			if host:
				host.add_child(vp)
			d["_vp"] = vp
			t = vp.get_texture()
	d["_tex"] = t
	return t


## The 3D preview's material for a texture's quad: the texture as it is (unshaded), a 3D one's middle slice.
static func quad_material(d: Dictionary) -> Material:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var t: Texture = d.get("_slice") if d.get("_slice") is Texture2D else d.get("_tex")
	if t is Texture2D:
		m.albedo_texture = t
	return m


# --- The picker: a texture of the project, or a procedural one ------------------------------------

static var _files: Array = []
static var _files_task := -1
static var _files_out: Array = []


## (Worker) The project's images (imported: loadable), res:// - not external/ - sorted.
static func scan_images() -> Array:
	var out: Array = []
	_scan_dir("res://", out)
	out.sort()
	return out


static func _scan_dir(d: String, out: Array) -> void:
	var da := DirAccess.open(d)
	if da == null:
		return
	for f in da.get_files():
		if f.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp", "svg", "tga", "exr", "hdr", "bmp"]:
			var p := d.path_join(f)
			if FileAccess.file_exists(p + ".import"):
				out.append(p)
	for s in da.get_directories():
		if s.begins_with(".") or s in ["external", "addons", "build", "export"] or FileAccess.file_exists(d.path_join(s).path_join(".gdignore")):
			continue
		_scan_dir(d.path_join(s), out)


## The project's images: [] while the scan (started now, on a worker) is running.
static func image_files() -> Array:
	if not _files.is_empty():
		return _files
	if _files_task < 0:
		var out := _files_out
		_files_task = WorkerThreadPool.add_task(func(): out.append_array(scan_images()), false, "morpheas images")
	elif WorkerThreadPool.is_task_completed(_files_task):
		WorkerThreadPool.wait_for_task_completion(_files_task)
		_files_task = -1
		_files = _files_out.duplicate()
	return _files


## A panel to pick a texture: the procedural ones (`procedural`: [[id, label]]) and the project's
## images, with a look at the one selected. `done(kind ("file" / "adapter"), value (path / id))`.
class Picker extends PopupPanel:
	var done: Callable
	var procedural: Array = []
	var _filter: LineEdit
	var _list: ItemList
	var _look: TextureRect
	var _about: Label
	var _loading := ""

	func _ready() -> void:
		name = "TexturePicker"
		theme = NeonTheme.build()
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		add_child(box)
		box.add_child(UI.label("SWAP THE TEXTURE", 18, Color(1.0, 0.62, 0.3)))
		_filter = LineEdit.new()
		_filter.placeholder_text = "Find a texture"
		_filter.add_theme_font_size_override("font_size", 14)
		_filter.tooltip_text = EditorIcons.tip("Find a texture", "", "Narrows the list to the textures whose name or path has this in it.")
		_filter.text_changed.connect(func(_t): _fill())
		box.add_child(_filter)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.custom_minimum_size = Vector2(760, 420)
		box.add_child(row)
		_list = ItemList.new()
		_list.name = "Textures"
		_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_theme_font_size_override("font_size", 14)
		_list.item_selected.connect(_on_sel)
		_list.item_activated.connect(func(_i): _use())
		row.add_child(_list)
		var side := VBoxContainer.new()
		side.custom_minimum_size.x = 260
		row.add_child(side)
		_look = TextureRect.new()
		_look.custom_minimum_size = Vector2(256, 256)
		_look.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_look.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		side.add_child(_look)
		_about = UI.label("", 14, UI.TEXT_DIM)
		_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_about.custom_minimum_size.x = 256
		side.add_child(_about)
		var btns := HBoxContainer.new()
		var use := UI.button("", _use, 14)
		use.focus_mode = Control.FOCUS_NONE
		btns.add_child(EditorIcons.dress(use, "accept", EditorIcons.tip("Use it", "Enter", "Puts it on the material (the preview's copy)."), "Use"))
		var cancel := UI.button("", func(): hide(); queue_free(), 14)
		cancel.focus_mode = Control.FOCUS_NONE
		btns.add_child(EditorIcons.dress(cancel, "close", EditorIcons.tip("Cancel", "Esc", "Changes nothing."), "Cancel"))
		box.add_child(btns)
		_fill()

	func _process(_dt: float) -> void:
		if _list.item_count <= procedural.size() and not MorpheasTextures.image_files().is_empty():
			_fill()
		if _loading != "":
			var st := ResourceLoader.load_threaded_get_status(_loading)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				var r: Resource = ResourceLoader.load_threaded_get(_loading)
				_loading = ""
				if r is Texture2D:
					_look.texture = r
					_about.text = MorpheasTextures.describe(r)
			elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				_loading = ""

	func _fill() -> void:
		var f := _filter.text.strip_edges().to_lower()
		_list.clear()
		for p in procedural:
			if f == "" or str(p[1]).to_lower().contains(f):
				var i := _list.add_item("Procedural: " + str(p[1]))
				_list.set_item_metadata(i, ["adapter", str(p[0])])
				_list.set_item_custom_fg_color(i, NeonTheme.HEAD)
		var n := 0
		for p in MorpheasTextures.image_files():
			if f == "" or str(p).to_lower().contains(f):
				var i := _list.add_item(str(p).trim_prefix("res://"))
				_list.set_item_metadata(i, ["file", str(p)])
				n += 1
				if n >= 3000:
					break

	func _on_sel(i: int) -> void:
		var md: Array = _list.get_item_metadata(i)
		_look.texture = null
		if md[0] == "file":
			_about.text = str(md[1])
			_loading = str(md[1])
			ResourceLoader.load_threaded_request(_loading, "Texture2D")
		else:
			_about.text = "made by its generator (Textures): live on the preview only - it has no file to write into the code"

	func _use() -> void:
		var s := _list.get_selected_items()
		if s.is_empty():
			return
		var md: Array = _list.get_item_metadata(s[0])
		hide()
		queue_free()
		if done.is_valid():
			done.call(str(md[0]), str(md[1]))
