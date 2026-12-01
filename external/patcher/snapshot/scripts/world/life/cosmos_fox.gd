class_name CosmosFox
extends RefCounted
## The red fox (CosmosFauna "fox", kind "model": "fox") - its own model and
## motion, not the generic canine: one shared skinned mesh (one surface, one
## draw call) - its model, art/models/fauna/fox.glb (ECurve solids skinned to
## BONES - on 2026-12-01 made it; edited in Morpheas's modelling), read on
## a worker - over a 26-bone rig each fox builds for itself (Rig):
##  - a lean body (deep chest, tucked waist), a neck with a white throat, the
##    head: a narrow skull, a long pointed muzzle (its lower half and the chin
##    white), a black nose, whiskers, amber eyes with slit pupils, big upright
##    triangular ears with black backs; slender legs in black stockings on small
##    paws; a big bushy tail with a white tip;
##  - the coat (fox.gdshader): soft wrapped light, fur strands along each part
##    (UV: round, along), a rim of light, the colours from COLOR (r white,
##    g black, b eye; a: an eye's depth to its pupil, 0.5 the glossy nose).
## Rig.step() moves it: a 4-beat walk, the trot (diagonal pairs - its main gait),
## a gallop when it flees, chosen and blended by speed; standing about it looks
## round, flicks its ears, sways its tail, sniffs the ground, sits, and now and
## then leaps in its high mousing pounce. Unit space (y up from the ground,
## forward -z); CosmosCreature scales it by the species' size.

const SHADER := preload("res://shaders/world/fox.gdshader")

## The bones: [name, parent, rest position (unit space, global)].
const BONES := [
	["pelvis", -1, Vector3(0, 0.76, 0.3)],
	["chest", 0, Vector3(0, 0.76, -0.3)],
	["neck", 1, Vector3(0, 0.82, -0.5)],
	["head", 2, Vector3(0, 1.0, -0.72)],
	["ear_l", 3, Vector3(-0.07, 1.1, -0.78)],
	["ear_r", 3, Vector3(0.07, 1.1, -0.78)],
	["tail0", 0, Vector3(0, 0.8, 0.62)],
	["tail1", 6, Vector3(0, 0.72, 0.84)],
	["tail2", 7, Vector3(0, 0.58, 1.04)],
	["tail3", 8, Vector3(0, 0.44, 1.18)],
	["fl_up", 1, Vector3(-0.1, 0.72, -0.4)],
	["fl_low", 10, Vector3(-0.1, 0.42, -0.36)],
	["fl_wrist", 11, Vector3(-0.1, 0.1, -0.38)],
	["fl_paw", 12, Vector3(-0.1, 0.035, -0.39)],
	["fr_up", 1, Vector3(0.1, 0.72, -0.4)],
	["fr_low", 14, Vector3(0.1, 0.42, -0.36)],
	["fr_wrist", 15, Vector3(0.1, 0.1, -0.38)],
	["fr_paw", 16, Vector3(0.1, 0.035, -0.39)],
	["hl_hip", 0, Vector3(-0.11, 0.75, 0.42)],
	["hl_stifle", 18, Vector3(-0.11, 0.44, 0.28)],
	["hl_hock", 19, Vector3(-0.11, 0.22, 0.48)],
	["hl_paw", 20, Vector3(-0.11, 0.04, 0.45)],
	["hr_hip", 0, Vector3(0.11, 0.75, 0.42)],
	["hr_stifle", 22, Vector3(0.11, 0.44, 0.28)],
	["hr_hock", 23, Vector3(0.11, 0.22, 0.48)],
	["hr_paw", 24, Vector3(0.11, 0.04, 0.45)],
]
enum { PELVIS, CHEST, NECK, HEAD, EAR_L, EAR_R, TAIL0, TAIL1, TAIL2, TAIL3,
	FL_UP, FL_LOW, FL_WRIST, FL_PAW, FR_UP, FR_LOW, FR_WRIST, FR_PAW,
	HL_HIP, HL_STIFLE, HL_HOCK, HL_PAW, HR_HIP, HR_STIFLE, HR_HOCK, HR_PAW }

