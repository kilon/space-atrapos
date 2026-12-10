extends RefCounted
## A drop-down of related toolbar buttons (the user's call, 2026-12-10: "group buttons into drop down buttons when is
## appropriate"): one button showing the current choice's icon and a small down arrow; its menu lists the buttons
## (icon, name, a tick on the toggles that are on, greyed when they can't run). The buttons themselves are kept alive
## out of sight inside it ("Held") - their signals, states, keys and tooltips as they were - and a pick presses the one
## chosen. No class name (live reload): `load("res://scripts/editor/morpheas/bar_group.gd")`. Made if missing,
## idempotent - a hot reload or a rebuild calls make() again.

const PATH := "res://scripts/editor/morpheas/bar_group.gd"
const ARROW_PX := 12


## Group `gname` in `parent` (made if missing, at `at` - -1: the end) holding `buttons`, in that order. `radio`: one of
## them is the current (the pressed one's icon shown) - else the last one picked.
static func make(parent: Control, gname: String, buttons: Array, title: String, radio := false, at := -1) -> MenuButton:
	var g := parent.get_node_or_null(gname) as MenuButton
	if g == null:
		g = MenuButton.new()
		g.name = gname
		g.flat = false
		g.focus_mode = Control.FOCUS_NONE
		var hold := Control.new()
		hold.name = "Held"
		hold.visible = false
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.add_child(hold)
		var ar := TextureRect.new()
		ar.name = "Arrow"
		ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		g.add_child(ar)
		parent.add_child(g)
	if at >= 0:
		parent.move_child(g, mini(at, parent.get_child_count() - 1))
	var ar := g.get_node("Arrow") as TextureRect
	ar.texture = EditorIcons.get_icon("down")
	ar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ar.offset_left = -ARROW_PX - 1
	ar.offset_top = -ARROW_PX - 1
	ar.offset_right = -1
	ar.offset_bottom = -1
	g.set_meta("grp_title", title)
	g.set_meta("grp_radio", radio)
	var hold := g.get_node("Held")
	var i := 0
	for b in buttons:
		if not (b is Button) or not is_instance_valid(b):
			continue
		if not (b as Node).has_meta("grp_label"):
			var lb := str((b as Button).text)
			if lb == "":
				lb = str((b as Button).tooltip_text).get_slice("\n", 0)
			(b as Node).set_meta("grp_label", lb)
		if (b as Node).get_parent() != hold:
			if (b as Node).get_parent():
				(b as Node).get_parent().remove_child(b)
			hold.add_child(b)
		hold.move_child(b, i)
		i += 1
	var pop := g.get_popup()
	pop.add_theme_font_size_override("font_size", 14)
	pop.add_theme_constant_override("icon_max_width", 20)
	var s: GDScript = load(PATH)
	if g.about_to_popup.get_connections().is_empty():
		g.about_to_popup.connect(Callable(s, "fill").bind(g))
		pop.id_pressed.connect(Callable(s, "pick").bind(g))
	refresh(g)
	return g


static func held(g: Node) -> Array:
	var hold := g.get_node_or_null("Held") if g else null
	return hold.get_children().filter(func(b): return b is Button) if hold else []


## The menu, as the buttons are now.
static func fill(g: MenuButton) -> void:
	var pop := g.get_popup()
	pop.clear()
	var bs := held(g)
	for i in bs.size():
		var b := bs[i] as Button
		var lb := str(b.get_meta("grp_label", b.name))
		if b.toggle_mode:
			pop.add_icon_check_item(b.icon, lb, i)
			pop.set_item_checked(pop.get_item_index(i), b.button_pressed)
		else:
			pop.add_icon_item(b.icon, lb, i)
		var k := pop.get_item_index(i)
		pop.set_item_disabled(k, b.disabled)
		pop.set_item_tooltip(k, b.tooltip_text)


## Item `id` picked: its button pressed (a toggle turned - on, in a radio group).
static func pick(id: int, g: MenuButton) -> void:
	var bs := held(g)
	if id < 0 or id >= bs.size():
		return
	var b := bs[id] as Button
	if b.disabled:
		return
	g.set_meta("grp_last", id)
	if b.toggle_mode:
		b.button_pressed = true if bool(g.get_meta("grp_radio", false)) else not b.button_pressed
	if not b.pressed.get_connections().is_empty():
		b.pressed.emit()
	refresh(g)


## Its icon (the current choice's), tooltip and state.
static func refresh(g: MenuButton) -> void:
	var bs := held(g)
	if bs.is_empty():
		return
	var cur: Button = null
	if bool(g.get_meta("grp_radio", false)):
		for b: Button in bs:
			if b.button_pressed:
				cur = b
	if cur == null:
		cur = bs[clampi(int(g.get_meta("grp_last", 0)), 0, bs.size() - 1)]
	var ic: Texture2D = EditorIcons.get_icon(str(g.get_meta("grp_icon"))) if g.has_meta("grp_icon") else cur.icon   # (a fixed icon: Add's)
	if g.icon != ic:
		g.icon = ic
	var dis := bs.all(func(b): return (b as Button).disabled)
	if g.disabled != dis:
		g.disabled = dis
	var tip := EditorIcons.tip(str(g.get_meta("grp_title", "")), "", "\n".join(bs.map(func(b): return "- " + str((b as Node).get_meta("grp_label", b.name)))))
	if g.tooltip_text != tip:
		g.tooltip_text = tip
