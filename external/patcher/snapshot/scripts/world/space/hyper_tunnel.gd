extends CanvasLayer
## The hyperdrive's tunnel (Hyperdrive starts it - no class name: loaded by path,
## hot-reloads): over the whole screen, on the tree's root so it lives through the
## scene change - a flash, then a tube of streaking starlight round a camera of its
## own (a SubViewport with a world of its own: hyper_tunnel.gdshader on the tube's
## inside, bloom on), rushing on while the next system is built behind it; when it's
## there (finish(), from the new Cosmos - not before MIN_TIME), the far end's glow
## floods the tube in the destination star's colour and the whole of it fades,
## revealing the ship out of the jump, facing that star.
##   HyperTunnel.start(tree, "Knossos", 18.6)  ->  ... finish(Color(1, 0.9, 0.7))

const SHADER_PATH := "res://shaders/world/hyper_tunnel.gdshader"
const LAYER := 120               # (over the HUD and the menus; LoadVeil's 128 over it)
const FLASH_IN := 0.12           # s: the flash, white
const FLASH_OUT := 0.55          # s: it fading off the tunnel
const MIN_TIME := 3.4            # s the tunnel runs at the least
const OUT_TIME := 1.3            # s the star's light flooding in
const FADE_TIME := 0.9           # s the light fading off the new system
const TIMEOUT := 40.0            # s: no arrival at all - fades anyway
const LENGTH := 420.0            # m: the tube (the camera in its near end)
const RADIUS := 7.0
const HUM_DB := -8.0

var t := 0.0
var phase := "in"                # in (the flash), run, out (the star's light), fade
var _pt := 0.0                   # (time in this phase)
var _done_at := -1.0             # (finish() asked: when)
var star_col := Color(1.0, 0.92, 0.75)
var dest := ""
var _mat: ShaderMaterial
var _flash: ColorRect
var _cam: Camera3D
var _vp: SubViewport
var _root: Control
var _label: Label
var _hum: AudioStreamPlayer
var _speed := 0.4
var _scroll := 0.0                # (how far the light has run: speed changes don't jump it)


## Starts one (or returns the one running): the flash now.
static func start(tree: SceneTree, title := "", light_years := 0.0) -> CanvasLayer:
	var old := tree.root.get_node_or_null("HyperTunnel")
	if old:
		return old
	var me: CanvasLayer = (load("res://scripts/world/space/hyper_tunnel.gd") as GDScript).new()
	me.name = "HyperTunnel"
	me.dest = title
	tree.root.add_child(me)
	me._build(title, light_years)
	return me


## The one running, or null.
static func running(tree: SceneTree) -> CanvasLayer:
	return tree.root.get_node_or_null("HyperTunnel") as CanvasLayer


func _build(title: String, light_years: float) -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # (nothing clicked through it)
	add_child(_root)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(back)
	var box := SubViewportContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for i in 7:
		env.set_glow_level(i, 1.0 if i in [1, 3, 5] else 0.0)
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 78.0
	_cam.near = 0.05
	_cam.far = LENGTH * 1.5
	_vp.add_child(_cam)
	_cam.current = true
	var tube := MeshInstance3D.new()
	tube.mesh = tube_mesh()
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER_PATH)
	_mat.set_shader_parameter("k_in", 0.0)
	tube.material_override = _mat
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vp.add_child(tube)
	_label = Label.new()
	_label.text = ("%s  ·  %.1f LY" % [title.to_upper(), light_years]) if light_years > 0.0 else title.to_upper()
	_label.add_theme_font_size_override("font_size", maxi(Settings.MIN_FONT, 18))
	_label.add_theme_color_override("font_color", Color(NeonTheme.CYAN, 0.0))
	_label.add_theme_font_override("font", NeonTheme.heavy_font())
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.offset_bottom = -60.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_label)
	_flash = ColorRect.new()
	_flash.color = Color(0.92, 0.96, 1.0, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)
	_root.modulate.a = 1.0
	back.modulate.a = 0.0   # (the first instant: the flash over the old system - the tunnel's dark comes with it)
	back.name = "Back"
	box.modulate.a = 0.0
	box.name = "Tube"
	var st: AudioStream = load("res://sounds/space/hyperdrive_hum_1.ogg") if ResourceLoader.exists("res://sounds/space/hyperdrive_hum_1.ogg") else null
	if st:
		st = st.duplicate()
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		_hum = AudioStreamPlayer.new()
		_hum.stream = st
		_hum.bus = Sfx.BUS
		_hum.volume_db = HUM_DB
		_hum.pitch_scale = 1.6
		add_child(_hum)
		_hum.play()
	Sfx.play("space/jump", 2.0, 0.02)


