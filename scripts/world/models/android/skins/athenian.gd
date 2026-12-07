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
		"armor": k.mat_toon("AUT_Armor", "#f1ead8", {"shade": 0.62, "hi": 0.06}),
		"armor2": k.mat_toon("AUT_Armor2", "#d2cab4", {"shade": 0.64}),
		"joint": k.mat_toon("ATH_Joint", "#2a2533", {"shade": 0.62}),
		"grey": k.mat_toon("ATH_Blue", "#3767bd", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#1d3a8c", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#12255a", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#3fe0ff", 1.6),
		"glow_y": k.mat_glow("AUT_GlowY", "#c9f6ff", 1.7),
		"gold": k.mat_toon("ATH_Gold", "#e8b93c", {"shade": 0.66, "hi": 0.15}),
		"claw": k.mat_toon("ATH_ClawGold", "#d9a732", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("ATH_Cloth", "#f3eee1", {"shade": 0.66}),
		"hide": k.mat_toon("ATH_Hide", "#b9a583", {"shade": 0.64}),
		"hide2": k.mat_toon("ATH_Hide2", "#93815f", {"shade": 0.66}),
		"horn": k.mat_toon("ATH_HornBone", "#e0cfa8", {"shade": 0.64, "hi": 0.05}),
		"tooth": k.mat_toon("ATH_ToothBone", "#f6f1e2", {"shade": 0.64}),
		"eye": k.mat_glow("ATH_EyeGlow", "#ffd21e", 1.8),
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


func pauldron_mark(at, axis, r: float, sx: float) -> void:
	m_laurel(roundel("PauldronDisc", at, axis, r, [[0.88, 0], [1.0, 1]], ["red", "gold"]), r * 0.84)


func thigh_mark(at, axis, r: float, sx: float) -> void:
	m_key(roundel("ThighDisc", at, axis, r, [[0.84, 0], [1.0, 1]], ["armor2", "red"], {"h": 0.012, "seg": 14}), r * 0.42, "paint",
		{"flip": sx, "walls": true})


func back_mark(surf: Callable, r: float) -> void:
	m_laurel(surf, r * 0.9, "red")


func pec_mark(surf: Callable, r: float, sx: float) -> void:
	patch("PecMark", [[0, r], [0.6 * r, 0], [0, -r], [-0.6 * r, 0]], surf, "gold", {"lift": 0.004, "walls": false})


# ---------------------------------------------------------------- the head: a horned theropod, owl-eyed

func head() -> void:
	k.bone("head")
	neck()
	var st := [[0.09, 0.076, 1.86, 1.70], [0.02, 0.096, 1.89, 1.69], [-0.07, 0.098, 1.89, 1.695], [-0.16, 0.088, 1.868, 1.70],
		[-0.24, 0.076, 1.846, 1.705], [-0.3, 0.064, 1.826, 1.71], [-0.338, 0.05, 1.802, 1.716]]
	hull("Skull", st, "hide", {"n": 3.0})
	var jaw := [[0.04, 0.082, 1.702, 1.636], [-0.07, 0.086, 1.702, 1.628], [-0.2, 0.072, 1.706, 1.64], [-0.29, 0.056, 1.71, 1.656],
		[-0.325, 0.044, 1.712, 1.668]]
	hull("Jaw", jaw, "hide2", {"n": 3.0, "seg": 16})
	# the teeth: a row down each side of the upper jaw over the lower, smaller ones up from the lower, fangs across the front
	var ys: Array = []
	for kk in 9:
		ys.append(-0.075 - 0.031 * kk)
	jaw_teeth("Teeth", st, ys, [0.024, 0.03, 0.026, 0.032, 0.027, 0.03, 0.025, 0.027, 0.022], {"inset": 0.9})
	var ylow: Array = []
	for y in ys.slice(1, 8):
		ylow.append(y - 0.015)
	jaw_teeth("TeethLow", jaw, ylow, 0.017, {"inset": 0.97, "up": true, "drop": 0.004})
	var front: Array = []
	for x in [-0.03, -0.01, 0.01, 0.03]:
		front.append(Vector3(x, -0.34 + absf(x) * 0.25, 1.722))
	teeth("TeethFront", front, 0.026, "tooth")
	# a gold strip down the snout, like a helmet's nasal
	var nasal: Array = []
	for i in range(2, st.size()):
		nasal.append(Vector3(0, st[i][0], st[i][2] + 0.001))
	sweep("Nasal", nasal, [[0.004, 0.016], [0.004, 0.015], [0.004, 0.013], [0.004, 0.011], [0.004, 0.009]], {"mat": "gold", "seg": 6,
		"tip": false})
	for sx in [1.0, -1.0]:
		# the horn over the brow: tall and pointed, an owl's ear tuft; a gold ring round its root
		var base := Vector3(0.064 * sx, -0.03, 1.868)
		var pts: Array = []
		var rad: Array = []
		for i in 7:
			var t := i / 6.0
			pts.append(base + Vector3(sx * (0.03 * t + 0.04 * t * t), 0.02 * t + 0.05 * t * t, 0.225 * t))
			rad.append(0.041 * pow(1 - t, 0.9) + 0.002)
		sweep("Horn", pts, rad, {"mat": "horn", "seg": 10, "hint": Vector3(0, -1, 0)})
		sweep("HornRing", [pts[0] - Vector3(0, 0, 0.012), pts[0] + Vector3(0.004 * sx, 0, 0.022)], [0.047, 0.044], {"mat": "gold", "seg": 10,
			"tip": false, "hint": Vector3(0, -1, 0)})
		# a heavy brow, the eye under it: round and yellow, ringed with gold
		loft("Brow", Vector3(0.09 * sx, -0.045, 1.862), Vector3(0.08 * sx, -0.2, 1.842), [[0, 0.026, 0.018, 3], [1, 0.017, 0.012, 3]],
			{"mat": "hide2", "front": Vector3(sx, 0, 0.6), "seg": 8, "cap": 0.4})
		lathe("Eye", Vector3(0.095 * sx, -0.132, 1.806), Vector3(sx, -0.42, 0.05),
			[[0, 0.008, 2], [0.008, 0.008, 2], [0.022, 0.005, 1], [0.024, 0.009, 0], [0.031, 0.009, 0], [0.035, -0.012, 0]],
			["gold", "eye", "joint"], {"seg": 14})
		lathe("Nostril", Vector3(0.022 * sx, -0.312, 1.821), Vector3(0.3 * sx, -0.4, 1), [[0, 0.003], [0.007, 0.003], [0.009, -0.004]],
			["joint"], {"seg": 8})
		# the jaw's hinge: a round boss
		lathe("Hinge", Vector3(0.094 * sx, 0.02, 1.712), Vector3(sx, 0, 0), [[0, 0.014, 1], [0.014, 0.014, 1], [0.03, 0.01, 0],
			[0.034, -0.006, 0]], ["hide2", "gold"], {"seg": 12})
		# the cheek bone: a ridge from under the eye back to the hinge; knobs along the skull's edge
		sweep("Cheek", [Vector3(0.09 * sx, -0.2, 1.762), Vector3(0.099 * sx, -0.1, 1.756), Vector3(0.097 * sx, 0.0, 1.744)],
			[[0.01, 0.006], [0.014, 0.007], [0.011, 0.006]], {"mat": "hide2", "seg": 6, "tip": false, "hint": Vector3(sx, 0, 0)})
		for kk in 4:
			var y := 0.06 - 0.03 * kk
			var wz := at_y(st, y)
			k.ball("Knob", Vector3(wz[0] * 0.72 * sx, y, wz[1] - 0.012), 0.014, "hide2", {"seg": 6})
	grow("head", 1.2, {"lift": 0.062, "tilt": -4, "back": 0.03})       # (high and back: clear of its fists in a guard)


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark, "thigh": thigh_mark, "apron": m_owl, "back": back_mark, "pec": pec_mark,
		"buckle": func(surf: Callable, r: float) -> void: m_key(surf, r * 0.62, "red", {"walls": true})})
	k.mirror(legs)
	body()
	head()
	k.mirror(arms)
	rifle()
