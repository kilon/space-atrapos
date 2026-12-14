extends RefCounted
## TNpcs - the people around: Game.NPCs (townsfolk, guards, pirates on the ground).
const NAME := "TNpcs"
const A := "res://scripts/proteas/api/api.gd"
## What a property gives, by class (Code Insight follows Game.Player.Ship.).
const TYPES := {"Nearest": "npc"}
const HELP := [
	["Count", "how many people there are about"],
	["Items", "them all (TNpc each)"],
	["Citizens", "the towns' people"],
	["Hostile", "the pirates and others after you"],
	["Near(metres)", "those within that distance of you, nearest first"],
	["Nearest", "the nearest (a TNpc; Exists false when none)"],
	["OfRole(role)", "those of a role (citizen, guard, pirate...)"],
	["Find(name)", "the first whose name has that text (null: none)"],
]

func _nodes() -> Array:
	var w: Node = load(A).world()
	if w == null: return []
	var out: Array = []
	for k in ["npcs", "citizens"]:
		for n in (w.get(k) if w.get(k) is Array else []):
			if is_instance_valid(n) and not out.has(n):
				out.append(n)
	return out

var Count: int:
	get: return _nodes().size()
var Items: Array:
	get: return _nodes().map(func(n): return load(A).make("npc", n))
var Citizens: Array:
	get: return OfRole("citizen")
var Hostile: Array:
	get: return Items.filter(func(p): return p.Role == "pirate" and not p.Dead)

func Near(metres: float) -> Array:
	var at: Vector3 = load(load(A).GAME).position()
	var l := Items.filter(func(p): return p.Position.distance_to(at) <= metres)
	l.sort_custom(func(a, b): return a.Position.distance_to(at) < b.Position.distance_to(at))
	return l

var Nearest: Object:
	get:
		var l := Near(INF)
		return l[0] if not l.is_empty() else load(A).make("npc", null)

func OfRole(role: String) -> Array:
	return Items.filter(func(p): return p.Role == role)

func Find(name: String) -> Object:
	for p in Items:
		if p.Name.to_lower().contains(name.to_lower()):
			return p
	return null

func _to_string() -> String:
	return "TNpcs(%d about)" % Count
