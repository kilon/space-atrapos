extends RefCounted
## The empires' ships dressed in armour (load by path - no class name; EmpireHulls' designs): over the smooth skin the
## faceted, layered pieces of their reference sheets, on any body - each a part of its own (kind "armour"):
##   armour - shoulders down both flanks in bold slanted stripes, blocks along the back fore and aft of its emblem with
##     machinery bays and light bars, prongs either side of the bow;
##   casing - an engine's armoured casing;   wing - a wing's armour: plates along its edges, the empire's frieze down its
##     middle, its emblem, a bay at its root;   shape - a wing's outline from a few rows;   frieze - the frieze along a flank.

const A := preload("res://scripts/world/models/ship_armour.gd")
const M := EmpireKit.MAIN
const R := EmpireKit.ACCENT
const G := EmpireKit.GOLD
const I := EmpireKit.IRON
const T := EmpireKit.ACCENT2
# [the armour's colour, its second, its stripes, its bays' frames, a wing's: frieze, emblem, spikes along its edge]
const STYLES := {
	"athens": [M, R, G, M, true, true, false], "sparta": [R, M, M, I, false, true, false], "minoa": [M, R, T, M, true, true, false],
	"mycenae": [M, M, G, G, true, false, false], "ionia": [M, R, G, G, true, true, false], "cyclades": [M, M, R, M, true, true, false],
	"pirates": [M, R, T, I, false, true, true], "": [M, M, R, I, false, false, false]}


static func style(d: ShipKit.Design) -> Array:
	var st: Array = STYLES.get(d.emp, STYLES[""])
	var own := [int(d.p("armour_colour", 0)), int(d.p("armour_second", 0)), int(d.p("armour_stripe", 0))]
	if own != [0, 0, 0]:   # (its colours chosen)
		st = st.duplicate()
		for k in 3:
			if own[k] > 0:
				st[k] = [M, R, G, I, T, EmpireKit.STEEL][own[k] - 1]
	return st


static func _part(d: ShipKit.Design, id: String, at: Vector3, dir: Vector3, parent := "hull") -> void:
	d.use(id)
	d.joint(parent, id, at, dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD)


## A strip of armour along the skin between `zs` (m; each [z, how far its outer edge lies aft]), across `t0`..`t1` round
## the section, `lift` proud of it - its rings.
static func _rings(h: ShipKit.Hull, zs: Array, t0: float, t1: float, lift: float, left: bool) -> Array:
	var out: Array = []
	for k: Array in zs:
		var ring: Array = []
		for q: Array in [[0.0, -0.1], [0.16, 0.9], [0.55, 1.1], [0.88, 0.8], [1.0, -0.1]]:
			var z: float = float(k[0]) + float(k[1]) * float(q[0])
			var t := lerpf(t0, t1, q[0])
			if left:
				t = 1.0 - t
			ring.append(h.pt(z, t) + h.nrm(z, t) * float(q[1]) * lift * (float(k[2]) if k.size() > 2 else 1.0))
		out.append(ring)
	return out


