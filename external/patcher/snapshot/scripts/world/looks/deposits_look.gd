class_name DepositsLook
extends RefCounted
## The mineral deposits' look (CosmosDeposits stands them on the ground): two
## shared meshes, unit sized - a crystal cluster (ice, salt, sulphur, obsidian,
## orichalcum) and an ore boulder (the metals) - in one material, deposit.gdshader,
## each deposit its mineral's tint, metal and glow (instance uniforms - CosmosDeposits.LOOK).
## Edited live in Morpheas (Talos): this file is the "Mineral deposits" entry's source.

const SHADER := preload("res://shaders/world/deposit.gdshader")
const SEED := 4242              # the cluster's crystals
const CRYSTALS := 21            # one great, five tall, the rest a fringe of small ones round their feet
const NUGGETS := 12             # an ore boulder's cubes of metal, breaking out of its cracks
const CUTS := 15                # the planes a boulder's rock has split along
const LUMP_K := 4               # a lump's cage: each of a cube's faces so many squares a side (level 1: twice that)

## The whole deposit's properties (each part's own: PARTS) - at their defaults the deposit as the game makes it
## (the game passes none). Only the ore boulder (the metals' deposits) has the parts below in full: a crystal
## cluster's stub is its base, its crystals its growth.
const PROPS := [
	["Deposit", [
		["sink", 0.0, -0.3, 0.5, "The whole deposit sunk into the ground (over 0) or raised out of it, as much of its size."],
		["lean", 0.0, -40.0, 40.0, "The whole deposit leaning over (degrees)."],
		["spin", 0.0, -180.0, 180.0, "The whole deposit turned about its upright (degrees)."],
		["squash", 1.0, 0.4, 2.0, "The whole deposit squatter (under 1) or taller (over 1)."],
		["stretch", 1.0, 0.5, 2.0, "The whole deposit drawn out sideways (x its own)."],
		["weathering", 0.0, 0.0, 0.3, "The whole deposit worn smoother and rounder by the weather (the rock pulled towards a ball)."],
	]],
]

## Its parts (AssetParts): the base rock (the ore boulder; a crystal cluster's stub) and what grows off it (the
## ore's side lump; the cluster's crystals).
const PARTS := [
	["base", "Base rock", "Deposit rocks", [
		["Shape", [
			["base_width", 1.0, 0.3, 2.5, "The base rock's width (x its own)."],
			["base_height", 1.0, 0.3, 2.5, "The base rock's height (x its own)."],
			["base_depth", 1.0, 0.3, 2.5, "The base rock's depth, front to back (x its own)."],
			["base_lift", 0.0, -0.4, 0.4, "The base rock raised out of the ground (over 0) or sunk into it (under 0), as much of the deposit."],
			["base_shift", 0.0, -0.5, 0.5, "The base rock moved sideways, as much of the deposit."],
			["base_shift_back", 0.0, -0.5, 0.5, "The base rock moved back (over 0) or forward (under 0), as much of the deposit."],
			["base_tilt", 0.0, -60.0, 60.0, "The base rock tipped over to one side (degrees)."],
			["base_turn", 0.0, -180.0, 180.0, "The base rock turned about its upright (degrees)."],
		]],
		["Surface", [
			["base_rough", 1.0, 0.0, 2.5, "How rough and lumpy the base rock is (x its own)."],
			["base_grain", 1.0, 0.3, 3.0, "How fine its lumps are: many small ones (over 1) or a few broad ones (x their own)."],
			["base_frequency", 1.0, 0.3, 3.0, "How fast its rock's noise changes over it (x its own)."],
			["base_octaves", 5, 1, 8, "How many layers of ever finer bumps its noise has."],
			["base_variant", 0, 0, 40, "Another stone of the same kind (its noise's seed moved on this many)."],
		]],
		["Detail", [
			["base_segments", 14, 5, 32, "The sides round it: smooth, or a few broad faces."],
			["base_rings", 8, 3, 20, "The rings from its top to its bottom."],
			["base_flat", 0.0, 0.0, 0.8, "How much of its underside is cut flat, as if split off the bedrock."],
			["base_glints", 0.0, 0.0, 1.0, "The share of its faces glinting with crystal."],
		]],
	]],
	["growth", "Side lump", "Deposit growths", [
		["Shape", [
			["side_width", 1.0, 0.3, 2.5, "The side lump's width (x its own)."],
			["side_height", 1.0, 0.3, 2.5, "The side lump's height (x its own)."],
			["side_depth", 1.0, 0.3, 2.5, "The side lump's depth, front to back (x its own)."],
			["side_lift", 0.0, -0.4, 0.4, "The side lump raised out of the ground (over 0) or sunk into it (under 0), as much of the deposit."],
			["side_shift", 0.0, -0.5, 0.5, "The side lump moved sideways, as much of the deposit."],
			["side_shift_back", 0.0, -0.5, 0.5, "The side lump moved back (over 0) or forward (under 0), as much of the deposit."],
			["side_tilt", 0.0, -60.0, 60.0, "The side lump tipped over to one side (degrees)."],
			["side_turn", 0.0, -180.0, 180.0, "The side lump turned about its upright (degrees)."],
		]],
		["Surface", [
			["side_rough", 1.0, 0.0, 2.5, "How rough and lumpy the side lump is (x its own)."],
			["side_grain", 1.0, 0.3, 3.0, "How fine its lumps are: many small ones (over 1) or a few broad ones (x their own)."],
			["side_frequency", 1.0, 0.3, 3.0, "How fast its rock's noise changes over it (x its own)."],
			["side_octaves", 5, 1, 8, "How many layers of ever finer bumps its noise has."],
			["side_variant", 0, 0, 40, "Another stone of the same kind (its noise's seed moved on this many)."],
		]],
		["Detail", [
			["side_segments", 14, 5, 32, "The sides round it: smooth, or a few broad faces."],
			["side_rings", 8, 3, 20, "The rings from its top to its bottom."],
			["side_flat", 0.0, 0.0, 0.8, "How much of its underside is cut flat, as if split off the bedrock."],
			["side_glints", 0.0, 0.0, 1.0, "The share of its faces glinting with crystal."],
		]],
	]],
]


