class_name LandingFieldLook
extends RefCounted
## A town's landing pads' look (CosmosLandingField puts them in and flies their
## traffic): each pad a slab of the empire's paint with its iron kerb, the hazard band
## round it and a line of the accent, the roundel (its emblem) in its middle, a chevron
## at its nose end, lamps round its edges and in housings at its corners; the field's
## control tower (its glazed cab lit by night, its beacon). One mesh in EmpireKit's zones,
## one of lamps (the town shader's lamp slot), and their solids. Where the pads go:
## CosmosLandingField.pads_of / tower_of (the town's layout).
## Edited live in Morpheas (Talos): this file is the "Landing fields" entry's source.


## A town's pads: params {site (CosmosTown.sites' record: kind, seed, r, empire)} (any thread).
static func build(_seed: int, params: Dictionary) -> Dictionary:
	return make(params["site"])


## A town's pads, made (a worker): {deck: mesh arrays (EmpireKit's zones), lamps: mesh arrays
## (the town shader's lamp slot), solids: [AABB]} - town-local.
static func make(site: Dictionary) -> Dictionary:
	var m := EmpireKit.Mesher.new()
	var L := _Lamps.new()
	var solids: Array = []
	for p in CosmosLandingField.pads_of(site):
		var c: Vector3 = p["at"]
		var sz: Vector2 = p["size"]
		var hx := sz.x * 0.5
		var hz := sz.y * 0.5
		# The deck: a slab of the empire's paint, its kerb dark iron.
		m.boxat(Vector3(sz.x, CosmosLandingField.DECK + 0.4, sz.y), Vector3(c.x, (CosmosLandingField.DECK - 0.4) * 0.5, c.z), EmpireKit.MAIN)
		m.boxat(Vector3(sz.x + 0.6, 0.3, sz.y + 0.6), Vector3(c.x, -0.12, c.z), EmpireKit.IRON)
		var y := CosmosLandingField.DECK + 0.012
		# The hazard band round it, a line of the accent inside it.
		for e in 4:
			var along_x := e < 2
			var sd := -1.0 if e % 2 == 0 else 1.0
			if along_x:
				_strip(m, Vector3(c.x, y, c.z + sd * (hz - 1.1)), Vector2(sz.x - 1.2, 1.0), EmpireKit.HAZARD)
				_strip(m, Vector3(c.x, y, c.z + sd * (hz - 2.6)), Vector2(sz.x - 4.2, 0.35), EmpireKit.ACCENT)
			else:
				_strip(m, Vector3(c.x + sd * (hx - 1.1), y, c.z), Vector2(1.0, sz.y - 4.2), EmpireKit.HAZARD)
				_strip(m, Vector3(c.x + sd * (hx - 2.6), y, c.z), Vector2(0.35, sz.y - 4.9), EmpireKit.ACCENT)
		# The roundel (its emblem) in its middle; a chevron at its nose end (the town's x: out).
		m.disc(Vector3(c.x, y + 0.006, c.z), Vector3.UP, Vector3(-1, 0, 0), minf(hx, hz) * 0.42, EmpireKit.ROUNDEL, 28)
		var nose := c.x + hx - 4.6
		for sd in [-1.0, 1.0]:
			var a := Vector3(nose, y + 0.004, c.z)
			var b := Vector3(nose - 2.6, y + 0.004, c.z + sd * 3.0)
			var dir := (b - a).normalized()
			var side := Vector3(-dir.z, 0, dir.x) * 0.45
			m.quad(a - side, b - side, b + side, a + side, EmpireKit.ACCENT, Vector3(c.x, -1.0, c.z))
		# Its lamps: a glowing line just in from each edge, a lamp in housings at its corners and along its sides.
		for e in 4:
			var along_x := e < 2
			var sd := -1.0 if e % 2 == 0 else 1.0
			if along_x:
				L.strip(Vector3(c.x, y + 0.004, c.z + sd * (hz - 0.3)), Vector2(sz.x - 0.6, 0.22))
			else:
				L.strip(Vector3(c.x + sd * (hx - 0.3), y + 0.004, c.z), Vector2(0.22, sz.y - 0.6))
		for ex in [-1.0, 1.0]:
			for ez in [-1.0, 1.0]:
				var q := Vector3(c.x + ex * (hx + 0.7), 0.0, c.z + ez * (hz + 0.7))
				m.boxat(Vector3(0.7, 0.36, 0.7), q + Vector3(0, 0.18, 0), EmpireKit.IRON)
				L.box(q + Vector3(0, 0.36, 0), Vector3(0.42, 0.2, 0.42))
		solids.append(AABB(Vector3(c.x - hx, -0.4, c.z - hz), Vector3(sz.x, CosmosLandingField.DECK + 0.4, sz.y)))
	var tw = CosmosLandingField.tower_of(site)
	if tw != null:
		_tower(m, L, tw as Vector3, solids)
	return {"deck": m.arrays(), "lamps": L.arrays(), "solids": solids}   # (arrays: their meshes made on the main thread - meshes made on workers race in the renderer)


