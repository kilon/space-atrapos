extends VBoxContainer
## Automaton tab: RECIPES - what the automaton learns to make and to cast (recipes.gd): its spells, its weapons, its
## armour sets, a column each. At the top its level and experience (a recipe's level is the automaton's - fighting
## earns it); each recipe a card: what it makes (its icon), its name and level, the materials it takes (what you
## have of each), and its button - Learn a spell, Make a weapon or a set (again, once made). Greyed, with the reason,
## when it can't be (the level, what's short, a target not in the game yet). On the right, the recipe under the
## mouse or the focus in full. Keyboard / pad: the cards' buttons take the focus (Keybinds' menu navigation).
## No class_name (loaded by path from ship_menu.gd: hot-reloaded).

const KIT := preload("res://scripts/ui/page_kit.gd")
## (the page built anew when this changes: a running game, the code reloaded)
const PLAN := 1
const R := preload("res://scripts/sim/recipes.gd")
const CARD_W := 424.0
const SIDE_W := 440.0

var data: Node
var ship: Node2D

var _head: Label
var _bar: ProgressBar
var _cols: HBoxContainer
var _name: Label
var _kind: Label
var _text: Label
var _cost: VBoxContainer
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
	body.add_theme_constant_override("separation", 20)
	add_child(body)
	_cols = HBoxContainer.new()
	_cols.add_theme_constant_override("separation", 16)
	body.add_child(_cols)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	side.custom_minimum_size.x = SIDE_W
	body.add_child(side)
	_name = UI.section("", NeonTheme.HEAD)
	side.add_child(_name)
	var st := KIT.stage(Vector2(SIDE_W, 230))
	st.name = "Stage"
	side.add_child(st)
	_kind = UI.label("", 15, NeonTheme.TEXT_DIM)
	side.add_child(_kind)
	_text = UI.note("", 15, SIDE_W, NeonTheme.TEXT)
	side.add_child(_text)
	_cost = VBoxContainer.new()
	_cost.add_theme_constant_override("separation", 2)
	side.add_child(_cost)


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
	_head.text = "LEVEL %d   ·   %s" % [lv, ("%d / %d XP" % [int(st["xp"]), need]) if lv < Skills.MAX_LEVEL else "the highest level"]
	_bar.max_value = maxf(1.0, need)
	_bar.value = float(st["xp"]) if lv < Skills.MAX_LEVEL else float(need)
	# (the cards rebuilt only when something they show changed: what's made, the level, the materials)
	var counts := {}
	for id in R.ORDER:
		for k in R.cost(id):
			counts[k] = data.count(str(k))
	var sig := str([R.made(data), st["ranks"], lv, counts, R.armour_sets().keys(), Gear.FOOT.size()]).hash()
	if sig == _sig and _cols.get_child_count() > 0:
		_describe(_shown if _shown != "" else str(R.ORDER[0]))
		return
	_sig = sig
	var had_focus := _focus_id
	UI.clear(_cols)
	var focus_to: Control = null
	for kind in R.KINDS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 5)
		_cols.add_child(col)
		col.add_child(UI.section(str(R.KIND_NAMES[kind]).to_upper(), R.KIND_COLORS[kind]))
		for id in R.ORDER:
			if str(R.RECIPES[id]["kind"]) == kind:
				var card := _card(id, R.KIND_COLORS[kind])
				col.add_child(card)
				if id == had_focus:
					focus_to = card.get_meta("button")
	_describe(_shown if _shown != "" else str(R.ORDER[0]))
	UI.scale_fonts(self, "menu")
	if focus_to and is_visible_in_tree():
		focus_to.grab_focus.call_deferred()


## The icon of what recipe `id` makes: the spell's, the weapon's, the set's first piece.
func _icon_id(id: String) -> String:
	var r: Dictionary = R.RECIPES[id]
	match str(r["kind"]):
		"spell":
			return Skills.item_of(str(r["target"]))
		"weapon":
			return Gear.item_id(str(r["target"]), R.quality(id))
	var items := R.set_items(str(r["target"]))
	return str(items[0]) if not items.is_empty() else ""


