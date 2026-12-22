extends Control
## The ammo panel, bottom right on foot (the user, 2026-12-17: "in the bottom right corner add a side preview of the gun
## the player is using along with the bullets per magazina and how many magazine are available"): the worn gun seen from
## its side (its own meshes - FPGun's copy, fp_gun.gd - in a little SubViewport world of its own, drawn once when the gun
## changes, never per frame), the rounds in its magazine out of a full one, the magazines left in the reserve (and the
## rounds), the ammo's name, and a bar while it reloads. Each frame it ticks ammo.gd (a finished reload fills the
## magazine). Hidden with no gun worn (a blade, a bow) or off foot. A child "AmmoPanel" of the HUD made when missing by
## ensure() (CosmosHud._process). No class_name: loaded by path (live code).

const AMMO := "res://scripts/sim/ammo.gd"
const FP_GUN := "res://scripts/world/player/fp_gun.gd"
const W := 340.0
const H := 104.0
const ABOVE := 104.0        # px over the window's bottom: clear of the corner icons and their keys
const PIC := Vector2i(300, 112)   # the picture's pixels (drawn at half: crisp)


static func ensure(hud: Control, cosmos: Node) -> void:
	if hud == null or hud.has_node("AmmoPanel"):
		return
	var p := Control.new()
	p.set_script(load("res://scripts/world/player/ammo_panel.gd"))
	p.name = "AmmoPanel"
	p.set_meta("cosmos", cosmos)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.offset_left = -16.0 - W
	p.offset_right = -16.0
	p.offset_top = -ABOVE - H
	p.offset_bottom = -ABOVE
	hud.add_child(p)


func _walker() -> Node3D:
	var c = get_meta("cosmos", null)
	if c == null or not is_instance_valid(c):
		return null
	var w = c.get("walker")
	return w if w != null and is_instance_valid(w) and (w as Node3D).is_inside_tree() else null


func _process(_delta: float) -> void:
	var w := _walker()
	var data: Node = CosmosGame.data
	var A: GDScript = load(AMMO)
	var wid: String = A.gun_of(data) if w and data else ""
	visible = wid != ""
	if not visible:
		return
	A.register()
	A.tick(data, w)
	_picture(w)
	var sp: Array = A.spec(wid)
	var st := [A.loaded(data, wid), int(sp[1]), A.reserve(data, str(sp[0])), str(sp[0]), A.reload_k(w) if A.reloading(w) else -1.0]
	if st != get_meta("shown", []):
		set_meta("shown", st)
		queue_redraw()


## The gun's side view: a SubViewport of its own world - the copy rebuilt (and drawn once) when the gun changes.
func _picture(w: Node3D) -> void:
	var kind: String = load(FP_GUN).weapon_of(w)
	var vp := get_node_or_null("Pic") as SubViewport
	if vp == null:
		vp = SubViewport.new()
		vp.name = "Pic"
		vp.size = PIC
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.75, 0.7, 0.65)
		e.ambient_light_energy = 0.9
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.environment = e
		vp.add_child(env)
		var key := DirectionalLight3D.new()
		key.light_energy = 1.6
		vp.add_child(key)
		key.look_at_from_position(Vector3(3, 1.5, 3), Vector3.ZERO, Vector3.UP)
		var rim := DirectionalLight3D.new()
		rim.light_energy = 0.7
		rim.light_color = Color(1.0, 0.75, 0.5)
		vp.add_child(rim)
		rim.look_at_from_position(Vector3(-2, 1, -3), Vector3.ZERO, Vector3.UP)
		var cam := Camera3D.new()
		cam.name = "Cam"
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.current = true
		vp.add_child(cam)
		var holder := Node3D.new()
		holder.name = "Gun"
		holder.basis = Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))   # (gun space: barrel +Y to the right, top +Z up)
		vp.add_child(holder)
		add_child(vp)
	var holder := vp.get_node("Gun") as Node3D
	var empty := holder.get_child_count() == 0
	if str(holder.get_meta("kind", "-")) == kind and not (empty and Time.get_ticks_msec() - int(holder.get_meta("tried", 0)) > 600):
		return
	holder.set_meta("tried", Time.get_ticks_msec())
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	load(FP_GUN)._build(holder, kind, w)
	holder.set_meta("kind", kind)
	var box := AABB()
	var first := true
	for c in holder.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh:
			var bb: AABB = holder.transform * (c as MeshInstance3D).transform * (c as MeshInstance3D).mesh.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
	if first:
		return
	var cam := vp.get_node("Cam") as Camera3D
	var mid := box.get_center()
	cam.global_transform = Transform3D(Basis.IDENTITY, mid + Vector3(0, 0, box.size.z + 2.0))   # (looking at its left side)
	cam.size = maxf(box.size.y * 1.15, box.size.x * 1.1 * float(PIC.y) / float(PIC.x))
	cam.far = box.size.z + 5.0
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw.call_deferred()


