extends RefCounted
## The androids' solver and posing (kit.py's second half, ported from Blender): a pose of a few controls (DEFAULT:
## the pelvis, the chest's twist / lean / bend, the head, the hands' and feet's targets, the rifle...) -> every bone's
## matrix (solve: analytic two-bone IK for the limbs, the rifle's folding pieces, the hip compartment, the pauldrons
## slid clear of the chest, a skin's cloth chains draped clear of the legs, a seat and the floor); key poses -> a
## pose a frame (frames_of / blend); a list of poses -> a Godot Animation (bake). Blender's space throughout (Z up,
## facing -Y, left +X); bake() makes the one conversion to the game's.
##
## One instance per character (no class_name; `const Rig := preload(".../rig.gd")`, `var r = Rig.for_skin(skin)` or
## `Rig.new()` + setup()). What kit.py kept in module globals is the instance's: REST, PARENT, EXTRA, GUN_FOLD, POD,
## GUN_HAND_R / GUN_HAND_L, tail_solver, the cloth's tunables (CLOTH_PART, CLOTH_LEGS, CLOTH_PELVIS).
##
## Poses are Dictionaries of DEFAULT's keys. Values: numbers; Vector3 for kit's 3-tuples ("pelvis", "elbowL", "kneeL"...);
## a target ["c" | "w" | "p" | "tR", Vector3] for "handL" / "footL"...; the rifle [space, grip, muzzle way, top way,
## "both" | "right" | "none"] (Vector3s) or null; "seat": "" / "sit" / "stool". Never change an Array inside a pose
## (they're shared between poses, like the Python's tuples): make a new one.
##
## A skin (an Object) may have: EXTRA_BONES, GUN_FOLD, POD (bones.gd's formats), GUN_HAND_R, GUN_HAND_L (Vector3),
## CLOTH_PART / CLOTH_LEGS / CLOTH_PELVIS, and a method tail_solver(name, P, mats, rig) -> Transform3D (kit's
## TAIL_SOLVER: a chain posed at its root sets the chain's other bones in mats too - mats is shared).
##
## The parts the pauldrons' fit and the cloth are tried out on (kit.py read the merged parts "Torso", "Arm.L",
## "Arm.R", "Coat"): set_part(name, {"verts": PackedVector3Array (rest, armature space), "faces": Array of
## PackedInt32Array, "face_mat": PackedInt32Array, "mat_names": PackedStringArray, "weights": {bone:
## PackedFloat32Array (a weight a vertex)}}). Without them the pauldrons aren't fitted and the cloth hangs unchecked.

const Bones := preload("res://scripts/world/models/android/bones.gd")

const FPS := 30
const DIRS := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const ELEVATION := 22.0

const DEFAULT := {
	# the pelvis: its shift from rest (left, forward, up; m) and turn (degrees: yaw to its left, pitch forward, roll:
	# its left hip up)
	"pelvis": Vector3(0.0, 0.0, 0.0), "pyaw": 0.0, "ppitch": 0.0, "proll": 0.0,
	# ... and round its own long axis (degrees, to its left: a swimmer's roll)
	"pspin": 0.0,
	# the chest against the pelvis: twist (to its left), lean (forward), bend (to the left)
	"twist": 0.0, "lean": 0.0, "bend": 0.0,
	# the head: yaw to its left against the ROOT (hfree 1: against the chest instead), pitch, tilt against the chest
	"hyaw": 0.0, "hpitch": 0.0, "htilt": 0.0, "hfree": 0.0,
	# hands: [space, (left, forward, up)] - "c" the chest's (from the neck's base), "w" the root's
	"handL": ["c", Vector3(0.27, 0.02, -0.66)], "handR": ["c", Vector3(-0.27, 0.02, -0.66)],
	# the elbows' side: a direction (same space as the hand)
	"elbowL": Vector3(0.25, -1.0, -0.35), "elbowR": Vector3(-0.25, -1.0, -0.35),
	# wrists: bend (degrees) and the fingers' curl (0 open .. 1 fist)
	"wristL": 0.0, "wristR": 0.0, "gripL": 0.75, "gripR": 0.75,
	# feet: the ankle, [space, (left, forward, up)] - "w" the root's (on the ground: up = 0), "p" the pelvis's
	"footL": ["w", Vector3(0.115, 0.0, 0.0)], "footR": ["w", Vector3(-0.115, 0.0, 0.0)],
	# the foot's turn out (degrees) and its pitch (toes down)
	"fyawL": 9.0, "fyawR": 9.0, "fpitchL": 0.0, "fpitchR": 0.0,
	# the knees' side: a direction (the foot's space)
	"kneeL": Vector3(0.12, 1.0, 0.0), "kneeR": Vector3(-0.12, 1.0, 0.0),
	# the rifle: null, or [space, grip, muzzle direction, top direction, hands]
	"gun": null,
	# the rifle folded (a skin's GUN_FOLD): 0 whole .. 1 collapsed for its holster
	"fold": 0.0,
	# the hip compartment's lid (a skin's POD): 0 shut, 1 open
	"lid": 0.0,
	# lifted off the ground (m)
	"air": 0.0,
	# in a seat: "" / "sit" / "stool"
	"seat": "",
}

# The seats' collision proxies (the game's furniture round the root): boxes [min, max] in Blender's axes.
const SEAT_Y := -0.02
const SEATS := {
	"sit": {"seat": [Vector3(-0.24, SEAT_Y - 0.23, 0.28), Vector3(0.24, SEAT_Y + 0.23, 0.465)],
			"postL": [Vector3(0.175, SEAT_Y + 0.195, 0.43), Vector3(0.225, SEAT_Y + 0.275, 0.995)],
			"postR": [Vector3(-0.225, SEAT_Y + 0.195, 0.43), Vector3(-0.175, SEAT_Y + 0.275, 0.995)],
			"panel": [Vector3(-0.212, SEAT_Y + 0.205, 0.565), Vector3(0.212, SEAT_Y + 0.265, 0.915)],
			"rail": [Vector3(-0.232, SEAT_Y + 0.22, 0.94), Vector3(0.232, SEAT_Y + 0.28, 0.995)],
			"legs": [Vector3(-0.226, SEAT_Y - 0.226, 0.0), Vector3(0.226, SEAT_Y + 0.226, 0.40)]},
	"stool": {"seat": [Vector3(-0.20, SEAT_Y - 0.20, 0.74), Vector3(0.20, SEAT_Y + 0.20, 0.80)],
			"column": [Vector3(-0.045, SEAT_Y - 0.045, 0.0), Vector3(0.045, SEAT_Y + 0.045, 0.74)]},
}

const CHAIN_BLEND := 0.3
const CLOTH_CLEAR := 0.014
const PAD_CLEAR := 0.004
const KNUCKLE := 0.09     # m from the wrist to the knuckles of jointed fingers (a skin's "fingers2" bones)

var REST := {}          # bone -> its rest matrix (armature space)
var PARENT := {}        # bone -> its parent ("" for none)
var TABLE := {}         # bones.gd's rest table
var ORDER := PackedStringArray()
var EXTRA := {}         # a skin's extra bones (cloth chains...)
var GUN_FOLD := {}
var POD := {}
var GUN_HAND_R := Vector3(0.0, 0.0, 0.0)
var GUN_HAND_L := Vector3(0.0, 0.30, 0.0)
var tail_solver := Callable()
var CLOTH_PART := "Coat"
var CLOTH_LEGS := Vector3(0.10, 0.09, 0.06)
var CLOTH_PELVIS := Vector2(0.075, 0.105)
var skin: Object = null

var _parts := {}
var _samples := {}
var _pad := {}
var _fit := {}          # (fit_pauldron's shift by its exact input: held poses repeat)
var fit_stats := [0, 0, 0, 0]   # (calls, cache hits, fits made, usec)
var _lock := Mutex.new()  # (the caches above, shared by bake_frames_all()'s solves on the worker pool)
var _draped := {}
var _chains := {}
var _rest_inv := {}
var _rest_r := Bones.frame(Vector3(0, 0, 1), Vector3(0, -1, 0))


