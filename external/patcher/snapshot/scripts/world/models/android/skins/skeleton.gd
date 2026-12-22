extends RefCounted
## A skeleton warrior (the dungeons' and caves' dead): a man's bones, each its own true form - a skull with deep sockets
## and red embers in them, a hinged jaw, vertebrae with their spines, ribs curving round to the breastbone, blades and
## collarbones, the pelvis's wings, long bones with their heads, every joint of the fingers and toes - with an ember
## burning where its heart was; in the remains of a hoplite's panoply: a bronze helmet with cheek guards and a thinned
## horsehair crest, one shoulder's bronze lames on a strap, a studded belt over torn red cloth and what's left of its
## leather strips, greaves, a great round shield with a gorgon's skull on it, a leaf-bladed sword. Photoreal (the kit's
## PBR). Each part on one bone of the rig; a skin's interface as automaton.gd's.

const Minoan := preload("res://scripts/world/models/android/skins/minoan.gd")
const PeopleBody := preload("res://scripts/world/models/android/skins/people_body.gd")
const FleshBody := preload("res://scripts/world/models/android/skins/flesh_body.gd")
const F := preload("res://scripts/world/models/android/skins/aut_forms.gd")
const X := Vector3(1, 0, 0)
const Y := Vector3(0, 1, 0)
const Z := Vector3(0, 0, 1)

var k                       # the kit (kit.gd) of the build under way

const GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
const GUN_HAND_L := Vector3(0.0, 0.26, -0.03)
const GUN_FOLD := {}
const POD := {}
const GEAR := {}


func materials(kit = null) -> void:
	if kit != null:
		k = kit
	k.M.merge({
		"armor": k.mat_toon("SKL_Bone", "#a8956f", {"shade": 0.6}),
		"armor2": k.mat_toon("SKL_BoneDark", "#7a6849", {"shade": 0.6}),
		"joint": k.mat_toon("SKL_SocketHide", "#171109", {"shade": 0.6}),
		"tooth": k.mat_toon("SKL_ToothBone", "#bda97c", {"shade": 0.6}),
		"bronze": k.mat_toon("SKL_Bronze", "#7d5520", {"shade": 0.6}),
		"bronze2": k.mat_toon("SKL_BronzeDark", "#3f3018", {"shade": 0.6}),
		"red": k.mat_toon("SKL_ClothRed", "#4e0f0c", {"shade": 0.6}),
		"crest": k.mat_toon("SKL_ClothCrest", "#6c1310", {"shade": 0.6}),
		"leather": k.mat_toon("SKL_Leather", "#382417", {"shade": 0.6}),
		"glow": k.mat_glow("SKL_Eye", "#ff2a0c", 1.8),
		"glow_y": k.mat_glow("SKL_EyeHot", "#ffb060", 1.9),
		"iron": k.mat_toon("SKL_Gun", "#565a60", {"shade": 0.6}),
		"ink": k.mat_outline(),
	}, true)
	k.M["gold"] = k.M["bronze"]


var mn = Minoan.new()       # the makers
var B                       # people_body.gd: plates, cloth
var L                       # flesh_body.gd: spikes, horns, locks
var f                       # the sculpting tools


## A bone from a to b: prof [[how far along 0..1, half-width across, half-depth toward `front`, off to the side, off to the
## front]...] - its shaft and its heads, one skin.
func bone(name: String, a: Vector3, b: Vector3, prof: Array, front := Vector3(0, -1, 0), mat := "armor", seg := 10) -> void:
	var d := (b - a).normalized()
	var u := (front - d * front.dot(d)).normalized()
	var s := u.cross(d)
	if s.x < 0:
		s = -s
	var rings: Array = []
	for q in prof:
		var c := a.lerp(b, q[0])
		if q.size() > 3:
			c += s * float(q[3]) + u * float(q[4])
		rings.append(range(seg).map(func(i):
			var t: float = TAU * i / seg
			return c + s * cos(t) * float(q[1]) + u * sin(t) * float(q[2])))
	f._skin(name, rings, mat)


## A knuckle bone: waisted, a rounded head at each end.
func phalanx(name: String, a: Vector3, b: Vector3, r: float, mat := "armor") -> void:
	bone(name, a, b, [[0.0, r * 0.5, r * 0.5], [0.07, r * 1.05, r], [0.24, r * 0.80, r * 0.76], [0.5, r * 0.62, r * 0.60], [0.78, r * 0.78, r * 0.74], [0.93, r * 0.98, r * 0.94], [1.0, r * 0.5, r * 0.5]], Vector3(0, -1, 0.01), mat, 7)


# ---------------------------------------------------------------- the legs

