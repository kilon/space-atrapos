extends RefCounted
## Curved bodies for the small machines (2026-12-23, the user: never all straight lines and flat faces): the land's
## vehicles (land_dress.gd), the hover craft (hover_dress.gd) and the port's loader wear these where chamfered blocks
## stood. The same sections as EmpireKit.Mesher.loft - [z, half width, top, bottom, chamfer] - drawn as one smooth skin
## (ShipKit.loft: so a spline cage of few points in Morpheas). No class name (the live-code rule): loaded by path.


## `secs` as ShipKit's keys, on the curve through them (`sub` spans between two), their section `sq` square (2 round,
## 4 a soft box), `x` off the middle.
static func keys(secs: Array, sq := 3.4, sub := 2, x := 0.0) -> Array:
	var out: Array = []
	for s: Array in secs:
		out.append([Vector3(x, (float(s[2]) + float(s[3])) * 0.5, s[0]), Vector3(s[1], 0, 0), Vector3(0, (float(s[2]) - float(s[3])) * 0.5, 0), sq])
	return ShipKit.spline(out, sub) if sub > 1 and out.size() > 2 else out


## A smooth body through `secs`; `zone`: its colour, or one a span of `secs`.
static func body(m: EmpireKit.Mesher, secs: Array, zone: Variant, sq := 3.4, seg := 14, sub := 2, x := 0.0, caps := [true, true]) -> void:
	var zs: Variant = zone
	if zone is Array and sub > 1 and secs.size() > 2:
		zs = []
		for z: int in zone:
			for k in sub:
				zs.append(z)
	ShipKit.loft(m, keys(secs, sq, sub, x), zs, caps, seg)


## A belt round the body `secs` from z `a` to `b`, `lift` out of it: a rib, a painted band, a line of light.
static func belt(m: EmpireKit.Mesher, secs: Array, a: float, b: float, lift: float, zone: int, sq := 3.4, seg := 14, x := 0.0) -> void:
	var ks := keys(secs, sq, 4, x)
	var at := func(z: float, k: float) -> Array:
		for i in ks.size() - 1:
			var p: Array = ks[i]
			var q: Array = ks[i + 1]
			if z <= (q[0] as Vector3).z or i == ks.size() - 2:
				var t := clampf((z - (p[0] as Vector3).z) / maxf((q[0] as Vector3).z - (p[0] as Vector3).z, 1e-5), 0.0, 1.0)
				var r: Vector3 = (p[1] as Vector3).lerp(q[1], t)
				var u: Vector3 = (p[2] as Vector3).lerp(q[2], t)
				return [(p[0] as Vector3).lerp(q[0], t), r + r.normalized() * lift * k, u + u.normalized() * lift * k, sq]
		return ks[0]
	var e := (b - a) * 0.22
	ShipKit.loft(m, [at.call(a, -0.4), at.call(a + e, 1.0), at.call(b - e, 1.0), at.call(b, -0.4)], zone, [false, false], seg)


## A body turned round the upright through `c`: `prof` [[height, radius]...], `zones` one a span (or one).
static func turned(m: EmpireKit.Mesher, c: Vector3, prof: Array, zones: Variant, seg := 18, caps := [true, true]) -> void:
	ShipKit.loft(m, prof.map(func(p: Array) -> Array: return [c + Vector3(0, p[0], 0), Vector3(p[1], 0, 0), Vector3(0, 0, p[1]), 2.0]), zones, caps, seg)


## A tube bent through `pts` ([Vector3...], a curve through them), `r` stout (a number, or one a point), `sq` square.
static func tube(m: EmpireKit.Mesher, pts: Array, r: Variant, zone: int, seg := 8, sub := 3, sq := 2.0) -> void:
	var ks: Array = []
	for i in pts.size():
		var al: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - pts[maxi(i - 1, 0)]).normalized()
		var sd: Vector3 = al.cross(Vector3.UP if absf(al.y) < 0.9 else Vector3.RIGHT).normalized()
		var rr: float = r[i] if r is Array else r
		ks.append([pts[i], sd * rr, sd.cross(al).normalized() * rr, sq])
	for i in range(1, ks.size()):   # (its section never turned over between two)
		if (ks[i][1] as Vector3).dot(ks[i - 1][1]) < 0.0:
			ks[i][1] = -(ks[i][1] as Vector3)
			ks[i][2] = -(ks[i][2] as Vector3)
	ShipKit.loft(m, ShipKit.spline(ks, sub), zone, [true, true], seg)
