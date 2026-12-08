extends RefCounted
## The fishing rod - gear of its own (gear "fishing_rod"; Morpheas: Weapons > Fishing rod), held only while fishing
## (build.gd GEAR: "held" - never merged onto its wearer; cosmos_fishing.gd puts it in the automaton's hand): a
## three-metre rod of dark carbon, a cork grip and a butt cap, the reel under it (its spool, its handle), the guides
## along the blank shrinking to its tip, a gold winding at each. Made with the automaton's palette and makers
## (skins/automaton.gd _T: the gun bone's axes - x its side, y along the rod, z its top). One bone: "grip" (its root,
## where the hand holds it). A weapon's maker (build.gd build_gear). No class_name (loaded by path).

const SOCKET := "gun"
const ROOT := "grip"
const CLIPS := {}
const LENGTH := 3.0          # m: the blank from the grip to the tip
const BUTT := -0.42          # m: the butt behind the hand
## The guides (m along the rod from the grip) and their rings' size.
const GUIDES := [[0.55, 0.028], [1.05, 0.02], [1.5, 0.015], [1.9, 0.012], [2.3, 0.01], [2.65, 0.008], [2.97, 0.006]]


static func bones(_s, _r) -> Dictionary:
	return {}


static func pose(_clip: String, _t: float, _s, _r) -> Dictionary:
	return {}


## Its tip (the rod's space: y along it) - where the line leaves it.
static func tip() -> Vector3:
	return Vector3(0, LENGTH, 0.0)


static func make(s, k) -> void:
	var T := Callable(s, "_T")
	k.bone(SOCKET)
	# The butt cap, the cork grip (fore and rear), the reel seat.
	T.call("RodButt", Vector3(0, BUTT, 0), Vector3(0, BUTT + 0.04, 0), 0.02, {"mat": "grey", "seg": 12})
	T.call("RodCork", Vector3(0, BUTT + 0.04, 0), Vector3(0, -0.02, 0), 0.017, {"r2": 0.015, "mat": "armor2", "seg": 12})
	T.call("RodSeat", Vector3(0, -0.02, 0), Vector3(0, 0.12, 0), 0.0135, {"mat": "gun", "seg": 12})
	T.call("RodCorkFore", Vector3(0, 0.12, 0), Vector3(0, 0.26, 0), 0.015, {"r2": 0.012, "mat": "armor2", "seg": 12})
	# The reel under the seat: its foot, its body and spool, its handle.
	T.call("ReelFoot", Vector3(0, 0.04, -0.012), Vector3(0, 0.04, -0.045), 0.006, {"mat": "grey", "seg": 6})
	T.call("ReelBody", Vector3(0, 0.0, -0.06), Vector3(0, 0.07, -0.06), 0.03, {"mat": "gun", "seg": 14})
	T.call("ReelSpool", Vector3(0, 0.07, -0.06), Vector3(0, 0.1, -0.06), 0.026, {"r2": 0.02, "mat": "gold", "seg": 14})
	T.call("ReelLine", Vector3(0, 0.072, -0.06), Vector3(0, 0.094, -0.06), 0.0275, {"mat": "armor", "seg": 14})
	T.call("ReelArm", Vector3(0.03, 0.03, -0.06), Vector3(0.05, 0.03, -0.085), 0.004, {"mat": "grey", "seg": 6})
	T.call("ReelKnob", Vector3(0.05, 0.03, -0.085), Vector3(0.066, 0.03, -0.085), 0.008, {"mat": "red", "seg": 8})
	# The blank: tapering to its tip, in three lengths (a ferrule at each join).
	var cuts := [0.26, 1.2, 2.1, LENGTH]
	var r0 := 0.011
	for i in cuts.size() - 1:
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		var ra := lerpf(r0, 0.0022, a / LENGTH)
		var rb := lerpf(r0, 0.0022, b / LENGTH)
		T.call("RodBlank", Vector3(0, a, 0), Vector3(0, b, 0), ra, {"r2": rb, "mat": "gun", "seg": 10})
		if i > 0:
			T.call("RodFerrule", Vector3(0, a - 0.02, 0), Vector3(0, a + 0.02, 0), ra * 1.25, {"mat": "gold", "seg": 10})
	# The guides: a ring on a foot under the blank, a gold winding round each foot.
	for g in GUIDES:
		var y: float = g[0]
		var gr: float = g[1]
		var rr := lerpf(r0, 0.0022, y / LENGTH)
		T.call("GuideFoot", Vector3(0, y, -rr), Vector3(0, y, -rr - gr * 0.9), 0.0016, {"mat": "grey", "seg": 5})
		T.call("GuideRing", Vector3(0, y - 0.002, -rr - gr * 1.4), Vector3(0, y + 0.002, -rr - gr * 1.4), gr * 0.55, {"mat": "grey", "seg": 10})
		T.call("GuideWrap", Vector3(0, y - 0.012, 0), Vector3(0, y + 0.012, 0), rr * 1.18, {"mat": "gold", "seg": 10})
	T.call("RodTip", Vector3(0, LENGTH - 0.01, 0), Vector3(0, LENGTH + 0.004, 0), 0.0035, {"mat": "glow", "seg": 8})
