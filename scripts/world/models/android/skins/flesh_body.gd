extends RefCounted
## A muscled body of hide - the Minotaur's and the demon's: each limb one skin whose muscles are swellings of it (swell:
## round forms along the muscle's run, a crease where two meet), not balls stuck on; clawed hands, horns with rings, a
## shaggy mane. Made with the sculpting tools of the other characters (aut_forms.gd), in their space (its left +X, faces
## -Y, Z up), each side made as the left and mirrored (f.mx).
##
## m: the materials' names - hide, dark (the creases of the hands, the inside of a mouth), claw.

const F := preload("res://scripts/world/models/android/skins/aut_forms.gd")
const X := Vector3(1, 0, 0)
const Y := Vector3(0, 1, 0)
const Z := Vector3(0, 0, 1)
const HX := 0.112              # the thighs' middle
const SX := 0.240              # the arms' middle

# A muscle: [from, to, its half-width there and there, how far it stands out]
const TORSO := [
	[Vector3(0.070, -0.150, 1.468), Vector3(0.165, -0.120, 1.500), 0.086, 0.074, 0.032],      # the breast
	[Vector3(0.030, -0.100, 1.592), Vector3(0.170, -0.082, 1.588), 0.021, 0.020, 0.012],      # the collarbone
	[Vector3(0.026, -0.140, 1.352), Vector3(0.056, -0.135, 1.352), 0.034, 0.032, 0.015],      # the belly's rows
	[Vector3(0.026, -0.130, 1.290), Vector3(0.054, -0.125, 1.290), 0.034, 0.032, 0.017],
	[Vector3(0.026, -0.124, 1.226), Vector3(0.052, -0.118, 1.226), 0.034, 0.032, 0.017],
	[Vector3(0.026, -0.120, 1.160), Vector3(0.046, -0.114, 1.160), 0.036, 0.034, 0.014],
	[Vector3(0.128, -0.075, 1.130), Vector3(0.150, -0.055, 1.265), 0.052, 0.050, 0.015],      # the flank
	[Vector3(0.165, -0.092, 1.395), Vector3(0.140, -0.118, 1.372), 0.022, 0.018, 0.012],      # the ribs' teeth
	[Vector3(0.162, -0.084, 1.350), Vector3(0.136, -0.110, 1.326), 0.022, 0.018, 0.012],
	[Vector3(0.156, -0.074, 1.306), Vector3(0.130, -0.102, 1.284), 0.022, 0.018, 0.011],
	[Vector3(0.205, 0.060, 1.430), Vector3(0.120, 0.100, 1.215), 0.092, 0.050, 0.024],        # the back's wings
	[Vector3(0.030, 0.135, 1.360), Vector3(0.120, 0.080, 1.600), 0.066, 0.070, 0.022],        # the neck's
	[Vector3(0.125, 0.130, 1.465), Vector3(0.175, 0.100, 1.505), 0.062, 0.056, 0.018],        # the shoulder blade's
	[Vector3(0.036, 0.120, 1.070), Vector3(0.036, 0.135, 1.330), 0.036, 0.034, 0.016],        # along the spine
	[Vector3(0.075, 0.100, 0.985), Vector3(0.080, 0.105, 0.955), 0.088, 0.084, 0.026],        # the seat
]
const THIGH := [
	[Vector3(0.112, -0.115, 0.970), Vector3(0.108, -0.092, 0.690), 0.044, 0.038, 0.017],
	[Vector3(0.178, -0.070, 0.940), Vector3(0.150, -0.066, 0.670), 0.058, 0.044, 0.018],
	[Vector3(0.062, -0.070, 0.760), Vector3(0.066, -0.074, 0.625), 0.040, 0.044, 0.018],
	[Vector3(0.056, -0.020, 0.930), Vector3(0.060, -0.010, 0.780), 0.056, 0.040, 0.012],
	[Vector3(0.080, 0.100, 0.900), Vector3(0.078, 0.070, 0.650), 0.046, 0.036, 0.016],
	[Vector3(0.150, 0.090, 0.900), Vector3(0.146, 0.062, 0.650), 0.046, 0.036, 0.016],
]
const SHIN := [
	[Vector3(0.076, 0.075, 0.455), Vector3(0.090, 0.055, 0.320), 0.050, 0.036, 0.022],
	[Vector3(0.150, 0.066, 0.460), Vector3(0.136, 0.048, 0.345), 0.048, 0.034, 0.018],
	[Vector3(0.104, -0.070, 0.500), Vector3(0.108, -0.050, 0.200), 0.024, 0.018, 0.010],
	[Vector3(0.158, -0.036, 0.460), Vector3(0.138, -0.034, 0.280), 0.036, 0.024, 0.010],
]
const UPPER := [
	[Vector3(0.236, -0.078, 1.395), Vector3(0.238, -0.070, 1.270), 0.050, 0.042, 0.025],
	[Vector3(0.262, 0.075, 1.415), Vector3(0.250, 0.062, 1.285), 0.052, 0.040, 0.020],
	[Vector3(0.200, 0.066, 1.400), Vector3(0.215, 0.055, 1.300), 0.042, 0.034, 0.014],
	[Vector3(0.312, -0.010, 1.330), Vector3(0.300, -0.010, 1.240), 0.036, 0.030, 0.012],
]
const FORE := [
	[Vector3(0.300, -0.052, 1.200), Vector3(0.274, -0.050, 1.060), 0.044, 0.030, 0.018],
	[Vector3(0.200, -0.050, 1.170), Vector3(0.220, -0.040, 1.040), 0.044, 0.028, 0.014],
	[Vector3(0.296, 0.050, 1.170), Vector3(0.268, 0.040, 1.040), 0.040, 0.028, 0.013],
	[Vector3(0.212, 0.056, 1.170), Vector3(0.228, 0.040, 1.040), 0.040, 0.026, 0.012],
]
# The shoulder's three heads
const DELT := [
	[Vector3(0.262, -0.085, 1.545), Vector3(0.292, -0.066, 1.420), 0.052, 0.036, 0.013],
	[Vector3(0.310, 0.000, 1.560), Vector3(0.334, 0.000, 1.400), 0.050, 0.030, 0.014],
	[Vector3(0.262, 0.088, 1.540), Vector3(0.296, 0.066, 1.420), 0.052, 0.036, 0.013],
]