func legs() -> void:
	B.both(func():
		var h := Vector3(0.098, 0.006, 0.985)
		f.ball("HipBall", F.Ell.new(h, [0.029, 0.029, 0.029, 0.029, 0.029], 2.0, -Y), {"mat": "armor", "seg": 12, "nv": 8})
		bone("FemurNeck", h, Vector3(0.142, 0.004, 0.945), [[0.0, 0.017, 0.018], [0.4, 0.0155, 0.017], [1.0, 0.022, 0.023]])
		f.ball("Trochanter", F.Ell.new(Vector3(0.146, 0.006, 0.950), [0.022, 0.026, 0.026, 0.034, 0.036], 2.2, X), {"mat": "armor", "seg": 11, "nv": 7})
		bone("Femur", Vector3(0.141, 0.004, 0.950), Vector3(0.105, -0.002, 0.545), [[0.0, 0.018, 0.018], [0.08, 0.025, 0.024], [0.22, 0.019, 0.019, 0.0, 0.004], [0.5, 0.0165, 0.0175, 0.0, 0.010], [0.74, 0.0175, 0.0180, 0.0, 0.006], [0.87, 0.027, 0.022], [0.94, 0.040, 0.030], [0.98, 0.040, 0.030], [1.0, 0.026, 0.018]], Vector3(0, -1, 0), "armor", 12)
		for s in [1.0, -1.0]:
			f.ball("Condyle", F.Ell.new(Vector3(0.105 + 0.021 * s, 0.006, 0.560), [0.020, 0.030, 0.032, 0.024, 0.024], 2.1, -Y), {"mat": "armor", "seg": 10, "nv": 6}), "thigh")
	B.both(func():
		f.ball("Kneecap", F.Ell.new(Vector3(0.105, -0.040, 0.555), [0.024, 0.014, 0.016, 0.025, 0.030], 2.2, -Y), {"mat": "armor", "seg": 12, "nv": 7})
		bone("Tibia", Vector3(0.105, 0.0, 0.532), Vector3(0.106, 0.004, 0.105), [[0.0, 0.032, 0.022], [0.025, 0.042, 0.030], [0.07, 0.038, 0.029], [0.16, 0.024, 0.026, -0.004, 0.004], [0.40, 0.0165, 0.0205, -0.006, 0.004], [0.70, 0.0140, 0.0160, -0.006, 0.002], [0.88, 0.018, 0.018, -0.004, 0.0], [0.96, 0.026, 0.024, -0.002, 0.0], [1.0, 0.018, 0.018]], Vector3(0, -1, 0), "armor", 12)
		bone("Fibula", Vector3(0.142, 0.016, 0.505), Vector3(0.136, 0.012, 0.090), [[0.0, 0.006, 0.007], [0.03, 0.013, 0.013], [0.10, 0.0085, 0.009], [0.5, 0.0070, 0.0080], [0.86, 0.0085, 0.010], [0.95, 0.013, 0.015], [1.0, 0.006, 0.007]], Vector3(0, -1, 0), "armor2", 8)
		# the greave: a bronze shell over the shin, its knee a palmette's point, its foot broken away; straps behind it
		var G = F.Cyl.new([[0.56, 0.108, 0.0, 0.056, 0.056, 0.062, 0.05, 2.3], [0.46, 0.108, 0.0, 0.060, 0.058, 0.058, 0.05, 2.3], [0.34, 0.108, 0.0, 0.054, 0.052, 0.050, 0.05, 2.3], [0.20, 0.108, 0.0, 0.044, 0.042, 0.044, 0.05, 2.3]])
		var ridge := func(p: Vector3) -> float: return 0.008 * exp(-pow((p.x - 0.106) / 0.011, 2.0))
		var edge := [[0, 0.592], [34, 0.560], [72, 0.515], [84, 0.42], [80, 0.31], [66, 0.248], [52, 0.262], [36, 0.214], [14, 0.232], [-10, 0.196], [-40, 0.218], [-72, 0.240], [-82, 0.33], [-84, 0.42], [-72, 0.515], [-34, 0.560]]
		B.P("Greave", G, F.uvs(edge), "bronze", 0.006, {"under": true, "sink": 0.004, "lift": ridge, "step": 0.034, "r": 0.002})
		B.trim("GreaveRim", G, F.uvs([[66, 0.522], [34, 0.555], [0, 0.586], [-34, 0.555], [-66, 0.522]]), 0.010, {"mat": "bronze2", "h": 0.0105})
		for z in [0.46, 0.33]:
			f.pipe("GreaveStrap", range(9).map(func(i):
				var q := Vector2(82.0 + 196.0 * i / 8.0, z)
				return G.at(q) * Vector3(1, 0.86, 1)), 0.009, 0.009, {"mat": "leather", "seg": 6, "steps": 1, "flat": 0.35, "hint": Y}), "shin")
	B.both(func():
		var hx := 0.108
		f.ball("Heel", F.Ell.new(Vector3(hx, 0.036, 0.036), [0.022, 0.034, 0.032, 0.030, 0.034], 2.2, Y), {"mat": "armor", "seg": 12, "nv": 8})
		f.ball("Talus", F.Ell.new(Vector3(hx, -0.006, 0.082), [0.025, 0.032, 0.030, 0.022, 0.028], 2.2, -Y), {"mat": "armor", "seg": 12, "nv": 7})
		for i in 3:
			f.ball("Tarsal", F.Ell.new(Vector3(hx + (i - 1) * 0.022, -0.050 + absf(i - 1) * 0.004, 0.056 - i * 0.006), [0.0135, 0.022, 0.022, 0.0155, 0.016], 2.4, Z), {"mat": "armor2", "seg": 8, "nv": 5})
		for i in 5:
			var e := (i - 2) / 2.0
			var x0 := hx + e * 0.028
			var x1 := hx + e * 0.044 - 0.004
			var len := 1.0 - 0.10 * maxf(0.0, i - 0.5)
			var r: float = 0.0105 if i == 0 else 0.0072
			var z1 := 0.018
			phalanx("Metatarsal", Vector3(x0, -0.064, 0.044 - i * 0.004), Vector3(x1, -0.064 - 0.062 * len, z1), r)
			phalanx("Toe", Vector3(x1, -0.066 - 0.062 * len, z1), Vector3(x1 + e * 0.003, -0.066 - 0.092 * len, 0.017), r * 0.92)
			phalanx("ToeTip", Vector3(x1 + e * 0.003, -0.068 - 0.092 * len, 0.017), Vector3(x1 + e * 0.004, -0.068 - 0.115 * len, 0.009), r * 0.78), "foot")


# ---------------------------------------------------------------- the trunk

func vertebra(z: float, y: float, s: float) -> void:
	f.lathe("Vertebra", Vector3(0, y, z), Z, [[0.0, -0.0145 * s], [0.0205 * s, -0.0135 * s], [0.0215 * s, -0.009 * s], [0.0170 * s, 0.0], [0.0215 * s, 0.009 * s], [0.0205 * s, 0.0135 * s], [0.0, 0.0145 * s]], {"mat": "armor", "seg": 10, "split": 0.0})
	L.spike("VertebraSpine", [Vector3(0, y + 0.012 * s, z + 0.002), Vector3(0, y + 0.034 * s, z - 0.006 * s), Vector3(0, y + 0.054 * s, z - 0.018 * s)], 0.0098 * s, "armor", 6, 1)
	for sx in [1.0, -1.0]:
		L.spike("VertebraWing", [Vector3(0.010 * s * sx, y + 0.012 * s, z), Vector3(0.030 * s * sx, y + 0.020 * s, z + 0.002), Vector3(0.044 * s * sx, y + 0.024 * s, z + 0.003)], 0.0082 * s, "armor2", 5, 1)


