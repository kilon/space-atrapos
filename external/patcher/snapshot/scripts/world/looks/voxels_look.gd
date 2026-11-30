class_name VoxelsLook
extends RefCounted
## Dug ground's look (CosmosVoxels keeps the chunks round you): where a planet's ground
## has been carved (digging, its caves), voxels - solid below the heightfield except
## inside the carves (PlanetShape.density), sampled every VOXEL m in CHUNK m cubes and
## meshed by surface nets (a vertex in each voxel the surface crosses, a quad across
## each crossed edge) - pits, trenches, tunnels, overhangs; only round the carves (the
## heightfield draws the rest). Drawn with the planet's own terrain material.
## Edited live in Morpheas (Talos): this file is the "Dug ground" entry's source.

const CHUNK := 8.0
const VOXEL := 0.5
const N := 16                   # voxels a chunk side
const RIM := 0.9                # m: a quad kept within this of a carve's sphere (past its roughest and the shader's cut: overlapping the heightfield)


## The chunk at `params.corner` of params.shape's carved ground (its carves near it: shape.digs_near).
static func build(_seed: int, params: Dictionary) -> Array:
	var shape: PlanetShape = params["shape"]
	var o: Vector3 = params["corner"]
	return mesh_chunk(shape, o, shape.digs_near(o + Vector3.ONE * CHUNK * 0.5, CHUNK + 1.0))


## (Worker) A chunk's mesh arrays (vertices relative to its corner `o`), [] if
## nothing of it's drawn: the density on its grid (and a voxel round it, for
## the seams), the heights from a grid of their own over its patch of ground.
static func mesh_chunk(shape: PlanetShape, o: Vector3, pk: PackedFloat64Array) -> Array:
	var R := shape.radius
	var S := N + 3                   # samples a side: -1 .. N + 1
	# The ground's heights: on the chunk's tangent plane, every half voxel's
	# worth, bilinear between (a cube's few metres of ground: smooth enough).
	var cc := o + Vector3.ONE * CHUNK * 0.5
	var up := cc.normalized()
	var t1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := up.cross(t1)
	var HS := VOXEL
	var half := CHUNK * 0.95 + 1.5
	var HN := int(ceil(half * 2.0 / HS)) + 1
	var hg := PackedFloat32Array()
	hg.resize(HN * HN)
	var base := cc.normalized() * R
	for j in HN:
		for i in HN:
			var q := base + t1 * (-half + i * HS) + t2 * (-half + j * HS)
			hg[j * HN + i] = shape.height(q.normalized())
	var dens := PackedFloat32Array()
	dens.resize(S * S * S)
	for k in S:
		for j in S:
			for i in S:
				var p := o + Vector3(i - 1, j - 1, k - 1) * VOXEL
				var r0 := p.length()
				var d := p / r0 * R
				var a := clampf(((d - base).dot(t1) + half) / HS, 0.0, HN - 1.001)
				var b := clampf(((d - base).dot(t2) + half) / HS, 0.0, HN - 1.001)
				var ia := int(a)
				var ib := int(b)
				var fa := a - ia
				var fb := b - ib
				var h := lerpf(lerpf(hg[ib * HN + ia], hg[ib * HN + ia + 1], fa), lerpf(hg[(ib + 1) * HN + ia], hg[(ib + 1) * HN + ia + 1], fa), fb)
				dens[(k * S + j) * S + i] = shape.carve(p, r0 - (R + h), pk)
	# Surface nets: a vertex in each cell (cells -1 .. N) the surface crosses.
	var C := S - 1
	var vid := PackedInt32Array()
	vid.resize(C * C * C)
	vid.fill(-1)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var corner := [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	for k in C:
		for j in C:
			for i in C:
				var v := PackedFloat32Array()
				v.resize(8)
				var inside := 0
				for q in 8:
					var cq: Vector3i = corner[q]
					v[q] = dens[((k + cq.z) * S + j + cq.y) * S + i + cq.x]
					if v[q] < 0.0:
						inside += 1
				if inside == 0 or inside == 8:
					continue
				var sum := Vector3.ZERO
				var n := 0
				for e in edges:
					var a: float = v[e[0]]
					var b: float = v[e[1]]
					if (a < 0.0) != (b < 0.0):
						var t := a / (a - b)
						sum += Vector3(corner[e[0]]).lerp(Vector3(corner[e[1]]), t)
						n += 1
				var lp := (Vector3(i - 1, j - 1, k - 1) + sum / n) * VOXEL
				# (its normal: the density's slope across the cell - out to the air)
				var g := Vector3((v[1] + v[3] + v[5] + v[7]) - (v[0] + v[2] + v[4] + v[6]),
					(v[2] + v[3] + v[6] + v[7]) - (v[0] + v[1] + v[4] + v[5]),
					(v[4] + v[5] + v[6] + v[7]) - (v[0] + v[1] + v[2] + v[3]))
				vid[(k * C + j) * C + i] = verts.size()
				verts.append(lp)
				norms.append(g.normalized() if g.length() > 0.0001 else (o + lp).normalized())
				uvs.append(Vector2((o + lp).length() - R, 1.0))   # (y 1: the carved ground - terrain.gdshader shows a vein's ore in it)
	# Quads: across each crossed edge this chunk owns (from samples 0 .. N-1 of it).
	var idx := PackedInt32Array()
	var near_carve := func(p: Vector3) -> bool:
		for c in range(0, pk.size(), 6):
			var m := Vector3(pk[c], pk[c + 1], pk[c + 2]) * (R + pk[c + 4])
			if p.distance_to(m) < pk[c + 3] + RIM:
				return true
		return false
	for k in range(1, N + 1):
		for j in range(1, N + 1):
			for i in range(1, N + 1):
				var d0 := dens[(k * S + j) * S + i]
				for ax in 3:
					var s1: Vector3i = Vector3i(i, j, k) + [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)][ax]
					var d1 := dens[(s1.z * S + s1.y) * S + s1.x]
					if (d0 < 0.0) == (d1 < 0.0):
						continue
					# (the four cells round the edge: the cell index = the sample's, less one along the other two axes)
					var cs: Array
					match ax:
						0: cs = [Vector3i(i, j - 1, k - 1), Vector3i(i, j, k - 1), Vector3i(i, j, k), Vector3i(i, j - 1, k)]
						1: cs = [Vector3i(i - 1, j, k - 1), Vector3i(i - 1, j, k), Vector3i(i, j, k), Vector3i(i, j, k - 1)]
						_: cs = [Vector3i(i - 1, j - 1, k), Vector3i(i, j - 1, k), Vector3i(i, j, k), Vector3i(i - 1, j, k)]
					var q4 := PackedInt32Array()
					for c: Vector3i in cs:
						q4.append(vid[(c.z * C + c.y) * C + c.x])
					if q4.has(-1):
						continue
					var mid := (verts[q4[0]] + verts[q4[1]] + verts[q4[2]] + verts[q4[3]]) * 0.25
					if not near_carve.call(o + mid):
						continue   # (the ground as it was: the heightfield's)
					var tri := [q4[0], q4[1], q4[2], q4[0], q4[2], q4[3]]
					var fn := (verts[q4[1]] - verts[q4[0]]).cross(verts[q4[2]] - verts[q4[0]])
					if fn.dot(norms[q4[0]] + norms[q4[2]]) > 0.0:
						tri = [q4[0], q4[2], q4[1], q4[0], q4[3], q4[2]]   # (Godot's front faces wind clockwise)
					idx.append_array(tri)
	if idx.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr
