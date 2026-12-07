extends SceneTree
## Texture shots: a town's walls close, its roads, the boulders and trees near it - to judge the procedural
## materials (building / road / rock / flora shaders) by.
##   godot --path . --position 0,30 --resolution 1600x900 -s external/playtests/texture_shots.gd -- --bot --mute --out=DIR [--tag=a] [--planet=K]
## Use a scratch XDG_DATA_HOME.
var out := ""
var tag := "a"
var cam: Camera3D
var c: Node
var want_planet := -1
var only := ""


func _initialize() -> void:
	_run()

func shot(name: String) -> void:
	for n in root.find_children("*", "Control", true, false):
		if not (n.get_parent() is Control):
			(n as Control).visible = false
	for i in 14:
		cam.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])
	print("SHOT ", name)

func aim(target: Vector3, up: Vector3, fwd: Vector3, dist: float, yaw: float, pitch: float, fov := 50.0) -> void:
	var f := (fwd - up * fwd.dot(up)).normalized()
	var r := f.cross(up).normalized()
	var dir := (f * cos(yaw) + r * sin(yaw)) * cos(pitch) + up * sin(pitch)
	cam.fov = fov
	cam.global_position = target + dir * dist
	cam.look_at(target, up)

## The nearest instance (world transform) of the MultiMeshes under `n` drawn in `mat`, to `p`.
func nearest(n: Node, mat: Material, p: Vector3, min_scale := 0.0) -> Variant:
	var best: Variant = null
	var bd := INF
	for ch in n.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := ch as MultiMeshInstance3D
		if mmi.material_override != mat or mmi.multimesh == null:
			continue
		for i in mmi.multimesh.instance_count:
			var t: Transform3D = mmi.global_transform * mmi.multimesh.get_instance_transform(i)
			if t.basis.get_scale().x < min_scale:
				continue
			var d := t.origin.distance_to(p)
			if d < bd:
				bd = d
				best = t
	return best

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--out="):
			out = str(a).substr(6)
		elif str(a).begins_with("--tag="):
			tag = str(a).substr(6)
		elif str(a).begins_with("--only="):
			only = str(a).substr(7)
		elif str(a).begins_with("--planet="):
			want_planet = int(str(a).substr(9))
	DirAccess.make_dir_recursive_absolute(out)
	var galaxy: Node = root.get_node("Galaxy")
	for i in 3:
		await process_frame
	var art: Node = root.get_node_or_null("ProcArt")
	while art and not art.ready_done:
		await process_frame
	for path in ["res://scenes/ui/main_menu.tscn", "res://scenes/world/cosmos.tscn", "res://scenes/ui/station_menu.tscn"]:
		art.scenes[path] = load(path)
	galaxy.new_game(false)
	var title: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	for i in 30:
		await process_frame
	var w0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - w0 < 12000 and title.get_children().any(func(n): return n.get_script() != null and str(n.get_script().resource_path).ends_with("cosmos_warm.gd")):
		await process_frame
	title.queue_free()
	await process_frame
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	c = load("res://scenes/world/cosmos.tscn").instantiate()
	root.add_child(c)
	current_scene = c
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	var ti := want_planet
	for k in c.planets.size():
		print("planet ", k, " ", c.planets[k].rec.get("type", ""), " ", c.planets[k].rec.get("name", ""), " towns ", c.planets[k].towns.size())
		if ti < 0 and not c.planets[k].towns.is_empty():
			ti = k
	var tpl: Node3D = c.planets[ti]
	var CT: GDScript = load("res://scripts/world/life/cosmos_town.gd")
	var txf: Transform3D = CT.frame(tpl.towns[0], tpl.radius)
	c.warp_to(ti, 40.0, 0.0, 0.0, (tpl.towns[0]["dir"] as Vector3).normalized())
	c.land()
	for i in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	for i in 30:
		await process_frame
	c.walker.drive = {}
	c.walker.set_deck(null)
	c.walker.planet = tpl
	c.walker.global_position = tpl.to_global(txf * Vector3(0, 0.3, 40))
	c.walker.heading = (tpl.global_basis * txf.basis) * Vector3(0, 0, -1)
	c.walker.velocity = Vector3.ZERO
	for i in 600:
		c._towns_tick()
		await process_frame
		var tw = c._towns.get(tpl, [null])[0]
		if tw and tw.built and i > 240:
			break
	for i in 300:
		await process_frame
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 20000.0
	root.add_child(cam)
	var up: Vector3 = (c.walker.global_position - tpl.global_position).normalized()
	var fwd: Vector3 = c.walker.heading
	var wp: Vector3 = c.walker.global_position
	var centre: Vector3 = tpl.to_global(txf * Vector3(0, 0, 0))
	var tf: Vector3 = (tpl.global_basis * txf.basis) * Vector3(0, 0, -1)
	if only == "trees":
		await _trees(tpl, up, fwd, wp)
		quit(0)
		return
	# The town: mid distance, street level, walls close (rays from the square out to the first wall).
	for a in 3:
		aim(centre + up * 4.0, up, tf, 38.0, a * PI / 1.5, 0.12, 60.0)
		await shot("town_mid%d" % a)
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	if c.hud:
		c.hud.visible = false
	var walls := 0
	var tw: Node3D = c._towns.get(tpl, [null])[0]
	var tmesh: MeshInstance3D = null
	for mi in tw.find_children("*", "MeshInstance3D", true, false):
		var mt: Material = (mi as MeshInstance3D).material_override
		if mt == null and (mi as MeshInstance3D).mesh and (mi as MeshInstance3D).mesh.get_surface_count() > 0:
			mt = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if not (mt is ShaderMaterial and str((mt as ShaderMaterial).shader.resource_path).ends_with("building.gdshader")):
			continue
		if tmesh == null or (mi as MeshInstance3D).get_aabb().size.length() > tmesh.get_aabb().size.length():
			tmesh = mi
	var tri: TriangleMesh = tmesh.mesh.generate_triangle_mesh() if tmesh else null
	print("town mesh ", tmesh, " ", tmesh.get_aabb() if tmesh else null)
	for a in 24:
		if walls >= 4 or tri == null:
			break
		var dir := tf.rotated(up, a * TAU / 24.0 + 0.1)
		var from: Vector3 = centre + up * 1.6 + tf.cross(up) * (float(a % 3) - 1.0) * 6.0
		var inv := tmesh.global_transform.affine_inverse()
		var hit := tri.intersect_ray(inv * from, inv.basis * dir)
		if hit.is_empty() or (tmesh.global_transform * (hit["position"] as Vector3)).distance_to(from) < 3.0:
			continue
		var hp: Vector3 = tmesh.global_transform * (hit["position"] as Vector3)
		var hn: Vector3 = (tmesh.global_transform.basis * (hit["normal"] as Vector3)).normalized()
		if hn.dot(dir) > 0.0:
			hn = -hn
		if absf(hn.dot(up)) > 0.5:
			continue
		cam.fov = 55.0
		cam.global_position = hp + hn * 2.6 + up * 0.2 + hn.cross(up) * 0.8
		cam.look_at(hp, up)
		await shot("wall%d" % walls)
		cam.global_position = hp + hn * 1.0 + up * 0.1
		cam.look_at(hp + hn.cross(up) * 0.5, up)
		await shot("wall%d_close" % walls)
		walls += 1
	# The ground of the square, close.
	cam.fov = 60.0
	cam.global_position = centre + up * 1.7 + tf * 3.0
	cam.look_at(centre + tf * 7.0, up)
	await shot("square_ground")
	# A road: the nearest piece's middle.
	var rmesh: MeshInstance3D = null
	var rd := INF
	for mi in c.find_children("Road*", "MeshInstance3D", true, false):
		if true:
			var p: Vector3 = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb().get_center()
			var d := p.distance_to(wp)
			if d < rd:
				rd = d
				rmesh = mi
	print("road pieces ", load("res://scripts/world/life/cosmos_roads.gd").of(c)._pieces.size())
	print("road piece ", rmesh, " at ", rd)
	if rmesh:
		var md: Array = rmesh.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = md[Mesh.ARRAY_VERTEX]
		var best := Vector3.ZERO
		var bd2 := INF
		for v in vs:
			var g: Vector3 = rmesh.global_transform * v
			var d := g.distance_to(wp)
			if d < bd2:
				bd2 = d
				best = g
		var ru: Vector3 = (best - tpl.global_position).normalized()
		var along: Vector3 = (rmesh.global_transform * vs[mini(vs.size() - 1, 40)] - rmesh.global_transform * vs[0])
		along = (along - ru * along.dot(ru)).normalized()
		cam.fov = 60.0
		cam.global_position = best + ru * 1.7 - along * 2.0
		cam.look_at(best + along * 5.0, ru)
		await shot("road_walk")
		cam.global_position = best + ru * 1.0 + along.cross(ru) * 0.3
		cam.look_at(best + along * 1.5, ru)
		await shot("road_close")
		cam.global_position = best + ru * 25.0 - along * 10.0
		cam.look_at(best + along * 10.0, ru)
		await shot("road_air")
	# A boulder (the nearest big one), close and from further.
	var nr := 0
	for ch in tpl.find_children("*", "MultiMeshInstance3D", true, false):
		if (ch as MultiMeshInstance3D).material_override == tpl._rock_mat:
			nr += (ch as MultiMeshInstance3D).multimesh.instance_count
	print("rocks ", nr)
	var rt: Variant = nearest(tpl, tpl._rock_mat, wp, 0.8)
	if rt == null:
		rt = nearest(tpl, tpl._rock_mat, wp)
	if rt != null:
		var t: Transform3D = rt
		var s := t.basis.get_scale().x
		var ru: Vector3 = (t.origin - tpl.global_position).normalized()
		aim(t.origin + ru * s * 0.2, ru, fwd, s * 2.2 + 1.0, 0.4, 0.3, 50.0)
		await shot("rock_close")
		aim(t.origin + ru * s * 0.2, ru, fwd, s * 6.0 + 4.0, 2.0, 0.35, 55.0)
		await shot("rock_far")
	await _trees(tpl, up, fwd, wp)
	# From the air.
	aim(centre, up, tf, 160.0, 0.5, 0.6, 55.0)
	await shot("air")
	quit(0)


