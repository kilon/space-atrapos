extends CanvasLayer
## The HUD on foot, seen on the inside of the automaton's visor (hud_visor.gdshader): the HUD's layers (CosmosHud's, the
## 2D-made one, the tutorial's) draw into a screen of their own - CanvasLayer.custom_viewport, so nothing in them is moved
## or knows of it, and the mouse works on them as before - and that's shown over the world as a hologram, as see-through
## as Settings.hud_clear() says (Settings > Display > HUD transparency; 50 % at first). It stands still
## on the screen however the head turns (the user, 2026-12-24: trailing behind was disorienting), and comes on when you
## stand up from the seat. In the pilot's seat: the HUD drawn straight, as ever.
## A child "HudVisor" of the Cosmos, made when missing (CosmosHud._process -> ensure). No class_name: loaded by path.

const SHADER := preload("res://shaders/hud_visor.gdshader")
const BOOT_S := 0.55


static func ensure(cosmos: Node) -> CanvasLayer:
	var v := cosmos.get_node_or_null("HudVisor") as CanvasLayer
	if v == null:
		v = CanvasLayer.new()
		v.set_script(load("res://scripts/world/player/hud_visor.gd"))
		v.name = "HudVisor"
		v.layer = 1
		v.process_mode = Node.PROCESS_MODE_ALWAYS
		v.process_priority = 30   # (after the camera and the HUD)
		cosmos.add_child(v)
	return v


func _ready() -> void:
	if get_node_or_null("Screen") == null:
		var vp := SubViewport.new()
		vp.name = "Screen"
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.gui_disable_input = true
		vp.size_2d_override_stretch = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var glass := ColorRect.new()
		glass.name = "Glass"
		glass.set_anchors_preset(Control.PRESET_FULL_RECT)
		glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glass.visible = false
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("hud", vp.get_texture())
		glass.material = m
		add_child(glass)


## The layers of the HUD.
func layers() -> Array:
	var c := get_parent()
	var out := []
	for l in [(c.get("hud") as Node).get_parent() if c.get("hud") else null, c.get("hud2d"), c.get("tutor")]:
		if l is CanvasLayer and is_instance_valid(l):
			out.append(l)
	return out


func _process(delta: float) -> void:
	var c := get_parent()
	var vp := get_node_or_null("Screen") as SubViewport
	var glass := get_node_or_null("Glass") as ColorRect
	if vp == null or glass == null:
		return
	var on: bool = c.get("built") == true and is_instance_valid(c.get("walker")) and c.get("walker") != null
	if on != bool(get_meta("on", false)):
		set_meta("on", on)
		set_meta("boot", 0.0)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_send(vp if on else null)
	glass.visible = on and layers().any(func(l: CanvasLayer): return l.visible)
	if not on:
		return
	# (as the window: its own pixels, the HUD's units)
	var root := get_viewport()
	var see := root.get_visible_rect().size
	var px := Vector2i((see * root.get_final_transform().get_scale()).round()).max(Vector2i(2, 2))
	if vp.size != px:
		vp.size = px
	if vp.size_2d_override != Vector2i(see):
		vp.size_2d_override = Vector2i(see)
	if vp.msaa_2d != root.msaa_2d:
		vp.msaa_2d = root.msaa_2d
	var m := glass.material as ShaderMaterial
	var boot := minf(float(get_meta("boot", 1.0)) + delta / BOOT_S, 1.0)
	set_meta("boot", boot)
	m.set_shader_parameter("boot", boot)
	m.set_shader_parameter("clear", Settings.hud_clear())


## The HUD's layers drawn into `vp` (null: the window again - a layer won't take null once it's had one).
func _send(vp: Viewport) -> void:
	for l: CanvasLayer in layers():
		if vp != null and l.custom_viewport != vp:
			l.custom_viewport = vp
		elif vp == null and l.custom_viewport != null and l.custom_viewport != get_viewport():
			l.custom_viewport = get_viewport()


func _exit_tree() -> void:
	_send(null)
	set_meta("on", false)