var k                          # the kit
var f                          # the sculpting tools
var m := {"hide": "hide", "dark": "hide2", "claw": "claw"}


func _init(kit, mats := {}, tools = null) -> void:
	k = kit
	f = tools if tools != null else F.new(k)      # (another body's: one side made at a time by both)
	m.merge(mats, true)


## How far the muscles `ms` lift the skin at p (either side of the body: as its left's).
static func swell(ms: Array, p: Vector3) -> float:
	var q := Vector3(absf(p.x), p.y, p.z)
	var best := 0.0
	for u in ms:
		var a: Vector3 = u[0]
		var ab: Vector3 = (u[1] as Vector3) - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		var d := q.distance_to(a + ab * t) / lerpf(u[2], u[3], t)
		if d < 1.0:
			best = maxf(best, float(u[4]) * pow(1.0 - d * d, 0.62))
	return best


static func over(ms: Array) -> Callable:
	return func(p: Vector3) -> float: return swell(ms, p)


func both(fn: Callable, b := "") -> void:
	for sx in [1.0, -1.0]:
		f.mx = sx
		if b != "":
			k.bone(b + (".L" if sx > 0 else ".R"))
		fn.call()
	f.mx = 1.0


# ---------------------------------------------------------------- the forms (their muscles not in them: plates go `h` proud of these)

static func torso_form():
	return F.Cyl.new([[1.70, 0, 0.034, 0.088, 0.088, 0.080, 0.100, 2.2], [1.625, 0, 0.026, 0.150, 0.150, 0.098, 0.130, 2.2],
		[1.560, 0, 0.012, 0.205, 0.205, 0.126, 0.148, 2.4], [1.480, 0, 0.002, 0.226, 0.226, 0.144, 0.150, 2.5],
		[1.400, 0, 0.0, 0.216, 0.216, 0.144, 0.144, 2.5], [1.310, 0, 0.0, 0.186, 0.186, 0.130, 0.128, 2.4],
		[1.220, 0, 0.002, 0.156, 0.156, 0.118, 0.110, 2.4], [1.140, 0, 0.004, 0.150, 0.150, 0.112, 0.106, 2.4],
		[1.050, 0, 0.004, 0.158, 0.158, 0.112, 0.114, 2.4], [0.980, 0, 0.004, 0.146, 0.146, 0.104, 0.112, 2.3],
		[0.920, 0, 0.004, 0.092, 0.092, 0.082, 0.092, 2.2], [0.880, 0, 0.004, 0.044, 0.044, 0.050, 0.056, 2.2]])


