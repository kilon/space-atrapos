extends Control
## The Automaton - the automaton's own computer (Tab, opening on the
## Inventory): tabbed window with the Inventory, the Recipes (what the
## automaton learns to make and cast - its spells, weapons and armour sets:
## recipes_page.gd; the unlocks, in place of the old game's tech tree), the
## Spells (the Spell Book: skill_book_page.gd), the Maps (MapsPage: its
## Planet, Solar system and Galaxy tabs - M, G) and the Archive (every
## book); Quest hidden (a sandbox). The game goes on while
## it's open (only the Esc menu pauses); it closes by itself when you're hit
## (Main.close_menus_on_hit). GALAXY_TAB is kept (its index: other code opens
## tabs by number) - it opens the MAP tab on its Galaxy map.

const TABS := ["INVENTORY", "MAP", "GALAXY", "QUEST", "ARCHIVE", "RECIPES", "SPELLS", "CHARACTER"]
const INVENTORY_TAB := 0
const MAP_TAB := 1
const GALAXY_TAB := 2
const QUEST_TAB := 3
const ARCHIVE_TAB := 4
const RECIPES_TAB := 5
const SPELLS_TAB := 6
const CHARACTER_TAB := 7   # (your automaton's attributes as bars: character_page.gd)
## (No tech tree - the recipes unlock things now; no industry tab - refining and making are the ship's own devices: DeviceMenu.)
const PAGES := [
	preload("res://scripts/ui/pages/inventory_page.gd"),
	preload("res://scripts/ui/pages/maps_page.gd"),
	null,   # (GALAXY_TAB: the MAP tab's Galaxy map)
	preload("res://scripts/ui/pages/quest_page.gd"),
	preload("res://scripts/ui/archive.gd"),
	preload("res://scripts/ui/pages/recipes_page.gd"),
	preload("res://scripts/ui/pages/skill_book_page.gd"),
	preload("res://scripts/ui/pages/character_page.gd"),
]

## The tabs shown, in their order on the bar (the hidden ones' indices kept: older callers, saves' terminals) - 1-5
## pick these.
const SHOWN := [INVENTORY_TAB, CHARACTER_TAB, RECIPES_TAB, SPELLS_TAB, MAP_TAB, ARCHIVE_TAB]

var data: Node
var ship: Node2D

var current := 0
var _bar: HBoxContainer
var _header: Control
var _pages: Array[Control] = []


func _ready() -> void:
	hide()
	set_anchors_preset(PRESET_FULL_RECT)
	Keybinds.register_menu(self)   # (WASD / D-pad move the focus; Q / E or LB / RB switch tabs)


func cycle_tab(d: int) -> void:
	var k := SHOWN.find(MAP_TAB if current == GALAXY_TAB else current)   # (in the bar's order, past the hidden ones)
	show_tab(SHOWN[wrapi(k + d, 0, SHOWN.size())])


## Pages are built on first open (they need data/ship set by the game).
func _build() -> void:
	var root := UI.modal(self, Color(NeonTheme.TEXT_DIM, 0.9), Vector2.ZERO, true)

	var header := HBoxContainer.new()
	header.add_child(UI.label("AUTOMATON", 28, NeonTheme.HEAD))
	header.add_child(UI.spacer())
	var kh := UI.label("", 14, UI.TEXT_DIM)
	kh.name = "KeysHint"
	header.add_child(kh)
	_keys_hint()
	header.add_child(EditorIcons.docs_button(self, "computer", EditorDocs.GAME))
	header.add_child(EditorIcons.dress(UI.button("", close), "close", EditorIcons.tip("Close the Automaton", "{key:computer}  ·  {key:menu_back}", "Closes this window (the game goes on while it's open - it closes by itself if you're attacked).\n{key:computer}, {key:inventory}, or {key:sector_map} / {key:galaxy_map} on their own tabs also close it.")))
	root.add_child(header)

	_bar = UI.tab_bar(TABS, show_tab)
	var tab_info := [["ui_cargo", "Your inventory, your toolbar and your automaton's equipment."],
		["ui_system", "The maps, each its own tab: the planet you're on or nearest as a globe (what you've explored of it, its towns and their plans), the solar system in 3D, and the galaxy in 3D."],
		["ui_galaxy", "The galaxy map in 3D."],
		["ui_journal", "The main quest's journal: chapters, the current objective and what happened so far."],
		["ui_codex", "The Archive: every book of the game in one place - the pilot's guide, the tutorial, the encyclopedia of what you've discovered, the controls, the versions and the Talos manual. Search them all at once."],
		["ui_tech", "The recipes: spells to learn, weapons and armour sets to make, from the materials you carry."],
		["ui_guide", "The Spell Book: your spells, their ranks - skill points raise them."],
		["characters", "Your automaton's attributes as it's equipped: damage, rate of fire, reach, health, shield, accuracy, healing, speed and every resistance."]]
	for i in _bar.get_child_count():
		var tb := _bar.get_child(i)
		tb.set_meta("tab", i)
		EditorIcons.dress_tab(tb, tab_info[i][0], EditorIcons.tip(TABS[i].capitalize(), str(SHOWN.find(i) + 1) + ("  ·  M  ·  G" if i == MAP_TAB else ""), tab_info[i][1]))
	(_bar.get_child(QUEST_TAB) as Control).visible = false   # (no main quest: a sandbox - the tab kept, its index with it, hidden)
	(_bar.get_child(GALAXY_TAB) as Control).visible = false   # (the galaxy: a map of the MAP tab's - the index kept)
	var order: Array = []   # (on the bar in SHOWN's order, the hidden ones after: a button's tab is its meta "tab")
	for i in SHOWN:
		order.append(_bar.get_child(i))
	for b in _bar.get_children():
		if not order.has(b):
			order.append(b)
	for k in order.size():
		_bar.move_child(order[k], k)
	root.add_child(_bar)

	# Pages scroll when large text makes them bigger than the window.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	root.add_child(scroll)
	_header = header
	var content := MarginContainer.new()
	content.add_theme_constant_override("margin_top", 8)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(content)
	_content = content
	for script in PAGES:
		_pages.append(null)   # (each page built the first time its tab shows: page())
	if not data.changed.is_connected(_refresh_current):
		data.changed.connect(_refresh_current)
	if not Settings.text_scale_changed.is_connected(_refresh_current):
		Settings.text_scale_changed.connect(_refresh_current)


