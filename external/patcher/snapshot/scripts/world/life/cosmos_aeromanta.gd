class_name CosmosAeromanta
extends RefCounted
## The aeromanta (CosmosFauna "aeromanta", kind "model": "aeromanta") - a manta
## ray of the sky, its own model, not the generic flyer: one shared mesh of one
## surface (one draw call), made on a worker like the dragonfly's:
##  - the disc: a broad diamond that IS the wings - a closed loft across the span,
##    each station an airfoil (blunt rounded leading edge, thick over the body,
##    thinning to the falcate tips; the back domed, the belly flatter), its
##    leading edges curved and swept back, its trailing edge concave;
##  - the cephalic fins (two scrolled lobes forward of the wide mouth), eyes at the
##    head's sides, a small dorsal fin, the pelvic fins either side of the tail's
##    root, the long thin whip tail (UV2.x: how far along it, 0 off it).
##  - since 2026-12-22, after its picture: a dragon's head out of its front, its cephalic fins horns swept back,
##    ribbons streaming from its back, its wings' trailing edge in points.
## COLOR: r its head, g the eyes, b the horns, ribbons and pelvic fins. The skin, its gill slits, the
## mouth, the back's pale shoulder marks and the belly's spots are the shader's
## (aeromanta.gdshader), which also moves it: waves travelling from the body out
## to the tips (`phase`, `wave`), the tail rippling and trailing a turn (`bend`).
## Unit space: CosmosCreature scales it by the species' size; forward is -z.

const SHADER := preload("res://shaders/world/aeromanta.gdshader")
## The ECurve cages (track D6, on since S4: creature_ec.gd).
const CEC := preload("res://scripts/world/life/creature_ec.gd")
const SPAN := 1.45          # (half the wingspan)
const TAIL := 1.9           # (the whip tail's length)

## What it's like (AssetProps - Morpheas's sliders; each at its default the game's aeromanta): its marks.
const PROPS := [
	["Marks", [
		["eye_mark", 1.0, 0.0, 1.0, "How strongly the eyes are marked out (x their own)."],
		["fin_mark", 1.0, 0.0, 1.0, "How strongly all its fins are marked out (x their own)."],
	]],
]

