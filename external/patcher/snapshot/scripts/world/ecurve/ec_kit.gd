extends RefCounted
## The construction kit for generators (design §3.1, §4.4, §10): every function makes or changes an ECurve object (an
## ECO - ec_object.gd) and keeps every face a quad and the object valid (`ECO.validate` == ""). Defaults: level 2,
## every edge a line, state neutral (0). No class_name: `const K := preload("res://scripts/world/ecurve/ec_kit.gd")`.
##
## Makers (return a new object): obj, box (round), quad_sphere, tube, revolve, loft, extrude, sweep, plate, panel,
## mirrored_copy. Changers (on an object, in place - they return it): add_quad, set_edge, cap, bridge, inset,
## extrude_faces, loop_cut, mirror, paint, paint_by, place, merge. Models: layer, model, begin_layer / end_layer
## (+ start / finish, add), check_layers (a look's `const LAYERS`).
##
## Layers by code (§4.4): `var M := K.start("crate", LAYERS)`, then every maker's object lands in the model's current
## layer ("body" until `K.begin_layer(M, "part:lid", "Lid", {part = "lid"})`; `K.end_layer(M)` - back to "body");
## `K.finish(M)` returns the ECM. An object's id without a "/" gets its layer's part in front ("body/skin",
## "lid/plank"); ids stay unique in the model ("x", "x.2"...). The current model is the calling thread's own (looks
## build on workers, several at once).
## Plain data and static: any thread.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")

const WELD := 1e-5

static var _active := {}       # thread id -> {model, layer, decl}
static var _alock := Mutex.new()


# --- objects and quads -----------------------------------------------------------------------------------------

## A new empty object (neutral, every edge a line).
static func obj(id: String, mats := PackedStringArray(["default"]), level := 2) -> Dictionary:
	return _emit(_new(id, mats, level))


static func _new(id: String, mats: Variant = null, level := 2) -> Dictionary:
	var ms := PackedStringArray(["default"]) if mats == null else PackedStringArray(mats)
	if ms.is_empty():
		ms.append("default")
	return ECO.make(id, "", ms, level)


## A point of `o` (an index as it is; a Vector3: the point there - welded to one already within WELD, else added).
static func pt(o: Dictionary, at: Variant) -> int:
	if at is int:
		return at
	var v: Vector3 = at
	var p: PackedVector3Array = o["p"]
	for i in p.size():
		if p[i].distance_squared_to(v) < WELD * WELD:
			return i
	return _add_point(o, v)


## A quad on a, b, c, d (indices or positions; counter-clockwise seen from outside), material slot `slot`: its index.
static func add_quad(o: Dictionary, a: Variant, b: Variant, c: Variant, d: Variant, slot := 0) -> int:
	return _add_face(o, pt(o, a), pt(o, b), pt(o, c), pt(o, d), slot)


## The edge a - b's shape: kind ECO.LINE / BEZIER / ARC, controls running from a to b, flags SHARP / SEAM / AUTO.
static func set_edge(o: Dictionary, a: int, b: int, kind: int, ctrl := PackedVector3Array(), flags := 0) -> Dictionary:
	ECO.set_edge(o, a, b, kind, ctrl, flags)
	return o


# --- boxes and spheres -----------------------------------------------------------------------------------------

## A box of `size` centred at `xf` (the object's place). opts: round (m: a 3 x 3 rounded cage - the bands arcs),
## sharp (its edges sharp; default: true when not round), slots ([6]: +X, -X, +Y, -Y, +Z, -Z), mats, level.
static func box(id: String, size: Vector3, xf := Transform3D.IDENTITY, opts := {}) -> Dictionary:
	var o := _new(id, opts.get("mats"), int(opts.get("level", 2)))
	var h := size * 0.5
	var r := clampf(float(opts.get("round", 0.0)), 0.0, minf(h.x, minf(h.y, h.z)) * 0.98)
	var cs := []
	for ax in 3:
		cs.append(PackedFloat32Array([-h[ax], -h[ax] + r, h[ax] - r, h[ax]]) if r > 0.0 else PackedFloat32Array([-h[ax], h[ax]]))
	var inner := h - Vector3.ONE * r
	var project := func(q: Vector3) -> Vector3:
		if r <= 0.0:
			return q
		var c := q.clamp(-inner, inner)
		var d := q - c
		return c + d.normalized() * r if d.length() > 1e-9 else q
	var slots: Array = opts.get("slots", [])
	_cube_cage(o, cs, project, r > 0.0, func(side: int) -> int: return int(slots[side]) if side < slots.size() else 0)
	if bool(opts.get("sharp", r <= 0.0)):
		_all_sharp(o)
	o["xf"] = xf
	return _emit(o)


## A cube-sphere of radius r (no poles): `res` faces along each cube side (equal-angle spacing); its edges arcs on
## the sphere. opts: mats, level, slot.
static func quad_sphere(id: String, r: float, xf := Transform3D.IDENTITY, res := 2, opts := {}) -> Dictionary:
	var o := _new(id, opts.get("mats"), int(opts.get("level", 2)))
	res = maxi(res, 1)
	var c := PackedFloat32Array()
	for i in res + 1:
		c.append(tan((float(i) / res * 2.0 - 1.0) * PI * 0.25))
	var sl := int(opts.get("slot", 0))
	_cube_cage(o, [c, c, c], func(q: Vector3) -> Vector3: return q.normalized() * r, true, func(_s: int) -> int: return sl)
	o["xf"] = xf
	return _emit(o)


## A cage over a lattice's surface: coordinates `cs` per axis, every point moved by `project` (lattice -> place);
## `arcs`: an edge whose projected middle isn't the chord's middle an arc through it. Faces wound outward.
static func _cube_cage(o: Dictionary, cs: Array, project: Callable, arcs: bool, slot_of: Callable) -> void:
	var idx := {}
	var lat := {}   # point index -> lattice position (for the arcs' middles)
	var n := [(cs[0] as PackedFloat32Array).size(), (cs[1] as PackedFloat32Array).size(), (cs[2] as PackedFloat32Array).size()]
	var at := func(l: Vector3i) -> int:
		if idx.has(l):
			return idx[l]
		var q := Vector3(cs[0][l.x], cs[1][l.y], cs[2][l.z])
		var i := _add_point(o, project.call(q))
		idx[l] = i
		lat[i] = q
		return i
	for ax in 3:
		for sgn in [1, -1]:
			var b := (ax + 1) % 3
			var c := (ax + 2) % 3
			if sgn < 0:
				var t := b
				b = c
				c = t
			var side := ax * 2 + (0 if sgn > 0 else 1)
			for i in int(n[b]) - 1:
				for j in int(n[c]) - 1:
					var corners := []
					for d in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
						var l := Vector3i.ZERO
						l[ax] = int(n[ax]) - 1 if sgn > 0 else 0
						l[b] = d.x
						l[c] = d.y
						corners.append(at.call(l))
					_add_face(o, corners[0], corners[1], corners[2], corners[3], int(slot_of.call(side)))
	if arcs:
		var p: PackedVector3Array = o["p"]
		for k: Vector2i in _edge_keys(o):
			var m: Vector3 = project.call((lat[k.x] + lat[k.y]) * 0.5)
			if m.distance_to((p[k.x] + p[k.y]) * 0.5) > 1e-6:
				ECO.set_edge(o, k.x, k.y, ECO.ARC, PackedVector3Array([m]), 0)


