extends TestCase
## Arms and armour (2026-12-07): the new weapons (pistols, a marksman's rifle, labryses, spears), the helmet, forearm and
## energy-shield slots, the armour sets and their bonus, the people's kits (Gear.npc_kit) and what their armour takes
## off a hit (EquipNode.absorb), and the pieces made on the bones they're worn on (EquipmentLook, EquipRig).

const LOOK := preload("res://scripts/world/looks/equipment_look.gd")
const RIG := preload("res://scripts/world/models/equip_rig.gd")
const NODE := preload("res://scripts/world/models/equip_node.gd")

const WEAPONS := ["bolt_pistol", "plasma_pistol", "marksman_rifle", "labrys", "storm_labrys", "dory_spear", "lightning_spear"]
const PIECES := {"helmet": ["bronze_helmet", "crested_helmet", "visor_helmet"], "shield": ["buckler_field", "aegis_field"],
	"arms": ["bronze_vambraces", "plated_vambraces"]}


func test_items_and_slots() -> void:
	for s in ["helmet", "arms", "shield", "armour", "weapon"]:
		check(s in Gear.LOADOUT, "%s: a loadout slot" % s)
	for k in WEAPONS:
		check(Gear.FOOT.has(k), "%s: a weapon" % k)
		var id := Gear.item_id(k, 1)
		check(Gear.fits(id, "weapon"), "%s fits the weapon slot" % k)
		check(Gear.price(id) > 0, "%s has a price (sold in the outfitters')" % k)
		check(LOOK.has_look(k), "%s has a look" % k)
	for k in ["labrys", "storm_labrys", "dory_spear", "lightning_spear"]:
		var st := Gear.weapon_stats(Gear.item_id(k, 0))
		check(st["melee"] and st["reach"] > 1.5 and st["clip"] != "", "%s: swung or thrust, with reach and a clip (%s)" % [k, st])
	check(Gear.weapon_stats(Gear.item_id("dory_spear", 0))["reach"] > Gear.weapon_stats(Gear.item_id("labrys", 0))["reach"], "a spear reaches further than an axe")
	check(Gear.weapon_stats(Gear.item_id("labrys", 0))["damage"] > Gear.weapon_stats(Gear.item_id("dory_spear", 0))["damage"], "an axe hits harder than a spear")
	check(Gear.weapon_stats(Gear.item_id("labrys", 0))["arc"] > Gear.weapon_stats(Gear.item_id("dory_spear", 0))["arc"], "an axe sweeps wider")
	check(Gear.weapon_stats(Gear.item_id("bolt_pistol", 0))["interval"] < Gear.weapon_stats(Gear.item_id("laser_rifle", 0))["interval"], "a pistol fires faster than the rifle")
	check(Gear.weapon_stats(Gear.item_id("bolt_pistol", 0))["range"] < Gear.weapon_stats(Gear.item_id("laser_rifle", 0))["range"], "a pistol reaches less far")
	for slot in PIECES:
		for k in PIECES[slot]:
			var id := Gear.item_id(k, 2)
			check(Gear.fits(id, slot), "%s fits the %s slot" % [k, slot])
			check(not Gear.fits(id, "weapon"), "%s isn't a weapon" % k)
			check(not Gear.effects(id).is_empty(), "%s does something" % k)
			check(LOOK.has_look(k), "%s has a look" % k)
	check(Gear.effects(Gear.item_id("aegis_field", 0)).get("shield_capacity", 0.0) > Gear.effects(Gear.item_id("buckler_field", 0)).get("shield_capacity", 0.0), "the aegis holds more than the buckler")


func test_sets_and_their_bonus() -> void:
	for set_id in ["hoplite", "myrmidon", "argonaut"]:
		check(Gear.ARMOUR_SETS.has(set_id) and Gear.SET_BONUS.has(set_id), "%s: a set with a bonus" % set_id)
		var lo := {}
		for k in Gear.ARMOUR_SETS[set_id]:
			check(Gear.FOOT.has(k), "%s's %s exists" % [set_id, k])
			var id := Gear.item_id(str(k), 0)
			lo[Gear.slot_for(lo, id)] = id
		check(set_id in Gear.sets_worn(lo), "%s worn whole (%s)" % [set_id, lo])
		var whole := Gear.loadout_effects(lo)
		var part := lo.duplicate()
		part.erase(part.keys()[0])
		check(not set_id in Gear.sets_worn(part), "%s not worn with a piece off" % set_id)
		var k0: String = Gear.SET_BONUS[set_id].keys()[0]
		check(float(whole.get(k0, 0.0)) > float(Gear.loadout_effects(part).get(k0, 0.0)), "%s's bonus counts (%s)" % [set_id, k0])


