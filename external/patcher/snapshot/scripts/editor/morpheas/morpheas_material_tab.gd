class_name MorpheasMaterialTab
extends ScrollContainer
## Morpheas's Tools > Materials. ECurve objects (design §5.5): their materials - stacks of generator layers in the one
## ECurve shader - picked, assigned per face, edited live: the "ECMaterials" panel (ec_material_panel.gd, a child made
## again when missing). For other models, as before: a material of its own (a standard one: your
## models') - ECurves' material editor (its MATERIAL section, moved here: the surface, the preview ball, colour, metal,
## roughness, glow, textures; saved with the model). A shader's (the game's models wear the game's: an empire's hull,
## the buildings', the plants'... - ModelLooks) - its parameters, each a control, changed live on the solid (a colour,
## a number, a switch, a vector); the game sets those from its looks, so they aren't saved with the model.

const ACCENT := Color(0.98, 0.62, 0.22)
const EC_PANEL := "res://scripts/editor/morpheas/ec_material_panel.gd"

var ed: Control                 # ECurves (the MeshEditor)
var _box: VBoxContainer
var _hint: Label
var _shader_box: VBoxContainer
var _rows: VBoxContainer
var _shown := 0                 # (the material shown: its instance id - rebuilt when it changes)
var _section: Control           # ECurves' MATERIAL section (a standard material's editor)


