extends RefCounted
## Skins that run into each other: a body put together from overlapping parts (a torso, a neck, a skull, legs) made to
## look grown in one piece. Where one part's skin nears another's, both are drawn out into a fillet - a smooth union's -
## and their normals are turned to the same way, so no crease and no seam of light shows where they meet; the parts stay
## parts (a leg still turns on its pivot, its root inside the body as before).
##   run(parts, reach)   - parts: [{v, n (PackedVector3Array, one space), k (how far its blend reaches), hold (optional:
##     1 a vertex left as it is)}...]: v and n rewritten. Any thread. No class_name (loaded by path - live code).
## The other part's surface near a point is told from its own vertices: planes on them weighed by nearness (no grid, no
## engine query - a worker's few thousand points).


static func run(parts: Array) -> void:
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
		var out := PackedFloat32Array()   # (how far each is drawn out already: the farthest of its joins', not their sum)
		out.resize(v.size())
		for e: Array in near:
			var k: float = e[1]
			var box: AABB = e[2]
			var bv := PackedVector3Array()   # (the other's points about where the two meet)
			var bn := PackedVector3Array()
			var mine := (boxes[a] as AABB).grow(k * 1.5)
			var ov: PackedVector3Array = parts[e[0]]["v"]
			var on_n: PackedVector3Array = parts[e[0]]["n"]
			for j in ov.size():
				if mine.has_point(ov[j]):
					bv.append(ov[j])
					bn.append(on_n[j])
			if bv.size() < 3:
				continue
			var eps := k * k * 0.02
			for i in v.size():
				var p := v[i]
				if not box.has_point(p):
					continue
				# (the other's surface about here: how far, which way it faces)
				var sw := 0.0
				var sd := 0.0
				var sn := Vector3.ZERO
				var best := INF
				for j in bv.size():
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
				var dist := sd / sw
				if absf(dist) >= k or sn.length_squared() < 1e-12:
					continue
				var h := (k - absf(dist)) / k
				var t := 0.5 - 0.5 * dist / k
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
		made.append([v2, n2])
	for a in parts.size():
		if made[a] != null:
			parts[a]["v"] = made[a][0]
			parts[a]["n"] = made[a][1]


## A mesh of several closed skins in one (`v`, `n`, its triangles `idx`): its pieces told apart by their triangles, the
## big ones (over `least` points) grown into each other - `share` of the thinner one's thickness, `most` at
## the most. -> [v, n].
static func mesh(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, share := 0.3, least := 60, most := INF) -> Array:
	# (points at one place - a seam's two sides - are one: its skin never opens there)
	var one := {}
	var at := PackedInt32Array()
	at.resize(v.size())
	var uv := PackedVector3Array()
	var un := PackedVector3Array()
	for i in v.size():
		var key := Vector3i((v[i] * 20000.0).round())
		if not one.has(key):
			one[key] = uv.size()
			uv.append(v[i])
			un.append(n[i])
		else:
			un[one[key]] += n[i]
		at[i] = one[key]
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
		if p.size() < least:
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
		parts.append({"v": pv, "n": pn, "k": minf(float(s[1]) * share, most)})
		who.append(p)
	run(parts)
	var turned := {}
	for j in parts.size():
		var p: PackedInt32Array = who[j]
		for i in p.size():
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
	return [v, n]
