extends RefCounted
## A demon of the deep places: a hulking muscled body, its hide black-red and split with the fire inside it (glowing
## clefts branching over the breast, the arms, the thighs), great ridged horns sweeping back and round from its brow, a
## crown of smaller ones, a snarling fanged face with eyes of fire, clawed hands and feet, bat's wings half folded on its
## back (bones, fingers and the skin between them), a spined tail with a barb (its own bone, swinging with its stride),
## plates of black horn on its shoulders, arms, shins and belly. Photoreal (the kit's PBR).
##
## Its muscles, hands and horns: flesh_body.gd (the Minotaur's too); its plates: people_body.gd over minoan.gd's makers.

const Pirate := preload("res://scripts/world/models/android/skins/pirate.gd")
const Minoan := preload("res://scripts/world/models/android/skins/minoan.gd")
const PeopleBody := preload("res://scripts/world/models/android/skins/people_body.gd")
const FleshBody := preload("res://scripts/world/models/android/skins/flesh_body.gd")
const F := preload("res://scripts/world/models/android/skins/aut_forms.gd")
const Y := Vector3(0, 1, 0)
const Z := Vector3(0, 0, 1)

var k                       # the kit (kit.gd) of the build under way
var pirate = Pirate.new()

var GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
var GUN_HAND_L := Vector3(0.0, 0.26, -0.03)
var GUN_FOLD := {}
var POD := {}
var GEAR := {}

# The tail: from the pelvis, down and back (the pirate's coat-tail solver swings it).
var EXTRA_BONES := {
	"coat.B": {"parent": "pelvis", "head": Vector3(0.0, 0.12, 1.0), "dir": Vector3(0, 0.5, -0.86), "hint": Vector3(0, -1, 0), "length": 0.8},
}


## (tail_solver = pirate.tail_solver.) The tail is ONE bone - not a chain - and the Python's drape_chain looked it up in
## chains() (chains of two bones or more): it would have failed there. Here such a bone follows its parent rigidly (the
## solve's own fallback for an extra bone without a solver).
func tail_solver(name: String, P: Dictionary, mats: Dictionary, rig) -> Transform3D:
	if rig.chains().has(name):
		return pirate.tail_solver(name, P, mats, rig)
	return (mats["pelvis"] as Transform3D) * ((rig.REST["pelvis"] as Transform3D).affine_inverse() * (rig.REST[name] as Transform3D))


func materials(kit = null) -> void:
	if kit != null:
		k = kit
	k.M.merge({
		"armor": k.mat_toon("DEM_Hide", "#3a0f0c", {"shade": 0.6}),
		"armor2": k.mat_toon("DEM_HideDark", "#1a0706", {"shade": 0.6}),
		"joint": k.mat_toon("DEM_Joint", "#120504", {"shade": 0.6}),
		"horn": k.mat_toon("DEM_Horn", "#1b1512", {"shade": 0.6, "hi": 0.1}),
		"horn2": k.mat_toon("DEM_HornPale", "#6d5a48", {"shade": 0.6, "hi": 0.1}),
		"claw": k.mat_toon("DEM_Claw", "#141110", {"shade": 0.6, "hi": 0.1}),
		"tooth": k.mat_toon("DEM_ToothBone", "#c9b48c", {"shade": 0.6}),
		"wing": k.mat_toon("DEM_Wing", "#4a120e", {"shade": 0.6}),
		"glow": k.mat_glow("DEM_Glow", "#ff4a0c", 1.7),
		"glow_y": k.mat_glow("DEM_GlowHot", "#ffc258", 1.9),
		"eye": k.mat_glow("DEM_Eye", "#ff9a18", 2.2),
		"ink": k.mat_outline(),
	}, true)
	k.M["gold"] = k.M["horn"]


var mn = Minoan.new()       # the makers
var L                       # flesh_body.gd: its hide
var B                       # people_body.gd: plates
var f                       # the sculpting tools


