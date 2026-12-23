extends RefCounted
## The stations' curved forms (since 2026-12-23, the user: not boxy, not all straight lines and flat faces): how a station's
## laid-out pieces (CosmosStation.Part: boxes and drums - still what's solid, what Morpheas's properties shape) are DRAWN.
## A piece's meta "soft" says its form; `draw` turns them into smooth bodies (ShipKit.loft - with its Edit-mode cage, few
## points, curved edges). Static, plain numbers: it runs on the station's bake worker. The forms:
##   {"run": id, "sq", "round", "swell", "seam": zone}  boxes end to end: ONE body through them all (a ring, a horn, an arm) -
##       its section `sq` square, each box's own colour; ends rounded in; a gap between two of them breaks it
##   {"vase": id, "belly", "waist": zone}  drums stacked: one turned body, rims rounded, sides swelling, necks between
##   {"dome": id}  drums stacked as a dome's steps: the dome
##   {"band": id}  a lit or gold band: laid on the turned body `id`
##   {"on": id}  a strip (windows, a frieze - a drawn op's too): laid on the run `id`'s flank, bent with it
##   {"drum": belly}  a drum on its own, its rims rounded
##   {"beam": flare, "sq"}  a box along its x, its ends flaring into what they meet
##   {"oval": sq, "vault": true, "belly"}  a box as a rounded plan, straight up - or a vault over it (a roof)
##   {"keel": true}  a box as a hull's underside: full at its top, drawn in below
##   {"pill": sq, "belly", "ends"}  a pod: a box swelling, its ends rounded
##   {"horn": how far its tip bends (x its length), "to": which way}  a cone that curves
##   {"ball": true}  a ball

const SEG := 14                # points round a run
const TURN := 32               # round a turned body


## Draws `data` ([kind, size, transform, zone, segments, part, phase, soft]...) and `ops` ([call, args, part, (soft)]...):
## `mesher_of`.call(part) the mesher each goes in, `plain`.call(mesher, piece) draws a piece with no form.
static func draw(mesher_of: Callable, plain: Callable, data: Array, ops: Array) -> void:
	var runs := {}
	var vases := {}
	for d: Array in data:
		var s: Dictionary = d[7]
		if s.has("run"):
			_push(runs, s["run"], d)
		elif s.has("vase"):
			_push(vases, s["vase"], d)
		elif s.has("dome"):
			_push(vases, s["dome"], d)
	for id in runs:
		runs[id] = run_of(runs[id])
	for id in vases:
		vases[id] = [vase_of(vases[id]), vases[id][0]]
	var done := {}
	for d: Array in data:
		var s: Dictionary = d[7]
		var m: EmpireKit.Mesher = mesher_of.call(str(d[5]))
		if s.is_empty():
			plain.call(m, d)
		elif s.has("run"):
			if not done.has(s["run"]):
				done[s["run"]] = true
				for c: Dictionary in runs[s["run"]]:
					ShipKit.loft(m, c["keys"], c["zones"], [not c["closed"], not c["closed"]], int(s.get("seg", SEG)))
		elif s.has("vase") or s.has("dome"):
			var id: Variant = s["vase"] if s.has("vase") else s["dome"]
			if not done.has(id):
				done[id] = true
				turned(m, vases[id][0], int(d[4]))
		elif s.has("band"):
			band(m, d, vases.get(s["band"], []))
		elif s.has("on") and runs.has(s["on"]):
			var xf: Transform3D = d[2]
			var sz: Vector3 = d[1]
			strip(m, runs[s["on"]], xf.origin, xf.basis.x * sz.x * 0.5, xf.basis.y * sz.y * 0.5, int(d[3]), 0.0, float(s.get("lift", 1.2)), int(s.get("steps", 0)))
		elif s.has("drum"):
			turned(m, vase_of([d]), int(d[4]))
		elif s.has("beam"):
			beam(m, d, s)
		elif s.has("oval"):
			oval(m, d, s)
		elif s.has("keel"):
			keel(m, d)
		elif s.has("pill"):
			pill(m, d, s)
		elif s.has("horn"):
			horn(m, d, s)
		elif s.has("fin"):
			fin(m, d, s)
		elif s.has("ball"):
			ball(m, d)
		else:
			plain.call(m, d)
	for op: Array in ops:
		var m: EmpireKit.Mesher = mesher_of.call(str(op[2]) if op.size() > 2 else "hub")
		var s: Dictionary = op[3] if op.size() > 3 else {}
		var a: Array = op[1]
		if s.has("on") and runs.has(s["on"]) and str(op[0]) == "panel":
			strip(m, runs[s["on"]], a[0], a[1], a[2], int(a[3]), float(a[5]) if a.size() > 5 else 0.0, float(s.get("lift", 1.2)), int(s.get("steps", 2)), true)
		elif s.has("dish") and str(op[0]) == "disc" and not m.has_method("ec_loft"):
			dish(m, a, float(s["dish"]))
		else:
			m.callv(op[0], a)


