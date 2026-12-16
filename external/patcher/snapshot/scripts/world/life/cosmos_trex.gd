extends RefCounted
## The tyrannosaur (CosmosFauna "trex", kind "model": "trex") - the forest worlds' terror: the look's model
## (scripts/world/looks/trex_look.gd - 12.2 m long, real size, a metre a unit) as ONE skinned mesh shared by them all (made
## on a worker; DinoKit: every cage point bound to its bones, the stripes and scales laid out in the rest shape), on a
## 24-bone skeleton each animal poses with its own Rig:
##  - hips (the root) > spine > chest > two neck bones > head > jaw; five tail bones; each leg its thigh, shin, foot (the
##    long metatarsus) and toes; each little arm its upper and fore part. The lower jaw hinges under the skull, its skin
##    behind the hinge the cheek's.
##  - Rig.step() moves it on two legs, half a stride apart: each foot planted by its toes (IK - no sliding), the heel
##    rising as the leg passes behind, the foot folded through its swing and set down again; the hips riding and rolling
##    over the standing leg, the tail swinging against the stride, the head held steady. A run: longer strides, the body
##    levelled forward, the jaw parted. Standing: it looks round, tests the air and the ground, scrapes a foot, rests on a
##    hip. Upset: the head low, the jaw parted, the tail stiff.
##  - Its moves (each a call, its blow landing HIT[move] seconds in): call_out() - the roar; attack(low) - the lunging
##    bite (low: 0 at its own head's height .. 1 down at a man's); shake_prey() - what's in its jaws worried from side to
##    side and thrown; stomp(side) - a foot raised and brought down; tail_whip(side) - the hips thrown round, the tail
##    following as a whip. strike(move, low, side) calls them by name; busy() while one runs.
## Model space: metres, y up from the ground, forward -Z, its right +X - the look's own.
## The same calls as the fox's, the mammoth's and the triceratops's kits (CosmosCreature drives them alike): start /
## is_ready / mesh / current / skin / skeleton / material / rig / ray_hit. No class_name (loaded by path - live code).

const KIT := preload("res://scripts/world/life/dino_kit.gd")
const LOOK := "res://scripts/world/looks/trex_look.gd"
const Z0 := 5.3   # (the look's: s = z + Z0, metres back from the snout's tip)

## The bones: [name, parent, rest place]. The legs stand as the look sculpts them - in mid-stride, the right one forward.
const BONES := [
	["hips", -1, Vector3(0, 3.45, 0.15)],
	["spine", 0, Vector3(0, 3.50, -0.80)],
	["chest", 1, Vector3(0, 3.55, -1.80)],
	["neck1", 2, Vector3(0, 3.85, -2.50)],
	["neck2", 3, Vector3(0, 4.05, -3.00)],
	["head", 4, Vector3(0, 4.20, -3.40)],
	["jaw", 5, Vector3(0, 3.86, -3.72)],
	["tail1", 0, Vector3(0, 3.25, 1.20)],
	["tail2", 7, Vector3(0, 3.28, 2.30)],
	["tail3", 8, Vector3(0, 3.33, 3.40)],
	["tail4", 9, Vector3(0, 3.45, 4.50)],
	["tail5", 10, Vector3(0, 3.50, 5.60)],
	["l_up", 0, Vector3(-0.76, 3.35, 0.15)],
	["l_low", 12, Vector3(-0.75, 2.150, -0.101)],
	["l_foot", 13, Vector3(-0.72, 1.27, 0.74)],
	["l_toe", 14, Vector3(-0.72, 0.25, 0.67)],
	["r_up", 0, Vector3(0.76, 3.35, 0.15)],
	["r_low", 16, Vector3(0.75, 2.430, -0.661)],
	["r_foot", 17, Vector3(0.72, 1.27, -0.30)],
	["r_toe", 18, Vector3(0.72, 0.25, -0.37)],
	["arm_l", 2, Vector3(-0.55, 3.02, -2.37)],
	["fore_l", 20, Vector3(-0.75, 2.70, -2.16)],
	["arm_r", 2, Vector3(0.55, 3.02, -2.37)],
	["fore_r", 22, Vector3(0.75, 2.70, -2.16)],
]
enum { HIPS, SPINE, CHEST, NECK1, NECK2, HEAD, JAW, TAIL1, TAIL2, TAIL3, TAIL4, TAIL5,
	L_UP, L_LOW, L_FOOT, L_TOE, R_UP, R_LOW, R_FOOT, R_TOE, ARM_L, FORE_L, ARM_R, FORE_R }