## A flat band on the deck (its middle, its size x by z), facing up.
static func _strip(m: EmpireKit.Mesher, mid: Vector3, size: Vector2, zone: int) -> void:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	m.quad(mid + Vector3(-hx, 0, -hz), mid + Vector3(hx, 0, -hz), mid + Vector3(hx, 0, hz), mid + Vector3(-hx, 0, hz), zone, mid - Vector3.UP)


## The field's control tower at `at` (its foot): a plinth, a shaft (the roundel on it),
## the glazed cab (lit by night), its roof, the mast and its beacon.
static func _tower(m: EmpireKit.Mesher, L, at: Vector3, solids: Array) -> void:
	m.boxat(Vector3(6.4, 0.8, 6.4), at + Vector3(0, 0.4, 0), EmpireKit.IRON)
	m.boxat(Vector3(4.0, 8.6, 4.0), at + Vector3(0, 0.8 + 4.3, 0), EmpireKit.MAIN)
	m.boxat(Vector3(4.3, 0.5, 4.3), at + Vector3(0, 9.15, 0), EmpireKit.ACCENT)
	for sd in [-1.0, 1.0]:   # (the roundel toward the field and away)
		m.disc(at + Vector3(sd * 2.02, 5.2, 0), Vector3(sd, 0, 0), Vector3.UP, 1.5, EmpireKit.ROUNDEL, 24)
	m.boxat(Vector3(7.0, 0.4, 7.0), at + Vector3(0, 9.6, 0), EmpireKit.IRON)   # (the cab's floor)
	for ex in [-1.0, 1.0]:
		for ez in [-1.0, 1.0]:
			m.boxat(Vector3(0.35, 2.8, 0.35), at + Vector3(ex * 3.3, 11.2, ez * 3.3), EmpireKit.STEEL)
	m.boxat(Vector3(6.4, 0.6, 6.4), at + Vector3(0, 10.1, 0), EmpireKit.MAIN)   # (under its windows)
	L.box(at + Vector3(0, 11.4, 0), Vector3(6.3, 2.0, 6.3))   # (its windows: lit within by night)
	m.boxat(Vector3(7.6, 0.45, 7.6), at + Vector3(0, 12.8, 0), EmpireKit.ACCENT)   # (its roof)
	m.boxat(Vector3(7.8, 0.12, 7.8), at + Vector3(0, 13.08, 0), EmpireKit.GOLD)
	m.cyl(at + Vector3(0, 13.1, 0), at + Vector3(0, 17.0, 0), 0.14, 0.1, EmpireKit.STEEL, 8)
	m.boxat(Vector3(0.6, 0.6, 0.6), at + Vector3(0, 17.2, 0), EmpireKit.LAMP)   # (its beacon: always lit)
	solids.append(AABB(at - Vector3(3.2, 0, 3.2), Vector3(6.4, 0.8, 6.4)))
	solids.append(AABB(at + Vector3(-2.0, 0.8, -2.0), Vector3(4.0, 12.4, 4.0)))
	solids.append(AABB(at + Vector3(-3.8, 9.4, -3.8), Vector3(7.6, 3.7, 7.6)))


## The lamps' faces (the town shader's slot 14 - lit by night - its flame unmoved: no rise).
class _Lamps:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		var base := verts.size()
		verts.append_array([a, b, c, d])
		for k in 4:
			norms.append(n)
		if (b - a).cross(c - a).dot(n) > 0.0:   # (Godot's front faces wind clockwise)
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	func strip(mid: Vector3, size: Vector2) -> void:
		var hx := size.x * 0.5
		var hz := size.y * 0.5
		quad(mid + Vector3(-hx, 0, -hz), mid + Vector3(hx, 0, -hz), mid + Vector3(hx, 0, hz), mid + Vector3(-hx, 0, hz), Vector3.UP)

	func box(mid: Vector3, size: Vector3) -> void:
		var h := size * 0.5
		var p := [mid + Vector3(-h.x, -h.y, -h.z), mid + Vector3(h.x, -h.y, -h.z), mid + Vector3(h.x, -h.y, h.z), mid + Vector3(-h.x, -h.y, h.z),
			mid + Vector3(-h.x, h.y, -h.z), mid + Vector3(h.x, h.y, -h.z), mid + Vector3(h.x, h.y, h.z), mid + Vector3(-h.x, h.y, h.z)]
		quad(p[4], p[5], p[6], p[7], Vector3.UP)
		quad(p[0], p[1], p[5], p[4], Vector3.FORWARD)
		quad(p[2], p[3], p[7], p[6], Vector3.BACK)
		quad(p[1], p[2], p[6], p[5], Vector3.RIGHT)
		quad(p[3], p[0], p[4], p[7], Vector3.LEFT)

	func mesh() -> ArrayMesh:
		var mm := ArrayMesh.new()
		mm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
		return mm

	func arrays() -> Array:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		var cols := PackedColorArray()
		cols.resize(verts.size())
		cols.fill(Color(14.0 / 255.0, 0.0, 0.0))   # (slot 14, its rise 0: lit by night where it stands)
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_INDEX] = idx
		return arr