# --- tubes, lathes, lofts --------------------------------------------------------------------------------------

## A tube from a to b, radius r1 at a and r2 at b, `seg` round (a multiple of 4), `rings` faces along. Its rings arcs.
## opts: caps "quad" (closed: grid-filled ends, their rims sharp) | "open", rings, mats, level, slots {side, cap_a, cap_b}.
static func tube(id: String, a: Vector3, b: Vector3, r1: float, r2: float, seg := 16, opts := {}) -> Dictionary:
	var o := _new(id, opts.get("mats"), int(opts.get("level", 2)))
	seg = maxi(4, seg - seg % 4)
	var rings := maxi(1, int(opts.get("rings", 1)))
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	var sl: Dictionary = opts.get("slots", {})
	var rs := []
	for k in rings + 1:
		var t := float(k) / rings
		rs.append(_ring(o, a.lerp(b, t), u, v, lerpf(r1, r2, t), seg))
	for k in rings:
		_band(o, rs[k], rs[k + 1], true, func(_s: int) -> int: return int(sl.get("side", 0)))
	_outward(o)
	if str(opts.get("caps", "quad")) == "quad":
		cap(o, rs[0], -1, -1, int(sl.get("cap_a", sl.get("side", 0))))
		cap(o, rs[rings], -1, -1, int(sl.get("cap_b", sl.get("side", 0))))
		_sharpen_loop(o, rs[0], true)
		_sharpen_loop(o, rs[rings], true)
	return _emit(o)


## A ring of `n` points round `c` in the plane (u, v), radius r - its edges arcs: the points' indices.
static func _ring(o: Dictionary, c: Vector3, u: Vector3, v: Vector3, r: float, n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for j in n:
		var t := TAU * j / n
		out.append(_add_point(o, c + (u * cos(t) + v * sin(t)) * r))
	for j in n:
		var t := TAU * (j + 0.5) / n
		ECO.set_edge(o, out[j], out[(j + 1) % n], ECO.ARC, PackedVector3Array([c + (u * cos(t) + v * sin(t)) * r]), 0)
	return out


## Quads between two rings of the same count (closed: wrapping round).
static func _band(o: Dictionary, ra: PackedInt32Array, rb: PackedInt32Array, closed: bool, slot_of: Callable) -> void:
	var n := ra.size()
	for j in (n if closed else n - 1):
		var k := (j + 1) % n
		_add_face(o, ra[j], ra[k], rb[k], rb[j], int(slot_of.call(j)))


## A lathe: `profile` (points in a plane through the axis, from one end to the other) turned round `axis` (through
## the origin) in `seg` steps; its rings arcs. A profile end on the axis is a pole no quad can have: it's left out
## and that end's ring capped with quads instead. opts: caps "quad" | "open" (the ends' rings), angle (< TAU: an
## open sweep, no caps), mats, level, slot_of (Callable(profile span, seg) -> slot).
static func revolve(id: String, profile: PackedVector3Array, axis := Vector3.UP, seg := 16, opts := {}) -> Dictionary:
	var o := _new(id, opts.get("mats"), int(opts.get("level", 2)))
	axis = axis.normalized()
	var angle := float(opts.get("angle", TAU))
	var full := angle >= TAU - 1e-4
	seg = maxi(4, seg - seg % 4) if full else maxi(1, seg)
	var prof := PackedVector3Array(profile)
	var cap_a := false
	var cap_b := false
	if prof.size() > 0 and _off_axis(prof[0], axis) < 1e-5:
		prof.remove_at(0)
		cap_a = true
	if prof.size() > 0 and _off_axis(prof[prof.size() - 1], axis) < 1e-5:
		prof.remove_at(prof.size() - 1)
		cap_b = true
	var caps := str(opts.get("caps", "quad")) == "quad"
	var cols := seg if full else seg + 1
	var slot_of: Callable = opts.get("slot_of", Callable())
	var rs := []
	for i in prof.size():
		var r := PackedInt32Array()
		for j in cols:
			r.append(_add_point(o, Basis(axis, angle * j / seg) * prof[i]))
		for j in (seg if full else cols - 1):
			var m := Basis(axis, angle * (j + 0.5) / seg) * prof[i]
			if _off_axis(prof[i], axis) > 1e-6:
				ECO.set_edge(o, r[j], r[(j + 1) % cols], ECO.ARC, PackedVector3Array([m]), 0)
		rs.append(r)
	for i in prof.size() - 1:
		_band(o, rs[i], rs[i + 1], full, func(j: int) -> int: return int(slot_of.call(i, j)) if slot_of.is_valid() else 0)
	_outward(o)
	if full and rs.size() > 0 and (caps or cap_a):
		cap(o, rs[0], -1, -1, int(slot_of.call(0, 0)) if slot_of.is_valid() else 0)
	if full and rs.size() > 0 and (caps or cap_b):
		cap(o, rs[rs.size() - 1], -1, -1, int(slot_of.call(maxi(prof.size() - 2, 0), 0)) if slot_of.is_valid() else 0)
	return _emit(o)


static func _off_axis(p: Vector3, axis: Vector3) -> float:
	return (p - axis * p.dot(axis)).length()


## A skin through `sections` (each a ring of the same count, in order). opts: closed_ring (default true: each section
## a loop), caps "quad" (ends grid-filled; a closed ring of even count) | "open", rail_auto (default true: the edges
## along the rails Bezier curves with Catmull-Rom handles through the sections - a smooth hull), slot_of
## (Callable(span between sections, segment round) -> slot), mats, level.
static func loft(id: String, sections: Array, opts := {}) -> Dictionary:
	var o := _new(id, opts.get("mats"), int(opts.get("level", 2)))
	_loft_into(o, sections, opts)
	return _emit(o)


static func _loft_into(o: Dictionary, sections: Array, opts: Dictionary) -> Array:
	var closed := bool(opts.get("closed_ring", true))
	var n := (sections[0] as PackedVector3Array).size() if not sections.is_empty() else 0
	var rs := []
	for s: PackedVector3Array in sections:
		if s.size() != n:
			push_error("ec_kit.loft: sections of %d and %d points" % [n, s.size()])
			return rs
		var r := PackedInt32Array()
		for q in s:
			r.append(_add_point(o, q))
		rs.append(r)
	var slot_of: Callable = opts.get("slot_of", Callable())
	for i in rs.size() - 1:
		_band(o, rs[i], rs[i + 1], closed, func(j: int) -> int: return int(slot_of.call(i, j)) if slot_of.is_valid() else 0)
	if bool(opts.get("rail_auto", true)) and rs.size() >= 3:
		var p: PackedVector3Array = o["p"]
		for j in n:
			for i in rs.size() - 1:
				var a: Vector3 = p[rs[i][j]]
				var b: Vector3 = p[rs[i + 1][j]]
				var pre: Vector3 = p[rs[i - 1][j]] if i > 0 else Vector3.INF
				var nxt: Vector3 = p[rs[i + 2][j]] if i + 2 < rs.size() else Vector3.INF
				var hs := ECC.auto_handles(pre, a, b, nxt)
				var line := b - a
				var off := maxf((hs[0] - a).cross(line).length(), (hs[1] - a).cross(line).length()) / maxf(line.length(), 1e-9)
				if off > 1e-5:
					ECO.set_edge(o, rs[i][j], rs[i + 1][j], ECO.BEZIER, hs, 0)
	_outward(o)
	if str(opts.get("caps", "open")) == "quad" and closed and n % 2 == 0 and rs.size() > 0:
		cap(o, rs[0], int(opts.get("cap_a", -1)), -1, int(opts.get("cap_slot", 0)))
		cap(o, rs[rs.size() - 1], int(opts.get("cap_a", -1)), -1, int(opts.get("cap_slot", 0)))
		if bool(opts.get("cap_sharp", true)):
			_sharpen_loop(o, rs[0], true)
			_sharpen_loop(o, rs[rs.size() - 1], true)
	return rs


## A 2D outline (an even count, counter-clockwise) in `xf`'s XY plane pushed `depth` along its Z. opts: caps "quad"
## (default; grid-filled ends) | "open", both (centred on the plane), ab (Vector2i: the caps' grid a x b,
## 2(a + b) = the count), slots {side, top, bottom}, sharp (the rims; default true), mats, level.
static func extrude(id: String, outline: PackedVector2Array, xf: Transform3D, depth: float, opts := {}) -> Dictionary:
	var o := _new(id, opts.get("mats"), int(opts.get("level", 2)))
	var z0 := -depth * 0.5 if bool(opts.get("both", false)) else 0.0
	var top := func(q: Vector2) -> Vector3: return xf * Vector3(q.x, q.y, z0 + depth)
	var bot := func(q: Vector2) -> Vector3: return xf * Vector3(q.x, q.y, z0)
	_slab(o, outline, top, bot if absf(depth) > 1e-6 else Callable(), opts, func(_q: Vector2) -> Vector3: return xf.basis.z)
	return _emit(o)


## A swept tube: a 2D `profile` ring (an even count) carried along `path` (frames by parallel transport). opts:
## twist (radians over the path), scale_along (Callable(t 0..1) -> scale), closed (the path a loop), caps "quad" |
## "open", slot_of, rail_auto, mats, level.
static func sweep(id: String, profile: PackedVector2Array, path: PackedVector3Array, opts := {}) -> Dictionary:
	var secs := []
	var n := path.size()
	if n < 2:
		return obj(id, opts.get("mats", PackedStringArray(["default"])))
	var t0 := (path[1] - path[0]).normalized()
	var up := Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT
	var nrm := t0.cross(up).normalized()
	var twist := float(opts.get("twist", 0.0))
	var sc: Callable = opts.get("scale_along", Callable())
	var prev_t := t0
	for i in n:
		var tg := ((path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)])).normalized()
		var axis := prev_t.cross(tg)
		if axis.length() > 1e-6:
			nrm = nrm.rotated(axis.normalized(), prev_t.angle_to(tg))
		prev_t = tg
		var f := float(i) / (n - 1)
		var nn := nrm.rotated(tg, twist * f)
		var bn := tg.cross(nn)
		var s := float(sc.call(f)) if sc.is_valid() else 1.0
		var ring := PackedVector3Array()
		for q in profile:
			ring.append(path[i] + (nn * q.x + bn * q.y) * s)
		secs.append(ring)
	var lo := opts.duplicate()
	lo["caps"] = opts.get("caps", "quad")
	return loft(id, secs, lo)


