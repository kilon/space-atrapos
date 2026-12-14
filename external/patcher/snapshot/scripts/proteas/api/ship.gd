extends RefCounted
## TShip - a ship: yours (Game.Ship) or another's (Game.Ships.Items[0]). Hull and shield read and set, Repair, Damage.
const NAME := "TShip"
const A := "res://scripts/proteas/api/api.gd"
const HELP := [
	["Instance", "the ship's node (CosmosShip / CosmosNpcShip)"],
	["Exists", "false when the ship is gone (or you have none here)"],
	["Name", "what it's called"],
	["IsPlayer", "true for yours"],
	["Kind", "trader, pirate, patrol, hauler... (yours: player)"],
	["Empire", "whose it is"],
	["Hull / HullMax", "its hull now (read / set) and full"],
	["Shield / ShieldMax", "its shield now (read / set) and full"],
	["Position", "where it is (Vector3, metres; read / set)"],
	["Velocity", "its velocity (Vector3, m/s)"],
	["Speed", "its speed (m/s)"],
	["DistanceTo(other)", "metres to a TShip, a node or a Vector3"],
	["Repair()", "hull and shield full again"],
	["Damage(amount)", "hurts it as a hit would (shield first)"],
]

var Instance: Node3D

func _wrap(n: Variant) -> void:
	Instance = n if n is Node3D else null

var Exists: bool:
	get: return Instance != null and is_instance_valid(Instance) and Instance.is_inside_tree()

var IsPlayer: bool:
	get: return Exists and Instance == load(load(A).GAME).ship()

var Name: String:
	get:
		if not Exists: return ""
		for k in ["ship_name", "label", "display_name"]:
			if k in Instance and str(Instance.get(k)) != "": return str(Instance.get(k))
		return str(Instance.name)

var Kind: String:
	get: return "player" if IsPlayer else (str(Instance.get("kind")) if Exists and "kind" in Instance else "")

var Empire: String:
	get:
		if not Exists: return ""
		for k in ["empire", "emp", "owner"]:
			if k in Instance: return str(Instance.get(k))
		return ""

var Hull: float:
	get: return float(Instance.hull) if Exists else 0.0
	set(v): load(A).main(func(): if Exists: Instance.hull = clampf(v, 0.0, float(Instance.max_hull)))

var HullMax: float:
	get: return float(Instance.max_hull) if Exists else 0.0

var Shield: float:
	get: return float(Instance.shield) if Exists else 0.0
	set(v): load(A).main(func(): if Exists: Instance.shield = clampf(v, 0.0, float(Instance.max_shield)))

var ShieldMax: float:
	get: return float(Instance.max_shield) if Exists else 0.0

var Position: Vector3:
	get: return Instance.global_position if Exists else Vector3.ZERO
	set(v): load(A).main(func(): if Exists and not IsPlayer: Instance.global_position = v)   # (yours flies there itself - no teleporting)

var Velocity: Vector3:
	get: return Instance.velocity if Exists and "velocity" in Instance else Vector3.ZERO

var Speed: float:
	get: return Velocity.length()

func DistanceTo(other: Variant) -> float:
	var p: Vector3 = other if other is Vector3 else (other.Position if other is Object and "Position" in other and not other is Node3D else (other as Node3D).global_position)
	return Position.distance_to(p)

func Repair() -> void:
	load(A).main(func():
		if Exists:
			Instance.hull = Instance.max_hull
			Instance.shield = Instance.max_shield)

func Damage(amount: float) -> void:
	load(A).main(func():
		if Exists and Instance.has_method("hurt"):
			if IsPlayer: Instance.hurt(amount)
			else: Instance.hurt(amount, Instance.global_position))

func _to_string() -> String:
	return "TShip('%s', %s, hull %d/%d)" % [Name, Kind, roundi(Hull), roundi(HullMax)] if Exists else "TShip(none)"