func test_old_loadouts_load() -> void:
	var pd: Node = load("res://scripts/sim/player_data.gd").new()
	pd.load_save_data({"loadout": {"weapon": "gear:laser_rifle:0", "armour": "gear:bronze_plating:1"}})
	check_eq(str(pd.loadout.get("weapon", "")), "gear:laser_rifle:0", "an old save's rifle kept")
	check_eq(str(pd.loadout.get("helmet", "")), "", "no helmet in an old save")
	pd.load_save_data({"loadout": {"helmet": Gear.item_id("crested_helmet", 1), "shield": Gear.item_id("aegis_field", 0), "arms": Gear.item_id("labrys", 0)}})
	check_eq(str(pd.loadout.get("helmet", "")), Gear.item_id("crested_helmet", 1), "a helmet saved and loaded")
	check_eq(str(pd.loadout.get("arms", "")), "", "a labrys never on the forearms")
	pd.free()


func test_people_armed_and_armoured() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spartan := Gear.npc_kit("spartan", rng)
	check(Gear.kind_of(spartan["weapon"]) in ["dory_spear", "lightning_spear"], "a Spartan with a spear (%s)" % spartan)
	check((spartan["armour"] as Array).any(func(a): return Gear.kind_of(a) == "crested_helmet"), "a Spartan in a crested helmet")
	var guard := Gear.npc_kit("guard", rng)
	check(Gear.kind_of(guard["weapon"]) in ["labrys", "storm_labrys"], "a palace guard with a labrys (%s)" % guard)
	for i in 8:
		var p := Gear.npc_kit("pirate", rng)
		check(not Gear.is_melee(p["weapon"]), "a pirate with a gun (its camp's fights are ranged: %s)" % p)
	check(Gear.npc_kit("courier_bot", rng)["weapon"] == "", "no kit for an unknown model")
	var a := Gear.npc_armour([Gear.item_id("crested_helmet", 2), Gear.item_id("aegis_field", 2)])
	check(a["soak"] > 0.0 and a["soak"] <= 0.6 and a["shield"] > 0.0 and a["max_hp"] > 0.0, "armour soaks, shields and adds health (%s)" % a)
	# What it takes off a hit: the shield first, then the soak.
	var n := Node.new()
	n.set_meta("armour_soak", 0.25)
	n.set_meta("es_max", 10.0)
	check_eq(NODE.absorb(n, 30.0), 15.0, "10 off by the shield, a quarter of the rest by the armour")
	check(NODE.charge_of(n) < 0.5, "the shield spent")
	check_eq(NODE.absorb(n, 8.0), 6.0, "spent: the armour alone")
	n.free()
	# A town's fighter armed, armoured and labelled with its weapon.
	var npc: CosmosNpc = load("res://scripts/world/life/cosmos_npc.gd").new()
	npc.model_id = "spartan"
	npc.weapon = "rifle"
	npc.arm()
	check(npc.has_meta("kit") and npc.weapon == "axe", "armed with a spear: it fights up close (%s)" % npc.weapon)
	check(npc.max_hp > 80.0 and npc.has_meta("armour_soak"), "its armour counts (%s hp)" % npc.max_hp)
	check(npc.weapon_name().contains("spear"), "named by its weapon (%s)" % npc.weapon_name())
	var hp0 := npc.hp
	npc.set_meta("es_max", 0.0)
	npc.hurt(20.0, Vector3.ZERO)
	check(hp0 - npc.hp < 20.0, "its armour took some of a hit (%s)" % (hp0 - npc.hp))
	npc.free()


func test_pieces_built_on_their_bones() -> void:
	for k in WEAPONS + PIECES["helmet"] + PIECES["arms"] + PIECES["shield"]:
		var d: Dictionary = LOOK.build(0, {"item": k})
		check(not (d["parts"] as Array).is_empty(), "%s: parts" % k)
		for p: Dictionary in d["parts"]:
			check(str(p["bone"]) in ["head", "fore.L", "fore.R", "gun"], "%s on a bone (%s)" % [k, p["bone"]])
			var vs: PackedVector3Array = p["arrays"][Mesh.ARRAY_VERTEX]
			check(vs.size() > 0 and (p["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() % 3 == 0, "%s: triangles" % k)
	check(LOOK.build(0, {"item": "labrys"})["span"][1] > 0.5, "a labrys long enough to swing")
	if not Stage3D.has_model("player"):
		return
	var model: Node3D = Stage3D._scene("player").instantiate()
	CosmosModels.apply(model, "player", [], ["gear:rifle"])
	var eq: Node = RIG.dress(model, "player", [Gear.item_id("dory_spear", 0), Gear.item_id("crested_helmet", 0), Gear.item_id("bronze_vambraces", 0), Gear.item_id("aegis_field", 0)])
	check(eq != null and eq.get("weapon") == "dory_spear" and eq.get("melee"), "the spear on the gun's bone, a melee weapon")
	var mi: MeshInstance3D = model.find_child("Equipment", true, false)
	check(mi != null and mi.mesh != null and mi.skin != null, "the pieces merged into one skinned mesh")
	if mi and mi.skin:
		var names := []
		for i in mi.skin.get_bind_count():
			names.append(str(mi.skin.get_bind_name(i)))
		for b in ["head", "fore.L", "fore.R", "gun"]:
			check(b in names, "bound to %s (%s)" % [b, names])
	check(model.find_child("EquipField", true, false) != null, "the energy shield's field drawn")
	RIG.undress(model)
	check(model.find_child("Equipment", true, false) == null, "undressed: the pieces gone")
	model.free()
