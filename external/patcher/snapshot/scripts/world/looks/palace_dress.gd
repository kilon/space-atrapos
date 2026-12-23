extends RefCounted
## The palace station's detail (minoan_palace_station_look.gd lays the station out and calls these): what the reference
## sheets show over its plain masses - faceted bastions with buttresses and a columned gallery under the crown, sloped
## stone aprons down the flanks, the stepped gable over the mouth, terraces of palace blocks, trees, the machinery hull
## underneath, the hall's ribs. Everything here is drawn only (the solids stay the look's boxes, "ghost" ones where a
## form stands out of them) and cheap: windows are drawn by the shader on one flat panel (`windows`), small colonnades
## are six-sided posts, trees two cones.
## No class name (the live-code rule): preloaded by the look. `P` is the look's Plan.

const Z_MAIN := 0
const Z_RED := 1
const Z_IRON := 2
const Z_STEEL := 3
const Z_LAMP := 4
const Z_ROUNDEL := 6
const Z_BANNER := 7
const Z_LEAVES := 10
const Z_FRIEZE := 12
const Z_GOLD := 13
const Z_TEAL := 14
const WARM := 0.25             # (`windows`' kinds: the green channel the shader reads on dark metal)
const COOL := 0.5              # teal ones, fewer
const TALL := 0.75             # tall slits, warm


# --- The forms ---------------------------------------------------------------------------------------------------

