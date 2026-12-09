class_name CosmosStationProxy
extends Node2D
## A 3D station as the game's Station Menu sees it (stage 5: the hangar's
## terminals open the real menu - market, outfitting, weapons, shipyard,
## missions, the workshop): its id, name, empire and health, in map units.

var station_id := ""
var station_name := ""
var empire := ""
var accent := Color(0.3, 0.85, 1.0)
var _health := 100.0


func setup(st: CosmosStation) -> void:
	station_id = str(st.record.get("id", ""))
	station_name = str(st.record.get("name", "Station"))
	empire = str(st.record.get("empire", ""))
	accent = Galaxy.empire_color(empire)
	_health = float(Galaxy.station_health(station_id)) if Galaxy.stations.has(station_id) else 100.0


## A station by its record alone (no CosmosStation of it near: a city spaceport's cargo office - its market's).
func setup_id(sid: String) -> void:
	var rec: Dictionary = Galaxy.stations.get(sid, {})
	station_id = sid
	station_name = str(rec.get("name", "Station"))
	empire = Galaxy.station_owner(sid) if not rec.is_empty() else ""
	accent = Galaxy.empire_color(empire)
	_health = float(Galaxy.station_health(sid)) if not rec.is_empty() else 100.0


func health() -> float:
	return _health
