class_name CreatureLook
extends RefCounted
## The animals' kit (CosmosCreature builds a species with it - CosmosFauna's table -
## and walks it, swings its legs, flaps its wings): a body, legs on hip pivots, a neck
## and head (glowing eyes, ears, horns, antlers, a crest), a shell or a cap, wings,
## tentacles, a tail - shared unit meshes (a ball, a limb, a cone) scaled, in the
## species' patterned skin (creature.gdshader: c1, c2, pattern, glow).
## (The fox, the mushroom mammoth, the dragonfly and the aeromanta have models of their own.)
## Edited live in Morpheas (Talos): this file is the "Animals' kit" entry's source.

const SHADER := preload("res://shaders/world/creature.gdshader")
const EYE_GLOW := 2.5
const SEEN := 220.0             # m: a part drawn within this

static var _ball: SphereMesh
static var _limb: CapsuleMesh
static var _cone: CylinderMesh


## A species `params.kind` (CosmosFauna.species) built standing (a node, off the tree).
static func build(_seed: int, params: Dictionary) -> Node3D:
	var k: Dictionary = params["kind"]
	var s: float = float(k["size"]) * float(k["scale"])
	var root := Node3D.new()
	root.name = str(k.get("name", "Creature"))
	var holder := Node3D.new()
	holder.scale = Vector3.ONE * s
	root.add_child(holder)
	var b: Vector3 = k["body"]
	var body := Node3D.new()
	body.position.y = (float(k["leg_len"]) if int(k["legs"]) > 0 else b.y * 0.45) + b.y * 0.35
	holder.add_child(body)
	dress(body, k, material(k))
	return root


