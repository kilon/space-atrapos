class_name CosmosRocks
extends Node3D
## An asteroid field in the 3D game (Cosmos): a few hundred rocks in a loose
## flattened cloud - three lumpy rock meshes (spheres pushed about by noise),
## drawn as multimeshes (one draw each), tumbling in their shader by a clock
## set from here (`clock`), so the script knows each rock's turn: where a
## point on its surface is now (`surface_at` - the veins CosmosMining cuts).
## `rocks` keeps every rock's place and size (the ship bumps into them).
## Each rock is a mix of minerals with its ore in veins (Mining.generate, by
## the field's kind and the rock's size), made when first asked for
## (`state`); mined, a rock is carved: the first cut gives it a finer mesh
## of its own (built on a worker) and each vein worked becomes a pit that
## deepens and widens as its ore comes out, fractures and hacking at the bulk
## rock blast craters (`carve`); mined out it's gone - for good (kept in the
## save, craters and all: CosmosGame.extra "mined").

const MMC := preload("res://scripts/world/models/mm_compat.gd")   # (MultiMeshes with custom data in the web's renderer: white colours too)
const COUNT := 320
const SPREAD := 2600.0
const SHADER := preload("res://shaders/world/rock.gdshader")
const KINDS := ["iron", "iron", "titanium", "platinum"]
const TONES := {"iron": Color(0.42, 0.36, 0.31), "titanium": Color(0.46, 0.46, 0.47), "platinum": Color(0.5, 0.47, 0.4)}
const ORE_PER_M := 12.0          # ore units a metre of radius

## An asteroid's properties (AssetProps - Morpheas's Properties tab: _rock_mesh's `p`), each at a default that is
## the rock as the game makes it (the game passes none): the whole rock's shape and pose here, its body's surface
## (PARTS - an asteroid is one piece: its body).
const PROPS := [
	["Shape", [
		["squash", 1.0, 0.3, 2.0, "How tall the rock is (x its own): a flattened slab .. a tall lump."],
		["stretch", 1.0, 0.4, 3.0, "How long the rock is (x its own): a round lump .. a long shard."],
		["thickness", 1.0, 0.3, 2.0, "How thick it is front to back (x its own)."],
		["bend", 0.0, -0.8, 0.8, "The rock bent like a bean, its ends up (over 0) or down."],
		["twist", 0.0, -2.0, 2.0, "The rock twisted along its length (rad at its ends)."],
		["taper", 1.0, 0.2, 2.0, "One end thinner (under 1) or fatter (over 1) than the other."],
		["pinch", 0.0, -0.6, 0.7, "A waist pinched in round its middle (over 0) - two lobes stuck together - or a bulge (under 0)."],
		["shear", 0.0, -1.0, 1.0, "Its top slid along its length (m for every metre up)."],
		["skew", 0.0, -1.0, 1.0, "Its top slid sideways (m for every metre up)."],
		["flat_side", 0.0, 0.0, 0.8, "How much of its underside is sheared flat, a face split off a bigger rock."],
	]],
	["Pose", [
		["spin", 0.0, -180.0, 180.0, "The rock turned about its upright (degrees)."],
		["tilt", 0.0, -90.0, 90.0, "The rock tipped forward or back (degrees)."],
		["roll", 0.0, -90.0, 90.0, "The rock rolled to one side (degrees)."],
	]],
	["Mesh", [
		["segments", 20, 6, 48, "The sides round the rock's sphere: smooth, or faceted."],
		["rings", 10, 4, 24, "The rings from its top to its bottom."],
	]],
]

