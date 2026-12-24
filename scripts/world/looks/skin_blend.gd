extends RefCounted
## Skins that run into each other: a body put together from overlapping parts (a torso, a neck, a skull, legs) made to
## look grown in one piece. Where one part's skin nears another's, both are drawn out into a fillet - a smooth union's -
## and their normals are turned to the same way, so no crease and no seam of light shows where they meet; the parts stay
## parts (a leg still turns on its pivot, its root inside the body as before).
##   run(parts, reach)   - parts: [{v, n (PackedVector3Array, one space), k (how far its blend reaches), hold (optional:
##     1 a vertex left as it is), c (optional: its colours, run into the
##     other's where both are plain, alpha 1), j (optional: given back, how near a join each point is, 0 .. 1 - where a skin's
##     texture must be the same on both)}...]: v, n and c rewritten. Any thread. No class_name (loaded by path - live code).
## The other part's surface near a point is told from its own vertices: planes on them weighed by nearness (no grid, no
## engine query - a worker's few thousand points). The heavy parts are the native code's
## where it's there (AtrBlend, native/src/blend.cpp: the same to the last bit - tests/test_native_blend.gd).

const NATIVE := preload("res://scripts/core/native.gd")
static var native := true   # (false: the scripts' own - the test compares them)


static func _nat() -> RefCounted:
	return NATIVE.make(&"AtrBlend") if native else null


static func run(parts: Array) -> void:
	var nat := _nat()
	if nat:
		var got: Array = nat.run(parts.map(func(p: Dictionary) -> Array: return [p["v"], p["n"], float(p["k"]), PackedColorArray(p.get("c", PackedColorArray()))]))
		for a in parts.size():
			if got[a] == null:
				continue
			parts[a]["v"] = got[a][0]
			parts[a]["n"] = got[a][1]
			if parts[a].has("c"):
				parts[a]["c"] = got[a][2]
			parts[a]["in"] = got[a][4]
			if parts[a].has("j"):
				parts[a]["j"] = got[a][3]
		return
	var boxes: Array = []
	for p: Dictionary in parts:
		var b := AABB()
		var v: PackedVector3Array = p["v"]
		if not v.is_empty():
			b = AABB(v[0], Vector3.ZERO)
			for q in v:
				b = b.expand(q)
		boxes.append(b)
	var made: Array = []
	for a in parts.size():
		var v: PackedVector3Array = parts[a]["v"]
		var n: PackedVector3Array = parts[a]["n"]
		var near: Array = []
		for b in parts.size():
			var k := minf(float(parts[a]["k"]), float(parts[b]["k"]))
			if b != a and k > 0.0 and (boxes[b] as AABB).grow(k).intersects(boxes[a]):
				near.append([b, k, (boxes[b] as AABB).grow(k)])
		if near.is_empty():
			made.append(null)
			continue
		var v2 := v.duplicate()
		var n2 := n.duplicate()
		var c2: PackedColorArray = (parts[a].get("c", PackedColorArray()) as PackedColorArray).duplicate()
		var buried := PackedByteArray()   # (1: a point well inside another piece - never seen)
		buried.resize(v.size())
		var j2 := PackedFloat32Array()
		j2.resize(v.size())
		var out := PackedFloat32Array()   # (how far each is drawn out already: the farthest of its joins', not their sum)
		out.resize(v.size())
		for e: Array in near:
			var k: float = e[1]
			var box: AABB = e[2]
			var bv := PackedVector3Array()   # (the other's points about where the two meet)
			var bn := PackedVector3Array()
			var mine := (boxes[a] as AABB).grow(k * 1.5)
			var bc := PackedColorArray()
			var oc: PackedColorArray = parts[e[0]].get("c", PackedColorArray()) if not c2.is_empty() else PackedColorArray()
			var ov: PackedVector3Array = parts[e[0]]["v"]
			var on_n: PackedVector3Array = parts[e[0]]["n"]
			for j in ov.size():
				if mine.has_point(ov[j]):
					bv.append(ov[j])
					bn.append(on_n[j])
					if not oc.is_empty():
						bc.append(oc[j])
			if bv.size() < 3:
				continue
			var eps := k * k * 0.02
			var cells := _cells(bv, k * 1.4)
			var about := {}
			for i in v.size():
				var p := v[i]
				if not box.has_point(p):
					continue
				var by_me := _about(p, cells, k * 1.4, about)
				if by_me.is_empty():
					continue
				# (the other's surface about here: how far, which way it faces)
				var sw := 0.0
				var sd := 0.0
				var sn := Vector3.ZERO
				var sc := Color(0, 0, 0, 0)
				var best := INF
				for j in by_me:
					var d := p - bv[j]
					var r := d.length_squared()
					if r < best:
						best = r
					if r > best * 9.0 + eps:
						continue
					var w := 1.0 / (r + eps)
					w *= w
					sw += w
					sd += w * d.dot(bn[j])
					sn += w * bn[j]
					if not bc.is_empty():
						sc += bc[j] * w
				var dist := sd / sw
				if dist < -k * 0.3 and best < dist * dist * 1.96:
					buried[i] = 1
				if absf(dist) >= k or sn.length_squared() < 1e-12:
					continue
				# (past the other's end its planes run on, its skin doesn't: let go of by how far it truly is)
				var by := 1.0 - smoothstep(k * 0.7, k * 1.4, sqrt(best))
				if by <= 0.0:
					continue
				var h := (k - absf(dist)) / k * by
				var t := (0.5 - 0.5 * dist / k) * by
				j2[i] = maxf(j2[i], clampf(h * 1.6, 0.0, 1.0))
				if not bc.is_empty() and sc.a / sw > 0.99 and c2[i].a > 0.99:
					c2[i] = c2[i].lerp(sc / sw, clampf(t, 0.0, 0.5))
				var on := sn.normalized()
				var dir := n2[i].lerp(on, t)
				if dir.length_squared() < 1e-4:
					continue
				dir = dir.normalized()
				# (facing away from each other - a thin edge, a tip: only its light)
				var far := h * h * k * 0.25 * clampf(n[i].dot(on) + 1.0, 0.0, 1.0)
				if far > out[i]:
					v2[i] += dir * (far - out[i])
					out[i] = far
				n2[i] = dir
		made.append([v2, n2, c2, j2, buried])
	for a in parts.size():
		if made[a] != null:
			parts[a]["v"] = made[a][0]
			parts[a]["n"] = made[a][1]
			if parts[a].has("c"):
				parts[a]["c"] = made[a][2]
			parts[a]["in"] = made[a][4]
			if parts[a].has("j"):
				parts[a]["j"] = made[a][3]


