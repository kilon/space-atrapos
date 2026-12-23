extends RefCounted
## What the hover vehicles of the land wear (2026-12-22): the farm vehicles (farm_hover_look.gd) - and, its lights and
## louvres, a port's cargo loader (loader_look.gd). Working machines, not boats: a wedge-nosed armoured chassis with a
## bumper and a bar of light, ducted lift fans standing out at its corners on arms under armoured fenders, a cab of thick
## raked pillars, jets on the stern. In EmpireKit's zones; plain shapes on any of its meshers.
## No class name (the live-code rule): loaded by path. Vehicle-local: x to starboard, y up, -z the bow.

const SEG := 18
const F := preload("res://scripts/world/looks/soft_form.gd")   # (its curved bodies)


## A chamfered block bent along z: `secs` [[z, x middle, half width, top, bottom, chamfer]...] - a fender, a pillar, a pod.
static func block(m: EmpireKit.Mesher, secs: Array, zone: Callable) -> void:
	var rings: Array = []
	var mids: Array = []
	for s: Array in secs:
		var r: Array = EmpireKit.Mesher.ring([s[0], s[2], s[3], s[4], s[5]])
		rings.append(r.map(func(p: Vector3) -> Vector3: return p + Vector3(s[1], 0, 0)))
		mids.append(Vector3(s[1], (float(s[3]) + float(s[4])) * 0.5, s[0]))
	for k in rings.size() - 1:
		for f in 8:
			m.quad(rings[k][f], rings[k][(f + 1) % 8], rings[k + 1][(f + 1) % 8], rings[k + 1][f], zone.call(k, f), (mids[k] + mids[k + 1]) * 0.5)
	for e: int in [0, rings.size() - 1]:   # (its ends: three quads each)
		var r: Array = rings[e]
		var inner: Vector3 = mids[1] if e == 0 else mids[rings.size() - 2]
		for q: Array in [[0, 1, 2, 7], [7, 2, 3, 6], [6, 3, 4, 5]]:
			m.quad(r[q[0]], r[q[1]], r[q[2]], r[q[3]], zone.call(mini(e, rings.size() - 2), 2), inner)


