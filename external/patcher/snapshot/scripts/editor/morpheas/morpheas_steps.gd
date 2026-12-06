class_name MorpheasSteps
extends VBoxContainer
## Morpheas's Steps (a tab of the Tools panel, beside Modelling and the Inspector): the open asset's recipe
## (MorpheasRecipe) - its base on top (a generator's code, or your ECurve model), its steps under it in the
## order they run: your layer and code modifiers, each with its toggle, moved up and down, removed. Picking
## the base or your layer shows the scene under the steps after it (to model); picking a modifier opens its
## code (the debugger on it) and its knobs under the list. The bar: add your layer, add a modifier (one of
## the game's or your mod's, or a new one from a template), spawn the saved asset in the game, and make it
## a layer of its generator everywhere the game builds that (Recipes' generator layers). Under it the
## scene's guides (its free curves, by name): a click picks the curve in ECurves.

var m: Node                      # Morpheas
var picked := -2                 # the step picked (-1 the base; -2 none)
var _bar: HBoxContainer
var _rows: VBoxContainer
var _params: GridContainer
var _err: Label
var _guides: HFlowContainer
var _add_menu: PopupMenu
var _layer_btn: Button
var _sig := 0


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	size_flags_vertical = SIZE_EXPAND_FILL
	_bar = HBoxContainer.new()
	_bar.name = "StepsBar"
	_bar.add_theme_constant_override("separation", 4)
	add_child(_bar)
	_bar.add_child(_icon("AddLayer", "Add your layer", "m_object", "Your ECurves layer as a step (your ECurve objects, curves, the parts you took; what you\ndid to the base's parts) - a recipe has one: steps before it run on the generator's\nbuild, steps after it on everything.", func(): _pick(m.recipe.add_layer())))
	var add := _icon("AddStep", "Add a modifier", "add", "A code step after the last: one of the modifiers there are, or a new one from a\ntemplate (a modifier - it changes the parts; a guided part - made along a guide).", _show_add)
	_bar.add_child(add)
	_bar.add_child(_icon("SpawnRecipe", "Spawn in game", "land", "The saved asset - rebuilt from its recipe (the generator's code, then the steps) -\nin front of you in the game Talos is open over.", _spawn))
	_layer_btn = _icon("GeneratorLayer", "A layer of its generator", "ships", "This recipe applied wherever the game builds its generator (every ship of its kind,\nevery rock...): its steps on each build. The model saved first.", func(): _toggle_layer(_layer_btn.button_pressed))
	_layer_btn.toggle_mode = true
	_bar.add_child(_layer_btn)
	_add_menu = PopupMenu.new()
	_add_menu.name = "AddStepMenu"
	_add_menu.add_theme_font_size_override("font_size", 14)
	_add_menu.id_pressed.connect(_on_add)
	add_child(_add_menu)
	var sc := ScrollContainer.new()
	sc.name = "StepsScroll"
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 6)
	sc.add_child(inner)
	_rows = VBoxContainer.new()
	_rows.name = "StepRows"
	_rows.add_theme_constant_override("separation", 2)
	inner.add_child(_rows)
	_err = UI.label("", 14, Color(1.0, 0.45, 0.4))
	_err.name = "StepError"
	_err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_err.visible = false
	inner.add_child(_err)
	_params = GridContainer.new()
	_params.name = "StepParams"
	_params.columns = 2
	_params.add_theme_constant_override("h_separation", 8)
	_params.add_theme_constant_override("v_separation", 4)
	inner.add_child(_params)
	_guides = HFlowContainer.new()
	_guides.name = "Guides"
	_guides.add_theme_constant_override("h_separation", 4)
	_guides.add_theme_constant_override("v_separation", 4)
	inner.add_child(_guides)
	refresh()