## Its parts (AssetParts): the disc (its body and wings in one), the eyes, the cephalic fins, the pelvic
## fins, the dorsal fin and the whip tail - each with its own properties (and the shared shape and warp); each fin
## of a pair a part of its own.
const PARTS := [
	["disc", "Disc", "Animal bodies", [
		["Span", [
			["wing_span", 1.0, 0.6, 1.6, "The wingspan (x its own)."],
			["tip_droop", 1.0, -3.0, 5.0, "How far the wings' tips droop at rest (x their own)."],
			["disc_stations", 48, 12, 96, "Stations across the span."],
			["disc_sides", 32, 10, 64, "Points round each station's section."],
		]],
		["Outline", [
			["lead_sweep", 1.0, 0.5, 1.4, "How far back the leading edges sweep (x their own)."],
			["lead_curve", 1.0, -2.0, 4.0, "How much the leading edges bow forward (x their own)."],
			["trail_root", 1.0, 0.5, 1.6, "How far back the disc reaches at its middle (x its own)."],
			["trail_notch", 1.0, 0.0, 2.5, "How deeply the trailing edges are curved in (x their own)."],
			["mouth_width", 1.0, 0.3, 3.0, "How wide the squared-off front of the head is (x its own)."],
		]],
		["Thickness", [
			["wing_thickness", 1.0, 0.3, 3.0, "The wings' thickness (x their own)."],
			["body_dome", 1.0, 0.4, 2.0, "How high the body is domed (x its own)."],
			["dome_width", 1.0, 0.5, 2.0, "How far out along the wings the body's dome reaches (x its own)."],
			["belly_depth", 1.0, 0.3, 2.0, "How deep the belly is against the back (x its own)."],
		]],
		["Stations", [
			["disc_crowd", 1.0, 0.6, 1.6, "How closely the stations crowd at the body (x its own; 1/1.35 evenly)."],
			["head_round", 1.0, 0.0, 3.0, "How round and full the front of the head is (x its own)."],
		]],
	]],
	["eyes", "Eye", "Animal heads", [
		["Size", [
			["eye_size", 1.0, 0.4, 2.5, "The eyes' size (x their own)."],
			["eye_width", 1.0, 0.4, 2.5, "The eyes' width (x their own)."],
			["eye_height", 1.0, 0.4, 2.5, "The eyes' height (x their own)."],
			["eye_depth", 1.0, 0.4, 2.5, "The eyes' depth, front to back (x their own)."],
			["eye_bulge", 1.0, 0.3, 2.5, "How far the eyes' front halves bulge (x their own)."],
			["eye_back", 1.0, 0.3, 2.5, "How far the eyes' back halves reach (x their own)."],
			["eye_rings", 8, 3, 24, "Rings round each eye."],
			["eye_sides", 12, 4, 32, "Points round each of the eyes' rings."],
		]],
		["Set", [
			["eye_spacing", 1.0, 0.5, 1.5, "How far apart the eyes are (x their own)."],
			["eye_lift", 0.0, -0.03, 0.04, "The eyes set higher (over 0) or lower (under 0) (units)."],
			["eye_forward", 0.0, -0.08, 0.06, "The eyes set further forward (over 0) or back (under 0) (units)."],
			["eye_tilt", 0.0, -60.0, 60.0, "The eyes tipped up or down (degrees)."],
			["eye_turn", 0.0, -60.0, 60.0, "The eyes turned outward (over 0) or inward (under 0) (degrees)."],
		]],
		["Colour", [
			["eye_tint", 1.0, 0.0, 1.0, "How strongly the eyes are marked out (x their own)."],
			["eye_fin", 0.0, 0.0, 1.0, "How much of the fins' marking the eyes take."],
		]],
	], ["L", "R"]],
	["cephalic", "Cephalic fin", "Animal fins", [
		["Shape", [
			["fin_length", 1.0, 0.4, 2.2, "The cephalic fins' length (x their own)."],
			["fin_height", 1.0, 0.4, 2.2, "The fins' height (x their own)."],
			["fin_thickness", 1.0, 0.4, 3.0, "The fins' thickness (x their own)."],
			["fin_root", 1.0, 0.4, 2.0, "The fins' size at their roots (x their own)."],
			["fin_bulge", 1.0, 0.4, 2.0, "The fins' size in their middle (x their own)."],
			["fin_tip", 1.0, 0.3, 5.0, "The fins' size at their tips (x their own)."],
			["fin_sides", 10, 4, 24, "Points round each fin's rings."],
		]],
		["Scroll", [
			["fin_scroll", 1.0, -1.0, 3.0, "How far the fins scroll inward (x their own)."],
			["fin_droop", 1.0, -2.0, 4.0, "How far the fins hang down (x their own)."],
			["fin_spread", 0.0, -0.06, 0.1, "The fins' tips splayed out (over 0) or in (units)."],
			["fin_curl", 0.0, -0.06, 0.1, "The fins' tips curled up (units)."],
		]],
		["Set", [
			["fin_spacing", 1.0, 0.5, 1.6, "How far apart the fins are (x their own)."],
			["fin_set", 0.0, -0.08, 0.08, "The fins set further back (over 0) or forward (units)."],
			["fin_lift", 0.0, -0.04, 0.04, "The fins set higher or lower (units)."],
			["fin_tint", 1.0, 0.0, 1.0, "How strongly the cephalic fins are marked out (x their own)."],
		]],
	], ["L", "R"]],
	["pelvic", "Pelvic fin", "Animal fins", [
		["Shape", [
			["pelvic_length", 1.0, 0.4, 2.5, "The pelvic fins' length (x their own)."],
			["pelvic_width", 1.0, 0.4, 2.2, "The fins' width (x their own)."],
			["pelvic_thickness", 1.0, 0.4, 3.0, "The fins' thickness (x their own)."],
			["pelvic_root", 1.0, 0.4, 2.0, "The fins' size at their roots (x their own)."],
			["pelvic_bulge", 1.0, 0.4, 2.0, "The fins' size in their middle (x their own)."],
			["pelvic_tip", 1.0, 0.3, 6.0, "The fins' size at their tips (x their own)."],
			["pelvic_sides", 8, 4, 20, "Points round each fin's rings."],
		]],
		["Angle", [
			["pelvic_spread", 1.0, 0.0, 3.0, "How far out to the sides the fins reach (x their own)."],
			["pelvic_rake", 1.0, 0.3, 2.5, "How far back the fins reach (x their own)."],
			["pelvic_drop", 0.0, -0.04, 0.06, "The fins' tips hanging down (units)."],
			["pelvic_curl", 0.0, -0.05, 0.08, "The fins' tips curled up (units)."],
		]],
		["Set", [
			["pelvic_spacing", 1.0, 0.4, 2.0, "How far apart the fins are (x their own)."],
			["pelvic_set", 0.0, -0.1, 0.1, "The fins set further back (over 0) or forward (units)."],
			["pelvic_lift", 0.0, -0.03, 0.04, "The fins set higher or lower (units)."],
			["pelvic_tint", 1.0, 0.0, 1.0, "How strongly the pelvic fins are marked out (x their own)."],
		]],
	], ["L", "R"]],
	["dorsal", "Dorsal fin", "Animal fins", [
		["Shape", [
			["dorsal_size", 1.0, 0.3, 2.5, "The dorsal fin's size (x its own)."],
			["dorsal_height", 1.0, 0.3, 3.0, "How tall the fin stands (x its own)."],
			["dorsal_length", 1.0, 0.3, 3.0, "How far back the fin reaches (x its own)."],
			["dorsal_thickness", 1.0, 0.4, 3.0, "The fin's thickness (x its own)."],
			["dorsal_width", 1.0, 0.4, 2.5, "The fin's breadth along the back (x its own)."],
			["dorsal_root", 1.0, 0.4, 2.0, "The fin's size at its root (x its own)."],
			["dorsal_mid", 1.0, 0.4, 2.0, "The fin's size in its middle (x its own)."],
			["dorsal_tip", 1.0, 0.3, 6.0, "The fin's size at its tip (x its own)."],
			["dorsal_sides", 8, 4, 20, "Points round each of the fin's rings."],
		]],
		["Set", [
			["dorsal_lean", 0.0, -0.05, 0.05, "The fin leaning to one side (units)."],
			["dorsal_rake", 0.0, -0.06, 0.1, "The fin's tip raked back (units)."],
			["dorsal_curve", 0.0, -0.04, 0.06, "The fin's middle curved back (units)."],
			["dorsal_set", 0.0, -0.3, 0.1, "The fin set further back (over 0) or forward (units)."],
			["dorsal_lift", 0.0, -0.03, 0.04, "The fin set higher or lower on the back (units)."],
			["dorsal_tint", 1.0, 0.0, 1.0, "How strongly the dorsal fin is marked out (x its own)."],
		]],
	]],
	["tail", "Tail", "Animal tails", [
		["Shape", [
			["tail_length", 1.0, 0.3, 2.0, "The whip tail's length (x its own)."],
			["tail_thickness", 1.0, 0.4, 3.0, "The tail's thickness (x its own)."],
			["tail_root", 1.0, 0.4, 2.5, "Its thickness at the root (x its own)."],
			["tail_tip", 1.0, 0.0, 6.0, "Its thickness at the tip (x its own)."],
			["tail_taper", 1.0, 0.3, 3.0, "How soon it thins (under 1 sooner, over 1 later)."],
			["tail_flatten", 1.0, 0.4, 1.11, "The tail rounder (over 1) or flatter (under 1) in section."],
			["tail_rings", 28, 8, 60, "Rings along the tail."],
			["tail_sides", 8, 4, 16, "Points round each of its rings."],
		]],
		["Carriage", [
			["tail_rise", 1.0, -3.0, 5.0, "How far the tail rises along its length (x its own)."],
			["tail_droop", 0.0, -0.3, 0.4, "The tail hanging down towards its end (units)."],
			["tail_curl", 0.0, -0.3, 0.5, "The tail's end curled up (units)."],
			["tail_swing", 0.0, -0.4, 0.4, "The tail swung to one side (units)."],
			["tail_wave", 0.0, -0.1, 0.1, "A wave from side to side along the tail (units)."],
			["tail_set", 0.0, -0.1, 0.1, "The tail set further back (over 0) or forward (units)."],
			["tail_lift", 0.0, -0.03, 0.04, "The tail set higher or lower (units)."],
		]],
	]],
]

