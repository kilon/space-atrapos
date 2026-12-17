extends RefCounted
## The rivers' and lakes' own life, its looks (fresh_life.gd places and moves them): reeds and bulrushes at the shallow
## shores, water lilies floating on still lake water (some in flower), pondweed swaying on the beds, river stones and
## boulders (UnderwaterLook's boulder), small schools of fish (trout in the rivers, perch and carp in the lakes), an eel,
## crayfish on the beds and frogs sitting on the lily pads. Made of UnderwaterLook's Kit (vertex colours; UV.x how
## supple, UV.y up the thing) for its PLANTS shader (underwater_flora.gdshader: the sway) and its LIFE shader (the fish).
## No class_name (live reload): load("res://scripts/world/looks/freshwater_look.gd").

const REED := Color(0.36, 0.45, 0.2)
const REED_DRY := Color(0.55, 0.5, 0.3)
const RUSH_HEAD := Color(0.3, 0.18, 0.1)
const PAD := Color(0.18, 0.4, 0.15)
const PAD_UNDER := Color(0.45, 0.2, 0.18)
const PETAL := [Color(0.98, 0.95, 0.92), Color(0.98, 0.68, 0.8), Color(1.0, 0.86, 0.45)]
const WEED := Color(0.2, 0.38, 0.14)
const FROG := Color(0.32, 0.52, 0.18)
const CRAY := Color(0.45, 0.25, 0.14)
## The fish: [back, belly, stripe, depth, striped, length m, school size, spread m] - trout in rivers, perch and carp in lakes.
const FISH := {
	"trout": [Color(0.38, 0.42, 0.3), Color(0.92, 0.88, 0.8), Color(0.85, 0.4, 0.45), 1.0, false, 0.32, 6, 1.4],
	"perch": [Color(0.36, 0.45, 0.2), Color(0.95, 0.85, 0.6), Color(0.15, 0.2, 0.1), 1.3, true, 0.24, 9, 1.6],
	"carp": [Color(0.55, 0.42, 0.2), Color(0.95, 0.85, 0.55), Color(0.6, 0.35, 0.12), 1.5, false, 0.45, 4, 1.8],
}
const EEL := [Color(0.22, 0.2, 0.12), Color(0.6, 0.55, 0.35)]
const UW := "res://scripts/world/looks/underwater_look.gd"


## Everything's meshes: {reeds, lily, lily_flower, weed, frog, crayfish, rock, trout, perch, carp, eel} (ArrayMeshes).
static func build(seed: int = 7, _params: Dictionary = {}) -> Dictionary:
	var U: GDScript = load(UW)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := {}
	out["reeds"] = _mesh(_reeds(U, rng))
	out["lily"] = _mesh(_lily(U, rng, false))
	out["lily_flower"] = _mesh(_lily(U, rng, true))
	out["weed"] = _mesh(_weed(U, rng))
	out["frog"] = _mesh(_frog(U, rng))
	out["crayfish"] = _mesh(_crayfish(U, rng))
	out["rock"] = U.rock_mesh()
	for f: String in FISH:
		var d: Array = FISH[f]
		out[f] = _mesh(U._fish(rng, d[0], d[1], d[2], d[3], d[4]))
	out["eel"] = _mesh(U._eel(rng, EEL[0], EEL[1]))
	return out


static func _mesh(arrays: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays.slice(0, Mesh.ARRAY_MAX))
	return m


## A clump of reeds: a dozen and more blades fanning up 1.2 - 2 m, bending at their tips; a few bulrushes with their
## brown velvet heads on stiff stems.
static func _reeds(U: GDScript, rng: RandomNumberGenerator) -> Array:
	var k = U.Kit.new(2.0)
	k.flex = 1.0
	for i in rng.randi_range(14, 20):
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var base := dir * rng.randf_range(0.0, 0.3)
		var h := rng.randf_range(1.1, 2.0)
		var lean := rng.randf_range(0.1, 0.45)
		var pts: Array = []
		for j in 5:
			var f := j / 4.0
			pts.append(base + dir * lean * f * f * f + Vector3(0, h * f, 0))
		var c: Color = REED.lerp(REED_DRY, rng.randf() * 0.5).lightened(rng.randf_range(-0.08, 0.08))
		k.ribbon(pts, [0.022, 0.02, 0.016, 0.01, 0.002], side, c.darkened(0.3), c.lightened(0.1))
	for i in rng.randi_range(2, 4):   # (bulrushes: a stem, a head on it, a spike over it)
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.2)
		var h := rng.randf_range(1.4, 1.9)
		var top := base + Vector3(rng.randf_range(-0.06, 0.06), h, rng.randf_range(-0.06, 0.06))
		k.flex = 0.5
		k.tube(base, top - Vector3(0, 0.22, 0), 0.008, 0.007, 4, REED.darkened(0.3), REED)
		k.tube(top - Vector3(0, 0.22, 0), top, 0.028, 0.026, 6, RUSH_HEAD, RUSH_HEAD.lightened(0.1))
		k.tube(top, top + Vector3(0, 0.12, 0), 0.006, 0.001, 4, REED_DRY, REED_DRY)
		k.flex = 1.0
	return k.done(true)