## A rectangle with its corners cut (half `hx`, `hz`, the cut `ch`) at height `y` round `c`: 8 points.
static func ring(c: Vector3, hx: float, hz: float, ch: float, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for q: Vector2 in [Vector2(-hx + ch, -hz), Vector2(hx - ch, -hz), Vector2(hx, -hz + ch), Vector2(hx, hz - ch),
			Vector2(hx - ch, hz), Vector2(-hx + ch, hz), Vector2(-hx, hz - ch), Vector2(-hx, -hz + ch)]:
		out.append(Vector3(c.x + q.x, y, c.z + q.y))
	return out


## A rounded square's line (half `h`; SQ: how square) at height `y` round `c`: `n` points.
const SQ := 6.0
static func soft_ring(c: Vector3, h: float, y: float, n := 24, turn := 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	for j in n:
		var q := ShipKit.round_at(TAU * (j + turn) / n, SQ)
		out.append(Vector3(c.x + q.x * h, y, c.z + q.y * h))
	return out


## A smooth body standing round `c`: its line up it, [[y, half width], ...] (a rounded square; `sq` 2: round).
static func body(P, c: Vector3, prof: Array, zone: int, g := 0.0, caps := [false, false], sq := SQ, seg := 24) -> void:
	P.d("turned", [prof.map(func(q: Array) -> Array: return [Vector3(c.x, q[0], c.z), Vector3(q[1], 0, 0), Vector3(0, 0, q[1]), sq]), zone, caps, seg, g])


## The skin between two rings (`g`: the windows' kind on Z_IRON).
static func skin(P, a: PackedVector3Array, b: PackedVector3Array, zone: int, g := 0.0) -> void:
	var c := Vector3.ZERO
	for k in 8:
		c += (a[k] + b[k]) / 16.0
	for k in 8:
		var j := (k + 1) % 8
		P.d("quad", [a[k], a[j], b[j], b[k], zone, c, g])


## A ring closed flat, facing `up`.
static func cap(P, a: PackedVector3Array, up: float, zone: int) -> void:
	var c := (a[0] + a[4]) * 0.5 - Vector3(0, up * 10.0, 0)
	P.d("quad", [a[0], a[1], a[2], a[7], zone, c])
	P.d("quad", [a[7], a[2], a[3], a[6], zone, c])
	P.d("quad", [a[6], a[3], a[4], a[5], zone, c])


## A block with cut corners standing from y0 to y1, closed on top (and under, `under`).
static func block(P, c: Vector3, hx: float, hz: float, ch: float, y0: float, y1: float, zone: int, under := false) -> void:
	var a := ring(c, hx, hz, ch, y0)
	var b := ring(c, hx, hz, ch, y1)
	skin(P, a, b, zone)
	cap(P, b, 1.0, zone)
	if under:
		cap(P, a, -1.0, zone)


## A block of eight free corners: `lo` and `hi` four each, in order round it.
static func hexa(P, lo: Array, hi: Array, zone: int, under := true) -> void:
	var c := Vector3.ZERO
	for p: Vector3 in lo + hi:
		c += p / 8.0
	for k in 4:
		var j := (k + 1) % 4
		P.d("quad", [lo[k], lo[j], hi[j], hi[k], zone, c])
	P.d("quad", [hi[0], hi[1], hi[2], hi[3], zone, c])
	if under:
		P.d("quad", [lo[0], lo[1], lo[2], lo[3], zone, c])


## A wall of windows (the shader's): a dark panel round `mid`, half `right` and `down`, facing `n`.
static func windows(P, mid: Vector3, right: Vector3, down: Vector3, n: Vector3, kind := WARM) -> void:
	P.d("panel", [mid, right, down, Z_IRON, n, kind])


## A small red column (six-sided, its black capital a box): the far colonnades'.
static func post(P, foot: Vector3, h: float, k := 0.09) -> void:
	P.d("cyl", [foot, foot + Vector3(0, h * 0.86, 0), h * k * 0.75, h * k, Z_RED, 6, false])
	P.dbox(Vector3(h * k * 2.9, h * 0.14, h * k * 2.9), foot + Vector3(0, h * 0.93, 0), Z_IRON)


## A colonnade from `a` to `b`, `h` tall: posts every `step`, dark windows behind them (`n`: out of the wall, `back`
## behind the posts), the red beam and gold line over them.
static func colonnade(P, a: Vector3, b: Vector3, h: float, step: float, n: Vector3, back := 8.0) -> void:
	var L := a.distance_to(b)
	var t := (b - a) / L
	var k := maxi(1, roundi(L / step))
	for j in k + 1:
		post(P, a + t * (L * j / k), h)
	var m := (a + b) * 0.5
	windows(P, m - n * back + Vector3(0, h * 0.5, 0), t * L * 0.5, Vector3(0, -h * 0.5, 0), n, WARM)
	var yaw := atan2(n.x, n.z)
	P.dbox(Vector3(L + h * 0.3, h * 0.16, h * 0.42), m + Vector3(0, h * 1.08, 0), Z_RED, yaw)
	P.dbox(Vector3(L + h * 0.36, h * 0.05, h * 0.5), m + Vector3(0, h * 1.185, 0), Z_GOLD, yaw)


## A cypress or (`round`) an olive, `h` tall.
static func tree(P, foot: Vector3, h: float, olive := false) -> void:
	if olive:
		var r := h * 0.42
		P.d("cyl", [foot, foot + Vector3(0, h * 0.45, 0), h * 0.05, h * 0.04, Z_IRON, 5, false])
		P.d("cyl", [foot + Vector3(0, h * 0.3, 0), foot + Vector3(0, h * 0.62, 0), r * 0.6, r, Z_LEAVES, 6, true])
		P.d("cyl", [foot + Vector3(0, h * 0.62, 0), foot + Vector3(0, h, 0), r, r * 0.35, Z_LEAVES, 6, true])
	else:
		P.d("cyl", [foot, foot + Vector3(0, h * 0.3, 0), h * 0.07, h * 0.13, Z_LEAVES, 6, false])
		P.d("cyl", [foot + Vector3(0, h * 0.3, 0), foot + Vector3(0, h, 0), h * 0.13, h * 0.01, Z_LEAVES, 6, false])


## A strip of garden from `a` to `b`, `w` wide: its bed in a stone kerb, trees along it.
static func garden(P, a: Vector3, b: Vector3, w: float, h: float, step: float) -> void:
	var L := a.distance_to(b)
	var t := (b - a) / L
	var yaw := atan2(t.x, t.z)
	var m := (a + b) * 0.5
	P.dbox(Vector3(w + 4.0, 5.0, L + 4.0), m + Vector3(0, 2.5, 0), Z_MAIN, yaw)
	P.dbox(Vector3(w, 2.0, L), m + Vector3(0, 5.0, 0), Z_LEAVES, yaw)
	var side := Vector3(t.z, 0, -t.x)
	var k := maxi(1, int(L / step))
	for j in k:
		var at: Vector3 = a + t * (L * (j + 0.5) / k) + side * w * P.rng.randf_range(-0.25, 0.25) + Vector3(0, 5.0, 0)
		tree(P, at, h * P.rng.randf_range(0.7, 1.15), P.rng.randf() < 0.4)


## A slender spire standing on `foot`: a stepped stone shaft, a teal light up it, its needle.
static func spire(P, foot: Vector3, h: float) -> void:
	var w := h * 0.055
	block(P, foot, w * 1.5, w * 1.5, w * 0.4, foot.y, foot.y + h * 0.16, Z_MAIN)
	P.dbox(Vector3(w * 3.2, h * 0.012, w * 3.2), foot + Vector3(0, h * 0.165, 0), Z_GOLD)
	skin(P, ring(foot, w, w, w * 0.3, foot.y + h * 0.16), ring(foot, w * 0.7, w * 0.7, w * 0.2, foot.y + h * 0.5), Z_MAIN)
	P.dbox(Vector3(w * 1.9, h * 0.02, w * 1.9), foot + Vector3(0, h * 0.5, 0), Z_RED)
	P.d("cyl", [foot + Vector3(0, h * 0.5, 0), foot + Vector3(0, h * 0.72, 0), w * 0.5, w * 0.3, Z_MAIN, 6, false])
	P.d("cyl", [foot + Vector3(0, h * 0.72, 0), foot + Vector3(0, h, 0), w * 0.16, w * 0.03, Z_IRON, 5, false])
	P.tone(EmpireKit.LAMP_BLUE)
	for s: float in [-1.0, 1.0]:
		P.dbox(Vector3(w * 0.22, h * 0.24, w * 0.12), foot + Vector3(0, h * 0.33, s * w * 0.86), Z_LAMP)
	P.lamp("blue", foot + Vector3(0, h + 1.5, 0), 3.0)


# --- The bastions ------------------------------------------------------------------------------------------------

## A battered bastion's skin (the look's _bastion: `c` its middle, half `f` at y0, half `t` at y1): cut corners, a
## plinth, two buttresses a face, slits of light, the wave band on a raised belt, the roundel in a gold ring; a gallery of
## red columns under the crown; the crown a gun platform with merlons; under it a faceted foot down to a spike.
## `faces`: the ones seen (outward normals).
static func bastion(P, c: Vector3, f: float, t: float, y0: float, y1: float, faces: Array) -> void:
	var H := y1 - y0
	# (its line: swept - broad at the foot, drawn in, all but upright at the crown)
	var half := func(y: float) -> float:
		var q := clampf((y - y0) / H, 0.0, 1.0)
		return f - (f - t) * (q + 0.13 * sin(PI * q))
	var lean := func(y: float) -> float: return (f - t) / H * (1.0 + 0.13 * PI * cos(PI * clampf((y - y0) / H, 0.0, 1.0)))
	var up := func(ya: float, yb: float, out: float, steps := 1) -> Array:
		return range(steps + 1).map(func(k: int) -> Array:
			var y := lerpf(ya, yb, float(k) / steps)
			return [y, float(half.call(y)) + out])
	var yg := y1 - minf(56.0, H * 0.09)   # (the gallery's floor)
	body(P, c, up.call(y0, yg, 0.0, 6), Z_MAIN)
	# The plinth, its rounded ledge; a dark foot under it with windows, a bowl drawn in to a spike.
	var yp := lerpf(y0, y1, 0.07)
	body(P, c, [[y0 - 2.0, f + 6.0], [y0 + 6.0, f + 11.0], [lerpf(y0, yp, 0.5), float(half.call(lerpf(y0, yp, 0.5))) + 11.0], [yp, float(half.call(yp)) + 9.0]], Z_MAIN)
	body(P, c, [[yp, float(half.call(yp)) + 9.0], [yp + 5.0, half.call(yp + 5.0)]], Z_GOLD)
	body(P, c, [[y0 - 2.0, f + 6.0], [y0 - f * 0.05, f * 1.01], [y0 - f * 0.12, f * 0.94]], Z_STEEL)
	body(P, c, [[y0 - f * 0.12, f * 0.94], [y0 - f * 0.32, f * 0.86]], Z_IRON, COOL)
	body(P, c, [[y0 - f * 0.32, f * 0.86], [y0 - f * 0.42, f * 0.8], [y0 - f * 0.54, f * 0.68], [y0 - f * 0.63, f * 0.54], [y0 - f * 0.68, f * 0.42]], Z_MAIN, 0.0, [false, false], 4.0)
	body(P, c, [[y0 - f * 0.68, f * 0.42], [y0 - f * 0.86, f * 0.3]], Z_IRON, WARM, [false, false], 4.0)
	body(P, c, [[y0 - f * 0.86, f * 0.3], [y0 - f * 0.93, f * 0.24], [y0 - f * 0.98, f * 0.1]], Z_STEEL, 0.0, [false, true], 3.0)
	var tip := Vector3(c.x, y0 - f * 0.9, c.z)
	P.d("cyl", [tip, tip - Vector3(0, f * 0.66, 0), f * 0.09, f * 0.01, Z_IRON, 8, false])
	P.lamp("blue", tip - Vector3(0, f * 0.66 + 3.0, 0), 5.0)
	# The belts: the wave frieze low, a red one high - proud of the stone, gold rails.
	for b: Array in [[0.17, 17.0, true], [0.8, 11.0, false]]:
		var yb := lerpf(y0, y1, b[0])
		var hh := float(b[1]) * H / 870.0 + 5.0
		body(P, c, up.call(yb - hh, yb + hh, 2.4), Z_MAIN if b[2] else Z_RED)
		for s: float in [-1.0, 1.0]:
			body(P, c, up.call(yb + s * hh - 2.0, yb + s * hh + 2.0, 6.0), Z_GOLD if b[2] else Z_IRON)
		if b[2]:
			var r := soft_ring(c, float(half.call(yb - hh + 2.0)) + 5.0, yb - hh + 2.0)
			var q := soft_ring(c, float(half.call(yb + hh - 2.0)) + 5.0, yb + hh - 2.0)
			var mid := Vector3(c.x, yb, c.z)
			for k in 4:   # (all the way round, the rounded corners too)
				for e: Array in [[-1, 1], [1, 3], [3, 5]]:
					var i: int = posmod(k * 6 + int(e[0]), 24)
					var j: int = (k * 6 + int(e[1])) % 24
					P.d("quad", [q[i], q[j], r[j], r[i], Z_FRIEZE, mid, maxf(1.0, roundf(r[i].distance_to(r[j]) / (hh * 2.4))) / 40.0])
	for n: Vector3 in faces:
		var tan := Vector3.UP.cross(n).normalized()
		var on := func(u: float, y: float, out: float) -> Vector3: return Vector3(c.x, y, c.z) + n * (half.call(y) + out) + tan * u
		var nn := func(y: float) -> Vector3: return (n + Vector3(0, lean.call(y), 0)).normalized()
		var dn := func(y: float) -> Vector3: return Vector3(0, -1, 0) + n * float(lean.call(y))
		var yb0 := lerpf(y0, y1, 0.215)
		var yb1 := lerpf(y0, y1, 0.765)
		# (the buttresses: slabs up the face either side, thinning as they rise)
		for s: float in [-1.0, 1.0]:
			var edge: Array = []
			for k in 5:   # (up the face with its sweep)
				var y := lerpf(yb0, yb1, k / 4.0)
				var w := f * lerpf(0.085, 0.06, k / 4.0)
				edge.append([on.call(float(half.call(y)) * 0.6 * s, y, -f * 0.02), tan * w, nn.call(y) * f * lerpf(0.095, 0.05, k / 4.0), 3.6])
			P.d("turned", [edge, Z_MAIN, [true, true], 12])
			P.tone(EmpireKit.LAMP_OWN)   # (a line of light beside each)
			for k in 4:
				var ya := lerpf(yb0 + 14.0, yb1 - 14.0, k / 4.0)
				var yc := lerpf(yb0 + 14.0, yb1 - 14.0, (k + 1) / 4.0)
				var ga: float = float(half.call(ya)) * 0.6 * s - s * f * lerpf(0.128, 0.096, k / 4.0)
				var gc: float = float(half.call(yc)) * 0.6 * s - s * f * lerpf(0.128, 0.096, (k + 1) / 4.0)
				P.d("quad", [on.call(ga - 1.6, ya, 1.0), on.call(ga + 1.6, ya, 1.0), on.call(gc + 1.6, yc, 1.0), on.call(gc - 1.6, yc, 1.0), Z_LAMP, c])
			# (tall slits in the outer strips; small windows)
			var ys := lerpf(y0, y1, 0.55)
			windows(P, on.call(half.call(ys) * 0.29 * s, lerpf(y0, y1, 0.69), 1.0), tan * f * 0.045, dn.call(lerpf(y0, y1, 0.69)) * H * 0.045, nn.call(lerpf(y0, y1, 0.69)), TALL)
		# (the roundel, gold round it, on a stone panel)
		var ym := lerpf(y0, y1, 0.46)
		var r: float = half.call(ym) * 0.4
		var rn: Vector3 = nn.call(ym)
		P.d("cyl", [on.call(0.0, ym, 0.0) - rn * 4.0, on.call(0.0, ym, 0.0) + rn * 5.0, r * 1.14, r * 1.09, Z_GOLD, 32, true])
		P.d("disc", [on.call(0.0, ym, 0.0) + rn * 5.4, rn, Vector3.UP, r, Z_ROUNDEL, 40])
		windows(P, on.call(0.0, lerpf(y0, y1, 0.255), 1.0), tan * half.call(yb0) * 0.42, dn.call(lerpf(y0, y1, 0.255)) * H * 0.014, nn.call(lerpf(y0, y1, 0.255)), WARM)
		windows(P, on.call(0.0, lerpf(y0, y1, 0.115), 1.6), tan * half.call(yb0) * 0.5, dn.call(lerpf(y0, y1, 0.115)) * H * 0.012, nn.call(lerpf(y0, y1, 0.115)), COOL)
	# The gallery: set back, red columns round it, the platform over them on its corbels.
	var gt: float = half.call(yg)
	var gh := y1 - yg - 7.0
	body(P, c, [[yg - 5.0, gt + 3.0], [yg, gt + 3.0]], Z_GOLD, 0.0, [false, true])
	var core := gt * 0.78
	body(P, c, [[yg, core], [y1, core]], Z_IRON, WARM)
	var pr := soft_ring(c, gt - gh * 0.2, yg, 24, 0.5)
	for k in 24:
		post(P, pr[k], gh, 0.1)
		if k % 6 == 5 or k % 6 == 0:   # (the long middles of its sides: two more)
			post(P, pr[k].lerp(pr[(k + 1) % 24] if k % 6 == 5 else pr[k - 1 if k > 0 else 23], 0.36), gh, 0.1)
	body(P, c, [[y1 - 7.0, gt + 2.0], [y1 - 2.0, gt + 7.0], [y1 + 6.0, gt + 8.0], [y1 + 12.0, gt + 4.0]], Z_MAIN, 0.0, [true, true])
	body(P, c, [[y1 - 1.0, gt + 9.0], [y1 + 3.0, gt + 9.0]], Z_GOLD)
	# The crown's stage: windows, a red band, its lip, merlons between which the guns look out.
	var st := t * 0.72
	body(P, c, [[y1 + 12.0, st + 14.0], [y1 + 20.0, st + 5.0], [y1 + 34.0, st]], Z_MAIN)
	body(P, c, [[y1 + 34.0, st], [y1 + 52.0, st]], Z_IRON, TALL)
	body(P, c, [[y1 + 52.0, st], [y1 + 61.0, st + 2.5], [y1 + 68.0, st + 9.0]], Z_RED)
	body(P, c, [[y1 + 68.0, st + 9.0], [y1 + 74.0, st + 12.0], [y1 + 84.0, st + 12.0], [y1 + 90.0, st + 9.0]], Z_MAIN, 0.0, [false, true])
	body(P, c, [[y1 + 67.0, st + 11.0], [y1 + 71.0, st + 12.5]], Z_GOLD)
	var mr := soft_ring(c, st + 5.0, y1 + 90.0)
	for k in 24:
		var a := mr[k]
		var b := mr[(k + 1) % 24]
		var dir := (b - a).normalized()
		var m := roundi(a.distance_to(b) / 24.0) if a.distance_to(b) > 15.0 or k % 2 == 0 else 0
		for j in maxi(m, 1 if k % 2 == 0 else 0):
			P.dbox(Vector3(7.0, 7.0, minf(12.0, a.distance_to(b) * 0.6)), a.lerp(b, (j + 0.5) / maxi(m, 1)) + Vector3(0, 3.5, 0), Z_MAIN, atan2(dir.x, dir.z))


# --- The flanks and the back ---------------------------------------------------------------------------------------

## An outer wall (its middle `c` on its face, facing `n`, `length` long, from the floor `fl` to `top`): bays - a sloped
## stone apron with its slits, then a wall of windows between pilasters - a gallery of red columns along the top, the wave
## frieze under it, conduits and teal light along the foot. `skip`: [from, to] along it a bastion covers.
static func flank(P, c: Vector3, n: Vector3, length: float, fl: float, top: float, skip: Array) -> void:
	var t := Vector3.UP.cross(n).normalized()
	var at := func(u: float, y: float, out: float) -> Vector3: return Vector3(c.x, y, c.z) + n * out + t * u
	var yaw := atan2(n.x, n.z)
	var hidden := func(u: float) -> bool:
		for s: Vector2 in skip:
			if u > s.x and u < s.y:
				return true
		return false
	var y_gal := top - 58.0        # (the gallery's floor)
	var y_ap := top - 190.0        # (the aprons' head)
	var bays := roundi(length / 200.0)
	var bw := length / bays
	for k in bays:
		var u := -length * 0.5 + (k + 0.5) * bw
		if hidden.call(u):
			continue
		if k % 2 == 0:   # (an apron: battered, 62 m out at its foot; solid as a box half as deep)
			var w0 := bw * 0.47
			var w1 := bw * 0.41
			var out := func(y: float) -> float: return 14.0 + 48.0 * pow(clampf((y_ap - y) / (y_ap - fl + 40.0), 0.0, 1.0), 1.6)   # (a buttress swept out to its foot)
			P.d("turned", [range(4).map(func(q: int) -> Array:
				var y := lerpf(fl - 40.0, y_ap, q / 3.0)
				return [at.call(u, y, 0.0), t * lerpf(w0, w1, q / 3.0), n * float(out.call(y)), 8.0]), Z_MAIN, [true, true], 16])
			P.box(Vector3(w0 * 2.0, y_ap - fl + 40.0, 42.0), at.call(u, (y_ap + fl - 40.0) * 0.5, 19.0), "ghost", yaw)
			P.dbox(Vector3(w1 * 2.0 + 6.0, 6.0, 20.0), at.call(u, y_ap + 3.0, 7.0), Z_GOLD, yaw)
			var on := func(uu: float, y: float, o: float) -> Vector3: return at.call(uu, y, float(out.call(y)) + o)
			var tilt := func(y: float) -> Array:   # ([down its face, out of it] there)
				var sl: float = (float(out.call(y - 4.0)) - float(out.call(y + 4.0))) / 8.0
				return [Vector3(0, -1, 0) + n * sl, (n + Vector3(0, sl, 0)).normalized()]
			var hi: Array = tilt.call(lerpf(fl, y_ap, 0.6))
			var lo: Array = tilt.call(lerpf(fl, y_ap, 0.15))
			if k % 4 == 0:
				for q in 3:
					windows(P, on.call(u + (q - 1) * bw * 0.2, lerpf(fl, y_ap, 0.62), 0.8), t * 8.0, hi[0] * 46.0, hi[1], TALL)
				P.d("panel", [on.call(u, lerpf(fl, y_ap, 0.16), 1.2), t * bw * 0.37, lo[0] * 17.0, Z_FRIEZE, lo[1], 4.0 / 40.0])
				P.d("panel", [on.call(u, lerpf(fl, y_ap, 0.16) + 21.0, 1.4), t * bw * 0.37, lo[0] * 2.2, Z_RED, lo[1]])
				P.d("panel", [on.call(u, lerpf(fl, y_ap, 0.16) - 21.0, 1.4), t * bw * 0.37, lo[0] * 2.2, Z_RED, lo[1]])
			else:
				P.d("disc", [on.call(u, lerpf(fl, y_ap, 0.58), 1.4), hi[1], Vector3.UP, 42.0, Z_GOLD, 32])
				P.d("disc", [on.call(u, lerpf(fl, y_ap, 0.58), 2.2), hi[1], Vector3.UP, 38.5, Z_ROUNDEL, 32])
				windows(P, on.call(u, lerpf(fl, y_ap, 0.14), 0.8), t * bw * 0.3, lo[0] * 7.0, lo[1], WARM)
		else:            # (the windows' bay: two storeys of them, a balcony between, pilasters)
			for y: Array in [[0.24, 0.17], [0.66, 0.2]]:
				windows(P, at.call(u, lerpf(fl, y_ap, y[0]), 0.8), t * bw * 0.44, Vector3(0, -(y_ap - fl) * float(y[1]), 0), n, WARM)
			P.dbox(Vector3(bw * 0.94, 12.0, 22.0), at.call(u, lerpf(fl, y_ap, 0.435), 11.0), Z_MAIN, yaw)
			P.dbox(Vector3(bw * 0.94, 3.0, 23.0), at.call(u, lerpf(fl, y_ap, 0.435) + 6.0, 11.0), Z_GOLD, yaw)
			for q in 4:
				P.dbox(Vector3(7.0, y_ap - fl - 20.0, 9.0), at.call(u + (q - 1.5) * bw * 0.28, (y_ap + fl) * 0.5, 4.5), Z_MAIN if q % 3 == 0 else Z_RED, yaw)
			P.dbox(Vector3(bw * 0.7, 26.0, 30.0), at.call(u, fl - 6.0, 15.0), Z_STEEL, yaw)
	# (along the whole wall: the frieze between its rails, the gallery over it, the conduits at the foot)
	P.dbox(Vector3(length, 10.0, 12.0), at.call(0.0, y_ap + 24.0, 6.0), Z_MAIN, yaw)
	var segs := roundi(length / 260.0)
	for k in segs:
		var u := -length * 0.5 + (k + 0.5) * length / segs
		if not hidden.call(u):
			P.d("panel", [at.call(u, y_ap + 58.0, 3.2), t * length / segs * 0.5, Vector3(0, -20.0, 0), Z_FRIEZE, n, 6.0 / 40.0])
	P.dbox(Vector3(length, 3.0, 5.0), at.call(0.0, y_ap + 82.0, 2.5), Z_GOLD, yaw)
	P.dbox(Vector3(length, 3.0, 5.0), at.call(0.0, y_ap + 34.0, 2.5), Z_GOLD, yaw)
	P.dbox(Vector3(length, 14.0, 34.0), at.call(0.0, y_gal - 7.0, 17.0), Z_MAIN, yaw)
	P.dbox(Vector3(length, 3.0, 35.0), at.call(0.0, y_gal - 12.0, 17.0), Z_GOLD, yaw)
	windows(P, at.call(0.0, y_gal + 22.0, 0.8), t * length * 0.5, Vector3(0, -22.0, 0), n, WARM)
	var cols := roundi(length / 34.0)
	for k in cols + 1:
		var u := -length * 0.5 + k * length / cols
		if not hidden.call(u):
			post(P, at.call(u, y_gal, 26.0), 44.0)
	P.dbox(Vector3(length, 10.0, 36.0), at.call(0.0, top - 9.0, 17.0), Z_RED, yaw)
	P.dbox(Vector3(length, 4.0, 40.0), at.call(0.0, top - 2.0, 18.0), Z_GOLD, yaw)
	P.tone(EmpireKit.LAMP_BLUE)
	P.dbox(Vector3(length, 3.0, 1.6), at.call(0.0, fl - 52.0, 0.8), Z_LAMP, yaw)


# --- The front -----------------------------------------------------------------------------------------------------

## The gable over the mouth (its middle `at` on the frieze band's face, facing -z): a stepped stone panel in a gold frame,
## the great roundel on it, horns either side; the architrave's corbels and its end blocks.
static func gable(P, at: Vector3, r: float) -> void:
	var y := at.y
	for s: Array in [[270.0, 96.0, 0.0, 14.0], [225.0, 122.0, 14.0, 12.0], [176.0, 142.0, 26.0, 10.0]]:
		var w: float = s[0]
		var h: float = s[1]
		var z := at.z - float(s[2]) - float(s[3]) * 0.5
		var face := PackedVector2Array([Vector2(-w, 6.0 - h), Vector2(w, 6.0 - h)])   # (its head a low arch, gold over it)
		var arch: Array = []
		for k in 13:
			var u := 1.0 - k / 6.0
			var top := h - 6.0 + w * 0.16 * (1.0 - u * u)
			face.append(Vector2(u * w, top))
			arch.append([Vector3(at.x + u * w, y + 14.0 + top, z - 1.0), Vector3(0, 0, float(s[3]) * 0.5 + 3.0), Vector3(0, 4.5, 0), 3.0])
		P.d("slab", [face, Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, 1), Vector3.UP), Vector3(at.x, y + 14.0, z)), float(s[3]), Z_MAIN, Z_MAIN])
		P.d("turned", [arch, Z_GOLD, [true, true], 8])
		for q: float in [-1.0, 1.0]:
			P.dbox(Vector3(6.0, h * 2.0 - 12.0, float(s[3]) + 3.0), Vector3(at.x + q * w, y + 14.0, z - 1.0), Z_GOLD)
	var f := Vector3(at.x, y + 14.0, at.z - 36.0)
	P.d("cyl", [f, f - Vector3(0, 0, 7.0), r * 1.13, r * 1.1, Z_GOLD, 48, true])
	P.d("cyl", [f, f - Vector3(0, 0, 9.0), r * 1.03, r * 1.02, Z_RED, 48, true])
	P.d("disc", [f - Vector3(0, 0, 9.4), Vector3(0, 0, -1), Vector3.UP, r, Z_ROUNDEL, 64])
	for q: float in [-1.0, 1.0]:   # (a small roundel's place either side: lit slits)
		windows(P, Vector3(at.x + q * 248.0, y + 10.0, at.z - 14.6), Vector3(13.0, 0, 0), Vector3(0, -58.0, 0), Vector3(0, 0, -1), TALL)


