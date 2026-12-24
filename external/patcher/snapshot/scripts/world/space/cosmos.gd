class_name Cosmos
extends "res://scripts/world/space/cosmos/cw_traffic.gd"
## The 3D game (stage 1 of turning the whole game 3D: space). A star system
## of the galaxy (Galaxy's - the 2D game's systems, planets and stations,
## at PlanetShape.PX_TO_M metres a map unit) built in 3D: its star,
## planets and moons of real procedural ground (CosmosPlanet: seen from
## orbit and flown down to, the same terrain), gas giants and their rings,
## stations, asteroid fields, a sky of stars and nebulae - and your
## ship, flown from a third-person camera (CosmosShip, CosmosCam, CosmosHud).
## Jump to another star on the hyperdrive (Hyperdrive - Shift + J): the next system
## is built the same way, under the jump's tunnel.
##
## Floating origin: the ship is kept near the world's origin (everything is
## moved back by its offset when it strays SHIFT_AT away) - float precision
## stays fine at any distance from the star. The scene builds itself a piece
## a frame under the loading veil (build_settled: every planet's first
## patches in); the planets refine their ground at LOD_HZ.
##   LoadVeil.change_to(Cosmos.SCENE, "3D space")
## The class is a chain of files (scripts/world/space/cosmos/): cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd;
## this file - input, the menu, the free mouse.

# --- Input, the menu ---------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not built:
		return
	if (event is InputEventKey or event is InputEventJoypadButton) and not event.is_echo() and event.is_action("attack") and not (pause_menu and pause_menu.visible):
		_attack_button(event.is_pressed())   # (fire rebound to a key or a pad button)
		return
	if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
		# (the controls: Keybinds' actions - rebound in Settings > Controls)
		if Keybinds.pressed(event, "pause"):
			if pause_menu and not pause_menu.visible:
				pause_menu.open()
		elif Keybinds.pressed(event, "target"):
			pick_target()
		elif Keybinds.pressed(event, "computer") or Keybinds.pressed(event, "inventory"):
			if _computer and _computer.visible:
				_computer.close()
			else:
				open_computer(0)
		elif Keybinds.pressed(event, "sector_map"):   # (M: the planet's map on a world, else the solar map)
			open_map_here()
		elif Keybinds.pressed(event, "galaxy_map"):
			open_map(2)
		elif Keybinds.pressed(event, "land"):
			if walker == null and _dock.is_empty():
				if ship.state == "fly":
					if not dock_pad.is_empty() or station_near() != null:
						request_dock()   # (near a station: a pad - again: cancel)
					else:
						land()
				elif ship.state == "landed":
					undock() if docked else ship.take_off()
			elif walker != null:   # (on foot there's nothing to land: the event log's)
				hud2d.toggle_event_log()
		elif Keybinds.pressed(event, "event_log"):
			hud2d.toggle_event_log()
		elif Keybinds.pressed(event, "stand_up"):
			if walker == null and (ship.state == "fly" or (ship.state == "landed" and _dock.is_empty())):
				get_out()   # (up from the seat - landed, docked, or in flight: the ship flies on)
		elif Keybinds.pressed(event, "up"):
			if walker == null and ship.state == "landed" and _dock.is_empty():
				undock() if docked else ship.take_off()
		elif Keybinds.pressed(event, "tool"):
			if walker and walker.deck == null and deposits:
				deposits.toggle_digger()
		elif Keybinds.pressed(event, "crouch"):
			if walker and walker.has_method("stance_toggle"):
				walker.stance_toggle("crouch")
		elif Keybinds.pressed(event, "prone"):
			if walker and walker.has_method("stance_toggle"):
				walker.stance_toggle("prone")
		elif Keybinds.pressed(event, "ship_call"):
			if walker and walker.deck == null:
				ship_call()
		elif Keybinds.pressed(event, "dock"):
			if walker == null and ship.state == "fly":
				request_dock()
		elif Keybinds.pressed(event, "scan"):
			if walker:
				sandbox.scan()
		elif Keybinds.pressed(event, "drop"):
			if walker:
				sandbox.drop_or_pick()
		elif Keybinds.pressed(event, "tutor"):
			tutor.toggle()
		elif Keybinds.pressed(event, "lock"):
			if walker and walker.deck == null and builds:
				builds.lock_near(walker)
		elif builds and builds.tool_out() and Keybinds.pressed(event, "build_menu"):
			open_build_menu()
		elif builds and builds.tool_out() and Keybinds.pressed(event, "build_rotate"):
			builds.turn_piece()
		elif builds and builds.tool_out() and Keybinds.pressed(event, "build_mode"):
			builds.next_mode()
		elif builds and builds.tool_out() and Keybinds.pressed(event, "build_snap"):
			builds.toggle_snap()
	elif event is InputEventMouseButton and event.pressed and builds and builds.tool_out() and not free_mouse and Keybinds.pressed(event, "build_rotate"):
		builds.turn_piece()   # (the middle button: the builder's piece turned)
	elif event is InputEventMouseButton and not (pause_menu and pause_menu.visible) and _toggle_click(event):
		pass   # (a right click: the mouse freed / captured again)
	elif event is InputEventMouseButton and free_mouse and not (pause_menu and pause_menu.visible):
		_free_click(event)
	elif event is InputEventMouseButton and event.is_action("attack") and not (pause_menu and pause_menu.visible):   # (the left button - Settings > Controls)
		_attack_button(event.pressed)