static func for_skin(s: Object):
	var r = load("res://scripts/world/models/android/rig.gd").new()
	r.skin = s
	r.setup(_sv(s, "EXTRA_BONES", {}), _sv(s, "GUN_FOLD", {}), _sv(s, "POD", {}),
			_sv(s, "GUN_HAND_R", Vector3(0.0, 0.0, 0.0)), _sv(s, "GUN_HAND_L", Vector3(0.0, 0.30, 0.0)))
	if s != null and s.has_method("tail_solver"):
		r.tail_solver = Callable(s, "tail_solver")
	for k in ["CLOTH_PART", "CLOTH_LEGS", "CLOTH_PELVIS"]:
		var v = _sv(s, k, null)
		if v != null:
			r.set(k, v)
	return r


static func _sv(s: Object, key: String, dflt):
	if s == null:
		return dflt
	var v = s.get(key)
	return dflt if v == null else v


func setup(extra: Dictionary = {}, gun_fold: Dictionary = {}, pod: Dictionary = {}, hand_r := Vector3(0.0, 0.0, 0.0),
		hand_l := Vector3(0.0, 0.30, 0.0)) -> void:
	EXTRA = extra
	GUN_FOLD = gun_fold
	POD = pod
	GUN_HAND_R = hand_r
	GUN_HAND_L = hand_l
	TABLE = Bones.rest(extra, gun_fold, pod)
	REST = Bones.matrices(TABLE)
	PARENT = Bones.parents(TABLE)
	ORDER = Bones.order(TABLE)
	_rest_inv.clear()
	for n in REST:
		_rest_inv[n] = (REST[n] as Transform3D).affine_inverse()
	_chains = chains()
	_samples.clear()
	_pad.clear()
	_fit.clear()
	_draped.clear()


func set_part(name: String, data: Dictionary) -> void:
	_parts[name] = data
	_samples.clear()
	_pad.clear()
	_fit.clear()
	_draped.clear()


# ---------------------------------------------------------------- the maths

static func V(side: float, fwd: float, up: float) -> Vector3:
	return Vector3(side, -fwd, up)


static func _rz(deg: float) -> Basis:
	return Basis(Vector3(0, 0, 1), deg_to_rad(deg))


static func _rx(deg: float) -> Basis:
	return Basis(Vector3(1, 0, 0), deg_to_rad(deg))


static func _ry(deg: float) -> Basis:
	return Basis(Vector3(0, 1, 0), deg_to_rad(deg))


static func _m4(r: Basis, t: Vector3) -> Transform3D:
	return Transform3D(r, t)


static func _rot(axis: Vector3, deg: float) -> Basis:
	return Basis(axis.normalized(), deg_to_rad(deg))


static func _slerp_b(a: Basis, b: Basis, t: float) -> Basis:
	return Basis(a.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), t))


