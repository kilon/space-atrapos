extends RefCounted
## The androids' animations, 30 fps (moves.py, ported line by line): each a list of poses of the rig's controls
## (rig.gd DEFAULT), from key poses (rig.frames_of) or worked out per frame (the walk and run cycles, breathing).
##
##   var mv = Moves.new(rig)        (rig.gd's instance for the character: its solve() fits hands to a crate, a haft)
##   mv.clips(skin) -> {name: {"poses": [...], "loop": bool, "gun": bool, "marks": {...}, "box"?: [Vector3...]}}
##
## Without the rifle: idle, guard (the fighting stance), walk, run, the martial arts - jab, cross, hook, uppercut,
## elbow, knee, front (kick), side (kick), round (house kick), spin (back kick), sweep, flykick, palm - leap (a flip
## through the air), cast_bolt / cast_sky / cast_dome / cast_summon (spells), hit, block, ko, climb, climb_side,
## slide, sit (a 0.46 m chair), stool (a 0.80 m bar stool), sleep (on his back on a bed: its root on the mattress, his
## feet forward of it, his head behind), carry / carry_idle (a crate in both hands), put_down /
## pick_up (PUT_RELEASE, PICK_GRIP), console, yield / yield_idle and the labrys's moves (the Minotaur's alone),
## swim / swim_idle, dive / dive_idle, fish_cast / fish_wait / fish_reel (a fishing rod in the right hand). With it: gun_idle, gun_walk, gun_run, raise, fire (draw / holster: the
## automaton's hip compartment). "marks": the frame a strike lands ("hit"), a spell lets go ("cast"), the feet leave /
## touch the ground ("off", "land"), the hands let go of the crate / take it ("release", "grip"); "box": the crate's
## middle each frame (left, forward, up). Positions are (to its left, forward, up) in metres.
## Poses as rig.gd has them: Vector3 for (x, y, z), ["c" / "w" / "p" / "tR", Vector3] targets, the rifle an Array.

const Bones := preload("res://scripts/world/models/android/bones.gd")

const TAU_ := TAU
const FWD := 0.82          # where the strikes land (m in front)
const CLIMB_STRIDE := 1.2
const CLIMB_SIDE_STRIDE := 0.72
const SIT_PELVIS := -0.44
const STOOL_PELVIS := -0.10
const MINOAN_BODY := ["minoan", "guard", "athenian", "spartan", "mycenaean", "ionian", "cycladic"]
const MINOAN_SEAT := 0.015
const MINOAN_HAND_UP := 0.04
const MINOAN_FWD := 0.08
const COATED := ["pirate", "kilon"]
const COAT_SEAT := 0.09
const BOX_SIZE := Vector3(0.396, 0.317, 0.325)
const CARRY_BOX := Vector3(0.0, 0.33, 1.06)
const FLOOR_BOX := Vector3(0.0, 0.50, 0.317 * 0.5)
const PALM_GAP := 0.006
const HOLD_AT := Vector2(-0.02, -0.01)
const PALM := Vector3(0.02, 0.035, 0.004)
const LOW_GRIP := 0.06
const PUT_RELEASE := 22
const PICK_GRIP := 18
const CONSOLE_WRIST := Vector3(0.155, 0.305, 1.085)
const AXE_LEFT := -0.13
const FIST := Vector3(0.0, 0.075, 0.0)
const AXE_HEAD := 0.72
const AXE_UP := [AXE_LEFT, -0.04, 0.12, 0.26, 0.4]
const AXE_GUARD_WANT := Vector3(-0.32, -0.12, 1.0)
const THRONE_SEAT := 0.55
const THRONE_EDGE := 0.32
const THRONE_BACK := 0.5
const THRONE_REST := 0.775
const THRONE_KNEES := 0.37
const SWIM_LINE := 1.25
const HOLSTER := [Vector3(0.252, 0.0, 0.225), Vector3(-0.08, 0.0, 1.0), Vector3(-1.0, 0.0, -0.08)]
const DRAW_N := 32
const DRAW_LID := [[0, 0.0], [1, 0.0], [8, 1.0, "io"], [12, 1.0], [19, 0.0, "io"]]
const DRAW_FOLD := [[0, 1.0], [4, 1.0], [8, 0.92], [13, 0.92], [29, 0.0]]
const HOLSTER_LID := [[0, 0.0], [12, 0.0], [18, 1.0, "io"], [25, 1.0], [32, 0.0, "io"]]
const HOLSTER_FOLD := [[0, 0.0], [2, 0.0], [17, 0.92], [23, 0.92], [27, 1.0]]
# The left arm's head-up crawl (chest space), its elbow's side, the wrist's bend (the right: mirrored, half later).
const CRAWL_ARM := [
	[0.00, [0.20, 0.32, 0.33, 0.8, -0.3, 0.5, 10.0]],
	[0.13, [0.22, 0.46, 0.14, 1.0, -0.4, 0.3, 18.0]],
	[0.30, [0.13, 0.47, -0.15, 1.0, -0.4, 0.1, 14.0]],
	[0.47, [0.24, 0.30, -0.56, 0.8, -0.6, -0.2, 0.0]],
	[0.58, [0.31, -0.13, -0.46, 0.8, -1.0, -0.2, -6.0]],
	[0.76, [0.39, -0.18, -0.04, 0.7, -1.0, 0.1, 0.0]],
	[0.90, [0.26, -0.03, 0.30, 0.6, -1.0, 0.4, 6.0]],
]
# The labrys in the Minotaur's right fist (minotaur.py's GRIP and HAFT - a skin's own when it has them).
const MINOTAUR_GRIP := Vector3(-0.25, -0.01, 0.855)

var R               # the rig (rig.gd)
var STAND: Dictionary
var GUARD: Dictionary
var G: Dictionary
var AIR: Dictionary
var SIT: Dictionary
var STOOL: Dictionary
var MINOAN_HANDS: Dictionary
var MINOAN_WALK: Dictionary
var MINOTAUR_HANDS: Dictionary
var MINOTAUR_WALK: Dictionary
var CARRY_ARMS: Dictionary
var CARRY_HANDS: Dictionary
var SQUAT: Dictionary
var RISE: Dictionary
var CONSOLE: Dictionary
var AXE_GUARD: Dictionary
var AXE_STRIDE: Dictionary
var THRONE: Dictionary
var DIVE: Dictionary
var GUNS: Dictionary
var STOW: Dictionary
var _AXE := []
var _GUARD := []
var _THRONE := []


func _init(rig) -> void:
	R = rig
	STAND = {"pelvis": Vector3(0, 0, -0.016), "handL": ["c", Vector3(0.285, 0.03, -0.65)], "handR": ["c", Vector3(-0.285, 0.03, -0.65)],
			"footL": ["w", Vector3(0.15, 0.0, 0)], "footR": ["w", Vector3(-0.15, 0.0, 0)], "fyawL": 13.0, "fyawR": 13.0,
			"gripL": 0.6, "gripR": 0.6}
	# The fighting stance: the left side leading, fists up.
	GUARD = {"pelvis": Vector3(0.0, 0.0, -0.09), "pyaw": -28.0, "lean": 7.0,
			"footL": ["w", Vector3(0.09, 0.21, 0)], "fyawL": -12.0, "footR": ["w", Vector3(-0.13, -0.21, 0)], "fyawR": 48.0,
			"handL": ["c", Vector3(0.13, 0.33, -0.13)], "elbowL": Vector3(0.4, -0.25, -1.0),
			"handR": ["c", Vector3(-0.12, 0.25, -0.10)], "elbowR": Vector3(-0.6, -0.2, -1.0),
			"gripL": 1.0, "gripR": 1.0, "hpitch": 5.0}
	G = GUARD
	AIR = {"pelvis": Vector3(0.0, 0.0, -0.02), "lean": 4.0, "hpitch": -4.0,
			"footL": ["p", Vector3(0.11, 0.04, -0.80)], "fpitchL": 28.0, "fyawL": 6.0, "kneeL": Vector3(0.1, 1.0, 0.3),
			"footR": ["p", Vector3(-0.11, -0.04, -0.82)], "fpitchR": 28.0, "fyawR": 6.0, "kneeR": Vector3(-0.1, 1.0, 0.3),
			"handL": ["c", Vector3(0.36, 0.06, -0.42)], "elbowL": Vector3(1.0, -0.2, -0.4),
			"handR": ["c", Vector3(-0.36, 0.06, -0.42)], "elbowR": Vector3(-1.0, -0.2, -0.4), "gripL": 0.5, "gripR": 0.5}
	SIT = {"seat": "sit", "pelvis": Vector3(0.0, 0.0, SIT_PELVIS), "lean": -4.0, "hpitch": 4.0,
			"footL": ["w", Vector3(0.13, 0.44, 0)], "fyawL": 8.0, "kneeL": Vector3(0.1, 1.0, 0.2),
			"footR": ["w", Vector3(-0.13, 0.44, 0)], "fyawR": 8.0, "kneeR": Vector3(-0.1, 1.0, 0.2),
			"handL": ["w", Vector3(0.14, 0.33, 0.67)], "elbowL": Vector3(0.3, -1.0, -0.2), "wristL": 8.0,
			"handR": ["w", Vector3(-0.14, 0.33, 0.67)], "elbowR": Vector3(-0.3, -1.0, -0.2), "wristR": 8.0, "gripL": 0.35, "gripR": 0.35}
	STOOL = {"seat": "stool", "pelvis": Vector3(0.0, 0.0, STOOL_PELVIS), "lean": 24.0, "hpitch": -14.0,
			"footL": ["w", Vector3(0.12, 0.34, 0.415)], "fyawL": 8.0, "fpitchL": 40.0, "kneeL": Vector3(0.1, 1.0, 0.3),
			"footR": ["w", Vector3(-0.13, 0.42, 0.30)], "fyawR": 10.0, "fpitchR": 28.0, "kneeR": Vector3(-0.1, 1.0, 0.2),
			"handL": ["w", Vector3(0.10, 0.58, 1.14)], "elbowL": Vector3(0.6, -0.2, -1.0), "wristL": 4.0,
			"handR": ["w", Vector3(-0.10, 0.58, 1.14)], "elbowR": Vector3(-0.6, -0.2, -1.0), "wristR": 4.0, "gripL": 0.4, "gripR": 0.4}
	MINOAN_HANDS = {"handL": ["c", Vector3(0.32, 0.05, -0.62)], "handR": ["c", Vector3(-0.32, 0.05, -0.62)]}
	MINOAN_WALK = {"hx": 0.32, "hz": -0.61, "grip": 0.3}
	MINOTAUR_HANDS = {"handL": ["c", Vector3(0.37, 0.06, -0.6)], "handR": ["c", Vector3(-0.37, 0.06, -0.6)], "gripR": 1.0}
	MINOTAUR_WALK = {"hx": 0.36, "hz": -0.6, "grip": 0.5}
	CARRY_ARMS = {"elbowL": Vector3(0.15, -0.45, -1.0), "elbowR": Vector3(-0.15, -0.45, -1.0), "wristL": 12.0, "wristR": 12.0,
			"gripL": 0.12, "gripR": 0.12}
	CARRY_HANDS = P(CARRY_ARMS, {"handL": ["c", Vector3(0.22, 0.30, -0.52)], "handR": ["c", Vector3(-0.22, 0.30, -0.52)]})
	SQUAT = P(STAND, {"pelvis": Vector3(0.0, -0.20, -0.56), "ppitch": 40.0, "lean": 22.0, "hpitch": -36.0,
			"kneeL": Vector3(0.05, 1.0, 0.0), "kneeR": Vector3(-0.05, 1.0, 0.0),
			"elbowL": Vector3(0.12, -1.0, 0.3), "elbowR": Vector3(-0.12, -1.0, 0.3), "wristL": -4.0, "wristR": -4.0,
			"gripL": 0.12, "gripR": 0.12})
	RISE = P(STAND, {"pelvis": Vector3(0.0, -0.07, -0.26), "ppitch": 16.0, "lean": 8.0, "hpitch": -12.0,
			"handL": ["c", Vector3(0.28, 0.16, -0.60)], "handR": ["c", Vector3(-0.28, 0.16, -0.60)], "gripL": 0.4, "gripR": 0.4})
	CONSOLE = {"pelvis": Vector3(0.0, 0.02, -0.025), "lean": 8.0, "hpitch": 17.0,
			"footL": ["w", Vector3(0.14, 0.01, 0)], "fyawL": 12.0, "footR": ["w", Vector3(-0.15, -0.03, 0)], "fyawR": 15.0,
			"handL": ["w", CONSOLE_WRIST], "elbowL": Vector3(0.32, -0.40, -1.0), "wristL": -8.0, "gripL": 0.35,
			"handR": ["w", Vector3(-CONSOLE_WRIST.x, CONSOLE_WRIST.y, CONSOLE_WRIST.z)], "elbowR": Vector3(-0.32, -0.40, -1.0),
			"wristR": -8.0, "gripR": 0.35}
	AXE_GUARD = {"pelvis": Vector3(0.0, 0.0, -0.11), "pyaw": -22.0, "lean": 8.0, "hpitch": 4.0,
			"footL": ["w", Vector3(0.13, 0.22, 0)], "fyawL": -8.0, "footR": ["w", Vector3(-0.17, -0.22, 0)], "fyawR": 40.0,
			"kneeL": Vector3(0.25, 1.0, 0.0), "kneeR": Vector3(-0.25, 1.0, 0.0),
			"handR": ["w", Vector3(-0.1, 0.34, 1.0)], "elbowR": Vector3(-0.8, -0.3, -0.6), "elbowL": Vector3(0.8, -0.4, -0.6),
			"gripR": 1.0, "gripL": 1.0}
	AXE_STRIDE = {"footL": ["w", Vector3(0.15, 0.36, 0)], "fyawL": -14.0, "footR": ["w", Vector3(-0.19, -0.26, 0.02)], "fyawR": 30.0,
			"fpitchR": 24.0}
	THRONE = {"pelvis": Vector3(0.0, -THRONE_BACK, THRONE_SEAT + 0.14 - Bones.PELVIS_Z), "pyaw": 0.0, "lean": -8.0, "hpitch": 12.0,
			"twist": 0.0,
			"footL": ["w", Vector3(0.22, 0.0, 0)], "fyawL": 16.0, "kneeL": Vector3(0.45, 1.0, 0.1),
			"footR": ["w", Vector3(-0.22, 0.0, 0)], "fyawR": 16.0, "kneeR": Vector3(-0.45, 1.0, 0.1),
			"handL": ["w", Vector3(0.24, -0.06, 0.74)], "elbowL": Vector3(0.6, -1.0, -0.3), "wristL": -30.0, "gripL": 0.45,
			"handR": ["w", Vector3(-0.26, -0.04, 0.8)], "elbowR": Vector3(-0.6, -1.0, -0.3), "gripR": 1.0}
	DIVE = {"pelvis": Vector3(0.0, -0.35, 0.02), "ppitch": 90.0, "lean": 0.0, "hpitch": -30.0, "gripL": 0.1, "gripR": 0.1,
			"footL": ["p", Vector3(0.06, 0.0, -0.86)], "fpitchL": 80.0, "fyawL": 4.0, "kneeL": Vector3(0.1, 1.0, 0.0),
			"footR": ["p", Vector3(-0.06, 0.0, -0.86)], "fpitchR": 80.0, "fyawR": 4.0, "kneeR": Vector3(-0.1, 1.0, 0.0)}
	GUNS = {
		# the rifle carried / aimed: [space, grip (left, fwd, up), muzzle direction, top, hands]
		"automaton": {
			"idle": {"gun": ["c", Vector3(-0.15, 0.28, -0.42), Vector3(0.80, 0.52, -0.30), Vector3(0.15, 0.1, 1.0), "both"],
					"pelvis": Vector3(0, 0, -0.018), "twist": -6.0,
					"footL": ["w", Vector3(0.155, 0.02, 0)], "footR": ["w", Vector3(-0.155, -0.02, 0)], "fyawL": 14.0, "fyawR": 14.0},
			"aim": {"gun": ["c", Vector3(-0.18, 0.29, -0.215), Vector3(0.12, 1.0, 0.0), Vector3(0, 0, 1), "both"],
					"pelvis": Vector3(0, 0.0, -0.07), "pyaw": -22.0, "twist": 14.0,
					"lean": 5.0, "footL": ["w", Vector3(0.12, 0.16, 0)], "fyawL": 0.0, "footR": ["w", Vector3(-0.14, -0.14, 0)],
					"fyawR": 30.0, "hpitch": 3.0}},
		"pirate": {
			"idle": {"gun": ["c", Vector3(-0.30, 0.10, -0.66), Vector3(0.10, 0.42, -1.0), Vector3(0.0, 1.0, 0.4), "right"],
					"pelvis": Vector3(0, 0, -0.018),
					"handL": ["c", Vector3(0.285, 0.03, -0.65)], "footL": ["w", Vector3(0.15, 0.0, 0)], "footR": ["w", Vector3(-0.15, 0.0, 0)],
					"fyawL": 13.0, "fyawR": 13.0},
			"aim": {"gun": ["c", Vector3(-0.17, 0.24, -0.26), Vector3(0.14, 1.0, 0.0), Vector3(0, 0, 1), "both"],
					"pelvis": Vector3(0, 0.0, -0.08), "pyaw": -24.0, "twist": 14.0,
					"lean": 7.0, "footL": ["w", Vector3(0.12, 0.17, 0)], "fyawL": 0.0, "footR": ["w", Vector3(-0.14, -0.15, 0)],
					"fyawR": 30.0, "hpitch": 3.0}},
	}
	STOW = {"automaton": ["tR", HOLSTER[0], HOLSTER[1], HOLSTER[2], "none"]}


static func P(base: Dictionary, over: Dictionary = {}) -> Dictionary:
	var d := base.duplicate()
	d.merge(over, true)
	return d


func full(p: Dictionary) -> Dictionary:
	return R.full(p)


func K(keys: Array) -> Array:
	return R.frames_of(keys)


static func _t(target: Array, q: Vector3) -> Array:
	return [target[0], q]


