extends SkeletonModifier3D
## The automaton's hands closed on what they hold ("HandGrip", EquipRig puts it right after "Equip" - and so before the
## pose is copied for your own eyes, FPCopy: both views get it). The clips bring the wrists near the weapon; this lays
## each palm on its grip - turned to it, the arm reaching (two-bone IK) - and closes the fingers, joint by joint, till
## each touches it, the thumb over the other side. Every weapon says where it's held (HOLDS). Only for hands with jointed
## fingers ("fingers2" bones: the automaton's). Loaded by path (live code).
##
## A hand's own space (its bone's): Y from the wrist to the fingers, Z its thumb's side, the palm facing X (the left's) or
## -X (the right's). A hold is solved once a weapon (_solve, kept in _made): only the IK runs each frame.
## (Godot's own IK isn't used: the contact has to be solved against each weapon's shape anyway, and the reach is one
## _two_bone a hand.)

const IK := "res://scripts/world/player/climb_ik.gd"
const PALM := 0.0190          # m: the palm's face from the hand's line (its pad gives a little)
const KNUCKLE := 0.09         # m: the knuckles from the wrist
const LINKS := [0.043, 0.033, 0.026]          # m: a finger's three bones
const REST_BEND := [6.0, 19.0, 32.0]          # degrees: each bone's lean to the palm as modelled (aut_body.gd)
const FINGER := 0.0080        # m: half a finger's thickness
const THUMB_AT := Vector3(0.022, 0.010, 0.036)                              # (along the hand, out of the palm, thumb side)
const THUMB_DIRS := [Vector3(0.82, 0.22, 0.52), Vector3(0.92, 0.34, 0.18)]  # (its two bones as modelled)
const THUMB_LINKS := [0.036, 0.056]
## Where the clips bring the wrists on the rifle (automaton.gd GUN_HAND_R / _L; the weapon's space): a hand near it holds.
const CLIP_AT := {"R": Vector3(0, -0.075, -0.03), "L": Vector3(0, 0.225, -0.035)}
const NEAR := 0.05            # m: nearer than this to it - holding,
const FAR := 0.17             # further - not (drawing, reloading)

## Each weapon's holds, in its own space (X its right side, Y the barrel / haft, Z its top): "at" the middle of what's
## gripped, "thumb" the way the thumb's side of the hand points (along the grip), "way" the way the fingers set off,
## "along" how far down the hand it lies (m from the wrist), "boxes" what the fingers close on [middle, size, lean about X
## in degrees]; "round": a haft (its radius) - the hand turned round it as the forearm comes; "thumb_way" (optional) the
## thumb laid so (the hand's space, as THUMB_DIRS) instead of closed.
const HOLDS := {
	"rifle": {
		"R": {"at": Vector3(0, -0.014, -0.026), "thumb": Vector3(0, -0.24, 0.97), "way": Vector3(0.12, 0.99, 0), "along": 0.056,
			"boxes": [[Vector3(0, -0.014, -0.026), Vector3(0.038, 0.045, 0.1), -14.0]]},
		"L": {"at": Vector3(0, 0.243, 0.012), "thumb": Vector3(0, 1, 0), "way": Vector3(1, 0, -0.12), "along": 0.058,
			"boxes": [[Vector3(0, 0.24, 0.012), Vector3(0.042, 0.11, 0.05), 0.0]]},
	},
	"marksman_rifle": {
		"R": {"at": Vector3(0, -0.022, -0.032), "thumb": Vector3(0, -0.27, 0.96), "way": Vector3(0.12, 0.99, 0), "along": 0.055,
			"boxes": [[Vector3(0, -0.02, -0.025), Vector3(0.03, 0.036, 0.1), -16.0]]},
		"L": {"at": Vector3(0, 0.243, 0.06), "thumb": Vector3(0, 1, 0), "way": Vector3(1, 0, -0.12), "along": 0.062,
			"boxes": [[Vector3(0, 0.2, 0.06), Vector3(0.04, 0.14, 0.06), 0.0]]},
	},
	"pistol": {
		"R": {"at": Vector3(0, -0.02, -0.026), "thumb": Vector3(0, -0.27, 0.96), "way": Vector3(0.12, 0.99, 0), "along": 0.055,
			"boxes": [[Vector3(0, -0.018, -0.02), Vector3(0.028, 0.034, 0.11), -16.0]]},
		# (the left hand round the right's fingers: the grip with them on it)
		"L": {"at": Vector3(-0.004, -0.006, -0.040), "thumb": Vector3(0, -0.27, 0.96), "way": Vector3(-0.42, 0.9, 0), "along": 0.070,
			"boxes": [[Vector3(-0.004, -0.006, -0.040), Vector3(0.068, 0.074, 0.1), -16.0]], "thumb_way": Vector3(0.93, 0.2, 0.3)},
	},
	"haft": {
		"R": {"at": Vector3(0, 0.01, 0), "thumb": Vector3(0, 1, 0), "way": Vector3(0, 0, -1), "along": 0.060, "round": 0.0205},
	},
}