## A cleft in the hide with the fire showing: along `line` (chart points) on form S over its muscles ms, w wide in its
## middle, its lips of dark hide raised either side.
func cleft(S, ms: Array, line: Array, w: float) -> void:
	var uv := F.uvs(line)
	var pts := PackedVector2Array()
	for i in uv.size() - 1:       # (jagged: each stretch broken once more)
		pts.append(uv[i])
		var d := uv[i + 1] - uv[i]
		var m: Vector2 = F._metric(S, uv[i])
		var o := (d * m).orthogonal() / m
		pts.append(uv[i] + d * 0.36 + o * 0.16)
		pts.append(uv[i] + d * 0.66 - o * 0.12)
	pts.append(uv[uv.size() - 1])
	var lift := FleshBody.over(ms)
	var wide := func(t: float) -> float: return maxf(0.0008, pow(sin(PI * clampf(t, 0.03, 0.97)), 0.7))
	f.paint("CleftLip", S, pts, func(t: float) -> float: return wide.call(t) * w * 2.3 + 0.002, {"h": 0.0018, "lift": lift, "mat": "armor2", "across": 3})
	f.paint("Cleft", S, pts, func(t: float) -> float: return wide.call(t) * w, {"h": 0.0034, "lift": lift, "mat": "glow", "across": 2})
	f.paint("CleftHot", S, pts, func(t: float) -> float: return wide.call(t) * w * 0.36, {"h": 0.0044, "lift": lift, "mat": "glow_y", "across": 1})


# ---------------------------------------------------------------- the legs

func legs() -> void:
	L.legs()
	var hx: float = FleshBody.HX
	B.both(func():
		var T = L.thigh_form()
		cleft(T, FleshBody.THIGH, [[34, 0.97], [40, 0.90], [28, 0.83], [34, 0.75], [24, 0.68]], 0.011)
		cleft(T, FleshBody.THIGH, [[40, 0.90], [66, 0.86], [84, 0.88]], 0.008)
		cleft(T, FleshBody.THIGH, [[34, 0.75], [58, 0.71], [74, 0.66]], 0.007)
		for i in 3:
			var c: Vector3 = T.at(Vector2(92, 0.93 - i * 0.075))
			L.spike("ThighSpine", [c + Vector3(0.004, 0, 0), c + Vector3(0.030, 0.012, 0.016), c + Vector3(0.050 - i * 0.008, 0.036, 0.046)], 0.017 - i * 0.002, "horn", 7), "thigh")
	B.both(func():
		var G = L.shin_form().grown(0.008)
		B.P("ShinPlate", G, F.see(G.f, [[hx, 0.505], [hx + 0.044, 0.465], [hx + 0.050, 0.350], [hx + 0.034, 0.190], [hx, 0.150], [hx - 0.034, 0.190], [hx - 0.046, 0.350], [hx - 0.040, 0.465]]), "horn", 0.012, {"sink": 0.018, "lift": func(p: Vector3) -> float: return 0.016 * exp(-pow((p.x - hx) / 0.014, 2.0)), "step": 0.03})
		L.spike("KneeHorn", [Vector3(hx, -0.070, 0.530), Vector3(hx, -0.105, 0.552), Vector3(hx, -0.122, 0.602)], 0.026, "horn", 8, 3)
		cleft(L.shin_form(), FleshBody.SHIN, [[74, 0.46], [84, 0.40], [72, 0.33], [80, 0.25]], 0.008), "shin")
	B.both(func():
		# the foot: a pad, three long toes with talons, a spur behind
		f._skin("FootHide", [[0.052, 0.030, 0.034, 0.055], [0.020, 0.046, 0.050, 0.058], [-0.030, 0.054, 0.046, 0.050], [-0.075, 0.062, 0.036, 0.037], [-0.110, 0.060, 0.026, 0.027]].map(func(q): return range(16).map(func(i):
			var a: float = TAU * i / 16.0
			return Vector3(hx + signf(cos(a)) * pow(absf(cos(a)), 0.8) * float(q[1]), q[0], maxf(0.002, float(q[3]) + sin(a) * float(q[2]))))), "armor")
		f.ball("Ankle", F.Ell.new(Vector3(hx, 0.004, 0.092), [0.052, 0.058, 0.054, 0.034, 0.050], 2.2, -Y), {"mat": "armor", "seg": 14, "nv": 8})
		for s in [-1.0, 0.0, 1.0]:
			var p := Vector3(hx + s * 0.036, -0.092, 0.030)
			var dr := Vector3(s * 0.30, -1, 0).normalized()
			L.claw = 0.0
			L.digit("Toe", [p, p + dr * 0.050 + Z * 0.004, p + dr * 0.092 - Z * 0.010], 0.0215)
			L.spike("Talon", [p + dr * 0.078 - Z * 0.004, p + dr * 0.122 + Z * 0.004, p + dr * 0.160 - Z * 0.026], 0.0150, "claw", 7)
		L.spike("Spur", [Vector3(hx, 0.050, 0.050), Vector3(hx, 0.090, 0.050), Vector3(hx, 0.118, 0.014)], 0.016, "claw", 7), "foot")


