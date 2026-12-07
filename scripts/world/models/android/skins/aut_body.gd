extends RefCounted
## The automaton's own body - the port of external/blender/automaton/aut_body.py (since 2026-12-05, from the user's
## reference sheets): a slender figure of cream ceramic plates edged in gold over a dark segmented frame - a domed head
## of panels with a red stripe down its crown and red spirals at its temples, one great amber eye in a slatted visor,
## gold-rimmed ear discs with cyan lights; round shoulder caps with red spirals; a cyan core in a gold ring on the chest;
## a belt with a gold bull's head; cyan lights at the knees, gold rings at the ankles; jointed hands; blocky toes.
##
## Only the automaton wears this (automaton.gd build()); every piece hangs on the kit's rig - the same bones, the same
## part names - so the clips play as before. Gold trims and small fittings are the Detail layer (head_detail).
## Made with the automaton skin: AutBody.new(automaton) - its dec / cable makers and its kit.

var A                    # the automaton skin (its makers: dec, cable)
var k                    # the kit

var KNEE_Z := 0.99 - 0.45
var AZ := 0.99 - 0.45 - 0.43


func _init(automaton) -> void:
	A = automaton
	k = automaton.k


func dec(name: String, pts: Array, at, normal, target, o := {}):
	return A.dec(name, pts, at, normal, target, o)


func cable(name: String, pts: Array, r0: float, r1 = null, o := {}):
	return A.cable(name, pts, r0, r1, o)


# ---------------------------------------------------------------- makers

## A red spiral laid on a part like a decal: a band winding out from the middle to radius r, `turns` times round (flip
## -1: the other way), its width `band` of the gap between its turns.
func spiral(name: String, at, normal, target, r: float, turns = 2.0, mat = "red", up = Vector3(0, 0, 1), offset = 0.004, flip = 1.0,
		band = 0.55, n = 64, thick = 0.004, o := {}):
	var a: Dictionary = k._kw(["turns", 2.0, "mat", "red", "up", Vector3(0, 0, 1), "offset", 0.004, "flip", 1.0, "band", 0.55, "n", 64,
		"thick", 0.004], [turns, mat, up, offset, flip, band, n, thick], o)
	var tn: float = a["turns"]
	var nn: int = a["n"]
	var gap := r / (tn + 0.5)
	var w: float = gap * a["band"]
	var bm = k.poly()
	var inner := PackedInt32Array()
	var outer := PackedInt32Array()
	for i in nn + 1:
		var f := float(i) / nn
		var an := tn * TAU * f
		var rr := gap * 0.35 + (r - w * 0.5 - gap * 0.35) * f
		var c: float = cos(an) * a["flip"]
		var s := sin(an)
		var hw := w * 0.5 * (0.35 + 0.65 * minf(1.0, f * 6.0))   # (its middle end narrows to a point)
		inner.append(bm.add_vert(Vector3(c * (rr - hw), 0.0, s * (rr - hw))))
		outer.append(bm.add_vert(Vector3(c * (rr + hw), 0.0, s * (rr + hw))))
	for i in nn:
		bm.add_face(PackedInt32Array([inner[i], outer[i], outer[i + 1], inner[i + 1]]))
	bm.triangulate()
	var ob = k.mesh_object(name, bm, [a["mat"]], {"outline": 0.0})
	var nr: Vector3 = k._v3(normal).normalized()
	ob.xf = Transform3D(k.frame(nr, a["up"]), k._v3(at) + nr * 0.12)
	ob.mods.append({"type": "wrap", "target": target, "offset": a["offset"]})
	k.DECALS.append([ob, a["thick"], 0.0])
	return ob


## A point of loft lf (kit.surf) at t along it, c degrees round (kit.way): [point, normal].
func on(lf: Array, t: float, c: float, sx := 1.0) -> Array:
	return k.surf(lf, t, k.way(c, sx))


## A gold edge round a loft: the same loft a little bigger, set `back` behind it (its edge shows round it).
func rim(name: String, lf_obj_name: String, grow = 0.004, back = null, mat = "gold", o := {}):
	var a: Dictionary = k._kw(["grow", 0.004, "back", null, "mat", "gold"], [grow, back, mat], o)
	var g: float = a["grow"]
	var bk: float = g * 1.6 + 0.002 if a["back"] == null else a["back"]
	var lf: Array = k.LOFTS[lf_obj_name]
	var f: Vector3 = (lf[3] as Vector3).normalized()
	var s2: Array = []
	for s in lf[2]:
		var t: Array = (s as Array).duplicate()
		t[1] += g
		t[2] += g * 0.8
		s2.append(t)
	return k.loft(name, lf[0] + f * -bk, lf[1] + f * -bk, s2, {"mat": a["mat"], "front": lf[3], "n": lf[4], "seg": 24})


