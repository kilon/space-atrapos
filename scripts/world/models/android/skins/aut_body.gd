extends RefCounted
## The automaton's own body, sculpted from the user's reference sheets (external/images/automaton_head_sheet.png, the
## head in profile, front and back; automaton_body_sheet.png, the turnaround with its close-ups): a slender figure of
## cream ceramic plates that share their seams, edged in gold, over a dark segmented frame - a domed head with a red
## stripe and temple spirals, one great amber eye under a heavy brow, a sculpted face, ears of cream and gold round a
## cyan ring; shoulder caps with red spirals; the cyan core in its gold ring; the belt's gold bull; the knees' lights;
## jointed hands and toes. (2026-12-22: made anew with aut_forms.gd; the first cut was the port of aut_body.py.)
##
## How it's made: each part of the body is a form (F.Cyl / F.Ell - its outline measured on the sheets) and its plates are
## outlines traced on the sheets, cut out of that form (f.panel) - so change a form and its plates follow. The tracing
## helpers _tf / _tb / _hf / _hs / _hb take the sheets' own pixels (the crops noted at each).
## Only the automaton wears this (automaton.gd build()); every piece hangs on the kit's rig, so the clips play as before.
## Gold fittings and hoses are the Detail layer (head_detail). Authored on the left; the right is its mirror (f.mx).
## Made with the automaton skin: AutBody.new(automaton).

const F := preload("res://scripts/world/models/android/skins/aut_forms.gd")

var A                    # the automaton skin
var k                    # the kit
var f                    # the sculpting tools (aut_forms.gd)

const X := Vector3(1, 0, 0)
const Y := Vector3(0, 1, 0)
const Z := Vector3(0, 0, 1)
var KNEE_Z := 0.99 - 0.45
var AZ := 0.99 - 0.45 - 0.43


func _init(automaton) -> void:
	A = automaton
	k = automaton.k
	f = F.new(k)


# ---------------------------------------------------------------- the sheets' pixels -> metres

## The body sheet's torso, front (the crop 30,120 x5): [x, z].
static func _tf(p: Array) -> Array:
	return p.map(func(q): return [(q[0] - 845.0) * 0.0005184, 1.628 - q[1] * 0.0005184])


## ... its back (the crop 640,120 x5): the picture's right half, made on the left (it's symmetrical).
static func _tb(p: Array) -> Array:
	return p.map(func(q): return [(q[0] - 727.0) * 0.0005184, 1.628 - q[1] * 0.0005184])


## The head sheet, front: [x, z].
static func _hf(p: Array) -> Array:
	return p.map(func(q): return [(q[0] - 1097.0) * 0.000553, 1.90 - (q[1] - 15.0) * 0.000586])


## ... its left side: [y, z].
static func _hs(p: Array) -> Array:
	return p.map(func(q): return [(q[0] - 117.0) * 0.000555 - 0.118, 1.90 - (q[1] - 15.0) * 0.000586])


## ... its back (the picture's right half, made on the left).
static func _hb(p: Array) -> Array:
	return p.map(func(q): return [(q[0] - 1808.0) * 0.000553, 1.90 - (q[1] - 15.0) * 0.000586])


## fn once for each side (f.mx: +1 its left, -1 its right).
func both(fn: Callable) -> void:
	for sx in [1.0, -1.0]:
		f.mx = sx
		fn.call()
	f.mx = 1.0


# ---------------------------------------------------------------- the forms (m; measured on the sheets)

func _dome(o := Vector3(0, 0, 1), up := Vector3(0, -1, 0)):
	return F.Ell.new(Vector3(0, 0.022, 1.762), [0.117, 0.138, 0.138, 0.138, 0.15], 2.15, o, up)


## The face: [z, cx, cy, out, in, front, back, n].
func _face():
	return F.Cyl.new([[1.765, 0, 0.0, 0.104, 0.104, 0.102, 0.12, 2.3], [1.735, 0, 0.0, 0.101, 0.101, 0.103, 0.12, 2.3],
		[1.70, 0, 0.0, 0.092, 0.092, 0.101, 0.12, 2.2], [1.665, 0, -0.01, 0.073, 0.073, 0.087, 0.10, 2.2],
		[1.635, 0, -0.02, 0.052, 0.052, 0.074, 0.08, 2.3], [1.605, 0, -0.035, 0.031, 0.031, 0.052, 0.05, 2.5]])


func _chest():
	return F.Cyl.new([[1.60, 0, 0.012, 0.085, 0.085, 0.062, 0.10, 2.3], [1.555, 0, 0.01, 0.125, 0.125, 0.074, 0.118, 2.3],
		[1.52, 0, 0.005, 0.156, 0.156, 0.092, 0.126, 2.4], [1.46, 0, 0.0, 0.172, 0.172, 0.118, 0.134, 2.5],
		[1.39, 0, 0.0, 0.172, 0.172, 0.13, 0.134, 2.6], [1.33, 0, 0.0, 0.172, 0.172, 0.128, 0.124, 2.6],
		[1.28, 0, 0.0, 0.152, 0.152, 0.116, 0.108, 2.5], [1.22, 0, 0.0, 0.128, 0.128, 0.104, 0.09, 2.4]])


func _waist():
	return F.Cyl.new([[1.32, 0, 0.0, 0.148, 0.148, 0.112, 0.105, 2.4], [1.26, 0, 0.0, 0.135, 0.135, 0.108, 0.094, 2.4],
		[1.20, 0, 0.0, 0.118, 0.118, 0.104, 0.084, 2.4], [1.15, 0, 0.0, 0.116, 0.116, 0.10, 0.082, 2.4],
		[1.06, 0, 0.0, 0.126, 0.126, 0.096, 0.088, 2.4]])


func _belt():
	return F.Cyl.new([[1.17, 0, 0.004, 0.150, 0.150, 0.112, 0.104, 2.7], [1.11, 0, 0.004, 0.157, 0.157, 0.114, 0.108, 2.7],
		[1.04, 0, 0.004, 0.150, 0.150, 0.110, 0.108, 2.7]])


func _pelvis():
	return F.Cyl.new([[1.10, 0, 0.0, 0.13, 0.13, 0.098, 0.094, 2.3], [1.03, 0, 0.0, 0.126, 0.126, 0.094, 0.098, 2.3],
		[0.98, 0, 0.0, 0.092, 0.092, 0.084, 0.092, 2.3], [0.93, 0, 0.0, 0.05, 0.05, 0.064, 0.072, 2.3],
		[0.905, 0, 0.0, 0.034, 0.034, 0.046, 0.052, 2.3]])


func _thigh():
	return F.Cyl.new([[1.04, 0.112, 0.0, 0.082, 0.05, 0.082, 0.088, 2.3], [0.97, 0.108, 0.0, 0.094, 0.064, 0.09, 0.096, 2.3],
		[0.88, 0.106, 0.0, 0.092, 0.076, 0.094, 0.092, 2.3], [0.78, 0.105, 0.0, 0.078, 0.07, 0.084, 0.078, 2.3],
		[0.68, 0.105, 0.0, 0.062, 0.058, 0.066, 0.064, 2.3], [0.57, 0.105, 0.0, 0.05, 0.05, 0.054, 0.056, 2.3]])


func _shin():
	return F.Cyl.new([[0.51, 0.105, 0.0, 0.05, 0.048, 0.052, 0.058, 2.3], [0.455, 0.105, 0.0, 0.066, 0.06, 0.064, 0.08, 2.3],
		[0.40, 0.105, 0.0, 0.069, 0.062, 0.068, 0.086, 2.3], [0.34, 0.105, 0.0, 0.056, 0.052, 0.064, 0.066, 2.3],
		[0.27, 0.105, 0.0, 0.044, 0.042, 0.055, 0.046, 2.3], [0.21, 0.105, 0.0, 0.042, 0.04, 0.052, 0.042, 2.3],
		[0.13, 0.105, 0.0, 0.044, 0.042, 0.05, 0.046, 2.3]])


func _upper():
	var x: float = k.SHOULDER.x
	return F.Cyl.new([[1.46, x, 0, 0.040, 0.036, 0.038, 0.040, 2.3], [1.38, x, 0, 0.048, 0.043, 0.051, 0.054, 2.3],
		[1.32, x, 0, 0.048, 0.043, 0.052, 0.054, 2.3], [1.22, x, 0, 0.038, 0.036, 0.042, 0.042, 2.3]])


func _fore():
	var x: float = k.SHOULDER.x
	return F.Cyl.new([[1.225, x, 0, 0.044, 0.04, 0.046, 0.05, 2.3], [1.17, x, 0, 0.060, 0.052, 0.058, 0.062, 2.3],
		[1.11, x, 0, 0.059, 0.05, 0.057, 0.058, 2.3], [1.04, x, 0, 0.046, 0.041, 0.046, 0.045, 2.3],
		[0.97, x, 0, 0.038, 0.035, 0.040, 0.038, 2.3], [0.925, x, 0, 0.038, 0.036, 0.040, 0.038, 2.3]])


# ---------------------------------------------------------------- the head

func head() -> void:
	k.bone("head")
	f.mx = 1.0
	# the skull under the plates: it draws in behind the eye, the cheeks and the nape
	f.ball("Skull", _dome(), {"inset": 0.0095, "seg": 32, "nv": 16, "dip": func(d: Vector3) -> float:
		return maxf(maxf(0.05 * smoothstep(0.62, 0.42, d.z) * smoothstep(-0.15, -0.5, d.y), 0.03 * smoothstep(0.16, 0.06, d.z) * smoothstep(0.75, 0.45, d.y)), 0.045 * smoothstep(-0.25, -0.5, d.z))})
	_crown()
	both(_head_side)
	_eye()
	_faceplate()
	_nape()
	_neck()


## A point of the dome as the head sheet shows it: from the front, the left side, the back (pixels), from above (m).
func _df(px: float, py: float) -> Vector3:
	var d = _dome()
	return d.at(d.f((px - 1097.0) * 0.000553, 1.90 - (py - 15.0) * 0.000586))


func _ds(px: float, py: float) -> Vector3:
	var d = _dome()
	return d.at(d.s((px - 117.0) * 0.000555 - 0.118, 1.90 - (py - 15.0) * 0.000586))


func _db(px: float, py: float) -> Vector3:
	var d = _dome()
	return d.at(d.b((px - 1808.0) * 0.000553, 1.90 - (py - 15.0) * 0.000586))


func _du(x: float, y: float) -> Vector3:
	var d = _dome()
	return d.at(d.u(x, y))


## Points of a form as its chart's outline, the runs between them cut so they follow it.
static func _on(S, pts: Array, closed := true, cuts := 3) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in (n if closed else n - 1):
		for j in cuts:
			out.append(S.p((pts[i] as Vector3).lerp(pts[(i + 1) % n], float(j) / cuts)))
	if not closed:
		out.append(S.p(pts[n - 1]))
	return out