## The points `bv` by the cell (`size` wide) each lies in: only those near a place are asked about it.
static func _cells(bv: PackedVector3Array, size: float) -> Dictionary:
	var out := {}
	for j in bv.size():
		var c := Vector3i((bv[j] / size).floor())
		if not out.has(c):
			out[c] = PackedInt32Array()
		out[c].append(j)
	return out


## Those of `cells` in the cells about `p` (kept in `about`: the next place there asks for nothing).
static func _about(p: Vector3, cells: Dictionary, size: float, about: Dictionary) -> PackedInt32Array:
	var c := Vector3i((p / size).floor())
	if about.has(c):
		return about[c]
	var got := PackedInt32Array()
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var q := c + Vector3i(x, y, z)
				if cells.has(q):
					got.append_array(cells[q])
	about[c] = got
	return got


## About how far `p` is from the skin told by points `bv`, `bn`.
static func _off(p: Vector3, bv: PackedVector3Array, bn: PackedVector3Array, eps: float, near: PackedInt32Array) -> float:
	if near.is_empty():
		return INF
	var sw := 0.0
	var sd := 0.0
	var best := INF
	for j in near:
		var d := p - bv[j]
		var r := d.length_squared()
		if r < best:
			best = r
		if r > best * 9.0 + eps:
			continue
		var w := 1.0 / (r + eps)
		w *= w
		sw += w
		sd += w * d.dot(bn[j])
	return maxf(absf(sd / sw), sqrt(best) * 0.5)


