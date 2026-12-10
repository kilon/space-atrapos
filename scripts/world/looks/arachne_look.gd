class_name ArachneLook
extends RefCounted
## Arachne, the spider of the gas giants' night (CosmosArachne shows her): never seen whole - only in the lightning's
## flare behind her, black against the lit cloud, its light running round her edges; hung in her web with the hulls
## of the ships she has caught; and her red eyes, glowing on a moment after the light has gone. 3D meshes in spider
## units (her legs about 1 long; the web's plane XY, +Y up the giant, +Z towards the one who sees it). build(): the
## web - SPAN of them in radius, its heart at the origin, so seen from where it hangs it fills the whole view and runs
## off past every edge; round silk threads (spokes, the sagging spiral, torn patches, snapped spokes dangling, its
## frame and anchor lines off into the cloud), the whole web sagging back into a funnel (surf_z) - and the ships
## caught in it (solid hulls, wings - some broken - engines; half wrapped in silk cocoons, hanging by threads).
## spider(): Arachne, a mesh of her own (she runs over the web), GAIT frames of a scuttle - a lumpy cephalothorax and
## a bloated, spined abdomen with tentacles under it, eight long many-jointed legs arching up off the silk at their
## knees, two feelers too long, palps, fangs, and domed eyes: eight on her head, more along her back.
## Drawn by arachne.gdshader (chitin and silk lit by the strokes, the eyes) over arachne_glow.gdshader (the clouds
## lit behind her).
## Edited live in Morpheas (Planets > Arachne).

const SHADER := preload("res://shaders/world/arachne.gdshader")
## The ECurve cages (track D6; creature_ec.gd - off unless its Engine meta "creature_ec" says so).
const CEC := preload("res://scripts/world/life/creature_ec.gd")
const GLOW_SHADER := preload("res://shaders/world/arachne_glow.gdshader")
const ACID_SHADER := preload("res://shaders/world/arachne_acid.gdshader")
const GAIT := 4                 # her scuttle's frames (legs stepping, tentacles swaying)
const STEP := 0.24              # rad a leg swings over a step
const HUB_AT := Vector2(0.0, 0.15)   # where she hangs, waiting (spider units off the heart)
const SPAN := 6.0               # the web's radius (spider units): the whole view, seen from where CosmosArachne hangs it
const SPOKES := Vector2i(30, 38)
const RING_STEP := Vector2(0.034, 0.05)   # between the spiral's turns at the hub (spider units) ...
const RING_GROW := 0.35                   # ... wider apart further out (x per unit of radius)
const SAG := 0.09               # a spiral thread's sag (x its length) - silk hangs
const TORN := 2                 # torn patches in the spiral
const BROKEN := 3               # spokes snapped, their ends dangling
const ANCHORS := 7              # threads from the frame off into the cloud
const W_SPOKE := 0.0045         # thread widths (spider units)
const W_RING := 0.0026
const W_FRAME := 0.006
const W_ANCHOR := 0.008
const SHIPS := Vector2i(14, 20) # caught in the web
const SHIP_SIZE := Vector2(0.075, 0.16)
const WRAPPED := 0.5            # of them: wrapped in silk
const BODY := 0.095             # the cephalothorax's half-length; the rest of the spider in proportion to it
const ABDOMEN := Vector2(0.22, 0.17)   # its half-length, half-width
const SPINES := 22
const LEG := [1.18, 1.0, 0.92, 1.08]   # each pair's length (x LEG_LEN)
const LEG_LEN := 0.8
const LEG_SEGS := [0.32, 0.08, 0.27, 0.23, 0.1]   # femur, patella, tibia, metatarsus, tarsus (shares)
const LEG_W := Vector2(0.042, 0.009)   # a leg's width at its root, at its tip
const FEELER_LEN := 1.0         # the two extra limbs (too long, too many joints)
const TENTACLES := 5            # trailing from under its abdomen, wavering
const EYES_HEAD := 8
const EYES_BACK := 5
const EYE_R := Vector2(0.011, 0.02)
const BOWL := 0.035             # the web's sag back into a funnel: z = -BOWL r^2 (spider units)
const RIPPLE := 0.03            # ... and its silk's billow (x r)
const CHITIN := Color(0.035, 0.03, 0.036, 0.85)   # albedo (a: gloss) - her shell
const SILK := Color(0.4, 0.42, 0.48, 0.3)
const HULL := Color(0.11, 0.11, 0.12, 0.6)
const DARK_SILK := Color(0.05, 0.05, 0.06, 0.35)