## The left half's points with their mirror (from the top on the middle line round to its bottom).
static func _both(half: Array) -> Array:
	var out := half.duplicate()
	for i in range(half.size() - 1, -1, -1):
		if absf(half[i].x) > 1e-5:
			out.append(Vector3(-half[i].x, half[i].y, half[i].z))
	return out


func _brow_lift(p: Vector3) -> float:
	return 0.0085 * smoothstep(1.812, 1.772, p.z) * smoothstep(0.02, -0.06, p.y)


## The crown: one long plate over the top, brow to nape, the red stripe down its middle to a gold tip on the brow; the
## brow's middle plate under it with the stripe's drop.
func _crown() -> void:
	var top = _dome(Vector3(0, 0.22, 1))
	var half := [_df(1097, 101), _df(1186, 101), _du(0.0515, -0.045), _du(0.053, 0.0), _du(0.0545, 0.05), _du(0.0555, 0.10), _db(1909, 110), _db(1911, 160), _db(1911, 205), _db(1862, 230), _db(1808, 230)]
	f.panel("Crown", top, _on(top, _both(half)), {"h": 0.0085, "step": 0.0155})
	var st := PackedVector2Array()
	st.append(top.p(_df(1097, 98)))
	st.append(top.p(_df(1097, 88)))
	for i in 13:
		st.append(top.p(_du(0, -0.069 + i * 0.0143)))
	st.append(top.p(_du(0, 0.117)))
	for i in 7:
		st.append(top.p(_db(1808, 96 + i * 22)))
	f.paint("CrownStripe", top, st, func(_t): return 0.030, {"h": 0.0095, "across": 4})
	var fr = _dome(Vector3(0, -1, 0.35))
	var lift := _brow_lift
	f.panel("BrowMid", fr, _on(fr, _both([_df(1097, 103), _df(1187, 103), _df(1203, 126), _df(1174, 190), _df(1186, 219), _df(1158, 206), _df(1097, 212)])), {"h": 0.0075, "lift": lift, "step": 0.0135, "sink": 0.014})
	f.panel("StripeTip", fr, _on(fr, _both([_df(1097, 97), _df(1123.5, 97), _df(1123.5, 126), _df(1097, 126)])), {"h": 0.0105, "mat": "red", "sink": 0.004, "gap": 0.0, "fil": 0.001, "r": 0.001})
	f.trim("StripeGold", fr, _on(fr, [_df(1067, 97), _df(1067, 129.5), _df(1127, 129.5), _df(1127, 97)], false), 0.0042, {"h": 0.0118})
	f.paint("BrowDrop", fr, _on(fr, [_df(1097, 135), _df(1097, 200)], false, 6), func(t): return lerpf(0.0225, 0.010, t), {"h": 0.0085, "lift": lift, "across": 3})


## One side of the head: the brow's wing, the temple with its spiral, the gold in the channels, the ear.
func _head_side() -> void:
	var fr = _dome(Vector3(0.9, -0.8, 0.15))
	var sd = _dome(Vector3(1, 0.1, 0.35))
	# the brow's wing: from the middle plate back to a point over the ear
	f.panel("BrowSide", fr, _on(fr, [_df(1187, 103), _df(1203, 126), _df(1174, 190), _df(1186, 219), _df(1243, 248), _ds(262, 247), _ds(300, 262), _ds(345, 232), _ds(366, 188), _ds(306, 142), _ds(262, 113)]),
		{"h": 0.0075, "lift": _brow_lift, "step": 0.0135, "sink": 0.014})
	# the temple and its spiral
	f.panel("Temple", sd, _on(sd, [_ds(311, 118), _ds(345, 80), _ds(400, 60), _ds(455, 56), _du(0.0605, 0.10), _db(1917, 112), _db(1920, 160), _db(1920, 204), _ds(531, 211), _ds(500, 205), _ds(440, 202), _ds(385, 214), _ds(370, 184), _ds(342, 142)]), {"h": 0.0075, "step": 0.0145})
	var c: Vector2 = sd.p(_ds(447, 122))
	f.paint("TempleSpiral", sd, F.spiral(sd, c, 0.002, 0.0345, 1.85, 200.0, -1.0, 44), func(t): return lerpf(0.006, 0.0135, minf(1.0, t * 2.0)) * lerpf(0.2, 1.0, smoothstep(1.0, 0.86, t)), {"h": 0.0086})
	# gold in the channels: before the temple, under it, along the crown behind
	f.trim("ChannelGold", sd, _on(sd, [_ds(268, 112), _ds(306, 129), _ds(338, 154), _ds(367, 194)], false), 0.0048, {"h": 0.0062})
	f.trim("CrownGold", _dome(Vector3(0.4, 1, 0.5)), _on(_dome(Vector3(0.4, 1, 0.5)), [_du(0.0580, 0.10), _db(1914.5, 130), _db(1915.5, 206)], false), 0.0034, {"h": 0.0050})
	_ear()


func _ear() -> void:
	var c := Vector3(0.094, 0.0750, 1.7155)
	f.lathe("EarSocket", c - X * 0.02, X, [[0.051, 0.0], [0.051, 0.026], [0.045, 0.030], [0.0, 0.030]], {"mat": "joint"})
	f.lathe("EarBack", c, X, [[0.0470, 0.0], [0.0485, 0.004], [0.0485, 0.0090], [0.0465, 0.0115], [0.036, 0.0115]], {"mat": "gold", "seg": 36})
	f.lathe("EarRing", c, X, [[0.0445, 0.010], [0.0455, 0.0135], [0.0425, 0.0225], [0.0395, 0.0265], [0.0315, 0.0305], [0.0295, 0.0300], [0.0285, 0.022]], {"mat": "armor", "seg": 36, "split": 30.0})
	f.lathe("EarGold", c, X, F.hoop(0.0270, 0.0030, 0.0045, 0.0265, 6), {"mat": "gold", "seg": 32, "loop": true, "split": 0.0})
	f.lathe("EarWell", c, X, [[0.0250, 0.028], [0.0225, 0.0225], [0.0, 0.0225]], {"mat": "visor", "seg": 28})
	f.lathe("EarLight", c, X, F.hoop(0.0178, 0.0026, 0.0022, 0.0238, 6), {"mat": "glow_c", "seg": 32, "loop": true, "split": 0.0})
	f.lathe("EarHub", c, X, [[0.0115, 0.022], [0.0105, 0.0255], [0.0, 0.0262]], {"mat": "joint", "seg": 20})
	# the gold arch over the ear, from the cheek round to the nape
	var pts: Array = []
	for i in 11:
		var a := deg_to_rad(-12.0 + 21.0 * i)
		pts.append(c + X * lerpf(0.009, 0.001, absf(i - 4) / 6.0) + (-Y * cos(a) + Z * sin(a)) * 0.0555)
	f.pipe("EarArch", pts, 0.0062, 0.0062, {"mat": "gold", "seg": 6, "steps": 2, "flat": 0.75, "hint": X})


## The eye: a dark almond socket under the brow, rings of alloy and gold round a domed amber iris cut in segments.
func _eye() -> void:
	f.mx = 1.0
	var S = _face().grown(-0.010)
	f.core("Socket", S, 1.80, 1.70, {"seg": 28, "nv": 4, "mat": "visor"})
	var c := Vector3(0, -0.083, 1.7625)
	var ax := Vector3(0, -1, 0)
	f.lathe("EyeHousing", c, ax, [[0.0485, 0.0], [0.0475, 0.011], [0.0445, 0.0135], [0.042, 0.012]], {"mat": "grey", "seg": 40})
	f.lathe("EyeGold", c, ax, F.hoop(0.0405, 0.0024, 0.0034, 0.0135, 6), {"mat": "gold", "seg": 40, "loop": true, "split": 0.0})
	f.lathe("EyeRim", c, ax, [[0.0385, 0.013], [0.0365, 0.0155], [0.0355, 0.013], [0.034, 0.012]], {"mat": "joint", "seg": 40})
	# the iris: a dark bed, its outer ring orange, its inner amber - each of wedges with fine gaps - round the pupil
	f.lathe("EyeBed", c, ax, [[0.036, 0.010], [0.0355, 0.0125], [0.0, 0.0165]], {"mat": "visor", "seg": 36})
	for ring in [[0.0342, 0.0255, 20, "glow", 0.0135, 0.0152], [0.0248, 0.0112, 20, "glow_y", 0.0155, 0.0182]]:
		var n: int = ring[2]
		for i in n:
			var a0 := TAU * (i + 0.04) / n
			var a1 := TAU * (i + 0.96) / n
			var bm = k.poly()
			for q in [[ring[0], a0, ring[4]], [ring[0], a1, ring[4]], [ring[1], a1, ring[5]], [ring[1], a0, ring[5]]]:
				bm.add_vert(c + ax * float(q[2]) + (X * cos(q[1]) + Z * sin(q[1])) * float(q[0]))
			bm.add_face(PackedInt32Array([0, 1, 2, 3]))
			if bm.face_normal(0).y > 0:
				bm.reverse_faces()
			f.emit("EyeCell", bm, ring[3], false)
	f.lathe("EyePupil", c, ax, [[0.0108, 0.0165], [0.0098, 0.0195], [0.0, 0.0205]], {"mat": "visor", "seg": 24})
	both(func():
		# the socket's lids: slats and gold ticks fanning from the eye to the ear
		for i in 4:
			var a := 34.0 + i * 9.0
			f.panel("EyeSlat", S, F.uvs([[a, 1.780 - i * 0.002], [a + 7.4, 1.779 - i * 0.002], [a + 6.4, 1.742 + i * 0.0045], [a - 0.6, 1.738 + i * 0.0045]]), {"h": 0.0035 - i * 0.0004, "mat": "grey", "fil": 0.001, "gap": 0.0006, "r": 0.001, "step": 0.02, "sink": 0.003})
			f.trim("EyeTick", S, F.uvs([[a + 1.2, 1.774 - i * 0.002], [a + 0.7, 1.748 + i * 0.0045]]), 0.0022, {"h": 0.0046 - i * 0.0004, "r": 0.0006, "sink": 0.0}))


