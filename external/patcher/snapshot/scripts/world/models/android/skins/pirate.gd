extends RefCounted
## The pirate android (the raiders on foot) - the port of external/blender/automaton/pirate.py, from its reference sheets
## (external/images/npc_pirate_frame_1..4.png, npc_pirate_views.png): the automaton's frame in cream and gold armour, a
## helmet with red eye slits and a grille to the chin under a wide tricorn hat (its brim turned up on three sides,
## gold-bound, a skull on each front flap), a long tattered crimson coat open in front - a mantle round the chest, studded
## lapels, a standing collar, its tails on chains of bones of their own (EXTRA_BONES, tail_solver: they hang, swing with
## the legs, bend round them and over a seat), the skull and its tentacles in gold on the back - red skull pauldrons with
## gold teeth, a belt of pouches with a skull hanging from it, hoses down the back like tentacles, a heavy rifle with
## glowing cells.
##
## The Python imports automaton as A (a module, not a base): so here the automaton is an instance, `A`, whose frame
## (legs / body / arms) and makers (skin / drape / cable / arc / dec / _scale) are called as A.x - and the pirate's own
## data stands alone, as the Python's module globals did (no GUN_FOLD or POD of the automaton's). Its heavy rifle is a
## weapon of its own (gear "pirate_rifle": weapons/pirate_rifle.gd), put on its "gun" bone at run time.

const Automaton := preload("res://scripts/world/models/android/skins/automaton.gd")
const Minoan := preload("res://scripts/world/models/android/skins/minoan.gd")
const PeopleBody := preload("res://scripts/world/models/android/skins/people_body.gd")
const Bones := preload("res://scripts/world/models/android/bones.gd")
const Kit := preload("res://scripts/world/models/android/kit.gd")

var k                       # the kit (kit.gd) of the build under way
var A = Automaton.new()     # the automaton (its makers: skin, arc)
var mn = Minoan.new()       # the people's makers (strokes and patches painted on a surface)
var B                       # the body they share (people_body.gd): its plates, boots, coat cloth

var GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
var GUN_HAND_L := Vector3(0.0, 0.27, -0.03)
var GUN_FOLD := {}
var POD := {}

# The coat's tails: each a chain of four bones (bones.chain: coat.B, coat.B.2, coat.B.3, coat.B.4), the cloth skinned
# smoothly along it - it bends where it meets a leg, a seat, the floor (tail_solver, rig.drape_chain).
var EXTRA_BONES := {}


func _init() -> void:
	EXTRA_BONES.merge(Bones.chain("coat.B", "pelvis", Vector3(0.0, 0.10, 1.07), [0.19, 0.19, 0.19, 0.2]))
	EXTRA_BONES.merge(Bones.chain("coat.L", "pelvis", Vector3(0.17, 0.02, 1.07), [0.18, 0.18, 0.17, 0.2]))
	EXTRA_BONES.merge(Bones.chain("coat.R", "pelvis", Vector3(-0.17, 0.02, 1.07), [0.18, 0.18, 0.17, 0.2]))


## A coat tail (its chain, posed at its root): it hangs from the belt (turning with the pelvis, staying upright as the
## pelvis tips), the side ones half following their thigh, the back one pushed out by a leg swung back - its lower
## segments sagging a little toward hanging straight, bent where they'd meet a leg; lying down, it lies with the body
## (clear of the floor only); in a seat, every segment hangs straight down as far as the seat, the legs and the floor let
## it: the side tails over the seat's sides and down beside its legs, the back one over the seat's back edge (under a
## chair's back, between its posts) and down behind it. (rig: the rig.gd instance - REST, _rz, drape_chain.)
func tail_solver(name: String, P: Dictionary, mats: Dictionary, rig) -> Transform3D:
	var pel: Transform3D = mats["pelvis"]
	var rest_rel: Transform3D = (rig.REST["pelvis"] as Transform3D).affine_inverse() * (rig.REST[name] as Transform3D)
	var follow: Transform3D = pel * rest_rel
	var head := follow.origin
	var yr: Basis = rig._rz(P["pyaw"])
	var side := yr * Vector3(1, 0, 0)
	var fwd := yr * Vector3(0, -1, 0)
	var up: Basis = yr * (rig.REST[name] as Transform3D).basis
	var out: Dictionary
	var seat = P.get("seat")
	if seat != null and str(seat) != "":
		out = rig.drape_chain(name, P, mats, head, [up, up, up, up], side, fwd, {"reach": Vector3(100.0, 100.0, 40.0),
			"gather": [1.0, 0.9, 0.8, 0.7] if name == "coat.B" else [1.0], "stiff": 0.6, "follow": 0.4,
			"stretch": [1.0, 0.85, 0.7, 0.55]})
	else:
		var tip := absf(fposmod(float(P["ppitch"]) + 180.0, 360.0) - 180.0)
		var w := minf(1.0, tip / 55.0)               # (0 upright .. 1 lying / flipping: with the body)
		var hang: Basis
		if name == "coat.B":
			var back := 0.0
			for sf in [".L", ".R"]:
				var d: Vector3 = (mats["thigh" + sf] as Transform3D).basis * Vector3(0, 1, 0)
				back = maxf(back, -d.dot(fwd))
			var ang := 12.0 + rad_to_deg(asin(maxf(0.0, minf(1.0, back)))) * 0.85
			hang = Basis(side.normalized(), deg_to_rad(-ang)) * up
		else:
			var th: Basis = (mats["thigh" + name.right(2)] as Transform3D).basis
			hang = rig._slerp_b(up, th, 0.5)
		var r0: Basis = rig._slerp_b(hang, follow.basis, w)
		out = rig.drape_chain(name, P, mats, head, [r0], side, fwd, {"reach": Vector3(90.0, 60.0, 0.0), "stiff": 1.0,
			"down": rig._slerp_b(up, follow.basis, w), "sag": 0.3, "body": maxf(0.0, 1.0 - 2.0 * w)})
	for n in out:
		mats[n] = out[n]
	return out[name]