static func _two_bone(root: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := target - root
	var dist := d.length()
	var reach := (l1 + l2) * 0.999
	if dist > reach:
		d = d * (reach / dist)
		dist = reach
	if dist < absf(l1 - l2) + 1e-4:
		dist = absf(l1 - l2) + 1e-4
		d = d.normalized() * dist if d.length() > 1e-6 else Vector3(0, 0, -dist)
	var end := root + d
	var n := d.normalized()
	var a := (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
	var h := sqrt(maxf(0.0, l1 * l1 - a * a))
	var p := pole - n * pole.dot(n)
	if p.length() < 1e-5:
		p = Bones.orthogonal(n)
	p = p.normalized()
	return [root + n * a + p * h, end, p]


func _space_point(space: String, p: Vector3, mats: Dictionary) -> Vector3:
	if space == "c":
		var c: Transform3D = mats["chest"]
		return c * Vector3(0, Bones.NECK_Z - Bones.CHEST_Z, 0) + c.basis * Bones.local(p)
	if space == "p":
		var pl: Transform3D = mats["pelvis"]
		return pl.origin + pl.basis * Bones.local(p)
	if space == "tR":
		var t: Transform3D = mats["thigh.R"]
		return t.origin + t.basis * Bones.thigh(p)
	return V(p.x, p.y, p.z)


func _space_dir(space: String, d: Vector3, mats: Dictionary) -> Vector3:
	if space == "c":
		return (mats["chest"] as Transform3D).basis * Bones.local(d)
	if space == "p":
		return (mats["pelvis"] as Transform3D).basis * Bones.local(d)
	if space == "tR":
		return (mats["thigh.R"] as Transform3D).basis * Bones.thigh(d)
	return V(d.x, d.y, d.z)


static func full(pose: Dictionary) -> Dictionary:
	var P := DEFAULT.duplicate()
	P.merge(pose, true)
	return P


# ---------------------------------------------------------------- the solver

func solve(pose: Dictionary, extra := true) -> Dictionary:
	var P := full(pose)
	var mats := {}
	var rest_r := _rest_r
	# The pelvis.
	var pr: Basis = _rz(P["pyaw"]) * rest_r * _rx(P["ppitch"]) * _rz(P["proll"]) * _ry(P["pspin"])
	var pv: Vector3 = P["pelvis"]
	var ppos := Vector3(0, 0, Bones.PELVIS_Z) + V(pv.x, pv.y, pv.z)
	mats["pelvis"] = Transform3D(pr, ppos)
	# Spine and chest: half the twist / lean / bend each.
	var half: Basis = _ry(P["twist"] * 0.5) * _rx(P["lean"] * 0.5) * _rz(-P["bend"] * 0.5)
	var sr := pr * half
	var spos := ppos + pr * Vector3(0, Bones.SPINE_Z - Bones.PELVIS_Z, 0)
	mats["spine"] = Transform3D(sr, spos)
	var cr := sr * half
	var cpos := spos + sr * Vector3(0, Bones.CHEST_Z - Bones.SPINE_Z, 0)
	mats["chest"] = Transform3D(cr, cpos)
	var hy: float = clampf(P["hyaw"] - P["pyaw"] - P["pspin"] - P["twist"], -85.0, 85.0) if P["hfree"] < 0.5 else float(P["hyaw"])
	var hr: Basis = cr * _ry(hy) * _rx(P["hpitch"]) * _rz(P["htilt"])
	mats["head"] = Transform3D(hr, cpos + cr * Vector3(0, Bones.NECK_Z - Bones.CHEST_Z, 0))
	# Legs (before the rifle: holstered, it rides on the right thigh).
	for side in [[1.0, ".L", "L"], [-1.0, ".R", "R"]]:
		var sx: float = side[0]
		var sf: String = side[1]
		var s: String = side[2]
		var hip := ppos + pr * Vector3(Bones.HIP_X * sx, Bones.HIP_Z - Bones.PELVIS_Z, 0)
		var ft: Array = P["foot" + s]
		var space: String = ft[0]
		var p: Vector3 = ft[1]
		var ankle: Vector3
		var base: Basis
		if space == "w":
			ankle = V(p.x, p.y, p.z + Bones.ANKLE_Z)
			base = Basis.IDENTITY
		else:
			ankle = hip + pr * Bones.local(p)
			base = pr * rest_r.inverse()
		var pole := _space_dir("p" if space == "p" else "w", P["knee" + s], mats)
		if space == "w":       # (the knee follows the foot's turn and half the pelvis's)
			pole = _rz(P["fyaw" + s] * sx * 0.7 + P["pyaw"] * 0.5) * pole
		var kb := _two_bone(hip, ankle, Bones.THIGH, Bones.SHIN, pole)
		var knee: Vector3 = kb[0]
		ankle = kb[1]
		var pp: Vector3 = kb[2]
		mats["thigh" + sf] = Transform3D(Bones.frame(knee - hip, pp), hip)
		mats["shin" + sf] = Transform3D(Bones.frame(ankle - knee, pp), knee)
		var fr2: Basis = base * _rz(P["fyaw" + s] * sx) * _rx(P["fpitch" + s]) * Bones.frame(Vector3(0, -1, 0), Vector3(0, 0, 1))
		mats["foot" + sf] = Transform3D(fr2, ankle)
	for name in POD:     # (the hip compartment: riding its thigh, its lid opened by "lid")
		var spec: Dictionary = POD[name]
		var par: String = spec["parent"]
		mats[name] = (mats[par] as Transform3D) * (_rest_inv[par] * REST[name]) * _moves(spec.get("moves", []), P["lid"])
	# The rifle.
	var gun = P["gun"]
	var grip_pts := {}
	if gun != null:
		var space: String = gun[0]
		var gp := _space_point(space, gun[1], mats)
		var gr := Bones.frame(_space_dir(space, gun[2], mats), _space_dir(space, gun[3], mats))
		mats["gun"] = Transform3D(gr, gp)
		_fold_pieces(mats, P["fold"])
		var hands: String = gun[4]
		if hands == "both" or hands == "right":   # ("none": carried - slung on the back, no hand on it)
			grip_pts["R"] = gp + gr * GUN_HAND_R
		if hands == "both":
			grip_pts["L"] = gp + gr * GUN_HAND_L
	else:
		mats["gun"] = Transform3D(Bones.frame(Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3(0, 0, -5.0))   # (out of sight)
		_fold_pieces(mats, 1.0)
	# Arms.
	for side in [[1.0, ".L", "L"], [-1.0, ".R", "R"]]:
		var sx: float = side[0]
		var sf: String = side[1]
		var s: String = side[2]
		var sh := cpos + cr * Vector3(Bones.SHOULDER.x * sx, Bones.SHOULDER.z - Bones.CHEST_Z, -Bones.SHOULDER.y)
		var hd: Array = P["hand" + s]
		var space: String = hd[0]
		var p: Vector3 = hd[1]
		var tgt: Vector3
		if grip_pts.has(s):
			tgt = grip_pts[s]
		else:
			tgt = _space_point(space, p, mats)
		var pole := _space_dir(space, P["elbow" + s], mats)
		var eb := _two_bone(sh, tgt, Bones.UPPER, Bones.FORE, pole)
		var elbow: Vector3 = eb[0]
		var wrist: Vector3 = eb[1]
		var pp: Vector3 = eb[2]
		var ur := Bones.frame(elbow - sh, -pp)
		mats["upper" + sf] = Transform3D(ur, sh)
		var fr_ := Bones.frame(wrist - elbow, -pp)
		mats["fore" + sf] = Transform3D(fr_, elbow)
		var hr_: Basis
		var grip: float
		if grip_pts.has(s):        # (on the rifle: a fist round the grip)
			hr_ = fr_
			grip = 1.0
		else:
			hr_ = fr_ * _rx(P["wrist" + s])
			grip = P["grip" + s]
		mats["hand" + sf] = Transform3D(hr_, wrist)
		mats["fingers" + sf] = Transform3D(hr_ * _rz(-95.0 * grip * sx), wrist + hr_ * Vector3(0, Bones.HAND * 0.55, 0))
		if EXTRA.has("fingers2" + sf):   # (jointed fingers: closing at the knuckles, then at each joint; the thumb over them)
			var hm: Transform3D = mats["hand" + sf]
			var fb: Basis = hr_ * _rz(-66.0 * grip * sx)
			mats["fingers" + sf] = Transform3D(fb, wrist + hr_ * Vector3(0, KNUCKLE, 0) - fb * Vector3(0, KNUCKLE - Bones.HAND * 0.55, 0))
			for q in [["fingers2", "fingers", -78.0], ["fingers3", "fingers2", -52.0]]:
				mats[q[0] + sf] = (mats[q[1] + sf] as Transform3D) * (_rest_inv[q[1] + sf] * REST[q[0] + sf]) * Transform3D(_rz(q[2] * grip * sx), Vector3.ZERO)
			mats["thumb" + sf] = hm * (_rest_inv["hand" + sf] * REST["thumb" + sf]) * Transform3D(_ry(24.0 * grip * sx) * _rx(14.0 * grip), Vector3.ZERO)
			mats["thumb2" + sf] = (mats["thumb" + sf] as Transform3D) * (_rest_inv["thumb" + sf] * REST["thumb2" + sf]) * Transform3D(_rz(-34.0 * grip * sx), Vector3.ZERO)
		# The pauldron: between the chest and the upper arm.
		var rest_p: Basis = cr * rest_r.inverse() * Bones.frame(Vector3(0, 0, -1), Vector3(0, -1, 0))
		mats["pauldron" + sf] = Transform3D(_slerp_b(rest_p, ur, 0.4), sh)
		if extra:                # (kept clear of the chest)
			mats["pauldron" + sf] = fit_pauldron(sf, sx, mats["pauldron" + sf], mats["chest"])
	# A skin's extra bones.
	if extra:
		for name in EXTRA:
			if not mats.has(name):          # (a tail solver may pose a whole chain at its root)
				if tail_solver.is_valid():
					mats[name] = tail_solver.call(name, P, mats, self)
				else:
					var par: String = Bones.entry(EXTRA[name])["parent"]
					mats[name] = (mats[par] as Transform3D) * (_rest_inv[par] * REST[name])
	if P["air"]:
		var up := Transform3D(Basis.IDENTITY, Vector3(0, 0, P["air"]))
		for k in mats:
			mats[k] = up * mats[k]
	return mats


# ---------------------------------------------------------------- the folding rifle

static func fold_k(f: float, span) -> float:
	var a: float = span[0]
	var b: float = span[1]
	var t := clampf((f - a) / (b - a), 0.0, 1.0)
	return t * t * (3 - 2 * t)


static func _moves(moves: Array, f: float, piv := Vector3.ZERO) -> Transform3D:
	var off := piv
	var rot := Basis.IDENTITY
	for m in moves:
		var t := fold_k(f, m["span"])
		if t <= 0.0:
			continue
		if m.get("slide"):
			off = off + (m["slide"] as Vector3) * t
		if m.get("angle"):
			rot = rot * _rot(m["axis"], m["angle"] * t)
	return Transform3D(rot, off)


static func fold_moves(spec: Dictionary) -> Array:
	if spec.has("moves"):
		return spec["moves"]
	var m := {"span": spec["span"]}
	if spec.get("slide"):
		m["slide"] = spec["slide"]
	if spec.get("angle"):
		m["axis"] = spec["axis"]
		m["angle"] = spec["angle"]
	return [m]


func _fold_pieces(mats: Dictionary, f: float) -> void:
	for name in GUN_FOLD:
		var spec: Dictionary = GUN_FOLD[name]
		var par: String = spec.get("parent", "gun")
		var pp: Vector3 = GUN_FOLD[par]["pivot"] if par != "gun" else Vector3.ZERO
		mats[name] = (mats[par] as Transform3D) * _moves(fold_moves(spec), f, (spec["pivot"] as Vector3) - pp)


# ---------------------------------------------------------------- the pauldrons' fit
# A pauldron turns with the arm (part of the way) about the shoulder: turned, its inner end could sink into the chest's
# side. fit_pauldron() slides it out along the chest's side axis just as far as it takes to keep it clear of the
# chest's rigid parts (both ways) - tried out on the merged parts themselves (Torso, Arm.L / Arm.R; their rest shapes).

func _islands(part: Dictionary, keep: PackedFloat32Array) -> Array:
	"""The part's loose parts whose vertices all have keep[i] > 0.99: [[vertex indices], [faces]]."""
	var verts: PackedVector3Array = part["verts"]
	var faces: Array = part["faces"]
	var n := verts.size()
	var parent := PackedInt32Array()
	parent.resize(n)
	for i in n:
		parent[i] = i
	for f in faces:
		var fa: PackedInt32Array = f
		for j in fa.size():
			var a := _find(parent, fa[j])
			var b := _find(parent, fa[(j + 1) % fa.size()])
			if a != b:
				parent[a] = b
	var out := {}
	for i in n:
		var r := _find(parent, i)
		if not out.has(r):
			out[r] = PackedInt32Array()
		out[r].append(i)
	var polys := {}
	for fi in faces.size():
		var r := _find(parent, (faces[fi] as PackedInt32Array)[0])
		if not polys.has(r):
			polys[r] = PackedInt32Array()
		polys[r].append(fi)
	var res := []
	for r in out:
		if not polys.has(r):
			continue
		var ok := true
		for i in out[r]:
			if keep[i] <= 0.99:
				ok = false
				break
		if ok:
			res.append([out[r], polys[r]])
	return res


static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func _newell(verts: PackedVector3Array, f: PackedInt32Array) -> Vector3:
	var n := Vector3.ZERO
	var k := f.size()
	for j in k:
		var a := verts[f[j]]
		var b := verts[f[(j + 1) % k]]
		n.x += (a.y - b.y) * (a.z + b.z)
		n.y += (a.z - b.z) * (a.x + b.x)
		n.z += (a.x - b.x) * (a.y + b.y)
	return n.normalized()


func _solid(part: Dictionary, isl: Array) -> Dictionary:
	"""An island as a solid: its bounding box and its triangles (a, b, c, the polygon's normal - 4 entries each)."""
	var verts: PackedVector3Array = part["verts"]
	var faces: Array = part["faces"]
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in isl[0]:
		lo = lo.min(verts[i])
		hi = hi.max(verts[i])
	var tri := PackedVector3Array()
	for fi in isl[1]:
		var f: PackedInt32Array = faces[fi]
		var nrm := _newell(verts, f)
		for j in range(1, f.size() - 1):
			tri.append(verts[f[0]])
			tri.append(verts[f[j]])
			tri.append(verts[f[j + 1]])
			tri.append(nrm)
	return {"lo": lo, "hi": hi, "tri": tri, "bvh": _bvh(tri)}


const BVH_LEAF := 6


## A bounding volume tree over a solid's triangles (for the nearest-triangle search): node k has the box lo[k]..hi[k]
## and either two children (kid[k] >= 0: kid[k], kid[k] + 1) or a leaf's run ids[start[k] .. + count[k]].
class Bvh extends RefCounted:
	var lo := PackedVector3Array()
	var hi := PackedVector3Array()
	var kid := PackedInt32Array()
	var start := PackedInt32Array()
	var count := PackedInt32Array()
	var ids := PackedInt32Array()
	var cen := PackedVector3Array()

	func _init(tri: PackedVector3Array) -> void:
		var n := tri.size() / 4
		for t in n:
			ids.append(t)
			cen.append((tri[t * 4] + tri[t * 4 + 1] + tri[t * 4 + 2]) / 3.0)
		_slot()
		_fill(tri, 0, 0, n)
		cen = PackedVector3Array()

	func _slot() -> int:
		lo.append(Vector3.ZERO)
		hi.append(Vector3.ZERO)
		kid.append(-1)
		start.append(0)
		count.append(0)
		return kid.size() - 1

	func _fill(tri: PackedVector3Array, me: int, a: int, b: int) -> void:
		var l := Vector3(INF, INF, INF)
		var h := -l
		var cl := l
		var ch := h
		for i in range(a, b):
			var t := ids[i]
			for j in 3:
				l = l.min(tri[t * 4 + j])
				h = h.max(tri[t * 4 + j])
			cl = cl.min(cen[t])
			ch = ch.max(cen[t])
		lo[me] = l
		hi[me] = h
		start[me] = a
		count[me] = b - a
		if b - a <= BVH_LEAF:
			return
		var ext := ch - cl
		var ax := 0 if ext.x >= ext.y and ext.x >= ext.z else (1 if ext.y >= ext.z else 2)
		var run := []
		for i in range(a, b):
			run.append(ids[i])
		var c := cen
		run.sort_custom(func(p, q): return c[p][ax] < c[q][ax] or (c[p][ax] == c[q][ax] and p < q))
		for i in run.size():
			ids[a + i] = run[i]
		var mid := (a + b) / 2
		var k := _slot()
		_slot()
		kid[me] = k
		_fill(tri, k, a, mid)
		_fill(tri, k + 1, mid, b)


static func _bvh(tri: PackedVector3Array) -> Bvh:
	return Bvh.new(tri)


static func _closest_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	return a + ab * (vb * den) + ac * (vc * den)


static func _box_d2(p: Vector3, lo: Vector3, hi: Vector3) -> float:
	var q := p.clamp(lo, hi)
	return p.distance_squared_to(q)


static func _nearest(tri: PackedVector3Array, bvh: Bvh, v: Vector3, cut2 := -1.0) -> Array:
	"""[squared distance, closest point, the polygon's normal] of the triangle nearest v - the lowest-numbered one on a
	tie, as a plain scan in order would find. With cut2 >= 0 it may stop at the first triangle within sqrt(cut2) (its
	answer then only says the nearest is no farther)."""
	var nlo := bvh.lo
	var nhi := bvh.hi
	var kid := bvh.kid
	var st := bvh.start
	var cnt := bvh.count
	var ids := bvh.ids
	var bd := INF
	var bi := -1
	var bl := Vector3.ZERO
	var stack := PackedInt32Array([0])
	var sn := 1
	while sn > 0:
		sn -= 1
		var nd := stack[sn]
		if _box_d2(v, nlo[nd], nhi[nd]) > bd:
			continue
		var k := kid[nd]
		if k >= 0:
			if stack.size() < sn + 2:
				stack.resize(sn + 8)
			if _box_d2(v, nlo[k], nhi[k]) <= _box_d2(v, nlo[k + 1], nhi[k + 1]):   # (the nearer child popped first)
				stack[sn] = k + 1
				stack[sn + 1] = k
			else:
				stack[sn] = k
				stack[sn + 1] = k + 1
			sn += 2
			continue
		for i in range(st[nd], st[nd] + cnt[nd]):
			var t := ids[i]
			var q := _closest_tri(v, tri[t * 4], tri[t * 4 + 1], tri[t * 4 + 2])
			var d := v.distance_squared_to(q)
			if d < bd or (d == bd and t < bi):
				bd = d
				bi = t
				bl = q
				if d <= cut2:
					return [bd, bl, tri[bi * 4 + 3]]
	if bi < 0:
		return [INF, Vector3.ZERO, Vector3.ZERO]
	return [bd, bl, tri[bi * 4 + 3]]


static func _depth(solids: Array, pts: PackedVector3Array) -> float:
	"""The deepest any of the points is inside any of the solids (m). A point inside a solid is no deeper than it is
	inside the solid's box: the points are tried deepest-in-the-box first, and the rest skipped once none can beat the
	deepest found - and a point's search stops at the first triangle as near as that (the same maximum, exactly)."""
	var best := 0.0
	for s in solids:
		var lo: Vector3 = s["lo"]
		var hi: Vector3 = s["hi"]
		var tri: PackedVector3Array = s["tri"]
		var bvh: Bvh = s["bvh"]
		var cand := []
		for i in pts.size():
			var v := pts[i]
			if not (v.x > lo.x and v.y > lo.y and v.z > lo.z and v.x < hi.x and v.y < hi.y and v.z < hi.z):
				continue
			var a := (v - lo).min(hi - v)
			var room := minf(a.x, minf(a.y, a.z))
			if room > best:
				cand.append(Vector2(room, i))
		cand.sort_custom(func(p, q): return p.x > q.x)
		for c in cand:
			if c.x <= best:
				break
			var v := pts[int(c.y)]
			var near := _nearest(tri, bvh, v, best * best)
			var bd: float = near[0]
			if bd < INF and bd > best * best and (v - (near[1] as Vector3)).dot(near[2] as Vector3) < 0:
				var dist := sqrt(bd)
				if dist > best:
					best = dist
	return best


static func _weights(part: Dictionary, bone: String) -> PackedFloat32Array:
	var w: Dictionary = part.get("weights", {})
	if w.has(bone):
		return w[bone]
	var z := PackedFloat32Array()
	z.resize((part["verts"] as PackedVector3Array).size())
	return z


func _pad_data(sf: String):
	_lock.lock()
	var d = _pad[sf] if _pad.has(sf) else _pad_make(sf)
	_lock.unlock()
	return d


func _pad_make(sf: String):
	var torso: Dictionary = _parts.get("ChestFit", _parts.get("Torso", {}))   # (a skin's fit_shapes(), else the parts themselves)
	var part: Dictionary = _parts.get("PadFit" + sf, _parts.get("Arm" + sf, {}))
	var data = null
	if not torso.is_empty() and not part.is_empty() and (part.get("weights", {}) as Dictionary).has("pauldron" + sf):
		var pco: PackedVector3Array = part["verts"]
		var tco: PackedVector3Array = torso["verts"]
		var pw := _weights(part, "pauldron" + sf)
		var cw := _weights(torso, "chest")
		var pad_isl := _islands(part, pw)
		var cloth := {}
		var names: PackedStringArray = torso.get("mat_names", PackedStringArray())
		for k in names.size():
			var lname := names[k].to_lower()
			if "coat" in lname or "cloth" in lname or "cape" in lname:
				cloth[k] = true
		var chest_isl := _islands(torso, cw)
		var hard := []
		var soft := []
		var fmat: PackedInt32Array = torso.get("face_mat", PackedInt32Array())
		for isl in chest_isl:
			var f0: int = isl[1][0]
			if fmat.size() > f0 and cloth.has(fmat[f0]):
				soft.append(isl)
			else:
				hard.append(isl)
		if not soft.is_empty():   # (what's laid on the cloth - studs, piping - goes with it: a pauldron sits over a coat)
			var ct := []
			for isl in soft:
				ct.append(_solid(torso, isl))
			var keep := []
			for isl in hard:
				var c := Vector3.ZERO
				for i in isl[0]:
					c += tco[i]
				c /= float((isl[0] as PackedInt32Array).size())
				var bd := INF
				for s in ct:
					var tri: PackedVector3Array = s["tri"]
					var k := 0
					while k < tri.size():
						bd = minf(bd, c.distance_squared_to(_closest_tri(c, tri[k], tri[k + 1], tri[k + 2])))
						k += 4
				if bd == INF or sqrt(bd) > 0.025:
					keep.append(isl)
			hard = keep
		var pv := {}
		for isl in pad_isl:
			for i in isl[0]:
				pv[i] = true
		if not pv.is_empty() and not hard.is_empty():
			var pad_pts := PackedVector3Array()
			var lo := Vector3(INF, INF, INF)
			var hi := -lo
			var ks: Array = pv.keys()
			ks.sort()
			for i in ks:
				pad_pts.append(pco[i])
				lo = lo.min(pco[i])
				hi = hi.max(pco[i])
			lo -= Vector3(0.06, 0.06, 0.06)
			hi += Vector3(0.06, 0.06, 0.06)
			var hv := {}
			for isl in hard:
				for i in isl[0]:
					hv[i] = true
			var hk: Array = hv.keys()
			hk.sort()
			var chest_pts := PackedVector3Array()
			for i in hk:
				var t := tco[i]
				if t.x > lo.x and t.y > lo.y and t.z > lo.z and t.x < hi.x and t.y < hi.y and t.z < hi.z:
					chest_pts.append(t)
			var pads := []
			for isl in pad_isl:
				pads.append(_solid(part, isl))
			var chests := []
			for isl in hard:
				var s := _solid(torso, isl)
				var shi: Vector3 = s["hi"]
				var slo: Vector3 = s["lo"]
				if shi.x > lo.x and shi.y > lo.y and shi.z > lo.z and slo.x < hi.x and slo.y < hi.y and slo.z < hi.z:
					chests.append(s)
			data = {"pad_pts": pad_pts, "pad": pads, "chest_pts": chest_pts, "chest": chests}
	_pad[sf] = data
	return data


static func _xform_pts(x: Transform3D, pts: PackedVector3Array) -> PackedVector3Array:
	return x * pts


func fit_pauldron(sf: String, sx: float, m: Transform3D, chest: Transform3D) -> Transform3D:
	"""The pauldron's matrix m slid out along the chest's side axis till it's clear of the chest (PAD_CLEAR). Under
	thread-safe (bake_frames_all() solves poses side by side): its cache is locked."""
	var d = _pad_data(sf)
	if d == null:
		return m
	var to_chest: Transform3D = REST["chest"] * chest.affine_inverse()       # (posed -> the chest's rest place)
	var x0: Transform3D = to_chest * m * _rest_inv["pauldron" + sf]          # (the pad's rest shape -> the chest's rest place)
	var key := var_to_bytes([sf, x0])
	_lock.lock()
	fit_stats[0] += 1
	var hit = _fit.get(key)
	if hit != null:
		fit_stats[1] += 1
	_lock.unlock()
	if hit != null:
		return _fitted(hit, sx, m, chest, to_chest)
	var t0 := Time.get_ticks_usec()
	var shift := _shift_of(d, sx, x0)
	_lock.lock()
	_fit[key] = shift
	fit_stats[2] += 1
	fit_stats[3] += Time.get_ticks_usec() - t0
	_lock.unlock()
	return _fitted(shift, sx, m, chest, to_chest)


func _fitted(shift: float, sx: float, m: Transform3D, chest: Transform3D, to_chest: Transform3D) -> Transform3D:
	if shift == 0.0:
		return m
	return chest * _rest_inv["chest"] * Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, 0.0) * shift) * to_chest * m


static func _shift_of(d: Dictionary, sx: float, x0: Transform3D) -> float:
	"""How far out the pad (placed by x0) slides to clear the chest - a pure function of its input (thread-safe: it
	only reads d)."""
	var lat := Vector3(sx, 0.0, 0.0)
	var shift := 0.0
	for _it in 5:
		var x := Transform3D(Basis.IDENTITY, lat * shift) * x0
		var pp := _xform_pts(x, d["pad_pts"])
		var cp := _xform_pts(x.affine_inverse(), d["chest_pts"])
		var dep := maxf(_depth(d["chest"], pp), _depth(d["pad"], cp))
		if dep <= 1e-5:
			break
		shift += dep + PAD_CLEAR
	return shift


# ---------------------------------------------------------------- cloth chains (coat tails)

func chains() -> Dictionary:
	"""{root: [its segments' bone names, from the top]} of the skin's extra bones."""
	var out := {}
	for name in EXTRA:
		var k := 2
		var names := [name]
		while EXTRA.has("%s.%d" % [name, k]):
			names.append("%s.%d" % [name, k])
			k += 1
		if names.size() > 1:
			out[name] = names
	return out


static func chain_weights(s: float, lengths: Array) -> PackedFloat32Array:
	"""Each segment's weight for a point s (m) down a chain of `lengths`: smooth across the joints."""
	var w := PackedFloat32Array()
	w.resize(lengths.size())
	var j := 0.0
	var lo := 1.0
	for k in lengths.size() - 1:
		j += lengths[k]
		var b: float = CHAIN_BLEND * minf(lengths[k], lengths[k + 1])
		var t := clampf((s - (j - b)) / (2 * b), 0.0, 1.0)
		t = t * t * (3 - 2 * t)
		w[k] = lo * (1.0 - t)
		lo *= t
	w[lengths.size() - 1] = lo
	return w


func _chain_samples(root: String, names: Array) -> Array:
	"""Points of the chain's cloth at rest (armature space; at most ~1500-3000) and their weights on its segments
	(a PackedFloat32Array, len(names) a point)."""
	_lock.lock()
	var smp: Array = _samples[root] if _samples.has(root) else _samples_make(root, names)
	_lock.unlock()
	return smp


func _samples_make(root: String, names: Array) -> Array:
	var part: Dictionary = _parts.get(CLOTH_PART, {})
	var pts := PackedVector3Array()
	var ws := PackedFloat32Array()
	var nn := names.size()
	if not part.is_empty():
		var verts: PackedVector3Array = part["verts"]
		var cols := []
		for n in names:
			cols.append(_weights(part, n))
		for i in verts.size():
			var tot := 0.0
			for k in nn:
				tot += (cols[k] as PackedFloat32Array)[i]
			if tot > 0.5:
				pts.append(verts[i])
				for k in nn:
					ws.append((cols[k] as PackedFloat32Array)[i] / tot)
	var step := maxi(1, pts.size() / 1500)
	var sp := PackedVector3Array()
	var sw := PackedFloat32Array()
	var i := 0
	while i < pts.size():
		sp.append(pts[i])
		for k in nn:
			sw.append(ws[i * nn + k])
		i += step
	_samples[root] = [sp, sw]
	return _samples[root]


func cloth_proxies(P: Dictionary, mats: Dictionary) -> Array:
	"""What the cloth keeps off: capsules [a, b, r] - the legs, the pelvis - and boxes [lo, hi] - a seat's."""
	var caps := []
	for sf in [".L", ".R"]:
		var hip: Vector3 = (mats["thigh" + sf] as Transform3D).origin
		var knee: Vector3 = (mats["shin" + sf] as Transform3D).origin
		var ft: Transform3D = mats["foot" + sf]
		var toe := ft.origin + ft.basis * Vector3(0, Bones.FOOT * 0.8, 0)
		caps.append([hip, knee, CLOTH_LEGS.x])
		caps.append([knee, ft.origin, CLOTH_LEGS.y])
		caps.append([ft.origin, toe, CLOTH_LEGS.z])
	var pel: Transform3D = mats["pelvis"]
	caps.append([pel * Vector3(CLOTH_PELVIS.x, -0.01, 0.0), pel * Vector3(-CLOTH_PELVIS.x, -0.01, 0.0), CLOTH_PELVIS.y])
	var boxes: Array = (SEATS.get(P.get("seat", ""), {}) as Dictionary).values()
	return [caps, boxes]


static func _pen(p: Vector3, caps: Array, boxes: Array, clear: float) -> float:
	var pen := 0.0
	for c in caps:
		var a: Vector3 = c[0]
		var ab: Vector3 = c[1] - a
		var t := clampf((p - a).dot(ab) / maxf(ab.dot(ab), 1e-9), 0.0, 1.0)
		var d: float = (p - (a + ab * t)).length() - c[2]
		if d < clear:
			pen += (clear - d) * (clear - d)
	for bx in boxes:
		var lo: Vector3 = bx[0]
		var hi: Vector3 = bx[1]
		var q := (p - (lo + hi) * 0.5).abs() - (hi - lo) * 0.5
		var d := q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
		if d < clear:
			pen += (clear - d) * (clear - d)
	if p.z < clear:
		pen += (clear - p.z) * (clear - p.z)
	return pen


static func _near(c: Vector3, r: float, caps: Array, boxes: Array, clear: float) -> bool:
	"""Whether a ball (c, r) comes within `clear` of any proxy or the floor (else its points cost nothing)."""
	if c.z - r < clear:
		return true
	for cp in caps:
		var a: Vector3 = cp[0]
		var ab: Vector3 = cp[1] - a
		var t := clampf((c - a).dot(ab) / maxf(ab.dot(ab), 1e-9), 0.0, 1.0)
		if (c - (a + ab * t)).length() - cp[2] - r < clear:
			return true
	for bx in boxes:
		var lo: Vector3 = bx[0]
		var hi: Vector3 = bx[1]
		var q := (c - (lo + hi) * 0.5).abs() - (hi - lo) * 0.5
		if q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0) - r < clear:
			return true
	return false


