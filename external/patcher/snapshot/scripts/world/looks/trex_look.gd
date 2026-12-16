extends RefCounted
## A tyrannosaur as ECurve objects (the look contract: `build(seed, params) -> {"model": ECM, "size"}`), sculpted by hand
## to the user's specification (external/refs/trex/brief.md) and the proportions of their reference sheet: 12.2 m long,
## 4.9 m to the neck's crest, the head a sixth of its length, a deep torso over two massive legs, tiny arms, the tail as
## long as the head and torso together. Few, large, continuous forms - never a part per wrinkle.
## - body: ONE skin from the neck (inside the skull) to the tail's tip (BODY: top, belly, half width at each station),
##   the neck's folds rippled into it; rows of scutes down the neck, back and tail (a chain of beads each, half sunk in
##   the skin); skin rolls round the neck, the shoulder, the belly, the thigh and the tail's root.
## - head: the skull (a deep, broad snout squared off in front) over the lower jaw, the mouth a little open: teeth of
##   uneven sizes on both, the mouth's inside and the tongue behind them; lumpy brow ridges over small deep-set golden
##   eyes, nostrils.
## - legs: a skin each along its bones - thigh, shin, metatarsus (the joints JOINTS: the reference's stride, the near leg
##   back) -, three long toes with their claws and the small inner toe; arms: a skin, two clawed fingers.
## Colour is the materials' (creature.trex_*: ec_materials._trex): olive and bronze, dark over the back, sandy below,
## dark stripes down the flanks and across the tail, pebbled scales. It faces -Z; s below = metres back from the snout's
## tip (z = s - Z0).
## No class_name: loaded by path. Static and plain data (built on workers).

const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")

const LAYERS := [["body", "Body and tail"], ["part:head", "Head and jaw"], ["part:leg_r", "Right leg"],
	["part:leg_l", "Left leg"], ["part:arm_r", "Right arm"], ["part:arm_l", "Left arm"]]
const SIZE := Vector3(2.6, 4.95, 12.2)
const Z0 := 5.3               # s of the model's origin (under the hips; z = s - Z0; the ground y = 0)

const M_HIDE := "creature.trex_hide"
const M_FACE := "creature.trex_face"
const M_SCUTE := "creature.trex_scute"
const M_BROW := "creature.trex_brow"
const M_CLAW := "creature.trex_claw"
const M_TOOTH := "creature.trex_tooth"
const M_EYE := "creature.trex_eye"
const M_PUPIL := "creature.trex_pupil"
const M_MOUTH := "creature.trex_mouth"
const M_HOLE := "creature.trex_hole"

# the body: [s, top, belly, half width, widest at (0 belly .. 1 top), ridge, the top's narrowing] - the reference's side
# and top outlines; from the front a pear: narrow over the back, broadest low on the flanks
const BODY := [
	[1.50, 4.68, 3.52, 0.34, 0.50, 0.0, 0.10], [1.75, 4.80, 3.40, 0.46, 0.48, 0.0, 0.15], [2.00, 4.84, 3.18, 0.56, 0.46, 0.02, 0.20],
	[2.30, 4.69, 3.02, 0.62, 0.45, 0.02, 0.22], [2.68, 4.39, 2.80, 0.67, 0.42, 0.02, 0.26], [3.05, 4.22, 2.52, 0.76, 0.40, 0.02, 0.30],
	[3.50, 4.27, 2.38, 0.90, 0.38, 0.03, 0.34], [4.00, 4.31, 2.20, 0.98, 0.36, 0.03, 0.36], [4.50, 4.31, 2.08, 1.00, 0.36, 0.03, 0.36],
	[5.00, 4.27, 2.08, 0.98, 0.38, 0.03, 0.36], [5.50, 4.19, 2.14, 0.92, 0.40, 0.03, 0.34], [6.00, 4.09, 2.23, 0.84, 0.45, 0.03, 0.32],
	[6.50, 3.99, 2.42, 0.74, 0.50, 0.03, 0.30], [7.00, 3.89, 2.57, 0.64, 0.52, 0.03, 0.28], [8.00, 3.72, 2.72, 0.50, 0.52, 0.02, 0.25],
	[9.00, 3.67, 2.94, 0.36, 0.50, 0.02, 0.20], [10.00, 3.67, 3.23, 0.23, 0.50, 0.01, 0.15], [11.00, 3.63, 3.38, 0.12, 0.50, 0.01, 0.10],
	[11.60, 3.50, 3.36, 0.07, 0.50, 0.0, 0.05], [12.00, 3.33, 3.25, 0.035, 0.50, 0.0, 0.0], [12.16, 3.25, 3.21, 0.012, 0.50, 0.0, 0.0]]
const BODY_N := 16
const BODY_E := 0.90          # the sections' squareness (1 an ellipse, less: boxier)
# the neck's compression folds: stations rippled out (+) and in (-) between the skull and the shoulders
const NECK_FOLDS := [[2.10, 1.0], [2.20, -1.0], [2.42, 0.9], [2.53, -0.9], [2.80, 0.6], [2.90, -0.6]]
const NECK_FOLD := 0.02

