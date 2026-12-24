extends RefCounted
## An ECurve object's edge shapes (design §1.1, §1.5): a line, a Bezier path (2 handles a span, 3n-1 controls for n
## spans) or an exact 3-point arc - an edge `{k, c, s}` with its controls running from point `a` to point `b` (as
## ec_object.gd's edge(o, a, b) gives it). Sampled by arc length (both faces of an edge get the very same points: no
## cracks), split at t (de Casteljau; an arc into two arcs), auto (Catmull-Rom) handles from the loop's neighbours.
## Moved out of the editor's ct_base.gd (sample, path_pts, arc3, _path_span) so the game needs nothing from the
## editor. Plain data, any thread. No class name: `const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")`.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const LINE := 0
const BEZIER := 1
const ARC := 2
const AUTO := 4
## Steps a Bezier span is measured in (its arc-length table; Newton steps go the rest of the way).
const TABLE := 8


## The edge a -> b of object `o` ready to sample: an AUTO edge given its handles from the loop's neighbours (a
## one-span Bezier), the controls running from a to b.
static func of(o: Dictionary, a: int, b: int) -> Dictionary:
	var e := ECO.edge(o, a, b)
	if int(e["s"]) & AUTO:
		var p: PackedVector3Array = o["p"]
		var prev := ECO.loop_next(o, b, a)
		var nxt := ECO.loop_next(o, a, b)
		e["k"] = BEZIER
		e["c"] = auto_handles(p[prev] if prev >= 0 else Vector3.INF, p[a], p[b], p[nxt] if nxt >= 0 else Vector3.INF)
	return e


## Catmull-Rom handles for the span a -> b with the loop's points before a (`prev`) and after b (`next`; INF - none:
## the span leaves / arrives straight at that end): [h1, h2].
static func auto_handles(prev: Vector3, a: Vector3, b: Vector3, next: Vector3) -> PackedVector3Array:
	var p0 := prev if prev != Vector3.INF else a * 2.0 - b
	var p3 := next if next != Vector3.INF else b * 2.0 - a
	return PackedVector3Array([a + (b - p0) / 6.0, b - (p3 - a) / 6.0])


## The edge the other way round (b -> a).
static func reversed(e: Dictionary) -> Dictionary:
	var c := PackedVector3Array(e.get("c", PackedVector3Array()))
	c.reverse()
	return {"k": int(e.get("k", LINE)), "c": c, "s": int(e.get("s", 0))}


## Object `o`'s edge records in flat lists, as the native library takes them (AUTO ones with their handles worked out):
## [points (x, y an edge), kinds, where each one's controls start (and the end), the controls]; `only`: these edges.
static func packed(o: Dictionary, only: Variant = null) -> Array:
	var E: Dictionary = o.get("e", {})
	var ek := PackedInt32Array()
	var kd := PackedInt32Array()
	var at := PackedInt32Array()
	var cs := PackedVector3Array()
	for k: Vector2i in (E if only == null else only):
		var r: Dictionary = E[k]
		if int(r.get("s", 0)) & AUTO:
			r = of(o, k.x, k.y)
		ek.append(k.x)
		ek.append(k.y)
		kd.append(int(r.get("k", LINE)))
		at.append(cs.size())
		cs.append_array(r.get("c", PackedVector3Array()))
	at.append(cs.size())
	return [ek, kd, at, cs]


# --- Bezier spans -----------------------------------------------------------------------------------

## A Bezier edge's spans: [[p0, p1, p2, p3]...] (a path with too few controls: none).
static func spans(e: Dictionary, a: Vector3, b: Vector3) -> Array:
	var c: PackedVector3Array = e.get("c", PackedVector3Array())
	var n := (c.size() + 1) / 3
	var out: Array = []
	if n < 1 or c.size() != 3 * n - 1:
		return out
	for j in n:
		var p0 := a if j == 0 else c[3 * j - 1]
		var p3 := b if j == n - 1 else c[3 * j + 2]
		out.append([p0, c[3 * j], c[3 * j + 1], p3])
	return out


## The controls of spans `sp` (as an edge keeps them: the ends left out).
static func controls_of(sp: Array) -> PackedVector3Array:
	var c := PackedVector3Array()
	for j in sp.size():
		if j > 0:
			c.append(sp[j][0])
		c.append(sp[j][1])
		c.append(sp[j][2])
	return c