func body() -> void:
	f.mx = 1.0
	k.bone("pelvis")
	B.both(func():
		# the pelvis's wing: a flared shell from the spine's foot round to the front, a ring of bone under it
		var rows: Array = []
		for j in 7:
			var t := j / 6.0
			rows.append(range(11).map(func(i):
				var u: float = i / 10.0
				var a: float = deg_to_rad(lerpf(14.0, 146.0, u))         # (0 behind .. the front)
				var top: float = 0.066 * pow(sin(PI * lerpf(0.10, 0.86, u)), 0.7)
				var R: float = lerpf(0.070, 0.124, pow(t, 0.8))
				return Vector3(f.mx * (0.012 + R * sin(a)), 0.020 + cos(a) * lerpf(0.050, 0.074, t) + 0.006 * sin(a * 2.0), 0.972 + t * top + 0.012 * t)))
		var mx: float = f.mx
		f.mx = 1.0
		B.cloth("PelvisWing", rows, "armor", Vector3(0, 0, 1.03), 0.011)
		f.mx = mx
		f.pipe("PelvisCrest", rows[6].map(func(p): return Vector3(p.x * mx, p.y, p.z)), 0.0095, 0.0085, {"mat": "armor", "seg": 7, "steps": 1})
		f.pipe("PelvisRing", [Vector3(0.082, 0.030, 0.985), Vector3(0.078, -0.030, 0.968), Vector3(0.044, -0.066, 0.955), Vector3(0.006, -0.074, 0.948)], 0.018, 0.0125, {"mat": "armor", "seg": 8, "steps": 3})
		f.pipe("Ischium", [Vector3(0.080, 0.024, 0.975), Vector3(0.072, 0.030, 0.915), Vector3(0.050, -0.006, 0.886), Vector3(0.012, -0.066, 0.938)], 0.018, 0.010, {"mat": "armor", "seg": 8, "steps": 3})
		f.ball("HipSocket", F.Ell.new(Vector3(0.086, 0.006, 0.985), [0.028, 0.036, 0.036, 0.036, 0.036], 2.0, X), {"mat": "armor2", "seg": 12, "nv": 7}))
	f.mx = 1.0
	bone("Sacrum", Vector3(0, 0.052, 1.055), Vector3(0, 0.070, 0.915), [[0.0, 0.026, 0.016], [0.10, 0.044, 0.020], [0.5, 0.032, 0.015, 0.0, -0.010], [0.85, 0.014, 0.010, 0.0, -0.004], [1.0, 0.005, 0.005]], Vector3(0, -1, 0), "armor", 12)
	kilt()
	k.bone("spine")
	for i in 5:
		vertebra(1.092 + i * 0.0375, 0.040 - 0.006 * sin(i * 0.8), 1.18 - i * 0.03)
	k.bone("chest")
	for i in 9:
		vertebra(1.280 + i * 0.0370, 0.046 + 0.014 * sin(PI * i / 8.0), 1.02 - i * 0.022)
	# the ribs: from the spine out and back, round, down and in to the breastbone; the last two ending short
	B.both(func():
		for i in 9:
			var t := i / 8.0
			var z := 1.590 - i * 0.0365
			var w: float = [0.078, 0.108, 0.128, 0.140, 0.147, 0.150, 0.147, 0.138, 0.122][i]
			var fr: float = [0.062, 0.084, 0.100, 0.110, 0.116, 0.118, 0.112, 0.090, 0.050][i]
			var drop: float = 0.030 + 0.034 * t
			var zb: float = z + 0.016
			var y0 := 0.056 + 0.012 * sin(PI * t)
			var pts := [Vector3(0.018, y0, zb), Vector3(w * 0.46, y0 + 0.036, zb - 0.002), Vector3(w * 0.86, y0 + 0.016, zb - drop * 0.35), Vector3(w, 0.0, zb - drop * 0.72), Vector3(w * 0.90, -fr * 0.62, zb - drop)]
			if i < 7:
				pts.append(Vector3(w * 0.56, -fr * 0.98, zb - drop * 1.05))
				f.pipe("RibEnd", [Vector3(w * 0.58, -fr * 0.97, zb - drop * 1.05), Vector3(w * 0.32, -fr * 1.08 - 0.004, zb - drop * 0.90), Vector3(0.012, -0.080 - 0.030 * minf(1.0, t * 1.9), maxf(1.372, zb - drop * 0.62))], 0.0078, 0.0070, {"mat": "armor2", "seg": 6, "steps": 2})
			elif i == 7:
				pts.append(Vector3(w * 0.68, -fr * 0.98, zb - drop * 1.02))
			f.pipe("Rib", pts, 0.0100, 0.0088, {"mat": "armor", "seg": 7, "steps": 3, "flat": 0.62, "hint": Vector3(0.6, -0.4, 0.2)})
		# the collarbone, the shoulder blade: a thin triangle, its ridge running out to the shoulder's point
		f.pipe("Clavicle", [Vector3(0.014, -0.084, 1.572), Vector3(0.070, -0.090, 1.584), Vector3(0.130, -0.058, 1.590), Vector3(0.196, -0.020, 1.566)], 0.0130, 0.0105, {"mat": "armor", "seg": 8, "steps": 3})
		var rows: Array = []
		for j in 6:
			var t := j / 5.0
			rows.append(range(5).map(func(i):
				var u: float = i / 4.0
				return Vector3(f.mx * lerpf(lerpf(0.068, 0.082, t), lerpf(0.182, 0.092, pow(t, 0.75)), u), 0.112 - 0.040 * u * (1.0 - t * 0.6) + 0.004 * sin(u * PI), lerpf(1.545, 1.400, t) - 0.010 * u * (1.0 - t))))
		var mx: float = f.mx
		f.mx = 1.0
		B.cloth("Scapula", rows, "armor", Vector3(0, -1, 1.45), 0.008)
		f.mx = mx
		f.pipe("ScapulaRidge", [Vector3(0.074, 0.118, 1.508), Vector3(0.130, 0.110, 1.528), Vector3(0.186, 0.066, 1.560), Vector3(0.214, 0.014, 1.566)], 0.0085, 0.0135, {"mat": "armor", "seg": 7, "steps": 3})
		f.ball("ShoulderSocket", F.Ell.new(Vector3(0.196, 0.014, 1.512), [0.018, 0.026, 0.026, 0.028, 0.028], 2.1, X), {"mat": "armor2", "seg": 10, "nv": 6}))
	f.mx = 1.0
	bone("Sternum", Vector3(0, -0.082, 1.582), Vector3(0, -0.112, 1.345), [[0.0, 0.014, 0.007], [0.05, 0.026, 0.010], [0.20, 0.022, 0.009], [0.26, 0.015, 0.008], [0.45, 0.018, 0.009], [0.74, 0.021, 0.009], [0.86, 0.012, 0.007], [1.0, 0.003, 0.003]], Vector3(0, -1, 0), "armor", 12)
	# the ember where its heart was, in the cage of its ribs
	f.ball("HeartEmber", F.Ell.new(Vector3(0.018, -0.022, 1.455), [0.030, 0.028, 0.028, 0.034, 0.042], 1.7, -Y), {"mat": "glow", "seg": 10, "nv": 7})
	f.ball("HeartEmberHot", F.Ell.new(Vector3(0.018, -0.040, 1.458), [0.017, 0.016, 0.016, 0.018, 0.022], 1.7, -Y), {"mat": "glow_y", "seg": 8, "nv": 6})
	# a leather strap from the left shoulder's bronze across the breast to the right side
	f.pipe("Baldric", [Vector3(0.150, 0.074, 1.592), Vector3(0.150, -0.030, 1.618), Vector3(0.108, -0.104, 1.562), Vector3(0.028, -0.134, 1.476), Vector3(-0.066, -0.132, 1.392), Vector3(-0.138, -0.074, 1.322), Vector3(-0.160, 0.020, 1.290), Vector3(-0.110, 0.104, 1.330), Vector3(0.000, 0.132, 1.440), Vector3(0.090, 0.124, 1.540), Vector3(0.150, 0.074, 1.592)], 0.0165, 0.0165, {"mat": "leather", "seg": 6, "steps": 2, "flat": 0.30, "hint": Vector3(0, 1, 0.01)})
	B.buckle("BaldricBuckle", Vector3(0.030, -0.142, 1.478), Vector3(0.1, -1, 0.1), 0.044, 0.052, "bronze", Vector3(0.75, 0, 0.7))