## The face: one sculpted plate - cheekbones, a nose down its middle, lips, a narrow chin - its jaw edged in gold.
func _faceplate() -> void:
	f.mx = 1.0
	var S = _face()
	f.core("FaceBed", S, 1.722, 1.603, {"inset": 0.007, "seg": 24, "nv": 6})
	var sculpt := func(p: Vector3) -> float:
		var x := absf(p.x)
		var z := p.z
		var d := 0.0
		if p.y > 0.0:
			return 0.0
		d += 0.0105 * exp(-pow(x / 0.0085, 2.0)) * smoothstep(1.733, 1.682, z) * smoothstep(1.6680, 1.6775, z)           # the nose
		d += 0.0030 * exp(-pow(x / 0.017, 2.0)) * smoothstep(1.735, 1.69, z) * smoothstep(1.665, 1.68, z)
		d += 0.0042 * exp(-pow((x - 0.058) / 0.022, 2.0)) * exp(-pow((z - 1.712) / 0.018, 2.0))                            # the cheekbones
		d -= 0.0040 * exp(-pow((x - 0.040) / 0.016, 2.0)) * exp(-pow((z - 1.672) / 0.018, 2.0))                            # the hollows under them
		d += 0.0034 * exp(-pow(x / 0.019, 2.0)) * exp(-pow((z - 1.6630) / 0.0055, 2.0))                                    # the lips
		d += 0.0030 * exp(-pow(x / 0.015, 2.0)) * exp(-pow((z - 1.6465) / 0.0055, 2.0))
		d -= 0.0046 * exp(-pow(x / 0.023, 4.0)) * exp(-pow((z - 1.6552 + x * 0.09) / 0.0030, 2.0))                                    # the mouth between them
		d += 0.0036 * exp(-pow(x / 0.016, 2.0)) * exp(-pow((z - 1.6225) / 0.010, 2.0))                                     # the chin
		return d
	# its outline: the eye's notch, up to the cheeks' corners, down to the jaw and the chin (the front view)
	var half := [[0.0, 1.7205], [0.026, 1.7225], [0.046, 1.735], [0.082, 1.7535], [0.090, 1.744], [0.0905, 1.722], [0.076, 1.700], [0.062, 1.688],
		[0.054, 1.668], [0.040, 1.640], [0.026, 1.6175], [0.018, 1.6125], [0.0, 1.6125]]
	f.panel("Face", S, F.see(S.f, F.sym(half), true, 3), {"h": 0.005, "lift": sculpt, "step": 0.0048, "sink": 0.012, "gap": 0.0, "fil": 0.003})
	f.paint("FaceDrop", S, F.see(S.f, [[0.0, 1.7195], [0.0, 1.680]], false, 8), func(t): return lerpf(0.0215, 0.0075, t), {"h": 0.0058, "lift": sculpt, "across": 6})
	# the mouth's line, turned down a little at its corners, and the shade under the lower lip
	f.paint("Mouth", S, F.see(S.f, [[-0.0255, 1.6530], [-0.013, 1.6555], [0.0, 1.6560], [0.013, 1.6555], [0.0255, 1.6530]], false, 4), func(t): return 0.0021 * pow(maxf(sin(PI * t), 0.02), 0.5), {"h": 0.0066, "lift": sculpt, "across": 2, "mat": "visor"})
	both(func():
		# the gold jaw: from the ear down along the cheek to the chin and round under it
		f.trim("JawGold", S, F.see(S.f, [[0.0665, 1.692], [0.0585, 1.670], [0.0445, 1.640], [0.030, 1.6155], [0.020, 1.609], [0.0, 1.609]], false), 0.0085, {"h": 0.0068, "sink": 0.008})
		# the cheek back to the ear, the jaw's guard under it
		var W = S.grown(-0.0015)
		f.panel("Cheek", W, F.uvs([[61, 1.750], [80, 1.747], [100, 1.751], [104, 1.722], [97, 1.697], [80, 1.689], [60, 1.687], [52, 1.693], [54, 1.703], [61, 1.722]]), {"h": 0.0055, "step": 0.014})
		f.panel("JawGuard", W, F.uvs([[64, 1.683], [80, 1.684], [98, 1.690], [104, 1.678], [92, 1.660], [70, 1.640], [58, 1.634], [54, 1.640]]), {"h": 0.0065, "step": 0.014}))


## The back of the head: the wide plate under the dome, the channel, the nape's guard.
func _nape() -> void:
	f.mx = 1.0
	var bk = _dome(Vector3(0, 1, -0.05), Z)
	f.panel("RearPlate", bk, _on(bk, _both([_db(1808, 262), _db(1849, 262), _db(1865, 235), _db(1915, 211), _ds(531, 217), _ds(556, 262), _ds(585, 303), _db(1912, 328), _db(1808, 328)])), {"h": 0.0085, "step": 0.0165})
	f.panel("RearClasp", bk, _on(bk, _both([_db(1808, 234), _db(1862, 234), _db(1847, 259), _db(1808, 259)])), {"h": 0.0115, "mat": "gold", "gap": 0.0004, "fil": 0.001, "step": 0.008})
	# (under it the skull goes in: the nape's guard stands off the neck)
	var N = F.Cyl.new([[1.725, 0, 0.022, 0.098, 0.098, 0.09, 0.128, 2.3], [1.69, 0, 0.022, 0.09, 0.09, 0.08, 0.116, 2.3], [1.645, 0, 0.02, 0.068, 0.068, 0.06, 0.086, 2.3]])
	f.core("NapeBed", N, 1.72, 1.65, {"inset": 0.012, "seg": 24, "nv": 3, "mat": "joint"})
	f.panel("NapeGuard", N, F.see(N.b, F.sym([[0.0, 1.703], [0.050, 1.703], [0.062, 1.686], [0.040, 1.662], [0.026, 1.668], [0.0, 1.668]])), {"h": 0.007, "step": 0.016})
	both(func():
		f.panel("NapeSide", N, F.uvs([[146, 1.704], [118, 1.714], [112, 1.694], [126, 1.672], [146, 1.660], [141, 1.682]]), {"h": 0.006, "step": 0.016}))


## The neck: dark columns round a throat plate (head bone: they turn with it, down into the collar).
func _neck() -> void:
	f.mx = 1.0
	var N = _throat()
	f.core("Neck", N, 1.70, 1.49, {"inset": 0.004, "seg": 20, "nv": 5})
	f.panel("Throat", N, F.uvs([[-17, 1.632], [17, 1.632], [22, 1.60], [13, 1.575], [-13, 1.575], [-22, 1.60]]), {"mat": "grey", "h": 0.004, "step": 0.02})
	f.panel("ThroatLow", N, F.uvs([[-12, 1.572], [12, 1.572], [15, 1.545], [10, 1.50], [-10, 1.50], [-15, 1.545]]), {"mat": "grey", "h": 0.004, "step": 0.02})
	f.panel("NeckBack", N, F.uvs([[166, 1.665], [194, 1.665], [194, 1.612], [166, 1.612]]), {"mat": "grey", "h": 0.005, "step": 0.02})
	f.panel("NeckBackLow", N, F.uvs([[167, 1.608], [193, 1.608], [191, 1.53], [169, 1.53]]), {"mat": "grey", "h": 0.005, "step": 0.02})


func _throat():
	return F.Cyl.new([[1.70, 0, 0.018, 0.062, 0.062, 0.062, 0.068, 2.2], [1.64, 0, 0.012, 0.055, 0.055, 0.055, 0.062, 2.2],
		[1.58, 0, 0.012, 0.054, 0.054, 0.052, 0.062, 2.2], [1.49, 0, 0.012, 0.064, 0.064, 0.06, 0.07, 2.2]])


## The neck's muscles - long dark cords from the skull to the collar - and the gold struts sweeping down before them.
func head_detail() -> void:
	k.bone("head")
	both(func():
		var N = _throat()
		for a in [[34.0, 27.0, 0.0085], [58.0, 48.0, 0.0095], [84.0, 74.0, 0.0095], [110.0, 104.0, 0.0095], [138.0, 136.0, 0.009]]:
			var pts: Array = []
			for i in 5:
				var t := i / 4.0
				var uv := Vector2(lerpf(a[0], a[1], t), lerpf(1.69, 1.505, t))
				pts.append(N.at(uv) + F.nrm(N, uv) * 0.0005)
			f.pipe("NeckCord", pts, a[2], a[2] * 1.12, {"mat": "joint", "seg": 7, "steps": 2})
		var st: Array = []
		for q in [[112.0, 1.640, 0.012], [96.0, 1.634, 0.014], [74.0, 1.610, 0.013], [54.0, 1.572, 0.012], [40.0, 1.535, 0.012], [30.0, 1.505, 0.014]]:
			var uv := Vector2(q[0], q[1])
			st.append(N.at(uv) + F.nrm(N, uv) * float(q[2]))
		f.pipe("NeckStrut", st, 0.0058, 0.0066, {"mat": "gold", "seg": 6, "steps": 3, "flat": 0.6, "hint": Vector3(0.6, -0.6, 0.3)}))


# ---------------------------------------------------------------- the torso

func torso() -> void:
	_pelvis_parts()
	_waist_parts()
	_chest_parts()


func _pelvis_parts() -> void:
	k.bone("pelvis")
	f.mx = 1.0
	var P = _pelvis()
	f.core("Hips", P, 1.10, 0.905, {"seg": 28, "nv": 7})
	# the brief's plates, front and back
	f.panel("BriefMid", P, F.see(P.f, F.sym([[0.0, 1.03], [0.040, 1.03], [0.034, 0.965], [0.021, 0.918], [0.0, 0.918]])), {"mat": "grey", "h": 0.006, "step": 0.022})
	f.panel("SeatMid", P, F.see(P.b, F.sym([[0.0, 1.05], [0.046, 1.05], [0.036, 0.975], [0.020, 0.925], [0.0, 0.925]])), {"mat": "grey", "h": 0.006, "step": 0.022})
	both(func():
		f.panel("BriefSide", P, F.see(P.f, [[0.043, 1.04], [0.082, 1.045], [0.066, 0.985], [0.037, 0.945], [0.0375, 0.968]]), {"mat": "grey", "h": 0.005, "step": 0.022})
		f.panel("SeatSide", P, F.see(P.b, [[0.049, 1.05], [0.10, 1.05], [0.082, 0.992], [0.040, 0.945], [0.040, 0.975]]), {"mat": "grey", "h": 0.005, "step": 0.022}))
	# ---- the belt: cream links with gold ones between, rising to the hips, a broad clasp behind
	var B = _belt()
	f.core("BeltBed", B, 1.148, 1.062, {"inset": 0.004, "seg": 32, "nv": 3})
	both(func():
		f.panel("BeltFront", B, F.uvs([[30, 1.118], [47, 1.132], [44, 1.072], [21, 1.052], [22, 1.075]]), {"h": 0.009, "step": 0.02})
		f.panel("BeltLinkGold", B, F.uvs([[47, 1.133], [55, 1.139], [52, 1.080], [44, 1.073]]), {"h": 0.0075, "mat": "gold", "gap": 0.0006, "fil": 0.001})
		f.panel("BeltSide", B, F.uvs([[55, 1.139], [75, 1.152], [105, 1.153], [139, 1.145], [142, 1.090], [105, 1.094], [75, 1.094], [52, 1.080]]), {"h": 0.0105, "step": 0.022})
		f.trim("BeltEdge", B, F.uvs([[20, 1.050], [44, 1.071], [52, 1.079], [75, 1.093], [105, 1.093], [142, 1.089]]), 0.006, {"h": 0.0085})
		f.panel("BeltBackGold", B, F.uvs([[139, 1.145], [146, 1.142], [150, 1.075], [142, 1.089]]), {"h": 0.0085, "mat": "gold", "gap": 0.0006, "fil": 0.001}))
	f.panel("BeltClasp", B, F.see(B.b, F.sym([[0.0, 1.142], [0.056, 1.142], [0.062, 1.092], [0.044, 1.062], [0.0, 1.062]])), {"h": 0.012, "step": 0.022})
	f.trim("BeltClaspGold", B, F.see(B.b, [[0.069, 1.098], [0.066, 1.088], [0.0455, 1.055], [-0.0455, 1.055], [-0.066, 1.088], [-0.069, 1.098]], false, 2), 0.0085, {"h": 0.0115})
	# the buckle's dark seat
	f.panel("BuckleSeat", B, F.see(B.f, F.sym([[0.0, 1.129], [0.052, 1.129], [0.060, 1.118], [0.052, 1.060], [0.030, 1.046], [0.0, 1.046]])), {"mat": "grey", "h": 0.007, "step": 0.022})
	_bull(Vector3(0, -0.108, 1.0))


