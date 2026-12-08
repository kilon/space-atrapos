extends RefCounted
## The Minoan laser rifle - a weapon of its own (gear "minoan_rifle", and in each empire's colours: "guard_rifle",
## "athenian_rifle", "spartan_rifle", "mycenaean_rifle", "ionian_rifle", "cycladic_rifle" - build.gd GEAR; Morpheas:
## Weapons > Minoan laser rifle): a receiver with a gold trim, a sight, a stock and its butt, the fore-end with three
## glowing cells, the barrel, its rings and a muzzle of light, and the magazine - on its own bone, "gun.mag", that drops
## out and goes back in (its clip "reload"). Made with the wearer's palette (its skin's MIN_Rifle* materials: the game
## hides the rifle by that prefix) on its own skeleton: "grip" (its root - the wearer's "gun" bone at run time) and
## "gun.mag". A weapon's maker (build.gd build_gear; weapons/rifle.gd's header). No class_name (loaded by path).

const SOCKET := "gun"
const ROOT := "grip"
const CLIPS := {"reload": [1.4, false]}
const MAG := Vector3(0.0, 0.10, -0.025)    # the magazine's middle (the weapon's space: x side, y muzzle, z top)
const MAG_DROP := 0.13                     # m: how far it drops out


## A point of the rifle in the armature's space: `fwd` along the muzzle from the gun bone's head, `up`, `side`.
static func _gat(fwd: float, up: float, side := 0.0) -> Vector3:
	var g := Vector3(0, -0.4, 1.2)
	return Vector3(g.x + side, g.y - fwd, g.z + up)


static func bones(_s, _r) -> Dictionary:
	return {"gun.mag": [ROOT, MAG]}


## reload: the magazine drops out (a third of the clip), waits, and is pushed home again.
static func pose(clip: String, t: float, _s, _r) -> Dictionary:
	if clip != "reload":
		return {}
	var u := t / float(CLIPS["reload"][0])
	var d := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.6, 0.9, u))
	return {"gun.mag": Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(-10.0) * d), MAG + Vector3(0, 0.02, -MAG_DROP) * d)}


static func make(_s, k) -> void:
	k.bone(SOCKET)
	k.box("RGrip", Vector3(0.036, 0.048, 0.10), _gat(-0.012, -0.02), {"mat": "rifle_d", "r": k.rot(-14), "bevel": 0.008, "outline": 0})
	k.box("RReceiver", Vector3(0.068, 0.36, 0.10), _gat(0.07, 0.072), {"mat": "rifle", "bevel": 0.014, "outline": 0})
	k.box("RTrim", Vector3(0.072, 0.30, 0.018), _gat(0.07, 0.125), {"mat": "rifle_t", "bevel": 0.004, "outline": 0})
	k.box("RSight", Vector3(0.02, 0.07, 0.022), _gat(0.16, 0.144), {"mat": "rifle_d", "bevel": 0.004, "outline": 0})
	k.box("RStock", Vector3(0.05, 0.22, 0.08), _gat(-0.21, 0.058), {"mat": "rifle", "taper": [1.0, 0.8], "bevel": 0.014, "outline": 0})
	k.box("RButt", Vector3(0.056, 0.03, 0.11), _gat(-0.325, 0.05), {"mat": "rifle_d", "bevel": 0.008, "outline": 0})
	k.box("RFore", Vector3(0.064, 0.26, 0.08), _gat(0.36, 0.07), {"mat": "rifle_d", "bevel": 0.012, "outline": 0})
	for kk in 3:
		k.box("RCell", Vector3(0.07, 0.04, 0.05), _gat(0.29 + kk * 0.07, 0.07), {"mat": "rifle_g", "bevel": 0.006, "outline": 0})
	k.tube("RBarrel", _gat(0.48, 0.08), _gat(0.74, 0.08), 0.026, {"mat": "rifle", "seg": 12, "outline": 0})
	for kk in 2:
		k.tube("RRing", _gat(0.55 + kk * 0.08, 0.08), _gat(0.57 + kk * 0.08, 0.08), 0.032, {"mat": "rifle_t", "seg": 12, "outline": 0})
	k.tube("RMuzzle", _gat(0.72, 0.08), _gat(0.80, 0.08), 0.036, {"mat": "rifle_d", "seg": 12, "outline": 0})
	k.tube("RMuzzleGlow", _gat(0.795, 0.08), _gat(0.806, 0.08), 0.02, {"mat": "rifle_g", "seg": 10, "outline": 0})
	k.bone("gun.mag")
	k.box("RMag", Vector3(0.045, 0.08, 0.11), _gat(0.10, -0.025), {"mat": "rifle_d", "r": k.rot(8), "bevel": 0.008, "outline": 0})
