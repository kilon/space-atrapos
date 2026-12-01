class_name GateLook
extends RefCounted
## A jump gate's look (CosmosGate places it and jumps you): its model - art/models/gate/gate.glb, an ECurve object
## (the ring and its lit band revolved, eight pods extruded; modelled in Morpheas) - dressed in its owner's colour,
## its field swirling across the ring (gate.gdshader on a quad: an effect, not a solid).

const RADIUS := 320.0
const SHADER := preload("res://shaders/world/gate.gdshader")
const MODEL := "res://art/models/gate/gate.glb"


## A gate (a node of its own, off the tree): params {accent (its owner's colour), noise}.
static func build(_seed: int, params: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Gate"
	dress(root, params)
	return root


## Its model's solids (Ring, Band, Pod1..8) into `root`, in its materials, and its field.
static func dress(root: Node3D, params: Dictionary) -> void:
	var accent: Color = params.get("accent", Color(0.6, 0.8, 1.0))
	var noise: Texture3D = params.get("noise")
	var ring_mat := CosmosStation._mat(Color(0.5, 0.52, 0.56), 0.7, 0.4)
	var lit := CosmosStation._mat(accent, 0.0, 0.5, accent * 4.0)
	var pod_mat := CosmosStation._mat(Color(0.3, 0.31, 0.34), 0.7, 0.5)
	var model := _model()
	if model:
		for c in model.get_children():
			model.remove_child(c)
			c.owner = null   # (the model's scene no more: the gate's)
			root.add_child(c)
			for mi: MeshInstance3D in ([c] if c is MeshInstance3D else []) + c.find_children("*", "MeshInstance3D", true, false):
				var n := str(mi.name)
				mi.material_override = ring_mat if n.begins_with("Ring") else (lit if n.begins_with("Band") else pod_mat)
		model.free()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tint", accent.lerp(Color(0.6, 0.9, 1.0), 0.5))
	m.set_shader_parameter("noise_tex", noise)
	var q := QuadMesh.new()
	q.size = Vector2(RADIUS * 2.0, RADIUS * 2.0)
	var field := MeshInstance3D.new()
	field.name = "Field"
	field.mesh = q
	field.material_override = m
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(field)


## (the title: CosmosWarm) Its model loaded on a worker now - the first gate built doesn't wait for the file.
static func start() -> void:
	ModelParts.request(MODEL)


## Its model (its variant saved in Morpheas if there is one - ModelParts) as a node of its own.
static func _model() -> Node3D:
	var ps := ModelParts.now(MODEL)
	return ps.instantiate() as Node3D if ps else null