## The fire button ("attack": the left mouse button, or a key it's rebound to) pressed or let go.
func _attack_button(down: bool) -> void:
	if down and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and _may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif walker:
		# (the left click on foot: what's in reach - a person, a terminal, a seat, the
		# pilot's seat, a package - else the rifle / the mining beam)
		if down and not (builds and builds.tool_out()) and interact():
			if walker:   # (the pilot's seat clicked: you're at the controls - no walker any more)
				walker.trigger = false
		else:
			walker.trigger = down
	else:
		ship.trigger = down


func _build_game_hud() -> void:
	_proxy = CosmosShipProxy.new()
	_proxy.cosmos = self
	add_child(_proxy)
	_mirror = CosmosMapMirror.new()
	_mirror.cosmos = self
	add_child(_mirror)
	await _stage()   # (the HUD made, put in, bound: a loading step each - all at once a 35 ms frame)
	var h2: Node = load("res://scenes/ui/hud.tscn").instantiate()
	h2.process_mode = Node.PROCESS_MODE_PAUSABLE
	await _stage()
	hud2d = h2
	add_child(hud2d)
	await _stage()   # (its own _ready a step, its binding the next)
	hud2d.bind(_proxy, CosmosGame.data)
	hud2d.toolbar.slot_pressed.connect(_use_slot)
	hud2d.hint.visible = false   # (the 2D game's click-to-fly hints: not here - the tutorial's icon instead)
	hud2d.gauge.shape_source = func(): return _proxy.sprite.texture   # (your 3D hull from above - AssetView.icon)
	if hud2d.mining_panel:
		hud2d.mining_panel.process_mode = Node.PROCESS_MODE_DISABLED   # (no mining in the 3D game yet)
		hud2d.mining_panel.visible = false
	await _stage()
	# Bottom right, icons (each its key over it): the Automaton's inventory, the map (as M), the tutorial (its book in the Archive).
	var acts := {"InventoryButton": func(): open_computer(0), "MapButton": open_map_here, "TutorialButton": open_guide}
	for i in HUD_ICONS.size():
		var ic: Array = HUD_ICONS[i]
		hud_icon(hud2d, ic[0], ic[1], EditorIcons.tip(ic[2], ic[3], ic[4]), str(ic[3]), hud_icon_rect(i), acts[ic[0]])
	if not Keybinds.changed.is_connected(_hud_keys):
		Keybinds.changed.connect(_hud_keys)   # (rebound in Settings > Controls: the key over the icon follows)


