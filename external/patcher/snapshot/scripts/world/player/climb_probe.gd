extends RefCounted
## The climber's feel for a surface (CosmosWalker's climbing, ClimbIK's hands and feet): a ray against everything solid
## on a world that a body can hold on to - the ground (a cliff, a cave's rock, a pit's side), a bridge, a pirate camp's
## palisade and props, a town's and the farmland's buildings, a harbour, a sea ship, trunks and boulders (BoltBlock), a
## landed ship's hull, what you've built, a dungeon's walls - and a surface's point and normal from three of them.
## Static; no class name - loaded by path (live code).

const BOLT := "res://scripts/world/space/bolt_block.gd"
const STEP := 0.08        # m: the ground's samples along a ray
const SPAN := 0.14        # m: the side rays' offset (a surface's normal from three points)


## The distance along `a` + `dir` s (world; `dir` a unit; s up to `limit`) to the first solid, or INF.
static func ray(c: Node, pl: CosmosPlanet, a: Vector3, dir: Vector3, limit: float) -> float:
	if c == null or pl == null or limit <= 0.0:
		return INF
	var best: float = (load(BOLT) as GDScript).call("block_t", c, a, dir, limit, false)
	best = minf(best, _rocks(pl, a, dir, minf(limit, best)))
	if c.has_method("hull_hit"):
		best = minf(best, c.hull_hit(a, dir, minf(limit, best)))
	var b = c.get("builds")
	if b != null and b.get("planet") == pl:
		for st in b.structures:
			if is_instance_valid(st) and st.near(st.to_local(a), limit + 2.0):
				best = minf(best, st.cam_hit(a, dir, minf(limit, best)))
	var dg = c.get("dungeon")
	if dg != null and is_instance_valid(dg):
		best = minf(best, dg.cam_hit(a, dir, minf(limit, best)))
	return minf(best, _ground(pl, a, dir, minf(limit, best)))


## The ground along the ray (the terrain's height field; dug ground's rock by its density; a bridge's deck).
static func _ground(pl: CosmosPlanet, a: Vector3, dir: Vector3, limit: float) -> float:
	if limit == INF:
		limit = 4.0
	var la := pl.to_local(a)
	var ld := pl.global_basis.inverse() * dir
	var carved := pl.shape.carved_near(la)
	var prev := 0.0
	var s := 0.0
	while s <= limit + 1e-4:
		if _solid(pl, la + ld * s, carved):
			if s <= 0.0:
				return INF   # (from inside it: no face this way)
			var lo := prev
			var hi := s
			for k in 4:
				var m := (lo + hi) * 0.5
				if _solid(pl, la + ld * m, carved):
					hi = m
				else:
					lo = m
			return hi
		prev = s
		s += STEP
	return INF


static func _solid(pl: CosmosPlanet, lp: Vector3, carved: bool) -> bool:
	if carved:
		return pl.shape.density(lp) < 0.25
	if lp.length() < pl.radius + pl.shape.height(lp.normalized()):
		return true
	return CosmosRoads.deck_solid(pl, lp, 0.0)


