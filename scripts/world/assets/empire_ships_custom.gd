extends RefCounted
## Empire ships custom: a copy of the game's Empire ships (res://scripts/world/models/empire_hulls.gd) - its code is the kit beside
## this (res://scripts/world/assets/empire_ships_custom_kit.gd), yours to change; this builds it as Morpheas previews the original.

const KIT := preload("res://scripts/world/assets/empire_ships_custom_kit.gd")
const FROM := "ship"
const PARAMS := {
"design": ["1", ["1", "2"]],
"empire": ["minoa", ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates", ""]],
"pose": ["flying", ["flying", "landed"]],
"size": ["fighter", ["small", "big", "fighter", "patrol", "shuttle", "trader", "freighter", "hauler"]]
}


static func build(seed: int, params: Dictionary) -> Dictionary:
	return MorpheasAdapters.run(FROM, KIT, {"seed": seed, "emp": str(params.get("empire", "")), "params": params})
