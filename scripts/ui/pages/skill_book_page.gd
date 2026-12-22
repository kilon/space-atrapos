extends VBoxContainer
## Automaton tab: SPELLS - the Spell Book: the automaton's spells (the arcana the 3D game casts: spell_caster.gd
## CASTABLE), learned by making their recipe (the RECIPES tab, recipes.gd). At the top its level, the experience
## toward the next and the skill points to spend (a level each: fighting earns them); each spell a card: its icon
## (drag it onto the toolbar, or hover it and press 1-9), its name, its rank (five pips), its aether and cooldown,
## and a button to raise its rank with a point (greyed, with the reason, when it can't be) - not learned yet: its
## recipe (the RECIPES tab, opened on it). On the right, the spell
## under the mouse or the focus in full: what it does, what it costs, what each rank adds.
## No class_name (loaded by path from ship_menu.gd: hot-reloaded).

const KIT := preload("res://scripts/ui/page_kit.gd")
## (the page built anew when this changes: a running game, the code reloaded)
const PLAN := 1
const R := preload("res://scripts/sim/recipes.gd")
const CASTER := preload("res://scripts/world/player/spell_caster.gd")
const CARD_W := 640.0
const SIDE_W := 560.0

var data: Node
var ship: Node2D

var _head: Label
var _bar: ProgressBar
var _list: VBoxContainer
var _name: Label
var _text: Label
var _hovered := ""
var _shown := ""
var _sig := 0
var _focus_id := ""


func _ready() -> void:
	_build()


func _build() -> void:
	set_meta("plan", PLAN)
	add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	add_child(top)
	_head = UI.label("", 18, NeonTheme.HEAD)
	top.add_child(_head)
	_bar = KIT.xp_bar()
	top.add_child(_bar)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 5)
	body.add_child(left)
	left.add_child(UI.section("ARCANA", Skills.school_color("phlox")))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 5)
	left.add_child(_list)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	side.custom_minimum_size.x = SIDE_W
	body.add_child(side)
	_name = UI.section("", NeonTheme.HEAD)
	side.add_child(_name)
	var st := KIT.stage(Vector2(SIDE_W, 230))
	st.name = "Stage"
	side.add_child(st)
	_text = UI.note("", 15, SIDE_W, NeonTheme.TEXT)
	side.add_child(_text)


func refresh() -> void:
	if data == null:
		return
	if int(get_meta("plan", 0)) != PLAN:
		UI.clear(self)
		_sig = 0
		_build()
	var st: Dictionary = R.book(data)
	var lv := int(st["level"])
	var need := Skills.xp_need(lv)
	var pts := int(st["points"])
	_head.text = "LEVEL %d   ·   %s   ·   %d skill point%s" % [lv,
		("%d / %d XP" % [int(st["xp"]), need]) if lv < Skills.MAX_LEVEL else "the highest level", pts, "" if pts == 1 else "s"]
	_bar.max_value = maxf(1.0, need)
	_bar.value = float(st["xp"]) if lv < Skills.MAX_LEVEL else float(need)
	var sig := str([st["ranks"], pts, lv, data.toolbar_foot]).hash()
	if sig == _sig and _list.get_child_count() > 0:
		return
	_sig = sig
	var had_focus := _focus_id
	UI.clear(_list)
	var focus_to: Control = null
	for id in CASTER.CASTABLE:
		var card := _card(id)
		_list.add_child(card)
		if id == had_focus:
			focus_to = card.get_meta("button")
	_describe(_shown if _shown != "" else str(CASTER.CASTABLE[0]))
	UI.scale_fonts(self, "menu")
	if focus_to and is_visible_in_tree():
		focus_to.grab_focus.call_deferred()


