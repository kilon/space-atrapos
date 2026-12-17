extends RefCounted
## An empire's store crate as ECurve objects (design §3.2's look contract; the example of the construction kit,
## ec_kit.gd): `build(seed, params) -> {"model": ECM, "size"}`. Grouped by §4.4 - layer "body" (the shell, its steel
## corner posts, the emblem's roundels) and "part:lid" (the lid, a moving part); every object neutral, no booleans.
## Its faces wear the empire's materials by zone ("empire.main" / "empire.accent", "empire.steel", "empire.roundel"):
## the colours come from the palette its mesh is drawn with (ec_materials.palette_mat). EmpireKit.crate is the look
## it follows. No class_name: loaded by path.

const K := preload("res://scripts/world/ecurve/ec_kit.gd")

const SIZE := Vector3(1.2, 0.88, 1.3)   # m
const EDGE := 0.08                      # the steel posts' thickness
const ROUND := 0.03                     # the shell's rounded edges
const MARK := 0.32                      # the roundel's radius, of the height
const LID := 0.06                       # the lid's thickness
const LAYERS := [["body", "Crate"], ["part:lid", "Lid"]]
## What says which crate it is, for its variants (scripts/world/assets/variants.gd): nothing - a variant is every crate's
## (the paint and the empire's colours vary per copy).
const KIND_PARAMS := []


## params: red (bool: the empire's accent paint; default by seed), size (Vector3).
static func build(seed: int, params := {}) -> Dictionary:
	var size: Vector3 = params.get("size", SIZE)
	var red := bool(params.get("red", seed % 2 == 1))
	var paint := "empire.accent" if red else "empire.main"
	var h := size * 0.5
	var M := K.start("ec_crate", LAYERS)
	K.box("shell", Vector3(size.x, size.y - LID, size.z), Transform3D(Basis.IDENTITY, Vector3(0, (size.y - LID) * 0.5, 0)),
		{"round": ROUND, "mats": PackedStringArray([paint]), "level": 2})
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			K.box("post", Vector3(EDGE, size.y - LID + 0.02, EDGE),
				Transform3D(Basis.IDENTITY, Vector3(sx * (h.x - EDGE * 0.3), (size.y - LID) * 0.5, sz * (h.z - EDGE * 0.3))),
				{"mats": PackedStringArray(["empire.steel"]), "level": 0})
	var r := minf(size.y, size.z) * MARK
	for sx in [-1.0, 1.0]:
		var x0: float = sx * h.x
		K.tube("roundel", Vector3(x0 - sx * 0.004, (size.y - LID) * 0.5, 0), Vector3(x0 + sx * 0.014, (size.y - LID) * 0.5, 0), r, r, 16,
			{"mats": PackedStringArray(["empire.roundel"]), "level": 2})
	K.begin_layer(M, "part:lid", "", {"pivot": {"axis": Vector3.RIGHT, "at": Vector3(0, size.y - LID, -h.z)}})
	K.box("lid", Vector3(size.x + 0.02, LID, size.z + 0.02), Transform3D(Basis.IDENTITY, Vector3(0, size.y - LID * 0.5, 0)),
		{"round": 0.015, "mats": PackedStringArray(["empire.steel", paint]), "slots": [0, 0, 1, 0, 0, 0], "level": 1})
	K.end_layer(M)
	return {"model": K.finish(M), "size": size}