const MODEL := "res://art/models/fauna/fox.glb"

static var _mesh: ArrayMesh
static var _skin: Skin


## Its model read on a worker now (FaunaModels: art/models/fauna/fox.glb - edited in Morpheas's modelling).
static func start() -> void:
	if _mesh == null:
		FaunaModels.start(MODEL)


static func is_ready() -> bool:
	return _mesh != null or FaunaModels.is_ready(MODEL)


## The shared mesh (waits for its model if it's still being read), its levels of detail made after (LodKit).
static func mesh() -> ArrayMesh:
	if _mesh == null:
		var arr: Array = (FaunaModels.arrays(MODEL) as Array)[0]
		var m := FaunaModels.mesh_of(arr)
		LodKit.later(m, [arr])
		m.custom_aabb = AABB(Vector3(-1.2, -0.3, -1.8), Vector3(2.4, 3.2, 3.8))   # (leaping, sitting, its tail streaming)
		_mesh = m
	return _mesh


## (A save in Morpheas) Its model read again for the next fox made.
static func forget() -> void:
	_mesh = null
	FaunaModels.forget(MODEL)


## The skin binding the mesh to a rig (shared).
static func skin() -> Skin:
	if _skin == null:
		_skin = Skin.new()
		for i in BONES.size():
			_skin.add_bind(i, Transform3D(Basis(), -(BONES[i][2] as Vector3)))
	return _skin