func materials(kit = null) -> void:
	if kit != null:
		k = kit
		A.k = kit
	k.M.merge({
		"armor": k.mat_toon("PIR_Armor", "#9c8257", {"shade": 0.68, "hi": 0.05}),          # (old bone plate)
		"armor2": k.mat_toon("PIR_Armor2", "#5a3219", {"shade": 0.68}),                    # (rust-red bronze)
		"armor_r": k.mat_toon("PIR_ArmorRed", "#5c1220", {"shade": 0.66}),
		"joint": k.mat_toon("PIR_Joint", "#1e1a22", {"shade": 0.62}),
		"grey": k.mat_toon("PIR_Grey", "#3f3640", {"shade": 0.66}),
		"red": k.mat_toon("PIR_Bronze", "#6e1a22", {"shade": 0.68}),
		"red2": k.mat_toon("PIR_Bronze2", "#4a2a16", {"shade": 0.7}),
		"paint": k.mat_toon("PIR_Paint", "#4a3358", {"shade": 0.66}),
		"glow": k.mat_glow("PIR_Glow", "#d8c018", 0.85),
		"glow_y": k.mat_glow("PIR_GlowY", "#f4f08a", 0.9),
		"eye": k.mat_glow("PIR_Eye", "#ff4a08", 1.1),
		"coat": k.mat_toon("PIR_Coat", "#520e1b", {"shade": 0.62}),
		"coat2": k.mat_toon("PIR_Coat2", "#3a0c18", {"shade": 0.66}),
		"gold": k.mat_toon("PIR_Gold", "#c08a34", {"shade": 0.66, "hi": 0.15}),
		"tooth": k.mat_toon("PIR_Bone", "#cbb487", {"shade": 0.66}),
		"leather": k.mat_toon("PIR_Leather", "#4a2c1a", {"shade": 0.66}),
		"hat": k.mat_toon("PIR_Hat", "#3a1722", {"shade": 0.62}),
		"cable": k.mat_toon("PIR_Cable", "#54284f", {"shade": 0.62}),
		"sucker": k.mat_toon("PIR_Sucker", "#a07892", {"shade": 0.62}),
		"gun": k.mat_toon("PIR_Gun", "#4b4a5c", {"shade": 0.62, "hi": 0.12}),
		"gun_o": k.mat_toon("PIR_GunGold", "#d8a23a", {"shade": 0.7}),
		"ink": k.mat_outline(),
	}, true)


## The skull and the octopus under it, the pirates' mark, painted on a surface: s its size (the skull's half-width).
func emblem(surf: Callable, s: float, tentacles := true) -> void:
	var g := func(q: Array) -> Array: return q.map(func(p): return Vector2(p[0], p[1]) * s)
	var ol: Array = []
	for a in range(-40, 221, 20):
		ol.append([cos(deg_to_rad(a)), 0.25 + sin(deg_to_rad(a)) * 0.95])
	ol += [[-0.52, -0.50], [-0.44, -1.02], [0.44, -1.02], [0.52, -0.50]]
	mn.patch("Emblem", g.call(ol), surf, "gold", {"lift": 0.0022, "walls": false})
	for sd in [1.0, -1.0]:
		mn.patch("EmblemEye", g.call([[0.16 * sd, 0.10], [0.30 * sd, 0.30], [0.60 * sd, 0.26], [0.66 * sd, 0.02], [0.46 * sd, -0.18], [0.20 * sd, -0.12]]), surf, "coat2", {"lift": 0.0036, "walls": false})
		for x in [0.0, 0.22]:
			mn.stroke("EmblemTeeth", g.call([[x * sd, -0.66], [x * sd, -1.02]]), 0.055 * s, surf, "coat2", {"lift": 0.0036, "walls": false})
	mn.patch("EmblemNose", g.call([[0, -0.12], [0.13, -0.42], [-0.13, -0.42]]), surf, "coat2", {"lift": 0.0036, "walls": false})
	if not tentacles:
		return
	# (eight arms: two curling up either side of the skull, the rest down and out, their tips curled)
	for sd in [1.0, -1.0]:
		for q in [[[0.42, -0.95], [1.00, -1.05], [1.55, -0.70], [1.70, -0.10], [1.40, 0.30], [1.14, 0.12], [1.28, -0.10]],
				[[0.40, -1.00], [0.95, -1.45], [1.60, -1.50], [2.05, -1.20], [2.10, -0.80], [1.84, -0.76]],
				[[0.30, -1.02], [0.70, -1.80], [1.20, -2.15], [1.65, -2.05], [1.70, -1.75], [1.48, -1.74]],
				[[0.12, -1.02], [0.24, -1.80], [0.20, -2.40], [0.46, -2.85], [0.78, -2.72], [0.70, -2.48]]]:
			var pts: Array = []
			for i in q.size() - 1:
				for e in 3:
					var P := func(z: int) -> Vector2: return Vector2(q[clampi(z, 0, q.size() - 1)][0] * sd, q[clampi(z, 0, q.size() - 1)][1])
					pts.append(P.call(i).cubic_interpolate(P.call(i + 1), P.call(i - 1), P.call(i + 2), e / 3.0) * s)
			pts.append(Vector2(q[-1][0] * sd, q[-1][1]) * s)
			var ws: Array = range(pts.size()).map(func(i): return lerpf(0.34, 0.06, float(i) / (pts.size() - 1)) * s)
			mn.stroke("EmblemArm", pts, ws, surf, "gold", {"lift": 0.0020, "walls": false})