static func thigh_form():
	return F.Cyl.new([[1.04, HX, 0.0, 0.092, 0.060, 0.096, 0.100, 2.3], [0.955, HX, 0.0, 0.112, 0.080, 0.112, 0.110, 2.4],
		[0.860, HX, -0.002, 0.110, 0.086, 0.112, 0.104, 2.4], [0.750, HX, -0.002, 0.092, 0.078, 0.096, 0.086, 2.4],
		[0.650, HX, -0.002, 0.074, 0.070, 0.078, 0.070, 2.3], [0.575, HX, 0.0, 0.066, 0.064, 0.070, 0.066, 2.3], [0.525, HX, 0.002, 0.062, 0.060, 0.064, 0.062, 2.2]])


static func shin_form():
	return F.Cyl.new([[0.560, HX, 0.004, 0.060, 0.058, 0.060, 0.060, 2.2], [0.505, HX, 0.002, 0.066, 0.064, 0.068, 0.066, 2.3],
		[0.430, HX, 0.002, 0.070, 0.066, 0.068, 0.080, 2.4], [0.330, HX, 0.002, 0.060, 0.056, 0.060, 0.064, 2.4],
		[0.230, HX, 0.002, 0.046, 0.044, 0.050, 0.048, 2.3], [0.150, HX, 0.002, 0.043, 0.041, 0.048, 0.046, 2.2], [0.085, HX, 0.0, 0.048, 0.046, 0.054, 0.050, 2.2]])


static func upper_form():
	return F.Cyl.new([[1.50, SX, 0, 0.060, 0.056, 0.062, 0.066, 2.2], [1.40, SX, 0, 0.078, 0.062, 0.076, 0.080, 2.3],
		[1.31, SX, 0, 0.074, 0.060, 0.072, 0.074, 2.3], [1.23, SX, 0, 0.060, 0.054, 0.060, 0.062, 2.3], [1.175, SX, 0, 0.056, 0.052, 0.056, 0.058, 2.2]])


static func fore_form():
	return F.Cyl.new([[1.225, SX, 0, 0.056, 0.052, 0.058, 0.062, 2.2], [1.155, SX, 0, 0.080, 0.064, 0.074, 0.078, 2.4],
		[1.080, SX, 0, 0.074, 0.060, 0.068, 0.070, 2.4], [1.000, SX, 0, 0.056, 0.050, 0.054, 0.054, 2.3], [0.920, SX, 0, 0.046, 0.044, 0.050, 0.050, 2.2]])


static func cap_form():
	return F.Ell.new(Vector3(0.250, 0.0, 1.485), [0.098, 0.106, 0.108, 0.092, 0.118], 2.2, Vector3(1, -0.05, 0.15))


# ---------------------------------------------------------------- the body's skin

func torso() -> void:
	f.mx = 1.0
	var T = torso_form()
	k.bone("chest")
	f.core("ChestHide", T, 1.70, 1.250, {"seg": 52, "nv": 25, "mat": m["hide"], "lift": over(TORSO)})
	k.bone("spine")
	f.core("BellyHide", T, 1.262, 1.060, {"seg": 48, "nv": 12, "mat": m["hide"], "lift": over(TORSO)})
	k.bone("pelvis")
	f.core("HipsHide", T, 1.075, 0.880, {"seg": 36, "nv": 9, "mat": m["hide"], "lift": over(TORSO)})
	both(func():
		k.bone("chest")
		f.lathe("Nipple", Vector3(0.128, -0.166, 1.440), Vector3(0.35, -1, -0.1), [[0.012, -0.006], [0.010, 0.002], [0.0, 0.004]], {"mat": m["dark"], "seg": 8}))


func legs() -> void:
	both(func(): f.core("ThighHide", thigh_form(), 1.04, 0.526, {"seg": 28, "nv": 19, "mat": m["hide"], "lift": over(THIGH)}), "thigh")
	both(func():
		f.core("ShinHide", shin_form(), 0.558, 0.086, {"seg": 24, "nv": 17, "mat": m["hide"], "lift": over(SHIN)})
		f.ball("KneeCap", F.Ell.new(Vector3(HX, -0.036, 0.540), [0.044, 0.046, 0.05, 0.050, 0.052], 2.3, -Y), {"mat": m["hide"], "seg": 14, "nv": 8}), "shin")


