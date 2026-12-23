extends TestCase
## The ground's geomorph (CosmosPlanet): every terrain vertex carries where its
## parent level has the ground at the same point (on the parent's own triangles)
## and the normal there; the terrain shader slides it there by its distance from
## the camera. Fully morphed a child patch is its parent to the millimetre (no pop
## when it splits or merges); the patch you stand on is unmorphed (you walk on the
## true ground); where patches of different levels meet the ground has no cracks;
## the same every time.

var _old_system := ""
const V := CosmosPlanet.PATCH + 1


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)


func teardown() -> void:
	Galaxy.current_system = _old_system


func _planet() -> CosmosPlanet:
	var rec := {}
	for r in Cosmos.planet_records(Galaxy.HOME):
		if str(r.get("type", "")) == "ocean":
			rec = r
			break
	var pl := CosmosPlanet.new()
	pl.rec = rec
	pl.shape = PlanetShape.of(rec, false)
	pl.radius = pl.shape.radius
	pl.max_level = clampi(ceili(log(2.0 * pl.radius / CosmosPlanet.MIN_PATCH_M) / log(2.0)), 3, 12)
	pl._set_k(CosmosPlanet.split_k(1.0))
	return pl


## A patch built here and now (as a worker would).
func _patch(pl: CosmosPlanet, face: int, a0: float, b0: float, span: float, level: int, parent: CosmosPlanet.Patch) -> CosmosPlanet.Patch:
	var p := CosmosPlanet.Patch.new()
	p.face = face
	p.level = level
	p.a0 = a0
	p.b0 = b0
	p.span = span
	p.parent = parent
	pl._place(p)
	pl._build(p, face, a0, b0, span, p.centre, pl._parent_of(p))
	p.mid = Vector3(p.rad_new.x, p.rad_new.y, p.rad_new.z)
	p.rad = p.rad_new.w
	return p


func _kids(pl: CosmosPlanet, p: CosmosPlanet.Patch) -> Array:
	var out: Array = []
	var h := p.span * 0.5
	for q in 4:
		out.append(_patch(pl, p.face, p.a0 + h * (q % 2), p.b0 + h * (q / 2), h, p.level + 1, p))
	return out


## A patch's (morphed by `m` per vertex, or not) surface at its grid point (x, y):
## [position planet-local, normal, height] - on its own triangles (its index).
func _on_mesh(p: CosmosPlanet.Patch, x: float, y: float, m := PackedFloat32Array()) -> Array:
	var arr: Array = p.arrays
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var c0: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var c1: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM1]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var P := CosmosPlanet.PATCH
	var qi := clampi(floori(x), 0, P - 1)
	var qj := clampi(floori(y), 0, P - 1)
	var o := (qj * P + qi) * 6
	for t in 2:
		var ks := [idx[o + t * 3], idx[o + t * 3 + 1], idx[o + t * 3 + 2]]
		var g: Array = []
		for k: int in ks:
			g.append(Vector2(k % V, k / V))
		var bc := _bary(Vector2(x, y), g[0], g[1], g[2])
		if bc.x < -1e-5 or bc.y < -1e-5 or bc.z < -1e-5:
			continue
		var pos := Vector3.ZERO
		var nr := Vector3.ZERO
		var hh := 0.0
		for e in 3:
			var k: int = ks[e]
			var w: float = bc[e]
			var mm := m[k] if not m.is_empty() else 0.0
			var d := Vector3(c0[k * 4], c0[k * 4 + 1], c0[k * 4 + 2])
			var pn := Vector3(c1[k * 4], c1[k * 4 + 1], c1[k * 4 + 2])
			pos += (vs[k] + p.centre + d * mm) * w
			nr += ns[k].lerp(pn, mm).normalized() * w
			hh += (uv[k].x + c0[k * 4 + 3] * mm) * w
		return [pos, nr.normalized(), hh]
	return []


func _bary(q: Vector2, a: Vector2, b: Vector2, c: Vector2) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := q - a
	var den := v0.x * v1.y - v1.x * v0.y
	var v := (v2.x * v1.y - v1.x * v2.y) / den
	var w := (v0.x * v2.y - v2.x * v0.y) / den
	return Vector3(1.0 - v - w, v, w)


