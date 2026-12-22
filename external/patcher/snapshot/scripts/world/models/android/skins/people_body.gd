extends RefCounted
## The body the empires' people share (minoan.gd and what extends it: the palace guard, the Athenian, the Spartan, the
## Mycenaean, the Ionian and the Cycladic android), sculpted from the reference sheets (external/images/
## minoan_npc_guard_idle.png - the armoured guard all round -, minoan_npc_android.png - the citizen in kilt and mantle):
## a broad warrior of ceramic plates that share their seams over a dark frame - a deep chest over a lit core, round
## shoulder caps with the empire's mark painted on them, a belt, an apron or a kilt of cloth, greaves, three-toed clawed
## feet. (2026-12-22: made anew with aut_forms.gd, the automaton's sculpting tools; before it, boxes and tubes.)
##
## How it's made: each part of the body is a form (F.Cyl / F.Ell) and its plates outlines cut out of that form
## (f.panel) - change a form and its plates follow. Marks (a skin's STYLE) are painted on the forms themselves: on(S, uv,
## h) gives the surface they take. Colours by the palette's keys (armor, armor2, red, grey, gold, glow...).
## Authored on the left; the right is its mirror (f.mx). Blender's space (Z up, facing -Y; metres). No class_name.

const F := preload("res://scripts/world/models/android/skins/aut_forms.gd")

const X := Vector3(1, 0, 0)
const Y := Vector3(0, 1, 0)
const Z := Vector3(0, 0, 1)
const KNEE_Z := 0.54
const AZ := 0.11
const HX := 0.105
const STEP := 0.045        # m: how far apart a plate's points are (a crowd wears this body: coarser than the automaton's)

var A                      # the skin
var k                      # the kit
var f                      # the sculpting tools


func _init(skin) -> void:
	A = skin
	k = skin.k
	f = F.new(k)


## A form lying along the head: a Cyl on its side - its stations run forward (s = -y), its `front` reach is up, its
## `back` reach down. secs: [s, 0, -z of its middle, half-width, half-width, up, down, n]. Chart: (degrees round it: 0
## the top, 90 its left side, 180 below; s).
class Along extends "res://scripts/world/models/android/skins/aut_forms.gd".Cyl:
	func grown(g: float):
		return Along.new(secs, grow + g)

	func at(uv: Vector2) -> Vector3:
		var p := super.at(uv)
		return Vector3(p.x, -p.z, -p.y)

	func out(uv: Vector2) -> Vector3:
		var p := super.out(uv)
		return Vector3(p.x, 0, -p.y)

	## The chart's place of a point seen from the left side: s forward, z up.
	func side(s_: float, z: float) -> Vector2:
		return s(-z, s_)

	## ... seen from above: x, s.
	func top(x: float, s_: float) -> Vector2:
		return f(x, s_)


static func along(st: Array) -> Along:
	return Along.new(st.map(func(q): return [q[0], 0.0, -float(q[1]), q[2], q[2], q[3], q[4], q[5] if q.size() > 5 else 2.5]))


## fn(suffix, sx) for each side, on bone `b` + ".L" / ".R" ("": the bone as it is).
func both(fn: Callable, b := "") -> void:
	for sx in [1.0, -1.0]:
		f.mx = sx
		if b != "":
			k.bone(b + (".L" if sx > 0 else ".R"))
		fn.call()
	f.mx = 1.0


## Form S as a surface to paint on (the skin's strokes, patches, marks) round chart point c, h proud: (u, v) -> [point,
## normal], u to the right of one looking at it, v up it - on the side being made (f.mx).
func on(S, c: Vector2, h: float) -> Callable:
	var m: Vector2 = F._metric(S, c)
	var sx: float = f.mx
	var ud := sx if S is F.Cyl else -sx
	return func(u: float, v: float) -> Array:
		var q := c + Vector2(u * ud, v) / m
		var n := F.nrm(S, q)
		var p: Vector3 = S.at(q) + n * h
		return [Vector3(p.x * sx, p.y, p.z), Vector3(n.x * sx, n.y, n.z)]


func P(name: String, S, uv: PackedVector2Array, mat := "armor", h := 0.012, o := {}):
	return f.panel(name, S, uv, {"mat": mat, "h": h, "step": STEP, "r": 0.003, "gap": 0.0018, "fil": 0.007, "sink": 0.012, "lean": true}.merged(o, true))


## A bar along a line (f.trim), its points a crowd's distance apart.
func trim(name: String, S, uv: PackedVector2Array, w: float, o := {}):
	return f.trim(name, S, uv, w, {"step": 0.034}.merged(o, true))


# ---------------------------------------------------------------- cloth

## A sheet of cloth: rows of points (each row the same count), `th` thick, away from `inside`; rim: another material on
## its last `hem` rows. Returns the part.
func cloth(name: String, rows: Array, mat, inside: Vector3, th := 0.006, loop := false, hem := 0, hem_mat = "gold", lining = null):
	var bm = k.poly()
	var nr := rows.size()
	var n: int = rows[0].size()
	var nn: Array = []
	for j in nr:
		for i in n:
			var a: Vector3 = rows[j][(i + 1) % n if loop else mini(i + 1, n - 1)] - rows[j][(i - 1 + n) % n if loop else maxi(i - 1, 0)]
			var b: Vector3 = rows[mini(j + 1, nr - 1)][i] - rows[maxi(j - 1, 0)][i]
			var q := a.cross(b).normalized()
			if q.dot((rows[j][i] as Vector3) - inside) < 0:
				q = -q
			nn.append(q)
	for s in [0.5, -0.5]:
		for j in nr:
			for i in n:
				bm.add_vert((rows[j][i] as Vector3) + (nn[j * n + i] as Vector3) * th * s)
	var N := nr * n
	var t0: Vector3 = (bm.v[1] - bm.v[0]).cross(bm.v[n + 1] - bm.v[0])
	var flip := t0.dot(nn[0]) < 0
	var add := func(q: Array, m: int) -> void:
		if flip:
			q.reverse()
		bm.add_face(PackedInt32Array(q), m)
	for j in nr - 1:
		var m := 1 if j >= nr - 1 - hem else 0
		for i in (n if loop else n - 1):
			var i2 := (i + 1) % n
			add.call([j * n + i, j * n + i2, (j + 1) * n + i2, (j + 1) * n + i], m)
			add.call([N + j * n + i, N + (j + 1) * n + i, N + (j + 1) * n + i2, N + j * n + i2], 2 if lining != null and m == 0 else m)
		if not loop:
			add.call([j * n, (j + 1) * n, N + (j + 1) * n, N + j * n], m)
			add.call([j * n + n - 1, N + j * n + n - 1, N + (j + 1) * n + n - 1, (j + 1) * n + n - 1], m)
	for i in (n if loop else n - 1):
		var i2 := (i + 1) % n
		add.call([i, N + i, N + i2, i2], 0)
		add.call([(nr - 1) * n + i, (nr - 1) * n + i2, N + (nr - 1) * n + i2, N + (nr - 1) * n + i], 1 if hem > 0 else 0)
	bm.mark_sharp_by_angle(60.0)
	return k.mesh_object(name, bm, [mat, hem_mat] + ([lining] if lining != null else []), {"smooth": true, "outline": 0.0, "recalc": false})


## A cloth surface to paint on: at(u, v) -> point, away from `inside`, h proud of it.
static func over(at: Callable, inside: Vector3, h: float) -> Callable:
	return func(u: float, v: float) -> Array:
		var p: Vector3 = at.call(u, v)
		var n: Vector3 = ((at.call(u + 0.002, v) as Vector3) - (at.call(u - 0.002, v) as Vector3)).cross((at.call(u, v + 0.002) as Vector3) - (at.call(u, v - 0.002) as Vector3)).normalized()
		if n.dot(p - inside) < 0:
			n = -n
		return [p + n * h, n]


# ---------------------------------------------------------------- the forms

func _thigh():
	if A.STYLE.get("kilt", false):       # (slim under the cloth)
		return F.Cyl.new([[1.02, HX, 0.0, 0.066, 0.06, 0.080, 0.084, 2.3], [0.95, HX, 0.0, 0.074, 0.072, 0.088, 0.088, 2.3],
			[0.86, HX, 0.0, 0.074, 0.074, 0.082, 0.084, 2.4], [0.76, HX, -0.002, 0.074, 0.072, 0.078, 0.076, 2.4],
			[0.67, HX, -0.002, 0.070, 0.066, 0.076, 0.072, 2.4], [0.58, HX, 0.0, 0.058, 0.056, 0.060, 0.062, 2.3]])
	return F.Cyl.new([[1.02, HX, 0.0, 0.088, 0.06, 0.092, 0.096, 2.4], [0.95, HX, 0.0, 0.106, 0.074, 0.106, 0.106, 2.5],
		[0.86, HX, -0.004, 0.106, 0.082, 0.108, 0.100, 2.5], [0.76, HX, -0.004, 0.090, 0.076, 0.094, 0.086, 2.5],
		[0.67, HX, -0.002, 0.072, 0.066, 0.076, 0.072, 2.4], [0.58, HX, 0.0, 0.058, 0.056, 0.060, 0.062, 2.3]])


func _shin():
	return F.Cyl.new([[0.51, HX, 0.0, 0.058, 0.056, 0.062, 0.062, 2.3], [0.455, HX, 0.0, 0.080, 0.074, 0.082, 0.086, 2.5],
		[0.39, HX, 0.0, 0.086, 0.078, 0.090, 0.098, 2.5], [0.32, HX, 0.0, 0.074, 0.068, 0.082, 0.082, 2.5],
		[0.25, HX, 0.0, 0.062, 0.058, 0.070, 0.060, 2.4], [0.19, HX, 0.0, 0.060, 0.058, 0.066, 0.058, 2.4],
		[0.13, HX, 0.0, 0.066, 0.062, 0.070, 0.064, 2.4]])


func _chest():
	return F.Cyl.new([[1.61, 0, 0.012, 0.085, 0.085, 0.066, 0.096, 2.3], [1.565, 0, 0.010, 0.150, 0.150, 0.088, 0.124, 2.4],
		[1.51, 0, 0.004, 0.192, 0.192, 0.122, 0.138, 2.5], [1.45, 0, 0.0, 0.206, 0.206, 0.144, 0.142, 2.6],
		[1.385, 0, 0.0, 0.200, 0.200, 0.144, 0.138, 2.6], [1.32, 0, 0.0, 0.178, 0.178, 0.126, 0.124, 2.5],
		[1.26, 0, 0.0, 0.150, 0.150, 0.112, 0.106, 2.4], [1.20, 0, 0.0, 0.128, 0.128, 0.102, 0.092, 2.4]])


func _waist():
	return F.Cyl.new([[1.32, 0, 0.0, 0.160, 0.160, 0.116, 0.110, 2.4], [1.25, 0, 0.0, 0.134, 0.134, 0.108, 0.094, 2.4],
		[1.18, 0, 0.0, 0.118, 0.118, 0.102, 0.084, 2.4], [1.12, 0, 0.0, 0.124, 0.124, 0.100, 0.086, 2.4],
		[1.05, 0, 0.0, 0.138, 0.138, 0.102, 0.094, 2.4]])


func _belt():
	return F.Cyl.new([[1.145, 0, 0.004, 0.152, 0.152, 0.116, 0.106, 2.8], [1.09, 0, 0.004, 0.162, 0.162, 0.122, 0.114, 2.8],
		[1.03, 0, 0.004, 0.160, 0.160, 0.120, 0.114, 2.8]])