# --- plates and panels -----------------------------------------------------------------------------------------

## Armour following a surface: `outline` (an even count, in the surface's own (u, v)) grid-filled and laid on `on`
## (Callable(Vector2 uv) -> [position, normal]) `lift` off it, `thick` deep (0: a single sheet). opts: ab, slots
## {side, top, bottom}, mats, level, sharp.
static func plate(id: String, outline: PackedVector2Array, on: Callable, lift := 0.01, thick := 0.02, opts := {}) -> Dictionary:
	var o := _new(id, opts.get("mats"), int(opts.get("level", 2)))
	var top := func(q: Vector2) -> Vector3:
		var s: Array = on.call(q)
		return (s[0] as Vector3) + (s[1] as Vector3).normalized() * (lift + thick)
	var bot := func(q: Vector2) -> Vector3:
		var s: Array = on.call(q)
		return (s[0] as Vector3) + (s[1] as Vector3).normalized() * lift
	var up := func(q: Vector2) -> Vector3: return (on.call(q)[1] as Vector3)
	_slab(o, outline, top, bot if thick > 1e-6 else Callable(), opts, up)
	return _emit(o)


## A flat panel on the quad a, b, c, d (counter-clockwise from its front), `thick` deep out in front of it (along its
## normal; 0: one quad). opts: slots {top, bottom, side}, mats, level, sharp.
static func panel(id: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, thick := 0.0, opts := {}) -> Dictionary:
	var o := _new(id, opts.get("mats"), int(opts.get("level", 2)))
	var nrm := _newell([a, b, c, d]).normalized()
	var sl: Dictionary = opts.get("slots", {})
	if thick <= 1e-6:
		_add_face(o, _add_point(o, a), _add_point(o, b), _add_point(o, c), _add_point(o, d), int(sl.get("top", 0)))
		return _emit(o)
	var lo := []
	var hi := []
	for q in [a, b, c, d]:
		lo.append(_add_point(o, q))
	for q in [a, b, c, d]:
		hi.append(_add_point(o, q + nrm * thick))
	_add_face(o, hi[0], hi[1], hi[2], hi[3], int(sl.get("top", 0)))
	_add_face(o, lo[0], lo[3], lo[2], lo[1], int(sl.get("bottom", sl.get("top", 0))))
	for i in 4:
		var j := (i + 1) % 4
		_add_face(o, lo[i], lo[j], hi[j], hi[i], int(sl.get("side", sl.get("top", 0))))
	if bool(opts.get("sharp", true)):
		_all_sharp(o)
	return _emit(o)