## {crystal, ore} (ArrayMeshes - ECurve quad cages with their level LODs - and the ECMs, any thread): a crystal cluster (hexagonal prisms with pointed tips,
## leaning out of a stub of rock) and an ore boulder (a lumpy sphere), unit
## sized, the crystal parts marked in the vertex colour (red = 1). `p` its properties (AssetProps.values - none:
## as the game makes it); `split`: also each part's own arrays (Morpheas's parts) - "ore_parts" [base, side lump],
## "crystal_parts" [stub, [each crystal...]], and "joints" for each ([parent, child, at, dir, up], AssetParts).
static func build(_seed := 0, p := {}, split := false) -> Dictionary:
	return _ec_build(p, split)


## A lump's centre `c` where its part's properties (`pre`: base / side) and the whole deposit's put it.
static func _placed(c: Vector3, p: Dictionary, pre: String) -> Vector3:
	if p.is_empty():
		return c
	return _whole(c + Vector3(float(p.get(pre + "_shift", 0.0)), float(p.get(pre + "_lift", 0.0)), float(p.get(pre + "_shift_back", 0.0))), p)


## A point of the deposit moved by the whole deposit's properties (the defaults: where it was).
static func _whole(v: Vector3, p: Dictionary) -> Vector3:
	if p.is_empty():
		return v
	var spin := float(p.get("spin", 0.0))
	var lean := float(p.get("lean", 0.0))
	var squash := float(p.get("squash", 1.0))
	var stretch := float(p.get("stretch", 1.0))
	var sink := float(p.get("sink", 0.0))
	if squash != 1.0 or stretch != 1.0:
		v = Vector3(v.x * stretch, v.y * squash, v.z)
	if lean != 0.0:
		v = v.rotated(Vector3.BACK, deg_to_rad(lean))
	if spin != 0.0:
		v = v.rotated(Vector3.UP, deg_to_rad(spin))
	if sink != 0.0:
		v.y -= sink
	return v