# --- Underneath ----------------------------------------------------------------------------------------------------

## The hull under the floor (`y` its top, half `ox` x `oz`): faceted steps of dark plate and stone, windows round them,
## ribs, machinery hanging off them, pods, the keel's collar.
static func keel(P, y: float, ox: float, oz: float) -> void:
	var o := Vector3.ZERO
	# [half x, half z, y under the top, the zone down to it, its windows' kind]
	var st := [[ox + 24.0, oz + 24.0, 0.0, Z_MAIN, 0.0], [ox + 24.0, oz + 24.0, 26.0, Z_MAIN, 0.0], [ox - 6.0, oz - 6.0, 42.0, Z_STEEL, 0.0],
		[ox - 12.0, oz - 12.0, 66.0, Z_IRON, WARM], [ox - 150.0, oz - 150.0, 108.0, Z_MAIN, 0.0], [ox - 158.0, oz - 158.0, 132.0, Z_IRON, COOL],
		[ox - 420.0, oz - 420.0, 188.0, Z_STEEL, 0.0], [ox - 428.0, oz - 428.0, 214.0, Z_IRON, WARM], [ox - 640.0, oz - 700.0, 262.0, Z_MAIN, 0.0],
		[ox - 646.0, oz - 706.0, 282.0, Z_IRON, COOL]]
	var sqs := [14.0, 14.0, 13.0, 12.0, 10.0, 10.0, 7.0, 7.0, 5.0, 5.0]   # (squarer at the floor, rounder as it goes down: a ship's bottom)
	for k in range(1, st.size()):
		var a: Array = st[k - 1]
		var b: Array = st[k]
		var keys: Array = []
		var bulge: bool = float(b[4]) == 0.0 and float(b[2]) - float(a[2]) > 30.0
		for q in (5 if bulge else 2):   # (the broad plates swell between their steps)
			var u := q / (4.0 if bulge else 1.0)
			var dy := lerpf(float(a[2]), float(b[2]), pow(u, 1.9) if bulge else u)
			keys.append([Vector3(0, y - dy, 0), Vector3(lerpf(a[0], b[0], u), 0, 0), Vector3(0, 0, lerpf(a[1], b[1], u)), lerpf(sqs[k - 1], sqs[k], u)])
		P.d("turned", [keys, b[3], [false, k == st.size() - 1], 32, b[4]])
	var inset := func(u: float, ht: float, hn: float, sq: float) -> float: return hn * (1.0 - pow(1.0 - pow(minf(absf(u) / ht, 0.99), sq), 1.0 / sq))
	# (ribs over the sloped plates, on every side)
	for side in 4:
		var a := PI * 0.5 * side
		var n := Vector3(sin(a), 0, cos(a))
		var t := Vector3(n.z, 0, -n.x)
		var hn := oz if side % 2 == 0 else ox
		var ht := ox if side % 2 == 0 else oz
		var k := -5
		while k <= 5:
			var u := k * ht * 0.165
			var ribs := [[1.0, 8.0, 0.92, 156.0, 66.0, 108.0, 12.0, 10.0, Z_STEEL if k % 2 else Z_RED, 10.0]]
			if absf(u) < ht - 460.0:
				ribs.append([0.9, 160.0, 0.75, 424.0, 132.0, 188.0, 10.0, 7.0, Z_IRON, 9.0])
			for q: Array in ribs:   # (bowed with the plate they lie on)
				var keys: Array = []
				for e in 4:
					var v := e / 3.0
					var uu := u * lerpf(q[0], q[2], v)
					var hh := hn - lerpf(q[1], q[3], v)
					var p := t * uu + n * (hh - float(inset.call(uu, ht - lerpf(q[1], q[3], v), hh, lerpf(q[6], q[7], v)))) + Vector3(0, y - lerpf(q[4], q[5], pow(v, 1.9)), 0)
					keys.append([p, t * float(q[9]), Vector3(0, 13.0, 0), 3.0])
				P.d("turned", [keys, q[8], [true, true], 6])
			k += 1
	# (the machinery: blocks and tanks along the steps)
	for q in 130:
		var lv := q % 3
		var hx: float = [ox - 80.0, ox - 290.0, ox - 540.0][lv]
		var hz: float = [oz - 80.0, oz - 290.0, oz - 560.0][lv]
		var yy: float = y - [90.0, 162.0, 238.0][lv]
		var along: float = P.rng.randf_range(-0.88, 0.88)
		var p := Vector3(hx * (1.0 if q & 4 else -1.0), yy, hz * along) if q & 8 else Vector3(hx * along, yy, hz * (1.0 if q & 4 else -1.0))
		var s := Vector3(P.rng.randf_range(16.0, 60.0), P.rng.randf_range(14.0, 34.0), P.rng.randf_range(16.0, 60.0))
		P.dbox(s, p - Vector3(0, s.y * 0.3, 0), [Z_STEEL, Z_IRON, Z_MAIN, Z_STEEL, Z_IRON][q % 5])
		if q % 4 == 0:
			P.lamp("own" if q % 8 else "blue", p - Vector3(0, s.y * 0.8 + 1.5, 0), 3.0)
	# (pods hanging at the second step's corners and sides: a drum, its lit collar, a spike)
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 0)]:
		var p := Vector3(e.x * (ox - 330.0), y - 150.0, e.y * (oz - 330.0))
		var fall := func(prof: Array) -> Array: return prof.map(func(q: Array) -> Array: return [p.y - float(q[0]), q[1]])
		body(P, p, fall.call([[-20.0, 54.0], [10.0, 63.0], [40.0, 60.0], [62.0, 50.0], [70.0, 42.0]]), Z_MAIN, 0.0, [true, false], 2.0, 16)
		body(P, p, fall.call([[70.0, 42.0], [86.0, 42.0]]), Z_IRON, 0.0, [false, false], 2.0, 16)
		P.tone(EmpireKit.LAMP_BLUE)
		P.d("cyl", [p - Vector3(0, 74.0, 0), p - Vector3(0, 78.0, 0), 43.0, 43.0, Z_LAMP, 16, false])
		body(P, p, fall.call([[86.0, 44.0], [96.0, 45.0], [112.0, 36.0], [124.0, 20.0], [130.0, 7.0]]), Z_STEEL, 0.0, [true, true], 2.0, 16)
		P.d("cyl", [p - Vector3(0, 130.0, 0), p - Vector3(0, 250.0, 0), 5.0, 0.8, Z_IRON, 5, false])
		P.lamp("red", p - Vector3(0, 253.0, 0), 5.0)


