extends Node
## The little "Cosmos" behind the docs' HUD screen (DocHud): what CosmosHud, the minimap, the toolbar and the 2D HUD ask of the
## game - an empty system, you flying (or standing) in it. Nothing of the real game is touched. `prebuilding` true: the event
## log inside it is "built ahead" - it keeps the game's history, posts no welcome. Its _process keeps the screen as it should
## be: the ALT gauge open, the minimap's contacts the demo's, the named regions (CosmosHud's drawn parts) registered.
## No class name (loaded by path - live reload).

var prebuilding := true
var target = null
var walker = null
var docked := false
var dungeon = null
var ship = null
var cam = null
var hud2d = null
var hud = null
var host: Control = null
var ship_elsewhere := false
var ship_away := false
var planets: Array = []
var stations: Array = []
var fields: Array = []
var lairs: Array = []
var npc_ships: Array = []
var monsters: Array = []
var star = null
var origin := Vector3.ZERO
var system_id := ""
var dock_pad := {}
var dock_station = null
var sandbox = null
var gas = null
var deposits = null
var contacts: Array = []   # [kind, label, position (m, from the ship), colour or null, rim, target]


func bodies() -> Array:
	return []


func label_of(_b) -> String:
	return ""


func radius_of(_b) -> float:
	return 0.0


func nearest_planet(_p = null):
	return null


func riding():
	return null


func ship_aim() -> Vector3:
	return Vector3.ZERO


func station_near():
	return null


func terminal_here() -> Array:
	return []


func is_docking() -> bool:
	return false


func planet_below(_p = null, _r = 0.0):
	return null


func landing_check() -> String:
	return ""


func aim() -> Array:
	return [null, 0.0, 0.0]


func system_position() -> Vector3:
	return Vector3.ZERO


func focus():
	return ship


## What a spell caster answers the toolbar (none cast, none cooling).
class Spells extends Node:
	func cooldown_left(_id: String) -> float:
		return 0.0

	func cooldown_total(_id: String) -> float:
		return 0.0


func _process(_delta: float) -> void:
	if hud == null or not is_instance_valid(hud) or host == null:
		return
	if walker == null:
		hud.set("_alt_k", 1.0)   # (ALT open: there's no world here to come near)
		var m: Control = hud2d.get_node_or_null("FlightMinimap") if hud2d else null
		if m and m.visible:
			m.set("_gathered_at", 1 << 50)   # (no gathering: the demo's contacts stay)
			if not m.has_meta("doc_filled"):
				m.set_meta("doc_filled", true)
				_fill_minimap(m)
	host.set_meta("regions", load("res://scripts/ui/doc_hud.gd").regions(self))


## The minimap's contacts: the demo's, each as the minimap's own gathering would make it.
func _fill_minimap(m: Control) -> void:
	var list: Array = m.get("_contacts")
	list.clear()
	for c: Array in contacts:
		var n := Node3D.new()
		add_child(n)
		n.position = c[2]
		var kind := str(c[0])
		var big := kind in ["star", "planet", "gas", "station"]
		var col: Color = c[3] if c[3] != null else m.call("_colour", n, kind)
		list.append([n, kind, col, CompassIcons.cell(CompassIcons.index(kind)), bool(c[5]), bool(c[4]), str(c[1]), 20.0 + (2.0 if big else -2.0)])