## `section`: ECurves' MATERIAL section (Sec_MATERIAL - moved in here).
func setup(editor: Control, section: Control) -> void:
	ed = editor
	name = "Materials"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 4)
	add_child(_box)
	_ec_panel()
	_hint = UI.label("Pick an ECurve object: its materials show here.", 14, NeonTheme.TEXT_DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.tooltip_text = EditorIcons.tip("Materials", "", "The picked ECurve object's materials - click an ECurve object in the view or the overview.")
	_box.add_child(_hint)
	_section = section
	if section:
		if section.get_parent():
			section.get_parent().remove_child(section)
		_box.add_child(section)
	_shader_box = VBoxContainer.new()
	_shader_box.name = "ShaderParams"
	_shader_box.add_theme_constant_override("separation", 3)
	_shader_box.add_child(EditorIcons.tipped(UI.section("SHADER"), EditorIcons.tip("Shader", "",
		"The picked ECurve object's shader material (the game's look for this model): its parameters, changed live.\nThe game sets them from its looks - an empire's colours, a world's - so they aren't saved with the model.")))
	var note := UI.label("", 14, NeonTheme.TEXT_DIM)
	note.name = "ShaderName"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.tooltip_text = EditorIcons.tip("Its shader", "", "The shader file this material draws with (edit it in your code editor).")
	_shader_box.add_child(note)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	_shader_box.add_child(_rows)
	_box.add_child(_shader_box)
	_shader_box.visible = false


## The ECurve materials panel (ec_material_panel.gd): made when missing - a running Morpheas gets it on a live reload.
func _ec_panel() -> Control:
	var pn: Control = _box.get_node_or_null("ECMaterials") if _box else null
	if pn == null and _box and ed:
		pn = (load(EC_PANEL) as GDScript).new()
		_box.add_child(pn)
		_box.move_child(pn, 0)
		pn.setup(ed)
	if _box and _box.get_node_or_null("MaterialsTitle") == null:
		# The tool's title over a rule, like the Layers tab's (the dock's slashes sit at its right end).
		var t := EditorIcons.tipped(UI.section("MATERIALS"), EditorIcons.tip("Materials", "drag the ball: turn it · click: the Material browser", "The picked face's material: its preview and what it's made of."))
		t.name = "MaterialsTitle"
		_box.add_child(t)
		_box.move_child(t, 0)
	return pn


func _process(_dt: float) -> void:
	if ed == null or not is_visible_in_tree():
		return
	var pn := _ec_panel()
	var p: MeshInstance3D = ed.part if is_instance_valid(ed.part) else null
	var ec: bool = pn != null and pn.is_ec(p)
	_hint.visible = p == null
	var m: Material = _material_of(p)
	if _section and is_instance_valid(_section):
		_section.visible = p != null and not ec and not (m is ShaderMaterial)   # (a shader's solid: its parameters, not the standard editor)
	if ec:
		# a converted part's source material: its shader parameters, shown at once (no "Edit material" button)
		var src := pn.call("_source_of", p) as Material
		var open: bool = src is ShaderMaterial
		_shader_box.visible = open
		if open and int(_shown) != src.get_instance_id():
			_shown = src.get_instance_id()
			_fill(src as ShaderMaterial)
		elif not open:
			_shown = 0
		return
	var id := m.get_instance_id() if m else 0
	if id != _shown:
		_shown = id
		_fill(m as ShaderMaterial if m is ShaderMaterial else null)


## The solid's material: what it's drawn with (its override, else its first surface's).
static func _material_of(p: MeshInstance3D) -> Material:
	if p == null:
		return null
	if p.material_override:
		return p.material_override
	return p.get_active_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null


func _fill(m: ShaderMaterial) -> void:
	for c in _rows.get_children():
		c.queue_free()
	_shader_box.visible = m != null and m.shader != null
	if not _shader_box.visible:
		return
	(_shader_box.get_node("ShaderName") as Label).text = m.shader.resource_path.get_file() if m.shader.resource_path != "" else "(a shader of the code's)"
	for u: Dictionary in m.shader.get_shader_uniform_list():
		var n := str(u["name"])
		var row := _row(m, n, int(u["type"]), str(u.get("hint_string", "")), int(u.get("hint", 0)))
		if row:
			_rows.add_child(row)


## A parameter's row: its name, its control (null - a kind not edited here: shown, read-only).
func _row(m: ShaderMaterial, n: String, type: int, hint: String, hint_kind: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var l := UI.label(n.capitalize(), 14, NeonTheme.TEXT)
	l.custom_minimum_size.x = 110
	l.clip_text = true
	l.tooltip_text = EditorIcons.tip(n.capitalize(), "", "The shader's \"%s\"." % n)
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(l)
	var v: Variant = m.get_shader_parameter(n)
	if v == null:
		v = RenderingServer.shader_get_parameter_default(m.shader.get_rid(), n)
	# its value as the look gave it (the first time it's shown here) - what Reset puts back
	var orig: Dictionary = m.get_meta("morpheas_orig", {})
	if not orig.has(n):
		orig[n] = v
		m.set_meta("morpheas_orig", orig)
	var set_v := func(x):
		m.set_shader_parameter(n, x)
		if ed and is_instance_valid(ed.view):
			ed.view.request()   # (the view draws on request: the change shown at once - a colour as it's dragged)
	var c: Control = null
	match type:
		TYPE_COLOR:
			var b := ColorPickerButton.new()
			b.color = v if v is Color else Color.WHITE
			b.custom_minimum_size = Vector2(80, 26)
			b.color_changed.connect(set_v)
			c = b
		TYPE_FLOAT, TYPE_INT:
			var s := SpinBox.new()
			var r := hint.split(",")
			s.min_value = float(r[0]) if hint_kind == PROPERTY_HINT_RANGE and r.size() >= 2 else -1000.0
			s.max_value = float(r[1]) if hint_kind == PROPERTY_HINT_RANGE and r.size() >= 2 else 1000.0
			s.step = 1.0 if type == TYPE_INT else 0.01
			s.value = float(v) if v != null else 0.0
			s.value_changed.connect(func(x): set_v.call(int(x) if type == TYPE_INT else x))
			c = s
		TYPE_BOOL:
			var cb := CheckBox.new()
			cb.button_pressed = bool(v)
			cb.toggled.connect(set_v)
			c = cb
		TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4:
			var hb := HBoxContainer.new()
			var k := {TYPE_VECTOR2: 2, TYPE_VECTOR3: 3, TYPE_VECTOR4: 4}[type] as int
			var cur: Array = []
			for i in k:
				cur.append(float(v[i]) if v != null else 0.0)
			for i in k:
				var s := SpinBox.new()
				s.min_value = -1000.0
				s.max_value = 1000.0
				s.step = 0.01
				s.value = cur[i]
				s.custom_minimum_size.x = 56
				s.value_changed.connect(func(x):
					cur[i] = x
					set_v.call(Vector2(cur[0], cur[1]) if k == 2 else (Vector3(cur[0], cur[1], cur[2]) if k == 3 else Vector4(cur[0], cur[1], cur[2], cur[3]))))
				hb.add_child(s)
			c = hb
		_:
			var t := UI.label("(a %s)" % ("texture" if type == TYPE_OBJECT else type_string(type).to_lower()), 14, NeonTheme.TEXT_DIM)
			t.tooltip_text = EditorIcons.tip(n.capitalize(), "", "Set by the game (not edited here).")
			t.mouse_filter = Control.MOUSE_FILTER_STOP
			c = t
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if c.tooltip_text == "":
		c.tooltip_text = EditorIcons.tip(n.capitalize(), "", "The shader's \"%s\" - changed live on the ECurve object." % n)
	for sub in c.find_children("*", "Control", true, false):
		if (sub as Control).tooltip_text == "":
			(sub as Control).tooltip_text = c.tooltip_text
	row.add_child(c)
	if type in [TYPE_COLOR, TYPE_FLOAT, TYPE_INT, TYPE_BOOL, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4]:
		var rb := Button.new()
		rb.name = "Reset"
		rb.icon = EditorIcons.get_icon("undo")
		rb.custom_minimum_size = Vector2(26, 26)
		rb.focus_mode = Control.FOCUS_NONE
		rb.tooltip_text = EditorIcons.tip("Reset " + n.capitalize(), "", "Back to its value as the model's look gave it.")
		rb.pressed.connect(func():
			set_v.call(orig[n])
			_shown = 0)   # (the rows built again next frame: the control shows the value put back)
		row.add_child(rb)
	return row
