extends HBoxContainer
## Automaton tab: your INVENTORY (everything you own: Inventory's stacks, up to
## 100 of an item a slot - drag them to arrange it), your TOOLBAR (the
## automaton's 9 slots: drag anything usable onto a slot - gear equipped or
## not, the automaton's tools, supplies - or hover it and press 1-9; drag a
## slot off the bar, or right-click it, to empty it) and the automaton's
## equipment (LoadoutPanel). Click gear in the inventory to equip it; right-click a
## stack for its menu (equip it; delete it - the slot emptied, the things gone).

var data: Node
var ship: Node2D

var _grid: GridContainer
var _loadout: LoadoutPanel
var _details: Label
var _bar_foot: HBoxContainer
var _tools: HBoxContainer
var _inv_label: Label
var _hovered := ""

const SLOT := 96.0    # px: an inventory slot (doubled 2026-12-17, the user's: "in inventory double the size of slots")
const TOOL_SLOT := 84.0   # px: a tool's (the toolbar's: SLOT - both doubled with it)
const COLUMNS := Inventory.SLOTS_ROW   # (eight of them across, twelve rows - Inventory.SLOTS_MAX: the rows scroll, the wheel too)
const LOCKED := Color(0.42, 0.42, 0.42, 0.75)   # (a slot not yet opened: greyed)


func _ready() -> void:
	add_theme_constant_override("separation", 30)
	# Two columns: your inventory, toolbar, tools and the hovered item's details | the automaton's equipment, filling the rest.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	add_child(left)
	left.add_child(UI.section("INVENTORY"))
	_inv_label = UI.note("", 14, 640)
	left.add_child(_inv_label)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	left.add_child(_grid)
	left.add_child(UI.section("TOOLBAR"))
	_bar_foot = HBoxContainer.new()
	_bar_foot.add_theme_constant_override("separation", 4)
	left.add_child(_bar_foot)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 4)
	left.add_child(_tools)
	_details = UI.label("", 14, UI.TEXT_DIM)   # (hidden since 2026-12-17 - the user's: the tooltips say it)
	_details.visible = false
	left.add_child(_details)

	# The automaton: all the rest of the page - as large as it'll go, its slots spread round it.
	_loadout = LoadoutPanel.new()
	_loadout.fill = true
	_loadout.doll_height = 560.0
	_loadout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loadout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_loadout)


func refresh() -> void:
	# The automaton's equipment, from your inventory.
	_loadout.setup(data.loadout, data.items, Shipyard.cargo_capacity(data), "hold", func(): data.changed.emit())
	# The toolbar, and the automaton's tools (always with it: onto the toolbar).
	_fill_bar(_bar_foot, data.toolbar_foot)
	UI.clear(_tools)   # (no TOOLS row since 2026-12-17 - the user's: the toolbar's filled from the inventory; the tools
	_tools.visible = false   # stay on the toolbar - _fill_bar)
	# The inventory: its twelve rows of slots, stacks of up to 100 - the first `cap` open, the rest greyed till upgrades
	# open them (one a slot); more than fits (a save from before): shown in the locked ones, to take out.
	_scroll_grid()
	_details.visible = false   # (a page built before: its hover text gone)
	UI.clear(_grid)
	var cap := Shipyard.cargo_capacity(data)
	var used := Inventory.slots_used(data.items)
	var inv := Inventory.slots(data.items, data.layout_hold, clampi(maxi(cap, used), cap, Inventory.SLOTS_MAX))
	_inv_label.text = "%d / %d slots open (%d locked: upgrades open them, one each), up to %d of an item in each  ·  worth %d dr  ·  %d dr in hand" % [
		used, cap, Inventory.SLOTS_MAX - cap, Inventory.STACK, _value(), data.credits]
	for i in Inventory.SLOTS_MAX:
		var st: Array = inv[i] if i < inv.size() else []
		var slot := ItemSlot.make(st[0] if not st.is_empty() else "", int(st[1]) if not st.is_empty() else 0, SLOT, i >= cap)
		if i >= cap:
			slot.modulate = LOCKED
			slot.tooltip_text = "Locked - an upgrade opens it: the Inventory slot upgrade at a station's workshop, or a Cargo Rack."
			if not st.is_empty():   # (over what's open: take it out - nothing goes in)
				slot.tooltip_text = Items.tooltip(st[0], int(st[1]), "Locked slot: drag it to an open one.")
				slot.payload = {"src": "hold", "index": i, "id": st[0]}
			_grid.add_child(slot)
			continue
		if not st.is_empty():
			slot.tooltip_text = Items.tooltip(st[0], int(st[1]), _hint(st[0]))
			slot.hovered.connect(_show_details)
			slot.mouse_exited.connect(func(): _hovered = "")
			slot.clicked.connect(_on_item_clicked)
			slot.gui_input.connect(_slot_input.bind(slot, str(st[0]), int(st[1])))
			slot.payload = {"src": "hold", "index": i, "id": st[0]}
		slot.accepts = func(d): return d.get("src") == "hold" or _loadout.is_mine(d)
		slot.on_drop = _drop_on_slot.bind(i)
		_grid.add_child(slot)