## Its parts (AssetParts): one piece of rock - its body (its surface's own properties).
const PARTS := [
	["body", "Body", "Asteroid bodies", [
		["Surface", [
			["rough", 1.0, 0.0, 2.2, "How lumpy the rock is (x its own)."],
			["grain", 1.0, 0.3, 3.0, "How fine its lumps are: many small ones (over 1) or a few broad ones (x their own)."],
			["grain_stretch", 1.0, 0.3, 3.0, "Its lumps drawn out up and down (under 1) or squeezed flat (over 1): strata."],
			["frequency", 1.0, 0.3, 3.0, "How fast its rock's noise changes over it (x its own)."],
			["octaves", 3, 1, 8, "How many layers of ever finer bumps its noise has."],
			["lacunarity", 2.0, 1.2, 4.0, "How much finer each layer of bumps is than the one before."],
			["gain", 0.5, 0.1, 0.9, "How strong each finer layer of bumps is against the one before."],
			["variant", 0, 0, 60, "Another rock of the same kind (its noise's seed moved on this many)."],
			["offset", 0.0, -3.0, 3.0, "Its noise sampled further along: another rock's lumps on the same shape."],
			["noise_type", 0, ["the design's own (smooth simplex)", "simplex", "perlin", "value", "cellular"], "The kind of noise its lumps come from."],
			["fractal", 0, ["the design's own (layered)", "ridged", "ping-pong"], "How its noise's layers are put together."],
			["ridged", 0.0, 0.0, 1.0, "Its lumps turned into sharp ridges and creases."],
			["billow", 0.0, 0.0, 1.0, "Its lumps turned into soft, billowing domes."],
			["asymmetry", 0.0, -1.0, 1.0, "One end rougher than the other (over 0: its far end)."],
		]],
		["Marks", [
			["craters", 0, 0, 12, "Big, shallow impact craters on it."],
			["pits", 0, 0, 30, "Small, deep pits all over it."],
			["knobs", 0, 0, 12, "Knobs of harder rock standing out of it."],
			["terraces", 0.0, 0.0, 1.0, "Its surface stepped in layers, as if built of strata."],
			["grit", 0.0, 0.0, 0.15, "Fine, sharp grit all over it."],
			["groove", 0.0, 0.0, 0.3, "A groove round its middle, worn by something that circled it."],
			["scrapes", 0, 0, 8, "Long scrapes along its top, gouged by another rock glancing off it."],
		]],
	]],
]

var rocks: Array = []           # [local position, radius] (the radius shrinks as it's mined; 0: gone)
var kind := "iron"
var key := ""                   # (the save's: system and field)
var clock := 0.0                # s: the tumble's clock (the shader's)
var _inst: Array = []           # per rock: [mesh kind, instance, axis, speed, basis (unscaled), first radius]
var _mms: Array = []            # the multimeshes
var _shape: Array = []          # per mesh kind: [FastNoiseLite, scale]
var _mat: ShaderMaterial
var _state := {}                # rock -> {comp, veins, ore_total, ore_left, scanned}
var _carved := {}               # rock -> {craters: [[centre (unit), radius, depth]], mm, mmi, task, arrays, dirty, t}
var _seeds: Array = []          # per mesh kind: its noise seed (the fine meshes')
const FINE := Vector2i(48, 24)  # a carved rock's mesh: segments, rings
const REBUILD := 0.15           # s: a carved rock's mesh rebuilt at most this often
const CRATERS := 48             # the most a rock keeps (the smallest merged away)


func setup(seed: int, noise: Texture3D, save_key := "") -> void:
	name = "Asteroids"
	key = save_key
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	kind = KINDS[rng.randi() % KINDS.size()]
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("noise_tex", noise)
	_mat.set_shader_parameter("tone", TONES[kind].lerp(Color(0.5, 0.42, 0.36), rng.randf() * 0.3))
	var kinds := 3
	var per: Array = []
	for k in kinds:
		per.append([])
	for i in COUNT:
		var r := pow(rng.randf(), 2.2) * 70.0 + 4.0
		var p := Vector3(rng.randfn(0.0, 1.0), rng.randfn(0.0, 0.25), rng.randfn(0.0, 1.0)) * SPREAD * 0.5
		rocks.append([p, r])
		var axis := Vector3(rng.randf(), rng.randf(), rng.randf())
		var w := rng.randf()
		var euler := Vector3(rng.randf(), rng.randf(), rng.randf())
		_inst.append([i % kinds, per[i % kinds].size(), axis, w, Basis.from_euler(euler * TAU), r])
		per[i % kinds].append(i)
	for k in kinds:
		_seeds.append(rng.randi())
	var all := _rock_meshes(_seeds)   # (ECurve cages: meshed side by side on workers)
	for k in kinds:
		var made: Array = all[k]
		_shape.append([made[1], made[2]])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		MMC.prep(mm)
		mm.mesh = made[0]
		mm.instance_count = per[k].size()
		for j in per[k].size():
			var i: int = per[k][j]
			var e: Array = _inst[i]
			mm.set_instance_transform(j, Transform3D((e[4] as Basis).scaled(Vector3.ONE * float(rocks[i][1])), rocks[i][0]))
			mm.set_instance_custom_data(j, Color(e[2].x, e[2].y, e[2].z, e[3]))
		MMC.white(mm)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _mat
		add_child(mmi)
		_mms.append(mm)
	_restore_mined()


