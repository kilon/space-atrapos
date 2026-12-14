extends RefCounted
## TPlanet - a procedural planet: one of this system's (Game.Planet, Game.Planets.Items) or one made from its recipe
## alone (Game.Planets.Make("terran", 0, 42)) - its ground's height anywhere, its sea, its look.
const NAME := "TPlanet"
const A := "res://scripts/proteas/api/api.gd"
const HELP := [
	["Name / Id", "its name and record id"],
	["Kind", "planet, moon..."],
	["Template / Variation / Seed", "its recipe: the look's template and variant, the ground's seed"],
	["Radius", "metres"],
	["Sea", "none, water, ice or lava"],
	["Look", "its colours and the rest of its look (PlanetGen)"],
	["Instance", "its node (CosmosPlanet) - null for one made from a recipe"],
	["Position", "its centre (Vector3)"],
	["HeightAt(dir)", "the ground's height (metres above the radius) under a direction from the centre"],
	["SurfaceAt(dir)", "the ground's point there (Vector3, planet-local)"],
	["Altitude(point)", "how high a world point is over the ground under it"],
	["Profile(n)", "n heights round its equator (a quick look at its ground)"],
	["Highest(n)", "the highest of n samples over the sphere: [direction, height]"],
]

var Instance: Node3D
var Shape: Object   # (PlanetShape)
var Record: Dictionary = {}

func _wrap(x: Variant) -> void:
	if x is Node3D:
		Instance = x
		Shape = x.get("shape")
		Record = (x.get("rec") as Dictionary) if x.get("rec") is Dictionary else {}
	elif x is Dictionary:
		Record = x
		Shape = PlanetShape.new()
		Shape.setup(x, false)

var Name: String:
	get: return str(Record.get("name", Record.get("id", "")))
var Id: String:
	get: return str(Record.get("id", ""))
var Kind: String:
	get: return str(Record.get("type", "moon"))
var Template: String:
	get: return str(Record.get("template", ""))
var Variation: int:
	get: return int(Record.get("variant", 0))
var Seed: int:
	get: return int(Record.get("seed", 1))
var Radius: float:
	get: return float(Shape.radius) if Shape else 0.0
var Sea: String:
	get: return ["none", "water", "ice", "lava"][clampi(int(Shape.sea), 0, 3)] if Shape else "none"
var Look: Dictionary:
	get: return (Shape.look as Dictionary).duplicate() if Shape else {}
var Position: Vector3:
	get: return Instance.global_position if Instance and is_instance_valid(Instance) else Vector3.ZERO

func HeightAt(dir: Vector3) -> float:
	return float(Shape.height(dir.normalized())) if Shape else 0.0

func SurfaceAt(dir: Vector3) -> Vector3:
	return dir.normalized() * (Radius + HeightAt(dir))

func Altitude(point: Vector3) -> float:
	var local := point - Position
	return local.length() - (Radius + HeightAt(local))

func Profile(n := 36) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		var a := TAU * i / n
		out.append(HeightAt(Vector3(cos(a), 0.0, sin(a))))
	return out

func Highest(n := 2000) -> Array:
	var best := [Vector3.UP, -INF]
	var rng := RandomNumberGenerator.new()
	rng.seed = Seed
	for i in n:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var h := HeightAt(d)
		if h > float(best[1]):
			best = [d, h]
	return best

func _to_string() -> String:
	return "TPlanet('%s', %s %s, radius %d m, sea %s)" % [Name, Template, Kind, roundi(Radius), Sea]