static func material(c1: Color, c2: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	return m


## A fox's skeleton (its bones at rest).
static func skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	for i in BONES.size():
		var b: Array = BONES[i]
		sk.add_bone(b[0])
		var p: int = b[1]
		var at: Vector3 = b[2]
		if p >= 0:
			sk.set_bone_parent(i, p)
			at -= BONES[p][2] as Vector3
		sk.set_bone_rest(i, Transform3D(Basis(), at))
	sk.reset_bone_poses()
	return sk


## A fox's Rig on its skeleton (CosmosCreature makes one through this - as it does a mammoth's).
static func rig(sk: Skeleton3D, seed: int) -> Rig:
	return Rig.new(sk, seed)


## One fox's rig and its motion.
class Rig:
	var sk: Skeleton3D
	var phase := 0.0
	var t := 0.0
	var act := "stand"            # (standing about: stand, look, sniff, sit, pounce)
	var act_t := 0.0
	var look := 0.0
	var look_to := 0.0
	var ear_t := 1.0
	var ear_flick := Vector2.ZERO
	var crouch := 0.0
	var pounce := -1.0           # (its leap's time, -1 when not leaping)
	var gait := Vector3(1, 0, 0) # (walk, trot, gallop weights)
	var rng := RandomNumberGenerator.new()
	var sit := 0.0
	var sniff := 0.0
	var tail_up := 0.0

	func _init(s: Skeleton3D, seed: int) -> void:
		sk = s
		rng.seed = seed
		act_t = rng.randf_range(1.0, 3.0)
		phase = rng.randf()

	## How fast it moves while leaping (m/s; -1: not leaping).
	func leap_speed() -> float:
		return 2.2 if pounce >= 0.35 and pounce < 1.15 else (0.0 if pounce >= 0.0 else -1.0)

	## The leap's height (unit space) - its body raised by CosmosCreature.
	func leap_height() -> float:
		if pounce < 0.35 or pounce > 1.15:
			return 0.0
		var f := (pounce - 0.35) / 0.8
		return sin(PI * f) * 0.85

	## One frame: `v` its speed (m/s), `size` its scale (m a unit), `idle` standing about, `alarm` fleeing.
	func step(delta: float, v: float, size: float, idle: bool, alarm: bool) -> void:
		t += delta
		# The gait by speed: walk under ~1 m/s, trot to ~3.5, gallop above.
		var vu := v / maxf(size, 0.05)   # (in units a second)
		var want := Vector3(1.0 - smoothstep(1.2, 1.9, vu), 0.0, smoothstep(4.0, 5.5, vu))
		want.y = maxf(0.0, 1.0 - want.x - want.z)
		gait = gait.lerp(want, 1.0 - exp(-delta * 4.0))
		var stride := gait.x * 0.55 + gait.y * 0.95 + gait.z * 1.7
		phase = fmod(phase + delta * maxf(vu / stride, 0.0), 1.0)
		var moving := clampf(vu / 0.5, 0.0, 1.0)
		# Standing about: its acts.
		if idle and v < 0.2 and pounce < 0.0:
			act_t -= delta
			if act_t <= 0.0:
				var r := rng.randf()
				act = "look" if r < 0.35 else ("sniff" if r < 0.6 else ("sit" if r < 0.8 else ("pounce" if r < 0.93 else "stand")))
				act_t = rng.randf_range(2.0, 5.0)
				look_to = rng.randf_range(-0.8, 0.8)
				if act == "pounce":
					pounce = 0.0
		elif not idle:
			act = "stand"
		if pounce >= 0.0:
			pounce += delta
			if pounce > 1.7:
				pounce = -1.0
				act = "sniff"
				act_t = 1.5
		if act == "look" and rng.randf() < delta * 0.8:
			look_to = rng.randf_range(-0.8, 0.8)
		var k := 1.0 - exp(-delta * 4.0)
		look = lerpf(look, look_to if act == "look" else 0.0, 1.0 - exp(-delta * 3.0))
		sit = lerpf(sit, 1.0 if act == "sit" and idle else 0.0, 1.0 - exp(-delta * 3.0))
		sniff = lerpf(sniff, 1.0 if act == "sniff" or (vu < 1.3 and v > 0.1 and not alarm) else 0.0, k)
		tail_up = lerpf(tail_up, gait.z * moving, k)
		# Ear flicks.
		ear_t -= delta
		if ear_t <= 0.0:
			ear_t = rng.randf_range(1.5, 5.0)
			ear_flick = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.5
		ear_flick = ear_flick.lerp(Vector2.ZERO, 1.0 - exp(-delta * 8.0))
		_pose(moving, alarm)

	func _rot(b: int, x: float, y := 0.0, z := 0.0) -> void:
		sk.set_bone_pose_rotation(b, Quaternion.from_euler(Vector3(x, y, z)))

	## A leg's swing at its cycle point `p` (0..1): [upper, lower, wrist, paw] angles.
	func _leg(p: float, front: bool) -> Array:
		var duty := gait.x * 0.62 + gait.y * 0.5 + gait.z * 0.38
		var amp := gait.x * 0.32 + gait.y * 0.45 + gait.z * 0.75
		var lift := gait.x * 0.7 + gait.y * 1.0 + gait.z * 1.3
		var a: float
		var flex := 0.0
		if p < duty:
			a = lerpf(amp, -amp, p / duty)
		else:
			var q := (p - duty) / (1.0 - duty)
			a = lerpf(-amp, amp, smoothstep(0.0, 1.0, q))
			flex = sin(PI * q) * lift
		if front:
			return [a, -flex * 0.9, -flex * 0.5, -flex * 0.6 + (0.25 * amp if p > duty * 0.8 and p < duty else 0.0)]
		return [a * 0.9, flex * 0.7, -flex * 0.9, flex * 0.5]

	func _pose(moving: float, alarm: bool) -> void:
		# Leg phases: walk (lateral sequence), trot (diagonal pairs), gallop (rotary).
		var offs := {
			"fl": gait.x * 0.25 + gait.y * 0.0 + gait.z * 0.45,
			"fr": gait.x * 0.75 + gait.y * 0.5 + gait.z * 0.55,
			"hl": gait.x * 0.0 + gait.y * 0.5 + gait.z * 0.0,
			"hr": gait.x * 0.5 + gait.y * 0.0 + gait.z * 0.1}
		var legs := [["fl", FL_UP, true], ["fr", FR_UP, true], ["hl", HL_HIP, false], ["hr", HR_HIP, false]]
		var pitch := 0.0
		var lift := 0.0
		var spine := 0.0
		var cyc := phase * TAU
		# The body: a trot's light bounce, a gallop's rocking and spine flexing.
		lift += absf(sin(cyc * 2.0)) * 0.025 * gait.y * moving
		lift += sin(cyc) * 0.05 * gait.z * moving
		pitch += sin(cyc + 0.6) * 0.12 * gait.z * moving
		spine = sin(cyc + 1.2) * 0.22 * gait.z * moving
		# Sitting: the rump down, the front up, the hind legs folded under.
		lift -= sit * 0.33
		pitch += sit * 0.55
		# The pounce: crouch, the leap (nose up, then diving), the landing.
		var pf := pounce
		var leap_pose := 0.0
		if pf >= 0.0:
			if pf < 0.35:
				lift -= sin(pf / 0.35 * PI * 0.5) * 0.15
				pitch += -0.08
			elif pf < 1.15:
				var f := (pf - 0.35) / 0.8
				pitch += lerpf(0.55, -0.9, smoothstep(0.1, 0.9, f))
				leap_pose = 1.0
			else:
				var f2 := (pf - 1.15) / 0.55
				pitch += lerpf(-0.5, 0.0, f2)
				lift -= (1.0 - f2) * 0.1
		sk.set_bone_pose_position(PELVIS, (BONES[PELVIS][2] as Vector3) + Vector3(0, lift, 0))
		_rot(PELVIS, pitch)
		_rot(CHEST, spine - sit * 0.25)
		# Legs.
		for l in legs:
			var b: int = l[1]
			var front: bool = l[2]
			var p := fmod(phase + float(offs[l[0]]), 1.0)
			var ang: Array = _leg(p, front)
			for j in 4:
				ang[j] = float(ang[j]) * moving
			if front:
				ang[0] = float(ang[0]) - pitch * (1.0 - leap_pose) - sit * 0.05
				if leap_pose > 0.0:
					ang = [0.9, -0.4, -0.3, -0.3]   # (reaching forward into the dive)
				_rot(b, ang[0])
				_rot(b + 1, ang[1])
				_rot(b + 2, ang[2])
				_rot(b + 3, ang[3])
			else:
				var a0 := float(ang[0]) - pitch * (1.0 - leap_pose)
				var a1 := float(ang[1]) + sit * 1.6
				var a2 := float(ang[2]) - sit * 1.9
				var a3 := float(ang[3]) + sit * 0.3
				if leap_pose > 0.0:
					a0 = -0.9
					a1 = 0.2
					a2 = 0.3
					a3 = 0.3
				_rot(b, a0 + sit * 0.35)
				_rot(b + 1, a1)
				_rot(b + 2, a2)
				_rot(b + 3, a3)
		# Neck and head: level against the body's pitch, looking round, sniffing low.
		var bob := sin(cyc * 2.0) * 0.05 * gait.y * moving
		var level := 1.0 - leap_pose * 0.8   # (in the dive its head goes down with it)
		_rot(NECK, -sniff * 1.35 - pitch * 0.5 * level + sit * 0.1 + bob + gait.z * moving * -0.15, look * 0.6)
		_rot(HEAD, sniff * 0.45 - pitch * 0.4 * level, look * 0.5)
		# Ears: pricked, flicking; laid back when it flees.
		var back := -0.6 if alarm else 0.0
		_rot(EAR_L, back + ear_flick.x, 0.0, ear_flick.y * 0.6)
		_rot(EAR_R, back - ear_flick.y * 0.6, 0.0, -ear_flick.x * 0.6)
		# The tail: hanging low and swaying at rest, streaming out behind when running.
		var sway := sin(t * 1.3) * 0.12 * (1.0 - moving * 0.6) + sin(cyc) * 0.1 * moving
		var up := -0.35 * tail_up - 0.15 * gait.y * moving - sit * -0.2
		_rot(TAIL0, up - 0.1 + pitch * -0.3, sway)
		_rot(TAIL1, up * 0.8 + sin(t * 1.3 - 0.6) * 0.03, sway * 1.2)
		_rot(TAIL2, up * 0.6, sway * 1.3 + sin(t * 1.3 - 1.2) * 0.05)
		_rot(TAIL3, up * 0.4 + sit * 0.2, sway * 1.4)