# the skull: [s, top, underside (the upper lip), half width, widest at, the top's narrowing] - a box: broadest at the
# lips, its sides standing up to the brows, narrow over the snout and widening fast through the eyes (they look
# forward); its back end tapers away inside the neck
const SKULL := [
	[-0.02, 3.99, 3.83, 0.10, 0.30, 0.10], [0.03, 4.08, 3.76, 0.20, 0.25, 0.18], [0.12, 4.19, 3.72, 0.28, 0.20, 0.26],
	[0.28, 4.29, 3.71, 0.32, 0.16, 0.36], [0.50, 4.39, 3.71, 0.36, 0.14, 0.50], [0.75, 4.54, 3.72, 0.44, 0.13, 0.58],
	[1.00, 4.61, 3.74, 0.50, 0.13, 0.40], [1.25, 4.70, 3.78, 0.55, 0.14, 0.22], [1.50, 4.78, 3.84, 0.58, 0.20, 0.20],
	[1.75, 4.83, 3.84, 0.57, 0.40, 0.18], [2.00, 4.80, 3.80, 0.52, 0.50, 0.10], [2.22, 4.72, 3.86, 0.44, 0.50, 0.0],
	[2.42, 4.55, 3.98, 0.30, 0.50, 0.0]]
# the lower jaw: narrower than the skull all along (its lips inside the skull's teeth), the mouth a little open; deep
# behind (the jaw's muscle); its back end, like the skull's, running into the neck
const JAW := [
	[0.05, 3.695, 3.56, 0.10, 0.60, 0.0], [0.13, 3.70, 3.49, 0.19, 0.65, 0.0], [0.30, 3.70, 3.45, 0.26, 0.72, 0.0],
	[0.55, 3.70, 3.44, 0.30, 0.75, 0.0], [0.80, 3.71, 3.44, 0.38, 0.75, 0.0], [1.00, 3.73, 3.44, 0.44, 0.75, 0.0],
	[1.25, 3.77, 3.42, 0.49, 0.72, 0.0], [1.50, 3.83, 3.38, 0.53, 0.66, 0.0], [1.75, 3.84, 3.34, 0.55, 0.55, 0.0],
	[2.00, 3.80, 3.34, 0.50, 0.50, 0.0], [2.22, 3.76, 3.38, 0.40, 0.50, 0.0], [2.42, 3.72, 3.46, 0.24, 0.50, 0.0]]
const HEAD_N := 12
const HEAD_E := 0.62          # the skull's squareness: its sides stand down to the lips
const JAW_E := 0.80
const MOUTH_TO := 1.42        # the mouth's inside: the skull's underside and the jaw's top in front of this s
# the teeth: [s, length] along each side - uneven, as teeth are shed and grown again; FRONT across the snout's end [x, s, length]
const TEETH_UP := [[0.11, 0.085], [0.20, 0.125], [0.31, 0.10], [0.42, 0.14], [0.53, 0.095], [0.64, 0.13], [0.75, 0.10], [0.86, 0.115],
	[0.96, 0.08], [1.06, 0.075], [1.16, 0.05]]
const TEETH_UP_FRONT := [[0.065, 0.015, 0.08], [0.165, 0.04, 0.095]]
const TEETH_LOW := [[0.19, 0.06], [0.30, 0.085], [0.42, 0.065], [0.54, 0.09], [0.66, 0.07], [0.79, 0.08], [0.91, 0.06], [1.03, 0.055]]
const TEETH_LOW_FRONT := [[0.07, 0.09, 0.06]]

# the legs. JOINTS: each leg's hip, knee, ankle and the toes' joint as [s, y] (the thigh 1.23 m, the shin 1.22 m, the
# metatarsus 1.02 m on both: the same leg in two places of its stride); LEG_X their x.
const JOINTS := {
	"l": [Vector2(5.45, 3.35), Vector2(5.199, 2.150), Vector2(6.04, 1.27), Vector2(5.97, 0.25)],
	"r": [Vector2(5.45, 3.35), Vector2(4.639, 2.430), Vector2(5.00, 1.27), Vector2(4.93, 0.25)]}
const LEG_X := [0.76, 0.75, 0.72, 0.72]
# the leg's skin: [bone (0 thigh, 1 shin, 2 metatarsus), how far along it, before (+) or behind (-) it, x, half width
# across, half width fore and aft] - a great drumstick of a thigh, the calf behind the knee, a thick column to the foot
const LEG := [
	[0, -0.55, 0.06, 0.54, 0.12, 0.22], [0, -0.30, 0.04, 0.64, 0.27, 0.46], [0, 0.00, -0.01, 0.74, 0.36, 0.66],
	[0, 0.28, -0.04, 0.77, 0.375, 0.69], [0, 0.57, -0.07, 0.79, 0.375, 0.64], [0, 0.83, -0.10, 0.80, 0.365, 0.58],
	[1, 0.20, -0.13, 0.80, 0.34, 0.47], [1, 0.50, -0.09, 0.77, 0.28, 0.30], [1, 0.76, -0.06, 0.74, 0.235, 0.215],
	[1, 0.94, -0.07, 0.725, 0.225, 0.25], [2, 0.08, -0.07, 0.72, 0.225, 0.26], [2, 0.22, -0.03, 0.72, 0.215, 0.225],
	[2, 0.40, -0.02, 0.72, 0.215, 0.21], [2, 0.60, -0.02, 0.72, 0.22, 0.21], [2, 0.78, -0.02, 0.72, 0.235, 0.225],
	[2, 0.92, -0.01, 0.72, 0.28, 0.26], [2, 1.05, 0.0, 0.72, 0.30, 0.27], [2, 1.17, 0.02, 0.72, 0.28, 0.24]]