## A gold ring, a dark seat, a glowing ring in it and a dark middle - the ears', the chest's, the knees'.
func ring_light(name: String, c, axis, r_out: float, r_light: float, depth = 0.012, glow = "glow_c", rim_mat = "gold", core = "visor", o := {}) -> void:
	var a: Dictionary = k._kw(["depth", 0.012, "glow", "glow_c", "rim_mat", "gold", "core", "visor"], [depth, glow, rim_mat, core], o)
	var ax: Vector3 = k._v3(axis).normalized()
	var cc: Vector3 = k._v3(c)
	var d: float = a["depth"]
	k.tube(name + "Rim", cc - ax * 0.004, cc + ax * d, r_out, r_out * 0.96, {"mat": a["rim_mat"], "seg": 24, "outline": 0.0})
	k.tube(name + "Seat", cc, cc + ax * (d + 0.002), r_out * 0.84, {"mat": "joint", "seg": 24, "outline": 0.0})
	k.tube(name + "Light", cc, cc + ax * (d + 0.004), r_light, {"mat": a["glow"], "seg": 24, "outline": 0.0})
	k.tube(name + "Core", cc, cc + ax * (d + 0.006), r_light * 0.68, {"mat": a["core"], "seg": 20, "outline": 0.0})


# ---------------------------------------------------------------- the head