## The skins `parts` (as run()'s, with "idx" its triangles) made finer about their joins, so the fillet run() draws has
## points to bend at: an edge near another's skin, longer than a share of the blend's reach, is halved - on both sides of
## it alike (no gaps) - `times` over. -> for each part its new points, [each the two it lies between]...: [[a, b]...] and "idx".
const FINE := 0.55   # (of the reach: no edge longer than this in a join)
static func refine(parts: Array, times := 2) -> Array:
	var nat := _nat()
	if nat:
		return (nat.refine(parts.map(func(p: Dictionary) -> Array: return [p["v"], p["n"], float(p["k"]), p["idx"]]), times, FINE) as Array).map(func(e: Array) -> Dictionary:
			var two: PackedInt32Array = e[0]
			var ends: Array = []
			for i in range(0, two.size(), 2):
				ends.append([two[i], two[i + 1]])
			return {"born": ends, "idx": e[1]})
	var boxes: Array = []
	for p: Dictionary in parts:
		var v: PackedVector3Array = p["v"]
		var b := AABB(v[0], Vector3.ZERO) if not v.is_empty() else AABB()
		for q in v:
			b = b.expand(q)
		boxes.append(b)
	var src: Array = parts.map(func(p): return [p["v"], p["n"]])   # (told by the skins as they came)
	var out: Array = []
	for a in parts.size():
		var v: PackedVector3Array = (parts[a]["v"] as PackedVector3Array).duplicate()
		var idx: PackedInt32Array = parts[a]["idx"]
		var born: Array = []
		var others: Array = []   # [box, reach, points, normals]
		for b in parts.size():
			var k := minf(float(parts[a]["k"]), float(parts[b]["k"]))
			if b == a or k <= 0.0 or not (boxes[b] as AABB).grow(k).intersects(boxes[a]):
				continue
			var mine := (boxes[a] as AABB).grow(k * 1.5)
			var bv := PackedVector3Array()
			var bn := PackedVector3Array()
			for j in (src[b][0] as PackedVector3Array).size():
				if mine.has_point(src[b][0][j]):
					bv.append(src[b][0][j])
					bn.append(src[b][1][j])
			if bv.size() >= 3:
				others.append([(boxes[b] as AABB).grow(k), k, bv, bn, _cells(bv, k * 2.0), {}])
		var offs := {}   # (a point's: how deep it lies in a join - its reach there, 0 in none)
		var reach := func(p: Vector3) -> float:
			var key := Vector3i((p * 20000.0).round())
			if offs.has(key):
				return offs[key]
			var most := 0.0
			for o: Array in others:
				if (o[0] as AABB).has_point(p) and absf(_off(p, o[2], o[3], float(o[1]) * float(o[1]) * 0.02, _about(p, o[4], float(o[1]) * 2.0, o[5]))) < float(o[1]):
					most = maxf(most, o[1]) if most == 0.0 else minf(most, o[1])
			offs[key] = most
			return most
		for turn in (times if not others.is_empty() else 0):
			var mids := {}
			var mid := func(i: int, j: int) -> int:
				var e := Vector2i(mini(i, j), maxi(i, j))
				if mids.has(e):
					return mids[e]
				var at := -1
				var p := v[i]
				var q := v[j]
				var ln := p.distance_to(q)
				var r := maxf(reach.call(p), reach.call(q))
				if r == 0.0 and ln > 0.0:   # (a long edge, its middle in the join)
					r = reach.call((p + q) * 0.5)
				if r > 0.0 and ln > r * FINE:
					at = v.size()
					v.append((p + q) * 0.5)
					born.append([i, j])
				mids[e] = at
				return at
			var next := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var i0 := idx[t]
				var i1 := idx[t + 1]
				var i2 := idx[t + 2]
				var m := [mid.call(i0, i1), mid.call(i1, i2), mid.call(i2, i0)]
				var c := [i0, i1, i2]
				var cut := int(m[0] >= 0) + int(m[1] >= 0) + int(m[2] >= 0)
				if cut == 0:
					next.append_array(PackedInt32Array(c))
				elif cut == 3:
					next.append_array(PackedInt32Array([i0, m[0], m[2], m[0], i1, m[1], m[2], m[1], i2, m[0], m[1], m[2]]))
				elif cut == 1:
					var s := 0 if m[0] >= 0 else (1 if m[1] >= 0 else 2)
					next.append_array(PackedInt32Array([c[s], m[s], c[(s + 2) % 3], m[s], c[(s + 1) % 3], c[(s + 2) % 3]]))
				else:   # (two cut: the corner between them off, the rest in two)
					var s := 0 if m[0] < 0 else (1 if m[1] < 0 else 2)   # (the whole edge: c[s] - c[s+1])
					var x: int = c[s]
					var y: int = c[(s + 1) % 3]
					var z: int = c[(s + 2) % 3]
					var yz: int = m[(s + 1) % 3]
					var zx: int = m[(s + 2) % 3]
					next.append_array(PackedInt32Array([z, zx, yz, x, y, yz, x, yz, zx]))
			if next.size() == idx.size():
				break
			idx = next
		out.append({"born": born, "idx": idx})
	return out