func arms() -> void:
	var C = cap_form()
	both(func():
		f.ball("Shoulder", cap_form(), {"seg": 26, "nv": 16, "mat": m["hide"], "dip": func(d: Vector3) -> float: return -swell(DELT, C.ray(d))}), "upper")      # (the arm's own: a pauldron's plates alone are kept clear of the chest)
	both(func(): f.core("ArmHide", upper_form(), 1.50, 1.176, {"seg": 26, "nv": 15, "mat": m["hide"], "lift": over(UPPER)}), "upper")
	both(func():
		f.core("ForeHide", fore_form(), 1.224, 0.921, {"seg": 24, "nv": 14, "mat": m["hide"], "lift": over(FORE)})
		f.ball("Elbow", F.Ell.new(Vector3(SX, 0.020, 1.200), [0.048, 0.03, 0.050, 0.044, 0.044], 2.2, Y), {"mat": m["hide"], "seg": 12, "nv": 7}), "fore")
	both(hand, "hand")
	both(fingers, "fingers")


## The claw's length past a fingertip (0: blunt), set by the skin.
var claw := 0.045

const DIGITS := [[-0.040, 0.0, 0.0155], [-0.013, 0.008, 0.0165], [0.014, 0.005, 0.016], [0.039, -0.006, 0.0140]]      # (y, longer, half-thick)


func hand() -> void:
	var c := Vector3(SX - 0.004, -0.002, 0.93)
	f._skin("PalmHide", [[0.012, 0.040, 0.044], [-0.008, 0.036, 0.046], [-0.034, 0.034, 0.055], [-0.060, 0.032, 0.059], [-0.080, 0.026, 0.055], [-0.090, 0.016, 0.046]].map(func(q): return range(16).map(func(i):
		var a: float = TAU * i / 16.0
		var kn := 0.004 * maxf(0.0, cos(a)) * absf(sin(sin(a) * 6.3)) * smoothstep(0.0, -0.07, q[0])
		return c + Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.8) * (float(q[1]) + kn), signf(sin(a)) * pow(absf(sin(a)), 0.8) * float(q[2]), q[0]))), m["hide"])
	f.ball("ThumbBall", F.Ell.new(c + Vector3(-0.012, -0.044, -0.034), [0.024, 0.026, 0.026, 0.034, 0.034], 2.1, -Y), {"mat": m["hide"], "seg": 10, "nv": 6})
	digit("Thumb", [c + Vector3(-0.012, -0.056, -0.046), c + Vector3(-0.018, -0.080, -0.078), c + Vector3(-0.024, -0.084, -0.112)], 0.0175)


func fingers() -> void:
	var c := Vector3(SX - 0.004, -0.002, 0.93)
	for q in DIGITS:
		var y: float = q[0]
		var L: float = q[1]
		digit("Finger", [c + Vector3(0.008, y, -0.066), c + Vector3(0.010, y * 1.06, -0.106 - L), c + Vector3(0.000, y * 1.08, -0.142 - L * 1.4)], q[2])


## A finger or toe: thick at its knuckles, waisted between them, a claw out of its end.
func digit(name: String, pts: Array, r: float) -> void:
	var rings: Array = []
	var n := pts.size() - 1
	for i in n * 4 + 1:
		var t := i / 4.0
		var j := mini(int(t), n - 1)
		var p := (pts[j] as Vector3).cubic_interpolate(pts[j + 1], pts[maxi(j - 1, 0)], pts[mini(j + 2, n)], t - j)
		var d: Vector3 = ((pts[j + 1] as Vector3) - (pts[j] as Vector3)).normalized()
		var s := d.cross(Y if absf(d.y) < 0.8 else X).normalized()
		var u := s.cross(d)
		var rr := r * (1.0 - 0.10 * t) * (0.88 + 0.14 * absf(cos(PI * t))) * (0.72 if i == n * 4 else 1.0)
		rings.append(range(8).map(func(q): return p + (s * cos(TAU * (q + 0.5) / 8.0) + u * sin(TAU * (q + 0.5) / 8.0)) * rr))
	f._skin(name, rings, m["hide"])
	if claw > 0.0:
		var e: Vector3 = pts[n]
		var d := (e - (pts[n - 1] as Vector3)).normalized()
		var hook := (d - X * 0.55).normalized()
		spike(name + "Claw", [e - d * r * 0.9, e + d * claw * 0.45, e + d * claw * 0.45 + hook * claw * 0.62], r * 0.74, m["claw"], 7)


