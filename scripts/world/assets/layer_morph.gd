extends RefCounted
## An object's layers morphed (Morpheas's Layers tool; the game's Recipes.apply_layer): the bottom visible layer's
## mesh is the topology, each layer above it a target - every vertex of the bottom one matched to the nearest point
## on that layer's surface. A morph value `s` (0: the bottom layer, 1: the top) runs through the layers in order:
## between layer k and k+1 the points are part way from one's match to the next's.
## Plain data, any thread (the editor builds the matches on a worker; the game at a recipe's build). No class name:
## loaded by path.
##   var LM := load("res://scripts/world/assets/layer_morph.gd")
##   var tris := LM.tris_of(arrays, xf)                    # a layer's triangles, in the bottom layer's space
##   var hit := LM.nearest_points(points, tris)            # each point's nearest point on them
##   var w := LM.weights(0.5, 3)                           # [0, 1, 0]: the middle layer

## Cells per side at most (the grid the triangles are filed in).
const MAX_CELLS := 48


## A surface's triangles (its index or plain order), each corner moved by `xf`: three points a triangle.
static func tris_of(arrays: Array, xf := Transform3D.IDENTITY) -> PackedVector3Array:
	var out := PackedVector3Array()
	if arrays.size() <= Mesh.ARRAY_VERTEX or not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
		return out
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: Variant = arrays[Mesh.ARRAY_INDEX] if arrays.size() > Mesh.ARRAY_INDEX else null
	if idx is PackedInt32Array and not (idx as PackedInt32Array).is_empty():
		var ix: PackedInt32Array = idx
		out.resize(ix.size() - ix.size() % 3)
		for i in out.size():
			out[i] = xf * v[ix[i]]
	else:
		out.resize(v.size() - v.size() % 3)
		for i in out.size():
			out[i] = xf * v[i]
	return out


## A mesh's triangle surfaces' triangles, moved by `xf`.
static func mesh_tris(mesh: Mesh, xf := Transform3D.IDENTITY) -> PackedVector3Array:
	var out := PackedVector3Array()
	if mesh == null:
		return out
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
			out.append_array(tris_of(mesh.surface_get_arrays(s), xf))
	return out


## Each of `pts`' nearest point on triangles `tris` (three points each) - the triangles filed in a grid first, the
## cells round a point searched ring by ring till nothing nearer can be left. No triangles: the points as they are.
static func nearest_points(pts: PackedVector3Array, tris: PackedVector3Array) -> PackedVector3Array:
	var out := pts.duplicate()
	var nt := tris.size() / 3
	if nt == 0 or pts.is_empty():
		return out
	var box := AABB(tris[0], Vector3.ZERO)
	for p in tris:
		box = box.expand(p)
	box = box.grow(0.001)
	var per := clampi(int(ceil(pow(float(nt), 1.0 / 3.0))), 1, MAX_CELLS)
	var cell := maxf(box.size[box.get_longest_axis_index()] / float(per), 0.0001)
	var dims := Vector3i(maxi(1, int(ceil(box.size.x / cell))), maxi(1, int(ceil(box.size.y / cell))), maxi(1, int(ceil(box.size.z / cell))))
	var grid := {}
	for t in nt:
		var a := tris[t * 3]
		var b := tris[t * 3 + 1]
		var c := tris[t * 3 + 2]
		var lo := _cell(a.min(b).min(c), box.position, cell, dims)
		var hi := _cell(a.max(b).max(c), box.position, cell, dims)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var k := Vector3i(x, y, z)
					var cl: PackedInt32Array = grid.get(k, PackedInt32Array())
					cl.append(t)
					grid[k] = cl   # (a packed array is a value: put back)
	var reach := maxi(dims.x, maxi(dims.y, dims.z))
	for i in pts.size():
		var p := pts[i]
		var c0 := _cell(p, box.position, cell, dims)
		var best := INF
		var got := p
		var seen := {}
		for r in reach + 1:
			# (a point outside the box: its ring distance counted from the box's edge)
			var ring_d := (float(r - 1) * cell) if r > 0 else 0.0
			var out_d := box.position.distance_to(p.clamp(box.position, box.end)) if not box.has_point(p) else 0.0
			if best < INF and ring_d + out_d > sqrt(best):
				break
			for x in range(c0.x - r, c0.x + r + 1):
				for y in range(c0.y - r, c0.y + r + 1):
					for z in range(c0.z - r, c0.z + r + 1):
						if maxi(absi(x - c0.x), maxi(absi(y - c0.y), absi(z - c0.z))) != r:
							continue   # (the ring's shell only: the inside was searched)
						var list: Variant = grid.get(Vector3i(x, y, z))
						if list == null:
							continue
						for t in (list as PackedInt32Array):
							if seen.has(t):
								continue
							seen[t] = true
							var q := closest_on_tri(p, tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2])
							var d := p.distance_squared_to(q)
							if d < best:
								best = d
								got = q
		out[i] = got
	return out