func _hips():
	return F.Cyl.new([[1.10, 0, 0.0, 0.135, 0.135, 0.102, 0.098, 2.4], [1.02, 0, 0.0, 0.140, 0.140, 0.102, 0.108, 2.4],
		[0.97, 0, 0.0, 0.100, 0.100, 0.094, 0.102, 2.3], [0.92, 0, 0.0, 0.056, 0.056, 0.072, 0.080, 2.3],
		[0.895, 0, 0.0, 0.038, 0.038, 0.052, 0.058, 2.3]])


func _cap(o := Vector3(1, -0.05, 0.18)):
	var S: Vector3 = k.SHOULDER
	return F.Ell.new(Vector3(S.x + 0.018, 0.0, S.z - 0.004), [0.106, 0.104, 0.108, 0.098, 0.128], 2.3, o)


func _upper():
	var x: float = k.SHOULDER.x
	return F.Cyl.new([[1.46, x, 0, 0.050, 0.046, 0.048, 0.052, 2.3], [1.37, x, 0, 0.066, 0.056, 0.066, 0.070, 2.4],
		[1.31, x, 0, 0.066, 0.056, 0.068, 0.068, 2.4], [1.22, x, 0, 0.050, 0.046, 0.052, 0.052, 2.3]])


func _fore():
	var x: float = k.SHOULDER.x
	return F.Cyl.new([[1.215, x, 0, 0.052, 0.046, 0.054, 0.056, 2.3], [1.15, x, 0, 0.080, 0.062, 0.076, 0.080, 2.5],
		[1.09, x, 0, 0.080, 0.060, 0.076, 0.076, 2.5], [1.02, x, 0, 0.066, 0.052, 0.062, 0.062, 2.4],
		[0.955, x, 0, 0.056, 0.048, 0.056, 0.054, 2.4], [0.93, x, 0, 0.056, 0.048, 0.056, 0.054, 2.4]])


# ---------------------------------------------------------------- the legs

func legs() -> void:
	both(_thigh_parts, "thigh")
	both(_shin_parts, "shin")
	both(_boot_parts if A.STYLE.get("boots", false) else _foot_parts, "foot")


func _thigh_parts() -> void:
	var T = _thigh()
	f.ball("Hip", F.Ell.new(Vector3(HX, 0, 0.975), [0.086, 0.09, 0.094, 0.08, 0.09], 2.1, X), {"seg": 14, "nv": 8})
	f.core("ThighCore", T, 0.99, 0.56, {"inset": 0.010, "seg": 18, "nv": 7})
	# the front: a long plate with a swell of muscle, a painted wedge let into its top; the outside: the boss's plate
	if A.STYLE.get("kilt", false):
		P("ThighFront", T, F.uvs([[-44, 0.722], [0, 0.728], [44, 0.722], [40, 0.680], [10, 0.636], [-24, 0.664]]), "armor", 0.011)
		P("ThighOuter", T, F.uvs([[50, 0.770], [92, 0.776], [136, 0.770], [122, 0.690], [66, 0.690]]), "armor", 0.012)
		P("ThighBack", T, F.uvs([[142, 0.770], [180, 0.774], [218, 0.770], [212, 0.70], [180, 0.665], [146, 0.690]]), "armor2", 0.010)
		trim("ThighBand", T, F.uvs(range(0, 360, 24).map(func(a): return [a, 0.628])), 0.012, {"mat": "gold", "h": 0.009, "closed": true})
		return
	var quad := func(p: Vector3) -> float: return 0.007 * exp(-pow((p.x - 0.125) / 0.045, 2.0) - pow((p.z - 0.84) / 0.10, 2.0)) if p.y < 0 else 0.0
	P("ThighFront", T, F.uvs([[-26, 0.925], [8, 0.950], [44, 0.945], [52, 0.80], [38, 0.675], [8, 0.635], [-24, 0.665], [-42, 0.80]]), "armor", 0.012, {"lift": quad})
	P("ThighWedge", T, F.uvs([[-8, 0.926], [26, 0.928], [30, 0.870], [12, 0.815], [-10, 0.868]]), "red", 0.0170, {"lift": quad, "sink": 0.008, "step": 0.028})
	P("ThighFacet", T, F.uvs([[-14, 0.790], [12, 0.770], [30, 0.782], [24, 0.690], [6, 0.665], [-12, 0.690]]), "armor2", 0.0165, {"lift": quad, "sink": 0.008, "step": 0.028})
	f.panel("ThighLight", T, F.uvs([[2, 0.752], [12, 0.752], [11, 0.697], [3, 0.697]]), {"mat": "glow", "h": 0.0190, "lift": quad, "gap": 0.0, "r": 0.001, "fil": 0.001, "sink": 0.004})
	P("ThighOuter", T, F.uvs([[48, 0.955], [92, 0.985], [128, 0.955], [134, 0.80], [112, 0.690], [70, 0.690], [57, 0.80]]), "armor", 0.013)
	A.STYLE["thigh"].call(on(T, Vector2(92, 0.850), 0.0132), 0.058, f.mx)
	P("ThighBack", T, F.uvs([[138, 0.930], [180, 0.915], [222, 0.900], [212, 0.70], [180, 0.665], [146, 0.690]]), "armor2", 0.010)
	P("ThighBackRed", T, F.uvs([[158, 0.850], [198, 0.845], [190, 0.745], [168, 0.745]]), "red", 0.0125, {"sink": 0.004})
	trim("ThighBand", T, F.uvs(range(0, 360, 24).map(func(a): return [a, 0.628])), 0.012, {"mat": "gold", "h": 0.009, "closed": true})


func _shin_parts() -> void:
	var T = _shin()
	# ---- the knee: a dark joint, a turned hub each side, the cap standing over it
	f.ball("Knee", F.Ell.new(Vector3(HX, 0, KNEE_Z), [0.062, 0.062, 0.064, 0.062, 0.062], 2.0, X), {"seg": 14, "nv": 8})
	for s in [1.0, -1.0]:
		f.lathe("KneeHub", Vector3(HX + 0.052 * s, 0.004, KNEE_Z), X * s, [[0.034, 0.0], [0.034, 0.012], [0.030, 0.016], [0.022, 0.016], [0.020, 0.012], [0.012, 0.012], [0.010, 0.018], [0.0, 0.019]], {"mat": "grey", "seg": 12})
		f.lathe("KneeRing", Vector3(HX + 0.052 * s, 0.004, KNEE_Z), X * s, F.hoop(0.026, 0.0035, 0.003, 0.0165, 4), {"mat": "gold", "seg": 14, "loop": true, "split": 0.0})
	var K = F.Ell.new(Vector3(HX, -0.018, KNEE_Z - 0.004), [0.066, 0.076, 0.06, 0.088, 0.086], 2.4, Vector3(0, -1, 0.1))
	P("KneeCap", K, F.see(K.f, [[HX - 0.034, 0.612], [HX + 0.036, 0.612], [HX + 0.056, 0.560], [HX + 0.040, 0.490], [HX, 0.462], [HX - 0.040, 0.490], [HX - 0.054, 0.560]]), "armor", 0.012, {"sink": 0.016, "under": true, "lift": func(p: Vector3) -> float: return 0.010 * exp(-pow((p.x - HX) / 0.014, 2.0))})
	P("KneeMark", K, F.see(K.f, [[HX, 0.590], [HX + 0.022, 0.556], [HX, 0.510], [HX - 0.022, 0.556]]), "red", 0.0175, {"sink": 0.008, "fil": 0.002, "step": 0.012, "lift": func(p: Vector3) -> float: return 0.010 * exp(-pow((p.x - HX) / 0.014, 2.0))})
	# ---- the greave: a ridged front, the calf's two shells, a lit channel on the outside
	f.core("ShinCore", T, 0.505, 0.115, {"inset": 0.010, "seg": 18, "nv": 7})
	var ridge := func(p: Vector3) -> float: return 0.012 * exp(-pow((p.x - HX) / 0.017, 2.0)) * smoothstep(0.17, 0.24, p.z) if p.y < 0 else 0.0
	P("GreaveFront", T, F.uvs([[-34, 0.452], [0, 0.440], [34, 0.452], [56, 0.420], [50, 0.31], [40, 0.205], [0, 0.185], [-40, 0.205], [-50, 0.31], [-56, 0.420]]), "armor", 0.012, {"lift": ridge, "step": 0.022})
	P("GreaveInlay", T, F.uvs([[-22, 0.300], [0, 0.318], [22, 0.300], [16, 0.215], [0, 0.205], [-16, 0.215]]), "red", 0.0175, {"lift": ridge, "sink": 0.008, "step": 0.014})
	trim("GreaveGold", T, F.uvs([[-58, 0.448], [-34, 0.474], [0, 0.460], [34, 0.474], [58, 0.448]]), 0.010, {"mat": "gold", "h": 0.013})
	P("CalfOuter", T, F.uvs([[62, 0.462], [100, 0.482], [150, 0.470], [172, 0.420], [170, 0.30], [140, 0.215], [84, 0.205], [56, 0.215], [55, 0.31]]), "armor", 0.011)
	P("CalfInner", T, F.uvs([[-62, 0.462], [-100, 0.480], [-150, 0.470], [-170, 0.420], [-168, 0.30], [-140, 0.215], [-84, 0.205], [-56, 0.215], [-55, 0.31]]), "armor2", 0.010)
	P("CalfChannel", T, F.uvs([[84, 0.440], [112, 0.440], [118, 0.375], [108, 0.240], [84, 0.240], [78, 0.375]]), "grey", 0.0125, {"sink": 0.003})
	P("CalfPaint", T, F.uvs([[87, 0.432], [109, 0.432], [113, 0.384], [98, 0.366], [83, 0.384]]), "red", 0.0150, {"sink": 0.004, "fil": 0.003})
	f.panel("CalfLight", T, F.uvs([[93, 0.352], [101, 0.352], [100, 0.258], [92, 0.258]]), {"mat": "glow", "h": 0.0145, "gap": 0.0, "r": 0.001, "fil": 0.001, "sink": 0.004})
	f.panel("CalfSlot", T, F.uvs([[176, 0.40], [184, 0.40], [183, 0.25], [177, 0.25]]), {"mat": "glow", "h": 0.003, "gap": 0.0, "r": 0.001, "fil": 0.001})
	# ---- the ankle: a gold ring, a cuff of plates flaring over the foot
	trim("AnkleRing", T, F.uvs(range(0, 360, 24).map(func(a): return [a, 0.186])), 0.013, {"mat": "gold", "h": 0.012, "closed": true})
	var C = F.Cyl.new([[0.180, HX, 0.0, 0.066, 0.062, 0.070, 0.064, 2.5], [0.135, HX, 0.0, 0.078, 0.074, 0.090, 0.080, 2.7], [0.092, HX, 0.0, 0.092, 0.086, 0.112, 0.094, 2.8]])
	for q in [[-40.0, 40.0, 0.092], [44.0, 136.0, 0.098], [140.0, 220.0, 0.092], [224.0, 316.0, 0.098]]:
		var c: float = (q[0] + q[1]) * 0.5
		P("AnkleCuff", C, F.uvs([[q[0] + 4, 0.174], [q[1] - 4, 0.174], [q[1], 0.128], [q[1] - 9, q[2] + 0.006], [c, q[2]], [q[0] + 9, q[2] + 0.006], [q[0], 0.128]]), "armor", 0.007, {"under": true, "sink": 0.006})