const EDIT := 3               # (one more when the holds or their solving change: live code - _made outlives a reload)

static var _made := {}


## Put on skeleton `sk` when missing (only hands with jointed fingers), right after what it follows: "Equip", else "Arms".
static func ensure(sk: Node) -> void:
	if not (sk is Skeleton3D) or (sk as Skeleton3D).find_bone("fingers2.R") < 0:
		return
	var me := sk.get_node_or_null("HandGrip")
	if me == null:
		me = load("res://scripts/world/player/hand_grip.gd").new()
		me.name = "HandGrip"
		sk.add_child(me)
	var last := -1
	for nm in ["Arms", "Equip"]:
		var n := sk.get_node_or_null(nm)
		if n:
			last = maxi(last, n.get_index())
	var i := me.get_index()
	if i < last:
		sk.move_child(me, last)
	elif i > last + 1:
		sk.move_child(me, last + 1)


## The hold set of weapon kind `kind` ("" - the rifle merged on the body).
static func set_of(kind: String, melee := false) -> String:
	if melee:
		return "haft"
	if HOLDS.has(kind):
		return kind
	return "pistol" if kind.ends_with("pistol") else "rifle"


func _process_modification_with_delta(_delta: float) -> void:
	_pose()


func _process_modification() -> void:
	_pose()


func _pose() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var gb := sk.find_bone("gun")
	if gb < 0:
		return
	var eq: Node = sk.get_node_or_null("Equip")
	var kind := str(eq.get("weapon")) if eq else ""
	var blade: bool = eq != null and bool(eq.get("melee"))
	var gun := sk.get_bone_global_pose(gb)
	var size := gun.basis.get_scale().x
	var al: Node = sk.get_node_or_null("Arms")
	if al != null and bool(al.get_meta("fp_hide", false)):   # (through your own eyes the body's gun is shrunk to nothing: as big as drawn)
		size = float(al.get_meta("gun_scale", 1.0))
	gun = Transform3D(gun.basis.orthonormalized(), gun.origin)
	var holds: Dictionary = HOLDS[set_of(kind, blade)]
	for side: String in holds:
		var h := sk.find_bone("hand." + side)
		if h < 0:
			continue
		var k := 0.0
		if blade:
			k = smoothstep(0.0, 1.0, float(eq.get("hand_k")))
		else:
			var off := sk.get_bone_global_pose(h).origin.distance_to(gun * (CLIP_AT[side] as Vector3))
			k = (1.0 - smoothstep(NEAR, FAR, off)) * smoothstep(0.5, 0.95, size)
			if eq != null:
				k *= 1.0 - float(eq.get("back_k"))
		if k > 0.001:
			_hold(sk, side, h, gun, set_of(kind, blade), k)