# ---------------------------------------------------------------- the body

func body() -> void:
	L.torso()
	var T = L.torso_form()
	k.bone("chest")
	B.both(func():
		# the fire: up the middle of the breast, out over each side of it, round under it, over the back
		cleft(T, FleshBody.TORSO, [[4, 1.37], [9, 1.43], [3, 1.49], [12, 1.55]], 0.014)
		cleft(T, FleshBody.TORSO, [[9, 1.43], [26, 1.455], [40, 1.435], [58, 1.46]], 0.011)
		cleft(T, FleshBody.TORSO, [[26, 1.455], [32, 1.51], [46, 1.54]], 0.008)
		cleft(T, FleshBody.TORSO, [[58, 1.40], [66, 1.35], [58, 1.29]], 0.009)
		cleft(T, FleshBody.TORSO, [[150, 1.52], [140, 1.45], [150, 1.38], [142, 1.30]], 0.010)
		L.horn("ChestHorn", [Vector3(0.170, -0.090, 1.560), Vector3(0.182, -0.128, 1.590), Vector3(0.184, -0.146, 1.640)], 0.020, 4, "horn", {"steps": 4, "seg": 8}))
	k.bone("spine")
	f.mx = 1.0
	# (plates of horn down the belly, each under the one above)
	for i in 3:
		var z := 1.275 - i * 0.062
		B.P("BellyPlate", T, F.see(T.f, F.sym([[0.0, z + 0.026], [0.052 - i * 0.006, z + 0.034], [0.066 - i * 0.006, z + 0.004], [0.036, z - 0.028], [0.0, z - 0.040]])), "horn", 0.026 - i * 0.001, {"under": true, "sink": 0.024, "r": 0.004, "lift": func(p: Vector3) -> float: return 0.006 * exp(-pow(p.x / 0.012, 2.0))})
	# spines down its back
	for i in 8:
		var z := 1.66 - i * 0.072
		k.bone("chest" if z > 1.25 else "spine")
		var y: float = T.at(Vector2(180, z)).y
		var h := 0.085 - 0.007 * absf(i - 1.5)
		L.spike("BackSpine", [Vector3(0, y - 0.010, z), Vector3(0, y + h * 0.55, z + 0.012), Vector3(0, y + h, z - 0.030)], 0.022, "horn", 6)
	k.bone("pelvis")
	# the loins: a belt of horn and bone, hide hanging in tatters
	f.mx = 1.0
	var W = F.Cyl.new([[1.13, 0, 0.004, 0.164, 0.164, 0.128, 0.120, 2.4], [1.06, 0, 0.004, 0.172, 0.172, 0.130, 0.130, 2.4], [1.00, 0, 0.004, 0.182, 0.182, 0.142, 0.140, 2.4]])
	f.core("Girdle", W, 1.088, 1.040, {"seg": 32, "nv": 3, "mat": "armor2"})
	for i in 15:
		var a: float = i * 24.0
		if i == 0:
			continue
		var p: Vector3 = W.at(Vector2(a, 1.064))
		var n := F.nrm(W, Vector2(a, 1.064))
		L.spike("GirdleTooth", [p - n * 0.006 + Z * 0.020, p + n * 0.016, p + n * 0.010 - Z * 0.046], 0.016, "horn2", 6)
	B.skull("GirdleSkull", Vector3(0, -0.146, 1.066), 0.042, Vector3(0, -1, 0.05), "horn2")
	for s in [1.0, -1.0]:
		L.horn("SkullHorn", [Vector3(0.032 * s, -0.146, 1.096), Vector3(0.068 * s, -0.150, 1.108), Vector3(0.086 * s, -0.158, 1.140)], 0.014, 5, "horn", {"steps": 5, "seg": 8})
	for spec in [[-1.0, 0.098, 0.70], [1.0, 0.092, 0.78]]:
		var s: float = spec[0]
		var w: float = spec[1]
		var rows: Array = []
		for j in 8:
			var t := j / 7.0
			rows.append(range(15).map(func(i):
				var u: float = i / 7.0 - 1.0
				var rag := (0.05 * absf(sin(i * 2.3)) + 0.05 * absf(sin(i * 1.1 + 0.5))) * pow(t, 4.0)
				return Vector3(u * w * (1.0 - 0.12 * t), s * (0.134 + 0.034 * sqrt(t) - 0.012 * u * u + 0.007 * t * cos(u * 9.0)), lerpf(1.060, spec[2], t) - rag)))
		B.cloth("LoinHide", rows, "armor2", Vector3(0, 0, 0.9), 0.007)