static func _turns(pitch: Array, roll: Array, yaw: Array, side: Vector3, fwd: Vector3) -> Array:
	var out := []
	for p in pitch:
		for r in roll:
			for y in yaw:
				var m: Basis = _rz(y) * _rot(-side, p) * _rot(-fwd, r)
				out.append([Vector3(p, r, y), m])
	return out


static func _range(reach: float, step: float) -> Array:
	if reach <= 0:
		return [0.0]
	var out := []
	var v := -reach
	while v < reach + 0.1:
		out.append(v)
		v += step
	return out


func _rkey(vs: Array) -> String:
	var s := ""
	for v in vs:
		if v is Vector3:
			s += "%.4f,%.4f,%.4f;" % [v.x, v.y, v.z]
		elif v is Basis:
			s += "%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f;" % [v.x.x, v.x.y, v.x.z, v.y.x, v.y.y, v.y.z, v.z.x, v.z.y, v.z.z]
		else:
			s += str(v) + ";"
	return s


func drape_chain(root: String, P: Dictionary, mats: Dictionary, head: Vector3, prefs: Array, side: Vector3, fwd: Vector3,
		o: Dictionary = {}) -> Dictionary:
	"""A cloth chain's matrices {bone: Transform3D}: from `head`, each segment turned from its preferred rotation
	(prefs[k]: a Basis - or null: straight on from the segment above) as little as it can while its cloth keeps clear
	of cloth_proxies(). o: reach (Vector3: pitch, roll, yaw - the first segment only - degrees; default 90, 60, 0),
	gather (widths, [1.0]), stiff (1.0), follow (0.0), stretch ([1.0]), down (a Basis or null), sag (0.0), body (1.0) -
	kit.drape_chain's keywords."""
	var reach: Vector3 = o.get("reach", Vector3(90.0, 60.0, 0.0))
	var gather: Array = o.get("gather", [1.0])
	var stiff: float = o.get("stiff", 1.0)
	var follow: float = o.get("follow", 0.0)
	var stretch: Array = o.get("stretch", [1.0])
	var down = o.get("down", null)
	var sag: float = o.get("sag", 0.0)
	var body: float = o.get("body", 1.0)
	var names: Array = _chains[root]
	var prox := cloth_proxies(P, mats)
	var caps := []
	if body > 0.0:
		for c in prox[0]:
			caps.append([c[0], c[1], c[2] * body])
	var boxes: Array = prox[1]
	var kv := [root, head]
	for c in caps:
		kv.append(c[0])
		kv.append(c[1])
	for m in prefs:
		if m != null:
			kv.append(m)
	kv.append_array([prefs.size(), P.get("seat", ""), reach, str(gather), stiff, follow, str(stretch), snappedf(sag, 0.001),
			snappedf(body, 0.001), down if down != null else "none"])
	var key := _rkey(kv)
	_lock.lock()
	var hit = _draped.get(key)      # (a still pose - a seat's - the same frame after frame)
	_lock.unlock()
	if hit != null:
		return (hit as Dictionary).duplicate()
	var smp := _chain_samples(root, names)
	var sp: PackedVector3Array = smp[0]
	var sw: PackedFloat32Array = smp[1]
	var nn := names.size()
	var npts := sp.size()
	var out := {}
	var fixed := PackedVector3Array()
	fixed.resize(npts)
	var h := head
	var prev = null
	for k in nn:
		var n: String = names[k]
		var pref = prefs[k] if k < prefs.size() and prefs[k] != null else prev
		if (k >= prefs.size() or prefs[k] == null) and down != null and sag > 0:
			pref = _slerp_b(prev, down, sag)
		# (the points this segment moves, as the segments below go straight on with it)
		var q := PackedVector3Array()
		var fx := PackedVector3Array()
		var cw := PackedFloat32Array()
		var ri: Transform3D = _rest_inv[n]
		for i in npts:
			var below := 0.0
			for j in range(k, nn):
				below += sw[i * nn + j]
			var above := 0.0
			for j in range(0, k + 1):
				above += sw[i * nn + j]
			if below > 0.02 and above > 0.02:
				q.append(ri * sp[i])
				fx.append(fixed[i])
				cw.append(below)
		var ln: float = Bones.entry(EXTRA[n])["length"]
		var nq := q.size()
		# (the points in clusters, each a ball: a turn whose ball keeps clear of everything costs nothing there)
		var clusters := _clusters(q, fx, cw)
		var best = null
		var gs := []
		for g in gather:
			for x in ([1.0] if k == 0 else stretch):
				gs.append([g, x])
		for rnd in 3:
			var rng := []
			if rnd == 0:
				for i in 3:
					rng.append(_range(reach[i], 10.0))
			else:
				var step := 10.0 / pow(3.0, rnd)
				var c: Vector3 = best[1]
				for i in 3:
					rng.append([c[i] - step, c[i], c[i] + step] if reach[i] > 0 else [0.0])
			var yaw: Array = rng[2] if k == 0 else [0.0]
			var turns := _turns(rng[0], rng[1], yaw, side, fwd)
			var passes := []
			if gs.size() >= 4 and turns.size() * nq > 20000:
				# (many passes, much to try - a seat's drape: side by side, each from no bound; then taken in order
				# as one after another would have: the same answer)
				passes.resize(gs.size())
				var tlock := Mutex.new()
				var job := func(i: int) -> void:
					var pr := _drape_pass(turns, pref, gs[i][0], gs[i][1], INF, nq, clusters, q, fx, cw, h, caps, boxes,
							stiff, follow, prev)
					tlock.lock()
					passes[i] = pr
					tlock.unlock()
				var gid := WorkerThreadPool.add_group_task(job, gs.size(), -1, false, "android drape")
				WorkerThreadPool.wait_for_group_task_completion(gid)
			for gi in gs.size():
				var g: float = gs[gi][0]
				var sy: float = gs[gi][1]
				var pr: Array = passes[gi] if not passes.is_empty() else _drape_pass(turns, pref, g, sy,
						INF if best == null else float(best[0]) - 1e-9, nq, clusters, q, fx, cw, h, caps, boxes, stiff, follow, prev)
				var bc: float = pr[0]
				var bi: int = pr[1]
				if bi < 0:
					continue
				if best == null or bc < best[0] - 1e-9:
					best = [bc, turns[bi][0], pr[2], g, sy]
		var r: Basis = best[2]
		var m := Transform3D(r, h) * Transform3D(Basis.from_scale(Vector3(best[3], best[4], best[3])), Vector3.ZERO)
		out[n] = m
		var mm: Transform3D = m * _rest_inv[n]
		for i in npts:
			fixed[i] += (mm * sp[i]) * sw[i * nn + k]
		prev = r
		h = h + r * Vector3(0, ln * best[4], 0)
	_lock.lock()
	if _draped.size() > 4000:
		_draped.clear()
	_draped[key] = out.duplicate()
	_lock.unlock()
	return out


