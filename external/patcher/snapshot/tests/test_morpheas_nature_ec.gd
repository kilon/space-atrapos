extends TestCase
## The Nature family's Morpheas entries open as ECurve models (quad cages), so Object / Edit mode work on them: every plant
## species (and its levels of detail), asteroids, ring ice, mineral deposits, sea life.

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


func _quad_cages(m: Dictionary, tag: String, max_objects := 400) -> void:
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


func test_every_plant_is_a_model() -> void:
	for dname: String in CosmosFlora.KIND_OF:
		var m := _model("flora", {"design": dname})
		if not m.is_empty():
			_quad_cages(m, "flora %s" % dname)


func test_plant_levels_are_a_model() -> void:
	for dname in ["oak", "olive", "pine", "cypress"]:
		if not CosmosFlora.KIND_OF.has(dname):
			continue
		var m := _model("flora_lods", {"design": dname})
		if not m.is_empty():
			_quad_cages(m, "flora_lods %s" % dname, 800)


func test_rocks_ice_deposits_sea() -> void:
	for kind in ["iron", "titanium", "platinum"]:
		_quad_cages(_model("rock", {"kind": kind}), "rock " + kind)
	_quad_cages(_model("ring_ice"), "ring_ice")
	var a := MorpheasAdapters.find(MorpheasAdapters.all_builtin(), "deposits")
	for mineral in CosmosDeposits.LOOK.keys():
		_quad_cages(_model("deposits", {"mineral": mineral}), "deposits " + str(mineral))
	for kind in ["all", "kelp", "coral_branch", "fish", "ray", "eel", "jelly", "rock", "urchin", "sponge"]:
		_quad_cages(_model("sea_life", {"kind": kind}), "sea_life " + kind)