# ---------------------------------------------------------------- the wings

## Half folded: an arm up and out to a hooked wrist, three fingers down from it, the skin hung between them in
## scallops, ribbed, ragged at its edge.
func wings() -> void:
	k.bone("chest")
	B.both(func():
		var root := Vector3(0.085, 0.130, 1.500)
		var elbow := Vector3(0.250, 0.270, 1.640)
		var wrist := Vector3(0.400, 0.250, 2.050)
		f.pipe("WingArm", [root, Vector3(0.150, 0.215, 1.540), elbow], 0.040, 0.030, {"mat": "armor", "seg": 10, "steps": 4})
		f.ball("WingElbow", F.Ell.new(elbow, [0.036, 0.036, 0.036, 0.036, 0.036], 2.0, Y), {"mat": "armor", "seg": 10, "nv": 7})
		f.pipe("WingFore", [elbow, elbow.lerp(wrist, 0.45) + Vector3(0.030, 0.012, 0), wrist], 0.030, 0.021, {"mat": "armor", "seg": 10, "steps": 4})
		f.ball("WingWrist", F.Ell.new(wrist, [0.027, 0.027, 0.027, 0.027, 0.027], 2.0, Y), {"mat": "armor", "seg": 10, "nv": 6})
		L.horn("WingHook", [wrist + Vector3(-0.004, -0.004, 0.010), wrist + Vector3(-0.010, -0.050, 0.070), wrist + Vector3(-0.012, -0.050, 0.140)], 0.022, 5, "horn", {"steps": 6, "seg": 9})
		var tips := [Vector3(0.690, 0.330, 1.180), Vector3(0.520, 0.390, 0.860), Vector3(0.310, 0.370, 0.780)]
		var bows := [Vector3(0.120, 0.020, 0.10), Vector3(0.060, 0.030, 0.02), Vector3(0.010, 0.030, 0.0)]
		var fing: Array = []
		for i in 3:
			var mid: Vector3 = wrist.lerp(tips[i], 0.42) + bows[i]
			var path := FleshBody.curve([wrist, mid, tips[i]], 6)
			fing.append(path)
			f.pipe("WingFinger", [wrist, mid, tips[i]], 0.0155, 0.0045, {"mat": "armor2", "seg": 7, "steps": 5})
			L.spike("WingClaw", [tips[i] - (tips[i] - mid).normalized() * 0.01, tips[i] + Vector3(0.006, -0.006, -0.050)], 0.008, "horn", 6, 1)
		# (the last panel runs in to the back, under the arm)
		fing.append(FleshBody.curve([elbow, Vector3(0.150, 0.230, 1.380), Vector3(0.090, 0.180, 1.180)], 6))
		for g in 3:
			var a: Array = fing[g]
			var b: Array = fing[g + 1]
			var rows: Array = []
			var m := 12
			for j in m + 1:
				var t := float(j) / m
				var pa: Vector3 = _along(a, t)
				var pb: Vector3 = _along(b, t)
				rows.append(range(11).map(func(i):
					var u: float = i / 10.0
					var bow: float = sin(PI * u)
					var p := pa.lerp(pb, u)
					# (its edge scalloped up between the fingers and torn; the skin bellied back, creased along)
					p += (pa.lerp(pb, 0.5) - p) * 0.0 + Vector3(0, 0.030 * bow * (0.3 + t), 0)
					p.y += 0.005 * sin(u * 24.0) * bow * t
					var up := (_along(a, maxf(0.0, t - 0.16)).lerp(_along(b, maxf(0.0, t - 0.16)), u) - p)
					p += up * bow * pow(t, 5.0) * (1.0 + 0.35 * sin(i * 2.7 + g))
					return Vector3(p.x * f.mx, p.y, p.z)))
			var c := Vector3(0, -2.0, 1.4)
			var mx: float = f.mx
			f.mx = 1.0
			B.cloth("WingSkin", rows, "wing", c, 0.005)
			f.mx = mx
		pass)