# --- The terraces ----------------------------------------------------------------------------------------------------

## A terrace (half `hx` x `hz` round `c`, from its y to `h` over it): its walls behind colonnades (`sides`: outward
## normals), a stone deck with a gold lip and a parapet.
static func terrace(P, c: Vector3, hx: float, hz: float, h: float, sides: Array, step: float) -> void:
	P.box(Vector3(hx * 2.0, h, hz * 2.0), c + Vector3(0, h * 0.5, 0), "hull")
	P.dbox(Vector3(hx * 2.0 + 10.0, h * 0.06, hz * 2.0 + 10.0), c + Vector3(0, h * 0.95, 0), Z_GOLD)
	P.dbox(Vector3(hx * 2.0 + 16.0, h * 0.1, hz * 2.0 + 16.0), c + Vector3(0, h * 1.01, 0), Z_MAIN)
	for n: Vector3 in sides:
		var t := Vector3.UP.cross(n)
		var u := (hx if absf(n.x) < 0.5 else hz) - h * 0.3
		var out := (hz if absf(n.x) < 0.5 else hx) + h * 0.3
		var ch := h * 0.74
		var m := c + n * out
		colonnade(P, m - t * u, m + t * u, ch, step, n, h * 0.28)
		P.dbox(Vector3(u * 2.0 + h * 0.5, h * 0.1, h * 0.55), m - n * h * 0.05 + Vector3(0, h * 0.02, 0), Z_MAIN, atan2(n.x, n.z))