## The chassis' nose and flanks over its plain hull (`half`: Callable(z) -> its half width; `dy` its deck, `hh` its depth):
## the bumper with its bar of light and lamps, the sill rails, armour plates between the fans (`gaps`: [[z0, z1]...]).
static func chassis(m: EmpireKit.Mesher, half: Callable, L: float, dy: float, hh: float, gaps: Array, bumper := true) -> void:
	var z0 := -L * 0.5
	var w := float(half.call(z0 + 0.02))
	if bumper:   # (a beam across the nose, bent back at its ends; two uprights; the light set in it)
		var y := dy - hh * 0.62
		for sx: float in [-1.0, 1.0]:
			var a := Vector3(sx * w * 0.62, y, z0 - 0.16)
			var b := Vector3(sx * (w + 0.12), y, z0 + 0.14)
			m.cyl(Vector3(0, y, z0 - 0.16), a, 0.085, 0.085, EmpireKit.STEEL, 8)
			m.cyl(a, b, 0.085, 0.07, EmpireKit.STEEL, 8)
			m.cyl(Vector3(sx * w * 0.36, y, z0 - 0.16), Vector3(sx * w * 0.36, dy - hh * 0.3, z0 + 0.12), 0.045, 0.045, EmpireKit.STEEL, 6)
			var c := Vector3(sx * w * 0.74, dy - hh * 0.36, z0 - 0.02)   # (a lamp pair each side)
			m.boxat(Vector3(w * 0.42, hh * 0.3, 0.12), c, EmpireKit.IRON)
			m.tone = EmpireKit.LAMP_WHITE
			for k: float in [-0.5, 0.5]:
				m.disc(c + Vector3(k * w * 0.2, 0, -0.064), Vector3.FORWARD, Vector3.UP, hh * 0.105, EmpireKit.LAMP, 12)
			m.tone = 0.0
	m.boxat(Vector3(w * 0.96, hh * 0.13, 0.08), Vector3(0, dy - hh * 0.3, z0 - 0.0), EmpireKit.IRON)
	m.tone = EmpireKit.LAMP_BLUE
	m.boxat(Vector3(w * 0.9, hh * 0.05, 0.03), Vector3(0, dy - hh * 0.3, z0 - 0.045), EmpireKit.LAMP)
	m.tone = 0.0
	for sx: float in [-1.0, 1.0]:
		for g: Array in gaps:
			var za := z0 + float(g[0]) * L
			var zb := z0 + float(g[1]) * L
			var x := sx * maxf(float(half.call(za)), float(half.call(zb)))
			var mz := (za + zb) * 0.5
			var ln := zb - za
			var n := maxi(1, roundi(ln / 1.1))
			for k in n:   # (plates leaning out over the sill, a dark slot in each)
				var pz := za + ln * (k + 0.5) / n
				var pl := ln / n - 0.05
				block(m, [[pz - pl * 0.5, x + sx * 0.02, 0.07, dy - hh * 0.1, dy - hh * 0.8, 0.03], [pz - pl * 0.38, x + sx * 0.06, 0.08, dy - hh * 0.04, dy - hh * 0.86, 0.03],
					[pz + pl * 0.38, x + sx * 0.06, 0.08, dy - hh * 0.04, dy - hh * 0.86, 0.03], [pz + pl * 0.5, x + sx * 0.02, 0.07, dy - hh * 0.1, dy - hh * 0.8, 0.03]],
					func(_k: int, f: int) -> int: return EmpireKit.ACCENT if f in [3, 5] else EmpireKit.MAIN)
				m.boxat(Vector3(0.02, hh * 0.12, pl * 0.5), Vector3(x + sx * 0.14, dy - hh * 0.32, pz), EmpireKit.IRON)
			m.cyl(Vector3(x + sx * 0.1, dy - hh * 0.98, za - 0.05), Vector3(x + sx * 0.1, dy - hh * 0.98, zb + 0.05), 0.045, 0.045, EmpireKit.STEEL, 6)
			m.tone = EmpireKit.LAMP_BLUE
			m.boxat(Vector3(0.02, 0.025, ln * 0.9), Vector3(x + sx * 0.145, dy - hh * 0.56, mz), EmpireKit.LAMP)
			m.tone = 0.0