# ------------------------------------------------------------------ standing

func breathe(base: Dictionary, n: int, o: Dictionary = {}) -> Array:
	var amp: float = o.get("amp", 0.007)
	var arms: float = o.get("arms", 0.006)
	var out := []
	for i in n:
		var s := sin(TAU * i / n)
		var p := full(base)
		var pv: Vector3 = p["pelvis"]
		p["pelvis"] = Vector3(pv.x, pv.y, pv.z + amp * s)
		p["lean"] = p["lean"] + 1.2 * s
		for h in ["handL", "handR"]:
			var q: Vector3 = p[h][1]
			p[h] = [p[h][0], Vector3(q.x, q.y, q.z + arms * sin(TAU * i / n - 0.6))]
		out.append(p)
	return out


func bounce(base: Dictionary, n: int) -> Array:
	var out := []
	for i in n:
		var a := TAU * i / n
		var p := full(base)
		var pv: Vector3 = p["pelvis"]
		p["pelvis"] = Vector3(pv.x, pv.y + 0.012 * sin(a), pv.z + 0.014 * cos(2 * a))
		p["twist"] = 3.0 * sin(a)
		var q: Vector3 = p["handL"][1]
		p["handL"] = [p["handL"][0], Vector3(q.x, q.y + 0.02 * sin(a + 0.5), q.z + 0.012 * cos(a))]
		q = p["handR"][1]
		p["handR"] = [p["handR"][0], Vector3(q.x, q.y + 0.012 * sin(a + 2.0), q.z + 0.01 * cos(a + 1.0))]
		out.append(p)
	return out


# ------------------------------------------------------------------ walking and running

static func _foot_walk(ph: float, L: float, lift: float) -> Vector3:
	var st := 0.58
	if ph < st:
		var s := ph / st
		var fwd := L * (0.5 - s)
		var pitch := -14.0 * maxf(0.0, 1 - s / 0.18) + 28.0 * maxf(0.0, (s - 0.72) / 0.28)
		var up := 0.035 * maxf(0.0, (s - 0.8) / 0.2)
		return Vector3(fwd, up, pitch)
	var s2 := (ph - st) / (1 - st)
	var e := s2 * s2 * (3 - 2 * s2)
	var fwd2 := L * (-0.5 + e)
	var up2 := 0.035 * (1 - s2) + lift * pow(sin(PI * s2), 1.2)
	var pitch2 := 28.0 * (1 - s2) ** 2 * (1 - s2) + 30.0 * sin(PI * s2) * (1 - s2) - 14.0 * s2 * s2
	return Vector3(fwd2, up2, pitch2)


func walk(n: int, o: Dictionary = {}) -> Array:
	var gun = o.get("gun", null)
	var L: float = o.get("L", 0.62)
	var arm: float = o.get("arm", 0.17)
	var hx: float = o.get("hx", 0.29)
	var hz: float = o.get("hz", -0.625)
	var grip: float = o.get("grip", 0.35)
	var out := []
	for i in n:
		var u := i / float(n)
		var c := cos(TAU * u)
		var s2 := sin(TAU * u)
		var fl := _foot_walk(fmod(u, 1.0), L, 0.10)
		var fr := _foot_walk(fmod(u + 0.5, 1.0), L, 0.10)
		var p := {
			"pelvis": Vector3(0.012 * s2, 0.0, -0.04 + 0.018 * cos(2 * TAU * u + 0.5)),
			"pyaw": -5.0 * c, "proll": 2.5 * s2, "twist": 11.0 * c, "lean": 4.0,
			"footL": ["w", Vector3(0.10, fl.x, fl.y)], "fpitchL": fl.z, "fyawL": 6.0,
			"footR": ["w", Vector3(-0.10, fr.x, fr.y)], "fpitchR": fr.z, "fyawR": 6.0,
			"handL": ["c", Vector3(hx, 0.03 - arm * c, hz + 0.03 * absf(c))],
			"handR": ["c", Vector3(-hx, 0.03 + arm * c, hz + 0.03 * absf(c))],
			"gripL": grip, "gripR": grip}
		if gun:
			p["gun"] = gun["gun"]
			p["twist"] = 4.0 * c
			var g: Array = p["gun"]
			var g1: Vector3 = g[1]
			p["gun"] = [g[0], Vector3(g1.x, g1.y, g1.z + float(o.get("gbob", 0.01)) * cos(2 * TAU * u)), g[2], g[3], g[4]]
		if o.has("aim"):   # (walking with the rifle at the shoulder: the chest steadied on the sights, knees soft)
			var pv: Vector3 = p["pelvis"]
			p["pelvis"] = Vector3(pv.x * 0.6, pv.y, pv.z + float(o.get("pz", 0.0)))
			p["pyaw"] = float(o.get("pyaw0", 0.0)) - 3.0 * c
			p["twist"] = float(o.get("twist0", 0.0)) + 2.5 * c   # (the hips swing, the chest hardly: the muzzle steady)
			p["proll"] = 1.5 * s2
			p["lean"] = float(o.get("lean", 6.0))
			p["hpitch"] = float(o.get("hpitch", 3.0))
			p["kneeL"] = Vector3(0.12, 1.0, 0.1)
			p["kneeR"] = Vector3(-0.12, 1.0, 0.1)
		out.append(full(p))
	if o.get("reverse", false):   # (backwards: the same steps played back - the toes down first, the heel after)
		out.reverse()
	return out


static func _foot_run(ph: float, L: float, lift: float) -> Vector3:
	var st := 0.36
	if ph < st:
		var s := ph / st
		return Vector3(L * (0.36 - 0.86 * s), 0.02 * maxf(0.0, (s - 0.7) / 0.3),
				-8.0 * maxf(0.0, 1 - s / 0.2) + 45.0 * maxf(0.0, (s - 0.55) / 0.45))
	var s2 := (ph - st) / (1 - st)
	var e := s2 * s2 * (3 - 2 * s2)
	var fwd := L * (-0.5 + 0.86 * e)
	var up := 0.02 + lift * pow(sin(PI * minf(1.0, s2 * 1.15)), 1.1) + 0.16 * sin(PI * s2) * (1 - s2)
	var pitch := 45.0 * (1 - s2) + 35.0 * sin(PI * s2) - 8.0 * s2
	return Vector3(fwd, up, pitch)


func run(n: int, o: Dictionary = {}) -> Array:
	var gun = o.get("gun", null)
	var L: float = o.get("L", 1.0)
	var out := []
	for i in n:
		var u := i / float(n)
		var c := cos(TAU * u)
		var s2 := sin(TAU * u)
		var fl := _foot_run(fmod(u, 1.0), L, 0.16)
		var fr := _foot_run(fmod(u + 0.5, 1.0), L, 0.16)
		var p := {
			"pelvis": Vector3(0.01 * s2, 0.02, -0.07 + 0.035 * cos(2 * TAU * u + 1.9)),
			"pyaw": -9.0 * c, "proll": 3.0 * s2, "twist": 20.0 * c, "lean": 14.0, "hpitch": -6.0,
			"footL": ["w", Vector3(0.085, fl.x, fl.y)], "fpitchL": fl.z, "fyawL": 3.0,
			"footR": ["w", Vector3(-0.085, fr.x, fr.y)], "fpitchR": fr.z, "fyawR": 3.0,
			"kneeL": Vector3(0.05, 1.0, 0.0), "kneeR": Vector3(-0.05, 1.0, 0.0),
			"handL": ["c", Vector3(0.25, 0.14 - 0.24 * c, -0.44 - 0.05 * c)], "elbowL": Vector3(0.3, -1.0, -0.2),
			"handR": ["c", Vector3(-0.25, 0.14 + 0.24 * c, -0.44 + 0.05 * c)], "elbowR": Vector3(-0.3, -1.0, -0.2),
			"gripL": 1.0, "gripR": 1.0}
		if gun:
			p["gun"] = gun["gun"]
			p["twist"] = 7.0 * c
			var g: Array = p["gun"]
			var g1: Vector3 = g[1]
			p["gun"] = [g[0], Vector3(g1.x, g1.y, g1.z + 0.018 * cos(2 * TAU * u)), g[2], g[3], g[4]]
		out.append(full(p))
	return out


## A side-step with the rifle up (`sgn` 1: to its left, -1: to its right), `n` frames a cycle, `D` m a cycle: step and close -
## the leading foot steps out (a lift, the toes first), the weight follows, the trailing foot closes up to it - never
## crossing; the hips dip as the stance widens and sway over the foot that bears the weight, the chest kept on the sights.
func strafe(n: int, sgn: float, aim: Dictionary, D := 0.5) -> Array:
	var lead_w := 0.40     # (the cycle's share each foot is in the air)
	var narrow := 0.17     # m between the ankles when closed up
	var raw := []          # [lead, trail] along the way it goes, the root's frame, before centring
	var mid := 0.0
	for i in n:
		var u := i / float(n)
		var sl := clampf(u / lead_w, 0.0, 1.0)
		var st := clampf((u - 0.5) / lead_w, 0.0, 1.0)
		var lead := D * (sl * sl * (3.0 - 2.0 * sl)) - D * u
		var trail := D * (st * st * (3.0 - 2.0 * st)) - D * u
		raw.append([lead, trail, sl, st])
		mid += (lead + trail) * 0.5
	mid /= n
	var out := []
	var lk := "footL" if sgn > 0.0 else "footR"
	var tk := "footR" if sgn > 0.0 else "footL"
	for i in n:
		var r: Array = raw[i]
		var lead: float = r[0] - mid + narrow * 0.5
		var trail: float = r[1] - mid - narrow * 0.5
		var gap := lead - trail - narrow   # (0 closed up .. D wide)
		var sl: float = r[2]
		var st: float = r[3]
		var lift_l := 0.075 * sin(PI * sl) if sl > 0.0 and sl < 1.0 else 0.0
		var lift_t := 0.06 * sin(PI * st) if st > 0.0 and st < 1.0 else 0.0
		var w_lead := 0.5
		if sl > 0.0 and sl < 1.0:
			w_lead = 0.15 + 0.35 * sl   # (in the air: the weight on the trailing foot, moving over)
		elif st > 0.0 and st < 1.0:
			w_lead = 0.85 - 0.35 * st   # (the trailing foot up: all on the leading one)
		elif sl >= 1.0 and st <= 0.0:
			w_lead = 0.7
		var hip_x := lerpf(trail, lead, w_lead) * 0.35   # (the hips over the foot that bears)
		var p := P(aim, {
			"pelvis": Vector3(sgn * hip_x, 0.0, -0.085 - 0.07 * gap / D + 0.012 * (lift_l + lift_t) / 0.075),
			"pyaw": -12.0, "twist": 2.0, "proll": sgn * 4.0 * (w_lead - 0.5), "lean": 8.0, "hpitch": 3.0,
			lk: ["w", Vector3(sgn * lead, 0.04, lift_l)], tk: ["w", Vector3(sgn * trail, -0.05, lift_t)],
			"fpitch" + lk.right(1): 16.0 * sin(PI * sl) if sl < 1.0 else 0.0,
			"fpitch" + tk.right(1): 12.0 * sin(PI * st) if st < 1.0 and st > 0.0 else 0.0,
			"fyawL": 10.0, "fyawR": 22.0,
			"kneeL": Vector3(0.35, 1.0, 0.0), "kneeR": Vector3(-0.35, 1.0, 0.0)})
		var g: Array = p["gun"]
		var g1: Vector3 = g[1]
		p["gun"] = [g[0], Vector3(g1.x, g1.y, g1.z + 0.004 * sin(4.0 * PI * i / n)), g[2], g[3], g[4]]
		out.append(full(p))
	return out


# ------------------------------------------------------------------ crouched, lying flat

## A walk's poses crouched (sneaking): the hips low, the chest bent over the knees, the head up - the feet where they were.
func crouched(poses: Array) -> Array:
	var out := []
	for p0: Dictionary in poses:
		var p := p0.duplicate()
		var pv: Vector3 = p["pelvis"]
		p["pelvis"] = Vector3(pv.x, pv.y - 0.06, pv.z - 0.30)
		p["lean"] = float(p.get("lean", 0.0)) + 16.0
		p["hpitch"] = float(p.get("hpitch", 0.0)) - 10.0
		p["kneeL"] = Vector3(0.3, 1.0, 0.0)
		p["kneeR"] = Vector3(-0.3, 1.0, 0.0)
		out.append(full(p))
	return out


## Lying flat on its front (prone): the body along the ground, up on its forearms - the hands before the head - the head
## raised to look ahead, the legs out behind, toes down.
func _prone(o: Dictionary = {}) -> Dictionary:
	var p := {"pelvis": Vector3(0.0, -0.42, -0.80), "ppitch": 88.0, "pyaw": 0.0, "proll": 0.0, "lean": -14.0, "twist": 0.0,
			"hpitch": -48.0,
			"footL": ["p", Vector3(0.15, 0.02, -0.86)], "fpitchL": 78.0, "fyawL": 6.0, "kneeL": Vector3(0.3, 0.0, -1.0),
			"footR": ["p", Vector3(-0.15, 0.02, -0.86)], "fpitchR": 78.0, "fyawR": 6.0, "kneeR": Vector3(-0.3, 0.0, -1.0),
			"handL": ["c", Vector3(0.12, 0.24, 0.30)], "elbowL": Vector3(1.0, 0.6, -0.3), "wristL": 0.0, "gripL": 0.4,
			"handR": ["c", Vector3(-0.12, 0.24, 0.30)], "elbowR": Vector3(-1.0, 0.6, -0.3), "wristR": 0.0, "gripR": 0.4}
	return P(p, o)


func prone_idle(n := 48) -> Array:
	var out := []
	for i in n:
		var s := sin(TAU * i / n)
		var p := full(_prone())
		p["lean"] = float(p["lean"]) + 1.2 * s   # (its back rising and falling)
		p["hyaw"] = 6.0 * sin(TAU * i / n * 0.5)   # (looking about, slowly)
		out.append(p)
	return out


## The crawl on its belly: each forearm reaching forward in turn and pulling, the knee on the same side drawn up and
## pushing; the hips rocking with it.
func prone_crawl(n := 40) -> Array:
	var out := []
	for i in n:
		var u := i / float(n)
		var a := TAU * u
		var c := cos(a)
		var p := full(_prone({"pyaw": 7.0 * c, "proll": 4.0 * c, "twist": -6.0 * c}))
		for sd in [["L", 1.0, 0.0], ["R", -1.0, PI]]:
			var k: String = sd[0]
			var sx: float = sd[1]
			var w := cos(a + float(sd[2]))   # (1: this side reaching, -1: pulled back)
			p["hand" + k] = ["c", Vector3(sx * (0.16 + 0.04 * w), 0.24 - 0.04 * maxf(w, 0.0), 0.30 + 0.12 * w)]
			var draw := maxf(-w, 0.0)   # (the knee drawn up while this arm pulls)
			p["foot" + k] = ["p", Vector3(sx * (0.15 + 0.18 * draw), 0.02 + 0.04 * draw, -0.86 + 0.30 * draw)]
			p["knee" + k] = Vector3(sx * (0.3 + 0.7 * draw), 0.0, -1.0)
		out.append(p)
	return out


# ------------------------------------------------------------------ martial arts

func jab() -> Array:
	var hit := P(G, {"pelvis": Vector3(0.0, 0.06, -0.10), "pyaw": -36.0, "twist": -10.0, "lean": 9.0,
			"handL": ["w", Vector3(0.03, FWD, 1.46)], "elbowL": Vector3(0.6, -0.2, -0.8), "handR": ["c", Vector3(-0.12, 0.25, -0.09)]})
	return K([[0, G], [3, hit, "i"], [5, hit], [9, G, "o"]])


func cross() -> Array:
	var wind := P(G, {"twist": -8.0, "handR": ["c", Vector3(-0.16, 0.24, -0.10)]})
	var hit := P(G, {"pelvis": Vector3(0.03, 0.12, -0.12), "pyaw": 4.0, "twist": 30.0, "lean": 10.0,
			"footR": ["w", Vector3(-0.12, -0.20, 0.03)], "fyawR": 10.0, "fpitchR": 38.0,
			"handR": ["w", Vector3(-0.03, FWD + 0.03, 1.47)], "elbowR": Vector3(-0.6, -0.2, -0.8),
			"handL": ["c", Vector3(0.15, 0.24, -0.08)], "elbowL": Vector3(0.6, -0.2, -1.0)})
	return K([[0, G], [2, wind], [5, hit, "i"], [7, hit], [11, G, "o"]])


func hook() -> Array:
	var wind := P(G, {"twist": -22.0, "pelvis": Vector3(0.02, 0.0, -0.12), "handL": ["c", Vector3(0.24, 0.20, -0.14)],
			"elbowL": Vector3(1.0, -0.4, -0.3)})
	var mid := P(G, {"pelvis": Vector3(0.0, 0.05, -0.11), "pyaw": -10.0, "twist": 10.0,
			"handL": ["c", Vector3(0.20, 0.36, -0.12)], "elbowL": Vector3(1.0, 0.0, 0.1)})
	var hit := P(G, {"pelvis": Vector3(-0.02, 0.08, -0.11), "pyaw": 2.0, "twist": 38.0, "fyawL": -45.0, "fpitchL": 10.0,
			"handL": ["c", Vector3(-0.06, 0.36, -0.11)], "elbowL": Vector3(1.0, 0.2, 0.1), "handR": ["c", Vector3(-0.12, 0.24, -0.08)]})
	return K([[0, G], [3, wind], [5, mid, "i"], [7, hit, "l"], [8, hit], [12, G, "o"]])