## The slab under extrude and plate: the outline's grid (`ab`) mapped by `top` (and `bot`: a closed slab with sides;
## none - a sheet facing `up`).
static func _slab(o: Dictionary, outline: PackedVector2Array, top: Callable, bot: Callable, opts: Dictionary, up: Callable) -> void:
	var n := outline.size()
	if n < 4 or n % 2 != 0:
		push_error("ec_kit: an outline of %d points (an even count, 4 or more)" % n)
		return
	var ab: Vector2i = opts.get("ab", Vector2i(-1, -1))
	var a := ab.x if ab.x > 0 else maxi(1, n / 4)
	var b := n / 2 - a
	if b < 1:
		a = n / 2 - 1
		b = 1
	var g := _coons2(outline, a, b)
	var sl: Dictionary = opts.get("slots", {})
	var caps := str(opts.get("caps", "quad")) == "quad"
	var ti := _grid_points(o, g, top)
	if not caps and bot.is_valid():
		var rt := _grid_ring(ti, a, b)
		var rb := _grid_ring(_grid_points(o, g, bot, true), a, b)
		_band(o, rb, rt, true, func(_j: int) -> int: return int(sl.get("side", 0)))
		_compact(o)
		_outward(o)
		return
	_grid_faces(o, ti, a, b, false, int(sl.get("top", 0)))
	if bot.is_valid():
		var bi := _grid_points(o, g, bot)
		_grid_faces(o, bi, a, b, true, int(sl.get("bottom", sl.get("top", 0))))
		_band(o, _grid_ring(bi, a, b), _grid_ring(ti, a, b), true, func(_j: int) -> int: return int(sl.get("side", 0)))
		_outward(o)
		if bool(opts.get("sharp", true)):
			_sharpen_loop(o, _grid_ring(ti, a, b), true)
			_sharpen_loop(o, _grid_ring(bi, a, b), true)
	else:
		# (a sheet: facing `up` at its middle)
		var q := g[a / 2][b / 2] as Vector2
		if _newell_of(o, 0).dot(up.call(q)) < 0.0:
			for fi in ECO.face_count(o):
				_flip(o, fi)


## The Coons grid over a 2D ring of 2(a + b) points: g[i][j], i 0..a, j 0..b (the ring on its border).
static func _coons2(ring: PackedVector2Array, a: int, b: int) -> Array:
	var n := ring.size()
	var B := func(i: int) -> Vector2: return ring[i]
	var R := func(j: int) -> Vector2: return ring[a + j]
	var T := func(i: int) -> Vector2: return ring[a + b + (a - i)]
	var L := func(j: int) -> Vector2: return ring[(n - j) % n]
	var g := []
	for i in a + 1:
		var col := []
		for j in b + 1:
			var u := float(i) / a
			var v := float(j) / b
			var q: Vector2
			if j == 0:
				q = B.call(i)
			elif j == b:
				q = T.call(i)
			elif i == 0:
				q = L.call(j)
			elif i == a:
				q = R.call(j)
			else:
				q = (1.0 - v) * (B.call(i) as Vector2) + v * (T.call(i) as Vector2) + (1.0 - u) * (L.call(j) as Vector2) + u * (R.call(j) as Vector2) \
					- ((1.0 - u) * (1.0 - v) * ring[0] + u * (1.0 - v) * ring[a] + u * v * ring[a + b] + (1.0 - u) * v * ring[2 * a + b])
			col.append(q)
		g.append(col)
	return g


static func _grid_points(o: Dictionary, g: Array, map: Callable, rim_only := false) -> Array:
	var out := []
	var a := g.size() - 1
	var b := (g[0] as Array).size() - 1
	for i in a + 1:
		var col := []
		for j in b + 1:
			if rim_only and i > 0 and i < a and j > 0 and j < b:
				col.append(-1)
			else:
				col.append(_add_point(o, map.call(g[i][j])))
		out.append(col)
	return out


## The grid's border as a ring, in the outline's order.
static func _grid_ring(gi: Array, a: int, b: int) -> PackedInt32Array:
	var r := PackedInt32Array()
	for i in a:
		r.append(gi[i][0])
	for j in b:
		r.append(gi[a][j])
	for i in range(a, 0, -1):
		r.append(gi[i][b])
	for j in range(b, 0, -1):
		r.append(gi[0][j])
	return r


static func _grid_faces(o: Dictionary, gi: Array, a: int, b: int, flip: bool, slot: int) -> void:
	for i in a:
		for j in b:
			if flip:
				_add_face(o, gi[i][j], gi[i][j + 1], gi[i + 1][j + 1], gi[i + 1][j], slot)
			else:
				_add_face(o, gi[i][j], gi[i + 1][j], gi[i + 1][j + 1], gi[i][j + 1], slot)


# --- closing and joining ---------------------------------------------------------------------------------------

## A ring of 2(a + b) points of `o` (in order) filled with an a x b grid of quads - the only way a hole is closed.
## The inner points from the ring's Coons patch; wound to match the faces already on the ring (else the ring's own
## turn). Defaults: a = count / 4, b = count / 2 - a. The new faces' indices.
static func cap(o: Dictionary, ring: PackedInt32Array, a := -1, b := -1, slot := 0) -> PackedInt32Array:
	var n := ring.size()
	var made := PackedInt32Array()
	if n < 4 or n % 2 != 0:
		push_error("ec_kit.cap: a ring of %d points (an even count, 4 or more)" % n)
		return made
	if a < 1:
		a = maxi(1, n / 4)
	b = n / 2 - a
	if b < 1:
		push_error("ec_kit.cap: a %d x %d grid for %d points" % [a, b, n])
		return made
	var p: PackedVector3Array = o["p"]
	var P := func(k: int) -> Vector3: return p[ring[k % n]]
	var gi := []
	for i in a + 1:
		var col := []
		for j in b + 1:
			if j == 0:
				col.append(ring[i])
			elif i == a:
				col.append(ring[a + j])
			elif j == b:
				col.append(ring[a + b + (a - i)])
			elif i == 0:
				col.append(ring[(n - j) % n])
			else:
				var u := float(i) / a
				var v := float(j) / b
				var q: Vector3 = (1.0 - v) * (P.call(i) as Vector3) + v * (P.call(a + b + (a - i)) as Vector3) \
					+ (1.0 - u) * (P.call(n - j) as Vector3) + u * (P.call(a + j) as Vector3) \
					- ((1.0 - u) * (1.0 - v) * (P.call(0) as Vector3) + u * (1.0 - v) * (P.call(a) as Vector3) \
					+ u * v * (P.call(a + b) as Vector3) + (1.0 - u) * v * (P.call(2 * a + b) as Vector3))
				col.append(_add_point(o, q))
		gi.append(col)
	var flip := _has_directed(o, ring[0], ring[1])
	var nf := ECO.face_count(o)
	_grid_faces(o, gi, a, b, flip, slot)
	for fi in range(nf, ECO.face_count(o)):
		made.append(fi)
	return made


## Quads between two loops of equal count (`segs` across; the points between them in a straight line). closed: the
## loops wrap round. Wound to match the faces already on either loop.
static func bridge(o: Dictionary, loop_a: PackedInt32Array, loop_b: PackedInt32Array, segs := 1, closed := true, slot := 0) -> Dictionary:
	if loop_a.size() != loop_b.size() or loop_a.size() < 2:
		push_error("ec_kit.bridge: loops of %d and %d points (loop cut to match)" % [loop_a.size(), loop_b.size()])
		return o
	segs = maxi(1, segs)
	var p: PackedVector3Array = o["p"]
	var rows := [loop_a]
	for s in range(1, segs):
		var r := PackedInt32Array()
		for k in loop_a.size():
			r.append(_add_point(o, p[loop_a[k]].lerp(p[loop_b[k]], float(s) / segs)))
		rows.append(r)
	rows.append(loop_b)
	var flip := _has_directed(o, loop_a[0], loop_a[1]) or _has_directed(o, loop_b[1], loop_b[0])
	var nf := ECO.face_count(o)
	for s in segs:
		_band(o, rows[s], rows[s + 1], closed, func(_j: int) -> int: return slot)
	if flip:
		for fi in range(nf, ECO.face_count(o)):
			_flip(o, fi)
	return o