## Built by an older version of this window (fewer tabs than TABS: a running game, the code reloaded live) - made
## again: the old window let go (not the curtain - HexReveal), the pages built anew as they're shown.
func _stale() -> bool:
	return not _pages.is_empty() and (_pages.size() != TABS.size() or _bar == null or _bar.get_child_count() != TABS.size())


func _rebuild() -> void:
	for ch in get_children():
		if ch is HexReveal:
			continue
		remove_child(ch)
		ch.queue_free()
	_pages.clear()
	_bar = null
	_build()


## The bar's buttons lit: tab `index`'s (by its meta "tab" - the bar's in SHOWN's order).
func _select(index: int) -> void:
	for b in _bar.get_children():
		(b as Button).set_pressed_no_signal(int(b.get_meta("tab", -1)) == index)


## Made ahead, unseen (a scene built a piece a frame under the loading veil -
## main.gd): the window, then the pages the keys open directly (Tab / I: the
## inventory with its slots and their icons baked; M / G: the maps)
## one a frame - a page made at its first showing was the long frame of a
## first Tab or G (the galaxy: 20 ms to make, then as much to draw).
## Each step a frame of its own (all in one: a 40-60 ms frame): the window,
## the inventory page, then the window shown for two frames unseen (its layout
## and text done now, not in the frame of the first Tab - MenuBackdrop leaves
## it be: "prewarm"), the slots' icons a few ms a frame, then the maps.
const ICONS_US := 3000
var _warming := false

func prewarm() -> void:
	if data == null or not is_inside_tree():
		return
	if _pages.is_empty():
		_build()
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var p := page(INVENTORY_TAB)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if not visible:
		_warming = true
		set_meta("prewarm", true)
		modulate.a = 0.01   # (all but invisible - but drawn: at 0 it's skipped, and nothing's made ahead)
		show()
		show_tab(INVENTORY_TAB)
		await get_tree().process_frame
		if not is_inside_tree() or not _warming:
			return
		HexReveal.play(self)   # (its curtain too: every part drawn through its shader once - their pipelines made now)
		for i in 2:
			await get_tree().process_frame
			if not is_inside_tree() or not _warming:
				return
		_end_warming(true)
	var t0 := Time.get_ticks_usec()
	for s in p.find_children("*", "", true, false):
		var id = s.get("item_id")
		if id is String and id != "":
			Items.icon_texture(id, s.get("dim") == true)
		if Time.get_ticks_usec() - t0 > ICONS_US:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			t0 = Time.get_ticks_usec()
	var maps := page(MAP_TAB)
	for i in [maps.SOLAR, maps.GALAXY, maps.PLANET]:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		maps.sub(i)


## The unseen showing over (prewarm) - or cut short: opened or closed meanwhile.
func _end_warming(hide_it: bool) -> void:
	if not _warming:
		return
	_warming = false
	HexReveal.stop(self)
	if hide_it:
		hide()
	remove_meta("prewarm")
	modulate.a = 1.0


## Opens on `tab` - the Inventory unless told otherwise (Tab, I); M / G open
## it on the maps.
## The header's line of keys, as they're bound now.
func _keys_hint() -> void:
	var kh := find_child("KeysHint", true, false) as Label
	if kh:
		kh.text = Keybinds.fill("{key:slot_1}-{key:slot_5} switch tabs  ·  {key:sector_map} map  ·  {key:galaxy_map} galaxy  ·  {key:help} pilot's guide  ·  {key:computer} / {key:menu_back} to close  ·  hover any icon for help")


