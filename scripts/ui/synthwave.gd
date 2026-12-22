class_name Synthwave
extends Control
## Title-screen backdrop: a banded sun sinking behind wireframe mountains and a palace city, its light on a glossy
## perspective grid running toward you, gas clouds and stars above - one full-screen shader (title_backdrop.gdshader).

const SHADER := preload("res://shaders/title_backdrop.gdshader")


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	material = m
	var stars := get_parent().get_node_or_null("Starfield") as CanvasItem   # (it has stars of its own)
	if stars:
		stars.hide()
		stars.process_mode = Node.PROCESS_MODE_DISABLED


func _process(_delta: float) -> void:
	# Parent is a CanvasLayer (no anchors): follow the window size.
	var s := get_viewport_rect().size
	if s != size or not has_meta("sized"):
		set_meta("sized", true)
		size = s
		(material as ShaderMaterial).set_shader_parameter("aspect", s.x / maxf(s.y, 1.0))
		(material as ShaderMaterial).set_shader_parameter("px", 1.0 / maxf(s.y, 1.0))
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(_white(), Rect2(Vector2.ZERO, size), false)


## A white texture to stretch (a plain rect has no UVs of its own).
static func _white() -> Texture2D:
	if _tex == null:
		var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_tex = ImageTexture.create_from_image(im)
	return _tex


static var _tex: Texture2D = null
