extends RefCounted
## A triceratops as ECurve objects (the look contract: `build(seed, params) -> {"model": ECM, "size"}`), sculpted by hand
## to the user's specification (external/refs/triceratops/spec.md) and the proportions of their reference sheet (8 m long,
## 4.3 m to the frill's top, a barrel 2.5 m wide): few, large, continuous forms - never a part per wrinkle.
## - body: ONE skin from the neck (inside the skull) to the tail's tip, its sections egg-shaped (BODY: top, belly, half
##   width at each station), the neck's compression folds rippled into the same surface, a low ridge down the back.
## - head: the skull (the hooked beak its front end), the lower jaw fitted under it (the mouth line between them), the
##   frill - a thick collar flaring back from the skull round the neck, ribs radiating to a scalloped
##   rim that carries the bony knobs -, two brow horns and the nose horn swept along curves, cheek horns, the eyes sunk in
##   lidded sockets, nostrils.
## - legs: a skin each from inside the shoulder / the hip to the sole, in the reference's stride (elbow, knee and ankle offsets; the joints' wrinkles
##   rippled in), four toes a foot, each with its own nail.
## - folds: the flank's, shoulder's and hip's skin rolls - long tapering welts half sunk in the body's surface.
## Colour is the materials' (creature.trike_*: ec_materials._trike): pebbled scales from 3D cell noise, rust and charcoal
## patches, a pale belly by height. It faces -Z; s below = metres back from the horn tips (z = s - Z0).
## No class_name: loaded by path. Static and plain data (built on workers).

const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")

const LAYERS := [["body", "Body and tail"], ["part:head", "Head, frill and horns"], ["part:leg_fr", "Front right leg"],
	["part:leg_fl", "Front left leg"], ["part:leg_br", "Hind right leg"], ["part:leg_bl", "Hind left leg"]]
const SIZE := Vector3(3.3, 4.35, 8.05)
const Z0 := 4.0               # s of the model's origin (z = s - Z0; the ground y = 0)

const M_HIDE := "creature.trike_hide"
const M_FACE := "creature.trike_face"
const M_RUST := "creature.trike_rust"      # the frill's orange fields
const M_DARK := "creature.trike_dark"      # the frill's dark fields
const M_HORN := "creature.trike_horn"
const M_KNOB := "creature.trike_knob"
const M_BEAK := "creature.trike_beak"
const M_NAIL := "creature.trike_nail"
const M_EYE := "creature.trike_eye"
const M_HOLE := "creature.trike_hole"

# the body: [s, top, belly, half width, widest at (0 belly .. 1 top), ridge] - the reference's side and top outlines
const BODY := [
	[1.70, 3.02, 1.86, 0.46, 0.50, 0.0], [2.05, 3.16, 1.76, 0.70, 0.50, 0.0], [2.45, 3.26, 1.70, 0.90, 0.50, 0.0],
	[2.85, 3.32, 1.52, 1.02, 0.48, 0.0], [3.25, 3.38, 1.28, 1.10, 0.46, 0.02], [3.70, 3.53, 1.14, 1.14, 0.45, 0.03],
	[4.15, 3.61, 1.08, 1.15, 0.45, 0.03], [4.60, 3.61, 1.12, 1.12, 0.47, 0.03], [5.05, 3.53, 1.24, 1.10, 0.50, 0.04],
	[5.45, 3.41, 1.40, 1.00, 0.52, 0.05], [5.82, 3.19, 1.47, 0.80, 0.52, 0.06], [6.22, 2.85, 1.33, 0.56, 0.52, 0.06],
	[6.62, 2.35, 1.13, 0.37, 0.50, 0.05], [7.03, 1.71, 0.95, 0.26, 0.50, 0.04], [7.43, 1.21, 0.81, 0.17, 0.50, 0.03],
	[7.83, 0.91, 0.73, 0.085, 0.50, 0.01], [8.02, 0.80, 0.75, 0.03, 0.50, 0.0]]
const BODY_N := 16
const BODY_E := 0.92          # the sections' squareness (1 an ellipse, less: boxier)
# the neck's compression folds: stations rippled out (+) and in (-) between the skull and the shoulders
const NECK_FOLDS := [[1.88, 1.0], [2.00, -1.0], [2.14, 0.8], [2.25, -0.7], [2.36, 0.4]]
const NECK_FOLD := 0.022