## The belt: leather studded with bronze, a round buckle; under it torn red cloth, before and behind, and the last of
## its leather strips, each with a bronze end.
func kilt() -> void:
	f.mx = 1.0
	var W = F.Cyl.new([[1.11, 0, 0.004, 0.142, 0.142, 0.104, 0.104, 2.4], [1.04, 0, 0.004, 0.150, 0.150, 0.110, 0.112, 2.4]])
	f.core("Belt", W, 1.096, 1.050, {"seg": 32, "nv": 2, "mat": "leather"})
	for z in [1.096, 1.050]:
		B.trim("BeltRim", W, F.uvs(range(0, 360, 20).map(func(a): return [a, z])), 0.009, {"mat": "bronze", "h": 0.006, "closed": true})
	for i in range(1, 16):
		var uv := Vector2(i * 22.5, 1.073)
		f.lathe("BeltStud", W.at(uv), F.nrm(W, uv), [[0.010, -0.002], [0.009, 0.004], [0.0, 0.008]], {"mat": "bronze", "seg": 7})
	f.lathe("BeltBuckle", Vector3(0, -0.106, 1.073), -Y, [[0.037, -0.004], [0.037, 0.008], [0.032, 0.012], [0.026, 0.009], [0.012, 0.010], [0.0, 0.015]], {"mat": "bronze", "seg": 18})
	for spec in [[-62.0, 62.0, 0.760, 0.9], [118.0, 242.0, 0.700, 2.2]]:
		var rows: Array = []
		for j in 9:
			var t := j / 8.0
			rows.append(range(21).map(func(i):
				var u: float = i / 20.0
				var a: float = deg_to_rad(lerpf(spec[0], spec[1], u))
				var rag: float = (0.060 * absf(sin(i * 1.9 + spec[3])) + 0.070 * absf(sin(i * 0.73 + spec[3]))) * pow(t, 5.0)
				var g: float = 0.030 * sqrt(t) + 0.009 * t * cos(u * 34.0)
				return Vector3(sin(a) * (0.140 + g), 0.004 - cos(a) * (0.104 + g), lerpf(1.056, spec[2], t) + rag)))
		B.cloth("KiltCloth", rows, "red", Vector3(0, 0, 0.9), 0.006)
	for q in [[-52, 0.17], [-34, 0.21], [-15, 0.12], [3, 0.20], [21, 0.19], [40, 0.10], [56, 0.20], [82, 0.19], [100, 0.12], [-80, 0.20], [-103, 0.18], [135, 0.19], [160, 0.12], [184, 0.20], [208, 0.19], [232, 0.13]]:
		var a := deg_to_rad(float(q[0]))
		var o := Vector3(sin(a), -cos(a), 0)
		var ln: float = q[1]
		var c := Vector3(o.x * 0.150, 0.004 + o.y * 0.114, 1.050)
		var dn := (o * 0.17 - Z).normalized()
		var side := o.cross(dn).normalized()
		f.slab("Strip", c + dn * ln * 0.5 + o * 0.013, side, dn, [[-0.019, -ln * 0.5], [0.019, -ln * 0.5], [0.0195, ln * 0.5 - 0.010], [0.006, ln * 0.5], [-0.0195, ln * 0.5 - (0.0 if int(q[0]) % 2 else 0.016)]], 0.007, {"mat": "leather", "r": 0.002})
		if ln > 0.15:
			f.slab("StripEnd", c + dn * (ln - 0.026) + o * 0.0145, side, dn, [[-0.0205, -0.015], [0.0205, -0.015], [0.0205, 0.013], [0.0, 0.022], [-0.0205, 0.013]], 0.010, {"mat": "bronze", "r": 0.002})
			f.slab("StripMark", c + dn * ln * 0.38 + o * 0.0155, side, dn, [[0, -0.013], [0.010, 0], [0, 0.013], [-0.010, 0]], 0.008, {"mat": "bronze", "r": 0.001})