func uppercut() -> Array:
	var dip := P(G, {"pelvis": Vector3(-0.03, 0.02, -0.24), "twist": -20.0, "lean": 18.0, "handR": ["c", Vector3(-0.27, 0.20, -0.46)],
			"elbowR": Vector3(-0.8, -1.0, -0.2), "hpitch": -8.0})
	var hit := P(G, {"pelvis": Vector3(0.02, 0.10, -0.03), "pyaw": 0.0, "twist": 34.0, "lean": -6.0,
			"footR": ["w", Vector3(-0.12, -0.18, 0.04)], "fyawR": 10.0, "fpitchR": 40.0, "fpitchL": 6.0,
			"handR": ["w", Vector3(0.0, 0.50, 1.68)], "elbowR": Vector3(-0.5, -0.2, -1.0), "handL": ["c", Vector3(0.15, 0.23, -0.09)],
			"elbowL": Vector3(0.6, -0.2, -1.0), "hpitch": -4.0})
	var rise := P(hit, {"pelvis": Vector3(0.0, 0.07, -0.10), "twist": 18.0, "lean": 4.0, "handR": ["w", Vector3(-0.10, 0.44, 1.32)],
			"elbowR": Vector3(-0.7, -0.6, -0.5)})
	return K([[0, G], [4, dip], [6, rise, "i"], [7, hit, "o"], [9, hit], [13, G, "o"]])


func elbow() -> Array:
	var wind := P(G, {"twist": -15.0, "handR": ["c", Vector3(-0.22, 0.18, -0.14)]})
	var hit := P(G, {"pelvis": Vector3(0.02, 0.16, -0.13), "pyaw": 6.0, "twist": 42.0, "lean": 12.0,
			"footR": ["w", Vector3(-0.11, -0.16, 0.03)], "fyawR": 5.0, "fpitchR": 35.0,
			"handR": ["c", Vector3(0.06, 0.26, -0.12)], "elbowR": Vector3(-0.5, 1.0, 0.15), "handL": ["c", Vector3(0.16, 0.22, -0.08)],
			"elbowL": Vector3(0.6, -0.2, -1.0)})
	return K([[0, G], [2, wind], [5, hit, "i"], [7, hit], [10, G, "o"]])


func knee() -> Array:
	var grab := P(G, {"pelvis": Vector3(0.0, 0.10, -0.08), "pyaw": -10.0, "lean": 10.0,
			"handL": ["w", Vector3(0.14, 0.62, 1.52)], "handR": ["w", Vector3(-0.14, 0.62, 1.52)], "gripL": 0.3, "gripR": 0.3})
	var hit := P(G, {"pelvis": Vector3(0.02, 0.20, -0.02), "pyaw": 8.0, "lean": -12.0, "fpitchL": 18.0,
			"footR": ["p", Vector3(-0.02, 0.30, -0.36)], "kneeR": Vector3(0.0, 1.0, 0.9), "fpitchR": 55.0,
			"handL": ["w", Vector3(0.12, 0.45, 1.25)], "handR": ["w", Vector3(-0.12, 0.45, 1.25)], "gripL": 0.6, "gripR": 0.6})
	return K([[0, G], [3, grab], [6, hit, "i"], [8, hit], [12, G, "o"]])


func front() -> Array:
	var chamber := P(G, {"pelvis": Vector3(0.02, 0.05, -0.05), "pyaw": -8.0, "ppitch": -12.0, "lean": 12.0,
			"footR": ["p", Vector3(-0.03, 0.11, -0.535)], "kneeR": Vector3(0.0, 1.0, 0.8), "fpitchR": 40.0,
			"handL": ["c", Vector3(0.16, 0.28, -0.14)], "handR": ["c", Vector3(-0.24, 0.20, -0.20)], "elbowR": Vector3(-0.7, -0.5, -0.6)})
	var hit := P(G, {"pelvis": Vector3(0.02, 0.12, -0.04), "pyaw": 4.0, "ppitch": -25.0, "lean": 9.0,
			"footR": ["p", Vector3(-0.02, 0.76, -0.40)], "kneeR": Vector3(0.0, 0.6, 1.0), "fpitchR": -55.0,
			"handL": ["c", Vector3(0.20, 0.22, -0.16)], "handR": ["c", Vector3(-0.30, 0.04, -0.34)], "elbowR": Vector3(-0.4, -1.0, -0.2)})
	var back := P(hit, {"ppitch": -20.0, "lean": 8.0, "footR": ["p", Vector3(-0.03, 0.50, -0.50)], "kneeR": Vector3(0.0, 0.8, 1.0),
			"fpitchR": -10.0})
	return K([[0, G], [4, chamber], [6, hit, "i"], [8, hit], [9, back], [10, chamber], [13, G, "o"]])


func side() -> Array:
	var turn := P(G, {"pelvis": Vector3(0.03, 0.04, -0.06), "pyaw": 50.0, "twist": -10.0, "fyawL": 75.0,
			"footR": ["p", Vector3(-0.22, 0.10, -0.42)], "kneeR": Vector3(-0.4, 1.0, 0.6), "fpitchR": 10.0,
			"handL": ["c", Vector3(0.16, 0.22, -0.12)], "handR": ["c", Vector3(-0.15, 0.27, -0.14)], "elbowR": Vector3(-0.7, -0.3, -0.8)})
	var hit := P(G, {"pelvis": Vector3(0.05, 0.10, -0.06), "pyaw": 84.0, "twist": -6.0, "bend": 30.0, "fyawL": 110.0, "proll": -16.0,
			"footR": ["p", Vector3(-0.86, 0.0, -0.02)], "kneeR": Vector3(0.0, 1.0, 0.3), "fpitchR": -25.0,
			"handL": ["c", Vector3(0.18, 0.20, -0.10)], "elbowL": Vector3(0.7, -0.3, -0.8), "handR": ["c", Vector3(-0.34, 0.04, -0.34)],
			"elbowR": Vector3(-0.6, -0.8, -0.2)})
	return K([[0, G], [5, turn], [7, hit, "i"], [9, hit], [11, turn], [15, G, "o"]])


func round_() -> Array:
	var chamber := P(G, {"pelvis": Vector3(0.03, 0.03, -0.05), "pyaw": 10.0, "fyawL": 40.0, "bend": 8.0,
			"footR": ["p", Vector3(-0.30, 0.02, -0.26)], "kneeR": Vector3(-0.6, 1.0, 0.6), "fpitchR": 40.0,
			"handL": ["c", Vector3(0.14, 0.24, -0.10)], "handR": ["c", Vector3(-0.28, 0.20, -0.20)], "elbowR": Vector3(-0.9, -0.5, -0.4)})
	var hit := P(G, {"pelvis": Vector3(0.05, 0.08, -0.04), "pyaw": 74.0, "twist": -4.0, "bend": 26.0, "fyawL": 115.0, "proll": -18.0,
			"footR": ["p", Vector3(-0.84, 0.16, 0.22)], "kneeR": Vector3(-0.3, 1.0, 0.3), "fpitchR": 50.0,
			"handL": ["c", Vector3(0.16, 0.22, -0.08)], "handR": ["c", Vector3(-0.34, -0.10, -0.30)], "elbowR": Vector3(-0.3, -1.0, 0.0)})
	var past := P(hit, {"pyaw": 96.0, "footR": ["p", Vector3(-0.70, 0.30, 0.10)]})
	return K([[0, G], [5, chamber], [8, hit, "i"], [9, past, "l"], [12, P(chamber, {"pyaw": 40.0, "kneeR": Vector3(-0.3, 1.0, 0.6)})],
			[16, G, "o"]])


func spin() -> Array:
	var t1 := P(G, {"pelvis": Vector3(0.0, 0.03, -0.10), "pyaw": -110.0, "twist": -25.0, "fyawL": -70.0, "fyawR": 10.0,
			"footR": ["w", Vector3(0.02, -0.02, 0.0)], "handL": ["c", Vector3(0.14, 0.22, -0.12)], "handR": ["c", Vector3(-0.14, 0.22, -0.12)],
			"hyaw": -60.0})
	var t2 := P(G, {"pelvis": Vector3(0.02, 0.06, -0.08), "pyaw": -178.0, "twist": -20.0, "lean": 18.0, "fyawL": -150.0,
			"footR": ["p", Vector3(-0.06, -0.30, -0.42)], "kneeR": Vector3(0.0, 1.0, 0.2), "fpitchR": 20.0,
			"handL": ["c", Vector3(0.16, 0.22, -0.12)], "handR": ["c", Vector3(-0.16, 0.20, -0.14)], "hyaw": -80.0})
	var hit := P(G, {"pelvis": Vector3(0.02, 0.10, -0.07), "pyaw": -186.0, "twist": -10.0, "lean": 40.0, "fyawL": -170.0,
			"footR": ["p", Vector3(-0.03, -0.86, 0.05)], "kneeR": Vector3(0.0, 1.0, -0.2), "fpitchR": 20.0,
			"handL": ["c", Vector3(0.20, 0.22, -0.14)], "handR": ["c", Vector3(-0.20, 0.20, -0.16)], "hyaw": -95.0})
	var t3 := P(G, {"pelvis": Vector3(0.0, 0.05, -0.08), "pyaw": -290.0, "twist": 0.0, "fyawL": -250.0, "fyawR": 40.0,
			"footR": ["w", Vector3(-0.10, 0.10, 0.02)], "hyaw": -250.0, "handL": ["c", Vector3(0.14, 0.25, -0.12)]})
	var end := P(G, {"pyaw": -388.0, "fyawL": -372.0, "fyawR": 48.0, "hyaw": -360.0})
	return K([[0, G], [4, t1], [7, t2, "l"], [9, hit, "i"], [11, hit], [15, t3], [18, end, "o"]])


func sweep() -> Array:
	var down := P(G, {"pelvis": Vector3(0.04, 0.02, -0.46), "pyaw": -60.0, "lean": 24.0,
			"footL": ["w", Vector3(0.10, 0.12, 0)], "fyawL": -30.0, "fpitchL": 18.0, "kneeL": Vector3(0.4, 1.0, 0.0),
			"footR": ["p", Vector3(-0.40, -0.30, -0.36)], "kneeR": Vector3(-0.5, 0.3, 1.0), "fpitchR": 10.0,
			"handL": ["w", Vector3(0.28, 0.34, 0.10)], "gripL": 0.2, "wristL": -50.0, "handR": ["c", Vector3(-0.20, 0.16, -0.20)],
			"hpitch": -10.0})
	var s1 := P(down, {"pyaw": -10.0, "footR": ["p", Vector3(-0.84, -0.10, -0.40)], "kneeR": Vector3(0.0, 0.3, 1.0), "fpitchR": 20.0})
	var s2 := P(down, {"pyaw": 80.0, "footR": ["p", Vector3(-0.84, 0.05, -0.40)], "kneeR": Vector3(0.0, 0.3, 1.0), "fpitchR": 20.0,
			"handL": ["w", Vector3(0.22, 0.30, 0.10)]})
	var s3 := P(down, {"pyaw": 140.0, "footR": ["p", Vector3(-0.70, 0.10, -0.40)], "kneeR": Vector3(0.0, 0.3, 1.0)})
	var up := P(G, {"pelvis": Vector3(0.0, 0.0, -0.30), "pyaw": -28.0 + 360.0, "fyawL": -12.0, "fyawR": 48.0, "hyaw": 360.0})
	var end := P(G, {"pyaw": -28.0 + 360.0, "hyaw": 360.0})
	return K([[0, G], [5, down], [7, s1, "i"], [10, s2, "l"], [12, s3, "o"], [15, up], [18, end, "o"]])


func flykick() -> Array:
	var crouch := P(G, {"pelvis": Vector3(0.0, 0.0, -0.30), "lean": 22.0, "pyaw": -10.0, "handL": ["c", Vector3(0.24, -0.10, -0.40)],
			"handR": ["c", Vector3(-0.24, -0.10, -0.40)]})
	var rise := P(G, {"pelvis": Vector3(0.0, 0.08, 0.0), "air": 0.30, "pyaw": 0.0, "lean": 0.0,
			"footL": ["p", Vector3(0.03, 0.05, -0.62)], "kneeL": Vector3(0.1, 1.0, 0.2), "fpitchL": 40.0,
			"footR": ["p", Vector3(-0.03, 0.25, -0.50)], "kneeR": Vector3(0.0, 1.0, 0.6), "fpitchR": 40.0,
			"handL": ["c", Vector3(0.30, 0.20, -0.10)], "handR": ["c", Vector3(-0.30, 0.10, -0.20)]})
	var hit := P(G, {"pelvis": Vector3(0.0, 0.10, -0.02), "air": 0.62, "pyaw": 40.0, "lean": -28.0, "bend": 6.0,
			"footR": ["p", Vector3(-0.22, 0.84, -0.02)], "kneeR": Vector3(-0.2, 0.6, 1.0), "fpitchR": -30.0,
			"footL": ["p", Vector3(0.10, 0.22, -0.40)], "kneeL": Vector3(0.6, 1.0, 0.5), "fpitchL": 50.0,
			"handL": ["c", Vector3(0.34, 0.06, -0.20)], "elbowL": Vector3(1.0, -0.5, 0.0), "handR": ["c", Vector3(-0.34, -0.14, -0.26)],
			"elbowR": Vector3(-1, -1, 0)})
	var fall_ := P(hit, {"air": 0.34, "lean": -14.0})
	var land := P(G, {"pelvis": Vector3(0.0, 0.04, -0.28), "lean": 20.0, "handL": ["c", Vector3(0.26, 0.20, -0.30)],
			"handR": ["c", Vector3(-0.26, 0.16, -0.30)]})
	return K([[0, G], [4, crouch], [7, rise, "o"], [9, hit, "i"], [12, hit], [14, fall_], [16, land, "i"], [20, G, "o"]])


func palm() -> Array:
	var wind := P(G, {"pelvis": Vector3(0.0, -0.05, -0.16), "pyaw": -34.0, "lean": 4.0,
			"handL": ["c", Vector3(0.16, 0.08, -0.30)], "handR": ["c", Vector3(-0.16, 0.08, -0.30)], "gripL": 0.1, "gripR": 0.1,
			"wristL": -50.0, "wristR": -50.0})
	var hit := P(G, {"pelvis": Vector3(0.0, 0.22, -0.20), "pyaw": -10.0, "lean": 14.0,
			"footL": ["w", Vector3(0.10, 0.36, 0)], "footR": ["w", Vector3(-0.13, -0.24, 0.03)], "fpitchR": 34.0, "fyawR": 25.0,
			"handL": ["w", Vector3(0.07, FWD, 1.30)], "handR": ["w", Vector3(-0.07, FWD, 1.24)], "elbowL": Vector3(1.0, -0.3, -0.5),
			"elbowR": Vector3(-1.0, -0.3, -0.5), "gripL": 0.0, "gripR": 0.0, "wristL": -75.0, "wristR": -75.0})
	return K([[0, G], [4, wind], [7, hit, "i"], [10, hit], [14, G, "o"]])


# ------------------------------------------------------------------ the leap

func leap() -> Array:
	var crouch := P(G, {"pelvis": Vector3(0.0, -0.02, -0.34), "pyaw": -8.0, "lean": 30.0, "hpitch": -14.0,
			"footL": ["w", Vector3(0.10, 0.10, 0)], "footR": ["w", Vector3(-0.11, -0.10, 0.02)], "fpitchR": 20.0, "fyawR": 20.0,
			"handL": ["c", Vector3(0.26, -0.22, -0.34)], "handR": ["c", Vector3(-0.26, -0.22, -0.34)]})
	var launch := P(G, {"pelvis": Vector3(0.0, 0.10, 0.0), "air": 0.25, "pyaw": 0.0, "lean": -4.0, "ppitch": 10.0,
			"footL": ["p", Vector3(0.02, -0.12, -0.84)], "fpitchL": 60.0, "footR": ["p", Vector3(-0.02, -0.20, -0.82)], "fpitchR": 60.0,
			"handL": ["c", Vector3(0.24, 0.30, 0.28)], "handR": ["c", Vector3(-0.24, 0.30, 0.28)], "elbowL": Vector3(1, -0.3, -0.3),
			"elbowR": Vector3(-1, -0.3, -0.3)})
	var tuck1 := P(G, {"pelvis": Vector3(0.0, 0.0, 0.0), "air": 0.95, "pyaw": 0.0, "lean": 40.0, "ppitch": 120.0, "hpitch": 20.0,
			"hfree": 1.0, "hyaw": 0.0,
			"footL": ["p", Vector3(0.06, 0.30, -0.36)], "kneeL": Vector3(0.2, 1.0, 0.6), "fpitchL": 30.0,
			"footR": ["p", Vector3(-0.06, 0.30, -0.36)], "kneeR": Vector3(-0.2, 1.0, 0.6), "fpitchR": 30.0,
			"handL": ["c", Vector3(0.20, 0.30, -0.50)], "handR": ["c", Vector3(-0.20, 0.30, -0.50)]})
	var tuck2 := P(tuck1, {"air": 1.05, "ppitch": 250.0})
	var open_ := P(G, {"pelvis": Vector3(0.0, 0.0, 0.0), "air": 0.50, "pyaw": -10.0, "lean": 10.0, "ppitch": 350.0, "hfree": 0.0,
			"footL": ["p", Vector3(0.04, 0.16, -0.74)], "fpitchL": 20.0, "footR": ["p", Vector3(-0.06, -0.06, -0.78)], "fpitchR": 30.0,
			"handL": ["c", Vector3(0.36, 0.10, -0.20)], "handR": ["c", Vector3(-0.36, 0.10, -0.20)], "elbowL": Vector3(1, -0.5, 0),
			"elbowR": Vector3(-1, -0.5, 0)})
	var land := P(G, {"pelvis": Vector3(0.0, 0.02, -0.36), "ppitch": 360.0, "lean": 26.0, "hpitch": -10.0,
			"handL": ["c", Vector3(0.28, 0.18, -0.36)], "handR": ["c", Vector3(-0.28, 0.10, -0.36)]})
	var end := P(G, {"ppitch": 360.0})
	return K([[0, G], [4, crouch], [7, launch, "o"], [11, tuck1, "l"], [14, tuck2, "l"], [17, open_, "l"], [19, land, "i"],
			[23, end, "o"]])


# ------------------------------------------------------------------ jumping, falling, the jet thrusters

