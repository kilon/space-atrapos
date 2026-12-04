class_name ModelShade
extends RefCounted
## A character's baked shading: what pbr_vc needs to wear a model where things wear - paint rubbed through along
## the edges that stick out, dirt gathered along the inner corners and in the gaps between plates, light kept out
## of them. Made once a mesh on a worker (LodKit's job, before its levels of detail), from the rest pose:
##   ModelShade.bake(arrays) -> the mesh's fine arrays (or null)      # (worker)
##     COLOR.a = each vertex's occlusion (1 open .. 0 shut in: how much of the sky its neighbours hide from it -
##       under a pauldron, round a joint);
##     CUSTOM0.w = its recolour slot + EDGE_SPAN x its edge (0.5 flat, 1 a ridge, 0 a furrow: smooth, dense
##       surfaces only - on a boxy part every corner of a flat face is an edge, and a value a vertex would mark
##       the whole face);
##     CUSTOM2 = for the boxy parts, exact to the pixel: each triangle that has a sharp edge is given corners of
##       its own (after the shared ones, which the levels of detail keep using) holding the distance (m) to each
##       of its sharp edges - one channel an edge, 0 along it, the corner's height over it at the corner across,
##       so in between it is the distance; FAR where the edge isn't sharp; an inner corner's (a crease) kept
##       below zero: -(distance + NEG).
## Kept on disk by the mesh's own bytes (user://cache/shade/): made again only when a model changes.
## How: the vertices welded by place (a hard edge's two sides are one point); an edge between two triangles
## sharp when they meet at more than SHARP_DEG, sticking out or in by which side the second one's far corner is;
## each point's smooth edge from the way its neighbours fall away from its smooth normal; the model's surface
## marked in a grid of CELL cubes, and from each point 7 rays stepped out through it (STEPS cells far): each one
## stopped is a share of its sky gone.

const CELL := 0.02            # m: the occlusion grid's cube (finer: sharper gaps, slower)
const MAX_SIDE := 160         # (cells along the model's longest side at most: a tall banner doesn't make a huge grid)
const STEPS: Array[float] = [1.6, 2.6, 3.8, 5.4, 7.5]   # cells out along a ray
const TILT := 0.5             # the slanted rays' share along the normal (cos 60 deg)
const EDGE_GAIN := 1.25       # how strongly a turn of the surface reads as an edge
const EDGE_SPAN := 0.8        # (the edge value's room in CUSTOM0.w, above the slot's whole number)
const SHARP_DEG := 28.0       # two triangles meeting at more than this: a sharp edge
const FAR := 100.0            # (m: "no sharp edge" in CUSTOM2)
const NEG := 0.001            # (m: an inner corner's distances kept this far below zero)
const DIR := "user://cache/shade/"
const VERSION := 3

static var baked := 0         # (meshes baked or read back: tests)


## (Worker) `arr` (a merged character's arrays: vertices, normals, COLOR, CUSTOM0 = metal / rough / glow / slot,
## CUSTOM2 = FAR, indices) given its occlusion and smooth edges, in place - and returned, its fine arrays: the
## same with the sharp-edged triangles' own corners after them (the first vertices unchanged, so indices made
## from `arr` - its levels of detail - fit). Null when it has nothing to bake.
static func bake(arr: Array) -> Variant:
	if arr.size() <= Mesh.ARRAY_INDEX or arr[Mesh.ARRAY_VERTEX] == null or arr[Mesh.ARRAY_INDEX] == null:
		return null
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := verts.size()
	var tn := idx.size() / 3
	if n == 0 or tn == 0 or arr[Mesh.ARRAY_COLOR] == null or arr[Mesh.ARRAY_CUSTOM0] == null:
		return null
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_MD5)
	hc.update(verts.to_byte_array())
	hc.update(idx.to_byte_array())
	var path := "%s%d_%s.bin" % [DIR, VERSION, hc.finish().hex_encode()]
	var bytes := PackedByteArray()
	if FileAccess.file_exists(path):
		bytes = FileAccess.get_file_as_bytes(path)
	if bytes.size() != n * 2 + tn:
		bytes = compute(verts, arr[Mesh.ARRAY_NORMAL], idx)
		DirAccess.make_dir_recursive_absolute(DIR)
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_buffer(bytes)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var custom: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	if cols.size() != n or custom.size() != n * 4:
		return null
	for i in n:
		var c := cols[i]
		c.a = float(bytes[i * 2]) / 255.0
		cols[i] = c
		custom[i * 4 + 3] = floorf(custom[i * 4 + 3] + 0.01) + EDGE_SPAN * float(bytes[i * 2 + 1]) / 255.0
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_CUSTOM0] = custom
	baked += 1
	return fine(arr, bytes.slice(n * 2))


