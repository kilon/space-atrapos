extends RefCounted
## TNpc - a person in the world: a townsperson, a guard, a pirate (Game.NPCs). Health read and set, Say, Damage.
const NAME := "TNpc"
const A := "res://scripts/proteas/api/api.gd"
const HELP := [
	["Instance", "the person's node (CosmosNpc)"],
	["Exists", "false when they're gone"],
	["Name", "what they're called"],
	["Role", "citizen, guard, pirate, kilon..."],
	["Model", "the character they're made as (pirate, guard, athenian...)"],
	["Weapon", "what they carry (rifle, bow, axe - or \"\")"],
	["Health / HealthMax", "their health now (read / set) and full"],
	["Dead", "true when they've fallen"],
	["Position", "where they are (Vector3, metres)"],
	["DistanceTo(other)", "metres to a TNpc, a node or a Vector3"],
	["Say(text)", "a line said by them (in the event log)"],
	["Damage(amount)", "hurts them as a hit would"],
	["Heal()", "full health again"],
]

var Instance: Node3D

func _wrap(n: Variant) -> void:
	Instance = n if n is Node3D else null

var Exists: bool:
	get: return Instance != null and is_instance_valid(Instance) and Instance.is_inside_tree()
var Name: String:
	get: return str(Instance.get("label")) if Exists else ""
var Role: String:
	get: return str(Instance.get("role")) if Exists else ""
var Model: String:
	get: return str(Instance.get("model_id")) if Exists else ""
var Weapon: String:
	get: return str(Instance.get("weapon")) if Exists else ""
var Health: float:
	get: return float(Instance.get("hp")) if Exists else 0.0
	set(v): load(A).main(func(): if Exists: Instance.set("hp", clampf(v, 0.0, float(Instance.get("max_hp")))))
var HealthMax: float:
	get: return float(Instance.get("max_hp")) if Exists else 0.0
var Dead: bool:
	get: return Exists and bool(Instance.get("dead"))
var Position: Vector3:
	get: return Instance.global_position if Exists else Vector3.ZERO

func DistanceTo(other: Variant) -> float:
	var p: Vector3 = other if other is Vector3 else (other.Position if other is Object and not other is Node3D else (other as Node3D).global_position)
	return Position.distance_to(p)

func Say(text: String) -> void:
	load(A).main(func(): GameLog.post("%s: %s" % [Name, text], "info"))

func Damage(amount: float) -> void:
	load(A).main(func(): if Exists and Instance.has_method("hurt"): Instance.hurt(amount, Instance.global_position))

func Heal() -> void:
	Health = HealthMax

func _to_string() -> String:
	return "TNpc('%s', %s, health %d/%d)" % [Name, Role, roundi(Health), roundi(HealthMax)] if Exists else "TNpc(none)"
