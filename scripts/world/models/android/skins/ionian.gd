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
		"armor": k.mat_toon("AUT_Armor", "#d9d6cc", {"shade": 0.62, "hi": 0.06}),
		"armor2": k.mat_toon("AUT_Armor2", "#b0b3ba", {"shade": 0.64}),
		"joint": k.mat_toon("ION_Joint", "#2b2a3a", {"shade": 0.62}),
		"grey": k.mat_toon("ION_Blue", "#2f59a6", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#142c78", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#0d1c4e", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#1a78f0", 0.85),
		"glow_y": k.mat_glow("AUT_GlowY", "#80baff", 0.9),
		"gold": k.mat_toon("ION_Gold", "#d09a30", {"shade": 0.66, "hi": 0.15}),
		"claw": k.mat_toon("ION_ClawGold", "#c08e2c", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("ION_Cloth", "#d8d4c8", {"shade": 0.66}),
		"head": k.mat_toon("ION_LapisArmor", "#17307e", {"shade": 0.64, "hi": 0.08}),
		"head2": k.mat_toon("ION_LapisArmor2", "#0e1e52", {"shade": 0.66, "hi": 0.08}),
		"tube": k.mat_toon("ION_TubeGold", "#cf982e", {"shade": 0.66, "hi": 0.15}),
		"eye": k.mat_glow("ION_EyeGlow", "#ffbe30", 0.9),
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


func pauldron_mark(surf: Callable, r: float, sx: float) -> void:
	m_volute(roundel("PauldronDisc", surf, r, [[0.86, 0], [1.0, 1]], ["red", "gold"]), r * 0.74)


func thigh_mark(surf: Callable, r: float, sx: float) -> void:
	m_spiral(roundel("ThighDisc", surf, r, [[0.84, 0], [1.0, 1]], ["armor2", "gold"]), r * 0.8, "red",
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
	k.bone("head")
	var PB = load("res://scripts/world/models/android/skins/people_body.gd")
	var B = PB.new(self)
	var f = B.f
	var F = PB.F

	var got: Array = B.beast([[-0.10, 1.782, 0.062, 0.068, 0.068, 2.4], [-0.02, 1.786, 0.090, 0.092, 0.082, 2.6], [0.08, 1.782, 0.088, 0.084, 0.078, 2.6],
		[0.17, 1.772, 0.070, 0.064, 0.064, 2.6], [0.26, 1.758, 0.056, 0.046, 0.046, 2.8], [0.34, 1.746, 0.058, 0.032, 0.030, 3.2], [0.385, 1.740, 0.056, 0.024, 0.022, 3.4]],
		[[-0.05, 1.676, 0.076, 0.026, 0.034, 2.6], [0.07, 1.672, 0.076, 0.026, 0.034, 2.6], [0.19, 1.682, 0.058, 0.024, 0.026, 2.6], [0.30, 1.694, 0.050, 0.018, 0.018, 3.0], [0.375, 1.700, 0.048, 0.014, 0.014, 3.4]],
		{"mat": "head", "mat2": "head2", "eye": "round", "eye_r": 0.018, "brow_mat": "head2", "lip": "tube"})
	var S = got[0]
	f.mx = 1.0
	# the bill: broad and flat, tipped with gold, a rolled lip round it
	var U = PB.along([[0.315, 1.750, 0.064, 0.038, 0.036, 3.2], [0.36, 1.744, 0.072, 0.032, 0.026, 3.4], [0.405, 1.738, 0.072, 0.024, 0.020, 3.4], [0.435, 1.734, 0.056, 0.014, 0.014, 3.0]])
	f.core("Bill", U, 0.316, 0.434, {"seg": 24, "nv": 5, "mat": "tube"})
	var L = PB.along([[0.315, 1.698, 0.056, 0.016, 0.022, 3.2], [0.37, 1.702, 0.062, 0.013, 0.017, 3.4], [0.415, 1.706, 0.050, 0.009, 0.010, 3.0]])
	f.core("BillLow", L, 0.316, 0.414, {"seg": 20, "nv": 4, "mat": "tube"})
	for s in [0.322, 0.372]:
		B.trim("BillBand", U, F.uvs(range(-118, 119, 14).map(func(a): return [a, s])), 0.007, {"mat": "head2" if s > 0.35 else "gold", "h": 0.005})
	# the crest: a long hollow horn of gold sweeping back from the snout over the neck, ringed, fluted, belled at its end
	var path := [Vector3(0, -0.185, 1.826), Vector3(0, -0.12, 1.868), Vector3(0, -0.03, 1.912), Vector3(0, 0.07, 1.957), Vector3(0, 0.17, 1.998), Vector3(0, 0.27, 2.030), Vector3(0, 0.355, 2.050), Vector3(0, 0.415, 2.060)]
	var rad := [[0.014, 0.022], [0.032, 0.036], [0.040, 0.040], [0.040, 0.037], [0.037, 0.033], [0.033, 0.029], [0.030, 0.026], [0.034, 0.030]]
	sweep("Crest", path, rad, {"mat": "tube", "seg": 16, "tip": false})
	var end: Vector3 = (path[7] - path[6]).normalized()
	lathe("CrestBell", path[7], end, [[0.0, -0.004], [0.022, -0.002], [0.027, 0.014], [0.033, 0.012], [0.037, 0.0], [0.034, -0.012], [0.029, -0.016]], ["head2", "tube"], {"seg": 18})
	for i in range(1, 7):
		var p0: Vector3 = path[i]
		var p1: Vector3 = path[i + 1]
		for w in [[0.25, 0.42, 0.0045, "head"], [0.46, 0.52, 0.0035, "gold"]]:
			var a: Array = rad[i]
			var b: Array = rad[i + 1]
			var ra := [lerpf(a[0], b[0], w[0]) + w[2], lerpf(a[1], b[1], w[0]) + w[2]]
			var rb := [lerpf(a[0], b[0], w[1]) + w[2], lerpf(a[1], b[1], w[1]) + w[2]]
			sweep("CrestBand", [p0.lerp(p1, w[0]), p0.lerp(p1, w[1])], [ra, rb], {"mat": w[3], "seg": 16, "tip": false})
	sweep("CrestStrut", [Vector3(0, 0.055, 1.850), Vector3(0, 0.10, 1.90), Vector3(0, 0.135, 1.962)], [[0.012, 0.020], [0.010, 0.015], [0.010, 0.013]], {"mat": "gold", "seg": 8, "tip": false})
	B.both(func():
		# the scroll on the cheek: the capital's volute, in relief
		m_spiral(B.on(S, PB.at_side(S, 0.17, -0.36), 0.0165), 0.044, "gold", {"hand": f.mx, "lift": 0.004, "turns": 2.2, "w": 0.15, "name": "CheekScroll"})
		B.leaves("Palmette", S, PackedVector2Array([Vector2(44, 0.03), Vector2(52, -0.02), Vector2(58, -0.07)]), 5, 0.034, 0.0135))
	f.mx = 1.0
	grow("head", 1.10, {"lift": 0.030, "tilt": -4, "back": 0.04})      # (high and back: clear of its fists in a guard)


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark, "thigh": thigh_mark, "apron": apron_mark,
		"back": func(surf: Callable, r: float) -> void: m_volute(surf, r * 0.8, "red"),
		"pec": pec_mark,
		"buckle": func(surf: Callable, r: float) -> void: m_volute(surf, r * 0.85, "red")})
	body()
	head()