## A ring's sector (CosmosRingFields: a ringed gas giant's ice, RingIceLook.build on a worker): its rocks, their
## multimeshes (MultiMeshes with their buffers in) and materials (per multimesh) given. Its metas: "ring" (true),
## "odd" ({rock: its own kind - another mineral's rock in the ice}), "mats", "reach" (m: what's near it).
func setup_ring(d: Dictionary) -> void:
	name = str(d.get("name", "RingIce"))
	key = str(d.get("key", ""))
	kind = "ice"
	rocks = d["rocks"]
	_inst = d["inst"]
	_shape = d["shape"]
	_seeds = d["seeds"]
	var mats: Array = d["mats"]
	_mat = mats[0]
	set_meta("ring", true)
	set_meta("odd", d.get("odd", {}))
	set_meta("mats", mats)
	set_meta("reach", float(d.get("reach", SPREAD * 2.5)))
	for k in (d["mms"] as Array).size():
		var mm: MultiMesh = d["mms"][k]
		_mms.append(mm)
		if mm.instance_count == 0:
			continue
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mats[mini(k, mats.size() - 1)]
		add_child(mmi)
	_restore_mined()


## Rocks mined before (the save): their size, or gone.
func _restore_mined() -> void:
	var mined: Dictionary = CosmosGame.extra.get("mined", {}).get(key, {}) if key != "" else {}
	for s in mined:
		var i := int(s)
		if i >= 0 and i < rocks.size():
			var cr: Array = mined[s].get("craters", [])
			if not cr.is_empty() and float(mined[s].get("left", 1.0)) > 0.0:
				_carved[i] = {"craters": cr.map(func(c): return [Vector3(c[0], c[1], c[2]), float(c[3]), float(c[4])]), "task": -1, "dirty": true, "t": 0.0}
			_size(i, float(mined[s].get("left", 1.0)))


func _process(delta: float) -> void:
	clock = fmod(Time.get_ticks_msec() / 1000.0, 3600.0)
	_mat.set_shader_parameter("clock", clock)
	for m: ShaderMaterial in get_meta("mats", []):   # (a ring's: its odd rocks' too)
		m.set_shader_parameter("clock", clock)
	for i in _carved:
		_carve_step(i, delta)


func _exit_tree() -> void:
	for i in _carved:
		if int(_carved[i]["task"]) != -1:
			WorkerThreadPool.wait_for_task_completion(_carved[i]["task"])
			_carved[i]["task"] = -1


## A field's rock: _rock_mesh with the recipes registered as layers of "rock" applied (Recipes - none: the
## same rock; one: its parts merged into the rock's one mesh, all drawn with the rock's shader).
static func rock_mesh(seed: int) -> Array:
	if not Recipes.has_layers("rock"):
		return _rock_mesh(seed)
	return _rock_mesh(seed, true)


## rock_mesh of each seed (ECurve cages - nature_ec: a worker each, waited for; else one by one, as ever).
static func _rock_meshes(seeds: Array) -> Array:
	var out: Array = []
	out.resize(seeds.size())
	var one := func(i: int) -> void:
		out[i] = rock_mesh(int(seeds[i]))
	if _ec_on() and seeds.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, seeds.size(), -1, false, "rock cages"))
	else:
		for i in seeds.size():
			one.call(i)
	return out