func jump() -> Array:
	var push := P(AIR, {"lean": -2.0, "hpitch": 6.0,
			"footL": ["p", Vector3(0.10, -0.06, -0.86)], "fpitchL": 55.0, "footR": ["p", Vector3(-0.10, -0.10, -0.85)], "fpitchR": 55.0,
			"handL": ["c", Vector3(0.30, 0.18, -0.10)], "elbowL": Vector3(1.0, -0.4, -0.2), "handR": ["c", Vector3(-0.30, 0.18, -0.10)],
			"elbowR": Vector3(-1.0, -0.4, -0.2)})
	var top := P(AIR, {"lean": 8.0,
			"footL": ["p", Vector3(0.11, 0.14, -0.66)], "fpitchL": 20.0, "kneeL": Vector3(0.1, 1.0, 0.6),
			"footR": ["p", Vector3(-0.11, 0.06, -0.70)], "fpitchR": 24.0, "kneeR": Vector3(-0.1, 1.0, 0.6),
			"handL": ["c", Vector3(0.38, 0.12, -0.34)], "handR": ["c", Vector3(-0.38, 0.12, -0.34)]})
	return K([[0, push], [5, top, "o"], [12, AIR, "io"]])


func fall(n := 24) -> Array:
	var out := []
	for i in n:
		var s := sin(TAU * i / n)
		var c := cos(TAU * i / n)
		var p := full(AIR)
		p["handL"] = ["c", Vector3(0.40 + 0.03 * s, 0.06, -0.36 + 0.04 * c)]
		p["handR"] = ["c", Vector3(-0.40 - 0.03 * s, 0.06, -0.36 - 0.04 * c)]
		p["footL"] = ["p", Vector3(0.12, 0.05 + 0.04 * s, -0.79)]
		p["footR"] = ["p", Vector3(-0.12, -0.03 - 0.04 * s, -0.81)]
		p["lean"] = 4 + 2 * s
		out.append(p)
	return out


func jet(n := 30) -> Array:
	var base := {"pelvis": Vector3(0.0, 0.0, 0.0), "lean": 3.0, "hpitch": -4.0,
			"footL": ["p", Vector3(0.085, 0.0, -0.865)], "fpitchL": 6.0, "fyawL": 4.0, "kneeL": Vector3(0.05, 1.0, 0.1),
			"footR": ["p", Vector3(-0.085, -0.02, -0.86)], "fpitchR": 8.0, "fyawR": 4.0, "kneeR": Vector3(-0.05, 1.0, 0.1),
			"handL": ["c", Vector3(0.46, 0.06, -0.42)], "elbowL": Vector3(1.0, 0.0, -0.2), "wristL": -25.0,
			"handR": ["c", Vector3(-0.46, 0.06, -0.42)], "elbowR": Vector3(-1.0, 0.0, -0.2), "wristR": -25.0, "gripL": 0.2, "gripR": 0.2}
	var out := []
	for i in n:
		var s := sin(TAU * i / n)
		var c := cos(TAU * i / n)
		var p := full(base)
		p["pelvis"] = Vector3(0.006 * c, 0.0, 0.012 * s)
		p["proll"] = 2.0 * c
		p["lean"] = 3 + 1.5 * s
		p["handL"] = ["c", Vector3(0.46 + 0.02 * c, 0.06, -0.42 + 0.03 * s)]
		p["handR"] = ["c", Vector3(-0.46 + 0.02 * c, 0.06, -0.42 - 0.03 * s)]
		p["footL"] = ["p", Vector3(0.085, 0.0 - 0.015 * s, -0.865)]
		p["footR"] = ["p", Vector3(-0.085, -0.02 + 0.015 * s, -0.86)]
		out.append(p)
	return out


static func _smooth(t: float) -> float:
	return t * t * (3 - 2 * t)


func climb(n := 30) -> Array:
	var out := []
	for i in n:
		var u := i / float(n)
		var a := TAU * u
		var p := {"pelvis": Vector3(0.0, 0.10, -0.10 + 0.03 * sin(2 * a)), "lean": 10.0, "hpitch": -22.0, "twist": 5 * sin(a)}
		for sd in [["L", 1.0, 0.0], ["R", -1.0, 0.5]]:
			var s: String = sd[0]
			var sx: float = sd[1]
			var ph: float = sd[2]
			var q := fmod(u + ph, 1.0)
			var up: float
			var off: float
			var grip: float
			if q < 0.5:
				up = 2.0 - CLIMB_STRIDE * q
				off = 0.0
				grip = 1.0
			else:
				var t := _smooth((q - 0.5) / 0.5)
				up = 1.4 + 0.6 * t
				off = 0.10 * sin(PI * t)
				grip = 0.35
			p["hand" + s] = ["w", Vector3(0.24 * sx, 0.36 - off, up)]
			p["elbow" + s] = Vector3(1.0 * sx, -0.3, -0.6)
			p["wrist" + s] = -10.0
			p["grip" + s] = grip
			var fq := fmod(u + ph + 0.5, 1.0)
			var fup: float
			var foff: float
			if fq < 0.5:
				fup = 0.6 - CLIMB_STRIDE * fq
				foff = 0.0
			else:
				var t2 := _smooth((fq - 0.5) / 0.5)
				fup = 0.6 * t2
				foff = 0.12 * sin(PI * t2)
			var fs := "R" if s == "L" else "L"
			var fx := -sx
			p["foot" + fs] = ["w", Vector3(0.17 * fx, 0.24 - foff, fup)]
			p["knee" + fs] = Vector3(0.6 * fx, 1.0, 0.0)
			p["fpitch" + fs] = 18.0
			p["fyaw" + fs] = 10.0
		out.append(full(p))
	return out


func climb_side(n := 30) -> Array:
	var half := CLIMB_SIDE_STRIDE * 0.5
	var out := []
	for i in n:
		var u := i / float(n)
		var a := TAU * u
		var p := {"pelvis": Vector3(0.03 * sin(a), 0.10, -0.12 + 0.02 * cos(2 * a)), "lean": 10.0, "hpitch": -14.0,
				"proll": 3 * sin(a), "twist": 4 * sin(a)}
		for sd in [["L", 1.0, 0.0, 1.78], ["R", -1.0, 0.5, 1.6]]:
			var s: String = sd[0]
			var sx: float = sd[1]
			var ph: float = sd[2]
			var hy: float = sd[3]
			var q := fmod(u + ph, 1.0)
			var x: float
			var off: float
			var grip: float
			if q < 0.5:
				var t := _smooth(q / 0.5)
				x = 0.06 * sx + (half * t if sx > 0 else -half * (1 - t))
				off = 0.08 * sin(PI * t)
				grip = 0.35
			else:
				var t := (q - 0.5) / 0.5
				x = 0.06 * sx + (half * (1 - t) if sx > 0 else -half * t)
				off = 0.0
				grip = 1.0
			p["hand" + s] = ["w", Vector3(x, 0.36 - off, hy + 0.05 * sin(PI * q))]
			p["elbow" + s] = Vector3(1.0 * sx, -0.3, -0.6)
			p["wrist" + s] = -10.0
			p["grip" + s] = grip
			var fq := fmod(u + ph + 0.25, 1.0)
			var fx: float
			var foff: float
			var fup: float
			if fq < 0.5:
				var t := _smooth(fq / 0.5)
				fx = 0.10 * sx + (half * t if sx > 0 else -half * (1 - t))
				foff = 0.10 * sin(PI * t)
				fup = 0.42 + 0.12 * sin(PI * t)
			else:
				var t := (fq - 0.5) / 0.5
				fx = 0.10 * sx + (half * (1 - t) if sx > 0 else -half * t)
				foff = 0.0
				fup = 0.42
			p["foot" + s] = ["w", Vector3(fx, 0.24 - foff, fup)]
			p["knee" + s] = Vector3(0.6 * sx, 1.0, 0.0)
			p["fpitch" + s] = 18.0
			p["fyaw" + s] = 10.0
		out.append(full(p))
	return out


func slide(n := 30) -> Array:
	var out := []
	for i in n:
		var a := TAU * i / n
		var s := sin(a)
		var c := cos(a)
		var p := {"pelvis": Vector3(0.03 * s, -0.06, -0.30 + 0.02 * c), "pyaw": -22.0, "lean": -14 + 2 * s, "twist": 14.0,
				"proll": 3 * s, "hpitch": 10.0,
				"footL": ["w", Vector3(0.15, 0.32, -0.16)], "fyawL": -12.0, "fpitchL": -18.0, "kneeL": Vector3(0.15, 1.0, 0.0),
				"footR": ["w", Vector3(-0.16, -0.24, 0.12)], "fyawR": 30.0, "fpitchR": -12.0, "kneeR": Vector3(-0.15, 1.0, 0.0),
				"handL": ["c", Vector3(0.58 + 0.03 * s, 0.22, -0.12 + 0.05 * c)], "elbowL": Vector3(1.0, -0.2, -0.3), "wristL": -10.0,
				"handR": ["c", Vector3(-0.55 - 0.03 * s, -0.12, -0.18 - 0.05 * c)], "elbowR": Vector3(-1.0, 0.2, -0.3), "wristR": -10.0,
				"gripL": 0.15, "gripR": 0.15}
		out.append(full(p))
	return out


# ------------------------------------------------------------------ sitting, carrying

func on_seat(base: Dictionary, skin: String) -> Dictionary:
	var pv: Vector3 = base["pelvis"]
	if skin in COATED and base.get("seat") == "sit":
		return P(base, {"pelvis": Vector3(pv.x, pv.y + COAT_SEAT, pv.z), "lean": 8.0})
	if not skin in MINOAN_BODY:
		return base
	base = P(base, {"pelvis": Vector3(pv.x, pv.y, pv.z + MINOAN_SEAT)})
	if base.get("seat") == "sit":       # (the hands resting a little higher: over the thighs' bosses)
		for h in ["handL", "handR"]:
			var q: Vector3 = base[h][1]
			base = P(base, {h: [base[h][0], Vector3(q.x, q.y + (MINOAN_FWD if skin == "minoan" else 0.0), q.z + MINOAN_HAND_UP)]})
		if skin == "minoan":
			base = P(base, {"pelvis": Vector3(pv.x, pv.y + MINOAN_FWD, pv.z + MINOAN_SEAT)})
	return base


func _palm(mats: Dictionary, s: String) -> Vector3:
	var sx := 1.0 if s == "L" else -1.0
	return (mats["hand." + s] as Transform3D) * Vector3(PALM.x * sx, PALM.y, PALM.z)


func box_hands(pose: Dictionary, centre: Vector3, out := 0.0, up := 0.0) -> Dictionary:
	var p := full(pose)
	up += LOW_GRIP * clampf((CARRY_BOX.z - centre.z) / (CARRY_BOX.z - FLOOR_BOX.z), 0.0, 1.0)
	var want := {}
	for sd in [["L", 1.0], ["R", -1.0]]:
		var s: String = sd[0]
		var sx: float = sd[1]
		want[s] = Bones.V(centre.x + sx * (BOX_SIZE.x * 0.5 + PALM_GAP + out), centre.y + HOLD_AT.x, centre.z + HOLD_AT.y + up)
		var w: Vector3 = want[s] + Vector3(sx * 0.02, 0.03, 0.03)
		p["hand" + s] = ["w", Vector3(w.x, -w.y, w.z)]
	for _i in 10:
		var mats: Dictionary = R.solve(p, false)
		for s in ["L", "R"]:
			var e: Vector3 = want[s] - _palm(mats, s)
			var q: Vector3 = p["hand" + s][1]
			p["hand" + s] = ["w", Vector3(q.x + e.x, q.y - e.y, q.z + e.z)]
	return p


func box_path(c0: Vector3, c1: Vector3, t: float, fwd_lead := 0.0) -> Vector3:
	var e: float = R._ease("io", t)
	var tf := t * (1 + fwd_lead) if fwd_lead > 0 else (t * (1 - fwd_lead) + fwd_lead)
	var ef: float = R._ease("io", clampf(tf, 0.0, 1.0))
	return Vector3(c0.x + (c1.x - c0.x) * e, c0.y + (c1.y - c0.y) * ef, c0.z + (c1.z - c0.z) * e)


func _fit(poses: Array, centres: Array) -> Array:
	var out := []
	for i in poses.size():
		out.append(box_hands(poses[i], centres[i], 0.0, 0.0) if centres[i] != null else poses[i])
	return out


func seated(base: Dictionary, n: int) -> Array:
	var out := []
	var i := 0
	for p in breathe(base, n, {"amp": 0.0, "arms": 0.0}):
		var a := TAU * i / n
		p["hyaw"] = 7.0 * sin(a) * absf(sin(a))
		p["hpitch"] = p["hpitch"] + 1.0 * sin(2 * a)
		out.append(p)
		i += 1
	return out


func carry(n := 30) -> Array:
	var out := []
	var i := 0
	for p in walk(n, {"L": 0.56}):
		var u := i / float(n)
		p.merge(CARRY_HANDS, true)
		p["twist"] = 3.0 * cos(TAU * u)
		p["pyaw"] = -3.5 * cos(TAU * u)
		p["lean"] = -3.0
		out.append(p)
		i += 1
	var cs := []
	cs.resize(n)
	cs.fill(CARRY_BOX)
	return _fit(out, cs)


func carry_idle(n := 48) -> Array:
	var cs := []
	cs.resize(n)
	cs.fill(CARRY_BOX)
	return _fit(breathe(P(P(STAND, {"lean": -3.0}), CARRY_HANDS), n, {"arms": 0.0}), cs)


func _hold() -> Dictionary:
	return box_hands(P(P(STAND, {"lean": -3.0}), CARRY_HANDS), CARRY_BOX)


func put_down() -> Array:
	var down := box_hands(SQUAT, FLOOR_BOX)
	var let := box_hands(P(SQUAT, {"gripL": 0.0, "gripR": 0.0, "wristL": -14.0, "wristR": -14.0}), FLOOR_BOX, 0.06, 0.04)
	var poses := K([[0, _hold()], [16, down], [PUT_RELEASE, down], [27, let, "o"], [34, RISE], [42, STAND, "o"]])
	var box := []
	var cs := []
	for i in poses.size():
		var b := box_path(CARRY_BOX, FLOOR_BOX, minf(1.0, i / 16.0), 0.5)
		box.append(b)
		cs.append(b if i < PUT_RELEASE else null)
	return [_fit(poses, cs), box]


func pick_up() -> Array:
	var reach := box_hands(P(SQUAT, {"gripL": 0.0, "gripR": 0.0, "wristL": -14.0, "wristR": -14.0}), FLOOR_BOX, 0.06, 0.04)
	var down := box_hands(SQUAT, FLOOR_BOX)
	var lift := 22
	var poses := K([[0, STAND], [8, RISE], [13, reach], [PICK_GRIP, down, "o"], [lift, down], [42, _hold()]])
	var box := []
	var cs := []
	for i in poses.size():
		var b := box_path(FLOOR_BOX, CARRY_BOX, maxf(0.0, (i - lift) / 20.0), -0.5)
		box.append(b)
		cs.append(b if i >= PICK_GRIP else null)
	return [_fit(poses, cs), box]


# ------------------------------------------------------------------ fishing (the automaton's: the rod in its right hand)

## Holding the rod out over the water: the right hand forward at the chest's height, the left on the reel below it.
func _rod_hold() -> Dictionary:
	return P(STAND, {"pelvis": Vector3(0.0, -0.02, -0.02), "lean": 3.0, "hpitch": 8.0, "pyaw": -6.0,
			"footL": ["w", Vector3(0.15, 0.08, 0)], "footR": ["w", Vector3(-0.16, -0.08, 0)], "fyawR": 22.0,
			"handR": ["w", Vector3(-0.17, 0.4, 1.06)], "elbowR": Vector3(-1.0, -0.4, -0.5), "gripR": 1.0, "wristR": -12.0,
			"handL": ["w", Vector3(-0.02, 0.33, 0.93)], "elbowL": Vector3(1.0, -0.3, -0.6), "gripL": 0.7, "wristL": -20.0})


## The cast: the rod swung back over the right shoulder, then forward - the line let go at "cast" (frame 13) - and
## back to the hold.
func fish_cast() -> Array:
	var hold := _rod_hold()
	var back := P(hold, {"pelvis": Vector3(0.0, -0.06, -0.02), "lean": -6.0, "pyaw": -18.0, "twist": -14.0, "hpitch": -4.0,
			"handR": ["w", Vector3(-0.22, -0.06, 1.58)], "elbowR": Vector3(-1.0, -0.2, 0.2), "wristR": 30.0,
			"handL": ["w", Vector3(-0.06, 0.06, 1.36)], "elbowL": Vector3(1.0, -0.4, -0.2)})
	var snap := P(hold, {"pelvis": Vector3(0.0, 0.06, -0.03), "lean": 11.0, "pyaw": 4.0, "twist": 8.0, "hpitch": 10.0,
			"handR": ["w", Vector3(-0.15, 0.58, 1.3)], "wristR": -30.0,
			"handL": ["w", Vector3(-0.03, 0.47, 1.14)]})
	return K([[0, hold], [8, back, "o"], [10, back], [13, snap, "i"], [17, snap], [26, hold, "o"]])


## Waiting for a bite: the hold, breathing.
func fish_wait(n := 48) -> Array:
	return breathe(_rod_hold(), n, {"amp": 0.006, "arms": 0.004})


## Reeling in: the rod raised and leaning back against the pull, the left hand turning the reel's handle round.
func fish_reel(n := 20) -> Array:
	var base := P(_rod_hold(), {"lean": -5.0, "pelvis": Vector3(0.0, -0.05, -0.03), "hpitch": 4.0,
			"handR": ["w", Vector3(-0.17, 0.34, 1.16)]})
	var out := []
	for i in n:
		var a := TAU * i / n
		var p := full(base)
		p["handL"] = ["w", Vector3(0.02, 0.33 + 0.05 * cos(a), 0.97 + 0.05 * sin(a))]
		p["wristL"] = -20.0 + 18.0 * sin(a)
		var q: Vector3 = p["handR"][1]
		p["handR"] = ["w", Vector3(q.x, q.y + 0.01 * sin(a * 2.0), q.z + 0.012 * sin(a * 2.0 + 0.5))]
		out.append(p)
	return out


