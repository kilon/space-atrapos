extends RefCounted
## A skeleton warrior (the dungeons' and caves' dead) - the port of external/blender/automaton/skeleton.py: bare bones -
## a skull with a jaw and two red embers for eyes, a spine of vertebrae, a ribcage, the pelvis, the long bones of the
## limbs, knuckled hands and feet - in the remains of a hoplite's panoply: a bronze helmet with its horsehair crest, a
## round bronze shield on the left arm, a short sword, a torn red kilt. Photoreal (the kit's PBR): weathered bone,
## tarnished bronze. Built from the kit's parts (kit.gd), each on one bone of the rig; a skin's interface as
## automaton.gd's (materials(kit), build(kit), GUN_HAND_R / GUN_HAND_L, GUN_FOLD, POD, GEAR).

var k                       # the kit (kit.gd) of the build under way

const GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
const GUN_HAND_L := Vector3(0.0, 0.26, -0.03)
const GUN_FOLD := {}
const POD := {}
const GEAR := {}
const KNEE_Z := 0.99 - 0.45            # kit.HIP_Z - kit.THIGH
const AZ := 0.99 - 0.45 - 0.43         # kit.ANKLE_Z


func materials(kit = null) -> void:
	if kit != null:
		k = kit
	k.M.merge({
		"armor": k.mat_toon("SKL_Bone", "#d9ccb0", {"shade": 0.6}),
		"armor2": k.mat_toon("SKL_BoneDark", "#9c8d72", {"shade": 0.6}),
		"joint": k.mat_toon("SKL_Joint", "#6b5d4a", {"shade": 0.6}),
		"bronze": k.mat_toon("SKL_Bronze", "#8a6a34", {"shade": 0.6}),
		"red": k.mat_toon("SKL_ClothRed", "#6e1c16", {"shade": 0.6}),
		"crest": k.mat_toon("SKL_ClothCrest", "#8c1f18", {"shade": 0.6}),
		"glow": k.mat_glow("SKL_Eye", "#ff3a14", 2.4),
		"iron": k.mat_toon("SKL_Gun", "#5a5c60", {"shade": 0.6}),
		"ink": k.mat_outline(),
	}, true)


func legs(sx: float, sf: String) -> void:
	var hx: float = k.HIP_X * sx
	k.bone("thigh" + sf)
	k.ball("HipBall", Vector3(hx, 0, k.HIP_Z), 0.05, "armor")
	k.tube("Femur", Vector3(hx, 0, k.HIP_Z - 0.02), Vector3(hx, 0, KNEE_Z + 0.03), 0.026, 0.024, {"mat": "armor", "seg": 10})
	k.bone("shin" + sf)
	k.ball("Knee", Vector3(hx, -0.01, KNEE_Z), 0.042, "armor")
	k.tube("Tibia", Vector3(hx - 0.012 * sx, 0, KNEE_Z - 0.02), Vector3(hx - 0.01 * sx, 0, AZ + 0.02), 0.022, 0.018, {"mat": "armor", "seg": 10})
	k.tube("Fibula", Vector3(hx + 0.022 * sx, 0.01, KNEE_Z - 0.04), Vector3(hx + 0.02 * sx, 0.01, AZ + 0.04), 0.011, {"mat": "armor2", "seg": 8})
	k.bone("foot" + sf)
	k.ball("Ankle", Vector3(hx, 0, AZ), 0.03, "armor")
	k.box("Heel", Vector3(0.05, 0.07, 0.05), Vector3(hx, 0.02, 0.04), {"mat": "armor", "bevel": 0.012})
	for kk in 4:
		var x := hx + (kk - 1.5) * 0.018 * sx
		k.tube("Toe", Vector3(x, -0.02, 0.04), Vector3(x * 1.0, -0.17, 0.012), 0.009, 0.006, {"mat": "armor", "seg": 6})
	# bronze greaves, what's left of them
	k.bone("shin" + sf)
	k.loft("Greave", Vector3(hx, -0.035, KNEE_Z - 0.06), Vector3(hx, -0.03, AZ + 0.12),
		[[0, 0.045, 0.03, 3], [0.4, 0.05, 0.034, 3], [1, 0.038, 0.026, 3]], {"mat": "bronze", "cap": 0.4})


