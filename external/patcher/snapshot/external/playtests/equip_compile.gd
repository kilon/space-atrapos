extends SceneTree
func _initialize() -> void:
	for p in ["res://scripts/sim/gear.gd", "res://scripts/world/looks/equipment_look.gd", "res://scripts/world/models/equip_rig.gd",
			"res://scripts/world/models/equip_node.gd", "res://scripts/world/player/cosmos_walker.gd", "res://scripts/world/space/cosmos.gd",
			"res://scripts/world/life/cosmos_npc.gd", "res://scripts/ui/loadout_panel.gd", "res://scripts/ui/model_view.gd",
			"res://scripts/world/models/cosmos_models.gd", "res://scripts/ui/toolbar_use.gd", "res://scripts/ui/outfit_compare.gd",
			"res://scripts/ui/station_menu.gd", "res://scripts/world/life/cosmos_traveller.gd", "res://scripts/world/life/cosmos_loot.gd",
			"res://scripts/editor/morpheas/morpheas_adapters_world.gd", "res://scripts/world/models/cosmos_warm.gd"]:
		var s = load(p)
		print(p, " ", "ok" if s != null and s.can_instantiate() else "FAIL")
	var look = load("res://scripts/world/looks/equipment_look.gd")
	var t := Time.get_ticks_usec()
	for k in ["bronze_helmet", "crested_helmet", "visor_helmet", "bronze_vambraces", "plated_vambraces", "buckler_field", "aegis_field", "bolt_pistol", "plasma_pistol", "marksman_rifle", "labrys", "storm_labrys", "dory_spear", "lightning_spear"]:
		var t0 := Time.get_ticks_usec()
		var d: Dictionary = look.build(0, {"item": k})
		var nv := 0
		for p in d["parts"]:
			nv += (p["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		print(k, " parts ", d["parts"].size(), " verts ", nv, " tris ", d["parts"].reduce(func(a, p): return a + (p["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, 0), " us ", Time.get_ticks_usec() - t0)
	quit()