## A patch of water lilies: 3 - 5 pads 0.25 - 0.4 m round, each with its notch, flat on the water and red beneath;
## `flower` - a flower on one: two rings of pointed petals round a golden heart.
static func _lily(U: GDScript, rng: RandomNumberGenerator, flower: bool) -> Array:
	var k = U.Kit.new(0.2)
	k.flex = 0.0
	var pads := rng.randi_range(3, 5)
	var at := Vector3.ZERO
	for pi in pads:
		var r := rng.randf_range(0.25, 0.4)
		var o := Vector3.ZERO if pi == 0 else Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU)) * rng.randf_range(0.45, 0.9)
		o.y = pi * 0.002   # (no two at one height: no flicker where they overlap)
		if pi == 0:
			at = o
		var n := 16
		var notch := 0.5
		var spin := rng.randf() * TAU
		var c := PAD.lightened(rng.randf_range(-0.06, 0.1))
		for i in n:
			var a0 := spin + notch * 0.5 + (TAU - notch) * i / n
			var a1 := spin + notch * 0.5 + (TAU - notch) * (i + 1) / n
			var p0 := o + Vector3(cos(a0) * r, 0.012, sin(a0) * r)
			var p1 := o + Vector3(cos(a1) * r, 0.012, sin(a1) * r)
			k.tri(o, p0, p1, Vector3.UP, c.lightened(0.08), c.darkened(0.12), c.darkened(0.12))
			k.tri(o - Vector3(0, 0.004, 0), p0 - Vector3(0, 0.01, 0), p1 - Vector3(0, 0.01, 0), Vector3.DOWN, PAD_UNDER, PAD_UNDER, PAD_UNDER)
	if flower:
		var pc: Color = PETAL[rng.randi() % PETAL.size()]
		var o := at + Vector3(rng.randf_range(-0.06, 0.06), 0.015, rng.randf_range(-0.06, 0.06))
		for ring in 2:
			var cnt := 8
			var len := 0.13 - ring * 0.035
			var up := 0.35 + ring * 0.45
			for i in cnt:
				var a := TAU * (i + ring * 0.5) / cnt
				var d := Vector3(cos(a), 0, sin(a))
				var s := Vector3(-sin(a), 0, cos(a))
				var tip := o + (d * cos(up) + Vector3.UP * sin(up)) * len
				var mid := o + (d * cos(up * 0.8) + Vector3.UP * sin(up * 0.8)) * len * 0.5
				k.tri(o, mid + s * 0.03, tip, d + Vector3.UP, pc.darkened(0.1), pc, pc.lightened(0.1))
				k.tri(o, tip, mid - s * 0.03, d + Vector3.UP, pc.darkened(0.1), pc.lightened(0.1), pc)
		k.tube(o, o + Vector3(0, 0.04, 0), 0.022, 0.016, 6, Color(1.0, 0.8, 0.2), Color(1.0, 0.9, 0.4))
	return k.done(true)


## Pondweed: long ribbons from the bed, swaying (UnderwaterLook's sea grass in fresh-water greens, taller).
static func _weed(U: GDScript, rng: RandomNumberGenerator) -> Array:
	return U._seagrass(rng, WEED, {"seagrass_height": 1.3, "seagrass_width": 1.3, "seagrass_lean": 1.4})


## A frog sitting: a squat body, its head up, big eyes, folded hind legs - 8 cm.
static func _frog(U: GDScript, rng: RandomNumberGenerator) -> Array:
	var k = U.Kit.new(0.06)
	var c := FROG.lightened(rng.randf_range(-0.05, 0.05))
	k.lump(rng, Vector3(0, 0.022, 0), Vector3(0.028, 0.02, 0.04), c, 6)
	k.lump(rng, Vector3(0, 0.035, -0.032), Vector3(0.024, 0.016, 0.02), c.lightened(0.05), 6)
	for sx: float in [-1.0, 1.0]:
		k.eye(rng, Vector3(sx * 0.014, 0.05, -0.036), 0.007, Color(0.85, 0.6, 0.1))
		k.lump(rng, Vector3(sx * 0.03, 0.012, 0.018), Vector3(0.012, 0.01, 0.026), c.darkened(0.15), 4)   # (a hind leg folded)
		k.tube(Vector3(sx * 0.016, 0.014, -0.03), Vector3(sx * 0.02, 0.0, -0.048), 0.005, 0.004, 4, c, c)   # (a front leg)
	return k.done(true)


## A crayfish on the bed: a jointed tail, a shell, two claws held forward, feelers - 12 cm.
static func _crayfish(U: GDScript, rng: RandomNumberGenerator) -> Array:
	var k = U.Kit.new(0.04)
	var c := CRAY
	k.lump(rng, Vector3(0, 0.016, -0.01), Vector3(0.018, 0.014, 0.03), c, 6)
	for i in 4:
		var z := 0.022 + i * 0.016
		k.lump(rng, Vector3(0, 0.012, z), Vector3(0.015 - i * 0.002, 0.01, 0.01), c.lightened(0.05 * i), 4)
	for sx: float in [-1.0, 1.0]:
		k.tube(Vector3(sx * 0.014, 0.012, -0.03), Vector3(sx * 0.03, 0.01, -0.06), 0.004, 0.004, 4, c, c)
		k.lump(rng, Vector3(sx * 0.032, 0.012, -0.075), Vector3(0.01, 0.007, 0.02), c.darkened(0.1), 4)
		k.tube(Vector3(sx * 0.006, 0.02, -0.04), Vector3(sx * 0.04, 0.03, -0.12), 0.0015, 0.0008, 3, c, c.lightened(0.2))
		for j in 3:
			k.tube(Vector3(sx * 0.014, 0.01, -0.005 + j * 0.012), Vector3(sx * 0.034, 0.0, j * 0.014), 0.002, 0.0015, 3, c, c)
	return k.done(true)
