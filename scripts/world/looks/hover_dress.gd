extends RefCounted
## What every hover craft wears (2026-12-22; the land's machines have land_dress.gd, and its tanks and engines): the river barge
## (hover_barge_look.gd) and the hover ships (hover_ship_look.gd) over the same plain hulls - a steel gunwale and a line
## of light following the hull's curve, armour plates standing off its flanks, a high curved prow, lamps in its bow, slats
## in its stern; hover pads with stepped skirts; engine nacelles with an intake, ribs, fins and a petalled nozzle; a
## swept canopy; the boats' flared bulwarks, floats, wheelhouses, glass, mast arches and awnings; a deckhouse's columns and cornice. In EmpireKit's zones; plain shapes on any of its meshers.
## No class name (the live-code rule): loaded by path.
##   `half`: Callable(z) -> the hull's half width; `dy`: its deck; `hh`: its depth; `s`: how stout (1: a small vehicle)

const SEG := 14
const F := preload("res://scripts/world/looks/soft_form.gd")   # (its curved bodies)


static func hull(m: EmpireKit.Mesher, half: Callable, L: float, dy: float, hh: float, s: float, prow := true, plates := 4, stem := 1.0) -> void:
	var z0 := -L * 0.5
	for sx: float in [-1.0, 1.0]:
		var prev := Vector3.INF
		for i in SEG + 1:   # (the gunwale - closer together at the bow, where it curves)
			var u := pow(float(i) / SEG, 1.5)
			var z := z0 + 0.01 + u * (L - 0.03)
			var p := Vector3(sx * (float(half.call(z)) - 0.01), dy + 0.07 + 0.12 * pow(clampf(1.0 - u / 0.24, 0.0, 1.0), 2.0), z)
			if prev != Vector3.INF:
				m.cyl(prev, p, 0.05 * s, 0.05 * s, EmpireKit.STEEL, 6, i == SEG)
				if u > 0.12:   # (the light under it)
					m.tone = EmpireKit.LAMP_BLUE
					_strip(m, prev, p, sx, -0.1 * s - 0.03, Vector2(0.03, 0.028 * s), EmpireKit.LAMP)
					m.tone = 0.0
					_strip(m, prev, p, sx, -hh * 0.84, Vector2(0.05, 0.07 * s), EmpireKit.ACCENT)
			prev = p
		for k in plates:   # (the armour: plates standing off the flank, a gap between each)
			var f0 := lerpf(0.26, 0.95, (k + 0.06) / plates)
			var f1 := lerpf(0.26, 0.95, (k + 0.94) / plates)
			var a := Vector3(sx * float(half.call(z0 + f0 * L)), dy - hh * 0.46, z0 + f0 * L)
			var b := Vector3(sx * float(half.call(z0 + f1 * L)), dy - hh * 0.46, z0 + f1 * L)
			_strip(m, a, b, sx, 0.0, Vector2(0.09 * s, hh * 0.46), EmpireKit.MAIN)
			_strip(m, a.lerp(b, 0.04), a.lerp(b, 0.13), sx, 0.0, Vector2(0.11 * s, hh * 0.46), EmpireKit.ACCENT)
			_strip(m, a.lerp(b, 0.2), a.lerp(b, 0.94), sx, -hh * 0.1, Vector2(0.1 * s, 0.025 * s), EmpireKit.IRON)
		var hx := sx * float(half.call(z0)) * 0.62   # (a lamp each side of the stem)
		m.cyl(Vector3(hx, dy - hh * 0.12, z0 + 0.15), Vector3(hx, dy - hh * 0.12, z0 - 0.05 * s), 0.1 * s, 0.08 * s, EmpireKit.IRON, 12)
		m.tone = EmpireKit.LAMP_WHITE
		m.disc(Vector3(hx, dy - hh * 0.12, z0 - 0.05 * s - 0.004), Vector3.FORWARD, Vector3.UP, 0.062 * s, EmpireKit.LAMP, 12)
		m.tone = 0.0
	if prow:   # (the stem: a blade up out of the foredeck, curving forward, its tip gold)
		var q := s * stem
		var fw := L * 0.034 if stem == 1.0 else 0.33 * q   # (how far its tip stands forward)
		var secs := [[z0 + L * 0.13, 0.03, dy + 0.1, dy - 0.02, 0.02], [z0 + L * 0.06, 0.09 * s, dy + 0.2 * q, dy - hh * 0.2, 0.03],
			[z0, 0.09 * s, dy + 0.36 * q, dy - hh * 0.3, 0.03], [z0 - 0.52 * fw, 0.07 * s, dy + 0.58 * q, dy + 0.02, 0.025],
			[z0 - 0.88 * fw, 0.05 * s, dy + 0.8 * q, dy + 0.34 * q, 0.02], [z0 - fw, 0.045 * s, dy + 0.96 * q, dy + 0.7 * q, 0.02]]
		m.loft(secs, func(k: int, f: int) -> int: return EmpireKit.GOLD if k == 4 else (EmpireKit.MAIN if f in [2, 6] else EmpireKit.ACCENT))
	var w := float(half.call(L * 0.5 - 0.02))   # (the stern's slats, a warm line behind them)
	m.boxat(Vector3(w * 1.3, hh * 0.5, 0.05), Vector3(0, dy - hh * 0.45, L * 0.5 + 0.01), EmpireKit.IRON)
	for k in 3:
		m.boxat(Vector3(w * 1.24, hh * 0.07, 0.07), Vector3(0, dy - hh * (0.3 + 0.15 * k), L * 0.5 + 0.03), EmpireKit.STEEL)