static func _push(by: Dictionary, id: Variant, d: Array) -> void:
	if not by.has(id):
		by[id] = []
	(by[id] as Array).append(d)


# --- Runs -------------------------------------------------------------------------------------------

## The bodies through a run's boxes (one a stretch with no gap): [{"keys": ShipKit.loft's, "zones", "closed"}...].
static func run_of(ds: Array) -> Array:
	var s: Dictionary = ds[0][7]
	var c: Array = []      # (each box's middle, half its length along, its half width and height)
	for d: Array in ds:
		var xf: Transform3D = d[2]
		var h: Vector3 = (d[1] as Vector3) * 0.5
		c.append([xf.origin, xf.basis.x * h.x, xf.basis.z * h.z, xf.basis.y * h.y, int(d[3])])
	var n := c.size()
	for i in n:   # (each one's way along: towards the next)
		var to: Vector3 = (c[i + 1][0] as Vector3) - c[i][0] if i < n - 1 else ((c[i][0] as Vector3) - c[i - 1][0] if i > 0 else c[i][1])
		if to.dot(c[i][1]) < 0.0:
			c[i][1] = -(c[i][1] as Vector3)
		if (c[i][2] as Vector3).dot(c[maxi(i - 1, 0)][2]) < 0.0:   # (its section never turned over between two)
			c[i][2] = -(c[i][2] as Vector3)
	var joined := func(i: int, j: int) -> bool:
		return ((c[i][0] as Vector3) + c[i][1]).distance_to((c[j][0] as Vector3) - c[j][1]) < 0.3 * minf((c[i][1] as Vector3).length(), (c[j][1] as Vector3).length()) + 0.35 * maxf((c[i][2] as Vector3).length(), (c[i][3] as Vector3).length())
	var out: Array = []
	var from := 0
	var ring: bool = n > 5 and joined.call(n - 1, 0)
	for i in n:   # (a broken ring starts after its first gap)
		if ring and not joined.call(i, (i + 1) % n):
			ring = false
			var turned_c := c.slice(i + 1) + c.slice(0, i + 1)
			c.clear()
			c.append_array(turned_c)
			break
	for i in n:
		if i == n - 1 or not joined.call(i, i + 1):
			out.append(_body(c.slice(from, i + 1), s, ring and from == 0 and i == n - 1))
			from = i + 1
	return out