func _draw() -> void:
	var st: Array = get_meta("shown", [])
	if st.size() < 5:
		return
	var r := Rect2(Vector2.ZERO, size)
	var frame := NeonTheme.box(Color(NeonTheme.CYAN, 0.6), Color(NeonTheme.BG, 0.8), 1, 3, 12)
	frame.accent = Color(NeonTheme.CYAN, 0.9)
	draw_style_box(frame, r)
	var vp := get_node_or_null("Pic") as SubViewport
	if vp:
		draw_texture_rect(vp.get_texture(), Rect2(Vector2(8, (H - PIC.y * 0.5) * 0.5), Vector2(PIC) * 0.5), false)
	var inmag := int(st[0])
	var mag := int(st[1])
	var res := int(st[2])
	var f := NeonTheme.heavy_font()
	var b := NeonTheme.body_font()
	var x := 170.0
	var low := inmag <= maxi(1, mag / 5)
	# (the magazine as a row of rounds under the gun: the spent ones dark)
	var n := clampi(mag, 1, 30)
	var pitch := 144.0 / n
	for i in n:
		var on := i < ceili(float(inmag) * n / maxf(1.0, mag))
		draw_rect(Rect2(12.0 + i * pitch, H - 17.0, maxf(1.5, pitch - 2.0), 8.0), (Color(1, 0.35, 0.25) if low else NeonTheme.CYAN) if on else Color(NeonTheme.CYAN, 0.16))
	var big := str(inmag)
	draw_string(f, Vector2(x, 44), big, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 0.35, 0.25) if low else NeonTheme.TEXT)
	var bw := f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(b, Vector2(x + bw + 6, 44), "/ %d" % mag, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, NeonTheme.TEXT_DIM)
	var mags := ceili(float(res) / float(maxi(1, mag)))
	var line := "%d magazine%s (%d)" % [mags, "" if mags == 1 else "s", res] if res > 0 else "No spare rounds"
	draw_string(b, Vector2(x, 68), line, HORIZONTAL_ALIGNMENT_LEFT, W - x - 8, 16, NeonTheme.TEXT if res > 0 else Color(1, 0.35, 0.25))
	draw_string(b, Vector2(x, 90), Items.display_name(str(st[3])), HORIZONTAL_ALIGNMENT_LEFT, W - x - 8, 14, NeonTheme.TEXT_DIM)
	var k := float(st[4])
	if k >= 0.0:
		draw_rect(Rect2(8, H - 24, 152, 20), Color(NeonTheme.BG, 1.0))
		draw_string(b, Vector2(12, H - 9), "Reloading", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, NeonTheme.CYAN)
		var bar := Rect2(88, H - 16, 68, 6)
		draw_rect(bar, Color(NeonTheme.CYAN, 0.25))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), NeonTheme.CYAN)


func _ready() -> void:
	set_process(true)