# the skull: [s, top, underside, half width, widest at, the top's narrowing] - the beak's hooked tip first
const SKULL := [
	[0.20, 2.24, 2.04, 0.04, 0.50, 0.0], [0.27, 2.36, 1.84, 0.10, 0.50, 0.10], [0.37, 2.46, 1.71, 0.14, 0.55, 0.15],
	[0.48, 2.52, 1.93, 0.19, 0.45, 0.20], [0.66, 2.62, 1.98, 0.26, 0.34, 0.25], [0.90, 2.84, 1.99, 0.36, 0.30, 0.28],
	[1.15, 3.00, 2.01, 0.47, 0.30, 0.30], [1.40, 3.07, 2.06, 0.57, 0.30, 0.30], [1.65, 3.10, 2.12, 0.62, 0.30, 0.28],
	[1.88, 3.08, 2.18, 0.57, 0.38, 0.20], [2.08, 3.02, 2.22, 0.46, 0.50, 0.10]]
# the lower jaw: tucked up under the skull's overhang (narrower, its top inside it) - the mouth line the shadow between
const JAW := [
	[0.44, 1.95, 1.84, 0.04, 0.6, 0.0], [0.52, 2.00, 1.76, 0.10, 0.65, 0.0], [0.72, 2.05, 1.73, 0.17, 0.7, 0.0],
	[0.98, 2.08, 1.73, 0.26, 0.7, 0.0], [1.25, 2.16, 1.74, 0.36, 0.68, 0.0], [1.52, 2.26, 1.76, 0.46, 0.66, 0.0],
	[1.78, 2.36, 1.79, 0.50, 0.62, 0.0], [2.02, 2.40, 1.84, 0.44, 0.58, 0.0]]
const HEAD_N := 12
const HEAD_E := 0.72         # the skull's squareness: its sides stand down to the mouth
const JAW_E := 0.85
const BEAK_TO := 0.45         # the keratin beak: the skull's and the jaw's faces in front of this s

# the frill: a collar flaring back from the skull - a cone's skin between the hub (where it leaves the skull, behind the
# brow horns) and the rim, a ring round the neck: its top over the shoulders, its sides furthest back, its lower lobes
# down beside the cheeks. From the front a broad fan; from the side its face shows.
const FRILL_HUB := [1.72, 3.00, 0.30, 0.22]     # s, y, half width, half height
const FRILL_RIM := [3.26, 1.50, 0.84, 0.98]     # y of its middle, half width, height above, height below
const FRILL_RIM_S := [2.40, 0.60]               # the rim's s at the top; this much further back at the sides
const FRILL_E := 0.85                           # the rim's squareness above its middle (1 an ellipse)
const FRILL_E_LOW := 0.45                       # ... and below: broad lobes that stay outside the neck
const FRILL_DISH := 0.10      # the face sags this far in between hub and rim (the rim a raised border)
const FRILL_ARC := 165.0      # the rim runs from -this to +this round the middle (the rest is inside the neck)
const KNOBS := 19             # the rim's bony knobs (one a scallop)
const FRILL_RINGS := [0.14, 0.52, 0.90]   # the faces' radii (of the rim's); the thickness at each, then the rim's bead
const FRILL_THICK := [0.20, 0.11, 0.19]

# the legs: [y, x, half width across, half width along] from inside the body to the sole
const LEG_F := [[2.95, 0.50, 0.20, 0.34], [2.60, 0.62, 0.38, 0.60], [2.00, 0.72, 0.40, 0.56], [1.50, 0.75, 0.37, 0.48],
	[1.25, 0.75, 0.35, 0.44], [0.90, 0.74, 0.31, 0.35], [0.60, 0.74, 0.30, 0.32], [0.30, 0.76, 0.34, 0.38], [0.0, 0.78, 0.40, 0.44]]
const LEG_B := [[3.10, 0.50, 0.22, 0.44], [2.75, 0.64, 0.44, 0.86], [2.10, 0.74, 0.45, 0.76], [1.50, 0.78, 0.39, 0.56],
	[1.10, 0.77, 0.33, 0.42], [0.70, 0.76, 0.30, 0.34], [0.35, 0.77, 0.33, 0.38], [0.0, 0.79, 0.40, 0.46]]
