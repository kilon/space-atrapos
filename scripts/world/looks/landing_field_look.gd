class_name LandingFieldLook
extends RefCounted
## A town's landing pads' look (CosmosLandingField puts them in and flies their traffic): the landing field's model
## (TownLook.FIELD - an ECurve object, edited in Morpheas; baked once: on 2026-12-01) - each pad a slab of
## the empire's paint with its iron kerb, the hazard band round it and a line of the accent, the roundel (its emblem) in
## its middle, a chevron at its nose end, lamps round its edges and in housings at its corners; the field's control tower
## (its glazed cab lit by night, its beacon). Laid out here where the town's layout puts them (CosmosLandingField.pads_of /
## tower_of): a big pad stretched to its empire's ships' length (its ends moved out, its middle - the roundel - kept).
## One mesh in EmpireKit's zones, one of lamps (the town shader's lamp slot), and their solids.

const PIECES := ["pad_big", "pad_small", "tower"]
const KEEP := 6.5              # m: a big pad's middle (its roundel) kept as it is when it's stretched


## A town's pads, made (a worker - the field's model read first: TownLook.ready): {deck: mesh arrays (EmpireKit's zones),
## lamps: mesh arrays (the town shader's lamp slot), solids: [AABB]} - town-local.
static func make(site: Dictionary) -> Dictionary:
	var deck := Acc.new()
	var lamps := Acc.new()
	var solids: Array = []
	for p in CosmosLandingField.pads_of(site):
		var c: Vector3 = p["at"]
		var sz: Vector2 = p["size"]
		var big := bool(p.get("big", false))
		var name := "pad_big" if big else "pad_small"
		var pc := TownLook.piece(TownLook.FIELD, name)
		var deform := Callable()
		if big:
			var made: Array = (pc.get("ex", {}) as Dictionary).get("size", [[sz.x, sz.y]])
			var dx := (sz.x - float(made[0][0])) * 0.5
			if absf(dx) > 0.001:
				deform = func(q: Vector3) -> Vector3: return Vector3(q.x + signf(q.x) * dx, q.y, q.z) if absf(q.x) > KEEP else q
		var xf := Transform3D(Basis(), Vector3(c.x, 0.0, c.z))
		TownLook.into(deck, pc, xf, 1.0, deform)
		TownLook.into(lamps, TownLook.piece(TownLook.FIELD, name + "_lamps"), xf, 1.0, deform)
		solids.append(AABB(Vector3(c.x - sz.x * 0.5, -0.4, c.z - sz.y * 0.5), Vector3(sz.x, CosmosLandingField.DECK + 0.4, sz.y)))
	var tw = CosmosLandingField.tower_of(site)
	if tw != null:
		var xf := Transform3D(Basis(), tw as Vector3)
		var pc := TownLook.piece(TownLook.FIELD, "tower")
		TownLook.into(deck, pc, xf)
		TownLook.into(lamps, TownLook.piece(TownLook.FIELD, "tower_lamps"), xf)
		solids.append_array(TownLook.solids_at(pc, xf))
	return {"deck": _arrays(deck), "lamps": _arrays(lamps), "solids": solids}   # (arrays: their meshes made on the main thread)


static func _arrays(b: Acc) -> Array:
	if b.verts.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.verts
	arr[Mesh.ARRAY_NORMAL] = b.norms
	arr[Mesh.ARRAY_COLOR] = b.cols
	arr[Mesh.ARRAY_TEX_UV] = b.uvs
	arr[Mesh.ARRAY_INDEX] = b.idx
	return arr


## The pieces' faces gathered (TownLook.into), their UVs kept (the roundels').
class Acc:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
