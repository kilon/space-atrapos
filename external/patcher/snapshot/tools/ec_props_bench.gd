extends SceneTree
## (Track D4) Build times of the props, old vs ECurve cages (props_ec.gd): each warmed, then the median of 5 runs.
##   godot --headless --path . -s tools/ec_props_bench.gd

const CASES := [
	["res://scripts/world/looks/hover_barge_look.gd", {}], ["res://scripts/world/looks/hover_barge_look.gd", {"part": "stop"}],
	["res://scripts/world/looks/farm_hover_look.gd", {"kind": "tiller"}], ["res://scripts/world/looks/farm_hover_look.gd", {"kind": "harvester"}],
	["res://scripts/world/looks/loader_look.gd", {}], ["res://scripts/world/looks/cargo_arm_look.gd", {}],
	["res://scripts/world/looks/container_look.gd", {}], ["res://scripts/world/looks/equipment_look.gd", {"item": "crested_helmet"}],
	["res://scripts/world/looks/equipment_look.gd", {"item": "plated_vambraces"}], ["res://scripts/world/looks/equipment_look.gd", {"item": "aegis_field"}],
	["res://scripts/world/looks/weapon_look.gd", {"item": "marksman_rifle"}], ["res://scripts/world/looks/weapon_look.gd", {"item": "labrys"}],
	["res://scripts/world/looks/loot_look.gd", {}], ["res://scripts/world/assets/waystone.gd", {}], ["crate", {}]]


func _one(c: Array, seed: int) -> int:
	var t0 := Time.get_ticks_usec()
	var p: Dictionary = (c[1] as Dictionary).duplicate()
	match str(c[0]):
		"crate":
			var m: EmpireKit.Mesher = load("res://scripts/world/models/props_ec.gd").mesher()
			EmpireKit.crate(m, Vector3.ZERO, Vector3(1.2, 0.88, 1.3), true)
			m.arrays()
		"res://scripts/world/assets/waystone.gd":
			CustomAssets.make(load(c[0]), seed, p)
		"res://scripts/world/looks/container_look.gd":
			load(c[0]).call("_mesher", seed % 3).arrays()
		"res://scripts/world/looks/cargo_arm_look.gd":
			p["h"] = 2.2 + seed * 0.01   # (past its cache)
			load(c[0]).call("build", seed, p)
		_:
			load(c[0]).call("build", seed, p)
	return Time.get_ticks_usec() - t0


func _init() -> void:
	var PEC: GDScript = load("res://scripts/world/models/props_ec.gd")
	var rows: Array = []
	var seed := 1
	for c: Array in CASES:
		var med := [0.0, 0.0]
		for on in [false, true]:
			PEC.call("set_ec", on)
			_one(c, seed)
			seed += 1
			var ts: Array = []
			for k in 5:
				ts.append(_one(c, seed))
				seed += 1
			ts.sort()
			med[int(on)] = ts[2] / 1000.0
		PEC.call("set_ec", false)
		var nm := str(c[0]).get_file().get_basename() + ("" if (c[1] as Dictionary).is_empty() else " " + str((c[1] as Dictionary).values()[0]))
		rows.append("%-34s %7.1f ms %7.1f ms  x%.1f" % [nm, med[0], med[1], med[1] / maxf(med[0], 0.001)])
	print("asset                               old       cages")
	for r in rows:
		print(r)
	quit()