static func _cell(p: Vector3, o: Vector3, cell: float, dims: Vector3i) -> Vector3i:
	var c := ((p - o) / cell).floor()
	return Vector3i(clampi(int(c.x), 0, dims.x - 1), clampi(int(c.y), 0, dims.y - 1), clampi(int(c.z), 0, dims.z - 1))


## The point of triangle abc nearest `p`.
static func closest_on_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)


## How much of each of `n` layers (bottom first) morph value `s` (0..1) is: two neighbours share it.
static func weights(s: float, n: int) -> PackedFloat32Array:
	var w := PackedFloat32Array()
	w.resize(maxi(n, 0))
	if n <= 0:
		return w
	if n == 1:
		w[0] = 1.0
		return w
	var x := clampf(s, 0.0, 1.0) * float(n - 1)
	var k := mini(int(floor(x)), n - 2)
	var f := x - float(k)
	w[k] = 1.0 - f
	w[k + 1] = f
	return w


## The bottom layer's points `base` with each target's matches `targets` (one PackedVector3Array a layer above
## it, as long as `base`) mixed at morph value `s`: the points shown.
static func blend(base: PackedVector3Array, targets: Array, s: float) -> PackedVector3Array:
	var w := weights(s, targets.size() + 1)
	var out := PackedVector3Array()
	out.resize(base.size())
	for i in base.size():
		var p: Vector3 = base[i] * w[0]
		for j in targets.size():
			if w[j + 1] != 0.0:
				p += (targets[j] as PackedVector3Array)[i] * w[j + 1]
		out[i] = p
	return out


## (The game) Surface `arrays` of the bottom layer morphed toward the triangles of the layers above it (`layer_tris`,
## each in the bottom layer's space) at `s`: a copy of the arrays, its points moved, its normals worked out again.
static func morphed_arrays(arrays: Array, layer_tris: Array, s: float) -> Array:
	var a := arrays.duplicate()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var targets: Array = []
	for t in layer_tris:
		targets.append(nearest_points(v, t))
	a[Mesh.ARRAY_VERTEX] = blend(v, targets, s)
	if a[Mesh.ARRAY_NORMAL] is PackedVector3Array:
		a[Mesh.ARRAY_NORMAL] = normals_of(a)
	a[Mesh.ARRAY_TANGENT] = null
	return a


## Smooth normals of a surface's arrays from its triangles (each point the sum of its faces').
static func normals_of(a: Array) -> PackedVector3Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n := PackedVector3Array()
	n.resize(v.size())
	var idx: Variant = a[Mesh.ARRAY_INDEX]
	var ix: PackedInt32Array = idx if idx is PackedInt32Array and not (idx as PackedInt32Array).is_empty() else PackedInt32Array(range(v.size()))
	for t in ix.size() / 3:
		var i0 := ix[t * 3]
		var i1 := ix[t * 3 + 1]
		var i2 := ix[t * 3 + 2]
		var fn := (v[i2] - v[i0]).cross(v[i1] - v[i0])
		n[i0] += fn
		n[i1] += fn
		n[i2] += fn
	for i in n.size():
		n[i] = n[i].normalized() if n[i].length_squared() > 0.0 else Vector3.UP
	return n