## A ducted lift fan standing out from the hull: `c` the middle of its lit face (under it), `r` the face, `h` the duct's
## height, `x0` the hull's side it hangs from: the duct (a lip, a belt of the accent, a flared skirt), its blades and hub
## seen from over it, its lit throat below, the arm in to the hull, an armoured fender over its outer side.
static func fan(m: EmpireKit.Mesher, c: Vector3, r: float, h: float, x0: float) -> void:
	var up := Vector3.UP
	var sx := signf(c.x)
	var R := r * 1.24
	var y1 := c.y + h
	F.turned(m, c, [[-0.02, R * 0.92], [h * 0.1, R * 1.05], [h * 0.24, R * 1.09], [h * 0.36, R * 1.02], [h * 0.5, R * 1.04], [h * 0.62, R * 1.035], [h * 0.78, R * 0.99], [h * 0.86, R * 1.0], [h * 0.95, R * 1.01], [h, R * 0.94]],
		[EmpireKit.IRON, EmpireKit.IRON, EmpireKit.STEEL, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.STEEL, EmpireKit.STEEL], SEG, [false, true])   # (a bell of a duct, one curve from its skirt to its lip)
	m.disc(Vector3(c.x, y1 + 0.004, c.z), up, Vector3.FORWARD, r * 1.04, EmpireKit.IRON, SEG)   # (its dark mouth)
	for k in 6:   # (its blades, pitched)
		var q := Basis(up, TAU * k / 6.0)
		m.box(Vector3(r * 0.3, 0.012, r * 0.72), Transform3D(q * Basis(Vector3.BACK, 0.35), Vector3(c.x, y1 + r * 0.055, c.z) + q * Vector3(0, 0, r * 0.62)), EmpireKit.STEEL)
	m.cyl(Vector3(c.x, y1, c.z), Vector3(c.x, y1 + r * 0.24, c.z), r * 0.26, r * 0.1, EmpireKit.GOLD, 10)
	m.tone = EmpireKit.LAMP_BLUE
	m.disc(c - up * 0.024, Vector3.DOWN, Vector3.FORWARD, r * 0.94, EmpireKit.LAMP, SEG)
	m.tone = 0.0
	m.cyl(c - up * 0.02, c - up * 0.07, r * 0.32, r * 0.2, EmpireKit.STEEL, 10)
	for k in 3:
		var q := Basis(up, TAU * k / 3.0 + 0.5)
		m.box(Vector3(r * 0.08, 0.02, r * 0.75), Transform3D(q, c - up * 0.035 + q * Vector3(0, 0, r * 0.6)), EmpireKit.STEEL)
	var ax := (c.x - sx * R * 0.9 + x0) * 0.5   # (the arm)
	m.boxat(Vector3(absf(c.x - sx * R * 0.9 - x0) + 0.2, h * 0.34, r * 0.8), Vector3(ax, c.y + h * 0.56, c.z), EmpireKit.STEEL)
	# The fender: a visor of plates round its outer half, a step off the duct.
	var n := 6
	for k in n:
		var a0 := lerpf(-1.25, 1.25, (k + 0.04) / n)
		var a1 := lerpf(-1.25, 1.25, (k + 0.96) / n)
		var d0 := Vector3(sx * cos(a0), 0, sin(a0))
		var d1 := Vector3(sx * cos(a1), 0, sin(a1))
		var o := R + 0.05
		var ci := Vector3(c.x, c.y, c.z)
		var hi := up * (h * 1.06)
		var lo := up * (h * 0.44)
		var zone := EmpireKit.ACCENT if k in [0, n - 1] else EmpireKit.MAIN
		m.quad(ci + d0 * (o + 0.05) + lo, ci + d1 * (o + 0.05) + lo, ci + d1 * (o + 0.02) + hi, ci + d0 * (o + 0.02) + hi, zone, ci + up * h * 0.7)
		m.quad(ci + d0 * (o + 0.02) + hi, ci + d1 * (o + 0.02) + hi, ci + d1 * r * 1.1 + hi, ci + d0 * r * 1.1 + hi, zone, ci)
		m.quad(ci + d0 * (o + 0.05) + lo, ci + d1 * (o + 0.05) + lo, ci + d1 * R + lo, ci + d0 * R + lo, EmpireKit.IRON, ci + up * h)
		m.quad(ci + d0 * r * 1.1 + hi, ci + d1 * r * 1.1 + hi, ci + d1 * r * 1.1 + up * h * 0.9, ci + d0 * r * 1.1 + up * h * 0.9, EmpireKit.STEEL, ci + (d0 + d1) * R + up * h)