## One gather / stretch's pass of drape_chain()'s search over the turns: [best cost, its turn (-1: none under seed),
## its rotation]. Thread-safe (reads only).
static func _drape_pass(turns: Array, pref: Basis, g: float, sy: float, seed: float, nq: int, clusters: Array,
		q: PackedVector3Array, fx: PackedVector3Array, cw: PackedFloat32Array, h: Vector3, caps: Array, boxes: Array,
		stiff: float, follow: float, prev) -> Array:
	var sc := Basis.from_scale(Vector3(g, sy, g))
	# Branch and bound (the same answer as trying every turn): the penetration's part of a turn's cost is
	# never below 0, so a turn whose other parts already reach the best is skipped, the turns tried
	# cheapest first, and a turn's sum over the clusters stopped once it's past the best; ties go to the
	# lower turn (as in order). The pass starts from the best of the passes before (less 1e-9: only a
	# turn that would have replaced it counts).
	var bi := -1
	var bc := seed
	var bR := Basis.IDENTITY
	var nt := turns.size()
	var acs := PackedFloat64Array()
	var fcs := PackedFloat64Array()
	acs.resize(nt)
	fcs.resize(nt)
	var order := []
	for ti in nt:
		var ang: Vector3 = turns[ti][0]
		acs[ti] = stiff * ((ang.x / 30.0) ** 2 + (ang.y / 30.0) ** 2 + (ang.z / 30.0) ** 2) + 6.0 * (1.0 - g) ** 2 \
				+ 3.0 * (1.0 - sy) ** 2
		var fc := 0.0
		if follow > 0 and prev != null:
			var R0: Basis = (turns[ti][1] as Basis) * pref
			var bend := rad_to_deg(acos(clampf(R0.y.dot((prev as Basis).y), -1.0, 1.0)))
			fc = follow * (bend / 30.0) ** 2
		fcs[ti] = fc
		order.append(Vector2(acs[ti] + fc, ti))
	order.sort_custom(func(u, v): return u.x < v.x or (u.x == v.x and u.y < v.y))
	for ov in order:
		var ti: int = int(ov.y)
		var A: float = acs[ti]
		var F: float = fcs[ti]
		var lb: float = (0.0 + A) + F if follow > 0 and prev != null else 0.0 + A
		if lb > bc or (lb == bc and ti > bi):
			if lb > bc:
				break                # (sorted: no turn after this one can do better)
			continue
		var R: Basis = (turns[ti][1] as Basis) * pref
		var cost := 0.0
		var cut := false
		if nq > 0:
			var M := R * sc
			var pen := 0.0
			for cl in clusters:
				var cc: Vector3 = cl[0]
				# (the ball's middle: a point of the cluster's own form - fixed + w (M q + h))
				var mc: Vector3 = M * cc + h
				var mid: Vector3 = cl[3] + mc * cl[4]
				if not _near(mid, cl[1] * maxf(g, sy) * cl[5] + cl[6] + cl[7] * mc.length(), caps, boxes, CLOTH_CLEAR):
					continue
				for i in cl[2]:
					var pt: Vector3 = fx[i] + (M * q[i] + h) * cw[i]
					pen += _pen(pt, caps, boxes, CLOTH_CLEAR)
				var part := 1e4 * pen / maxf(1, nq) * 90.0 + A
				if follow > 0 and prev != null:
					part += F
				if part > bc:
					cut = true
					break
			cost = 1e4 * pen / maxf(1, nq) * 90.0
		if cut:
			continue
		cost += A
		if follow > 0 and prev != null:
			cost += F
		if cost < bc or (cost == bc and ti < bi):
			bc = cost
			bi = ti
			bR = R
	return [bc, bi, bR]