## A house of the palace (half `w` x `dp`, `h` tall, on `foot`, its front facing `n`): a lower storey with its portico, an
## upper one set back with a loggia, a cornice, corner piers, windows on every wall; horns; a garden, dome or spire on it.
static func house(P, foot: Vector3, w: float, dp: float, h: float, n: Vector3, kind: int) -> void:
	var t := Vector3.UP.cross(n)
	var yaw := atan2(n.x, n.z)
	var h1 := h * 0.56
	var h2 := h - h1
	var body := func(half_t: float, half_n: float, off: float, y: float, hh: float) -> void:
		var m := foot + n * off + Vector3(0, y + hh * 0.5, 0)
		P.box(Vector3(half_t * 2.0, hh, half_n * 2.0), m, "hull", yaw)
		P.dbox(Vector3(half_t * 2.0 + 3.0, hh * 0.07, half_n * 2.0 + 3.0), m + Vector3(0, hh * 0.36, 0), Z_RED, yaw)
		P.dbox(Vector3(half_t * 2.0 + 6.0, hh * 0.06, half_n * 2.0 + 6.0), m + Vector3(0, hh * 0.45, 0), Z_GOLD, yaw)
		P.dbox(Vector3(half_t * 2.0 + 8.0, hh * 0.1, half_n * 2.0 + 8.0), m + Vector3(0, hh * 0.52, 0), Z_MAIN, yaw)
		for s: float in [-1.0, 1.0]:   # (the side walls' and the back's windows)
			windows(P, m + t * s * (half_t + 0.6) + Vector3(0, hh * 0.02, 0), n * half_n * 0.8, Vector3(0, -hh * 0.2, 0), t * s, WARM)
		windows(P, m - n * (half_n + 0.6) + Vector3(0, hh * 0.02, 0), t * half_t * 0.8, Vector3(0, -hh * 0.2, 0), -n, WARM)
	body.call(w, dp, 0.0, 0.0, h1)
	body.call(w * 0.74, dp * 0.66, -dp * 0.26, h1 * 1.02, h2)
	var ch := h1 * 0.7
	var f := foot + n * (dp + ch * 0.3)
	colonnade(P, f - t * w * 0.92, f + t * w * 0.92, ch, ch * 0.62, n, ch * 0.28)
	P.dbox(Vector3(w * 2.0, h1 * 0.06, ch * 0.9), f - n * ch * 0.1 + Vector3(0, h1 * 0.03, 0), Z_MAIN, yaw)
	var ch2 := h2 * 0.66
	var f2 := foot + n * (dp * 0.4 + ch2 * 0.3) + Vector3(0, h1 * 1.05, 0)
	colonnade(P, f2 - t * w * 0.66, f2 + t * w * 0.66, ch2, ch2 * 0.62, n, ch2 * 0.28)
	for s: float in [-1.0, 1.0]:   # (olives on the lower roof)
		tree(P, foot + n * dp * 0.75 + t * s * w * 0.82 + Vector3(0, h1 * 1.04, 0), h * 0.3, true)
	var top := foot - n * dp * 0.26 + Vector3(0, h1 + h2 * 1.08, 0)
	P.horns(top + n * dp * 0.6, n, minf(w * 0.5, h * 0.42))
	if kind == 0:
		for k: Array in [[0.5, 0.46, 0.0, 0.12, Z_MAIN], [0.52, 0.52, 0.12, 0.15, Z_GOLD], [0.47, 0.4, 0.15, 0.3, Z_TEAL], [0.4, 0.25, 0.3, 0.42, Z_TEAL], [0.25, 0.04, 0.42, 0.49, Z_TEAL]]:
			var r := minf(w, dp)
			P.d("cyl", [top + Vector3(0, r * float(k[2]), 0), top + Vector3(0, r * float(k[3]), 0), r * float(k[0]), r * float(k[1]), k[4], 14, false])
		P.d("cyl", [top + Vector3(0, minf(w, dp) * 0.48, 0), top + Vector3(0, minf(w, dp) * 0.8, 0), 2.0, 0.3, Z_GOLD, 5, false])
	elif kind == 1:
		spire(P, top - n * dp * 0.3, h * 2.0)
	else:
		P.dbox(Vector3(w * 1.2, 2.5, dp * 0.9), top + Vector3(0, 1.0, 0), Z_LEAVES, yaw)
		for q in 4:
			tree(P, top + t * w * (q - 1.5) * 0.32 - n * dp * 0.2, h * 0.42, q % 2 == 0)