## The tube: a long open cylinder, its inside the shader's (UV x round, y along).
static func tube_mesh() -> ArrayMesh:
	var seg := 48
	var rings := 24
	var fx: GDScript = load("res://scripts/world/fx/fx_ec.gd")
	if fx.call("on"):   # (ECurve: the tube one cage - its far end a tiny ring, grid-capped; fx_ec)
		var r: RefCounted = fx.get_script_constant_map()["Rec"].new("tunnel", "fx.glow", 0)
		var ids: Array = fx.call("grid", r, rings + 2, seg, func(j: int, i: int) -> Vector3:
				var f := minf(float(j) / rings, 1.0)
				var z := lerpf(2.0, -LENGTH, f) - (8.0 if j > rings else 0.0)
				var rad := RADIUS * (float(fx.get_script_constant_map()["TIP"]) if j > rings else 1.0)
				var a := TAU * float(i) / seg
				return Vector3(cos(a) * rad, sin(a) * rad, z),
			func(j: int, i: int) -> Vector2: return Vector2(float(i) / seg, minf(float(j) / rings, 1.0)), true)
		fx.call("close_ring", r, ids[rings + 1], Vector2(0.5, 1.0))
		return r.call("mesh", ["uv"])
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in rings + 2:   # (the last ring closes the far end to a point: its glow, no hole)
		var f := minf(float(j) / rings, 1.0)
		var z := lerpf(2.0, -LENGTH, f) - (8.0 if j > rings else 0.0)
		var r := 0.0 if j > rings else RADIUS
		for i in seg + 1:
			var a := TAU * float(i) / seg
			v.append(Vector3(cos(a) * r, sin(a) * r, z))
			uv.append(Vector2(float(i) / seg, f))
	for j in rings + 1:
		for i in seg:
			var a := j * (seg + 1) + i
			var b := a + seg + 1
			idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## The new system's there (Cosmos, built): the star's light floods in - once the
## tunnel has run its least.
func finish(col: Color) -> void:
	star_col = col
	if _done_at < 0.0:
		_done_at = t


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)   # (a long frame of the scene change: no jump in the picture)
	t += delta
	_pt += delta
	var back := _root.get_node("Back") as CanvasItem
	var tube := _root.get_node("Tube") as CanvasItem
	match phase:
		"in":
			var k := clampf(_pt / FLASH_IN, 0.0, 1.0)
			_flash.color.a = k
			if k >= 1.0:
				back.modulate.a = 1.0
				tube.modulate.a = 1.0
				phase = "run"
				_pt = 0.0
		"run":
			_flash.color.a = 1.0 - clampf(_pt / FLASH_OUT, 0.0, 1.0)
			_mat.set_shader_parameter("k_in", clampf(_pt / 0.6, 0.0, 1.0))
			_speed = lerpf(_speed, 3.2, 1.0 - exp(-delta * 1.4))
			_label.add_theme_color_override("font_color", Color(NeonTheme.CYAN, clampf((_pt - 0.5) / 0.8, 0.0, 0.85)))
			if (_done_at >= 0.0 and t >= MIN_TIME) or t > TIMEOUT:
				phase = "out"
				_pt = 0.0
				_mat.set_shader_parameter("star_col", Vector3(star_col.r, star_col.g, star_col.b))
		"out":
			var k := clampf(_pt / OUT_TIME, 0.0, 1.0)
			_mat.set_shader_parameter("k_out", k * k)
			_speed = lerpf(_speed, 6.0, 1.0 - exp(-delta * 2.0))
			_flash.color = Color(star_col.lightened(0.5), smoothstep(0.55, 1.0, k))
			_label.add_theme_color_override("font_color", Color(NeonTheme.CYAN, 0.85 * (1.0 - k)))
			if _hum:
				_hum.volume_db = HUM_DB - 30.0 * k * k
			if k >= 1.0:
				phase = "fade"
				_pt = 0.0
				back.modulate.a = 0.0
				tube.modulate.a = 0.0
		"fade":
			var k := clampf(_pt / FADE_TIME, 0.0, 1.0)
			_flash.color.a = 1.0 - k
			if k >= 1.0:
				queue_free()
	_scroll += delta * _speed
	_mat.set_shader_parameter("time_s", _scroll)
	# (a slow roll and a little shake: under way, not a picture)
	if _cam:
		_cam.rotation = Vector3(sin(t * 7.0) * 0.004 * _speed * 0.3, cos(t * 5.3) * 0.004 * _speed * 0.3, t * 0.25)
