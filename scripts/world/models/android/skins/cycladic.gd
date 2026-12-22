extends "res://scripts/world/models/android/skins/minoan.gd"
## The Cycladic android - the port of external/blender/automaton/cycladic.py: the Minoan android's build (minoan.gd) in
## the Cyclades' colours - pure white marble, its panels barely a shade off it, thin lines of blue and terracotta, a teal
## glow - under its own head: smooth, pale and abstract, an idol crossed with an ichthyosaur - a long smooth snout with
## rows of small teeth, a nose ridge like an idol's, tiny teal eyes, thin painted bands, and one flat dark fin standing
## on top of the skull. Its mark: a simple spiral. A laser rifle, no cape.


func _init() -> void:
	EXTRA_BONES = {}        # (no cape: no coat.B)


func materials(kit = null) -> void:
	super.materials(kit)
	k.M.merge({
		"armor": k.mat_toon("AUT_Armor", "#d8d5cb", {"shade": 0.62, "hi": 0.06}),
		"armor2": k.mat_toon("AUT_Armor2", "#bdbab0", {"shade": 0.64}),
		"joint": k.mat_toon("CYC_Joint", "#2f2d38", {"shade": 0.62}),
		"grey": k.mat_toon("CYC_LineBlue", "#2a62a0", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#aaa9a2", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#8f908d", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#10b8a4", 0.8),
		"glow_y": k.mat_glow("AUT_GlowY", "#70f0dc", 0.9),
		"gold": k.mat_toon("CYC_LineTerra", "#9c4a28", {"shade": 0.66}),
		"claw": k.mat_toon("CYC_ClawBone", "#b8b4a6", {"shade": 0.62}),
		"cloth": k.mat_toon("CYC_Cloth", "#d6d2c6", {"shade": 0.66}),
		"marble": k.mat_toon("CYC_MarbleSkin", "#d9d5ca", {"shade": 0.64}),
		"marble2": k.mat_toon("CYC_MarbleSkin2", "#bfbaad", {"shade": 0.66}),
		"fin": k.mat_toon("CYC_FinHide", "#1c2836", {"shade": 0.64}),
		"tooth": k.mat_toon("CYC_ToothBone", "#fbf9f2", {"shade": 0.64}),
		"eye": k.mat_glow("CYC_EyeGlow", "#18c8b4", 1.0),
		"rifle": k.mat_toon("MIN_RifleBody", "#f2f1ec", {"shade": 0.64, "hi": 0.08}),
		"rifle_d": k.mat_toon("MIN_RifleDark", "#3a3f4c", {"shade": 0.62, "hi": 0.1}),
		"rifle_t": k.mat_toon("MIN_RifleGold", "#3f86c9", {"shade": 0.66, "hi": 0.15}),
		"rifle_g": k.mat_glow("MIN_RifleGlow", "#4fe8d6", 1.8),
	}, true)
	paints("grey", "gold")


# ---------------------------------------------------------------- its mark: a spiral, thinly drawn

func m_thin(surf: Callable, r: float, mat = "paint", hand = 1.0, lift = 0.004, walls = true, o := {}) -> void:
	var a: Dictionary = k._kw(["mat", "paint", "hand", 1.0, "lift", 0.004, "walls", true], [mat, hand, lift, walls], o)
	stroke("Spiral", spiral_path(r * 0.06, r * 0.92, 2.25, {"n": 22, "hand": a["hand"], "a0": 3.14159}), 0.085 * r, surf, a["mat"],
		{"lift": a["lift"], "walls": a["walls"]})


func pauldron_mark(surf: Callable, r: float, sx: float) -> void:
	m_thin(roundel("PauldronDisc", surf, r, [[0.9, 0], [1.0, 1]], ["armor", "gold"]), r * 0.8, {"hand": sx})


func thigh_mark(surf: Callable, r: float, sx: float) -> void:
	m_thin(roundel("ThighDisc", surf, r, [[0.9, 0], [1.0, 1]], ["armor", "paint"]), r * 0.78, "gold",
		{"hand": sx})


func apron_mark(surf: Callable, r: float) -> void:
	m_thin(surf, r * 0.75)
	for vm in [[0.98, "gold"], [-0.98, "gold"], [-1.12, "paint"]]:
		var v: float = vm[0]
		stroke("ApronThin", [Vector2(-0.8 * r, v * r), Vector2(0.8 * r, v * r)], 0.05 * r, surf, vm[1], {"lift": 0.004, "walls": false})


func pec_mark(surf: Callable, r: float, sx: float) -> void:
	stroke("PecMark", [Vector2(-r, 0), Vector2(r, 0)], 0.22 * r, surf, "paint", {"lift": 0.004, "walls": false})


# ---------------------------------------------------------------- the head: an idol's, an ichthyosaur's

func head() -> void:
	k.bone("head")
	neck()
	k.bone("head")
	var PB = load("res://scripts/world/models/android/skins/people_body.gd")
	var B = PB.new(self)
	var f = B.f
	var F = PB.F

	var got: Array = B.beast([[-0.105, 1.786, 0.060, 0.066, 0.066, 2.2], [-0.03, 1.790, 0.086, 0.094, 0.080, 2.3], [0.07, 1.788, 0.082, 0.084, 0.076, 2.3],
		[0.18, 1.776, 0.060, 0.062, 0.058, 2.3], [0.30, 1.766, 0.042, 0.042, 0.040, 2.3], [0.42, 1.758, 0.028, 0.027, 0.026, 2.2], [0.50, 1.754, 0.015, 0.014, 0.013, 2.0]],
		[[-0.05, 1.680, 0.070, 0.024, 0.032, 2.3], [0.07, 1.680, 0.070, 0.022, 0.030, 2.3], [0.19, 1.692, 0.050, 0.020, 0.024, 2.3], [0.31, 1.706, 0.034, 0.016, 0.018, 2.2], [0.43, 1.720, 0.021, 0.012, 0.012, 2.1], [0.49, 1.730, 0.011, 0.007, 0.007, 2.0]],
		{"mat": "marble", "mat2": "marble2", "smooth": true, "eye": "none", "brow": false, "hinge": false, "teeth": [14, 0.44, 0.96, 0.012]})
	var S = got[0]
	f.mx = 1.0
	# the idol's face laid over it: a long brow and nose in one line, an inlaid seam round the face plate
	B.P("IdolBrow", S, F.uvs([[-58, -0.055], [58, -0.055], [62, 0.02], [44, 0.085], [15, 0.115], [9, 0.24], [6, 0.355], [-6, 0.355], [-9, 0.24], [-15, 0.115], [-44, 0.085], [-62, 0.02]]), "marble", 0.0075,
		{"step": 0.026, "r": 0.004, "fil": 0.012, "lift": func(p: Vector3) -> float: return 0.010 * exp(-pow(p.x / 0.012, 2.0)) * smoothstep(-0.06, -0.14, p.y) * smoothstep(-0.36, -0.28, p.y)})
	for q in [[0.262, 0.0045, "paint"], [0.277, 0.0030, "gold"], [0.395, 0.0045, "paint"]]:
		B.trim("SnoutBand", S, F.uvs(range(0, 360, 20).map(func(a): return [a, q[0]])), q[1], {"mat": q[2], "h": 0.0045, "step": 0.012, "sink": 0.004, "closed": true, "r": 0.001})
	# the fin: a thin dark blade swept back off the crown, rays down it, seated in a marble keel
	var foot := [Vector3(0, -0.075, 1.880), Vector3(0, 0.0, 1.888), Vector3(0, 0.075, 1.870)]
	f.pipe("FinKeel", foot, 0.018, 0.014, {"mat": "marble2", "seg": 10, "steps": 4, "flat": 0.9, "hint": Vector3(0, 0, 1)})
	var rings: Array = []
	for i in 9:
		var t := i / 8.0
		var y0 := lerpf(-0.070, 0.105, pow(t, 0.75)) + 0.02 * t * t
		var y1 := lerpf(0.072, 0.135, t * t)
		var z := 1.880 + 0.205 * t
		var w := lerpf(0.0105, 0.0025, t)
		var ring: Array = []
		for a in 10:
			var b := TAU * a / 10.0
			ring.append(Vector3(sin(b) * w, lerpf(y0, y1, 0.5 - 0.5 * cos(b)), z))
		rings.append(ring)
	f._skin("Fin", rings, "fin")
	B.both(func():
		for i in 5:
			var t := (i + 1) / 6.0
			f.pipe("FinRay", [Vector3(0.0088, lerpf(-0.05, 0.062, t), 1.890), Vector3(0.0072, lerpf(0.012, 0.096, t), 1.965), Vector3(0.0038, lerpf(0.082, 0.126, t), 2.050)], 0.0030, 0.0012, {"mat": "paint" if i % 2 else "marble2", "seg": 5, "steps": 3})
		# the eye: small, teal, in a ring of blue; the painted spiral behind it
		var uv: Vector2 = PB.at_side(S, 0.36, 0.20)
		var n: Vector3 = F.nrm(S, uv)
		var c: Vector3 = S.at(uv)
		f.lathe("EyeRing", c, n, [[0.0205, -0.006], [0.0205, 0.004], [0.0175, 0.007], [0.0145, 0.005]], {"mat": "paint", "seg": 20})
		f.lathe("EyeBed", c, n, [[0.0150, 0.003], [0.0, 0.004]], {"mat": "joint", "seg": 16})
		f.lathe("Eye", c, n, [[0.0100, 0.003], [0.0080, 0.007], [0.0, 0.009]], {"mat": "eye", "seg": 14, "split": 0.0})
		m_thin(B.on(S, PB.at_side(S, 0.15, -0.22), 0.0), 0.040, "gold", {"hand": f.mx, "lift": 0.0025})
		for i in 3:
			B.trim("CheekLine", S, F.see(func(a: float, t: float) -> Vector2: return PB.at_side(S, a, t), [[0.34 + i * 0.03, -0.10], [0.31 + i * 0.03, -0.42], [0.33 + i * 0.03, -0.72]], false, 4), 0.0032, {"mat": "paint" if i != 1 else "gold", "h": 0.0014, "r": 0.0008}))
	f.mx = 1.0
	grow("head", 1.10, {"lift": 0.030, "tilt": -2, "back": 0.03})       # (high and back: clear of its fists in a guard)


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark, "thigh": thigh_mark, "apron": apron_mark,
		"back": func(surf: Callable, r: float) -> void: m_thin(surf, r * 0.7, "gold"),
		"pec": pec_mark,
		"buckle": func(surf: Callable, r: float) -> void: m_thin(surf, r * 0.8, "armor")})
	body()
	head()