## The belt's buckle: a gold bull's head - a broad brow with ridges over deep eyes, a long face, a muzzle with
## nostrils, leaf ears, horns sweeping out and up. o: its muzzle's foot on the belt's front.
func _bull(o: Vector3) -> void:
	f.mx = 1.0
	# sections up the face: [z, cx, cy, out, in, front, back, n]
	var H = F.Cyl.new([[1.121, 0, -0.112, 0.029, 0.029, 0.010, 0.012, 2.6], [1.112, 0, -0.114, 0.037, 0.037, 0.019, 0.014, 2.6],
		[1.092, 0, -0.118, 0.0405, 0.0405, 0.024, 0.016, 2.6], [1.070, 0, -0.121, 0.034, 0.034, 0.026, 0.016, 2.5],
		[1.040, 0, -0.126, 0.0225, 0.0225, 0.024, 0.02, 2.4], [1.018, 0, -0.130, 0.0215, 0.0215, 0.024, 0.02, 2.4],
		[1.002, 0, -0.131, 0.0245, 0.0245, 0.024, 0.02, 2.5], [0.992, 0, -0.130, 0.020, 0.020, 0.018, 0.016, 2.5]])
	var face := func(p: Vector3) -> float:
		var x := absf(p.x)
		if p.y > -0.112:
			return 0.0
		var d := 0.0
		d -= 0.0060 * exp(-pow((x - 0.0225) / 0.0065, 2.0) - pow((p.z - 1.0805) / 0.0062, 2.0))                 # the eyes' hollows
		d += 0.0046 * exp(-pow((x - 0.0205 + (p.z - 1.092) * 0.5) / 0.010, 2.0) - pow((p.z - 1.0925) / 0.0048, 2.0))   # the brows over them
		d += 0.0026 * exp(-pow(x / 0.0075, 2.0)) * smoothstep(1.01, 1.03, p.z) * smoothstep(1.10, 1.07, p.z)        # the nose's bone
		d -= 0.0024 * exp(-pow((x - 0.015) / 0.005, 2.0)) * exp(-pow((p.z - 1.045) / 0.016, 2.0))                  # the cheeks
		d -= 0.0052 * exp(-pow((x - 0.0115) / 0.0042, 2.0) - pow((p.z - 1.0045) / 0.0036, 2.0))                    # the nostrils
		return d
	f.core("BullHead", H, 1.121, 0.992, {"mat": "gold", "seg": 34, "nv": 25, "lift": face})
	both(func():
		f.lathe("BullEye", Vector3(0.0225, -0.1352, 1.0800), Vector3(0.35, -1, 0.05), [[0.0046, 0.0], [0.0036, 0.0016], [0.0, 0.0024]], {"mat": "visor", "seg": 10})
		f.lathe("BullNostril", Vector3(0.0112, -0.1505, 1.0045), Vector3(0.3, -1, 0.0), [[0.0028, 0.0], [0.0, 0.0008]], {"mat": "visor", "seg": 8})
		f.pipe("BullHorn", [Vector3(0.022, -0.114, 1.108), Vector3(0.050, -0.122, 1.102), Vector3(0.073, -0.127, 1.105), Vector3(0.0885, -0.129, 1.119), Vector3(0.0925, -0.128, 1.138), Vector3(0.087, -0.125, 1.156)],
			0.0125, 0.0028, {"mat": "gold", "seg": 10, "steps": 4, "hint": Y})
		f.pipe("BullEar", [Vector3(0.034, -0.114, 1.084), Vector3(0.046, -0.117, 1.0835), Vector3(0.058, -0.118, 1.086), Vector3(0.067, -0.116, 1.090)], 0.0068, 0.0018,
			{"mat": "gold", "seg": 8, "steps": 3, "flat": 0.55, "hint": Vector3(0, 1, 0.2)}))


func _waist_parts() -> void:
	k.bone("spine")
	f.mx = 1.0
	var W = _waist()
	f.core("Waist", W, 1.32, 1.07, {"inset": 0.004, "seg": 28, "nv": 7})
	# the belly's lower shield, a gold edge each side
	both(func():
		f.panel("BellyLow", W, F.see(W.f, _tf([[845, 744], [905, 734], [962, 706], [968, 740], [952, 822], [925, 836], [903, 880], [845, 880]])), {"h": 0.015, "step": 0.018, "sink": 0.012})
		f.trim("BellyGold", W, F.see(W.f, _tf([[980, 712], [978, 745], [961, 826], [932, 843], [910, 884]]), false, 2), 0.0075, {"h": 0.0125})
		f.panel("BellyClip", W, F.see(W.f, _tf([[985, 690], [1003, 684], [1000, 712], [975, 728], [966, 712]])), {"h": 0.012, "mat": "gold", "gap": 0.0, "fil": 0.001})
		# the flank's dark muscle: long plates sweeping down from the ribs to the belt
		f.panel("AbLow", W, F.see(W.f, _tf([[845, 890], [908, 890], [918, 965], [845, 965]])), {"mat": "grey", "h": 0.006})
		for q in [[[28, 1.262], [40, 1.285], [47, 1.27], [44, 1.215], [31, 1.185], [27, 1.205]],
				[[42, 1.29], [58, 1.30], [64, 1.285], [60, 1.235], [49, 1.215], [46, 1.24]],
				[[30, 1.182], [45, 1.212], [50, 1.19], [45, 1.13], [34, 1.10], [26, 1.12]],
				[[51, 1.212], [62, 1.232], [70, 1.215], [70, 1.16], [60, 1.13], [49, 1.15]],
				[[62, 1.30], [82, 1.30], [86, 1.265], [80, 1.235], [68, 1.23], [64, 1.26]],
				[[72, 1.225], [84, 1.232], [98, 1.225], [100, 1.15], [88, 1.135], [74, 1.15]],
				[[48, 1.145], [58, 1.127], [72, 1.143], [72, 1.09], [46, 1.09]], [[76, 1.142], [88, 1.13], [103, 1.145], [104, 1.09], [76, 1.09]]]:
			f.panel("Flank", W, F.uvs(q), {"mat": "grey", "h": 0.006, "gap": 0.0018, "r": 0.003, "fil": 0.007, "step": 0.022})
		# the back's: a gold strut from the ribs to the belt, plates round the spine
		f.trim("BackStrut", W, F.see(W.b, _tb([[932, 770], [905, 790], [858, 860], [838, 970]]), false), 0.011, {"h": 0.011, "step": 0.014})
		for q in [[[106, 1.29], [126, 1.29], [124, 1.25], [110, 1.235], [104, 1.25]], [[108, 1.225], [122, 1.24], [132, 1.20], [134, 1.10], [108, 1.10]],
				[[140, 1.255], [158, 1.27], [163, 1.235], [156, 1.20], [142, 1.19]], [[143, 1.182], [156, 1.193], [163, 1.17], [163, 1.10], [147, 1.10]]]:
			f.panel("BackMuscle", W, F.uvs(q), {"mat": "grey", "h": 0.006, "gap": 0.0018, "r": 0.003, "fil": 0.006, "step": 0.022}))
	for z in [[1.285, 1.238, 14.0], [1.234, 1.176, 15.0], [1.172, 1.10, 14.0]]:
		f.panel("SpineLink", W, F.uvs([[180 - z[2] * 0.8, z[0]], [180 + z[2] * 0.8, z[0]], [180 + z[2], lerpf(z[0], z[1], 0.4)], [180 + z[2] * 0.7, z[1]], [180 - z[2] * 0.7, z[1]], [180 - z[2], lerpf(z[0], z[1], 0.4)]]),
			{"mat": "grey", "h": 0.009, "r": 0.003, "fil": 0.005, "step": 0.022})