## The HUD's bottom-right icons: [node name, icon, title, key, tooltip] (also what the docs' HUD screen - DocHud - shows).
const HUD_ICONS := [["InventoryButton", "ui_cargo", "Inventory", "{key:computer}", "Your inventory, your toolbar and your automaton's equipment."],
	["MapButton", "planets", "Map", "{key:sector_map}", "The map: the world you're on or near, as a globe - else the system you're in."],
	["TutorialButton", "help", "Guide", "{key:help}", "The pilot's guide - how to play, every screen and system; the tutorial beside it in the Automaton's Archive."]]


## Icon `i`'s place: its offsets from the HUD's bottom right corner.
static func hud_icon_rect(i: int) -> Rect2:
	var right := -16.0 - (HUD_ICONS.size() - 1 - i) * 56.0
	return Rect2(right - 48.0, -64.0, 48.0, 48.0)


## The keys over the HUD's icons, as bound now.
func _hud_keys() -> void:
	if hud2d == null or not is_instance_valid(hud2d):
		return
	for l in hud2d.get_children():
		if l is Label and l.has_meta("keyref"):
			(l as Label).text = Keybinds.fill(str(l.get_meta("keyref"))).get_slice(" / ", 0)


## Whether something at `p` (world) is near enough to you to be in the event log.
func within_news(p: Vector3) -> bool:
	var f := focus()
	return f == null or f.global_position.distance_to(p) <= NEWS_REACH


## The map, as M opens it: the planet's map on (or near) a world, else the solar map.
func open_map_here() -> void:
	open_map(0 if planet_map_ok() else 1)


## The planet map is for a world you're on: on foot on one, or your ship landed on or low over one (within 3 km) - in
## space or on a station it's off (MapsPage greys its tab).
func planet_map_ok() -> bool:
	if on_station():
		return false
	if walker != null:
		return walker.get("planet") != null or planet_below(walker.global_position, 3000.0) != null
	return ship != null and planet_below(ship.global_position, 3000.0) != null


## On a station - docked, or on foot in its port / hangar (on no world): no planet map there (MapsPage).
func on_station() -> bool:
	return docked or hangar != null or (walker != null and walker.get("planet") == null and (ship == null or walker.get("deck") != ship.get("interior")))


