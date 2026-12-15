extends ScrollContainer
## Morpheas's Generator tab (Tools, the cube-and-spark icon): the open asset's code with its inputs in your hands - the seed,
## the empire, every knob (its generator's PARAMS) and every property (its PROPS). Each change sets Morpheas's own values
## (m.seed, m.emp, m.params) and rebuilds: the viewport is the live preview. Randomize rolls them all within their ranges
## (one rebuild); Generate writes a NEW asset of the same type whose script calls this code with these inputs fixed
## (MorpheasNew.generate_asset: no copy of the code), lists it, and opens it.
## No class name (loaded by path: a hot reload over a running Morpheas); Morpheas makes the tab if missing.

const POLL := 0.25          # (s between looks at what Morpheas holds - the asset, its values)

var m: Control
var _box: VBoxContainer
var _head: Label
var _seed: SpinBox
var _emp: OptionButton
var _emp_row: Control
var _rows: VBoxContainer
var _name: LineEdit
var _ctl := {}              # key -> {"c": the control, "d": its row (a knob's / a property's), "prop": bool}
var _shape := ""            # (the rows shown: made again only when the asset or its schema changes)
var _vals := ""             # (the values shown: the controls follow Morpheas's when they change)
var _typed := false         # (a name typed: the default "<label> <seed>" stays off it)
var _clock := 0.0


func setup(morpheas: Control) -> void:
	m = morpheas
	name = "Generator"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)
	_box.add_child(EditorIcons.tipped(UI.section("GENERATOR"), EditorIcons.tip("Generator", "", "The open asset's code with its inputs: seed, empire, every knob and property.\nChange them and the viewport shows the result; Generate keeps it as a new asset.")))
	_head = UI.label("", 14, NeonTheme.TEXT_DIM)
	_head.name = "GenHead"
	_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_head)
	# the seed and its dice
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 4)
	var sl := UI.label("Seed", 14, NeonTheme.TEXT)
	sl.custom_minimum_size.x = 120
	sl.tooltip_text = EditorIcons.tip("Seed", "", "The number the code's randomness starts from: the same seed and inputs, the same asset.")
	sl.mouse_filter = Control.MOUSE_FILTER_STOP
	sr.add_child(sl)
	_seed = SpinBox.new()
	_seed.name = "GenSeed"
	_seed.min_value = 0
	_seed.max_value = 999999999
	_seed.step = 1
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed.tooltip_text = EditorIcons.tip("Seed", "", "The number the code's randomness starts from: the same seed and inputs, the same asset.")
	_seed.value_changed.connect(func(x: float): _set_seed(int(x)))
	sr.add_child(_seed)
	var dice := UI.button("", func(): _set_seed(randi() % 1000000), 14)
	dice.name = "GenDice"
	dice.focus_mode = Control.FOCUS_NONE
	EditorIcons.small(dice, "generated", EditorIcons.tip("New seed", "", "A new random seed, everything else as it is."))
	sr.add_child(dice)
	_box.add_child(sr)
	# the empire
	var er := HBoxContainer.new()
	er.add_theme_constant_override("separation", 4)
	var el := UI.label("Empire", 14, NeonTheme.TEXT)
	el.custom_minimum_size.x = 120
	er.add_child(el)
	_emp = OptionButton.new()
	_emp.name = "GenEmpire"
	_emp.focus_mode = Control.FOCUS_NONE
	_emp.add_theme_font_size_override("font_size", 14)
	_emp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_emp.tooltip_text = EditorIcons.tip("Empire", "", "Whose look the asset has (its ships, stations and towns are each empire's own).")
	_emp.item_selected.connect(func(i: int):
		m.emp = str(_emp.get_item_metadata(i))
		m._fill_empires()
		m.request_build(0.1)
		_vals = "")
	er.add_child(_emp)
	_emp_row = er
	_box.add_child(er)
	# the knobs and properties
	_rows = VBoxContainer.new()
	_rows.name = "GenRows"
	_rows.add_theme_constant_override("separation", 2)
	_box.add_child(_rows)
	# randomize, name, generate
	var rb: Button = m._btn("Randomize", "generated", "", "A new seed and a random value for every knob and property, each within its range or its options\n(the empire too, if the asset has looks): one rebuild. Keep rolling until it's what you want.", _randomize, "Randomize")
	rb.name = "GenRandomize"
	_box.add_child(rb)
	var gb: Button = m._btn("Generate", "generated", "", "Makes a generated asset of the same type from the seed, empire, knobs and properties shown and puts it in the\nviewport. Nothing is saved: the next Generate replaces it, unless you stored it with Store as asset.", generate, "Generate")
	gb.name = "GenGenerate"
	_box.add_child(gb)
	var sr2 := HBoxContainer.new()
	sr2.add_theme_constant_override("separation", 4)
	_name = LineEdit.new()
	_name.name = "GenName"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.add_theme_font_size_override("font_size", 14)
	_name.tooltip_text = EditorIcons.tip("Name", "Enter", "The stored asset's name (its file and id are made from it). Left alone it is the asset's name and the seed.")
	_name.text_changed.connect(func(_t): _typed = true)
	_name.text_submitted.connect(func(_t): store())
	sr2.add_child(_name)
	var st: Button = m._btn("Store as asset", "save", "", "Writes the last generated asset as an asset of the same type - its script calls this asset's code with the\ninputs it was generated with fixed (no copy of the code) - and lists it in data/assets.json.", store, "Store as asset")
	st.name = "GenStore"
	st.disabled = true
	sr2.add_child(st)
	_box.add_child(sr2)
	_refresh(true)