## A lumpy unit rock: a sphere's vertices pushed in and out by noise -
## [mesh, its noise, its scale] (the surface's radius: _radius()). `p`: its properties (AssetProps.values -
## none: as the game makes it - Morpheas's; a field's rocks are carved by their noise and scale alone).
static func _rock_mesh(seed: int, layered := false, p := {}) -> Array:
	if _ec_on():   # (an ECurve quad cage - nature_ec.gd, switched by its Engine meta "nature_ec")
		return _ec_rock(seed, p)
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = int(p.get("segments", 20))
	s.rings = int(p.get("rings", 10))
	var arr := s.get_mesh_arrays()
	var n := FastNoiseLite.new()
	n.seed = seed + int(p.get("variant", 0))
	n.frequency = 0.9 * float(p.get("frequency", 1.0))
	n.fractal_octaves = int(p.get("octaves", 3))
	var sc := Vector3(1.0, 0.75 + 0.2 * (seed % 3) / 2.0, 0.9)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if p.is_empty():
		for i in verts.size():
			var d := verts[i].normalized()
			verts[i] = d * (1.0 + n.get_noise_3dv(d * 1.3) * 0.45) * sc
	else:
		_rock_shaped(verts, n, sc, seed, p)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = null
	arr[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	if layered:   # (a generator layer's steps on it: Recipes)
		var la := Recipes.apply_merged("rock", st.commit_to_arrays(), seed, "Rock", "rock")
		st = SurfaceTool.new()
		st.create_from_arrays(la)
		if la[Mesh.ARRAY_NORMAL] == null:
			st.generate_normals()
	return [LodKit.commit(st), n, sc]   # (with its levels of detail - LodKit)


## (Morpheas) A rock's sphere `verts` pushed about by its noise `n` and shaped by its properties `p` (_rock_mesh).
static func _rock_shaped(verts: PackedVector3Array, n: FastNoiseLite, sc: Vector3, seed: int, p: Dictionary) -> void:
	var g := func(k: String, d: float) -> float: return float(p.get(k, d))
	var lac := float(p.get("lacunarity", 2.0))
	if lac != n.fractal_lacunarity:
		n.fractal_lacunarity = lac
	var gain := float(p.get("gain", 0.5))
	if gain != n.fractal_gain:
		n.fractal_gain = gain
	var nt := int(p.get("noise_type", 0))
	if nt > 0:
		n.noise_type = [FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.TYPE_SIMPLEX, FastNoiseLite.TYPE_PERLIN, FastNoiseLite.TYPE_VALUE, FastNoiseLite.TYPE_CELLULAR][nt]
	var ft := int(p.get("fractal", 0))
	if ft > 0:
		n.fractal_type = [FastNoiseLite.FRACTAL_FBM, FastNoiseLite.FRACTAL_RIDGED, FastNoiseLite.FRACTAL_PING_PONG][ft]
	var grain := 1.3 * float(g.call("grain", 1.0))
	var gs := float(g.call("grain_stretch", 1.0))
	var off := float(g.call("offset", 0.0))
	var amp := 0.45 * float(g.call("rough", 1.0))
	var ridged := float(g.call("ridged", 0.0))
	var billow := float(g.call("billow", 0.0))
	var asym := float(g.call("asymmetry", 0.0))
	var k := sc * Vector3(float(g.call("stretch", 1.0)), float(g.call("squash", 1.0)), float(g.call("thickness", 1.0)))
	var grit := float(g.call("grit", 0.0))
	var gn: FastNoiseLite = null
	if grit > 0.0:
		gn = FastNoiseLite.new()
		gn.seed = seed + 101
		gn.frequency = 9.0
	var terr := float(g.call("terraces", 0.0))
	var groove := float(g.call("groove", 0.0))
	# (its marks: craters dug in, pits, knobs standing out - [centre, radius, depth (under 0: a knob)])
	var marks: Array = []
	var mr := RandomNumberGenerator.new()
	mr.seed = seed * 17 + 3
	var scrapes: Array = []   # (each [its line across the top, depth])
	for i in int(p.get("scrapes", 0)):
		scrapes.append([mr.randf_range(-0.6, 0.6), mr.randf_range(0.04, 0.08)])
	for e in [["craters", 0.45, 0.6, 0.16], ["pits", 0.12, 0.2, 0.12], ["knobs", 0.2, 0.32, -0.14]]:
		for i in int(p.get(e[0], 0)):
			var dir := Vector3(mr.randf_range(-1, 1), mr.randf_range(-1, 1), mr.randf_range(-1, 1)).normalized()
			marks.append([dir, mr.randf_range(e[1], e[2]), float(e[3]) * mr.randf_range(0.7, 1.2)])
	for i in verts.size():
		var d := verts[i].normalized()
		var at := d * grain
		if gs != 1.0:
			at.y *= gs
		if off != 0.0:
			at += Vector3(off, off * 0.7, -off * 0.4)
		var nv := n.get_noise_3dv(at)
		if ridged > 0.0:
			nv = lerpf(nv, 0.6 - 2.0 * absf(nv), ridged)
		if billow > 0.0:
			nv = lerpf(nv, 2.0 * absf(nv) - 0.4, billow)
		var a := amp
		if asym != 0.0:
			a *= maxf(1.0 + asym * d.x, 0.0)
		var r := 1.0 + nv * a
		if gn:
			r += grit * gn.get_noise_3dv(d)
		if terr > 0.0:
			r = lerpf(r, round(r * 7.0) / 7.0, terr)
		if groove > 0.0:
			r -= groove * exp(-pow(d.y / 0.14, 2.0))
		for sk: Array in scrapes:
			if d.y > 0.0:
				r -= float(sk[1]) * exp(-pow((d.z - float(sk[0])) / 0.05, 2.0)) * smoothstep(0.0, 0.3, d.y)
		for m: Array in marks:
			var dd := d.distance_to(m[0])
			if dd < float(m[1]):
				var f := 1.0 - dd / float(m[1])
				r -= float(m[2]) * f * f * (3.0 - 2.0 * f)
		verts[i] = _rock_posed(d * r * k, sc * k, p)


## A rock's point `v` bent, twisted, tapered and posed by the whole rock's properties (`sk` its scale).
static func _rock_posed(v: Vector3, sk: Vector3, p: Dictionary) -> Vector3:
	var u := clampf(v.x / maxf(sk.x, 0.01), -1.5, 1.5)   # (along its length, -1 .. 1)
	var taper := float(p.get("taper", 1.0))
	if taper != 1.0:
		var t := lerpf(1.0, taper, (u + 1.0) * 0.5)
		v.y *= t
		v.z *= t
	var pinch := float(p.get("pinch", 0.0))
	if pinch != 0.0:
		var w := 1.0 - pinch * exp(-u * u * 6.0)
		v.y *= w
		v.z *= w
	var flat := float(p.get("flat_side", 0.0))
	if flat > 0.0:
		v.y = maxf(v.y, -sk.y * (1.0 - flat))
	var tw := float(p.get("twist", 0.0)) * u
	if tw != 0.0:
		v = Vector3(v.x, v.y * cos(tw) - v.z * sin(tw), v.y * sin(tw) + v.z * cos(tw))
	var bend := float(p.get("bend", 0.0))
	if bend != 0.0:
		v.y += bend * u * u * sk.x
	var shear := float(p.get("shear", 0.0))
	if shear != 0.0:
		v.x += shear * v.y
	var skew := float(p.get("skew", 0.0))
	if skew != 0.0:
		v.z += skew * v.y
	var spin := float(p.get("spin", 0.0))
	var tilt := float(p.get("tilt", 0.0))
	var roll := float(p.get("roll", 0.0))
	if spin != 0.0 or tilt != 0.0 or roll != 0.0:
		v = Basis.from_euler(Vector3(deg_to_rad(tilt), deg_to_rad(spin), deg_to_rad(roll))) * v
	return v


# --- As an ECurve quad cage (track D5: nature_ec.gd; off till approved) ---------------------

static func _ec_on() -> bool:
	return (load("res://scripts/world/models/nature_ec.gd") as GDScript).call("on")


## (Any thread) The rock as a quad cage: a rhombic dodecahedron's faces cut 2 x 2, every point on the rock's surface
## (its noise and scale, as _rock_mesh's sphere; `p` its properties - _rock_shaped), level 1 - its edges Beziers through
## the surface, so the level's grid samples it as the old sphere did; its level LOD the cage. [mesh (meta "ec_model": the
## ECM), its noise, its scale] - as _rock_mesh.
static func _ec_rock(seed: int, p := {}) -> Array:
	var N: GDScript = load("res://scripts/world/models/nature_ec.gd")
	var n := FastNoiseLite.new()
	n.seed = seed + int(p.get("variant", 0))
	n.frequency = 0.9 * float(p.get("frequency", 1.0))
	n.fractal_octaves = int(p.get("octaves", 3))
	var sc := Vector3(1.0, 0.75 + 0.2 * (seed % 3) / 2.0, 0.9)
	var k: int = N.ROCK_K if p.is_empty() else clampi(roundi(float(p.get("segments", 20)) / 10.0), 1, 4)
	var eval := func(dirs: PackedVector3Array) -> PackedVector3Array:
		var v := dirs.duplicate()
		if p.is_empty():
			for i in v.size():
				v[i] = v[i] * (1.0 + n.get_noise_3dv(v[i] * 1.3) * 0.45) * sc
		else:
			_rock_shaped(v, n, sc, seed, p)
		return v
	var o: Dictionary = N.sphere_cage("body/rock", N.ROCK_BASE, k, N.ROCK_LEVEL, eval)
	var made: Array = N.mesh(o)
	var m: ArrayMesh = made[0]
	m.set_meta("ec_model", N.model("rock", [o], "rock"))
	return [m, n, sc]


## (Worker) A carved rock as a quad cage (as _fine_arrays: the rock's noise out, its craters in): {arrays, lods, format}.
static func _ec_carved(seed: int, sc: Vector3, craters: Array) -> Dictionary:
	var N: GDScript = load("res://scripts/world/models/nature_ec.gd")
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.9
	n.fractal_octaves = 3
	var rough := FastNoiseLite.new()
	rough.seed = seed + 1
	rough.frequency = 1.0
	var eval := func(dirs: PackedVector3Array) -> PackedVector3Array:
		var v := dirs.duplicate()
		for i in v.size():
			v[i] = _dent(v[i] * (1.0 + n.get_noise_3dv(v[i] * 1.3) * 0.45) * sc, craters, rough)
		return v
	var o: Dictionary = N.sphere_cage("body/carved", N.ROCK_BASE, N.CARVED_K, N.ROCK_LEVEL, eval)
	var r: Dictionary = (load("res://scripts/world/ecurve/ec_mesher.gd") as GDScript).call("mesh_object", o)
	var s: Dictionary = r["surfaces"][0]
	return {"arrays": s["arrays"], "lods": s["lods"], "format": s["format"]}


# --- Where things are on a rock (its tumble) ---------------------------------------------

## Rock `i`'s turn now: the shader's rotation (about its axis, by the clock).
func _turn(i: int) -> Basis:
	var e: Array = _inst[i]
	var k: Vector3 = ((e[2] as Vector3) * 2.0 - Vector3.ONE + Vector3(0.001, 0.001, 0.001)).normalized()
	return Basis(k, clock * (float(e[3]) - 0.5) * 0.6)


## The point of rock `i`'s surface in its mesh's direction `d` (unit), in the field's space.
func surface_at(i: int, d: Vector3) -> Vector3:
	var e: Array = _inst[i]
	var sh: Array = _shape[e[0]]
	var p: Vector3 = d * (1.0 + (sh[0] as FastNoiseLite).get_noise_3dv(d * 1.3) * 0.45) * (sh[1] as Vector3)
	if _carved.has(i):
		p = _dent(p, _carved[i]["craters"], null)
	return rocks[i][0] + (e[4] as Basis).scaled(Vector3.ONE * _shown_r(i)) * (_turn(i) * p)


## A point of the field (local) on rock `i`, in its unit mesh's space (unturned).
func to_unit(i: int, p: Vector3) -> Vector3:
	var e: Array = _inst[i]
	var b := (e[4] as Basis).scaled(Vector3.ONE * maxf(_shown_r(i), 0.0001))
	return _turn(i).inverse() * (b.inverse() * (p - rocks[i][0]))


## The unit mesh's surface point in the direction `d` (uncarved).
func unit_surface(i: int, d: Vector3) -> Vector3:
	var sh: Array = _shape[_inst[i][0]]
	return d * (1.0 + (sh[0] as FastNoiseLite).get_noise_3dv(d * 1.3) * 0.45) * (sh[1] as Vector3)


## A vein's place on rock `i` (its angle round and its height: Mining's a / d).
func vein_at(i: int, v: Dictionary) -> Vector3:
	return to_global(surface_at(i, vein_dir(v)))


## A vein's direction on its rock (unit space).
static func vein_dir(v: Dictionary) -> Vector3:
	var a := float(v["a"])
	return Vector3(cos(a), (float(v["d"]) - 0.53) * 1.6, sin(a)).normalized()


# --- Carving ------------------------------------------------------------------------------

## Rock `i`'s radius as drawn (a carved rock barely shrinks: its pits show what's gone).
func _shown_r(i: int) -> float:
	var r: float = rocks[i][1]
	if r <= 0.0 or not _carved.has(i):
		return r
	var r0: float = _inst[i][5]
	var left := clampf((r / r0 - 0.45) / 0.55, 0.0, 1.0)
	return r0 * (0.82 + 0.18 * left)


## A point `p` (unit space) pushed in by the craters: each a bowl round its
## centre, `depth` deep at the middle, rough (`rough`: a noise, or null).
static func _dent(p: Vector3, craters: Array, rough: FastNoiseLite) -> Vector3:
	for c in craters:
		var cc: Vector3 = c[0]
		var R: float = c[1]
		var d2 := p.distance_squared_to(cc)
		if d2 >= R * R:
			continue
		var f := 1.0 - d2 / (R * R)
		var k := f * f * (3.0 - 2.0 * f)   # (a bowl, its rim smooth)
		var dep: float = c[2]
		if rough:
			dep *= 0.8 + 0.4 * (rough.get_noise_3dv(p * 7.0) * 0.5 + 0.5)
		p -= cc.normalized() * dep * k
	return p


## Carve rock `i`: a crater at `at` (unit space, on its surface) `radius`
## wide, `depth` deep (unit); `key` >= 0 names a crater that grows (a vein's
## pit: the same key again replaces it), -1 a new one (or merged into one close by).
func carve(i: int, at: Vector3, radius: float, depth: float, key := -1) -> void:
	if not _carved.has(i):
		_carved[i] = {"craters": [], "task": -1, "dirty": true, "t": REBUILD}
	var cs: Array = _carved[i]["craters"]
	var done := false
	if key >= 0:
		for c in cs:
			if c.size() > 3 and int(c[3]) == key:
				c[0] = at
				c[1] = maxf(float(c[1]), radius)
				c[2] = maxf(float(c[2]), depth)
				done = true
				break
	else:
		for c in cs:
			if c.size() <= 3 and (c[0] as Vector3).distance_to(at) < float(c[1]) * 0.35:
				c[1] = maxf(float(c[1]), radius)
				c[2] = minf(float(c[2]) + depth * 0.5, 0.7)
				done = true
				break
	if not done:
		cs.append([at, radius, depth] + ([key] if key >= 0 else []))
		if cs.size() > CRATERS:
			var least := 0
			for k in cs.size():
				if float(cs[k][1]) * float(cs[k][2]) < float(cs[least][1]) * float(cs[least][2]) and cs[k].size() <= 3:
					least = k
			cs.remove_at(least)
	_carved[i]["dirty"] = true


## A carved rock's mesh: rebuilt on a worker when its craters change (at most
## every REBUILD s), swapped in when done; drawn as a multimesh of one (its
## tumble: the same shader, the same custom data).
func _carve_step(i: int, delta: float) -> void:
	var c: Dictionary = _carved[i]
	c["t"] = float(c["t"]) + delta
	if int(c["task"]) != -1:
		if not WorkerThreadPool.is_task_completed(c["task"]):
			return
		WorkerThreadPool.wait_for_task_completion(c["task"])
		c["task"] = -1
		var m := ArrayMesh.new()
		var made: Variant = c["out"][0]
		if made is Dictionary:   # (an ECurve cage's: its level LODs with it - _ec_carved)
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made["arrays"], [], made["lods"], int(made["format"]))
		else:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
			LodKit.later(m, [made])   # (its levels of detail - LodKit)
		c.erase("out")
		if not c.has("mm"):
			var e: Array = _inst[i]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			MMC.prep(mm)
			mm.mesh = m
			mm.instance_count = 1
			mm.set_instance_custom_data(0, Color(e[2].x, e[2].y, e[2].z, e[3]))
			MMC.white(mm)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			var mats: Array = get_meta("mats", [])
			mmi.material_override = mats[mini(int(e[0]), mats.size() - 1)] if not mats.is_empty() else _mat
			add_child(mmi)
			c["mm"] = mm
			c["mmi"] = mmi
			_size(i, _left(i))
		else:
			(c["mm"] as MultiMesh).mesh = m
	if c["dirty"] and int(c["task"]) == -1 and float(c["t"]) >= REBUILD:
		c["dirty"] = false
		c["t"] = 0.0
		var craters: Array = (c["craters"] as Array).duplicate(true)
		var sd: int = _seeds[_inst[i][0]]
		var sc: Vector3 = _shape[_inst[i][0]][1]
		var out := []   # (the worker's result: only it touches this till it's done)
		c["out"] = out
		c["task"] = WorkerThreadPool.add_task(func(): out.append(_fine_arrays(sd, sc, craters)), true, "carved rock")