static var _mesh: ArrayMesh
static var _task := -1
static var _built: Builder
## What the last build made (the tests read it).
static var made := {}


static func start() -> void:
	if _mesh != null or _task >= 0:
		return
	_built = Builder.new()
	_task = WorkerThreadPool.add_task(_built.run, false, "aeromanta mesh")


static func is_ready() -> bool:
	return _mesh != null or (_task >= 0 and WorkerThreadPool.is_task_completed(_task))


static func mesh() -> ArrayMesh:
	if _mesh == null:
		start()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var m := ArrayMesh.new()
		var body: Array = CEC.arrays_of(_built.body)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body)
		LodKit.later(m, [body])   # (its levels of detail - LodKit)
		m.custom_aabb = AABB(Vector3(-SPAN - 0.2, -0.6, -1.0), Vector3(SPAN * 2.0 + 0.4, 1.2, TAIL + 1.8))   # (the waves and the tail inside)
		made = {"stations": _built.stations, "tail_rings": _built.tail_rings, "fins": _built.fins, "eyes": _built.eyes, "build_ms": _built.ms}
		_built = null
		_mesh = m
	return _mesh


## (Morpheas: a worker) An aeromanta built with properties `vals` (AssetProps.values - the game's has none) in its
## parts (AssetParts): {"surfaces": [[part id, arrays, surface]...], "joints"}.
static func build_parts(vals: Dictionary) -> Dictionary:
	var b := Builder.new()
	b.pv = vals
	b.run()
	var out: Array = []
	var by: Dictionary = CEC.split_of(b.body)
	for id: String in by:
		out.append([id, by[id], 0])
	var res := {"surfaces": out, "joints": b.joints()}
	if b.body.has_meta("ec"):
		res["ecm"] = CEC.model("aeromanta", b.body.get_meta("ec")["objects"])
	return res