func _foot_parts() -> void:
	f.ball("Ankle", F.Ell.new(Vector3(HX, 0, AZ), [0.056, 0.058, 0.058, 0.05, 0.06], 2.0, X), {"seg": 12, "nv": 7})
	# a dinosaur's foot, armoured: the instep's plates over a dark sole, three broad toes ending in claws, a spur back
	var S = F.Cyl.new([[0.112, HX, -0.004, 0.052, 0.050, 0.064, 0.066, 2.4], [0.082, HX, -0.004, 0.070, 0.066, 0.112, 0.086, 2.5],
		[0.045, HX, -0.004, 0.082, 0.078, 0.150, 0.096, 2.6], [0.006, HX, -0.004, 0.084, 0.080, 0.160, 0.098, 2.7]])
	f.core("Sole", S, 0.112, 0.004, {"inset": 0.010, "seg": 20, "nv": 4})
	P("Instep", S, F.uvs([[-34, 0.108], [34, 0.108], [44, 0.070], [36, 0.034], [-36, 0.034], [-44, 0.070]]), "armor", 0.010)
	P("InstepRed", S, F.uvs([[-14, 0.096], [14, 0.096], [12, 0.056], [0, 0.044], [-12, 0.056]]), "red", 0.0125, {"sink": 0.004, "fil": 0.003})
	P("FootOuter", S, F.uvs([[42, 0.100], [124, 0.100], [130, 0.016], [44, 0.016], [50, 0.066]]), "armor2", 0.009)
	P("FootInner", S, F.uvs([[-42, 0.100], [-124, 0.100], [-130, 0.016], [-44, 0.016], [-50, 0.066]]), "armor2", 0.009)
	P("Heel", S, F.uvs([[130, 0.102], [180, 0.108], [230, 0.102], [226, 0.014], [134, 0.014]]), "armor", 0.012)
	f.panel("HeelLight", S, F.uvs([[168, 0.070], [192, 0.070], [190, 0.050], [170, 0.050]]), {"mat": "glow", "h": 0.014, "gap": 0.0, "r": 0.001, "fil": 0.001})
	for q in [[-0.052, 0.074, -0.022, 0.9], [0.0, 0.098, 0.0, 1.0], [0.054, 0.076, 0.024, 0.92]]:
		var x: float = HX + float(q[0])
		var L: float = q[1]
		var d := Vector3(float(q[2]) / 0.075, -1, 0).normalized()
		var b := Vector3(x, -0.112, 0.0)
		var g: float = q[3]
		# the toe: arched over its joint, its nail curving to the ground
		var rings: Array = []
		for st in [[-0.02, 0.026, 0.056, 0.030], [0.018, 0.029, 0.062, 0.034], [L * 0.5, 0.028, 0.055, 0.030], [L * 0.82, 0.026, 0.044, 0.025], [L, 0.023, 0.036, 0.020]]:
			var ring: Array = []
			for i in 12:
				var a := TAU * i / 12.0
				var e := d.cross(Z)
				var up: float = sin(a)
				ring.append(b + d * float(st[0]) + e * cos(a) * float(st[1]) * g + Z * maxf(0.004, float(st[2]) - float(st[3]) + up * float(st[3])))
			rings.append(ring)
		f._skin("Toe", rings, "armor")
		f.pipe("Claw", [b + d * (L - 0.012) + Z * 0.020, b + d * (L + 0.022) + Z * 0.022, b + d * (L + 0.046) + Z * 0.015, b + d * (L + 0.062) + Z * 0.002], 0.0215 * g, 0.002, {"mat": "claw", "seg": 8, "steps": 2, "flat": 0.86, "hint": Z})
		f.pipe("ToeBand", [b + d * (L - 0.010) + Z * 0.0185 - d * 0.004, b + d * (L - 0.010) + Z * 0.0185 + d * 0.004], 0.0245 * g, 0.0240 * g, {"mat": "gold", "seg": 12, "steps": 1, "flat": 0.86, "hint": Z})
	f.pipe("Spur", [Vector3(HX, 0.088, 0.052), Vector3(HX, 0.122, 0.046), Vector3(HX, 0.142, 0.024), Vector3(HX, 0.150, 0.004)], 0.019, 0.002, {"mat": "claw", "seg": 8, "steps": 3})


## A heavy plated boot: a thick sole, a capped toe with a lit slot, the instep in two lames, a heel cup.
func _boot_parts() -> void:
	f.ball("Ankle", F.Ell.new(Vector3(HX, 0, AZ), [0.058, 0.058, 0.058, 0.05, 0.06], 2.0, X), {"seg": 12, "nv": 7})
	var S = F.Cyl.new([[0.128, HX, -0.002, 0.058, 0.056, 0.066, 0.070, 2.5], [0.100, HX, -0.004, 0.066, 0.062, 0.112, 0.082, 2.7],
		[0.070, HX, -0.006, 0.072, 0.066, 0.182, 0.090, 2.9], [0.034, HX, -0.006, 0.076, 0.069, 0.212, 0.094, 3.1], [0.0, HX, -0.006, 0.076, 0.069, 0.214, 0.094, 3.2]])
	f.core("BootCore", S, 0.126, 0.026, {"inset": 0.006, "seg": 28, "nv": 5})
	f.core("BootSole", S, 0.026, 0.001, {"inset": -0.008, "seg": 28, "nv": 1, "mat": "grey"})
	P("BootToe", S, F.uvs([[-26, 0.074], [0, 0.077], [26, 0.074], [38, 0.056], [36, 0.031], [-36, 0.031], [-38, 0.056]]), "armor", 0.010, {"step": 0.03})
	f.panel("BootLight", S, F.uvs([[-6, 0.058], [6, 0.058], [5, 0.043], [-5, 0.043]]), {"mat": "glow", "h": 0.012, "gap": 0.0, "r": 0.001, "fil": 0.001, "sink": 0.004})
	P("BootLame", S, F.uvs([[-34, 0.096], [0, 0.099], [34, 0.096], [44, 0.082], [29, 0.079], [0, 0.081], [-29, 0.079], [-44, 0.082]]), "armor2", 0.012, {"fil": 0.003})
	P("BootInstep", S, F.uvs([[-46, 0.124], [46, 0.124], [48, 0.104], [36, 0.100], [0, 0.103], [-36, 0.100], [-48, 0.104]]), "armor", 0.011, {"fil": 0.004})
	for sd in [1.0, -1.0]:
		P("BootSide", S, F.uvs([[50 * sd, 0.098], [120 * sd, 0.104], [124 * sd, 0.032], [40 * sd, 0.032], [43 * sd, 0.064]]), "armor2", 0.008)
	P("BootHeel", S, F.uvs([[128, 0.108], [180, 0.116], [232, 0.108], [230, 0.032], [130, 0.032]]), "armor", 0.011)
	trim("BootRim", S, F.uvs(range(0, 360, 18).map(func(a): return [a, 0.028])), 0.007, {"mat": "gold", "h": 0.009, "closed": true})


# ---------------------------------------------------------------- the torso

func torso() -> void:
	_pelvis_parts()
	_waist_parts()
	_chest_parts()


func _pelvis_parts() -> void:
	k.bone("pelvis")
	f.mx = 1.0
	var H = _hips()
	f.core("Hips", H, 1.10, 0.895, {"inset": 0.004, "seg": 24, "nv": 6})
	P("Cod", H, F.see(H.f, F.sym([[0.0, 1.03], [0.050, 1.03], [0.044, 0.965], [0.024, 0.912], [0.0, 0.912]])), "armor2", 0.010)
	P("Rear", H, F.see(H.b, F.sym([[0.0, 1.04], [0.060, 1.04], [0.048, 0.972], [0.024, 0.915], [0.0, 0.915]])), "armor2", 0.010)
	both(func():
		P("RearSide", H, F.see(H.b, [[0.064, 1.04], [0.118, 1.04], [0.098, 0.985], [0.052, 0.940], [0.052, 0.972]]), "grey", 0.008))
	if A.STYLE.get("bare", false):       # (a coat's wearer: the skin's own belt)
		return
	belt()
	if A.STYLE.get("kilt", false):
		kilt()
	else:
		tassets()
		apron()


## The belt: a band of plate, the meander round it, a gold rim above and below, the buckle with the skin's mark.
func belt() -> void:
	var B = _belt()
	var gold: bool = A.STYLE.get("belt", "armor") == "gold"
	f.mx = 1.0
	f.core("Belt", B, 1.128, 1.040, {"inset": -0.004, "seg": 32, "nv": 3, "mat": A.STYLE.get("belt", "armor")})
	for z in [1.128, 1.040]:
		trim("BeltRim", B, F.uvs(range(0, 360, 18).map(func(a): return [a, z])), 0.013, {"mat": "gold" if not gold else "gold", "h": 0.011, "closed": true})
	# (the meander's keys: evenly along the belt's own length, clear of the buckle)
	var pts: Array = []
	var run := 0.0
	var last: Vector3 = B.at(Vector2(0, 1.084))
	for i in range(0, 361, 2):
		var p: Vector3 = B.at(Vector2(i, 1.084))
		run += p.distance_to(last)
		last = p
		pts.append([run, float(i)])
	var n := 22
	for j in n:
		var want := run * (j + 0.5) / n
		var a := 0.0
		for q in pts:
			if q[0] >= want:
				a = q[1]
				break
		if a > 26.0 and a < 334.0:
			A.m_key(on(B, Vector2(a, 1.084), 0.0042), 0.0145, "red2" if gold else "line", {"flip": 1.0 if j % 2 else -1.0, "name": "BeltKey"})
	var by: float = B.at(Vector2(0, 1.084)).y
	var c := Vector3(0, by - 0.002, 1.084)
	f.lathe("Buckle", c, -Y, [[0.058, -0.012], [0.058, 0.012], [0.054, 0.017], [0.048, 0.017], [0.045, 0.012], [0.0, 0.012]], {"mat": "gold", "seg": 24})
	A.STYLE["buckle"].call(A.flat(c - Y * 0.012, -Y), 0.043)


## The guard's and the soldiers': plates hanging over the hips.
func tassets() -> void:
	both(func():
		var S = F.Cyl.new([[1.045, 0.10, 0.0, 0.078, 0.05, 0.10, 0.10, 2.7], [0.95, 0.10, 0.0, 0.124, 0.05, 0.12, 0.12, 2.7], [0.87, 0.10, 0.0, 0.134, 0.05, 0.13, 0.13, 2.7]])
		P("Tasset", S, F.uvs([[48, 1.035], [132, 1.035], [138, 0.95], [112, 0.895], [90, 0.878], [68, 0.895], [42, 0.95]]), "armor", 0.006, {"under": true, "sink": 0.006})
		P("TassetRed", S, F.uvs([[62, 1.018], [118, 1.018], [122, 0.955], [90, 0.905], [58, 0.955]]), "red", 0.0088, {"sink": 0.003})
		trim("TassetGold", S, F.uvs([[42, 0.95], [68, 0.892], [90, 0.874], [112, 0.892], [138, 0.95]]), 0.008, {"mat": "gold", "h": 0.0085}))


const APRON_Z := [1.05, 0.745]


