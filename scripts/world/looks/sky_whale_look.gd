class_name SkyWhaleLook
extends RefCounted
## A sky whale's model (CosmosSkyWhale: the gas giants' great flying animals) - one mesh of one surface, one
## length long (the node's scale is its length), facing -z: the body lofted along its spine (dark back, pale
## belly), flukes, long pectoral wings, a dorsal sail or a row of fins, eyes, barbels at the mouth, and the
## tentacles trailing from its belly. Nothing in it moves: every vertex says how it sways (CUSTOM0: its phase,
## how far - in lengths -, the kind of light it carries, how it moves) and sky_whale.gdshader moves it - the
## body's slow beat (1), the wings' and flukes' (2), the tentacles writhing (3) - and lights it: the body's
## pattern of lights (1), the pulses running down the tentacles (2), the fins' lit edges (3), the eyes and
## the lanterns (4).
## Three kinds by `species` (GasGiants.SPECIES), each varied by its seed: the cloud leviathan (long, great
## wings, eight tentacles, rows of lights), the lantern whale (stout, a tall sail, five tentacles each ending
## in a lantern, big lamps along its flanks) and the veil drifter (flat and wide as a ray, a veil of thin
## tentacles, stripes of light).

const SHADER := preload("res://shaders/world/sky_whale.gdshader")
## The ECurve cages (track D6; creature_ec.gd - off unless its Engine meta "creature_ec" says so).
const CEC := preload("res://scripts/world/life/creature_ec.gd")
const BODY_RINGS := 40          # stations along the body
const BODY_SIDES := 24
const ARM_RINGS := 26           # ... along a tentacle
const ARM_SIDES := 7
## Each kind: its girth (x length), how flat, the wings' reach, the tentacles (how many, how long, how thick),
## the dorsal ("fins", "sail", "none"), lanterns on the tentacles' ends, the lights' pattern and their two colours.
const KINDS := [
	{"girth": 0.075, "flat": 0.86, "wing": 0.3, "arms": 8, "arm_len": 0.95, "arm_r": 0.011, "dorsal": "fins", "lantern": false, "pattern": 0,
		"skin": Color(0.1, 0.16, 0.24), "belly": Color(0.5, 0.56, 0.6), "glow": Color(0.25, 0.95, 1.0), "glow2": Color(0.3, 0.5, 1.0)},
	{"girth": 0.115, "flat": 1.0, "wing": 0.17, "arms": 5, "arm_len": 0.62, "arm_r": 0.014, "dorsal": "sail", "lantern": true, "pattern": 1,
		"skin": Color(0.2, 0.14, 0.2), "belly": Color(0.6, 0.5, 0.46), "glow": Color(1.0, 0.72, 0.25), "glow2": Color(1.0, 0.4, 0.3)},
	{"girth": 0.085, "flat": 0.5, "wing": 0.44, "arms": 12, "arm_len": 0.55, "arm_r": 0.006, "dorsal": "none", "lantern": false, "pattern": 2,
		"skin": Color(0.13, 0.12, 0.26), "belly": Color(0.55, 0.5, 0.66), "glow": Color(0.8, 0.35, 1.0), "glow2": Color(0.3, 0.9, 0.8)},
]