func _icon(nm: String, title: String, icon: String, help: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = nm
	EditorIcons.small(b, icon, EditorIcons.tip(title, "", help), 28)
	b.pressed.connect(cb)
	return b


## (paced by the scene's changes: Morpheas calls it when the steps, the build or the scene change) The list again.
func refresh() -> void:
	if _rows == null or m == null or m.recipe == null:
		return
	var r: MorpheasRecipe = m.recipe
	var st: Array = r.steps()
	var b := r.base()
	var g := r.guides() if is_visible_in_tree() else r.guides_now
	var sig := hash([var_to_str(st), var_to_str(b), r.errors, g.keys(), picked, r.layer_target(), str(r.rec().get("layer_for", ""))])
	if sig == _sig:
		return
	_sig = sig
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	# The base.
	var label := "Base: none"
	var icon := "morpheas"
	match str(b.get("kind", "")):
		"code":
			label = "Base: %s · seed %d" % [str(b.get("label", b.get("adapter", ""))), int(b.get("seed", 0))]
		"ecurve":
			label = "Base: %s" % (str(b["model"]).get_file().get_basename() if str(b.get("model", "")) != "" else "your model")
			icon = "mesh"
	_rows.add_child(_row(-1, label, icon, true, false))
	for i in st.size():
		var s: Dictionary = st[i]
		var txt := "Your layer" if s["kind"] == "layer" else str(s.get("script", "")).get_file().get_basename().capitalize()
		_rows.add_child(_row(i, txt, "m_object" if s["kind"] == "layer" else "debug", bool(s.get("on", true)), true))
	(_bar.get_node("AddLayer") as Button).disabled = not r.is_code_base() or r.layer_index() < st.size()
	(_bar.get_node("AddStep") as Button).disabled = b.is_empty()
	var tgt := r.layer_target()
	_layer_btn.visible = tgt != ""
	_layer_btn.set_pressed_no_signal(str(r.rec().get("layer_for", "")) != "")
	_fill_params()
	_fill_guides(g)


## A row: [toggle] [icon] [its name - pick it] [up] [down] [remove] (the base: its name only).
func _row(i: int, text: String, icon: String, on: bool, controls: bool) -> Control:
	var row := HBoxContainer.new()
	row.name = "StepRow_%s" % ("base" if i < 0 else str(i))
	row.add_theme_constant_override("separation", 3)
	if controls:
		var cb := CheckBox.new()
		cb.name = "On"
		cb.button_pressed = on
		cb.focus_mode = FOCUS_NONE
		cb.tooltip_text = EditorIcons.tip("On", "", "This step runs (off: skipped - what comes after it runs without it).")
		cb.toggled.connect(func(v): m.recipe.toggle(i, v))
		row.add_child(cb)
	var ic := TextureRect.new()
	ic.texture = EditorIcons.get_icon(icon)
	ic.custom_minimum_size = Vector2(20, 20)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.modulate.a = 1.0 if on else 0.45
	row.add_child(ic)
	var nb := Button.new()
	nb.name = "Pick"
	nb.text = text
	nb.toggle_mode = true
	nb.button_pressed = picked == i
	nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nb.size_flags_horizontal = SIZE_EXPAND_FILL
	nb.clip_text = true
	nb.focus_mode = FOCUS_NONE
	nb.add_theme_font_size_override("font_size", 14)
	EditorIcons.compact(nb, 4)
	var err := str(m.recipe.errors.get(i, ""))
	if err != "":
		nb.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	nb.tooltip_text = EditorIcons.tip(text, "click", ("The asset's base: the scene under its steps." if i < 0 else ("Your ECurves layer: picked, the scene shows as it is under the steps after it." if text == "Your layer" else "Its code opens; its knobs show here.")) + ("\n" + err if err != "" else ""))
	nb.pressed.connect(func(): _pick(i))
	row.add_child(nb)
	if controls:
		var up := _icon("Up", "Earlier", "up", "Runs one step earlier.", func(): _moved(i, -1))
		var dn := _icon("Down", "Later", "down", "Runs one step later.", func(): _moved(i, 1))
		var rm := _icon("Remove", "Remove the step", "delete", "Takes the step out of the recipe (its file stays).", func(): _removed(i))
		for c in [up, dn, rm]:
			c.custom_minimum_size = Vector2(24, 24)
			row.add_child(c)
	return row


func _pick(i: int) -> void:
	picked = i
	_sig = 0
	m.pick_step(i)
	refresh()


func _moved(i: int, d: int) -> void:
	m.recipe.move(i, d)
	if picked == i:
		picked = i + d
	_sig = 0
	refresh()


func _removed(i: int) -> void:
	m.recipe.remove(i)
	picked = -2
	_sig = 0
	refresh()


## The picked code step's knobs (its PARAMS), and its last error.
func _fill_params() -> void:
	for c in _params.get_children():
		_params.remove_child(c)
		c.queue_free()
	var st: Array = m.recipe.steps()
	var err := str(m.recipe.errors.get(picked, "")) if picked >= 0 else ""
	_err.text = err
	_err.visible = err != ""
	if picked < 0 or picked >= st.size() or str(st[picked].get("kind", "")) != "code":
		return
	var s: Dictionary = st[picked]
	var vals: Dictionary = s.get("params", {})
	var i := picked
	for d in m.recipe.params_of(str(s.get("script", ""))):
		var k := str(d[0])
		_params.add_child(UI.label(k.capitalize(), 14, UI.TEXT_DIM))
		_params.add_child(_knob(d, vals.get(k, d[1]), func(v): m.recipe.set_param(i, k, v)))


## A knob's control (as the generator's: a dropdown, a colour, a check, a number, a text).
func _knob(d: Array, v: Variant, set_it: Callable) -> Control:
	var tip := EditorIcons.tip(str(d[0]).capitalize(), "", "The step's knob \"%s\" (its PARAMS' default: %s)." % [d[0], str(d[1])])
	if d.size() >= 3 and d[2] is Array:
		var o := OptionButton.new()
		o.focus_mode = FOCUS_NONE
		o.add_theme_font_size_override("font_size", 14)
		for x in d[2]:
			o.add_item(str(x))
			o.set_item_metadata(o.item_count - 1, x)
			if x == v:
				o.select(o.item_count - 1)
		o.item_selected.connect(func(j): set_it.call(o.get_item_metadata(j)))
		o.tooltip_text = tip
		return o
	if v is Color:
		var cp := ColorPickerButton.new()
		cp.color = v
		cp.custom_minimum_size = Vector2(44, 28)
		cp.tooltip_text = tip
		cp.color_changed.connect(func(c): set_it.call(c))
		return cp
	if v is bool:
		var cb := CheckBox.new()
		cb.button_pressed = v
		cb.focus_mode = FOCUS_NONE
		cb.tooltip_text = tip
		cb.toggled.connect(func(on): set_it.call(on))
		return cb
	if v is String:
		var le := LineEdit.new()
		le.text = v
		le.add_theme_font_size_override("font_size", 14)
		le.custom_minimum_size.x = 96
		le.tooltip_text = tip
		le.text_submitted.connect(func(t): set_it.call(t))
		le.focus_exited.connect(func(): if le.text != str(v): set_it.call(le.text))
		return le
	var sb := SpinBox.new()
	sb.min_value = float(d[2]) if d.size() >= 4 else -100000.0
	sb.max_value = float(d[3]) if d.size() >= 4 else 100000.0
	sb.step = 1.0 if v is int else 0.01
	sb.value = float(v) if v is float or v is int else 0.0
	sb.custom_minimum_size.x = 96
	EditorIcons.compact_field(sb)
	sb.tooltip_text = tip
	var as_int: bool = v is int
	sb.value_changed.connect(func(x): set_it.call(int(x) if as_int else x))
	return sb


## The scene's guides: a button each (a click picks its curve in ECurves).
func _fill_guides(g: Dictionary) -> void:
	for c in _guides.get_children():
		_guides.remove_child(c)
		c.queue_free()
	for nm in g:
		var b := Button.new()
		b.name = "Guide_" + str(nm).validate_node_name()
		b.text = str(nm)
		b.icon = EditorIcons.get_icon("m_curve")
		b.focus_mode = FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		EditorIcons.compact(b, 4)
		var gd: Dictionary = g[nm]
		b.tooltip_text = EditorIcons.tip("Guide: " + str(nm), "click", "A curve of the scene (%s, %.1f m) given by its name to the generator\nand the modifiers. Click: picked in ECurves; move its points and the build follows." % [str(gd.get("kind", "")), float(gd.get("length", 0.0))])
		var name_: String = nm
		b.pressed.connect(func(): _pick_guide(name_))
		_guides.add_child(b)


func _pick_guide(nm: String) -> void:
	var ct: Node = m.model.ed.curve_tools
	for i in ct.curves.size():
		if str(ct.curves[i].get("name", "")) == nm:
			ct.sel = [i]
			ct._refresh_panel()
			ct.layer.queue_redraw()
			m.model.ed.view.request()
			return


# --- The bar's actions -----------------------------------------------------------------

func _show_add() -> void:
	_add_menu.clear()
	var mods := MorpheasNew.modifiers()
	for i in mods.size():
		_add_menu.add_item(str(mods[i]).get_file().get_basename().capitalize(), i)
		_add_menu.set_item_metadata(_add_menu.item_count - 1, mods[i])
	_add_menu.add_separator()
	_add_menu.add_item("New modifier...", 1000)
	_add_menu.add_item("New guided part...", 1001)
	var r := (_bar.get_node("AddStep") as Control).get_global_rect()
	_add_menu.reset_size()
	_add_menu.popup(Rect2i(Vector2i(int(r.position.x), int(r.end.y) + 2), Vector2i.ZERO))


func _on_add(id: int) -> void:
	if id >= 1000:
		var kind := "guided" if id == 1001 else "modifier"
		m._name_dialog("NEW GUIDED PART" if kind == "guided" else "NEW MODIFIER", "My guided part" if kind == "guided" else "My modifier", func(label):
			var made := MorpheasNew.create_modifier(label, kind)
			if made.has("error"):
				m._say(str(made["error"]))
				return
			_pick(m.recipe.add_code(str(made["path"]))))
		return
	var path := str(_add_menu.get_item_metadata(_add_menu.get_item_index(id)))
	_pick(m.recipe.add_code(path))


## The saved asset listed as a recipe asset (data/assets.json, through EditTarget) and spawned in the game.
func _spawn() -> void:
	var ed: Control = m.model.ed
	if ed.path == "" or ed.dirty:
		m._say("save the model first: the game builds it from its saved recipe")
		return
	var id := "recipe_" + MorpheasNew.id_for(ed.path.get_file().get_basename())
	MorpheasNew.register({"id": id, "label": ed.path.get_file().get_basename().capitalize(), "category": "Custom", "recipe": ed.path, "about": "A recipe asset (Morpheas)."})
	var n := CustomAssets.spawn_near(get_tree(), id)
	m._say("placed in front of you" if n else "listed as %s - no game running under Talos to place it in (open Talos from a game: F8)" % id)


## Made (or no longer) a layer of its generator: listed in data/assets.json with "layer_for", the game's
## layers read again (the designs already made as they are; the next ones get it).
func _toggle_layer(on: bool) -> void:
	var ed: Control = m.model.ed
	var tgt: String = m.recipe.layer_target()
	if on and (ed.path == "" or ed.dirty):
		_layer_btn.set_pressed_no_signal(false)
		m._say("save the model first: the game applies its saved recipe")
		return
	var id := "layer_" + MorpheasNew.id_for(ed.path.get_file().get_basename())
	var rec: Dictionary = m.recipe.rec(true)
	rec["layer_for"] = tgt if on else ""
	if on:
		MorpheasNew.register({"id": id, "label": ed.path.get_file().get_basename().capitalize() + " (layer)", "recipe": ed.path, "layer_for": tgt})
	else:
		MorpheasNew.unregister(id)
	m.recipe.saved(ed.path, EditTarget.write_path(ed.path))   # (its file: layer_for with it)
	Recipes.reload()
	if tgt == "ship":
		EmpireHulls.finish()
		EmpireHulls._cache.clear()   # (the next ships' designs made again with it - or without)
	m._say(("a layer of every %s the game builds from now on" % tgt) if on else "no longer a layer of %s" % tgt)
	_sig = 0
	refresh()