static func _clusters(q: PackedVector3Array, fx: PackedVector3Array, cw: PackedFloat32Array) -> Array:
	# The segment's points in clusters by place (a grid over their rest shape), each [centre (q's), radius (q's),
	# indices, the mean fx, the mean w, the largest w, the largest |fx - mean fx|, the largest |w - mean w|]: for a
	# turn (M, h) every point of a cluster is within the ball round fm + wm (M cc + h) of radius
	# r max(g, sy) wmax + fx slack + w spread |M cc + h| - one that keeps clear of everything costs nothing.
	var n := q.size()
	if n == 0:
		return []
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for p in q:
		lo = lo.min(p)
		hi = hi.max(p)
	var size := (hi - lo).max(Vector3(1e-4, 1e-4, 1e-4))
	var cells := 4
	var groups := {}
	for i in n:
		var c := ((q[i] - lo) / size * cells).floor().clamp(Vector3.ZERO, Vector3(cells - 1, cells - 1, cells - 1))
		var key := int(c.x) + int(c.y) * cells + int(c.z) * cells * cells
		if not groups.has(key):
			groups[key] = PackedInt32Array()
		groups[key].append(i)
	var out := []
	for key in groups:
		var idx: PackedInt32Array = groups[key]
		var cc := Vector3.ZERO
		var fm := Vector3.ZERO
		var wm := 0.0
		for i in idx:
			cc += q[i]
			fm += fx[i]
			wm += cw[i]
		cc /= idx.size()
		fm /= idx.size()
		wm /= idx.size()
		var r := 0.0
		var wmax := 0.0
		var slack := 0.0
		var wspread := 0.0
		for i in idx:
			r = maxf(r, (q[i] - cc).length())
			wmax = maxf(wmax, cw[i])
			slack = maxf(slack, (fx[i] - fm).length())
			wspread = maxf(wspread, absf(cw[i] - wm))
		out.append([cc, r, idx, fm, wm, wmax, slack, wspread])
	return out