## (Worker) `arr` with corners of their own for every triangle that has a sharp edge (`codes`: a byte a
## triangle, two bits an edge - the one across from corner 0, 1, 2: 0 not sharp, 1 sticking out, 2 an inner
## corner), their distances to those edges in CUSTOM2. New arrays: the first vertices are `arr`'s own.
static func fine(arr: Array, codes: PackedByteArray) -> Array:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
	var n := verts.size()
	var tn := idx.size() / 3
	var src := PackedInt32Array()     # each new corner's original vertex
	var dist := PackedFloat32Array()  # its three distances
	for t in mini(tn, codes.size()):
		var code := codes[t]
		if code == 0:
			continue
		var i0 := idx[t * 3]
		var i1 := idx[t * 3 + 1]
		var i2 := idx[t * 3 + 2]
		var p: Array[Vector3] = [verts[i0], verts[i1], verts[i2]]
		var area2 := (p[1] - p[0]).cross(p[2] - p[0]).length()
		if area2 < 1e-10:
			continue
		var at := n + src.size()
		src.append(i0)
		src.append(i1)
		src.append(i2)
		var o := dist.size()
		dist.resize(o + 9)
		for e in 3:   # (the edge across from corner e)
			var kind := (code >> (e * 2)) & 3
			var h := area2 / maxf((p[(e + 2) % 3] - p[(e + 1) % 3]).length(), 1e-6)
			for c in 3:
				var d := FAR
				if kind == 1:
					d = h if c == e else 0.0
				elif kind == 2:
					d = -(h + NEG) if c == e else -NEG
				dist[o + c * 3 + e] = d
		idx[t * 3] = at
		idx[t * 3 + 1] = at + 1
		idx[t * 3 + 2] = at + 2
	var out := arr.duplicate()
	for k in arr.size():
		if k == Mesh.ARRAY_INDEX or arr[k] == null or k == Mesh.ARRAY_CUSTOM2:
			continue
		out[k] = _grown(arr[k], n, src)
	var far := PackedFloat32Array()
	far.resize(n * 3)
	far.fill(FAR)
	far.append_array(dist)
	out[Mesh.ARRAY_CUSTOM2] = far
	out[Mesh.ARRAY_INDEX] = idx
	return out


## A vertex array of `n` vertices with those of `src` (their numbers) copied after them.
static func _grown(a: Variant, n: int, src: PackedInt32Array) -> Variant:
	var m := src.size()
	match typeof(a):
		TYPE_PACKED_VECTOR3_ARRAY:
			var v: PackedVector3Array = (a as PackedVector3Array).duplicate()
			v.resize(n + m)
			for i in m:
				v[n + i] = v[src[i]]
			return v
		TYPE_PACKED_VECTOR2_ARRAY:
			var v: PackedVector2Array = (a as PackedVector2Array).duplicate()
			v.resize(n + m)
			for i in m:
				v[n + i] = v[src[i]]
			return v
		TYPE_PACKED_COLOR_ARRAY:
			var v: PackedColorArray = (a as PackedColorArray).duplicate()
			v.resize(n + m)
			for i in m:
				v[n + i] = v[src[i]]
			return v
		TYPE_PACKED_FLOAT32_ARRAY:
			var v: PackedFloat32Array = (a as PackedFloat32Array).duplicate()
			var s := v.size() / n
			v.resize((n + m) * s)
			for i in m:
				var f := src[i] * s
				var o := (n + i) * s
				for j in s:
					v[o + j] = v[f + j]
			return v
		TYPE_PACKED_INT32_ARRAY:
			var v: PackedInt32Array = (a as PackedInt32Array).duplicate()
			var s := v.size() / n
			v.resize((n + m) * s)
			for i in m:
				var f := src[i] * s
				var o := (n + i) * s
				for j in s:
					v[o + j] = v[f + j]
			return v
		TYPE_PACKED_BYTE_ARRAY:
			var v: PackedByteArray = (a as PackedByteArray).duplicate()
			var s := v.size() / n
			v.resize((n + m) * s)
			for i in m:
				var f := src[i] * s
				var o := (n + i) * s
				for j in s:
					v[o + j] = v[f + j]
			return v
	return a