## The apron, front and back: a hanging panel of cloth in soft folds, bordered, the skin's motif on it, a band of
## meander and a gold hem below. It moves with the legs (minoan.gd's weights).
func apron() -> void:
	f.mx = 1.0
	var first: int = k.PARTS.size()
	for spec in [[-1.0, 0.112, 0.745, "apron"], [1.0, 0.100, 0.775, "back"]]:
		var s: float = spec[0]
		var w: float = spec[1]
		var z1: float = spec[2]
		var z0 := 1.05
		var inside := Vector3(0, 0, 0.9)
		var at := func(u: float, v: float) -> Vector3:      # (u across, v = z)
			var t := clampf((z0 - v) / (z0 - z1), -0.1, 1.1)
			var y := lerpf(0.128, 0.182 if s < 0 else 0.170, pow(maxf(t, 0.0), 0.8)) - 1.1 * u * u * (1.0 - 0.4 * t)
			return Vector3(u * (1.0 + 0.10 * t) * -s, s * (y + 0.004 * t * cos(u / w * 7.5)), v)
		var rows: Array = []
		for j in 9:
			var v := lerpf(z0, z1, j / 8.0)
			var row: Array = []
			for i in 13:
				row.append(at.call(w * (i / 6.0 - 1.0), v))
			rows.append(row)
		cloth("Apron", rows, "cloth", inside, 0.007)
		var face := over(at, inside, 0.0036)
		var edge: Array = []
		for q in [[-1, 0.0], [-1, 0.25], [-1, 0.5], [-1, 0.75], [-1, 1.0]]:
			edge.append(Vector2(q[0] * (w - 0.006), lerpf(z0, z1, q[1])))
		for sd in [1.0, -1.0]:
			A.stroke("ApronEdge", edge.map(func(p): return Vector2(p.x * sd, p.y)), 0.012, face, "red2", {"lift": 0.003})
			A.stroke("ApronLine", edge.map(func(p): return Vector2((p.x + 0.014) * sd, p.y)), 0.0035, face, "gold", {"lift": 0.003, "walls": false})
		var across := func(v: float, hw: float) -> Array: return range(9).map(func(i): return Vector2(hw * (i / 4.0 - 1.0), v))
		A.stroke("ApronHem", across.call(z1 + 0.009, w + 0.002), 0.020, face, "gold", {"lift": 0.005})
		A.stroke("ApronBand", across.call(z1 + 0.040, w - 0.013), 0.038, face, "red", {"lift": 0.0025, "walls": false})
		for j in 6:
			var c := Vector2((j - 2.5) * w * 0.31, z1 + 0.040)
			A.m_key(func(u: float, v: float) -> Array: return face.call(u + c.x, v + c.y), 0.0115, "gold", {"name": "ApronKey", "lift": 0.005, "flip": 1.0 if j % 2 else -1.0})
		var mid := (z0 - 0.045 + z1 + 0.060) * 0.5
		A.STYLE[spec[3]].call(func(u: float, v: float) -> Array: return face.call(u, v + mid), 0.074)
	_hang(first)


func _hang(first: int) -> void:
	for i in range(first, k.PARTS.size()):
		A.APRON.append(k.PARTS[i][0])


## The Minoan citizen's: a kilt of white cloth all round, pleated toward its hem, the running spiral in a red border
## round it, red cords with tassels at the front, a ceramic plate over each hip.
func kilt() -> void:
	f.mx = 1.0
	var first: int = k.PARTS.size()
	var z0 := 1.055
	var z1 := 0.700
	var inside := Vector3(0, 0, 0.9)
	var at := func(a: float, z: float) -> Vector3:      # (a: degrees round, 0 the front)
		var t := clampf((z0 - z) / (z0 - z1), -0.05, 1.1)
		var ra := deg_to_rad(a)
		var pl := 0.010 * pow(maxf(t, 0.0), 1.1) * cos(ra * 12.0) + 0.006 * maxf(t, 0.0) * cos(ra * 5.0 + 0.6)
		var rx := lerpf(0.160, 0.242, pow(maxf(t, 0.0), 0.62)) + pl
		var ry := lerpf(0.126, 0.200, pow(maxf(t, 0.0), 0.62)) + pl
		var sx := sin(ra)
		var cy := -cos(ra)
		return Vector3(signf(sx) * pow(absf(sx), 0.86) * rx, signf(cy) * pow(absf(cy), 0.86) * ry + 0.002, z)
	var rows: Array = []
	for j in 8:
		var z := lerpf(z0, z1, j / 7.0)
		rows.append(range(60).map(func(i): return at.call(i * 360.0 / 60.0, z)))
	cloth("Kilt", rows, "cloth", inside, 0.006, true)
	# the border: two bands and the running spiral between them (a wave each 20 degrees)
	var face := over(at, inside, 0.0032)
	var ring := func(z: float, w: float, mat: String, lift: float) -> void:
		var bm = k.poly()
		var fc := over(at, inside, 0.0032 + lift)
		for i in 60:
			for e in [0.5, -0.5]:
				bm.add_vert(fc.call(i * 360.0 / 60.0, z + e * w)[0])
		for i in 60:
			var i2 := (i + 1) % 60
			bm.add_face(PackedInt32Array([i * 2, i * 2 + 1, i2 * 2 + 1, i2 * 2]))
		if bm.face_normal(0).dot(-Y) < 0:
			bm.reverse_faces()
		k.mesh_object("KiltBand", bm, [mat], {"smooth": true, "outline": 0.0, "recalc": false})
	ring.call(z1 + 0.012, 0.018, "red", 0.0012)
	ring.call(z1 + 0.098, 0.010, "red", 0.0012)
	ring.call(z1 + 0.112, 0.004, "gold", 0.0012)
	var deg := 20.0
	var m := deg / 0.066           # (degrees a metre along the hem there)
	for w in 18:
		var a0 := w * deg
		var pts: Array = []        # (a crest rising off the band, curling over into a spiral)
		for q in [[-0.034, 0.000], [-0.026, 0.004], [-0.017, 0.014], [-0.011, 0.028], [-0.001, 0.038], [0.011, 0.039], [0.019, 0.031], [0.020, 0.020], [0.013, 0.012], [0.004, 0.013], [0.001, 0.021], [0.006, 0.026]]:
			pts.append(Vector2(q[0], q[1]))
		var ws := [0.004, 0.012, 0.014, 0.012, 0.0095, 0.0085, 0.008, 0.0075, 0.007, 0.0065, 0.006, 0.004]
		A.stroke("KiltWave", pts, ws, func(u: float, v: float) -> Array: return face.call(a0 + u * m, z1 + 0.026 + v), "red", {"lift": 0.0018, "walls": false})
	# the cords: red beads and tassels from the belt, either side of the front
	for sx in [1.0, -1.0]:
		var a: float = 33.0 * sx
		for i in 6:
			var q: Array = over(at, inside, 0.008).call(a, 1.028 - i * 0.027)
			k.ball("KiltCord", q[0], 0.0115, "gold" if i % 3 == 2 else "red", {"seg": 7, "scale": Vector3(1, 0.8, 1.15), "outline": 0.0})
		var top: Vector3 = over(at, inside, 0.011).call(a, 0.872)[0]
		var low: Vector3 = over(at, inside, 0.013).call(a, 0.800)[0]
		f.pipe("KiltTassel", [top, top.lerp(low, 0.35), low], 0.008, 0.0145, {"mat": "red", "seg": 8, "steps": 3})
	_hang(first)
	# the plates over the hips: on the thighs' side of the kilt, swinging with it
	first = k.PARTS.size()
	both(func():
		var S = F.Cyl.new([[1.045, 0.09, 0.0, 0.084, 0.05, 0.112, 0.112, 2.7], [0.95, 0.09, 0.0, 0.136, 0.05, 0.136, 0.136, 2.7], [0.85, 0.09, 0.0, 0.154, 0.05, 0.150, 0.150, 2.7]])
		P("HipPlate", S, F.uvs([[52, 1.036], [128, 1.036], [136, 0.94], [128, 0.872], [52, 0.872], [44, 0.94]]), "armor", 0.007, {"under": true, "sink": 0.006})
		P("HipFacet", S, F.uvs([[62, 1.018], [118, 1.018], [124, 0.945], [112, 0.905], [68, 0.905], [56, 0.945]]), "armor2", 0.0095, {"sink": 0.003})
		trim("HipGold", S, F.uvs([[44, 0.94], [52, 0.868], [90, 0.862], [128, 0.868], [136, 0.94]]), 0.011, {"mat": "gold", "h": 0.010}))
	_hang(first)


func _waist_parts() -> void:
	k.bone("spine")
	f.mx = 1.0
	var W = _waist()
	f.core("Waist", W, 1.32, 1.06, {"inset": 0.006, "seg": 24, "nv": 6})
	# ---- the core: a lit wedge from the ribs down to the belt, in three chevrons in a dark frame
	P("CoreFrame", W, F.see(W.f, F.sym([[0.0, 1.318], [0.058, 1.318], [0.046, 1.235], [0.026, 1.140], [0.0, 1.140]])), "joint", 0.008, {"r": 0.004})
	for q in [[1.306, 1.262, 0.044, 0.036], [1.254, 1.214, 0.033, 0.026], [1.206, 1.158, 0.0235, 0.015]]:
		f.panel("Core", W, F.see(W.f, F.sym([[0.0, q[0] - 0.012], [q[2], q[0]], [q[3], q[1] + 0.008], [0.0, q[1] - 0.006]])), {"mat": "glow", "h": 0.0105, "r": 0.002, "gap": 0.0006, "fil": 0.002, "step": 0.03})
		f.panel("CoreHot", W, F.see(W.f, F.sym([[0.0, q[0] - 0.018], [q[2] * 0.5, q[0] - 0.012], [q[3] * 0.45, q[1] + 0.010], [0.0, q[1] + 0.003]])), {"mat": "glow_y", "h": 0.0125, "r": 0.001, "gap": 0.0, "fil": 0.001, "step": 0.03, "sink": 0.004})
	both(func():
		trim("CoreGold", W, F.see(W.f, [[0.064, 1.318], [0.051, 1.235], [0.031, 1.140]], false), 0.006, {"mat": "gold", "h": 0.010})
		P("AbUp", W, F.see(W.f, [[0.072, 1.300], [0.118, 1.318], [0.116, 1.258], [0.060, 1.228]]), "armor2", 0.011, {"fil": 0.005})
		P("AbLow", W, F.see(W.f, [[0.057, 1.220], [0.098, 1.243], [0.096, 1.180], [0.044, 1.150]]), "armor2", 0.010, {"fil": 0.005})
		for q in [[[66, 1.312], [92, 1.312], [96, 1.262], [84, 1.222], [68, 1.236]], [[98, 1.312], [124, 1.306], [122, 1.252], [102, 1.258]],
				[[66, 1.226], [82, 1.212], [96, 1.248], [98, 1.142], [64, 1.142]], [[102, 1.250], [122, 1.244], [128, 1.142], [102, 1.142]]]:
			P("Flank", W, F.uvs(q), "grey", 0.007, {"gap": 0.002, "r": 0.0035})
		P("BackPlate", W, F.uvs([[128, 1.305], [158, 1.312], [162, 1.222], [132, 1.206]]), "armor2", 0.009)
		P("BackPlateLow", W, F.uvs([[132, 1.198], [162, 1.214], [162, 1.142], [134, 1.142]]), "grey", 0.008))
	for q in [[1.312, 1.262], [1.254, 1.206], [1.198, 1.146]]:
		P("SpineLink", W, F.uvs([[167, q[0]], [193, q[0]], [196, lerpf(q[0], q[1], 0.45)], [190, q[1]], [170, q[1]], [164, lerpf(q[0], q[1], 0.45)]]), "joint", 0.013, {"r": 0.004})
		f.panel("SpineLight", W, F.uvs([[175, q[0] - 0.013], [185, q[0] - 0.013], [184, q[1] + 0.012], [176, q[1] + 0.012]]), {"mat": "glow", "h": 0.0145, "gap": 0.0, "r": 0.001, "fil": 0.001, "sink": 0.004})