const LEG_N := 12
# the toes: [degrees from straight ahead (+ outward), size]; each [along, centre height, half width, half height]
const TOES := [[-34.0, 0.92], [1.0, 1.04], [37.0, 0.90]]
const TOE := [[-0.14, 0.17, 0.115, 0.13], [0.08, 0.155, 0.145, 0.15], [0.25, 0.125, 0.12, 0.115], [0.38, 0.125, 0.138, 0.125],
	[0.50, 0.115, 0.115, 0.105], [0.60, 0.105, 0.095, 0.09]]
const CLAW := [[0.52, 0.12, 0.07, 0.085], [0.64, 0.13, 0.066, 0.085], [0.76, 0.10, 0.048, 0.062], [0.85, 0.05, 0.026, 0.034], [0.89, 0.022, 0.01, 0.012]]

# the arms: [s, y, x, half width across, half width fore and aft] from inside the shoulder to the palm; the fingers below
const ARM := [[2.90, 3.08, 0.50, 0.12, 0.17], [2.98, 2.95, 0.62, 0.135, 0.175], [3.09, 2.82, 0.72, 0.115, 0.14],
	[3.14, 2.70, 0.75, 0.10, 0.12], [3.05, 2.58, 0.71, 0.088, 0.105], [2.94, 2.48, 0.65, 0.075, 0.088],
	[2.86, 2.40, 0.60, 0.066, 0.078], [2.83, 2.32, 0.57, 0.06, 0.08]]

# the scutes' rows: [first s, last s, a bead every (m), degrees round the body (90 the spine), [[s, radius]...]]
const SCUTES := [
	[2.00, 11.30, 0.30, 90.0, [[2.0, 0.092], [2.6, 0.085], [3.2, 0.075], [6.0, 0.07], [8.0, 0.052], [10.0, 0.032], [11.3, 0.016]]],
	[2.05, 7.75, 0.30, 67.0, [[2.05, 0.075], [2.7, 0.066], [3.4, 0.056], [6.0, 0.048], [7.75, 0.026]]],
	[2.12, 3.20, 0.27, 44.0, [[2.12, 0.06], [2.7, 0.052], [3.2, 0.03]]]]
# the crown: the same scutes on the skull's top, behind the brows - [x, first s, last s, radius]
const CROWN := [[0.0, 1.30, 1.96, 0.085], [0.22, 1.42, 1.98, 0.07], [0.40, 1.60, 2.00, 0.055]]

# the skin rolls on the body: [[s, angle round the section (0 the flank's widest, 90 the back, -90 the belly)]...], radius
const FOLDS := [
	[[[2.02, 34.0], [2.10, 8.0], [2.10, -22.0], [2.03, -52.0], [1.92, -74.0]], 0.085],        # round the neck
	[[[2.34, 34.0], [2.44, 6.0], [2.45, -26.0], [2.38, -56.0], [2.26, -78.0]], 0.095],
	[[[2.70, 32.0], [2.80, 6.0], [2.80, -24.0], [2.72, -52.0]], 0.09],
	[[[1.50, -58.0], [1.85, -66.0], [2.25, -66.0], [2.65, -60.0]], 0.07],                    # the throat's
	[[[3.44, 30.0], [3.52, 4.0], [3.52, -24.0], [3.45, -50.0]], 0.10],                       # behind the shoulder
	[[[3.25, -40.0], [3.70, -46.0], [4.15, -46.0], [4.55, -40.0]], 0.10],                    # along the belly
	[[[3.40, -60.0], [3.90, -66.0], [4.35, -64.0], [4.72, -56.0]], 0.09],
	[[[4.60, 46.0], [4.54, 16.0], [4.52, -16.0], [4.57, -44.0]], 0.11],                      # in front of the thigh
	[[[6.34, 40.0], [6.40, 10.0], [6.40, -22.0], [6.33, -52.0]], 0.10],                      # the tail's root
	[[[6.76, 36.0], [6.81, 6.0], [6.80, -26.0]], 0.08],
	[[[6.40, -60.0], [7.20, -64.0], [8.00, -62.0], [8.80, -58.0]], 0.05]]                    # under the tail

