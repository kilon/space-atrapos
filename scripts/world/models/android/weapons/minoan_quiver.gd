extends RefCounted
## The Minoan quiver - a piece of its own (gear "minoan_quiver"; Morpheas: Weapons > Minoan quiver): a gold-rimmed
## tube on the back, four arrows of light in it. Worn with the laser bow (the bow's MIN_Bow* materials: hidden with
## it). Its own skeleton: one bone, "mount" - the wearer's "chest" bone at run time. A weapon's maker (build.gd
## build_gear). No class_name (loaded by path).

const SOCKET := "chest"
const ROOT := "mount"
const CLIPS := {}


static func bones(_s, _r) -> Dictionary:
	return {}


static func pose(_clip: String, _t: float, _s, _r) -> Dictionary:
	return {}


static func make(_s, k) -> void:
	k.bone(SOCKET)
	k.tube("BQuiver", Vector3(-0.1, 0.2, 1.22), Vector3(0.12, 0.23, 1.62), 0.05, {"mat": "bow_q", "seg": 12, "outline": 0})
	k.tube("BQuiverRim", Vector3(0.11, 0.23, 1.6), Vector3(0.125, 0.23, 1.63), 0.056, {"mat": "bow", "seg": 12, "outline": 0})
	for kk in 4:
		k.tube("BQuiverArrow", Vector3(0.10 + kk * 0.012 - 0.02, 0.23, 1.6), Vector3(0.15 + kk * 0.012 - 0.02, 0.24, 1.72), 0.007,
			{"mat": "bow_g", "seg": 5, "outline": 0})