# ------------------------------------------------------------------ at a console

static func _on(i: int, spans: Array) -> float:
	for sp in spans:
		var a: int = sp[0]
		var c: int = sp[1]
		if a - 4 <= i and i <= c + 4:
			return maxi(maxi(a - i, i - c), 0) / 4.0
	return 1.0


func console(n := 120) -> Array:
	var b := CONSOLE
	var wl: Vector3 = b["handL"][1]
	var slide_ := P(b, {"handL": ["w", Vector3(wl.x + 0.09, wl.y + 0.02, wl.z - 0.004)], "hyaw": 6.0, "hpitch": 19.0})
	var look := P(b, {"hpitch": -3.0, "lean": 7.0})
	var reach := P(look, {"twist": -4.0, "handR": ["w", Vector3(-0.10, 0.43, 1.555)], "elbowR": Vector3(-1.0, -0.2, -0.5),
			"wristR": -18.0, "gripR": 0.55})
	var touch := P(reach, {"handR": ["w", Vector3(-0.10, 0.445, 1.56)]})
	var keys := K([[0, b], [28, b], [40, slide_], [48, slide_], [60, b], [66, b], [72, look, "o"], [83, reach],
			[87, touch, "o"], [90, reach], [103, look], [110, b], [n, b]]).slice(0, n)
	var out := []
	for i in keys.size():
		var t := i / float(n)
		var p: Dictionary = (keys[i] as Dictionary).duplicate()
		var pv: Vector3 = p["pelvis"]
		p["pelvis"] = Vector3(pv.x + 0.016 * sin(TAU * t), pv.y, pv.z + 0.004 * sin(TAU * 2 * t))
		p["proll"] = p["proll"] + 1.6 * sin(TAU * t)
		p["lean"] = p["lean"] + 0.9 * sin(TAU * t + 1.0)
		p["hpitch"] = p["hpitch"] + 1.2 * sin(TAU * 3 * t)
		for sd in [["L", 13, 0.0, [[30, 58]]], ["R", 17, 1.7, [[68, 106]]]]:
			var s: String = sd[0]
			var rate: float = sd[1]
			var ph: float = sd[2]
			var w := _on(i, sd[3]) * (0.65 + 0.35 * sin(TAU * 3 * t + ph))
			var tap := pow(maxf(0.0, sin(TAU * rate * t + ph)), 6)
			var tap2 := pow(maxf(0.0, sin(TAU * (rate + 6) * t + ph * 2.3)), 8)
			var q: Vector3 = p["hand" + s][1]
			p["hand" + s] = [p["hand" + s][0], Vector3(q.x + 0.004 * w * sin(TAU * 5 * t + ph), q.y + 0.003 * w * tap2, q.z + 0.011 * w * tap)]
			p["wrist" + s] = p["wrist" + s] + 5.0 * w * tap - 3.0 * w * tap2
			p["grip" + s] = p["grip" + s] + 0.14 * w * tap2 + 0.06 * w * tap
		out.append(p)
	return out


# ------------------------------------------------------------------ spells

func cast_bolt() -> Array:
	var wind := P(G, {"pelvis": Vector3(-0.02, -0.06, -0.20), "pyaw": -50.0, "twist": -22.0, "lean": 4.0,
			"handR": ["c", Vector3(-0.24, 0.10, -0.44)], "handL": ["c", Vector3(-0.10, 0.20, -0.40)], "elbowL": Vector3(0.6, -0.4, -0.6),
			"gripL": 0.25, "gripR": 0.25, "wristR": -30.0, "hyaw": 0.0})
	var out := P(G, {"pelvis": Vector3(0.0, 0.20, -0.20), "pyaw": -14.0, "twist": 6.0, "lean": 12.0,
			"footL": ["w", Vector3(0.10, 0.38, 0)], "footR": ["w", Vector3(-0.14, -0.26, 0.03)], "fpitchR": 30.0, "fyawR": 30.0,
			"handR": ["w", Vector3(-0.05, 0.78, 1.27)], "handL": ["w", Vector3(0.07, 0.76, 1.37)], "elbowL": Vector3(1.0, -0.3, -0.5),
			"elbowR": Vector3(-1.0, -0.3, -0.5), "gripL": 0.0, "gripR": 0.0, "wristL": -70.0, "wristR": -70.0})
	var kick := P(out, {"pelvis": Vector3(0.0, 0.16, -0.20), "handR": ["w", Vector3(-0.05, 0.72, 1.28)], "handL": ["w", Vector3(0.07, 0.70, 1.38)]})
	return K([[0, G], [5, wind], [8, wind], [10, out, "i"], [11, kick, "l"], [13, out], [16, out], [20, G, "o"]])


func cast_sky() -> Array:
	var up := P(G, {"pelvis": Vector3(0.0, 0.0, -0.04), "pyaw": -10.0, "twist": 10.0, "lean": -8.0, "hpitch": -26.0,
			"handR": ["w", Vector3(-0.22, 0.10, 2.22)], "elbowR": Vector3(-1.0, -0.3, 0.0), "gripR": 0.0, "wristR": -20.0,
			"handL": ["c", Vector3(0.24, 0.10, -0.40)], "gripL": 1.0})
	var down := P(G, {"pelvis": Vector3(0.0, 0.14, -0.18), "pyaw": -4.0, "twist": 30.0, "lean": 20.0, "hpitch": 6.0,
			"footR": ["w", Vector3(-0.13, -0.22, 0.03)], "fpitchR": 30.0, "fyawR": 25.0,
			"handR": ["w", Vector3(-0.06, 0.74, 1.12)], "elbowR": Vector3(-1.0, -0.2, 0.3), "gripR": 0.3,
			"handL": ["c", Vector3(0.26, -0.06, -0.36)]})
	return K([[0, G], [5, up, "o"], [9, up], [12, down, "i"], [16, down], [20, G, "o"]])


func cast_dome() -> Array:
	var cross_ := P(STAND, {"pelvis": Vector3(0.0, 0.0, -0.22), "lean": 18.0, "hpitch": 14.0,
			"footL": ["w", Vector3(0.17, 0.02, 0)], "footR": ["w", Vector3(-0.17, -0.02, 0)], "fyawL": 18.0, "fyawR": 18.0,
			"handL": ["c", Vector3(-0.12, 0.20, -0.16)], "handR": ["c", Vector3(0.12, 0.24, -0.20)], "gripL": 1.0, "gripR": 1.0,
			"elbowL": Vector3(0.6, 0.0, -1.0), "elbowR": Vector3(-0.6, 0.0, -1.0)})
	var wide := P(STAND, {"pelvis": Vector3(0.0, 0.0, -0.10), "lean": -10.0, "hpitch": -12.0,
			"footL": ["w", Vector3(0.22, 0.02, 0)], "footR": ["w", Vector3(-0.22, -0.02, 0)], "fyawL": 22.0, "fyawR": 22.0,
			"handL": ["w", Vector3(0.74, 0.06, 1.62)], "handR": ["w", Vector3(-0.74, 0.06, 1.62)], "gripL": 0.0, "gripR": 0.0,
			"elbowL": Vector3(0.3, -0.3, -1.0), "elbowR": Vector3(-0.3, -0.3, -1.0), "wristL": -30.0, "wristR": -30.0})
	return K([[0, G], [5, cross_], [8, cross_], [11, wide, "i"], [16, wide], [21, G, "o"]])


func cast_summon() -> Array:
	var kneel := P(G, {"pelvis": Vector3(0.0, 0.06, -0.50), "pyaw": -16.0, "lean": 30.0, "hpitch": 8.0,
			"footL": ["w", Vector3(0.12, 0.30, 0)], "fyawL": -5.0, "kneeL": Vector3(0.2, 1.0, 0.0),
			"footR": ["w", Vector3(-0.13, -0.34, 0.10)], "fpitchR": 75.0, "fyawR": 5.0, "kneeR": Vector3(-0.1, 1.0, -0.5),
			"handR": ["w", Vector3(-0.12, 0.52, 0.10)], "gripR": 0.0, "wristR": -70.0, "elbowR": Vector3(-1.0, -0.2, 0.2),
			"handL": ["c", Vector3(0.20, 0.26, -0.44)], "gripL": 1.0})
	var pulse := P(kneel, {"pelvis": Vector3(0.0, 0.06, -0.47), "lean": 26.0, "hpitch": -6.0, "handR": ["w", Vector3(-0.12, 0.52, 0.16)]})
	return K([[0, G], [6, kneel], [9, kneel], [12, pulse, "o"], [17, kneel], [19, kneel], [24, G, "o"]])


## Tactics: kneeling by a wounded ally, a hand held out over them, pulsing (the medic's heal).
func heal_() -> Array:
	var kneel := P(G, {"pelvis": Vector3(0.0, 0.06, -0.50), "pyaw": -16.0, "lean": 30.0, "hpitch": 8.0,
			"footL": ["w", Vector3(0.12, 0.30, 0)], "fyawL": -5.0, "kneeL": Vector3(0.2, 1.0, 0.0),
			"footR": ["w", Vector3(-0.13, -0.34, 0.10)], "fpitchR": 75.0, "fyawR": 5.0, "kneeR": Vector3(-0.1, 1.0, -0.5),
			"handR": ["w", Vector3(-0.12, 0.52, 0.10)], "gripR": 0.0, "wristR": -70.0, "elbowR": Vector3(-1.0, -0.2, 0.2),
			"handL": ["c", Vector3(0.20, 0.26, -0.44)], "gripL": 1.0})
	var pulse := P(kneel, {"pelvis": Vector3(0.0, 0.06, -0.47), "lean": 26.0, "hpitch": -6.0, "handR": ["w", Vector3(-0.12, 0.52, 0.16)]})
	return K([[0, kneel], [10, pulse, "io"], [20, kneel, "io"], [24, kneel]])


# ------------------------------------------------------------------ taking it

func hit_() -> Array:
	var back := P(G, {"pelvis": Vector3(0.02, -0.10, -0.12), "pyaw": -40.0, "twist": -16.0, "lean": -18.0, "hpitch": -16.0, "htilt": 10.0,
			"handL": ["c", Vector3(0.26, 0.18, -0.22)], "handR": ["c", Vector3(-0.30, 0.16, -0.26)], "elbowR": Vector3(-0.8, -0.7, -0.5),
			"fpitchL": -12.0})
	return K([[0, G], [2, back, "snap"], [4, back], [8, G, "o"]])


func block() -> Array:
	var up := P(G, {"pelvis": Vector3(0.0, -0.03, -0.16), "lean": 12.0, "hpitch": 12.0,
			"handL": ["c", Vector3(0.02, 0.27, -0.03)], "handR": ["c", Vector3(-0.07, 0.28, -0.09)], "elbowL": Vector3(0.5, 0.1, -1.0),
			"elbowR": Vector3(-0.5, 0.1, -1.0)})
	return K([[0, G], [3, up, "snap"], [6, up]])


func ko(guard = null) -> Array:
	return K(ko_keys(guard))


## ko()'s key poses ([frame, pose, ease]...): the reel, the fall, flat out, the settle.
func ko_keys(guard = null) -> Array:
	if guard == null:
		guard = G
	var reel := P(guard, {"pelvis": Vector3(0.0, -0.14, -0.10), "pyaw": -20.0, "lean": -28.0, "hpitch": -22.0,
			"handL": ["c", Vector3(0.34, 0.10, -0.10)], "handR": ["c", Vector3(-0.34, 0.06, -0.14)], "fpitchL": -14.0, "gripL": 0.4,
			"gripR": 0.4, "gun": null})
	var fall_ := P(guard, {"pelvis": Vector3(0.0, -0.44, -0.46), "pyaw": -10.0, "ppitch": -55.0, "lean": -10.0, "hpitch": -10.0,
			"hfree": 1.0, "hyaw": 0.0,
			"footL": ["p", Vector3(0.12, 0.30, -0.70)], "footR": ["p", Vector3(-0.14, 0.10, -0.80)], "fpitchL": 30.0, "fpitchR": 30.0,
			"handL": ["c", Vector3(0.44, 0.10, -0.06)], "handR": ["c", Vector3(-0.44, 0.06, -0.10)], "gripL": 0.3, "gripR": 0.3, "gun": null})
	var flat := P(guard, {"pelvis": Vector3(0.0, -0.80, -0.83), "pyaw": -6.0, "ppitch": -90.0, "lean": -2.0, "hpitch": -6.0,
			"hfree": 1.0, "hyaw": 0.0,
			"footL": ["p", Vector3(0.14, 0.02, -0.84)], "footR": ["p", Vector3(-0.16, 0.06, -0.82)], "fpitchL": 50.0, "fpitchR": 40.0,
			"fyawL": 20.0, "fyawR": 25.0,
			"kneeL": Vector3(0.3, 1.0, 0.0), "kneeR": Vector3(-0.3, 1.0, 0.0),
			"handL": ["c", Vector3(0.50, -0.02, -0.20)], "handR": ["c", Vector3(-0.46, -0.02, -0.32)], "elbowL": Vector3(1, -0.2, 0),
			"elbowR": Vector3(-1, -0.2, 0), "gripL": 0.3, "gripR": 0.3, "gun": null})
	var settle := P(flat, {"pelvis": Vector3(0.0, -0.80, -0.80), "footL": ["p", Vector3(0.14, 0.08, -0.84)]})
	return [[0, guard], [4, reel, "snap"], [8, fall_, "i"], [12, flat, "i"], [14, settle, "o"], [17, flat], [20, flat]]


## Asleep on his back (a bed's, a bunk's - the ships' crews': ShipCrew), laid out flat - his pelvis over the root (on
## the mattress), his legs out straight forward of it, his head back on the pillow behind - his hands folded on his
## belly, breathing slow and deep. A loop of `n` frames.
func sleep(n := 96) -> Array:
	var lie := P(STAND, {"pelvis": Vector3(0.0, 0.0, -0.84), "pyaw": 0.0, "ppitch": -90.0, "lean": 0.0, "twist": 0.0,
			"hfree": 1.0, "hyaw": 0.0, "hpitch": 12.0, "htilt": 0.0,
			"footL": ["p", Vector3(0.12, 0.03, -0.86)], "footR": ["p", Vector3(-0.12, 0.03, -0.86)], "fpitchL": 62.0, "fpitchR": 58.0,
			"fyawL": 14.0, "fyawR": 16.0, "kneeL": Vector3(0.15, 1.0, 0.0), "kneeR": Vector3(-0.15, 1.0, 0.0),
			"handL": ["c", Vector3(0.09, 0.19, -0.44)], "elbowL": Vector3(1.0, -0.45, 0.0), "wristL": 10.0, "gripL": 0.3,
			"handR": ["c", Vector3(-0.07, 0.2, -0.38)], "elbowR": Vector3(-1.0, -0.45, 0.0), "wristR": 10.0, "gripR": 0.3})
	var out := []
	for i in n:
		var s := sin(TAU * i / n)
		var p := full(lie)
		p["lean"] = 1.6 * s   # (his chest rising and falling)
		p["hpitch"] = 12.0 - 1.2 * s
		var hl: Vector3 = p["handL"][1]
		var hr: Vector3 = p["handR"][1]
		p["handL"] = ["c", Vector3(hl.x, hl.y + 0.008 * s, hl.z)]
		p["handR"] = ["c", Vector3(hr.x, hr.y + 0.008 * s, hr.z)]
		out.append(p)
	return out


func yield_() -> Array:
	var kneel := P(G, {"pelvis": Vector3(0.0, 0.02, -0.5), "pyaw": 0.0, "twist": 0.0, "lean": 24.0, "hpitch": 34.0, "htilt": 0.0,
			"footL": ["w", Vector3(0.14, 0.3, 0)], "fyawL": 4.0, "kneeL": Vector3(0.15, 1.0, 0.0),
			"footR": ["w", Vector3(-0.14, -0.34, 0.1)], "fpitchR": 75.0, "fyawR": 6.0, "kneeR": Vector3(-0.1, 1.0, -0.5),
			"handL": ["w", Vector3(0.16, 0.33, 0.6)], "elbowL": Vector3(0.6, -0.3, -0.4), "gripL": 0.4,
			"handR": ["w", Vector3(-0.3, 0.2, 0.42)], "elbowR": Vector3(-1.0, -0.3, 0.0), "gripR": 1.0, "wristR": 0.0})
	var sag := P(G, {"pelvis": Vector3(0.0, -0.04, -0.22), "pyaw": -8.0, "twist": -4.0, "lean": 16.0, "hpitch": 20.0,
			"footL": ["w", Vector3(0.13, 0.22, 0)], "fyawL": 0.0, "footR": ["w", Vector3(-0.14, -0.2, 0.0)], "fyawR": 20.0,
			"handL": ["c", Vector3(0.3, 0.18, -0.36)], "handR": ["c", Vector3(-0.34, 0.12, -0.46)], "gripL": 0.6})
	return K([[0, G], [8, sag, "io"], [18, kneel, "o"], [22, P(kneel, {"lean": 28.0, "hpitch": 40.0})], [30, kneel, "io"]])


func yield_idle(n := 48) -> Array:
	var base: Dictionary = yield_()[-1]
	var out := []
	for i in n:
		var s := sin(TAU * i / n)
		var p := base.duplicate()
		var pv: Vector3 = p["pelvis"]
		p["pelvis"] = Vector3(pv.x, pv.y, pv.z + 0.008 * s)
		p["lean"] = base["lean"] + 2.0 * s
		p["hpitch"] = base["hpitch"] - 3.0 * s
		out.append(p)
	return out


# ------------------------------------------------------------------ the Minotaur's labrys