## Each vertex's morph factor for a camera at `eye` (as the terrain shader works it out).
func _morphs(pl: CosmosPlanet, p: CosmosPlanet.Patch, eye: Vector3) -> PackedFloat32Array:
	var vs: PackedVector3Array = p.arrays[Mesh.ARRAY_VERTEX]
	var c0: PackedFloat32Array = p.arrays[Mesh.ARRAY_CUSTOM0]
	var out := PackedFloat32Array()
	out.resize(vs.size())
	if p.level == 0:
		return out
	for k in vs.size():
		var pp := vs[k] + p.centre + Vector3(c0[k * 4], c0[k * 4 + 1], c0[k * 4 + 2])
		out[k] = CosmosPlanet.morph_at(eye.distance_to(pp), pl._level_size(p.level), pl._morph_ab)
	return out


## Some land on it, well above the sea: [face, a, b].
func _land(pl: CosmosPlanet) -> Array:
	for i in 400:
		var a := -0.8 + fmod(i * 0.6180339, 1.6)
		var b := -0.8 + fmod(i * 0.4142135, 1.6)
		var ax := PlanetShape.face_axes(0)
		var d := PlanetShape.face_dir(ax[0], ax[1], ax[2], a, b)
		var h := pl.shape.height(d)
		if h > pl.shape.amp * 0.25:
			return [0, a, b]
	return [0, 0.1, 0.1]


## The patch of `level` on face 0 holding (a, b), built down from its root.
func _chain(pl: CosmosPlanet, a: float, b: float, level: int) -> Array:
	var p := _patch(pl, 0, -1.0, -1.0, 2.0, 0, null)
	var chain: Array = [p]
	while p.level < level:
		var h := p.span * 0.5
		var qa := 1 if a >= p.a0 + h else 0
		var qb := 1 if b >= p.b0 + h else 0
		p = _patch(pl, 0, p.a0 + h * qa, p.b0 + h * qb, h, p.level + 1, p)
		chain.append(p)
	return chain


func test_parent_channel_is_the_parents_surface() -> void:
	var pl := _planet()
	var at := _land(pl)
	for lv in [2, 5, pl.max_level]:
		var chain := _chain(pl, at[1], at[2], lv - 1)
		var par: CosmosPlanet.Patch = chain[-1]
		var worst := 0.0
		var worst_n := 0.0
		var worst_h := 0.0
		var worst_pop := 0.0
		var odd := 0.0
		for kid: CosmosPlanet.Patch in _kids(pl, par):
			var I0 := roundi((kid.a0 - par.a0) / par.span * CosmosPlanet.PATCH)
			var J0 := roundi((kid.b0 - par.b0) / par.span * CosmosPlanet.PATCH)
			var vs: PackedVector3Array = kid.arrays[Mesh.ARRAY_VERTEX]
			var c0: PackedFloat32Array = kid.arrays[Mesh.ARRAY_CUSTOM0]
			var c1: PackedFloat32Array = kid.arrays[Mesh.ARRAY_CUSTOM1]
			var uv: PackedVector2Array = kid.arrays[Mesh.ARRAY_TEX_UV]
			for j in V:
				for i in V:
					var k := j * V + i
					var want := _on_mesh(par, I0 + i * 0.5, J0 + j * 0.5)
					var got := vs[k] + kid.centre + Vector3(c0[k * 4], c0[k * 4 + 1], c0[k * 4 + 2])
					worst = maxf(worst, got.distance_to(want[0]))
					var pn := Vector3(c1[k * 4], c1[k * 4 + 1], c1[k * 4 + 2])
					worst_n = maxf(worst_n, rad_to_deg(pn.normalized().angle_to(want[1])))
					worst_h = maxf(worst_h, absf(uv[k].x + c0[k * 4 + 3] - float(want[2])))
					if i % 2 == 1 or j % 2 == 1:
						odd = maxf(odd, Vector3(c0[k * 4], c0[k * 4 + 1], c0[k * 4 + 2]).length())
					if k == 0 and i == 0:
						check_eq(int(c1[3]), kid.level, "the level rides in CUSTOM1.w")
			# Fully morphed (factor 1 everywhere), anywhere on it: the parent's ground.
			var ones := PackedFloat32Array()
			ones.resize(vs.size())
			ones.fill(1.0)
			for s in 120:
				var x := fmod(s * 0.7548776, 1.0) * CosmosPlanet.PATCH
				var y := fmod(s * 0.5698403, 1.0) * CosmosPlanet.PATCH
				var mine := _on_mesh(kid, x, y, ones)
				var theirs := _on_mesh(par, I0 + x * 0.5, J0 + y * 0.5)
				worst_pop = maxf(worst_pop, (mine[0] as Vector3).distance_to(theirs[0]))
		var s := pl._level_size(lv)
		check_lt(worst, 0.004, "level %d: each vertex's parent-level position is on its parent's triangles (worst %.4f m; patch %.0f m)" % [lv, worst, s])
		check_lt(worst_n, 0.6, "level %d: ...and its normal the parent's there (worst %.2f deg)" % [lv, worst_n])
		check_lt(worst_h, 0.004, "level %d: ...and its height (worst %.4f m)" % [lv, worst_h])
		check_lt(worst_pop, 0.004, "level %d: fully morphed, the child is its parent - no pop at the split (worst %.4f m)" % [lv, worst_pop])
		check(odd > 0.001, "level %d: there is something to morph (odd vertices move up to %.2f m)" % [lv, odd])
	pl.free()