## The pauldron: a great horned beast's skull laid over the shoulder - bone, deep sockets, teeth hanging at its rim.
func _cap(S) -> void:
	var f = B.f
	var F = B.F
	var sx: float = f.mx
	f.ball("PauldronBed", S, {"inset": 0.013, "seg": 18, "nv": 10, "dip": func(d: Vector3) -> float: return 0.05 * smoothstep(-0.1, -0.8, d.x) + 0.05 * smoothstep(-0.45, -0.9, d.z)})
	B.P("Pauldron", S, F.uvs([[-0.55, 1.12], [0.0, 1.22], [0.55, 1.12], [1.12, 0.72], [1.34, 0.10], [1.16, -0.38], [0.80, -0.52], [0.66, -0.92], [0.24, -1.02], [0.0, -0.94], [-0.24, -1.02], [-0.66, -0.92], [-0.80, -0.52], [-1.16, -0.38], [-1.34, 0.10], [-1.12, 0.72]]), "armor", 0.014,
		{"sink": 0.016, "r": 0.005, "step": 0.028, "fil": 0.012})
	for sd in [1.0, -1.0]:
		B.P("PauldronSocketRim", S, F.uvs([[0.14 * sd, 0.06], [0.34 * sd, 0.24], [0.74 * sd, 0.24], [0.88 * sd, -0.02], [0.66 * sd, -0.30], [0.28 * sd, -0.26]]), "armor2", 0.0195, {"sink": 0.012, "fil": 0.008, "step": 0.022})
		B.P("PauldronSocket", S, F.uvs([[0.23 * sd, 0.04], [0.38 * sd, 0.15], [0.69 * sd, 0.15], [0.78 * sd, -0.02], [0.61 * sd, -0.21], [0.33 * sd, -0.18]]), "joint", 0.0222, {"sink": 0.012, "fil": 0.006, "step": 0.022})
		# a horn off each brow, a crack of red lacquer behind it
		var h: Vector3 = S.at(Vector2(0.80 * sd, 0.52))
		var o: Vector3 = (h - S.c).normalized()
		f.pipe("PauldronHorn", [h - o * 0.004, h + o * 0.035 + Vector3(0, 0, 0.012), h + o * 0.052 + Vector3(0, 0, 0.040), h + o * 0.050 + Vector3(-0.006, 0, 0.070)], 0.019, 0.002, {"mat": "tooth", "seg": 8, "steps": 3})
		f.lathe("PauldronHornRing", h + o * 0.010, o, [[0.024, -0.010], [0.024, 0.002], [0.020, 0.006], [0.016, 0.006]], {"mat": "gold", "seg": 12})
	B.P("PauldronNose", S, F.uvs([[0.0, -0.20], [0.16, -0.52], [0.0, -0.46], [-0.16, -0.52]]), "joint", 0.0180, {"sink": 0.012, "fil": 0.002, "step": 0.03})
	for i in 7:
		var x := (i - 3) * 0.20
		var p: Vector3 = S.at(Vector2(x, -0.90 - 0.06 * absf(sin(i * 1.6)))) + F.nrm(S, Vector2(x, -0.90)) * 0.008
		f.pipe("PauldronTooth", [p + Vector3(0, 0, 0.012), p + Vector3(0.001, 0, -0.018), p + Vector3(-0.004, 0, -0.046 - 0.010 * (i % 2))], 0.0105, 0.002, {"mat": "tooth", "seg": 6, "steps": 2})


## The lamp on its breast: a riveted bronze ring with a yellow-green light in it, hoses to the collar.
func _lamp() -> void:
	var f = B.f
	f.mx = 1.0
	var ax := Vector3(0, -1, 0.10).normalized()
	var c := Vector3(0, -0.142, 1.462)
	f.lathe("Lamp", c, ax, [[0.054, -0.020], [0.054, 0.008], [0.049, 0.014], [0.042, 0.014], [0.040, 0.026], [0.035, 0.030], [0.031, 0.027], [0.030, 0.014]], {"mat": "armor2", "seg": 24})
	f.lathe("LampLight", c, ax, [[0.031, 0.014], [0.028, 0.022], [0.018, 0.028], [0.0, 0.031]], {"mat": "glow", "seg": 20, "split": 0.0})
	f.lathe("LampHot", c, ax, [[0.013, 0.0285], [0.0, 0.0325]], {"mat": "glow_y", "seg": 12, "split": 0.0})
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		f.ball("LampRivet", B.F.Ell.new(c + Vector3(cos(a), 0, sin(a)) * 0.0465 + ax * 0.014, [0.005, 0.005, 0.005, 0.005, 0.005], 2.0, Vector3(0, -1, 0)), {"mat": "gold", "seg": 6, "nv": 4})