static func _body(c: Array, s: Dictionary, closed: bool) -> Dictionary:
	var sq := float(s.get("sq", 3.2))
	var sw := float(s.get("swell", 0.0))
	var seam := int(s.get("seam", -1))
	var rnd := float(s.get("round", 0.5))
	var n := c.size()
	# (each box's keys: where along it (-0.5 .. 0.5), how big there, its colour from there on)
	var at: Array = [[-0.5, 1.0 - sw, true], [0.0, 1.0, true]]
	if seam >= 0:
		at = [[-0.5, 0.955 - sw, false], [-0.44, 1.0 - sw * 0.5, true], [0.0, 1.0, true], [0.44, 1.0 - sw * 0.5, false]]
	elif sw > 0.0:
		at = [[-0.5, 1.0 - sw, true], [-0.25, 1.0 - sw * 0.35, true], [0.0, 1.0, true], [0.25, 1.0 - sw * 0.35, true]]
	var keys: Array = []
	var zones: Array = []
	var get_c := func(i: int) -> Array: return c[posmod(i, n)] if closed else c[clampi(i, 0, n - 1)]
	var key := func(i: int, f: float, k: float) -> Array:
		var p: Vector3
		var me: Array = c[i]
		var o: Array = me
		var w := 0.0
		if (f < 0.0 and (closed or i > 0)) or (f > 0.0 and (closed or i < n - 1)):
			var j := i if f > 0.0 else i - 1
			var t := f if f > 0.0 else 1.0 + f
			var a: Array = get_c.call(j - 1)
			var b: Array = get_c.call(j)
			var e: Array = get_c.call(j + 1)
			var g: Array = get_c.call(j + 2)
			var pa: Vector3 = a[0] if closed or j > 0 else (b[0] as Vector3) * 2.0 - e[0]
			var pg: Vector3 = g[0] if closed or j + 2 < n else (e[0] as Vector3) * 2.0 - b[0]
			p = (b[0] as Vector3).cubic_interpolate(e[0], pa, pg, t)
			o = e if f > 0.0 else b
			w = absf(f)
		else:
			p = (me[0] as Vector3) + (me[1] as Vector3) * f * 2.0
		return [p, (me[2] as Vector3).lerp(o[2], w) * k, (me[3] as Vector3).lerp(o[3], w) * k, sq]
	for i in n:
		for q: Array in at:
			if i == 0 and not closed and float(q[0]) == -0.5 and rnd > 0.0:   # (its end rounded in)
				keys.append(key.call(0, -0.5, 1.0 - rnd))
				zones.append(int(c[0][4]))
				keys.append(key.call(0, -0.46, 1.0 - rnd * 0.3))
				zones.append(int(c[0][4]))
				keys.append(key.call(0, -0.38, 1.0 - sw * 0.5))
				zones.append(int(c[0][4]))
				continue
			if not closed and seam >= 0 and ((i == 0 and float(q[0]) == -0.44) or (i == n - 1 and float(q[0]) == 0.44)):
				continue
			keys.append(key.call(i, q[0], q[1]))
			zones.append(int(c[i][4]) if q[2] else seam)
	if closed:
		keys.append(keys[0])
	elif rnd > 0.0:
		keys.append(key.call(n - 1, 0.38, 1.0 - sw * 0.5))
		zones.append(int(c[n - 1][4]))
		keys.append(key.call(n - 1, 0.46, 1.0 - rnd * 0.3))
		zones.append(int(c[n - 1][4]))
		keys.append(key.call(n - 1, 0.5, 1.0 - rnd))
	else:
		keys.append(key.call(n - 1, 0.5, 1.0 - sw))
	return {"keys": keys, "zones": zones, "closed": closed}


## A strip (its middle, half its length along, half its height) laid on a run's flank, `lift` m off it, bent with it.
static func strip(m: EmpireKit.Mesher, run: Array, mid: Vector3, right: Vector3, down: Vector3, zone: int, g := 0.0, lift := 1.2, steps := 0, share := false) -> void:
	var best := INF
	var keys: Array = []
	var closed := false
	var at := 0.0
	for c: Dictionary in run:
		var ks: Array = c["keys"]
		for i in ks.size() - 1:
			var a: Vector3 = ks[i][0]
			var b: Vector3 = ks[i + 1][0]
			var t := clampf((mid - a).dot(b - a) / maxf((b - a).length_squared(), 1e-6), 0.0, 1.0)
			var dd := a.lerp(b, t).distance_squared_to(mid)
			if dd < best:
				best = dd
				keys = ks
				closed = c["closed"]
				at = i + t
	if keys.is_empty():
		return
	var k0 := _key_at(keys, at)
	var side := signf((mid - (k0[0] as Vector3)).dot(k0[1]))
	var hu := maxf((k0[2] as Vector3).length(), 1e-4)
	var up: Vector3 = (k0[2] as Vector3) / hu
	var v0 := (mid - (k0[0] as Vector3)).dot(up) / hu
	var dv := (down.dot(up)) / hu
	var len := right.length()
	var tan: Vector3 = ((keys[mini(int(at) + 1, keys.size() - 1)][0] as Vector3) - keys[maxi(int(at), 0) if int(at) < keys.size() - 1 else int(at) - 1][0]).normalized()
	var way := signf(tan.dot(right)) if tan.dot(right) != 0.0 else 1.0
	var n := steps if steps > 0 else 2
	var nv := 1 if absf(dv) < 0.2 else 3
	var grid: Array = []
	for i in n + 1:
		var f := -1.0 + 2.0 * i / n
		var k := _key_at(keys, _walk(keys, at, f * len * way, closed))
		var r: Vector3 = k[1]
		var col: Array = []
		for j in nv + 1:
			var v := clampf(v0 + dv * (-1.0 + 2.0 * j / nv), -0.97, 0.97)
			var sq := float(k[3])
			var x := pow(1.0 - pow(absf(v), sq), 1.0 / sq)
			var nrm := (r.normalized() * side * pow(x, sq - 1.0) / maxf(r.length(), 1e-4) + (k[2] as Vector3).normalized() * signf(v) * pow(absf(v), sq - 1.0) / maxf((k[2] as Vector3).length(), 1e-4)).normalized()
			col.append([(k[0] as Vector3) + r * side * x + (k[2] as Vector3) * v + nrm * lift, nrm])
		grid.append(col)
	if share and nv > 1:   # (a painted one: its picture whole up and down - one row)
		for col: Array in grid:
			var e: Array = [col[0], col[nv]]
			col.clear()
			col.append_array(e)
		nv = 1
	for i in n:
		for j in nv:
			var a: Array = grid[i][j]
			var b: Array = grid[i + 1][j]
			var c: Array = grid[i + 1][j + 1]
			var d: Array = grid[i][j + 1]
			m.quad_n(a[0], b[0], c[0], d[0], a[1], b[1], c[1], d[1], zone, g / n)


