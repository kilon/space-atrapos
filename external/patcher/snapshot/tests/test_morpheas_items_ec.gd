extends TestCase
## The items' and weapons' Morpheas entries open as ECurve models (quad cages grouped by part), so Object / Edit mode
## work on them: the armour, the arms (WeaponLook), the carried gear (the characters' weapon makers).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const IDS := ["armour_aegis_field", "armour_bronze_helmet", "armour_bronze_vambraces", "armour_buckler_field", "armour_crested_helmet",
	"armour_plated_vambraces", "armour_visor_helmet", "arm_bolt_pistol", "arm_dory_spear", "arm_labrys", "arm_lightning_spear",
	"arm_marksman_rifle", "arm_plasma_pistol", "arm_storm_labrys", "weapon_fishing_rod", "weapon_minoan_axe", "weapon_minoan_bow",
	"weapon_minoan_quiver", "weapon_minoan_rifle", "weapon_minotaur_labrys", "weapon_pirate_rifle", "weapon_rifle"]



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func test_every_item_is_a_model() -> void:
	for id: String in IDS:
		var a := MorpheasAdapters.find(MorpheasAdapters.all_builtin(), id)
		check(not a.is_empty(), "%s: an entry" % id)
		if a.is_empty():
			continue
		var p := MorpheasAdapters.defaults(a)
		var r: Dictionary = (a["build"] as Callable).call(load(str(a["source"])), {"emp": "", "seed": 1, "params": p})
		check(r.get("model") is Dictionary, "%s: opens as an ECurve model" % id)
		if r.get("node") is Node:
			(r["node"] as Node).free()
		var m: Dictionary = r.get("model", {}) if r.get("model") is Dictionary else {}
		var n := 0
		var faces := 0
		var bad: Array = []
		for L: Dictionary in m.get("layers", []):
			for o: Dictionary in L["objects"]:
				n += 1
				faces += ECO.face_count(o)
				var err := ECO.validate(o)
				if err != "" and bad.size() < 3:
					bad.append("%s: %s" % [o["id"], err])
				if int(o.get("state", 0)) != ECO.NEUTRAL:
					bad.append("%s: not neutral" % o["id"])
		check(n > 0 and bad.is_empty(), "%s: %d objects, all valid neutral quad cages (%s)" % [id, n, str(bad)])
		print("  %s: %d layers, %d objects, %d faces" % [id, (m.get("layers", []) as Array).size(), n, faces])