## (Worker) A carved rock's mesh arrays: the fine sphere pushed out by the
## rock's noise (as _rock_mesh), in by its craters; normals from its faces.
static func _fine_arrays(seed: int, sc: Vector3, craters: Array) -> Variant:
	if _ec_on():
		return _ec_carved(seed, sc, craters)
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.9
	n.fractal_octaves = 3
	var rough := FastNoiseLite.new()
	rough.seed = seed + 1
	rough.frequency = 1.0
	var segs := FINE.x
	var rings := FINE.y
	var verts := PackedVector3Array()
	for r in rings + 1:
		var th := PI * r / rings
		for g in segs + 1:
			var ph := TAU * g / segs
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var p := d * (1.0 + n.get_noise_3dv(d * 1.3) * 0.45) * sc
			verts.append(_dent(p, craters, rough))
	var idx := PackedInt32Array()
	for r in rings:
		for g in segs:
			var a := r * (segs + 1) + g
			var b := a + segs + 1
			idx.append_array([a, a + 1, b, a + 1, b + 1, b])
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for t in range(0, idx.size(), 3):
		var fn := (verts[idx[t + 2]] - verts[idx[t]]).cross(verts[idx[t + 1]] - verts[idx[t]])
		for q in 3:
			norms[idx[t + q]] += fn
	# (the seam: its two columns share their normals; the poles one)
	for r in rings + 1:
		var a := r * (segs + 1)
		var s2 := norms[a] + norms[a + segs]
		norms[a] = s2
		norms[a + segs] = s2
	for k in norms.size():
		norms[k] = norms[k].normalized() if norms[k].length_squared() > 0.0 else verts[k].normalized()
	for r in [0, rings]:
		var s3 := Vector3.ZERO
		for g in segs + 1:
			s3 += norms[r * (segs + 1) + g]
		for g in segs + 1:
			norms[r * (segs + 1) + g] = s3.normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