## A lump's surface: Callable(d: unit direction) -> its point there (the ECurve cage's).
static func _lump_at(c: Vector3, s: Vector3, seed: int, p := {}, pre := "base") -> Callable:
	var q := func(k: String, d: Variant) -> Variant: return p.get(pre + "_" + k, d)
	var n := FastNoiseLite.new()
	n.seed = seed + int(q.call("variant", 0))
	n.frequency = 1.1 * float(q.call("frequency", 1.0))
	var oct := int(q.call("octaves", 5))
	if oct != n.fractal_octaves:
		n.fractal_octaves = oct
	var grain := 1.4 * float(q.call("grain", 1.0))
	var rough := 0.35 * float(q.call("rough", 1.0))
	var k := Vector3(float(q.call("width", 1.0)), float(q.call("height", 1.0)), float(q.call("depth", 1.0)))
	var flat := float(q.call("flat", 0.0))
	var tilt := deg_to_rad(float(q.call("tilt", 0.0)))
	var turn := deg_to_rad(float(q.call("turn", 0.0)))
	var wx := float(p.get("weathering", 0.0))
	var cc := c + Vector3(float(q.call("shift", 0.0)), float(q.call("lift", 0.0)), float(q.call("shift_back", 0.0)))
	# (split rock: the ball cut back to a dozen planes - broad flat breaks, hard edges between, the noise only roughening them)
	var cr := RandomNumberGenerator.new()
	cr.seed = seed * 31 + int(q.call("variant", 0))
	var cuts: Array = []
	for i in CUTS:
		var y := 1.0 - 2.0 * (i + 0.5) / CUTS
		var a := i * 2.399963 + cr.randf_range(-0.35, 0.35)
		var nn := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		cuts.append([nn, cr.randf_range(0.66, 0.97)])
	return func(d: Vector3) -> Vector3:
		var reach := 1.12
		for c1: Array in cuts:
			var f := d.dot(c1[0])
			if f > 0.05:
				reach = minf(reach, float(c1[1]) / f)
		var o := d * (reach + n.get_noise_3dv(d * grain * 2.2) * rough * 0.32) * (s * k)
		if wx > 0.0:
			o = o.lerp(d * (s * k).dot(Vector3.ONE) / 3.0, wx)
		if flat > 0.0:
			o.y = maxf(o.y, -s.y * k.y * (1.0 - flat))
		if tilt != 0.0:
			o = o.rotated(Vector3.BACK, tilt)
		if turn != 0.0:
			o = o.rotated(Vector3.UP, turn)
		return _whole(cc + o, p)


# --- As ECurve quad cages (nature_ec.gd) ---------------------------------------------

## The crystals' tips: so tall at most (x their radius) - each tip two quads of three of its sides' tops and the point,
## drawn as the pyramid only while the diagonal through the point is the shorter (under sqrt 2); the prism made longer
## by what the tip lost (the same reach).
const EC_TIP := 1.3