## The armour on hull `h`: `o` - "emblem" [z, r] (unit: the back's emblem, left clear; [] none), "back" / "shoulders" /
## "chin" (false: none), "to" (unit: how far aft it reaches), "t" [from, to] (the shoulders', round the section).
static func armour(d: ShipKit.Design, h: ShipKit.Hull, o := {}) -> void:
	var S := d.S
	var st := style(d)
	var c0: int = st[0]
	var c1: int = st[1]
	var c2: int = st[2]
	var k := float(d.p("armour_height"))
	var lit := int(d.p("bay_lights", 2))
	if k <= 0.0:
		return
	var was := d.cur
	var za := (float(d.lay["canopy"]["b"]) / S if d.lay.has("canopy") else -0.4) + 0.09
	var zb := float(o.get("to", 0.57))
	var gr := clampf(S * 0.003, 0.03, 0.12) * float(d.p("armour_gaps", 1.0))
	var tt: Array = o.get("t", [0.125, 0.2])
	for left: bool in [false, true]:
		var side := "L" if left else "R"
		var sx := -1.0 if left else 1.0
		if bool(o.get("shoulders", true)) and float(d.p("shoulder_armour")) > 0.0:
			var L := (zb - za) * S
			var sl := 0.05 * S * float(d.p("stripe_slant", 1.0))
			var zs: Array = []
			for q: Array in [[0.0, 1.0, 0.5], [0.13, 1.0, 1.0], [0.3, 1.0, 1.0], [0.38, 1.0, 1.0], [0.56, 0.6, 1.15], [0.64, 0.6, 1.15], [0.86, 0.0, 1.15], [1.0, 0.0, 0.7]]:
				zs.append([za * S + L * float(q[0]), sl * float(q[1]), q[2]])
			var rings := _rings(h, zs, tt[0], tt[1], 0.024 * S * k * float(d.p("shoulder_armour")), left)
			var id := "armour#shoulder" + side
			_part(d, id, (rings[3] as Array)[2], Vector3(sx, 0.4, 0).normalized())
			A.shell(d.core, rings, [[c0, c0, I, I, I], [c0, c0, I, I, I], [c2, c2, I, I, I], [c1, c1, I, I, I], [c2, c2, I, I, I], [c0, c0, I, I, I], [c1, c1, I, I, I]], [4], [true, true], I, gr, gr)
			for bi: Array in [[1, 0.5, "0"], [5, 0.3, "1"]]:
				var a: Array = rings[bi[0]]
				var b: Array = rings[int(bi[0]) + 1]
				var f := A.on(a[1], a[2], b[2], b[1], (a[4] as Vector3).lerp(b[0], 0.5), 0.5, bi[1])
				_part(d, "armour#light" + side + str(bi[2]), f.origin, f.basis.y, id)
				A.lightbar(d.core, f, 0.007 * S, 0.055 * S)
		if bool(o.get("back", true)) and float(d.p("back_armour")) > 0.0:
			var e: Array = o.get("emblem", [])
			var runs: Array = [[za, zb]] if e.is_empty() else [[za, float(e[0]) - float(e[1]) * 1.15], [float(e[0]) + float(e[1]) * 1.15, zb]]
			for ri in runs.size():
				var z0 := float(runs[ri][0]) * S
				var L := float(runs[ri][1]) * S - z0
				if L < 0.09 * S:
					continue
				var long := L > 0.24 * S
				var zs: Array = [[z0, 0.0, 0.5], [z0 + L * 0.12, 0.0], [z0 + L * 0.88, 0.0], [z0 + L, 0.0, 0.5]]
				var zn: Array = [[c1, c1, c1, I, I], [c0, c0, c0, I, I], [c1, c1, c1, I, I]]
				if long:
					zs = [[z0, 0.0, 0.5], [z0 + L * 0.1, 0.0], [z0 + L * 0.52, 0.0], [z0 + L * 0.6, -0.02 * S], [z0 + L * 0.88, -0.02 * S], [z0 + L, 0.0, 0.5]]
					zn = [[c0, c0, c0, I, I], [c0, c0, c0, I, I], [c2, c2, c2, I, I], [c0, c0, c0, I, I], [c1, c1, c1, I, I]]
				var rings := _rings(h, zs, 0.03, 0.105, 0.02 * S * k * float(d.p("back_armour")), left)
				var id := "armour#back%s%d" % [side, ri]
				_part(d, id, (rings[1] as Array)[2], Vector3.UP)
				A.shell(d.core, rings, zn, [4], [true, true], I, gr, gr)
				var a: Array = rings[1]
				var b: Array = rings[2]
				var f := A.on(a[1], a[3], b[3], b[1], (a[4] as Vector3).lerp(b[0], 0.5) - Vector3(0, S * 0.1, 0))
				var w: float = (a[1] as Vector3).distance_to(a[3]) * 0.62
				_part(d, "armour#bay%s%d" % [side, ri], f.origin, f.basis.y, id)
				A.bay(d.core, f.translated_local(Vector3(0, 0.002 * S, 0)), w, minf((a[1] as Vector3).distance_to(b[1]) * 0.75, w * 2.2), 4, lit, int(st[3]))
		if bool(o.get("chin", true)) and float(d.p("chin_armour")) > 0.0:
			var rings: Array = []
			for q: Array in [[-1.0, 0.006, 0.3], [-0.94, 0.02, 0.7], [-0.8, 0.026, 1.0], [-0.75, 0.027, 1.0], [-0.58, 0.022, 1.0], [-0.5, 0.004, 0.8]]:
				var z := lerpf(-0.5, float(q[0]), float(d.p("chin_armour"))) * S
				z = maxf(z, h.z0() + 0.02 * S)
				var s := h.sec(z)
				var y1 := float(s["mid"]) - 0.012 * S
				var y0 := maxf(float(s["bot"]) + 0.012 * S, y1 - 0.09 * S)
				var ym := (y0 + y1) * 0.5
				var hh := maxf((y1 - y0) * 0.5, 0.004 * S) * float(q[2])
				var x := maxf(h.hw_at(z, ym), 0.02 * S)
				var w := float(q[1]) * S
				rings.append([Vector3(sx * (x - 0.02 * S), ym + hh, z), Vector3(sx * (x + w * 0.6), ym + hh * 0.75, z), Vector3(sx * (x + w), ym, z - 0.015 * S), Vector3(sx * (x + w * 0.5), ym - hh, z), Vector3(sx * (x - 0.03 * S), ym - hh, z)])
			var id := "armour#chin" + side
			_part(d, id, (rings[3] as Array)[2], Vector3(sx, 0, 0))
			A.shell(d.core, rings, [[c1, c1, I, I, I], [c0, c0, I, I, I], [c2, c2, I, I, I], [c0, c0, I, I, I], [c0, c0, I, I, I]], [], [true, true], I, gr, gr)
			var a: Array = rings[1]
			var b: Array = rings[2]
			var f := A.on(a[1], a[2], b[2], b[1], (a[4] as Vector3).lerp(b[4], 0.5))
			_part(d, "armour#lightchin" + side, f.origin, f.basis.y, id)
			A.lightbar(d.core, f, 0.006 * S, 0.05 * S)
	d.use(was)


