class_name StarLook
extends RefCounted
## The system's star's look (CosmosStar places it): a boiling sphere (star.gdshader:
## its StarGen colours - dark, mid, hot) and two glows round it seen from anywhere in
## the system (glow.gdshader: the corona's colour).
## Edited live in Morpheas (Talos): this file is the "Stars" entry's source.

const SHADER := preload("res://shaders/world/star.gdshader")
const GLOW := preload("res://shaders/world/glow.gdshader")
const SEGMENTS := 96            # round the sphere
const HALO := [5.0, 0.9, 0.2]   # the near glow: [size (x the radius), intensity, core]
const GLARE := [16.0, 0.12, 0.0]   # the far one


## A star (a node of its own, off the tree): params {radius, color, spec (Galaxy.star_spec), noise}.
static func build(_seed: int, params: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Star"
	dress(root, params)
	return root


## Its body and glows into `root`.
static func dress(root: Node3D, params: Dictionary) -> void:
	var radius := float(params.get("radius", 8000.0))
	var color: Color = params.get("color", Color(1.0, 0.9, 0.6))
	var spec: Dictionary = params.get("spec", {})
	var noise: Texture3D = params.get("noise")
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("c_dark", spec.get("c_dark", color.darkened(0.6)))
	m.set_shader_parameter("c_mid", spec.get("c_mid", color))
	m.set_shader_parameter("c_hot", spec.get("c_hot", color.lightened(0.6)))
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = SEGMENTS
	s.rings = SEGMENTS >> 1
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = s
	body.material_override = m
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body)
	for g in [[radius * HALO[0], HALO[1], HALO[2]], [radius * GLARE[0], GLARE[1], GLARE[2]]]:
		var gm := ShaderMaterial.new()
		gm.shader = GLOW
		gm.set_shader_parameter("tint", spec.get("c_corona", color))
		gm.set_shader_parameter("intensity", g[1])
		gm.set_shader_parameter("core", g[2])
		var q := QuadMesh.new()
		q.size = Vector2(g[0], g[0])
		var glow := MeshInstance3D.new()
		glow.mesh = q
		glow.material_override = gm
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.extra_cull_margin = g[0]
		root.add_child(glow)
