extends RefCounted
## TSystem - a star system (Game.Universe.Current, Game.Universe.System(id)).
const NAME := "TSystem"
const A := "res://scripts/proteas/api/api.gd"
const HELP := [
	["Id / Name", "its id and name"],
	["Owner / OwnerName", "the empire that holds it, and its full name"],
	["Star", "its star's kind"],
	["Pirates", "how thick with pirates it is (0 to 1)"],
	["Neighbours", "the systems its lanes lead to (TSystem each)"],
	["Planets", "its planets' records (dictionaries)"],
	["Record", "its own record (a dictionary)"],
]

var Id := ""

func _wrap(id: Variant) -> void:
	Id = str(id)

var Record: Dictionary:
	get: return Galaxy.system(Id)
var Name: String:
	get: return str(Record.get("name", Id))
var Owner: String:
	get: return Galaxy.owner_of(Id)
var OwnerName: String:
	get: return Galaxy.empire_name(Owner)
var Star: String:
	get: return str(Record.get("star", ""))
var Pirates: float:
	get: return float(Record.get("pirates", 0.0))
var Neighbours: Array:
	get: return Galaxy.neighbors(Id).map(func(n): return load(A).make("system", n))
var Planets: Array:
	get: return Galaxy.system_planets(Id)

func _to_string() -> String:
	return "TSystem('%s', %s)" % [Name, OwnerName]