func body() -> void:
	k.bone("pelvis")
	k.loft("Pelvis", Vector3(0, 0.01, 0.92), Vector3(0, 0.01, 1.06), [[0, 0.06, 0.05, 2.4], [0.5, 0.13, 0.07, 2.4], [1, 0.1, 0.05, 2.4]],
		{"mat": "armor", "cap": 0.5})
	# the torn kilt: strips hanging from a bronze belt
	k.box("Belt", Vector3(0.27, 0.19, 0.045), Vector3(0, 0.004, 1.07), {"mat": "bronze", "bevel": 0.012})
	for kk in 9:
		var a := PI * (0.15 + 0.7 * kk / 8.0)
		var x := cos(a) * 0.14
		var y := -sin(a) * 0.1
		var ln := 0.18 + 0.08 * ((kk * 7) % 3) / 2.0
		k.box("Strip", Vector3(0.05, 0.012, ln), Vector3(x, y - 0.01, 1.05 - ln / 2), {"mat": "red", "r": k.rot(0, 0, rad_to_deg(a) - 90),
			"bevel": 0.003})
	k.bone("spine")
	for kk in 6:
		var z := 1.08 + kk * 0.035
		k.ball("Vertebra", Vector3(0, 0.04, z), 0.022, "armor2", {"scale": Vector3(1.2, 1.0, 0.7)})
	k.bone("chest")
	k.tube("Spine", Vector3(0, 0.05, 1.28), Vector3(0, 0.04, 1.6), 0.02, {"mat": "armor2", "seg": 8})
	k.tube("Sternum", Vector3(0, -0.1, 1.33), Vector3(0, -0.11, 1.52), 0.018, 0.014, {"mat": "armor", "seg": 8})
	for kk in 7:
		var z := 1.33 + kk * 0.035
		var w := 0.13 - absi(kk - 3) * 0.008
		for sx in [1.0, -1.0]:
			var pts: Array = []
			for j in 7:
				var a := PI * j / 6.0
				pts.append(Vector3(sx * w * sin(a), 0.05 - 0.15 * (1 - cos(a)) * 0.5 - 0.0, z - 0.03 * sin(a)))
			for j in pts.size() - 1:
				k.tube("Rib", pts[j], pts[j + 1], 0.009, {"mat": "armor", "seg": 6, "outline": 0.0})
	for sx in [1.0, -1.0]:
		k.tube("Clavicle", Vector3(0.02 * sx, -0.08, 1.56), Vector3(0.2 * sx, -0.02, 1.53), 0.013, {"mat": "armor", "seg": 6})
		k.ball("Scapula", Vector3(0.1 * sx, 0.08, 1.46), 0.05, "armor2", {"scale": Vector3(1.0, 0.3, 1.2)})


func head() -> void:
	k.bone("head")
	k.tube("Neck", Vector3(0, 0.03, 1.57), Vector3(0, 0.02, 1.67), 0.018, {"mat": "armor2", "seg": 8})
	k.loft("Skull", Vector3(0, 0.02, 1.68), Vector3(0, 0.025, 1.86), [[0, 0.06, 0.075, 2.6], [0.5, 0.075, 0.09, 2.5], [1, 0.04, 0.05, 2.2]],
		{"mat": "armor", "cap": 0.5})
	k.box("Jaw", Vector3(0.09, 0.08, 0.04), Vector3(0, -0.04, 1.655), {"mat": "armor", "r": k.rot(8), "bevel": 0.014, "taper": [0.8, 0.9]})
	k.box("Teeth", Vector3(0.07, 0.02, 0.03), Vector3(0, -0.085, 1.69), {"mat": "armor2", "bevel": 0.004})
	for sx in [1.0, -1.0]:
		k.ball("Socket", Vector3(0.03 * sx, -0.072, 1.755), 0.022, "joint", {"seg": 10})
		k.ball("Ember", Vector3(0.03 * sx, -0.08, 1.755), 0.011, "glow", {"seg": 8, "outline": 0})
	k.ball("Nose", Vector3(0, -0.085, 1.72), 0.01, "joint", {"seg": 6})
	# the bronze helmet, its cheek guards, the crest
	k.loft("Helmet", Vector3(0, 0.025, 1.74), Vector3(0, 0.03, 1.9), [[0, 0.085, 0.1, 2.4], [0.5, 0.085, 0.1, 2.4], [1, 0.03, 0.04, 2.2]],
		{"mat": "bronze", "cap": 0.5})
	for sx in [1.0, -1.0]:
		k.box("Cheek", Vector3(0.02, 0.09, 0.1), Vector3(0.075 * sx, -0.03, 1.72), {"mat": "bronze", "r": k.rot(0, 0, 12 * sx), "bevel": 0.008})
	k.box("CrestHolder", Vector3(0.02, 0.2, 0.04), Vector3(0, 0.03, 1.92), {"mat": "bronze", "bevel": 0.006})
	# the horsehair: an arc from brow to nape
	var crest: Array = [[-0.17, 0.0], [0.17, 0.0]]
	for kk in 9:
		crest.append([0.17 * cos(PI * kk / 8.0), 0.02 + 0.13 * sin(PI * kk / 8.0)])
	k.plate("Crest", crest, Vector3(0, 0.03, 1.93), Vector3(1, 0, 0), {"up": Vector3(0, 0, 1), "thick": 0.022, "mat": "crest", "outline": 0.0})


