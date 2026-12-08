extends RefCounted
## The Minoan laser bow - a weapon of its own (gear "minoan_bow"; Morpheas: Weapons > Minoan laser bow): gold limbs
## curving back from the grip (held upright in the left hand), a string of light drawn back to the right hand, an
## arrow of light on it. Its own skeleton: "grip" (its root - the wearer's "gun" bone at run time), the limbs
## ("gun.limb.U", "gun.limb.D": they bend as it's drawn) and the string ("gun.string": the nock, with the arrow) - the
## string's ends ride the limbs' tips, its middle the nock (weights()). Its clip "draw": from slack to full draw (the
## pose it's held in). Its quiver is a piece of its own (minoan_quiver.gd). The Minoan palette's MIN_Bow* materials
## (the game hides the bow by that prefix). A weapon's maker (build.gd build_gear). No class_name (loaded by path).

const SOCKET := "gun"
const ROOT := "grip"
const CLIPS := {"draw": [1.2, false]}
const GRIP_Y := 0.26           # m along the muzzle: where the hand holds it
const TIP := 0.55              # m: the limbs' tips, up and down from the grip
const NOCK := Vector3(0.0, -0.075, 0.0)   # the string's middle at full draw (the weapon's space: x side, y muzzle, z top)
const SLACK := 0.29            # m: how far forward the string's middle sits undrawn
const BEND := 9.0              # degrees: how far the limbs spring forward undrawn


static func _gat(fwd: float, up: float, side := 0.0) -> Vector3:
	var g := Vector3(0, -0.4, 1.2)
	return Vector3(g.x + side, g.y - fwd, g.z + up)


static func bones(_s, _r) -> Dictionary:
	return {"gun.limb.U": [ROOT, Vector3(0, GRIP_Y, 0.05)], "gun.limb.D": [ROOT, Vector3(0, GRIP_Y, -0.05)], "gun.string": [ROOT, NOCK]}


## draw: slack (the string forward, the limbs straight) to full draw - eased.
static func pose(clip: String, t: float, _s, _r) -> Dictionary:
	if clip != "draw":
		return {}
	var slack := 1.0 - smoothstep(0.1, 0.85, t / float(CLIPS["draw"][0]))
	var a := deg_to_rad(BEND) * slack
	return {"gun.limb.U": Transform3D(Basis(Vector3(1, 0, 0), -a), Vector3(0, GRIP_Y, 0.05)),
		"gun.limb.D": Transform3D(Basis(Vector3(1, 0, 0), a), Vector3(0, GRIP_Y, -0.05)),
		"gun.string": Transform3D(Basis.IDENTITY, NOCK + Vector3(0, SLACK * slack, 0))}


static func make(s, k) -> void:
	k.bone(SOCKET)
	k.box("BGrip", Vector3(0.04, 0.05, 0.12), _gat(GRIP_Y, 0.0), {"mat": "bow_q", "bevel": 0.01, "outline": 0})
	for sg in [1.0, -1.0]:
		var pts: Array = [_gat(GRIP_Y, 0.05 * sg)]
		for kk in range(1, 7):
			var t := kk / 6.0
			pts.append(_gat(GRIP_Y - 0.05 * t * t - 0.02 * sin(t * PI), (0.05 + 0.5 * t) * sg))
		var rad: Array = []
		for kk in 7:
			rad.append([0.016 - 0.0016 * kk, 0.02 - 0.002 * kk])
		k.bone("gun.limb.U" if sg > 0.0 else "gun.limb.D")
		s.sweep("BLimb", pts, rad, {"mat": "bow", "seg": 8, "tip": false})
		k.ball("BTip", pts[pts.size() - 1], 0.02, "bow", {"seg": 8, "outline": 0})
		k.bone("gun.string")
		k.tube("BString", pts[pts.size() - 1], _gat(-0.075, 0.0), 0.004, {"mat": "bow_g", "seg": 6, "outline": 0})
	k.bone("gun.string")
	k.tube("BArrow", _gat(-0.075, 0.0), _gat(GRIP_Y + 0.12, 0.0), 0.006, {"mat": "bow_g", "seg": 6, "outline": 0})
	k.tube("BArrowHead", _gat(GRIP_Y + 0.12, 0.0), _gat(GRIP_Y + 0.18, 0.0), 0.016, 0.001, {"mat": "bow_g", "seg": 6, "outline": 0})


## The string's vertices shared between the nock and the limbs (`pm`: the bow's mesh in its own space): the further
## up or down from the nock, the more its limb's - so its ends stay on the tips as the limbs bend.
static func weights(pm) -> void:
	var gs: PackedFloat32Array = pm.groups.get("gun.string", PackedFloat32Array())
	var gu: PackedFloat32Array = pm.groups.get("gun.limb.U", PackedFloat32Array())
	var gd: PackedFloat32Array = pm.groups.get("gun.limb.D", PackedFloat32Array())
	if gs.is_empty() or gu.is_empty() or gd.is_empty():
		return
	for i in pm.v.size():
		if gs[i] < 0.5:
			continue
		var p: Vector3 = pm.v[i]
		var t := clampf((absf(p.z) - 0.02) / (TIP - 0.02), 0.0, 1.0)
		gs[i] = 1.0 - t
		if p.z > 0.0:
			gu[i] = t
		else:
			gd[i] = t
	pm.groups["gun.string"] = gs
	pm.groups["gun.limb.U"] = gu
	pm.groups["gun.limb.D"] = gd