## The cab round a helm: `w` half across, its front at `c0`, its back at `c1`, its floor `dy`, its roof `y`: a low front
## wall, thick raked pillars, low doors, a roof of armour with a visor, a bar of lamps, an intake and an aerial; open at
## its back. panes(...) is its glass.
static func cab(m: EmpireKit.Mesher, w: float, c0: float, c1: float, dy: float, y: float) -> void:
	var sill := dy + 0.86
	var f0 := c0 - 0.3   # (the front wall's foot, forward of the screen's head)
	var fr := [[f0 - 0.17, w * 0.5, sill - 0.3, dy + 0.06, 0.1], [f0 - 0.1, w * 0.84, sill - 0.12, dy + 0.01, 0.1], [f0 + 0.02, w * 1.0, sill - 0.01, dy - 0.02, 0.1], [f0 + 0.18, w * 1.03, sill + 0.01, dy - 0.02, 0.1]]
	F.body(m, fr, EmpireKit.MAIN, 3.2, 14)   # (a bowed bonnet; a band of the accent round its brow)
	F.belt(m, fr, f0 + 0.04, f0 + 0.13, 0.02, EmpireKit.ACCENT, 3.2, 14)
	for k in 3:   # (its grille)
		F.tube(m, [Vector3(-w * 0.52, dy + 0.22 + 0.12 * k, f0 - 0.1), Vector3(0, dy + 0.22 + 0.12 * k, f0 - 0.185), Vector3(w * 0.52, dy + 0.22 + 0.12 * k, f0 - 0.1)], 0.026, EmpireKit.IRON, 6)
	for sx: float in [-1.0, 1.0]:
		var x := sx * w
		_pillar(m, Vector3(x - sx * 0.05, sill - 0.04, f0 + 0.08), Vector3(x - sx * 0.12, y, c0 + 0.22), 0.13, EmpireKit.MAIN)
		_pillar(m, Vector3(x - sx * 0.05, dy, c1 - 0.02), Vector3(x - sx * 0.12, y, c1 - 0.16), 0.14, EmpireKit.MAIN)
		_pillar(m, Vector3(x - sx * 0.05, dy + 0.02, lerpf(c0, c1, 0.42)), Vector3(x - sx * 0.12, y, lerpf(c0, c1, 0.46)), 0.07, EmpireKit.STEEL)
		var d0 := f0 + 0.12   # (the door's low armour, its rail, its handle)
		var d1 := c1 - 0.05
		F.body(m, [[d0, 0.05, sill, dy, 0.02], [lerpf(d0, d1, 0.3), 0.085, sill - 0.01, dy - 0.02, 0.02], [lerpf(d0, d1, 0.7), 0.085, sill - 0.13, dy - 0.02, 0.02], [d1, 0.05, sill - 0.24, dy, 0.02]], EmpireKit.MAIN, 3.0, 10, 2, x + sx * 0.01)
		F.tube(m, [Vector3(x + sx * 0.01, sill + 0.01, d0), Vector3(x + sx * 0.02, sill - 0.01, lerpf(d0, d1, 0.35)), Vector3(x + sx * 0.02, sill - 0.12, lerpf(d0, d1, 0.7)), Vector3(x + sx * 0.01, sill - 0.24, d1)], 0.035, EmpireKit.STEEL, 6)
		m.boxat(Vector3(0.02, 0.09, (d1 - d0) * 0.8), Vector3(x + sx * 0.09, dy + 0.34, (d0 + d1) * 0.5), EmpireKit.ACCENT)
		m.boxat(Vector3(0.04, 0.05, 0.2), Vector3(x + sx * 0.09, dy + 0.58, lerpf(d0, d1, 0.62)), EmpireKit.IRON)
		m.boxat(Vector3(0.18, 0.05, 0.42), Vector3(x + sx * 0.12, dy + 0.02, lerpf(d0, d1, 0.62)), EmpireKit.IRON)   # (a step)
	var W := w + 0.06
	F.body(m, [[c0 - 0.34, W * 0.5, y + 0.0, y - 0.06, 0.03], [c0 - 0.2, W * 0.86, y + 0.09, y - 0.08, 0.07], [c0 + 0.06, W * 1.02, y + 0.18, y - 0.08, 0.07], [lerpf(c0, c1, 0.45), W * 1.06, y + 0.24, y - 0.06, 0.09],
		[c1 - 0.08, W * 1.0, y + 0.2, y - 0.05, 0.09], [c1 + 0.14, W * 0.8, y + 0.1, y - 0.04, 0.04], [c1 + 0.22, W * 0.5, y + 0.04, y - 0.02, 0.04]],
		[EmpireKit.ACCENT, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.ACCENT], 2.5, 16)   # (a shell of a roof, its brow and its tail the accent's)
	lights(m, Vector3(0, y + 0.2, c0 + 0.12), W * 1.5, 4)
	F.body(m, [[c0 + 0.46, 0.13, y + 0.24, y + 0.14, 0.02], [c0 + 0.6, 0.25, y + 0.33, y + 0.13, 0.05], [lerpf(c0, c1, 0.7), 0.27, y + 0.34, y + 0.12, 0.05], [c1 - 0.14, 0.14, y + 0.24, y + 0.12, 0.05]], [EmpireKit.STEEL, EmpireKit.MAIN, EmpireKit.MAIN], 2.6, 12)   # (its cooler)
	m.cyl(Vector3(-w * 0.8, y + 0.1, c1 - 0.2), Vector3(-w * 0.8, y + 0.85, c1 - 0.02), 0.014, 0.007, EmpireKit.STEEL, 5)