## An icon button at the HUD's bottom right (`r`: its offsets from that corner), its key written over it.
static func hud_icon(hud: Node, id: String, icon: String, tip: String, key: String, r: Rect2, act: Callable) -> void:
	var b := Button.new()
	b.name = id
	EditorIcons.dress(b, icon, tip)
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = r.position.x
	b.offset_top = r.position.y
	b.offset_right = r.end.x
	b.offset_bottom = r.end.y
	b.pressed.connect(act)
	b.text = ""
	b.expand_icon = true
	hud.add_child(b)
	if key == "":
		return
	var l := Label.new()
	l.name = id + "Key"
	l.set_meta("keyref", key)
	l.text = Keybinds.fill(key).get_slice(" / ", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", NeonTheme.CYAN)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	l.offset_left = r.position.x - 8.0
	l.offset_right = r.end.x + 8.0
	l.offset_top = r.position.y - 24.0
	l.offset_bottom = r.position.y - 2.0
	hud.add_child(l)


## The Automaton open on its MAP tab's map `sub` (0 the planet's, 1 the solar system's, 2 the galaxy's).
func open_map(sub: int) -> void:
	var tab: int = load("res://scripts/ui/ship_menu.gd").MAP_TAB
	open_computer(tab)
	_computer.show_tab(tab, sub)


## The pilot's guide (as F1): the Automaton's Archive, on the guide.
func open_guide() -> void:
	var archive: int = load("res://scripts/ui/ship_menu.gd").ARCHIVE_TAB
	open_computer(archive)
	var arch: Node = _computer.page(archive)
	if arch and arch.has_method("open_book"):
		arch.open_book("guide")


func open_tutorial() -> void:
	var archive: int = load("res://scripts/ui/ship_menu.gd").ARCHIVE_TAB
	open_computer(archive)
	var arch: Node = _computer.page(archive)
	if arch and arch.has_method("open_book"):
		arch.open_book("tutorial")


## A toolbar slot: what's on it used (an energy drink...).
func _use_slot(i: int) -> void:
	var slot: Dictionary = hud2d.toolbar.slot_at(i)
	var id := str(slot.get("id", ""))
	if id != "":
		hud.flash(Items.display_name(id))


func _gauge_on_walker(on: bool) -> void:
	if hud2d == null or hud2d.gauge == null:
		return
	var g: HealthGauge = hud2d.gauge
	if on:
		g.which = "automaton"
		var outline: Texture2D = load("res://scripts/ui/asset_view.gd").icon("character", "player", 256, "portrait")   # (its 3D model's head and shoulders, drawn once)
		g.shape_source = func(): return outline   # (the automaton's outline, as the 2D game's surface gauge)
		g.silhouette = outline
		g.hull_name = "HEALTH"
		g.shield_name = "SHIELD"
		g.read = func(): return [walker.hp, walker.max_hp(), walker.shield, walker.max_shield] if is_instance_valid(walker) else [100.0, 100.0, 60.0, 60.0]   # (its shield the ring round it, as the ship's)
		g.fuel = func(): return [CosmosGame.data.stamina, Stamina.MAX, 0.0]
		g.fuel_name = "Stamina"
	else:
		g.which = "ship"
		g.shape_source = func(): return _proxy.sprite.texture   # (your 3D hull from above - AssetView.icon)
		g.silhouette = _proxy.sprite.texture
		g.hull_name = "HULL"
		g.shield_name = "SHIELDS"
		g.read = func(): return [ship.hull, ship.max_hull, ship.shield, ship.max_shield]
		g.fuel = func(): return [CosmosGame.data.fuel_level(), CosmosGame.data.fuel_max(), Shipyard.FUEL_JUMP]
		g.fuel_name = "Fuel"
	g.refresh()


## The mouse is captured for steering - not in a test, a tour or a bot's window.
## Out of the window (Alt+Tab, another window clicked): the mouse let go - the
## ship and the camera read it only while it's captured; a click back in captures it again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if ship:
			ship.trigger = false
		if walker:
			walker.trigger = false


func _may_capture() -> bool:
	return DisplayServer.get_name() != "headless" and not Settings.bot_arg() and DisplayServer.window_is_focused() and not free_mouse   # (never grabbed while you're in another window, or the mouse is free)


# --- The free mouse ----------------------------------------------------------------


func set_free_mouse(on: bool) -> void:
	free_mouse = on
	_press = ""
	_dragging = false
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if ship:
			ship.trigger = false
		if walker:
			walker.trigger = false
	elif _may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	load("res://scripts/ui/neon_cursor.gd").use(true)   # (the game's own cursor, the HUD's look - everywhere)
	hud.flash("Mouse free - right click with the left held captures it again" if on else "Mouse captured")


## The ship and the camera read the mouse's motion: captured - or free and dragged.
func mouse_steers() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (free_mouse and _dragging)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_CTRL and not event.echo \
			and (event as InputEventKey).location == KEY_LOCATION_RIGHT:
		set_meta("rctrl", event.pressed)   # (right Ctrl held: its right click frees / captures the mouse)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and has_meta("asset_pick") \
			and load("res://scripts/world/game/asset_pick.gd").escape(self):
		get_viewport().set_input_as_handled()   # (Esc drops the pick - it doesn't open the menu as well)
		return
	# (before the ship and the camera see it: a press moved far enough is a drag - they steer with it)
	if free_mouse and _press == "pointer" and not _dragging and event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).position.distance_to(_press_at) > DRAG_PX:
			_dragging = true
	if _toggle_held and event is InputEventMouseMotion:
		_toggle_moved += (event as InputEventMouseMotion).relative.length()