func _axe_local() -> Array:
	"""The labrys's grip and its haft's way in the right hand bone's own axes (its rest: down the arm, z forward)."""
	if _AXE.is_empty():
		var grip: Vector3 = R._sv(R.skin, "GRIP", MINOTAUR_GRIP)
		var haft: Vector3 = R._sv(R.skin, "HAFT", Vector3(0.0, -cos(deg_to_rad(20)), sin(deg_to_rad(20))))
		var r0 := Bones.frame(Vector3(0, 0, -1), Vector3(0, -1, 0))
		var head := Vector3(-Bones.SHOULDER.x, Bones.SHOULDER.y, Bones.SHOULDER.z - Bones.UPPER - Bones.FORE)
		_AXE.append(r0.transposed() * (grip - head))
		_AXE.append(r0.transposed() * haft)
	return _AXE


func axe_of(pose: Dictionary) -> Array:
	"""A pose's labrys: [its grip, its haft's way] in Blender's axes."""
	var gh := _axe_local()
	var m: Transform3D = R.solve(pose, false)["hand.R"]
	return [m * (gh[0] as Vector3), (m.basis * (gh[1] as Vector3)).normalized()]


static func _sphere(n: int) -> Array:
	var out := []
	for i in n:
		var z := 1.0 - 2.0 * (i + 0.5) / n
		var r := sqrt(maxf(0.0, 1.0 - z * z))
		var a := i * 2.399963
		out.append(Vector3(r * cos(a), r * sin(a), z))
	return out


func axe_head(pose: Dictionary) -> Vector3:
	var gh := axe_of(pose)
	return gh[0] + gh[1] * AXE_HEAD


func _axe_cost(q: Dictionary, w: Vector3, p0: Vector3, keep: float, near: bool, w0: float, H) -> float:
	var gh := axe_of(q)
	var g: Vector3 = gh[0]
	var h: Vector3 = gh[1]
	var c := acos(clampf(h.dot(w), -1.0, 1.0)) + keep * (1.0 - (q["elbowR"] as Vector3).normalized().dot(p0)) \
			+ (0.004 * absf(q["wristR"] - w0) if near else 0.0015 * absf(q["wristR"]))
	if H != null:
		c += 4.0 * ((g + h * AXE_HEAD) - (H as Vector3)).length()
	return c


func axe_fit(pose: Dictionary, want: Vector3, pole = null, keep := 0.25, near := false, head = null) -> Dictionary:
	"""The pose with the right elbow's side and the wrist's bend chosen so the haft points along `want` (left,
	forward, up) - the elbow kept toward `pole`; head: where the labrys's head should be (the root's)."""
	var p := full(pose)
	var w := Bones.V(want.x, want.y, want.z).normalized()
	var p0: Vector3 = (pole if pole != null else p["elbowR"]).normalized()
	var w0: float = p["wristR"]
	var H = Bones.V(head.x, head.y, head.z) if head != null else null
	if H != null:                   # (the fist where the head would put it: in the root's space)
		var f: Vector3 = H - w * (AXE_HEAD + 0.06)
		p["handR"] = ["w", Vector3(f.x, -f.y, f.z)]
		if pose.get("handR", ["w"])[0] != "w":
			p["elbowR"] = p0
	var best := p
	var bc := _axe_cost(p, w, p0, keep, near, w0, H)
	if not near:
		for d in _sphere(48):
			for wr in range(-80, 81, 16):
				var q := P(p, {"elbowR": d, "wristR": float(wr)})
				var c := _axe_cost(q, w, p0, keep, near, w0, H)
				if c < bc:
					best = q
					bc = c
	var step := 0.12 if near else 0.25
	var wstep := 6.0 if near else 8.0
	var hstep := 0.03 if near else 0.06
	for _i in (20 if H != null else 14):    # (then closer, round the best)
		var e: Vector3 = best["elbowR"]
		var tried := false
		for dv in [Vector3(step, 0, 0), Vector3(-step, 0, 0), Vector3(0, step, 0), Vector3(0, -step, 0), Vector3(0, 0, step),
				Vector3(0, 0, -step)]:
			var q := P(best, {"elbowR": (e + dv).normalized()})
			var c := _axe_cost(q, w, p0, keep, near, w0, H)
			if c < bc:
				best = q
				bc = c
				tried = true
		for dw in [wstep, -wstep]:
			var q := P(best, {"wristR": clampf(best["wristR"] + dw, -85.0, 85.0)})
			var c := _axe_cost(q, w, p0, keep, near, w0, H)
			if c < bc:
				best = q
				bc = c
				tried = true
		if H != null:
			var hp: Vector3 = best["handR"][1]
			for dv in [Vector3(hstep, 0, 0), Vector3(-hstep, 0, 0), Vector3(0, hstep, 0), Vector3(0, -hstep, 0), Vector3(0, 0, hstep),
					Vector3(0, 0, -hstep)]:
				var q := P(best, {"handR": ["w", hp + dv]})
				var c := _axe_cost(q, w, p0, keep, near, w0, H)
				if c < bc:
					best = q
					bc = c
					tried = true
		if not tried:
			step *= 0.5
			wstep *= 0.5
			hstep *= 0.5
	best = best.duplicate()
	return best


func axe_two(pose: Dictionary, at := AXE_LEFT, near = null) -> Dictionary:
	"""The pose with the left fist round the haft, `at` m along it from the right one's grip - or where it best can
	further up (AXE_UP; near: the last frame's hold, kept to if it can)."""
	var p := full(pose)
	var gh := axe_of(p)
	var g: Vector3 = gh[0]
	var h: Vector3 = gh[1]
	var best = null
	var ats: Array
	if typeof(near) == TYPE_BOOL and near == false:
		ats = [at]
	elif at == AXE_LEFT:
		ats = AXE_UP
	else:
		ats = [at]
	for a in ats:
		var want: Vector3 = g + h * a
		var q := p.duplicate()
		var t := want + Vector3(0.0, 0.0, 0.06)
		for _i in 9:
			q["handL"] = ["w", Vector3(t.x, -t.y, t.z)]
			var m: Transform3D = R.solve(q, false)["hand.L"]
			t = t + (want - m * FIST)
		q["handL"] = ["w", Vector3(t.x, -t.y, t.z)]
		q["axe_at"] = a
		var m2: Transform3D = R.solve(q, false)["hand.L"]
		var gap := (want - m2 * FIST).length()
		var score: float = gap + 0.02 * absf(a - AXE_LEFT) + (0.15 * absf(a - near) if typeof(near) == TYPE_FLOAT else 0.0)
		if best == null or score < best[0]:
			best = [score, q]
	p = best[1]
	p["gripL"] = 1.0
	p["gripR"] = 1.0
	return p


func axe_hold(poses: Array, frames = null, at := AXE_LEFT) -> Array:
	var last = null
	var idx: Array = range(poses.size()) if frames == null else frames
	for i in idx:
		poses[i] = axe_two(poses[i], at, last)
		last = poses[i].get("axe_at", null)
		poses[i].erase("axe_at")
	return poses


func axe_key(base: Dictionary, want: Vector3, o: Dictionary = {}) -> Dictionary:
	"""A key pose: base with o's other keys (kit's **over), the right arm turned so the haft points along `want` (its
	head at o.head, if given), both fists on it (o.two, default true). o.pole: the elbow's side."""
	var over := o.duplicate()
	var pole = over.get("pole", null)
	var two: bool = over.get("two", true)
	var head = over.get("head", null)
	for k in ["pole", "two", "head"]:
		over.erase(k)
	var p := axe_fit(P(base, over), want, pole, 0.25, false, head)
	p = axe_two(p) if two else p
	p.erase("axe_at")
	p["axe"] = want
	return p


static func _slerp(a: Vector3, b: Vector3, t: float) -> Vector3:
	a = a.normalized()
	b = b.normalized()
	var d := clampf(a.dot(b), -1.0, 1.0)
	var om := acos(d)
	if om < 1e-4:
		return a
	if om > PI - 1e-3:          # (opposite: round by way of up)
		var m := (Vector3(0, 0, 1) - a * a.z).normalized()
		return _slerp(a, m, t * 2) if t < 0.5 else _slerp(m, b, t * 2 - 1)
	return (a * sin((1 - t) * om) + b * sin(t * om)) / sin(om)


func axe_frames(keys: Array, hold = null) -> Array:
	var poses := K(keys)
	for i in keys.size() - 1:
		var f0: int = keys[i][0]
		var p0: Dictionary = keys[i][1]
		var f1: int = keys[i + 1][0]
		var p1: Dictionary = keys[i + 1][1]
		var e: String = keys[i + 1][2] if keys[i + 1].size() > 2 else "io"
		for f in range(f0 + 1, f1):
			var t: float = R._ease(e, (f - f0) / float(f1 - f0))
			var w := _slerp(p0["axe"], p1["axe"], t)
			var prev: Dictionary = poses[f - 1]
			var a := axe_fit(P(poses[f], {"elbowR": prev["elbowR"], "wristR": prev["wristR"]}), w, null, 0.4, true)
			var b := axe_fit(poses[f], w, prev["elbowR"], 0.4, true)
			var wv := Bones.V(w.x, w.y, w.z).normalized()
			var ca := acos(clampf((axe_of(a)[1] as Vector3).dot(wv), -1.0, 1.0)) + 0.004 * absf(a["wristR"] - prev["wristR"])
			var cb := acos(clampf((axe_of(b)[1] as Vector3).dot(wv), -1.0, 1.0)) + 0.004 * absf(b["wristR"] - prev["wristR"])
			poses[f] = a if ca <= cb else b
	for p in poses:
		p.erase("axe")
	return axe_hold(poses, hold)


func _guard_axe() -> Dictionary:
	if _GUARD.is_empty():
		_GUARD.append(axe_key(AXE_GUARD, AXE_GUARD_WANT, {"head": Vector3(-0.32, 0.26, 1.66)}))
	return (_GUARD[0] as Dictionary).duplicate()


func axe_guard(n := 20) -> Array:
	var g := _guard_axe()
	var out := []
	for i in n:
		var a := TAU * i / n
		var p := g.duplicate()
		var pv: Vector3 = g["pelvis"]
		p["pelvis"] = Vector3(pv.x, pv.y + 0.01 * sin(a), pv.z + 0.012 * cos(a))
		p["lean"] = g["lean"] + 1.5 * sin(a)
		var hr: Vector3 = g["handR"][1]
		p["handR"] = ["w", Vector3(hr.x, hr.y, hr.z + 0.012 * cos(a))]
		p.erase("axe")
		out.append(p)
	return axe_hold(out)


func axe_swing() -> Array:
	var g := _guard_axe()
	var wind := axe_key(AXE_GUARD, Vector3(-0.5, -0.6, 0.62), {"head": Vector3(-0.78, -0.42, 1.78), "pyaw": -50.0, "twist": -38.0,
			"lean": 4.0, "hpitch": -2.0, "pelvis": Vector3(0.0, -0.06, -0.15), "elbowR": Vector3(-0.6, -0.5, -0.7), "elbowL": Vector3(0.3, -0.5, -0.8)})
	var mid := axe_key(AXE_GUARD, Vector3(-0.7, 0.55, -0.2), P({"head": Vector3(-0.78, 0.62, 1.22), "pyaw": -18.0, "twist": -6.0,
			"lean": 10.0, "pelvis": Vector3(0.0, 0.06, -0.16), "elbowR": Vector3(-0.7, -0.4, -0.6)}, AXE_STRIDE))
	var hit := axe_key(AXE_GUARD, Vector3(0.1, 0.9, -0.4), P({"head": Vector3(0.04, 1.1, 0.84), "pyaw": 8.0, "twist": 22.0, "lean": 16.0,
			"pelvis": Vector3(0.0, 0.12, -0.2), "elbowR": Vector3(-0.4, -0.6, -0.7)}, AXE_STRIDE))
	var follow := axe_key(AXE_GUARD, Vector3(0.85, 0.15, -0.5), P({"head": Vector3(0.82, 0.42, 0.56), "pyaw": 30.0, "twist": 40.0,
			"lean": 18.0, "pelvis": Vector3(0.0, 0.08, -0.2), "elbowR": Vector3(-0.2, -0.8, -0.6)}, AXE_STRIDE))
	return axe_frames([[0, g], [9, wind, "io"], [12, mid, "i"], [14, hit, "l"], [18, follow, "o"], [30, g, "io"]])


func axe_overhead() -> Array:
	var g := _guard_axe()
	var raise_ := axe_key(AXE_GUARD, Vector3(0.0, -0.5, -0.86), {"head": Vector3(-0.04, -0.42, 1.5), "pyaw": -14.0, "twist": -6.0,
			"lean": -12.0, "hpitch": -14.0, "pelvis": Vector3(0.0, -0.05, -0.06), "elbowR": Vector3(-0.9, 0.1, 0.4), "elbowL": Vector3(0.9, 0.1, 0.4)})
	var top := axe_key(AXE_GUARD, Vector3(0.0, 0.3, 0.95), P({"head": Vector3(-0.04, 0.5, 2.55), "pyaw": -10.0, "lean": 4.0,
			"hpitch": -6.0, "pelvis": Vector3(0.0, 0.04, -0.12), "elbowR": Vector3(-0.9, 0.0, 0.2), "elbowL": Vector3(0.9, 0.0, 0.2)}, AXE_STRIDE))
	var hit := axe_key(AXE_GUARD, Vector3(0.0, 0.6, -0.8), {"head": Vector3(-0.02, 1.15, 0.3), "pyaw": -6.0, "lean": 30.0,
			"hpitch": -16.0, "pelvis": Vector3(0.0, 0.18, -0.32), "elbowR": Vector3(-0.6, -0.5, -0.6), "elbowL": Vector3(0.6, -0.5, -0.6),
			"footL": ["w", Vector3(0.17, 0.42, 0)], "fyawL": -10.0, "footR": ["w", Vector3(-0.2, -0.3, 0.02)], "fyawR": 26.0, "fpitchR": 26.0,
			"kneeL": Vector3(0.3, 1.0, 0.0)})
	return axe_frames([[0, g], [10, raise_, "io"], [13, top, "i"], [15, hit, "l"], [21, hit], [36, g, "io"]])


func axe_backhand() -> Array:
	var g := _guard_axe()
	var wind := axe_key(AXE_GUARD, Vector3(0.55, -0.5, 0.65), {"head": Vector3(0.72, -0.3, 1.62), "pyaw": 18.0, "twist": 34.0,
			"lean": 6.0, "pelvis": Vector3(0.0, -0.03, -0.14), "elbowR": Vector3(-0.3, -0.6, -0.7), "elbowL": Vector3(0.9, -0.2, -0.5)})
	var hit := axe_key(AXE_GUARD, Vector3(-0.4, 0.85, -0.3), P({"head": Vector3(-0.12, 1.1, 0.92), "pyaw": -30.0, "twist": -20.0,
			"lean": 14.0, "pelvis": Vector3(0.0, 0.1, -0.18), "elbowR": Vector3(-0.9, -0.3, -0.4)}, AXE_STRIDE))
	var follow := axe_key(AXE_GUARD, Vector3(-0.9, -0.2, -0.3), P({"head": Vector3(-0.95, 0.3, 0.75), "pyaw": -50.0, "twist": -34.0,
			"lean": 12.0, "pelvis": Vector3(0.0, 0.06, -0.17), "elbowR": Vector3(-1.0, -0.1, -0.3)}, AXE_STRIDE))
	return axe_frames([[0, g], [8, wind, "io"], [12, hit, "i"], [16, follow, "o"], [28, g, "io"]])


func leap_slam() -> Array:
	var g := _guard_axe()
	var crouch := axe_key(AXE_GUARD, Vector3(-0.3, -0.8, 0.5), {"head": Vector3(-0.55, -0.62, 1.2), "pyaw": -10.0, "twist": -14.0,
			"lean": 32.0, "hpitch": -24.0, "pelvis": Vector3(0.0, -0.04, -0.44), "footL": ["w", Vector3(0.16, 0.16, 0)], "fyawL": 0.0,
			"footR": ["w", Vector3(-0.18, -0.16, 0)], "fyawR": 16.0, "kneeL": Vector3(0.35, 1.0, 0.0), "kneeR": Vector3(-0.35, 1.0, 0.0),
			"elbowR": Vector3(-0.7, -0.6, -0.3)})
	var launch := axe_key(AXE_GUARD, Vector3(-0.1, -0.5, 0.86), {"head": Vector3(-0.18, -0.1, 2.35), "pyaw": 0.0, "twist": 0.0,
			"lean": -4.0, "hpitch": -14.0, "pelvis": Vector3(0.0, 0.08, 0.02), "footL": ["p", Vector3(0.11, -0.14, -0.86)], "fpitchL": 58.0,
			"footR": ["p", Vector3(-0.11, -0.22, -0.84)], "fpitchR": 58.0, "kneeL": Vector3(0.1, 1.0, 0.0), "kneeR": Vector3(-0.1, 1.0, 0.0),
			"elbowR": Vector3(-0.9, 0.0, 0.2), "elbowL": Vector3(0.9, 0.0, 0.2)})
	var air := axe_key(AXE_GUARD, Vector3(0.0, -0.42, -0.9), {"head": Vector3(-0.05, -0.36, 1.45), "pyaw": 0.0, "twist": 0.0,
			"lean": -16.0, "hpitch": -18.0, "pelvis": Vector3(0.0, 0.0, 0.04), "footL": ["p", Vector3(0.14, 0.24, -0.56)], "fpitchL": 30.0,
			"kneeL": Vector3(0.3, 1.0, 0.6), "footR": ["p", Vector3(-0.14, 0.12, -0.62)], "fpitchR": 34.0, "kneeR": Vector3(-0.3, 1.0, 0.6),
			"elbowR": Vector3(-0.9, 0.1, 0.4), "elbowL": Vector3(0.9, 0.1, 0.4)})
	var reach := axe_key(air, Vector3(0.0, 0.3, 0.95), {"head": Vector3(-0.04, 0.52, 2.6), "lean": -4.0, "hpitch": -12.0,
			"footL": ["p", Vector3(0.16, 0.16, -0.78)], "fpitchL": 18.0, "footR": ["p", Vector3(-0.16, 0.04, -0.8)], "fpitchR": 20.0,
			"elbowR": Vector3(-0.9, 0.0, 0.2), "elbowL": Vector3(0.9, 0.0, 0.2)})
	var slam := axe_key(AXE_GUARD, Vector3(0.0, 0.72, -0.69), {"head": Vector3(0.0, 1.22, 0.28), "pyaw": -4.0, "twist": 0.0,
			"lean": 40.0, "hpitch": -26.0, "pelvis": Vector3(0.0, 0.16, -0.5), "footL": ["w", Vector3(0.24, 0.28, 0)], "fyawL": -10.0,
			"footR": ["w", Vector3(-0.24, -0.16, 0)], "fyawR": 20.0, "kneeL": Vector3(0.5, 1.0, 0.0), "kneeR": Vector3(-0.5, 1.0, 0.0),
			"elbowR": Vector3(-0.6, -0.5, -0.6), "elbowL": Vector3(0.6, -0.5, -0.6)})
	var rise := axe_key(slam, Vector3(-0.2, 0.3, 0.9), {"head": Vector3(-0.3, 0.72, 1.55), "pelvis": Vector3(0.0, 0.08, -0.3),
			"lean": 22.0, "hpitch": -8.0})
	return axe_frames([[0, g], [9, crouch, "io"], [13, launch, "o"], [18, air, "o"], [23, air], [25, reach, "io"], [27, slam, "i"],
			[34, slam], [42, rise, "io"], [52, g, "io"]])


