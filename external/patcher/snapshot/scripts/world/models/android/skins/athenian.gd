extends "res://scripts/world/models/android/skins/minoan.gd"
## The Athenian android - the port of external/blender/automaton/athenian.py: the Minoan android's build (minoan.gd) in
## Athens's colours - white-cream marble plates over a dark frame, navy panels, gold trim, a cyan glow - under its own
## head: a tan-grey horned theropod, two tall pointed horns over the brows like an owl's ear tufts, round yellow eyes
## ringed with gold, a toothed jaw, a gold nasal strip like a helmet's. Its marks: a laurel wreath round an owl's face on
## the pauldrons, Athena's owl on the apron. A laser rifle, no cape.


func _init() -> void:
	EXTRA_BONES = {}        # (no cape: no coat.B)


func materials(kit = null) -> void:
	super.materials(kit)
	k.M.merge({
		"armor": k.mat_toon("AUT_Armor", "#d8cfb8", {"shade": 0.62, "hi": 0.06}),
		"armor2": k.mat_toon("AUT_Armor2", "#b5ab92", {"shade": 0.64}),
		"joint": k.mat_toon("ATH_Joint", "#2a2533", {"shade": 0.62}),
		"grey": k.mat_toon("ATH_Blue", "#2a4f8c", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#14285e", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#0d1a40", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#12b0e0", 0.8),
		"glow_y": k.mat_glow("AUT_GlowY", "#80e4ff", 0.9),
		"gold": k.mat_toon("ATH_Gold", "#cf962e", {"shade": 0.66, "hi": 0.15}),
		"claw": k.mat_toon("ATH_ClawGold", "#bd8a2a", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("ATH_Cloth", "#d6cdb8", {"shade": 0.66}),
		"hide": k.mat_toon("ATH_Hide", "#a08a66", {"shade": 0.64}),
		"hide2": k.mat_toon("ATH_Hide2", "#6f5d42", {"shade": 0.66}),
		"horn": k.mat_toon("ATH_HornBone", "#d2bd92", {"shade": 0.64, "hi": 0.05}),
		"tooth": k.mat_toon("ATH_ToothBone", "#f6f1e2", {"shade": 0.64}),
		"eye": k.mat_glow("ATH_EyeGlow", "#ffb400", 0.8),
		"rifle": k.mat_toon("MIN_RifleBody", "#ebe4d0", {"shade": 0.64, "hi": 0.08}),
		"rifle_d": k.mat_toon("MIN_RifleDark", "#1c2f6e", {"shade": 0.62, "hi": 0.1}),
		"rifle_t": k.mat_toon("MIN_RifleGold", "#e8b93c", {"shade": 0.66, "hi": 0.15}),
		"rifle_g": k.mat_glow("MIN_RifleGlow", "#4fe6ff", 1.8),
	}, true)
	paints("grey", "gold")


# ---------------------------------------------------------------- its marks

const LEAF := [[0, 0.2], [0.085, 0.05], [0.07, -0.1], [0, -0.2], [-0.07, -0.1], [-0.085, 0.05]]


## A laurel wreath, open at the top, round an owl's face: two round eyes, a beak.
func m_laurel(surf: Callable, r: float, mat = "gold", lift = 0.005, o := {}) -> void:
	var a: Dictionary = k._kw(["mat", "gold", "lift", 0.005], [mat, lift], o)
	var lf: float = a["lift"]
	for s in [1.0, -1.0]:
		for kk in 5:
			var th: float = -90.0 + s * (17.0 + kk * 31.0)
			var c := Vector2(0.74 * r * cos(deg_to_rad(th)), 0.74 * r * sin(deg_to_rad(th)))
			patch("Laurel", moved(LEAF, c, r * 1.05, th + 90.0 * s - 90.0 - 24.0 * s), surf, a["mat"], {"lift": lf, "walls": false})
	for s in [1.0, -1.0]:
		patch("OwlEye", circle(0.2 * r, 10, Vector2(0.23 * r * s, 0.1 * r)), surf, a["mat"], {"lift": lf})
		patch("OwlPupil", circle(0.1 * r, 8, Vector2(0.23 * r * s, 0.1 * r)), surf, "red2", {"lift": lf + 0.003, "walls": false})
	patch("OwlBeak", [[-0.08 * r, -0.08 * r], [0.08 * r, -0.08 * r], [0, -0.3 * r]], surf, a["mat"], {"lift": lf})


## Athena's owl: a navy body, round gold eyes, a beak, feathers on its breast.
func m_owl(surf: Callable, r: float) -> void:
	patch("OwlBody", moved([[0, 0.8], [0.3, 0.74], [0.5, 0.42], [0.5, 0.0], [0.34, -0.5], [0, -0.74], [-0.34, -0.5], [-0.5, 0.0],
		[-0.5, 0.42], [-0.3, 0.74]], {"s": r}), surf, "red", {"lift": 0.004})
	for s in [1.0, -1.0]:
		patch("OwlEye", circle(0.2 * r, 10, Vector2(0.22 * r * s, 0.38 * r)), surf, "gold", {"lift": 0.007, "walls": false})
		patch("OwlPupil", circle(0.09 * r, 8, Vector2(0.22 * r * s, 0.38 * r)), surf, "red2", {"lift": 0.009, "walls": false})
		stroke("OwlFoot", [Vector2(0.14 * r * s, -0.72 * r), Vector2(0.2 * r * s, -0.95 * r)], 0.07 * r, surf, "gold",
			{"lift": 0.004, "walls": false})
	patch("OwlBeak", [[-0.08 * r, 0.2 * r], [0.08 * r, 0.2 * r], [0, 0.0]], surf, "gold", {"lift": 0.007, "walls": false})
	for kk in 3:
		var v := (-0.12 - 0.17 * kk) * r
		stroke("OwlFeather", [Vector2(-0.2 * r, v), Vector2(0, v - 0.1 * r), Vector2(0.2 * r, v)], 0.05 * r, surf, "gold",
			{"lift": 0.007, "walls": false})


func pauldron_mark(surf: Callable, r: float, sx: float) -> void:
	m_laurel(roundel("PauldronDisc", surf, r, [[0.88, 0], [1.0, 1]], ["red", "gold"]), r * 0.84)


func thigh_mark(surf: Callable, r: float, sx: float) -> void:
	m_key(roundel("ThighDisc", surf, r, [[0.84, 0], [1.0, 1]], ["armor2", "red"]), r * 0.42, "paint",
		{"flip": sx, "walls": true})


func back_mark(surf: Callable, r: float) -> void:
	m_laurel(surf, r * 0.9, "red")


func pec_mark(surf: Callable, r: float, sx: float) -> void:
	patch("PecMark", [[0, r], [0.6 * r, 0], [0, -r], [-0.6 * r, 0]], surf, "gold", {"lift": 0.004, "walls": false})


# ---------------------------------------------------------------- the head: a horned theropod, owl-eyed

func head() -> void:
	k.bone("head")
	neck()
	k.bone("head")
	var PB = load("res://scripts/world/models/android/skins/people_body.gd")
	var B = PB.new(self)
	var f = B.f
	var F = PB.F

	var got: Array = B.beast([[-0.10, 1.782, 0.064, 0.070, 0.070, 2.4], [-0.03, 1.786, 0.094, 0.098, 0.084, 2.6], [0.06, 1.786, 0.102, 0.104, 0.088, 2.8],
		[0.15, 1.782, 0.088, 0.086, 0.076, 2.8], [0.23, 1.774, 0.072, 0.070, 0.062, 2.8], [0.30, 1.764, 0.058, 0.056, 0.050, 2.6], [0.345, 1.756, 0.042, 0.040, 0.040, 2.5]],
		[[-0.06, 1.674, 0.080, 0.028, 0.036, 2.7], [0.06, 1.668, 0.082, 0.028, 0.038, 2.7], [0.18, 1.674, 0.068, 0.026, 0.030, 2.7], [0.27, 1.684, 0.054, 0.024, 0.024, 2.6], [0.33, 1.692, 0.038, 0.018, 0.018, 2.4]],
		{"mat": "hide", "mat2": "hide2", "eye": "round", "eye_r": 0.027, "brow_mat": "hide2", "lip": "gold", "teeth": [9, 0.40, 0.95, 0.024]})
	var S = got[0]
	# a gold nasal down the snout, like a helmet's, broad at the brow
	f.mx = 1.0
	B.P("Nasal", S, F.uvs([[-16, 0.115], [0, 0.090], [16, 0.115], [12, 0.18], [13, 0.285], [0, 0.315], [-13, 0.285], [-12, 0.18]]), "gold", 0.0185, {"sink": 0.012, "fil": 0.004})
	B.P("NasalBlue", S, F.uvs([[-8, 0.135], [0, 0.122], [8, 0.135], [6, 0.18], [6.5, 0.268], [0, 0.283], [-6.5, 0.268], [-6, 0.18]]), "red", 0.0205, {"sink": 0.005, "fil": 0.003})
	B.both(func():
		var sx: float = f.mx
		# the ear tufts: an owl's - a tall horn in a gold cuff, two feather blades lying along it
		var base := Vector3(0.062, -0.035, 1.872)
		var pts: Array = []
		var rad: Array = []
		for i in 10:
			var t := i / 9.0
			pts.append(Vector3((base.x + 0.030 * t + 0.050 * t * t) * sx, base.y + 0.02 * t + 0.07 * t * t, base.z + 0.225 * t - 0.02 * t * t))
			rad.append([0.038 * pow(1 - t, 0.85) + 0.0015, 0.030 * pow(1 - t, 0.85) + 0.0015])
		sweep("Horn", pts, rad, {"mat": "horn", "seg": 12, "hint": Vector3(0, -1, 0)})
		var d: Vector3 = (pts[1] - pts[0]).normalized()
		lathe("HornCuff", pts[0] + d * 0.006, d, [[0.046, -0.026], [0.050, 0.0], [0.047, 0.008], [0.042, 0.010], [0.040, 0.018], [0.034, 0.020]], ["gold"], {"seg": 16})
		for q in [[0.030, 0.145, "hide2", 0.016], [0.052, 0.105, "red", 0.014]]:
			var a := Vector3(base.x + 0.012, base.y + q[0], base.z - 0.012)
			sweep("Tuft", [Vector3(a.x * sx, a.y, a.z), Vector3((a.x + 0.018) * sx, a.y + 0.014, a.z + q[1] * 0.45), Vector3((a.x + 0.036) * sx, a.y + 0.040, a.z + q[1] * 0.8), Vector3((a.x + 0.052) * sx, a.y + 0.066, a.z + q[1])],
				[[0.008, q[3] * 0.8], [0.009, q[3] * 1.25], [0.006, q[3] * 0.8], 0], {"mat": q[2], "seg": 8, "hint": Vector3(0, -1, 0.2)})
		# the feathers' disc round the owl's eye, fanning back over the cheek
		for i in 7:
			var a := deg_to_rad(-58.0 + 26.0 * i)
			var c: Vector3 = PB.spot(S, 0.42, 0.34, 0.012)
			var r := 0.040
			var p0 := c + Vector3(0.0, cos(a) * r, sin(a) * r)
			var p1 := c + Vector3(-0.002, cos(a) * (r + 0.036), sin(a) * (r + 0.036))
			f.pipe("EyeFeather", [p0, p0.lerp(p1, 0.55), p1], 0.0095, 0.003, {"mat": "hide2" if i % 2 else "horn", "seg": 6, "steps": 2, "flat": 0.4, "hint": Vector3(1, 0, 0)})
		# the laurel: gold leaves from over the brow back round the temple
		B.leaves("Laurel", S, PackedVector2Array([Vector2(34, 0.112), Vector2(47, 0.055), Vector2(56, 0.0), Vector2(62, -0.05), Vector2(60, -0.085)]), 9, 0.040, 0.0165))
	f.mx = 1.0
	grow("head", 1.10, {"lift": 0.030, "tilt": -4, "back": 0.03})       # (high and back: clear of its fists in a guard)


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark, "thigh": thigh_mark, "apron": m_owl, "back": back_mark, "pec": pec_mark,
		"buckle": func(surf: Callable, r: float) -> void: m_key(surf, r * 0.62, "red", {"walls": true})})
	body()
	head()
