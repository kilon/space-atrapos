extends "res://scripts/world/models/android/skins/minoan.gd"
## The Ionian android - the port of external/blender/automaton/ionian.py: the Minoan android's build (minoan.gd) in
## Ionia's colours - white marble plates over a dark frame, lapis-blue panels, gold trim, a blue glow - under its own
## head: a lapis hadrosaur, duck-billed (the bill tipped with gold), with a long golden hollow crest sweeping back over
## the neck, banded with lapis; a gold scroll on each cheek. Its mark: the volute, the Ionic capital's scroll, on the
## pauldrons, the apron and the buckle. A laser rifle, no cape.


func _init() -> void:
	EXTRA_BONES = {}        # (no cape: no coat.B)


func materials(kit = null) -> void:
	super.materials(kit)
	k.M.merge({
		"armor": k.mat_toon("AUT_Armor", "#f3f2ee", {"shade": 0.62, "hi": 0.06}),
		"armor2": k.mat_toon("AUT_Armor2", "#d5d8de", {"shade": 0.64}),
		"joint": k.mat_toon("ION_Joint", "#2b2a3a", {"shade": 0.62}),
		"grey": k.mat_toon("ION_Blue", "#4173d6", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#2243b0", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#162c78", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#3d9bff", 1.7),
		"glow_y": k.mat_glow("AUT_GlowY", "#bfe0ff", 1.8),
		"gold": k.mat_toon("ION_Gold", "#e9bb3e", {"shade": 0.66, "hi": 0.15}),
		"claw": k.mat_toon("ION_ClawGold", "#dcae36", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("ION_Cloth", "#f5f3ef", {"shade": 0.66}),
		"head": k.mat_toon("ION_LapisArmor", "#2747b2", {"shade": 0.64, "hi": 0.08}),
		"head2": k.mat_toon("ION_LapisArmor2", "#1b3384", {"shade": 0.66, "hi": 0.08}),
		"tube": k.mat_toon("ION_TubeGold", "#ecc040", {"shade": 0.66, "hi": 0.15}),
		"eye": k.mat_glow("ION_EyeGlow", "#ffe27a", 1.8),
		"rifle": k.mat_toon("MIN_RifleBody", "#eeeeea", {"shade": 0.64, "hi": 0.08}),
		"rifle_d": k.mat_toon("MIN_RifleDark", "#1f3a9a", {"shade": 0.62, "hi": 0.1}),
		"rifle_t": k.mat_toon("MIN_RifleGold", "#e9bb3e", {"shade": 0.66, "hi": 0.15}),
		"rifle_g": k.mat_glow("MIN_RifleGlow", "#5ab0ff", 1.8),
	}, true)
	paints("grey", "gold")


# ---------------------------------------------------------------- its mark

## The Ionic capital's scroll: two spirals joined by a band, the abacus over them.
func m_volute(surf: Callable, r: float, mat = "gold", lift = 0.005, walls = true, o := {}) -> void:
	var a: Dictionary = k._kw(["mat", "gold", "lift", 0.005, "walls", true], [mat, lift, walls], o)
	var a0 := deg_to_rad(90.0) - 1.6 * TAU
	var left := spiral_path(0.06 * r, 0.4 * r, 1.6, {"n": 14, "hand": -1.0, "a0": a0, "c": Vector2(-0.5 * r, -0.12 * r)})
	var right := spiral_path(0.06 * r, 0.4 * r, 1.6, {"n": 14, "hand": 1.0, "a0": a0, "c": Vector2(0.5 * r, -0.12 * r)})
	right.reverse()
	var kw := {"lift": a["lift"], "walls": a["walls"]}
	stroke("Volute", left + right, 0.13 * r, surf, a["mat"], kw)
	stroke("VoluteAbacus", [Vector2(-0.82 * r, 0.52 * r), Vector2(0.82 * r, 0.52 * r)], 0.13 * r, surf, a["mat"], kw)
	for s in [1.0, -1.0]:
		patch("VoluteEye", circle(0.09 * r, 8, Vector2(0.5 * r * s, -0.12 * r)), surf, a["mat"], kw)


func pauldron_mark(at, axis, r: float, sx: float) -> void:
	m_volute(roundel("PauldronDisc", at, axis, r, [[0.86, 0], [1.0, 1]], ["red", "gold"]), r * 0.74)


func thigh_mark(at, axis, r: float, sx: float) -> void:
	m_spiral(roundel("ThighDisc", at, axis, r, [[0.84, 0], [1.0, 1]], ["armor2", "gold"], {"h": 0.012, "seg": 14}), r * 0.8, "red",
		{"hand": sx})


## A column's head: the volute, the fluted shaft under it.
func apron_mark(surf: Callable, r: float) -> void:
	m_volute(func(u: float, v: float) -> Array: return surf.call(u, v + 0.42 * r), r * 0.8, "red")
	for kk in 4:
		var u := (kk - 1.5) * 0.3 * r
		stroke("Flute", [Vector2(u, 0.12 * r), Vector2(u, -0.95 * r)], 0.12 * r, surf, "paint" if kk % 2 else "red", {"lift": 0.004,
			"walls": false})


func pec_mark(surf: Callable, r: float, sx: float) -> void:
	m_spiral(surf, r, "gold", {"hand": sx, "lift": 0.004, "walls": false})


# ---------------------------------------------------------------- the head: a hadrosaur, its long hollow crest

func head() -> void:
	k.bone("head")
	neck()
	var st := [[0.09, 0.074, 1.855, 1.70], [0.01, 0.092, 1.88, 1.69], [-0.08, 0.088, 1.868, 1.698], [-0.17, 0.072, 1.836, 1.704],
		[-0.26, 0.058, 1.8, 1.71], [-0.33, 0.058, 1.77, 1.714, 3.4], [-0.385, 0.064, 1.752, 1.718, 3.6], [-0.415, 0.056, 1.744, 1.722, 3.6]]
	hull("Skull", st, "head", {"n": 2.8})
	hull("Bill", [[-0.33, 0.06, 1.772, 1.713, 3.4], [-0.385, 0.068, 1.755, 1.716, 3.6], [-0.422, 0.059, 1.746, 1.72, 3.6]], "tube",
		{"seg": 16, "cap": 0.6})
	var jaw := [[0.04, 0.078, 1.702, 1.642], [-0.08, 0.078, 1.702, 1.636], [-0.2, 0.06, 1.708, 1.65], [-0.32, 0.052, 1.716, 1.674, 3.4],
		[-0.4, 0.055, 1.722, 1.692, 3.6]]
	hull("Jaw", jaw, "head2", {"n": 2.8, "seg": 16})
	hull("JawBill", [[-0.335, 0.054, 1.718, 1.676, 3.4], [-0.405, 0.058, 1.723, 1.69, 3.6]], "tube", {"seg": 16, "cap": 0.5})
	# the crest: a long hollow tube of gold, out of the snout's line, back over the head and the neck; lapis bands round it
	var path := [Vector3(0, -0.2, 1.812), Vector3(0, -0.12, 1.86), Vector3(0, -0.03, 1.905), Vector3(0, 0.07, 1.95), Vector3(0, 0.17, 1.99),
		Vector3(0, 0.27, 2.024), Vector3(0, 0.36, 2.05), Vector3(0, 0.42, 2.063)]
	var rad := [[0.02, 0.03], [0.036, 0.038], [0.044, 0.04], [0.045, 0.038], [0.043, 0.035], [0.039, 0.032], [0.034, 0.028], [0.025, 0.021]]
	sweep("Crest", path, rad, {"mat": "tube", "seg": 12, "tip": false})
	sweep("CrestEnd", [path[path.size() - 1], Vector3(0, 0.44, 2.067)], [rad[rad.size() - 1], [0.01, 0.009]], {"mat": "tube", "seg": 12,
		"tip": false})
	for i in [3, 5]:
		var p0: Vector3 = path[i]
		var p1: Vector3 = path[i + 1]
		var rb := [rad[i][0] + 0.004, rad[i][1] + 0.004]
		sweep("CrestBand", [p0 + (p1 - p0) * 0.3, p0 + (p1 - p0) * 0.6], [rb, rb], {"mat": "head", "seg": 12, "tip": false})
	# the struts holding it over the neck
	sweep("CrestStrut", [Vector3(0, 0.07, 1.85), Vector3(0, 0.13, 1.96)], [[0.012, 0.016], [0.01, 0.012]], {"mat": "head2", "seg": 6,
		"tip": false})
	for sx in [1.0, -1.0]:
		lathe("Eye", Vector3(0.088 * sx, -0.115, 1.806), Vector3(sx, -0.35, 0.08),
			[[0, 0.007, 1], [0.014, 0.004, 1], [0.016, 0.008, 0], [0.022, 0.008, 0], [0.026, -0.01, 0]], ["tube", "eye"], {"seg": 12})
		loft("Brow", Vector3(0.084 * sx, -0.05, 1.848), Vector3(0.074 * sx, -0.18, 1.826), [[0, 0.02, 0.013, 3], [1, 0.013, 0.009, 3]],
			{"mat": "head2", "front": Vector3(sx, 0, 0.6), "seg": 8, "cap": 0.4})
		lathe("Nostril", Vector3(0.03 * sx, -0.36, 1.764), Vector3(0.4 * sx, -0.3, 1), [[0, 0.002], [0.008, 0.002], [0.01, -0.004]], ["joint"],
			{"seg": 8})
		# the scroll on the cheek
		m_spiral(flat(Vector3(0.0935 * sx, 0.0, 1.772), Vector3(sx, 0, 0)), 0.042, "tube", {"hand": sx, "lift": 0.004, "name": "CheekScroll"})
	grow("head", 1.18, {"lift": 0.052, "tilt": -4, "back": 0.04})      # (high and back: clear of its fists in a guard)


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark, "thigh": thigh_mark, "apron": apron_mark,
		"back": func(surf: Callable, r: float) -> void: m_volute(surf, r * 0.8, "red"),
		"pec": pec_mark,
		"buckle": func(surf: Callable, r: float) -> void: m_volute(surf, r * 0.85, "red")})
	k.mirror(legs)
	body()
	head()
	k.mirror(arms)
	rifle()
