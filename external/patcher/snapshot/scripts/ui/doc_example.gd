extends PanelContainer
## A live example inside a page of the docs (the Archive's books, data/docs/*.md) - made by the game's own code, never
## a picture. One line of a page asks for it (EditorDocs.blocks reads them; DocBlocks lays the page out):
##   ::asset <adapter id> [emp=<empire>] [<param>=<value>...] | caption
##       any of Morpheas's generated assets (MorpheasAdapters: ship, station, town, flora, char_minoan...) built on a
##       worker exactly as Morpheas and the game build it (MorpheasThumbs.make), in a little 3D world of its own (AssetView's
##       studio): drag to turn it round, drag with the right button (up / down) to come closer or go back, a double
##       click to frame it again. The wheel is never the view's: it scrolls the page (the user's call).
##   ::source <res path> <func name> | caption
##       a function of the game's code, read from its file as it is now (so it never goes stale), coloured as code.
##   ::gui <screen>[:<state>] <element> [<element>...] | caption
##       one of the game's screens, made by its code and shown live (DocGui - shown, never used), each element named
##       ringed by a round-cornered glow that slowly blinks: what the text is talking about, where it is.
##   ::demo <name> [args...] | caption
##       a small 2D example drawn by the game's code (DEMOS below: the cursors, the theme's colours, a key's binding...).
##   ```proteas ... ```   (a fenced block)
##       Proteas code you can edit and run (Run): its value or error shown under it - the console's REPL (pt_run).
##   ``` ... ```  (any other fence)
##       code shown, coloured, not run.
## No class name (loaded by path - live reload): DocExample.make(block) -> Control.

const RUN := "res://scripts/proteas/pt_run.gd"
const EDITOR := "res://scripts/editor/proteas_editor.gd"
const ASSET_VIEW := "res://scripts/ui/asset_view.gd"
const VIEW_H := 340.0
const TURN := 0.01      # (rad a pixel dragged)
const ZOOM := 1.12      # (right-drag: this much closer / further for 12 px)
## 2D demos: name -> what it shows (each `_demo_<name>(args)`).
const DEMOS := {
	"cursors": "The game's mouse cursors - the pointer and the text cursor - as the game draws them.",
	"palette": "The interface's colours (NeonTheme) - every panel, text and highlight takes its colour from these.",
	"keys": "The keys bound to actions now (your Settings > Controls) - e.g. ::demo keys console ec_screenshot.",
	"fonts": "The game's two typefaces at the sizes the interface uses.",
}

static var _adapters: Array = []


## The control for one block of a page ({ex: kind, args: [...], caption} or {code, lang, caption}); null if unknown.
static func make(block: Dictionary) -> Control:
	var me: PanelContainer = load("res://scripts/ui/doc_example.gd").new()
	me.set_meta("block", block)
	return me


func _ready() -> void:
	var b: Dictionary = get_meta("block", {}) if has_meta("block") else {}
	add_theme_stylebox_override("panel", NeonTheme.box(Color(NeonTheme.HEAD, 0.55), Color(NeonTheme.BG, 0.92), 1, 6))
	size_flags_horizontal = SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var body: Control = null
	if b.has("code"):
		body = _code(str(b["code"]), str(b.get("lang", "")))
	else:
		var args: Array = b.get("args", [])
		match str(b.get("ex", "")):
			"asset":
				body = _asset(args)
			"source":
				body = _source(args)
			"demo":
				body = _demo(args)
			"gui":
				body = _gui(args)
	if body == null:
		body = _note("This example (%s) isn't one the game knows." % str(b.get("ex", "?")))
	col.add_child(body)
	var cap := str(b.get("caption", ""))
	if cap != "":
		var l := Label.new()
		l.text = cap
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", NeonTheme.TEXT_DIM)
		col.add_child(l)