static func _along(p: Array, t: float) -> Vector3:
	var x := clampf(t, 0.0, 1.0) * (p.size() - 1)
	var i := mini(int(x), p.size() - 2)
	return (p[i] as Vector3).lerp(p[i + 1], x - i)


# ---------------------------------------------------------------- the head

const SKULL := [[1.905, 0, 0.030, 0.030, 0.030, 0.030, 0.034, 2.1], [1.888, 0, 0.022, 0.064, 0.064, 0.066, 0.076, 2.2], [1.840, 0, 0.012, 0.086, 0.086, 0.092, 0.102, 2.4],
	[1.785, 0, 0.004, 0.088, 0.088, 0.098, 0.104, 2.5], [1.735, 0, -0.004, 0.080, 0.080, 0.098, 0.094, 2.5], [1.690, 0, -0.012, 0.068, 0.068, 0.096, 0.076, 2.4], [1.640, 0, -0.018, 0.048, 0.048, 0.078, 0.052, 2.3], [1.622, 0, -0.022, 0.026, 0.026, 0.050, 0.030, 2.2]]
# (the face's forms on its left: the brow, the cheekbone, the jaw's muscle, the muzzle, the chin)
const FACE := [
	[Vector3(0.016, -0.110, 1.812), Vector3(0.076, -0.070, 1.842), 0.026, 0.026, 0.024],
	[Vector3(0.050, -0.090, 1.748), Vector3(0.088, -0.020, 1.775), 0.026, 0.030, 0.016],
	[Vector3(0.072, -0.030, 1.715), Vector3(0.060, -0.050, 1.665), 0.032, 0.026, 0.012],
	[Vector3(0.000, -0.112, 1.735), Vector3(0.030, -0.100, 1.728), 0.034, 0.028, 0.026],
	[Vector3(0.000, -0.095, 1.640), Vector3(0.014, -0.092, 1.640), 0.026, 0.024, 0.014]]


