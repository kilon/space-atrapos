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


## A piece cut to a side profile (y along the barrel, z up: [y, z, y, z...] in the gun's axes), `w` wide about `x`, its
## edges bevelled.
static func _cut(s, k, name: String, pts: Array, w: float, mat := "armor", bevel := 0.004, x := 0.0) -> void:
	var bm = k.poly()
	var n := pts.size() / 2
	for sx: float in [1.0, -1.0]:
		for i in n:
			bm.v.append(s._L(Vector3(x + sx * w * 0.5, pts[i * 2], pts[i * 2 + 1])))
	var top := PackedInt32Array()
	var bot := PackedInt32Array()
	for i in n:
		top.append(i)
		bot.append(2 * n - 1 - i)
	bm.add_face(top)
	bm.add_face(bot)
	for i in n:
		bm.add_face(PackedInt32Array([i, n + i, n + (i + 1) % n, (i + 1) % n]))
	k.mesh_object(name, bm, [mat], {"outline": 0.0, "bevel": bevel})


## Its parts (the armature's space, on the gun bone's and the folding pieces' bones): the receiver, the fore-grip, the
## grip and guard, the magazine, the rear receiver and the stock, the fore-end and its panels, the barrel, the muzzle
## brake, the scope. Shells cut to profiles (_cut) over a dark frame, as the automaton's own armour is.
static func make(s, k) -> void:
	var B := Callable(s, "_B")
	var T := Callable(s, "_T")
	var C := func(name: String, pts: Array, w: float, mat := "armor", bevel := 0.004, x := 0.0) -> void: _cut(s, k, name, pts, w, mat, bevel, x)
	# ---- the receiver (the gun bone): the dark action, a cream shell each side over it, the lower and its well, the rail
	k.bone("gun")
	C.call("Action", [-0.028, 0.058, -0.028, 0.118, 0.255, 0.118, 0.258, 0.058], 0.050, "gun", 0.004)
	for sx: float in [1.0, -1.0]:
		C.call("Receiver", [-0.026, 0.082, -0.022, 0.112, -0.012, 0.121, 0.128, 0.121, 0.146, 0.110, 0.252, 0.110, 0.256, 0.092, 0.236, 0.078, 0.020, 0.078], 0.012, "armor", 0.0045, sx * 0.0275)
		C.call("ReceiverLow", [-0.026, 0.056, -0.026, 0.074, 0.016, 0.074, 0.232, 0.074, 0.250, 0.086, 0.256, 0.080, 0.256, 0.060, 0.240, 0.054], 0.010, "armor2", 0.003, sx * 0.0270)
		C.call("ReceiverStripe", [0.018, 0.0745, 0.022, 0.0785, 0.234, 0.0785, 0.252, 0.0905, 0.254, 0.0868, 0.236, 0.0742], 0.004, "gun_o", 0.001, sx * 0.0325)
		C.call("ReceiverLight", [0.150, 0.0935, 0.156, 0.1015, 0.206, 0.1015, 0.212, 0.0935], 0.0036, "glow", 0.0, sx * 0.0333)
		C.call("ReceiverSlot", [0.144, 0.0905, 0.152, 0.1045, 0.210, 0.1045, 0.218, 0.0905], 0.0030, "joint", 0.0, sx * 0.0326)
		for q in [[0.0, 0.066], [0.120, 0.063], [0.232, 0.067]]:
			T.call("Screw", Vector3(sx * 0.0300, q[0], q[1]), Vector3(sx * 0.0345, q[0], q[1]), 0.0052, 0.0042, {"mat": "grey", "seg": 10, "outline": 0})
	C.call("Port", [0.020, 0.092, 0.026, 0.112, 0.100, 0.112, 0.106, 0.092], 0.004, "joint", 0.0, 0.0328)
	C.call("Bolt", [0.028, 0.0955, 0.032, 0.1085, 0.094, 0.1085, 0.098, 0.0955], 0.004, "grey", 0.001, 0.0338)
	C.call("ChargingSlot", [0.004, 0.104, 0.004, 0.112, 0.108, 0.112, 0.108, 0.104], 0.003, "joint", 0.0, -0.0330)
	T.call("ChargingHandle", Vector3(-0.030, 0.020, 0.108), Vector3(-0.052, 0.014, 0.108), 0.0055, 0.0072, {"mat": "grey", "seg": 12})
	C.call("Rail", [-0.010, 0.118, -0.006, 0.133, 0.262, 0.133, 0.262, 0.118], 0.024, "gun", 0.002)
	for kk in 12:
		B.call("RailTooth", Vector3(0.030, 0.0105, 0.007), Vector3(0, 0.006 + kk * 0.0212, 0.1355), {"mat": "gun", "bevel": 0.0015})
	C.call("Lower", [-0.034, 0.060, -0.030, 0.032, 0.012, 0.026, 0.080, 0.026, 0.098, 0.014, 0.190, 0.014, 0.200, 0.024, 0.214, 0.060], 0.046, "gun", 0.006)
	for sx: float in [1.0, -1.0]:
		C.call("LowerPlate", [0.000, 0.034, 0.004, 0.050, 0.080, 0.050, 0.092, 0.034], 0.004, "armor2", 0.0014, sx * 0.0235)
		C.call("MagWell", [0.098, 0.012, 0.104, 0.048, 0.194, 0.048, 0.198, 0.022, 0.190, 0.010], 0.007, "grey", 0.002, sx * 0.0250)
		C.call("MagWellGold", [0.100, 0.0085, 0.100, 0.0130, 0.191, 0.0130, 0.191, 0.0085], 0.008, "gold", 0.0012, sx * 0.0252)
	T.call("Selector", Vector3(-0.022, 0.012, 0.044), Vector3(-0.0275, 0.012, 0.044), 0.0085, {"mat": "gold", "seg": 16})
	for z in [0.025, 0.095]:
		T.call("StockHinge", Vector3(-0.036, -0.03, z - 0.014), Vector3(-0.036, -0.03, z + 0.014), 0.008, {"mat": "grey", "seg": 14})   # (where the rear's hinge locks)
	# ---- the fore-grip: slides up into the lower
	k.bone("gun.foregrip")
	C.call("ForeGrip", [0.190, 0.037, 0.190, 0.000, 0.196, -0.010, 0.284, -0.010, 0.300, 0.002, 0.306, 0.037], 0.040, "gun", 0.008)
	for sx: float in [1.0, -1.0]:
		C.call("ForeGripPlate", [0.198, 0.010, 0.202, 0.030, 0.290, 0.030, 0.284, 0.010], 0.003, "armor2", 0.001, sx * 0.0202)
	for kk in 6:
		C.call("ForeGripRidge", [0.200 + kk * 0.0145, -0.008, 0.202 + kk * 0.0145, -0.0135, 0.208 + kk * 0.0145, -0.0135, 0.210 + kk * 0.0145, -0.008], 0.030, "joint", 0.001)
	# ---- the grip and its guard: they fold flat under the lower, last
	k.bone("gun.grip")
	C.call("Grip", [0.020, 0.034, 0.014, 0.012, 0.008, -0.002, 0.0100, -0.015, 0.003, -0.027, 0.0040, -0.040, -0.004, -0.052, -0.005, -0.070,
		-0.050, -0.072, -0.047, -0.048, -0.038, -0.018, -0.033, 0.006, -0.042, 0.022, -0.044, 0.034], 0.034, "gun", 0.009)
	for sx: float in [1.0, -1.0]:
		C.call("GripPanel", [0.005, 0.006, -0.001, -0.022, -0.008, -0.045, -0.011, -0.060, -0.040, -0.062, -0.038, -0.045, -0.029, -0.015, -0.025, 0.006], 0.004, "joint", 0.0014, sx * 0.0170)
		for kk in 4:
			var z := -0.006 - kk * 0.0125
			var y := -0.0125 + 0.29 * (z + 0.012)
			C.call("GripRidge", [y - 0.010, z - 0.004, y - 0.010, z - 0.001, y + 0.010, z + 0.004, y + 0.010, z + 0.001], 0.002, "gun", 0.0, sx * 0.0193)
	C.call("GripCap", [-0.002, -0.067, -0.003, -0.080, -0.008, -0.084, -0.050, -0.085, -0.054, -0.080, -0.052, -0.069], 0.037, "gun_o", 0.003)
	C.call("Guard", [0.012, 0.030, 0.012, 0.022, 0.021, 0.000, 0.028, -0.006, 0.066, -0.007, 0.076, 0.000, 0.083, 0.018, 0.085, 0.030,
		0.079, 0.030, 0.077, 0.019, 0.071, 0.004, 0.064, -0.0015, 0.029, -0.001, 0.0255, 0.003, 0.017, 0.022, 0.017, 0.030], 0.012, "grey", 0.0014)
	C.call("Trigger", [0.034, 0.030, 0.0355, 0.020, 0.040, 0.010, 0.047, 0.003, 0.0445, 0.012, 0.0425, 0.021, 0.0435, 0.030], 0.0075, "gold", 0.001)
	# ---- the magazine: slides up into its well
	k.bone("gun.mag")
	C.call("Mag", [0.108, 0.030, 0.108, -0.086, 0.176, -0.086, 0.182, -0.070, 0.182, 0.030], 0.038, "gun", 0.006)
	for sx: float in [1.0, -1.0]:
		C.call("MagShell", [0.112, -0.078, 0.112, -0.030, 0.124, -0.014, 0.176, -0.014, 0.178, -0.066, 0.172, -0.078], 0.004, "armor2", 0.0014, sx * 0.0195)
		C.call("MagWindow", [0.124, -0.066, 0.124, -0.034, 0.130, -0.026, 0.136, -0.026, 0.136, -0.066], 0.003, "glow_y", 0.0, sx * 0.0212)
		for kk in 3:
			C.call("MagRib", [0.146, -0.068 + kk * 0.015, 0.146, -0.061 + kk * 0.015, 0.170, -0.061 + kk * 0.015, 0.170, -0.068 + kk * 0.015], 0.003, "joint", 0.0, sx * 0.0212)
	C.call("MagBase", [0.102, -0.084, 0.100, -0.096, 0.104, -0.104, 0.182, -0.104, 0.188, -0.094, 0.184, -0.084], 0.044, "gun_o", 0.004)
	# ---- the rear receiver: a sleeve over the action's back, the stock's hinge on it - telescopes forward
	k.bone("gun.rear")
	C.call("RearReceiver", [-0.130, 0.062, -0.124, 0.110, -0.108, 0.125, -0.012, 0.126, -0.002, 0.118, -0.002, 0.056, -0.016, 0.050, -0.118, 0.050], 0.072, "armor", 0.009)
	for sx: float in [1.0, -1.0]:
		C.call("RearInset", [-0.112, 0.082, -0.104, 0.108, -0.034, 0.108, -0.018, 0.092, -0.022, 0.082], 0.004, "gun", 0.0012, sx * 0.0355)
		for kk in 4:
			C.call("RearVent", [-0.098 + kk * 0.015, 0.0865, -0.092 + kk * 0.015, 0.1035, -0.086 + kk * 0.015, 0.1035, -0.092 + kk * 0.015, 0.0865], 0.003, "grey", 0.0006, sx * 0.0375)
		C.call("RearStripe", [-0.122, 0.060, -0.120, 0.070, -0.012, 0.070, -0.008, 0.060], 0.004, "gun_o", 0.0012, sx * 0.0358)
	C.call("RearCap", [-0.140, 0.062, -0.140, 0.112, -0.128, 0.116, -0.126, 0.058], 0.058, "gun", 0.004)
	for z in [0.06]:
		T.call("RearHinge", Vector3(-0.038, -0.115, z - 0.022), Vector3(-0.038, -0.115, z + 0.022), 0.009, {"mat": "grey", "seg": 14})
	# ---- the stock (on the rear): an open frame, a cheek rest; swings forward along the right side
	k.bone("gun.stock")
	C.call("StockTop", [-0.122, 0.076, -0.122, 0.108, -0.294, 0.101, -0.297, 0.079, -0.180, 0.080, -0.160, 0.070], 0.030, "gun", 0.006)
	C.call("StockLow", [-0.122, 0.070, -0.160, 0.068, -0.236, 0.026, -0.297, 0.020, -0.297, -0.002, -0.228, 0.004, -0.122, 0.034], 0.026, "gun", 0.006)
	C.call("StockShell", [-0.124, 0.040, -0.124, 0.066, -0.158, 0.064, -0.222, 0.030, -0.222, 0.014], 0.034, "armor2", 0.004)
	T.call("StockRod", Vector3(0, -0.146, 0.055), Vector3(0, -0.284, 0.051), 0.0075, {"mat": "grey", "seg": 12})
	T.call("StockStrut", Vector3(0, -0.284, 0.012), Vector3(0, -0.284, 0.088), 0.0085, {"mat": "grey", "seg": 12})
	C.call("Cheek", [-0.146, 0.098, -0.156, 0.118, -0.170, 0.122, -0.244, 0.120, -0.256, 0.113, -0.260, 0.098], 0.046, "armor", 0.010)
	C.call("CheekRed", [-0.174, 0.117, -0.176, 0.1240, -0.226, 0.1230, -0.230, 0.116], 0.030, "red", 0.0015)
	k.bone("gun.stockpad")
	T.call("PadRod", Vector3(0.0, -0.33, 0.09), Vector3(0.0, -0.255, 0.09), 0.006, {"mat": "grey", "seg": 12})
	T.call("PadRod", Vector3(0.0, -0.33, 0.010), Vector3(0.0, -0.255, 0.012), 0.006, {"mat": "grey", "seg": 12})
	C.call("StockPad", [-0.316, 0.106, -0.316, -0.012, -0.342, -0.018, -0.352, 0.000, -0.352, 0.104, -0.342, 0.112], 0.050, "armor", 0.008)
	C.call("StockPadGold", [-0.331, 0.110, -0.331, -0.0165, -0.336, -0.0175, -0.336, 0.1115], 0.0515, "gold", 0.001)
	C.call("StockButt", [-0.349, 0.110, -0.349, -0.014, -0.358, -0.010, -0.362, 0.020, -0.359, 0.050, -0.363, 0.100, -0.358, 0.112], 0.052, "joint", 0.005)
	# ---- the fore-end: a shell, larger than the receiver, slides back over it
	k.bone("gun.fore")
	C.call("Fore", [0.250, 0.046, 0.250, 0.116, 0.262, 0.127, 0.420, 0.126, 0.500, 0.118, 0.520, 0.104, 0.520, 0.058, 0.506, 0.042, 0.440, 0.034, 0.266, 0.034], 0.076, "armor", 0.012)
	C.call("ForeSpine", [0.266, 0.122, 0.272, 0.1325, 0.420, 0.1315, 0.480, 0.124, 0.480, 0.116], 0.024, "gun", 0.002)
	for kk in 8:
		C.call("HeatFin", [0.280 + kk * 0.020, 0.129, 0.283 + kk * 0.020, 0.1365, 0.290 + kk * 0.020, 0.1365, 0.293 + kk * 0.020, 0.129], 0.028, "grey", 0.001)
	for sx: float in [1.0, -1.0]:
		for kk in 4:   # (raked vents)
			C.call("Vent", [0.284 + kk * 0.048, 0.093, 0.294 + kk * 0.048, 0.110, 0.318 + kk * 0.048, 0.110, 0.308 + kk * 0.048, 0.093], 0.003, "joint", 0.0, sx * 0.0372)
			C.call("VentFin", [0.293 + kk * 0.048, 0.097, 0.299 + kk * 0.048, 0.107, 0.303 + kk * 0.048, 0.107, 0.297 + kk * 0.048, 0.097], 0.003, "grey", 0.0, sx * 0.0380)
		C.call("ForeStripe", [0.262, 0.0845, 0.262, 0.0885, 0.488, 0.0885, 0.508, 0.0765, 0.508, 0.0720, 0.486, 0.0845], 0.003, "gun_o", 0.0008, sx * 0.0378)
	C.call("ForeUnder", [0.300, 0.038, 0.306, 0.027, 0.470, 0.029, 0.484, 0.040], 0.036, "gun", 0.003)
	C.call("ForeCap", [0.512, 0.050, 0.512, 0.110, 0.524, 0.106, 0.527, 0.098, 0.527, 0.062, 0.524, 0.054], 0.064, "grey", 0.005)
	T.call("ForeRing", Vector3(0, 0.522, 0.08), Vector3(0, 0.532, 0.08), 0.030, 0.027, {"mat": "gold", "seg": 24})
	for pr in [[1.0, ".R"], [-1.0, ".L"]]:   # (its side panels: swing out to free it, shut again once it's in)
		var sx: float = pr[0]
		k.bone("gun.panel" + pr[1])
		C.call("ForePanel", [0.296, 0.040, 0.300, 0.080, 0.480, 0.080, 0.492, 0.068, 0.476, 0.040], 0.008, "armor2", 0.0025, 0.044 * sx)
		C.call("ForePanelSlot", [0.324, 0.0585, 0.330, 0.0715, 0.452, 0.0715, 0.460, 0.0585], 0.003, "joint", 0.0, 0.0478 * sx)
		C.call("ForePanelGlow", [0.330, 0.0625, 0.334, 0.0675, 0.446, 0.0675, 0.451, 0.0625], 0.003, "glow", 0.0, 0.0487 * sx)
		for y: float in [0.309, 0.470]:
			T.call("ForePanelBolt", Vector3(0.046 * sx, y, 0.050), Vector3(0.0500 * sx, y, 0.050), 0.0045, 0.0036, {"mat": "gold", "seg": 12, "outline": 0})
		T.call("ForePanelHinge", Vector3(0.042 * sx, 0.312, 0.036), Vector3(0.042 * sx, 0.468, 0.036), 0.0050, {"mat": "grey", "seg": 12})
	# ---- the barrel (in the fore-end): telescopes back into it
	k.bone("gun.barrel")
	T.call("Barrel", Vector3(0, 0.50, 0.08), Vector3(0, 0.72, 0.08), 0.0185, 0.0165, {"mat": "gun", "seg": 24})
	T.call("Shroud", Vector3(0, 0.52, 0.08), Vector3(0, 0.592, 0.08), 0.0265, 0.0245, {"mat": "grey", "seg": 24})
	T.call("ShroudLip", Vector3(0, 0.590, 0.08), Vector3(0, 0.598, 0.08), 0.0270, 0.0235, {"mat": "gold", "seg": 24})
	for kk in 5:
		T.call("CoolRing", Vector3(0, 0.612 + kk * 0.0165, 0.08), Vector3(0, 0.620 + kk * 0.0165, 0.08), 0.0245, 0.0235, {"mat": "grey", "seg": 24})
	T.call("Barrel2", Vector3(0, 0.50, 0.050), Vector3(0, 0.655, 0.050), 0.0095, {"mat": "grey", "seg": 16})
	T.call("Barrel2Cap", Vector3(0, 0.650, 0.050), Vector3(0, 0.668, 0.050), 0.0120, 0.0095, {"mat": "gun", "seg": 16})
	# ---- the muzzle brake (on the barrel): a quarter turn locks it, its ports either side
	k.bone("gun.muzzle")
	C.call("MuzzleBrake", [0.710, 0.060, 0.706, 0.068, 0.706, 0.092, 0.710, 0.100, 0.768, 0.105, 0.782, 0.098, 0.782, 0.062, 0.768, 0.055], 0.050, "gun", 0.007)
	for y: float in [0.724, 0.744]:
		C.call("MuzzlePort", [y, 0.067, y + 0.006, 0.093, y + 0.015, 0.093, y + 0.009, 0.067], 0.0515, "joint", 0.0)
	C.call("MuzzleBand", [0.700, 0.060, 0.700, 0.100, 0.709, 0.102, 0.709, 0.058], 0.054, "gun_o", 0.003)
	T.call("MuzzleBell", Vector3(0, 0.778, 0.08), Vector3(0, 0.790, 0.08), 0.0185, 0.0205, {"mat": "grey", "seg": 24})
	T.call("MuzzleGlow", Vector3(0, 0.784, 0.08), Vector3(0, 0.7915, 0.08), 0.0135, {"mat": "glow", "seg": 20, "outline": 0})
	# ---- the scope: its body on two mounts (on the rail), its front telescoping over it
	k.bone("gun.scope")
	T.call("Scope", Vector3(0, 0.0, 0.172), Vector3(0, 0.22, 0.172), 0.0255, {"seg": 28})
	T.call("ScopeFlare", Vector3(0, 0.022, 0.172), Vector3(0, 0.0, 0.172), 0.0255, 0.0330, {"mat": "gun", "seg": 28})
	T.call("ScopeBack", Vector3(0, -0.036, 0.172), Vector3(0, 0.002, 0.172), 0.0330, {"seg": 28})
	for kk in 4:
		T.call("ScopeGrip", Vector3(0, -0.031 + kk * 0.0075, 0.172), Vector3(0, -0.027 + kk * 0.0075, 0.172), 0.0345, {"mat": "joint", "seg": 28})
	T.call("ScopeEye", Vector3(0, -0.047, 0.172), Vector3(0, -0.035, 0.172), 0.0305, 0.0325, {"mat": "joint", "seg": 28})
	T.call("ScopeRing", Vector3(0, 0.066, 0.172), Vector3(0, 0.106, 0.172), 0.0290, {"mat": "gun_o", "seg": 28})
	for y: float in [0.062, 0.104]:
		T.call("ScopeRingEdge", Vector3(0, y, 0.172), Vector3(0, y + 0.006, 0.172), 0.0305, {"mat": "grey", "seg": 28})
	T.call("ScopeTurret", Vector3(0, 0.086, 0.194), Vector3(0, 0.086, 0.208), 0.0120, 0.0110, {"mat": "grey", "seg": 20})
	T.call("ScopeTurretCap", Vector3(0, 0.086, 0.207), Vector3(0, 0.086, 0.212), 0.0128, 0.0105, {"mat": "gun", "seg": 20})
	T.call("ScopeKnob", Vector3(-0.024, 0.086, 0.172), Vector3(-0.041, 0.086, 0.172), 0.0115, 0.0105, {"mat": "grey", "seg": 20})
	for y: float in [0.034, 0.166]:
		C.call("ScopeMount", [y - 0.012, 0.134, y - 0.004, 0.152, y - 0.002, 0.172, y + 0.018, 0.172, y + 0.020, 0.152, y + 0.028, 0.134], 0.030, "gun", 0.003)
		T.call("ScopeClamp", Vector3(0, y, 0.172), Vector3(0, y + 0.016, 0.172), 0.0300, {"mat": "gun", "seg": 28})
		T.call("ScopeBolt", Vector3(0.014, y + 0.008, 0.144), Vector3(0.0185, y + 0.008, 0.144), 0.005, {"mat": "gold", "seg": 12})
	k.bone("gun.lens")
	T.call("ScopeFront", Vector3(0, 0.216, 0.172), Vector3(0, 0.244, 0.172), 0.0275, 0.0375, {"mat": "armor", "seg": 28})
	T.call("ScopeBell", Vector3(0, 0.244, 0.172), Vector3(0, 0.302, 0.172), 0.0375, {"mat": "armor", "seg": 28})
	T.call("ScopeBellGold", Vector3(0, 0.254, 0.172), Vector3(0, 0.260, 0.172), 0.0385, {"mat": "gold", "seg": 28})
	T.call("ScopeHood", Vector3(0, 0.300, 0.172), Vector3(0, 0.315, 0.172), 0.0385, 0.0365, {"seg": 28})
	T.call("ScopeLens", Vector3(0, 0.306, 0.172), Vector3(0, 0.3165, 0.172), 0.0300, 0.0270, {"mat": "glow", "seg": 24, "outline": 0})