## A whale of `params` {"species": 0..2} by `seed`: {arrays (a mesh's, one length long), spheres ([centre,
## radius] along it, in lengths: what it's solid as), species, skin, glow, glow2, pattern, made (counts)}.
## (Any thread.)
static func build(seed: int, params: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var sp := clampi(int(params.get("species", 0)), 0, KINDS.size() - 1)
	var K: Dictionary = KINDS[sp]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m := Mesher.new()
	var hue := rng.randf_range(-0.05, 0.05)
	var skin := _hue(K["skin"], hue * 0.6)
	var belly := _hue(K["belly"], hue * 0.6)
	var glow := _hue(K["glow"], hue)
	var glow2 := _hue(K["glow2"], hue)
	var girth := float(K["girth"]) * rng.randf_range(0.92, 1.1)
	var flat := float(K["flat"])
	# The body: its spine along z (the head at -0.5), a little arched; its girth swelling behind the head and
	# drawn out to the tail's stock.
	var spine: Array = []
	var rr: Array = []
	for i in BODY_RINGS:
		var t := float(i) / (BODY_RINGS - 1)
		spine.append(Vector3(0, 0.02 * sin(PI * t), -0.5 + t))
		rr.append(maxf(girth * pow(sin(PI * pow(t, 0.62)), 0.75) * (1.0 - 0.3 * t), girth * 0.07))
	m.sway(1, 0.0, 4.0, 0.0, 0.03)
	m.tube(spine, rr, BODY_SIDES, skin, belly, flat, Vector3.UP, 1.0)
	var spheres: Array = []
	for i in range(1, BODY_RINGS - 1, 3):
		spheres.append([spine[i], maxf(float(rr[i]), girth * 0.3) * 1.05])
	var at := func(t: float) -> Array:   # (the spine's point and the girth there)
		var f := clampf(t, 0.0, 1.0) * (BODY_RINGS - 1)
		var i := mini(int(f), BODY_RINGS - 2)
		return [(spine[i] as Vector3).lerp(spine[i + 1], f - i), lerpf(float(rr[i]), float(rr[i + 1]), f - i)]
	var fins := 0
	# The flukes: two blades out and back from the tail's end, beating with it.
	for s in [-1.0, 1.0]:
		var root: Vector3 = spine[BODY_RINGS - 2]
		m.sway(2, 4.0, 0.9, 0.03, 0.07)
		m.blade(root, root + Vector3(s * 0.17, 0.0, 0.1), 0.065, 0.012, Vector3.UP, skin.lightened(0.08), 0.1)
		fins += 1
	# The wings: long pectoral fins from the flanks, swept back, their tips beating.
	var wing := float(K["wing"]) * rng.randf_range(0.9, 1.12)
	var w0: Array = at.call(0.27)
	for s in [-1.0, 1.0]:
		var root: Vector3 = (w0[0] as Vector3) + Vector3(s * float(w0[1]) * 0.7, -float(w0[1]) * 0.3 * flat, 0)
		m.sway(2, 1.1, 2.2, 0.0, 0.075 if wing > 0.25 else 0.04)
		m.blade(root, root + Vector3(s * wing, -0.035, wing * 0.55), wing * 0.3, wing * 0.03, Vector3.UP, skin.lightened(0.06), 0.09)
		fins += 1
	# The dorsal: a row of fins, or a sail.
	match str(K["dorsal"]):
		"fins":
			for k in 5:
				var d: Array = at.call(0.3 + k * 0.11)
				var root: Vector3 = (d[0] as Vector3) + Vector3(0, float(d[1]) * flat * 0.85, 0)
				m.sway(1, (0.3 + k * 0.11) * 4.0, 0.3, 0.03 * pow(0.3 + k * 0.11, 1.5), 0.03 * pow(0.42 + k * 0.11, 1.5))
				m.blade(root, root + Vector3(0, 0.035 - k * 0.003, 0.05), 0.028, 0.004, Vector3.RIGHT, skin.lightened(0.05), 0.16)
				fins += 1
		"sail":
			var d: Array = at.call(0.36)
			var root: Vector3 = (d[0] as Vector3) + Vector3(0, float(d[1]) * 0.8, 0)
			m.sway(1, 1.5, 1.0, 0.004, 0.02)
			m.blade(root, root + Vector3(0, 0.15 * rng.randf_range(0.85, 1.15), 0.13), 0.11, 0.018, Vector3.RIGHT, skin.lightened(0.05), 0.1)
			fins += 1
	# The eyes, and the barbels round the mouth.
	var e: Array = at.call(0.075)
	for s in [-1.0, 1.0]:
		m.sway(0, 0.0, 0.0, 0.0, 0.0)
		m.ball((e[0] as Vector3) + Vector3(s * float(e[1]) * 0.92, float(e[1]) * 0.12 * flat, 0), girth * 0.07, glow, 4.0)
	var barbels := 4 if sp != 2 else 0
	for k in barbels:
		var s := -1.0 if k % 2 == 0 else 1.0
		var b: Array = at.call(0.04 + 0.02 * (k / 2))
		var root: Vector3 = (b[0] as Vector3) + Vector3(s * float(b[1]) * 0.6, -float(b[1]) * 0.6 * flat, 0)
		m.sway(3, k * 1.7, 4.0, 0.0, 0.012)
		m.arm(root, Vector3(s * 0.5, -0.6, 0.6), Vector3(0, -0.2, 1.0), 12, 0.13, girth * 0.05, skin.lightened(0.12), ARM_SIDES - 2, 2.0)
	# The tentacles: from the belly, hanging and streaming aft, writhing - lights pulsing down them.
	var arms := int(K["arms"]) + (rng.randi_range(-1, 1) if sp != 1 else 0)
	var arm_len := float(K["arm_len"]) * rng.randf_range(0.88, 1.12)
	for k in arms:
		var s := -1.0 if k % 2 == 0 else 1.0
		var tt := 0.2 + 0.3 * float(k / 2) / maxf(float((arms - 1) / 2), 1.0)
		var b: Array = at.call(tt)
		var root: Vector3 = (b[0] as Vector3) + Vector3(s * float(b[1]) * (0.45 if sp != 2 else 0.8), -float(b[1]) * 0.78 * flat, 0)
		var ln := arm_len * rng.randf_range(0.7, 1.0)
		m.sway(3, k * 1.3, 5.0, 0.0, 0.045 * ln / arm_len + 0.01)
		var tip: Vector3 = m.arm(root, Vector3(s * 0.22, -0.75, 0.55), Vector3(s * 0.04, -0.13, 1.0), ARM_RINGS, ln, float(K["arm_r"]), skin.lightened(0.1), ARM_SIDES, 2.0)
		if bool(K["lantern"]):   # (a lantern at its end: lit, swinging with it)
			m.sway(3, k * 1.3 + 5.0, 0.0, 0.045 * ln / arm_len + 0.01, 0.045 * ln / arm_len + 0.01)
			m.ball(tip, float(K["arm_r"]) * 1.7, glow, 4.0)
	var arrays: Array = m.arrays()
	return {"arrays": arrays, "ecm": CEC.model("sky_whale", m.get_meta("ec")["objects"]) if m.has_meta("ec") else {}, "spheres": spheres, "species": sp, "skin": skin, "glow": glow, "glow2": glow2, "pattern": int(K["pattern"]),
		"made": {"rings": BODY_RINGS, "fins": fins, "arms": arms, "barbels": barbels, "eyes": 2, "verts": m.verts.size(),
			"tris": m.idx.size() / 3, "build_ms": (Time.get_ticks_usec() - t0) / 1000.0}}


## A whale's material: its lights' colours and pattern (each whale its own: its hit flash, its song's glow).
static func material(d: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("glow_color", d.get("glow", Color(0.3, 0.9, 1.0)))
	m.set_shader_parameter("glow_color2", d.get("glow2", Color(0.3, 0.5, 1.0)))
	m.set_shader_parameter("pattern", float(d.get("pattern", 0)))
	return m


static func _hue(c: Color, dh: float) -> Color:
	return Color.from_hsv(fposmod(c.h + dh, 1.0), c.s, c.v, c.a)


## The mesh's maker: tubes lofted along curves, each vertex with its sway and its light.
class Mesher:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var custom := PackedFloat32Array()   # phase, amplitude (lengths), light kind, motion kind
	var idx := PackedInt32Array()
	var _sw := [0, 0.0, 0.0, 0.0, 0.0]   # motion kind, phase at the root, more of it along, amplitude at the root, at the tip

	## What's lofted next moves as `kind` (0 still, 1 the body's beat, 2 a fin's, 3 writhing): its phase `ph0`
	## at its root and `ph_k` more by its tip, swaying `a0` there to `a1` (lengths).
	func sway(kind: int, ph0: float, ph_k: float, a0: float, a1: float) -> void:
		_sw = [kind, ph0, ph_k, a0, a1]

	func _v(p: Vector3, n: Vector3, c: Color, uv: Vector2, t: float, light: float) -> int:
		verts.append(p)
		norms.append(n)
		cols.append(c)
		uvs.append(uv)
		custom.append_array([float(_sw[1]) + float(_sw[2]) * t, lerpf(float(_sw[3]), float(_sw[4]), pow(t, 1.5)), light, float(_sw[0])])
		return verts.size() - 1

	func _tri(a: int, b: int, c: int) -> void:
		var n := norms[a] + norms[b] + norms[c]
		if (verts[b] - verts[a]).cross(verts[c] - verts[a]).dot(n) > 0.0:
			idx.append_array([a, c, b])
		else:
			idx.append_array([a, b, c])

	## A tube through `pts` of `radii`, `sides` round: `flat` squashes it along `up` (its first side faces `up`:
	## the back `c`, the belly `c2`), closed at both ends. UV: along it, round it. `light`: the kind it carries.
	func tube(pts: Array, radii: Array, sides: int, c: Color, c2: Color, flat: float, up: Vector3, light: float) -> void:
		var n := pts.size()
		preload("res://scripts/world/life/creature_ec.gd").note_grid(self, verts.size(), n, sides + 1)
		var N := up
		var rings: Array = []
		for i in n:
			var p: Vector3 = pts[i]
			var T: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			N = N - T * N.dot(T)
			if N.length() < 0.01:
				N = T.cross(Vector3.RIGHT if absf(T.x) < 0.9 else Vector3.UP)
			N = N.normalized()
			var B := T.cross(N)
			var r: float = radii[i]
			var t := float(i) / (n - 1)
			var ring: Array = []
			for j in sides + 1:   # (a seam: the first side again, its UV at the far edge)
				var a := TAU * j / sides
				var dn := N * cos(a) * flat + B * sin(a)
				var nn := (N * cos(a) / maxf(flat, 0.2) + B * sin(a)).normalized()
				var col := c.lerp(c2, smoothstep(0.35, 0.8, 0.5 - 0.5 * cos(a)))
				ring.append(_v(p + dn * r, nn, col, Vector2(t, float(j) / sides), t, light))
			rings.append(ring)
		for i in n - 1:
			for j in sides:
				_tri(rings[i][j], rings[i][j + 1], rings[i + 1][j + 1])
				_tri(rings[i][j], rings[i + 1][j + 1], rings[i + 1][j])
		for e in [[0, -1.0], [n - 1, 1.0]]:   # (its ends: a point a little past each)
			var i: int = e[0]
			var dir: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized() * float(e[1])
			var tip := _v((pts[i] as Vector3) + dir * float(radii[i]) * 0.7, dir, c.lerp(c2, 0.4), Vector2(float(i) / (n - 1), 0.5), float(i) / (n - 1), light)
			for j in sides:
				_tri(rings[i][j], rings[i][j + 1], tip)

	## A fin: a flat blade from `root` to `tip`, `chord` wide at its root (along z) tapering to a point,
	## `thick` through (along `normal`), swept: its trailing edge curved. Its light: its edge (kind 3).
	func blade(root: Vector3, tip: Vector3, chord: float, thick: float, normal: Vector3, c: Color, taper: float) -> void:
		var pts: Array = []
		var radii: Array = []
		var n := 10
		for i in n:
			var t := float(i) / (n - 1)
			var p := root.lerp(tip, t)
			p.z += chord * 0.35 * t * t   # (swept: the tip further aft)
			pts.append(p)
			radii.append(maxf(chord * 0.5 * (1.0 - t * (1.0 - taper)) * (1.0 - 0.35 * t * t), chord * 0.02))
		# (a tube squashed flat: its width along z - the chord - its thickness along the normal)
		var flat := clampf(thick / maxf(chord * 0.5, 0.0001), 0.03, 1.0)
		var span := (tip - root).normalized()
		var B := span.cross(normal).normalized()   # (the chord's way)
		var N := B.cross(span).normalized()
		var rings: Array = []
		var sides := 8
		preload("res://scripts/world/life/creature_ec.gd").note_grid(self, verts.size(), n, sides + 1)
		for i in n:
			var t := float(i) / (n - 1)
			var ring: Array = []
			for j in sides + 1:
				var a := TAU * j / sides
				var dn := N * cos(a) * flat + B * sin(a)
				var nn := (N * cos(a) + B * sin(a) * 0.35).normalized()
				ring.append(_v((pts[i] as Vector3) + dn * float(radii[i]), nn, c, Vector2(absf(sin(a)), t), t, 3.0))
			rings.append(ring)
		for i in n - 1:
			for j in sides:
				_tri(rings[i][j], rings[i][j + 1], rings[i + 1][j + 1])
				_tri(rings[i][j], rings[i + 1][j + 1], rings[i + 1][j])
		var end := _v((pts[n - 1] as Vector3) + span * float(radii[n - 1]), span, c, Vector2(0.0, 1.0), 1.0, 3.0)
		for j in sides:
			_tri(rings[n - 1][j], rings[n - 1][j + 1], end)

	## A tentacle from `root`: `rings` points over `length`, setting out along `d0` and bending round to `d1`,
	## `r` thick at its root, drawn out to a thread. Returns its end.
	func arm(root: Vector3, d0: Vector3, d1: Vector3, rings: int, length: float, r: float, c: Color, sides: int, light: float) -> Vector3:
		var pts: Array = [root]
		var radii: Array = [r]
		var p := root
		var step := length / (rings - 1)
		for i in range(1, rings):
			var t := float(i) / (rings - 1)
			var d := d0.normalized().lerp(d1.normalized(), smoothstep(0.0, 0.55, t)).normalized()
			p += d * step
			pts.append(p)
			radii.append(r * lerpf(1.0, 0.16, pow(t, 0.7)))
		tube(pts, radii, sides, c, c.lightened(0.15), 1.0, Vector3.UP, light)
		return p

	## A ball at `c` (an eye, a lantern): lit all over (`light`).
	func ball(c: Vector3, r: float, col: Color, light: float) -> void:
		var pts: Array = []
		var rr: Array = []
		for i in 6:
			var a := PI * (i + 0.5) / 6.0
			pts.append(c + Vector3(0, 0, -r * cos(a)))
			rr.append(r * sin(a))
		tube(pts, rr, 8, col, col, 1.0, Vector3.UP, light)

	func arrays() -> Array:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_CUSTOM0] = custom
		arr[Mesh.ARRAY_INDEX] = idx
		if preload("res://scripts/world/life/creature_ec.gd").on():   # (as ECurve cages - made once: its meta "ec")
			if not has_meta("ec"):
				preload("res://scripts/world/life/creature_ec.gd").cage_part(self, {"mat": "creature.sky_whale", "name": "skin", "nearest": {Mesh.ARRAY_CUSTOM0: [2, 3]}}, arr)
			return get_meta("ec")["arrays"]
		return arr


## The arrays as a mesh (the main thread).
static func mesh_of(arrays: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m