func _chest_parts() -> void:
	k.bone("chest")
	f.mx = 1.0
	var C = _chest()
	f.core("ChestFrame", C, 1.535, 1.25, {"inset": 0.008, "seg": 32, "nv": 9})
	var ctr := Vector2(0.0, 1.628 - 483.0 * 0.0005184)   # the core's middle: x, z
	# (the plates round the core meet its ring: a slight swell toward it)
	var swell := func(p: Vector3) -> float:
		return 0.007 * exp(-pow(Vector2(p.x, p.z - ctr.y).length() / 0.095, 2.0)) if p.y < 0 else 0.0
	var o := {"h": 0.010, "step": 0.019, "lift": swell, "sink": 0.012, "gap": 0.0015}
	both(func():
		# ---- the front: three plates fan out from the core, a rib under them, the shield over the belly
		f.panel("PecUpper", C, F.see(C.f, _tf([[852, 352], [893, 312], [932, 296], [985, 236], [1052, 208], [1138, 252], [1142, 268], [1080, 318], [1076, 338], [964, 398], [925, 362], [872, 346]])), o)
		f.panel("PecMid", C, F.see(C.f, _tf([[966, 399], [1090, 342], [1112, 372], [1166, 432], [1112, 470], [1104, 482], [986, 486], [984, 440]])), o)
		f.panel("PecLow", C, F.see(C.f, _tf([[986, 489], [1104, 484], [1126, 546], [1000, 582], [958, 556], [980, 520]])), o)
		f.panel("Rib", C, F.see(C.f, _tf([[1030, 606], [1128, 552], [1160, 600], [1090, 676]])), o)
		f.panel("BellyUpper", C, F.see(C.f, _tf([[848, 668], [866, 664], [876, 616], [884, 604], [958, 572], [1024, 602], [1000, 648], [946, 690], [918, 724], [848, 740]])), o.merged({"h": 0.0115}, true))
		# the gold under the ribs, round to the back
		f.panel("RibGold", C, F.uvs([C.f(0.1, 1.312), C.f(0.128, 1.2745), C.f(0.1635, 1.314), Vector2(80, 1.330), Vector2(98, 1.318), Vector2(98, 1.262), Vector2(76, 1.252), C.f(0.1435, 1.2515)]), {"h": 0.008, "mat": "gold", "step": 0.02, "gap": 0.0008})
		f.panel("ArmpitClip", C, F.see(C.f, _tf([[1086, 328], [1112, 318], [1118, 345], [1106, 368], [1092, 345]])), {"h": 0.007, "mat": "gold", "gap": 0.0, "fil": 0.001})
		# ---- the side under the arm: dark plates
		for q in [[[64, 1.44], [84, 1.45], [90, 1.40], [80, 1.385], [66, 1.40]], [[66, 1.394], [79, 1.38], [96, 1.392], [97, 1.35], [80, 1.336], [70, 1.35]], [[94, 1.45], [112, 1.44], [112, 1.40], [100, 1.396], [93, 1.405]]]:
			f.panel("SideMuscle", C, F.uvs(q), {"mat": "grey", "h": 0.004, "r": 0.003, "fil": 0.006, "step": 0.024})
		# ---- the strap over the shoulder: cream with a red band
		f.panel("Strap", C, F.uvs([[50, 1.552], [70, 1.560], [104, 1.562], [104, 1.532], [70, 1.524], [48, 1.522]]), {"h": 0.008, "step": 0.02})
		f.panel("StrapRed", C, F.uvs([[108, 1.562], [122, 1.560], [122, 1.532], [108, 1.532]]), {"h": 0.0076, "mat": "red", "step": 0.02})
		f.panel("StrapBack", C, F.see(C.b, _tb([[960, 162], [1034, 196], [1018, 262], [925, 208]])), {"h": 0.010, "step": 0.02})
		f.trim("StrapGold", C, F.see(C.b, _tb([[926, 218], [1016, 272]]), false), 0.010, {"h": 0.011})
		# ---- the back: a broad yoke either side of the spine, the shield under it, the ribs' plates, gold at the waist
		f.panel("BackYoke", C, F.see(C.b, _tb([[727, 396], [792, 392], [872, 262], [922, 252], [1008, 306], [927, 368], [848, 500], [727, 500]])), {"h": 0.013, "step": 0.022, "sink": 0.014})
		f.panel("BackBlade", C, F.see(C.b, _tb([[1009, 312], [1046, 456], [1040, 478], [938, 606], [850, 502], [930, 370]])), {"h": 0.013, "step": 0.022, "sink": 0.014})
		f.panel("BackShieldSide", C, F.see(C.b, _tb([[828, 540], [846, 542], [915, 622], [857, 706], [796, 640]])), {"h": 0.009, "step": 0.022})
		f.panel("BackRib", C, F.see(C.b, _tb([[1046, 492], [1060, 574], [992, 704], [948, 620]])), {"h": 0.009, "step": 0.022})
		f.panel("BackGold", C, F.see(C.b, _tb([[916, 640], [970, 704], [925, 768], [866, 706]])), {"h": 0.007, "mat": "gold", "step": 0.02, "gap": 0.0008})
		f.trim("BackShieldGold", C, F.see(C.b, _tb([[727, 646], [793, 646], [856, 712]]), false, 2), 0.007, {"h": 0.0085}))
	f.panel("BackShield", C, F.see(C.b, F.sym(_tb([[727, 540], [826, 540], [793, 638], [727, 638]]))), {"h": 0.009, "step": 0.022})
	both(func():      # (the shoulder's socket: the dark drum the arm turns in)
		f.lathe("ShoulderSocket", Vector3(0.128, 0.0, 1.475), Vector3(1, 0, 0.1), [[0.062, 0.0], [0.060, 0.030], [0.052, 0.040], [0.045, 0.047], [0.0, 0.047]], {"mat": "joint", "seg": 24}))
	_core_light(C, ctr)
	_collar(C)


## The core on the chest: a gold ring in four parts, a dark well, the bright ring floating in cyan glass.
func _core_light(C, ctr: Vector2) -> void:
	f.mx = 1.0
	var y: float = C.at(C.f(0.0, ctr.y)).y
	var c := Vector3(0, y + 0.008, ctr.y)
	var ax := Vector3(0, -1, 0)
	f.lathe("CoreBed", c, ax, [[0.074, 0.0], [0.074, 0.016], [0.066, 0.019], [0.05, 0.019]], {"mat": "joint", "seg": 40})
	for i in 4:      # (the ring's four bars, a seam between: top, sides, bottom)
		var bm: Array = []
		for j in 11:
			var a := deg_to_rad(90.0 * i + 1.0 + 8.8 * j)
			var d := X * cos(a) + Z * sin(a)
			var ring: Array = []
			for q in [[0.0705, 0.010], [0.0705, 0.023], [0.0675, 0.0275], [0.060, 0.0295], [0.0545, 0.0275], [0.052, 0.022], [0.052, 0.010]]:
				ring.append(c + d * float(q[0]) + ax * float(q[1]))
			bm.append(ring)
		f._skin("CoreRing", bm, "gold", false, true, 32.0)
	f.lathe("CoreWell", c, ax, [[0.0525, 0.022], [0.049, 0.017], [0.0465, 0.0135], [0.0, 0.0135]], {"mat": "visor", "seg": 40})
	f.lathe("CoreGlass", c, ax, [[0.0465, 0.0138], [0.0445, 0.0165], [0.0375, 0.0175]], {"mat": "glow_d", "seg": 40})
	f.lathe("CoreLight", c, ax, F.hoop(0.0335, 0.0036, 0.0036, 0.0178, 6), {"mat": "glow_c", "seg": 40, "loop": true, "split": 0.0})
	f.lathe("CoreInner", c, ax, [[0.0292, 0.0172], [0.022, 0.0165], [0.0, 0.0155]], {"mat": "glow_d", "seg": 36})
	f.lathe("CoreEye", c, ax, [[0.0165, 0.016], [0.0155, 0.0185], [0.0, 0.0195]], {"mat": "visor", "seg": 28})


## The collar: a tall split band standing off the neck, the gold yoke closing it in front, its tail down the spine.
func _collar(C) -> void:
	var L = F.Cyl.new([[1.615, 0, 0.016, 0.094, 0.094, 0.072, 0.098, 2.2], [1.57, 0, 0.012, 0.106, 0.106, 0.082, 0.108, 2.2], [1.52, 0, 0.006, 0.122, 0.122, 0.092, 0.124, 2.3],
		[1.46, 0, 0.0, 0.14, 0.14, 0.114, 0.138, 2.4]])
	f.mx = 1.0
	both(func():
		f.panel("Collar", L, F.uvs([[37, 1.532], [50, 1.565], [74, 1.594], [100, 1.603], [103, 1.558], [78, 1.546], [56, 1.520], [42, 1.497], [34, 1.505]]), {"h": 0.006, "sink": 0.005, "under": true, "step": 0.018, "gap": 0.0008})
		f.panel("CollarBack", L, F.uvs([[100, 1.603], [128, 1.607], [150, 1.601], [172, 1.574], [172, 1.520], [160, 1.492], [140, 1.535], [122, 1.555], [103, 1.558]]), {"h": 0.006, "sink": 0.005, "under": true, "step": 0.018, "gap": 0.0008})
		# the gold yoke, from the collar's end in to the clasp
		f.panel("Yoke", C, F.see(C.f, _tf([[982, 200], [992, 228], [962, 252], [936, 290], [905, 312], [884, 308], [893, 258], [935, 238]])), {"h": 0.0165, "mat": "gold", "step": 0.018, "sink": 0.014, "gap": 0.0008, "fil": 0.002}))
	f.panel("YokeClasp", C, F.see(C.f, F.sym(_tf([[845, 246], [890, 246], [882, 316], [845, 316]]))), {"h": 0.020, "mat": "gold", "step": 0.018, "sink": 0.016, "gap": 0.0008, "fil": 0.002, "r": 0.003})
	f.panel("YokeStem", C, F.see(C.f, F.sym(_tf([[845, 318], [868, 318], [872, 350], [845, 350]]))), {"h": 0.013, "mat": "gold", "step": 0.018, "gap": 0.0, "fil": 0.001})
	f.panel("CollarTail", C, F.see(C.b, F.sym(_tb([[727, 268], [766, 266], [792, 298], [774, 336], [727, 336]]))), {"h": 0.017, "step": 0.02, "sink": 0.014})
	f.trim("CollarTailGold", C, F.see(C.b, _tb([[806, 302], [782, 347], [672, 347], [648, 302]]), false, 2), 0.0085, {"h": 0.015})
	f.panel("CollarPin", C, F.see(C.b, F.sym(_tb([[727, 182], [752, 182], [752, 258], [727, 258]]))), {"h": 0.018, "mat": "gold", "step": 0.02, "sink": 0.016, "gap": 0.0})


# ---------------------------------------------------------------- the legs

func legs(sx: float, sf: String) -> void:
	f.mx = sx
	_thigh_parts(sf)
	_shin_parts(sf)
	_foot_parts(sf)
	f.mx = 1.0