# the stride, as in the reference (its left legs back, its right legs forward): each leg's middle [y, s] down its length
const STRIDE := {
	"fl": [[2.95, 3.12], [2.60, 3.12], [2.00, 3.16], [1.50, 3.34], [1.25, 3.42], [0.90, 3.42], [0.60, 3.40], [0.30, 3.36], [0.0, 3.34]],
	"fr": [[2.95, 3.05], [2.60, 3.02], [2.00, 2.80], [1.50, 2.52], [1.25, 2.42], [0.90, 2.33], [0.60, 2.27], [0.30, 2.22], [0.0, 2.20]],
	"bl": [[3.10, 5.15], [2.75, 5.14], [2.10, 5.10], [1.50, 5.08], [1.10, 5.30], [0.70, 5.58], [0.35, 5.60], [0.0, 5.56]],
	"br": [[3.10, 4.98], [2.75, 4.95], [2.10, 4.80], [1.50, 4.58], [1.10, 4.50], [0.70, 4.56], [0.35, 4.54], [0.0, 4.48]]}
# where each leg's skin is sampled (y), and its wrinkle there (+ out, - in): the elbow's / knee's, the wrist's / ankle's
const LEG_F_AT := [[2.95, 0], [2.60, 0], [2.00, 0], [1.50, 0], [1.34, 1], [1.25, -1], [1.16, 1], [1.07, -1], [0.90, 0], [0.74, 1],
	[0.66, -1], [0.58, 1], [0.50, -1], [0.42, 1], [0.34, -1], [0.22, 0], [0.09, 0], [0.0, 0]]
const LEG_B_AT := [[3.10, 0], [2.75, 0], [2.10, 0], [1.68, 1], [1.59, -1], [1.50, 1], [1.41, -1], [1.32, 1], [1.10, 0], [0.84, 1],
	[0.75, -1], [0.66, 1], [0.57, -1], [0.48, 1], [0.39, -1], [0.24, 0], [0.09, 0], [0.0, 0]]
const LEG_N := 12
const WRINKLE := 0.028
const TOES := [-62.0, -21.0, 21.0, 62.0]   # round the foot's front, degrees from straight ahead
const TOE_SIZE := [0.86, 1.0, 1.0, 0.86]

# the skin rolls on the body: [[s, angle round the section (0 the flank's widest, 90 the back, -90 the belly)]...], radius
const FOLDS := [
	[[[3.86, 50.0], [3.96, 22.0], [4.00, -10.0], [3.96, -40.0], [3.86, -62.0]], 0.140],      # behind the shoulder
	[[[4.08, 40.0], [4.16, 14.0], [4.18, -16.0], [4.12, -44.0]], 0.115],
	[[[3.95, -26.0], [4.20, -31.0], [4.45, -29.0], [4.62, -22.0]], 0.124],                    # along the flank
	[[[3.90, -46.0], [4.20, -52.0], [4.50, -50.0], [4.68, -42.0]], 0.110],                    # along the belly
	[[[4.58, 52.0], [4.50, 24.0], [4.46, -8.0], [4.50, -38.0]], 0.138],                       # in front of the hip
	[[[4.36, 36.0], [4.30, 10.0], [4.29, -16.0]], 0.100],
	[[[5.96, 64.0], [6.03, 32.0], [6.05, 0.0], [6.00, -34.0]], 0.110],                        # the tail's root
	[[[6.30, 60.0], [6.36, 28.0], [6.37, -6.0]], 0.100]]

## params: none yet (one individual).
static func build(_seed: int, _params := {}) -> Dictionary:
	var M := K.start("triceratops", LAYERS)
	_body()
	_folds()
	K.begin_layer(M, "part:head", "", {"part": "head"})
	_head()
	_frill()
	_horns()
	_eyes()
	K.end_layer(M)
	for leg: Array in [["fr", 1.0, LEG_F, LEG_F_AT, "fore"], ["fl", -1.0, LEG_F, LEG_F_AT, "fore"],
			["br", 1.0, LEG_B, LEG_B_AT, "hind"], ["bl", -1.0, LEG_B, LEG_B_AT, "hind"]]:
		K.begin_layer(M, "part:leg_" + str(leg[0]), "", {"part": "leg_" + str(leg[0])})
		_leg(str(leg[4]), leg[2], leg[3], float(leg[1]), STRIDE[leg[0]])
		K.end_layer(M)
	return {"model": K.finish(M), "size": SIZE}


