extends RefCounted
## Pictures of an animal in motion, for judging its rig (tools/creature_shots.py runs it and tiles them into a sheet).
## Not a -s script: a LiveLink snippet run in my one bot window (`LIVE_PORT=6072 live.py run -f`), `const A` filled in:
## {species, out, size, box: [x0, y0, z0, x1, y1, z1] (what the camera frames, metres), shots: [{name, view ("left" /
## "front" / "34" / "top"), v (m/s), idle, alarm, warm (s moved before the first frame), frames, dt (s between frames),
## act (a rig's act held: its `act`), call (a rig method called before the first frame - "name" or "name:arg:arg"), at ([x, z] it stands at)}]}.
## The animal is the game's own (CosmosCreature built from its species, no planet: animate() steps it, as Morpheas's
## preview does) in a SubViewport of its own world. Returns the files: {shot name: [paths]}.

const A := {}

var tree: SceneTree   # (set by LiveLink)

const DIRS := {"front": Vector3(0, 0, -1), "back": Vector3(0, 0, 1), "left": Vector3(-1, 0, 0), "right": Vector3(1, 0, 0),
	"top": Vector3(0, 1, 0), "34": Vector3(-0.62, 0.36, -0.7), "34b": Vector3(-0.7, 0.3, 0.64)}


func run():
	var size := int(A.get("size", 512))
	var vp := SubViewport.new()
	vp.size = Vector2i(size, size)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.66, 0.7)
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.55, 0.62, 0.75)
	sm.sky_horizon_color = Color(0.78, 0.8, 0.84)
	sm.ground_bottom_color = Color(0.22, 0.22, 0.24)
	sm.ground_horizon_color = Color(0.5, 0.5, 0.52)
	var sky := Sky.new()
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.25
	key.rotation_degrees = Vector3(-48, -35, 0)
	key.shadow_enabled = true
	vp.add_child(key)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.5, 0.52, 0.5)
	floor.material_override = fm
	vp.add_child(floor)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	var b: Array = A.get("box", [-2, 0, -5, 2, 5, 5])
	var box := AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2]))
	var c := box.get_center()
	var rad := box.size.length() * 0.5
	var files := {}
	var notes := {}
	for sh: Dictionary in A.get("shots", []):
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var k: Dictionary = CosmosFauna.species(str(A["species"]), rng)
		var cr := CosmosCreature.new()
		cr.setup(k, null, 7)
		vp.add_child(cr)
		var at: Array = sh.get("at", [0, 0])
		cr.position = Vector3(float(at[0]), 0, float(at[1]))
		var rig: Variant = cr.get("_rig")
		var tries := 0
		while cr.get("_fox_wait") and tries < 600:   # (its mesh on its way from a worker)
			tries += 1
			if cr._rigged().is_ready():
				cr._fox_attach()
			await tree.process_frame
		var d: Vector3 = (DIRS.get(str(sh.get("view", "left")), DIRS["left"]) as Vector3).normalized()
		var up := Vector3.UP if absf(d.y) < 0.9 else Vector3(0, 0, -1)
		if str(sh.get("view", "left")).begins_with("34"):
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = 30.0
			cam.position = c + d * (rad / sin(deg_to_rad(15.0)) * 0.95)
		else:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			var right := up.cross(d).normalized()
			var ext := 0.0
			for i in 8:
				var p := box.position + box.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - c
				ext = maxf(ext, maxf(absf(p.dot(right)), absf(p.dot(up))))
			cam.size = ext * 2.0 * 1.04
			cam.position = c + d * (rad * 3.0 + 1.0)
		cam.near = 0.05
		cam.far = rad * 14.0 + 10.0
		cam.look_at_from_position(cam.position, c, up)
		var v := float(sh.get("v", 0.0))
		var idle := bool(sh.get("idle", false))
		var alarm := bool(sh.get("alarm", false))
		var hold := func() -> void:
			if rig != null and str(sh.get("act", "")) != "":
				rig.set("act", str(sh["act"]))
				rig.set("act_t", 99.0)
		hold.call()
		for i in int(float(sh.get("warm", 2.0)) * 60.0):
			cr.animate(1.0 / 60.0, v, idle, alarm)
			hold.call()
		var call := str(sh.get("call", "")).split(":")   # ("name" or "name:arg:arg" - numbers)
		if rig != null and call[0] != "" and rig.has_method(call[0]):
			var args := []
			for i in range(1, call.size()):
				args.append(float(call[i]))
			rig.callv(call[0], args)
		var list := []
		var log := []
		for f in int(sh.get("frames", 6)):
			for i in maxi(1, int(float(sh.get("dt", 0.1)) * 60.0)):
				cr.animate(1.0 / 60.0, v, idle, alarm)
				hold.call()
			for i in 2:
				await tree.process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/%s_%02d.png" % [A["out"], str(sh["name"]), f]
			vp.get_texture().get_image().save_png(path)
			list.append(path)
			if rig != null and rig.get("feet") is Dictionary:
				var lo := INF
				for q: Vector3 in (rig.feet as Dictionary).values():
					lo = minf(lo, q.y)
				log.append(snappedf(lo, 0.001))
		files[str(sh["name"])] = list
		notes[str(sh["name"])] = log
		vp.remove_child(cr)
		cr.queue_free()
	vp.queue_free()
	return {"files": files, "lowest_ankle": notes}