## The grid in a scroll of its own, the rest of the column's height (made if missing: a page built before it too).
func _scroll_grid() -> void:
	_grid.columns = COLUMNS
	if _grid.get_parent() is ScrollContainer:
		(_grid.get_parent() as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		return
	var left := _grid.get_parent()
	var at := _grid.get_index()
	var sc := ScrollContainer.new()
	sc.name = "InventoryScroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS   # (a scroll bar; the wheel scrolls it too)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(COLUMNS * (SLOT + 4.0) + 12.0, SLOT * 2.0 + 4.0)
	left.remove_child(_grid)
	sc.add_child(_grid)
	left.add_child(sc)
	left.move_child(sc, at)


## A stack right-clicked: its menu by the mouse (UI.context_menu) - equip it (gear), delete it (its slot emptied: the
## things destroyed; a main quest item can't be).
func _slot_input(event: InputEvent, slot: Control, id: String, n: int) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		return
	slot.accept_event()
	var items: Array = []
	if Gear.side(id) == "foot":
		items.append(["Equip", func(): _on_item_clicked(id)])
	if str(Items.info(id).get("kind", "")) != "quest":
		items.append(["Delete item  (%s ×%d)" % [Items.display_name(id), n], func(): _delete(id, n)])
	if not items.is_empty():
		UI.context_menu(self, get_viewport().get_mouse_position(), items, Items.display_name(id).to_upper())


## A stack deleted: `n` of `id` gone for good, its slot empty.
func _delete(id: String, n: int) -> void:
	n = mini(n, data.count(id))
	if n > 0 and data.remove_item(id, n):
		GameLog.post("Destroyed %d %s" % [n, Items.display_name(id)], "warn")
		if _hovered == id:
			_details.text = ""
	refresh()


## What clicking a stack does.
func _hint(id: String) -> String:
	if Gear.side(id) == "foot":
		return "Click (or drag it onto the automaton) to equip it."
	if Inventory.toolbar_id(id, true) != "":
		return "Drag it onto the toolbar, or hover it and press 1-9."
	return "Drag it to arrange your inventory."


func _show_details(id: String) -> void:
	_hovered = id
	var it: Dictionary = Items.info(id)
	var price := "Main quest item - cannot be sold." if it["kind"] == "quest" else "Sells for %d drachmas each." % it["value"]
	_details.text = "%s  ×%d\n%s\n%s" % [it["name"], data.count(id), it["desc"], price]


func _on_item_clicked(id: String) -> void:
	if Gear.side(id) == "foot":
		if _loadout.take_from_grid(id):
			GameLog.post("Equipped %s" % Gear.title(id), "good")
		refresh()


## The toolbar's row: its 9 slots, each showing how many you have; drops
## (Inventory.toolbar_drop), swaps, dragged off - emptied.
func _fill_bar(row: HBoxContainer, bar: Array) -> void:
	UI.clear(row)
	for tid in Inventory.TOOLS:   # (the automaton's tools - no row of their own to drag them from: always on the bar,
		if not bar.has(tid) and bar.has(""):   # moved about it but never off; one cleared before, back in a gap)
			bar[bar.find("")] = tid
	for i in bar.size():
		var tid: String = bar[i]
		var n := Inventory.toolbar_count(data, tid, true) if tid != "" else 0
		var ts := ItemSlot.make(tid, maxi(n, 0), SLOT, n == 0)
		ts.tooltip_text = "%d  %s" % [i + 1, Items.display_name(tid) if tid != "" else "-"]
		ts.gui_input.connect(_bar_input.bind(bar, i))
		ts.payload = {"src": "toolbar", "which": "foot", "index": i, "id": tid}
		ts.accepts = func(d): return Inventory.toolbar_accepts(d, true)
		ts.on_drop = func(d): Inventory.toolbar_drop(bar, i, d, true); refresh()
		ts.on_drag_lost = func():
			if not Inventory.TOOLS.has(str(bar[i])):   # (a tool dragged off: stays)
				Inventory.toolbar_clear(bar, i)
			refresh.call_deferred()
		row.add_child(ts)


func _bar_input(event: InputEvent, bar: Array, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if not Inventory.TOOLS.has(str(bar[i])):   # (a tool stays on the bar)
			Inventory.toolbar_clear(bar, i)
		refresh()


## A stack dropped on an inventory slot: from the inventory - they swap; gear dragged off the automaton - taken off.
func _drop_on_slot(d: Dictionary, i: int) -> void:
	if _loadout.is_mine(d):
		_loadout.take_off(str(d["slot"]))
	elif d.get("src") == "hold":
		Inventory.swap(data.layout_hold, int(d["index"]), i)
	refresh()


## 1-9 over something usable: it goes on that slot of the toolbar.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _hovered == "" or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var slot := Keybinds.slot_pressed(event)   # (the toolbar's own keys - Settings > Controls)
	if slot < 0:
		return
	if Inventory.toolbar_id(_hovered, true) != "":
		Inventory.toolbar_drop(data.toolbar_foot, slot, {"src": "hotkey", "id": _hovered}, true)
		get_viewport().set_input_as_handled()
		refresh()


func _value() -> int:
	var total := 0
	for id in data.held_items():
		total += Items.info(id)["value"] * data.count(id)
	return total