## build()'s result as ECurve quad cages (layer "body": the cluster's stub and crystals, the boulder and its side lump;
## the lumps nature_ec's cube-spheres at level 1 - their LODs the cages; each crystal a hexagonal prism, its tip two-face
## pairs): {crystal, ore} ArrayMeshes (COLOR.r 1 on crystal - deposit.gdshader's), crystal_model / ore_model (ECMs) and,
## `split`, each part's arrays and joints as build()'s.
static func _ec_build(p: Dictionary, split: bool) -> Dictionary:
	var N: GDScript = load("res://scripts/world/models/nature_ec.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var stub := [Vector3(0, 0.1, 0), Vector3(0.75, 0.35, 0.7), 11]
	var cobjs: Array = [_ec_lump("base/stub", stub[0], stub[1], stub[2], 0.0, p, "base")]
	var prisms: Array = []
	for k in CRYSTALS:   # (the great one near upright, the tall ones fanned out round it, the small ones leaning out at their feet)
		var great := k == 0
		var tall := k > 0 and k < 6
		var a := (k * TAU / 5.0 if tall else k * 2.399963) + rng.randf_range(-0.35, 0.35)
		var out_r := 0.06 if great else (rng.randf_range(0.2, 0.34) if tall else rng.randf_range(0.42, 0.72))
		var tilt := 0.08 if great else (rng.randf_range(0.25, 0.5) if tall else rng.randf_range(0.35, 0.95))
		var lean := Vector3(cos(a) * tilt, 1.0, sin(a) * tilt).normalized()
		var base := Vector3(cos(a) * out_r, 0.08 if tall or great else rng.randf_range(0.08, 0.22), sin(a) * out_r)
		var len := rng.randf_range(1.25, 1.35) if great else (rng.randf_range(0.65, 1.05) if tall else rng.randf_range(0.18, 0.42))
		var pr := [base, lean, len, rng.randf_range(0.2, 0.22) if great else (rng.randf_range(0.11, 0.165) if tall else rng.randf_range(0.045, 0.085)), rng.randf() * TAU]
		prisms.append(pr)
		cobjs.append(_ec_prism("growth/crystal%d" % (k + 1), pr[0], pr[1], pr[2], pr[3], pr[4], p))
	var ore_lumps := [[Vector3(0, 0.38, 0), Vector3(0.75, 0.5, 0.65), 77, "base", "base/boulder"], [Vector3(0.45, 0.2, 0.25), Vector3(0.35, 0.28, 0.32), 78, "side", "growth/side"]]
	var oobjs: Array = []
	for l: Array in ore_lumps:
		oobjs.append(_ec_lump(l[4], l[0], l[1], l[2], 0.0, p, l[3]))
	var nr := RandomNumberGenerator.new()
	nr.seed = SEED + 5
	var bed := _lump_at(ore_lumps[0][0], ore_lumps[0][1], ore_lumps[0][2], p, "base")
	var bed2 := _lump_at(ore_lumps[1][0], ore_lumps[1][1], ore_lumps[1][2], p, "side")
	var spots: Array = []
	for k in 4:   # (in clusters: along the breaks, not peppered all over)
		spots.append(Vector3(cos(k * 1.7 + 0.4), nr.randf_range(0.15, 0.9), sin(k * 1.7 + 0.4)).normalized())
	for k in NUGGETS:
		var on2 := k >= NUGGETS - 4
		var d: Vector3 = ((spots[k % 4] as Vector3) + Vector3(nr.randf_range(-1, 1), nr.randf_range(-1, 1), nr.randf_range(-1, 1)) * 0.24).normalized()
		var at: Vector3 = (bed2 if on2 else bed).call(d)
		var sz := nr.randf_range(0.045, 0.105)
		oobjs.append(_ec_cube("growth/nugget%d" % (k + 1), at - _whole_dir(d, p) * sz * 0.35, Basis.from_euler(Vector3(nr.randf() * TAU, nr.randf() * TAU, nr.randf() * TAU)), Vector3(sz, sz * nr.randf_range(0.7, 1.3), sz)))
	var cres: Array = _ec_mesh_all(cobjs)
	var ores: Array = _ec_mesh_all(oobjs)
	var out := {"crystal": N.call("chain", N.call("merged_mesh", cres)), "ore": N.call("chain", N.call("merged_mesh", ores)),
		"crystal_model": N.call("model", "deposit_crystal", cobjs, "deposits"), "ore_model": N.call("model", "deposit_ore", oobjs, "deposits")}
	if split:
		out["ore_parts"] = ores.slice(0, 2).map(func(r: Dictionary) -> Array: return r["surfaces"][0]["arrays"])
		var side: Array = N.call("merged_mesh", ores.slice(1)).surface_get_arrays(0)   # (the metal's cubes go with the side lump)
		out["ore_parts"][1] = side
		out["crystal_parts"] = [cres[0]["surfaces"][0]["arrays"], cres.slice(1).map(func(r: Dictionary) -> Array: return r["surfaces"][0]["arrays"])]
		var sc: Vector3 = _placed(ore_lumps[1][0], p, "side")
		var bc: Vector3 = _placed(ore_lumps[0][0], p, "base")
		out["ore_joints"] = [["base", "growth", sc, (sc - bc).normalized(), Vector3.UP]]
		var cj: Array = []
		for k in prisms.size():
			var pr: Array = prisms[k]
			var a := _whole(pr[0], p)
			cj.append(["base", "growth#%d" % (k + 1), a, (_whole(pr[0] + pr[1], p) - a).normalized(), Vector3.FORWARD])
		out["crystal_joints"] = cj
	return out


## Objects meshed one after another (this runs on a worker: no group task to wait on): the mesher's results, in order.
static func _ec_mesh_all(objs: Array) -> Array:
	var M: GDScript = load("res://scripts/world/ecurve/ec_mesher.gd")
	var res: Array = []
	for o in objs:
		res.append(M.call("mesh_object", o))
	return res


## A lump as a cage (nature_ec.sphere_cage: a cube's faces 2 x 2, level 1, on _lump_at's surface); its faces' aux colour
## red = `crystal` (and its glints': 1).
static func _ec_lump(id: String, c: Vector3, s: Vector3, seed: int, crystal: float, p := {}, pre := "base") -> Dictionary:
	var N: GDScript = load("res://scripts/world/models/nature_ec.gd")
	var at := _lump_at(c, s, seed, p, pre)
	var glints := float(p.get(pre + "_glints", 0.0))
	var gr := RandomNumberGenerator.new()
	gr.seed = seed * 7 + 1
	var eval := func(dirs: PackedVector3Array) -> PackedVector3Array:
		var v := PackedVector3Array()
		v.resize(dirs.size())
		for i in dirs.size():
			v[i] = at.call(dirs[i])
		return v
	var fa_of := func(_f: int, _d: Vector3) -> Color:
		return Color(1, 0, 0) if glints > 0.0 and gr.randf() < glints else Color(crystal, 0, 0)
	return N.call("sphere_cage", id, N.LUMP_BASE, LUMP_K, 1, eval, {"mats": PackedStringArray([N.MAT["ore"]]), "fa_of": fa_of})


## A direction turned as the whole deposit is.
static func _whole_dir(d: Vector3, p: Dictionary) -> Vector3:
	return d if p.is_empty() else (_whole(d, p) - _whole(Vector3.ZERO, p)).normalized()


## A cube of metal half sunk in the rock (`half` its half sizes): six quads, level 0, every face red (crystal).
static func _ec_cube(id: String, at: Vector3, b: Basis, half: Vector3) -> Dictionary:
	var N: GDScript = load("res://scripts/world/models/nature_ec.gd")
	var ECO: GDScript = N.ECO
	var o: Dictionary = ECO.call("make", id, id.get_file(), PackedStringArray([N.MAT["crystal"]]), 0)
	for i in 8:
		ECO.call("add_point", o, at + b * (half * Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)))
	for q in [[1, 3, 7, 5], [0, 4, 6, 2], [2, 6, 7, 3], [0, 1, 5, 4], [4, 5, 7, 6], [0, 2, 3, 1]]:
		var pts: PackedVector3Array = o["p"]
		var ps := [pts[q[0]], pts[q[1]], pts[q[2]], pts[q[3]]]
		if (N.call("newell", ps) as Vector3).dot((ps[0] + ps[1] + ps[2] + ps[3]) * 0.25 - at) < 0.0:
			q = [q[0], q[3], q[2], q[1]]
		ECO.call("add_face", o, q[0], q[1], q[2], q[3], 0)
	var fa := PackedColorArray()
	fa.resize(ECO.call("face_count", o))
	fa.fill(Color(1, 0, 0))
	o["fa"] = fa
	return o


