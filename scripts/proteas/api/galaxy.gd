extends RefCounted
## TGalaxy - the star systems, the empires and how they stand: Game.Universe.
const NAME := "TGalaxy"
const A := "res://scripts/proteas/api/api.gd"
## What a property gives, by class (Code Insight follows Game.Player.Ship.).
const TYPES := {"Current": "system"}
const HELP := [
	["Current", "the system you're in (TSystem)"],
	["Systems", "every system (TSystem each)"],
	["System(id)", "one system by its id (TSystem)"],
	["Find(name)", "the system of that name (null: none)"],
	["Empires", "the empires' ids"],
	["EmpireName(e)", "an empire's full name"],
	["Relation(a, b)", "how two empires stand (-100 to 100)"],
	["AtWar(a, b) / Allied(a, b)", "whether they are"],
	["Owner(system)", "whose a system is"],
]

var Current: Object:
	get: return System(str(load(load(A).GAME).system()))
var Systems: Array:
	get: return Galaxy.systems.keys().map(func(id): return System(str(id)))

func System(id: String) -> Object:
	return load(A).make("system", id)

func Find(name: String) -> Object:
	for id in Galaxy.systems:
		if str(Galaxy.systems[id].get("name", "")).to_lower() == name.to_lower():
			return System(str(id))
	return null

var Empires: Array:
	get: return Galaxy.EMPIRES.keys()

func EmpireName(e: String) -> String:
	return Galaxy.empire_name(e)
func Relation(a: String, b: String) -> float:
	return Galaxy.relation(a, b)
func AtWar(a: String, b: String) -> bool:
	return Galaxy.at_war(a, b)
func Allied(a: String, b: String) -> bool:
	return Galaxy.allied(a, b)
func Owner(system: String) -> String:
	return Galaxy.owner_of(system)

func _to_string() -> String:
	return "TGalaxy(%d systems, you're in %s)" % [Galaxy.systems.size(), Current.Name]