func _throne() -> Dictionary:
	if _THRONE.is_empty():
		_THRONE.append(axe_fit(THRONE, Vector3(-0.05, 0.08, 1.0), null, 0.6))
	return (_THRONE[0] as Dictionary).duplicate()


func throne_idle(n := 72) -> Array:
	return seated(_throne(), n)


func throne_rise() -> Array:
	var t := _throne()
	t["axe"] = Vector3(-0.05, 0.08, 1.0)
	var tp: Vector3 = t["pelvis"]
	var lean := P(t, {"lean": 34.0, "hpitch": -6.0, "pelvis": Vector3(0.0, -THRONE_BACK + 0.06, tp.z + 0.02),
			"handL": ["w", Vector3(0.24, -0.02, 0.7)], "handR": ["w", Vector3(-0.26, 0.0, 0.76)]})
	var half := axe_fit(P(t, {"lean": 24.0, "hpitch": -4.0, "pelvis": Vector3(0.0, -THRONE_BACK * 0.45, -0.18),
			"handL": ["w", Vector3(0.22, 0.0, 0.7)], "handR": ["w", Vector3(-0.3, 0.12, 0.95)], "elbowR": Vector3(-0.6, -0.6, -0.5),
			"gripL": 0.5}), Vector3(-0.1, 0.15, 1.0))
	var stand := axe_fit(P(t, {"lean": 4.0, "hpitch": 0.0, "pelvis": Vector3(0.0, 0.0, -0.02), "handL": ["c", Vector3(0.36, 0.08, -0.58)],
			"elbowL": Vector3(0.3, -1.0, -0.3), "handR": ["w", Vector3(-0.34, 0.12, 1.02)], "elbowR": Vector3(-0.5, -0.8, -0.4),
			"gripL": 0.8, "wristL": 0.0}), Vector3(-0.1, 0.15, 1.0))
	var roar := axe_fit(P(t, {"lean": -14.0, "hpitch": -30.0, "pelvis": Vector3(0.0, -0.02, -0.1), "fyawL": 24.0, "fyawR": 24.0,
			"footL": ["w", Vector3(0.26, 0.04, 0)], "footR": ["w", Vector3(-0.26, -0.04, 0)],
			"handL": ["c", Vector3(0.56, 0.3, -0.1)], "elbowL": Vector3(1.0, -0.3, -0.5), "gripL": 1.0, "wristL": 0.0,
			"handR": ["w", Vector3(-0.42, 0.12, 2.0)], "elbowR": Vector3(-1.0, 0.0, 0.0)}), Vector3(-0.25, 0.25, 1.0))
	half["axe"] = Vector3(-0.1, 0.15, 1.0)
	stand["axe"] = Vector3(-0.1, 0.15, 1.0)
	roar["axe"] = Vector3(-0.25, 0.25, 1.0)
	var roar2 := P(roar, {"hpitch": -34.0, "lean": -16.0})
	return axe_frames([[0, t], [10, lean, "io"], [20, half, "io"], [28, stand, "io"], [34, roar, "o"], [44, roar2],
			[56, _guard_axe(), "io"]], [56])


# ------------------------------------------------------------------ swimming

static func _loop_path(keys: Array, u: float) -> Array:
	"""A smooth closed path through keys [[t 0..1, [values...]]...] (a periodic Catmull-Rom) at u (0..1)."""
	var n := keys.size()
	u = fposmod(u, 1.0)
	var i := n - 1
	if u >= keys[0][0]:
		i = 0
		for k in n:
			if keys[k][0] <= u:
				i = k
	var t0: float = keys[i][0]
	var t1: float = keys[(i + 1) % n][0] + (1.0 if i + 1 >= n else 0.0)
	var uu := u if u >= t0 else u + 1.0
	var s := (uu - t0) / (t1 - t0)
	var p0: Array = keys[posmod(i - 1, n)][1]
	var p1: Array = keys[i][1]
	var p2: Array = keys[(i + 1) % n][1]
	var p3: Array = keys[(i + 2) % n][1]
	var s2 := s * s
	var s3 := s * s * s
	var out := []
	for j in p0.size():
		var a: float = p0[j]
		var b: float = p1[j]
		var c: float = p2[j]
		var d: float = p3[j]
		out.append(0.5 * (2 * b + (-a + c) * s + (2 * a - 5 * b + 4 * c - d) * s2 + (-a + 3 * b - 3 * c + d) * s3))
	return out


func swim(n := 42) -> Array:
	var out := []
	for i in n:
		var u := i / float(n)
		var a := TAU * u
		var p := {"pelvis": Vector3(0.0, -0.22, 0.10 + 0.012 * cos(2 * a)), "ppitch": 76 + 1.5 * cos(2 * a), "lean": -18.0,
				"twist": 9.0 * sin(a + 0.6), "hpitch": -36 - 2.0 * cos(2 * a), "gripL": 0.12, "gripR": 0.12}
		for sd in [["L", 1.0, 0.0], ["R", -1.0, 0.5]]:
			var s: String = sd[0]
			var sx: float = sd[1]
			var ph: float = sd[2]
			var v := _loop_path(CRAWL_ARM, u + ph)
			p["hand" + s] = ["c", Vector3(v[0] * sx, v[1], v[2])]
			p["elbow" + s] = Vector3(v[3] * sx, v[4], v[5])
			p["wrist" + s] = v[6]
			var k := TAU * (2 * u + (0.0 if s == "L" else 0.5))
			var down := sin(k)
			var bend := maxf(0.0, sin(k + 1.2))
			p["foot" + s] = ["p", Vector3(0.095 * sx, 0.10 * down - 0.03 - 0.05 * bend, -0.835 + 0.06 * bend)]
			p["knee" + s] = Vector3(0.1 * sx, 1.0, 0.0)
			p["fpitch" + s] = 74 + 10 * sin(k - 0.5)
			p["fyaw" + s] = 6.0
		out.append(full(p))
	return out


func swim_idle(n := 60) -> Array:
	var out := []
	for i in n:
		var u := i / float(n)
		var a := TAU * u
		var p := {"pelvis": Vector3(0.0, 0.0, -0.22 + 0.014 * sin(2 * a)), "ppitch": 6.0, "lean": 7 + 1.5 * sin(2 * a), "hpitch": -10.0,
				"gripL": 0.1, "gripR": 0.1}
		for sd in [["L", 1.0, 0.0], ["R", -1.0, 0.5]]:
			var s: String = sd[0]
			var sx: float = sd[1]
			var ph: float = sd[2]
			var b := TAU * 2 * u
			p["hand" + s] = ["c", Vector3((0.50 + 0.12 * sin(b)) * sx, 0.30 + 0.05 * sin(2 * b), -0.34 + 0.02 * cos(b))]
			p["elbow" + s] = Vector3(1.0 * sx, -0.5, -0.3)
			p["wrist" + s] = 14 * cos(b)
			var c := TAU * (2 * u + ph)
			p["foot" + s] = ["p", Vector3((0.24 + 0.05 * sin(c)) * sx, 0.22 + 0.10 * cos(c), -0.62 + 0.08 * sin(c))]
			p["knee" + s] = Vector3(0.8 * sx, 1.0, 0.0)
			p["fpitch" + s] = 30 + 12 * sin(c)
			p["fyaw" + s] = 30.0
		out.append(full(p))
	return out


static func _arms(x: float, f: float, up: float, elbow := Vector3(1.0, -0.3, 0.3), wrist := 0.0) -> Dictionary:
	return {"handL": ["c", Vector3(x, f, up)], "handR": ["c", Vector3(-x, f, up)], "elbowL": elbow,
			"elbowR": Vector3(-elbow.x, elbow.y, elbow.z), "wristL": wrist, "wristR": wrist}


static func _legs(x: float, f: float, up: float, pitch: float, yaw: float, knee := Vector3(0.1, 1.0, 0.0)) -> Dictionary:
	return {"footL": ["p", Vector3(x, f, up)], "footR": ["p", Vector3(-x, f, up)], "fpitchL": pitch, "fpitchR": pitch, "fyawL": yaw,
			"fyawR": yaw, "kneeL": knee, "kneeR": Vector3(-knee.x, knee.y, knee.z)}


func dive(n := 48) -> Array:
	var glide := P(DIVE, _arms(0.10, 0.06, 0.44, Vector3(1.0, -0.3, 0.3), 4))
	var out_ := P(P(DIVE, {"ppitch": 88.0}), _arms(0.40, 0.10, 0.36, Vector3(1.0, -0.3, 0.3), -14))
	var pull := P(P(DIVE, {"ppitch": 82.0, "lean": -6.0, "hpitch": -36.0}), _arms(0.30, 0.36, 0.06, Vector3(1.0, -0.6, 0.4), 22))
	var chin := P(P(P(DIVE, {"ppitch": 84.0, "lean": -4.0, "hpitch": -34.0}), _arms(0.15, 0.22, 0.10, Vector3(0.6, 0.5, -0.6), 10)),
			_legs(0.17, -0.12, -0.44, 8, 44, Vector3(0.75, 1.0, 0.0)))
	var shoot := P(P(DIVE, _arms(0.10, 0.07, 0.40, Vector3(1.0, -0.3, 0.3), 4)), _legs(0.26, 0.02, -0.83, 50, 26, Vector3(0.6, 1.0, 0.0)))
	var keys := [[0, glide], [12, out_], [20, pull], [27, chin], [34, shoot, "o"], [40, glide, "o"], [n, glide]]
	var poses := K(keys)
	return poses.slice(0, poses.size() - 1)


func dive_idle(n := 60) -> Array:
	var out := []
	for i in n:
		var u := i / float(n)
		var a := TAU * u
		var p := {"pelvis": Vector3(0.0, -0.18, 0.0 + 0.018 * sin(a)), "ppitch": 46 + 2.0 * sin(a), "lean": 6.0, "hpitch": -32.0,
				"gripL": 0.15, "gripR": 0.15}
		for sd in [["L", 1.0, 0.0], ["R", -1.0, 0.5]]:
			var s: String = sd[0]
			var sx: float = sd[1]
			var ph: float = sd[2]
			var b := TAU * 2 * u
			p["hand" + s] = ["c", Vector3((0.34 + 0.09 * sin(b)) * sx, 0.32 + 0.04 * sin(2 * b), -0.32 + 0.02 * cos(b))]
			p["elbow" + s] = Vector3(1.0 * sx, -0.4, -0.4)
			p["wrist" + s] = 12 * cos(b)
			var k := TAU * (u + ph)
			p["foot" + s] = ["p", Vector3(0.11 * sx, -0.06 + 0.07 * sin(k), -0.835 + 0.025 * maxf(0.0, sin(k + 1.2)))]
			p["knee" + s] = Vector3(0.1 * sx, 1.0, 0.0)
			p["fpitch" + s] = 62 + 8 * sin(k - 0.5)
			p["fyaw" + s] = 8.0
		out.append(full(p))
	return out


# ------------------------------------------------------------------ with the rifle

func stow(c: Dictionary, skin: String) -> void:
	"""Every clip without the rifle up: the rifle folded in its holster (the automaton's)."""
	var g = STOW.get(skin)
	if g == null:
		return
	for name in c:
		var clip: Dictionary = c[name]
		if clip.get("gun", false):
			continue
		for pose in clip["poses"]:
			if pose.get("gun") == null:
				pose["gun"] = g
				pose["fold"] = 1.0


static func _w(m: Transform3D, local: Vector3) -> Array:
	var p := m * local
	return ["w", Vector3(p.x, -p.y, p.z)]


static func _track(n: int, pts: Array) -> Array:
	var out := []
	for f in n:
		var v: float = pts[-1][1]
		for i in pts.size() - 1:
			var f0: int = pts[i][0]
			var v0: float = pts[i][1]
			var f1: int = pts[i + 1][0]
			var v1: float = pts[i + 1][1]
			if f0 <= f and f <= f1:
				var t := (f - f0) / float(f1 - f0) if f1 > f0 else 1.0
				if pts[i + 1].size() > 2:
					t = t * t * (3 - 2 * t)
				v = v0 + (v1 - v0) * t
				break
		out.append(v)
	return out


func draw_clips(skin: String) -> Dictionary:
	var g: Dictionary = GUNS.get(skin, GUNS["automaton"])
	var s: Array = STOW[skin]
	var hold := [s[0], s[1], s[2], s[3], "right"]
	var grip: Vector3 = HOLSTER[0]
	var way: Vector3 = HOLSTER[1]
	var top: Vector3 = HOLSTER[2]
	var idle := full(g["idle"])
	var base := full(P(STAND, {"gun": s, "fold": 1.0, "lid": 0.0}))
	var lean := P(base, {"elbowR": Vector3(-1.0, -0.5, -0.1), "twist": -8.0, "hyaw": -18.0, "hpitch": 16.0, "lean": 6.0,
			"bend": -20.0, "pelvis": Vector3(0.0, 0.0, -0.03), "proll": -5.0})
	var reach := P(lean, {"handR": _w(R.solve(lean, false)["gun"], R.GUN_HAND_R)})
	var grab := P(reach, {"gun": hold})
	var out := P(grab, {"gun": ["tR", Vector3(grip.x + 0.15, grip.y, grip.z + 0.012), way, top, "right"], "bend": -27.0,
			"lean": 7.0, "proll": -8.0, "hpitch": 10.0})
	var up := P(STAND, {"gun": ["tR", Vector3(0.45, 0.09, -0.04), Vector3(0.0, 0.45, 1.0), Vector3(-0.55, 0.8, -0.1), "right"],
			"twist": -6.0, "hyaw": -10.0, "hpitch": 6.0, "bend": -4.0, "lean": 2.0})
	var over := P(STAND, {"gun": ["c", Vector3(-0.25, 0.20, -0.38), Vector3(0.35, 0.75, -0.45), Vector3(0.10, 0.45, 1.0), "right"],
			"twist": -8.0, "hyaw": -4.0})
	var mo: Transform3D = R.solve(over, false)["gun"]
	over["handL"] = _w(mo, Vector3(0.0, R.GUN_HAND_L.y, R.GUN_HAND_L.z - 0.07))
	idle = P(idle, {"handL": _w(R.solve(idle, false)["gun"], R.GUN_HAND_L)})
	var n := DRAW_N
	var draw := K([[0, base], [7, reach, "io"], [9, grab, "io"], [13, out, "io"], [18, up, "io"], [24, over, "io"], [n - 1, idle, "o"]])
	var holster := K([[0, idle], [7, over, "io"], [13, up, "io"], [18, out, "io"], [22, grab, "io"], [24, reach, "io"],
			[n - 1, base, "io"]])
	for st in [[draw, DRAW_LID, DRAW_FOLD], [holster, HOLSTER_LID, HOLSTER_FOLD]]:
		var poses: Array = st[0]
		var lv := _track(poses.size(), st[1])
		var fv := _track(poses.size(), st[2])
		for i in poses.size():
			poses[i]["lid"] = lv[i]
			poses[i]["fold"] = fv[i]
	return {"draw": {"poses": draw, "gun": true}, "holster": {"poses": holster, "gun": true}}


## The rifle at low ready (running, closing in: both hands on it, the stock under the arm, the muzzle down ahead).
const READY := ["c", Vector3(-0.16, 0.30, -0.31), Vector3(0.12, 1.0, -0.55), Vector3(0.0, 0.48, 0.88), "both"]


## A horizontal butt-stroke (in close, from the aim): the rifle drawn back to the right hip with the hips coiled, then
## the hips and chest uncoil and the right hand drives the butt round at the head (the muzzle swinging back past the
## left shoulder), a step in with the left foot; the recovery back to the aim. "hit" frame 8.
func gun_butt(aim: Dictionary) -> Array:
	var wind := P(aim, {"gun": ["c", Vector3(-0.26, 0.10, -0.30), Vector3(0.30, 0.90, 0.30), Vector3(-0.10, -0.30, 0.95), "both"],
			"pelvis": Vector3(0.0, -0.04, -0.10), "pyaw": -40.0, "twist": -22.0, "lean": 5.0, "hpitch": 4.0,
			"footR": ["w", Vector3(-0.15, -0.22, 0)], "fyawR": 38.0, "kneeL": Vector3(0.3, 1.0, 0.0), "kneeR": Vector3(-0.3, 1.0, 0.0)})
	var strike := P(aim, {"gun": ["c", Vector3(-0.05, 0.50, -0.05), Vector3(0.55, -0.80, 0.25), Vector3(-0.15, 0.20, 0.97), "both"],
			"pelvis": Vector3(0.02, 0.10, -0.12), "pyaw": -4.0, "twist": 24.0, "lean": 13.0, "hpitch": 0.0,
			"footL": ["w", Vector3(0.13, 0.36, 0)], "fyawL": -4.0, "footR": ["w", Vector3(-0.15, -0.20, 0)], "fyawR": 34.0,
			"fpitchR": 12.0, "kneeL": Vector3(0.3, 1.0, 0.0), "kneeR": Vector3(-0.3, 1.0, 0.0)})
	var follow := P(strike, {"gun": ["c", Vector3(0.02, 0.44, -0.10), Vector3(0.70, -0.68, 0.18), Vector3(-0.10, 0.15, 0.98), "both"],
			"twist": 30.0, "pyaw": 2.0, "lean": 12.0})
	return K([[0, aim], [5, wind, "o"], [8, strike, "i"], [10, strike], [13, follow, "o"], [22, aim, "io"]])


