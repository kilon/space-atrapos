extends RefCounted
## How a farm's hover vehicle rides (farm_site.gd's _set_pose asks): leaning into its turns, its nose dipping as it picks up
## speed and lifting as it brakes - and the dust its lift fans blow off the soil behind it while it moves. Its state in the
## vehicle's metas. (The freight's loaders lean but raise no dust: their way is roads and the port's paving and halls.) No class name (the live-code rule): loaded by path.

const ROLL := 0.045           # rad of lean for each rad/s of turn and m/s of way
const PITCH := 0.014          # rad for each m/s2
const MAX_ROLL := 0.13
const MAX_PITCH := 0.05
const DUST_FAR := 110.0       # m: no dust past it
const DUST_N := 56
const DUST_COL := Color(0.85, 0.74, 0.58, 0.7)

static var _mat: StandardMaterial3D


## Its lean now (its own frame), at town-local `p` heading `f` at time `t` s (`snap`: level at once).
static func lean(v: Node3D, p: Vector2, f: Vector2, t: float, snap: bool) -> Basis:
	var yaw := atan2(-f.x, -f.y)
	var was: Array = v.get_meta("ride", [])
	if snap or was.is_empty() or t - float(was[0]) > 1.0 or t < float(was[0]):
		v.set_meta("ride", [t, p, yaw, 0.0, Vector2.ZERO])
		return Basis()
	var dt := t - float(was[0])
	var l: Vector2 = was[4]
	if dt > 1e-4:
		var sp := p.distance_to(was[1]) / dt
		var acc := clampf((sp - float(was[3])) / dt, -4.0, 4.0)
		var turn := clampf(wrapf(yaw - float(was[2]), -PI, PI) / dt, -1.5, 1.5)
		var k := clampf(6.0 / float((v.get_meta("deck", {}) as Dictionary).get("len", 6.0)), 0.5, 1.0)   # (the long ones less: their headers near the ground)
		var want := Vector2(clampf(-acc * PITCH, -MAX_PITCH, MAX_PITCH), clampf(turn * sp * ROLL, -MAX_ROLL, MAX_ROLL)) * k
		l = l.lerp(want, clampf(dt * 2.2, 0.0, 1.0))
		v.set_meta("ride", [t, p, yaw, lerpf(float(was[3]), sp, clampf(dt * 4.0, 0.0, 1.0)), l])
	return Basis.from_euler(Vector3(l.x, 0.0, l.y))


## Its dust, blown while it `moves` near you (`cd` m from the camera): one particle system of its own, made when first near.
static func dust(v: Node3D, moves: bool, cd: float) -> void:
	var on := moves and cd < DUST_FAR
	var g := v.get_node_or_null("Dust") as GPUParticles3D
	if g == null:
		if not on:
			return
		g = make(v.get_meta("deck", {}))
		v.add_child(g)
	if g.emitting != on:
		g.emitting = on


static func make(deck: Dictionary) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.name = "Dust"
	g.amount = DUST_N
	g.lifetime = 1.7
	g.local_coords = true   # (its planet turns and the origin floats: its own frame, the way it leaves behind in its speed)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = DUST_FAR + 15.0
	var B := float(deck.get("beam", 2.4))
	var L := float(deck.get("len", 6.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(B * 0.62, 0.05, L * 0.36)
	pm.direction = Vector3(0, 0.1, 1)
	pm.spread = 20.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 4.2
	pm.damping_min = 0.4
	pm.damping_max = 1.0
	pm.gravity = Vector3(0, 0.12, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.7
	pm.scale_max = 1.5
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(1, 1.0))
	var st := CurveTexture.new()
	st.curve = sc
	pm.scale_curve = st
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 1.7)
	q.material = material()
	g.draw_pass_1 = q
	g.position = Vector3(0, 0.15, 0)
	g.visibility_aabb = AABB(Vector3(-B - 3.0, -1.0, -L), Vector3(B * 2.0 + 6.0, 5.0, L * 2.0 + 8.0))
	return g


static func material() -> StandardMaterial3D:
	if _mat == null:
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.backlight_enabled = true   # (a cloud: lit through from behind too - else a dark veil nobody sees)
		m.backlight = Color(0.8, 0.72, 0.6)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_color = DUST_COL
		m.roughness = 1.0
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = gr
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		m.albedo_texture = t
		_mat = m
	return _mat
