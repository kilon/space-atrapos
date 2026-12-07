extends RefCounted
## A demon of the deep places - the port of external/blender/automaton/demon.py: hulking and stooped, its hide dark and
## cracked with the fire inside it (glowing seams), great ram's horns curling from its brow, eyes of fire, a fanged maw,
## clawed hands and feet, bat's wings folded on its back, a barbed tail (its own bone, swinging with its stride), plates
## of black horn on its shoulders and shins. Photoreal (the kit's PBR).
##
## The Python imports pirate (for its coat-tail solver): an instance here (see pirate.gd's header).

const Pirate := preload("res://scripts/world/models/android/skins/pirate.gd")

var k                       # the kit (kit.gd) of the build under way
var pirate = Pirate.new()

var GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
var GUN_HAND_L := Vector3(0.0, 0.26, -0.03)
var GUN_FOLD := {}
var POD := {}
var GEAR := {}
const KNEE_Z := 0.99 - 0.45        # kit.HIP_Z - kit.THIGH
const AZ := 0.99 - 0.45 - 0.43     # kit.ANKLE_Z

# The tail: from the pelvis, down and back (the pirate's coat-tail solver swings it).
var EXTRA_BONES := {
	"coat.B": {"parent": "pelvis", "head": Vector3(0.0, 0.12, 1.0), "dir": Vector3(0, 0.5, -0.86), "hint": Vector3(0, -1, 0), "length": 0.8},
}


## (tail_solver = pirate.tail_solver.) The tail is ONE bone - not a chain - and the Python's drape_chain looked it up in
## chains() (chains of two bones or more): it would have failed there. Here such a bone follows its parent rigidly (the
## solve's own fallback for an extra bone without a solver).
func tail_solver(name: String, P: Dictionary, mats: Dictionary, rig) -> Transform3D:
	if rig.chains().has(name):
		return pirate.tail_solver(name, P, mats, rig)
	return (mats["pelvis"] as Transform3D) * ((rig.REST["pelvis"] as Transform3D).affine_inverse() * (rig.REST[name] as Transform3D))


func materials(kit = null) -> void:
	if kit != null:
		k = kit
	k.M.merge({
		"armor": k.mat_toon("DEM_Hide", "#3a1612", {"shade": 0.6}),
		"armor2": k.mat_toon("DEM_HideDark", "#1f0c0a", {"shade": 0.6}),
		"joint": k.mat_toon("DEM_Joint", "#2a100d", {"shade": 0.6}),
		"horn": k.mat_toon("DEM_Horn", "#211a16", {"shade": 0.6, "hi": 0.1}),
		"claw": k.mat_toon("DEM_Claw", "#141110", {"shade": 0.6, "hi": 0.1}),
		"wing": k.mat_toon("DEM_Wing", "#2c0f0d", {"shade": 0.6}),
		"glow": k.mat_glow("DEM_Glow", "#ff5a14", 2.2),
		"eye": k.mat_glow("DEM_Eye", "#ffb020", 2.8),
		"ink": k.mat_outline(),
	}, true)


## Glowing seams down a limb, from a to b (the fire inside).
func _cracks(name: String, a: Vector3, b: Vector3, n: int, sd: float) -> void:
	for kk in n:
		var t0 := float(kk) / n
		var t1 := (kk + 0.7) / n
		var off := Vector3(0.012 * sin(sd + kk * 2.1), -0.012 * cos(sd + kk * 1.7), 0)
		k.tube(name, a.lerp(b, t0) + off, a.lerp(b, t1) - off, 0.006, {"mat": "glow", "seg": 5, "outline": 0.0})


func legs(sx: float, sf: String) -> void:
	var hx: float = k.HIP_X * 1.2 * sx
	k.bone("thigh" + sf)
	k.ball("Hip", Vector3(hx, 0, k.HIP_Z), 0.1, "armor")
	k.loft("Thigh", Vector3(hx, 0.0, k.HIP_Z - 0.03), Vector3(hx, 0.0, KNEE_Z + 0.03), [[0, 0.1, 0.11, 2.6], [0.5, 0.09, 0.1, 2.6], [1, 0.065, 0.07, 2.6]], {"mat": "armor"})
	_cracks("ThighCrack", Vector3(hx + 0.06 * sx, -0.07, k.HIP_Z - 0.06), Vector3(hx + 0.04 * sx, -0.06, KNEE_Z + 0.08), 3, sx)
	k.bone("shin" + sf)
	k.ball("Knee", Vector3(hx, -0.02, KNEE_Z), 0.07, "armor2")
	k.loft("Shin", Vector3(hx, 0.01, KNEE_Z - 0.03), Vector3(hx, 0.03, AZ + 0.03), [[0, 0.06, 0.07, 2.6], [1, 0.045, 0.05, 2.6]], {"mat": "armor"})
	k.box("ShinPlate", Vector3(0.08, 0.04, 0.26), Vector3(hx, -0.06, KNEE_Z - 0.17), {"mat": "horn", "r": k.rot(6), "bevel": 0.016, "taper": [0.8, 0.9]})
	k.bone("foot" + sf)
	k.ball("Ankle", Vector3(hx, 0.02, AZ), 0.05, "armor")
	k.box("Foot", Vector3(0.11, 0.16, 0.07), Vector3(hx, -0.05, 0.04), {"mat": "armor", "taper": [0.9, 0.8], "bevel": 0.02})
	for kk in 3:
		var x := hx + (kk - 1) * 0.035 * sx
		k.tube("Talon", Vector3(x, -0.12, 0.04), Vector3(x, -0.2, 0.0), 0.016, 0.002, {"mat": "claw", "seg": 6})