## A hexagonal crystal as a cage: six sides from `base` along `dir`, its tip three quads (two of its faces each: the
## pyramid's - EC_TIP), level 0, every face red (crystal).
static func _ec_prism(id: String, base: Vector3, dir: Vector3, len: float, r: float, turn: float, p := {}) -> Dictionary:
	var N: GDScript = load("res://scripts/world/models/nature_ec.gd")
	var ECO: GDScript = N.ECO
	var o: Dictionary = ECO.call("make", id, id.get_file(), PackedStringArray([N.MAT["crystal"]]), 0)
	var x := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized().rotated(dir, turn)
	var z := dir.cross(x)
	var tip_h := minf(2.2, EC_TIP) * r
	var top := base + dir * (len + 2.2 * r - tip_h)
	var tip := top + dir * tip_h
	var lo := PackedInt32Array()
	var hi := PackedInt32Array()
	for k in 6:
		var a := TAU * k / 6.0
		var off := (x * cos(a) + z * sin(a)) * r
		lo.append(ECO.call("add_point", o, _whole(base + off, p)))
		hi.append(ECO.call("add_point", o, _whole(top + off, p)))
	var ti: int = ECO.call("add_point", o, _whole(tip, p))
	var mid := _whole(base + dir * len * 0.5, p)
	var face := func(q: Array) -> void:
		var pts: PackedVector3Array = o["p"]
		var ps := [pts[q[0]], pts[q[1]], pts[q[2]], pts[q[3]]]
		var c: Vector3 = (ps[0] + ps[1] + ps[2] + ps[3]) * 0.25
		if (N.call("newell", ps) as Vector3).dot(c - mid) < 0.0:
			q = [q[0], q[3], q[2], q[1]]
		ECO.call("add_face", o, q[0], q[1], q[2], q[3], 0)
	for k in 6:
		face.call([lo[k], lo[(k + 1) % 6], hi[(k + 1) % 6], hi[k]])
	for k in 3:
		face.call([hi[2 * k], hi[2 * k + 1], hi[(2 * k + 2) % 6], ti])
	var fa := PackedColorArray()
	fa.resize(ECO.call("face_count", o))
	fa.fill(Color(1, 0, 0))
	o["fa"] = fa
	return o