## A strip lying along the hull's side from `a` to `b` (dropped by `down`, `sz`: its thickness, its height), half sunk in.
static func _strip(m: EmpireKit.Mesher, a: Vector3, b: Vector3, sx: float, down: float, sz: Vector2, zone: int) -> void:
	var d := b - a
	var z := d.normalized()
	var x := Vector3.UP.cross(z).normalized()
	m.box(Vector3(sz.x, sz.y, d.length()), Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5 + Vector3(0, down, 0) + x * signf(x.x) * sx * sz.x * 0.12), zone)


## A hover pad at `c` (the hull's underside), its lit face `r` across: a stepped skirt, a hub, struts out over the hull's belly.
static func pad(m: EmpireKit.Mesher, c: Vector3, r: float, seg := 16) -> void:
	var up := Vector3.UP
	F.turned(m, c, [[-0.1, r * 1.1], [-0.07, r * 1.36], [-0.045, r * 1.43], [0.0, r * 1.5], [0.06, r * 1.48], [0.12, r * 1.36]], [EmpireKit.IRON, EmpireKit.ACCENT, EmpireKit.STEEL, EmpireKit.STEEL, EmpireKit.STEEL], seg)
	m.tone = EmpireKit.LAMP_BLUE
	m.disc(c - up * 0.103, Vector3.DOWN, Vector3.FORWARD, r, EmpireKit.LAMP, seg)
	m.tone = 0.0
	m.cyl(c - up * 0.09, c - up * 0.13, r * 0.34, r * 0.24, EmpireKit.STEEL, 10)
	for k in 3:
		var q := Basis(up, TAU * k / 3.0 + 0.5)
		m.box(Vector3(r * 0.09, 0.02, r * 0.75), Transform3D(q, c - up * 0.115 + q * Vector3(0, 0, r * 0.62)), EmpireKit.STEEL)