func _left(i: int) -> float:
	var r: float = rocks[i][1]
	return 0.0 if r <= 0.0 else clampf((r / float(_inst[i][5]) - 0.45) / 0.55, 0.0, 1.0)


# --- Its ore ------------------------------------------------------------------------------

## Rock `i`'s ore and veins (made the first time; what's been cut, from the save).
func state(i: int) -> Dictionary:
	if _state.has(i):
		return _state[i]
	var r0: float = _inst[i][5]
	var total := int(r0 * ORE_PER_M)
	var g := Mining.generate(rock_kind(i), r0, total, hash(key) + i)
	var st := {"comp": g["comp"], "veins": g["veins"], "ore_total": total, "ore_left": total, "scanned": false, "dmg": 0.0}
	var saved: Dictionary = CosmosGame.extra.get("mined", {}).get(key, {}).get(str(i), {})
	if not saved.is_empty():
		st["scanned"] = bool(saved.get("scanned", false))
		var left: Array = saved.get("veins", [])
		for k in mini(left.size(), st["veins"].size()):
			st["veins"][k]["units"] = int(left[k])
		st["ore_left"] = int(saved.get("ore", total))
	_state[i] = st
	return st


## Rock `i`'s kind (its minerals' mix: Mining.COMPOSITION) - the field's, or its own (a ring's odd rocks).
func rock_kind(i: int) -> String:
	return str((get_meta("odd", {}) as Dictionary).get(i, kind))


