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
		{"round": ROUND, "mats": PackedStringArray([paint]), "level": 1})
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			K.box("post", Vector3(EDGE, size.y - LID + 0.02, EDGE),
				Transform3D(Basis.IDENTITY, Vector3(sx * (h.x - EDGE * 0.3), (size.y - LID) * 0.5, sz * (h.z - EDGE * 0.3))),
				{"mats": PackedStringArray(["empire.steel"]), "level": 0})
	var body := size.y - LID
	var other := "empire.main" if red else "empire.accent"
	var bar := func(nm: String, sz: Vector3, at: Vector3, mat: String, rnd := 0.012) -> void:
		K.box(nm, sz, Transform3D(Basis.IDENTITY, at), {"round": rnd, "mats": PackedStringArray([mat]), "level": 0})
	bar.call("foot", Vector3(size.x + 0.05, 0.1, size.z + 0.05), Vector3(0, 0.05, 0), "empire.iron")   # (2026-12-22: a foot, a band, ribs, latches, a lit seal)
	bar.call("band", Vector3(size.x + 0.02, 0.05, size.z + 0.02), Vector3(0, body - 0.05, 0), other)
	for sz: float in [-1.0, 1.0]:
		for x: float in [-0.3, 0.3]:
			bar.call("rib", Vector3(0.07, body - 0.2, 0.05), Vector3(x * size.x, body * 0.5, sz * h.z), "empire.steel")
		bar.call("recess", Vector3(size.x * 0.44, body * 0.42, 0.03), Vector3(0, body * 0.42, sz * h.z), "empire.iron")
		bar.call("handle", Vector3(size.x * 0.3, 0.045, 0.05), Vector3(0, body * 0.5, sz * (h.z + 0.03)), "empire.steel")
		bar.call("latch", Vector3(0.16, 0.17, 0.06), Vector3(0, body - 0.02, sz * h.z), "empire.gold")
		for x: float in [-1.0, 1.0]:
			bar.call("grip", Vector3(0.04, 0.06, 0.07), Vector3(x * size.x * 0.14, body * 0.5, sz * h.z), "empire.steel")
	var r := minf(size.y, size.z) * MARK * 0.72
	for sx: float in [-1.0, 1.0]:   # (its long sides: a dark plate behind the emblem, stiffeners, a lit seal over it)
		bar.call("plate", Vector3(0.02, r * 2.3, r * 2.3), Vector3(sx * h.x, body * 0.5, 0), "empire.iron")
		for z: float in [-1.0, 1.0]:
			bar.call("rib", Vector3(0.05, body - 0.2, 0.06), Vector3(sx * h.x, body * 0.5, z * (r * 1.15 + 0.07)), "empire.steel")
			bar.call("inset", Vector3(0.02, body * 0.44, h.z - r * 1.15 - 0.3), Vector3(sx * h.x, body * 0.46, z * (h.z + r * 1.15 + 0.07) * 0.5), other)
		bar.call("seal", Vector3(0.05, 0.03, 0.2), Vector3(sx * h.x, body - 0.12, 0), "empire.lamp")
	for sx in [-1.0, 1.0]:
		var x0: float = sx * h.x
		K.tube("roundel", Vector3(x0 + sx * 0.004, (size.y - LID) * 0.5, 0), Vector3(x0 + sx * 0.022, (size.y - LID) * 0.5, 0), r, r, 16,
			{"mats": PackedStringArray(["empire.roundel"]), "level": 1})
	K.begin_layer(M, "part:lid", "", {"pivot": {"axis": Vector3.RIGHT, "at": Vector3(0, size.y - LID, -h.z)}})
	K.box("lid", Vector3(size.x + 0.02, LID, size.z + 0.02), Transform3D(Basis.IDENTITY, Vector3(0, size.y - LID * 0.5, 0)),
		{"round": 0.015, "mats": PackedStringArray(["empire.steel", paint]), "slots": [0, 0, 1, 0, 0, 0], "level": 1})
	K.end_layer(M)
	return {"model": K.finish(M), "size": size}