static func _key_at(keys: Array, at: float) -> Array:
	var i := clampi(int(at), 0, keys.size() - 2)
	var t := clampf(at - i, 0.0, 1.0)
	return [(keys[i][0] as Vector3).lerp(keys[i + 1][0], t), (keys[i][1] as Vector3).lerp(keys[i + 1][1], t), (keys[i][2] as Vector3).lerp(keys[i + 1][2], t), lerpf(keys[i][3], keys[i + 1][3], t)]


## `by` m along the keys from `at` (a key and a share of the way to the next).
static func _walk(keys: Array, at: float, by: float, closed: bool) -> float:
	var last := keys.size() - 1
	var way := 1 if by >= 0.0 else -1
	var left := absf(by)
	var x := at
	for _k in last * 2:
		var i := clampi(int(floor(x)) if way > 0 else int(ceil(x)) - 1, 0, last - 1)
		var l := (keys[i][0] as Vector3).distance_to(keys[i + 1][0])
		var room := (i + 1 - x if way > 0 else x - i) * l
		if left <= room:
			return x + way * left / maxf(l, 1e-6)
		left -= room
		x = float(i + 1 if way > 0 else i)
		if (way > 0 and x >= last) or (way < 0 and x <= 0.0):
			if not closed:
				return x
			x = 0.0 if way > 0 else float(last)
	return x


# --- Turned bodies ------------------------------------------------------------------------------------