# --- face operations -------------------------------------------------------------------------------------------

## Each face of `faces` inset by `d` (m): a smaller face of its own material inside a ring of 4 quads.
static func inset(o: Dictionary, faces: PackedInt32Array, d: float) -> Dictionary:
	for fi in faces:
		var c := ECO.face(o, fi)
		var p: PackedVector3Array = o["p"]
		var q := PackedInt32Array()
		for i in 4:
			var at := p[c[i]]
			var e1 := (p[c[(i + 1) % 4]] - at).normalized()
			var e2 := (p[c[(i + 3) % 4]] - at).normalized()
			var bis := (e1 + e2).normalized()
			var s := maxf(e1.cross(bis).length(), 0.1)
			q.append(_add_point(o, at + bis * d / s))
		var f: PackedInt32Array = o["f"]
		var slot := (o["fm"] as PackedInt32Array)[fi]
		for i in 4:
			f[fi * 4 + i] = q[i]
		o["f"] = f
		for i in 4:
			var j := (i + 1) % 4
			var nf := _add_face(o, c[i], c[j], q[j], q[i], slot)
			_copy_fa(o, fi, nf)
	return o


## The faces `faces` pushed out `d` (m) along their normals, region by region (faces joined by edges move together):
## each region's rim edge gets a side quad (its corner 0 at the old rim, so the side's v runs up); the rim edges'
## shapes copied onto the new rim, flags kept; side faces in the material of the face they rose from.
static func extrude_faces(o: Dictionary, faces: PackedInt32Array, d: float) -> Dictionary:
	var sel := {}
	for fi in faces:
		sel[fi] = true
	var f: PackedInt32Array = o["f"]
	# regions: faces joined by an edge
	var parent := {}
	for fi in sel:
		parent[fi] = fi
	var find := func(x: int) -> int:
		while parent[x] != x:
			x = parent[x]
		return x
	var by_edge := {}
	for fi in sel:
		for s in 4:
			var k := ECO.ekey(f[fi * 4 + s], f[fi * 4 + (s + 1) % 4])
			if by_edge.has(k):
				parent[find.call(fi)] = find.call(by_edge[k])
			else:
				by_edge[k] = fi
	var regions := {}
	for fi in sel:
		var r: int = find.call(fi)
		if not regions.has(r):
			regions[r] = []
		regions[r].append(fi)
	for r in regions:
		_extrude_region(o, regions[r], d)
	_compact(o)
	return o


static func _extrude_region(o: Dictionary, rf: Array, d: float) -> void:
	var f: PackedInt32Array = o["f"]
	var p: PackedVector3Array = o["p"]
	var nrm := {}
	var uses := {}
	for fi: int in rf:
		var n := _newell_of(o, fi).normalized()
		for s in 4:
			var a := f[fi * 4 + s]
			nrm[a] = (nrm.get(a, Vector3.ZERO) as Vector3) + n
			var k := ECO.ekey(a, f[fi * 4 + (s + 1) % 4])
			uses[k] = int(uses.get(k, 0)) + 1
	var moved := {}
	for a: int in nrm:
		var dir := (nrm[a] as Vector3).normalized()
		moved[a] = _add_point(o, p[a] + dir * d)
	p = o["p"]
	var e: Dictionary = o["e"]
	var rims := []
	for fi: int in rf:
		for s in 4:
			var a := f[fi * 4 + s]
			var b := f[fi * 4 + (s + 1) % 4]
			var k := ECO.ekey(a, b)
			if int(uses[k]) == 1:
				rims.append([a, b, (o["fm"] as PackedInt32Array)[fi], fi])
	# (edge records: interior ones move with their points, rim ones are copied up)
	var moved_recs := []
	for k: Vector2i in e.keys():
		if uses.has(k):
			var r: Dictionary = e[k]
			var off := (p[moved[k.x]] - p[k.x] + p[moved[k.y]] - p[k.y]) * 0.5
			var c := PackedVector3Array()
			for q in (r.get("c", PackedVector3Array()) as PackedVector3Array):
				c.append(q + off)
			moved_recs.append([moved[k.x], moved[k.y], int(r.get("k", 0)), c, int(r.get("s", 0))])
			if int(uses[k]) != 1:
				e.erase(k)
	for fi: int in rf:
		for s in 4:
			f[fi * 4 + s] = moved[f[fi * 4 + s]]
	o["f"] = f
	for m: Array in moved_recs:
		ECO.set_edge(o, m[0], m[1], m[2], m[3], m[4])   # (controls ran from the old k.x to k.y: from m[0] to m[1])
	for rm: Array in rims:
		var nf := _add_face(o, rm[0], rm[1], moved[rm[1]], moved[rm[0]], rm[2])
		_copy_fa(o, rm[3], nf)


## A ring of edges across quads, from `edge` (Vector2i of two points) through each quad's opposite side both ways (to
## an open rim or round to the start), cut `n` times evenly: every quad in the ring split into n + 1. The cut edges
## keep their shape (split, not straightened); the new edges across the quads are lines.
static func loop_cut(o: Dictionary, edge: Vector2i, n := 1) -> Dictionary:
	if n < 1:
		return o
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	if not ef.has(ECO.ekey(edge.x, edge.y)):
		push_error("ec_kit.loop_cut: no edge %s" % str(edge))
		return o
	var f: PackedInt32Array = o["f"]
	var dir := {ECO.ekey(edge.x, edge.y): edge}
	var ring_faces := {}
	var queue := [edge]
	while not queue.is_empty():
		var e: Vector2i = queue.pop_back()
		for fi in (ef.get(ECO.ekey(e.x, e.y), PackedInt32Array()) as PackedInt32Array):
			if ring_faces.has(fi):
				continue
			var s := _side_of(f, fi, e.x, e.y)
			if s < 0:
				continue
			ring_faces[fi] = s
			var a := f[fi * 4 + s]
			var c := f[fi * 4 + (s + 2) % 4]
			var dd := f[fi * 4 + (s + 3) % 4]
			var opp := Vector2i(dd, c) if e.x == a else Vector2i(c, dd)
			var ok := ECO.ekey(opp.x, opp.y)
			if not dir.has(ok):
				dir[ok] = opp
				queue.append(opp)
	# split every ring edge from its x side: n new points
	var pts := {}
	var p: PackedVector3Array = o["p"]
	for k: Vector2i in dir:
		var x: int = dir[k].x
		var y: int = dir[k].y
		var cur := ECO.edge(o, x, y)
		var from := x
		var list := PackedInt32Array([x])
		var subs := []
		for i in n:
			var left := n + 1 - i   # (pieces left of the remainder)
			var sp := ECC.split(cur, p[from], p[y], 1.0 / left)
			var m := _add_point(o, sp["point"])
			p = o["p"]
			subs.append([from, m, sp["first"]])
			list.append(m)
			from = m
			cur = sp["second"]
		subs.append([from, y, cur])
		list.append(y)
		(o["e"] as Dictionary).erase(k)
		for sb: Array in subs:
			var ed: Dictionary = sb[2]
			ECO.set_edge(o, sb[0], sb[1], int(ed["k"]), ed["c"], int(ed["s"]))
		pts[k] = list
	var along := func(a: int, b: int) -> PackedInt32Array:
		var l: PackedInt32Array = pts[ECO.ekey(a, b)]
		if l[0] == a:
			return l
		var r := l.duplicate()
		r.reverse()
		return r
	for fi: int in ring_faces:
		var s: int = ring_faces[fi]
		f = o["f"]
		var a := f[fi * 4 + s]
		var b := f[fi * 4 + (s + 1) % 4]
		var c := f[fi * 4 + (s + 2) % 4]
		var dd := f[fi * 4 + (s + 3) % 4]
		var A: PackedInt32Array = along.call(a, b)
		var D: PackedInt32Array = along.call(dd, c)
		var slot := (o["fm"] as PackedInt32Array)[fi]
		# (the face itself the first piece - its corner 0 where it was)
		var first := [A[0], A[1], D[1], D[0]]
		for i in 4:
			f[fi * 4 + (s + i) % 4] = first[i]
		o["f"] = f
		for i in range(1, n + 1):
			var nf := _add_face(o, A[i], A[i + 1], D[i + 1], D[i], slot)
			_copy_fa(o, fi, nf)
	return o


