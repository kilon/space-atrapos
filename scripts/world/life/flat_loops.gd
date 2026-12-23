extends RefCounted
## Flat walls' cages kept to the fewest faces (Edit mode - town_ec.gd's record): the lines that only cut one flat face in
## two are taken out whole - a line across a wall and on round its corners - as long as every face it cuts is one flat
## face of one colour and material on both sides, and the points it takes away are no corner of anything else. What's
## drawn doesn't change: the same planes, colours and outlines, only fewer pieces. Plain data, any thread.
## No class name: loaded by path.

const GRID := 1e4         # points one within 0.1 mm
const FLAT := 0.99999     # the two faces' normals alike
const STRAIGHT := 0.99999 # the sides going on through a point that's taken out
const PASSES := 8


## Flat quads `quads` ([p0..p3, n0..n3, colour, material] each) with the needless lines taken out; `pinned`: {grid point:
## true} - points of other faces (round, corner-coloured), left where they are.
static func run(quads: Array, pinned: Dictionary) -> Array:
	var q := quads
	for k in PASSES:
		var n := q.size()
		q = _pass(q, pinned)
		if q.size() == n:
			break
	return q


## Flat triangles `tris` ([a, b, c, normal, colour, material] each) two by two into quads where two of one plane, colour
## and material share a side and make a four-cornered face, the squarest pairs first -> [quads (run's), triangles left].
static func pair(tris: Array) -> Array:
	var sides := {}
	for i in tris.size():
		for c in 3:
			var a := key(tris[i][c])
			var b := key(tris[i][(c + 1) % 3])
			var k := [a, b] if a < b else [b, a]
			(sides.get_or_add(k, []) as Array).append([i, c])
	var can: Array = []   # [how square, first, second, quad]
	for k in sides:
		var r: Array = sides[k]
		if r.size() != 2 or r[0][0] == r[1][0]:
			continue
		var s: Array = tris[r[0][0]]
		var t: Array = tris[r[1][0]]
		if s[4] != t[4] or s[5] != t[5] or (s[3] as Vector3).dot(t[3]) < FLAT:
			continue
		var c: int = r[0][1]
		var q := [s[(c + 2) % 3], s[c], t[(int(r[1][1]) + 2) % 3], s[(c + 1) % 3]]
		var n: Vector3 = s[3]
		var least := 1.0
		var way := 0.0
		for j in 4:
			var u: Vector3 = ((q[j] as Vector3) - q[(j + 3) % 4]).normalized()
			var v: Vector3 = ((q[(j + 1) % 4] as Vector3) - q[j]).normalized()
			var x := u.cross(v).dot(n)
			if j == 0:
				way = signf(x)
			least = minf(least, x * way)
		if least > 0.05 and whole(q[0], q[1], q[2], q[3]):
			can.append([least, r[0][0], r[1][0], q + [n, n, n, n, s[4], s[5]]])
	can.sort_custom(func(a, b): return a[0] > b[0])
	var used := {}
	var out: Array = []
	for e: Array in can:
		if not used.has(e[1]) and not used.has(e[2]):
			used[e[1]] = true
			used[e[2]] = true
			out.append(e[3])
	var left: Array = []
	for i in tris.size():
		if not used.has(i):
			left.append(tris[i])
	return [out, left]