## The head: a dark skull under a dome of cream panels, a slatted dark visor round its front with one great eye in it,
## a faceplate edged in gold below it, and round ears of gold and cyan.
func head() -> void:
	k.bone("head")
	k.tube("Neck", Vector3(0, 0.016, 1.57), Vector3(0, 0.01, 1.68), 0.04, 0.038, {"mat": "joint", "seg": 14})
	k.loft("Skull", Vector3(0, 0.044, 1.632), Vector3(0, 0.042, 1.775),
		[[0, 0.058, 0.082, 2.6], [0.45, 0.084, 0.122, 2.5], [1, 0.096, 0.14, 2.4]], {"mat": "joint", "cap": 0.3, "seg": 24})
	var dome = k.loft("Dome", Vector3(0, 0.04, 1.742), Vector3(0, 0.05, 1.912),
		[[0, 0.098, 0.146, 2.3], [0.3, 0.106, 0.152, 2.4], [0.62, 0.098, 0.141, 2.3], [0.85, 0.07, 0.104, 2.1],
		[1, 0.03, 0.042, 2.0]], {"mat": "joint", "cap": 0.5, "seg": 32})
	var D: Array = k.lofted("Dome")
	k.shell("CrownFront", D, 0.30, 0.998, -17, 17, {"cut": 0.1, "nu": 4, "nv": 6, "bevel": 0.0035})
	k.shell("CrownBack", D, 0.0, 0.998, 163, 197, {"cut": 0.1, "nu": 4, "nv": 6, "bevel": 0.0035})
	for sx in [1.0, -1.0]:
		k.shell("BrowBrim", D, 0.25, 0.31, 0, 18, sx, {"proud": 0.013, "thick": 0.006, "bevel": 0.003, "nu": 3, "nv": 1})
		k.shell("BrowBrim", D, 0.27, 0.31, 18, 40, sx, {"proud": 0.007, "thick": 0.006, "bevel": 0.003, "nu": 4, "nv": 1})   # (over the eye)
		k.shell("BrowPlate", D, 0.30, 0.97, 19, 58, sx, {"cut": 0.14, "nu": 5, "nv": 5, "bevel": 0.0035})
		k.shell("TemplePlate", D, 0.30, 0.95, 61, 122, sx, {"cut": 0.12, "nu": 6, "nv": 5, "bevel": 0.0035})
		k.shell("RearPlate", D, 0.0, 0.95, 125, 161, sx, {"cut": 0.12, "nu": 4, "nv": 5, "bevel": 0.0035})
		var tt := [[0.03, 0.07], [0.105, 0.145], [0.18, 0.22]]
		for kk in 3:   # (the visor's slats, eye to ear)
			k.shell("VisorSlat", D, tt[kk][0], tt[kk][1], 24, 68 - kk * 6, sx, {"proud": 0.0, "thick": 0.0025, "bevel": 0.0012, "mat": "grey", "nu": 5, "nv": 1})
		var pn := on(D, 0.68, 64, sx)
		spiral("TempleSpiral", pn[0], pn[1], dome, 0.044, {"turns": 2.0, "offset": 0.0098, "flip": sx, "up": Vector3(0, 0.25, 1)})
	for sx in [1.0, -1.0]:   # (gold strips in the seams between the plates)
		for c0 in [17.2, 58.8, 122.6]:
			k.shell("SeamGold", D, 0.3 if c0 < 120 else 0.1, 0.94, c0, c0 + 1.6, sx, {"proud": 0.003, "thick": 0.0045, "bevel": 0.0008, "mat": "gold", "nu": 1, "nv": 6})
	# the red stripe: from a point on the brow up over the crown and down the back - laid on the crown plates
	k.shell("CrownStripe", D, 0.60, 0.998, -8, 8, {"proud": 0.0078, "thick": 0.0016, "bevel": 0.0008, "mat": "red", "nu": 2, "nv": 6})
	k.shell("CrownStripe", D, 0.55, 0.998, 173, 187, {"proud": 0.0078, "thick": 0.0016, "bevel": 0.0008, "mat": "red", "nu": 2, "nv": 6})
	var pn := on(D, 0.57, 0)
	dec("CrownStripe", [[-0.0135, 0.012], [0.0135, 0.012], [0.0, -0.026]], pn[0], pn[1], dome, {"up": Vector3(0, 0.3, 1), "offset": 0.0098, "cuts": 2})
	# the back of the head: cream plates stepping down to the neck, a gold edge between
	var sk: Array = k.lofted("Skull")
	k.shell("NapePlate", sk, 0.5, 0.98, 128, 232, {"cut": 0.18, "nu": 8, "nv": 3, "bevel": 0.0035})
	k.shell("NapeGold", sk, 0.44, 0.5, 134, 226, {"proud": 0.001, "thick": 0.004, "bevel": 0.0015, "mat": "gold", "nu": 8, "nv": 1})
	k.shell("NapeBand", sk, 0.7, 0.86, 112, 248, {"proud": 0.012, "thick": 0.006, "bevel": 0.002, "mat": "gold", "nu": 10, "nv": 1})   # (under the dome's rim)
	k.shell("NapeLow", sk, 0.12, 0.42, 140, 220, {"cut": 0.22, "nu": 6, "nv": 2, "bevel": 0.003})
	# the eye
	var E := Vector3(0, -0.1, 1.758)
	k.tube("EyeRing", E, E + Vector3(0, -0.016, 0), 0.044, 0.042, {"mat": "gold", "seg": 32, "outline": 0.0})
	k.tube("EyeSocket", E, E + Vector3(0, -0.018, 0), 0.038, {"mat": "visor", "seg": 32, "outline": 0.0})
	k.tube("Eye", E, E + Vector3(0, -0.02, 0), 0.033, {"mat": "glow", "seg": 32, "outline": 0.0})
	k.tube("EyeIris", E, E + Vector3(0, -0.0215, 0), 0.022, {"mat": "glow_y", "seg": 28, "outline": 0.0})
	k.tube("EyePupil", E, E + Vector3(0, -0.0235, 0), 0.0095, {"mat": "visor", "seg": 16, "outline": 0.0})
	for kk in 14:
		var an := TAU * kk / 14
		var d := Vector3(cos(an), 0, sin(an))
		k.box("EyeSpoke", Vector3(0.0017, 0.002, 0.0095), E + Vector3(0, -0.0218, 0) + d * 0.0228, {"mat": "glow", "bevel": 0.0, "outline": 0.0,
			"r": k.rot(0, -rad_to_deg(an) + 90, 0)})
	# the faceplate - its front well ahead of the neck, wide at the cheeks, a pointed chin - edged in gold
	var face = k.loft("Face", Vector3(0, -0.106, 1.606), Vector3(0, -0.064, 1.736),
		[[0, 0.012, 0.016, 2.4], [0.2, 0.05, 0.036, 2.8], [0.55, 0.084, 0.05, 3.0], [0.85, 0.096, 0.05, 3.0], [1, 0.094, 0.036, 2.8]],
		{"cap": 0.5, "seg": 8, "smooth": false})
	dec("FaceDrop", [[-0.008, 0.024], [0.008, 0.024], [0.0, -0.05]], Vector3(0, -0.124, 1.705), Vector3(0, -1, 0), face, {"offset": 0.003, "cuts": 2})
	k.box("Mouth", Vector3(0.032, 0.006, 0.0035), Vector3(0, -0.115, 1.659), {"mat": "joint", "bevel": 0.0, "outline": 0.0})
	for sx in [1.0, -1.0]:
		# cheek plates from the face back to the ear, a seam down each; a gold jaw edge
		k.shell("CheekPlate", sk, 0.32, 0.86, 38, 96, sx, {"cut": 0.2, "nu": 3, "nv": 2, "bevel": 0.003, "proud": 0.006})
		cable("JawGold", [Vector3(0.012 * sx, -0.104, 1.618), Vector3(0.05 * sx, -0.086, 1.646), Vector3(0.078 * sx, -0.03, 1.676), Vector3(0.088 * sx, 0.02, 1.7)],
			0.008, 0.008, {"mat": "gold", "seg": 6, "steps": 3, "flat": 1.8})
		# the ears: thick gold cans, a dark hub, a thin cyan ring; a gold band round each one's front
		var c := Vector3(0.094 * sx, 0.062, 1.742)
		k.tube("EarCan", c, c + Vector3(0.026 * sx, 0, 0), 0.046, 0.044, {"mat": "gold", "seg": 28, "outline": 0.0})
		k.tube("EarHub", c, c + Vector3(0.029 * sx, 0, 0), 0.035, {"mat": "joint", "seg": 28, "outline": 0.0})
		k.tube("EarLight", c, c + Vector3(0.031 * sx, 0, 0), 0.026, {"mat": "glow_c", "seg": 28, "outline": 0.0})
		k.tube("EarCore", c, c + Vector3(0.033 * sx, 0, 0), 0.02, {"mat": "joint", "seg": 24, "outline": 0.0})
		k.tube("EarRim", c + Vector3(0.004 * sx, 0, 0), c + Vector3(0.03 * sx, 0, 0), 0.052, 0.05, {"mat": "gold", "seg": 28, "outline": 0.0})


## The neck's ribbed cables and the gold struts from the jaw to the collar; the gold bar under the back stripe.
func head_detail() -> void:
	k.bone("head")
	for sx in [1.0, -1.0]:
		for xy in [[0.02, -0.03], [0.034, 0.0], [0.028, 0.035]]:
			var x: float = xy[0]
			var y: float = xy[1]
			cable("NeckCable", [Vector3(x * sx, y, 1.67), Vector3(x * 1.15 * sx, y * 1.1, 1.62), Vector3(x * 1.3 * sx, y * 1.15, 1.575)], 0.0085, 0.009,
				{"mat": "joint", "seg": 8, "steps": 3})
		cable("NeckStrut", [Vector3(0.046 * sx, -0.05, 1.665), Vector3(0.05 * sx, -0.054, 1.62), Vector3(0.06 * sx, -0.064, 1.575)], 0.0065, 0.007,
			{"mat": "gold", "seg": 6, "steps": 3, "flat": 1.6})
	k.box("CrownBar", Vector3(0.05, 0.012, 0.009), Vector3(0, 0.18, 1.79), {"mat": "gold", "bevel": 0.003, "outline": 0.0, "r": k.rot(-12)})