func body() -> void:
	k.bone("pelvis")
	k.loft("Hips", Vector3(0, 0.02, 0.9), Vector3(0, 0.02, 1.1), [[0, 0.13, 0.1, 2.6], [0.6, 0.17, 0.12, 2.6], [1, 0.15, 0.11, 2.6]], {"mat": "armor"})
	k.box("Loin", Vector3(0.2, 0.04, 0.22), Vector3(0, -0.12, 0.92), {"mat": "horn", "bevel": 0.02, "taper": [[0.6, 1.0], [1.0, 1.0]]})
	k.bone("spine")
	k.loft("Belly", Vector3(0, 0.0, 1.08), Vector3(0, 0.01, 1.3), [[0, 0.15, 0.12, 2.6], [1, 0.18, 0.13, 2.6]], {"mat": "armor2"})
	k.bone("chest")
	# a great barrel of a chest, hunched forward
	k.loft("Chest", Vector3(0, -0.01, 1.26), Vector3(0, 0.03, 1.62), [[0, 0.19, 0.14, 2.6], [0.5, 0.25, 0.17, 2.6], [1, 0.2, 0.14, 2.6]], {"mat": "armor", "cap": 0.5})
	_cracks("ChestCrack", Vector3(-0.08, -0.15, 1.55), Vector3(0.06, -0.15, 1.3), 4, 1.0)
	_cracks("ChestCrack", Vector3(0.1, -0.13, 1.52), Vector3(0.14, -0.12, 1.34), 3, 2.0)
	for sx in [1.0, -1.0]:
		k.box("Shoulder", Vector3(0.2, 0.2, 0.12), Vector3(0.22 * sx, 0.0, 1.6), {"mat": "horn", "r": k.rot(0, 20 * sx), "bevel": 0.03, "taper": [0.8, 0.9]})
		for kk in 3:
			k.tube("Spike", Vector3(0.22 * sx + (kk - 1) * 0.05 * sx, 0.0, 1.65), Vector3(0.27 * sx + (kk - 1) * 0.06 * sx, 0.02, 1.76), 0.02, 0.002,
				{"mat": "horn", "seg": 6})
		# the folded wings: a bony arm, the membrane in panels
		var root := Vector3(0.12 * sx, 0.15, 1.55)
		var tip := Vector3(0.45 * sx, 0.3, 1.95)
		var low := Vector3(0.35 * sx, 0.28, 1.0)
		k.tube("WingBone", root, tip, 0.024, 0.012, {"mat": "horn", "seg": 8})
		k.tube("WingFinger", tip, low, 0.012, 0.004, {"mat": "horn", "seg": 6})
		var n := (tip - root).cross(low - root).normalized()
		var pts := [root, tip, (tip + low) * 0.5 + Vector3(0.04 * sx, 0.04, 0), low]
		var c := (root + tip + low) / 3.0
		var fr: Basis = k.frame(n, Vector3(0, 0, 1))
		var flat: Array = []
		for p in pts:
			var lv: Vector3 = fr.transposed() * (p - c)
			flat.append([lv.x, lv.z])
		k.plate("Wing", flat, c, n, {"up": Vector3(0, 0, 1), "thick": 0.008, "mat": "wing", "outline": 0.0})