## params: none yet (one individual).
static func build(_seed: int, _params := {}) -> Dictionary:
	var M := K.start("trex", LAYERS)
	_body()
	_scutes()
	_folds()
	K.begin_layer(M, "part:head", "", {"part": "head"})
	_head()
	_teeth()
	_face()
	_eyes()
	K.end_layer(M)
	for leg: Array in [["r", 1.0], ["l", -1.0]]:
		K.begin_layer(M, "part:leg_" + str(leg[0]), "", {"part": "leg_" + str(leg[0])})
		_leg(JOINTS[leg[0]], float(leg[1]))
		K.end_layer(M)
	for arm: Array in [["r", 1.0], ["l", -1.0]]:
		K.begin_layer(M, "part:arm_" + str(arm[0]), "", {"part": "arm_" + str(arm[0])})
		_arm(float(arm[1]))
		K.end_layer(M)
	return {"model": K.finish(M), "size": SIZE}


# --- sections --------------------------------------------------------------------------------------------------

## A point in the model: s metres back from the snout's tip, y up, x across.
static func _P(s: float, y: float, x: float) -> Vector3:
	return Vector3(x, y, s - Z0)


## Column `col` of a table of keys (sorted by column `by`) at `at`: a Catmull-Rom curve through the keys.
static func _key(keys: Array, by: int, col: int, at: float) -> float:
	var n := keys.size()
	var up := float(keys[n - 1][by]) > float(keys[0][by])
	var i := 0
	while i < n - 2 and ((at > float(keys[i + 1][by])) if up else (at < float(keys[i + 1][by]))):
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var t := clampf((at - float(a[by])) / (float(b[by]) - float(a[by])), 0.0, 1.0)
	var pre: Array = keys[maxi(i - 1, 0)]
	var post: Array = keys[mini(i + 2, n - 1)]
	return cubic_interpolate(float(a[col]), float(b[col]), float(pre[col]), float(post[col]), t)


## An upright section at s: an egg between `top` and `bot`, `w` half wide, widest `mid` of the way up; `e` its
## squareness, `taper` the top's narrowing, `ridge` a crest on its top point. Point 0 on the +X side, turning up.
static func _section(s: float, top: float, bot: float, w: float, mid: float, n: int, e: float, taper := 0.0, ridge := 0.0) -> PackedVector3Array:
	var yc := lerpf(bot, top, mid)
	var r := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		var c := cos(a)
		var sn := sin(a)
		var x := w * signf(c) * pow(absf(c), e)
		if sn > 0.0:
			x *= 1.0 - taper * sn
		var y := yc + (top - yc if sn > 0.0 else yc - bot) * signf(sn) * pow(absf(sn), e)
		if ridge > 0.0 and i == n / 4:
			y += ridge
		r.append(_P(s, y, x))
	return r


## The body's section at s, swollen by `grow` (a fold's ripple).
static func _body_section(s: float, grow := 0.0) -> PackedVector3Array:
	var top := _key(BODY, 0, 1, s)
	var bot := _key(BODY, 0, 2, s)
	var w := _key(BODY, 0, 3, s)
	var mid := _key(BODY, 0, 4, s)
	var yc := lerpf(bot, top, mid)
	return _section(s, yc + (top - yc) * (1.0 + grow), yc - (yc - bot) * (1.0 + grow), w * (1.0 + grow), mid, BODY_N, BODY_E,
		_key(BODY, 0, 6, s), _key(BODY, 0, 5, s))


## The point on the body's skin at s, `deg` round the section (0 the +X flank, 90 the back), pushed `out` off it; x
## mirrored by `side`.
static func _on_body(s: float, deg: float, out: float, side: float) -> Vector3:
	var top := _key(BODY, 0, 1, s)
	var bot := _key(BODY, 0, 2, s)
	var w := _key(BODY, 0, 3, s)
	var yc := lerpf(bot, top, _key(BODY, 0, 4, s))
	var a := deg_to_rad(deg)
	var c := cos(a)
	var sn := sin(a)
	var x := w * signf(c) * pow(absf(c), BODY_E) * (1.0 - _key(BODY, 0, 6, s) * maxf(sn, 0.0))
	var y := (top - yc if sn > 0.0 else yc - bot) * signf(sn) * pow(absf(sn), BODY_E)
	var nrm := Vector2(x / maxf(w * w, 1e-6), y / maxf((top - yc if sn > 0.0 else yc - bot) ** 2, 1e-6)).normalized()
	return _P(s, yc + y + nrm.y * out, (x + nrm.x * out) * side)


## A skin through `secs` whose rings are curves too (the loft's rails already are): no facets round a limb. Its points
## are the sections' in order (section i, point j = i * n + j).
static func _skin(id: String, secs: Array, mats: PackedStringArray, level := 2, caps := "quad") -> Dictionary:
	var o := K.loft(id, secs, {"caps": caps, "mats": mats, "level": level, "cap_sharp": false})
	var n := (secs[0] as PackedVector3Array).size()
	var p: PackedVector3Array = o["p"]
	for i in secs.size():
		for j in n:
			var a := i * n + j
			var b := i * n + (j + 1) % n
			var hs := ECC.auto_handles(p[i * n + (j + n - 1) % n], p[a], p[b], p[i * n + (j + 2) % n])
			ECO.set_edge(o, a, b, ECO.BEZIER, hs, 0)
	return o