## An engine from its shoulder `a` to its nozzle `b` (along z), `r` stout, on the side `sx`: a gold spinner in its intake,
## ribs round its barrel, the accent's band, a fin up and one out, petals round its lit throat.
static func pod(m: EmpireKit.Mesher, a: Vector3, b: Vector3, r: float, sx: float, seg := 16) -> void:
	var z := Vector3.BACK
	m.disc(a - z * (r * 0.95 + 0.004), Vector3.FORWARD, Vector3.UP, r * 0.7, EmpireKit.IRON, seg)
	m.cyl(a - z * r * 1.35, a - z * r * 0.93, r * 0.03, r * 0.34, EmpireKit.GOLD, 12)
	for k in 5:
		var q := Basis(z, TAU * k / 5.0)
		m.box(Vector3(r * 0.12, r * 0.5, r * 0.05), Transform3D(q, a - z * r * 0.97 + q * Vector3(0, r * 0.45, 0)), EmpireKit.STEEL)
	var len := (b - a).length()
	var barrel := [[a - z * r * 0.95, 0.78], [a - z * r * 0.86, 0.95], [a - z * r * 0.6, 1.05], [a + z * len * 0.08, 1.12], [a + z * len * 0.4, 1.09], [a + z * len * 0.72, 0.98], [b, 0.84]]
	ShipKit.loft(m, barrel.map(func(q: Array) -> Array: return [q[0], Vector3(r * float(q[1]), 0, 0), Vector3(0, r * float(q[1]), 0), 2.0]),
		[EmpireKit.STEEL, EmpireKit.STEEL, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN], [false, false], seg)   # (one swelling body, its lip steel)
	for f: float in [0.12, 0.5, 0.62]:   # (its ribs, the band between two of them)
		var rr := (lerpf(1.12, 1.03, f / 0.62) if f < 0.62 else 1.03) * r + 0.02
		m.cyl(a.lerp(b, f), a.lerp(b, f) + z * len * 0.04, rr, rr, EmpireKit.IRON, seg)
	m.cyl(a.lerp(b, 0.24), a.lerp(b, 0.38), r * 1.105 + 0.012, r * 1.095 + 0.012, EmpireKit.ACCENT, seg)
	m.cyl(b, b + z * 0.06, r * 0.88, r * 0.78, EmpireKit.IRON, seg, false)
	for k in 8:
		var q := Basis(z, TAU * k / 8.0)
		m.box(Vector3(r * 0.46, r * 0.07, r * 0.55), Transform3D(q * Basis(Vector3.RIGHT, 0.16), b + z * r * 0.12 + q * Vector3(0, r * 0.84, 0)), EmpireKit.STEEL)
	m.tone = EmpireKit.LAMP_BLUE
	m.disc(b + z * 0.03, Vector3.BACK, Vector3.UP, r * 0.66, EmpireKit.LAMP, seg)
	m.tone = 0.0
	for n: Vector3 in [Vector3.UP, Vector3(sx, -0.25, 0).normalized()]:   # (fins: swept back, thinner to the tip)
		var side := n.cross(z)
		var fp := a.lerp(b, 0.45) + n * r * 0.85
		var t := r * 0.07
		var root0 := fp
		var root1 := b + n * r * 0.8
		var tip0 := b + n * r * 1.75 + z * r * 0.1
		var tip1 := b + n * r * 1.7 + z * r * 0.65
		for q: float in [-1.0, 1.0]:
			m.quad(root0 + side * t * q, root1 + side * t * q, tip1 + side * t * 0.4 * q, tip0 + side * t * 0.4 * q, EmpireKit.MAIN, (root0 + tip1) * 0.5 - side * q)
		for e: Array in [[root0, tip0, -z], [tip0, tip1, n], [tip1, root1, z]]:
			var k0 := t if e[0] == root0 else t * 0.4
			var k1 := t if e[1] == root1 else t * 0.4
			m.quad(e[0] - side * k0, e[0] + side * k0, e[1] + side * k1, e[1] - side * k1, EmpireKit.ACCENT, (root0 + tip1) * 0.5 - (e[2] as Vector3))


## A canopy over a helm: `w` half across, from z `c0` to `c1`, its eaves at `y`, its posts' feet at `dy`: a cambered shell
## tapering fore and aft, raked posts, a brow over the front, panels low at its sides.
static func canopy(m: EmpireKit.Mesher, w: float, c0: float, c1: float, dy: float, y: float) -> void:
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * w, dy, c0 - 0.12), Vector3(sx * w * 0.94, y + 0.05, c0 + 0.16), 0.05, 0.035, EmpireKit.STEEL, 8)
		m.cyl(Vector3(sx * w, dy, c1), Vector3(sx * w * 0.94, y + 0.05, c1 - 0.12), 0.05, 0.035, EmpireKit.STEEL, 8)
		m.cyl(Vector3(sx * w * 0.98, y - 0.55, c1 - 0.08), Vector3(sx * w * 0.95, y + 0.04, c1 - 0.6), 0.025, 0.025, EmpireKit.STEEL, 6)
		m.boxat(Vector3(0.05, 0.42, (c1 - c0) * 0.62), Vector3(sx * w, dy + 0.3, c0 + (c1 - c0) * 0.33), EmpireKit.MAIN)
		m.boxat(Vector3(0.065, 0.05, (c1 - c0) * 0.62), Vector3(sx * w, dy + 0.52, c0 + (c1 - c0) * 0.33), EmpireKit.ACCENT)
	var W := w + 0.2
	F.body(m, [[c0 - 0.46, W * 0.42, y + 0.0, y - 0.05, 0.02], [c0 - 0.22, W * 0.88, y + 0.1, y - 0.05, 0.05], [lerpf(c0, c1, 0.35), W * 1.04, y + 0.24, y - 0.05, 0.09],
		[lerpf(c0, c1, 0.75), W * 1.02, y + 0.22, y - 0.03, 0.08], [c1 + 0.22, W * 0.84, y + 0.14, y + 0.0, 0.05], [c1 + 0.46, W * 0.45, y + 0.14, y + 0.08, 0.02]],
		[EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.ACCENT], 2.5, 16)