func _chest_parts() -> void:
	k.bone("chest")
	f.mx = 1.0
	var C = _chest()
	f.core("ChestFrame", C, 1.605, 1.255, {"inset": 0.010, "seg": 30, "nv": 9})
	var pec := func(p: Vector3) -> float:
		if p.y > 0:
			return 0.0
		var x := absf(p.x)
		return 0.017 * exp(-pow((x - 0.092) / 0.062, 2.0) - pow((p.z - 1.440) / 0.048, 2.0))
	both(func():
		# ---- the breast: a deep plate, its upper band painted, the ribs' two lames under it
		P("Pec", C, F.see(C.f, [[0.017, 1.498], [0.090, 1.514], [0.168, 1.494], [0.190, 1.448], [0.172, 1.398], [0.110, 1.374], [0.050, 1.372], [0.017, 1.392]]), "armor", 0.015, {"lift": pec, "step": 0.026, "r": 0.004})
		P("PecBand", C, F.see(C.f, [[0.024, 1.540], [0.080, 1.556], [0.134, 1.548], [0.168, 1.518], [0.166, 1.501], [0.090, 1.520], [0.024, 1.506]]), "red", 0.013, {"lift": pec})
		P("Clavicle", C, F.uvs([[13, 1.592], [48, 1.602], [84, 1.602], [82, 1.560], [58, 1.560], [38, 1.566], [16, 1.556]]), "armor", 0.012)
		trim("PecGold", C, F.see(C.f, [[0.017, 1.386], [0.050, 1.366], [0.110, 1.368], [0.174, 1.392]], false), 0.007, {"mat": "gold", "h": 0.014, "lift": pec})
		A.STYLE["pec"].call(_lifted(on(C, C.f(0.094, 1.446), 0.0155), pec), 0.030, f.mx)
		P("Rib", C, F.see(C.f, [[0.036, 1.358], [0.106, 1.360], [0.172, 1.384], [0.170, 1.342], [0.106, 1.316], [0.050, 1.322]]), "armor2", 0.012, {"fil": 0.006})
		P("RibLow", C, F.see(C.f, [[0.066, 1.314], [0.106, 1.309], [0.166, 1.334], [0.150, 1.290], [0.106, 1.268], [0.072, 1.276]]), "armor2", 0.010, {"fil": 0.006})
		f.panel("RibLight", C, F.see(C.f, [[0.060, 1.345], [0.104, 1.345], [0.150, 1.362], [0.148, 1.354], [0.104, 1.336], [0.062, 1.337]]), {"mat": "glow", "h": 0.0135, "gap": 0.0, "r": 0.001, "fil": 0.001, "sink": 0.004})
		# ---- under the arm
		P("Side", C, F.uvs([[68, 1.450], [112, 1.450], [116, 1.385], [104, 1.340], [76, 1.335], [66, 1.390]]), "grey", 0.008)
		P("SideLow", C, F.uvs([[78, 1.328], [102, 1.332], [112, 1.300], [100, 1.265], [80, 1.265]]), "joint", 0.008)
		# ---- the back: shoulder blades, a painted band across each, the lats
		var blade := func(p: Vector3) -> float: return 0.012 * exp(-pow((absf(p.x) - 0.095) / 0.055, 2.0) - pow((p.z - 1.455) / 0.055, 2.0)) if p.y > 0 else 0.0
		P("Blade", C, F.see(C.b, [[0.034, 1.560], [0.110, 1.566], [0.168, 1.530], [0.188, 1.460], [0.160, 1.402], [0.090, 1.366], [0.034, 1.390]]), "armor", 0.014, {"lift": blade})
		P("BladeRed", C, F.see(C.b, [[0.052, 1.535], [0.112, 1.540], [0.152, 1.512], [0.158, 1.490], [0.110, 1.512], [0.052, 1.506]]), "red", 0.0165, {"lift": blade, "sink": 0.004, "fil": 0.003})
		P("BladePaint", C, F.see(C.b, [[0.052, 1.448], [0.112, 1.456], [0.170, 1.440], [0.164, 1.424], [0.110, 1.436], [0.052, 1.430]]), "paint", 0.0165, {"lift": blade, "sink": 0.004, "fil": 0.002})
		P("Lat", C, F.see(C.b, [[0.036, 1.378], [0.090, 1.356], [0.166, 1.394], [0.168, 1.330], [0.120, 1.272], [0.046, 1.278]]), "armor2", 0.011))
	# ---- between them: the sternum, the spine's housing with its lit vents, the collar
	P("Sternum", C, F.see(C.f, F.sym([[0.0, 1.540], [0.018, 1.540], [0.014, 1.390], [0.028, 1.350], [0.0, 1.335]])), "joint", 0.008, {"fil": 0.002})
	if A.STYLE.get("medal", false) is Callable:
		A.STYLE["medal"].call()
	elif A.STYLE.get("medal", false):
		_medal()
	else:
		P("Keystone", C, F.see(C.f, F.sym([[0.0, 1.560], [0.036, 1.560], [0.030, 1.515], [0.0, 1.490]])), "gold", 0.0185, {"sink": 0.014, "fil": 0.003})
		P("KeystoneRed", C, F.see(C.f, F.sym([[0.0, 1.553], [0.024, 1.553], [0.020, 1.522], [0.0, 1.503]])), "red", 0.021, {"sink": 0.004, "fil": 0.002})
		f.panel("SternumLight", C, F.see(C.f, F.sym([[0.0, 1.480], [0.0055, 1.480], [0.0055, 1.385], [0.0, 1.385]])), {"mat": "glow", "h": 0.0105, "gap": 0.0, "r": 0.001, "fil": 0.001, "sink": 0.004})
	P("BackSpine", C, F.see(C.b, F.sym([[0.0, 1.578], [0.034, 1.578], [0.028, 1.470], [0.030, 1.285], [0.0, 1.285]])), "armor2", 0.020, {"sink": 0.018, "r": 0.005})
	for j in 4:
		f.panel("BackVent", C, F.see(C.b, F.sym([[0.0, 1.548 - j * 0.062], [0.019, 1.548 - j * 0.062], [0.014, 1.518 - j * 0.062], [0.0, 1.518 - j * 0.062]])), {"mat": "glow" if j else "joint", "h": 0.0215, "gap": 0.0, "r": 0.001, "fil": 0.002, "sink": 0.004})
	var N = F.Cyl.new([[1.636, 0, 0.018, 0.082, 0.082, 0.078, 0.090, 2.2], [1.61, 0, 0.014, 0.098, 0.098, 0.084, 0.104, 2.3], [1.575, 0, 0.010, 0.128, 0.128, 0.090, 0.120, 2.4]])
	f.core("Gorget", N, 1.630, 1.58, {"seg": 26, "nv": 3, "mat": "armor2"})
	trim("GorgetGold", N, F.uvs(range(0, 360, 24).map(func(a): return [a, 1.630])), 0.013, {"mat": "gold", "h": 0.006, "closed": true})


## A surface raised by `lift` (a plate's swell), for the marks on it.
func _lifted(surf: Callable, lift: Callable) -> Callable:
	return func(u: float, v: float) -> Array:
		var q: Array = surf.call(u, v)
		return [q[0] + q[1] * float(lift.call(q[0])), q[1]]


## The Minoan citizen's sun: a gold medallion of petals round a cyan light, on the breast.
func _medal() -> void:
	f.mx = 1.0
	var ax := Vector3(0, -1, 0.12).normalized()
	var c := Vector3(0, -0.150, 1.466)
	f.lathe("MedalBack", c, ax, [[0.066, -0.02], [0.066, 0.006], [0.060, 0.010], [0.0, 0.010]], {"mat": "red2", "seg": 28})
	var x := X
	var y := ax.cross(x)
	if y.z < 0:
		y = -y
	for i in 14:
		var a := TAU * i / 14.0
		var d := x * cos(a) + y * sin(a)
		var e := ax.cross(d)
		var rings: Array = []
		for q in [[0.040, 0.0075, 0.010], [0.055, 0.0125, 0.013], [0.070, 0.0125, 0.010], [0.082, 0.004, 0.004]]:
			var ring: Array = []
			for w in 6:
				var b := TAU * w / 6.0
				ring.append(c + d * float(q[0]) + e * cos(b) * float(q[1]) + ax * (0.006 + sin(b) * float(q[2])))
			rings.append(ring)
		f._skin("MedalPetal", rings, "gold")
	f.lathe("MedalRing", c, ax, [[0.047, 0.006], [0.047, 0.018], [0.043, 0.022], [0.037, 0.022], [0.034, 0.017], [0.034, 0.008]], {"mat": "gold", "seg": 28})
	f.lathe("MedalBed", c, ax, [[0.034, 0.012], [0.030, 0.015], [0.0, 0.015]], {"mat": "grey", "seg": 24})
	f.lathe("MedalLight", c, ax, [[0.029, 0.014], [0.026, 0.020], [0.018, 0.025], [0.0, 0.028]], {"mat": "glow", "seg": 24, "split": 0.0})
	f.lathe("MedalHot", c, ax, [[0.013, 0.0265], [0.0, 0.0295]], {"mat": "glow_y", "seg": 16, "split": 0.0})


# ---------------------------------------------------------------- the arms

func arms() -> void:
	both(_pauldron_parts, "pauldron")
	both(_upper_parts, "upper")
	both(_fore_parts, "fore")
	both(_hand_parts, "hand")
	both(_finger_parts, "fingers")


func _pauldron_parts() -> void:
	var S = _cap()
	if A.STYLE.has("cap"):
		A.STYLE["cap"].call(S)
		return
	if A.STYLE.get("mantle", false):
		_mantle()
		return
	f.ball("PauldronBed", S, {"inset": 0.013, "seg": 18, "nv": 10, "dip": func(d: Vector3) -> float: return 0.05 * smoothstep(-0.1, -0.8, d.x) + 0.05 * smoothstep(-0.45, -0.9, d.z)})
	# the cap: one round shell, a seam under it, a lame below; gold round its root and its rim
	var ring := func(r0: float, z0: float, n: int) -> PackedVector2Array:
		return F.uvs(range(n).map(func(i):
			var a: float = TAU * i / n
			return [cos(a) * r0, sin(a) * z0]))
	P("Pauldron", S, ring.call(1.34, 1.08, 20), "armor", 0.012, {"sink": 0.014, "r": 0.004, "step": 0.026, "fil": 0.0})
	A.STYLE["pauldron"].call(on(S, Vector2(0, -0.02), 0.0122), 0.070, f.mx)
	trim("PauldronGold", S, ring.call(1.41, 1.15, 22), 0.010, {"mat": "gold", "h": 0.010, "closed": true})
	var L = F.Cyl.new([[1.44, k.SHOULDER.x + 0.010, 0, 0.094, 0.05, 0.090, 0.092, 2.4], [1.38, k.SHOULDER.x + 0.008, 0, 0.094, 0.05, 0.092, 0.092, 2.4], [1.34, k.SHOULDER.x + 0.006, 0, 0.088, 0.05, 0.088, 0.088, 2.4]])
	P("PauldronLame", L, F.uvs([[18, 1.430], [90, 1.420], [162, 1.430], [156, 1.378], [118, 1.352], [90, 1.342], [62, 1.352], [24, 1.378]]), "armor2", 0.007, {"under": true, "sink": 0.006})
	P("PauldronLameRed", L, F.uvs([[58, 1.402], [122, 1.402], [114, 1.372], [90, 1.358], [66, 1.372]]), "red", 0.0095, {"sink": 0.003, "fil": 0.003})