## A limb, a toe, a claw, a tooth, a row of beads: a skin through rings round a path - `keys` [[centre, half width
## along `across`, half width the other way]...], each ring square to the path there; nothing under `floor_y` (a foot
## flat on the ground).
static func _limb(id: String, keys: Array, across: Vector3, n: int, mat: String, level := 1, floor_y := -1e9) -> Dictionary:
	var secs := []
	var m := keys.size()
	for i in m:
		var c: Vector3 = keys[i][0]
		var t := ((keys[mini(i + 1, m - 1)][0] as Vector3) - (keys[maxi(i - 1, 0)][0] as Vector3)).normalized()
		var e1 := (across - t * across.dot(t)).normalized()
		var e2 := t.cross(e1)
		var ring := PackedVector3Array()
		for j in n:
			var a := TAU * j / n
			var p := c + e1 * cos(a) * float(keys[i][1]) + e2 * sin(a) * float(keys[i][2])
			p.y = maxf(p.y, floor_y)
			ring.append(p)
		secs.append(ring)
	return _skin(id, secs, PackedStringArray([mat]), level)


# --- the body --------------------------------------------------------------------------------------------------

static func _body() -> void:
	var at := []
	at.append([float(BODY[0][0]), 0.0])
	at.append([float(BODY[1][0]), 0.0])
	at.append([float(BODY[2][0]), 0.0])
	for f: Array in NECK_FOLDS:
		at.append([float(f[0]), float(f[1]) * NECK_FOLD])
	for i in range(5, BODY.size()):
		at.append([float(BODY[i][0]), 0.0])
	var secs := []
	for q: Array in at:
		secs.append(_body_section(float(q[0]), float(q[1])))
	var o := _skin("skin", secs, PackedStringArray([M_HIDE, M_MOUTH]))
	# (its front end, inside the head: the throat seen through the open mouth)
	K.paint_by(o, func(_c: Vector3, n: Vector3) -> int: return 1 if n.z < -0.8 else 0)


## The rows of scutes: each a chain of beads along the body, half sunk in its skin.
static func _scutes() -> void:
	for r in SCUTES.size():
		var row: Array = SCUTES[r]
		var deg := float(row[3])
		var count := int(round((float(row[1]) - float(row[0])) / float(row[2])))
		for side in ([1.0] if deg > 89.0 else [1.0, -1.0]):
			var keys := []
			# (each scute a low dome: four rings - between two of them the chain runs under the skin, so each stands alone)
			for i in count * 4 + 1:
				var s := lerpf(float(row[0]), float(row[1]), float(i) / (count * 4))
				var own := 1.0 + 0.16 * sin((i / 4) * 2.4 + r * 1.7)   # (no two alike: a scute's own size from its number)
				var full := _key(row[4], 0, 1, s)
				var rad := full * float([0.12, 0.8 * own, own, 0.8 * own][i % 4])
				keys.append([_on_body(s, deg, -full * 0.32, side), rad * 1.2, rad * 0.82])
			var across := Vector3.RIGHT if deg > 89.0 else (_on_body(3.0, deg - 8.0, 0.0, side) - _on_body(3.0, deg + 8.0, 0.0, side)).normalized()
			_limb("scutes", keys, across, 6 if r == 0 else 4, M_SCUTE)


static func _folds() -> void:
	var ring := PackedVector2Array()
	for i in 6:
		ring.append(Vector2(cos(TAU * i / 6.0), sin(TAU * i / 6.0)))
	for side in [1.0, -1.0]:
		for f: Array in FOLDS:
			var r := float(f[1])
			var keys: Array = f[0]
			var path := PackedVector3Array()
			var steps := (keys.size() - 1) * 2
			for i in steps + 1:
				var t := float(i) / steps * (keys.size() - 1)
				var k := mini(int(t), keys.size() - 2)
				var u := t - k
				var pre: Array = keys[maxi(k - 1, 0)]
				var post: Array = keys[mini(k + 2, keys.size() - 1)]
				var s := cubic_interpolate(float(keys[k][0]), float(keys[k + 1][0]), float(pre[0]), float(post[0]), u)
				var deg := cubic_interpolate(float(keys[k][1]), float(keys[k + 1][1]), float(pre[1]), float(post[1]), u)
				path.append(_on_body(s, deg, -r * 0.6, side))
			var prof := PackedVector2Array()
			for q in ring:
				prof.append(q * r)
			# (fat in the middle, running out to nothing at its ends: a roll of skin, not a pipe)
			K.sweep("fold", prof, path, {"mats": PackedStringArray([M_HIDE]), "level": 1,
				"scale_along": func(t: float) -> float: return 0.12 + 0.88 * pow(sin(PI * t), 0.7)})


# --- the head --------------------------------------------------------------------------------------------------

