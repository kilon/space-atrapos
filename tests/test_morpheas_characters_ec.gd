extends TestCase
## Every character's Morpheas entry opens as an ECurve model: quad cages, per-object bone weights and bone names kept.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func test_every_character_is_a_model() -> void:
	var n := 0
	for a: Dictionary in MorpheasAdapters.all_builtin():
		if not str(a["id"]).begins_with("char_"):
			continue
		n += 1
		var id := str(a["id"])
		var r: Dictionary = (a["build"] as Callable).call(load(str(a["source"])), {"emp": "", "seed": 1, "params": MorpheasAdapters.defaults(a)})
		check(r.get("model") is Dictionary, "%s: opens as an ECurve model" % id)
		if r.get("node") is Node:
			(r["node"] as Node).free()
		if not r.get("model") is Dictionary:
			continue
		var m: Dictionary = r["model"]
		var objs := 0
		var faces := 0
		var rigged := 0
		var bad: Array = []
		for L: Dictionary in m.get("layers", []):
			for o: Dictionary in L["objects"]:
				objs += 1
				faces += ECO.face_count(o)
				if o.get("wb") != null or str(o.get("bone", "")) != "":
					rigged += 1
				var err := ECO.validate(o)
				if err != "" and bad.size() < 3:
					bad.append("%s: %s" % [o["id"], err])
				if int(o.get("state", 0)) != ECO.NEUTRAL:
					bad.append("%s: not neutral" % o["id"])
		check(objs > 0 and bad.is_empty(), "%s: valid neutral quad cages (%s)" % [id, str(bad)])
		check(rigged > 0, "%s: objects keep bone weights or a bone name (%d of %d)" % [id, rigged, objs])
		check(rigged == objs, "%s: every object bound (%d of %d)" % [id, rigged, objs])
		print("  %s: %d layers, %d objects, %d faces, %d rigged" % [id, (m["layers"] as Array).size(), objs, faces, rigged])
	check(n == 13, "13 character entries (%d)" % n)