## A deckhouse from corner `a` to `b` (a plain box there already): a plinth, a column at each corner - tapering down, a
## black and gold head - ribs up its sides, a cornice with a line of light under it.
static func house(m: EmpireKit.Mesher, a: Vector3, b: Vector3, ribs := 5) -> void:
	var c := (a + b) * 0.5
	var sz := (b - a).abs()
	var r := clampf(sz.y * 0.055, 0.08, 0.16)
	m.boxat(Vector3(sz.x + 0.16, 0.16, sz.z + 0.16), Vector3(c.x, a.y + 0.08, c.z), EmpireKit.IRON)
	m.boxat(Vector3(sz.x + 0.22, 0.07, sz.z + 0.22), Vector3(c.x, b.y - 0.05, c.z), EmpireKit.GOLD)
	m.boxat(Vector3(sz.x + 0.12, 0.13, sz.z + 0.12), Vector3(c.x, b.y - 0.15, c.z), EmpireKit.ACCENT)
	for x: float in [a.x, b.x]:
		for z: float in [a.z, b.z]:
			m.cyl(Vector3(x, a.y + 0.14, z), Vector3(x, b.y - 0.42, z), r * 0.75, r, EmpireKit.ACCENT, 12, false)
			m.cyl(Vector3(x, b.y - 0.42, z), Vector3(x, b.y - 0.3, z), r * 1.1, r * 1.45, EmpireKit.IRON, 12)
			m.boxat(Vector3(r * 3.1, 0.09, r * 3.1), Vector3(x, b.y - 0.26, z), EmpireKit.GOLD)
	for sx: float in [-1.0, 1.0]:
		m.tone = EmpireKit.LAMP_BLUE
		m.boxat(Vector3(0.03, 0.03, sz.z * 0.86), Vector3(c.x + sx * (sz.x * 0.5 + 0.012), a.y + 0.24, c.z), EmpireKit.LAMP)
		m.tone = 0.0
		for i in ribs:
			var z := lerpf(a.z, b.z, (i + 1.0) / (ribs + 1.0))
			m.boxat(Vector3(0.1, sz.y - 0.4, 0.07), Vector3(c.x + sx * sz.x * 0.5, c.y - 0.05, z), EmpireKit.STEEL)