static func _head() -> void:
	var skull_secs := []
	for k: Array in SKULL:
		var sec := _section(float(k[0]), float(k[1]), float(k[2]), float(k[3]), float(k[4]), HEAD_N, HEAD_E, float(k[5]))
		# (the palate arched up between the lips: the mouth's roof never hangs below them)
		sec[HEAD_N * 3 / 4].y += 0.05 * smoothstep(0.0, 0.3, float(k[0])) * (1.0 - smoothstep(MOUTH_TO, MOUTH_TO + 0.4, float(k[0])))
		skull_secs.append(sec)
	var skull := _skin("skull", skull_secs, PackedStringArray([M_FACE, M_MOUTH]))
	K.paint_by(skull, func(c: Vector3, n: Vector3) -> int: return 1 if n.y < -0.9 and c.z + Z0 < MOUTH_TO else 0)
	var jaw_secs := []
	for k: Array in JAW:
		var sec := _section(float(k[0]), float(k[1]), float(k[2]), float(k[3]), float(k[4]), HEAD_N, JAW_E)
		# (the mouth's floor sunk between the lips: from the side only the lips show)
		sec[HEAD_N / 4].y -= 0.06 * smoothstep(0.0, 0.3, float(k[0])) * (1.0 - smoothstep(MOUTH_TO, MOUTH_TO + 0.4, float(k[0])))
		jaw_secs.append(sec)
	var jaw := _skin("jaw", jaw_secs, PackedStringArray([M_FACE, M_MOUTH]))
	K.paint_by(jaw, func(c: Vector3, n: Vector3) -> int: return 1 if n.y > 0.9 and c.z + Z0 < MOUTH_TO else 0)
	# the tongue: a long low mound on the jaw's floor
	var tongue := []
	for q: Array in [[0.30, 0.05, 0.02], [0.42, 0.10, 0.04], [0.70, 0.14, 0.05], [1.00, 0.17, 0.055], [1.25, 0.19, 0.05], [1.40, 0.16, 0.035]]:
		tongue.append([_P(float(q[0]), _key(JAW, 0, 1, float(q[0])) - 0.07, 0.0), float(q[1]), float(q[2])])
	_limb("jaw_tongue", tongue, Vector3.RIGHT, 8, M_MOUTH)


## A tooth: a cone from `root`, `length` long toward `to`, its point hooked back a little.
static func _tooth(id: String, root: Vector3, to: Vector3, length: float) -> void:
	var r := 0.018 + length * 0.17
	var back := Vector3(0, 0, length * 0.16)
	_limb(id, [[root - to * 0.03, r, r * 0.8], [root + to * length * 0.45 + back * 0.3, r * 0.74, r * 0.6],
		[root + to * length * 0.82 + back * 0.8, r * 0.36, r * 0.3], [root + to * length + back, r * 0.1, r * 0.1]],
		Vector3(0, 0, 1), 4, M_TOOTH)


static func _teeth() -> void:
	for side in [1.0, -1.0]:
		for q: Array in TEETH_UP:
			var s := float(q[0])
			var y := _key(SKULL, 0, 2, s) + 0.06   # (rooted inside the lip: only its lower part shows)
			_tooth("tooth", _P(s, y, (_skull_x(s, y) - 0.03) * side), Vector3(-0.05 * side, -1, 0).normalized(), float(q[1]) * 0.85)
		for q: Array in TEETH_UP_FRONT:
			_tooth("tooth", _P(float(q[1]) + 0.03, _key(SKULL, 0, 2, 0.06) + 0.03, float(q[0]) * side), Vector3(0, -1, -0.08).normalized(), float(q[2]))
		for q: Array in TEETH_LOW:
			var s := float(q[0])
			var y := _key(JAW, 0, 1, s) - 0.03
			_tooth("jaw_tooth", _P(s, y, (_jaw_x(s, y - 0.02) - 0.045) * side), Vector3(-0.03 * side, 1, 0).normalized(), float(q[1]))
		for q: Array in TEETH_LOW_FRONT:
			_tooth("jaw_tooth", _P(float(q[1]) + 0.04, _key(JAW, 0, 1, 0.1) - 0.03, float(q[0]) * side), Vector3(0, 1, -0.05).normalized(), float(q[2]))


## The skull's half width at (s, y): where its skin is, for what sits on it.
static func _skull_x(s: float, y: float) -> float:
	return _head_x(SKULL, HEAD_E, s, y)


static func _jaw_x(s: float, y: float) -> float:
	return _head_x(JAW, JAW_E, s, y)


static func _head_x(keys: Array, e: float, s: float, y: float) -> float:
	var top := _key(keys, 0, 1, s)
	var bot := _key(keys, 0, 2, s)
	var w := _key(keys, 0, 3, s)
	var yc := lerpf(bot, top, _key(keys, 0, 4, s))
	var h := top - yc if y > yc else yc - bot
	var sn := pow(clampf(absf(y - yc) / h, 0.0, 1.0), 1.0 / e)
	var x := w * pow(sqrt(1.0 - sn * sn), e)
	return x * (1.0 - _key(keys, 0, 5, s) * sn) if y > yc else x