func _thigh_parts(sf: String) -> void:
	k.bone("thigh" + sf)
	var T = _thigh()
	var hx: float = k.HIP_X
	f.core("ThighFrame", T, 1.04, 0.57, {"inset": 0.008, "seg": 22, "nv": 10})
	# the great plates: outer and inner halves meeting down the front, arched over the knee; two more behind
	var o := {"h": 0.008, "step": 0.024, "sink": 0.010}
	f.panel("ThighOuter", T, F.uvs([[0, 0.918], [40, 0.95], [112, 0.95], [124, 0.80], [112, 0.705], [92, 0.655], [68, 0.645], [46, 0.70], [24, 0.748], [2, 0.765]]), o)
	f.panel("ThighInner", T, F.uvs([[0, 0.918], [-24, 0.868], [-52, 0.795], [-78, 0.772], [-104, 0.768], [-98, 0.69], [-78, 0.638], [-60, 0.632], [-42, 0.69], [-22, 0.745], [2, 0.765]]), o)
	f.panel("ThighBackOuter", T, F.uvs([[115, 0.93], [172, 0.90], [176, 0.76], [160, 0.695], [138, 0.672], [115, 0.70], [127, 0.80]]), o)
	f.panel("ThighBackInner", T, F.uvs([[179, 0.885], [212, 0.845], [250, 0.80], [252, 0.765], [259, 0.695], [236, 0.672], [204, 0.695], [179, 0.76]]), o)
	# the frame seen inside the thigh and over the knee: dark plates
	for q in [[[-6, 0.955], [-30, 0.945], [-50, 0.90], [-54, 0.815], [-28, 0.878], [-6, 0.92]], [[-56, 0.90], [-84, 0.90], [-86, 0.785], [-58, 0.80]], [[-90, 0.89], [-116, 0.88], [-112, 0.81], [-90, 0.785]],
			[[-20, 0.738], [20, 0.738], [30, 0.69], [22, 0.655], [-22, 0.655], [-30, 0.69]], [[-24, 0.648], [24, 0.648], [26, 0.60], [-26, 0.60]],
			[[34, 0.68], [58, 0.635], [92, 0.642], [92, 0.59], [32, 0.60]], [[-36, 0.68], [-58, 0.622], [-92, 0.628], [-92, 0.59], [-34, 0.60]],
			[[150, 0.665], [210, 0.665], [212, 0.60], [148, 0.60]]]:
		f.panel("ThighMuscle", T, F.uvs(q), {"mat": "grey", "h": 0.001, "r": 0.003, "fil": 0.006, "step": 0.026, "gap": 0.002})
	# ---- the tasset: one great pointed plate off the belt over the hip, edged in gold
	var Q = F.Cyl.new([[1.088, hx, 0.0, 0.052, 0.05, 0.092, 0.092, 2.7], [1.055, hx, 0.0, 0.074, 0.06, 0.099, 0.101, 2.7], [1.02, hx + 0.001, 0.0, 0.092, 0.07, 0.105, 0.107, 2.7],
		[0.97, hx + 0.003, 0.0, 0.107, 0.085, 0.108, 0.111, 2.6], [0.87, hx + 0.001, 0.0, 0.108, 0.095, 0.111, 0.110, 2.5]])
	# (a fold down its middle, from the belt to its point: two broad facets)
	var fold := func(p: Vector3) -> float: return 0.0085 * maxf(0.0, 1.0 - absf(p.y - 0.008) / 0.075) * smoothstep(1.085, 1.03, p.z) if p.x > hx else 0.0
	var edge := [[-13, 1.044], [-9, 0.990], [22, 0.935], [58, 0.893], [92, 0.872], [122, 0.890], [156, 0.935], [186, 0.985], [190, 1.066]]
	f.panel("Tasset", Q, F.uvs([[-12, 1.046], [30, 1.050], [62, 1.064], [92, 1.078], [120, 1.080], [150, 1.078], [189, 1.070]] + _rev(edge.slice(0, 9))), {"h": 0.004, "lift": fold, "step": 0.024, "sink": 0.006, "under": true, "gap": 0.003})
	f.trim("TassetGold", Q, F.uvs(edge), 0.0105, {"h": 0.0065, "lift": fold, "sink": 0.008, "step": 0.02})
	f.trim("TassetSeam", Q, F.uvs([[8, 1.044], [12, 0.990], [36, 0.946]]), 0.0016, {"h": 0.0046, "lift": fold, "mat": "joint", "r": 0.0004, "sink": 0.0})
	f.trim("TassetSeam", Q, F.uvs([[164, 1.064], [160, 0.995], [140, 0.955]]), 0.0016, {"h": 0.0046, "lift": fold, "mat": "joint", "r": 0.0004, "sink": 0.0})
	# the hip joint
	f.lathe("Hip", Vector3(hx, 0, k.HIP_Z), X, [[0.0, -0.05], [0.05, -0.05], [0.064, -0.02], [0.064, 0.03], [0.05, 0.066], [0.0, 0.068]], {"mat": "joint", "seg": 20})


static func _rev(a: Array) -> Array:
	var out := a.duplicate()
	out.reverse()
	return out


func _shin_parts(sf: String) -> void:
	k.bone("shin" + sf)
	var hx: float = k.HIP_X
	var S = _shin()
	f.core("ShinFrame", S, 0.505, 0.135, {"inset": 0.008, "seg": 22, "nv": 8})
	# ---- the knee: a drum across it, the cap over it in two facets, a cyan light in a gold ring each side
	var kc := Vector3(hx, 0, KNEE_Z)
	f.lathe("KneeDrum", kc, X, [[0.0, -0.047], [0.040, -0.047], [0.044, -0.043], [0.044, -0.026], [0.040, -0.022], [0.040, 0.022], [0.044, 0.026], [0.044, 0.043], [0.040, 0.047], [0.0, 0.047]], {"mat": "grey", "seg": 28})
	for s2 in [1.0, -1.0]:
		var c: Vector3 = kc + X * 0.046 * s2
		var a: Vector3 = X * s2
		f.lathe("KneeRing", c, a, [[0.037, 0.0], [0.0385, 0.004], [0.0375, 0.0105], [0.034, 0.0135], [0.0285, 0.0135], [0.0265, 0.009]], {"mat": "gold", "seg": 32, "split": 45.0})
		f.lathe("KneeWell", c, a, [[0.0275, 0.0105], [0.025, 0.007], [0.0, 0.007]], {"mat": "visor", "seg": 28})
		f.lathe("KneeLight", c, a, F.hoop(0.0205, 0.0024, 0.0024, 0.0085, 6), {"mat": "glow_c", "seg": 28, "loop": true, "split": 0.0})
		f.lathe("KneeHub", c, a, [[0.0145, 0.0065], [0.0135, 0.0105], [0.0, 0.011]], {"mat": "joint", "seg": 24})
	var K = F.Cyl.new([[0.650, hx, 0.0, 0.034, 0.034, 0.062, 0.03, 2.9], [0.60, hx, 0.0, 0.048, 0.048, 0.077, 0.03, 2.9], [0.545, hx, 0.0, 0.053, 0.053, 0.090, 0.03, 2.9],
		[0.495, hx, 0.0, 0.047, 0.047, 0.081, 0.03, 2.9], [0.435, hx, 0.0, 0.034, 0.034, 0.066, 0.03, 2.9]])
	var o := {"h": 0.004, "step": 0.02, "sink": 0.016, "r": 0.003, "under": true}
	f.panel("KneeCap", K, F.see(K.f, _about(hx, F.sym([[0.0, 0.642], [0.028, 0.642], [0.0525, 0.585], [0.0525, 0.548], [0.0, 0.548]]))), o)
	f.panel("KneeCapLow", K, F.see(K.f, _about(hx, F.sym([[0.0, 0.546], [0.0525, 0.546], [0.0525, 0.528], [0.026, 0.444], [0.0, 0.444]]))), o)
	# ---- the greave: two plates meeting down the shin, forked round the knee, gold down their back edge
	var g := {"h": 0.008, "step": 0.022, "sink": 0.011}
	for s2 in [1.0, -1.0]:
		f.panel("Greave", S, F.uvs([[0, 0.402], [18 * s2, 0.408], [32 * s2, 0.452], [42 * s2, 0.476], [52 * s2, 0.470], [60 * s2, 0.41], [66 * s2, 0.372], [92 * s2, 0.322], [97 * s2, 0.232], [0, 0.232]]), g)
		f.trim("GreaveGold", S, F.uvs([[100 * s2, 0.322], [102 * s2, 0.28], [102 * s2, 0.225]]), 0.005, {"h": 0.0065})
		# the calf's pods: great faceted shields either side
		var P = S.grown(0.008)
		var ridge := func(p: Vector3) -> float: return 0.006 * maxf(0.0, 1.0 - absf(p.z - 0.408 - absf(p.y - 0.02) * 0.45) / 0.05)
		f.panel("CalfPod", P, F.uvs([[56 * s2, 0.470], [72 * s2, 0.500], [104 * s2, 0.505], [138 * s2, 0.470], [150 * s2, 0.415], [128 * s2, 0.365], [104 * s2, 0.325], [84 * s2, 0.345], [66 * s2, 0.385], [58 * s2, 0.42]]), {"h": 0.006, "step": 0.017, "sink": 0.014, "lift": ridge, "r": 0.003})
	var stud: Vector3 = S.grown(0.0).at(Vector2(100, 0.452))
	f.lathe("PodStud", stud + X * 0.010, X, [[0.0085, 0.0], [0.0085, 0.0085], [0.006, 0.0105], [0.0, 0.011]], {"mat": "gold", "seg": 12})
	# the calf behind: the dark tendon, its plates
	for q in [[[156, 0.47], [204, 0.47], [208, 0.40], [196, 0.352], [164, 0.352], [152, 0.40]], [[166, 0.346], [194, 0.346], [192, 0.24], [168, 0.24]],
			[[112, 0.31], [160, 0.345], [162, 0.24], [112, 0.24]], [[-112, 0.31], [-160, 0.345], [-162, 0.24], [-112, 0.24]]]:
		f.panel("CalfMuscle", S, F.uvs(q), {"mat": "grey", "h": 0.002, "r": 0.003, "fil": 0.006, "gap": 0.002, "step": 0.024})
	# ---- the ankle's cuff: folded plates down to a point over the joint each side
	var U = F.Cyl.new([[0.26, hx, 0.0, 0.052, 0.050, 0.062, 0.052, 2.8], [0.20, hx, 0.0, 0.057, 0.055, 0.068, 0.057, 2.8], [0.13, hx, 0.0, 0.056, 0.054, 0.066, 0.056, 2.8]])
	var u := {"h": 0.004, "step": 0.022, "sink": 0.006, "under": true}
	for s2 in [1.0, -1.0]:
		f.panel("Cuff", U, F.uvs([[0, 0.250], [22 * s2, 0.250], [48 * s2, 0.236], [92 * s2, 0.208], [92 * s2, 0.146], [74 * s2, 0.146], [42 * s2, 0.196], [0, 0.200]]), u)
		f.panel("CuffBack", U, F.uvs([[92 * s2, 0.208], [128 * s2, 0.238], [160 * s2, 0.240], [168 * s2, 0.205], [128 * s2, 0.165], [106 * s2, 0.146], [92 * s2, 0.146]]), u)


static func _about(x: float, pts: Array) -> Array:
	return pts.map(func(q): return [q[0] + x, q[1]])


