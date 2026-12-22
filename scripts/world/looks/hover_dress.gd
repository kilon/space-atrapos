extends RefCounted
## What every hover craft wears (2026-12-22): the farm vehicles (farm_hover_look.gd), the river barge
## (hover_barge_look.gd) and the hover ships (hover_ship_look.gd) over the same plain hulls - a steel gunwale and a line
## of light following the hull's curve, armour plates standing off its flanks, a high curved prow, lamps in its bow, slats
## in its stern; hover pads with stepped skirts; engine nacelles with an intake, ribs, fins and a petalled nozzle; a
## swept canopy; a deckhouse's columns and cornice. In EmpireKit's zones; plain shapes on any of its meshers.
## No class name (the live-code rule): loaded by path.
##   `half`: Callable(z) -> the hull's half width; `dy`: its deck; `hh`: its depth; `s`: how stout (1: a small vehicle)

const SEG := 14


static func hull(m: EmpireKit.Mesher, half: Callable, L: float, dy: float, hh: float, s: float, prow := true, plates := 4) -> void:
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
		var secs := [[z0 + L * 0.13, 0.03, dy + 0.1, dy - 0.02, 0.02], [z0 + L * 0.06, 0.09 * s, dy + 0.2 * s, dy - hh * 0.2, 0.03],
			[z0, 0.09 * s, dy + 0.36 * s, dy - hh * 0.3, 0.03], [z0 - L * 0.018, 0.07 * s, dy + 0.58 * s, dy + 0.02, 0.025],
			[z0 - L * 0.03, 0.05 * s, dy + 0.8 * s, dy + 0.34 * s, 0.02], [z0 - L * 0.034, 0.045 * s, dy + 0.96 * s, dy + 0.7 * s, 0.02]]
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
	m.cyl(c + up * 0.12, c - up * 0.045, r * 1.5, r * 1.42, EmpireKit.STEEL, seg)
	m.cyl(c - up * 0.045, c - up * 0.07, r * 1.36, r * 1.36, EmpireKit.ACCENT, seg, false)
	m.cyl(c - up * 0.07, c - up * 0.1, r * 1.34, r * 1.12, EmpireKit.IRON, seg)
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
	m.cyl(a - z * r * 0.95, a - z * r * 0.78, r * 0.8, r * 0.97, EmpireKit.STEEL, seg)
	m.disc(a - z * (r * 0.95 + 0.004), Vector3.FORWARD, Vector3.UP, r * 0.7, EmpireKit.IRON, seg)
	m.cyl(a - z * r * 1.35, a - z * r * 0.93, r * 0.03, r * 0.34, EmpireKit.GOLD, 12)
	for k in 5:
		var q := Basis(z, TAU * k / 5.0)
		m.box(Vector3(r * 0.12, r * 0.5, r * 0.05), Transform3D(q, a - z * r * 0.97 + q * Vector3(0, r * 0.45, 0)), EmpireKit.STEEL)
	m.cyl(a - z * r * 0.78, a, r * 0.97, r * 1.06, EmpireKit.MAIN, seg, false)
	m.cyl(a, b, r * 1.06, r * 0.86, EmpireKit.MAIN, seg, false)
	var len := (b - a).length()
	for f: float in [0.12, 0.5, 0.62]:   # (its ribs, the band between two of them)
		var rr := lerpf(1.06, 0.86, f) * r + 0.02
		m.cyl(a.lerp(b, f), a.lerp(b, f) + z * len * 0.04, rr, rr, EmpireKit.IRON, seg)
	m.cyl(a.lerp(b, 0.24), a.lerp(b, 0.38), r * 1.02 + 0.012, r * 0.985 + 0.012, EmpireKit.ACCENT, seg)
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
	m.loft([[c0 - 0.42, W * 0.55, y + 0.0, y - 0.05, 0.02], [c0 - 0.2, W * 0.9, y + 0.09, y - 0.03, 0.05], [lerpf(c0, c1, 0.35), W, y + 0.19, y, 0.09],
		[lerpf(c0, c1, 0.75), W, y + 0.17, y + 0.01, 0.08], [c1 + 0.2, W * 0.88, y + 0.11, y + 0.02, 0.05], [c1 + 0.42, W * 0.6, y + 0.12, y + 0.07, 0.02]],
		func(k: int, f: int) -> int: return EmpireKit.IRON if f == 4 else (EmpireKit.ACCENT if f in [2, 3, 5, 6] or k == 4 else EmpireKit.MAIN))
	m.boxat(Vector3(W * 1.0, 0.03, 0.5), Vector3(0, y + 0.19, lerpf(c0, c1, 0.5)), EmpireKit.IRON)   # (its vent)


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
	var ch := minf(sz.y * 0.28, 0.26)
	var secs := [[z0, w * 0.86, c.y + sz.y * 0.86, c.y, ch], [z0 + sz.z * 0.1, w, c.y + sz.y, c.y, ch], [z0 + sz.z * 0.9, w, c.y + sz.y, c.y, ch], [z0 + sz.z, w * 0.86, c.y + sz.y * 0.86, c.y, ch]]
	m.loft(secs, func(_k: int, _f: int) -> int: return EmpireKit.MAIN)
	for i in ribs:
		var z := z0 + sz.z * lerpf(0.14, 0.86, i / float(maxi(ribs - 1, 1)))
		m.loft([[z - 0.045, w + 0.03, c.y + sz.y + 0.03, c.y, ch], [z + 0.045, w + 0.03, c.y + sz.y + 0.03, c.y, ch]],
			func(_k: int, _f: int) -> int: return EmpireKit.ACCENT if i % 2 == 0 else EmpireKit.STEEL)
	for sx: float in [-1.0, 1.0]:
		var z := z0 + sz.z * 0.32
		m.boxat(Vector3(0.05, sz.y * 0.56, 0.12), Vector3(c.x + sx * w, c.y + sz.y * 0.4, z), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_BLUE
		m.boxat(Vector3(0.06, sz.y * 0.44, 0.05), Vector3(c.x + sx * w, c.y + sz.y * 0.4, z), EmpireKit.LAMP)
		m.tone = 0.0