func open(tab := INVENTORY_TAB) -> void:
	_end_warming(true)   # (shown unseen just now: opened for real - the backdrop and the curtain too)
	if _pages.is_empty():
		_build()
	elif _stale():
		_rebuild()
	var was_open := visible and not HexReveal.closing(self)
	_keys_hint()   # (the keys as bound now - Settings > Controls)
	show()
	show_tab(INVENTORY_TAB if tab < 0 or tab >= TABS.size() else tab)
	if not was_open:
		HexReveal.play(self)   # (a curtain of hexagon tiles reveals it - or, closing, turns round)


## Closes it - the hexagon curtain backwards, then hidden.
func close() -> void:
	if _warming:
		_end_warming(true)
		return
	if not visible:
		return
	if HexReveal.closing(self):
		open(current)   # (Tab again while it closes: it turns round)
		return
	HexReveal.play(self, true, hide)


func show_tab(index: int, sub := -1) -> void:
	if index == GALAXY_TAB:   # (the old tab: the MAP tab's Galaxy map)
		index = MAP_TAB
		sub = 2
	if _stale():
		_rebuild()
	current = index
	_select(index)
	var p := page(index)
	for i in _pages.size():
		if _pages[i] != null:
			_pages[i].visible = i == index
	if index == MAP_TAB:
		# On a planet M is its map (the globe), else the solar map's.
		if sub < 0:
			sub = p.PLANET if _planet_here() else p.SOLAR
		p.show_sub(sub, false)   # (refreshed just below)
	_refresh_current()


## The 3D game (Cosmos) - set by it: on a planet, M opens the planet's map.
var world: Node


## On a planet (the 3D game: on foot, landed or low over it).
func _planet_here() -> bool:
	var c := world if world else get_tree().current_scene
	if c == null or not c.has_method("planet_below"):
		return false
	if c.walker and c.walker.get("planet"):
		return true
	return c.ship != null and c.planet_below(c.ship.global_position, 3000.0) != null


## The RECIPES tab, on recipe `id` (the Spell Book's spell not learned yet: its recipe).
func show_recipe(id: String) -> void:
	show_tab(RECIPES_TAB)
	var p := page(RECIPES_TAB)
	if p.has_method("focus_recipe"):
		p.focus_recipe(id)


## The MAP tab's maps page (MapsPage), made if need be.
func maps() -> Control:
	return page(MAP_TAB)


var _content: Control

## Page `index` - built now if it hasn't been yet (opening the computer built
## all seven at once: a long first frame).
func page(index: int) -> Control:
	if index == GALAXY_TAB:
		index = MAP_TAB
	if _pages[index] == null:
		var p: Control = PAGES[index].new()
		p.data = data
		p.ship = ship
		if "world" in p:
			p.world = world
		p.hide()
		_content.add_child(p)
		_pages[index] = p
	return _pages[index]


func _refresh_current() -> void:
	if visible and not _pages.is_empty() and _pages[current] != null:
		_pages[current].refresh()
		# Menus & panels text size (pages rebuild rows on refresh). The header
		# and tabs stop at 150% so they always fit; the pages scroll.
		UI.scale_fonts(_pages[current], "menu")
		UI.scale_fonts(_header, "menu", 1.5)
		UI.scale_fonts(_bar, "menu", 1.5)


# _input (not _unhandled_input) so Tab isn't swallowed by GUI focus navigation.
func _input(event: InputEvent) -> void:
	if not visible or _warming or UI.esc_menu_open():
		return  # the Esc menu on top handles input
	if event.is_action_pressed("ui_cancel"):
		close()   # (Esc or pad B closes it - Esc again: the Esc menu)
	elif Keybinds.pressed(event, "computer") or Keybinds.pressed(event, "inventory"):
		close()
	elif Keybinds.pressed(event, "trade_layer") and current == MAP_TAB:
		_pages[current].toggle_trade()
	elif Keybinds.pressed(event, "sector_map"):
		if current == MAP_TAB and _pages[MAP_TAB].current != _pages[MAP_TAB].GALAXY:
			close()
		else:
			show_tab(MAP_TAB)
	elif Keybinds.pressed(event, "galaxy_map"):
		if current == MAP_TAB and _pages[MAP_TAB].current == _pages[MAP_TAB].GALAXY:
			close()
		else:
			show_tab(GALAXY_TAB)
	elif Keybinds.slot_pressed(event) >= 0 and Keybinds.slot_pressed(event) < SHOWN.size():
		show_tab(SHOWN[Keybinds.slot_pressed(event)])   # (the toolbar's 1-3 - Settings > Controls: the tabs you see, in order)
	else:
		return
	get_viewport().set_input_as_handled()