# ---------------------------------------------------------------- the head

const SKULL := [[1.912, 0, 0.040, 0.026, 0.026, 0.034, 0.034, 2.0], [1.895, 0, 0.034, 0.058, 0.058, 0.074, 0.074, 2.1], [1.860, 0, 0.026, 0.077, 0.077, 0.096, 0.090, 2.2], [1.815, 0, 0.018, 0.081, 0.081, 0.096, 0.096, 2.3],
	[1.775, 0, 0.012, 0.075, 0.075, 0.092, 0.092, 2.3], [1.735, 0, 0.004, 0.066, 0.066, 0.088, 0.070, 2.3], [1.702, 0, -0.010, 0.050, 0.050, 0.078, 0.044, 2.2], [1.682, 0, -0.022, 0.034, 0.034, 0.062, 0.028, 2.2]]
# (its bone's forms, on the left: the brow, the cheekbone and its arch, the teeth's ridge)
const FACE := [
	[Vector3(0.012, -0.080, 1.812), Vector3(0.062, -0.058, 1.815), 0.018, 0.018, 0.012],
	[Vector3(0.036, -0.072, 1.742), Vector3(0.070, -0.030, 1.752), 0.016, 0.018, 0.015],
	[Vector3(0.070, -0.030, 1.752), Vector3(0.080, 0.020, 1.760), 0.013, 0.012, 0.012],
	[Vector3(0.000, -0.085, 1.698), Vector3(0.030, -0.070, 1.700), 0.020, 0.018, 0.009]]
# (its hollows: the sockets, the temples, the nose, under the cheekbones - from, to, how wide, how deep)
const HOLLOW := [
	[Vector3(0.032, -0.082, 1.780), Vector3(0.038, -0.076, 1.780), 0.0245, 0.0245, 0.034],
	[Vector3(0.082, -0.030, 1.800), Vector3(0.082, 0.000, 1.795), 0.034, 0.034, 0.010],
	[Vector3(0.004, -0.088, 1.735), Vector3(0.002, -0.088, 1.752), 0.013, 0.008, 0.022],
	[Vector3(0.062, -0.030, 1.716), Vector3(0.050, -0.056, 1.718), 0.017, 0.013, 0.012]]


func head() -> void:
	k.bone("head")
	f.mx = 1.0
	for i in 4:
		f.lathe("NeckBone", Vector3(0, 0.036 - i * 0.004, 1.590 + i * 0.030), Vector3(0, -0.12, 1), [[0.0, -0.013], [0.020, -0.012], [0.0155, 0.0], [0.020, 0.012], [0.0, 0.013]], {"mat": "armor", "seg": 9, "split": 0.0})
		L.spike("NeckSpine", [Vector3(0, 0.046 - i * 0.004, 1.590 + i * 0.030), Vector3(0, 0.080 - i * 0.004, 1.582 + i * 0.030)], 0.0085, "armor2", 5, 1)
	var S = F.Cyl.new(SKULL)
	f.core("Skull", S, 1.911, 1.683, {"seg": 48, "nv": 36, "mat": "armor", "lift": func(p: Vector3) -> float: return FleshBody.swell(FACE, p) - FleshBody.swell(HOLLOW, p)})
	# the jaw: a horseshoe of bone hinged by the ears, a chin
	f.pipe("JawBone", [Vector3(-0.064, 0.012, 1.742), Vector3(-0.062, 0.004, 1.690), Vector3(-0.050, -0.034, 1.654), Vector3(-0.026, -0.080, 1.640), Vector3(0.0, -0.092, 1.638), Vector3(0.026, -0.080, 1.640), Vector3(0.050, -0.034, 1.654), Vector3(0.062, 0.004, 1.690), Vector3(0.064, 0.012, 1.742)], 0.0125, 0.0125, {"mat": "armor", "seg": 9, "steps": 3, "flat": 1.25, "hint": Z})
	f.ball("Chin", F.Ell.new(Vector3(0, -0.092, 1.636), [0.026, 0.014, 0.016, 0.016, 0.014], 2.3, -Y), {"mat": "armor", "seg": 12, "nv": 7})
	f._skin("MouthDark", [[1.700, 0.032, 0.056], [1.655, 0.034, 0.058]].map(func(q): return range(14).map(func(i):
		var a: float = TAU * i / 14.0
		return Vector3(cos(a) * float(q[1]), -0.018 + sin(a) * float(q[2]), q[0]))), "joint")
	for i in 12:
		var a := deg_to_rad(-66.0 + 132.0 * i / 11.0)
		var o := Vector3(sin(a), -cos(a), 0)
		var up := Vector3(o.x * 0.0385, -0.020 + o.y * 0.066, 1.694)
		var w := 0.0066 if absf(i - 5.5) < 2.0 else 0.0060
		f.pipe("Tooth", [up, up - Z * 0.010 + o * 0.0010, up - Z * (0.0205 if i in [3, 8] else 0.0180)], w, w * 0.72, {"mat": "tooth", "seg": 6, "steps": 1, "hint": o})
		if i != 4 and i != 9:       # (two lost)
			var lo := Vector3(o.x * 0.0370, -0.022 + o.y * 0.064, 1.650)
			f.pipe("ToothLow", [lo, lo + Z * 0.0165], 0.0058, 0.0046, {"mat": "tooth", "seg": 6, "steps": 1, "hint": o})
	B.both(func():
		var e := Vector3(0.035, -0.062, 1.780)
		f.ball("SocketDark", F.Ell.new(e + Vector3(0.0, 0.006, 0), [0.0205, 0.012, 0.014, 0.0195, 0.0195], 2.0, -Y), {"mat": "joint", "seg": 12, "nv": 7})
		f.ball("Ember", F.Ell.new(e + Vector3(0, -0.006, -0.001), [0.0108, 0.008, 0.008, 0.0098, 0.0098], 2.0, -Y), {"mat": "glow", "seg": 10, "nv": 6})
		f.ball("EmberHot", F.Ell.new(e + Vector3(0, -0.0125, -0.001), [0.0052, 0.004, 0.004, 0.0048, 0.0048], 2.0, -Y), {"mat": "glow_y", "seg": 8, "nv": 5}))
	f.slab("NoseDark", Vector3(0, -0.0735, 1.742), X, Z, [[0.0, 0.017], [0.0105, -0.010], [0.004, -0.014], [0.0, -0.008], [-0.004, -0.014], [-0.0105, -0.010]], 0.010, {"mat": "joint", "r": 0.001})
	helmet()