static func _side_of(f: PackedInt32Array, fi: int, a: int, b: int) -> int:
	for s in 4:
		var x := f[fi * 4 + s]
		var y := f[fi * 4 + (s + 1) % 4]
		if (x == a and y == b) or (x == b and y == a):
			return s
	return -1


# --- mirror, paint, place, merge -------------------------------------------------------------------------------

## The object's mirror property (bits ECO.MIRROR_X / Y / Z: mirrored across its own planes when meshed).
static func mirror(o: Dictionary, axes: int) -> Dictionary:
	o["mirror"] = axes
	return o


## A real mirrored copy across the layer's plane `axis` (0 X, 1 Y, 2 Z) - for left / right parts: points and place
## mirrored, faces wound back outward. Its id: `id`, else "#L" <-> "#R" swapped, else "<id>#m".
static func mirrored_copy(o: Dictionary, axis := 0, id := "") -> Dictionary:
	var c := ECO.copy(o)
	var m := Vector3.ONE
	m[axis] = -1.0
	var M := Basis.from_scale(m)
	var p: PackedVector3Array = c["p"]
	for i in p.size():
		p[i] = p[i] * m
	c["p"] = p
	for k in (c["e"] as Dictionary):
		var cc: PackedVector3Array = c["e"][k].get("c", PackedVector3Array())
		for i in cc.size():
			cc[i] = cc[i] * m
		c["e"][k]["c"] = cc
	for fi in ECO.face_count(c):
		_flip(c, fi)
	var xf: Transform3D = c.get("xf", Transform3D.IDENTITY)
	c["xf"] = Transform3D(M * xf.basis * M, xf.origin * m)
	var oid := str(o["id"])
	if id == "":
		id = oid.replace("#L", "#R") if oid.contains("#L") else (oid.replace("#R", "#L") if oid.contains("#R") else oid + "#m")
	c["id"] = id
	c["name"] = id.get_file()
	return _emit(c)


## Faces `faces` given material `slot` (an index, or a material id - added to the object's materials if new).
static func paint(o: Dictionary, faces: PackedInt32Array, slot: Variant) -> Dictionary:
	var s := _slot(o, slot)
	var fm: PackedInt32Array = o["fm"]
	for fi in faces:
		fm[fi] = s
	o["fm"] = fm
	return o


## Every face given the material `fn` says (Callable(centre, normal) -> slot or material id): zones, paint schemes.
static func paint_by(o: Dictionary, fn: Callable) -> Dictionary:
	var fm: PackedInt32Array = o["fm"]
	var p: PackedVector3Array = o["p"]
	var f: PackedInt32Array = o["f"]
	for fi in ECO.face_count(o):
		var c := (p[f[fi * 4]] + p[f[fi * 4 + 1]] + p[f[fi * 4 + 2]] + p[f[fi * 4 + 3]]) * 0.25
		fm[fi] = _slot(o, fn.call(c, _newell_of(o, fi).normalized()))
	o["fm"] = fm
	return o


static func _slot(o: Dictionary, s: Variant) -> int:
	if s is int:
		return s
	var id := str(s)
	var mats := PackedStringArray(o["mats"])
	var i := mats.find(id)
	if i < 0:
		mats.append(id)
		o["mats"] = mats
		i = mats.size() - 1
	return i


## The object moved: `xf` applied over its place in the layer.
static func place(o: Dictionary, xf: Transform3D) -> Dictionary:
	o["xf"] = xf * (o.get("xf", Transform3D.IDENTITY) as Transform3D)
	return o


## Object `b` merged into `a` (same layer, one object): its points brought into a's space, materials matched by id,
## and its open rim welded onto a's where they meet (within WELD). `b` taken out of the current layer if it's there.
## Returns a.
static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var t := (a.get("xf", Transform3D.IDENTITY) as Transform3D).affine_inverse() * (b.get("xf", Transform3D.IDENTITY) as Transform3D)
	var rim_a := _rim_points(a)
	var rim_b := _rim_points(b)
	var pa: PackedVector3Array = a["p"]
	var map := PackedInt32Array()
	var bp: PackedVector3Array = b["p"]
	for i in bp.size():
		var q := t * bp[i]
		var hit := -1
		if rim_b.has(i):
			for j: int in rim_a:
				if pa[j].distance_squared_to(q) < WELD * WELD:
					hit = j
					break
		map.append(hit if hit >= 0 else _add_point(a, q, (b["pf"] as PackedByteArray)[i]))
		pa = a["p"]
	var slots := PackedInt32Array()
	for id in PackedStringArray(b["mats"]):
		slots.append(_slot(a, id))
	var bf: PackedInt32Array = b["f"]
	var bfa: Variant = b.get("fa")
	if bfa is PackedColorArray and not a.get("fa") is PackedColorArray:
		var fa := PackedColorArray()
		fa.resize(ECO.face_count(a))
		fa.fill(Color.WHITE)
		a["fa"] = fa
	for fi in bf.size() / 4:
		var nf := _add_face(a, map[bf[fi * 4]], map[bf[fi * 4 + 1]], map[bf[fi * 4 + 2]], map[bf[fi * 4 + 3]], slots[(b["fm"] as PackedInt32Array)[fi]])
		if bfa is PackedColorArray:
			var afa: PackedColorArray = a["fa"]
			afa[nf] = (bfa as PackedColorArray)[fi]
	for k: Vector2i in (b["e"] as Dictionary):
		var r: Dictionary = b["e"][k]
		var c := PackedVector3Array()
		for q in (r.get("c", PackedVector3Array()) as PackedVector3Array):
			c.append(t * q)
		ECO.set_edge(a, map[k.x], map[k.y], int(r.get("k", 0)), c, int(r.get("s", 0)))
	_unemit(b)
	return a


