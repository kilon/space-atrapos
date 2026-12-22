extends "res://scripts/world/models/android/skins/minoan.gd"
## The Spartan android - the port of external/blender/automaton/spartan.py: the Minoan android's build (minoan.gd) in
## Sparta's colours - crimson plates and cream ones over a dark iron frame, gold trim, an amber glow - under its own
## head: a bronze tyrannosaur, heavy-jawed and toothed, orange eyes under brow bosses, cheek guards like a helmet's, and
## a tall red crest running front to back like a Spartan helmet's plume. Its mark: the gold lambda, on the pauldrons, the
## apron and the buckle. A laser rifle, no cape.


func _init() -> void:
	EXTRA_BONES = {}        # (no cape: no coat.B)


func materials(kit = null) -> void:
	super.materials(kit)
	k.M.merge({
		"armor": k.mat_toon("AUT_Armor", "#7e1512", {"shade": 0.62, "hi": 0.06}),
		"armor2": k.mat_toon("AUT_Armor2", "#bda67c", {"shade": 0.64}),
		"joint": k.mat_toon("SPA_Joint", "#232328", {"shade": 0.62}),
		"grey": k.mat_toon("SPA_Grey", "#4b4b54", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#b59a68", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#26262c", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#ff6a08", 0.75),
		"glow_y": k.mat_glow("AUT_GlowY", "#ffa630", 0.85),
		"gold": k.mat_toon("SPA_Gold", "#cd922c", {"shade": 0.66, "hi": 0.15}),
		"claw": k.mat_toon("SPA_ClawBronze", "#9a6a2e", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("SPA_Cloth", "#5e100e", {"shade": 0.66}),
		"head": k.mat_toon("SPA_HeadBronze", "#8a5626", {"shade": 0.64, "hi": 0.1}),
		"head2": k.mat_toon("SPA_JawBronze", "#5c3817", {"shade": 0.66, "hi": 0.1}),
		"crest": k.mat_toon("SPA_Crest", "#86120f", {"shade": 0.64}),
		"crest2": k.mat_toon("SPA_Crest2", "#5c0c0b", {"shade": 0.64}),
		"tooth": k.mat_toon("SPA_ToothBone", "#f3ecd8", {"shade": 0.64}),
		"eye": k.mat_glow("SPA_EyeGlow", "#ff5a08", 0.9),
		"rifle": k.mat_toon("MIN_RifleBody", "#8e1c1a", {"shade": 0.64, "hi": 0.08}),
		"rifle_d": k.mat_toon("MIN_RifleDark", "#26262b", {"shade": 0.62, "hi": 0.1}),
		"rifle_t": k.mat_toon("MIN_RifleGold", "#e6b23a", {"shade": 0.66, "hi": 0.15}),
		"rifle_g": k.mat_glow("MIN_RifleGlow", "#ffb03a", 1.8),
	}, true)
	paints("gold", "gold")


# ---------------------------------------------------------------- its mark

## The lambda of Lakedaimon: an upside-down V.
func m_lambda(surf: Callable, r: float, mat = "gold", lift = 0.005, walls = true, o := {}) -> void:
	var a: Dictionary = k._kw(["mat", "gold", "lift", 0.005, "walls", true], [mat, lift, walls], o)
	stroke("Lambda", [Vector2(-0.56 * r, -0.62 * r), Vector2(0, 0.72 * r), Vector2(0.56 * r, -0.62 * r)], 0.24 * r, surf, a["mat"],
		{"lift": a["lift"], "walls": a["walls"]})


## A hoplite's shield: crimson, rimmed with gold, the lambda on it.
func pauldron_mark(surf: Callable, r: float, sx: float) -> void:
	m_lambda(roundel("PauldronDisc", surf, r, [[0.82, 0], [1.0, 1]], ["armor", "gold"]), r * 0.74)


func thigh_mark(surf: Callable, r: float, sx: float) -> void:
	roundel("ThighDisc", surf, r, [[0.24, 1], [0.6, 0], [0.78, 1], [1.0, 0]], ["armor2", "gold"])


func pec_mark(surf: Callable, r: float, sx: float) -> void:
	m_lambda(surf, r, {"lift": 0.004, "walls": false})


# ---------------------------------------------------------------- the head: a tyrannosaur, crested

func head() -> void:
	k.bone("head")
	neck()
	k.bone("head")
	var PB = load("res://scripts/world/models/android/skins/people_body.gd")
	var B = PB.new(self)
	var f = B.f
	var F = PB.F

	var got: Array = B.beast([[-0.10, 1.784, 0.066, 0.074, 0.072, 2.5], [-0.03, 1.790, 0.098, 0.102, 0.090, 2.8], [0.07, 1.792, 0.106, 0.104, 0.092, 3.0],
		[0.16, 1.788, 0.096, 0.090, 0.082, 3.0], [0.25, 1.782, 0.086, 0.078, 0.072, 3.0], [0.33, 1.776, 0.076, 0.066, 0.062, 2.9], [0.385, 1.770, 0.058, 0.050, 0.050, 2.7]],
		[[-0.06, 1.672, 0.086, 0.030, 0.042, 2.8], [0.07, 1.664, 0.090, 0.030, 0.046, 2.8], [0.20, 1.670, 0.080, 0.028, 0.038, 2.8], [0.30, 1.680, 0.068, 0.026, 0.030, 2.7], [0.365, 1.690, 0.050, 0.020, 0.022, 2.5]],
		{"mat": "head", "mat2": "head2", "eye": "slit", "lit": "eye", "hinge": false, "lip": "gold", "teeth": [11, 0.42, 0.965, 0.034]})
	var S = got[0]
	f.mx = 1.0
	B.P("Nasal", S, F.uvs([[-13, 0.12], [0, 0.095], [13, 0.12], [11, 0.20], [12, 0.315], [0, 0.345], [-12, 0.315], [-11, 0.20]]), "gold", 0.0185, {"sink": 0.012, "fil": 0.004})
	# the crest: a gold holder along the skull, the plume standing in it - bristles in tufts, front to back and down the neck
	var line: Array = []
	for i in 23:
		var t := i / 22.0
		var a := lerpf(-28.0, 158.0, t)
		line.append(Vector3(0, 0.012 - 0.125 * cos(deg_to_rad(a + 28.0)) * (1.0 if t < 0.5 else 1.05), 1.795 + 0.118 * sin(deg_to_rad(clampf(a + 28.0, 0.0, 200.0)))))
	f.pipe("CrestHolder", line, 0.0155, 0.0155, {"mat": "gold", "seg": 8, "steps": 1, "flat": 1.0})
	var mid := Vector3(0, 0.012, 1.795)
	for i in 34:
		var t := i / 33.0
		var x := t * 22.0
		var j := mini(int(x), 21)
		var p: Vector3 = (line[j] as Vector3).lerp(line[j + 1], x - j)
		var o := (p - mid).normalized()
		o = (o + Vector3(0, 0.30, 0.10)).normalized()
		var L := (0.105 + 0.055 * sin(PI * minf(1.0, t * 1.15))) * (1.0 + (0.05 if i % 2 else -0.02))
		for sx in [1.0, -1.0]:
			f.pipe("Crest", [p + Vector3(0.007 * sx, 0, 0), p + o * L * 0.45 + Vector3(0.017 * sx, 0, 0), p + o * L * 0.8 + Vector3(0.0165 * sx, 0.004, 0), p + (o + Vector3(0, 0.12, 0)).normalized() * L + Vector3(0.010 * sx, 0, 0)],
				0.0125, 0.0165, {"mat": "crest" if (i + (1 if sx > 0 else 0)) % 3 else "crest2", "seg": 6, "steps": 1, "hint": Vector3(1, 0, 0)})
	B.both(func():
		# a boss over the eye; the helmet's cheek guard: long, pointed, rimmed with gold, the lambda on it
		var bp: Vector3 = PB.spot(S, 0.34, 0.90, 0.016)
		f.ball("BrowBoss", F.Ell.new(bp, [0.022, 0.044, 0.034, 0.018, 0.02], 2.0, Vector3(1, 0, 1)), {"mat": "head2", "seg": 10, "nv": 6})
		var G = F.Cyl.new([[1.83, 0, 0.0, 0.100, 0.1, 0.12, 0.11, 2.8], [1.76, 0, 0.0, 0.119, 0.1, 0.13, 0.12, 2.8], [1.64, 0, -0.01, 0.112, 0.1, 0.13, 0.11, 2.8]])
		B.P("CheekGuard", G, F.see(G.s, [[0.070, 1.808], [0.000, 1.800], [-0.044, 1.770], [-0.086, 1.706], [-0.100, 1.640], [-0.060, 1.632], [-0.010, 1.668], [0.045, 1.690], [0.078, 1.740]]), "armor", 0.013, {"under": true, "sink": 0.004})
		B.trim("CheekGold", G, F.see(G.s, [[0.066, 1.803], [0.000, 1.795], [-0.040, 1.766], [-0.081, 1.703], [-0.094, 1.645], [-0.061, 1.638], [-0.011, 1.674], [0.041, 1.696], [0.072, 1.742]]), 0.010, {"mat": "gold", "h": 0.0165, "closed": true, "sink": 0.002})
		m_lambda(B.on(G, G.s(0.006, 1.738), 0.0132), 0.036))
	f.mx = 1.0
	grow("head", 1.05, {"lift": 0.030, "tilt": -8, "back": 0.03})      # (high and back: clear of its fists in a guard)


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark, "thigh": thigh_mark,
		"apron": func(surf: Callable, r: float) -> void: m_lambda(surf, r * 0.95),
		"back": func(surf: Callable, r: float) -> void: m_lambda(surf, r * 0.8),
		"pec": pec_mark,
		"buckle": func(surf: Callable, r: float) -> void: m_lambda(surf, r * 0.75, "armor")})
	body()
	head()