## Hand `side` (bone h) laid on its hold of the weapon at `gun`, `k` of the way from the clip's pose.
static func _hold(sk: Skeleton3D, side: String, h: int, gun: Transform3D, what: String, k: float) -> void:
	var a := sk.find_bone("upper." + side)
	var f := sk.find_bone("fore." + side)
	if a < 0 or f < 0:
		return
	var was := sk.get_bone_global_pose(h)
	var want := hand_on(what, side, gun, was.origin - sk.get_bone_global_pose(f).origin)
	var q := was.basis.get_rotation_quaternion().slerp(want.basis.get_rotation_quaternion(), k)
	load(IK)._two_bone(sk, a, f, h, was.origin.lerp(want.origin, k))
	sk.set_bone_global_pose(h, Transform3D(Basis(q), sk.get_bone_global_pose(h).origin))
	close(sk, side, what, k)


## Where hand `side` lies, holding the weapon at `gun` (its bone's place, no scale): the forearm coming along `fore`
## (a round haft: the hand turned about it so the wrist bends least).
static func hand_on(what: String, side: String, gun: Transform3D, fore: Vector3) -> Transform3D:
	var s := solved(what, side)
	var on: Transform3D = s["hand"]
	if s["round"]:
		var spec: Dictionary = HOLDS[what][side]
		var ax: Vector3 = (spec["thumb"] as Vector3).normalized()
		var dir := (gun.basis.inverse() * fore).normalized()
		var flat := dir - ax * dir.dot(ax)
		if flat.length() > 0.05:
			var turn := Basis(ax, on.basis.y.signed_angle_to(flat.normalized(), ax))
			var c: Vector3 = spec["at"]
			on = Transform3D(turn * on.basis, c + turn * (on.origin - c))
	var want := gun * on
	want.basis = want.basis.orthonormalized()
	return want


## The fingers and thumb of hand `side` closed as they hold set `what`, `k` of the way.
static func close(sk: Skeleton3D, side: String, what: String, k := 1.0) -> void:
	var s := solved(what, side)
	for n: String in s["joints"]:
		var b := sk.find_bone(n + "." + side)
		if b >= 0:
			var j: Transform3D = s["joints"][n]
			sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(j.basis.get_rotation_quaternion(), k))
			sk.set_bone_pose_position(b, sk.get_bone_pose_position(b).lerp(j.origin, k))


## Hold `side` of set `what`, solved: {"hand": the hand in the weapon's space, "joints": each finger bone's pose, "round"}.
static func solved(what: String, side: String) -> Dictionary:
	var key := what + side + str(EDIT)
	if not _made.has(key):
		_made[key] = _solve(HOLDS[what][side], 1.0 if side == "L" else -1.0)
	return _made[key]