## The free mouse's button (a right click): down - noted; up again without a drag -
## the mouse freed, or captured again. True if it was that button.
## The mouse freed / captured again by a right click while the left button is held (the user, 2026-12-11: "remove the
## right click for releasing and capturing the mouse and instead use right click while left click is pressed"); a right
## click alone is the pick's (free: its menu, or dropping it) - captured, nothing.
## Since 2026-12-17 the chord is right Ctrl + a right click (the user: "capturing and uncapturing the mouse is now
## assigned to right ctrl + right clcik") - not the left button held.
func _toggle_click(event: InputEventMouseButton) -> bool:
	if event.pressed and InputMap.has_action("free_mouse") and event.is_action_pressed("free_mouse", false, false):   # (loose: Ctrl held too)
		var chord := bool(get_meta("rctrl", false)) and event.ctrl_pressed
		if chord and not free_mouse and walker and builds and builds.tool_out():
			return false   # (the builder in hand: its own clicks - the mouse stays yours)
		_toggle_held = true
		_toggle_moved = 0.0
		set_meta("toggle_chord", chord)
		if free_mouse and not chord:
			load("res://scripts/world/game/asset_pick.gd").right_press(self)
		return true
	if not event.pressed and _toggle_held and event.is_action_released("free_mouse"):
		_toggle_held = false
		var chord := bool(get_meta("toggle_chord", false))
		set_meta("toggle_chord", false)
		if _toggle_moved > DRAG_PX:
			return true
		var AP := load("res://scripts/world/game/asset_pick.gd")
		if chord:
			_press = ""   # (the held left button's release that goes with it isn't a click - no pick)
			_dragging = false
			if free_mouse:
				AP.deselect(self)
			set_free_mouse(not free_mouse)
		elif free_mouse:
			AP.right_click(self, event.position)   # (a pick's menu, or dropping it; nothing picked - nothing)
		return true
	return false


func _free_click(event: InputEventMouseButton) -> void:
	if Keybinds.pressed(event, "pointer"):
		_press = "pointer"
		_press_at = event.position
		_dragging = false
	elif not event.pressed and _press != "":
		var click := not _dragging and event.position.distance_to(_press_at) <= DRAG_PX
		_press = ""
		_dragging = false
		if click and event.is_action_released("pointer"):
			load("res://scripts/world/game/asset_pick.gd").left_click(self, event.position)   # (the asset under it, cycling)
			var b := body_at(event.position)
			if b != null:
				target = b
				hud.flash("Target: %s" % label_of(b))


## The body (planet, station, gate, ship...) under the screen point `at`, or null:
## the one whose middle is nearest it, within its size on the screen (28 px at least).
func body_at(at: Vector2) -> Node3D:
	var best: Node3D = null
	var bd := INF
	var per_m := get_viewport().get_visible_rect().size.y * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
	for b: Node3D in bodies():
		if not is_instance_valid(b) or b == ship or cam.is_position_behind(b.global_position):
			continue
		var d := maxf(cam.global_position.distance_to(b.global_position), 1.0)
		var r := maxf(radius_of(b) / d * per_m, 28.0)
		var off := cam.unproject_position(b.global_position).distance_to(at)
		if off < r and off / r < bd:
			bd = off / r
			best = b
	return best


func _build_pause_menu() -> void:
	var pl := CanvasLayer.new()
	pl.name = "PauseLayer"
	pl.layer = 50
	pl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pl)
	pause_menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	pause_menu.overlay = true
	pause_menu.visible = false
	pl.add_child(pause_menu)
	pause_menu.visibility_changed.connect(func():
		var on: bool = pause_menu.visible
		ship.control = not on and walker == null
		if walker:
			walker.control = not on
			if not on:
				walker.set_meta("jump_spent", true)   # (Space that closed it: not a jump as well)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on or not _may_capture() else Input.MOUSE_MODE_CAPTURED)


func _exit_tree() -> void:
	_release_traders()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