## The helmet: a bronze bowl pushed back off the brow, its rim ridged, a nose guard, long cheek guards, a neck guard
## flaring behind; the crest's holder and what horsehair the years have left it.
func helmet() -> void:
	f.mx = 1.0
	var H = F.Cyl.new([[1.972, 0, 0.040, 0.014, 0.014, 0.020, 0.020, 2.0], [1.960, 0, 0.040, 0.050, 0.050, 0.064, 0.064, 2.1], [1.925, 0, 0.034, 0.085, 0.085, 0.106, 0.100, 2.2], [1.875, 0, 0.026, 0.099, 0.099, 0.122, 0.114, 2.3], [1.830, 0, 0.022, 0.101, 0.101, 0.124, 0.116, 2.3], [1.76, 0, 0.022, 0.099, 0.099, 0.122, 0.116, 2.3], [1.69, 0, 0.024, 0.096, 0.096, 0.120, 0.128, 2.3], [1.62, 0, 0.026, 0.094, 0.094, 0.120, 0.150, 2.3]])
	f.core("Helmet", H, 1.971, 1.828, {"seg": 34, "nv": 9, "mat": "bronze", "lift": func(p: Vector3) -> float: return 0.007 * exp(-pow(p.x / 0.012, 2.0))})
	f.core("HelmetInside", H, 1.940, 1.829, {"inset": 0.007, "seg": 24, "nv": 3, "mat": "bronze2"})
	B.trim("HelmetRim", H, F.uvs(range(0, 360, 15).map(func(a): return [a, 1.836 + 0.010 * maxf(0.0, cos(deg_to_rad(a)))])), 0.015, {"mat": "bronze", "h": 0.0075, "closed": true, "r": 0.004})
	B.trim("HelmetLine", H, F.uvs(range(0, 360, 15).map(func(a): return [a, 1.862 + 0.014 * maxf(0.0, cos(deg_to_rad(a)))])), 0.006, {"mat": "bronze2", "h": 0.0045, "closed": true, "r": 0.002})
	B.P("NoseGuard", H, F.see(H.f, F.sym([[0.0, 1.848], [0.018, 1.848], [0.010, 1.806], [0.012, 1.752], [0.0, 1.738]])), "bronze", 0.008, {"under": true, "sink": 0.006, "r": 0.002, "step": 0.03})
	B.P("NeckGuard", H, F.uvs([[118, 1.838], [180, 1.838], [242, 1.838], [246, 1.72], [222, 1.678], [208, 1.690], [180, 1.668], [138, 1.680], [114, 1.72]]), "bronze", 0.004, {"under": true, "sink": 0.006, "r": 0.002})
	B.both(func():
		B.P("CheekGuard", H, F.see(H.s, [[0.068, 1.838], [-0.030, 1.838], [-0.040, 1.792], [-0.070, 1.758], [-0.078, 1.690], [-0.058, 1.640], [-0.030, 1.652], [0.010, 1.700], [0.058, 1.752]]), "bronze", 0.005, {"under": true, "sink": 0.006, "r": 0.002})
		B.trim("CheekRim", H, F.see(H.s, [[-0.034, 1.828], [-0.043, 1.790], [-0.070, 1.754], [-0.076, 1.692], [-0.058, 1.648], [-0.032, 1.658], [0.008, 1.706], [0.052, 1.754]], false), 0.007, {"mat": "bronze2", "h": 0.0085})
		var rp: Vector3 = H.at(H.s(0.024, 1.806))
		f.lathe("CheekHinge", rp, F.nrm(H, H.s(0.024, 1.806)), [[0.016, 0.0], [0.016, 0.010], [0.011, 0.014], [0.0, 0.015]], {"mat": "bronze", "seg": 12}))
	f.mx = 1.0
	var line: Array = []
	for i in 19:
		var a := deg_to_rad(lerpf(28.0, 196.0, i / 18.0))
		line.append(Vector3(0, 0.030 - cos(a) * 0.132, 1.858 + sin(a) * 0.132))
	f.pipe("CrestHolder", line, 0.013, 0.013, {"mat": "bronze", "seg": 8, "steps": 1})
	var ls: Array = []
	var ls2: Array = []
	for i in 44:
		var t := i / 43.0
		var gap := absf(sin(i * 1.27)) * absf(sin(i * 0.41 + 0.6))       # (thinned: some of it short, some gone)
		if gap > 0.82:
			continue
		var x := t * 18.0
		var j := mini(int(x), 17)
		var p: Vector3 = (line[j] as Vector3).lerp(line[j + 1], x - j)
		var o := (p - Vector3(0, 0.030, 1.850)).normalized()
		var ln := (0.105 + 0.050 * t) * (1.0 - 0.42 * gap)
		(ls if i % 3 else ls2).append([p + X * 0.006 * (1.0 if i % 2 else -1.0), o + Vector3(0.05 * sin(i * 2.7), 0.10, 0), o + Vector3(0.14 * sin(i * 4.1), 0.75, -0.55 * t), ln, 0.0135, X])
	L.locks("Crest", ls, "crest")
	L.locks("Crest", ls2, "red")


# ---------------------------------------------------------------- the arms