func _card(id: String, accent: Color) -> Control:
	var r: Dictionary = R.RECIPES[id]
	var there := R.target_exists(id)
	var done := R.unlocked(data, id)
	var why := R.cant_make(data, id)
	var panel := PanelContainer.new()
	var box := NeonTheme.box(Color(accent, 0.6 if done else (0.35 if why == "" else 0.18)), Color(NeonTheme.BG, 0.6), 1, 6, 8)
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
	var icon := _icon_id(id)
	var slot := ItemSlot.make(icon, 0, 76.0, not there)
	slot.show_count = false
	slot.size_flags_vertical = SIZE_SHRINK_CENTER
	slot.hovered.connect(func(_i): _describe(id))
	if str(r["kind"]) == "spell" and done:   # (a spell learned: dragged from here onto the toolbar, as from the Spell Book)
		slot.payload = {"src": "skills", "id": icon}
	row.add_child(slot)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(v)
	var name := UI.label(R.title(id), 16, accent if there else NeonTheme.DISABLED)
	name.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(name)
	var sub := UI.label("Level %d" % int(r.get("level", 1)) if there else "not in the game yet", 14, NeonTheme.TEXT_DIM)
	sub.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(sub)
	if there:   # (what it takes: a picture each, how many of how many)
		var mats := HFlowContainer.new()
		mats.add_theme_constant_override("h_separation", 8)
		mats.add_theme_constant_override("v_separation", 2)
		mats.mouse_filter = MOUSE_FILTER_IGNORE
		var h := R.have(data, id)
		for k in h:
			mats.add_child(KIT.chip(str(k), int(h[k][0]), int(h[k][1])))
		v.add_child(mats)
	var label := "Learn"
	if str(r["kind"]) == "spell":
		label = "Learned" if done else "Learn"
	else:
		label = "Make again" if done else "Make"
	if not there:
		label = "Not yet"
	var b := UI.button(label, _make.bind(id), 15)
	b.disabled = why != ""
	b.focus_mode = FOCUS_ALL
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 100
	b.tooltip_text = why if why != "" else ("Takes the materials: learns the spell." if str(r["kind"]) == "spell" else "Takes the materials: into your inventory.")
	b.mouse_entered.connect(_describe.bind(id))
	b.focus_entered.connect(func(): _focus_id = id; _describe(id))
	row.add_child(b)
	panel.set_meta("button", b)
	panel.set_meta("recipe", id)
	return panel


## The recipe shown in full on the right.
func _describe(id: String) -> void:
	if not R.RECIPES.has(id) or data == null:
		return
	_shown = id
	var r: Dictionary = R.RECIPES[id]
	var accent: Color = R.KIND_COLORS[str(r["kind"])]
	_name.text = R.title(id).to_upper()
	var st := find_child("Stage", true, false) as Control
	if st:
		st.set_meta("id", _icon_id(id))
		st.set_meta("col", accent)
		st.queue_redraw()
	_name.add_theme_color_override("font_color", accent)
	var kind: String = {"spell": "Spell", "weapon": "Weapon", "armour": "Armour set"}[str(r["kind"])]
	var made := R.times(data, id)
	var state := ""
	if R.unlocked(data, id):
		state = "learned" if str(r["kind"]) == "spell" else ("made %d time%s" % [made, "" if made == 1 else "s"])
	_kind.text = "%s   ·   level %d%s" % [kind, int(r.get("level", 1)), ("   ·   " + state) if state != "" else ""]
	_text.text = R.describe(id)
	UI.clear(_cost)
	var h := R.have(data, id)
	for k in h:
		_cost.add_child(KIT.chip(str(k), int(h[k][0]), int(h[k][1]), 46.0, true))
	var why := R.cant_make(data, id)
	if why != "" and why != "Learned.":
		_cost.add_child(UI.label(why, 15, Color(1.0, 0.45, 0.38)))
	UI.scale_fonts(_cost, "menu")


func _make(id: String) -> void:
	var lv0 := R.level(data)
	var got := R.make(data, id)
	if got.is_empty():
		return
	_focus_id = id
	var r: Dictionary = R.RECIPES[id]
	if str(r["kind"]) == "spell":
		var bar: Array = data.toolbar_foot
		var at := bar.find(got[0])
		GameLog.post("%s learned%s" % [R.title(id), (" - on toolbar slot %d" % (at + 1)) if at >= 0 else ""], "good")
	else:
		GameLog.post("%s made" % R.title(id), "good")
	if R.level(data) > lv0:
		GameLog.post("Level %d - a skill point for the Spell Book" % R.level(data), "good")
	Sfx.play("skill/levelup", -6.0)
	refresh()


## Recipe `id` shown on the right, its button focused (the Spell Book's Recipe button).
func focus_recipe(id: String) -> void:
	if not R.RECIPES.has(id):
		return
	_focus_id = id
	_describe(id)
	for card in _cols.find_children("*", "PanelContainer", true, false):
		var b = card.get_meta("button", null)
		if b is Button and card.get_meta("recipe", "") == id:
			b.grab_focus.call_deferred()
