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
		"armor": k.mat_toon("AUT_Armor", "#a8221f", {"shade": 0.62, "hi": 0.06}),
		"armor2": k.mat_toon("AUT_Armor2", "#e3d7b9", {"shade": 0.64}),
		"joint": k.mat_toon("SPA_Joint", "#232328", {"shade": 0.62}),
		"grey": k.mat_toon("SPA_Grey", "#4b4b54", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#dccfa9", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#33333a", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#ff9a1e", 1.7),
		"glow_y": k.mat_glow("AUT_GlowY", "#ffd66a", 1.8),
		"gold": k.mat_toon("SPA_Gold", "#e6b23a", {"shade": 0.66, "hi": 0.15}),
		"claw": k.mat_toon("SPA_ClawBronze", "#9a6a2e", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("SPA_Cloth", "#7e1716", {"shade": 0.66}),
		"head": k.mat_toon("SPA_HeadBronze", "#93602c", {"shade": 0.64, "hi": 0.1}),
		"head2": k.mat_toon("SPA_JawBronze", "#6f4620", {"shade": 0.66, "hi": 0.1}),
		"crest": k.mat_toon("SPA_Crest", "#c41f1c", {"shade": 0.64}),
		"tooth": k.mat_toon("SPA_ToothBone", "#f3ecd8", {"shade": 0.64}),
		"eye": k.mat_glow("SPA_EyeGlow", "#ff8a1a", 1.8),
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
func pauldron_mark(at, axis, r: float, sx: float) -> void:
	m_lambda(roundel("PauldronDisc", at, axis, r, [[0.82, 0], [1.0, 1]], ["armor", "gold"]), r * 0.74)


func thigh_mark(at, axis, r: float, sx: float) -> void:
	roundel("ThighDisc", at, axis, r, [[0.24, 1], [0.6, 0], [0.78, 1], [1.0, 0]], ["armor2", "gold"], {"h": 0.012, "seg": 14})


func pec_mark(surf: Callable, r: float, sx: float) -> void:
	m_lambda(surf, r, {"lift": 0.004, "walls": false})


# ---------------------------------------------------------------- the head: a tyrannosaur, crested

func head() -> void:
	k.bone("head")
	neck()
	var st := [[0.1, 0.08, 1.87, 1.70], [0.02, 0.102, 1.9, 1.69], [-0.08, 0.104, 1.9, 1.695], [-0.17, 0.094, 1.885, 1.70],
		[-0.26, 0.085, 1.868, 1.705], [-0.33, 0.077, 1.852, 1.71], [-0.375, 0.064, 1.832, 1.716]]
	hull("Skull", st, "head", {"n": 3.2})
	var jaw := [[0.05, 0.088, 1.702, 1.626], [-0.08, 0.092, 1.702, 1.618], [-0.22, 0.082, 1.706, 1.63], [-0.32, 0.069, 1.71, 1.648],
		[-0.362, 0.056, 1.712, 1.662]]
	hull("Jaw", jaw, "head2", {"n": 3.2, "seg": 16})
	var ys: Array = []
	for kk in 10:
		ys.append(-0.07 - 0.031 * kk)
	jaw_teeth("Teeth", st, ys, [0.028, 0.036, 0.03, 0.038, 0.032, 0.038, 0.03, 0.034, 0.028, 0.03], {"inset": 0.9})
	var ylow: Array = []
	for y in ys.slice(1, 9):
		ylow.append(y - 0.015)
	jaw_teeth("TeethLow", jaw, ylow, 0.02, {"inset": 0.97, "up": true, "drop": 0.004})
	var front: Array = []
	for x in [-0.042, -0.014, 0.014, 0.042]:
		front.append(Vector3(x, -0.378 + absf(x) * 0.25, 1.724))
	teeth("TeethFront", front, 0.032, "tooth")
	# the crest: a gold holder along the skull and down the neck, the red plume standing in it
	var top: Array = []
	var rs := st.duplicate()
	rs.reverse()
	for s in rs.slice(1, 6):
		top.append(Vector3(0, s[0], s[2] + 0.002))
	var holder: Array = []
	for i in 7:
		holder.append([0.012, 0.022])
	sweep("CrestHolder", top + [Vector3(0, 0.125, 1.84), Vector3(0, 0.15, 1.74)], holder, {"mat": "gold", "seg": 6, "tip": false})
	var base := [[0.255, 1.872], [0.17, 1.888], [0.08, 1.902], [-0.02, 1.902], [-0.1, 1.874], [-0.132, 1.82], [-0.15, 1.73]]
	var arc := [[-0.205, 1.7], [-0.225, 1.82], [-0.2, 1.93], [-0.135, 2.015], [-0.03, 2.062], [0.075, 2.07], [0.17, 2.045], [0.24, 1.995],
		[0.285, 1.93]]
	var plume: Array = []
	for i in arc.size() - 1:                     # (the plume's top: bristles, a little ragged)
		for kk in 3:
			var t := kk / 3.0
			var u: float = arc[i][0] + (arc[i + 1][0] - arc[i][0]) * t
			var v: float = arc[i][1] + (arc[i + 1][1] - arc[i][1]) * t
			var out := 1.0 + (0.028 if (i * 3 + kk) % 2 else 0.0)
			plume.append([u * out, 1.9 + (v - 1.9) * out])
	plume.append(arc[arc.size() - 1])
	slab("Crest", base + plume, Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, -1, 0), {"thick": 0.056, "mat": "crest", "bevel": 0.018})
	for sx in [1.0, -1.0]:
		# a boss over the eye, the eye under it; the nostril
		k.ball("BrowBoss", Vector3(0.082 * sx, -0.105, 1.89), 0.034, "head", {"scale": Vector3(0.9, 1.5, 0.6), "seg": 10})
		eye(Vector3(0.1 * sx, -0.118, 1.835), Vector3(sx, -0.35, 0.05), 0.012, {"sock": "head2", "lit": "eye", "oval": 1.3})
		lathe("Nostril", Vector3(0.03 * sx, -0.35, 1.848), Vector3(0.5 * sx, -0.3, 1), [[0, 0.003], [0.009, 0.003], [0.012, -0.005]], ["joint"],
			{"seg": 8})
		# the cheek guard: a helmet's, rimmed with gold
		var ck := Vector3(0.103 * sx, -0.03, 1.765)
		var pts := [[-0.062, 0.05], [0.05, 0.05], [0.075, 0.0], [0.045, -0.06], [-0.03, -0.07], [-0.062, -0.02]]
		var rim: Array = []
		for p in pts:
			rim.append([p[0] * 1.12, p[1] * 1.12])
		slab("CheekRim", rim, ck, Vector3(sx, 0, 0), Vector3(0, -1, 0), {"thick": 0.014, "mat": "gold", "bevel": 0.003})
		slab("CheekGuard", pts, ck, Vector3(sx, 0, 0), Vector3(0, -1, 0), {"thick": 0.022, "mat": "head2", "bevel": 0.005})
	grow("head", 1.14, {"lift": 0.062, "tilt": -8, "back": 0.03})      # (high and back: clear of its fists in a guard)


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark, "thigh": thigh_mark,
		"apron": func(surf: Callable, r: float) -> void: m_lambda(surf, r * 0.95),
		"back": func(surf: Callable, r: float) -> void: m_lambda(surf, r * 0.8),
		"pec": pec_mark,
		"buckle": func(surf: Callable, r: float) -> void: m_lambda(surf, r * 0.75, "armor")})
	k.mirror(legs)
	body()
	head()
	k.mirror(arms)
	rifle()
