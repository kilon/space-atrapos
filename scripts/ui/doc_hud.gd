extends RefCounted
## The in-game HUD for the docs (DocGui's `hud` screen: `hud:flight` - your ship, the default - and `hud:foot`). Made of the game's
## own parts, as Cosmos puts them together (`_build_game_hud`): the 2D HUD scene (health gauge, event log, toolbar, flash
## message) bound to a CosmosShipProxy, the bottom-right icons (Cosmos.hud_icon - the same function), the flight minimap
## (flight_minimap.gd ensure), the tutorial's panel (CosmosTutor) and CosmosHud (compass bar, sights, VEL / ALT, readout) -
## on a stand-in for the Cosmos (doc_hud_stub.gd: an empty system) and a ship that is only its numbers (doc_hud_ship.gd).
## Demo values; nothing of the game's state is touched (the event log's history, the tutorial's state - put back).
## The drawn parts aren't controls: `regions(stub)` gives each its place on the 1920 x 1080 screen, from CosmosHud's own
## layout - the host's "regions" meta, which DocGui.find reads. No class name (loaded by path - live reload).

const STUB := "res://scripts/ui/doc_hud_stub.gd"
const SHIP := "res://scripts/ui/doc_hud_ship.gd"
const WALKER := "res://scripts/ui/doc_hud_walker.gd"

const LOG_FLIGHT := [["info", "Undocked from Helios Dock"], ["good", "Hyperion drive engaged"], ["info", "Arrived at Kydonia"],
	["combat", "You dealt 42 damage to Raider (shields)"], ["danger", "Raider hit you for 18 (shields 18)"], ["loot", "+3 Titanium ore"],
	["mission", "Mission complete: Courier run   +320 dr"]]
const LOG_FOOT := [["info", "Landed on Amnissos"], ["good", "You stood up from the seat"], ["info", "Scanner: 4 deposits marked"],
	["loot", "+5 Iron ore"], ["quest", "Sell your ore at the city's ore buyer"]]