## The profile of drums stacked (or a dome's steps): ShipKit.loft's keys and their colours, its drums' own basis.
static func vase_of(ds: Array) -> Dictionary:
	var keys: Array = []
	var zones: Array = []
	var s: Dictionary = ds[0][7]
	var add := func(p: Vector3, b: Basis, r: float, z: int) -> void:
		keys.append([p, b.x * maxf(r, 0.05), b.z * maxf(r, 0.05), 2.0])
		zones.append(z)
	var l: Array = []
	for d: Array in ds:
		var xf: Transform3D = d[2]
		var sz: Vector3 = d[1]
		var up := xf.basis.y * sz.y * 0.5
		var lo := xf.origin - up
		var hi := xf.origin + up
		var rl := sz.z
		var rh := sz.x
		if up.y < 0.0:
			lo = xf.origin + up
			hi = xf.origin - up
			rl = sz.x
			rh = sz.z
		l.append([lo, hi, rl, rh, int(d[3]), Basis.from_euler(Vector3(0, float(d[6]), 0)) if up.normalized().dot(Vector3.UP) > 0.999 else _round_on(up.normalized()), d[7]])
	l.sort_custom(func(a, b): return ((a[0] as Vector3) + a[1]).y < ((b[0] as Vector3) + b[1]).y)
	if s.has("dome"):
		for i in l.size():
			add.call(l[i][0], l[i][5], l[i][2], l[i][4])
		add.call(l[-1][1], l[-1][5], l[-1][3], l[-1][4])
		return {"keys": keys, "zones": zones}
	for i in l.size():
		var e: Array = l[i]
		var lo: Vector3 = e[0]
		var hi: Vector3 = e[1]
		var h := lo.distance_to(hi)
		var belly := float((e[6] as Dictionary).get("belly", (e[6] as Dictionary).get("drum", 0.05)))
		var lip := minf(h * 0.32, maxf(e[2], e[3]) * 0.09)
		var b: Basis = e[5]
		var z: int = e[4]
		add.call(lo, b, float(e[2]) - lip, z)
		add.call(lo.lerp(hi, lip * 0.3 / h), b, float(e[2]) - lip * 0.3, z)
		add.call(lo.lerp(hi, lip / h), b, e[2], z)
		if h > 30.0 or belly > 0.1:
			add.call(lo.lerp(hi, 0.3), b, lerpf(e[2], e[3], 0.3) * (1.0 + belly * 0.8), z)
			add.call(lo.lerp(hi, 0.7), b, lerpf(e[2], e[3], 0.7) * (1.0 + belly * 0.8), z)
		add.call(lo.lerp(hi, 1.0 - lip / h), b, e[3], z)
		add.call(lo.lerp(hi, 1.0 - lip * 0.3 / h), b, float(e[3]) - lip * 0.3, z)
		add.call(hi, b, float(e[3]) - lip, z)
		if i < l.size() - 1:
			var nx: Array = l[i + 1]
			var gap := (nx[0] as Vector3).y - hi.y
			if gap > 3.0:   # (a neck between: drawn in, a curve)
				zones[-1] = int((e[6] as Dictionary).get("waist", EmpireKit.IRON))
				var ra := float(e[3]) - lip
				var rb := float(nx[2]) * 0.92
				for t: float in [0.2, 0.5, 0.8]:
					add.call(hi.lerp(nx[0], t), b, lerpf(ra, rb, t) * (1.0 - 0.24 * sin(PI * t)), int(zones[-1]))
	return {"keys": keys, "zones": zones}


static func _round_on(up: Vector3) -> Basis:
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, up, x.cross(up))


## A turned body drawn: smooth - or, a few-sided drum's (`sides` under 12), faceted round and curved up.
static func turned(m: EmpireKit.Mesher, v: Dictionary, sides: int) -> void:
	var keys: Array = v["keys"]
	var zones: Array = v["zones"]
	if sides >= 12:
		var zs := zones.slice(0, keys.size() - 1)
		ShipKit.loft(m, keys, zs, [true, true], clampi(sides, 16, TURN + 8))
		return
	var last := keys.size() - 1
	for i in last:
		if (keys[i][0] as Vector3).distance_to(keys[i + 1][0]) > 0.01:
			m.cyl(keys[i][0], keys[i + 1][0], (keys[i][1] as Vector3).length(), (keys[i + 1][1] as Vector3).length(), int(zones[i]), sides, i == 0 or i == last - 1, 0.0)


## A band laid on the turned body `v` ([profile, its drum]) at its height: standing a hair out of it, round.
static func band(m: EmpireKit.Mesher, d: Array, v: Array) -> void:
	var xf: Transform3D = d[2]
	var sz: Vector3 = d[1]
	var r := maxf(sz.x, sz.z)
	if not v.is_empty():
		var ks: Array = v[0]["keys"]
		for i in ks.size() - 1:
			var a: Vector3 = ks[i][0]
			var b: Vector3 = ks[i + 1][0]
			var y := xf.origin.y
			if y >= minf(a.y, b.y) and y <= maxf(a.y, b.y) and absf(b.y - a.y) > 0.01:
				r = lerpf((ks[i][1] as Vector3).length(), (ks[i + 1][1] as Vector3).length(), (y - a.y) / (b.y - a.y))
	var bs := _round_on(xf.basis.y.normalized()) if absf(xf.basis.y.normalized().y) < 0.999 else Basis.IDENTITY
	var keys: Array = []
	for q: Array in [[-1.0, 0.985], [-0.6, 1.008], [0.6, 1.008], [1.0, 0.985]]:
		keys.append([xf * Vector3(0, float(q[0]) * sz.y * 0.5, 0), bs.x * r * q[1], bs.z * r * q[1], 2.0])
	ShipKit.loft(m, keys, int(d[3]), [false, false], clampi(int(d[4]), 16, TURN + 8))