func _foot_parts(sf: String) -> void:
	k.bone("foot" + sf)
	var hx: float = k.HIP_X
	# the ankle: a dark drum, a gold ring each side
	var c := Vector3(hx, 0, AZ + 0.012)
	f.lathe("Ankle", c, X, [[0.0, -0.046], [0.032, -0.046], [0.036, -0.042], [0.036, 0.042], [0.032, 0.046], [0.0, 0.046]], {"mat": "grey", "seg": 24})
	for s2 in [1.0, -1.0]:
		f.lathe("AnkleRing", c + X * 0.0465 * s2, X * s2, F.hoop(0.0215, 0.0058, 0.0062, 0.005, 8), {"mat": "gold", "seg": 24, "loop": true, "split": 0.0})
		f.lathe("AnkleHub", c + X * 0.044 * s2, X * s2, [[0.0165, 0.0], [0.0155, 0.0055], [0.009, 0.007], [0.0, 0.007]], {"mat": "joint", "seg": 18})
	# the dark frame: from the ankle down and forward to the toes, the sole
	f.block("FootFrame", [[Vector3(hx, 0.055, 0.060), 0.030, 0.036], [Vector3(hx, 0.0, 0.066), 0.036, 0.046], [Vector3(hx, -0.05, 0.056), 0.044, 0.038], [Vector3(hx, -0.115, 0.036), 0.052, 0.022]], {"mat": "joint", "d": Z, "rc": 0.014})
	f.block("Sole", [[Vector3(hx, 0.080, 0.009), 0.034, 0.009], [Vector3(hx, 0.0, 0.009), 0.037, 0.009], [Vector3(hx, -0.08, 0.009), 0.054, 0.009], [Vector3(hx, -0.13, 0.009), 0.056, 0.009]], {"mat": "joint", "d": Z, "rc": 0.006})
	# the instep: a thick saddle of three facets sloping to the toes
	var slope := Vector3(0, -0.77, -0.64).normalized()
	var up: Vector3 = X.cross(slope).normalized()
	if up.z < 0:
		up = -up
	var base := Vector3(hx, -0.052, 0.126)
	for s2 in [0.0, 1.0, -1.0]:
		if s2 == 0.0:
			f.slab("Instep", base + slope * 0.040 + up * 0.002, X, slope, [[-0.026, -0.040], [0.026, -0.040], [0.034, 0.046], [-0.034, 0.046]], 0.018, {"r": 0.003})
		else:
			var sd: Vector3 = (X * 0.62 * s2 - up * 0.78).normalized()
			f.slab("InstepSide", base + slope * 0.040 + X * 0.030 * s2 + up * 0.002 + sd * 0.0215, sd, slope, [[-0.022, -0.036], [0.012, -0.028], [0.026, 0.002], [0.020, 0.040], [-0.0145, 0.046]], 0.014, {"r": 0.003})
	# the heel: a tall shell round the back, open above
	var H = F.Cyl.new([[0.132, hx, 0.040, 0.034, 0.034, 0.03, 0.036, 2.8], [0.085, hx, 0.044, 0.042, 0.042, 0.03, 0.046, 2.8], [0.045, hx, 0.046, 0.045, 0.045, 0.03, 0.050, 2.8], [0.0, hx, 0.046, 0.042, 0.042, 0.03, 0.044, 2.8]])
	for s2 in [1.0, -1.0]:
		f.panel("Heel", H, F.uvs([[180, 0.128], [152 * s2 if s2 > 0 else 208, 0.126], [100 * s2 if s2 > 0 else 260, 0.086], [76 * s2 if s2 > 0 else 284, 0.046], [82 * s2 if s2 > 0 else 278, 0.004], [180, 0.004]]), {"h": 0.004, "step": 0.022, "sink": 0.012, "under": true, "r": 0.003})
	f.block("HeelFrame", [[Vector3(hx, 0.050, 0.110), 0.026, 0.028], [Vector3(hx, 0.052, 0.012), 0.036, 0.034]], {"mat": "joint", "rc": 0.01})
	# the side guards of the forefoot, low between the heel and the toes
	for s2 in [1.0, -1.0]:
		f.slab("FootGuard", Vector3(hx + (0.0565 if s2 > 0 else -0.0535), -0.072, 0.0), Vector3(0.10 * s2, -1, 0).normalized(), Z,
			[[-0.044, 0.004], [-0.052, 0.018], [-0.036, 0.040], [-0.018, 0.054], [0.012, 0.060], [0.034, 0.044], [0.038, 0.004]], 0.016, {"r": 0.003})
	# ---- four toes, each a knuckle, a long arched plate and a blunt tip
	for q in [[-0.0435, -0.112, 0.92, 7.0, 0.0125], [-0.0145, -0.120, 1.06, 2.0, 0.0135], [0.0155, -0.118, 1.0, -3.0, 0.0135], [0.0445, -0.108, 0.86, -8.0, 0.0125]]:
		var a := deg_to_rad(float(q[3]))
		var fw := Vector3(-sin(a), -cos(a), 0)
		var sd := Vector3(cos(a), -sin(a), 0)
		var p0 := Vector3(hx + float(q[0]), float(q[1]), 0)
		var s: float = q[2]
		var w: float = q[4]
		f.block("ToeKnuckle", [[p0 - fw * 0.014 + Z * 0.030, w * 0.72, 0.017], [p0 + fw * 0.012 + Z * 0.028, w * 0.72, 0.018]], {"mat": "grey", "x": sd, "d": Z, "rc": 0.006})
		f.block("ToePlate", [[p0 + fw * 0.002 * s + Z * 0.030, w * 0.94, 0.0245], [p0 + fw * 0.026 * s + Z * 0.0305, w, 0.0265], [p0 + fw * 0.054 * s + Z * 0.0245, w, 0.0215]], {"x": sd, "d": Z, "rc": 0.005, "e": 0.003})
		f.block("ToeTip", [[p0 + fw * 0.0555 * s + Z * 0.0238, w * 0.99, 0.0208], [p0 + fw * 0.082 * s + Z * 0.0165, w * 0.94, 0.0140], [p0 + fw * 0.100 * s + Z * 0.0105, w * 0.80, 0.0085]], {"x": sd, "d": Z, "rc": 0.005, "e": 0.003})


# ---------------------------------------------------------------- the arms

func arms(sx: float, sf: String) -> void:
	f.mx = sx
	_pauldron(sf)
	_upper_parts(sf)
	_fore_parts(sf)
	_hand_parts(sf)
	f.mx = 1.0


func _cap():
	return F.Ell.new(Vector3(0.196, 0.0, 1.372), [0.132, 0.098, 0.098, 0.172, 0.19], 2.25, Vector3(1, 0, 0.62))


## The cap's outline as points on it: over the top, down the front edge, along the foot, up behind.
func _cap_ring(P) -> PackedVector2Array:
	var side := [[0.0, 1.545, 0.188], [-0.046, 1.528, 0.186], [-0.080, 1.480, 0.186], [-0.0925, 1.425, 0.190], [-0.086, 1.388, 0.212], [-0.058, 1.352, 0.27], [-0.026, 1.334, 0.33],
		[0.026, 1.334, 0.33], [0.058, 1.352, 0.27], [0.086, 1.388, 0.212], [0.0925, 1.425, 0.190], [0.080, 1.480, 0.186], [0.046, 1.528, 0.186]]
	var ring := PackedVector2Array()
	for q in side:
		ring.append(P.p(Vector3(q[2], q[0], q[1])))
	return ring


## The shoulder cap: a round shell off the shoulder, cut to a point over the arm, a gold edge all round it, its spiral.
func _pauldron(sf: String) -> void:
	k.bone("pauldron" + sf)
	var P = _cap()
	var ring := _cap_ring(P)
	f.panel("Pauldron", P, ring, {"h": 0.002, "step": 0.019, "sink": 0.007, "under": true, "gap": 0.0055, "fil": 0.008})
	f.trim("PauldronGold", P, ring, 0.0125, {"h": 0.0052, "sink": 0.009, "closed": true, "step": 0.016, "r": 0.003})
	var c: Vector2 = P.p(Vector3(0.32, -0.010, 1.450))
	f.paint("PauldronSpiral", P, F.spiral(P, c, 0.002, 0.070, 1.95, 160.0, -1.0, 60), func(t): return lerpf(0.008, 0.024, minf(1.0, t * 1.8)) * lerpf(0.2, 1.0, smoothstep(1.0, 0.86, t)), {"h": 0.0031, "across": 4})


func _upper_parts(sf: String) -> void:
	k.bone("upper" + sf)
	var x: float = k.SHOULDER.x
	var ez: float = k.SHOULDER.z - k.UPPER
	var U = _upper()
	f.ball("Shoulder", F.Ell.new(Vector3(x, 0, k.SHOULDER.z), [0.040, 0.038, 0.038, 0.030, 0.050], 2.0, X), {"mat": "joint", "seg": 20, "nv": 10})
	f.lathe("ShoulderPin", Vector3(x - 0.05, 0, k.SHOULDER.z), X, [[0.034, -0.014], [0.036, -0.010], [0.036, 0.004], [0.030, 0.01], [0.0, 0.01]], {"mat": "grey", "seg": 22})
	f.core("UpperFrame", U, 1.465, 1.235, {"inset": 0.010, "seg": 20, "nv": 6})
	for z in [1.425, 1.405]:
		f.core("UpperRib", U.grown(-0.004), z + 0.007, z - 0.007, {"seg": 20, "nv": 2, "mat": "grey"})
	# three long plates: the front's, a narrow gold-edged one outside, the back's - arched over the elbow
	var o := {"h": 0.008, "step": 0.02, "sink": 0.010}
	f.panel("UpperFront", U, F.uvs([[-62, 1.372], [-20, 1.388], [30, 1.388], [66, 1.366], [72, 1.300], [58, 1.236], [38, 1.262], [-8, 1.268], [-36, 1.232], [-58, 1.236], [-74, 1.300]]), o)
	f.panel("UpperOuter", U, F.uvs([[76, 1.374], [112, 1.374], [112, 1.300], [104, 1.274], [86, 1.274], [78, 1.300]]), o.merged({"h": 0.005}, true))
	f.trim("UpperGold", U, F.uvs([[73, 1.366], [76.5, 1.300], [64, 1.238]]), 0.004, {"h": 0.008})
	f.panel("UpperBack", U, F.uvs([[116, 1.372], [160, 1.388], [210, 1.388], [250, 1.372], [262, 1.300], [244, 1.250], [212, 1.272], [160, 1.272], [130, 1.244], [118, 1.292]]), o)
	# the elbow: a drum between two cheeks (its fore half on the forearm)
	f.block("ElbowFork", [[Vector3(x, 0, ez + 0.062), 0.026, 0.028], [Vector3(x, 0, ez + 0.010), 0.021, 0.029]], {"mat": "grey", "rc": 0.008})
	f.lathe("Elbow", Vector3(x, 0, ez), X, [[0.0, -0.036], [0.026, -0.036], [0.031, -0.031], [0.031, 0.031], [0.026, 0.036], [0.0, 0.036]], {"mat": "grey", "seg": 24})