func arms() -> void:
	var sh: Vector3 = k.SHOULDER
	var x := sh.x
	var ez: float = sh.z - k.UPPER
	var wz: float = ez - k.FORE
	B.both(func():
		f.ball("HumerusHead", F.Ell.new(Vector3(x - 0.008, 0.006, sh.z + 0.012), [0.030, 0.030, 0.030, 0.029, 0.030], 2.0, X), {"mat": "armor", "seg": 12, "nv": 8})
		bone("Humerus", Vector3(x + 0.002, 0.002, sh.z + 0.010), Vector3(x, 0.0, ez + 0.004), [[0.0, 0.018, 0.018], [0.07, 0.027, 0.025], [0.20, 0.019, 0.019], [0.42, 0.0165, 0.0170, 0.003, 0.0], [0.70, 0.0150, 0.0155], [0.86, 0.022, 0.015], [0.95, 0.034, 0.019], [1.0, 0.020, 0.012]], Vector3(0, -1, 0), "armor", 11), "upper")
	B.both(func():
		f.pipe("ElbowRoll", [Vector3(x - 0.026, 0, ez), Vector3(x + 0.026, 0, ez)], 0.0165, 0.0165, {"mat": "armor", "seg": 9, "steps": 1})
		f.ball("ElbowPoint", F.Ell.new(Vector3(x - 0.006, 0.020, ez + 0.004), [0.015, 0.018, 0.016, 0.022, 0.026], 2.1, Y), {"mat": "armor", "seg": 9, "nv": 6})
		bone("Ulna", Vector3(x - 0.008, 0.014, ez - 0.006), Vector3(x - 0.013, 0.004, wz + 0.010), [[0.0, 0.014, 0.018], [0.12, 0.013, 0.016], [0.35, 0.0100, 0.0115], [0.75, 0.0080, 0.0090], [0.93, 0.011, 0.011], [1.0, 0.007, 0.007]], Vector3(0, -1, 0), "armor", 8)
		bone("Radius", Vector3(x + 0.016, -0.004, ez - 0.012), Vector3(x + 0.010, -0.006, wz + 0.006), [[0.0, 0.010, 0.010], [0.04, 0.0145, 0.0145], [0.12, 0.0095, 0.0095], [0.45, 0.0105, 0.0110, 0.005, 0.0], [0.80, 0.0125, 0.0120], [0.94, 0.0180, 0.0155], [1.0, 0.012, 0.010]], Vector3(0, -1, 0), "armor2", 8), "fore")
	B.both(func():
		var c := Vector3(x, -0.004, wz)
		for i in 6:       # (the wrist's pebbles)
			f.ball("Carpal", F.Ell.new(c + Vector3(0.004 * (1 if i % 2 else -1), ((i % 3) - 1) * 0.0165, -0.002 - 0.0155 * (i / 3)), [0.0115, 0.0098, 0.0098, 0.0092, 0.0092], 2.3, X), {"mat": "armor2" if i % 2 else "armor", "seg": 7, "nv": 5})
		for i in 4:
			var y := (i - 1.5)
			phalanx("Metacarpal", c + Vector3(0, y * 0.0150, -0.022), c + Vector3(0.003, y * 0.0225, -0.076 + absf(y + 0.5) * 0.003), 0.0078)
		phalanx("ThumbBone", c + Vector3(-0.004, -0.030, -0.014), c + Vector3(-0.010, -0.056, -0.048), 0.0086)
		phalanx("ThumbBone", c + Vector3(-0.010, -0.057, -0.050), c + Vector3(-0.013, -0.068, -0.078), 0.0078)
		phalanx("ThumbTip", c + Vector3(-0.013, -0.069, -0.080), c + Vector3(-0.015, -0.073, -0.102), 0.0066), "hand")
	B.both(func():
		var c := Vector3(x, -0.004, wz)
		for i in 4:
			var y := (i - 1.5) * 0.0228
			var ln: float = [0.96, 1.08, 1.0, 0.82][i]
			var z0 := -0.078 + absf(i - 1.0) * 0.003
			phalanx("Finger", c + Vector3(0.003, y, z0), c + Vector3(0.002, y * 1.02, z0 - 0.034 * ln), 0.0074)
			phalanx("Finger", c + Vector3(0.002, y * 1.02, z0 - 0.035 * ln), c + Vector3(-0.002, y * 1.03, z0 - 0.057 * ln), 0.0066)
			phalanx("FingerTip", c + Vector3(-0.002, y * 1.03, z0 - 0.058 * ln), c + Vector3(-0.007, y * 1.04, z0 - 0.076 * ln), 0.0056), "fingers")
	# the left shoulder's bronze: a cap and three lames down the arm, riveted
	f.mx = 1.0
	k.bone("pauldron.L")
	var C = F.Cyl.new([[1.582, x + 0.012, 0, 0.040, 0.03, 0.050, 0.050, 2.2], [1.562, x + 0.012, 0, 0.066, 0.03, 0.076, 0.076, 2.3], [1.52, x + 0.012, 0, 0.078, 0.03, 0.086, 0.086, 2.3], [1.46, x + 0.012, 0, 0.082, 0.03, 0.090, 0.090, 2.3], [1.36, x + 0.012, 0, 0.076, 0.03, 0.082, 0.082, 2.3]])
	f.ball("PauldronCap", F.Ell.new(Vector3(x + 0.016, 0, 1.535), [0.074, 0.084, 0.084, 0.058, 0.03], 2.3, Vector3(1, 0, 0.6)), {"mat": "bronze", "seg": 18, "nv": 9, "dip": func(d: Vector3) -> float: return 0.03 * smoothstep(-0.2, -0.9, d.x)})
	for i in 3:
		var z := 1.510 - i * 0.046
		var hw := 82.0 - i * 6.0
		B.P("PauldronLame", C, F.uvs([[90 - hw, z + 0.030], [90, z + 0.026], [90 + hw, z + 0.030], [90 + hw - 4, z - 0.018], [90 + hw * 0.4, z - 0.030], [90, z - 0.024 if i < 2 else z - 0.012], [90 - hw * 0.4, z - 0.031], [90 - hw + 4, z - 0.018]]), "bronze", 0.012 - i * 0.003, {"under": true, "sink": 0.006, "r": 0.003})
		for s in [-0.72, 0.0, 0.72]:
			var uv := Vector2(90 + hw * s, z + 0.004)
			f.lathe("PauldronRivet", C.at(uv) + F.nrm(C, uv) * (0.011 - i * 0.003), F.nrm(C, uv), [[0.007, 0.0], [0.006, 0.004], [0.0, 0.006]], {"mat": "bronze2", "seg": 7})
	shield()


