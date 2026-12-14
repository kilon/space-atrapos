extends RefCounted
## TPlayer - you: Game.Player. Properties read and set (Credits, Fuel), the cargo, your reputation.
const NAME := "TPlayer"
const A := "res://scripts/proteas/api/api.gd"
## What a property gives, by class (Code Insight follows Game.Player.Ship.).
const TYPES := {"Ship": "ship"}
const HELP := [
	["Credits", "your drachmae (read / set: Game.Player.Credits += 100)"],
	["Fuel", "the tank, 0 to 1 (read / set)"],
	["FuelMax", "the tank's size"],
	["Cargo", "your hold: {item id: count}"],
	["CargoFree", "room left in the hold"],
	["Stamina", "your stamina now"],
	["Skills", "your skills: {skill: level}"],
	["OnFoot", "true when you're walking"],
	["Position", "where you are (Vector3, metres)"],
	["Ship", "your ship (a TShip)"],
	["Count(id)", "how many of item id you hold"],
	["Give(id, n)", "n of an item into the hold (as much as fits) - the number taken"],
	["Take(id, n)", "n of an item out of the hold - true when you had them"],
	["Has(id)", "whether you hold at least one, or own that fitting"],
	["Equip(id)", "a fitting (a system) owned"],
	["Reputation(empire)", "your standing with an empire (-100 to 100)"],
	["ChangeReputation(empire, n)", "your standing changed by n"],
]

func _d() -> Node:
	return CosmosGame.data

var Credits: int:
	get: return int(_d().credits) if _d() else 0
	set(v): load(A).main(func(): if _d(): _d().credits = maxi(0, v))

var Fuel: float:
	get: return float(_d().fuel_level()) / maxf(float(_d().fuel_max()), 0.001) if _d() else 0.0
	set(v): load(A).main(func():
		if _d():
			_d().fuel = clampf(v, 0.0, 1.0) * float(_d().fuel_max())
			_d().changed.emit())

var FuelMax: float:
	get: return float(_d().fuel_max()) if _d() else 0.0

var Cargo: Dictionary:
	get: return (_d().items as Dictionary).duplicate() if _d() else {}

var CargoFree: int:
	get: return int(_d().cargo_free()) if _d() else 0

var Stamina: float:
	get: return float(_d().stamina) if _d() else 0.0

var Skills: Dictionary:
	get: return (_d().skills as Dictionary).duplicate() if _d() else {}

var OnFoot: bool:
	get: return load(load(A).GAME).onFoot()

var Position: Vector3:
	get: return load(load(A).GAME).position()

var Ship: Object:
	get: return load(A).make("ship", load(load(A).GAME).ship())

func Count(id: String) -> int:
	return int(_d().count(id)) if _d() else 0

func Give(id: String, n := 1) -> int:
	return load(load(A).GAME).give(id, n)

func Take(id: String, n := 1) -> bool:
	return load(load(A).GAME).take(id, n)

func Has(id: String) -> bool:
	return _d() != null and (int(_d().count(id)) > 0 or bool(_d().has_equipment(id)))

func Equip(id: String) -> void:
	load(A).main(func(): if _d(): _d().add_equipment(id))

func Reputation(empire: String) -> float:
	return float(Galaxy.reputation.get(empire, 0.0)) if "reputation" in Galaxy else 0.0

func ChangeReputation(empire: String, n: float) -> void:
	load(A).main(func(): Galaxy.change_reputation(empire, n, "Proteas"))

func _to_string() -> String:
	return "TPlayer(%d drachmae, fuel %d%%, %d free in the hold)" % [Credits, roundi(Fuel * 100.0), CargoFree]