## A tank or a hopper standing at `c` (the middle of its foot), `sz` over all: chamfered walls leaning in, ribs round them,
## a sight glass lit up each side.
static func tank(m: EmpireKit.Mesher, c: Vector3, sz: Vector3, ribs := 3) -> void:
	var w := sz.x * 0.5
	var z0 := c.z - sz.z * 0.5
	var y0 := c.y
	var y1 := c.y + sz.y
	var secs: Array = []   # (a barrel of a tank: its ends domed)
	for q: Array in [[0.0, 0.5], [0.03, 0.78], [0.12, 0.97], [0.5, 1.03], [0.88, 0.97], [0.97, 0.78], [1.0, 0.5]]:
		var k := float(q[1])
		secs.append([z0 + sz.z * float(q[0]), w * k, lerpf(y0 + sz.y * 0.5, y1, k), lerpf(y0 + sz.y * 0.5, y0 - 0.02, k), 0.1])
	F.body(m, secs, EmpireKit.MAIN, 2.8, 16, 2, c.x)
	m.boxat(Vector3(w * 0.8, sz.y * 0.34, 0.06), Vector3(c.x, y0 + sz.y * 0.45, z0 + sz.z), EmpireKit.STEEL)   # (a hatch in its end)
	m.boxat(Vector3(w * 0.64, sz.y * 0.05, 0.05), Vector3(c.x, y0 + sz.y * 0.54, z0 + sz.z + 0.03), EmpireKit.ACCENT)
	for i in ribs:
		var z := z0 + sz.z * lerpf(0.14, 0.86, i / float(maxi(ribs - 1, 1)))
		F.belt(m, secs, z - 0.06, z + 0.06, 0.035, EmpireKit.ACCENT if i % 2 == 0 else EmpireKit.STEEL, 2.8, 16, c.x)
	for sx: float in [-1.0, 1.0]:
		var z := z0 + sz.z * 0.32
		m.boxat(Vector3(0.05, sz.y * 0.56, 0.12), Vector3(c.x + sx * w, c.y + sz.y * 0.4, z), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_BLUE
		m.boxat(Vector3(0.06, sz.y * 0.44, 0.05), Vector3(c.x + sx * w, c.y + sz.y * 0.4, z), EmpireKit.LAMP)
		m.tone = 0.0


# --- The boats' own (the hover ships and the river barge) --------------------------------------------------------

## A skin over `rings` (each the same count of points round it), its ends closed; `zone`: Callable(ring, side) -> zone.
static func skin(m: EmpireKit.Mesher, rings: Array, zone: Callable) -> void:
	var n: int = (rings[0] as Array).size()
	var mids: Array = rings.map(func(r: Array) -> Vector3:
		var c := Vector3.ZERO
		for p: Vector3 in r:
			c += p
		return c / r.size())
	for k in rings.size() - 1:
		for i in n:
			var j := (i + 1) % n
			m.quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], zone.call(k, i), ((mids[k] as Vector3) + mids[k + 1]) * 0.5)
	for e: int in [0, rings.size() - 1]:
		var inner: Vector3 = mids[1] if e == 0 else mids[rings.size() - 2]
		for i in range(1, n - 1, 2):
			m.quad(rings[e][0], rings[e][i], rings[e][i + 1], rings[e][mini(i + 2, n - 1)], zone.call(mini(e, rings.size() - 2), 0), inner)


