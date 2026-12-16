extends RefCounted
## Pictures of one look from fixed views, for comparing with its reference art (tools/ref_compare.py runs it).
## Not a -s script: a LiveLink snippet run in my one bot window (`LIVE_PORT=6072 live.py run -f`), with `const A`
## filled in by ref_compare.py: {look, seed, params, views, size, out, front, palette, notes} - notes: the user's
## Morpheas strokes [{id, c, pts: [[x, y, z]...]}] (model space), drawn into each view and matched to the parts they touch. The look is built in a SubViewport of its
## own world (transparent background - the alpha is the silhouette), lit by a key, a fill and an ambient, and shot with
## an orthographic camera fitted to its bounds (front / back / left / right / top / bottom) or a perspective one (34:
## front-left from above). Takes a look script whose build() returns {"model": ECM} (an ECurve look - built through
## ec_build like the game), {"mesh": Mesh} or a Node3D, or a Node3D itself. Returns the bounds, counts and the files.

const A := {}

var tree: SceneTree   # (set by LiveLink)

const DIRS := {
	"front": Vector3(0, 0, -1), "back": Vector3(0, 0, 1), "left": Vector3(-1, 0, 0), "right": Vector3(1, 0, 0),
	"top": Vector3(0, 1, 0), "bottom": Vector3(0, -1, 0), "34": Vector3(-0.62, 0.42, -0.66),
}


func run():
	var size := int(A.get("size", 512))
	var vp := SubViewport.new()
	vp.size = Vector2i(size, size)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	# a studio sky for the ambient and the reflections only (metals are black with nothing to reflect); the background
	# stays clear - transparent, the silhouette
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
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.25
	key.rotation_degrees = Vector3(-48, -35, 0)
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.45
	fill.light_color = Color(0.75, 0.82, 1.0)
	fill.rotation_degrees = Vector3(-20, 145, 0)
	vp.add_child(fill)
	var holder := Node3D.new()
	vp.add_child(holder)
	var info := await _build(holder)
	if info.has("error"):
		vp.queue_free()
		return info
	var box := _bounds(holder)
	if box.size == Vector3.ZERO:
		vp.queue_free()
		return {"error": "nothing visible was built"}
	# "front" = the side the look faces: -Z (Godot's forward) unless A.front says otherwise
	var turn := 0.0
	match str(A.get("front", "-z")):
		"+z": turn = PI
		"+x": turn = PI * 0.5
		"-x": turn = -PI * 0.5
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	var c := box.get_center()
	var rad := box.size.length() * 0.5
	var files := {}
	var labels := {}
	var strokes := {}
	var scale := {}
	for v in A.get("views", ["front", "right", "top", "34"]):
		var d: Vector3 = DIRS.get(v, DIRS["front"]).rotated(Vector3.UP, turn).normalized()
		var up := Vector3.UP if absf(d.y) < 0.9 else Vector3(0, 0, -1).rotated(Vector3.UP, turn)
		if v == "34":
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = 30.0
			cam.position = c + d * (rad / sin(deg_to_rad(15.0)) * 1.05)
		else:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			# fitted: the bounds' extent across the view, a margin round it
			var right := up.cross(d).normalized()
			var ext := 0.0
			for i in 8:
				var p := box.position + box.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - c
				ext = maxf(ext, maxf(absf(p.dot(right)), absf(p.dot(up))))
			cam.size = ext * 2.0 * 1.08
			cam.position = c + d * (rad * 3.0 + 1.0)
		cam.near = 0.01
		cam.far = rad * 12.0 + 10.0
		cam.look_at_from_position(cam.position, c, up)
		for i in 4:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/render_%s.png" % [A["out"], v]
		vp.get_texture().get_image().save_png(path)
		files[v] = path
		# each object's name where its centre falls in the picture (for pointing at parts), and metres a pixel
		var at := []
		for e in info.get("centres", []):
			var q := Vector3(e[1], e[2], e[3])
			if not cam.is_position_behind(q):
				var sp := cam.unproject_position(q)
				at.append([e[0], int(sp.x), int(sp.y)])
		labels[v] = at
		var ss := []
		for st in A.get("notes", []):
			var line := []
			for q3 in st["pts"]:
				var w3 := Vector3(q3[0], q3[1], q3[2])
				if not cam.is_position_behind(w3):
					var s2 := cam.unproject_position(w3)
					line.append([int(s2.x), int(s2.y)])
			ss.append([st["id"], st.get("c", "#ff40c0"), line])
		strokes[v] = ss
		scale[v] = cam.size / float(size) if cam.projection == Camera3D.PROJECTION_ORTHOGONAL else 0.0
	vp.queue_free()
	info["files"] = files
	info["labels"] = labels
	info["strokes"] = strokes
	# which parts each stroke passes through (their boxes grown a little)
	var touch := {}
	for st in A.get("notes", []):
		var hit := []
		for id in info.get("boxes", {}):
			var b: Array = info["boxes"][id]
			var bb := AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2])).grow(rad * 0.03)
			for q3 in st["pts"]:
				if bb.has_point(Vector3(q3[0], q3[1], q3[2])):
					hit.append(id)
					break
		touch[st["id"]] = hit
	info["touch"] = touch
	info["m_per_px"] = scale
	info.erase("centres")
	info["bounds"] = [box.position.x, box.position.y, box.position.z, box.size.x, box.size.y, box.size.z]
	return info


