extends RefCounted
## TShips - the other ships in this system: Game.Ships (Items, Count, Near, OfEmpire, OfKind, Nearest).
const NAME := "TShips"
const A := "res://scripts/proteas/api/api.gd"
## What a property gives, by class (Code Insight follows Game.Player.Ship.).
const TYPES := {"Nearest": "ship"}
const HELP := [
	["Count", "how many ships are here (not yours)"],
	["Items", "them all (TShip each)"],
	["Item(i)", "the i-th"],
	["Near(metres)", "those within that distance of you, nearest first"],
	["Nearest", "the nearest (a TShip; Exists false when none)"],
	["OfEmpire(e)", "those of empire e"],
	["OfKind(k)", "those of kind k (trader, pirate, patrol...)"],
]

func _nodes() -> Array:
	return load(load(A).GAME).ships().filter(func(n): return is_instance_valid(n))

var Count: int:
	get: return _nodes().size()

var Items: Array:
	get: return _nodes().map(func(n): return load(A).make("ship", n))

func Item(i: int) -> Object:
	var ns := _nodes()
	return load(A).make("ship", ns[i] if i >= 0 and i < ns.size() else null)

func Near(metres: float) -> Array:
	var at: Vector3 = load(load(A).GAME).position()
	var ns := _nodes().filter(func(n): return (n as Node3D).global_position.distance_to(at) <= metres)
	ns.sort_custom(func(a, b): return (a as Node3D).global_position.distance_to(at) < (b as Node3D).global_position.distance_to(at))
	return ns.map(func(n): return load(A).make("ship", n))

var Nearest: Object:
	get:
		var l := Near(INF)
		return l[0] if not l.is_empty() else load(A).make("ship", null)

func OfEmpire(e: String) -> Array:
	return Items.filter(func(s): return s.Empire == e)

func OfKind(k: String) -> Array:
	return Items.filter(func(s): return s.Kind == k)

func _to_string() -> String:
	return "TShips(%d here)" % Count