## A disc (EmpireKit.Mesher.disc's arguments) domed by `h` m: a shield's face.
static func dish(m: EmpireKit.Mesher, a: Array, h: float) -> void:
	var mid: Vector3 = a[0]
	var nrm: Vector3 = (a[1] as Vector3).normalized()
	var r := float(a[3])
	var right := (a[2] as Vector3).cross(nrm).normalized()
	var up := nrm.cross(right).normalized()
	var seg := int(a[5]) if a.size() > 5 else 32
	var fr := [0.0, 0.4, 0.75, 1.0]
	var P := func(f: float, t: float) -> Array:
		var dir := right * cos(t) + up * sin(t)
		return [mid + dir * r * f + nrm * h * (1.0 - f * f), (nrm + dir * 2.0 * h * f / r).normalized(), Vector2(0.5 + 0.5 * f * cos(t), 0.5 - 0.5 * f * sin(t))]
	for i in seg:
		var t0 := TAU * i / seg
		var t1 := TAU * (i + 1) / seg
		for k in 3:
			var q := [P.call(fr[k], t0), P.call(fr[k], t1), P.call(fr[k + 1], t1), P.call(fr[k + 1], t0)]
			m.tri_n(q[0][0], q[2][0], q[3][0], q[0][1], q[2][1], q[3][1], int(a[4]), [q[0][2], q[2][2], q[3][2]])
			if k > 0:
				m.tri_n(q[0][0], q[1][0], q[2][0], q[0][1], q[1][1], q[2][1], int(a[4]), [q[0][2], q[1][2], q[2][2]])


# --- Single pieces ------------------------------------------------------------------------------------

static func beam(m: EmpireKit.Mesher, d: Array, s: Dictionary) -> void:
	var xf: Transform3D = d[2]
	var h: Vector3 = (d[1] as Vector3) * 0.5
	var fl := float(s["beam"])
	var sag := float(s.get("sag", 0.0))
	var keys: Array = []
	for q: Array in [[-1.0, 1.0], [-0.93, 0.62], [-0.82, 0.28], [-0.62, 0.05], [0.0, 0.0], [0.62, 0.05], [0.82, 0.28], [0.93, 0.62], [1.0, 1.0]]:
		if fl == 0.0 and absf(q[0]) not in [0.0, 0.62, 1.0]:
			continue
		var k := 1.0 + fl * float(q[1])
		keys.append([xf * Vector3(float(q[0]) * h.x, -sag * (1.0 - float(q[0]) * float(q[0])), 0), xf.basis.z * h.z * k, xf.basis.y * h.y * k, float(s.get("sq", 3.4))])
	ShipKit.loft(m, keys, int(d[3]), [true, true], int(s.get("seg", 12)))


static func oval(m: EmpireKit.Mesher, d: Array, s: Dictionary) -> void:
	var xf: Transform3D = d[2]
	var h: Vector3 = (d[1] as Vector3) * 0.5
	var sq := float(s["oval"])
	var keys: Array = []
	var prof: Array = [[-1.0, 1.0], [-0.55, 1.0], [-0.1, 0.94], [0.3, 0.82], [0.65, 0.62], [0.88, 0.37], [1.0, 0.08]]
	if not s.get("vault", false):
		var lip := minf(h.y * 0.5, 4.0)
		var b := 1.0 + float(s.get("belly", 0.0))
		prof = [[-1.0, 1.0 - lip / minf(h.x, h.z)], [-1.0 + lip / h.y, 1.0], [0.0, b], [1.0 - lip / h.y, 1.0], [1.0, 1.0 - lip / minf(h.x, h.z)]]
	for q: Array in prof:
		keys.append([xf * Vector3(0, float(q[0]) * h.y, 0), xf.basis.x * h.x * float(q[1]), xf.basis.z * h.z * float(q[1]), sq])
	ShipKit.loft(m, keys, int(d[3]), [true, true], int(s.get("seg", 24)))