func _process(delta: float) -> void:
	_clock += delta
	if _clock < POLL or m == null or not is_instance_valid(m) or not is_visible_in_tree():
		return
	_clock = 0.0
	_refresh(false)


# --- What is shown ----------------------------------------------------------------------

func _knobs() -> Array:
	return m.adapter.get("params", [])


func _props() -> Array:
	var out: Array = []
	var knobs := {}
	for d in _knobs():
		knobs[str(d[0])] = true
	for e in AssetProps.flat(m.prop_schema):
		var d: Array = e[1]
		if d.size() >= 3 and not knobs.has(str(d[0])):
			out.append(d)
	return out


func _refresh(force: bool) -> void:
	var shape := "%s|%s|%d|%s" % [str(m.adapter.get("id", "")), var_to_str(_knobs()), m.prop_schema.size(), var_to_str((m.adapter.get("empires", []) as Array))]
	if force or shape != _shape:
		_shape = shape
		_build()
		_vals = ""
	var vals := "%d|%s|%s" % [m.seed, str(m.emp), var_to_str(m.params)]
	if vals == _vals:
		return
	_vals = vals
	_seed.set_value_no_signal(m.seed)
	var es: Array = m.adapter.get("empires", [])
	for i in _emp.item_count:
		if str(_emp.get_item_metadata(i)) == str(m.emp):
			_emp.select(i)
	for k in _ctl:
		_show(k)
	if not _typed:
		_name.text = "%s %d" % [str(m.adapter.get("label", "")), m.seed]


func _build() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_ctl.clear()
	var a: Dictionary = m.adapter
	_head.text = "%s - made by %s" % [str(a.get("label", "no asset")), str(a.get("source", ""))] if not a.is_empty() else "No asset open."
	_head.tooltip_text = EditorIcons.tip(str(a.get("label", "")), "", "The asset open in Morpheas and the code file that generates it.")
	_head.mouse_filter = Control.MOUSE_FILTER_STOP
	var es: Array = a.get("empires", [])
	_emp_row.visible = not es.is_empty()
	_emp.clear()
	for e in es:
		_emp.add_item(str(e).capitalize() if str(e) != "" else "Independents")
		_emp.set_item_metadata(_emp.item_count - 1, str(e))
	_typed = false
	for d in _knobs():
		_rows.add_child(_row(d, false))
	var pr := _props()
	if not pr.is_empty():
		var t := UI.label("Properties", 14, NeonTheme.TEXT_DIM)
		t.tooltip_text = EditorIcons.tip("Properties", "", "What the asset is like (its PROPS): kept in the generated asset as they are.")
		t.mouse_filter = Control.MOUSE_FILTER_STOP
		_rows.add_child(t)
		for d in pr:
			_rows.add_child(_row(d, true))


## A knob's or property's row: its name and a control for its kind.
func _row(d: Array, prop: bool) -> Control:
	var k := str(d[0])
	var tip := EditorIcons.tip(k.capitalize(), "", "The %s \"%s\": set it and the viewport rebuilds; Generate keeps it." % ["property" if prop else "generator's knob", k])
	var row := HBoxContainer.new()
	row.name = ("Prop_" if prop else "Knob_") + k.validate_node_name()
	row.add_theme_constant_override("separation", 4)
	var l := UI.label(k.capitalize(), 14, NeonTheme.TEXT)
	l.custom_minimum_size.x = 120
	l.clip_text = true
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(l)
	var v: Variant = m.params.get(k, d[1])
	var c: Control
	if d.size() >= 3 and d[2] is Array:
		var o := OptionButton.new()
		o.focus_mode = Control.FOCUS_NONE
		o.add_theme_font_size_override("font_size", 14)
		for x in d[2]:
			o.add_item(str(x))
			o.set_item_metadata(o.item_count - 1, x)
		o.item_selected.connect(func(i: int):
			_put(k, i if prop else o.get_item_metadata(i), prop))
		c = o
	elif d[1] is Color:
		var cp := ColorPickerButton.new()
		cp.custom_minimum_size = Vector2(44, 28)
		cp.color_changed.connect(func(col: Color): _put(k, col, prop))
		c = cp
	elif d[1] is bool:
		var cb := CheckBox.new()
		cb.focus_mode = Control.FOCUS_NONE
		cb.toggled.connect(func(on: bool): _put(k, on, prop))
		c = cb
	else:
		var sb := SpinBox.new()
		var has_range := d.size() >= 4 and (d[2] is int or d[2] is float)
		sb.min_value = float(d[2]) if has_range else -100000.0
		sb.max_value = float(d[3]) if has_range else 100000.0
		var whole: bool = d[1] is int
		sb.step = 1.0 if whole else 0.001   # (fine: a value never snaps off its default)
		sb.value_changed.connect(func(x: float): _put(k, int(x) if whole else x, prop))
		c = sb
	c.name = "Value"
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.tooltip_text = tip
	row.add_child(c)
	_ctl[k] = {"c": c, "d": d, "prop": prop}
	return row