static func _note(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", NeonTheme.TEXT_DIM)
	return l


# --- ::asset - a generated asset in 3D, turned with the mouse ---------------------------------------------------------

static func adapter(id: String) -> Dictionary:
	if _adapters.is_empty():
		_adapters = MorpheasAdapters.all()
	return MorpheasAdapters.find(_adapters, id)


func _asset(args: Array) -> Control:
	if args.is_empty():
		return null
	var a := adapter(str(args[0]))
	if a.is_empty():
		return _note("No asset called \"%s\" (Morpheas's Generated list has them all)." % str(args[0]))
	var box := SubViewportContainer.new()
	box.name = "View3D"
	box.stretch = true
	box.custom_minimum_size = Vector2(0, VIEW_H)
	box.mouse_filter = Control.MOUSE_FILTER_PASS   # (what it doesn't take - the wheel - goes on to the page's scroll)
	box.mouse_default_cursor_shape = Control.CURSOR_DRAG
	box.tooltip_text = "%s - drag to turn it round, right-drag to come closer or go back, a double click to frame it again." % str(a.get("label", args[0]))
	var vp := SubViewport.new()
	vp.name = "View"
	load(ASSET_VIEW)._setup_viewport(vp)
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	box.add_child(vp)
	var wait := _note("Building %s..." % str(a.get("label", args[0])))
	wait.name = "Wait"
	wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(wait)
	box.gui_input.connect(func(e: InputEvent) -> void: _view_input(box, e))
	box.resized.connect(func() -> void: _reframe(box))
	# (built once, kept: DocWarm - most are built at the title already; this one asked for first if not)
	box.set_meta("args", args)
	load("res://scripts/ui/doc_warm.gd").node(get_tree()).call_deferred("want", args, true)
	box.set_meta("yaw", 0.0)
	box.set_meta("pitch", 0.0)
	box.set_meta("zoom", 1.0)
	return box


static func _value(t: String) -> Variant:
	if t.is_valid_int():
		return int(t)
	if t.is_valid_float():
		return float(t)
	if t == "true" or t == "false":
		return t == "true"
	return t


func _process(_delta: float) -> void:
	var gui := find_child("GuiView", true, false) as TextureRect
	if gui != null and gui.is_visible_in_tree():
		_gui_tick(gui)
	var box := find_child("View3D", true, false) as SubViewportContainer
	if box == null or box.has_meta("model") or not box.has_meta("args"):
		return
	var W: GDScript = load("res://scripts/ui/doc_warm.gd")
	var args: Array = box.get_meta("args")
	var m: Node3D = W.copy(args)
	var wait := box.get_node_or_null("Wait") as Label
	if m == null:
		if W.did_fail(args) and wait:
			wait.text = "This asset couldn't be built here."
			box.remove_meta("args")
		return
	if wait:
		wait.queue_free()
	(box.get_node("View") as SubViewport).get_node("Pivot").add_child(m)   # (a copy: the built model's meshes shared)
	box.set_meta("model", m)
	_reframe(box)


static func _reframe(box: SubViewportContainer) -> void:
	if not box.has_meta("model"):
		return
	var vp := box.get_node("View") as SubViewport
	var cam := vp.get_node("Camera") as Camera3D
	var m := box.get_meta("model") as Node3D
	load(ASSET_VIEW)._frame(cam, m, "three_quarter", box.size.x / maxf(1.0, box.size.y))
	box.set_meta("cam0", cam.global_transform)
	_place(box)


## The camera round the model: its framing turned by the drag (yaw, pitch) and moved in or out (zoom).
static func _place(box: SubViewportContainer) -> void:
	if not box.has_meta("cam0"):
		return
	var cam := (box.get_node("View") as SubViewport).get_node("Camera") as Camera3D
	var t0: Transform3D = box.get_meta("cam0")
	var pivot := Vector3.ZERO
	var off := t0.origin - pivot
	var yaw := float(box.get_meta("yaw"))
	var pitch := float(box.get_meta("pitch"))
	var turned := Basis(Vector3.UP, yaw) * off
	var side := turned.cross(Vector3.UP).normalized()
	if side.length() > 0.0:
		turned = Basis(side, pitch) * turned
	cam.global_position = pivot + turned * float(box.get_meta("zoom"))
	cam.look_at(pivot, Vector3.UP)


static func _view_input(box: SubViewportContainer, e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var r := (e as InputEventMouseMotion).relative
		box.set_meta("yaw", float(box.get_meta("yaw")) - r.x * TURN)
		box.set_meta("pitch", clampf(float(box.get_meta("pitch")) + r.y * TURN, -1.2, 1.2))
		_place(box)
		box.accept_event()
	elif e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_RIGHT:
		var z := float(box.get_meta("zoom")) * pow(ZOOM, (e as InputEventMouseMotion).relative.y / 12.0)   # (down: back)
		box.set_meta("zoom", clampf(z, 0.25, 4.0))
		_place(box)
		box.accept_event()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
			box.set_meta("yaw", 0.0)
			box.set_meta("pitch", 0.0)
			box.set_meta("zoom", 1.0)
			_place(box)
			box.accept_event()
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			box.accept_event()
	# (the wheel: not taken - the page scrolls)


# --- Code: Proteas to run, the game's own code to read ----------------------------------------------------------------

static func _editor(text: String, editable: bool) -> CodeEdit:
	var c := CodeEdit.new()
	c.text = text
	c.editable = editable
	c.scroll_fit_content_height = true
	c.gutters_draw_line_numbers = false
	c.wrap_mode = TextEdit.LINE_WRAPPING_NONE
	c.add_theme_font_override("font", NeonTheme.code_font())
	c.add_theme_font_size_override("font_size", 15)
	c.syntax_highlighter = load(EDITOR).highlighter(false)
	c.caret_blink = true
	c.set_meta("no_tip", true)
	c.custom_minimum_size = Vector2(0, 34)
	return c


func _code(text: String, lang: String) -> Control:
	var col := VBoxContainer.new()
	var ed := _editor(text.strip_edges(false, true), lang == "proteas")
	col.add_child(ed)
	if lang != "proteas":
		return col
	ed.tooltip_text = "Proteas - change it if you like, then Run."
	var row := HBoxContainer.new()
	var run := Button.new()
	run.text = "Run"
	run.tooltip_text = "Runs this Proteas in the game now (as the console's REPL does) and shows what it gives back."
	run.focus_mode = Control.FOCUS_NONE
	row.add_child(run)
	var out := RichTextLabel.new()
	out.bbcode_enabled = true
	out.fit_content = true
	out.scroll_active = false
	out.selection_enabled = true
	out.size_flags_horizontal = SIZE_EXPAND_FILL
	out.add_theme_font_override("normal_font", NeonTheme.code_font())
	out.add_theme_font_size_override("normal_font_size", 15)
	out.set_meta("no_tip", true)
	row.add_child(out)
	col.add_child(row)
	run.pressed.connect(func() -> void: _run(ed.text, out))
	return col


static func _run(code: String, out: RichTextLabel) -> void:
	out.text = ""
	var game: GDScript = load("res://scripts/proteas/pt_game.gd")
	var said: Array = []
	var before: Variant = game.get("out")
	game.set("out", func(v: Variant) -> void: said.append(str(v)))
	var r: Dictionary = await (load(RUN) as GDScript).eval(code)
	game.set("out", before)
	var lines: Array = []
	for s in said:
		lines.append("[color=#e8d8c0]" + str(s).replace("[", "[lb]") + "[/color]")
	if r.get("ok", false):
		if r.get("value") != null:
			lines.append("[color=#8fd8ff]→ " + str(r["value"]).left(2000).replace("[", "[lb]") + "[/color]")
		elif lines.is_empty():
			lines.append("[color=#8fa3b8]done[/color]")
	else:
		lines.append("[color=#ff7060]" + str(r.get("error", "error")).replace("[", "[lb]") + "[/color]")
	if is_instance_valid(out):
		out.text = "\n".join(lines)


## The function `name` of a script, as its file has it now (its doc comments above it too).
static func excerpt(path: String, name: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var start := -1
	for i in lines.size():
		var l := lines[i]
		if l.begins_with("func " + name + "(") or l.begins_with("static func " + name + "("):
			start = i
			break
	if start < 0:
		return ""
	var top := start
	while top > 0 and lines[top - 1].begins_with("##"):
		top -= 1
	var end := start + 1
	while end < lines.size():
		var l := lines[end]
		if l != "" and not l.begins_with("\t") and not l.begins_with(" ") and not l.begins_with("#"):
			break
		end += 1
	while end > start + 1 and lines[end - 1].strip_edges() == "":
		end -= 1
	while end > start + 1 and lines[end - 1].begins_with("##"):
		end -= 1   # (the next function's doc comment)
	return "\n".join(lines.slice(top, end))


func _source(args: Array) -> Control:
	if args.size() < 2:
		return null
	var t := excerpt(str(args[0]), str(args[1]))
	if t == "":
		return _note("%s has no function %s now." % [str(args[0]).get_file(), str(args[1])])
	var col := VBoxContainer.new()
	var where := _note("%s  ·  %s()" % [str(args[0]).trim_prefix("res://"), str(args[1])])
	where.add_theme_color_override("font_color", NeonTheme.INFO)
	col.add_child(where)
	var ed := _editor(t, false)
	ed.tooltip_text = "The game's own code, read from its file as it is now."
	col.add_child(ed)
	return col


# --- ::gui - a screen of the game, its elements ringed ----------------------------------------------------------------

const GLOW_PERIOD := 2.4   # s a blink (slow)
const GLOW_PAD := 8.0      # px round the element (on the page)
const GLOW_RADIUS := 12
const GLOW_COLOR := Color(0.45, 0.92, 1.0)   # (a bright cyan: stands out on the interface's orange)

func _gui(args: Array) -> Control:
	var G: GDScript = load("res://scripts/ui/doc_gui.gd")
	var w: Array = G.words(args)
	if w.is_empty():
		return null
	var key := str(w[0])
	if not G.SCREENS.has(key.get_slice(":", 0)):
		return _note("No screen called \"%s\" (DocGui.SCREENS has them)." % key)
	var pic := TextureRect.new()
	pic.name = "GuiView"
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(0, 360)
	pic.size_flags_horizontal = SIZE_EXPAND_FILL
	pic.mouse_filter = Control.MOUSE_FILTER_PASS   # (the wheel scrolls the page)
	pic.tooltip_text = "The game's own screen, as it looks now - its highlighted parts are the ones this page is about."
	pic.set_meta("screen", key)
	pic.set_meta("targets", w.slice(1))
	pic.resized.connect(func() -> void: pic.custom_minimum_size.y = roundf(pic.size.x * 9.0 / 16.0))
	var glow := Control.new()
	glow.name = "Glow"
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.draw.connect(func() -> void: _draw_glow(pic, glow))
	pic.add_child(glow)
	return pic


## Where the screen is drawn in `pic` (its texture fitted, centred): [offset, scale].
static func _fit(pic: TextureRect) -> Array:
	var s := Vector2(load("res://scripts/ui/doc_gui.gd").SIZE)
	var k := minf(pic.size.x / s.x, pic.size.y / s.y)
	return [(pic.size - s * k) * 0.5, k]


static func _draw_glow(pic: TextureRect, glow: Control) -> void:
	var rects: Array = pic.get_meta("rects", []) if pic.has_meta("rects") else []
	if rects.is_empty():
		return
	var f := _fit(pic)
	var t := Time.get_ticks_msec() / 1000.0
	var a := 0.45 + 0.55 * (0.5 + 0.5 * sin(t * TAU / GLOW_PERIOD))   # (slow: fades in and out, never gone)
	var col := GLOW_COLOR
	for r: Rect2 in rects:
		var box := Rect2(f[0] + r.position * f[1], r.size * f[1]).grow(GLOW_PAD)
		var fill := StyleBoxFlat.new()   # (a faint wash inside: the element stands out)
		fill.bg_color = Color(col, 0.10 * a)
		fill.set_corner_radius_all(GLOW_RADIUS)
		glow.draw_style_box(fill, box)
		for ring in range(6, -1, -1):   # (the glow: rings fading outwards, the edge last - on top)
			var sb := StyleBoxFlat.new()
			sb.draw_center = false
			sb.set_corner_radius_all(GLOW_RADIUS + ring * 3)
			sb.set_border_width_all(3 if ring == 0 else 3)
			sb.border_color = Color(col, a * (1.0 if ring == 0 else 0.45 / (ring + 0.5)))
			sb.anti_aliasing = true
			glow.draw_style_box(sb, box.grow(ring * 3.0))


## The live screen in, its elements' places read each frame (they move: a panel that opens, a list that scrolls).
func _gui_tick(pic: TextureRect) -> void:
	var G: GDScript = load("res://scripts/ui/doc_gui.gd")
	var key := str(pic.get_meta("screen"))
	if G.is_still(key):   # (Talos: a still - its picture and where its controls are)
		var st: Dictionary = G.still(get_tree(), key)
		if st.is_empty():
			return
		if pic.texture != st["tex"]:
			pic.texture = st["tex"]
		var rs: Array = []
		for what in pic.get_meta("targets"):
			rs.append_array(G.find_in(st["items"], str(what)))
		pic.set_meta("rects", rs)
		(pic.get_node("Glow") as Control).queue_redraw()
		return
	var vp: SubViewport = G.viewport(get_tree(), str(pic.get_meta("screen"))) if not pic.has_meta("vp") or not is_instance_valid(pic.get_meta("vp")) else pic.get_meta("vp")
	if vp == null:
		return
	pic.set_meta("vp", vp)
	if pic.texture != vp.get_texture():
		pic.texture = vp.get_texture()
	var rects: Array = []
	for what in pic.get_meta("targets"):
		rects.append_array(G.find(vp, str(what)))
	pic.set_meta("rects", rects)
	(pic.get_node("Glow") as Control).queue_redraw()


# --- ::demo - small 2D examples ---------------------------------------------------------------------------------------

func _demo(args: Array) -> Control:
	if args.is_empty() or not DEMOS.has(str(args[0])):
		return null
	var c: Control = call("_demo_" + str(args[0]), args.slice(1))
	if c != null and c.tooltip_text == "":
		c.tooltip_text = str(DEMOS[str(args[0])])
	return c


func _demo_cursors(_args: Array) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	var C: GDScript = load("res://scripts/ui/neon_cursor.gd")
	for pair in [["Pointer", C.image(64)], ["Text", C.image(64, C.IBEAM, C.IBEAM_SLIT)]]:
		var v := VBoxContainer.new()
		var t := TextureRect.new()
		t.texture = ImageTexture.create_from_image(pair[1])
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		t.custom_minimum_size = Vector2(110, 110)
		v.add_child(t)
		var l := _note(pair[0])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		row.add_child(v)
	return row


func _demo_palette(_args: Array) -> Control:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	var consts: Dictionary = (load("res://scripts/ui/neon_theme.gd") as GDScript).get_script_constant_map() if ResourceLoader.exists("res://scripts/ui/neon_theme.gd") else {}
	for n in ["CYAN", "PINK", "HEAD", "INFO", "TEXT", "TEXT_DIM", "BG", "BG_LIGHT"]:
		var cv: Variant = consts.get(n)
		if not cv is Color:
			continue
		var row := HBoxContainer.new()
		var sw := ColorRect.new()
		sw.color = cv
		sw.custom_minimum_size = Vector2(36, 24)
		sw.tooltip_text = "NeonTheme.%s  #%s" % [n, (cv as Color).to_html(false)]
		row.add_child(sw)
		var nl := _note(n)
		nl.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.add_child(nl)
		grid.add_child(row)
	return grid


func _demo_keys(args: Array) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 24)
	var kb: Node = Engine.get_main_loop().root.get_node_or_null("Keybinds") if Engine.get_main_loop() is SceneTree else null
	for a in args:
		var label := str(a)
		if kb != null:
			for act in kb.ACTIONS:
				if act[0] == a:
					label = str(act[2])
		var name_l := _note(label)
		name_l.autowrap_mode = TextServer.AUTOWRAP_OFF   # (a grid gives a wrapping label no width: a letter a line)
		grid.add_child(name_l)
		var k := Label.new()
		k.text = kb.keys_text(str(a)) if kb != null else "?"
		k.add_theme_color_override("font_color", Color("#ffd27a"))
		k.add_theme_font_size_override("font_size", 16)
		grid.add_child(k)
	return grid


func _demo_fonts(_args: Array) -> Control:
	var col := VBoxContainer.new()
	for spec in [[NeonTheme.heavy_font(), 28, "Atrapos Sans - titles"], [null, 17, "Atrapos Sans - the text of every page and panel"],
			[NeonTheme.code_font(), 15, "Hack - code: func build(seed: int) -> Node3D"]]:
		var l := Label.new()
		l.text = spec[2]
		if spec[0] != null:
			l.add_theme_font_override("font", spec[0])
		l.add_theme_font_size_override("font_size", spec[1])
		col.add_child(l)
	return col