## The skull's top skin at (s, x): its height there (the upper half of its section).
static func _skull_top(s: float, x: float) -> float:
	var top := _key(SKULL, 0, 1, s)
	var lo := lerpf(_key(SKULL, 0, 2, s), top, _key(SKULL, 0, 4, s))
	var hi := top
	for i in 14:
		var y := (lo + hi) * 0.5
		if _skull_x(s, y) > x:
			lo = y
		else:
			hi = y
	return lo


## A frame on the skull's skin at (s, y): X out along its normal, Z along the head.
static func _skull_frame(s: float, y: float, side: float) -> Transform3D:
	var ds := _P(s + 0.02, y, _skull_x(s + 0.02, y) * side) - _P(s - 0.02, y, _skull_x(s - 0.02, y) * side)
	var dy := _P(s, y + 0.02, _skull_x(s, y + 0.02) * side) - _P(s, y - 0.02, _skull_x(s, y - 0.02) * side)
	var n := ds.cross(dy).normalized()
	if n.x * side < 0.0:
		n = -n
	var zb := (ds - n * ds.dot(n)).normalized()
	return Transform3D(Basis(n, zb.cross(n), zb), _P(s, y, _skull_x(s, y) * side))


## What sits on the face: the brow ridges, the snout's rugged crest, the nostrils.
static func _face() -> void:
	for side in [1.0, -1.0]:
		# the brow ridge: a lumpy bar from the nose's bridge back and out over the eye - the scowl
		var keys := []
		var at := [[0.52, 0.13, 0.016], [0.60, 0.17, 0.03], [0.68, 0.205, 0.024], [0.76, 0.235, 0.036], [0.84, 0.26, 0.028],
			[0.92, 0.285, 0.042], [1.00, 0.305, 0.032], [1.08, 0.32, 0.046], [1.16, 0.335, 0.034], [1.24, 0.345, 0.046],
			[1.32, 0.35, 0.034], [1.40, 0.35, 0.04], [1.48, 0.34, 0.02]]
		for q: Array in at:
			var s := float(q[0])
			keys.append([_P(s, _skull_top(s, float(q[1])) + float(q[2]) * 0.35, (float(q[1]) + 0.015) * side), float(q[2]) * 1.5, float(q[2])])
		_limb("brow", keys, Vector3.RIGHT, 6, M_BROW)
		# the nostril: a dark hollow near the snout's end
		K.quad_sphere("nostril", 1.0, Transform3D(Basis.from_scale(Vector3(0.03, 0.04, 0.075)), _P(0.10, 4.05, (_skull_x(0.10, 4.05) - 0.012) * side)), 1,
			{"mats": PackedStringArray([M_HOLE]), "level": 1})
	# the crown: rows of scutes over the skull's top, running into the neck's
	for row: Array in CROWN:
		for side in ([1.0] if float(row[0]) == 0.0 else [1.0, -1.0]):
			var count := int(round((float(row[2]) - float(row[1])) / 0.22))
			var ck := []
			for i in count * 4 + 1:
				var s := lerpf(float(row[1]), float(row[2]), float(i) / (count * 4))
				var full := float(row[3])
				var rad := full * float([0.12, 0.8, 1.0, 0.8][i % 4])
				ck.append([_P(s, _skull_top(s, float(row[0])) - full * 0.3, float(row[0]) * side), rad * 1.2, rad * 0.82])
			_limb("crown", ck, Vector3.RIGHT, 6, M_SCUTE)
	# the snout's crest: a low row of rough bumps down its middle
	var keys2 := []
	for i in 9:
		var s := lerpf(0.22, 0.86, i / 8.0)
		var rad := 0.03 if i % 2 == 1 else 0.016
		keys2.append([_P(s, _key(SKULL, 0, 1, s) - rad * 0.35, 0.0), rad * 1.5, rad])
	_limb("snout_crest", keys2, Vector3.RIGHT, 6, M_BROW)


static func _eyes() -> void:
	for side in [1.0, -1.0]:
		var f := _skull_frame(1.10, 4.37, side)
		var slant := Basis(Vector3.RIGHT, deg_to_rad(-10.0 * side))
		# the eyeball, sunk in the skull: only what shows between the lids; its pupil a dark lens on it
		K.quad_sphere("eye", 0.058, Transform3D(Basis.IDENTITY, f * Vector3(-0.038, 0.0, 0.0)), 1,
			{"mats": PackedStringArray([M_EYE]), "level": 2})
		K.quad_sphere("pupil", 1.0, f * Transform3D(Basis.from_scale(Vector3(0.012, 0.03, 0.021)), Vector3(0.0125, 0.0, 0.0)), 1,
			{"mats": PackedStringArray([M_PUPIL]), "level": 2})
		# the lids: a thick ring over the eyeball's rim, heavier above
		var prof := PackedVector3Array()
		for i in 5:
			var t := deg_to_rad(-110.0 + 220.0 * i / 4.0)
			prof.append(Vector3(0.03 * cos(t), 0.064 + 0.03 * sin(t), 0.0))
		var lid := K.revolve("eyelid", prof, Vector3.RIGHT, 12, {"caps": "open", "mats": PackedStringArray([M_FACE]), "level": 2})
		K.place(lid, f * Transform3D(slant * Basis.from_scale(Vector3(1.0, 0.66, 1.3)), Vector3(-0.012, 0.008, 0.0)))
		# the socket's ring of scales the lids sit in
		var prof2 := PackedVector3Array()
		for i in 5:
			var t := deg_to_rad(-95.0 + 190.0 * i / 4.0)
			prof2.append(Vector3(0.035 * cos(t), 0.125 + 0.055 * sin(t), 0.0))
		var socket := K.revolve("socket", prof2, Vector3.RIGHT, 12, {"caps": "open", "mats": PackedStringArray([M_SCUTE]), "level": 2})
		K.place(socket, f * Transform3D(slant * Basis.from_scale(Vector3(1.0, 0.85, 1.15)), Vector3(-0.03, 0.0, 0.02)))