## Its own material (its hit flash, its waves; `vals` its properties - the span its waves reach).
static func material(c1: Color, c2: Color, vals := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("span", SPAN * float(vals.get("wing_span", 1.0)))
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	return m


## The disc's leading and trailing edges at `a` (0 the middle .. 1 the tip), z.
static func edges(a: float) -> Vector2:
	var lead := -0.5 + 0.8 * pow(a, 1.55) - 0.09 * sin(PI * pow(a, 0.7))
	var trail := lerpf(0.5, 0.3, a) - 0.2 * sin(PI * pow(a, 0.75)) * (1.0 - 0.2 * a) + scallop(a)
	if a < 0.1:   # (the wide mouth: the head's front squared off)
		lead = lerpf(-0.47, lead, smoothstep(0.0, 0.1, a))
	return Vector2(lead, maxf(trail, lead + 0.004))


## Its trailing edge drawn out in points between hollows, as a bat's (after its picture -
## external/images/forest_creatures_2.png): how far back of its line at `a`.
static func scallop(a: float) -> float:
	var q := fposmod(a * 4.0 - 0.2, 1.0)   # (a point at a = 0.3, 0.55, 0.8)
	return (0.12 * pow(absf(q * 2.0 - 1.0), 1.8) - 0.045) * smoothstep(0.16, 0.3, a) * (1.0 - smoothstep(0.86, 1.0, a))


## The disc's half thickness at `a`: the body's dome in the middle, the wings thin.
static func thick(a: float) -> float:
	return 0.022 * (1.0 - a) * (1.0 - a * 0.6) + 0.12 * exp(-pow(a / 0.2, 2.0))


class Builder extends CosmosDragonfly.Builder:
	var stations := 0
	var tail_rings := 0
	var fins := 0
	var eyes := 0

	func run() -> void:
		var t0 := Time.get_ticks_usec()
		_disc()
		_head()
		_fins()
		_tail()
		# (as ECurve cages)
		preload("res://scripts/world/life/creature_ec.gd").cage_part(body, {"mat": "creature.aeromanta", "name": "skin"})
		ms = (Time.get_ticks_usec() - t0) / 1000.0

	## A colour as the asset's properties have it (the eyes', the fins' marks).
	func _tint(c: Color) -> Color:
		var e := pf("eye_mark")
		var f := pf("fin_mark")
		if e != 1.0:
			c.g *= e
		if f != 1.0:
			c.b *= f
		return c

	## The disc's span (half of it) as its properties have it.
	func span() -> float:
		return CosmosAeromanta.SPAN * pf("wing_span")

	## edges() as the build's properties shape them (the game's: edges()).
	func _edges(a: float) -> Vector2:
		var ks := pf("lead_sweep")
		var kc := pf("lead_curve")
		var kt := pf("trail_root")
		var kn := pf("trail_notch")
		var km := pf("mouth_width")
		if ks == 1.0 and kc == 1.0 and kt == 1.0 and kn == 1.0 and km == 1.0:
			return CosmosAeromanta.edges(a)
		var lead := -0.5 + 0.8 * ks * pow(a, 1.55) - 0.09 * kc * sin(PI * pow(a, 0.7))
		var trail := lerpf(0.5 * kt, 0.3, a) - 0.2 * kn * sin(PI * pow(a, 0.75)) * (1.0 - 0.2 * a) + CosmosAeromanta.scallop(a)
		var m := 0.1 * km
		if a < m:
			lead = lerpf(-0.47, lead, smoothstep(0.0, m, a))
		return Vector2(lead, maxf(trail, lead + 0.004))

	## thick() as the build's properties shape it (the game's: thick()).
	func _thick(a: float) -> float:
		var kw := pf("wing_thickness")
		var kb := pf("body_dome")
		var kd := pf("dome_width")
		if kw == 1.0 and kb == 1.0 and kd == 1.0:
			return CosmosAeromanta.thick(a)
		return 0.022 * kw * (1.0 - a) * (1.0 - a * 0.6) + 0.12 * kb * exp(-pow(a / (0.2 * kd), 2.0))

	## The disc: rings across the span (x), each a closed airfoil in y-z.
	func _disc() -> void:
		_part(body, "disc", "", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		var p := body
		var n := pn("disc_stations", 48)
		var sides := pn("disc_sides", 32)
		var base := p.v.size()
		preload("res://scripts/world/life/creature_ec.gd").note_grid(p, base, n + 1, sides + 1)
		var plain := _tint(Color(0, 0, 0))
		var sp := span()
		var droop := 0.05 * pf("tip_droop")
		var belly := 0.5 * pf("belly_depth")
		var crowd := 1.35 * pf("disc_crowd")
		var hround := 0.4 * pf("head_round")
		for i in n + 1:
			var u := float(i) / n * 2.0 - 1.0
			u = signf(u) * pow(absf(u), crowd)   # (stations crowded at the body)
			var a := absf(u)
			var e := _edges(a)
			var h := _thick(a)
			var dr := -droop * a * a   # (the wings' tips a little down at rest)
			for j in sides + 1:
				var th := TAU * j / sides
				var c := (1.0 - cos(th)) * 0.5
				var z := lerpf(e.x, e.y, c)
				var s := sin(th)
				var prof := (1.0 - 0.55 * c) * (1.0 + hround * (1.0 - c) * exp(-pow(a / 0.12, 2.0)))   # (thickest forward; the head's front rounded)
				var y := s * h * prof * (1.0 if s > 0.0 else belly) + dr
				p.add(Vector3(u * sp, y, z), plain, Vector2(u, c), Vector2.ZERO)
			stations += 1
		for i in n:
			for j in sides:
				var a := base + i * (sides + 1) + j
				var b := a + sides + 1
				p.tri(a, a + 1, b)
				p.tri(a + 1, b + 1, b)

	func _head() -> void:
		var eye := Color(0, pf("eye_tint"), pf("eye_fin", 0.0))
		var es := pf("eye_size")
		_skull()
		var ex := 0.082 * pf("eye_spacing")
		var ey := 0.036 + pf("eye_lift", 0.0)
		var ez := -0.735 - pf("eye_forward", 0.0)
		var er := Vector3(0.028 * pf("eye_width"), 0.026 * pf("eye_height"), 0.032 * pf("eye_depth")) * es
		var tilt := pf("eye_tilt", 0.0)
		var turn := pf("eye_turn", 0.0)
		var st := Vector2(pf("eye_bulge"), pf("eye_back"))
		var rings := pn("eye_rings", 8)
		var sides := pn("eye_sides", 12)
		# Eyes at the head's sides, just behind the cephalic fins (each a part of its own).
		for side in [-1.0, 1.0]:
			var at := Vector3(side * ex, ey, ez)
			var ax := Vector3.BACK
			if tilt != 0.0 or turn != 0.0:
				ax = ax.rotated(Vector3.RIGHT, deg_to_rad(tilt)).rotated(Vector3.UP, deg_to_rad(side * turn))
			_part(body, "eyes#" + ("L" if side < 0.0 else "R"), "disc", at, Vector3(side, 0, 0), Vector3.UP)
			blob(at, er, ax, eye, rings, sides, 0.0, Vector2(0, 0), st)
			eyes += 1
		body.use("disc")

	## Its head, a dragon's (COLOR r): a long skull out of the disc's front, drooping to a narrow snout, the jaw open
	## under it, a ridged brow over each eye; ribbons streaming from its back (blue, thin, rippling as its tail does).
	func _skull() -> void:
		body.use("disc")
		var hd := Color(1, 0, 0)
		var z0 := Vector2.ZERO
		var pts := []
		var rad := []
		for r: Array in [[-0.3, 0.02, 0.15, 0.085], [-0.45, 0.026, 0.125, 0.09], [-0.58, 0.026, 0.1, 0.082], [-0.68, 0.022, 0.092, 0.074], [-0.76, 0.008, 0.08, 0.06], [-0.86, -0.02, 0.054, 0.04], [-0.96, -0.048, 0.043, 0.032], [-1.02, -0.064, 0.036, 0.026], [-1.05, -0.07, 0.002, 0.002]]:
			pts.append(Vector3(0, r[1], r[0]))
			rad.append(Vector2(r[2], r[3]))
		loft(pts, rad, _same(hd, 9), _same(z0, 9), 14)
		loft([Vector3(0, -0.04, -0.6), Vector3(0, -0.082, -0.72), Vector3(0, -0.12, -0.84), Vector3(0, -0.148, -0.93), Vector3(0, -0.153, -0.95)],
			[Vector2(0.066, 0.024), Vector2(0.056, 0.018), Vector2(0.038, 0.013), Vector2(0.026, 0.011), Vector2(0.002, 0.002)], _same(hd, 5), _same(z0, 5), 8)
		for side: float in [-1.0, 1.0]:
			loft([Vector3(side * 0.05, 0.055, -0.83), Vector3(side * 0.076, 0.072, -0.73), Vector3(side * 0.09, 0.08, -0.62), Vector3(side * 0.105, 0.1, -0.5)],
				[Vector2(0.004, 0.003), Vector2(0.018, 0.011), Vector2(0.018, 0.011), Vector2(0.002, 0.002)], _same(hd, 4), _same(z0, 4), 6)
			for k in 2:   # (the ribbons)
				var a := Vector3(side * (0.07 + 0.08 * k), 0.09 - 0.03 * k, -0.12 + 0.2 * k)
				var ln := 1.15 - 0.3 * k
				var from := body.v.size()
				var rp := []
				var rr := []
				for j in 9:
					var f := j / 8.0
					rp.append(a + Vector3(side * 0.22 * f, 0.06 * sin(PI * minf(f * 1.15, 1.0)) - 0.01, ln * f))
					var w := (0.034 * (1.0 - f) + 0.007) * smoothstep(-0.12, 0.15, f)
					rr.append(Vector2(w * 0.45, w) if j < 8 else Vector2(0.001, 0.001))
				loft(rp, rr, _same(Color(0, 0, 1), 9), _same(z0, 9), 6)
				for i in range(from, body.v.size()):
					body.uv2[i] = Vector2(maxf(clampf((body.v[i].z - a.z) / ln, 0.0, 1.0) * 0.55, 0.002), 0.0)

	static func _same(v: Variant, n: int) -> Array:
		var out := []
		out.resize(n)
		out.fill(v)
		return out

	func _fins() -> void:
		var fin := Color(0, 0, 1)
		var z0 := Vector2(0, 0)
		# (the cephalic fins)
		var cl := pf("fin_length")
		var ch := pf("fin_height")
		var ct := pf("fin_thickness")
		var cs := pf("fin_scroll")
		var cd := pf("fin_droop")
		var cg := 0.088 * pf("fin_spacing")
		var cz := pf("fin_set", 0.0)
		var cy := pf("fin_lift", 0.0)
		var cw := pf("fin_spread", 0.0)
		var cc := pf("fin_curl", 0.0)
		var ck := [pf("fin_root"), pf("fin_bulge"), pf("fin_bulge"), 1.0, pf("fin_tip")]
		var csd := pn("fin_sides", 10)
		var ctint := pf("fin_tint")
		# (the pelvic fins)
		var pl := pf("pelvic_length")
		var pw := pf("pelvic_width")
		var pt := pf("pelvic_thickness")
		var ps := pf("pelvic_spread")
		var pg := 0.06 * pf("pelvic_spacing")
		var pz := pf("pelvic_set", 0.0)
		var pd := pf("pelvic_drop", 0.0)
		var py := pf("pelvic_lift", 0.0)
		var pc := pf("pelvic_curl", 0.0)
		var pr := pf("pelvic_rake")
		var pk := [pf("pelvic_root"), pf("pelvic_bulge"), pf("pelvic_tip")]
		var psd := pn("pelvic_sides", 8)
		var ptint := pf("pelvic_tint")
		for side in [-1.0, 1.0]:
			# The cephalic fins: flat lobes forward of the mouth, scrolled inward.
			# (as its picture's: horns swept up and back from behind its eyes)
			var b := Vector3(side * cg, 0.05 + cy, -0.62 + cz)
			_part(body, "cephalic#" + ("L" if side < 0.0 else "R"), "disc", b, Vector3.FORWARD, Vector3.UP)
			var offs := [Vector3.ZERO, Vector3(side * 0.035, 0.03, 0.07), Vector3(side * 0.075, 0.066, 0.18), Vector3(side * 0.1, 0.09, 0.31), Vector3(side * 0.105, 0.1, 0.42)]
			var pts := []
			for k in offs.size():
				var o: Vector3 = offs[k]
				if cs != 1.0 or cd != 1.0 or cw != 0.0 or cc != 0.0:
					var f := k / 4.0
					o = Vector3(o.x * cs + side * cw * f, o.y * cd + cc * f * f, o.z)
				pts.append(b + o * cl if k > 0 else b)
			var crad := [Vector2(0.026, 0.03), Vector2(0.022, 0.032), Vector2(0.016, 0.025), Vector2(0.009, 0.014), Vector2(0.001, 0.001)]
			for k in crad.size():
				var g: float = float(ck[k])
				if g != 1.0 or ct != 1.0 or ch != 1.0:
					crad[k] = Vector2(crad[k].x * ct * g, crad[k].y * ch * g)
			var cf := Color(0, 0, ctint)
			loft(pts, crad, [cf, cf, cf, cf, cf], [z0, z0, z0, z0, z0], csd)
			# The pelvic fins: small flaps either side of the tail's root.
			var q := Vector3(side * pg, -0.025 + py, 0.36 + pz)
			_part(body, "pelvic#" + ("L" if side < 0.0 else "R"), "disc", q, Vector3(side * 0.4, 0, 1), Vector3.UP)
			var poffs := [Vector3(side * 0.03, -0.004, 0.06), Vector3(side * 0.035, -0.006, 0.13)]
			var ppts := [q]
			for k in 2:
				var o: Vector3 = poffs[k]
				if ps != 1.0 or pd != 0.0 or pc != 0.0 or pr != 1.0:
					var f := (k + 1) / 2.0
					o = Vector3(o.x * ps, o.y - pd * f + pc * f * f, o.z * pr)
				ppts.append(q + o * pl)
			var prad := [Vector2(0.035, 0.012), Vector2(0.03, 0.009), Vector2(0.004, 0.002)]
			for k in 3:
				var g: float = float(pk[k])
				if g != 1.0 or pw != 1.0 or pt != 1.0:
					prad[k] = Vector2(prad[k].x * pw * g, prad[k].y * pt * g)
			var pf_ := Color(0, 0, ptint)
			loft(ppts, prad, [pf_, pf_, pf_], [z0, z0, z0], psd)
			fins += 2
		# A small dorsal fin on the back, before the tail.
		var d := Vector3(0, 0.05 + pf("dorsal_lift", 0.0), 0.4 + pf("dorsal_set", 0.0))
		_part(body, "dorsal", "disc", d, Vector3.UP, Vector3.BACK)
		var dh := pf("dorsal_height")
		var dl := pf("dorsal_length")
		var dz := pf("dorsal_size")
		var lean := pf("dorsal_lean", 0.0)
		var rake := pf("dorsal_rake", 0.0)
		var curve := pf("dorsal_curve", 0.0)
		var d1 := Vector3(0, 0.035, 0.035)
		var d2 := Vector3(0, 0.05, 0.08)
		if dh != 1.0 or dl != 1.0 or dz != 1.0 or lean != 0.0 or rake != 0.0 or curve != 0.0:
			d1 = Vector3(lean * 0.5, d1.y * dh, d1.z * dl + curve) * dz
			d2 = Vector3(lean, d2.y * dh, d2.z * dl + rake) * dz
		var dt := pf("dorsal_thickness")
		var dw := pf("dorsal_width")
		var dk := [pf("dorsal_root"), pf("dorsal_mid"), pf("dorsal_tip")]
		var drad := [Vector2(0.006, 0.03), Vector2(0.004, 0.018), Vector2(0.001, 0.002)]
		for k in 3:
			var g: float = float(dk[k]) * dz
			if g != 1.0 or dt != 1.0 or dw != 1.0:
				drad[k] = Vector2(drad[k].x * dt * g, drad[k].y * dw * g)
		var dc := Color(0, 0, pf("dorsal_tint"))
		loft([d, d + d1, d + d2], drad, [dc, dc, dc], [z0, z0, z0], pn("dorsal_sides", 8))
		fins += 1

	## The whip tail: long and thin, UV2.x along it (the shader ripples it).
	func _tail() -> void:
		var pts := []
		var rad := []
		var cols := []
		var uvs := []
		var n := pn("tail_rings", 28)
		var start := Vector3(0, 0.0 + pf("tail_lift", 0.0), 0.3 + pf("tail_set", 0.0))
		_part(body, "tail", "disc", start, Vector3.BACK, Vector3.UP)
		var tl := CosmosAeromanta.TAIL * pf("tail_length")
		var rise := 0.03 * pf("tail_rise")
		var r0 := 0.04 * pf("tail_root")
		var r1 := 0.003 * pf("tail_tip")
		var tp := 0.55 * pf("tail_taper")
		var flat := 0.9 * pf("tail_flatten")
		var th := pf("tail_thickness")
		var droop := pf("tail_droop", 0.0)
		var swing := pf("tail_swing", 0.0)
		var wave := pf("tail_wave", 0.0)
		var curl := pf("tail_curl", 0.0)
		for i in n + 1:
			var t := float(i) / n
			var p := start + Vector3(0, rise * t, t * tl)
			if droop != 0.0 or swing != 0.0 or wave != 0.0 or curl != 0.0:
				p += Vector3(swing * t * t + wave * t * sin(t * TAU * 2.0), -droop * t * t + curl * pow(t, 4.0), 0)
			pts.append(p)
			var r := lerpf(r0, r1, pow(t, tp)) * th
			rad.append(Vector2(r, r * flat))
			cols.append(Color(0, 0, 0))
			uvs.append(Vector2(0, 0))
			tail_rings += 1
		# (the loft writes UV2 only for facets: set the tail's along-ness after)
		var from := body.v.size()
		loft(pts, rad, cols, uvs, pn("tail_sides", 8))
		for i in range(from, body.v.size()):
			var t := clampf((body.v[i].z - start.z) / tl, 0.0, 1.0)
			body.uv2[i] = Vector2(maxf(t, 0.002), 0.0)