## A grand stair from `foot` up `h`, `w` wide, coming down towards `n`: its flight (steps as broad as they show), its
## cheeks, lamps on them.
static func stair(P, foot: Vector3, n: Vector3, w: float, h: float) -> void:
	var yaw := atan2(n.x, n.z)
	var t := Vector3.UP.cross(n)
	var steps := 10
	var run := h * 1.5
	for k in steps:
		var hh := h * (k + 1) / steps
		P.dbox(Vector3(w, hh, run / steps), foot + n * (run * (1.0 - (k + 0.5) / steps)) + Vector3(0, hh * 0.5, 0), Z_MAIN, yaw)
	for s: float in [-1.0, 1.0]:
		for q in 3:
			var hh := h * (q + 1) / 3.0 + 6.0
			P.dbox(Vector3(10.0, hh, run / 3.0), foot + t * s * (w * 0.5 + 5.0) + n * (run * (1.0 - (q + 0.5) / 3.0)) + Vector3(0, hh * 0.5, 0), Z_MAIN, yaw)
			P.dbox(Vector3(12.0, 2.0, run / 3.0 + 2.0), foot + t * s * (w * 0.5 + 5.0) + n * (run * (1.0 - (q + 0.5) / 3.0)) + Vector3(0, hh, 0), Z_GOLD, yaw)
			P.lamp("own", foot + t * s * (w * 0.5 + 5.0) + n * (run * (1.0 - (q + 0.5) / 3.0)) + Vector3(0, hh + 4.0, 0), 4.0)


