extends RefCounted
## What the weather hangs in the air round you beside what falls (CosmosWeatherFx calls tick each frame): mist lying in
## the low places (Godot's fog volume, in the volumetric fog the sun's rays stand in - cw_caves.gd _air_light) and the
## rainbow opposite the sun. Their strengths WeatherBetween's ("mist", "bow"), eased. Both drawn once, empty, as the world
## is made - their shaders ready. Loaded by path; its state in the fx's metas (live code).

const EASE := 0.12              # a second: how fast either comes and goes
const MIST_DENSITY := 0.045     # (a metre, at its thickest)
const BOW_BRIGHT := 0.34
const WARM_S := 2.0             # s they stay on, empty, at the start


static func tick(fx: Node3D, delta: float) -> void:
	var cam: Camera3D = fx.cosmos.cam
	var pl = fx.planet
	var vol := fx.get_node_or_null("Mist") as FogVolume
	var bow := fx.get_node_or_null("Rainbow") as MeshInstance3D
	if vol == null:
		vol = WeatherLook.mist_volume(fx.cosmos.noise)
		fx.add_child(vol)
	if bow == null:
		bow = WeatherLook.rainbow()
		fx.add_child(bow)
		fx.set_meta("air_warm", WARM_S)
	var warm := float(fx.get_meta("air_warm", 0.0))
	if warm > 0.0:
		fx.set_meta("air_warm", warm - delta)
	var shown: bool = pl != null and is_instance_valid(pl) and not fx.covered
	var mist := move_toward(float(fx.get_meta("mist", 0.0)), float(fx.now.get("mist", 0.0)) if shown else 0.0, delta * EASE * (1.0 if shown else 6.0))
	var b := move_toward(float(fx.get_meta("bow", 0.0)), float(fx.now.get("bow", 0.0)) if shown else 0.0, delta * EASE * (1.0 if shown else 6.0))
	fx.set_meta("mist", mist)
	fx.set_meta("bow", b)
	vol.visible = mist > 0.01 or warm > 0.0
	bow.visible = b > 0.01 or warm > 0.0
	if pl == null or not is_instance_valid(pl):
		return
	var up: Vector3 = (cam.global_position - pl.global_position).normalized()
	if vol.visible:
		var lp: Vector3 = pl.to_local(cam.global_position)
		var u := lp.normalized()
		var g := maxf(pl.shape.height(u), 0.0) if pl.shape else 0.0
		var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		vol.global_transform = Transform3D(Basis(side, up, side.cross(up)), pl.to_global(u * (pl.radius + g + 4.0)))
		var m := vol.material as ShaderMaterial
		var day := smoothstep(-0.3, 0.15, up.dot(pl.sun_dir))
		m.set_shader_parameter("density", mist * MIST_DENSITY)
		m.set_shader_parameter("to_world", pl.global_transform.affine_inverse() * vol.global_transform)
		m.set_shader_parameter("r_low", pl.radius + g)
		m.set_shader_parameter("glow", Color(0.55, 0.65, 0.8) * mist * day * 0.012)
		m.set_shader_parameter("drift", fposmod(Galaxy.time * 0.004, 1000.0))
	if bow.visible:
		bow.global_transform = Transform3D(Basis.IDENTITY, cam.global_position)
		var bm := bow.material_override as ShaderMaterial
		bm.set_shader_parameter("k", b * BOW_BRIGHT)
		bm.set_shader_parameter("sun_dir", pl.sun_dir)
		bm.set_shader_parameter("up", up)