## The head: a dark shell, over its face a mask like a long skull - heavy brows over slanted orange eyes, hollow cheeks,
## a slotted muzzle to a pointed chin - and thin tentacles hanging from behind its jaw onto the breast.
func head() -> void:
	k.bone("head")
	B.neck()
	k.bone("head")
	var f = B.f
	var F = B.F
	var S = F.Cyl.new([[1.89, 0, 0.022, 0.070, 0.070, 0.078, 0.080, 2.3], [1.83, 0, 0.018, 0.092, 0.092, 0.106, 0.102, 2.5], [1.77, 0, 0.012, 0.092, 0.092, 0.110, 0.104, 2.6],
		[1.72, 0, 0.004, 0.078, 0.078, 0.108, 0.090, 2.5], [1.67, 0, -0.010, 0.058, 0.058, 0.098, 0.066, 2.4], [1.62, 0, -0.022, 0.036, 0.036, 0.084, 0.040, 2.4], [1.595, 0, -0.028, 0.022, 0.022, 0.070, 0.026, 2.3]])
	f.mx = 1.0
	f.core("Skull", S, 1.888, 1.597, {"inset": 0.004, "seg": 28, "nv": 10})
	var nose := func(p: Vector3) -> float: return 0.010 * exp(-pow(p.x / 0.013, 2.0)) * smoothstep(1.60, 1.66, p.z)
	B.P("MaskMuzzle", S, F.see(S.f, F.sym([[0.0, 1.770], [0.013, 1.768], [0.020, 1.735], [0.030, 1.712], [0.026, 1.655], [0.016, 1.604], [0.0, 1.598]])), "armor", 0.014, {"lift": nose, "step": 0.022, "fil": 0.003})
	B.P("MaskForehead", S, F.see(S.f, F.sym([[0.0, 1.862], [0.060, 1.858], [0.080, 1.822], [0.052, 1.803], [0.018, 1.784], [0.0, 1.780]])), "armor", 0.013, {"step": 0.03})
	for x in [-0.0135, 0.0, 0.0135]:
		f.panel("MaskSlot", S, F.see(S.f, [[x - 0.0032, 1.690], [x + 0.0032, 1.690], [x * 0.75 + 0.0026, 1.628], [x * 0.75 - 0.0026, 1.628]]), {"mat": "joint", "h": 0.0152, "lift": nose, "gap": 0.0, "r": 0.001, "fil": 0.001, "step": 0.03, "lean": true})
	B.both(func():
		B.P("MaskBrow", S, F.see(S.f, [[0.012, 1.786], [0.050, 1.808], [0.088, 1.832], [0.090, 1.806], [0.056, 1.786], [0.018, 1.768]]), "armor2", 0.022, {"sink": 0.016, "under": true, "fil": 0.004})
		B.P("EyeSocket", S, F.see(S.f, [[0.020, 1.768], [0.056, 1.785], [0.084, 1.798], [0.082, 1.758], [0.050, 1.742], [0.024, 1.745]]), "joint", 0.006, {"fil": 0.003})
		f.panel("Eye", S, F.see(S.f, [[0.026, 1.763], [0.056, 1.778], [0.074, 1.786], [0.068, 1.768], [0.046, 1.756], [0.030, 1.756]]), {"mat": "eye", "h": 0.011, "gap": 0.0, "r": 0.002, "fil": 0.003, "step": 0.03, "lean": true})
		B.P("MaskCheek", S, F.see(S.f, [[0.028, 1.738], [0.052, 1.735], [0.083, 1.752], [0.084, 1.722], [0.068, 1.690], [0.050, 1.700], [0.036, 1.712]]), "armor", 0.016, {"fil": 0.005, "step": 0.03})
		B.P("MaskJaw", S, F.uvs([[52, 1.690], [84, 1.706], [100, 1.690], [80, 1.655], [46, 1.618], [30, 1.612], [36, 1.655]]), "armor2", 0.011, {"fil": 0.004})
		B.P("SkullSide", S, F.uvs([[66, 1.850], [120, 1.856], [128, 1.770], [96, 1.735], [70, 1.752], [62, 1.800]]), "grey", 0.008)
		var e: Vector3 = S.at(Vector2(98, 1.778))
		f.lathe("EarBolt", Vector3(e.x, e.y, e.z), Vector3(1, 0, 0), [[0.030, -0.006], [0.030, 0.014], [0.026, 0.019], [0.016, 0.019], [0.014, 0.014], [0.008, 0.014], [0.006, 0.022], [0.0, 0.023]], {"mat": "armor2", "seg": 14})
		for q in [[0.052, -0.050, 0.030, 0.0], [0.066, -0.022, 0.056, 0.02], [0.036, -0.078, 0.012, -0.01]]:
			f.pipe("FaceTentacle", [Vector3(q[0], q[1], 1.690), Vector3(q[0] + 0.012, q[1] - 0.030, 1.640), Vector3(q[2] + 0.024, -0.112 - q[3], 1.585), Vector3(q[2] + 0.004, -0.150 - q[3] * 0.5, 1.535), Vector3(q[2] + 0.010, -0.166, 1.500)], 0.0105, 0.0035, {"mat": "cable", "seg": 7, "steps": 3})
	)
	f.mx = 1.0
	mn.grow("head", 1.06, {"lift": 0.010, "skip": ["Neck", "NeckRing", "NeckCord", "FaceTentacle"]})