## The body's bones along it: [bone, from s] - each to the next one's `from` (a bone before the hips holds the skin ahead
## of its joint, one behind them the skin after it).
const SPANS := [[HEAD, 0.0], [NECK2, 1.90], [NECK1, 2.30], [CHEST, 2.80], [SPINE, 3.50], [HIPS, 4.50], [TAIL1, 6.50],
	[TAIL2, 7.60], [TAIL3, 8.70], [TAIL4, 9.80], [TAIL5, 10.90]]
const LEGS := {"part:leg_l": L_UP, "part:leg_r": R_UP}
const ARMS := {"part:arm_l": ARM_L, "part:arm_r": ARM_R}
## Its bulk for the camera, the walker and shots (model metres): the body, the head, the tail - [centre, radii].
const BULK := [[Vector3(0, 3.2, -1.0), Vector3(1.05, 1.15, 2.7)], [Vector3(0, 4.15, -4.2), Vector3(0.65, 0.65, 1.3)],
	[Vector3(0, 3.35, 3.4), Vector3(0.55, 0.55, 3.0)]]
const REACH := 4.2        # (m: how near a blow or a shot finds it)
const CAM_REACH := 7.0    # (m: the camera looks for its bulk this near)
const BITE_AT := 5.7      # (m from its middle: where its jaws close - the snout 5.3 m ahead, the lunge a little more)
const LEVEL := 1          # (the mesh's subdivision: 8 triangles a cage quad)
## When each move's blow lands (s after its call) and how long it runs.
const HIT := {"bite": 0.42, "shake": 0.25, "stomp": 0.62, "tail": 0.58, "roar": 0.8}
const LASTS := {"bite": 1.0, "shake": 1.7, "stomp": 1.3, "tail": 1.4, "roar": 3.0}
## Its moves for the editors (Morpheas's buttons, the Animation editor's clips): [the rig's method, its name, seconds].
const MOVES := [["call_out", "Roar", 3.0], ["attack", "Bite", 1.0], ["attack_low", "Bite low", 1.0], ["shake_prey", "Shake prey", 1.7],
	["stomp", "Stomp", 1.3], ["tail_whip", "Tail whip", 1.4]]

static var _mesh: ArrayMesh
static var _skin: Skin
static var _task := -1
static var _res := {}
static var _seen := 0      # (the look file's time the mesh was made from)
static var _check := 0     # (ticks: when the look file is next looked at)
static var _due := 0       # (ticks: a changed look built again then - after the game reloaded its script)
## What the last build made (the tests read it).
static var made := {}


static func start() -> void:
	if _mesh != null or _task >= 0:
		return
	_seen = FileAccess.get_modified_time(LOOK)
	_res = {}
	# (the look's script loaded here, on the main thread: a worker loading one while the main thread waits for it
	# never comes back)
	_task = WorkerThreadPool.add_task(_work.bind(_res, load(LOOK)), false, "tyrannosaur mesh")


static func _work(res: Dictionary, look: Script) -> void:
	res.merge(KIT.build(look, BONES, bones_of, LEVEL))


static func is_ready() -> bool:
	return _mesh != null or (_task >= 0 and WorkerThreadPool.is_task_completed(_task))


static func mesh() -> ArrayMesh:
	if _mesh == null:
		start()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_mesh = _res["mesh"]
		_mesh.custom_aabb = AABB(Vector3(-5.0, -0.8, -8.5), Vector3(10.0, 9.0, 17.0))   # (the head thrown up, the tail whipped round)
		made = {"tris": _res["tris"], "verts": _res["verts"], "objects": _res["objects"], "build_ms": _res["ms"], "surfaces": _mesh.get_surface_count()}
		_res = {}
	return _mesh


