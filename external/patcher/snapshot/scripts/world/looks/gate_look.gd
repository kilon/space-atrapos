class_name GateLook
extends RefCounted
## A jump gate's look (CosmosGate places it and jumps you): a great ring, a lit band
## inside it in its owner's colour, its field swirling across it (gate.gdshader), eight
## pods round it.
## Edited live in Morpheas (Talos): this file is the "Jump gates" entry's source.

const RADIUS := 320.0
const SHADER := preload("res://shaders/world/gate.gdshader")

## The whole gate's properties (AssetProps - Morpheas's Properties tab), each at a default that is the gate as the
## game makes it (the game passes none).
const PROPS := [
	["Whole gate", [
		["gate_scale", 1.0, 0.3, 2.5, "The whole gate's size: its ring, band, field and pods together (x its own)."],
		["gate_tilt", 0.0, -60.0, 60.0, "The gate tilted back (degrees): its opening facing up or down."],
		["owner_mix", 0.0, 0.0, 1.0, "Its owner's colour faded towards the field's own blue (1 none of the owner's)."],
	]],
]

## Its parts (AssetParts): the ring, the lit band and field inside it, the pods round it.
const PARTS := [
	["ring", "Ring", "Gate rings", [
		["Frame", [
			["ring_thickness", 34.0, 8.0, 120.0, "How thick the ring is, outward from the opening (m)."],
			["ring_segments", 96, 8, 192, "The ring's segments round the circle: fewer for a many-sided frame."],
			["ring_sides", 16, 3, 32, "The sides round the ring's cross-section: 4 a square beam, many a round tube."],
			["ring_squash", 1.0, 0.3, 3.0, "The ring's depth along the way through it (x its own): a flat hoop or a deep tunnel."],
			["ring_arc", 1.0, 0.25, 1.0, "How much of the circle the ring closes (1 whole; less leaves it open)."],
			["ring_offset", 0.0, -100.0, 100.0, "The ring moved along the way through, ahead of or behind the field (m)."],
			["ring_spin", 0.0, -180.0, 180.0, "The ring turned round its opening (degrees): where an open ring's gap falls."],
		]],
		["Finish", [
			["ring_grey", 0.5, 0.05, 1.0, "How light the ring's metal is."],
			["ring_metal", 0.7, 0.0, 1.0, "How metallic the ring is."],
			["ring_rough", 0.4, 0.0, 1.0, "How rough the ring's surface is (0 a mirror)."],
			["ring_tint", 0.0, 0.0, 1.0, "The ring painted towards its owner's colour."],
			["ring_glow", 0.0, 0.0, 2.0, "The ring's metal lit from within in its owner's colour."],
			["ring_cool", 0.0, -1.0, 1.0, "The ring's grey cooler, towards blue (over 0), or warmer, towards brass (under 0)."],
			["ring_inner", 0, ["round", "faceted"], "The ring's inner face: smooth or in facets."],
			["ring_wobble", 0.0, 0.0, 30.0, "The ring's circle made uneven, in and out round it (m): a worn, hand-built look."],
		]],
	]],
	["band", "Band and field", "Gate fields", [
		["Band", [
			["band_width", 5.0, 1.0, 30.0, "The lit band's width (m), round the inside of the ring."],
			["band_inset", 3.0, -10.0, 40.0, "How far in from the ring's opening the band runs (m)."],
			["band_sides", 6, 3, 24, "The sides round the band's cross-section."],
			["band_glow", 4.0, 0.0, 12.0, "How brightly the band shines (x its colour)."],
			["band_white", 0.0, 0.0, 1.0, "The band's light whiter: its owner's colour washed out."],
			["band_count", 1, 1, 4, "Lit bands, one inside another."],
			["band_offset", 0.0, -60.0, 60.0, "The band moved along the way through the ring (m)."],
		]],
		["Field", [
			["field_size", 1.0, 0.3, 1.2, "The field's size (x the opening)."],
			["field_tint", 0.5, 0.0, 1.0, "The field's colour: its owner's (0) to the field's own blue (1)."],
			["field_light", 1.0, 0.2, 3.0, "How bright the field's colour is (x its own)."],
			["field_offset", 0.0, -60.0, 60.0, "The field moved along the way through the ring (m)."],
			["field_tilt", 0.0, -45.0, 45.0, "The field tilted in the ring (degrees)."],
			["field_detail", 1, 1, 32, "The field's mesh in rows and columns: more to bend it smoothly."],
			["field_shape", 0, ["square", "diamond"], "The field's sheet: square to the ring, or turned a quarter."],
			["field_stretch", 1.0, 0.5, 2.0, "The field's width against its height (1 square)."],
		]],
	]],
	["pods", "Pods", "Gate pods", [
		["Layout", [
			["pod_count", 8, 2, 24, "The pods round the ring."],
			["pod_distance", 30.0, -40.0, 120.0, "How far out from the opening the pods stand (m past the ring's inside)."],
			["pod_phase", 0.0, -180.0, 180.0, "The pods turned round the ring (degrees): where the first one stands."],
			["pod_offset", 0.0, -120.0, 120.0, "The pods moved along the way through the ring (m)."],
			["pod_pairs", 0, ["single", "paired"], "Each pod alone, or two side by side."],
		]],
		["Body", [
			["pod_width", 40.0, 8.0, 120.0, "Each pod's width along the ring (m)."],
			["pod_height", 40.0, 8.0, 120.0, "Each pod's height, out from the ring (m)."],
			["pod_length", 60.0, 10.0, 200.0, "Each pod's length along the way through (m)."],
			["pod_shape", 0, ["box", "drum", "ball"], "Each pod's shape."],
			["pod_lean", 0.0, -45.0, 45.0, "Each pod leaning round the ring (degrees)."],
			["pod_grey", 0.3, 0.05, 1.0, "How light the pods' metal is."],
			["pod_metal", 0.7, 0.0, 1.0, "How metallic the pods are."],
			["pod_rough", 0.5, 0.0, 1.0, "How rough the pods' surface is."],
			["pod_lamps", 0.0, 0.0, 4.0, "The pods lit in their owner's colour (0 dark)."],
			["pod_tint", 0.0, 0.0, 1.0, "The pods painted towards their owner's colour."],
		]],
	]],
]


