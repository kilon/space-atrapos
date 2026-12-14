extends RefCounted
## TMissions - your missions and the offers where you're docked: Game.Missions.
const NAME := "TMissions"
const A := "res://scripts/proteas/api/api.gd"
const HELP := [
	["Active", "the missions you've taken (TMission each)"],
	["Count", "how many you've taken"],
	["DockedAt", "the station you're docked at (its name; \"\" in flight)"],
	["Offers", "the missions offered there (TMission each)"],
	["OffersAt(station)", "the missions offered at a station (by its name)"],
	["Find(text)", "your first mission whose title has that text (null: none)"],
]

func _ms() -> Node:
	return CosmosGame.missions

var Active: Array:
	get: return (_ms().active as Array).map(func(m): return load(A).make("mission", m)) if _ms() else []

var Count: int:
	get: return (_ms().active as Array).size() if _ms() else 0

var DockedAt: String:
	get:
		var w: Node = load(A).world()
		if w == null or not bool(w.get("docked")) or w.get("dock_station") == null: return ""
		return str((w.get("dock_station").get("record") as Dictionary).get("name", ""))

var Offers: Array:
	get: return OffersAt(DockedAt) if DockedAt != "" else []

func OffersAt(station: String) -> Array:
	if _ms() == null or station == "": return []
	var w: Node = load(A).world()
	var emp := ""
	if w and w.get("dock_station") != null:
		emp = str((w.get("dock_station").get("record") as Dictionary).get("empire", ""))
	return (_ms().offers_for(station, emp) as Array).map(func(m): return load(A).make("mission", m))

func Find(text: String) -> Object:
	for m in Active:
		if m.Title.to_lower().contains(text.to_lower()):
			return m
	return null

func _to_string() -> String:
	return "TMissions(%d taken)" % Count
