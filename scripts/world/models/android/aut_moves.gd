extends RefCounted
## The automaton's own way of moving (no class_name: load by path): its gaits - walk, jog, run - its standing, its
## jump, fall and landing, and its flight on the boot thrusters. moves.gd merges clips() over the clips every android
## shares; poses as there (rig.gd DEFAULT; (to its left, forward, up) in metres, degrees).
##
## The gaits are made from the ground up: the foot that bears stays where it was put - it rolls from the heel, over the
## flat sole, off the ball - while the body goes over it at the clip's own pace (PACE, m/s at the clip's own speed;
## the walker plays it at its speed / PACE, so the feet never slide).

const Bones := preload("res://scripts/world/models/android/bones.gd")

const PACE := {"walk": 1.5, "jog": 3.6, "run": 7.6, "crouch_walk": 1.2, "climb": 2.2, "climb_run": 3.6}
const HEEL := -0.05        # m, the heel ahead of the ankle
const BALL := 0.13         # m, the ball of the foot ahead of it

## A gait: n frames a cycle (30 fps), "st" the share of it a foot bears; "at" where the heel lands (m ahead of the hips);
## heel / off: the foot's pitch (degrees) as it lands and leaves; lift: the swinging ankle's height; bob, sink: the hips';
## sway, roll, yaw: theirs too; twist, lean: the chest's; arms: the hands behind, passing and ahead (the left one, the
## chest's space) and lag, the share of a cycle they trail the legs by.
const WALK := {"n": 28, "st": 0.61, "at": 0.31, "heel": -17.0, "off": 48.0, "lift": 0.09, "kick": 26.0, "bob": 0.014, "sink": -0.045,
	"sway": 0.022, "roll": 3.0, "yaw": 6.0, "twist": 11.0, "lean": 3.0, "x": 0.085, "toe": 6.0, "grip": 0.42,
	"back": Vector3(0.30, -0.15, -0.61), "pass": Vector3(0.315, 0.04, -0.635), "front": Vector3(0.26, 0.23, -0.55), "lag": 0.03}
const JOG := {"n": 20, "st": 0.35, "at": 0.22, "heel": -7.0, "off": 48.0, "lift": 0.20, "kick": 44.0, "bob": -0.028, "sink": -0.075,
	"sway": 0.012, "roll": 3.5, "yaw": 8.0, "twist": 17.0, "lean": 8.0, "x": 0.065, "toe": 4.0, "grip": 0.7,
	"back": Vector3(0.31, -0.15, -0.47), "pass": Vector3(0.30, 0.08, -0.50), "front": Vector3(0.21, 0.29, -0.31), "lag": 0.03}
const RUN := {"n": 17, "st": 0.2, "at": 0.20, "heel": -2.0, "off": 50.0, "lift": 0.33, "kick": 58.0, "bob": -0.034, "sink": -0.08,
	"sway": 0.008, "roll": 4.0, "yaw": 11.0, "twist": 24.0, "lean": 14.0, "x": 0.05, "toe": 2.0, "grip": 0.95,
	"back": Vector3(0.31, -0.20, -0.47), "pass": Vector3(0.29, 0.07, -0.47), "front": Vector3(0.18, 0.33, -0.20), "lag": 0.03}
const SNEAK := {"n": 32, "st": 0.62, "at": 0.24, "heel": -8.0, "off": 34.0, "lift": 0.09, "kick": 14.0, "bob": 0.008, "sink": 0.045,
	"sway": 0.02, "roll": 2.0, "yaw": 5.0, "twist": 7.0, "lean": 4.0, "x": 0.10, "toe": 8.0, "grip": 0.45,
	"back": Vector3(0.31, -0.06, -0.58), "pass": Vector3(0.32, 0.06, -0.58), "front": Vector3(0.28, 0.18, -0.52), "lag": 0.03}


## Every clip of its own: {name: {"poses", "loop"...}} (moves.gd's form). `mv`: moves.gd's instance.
static func clips(mv, gun_idle: Dictionary, ready: Array) -> Dictionary:
	var c := water_and_walls(mv)
	c.merge({
		"idle": {"poses": idle(mv, mv.STAND), "loop": true},
		"walk": {"poses": gait(mv, WALK, PACE["walk"]), "loop": true},
		"jog": {"poses": gait(mv, JOG, PACE["jog"]), "loop": true},
		"run": {"poses": gait(mv, RUN, PACE["run"]), "loop": true},
		"crouch_walk": {"poses": mv.crouched(gait(mv, SNEAK, PACE["crouch_walk"])), "loop": true},
		"gun_idle": {"poses": idle(mv, gun_idle, false), "loop": true, "gun": true},
		"gun_walk": {"poses": gait(mv, WALK, PACE["walk"], gun_idle["gun"], 0.008), "loop": true, "gun": true},
		"gun_jog": {"poses": gait(mv, JOG, PACE["jog"], ready, 0.014), "loop": true, "gun": true},
		"gun_run": {"poses": gait(mv, RUN, PACE["run"], ready, 0.018), "loop": true, "gun": true},
		"gun_crouch_walk": {"poses": mv.crouched(gait(mv, SNEAK, PACE["crouch_walk"], gun_idle["gun"], 0.005)), "loop": true, "gun": true},
		"jump": {"poses": jump(mv)},
		"fall": {"poses": fall(mv), "loop": true},
		"land": {"poses": land(mv)},
		"jet": {"poses": hover(mv), "loop": true},
		"jet_up": {"poses": rise(mv), "loop": true},
		"jet_fly": {"poses": fly(mv), "loop": true},
	})
	return c