## A gate (a node of its own, off the tree): params {accent (its owner's colour), noise, props (its properties'
## values - AssetProps.values; none: the gate as the game makes it)}.
static func build(_seed: int, params: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Gate"
	dress(root, params)
	return root


## Its ring, band, field and pods into `root`.
static func dress(root: Node3D, params: Dictionary) -> void:
	var P: Dictionary = params.get("props", {})
	var accent: Color = params.get("accent", Color(0.6, 0.8, 1.0))
	if float(P.get("owner_mix", 0.0)) != 0.0:
		accent = accent.lerp(Color(0.6, 0.9, 1.0), float(P.get("owner_mix", 0.0)))
	var noise: Texture3D = params.get("noise")
	var k := float(P.get("gate_scale", 1.0))
	var R := RADIUS * k
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(float(P.get("gate_tilt", 0.0))))
	var ring_rot := tilt * Basis(Vector3.RIGHT, PI * 0.5)
	# The ring.
	var t := TorusMesh.new()
	t.inner_radius = R
	t.outer_radius = R + float(P.get("ring_thickness", 34.0)) * k
	t.rings = int(P.get("ring_segments", 96))
	t.ring_segments = int(P.get("ring_sides", 16))
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = _arc(t, float(P.get("ring_arc", 1.0)), float(P.get("ring_squash", 1.0)), int(P.get("ring_inner", 0)) == 1, R, float(P.get("ring_wobble", 0.0)) * k)
	var grey := float(P.get("ring_grey", 0.5))
	var rc := Color(grey, grey + 0.02, grey + 0.06) if grey != 0.5 else Color(0.5, 0.52, 0.56)
	if float(P.get("ring_cool", 0.0)) != 0.0:
		var cv := float(P.get("ring_cool", 0.0))
		rc = rc.lerp(Color(0.4, 0.5, 0.75) if cv > 0.0 else Color(0.7, 0.55, 0.3), absf(cv) * 0.7)
	if float(P.get("ring_tint", 0.0)) != 0.0:
		rc = rc.lerp(accent, float(P.get("ring_tint", 0.0)))
	var rglow := accent * float(P.get("ring_glow", 0.0)) if float(P.get("ring_glow", 0.0)) != 0.0 else Color.BLACK
	ring.material_override = CosmosStation._mat(rc, float(P.get("ring_metal", 0.7)), float(P.get("ring_rough", 0.4)), rglow)
	ring.basis = ring_rot * Basis(Vector3.UP, deg_to_rad(float(P.get("ring_spin", 0.0)))) if float(P.get("ring_spin", 0.0)) != 0.0 else ring_rot
	ring.position = tilt * Vector3(0, 0, float(P.get("ring_offset", 0.0)) * k)
	ring.set_meta("asset_part", "ring")
	if P.is_empty():
		ring.rotation.x = PI * 0.5   # (as the game's: the very same transform)
	root.add_child(ring)
	var joints: Array = []   # (where its parts meet: AssetParts' joints - Morpheas: kept in the root's meta "joints")
	if not P.is_empty():
		root.set_meta("joints", joints)
	# The lit band(s).
	var bw := float(P.get("band_width", 5.0)) * k
	var bi := float(P.get("band_inset", 3.0)) * k
	for b in int(P.get("band_count", 1)):
		var t2 := TorusMesh.new()
		t2.inner_radius = R - bi - b * (bw + 7.0 * k)
		t2.outer_radius = t2.inner_radius + bw
		t2.rings = 96
		t2.ring_segments = int(P.get("band_sides", 6))
		var lit := MeshInstance3D.new()
		lit.name = "Band" if b == 0 else "Band%d" % b
		lit.mesh = t2
		var bc := accent.lerp(Color.WHITE, float(P.get("band_white", 0.0))) if float(P.get("band_white", 0.0)) != 0.0 else accent
		lit.material_override = CosmosStation._mat(bc, 0.0, 0.5, bc * float(P.get("band_glow", 4.0)))
		lit.basis = ring_rot
		lit.position = tilt * Vector3(0, 0, float(P.get("band_offset", 0.0)) * k)
		if P.is_empty():
			lit.rotation.x = PI * 0.5
		lit.set_meta("asset_part", "band#light" if b == 0 else "band#light%d" % b)
		joints.append(["ring", lit.get_meta("asset_part"), tilt * Vector3(0, t2.inner_radius, 0), tilt * Vector3(0, -1, 0), tilt * Vector3(0, 0, 1)])
		root.add_child(lit)
	# The field across it.
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var tint := accent.lerp(Color(0.6, 0.9, 1.0), float(P.get("field_tint", 0.5)))
	if float(P.get("field_light", 1.0)) != 1.0:
		tint = Color(tint.r * float(P["field_light"]), tint.g * float(P["field_light"]), tint.b * float(P["field_light"]), tint.a)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("noise_tex", noise)
	var q := QuadMesh.new()
	var fs := R * 2.0 * float(P.get("field_size", 1.0))
	q.size = Vector2(fs * float(P.get("field_stretch", 1.0)), fs)
	q.subdivide_width = int(P.get("field_detail", 1)) - 1
	q.subdivide_depth = int(P.get("field_detail", 1)) - 1
	var field := MeshInstance3D.new()
	field.name = "Field"
	field.mesh = q
	field.material_override = m
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.set_meta("asset_part", "band#field")
	joints.append(["ring", "band#field", tilt * Vector3(0, R, 0), tilt * Vector3(0, -1, 0.37).normalized(), tilt * Vector3(0.61, 0, 1).normalized()])
	if not P.is_empty():
		field.basis = tilt * Basis(Vector3.RIGHT, deg_to_rad(float(P.get("field_tilt", 0.0)))) * Basis(Vector3.BACK, PI * 0.25 * int(P.get("field_shape", 0)))
		field.position = tilt * Vector3(0, 0, float(P.get("field_offset", 0.0)) * k)
	root.add_child(field)
	# The pods round it.
	var n := int(P.get("pod_count", 8))
	var pairs := int(P.get("pod_pairs", 0)) == 1
	var size := Vector3(float(P.get("pod_height", 40.0)), float(P.get("pod_width", 40.0)), float(P.get("pod_length", 60.0))) * k   # (x out from the ring, y along it)
	var pod_mesh := _pod(int(P.get("pod_shape", 0)), size)
	var pg := float(P.get("pod_grey", 0.3))
	var pc := Color(pg, pg + 0.01, pg + 0.04) if pg != 0.3 else Color(0.3, 0.31, 0.34)
	if float(P.get("pod_tint", 0.0)) != 0.0:
		pc = pc.lerp(accent, float(P.get("pod_tint", 0.0)))
	var pglow := accent * float(P.get("pod_lamps", 0.0)) if float(P.get("pod_lamps", 0.0)) != 0.0 else Color.BLACK
	var phase := deg_to_rad(float(P.get("pod_phase", 0.0)))
	for i in n:
		var a := TAU * i / float(n) + phase
		for side in ([-1.0, 1.0] if pairs else [0.0]):
			var pod := MeshInstance3D.new()
			pod.name = "Pod%d" % i if side == 0.0 else "Pod%d%s" % [i, "a" if side < 0.0 else "b"]
			pod.mesh = pod_mesh if not P.is_empty() else CosmosStation._box(Vector3(40, 40, 60))
			pod.material_override = CosmosStation._mat(pc, float(P.get("pod_metal", 0.7)), float(P.get("pod_rough", 0.5)), pglow)
			var aa: float = a + side * (size.y * 0.7) / R
			pod.position = Vector3(cos(aa), sin(aa), 0) * (R + float(P.get("pod_distance", 30.0)) * k)
			pod.rotation.z = aa
			if not P.is_empty():
				pod.position = tilt * (pod.position + Vector3(0, 0, float(P.get("pod_offset", 0.0)) * k))
				pod.basis = tilt * Basis(Vector3.BACK, aa) * Basis(Vector3.UP, deg_to_rad(float(P.get("pod_lean", 0.0))))
			var pid := "pods#%d" % i if side == 0.0 else "pods#%d%s" % [i, "a" if side < 0.0 else "b"]
			pod.set_meta("asset_part", pid)
			root.add_child(pod)
			# (its joint: its foot on the ring, its frame aslant - a pod's a box: its shaping has its breadth to work on)
			var o := (pod.basis * Vector3.RIGHT).normalized()
			joints.append(["ring", pid, pod.position - o * size.x * 0.5, (o + pod.basis * Vector3(0, 0.37, 0.61)).normalized(), pod.basis * Vector3.BACK])


