extends TestCase
## S9: the families' assets open in Morpheas as their own spline cages (a model, not the generator's plain parts):
## morpheas_adapters.gd model_result / the town's and the monsters' conversions - and with the Engine meta
## "morpheas_auto_cage" off they give the plain parts as before.

const ECM := preload("res://scripts/world/ecurve/ec_model.gd")



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _raw(id: String, params := {}) -> Dictionary:
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), id)
	var p := MorpheasAdapters.defaults(a)
	p.merge(params, true)
	var c := {"seed": 7, "emp": str((a["empires"] as Array)[0]) if not (a["empires"] as Array).is_empty() else "", "params": p}
	var r: Variant = (a["build"] as Callable).call(load(str(a["source"])), c)
	return r if r is Dictionary else {}


func _points(m: Dictionary) -> int:
	var n := 0
	for o: Dictionary in ECM.objects(m):
		n += (o["p"] as PackedVector3Array).size()
	return n


func test_looks_open_as_cages() -> void:
	Engine.set_meta("morpheas_auto_cage", true)
	for id in ["loot", "container", "river_barges", "farm_vehicles", "veins", "monster", "town"]:
		var r: Dictionary = _raw(id, {"kind": "village"} if id == "town" else {})
		var ok: bool = r.get("model") is Dictionary and str((r["model"] as Dictionary).get("format", "")) == "ecm"
		check(ok, "%s: opens as an ECurve model (%s)" % [id, str(r.keys())])
		if ok:
			check(ECM.objects(r["model"]).size() > 0 and _points(r["model"]) > 0, "%s: ECurve objects (%d points)" % [id, _points(r["model"])])
			check(not r.has("surfaces"), "%s: no plain parts beside them" % id)
	Engine.set_meta("morpheas_auto_cage", false)


func test_plain_parts_when_asked() -> void:
	Engine.set_meta("morpheas_auto_cage", false)
	for id in ["container", "river_barges", "monster"]:   # (not the loot: its items are ECurve looks always - 0112)
		var r: Dictionary = _raw(id)
		check(r.has("surfaces") and not r.has("model"), "%s: the generator's parts" % id)
