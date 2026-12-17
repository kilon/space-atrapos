extends TestCase
## The Ships family's Morpheas entries open as ECurve models (quad cages), so Object / Edit mode work on them: empire ships
## (every empire and size), your ship, sea and hover ships, the wreck, the empire kit, the megaship.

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
	check(r.get("model") is Dictionary, "%s %s %s: opens as an ECurve model (not plain parts)" % [id, emp, str(over)])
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


func test_empire_ships() -> void:
	for emp in ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates"]:
		for sz in ["small", "big"]:
			for d in ["1", "2"]:
				var m := _model("ship", {"size": sz, "design": d}, emp)
				if not m.is_empty():
					_quad_cages(m, "ship %s %s %s" % [emp, sz, d])


func test_other_ships() -> void:
	_quad_cages(_model("minoan_ship"), "minoan_ship")
	for k in ["merchant", "ferry", "fisher"]:
		_quad_cages(_model("sea_ships", {"kind": k}), "sea_ships " + k)
		_quad_cages(_model("hover_ships", {"kind": k}), "hover_ships " + k)
		_quad_cages(_model("wreck", {"kind": k}), "wreck " + k)
	_quad_cages(_model("sea_ships", {"sail": "furled"}), "sea_ships furled")
	_quad_cages(_model("wreck", {"rich": true}), "wreck rich")
	for k in ["hull", "station", "inside"]:
		_quad_cages(_model("empire_kit", {"kind": k}), "empire_kit " + k)
	_quad_cages(_model("megaship", {}, "athens"), "megaship")