## The spell shown in full on the right.
func _describe(id: String) -> void:
	if not Skills.SKILLS.has(id) or data == null:
		return
	_shown = id
	var r := R.spell_rank(data, id)
	var s: Dictionary = Skills.SKILLS[id]
	_name.text = "%s   %s" % [str(s["name"]).to_upper(), ("rank %d" % r) if r > 0 else "not learned"]
	_name.add_theme_color_override("font_color", Skills.school_color(id))
	var st := find_child("Stage", true, false) as Control
	if st:
		st.set_meta("id", Skills.item_of(id))
		st.set_meta("col", Skills.school_color(id))
		st.queue_redraw()
	var lines := PackedStringArray()
	lines.append(str(s["desc"]))
	lines.append("Aether %d  ·  cooldown %s s" % [roundi(CASTER.cost_of(id)), str(snappedf(Skills.cooldown(id, maxi(1, r)), 0.1)).trim_suffix(".0")])
	for i in Skills.MAX_RANK:
		lines.append("%s Rank %d: %s" % ["●" if i < r else "○", i + 1, s["ranks"][i]])
	if r <= 0:
		lines.append("Its recipe: the Recipes tab.")
	_text.text = "\n".join(lines)


func _card(id: String) -> Control:
	var s: Dictionary = Skills.SKILLS[id]
	var r := R.spell_rank(data, id)
	var accent := Skills.school_color(id)
	var panel := PanelContainer.new()
	var box := NeonTheme.box(Color(accent, 0.55 if r > 0 else 0.2), Color(NeonTheme.BG, 0.6), 1, 6, 8)
	box.content_margin_left = 6
	box.content_margin_right = 8
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", box)
	panel.custom_minimum_size.x = CARD_W
	panel.mouse_entered.connect(_describe.bind(id))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var item := Skills.item_of(id)
	var slot := ItemSlot.make(item, 0, 92.0)
	slot.show_count = false
	slot.size_flags_vertical = SIZE_SHRINK_CENTER
	var on_bar: int = data.toolbar_foot.find(item)
	slot.tooltip_text = "%s\n%s" % [s["name"], ("On toolbar slot %d." % (on_bar + 1)) if on_bar >= 0 else
		("Drag it onto the toolbar, or press 1-9 here." if r > 0 else "Learn it first: its recipe.")]
	if r > 0:
		slot.payload = {"src": "skills", "id": item}
	slot.hovered.connect(func(_i): _hovered = item; _describe(id))
	slot.mouse_exited.connect(func(): _hovered = "")
	row.add_child(slot)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(v)
	var name := UI.label(str(s["name"]), 20, accent if r > 0 else NeonTheme.DISABLED)
	name.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(name)
	var pips := ""
	for i in Skills.MAX_RANK:
		pips += "●" if i < r else "○"
	var sub := UI.label("%s    aether %d%s" % [pips, roundi(CASTER.cost_of(id)), ("    slot %d" % (on_bar + 1)) if on_bar >= 0 else ""], 14, accent if r > 0 else NeonTheme.TEXT_DIM)
	sub.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(sub)
	var why := R.cant_raise(data, id) if r > 0 else ""
	var b := UI.button("Recipe" if r <= 0 else ("Rank %d" % (r + 1) if r < Skills.MAX_RANK else "Mastered"), _raise.bind(id), 15)
	b.disabled = why != ""
	b.focus_mode = FOCUS_ALL
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 104
	b.tooltip_text = why if why != "" else ("Its recipe, on the Recipes tab." if r <= 0 else "Spends 1 skill point.")
	b.mouse_entered.connect(_describe.bind(id))
	b.focus_entered.connect(func(): _focus_id = id; _hovered = item if r > 0 else ""; _describe(id))
	row.add_child(b)
	panel.set_meta("button", b)
	return panel


func _raise(id: String) -> void:
	if R.spell_rank(data, id) <= 0:   # (not learned: its recipe, on the RECIPES tab)
		var m := get_parent()
		while m and not m.has_method("show_recipe"):
			m = m.get_parent()
		if m:
			m.show_recipe(id)
		return
	if not R.raise_spell(data, id):
		return
	_focus_id = id
	GameLog.post("%s: rank %d" % [Skills.SKILLS[id]["name"], R.spell_rank(data, id)], "good")
	Sfx.play("skill/levelup", -6.0)
	refresh()


## 1-9 over a spell you know: it goes on that toolbar slot (what was there swaps to where it was).
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _hovered == "" or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var slot := Keybinds.slot_pressed(event)   # (the toolbar's own keys - Settings > Controls)
	if slot < 0 or R.spell_rank(data, Skills.id_of(_hovered)) <= 0:
		return
	Inventory.toolbar_drop(data.toolbar_foot, slot, {"src": "skills", "id": _hovered}, true)
	get_viewport().set_input_as_handled()
	data.changed.emit()
