class_name LootLook
extends RefCounted
## The loot pouch's look (CosmosLoot drops one by every body): a lathed leather
## sack, lumpy, tied at the neck with cord, its mouth flared, a bronze clasp on
## the cord - ~0.36 m across; loot.gdshader (the clasp's glint: its colour's alpha).
## Its model: art/models/loot/pouch.glb - an ECurve object (its sack, "Sack": the profile below revolved about its
## axis, 14 round; modelled in Morpheas), finished by pouch() (kept in the model, made again by ECurves after an edit).
## The game draws the sack's mesh as it is (shared).

const SHADER := preload("res://shaders/world/loot.gdshader")
const MODEL := "res://art/models/loot/pouch.glb"
const LEATHER := Color(0.36, 0.22, 0.12, 1.0)
const CORD := Color(0.62, 0.52, 0.36, 0.5)      # (alpha: the shader's cord)
const BRONZE := Color(0.62, 0.42, 0.16, 0.0)    # (alpha 0: the clasp - it glints)
## The sack's profile as it was modelled, bottom to top: [radius, height] - the finish colours the cord round its neck
## (PROFILE[6..7]'s heights; its mouth above).
const PROFILE := [[0.0, 0.0], [0.11, 0.008], [0.165, 0.05], [0.18, 0.11], [0.16, 0.175], [0.1, 0.225], [0.062, 0.245], [0.06, 0.262],
	[0.075, 0.28], [0.112, 0.312], [0.09, 0.322], [0.0, 0.3]]


## (the title: CosmosWarm) Its model loaded on a worker now - the first pouch doesn't wait for the file.
static func start() -> void:
	ModelParts.request(MODEL)


## (Main thread) The pouch's mesh: its model's sack (an ECurve solid - its colours: leather, the cord, the clasp).
static func mesh() -> Mesh:
	var ps := ModelParts.now(MODEL)
	var parts := ModelParts.parts(ps) if ps else []
	return parts[0][2] if not parts.is_empty() else null


## (Finish) The revolved profile made a sack: lumpy round (not a vase), its mouth ruffled, flattened front to
## back; the cord's band coloured (its height: PROFILE[6..7]); smooth all over; the bronze clasp on the cord
## at the front. Faces wound out.
static func pouch(m: ArrayMesh, _args: Dictionary) -> ArrayMesh:
	var a := ECurveKit.arrays_of(m)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var cord0: float = float(PROFILE[6][1]) - 0.004
	var cord1: float = float(PROFILE[7][1]) + 0.004
	var hs := PackedFloat32Array()
	for q: Array in PROFILE:
		hs.append(float(q[1]))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	for p in v:
		var ang := atan2(p.z, p.x)
		var r := _row(hs, p.y)   # (where on the profile: the old lathe's row)
		var lump := 1.0 + 0.07 * sin(ang * 3.0 + r * 1.3) + 0.04 * sin(ang * 5.0 - r)
		lump += 0.12 * sin(ang * 7.0) * clampf(r - 7.0, 0.0, 1.0)   # (its mouth's ruffle)
		verts.append(Vector3(p.x * lump, p.y, p.z * lump * 0.88))
		cols.append(CORD if p.y >= cord0 and p.y <= cord1 else LEATHER)
	# (smooth: each point's faces' normals together, wherever ECurves split it)
	var acc := {}
	var tri := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		var p0 := verts[ix[t]]
		var p1 := verts[ix[t + 1]]
		var p2 := verts[ix[t + 2]]
		var fn := (p2 - p0).cross(p1 - p0)
		if fn.length_squared() < 1e-14:
			continue   # (collapsed at a pole)
		tri.append_array([ix[t], ix[t + 1], ix[t + 2]])
		for k in 3:
			var key := Vector3i((v[ix[t + k]] * 1e5).round())
			acc[key] = acc.get(key, Vector3.ZERO) + fn
	var nors := PackedVector3Array()
	for i in v.size():
		var n: Vector3 = acc.get(Vector3i((v[i] * 1e5).round()), Vector3.UP)
		nors.append(n.normalized() if n.length_squared() > 1e-20 else Vector3.UP)
	# The clasp: a bronze block on the cord at the front (as far forward as the cord is).
	var front := 0.0
	var cy := (cord0 + cord1) * 0.5
	for p in verts:
		if absf(p.y - cy) < 0.012:
			front = maxf(front, p.z)
	var cs := Vector3(0.03, 0.026, 0.014)
	var cc := Vector3(0, cy + 0.0005, front + 0.012)
	var base := verts.size()
	for z in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for x in [-1.0, 1.0]:
				verts.append(cc + Vector3(x, y, z) * cs)
				cols.append(BRONZE)
				nors.append(Vector3(x, y, z).normalized())
	for q in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 2, 6, 4], [1, 5, 7, 3], [0, 4, 5, 1], [2, 3, 7, 6]]:
		var f := [base + q[0], base + q[1], base + q[2], base + q[0], base + q[2], base + q[3]]
		for k in range(0, 6, 3):   # (clockwise seen from outside: Godot's front faces)
			var p0 := verts[f[k]]
			if (verts[f[k + 1]] - p0).cross(verts[f[k + 2]] - p0).dot((p0 + verts[f[k + 1]] + verts[f[k + 2]]) / 3.0 - cc) > 0.0:
				tri.append_array([f[k], f[k + 2], f[k + 1]])
			else:
				tri.append_array([f[k], f[k + 1], f[k + 2]])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nors
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = tri
	return ECurveKit.of_arrays(arr)


## A height's place on the profile, as a row (0 at the bottom; between two, a fraction).
static func _row(hs: PackedFloat32Array, y: float) -> float:
	var best := 0.0
	var bd := INF
	for k in hs.size():
		if absf(hs[k] - y) < bd:
			bd = absf(hs[k] - y)
			best = k
	return best


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m