# ---------------------------------------------------------------- the torso

func torso() -> void:
	# ---- pelvis: a dark brief tapering to a V, the cream belt edged in gold, the bull
	k.bone("pelvis")
	k.loft("Hips", Vector3(0, 0.01, 0.93), Vector3(0, 0.005, 1.085), [[0, 0.08, 0.07, 2.3], [0.5, 0.125, 0.088, 2.3], [1, 0.125, 0.088, 2.3]], {"mat": "joint"})
	k.loft("Brief", Vector3(0, -0.02, 0.89), Vector3(0, -0.012, 1.06), [[0, 0.024, 0.036, 2.3], [0.45, 0.07, 0.062, 2.3], [1, 0.12, 0.086, 2.3]],
		{"mat": "joint", "smooth": false, "seg": 16})
	k.loft("Belt", Vector3(0, 0.004, 1.07), Vector3(0, 0.004, 1.108), [[0, 0.146, 0.098, 3.6], [1, 0.142, 0.096, 3.6]], {"seg": 24, "smooth": false})
	k.loft("BeltEdgeLow", Vector3(0, 0.004, 1.064), Vector3(0, 0.004, 1.072), [[0, 0.149, 0.101, 3.6], [1, 0.149, 0.101, 3.6]], {"mat": "gold", "seg": 24})
	k.loft("BeltEdgeTop", Vector3(0, 0.004, 1.106), Vector3(0, 0.004, 1.114), [[0, 0.145, 0.099, 3.6], [1, 0.145, 0.099, 3.6]], {"mat": "gold", "seg": 24})
	k.box("BuckleSeat", Vector3(0.1, 0.02, 0.06), Vector3(0, -0.1, 1.086), {"mat": "joint", "bevel": 0.006, "taper": [[0.75, 1.0], [1.0, 1.0]]})
	bull(Vector3(0, -0.118, 1.072))
	k.box("BackBelt", Vector3(0.13, 0.024, 0.07), Vector3(0, 0.112, 1.09), {"bevel": 0.008})
	k.box("BackBeltGold", Vector3(0.136, 0.02, 0.008), Vector3(0, 0.114, 1.052), {"mat": "gold", "bevel": 0.002, "outline": 0.0})
	# ---- spine: dark segmented plating, a column of cream plates down the belly, a cream plate low on the back
	k.bone("spine")
	k.loft("Waist", Vector3(0, 0.0, 1.07), Vector3(0, 0.0, 1.30), [[0, 0.086, 0.072, 2.3], [0.5, 0.064, 0.066, 2.3], [1, 0.096, 0.08, 2.3]], {"mat": "joint"})
	var W: Array = k.lofted("Waist")
	for kk in 4:
		var t0 := 0.12 + kk * 0.2
		for sx in [1.0, -1.0]:
			k.shell("WaistScale", W, t0, t0 + 0.16, 52, 92, sx, {"proud": 0.002, "thick": 0.006, "bevel": 0.002, "nu": 3, "nv": 1})
			k.shell("WaistScaleBack", W, t0, t0 + 0.16, 100, 170, sx, {"proud": 0.001, "thick": 0.004, "bevel": 0.002, "mat": "grey", "nu": 4, "nv": 1})
	for kk in 4:
		for sx in [1.0, -1.0]:
			k.box("AbPlate", Vector3(0.036 - kk * 0.001, 0.024, 0.032), Vector3(0.021 * sx, -0.074 - kk * 0.003, 1.128 + kk * 0.04), {"mat": "grey", "bevel": 0.006,
				"taper": [[0.85, 1.0], [1.0, 1.0]], "r": k.rot(0, 0, -6 * sx)})
	k.box("AbGold", Vector3(0.004, 0.02, 0.15), Vector3(0, -0.09, 1.19), {"mat": "gold", "bevel": 0.0, "outline": 0.0})
	k.box("LowBack", Vector3(0.15, 0.03, 0.075), Vector3(0, 0.084, 1.15), {"bevel": 0.01, "taper": [[0.75, 1.0], [1.0, 1.0]]})
	k.box("LowBackGold", Vector3(0.154, 0.026, 0.007), Vector3(0, 0.086, 1.19), {"mat": "gold", "bevel": 0.002, "outline": 0.0})
	# ---- chest: angular pectoral plates meeting in a V round the core, gold seams, a high collar, the back's shield
	k.bone("chest")
	k.loft("ChestFrame", Vector3(0, 0.0, 1.27), Vector3(0, 0.0, 1.585),
		[[0, 0.084, 0.074, 2.3], [0.35, 0.13, 0.086, 2.3, 0, 0.002], [0.75, 0.188, 0.094, 2.3], [1, 0.14, 0.08, 2.3]], {"mat": "joint", "cap": 0.5})
	for sx in [1.0, -1.0]:
		k.loft("Pec", Vector3(0.058 * sx, -0.064, 1.3), Vector3(0.106 * sx, -0.028, 1.595),
			[[0, 0.026, 0.03, 2.2], [0.25, 0.066, 0.058, 2.3], [0.6, 0.1, 0.08, 2.3], [0.88, 0.095, 0.07, 2.3], [1, 0.08, 0.056, 2.4]],
			{"cap": 0.3, "seg": 12, "smooth": false})
		rim("PecRim", "Pec" if sx > 0 else "Pec.2", {"grow": 0.011})
		k.box("YokeGold", Vector3(0.009, 0.012, 0.1), Vector3(0.024 * sx, -0.098, 1.53), {"mat": "gold", "bevel": 0.002, "outline": 0.0, "r": k.rot(-12, 28 * sx, 0)})
		k.box("Rib", Vector3(0.046, 0.03, 0.038), Vector3(0.046 * sx, -0.086, 1.284), {"r": k.rot(0, -24 * sx, -14 * sx), "bevel": 0.006, "taper": [[0.8, 1.0], [1.0, 1.0]]})
		k.box("RibGold", Vector3(0.05, 0.026, 0.005), Vector3(0.046 * sx, -0.086, 1.263), {"mat": "gold", "r": k.rot(0, -24 * sx, -14 * sx), "bevel": 0.002, "outline": 0.0})
		k.loft("Blade", Vector3(0.088 * sx, 0.04, 1.34), Vector3(0.1 * sx, 0.028, 1.565),
			[[0, 0.06, 0.05, 2.3], [0.3, 0.092, 0.07, 2.3], [0.75, 0.096, 0.074, 2.3], [1, 0.08, 0.055, 2.3]], {"cap": 0.3, "seg": 12, "smooth": false})
		k.box("BladeGold", Vector3(0.004, 0.02, 0.2), Vector3(0.01 * sx, 0.122, 1.44), {"mat": "gold", "bevel": 0.0, "outline": 0.0})
		# the high collar: plates rising round the neck from the shoulders
		k.box("Trap", Vector3(0.1, 0.12, 0.03), Vector3(0.13 * sx, 0.0, 1.565), {"taper": [0.7, 0.8], "r": k.rot(0, 14 * sx), "bevel": 0.012})
	k.loft("Collar", Vector3(0, 0.012, 1.55), Vector3(0, 0.016, 1.6), [[0, 0.098, 0.086, 2.2], [1, 0.08, 0.072, 2.2]], {"seg": 20, "smooth": false})
	k.loft("CollarGold", Vector3(0, 0.016, 1.596), Vector3(0, 0.016, 1.606), [[0, 0.082, 0.074, 2.2], [1, 0.08, 0.072, 2.2]], {"mat": "gold", "seg": 20})
	k.box("CollarNotch", Vector3(0.05, 0.03, 0.05), Vector3(0, -0.07, 1.59), {"mat": "joint", "bevel": 0.004, "taper": [[0.2, 1.0], [1.0, 1.0]]})
	k.box("Sternum", Vector3(0.07, 0.03, 0.09), Vector3(0, -0.112, 1.47), {"bevel": 0.008, "taper": [[0.6, 1.0], [1.0, 1.0]]})
	k.box("BackShield", Vector3(0.2, 0.03, 0.13), Vector3(0, 0.102, 1.47), {"bevel": 0.012, "taper": [[0.7, 1.0], [1.0, 1.0]]})
	k.box("BackShieldLow", Vector3(0.16, 0.03, 0.06), Vector3(0, 0.096, 1.36), {"bevel": 0.01, "taper": [[0.6, 1.0], [1.0, 1.0]]})
	k.box("BackShieldGold", Vector3(0.2, 0.026, 0.007), Vector3(0, 0.103, 1.4), {"mat": "gold", "bevel": 0.002, "outline": 0.0})
	k.box("SpineChannel", Vector3(0.03, 0.02, 0.22), Vector3(0, 0.114, 1.42), {"mat": "joint", "bevel": 0.004})
	ring_light("Core", Vector3(0, -0.108, 1.42), Vector3(0, -1, 0), 0.062, 0.043, {"depth": 0.026})
	k.tube("CoreRing", Vector3(0, -0.104, 1.42), Vector3(0, -0.128, 1.42), 0.074, 0.072, {"mat": "gold", "seg": 28, "outline": 0.0})
	k.tube("CoreRingSeat", Vector3(0, -0.104, 1.42), Vector3(0, -0.13, 1.42), 0.066, {"mat": "joint", "seg": 28, "outline": 0.0})