## A band of metal round a limb (form S, its muscles ms), between z0 and z1, h thick over the swell of it: rounded edges.
func band(name: String, S, ms: Array, z0: float, z1: float, h: float, mat := "gold", tilt := Callable()) -> void:
	var rings: Array = []
	for q in [[0.0, -0.4], [0.02, 0.55], [0.18, 1.0], [0.5, 1.0], [0.82, 1.0], [0.98, 0.55], [1.0, -0.4]]:
		rings.append(range(26).map(func(i):
			var a: float = 360.0 * i / 26.0
			var uv := Vector2(a, lerpf(z0, z1, q[0]) + (tilt.call(a) if tilt.is_valid() else 0.0))
			var p: Vector3 = S.at(uv)
			return p + F.nrm(S, uv) * (swell(ms, p) * 0.9 + h * float(q[1]))))
	f._skin(name, rings, mat)


# ---------------------------------------------------------------- horns, spikes, tufts

## A smooth curve through pts: n points a stretch.
static func curve(pts: Array, n: int) -> Array:
	var out: Array = []
	var e := pts.size() - 1
	for i in e:
		for j in n:
			out.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, e)], float(j) / n))
	out.append(pts[e])
	return out


## A pointed thing along pts, r thick at its root.
func spike(name: String, pts: Array, r: float, mat: String, seg := 6, steps := 2) -> void:
	f.pipe(name, pts, r, r * 0.05, {"mat": mat, "seg": seg, "steps": steps})


## A horn along pts, r0 at its root to a point: `rings` growth rings round it, fading toward the tip; keel: how far a
## ridge stands along its front.
func horn(name: String, pts: Array, r0: float, rings: int, mat := "horn", o := {}) -> void:
	var seg: int = o.get("seg", 14)
	var path := curve(pts, o.get("steps", 12))
	var n := path.size()
	var hint: Vector3 = o.get("hint", Vector3(0, -1, 0.2))
	var deep: float = o.get("deep", 0.10)
	var out: Array = []
	for i in n:
		var t := float(i) / (n - 1)
		var d: Vector3 = (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		var u := (hint - d * hint.dot(d)).normalized()
		var s := d.cross(u)
		var w := fposmod(t * rings, 1.0)
		var r := maxf(r0 * pow(1.0 - t, float(o.get("taper", 0.72))), 0.0008) * (1.0 + deep * (1.0 - smoothstep(0.55, 0.92, t)) * (pow(sin(PI * w), 0.6) - 0.6))
		out.append(range(seg).map(func(q):
			var a: float = TAU * q / seg
			return path[i] + (s * cos(a) + u * sin(a)) * r * (1.0 + float(o.get("keel", 0.0)) * pow(maxf(0.0, sin(a)), 6.0))))
	f._skin(name, out, mat)


## Locks of hair, all of a call one mesh: each [its root, the way it leaves, the way its end hangs, length, half-width] -
## a leaf in section, broad past its root, a point at its end.
func locks(name: String, ls: Array, mat: String) -> void:
	var bm = k.poly()
	for l in ls:
		var p: Vector3 = l[0]
		var d0: Vector3 = (l[1] as Vector3).normalized()
		var d1: Vector3 = (l[2] as Vector3).normalized()
		var L: float = l[3]
		var w: float = l[4]
		var face: Vector3 = (l[5] as Vector3).normalized() if l.size() > 5 else d0
		var base: int = bm.v.size()
		var N := 5
		for i in N:
			var t := float(i) / N
			var c := p + d0 * L * (t - 0.5 * t * t) + d1 * L * 0.5 * t * t
			var d := d0.lerp(d1, t).normalized()
			var s := d.cross(face).normalized()
			if s.length() < 0.1:
				s = d.cross(X).normalized()
			var u := s.cross(d)
			var r: float = w * [0.62, 0.96, 1.0, 0.80, 0.46][i]
			for q in [[1.0, 0.0], [0.45, 0.42], [-0.45, 0.42], [-1.0, 0.0], [0.0, -0.42]]:
				bm.add_vert(c + s * r * float(q[0]) + u * r * float(q[1]))
		var tip: int = bm.add_vert(p + d0 * L * 0.5 + d1 * L * 0.5)
		for i in N - 1:
			for q in 5:
				var q2 := (q + 1) % 5
				bm.add_face(PackedInt32Array([base + i * 5 + q, base + i * 5 + q2, base + (i + 1) * 5 + q2, base + (i + 1) * 5 + q]))
		for q in 5:
			bm.add_face(PackedInt32Array([base + (N - 1) * 5 + q, base + (N - 1) * 5 + (q + 1) % 5, tip]))
		bm.add_face(PackedInt32Array([base + 4, base + 3, base + 2, base + 1, base]))
	bm.recalc_face_normals()
	bm.mark_sharp_by_angle(48.0)
	f.emit(name, bm, mat)
