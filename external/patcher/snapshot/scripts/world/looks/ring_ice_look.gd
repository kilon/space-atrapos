class_name RingIceLook
extends RefCounted
## A ringed gas giant's rings up close: full of small ice asteroids (CosmosRingFields streams them round you).
## The ring (ring_inner .. ring_outer x the giant's radius, in its equator's plane) is cut into sectors - bands
## out from the giant, each cut into cells round it about SECTOR m long - and each sector is a CosmosRocks field
## of COUNT rocks scattered evenly through its cell (so the cells tile into one ring), thin up and down, most of
## them small, now and then a big one. They're ice (Mining.COMPOSITION "ice": ring ice, a little sulphur, salt,
## obsidian); rarely (ODD_SHARE) one is a rock of another kind - iron, titanium or platinum - and darker.
## Their rock meshes: three lumpy rocks shared by every ring (made once, on a worker), drawn in rock.gdshader
## with the ice's tone, smoother and frosted. All of it pure data: built on a worker (`build`).
## Edited live in Morpheas (Rocks > Ring ice).

const SECTOR := 2000.0          # m: a sector's length round the ring (and the most its band is across)
const THICK := 60.0             # m: the rocks' spread up and down out of the ring's plane (1 sigma)
const COUNT := 220              # rocks a sector (x the ring's density)
const SIZE := Vector2(1.5, 18.0)   # m: the rocks' radius, the smallest .. the biggest more
const SIZE_POW := 2.6           # how much the small ones outnumber the big ones
const ODD_SHARE := 0.05         # of the rocks: another kind's (another mineral's) rock in the ice
const ODD_KINDS := ["iron", "iron", "titanium", "platinum"]
const ICE_TONE := Color(0.8, 0.86, 0.93)
const ICE_ROUGH := 0.5          # (rock.gdshader: rough 0.95 for stone)
const ICE_FROST := 1.0          # the frost's share of its shading (rock.gdshader)
const ODD_TONE := Color(0.44, 0.39, 0.35)
const MESHES := 3               # ice rock meshes (each sector's 4th multimesh: the odd rocks, on the first mesh)
const MESH_SEED := 9411


## The sectors of a ring from `inner` to `outer` (m) near `q` (the ring's own frame: its plane y = 0) within
## `near` m: [{k (band), j (cell), c (its middle, the ring's frame), theta, width (across the band), length}].
static func cells_near(inner: float, outer: float, q: Vector3, near: float) -> Array:
	var out: Array = []
	var nr := maxi(1, ceili((outer - inner) / SECTOR))
	var dr := (outer - inner) / nr
	var r := Vector2(q.x, q.z).length()
	var th := fposmod(atan2(q.z, q.x), TAU)
	for k in nr:
		var rm := inner + (k + 0.5) * dr
		if absf(rm - r) > near + dr:
			continue
		var nj := maxi(6, roundi(TAU * rm / SECTOR))
		var step := TAU / nj
		var j0 := floori(th / step)
		var reach := ceili(near / (step * rm)) + 1
		var seen := {}
		for dj in range(-reach, reach + 1):
			var j := posmod(j0 + dj, nj)
			if seen.has(j):
				continue
			seen[j] = true
			var tc := (j + 0.5) * step
			var c := Vector3(cos(tc) * rm, 0.0, sin(tc) * rm)
			if c.distance_to(q) < near:
				out.append({"k": k, "j": j, "c": c, "theta": tc, "width": dr, "length": step * rm})
	return out


## (Worker) The three ice rock meshes, shared by every ring: [[mesh, noise, scale, seed]...] (CosmosRocks.rock_mesh - as
## ECurve quad cages when nature_ec.gd is on: CosmosRocks._ec_rock).
static func meshes() -> Array:
	var out: Array = []
	var seeds: Array = []
	for k in MESHES:
		seeds.append(MESH_SEED + k * 131)
	var all: Array = CosmosRocks._rock_meshes(seeds)   # (as ECurve cages - nature_ec.gd, when on - side by side)
	for k in MESHES:
		var made: Array = all[k]
		out.append([made[0], made[1], made[2], seeds[k]])
	return out


## (Worker) A sector's rocks from `seed`: params {frame (Basis: the sector's axes - x out from the giant, y up out
## of the ring, z round it - in the world's), width, length (m), density (x COUNT), odd_share}.
## {rocks: [[place (world-aligned, from its middle), radius]], inst: CosmosRocks._inst rows, odd: {rock: kind},
## buffers: per multimesh (MESHES of ice + 1 of odd rocks) its MultiMesh buffer (transform + custom), counts}.
static func build(seed: int, params: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var fr: Basis = params.get("frame", Basis.IDENTITY)
	var w := float(params.get("width", SECTOR))
	var l := float(params.get("length", SECTOR))
	var n := maxi(1, roundi(COUNT * float(params.get("density", 1.0))))
	var odd_share := float(params.get("odd_share", ODD_SHARE))
	var rocks: Array = []
	var inst: Array = []
	var odd := {}
	var per: Array = []
	for k in MESHES + 1:
		per.append([])
	for i in n:
		var p := Vector3(rng.randf_range(-0.5, 0.5) * w, clampf(rng.randfn(0.0, 1.0), -2.5, 2.5) * THICK, rng.randf_range(-0.5, 0.5) * l)
		var r := SIZE.x + pow(rng.randf(), SIZE_POW) * (SIZE.y - SIZE.x)
		var mk := i % MESHES
		if rng.randf() < odd_share:
			odd[i] = ODD_KINDS[rng.randi() % ODD_KINDS.size()]
			mk = MESHES
		rocks.append([fr * p, r])
		var axis := Vector3(rng.randf(), rng.randf(), rng.randf())
		var spin := rng.randf()
		var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		inst.append([mk, per[mk].size(), axis, spin, b, r])
		per[mk].append(i)
	var bufs: Array = []
	for k in MESHES + 1:
		var buf := PackedFloat32Array()
		buf.resize(per[k].size() * 16)
		for j in per[k].size():
			var i: int = per[k][j]
			var e: Array = inst[i]
			var bs: Basis = (e[4] as Basis).scaled(Vector3.ONE * float(rocks[i][1]))
			var o: Vector3 = rocks[i][0]
			var a: Vector3 = e[2]
			var v := [bs.x.x, bs.y.x, bs.z.x, o.x, bs.x.y, bs.y.y, bs.z.y, o.y, bs.x.z, bs.y.z, bs.z.z, o.z, a.x, a.y, a.z, float(e[3])]
			for m in 16:
				buf[j * 16 + m] = v[m]
		bufs.append(buf)
	return {"rocks": rocks, "inst": inst, "odd": odd, "buffers": bufs, "counts": per.map(func(x): return x.size())}


## The ice's material (odd: the odd rocks' - another kind's stone), on the rocks' shader.
static func material(noise: Texture3D, odd := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CosmosRocks.SHADER
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("tone", ODD_TONE if odd else ICE_TONE)
	m.set_shader_parameter("rough", 0.95 if odd else ICE_ROUGH)
	m.set_shader_parameter("frost", 0.0 if odd else ICE_FROST)
	return m
