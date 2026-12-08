extends RefCounted
## The automaton's laser rifle - a weapon of its own (gear "rifle"; Morpheas: Weapons > Laser rifle): a long
## cream-and-orange rifle of many pieces, each on a bone of its own so it folds up for the hip. Made by the game's code
## with the automaton's palette and makers (skins/automaton.gd: _B, _T - the gun bone's axes), on its own skeleton:
## "grip" (its root - where it's held; the wearer's "gun" bone at run time) and the folding pieces (the automaton's
## GUN_FOLD: gun.grip, gun.mag, gun.stock...). On the automaton those follow its own bones of the same names - its
## draw and holster clips fold it; its own clip "fold" plays the same fold alone.
## A weapon's maker (build.gd build_gear): SOCKET, ROOT, bones(skin, rig), make(skin, kit), CLIPS, pose(clip, t,
## skin, rig) - and optionally weights(mesh). No class_name (loaded by path).

const SOCKET := "gun"          # the wearer's bone it's held by
const ROOT := "grip"           # its own root bone: the socket's place
const CLIPS := {"fold": [1.6, false]}   # name -> [length (s), loops]


## Its bones but the root: name -> [parent, pivot] (the weapon's space - x its side, y the muzzle, z its top; m).
static func bones(s, _r) -> Dictionary:
	var out := {}
	for name in s.GUN_FOLD:
		var spec: Dictionary = s.GUN_FOLD[name]
		var par: String = spec.get("parent", ROOT)
		out[name] = [par if par != SOCKET else ROOT, spec["pivot"]]
	return out


## A clip's pose at `t` (s): {bone: its place against its parent} - the fold as the automaton's rig folds it.
static func pose(clip: String, t: float, s, r) -> Dictionary:
	var out := {}
	if clip != "fold":
		return out
	var f := clampf(t / float(CLIPS["fold"][0]), 0.0, 1.0)
	var mats := {SOCKET: Transform3D.IDENTITY}
	r._fold_pieces(mats, f)
	for name in s.GUN_FOLD:
		var par: String = s.GUN_FOLD[name].get("parent", SOCKET)
		out[name] = (mats[par] as Transform3D).affine_inverse() * mats[name]
	return out