static func cubic(s: Array, t: float) -> Vector3:
	var u := 1.0 - t
	return s[0] * (u * u * u) + s[1] * (3.0 * u * u * t) + s[2] * (3.0 * u * t * t) + s[3] * (t * t * t)


static func cubic_d(s: Array, t: float) -> Vector3:
	var u := 1.0 - t
	return (s[1] - s[0]) * (3.0 * u * u) + (s[2] - s[1]) * (6.0 * u * t) + (s[3] - s[2]) * (3.0 * t * t)


## Span `s` split at t (de Casteljau): [left span, right span].
static func split_cubic(s: Array, t: float) -> Array:
	var p01: Vector3 = s[0].lerp(s[1], t)
	var p12: Vector3 = s[1].lerp(s[2], t)
	var p23: Vector3 = s[2].lerp(s[3], t)
	var q0 := p01.lerp(p12, t)
	var q1 := p12.lerp(p23, t)
	var m := q0.lerp(q1, t)
	return [[s[0], p01, q0, m], [m, q1, p23, s[3]]]


# --- Arcs -------------------------------------------------------------------------------------------

## The circle of the arc a -> b through m: {ctr, r, u, v, ang} (points at ctr + (u cos t + v sin t) r, t from 0 to ang);
## {} - the three in a row (a line).
static func arc_frame(a: Vector3, b: Vector3, m: Vector3) -> Dictionary:
	var ctr := circumcentre(a, m, b)
	if ctr == Vector3.INF:
		return {}
	var n := (m - a).cross(b - a).normalized()
	var u := (a - ctr).normalized()
	var v := n.cross(u)
	var ang := fposmod(atan2((b - ctr).dot(v), (b - ctr).dot(u)), TAU)
	return {"ctr": ctr, "r": a.distance_to(ctr), "u": u, "v": v, "ang": ang}


static func _arc_at(fr: Dictionary, t: float) -> Vector3:
	var x: float = float(fr["ang"]) * t
	return fr["ctr"] + (fr["u"] * cos(x) + fr["v"] * sin(x)) * float(fr["r"])