## The web and the ships caught in it: {arrays (one surface: VERTEX, NORMAL, COLOR - albedo, a: gloss, UV - x: 1 a
## thread (widened far off), y: 1 an eye; UV2 - an eye's own -1..1), made: {threads, ships, wrapped, tris}}. Its heart
## at the origin.
static func build(seed: int, _params: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7349 + 11
	var m := Mesher.new()
	m.surf = surf_z
	var nsp := rng.randi_range(SPOKES.x, SPOKES.y)
	var spokes: Array = []   # [angle, length]
	for i in nsp:
		spokes.append([TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / nsp, SPAN * rng.randf_range(0.86, 1.05)])
	var broken := {}
	for b in BROKEN:
		broken[rng.randi() % nsp] = SPAN * rng.randf_range(0.35, 0.8)
	var torn: Array = []   # [angle from, angle to, r from, r to]
	for t in TORN:
		var a0 := rng.randf_range(0.0, TAU)
		var r0 := SPAN * rng.randf_range(0.2, 0.7)
		torn.append([a0, a0 + rng.randf_range(0.3, 0.7), r0, r0 + SPAN * rng.randf_range(0.08, 0.2)])
	# The ships: clear of the heart, where the spider hangs (HUB_AT).
	var ships: Array = []
	var tries := 0
	var nships := rng.randi_range(SHIPS.x, SHIPS.y)
	while ships.size() < nships and tries < 400:
		tries += 1
		var a := rng.randf_range(0.0, TAU)
		var r := 0.35 + pow(rng.randf(), 1.6) * SPAN * 0.6   # (more near the heart: the view's middle)
		var p := Vector2(cos(a), sin(a)) * r
		if p.distance_to(HUB_AT) < 0.6:
			continue
		if ships.any(func(s): return (s[0] as Vector2).distance_to(p) < 0.25):
			continue
		ships.append([p, rng.randf_range(SHIP_SIZE.x, SHIP_SIZE.y) * (1.0 + r * 0.12), rng.randf_range(0.0, TAU), rng.randf() < WRAPPED, rng.randi()])
	# Drawn front to back: the ships, the web.
	var made := {"ships": ships.size(), "wrapped": 0, "threads": 0}
	for sh in ships:
		_ship(m, sh[0], sh[1], sh[2], sh[3], int(sh[4]), made, spokes)
	_web(m, rng, spokes, broken, torn, made)
	var arr := m.arrays()
	made["tris"] = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return {"arrays": arr, "made": made, "ecm": CEC.model("arachne_web", m.get_meta("ec")["objects"]) if m.has_meta("ec") else {}}


## Arachne herself, apart from her web (she moves on it): {arrays (as build's), made: {legs, eyes, tris}} - her feet
## on the plane z = 0 at the origin, her body up off it (+Z), her head up +Y; `params["frame"]` (0 .. GAIT-1): her legs' and tentacles' step in a scuttle. The same body
## in every frame (one seed's).
static func spider(seed: int, params: Dictionary) -> Dictionary:
	var frame := int(params.get("frame", 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7349 + 101
	var m := Mesher.new()
	var made := {"legs": 0, "eyes": 0}
	_spider(m, rng, made, TAU * float(frame) / GAIT)
	var arr := m.arrays()
	made["tris"] = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return {"arrays": arr, "made": made, "ecm": CEC.model("arachne", m.get_meta("ec")["objects"]) if m.has_meta("ec") else {}}


## The dark silk she wraps round your ship as she comes for it (CosmosArachne's charge): loops wound round it and
## strands out to her web (its plane XY) - in units of your ship's reach (the node scaled by it), its heart at the origin.
static func cocoon(seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 5
	var m := Mesher.new()
	m.tint = DARK_SILK
	for k in 16:   # (loops round it, every which way, wobbling)
		var b := Basis.from_euler(Vector3(rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU)))
		var r := rng.randf_range(0.75, 1.1)
		var e := rng.randf_range(0.55, 1.0)
		var ph := rng.randf_range(0.0, TAU)
		var pts: Array = []
		for i in 29:
			var a := TAU * i / 28.0
			var w := 1.0 + 0.08 * sin(a * 3.0 + ph)
			pts.append(b * Vector3(cos(a) * r * w, sin(a) * r * e * w, 0.0))
		m.tube(pts, 0.012, 0.012, 3, true)
	for k in 14:   # (strands out to her web: in its plane, sagging)
		var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / 14.0
		var d := Vector3(cos(a), sin(a), rng.randf_range(-0.15, 0.15)).normalized()
		var L := rng.randf_range(3.0, 7.0)
		m.tube([d * 0.8, d * L * 0.5 + Vector3(0, -L * 0.05, 0), d * L], 0.016, 0.01, 3, true)
	return m.arrays()


## The web's surface: how far back (z) it sags at `p` (its plane's spider units) - a funnel, billowing.
static func surf_z(p: Vector2) -> float:
	var r := p.length()
	return -BOWL * r * r + RIPPLE * r * sin(p.angle() * 3.0 + r * 1.7)


## The mesh of a build (main thread).
static func mesh_of(arrays: Array, reach := SPAN * 2.4) -> ArrayMesh:   # (`reach`: the web's anchors run far; hers ~2)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-reach, -reach, -reach * 0.6), Vector3(reach * 2.0, reach * 2.0, reach * 1.2))   # (the anchors run far; the funnel deep; the threads widen in the shader)
	return mesh


## Her material and her web's (one for all: its instance parameters say how much shows; key_dir where the light is).
static func material(noise: Texture3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("noise_tex", noise)
	mat.render_priority = 5   # (after the air (2), the lightning (3) and the glow behind it)
	return mat


## The lit clouds behind it: a card of light, cloud-textured.
static func glow_material(noise: Texture3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GLOW_SHADER
	mat.set_shader_parameter("noise_tex", noise)
	mat.render_priority = 3
	return mat


## Her spit's: a billowing cloud of acid, glowing green (a QuadMesh turned to the camera; drawn over the air and her).
static func acid_material(noise: Texture3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ACID_SHADER
	mat.set_shader_parameter("noise_tex", noise)
	mat.render_priority = 7
	return mat


# --- The spider ----------------------------------------------------------------------------------

static func _spider(m: Mesher, rng: RandomNumberGenerator, made: Dictionary, phase := 0.0) -> void:
	m.tint = CHITIN
	# The body: a lumpy cephalothorax, the waist, a bloated abdomen with spines and a hooked tail - up off the silk.
	var head := Vector3(0.0, BODY * 0.4, BODY * 0.75)
	var head_ax := Vector3(BODY * 0.85, BODY, BODY * 0.62)
	m.ellipsoid(head, head_ax, rng, 0.1)
	m.ellipsoid(Vector3(0.0, -BODY * 0.6, BODY * 0.6), Vector3(BODY * 0.22, BODY * 0.28, BODY * 0.2), rng, 0.04, 10, 6)
	var belly := Vector3(0.0, -(BODY * 0.6 + ABDOMEN.x), ABDOMEN.y * 0.85)
	var belly_ax := Vector3(ABDOMEN.y, ABDOMEN.x, ABDOMEN.y * 0.8)
	m.ellipsoid(belly, belly_ax, rng, 0.12, 18, 11)
	for i in SPINES:   # (along its back)
		var th := rng.randf_range(0.0, TAU)
		var ph := rng.randf_range(0.15, 1.2)
		var u := Vector3(cos(ph) * cos(th), cos(ph) * sin(th), sin(ph))
		var nrm := (u / belly_ax).normalized()
		var L := rng.randf_range(0.02, 0.055)
		m.cone(belly + u * belly_ax * 0.95, (nrm + Vector3(0, -0.4, 0)).normalized(), L, L * 0.22)
	var tail := [belly + Vector3(0, -belly_ax.y * 0.95, 0)]
	for k in 5:
		tail.append((tail[-1] as Vector3) + Vector3(rng.randf_range(-0.01, 0.01), -0.03, -0.012 * k))
	m.tube(tail, 0.01, 0.0015, 6)
	for k in TENTACLES:   # (what no spider has: tentacles, wavering down from under it)
		var pts := [belly + Vector3(belly_ax.x * rng.randf_range(-0.5, 0.5), -belly_ax.y * rng.randf_range(0.2, 0.7), -belly_ax.z * 0.6)]
		var d2 := Vector2(rng.randf_range(-0.6, 0.6), -1.0).normalized()
		var L2 := rng.randf_range(0.3, 0.55)
		var ph2 := rng.randf_range(0.0, TAU) + phase
		for j in 12:
			d2 = d2.rotated(sin(ph2 + j * 0.8) * 0.28)
			var q: Vector3 = pts[-1]
			pts.append(Vector3(q.x + d2.x * L2 / 12.0, q.y + d2.y * L2 / 12.0, maxf(q.z - 0.012, 0.01)))
		m.tube(pts, 0.012, 0.0015, 6)
	# Eyes: two great ones, the rest in an arc over her face; more along her back - domes on her shell.
	var eyes: Array = [[Vector3(0.28, 0.8, 0.5), EYE_R.y], [Vector3(-0.28, 0.8, 0.5), EYE_R.y]]
	for i in EYES_HEAD - 2:
		var u := (float(i) / float(EYES_HEAD - 3) - 0.5) * 2.0
		eyes.append([Vector3(u * 0.62, 0.62 - absf(u) * 0.2, 0.78), rng.randf_range(EYE_R.x, EYE_R.y * 0.7)])
	for e in eyes:
		var u: Vector3 = (e[0] as Vector3).normalized()
		m.eye(head + u * head_ax, e[1], (u / head_ax).normalized())
	for i in EYES_BACK:
		var u := Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.6, 0.6), 0.85).normalized()
		m.eye(belly + u * belly_ax, rng.randf_range(EYE_R.x * 0.7, EYE_R.x * 1.2), (u / belly_ax).normalized())
	made["eyes"] = eyes.size() + EYES_BACK
	# Fangs, down at the silk, and palps.
	for s: float in [-1.0, 1.0]:
		var root := head + Vector3(s * BODY * 0.25, head_ax.y * 0.85, -BODY * 0.15)
		m.cone(root, Vector3(s * 0.15, 0.6, -0.8).normalized(), 0.07, 0.014)
		var pr := head + Vector3(s * BODY * 0.5, head_ax.y * 0.7, 0.0)
		m.tube([pr, pr + Vector3(s * 0.05, 0.05, 0.02), pr + Vector3(s * 0.04, 0.12, -0.03)], 0.006, 0.003, 6)
	# The legs: four pairs, each out from the cephalothorax's rim, up to a high knee, down to the silk (front pairs
	# reach ahead, hind ones back); a knob at each joint, bristles along the tibia. Four planted, four swinging.
	for pair in 4:
		for s: float in [-1.0, 1.0]:
			var step := sin(phase + (PI if pair % 2 == 1 else 0.0) + (PI if s > 0.0 else 0.0))
			var heading := PI * 0.5
			var a0 := heading + s * lerpf(0.55, 2.45, float(pair) / 3.0) + rng.randf_range(-0.12, 0.12) + step * STEP
			var root2 := Vector2(head.x, head.y) + Vector2.from_angle(a0) * BODY * 0.8
			var bend := s * (-0.32 if pair < 2 else 0.32) + rng.randf_range(-0.1, 0.1) + s * step * 0.08
			var pts2 := [root2]
			var dir := Vector2.from_angle(a0 + s * rng.randf_range(-0.15, 0.1))
			var L := LEG_LEN * float(LEG[pair]) * rng.randf_range(0.92, 1.08)
			for k in LEG_SEGS.size():
				if k == 1:
					dir = dir.rotated(bend * 2.2)
				elif k > 1:
					dir = dir.rotated(bend * rng.randf_range(0.3, 0.8))
				pts2.append((pts2[-1] as Vector2) + dir * L * float(LEG_SEGS[k]))
			var lz := L * 0.42
			var lift := maxf(step, 0.0) * 0.07   # (a swinging leg's foot up off the silk)
			var zs := [head.z * 0.9, lz * 0.62, lz * 0.66, lz * 0.32, lz * 0.1 + lift, 0.004 + lift]
			var pts: Array = []
			for k in pts2.size():
				pts.append(Vector3((pts2[k] as Vector2).x, (pts2[k] as Vector2).y, float(zs[k])))
			m.tube(pts, LEG_W.x * 0.5, LEG_W.y * 0.5, 7)
			for k in range(1, pts.size() - 1):
				var kr := LEG_W.x * lerpf(0.42, 0.22, float(k) / pts.size())
				m.ellipsoid(pts[k], Vector3(kr, kr, kr * 0.9), rng, 0.0, 8, 5)
			var t0: Vector3 = pts[2]
			var t1: Vector3 = pts[3]
			for k in 5:   # (its bristles)
				var q := t0.lerp(t1, (k + 0.5) / 5.0)
				var out := Vector3(s, 0.0, 0.8).normalized()
				m.cone(q, (out + (t1 - t0).normalized() * 0.6).normalized(), 0.04, 0.005, 4)
			made["legs"] = int(made["legs"]) + 1
	# Two more: feelers too long, too many joints, rising off its head and trailing ahead - that no spider has.
	for s: float in [-1.0, 1.0]:
		var pts := [head + Vector3(s * BODY * 0.35, head_ax.y * 0.6, head_ax.z * 0.5)]
		var dir := Vector3(s * 0.5, 1.0, 0.9).normalized()
		for k in 9:
			dir = (dir + Vector3(s * rng.randf_range(-0.05, 0.3), 0.0, -0.18)).normalized()
			pts.append((pts[-1] as Vector3) + dir * FEELER_LEN / 9.0)
		m.tube(pts, 0.0055, 0.0012, 5)


# --- The ships it has caught ---------------------------------------------------------------------

static func _ship(m: Mesher, at: Vector2, size: float, ang: float, wrapped: bool, seed: int, made: Dictionary, spokes: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var x := Vector2.from_angle(ang)    # nose
	var y := Vector2(-x.y, x.x)
	var z0 := surf_z(at) + size * 0.06   # (on the silk's front)
	var kind := rng.randi() % 3   # dart / hauler / ring-ship
	# Threads holding it: to the nearest two spokes.
	m.tint = SILK
	var near: Array = spokes.duplicate()
	near.sort_custom(func(a, b): return absf(angle_difference(float(a[0]), at.angle())) < absf(angle_difference(float(b[0]), at.angle())))
	for k in 2:
		var sp: Vector2 = Vector2.from_angle(float(near[k][0])) * minf(at.length() + rng.randf_range(-0.04, 0.06), float(near[k][1]))
		m.thread([sp, (sp + at) * 0.5 + Vector2(0, -0.02), at], W_RING * 1.2)
	if wrapped:   # (a cocoon of silk round it, threads wound round that)
		made["wrapped"] = int(made["wrapped"]) + 1
		var cx := Vector3(at.x, at.y, z0)
		m.ellipsoid(cx, Vector3(size * 0.62, size * 0.33, size * 0.3), rng, 0.12, 14, 8, ang)
		for k in 6:
			var u := rng.randf_range(-0.55, 0.55)
			var c := at + x * size * u
			var a3 := Vector3(c.x, c.y, z0)
			var side := Vector3(y.x, y.y, 0.0)
			m.tube([a3 + side * size * 0.34, a3 + Vector3(0, 0, size * 0.33), a3 - side * size * 0.34], W_RING * 0.7, W_RING * 0.7, 3, true)
		m.thread([at - y * size * 0.3, at - y * size * 0.3 + Vector2(rng.randf_range(-0.02, 0.02), -rng.randf_range(0.05, 0.12))], W_RING)
		return
	# The hull: a profile along its length (half-widths), given its thickness; then its wings and engines.
	m.tint = HULL
	var prof: Array
	match kind:
		0: prof = [[0.5, 0.0], [0.3, 0.07], [0.0, 0.11], [-0.35, 0.12], [-0.5, 0.09]]
		1: prof = [[0.5, 0.06], [0.42, 0.1], [-0.45, 0.1], [-0.5, 0.07]]
		_: prof = [[0.5, 0.02], [0.2, 0.06], [-0.2, 0.06], [-0.5, 0.03]]
	var spine: Array = []   # (a lofted hull: round sections along its length, a little flattened)
	var radii: Array = []
	var x3 := Vector3(x.x, x.y, 0.0)
	var c3 := Vector3(at.x, at.y, z0)
	for i in prof.size() * 2 - 1:   # (each profile point and one between: a smoother body)
		var u := float(i) / 2.0
		var a: Array = prof[int(floor(u))]
		var b: Array = prof[mini(int(ceil(u)), prof.size() - 1)]
		var f: float = u - floor(u)
		spine.append(c3 + x3 * size * lerpf(float(a[0]), float(b[0]), f))
		radii.append(maxf(lerpf(float(a[1]), float(b[1]), f), 0.012) * size)
	m.tube(spine, 0.0, 0.0, 10, false, radii, 0.7)
	m.ellipsoid(spine[-1], Vector3(radii[-1], radii[-1], radii[-1] * 0.7) * 0.9, rng, 0.0, 8, 5)   # (its stern closed)
	if rng.randf() < 0.7:   # (a cockpit bulge)
		m.ellipsoid(c3 + x3 * size * 0.2 + Vector3(0, 0, size * 0.05), Vector3(size * 0.08, size * 0.045, size * 0.04), rng, 0.0, 10, 6, x.angle())
	match kind:
		0:   # swept wings - one torn short, now and then
			for s: float in [-1.0, 1.0]:
				var span := 0.42 * (rng.randf_range(0.35, 0.6) if rng.randf() < 0.35 else 1.0)
				m.prism(PackedVector2Array([at + x * size * 0.1 + y * s * size * 0.1, at - x * size * 0.35 + y * s * size * (0.1 + span), at - x * size * 0.42 + y * s * size * 0.1]), z0, size * 0.015)
		1:   # engine pods
			for s: float in [-1.0, 1.0]:
				var c := at - x * size * 0.42 + y * s * size * 0.15
				m.tube([Vector3(c.x, c.y, z0) + Vector3(x.x, x.y, 0) * size * 0.12, Vector3(c.x, c.y, z0) - Vector3(x.x, x.y, 0) * size * 0.1], size * 0.05, size * 0.045, 8)
		_:   # a ring round it
			m.torus(Vector3(at.x, at.y, z0), size * 0.32, size * 0.03, 20, 6)
	if rng.randf() < 0.5:   # (a piece of it, fallen off, held in the threads below)
		var c := at - Vector2(0, size * rng.randf_range(0.6, 1.0)) + x * size * rng.randf_range(-0.3, 0.3)
		m.prism(PackedVector2Array([c, c + Vector2(size * 0.14, size * 0.03), c + Vector2(size * 0.1, -size * 0.08)]), surf_z(c) + size * 0.02, size * 0.02)
		m.tint = SILK
		m.thread([at, c], W_RING)


# --- The web -------------------------------------------------------------------------------------

static func _web(m: Mesher, rng: RandomNumberGenerator, spokes: Array, broken: Dictionary, torn: Array, made: Dictionary) -> void:
	m.tint = SILK
	var n := spokes.size()
	var reach := func(i: int) -> float: return float(broken.get(i, spokes[i][1]))
	# The spiral: thread by thread between neighbouring spokes, sagging, rising a little each turn; gone where torn.
	var r := 0.09
	var step0 := rng.randf_range(RING_STEP.x, RING_STEP.y)
	var step := step0
	while r < SPAN:
		for i in n:
			var j := (i + 1) % n
			var a0 := float(spokes[i][0])
			var a1 := float(spokes[j][0]) + (TAU if j == 0 else 0.0)
			var r0 := r + step * float(i) / n
			var r1 := r + step * float(i + 1) / n
			if r0 > float(reach.call(i)) * 0.97 or r1 > float(reach.call(j)) * 0.97:
				continue
			var mid := (a0 + a1) * 0.5
			if torn.any(func(t): return _in_arc(mid, t[0], t[1]) and r0 > float(t[2]) and r0 < float(t[3])):
				continue
			var p0 := Vector2.from_angle(a0) * r0
			var p1 := Vector2.from_angle(a1) * r1
			var pm := Vector2.from_angle(mid) * (r0 + r1) * 0.5 * cos((a1 - a0) * 0.5) + Vector2(0, -SAG * p0.distance_to(p1))
			m.thread([p0, pm, p1], W_RING)
			made["threads"] = int(made["threads"]) + 1
		r += step
		step = step0 * (1.0 + r * RING_GROW) * rng.randf_range(0.93, 1.07)
	# The hub: a tangle.
	for k in 14:
		var a := rng.randf_range(0.0, TAU)
		m.thread([Vector2.from_angle(a) * rng.randf_range(0.0, 0.05), Vector2.from_angle(a + rng.randf_range(1.0, 2.5)) * rng.randf_range(0.02, 0.08)], W_RING)
	# The spokes; the snapped ones hang from where they broke.
	var tips: Array = []
	for i in n:
		var a := float(spokes[i][0])
		var L := float(reach.call(i))
		var tip := Vector2.from_angle(a) * L
		m.thread([Vector2.ZERO, tip * 0.5, tip], W_SPOKE)
		if broken.has(i):
			var hang := [tip]
			for k in 4:
				hang.append((hang[-1] as Vector2) + Vector2(rng.randf_range(-0.05, 0.05), -rng.randf_range(0.1, 0.25)))
			m.thread(hang, W_RING)
			tips.append(Vector2.from_angle(a) * float(spokes[i][1]))
		else:
			tips.append(tip)
	# The frame round it, and the anchors off into the cloud.
	for i in n:
		var p0: Vector2 = tips[i]
		var p1: Vector2 = tips[(i + 1) % n]
		m.thread([p0, (p0 + p1) * 0.5 * 1.02, p1], W_FRAME)
	for k in ANCHORS:
		var i := rng.randi() % n
		var p0: Vector2 = tips[i]
		m.thread([p0, p0 * 1.5 + Vector2(0, -0.04), p0 * rng.randf_range(2.0, 2.3)], W_ANCHOR)


static func _in_arc(a: float, from: float, to: float) -> bool:
	var d := fposmod(a - from, TAU)
	return d <= to - from


## The mesh's makings, in 3D: round threads (thin tubes, widened in the shader so a far one still shows), tubes,
## lumpy ellipsoids, cones, solid slabs, a torus, domed eyes - each vertex its albedo (`tint`, a: gloss). `surf`: the
## web's sag (z of a point on its plane) - threads given in the plane follow it.
class Mesher:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	var tint := Color(0.03, 0.03, 0.035, 0.5)
	var surf := Callable()

	func _add(p: Vector3, nn: Vector3, sx := 0.0, eye := 0.0, local := Vector2.ZERO) -> int:
		v.append(p)
		n.append(nn)
		c.append(tint)
		uv.append(Vector2(sx, eye))
		uv2.append(local)
		return v.size() - 1

	func _quad(a: int, b: int, cc: int, d: int) -> void:   # (a b / d c - round)
		ix.append_array([a, b, cc, a, cc, d])

	func z_at(p: Vector2) -> float:
		return float(surf.call(p)) if surf.is_valid() else 0.0

	## A tube through `pts` (Vector3), its radius `r0` to `r1`; `widen`: a thread's - kept a pixel or two wide far off.
	func tube(pts: Array, r0: float, r1: float, sides := 6, widen := false, radii: Array = [], flat := 1.0) -> void:
		var base := v.size()
		preload("res://scripts/world/life/creature_ec.gd").note_grid(self, base, pts.size(), sides, true)
		var last := pts.size() - 1
		for i in pts.size():
			var p: Vector3 = pts[i]
			var t: Vector3 = ((pts[mini(i + 1, last)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			var ref := Vector3(0, 0, 1) if absf(t.z) < 0.9 else Vector3(1, 0, 0)
			var s1 := t.cross(ref).normalized()
			var s2 := t.cross(s1).normalized()
			var r := float(radii[i]) if not radii.is_empty() else lerpf(r0, r1, float(i) / float(maxi(last, 1)))
			for k in sides:
				var a := TAU * k / sides
				var d := s1 * cos(a) + s2 * sin(a)
				var dz := s1 * cos(a) + s2 * sin(a) * flat   # (`flat` < 1: squashed - a hull's section)
				_add(p + dz * r, (s1 * cos(a) + s2 * sin(a) / maxf(flat, 0.05)).normalized() if flat != 1.0 else d, 1.0 if widen else 0.0)
		for i in last:
			for k in sides:
				var a0 := base + i * sides + k
				var a1 := base + i * sides + (k + 1) % sides
				_quad(a0, a1, a1 + sides, a0 + sides)

	## A silk thread through `pts` (points on the web's plane - on its sagging surface).
	func thread(pts: Array, w: float) -> void:
		var p3: Array = []
		for p: Vector2 in pts:
			p3.append(Vector3(p.x, p.y, z_at(p)))
		tube(p3, w * 0.5, w * 0.5, 3, true)

	## A lumpy ellipsoid at `cen`, semi-axes `ax`, turned `ang` about z.
	func ellipsoid(cen: Vector3, ax: Vector3, rng: RandomNumberGenerator, lump: float, su := 14, sv := 9, ang := 0.0) -> void:
		var base := v.size()
		preload("res://scripts/world/life/creature_ec.gd").note_grid(self, base, sv + 1, su + 1)
		var ph := rng.randf_range(0.0, TAU)
		for j in sv + 1:
			var lat := PI * float(j) / sv - PI * 0.5
			for i in su + 1:
				var th := TAU * float(i) / su
				var u := Vector3(cos(lat) * cos(th), cos(lat) * sin(th), sin(lat))
				var k := 1.0 + lump * (sin(th * 3.0 + ph) * 0.6 + sin(th * 7.0 + ph * 2.0 + lat * 3.0) * 0.4) * cos(lat)
				var p := (u * ax * k).rotated(Vector3(0, 0, 1), ang)
				_add(cen + p, (u / ax).normalized().rotated(Vector3(0, 0, 1), ang))
		for j in sv:
			for i in su:
				var a := base + j * (su + 1) + i
				_quad(a, a + 1, a + su + 2, a + su + 1)

	## A spike from `at` along `dir`.
	func cone(at: Vector3, dir: Vector3, L: float, w: float, sides := 5) -> void:
		var ref := Vector3(0, 0, 1) if absf(dir.z) < 0.9 else Vector3(1, 0, 0)
		var s1 := dir.cross(ref).normalized()
		var s2 := dir.cross(s1).normalized()
		var base := v.size()
		for k in sides:
			var a := TAU * k / sides
			var d := s1 * cos(a) + s2 * sin(a)
			_add(at + d * w, (d + dir * 0.3).normalized())
		var tip := _add(at + dir * L, dir)
		for k in sides:
			ix.append_array([base + k, base + (k + 1) % sides, tip])

	## A solid slab: `poly` (on the plane) from z - h to z + h.
	func prism(poly: PackedVector2Array, z: float, h: float) -> void:
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			return
		for side: float in [1.0, -1.0]:
			var base := v.size()
			for p in poly:
				_add(Vector3(p.x, p.y, z + h * side), Vector3(0, 0, side))
			for t in tri:
				ix.append(base + t)
		var nn := poly.size()
		for i in nn:
			var p0 := poly[i]
			var p1 := poly[(i + 1) % nn]
			var d := (p1 - p0).normalized()
			var out := Vector3(d.y, -d.x, 0.0)
			var b := v.size()
			_add(Vector3(p0.x, p0.y, z + h), out)
			_add(Vector3(p1.x, p1.y, z + h), out)
			_add(Vector3(p1.x, p1.y, z - h), out)
			_add(Vector3(p0.x, p0.y, z - h), out)
			_quad(b, b + 1, b + 2, b + 3)

	## A torus round `cen` (its axis z): a ship's hoop.
	func torus(cen: Vector3, R: float, r: float, segs: int, sides: int) -> void:
		var base := v.size()
		preload("res://scripts/world/life/creature_ec.gd").note_grid(self, base, segs + 1, sides, true)
		for i in segs + 1:
			var d := Vector3(cos(TAU * i / segs), sin(TAU * i / segs), 0.0)
			for k in sides:
				var a := TAU * k / sides
				var nn := d * cos(a) + Vector3(0, 0, sin(a))
				_add(cen + d * R + nn * r, nn)
		for i in segs:
			for k in sides:
				var a0 := base + i * sides + k
				var a1 := base + i * sides + (k + 1) % sides
				_quad(a0, a1, a1 + sides, a0 + sides)

	## A glowing eye: a dome at `cen` facing `nrm`.
	func eye(cen: Vector3, r: float, nrm := Vector3(0, 0, 1)) -> void:
		nrm = nrm.normalized()
		var ref := Vector3(0, 1, 0) if absf(nrm.y) < 0.9 else Vector3(1, 0, 0)
		var s1 := nrm.cross(ref).normalized()
		var s2 := nrm.cross(s1).normalized()
		var segs := 10
		var base := v.size()
		_add(cen + nrm * r * 0.55, nrm, 0.0, 1.0, Vector2.ZERO)
		for ring in 2:
			var k := 0.6 if ring == 0 else 1.0
			var hgt := 0.42 if ring == 0 else 0.0
			for i in segs:
				var a := TAU * i / segs
				var d := s1 * cos(a) + s2 * sin(a)
				_add(cen + d * r * k + nrm * r * hgt, (d * k + nrm * (1.0 - k * 0.6)).normalized(), 0.0, 1.0, Vector2(cos(a), sin(a)) * k)
		for i in segs:
			var j := (i + 1) % segs
			ix.append_array([base, base + 1 + i, base + 1 + j])
			_quad(base + 1 + i, base + 1 + segs + i, base + 1 + segs + j, base + 1 + j)

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_INDEX] = ix
		if preload("res://scripts/world/life/creature_ec.gd").on():   # (as ECurve cages - made once: its meta "ec")
			if not has_meta("ec"):
				preload("res://scripts/world/life/creature_ec.gd").cage_part(self, {"mat": "creature.arachne", "name": "silk"}, a)
			return get_meta("ec")["arrays"]
		return a