## An engine's armoured casing round (x, y), `z0` its nose, `z1` where its nozzle comes out of it, `r` the engine's:
## eight-sided plates, a slanted stripe, an intake's dark mouth (or a spike) and lit bars.
static func casing(d: ShipKit.Design, n: int, x: float, y: float, z0: float, z1: float, r: float, spike := false) -> void:
	var st := style(d)
	r *= 1.12 * float(d.p("cowl_size"))
	if r <= 0.0:
		return
	var c0: int = st[0]
	var c1: int = st[1]
	var c2: int = st[2]
	var sx := -1.0 if x < -0.01 else 1.0
	var was := d.cur
	var L := z1 - z0
	_part(d, "armour#cowl%d" % n, Vector3(x, y, z0), Vector3.FORWARD, "engines#%d" % n)
	var m := d.core
	var at := func(f: float, k: float, sl := 0.0) -> Array: return A.octagon(x, y, z0 + L * f, r * k, r * k, 0.45, sl * r, sx)
	var side := func(u: int, o: int, l: int) -> Array:   # (its upper, outer and lower sides' colours)
		var z := [u, o, o, l, l, l, u, u]
		return z if sx > 0.0 else [z[6], z[5], z[4], z[3], z[2], z[1], z[0], z[7]]
	A.shell(m, [at.call(0.0, 0.72), at.call(0.12, 1.0), at.call(0.42, 1.06, 0.2), at.call(0.56, 1.06, 0.2), at.call(0.86, 1.02), at.call(1.0, 0.9)],
		[side.call(c1, c1, I), side.call(c0, c0, I), side.call(c2, c2, I), side.call(c0, c0, I), I], [], [true, true], I, minf(L * 0.02, r * 0.1), r * 0.07)
	if spike:
		m.cyl(Vector3(x, y, z0 + L * 0.02), Vector3(x, y, z0 - r * 1.3), r * 0.4, r * 0.04, c2, 8, false)
	else:   # (its intake: a dark mouth, a lit ring in it)
		m.cyl(Vector3(x, y, z0 + 0.01), Vector3(x, y, z0 - r * 0.14), r * 0.62, r * 0.55, EmpireKit.STEEL, 8)
		m.disc(Vector3(x, y, z0 - r * 0.15), Vector3.FORWARD, Vector3.UP, r * 0.4, EmpireKit.LAMP, 8)
	A.lightbar(m, Transform3D(Basis(Vector3(0, -sx, 0), Vector3(sx, 0, 0), Vector3(0, 0, 1)), Vector3(x + sx * r * 1.04, y, z0 + L * 0.71)), r * 0.14, L * 0.16)
	A.lightbar(m, Transform3D(Basis.IDENTITY, Vector3(x, y + r * 1.04, z0 + L * 0.27)), r * 0.14, L * 0.16)
	d.use(was)