## The bulwarks: at the bow and over the stern quarters the topsides carry on up past the deck - flaring out, highest at
## the ends, sweeping down to nothing amidships (`f0`, `f1`: where, shares of the length): the boat's sheer.
static func bulwark(m: EmpireKit.Mesher, half: Callable, L: float, dy: float, h: float, s: float, f0 := 0.4, f1 := 0.72) -> void:
	for sx: float in [-1.0, 1.0]:
		for run: Array in [[0.012, f0, 1.0, 0.0, 9], [f1, 0.985, 0.0, 0.8, 7]]:
			var rings: Array = []
			var cap: Array = []
			for i in int(run[4]) + 1:
				var t := float(i) / int(run[4])
				if float(run[2]) > 0.0:
					t = pow(t, 1.4)   # (closer at the bow, where it curves)
				var u := lerpf(run[0], run[1], t)
				var up := lerpf(float(run[2]), float(run[3]), smoothstep(0.0, 1.0, t))
				var z := -L * 0.5 + u * L
				var w: float = half.call(z)
				var y1 := dy + 0.06 + h * up
				var fl := 0.03 + 0.2 * h * up
				var th := 0.05 * s
				rings.append([Vector3(sx * (w - 0.02), dy - 0.1, z), Vector3(sx * (w + fl), y1, z - 0.14 * h * up), Vector3(sx * (w + fl - th), y1, z - 0.14 * h * up), Vector3(sx * (w - 0.02 - th), dy - 0.1, z)])
				cap.append(Vector3(sx * (w + fl - th * 0.5), y1 + 0.01, z - 0.14 * h * up))
			skin(m, rings, func(_k: int, i: int) -> int: return EmpireKit.MAIN if i != 2 else EmpireKit.ACCENT)
			for i in cap.size() - 1:   # (its cap: a gold bead along the top)
				m.cyl(cap[i], cap[i + 1], 0.032 * s, 0.032 * s, EmpireKit.GOLD, 6, i == 0 or i == cap.size() - 2)
			var at: int = 2 if float(run[2]) > 0.0 else cap.size() - 3   # (stays inside it, down to the deck)
			for k: int in [at, at + 2] if float(run[2]) > 0.0 else [at, at + 1]:
				var c: Vector3 = cap[k]
				var fw: float = half.call(c.z)
				m.cyl(Vector3(sx * (fw - 0.34 * s), dy - 0.03, c.z + 0.05), Vector3(c.x - sx * 0.05 * s, c.y - 0.05 * s, c.z), 0.03 * s, 0.025 * s, EmpireKit.STEEL, 6)
	# (closed at the bow: a breast from each side forward to the stem, its cap carried on over it)
	var zb := -L * 0.5 + 0.012 * L
	var wb: float = half.call(zb)
	var hb := dy + 0.06 + h
	for sx: float in [-1.0, 1.0]:
		var rings: Array = []
		for i in 5:
			var t := float(i) / 4.0
			var bow := sin(t * PI * 0.5)
			var x0 := sx * lerpf(wb - 0.02, 0.02, t)
			var x1 := sx * lerpf(wb + 0.03 + 0.2 * h, 0.02, t)
			var zz := zb - bow * 0.16 * s
			var zt := zb - 0.14 * h - bow * (0.16 * s + 0.12 * h)
			rings.append([Vector3(x0, dy - 0.12, zz), Vector3(x1, hb, zt), Vector3(x1 * 0.96, hb, zt + 0.05 * s), Vector3(x0 * 0.96, dy - 0.12, zz + 0.05 * s)])
		skin(m, rings, func(_k: int, i: int) -> int: return EmpireKit.MAIN if i != 2 else EmpireKit.ACCENT)
		for i in 4:
			m.cyl((rings[i][1] + rings[i][2]) * 0.5 + Vector3(0, 0.01, 0), (rings[i + 1][1] + rings[i + 1][2]) * 0.5 + Vector3(0, 0.01, 0), 0.032 * s, 0.032 * s, EmpireKit.GOLD, 6, false)


## A float each side under the hull (its pads sit in it): a long sharp hull of its own, standing out past the flank, a
## knuckle along it, struts up into the ship.
static func floats(m: EmpireKit.Mesher, x: float, w: float, hv: float, depth: float, L: float) -> void:
	for sx: float in [-1.0, 1.0]:
		var rings: Array = []
		for q: Array in [[-0.475, 0.06, 0.62], [-0.44, 0.42, 0.3], [-0.36, 0.86, 0.06], [-0.2, 1.0, 0.0], [0.2, 1.0, 0.0], [0.4, 0.92, 0.04], [0.46, 0.7, 0.24]]:
			var ww: float = w * float(q[1])
			var b: float = hv - 0.02 + depth * float(q[2]) * 0.6
			var t: float = hv + depth
			var z: float = L * float(q[0])
			rings.append([Vector3(sx * x - ww * 0.7, b, z), Vector3(sx * x + ww * 0.7, b, z), Vector3(sx * x + ww * 1.12, lerpf(b, t, 0.42), z), Vector3(sx * x + ww * 0.8, t, z), Vector3(sx * x - ww * 0.8, t, z), Vector3(sx * x - ww * 1.12, lerpf(b, t, 0.42), z)])
		skin(m, rings, func(k: int, i: int) -> int: return EmpireKit.IRON if i == 0 else (EmpireKit.ACCENT if k == 0 or k == 5 else (EmpireKit.STEEL if i in [1, 5] else EmpireKit.MAIN)))