# --- sections --------------------------------------------------------------------------------------------------

## A point in the model: s metres back from the horn tips, y up, x across.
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
	return _section(s, yc + (top - yc) * (1.0 + grow), yc - (yc - bot) * (1.0 + grow), w * (1.0 + grow), mid, BODY_N, BODY_E, 0.0,
		_key(BODY, 0, 5, s))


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
	var x := w * signf(c) * pow(absf(c), BODY_E)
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


# --- the body --------------------------------------------------------------------------------------------------

static func _body() -> void:
	var at := []
	at.append([float(BODY[0][0]), 0.0])
	for f: Array in NECK_FOLDS:
		at.append([float(f[0]), float(f[1]) * NECK_FOLD])
	for i in range(2, BODY.size()):
		at.append([float(BODY[i][0]), 0.0])
	var secs := []
	for q: Array in at:
		secs.append(_body_section(float(q[0]), float(q[1])))
	_skin("skin", secs, PackedStringArray([M_HIDE]))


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
	for part: Array in [["skull", SKULL, HEAD_E], ["jaw", JAW, JAW_E]]:
		var secs := []
		for k: Array in part[1]:
			secs.append(_section(float(k[0]), float(k[1]), float(k[2]), float(k[3]), float(k[4]), HEAD_N, float(part[2]), float(k[5])))
		var o := _skin(str(part[0]), secs, PackedStringArray([M_FACE, M_BEAK]))
		K.paint_by(o, func(c: Vector3, _n: Vector3) -> int: return 1 if c.z + Z0 < BEAK_TO else 0)
	for side in [1.0, -1.0]:
		# the nostril: a dark hollow high on the snout, behind the beak
		K.quad_sphere("nostril", 1.0, Transform3D(Basis.from_scale(Vector3(0.035, 0.05, 0.085)), _P(0.55, 2.20, (_skull_x(0.55, 2.20) - 0.012) * side)), 1,
			{"mats": PackedStringArray([M_HOLE]), "level": 1})
		# the cheek horn under the eye
		var cx := _skull_x(1.70, 2.42)
		var path := PackedVector3Array([_P(1.68, 2.44, (cx - 0.06) * side), _P(1.72, 2.41, (cx + 0.03) * side),
			_P(1.77, 2.37, (cx + 0.10) * side), _P(1.81, 2.34, (cx + 0.15) * side)])
		_spike("cheek_horn", path, 0.095, 0.25, M_KNOB, 1)


## A horn: a round section carried along `path`, `r` at its root running to `tip` of that at its point.
static func _spike(id: String, path: PackedVector3Array, r: float, tip: float, mat: String, level := 2) -> Dictionary:
	var prof := PackedVector2Array()
	for i in 8:
		prof.append(Vector2(cos(TAU * i / 8.0), sin(TAU * i / 8.0)) * r)
	var o := K.sweep(id, prof, path, {"mats": PackedStringArray([mat]), "level": level, "cap_sharp": false,
		"scale_along": func(t: float) -> float: return lerpf(1.0, tip, pow(t, 0.85)) * (1.0 + 0.14 * exp(-pow(t / 0.07, 2.0)))})
	var p: PackedVector3Array = o["p"]
	for i in path.size():
		for j in 8:
			var a := i * 8 + j
			var b := i * 8 + (j + 1) % 8
			ECO.set_edge(o, a, b, ECO.BEZIER, ECC.auto_handles(p[i * 8 + (j + 7) % 8], p[a], p[b], p[i * 8 + (j + 2) % 8]), 0)
	return o