## The screen made inside `host` (a 1920 x 1080 Control).
static func build(host: Control, state: String) -> void:
	var foot := state == "foot"
	var back := ColorRect.new()
	back.name = "Backdrop"
	back.color = Color(0.015, 0.02, 0.04)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(back)
	var stub: Node = load(STUB).new()
	stub.name = "HudStub"
	stub.host = host
	host.add_child(stub)
	stub.add_child(_spells())
	# You: a ship that is its numbers; the camera; your (scratch) data.
	var ship: Node3D = load(SHIP).new()
	ship.process_mode = Node.PROCESS_MODE_DISABLED
	ship.set("control", false)
	stub.add_child(ship)
	ship.remove_from_group("cam_solid")
	ship.set("max_hull", 200.0)
	ship.set("hull", 140.0)
	ship.set("max_shield", 120.0)
	ship.set("shield", 85.0)
	ship.set("throttle", 0.6)
	ship.set("heat", 0.25)
	ship.set("velocity", Vector3(0, 0, -108))
	ship.set("guns", [{"name": "Pulse cannon", "ammo": ""}, {"name": "Pulse cannon", "ammo": ""}])
	var cam := Camera3D.new()
	cam.process_mode = Node.PROCESS_MODE_DISABLED
	stub.add_child(cam)
	cam.rotation_degrees = Vector3(0, 0, 0)
	var data: Node = load("res://scripts/sim/player_data.gd").new()
	data.process_mode = Node.PROCESS_MODE_DISABLED
	stub.add_child(data)
	data.remove_from_group("player_data")
	var proxy: Node2D = CosmosShipProxy.new()
	proxy.set("cosmos", stub)
	stub.add_child(proxy)
	proxy.remove_from_group("player")
	proxy.process_mode = Node.PROCESS_MODE_DISABLED
	stub.ship = ship
	stub.cam = cam
	if foot:
		var w: Node3D = load(WALKER).new()
		stub.add_child(w)
		stub.walker = w
		w.position = Vector3(0, 2, 0)
	stub.contacts = [
		["station", "Helios Dock", Vector3(5200, 900, -9000), null, false, false],
		["planet", "Kydonia", Vector3(-9000, -600, -4000), null, false, false],
		["trader", "Trader", Vector3(2200, -300, -3000), Color(0.6, 0.65, 0.7), false, false],
		["pirate", "Raider", Vector3(-3400, 700, -5600), Color(1.0, 0.42, 0.3), false, true],
		["rock", "Asteroid", Vector3(7000, 200, 2500), null, false, false]]
	# The 2D HUD scene, bound as Cosmos does.
	var h2: Node = load("res://scenes/ui/hud.tscn").instantiate()
	stub.add_child(h2)
	h2.event_log.remove_from_group("event_log")   # (the game's posts stay the game's)
	h2.event_log.name = "EventLog"
	h2.event_log.set_meta("open", true)   # (never folded: its lines are what the picture shows)
	h2.event_log._apply_min()
	_demo_log(h2.event_log, LOG_FOOT if foot else LOG_FLIGHT)
	h2.bind(proxy, data)
	h2.hint.visible = false
	if h2.mining_panel:
		h2.mining_panel.visible = false
	h2.gauge.name = "HealthGauge"
	if foot:
		h2.gauge.which = "automaton"
		var outline: Texture2D = load("res://scripts/ui/asset_view.gd").icon("character", "player", 256, "portrait")
		h2.gauge.shape_source = func(): return outline
		h2.gauge.silhouette = outline
		h2.gauge.hull_name = "HEALTH"
		h2.gauge.shield_name = "SHIELD"
		h2.gauge.read = func(): return [82.0, 100.0, 45.0, 60.0]
		h2.gauge.fuel = func(): return [70.0, 100.0, 0.0]
		h2.gauge.fuel_name = "Stamina"
	else:
		h2.gauge.fuel = func(): return [data.fuel_max() * 0.72, data.fuel_max(), Shipyard.FUEL_JUMP]
	h2.gauge.refresh()
	h2.message.text = "Scanner: 4 deposits marked" if foot else "Hyperion drive engaged"
	h2.message.modulate.a = 1.0
	stub.hud2d = h2
	var C: GDScript = load("res://scripts/world/space/cosmos.gd")
	for i in C.HUD_ICONS.size():
		var ic: Array = C.HUD_ICONS[i]
		C.hud_icon(h2, ic[0], ic[1], EditorIcons.tip(ic[2], ic[3], ic[4]), str(ic[3]), C.hud_icon_rect(i), func(): pass)
	if not foot:
		load("res://scripts/world/player/flight_minimap.gd").ensure(h2, stub)
	# The tutorial's panel: its state the game's own put back after.
	var had: Variant = CosmosGame.extra.get("tutor", null)
	var done := {}
	for st in CosmosTutor.STEPS:
		if st[0] == ("scan" if foot else "cruise"):
			break
		done[st[0]] = true
	CosmosGame.extra["tutor"] = {"done": done}
	var tutor := CosmosTutor.new()
	tutor.process_mode = Node.PROCESS_MODE_DISABLED
	stub.add_child(tutor)
	if had == null:
		CosmosGame.extra.erase("tutor")
	else:
		CosmosGame.extra["tutor"] = had
	tutor.get("_panel").name = "TutorialPanel"
	# CosmosHud: the compass, the sights, the readout.
	var hud := CosmosHud.new()
	hud.cosmos = stub
	hud.ship = ship
	hud.cam = cam
	stub.hud = hud
	var nav := Node.new()
	nav.name = "NavList"   # (CosmosHud makes its navigation list when missing: not here)
	hud.add_child(nav)
	stub.add_child(hud)


static func _spells() -> Node:
	var n: Node = load(STUB).Spells.new()
	n.name = "Spells"
	return n


