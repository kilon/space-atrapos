extends TestCase
## The Stations family's Morpheas entries open as ECurve models (quad cages), so Object / Edit mode work on them: stations
## (every empire), floating bases, the palace station, the loader, the warehouse, the port, the ships' insides, the dungeon.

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
	if r.get("node") is Node:
		(r["node"] as Node).free()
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


func test_stations() -> void:
	for emp in ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates"]:
		_quad_cages(_model("station", {}, emp), "station " + emp)
		_quad_cages(_model("gas_base", {}, emp), "gas_base " + emp)


func test_port_pieces() -> void:
	_quad_cages(_model("palace_station"), "palace_station")
	_quad_cages(_model("loader"), "loader")
	_quad_cages(_model("loader", {"container": false, "clamps": 0.0, "lift": 3.0}), "loader bare")
	_quad_cages(_model("warehouse"), "warehouse")
	_quad_cages(_model("warehouse", {"doors": 1.0, "stock": 1.0}), "warehouse full")
	for emp in ["athens", "sparta", "minoa"]:
		_quad_cages(_model("hangar", {}, emp), "hangar " + emp)


func test_insides() -> void:
	_quad_cages(_model("ship_interior"), "ship_interior")
	for h in ["fighter", "shuttle", "trader", "hauler"]:
		_quad_cages(_model("trader_interior", {"hull": h}, "athens"), "trader_interior " + h)
	_quad_cages(_model("dungeon"), "dungeon")
	_quad_cages(_model("dungeon", {"style": "cave"}), "dungeon cave")
