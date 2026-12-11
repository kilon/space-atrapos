extends RefCounted
## The glow-worms of the Labyrinth's great cavern: hundreds on its roof, each a pale glowing larva against the rock, and
## from each a thread of glowing silk hung straight down, beaded with drops of light - the longest to half the cavern's
## height - and their light on the roof (a few soft lights in among them). `plan` (a worker: where each one is, found on
## the rock itself) then `build` (the nodes). CosmosVoxels makes them with its props. A script of its own, no class
## name: loaded by path.

const WORMS := 520             # on the roof
const BEADS := 9               # drops of light down a thread
const WORM_LEN := 0.32         # m
const WORM_R := 0.045
const THREAD_R := 0.009
const BEAD_R := 0.028
const LIGHTS := 7
const SEEN := 300.0            # m: drawn within this
const GLOW := Color(0.32, 0.92, 1.0)
## The ECurve cages (track D6; creature_ec.gd - off unless its Engine meta "creature_ec" says so).
const CEC := preload("res://scripts/world/life/creature_ec.gd")
const MIN_HANG := 1.5          # m: the shortest thread


## (Worker) Where they hang: {worms, threads, beads: MultiMesh buffers (planet-local), lights: their places, aabb}.
## `H`: the cavern's hall (PlanetCaves - d, way, side, hf, xc, rh, rv, mid, face), `cv` its caves (the rock found
## by its field), `R` the world's radius.
static func plan(cv: PlanetCaves, H: Dictionary, R: float, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 13 + 5
	var d: Vector3 = H["d"]
	var way: Vector3 = H["way"]
	var side: Vector3 = H["side"]
	var hf: float = H["hf"]
	var xc: float = H["xc"]
	var rh: float = H["rh"]
	var rv: float = H["rv"]
	var mid: float = H["mid"]
	var face: float = H["face"]
	var half := hf + (mid + rv) * 0.5   # (half the cavern's height: the longest threads' ends)
	var worms := PackedFloat32Array()
	var threads := PackedFloat32Array()
	var beads := PackedFloat32Array()
	var worms_c := PackedFloat32Array()    # (per instance, 4 floats: INSTANCE_CUSTOM for glowworm.gdshader - x how far down its thread, y its worm's phase, z its thread's length)
	var threads_c := PackedFloat32Array()
	var beads_c := PackedFloat32Array()
	var lights: Array = []
	var lo := Vector3.ONE * INF
	var hi := -Vector3.ONE * INF
	var tries := 0
	var n := 0
	while n < WORMS and tries < WORMS * 4:
		tries += 1
		var a := rng.randf() * TAU
		var q := sqrt(rng.randf()) * 0.9
		var x := xc + cos(a) * q * rh
		var s := sin(a) * q * rh
		if x < face + 12.0:
			continue   # (none over its mouth: open sky there)
		var dir := (d * R + way * x + side * s).normalized()
		var alt := hf + mid + rv * sqrt(maxf(1.0 - q * q, 0.0))
		var p := dir * (R + alt - 4.0)
		var f := cv.air(p)
		if f < 0.5:
			continue   # (in a stalactite, a column: not under the roof)
		var ok := false
		for k in 14:   # (up to the rock: the field's distance to its wall, stepped)
			var step := clampf(f * 0.85, 0.08, 6.0)
			p += dir * step
			f = cv.air(p)
			if f < 0.05:
				ok = true
				break
		if not ok or p.length() - R - half < MIN_HANG + 1.0:
			continue
		var top := p - dir * 0.08
		var b := _frame(dir, rng.randf() * TAU)
		worms.append_array(_xf(b, top - dir * WORM_R))
		var phase := rng.randf()
		var across := b.y.cross(dir)   # (a thread's frame: its axis down the way it hangs)
		var room := top.length() - R - half
		var len := maxf(MIN_HANG, room * pow(rng.randf(), 0.7))
		var mid_t := top - dir * (len * 0.5 + WORM_R)
		threads.append_array(_xf(Basis(b.y, dir * len, across), mid_t))
		worms_c.append_array(PackedFloat32Array([0.0, phase, len, 0.0]))
		threads_c.append_array(PackedFloat32Array([0.0, phase, len, 0.0]))
		var nb := int(clampf(len / 1.2, 2.0, float(BEADS)))
		for j in nb:
			var t := (float(j) + rng.randf_range(0.2, 0.8)) / float(nb)
			var k := rng.randf_range(0.7, 1.3)
			beads.append_array(_xf(Basis(b.y * k, dir * k * 1.25, across * k), top - dir * (WORM_R + len * t)))
			beads_c.append_array(PackedFloat32Array([t, phase, len, 0.0]))
		var foot := top - dir * (len + WORM_R)
		lo = lo.min(foot).min(top)
		hi = hi.max(foot).max(top)
		if lights.size() < LIGHTS and n % (WORMS / LIGHTS) == 0:
			lights.append(top - dir * 5.0)
		n += 1
	var out := {"worms": worms, "threads": threads, "beads": beads, "worms_c": worms_c, "threads_c": threads_c, "beads_c": beads_c, "lights": lights, "aabb": AABB(lo, hi - lo).grow(1.0), "n": n}
	out["ec"] = ec_shapes()   # (the worm, its thread and a bead as ECurve cages - made here, on the worker)
	return out


## (Any thread) The worm (a capsule), its thread (an open tube a metre long) and a bead (a ball) as ECurve cages:
## {worm, thread, bead: to_cages()'s results}.
static func ec_shapes() -> Dictionary:
	var cap: Array = []
	var h := WORM_LEN * 0.5 - WORM_R
	for i in 5:   # (its foot's half-ball, its body, its head's half-ball)
		var a := PI * 0.5 * i / 4.0
		cap.append([-h - WORM_R * cos(a), WORM_R * sin(a)])
	for i in 5:
		var a := PI * 0.5 * (4 - i) / 4.0
		cap.append([h + WORM_R * cos(a), WORM_R * sin(a)])
	var bead: Array = []
	for i in 7:
		var a := PI * i / 6.0
		bead.append([-BEAD_R * cos(a), BEAD_R * sin(a)])
	return {"worm": CEC.lathe(cap, 8, "worm"), "thread": CEC.lathe([[-0.5, THREAD_R], [0.0, THREAD_R], [0.5, THREAD_R]], 4, "thread"),
		"bead": CEC.lathe(bead, 8, "bead")}


## (Main thread) The nodes from `plan`'s: under one Node3D (planet-local, as its parent).
static func build(P: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "GlowWorms"
	var mats := materials()
	var worm := CapsuleMesh.new()
	worm.radius = WORM_R
	worm.height = WORM_LEN
	worm.radial_segments = 6
	worm.rings = 2
	var thread := CylinderMesh.new()
	thread.top_radius = THREAD_R
	thread.bottom_radius = THREAD_R
	thread.height = 1.0
	thread.radial_segments = 4
	thread.rings = 1
	thread.cap_top = false
	thread.cap_bottom = false
	var bead := SphereMesh.new()
	bead.radius = BEAD_R
	bead.height = BEAD_R * 2.0
	bead.radial_segments = 6
	bead.rings = 3
	var aabb: AABB = P["aabb"]
	var shapes: Array = [worm, thread, bead]
	if P.has("ec"):   # (the cages' meshes in their place)
		shapes = []
		for k in ["worm", "thread", "bead"]:
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, P["ec"][k]["arrays"])
			shapes.append(am)
	for e in [["Worms", shapes[0], P["worms"], mats[0]], ["Threads", shapes[1], P["threads"], mats[1]], ["Beads", shapes[2], P["beads"], mats[2]]]:
		var buf: PackedFloat32Array = e[2]
		if buf.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = e[1]
		var cust: PackedFloat32Array = P.get(str(e[0]).to_lower() + "_c", PackedFloat32Array())
		if cust.size() * 3 == buf.size():   # (with INSTANCE_CUSTOM: each instance's 12 floats, then its 4 - glowworm.gdshader's dangle and pulse)
			var n := buf.size() / 12
			var full := PackedFloat32Array()
			full.resize(n * 16)
			for i in n:
				for j in 12:
					full[i * 16 + j] = buf[i * 12 + j]
				for j in 4:
					full[i * 16 + 12 + j] = cust[i * 4 + j]
			buf = full
			mm.use_custom_data = true
		mm.instance_count = buf.size() / (16 if mm.use_custom_data else 12)
		mm.buffer = buf
		mm.custom_aabb = aabb
		var mmi := MultiMeshInstance3D.new()
		mmi.name = e[0]
		mmi.multimesh = mm
		mmi.material_override = e[3]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = SEEN
		root.add_child(mmi)
	for at: Vector3 in P["lights"]:   # (their light on the roof round them)
		var l := OmniLight3D.new()
		l.light_color = GLOW
		l.light_energy = 1.4
		l.omni_range = 34.0
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		l.light_specular = 0.2
		l.position = at
		root.add_child(l)
	return root


## [the worms', the threads', the drops'] materials (made once; CosmosWarm draws them at the title).
static func materials() -> Array:
	var key := "glowworm_mats2"   # (the first ones, standard materials, in "glowworm_mats": a game started before the shader keeps them)
	var ml := Engine.get_main_loop()
	if ml != null and ml.has_meta(key):
		return ml.get_meta(key)
	var out: Array = []
	for i in 3:
		out.append(material(i))
	if ml != null:
		ml.set_meta(key, out)
	return out


## Material `mode` (0 the worm's, 1 the thread's, 2 a drop's) of glowworm.gdshader - the game's globals drive its pulse and dangle
## (the Animation editor's "glowworms" clip); `own` >= 0 gives it a motion of its own (the editor's preview: pulse, dangle, pulse clock, dangle clock).
static func material(mode: int, own := Vector4(-1, -1, -1, -1)) -> ShaderMaterial:
	var e: Array = [[Color(0.75, 0.95, 0.9), 2.6, 0.5], [GLOW, 1.1, 0.3], [GLOW, 4.5, 0.15]][mode]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world/glowworm.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("albedo", e[0])
	m.set_shader_parameter("glow_col", GLOW)
	m.set_shader_parameter("energy", float(e[1]))
	m.set_shader_parameter("roughness", float(e[2]))
	m.set_shader_parameter("pulse_amp", own.x)
	m.set_shader_parameter("sway_amp", own.y)
	m.set_shader_parameter("clock", own.z)
	m.set_shader_parameter("sway_clock", own.w)
	return m


static func _frame(up: Vector3, turn: float) -> Basis:
	var t := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized().rotated(up, turn)
	# (a worm lies along the roof: its length across - the capsule's own axis is y)
	return Basis(up, t, up.cross(t)).orthonormalized()


static func _xf(b: Basis, o: Vector3) -> PackedFloat32Array:
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])
