class_name LodDriver
extends RefCounted
## Feeds the morphing levels of detail (LodMorph, shaders/world/lod_morph.gdshaderinc):
## each frame the main camera's number (frame(): lod_g - its projection's level-of-
## detail multiplier x the viewport's mesh_lod_threshold (the Detail setting) / its
## width, as the engine scales a mesh's errors by), and each big model's box
## (bind(): its mesh's box in its own space and its lod_bias, as instance
## uniforms). The level is the engine's choice; select() works out its number
## the same way (the shader's sums, in GDScript: tests, tools).

static var g := 0.0


## (Each frame - Cosmos) The main camera's number for the shaders.
static func frame(vp: Viewport) -> void:
	if vp == null:
		return
	var cam := vp.get_camera_3d()
	if cam == null:
		return
	var w := float(vp.get_visible_rect().size.x)
	var ng := number(cam, vp.mesh_lod_threshold, w)
	if not is_equal_approx(ng, g):
		g = ng
		RenderingServer.global_shader_parameter_set("lod_g", g)


## lod_g for a camera, the threshold (px) and the viewport's width (px).
static func number(cam: Camera3D, threshold: float, width: float) -> float:
	return cam.get_camera_projection().get_lod_multiplier() * threshold / maxf(width, 1.0)


static var _is_compat := -1


static func _compat() -> bool:
	if _is_compat < 0:
		_is_compat = 1 if str(ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method")) == "gl_compatibility" or RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0
	return _is_compat == 1


## A big model's node told its mesh's box (its levels' morph needs it - the
## engine measures from it). Again whenever its mesh changes.
static func bind(gi: GeometryInstance3D) -> void:
	if gi == null or _compat():
		return   # (the web's renderer: no morph - lod_morph.gdshaderinc has no instance uniforms there)
	var box := gi.get_aabb()
	if box.size == Vector3.ZERO:
		return
	box = box.grow(gi.extra_cull_margin)
	gi.set_instance_shader_parameter("lod_box_c", Vector4(box.get_center().x, box.get_center().y, box.get_center().z, gi.lod_bias))
	gi.set_instance_shader_parameter("lod_box_h", Vector4(box.size.x * 0.5, box.size.y * 0.5, box.size.z * 0.5, 1.0))


## The number the engine (and the shader) picks a mesh's level by: `box` the mesh's
## box in its own space, `xf` its node's transform, `cam` the main camera's
## transform, `lod_g` frame()'s number, `bias` its lod_bias.
## (Checked against the engine's picks: a mesh with known levels seen from many places,
## fields of view, Details, scales and biases - every pick the same.)
static func select(box: AABB, xf: Transform3D, cam: Transform3D, lod_g: float, bias := 1.0) -> float:
	var wb := xf * box
	var eye := cam.origin
	var dist := eye.distance_to(eye.clamp(wb.position, wb.end))   # (to the nearest point of its box: 0 inside it - the engine's measure)
	var sc := xf.basis.get_scale().abs()
	return dist * lod_g / (maxf(sc.x, maxf(sc.y, sc.z)) * bias)
