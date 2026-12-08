extends RefCounted
## The Minoan labrys - a weapon of its own (gear "minoan_axe"; Morpheas: Weapons > Minoan labrys): a long red haft, a
## gold butt and collar, the double blade at its end (two crescents, gold-rimmed, a red spiral painted on each face),
## its edges of light. Its own skeleton: "grip" (its root - the wearer's "gun" bone at run time) and "gun.head" (the
## blades, the collar and the rims - the axe's head on its haft). The Minoan palette's MIN_Axe* materials (the game
## hides the labrys by that prefix). A weapon's maker (build.gd build_gear). No class_name (loaded by path).

const SOCKET := "gun"
const ROOT := "grip"
const CLIPS := {}
const HEAD := Vector3(0.0, 0.70, 0.0)      # the head's middle on the haft (the weapon's space: x side, y up the haft)


static func _gat(fwd: float, up: float, side := 0.0) -> Vector3:
	var g := Vector3(0, -0.4, 1.2)
	return Vector3(g.x + side, g.y - fwd, g.z + up)


static func bones(_s, _r) -> Dictionary:
	return {"gun.head": [ROOT, HEAD]}


static func pose(_clip: String, _t: float, _s, _r) -> Dictionary:
	return {}


static func make(s, k) -> void:
	k.bone(SOCKET)
	k.tube("AHaft", _gat(-0.2, 0.0), _gat(0.66, 0.0), 0.022, {"mat": "axe_h", "seg": 10, "outline": 0})
	k.tube("AButt", _gat(-0.24, 0.0), _gat(-0.2, 0.0), 0.03, {"mat": "axe_t", "seg": 10, "outline": 0})
	k.bone("gun.head")
	k.tube("AHaftTop", _gat(0.66, 0.0), _gat(0.82, 0.0), 0.022, {"mat": "axe_h", "seg": 10, "outline": 0})
	k.tube("ACollar", _gat(0.66, 0.0), _gat(0.74, 0.0), 0.034, {"mat": "axe_t", "seg": 10, "outline": 0})
	for sg in [1.0, -1.0]:
		var blade := [[0.0, 0.03], [0.06, 0.06], [0.15, 0.2], [0.17, 0.26], [0.08, 0.27], [-0.08, 0.27], [-0.17, 0.26], [-0.15, 0.2], [-0.06, 0.06]]
		var pts: Array = []
		var rim: Array = []
		for p in blade:
			pts.append([p[0], p[1] * sg])
			rim.append([p[0] * 1.06, p[1] * sg * 1.04])
		s.slab("ABladeRim", rim, _gat(0.70, 0.0), Vector3(1, 0, 0), Vector3(0, -1, 0), {"thick": 0.012, "mat": "axe_t", "bevel": 0.0})
		s.slab("ABlade", pts, _gat(0.70, 0.0), Vector3(1, 0, 0), Vector3(0, -1, 0), {"thick": 0.02, "mat": "axe", "bevel": 0.005})
		k.tube("AEdge", _gat(0.53, 0.26 * sg), _gat(0.87, 0.26 * sg), 0.008, {"mat": "axe_g", "seg": 6, "outline": 0})
		for side in [1.0, -1.0]:
			s.m_spiral(s.flat(_gat(0.70, 0.165 * sg, 0.01 * side), Vector3(side, 0, 0)), 0.055, "axe_r", {"hand": side, "lift": 0.003,
				"name": "ASpiral", "walls": false})