func head() -> void:
	k.bone("head")
	f.mx = 1.0
	var S = F.Cyl.new(SKULL)
	var lift := FleshBody.over(FACE)
	f._skin("NeckHide", [[1.58, 0.034, 0.124, 0.118], [1.64, 0.020, 0.104, 0.104], [1.70, 0.010, 0.088, 0.092], [1.76, 0.008, 0.076, 0.084]].map(func(q): return range(18).map(func(i):
		var a: float = TAU * i / 18.0
		return Vector3(cos(a) * float(q[2]), float(q[1]) + sin(a) * float(q[3]), q[0]))), "armor")
	f.core("SkullHide", S, 1.904, 1.623, {"seg": 34, "nv": 26, "mat": "armor", "lift": lift})
	# the maw: a snarl, dark, the fire low in it, fangs above and below
	f.panel("Maw", S, F.see(S.f, F.sym([[0.0, 1.702], [0.030, 1.708], [0.056, 1.722], [0.050, 1.690], [0.028, 1.668], [0.0, 1.664]])), {"mat": "joint", "h": 0.020, "gap": 0.0, "r": 0.003, "fil": 0.004, "step": 0.024, "sink": 0.02, "lean": true})
	f.panel("MawFire", S, F.see(S.f, F.sym([[0.0, 1.692], [0.026, 1.697], [0.040, 1.700], [0.026, 1.680], [0.0, 1.676]])), {"mat": "glow", "h": 0.0215, "gap": 0.0, "r": 0.001, "fil": 0.003, "step": 0.03, "sink": 0.004, "lean": true})
	B.both(func():
		var lip := func(pts: Array, h: float) -> Array: return pts.map(func(q):
			var uv: Vector2 = S.f(q[0], q[1])
			return S.at(uv) + F.nrm(S, uv) * h)
		f.pipe("LipUp", lip.call([[0.0, 1.708], [0.030, 1.714], [0.058, 1.728]], 0.021), 0.0085, 0.0060, {"mat": "armor2", "seg": 7, "steps": 3})
		f.pipe("LipLow", lip.call([[0.0, 1.660], [0.028, 1.664], [0.052, 1.688], [0.060, 1.724]], 0.018), 0.0085, 0.0055, {"mat": "armor2", "seg": 7, "steps": 3})
		for q in [[0.007, 1.708, 0.018, 0.0050], [0.021, 1.711, 0.034, 0.0070], [0.034, 1.715, 0.020, 0.0050], [0.045, 1.720, 0.016, 0.0044]]:
			var p: Vector3 = lip.call([[q[0], q[1]]], 0.022)[0]
			L.spike("Fang", [p, p + Vector3(0, -0.003, -float(q[2]) * 0.6), p + Vector3(0, 0.003, -float(q[2]))], q[3], "tooth", 6, 1)
		for q in [[0.013, 1.664, 0.016, 0.0048], [0.029, 1.670, 0.030, 0.0064], [0.042, 1.682, 0.016, 0.0044]]:
			var p: Vector3 = lip.call([[q[0], q[1]]], 0.020)[0]
			L.spike("FangLow", [p, p + Vector3(0, -0.004, float(q[2]) * 0.6), p + Vector3(0, 0.001, q[2])], q[3], "tooth", 6, 1)
		# the nose: two slits under a flat ridge
		f.panel("NoseSlit", S, F.see(S.f, [[0.006, 1.762], [0.016, 1.757], [0.021, 1.742], [0.010, 1.744]]), {"mat": "joint", "h": 0.0270, "gap": 0.0, "r": 0.001, "fil": 0.002, "step": 0.03, "sink": 0.02, "lean": true})
		# the eyes: deep under the brow, slanted, burning
		f.panel("EyeSocket", S, F.see(S.f, [[0.018, 1.790], [0.044, 1.812], [0.070, 1.816], [0.072, 1.792], [0.050, 1.774], [0.024, 1.774]]), {"mat": "joint", "h": 0.0090, "gap": 0.0, "step": 0.03, "sink": 0.012, "lean": true})
		f.panel("Eye", S, F.see(S.f, [[0.023, 1.786], [0.046, 1.803], [0.066, 1.807], [0.062, 1.792], [0.044, 1.781], [0.028, 1.780]]), {"mat": "eye", "h": 0.0135, "gap": 0.0, "r": 0.003, "fil": 0.003, "step": 0.03, "lean": true})
		f.panel("EyeHot", S, F.see(S.f, [[0.036, 1.789], [0.048, 1.797], [0.058, 1.799], [0.054, 1.792], [0.044, 1.786]]), {"mat": "glow_y", "h": 0.0150, "gap": 0.0, "r": 0.001, "fil": 0.001, "step": 0.03, "sink": 0.004, "lean": true})
		B.P("BrowPlate", S, F.see(S.f, [[0.010, 1.812], [0.034, 1.826], [0.066, 1.838], [0.080, 1.830], [0.082, 1.852], [0.060, 1.870], [0.026, 1.862], [0.006, 1.838]]), "horn", 0.034, {"under": true, "sink": 0.034, "r": 0.004, "step": 0.024})
		cleft(S, FACE, [[62, 1.745], [54, 1.715], [62, 1.685]], 0.007)
		# the ears, long; the horns: back from the brow, down round and forward again at their points
		L.spike("Ear", [Vector3(0.082, 0.010, 1.775), Vector3(0.128, 0.036, 1.800), Vector3(0.176, 0.070, 1.846)], 0.024, "armor", 7, 3)
		L.horn("Horn", [Vector3(0.052, -0.050, 1.872), Vector3(0.100, -0.045, 1.945), Vector3(0.168, 0.020, 2.000), Vector3(0.222, 0.115, 1.985), Vector3(0.244, 0.175, 1.900), Vector3(0.246, 0.160, 1.810), Vector3(0.250, 0.095, 1.760), Vector3(0.268, 0.030, 1.768)], 0.043, 17, "horn", {"steps": 9, "deep": 0.16, "taper": 0.75, "keel": 0.18, "hint": Vector3(0.4, -0.2, 1)})
		L.horn("HornSmall", [Vector3(0.074, -0.004, 1.876), Vector3(0.110, 0.020, 1.925), Vector3(0.128, 0.062, 1.985)], 0.022, 6, "horn", {"steps": 6, "seg": 9})
		L.horn("JawHorn", [Vector3(0.070, -0.020, 1.690), Vector3(0.108, -0.026, 1.672), Vector3(0.134, -0.060, 1.676)], 0.017, 5, "horn", {"steps": 5, "seg": 8}))
	f.mx = 1.0
	for i in 4:
		var q := [[-0.052, 1.894, 0.055], [-0.006, 1.915, 0.075], [0.046, 1.905, 0.065], [0.092, 1.865, 0.055]][i] as Array
		L.spike("CrownSpine", [Vector3(0, q[0], float(q[1]) - 0.016), Vector3(0, float(q[0]) + 0.010, float(q[1]) + float(q[2]) * 0.5), Vector3(0, float(q[0]) + 0.034, float(q[1]) + float(q[2]))], 0.019, "horn", 6)
	L.spike("ChinSpine", [Vector3(0, -0.088, 1.640), Vector3(0, -0.112, 1.612), Vector3(0, -0.116, 1.572)], 0.017, "horn", 7)
	mn.grow("head", {"s": 1.12, "pivot": Vector3(0, 0.01, 1.66), "back": -0.03, "skip": ["NeckHide"]})      # (big, and thrust forward)