## Four corners, no two one point.
static func whole(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> bool:
	var k := [key(a), key(b), key(c), key(d)]
	return k[0] != k[1] and k[0] != k[2] and k[0] != k[3] and k[1] != k[2] and k[1] != k[3] and k[2] != k[3]


static func key(p: Vector3) -> Vector3i:
	return Vector3i((p * GRID).round())


static func _pass(quads: Array, pinned: Dictionary) -> Array:
	var ids := {}                      # grid point -> id
	var P: PackedVector3Array = []
	var F: Array = []                  # face -> its four point ids
	var pin := {}
	var sides := {}                    # Vector2i(low, high) -> [face, side, face, side ...]
	var uses: PackedInt32Array = []    # point -> faces round it
	for fi in quads.size():
		var f := PackedInt32Array()
		for c in 4:
			var kp := key(quads[fi][c])
			if not ids.has(kp):
				ids[kp] = P.size()
				P.append(quads[fi][c])
				uses.append(0)
				if pinned.has(kp):
					pin[ids[kp]] = true
			f.append(ids[kp])
		F.append(f)
		for c in 4:
			uses[f[c]] += 1
			var a := f[c]
			var b := f[(c + 1) % 4]
			(sides.get_or_add(Vector2i(mini(a, b), maxi(a, b)), []) as Array).append_array([fi, c])
	var dead := {}     # faces merged away
	var held := {}     # faces changed this pass: their lines again next pass
	var seen := {}
	var out_of := {}   # face -> its new quad
	for s: Vector2i in sides:
		if seen.has(s) or not _cuts(quads, sides[s], P, F):
			continue
		var line: Array = [s]          # the whole line, side by side
		var ok := true
		var closed := false
		for way in 2:
			var at := s.y if way == 0 else s.x
			var cur := s
			while ok and not closed:
				var nx := _next(cur, at, sides, F, uses, pin)
				if nx.x == -2:
					ok = false
				if nx.x < 0:
					break
				if nx == s:
					closed = true
					break
				if not _cuts(quads, sides[nx], P, F) or line.size() > 4096:
					ok = false
					break
				line.append(nx)
				at = nx.y if at == nx.x else nx.x
				cur = nx
			if closed or not ok:
				break
		for x: Vector2i in line:
			seen[x] = true
		if ok:
			var mine := {}
			for x: Vector2i in line:   # (a face on the line twice, or changed already this pass: the next one's)
				for k in [0, 2]:
					var fi: int = sides[x][k]
					if held.has(fi) or mine.has(fi):
						ok = false
					mine[fi] = true
		if not ok:
			continue
		for x: Vector2i in line:
			var r: Array = sides[x]
			var fa: int = r[0]
			var fb: int = r[2]
			var qa: Array = quads[fa]
			var qb: Array = quads[fb]
			var ca: int = r[1]
			var cb: int = r[3]
			var nq: Array = qa.duplicate()   # (a's far side kept, its side on the line moved out to b's far side)
			var a_on_b := 0 if F[fa][ca] == F[fb][cb] else 1
			var b0 := (cb + (3 if a_on_b == 0 else 2)) % 4   # (b's far corner on the side a's corner ca goes on along)
			var b1 := (cb + (2 if a_on_b == 0 else 3)) % 4
			nq[ca] = qb[b0]
			nq[4 + ca] = qb[4 + b0]
			nq[(ca + 1) % 4] = qb[b1]
			nq[4 + (ca + 1) % 4] = qb[4 + b1]
			out_of[fa] = nq
			dead[fb] = true
			held[fa] = true
			held[fb] = true
	if dead.is_empty():
		return quads
	var out: Array = []
	for fi in quads.size():
		if not dead.has(fi):
			out.append(out_of.get(fi, quads[fi]))
	return out


## Whether side record `r` only cuts one flat face in two: two faces, one plane, one colour and material, the sides
## across it straight on.
static func _cuts(quads: Array, r: Array, P: PackedVector3Array, F: Array) -> bool:
	if r.size() != 4 or r[0] == r[2]:
		return false
	var qa: Array = quads[r[0]]
	var qb: Array = quads[r[2]]
	if qa[8] != qb[8] or qa[9] != qb[9] or (qa[4] as Vector3).dot(qb[4]) < FLAT:
		return false
	var fa: PackedInt32Array = F[r[0]]
	var fb: PackedInt32Array = F[r[2]]
	var ca: int = r[1]
	var cb: int = r[3]
	var same := fa[ca] == fb[cb]
	for e in 2:
		var on := P[fa[(ca + e) % 4]]
		var far_a := P[fa[(ca + (3 if e == 0 else 2)) % 4]]
		var kb := (cb + e) % 4 if same else (cb + 1 - e) % 4
		var far_b := P[fb[(kb + 3) % 4 if kb == cb else (kb + 1) % 4]]
		var da := on - far_a
		var db := far_b - on
		if da.length_squared() < 1e-10 or db.length_squared() < 1e-10 or da.normalized().dot(db.normalized()) < STRAIGHT:
			return false
	return true


## The side the line goes on by at point `at` of side `s`: (-1, 0) where it ends (the faces' own rim), (-2, 0) where it
## can't be taken out (another corner's point).
static func _next(s: Vector2i, at: int, sides: Dictionary, F: Array, uses: PackedInt32Array, pin: Dictionary) -> Vector2i:
	if pin.has(at):
		return Vector2i(-2, 0)
	if uses[at] == 2:
		return Vector2i(-1, 0)
	if uses[at] != 4:
		return Vector2i(-2, 0)
	# (the side at `at` that belongs to neither face of s, with two faces)
	var r: Array = sides[s]
	var beyond := {}
	for k in [0, 2]:
		var f: PackedInt32Array = F[r[k]]
		var c := f.find(at)
		for o in [f[(c + 1) % 4], f[(c + 3) % 4]]:
			var e := Vector2i(mini(at, o), maxi(at, o))
			if e == s:
				continue
			var re: Array = sides[e]
			if re.size() != 4:
				return Vector2i(-2, 0)
			var g: int = re[2] if re[0] == r[k] else re[0]
			var gf: PackedInt32Array = F[g]
			var gc := gf.find(at)
			for o2 in [gf[(gc + 1) % 4], gf[(gc + 3) % 4]]:
				if o2 != o:
					var e2 := Vector2i(mini(at, o2), maxi(at, o2))
					beyond[e2] = int(beyond.get(e2, 0)) + 1
	if beyond.size() == 1 and beyond.values()[0] == 2:
		return beyond.keys()[0]
	return Vector2i(-2, 0)