## (Live code) The mesh as the look makes it now, for an animal already standing: null while a changed look is being
## made again (the look file's time looked at once a second; built a moment after it changes - the game reloads the
## script first).
static func current() -> ArrayMesh:
	var now := Time.get_ticks_msec()
	if _mesh != null and now >= _check:
		_check = now + 1000
		if FileAccess.get_modified_time(LOOK) != _seen and _due == 0:
			_due = now + 1500
	if _due != 0 and now >= _due:
		_due = 0
		_mesh = null
		start()
	if _mesh == null and _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
		return null
	return mesh()


static func skin() -> Skin:
	if _skin == null:
		_skin = KIT.skin(BONES)
	return _skin


static func skeleton() -> Skeleton3D:
	return KIT.skeleton(BONES)


## (c1 / c2: the species' colours - unused: its skin is the look's own materials, creature.trex_*.)
static func material(_c1 := Color.WHITE, _c2 := Color.WHITE, _vals := {}) -> ShaderMaterial:
	return KIT.material()


static func rig(sk: Skeleton3D, seed: int) -> Rig:
	return Rig.new(sk, seed)


static func ray_hit(o: Vector3, dir: Vector3, limit: float, size: float) -> float:
	return KIT.ray_hit(BULK, o, dir, limit, size)


## A cage point's bones: [bone, weight, ...]. The body along its spine; the skull the head's and the lower jaw its own
## (behind its hinge the cheek's - the head's; both run back into the neck: the neck's there); a leg down its thigh,
## shin and foot, its top inside the body the hips' too, the three toes and their claws the toes' bone; an arm its two
## bones, its top the chest's.
static func bones_of(layer: String, obj: String, p: Vector3) -> Array:
	var s := p.z + Z0
	if layer == "part:head":
		var w: Array = [HEAD, 1.0]
		if obj.begins_with("jaw"):
			var j := 1.0 - smoothstep(1.40, 1.80, s)
			w = KIT.mix([HEAD, 1.0], [JAW, 1.0], j)
		var back := smoothstep(1.95, 2.45, s) * 0.75
		return KIT.mix(w, [NECK2, 1.0], back) if back > 0.0 else w
	if LEGS.has(layer):
		var up: int = LEGS[layer]
		if obj.ends_with("_inner"):
			return [up + 2, 1.0]
		if obj == "toe" or obj == "claw":
			return [up + 3, 1.0]
		return _leg_weights(up, p)
	if ARMS.has(layer):
		var a: int = ARMS[layer]
		if obj.begins_with("finger"):
			return [a + 1, 1.0]
		var w2 := KIT.mix([a, 1.0], [a + 1, 1.0], 1.0 - smoothstep(2.62, 2.78, p.y))
		var inside := smoothstep(2.92, 3.10, p.y) * 0.85
		return KIT.mix(w2, [CHEST, 1.0], inside) if inside > 0.0 else w2
	return KIT.chain(s, SPANS)


## A point of a leg's skin: how far down the leg it is (along the nearest of its three bones, seen from the side), its
## bones by that - blended at the knee, the ankle and the toes' joint; above the hip joint the hips' more and more.
static func _leg_weights(up: int, p: Vector3) -> Array:
	var q := Vector2(p.z, p.y)
	var best := INF
	var along := 0.0
	var acc := 0.0
	var marks := []
	for i in 3:
		var a3: Vector3 = BONES[up + i][2]
		var b3: Vector3 = BONES[up + i + 1][2]
		var a := Vector2(a3.z, a3.y)
		var b := Vector2(b3.z, b3.y)
		var l := (b - a).length()
		var t := (q - a).dot(b - a) / (l * l)
		var tc := clampf(t, 0.0, 1.0)
		if i == 0:
			tc = minf(t, 1.0)   # (above the hip: on along the thigh's line)
		elif i == 2:
			tc = maxf(t, 0.0)   # (under the toes' joint)
		var d := (a + (b - a) * tc).distance_to(q)
		if d < best:
			best = d
			along = acc + tc * l
		acc += l
		marks.append(acc)
	var w := KIT.chain(along, [[up, -99.0], [up + 1, marks[0]], [up + 2, marks[1]], [up + 3, float(marks[2]) - 0.10]], 0.22)
	var inside := (1.0 - smoothstep(-0.50, 0.12, along)) * 0.8
	return KIT.mix(w, [HIPS, 1.0], inside) if inside > 0.0 else w