## Rock `i` after mining: its size by the ore left, kept in the save; gone when mined out.
func mined(i: int) -> void:
	var st := state(i)
	var left := float(st["ore_left"]) / maxf(1.0, float(st["ore_total"]))
	if st["ore_left"] <= 0 or (st["scanned"] and st["veins"].all(func(v): return int(v["units"]) <= 0)):
		left = 0.0
		st["ore_left"] = 0
	_size(i, left)
	if key == "":
		return
	var all: Dictionary = CosmosGame.extra.get("mined", {})
	var mine: Dictionary = all.get(key, {})
	mine[str(i)] = {"left": left, "ore": int(st["ore_left"]), "scanned": st["scanned"], "veins": st["veins"].map(func(v): return int(v["units"]))}
	if _carved.has(i) and left > 0.0:
		mine[str(i)]["craters"] = (_carved[i]["craters"] as Array).map(func(c): return [snappedf(c[0].x, 0.001), snappedf(c[0].y, 0.001), snappedf(c[0].z, 0.001), snappedf(c[1], 0.001), snappedf(c[2], 0.001)])
	all[key] = mine
	CosmosGame.extra["mined"] = all


func _size(i: int, left: float) -> void:
	var e: Array = _inst[i]
	var r: float = 0.0 if left <= 0.0 else float(e[5]) * (0.45 + 0.55 * left)
	rocks[i][1] = r
	var gone := Transform3D(Basis().scaled(Vector3.ONE * 0.0001), rocks[i][0])
	var b: Basis = (e[4] as Basis).scaled(Vector3.ONE * maxf(_shown_r(i), 0.0001))
	var c: Dictionary = _carved.get(i, {})
	if c.has("mm"):
		# (carved: its own mesh shows, the shared one's instance hidden)
		(_mms[e[0]] as MultiMesh).set_instance_transform(e[1], gone)
		(c["mm"] as MultiMesh).set_instance_transform(0, Transform3D(b, rocks[i][0]) if r > 0.0 else gone)
		if r <= 0.0:
			if int(c["task"]) != -1:
				WorkerThreadPool.wait_for_task_completion(c["task"])
			(c["mmi"] as Node).queue_free()
			_carved.erase(i)
		return
	if r <= 0.0:
		_carved.erase(i)
	(_mms[e[0]] as MultiMesh).set_instance_transform(e[1], Transform3D(b, rocks[i][0]) if r > 0.0 else gone)


## The rock a line from `o` along `dir` meets first within `reach` (global): [rock, distance] or [].
func ray(o: Vector3, dir: Vector3, reach: float) -> Array:
	var lo := to_local(o)
	var ld := (global_basis.inverse() * dir).normalized()
	var best := -1
	var bt := reach
	for i in rocks.size():
		var r: float = rocks[i][1] * 0.85
		if r <= 0.0:
			continue
		var oc: Vector3 = lo - rocks[i][0]
		var b := oc.dot(ld)
		var c := oc.dot(oc) - r * r
		var disc := b * b - c
		if disc < 0.0:
			continue
		var t := -b - sqrt(disc)
		if t > 0.0 and t < bt:
			bt = t
			best = i
	return [] if best < 0 else [best, bt]
