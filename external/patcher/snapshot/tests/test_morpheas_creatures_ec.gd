extends TestCase
## The creatures' Morpheas entries open as ECurve models (quad cages, bones and weights kept per object where the kit
## records them), so Object / Edit mode work on them: the animals' kit and every species, the fox, mushroom mammoth,
## aeromanta, dragonfly, fish, kraken, sky whales, Arachne.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _model(id: String, over := {}) -> Dictionary:
	var a := MorpheasAdapters.find(MorpheasAdapters.all_builtin(), id)
	check(not a.is_empty(), "%s: an entry" % id)
	if a.is_empty():
		return {}
	var p := MorpheasAdapters.defaults(a)
	p.merge(over, true)
	var r: Dictionary = (a["build"] as Callable).call(load(str(a["source"])), {"emp": "", "seed": 1, "params": p})
	check(r.get("model") is Dictionary, "%s %s: opens as an ECurve model (not plain parts)" % [id, str(over)])
	if r.get("node") is Node:
		(r["node"] as Node).free()
	return r.get("model", {}) if r.get("model") is Dictionary else {}


func _quad_cages(m: Dictionary, tag: String, max_objects := 600) -> void:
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
	check(n > 0 and bad.is_empty(), "%s: %d objects, all valid neutral quad cages (%s)" % [tag, n, str(bad)])
	check(n <= max_objects, "%s: a sane object count (%d)" % [tag, n])
	print("  %s: %d layers, %d objects, %d faces" % [tag, (m.get("layers", []) as Array).size(), n, faces])


func test_kit_species() -> void:
	for sp: String in CosmosFauna.SPECIES:
		if (CosmosFauna.SPECIES[sp][11] as Dictionary).has("model"):
			continue
		_quad_cages(_model("creature", {"species": sp}), "creature " + sp)


func test_fauna_every_species() -> void:
	for sp: String in CosmosFauna.SPECIES:
		_quad_cages(_model("fauna", {"species": sp}), "fauna " + sp)


func test_models_of_their_own() -> void:
	for id in ["fox", "mammoth", "aeromanta", "dragonfly"]:
		var m := _model(id)
		_quad_cages(m, id)
		if id == "fox" or id == "mammoth":
			var rigged := 0
			for L: Dictionary in m.get("layers", []):
				for o: Dictionary in L["objects"]:
					if o.get("wb") != null:
						rigged += 1
			check(rigged > 0, "%s: its cage objects keep their bone weights (%d)" % [id, rigged])


func test_water_and_sky_and_web() -> void:
	for sp: String in load("res://scripts/sim/fish.gd").SPECIES:
		_quad_cages(_model("fish", {"species": sp}), "fish " + sp)
	_quad_cages(_model("kraken"), "kraken")
	for sp in ["Cloud leviathan", "Lantern whale", "Veil drifter"]:
		_quad_cages(_model("sky_whale", {"species": sp}), "sky_whale " + sp)
	for f in ["0", "2"]:
		_quad_cages(_model("arachne", {"frame": f}), "arachne " + f)