## A wheelhouse or a saloon filling the box `a`..`b` (what's walked into stays that box): walls leaning in to a cambered
## roof, its front raked back by `rake`, chamfered all along; the roof's edge a visor over the front. -> the roof's top.
static func cabin(m: EmpireKit.Mesher, a: Vector3, b: Vector3, rake: float, tail := 0.4, roof := EmpireKit.ACCENT) -> void:
	var w := (b.x - a.x) * 0.5
	var h := b.y - a.y
	var ch := minf(0.2, h * 0.12)
	var sill := a.y + h * 0.36
	m.loft([[a.z, w * 0.94, sill, a.y, 0.06], [a.z + rake * 0.12, w, sill + h * 0.08, a.y, ch], [a.z + rake, w, b.y - 0.02, a.y, ch], [b.z - tail, w, b.y - 0.02, a.y, ch], [b.z, w * 0.96, b.y - h * 0.14, a.y, ch]],
		func(_k: int, _f: int) -> int: return EmpireKit.MAIN, true, false)
	var bk: Array = EmpireKit.Mesher.ring([b.z, w * 0.96, b.y - h * 0.14, a.y, ch])   # (its back wall - a loft's own is black)
	for q: Array in [[0, 1, 2, 7], [7, 2, 3, 6], [6, 3, 4, 5]]:
		m.quad(bk[q[0]], bk[q[1]], bk[q[2]], bk[q[3]], EmpireKit.MAIN, Vector3(0, a.y + h * 0.5, b.z - 1.0))
	m.boxat(Vector3(w * 2.0 + 0.12, 0.16, b.z - a.z - 0.1), Vector3(0, a.y + 0.08, (a.z + b.z) * 0.5), EmpireKit.IRON)   # (its foot)
	var y := b.y
	if roof == EmpireKit.STEEL:   # (one with a deck or a bridge on it: flat, its edge a roll)
		m.loft([[a.z + rake * 0.9, w * 1.04, y + 0.08, y - 0.06, 0.04], [b.z - 0.1, w * 1.04, y + 0.08, y - 0.06, 0.04]], func(_k: int, _f: int) -> int: return roof)
		for sx: float in [-1.0, 1.0]:
			F.tube(m, [Vector3(0, y + 0.02, a.z + rake * 0.72), Vector3(sx * w * 0.8, y + 0.02, a.z + rake * 0.78), Vector3(sx * w * 1.05, y + 0.02, a.z + rake + 0.3), Vector3(sx * w * 1.05, y + 0.02, lerpf(a.z, b.z, 0.6)), Vector3(sx * w * 1.05, y + 0.02, b.z - 0.35), Vector3(sx * w * 0.8, y + 0.02, b.z + 0.08), Vector3(0, y + 0.02, b.z + 0.12)], 0.08, EmpireKit.GOLD, 8)
		return
	var dome := [[a.z + rake * 0.35, w * 0.55, y - 0.02, y - 0.1, 0.02], [a.z + rake * 0.75, w * 0.98, y + 0.12, y - 0.12, 0.04], [lerpf(a.z, b.z, 0.45), w * 1.09, y + 0.34, y - 0.12, 0.06], [lerpf(a.z, b.z, 0.75), w * 1.08, y + 0.32, y - 0.12, 0.06], [b.z - 0.05, w * 0.98, y + 0.16, y - 0.1, 0.04], [b.z + 0.22, w * 0.6, y + 0.02, y - 0.06, 0.02]]
	F.body(m, dome, roof, 2.5, 16)   # (a shell of a roof, swept out over the glass; a rib of gold over it)
	F.belt(m, dome, lerpf(a.z, b.z, 0.56), lerpf(a.z, b.z, 0.61), 0.025, EmpireKit.GOLD, 2.5, 16)


## Glass along a wall from `a` to `b` (its foot), `h` tall, facing `out`, leaning by `lean` (top towards the wall's inside):
## a steel frame, dark panes between mullions, the warm light of the room along their heads.
static func glass(m: EmpireKit.Mesher, a: Vector3, b: Vector3, h: float, out: Vector3, lean := 0.0, pane := 1.0) -> void:
	var along := (b - a).normalized()
	var len := a.distance_to(b)
	var up := (Vector3.UP * cos(lean) - out * sin(lean)).normalized()
	var o := along.cross(up).normalized()
	if o.dot(out) < 0.0:
		o = -o
	var q := Basis(along, up, along.cross(up))
	var c := (a + b) * 0.5 + up * h * 0.5
	m.box(Vector3(len + 0.12, h + 0.12, 0.05), Transform3D(q, c + o * 0.01), EmpireKit.STEEL)
	var n := maxi(1, roundi(len / pane))
	for k in n:
		var p := a + along * (len * (k + 0.5) / n) + up * h * 0.5 + o * 0.04
		var hw := len / n * 0.5 - 0.035
		m.panel(p, along * hw, up * h * 0.5, EmpireKit.IRON, o)
		m.tone = EmpireKit.LAMP_OWN
		m.panel(p + up * h * 0.38 + o * 0.006, along * hw * 0.92, up * h * 0.06, EmpireKit.LAMP, o)
		m.tone = 0.0