# --- the legs and arms -------------------------------------------------------------------------------------------

static func _leg(J: Array, side: float) -> void:
	var keys := []
	for q: Array in LEG:
		var a: Vector2 = J[int(q[0])]
		var b: Vector2 = J[int(q[0]) + 1]
		var d := (b - a).normalized()
		var c := a + (b - a) * float(q[1]) + Vector2(d.y, -d.x) * float(q[2])
		keys.append([_P(c.x, c.y, float(q[3]) * side), float(q[4]), float(q[5])])
	_limb("leg", keys, Vector3.RIGHT, LEG_N, M_HIDE, 1, 0.0)
	# the toes: three long ones spread forward, each knuckled, a great claw on its end
	var foot: Vector2 = J[3]
	var base := _P(foot.x - 0.02, 0.0, float(LEG_X[3]) * side)
	for t: Array in TOES:
		var a := deg_to_rad(float(t[0])) * side
		var dir := Vector3(sin(a), 0.0, -cos(a))
		var k := float(t[1])
		_toe("toe", base + Vector3(sin(a) * 0.08, 0, 0), dir, k, TOE, M_HIDE)
		_toe("claw", base + Vector3(sin(a) * 0.08, 0, 0), dir, k, CLAW, M_CLAW)
	# the small inner toe, high on the foot's back, its claw turned down
	var hb := _P(foot.x + 0.10, 0.50, (float(LEG_X[3]) - 0.22) * side)
	var hd := Vector3(-0.42 * side, -0.78, 0.25).normalized()
	_limb("toe_inner", [[hb - hd * 0.12, 0.085, 0.085], [hb + hd * 0.04, 0.08, 0.08], [hb + hd * 0.14, 0.062, 0.064]], Vector3(0, 0, 1), 6, M_HIDE)
	_limb("claw_inner", [[hb + hd * 0.10, 0.05, 0.055], [hb + hd * 0.18 + Vector3(0, -0.01, 0), 0.042, 0.048],
		[hb + hd * 0.24 + Vector3(0, -0.03, 0.01), 0.026, 0.03], [hb + hd * 0.28 + Vector3(0, -0.055, 0.02), 0.008, 0.009]], Vector3(0, 0, 1), 6, M_CLAW)


## A toe or its claw: rings [along, centre height, half width, half height] out along `dir` from `at`, flat on the ground.
static func _toe(id: String, at: Vector3, dir: Vector3, k: float, rows: Array, mat: String) -> void:
	var keys := []
	for q: Array in rows:
		keys.append([at + dir * float(q[0]) * k + Vector3(0, float(q[1]) * k, 0), float(q[2]) * k, float(q[3]) * k])
	_limb(id, keys, dir.cross(Vector3.UP), 8, mat, 1, 0.0)


static func _arm(side: float) -> void:
	var keys := []
	for q: Array in ARM:
		keys.append([_P(float(q[0]), float(q[1]), float(q[2]) * side), float(q[3]), float(q[4])])
	_limb("arm", keys, Vector3.RIGHT, 8, M_HIDE)
	# two fingers, a hooked black claw on each
	for fg: Array in [[-0.045, 0.0], [0.05, 0.03]]:
		var root := _P(2.835 + float(fg[0]), 2.30, 0.56 * side)
		var d := Vector3(-0.10 * side, -1.0, -0.12 + float(fg[1]) * 2.0).normalized()
		_limb("finger", [[root - d * 0.06, 0.036, 0.04], [root + d * 0.07, 0.034, 0.038], [root + d * 0.16, 0.03, 0.032]], Vector3.RIGHT, 6, M_HIDE)
		var c0 := root + d * 0.13
		_limb("finger_claw", [[c0, 0.026, 0.03], [c0 + d * 0.09 + Vector3(0, 0, -0.005), 0.024, 0.028],
			[c0 + d * 0.17 + Vector3(0, 0, 0.02), 0.016, 0.018], [c0 + d * 0.22 + Vector3(0, 0, 0.06), 0.005, 0.005]], Vector3.RIGHT, 6, M_CLAW)
