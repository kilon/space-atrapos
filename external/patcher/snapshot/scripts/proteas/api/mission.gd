extends RefCounted
## TMission - a mission: on offer at the station you're docked at, or one you've taken (Game.Missions).
const NAME := "TMission"
const A := "res://scripts/proteas/api/api.gd"
const HELP := [
	["Title / Description", "what it's called and what it asks"],
	["Kind", "its type (deliver, bounty, patrol, rescue...)"],
	["Empire", "whose mission it is"],
	["Reward", "the drachmae it pays"],
	["Progress", "how far along it is, as text"],
	["Active", "true when it's one of yours"],
	["CanTurnIn", "true when it's done and you're where it's handed in"],
	["Record", "the mission's own record (a dictionary)"],
	["Accept()", "taken (true when it could be)"],
	["Abandon()", "dropped"],
	["TurnIn()", "handed in for its reward (when CanTurnIn)"],
]

var Record: Dictionary = {}

func _wrap(m: Variant) -> void:
	Record = m if m is Dictionary else {}

func _ms() -> Node:
	return CosmosGame.missions

var Title: String:
	get: return str(Record.get("title", Record.get("name", "")))
var Description: String:
	get: return str(Record.get("desc", ""))
var Kind: String:
	get: return str(Record.get("type", ""))
var Empire: String:
	get: return str(Record.get("empire", ""))
var Reward: int:
	get: return int(Record.get("reward", 0))
var Progress: String:
	get: return str(_ms().progress_text(Record)) if _ms() else ""
var Active: bool:
	get: return _ms() != null and (_ms().active as Array).has(Record)
var CanTurnIn: bool:
	get: return _ms() != null and Active and bool(_ms().can_turn_in(Record, load(A).make("missions").DockedAt))

func Accept() -> bool:
	return bool(load(A).main(func(): return _ms() != null and not Active and bool(_ms().accept(Record))))

func Abandon() -> void:
	load(A).main(func(): if _ms() and Active: _ms().abandon(Record))

func TurnIn() -> bool:
	return bool(load(A).main(func():
		if not CanTurnIn: return false
		_ms().turn_in(Record)
		return true))

func _to_string() -> String:
	return "TMission('%s', %s, %d drachmae%s)" % [Title, Kind, Reward, ", active" if Active else ""]
