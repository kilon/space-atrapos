extends "res://scripts/world/models/android/skins/minoan.gd"
## The Minoan palace guard - the port of external/blender/automaton/guard.py: the Minoan android's build (minoan.gd) in
## the guard's palette - sand and ochre ceramic over a dark red-brown frame, red and blue paint, a glowing orange core -
## its frill banded red with blue spirals and red-and-blue petals, target roundels on the pauldrons, blue spirals on the
## thighs, the lily on its apron - with a laser rifle and no cape.


func _init() -> void:
	EXTRA_BONES = {}        # (no cape: no coat.B)


func materials(kit = null) -> void:
	super.materials(kit)
	k.M.merge({
		"armor": k.mat_toon("AUT_Armor", "#f4c47c", {"shade": 0.62, "hi": 0.06, "tint": [0.95, 0.88, 0.92]}),
		"armor2": k.mat_toon("AUT_Armor2", "#da964a", {"shade": 0.64, "tint": [0.95, 0.88, 0.92]}),
		"joint": k.mat_toon("GRD_Joint", "#3d1a17", {"shade": 0.62}),
		"grey": k.mat_toon("GRD_Blue", "#24508c", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#c8281a", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#7c1a14", {"shade": 0.66}),
		"glow": k.mat_glow("AUT_Glow", "#ff8a1e", 1.7),
		"glow_y": k.mat_glow("AUT_GlowY", "#ffd860", 1.8),
		"gold": k.mat_toon("GRD_Gold", "#f0b030", {"shade": 0.66, "hi": 0.15}),
		"horn": k.mat_toon("GRD_HornBone", "#e6c07c", {"shade": 0.64, "hi": 0.05}),
		"claw": k.mat_toon("GRD_ClawGold", "#e8a628", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("GRD_Cloth", "#edd2a0", {"shade": 0.66}),
		"rifle": k.mat_toon("MIN_RifleBody", "#7d9a3a", {"shade": 0.64, "hi": 0.08}),
		"rifle_d": k.mat_toon("MIN_RifleDark", "#3a3020", {"shade": 0.62, "hi": 0.1}),
		"rifle_t": k.mat_toon("MIN_RifleGold", "#d8b23a", {"shade": 0.66, "hi": 0.15}),
		"rifle_g": k.mat_glow("MIN_RifleGlow", "#c8ff5a", 1.8),
	}, true)
	paints("grey", "red")


## A target: rings of red and sand.
func pauldron_mark(at, axis, r: float, sx: float) -> void:
	roundel("PauldronDisc", at, axis, r, [[0.2, 0], [0.42, 1], [0.64, 0], [0.84, 1], [1.0, 0]], ["red", "armor"], {"seg": 20})


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark,
		"frill": {"band": "red", "line": "paint", "rim": "armor2", "petal": "paint", "heart": "red", "spiral": "paint", "stud": "horn",
			"rib": "armor2"}})
	k.mirror(legs)
	body()
	head()
	k.mirror(arms)
	rifle()