## The belt's buckle: a solid gold bull's head - its broad brow, a long muzzle, ears out, thick horns sweeping out and up.
func bull(c: Vector3) -> void:
	var K := 1.5   # (its size: half again the first cut - it reads from across a room)
	var secs: Array = []
	for s in [[0, 0.04, 0.022, 2.3], [0.35, 0.036, 0.024, 2.3], [0.7, 0.026, 0.024, 2.4], [0.88, 0.024, 0.024, 2.4], [1, 0.028, 0.022, 2.4]]:
		secs.append([s[0], s[1] * K, s[2] * K, s[3]])
	k.loft("BullHead", c + Vector3(0, 0.008, 0.042) * K, c + Vector3(0, -0.016, -0.03) * K, secs,
		{"mat": "gold", "seg": 16, "front": Vector3(0, -1, 0), "cap": 0.4})
	for sx in [1.0, -1.0]:
		cable("BullHorn", [c + Vector3(0.03 * sx, 0.004, 0.036) * K, c + Vector3(0.07 * sx, -0.002, 0.04) * K, c + Vector3(0.085 * sx, -0.004, 0.056) * K,
			c + Vector3(0.084 * sx, -0.004, 0.072) * K], 0.015 * K, 0.005 * K, {"mat": "gold", "seg": 10, "steps": 3})
		k.box("BullEar", Vector3(0.026 * K, 0.01 * K, 0.014 * K), c + Vector3(0.048 * sx, 0.004, 0.026) * K, {"mat": "gold", "bevel": 0.004, "r": k.rot(0, -25 * sx), "outline": 0.0})
		k.ball("BullNostril", c + Vector3(0.011 * sx, -0.04, -0.036) * K, 0.006 * K, "joint", {"seg": 8, "outline": 0.0})
		k.ball("BullEye", c + Vector3(0.022 * sx, -0.02, 0.016) * K, 0.0045 * K, "joint", {"seg": 6, "outline": 0.0})