static func keel(m: EmpireKit.Mesher, d: Array) -> void:
	var xf: Transform3D = d[2]
	var h: Vector3 = (d[1] as Vector3) * 0.5
	var keys: Array = []
	for q: Array in [[1.0, 1.0], [0.6, 0.985], [0.1, 0.93], [-0.4, 0.8], [-0.8, 0.58], [-1.0, 0.34]]:
		keys.append([xf * Vector3(0, float(q[0]) * h.y, 0), xf.basis.x * h.x * float(q[1]), xf.basis.z * h.z * float(q[1]), lerpf(6.0, 3.0, (1.0 - float(q[0])) * 0.5)])
	ShipKit.loft(m, keys, int(d[3]), [true, true], 20)


static func pill(m: EmpireKit.Mesher, d: Array, s: Dictionary) -> void:
	var xf: Transform3D = d[2]
	var sz: Vector3 = d[1]
	var b := xf.basis
	if int(d[0]) == 1:   # (a drum)
		sz = Vector3(sz.x * 2.0, sz.y, sz.z * 2.0)
	var ax := sz.max_axis_index()
	if ax == 0:
		sz = Vector3(sz.z, sz.y, sz.x)
		b = Basis(b.z, b.y, b.x)
	elif ax == 1:
		sz = Vector3(sz.x, sz.z, sz.y)
		b = Basis(b.x, b.z, b.y)
	ShipKit.pillow(m, sz, xf.origin, int(d[3]), float(s["pill"]), float(s.get("belly", 0.06)), float(s.get("ends", 0.16)), int(s.get("seg", 14)), b)


static func horn(m: EmpireKit.Mesher, d: Array, s: Dictionary) -> void:
	var xf: Transform3D = d[2]
	var sz: Vector3 = d[1]
	var ax := xf.basis.y.normalized()
	var to: Vector3 = s.get("to", Vector3.UP)
	to = (to - ax * to.dot(ax)).normalized()
	var foot := xf * Vector3(0, -sz.y * 0.5, 0)
	var side := ax.cross(to).normalized()
	var keys: Array = []
	for t: float in [0.0, 0.12, 0.35, 0.6, 0.82, 1.0]:
		var p := foot + ax * sz.y * t + to * float(s["horn"]) * sz.y * t * t
		var al := (ax + to * float(s["horn"]) * 2.0 * t).normalized()
		var r := maxf(sz.z * pow(1.0 - t, 0.75), sz.x)
		keys.append([p, side * r, side.cross(al).normalized() * r, 2.0])
	ShipKit.loft(m, keys, int(d[3]), [true, true], int(s.get("seg", 8)))


## A swept blade in the box's place (thick, long, its chord along z): out from its foot, curving back by "fin" of its length
## (under 0: its foot at the box's -y end; over: at +y), its chord drawing in to "taper", its edge in "edge".
static func fin(m: EmpireKit.Mesher, d: Array, s: Dictionary) -> void:
	var xf: Transform3D = d[2]
	var h: Vector3 = (d[1] as Vector3) * 0.5
	var way := -1.0 if float(s["fin"]) > 0.0 else 1.0
	var path: Array = []
	for i in 6:
		var t := i / 5.0
		path.append([xf * Vector3(0, way * h.y * (2.0 * t - 1.0), absf(s["fin"]) * h.y * 2.0 * t * t), xf.basis.z * h.z * lerpf(1.0, float(s["taper"]), pow(t, 0.8)), (d[1] as Vector3).x * lerpf(1.0, 0.45, t)])
	ShipKit.blade(m, path, int(d[3]), int(s["edge"]))


static func ball(m: EmpireKit.Mesher, d: Array) -> void:
	var xf: Transform3D = d[2]
	var r := (d[1] as Vector3).x
	var keys: Array = []
	for k in 7:
		var a := lerpf(-0.47, 0.47, k / 6.0) * PI
		keys.append([xf.origin + Vector3(0, sin(a) * r, 0), Vector3(cos(a) * r, 0, 0), Vector3(0, 0, cos(a) * r), 2.0])
	ShipKit.loft(m, keys, int(d[3]), [true, true], 12)
