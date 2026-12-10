extends RefCounted
## Edit mode's display settings (the user, 2026-12-10: "make vertex and edge size, vertex and edge color customisable in
## settings" ... "make also the color wireframe and its transparency a setting"): the ECurve cage's vertex size, edge
## width and their colours, the wireframe's colour and transparency. Kept in the editor's own file (its section
## "edit_view"); every change bumps Engine meta "edit_view_ver" - the drawings read it and rebuild (live, no restart).
## The controls (build_ui) are the same in the game's Settings (Editor) and Morpheas's Tools > Properties.
## No class_name (loaded by path): const CagePrefs := preload("res://scripts/editor/mesh/curve/cage_prefs.gd").

const FILE := "user://editor_layout.cfg"
const SECTION := "edit_view"
const DEFAULTS := {
	"vertex_size": 8.5,                          # px
	"edge_width": 1.7,                           # px (30% over a pixel, twice - the user, 2026-12-10)
	"vertex_color": Color(0.35, 1.0, 0.35, 1.0),
	"edge_color": Color(0.0, 0.85, 0.15, 1.0),
	"wire_color": Color(0.55, 0.85, 1.0, 1.0),
	"wire_alpha": 0.55,                          # 0 clear .. 1 solid
	"wire_width": 1.0,                           # px
	"face_color": Color(1.0, 0.62, 0.15, 1.0),   # the selected faces' fill
	"face_alpha": 0.28,
}
## [key, label, kind, min, max, step, tooltip]
const ROWS := [
	["vertex_size", "Vertex size", "px", 2.0, 24.0, 0.5, "How big Edit mode draws the ECurve vertices (pixels)."],
	["vertex_color", "Vertex colour", "color", 0, 0, 0, "The ECurve vertices' colour in Edit mode."],
	["edge_width", "Edge width", "px", 1.0, 8.0, 0.5, "How thick Edit mode draws the ECurve edges (pixels)."],
	["edge_color", "Edge colour", "color", 0, 0, 0, "The ECurve edges' colour in Edit mode."],
	["wire_color", "Wireframe colour", "color", 0, 0, 0, "The wireframe's colour (Wireframe, Shift+W)."],
	["wire_alpha", "Wireframe opacity", "pct", 0.05, 1.0, 0.05, "How solid the wireframe is: low - see-through, 100% - solid."],
	["wire_width", "Wireframe width", "px", 1.0, 6.0, 0.5, "How thick the wireframe's lines are (pixels)."],
	["face_color", "Face colour", "color", 0, 0, 0, "The selected ECurve faces' colour in Edit mode."],
	["face_alpha", "Face opacity", "pct", 0.05, 1.0, 0.05, "How solid the selected faces' colour is: low - see-through, 100% - solid."],
]

static var _cache := {}
static var _ver := -1


## The setting `key` (its default when not set).
static func value(key: String) -> Variant:
	var v := version()
	if v != _ver:
		_cache = {}
		var c := ConfigFile.new()
		if c.load(FILE) == OK:
			for k in DEFAULTS:
				_cache[k] = c.get_value(SECTION, k, DEFAULTS[k])
		_ver = v
	return _cache.get(key, DEFAULTS[key])


## Changes every time a setting does (what the drawings key their rebuilds on).
static func version() -> int:
	return int(Engine.get_meta("edit_view_ver", 0))


static func set_value(key: String, v: Variant) -> void:
	var c := ConfigFile.new()
	c.load(FILE)
	c.set_value(SECTION, key, v)
	c.save(FILE)
	Engine.set_meta("edit_view_ver", version() + 1)


static func reset() -> void:
	var c := ConfigFile.new()
	c.load(FILE)
	if c.has_section(SECTION):
		c.erase_section(SECTION)
	c.save(FILE)
	Engine.set_meta("edit_view_ver", version() + 1)


## The selected faces' fill: its colour with its opacity.
static func face_tint() -> Color:
	var c: Color = value("face_color")
	return Color(c.r, c.g, c.b, float(value("face_alpha")))


## The wireframe's tint: its colour with its opacity.
static func wire_tint() -> Color:
	var c: Color = value("wire_color")
	return Color(c.r, c.g, c.b, float(value("wire_alpha")))


## The controls: a row a setting (a slider with its value, or a colour button) and Reset. `font` - the labels' size.
static func build_ui(font := 18) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "EditViewPrefs"
	box.add_theme_constant_override("separation", 8)
	var rows := {}
	for r: Array in ROWS:
		var key: String = r[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.tooltip_text = str(r[6])
		var l := Label.new()
		l.text = str(r[1])
		l.custom_minimum_size.x = 190
		l.add_theme_font_size_override("font_size", maxi(font, 14))
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(l)
		if r[2] == "color":
			var cb := ColorPickerButton.new()
			cb.custom_minimum_size = Vector2(120, 30)
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.edit_alpha = false
			cb.tooltip_text = str(r[6])
			cb.color = value(key)
			cb.color_changed.connect(func(c: Color): set_value(key, c))
			row.add_child(cb)
			rows[key] = cb
		else:
			var s := HSlider.new()
			s.min_value = float(r[3])
			s.max_value = float(r[4])
			s.step = float(r[5])
			s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			s.value = float(value(key))
			s.tooltip_text = str(r[6])
			var num := Label.new()
			num.custom_minimum_size.x = 64
			num.add_theme_font_size_override("font_size", maxi(font, 14))
			var pct: bool = r[2] == "pct"
			var show := func(x: float): num.text = ("%d%%" % roundi(x * 100.0)) if pct else ("%.1f px" % x)
			show.call(s.value)
			s.value_changed.connect(func(x: float): show.call(x); set_value(key, x))
			row.add_child(s)
			row.add_child(num)
			rows[key] = s
		box.add_child(row)
	var reset_b := Button.new()
	reset_b.text = "Reset to defaults"
	reset_b.tooltip_text = "The vertices', edges', faces' and wireframe's sizes and colours back to how they came."
	reset_b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset_b.add_theme_font_size_override("font_size", maxi(font, 14))
	reset_b.pressed.connect(func():
		reset()
		for k in rows:
			var w: Control = rows[k]
			if w is ColorPickerButton:
				(w as ColorPickerButton).color = value(k)
			else:
				(w as HSlider).value = float(value(k)))
	box.add_child(reset_b)
	return box