## The quadtree's pick for a camera at `eye`, as CosmosPlanet._visit makes it: each
## patch split nearer than its threshold - the split one, or (merging back) KEEP x
## that - mixed at random (any mix the hysteresis can leave): the patches drawn.
func _select(pl: CosmosPlanet, eye: Vector3, rng: RandomNumberGenerator, face_only := 0) -> Array:
	var leaves: Array = []
	var stack: Array = [_patch(pl, face_only, -1.0, -1.0, 2.0, 0, null)]
	while not stack.is_empty():
		var p: CosmosPlanet.Patch = stack.pop_back()
		var keep := CosmosPlanet.KEEP if rng.randf() < 0.5 else 1.0
		if p.level < pl.max_level and pl._wants_split(p, eye, keep):
			stack.append_array(_kids(pl, p))
		else:
			leaves.append(p)
	return leaves


func _eye_over(pl: CosmosPlanet, face: int, a: float, b: float, up: float) -> Vector3:
	var ax := PlanetShape.face_axes(face)
	var d := PlanetShape.face_dir(ax[0], ax[1], ax[2], a, b)
	return d * (pl.radius + pl.shape.height(d) + up)


## The morphed edge of leaf `p` at face point (a, b) on its rim: [position, the vertices it's between].
func _rim_at(p: CosmosPlanet.Patch, mv: PackedVector3Array, a: float, b: float) -> Vector3:
	var x := (a - p.a0) / p.span * CosmosPlanet.PATCH
	var y := (b - p.b0) / p.span * CosmosPlanet.PATCH
	var horiz := absf(y) < 1e-3 or absf(y - CosmosPlanet.PATCH) < 1e-3
	var t := x if horiz else y
	var i0 := clampi(floori(t), 0, CosmosPlanet.PATCH - 1)
	var f := t - i0
	var k0: int
	var k1: int
	if horiz:
		var row := roundi(y)
		k0 = row * V + i0
		k1 = k0 + 1
	else:
		var col := roundi(x)
		k0 = i0 * V + col
		k1 = k0 + V
	return mv[k0].lerp(mv[k1], f)