## In the water and on a wall (the walker picks the stroke by its speed).
static func water_and_walls(mv) -> Dictionary:
	return {
		"swim": {"poses": front_crawl(mv), "loop": true},
		"swim_slow": {"poses": breast(mv, 50, false), "loop": true},
		"swim_idle": {"poses": tread(mv), "loop": true},
		"dive": {"poses": breast(mv, 48, true), "loop": true},
		"dive_fast": {"poses": dolphin(mv), "loop": true},
		"dive_idle": {"poses": hang(mv), "loop": true},
		"climb": {"poses": scale_wall(mv, PACE["climb"], 18, 0.56, 0.5, 1.0), "loop": true},
		"climb_run": {"poses": scale_wall(mv, PACE["climb_run"], 17, 0.37, 0.33, 1.5), "loop": true},
		"climb_idle": {"poses": hold_wall(mv), "loop": true},
	}


# ------------------------------------------------------------------ the gaits

static func _s(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## The ankle over a foot turned `pitch` degrees (toes down) about the ground point `x` ahead of it (HEEL / BALL):
## (forward of that point, up from the ankle's height standing).
static func _over(x: float, pitch: float) -> Vector2:
	var a := deg_to_rad(pitch)
	var h := Bones.ANKLE_Z
	return Vector2(-x * cos(a) + h * sin(a), x * sin(a) + h * cos(a) - h)


## The bearing foot, `s` 0..1 of its time on the ground, `way` m the body goes over it: (forward, up, pitch).
static func _bearing(g: Dictionary, s: float, way: float) -> Vector3:
	var heel: float = float(g["at"]) - way * s
	var down := 0.16                                  # (the sole flat by then)
	var up := 0.52 if float(g["st"]) > 0.5 else 0.4   # (the heel leaves the ground)
	if s < down:
		var p: float = float(g["heel"]) * (1.0 - _s(s / down))
		var o := _over(HEEL, p)
		return Vector3(heel + o.x, o.y, p)
	var p2: float = float(g["off"]) * pow(maxf(0.0, (s - up) / (1.0 - up)), 1.6)
	var o2 := _over(BALL, p2)
	return Vector3(heel - HEEL + BALL + o2.x, o2.y, p2)


## The swinging foot, `t` 0..1 of its time in the air: from where it left the ground to where it lands, leaving and
## arriving at the ground's own speed (no jerk at either end), the heel kicked up behind, the toes lifted to land.
static func _swinging(g: Dictionary, t: float, way: float) -> Vector3:
	var a := _bearing(g, 1.0, way)
	var b := _bearing(g, 0.0, way)
	var v: float = -way / float(g["st"]) * (1.0 - float(g["st"])) * 0.6
	var t2 := t * t
	var t3 := t2 * t
	var x := (2 * t3 - 3 * t2 + 1) * a.x + (t3 - 2 * t2 + t) * v + (-2 * t3 + 3 * t2) * b.x + (t3 - t2) * v
	var up := lerpf(a.y, b.y, _s(t)) + float(g["lift"]) * pow(sin(PI * pow(t, 0.8)), 1.3)
	var pitch := lerpf(a.z, b.z, _s(t * 1.15)) + float(g["kick"]) * sin(PI * minf(1.0, t * 1.5)) * (1.0 - t)
	return Vector3(x, up, pitch)


static func _foot(g: Dictionary, ph: float, way: float) -> Vector3:
	var st: float = g["st"]
	return _bearing(g, ph / st, way) if ph < st else _swinging(g, (ph - st) / (1.0 - st), way)


## A hand's swing, `k` -1 (behind) .. 1 (ahead): through three places on an arc.
static func _swing(g: Dictionary, k: float, sx: float) -> Vector3:
	var a: Vector3 = g["back"]
	var m: Vector3 = g["pass"]
	var b: Vector3 = g["front"]
	var q := a * (k * (k - 1.0) * 0.5) + m * (1.0 - k * k) + b * (k * (k + 1.0) * 0.5)
	return Vector3(q.x * sx, q.y, q.z)


## A gait's cycle at `pace` m/s, the left heel landing on frame 0. `gun`: the rifle held so, in both hands.
static func gait(mv, g: Dictionary, pace: float, gun = null, gbob := 0.0) -> Array:
	var n: int = g["n"]
	var st: float = g["st"]
	var way := pace * st * n / 30.0      # (m the body goes over a foot)
	var steady := 0.4 if gun != null else 1.0
	var out := []
	for i in n:
		var u := i / float(n)
		var l := _foot(g, u, way)
		var r := _foot(g, fposmod(u + 0.5, 1.0), way)
		var mid := cos(TAU * (u - st * 0.5))             # (1: over the left foot, -1: over the right)
		var step := cos(2.0 * TAU * (u - st * 0.5))      # (1: over either foot, -1: between them)
		var c := cos(TAU * u)                            # (1: the left leg ahead)
		var cl := cos(TAU * (u - float(g["lag"])))       # (the chest and arms, a moment after)
		var p := {
			"pelvis": Vector3(float(g["sway"]) * mid, 0.0, float(g["sink"]) + float(g["bob"]) * step),
			"pyaw": -float(g["yaw"]) * c, "proll": float(g["roll"]) * mid, "ppitch": float(g["lean"]) * 0.25,
			"twist": float(g["twist"]) * cl * steady, "bend": float(g["roll"]) * 0.7 * mid,
			"lean": float(g["lean"]) + 1.2 * cos(2.0 * TAU * (u - st * 0.5 - 0.06)),
			"hpitch": -float(g["lean"]) * 0.75 - 1.0 * step, "htilt": -float(g["roll"]) * 0.25 * mid,
			"footL": ["w", Vector3(float(g["x"]), l.x, l.y)], "fpitchL": l.z, "fyawL": float(g["toe"]),
			"footR": ["w", Vector3(-float(g["x"]), r.x, r.y)], "fpitchR": r.z, "fyawR": float(g["toe"]),
			"kneeL": Vector3(0.07, 1.0, 0.0), "kneeR": Vector3(-0.07, 1.0, 0.0)}
		if gun == null:
			var fwd := cl
			p["handL"] = ["c", _swing(g, -fwd, 1.0)]
			p["handR"] = ["c", _swing(g, fwd, -1.0)]
			p["elbowL"] = Vector3(0.45, -1.0, -0.25)
			p["elbowR"] = Vector3(-0.45, -1.0, -0.25)
			p["wristL"] = 5.0 * cos(TAU * (u - 0.14))    # (the hands trail the forearms)
			p["wristR"] = -5.0 * cos(TAU * (u - 0.14))
			p["gripL"] = g["grip"]
			p["gripR"] = g["grip"]
		else:
			var g1: Vector3 = gun[1]
			p["gun"] = [gun[0], g1 + Vector3(0.006 * cl, 0.0, gbob * cos(2.0 * TAU * (u - st * 0.5 - 0.08))), gun[2], gun[3], gun[4]]
		out.append(mv.full(p))
	return out


# ------------------------------------------------------------------ standing

## Standing (played at a quarter speed: 12.8 s): four slow breaths, the weight eased once over each foot, the head
## going a little its own way.
static func idle(mv, base: Dictionary, arms := true) -> Array:
	var n := 96
	var out := []
	for i in n:
		var a := TAU * i / n
		var br := sin(4.0 * a)
		var w := sin(a) + 0.18 * sin(2.0 * a + 0.7)      # (the weight: over the left foot, over the right)
		var p: Dictionary = mv.full(base)
		var pv: Vector3 = p["pelvis"]
		p["pelvis"] = pv + Vector3(0.022 * w, 0.004 * sin(2.0 * a), 0.003 * br - 0.004 * absf(w))
		p["proll"] = float(p["proll"]) + 1.7 * w
		p["bend"] = float(p["bend"]) + 1.5 * w
		p["pyaw"] = float(p["pyaw"]) + 1.6 * sin(a - 0.5)
		p["lean"] = float(p["lean"]) + 1.1 * br
		p["hpitch"] = float(p["hpitch"]) - 0.8 * sin(4.0 * a - 0.7) + 1.5 * sin(2.0 * a + 1.0)
		p["hyaw"] = float(p["hyaw"]) + 6.0 * sin(a + 0.9) + 2.0 * sin(3.0 * a)
		p["htilt"] = float(p["htilt"]) - 1.0 * w
		if arms:
			var ql: Vector3 = p["handL"][1]
			var qr: Vector3 = p["handR"][1]
			p["handL"] = ["c", ql + Vector3(0.006 * w, 0.03 + 0.008 * sin(a - 0.9), 0.004 * sin(4.0 * a - 0.6))]
			p["handR"] = ["c", qr + Vector3(0.006 * w, 0.015 - 0.008 * sin(a - 0.9), 0.004 * sin(4.0 * a - 0.8))]
			p["gripL"] = 0.42 + 0.05 * sin(2.0 * a)
			p["gripR"] = 0.48 - 0.05 * sin(2.0 * a + 1.0)
		out.append(p)
	return out


# ------------------------------------------------------------------ jumping, falling, landing

const DROP := {"pelvis": Vector3(0, 0, -0.02), "lean": 7.0, "hpitch": -2.0,
	"footL": ["p", Vector3(0.0, 0.13, -0.76)], "fpitchL": 20.0, "fyawL": 5.0, "kneeL": Vector3(0.12, 1.0, 0.3),
	"footR": ["p", Vector3(0.0, -0.07, -0.80)], "fpitchR": 32.0, "fyawR": 5.0, "kneeR": Vector3(-0.12, 1.0, 0.3),
	"handL": ["c", Vector3(0.38, 0.16, -0.44)], "elbowL": Vector3(0.8, -0.8, -0.2), "wristL": -8.0,
	"handR": ["c", Vector3(-0.39, 0.06, -0.46)], "elbowR": Vector3(-0.8, -0.8, -0.2), "wristR": -8.0, "gripL": 0.3, "gripR": 0.35}


## Off the ground: the legs driven straight, the arms thrown up with it, a knee drawn up at the top - into the fall.
static func jump(mv) -> Array:
	var push: Dictionary = mv.P(DROP, {"lean": 2.0, "hpitch": -10.0,
			"footL": ["p", Vector3(0.0, -0.06, -0.86)], "fpitchL": 48.0, "footR": ["p", Vector3(0.0, -0.14, -0.85)], "fpitchR": 55.0,
			"handL": ["c", Vector3(0.27, 0.27, -0.26)], "elbowL": Vector3(0.5, -0.9, -0.3),
			"handR": ["c", Vector3(-0.27, 0.23, -0.30)], "elbowR": Vector3(-0.5, -0.9, -0.3), "gripL": 0.6, "gripR": 0.6})
	var top: Dictionary = mv.P(DROP, {"lean": 9.0, "hpitch": -4.0, "twist": -5.0,
			"footL": ["p", Vector3(0.0, 0.22, -0.60)], "fpitchL": 14.0, "footR": ["p", Vector3(0.0, -0.10, -0.76)], "fpitchR": 36.0,
			"handL": ["c", Vector3(0.33, 0.20, -0.36)], "handR": ["c", Vector3(-0.34, 0.15, -0.39)]})
	return mv.K([[0, push], [3, push, "o"], [11, top, "io"], [20, DROP, "io"]])


static func fall(mv) -> Array:
	var n := 48
	var out := []
	for i in n:
		var a := TAU * i / n
		var p: Dictionary = mv.full(DROP)
		p["lean"] = 7.0 + 1.5 * sin(a)
		p["twist"] = 2.5 * sin(a + 0.6)
		p["proll"] = 1.5 * sin(a)
		p["handL"] = ["c", Vector3(0.38, 0.16, -0.44) + Vector3(0.015 * sin(a - 0.8), 0.03 * sin(a - 0.6), 0.025 * cos(a - 0.6))]
		p["handR"] = ["c", Vector3(-0.39, 0.06, -0.46) + Vector3(0.015 * sin(a - 0.8), -0.03 * sin(a - 0.4), -0.025 * cos(a - 0.4))]
		p["footL"] = ["p", Vector3(0.0, 0.13 + 0.035 * sin(a), -0.76 - 0.01 * cos(a))]
		p["footR"] = ["p", Vector3(0.0, -0.07 - 0.035 * sin(a), -0.80 + 0.01 * cos(a))]
		out.append(p)
	return out


## Down on both feet: the knees and hips take it, the arms come down after, and up again.
static func land(mv) -> Array:
	var touch: Dictionary = mv.P(mv.STAND, {"pelvis": Vector3(0.0, -0.03, -0.09), "lean": 9.0, "hpitch": -4.0,
			"footL": ["w", Vector3(0.13, 0.07, 0)], "footR": ["w", Vector3(-0.13, -0.06, 0)],
			"handL": ["c", Vector3(0.36, 0.15, -0.44)], "handR": ["c", Vector3(-0.37, 0.08, -0.46)]})
	var deep: Dictionary = mv.P(touch, {"pelvis": Vector3(0.0, -0.10, -0.27), "ppitch": 12.0, "lean": 19.0, "hpitch": -18.0,
			"kneeL": Vector3(0.22, 1.0, 0.0), "kneeR": Vector3(-0.22, 1.0, 0.0),
			"handL": ["c", Vector3(0.33, 0.20, -0.52)], "handR": ["c", Vector3(-0.34, 0.14, -0.54)]})
	var up: Dictionary = mv.P(touch, {"pelvis": Vector3(0.0, 0.0, -0.03), "lean": 3.0, "hpitch": -1.0,
			"handL": ["c", Vector3(0.30, 0.06, -0.64)], "handR": ["c", Vector3(-0.30, 0.04, -0.64)]})
	return mv.K([[0, touch], [4, deep, "o"], [6, deep], [15, up, "io"], [20, mv.STAND, "io"]])


# ------------------------------------------------------------------ on the boot thrusters

## Hovering: hung from the hips, the arms easy at its sides with the elbows a little bent, one knee softer than the
## other; the feet work under it to keep the balance, and the chest, then the hands, follow the hips' drift.
const HOVER := {"pelvis": Vector3.ZERO, "lean": 4.0, "hpitch": -4.0,
	"footL": ["p", Vector3(0.0, 0.05, -0.862)], "fpitchL": 9.0, "fyawL": 7.0, "kneeL": Vector3(0.1, 1.0, 0.1),
	"footR": ["p", Vector3(0.0, -0.08, -0.825)], "fpitchR": 20.0, "fyawR": 7.0, "kneeR": Vector3(-0.1, 1.0, 0.1),
	"handL": ["c", Vector3(0.315, 0.10, -0.59)], "elbowL": Vector3(0.45, -1.0, -0.2), "wristL": -7.0,
	"handR": ["c", Vector3(-0.32, 0.05, -0.605)], "elbowR": Vector3(-0.45, -1.0, -0.2), "wristR": -7.0, "gripL": 0.36, "gripR": 0.42}


## A flight pose alive: `k` how much it drifts, over n frames.
static func _float(mv, base: Dictionary, n: int, k: float) -> Array:
	var out := []
	var b: Dictionary = mv.full(base)
	for i in n:
		var a := TAU * i / n
		var p := b.duplicate()
		p["pelvis"] = (b["pelvis"] as Vector3) + k * Vector3(0.014 * sin(a), 0.010 * sin(2.0 * a + 0.5), 0.016 * sin(2.0 * a))
		p["proll"] = float(b["proll"]) + k * 1.8 * sin(a + 0.3)
		p["bend"] = float(b["bend"]) + k * 1.4 * sin(a - 0.2)
		p["ppitch"] = float(b["ppitch"]) + k * 1.4 * sin(2.0 * a + 0.8)
		p["lean"] = float(b["lean"]) + k * 1.4 * sin(2.0 * a - 0.3)
		p["twist"] = float(b["twist"]) + k * 2.0 * sin(a - 0.5)
		p["hpitch"] = float(b["hpitch"]) - k * 1.6 * sin(2.0 * a - 0.2)
		p["htilt"] = float(b["htilt"]) - k * 1.2 * sin(a)
		for s in [["L", 1.0], ["R", -1.0]]:
			var h: Array = b["hand" + s[0]]
			var f: Array = b["foot" + s[0]]
			var sx: float = s[1]
			p["hand" + s[0]] = [h[0], (h[1] as Vector3) + k * Vector3(0.010 * sin(a - 0.9), 0.016 * sin(2.0 * a - 1.1) * sx, 0.012 * sin(2.0 * a - 0.9))]
			p["wrist" + s[0]] = float(b["wrist" + s[0]]) + k * 4.0 * sin(2.0 * a - 1.5)
			p["foot" + s[0]] = [f[0], (f[1] as Vector3) + k * Vector3(0.0, 0.022 * sin(a + 0.4) * sx, 0.010 * sin(2.0 * a + 0.6))]
			p["fpitch" + s[0]] = float(b["fpitch" + s[0]]) + k * 4.0 * sin(2.0 * a + 0.4 + sx)
		out.append(p)
	return out


static func hover(mv) -> Array:
	return _float(mv, HOVER, 96, 1.0)


## Climbing: drawn out long, the legs together, the arms down close by the hips, looking up where it goes.
static func rise(mv) -> Array:
	return _float(mv, mv.P(HOVER, {"lean": -1.0, "hpitch": -11.0,
			"footL": ["p", Vector3(-0.015, -0.01, -0.874)], "fpitchL": 14.0, "fyawL": 4.0,
			"footR": ["p", Vector3(0.015, -0.05, -0.866)], "fpitchR": 20.0, "fyawR": 4.0,
			"handL": ["c", Vector3(0.295, -0.01, -0.635)], "wristL": -12.0, "handR": ["c", Vector3(-0.295, -0.03, -0.635)], "wristR": -12.0,
			"gripL": 0.25, "gripR": 0.25}), 60, 0.45)


## Flying forward (the walker tips the whole body into it, by the speed): the back a little arched, the head up to look
## ahead, the arms swept back along the body, the legs trailing.
static func fly(mv) -> Array:
	return _float(mv, mv.P(HOVER, {"ppitch": 5.0, "lean": -7.0, "hpitch": -20.0,
			"footL": ["p", Vector3(-0.01, -0.06, -0.868)], "fpitchL": 16.0, "fyawL": 4.0,
			"footR": ["p", Vector3(0.01, -0.14, -0.85)], "fpitchR": 26.0, "fyawR": 4.0,
			"handL": ["c", Vector3(0.305, -0.15, -0.60)], "elbowL": Vector3(0.7, -1.0, 0.0), "wristL": -10.0,
			"handR": ["c", Vector3(-0.305, -0.17, -0.595)], "elbowR": Vector3(-0.7, -1.0, 0.0), "wristR": -10.0,
			"gripL": 0.28, "gripR": 0.3}), 72, 0.7)


# ------------------------------------------------------------------ in the water (its surface at mv.SWIM_LINE)

## The front crawl's left arm (the right: half a stroke later), the chest's space - ahead of the head is up, the deep is
## forward: [when, [hand (left, forward, up), elbow's side, wrist, grip]]. In ahead of the shoulder, stretched, the
## forearm tipped down with the elbow high, drawn under the chest, pushed past the hip; out elbow first, the hand
## hanging from it, and in again.
const CRAWL_ARM := [
	[0.00, [0.18, 0.05, 0.40, 1.0, -0.7, 0.1, 6.0, 0.10]],
	[0.12, [0.20, 0.12, 0.44, 1.0, -0.8, 0.1, 2.0, 0.08]],
	[0.25, [0.38, 0.33, 0.22, 1.0, -0.8, 0.4, 8.0, 0.14]],
	[0.37, [0.34, 0.42, -0.10, 1.0, -0.6, 0.2, 6.0, 0.16]],
	[0.48, [0.26, 0.30, -0.42, 0.9, -0.9, 0.0, 0.0, 0.14]],
	[0.57, [0.28, 0.05, -0.60, 0.8, -1.0, 0.0, -4.0, 0.18]],
	[0.69, [0.39, -0.14, -0.38, 0.5, -1.0, 0.1, -8.0, 0.30]],
	[0.82, [0.40, -0.15, 0.02, 0.5, -1.0, 0.2, -4.0, 0.28]],
	[0.92, [0.27, -0.05, 0.29, 0.7, -1.0, 0.2, 2.0, 0.16]],
]
## The breaststroke, half a body (the other side: mirrored): [when, [hand (left, forward, up), elbow's side, wrist,
## foot from the hip (left, forward, up), its pitch, its turn out, the knee's way out; and the body: the rise, its pitch,
## the chest's lean, the head's pitch]]: a glide; the hands sweep out and in, lifting the chest; the heels drawn up;
## the arms shot forward as the legs whip round and together.
const BREAST := [
	[0.00, [0.09, 0.05, 0.44, 1.0, -0.4, 0.2, 2.0, -0.03, 0.00, -0.872, 84.0, 3.0, 0.1, 0.00, 85.0, -5.0, -40.0]],
	[0.14, [0.13, 0.06, 0.43, 1.0, -0.5, 0.2, 2.0, -0.03, -0.01, -0.872, 84.0, 3.0, 0.1, 0.00, 84.0, -6.0, -40.0]],
	[0.29, [0.40, 0.18, 0.23, 1.0, -0.7, 0.3, 8.0, -0.02, -0.02, -0.868, 82.0, 4.0, 0.1, 0.01, 79.0, -12.0, -38.0]],
	[0.41, [0.27, 0.37, 0.00, 1.0, -0.5, 0.0, 14.0, 0.02, -0.05, -0.80, 70.0, 12.0, 0.35, 0.05, 72.0, -20.0, -33.0]],
	[0.51, [0.10, 0.30, 0.02, 0.8, 0.2, -0.7, 12.0, 0.07, -0.13, -0.60, 34.0, 34.0, 0.7, 0.07, 70.0, -21.0, -31.0]],
	[0.60, [0.08, 0.17, 0.22, 0.7, 0.1, -0.7, 6.0, 0.10, -0.15, -0.47, 8.0, 54.0, 0.95, 0.05, 74.0, -15.0, -34.0]],
	[0.70, [0.08, 0.08, 0.40, 1.0, -0.2, -0.1, 2.0, 0.25, -0.07, -0.66, 26.0, 50.0, 0.8, 0.02, 80.0, -8.0, -38.0]],
	[0.81, [0.08, 0.05, 0.44, 1.0, -0.4, 0.2, 2.0, 0.07, 0.00, -0.855, 66.0, 16.0, 0.3, 0.00, 85.0, -4.0, -41.0]],
	[0.90, [0.08, 0.05, 0.445, 1.0, -0.4, 0.2, 2.0, -0.02, 0.01, -0.872, 82.0, 5.0, 0.1, 0.00, 86.0, -4.0, -41.0]],
]


static func _limbs(p: Dictionary, s: String, sx: float, v: Array) -> void:
	p["hand" + s] = ["c", Vector3(v[0] * sx, v[1], v[2])]
	p["elbow" + s] = Vector3(v[3] * sx, v[4], v[5])
	p["wrist" + s] = v[6]


## A pointed foot beating from the hip at phase `k` (its way down at 0): the knee leads the beat, the ankle trails it.
static func _beat(p: Dictionary, s: String, sx: float, k: float, amp: float) -> void:
	var bend := maxf(0.0, cos(k + PI * 0.5 - 0.7))
	p["foot" + s] = ["p", Vector3(-0.035 * sx, amp * sin(k) - 0.015 - 0.02 * bend, -0.872 + (0.045 + amp * 0.35) * bend)]
	p["knee" + s] = Vector3(0.08 * sx, 1.0, 0.0)
	p["fpitch" + s] = 80.0 + 11.0 * cos(k)
	p["fyaw" + s] = -4.0


## The front crawl: long and level, rolling from side to side over the arm that reaches, the hips after the shoulders; six
## beats of the legs a stroke; the head steady, looking ahead, turned a little to the side as the right arm comes over.
static func front_crawl(mv) -> Array:
	var n := 38
	var out := []
	for i in n:
		var u := i / float(n)
		var a := TAU * (u - 0.20)      # (0: the left arm at its longest, that side down)
		var p := {"pelvis": Vector3(0.012 * sin(a), -0.12, 0.17 + 0.010 * cos(2.0 * a)), "ppitch": 85.0, "lean": -7.0,
			"pspin": -20.0 * cos(a - 0.35), "twist": -17.0 * cos(a), "bend": -4.0 * sin(a), "proll": 2.0 * sin(a),
			"hpitch": -44.0, "hyaw": -20.0 * pow(maxf(0.0, cos(a)), 2.0), "htilt": 6.0 * cos(a)}
		for sd in [["L", 1.0, 0.0], ["R", -1.0, 0.5]]:
			var v: Array = mv._loop_path(CRAWL_ARM, u + float(sd[2]))
			_limbs(p, sd[0], sd[1], v)
			p["grip" + sd[0]] = v[7]
			_beat(p, sd[0], sd[1], TAU * (3.0 * u + float(sd[2])), 0.095)
		out.append(mv.full(p))
	return out


## The breaststroke: at the surface the chest rising to each pull; under it (`under`) flatter, the head down in line.
static func breast(mv, n: int, under: bool) -> Array:
	var out := []
	for i in n:
		var v: Array = mv._loop_path(BREAST, i / float(n))
		var k := 0.55 if under else 1.0
		var p := {"pelvis": Vector3(0.0, -0.12, (0.0 if under else 0.13) + float(v[13]) * k), "ppitch": lerpf(88.0, v[14], k),
			"lean": lerpf(-3.0, v[15], k), "hpitch": float(v[16]) * (0.75 if under else 1.0), "gripL": 0.08, "gripR": 0.08}
		for sd in [["L", 1.0], ["R", -1.0]]:
			var s: String = sd[0]
			var sx: float = sd[1]
			_limbs(p, s, sx, v)
			p["foot" + s] = ["p", Vector3(v[7] * sx, v[8], v[9])]
			p["fpitch" + s] = v[10]
			p["fyaw" + s] = v[11]
			p["knee" + s] = Vector3(v[12] * sx, 1.0, 0.0)
		out.append(mv.full(p))
	return out


## Fast under water: the arms locked out ahead, a wave run down the body from the chest through the hips to the feet.
static func dolphin(mv) -> Array:
	var n := 24
	var out := []
	for i in n:
		var a := TAU * i / n
		var k := a - 2.3               # (the feet: last)
		var bend := maxf(0.0, cos(k + PI * 0.5 - 0.7))
		var p := {"pelvis": Vector3(0.0, -0.12, 0.060 * sin(a - 1.2)), "ppitch": 89.0 + 12.0 * sin(a - 0.6), "lean": -2.0 + 9.0 * sin(a + 0.9) - 12.0 * sin(a - 0.6),
			"hpitch": -26.0 + 5.0 * sin(a), "gripL": 0.05, "gripR": 0.05}
		for sd in [["L", 1.0], ["R", -1.0]]:
			var s: String = sd[0]
			var sx: float = sd[1]
			p["hand" + s] = ["c", Vector3(0.055 * sx, 0.03 + 0.045 * sin(a + 0.5), 0.44)]
			p["elbow" + s] = Vector3(1.0 * sx, -0.4, 0.2)
			p["foot" + s] = ["p", Vector3(-0.045 * sx, 0.13 * sin(k) + 0.01 - 0.02 * bend, -0.868 + 0.065 * bend)]
			p["knee" + s] = Vector3(0.06 * sx, 1.0, 0.0)
			p["fpitch" + s] = 80.0 + 13.0 * cos(k)
			p["fyaw" + s] = -4.0
		out.append(mv.full(p))
	return out


## Afloat on the spot (played at a quarter speed: 9.6 s): the hands sculling flat before it, the legs circling in turn,
## the body rising a little to each, looking about.
static func tread(mv) -> Array:
	var n := 72
	var out := []
	for i in n:
		var a := TAU * i / n
		var b := 6.0 * a               # (a scull, a leg's circle: 1.6 s)
		var p := {"pelvis": Vector3(0.012 * sin(b), -0.03, -0.235 + 0.010 * sin(2.0 * b + 0.6) + 0.012 * sin(2.0 * a)), "ppitch": 9.0 + 1.5 * sin(b), "lean": 5.0,
			"pyaw": 3.0 * sin(b), "twist": -4.0 * sin(b - 0.3), "proll": 2.0 * sin(b), "bend": -2.0 * sin(b),
			"hpitch": -13.0, "hyaw": 9.0 * sin(a + 0.5) + 3.0 * sin(3.0 * a), "gripL": 0.10, "gripR": 0.10}
		for sd in [["L", 1.0, 0.0], ["R", -1.0, PI]]:
			var s: String = sd[0]
			var sx: float = sd[1]
			var c: float = b + float(sd[2]) * 0.25
			p["hand" + s] = ["c", Vector3((0.36 + 0.13 * sin(c)) * sx, 0.29 - 0.05 * sin(c) + 0.02 * cos(2.0 * c), -0.28 + 0.025 * sin(2.0 * c))]
			p["elbow" + s] = Vector3(1.0 * sx, -0.7, -0.5)
			p["wrist" + s] = 10.0 * cos(c)
			var g: float = b + float(sd[2])
			p["foot" + s] = ["p", Vector3((0.10 + 0.11 * sin(g)) * sx, 0.10 + 0.13 * cos(g), -0.68 - 0.09 * sin(g + 0.5))]
			p["knee" + s] = Vector3(0.45 * sx, 1.0, 0.1)
			p["fpitch" + s] = 34.0 + 18.0 * sin(g + 0.4)
			p["fyaw" + s] = 22.0
		out.append(mv.full(p))
	return out


## Still under water (a quarter speed: 8 s): hung there leaning forward, the arms open and drifting, the legs trailing.
static func hang(mv) -> Array:
	var n := 60
	var out := []
	for i in n:
		var a := TAU * i / n
		var b := 4.0 * a
		var p := {"pelvis": Vector3(0.0, -0.10, 0.012 * sin(b)), "ppitch": 38.0 + 3.0 * sin(2.0 * a), "lean": 8.0 + 1.5 * sin(b - 0.5),
			"proll": 2.5 * sin(a), "twist": 4.0 * sin(2.0 * a + 0.4), "hpitch": -32.0, "hyaw": 10.0 * sin(a + 0.8), "gripL": 0.16, "gripR": 0.16}
		for sd in [["L", 1.0, 0.0], ["R", -1.0, PI]]:
			var s: String = sd[0]
			var sx: float = sd[1]
			var c: float = b + float(sd[2]) * 0.3
			p["hand" + s] = ["c", Vector3((0.41 + 0.07 * sin(c)) * sx, 0.23 - 0.03 * sin(c), -0.27 + 0.03 * cos(c))]
			p["elbow" + s] = Vector3(1.0 * sx, -0.7, -0.4)
			p["wrist" + s] = 9.0 * cos(c)
			var g: float = b + float(sd[2])
			p["foot" + s] = ["p", Vector3(0.03 * sx, -0.09 + 0.09 * sin(g), -0.80 + 0.03 * maxf(0.0, cos(g + 0.9)))]
			p["knee" + s] = Vector3(0.16 * sx, 1.0, 0.0)
			p["fpitch" + s] = 64.0 + 9.0 * cos(g)
			p["fyaw" + s] = 5.0
		out.append(mv.full(p))
	return out


# ------------------------------------------------------------------ on a wall (its face WALL ahead; climb_crawl.gd lays the body along any surface)

const WALL := 0.38         # m, the face ahead of the root (climb_crawl.gd HOLD)
const HAND_OFF := 0.045    # m, a wrist off the face with the palm flat on it
const HAND_TOP := 1.93     # m up, a wrist where it catches hold
const FOOT_TOP := 0.68     # ... an ankle where it's set (over its height standing)


## A limb's stride up the face at phase `ph`: holding for `duty` of it - carried down past the body at the wall's own
## pace - then off it and up to the next hold, leaving and arriving at that pace. [how far down from its top, 0..1 off the wall]
static func _reach(ph: float, duty: float, stride: float) -> Vector2:
	var way := stride * duty
	if ph < duty:
		return Vector2(way * ph / duty, 0.0)
	var t := (ph - duty) / (1.0 - duty)
	var v := stride * (1.0 - duty) * 0.55
	var t2 := t * t
	var t3 := t2 * t
	return Vector2((2.0 * t3 - 3.0 * t2 + 1.0) * way + (t3 - 2.0 * t2 + t) * v + (t3 - t2) * v, pow(sin(PI * t), 1.4))


static func _on_wall(p: Dictionary, s: String, sx: float, hand: Vector3, foot: Vector3, off_h: float, off_f: float) -> void:
	p["hand" + s] = ["w", Vector3(hand.x * sx, WALL - HAND_OFF - off_h * 0.10, hand.z)]
	p["elbow" + s] = Vector3(1.0 * sx, -0.35, -0.75)
	p["wrist" + s] = 0.0
	p["grip" + s] = lerpf(0.34, 0.12, off_h)
	# (the ball of the foot on the face, the heel off it - more, the longer the leg)
	var low := clampf((FOOT_TOP - foot.z) / 0.65, 0.0, 1.0)
	var pitch := lerpf(-74.0, -48.0, low) + 24.0 * off_f
	var toes := deg_to_rad(pitch)
	p["foot" + s] = ["w", Vector3(foot.x * sx, WALL - 0.03 - 0.22 * cos(toes) - off_f * 0.06, foot.z)]
	p["fpitch" + s] = pitch
	p["fyaw" + s] = 16.0
	p["knee" + s] = Vector3(1.0 * sx, 0.22, 0.25)


## Up a face at `pace` m/s: low against it, a hand and the other side's foot moving together, the spine bending over to
## the arm that reaches and the hip to the knee drawn up. `k`: how much the body works.
static func scale_wall(mv, pace: float, n: int, hold_h: float, hold_f: float, k: float) -> Array:
	var stride := pace * n / 30.0
	var out := []
	for i in n:
		var u := i / float(n)
		var a := TAU * (u - 0.04)      # (0: the left hand catching, the right knee up)
		var p := {"pelvis": Vector3(-0.030 * k * cos(a), 0.05, -0.03 + 0.012 * k * cos(2.0 * a)), "ppitch": 3.0, "lean": 5.0,
			"proll": -8.0 * k * cos(a), "bend": -9.0 * k * cos(a), "pyaw": -5.0 * k * cos(a), "twist": 9.0 * k * cos(a),
			"hpitch": -30.0, "hyaw": 4.0 * sin(a), "htilt": 5.0 * k * cos(a)}
		for sd in [["L", 1.0, 0.0], ["R", -1.0, 0.5]]:
			var h := _reach(fposmod(u + float(sd[2]), 1.0), hold_h, stride)
			var f := _reach(fposmod(u + float(sd[2]) + 0.47, 1.0), hold_f, stride)
			_on_wall(p, sd[0], sd[1], Vector3(0.27, 0, HAND_TOP - h.x), Vector3(0.27 - 0.09 * f.x / 0.65, 0, FOOT_TOP - f.x), h.y, f.y)
		out.append(mv.full(p))
	return out


## Holding on (played at a quarter speed: 8 s): one hand high, one knee drawn up, breathing against the wall, looking about.
static func hold_wall(mv) -> Array:
	var n := 60
	var out := []
	for i in n:
		var a := TAU * i / n
		var br := sin(3.0 * a)
		var w := sin(a)
		var p := {"pelvis": Vector3(-0.03 + 0.012 * w, 0.045 - 0.008 * br, -0.05 + 0.006 * br), "ppitch": 3.0, "lean": 5.0 - 1.2 * br,
			"proll": -6.0 + 1.5 * w, "bend": -6.0 + 1.5 * w, "pyaw": -3.0, "twist": 5.0 + 1.5 * w,
			"hpitch": -20.0 + 6.0 * sin(2.0 * a + 0.6), "hyaw": 24.0 * sin(a + 0.9) + 5.0 * sin(3.0 * a), "htilt": 3.0}
		_on_wall(p, "L", 1.0, Vector3(0.27, 0, 1.80), Vector3(0.20, 0, 0.14), 0.0, 0.0)
		_on_wall(p, "R", -1.0, Vector3(0.29, 0, 1.47), Vector3(0.26, 0, 0.50), 0.0, 0.0)
		out.append(mv.full(p))
	return out
