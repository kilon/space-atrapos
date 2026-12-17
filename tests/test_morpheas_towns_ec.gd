extends TestCase
## The Towns family's Morpheas entries open as ECurve models (quad cages), so Object / Edit mode work on them: farmland (every
## part and crop), farm warehouses, harbour, landing field, temple statue, town lamps, building pieces.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _model(id: String, over := {}, emp := "minoa") -> Dictionary:
	var a := MorpheasAdapters.find(MorpheasAdapters.all_builtin(), id)
	check(not a.is_empty(), "%s: an entry" % id)
	if a.is_empty():
		return {}
	var p := MorpheasAdapters.defaults(a)
	p.merge(over, true)
	var r: Dictionary = (a["build"] as Callable).call(load(str(a["source"])), {"emp": emp, "seed": 1, "params": p})
	check(r.get("model") is Dictionary, "%s %s: opens as an ECurve model (not plain parts)" % [id, str(over)])
	return r.get("model", {}) if r.get("model") is Dictionary else {}


func _quad_cages(m: Dictionary, tag: String) -> void:
	var n := 0
	var pts := 0
	var bad: Array = []
	for L: Dictionary in m.get("layers", []):
		for o: Dictionary in L["objects"]:
			n += 1
			pts += ECO.face_count(o)
			var err := ECO.validate(o)
			if err != "" and bad.size() < 3:
				bad.append("%s: %s" % [o["id"], err])
			if int(o.get("state", 0)) != ECO.NEUTRAL:
				bad.append("%s: not neutral" % o["id"])
	check(n > 0 and bad.is_empty(), "%s: %d objects, all valid neutral quad cages (%s)" % [tag, n, str(bad)])
	print("  %s: %d objects, %d faces" % [tag, n, pts])


func test_every_towns_entry_is_a_model() -> void:
	var cases := [["farmland", {"part": "field", "crop": "wheat"}], ["farmland", {"part": "field", "crop": "vines"}],
		["farmland", {"part": "field", "crop": "olives"}], ["farmland", {"part": "field", "crop": "greens"}],
		["farmland", {"part": "field", "crop": "fallow"}], ["farmland", {"part": "field", "crop": "barley"}],
		["farmland", {"part": "field", "crop": "stubble"}], ["farmland", {"part": "farmhouse"}],
		["farmland", {"part": "market"}], ["farmland", {"part": "olive"}],
		["farm_warehouses", {"kind": "warehouse"}], ["farm_warehouses", {"kind": "depot"}], ["harbour", {"kind": "harbour"}],
		["harbour", {"kind": "jetty"}], ["landing_field", {}], ["temple_statue", {}], ["town_lamps", {}], ["build_kit", {}]]
	for c: Array in cases:
		var m := _model(str(c[0]), c[1])
		if not m.is_empty():
			_quad_cages(m, "%s %s" % [c[0], str(c[1])])