## The citizen's mantle over the shoulder: red cloth hanging off it in folds, gold at its hem, a triskelion on it.
func _mantle() -> void:
	var sx: float = f.mx
	var S: Vector3 = k.SHOULDER
	var at := func(a: float, t: float) -> Vector3:      # (a: degrees round it, 90 out; t: 0 the top .. 1 the hem)
		var ra := deg_to_rad(a)
		var th := lerpf(0.10, 1.40, minf(t / 0.62, 1.0))
		var dn := maxf(0.0, (t - 0.62) / 0.38)
		var fold := (0.0075 * cos(ra * 9.0) + 0.005 * cos(ra * 4.0 + 1.0)) * smoothstep(0.25, 1.0, t)
		var r := sin(th) * (1.0 + 0.10 * dn)
		var hem := 0.024 * sin(ra * 2.0 + 0.6) * dn
		return Vector3(S.x + 0.012 + sin(ra) * (0.110 * r + fold), -cos(ra) * (0.116 * r + fold), S.z + 0.012 + cos(th) * 0.096 - dn * 0.135 - hem)
	var inside := Vector3(S.x, 0, S.z - 0.08)
	var rows: Array = []
	for j in 9:
		rows.append(range(24).map(func(i):
			var p: Vector3 = at.call(-18.0 + 216.0 * i / 23.0, j / 8.0)
			return Vector3(p.x * sx, p.y, p.z)))
	cloth("Mantle", rows, "coat", Vector3(inside.x * sx, 0, inside.z), 0.007, false, 1, "gold", "coat2")
	f.ball("PauldronBed", F.Ell.new(Vector3(S.x + 0.012, 0, S.z + 0.004), [0.094, 0.098, 0.1, 0.088, 0.1], 2.1, X), {"seg": 14, "nv": 8, "mat": "coat2", "dip": func(d: Vector3) -> float: return 0.05 * smoothstep(-0.1, -0.8, d.x)})
	var m := 1.0 / 0.0020       # (degrees a metre at its widest)
	var face := func(u: float, v: float) -> Array:
		var g := func(uu: float, vv: float) -> Vector3: return at.call(90.0 + uu * sx * m, 0.52 - vv / 0.27)
		var q: Array = over(g, inside, 0.0036).call(u, v)
		return [Vector3(q[0].x * sx, q[0].y, q[0].z), Vector3(q[1].x * sx, q[1].y, q[1].z)]
	A.STYLE["pauldron"].call(face, 0.070, sx)


func _upper_parts() -> void:
	if A.STYLE.has("upper"):
		A.STYLE["upper"].call(_upper())
		return
	var T = _upper()
	var x: float = k.SHOULDER.x
	f.ball("Shoulder", F.Ell.new(k.SHOULDER, [0.068, 0.068, 0.068, 0.066, 0.07], 2.0, X), {"seg": 14, "nv": 8})
	f.core("UpperCore", T, 1.46, 1.215, {"inset": 0.008, "seg": 16, "nv": 5})
	P("UpperFront", T, F.uvs([[-44, 1.395], [0, 1.402], [38, 1.395], [42, 1.300], [22, 1.248], [-24, 1.248], [-46, 1.300]]), "armor2", 0.009)
	P("UpperOuter", T, F.uvs([[44, 1.392], [90, 1.400], [136, 1.392], [134, 1.300], [112, 1.256], [68, 1.256], [48, 1.300]]), "armor", 0.012)
	P("UpperRed", T, F.uvs([[70, 1.334], [110, 1.334], [106, 1.296], [90, 1.274], [74, 1.296]]), "red", 0.0145, {"sink": 0.004, "fil": 0.003})
	P("UpperBack", T, F.uvs([[142, 1.392], [180, 1.398], [222, 1.392], [218, 1.300], [198, 1.250], [160, 1.250], [140, 1.300]]), "armor2", 0.010)


func _fore_parts() -> void:
	var T = _fore()
	var x: float = k.SHOULDER.x
	var ez: float = k.SHOULDER.z - k.UPPER
	f.ball("Elbow", F.Ell.new(Vector3(x, 0, ez), [0.052, 0.053, 0.056, 0.053, 0.053], 2.0, X), {"seg": 12, "nv": 7})
	for s in [1.0, -1.0]:
		f.lathe("ElbowHub", Vector3(x + 0.044 * s, 0, ez), X * s, [[0.029, 0.0], [0.029, 0.010], [0.025, 0.014], [0.012, 0.014], [0.010, 0.010], [0.0, 0.010]], {"mat": "gold", "seg": 14})
	f.core("ForeCore", T, 1.205, 0.935, {"inset": 0.010, "seg": 16, "nv": 6})
	P("ElbowGuard", T, F.uvs([[136, 1.176], [160, 1.212], [180, 1.222], [200, 1.212], [224, 1.176], [208, 1.130], [152, 1.130]]), "armor", 0.016, {"sink": 0.016, "under": true})
	# the gauntlet: an outer shield with a lit arch, the inside and the back in two shells, a gold cuff
	P("Gauntlet", T, F.uvs([[40, 1.150], [70, 1.182], [112, 1.182], [138, 1.150], [134, 1.030], [118, 0.968], [62, 0.968], [44, 1.030]]), "armor", 0.014)
	P("GauntletFront", T, F.uvs([[36, 1.166], [0, 1.172], [-40, 1.166], [-52, 1.100], [-42, 0.968], [40, 0.968], [40, 1.030]]), "armor2", 0.010)
	P("GauntletBack", T, F.uvs([[144, 1.122], [180, 1.122], [224, 1.122], [230, 1.060], [216, 0.968], [124, 0.968], [139, 1.030]]), "armor2", 0.010)
	P("GauntletArch", T, F.uvs([[62, 1.108], [74, 1.146], [90, 1.158], [106, 1.146], [118, 1.108], [114, 0.998], [66, 0.998]]), "red", 0.0165, {"sink": 0.004, "fil": 0.003})
	P("GauntletIn", T, F.uvs([[72, 1.104], [80, 1.130], [90, 1.138], [100, 1.130], [108, 1.104], [104, 1.008], [76, 1.008]]), "paint", 0.0185, {"sink": 0.004, "fil": 0.002})
	f.panel("GauntletLight", T, F.uvs([[85, 1.106], [90, 1.116], [95, 1.106], [94, 1.022], [86, 1.022]]), {"mat": "glow", "h": 0.0205, "gap": 0.0, "r": 0.001, "fil": 0.001, "sink": 0.004})
	trim("WristCuff", T, F.uvs(range(0, 360, 18).map(func(a): return [a, 0.950])), 0.018, {"mat": "gold", "h": 0.009, "closed": true})


## The hand hangs from the wrist, its palm turned in: a knuckled back, three thick jointed fingers and a thumb.
func _hand_parts() -> void:
	var x: float = k.SHOULDER.x
	var wz: float = k.SHOULDER.z - k.UPPER - k.FORE
	var c := Vector3(x, -0.004, wz)
	f.pipe("Wrist", [c + Z * 0.022, c - Z * 0.014], 0.040, 0.038, {"mat": "joint", "seg": 12, "steps": 1})
	f.block("Palm", [[c - Z * 0.004, 0.020, 0.040], [c - Z * 0.036, 0.024, 0.050], [c - Z * 0.076, 0.021, 0.049]], {"mat": "joint", "rc": 0.010, "e": 0.005})
	f.block("HandBack", [[c + Vector3(0.026, 0, -0.002), 0.008, 0.038], [c + Vector3(0.030, 0, -0.034), 0.010, 0.049], [c + Vector3(0.026, 0, -0.070), 0.009, 0.048]], {"mat": "armor", "rc": 0.006, "e": 0.004})
	f.slab("HandRed", c + Vector3(0.0405, 0, -0.036), Y, Z, [[0, 0.022], [0.026, 0.0], [0, -0.024], [-0.026, 0.0]], 0.006, {"mat": "red"})
	for y in [-0.034, 0.0, 0.034]:
		f.ball("Knuckle", F.Ell.new(c + Vector3(0.018, y, -0.076), [0.016, 0.0155, 0.0155, 0.014, 0.014], 2.2, X), {"mat": "armor2", "seg": 8, "nv": 5})
	f.block("ThumbRoot", [[c + Vector3(-0.004, -0.044, -0.020), 0.017, 0.017], [c + Vector3(-0.010, -0.066, -0.052), 0.016, 0.016]], {"mat": "armor2", "rc": 0.006, "e": 0.004, "d": Vector3(0, 0.8, -0.5)})
	f.block("Thumb", [[c + Vector3(-0.011, -0.069, -0.058), 0.0145, 0.0145], [c + Vector3(-0.015, -0.080, -0.098), 0.0115, 0.0115]], {"mat": "armor", "rc": 0.006, "e": 0.004, "d": Vector3(0, 0.9, -0.3)})


func _finger_parts() -> void:
	var x: float = k.SHOULDER.x
	var wz: float = k.SHOULDER.z - k.UPPER - k.FORE
	for q in [[-0.038, 0.0], [-0.004, 0.006], [0.030, 0.0]]:
		var c := Vector3(x, float(q[0]), wz)
		var L: float = q[1]
		f.block("Finger", [[c + Vector3(0.004, 0, -0.070), 0.0165, 0.0150], [c + Vector3(0.003, 0, -0.106 - L), 0.0150, 0.0140]], {"mat": "armor", "rc": 0.006, "e": 0.004})
		f.block("FingerJoint", [[c + Vector3(0.001, 0, -0.100 - L), 0.0115, 0.0110], [c + Vector3(0.001, 0, -0.116 - L), 0.0115, 0.0110]], {"mat": "joint", "rc": 0.004, "e": 0.0})
		f.block("FingerTip", [[c + Vector3(0.002, 0, -0.111 - L), 0.0145, 0.0135], [c + Vector3(-0.002, 0, -0.142 - L), 0.0105, 0.0105]], {"mat": "armor2", "rc": 0.006, "e": 0.005})


# ---------------------------------------------------------------- the neck

func neck() -> void:
	f.mx = 1.0
	k.bone("head")
	var N = F.Cyl.new([[1.76, 0, 0.012, 0.062, 0.062, 0.060, 0.070, 2.2], [1.68, 0, 0.016, 0.058, 0.058, 0.056, 0.066, 2.2], [1.59, 0, 0.022, 0.066, 0.066, 0.060, 0.072, 2.2]])
	f.core("Neck", N, 1.76, 1.59, {"inset": 0.004, "seg": 18, "nv": 4})
	for z in [1.625, 1.660, 1.695]:
		trim("NeckRing", N, F.uvs(range(0, 360, 30).map(func(a): return [a, z])), 0.014, {"mat": "grey", "h": 0.004, "closed": true, "r": 0.004})
	both(func():
		for a in [40.0, 72.0, 104.0, 138.0]:
			var pts: Array = []
			for i in 4:
				var uv := Vector2(a, lerpf(1.745, 1.605, i / 3.0))
				pts.append(N.at(uv) + F.nrm(N, uv) * 0.005)
			f.pipe("NeckCord", pts, 0.0095, 0.0105, {"mat": "joint", "seg": 6, "steps": 1}))