## The species' skin.
static func material(k: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("c1", k["c1"])
	m.set_shader_parameter("c2", k["c2"])
	m.set_shader_parameter("pattern", int(k["pattern"]))
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	m.set_shader_parameter("glow", float(k.get("glow", 0.0)))
	return m


## The shared unit meshes: [ball, limb, cone] (made once).
static func meshes() -> Array:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = 0.5
		_ball.height = 1.0
		_ball.radial_segments = 14
		_ball.rings = 8
		_limb = CapsuleMesh.new()
		_limb.radius = 0.5
		_limb.height = 2.0
		_limb.radial_segments = 8
		_limb.rings = 2
		_cone = CylinderMesh.new()
		_cone.top_radius = 0.0
		_cone.bottom_radius = 0.5
		_cone.height = 1.0
		_cone.radial_segments = 8
	return [_ball, _limb, _cone]


## A species' parts into its `body` (a node at its hips' height): {legs [[pivot, gait phase]],
## head, tail (or null), wings [[pivot, side]], tentacles [[pivot, angle]]}.
static func dress(body: Node3D, k: Dictionary, mat: Material) -> Dictionary:
	var ms := meshes()
	var ball: Mesh = ms[0]
	var limb: Mesh = ms[1]
	var cone: Mesh = ms[2]
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color.BLACK
	eye.emission_enabled = true
	eye.emission = k["eyes"] * EYE_GLOW
	var b: Vector3 = k["body"]
	var legs: Array = []
	var wings: Array = []
	var tentacles: Array = []
	var head: Node3D
	var tail: Node3D = null
	var ll: float = k["leg_len"]
	_part(mat, ball, body, Vector3.ZERO, b)
	if k["crest"]:
		_part(mat, cone, body, Vector3(0, b.y * 0.5, 0), Vector3(0.12, b.y * 0.6, b.z * 0.6))
	# Legs: pairs along the body.
	var pairs: int = int(k["legs"]) / 2
	for i in pairs:
		var z := 0.0 if pairs == 1 else lerpf(-b.z * 0.32, b.z * 0.32, float(i) / (pairs - 1))
		for side in [-1.0, 1.0]:
			var piv := Node3D.new()
			piv.position = Vector3(side * b.x * 0.38, 0.0, z)
			body.add_child(piv)
			_part(mat, limb, piv, Vector3(0, -ll * 0.5 - b.y * 0.1, 0), Vector3(k["leg_w"], (ll + b.y * 0.3) * 0.5, k["leg_w"]))
			if k.get("splay", false):
				piv.rotation.z = side * 0.75   # (an insect's legs, out to the sides)
			legs.append([piv, (0.0 if side < 0 else PI) + i * PI * 0.5])
	# Neck and head (forward is -z).
	var neck: float = k["neck"]
	var hs: float = k["head"]
	head = Node3D.new()
	head.position = Vector3(0, b.y * 0.25 + neck * 0.7, -b.z * 0.5 - neck * 0.3)
	body.add_child(head)
	if neck > 0.15:
		var n := _part(mat, limb, body, (head.position + Vector3(0, 0, -b.z * 0.35)) * 0.5, Vector3(hs * 0.45, neck * 0.45 + 0.1, hs * 0.45))
		n.rotation.x = -0.5
	_part(mat, ball, head, Vector3.ZERO, Vector3(hs, hs * 0.85, hs * 1.1))
	if float(k["snout"]) > 0.1:
		_part(mat, ball, head, Vector3(0, -hs * 0.1, -hs * 0.55), Vector3(hs * 0.6, hs * 0.5, float(k["snout"]) + hs * 0.4))
	for side in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = ball
		e.material_override = eye
		e.position = Vector3(side * hs * 0.3, hs * 0.18, -hs * 0.42)
		e.scale = Vector3.ONE * hs * 0.22
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(e)
	if float(k.get("ears", 0.0)) > 0.0:
		for side in [-1.0, 1.0]:
			var ear := _part(mat, cone, head, Vector3(side * hs * 0.25, hs * 0.5, hs * 0.15), Vector3(hs * 0.18, float(k["ears"]), hs * 0.1))
			ear.rotation = Vector3(0.35, 0, -side * 0.25)
	if float(k.get("antlers", 0.0)) > 0.0:
		var a: float = k["antlers"]
		for side in [-1.0, 1.0]:
			var beam := _part(mat, limb, head, Vector3(side * hs * 0.35, hs * 0.5 + a * 0.35, hs * 0.2), Vector3(0.05, a * 0.4, 0.05))
			beam.rotation = Vector3(0.45, 0, -side * 0.55)
			for t in 3:
				var tine := _part(mat, cone, head, Vector3(side * (hs * 0.35 + a * (0.12 + t * 0.12)), hs * 0.5 + a * (0.3 + t * 0.2), hs * 0.2 + a * 0.1 * t), Vector3(0.06, a * 0.3, 0.06))
				tine.rotation = Vector3(-0.3, 0, -side * 0.2)
	if float(k.get("shell", 0.0)) > 0.0:
		var sh: float = k["shell"]
		_part(mat, ball, body, Vector3(0, b.y * 0.2, 0), Vector3(b.x * 1.18, b.y * (0.6 + 0.5 * sh), b.z * 1.08))
	if float(k.get("cap", 0.0)) > 0.0:
		var cap := MeshInstance3D.new()
		var cm := StandardMaterial3D.new()
		cm.albedo_color = k["c2"]
		cm.roughness = 0.7
		cap.mesh = ball
		cap.material_override = cm
		cap.position = Vector3(0, b.y * 0.55, 0)
		cap.scale = Vector3(b.x * 1.8, 0.35 + b.y * 0.3, b.z * 1.15) * float(k["cap"])
		cap.visibility_range_end = 220.0
		body.add_child(cap)
	if float(k.get("wings", 0.0)) > 0.0:
		var span: float = k["wings"]
		for side in [-1.0, 1.0]:
			var piv := Node3D.new()
			piv.position = Vector3(side * b.x * 0.35, b.y * 0.2, -b.z * 0.05)
			body.add_child(piv)
			_part(mat, ball, piv, Vector3(side * span * 0.5, 0, 0), Vector3(span, 0.05, b.z * 0.75))
			wings.append([piv, side])
	for i in int(k.get("tentacles", 0)):
		var a := TAU * i / float(k["tentacles"])
		var piv := Node3D.new()
		piv.position = Vector3(cos(a) * b.x * 0.3, -b.y * 0.3, sin(a) * b.z * 0.3)
		body.add_child(piv)
		_part(mat, limb, piv, Vector3(0, -0.6, 0), Vector3(0.05, 0.6, 0.05))
		tentacles.append([piv, a])
	for h in int(k["horns"]):
		var side := -1.0 if h == 0 else 1.0
		var horn := _part(mat, cone, head, Vector3(side * hs * 0.3, hs * 0.55, 0), Vector3(hs * 0.18, hs * 0.9, hs * 0.18))
		horn.rotation.z = -side * 0.4
	if float(k["tail"]) > 0.15:
		tail = Node3D.new()
		tail.position = Vector3(0, b.y * 0.1, b.z * 0.5)
		body.add_child(tail)
		var t := _part(mat, cone, tail, Vector3(0, 0, float(k["tail"]) * 0.5), Vector3(b.x * 0.35, float(k["tail"]), b.x * 0.35))
		t.rotation.x = PI * 0.5 + 0.3
	return {"legs": legs, "head": head, "tail": tail, "wings": wings, "tentacles": tentacles}


static func _part(mat: Material, mesh: Mesh, parent: Node3D, at: Vector3, size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.scale = size
	mi.visibility_range_end = SEEN
	if size.length() < 0.5:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