## The ring's torus (as the game's when whole, round and as deep as wide), or opened to `arc` of the circle,
## squashed along its axis, its inner face faceted, its circle made uneven (`wobble` m).
static func _arc(t: TorusMesh, arc: float, squash: float, facets: bool, R: float, wobble: float) -> Mesh:
	if arc >= 1.0 and squash == 1.0 and not facets and wobble == 0.0:
		return t
	var a: Array = t.get_mesh_arrays()
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in vs.size():
		var v := vs[i]
		v.y *= squash
		if facets:
			var rr := Vector2(v.x, v.z).length()
			if rr < R + 2.0:
				v.y = snappedf(v.y, 4.0)
		if wobble != 0.0:   # (the circle in and out: three lobes and five)
			var an := atan2(v.z, v.x)
			var dr := wobble * (sin(an * 3.0) * 0.6 + sin(an * 5.0 + 1.3) * 0.4)
			v += Vector3(cos(an), 0, sin(an)) * dr
		vs[i] = v
		ns[i] = Vector3(ns[i].x, ns[i].y / maxf(squash, 0.01), ns[i].z).normalized()
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_TANGENT] = null
	if arc < 1.0:   # (only the triangles within the arc - their corners their own, the rest of the points gone)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var kv := PackedVector3Array()
		var kn := PackedVector3Array()
		var ku := PackedVector2Array()
		for j in range(0, idx.size(), 3):
			var c := (vs[idx[j]] + vs[idx[j + 1]] + vs[idx[j + 2]]) / 3.0
			if fposmod(atan2(c.z, c.x), TAU) <= TAU * arc:
				for e in 3:
					kv.append(vs[idx[j + e]])
					kn.append(ns[idx[j + e]])
					if not uv.is_empty():
						ku.append(uv[idx[j + e]])
		a = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = kv
		a[Mesh.ARRAY_NORMAL] = kn
		if not ku.is_empty():
			a[Mesh.ARRAY_TEX_UV] = ku
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## A pod's mesh: a box (the game's), a drum or a ball.
static func _pod(shape: int, size: Vector3) -> Mesh:
	match shape:
		1:
			var c := CylinderMesh.new()
			c.top_radius = size.x * 0.5
			c.bottom_radius = size.x * 0.5
			c.height = size.y
			c.radial_segments = 16
			c.rings = 1
			return c
		2:
			var s := SphereMesh.new()
			s.radius = size.x * 0.5
			s.height = size.y
			s.radial_segments = 16
			s.rings = 8
			return s
	return CosmosStation._box(size)