# ---------------------------------------------------------------- the arms

func arms() -> void:
	L.claw = 0.072
	L.arms()
	B.both(func():
		var U = L.upper_form()
		cleft(U, FleshBody.UPPER, [[26, 1.39], [36, 1.34], [24, 1.29], [34, 1.24]], 0.010)
		cleft(U, FleshBody.UPPER, [[36, 1.34], [62, 1.32], [80, 1.335]], 0.007), "upper")
	B.both(func():
		# the shoulder: plates of black horn, one over the next, three great spikes out of them
		var C = F.Ell.new(Vector3(0.268, 0.0, 1.490), [0.106, 0.110, 0.112, 0.100, 0.120], 2.3, Vector3(1, -0.05, 0.35))
		B.P("ShoulderPlate", C, F.uvs([[-0.72, 0.78], [0, 0.98], [0.72, 0.78], [0.94, 0.20], [0.50, 0.06], [0, 0.0], [-0.50, 0.06], [-0.94, 0.20]]), "horn", 0.020, {"under": true, "sink": 0.016, "r": 0.005})
		B.P("ShoulderPlate", C, F.uvs([[-0.92, 0.16], [-0.46, 0.08], [0, 0.04], [0.46, 0.08], [0.92, 0.16], [0.90, -0.36], [0.44, -0.52], [0, -0.60], [-0.44, -0.52], [-0.90, -0.36]]), "horn", 0.013, {"under": true, "sink": 0.012, "r": 0.005})
		for q in [[-0.52, 0.46, 0.12], [0.02, 0.60, 0.17], [0.54, 0.46, 0.13]]:
			var uv := Vector2(q[0], q[1])
			var p: Vector3 = C.at(uv)
			var n := F.nrm(C, uv)
			var h: float = q[2]
			L.horn("ShoulderHorn", [p, p + n * h * 0.5 + Z * 0.008, p + n * h * 0.8 + Z * h * 0.45], 0.029, 6, "horn", {"steps": 6, "seg": 9}), "pauldron")
	B.both(func():
		var V = L.fore_form().grown(0.006)
		B.P("ArmPlate", V, F.uvs([[62, 1.180], [118, 1.180], [124, 1.080], [108, 0.985], [90, 0.960], [72, 0.985], [56, 1.080]]), "horn", 0.014, {"sink": 0.018, "r": 0.004, "lift": func(p: Vector3) -> float: return 0.010 * exp(-pow(p.y / 0.014, 2.0))})
		for i in 3:
			var c: Vector3 = V.at(Vector2(128, 1.150 - i * 0.062)) 
			L.spike("ArmBlade", [c, c + Vector3(0.022, 0.040, 0.012), c + Vector3(0.026, 0.078 - i * 0.012, 0.046)], 0.018 - i * 0.002, "horn", 6)
		cleft(L.fore_form(), FleshBody.FORE, [[20, 1.17], [30, 1.12], [16, 1.06], [26, 1.00]], 0.009), "fore")