## The mast arch over a bridge (its feet at `y`, `w` half across, at `z`): legs leaning aft into a crossbar with a gold
## crest, a dish and two whips on it. -> its top's middle.
static func arch(m: EmpireKit.Mesher, w: float, y: float, z: float, h: float, s := 1.0) -> Vector3:
	var top := Vector3(0, y + h, z + h * 0.42)
	for sx: float in [-1.0, 1.0]:
		var foot := Vector3(sx * w, y - 0.05, z)
		var knee := Vector3(sx * w * 0.86, y + h * 0.72, z + h * 0.34)
		m.cyl(foot, knee, 0.09 * s, 0.065 * s, EmpireKit.MAIN, 8)
		m.cyl(knee, Vector3(sx * w * 0.5, top.y, top.z), 0.065 * s, 0.055 * s, EmpireKit.MAIN, 8)
		m.cyl(knee, knee + Vector3(0, h * 0.75, h * 0.16), 0.02 * s, 0.008 * s, EmpireKit.STEEL, 5)   # (a whip)
	m.cyl(Vector3(-w * 0.52, top.y, top.z), Vector3(w * 0.52, top.y, top.z), 0.06 * s, 0.06 * s, EmpireKit.ACCENT, 8)
	m.cyl(top + Vector3(-w * 0.3, 0.1 * s, 0), top + Vector3(w * 0.3, 0.1 * s, 0), 0.05 * s, 0.05 * s, EmpireKit.STEEL, 8)   # (its scanner's bar)
	m.cyl(top, top + Vector3(0, 0.3 * s, 0), 0.05 * s, 0.03 * s, EmpireKit.GOLD, 8)
	return top + Vector3(0, 0.3 * s, 0)


## An awning on hoops from z `a` to `b`, `w` half across, its eaves at `y`, its posts' feet at `dy`: cloth in the empire's
## two colours stretched over them, hanging a little between, its hem gold.
static func awning(m: EmpireKit.Mesher, w: Callable, a: float, b: float, dy: float, y: float, bays := 4) -> void:
	var N := 6
	var at := func(z: float, i: int, drop: float) -> Vector3:
		var t := float(i) / N * 2.0 - 1.0
		return Vector3(t * float(w.call(z)), y + 0.42 * (1.0 - t * t) - drop, z)
	for k in bays + 1:
		var z := lerpf(a, b, float(k) / bays)
		for i in N:
			m.cyl(at.call(z, i, 0.02), at.call(z, i + 1, 0.02), 0.03, 0.03, EmpireKit.STEEL, 6, false)
		for sx: float in [-1.0, 1.0]:
			var e := Vector3(sx * float(w.call(z)), y, z)
			m.cyl(Vector3(e.x, dy, z), e, 0.045, 0.035, EmpireKit.STEEL, 8)
			m.cyl(e - Vector3(0, 0.12, 0), e + Vector3(0, 0.03, 0), 0.06, 0.06, EmpireKit.GOLD, 8)
	for k in bays:
		var za := lerpf(a, b, float(k) / bays)
		var zb := lerpf(a, b, float(k + 1) / bays)
		var zm := (za + zb) * 0.5
		for i in N:
			var zone := EmpireKit.ACCENT if (k + i) % 2 == 0 and i in [0, N - 1] else (EmpireKit.LEATHER if k % 2 == 0 else EmpireKit.ACCENT)
			for h: Array in [[za, 0.0, zm, 0.06], [zm, 0.06, zb, 0.0]]:
				var p := [at.call(h[0], i, h[1]), at.call(h[0], i + 1, h[1]), at.call(h[2], i + 1, h[3]), at.call(h[2], i, h[3])]
				var c: Vector3 = (p[0] + p[2]) * 0.5
				m.quad(p[0], p[1], p[2], p[3], zone, c - Vector3.UP)
				m.quad(p[0] - Vector3(0, 0.012, 0), p[1] - Vector3(0, 0.012, 0), p[2] - Vector3(0, 0.012, 0), p[3] - Vector3(0, 0.012, 0), zone, c + Vector3.UP)