## The aspis: a broad bowl of bronze on the left forearm, a flat rim, rings about its middle, a gorgon's skull with
## snakes for hair raised on it, notches cut in its edge.
func shield() -> void:
	k.bone("fore.L")
	f.mx = 1.0
	var c := Vector3(k.SHOULDER.x + 0.062, 0, k.SHOULDER.z - k.UPPER - 0.14)
	f.lathe("Aspis", c, X, [[0.372, 0.006], [0.374, 0.013], [0.368, 0.018], [0.322, 0.018], [0.314, 0.024], [0.270, 0.050], [0.200, 0.070], [0.100, 0.082], [0.0, 0.085]], {"mat": "bronze", "seg": 44, "split": 30.0})
	f.lathe("AspisBack", c, X, [[0.372, 0.007], [0.330, 0.004], [0.300, 0.012], [0.220, 0.040], [0.110, 0.056], [0.0, 0.060]], {"mat": "leather", "seg": 36})
	for q in [[0.345, 0.018, 0.0055], [0.232, 0.062, 0.0050]]:
		f.lathe("AspisRing", c, X, F.hoop(q[0], q[2], q[2], q[1], 6), {"mat": "bronze2", "seg": 40, "loop": true, "split": 0.0})
	for i in 20:
		var a := TAU * i / 20.0
		f.lathe("AspisStud", c + Vector3(0.017, cos(a) * 0.346, sin(a) * 0.346), X, [[0.0105, 0.0], [0.009, 0.005], [0.0, 0.009]], {"mat": "bronze", "seg": 7})
	var first: int = k.PARTS.size()
	B.skull("Gorgon", c + Vector3(0.066, 0, 0.004), 0.070, X, "bronze")
	for i in range(first, k.PARTS.size()):       # (raised on the bowl: nothing of it out of the shield's back)
		var ob = k.PARTS[i][0]
		var vv: PackedVector3Array = ob.mesh.v
		for j in vv.size():
			vv[j].x = maxf(vv[j].x, c.x + 0.066)
		ob.mesh.v = vv
		ob.touched()
	for i in 9:
		var a := deg_to_rad(-22.0 + 224.0 * i / 8.0)
		var o := Vector3(0, cos(a), sin(a))
		var s := Vector3(0, -sin(a), cos(a)) * (1.0 if i % 2 else -1.0)
		var w := c + X * 0.080
		f.pipe("GorgonSnake", [w + o * 0.060, w + o * 0.100 + s * 0.020 + X * 0.004, w + o * 0.135 - s * 0.016 - X * 0.004, w + o * 0.170 + s * 0.014 - X * 0.004, w + o * 0.190 + s * 0.006 + X * 0.006], 0.0125, 0.0070, {"mat": "bronze", "seg": 7, "steps": 3})
	# (what it hangs by: the arm's band, the hand's cord)
	f.pipe("AspisBand", [c + Vector3(0.050, 0, 0.082), c + Vector3(-0.040, -0.052, 0.082), c + Vector3(-0.108, 0.0, 0.082), c + Vector3(-0.040, 0.052, 0.082), c + Vector3(0.050, 0.0, 0.082)], 0.020, 0.020, {"mat": "leather", "seg": 6, "steps": 3, "flat": 0.3, "hint": X})


## The short sword (xiphos) on the gun bone: a leaf blade forward, a ridge down it, a bronze guard and pommel.
func sword() -> void:
	k.bone("gun")
	f.mx = 1.0
	var g := Vector3(0, -0.4, 1.2)
	var at := func(fwd: float) -> Vector3: return Vector3(g.x, g.y - fwd, g.z)
	f.pipe("Grip", [at.call(-0.080), at.call(-0.020), at.call(0.044)], 0.0150, 0.0135, {"mat": "leather", "seg": 9, "steps": 3, "flat": 1.25, "hint": Z})
	for i in 5:
		f.lathe("GripWire", at.call(-0.062 + i * 0.024), Y, F.hoop(0.0165, 0.0022, 0.0022, 0.0, 5), {"mat": "bronze", "seg": 10, "loop": true})
	f.lathe("Pommel", at.call(-0.092), -Y, [[0.0, -0.018], [0.015, -0.014], [0.021, 0.0], [0.016, 0.012], [0.0, 0.014]], {"mat": "bronze", "seg": 12, "split": 0.0})
	f._skin("Guard", [[-0.062, 0.006, 0.007], [-0.054, 0.011, 0.013], [-0.018, 0.014, 0.015], [0.018, 0.014, 0.015], [0.054, 0.011, 0.013], [0.062, 0.006, 0.007]].map(func(q): return range(8).map(func(i):
		var a: float = TAU * (i + 0.5) / 8.0
		return (at.call(0.055 + 0.10 * absf(q[0]) * 0.2) as Vector3) + Vector3(q[0], 0, 0) + Y * cos(a) * float(q[2]) + Z * sin(a) * float(q[1]))), "bronze")
	# (the blade: a diamond in section, waisted, broad past its middle, to a point)
	f._skin("Blade", [[0.060, 0.0235, 0.0056], [0.120, 0.0215, 0.0054], [0.210, 0.0245, 0.0052], [0.320, 0.0320, 0.0050], [0.400, 0.0325, 0.0046], [0.480, 0.0230, 0.0038], [0.540, 0.0090, 0.0024], [0.562, 0.0006, 0.0006]].map(func(q):
		var p: Vector3 = at.call(q[0])
		return [p + X * float(q[1]), p + Vector3(0.0055, 0, q[2]), p + Vector3(-0.0055, 0, q[2]), p - X * float(q[1]), p - Vector3(0.0055, 0, q[2]), p + Vector3(0.0055, 0, -float(q[2]))]), "iron", false, false)


func build(kit = null) -> void:
	if kit != null:
		k = kit
	mn.k = k
	materials()
	B = PeopleBody.new(mn)
	f = B.f
	L = FleshBody.new(k, {"hide": "armor", "dark": "joint"}, f)
	legs()
	body()
	head()
	arms()
	sword()
	B = null
	L = null
	f = null