## A wing's path from its outline: `rows` - [[x, z of its leading edge, x, z of its trailing edge]...] from its root to its
## tip (unit space), smoothed (`n` stations) or kept straight; at height `y`, `t0`..`t1` thick (unit).
static func shape(S: float, y: float, rows: Array, t0: float, t1: float, n := 10, smooth := true, rise := 0.0) -> Array:
	var out: Array = []
	var last := rows.size() - 1
	if not smooth:
		n = last * 2
	for i in n + 1:
		var f := float(i) / n * last
		var a := mini(int(f), last - 1)
		var v: Array = []
		for c in 4:
			var p1 := float(rows[a][c])
			var p2 := float(rows[a + 1][c])
			v.append(cubic_interpolate(p1, p2, float(rows[maxi(a - 1, 0)][c]), float(rows[mini(a + 2, last)][c]), f - a) if smooth else lerpf(p1, p2, f - a))
		var u := float(i) / n
		var yy := y + rise * u * u   # (bent up - or down - more and more toward its tip)
		var le := Vector3(v[0], yy, v[1]) * S
		var te := Vector3(v[2], yy, v[3]) * S
		out.append([(le + te) * 0.5, (te - le) * 0.5, lerpf(t0, t1, u) * S])
	return out


## The armour on a wing's blade (ShipKit.blade's `path`, in `m`'s space): plates down both its edges, its middle the
## frieze, the emblem at its widest, spikes out of its edge - as the empire's `st` has them.
static func wing(d: ShipKit.Design, m: EmpireKit.Mesher, path: Array, zone: int, flat := 0.55, off := Transform3D.IDENTITY) -> void:
	var k := float(d.p("wing_armour"))
	if k <= 0.0 or path.size() < 4:
		return
	var st := style(d)
	var n := path.size()
	var ups: Array = []
	var wide := 0
	for i in n:
		var hc: Vector3 = path[i][1]
		var along: Vector3 = (path[mini(i + 1, n - 1)][0] as Vector3) - (path[maxi(i - 1, 0)][0] as Vector3)
		var up := hc.cross(along).normalized()
		ups.append(-up if up.y < 0.0 else up)
		if i > n * 0.25 and i < n * 0.6 or i == 1 and hc.length() * (1.0 - 0.3 * absf(float(i) / n - 0.3)) > (path[wide][1] as Vector3).length():
			wide = i
	wide = clampi(wide, 1, n - 3)
	var on := func(i: int, q: float, lift: float, sg: float) -> Vector3:   # (the blade's face at station i, q across it)
		var t := float(path[i][2]) * 0.5 * minf(1.0, (1.0 - absf(q)) / (1.0 - flat))
		return (path[i][0] as Vector3) + (path[i][1] as Vector3) * q + (ups[i] as Vector3) * sg * (t + lift)
	# (nothing of it where the wing crosses the cargo hatch's way: `off` takes its space to the ship's)
	var hc: Dictionary = d.lay.get("hatch", {})
	var clear := func(i: int, j: int) -> bool:
		if hc.is_empty():
			return true
		var a: Vector3 = off * (path[i][0] as Vector3)
		var b: Vector3 = off * (path[j][0] as Vector3)
		if a.x < 0.0 or minf(a.y, b.y) > float(hc["y1"]) + 0.6:
			return true
		var w := maxf(absf((path[i][1] as Vector3).z), absf((path[j][1] as Vector3).z)) + 1.0
		return minf(a.z, b.z) - w > float(hc["z1"]) or maxf(a.z, b.z) + w < float(hc["z0"])
	var hgt := 0.005 * d.S * k
	var step := maxi(int(round(float(n) / maxi(int(d.p("wing_plates", 8)), 1))), 1)
	var er := (path[wide][1] as Vector3).length() * flat * 0.82 * float(d.p("wing_emblem", 1.0))
	var ec: Vector3 = path[wide][0]
	for sg: float in [1.0, -1.0]:
		var j := 0
		for i in range(0, n - 1 - step, step):
			for e: float in ([-1.0, 1.0] if clear.call(i, i + step) else []):
				if (path[i][1] as Vector3).length() < 0.02 * d.S:
					continue
				var q := [on.call(i, e * 0.6, 0.0, sg), on.call(i + step, e * 0.6, 0.0, sg), on.call(i + step, e * 0.96, 0.0, sg), on.call(i, e * 0.96, 0.0, sg)]
				var g := 0.06
				var a: Vector3 = (q[0] as Vector3).lerp(q[1], g)
				var b: Vector3 = (q[1] as Vector3).lerp(q[0], g)
				var c: Vector3 = (q[2] as Vector3).lerp(q[3], g)
				var f: Vector3 = (q[3] as Vector3).lerp(q[2], g)
				ShipKit._grp(m)
				m.plate(a, b, c, f, hgt, (M if zone != M else R) if j % 3 != 2 else (I if d.emp in ["sparta", "pirates", ""] else M), (path[i][0] as Vector3) - (ups[i] as Vector3) * sg * 0.1 * d.S)
			j += 1
		for i in n - 1:   # (the frieze - not under the emblem)
			var c: Vector3 = ((path[i][0] as Vector3) + (path[i + 1][0] as Vector3)) * 0.5
			var w := ((path[i][1] as Vector3).length() + (path[i + 1][1] as Vector3).length()) * 0.5 * 0.5
			var l := (path[i][0] as Vector3).distance_to(path[i + 1][0])
			if not bool(st[4]) or not clear.call(i, i + 1) or w < 0.012 * d.S or (bool(st[5]) and c.distance_to(ec) < er + l * 0.55):
				continue
			var q := [on.call(i, -0.34, 0.0015 * d.S, sg), on.call(i + 1, -0.34, 0.0015 * d.S, sg), on.call(i + 1, 0.34, 0.0015 * d.S, sg), on.call(i, 0.34, 0.0015 * d.S, sg)]
			ShipKit._grp(m)
			m.quad(q[0], q[1], q[2], q[3], EmpireKit.FRIEZE, c - (ups[i] as Vector3) * sg * d.S * 0.05, maxf(roundf(l / (w * 1.4)), 1.0) / 40.0)
		if bool(st[5]) and er > 0.02 * d.S and clear.call(wide - 1, wide + 1):
			var up: Vector3 = ups[wide]
			var at: Vector3 = ec + up * sg * (float(path[wide][2]) * 0.5)
			ShipKit._grp(m)
			m.cyl(at - up * sg * 0.01 * d.S, at + up * sg * hgt, er * 1.1, er * 1.1, st[2], 20)
			ShipKit._grp(m)
			m.disc(at + up * sg * (hgt + 0.01), up * sg, Vector3.FORWARD, er, EmpireKit.ROUNDEL, 20)
	if bool(st[6]):   # (bone spikes along its outer edge)
		for i in range(1, n - 2, maxi(step, 2)):
			if not clear.call(i, i):
				continue
			var half: Vector3 = path[i][1]
			var out := half if ((path[i][0] as Vector3) + half).length() > ((path[i][0] as Vector3) - half).length() else -half
			var p: Vector3 = (path[i][0] as Vector3) + out * 0.9
			ShipKit._grp(m)
			m.cyl(p, p + out.normalized() * 0.07 * d.S + Vector3(0, 0, 0.03 * d.S), 0.013 * d.S, 0.001 * d.S, T, 4, false)