static func _rim_points(o: Dictionary) -> Dictionary:
	var out := {}
	for k: Vector2i in ECO.rim_edges(o):
		out[k.x] = true
		out[k.y] = true
	return out


# --- layers and models -----------------------------------------------------------------------------------------

## A layer (ECL, §1.2 - ec_model.gd's): its objects; opts part (a moving part's AssetParts id), pivot (ShipRig's
## move), xf, weight, visible, locked, state_of (Callable(object) -> state: set on each).
static func layer(id: String, name: String, objects: Array, opts := {}) -> Dictionary:
	var sf: Callable = opts.get("state_of", Callable())
	if sf.is_valid():
		for o: Dictionary in objects:
			o["state"] = int(sf.call(o))
	return ECM.layer(id, name, objects, opts)


## A model (ECM, §1.2) of these layers.
static func model(name: String, layers := []) -> Dictionary:
	return ECM.make(name, layers)


## A new model made current for this thread (its objects into layer "body" until begin_layer). `decl`: the look's
## LAYERS ([[id, name]...]) - names for begin_layer, and what finish checks.
static func start(name: String, decl := []) -> Dictionary:
	var m := model(name)
	_alock.lock()
	_active[OS.get_thread_caller_id()] = {"model": m, "layer": "body", "decl": decl}
	_alock.unlock()
	return m


## The model's objects from now on into layer `id` (made if missing; name: given, else the LAYERS entry's). opts:
## part, pivot, xf. The layer.
static func begin_layer(m: Dictionary, id: String, name := "", opts := {}) -> Dictionary:
	var rec := _rec(m)
	if name == "":
		for d: Array in (rec.get("decl", []) as Array):
			if str(d[0]) == id and d.size() > 1:
				name = str(d[1])
	var L := _layer_in(m, id, name, opts)
	rec["layer"] = id
	return L


## Back to layer "body".
static func end_layer(m: Dictionary) -> Dictionary:
	var rec := _rec(m)
	rec["layer"] = "body"
	return _layer_in(m, "body", "", {})


## An object put into the model's current layer (or `layer_id`) by hand - what makers do by themselves.
static func add(m: Dictionary, o: Dictionary, layer_id := "") -> Dictionary:
	var rec := _rec(m)
	_put_in(m, o, layer_id if layer_id != "" else str(rec.get("layer", "body")), rec)
	return o


## The model done: no longer this thread's current one; empty layers left out (but "body"). Errors (an undeclared
## layer) pushed. The ECM.
static func finish(m: Dictionary) -> Dictionary:
	var decl: Array = []
	_alock.lock()
	var tid := OS.get_thread_caller_id()
	if _active.has(tid) and _active[tid]["model"] == m:
		decl = _active[tid]["decl"]
		_active.erase(tid)
	_alock.unlock()
	m["layers"] = (m["layers"] as Array).filter(func(L: Dictionary) -> bool: return L["id"] == "body" or not (L["objects"] as Array).is_empty())
	if not decl.is_empty():
		var err := check_layers(m, decl)
		if err != "":
			push_error("ec_kit: %s" % err)
	return m


## "" when every layer the model uses is in `decl` (a look's LAYERS: [[id, name]...] or ids), else what's missing.
static func check_layers(m: Dictionary, decl: Array) -> String:
	var ids := {}
	for d: Variant in decl:
		ids[str(d[0]) if d is Array else str(d)] = true
	var missing := []
	for L: Dictionary in m["layers"]:
		if not ids.has(L["id"]) and not (L["objects"] as Array).is_empty():
			missing.append(L["id"])
	return "" if missing.is_empty() else "layers not in LAYERS: %s" % ", ".join(missing)


static func _rec(m: Dictionary) -> Dictionary:
	_alock.lock()
	var tid := OS.get_thread_caller_id()
	if not _active.has(tid) or _active[tid]["model"] != m:
		_active[tid] = {"model": m, "layer": "body", "decl": []}
	var rec: Dictionary = _active[tid]
	_alock.unlock()
	return rec


static func _layer_in(m: Dictionary, id: String, name: String, opts: Dictionary) -> Dictionary:
	for L: Dictionary in m["layers"]:
		if L["id"] == id:
			for k in ["part", "pivot", "xf"]:
				if opts.has(k):
					L[k] = opts[k]
			if name != "":
				L["name"] = name
			return L
	var part := str(opts.get("part", id.substr(5) if id.begins_with("part:") else ""))
	var o2 := opts.duplicate()
	o2["part"] = part
	var L := layer(id, name if name != "" else ("Body" if id == "body" else id), [], o2)
	(m["layers"] as Array).append(L)
	return L


## (`rec`: the thread's own record - the ids taken are kept there from one part to the next, looked over again only when
## the model isn't as this left it. Listed afresh for every part, a camp's mast of 4467 parts took 4.6 s.)
static func _put_in(m: Dictionary, o: Dictionary, layer_id: String, rec: Dictionary) -> void:
	var L := _layer_in(m, layer_id, "", {})
	var id := str(o["id"])
	if not id.contains("/"):
		var pre := "body" if layer_id == "body" else (str(L["part"]) if str(L["part"]) != "" else layer_id.trim_prefix("part:"))
		id = pre + "/" + id
	var n := 0
	for l2: Dictionary in m["layers"]:
		n += (l2["objects"] as Array).size()
	var taken: Dictionary = rec.get("taken", {})
	var next: Dictionary = rec.get("next", {})   # (an id -> the first number not tried for it yet)
	var last: Variant = rec.get("last")
	if int(rec.get("n", -1)) != n or not last is Dictionary or last["id"] != rec["last_id"]:
		taken = {}
		next = {}
		for l2: Dictionary in m["layers"]:
			for x: Dictionary in l2["objects"]:
				taken[x["id"]] = true
	if taken.has(id):
		var k := int(next.get(id, 2))
		while taken.has("%s.%d" % [id, k]):
			k += 1
		next[id] = k + 1
		id = "%s.%d" % [id, k]
	o["id"] = id
	o["name"] = id.get_file()
	(L["objects"] as Array).append(o)
	taken[id] = true
	rec["taken"] = taken
	rec["next"] = next
	rec["last"] = o
	rec["last_id"] = id
	rec["n"] = n + 1


## A made object into this thread's current model, if there is one.
static func _emit(o: Dictionary) -> Dictionary:
	_alock.lock()
	var rec: Variant = _active.get(OS.get_thread_caller_id())
	_alock.unlock()
	if rec is Dictionary:
		_put_in(rec["model"], o, str(rec["layer"]), rec)
	return o


static func _unemit(o: Dictionary) -> void:
	_alock.lock()
	var rec: Variant = _active.get(OS.get_thread_caller_id())
	_alock.unlock()
	if rec is Dictionary:
		for L: Dictionary in rec["model"]["layers"]:
			var objs: Array = L["objects"]
			for i in objs.size():
				if is_same(objs[i], o):
					objs.remove_at(i)
					return


# --- helpers ---------------------------------------------------------------------------------------------------