static func _horns() -> void:
	for side in [1.0, -1.0]:
		# the brow horns: thick out of the brow over the eye, up, then forward and outward in one long curve to a point
		_spike("brow_horn", PackedVector3Array([_P(1.50, 3.00, 0.32 * side), _P(1.37, 3.28, 0.37 * side),
			_P(1.14, 3.54, 0.44 * side), _P(0.86, 3.75, 0.53 * side), _P(0.50, 3.87, 0.62 * side), _P(0.10, 3.93, 0.71 * side)]),
			0.215, 0.06, M_HORN)
	# the nose horn: short, thick, leaning forward over the beak
	_spike("nose_horn", PackedVector3Array([_P(0.47, 2.40, 0.0), _P(0.41, 2.58, 0.0), _P(0.32, 2.73, 0.0), _P(0.22, 2.84, 0.0)]),
		0.19, 0.10, M_HORN)


## The skull's half width at (s, y): where its skin is, for what sits on it.
static func _skull_x(s: float, y: float) -> float:
	var top := _key(SKULL, 0, 1, s)
	var bot := _key(SKULL, 0, 2, s)
	var w := _key(SKULL, 0, 3, s)
	var yc := lerpf(bot, top, _key(SKULL, 0, 4, s))
	var h := top - yc if y > yc else yc - bot
	var sn := pow(clampf(absf(y - yc) / h, 0.0, 1.0), 1.0 / HEAD_E)
	var x := w * pow(sqrt(1.0 - sn * sn), HEAD_E)
	return x * (1.0 - _key(SKULL, 0, 5, s) * sn) if y > yc else x


## A frame on the skull's skin at (s, y): X out along its normal, Z along the head.
static func _skull_frame(s: float, y: float, side: float) -> Transform3D:
	var ds := _P(s + 0.02, y, _skull_x(s + 0.02, y) * side) - _P(s - 0.02, y, _skull_x(s - 0.02, y) * side)
	var dy := _P(s, y + 0.02, _skull_x(s, y + 0.02) * side) - _P(s, y - 0.02, _skull_x(s, y - 0.02) * side)
	var n := ds.cross(dy).normalized()
	if n.x * side < 0.0:
		n = -n
	var zb := (ds - n * ds.dot(n)).normalized()
	return Transform3D(Basis(n, zb.cross(n), zb), _P(s, y, _skull_x(s, y) * side))


static func _eyes() -> void:
	for side in [1.0, -1.0]:
		var f := _skull_frame(1.36, 2.74, side)
		# (the lids' slant: the eye's front corner lower, like the reference's)
		var slant := Basis(Vector3.RIGHT, deg_to_rad(-14.0 * side))
		# the eyeball, sunk in the skull: only what shows between the lids
		K.quad_sphere("eye", 0.09, Transform3D(Basis.IDENTITY, f * Vector3(-0.062, 0.0, 0.0)), 1,
			{"mats": PackedStringArray([M_EYE]), "level": 2})
		# the lids: a thick ring over the eyeball's rim, almond-shaped - long, low, heavier above
		var prof := PackedVector3Array()
		for i in 5:
			var t := deg_to_rad(-110.0 + 220.0 * i / 4.0)
			prof.append(Vector3(0.045 * cos(t), 0.098 + 0.045 * sin(t), 0.0))
		var lid := K.revolve("eyelid", prof, Vector3.RIGHT, 12, {"caps": "open", "mats": PackedStringArray([M_FACE]), "level": 2})
		K.place(lid, f * Transform3D(slant * Basis.from_scale(Vector3(1.0, 0.62, 1.42)), Vector3(-0.018, 0.012, 0.0)))
		# the bony socket: one broad low swelling the lids sit in, wider behind the eye
		var prof2 := PackedVector3Array()
		for i in 5:
			var t := deg_to_rad(-95.0 + 190.0 * i / 4.0)
			prof2.append(Vector3(0.05 * cos(t), 0.19 + 0.085 * sin(t), 0.0))
		var socket := K.revolve("socket", prof2, Vector3.RIGHT, 12, {"caps": "open", "mats": PackedStringArray([M_FACE]), "level": 2})
		K.place(socket, f * Transform3D(slant * Basis.from_scale(Vector3(1.0, 0.8, 1.25)), Vector3(-0.045, 0.0, 0.03)))


# --- the frill -------------------------------------------------------------------------------------------------