const _Z0 := 1.868
const _CY := 0.025
const _N := 48
const _M := 6
const _TILT := 0.16


## A point of the tricorn's brim: i round it (0 = in front, turning to its left), s out from the crown (0) to its edge (1).
static func _brim_pt(i: float, s: float) -> Vector3:
	var ph := TAU * i / _N
	var c3 := cos(3 * ph)
	var far := 0.232 * (1 + 0.34 * c3)                        # (the corners far out)
	var up := 0.140 * pow(maxf(0.0, 0.5 - 0.5 * c3), 0.85)    # (the sides turned up, the corners flat)
	var r := 0.098 + (far - 0.098) * s
	var z := _Z0 + up * pow(s, 1.5) + _TILT * cos(ph) * (r - 0.098)       # (cocked back: the front point up off the eyes)
	return Vector3(sin(ph) * r, _CY - cos(ph) * r, z)


## The hat: a low crown, a wide brim turned up on three sides - a point in front, two behind - bound in gold, a gold
## band, a skull on each front flap.
func tricorn() -> void:
	k.bone("head")
	var z0 := _Z0
	var cy := _CY
	var H = B.F.Cyl.new([[z0 - 0.020, 0, cy, 0.108, 0.108, 0.114, 0.114, 2.2], [z0 + 0.040, 0, cy, 0.103, 0.103, 0.109, 0.109, 2.2], [z0 + 0.085, 0, cy + 0.004, 0.086, 0.086, 0.092, 0.092, 2.2],
		[z0 + 0.114, 0, cy + 0.006, 0.054, 0.054, 0.058, 0.058, 2.1], [z0 + 0.124, 0, cy + 0.006, 0.020, 0.020, 0.022, 0.022, 2.0]])
	B.f.mx = 1.0
	B.f.core("Crown", H, z0 - 0.018, z0 + 0.1238, {"seg": 28, "nv": 9, "mat": "hat"})
	B.f.core("HatBand", H, z0 - 0.012, z0 + 0.022, {"inset": -0.004, "seg": 28, "nv": 1, "mat": "leather"})
	B.buckle("HatBuckle", Vector3(0, cy + 0.118, z0 + 0.008), Vector3(0, 1, 0), 0.044, 0.036)
	var rings: Array = []
	for kk in _M + 1:
		var ring: Array = []
		for i in _N:
			ring.append(_brim_pt(i, float(kk) / _M))
		rings.append(ring)
	var brim = A.skin("Brim", rings, "hat", {"closed": true, "thick": 0.014})
	var trim: Array = []
	for s in [0.92, 0.98, 1.03]:
		var ring: Array = []
		for i in _N:
			ring.append(_brim_pt(i, s))
		trim.append(ring)
	A.skin("BrimTrim", trim, "gold", {"closed": true, "thick": 0.02})
	# the skull in relief on each front flap, crossed bones behind it
	for sx in [1.0, -1.0]:
		var i0: float = 46.0 * sx / 360.0 * _N
		var at := _brim_pt(i0, 0.60)
		var du := (_brim_pt(i0 + 0.5, 0.60) - _brim_pt(i0 - 0.5, 0.60)).normalized()
		var dv := (_brim_pt(i0, 0.70) - _brim_pt(i0, 0.50)).normalized()
		var nrm := du.cross(dv).normalized()
		if nrm.y > 0:
			nrm = -nrm
		at += nrm * 0.012
		for an in [28.0, -28.0]:
			var e := (du * cos(deg_to_rad(an)) + dv * sin(deg_to_rad(an)))
			B.f.pipe("HatBones", [at - e * 0.056 - dv * 0.008, at + e * 0.056 - dv * 0.008], 0.0058, 0.0058, {"mat": "tooth", "seg": 6, "steps": 1})
			for q in [1.0, -1.0]:
				B.f.ball("HatBones", B.F.Ell.new(at + e * 0.058 * q - dv * 0.008, [0.0095, 0.0095, 0.0095, 0.0095, 0.0095], 2.0, Vector3(0, 0, 1)), {"mat": "tooth", "seg": 6, "nv": 5})
		B.skull("HatSkull", at + nrm * 0.004, 0.027, nrm, "tooth", dv)
	# studs round the brim's binding
	for i in range(0, _N, 3):
		B.f.ball("HatStud", B.F.Ell.new(_brim_pt(i, 0.90) + Vector3(0, 0, 0.011), [0.0058, 0.0058, 0.0058, 0.0058, 0.0058], 2.0, Vector3(0, 0, 1)), {"mat": "gold", "seg": 6, "nv": 4})


# The coat round the chest: (z, rx, ry, cy, how far round each side its front edge is - degrees from behind)
const MANTLE := [[1.075, 0.186, 0.144, 0.004, 136], [1.20, 0.164, 0.126, 0.004, 136], [1.32, 0.204, 0.152, 0.004, 138], [1.40, 0.226, 0.172, 0.004, 140], [1.46, 0.232, 0.178, 0.004, 142],
		[1.565, 0.214, 0.160, 0.006, 146], [1.615, 0.160, 0.128, 0.012, 146], [1.645, 0.116, 0.112, 0.022, 136], [1.70, 0.142, 0.136, 0.040, 120]]