func head() -> void:
	k.bone("head")
	k.tube("Neck", Vector3(0, 0.0, 1.58), Vector3(0, -0.04, 1.68), 0.08, 0.07, {"mat": "armor"})
	k.loft("Skull", Vector3(0, 0.03, 1.66), Vector3(0, -0.04, 1.86), [[0, 0.09, 0.1, 2.6], [0.5, 0.1, 0.11, 2.5], [1, 0.06, 0.07, 2.3]], {"mat": "armor", "cap": 0.5})
	k.loft("Snout", Vector3(0, -0.05, 1.7), Vector3(0, -0.17, 1.69), [[0, 0.07, 0.06, 2.4], [1, 0.045, 0.04, 2.2]], {"mat": "armor", "cap": 0.4})
	k.box("Jaw", Vector3(0.11, 0.12, 0.04), Vector3(0, -0.09, 1.645), {"mat": "armor2", "r": k.rot(10), "bevel": 0.016})
	for sx in [1.0, -1.0]:
		for kk in 3:
			k.tube("Fang", Vector3(0.025 * sx + kk * 0.012 * sx, -0.14 - kk * 0.01, 1.67), Vector3(0.025 * sx + kk * 0.012 * sx, -0.145 - kk * 0.01, 1.63),
				0.008, 0.001, {"mat": "horn", "seg": 5})
		k.ball("Eye", Vector3(0.045 * sx, -0.1, 1.76), 0.016, "eye", {"seg": 8, "outline": 0})
		k.box("Brow", Vector3(0.06, 0.03, 0.025), Vector3(0.045 * sx, -0.1, 1.79), {"mat": "armor2", "r": k.rot(0, 0, -20 * sx), "bevel": 0.008})
		# the ram's horns: curling back and round
		var p0 := Vector3(0.07 * sx, -0.02, 1.84)
		var pts: Array = [p0]
		var d := Vector3(0.6 * sx, 0.3, 0.75).normalized()
		for kk in 8:
			d = d.lerp(Vector3(0.0, 0.9, -0.4 - kk * 0.1), 0.18).normalized()
			pts.append(pts[pts.size() - 1] + d * 0.06)
		for kk in pts.size() - 1:
			k.tube("Horn", pts[kk], pts[kk + 1], 0.04 - kk * 0.0045, 0.04 - (kk + 1) * 0.0045, {"mat": "horn", "seg": 10})


func arms(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * 1.15 * sx
	var ez: float = S.z - k.UPPER
	var wz: float = ez - k.FORE
	k.bone("upper" + sf)
	k.ball("ShoulderJ", Vector3(x, 0, S.z), 0.08, "armor")
	k.loft("Upper", Vector3(x, 0, S.z - 0.03), Vector3(x, 0, ez + 0.03), [[0, 0.075, 0.08, 2.6], [0.5, 0.08, 0.085, 2.6], [1, 0.06, 0.065, 2.6]], {"mat": "armor"})
	_cracks("ArmCrack", Vector3(x + 0.05 * sx, -0.05, S.z - 0.06), Vector3(x + 0.04 * sx, -0.05, ez + 0.06), 3, sx * 2)
	k.bone("fore" + sf)
	k.ball("Elbow", Vector3(x, 0.01, ez), 0.06, "armor2")
	k.loft("Fore", Vector3(x, 0, ez - 0.03), Vector3(x, 0, wz + 0.02), [[0, 0.06, 0.065, 2.6], [1, 0.05, 0.055, 2.6]], {"mat": "armor"})
	k.box("Bracer", Vector3(0.11, 0.11, 0.14), Vector3(x, 0, ez - 0.14), {"mat": "horn", "bevel": 0.02, "taper": [0.9, 0.9]})
	k.bone("hand" + sf)
	k.box("Hand", Vector3(0.07, 0.09, 0.08), Vector3(x, -0.004, wz - 0.03), {"mat": "armor", "bevel": 0.02})
	k.bone("fingers" + sf)
	for kk in 4:
		var y := -0.035 + kk * 0.023
		k.tube("Claw", Vector3(x, y, wz - 0.07), Vector3(x - 0.01 * sx, y - 0.02, wz - 0.17), 0.012, 0.002, {"mat": "claw", "seg": 6})


func tail() -> void:
	k.bone("coat.B")
	var pts: Array = [Vector3(0, 0.12, 1.0)]
	var d := Vector3(0, 0.5, -0.86)
	for kk in 7:
		d = d.lerp(Vector3(0, 0.95, -0.2), 0.25).normalized()
		pts.append(pts[pts.size() - 1] + d * 0.12)
	for kk in pts.size() - 1:
		k.tube("Tail", pts[kk], pts[kk + 1], 0.05 - kk * 0.006, 0.05 - (kk + 1) * 0.006, {"mat": "armor", "seg": 10})
	var last: Vector3 = pts[pts.size() - 1]
	k.tube("Barb", last, last + Vector3(0, 0.1, 0.03), 0.03, 0.001, {"mat": "horn", "seg": 6})


func build(kit = null) -> void:
	if kit != null:
		k = kit
	pirate.k = k
	materials()
	k.mirror(legs)
	body()
	head()
	k.mirror(arms)
	tail()
