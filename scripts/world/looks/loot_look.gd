class_name LootLook
extends RefCounted
## The loot pouch's look (CosmosLoot drops one by every body): a lathed leather
## sack, lumpy, tied at the neck with cord, its mouth flared, a bronze clasp on
## the cord - ~0.36 m across; loot.gdshader (the clasp's glint: its colour's alpha).
## build() is the pouch's mesh arrays (the game makes one mesh of them, shared).
## Edited live in Morpheas (Talos): this file is the "Loot pouch" entry's source.

const SHADER := preload("res://shaders/world/loot.gdshader")
const LEATHER := Color(0.36, 0.22, 0.12, 1.0)
const CORD := Color(0.62, 0.52, 0.36, 0.5)      # (alpha: the shader's cord)
const BRONZE := Color(0.62, 0.42, 0.16, 0.0)    # (alpha 0: the clasp - it glints)
const SEGS := 14                                # round the sack


## {arrays} - the pouch (any thread).
static func build(_seed := 0, _params := {}) -> Dictionary:
	var leather := LEATHER
	var cord := CORD
	# [radius, height, colour]
	var prof := [[0.0, 0.0, leather], [0.11, 0.008, leather], [0.165, 0.05, leather], [0.18, 0.11, leather], [0.16, 0.175, leather],
		[0.1, 0.225, leather], [0.062, 0.245, cord], [0.06, 0.262, cord], [0.075, 0.28, leather], [0.112, 0.312, leather],
		[0.09, 0.322, leather], [0.0, 0.3, leather]]
	var segs := SEGS
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var nors := PackedVector3Array()
	var rows := prof.size()
	for r in rows:
		for s in segs + 1:
			var a := TAU * s / segs
			var lump := 1.0 + 0.07 * sin(a * 3.0 + r * 1.3) + 0.04 * sin(a * 5.0 - r)   # (a sack, not a vase)
			if r >= 8:
				lump += 0.12 * sin(a * 7.0)   # (its mouth's ruffle)
			var rad: float = float(prof[r][0]) * lump
			verts.append(Vector3(cos(a) * rad, float(prof[r][1]), sin(a) * rad * 0.88))
			cols.append(prof[r][2])
	for r in rows:   # (normals: across the profile and round it)
		for s in segs + 1:
			var k := r * (segs + 1) + s
			var up := verts[mini(r + 1, rows - 1) * (segs + 1) + s] - verts[maxi(r - 1, 0) * (segs + 1) + s]
			var a := TAU * s / segs
			var round := Vector3(-sin(a), 0, cos(a))
			var n := up.cross(round).normalized()
			if n.dot(Vector3(cos(a), 0, sin(a))) < 0.0 and r > 0 and r < rows - 1:
				n = -n
			if r == 0:
				n = Vector3.DOWN
			elif r == rows - 1:
				n = Vector3.UP
			nors.append(n)
	var idx := PackedInt32Array()
	for r in rows - 1:
		for s in segs:
			var a := r * (segs + 1) + s
			var b := a + 1
			var c := a + segs + 1
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	# The clasp: a bronze block on the cord at the front.
	var base := verts.size()
	var bronze := BRONZE
	var cs := Vector3(0.03, 0.026, 0.014)
	var cc := Vector3(0, 0.254, 0.062 * 0.88 + 0.012)
	for z in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for x in [-1.0, 1.0]:
				verts.append(cc + Vector3(x, y, z) * cs)
				cols.append(bronze)
				nors.append(Vector3(x, y, z).normalized())
	for q in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 2, 6, 4], [1, 5, 7, 3], [0, 4, 5, 1], [2, 3, 7, 6]]:
		idx.append_array([base + q[0], base + q[1], base + q[2], base + q[0], base + q[2], base + q[3]])
	# (every triangle wound to face out: front faces clockwise seen from outside)
	var mid := Vector3(0, 0.16, 0)
	for k in range(0, idx.size(), 3):
		var p0 := verts[idx[k]]
		var p1 := verts[idx[k + 1]]
		var p2 := verts[idx[k + 2]]
		var cen := (p0 + p1 + p2) / 3.0
		var out_dir := (cen - (cc if idx[k] >= base else mid))
		if (p1 - p0).cross(p2 - p0).dot(out_dir) > 0.0:
			var t := idx[k + 1]
			idx[k + 1] = idx[k + 2]
			idx[k + 2] = t
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nors
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	return {"arrays": arr}


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m