## The frieze along both flanks from `z0` to `z1`, between `t0` and `t1` round the section (unit space), a rail over and under it.
static func frieze(d: ShipKit.Design, h: ShipKit.Hull, z0: float, z1: float, t0: float, t1: float) -> void:
	if float(d.p("hull_frieze")) <= 0.0:
		return
	var S := d.S
	var was := d.cur
	var tm := (t0 + t1) * 0.5
	var hw := (t1 - t0) * 0.5 * float(d.p("hull_frieze"))
	for left: bool in [false, true]:
		var n := 6
		var ps: Array = []
		for i in n + 1:
			var z := lerpf(z0, z1, float(i) / n) * S
			var row: Array = []
			for q: float in [tm - hw, tm + hw]:
				var t := 1.0 - q if left else q
				row.append(h.pt(z, t) + h.nrm(z, t) * 0.006 * S)
			ps.append(row)
		_part(d, "armour#frieze" + ("L" if left else "R"), ps[3][0], h.nrm(lerpf(z0, z1, 0.5) * S, 1.0 - tm if left else tm))
		for i in n:
			var a: Vector3 = ps[i][0]
			var b: Vector3 = ps[i + 1][0]
			var c: Vector3 = ps[i + 1][1]
			var e: Vector3 = ps[i][1]
			var inner := Vector3(0, a.y, a.z)
			ShipKit._grp(d.core)
			d.core.quad(a, b, c, e, EmpireKit.FRIEZE, inner, maxf(roundf(a.distance_to(b) / a.distance_to(e) / 1.6), 1.0) / 40.0)
			for p: Array in [[a, b], [e, c]]:
				var dir: Vector3 = p[1] - p[0]
				d.core.box(Vector3(0.008 * S, 0.008 * S, dir.length()), Transform3D(Basis.looking_at(dir), ((p[0] as Vector3) + (p[1] as Vector3)) * 0.5), style(d)[2])
	d.use(was)