# ---------------------------------------------------------------- the legs

func legs(sx: float, sf: String) -> void:
	var hx: float = k.HIP_X * sx
	k.bone("thigh" + sf)
	k.ball("Hip", Vector3(hx, 0, k.HIP_Z), 0.075, "joint")
	k.loft("ThighCore", Vector3(hx, 0.005, k.HIP_Z - 0.03), Vector3(hx, 0.0, KNEE_Z + 0.02), [[0, 0.064, 0.068], [1, 0.045, 0.05]], {"mat": "joint", "seg": 14})
	k.loft("ThighArmor", Vector3(hx + 0.02 * sx, -0.012, k.HIP_Z + 0.05), Vector3(hx + 0.004 * sx, -0.008, KNEE_Z + 0.1),
		[[0, 0.086, 0.078, 2.3], [0.2, 0.094, 0.086, 2.4], [0.5, 0.072, 0.074, 2.4, 0, 0.006], [0.82, 0.046, 0.054, 2.3],
		[1, 0.048, 0.052, 2.3]], {"cap": 0.5, "seg": 16, "mat": "joint", "smooth": false})
	var TA: Array = k.lofted("ThighArmor", sx)
	# the tasset hanging from the belt over the hip's front and outside, its outer edge in gold
	k.shell("ThighPlate", TA, 0.36, 0.97, -58, 132, sx, {"proud": 0.003, "thick": 0.008, "bevel": 0.003, "nu": 7, "nv": 5, "cut": 0.12})
	k.shell("Tasset", TA, 0.0, 0.6, -8, 112, sx, {"proud": 0.03, "thick": 0.009, "bevel": 0.003, "nu": 7, "nv": 4, "cut": 0.3})
	k.shell("TassetGold", TA, 0.02, 0.5, 108, 118, sx, {"proud": 0.027, "thick": 0.009, "bevel": 0.002, "mat": "gold", "nu": 1, "nv": 4})
	for c in [8, 60]:
		k.shell("ThighSeam", TA, 0.66, 0.98, c, c + 3, sx, {"proud": 0.0, "thick": 0.0012, "bevel": 0.0, "mat": "joint", "nu": 1, "nv": 4})
	# ---- shin: the kneecap, its gold-and-cyan lights at the sides, the greave flaring at the calf
	k.bone("shin" + sf)
	k.ball("Knee", Vector3(hx, 0.0, KNEE_Z), 0.05, "joint")
	k.box("KneeCap", Vector3(0.092, 0.06, 0.17), Vector3(hx, -0.074, KNEE_Z + 0.03), {"taper": [[0.55, 1.0], [0.5, 0.6]], "r": k.rot(12), "bevel": 0.012})
	for s2 in [1.0, -1.0]:
		var c := Vector3(hx + 0.05 * s2, 0.0, KNEE_Z)
		k.tube("KneeCan", c, c + Vector3(0.016 * s2, 0, 0), 0.036, 0.034, {"mat": "gold", "seg": 24, "outline": 0.0})
		k.tube("KneeHub", c, c + Vector3(0.018 * s2, 0, 0), 0.027, {"mat": "joint", "seg": 24, "outline": 0.0})
		k.tube("KneeLight", c, c + Vector3(0.02 * s2, 0, 0), 0.021, {"mat": "glow_c", "seg": 24, "outline": 0.0})
		k.tube("KneeCore", c, c + Vector3(0.022 * s2, 0, 0), 0.014, {"mat": "joint", "seg": 20, "outline": 0.0})
	k.loft("ShinCore", Vector3(hx, 0.004, KNEE_Z - 0.03), Vector3(hx, 0.004, AZ + 0.02), [[0, 0.046, 0.05], [1, 0.036, 0.04]], {"mat": "joint", "seg": 14})
	k.loft("Greave", Vector3(hx, -0.006, KNEE_Z - 0.07), Vector3(hx, 0.0, AZ + 0.085),
		[[0, 0.05, 0.058, 2.3], [0.22, 0.068, 0.09, 2.3, 0, -0.018], [0.45, 0.066, 0.086, 2.3, 0, -0.016], [0.78, 0.044, 0.05, 2.3],
		[1, 0.036, 0.042, 2.3]], {"cap": 0.4, "seg": 14, "smooth": false})
	var G: Array = k.lofted("Greave", sx)
	k.shell("ShinKeel", G, 0.03, 0.97, -10, 10, sx, {"proud": 0.004, "thick": 0.012, "bevel": 0.002, "nu": 2, "nv": 6})
	k.shell("ShinRidge", G, 0.04, 0.96, -2, 2, sx, {"proud": 0.0155, "thick": 0.002, "bevel": 0.0, "mat": "gold", "nu": 1, "nv": 6})
	k.shell("ShinGold", G, 0.1, 0.9, 70, 76, sx, {"proud": 0.0, "thick": 0.002, "bevel": 0.0, "mat": "gold", "nu": 1, "nv": 6})
	# ---- foot: the ankle's gold ring, a cuff, the heel, an armoured top, four broad toes
	k.bone("foot" + sf)
	k.ball("Ankle", Vector3(hx, 0.0, AZ), 0.044, "joint")
	for s2r in [[1.0, 0.03], [-1.0, 0.024]]:
		var s2: float = s2r[0]
		var r: float = s2r[1]
		var o := s2 * sx   # (outside: the larger one)
		var c := Vector3(hx + 0.046 * o, 0.0, AZ + 0.005)
		var rr := r if s2 > 0 else 0.022
		k.tube("AnkleRing", c, c + Vector3(0.012 * o, 0, 0), rr, {"mat": "gold", "seg": 24, "outline": 0.0})
		k.tube("AnkleRingIn", c, c + Vector3(0.014 * o, 0, 0), rr * 0.55, {"mat": "joint", "seg": 16, "outline": 0.0})
	k.loft("AnkleCuff", Vector3(hx, 0.004, AZ + 0.11), Vector3(hx, 0.004, AZ + 0.05), [[0, 0.05, 0.058, 2.3], [1, 0.058, 0.066, 2.3]], {"seg": 12, "smooth": false})
	k.box("Heel", Vector3(0.1, 0.1, 0.17), Vector3(hx, 0.045, 0.09), {"taper": [0.85, 0.75], "bevel": 0.01})
	k.box("Instep", Vector3(0.13, 0.13, 0.094), Vector3(hx, -0.052, 0.062), {"taper": [0.82, 0.62], "shear": [0, 0.03], "bevel": 0.01})
	for t in [[-0.045, 0.1, 0.027, 6], [-0.014, 0.118, 0.028, 2], [0.017, 0.114, 0.027, -2], [0.047, 0.094, 0.025, -6]]:
		var dx: float = t[0]
		var ln: float = t[1]
		var w: float = t[2]
		var a: float = t[3]
		k.box("Toe", Vector3(w, ln, 0.046), Vector3(hx + dx * sx + a * 0.0015 * sx, -0.165, 0.03), {"taper": [0.86, 0.6], "shear": [0, 0.01], "bevel": 0.008,
			"r": k.rot(0, 0, a * sx)})
		k.box("ToeJoint", Vector3(w * 0.9, 0.03, 0.03), Vector3(hx + dx * sx, -0.112, 0.026), {"mat": "joint", "bevel": 0.003})
	k.box("HeelSpur", Vector3(0.05, 0.05, 0.05), Vector3(hx, 0.105, 0.04), {"taper": [0.6, 0.4], "r": k.rot(-20), "bevel": 0.008})