func arms(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * sx
	var ez: float = S.z - k.UPPER
	var wz: float = ez - k.FORE
	k.bone("upper" + sf)
	k.ball("Shoulder", Vector3(x, 0, S.z), 0.04, "armor")
	k.tube("Humerus", Vector3(x, 0, S.z - 0.02), Vector3(x, 0, ez + 0.02), 0.022, 0.019, {"mat": "armor", "seg": 10})
	k.bone("pauldron" + sf)
	k.loft("Pauldron", Vector3(x + 0.02 * sx, 0, S.z + 0.05), Vector3(x + 0.04 * sx, 0, S.z - 0.08), [[0, 0.05, 0.065, 3], [1, 0.05, 0.065, 3]],
		{"mat": "bronze", "cap": 0.5})
	k.bone("fore" + sf)
	k.ball("Elbow", Vector3(x, 0, ez), 0.032, "armor")
	k.tube("Radius", Vector3(x + 0.01 * sx, -0.008, ez - 0.02), Vector3(x + 0.01 * sx, -0.008, wz + 0.02), 0.014, {"mat": "armor", "seg": 8})
	k.tube("Ulna", Vector3(x - 0.01 * sx, 0.008, ez - 0.02), Vector3(x - 0.01 * sx, 0.008, wz + 0.02), 0.013, {"mat": "armor2", "seg": 8})
	if sx > 0:   # the round bronze shield on the left forearm
		k.tube("Aspis", Vector3(x + 0.07, 0, ez - 0.14), Vector3(x + 0.1, 0, ez - 0.14), 0.36, 0.33, {"mat": "bronze", "seg": 28})
		k.tube("AspisBoss", Vector3(x + 0.1, 0, ez - 0.14), Vector3(x + 0.12, 0, ez - 0.14), 0.09, 0.05, {"mat": "bronze", "seg": 16})
		k.tube("AspisRim", Vector3(x + 0.085, 0, ez - 0.14), Vector3(x + 0.105, 0, ez - 0.14), 0.37, {"mat": "iron", "seg": 28})
	k.bone("hand" + sf)
	k.box("Carpals", Vector3(0.035, 0.05, 0.04), Vector3(x, -0.004, wz - 0.02), {"mat": "armor", "bevel": 0.008})
	k.bone("fingers" + sf)
	for kk in 4:
		k.tube("Finger", Vector3(x, -0.03 + kk * 0.016, wz - 0.04), Vector3(x, -0.03 + kk * 0.016, wz - 0.1), 0.006, {"mat": "armor", "seg": 6})


## The short sword (xiphos) on the gun bone: a leaf blade forward.
func sword() -> void:
	k.bone("gun")
	var g := Vector3(0, -0.4, 1.2)
	var at := func(fwd: float, up: float, side := 0.0) -> Vector3:
		return Vector3(g.x + side, g.y - fwd, g.z + up)
	k.box("Grip", Vector3(0.03, 0.12, 0.03), at.call(-0.02, 0.0), {"mat": "joint", "bevel": 0.006})
	k.box("Guard", Vector3(0.03, 0.03, 0.12), at.call(0.05, 0.0), {"mat": "bronze", "bevel": 0.006})
	k.plate("Blade", [[-0.022, 0.0], [0.03, 0.15], [0.032, 0.32], [0.0, 0.5], [-0.032, 0.32], [-0.03, 0.15]], at.call(0.06, 0.0), Vector3(0, 0, 1),
		{"up": Vector3(0, -1, 0), "thick": 0.008, "mat": "iron", "outline": 0.0})


func build(kit = null) -> void:
	if kit != null:
		k = kit
	materials()
	k.mirror(legs)
	body()
	head()
	k.mirror(arms)
	sword()