## The frill's middle surface at `phi` round it (0 the top, the sides at 90 degrees), `rr` of the way from hub to rim.
static func _frill_mid(phi: float, rr: float) -> Vector3:
	var c := cos(phi)
	var sn := sin(phi)
	var hub := _P(float(FRILL_HUB[0]) + 0.06 * (1.0 - c), float(FRILL_HUB[1]) + float(FRILL_HUB[3]) * c, float(FRILL_HUB[2]) * sn)
	# (a scallop a knob: the rim a little further out at each)
	var big := 1.0 + 0.02 * cos(TAU * (phi + deg_to_rad(FRILL_ARC)) / (2.0 * deg_to_rad(FRILL_ARC)) * KNOBS - PI)
	var rim := _P(float(FRILL_RIM_S[0]) + float(FRILL_RIM_S[1]) * sn * sn,
		float(FRILL_RIM[0]) + float(FRILL_RIM[2] if c > 0.0 else FRILL_RIM[3]) * signf(c) * pow(absf(c), FRILL_E) * big,
		float(FRILL_RIM[1]) * signf(sn) * pow(absf(sn), FRILL_E if c > 0.0 else lerpf(FRILL_E, FRILL_E_LOW, minf(-c * 2.0, 1.0))) * big)
	return hub.lerp(rim, rr)


## The frill's front normal there (toward the face's side: forward and outward).
static func _frill_nrm(phi: float, rr: float) -> Vector3:
	var n := (_frill_mid(phi + 0.01, rr) - _frill_mid(phi - 0.01, rr)).cross(_frill_mid(phi, rr + 0.01) - _frill_mid(phi, rr - 0.01)).normalized()
	return n if n.dot(Vector3(sin(phi) * 0.5, 0.2, -1.0)) > 0.0 else -n


## A point of the frill: `face` +1 the front's skin, -1 the back's, 0 between; `thick` its thickness there; `rib` 0..1
## how far it is on a radial rib's crest.
static func _frill_pt(phi: float, rr: float, face: float, thick: float, rib := 0.0) -> Vector3:
	var d := -FRILL_DISH * sin(PI * clampf(rr, 0.0, 1.0)) + face * thick * 0.5 + (0.02 * rib * rr if face > 0.0 else 0.0)
	return _frill_mid(phi, rr) + _frill_nrm(phi, clampf(rr, 0.05, 0.98)) * d


static func _frill() -> void:
	var arc := deg_to_rad(FRILL_ARC)
	var secs := []
	var n := KNOBS * 2
	for i in n + 1:
		var phi := -arc + 2.0 * arc * i / n
		var rib := 1.0 if i % 2 == 1 else 0.0      # (odd sections: a knob's own, the rib running in to it)
		if absf(phi) < 0.01:
			rib = 1.6                               # the midline's keel
		var ring := PackedVector3Array()
		ring.append(_frill_pt(phi, 0.05, 0.0, 0.0))
		for k in FRILL_RINGS.size():
			ring.append(_frill_pt(phi, float(FRILL_RINGS[k]), 1.0, float(FRILL_THICK[k]), rib))
		ring.append(_frill_pt(phi, 1.0, 0.0, 0.0))
		for k in range(FRILL_RINGS.size() - 1, -1, -1):
			ring.append(_frill_pt(phi, float(FRILL_RINGS[k]), -1.0, float(FRILL_THICK[k])))
		secs.append(ring)
	# the fields between the ribs: rust or dark, irregular (a fixed shuffle - one individual), the hub the face's skin
	var field_of := func(span: int, seg: int) -> int:
		if seg == 0 or seg == 7:
			return 2
		var field := (span + 1) / 2
		return 1 if (field * 7 + field / 3) % 5 < 2 else 0
	var o := K.loft("frill", secs, {"caps": "quad", "cap_sharp": false, "mats": PackedStringArray([M_RUST, M_DARK, M_FACE]),
		"level": 2, "slot_of": field_of})
	var cnt := (secs[0] as PackedVector3Array).size()
	var p: PackedVector3Array = o["p"]
	for i in secs.size():       # (each section's own outline a curve: a rounded rim, no hard edge)
		for j in cnt:
			var a := i * cnt + j
			var b := i * cnt + (j + 1) % cnt
			ECO.set_edge(o, a, b, ECO.BEZIER, ECC.auto_handles(p[i * cnt + (j + cnt - 1) % cnt], p[a], p[b], p[i * cnt + (j + 2) % cnt]), 0)
	# the rim's knobs: low bony triangles grown out of each scallop, their roots inside the rim
	for k in KNOBS:
		var phi := -arc + 2.0 * arc * (k * 2 + 1) / n
		var rim := _frill_pt(phi, 1.0, 0.0, 0.0)
		var out := (_frill_pt(phi, 1.0, 0.0, 0.0) - _frill_pt(phi, 0.9, 0.0, 0.0)).normalized()
		var along := (_frill_pt(phi + 0.02, 1.0, 0.0, 0.0) - _frill_pt(phi - 0.02, 1.0, 0.0, 0.0)).normalized()
		var thick := out.cross(along).normalized()
		var big := 1.0 + 0.18 * sin(k * 2.4)        # (no two quite alike)
		var ks := []
		for q: Array in [[-0.12, 0.15, 0.085], [-0.01, 0.145, 0.075], [0.09, 0.09, 0.05], [0.17, 0.028, 0.02]]:
			var ring := PackedVector3Array()
			for j in 8:
				var a := TAU * j / 8.0
				ring.append(rim + out * float(q[0]) * big + along * cos(a) * float(q[1]) * big + thick * sin(a) * float(q[2]))
			ks.append(ring)
		_skin("knob", ks, PackedStringArray([M_KNOB]), 1)