# ---------------------------------------------------------------- the arms

func arms(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * sx
	var ez: float = S.z - k.UPPER
	var wz: float = ez - k.FORE
	# ---- the shoulder cap: a bell over the shoulder, its open rim out and down past the arm's top, gold; a spiral
	k.bone("pauldron" + sf)
	var top := Vector3(x - 0.03 * sx, 0.0, S.z + 0.05)
	var low := Vector3(x + 0.055 * sx, 0.0, S.z - 0.11)
	var pd = k.loft("Pauldron", top, low, [[0, 0.028, 0.036, 2.0], [0.22, 0.068, 0.07, 2.2], [0.6, 0.084, 0.078, 2.3], [1, 0.087, 0.08, 2.3]],
		{"cap": 0.0, "seg": 16, "front": Vector3(0, -1, 0)})
	k.loft("PauldronRim", top.lerp(low, 0.9), low + (low - top) * 0.02, [[0, 0.09, 0.083, 2.3], [1, 0.091, 0.084, 2.3]], {"mat": "gold", "seg": 16,
		"front": Vector3(0, -1, 0)})
	k.loft("PauldronLame", low + (low - top) * 0.01, low + (low - top) * 0.2, [[0, 0.08, 0.074, 2.3], [1, 0.074, 0.068, 2.3]], {"seg": 10,
		"smooth": false, "front": Vector3(0, -1, 0)})
	k.loft("PauldronLameGold", low + (low - top) * 0.19, low + (low - top) * 0.23, [[0, 0.076, 0.07, 2.3], [1, 0.075, 0.069, 2.3]], {"mat": "gold",
		"seg": 10, "front": Vector3(0, -1, 0)})
	var ax := (low - top).normalized()
	var out := Vector3(sx, 0, 0) - ax * ax.x * sx
	out = (out.normalized() * 0.8 + Vector3(0, -0.6, 0)).normalized()
	spiral("PauldronSpiral", top.lerp(low, 0.55) + out * 0.085, out, pd, 0.066, {"turns": 2.2, "offset": 0.004, "flip": sx})
	# ---- the upper arm: a cream plate, the dark frame
	k.bone("upper" + sf)
	k.ball("Shoulder", Vector3(x, 0, S.z), 0.06, "joint")
	k.loft("UpperCore", Vector3(x, 0, S.z - 0.03), Vector3(x, 0, ez + 0.02), [[0, 0.044, 0.048], [1, 0.03, 0.034]], {"mat": "joint", "seg": 14})
	var UC: Array = k.lofted("UpperCore", sx)
	var tt := [[0.06, 0.4], [0.34, 0.68], [0.62, 0.95]]
	for kk in 3:   # (three plates shingled down the arm, front and outside)
		k.shell("UpperArmor", UC, tt[kk][0], tt[kk][1], -60 + kk * 8, 140 - kk * 8, sx, {"proud": 0.016 - kk * 0.005, "thick": 0.008, "bevel": 0.003, "nu": 6, "nv": 2,
			"cut": 0.15})
	# ---- the forearm: a great gauntlet flaring below the elbow, gold lines, a red mark outside, the wrist's cuff
	k.bone("fore" + sf)
	k.ball("Elbow", Vector3(x, 0.0, ez), 0.044, "joint")
	k.ball("ElbowCap", Vector3(x, 0.03, ez + 0.006), 0.04, "gold")
	k.loft("Gauntlet", Vector3(x, -0.004, ez - 0.035), Vector3(x, -0.004, wz + 0.04),
		[[0, 0.05, 0.054, 2.3], [0.25, 0.056, 0.06, 2.3, 0.004 * sx], [0.75, 0.07, 0.07, 2.3, 0.01 * sx], [1, 0.064, 0.064, 2.3, 0.008 * sx]],
		{"cap": 0.4, "seg": 14, "smooth": false})
	var GA: Array = k.lofted("Gauntlet", sx)
	k.shell("ForeGold", GA, 0.08, 0.92, 112, 118, sx, {"proud": 0.0, "thick": 0.002, "bevel": 0.0, "mat": "gold", "nu": 1, "nv": 6})
	k.shell("ForeSeam", GA, 0.1, 0.9, 20, 23, sx, {"proud": 0.0, "thick": 0.0012, "bevel": 0.0, "mat": "joint", "nu": 1, "nv": 6})
	k.loft("ForeCore", Vector3(x, 0, ez - 0.02), Vector3(x, 0, wz), [[0, 0.036, 0.04], [1, 0.03, 0.034]], {"mat": "joint", "seg": 14})
	k.loft("Cuff", Vector3(x, -0.004, wz + 0.05), Vector3(x, -0.004, wz + 0.01), [[0, 0.05, 0.054, 2.3], [1, 0.052, 0.056, 2.3]], {"seg": 12, "smooth": false})
	k.loft("CuffGold", Vector3(x, -0.004, wz + 0.054), Vector3(x, -0.004, wz + 0.046), [[0, 0.052, 0.056, 2.3], [1, 0.052, 0.056, 2.3]], {"mat": "gold", "seg": 12})
	var pn := on(GA, 0.3, 90, sx)
	spiral("ForeMark", pn[0], pn[1], k.obj("Gauntlet" if sx > 0 else "Gauntlet.2"), 0.02, {"turns": 1.4, "offset": 0.003, "flip": sx, "band": 1.0})
	hand(sx, sf)


## A jointed hand 0.23 m from the wrist to the fingertips: a dark palm, a broad cream back plate, four fingers of three
## cream bones on dark knuckles, a thumb of two.
func hand(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * sx
	var wz: float = S.z - k.UPPER - k.FORE
	k.bone("hand" + sf)
	k.tube("Wrist", Vector3(x, 0, wz + 0.02), Vector3(x, 0, wz - 0.012), 0.032, {"mat": "joint"})
	k.box("Palm", Vector3(0.03, 0.092, 0.1), Vector3(x - 0.006 * sx, -0.004, wz - 0.056), {"mat": "joint", "bevel": 0.008})
	k.box("HandBack", Vector3(0.022, 0.1, 0.078), Vector3(x + 0.019 * sx, -0.004, wz - 0.046), {"bevel": 0.006, "taper": [[1.0, 0.9], [1.0, 1.0]]})
	var tc := Vector3(x - 0.004 * sx, -0.052, wz - 0.03)
	for kk in 2:
		var p := tc + Vector3(-0.006 * sx, -0.014 * kk, -0.026 * kk)
		k.ball("ThumbJoint", p, 0.009, "joint", {"seg": 8, "outline": 0.0})
		k.box("Thumb", Vector3(0.022, 0.021, 0.032), p + Vector3(-0.002 * sx, -0.007, -0.014), {"bevel": 0.004, "r": k.rot(25)})
	k.bone("fingers" + sf)
	for kk in 4:
		var y := -0.042 + kk * 0.028
		var ln := 1.0 - 0.08 * absf(kk - 1.3)
		var z := wz - 0.112
		for sl0 in [0.048, 0.038, 0.031]:
			var sl: float = sl0 * ln
			k.ball("Knuckle", Vector3(x, y, z), 0.0135, "joint", {"seg": 8, "outline": 0.0})
			k.box("Finger", Vector3(0.02, 0.0185, sl * 0.8), Vector3(x + 0.002 * sx, y, z - sl * 0.5 - 0.005), {"bevel": 0.0035, "outline": 0.0})
			z -= sl + 0.009