## The centre of the circle through three points (INF: they're in a row).
static func circumcentre(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var n := ab.cross(ac)
	var d := 2.0 * n.length_squared()
	if d < 1e-12:
		return Vector3.INF
	return a + (n.cross(ab) * ac.length_squared() + ac.cross(n) * ab.length_squared()) / d


# --- Along the edge ---------------------------------------------------------------------------------

## The point at curve parameter t (0 at a, 1 at b; a path's spans share it evenly; an arc's and a line's t is its
## arc length's share).
static func point(e: Dictionary, a: Vector3, b: Vector3, t: float) -> Vector3:
	match int(e.get("k", LINE)):
		BEZIER:
			var sp := spans(e, a, b)
			if sp.is_empty():
				return a.lerp(b, t)
			var x := clampf(t, 0.0, 1.0) * sp.size()
			var j := mini(int(x), sp.size() - 1)
			return cubic(sp[j], x - j)
		ARC:
			var fr := arc_frame(a, b, (e["c"] as PackedVector3Array)[0]) if (e.get("c", PackedVector3Array()) as PackedVector3Array).size() == 1 else {}
			if fr.is_empty():
				return a.lerp(b, t)
			return b if t >= 1.0 else (a if t <= 0.0 else _arc_at(fr, t))
	return a.lerp(b, t)


## The tangent (d point / dt) at curve parameter t.
static func tangent(e: Dictionary, a: Vector3, b: Vector3, t: float) -> Vector3:
	match int(e.get("k", LINE)):
		BEZIER:
			var sp := spans(e, a, b)
			if not sp.is_empty():
				var x := clampf(t, 0.0, 1.0) * sp.size()
				var j := mini(int(x), sp.size() - 1)
				return cubic_d(sp[j], x - j) * sp.size()
		ARC:
			var c: PackedVector3Array = e.get("c", PackedVector3Array())
			var fr := arc_frame(a, b, c[0]) if c.size() == 1 else {}
			if not fr.is_empty():
				var x: float = float(fr["ang"]) * t
				return (fr["v"] * cos(x) - fr["u"] * sin(x)) * float(fr["r"]) * float(fr["ang"])
	return b - a


## A Bezier path's arc-length table: {t: parameters, s: the length from a to each} (TABLE steps a span, each measured
## by Gauss-Legendre quadrature).
static func table(e: Dictionary, a: Vector3, b: Vector3) -> Dictionary:
	var sp := spans(e, a, b)
	var ts := PackedFloat64Array([0.0])
	var ss := PackedFloat64Array([0.0])
	var tot := 0.0
	var n := sp.size()
	for j in n:
		for i in range(1, TABLE + 1):
			tot += _seg_len(sp[j], float(i - 1) / TABLE, float(i) / TABLE)
			ts.append((j + float(i) / TABLE) / n)
			ss.append(tot)
	return {"t": ts, "s": ss, "spans": sp}


## Span `s`'s length from u0 to u1 (5-point Gauss-Legendre).
static func _seg_len(s: Array, u0: float, u1: float) -> float:
	const X := [-0.9061798459386640, -0.5384693101056831, 0.0, 0.5384693101056831, 0.9061798459386640]
	const W := [0.2369268850561891, 0.4786286704993665, 0.5688888888888889, 0.4786286704993665, 0.2369268850561891]
	var h := (u1 - u0) * 0.5
	var m := (u1 + u0) * 0.5
	var l := 0.0
	for k in 5:
		l += W[k] * cubic_d(s, m + h * X[k]).length()
	return l * h


## The edge's length.
static func length(e: Dictionary, a: Vector3, b: Vector3) -> float:
	match int(e.get("k", LINE)):
		BEZIER:
			if not spans(e, a, b).is_empty():
				var tb := table(e, a, b)
				var s: PackedFloat64Array = tb["s"]
				return s[s.size() - 1]
		ARC:
			var c: PackedVector3Array = e.get("c", PackedVector3Array())
			var fr := arc_frame(a, b, c[0]) if c.size() == 1 else {}
			if not fr.is_empty():
				return float(fr["r"]) * float(fr["ang"])
	return a.distance_to(b)


## The curve parameter at arc-length share `x` (0..1) along a Bezier path's table `tb`: the table's step found, then
## Newton steps on its span (exact to ~1e-9 of the length).
static func _t_of(tb: Dictionary, x: float) -> float:
	var ts: PackedFloat64Array = tb["t"]
	var ss: PackedFloat64Array = tb["s"]
	var sp: Array = tb["spans"]
	var n := sp.size()
	var want := clampf(x, 0.0, 1.0) * ss[ss.size() - 1]
	var lo := 0
	var hi := ss.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if ss[mid] < want:
			lo = mid
		else:
			hi = mid
	var seg := ss[hi] - ss[lo]
	var t := lerpf(ts[lo], ts[hi], (want - ss[lo]) / seg if seg > 1e-12 else 0.0)
	var j := mini(int(floor(ts[lo] * n + 1e-9)), n - 1)
	var u0 := ts[lo] * n - j
	for it in 4:
		var u := t * n - j
		var f := ss[lo] + _seg_len(sp[j], u0, u) - want
		var speed := cubic_d(sp[j], u).length() * n
		if speed < 1e-12:
			break
		t = clampf(t - f / speed, ts[lo], ts[hi])
	return t


## The curve parameter at arc-length share `x` (0..1).
static func t_at(e: Dictionary, a: Vector3, b: Vector3, x: float) -> float:
	if int(e.get("k", LINE)) == BEZIER and not spans(e, a, b).is_empty():
		return _t_of(table(e, a, b), x)
	return clampf(x, 0.0, 1.0)


## n + 1 points along the edge from a to b, evenly spaced by arc length - a and b exactly at the ends.
static func sample(e: Dictionary, a: Vector3, b: Vector3, n: int) -> PackedVector3Array:
	n = maxi(n, 1)
	var out := PackedVector3Array()
	out.resize(n + 1)
	var bez := int(e.get("k", LINE)) == BEZIER and not spans(e, a, b).is_empty()
	var tb := table(e, a, b) if bez else {}
	for i in n + 1:
		var x := float(i) / n
		out[i] = point(e, a, b, _t_of(tb, x) if bez else x)
	out[0] = a
	out[n] = b
	return out


## Points along the edge for drawing (`per` a span or, for an arc or a line, in all).
static func polyline(e: Dictionary, a: Vector3, b: Vector3, per := 12) -> PackedVector3Array:
	var k := int(e.get("k", LINE))
	if k == LINE:
		return PackedVector3Array([a, b])
	var n := per * maxi(1, spans(e, a, b).size()) if k == BEZIER else per * 2
	var out := PackedVector3Array()
	for i in n + 1:
		out.append(point(e, a, b, float(i) / n))
	return out


## The edge split at arc-length share t (`by_length` false: at curve parameter t): {first: edge a -> point, point,
## second: edge point -> b} - the shape unchanged (de Casteljau on a path's span; an arc into two arcs). Flags kept.
static func split(e: Dictionary, a: Vector3, b: Vector3, t: float, by_length := true) -> Dictionary:
	var s := int(e.get("s", 0))
	t = clampf(t, 0.0, 1.0)
	match int(e.get("k", LINE)):
		BEZIER:
			var sp := spans(e, a, b)
			if not sp.is_empty():
				var u := t_at(e, a, b, t) if by_length else t
				var x := u * sp.size()
				var j := mini(int(x), sp.size() - 1)
				var lr := split_cubic(sp[j], x - j)
				var first: Array = sp.slice(0, j)
				first.append(lr[0])
				var second: Array = [lr[1]]
				second.append_array(sp.slice(j + 1))
				var m: Vector3 = lr[0][3]
				return {"first": {"k": BEZIER, "c": controls_of(first), "s": s}, "point": m, "second": {"k": BEZIER, "c": controls_of(second), "s": s}}
		ARC:
			var c: PackedVector3Array = e.get("c", PackedVector3Array())
			var fr := arc_frame(a, b, c[0]) if c.size() == 1 else {}
			if not fr.is_empty():
				var m := _arc_at(fr, t)
				return {"first": {"k": ARC, "c": PackedVector3Array([_arc_at(fr, t * 0.5)]), "s": s}, "point": m,
					"second": {"k": ARC, "c": PackedVector3Array([_arc_at(fr, t + (1.0 - t) * 0.5)]), "s": s}}
	return {"first": {"k": LINE, "c": PackedVector3Array(), "s": s}, "point": a.lerp(b, t), "second": {"k": LINE, "c": PackedVector3Array(), "s": s}}


## The edge as a Bezier path of the same shape: a line - one span, handles at its thirds; an arc - a span for every
## quarter turn or less (the 4/3 tan(angle/4) handles: within 0.03% of the circle); a path - itself.
static func to_bezier(e: Dictionary, a: Vector3, b: Vector3) -> Dictionary:
	var s := int(e.get("s", 0))
	match int(e.get("k", LINE)):
		BEZIER:
			if not spans(e, a, b).is_empty():
				return {"k": BEZIER, "c": PackedVector3Array(e["c"]), "s": s}
		ARC:
			var c: PackedVector3Array = e.get("c", PackedVector3Array())
			var fr := arc_frame(a, b, c[0]) if c.size() == 1 else {}
			if not fr.is_empty():
				var ang: float = fr["ang"]
				var n := maxi(1, int(ceil(ang / (PI * 0.5) - 1e-6)))
				var h := 4.0 / 3.0 * tan(ang / n / 4.0) * float(fr["r"])
				var sp: Array = []
				for j in n:
					var t0 := float(j) / n
					var t1 := float(j + 1) / n
					var p0 := a if j == 0 else _arc_at(fr, t0)
					var p3 := b if j == n - 1 else _arc_at(fr, t1)
					var d0 := (fr["v"] * cos(ang * t0) - fr["u"] * sin(ang * t0)) as Vector3
					var d1 := (fr["v"] * cos(ang * t1) - fr["u"] * sin(ang * t1)) as Vector3
					sp.append([p0, p0 + d0 * h, p3 - d1 * h, p3])
				return {"k": BEZIER, "c": controls_of(sp), "s": s}
	return {"k": BEZIER, "c": PackedVector3Array([a.lerp(b, 1.0 / 3.0), a.lerp(b, 2.0 / 3.0)]), "s": s}


## A Bezier path of the same shape with `n` spans (or more, when it already has more): the longest span split in half
## (de Casteljau) till there are n - so paths with different span counts can be mixed point for point.
static func with_spans(e: Dictionary, a: Vector3, b: Vector3, n: int) -> Dictionary:
	var bz := to_bezier(e, a, b)
	var sp := spans(bz, a, b)
	while sp.size() < n:
		var j := 0
		var best := -1.0
		for i in sp.size():
			var l: float = (sp[i][0] as Vector3).distance_to(sp[i][1]) + (sp[i][1] as Vector3).distance_to(sp[i][2]) + (sp[i][2] as Vector3).distance_to(sp[i][3])
			if l > best:
				best = l
				j = i
		var lr := split_cubic(sp[j], 0.5)
		sp[j] = lr[1]
		sp.insert(j, lr[0])
	return {"k": BEZIER, "c": controls_of(sp), "s": int(bz["s"])}