## Control `k` shown at Morpheas's value (no signal).
func _show(k: String) -> void:
	var e: Dictionary = _ctl[k]
	var d: Array = e["d"]
	var c: Control = e["c"]
	var v: Variant = m.params.get(k, d[1])
	if c is OptionButton:
		var o := c as OptionButton
		if e["prop"]:
			o.select(clampi(int(v), 0, maxi(o.item_count - 1, 0)))
		else:
			for i in o.item_count:
				if o.get_item_metadata(i) == v:
					o.select(i)
	elif c is ColorPickerButton:
		(c as ColorPickerButton).color = v if v is Color else d[1]
	elif c is CheckBox:
		(c as CheckBox).set_pressed_no_signal(bool(v))
	elif c is SpinBox and (v is float or v is int):
		(c as SpinBox).set_value_no_signal(float(v))


# --- Changes ----------------------------------------------------------------------------

func _set_seed(s: int) -> void:
	m.seed = s
	m.request_build(0.1)
	_vals = ""
	_refresh(false)


## A value of a knob (or property) set: Morpheas's own values - the other tabs follow.
func _put(k: String, v: Variant, prop: bool, build := true) -> void:
	if prop and not m.adapter.get("custom", false):
		if build:
			m._on_param_edited(k, v)   # (as the Properties tab does it: kept for what shares them)
		else:
			m.params[k] = v
	elif build:
		m._set_param(k, v)
	else:
		m.params[k] = v
	_vals = ""


## A new seed, a random value for every knob and property, the empire too: one rebuild.
func _randomize() -> void:
	m.seed = randi() % 1000000
	var es: Array = m.adapter.get("empires", [])
	if not es.is_empty():
		m.emp = str(es[randi() % es.size()])
		m._fill_empires()
	for k in _ctl:
		var e: Dictionary = _ctl[k]
		m.params[k] = _roll(e["d"], bool(e["prop"]))
		if e["prop"] and not m.adapter.get("custom", false):
			_put(k, m.params[k], true, false)
	m._fill_params()
	m._props_ctx = "?"
	m.inspect.refresh(m.params, m.adapter.get("params", []), m._consts)
	m.request_build(0.05)
	_vals = ""
	_refresh(false)
	m._say("randomized: seed %d" % m.seed)


func _roll(d: Array, prop: bool) -> Variant:
	if d.size() >= 3 and d[2] is Array:
		var opts: Array = d[2]
		if opts.is_empty():
			return d[1]
		return randi() % opts.size() if prop else opts[randi() % opts.size()]
	if d[1] is bool:
		return randf() < 0.5
	if d[1] is Color:
		return Color.from_hsv(randf(), randf_range(0.3, 0.9), randf_range(0.5, 1.0))
	if d.size() >= 4 and (d[2] is int or d[2] is float):
		if d[1] is int:
			return randi_range(int(d[2]), int(d[3]))
		return snappedf(randf_range(float(d[2]), float(d[3])), 0.001)
	return d[1]


## The generated asset (a meta: {a, seed, emp, params} of the last Generate, unsaved; absent when none or stored).
func _store_btn() -> Button:
	return find_child("GenStore", true, false) as Button


## The inputs shown, built in the viewport - nothing saved; it replaces the last generated one (unless stored).
func generate() -> void:
	if m.adapter.is_empty():
		return
	set_meta("generated", {"a": m.adapter, "seed": m.seed, "emp": str(m.emp), "params": m.params.duplicate(true)})
	m.request_build(0.0)
	_store_btn().disabled = false
	m._say("generated (seed %d) - not saved: Generate again replaces it, Store as asset keeps it" % m.seed)


## Stores the last generated asset: its wrapper script and registry entry. Listed, not opened (the scene stays).
func store() -> void:
	if not has_meta("generated"):
		return
	var g: Dictionary = get_meta("generated")
	var a: Dictionary = g["a"]
	var label := _name.text.strip_edges()
	if label == "":
		label = "%s %d" % [str(a.get("label", "Asset")), int(g["seed"])]
	var r := MorpheasNew.generate_asset(a, label, int(g["seed"]), str(g["emp"]), g["params"])
	if r.has("error"):
		m._say("store: " + str(r["error"]))
		return
	remove_meta("generated")
	_store_btn().disabled = true
	_typed = false
	m.reload_adapters()
	m._say("stored as asset %s: %s (listed in the asset browser)" % [r["id"], r["path"]])
