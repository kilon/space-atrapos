extends RefCounted
## The pirate's heavy rifle - a weapon of its own (gear "pirate_rifle"; Morpheas: Weapons > Pirate's heavy rifle): a fat
## barrel in its housing, two glowing cells along it, a flared muzzle, leather on the grip and stock, a scope. Made with
## the pirate's palette and its maker _at (skins/pirate.gd: the gun bone's axes), on its own skeleton: "grip" (its root -
## the wearer's "gun" bone at run time) and "gun.mag" (the magazine: its clip "reload"). The game leaves it off for a
## kit's weapon by its socket ("bone:gun"). A weapon's maker (build.gd build_gear; weapons/rifle.gd's header). No
## class_name (loaded by path).

const SOCKET := "gun"
const ROOT := "grip"
const CLIPS := {"reload": [1.4, false]}
const MAG := Vector3(0.0, 0.10, -0.025)    # the magazine's middle (the weapon's space: x side, y muzzle, z top)


static func bones(_s, _r) -> Dictionary:
	return {"gun.mag": [ROOT, MAG]}


## reload: the magazine drops out, waits, and is pushed home again.
static func pose(clip: String, t: float, _s, _r) -> Dictionary:
	if clip != "reload":
		return {}
	var u := t / float(CLIPS["reload"][0])
	var d := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.6, 0.9, u))
	return {"gun.mag": Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(-10.0) * d), MAG + Vector3(0, 0.02, -0.13) * d)}


## Its parts in the armature's space (s._at: along the muzzle, up, to the side from the gun bone's head).
static func make(s, k) -> void:
	k.bone("gun")
	k.box("Grip", Vector3(0.036, 0.048, 0.10), s._at(-0.012, -0.02), {"mat": "leather", "r": k.rot(-14), "bevel": 0.008})
	k.box("Guard", Vector3(0.016, 0.085, 0.012), s._at(0.035, -0.022), {"mat": "gun_o", "bevel": 0.0})
	k.box("Receiver", Vector3(0.07, 0.34, 0.105), s._at(0.06, 0.075), {"mat": "gun", "bevel": 0.012})
	k.box("ReceiverTrim", Vector3(0.074, 0.30, 0.018), s._at(0.06, 0.128), {"mat": "gun_o", "bevel": 0.004, "outline": 0.003})
	k.box("ReceiverPlate", Vector3(0.076, 0.12, 0.05), s._at(0.02, 0.07), {"mat": "armor2", "bevel": 0.006})
	k.box("Stock", Vector3(0.052, 0.21, 0.09), s._at(-0.205, 0.06), {"mat": "leather", "taper": [1.0, 0.72], "bevel": 0.012})
	k.box("StockPlate", Vector3(0.056, 0.03, 0.115), s._at(-0.315, 0.05), {"mat": "gun_o", "bevel": 0.006})
	k.tube("Housing", s._at(0.22, 0.075), s._at(0.56, 0.075), 0.05, 0.046, {"mat": "gun", "seg": 14})
	for side in [1.0, -1.0]:
		k.tube("Cell", s._at(0.27, 0.075, 0.05 * side), s._at(0.50, 0.075, 0.05 * side), 0.023, {"mat": "glow", "seg": 10, "outline": 0})
		for f in [0.265, 0.385, 0.505]:
			k.tube("CellBand", s._at(f - 0.012, 0.075, 0.05 * side), s._at(f + 0.012, 0.075, 0.05 * side), 0.027, {"mat": "gun_o", "seg": 10})
	k.tube("ForeBand", s._at(0.545, 0.075), s._at(0.575, 0.075), 0.055, {"mat": "gun_o", "seg": 14})
	k.box("ForeGrip", Vector3(0.042, 0.11, 0.05), s._at(0.27, 0.0), {"mat": "leather", "bevel": 0.008})
	k.tube("Barrel", s._at(0.55, 0.075), s._at(0.74, 0.075), 0.03, {"mat": "gun", "seg": 12})
	k.tube("Muzzle", s._at(0.70, 0.075), s._at(0.80, 0.075), 0.036, 0.05, {"mat": "gun", "seg": 14})
	k.tube("MuzzleRim", s._at(0.785, 0.075), s._at(0.805, 0.075), 0.053, {"mat": "gun_o", "seg": 14})
	k.tube("MuzzleGlow", s._at(0.80, 0.075), s._at(0.81, 0.075), 0.026, {"mat": "glow", "seg": 10, "outline": 0})
	k.bone("gun.mag")
	k.box("Mag", Vector3(0.045, 0.08, 0.11), s._at(0.10, -0.025), {"mat": "gun", "r": k.rot(8), "bevel": 0.008})
	k.bone("gun")
	k.tube("Scope", s._at(0.0, 0.158), s._at(0.17, 0.158), 0.022, {"mat": "gun", "seg": 10})
	k.tube("ScopeFront", s._at(0.15, 0.158), s._at(0.2, 0.158), 0.028, {"mat": "gun_o", "seg": 10})
	k.tube("ScopeLens", s._at(0.196, 0.158), s._at(0.204, 0.158), 0.02, {"mat": "eye", "seg": 8, "outline": 0})