# --- The hall ----------------------------------------------------------------------------------------------------------

## The hall's inside over its galleries (half `hw` x `hd`, its floor `fl`, ceiling `top`): ribs up the side walls and over
## the ceiling, red half columns on them, banners, walls of windows and two more storeys of colonnades between; the great
## ring of light in the ceiling's middle; the back wall a palace front in three storeys.
static func hall(P, hw: float, hd: float, fl: float, top: float) -> void:
	var y0 := fl + 148.0           # (over the bays' two galleries)
	var ribs := 12
	var bw := hd * 2.0 / ribs
	for k in ribs + 1:
		var z := clampf(-hd + k * bw, -hd + 12.0, hd - 12.0)
		for s: float in [-1.0, 1.0]:
			var x := s * hw
			P.dbox(Vector3(20.0, top - y0, 22.0), Vector3(x - s * 10.0, (top + y0) * 0.5, z), Z_MAIN)
			P.d("cyl", [Vector3(x - s * 22.0, y0 + 14.0, z), Vector3(x - s * 22.0, y0 + 250.0, z), 9.0, 13.0, Z_RED, 8, false])
			P.dbox(Vector3(32.0, 16.0, 34.0), Vector3(x - s * 20.0, y0 + 258.0, z), Z_IRON)
			P.dbox(Vector3(34.0, 4.0, 36.0), Vector3(x - s * 20.0, y0 + 268.0, z), Z_GOLD)
			P.dbox(Vector3(34.0, 14.0, 32.0), Vector3(x - s * 17.0, y0 + 7.0, z), Z_IRON)
			hexa(P, [Vector3(x, y0 + 270.0, z - 9.0), Vector3(x - s * 34.0, y0 + 270.0, z - 9.0), Vector3(x - s * 34.0, y0 + 270.0, z + 9.0), Vector3(x, y0 + 270.0, z + 9.0)],
				[Vector3(x, top, z - 9.0), Vector3(x - s * 190.0, top, z - 9.0), Vector3(x - s * 190.0, top, z + 9.0), Vector3(x, top, z + 9.0)], Z_IRON, false)
		P.dbox(Vector3(hw * 2.0, 26.0, 16.0), Vector3(0, top - 13.0, z), Z_IRON)
		P.dbox(Vector3(hw * 2.0, 3.0, 20.0), Vector3(0, top - 27.0, z), Z_GOLD)
	P.tone(EmpireKit.LAMP_OWN)
	for k in ribs:
		var z := -hd + (k + 0.5) * bw
		for s: float in [-1.0, 1.0]:
			var n := Vector3(-s, 0, 0)
			var x := s * hw
			for q in 2:   # (two more storeys: a balcony, its columns, windows behind them)
				var y := y0 + 6.0 + q * 92.0
				P.dbox(Vector3(26.0, 9.0, bw - 24.0), Vector3(x - s * 13.0, y, z), Z_MAIN)
				P.dbox(Vector3(27.0, 2.0, bw - 24.0), Vector3(x - s * 13.0, y + 4.5, z), Z_GOLD)
				windows(P, Vector3(x - s * 0.8, y + 44.0, z), Vector3(0, 0, bw * 0.5 - 10.0), Vector3(0, -34.0, 0), n, WARM)
				for j in 7:
					post(P, Vector3(x - s * 20.0, y + 4.5, z + (j - 3) * bw * 0.125), 66.0, 0.07)
				P.dbox(Vector3(24.0, 9.0, bw - 24.0), Vector3(x - s * 13.0, y + 75.0, z), Z_RED)
			P.d("panel", [Vector3(x - s * 1.2, y0 + 226.0, z), Vector3(0, 0, bw * 0.5 - 12.0), Vector3(0, -19.0, 0), Z_FRIEZE, n, 5.0 / 40.0])
			P.dbox(Vector3(4.0, 4.0, bw - 24.0), Vector3(x - s * 2.0, y0 + 248.0, z), Z_GOLD)
			windows(P, Vector3(x - s * 0.8, y0 + 300.0, z), Vector3(0, 0, bw * 0.5 - 14.0), Vector3(0, -40.0, 0), n, TALL)
		# (the ceiling's coffers: girders along it, a dark duct down every second one)
		for q in 6:
			var x := (q - 2.5) * hw * 0.3
			P.dbox(Vector3(12.0, 18.0, bw - 20.0), Vector3(x, top - 9.0, z), Z_STEEL)
	# (the great ring of light)
	for r: Array in [[260.0, 236.0, Z_GOLD, 34.0], [234.0, 214.0, Z_IRON, 30.0]]:
		P.d("cyl", [Vector3(0, top, 0), Vector3(0, top - float(r[3]), 0), r[0], r[1], r[2], 40, true])
	P.tone(EmpireKit.LAMP_OWN)
	P.d("cyl", [Vector3(0, top - 30.0, 0), Vector3(0, top - 38.0, 0), 200.0, 190.0, Z_LAMP, 40, true])
	P.d("cyl", [Vector3(0, top - 30.0, 0), Vector3(0, top - 41.0, 0), 160.0, 150.0, Z_IRON, 40, true])
	P.d("cyl", [Vector3(0, top - 30.0, 0), Vector3(0, top - 44.0, 0), 70.0, 64.0, Z_LAMP, 24, true])
	# The back wall: storeys of columns either side of the roundel, banners between them.
	for s: float in [-1.0, 1.0]:
		for q in 3:
			var y := fl + 200.0 + q * 100.0
			var a := Vector3(s * 330.0, y, hd - 24.0)
			var b := Vector3(s * (hw - 60.0), y, hd - 24.0)
			P.dbox(Vector3(absf(b.x - a.x) + 40.0, 10.0, 34.0), (a + b) * 0.5 + Vector3(0, -5.0, 8.0), Z_MAIN)
			colonnade(P, a, b, 70.0, 44.0, Vector3(0, 0, -1), 22.0)
		for x: float in [248.0, 296.0]:
			P.d("panel", [Vector3(s * x, fl + 380.0, hd - 6.0), Vector3(18.0, 0, 0), Vector3(0, -95.0, 0), Z_BANNER, Vector3(0, 0, -1)])
		windows(P, Vector3(s * 700.0, fl + 100.0, hd - 0.8), Vector3(420.0, 0, 0), Vector3(0, -70.0, 0), Vector3(0, 0, -1), WARM)