# ---------------------------------------------------------------- a beast's head: the soldiers' (athenian.gd, spartan.gd ...)

## A place on the side of a head's form S (along()): q 0 its back .. 1 its tip, t -1 its underside .. 1 its top.
static func at_side(S, q: float, t: float) -> Vector2:
	var s0: float = S.secs[0][0]
	var s1: float = S.secs[S.secs.size() - 1][0]
	var s_ := lerpf(s0, s1, q)
	var c: PackedFloat32Array = S.sec(s_)
	return S.side(s_, -c[1] + t * (c[4] if t > 0 else c[5]))


static func sides(S, pts: Array) -> PackedVector2Array:
	return F.see(func(q: float, t: float) -> Vector2: return at_side(S, q, t), pts, true, 3)


## The point on S at q, t (its left), `h` off it.
static func spot(S, q: float, t: float, h := 0.0) -> Vector3:
	var uv := at_side(S, q, t)
	return S.at(uv) + F.nrm(S, uv) * h


## A skull and a jaw of ceramic plates over a dark frame. skull, jaw: along()'s stations; o: mat, mat2, frame (materials),
## h (the plates' height), brow (its plate's), eye ("slit" a lit slit under the brow, "round" an owl's, "none"), lit (its
## light), teeth ([count, from q, to q, size], []: none), lip (the material of the line over the teeth), smooth (few
## plates: an idol's). Returns [the skull's form, the jaw's].
func beast(skull: Array, jaw: Array, o := {}) -> Array:
	var S := along(skull)
	var J := along(jaw)
	var m: String = o.get("mat", "head")
	var m2: String = o.get("mat2", "head2")
	var fr: String = o.get("frame", "joint")
	var h: float = o.get("h", 0.012)
	var smooth: bool = o.get("smooth", false)
	var s0: float = skull[0][0]
	var s1: float = skull[-1][0]
	var j0: float = jaw[0][0]
	var j1: float = jaw[-1][0]
	f.mx = 1.0
	f.core("SkullFrame", S, s0 + 0.002, s1 - 0.002, {"inset": 0.0 if smooth else 0.006, "seg": 24, "nv": 9, "mat": m if smooth else fr})
	f.core("JawFrame", J, j0 + 0.002, j1 - 0.002, {"inset": 0.0 if smooth else 0.004, "seg": 18, "nv": 6, "mat": m2 if smooth else fr})
	var q := func(x: float) -> float: return lerpf(s0, s1, x)
	# the ends: a rounded nose and chin, the back of the skull closed round
	for e in [["Nose", skull[-1], 1.0, m, 0.022, 0.006], ["Chin", jaw[-1], 1.0, m2, 0.018, 0.004], ["Occiput", skull[0], -1.0, m if smooth else fr, 0.042, 0.0]]:
		var st: Array = e[1]
		var g: float = 0.0 if smooth else e[5]
		var dp: float = minf(e[4], float(st[2]) * 0.9)
		f.ball(e[0], F.Ell.new(Vector3(0, -float(st[0]) + 0.006 * float(e[2]), st[1]), [float(st[2]) + g, dp if e[2] > 0 else 0.02, 0.02 if e[2] > 0 else dp, float(st[3]) + g, float(st[4]) + g], 3.0, Vector3(0, 0, 1), Vector3(0, -1, 0)), {"mat": e[3], "seg": 20, "nv": 10})
	if not smooth:
		P("CrownPlate", S, F.uvs([[-40, q.call(0.05)], [40, q.call(0.05)], [42, q.call(0.30)], [32, q.call(0.50)], [0, q.call(0.55)], [-32, q.call(0.50)], [-42, q.call(0.30)]]), m, h)
		P("SnoutTop", S, F.uvs([[0, q.call(0.575)], [38, q.call(0.525)], [48, q.call(0.70)], [47, q.call(0.93)], [0, q.call(0.965)], [-47, q.call(0.93)], [-48, q.call(0.70)], [-38, q.call(0.525)]]), m, h, {"lift": func(p: Vector3) -> float: return 0.004 * exp(-pow(p.x / 0.016, 2.0))})
	both(func():
		if not smooth:
			P("Temple", S, sides(S, [[0.03, 0.60], [0.29, 0.62], [0.33, 0.24], [0.27, -0.06], [0.03, -0.06]]), m, h - 0.001)
			P("Cheek", S, sides(S, [[0.03, -0.13], [0.27, -0.13], [0.36, 0.08], [0.50, 0.02], [0.53, -0.62], [0.30, -0.90], [0.03, -0.84]]), m, h + 0.003)
			P("CheekFacet", S, sides(S, [[0.12, -0.26], [0.30, -0.24], [0.46, -0.16], [0.46, -0.50], [0.30, -0.66], [0.12, -0.60]]), m2, h + 0.0055, {"sink": 0.005, "fil": 0.005})
			P("SnoutSide", S, sides(S, [[0.555, 0.48], [0.75, 0.64], [0.745, -0.74], [0.555, -0.70], [0.525, -0.10]]), m, h)
			P("SnoutTip", S, sides(S, [[0.77, 0.64], [0.95, 0.62], [0.985, 0.10], [0.95, -0.62], [0.765, -0.74]]), m, h + 0.001)
			P("SnoutFacet", S, sides(S, [[0.59, 0.16], [0.71, 0.22], [0.71, -0.34], [0.60, -0.36]]), m2, h + 0.0028, {"sink": 0.005, "fil": 0.005})
			P("JawPlate", J, sides(J, [[0.08, 0.70], [0.50, 0.70], [0.48, -0.74], [0.08, -0.70]]), m2, h - 0.004)
			P("JawTip", J, sides(J, [[0.525, 0.70], [0.93, 0.70], [0.96, -0.30], [0.90, -0.74], [0.505, -0.74]]), m2, h - 0.004)
			f.panel("Nostril", S, sides(S, [[0.86, 0.74], [0.925, 0.70], [0.915, 0.54], [0.87, 0.58]]), {"mat": fr, "h": h + 0.0032, "gap": 0.0, "r": 0.001, "fil": 0.003, "step": 0.03, "lean": true})
		if o.get("brow", true):
			P("Brow", S, sides(S, [[0.08, 0.84], [0.32, 0.92], [0.50, 0.84], [0.585, 0.60], [0.56, 0.48], [0.44, 0.60], [0.30, 0.66], [0.08, 0.64]]), o.get("brow_mat", m), h + 0.010, {"under": true, "sink": h + 0.008, "r": 0.004})
		var lit: String = o.get("lit", "eye")
		if o.get("eye", "slit") == "slit":
			f.panel("EyeSocket", S, sides(S, [[0.32, 0.64], [0.45, 0.60], [0.57, 0.46], [0.51, 0.08], [0.37, 0.14]]), {"mat": fr, "h": h - 0.007, "gap": 0.0, "step": 0.03, "sink": 0.006, "lean": true})
			f.panel("Eye", S, sides(S, [[0.37, 0.50], [0.45, 0.49], [0.535, 0.38], [0.49, 0.22], [0.40, 0.26]]), {"mat": lit, "h": h - 0.002, "gap": 0.0, "r": 0.003, "fil": 0.004, "step": 0.03, "lean": true})
			f.panel("EyeHot", S, sides(S, [[0.42, 0.42], [0.46, 0.42], [0.495, 0.36], [0.475, 0.29], [0.43, 0.30]]), {"mat": "glow_y", "h": h, "gap": 0.0, "r": 0.001, "fil": 0.002, "step": 0.03, "sink": 0.004, "lean": true})
		elif o.get("eye", "") == "round":
			var uv := at_side(S, 0.42, 0.34)
			var n := F.nrm(S, uv)
			n = (n + Vector3(0, -0.45, 0.0)).normalized()
			var c: Vector3 = S.at(uv) - n * 0.004
			var r: float = o.get("eye_r", 0.026)
			f.lathe("EyeRing", c, n, [[r * 1.42, -0.014], [r * 1.42, 0.012], [r * 1.30, 0.019], [r * 1.10, 0.019], [r * 1.02, 0.013], [r * 1.02, 0.006]], {"mat": "gold", "seg": 24})
			f.lathe("EyeRim", c, n, [[r * 1.02, 0.008], [r * 0.96, 0.013], [r * 0.90, 0.010]], {"mat": fr, "seg": 24})
			f.lathe("Eye", c, n, [[r * 0.92, 0.009], [r * 0.76, 0.015], [r * 0.42, 0.018]], {"mat": lit, "seg": 24, "split": 0.0})
			f.lathe("EyePupil", c, n, [[r * 0.42, 0.017], [r * 0.38, 0.020], [0.0, 0.021]], {"mat": fr, "seg": 16})
		if o.get("hinge", true):
			var hc: Vector3 = spot(S, 0.12, -0.92, 0.004)
			f.lathe("Hinge", Vector3(hc.x - 0.006, hc.y, hc.z), X, [[0.034, -0.02], [0.034, 0.014], [0.030, 0.019], [0.020, 0.019], [0.018, 0.014], [0.010, 0.014], [0.008, 0.020], [0.0, 0.021]], {"mat": "gold", "seg": 18})
		if o.get("lip", "") != "":
			trim("Lip", S, F.see(func(a: float, t: float) -> Vector2: return at_side(S, a, t), [[0.16, -0.90], [0.40, -0.88], [0.70, -0.82], [0.95, -0.72]], false, 3), 0.006, {"mat": o["lip"], "h": h - 0.001})
		var te: Array = o.get("teeth", [])
		if not te.is_empty():
			var n: int = te[0]
			var up: Array = []
			var us: Array = []
			var lo: Array = []
			var ls: Array = []
			for i in n:
				var a := lerpf(te[1], te[2], float(i) / (n - 1))
				var p: Vector3 = S.at(at_side(S, a, -0.93))
				up.append(Vector3(p.x * f.mx, p.y, p.z))
				us.append(float(te[3]) * (1.0 + 0.22 * sin(i * 2.3)) * (0.75 + 0.5 * sin(PI * i / (n - 1.0))))
				if i > 0 and i < n - 1:
					var b := lerpf(te[1], te[2], (i + 0.5) / (n - 1))
					var sb := lerpf(s0, s1, b)
					var pj: Vector3 = J.at(at_side(J, clampf((sb - j0) / (j1 - j0), 0.0, 0.97), 0.92))
					lo.append(Vector3(pj.x * f.mx, pj.y, pj.z))
					ls.append(us[-1] * 0.7)
			A.teeth("Teeth", up, us, "tooth", {"sides": 5})
			A.teeth("TeethLow", lo, ls, "tooth", {"down": Vector3(0, 0, 1), "sides": 5}))
	return [S, J]