static func _mantle(z: float, table = null) -> Array:
	var t_: Array = table if table != null and not (table as Array).is_empty() else MANTLE
	for kk in t_.size() - 1:
		var a: Array = t_[kk]
		var b: Array = t_[kk + 1]
		if z <= b[0] or kk == t_.size() - 2:
			var t: float = (z - a[0]) / (b[0] - a[0])
			var out: Array = []
			for i in range(1, 5):
				out.append(a[i] + (b[i] - a[i]) * t)
			return out
	return []


## Rings of the coat at the heights zs: all the way round the back, or (a_from = [side, degrees in from its front edge])
## a lapel's strip. table: a coat's own shape (MANTLE's columns).
static func _mantle_rings(zs: Array, a_from = null, grow = 0.0, cols = 22, table = null, o := {}) -> Array:
	var a: Dictionary = Kit._kw(["a_from", null, "grow", 0.0, "cols", 22, "table", null], [a_from, grow, cols, table], o)
	var rings: Array = []
	for z in zs:
		var m := _mantle(z, a["table"])
		var rx: float = m[0]
		var ry: float = m[1]
		var cy: float = m[2]
		var op: float = m[3]
		var g: float = a["grow"]
		if a["a_from"] == null:
			rings.append(Automaton.arc(Vector3(0, cy, z), rx + g, ry + g, -op, op, a["cols"]))
		else:
			var sx: float = a["a_from"][0]
			var w: float = a["a_from"][1]
			rings.append(Automaton.arc(Vector3(0, cy, z), rx + g, ry + g, (op - w) * sx, (op + 1.5) * sx, 3))
	return rings