# ---------------------------------------------------------------- key poses -> frames

static func _ease(kind: String, t: float) -> float:
	if kind == "l":
		return t
	if kind == "i":       # slow, then fast (winding up into a strike)
		return t * t
	if kind == "o":       # fast, then slow
		return 1 - (1 - t) * (1 - t)
	if kind == "snap":    # nearly there at once
		return 1 - pow(1 - t, 3)
	return t * t * (3 - 2 * t)


static func _lerp(a, b, t: float):
	if a == null or b == null:
		return b if t >= 0.5 else a
	var ta := typeof(a)
	if ta == TYPE_FLOAT or ta == TYPE_INT:
		return a + (b - a) * t
	if ta == TYPE_STRING or ta == TYPE_STRING_NAME:
		return b if t >= 0.5 else a
	if ta == TYPE_VECTOR3:
		return a + (b - a) * t
	if ta == TYPE_ARRAY:
		if a.size() and a[0] is String:       # (space, point...)
			if a[0] != b[0]:
				return b if t >= 0.5 else a
			var out := [a[0]]
			for i in range(1, mini(a.size(), b.size())):
				out.append(_lerp(a[i], b[i], t))
			return out
		var o2 := []
		for i in mini(a.size(), b.size()):
			o2.append(_lerp(a[i], b[i], t))
		return o2
	return b