## Leaves of a wreath along a line on form S (chart points), out from it by turns.
func leaves(name: String, S, line: PackedVector2Array, n: int, size: float, h: float, mat := "gold") -> void:
	for i in n:
		var t := (i + 0.5) / n * (line.size() - 1)
		var j := mini(int(t), line.size() - 2)
		var uv: Vector2 = line[j].lerp(line[j + 1], t - j)
		var c: Vector3 = S.at(uv)
		var nn := F.nrm(S, uv)
		var dir: Vector3 = ((S.at(line[j + 1]) as Vector3) - (S.at(line[j]) as Vector3)).normalized()
		var sd := nn.cross(dir) * (1.0 if i % 2 else -1.0)
		var d := (dir * 0.75 + sd * 0.55 + nn * 0.22).normalized()
		var e := nn.cross(d).normalized()
		var up := d.cross(e)
		if up.dot(nn) < 0:
			up = -up
		var rings: Array = []
		for q in [[-0.05, 0.10], [0.25, 0.22], [0.55, 0.23], [0.85, 0.11], [1.0, 0.02]]:
			var b := c + nn * h + d * size * float(q[0]) + up * 0.004 * sin(PI * float(q[0]))
			var w: float = size * float(q[1])
			rings.append([b + e * w, b + up * 0.0045, b - e * w, b - up * 0.002])
		f._skin(name, rings, mat)


# ---------------------------------------------------------------- a long coat's cloth (pirate.gd, kilon.gd)

## The rings of a coat's tail: the arc a0..a1 (degrees round the body: 0 behind, 90 its left, 180 in front; an end may be
## [at the top, at the hem]) of the ellipse top [cx, cy, rx, ry, z] widening to hem. o: cols, rows, fold (m, how deep its
## folds are at the hem), folds (how many), phase, rag (Callable(u) -> m the hem hangs lower there), grow.
static func tail_rings(a0, a1, top: Array, hem: Array, o := {}) -> Array:
	var cols: int = o.get("cols", 30)
	var rows: int = o.get("rows", 10)
	var out: Array = []
	for j in rows + 1:
		var row: Array = []
		for i in cols + 1:
			row.append(tail_at(a0, a1, top, hem, float(i) / cols, float(j) / rows, o))
		out.append(row)
	return out


static func tail_at(a0, a1, top: Array, hem: Array, u: float, t: float, o := {}) -> Vector3:
	var A0: Array = a0 if a0 is Array else [a0, a0]
	var A1: Array = a1 if a1 is Array else [a1, a1]
	var fl := pow(maxf(t, 0.0), float(o.get("flare", 1.2)))
	var a := deg_to_rad(lerpf(lerpf(A0[0], A0[1], t), lerpf(A1[0], A1[1], t), u))
	# (the folds: narrow ridges between broader valleys, gathered at the belt, each a little its own way)
	var w: float = float(o.get("folds", 4.0)) * TAU * u + float(o.get("phase", 0.0)) + 0.35 * sin(TAU * u * 1.7)
	var ridge := pow(0.5 + 0.5 * cos(w), 1.7) - 0.38 + 0.18 * cos(w * 2.0 + 1.1)
	var d: float = float(o.get("fold", 0.03)) * ridge * smoothstep(-0.12, 0.75, t)
	if o.has("calm"):       # (smooth in its middle: a mark's painted there)
		d *= 1.0 - float(o["calm"]) * exp(-pow((u - 0.5) / 0.24, 4.0)) * exp(-pow((t - 0.42) / 0.36, 4.0))
	d += float(o.get("grow", 0.0))
	var rx: float = lerpf(top[2], hem[2], fl) + d
	var ry: float = lerpf(top[3], hem[3], fl) + d
	var z: float = lerpf(top[4], hem[4], t)
	if o.has("rag"):
		z -= float(o["rag"].call(u)) * pow(maxf(t, 0.0), 6.0)
	return Vector3(lerpf(top[0], hem[0], fl) + rx * sin(a), lerpf(top[1], hem[1], fl) + ry * cos(a), z)


## A pocket or pouch standing on a surface: at c, facing n: a stitched bag, its flap, a stud. w, h: its size.
func pocket(name: String, c: Vector3, n: Vector3, w: float, h: float, mat := "coat", rim := "gold", th := 0.024) -> void:
	n = n.normalized()
	var x := Z.cross(n).normalized()
	var y := n.cross(x)
	var box := func(hw: float, y0: float, y1: float, r: float) -> Array: return [[-hw, y1], [hw, y1], [hw, y0 + r], [hw - r, y0], [-hw + r, y0], [-hw, y0 + r]]
	f.slab(name, c + n * th * 0.5, x, y, box.call(w * 0.5, -h * 0.5, h * 0.5, 0.012), th, {"mat": mat, "r": 0.005})
	f.slab(name + "Pipe", c + n * th * 0.35, x, y, box.call(w * 0.5 + 0.004, -h * 0.5 - 0.004, h * 0.5 - 0.004, 0.014), 0.005, {"mat": rim})
	f.slab(name + "FlapPipe", c + n * (th + 0.004), x, y, [[-w * 0.5 - 0.007, h * 0.5 + 0.006], [w * 0.5 + 0.007, h * 0.5 + 0.006], [w * 0.5 + 0.007, h * 0.20], [0, h * 0.06], [-w * 0.5 - 0.007, h * 0.20]], 0.005, {"mat": rim, "r": 0.0015})
	f.slab(name + "Flap", c + n * (th + 0.005), x, y, [[-w * 0.5 - 0.003, h * 0.5 + 0.004], [w * 0.5 + 0.003, h * 0.5 + 0.004], [w * 0.5 + 0.003, h * 0.225], [0, h * 0.095], [-w * 0.5 - 0.003, h * 0.225]], 0.010, {"mat": mat, "r": 0.003})
	f.lathe(name + "Stud", c + n * (th + 0.010) + y * h * 0.19, n, [[0.008, -0.002], [0.007, 0.003], [0.0, 0.005]], {"mat": rim, "seg": 8})


## A buckled band round form S at height z: leather, stitched edges proud of it, a framed buckle at chart angle a.
func strap_belt(name: String, S, z: float, h: float, a: float, mat := "leather", metal := "gold") -> void:
	f.core(name, S, z + h * 0.5, z - h * 0.5, {"inset": -0.010, "seg": 36, "nv": 2, "mat": mat})
	for s in [1.0, -1.0]:
		trim(name + "Edge", S, F.uvs(range(0, 360, 15).map(func(q): return [q, z + s * h * 0.42])), 0.006, {"mat": mat, "h": 0.0145, "closed": true})
	buckle(name + "Buckle", S.at(Vector2(a, z)) + S.out(Vector2(a, z)) * 0.012, S.out(Vector2(a, z)), h * 1.5, h * 1.42, metal)


func buckle(name: String, c: Vector3, n: Vector3, w: float, h: float, metal := "gold", up := Z) -> void:
	n = n.normalized()
	var x := up.cross(n).normalized()
	var y := n.cross(x)
	var t := minf(w, h) * 0.17
	for s in [1.0, -1.0]:
		var a: Vector3 = c + x * (w * 0.5 - t * 0.5) * s
		var b: Vector3 = c + y * (h * 0.5 - t * 0.5) * s
		f.slab(name, a, x, y, [[-t * 0.5, -h * 0.5], [t * 0.5, -h * 0.5], [t * 0.5, h * 0.5], [-t * 0.5, h * 0.5]], 0.014, {"mat": metal, "r": 0.0025})
		f.slab(name, b, x, y, [[-w * 0.5 + t * 0.6, -t * 0.5], [w * 0.5 - t * 0.6, -t * 0.5], [w * 0.5 - t * 0.6, t * 0.5], [-w * 0.5 + t * 0.6, t * 0.5]], 0.012, {"mat": metal, "r": 0.0025})
	f.pipe(name + "Tongue", [c - x * w * 0.46 + n * 0.007, c + x * w * 0.42 + n * 0.008], 0.0050, 0.0035, {"mat": metal, "seg": 5, "steps": 1})


## A skull in the round, facing n (its crown toward up), s its half-width: the vault, the brow over deep sockets, the
## cheekbones, the nose's hole, a row of teeth.
func skull(name: String, c: Vector3, s: float, n := -Y, mat := "gold", up := Z) -> void:
	n = n.normalized()
	var x := up.cross(n).normalized()
	var y := n.cross(x)
	var at := func(a: float, b: float, e: float) -> Vector3: return c + (x * a + y * b + n * e) * s
	var rings: Array = []
	for q in [[1.22, 0.10, 0.12, -0.10], [1.12, 0.52, 0.60, -0.08], [0.86, 0.84, 0.92, -0.06], [0.50, 0.98, 1.02, -0.04], [0.18, 0.96, 0.98, 0.0], [-0.12, 0.86, 0.86, 0.06], [-0.40, 0.66, 0.68, 0.16], [-0.62, 0.46, 0.50, 0.26], [-0.95, 0.42, 0.42, 0.30], [-1.12, 0.32, 0.30, 0.28]]:
		var ring: Array = []
		for i in 14:
			var a := TAU * i / 14.0
			ring.append(at.call(cos(a) * q[1], q[0], q[3] + sin(a) * q[2]))
		rings.append(ring)
	f._skin(name, rings, mat)
	for sd in [1.0, -1.0]:
		f.lathe(name + "Socket", at.call(0.40 * sd, 0.10, 0.84), (n + x * 0.32 * sd).normalized(), [[0.30 * s, -0.08 * s], [0.30 * s, 0.06 * s], [0.25 * s, 0.09 * s], [0.0, 0.05 * s]], {"mat": "joint", "seg": 10})
		f.pipe(name + "Brow", [at.call(0.06 * sd, 0.34, 0.98), at.call(0.42 * sd, 0.46, 0.96), at.call(0.78 * sd, 0.24, 0.70)], 0.10 * s, 0.08 * s, {"mat": mat, "seg": 6, "steps": 2})
		f.pipe(name + "Cheek", [at.call(0.16 * sd, -0.30, 0.86), at.call(0.50 * sd, -0.26, 0.76), at.call(0.84 * sd, -0.06, 0.40)], 0.11 * s, 0.08 * s, {"mat": mat, "seg": 6, "steps": 2})
	f.slab(name + "Nose", at.call(0, -0.22, 0.90), x, y, [[0, 0.18 * s], [0.12 * s, -0.12 * s], [-0.12 * s, -0.12 * s]], 0.10 * s, {"mat": "joint", "r": 0.001})
	for i in 5:
		var e := (i - 2) * 0.17
		f.pipe(name + "Tooth", [at.call(e, -0.60, 0.74 - absf(e) * 0.4), at.call(e, -0.98, 0.72 - absf(e) * 0.4)], 0.088 * s, 0.076 * s, {"mat": "tooth", "seg": 4, "steps": 1, "hint": n})


## A tentacle along pts: a tapering body, a row of suckers down its underside (toward `under`).
func tentacle(name: String, pts: Array, r0: float, r1: float, under: Vector3, n := 9) -> void:
	f.pipe(name, pts, r0, r1, {"mat": "cable", "seg": 9, "steps": 3, "hint": under})
	var m := pts.size()
	for i in n:
		var t := (i + 0.7) / (n + 0.6)
		var q := t * (m - 1)
		var j := mini(int(q), m - 2)
		var p := (pts[j] as Vector3).cubic_interpolate(pts[j + 1], pts[maxi(j - 1, 0)], pts[mini(j + 2, m - 1)], q - j)
		var d: Vector3 = ((pts[j + 1] as Vector3) - (pts[j] as Vector3)).normalized()
		var u := (under - d * under.dot(d)).normalized()
		var r := lerpf(r0, r1, t)
		f.lathe(name + "Sucker", p + u * r * 0.86, u, [[r * 0.46, -r * 0.1], [r * 0.46, r * 0.16], [0.0, r * 0.10]], {"mat": "sucker", "seg": 6})
