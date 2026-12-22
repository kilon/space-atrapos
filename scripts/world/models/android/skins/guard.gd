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
		"armor": k.mat_toon("AUT_Armor", "#dcae72", {"shade": 0.62, "hi": 0.06, "tint": [0.95, 0.88, 0.92]}),
		"armor2": k.mat_toon("AUT_Armor2", "#b97e44", {"shade": 0.64, "tint": [0.95, 0.88, 0.92]}),
		"joint": k.mat_toon("GRD_Joint", "#33221f", {"shade": 0.62}),
		"grey": k.mat_toon("GRD_Blue", "#1d4468", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#861a10", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#58130e", {"shade": 0.66}),
		"glow": k.mat_glow("AUT_Glow", "#f05a08", 0.7),
		"glow_y": k.mat_glow("AUT_GlowY", "#ff9a20", 0.8),
		"gold": k.mat_toon("GRD_Gold", "#d08c28", {"shade": 0.66, "hi": 0.15}),
		"horn": k.mat_toon("GRD_HornBone", "#d8b684", {"shade": 0.64, "hi": 0.05}),
		"claw": k.mat_toon("GRD_ClawGold", "#c98a26", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("GRD_Cloth", "#d9bb8c", {"shade": 0.66}),
		"rifle": k.mat_toon("MIN_RifleBody", "#7d9a3a", {"shade": 0.64, "hi": 0.08}),
		"rifle_d": k.mat_toon("MIN_RifleDark", "#3a3020", {"shade": 0.62, "hi": 0.1}),
		"rifle_t": k.mat_toon("MIN_RifleGold", "#d8b23a", {"shade": 0.66, "hi": 0.15}),
		"rifle_g": k.mat_glow("MIN_RifleGlow", "#c8ff5a", 1.8),
	}, true)
	paints("grey", "red")


## A target: rings of red and sand.
func pauldron_mark(surf: Callable, r: float, sx: float) -> void:
	roundel("PauldronDisc", surf, r, [[0.2, 0], [0.42, 1], [0.64, 0], [0.84, 1], [1.0, 0]], ["red", "armor"])


func make() -> void:
	materials()
	style({"pauldron": pauldron_mark,
		"frill": {"band": "red", "line": "paint", "rim": "armor2", "petal": "paint", "heart": "red", "spiral": "paint", "stud": "horn",
			"rib": "armor2"}})
	body()
	head()