## The surface met along `a` + `dir` s within `limit`: {"t", "p" (world), "n" (its normal, toward where the ray came
## from)} - or {} (nothing). The normal from two more rays beside the first (either side - one may run off an edge).
static func surface(c: Node, pl: CosmosPlanet, a: Vector3, dir: Vector3, limit: float) -> Dictionary:
	var t := ray(c, pl, a, dir, limit)
	if t == INF:
		return {}
	var p := a + dir * t
	var e1 := dir.cross(Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := dir.cross(e1).normalized()
	var reach := limit + 0.5
	var n := Vector3.ZERO
	for sg in [[1.0, 1.0], [-1.0, -1.0], [1.0, -1.0], [-1.0, 1.0]]:
		var o1: Vector3 = e1 * SPAN * float(sg[0])
		var o2: Vector3 = e2 * SPAN * float(sg[1])
		var t1 := ray(c, pl, a + o1, dir, reach)
		if t1 == INF:
			continue
		var t2 := ray(c, pl, a + o2, dir, reach)
		if t2 == INF:
			continue
		var p1 := a + o1 + dir * t1
		var p2 := a + o2 + dir * t2
		n = (p1 - p).cross(p2 - p)
		if n.length() > 1e-6:
			break
	if n.length() < 1e-6:
		n = -dir
	n = n.normalized()
	if n.dot(dir) > 0.0:
		n = -n
	if n.dot(-dir) < 0.15:
		n = (n - dir * 0.5).normalized()   # (grazing: a crease's two faces read as one - leaned toward the ray)
	return {"t": t, "p": p, "n": n}


# --- Boulders as they're shaped ---------------------------------------------------------------------------------------
# A boulder is the one rock mesh (CosmosPlanet.rock_mesh - a sphere pushed about by noise) turned and stretched by its
# own transform (in its patch's MultiMesh). Its surface found by marching the ray in the rock's own space against the
# mesh's radius each way (RAD: a table of it, made once from the mesh's vertices) - so a climber follows its curves, its
# top included. Trunks (no transform found) stay upright cylinders (BoltBlock).

const LON := 64
const LAT := 32
static var _rad := PackedFloat32Array()   # (the rock mesh's radius by direction, LON x LAT)
static var _rad_max := 1.0
static var _xfs := {}                     # (a boulder's centre, cm - its planet-local transform; null: none - a trunk)


static func _rocks(pl: CosmosPlanet, a: Vector3, dir: Vector3, limit: float) -> float:
	if limit == INF:
		limit = 4.0
	var la := pl.to_local(a)
	var ld := pl.global_basis.inverse() * dir
	var mid := la + ld * (limit * 0.5)
	var up := mid.normalized()
	var best := INF
	for rk in pl.rocks_near(mid, limit * 0.5 + 3.0, "climb"):
		var h := float(rk[2])
		if h < 0.4:
			continue
		var xf = _xf_of(pl, rk)
		var t: float
		if xf != null:
			t = _rock_t(xf, la, ld, minf(limit, best))
		else:
			t = (load(BOLT) as GDScript).call("_cylinder", la, ld, rk[0], float(rk[1]), h, up, minf(limit, best))
		best = minf(best, t)
	return best


## A boulder's transform (planet-local) from its patch's MultiMesh - or null (a trunk, not found).
static func _xf_of(pl: CosmosPlanet, rk: Array) -> Variant:
	var at: Vector3 = rk[0]
	var key := Vector3i(roundi(at.x * 100.0), roundi(at.y * 100.0), roundi(at.z * 100.0))
	if _xfs.has(key):
		return _xfs[key]
	if _xfs.size() > 6000:
		_xfs.clear()
	_xfs[key] = null
	var stack: Array = pl._roots.duplicate()
	while not stack.is_empty():
		var p = stack.pop_back()
		if (p.centre as Vector3).distance_to(at) > float(p.size) + 4.0:
			continue
		if not p.kids.is_empty() and pl._kids_ready(p):
			stack.append_array(p.kids)
			continue
		if not is_instance_valid(p.mi):
			continue
		for ch in (p.mi as Node).get_children():
			if ch is MultiMeshInstance3D and (ch as MultiMeshInstance3D).multimesh and (ch as MultiMeshInstance3D).multimesh.mesh == CosmosPlanet.rock_mesh():
				var mm := (ch as MultiMeshInstance3D).multimesh
				var base := Transform3D(Basis(), p.centre)
				for i in mm.instance_count:
					var x := base * mm.get_instance_transform(i)
					var o := x.origin
					_xfs[Vector3i(roundi(o.x * 100.0), roundi(o.y * 100.0), roundi(o.z * 100.0))] = x
	return _xfs[key]


## Where the ray (planet-local la + ld t) meets the boulder (`xf` - the unit rock's transform), or INF (from inside: INF).
static func _rock_t(xf: Transform3D, la: Vector3, ld: Vector3, limit: float) -> float:
	if _rad.is_empty():
		_make_rad()
	var inv := xf.affine_inverse()
	var o := inv * la
	var d := inv.basis * ld
	# (its bounding sphere in its own space)
	var A := d.length_squared()
	var B := 2.0 * o.dot(d)
	var C := o.length_squared() - _rad_max * _rad_max
	var disc := B * B - 4.0 * A * C
	if disc < 0.0 or A < 1e-10:
		return INF
	var sq := sqrt(disc)
	var t0 := maxf((-B - sq) / (2.0 * A), 0.0)
	var t1 := minf((-B + sq) / (2.0 * A), limit)
	if t1 < t0:
		return INF
	if _gap(o) < 0.0:
		return INF   # (from inside it)
	var smin := minf(xf.basis.x.length(), minf(xf.basis.y.length(), xf.basis.z.length()))
	var dl := sqrt(A)
	var t := t0
	var prev := t0
	var n := 0
	while t <= t1 and n < 80:
		var g := _gap(o + d * t)
		if g < 0.0:
			var lo := prev
			var hi := t
			for k in 5:
				var m := (lo + hi) * 0.5
				if _gap(o + d * m) < 0.0:
					hi = m
				else:
					lo = m
			return hi
		prev = t
		t += maxf(g * smin / maxf(dl, 1e-4) * 0.7, 0.02)   # (the gap in its own space, in metres along the ray at most)
		n += 1
	return INF


## How far a point (the rock's own space) is outside its surface along its direction (negative: inside).
static func _gap(q: Vector3) -> float:
	var r := q.length()
	if r < 1e-5:
		return -1.0
	return r - _radius(q / r)


static func _radius(u: Vector3) -> float:
	var fx := (atan2(u.z, u.x) / TAU + 0.5) * LON
	var fy := acos(clampf(u.y, -1.0, 1.0)) / PI * (LAT - 1)
	var x0 := int(floor(fx))
	var y0 := clampi(int(floor(fy)), 0, LAT - 2)
	var ax := fx - x0
	var ay := clampf(fy - y0, 0.0, 1.0)
	var xa := posmod(x0, LON)
	var xb := posmod(x0 + 1, LON)
	var r00 := _rad[y0 * LON + xa]
	var r10 := _rad[y0 * LON + xb]
	var r01 := _rad[(y0 + 1) * LON + xa]
	var r11 := _rad[(y0 + 1) * LON + xb]
	return lerpf(lerpf(r00, r10, ax), lerpf(r01, r11, ax), ay)


## The rock mesh's radius each way: its vertices binned by direction (the farthest in a bin), the empty bins filled from
## their neighbours, then smoothed once.
static func _make_rad() -> void:
	var r := PackedFloat32Array()
	r.resize(LON * LAT)
	r.fill(0.0)
	var m := CosmosPlanet.rock_mesh()
	for si in m.get_surface_count():
		var v: PackedVector3Array = m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for q in v:
			var l := q.length()
			if l < 1e-5:
				continue
			var u := q / l
			var x := posmod(int((atan2(u.z, u.x) / TAU + 0.5) * LON), LON)
			var y := clampi(int(round(acos(clampf(u.y, -1.0, 1.0)) / PI * (LAT - 1))), 0, LAT - 1)
			r[y * LON + x] = maxf(r[y * LON + x], l)
	for pass_i in 8:
		var any := false
		var r2 := r.duplicate()
		for y in LAT:
			for x in LON:
				if r[y * LON + x] > 0.0:
					continue
				var sum := 0.0
				var cnt := 0
				for o in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var yy: int = y + int(o[1])
					if yy < 0 or yy >= LAT:
						continue
					var vv := r[yy * LON + posmod(x + int(o[0]), LON)]
					if vv > 0.0:
						sum += vv
						cnt += 1
				if cnt > 0:
					r2[y * LON + x] = sum / cnt
				else:
					any = true
		r = r2
		if not any:
			break
	var sm := r.duplicate()
	for y in LAT:
		for x in LON:
			var sum := r[y * LON + x] * 2.0
			var cnt := 2.0
			for o in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var yy: int = y + int(o[1])
				if yy < 0 or yy >= LAT:
					continue
				sum += r[yy * LON + posmod(x + int(o[0]), LON)]
				cnt += 1.0
			sm[y * LON + x] = sum / cnt
	_rad = sm
	_rad_max = 0.0
	for v in _rad:
		_rad_max = maxf(_rad_max, v)
	_rad_max *= 1.05
