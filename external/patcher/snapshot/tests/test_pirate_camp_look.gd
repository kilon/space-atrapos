extends TestCase
## The pirate camps' props (scripts/world/looks/pirate_camp_look.gd): every kind and variant builds as a valid model of ECurve
## objects (quads only), is meshed into one opaque surface of sane size and triangle count, is deterministic by seed, and its
## materials all exist (pirate.* in the table).

const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const LOOK := "res://scripts/world/looks/pirate_camp_look.gd"
const TRI_MAX := {"tent": 7000, "shack": 24000, "crate": 4500, "barrels": 8000, "rock": 4500, "mast": 65000, "fire": 8000, "rack": 5600,
	"lean_to": 9500, "loot": 6000, "stakes": 5000, "gatepost": 5000, "gate": 5000, "lamp_post": 3000, "barrier": 6000, "generator": 5000,
	"cable": 5000}


func test_every_kind_builds() -> void:
	var look: Script = load(LOOK)
	var MESHER: Script = load("res://scripts/world/ecurve/ec_mesher.gd")
	var MAT: Script = load("res://scripts/world/ecurve/ec_materials.gd")
	for kind: String in look.KINDS:
		for v in int(look.VARIANTS[kind]):
			var tag := "%s/%d" % [kind, v]
			var out: Dictionary = look.build(3 + v, {"kind": kind, "variant": v})
			var m: Dictionary = out["model"]
			check_eq(ECM.validate(m), "", "%s: model valid" % tag)
			var objs: Array = ECM.objects(m)
			check(objs.size() >= 2, "%s: made of several ECurve objects (%d)" % [tag, objs.size()])
			for o: Dictionary in objs:
				check_eq((o["f"] as PackedInt32Array).size() % 4, 0, "%s/%s: quads only" % [tag, o["id"]])
				check_eq(int(o["state"]), ECO.NEUTRAL, "%s/%s: neutral" % [tag, o["id"]])
				for mid in PackedStringArray(o["mats"]):
					check(mid.begins_with("pirate.") or mid.begins_with("empire."), "%s: material %s known" % [tag, mid])
			var sz: Vector3 = out["size"]
			check(sz.x > 0.5 and sz.y > (0.4 if kind == "cable" else 0.5) and sz.x < 60.0 and sz.y < 30.0, "%s: sane size %s" % [tag, sz])
			var mm: Dictionary = MESHER.mesh_model(m, {"threads": false})
			var surf: Array = mm["merged"]["surfaces"]
			check_eq(surf.size(), 1, "%s: one opaque surface" % tag)
			if surf.size() > 0:
				var tris: int = (surf[0]["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				check_lt(tris, int(TRI_MAX[kind]), "%s: %d triangles under budget" % [tag, tris])
				check_lt(250, tris, "%s: detailed (%d triangles)" % [tag, tris])
				_dump("%s tris=%d objs=%d size=%s" % [tag, tris, objs.size(), sz])
				var bb := AABB()
				var vs: PackedVector3Array = surf[0]["arrays"][Mesh.ARRAY_VERTEX]
				for i in vs.size():
					bb = bb.expand(vs[i]) if i > 0 else AABB(vs[i], Vector3.ZERO)
				var sols: Array = out.get("solids", [])
				if kind in ["mast", "shack", "lean_to"]:
					check(sols.size() > 10, "%s: has its own collision boxes (%d)" % [tag, sols.size()])
				var gb := bb.grow(0.05)
				for sb: Array in sols:
					var c: Vector2 = sb[0]
					var hf: Vector2 = sb[1]
					check(gb.has_point(Vector3(c.x - hf.x, float(sb[2]) + 0.01, c.y - hf.y)) and gb.has_point(Vector3(c.x + hf.x, float(sb[3]) - 0.01, c.y + hf.y)),
						"%s: a solid box lies inside the drawn piece %s" % [tag, sb])
				var deep: float = float(load(LOOK).FOOT_DEEP) if kind in ["stakes", "gatepost"] else 0.0   # (the palisade's footings: sunk into the ground)
				check(bb.position.y > -0.9 - deep and bb.position.y < 0.2, "%s: stands on the ground (y0 %.2f)" % [tag, bb.position.y])
	check(MAT.number_of("pirate.wood") < 4096, "pirate.* ids are in the game's table")


func test_deterministic() -> void:
	var look: Script = load(LOOK)
	for kind: String in ["tent", "shack", "crate", "fire", "stakes"]:
		var a: Dictionary = look.build(11, {"kind": kind})
		var b: Dictionary = look.build(11, {"kind": kind})
		check_eq(var_to_bytes(a["model"]).hex_encode(), var_to_bytes(b["model"]).hex_encode(), "%s: same seed, same model" % kind)
	var t1: Dictionary = look.build(1, {"kind": "tent", "variant": 0})
	var t2: Dictionary = look.build(1, {"kind": "tent", "variant": 1})
	check(var_to_bytes(t1["model"]) != var_to_bytes(t2["model"]), "tent variants differ")


func test_signature_and_variants() -> void:
	var look: Script = load(LOOK)
	check(str(look.signature()).begins_with("%d:" % look.VERSION), "the signature carries the version")
	for kind: String in look.KINDS:
		var v: int = look.variant_of(kind, Vector3(12.3, 0, -4.5))
		check(v >= 0 and v < int(look.VARIANTS[kind]), "%s: variant in range" % kind)
	check_eq(look.variant_of("tent", Vector3(1, 0, 2)), look.variant_of("tent", Vector3(1, 0, 2)), "a variant is stable by place")


func _dump(line: String) -> void:
	var path := OS.get_environment("PC_DUMP")
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	f.seek_end()
	f.store_line(line)


## The awnings are solid (the user walked through one on a slope): a stair of thin boxes down each, wide as the cloth.
func test_awnings_are_solid() -> void:
	var look: GDScript = load("res://scripts/world/looks/pirate_camp_look.gd")
	var out: Dictionary = look.build(5, {"kind": "mast", "variant": 0})
	var high := (out.get("solids", []) as Array).filter(func(sb: Array) -> bool:
		return float(sb[2]) > 3.0 and float(sb[3]) - float(sb[2]) < 1.5 and (sb[1] as Vector2).x > 4.0)
	check(high.size() >= 12, "the lord's building: thin wide boxes up under its awnings (%d)" % high.size())
