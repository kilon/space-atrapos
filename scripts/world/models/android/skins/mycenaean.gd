extends "res://scripts/world/models/android/skins/minoan.gd"
## The Mycenaean android - the port of external/blender/automaton/mycenaean.py: the Minoan android's build (minoan.gd)
## in Mycenae's colours - bronze and gold plates over a dark frame, dark red panels, an amber glow - under its own head: a
## thick-domed pachycephalosaur made as a gold death mask - the dome dark red, ringed with gold studs, spikes behind it,
## knobs down the short snout, slit eyes under arched brows, small teeth. Its mark: the 8-petal rosette, on the
## pauldrons (ringed with studs), the thighs, the apron and the buckle. A laser rifle, no cape.


func _init() -> void:
	EXTRA_BONES = {}        # (no cape: no coat.B)


func materials(kit = null) -> void:
	super.materials(kit)
	k.M.merge({
		"armor": k.mat_toon("AUT_Armor", "#8f5a26", {"shade": 0.62, "hi": 0.08}),
		"armor2": k.mat_toon("AUT_Armor2", "#b9812f", {"shade": 0.64, "hi": 0.1}),
		"joint": k.mat_toon("MYC_Joint", "#2b1c13", {"shade": 0.62}),
		"grey": k.mat_toon("MYC_Grey", "#5e3c1f", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#5e120e", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#3a0c0a", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#ff7a0a", 0.75),
		"glow_y": k.mat_glow("AUT_GlowY", "#ffb038", 0.85),
		"gold": k.mat_toon("MYC_Gold", "#d29a30", {"shade": 0.66, "hi": 0.15}),
		"claw": k.mat_toon("MYC_ClawGold", "#c48e2c", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("MYC_Cloth", "#52100d", {"shade": 0.66}),
		"mask": k.mat_toon("MYC_MaskGold", "#cf982e", {"shade": 0.64, "hi": 0.15}),
		"mask2": k.mat_toon("MYC_JawGold", "#a87420", {"shade": 0.66, "hi": 0.12}),
		"dome": k.mat_toon("MYC_DomeRed", "#560f0b", {"shade": 0.66, "hi": 0.08}),
		"tooth": k.mat_toon("MYC_ToothBone", "#d8c6a0", {"shade": 0.64}),
		"eye": k.mat_glow("MYC_EyeGlow", "#ff7a10", 0.9),
		"rifle": k.mat_toon("MIN_RifleBody", "#b67c38", {"shade": 0.64, "hi": 0.08}),
		"rifle_d": k.mat_toon("MIN_RifleDark", "#3a2416", {"shade": 0.62, "hi": 0.1}),
		"rifle_t": k.mat_toon("MIN_RifleGold", "#f2c544", {"shade": 0.66, "hi": 0.15}),
		"rifle_g": k.mat_glow("MIN_RifleGlow", "#ffc04a", 1.8),
	}, true)
	paints("gold", "gold")


# ---------------------------------------------------------------- its mark

const PETAL := [[0, 0.24], [0.15, 0.52], [0.13, 0.84], [0, 1.0], [-0.13, 0.84], [-0.15, 0.52]]


## The rosette: eight petals round a boss.
func m_rosette(surf: Callable, r: float, mat = "gold", heart = "gold", lift = 0.005, walls = true, o := {}) -> void:
	var a: Dictionary = k._kw(["mat", "gold", "heart", "gold", "lift", 0.005, "walls", true], [mat, heart, lift, walls], o)
	for kk in 8:
		patch("Rosette", moved(PETAL, {"s": r, "ang": 45.0 * kk}), surf, a["mat"], {"lift": a["lift"], "walls": a["walls"]})
	patch("RosetteHeart", circle(0.19 * r, 8), surf, a["heart"], {"lift": a["lift"] + 0.003, "walls": a["walls"]})


func pauldron_mark(surf: Callable, r: float, sx: float) -> void:
	m_rosette(roundel("PauldronDisc", surf, r, [[0.8, 0], [1.0, 1]], ["red", "gold"]), r * 0.72)
	for kk in 12:                               # (studs round its rim)
		var ang := TAU * kk / 12
		k.ball("PauldronStud", surf.call(cos(ang) * r * 0.9, sin(ang) * r * 0.9)[0], 0.0075, "gold", {"seg": 6})


func thigh_mark(surf: Callable, r: float, sx: float) -> void:
	m_rosette(roundel("ThighDisc", surf, r, [[0.84, 0], [1.0, 1]], ["red", "gold"]), r * 0.74,
		{"lift": 0.004, "walls": false})


func pec_mark(surf: Callable, r: float, sx: float) -> void:
	m_rosette(surf, r * 0.9, {"lift": 0.004, "walls": false})


# ---------------------------------------------------------------- the head: a domed pachycephalosaur, a gold death mask

func head() -> void:
	k.bone("head")
	neck()
	k.bone("head")
	var PB = load("res://scripts/world/models/android/skins/people_body.gd")
	var B = PB.new(self)
	var f = B.f
	var F = PB.F

	var got: Array = B.beast([[-0.10, 1.776, 0.064, 0.070, 0.066, 2.4], [-0.03, 1.780, 0.096, 0.092, 0.084, 2.6], [0.06, 1.780, 0.100, 0.090, 0.084, 2.8],
		[0.14, 1.774, 0.084, 0.074, 0.072, 2.7], [0.21, 1.764, 0.064, 0.056, 0.056, 2.6], [0.27, 1.754, 0.047, 0.040, 0.042, 2.5], [0.31, 1.746, 0.032, 0.026, 0.030, 2.4]],
		[[-0.05, 1.674, 0.080, 0.028, 0.034, 2.7], [0.06, 1.668, 0.082, 0.028, 0.036, 2.7], [0.16, 1.676, 0.062, 0.026, 0.028, 2.6], [0.24, 1.686, 0.044, 0.022, 0.022, 2.5], [0.295, 1.694, 0.030, 0.016, 0.016, 2.4]],
		{"mat": "mask", "mat2": "mask2", "eye": "slit", "lit": "eye", "brow_mat": "mask2", "teeth": [8, 0.46, 0.94, 0.017]})
	var S = got[0]
	f.mx = 1.0
	# the helmet: a boar-tusk cap - two rows of ivory tusks between gold bands - under the dark red dome, a boss on top
	var c := Vector3(0, 0.004, 1.838)
	var D = F.Ell.new(c, [0.103, 0.122, 0.116, 0.128, 0.05], 2.2, Vector3(0, 0, 1), Vector3(0, -1, 0))
	f.ball("Dome", D, {"mat": "dome", "seg": 24, "nv": 14})
	for q in [[1.52, 0.013], [1.13, 0.009], [0.76, 0.010]]:
		var ring := PackedVector2Array()
		for i in 28:
			var a := TAU * i / 28.0
			ring.append(Vector2(cos(a), sin(a)) * float(q[0]))
		B.trim("DomeBand", D, ring, q[1], {"mat": "mask", "h": 0.0085, "closed": true})
	for row in [[1.46, 1.18, 22, 1.0], [1.09, 0.80, 18, -1.0]]:
		for i in int(row[2]):
			var a := TAU * (i + 0.5) / float(row[2])
			var lean: float = 0.055 * float(row[3])
			var p0: Vector3 = D.at(Vector2(cos(a), sin(a)) * float(row[0]))
			var pm: Vector3 = D.at(Vector2(cos(a + lean), sin(a + lean)) * lerpf(row[0], row[1], 0.5))
			var p1: Vector3 = D.at(Vector2(cos(a), sin(a)) * float(row[1]))
			f.pipe("Tusk", [p0, pm + (pm - c).normalized() * 0.002, p1], 0.0125, 0.0100, {"mat": "tooth", "seg": 6, "steps": 1, "flat": 0.6, "hint": (pm - c).normalized()})
	for i in 14:
		var a := TAU * (i + 0.5) / 14.0
		var p: Vector3 = D.at(Vector2(cos(a), sin(a)) * 1.52)
		f.ball("DomeStud", F.Ell.new(p + (p - c).normalized() * 0.007, [0.0085, 0.0085, 0.0085, 0.0085, 0.0085], 2.0, Vector3(0, 0, 1)), {"mat": "mask", "seg": 7, "nv": 5})
	var top := c + Vector3(0, 0, 0.128)
	f.lathe("DomeBoss", top, Vector3(0, 0, 1), [[0.040, -0.012], [0.040, 0.002], [0.034, 0.008], [0.022, 0.011], [0.016, 0.020], [0.018, 0.028], [0.012, 0.040], [0.0, 0.045]], {"mat": "mask", "seg": 18})
	# spikes behind the dome, knobs down the snout
	for i in 5:
		var a := deg_to_rad(-52 + 26 * i)
		sweep("Spike", [Vector3(0.088 * sin(a), 0.098 * cos(a), 1.812), Vector3(0.112 * sin(a), 0.130 * cos(a), 1.816), Vector3(0.130 * sin(a), 0.156 * cos(a), 1.834)], [0.017, 0.012, 0], {"mat": "mask2", "seg": 8})
	for q in [[0.165, 0.013], [0.205, 0.0115], [0.240, 0.010], [0.270, 0.0085]]:
		var p: Vector3 = S.at(Vector2(0, q[0]))
		f.lathe("SnoutKnob", p + Vector3(0, 0, 0.010), Vector3(0, -0.25, 1), [[q[1] * 1.1, -0.006], [q[1], 0.006], [q[1] * 0.6, 0.012], [0.0, 0.014]], {"mat": "mask2", "seg": 10})
	B.both(func():
		# the mask's chased lines: the arched brow, a moustache of gold curling on the cheek; a rosette for an ear
		B.trim("MaskLine", S, F.see(func(a: float, t: float) -> Vector2: return PB.at_side(S, a, t), [[0.66, 0.30], [0.60, -0.10], [0.48, -0.34], [0.34, -0.40], [0.24, -0.28]], false, 4), 0.0055, {"mat": "mask2", "h": 0.0205, "sink": 0.008, "step": 0.018})
		var e: Vector3 = PB.spot(S, 0.13, -0.30, 0.0)
		f.lathe("EarBack", Vector3(e.x - 0.004, e.y, e.z), Vector3(1, 0, 0), [[0.036, -0.01], [0.036, 0.018], [0.031, 0.022], [0.0, 0.022]], {"mat": "dome", "seg": 20})
		for i in 8:
			var a := TAU * i / 8.0
			f.ball("EarPetal", F.Ell.new(Vector3(e.x + 0.019, e.y + cos(a) * 0.019, e.z + sin(a) * 0.019), [0.005, 0.0085, 0.0085, 0.0085, 0.0085], 2.0, Vector3(1, 0, 0)), {"mat": "mask", "seg": 7, "nv": 5})
		f.lathe("EarHeart", Vector3(e.x + 0.016, e.y, e.z), Vector3(1, 0, 0), [[0.009, 0.0], [0.007, 0.009], [0.0, 0.011]], {"mat": "mask", "seg": 10}))
	f.mx = 1.0
	grow("head", 1.12, {"lift": 0.028, "tilt": 0, "back": 0.03})       # (high and back: clear of its fists in a guard)


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark, "thigh": thigh_mark,
		"apron": func(surf: Callable, r: float) -> void: m_rosette(surf, r * 0.95),
		"back": func(surf: Callable, r: float) -> void: m_rosette(surf, r * 0.8),
		"pec": pec_mark,
		"buckle": func(surf: Callable, r: float) -> void: m_rosette(surf, r * 0.8, "red", "red")})
	body()
	head()