## (Worker) Two bytes a vertex - its occlusion (255 open) and its smooth edge (128 flat, 255 a ridge, 0 a furrow;
## 128 on a sharp edge: those are the triangles') - then a byte a triangle: its sharp edges (fine()'s codes).
static func compute(verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array) -> PackedByteArray:
	var n := verts.size()
	# The vertices welded by place.
	var weld_of := PackedInt32Array()
	weld_of.resize(n)
	var seen := {}
	var wp := PackedVector3Array()
	for i in n:
		var v := verts[i]
		var k := Vector3i(roundi(v.x * 2000.0), roundi(v.y * 2000.0), roundi(v.z * 2000.0))
		var w: int = seen.get(k, -1)
		if w < 0:
			w = wp.size()
			seen[k] = w
			wp.append(v)
		weld_of[i] = w
	var wn := wp.size()
	# Each point's smooth normal (its vertices' normals together: a hard edge's two sides averaged), then its
	# edge: how its neighbours fall away from it.
	var sn := PackedVector3Array()
	sn.resize(wn)
	var tn := idx.size() / 3
	for i in n:
		sn[weld_of[i]] += norms[i]
	for w in wn:
		sn[w] = sn[w].normalized() if sn[w].length_squared() > 1e-20 else Vector3.UP
	var turn := PackedFloat32Array()
	turn.resize(wn)
	var cnt := PackedInt32Array()
	cnt.resize(wn)
	for t in tn:
		for e in 3:
			var a := weld_of[idx[t * 3 + e]]
			var b := weld_of[idx[t * 3 + (e + 1) % 3]]
			if a == b:
				continue
			var d := (wp[b] - wp[a]).normalized()
			turn[a] += sn[a].dot(d)
			cnt[a] += 1
			turn[b] -= sn[b].dot(d)
			cnt[b] += 1
	# The sharp edges: two triangles meeting at more than SHARP_DEG - out (1) or in (2); their points' smooth
	# edge left flat.
	var codes := PackedByteArray()
	codes.resize(tn)
	var fn := PackedVector3Array()
	fn.resize(tn)
	var mate := {}   # an edge (its two points) -> the first triangle on it * 4 + which of its edges; -1 once paired, -2 more than two
	var cos_sharp := cos(deg_to_rad(SHARP_DEG))
	var on_sharp := PackedByteArray()
	on_sharp.resize(wn)
	for t in tn:
		var a := wp[weld_of[idx[t * 3]]]
		fn[t] = (wp[weld_of[idx[t * 3 + 2]]] - a).cross(wp[weld_of[idx[t * 3 + 1]]] - a).normalized()   # (clockwise: Godot's front)
	for t in tn:
		if fn[t] == Vector3.ZERO:
			continue
		for e in 3:
			var a := weld_of[idx[t * 3 + (e + 1) % 3]]
			var b := weld_of[idx[t * 3 + (e + 2) % 3]]
			if a == b:
				continue
			var key := mini(a, b) * wn + maxi(a, b)
			var o: int = mate.get(key, -3)
			if o == -3:
				mate[key] = t * 4 + e
				continue
			if o < 0:
				mate[key] = -2
				continue
			mate[key] = -1
			var t2 := o / 4
			var e2 := o % 4
			if fn[t].dot(fn[t2]) > cos_sharp:
				continue
			# (out: the other triangle's far corner lies behind this one's face)
			var far_pt := wp[weld_of[idx[t2 * 3 + e2]]]
			var kind := 1 if fn[t].dot(far_pt - wp[a]) < 0.0 else 2
			codes[t] |= kind << (e * 2)
			codes[t2] |= kind << (e2 * 2)
			on_sharp[a] = 1
			on_sharp[b] = 1
	# The surface marked in a grid.
	var lo := wp[0]
	var hi := wp[0]
	for w in wn:
		lo = lo.min(wp[w])
		hi = hi.max(wp[w])
	var ext := hi - lo
	var cell := maxf(CELL, maxf(ext.x, maxf(ext.y, ext.z)) / float(MAX_SIDE))
	lo -= Vector3.ONE * cell * 2.0
	var nx := int(ceil(ext.x / cell)) + 5
	var ny := int(ceil(ext.y / cell)) + 5
	var nz := int(ceil(ext.z / cell)) + 5
	var grid := PackedByteArray()
	grid.resize(nx * ny * nz)
	var inv := 1.0 / cell
	var step := cell * 0.7
	for t in tn:
		var pa := wp[weld_of[idx[t * 3]]]
		var pb := wp[weld_of[idx[t * 3 + 1]]]
		var pc := wp[weld_of[idx[t * 3 + 2]]]
		var m := mini(int(ceil(maxf((pb - pa).length(), maxf((pc - pa).length(), (pc - pb).length())) / step)), 48)
		if m <= 1:
			var q := (pa + pb + pc) / 3.0 - lo
			grid[(int(q.z * inv) * ny + int(q.y * inv)) * nx + int(q.x * inv)] = 1
			continue
		var fm := 1.0 / float(m)
		for i in m + 1:
			for j in m + 1 - i:
				var q := pa + (pb - pa) * (i * fm) + (pc - pa) * (j * fm) - lo
				grid[(int(q.z * inv) * ny + int(q.y * inv)) * nx + int(q.x * inv)] = 1
	# Each point's rays out through it.
	var out_w := PackedByteArray()
	out_w.resize(wn * 2)
	var slant := sqrt(1.0 - TILT * TILT)
	var ns := STEPS.size()
	for w in wn:
		var nrm := sn[w]
		var t1 := nrm.cross(Vector3.UP if absf(nrm.y) < 0.9 else Vector3.RIGHT).normalized()
		var t2 := nrm.cross(t1)
		var from := wp[w] - lo + nrm * cell * 0.9
		var shut := 0.0
		for r in 7:
			var d := nrm
			if r > 0:
				var ang := (r - 1) * (TAU / 6.0)
				d = nrm * TILT + (t1 * cos(ang) + t2 * sin(ang)) * slant
			for s in ns:
				var q := (from + d * (STEPS[s] * cell)) * inv
				var ix := int(q.x)
				var iy := int(q.y)
				var iz := int(q.z)
				if ix < 0 or iy < 0 or iz < 0 or ix >= nx or iy >= ny or iz >= nz:
					break
				if grid[(iz * ny + iy) * nx + ix] != 0:
					shut += 1.0 - 0.6 * float(s) / float(ns)
					break
		var ao := clampf(1.0 - shut / 7.0 * 1.25, 0.0, 1.0)
		var edge := 0.5 if on_sharp[w] != 0 else clampf(0.5 - (turn[w] / float(maxi(cnt[w], 1))) * EDGE_GAIN, 0.0, 1.0)
		out_w[w * 2] = int(ao * 255.0)
		out_w[w * 2 + 1] = int(edge * 255.0)
	var out := PackedByteArray()
	out.resize(n * 2)
	for i in n:
		var w := weld_of[i]
		out[i * 2] = out_w[w * 2]
		out[i * 2 + 1] = out_w[w * 2 + 1]
	out.append_array(codes)
	return out