# ---------------------------------------------------------------- the tail

func tail() -> void:
	k.bone("coat.B")
	f.mx = 1.0
	var path := FleshBody.curve([Vector3(0, 0.075, 1.02), Vector3(0, 0.165, 0.930), Vector3(0, 0.235, 0.790), Vector3(0, 0.320, 0.640), Vector3(0, 0.450, 0.540), Vector3(0, 0.600, 0.535), Vector3(0, 0.730, 0.620)], 6)
	var n := path.size()
	var rings: Array = []
	for i in n:
		var t := float(i) / (n - 1)
		var d: Vector3 = (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		var s := Vector3(1, 0, 0)
		var u := s.cross(d)
		var r := lerpf(0.066, 0.012, pow(t, 0.75)) * (1.0 + 0.05 * (1 if i % 2 else -1))
		rings.append(range(12).map(func(q):
			var a: float = TAU * q / 12.0
			return path[i] + s * cos(a) * r + u * sin(a) * r))
		if i % 3 == 1 and i < n - 3:
			var up := -u if u.dot(Vector3(0, 0.5, 1)) < 0 else u
			L.spike("TailSpine", [path[i] + up * r * 0.7, path[i] + up * (r + 0.024), path[i] + up * (r + 0.040) + d * 0.026], 0.013 * (1.0 - 0.5 * t), "horn", 6, 1)
	f._skin("TailHide", rings, "armor")
	var e: Vector3 = path[n - 1]
	var d := (e - (path[n - 2] as Vector3)).normalized()
	var up := Vector3(1, 0, 0).cross(d)
	f.slab("Barb", e + d * 0.055, Vector3(1, 0, 0), d, [[0, 0.095], [0.026, 0.020], [0.052, -0.040], [0.016, -0.024], [0.0, -0.062], [-0.016, -0.024], [-0.052, -0.040], [-0.026, 0.020]], 0.020, {"mat": "horn", "r": 0.007})
	L.spike("BarbRidge", [e - d * 0.01, e + d * 0.06, e + d * 0.14], 0.015, "horn", 6)


func build(kit = null) -> void:
	if kit != null:
		k = kit
	pirate.k = k
	mn.k = k
	materials()
	B = PeopleBody.new(mn)
	f = B.f
	L = FleshBody.new(k, {"hide": "armor", "dark": "armor2", "claw": "claw"}, f)
	legs()
	body()
	wings()
	head()
	arms()
	tail()
	L = null
	B = null
	f = null