## Its parts (the armature's space, on the gun bone's and the folding pieces' bones): the receiver, the fore-grip, the
## grip and guard, the magazine, the rear receiver and the stock, the fore-end and its panels, the barrel, the muzzle
## brake, the scope.
static func make(s, k) -> void:
	var B := Callable(s, "_B")
	var T := Callable(s, "_T")
	# ---- the receiver (the gun bone): the action, the lower and its well, the rail, the fore-grip
	k.bone("gun")
	B.call("Receiver", Vector3(0.066, 0.29, 0.07), Vector3(0, 0.115, 0.088), {"mat": "armor", "bevel": 0.012})
	B.call("ReceiverStripe", Vector3(0.07, 0.20, 0.02), Vector3(0, 0.12, 0.068), {"mat": "gun_o", "bevel": 0.004, "outline": 0.003})
	for y in [0.0, 0.235]:
		B.call("ReceiverGroove", Vector3(0.068, 0.006, 0.05), Vector3(0, y, 0.09), {"mat": "gun", "bevel": 0.0})   # (the panel seams)
	B.call("Port", Vector3(0.07, 0.07, 0.022), Vector3(0, 0.06, 0.105), {"mat": "gun", "bevel": 0.004})
	B.call("PortCover", Vector3(0.004, 0.06, 0.016), Vector3(0.036, 0.06, 0.105), {"mat": "grey", "bevel": 0.0})
	B.call("ChargingHandle", Vector3(0.022, 0.026, 0.014), Vector3(-0.044, 0.02, 0.112), {"mat": "grey", "bevel": 0.003})
	B.call("Rail", Vector3(0.03, 0.22, 0.014), Vector3(0, 0.15, 0.129), {"mat": "gun", "bevel": 0.003})
	for kk in 7:
		B.call("RailTooth", Vector3(0.034, 0.012, 0.006), Vector3(0, 0.055 + kk * 0.032, 0.138), {"mat": "gun", "bevel": 0.0})
	B.call("ReceiverLight", Vector3(0.004, 0.034, 0.008), Vector3(0.034, 0.175, 0.078), {"mat": "glow", "bevel": 0.0, "outline": 0})
	B.call("ReceiverLight", Vector3(0.004, 0.034, 0.008), Vector3(-0.034, 0.175, 0.078), {"mat": "glow", "bevel": 0.0, "outline": 0})
	for p in [Vector3(0.034, 0.02, 0.07), Vector3(0.034, 0.215, 0.105), Vector3(-0.034, 0.02, 0.07), Vector3(-0.034, 0.215, 0.105)]:
		T.call("Screw", Vector3(p.x * 0.97, p.y, p.z), Vector3(p.x * 1.1, p.y, p.z), 0.005, {"mat": "grey", "seg": 6, "outline": 0})
	B.call("Lower", Vector3(0.056, 0.24, 0.05), Vector3(0, 0.09, 0.04), {"mat": "gun", "bevel": 0.008})
	B.call("LowerPlate", Vector3(0.06, 0.13, 0.03), Vector3(0, 0.075, 0.035), {"mat": "armor2", "bevel": 0.004})
	B.call("MagWell", Vector3(0.062, 0.088, 0.018), Vector3(0, 0.145, 0.022), {"mat": "grey", "bevel": 0.004})
	for z in [0.025, 0.095]:
		T.call("StockHinge", Vector3(-0.036, -0.03, z - 0.014), Vector3(-0.036, -0.03, z + 0.014), 0.008, {"mat": "grey", "seg": 8})   # (where the rear's hinge locks)
	# ---- the fore-grip: slides up into the lower
	k.bone("gun.foregrip")
	B.call("ForeGrip", Vector3(0.04, 0.11, 0.05), Vector3(0, 0.24, 0.012), {"mat": "gun", "bevel": 0.008})
	for kk in 3:
		B.call("ForeGripRidge", Vector3(0.042, 0.012, 0.008), Vector3(0, 0.205 + kk * 0.035, -0.012), {"mat": "joint", "bevel": 0.0})
	# ---- the grip and its guard: they fold flat under the lower, last
	k.bone("gun.grip")
	B.call("Grip", Vector3(0.034, 0.045, 0.10), Vector3(0, -0.012, -0.02), {"r": k.rot(-14), "bevel": 0.008})
	B.call("GripPanel", Vector3(0.038, 0.032, 0.07), Vector3(0, -0.016, -0.024), {"mat": "joint", "r": k.rot(-14), "bevel": 0.004})
	B.call("GripCap", Vector3(0.036, 0.048, 0.012), Vector3(0, -0.026, -0.072), {"mat": "gun_o", "r": k.rot(-14), "bevel": 0.003})
	B.call("Guard", Vector3(0.016, 0.07, 0.01), Vector3(0, 0.04, -0.024), {"bevel": 0.0})
	B.call("GuardPost", Vector3(0.014, 0.01, 0.034), Vector3(0, 0.072, -0.008), {"bevel": 0.0})
	B.call("Trigger", Vector3(0.008, 0.012, 0.03), Vector3(0, 0.022, -0.004), {"mat": "grey", "r": k.rot(12), "bevel": 0.0})
	# ---- the magazine: slides up into its well
	k.bone("gun.mag")
	B.call("Mag", Vector3(0.04, 0.075, 0.12), Vector3(0, 0.145, -0.03), {"bevel": 0.008})
	B.call("MagWindow", Vector3(0.042, 0.01, 0.06), Vector3(0, 0.13, -0.03), {"mat": "glow_y", "bevel": 0.0, "outline": 0})
	B.call("MagBase", Vector3(0.046, 0.08, 0.02), Vector3(0, 0.145, -0.094), {"mat": "gun_o", "bevel": 0.004})
	# ---- the rear receiver: a sleeve over the action's back, the stock's hinge on it - telescopes forward
	k.bone("gun.rear")
	B.call("RearReceiver", Vector3(0.072, 0.13, 0.076), Vector3(0, -0.065, 0.088), {"mat": "armor", "bevel": 0.01})
	B.call("RearStripe", Vector3(0.076, 0.09, 0.016), Vector3(0, -0.07, 0.07), {"mat": "gun_o", "bevel": 0.003})
	B.call("RearCap", Vector3(0.06, 0.012, 0.06), Vector3(0, -0.132, 0.088), {"mat": "gun", "bevel": 0.004})
	for z in [0.06]:
		T.call("RearHinge", Vector3(-0.038, -0.115, z - 0.022), Vector3(-0.038, -0.115, z + 0.022), 0.009, {"mat": "grey", "seg": 8})
	# ---- the stock (on the rear): a skeleton frame, a cheek rest; swings forward along the right side
	k.bone("gun.stock")
	T.call("StockStrut", Vector3(0, -0.125, 0.098), Vector3(0, -0.315, 0.09), 0.011, {"seg": 10})
	T.call("StockStrut", Vector3(0, -0.125, 0.028), Vector3(0, -0.315, 0.012), 0.011, {"seg": 10})
	B.call("Stock", Vector3(0.036, 0.075, 0.08), Vector3(0, -0.155, 0.06), {"taper": [1.0, 0.85], "bevel": 0.01})
	B.call("StockWeb", Vector3(0.026, 0.16, 0.05), Vector3(0, -0.24, 0.052), {"mat": "joint", "bevel": 0.004})
	B.call("Cheek", Vector3(0.05, 0.13, 0.026), Vector3(0, -0.215, 0.108), {"mat": "armor", "bevel": 0.008})
	B.call("CheekRed", Vector3(0.052, 0.05, 0.008), Vector3(0, -0.2, 0.12), {"mat": "red", "bevel": 0.0, "outline": 0.003})
	k.bone("gun.stockpad")
	T.call("PadRod", Vector3(0.0, -0.33, 0.09), Vector3(0.0, -0.255, 0.09), 0.006, {"mat": "grey", "seg": 8})
	T.call("PadRod", Vector3(0.0, -0.33, 0.012), Vector3(0.0, -0.255, 0.012), 0.006, {"mat": "grey", "seg": 8})
	B.call("StockPad", Vector3(0.052, 0.035, 0.12), Vector3(0, -0.335, 0.05), {"mat": "armor", "bevel": 0.008})
	B.call("StockButt", Vector3(0.054, 0.012, 0.122), Vector3(0, -0.357, 0.05), {"mat": "joint", "bevel": 0.004})
	# ---- the fore-end: a sleeve, larger than the receiver, slides back over it
	k.bone("gun.fore")
	B.call("Fore", Vector3(0.078, 0.27, 0.095), Vector3(0, 0.385, 0.08), {"mat": "armor", "bevel": 0.012, "taper": [[1.0, 1.0], [0.86, 1.0]]})
	B.call("ForeStripe", Vector3(0.082, 0.20, 0.018), Vector3(0, 0.385, 0.052), {"mat": "gun_o", "bevel": 0.004, "outline": 0.003})
	for kk in 4:
		B.call("Vent", Vector3(0.082, 0.022, 0.01), Vector3(0, 0.30 + kk * 0.05, 0.102), {"bevel": 0.0})
	for kk in 5:
		B.call("HeatFin", Vector3(0.05, 0.008, 0.008), Vector3(0, 0.29 + kk * 0.045, 0.128), {"mat": "grey", "bevel": 0.0})
	B.call("ForeCap", Vector3(0.07, 0.016, 0.082), Vector3(0, 0.515, 0.08), {"mat": "grey", "bevel": 0.004})
	for pr in [[1.0, ".R"], [-1.0, ".L"]]:   # (its side panels: swing out to free it, shut again once it's in)
		var sx: float = pr[0]
		k.bone("gun.panel" + pr[1])
		B.call("ForePanel", Vector3(0.008, 0.18, 0.05), Vector3(0.044 * sx, 0.39, 0.062), {"mat": "armor2", "bevel": 0.003})
		B.call("ForePanelGlow", Vector3(0.003, 0.11, 0.006), Vector3(0.049 * sx, 0.39, 0.068), {"mat": "glow", "bevel": 0.0, "outline": 0})
		B.call("ForePanelHinge", Vector3(0.01, 0.16, 0.008), Vector3(0.042 * sx, 0.39, 0.036), {"mat": "grey", "bevel": 0.0})
	# ---- the barrel (in the fore-end): telescopes back into it
	k.bone("gun.barrel")
	T.call("Barrel", Vector3(0, 0.50, 0.08), Vector3(0, 0.72, 0.08), 0.022)
	T.call("Shroud", Vector3(0, 0.52, 0.08), Vector3(0, 0.60, 0.08), 0.030, 0.026, {"mat": "grey"})
	for kk in 3:
		T.call("CoolRing", Vector3(0, 0.618 + kk * 0.026, 0.08), Vector3(0, 0.628 + kk * 0.026, 0.08), 0.027, {"mat": "grey", "seg": 12})
	T.call("Barrel2", Vector3(0, 0.50, 0.051), Vector3(0, 0.64, 0.051), 0.011, {"seg": 10})
	# ---- the muzzle brake (on the barrel): a quarter turn locks it, its ports either side
	k.bone("gun.muzzle")
	B.call("MuzzleBrake", Vector3(0.06, 0.07, 0.05), Vector3(0, 0.745, 0.08), {"bevel": 0.006})
	for y in [0.733, 0.757]:
		B.call("MuzzlePort", Vector3(0.062, 0.011, 0.026), Vector3(0, y, 0.08), {"mat": "joint", "bevel": 0.0})
	B.call("MuzzleBand", Vector3(0.064, 0.012, 0.054), Vector3(0, 0.712, 0.08), {"mat": "gun_o", "bevel": 0.003})
	T.call("MuzzleGlow", Vector3(0, 0.779, 0.08), Vector3(0, 0.786, 0.08), 0.014, {"mat": "glow", "seg": 10, "outline": 0})
	# ---- the scope: its body on two mounts (on the rail), its front telescoping over it
	k.bone("gun.scope")
	T.call("Scope", Vector3(0, 0.0, 0.172), Vector3(0, 0.22, 0.172), 0.029, {"seg": 14})
	T.call("ScopeBack", Vector3(0, -0.035, 0.172), Vector3(0, 0.005, 0.172), 0.034, {"seg": 14})
	T.call("ScopeEye", Vector3(0, -0.045, 0.172), Vector3(0, -0.033, 0.172), 0.031, {"mat": "joint", "seg": 14})
	T.call("ScopeRing", Vector3(0, 0.07, 0.172), Vector3(0, 0.10, 0.172), 0.034, {"mat": "gun_o", "seg": 14, "outline": 0.004})
	T.call("ScopeTurret", Vector3(0, 0.085, 0.196), Vector3(0, 0.085, 0.207), 0.012, {"mat": "grey", "seg": 10})
	T.call("ScopeKnob", Vector3(-0.028, 0.085, 0.172), Vector3(-0.04, 0.085, 0.172), 0.011, {"mat": "grey", "seg": 10})
	for y in [0.04, 0.18]:
		B.call("ScopeMount", Vector3(0.03, 0.05, 0.03), Vector3(0, y, 0.142), {"bevel": 0.006})
	k.bone("gun.lens")
	T.call("ScopeFront", Vector3(0, 0.22, 0.172), Vector3(0, 0.30, 0.172), 0.038, {"mat": "armor", "seg": 14})
	T.call("ScopeHood", Vector3(0, 0.30, 0.172), Vector3(0, 0.315, 0.172), 0.039, 0.036, {"seg": 14})
	T.call("ScopeLens", Vector3(0, 0.296, 0.172), Vector3(0, 0.306, 0.172), 0.029, {"mat": "glow", "seg": 12, "outline": 0})