func _gun_world(pose: Dictionary) -> Array:
	"""A full pose's rifle as a root-space one (grip, muzzle way, top way: (left, forward, up))."""
	var g: Transform3D = solve(pose, false)["gun"]
	var w := g.origin
	var y := g.basis.y
	var z := g.basis.z
	return ["w", Vector3(w.x, -w.y, w.z), Vector3(y.x, -y.y, y.z), Vector3(z.x, -z.y, z.z), pose["gun"][4]]


func _to_world(pose: Dictionary, key: String) -> Array:
	"""A hand / foot target of a full pose, as a root-space one."""
	var mats := solve(pose, false)
	var sf := "." + key.right(1)
	if key.begins_with("hand"):
		var w: Vector3 = (mats["hand" + sf] as Transform3D).origin
		return ["w", Vector3(w.x, -w.y, w.z)]
	var w2: Vector3 = (mats["foot" + sf] as Transform3D).origin
	return ["w", Vector3(w2.x, -w2.y, w2.z - Bones.ANKLE_Z)]


func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	"""Between two full poses; targets given in different spaces meet in the root's."""
	var out := {}
	for k in a:
		var x = a[k]
		var y = b.get(k)
		var k4: String = k.left(4)
		if (k4 == "hand" or k4 == "foot") and x is Array and y is Array and x[0] != y[0]:
			x = _to_world(a, k)
			y = _to_world(b, k)
		elif k == "gun" and x != null and y != null and x[0] != y[0]:
			x = _gun_world(a)
			y = _gun_world(b)
		out[k] = _lerp(x, y, t)
	return out


func frames_of(keys: Array) -> Array:
	"""keys: [[frame, pose(, ease)]...] -> a full pose per frame, frame 0 .. the last."""
	var ks := []
	for k in keys:
		ks.append([k[0], full(k[1]), k[2] if k.size() > 2 else "io"])
	var out := []
	for i in ks.size() - 1:
		var f0: int = ks[i][0]
		var p0: Dictionary = ks[i][1]
		var f1: int = ks[i + 1][0]
		var p1: Dictionary = ks[i + 1][1]
		var e1: String = ks[i + 1][2]
		for f in range(f0, f1):
			out.append(blend(p0, p1, _ease(e1, (f - f0) / float(f1 - f0))))
	out.append(ks[-1][1])
	return out


# ---------------------------------------------------------------- poses -> the game's animation

func locals(mats: Dictionary) -> Dictionary:
	"""kit.apply() as the game sees it: each bone's pose against its parent (Godot's bone pose; a root's in the
	game's space). Blender keeps no scale on a bone that isn't an extra one (apply() leaves it 1)."""
	var out := {}
	for name in ORDER:
		var par: String = PARENT[name]
		var loc: Transform3D
		if par != "":
			loc = (mats[par] as Transform3D).affine_inverse() * (mats[name] as Transform3D)
		else:
			loc = Bones.to_godot(mats[name])
		if not EXTRA.has(name):
			loc.basis = loc.basis.orthonormalized()
		out[name] = loc
	return out


func bake_frames(poses: Array) -> Array:
	"""Each pose solved: [{bone: local Transform3D}...] (bake()'s input)."""
	return bake_frames_all([poses])[0]


func bake_frames_all(lists: Array) -> Array:
	"""bake_frames() for several clips' poses at once, solved side by side on the WorkerThreadPool (a pose's solve
	is a pure function of it; the caches it fills - the pauldrons' fits, the draped chains, the parts' samples - are
	locked and give what solving it would): the same numbers as one by one, in a fraction of the time. Each clip's
	first frame goes first (a seat's still drape - the slow one - then made once, not by every frame at once)."""
	var flat := []
	var firsts := []
	var rest := []
	for poses in lists:
		for j in (poses as Array).size():
			(firsts if j == 0 else rest).append(flat.size())
			flat.append(poses[j])
	var res := []                  # (an Array: shared by reference with the jobs)
	res.resize(flat.size())
	if not flat.is_empty():
		res[0] = locals(solve(flat[0]))   # (the first alone: the parts' samples and pad data made once)
		firsts.erase(0)
	for wave in [firsts, rest]:
		if wave.is_empty():
			continue
		var job := func(i: int) -> void:
			var at: int = wave[i]
			var fr := locals(solve(flat[at]))
			_lock.lock()
			res[at] = fr
			_lock.unlock()
		var gid := WorkerThreadPool.add_group_task(job, wave.size(), -1, false, "android poses")
		WorkerThreadPool.wait_for_group_task_completion(gid)
	var out := []
	var at := 0
	for poses in lists:
		out.append(res.slice(at, at + poses.size()))
		at += poses.size()
	return out


func rest_locals() -> Dictionary:
	"""Each bone's rest against its parent, as the game's Skeleton3D has it."""
	var out := {}
	for name in ORDER:
		var par: String = PARENT[name]
		out[name] = _rest_inv[par] * REST[name] if par != "" else Bones.to_godot(REST[name])
	return out


func bake(poses: Array, frames = null, keep = null) -> Animation:
	"""Keys a list of full poses into an Animation (30 fps, linear, from 0 s): a position, rotation (and, for a skin's
	extra bones, scale) track per bone on "Rig/Skeleton3D:<bone>". frames: bake_frames(poses), if already made;
	keep: {"<bone>:p" / ":r" / ":s": true} - only those tracks (the .glb's importer dropped those that never leave
	the rest in any clip: build.gd works that out over every clip)."""
	var fr: Array = frames if frames != null else bake_frames(poses)
	var a := Animation.new()
	var n := fr.size()
	a.length = (n - 1) / float(FPS)
	a.step = 1.0 / FPS
	for name in ORDER:
		var path := NodePath("Rig/Skeleton3D:" + name)
		var kinds := ["p", "r"]
		if EXTRA.has(name):
			kinds.append("s")
		for kind in kinds:
			if keep != null and not keep.has(name + ":" + kind):
				continue
			var vals := []
			var same := true
			for i in n:
				var t: Transform3D = fr[i][name]
				var v
				if kind == "p":
					v = t.origin
				elif kind == "r":
					v = t.basis.get_rotation_quaternion()
				else:
					v = t.basis.get_scale()
				if i > 0:
					if kind == "r":
						var qa: Quaternion = vals[i - 1]
						if qa.dot(v) < 0:
							v = -v
						if not (v as Quaternion).is_equal_approx(vals[0]):
							same = false
					elif not (v as Vector3).is_equal_approx(vals[0]):
						same = false
				vals.append(v)
			var tr: int
			if kind == "p":
				tr = a.add_track(Animation.TYPE_POSITION_3D)
			elif kind == "r":
				tr = a.add_track(Animation.TYPE_ROTATION_3D)
			else:
				tr = a.add_track(Animation.TYPE_SCALE_3D)
			a.track_set_path(tr, path)
			a.track_set_interpolation_type(tr, Animation.INTERPOLATION_LINEAR)
			for i in (1 if same else n):
				if kind == "p":
					a.position_track_insert_key(tr, i / float(FPS), vals[i])
				elif kind == "r":
					a.rotation_track_insert_key(tr, i / float(FPS), vals[i])
				else:
					a.scale_track_insert_key(tr, i / float(FPS), vals[i])
	return a