func _fore_parts(sf: String) -> void:
	k.bone("fore" + sf)
	var x: float = k.SHOULDER.x
	var ez: float = k.SHOULDER.z - k.UPPER
	var wz: float = ez - k.FORE
	var S = _fore()
	f.core("ForeFrame", S, 1.185, 0.93, {"inset": 0.009, "seg": 20, "nv": 8})
	f.lathe("ElbowCap", Vector3(x, 0, ez), X, [[0.0, -0.0405], [0.017, -0.0405], [0.019, -0.0375], [0.019, 0.0375], [0.017, 0.0405], [0.0, 0.0405]], {"mat": "gold", "seg": 20})
	# the gauntlet: a long outer shell rising to a point behind the elbow, a hexagon in front, an inner shell, the
	# slot of dark frame between them edged in gold
	var o := {"h": 0.008, "step": 0.02, "sink": 0.012}
	f.panel("ForeOuter", S, F.uvs([[40, 1.150], [58, 1.182], [80, 1.216], [104, 1.218], [128, 1.186], [146, 1.150], [146, 1.09], [138, 1.02], [136, 0.968], [42, 0.968], [34, 1.02], [32, 1.062], [44, 1.098]]), o)
	f.panel("ForeFront", S, F.uvs([[38, 1.148], [41, 1.098], [29, 1.062], [6, 1.044], [-14, 1.066], [-30, 1.092], [-34, 1.142], [-6, 1.150], [20, 1.162]]), o.merged({"h": 0.0065}, true))
	f.panel("ForeInner", S, F.uvs([[-38, 1.146], [-34, 1.090], [-48, 1.052], [-70, 1.034], [-124, 1.06], [-150, 1.10], [-150, 1.158], [-110, 1.190], [-70, 1.184]]), o)
	f.panel("ForeLow", S, F.uvs([[-22, 1.052], [-46, 1.040], [-70, 1.022], [-112, 1.030], [-112, 0.968], [-30, 0.968]]), o.merged({"h": 0.005}, true))
	f.panel("ForeBack", S, F.uvs([[150, 1.146], [206, 1.150], [206, 1.10], [232, 1.052], [240, 0.968], [142, 0.968], [143, 1.02]]), o.merged({"h": 0.0055}, true))
	f.trim("ForeGold", S, F.uvs([[27, 1.050], [27, 1.018], [35, 0.966]]), 0.0045, {"h": 0.005})
	f.trim("ForeSeamGold", S, F.uvs([[-36, 1.146], [-32, 1.090]]), 0.0045, {"h": 0.0095})
	# the gold studs: one in the seam before, one with a red mark outside
	f.lathe("ForeStud", S.at(Vector2(40, 1.112)) - F.nrm(S, Vector2(40, 1.112)) * 0.002, F.nrm(S, Vector2(40, 1.112)), [[0.0105, 0.0], [0.0105, 0.010], [0.008, 0.013], [0.0, 0.014]], {"mat": "gold", "seg": 16})
	var uv := Vector2(92, 1.146)
	f.paint("ForeMark", S, F.uvs([[92, 1.166], [92, 1.160], [92, 1.154]]), func(t): return lerpf(0.007, 0.012, t), {"h": 0.0088})
	f.lathe("ForeStudOut", S.at(uv) - F.nrm(S, uv) * 0.002, F.nrm(S, uv), [[0.0135, 0.0], [0.0135, 0.0105], [0.0115, 0.0125], [0.0095, 0.0115], [0.0085, 0.0095], [0.0, 0.012]], {"mat": "gold", "seg": 20})
	# the wrist's cuff in two halves
	var C = F.Cyl.new([[0.972, x, 0, 0.042, 0.040, 0.044, 0.042, 2.8], [0.93, x, 0, 0.044, 0.042, 0.047, 0.045, 2.8]])
	for s2 in [1.0, -1.0]:
		f.panel("WristCuff", C, F.uvs([[1 * s2, 0.965], [60 * s2, 0.968], [120 * s2, 0.968], [179 * s2, 0.965], [179 * s2, 0.936], [120 * s2, 0.933], [60 * s2, 0.930], [1 * s2, 0.936]]), {"h": 0.005, "step": 0.022, "sink": 0.008, "under": true, "gap": 0.0008})
	f.lathe("WristPin", Vector3(x, 0, wz + 0.012), Z, [[0.0, -0.024], [0.026, -0.024], [0.029, -0.018], [0.026, -0.012], [0.029, -0.006], [0.026, 0.0], [0.029, 0.006], [0.026, 0.012], [0.0, 0.012]], {"mat": "joint", "seg": 18})


## The hand: a dark palm under three cream plates on its back with gold between, a block at the wrist, four fingers of
## three bones with dark knuckles - a little curled - and a thumb.
func _hand_parts(sf: String) -> void:
	k.bone("hand" + sf)
	var x: float = k.SHOULDER.x
	var wz: float = k.SHOULDER.z - k.UPPER - k.FORE
	f.block("Palm", [[Vector3(x - 0.002, 0.0, wz - 0.006), 0.014, 0.024], [Vector3(x - 0.004, -0.003, wz - 0.030), 0.0155, 0.037], [Vector3(x - 0.004, -0.004, wz - 0.074), 0.0135, 0.041]], {"mat": "joint", "rc": 0.009})
	f.block("PalmPad", [[Vector3(x - 0.019, -0.012, wz - 0.028), 0.004, 0.020], [Vector3(x - 0.019, -0.006, wz - 0.068), 0.004, 0.030]], {"mat": "grey", "rc": 0.004})
	f.block("WristBlock", [[Vector3(x + 0.022, 0.0, wz + 0.010), 0.012, 0.020], [Vector3(x + 0.023, 0.0, wz - 0.006), 0.014, 0.024], [Vector3(x + 0.019, 0.0, wz - 0.022), 0.010, 0.017]], {"rc": 0.005})
	var bx := x + 0.0145
	f.block("HandBack", [[Vector3(bx, -0.002, wz - 0.027), 0.008, 0.0125], [Vector3(bx + 0.002, -0.002, wz - 0.046), 0.0085, 0.0155], [Vector3(bx - 0.001, -0.002, wz - 0.080), 0.0075, 0.0135]], {"rc": 0.004})
	f.block("HandBackFront", [[Vector3(bx - 0.002, -0.022, wz - 0.020), 0.0085, 0.0075], [Vector3(bx - 0.001, -0.031, wz - 0.044), 0.0085, 0.0125], [Vector3(bx - 0.002, -0.0315, wz - 0.080), 0.0075, 0.0125]], {"rc": 0.004})
	f.block("HandBackRear", [[Vector3(bx - 0.002, 0.018, wz - 0.022), 0.0085, 0.0065], [Vector3(bx - 0.001, 0.0255, wz - 0.044), 0.0080, 0.0105], [Vector3(bx - 0.003, 0.0255, wz - 0.078), 0.0070, 0.0115]], {"rc": 0.004})
	for y in [-0.0178, 0.0142]:
		f.block("HandGold", [[Vector3(bx, y, wz - 0.028), 0.0055, 0.0022], [Vector3(bx + 0.001, y, wz - 0.062), 0.0055, 0.0022]], {"mat": "gold", "rc": 0.001, "e": 0.001})
	# the thumb: out from the front of the palm, across it
	var t0 := Vector3(x - 0.010, -0.036, wz - 0.022)
	var d1 := Vector3(-0.22, -0.52, -0.82).normalized()
	var d2 := Vector3(-0.34, -0.18, -0.92).normalized()
	var t1 := t0 + d1 * 0.036
	var t2 := t1 + d2 * 0.034
	k.bone("thumb" + sf)
	f.block("ThumbBase", [[t0 - d1 * 0.008, 0.011, 0.012], [t0 + d1 * 0.028, 0.0095, 0.0105]], {"rc": 0.004})
	_knuckle(t1, 0.0085)
	k.bone("thumb2" + sf)
	f.block("ThumbBone", [[t1 + d2 * 0.007, 0.0088, 0.0095], [t2 - d2 * 0.006, 0.0080, 0.0088]], {"rc": 0.0035})
	_knuckle(t2, 0.0074)
	var d3 := Vector3(-0.42, 0.0, -0.9).normalized()
	f.block("ThumbTip", [[t2 + d3 * 0.006, 0.0078, 0.0086], [t2 + d3 * 0.018, 0.0074, 0.0082], [t2 + d3 * 0.028, 0.0050, 0.0060]], {"rc": 0.0038})
	# ---- the fingers
	k.bone("fingers" + sf)
	# (their joints in line across the hand - "fingers", "fingers2", "fingers3", a bone for each row of them, so they
	# close round a grip together; the tips' lengths tell them apart)
	for q in [[-0.0335, 0.92, 0.0092], [-0.0110, 1.15, 0.0094], [0.0112, 1.02, 0.0092], [0.0325, 0.62, 0.0084]]:
		var p := Vector3(x - 0.001, q[0], wz - 0.090)
		var s: float = q[1]
		var w: float = q[2]
		k.bone("fingers" + sf)
		_knuckle(p, w * 1.06)
		var a := 6.0
		for b in [[0.043, 1.0], [0.033, 0.94], [0.027, 0.88]]:
			var d := Vector3(-sin(deg_to_rad(a)), 0, -cos(deg_to_rad(a)))
			var dx := Vector3(cos(deg_to_rad(a)), 0, -sin(deg_to_rad(a)))
			var ln: float = float(b[0]) * (s if float(b[1]) < 0.9 else 1.0)
			var ww: float = w * float(b[1])
			var e := p + d * ln
			if float(b[1]) > 0.9:
				f.block("Finger", [[p + d * 0.0068, ww * 0.95, ww], [p + d * ln * 0.5, ww * 0.98, ww], [e - d * 0.0062, ww * 0.86, ww * 0.94]], {"x": dx, "rc": 0.0034, "e": 0.0018})
				k.bone(("fingers2" if float(b[1]) == 1.0 else "fingers3") + sf)
				_knuckle(e, ww * 0.92)
			else:
				f.block("FingerTip", [[p + d * 0.0060, ww * 0.92, ww * 0.98], [p + d * ln * 0.65, ww * 0.84, ww * 0.92], [e, ww * 0.48, ww * 0.62]], {"x": dx, "rc": 0.0038, "e": 0.002})
			p = e
			a += 13.0


## A dark joint across a finger at p, r round.
func _knuckle(p: Vector3, r: float) -> void:
	f.lathe("Knuckle", p, Y, [[0.0, -r * 0.94], [r * 0.72, -r * 0.94], [r * 0.9, -r * 0.7], [r * 0.9, r * 0.7], [r * 0.72, r * 0.94], [0.0, r * 0.94]], {"mat": "joint", "seg": 12})


# ---------------------------------------------------------------- the fit

## {"ChestFit", "PadFit.L", "PadFit.R"}: the trunk and the shoulder caps as plain closed shapes (automaton.gd fit_shapes).
func fit_shapes() -> Dictionary:
	var out := {}
	f.mx = 1.0
	k.bone("chest")
	out["ChestFit"] = _taken(f.core("ChestFit", _chest(), 1.56, 1.26, {"inset": -0.010, "seg": 24, "nv": 6}), "chest")
	for sf in [".L", ".R"]:
		f.mx = 1.0 if sf == ".L" else -1.0
		k.bone("pauldron" + sf)
		var P = _cap()
		out["PadFit" + sf] = _taken(f.panel("PadFit", P, _cap_ring(P), {"h": 0.004, "step": 0.036, "sink": 0.007, "under": true, "gap": 0.0, "fil": 0.008}), "pauldron" + sf)
	f.mx = 1.0
	return out


## A part made only to be measured: off the kit's lists again, its mesh all on `bone`.
func _taken(ob, bone: String):
	k.OBJECTS.erase(ob.name)
	k.PARTS.pop_back()
	ob.mesh.set_group(bone, 1.0)
	return ob.mesh
