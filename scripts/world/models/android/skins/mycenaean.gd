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
		"armor": k.mat_toon("AUT_Armor", "#b67c38", {"shade": 0.62, "hi": 0.08}),
		"armor2": k.mat_toon("AUT_Armor2", "#dba842", {"shade": 0.64, "hi": 0.1}),
		"joint": k.mat_toon("MYC_Joint", "#2b1c13", {"shade": 0.62}),
		"grey": k.mat_toon("MYC_Grey", "#5e3c1f", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#801c17", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#4e100d", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#ffa826", 1.7),
		"glow_y": k.mat_glow("AUT_GlowY", "#ffe08a", 1.8),
		"gold": k.mat_toon("MYC_Gold", "#f2c544", {"shade": 0.66, "hi": 0.15}),
		"claw": k.mat_toon("MYC_ClawGold", "#e3b23a", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("MYC_Cloth", "#6f1814", {"shade": 0.66}),
		"mask": k.mat_toon("MYC_MaskGold", "#ecbc3c", {"shade": 0.64, "hi": 0.15}),
		"mask2": k.mat_toon("MYC_JawGold", "#c9962e", {"shade": 0.66, "hi": 0.12}),
		"dome": k.mat_toon("MYC_DomeRed", "#74160f", {"shade": 0.66, "hi": 0.08}),
		"tooth": k.mat_toon("MYC_ToothBone", "#f5eeda", {"shade": 0.64}),
		"eye": k.mat_glow("MYC_EyeGlow", "#ffb02a", 1.8),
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


func pauldron_mark(at, axis, r: float, sx: float) -> void:
	m_rosette(roundel("PauldronDisc", at, axis, r, [[0.8, 0], [1.0, 1]], ["red", "gold"]), r * 0.72)
	var fr: Basis = k.frame(axis, Vector3(0, 0, 1))
	for kk in 10:                               # (studs round its rim)
		var ang := TAU * kk / 10
		var p: Vector3 = k._v3(at) + fr * Vector3(cos(ang) * r * 0.9, 0.02, sin(ang) * r * 0.9)
		k.ball("PauldronStud", p, 0.011, "gold", {"seg": 6})


func thigh_mark(at, axis, r: float, sx: float) -> void:
	m_rosette(roundel("ThighDisc", at, axis, r, [[0.84, 0], [1.0, 1]], ["red", "gold"], {"h": 0.012, "seg": 14}), r * 0.74,
		{"lift": 0.004, "walls": false})


func pec_mark(surf: Callable, r: float, sx: float) -> void:
	m_rosette(surf, r * 0.9, {"lift": 0.004, "walls": false})


# ---------------------------------------------------------------- the head: a domed pachycephalosaur, a gold death mask

func head() -> void:
	k.bone("head")
	neck()
	var st := [[0.1, 0.072, 1.84, 1.70], [0.02, 0.098, 1.866, 1.69], [-0.07, 0.098, 1.862, 1.693], [-0.15, 0.084, 1.838, 1.70],
		[-0.22, 0.066, 1.808, 1.704], [-0.27, 0.05, 1.78, 1.708], [-0.305, 0.036, 1.758, 1.712]]
	hull("Skull", st, "mask", {"n": 2.9})
	var jaw := [[0.04, 0.082, 1.702, 1.64], [-0.07, 0.084, 1.702, 1.632], [-0.18, 0.064, 1.705, 1.646], [-0.26, 0.044, 1.709, 1.662],
		[-0.29, 0.034, 1.712, 1.672]]
	hull("Jaw", jaw, "mask2", {"n": 2.9, "seg": 16})
	var ys: Array = []
	for kk in 7:
		ys.append(-0.12 - 0.026 * kk)
	jaw_teeth("Teeth", st, ys, 0.016, {"inset": 0.9})
	# the dome: thick, dark red, a gold band and a ring of studs round its foot, spikes behind it
	k.ball("Dome", Vector3(0, 0.0, 1.862), 0.1, "dome", {"scale": Vector3(0.93, 1.16, 1.06), "seg": 16})
	lathe("DomeBand", Vector3(0, 0.0, 1.868), Vector3(0, 0, 1), [[0.0, -0.01], [0.098, -0.01], [0.1, 0.006], [0.09, 0.016], [0.0, 0.016]],
		["mask"], {"seg": 20, "up": Vector3(0, 1, 0), "oval": 0.82})
	for kk in 14:
		var ang := TAU * (kk + 0.5) / 14
		k.ball("DomeStud", Vector3(0.086 * cos(ang), 0.108 * sin(ang), 1.882), 0.0135, "mask", {"seg": 6})
	for kk in 5:
		var ang := deg_to_rad(-50 + 25 * kk)
		sweep("Spike", [Vector3(0.07 * sin(ang), 0.096 * cos(ang), 1.85), Vector3(0.105 * sin(ang), 0.135 * cos(ang), 1.868 - 0.02 * absi(kk - 2))],
			[0.016, 0], {"mat": "mask2", "seg": 6, "hint": Vector3(0, 0, 1)})
	for yr in [[-0.17, 0.014], [-0.215, 0.012], [-0.255, 0.011]]:
		k.ball("SnoutKnob", Vector3(0, yr[0], at_y(st, yr[0])[1] + 0.002), yr[1], "mask2", {"seg": 6})
	for sx in [1.0, -1.0]:
		# the mask's eye: a glowing slit between gold lids, under an arched brow
		eye(Vector3(0.079 * sx, -0.158, 1.79), Vector3(0.75 * sx, -0.62, 0.12), 0.011, {"sock": "mask2", "lit": "eye", "oval": 2.0})
		sweep("BrowArch", [Vector3(0.03 * sx, -0.212, 1.812), Vector3(0.062 * sx, -0.185, 1.828), Vector3(0.09 * sx, -0.135, 1.83),
			Vector3(0.099 * sx, -0.08, 1.816)], [0.006, 0.008, 0.008, 0.005], {"mat": "mask2", "seg": 6, "tip": false, "hint": Vector3(0, 0, 1)})
		sweep("CheekLine", [Vector3(0.05 * sx, -0.24, 1.75), Vector3(0.082 * sx, -0.17, 1.744), Vector3(0.098 * sx, -0.08, 1.74)],
			[0.004, 0.006, 0.004], {"mat": "mask2", "seg": 6, "tip": false, "hint": Vector3(0, 0, 1)})
		lathe("Nostril", Vector3(0.016 * sx, -0.288, 1.762), Vector3(0.4 * sx, -0.6, 1), [[0, 0.002], [0.005, 0.002], [0.007, -0.004]],
			["joint"], {"seg": 8})
		# the ear: a small rosette of gold
		lathe("Ear", Vector3(0.097 * sx, 0.025, 1.765), Vector3(sx, 0, 0), [[0, 0.016, 1], [0.012, 0.016, 1], [0.03, 0.01, 0],
			[0.034, -0.006, 0]], ["mask2", "dome"], {"seg": 12})
	grow("head", 1.22, {"lift": 0.052, "tilt": 0, "back": 0.03})       # (high and back: clear of its fists in a guard)


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark, "thigh": thigh_mark,
		"apron": func(surf: Callable, r: float) -> void: m_rosette(surf, r * 0.95),
		"back": func(surf: Callable, r: float) -> void: m_rosette(surf, r * 0.8),
		"pec": pec_mark,
		"buckle": func(surf: Callable, r: float) -> void: m_rosette(surf, r * 0.8, "red", "red")})
	k.mirror(legs)
	body()
	head()
	k.mirror(arms)
	rifle()
