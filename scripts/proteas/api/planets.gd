extends RefCounted
## TPlanets - this system's planets (Game.Planets) and the recipe kitchen: Make a planet from a template, a variant and
## a seed, without flying there (its ground answers HeightAt at once).
const NAME := "TPlanets"
const A := "res://scripts/proteas/api/api.gd"
## What a property gives, by class (Code Insight follows Game.Player.Ship.).
const TYPES := {"Current": "planet"}
const HELP := [
	["Count", "the planets of this system"],
	["Items", "them (TPlanet each)"],
	["Item(i)", "the i-th"],
	["Current", "the one you're on or nearest (TPlanet; null in deep space)"],
	["Find(name)", "the planet of that name here (null: none)"],
	["Templates", "the looks' templates a planet can be made of"],
	["Make(template, variant, seed, kind, size)", "a planet made from its recipe alone (TPlanet, no node)"],
]

var Count: int:
	get: return load(load(A).GAME).planets().size()

var Items: Array:
	get: return load(load(A).GAME).planets().filter(func(n): return is_instance_valid(n)).map(func(n): return load(A).make("planet", n))

func Item(i: int) -> Object:
	var l := Items
	return l[i] if i >= 0 and i < l.size() else null

var Current: Object:
	get:
		var n: Node = load(load(A).GAME).planet()
		return load(A).make("planet", n) if n else null

func Find(name: String) -> Object:
	for p in Items:
		if p.Name.to_lower() == name.to_lower():
			return p
	return null

var Templates: Array:
	get: return PlanetGen.TEMPLATES.keys() if "TEMPLATES" in PlanetGen else []

func Make(template := "terran", variant := 0, seed := 1, kind := "planet", size := 900.0) -> Object:
	return load(A).make("planet", {"template": template, "variant": variant, "seed": seed, "type": kind, "size": size,
		"name": "%s %d" % [template.capitalize(), seed], "id": "proteas_%s_%d" % [template, seed]})

func _to_string() -> String:
	return "TPlanets(%d here)" % Count