## (A point / a quad added - as ECO.add_point / add_face, through typed locals: `(o["p"] as PackedVector3Array)
## .append()` appends to a copy in Godot 4.7, a local typed from the dictionary shares its array.)
static func _add_point(o: Dictionary, at: Vector3, flags := 0) -> int:
	var p: PackedVector3Array = o["p"]
	var pf: PackedByteArray = o["pf"]
	p.append(at)
	pf.append(flags)
	return p.size() - 1


static func _add_face(o: Dictionary, a: int, b: int, c: int, d: int, slot := 0) -> int:
	var f: PackedInt32Array = o["f"]
	var fm: PackedInt32Array = o["fm"]
	f.append_array(PackedInt32Array([a, b, c, d]))
	fm.append(slot)
	if o.get("fa") is PackedColorArray:
		var fa: PackedColorArray = o["fa"]
		fa.append(Color.WHITE)
	if o.get("fuv") is PackedFloat32Array:
		var fuv: PackedFloat32Array = o["fuv"]
		fuv.append_array(PackedFloat32Array([0, 0, 1, 0, 1, 1, 0, 1]))
	return f.size() / 4 - 1


static func _edge_keys(o: Dictionary) -> Array:
	var f: PackedInt32Array = o["f"]
	var seen := {}
	for fi in f.size() / 4:
		for s in 4:
			seen[ECO.ekey(f[fi * 4 + s], f[fi * 4 + (s + 1) % 4])] = true
	return seen.keys()


static func _all_sharp(o: Dictionary) -> void:
	for k: Vector2i in _edge_keys(o):
		var e := ECO.edge(o, k.x, k.y)
		ECO.set_edge(o, k.x, k.y, int(e["k"]), e["c"], int(e["s"]) | ECO.SHARP)


static func _sharpen_loop(o: Dictionary, ring: PackedInt32Array, closed: bool) -> void:
	var n := ring.size()
	for j in (n if closed else n - 1):
		var a := ring[j]
		var b := ring[(j + 1) % n]
		var e := ECO.edge(o, a, b)
		ECO.set_edge(o, a, b, int(e["k"]), e["c"], int(e["s"]) | ECO.SHARP)


## Whether a face already runs a -> b.
static func _has_directed(o: Dictionary, a: int, b: int) -> bool:
	var f: PackedInt32Array = o["f"]
	for fi in f.size() / 4:
		for s in 4:
			if f[fi * 4 + s] == a and f[fi * 4 + (s + 1) % 4] == b:
				return true
	return false


## A face wound the other way (corner 0 kept).
static func _flip(o: Dictionary, fi: int) -> void:
	var f: PackedInt32Array = o["f"]
	var t := f[fi * 4 + 1]
	f[fi * 4 + 1] = f[fi * 4 + 3]
	f[fi * 4 + 3] = t
	o["f"] = f
	var fuv: Variant = o.get("fuv")
	if fuv is PackedFloat32Array:
		var u: PackedFloat32Array = fuv
		for k in 2:
			var x := u[fi * 8 + 2 + k]
			u[fi * 8 + 2 + k] = u[fi * 8 + 6 + k]
			u[fi * 8 + 6 + k] = x
		o["fuv"] = u


static func _newell(q: Array) -> Vector3:
	var n := Vector3.ZERO
	for i in q.size():
		var a: Vector3 = q[i]
		var b: Vector3 = q[(i + 1) % q.size()]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return n


static func _newell_of(o: Dictionary, fi: int) -> Vector3:
	var p: PackedVector3Array = o["p"]
	var f: PackedInt32Array = o["f"]
	return _newell([p[f[fi * 4]], p[f[fi * 4 + 1]], p[f[fi * 4 + 2]], p[f[fi * 4 + 3]]])


## Every face turned to face out: a closed cage by its signed volume, an open one by its faces against its middle.
static func _outward(o: Dictionary) -> void:
	var p: PackedVector3Array = o["p"]
	var f: PackedInt32Array = o["f"]
	var nf := f.size() / 4
	if nf == 0:
		return
	var score := 0.0
	if ECO.is_closed(o):
		for fi in nf:
			var a := p[f[fi * 4]]
			var b := p[f[fi * 4 + 1]]
			var c := p[f[fi * 4 + 2]]
			var d := p[f[fi * 4 + 3]]
			score += a.dot(b.cross(c)) + a.dot(c.cross(d))
	else:
		var mid := Vector3.ZERO
		var used := 0
		for i in f:
			mid += p[i]
			used += 1
		mid /= maxf(used, 1)
		for fi in nf:
			var c := (p[f[fi * 4]] + p[f[fi * 4 + 1]] + p[f[fi * 4 + 2]] + p[f[fi * 4 + 3]]) * 0.25
			score += _newell_of(o, fi).dot(c - mid)
	if score < 0.0:
		for fi in nf:
			_flip(o, fi)


static func _copy_fa(o: Dictionary, from: int, to: int) -> void:
	var fa: Variant = o.get("fa")
	if fa is PackedColorArray:
		var a: PackedColorArray = fa
		a[to] = a[from]
		o["fa"] = a


## Points no face uses taken out (faces, edge records, flags and weights renumbered; the order kept).
static func _compact(o: Dictionary) -> void:
	var p: PackedVector3Array = o["p"]
	var f: PackedInt32Array = o["f"]
	var used := PackedByteArray()
	used.resize(p.size())
	for i in f:
		used[i] = 1
	var ng: Variant = o.get("ng")
	if ng is PackedInt32Array:
		for i in (ng as PackedInt32Array):
			used[i] = 1
	if not used.has(0):
		return
	var map := PackedInt32Array()
	map.resize(p.size())
	var np := PackedVector3Array()
	var npf := PackedByteArray()
	var pf: PackedByteArray = o["pf"]
	var wb: Variant = o.get("wb")
	var ww: Variant = o.get("ww")
	var nwb := PackedInt32Array()
	var nww := PackedFloat32Array()
	for i in p.size():
		if used[i]:
			map[i] = np.size()
			np.append(p[i])
			npf.append(pf[i])
			if wb is PackedInt32Array:
				nwb.append_array((wb as PackedInt32Array).slice(i * 4, i * 4 + 4))
			if ww is PackedFloat32Array:
				nww.append_array((ww as PackedFloat32Array).slice(i * 4, i * 4 + 4))
		else:
			map[i] = -1
	for i in f.size():
		f[i] = map[f[i]]
	if ng is PackedInt32Array:   # (the n-gons' corners renumbered too)
		var g: PackedInt32Array = ng
		for i in g.size():
			g[i] = map[g[i]]
		o["ng"] = g
	var ne := {}
	var e: Dictionary = o["e"]
	for k: Vector2i in e:
		if map[k.x] >= 0 and map[k.y] >= 0:
			ne[Vector2i(map[k.x], map[k.y])] = e[k]
	o["p"] = np
	o["pf"] = npf
	o["f"] = f
	o["e"] = ne
	if wb is PackedInt32Array:
		o["wb"] = nwb
	if ww is PackedFloat32Array:
		o["ww"] = nww