func _trees(tpl: Node3D, up: Vector3, fwd: Vector3, wp: Vector3) -> void:
	# A tree: its trunk close, its crown.
	var tt: Variant = nearest(tpl, tpl._leaf_mat, wp, 0.0)
	if tt != null:
		c.walker.global_position = (tt as Transform3D).origin + up * 0.5 + fwd * 6.0
		for i in 400:
			await process_frame
		var big: Variant = null
		for ch in tpl._nf.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := ch as MultiMeshInstance3D
			for i in mmi.multimesh.instance_count:
				var t: Transform3D = mmi.global_transform * mmi.multimesh.get_instance_transform(i)
				if t.origin.distance_to(c.walker.global_position) < 40.0 and (big == null or t.basis.get_scale().y > (big as Transform3D).basis.get_scale().y) and mmi.multimesh.mesh.get_aabb().size.y > 5.0:
					big = t
		tt = big
	if tt != null:
		var t: Transform3D = tt
		var tu: Vector3 = (t.origin - tpl.global_position).normalized()
		var s := t.basis.get_scale().y
		print("tree at ", t.origin.distance_to(wp), " scale ", s)
		aim(t.origin + tu * 1.2, tu, fwd, 1.6, 0.6, 0.05, 50.0)
		await shot("tree_trunk")
		aim(t.origin + tu * 1.0, tu, fwd, 0.8, 0.6, 0.0, 50.0)
		await shot("tree_bark")
		aim(t.origin + tu * 4.0 * s, tu, fwd, 9.0 * s + 3.0, 0.9, 0.1, 55.0)
		await shot("tree_crown")
		aim(t.origin + tu * 4.0 * s, tu, fwd, 3.0 * s + 1.5, 1.5, 0.3, 55.0)
		await shot("tree_leaves")