## A front kick with the rifle held at low ready (a shove off: the right knee up, the heel driven out at the belly, the
## chest back over the standing leg), then the foot down and the aim again. "hit" frame 6.
func gun_kick(aim: Dictionary) -> Array:
	var chamber := P(aim, {"gun": READY, "pelvis": Vector3(0.02, 0.05, -0.05), "pyaw": -10.0, "twist": 6.0, "ppitch": -12.0, "lean": 10.0,
			"footL": ["w", Vector3(0.10, 0.04, 0)], "fyawL": 6.0,
			"footR": ["p", Vector3(-0.03, 0.11, -0.535)], "kneeR": Vector3(0.0, 1.0, 0.8), "fpitchR": 40.0})
	var hit := P(chamber, {"pelvis": Vector3(0.02, 0.10, -0.04), "pyaw": 2.0, "ppitch": -24.0, "lean": 6.0,
			"footR": ["p", Vector3(-0.02, 0.74, -0.40)], "kneeR": Vector3(0.0, 0.6, 1.0), "fpitchR": -50.0})
	var back := P(hit, {"ppitch": -18.0, "lean": 8.0, "footR": ["p", Vector3(-0.03, 0.48, -0.50)], "kneeR": Vector3(0.0, 0.8, 1.0),
			"fpitchR": -10.0})
	return K([[0, aim], [4, chamber], [6, hit, "i"], [8, hit], [9, back], [11, chamber], [17, aim, "o"]])


## Hit with the rifle in hand: the shoulders knocked back and round, the rifle pulled in to the chest (both hands kept
## on it), a half step back - then the sights again.
func gun_hit(aim: Dictionary) -> Array:
	var back := P(aim, {"gun": ["c", Vector3(-0.20, 0.18, -0.38), Vector3(0.35, 0.80, -0.45), Vector3(0.0, 0.49, 0.87), "both"],
			"pelvis": Vector3(0.02, -0.10, -0.12), "pyaw": -38.0, "twist": -14.0, "lean": -16.0, "hpitch": -14.0, "htilt": 9.0,
			"footL": ["w", Vector3(0.12, 0.08, 0)], "fpitchL": -12.0})
	return K([[0, aim], [2, back, "snap"], [5, back], [12, aim, "o"]])


## Shot down with the rifle in hand: the reel (the left hand lets go, the muzzle drops), the fall (the right hand lets go:
## the rifle tumbles free), flat out - the rifle on its side on the ground by him.
func gun_ko(aim: Dictionary) -> Array:
	var keys := ko_keys(aim)
	var guns := [null,
		["c", Vector3(-0.30, 0.10, -0.45), Vector3(0.20, 0.60, -0.80), Vector3(0.0, 0.80, 0.60), "right"],
		["w", Vector3(-0.45, 0.25, 0.45), Vector3(0.70, 0.50, -0.50), Vector3(0.30, 0.40, 0.86), "none"],
		["w", Vector3(-0.50, 0.32, 0.035), Vector3(0.92, 0.39, 0.0), Vector3(-0.39, 0.92, 0.0), "none"]]
	for i in keys.size():
		var g = guns[mini(i, 3)]
		if g != null:
			keys[i] = [keys[i][0], P(keys[i][1], {"gun": g}), keys[i][2] if keys[i].size() > 2 else "io"]
	return K(keys)


## The rifle held down in the right hand alone (a throw, a shock): the muzzle at the ground ahead.
const ONE_HAND := ["c", Vector3(-0.30, 0.10, -0.66), Vector3(0.10, 0.42, -1.0), Vector3(0.0, 1.0, 0.4), "right"]


## A grenade lobbed overhand with the left hand, the rifle let down into the right: the left hand takes it from the belt,
## the chest coils (left shoulder back, the weight on the back foot, the arm cocked behind the head), then the step in
## and the whip of the arm up and over - let go high in front ("release" frame 13) - the follow-through, the aim again.
func gun_throw(aim: Dictionary) -> Array:
	var take := P(aim, {"gun": ONE_HAND, "pyaw": -8.0, "twist": 4.0, "lean": 6.0,
			"handL": ["c", Vector3(0.20, 0.08, -0.62)], "elbowL": Vector3(0.8, -0.6, -0.2), "gripL": 0.9})
	var wind := P(take, {"pelvis": Vector3(0.02, -0.08, -0.10), "pyaw": 26.0, "twist": 22.0, "lean": -8.0, "hpitch": -6.0,
			"footL": ["w", Vector3(0.12, 0.10, 0)], "fyawL": 10.0, "footR": ["w", Vector3(-0.15, -0.20, 0)], "fyawR": 30.0,
			"handL": ["w", Vector3(0.34, -0.36, 1.62)], "elbowL": Vector3(1.0, -0.4, 0.2), "wristL": -40.0, "gripL": 0.9})
	var throw_ := P(take, {"pelvis": Vector3(0.0, 0.14, -0.12), "pyaw": -18.0, "twist": -16.0, "lean": 16.0, "hpitch": 4.0,
			"footL": ["w", Vector3(0.12, 0.40, 0)], "fyawL": -6.0, "footR": ["w", Vector3(-0.15, -0.22, 0.03)], "fpitchR": 26.0, "fyawR": 26.0,
			"handL": ["w", Vector3(0.10, 0.62, 1.66)], "elbowL": Vector3(1.0, -0.5, -0.2), "wristL": 30.0, "gripL": 0.0})
	var follow := P(throw_, {"pelvis": Vector3(0.0, 0.16, -0.16), "lean": 22.0,
			"handL": ["w", Vector3(-0.08, 0.52, 0.98)], "elbowL": Vector3(1.0, -0.6, 0.0), "wristL": 10.0})
	return K([[0, aim], [5, take, "io"], [10, wind, "o"], [12, wind], [13, throw_, "i"], [16, follow, "o"], [28, aim, "io"]])


## Electrocuted: knees buckling, the arms flung out and rigid, fingers splayed, the head and chest jerking - a fast,
## uneven tremble (a loop of short jolts). `gun`: the rifle kept clenched in the right hand.
func shocked(base: Dictionary, gun: Variant = null) -> Array:
	var keys := []
	var n := 10
	for i in n + 1:
		var a := float(i % n)
		var j1 := sin(a * 2.7) * 0.5 + sin(a * 5.3) * 0.5
		var j2 := cos(a * 3.9) * 0.6 + sin(a * 1.7) * 0.4
		var p := {"pelvis": Vector3(0.0, -0.03, -0.10 + 0.02 * j2), "lean": 10.0 + 7.0 * j1, "twist": 6.0 * j2, "hpitch": -12.0 + 10.0 * j2,
			"htilt": 9.0 * j1, "pyaw": 4.0 * j1,
			"footL": ["w", Vector3(0.17, 0.04, 0)], "fyawL": 18.0, "footR": ["w", Vector3(-0.17, -0.04, 0)], "fyawR": 18.0,
			"kneeL": Vector3(0.6, 1.0, 0.0), "kneeR": Vector3(-0.6, 1.0, 0.0),
			"handL": ["c", Vector3(0.52 + 0.04 * j2, 0.18 + 0.05 * j1, -0.22 + 0.06 * j1)], "elbowL": Vector3(1.0, -0.2, -0.4),
			"wristL": 30.0 * j2, "gripL": 0.0 if i % 2 == 0 else 0.35}
		if gun != null:
			p["gun"] = gun
			p["gripR"] = 1.0
		else:
			p["handR"] = ["c", Vector3(-0.52 - 0.04 * j1, 0.16 + 0.05 * j2, -0.24 + 0.06 * j2)]
			p["elbowR"] = Vector3(-1.0, -0.2, -0.4)
			p["wristR"] = 30.0 * j1
			p["gripR"] = 0.35 if i % 2 == 0 else 0.0
		keys.append([i * 2, P(base, p), "l"])
	return K(keys)


func gun_clips(skin: String) -> Dictionary:
	var g: Dictionary = GUNS.get(skin, GUNS["automaton"])
	var idle := full(g["idle"])
	var aim := full(g["aim"])
	var ga: Array = aim["gun"]
	var g1: Vector3 = ga[1]
	var g2: Vector3 = ga[2]
	var rec := P(aim, {"gun": [ga[0], Vector3(g1.x, g1.y - 0.045, g1.z + 0.008), Vector3(g2.x, g2.y, 0.07), ga[3], ga[4]],
			"lean": aim["lean"] - 3})
	var low := P(idle, {"pelvis": Vector3(0.0, -0.02, -0.34), "lean": 14.0, "hpitch": -6.0,
			"footL": ["w", Vector3(0.10, 0.10, 0)], "footR": ["w", Vector3(-0.11, -0.10, 0.02)]})   # (tactics: crouched behind cover, the gun up)
	return {
		"gun_crouch": {"poses": breathe(low, 24, {"arms": 0.0}), "loop": true, "gun": true},
		"gun_crouch_walk": {"poses": crouched(walk(34, {"gun": g["idle"], "L": 0.46})), "loop": true, "gun": true},
		"gun_crouch_still": {"poses": crouched(breathe(P(idle, {"footL": ["w", Vector3(0.13, 0.08, 0)], "footR": ["w", Vector3(-0.13, -0.08, 0)]}), 24, {"arms": 0.0})), "loop": true, "gun": true},
		"gun_idle": {"poses": breathe(idle, 24, {"arms": 0.0}), "loop": true, "gun": true},
		"gun_walk": {"poses": walk(30, {"gun": g["idle"]}), "loop": true, "gun": true},
		"gun_run": {"poses": run(24, {"gun": {"gun": READY}}), "loop": true, "gun": true},
		"gun_aim": {"poses": breathe(aim, 24, {"arms": 0.0, "amp": 0.004}), "loop": true, "gun": true},
		"gun_advance": {"poses": walk(26, {"gun": aim, "aim": true, "L": 0.70, "pz": -0.06, "pyaw0": -12.0, "twist0": 2.0,
				"lean": 7.0, "gbob": 0.003}), "loop": true, "gun": true},
		"gun_back": {"poses": walk(28, {"gun": aim, "aim": true, "L": 0.50, "pz": -0.05, "pyaw0": -12.0, "twist0": 2.0,
				"lean": 3.0, "gbob": 0.003, "reverse": true}), "loop": true, "gun": true},
		"gun_strafe_l": {"poses": strafe(16, 1.0, aim), "loop": true, "gun": true},
		"gun_strafe_r": {"poses": strafe(16, -1.0, aim), "loop": true, "gun": true},
		"gun_butt": {"poses": gun_butt(aim), "gun": true, "marks": {"hit": 8}},
		"gun_kick": {"poses": gun_kick(aim), "gun": true, "marks": {"hit": 6}},
		"gun_hit": {"poses": gun_hit(aim), "gun": true},
		"gun_ko": {"poses": gun_ko(aim), "gun": true},
		"gun_throw": {"poses": gun_throw(aim), "gun": true, "marks": {"release": 13}},
		"gun_shocked": {"poses": shocked(idle, ONE_HAND), "loop": true, "gun": true},
		"raise": {"poses": K([[0, idle], [6, aim, "o"]]), "gun": true},
		"fire": {"poses": K([[0, aim], [1, rec, "l"], [2, rec], [5, aim, "o"]]), "gun": true, "marks": {"hit": 0}},
	}


# ------------------------------------------------------------------ the lot

func clips(skin := "automaton") -> Dictionary:
	var idle_base := P(STAND, MINOAN_HANDS) if skin in MINOAN_BODY else (P(STAND, MINOTAUR_HANDS) if skin == "minotaur" else STAND)
	var walk_o := MINOAN_WALK if skin in MINOAN_BODY else (MINOTAUR_WALK if skin == "minotaur" else {})
	var pd := put_down()
	var pu := pick_up()
	var c := {
		"idle": {"poses": breathe(idle_base, 24), "loop": true},
		"guard": {"poses": bounce(GUARD, 16), "loop": true},
		"crouch": {"poses": breathe(P(idle_base, {"pelvis": Vector3(0.0, -0.02, -0.34), "lean": 18.0, "hpitch": -8.0,
				"footL": ["w", Vector3(0.10, 0.10, 0)], "footR": ["w", Vector3(-0.11, -0.10, 0.02)]}), 24), "loop": true},
		"heal": {"poses": heal_(), "loop": true},
		"walk": {"poses": walk(30, walk_o), "loop": true},
		"crouch_walk": {"poses": crouched(walk(34, P(walk_o, {"L": 0.46, "arm": 0.08}))), "loop": true},
		"crouch_still": {"poses": crouched(breathe(P(idle_base, {"footL": ["w", Vector3(0.13, 0.08, 0)], "footR": ["w", Vector3(-0.13, -0.08, 0)]}), 24)), "loop": true},
		"prone": {"poses": prone_idle(), "loop": true},
		"prone_crawl": {"poses": prone_crawl(), "loop": true},
		"run": {"poses": run(24), "loop": true},
		"jab": {"poses": jab(), "marks": {"hit": 3}},
		"cross": {"poses": cross(), "marks": {"hit": 5}},
		"hook": {"poses": hook(), "marks": {"hit": 7}},
		"uppercut": {"poses": uppercut(), "marks": {"hit": 7}},
		"front": {"poses": front(), "marks": {"hit": 6}},
		"round": {"poses": round_(), "marks": {"hit": 8}},
		"hit": {"poses": hit_()},
		"block": {"poses": block()},
		"ko": {"poses": ko()},
		"shocked": {"poses": shocked(idle_base), "loop": true},
		"sit": {"poses": seated(on_seat(SIT, skin), 90), "loop": true},
		"stool": {"poses": seated(on_seat(STOOL, skin), 90), "loop": true},
		"carry": {"poses": carry(30), "loop": true},
		"carry_idle": {"poses": carry_idle(48), "loop": true},
		"put_down": {"poses": pd[0], "box": pd[1], "marks": {"release": PUT_RELEASE}},
		"pick_up": {"poses": pu[0], "box": pu[1], "marks": {"grip": PICK_GRIP}},
		"console": {"poses": console(120), "loop": true},
		"sleep": {"poses": sleep(), "loop": true},
	}
	if skin == "automaton":
		c.merge({
			"elbow": {"poses": elbow(), "marks": {"hit": 5}},
			"knee": {"poses": knee(), "marks": {"hit": 6}},
			"side": {"poses": side(), "marks": {"hit": 7}},
			"spin": {"poses": spin(), "marks": {"hit": 9}},
			"sweep": {"poses": sweep(), "marks": {"hit": 8}},
			"flykick": {"poses": flykick(), "marks": {"hit": 9, "off": 5, "land": 16}},
			"palm": {"poses": palm(), "marks": {"hit": 7}},
			"leap": {"poses": leap(), "marks": {"off": 5, "land": 19}},
			"jump": {"poses": jump()},
			"fall": {"poses": fall(), "loop": true},
			"jet": {"poses": jet(), "loop": true},
			"climb": {"poses": climb(), "loop": true},
			"slide": {"poses": slide(), "loop": true},
			"climb_side": {"poses": climb_side(), "loop": true},
			"swim": {"poses": swim(), "loop": true},
			"swim_idle": {"poses": swim_idle(), "loop": true},
			"dive": {"poses": dive(), "loop": true},
			"dive_idle": {"poses": dive_idle(), "loop": true},
			"cast_bolt": {"poses": cast_bolt(), "marks": {"cast": 10}},
			"cast_sky": {"poses": cast_sky(), "marks": {"cast": 12}},
			"cast_dome": {"poses": cast_dome(), "marks": {"cast": 11}},
			"cast_summon": {"poses": cast_summon(), "marks": {"cast": 12}},
			"fish_cast": {"poses": fish_cast(), "marks": {"cast": 13}},
			"fish_wait": {"poses": fish_wait(), "loop": true},
			"fish_reel": {"poses": fish_reel(), "loop": true},
		}, true)
	elif skin == "pirate":
		c.merge({
			"side": {"poses": side(), "marks": {"hit": 7}},
			"sweep": {"poses": sweep(), "marks": {"hit": 8}},
		}, true)
	else:
		c["side"] = {"poses": side(), "marks": {"hit": 7}}
	if skin == "minotaur":
		c.merge({"yield": {"poses": yield_()}, "yield_idle": {"poses": yield_idle(), "loop": true},
				"guard": {"poses": axe_guard(), "loop": true},
				"axe_swing": {"poses": axe_swing(), "marks": {"hit": 14}},
				"axe_overhead": {"poses": axe_overhead(), "marks": {"hit": 15}},
				"axe_backhand": {"poses": axe_backhand(), "marks": {"hit": 12}},
				"leap_slam": {"poses": leap_slam(), "marks": {"off": 13, "land": 27, "hit": 27}},
				"throne_idle": {"poses": throne_idle(), "loop": true},
				"throne_rise": {"poses": throne_rise(), "marks": {"up": 28, "roar": 34}}}, true)
	c.merge(gun_clips(skin), true)
	if skin == "automaton":   # (its own gaits, standing, jump and flight)
		c.merge((load("res://scripts/world/models/android/aut_moves.gd") as GDScript).clips(self, GUNS[skin]["idle"], READY), true)
	if STOW.has(skin):
		stow(c, skin)
		c.merge(draw_clips(skin), true)
	for name in c:
		var cl: Dictionary = c[name]
		if not cl.has("loop"):
			cl["loop"] = false
		if not cl.has("gun"):
			cl["gun"] = false
		if not cl.has("marks"):
			cl["marks"] = {}
	return c