## A square pillar from `a` to `b`, `t` thick, tapering a little.
static func _pillar(m: EmpireKit.Mesher, a: Vector3, b: Vector3, t: float, zone: int) -> void:
	var d := (b - a) * Vector3(1, 0, 1)   # (bowed out a little on its way up, thicker at its foot)
	F.tube(m, [a, a.lerp(b, 0.5) - d * 0.28 + Vector3(signf(a.x) * 0.03, 0, 0), b], [t * 0.62, t * 0.46, t * 0.52], zone, 8, 3, 2.6)


## The cab's glass as [[a, b, c, d]...] (for the additive glow: a pale sheen, the farmer seen through it).
static func panes(w: float, c0: float, c1: float, dy: float, y: float) -> Array:
	var sill := dy + 0.86
	var f0 := c0 - 0.3
	var out := [[Vector3(-w * 0.9, sill, f0 + 0.08), Vector3(w * 0.9, sill, f0 + 0.08), Vector3(w * 0.84, y - 0.04, c0 + 0.22), Vector3(-w * 0.84, y - 0.04, c0 + 0.22)]]
	for sx: float in [-1.0, 1.0]:
		var zb := lerpf(c0, c1, 0.45)
		out.append([Vector3(sx * (w - 0.04), sill, f0 + 0.16), Vector3(sx * (w - 0.04), sill, zb), Vector3(sx * (w - 0.1), y - 0.04, zb), Vector3(sx * (w - 0.1), y - 0.04, c0 + 0.26)])
	return out


## A bar of `n` work lamps `w` across at `c`, facing forward.
static func lights(m: EmpireKit.Mesher, c: Vector3, w: float, n: int) -> void:
	m.boxat(Vector3(w, 0.05, 0.08), c - Vector3(0, 0.07, 0), EmpireKit.STEEL)
	for k in n:
		var p := c + Vector3(w * ((k + 0.5) / n - 0.5), 0, 0)
		m.boxat(Vector3(w / n * 0.8, 0.13, 0.11), p, EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_WHITE
		m.panel(p - Vector3(0, 0, 0.058), Vector3(w / n * 0.33, 0, 0), Vector3(0, 0.042, 0), EmpireKit.LAMP, Vector3.FORWARD)
		m.tone = 0.0


## The stern: a frame of steel, louvres in it, tail lamps at its corners.
static func stern(m: EmpireKit.Mesher, w: float, dy: float, hh: float, z: float) -> void:
	m.boxat(Vector3(w * 1.5, hh * 0.62, 0.06), Vector3(0, dy - hh * 0.46, z + 0.01), EmpireKit.STEEL)
	m.boxat(Vector3(w * 1.36, hh * 0.5, 0.06), Vector3(0, dy - hh * 0.46, z + 0.02), EmpireKit.IRON)
	for k in 4:
		m.box(Vector3(w * 1.32, hh * 0.025, 0.09), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, dy - hh * (0.28 + 0.12 * k), z + 0.05)), EmpireKit.MAIN)
	m.tone = EmpireKit.LAMP_RED
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(w * 0.12, hh * 0.4, 0.05), Vector3(sx * w * 0.86, dy - hh * 0.46, z + 0.02), EmpireKit.LAMP)
	m.tone = 0.0