## A whole surface's arrays `arr` of several closed skins, its big pieces grown into each other as mesh() does it - and
## finer about their joins first (refine), so what's low in triangles bends there too; `tint`: their colours run into each
## other as well; `off`: 1 a point of a piece left out (a belt, hair - no skin). New points are put after the old ones, everything they carry between their two ends'.
static func grown(arr: Array, share := 0.3, least := 60, most := INF, tint := false, off := PackedByteArray(), times := 2) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var got := _pieces(v, n, idx, share, least, most, PackedColorArray(), off)
	var group := {}   # (a welded point's piece)
	for j in (got["who"] as Array).size():
		for i: int in got["who"][j]:
			group[i] = j
	var at: PackedInt32Array = got["at"]
	var parts: Array = []
	for p: Dictionary in got["parts"]:
		parts.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "k": p["k"], "idx": PackedInt32Array(), "own": PackedInt32Array()})
	var put := {}   # (a point of the surface: its place in its piece)
	var rest := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var g: int = group.get(at[idx[t]], -1)
		if g < 0:
			rest.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
			continue
		var pt: Dictionary = parts[g]
		for q in 3:
			var i := idx[t + q]
			if not put.has(i):
				put[i] = pt["v"].size()
				pt["v"].append(v[i])
				pt["n"].append(n[i])
				pt["own"].append(i)
			pt["idx"].append(put[i])
	var pairs := PackedInt32Array()   # (each new point's two ends, in the surface's points)
	var made: Array = refine(parts, times)
	for j in parts.size():
		var own: PackedInt32Array = parts[j]["own"]
		for e: Array in made[j]["born"]:
			own.append(v.size() + pairs.size() / 2)
			pairs.append(own[e[0]])
			pairs.append(own[e[1]])
		for i in made[j]["idx"] as PackedInt32Array:
			rest.append(own[i])
	arr[Mesh.ARRAY_INDEX] = rest
	if not pairs.is_empty():
		_between(arr, v.size(), pairs)
	v = arr[Mesh.ARRAY_VERTEX]
	n = arr[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if tint and arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	if not off.is_empty():
		off = off.duplicate()
		for q in range(0, pairs.size(), 2):
			off.append(off[pairs[q]])
	var bl := mesh(v, n, rest, share, least, most, c, off)
	arr[Mesh.ARRAY_VERTEX] = bl[0]
	arr[Mesh.ARRAY_NORMAL] = bl[1]
	if not c.is_empty():
		arr[Mesh.ARRAY_COLOR] = bl[2]
		var near := PackedVector2Array()   # (UV2.x: how near a join - the skin's texture there laid over the whole body, not round each part: no seam)
		near.resize(v.size())
		for i in v.size():
			near[i].x = bl[3][i]
		arr[Mesh.ARRAY_TEX_UV2] = near


## Every array of `arr` (of `count` points) longer by a point for each of `pairs`, halfway between its two.
static func _between(arr: Array, count: int, pairs: PackedInt32Array) -> void:
	for k in arr.size():
		if arr[k] == null or k == Mesh.ARRAY_INDEX or k == Mesh.ARRAY_BONES or k == Mesh.ARRAY_WEIGHTS:
			continue
		var a: Variant = arr[k]
		var w: int = a.size() / count
		for q in range(0, pairs.size(), 2):
			var i := pairs[q] * w
			var j := pairs[q + 1] * w
			if k == Mesh.ARRAY_NORMAL:
				var m: Vector3 = a[i] + a[j]
				a.append(m.normalized() if m.length_squared() > 1e-6 else a[i])
			elif k == Mesh.ARRAY_TANGENT:
				var tn := Vector3(a[i] + a[j], a[i + 1] + a[j + 1], a[i + 2] + a[j + 2]).normalized()
				a.append_array([tn.x, tn.y, tn.z, a[i + 3]])
			else:
				for o in w:
					a.append((a[i + o] + a[j + o]) * 0.5)
		arr[k] = a
	if arr[Mesh.ARRAY_BONES] == null:
		return
	var bones: PackedInt32Array = PackedInt32Array(arr[Mesh.ARRAY_BONES])
	var ws: PackedFloat32Array = PackedFloat32Array(arr[Mesh.ARRAY_WEIGHTS])
	var w := bones.size() / count
	for q in range(0, pairs.size(), 2):   # (the bones of both, the strongest kept)
		var sum := {}
		for e: int in [pairs[q], pairs[q + 1]]:
			for o in w:
				if ws[e * w + o] > 0.0:
					sum[bones[e * w + o]] = float(sum.get(bones[e * w + o], 0.0)) + ws[e * w + o]
		var by: Array = sum.keys()
		by.sort_custom(func(x, y): return sum[x] > sum[y] if sum[x] != sum[y] else x < y)
		by.resize(mini(by.size(), w))
		var all := 0.0
		for b: int in by:
			all += sum[b]
		for o in w:
			bones.append(by[o] if o < by.size() else 0)
			ws.append(sum[by[o]] / all if o < by.size() else 0.0)
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = ws


## A mesh of several closed skins in one (`v`, `n`, its triangles `idx`): its pieces told apart by their triangles, the
## big ones (over `least` points) grown into each other - `share` of the thinner one's thickness, `most` at
## the most; `c` their colours, run into each other too when given. -> [v, n, c, how near a join each point is].
static func mesh(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, share := 0.3, least := 60, most := INF, c := PackedColorArray(), off := PackedByteArray()) -> Array:
	var got := _pieces(v, n, idx, share, least, most, c, off)
	var at: PackedInt32Array = got["at"]
	var uv: PackedVector3Array = got["v"]
	var un: PackedVector3Array = got["n"]
	var parts: Array = got["parts"]
	var who: Array = got["who"]
	run(parts)
	var turned := {}
	var dyed := {}
	var close := PackedFloat32Array()
	close.resize(uv.size())
	for j in parts.size():
		var p: PackedInt32Array = who[j]
		for i in p.size():
			if parts[j].has("c"):
				dyed[p[i]] = parts[j]["c"][i]
			if not (parts[j]["j"] as PackedFloat32Array).is_empty():
				close[p[i]] = parts[j]["j"][i]
			var was := un[p[i]].normalized()
			var now: Vector3 = parts[j]["n"][i]
			uv[p[i]] = parts[j]["v"][i]
			if not now.is_equal_approx(was):
				turned[p[i]] = [was, now]
	for i in v.size():
		v[i] = uv[at[i]]
		var e: Variant = turned.get(at[i])
		if e != null and n[i].dot(e[0]) > 0.6:
			n[i] = e[1]
		if dyed.has(at[i]) and c[i].a > 0.99:
			c[i] = dyed[at[i]]
	var joins := PackedFloat32Array()
	joins.resize(v.size())
	for i in v.size():
		joins[i] = close[at[i]]
	return [v, n, c, joins]


## The pieces of mesh()'s, told apart: {"at": each point's place among the welded, "v", "n": those, "parts": run()'s, "who":
## each part's welded points}.
static func _pieces(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, share: float, least: int, most: float, c := PackedColorArray(), off := PackedByteArray()) -> Dictionary:
	# (points at one place - a seam's two sides - are one: its skin never opens there)
	var one := {}
	var at := PackedInt32Array()
	at.resize(v.size())
	var uv := PackedVector3Array()
	var un := PackedVector3Array()
	var none := {}
	var uc := PackedColorArray()
	for i in v.size():
		var key := Vector3i((v[i] * 20000.0).round())
		if not one.has(key):
			one[key] = uv.size()
			uv.append(v[i])
			un.append(n[i])
			if not c.is_empty():
				uc.append(c[i])
		else:
			un[one[key]] += n[i]
		at[i] = one[key]
		if not off.is_empty() and off[i]:
			none[one[key]] = true
	var root := PackedInt32Array(range(uv.size()))
	for t in range(0, idx.size(), 3):
		var a := at[idx[t]]
		while root[a] != a:
			root[a] = root[root[a]]
			a = root[a]
		for q in 2:
			var b := at[idx[t + 1 + q]]
			while root[b] != b:
				root[b] = root[root[b]]
				b = root[b]
			root[b] = a
	var pieces := {}
	for i in uv.size():
		var r := i
		while root[r] != r:
			r = root[r]
		if not pieces.has(r):
			pieces[r] = PackedInt32Array()
		pieces[r].append(i)
	var parts: Array = []
	var who: Array = []
	for p: PackedInt32Array in pieces.values():
		if p.size() < least or none.has(p[0]):
			continue
		var pv := PackedVector3Array()
		var pn := PackedVector3Array()
		var box := AABB(uv[p[0]], Vector3.ZERO)
		for i in p:
			pv.append(uv[i])
			pn.append(un[i].normalized())
			box = box.expand(uv[i])
		var s := [box.size.x, box.size.y, box.size.z]
		s.sort()
		parts.append({"v": pv, "n": pn, "k": minf(float(s[1]) * share, most), "j": PackedFloat32Array()})
		if not c.is_empty():
			var pc := PackedColorArray()
			for i in p:
				pc.append(uc[i])
			parts[-1]["c"] = pc
		who.append(p)
	return {"at": at, "v": uv, "n": un, "parts": parts, "who": who}


## The way each point of a body's skins (`parts`: run()'s, after it) faces, smoothed over the whole of it - what lies
## within `reach` and faces about the same way, whichever piece it's on: {one PackedVector3Array a part}. What paints a
## skin by the way it faces (a back's colour, a pale belly, the lie of its hairs) takes this, so its edges run on over a join.
static func facing(parts: Array, reach: float) -> Array:
	var nat := _nat()
	if nat:
		return nat.facing(parts.map(func(p: Dictionary) -> Array: return [p["v"], p["n"], p.get("in", PackedByteArray())]), reach)
	var cell := maxf(reach * 0.6, 1e-4)
	var bins := {}   # (a place's skin, by the side it faces: [the way, where, how many])
	for p: Dictionary in parts:
		var v: PackedVector3Array = p["v"]
		var n: PackedVector3Array = p["n"]
		var hid: PackedByteArray = p.get("in", PackedByteArray())
		for i in v.size():
			if not hid.is_empty() and hid[i] == 1:
				continue
			var at := Vector3i((v[i] / cell).floor())
			var ax := n[i].abs().max_axis_index()
			var side := ax * 2 + (1 if n[i][ax] < 0.0 else 0)
			if not bins.has(at):
				bins[at] = {}
			var e: Dictionary = bins[at]
			if e.has(side):
				e[side][0] += n[i]
				e[side][1] += v[i]
				e[side][2] += 1
			else:
				e[side] = [n[i], v[i], 1]
	var near := {}   # (each place's own and its neighbours')
	for at: Vector3i in bins:
		for e: Array in (bins[at] as Dictionary).values():
			e[0] = (e[0] as Vector3).normalized()
			e[1] = (e[1] as Vector3) / e[2]
	var out: Array = []
	var soft := 1.0 / (reach * reach * 0.5)
	for p: Dictionary in parts:
		var v: PackedVector3Array = p["v"]
		var n: PackedVector3Array = p["n"]
		var s := PackedVector3Array()
		s.resize(v.size())
		for i in v.size():
			var at := Vector3i((v[i] / cell).floor())
			if not near.has(at):
				var l: Array = []
				for x in range(-2, 3):
					for y in range(-2, 3):
						for z in range(-2, 3):
							var q := at + Vector3i(x, y, z)
							if bins.has(q):
								l.append_array((bins[q] as Dictionary).values())
				near[at] = l
			var sum := n[i] * 0.05
			for e: Array in near[at]:
				var f: float = n[i].dot(e[0]) + 0.2
				if f > 0.0:
					sum += (e[0] as Vector3) * (f * exp(-v[i].distance_squared_to(e[1]) * soft))
			s[i] = sum.normalized()
		out.append(s)
	return out