func test_no_cracks_where_levels_meet_and_true_ground_underfoot() -> void:
	var pl := _planet()
	var at := _land(pl)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var worst := 0.0
	var pairs := 0
	var level_pairs := 0
	var worst_skirtless := ""
	for trial in 3:
		var a: float = at[1] + (trial - 1) * 0.0007
		var b: float = at[2] + (trial - 1) * 0.0005
		var up: float = [2.0, 40.0, 300.0][trial]
		var eye := _eye_over(pl, 0, a, b, up)
		var leaves := _select(pl, eye, rng)
		# (each leaf's vertices as drawn: morphed for this camera)
		var mvs := {}
		var finest: CosmosPlanet.Patch = null
		for p: CosmosPlanet.Patch in leaves:
			var m := _morphs(pl, p, eye)
			var vs: PackedVector3Array = p.arrays[Mesh.ARRAY_VERTEX]
			var c0: PackedFloat32Array = p.arrays[Mesh.ARRAY_CUSTOM0]
			var mv := PackedVector3Array()
			mv.resize(V * V)
			for k in V * V:
				mv[k] = vs[k] + p.centre + Vector3(c0[k * 4], c0[k * 4 + 1], c0[k * 4 + 2]) * m[k]
			mvs[p] = [mv, m]
			if a >= p.a0 and a <= p.a0 + p.span and b >= p.b0 and b <= p.b0 + p.span:
				finest = p
		if trial == 0:
			check(finest != null and finest.level == pl.max_level, "standing on the ground: on the finest patch (level %d of %d)" % [finest.level if finest else -1, pl.max_level])
			var mm: PackedFloat32Array = mvs[finest][1]
			var vs: PackedVector3Array = finest.arrays[Mesh.ARRAY_VERTEX]
			var most := 0.0
			for k in V * V:
				if (vs[k] + finest.centre).distance_to(eye) < 60.0:
					most = maxf(most, mm[k])
			check_eq(most, 0.0, "...unmorphed within 60 m of you: you walk on the true ground")
			var start := pl._morph_ab.x * pl._level_size(pl.max_level)
			# (over the 60 m the true ground's needed to, with room; 80 till 2026-12-23: SPLIT 2.2 -> 1.9 for 120 FPS in a wood)
			check(start > 70.0, "the finest level begins to morph %.0f m away" % start)
		# Every two leaves meeting: the same ground along their shared rim.
		for i in leaves.size():
			var p: CosmosPlanet.Patch = leaves[i]
			for j in range(i + 1, leaves.size()):
				var q: CosmosPlanet.Patch = leaves[j]
				var e := 1e-6
				var segs: Array = []   # [fixed a or b, from, to, vertical]
				if absf(p.a0 + p.span - q.a0) < e or absf(q.a0 + q.span - p.a0) < e:
					var x := q.a0 if absf(p.a0 + p.span - q.a0) < e else p.a0
					var lo := maxf(p.b0, q.b0)
					var hi := minf(p.b0 + p.span, q.b0 + q.span)
					if hi - lo > e:
						segs.append([x, lo, hi, true])
				if absf(p.b0 + p.span - q.b0) < e or absf(q.b0 + q.span - p.b0) < e:
					var y := q.b0 if absf(p.b0 + p.span - q.b0) < e else p.b0
					var lo := maxf(p.a0, q.a0)
					var hi := minf(p.a0 + p.span, q.a0 + q.span)
					if hi - lo > e:
						segs.append([y, lo, hi, false])
				for sg: Array in segs:
					pairs += 1
					if p.level != q.level:
						level_pairs += 1
					var fine := minf(p.span, q.span) / CosmosPlanet.PATCH
					var n := roundi((float(sg[2]) - float(sg[1])) / fine * 4.0)
					for s in n + 1:
						var t := lerpf(sg[1], sg[2], float(s) / n)
						var aa: float = sg[0] if sg[3] else t
						var bb: float = t if sg[3] else sg[0]
						var gp := _rim_at(p, mvs[p][0], aa, bb)
						var gq := _rim_at(q, mvs[q][0], aa, bb)
						var gap := gp.distance_to(gq)
						if gap > worst:
							worst = gap
							worst_skirtless = "levels %d|%d, %.0f m from you" % [p.level, q.level, gp.distance_to(eye)]
	check(level_pairs > 6, "patches of different levels meet (%d of %d rims)" % [level_pairs, pairs])
	check_lt(worst, 0.01, "no cracks where patches meet: the same ground along every shared rim (worst %.4f m, %s)" % [worst, worst_skirtless])
	pl.free()


func test_deterministic() -> void:
	var pl := _planet()
	var at := _land(pl)
	var a := _chain(pl, at[1], at[2], 6)
	var b := _chain(pl, at[1], at[2], 6)
	var pa: CosmosPlanet.Patch = a[-1]
	var pb: CosmosPlanet.Patch = b[-1]
	check(pa.arrays[Mesh.ARRAY_VERTEX] == pb.arrays[Mesh.ARRAY_VERTEX], "the same patch, the same ground")
	check(pa.arrays[Mesh.ARRAY_CUSTOM0] == pb.arrays[Mesh.ARRAY_CUSTOM0] and pa.arrays[Mesh.ARRAY_CUSTOM1] == pb.arrays[Mesh.ARRAY_CUSTOM1], "...and the same morph to its parent's")
	pl.free()


func test_detail_scales_the_split() -> void:
	var lo := CosmosPlanet.split_k(4.0)
	var mid := CosmosPlanet.split_k(1.0)
	var hi := CosmosPlanet.split_k(0.5)
	check(hi > mid and mid > lo, "finer Detail: patches split further out (%.2f > %.2f > %.2f of their size)" % [hi, mid, lo])
	for d in Settings.DETAILS:
		var k := CosmosPlanet.split_k(float(d[0]))
		var ab := CosmosPlanet.morph_range(k)
		check(ab.x < ab.y and ab.y <= 2.0 * k, "Detail %s: a morph window inside its level's range (%.2f .. %.2f)" % [d[1], ab.x, ab.y])