class Rig:
	const KIT := preload("res://scripts/world/life/dino_kit.gd")
	const POSE_DT := 1.0 / 60.0
	const ACTS := ["stand", "look", "sniff", "scratch", "rest"]
	const NEUTRAL := 0.08          # (model z: where the toes' joint stands under the hips)
	var sk: Skeleton3D
	var giant := true              # (CosmosCreature: a towering beast - the camera, the walker and shots mind its bulk)
	var leg_r := 0.36
	var phase := 0.0
	var t := 0.0
	var gait := Vector3(1, 0, 0)   # (walk, run)
	var moving := 0.0
	var stride := 3.0
	var rng := RandomNumberGenerator.new()
	var act := "stand"
	var act_t := 0.0
	var look := 0.0
	var look_to := 0.0
	var sniff := 0.0
	var sniff_t := 0.0
	var rest_w := 0.0
	var rest_side := 1.0
	var scratch := 0.0
	var trumpet := -1.0            # (its roar's time, -1 when not roaring)
	var bite := -1.0               # (its bite's time)
	var bite_low := 0.0            # (... how far down it goes: 0 level .. 1 to a man's height)
	var shake := -1.0              # (worrying what's in its jaws)
	var stomp_t := -1.0
	var stomp_side := 1.0
	var whip := -1.0
	var whip_side := 1.0
	var alarm_w := 0.0
	var tail_t := 0.0
	var tail_flick := 0.0
	var lift_h := 0.0
	var feet := {}                 # (each foot's ankle now, model space)
	var _owed := 0.0

	func _init(s: Skeleton3D, seed: int) -> void:
		sk = s
		rng.seed = seed
		act_t = rng.randf_range(1.0, 4.0)
		phase = rng.randf()
		sniff_t = rng.randf() * 5.0

	func leap_speed() -> float:
		return -1.0

	func leap_height() -> float:
		return 0.0

	## Its roar: a breath drawn low, then the head thrown forward and up, the jaws wide, the whole animal shaking.
	func call_out() -> void:
		trumpet = 0.0

	## Its bite: the head drawn back, the body thrown forward and down, the jaws shut on what's there. `low`: 0 at its
	## own head's height .. 1 down at a man's.
	func attack(low := 0.0) -> void:
		bite = 0.0
		bite_low = clampf(low, 0.0, 1.0)

	## Its bite down at a man's height (the editors' button).
	func attack_low() -> void:
		attack(1.0)

	## What's in its jaws worried from side to side, then thrown.
	func shake_prey() -> void:
		shake = 0.0

	## A foot raised high and brought down (side: 1 its right, -1 its left).
	func stomp(side := 1.0) -> void:
		stomp_t = 0.0
		stomp_side = 1.0 if side >= 0.0 else -1.0

	## The hips thrown round, the tail following as a whip (side: 1 sweeping to its right, -1 to its left).
	func tail_whip(side := 1.0) -> void:
		whip = 0.0
		whip_side = 1.0 if side >= 0.0 else -1.0

	## A move by its name ("bite", "shake", "stomp", "tail", "roar").
	func strike(move: String, low := 0.0, side := 1.0) -> void:
		match move:
			"bite":
				attack(low)
			"shake":
				shake_prey()
			"stomp":
				stomp(side)
			"tail":
				tail_whip(side)
			"roar":
				call_out()

	## In the middle of a move (its feet planted: it doesn't walk on).
	func busy() -> bool:
		return bite >= 0.0 or shake >= 0.0 or stomp_t >= 0.0 or whip >= 0.0 or (trumpet >= 0.0 and trumpet < 2.4)

	## One frame: `v` its speed (m/s), `size` metres a unit, `idle` standing about, `alarm` upset (hunting).
	func step(delta: float, v: float, size: float, idle: bool, alarm: bool) -> void:
		_owed += delta
		if _owed < POSE_DT and not feet.is_empty():
			return
		delta = minf(_owed, 0.2)
		_owed = 0.0
		t += delta
		var vm := v / maxf(size, 0.05)
		var k := 1.0 - exp(-delta * 3.0)
		var run := smoothstep(3.6, 6.0, vm)
		gait = gait.lerp(Vector3(1.0 - run, run, 0.0), k)
		moving = lerpf(moving, clampf(vm / 0.6, 0.0, 1.0), 1.0 - exp(-delta * 2.5))
		stride = lerpf(stride, clampf(2.9 + vm * 0.40, 3.0, 6.2), k)
		phase = fmod(phase + delta * vm / stride, 1.0)
		if idle and vm < 0.15:
			act_t -= delta
			if act_t <= 0.0:
				var r := rng.randf()
				act = "look" if r < 0.34 else ("sniff" if r < 0.6 else ("scratch" if r < 0.7 else ("rest" if r < 0.86 else "stand")))
				act_t = rng.randf_range(6.0, 9.0) if act == "sniff" else (rng.randf_range(2.2, 3.4) if act == "scratch" else rng.randf_range(3.5, 7.0))
				look_to = rng.randf_range(-0.9, 0.9)
				rest_side = -1.0 if rng.randf() < 0.5 else 1.0
				if act == "sniff":
					sniff_t = 0.0
		elif not idle:
			act = "walk"
		if act == "look" and rng.randf() < delta * 0.45:
			look_to = rng.randf_range(-0.9, 0.9)
		alarm_w = lerpf(alarm_w, 1.0 if alarm else 0.0, k)
		look = lerpf(look, look_to if act == "look" else 0.0, 1.0 - exp(-delta * 1.4))
		sniff = lerpf(sniff, (1.0 if act == "sniff" else 0.0) * (1.0 - alarm_w), 1.0 - exp(-delta * 1.5))
		sniff_t += delta
		rest_w = lerpf(rest_w, 1.0 if act == "rest" else 0.0, 1.0 - exp(-delta * 1.6))
		scratch = lerpf(scratch, 1.0 if act == "scratch" else 0.0, 1.0 - exp(-delta * 3.0))
		if trumpet >= 0.0:
			trumpet += delta
			if trumpet > 3.0:
				trumpet = -1.0
		if bite >= 0.0:
			bite += delta
			if bite > 1.0:
				bite = -1.0
		if shake >= 0.0:
			shake += delta
			if shake > 1.7:
				shake = -1.0
		if stomp_t >= 0.0:
			stomp_t += delta
			if stomp_t > 1.3:
				stomp_t = -1.0
		if whip >= 0.0:
			whip += delta
			if whip > 1.4:
				whip = -1.0
		tail_t -= delta
		if tail_t <= 0.0:
			tail_t = rng.randf_range(2.5, 7.0)
			tail_flick = rng.randf_range(-1.0, 1.0)
		tail_flick = lerpf(tail_flick, 0.0, 1.0 - exp(-delta * 2.0))
		_pose(delta)

	func _q(x: float, y := 0.0, z := 0.0) -> Quaternion:
		return Quaternion.from_euler(Vector3(x, y, z))

	## A leg at its cycle point `p`: [the toes' joint's offset (lift, z), the foot's lean (the heel raised and forward),
	## the toes' droop, in stance].
	func _foot(p: float, duty: float) -> Array:
		var half := stride * duty * 0.5 * moving
		if p < duty:   # (planted: set down a little heel-first, the heel rising as the leg passes behind)
			var u := p / duty
			var th := lerpf(-0.15, 0.04, smoothstep(0.0, 0.3, u)) + 0.55 * pow(smoothstep(0.5, 1.0, u), 1.4)
			return [Vector2(0.0, lerpf(-half, half, u)), th * moving, 0.0, true]
		var q := (p - duty) / (1.0 - duty)   # (swung forward: folded up behind, the toes hanging, then reached out)
		var lift := pow(sin(PI * q), 0.8) * lerpf(0.42, 0.75, gait.y) * moving
		var z := lerpf(half, -half, q * q * (3.0 - 2.0 * q))
		var th2 := lerpf(0.59, -0.15, smoothstep(0.25, 0.95, q)) + 0.4 * sin(PI * clampf(q / 0.5, 0.0, 1.0))
		var droop := th2 * 0.45 * smoothstep(0.0, 0.15, q) * (1.0 - smoothstep(0.75, 1.0, q))
		return [Vector2(lift, z), th2 * moving, droop * moving, false]

	func _pose(delta: float) -> void:
		var B: Array = BONES
		var cyc := phase * TAU
		var duty := lerpf(0.64, 0.46, gait.y)
		var still := 1.0 - moving
		var runw := gait.y * moving
		# Its moves' envelopes.
		var roar_in := 0.0    # (the breath drawn: low and back)
		var roar := 0.0       # (the roar itself)
		if trumpet >= 0.0:
			roar_in = smoothstep(0.0, 0.3, trumpet) * (1.0 - smoothstep(0.4, 0.75, trumpet))
			roar = smoothstep(0.45, 0.8, trumpet) * (1.0 - smoothstep(2.3, 3.0, trumpet))
		var wind := 0.0       # (the bite: drawn back ...)
		var lunge := 0.0      # (... thrown forward ...)
		var gape := 0.0       # (... the jaws wide ...)
		var clench := 0.0     # (... and shut hard as it lands)
		if bite >= 0.0:
			wind = smoothstep(0.0, 0.2, bite) * (1.0 - smoothstep(0.24, 0.36, bite))
			lunge = smoothstep(0.24, 0.40, bite) * (1.0 - smoothstep(0.58, 1.0, bite))
			gape = smoothstep(0.02, 0.22, bite) * (1.0 - smoothstep(0.40, 0.46, bite))
			clench = smoothstep(0.41, 0.47, bite) * (1.0 - smoothstep(0.62, 0.92, bite))
		var worry := 0.0      # (the prey shaken: how hard ...)
		var worry_s := 0.0    # (... which way now)
		var toss := 0.0       # (... and thrown)
		if shake >= 0.0:
			worry = smoothstep(0.0, 0.15, shake) * (1.0 - smoothstep(1.15, 1.45, shake))
			worry_s = sin(shake * TAU * 2.7) * worry
			toss = smoothstep(1.15, 1.35, shake) * (1.0 - smoothstep(1.4, 1.7, shake))
		var raise := 0.0      # (the stomp: the foot up ...)
		var slam := 0.0       # (... and down: the body's jolt)
		if stomp_t >= 0.0:
			raise = smoothstep(0.0, 0.42, stomp_t) * (1.0 - smoothstep(0.52, 0.62, stomp_t))
			slam = smoothstep(0.58, 0.64, stomp_t) * (1.0 - smoothstep(0.66, 1.2, stomp_t))
		var coil := 0.0       # (the tail whip: turned away ...)
		var sweep := 0.0      # (... and thrown round)
		if whip >= 0.0:
			coil = smoothstep(0.0, 0.3, whip) * (1.0 - smoothstep(0.32, 0.5, whip))
			sweep = smoothstep(0.34, 0.6, whip) * (1.0 - smoothstep(0.72, 1.3, whip))
		var sc := fmod(sniff_t / 7.0, 1.0)
		var nose_down := sniff * smoothstep(0.42, 0.56, sc) * (1.0 - smoothstep(0.88, 1.0, sc))   # (the ground's scent)
		var nose_up := sniff * (1.0 - smoothstep(0.34, 0.46, sc)) * smoothstep(0.0, 0.1, sc)       # (the air's)
		# The legs: where each foot's toes stand, how its foot leans.
		var legs := [[L_UP, 0.0, 0.20 * still], [R_UP, 0.5, -0.22 * still]]
		var feet_now := {}
		var hip_y: float = (B[L_UP][2] as Vector3).y
		var reach := ((B[L_LOW][2] as Vector3) - (B[L_UP][2] as Vector3)).length() + ((B[L_FOOT][2] as Vector3) - (B[L_LOW][2] as Vector3)).length()
		reach *= 0.985
		var shove := 0.25 * wind - 0.85 * lunge + 0.15 * roar_in - 0.22 * roar - 0.25 * nose_down   # (the hips before (-) or behind their feet)
		var hmin := -0.04 - 0.05 * runw
		for l: Array in legs:
			var up: int = l[0]
			var side := signf((B[up][2] as Vector3).x)
			var f: Array = _foot(fmod(phase + float(l[1]), 1.0), duty)
			var off: Vector2 = f[0]
			var th := float(f[1])
			var droop := float(f[2])
			var out := 0.0
			if raise > 0.0 and side == stomp_side:   # (the stomp's foot: up before it, folded - then down hard)
				off += Vector2(1.45, -0.6) * raise
				th += 0.55 * raise
				droop += 0.5 * raise
			if scratch > 0.01 and side > 0.0:   # (scraping the ground: reached forward off it, set down, dragged back)
				var c := fmod(t * 0.75, 1.0)
				var up_w := sin(PI * clampf(c / 0.4, 0.0, 1.0))
				off += Vector2(up_w * 0.4, -0.9 * smoothstep(0.0, 0.32, c) * (1.0 - smoothstep(0.42, 0.95, c)) + 0.15) * scratch
				th += up_w * 0.3 * scratch
				droop += up_w * 0.25 * scratch
			if rest_w > 0.01 and side == rest_side:   # (a leg rested: drawn in a little, the heel up)
				off += Vector2(0.0, 0.25) * rest_w
				th += 0.22 * rest_w
			th += maxf(-shove, 0.0) * 0.3   # (thrown forward: up on its toes)
			out = sweep * 0.1 * side
			var toe_rest: Vector3 = B[up + 3][2]
			var T := Vector3(toe_rest.x + out, toe_rest.y + off.x, NEUTRAL + float(l[2]) + off.y)
			var Q := Quaternion(Vector3.RIGHT, -th)
			var A := T + Q * ((B[up + 2][2] as Vector3) - toe_rest)
			feet_now[up] = [A, Q, droop]
			if f[3] and not (raise > 0.0 and side == stomp_side):
				var dz := A.z - ((B[up][2] as Vector3).z + shove)
				hmin = minf(hmin, A.y + sqrt(maxf(reach * reach - dz * dz, 0.0)) - hip_y)
		# The body: riding over the standing leg, rolling and turning with the stride; thrown about by its moves.
		var kk := 1.0 - exp(-delta * 10.0)
		lift_h = minf(lerpf(lift_h, hmin, kk), hmin)
		var mid := cos(TAU * 2.0 * (phase - duty * 0.5))   # (1 as each leg passes under it)
		var over := cos(TAU * (phase - duty * 0.5))        # (1 over the left leg, -1 over the right)
		var bob := mid * lerpf(0.06, -0.08, gait.y) * moving
		var breathe := sin(t * 0.9) * 0.008
		var lean := raise * stomp_side * -1.0 + rest_w * rest_side * -0.35   # (its weight off a raised or rested leg)
		var shift := -over * 0.11 * moving + lean * 0.22
		var roll := -over * 0.045 * moving + lean * 0.05 + worry_s * 0.03
		var yaw := -cos(cyc) * 0.07 * moving + whip_side * (-0.30 * coil + 0.60 * sweep) - worry_s * 0.06 + look * 0.06
		var pitch := -0.07 * runw - 0.03 * alarm_w - 0.09 * roar_in + 0.10 * roar + 0.05 * wind - (0.10 + 0.27 * bite_low) * lunge \
			- 0.10 * worry + 0.12 * toss + 0.09 * raise - 0.07 * slam + 0.05 * nose_up - 0.17 * nose_down - 0.02 * rest_w
		var drop := -0.12 * roar_in - (0.12 + 0.32 * bite_low) * lunge - 0.16 * slam - 0.05 * rest_w - 0.14 * nose_down - 0.10 * worry
		var ppos: Vector3 = (B[HIPS][2] as Vector3) + Vector3(shift, minf(lift_h + bob, hmin) + breathe + drop, shove)
		var prot := _q(pitch, yaw, roll)
		sk.set_bone_pose_position(HIPS, ppos)
		sk.set_bone_pose_rotation(HIPS, prot)
		var twist := -yaw * 0.35 + worry_s * 0.10
		sk.set_bone_pose_rotation(SPINE, _q(breathe * 1.5 - pitch * 0.15, twist + look * 0.10, -roll * 0.3))
		sk.set_bone_pose_rotation(CHEST, _q(-pitch * 0.15 - 0.05 * lunge * bite_low, twist + look * 0.12, -roll * 0.3))
		var pg := Transform3D(Basis(prot), ppos)
		for l: Array in legs:
			var up: int = l[0]
			var side := signf((B[up][2] as Vector3).x)
			var fn: Array = feet_now[up]
			var Q: Quaternion = fn[1]
			feet[up] = KIT.ik(sk, B, up, pg, fn[0], Vector3(side * 0.06, 0.0, -1.0), Q)
			sk.set_bone_pose_rotation(up + 3, Q.inverse() * Quaternion(Vector3.RIGHT, -float(fn[2])))
		# The neck and head: held steady over the stride; turned to look; low when upset; its moves.
		var tremble := sin(t * 41.0) * roar
		var np := -pitch * 0.55 + sin(cyc * 2.0 - 0.9) * 0.025 * moving - 0.20 * alarm_w * (1.0 - roar) - 0.05 * runw \
			- 0.28 * roar_in + 0.46 * roar + 0.32 * wind - (0.22 + 0.42 * bite_low) * lunge - 0.42 * worry + 0.55 * toss \
			- 0.22 * raise * 0.6 + 0.34 * nose_up - 0.62 * nose_down - 0.14 * rest_w + sin(sniff_t * 9.0) * 0.012 * sniff
		var ny := look * 0.72 - yaw * 0.45 + worry_s * 0.62 + sin(maxf(trumpet - 0.8, 0.0) * 1.9) * 0.30 * roar \
			+ raise * stomp_side * -0.30 + sin(sniff_t * 0.8) * 0.20 * sniff + tremble * 0.012
		var nr := -roll * 0.5 + worry_s * 0.25 + tremble * 0.010 + look * 0.06
		sk.set_bone_pose_rotation(NECK1, _q(np * 0.40, ny * 0.34, nr * 0.3))
		sk.set_bone_pose_rotation(NECK2, _q(np * 0.34, ny * 0.34, nr * 0.3))
		sk.set_bone_pose_rotation(HEAD, _q(np * 0.26 + 0.30 * bite_low * lunge + 0.10 * roar - 0.10 * nose_up, ny * 0.32, nr * 0.4))
		# The jaw: shut when calm, parted when it hunts or runs, panting at rest; wide to roar and to bite.
		var pant := (sin(t * 3.4) * 0.5 + 0.5) * 0.05 * rest_w
		var open := maxf(maxf(0.10 * alarm_w + 0.07 * runw + pant, (0.80 + tremble * 0.02) * roar), maxf(0.62 * gape, 0.10 * worry + 0.50 * toss))
		sk.set_bone_pose_rotation(JAW, _q(-(open * (1.0 - clench) - 0.05 * clench)))
		# The tail: swinging against the stride, swishing when it stands; stiff and high when upset; thrown round as a whip.
		for i in 5:
			var lag := float(i) * 0.05
			var coil_i := smoothstep(0.0, 0.3, whip - lag) * (1.0 - smoothstep(0.32, 0.5, whip - lag)) if whip >= 0.0 else 0.0
			var sweep_i := smoothstep(0.34, 0.6, whip - lag) * (1.0 - smoothstep(0.72, 1.3, whip - lag)) if whip >= 0.0 else 0.0
			var sw := sin(t * 0.9 - i * 0.6) * 0.05 * still * (1.0 - alarm_w * 0.6) + cos(cyc - 0.5 - i * 0.55) * (0.05 + 0.02 * gait.y) * moving \
				+ tail_flick * 0.05 * (i + 1) + whip_side * (-0.13 * coil_i + 0.23 * sweep_i) - worry_s * 0.045 \
				+ (yaw * 0.35 if i == 0 else 0.0) + raise * stomp_side * 0.08 + tremble * 0.006 * i
			var up_x := -(0.035 * alarm_w + 0.02 * runw + 0.06 * roar) - (pitch * 0.45 if i == 0 else pitch * 0.12) \
				+ sin(cyc * 2.0 - i * 0.7) * 0.015 * moving + 0.025 * rest_w
			sk.set_bone_pose_rotation(TAIL1 + i, _q(up_x, sw, 0.0))
		# The little arms: riding the stride; spread and clutching in its moves.
		var clutch := maxf(maxf(roar, lunge), worry)
		for a: Array in [[ARM_L, -1.0], [ARM_R, 1.0]]:
			var sd := float(a[1])
			var swing := sin(cyc + (0.0 if sd < 0.0 else PI)) * 0.08 * moving + sin(t * 1.3 + sd) * 0.03 * still
			sk.set_bone_pose_rotation(int(a[0]), _q(swing - 0.25 * clutch, 0.0, sd * 0.20 * clutch))
			sk.set_bone_pose_rotation(int(a[0]) + 1, _q(-0.30 * clutch + sin(t * 1.9 + sd * 2.0) * 0.04, 0.0, 0.0))