# --- the legs --------------------------------------------------------------------------------------------------

static func _leg(id: String, keys: Array, at: Array, side: float, stride: Array) -> void:
	var secs := []
	for q: Array in at:
		var y := float(q[0])
		var grow := 1.0 + float(q[1]) * WRINKLE
		var c := _P(_key(stride, 0, 1, y), y, _key(keys, 0, 1, y) * side)
		var rx := _key(keys, 0, 2, y) * grow
		var rz := _key(keys, 0, 3, y) * grow
		var ring := PackedVector3Array()
		for j in LEG_N:
			var a := TAU * j / LEG_N
			ring.append(c + Vector3(cos(a) * rx, 0.0, sin(a) * rz))
		secs.append(ring)
	_skin(id, secs, PackedStringArray([M_HIDE]), 1)
	# the toes round the foot's front: short and thick, a blunt hoof-like nail each
	var sole := _P(_key(stride, 0, 1, 0.0), 0.0, _key(keys, 0, 1, 0.0) * side)
	var rx0 := _key(keys, 0, 2, 0.0)
	var rz0 := _key(keys, 0, 3, 0.0)
	for t in TOES.size():
		var a := deg_to_rad(float(TOES[t]))
		var dir := Vector3(sin(a), 0.0, -cos(a))
		var edge := sole + Vector3(sin(a) * rx0, 0.0, -cos(a) * rz0) * 0.92
		var k := float(TOE_SIZE[t])
		_lobe(id + "_toe", edge, dir, k, [[-0.16, 0.15, 0.17, 0.17], [0.0, 0.145, 0.15, 0.15], [0.10, 0.12, 0.105, 0.107]], M_HIDE)
		_lobe(id + "_nail", edge, dir, k, [[0.0, 0.13, 0.115, 0.115], [0.10, 0.128, 0.105, 0.106], [0.165, 0.112, 0.085, 0.086], [0.20, 0.09, 0.062, 0.063]], M_NAIL)


## A toe or its nail: sections [along, half width, half height, centre height] out along `dir` from `at`, flat on the ground.
static func _lobe(id: String, at: Vector3, dir: Vector3, k: float, rows: Array, mat: String) -> void:
	var across := dir.cross(Vector3.UP).normalized()
	var secs := []
	for q: Array in rows:
		var ring := PackedVector3Array()
		for j in 8:
			var a := TAU * j / 8.0
			var p := at + dir * float(q[0]) * k + across * cos(a) * float(q[1]) * k
			p.y = maxf(float(q[3]) * k + sin(a) * float(q[2]) * k, 0.0)
			ring.append(p)
		secs.append(ring)
	_skin(id, secs, PackedStringArray([mat]), 1)
