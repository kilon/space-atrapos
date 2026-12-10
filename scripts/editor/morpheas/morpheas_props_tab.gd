class_name MorpheasPropsTab
extends ScrollContainer
## Morpheas's Tools > Properties: the generated asset's properties (its script's PROPS - AssetProps): what it's like,
## each a slider by category - a number along its range, a type stepping through its names - with its value beside it
## and a button that puts its default back (each category's title bar: its own defaults; the top: every default).
## A change rebuilds the asset (Morpheas's knobs - saved with the scene, as the rest of its knobs are).

signal changed(key: String, value: Variant)

var _box: VBoxContainer
var _head: Label
var _reset_all: Button
var _cats: VBoxContainer
var _schema: Array = []
var _sig := ""                     # (the schema shown: its rows built again only when it changes)
var _rows := {}                    # key -> {slider, value, reset, row}
var _values := {}


func _init() -> void:
	name = "Properties"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)
	var top := HBoxContainer.new()
	_head = UI.label("", 14, NeonTheme.TEXT_DIM)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_head)
	_reset_all = _reset_btn("Reset all", "Every property back to its default: the asset as the game makes it.")
	_reset_all.name = "ResetAll"
	_reset_all.pressed.connect(func(): _reset(_keys_of(_schema)))
	top.add_child(_reset_all)
	_box.add_child(top)
	_cats = VBoxContainer.new()
	_cats.add_theme_constant_override("separation", 4)
	_box.add_child(_cats)
	show_props([], {})


## The asset's properties (`schema`: its PROPS) at `params`' values (the defaults where not set).
func show_props(schema: Array, params: Dictionary, title := "") -> void:
	var sig := var_to_str(schema)
	if sig != _sig:
		_sig = sig
		_schema = schema
		_build()
	_values = AssetProps.values_of(_schema, params)
	for k in _rows:
		_show_value(k)
	var n := AssetProps.count(_schema)
	_head.text = ("%s: %d properties" % [title, n] if title != "" else "%d properties" % n) if n > 0 else "No properties of its own."   # (its generator's knobs, if it has some, are under this)
	_reset_all.visible = n > 0


func _build() -> void:
	for c in _cats.get_children():
		_cats.remove_child(c)
		c.queue_free()
	_rows.clear()
	for c in _schema:
		if not (c is Array and c.size() >= 2 and c[1] is Array):
			continue
		var fc := FoldableContainer.new()
		fc.title = str(c[0])
		fc.name = "Cat_" + str(c[0]).validate_node_name()
		fc.add_theme_font_size_override("font_size", 14)
		var cr := _reset_btn("Reset " + str(c[0]), "This category's properties back to their defaults.")
		var keys := (c[1] as Array).map(func(d): return str(d[0]))
		cr.pressed.connect(func(): _reset(keys))
		fc.add_title_bar_control(cr)
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 2)
		fc.add_child(rows)
		for d in c[1]:
			if d is Array and d.size() >= 3:
				rows.add_child(_row(d))
		_cats.add_child(fc)


## A property's row: its name, its slider, its value, its default button.
func _row(d: Array) -> Control:
	var k := str(d[0])
	var about := str(d[d.size() - 1]) if d.size() >= 4 and d[d.size() - 1] is String else ""
	var tip := EditorIcons.tip(k.capitalize(), "", about if about != "" else "A property of the asset.")
	var row := HBoxContainer.new()
	row.name = "Prop_" + k.validate_node_name()
	row.add_theme_constant_override("separation", 4)
	var l := UI.label(k.capitalize(), 14, NeonTheme.TEXT)
	l.custom_minimum_size.x = 120
	l.clip_text = true
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(l)
	var s := HSlider.new()
	s.name = "Slider"
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	if AssetProps.is_choice(d):
		s.min_value = 0
		s.max_value = (d[2] as Array).size() - 1
		s.step = 1
	else:
		s.min_value = float(d[2])
		s.max_value = float(d[3])
		s.step = 1.0 if d[1] is int else (float(d[3]) - float(d[2])) / 200.0
	s.tooltip_text = tip
	row.add_child(s)
	var v := UI.label("", 14, NeonTheme.TEXT_DIM)
	v.custom_minimum_size.x = 64
	v.clip_text = true
	v.tooltip_text = tip
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(v)
	var r := _reset_btn("Default", "Back to its default: %s." % AssetProps.shown(d, d[1]))
	r.name = "Reset"
	r.pressed.connect(func(): _reset([k]))
	row.add_child(r)
	_rows[k] = {"slider": s, "value": v, "reset": r, "row": d}
	s.value_changed.connect(func(x: float):
		var nv: Variant = AssetProps.clean(d, x)
		if nv == _values.get(k):
			return
		_values[k] = nv
		_show_value(k, false)
		changed.emit(k, nv))
	return row


func _show_value(k: String, slider := true) -> void:
	var e: Dictionary = _rows[k]
	var d: Array = e["row"]
	var v: Variant = _values.get(k, d[1])
	if slider:
		(e["slider"] as HSlider).set_value_no_signal(float(v))
	(e["value"] as Label).text = AssetProps.shown(d, v)
	(e["reset"] as Button).disabled = v == d[1]


## These properties back to their defaults (one rebuild each changed - Morpheas waits for them to settle).
func _reset(keys: Array) -> void:
	for k in keys:
		if not _rows.has(k):
			continue
		var d: Array = _rows[k]["row"]
		if _values.get(k) != d[1]:
			_values[k] = d[1]
			_show_value(k)
			changed.emit(k, d[1])


static func _keys_of(schema: Array) -> Array:
	return AssetProps.flat(schema).map(func(e): return str(e[1][0]))


static func _reset_btn(title: String, about: String) -> Button:
	var b := Button.new()
	b.icon = EditorIcons.get_icon("undo")
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(26, 26)
	b.tooltip_text = EditorIcons.tip(title, "", about)
	return b