func coat() -> void:
	# ---- round the chest and the waist: open in front, the lapels turned back and studded, a standing collar
	k.bone("chest")
	# (a little proud of the waist's part, which it overlaps: a seam, nothing in one plane)
	A.skin("Coat", _mantle_rings([1.30, 1.38, 1.46, 1.52, 1.565, 1.60, 1.625, 1.645, 1.672, 1.70], {"grow": 0.004}), "coat", {"closed": false, "thick": 0.016})
	for sx in [1.0, -1.0]:
		A.skin("Lapel", _mantle_rings([1.30, 1.38, 1.46, 1.52, 1.565, 1.61], {"a_from": [sx, 13], "grow": 0.012}), "coat2", {"closed": false, "thick": 0.014})
		for kk in 4:
			var z := 1.33 + kk * 0.075
			var m := _mantle(z)
			var a := deg_to_rad((m[3] - 6) * sx)
			k.ball("LapelStud", Vector3((m[0] + 0.02) * sin(a), m[2] + (m[1] + 0.02) * cos(a), z), 0.012, "gold", {"seg": 6})
	# a yoke over the shoulders and the upper back, its edge in points, studded
	var yoke: Array = []
	for zg in [[1.44, 0.016], [1.50, 0.018], [1.565, 0.018], [1.612, 0.016]]:
		var z: float = zg[0]
		var g: float = zg[1]
		var m := _mantle(z)
		var ring: Array = Automaton.arc(Vector3(0, m[2], z), m[0] + g, m[1] + g, -118, 118, 24)
		if z == 1.44:
			for i in ring.size():
				var p: Vector3 = ring[i]
				ring[i] = Vector3(p.x, p.y, p.z + (0.045 if i % 4 == 2 else (0.02 if i % 2 else 0.0)))
		yoke.append(ring)
	A.skin("Yoke", yoke, "coat2", {"closed": false, "thick": 0.012})
	var studs: Array = Automaton.arc(Vector3(0, 0.004, 1.47), 0.244, 0.166, -118, 118, 24)
	for i in range(0, 25, 4):
		k.ball("YokeStud", studs[i], 0.012, "gold", {"seg": 6})
	k.bone("spine")
	A.skin("CoatWaist", _mantle_rings([1.075, 1.14, 1.20, 1.26, 1.32]), "coat", {"closed": false, "thick": 0.016})
	for sx in [1.0, -1.0]:
		A.skin("LapelWaist", _mantle_rings([1.075, 1.14, 1.20, 1.26, 1.32], {"a_from": [sx, 13], "grow": 0.008}), "coat2", {"closed": false, "thick": 0.014})
		for kk in 3:
			var z := 1.105 + kk * 0.075
			var m := _mantle(z)
			var a := deg_to_rad((m[3] - 6) * sx)
			k.ball("LapelStud", Vector3((m[0] + 0.016) * sin(a), m[2] + (m[1] + 0.016) * cos(a), z), 0.012, "gold", {"seg": 6})
	# the coat's edges piped, straps with buckles across the breast
	for spec in [["chest", [1.30, 1.38, 1.46, 1.52, 1.565, 1.60, 1.625, 1.645, 1.672, 1.70], 0.012], ["spine", [1.075, 1.14, 1.20, 1.26, 1.32], 0.008]]:
		k.bone(spec[0])
		for sx in [1.0, -1.0]:
			var edge: Array = []
			for z in spec[1]:
				var m := _mantle(z)
				var a := deg_to_rad((m[3] + 1.5) * sx)
				edge.append(Vector3((m[0] + spec[2]) * sin(a), m[2] + (m[1] + spec[2]) * cos(a), z))
			B.f.mx = 1.0
			B.f.pipe("CoatPipe", edge, 0.0072, 0.0072, {"mat": "gold", "seg": 6, "steps": 1})
	k.bone("chest")
	for sx in [1.0, -1.0]:
		for z in [1.36, 1.43]:
			var m := _mantle(z)
			var line: Array = []
			for q in [126.0, 114.0, 100.0, 86.0]:
				var a := deg_to_rad(q * sx)
				line.append(Vector3((m[0] + 0.017) * sin(a), m[2] + (m[1] + 0.017) * cos(a), z + (126.0 - q) * 0.0006))
			B.f.pipe("ChestStrap", line, 0.013, 0.013, {"mat": "leather", "seg": 6, "steps": 2, "flat": 0.35, "hint": Vector3(0, -1, 0)})
			var a := deg_to_rad(116.0 * sx)
			B.buckle("ChestBuckle", Vector3((m[0] + 0.022) * sin(a), m[2] + (m[1] + 0.022) * cos(a), z + 0.006), Vector3(sin(a) / m[0], cos(a) / m[1], 0), 0.034, 0.036)
	# (a stitched seam where the coat's skirts are sewn on under the ribs)
	var mw := _mantle(1.312)
	var seam: Array = A.arc(Vector3(0, mw[2], 1.312), mw[0] + 0.014, mw[1] + 0.014, -mw[3], mw[3], 20)
	B.f.mx = 1.0
	B.f.pipe("CoatSeam", seam, 0.0085, 0.0085, {"mat": "coat2", "seg": 6, "steps": 1})
	# ---- the tentacles: out of an iron collar between the shoulders, down the back to the waist
	B.f.mx = 1.0
	B.f.lathe("TentacleCollar", Vector3(0.0, 0.176, 1.540), Vector3(0, 1, 0.45), [[0.066, -0.026], [0.070, 0.006], [0.064, 0.016], [0.054, 0.016], [0.050, 0.006], [0.0, 0.004]], {"mat": "grey", "seg": 20})
	B.f.lathe("TentacleRing", Vector3(0.0, 0.176, 1.540), Vector3(0, 1, 0.45), B.F.hoop(0.060, 0.006, 0.006, 0.016, 5), {"mat": "gold", "seg": 20, "loop": true, "split": 0.0})
	for q in [[0.030, 0.062, 0.46, 0.046, 0.120], [-0.032, -0.082, 0.54, 0.043, 0.095], [0.010, 0.160, 0.30, 0.030, 0.070], [-0.014, -0.176, 0.27, 0.028, 0.062]]:
		var x0: float = q[0]
		var x1: float = q[1]
		var L: float = q[2]
		var out: float = q[4]
		B.tentacle("Tentacle", [Vector3(x0, 0.182, 1.545), Vector3(x0 * 1.3, 0.200 + out * 0.55, 1.580), Vector3(lerpf(x0, x1, 0.4), 0.196 + out, 1.545), Vector3(lerpf(x0, x1, 0.8), 0.190 + out * 0.85, 1.555 - L * 0.45),
			Vector3(x1 * 1.05, 0.180 + out * 0.45, 1.560 - L * 0.76), Vector3(x1 * 0.75, 0.184 + out * 0.42, 1.560 - L * 0.95), Vector3(x1 * 0.95 + 0.03 * signf(x1), 0.206 + out * 0.5, 1.575 - L)], q[3], 0.0045, Vector3(0, -1, -0.2), 8)
	# ---- the belt: thick leather, an iron-framed buckle, pouches, a skull at the front, one at the back, the lantern
	k.bone("pelvis")
	var W = B.F.Cyl.new([[1.13, 0, 0.004, 0.198, 0.198, 0.150, 0.156, 2.4], [1.02, 0, 0.004, 0.208, 0.208, 0.158, 0.164, 2.4]])
	B.strap_belt("BeltL", W, 1.078, 0.062, 0.0)
	B.buckle("BeltBack", W.at(Vector2(180, 1.078)) + Vector3(0, 0.012, 0), Vector3(0, 1, 0), 0.096, 0.086)
	for q in [[42.0, 0.064, 0.078], [-62.0, 0.056, 0.070], [118.0, 0.070, 0.082]]:
		var uv := Vector2(q[0], 1.052)
		B.pocket("Pouch", W.at(uv) + W.out(uv) * 0.008, W.out(uv), q[1], q[2], "leather", "gold", 0.030)
	for q in [[-30.0, 0.036], [146.0, 0.038], [-150.0, 0.032]]:
		var uv := Vector2(q[0], 1.0)
		var c: Vector3 = W.at(Vector2(q[0], 1.03)) + W.out(uv) * 0.030
		B.f.pipe("BeltChain", [c + Vector3(0, 0, 0.044) - W.out(uv) * 0.014, c + Vector3(0, 0, 0.004)], 0.006, 0.006, {"mat": "gold", "seg": 6, "steps": 1})
		B.skull("BeltSkull", c - Vector3(0, 0, 0.030), q[1], W.out(uv), "tooth")
	var lo: Vector3 = W.out(Vector2(-94, 1.0))
	var lc: Vector3 = W.at(Vector2(-94, 1.03)) + lo * 0.050
	B.f.lathe("LanternTop", lc + Vector3(0, 0, -0.012), Vector3(0, 0, 1), [[0.038, -0.012], [0.040, 0.0], [0.034, 0.010], [0.018, 0.014], [0.014, 0.030], [0.0, 0.031]], {"mat": "armor2", "seg": 16})
	B.f.lathe("LanternGlass", lc, Vector3(0, 0, 1), [[0.030, -0.126], [0.031, -0.100], [0.031, -0.040], [0.030, -0.022]], {"mat": "glow", "seg": 16, "split": 0.0})
	B.f.lathe("LanternFoot", lc + Vector3(0, 0, -0.132), Vector3(0, 0, 1), [[0.0, -0.012], [0.036, -0.010], [0.040, 0.0], [0.036, 0.012], [0.028, 0.012]], {"mat": "armor2", "seg": 16})
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var o := Vector3(cos(a), sin(a), 0) * 0.036
		B.f.pipe("LanternBar", [lc + o + Vector3(0, 0, -0.020), lc + o + Vector3(0, 0, -0.130)], 0.0042, 0.0042, {"mat": "gold", "seg": 5, "steps": 1})
	B.f.pipe("LanternHook", [lc + Vector3(0, 0, 0.014), lc + Vector3(0, 0, 0.040), lc - lo * 0.040 + Vector3(0, 0, 0.048)], 0.006, 0.006, {"mat": "gold", "seg": 6, "steps": 2})
	# ---- the tails: heavy crimson cloth in folds, their hems in long tatters, holes torn in them
	var ragged := func(seed_: float, deep: float) -> Callable: return func(u: float) -> float:
		var c := absf(sin(u * 17.0 + seed_)) * 0.55 + absf(sin(u * 41.0 + seed_ * 2.3)) * 0.45
		return deep * pow(c, 1.6)
	var top := [0.0, 0.004, 0.196, 0.152, 1.085]
	k.bone("coat.B")
	var o := {"cols": 34, "rows": 11, "fold": 0.030, "folds": 5.0, "phase": 0.4, "calm": 0.95, "rag": ragged.call(0.7, 0.20)}
	var hem := [0.0, 0.07, 0.38, 0.38, 0.40]
	A.skin("TailBack", PeopleBody.tail_rings(-60, 60, top, hem, o), "coat", {"closed": false, "thick": 0.012, "lining": "coat2", "inside": Vector3(0, 0, 0.75),
		"skip": [[8, 3], [9, 3], [8, 29], [9, 12], [10, 12], [9, 21], [7, 31], [10, 24], [10, 6], [9, 27]]})
	var cl := func(u: float, v: float) -> Vector3: return PeopleBody.tail_at(-60, 60, top, hem, 0.5 + u / lerpf(0.40, 0.78, clampf((1.085 - v) / 0.685, 0.0, 1.0)), (1.085 - v) / 0.685, {"fold": 0.030, "folds": 5.0, "phase": 0.4, "calm": 0.95})
	var face: Callable = PeopleBody.over(cl, Vector3(0, 0, 0.9), 0.0075)
	emblem(func(u: float, v: float) -> Array: return face.call(-u, v + 0.880), 0.070)
	for side in [[1.0, ".L"], [-1.0, ".R"]]:
		var sx: float = side[0]
		k.bone("coat" + side[1])
		var os := {"cols": 26, "rows": 11, "fold": 0.026, "folds": 4.0, "phase": 1.0 if sx > 0 else 2.6, "rag": ragged.call(2.1 if sx > 0 else 4.4, 0.24), "grow": 0.012}      # (over the back tail's edge, proud of it)
		A.skin("TailSide", PeopleBody.tail_rings(46 * sx, [132 * sx, 104 * sx], top, [0, 0.03, 0.40, 0.31, 0.42], os), "coat", {"closed": false, "thick": 0.012, "lining": "coat2", "inside": Vector3(0, 0, 0.75),
			"skip": [[8, 5], [9, 5], [9, 14], [8, 20], [10, 18], [10, 9]]})
		# a tentacle from under the belt, along the tail
		B.f.mx = 1.0
		B.tentacle("HipTentacle", [Vector3(0.190 * sx, -0.050, 1.050), Vector3(0.250 * sx, -0.070, 1.010), Vector3(0.292 * sx, -0.064, 0.920), Vector3(0.318 * sx, -0.080, 0.820), Vector3(0.352 * sx, -0.060, 0.730), Vector3(0.392 * sx, -0.074, 0.690), Vector3(0.412 * sx, -0.100, 0.720)], 0.034, 0.0045, Vector3(-sx, -0.3, -0.3), 8)


const _G := Vector3(0, -0.4, 1.2)


static func _at(fwd: float, up: float, side := 0.0) -> Vector3:
	return Vector3(_G.x + side, _G.y - fwd, _G.z + up)


## Its heavy rifle is a weapon of its own: weapons/pirate_rifle.gd (it uses _at, above).


func build(kit = null) -> void:
	if kit != null:
		k = kit
	A.k = k
	mn.k = k
	materials()
	mn.STYLE = {"boots": true, "bare": true, "medal": _lamp, "cap": _cap, "thigh": func(_f, _r, _s): pass, "pec": func(_f, _r, _s): pass}
	B = PeopleBody.new(mn)
	B.legs()
	B.torso()
	head()
	tricorn()
	B.arms()
	coat()
	mn.STYLE = {}           # (its callables hold this skin: no cycle left behind)
	B = null