## The event log's lines: the demo's, in the log's own format.
static func _demo_log(log: GameLog, lines: Array) -> void:
	var t := 0
	var out := []
	for l: Array in lines:
		t += 17
		out.append("[color=#6b7a8f]%02d:%02d[/color]  [color=#%s]%s[/color]" % [t / 60 + 4, t % 60, GameLog.COLORS[l[0]].to_html(false), l[1]])
	var rt: RichTextLabel = log.get("_text")
	rt.clear()
	rt.append_text("\n".join(out))
	# Its events page shown - whatever tab the game's own log is on (GameLog.tab is shared: put back as it was).
	(func() -> void:
		if is_instance_valid(log):
			var was: String = GameLog.tab
			log.show_tab("events")
			GameLog.tab = was).call_deferred()


## The named places of what CosmosHud and the minimap draw (not controls), on the 1920 x 1080 screen: Compass, Sights, VEL,
## ALT, Readout, Minimap, MinimapRange - from their own layout functions - and aliases of a few controls (QuestColumn).
static func regions(stub: Node) -> Dictionary:
	var out := {}
	var hud: Control = stub.hud
	var vs := hud.size
	if vs.x < 100.0:
		return out
	var H := CosmosHud
	var foot: bool = stub.walker != null
	var c := vs * 0.5
	# The compass bar: its arch, the box, the latitude and longitude under it.
	var g: Array = H._compass_geo(vs)
	var box: Rect2 = H._compass_box(vs)
	out["Compass"] = Rect2(c.x - H.C_ENDS * float(g[2]) - 8.0, 0.0, H.C_ENDS * float(g[2]) * 2.0 + 16.0, box.end.y + 40.0)
	var R := vs.y * H.SIGHTS_R
	if foot:
		out["Sights"] = Rect2(c - Vector2(22, 22), Vector2(44, 44))
	else:
		out["Sights"] = Rect2(c - Vector2(R, R) * 1.07, Vector2(R, R) * 2.14)
		out["VEL"] = _gauge_rect(c, R, -1.0)
		out["ALT"] = _gauge_rect(c, R, 1.0)
		var gg: Control = stub.hud2d.gauge
		if gg:
			var gr := gg.get_global_rect()
			out["Readout"] = Rect2(gr.position.x + 4.0, gr.end.y + 4.0, 480, 130)
		var m: Control = stub.hud2d.get_node_or_null("FlightMinimap")
		if m and m.visible:
			var RX: float = m.RX
			var T: float = m.TILT
			var mc: Vector2 = m.get_global_rect().position + Vector2(m.size.x * 0.5, m.size.y - RX * T - 12.0)
			out["Minimap"] = Rect2(mc.x - RX - 12.0, mc.y - RX * T - 26.0, RX * 2.0 + 24.0, RX * T * 2.0 + 44.0)
			out["MinimapRange"] = Rect2(mc.x + RX - 120.0, mc.y - RX * T - 28.0, 128.0, 24.0)
	var tp: Control = stub.hud2d.get_node_or_null("TutorialPanel") if stub.hud2d else null
	if tp == null:
		for n in stub.find_children("TutorialPanel", "Control", true, false):
			tp = n
	if tp and tp.is_visible_in_tree():
		out["QuestColumn"] = tp.get_global_rect()
	return out


## A VEL / ALT gauge's box (CosmosHud._gauge_geo): its arc, the number beside it, its label and the world's name.
static func _gauge_rect(c: Vector2, R: float, side: float) -> Rect2:
	var g: Array = CosmosHud._gauge_geo(c, R, side)
	var at: Vector2 = g[2]
	var r := Rect2(at - Vector2(0, 18), Vector2.ZERO).expand(at + Vector2(side * 110.0, 40.0))
	for a: float in [g[0], g[1]]:
		r = r.expand(c + Vector2.from_angle(a) * R)
	return r