func _build(holder: Node3D) -> Dictionary:
	var look: Variant = load(str(A["look"]))
	if look == null:
		return {"error": "can't load " + str(A["look"])}
	var built: Variant = look.build(int(A.get("seed", 0)), A.get("params", {}))
	var info := {"kind": ""}
	if built is Dictionary and built.has("model"):
		var ECB = load("res://scripts/world/ecurve/ec_build.gd")
		# built again the game's way: its registered recipe (Morpheas edits) applied, meshed through the cache
		var r: Dictionary = ECB.run(str(A["look"]), int(A.get("seed", 0)), A.get("params", {}))
		if r.is_empty() or r.get("body") == null and (r.get("parts", []) as Array).is_empty():
			return {"error": "ec_build made nothing: " + str(r.get("error", ""))}
		var nopts := {"now": true}
		if str(A.get("palette", "")) != "":
			nopts["palette"] = str(A["palette"])   # the empire / faction palette the game draws it with
		await ECB.nodes(r, holder, nopts)
		info["kind"] = "ecurve"
		var m = r.get("model", built["model"])
		var faces := 0
		var objects := 0
		var centres := []
		var boxes := {}
		for ly in m.get("layers", []):
			var lxf: Transform3D = ly.get("xf", Transform3D.IDENTITY)
			for o in ly.get("objects", []):
				objects += 1
				faces += (o.get("f", PackedInt32Array()) as PackedInt32Array).size() / 4
				var pts: PackedVector3Array = o.get("p", PackedVector3Array())
				if pts.is_empty():
					continue
				var sum := Vector3.ZERO
				var oxf: Transform3D = lxf * (o.get("xf", Transform3D.IDENTITY) as Transform3D)
				var lo := Vector3.INF
				var hi := -Vector3.INF
				for q in pts:
					sum += q
					var wq: Vector3 = oxf * q
					lo = lo.min(wq)
					hi = hi.max(wq)
				var cw: Vector3 = oxf * (sum / pts.size())
				centres.append([str(o.get("id", "")), cw.x, cw.y, cw.z])
				boxes[str(o.get("id", ""))] = [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z]
		info["centres"] = centres
		info["boxes"] = boxes   # (each object's bounds, model space: for pointing at it - ref_compare's mark)
		info["objects"] = objects
		info["faces"] = faces
		info["stats"] = r.get("stats", {})
	elif built is Dictionary and built.get("mesh") is Mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = built["mesh"]
		holder.add_child(mi)
		info["kind"] = "mesh"
	elif built is Node3D:
		holder.add_child(built)
		info["kind"] = "node"
	else:
		return {"error": "build() gave neither {model}, {mesh} nor a Node3D"}
	var tris := 0
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		if mesh:
			for s in mesh.get_surface_count():
				var a := mesh.surface_get_arrays(s)
				var ix: Variant = a[Mesh.ARRAY_INDEX]
				tris += (ix.size() if ix != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	info["triangles"] = tris
	return info


func _bounds(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