static func _solve(s: Dictionary, sx: float) -> Dictionary:
	var t := (s["thumb"] as Vector3).normalized()
	var d: Vector3 = s["way"]
	d = (d - t * d.dot(t)).normalized()
	var n := d.cross(t) * sx            # (out of the palm)
	var at: Vector3 = s["at"]
	# What's gripped, as outlines across the grip: x along the hand, y out of the palm.
	var shapes: Array = []
	if s.has("round"):
		var ring := PackedVector2Array()
		for i in 20:
			ring.append(Vector2.from_angle(TAU * i / 20.0) * float(s["round"]))
		shapes.append(ring)
	for bx: Array in s.get("boxes", []):
		var r := Basis(Vector3(1, 0, 0), deg_to_rad(bx[2]))
		var pts := PackedVector2Array()
		for i in 8:
			var c := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1) * 0.5 * (bx[1] as Vector3)
			var p: Vector3 = (bx[0] as Vector3) + r * c - at
			p -= t * p.dot(t) * 1.0
			pts.append(Vector2(p.dot(d), p.dot(n)))
		shapes.append(Geometry2D.convex_hull(pts))
	var low := INF
	for sh: PackedVector2Array in shapes:
		for p in sh:
			low = minf(low, p.y)
	var mid := Vector2(float(s["along"]), PALM - low)   # (the grip's middle in the hand: lying on the palm)
	for i in shapes.size():
		var moved := PackedVector2Array()
		for p: Vector2 in shapes[i]:
			moved.append(p + mid)
		shapes[i] = moved
	var out := {"round": s.has("round"), "joints": {}}
	out["hand"] = Transform3D(Basis(n * sx, d, t), at - d * mid.x - n * mid.y)
	# The fingers: each bone turned in from the one before it till it touches.
	var p := Vector2(KNUCKLE, 0.0)
	var turn := 0.0
	var angs: Array[float] = []
	for i in 3:
		var a0: float = -8.0 if i == 0 else angs[i - 1]
		var ang := a0
		while ang < a0 + (95.0 if i else 110.0) and not _touches(shapes, p, p + Vector2.from_angle(deg_to_rad(ang + 1.0)) * LINKS[i], FINGER, i > 0):
			ang += 1.0
		angs.append(ang)
		p += Vector2.from_angle(deg_to_rad(ang)) * LINKS[i]
	var rest := _rests(sx)
	for i in 3:
		var nm: String = ["fingers", "fingers2", "fingers3"][i]
		var bend: float = angs[i] - REST_BEND[i] - turn
		turn = angs[i] - REST_BEND[i]
		var b := Basis(Vector3(0, 0, 1), deg_to_rad(-bend * sx))
		var o: Vector3 = rest[nm]
		if i == 0:   # (turned at the knuckles, not at the bone's head)
			var kn := Vector3(0, KNUCKLE, 0)
			o = kn - b * (kn - o)
		out["joints"][nm] = Transform3D(b, o)
	# The thumb: from straight out of the palm down over the grip till it touches - or laid as the hold says.
	var tp := Vector2(THUMB_AT.x, THUMB_AT.y)
	var was := Basis.IDENTITY
	for i in 2:
		var to: Vector3
		if s.has("thumb_way"):
			to = s["thumb_way"]
		else:
			var ang := 105.0
			while ang > 5.0 and not _touches(shapes, tp, tp + Vector2.from_angle(deg_to_rad(ang - 1.0)) * THUMB_LINKS[i] * 0.94, FINGER):
				ang -= 1.0
			var v := Vector2.from_angle(deg_to_rad(ang))
			to = Vector3(v.x, v.y, 0.36 if i == 0 else 0.05)
			tp += v * THUMB_LINKS[i] * 0.94
		var q := Basis(Quaternion(_in_hand(THUMB_DIRS[i], sx).normalized(), _in_hand(to, sx).normalized()))
		var nm: String = ["thumb", "thumb2"][i]
		out["joints"][nm] = Transform3D(was.inverse() * q, rest[nm])
		was = q
	return out


## (along the hand, out of the palm, thumb side) -> the hand bone's space.
static func _in_hand(v: Vector3, sx: float) -> Vector3:
	return Vector3(v.y * sx, v.x, v.z)


## Each finger bone's place in its parent's space at rest (automaton.gd _JOINTS, bones.gd).
static func _rests(sx: float) -> Dictionary:
	var f := Vector3(0, float(load("res://scripts/world/models/android/bones.gd").HAND) * 0.55, 0)
	var f2 := Vector3(0.0055 * sx, 0.1328, 0)
	var f3 := Vector3(0.0162 * sx, 0.1640, 0)
	var t1 := Vector3(0.010 * sx, 0.022, 0.036)
	var t2 := Vector3(0.0179 * sx, 0.0515, 0.0547)
	return {"fingers": f, "fingers2": f2 - f, "fingers3": f3 - f2, "thumb": t1, "thumb2": t2 - t1}


## Whether the bone a-b, `w` thick either side, touches one of the outlines (`on`: its near end already lies on it - only
## the rest of it is looked at, or it could never bend on round a corner).
static func _touches(shapes: Array, a: Vector2, b: Vector2, w: float, on := false) -> bool:
	for sh: PackedVector2Array in shapes:
		for i in range(3 if on else 0, 9):
			var p := a.lerp(b, i / 8.0)
			if Geometry2D.is_point_in_polygon(p, sh):
				return true
			for j in sh.size():
				if Geometry2D.get_closest_point_to_segment(p, sh[j], sh[(j + 1) % sh.size()]).distance_to(p) < w:
					return true
	return false
