class_name MorpheasView
extends Control
## Morpheas's preview: the built asset in a world of its own (a SubViewport), lit
## like a studio in the game's own look - ACES, bloom on what glows, a key light
## with shadows, a cool fill, a rim from behind, a soft sky for the metals to
## reflect - on a dark ground (or none). Drag to orbit, Shift+drag or the middle
## button to pan, the wheel to zoom; F frames it. A click picks the part under the
## cursor (picked); the wireframe shows the triangles.
## What a build gives (MorpheasAdapters: surfaces of arrays, or a node) comes in as
## meshes a piece a frame (show_result) - never one long frame - and every picked
## surface has a triangle mesh of its own (made on the build's worker) so a click
## finds the very triangle, and from it the part (MorpheasDebug's trace).
## In motion (anim: MorpheasAnim - an animal's Rig, a character's clips, a shader's
## beat) and its skeleton drawn over it (bones: one ImmediateMesh of lines a frame -
## each bone to its parent, a small diamond at each joint, the picked one lit): a click
## near a joint picks its bone (bone_picked); dragging the picked joint moves its rest
## position (bone_moved - written into the code's BONES).

signal picked(hit: Dictionary)       # {node, part (index into parts), face, point} or {} (nothing)
signal ready_shown(ms: float)        # every piece of the build is in
signal bone_picked(sk: Skeleton3D, bone: int)
signal bone_moved(sk: Skeleton3D, bone: int, rest: Vector3)   # (its new rest position, the skeleton's space)

const GROUND := Color(0.075, 0.07, 0.065)

var vp: SubViewport
var cam: Camera3D
var root: Node3D                 # what's shown
var ground: MeshInstance3D
var yaw := 0.7
var pitch := 0.32
var dist := 30.0
var target := Vector3.ZERO
var radius := 10.0
## The pieces drawn: [{node, surface, name, tri_offset, tris, tm, builder}]
var parts: Array = []
var _queue: Array = []           # pieces waiting for their mesh (one a frame)
var _t_show := 0
var _ghost: MeshInstance3D       # the paused build's partial mesh
var _hl: MeshInstance3D          # a picked part's triangles, lit
var _drag := false
var _moved := 0.0
var _panning := false
var wire := false
## The motion played (kept across builds of the same asset).
var anim := MorpheasAnim.new()
## The skeletons' bones drawn over the model.
var bones_on := true
## The picked bone: its skeleton and index (-1 none); its name kept across builds.
var bone_sk: Skeleton3D
var bone := -1
var _bone_name := ""
var _bones: MeshInstance3D       # the bones' lines (under the viewport: not part of what's shown)
var _bone_drag := false
var _drag_at := Vector3.ZERO     # (the dragged joint now, world)
var _skin_to := {}               # the build's skeleton and skin, for its skinned surfaces
var _skels: Array = []           # the skeletons shown (found once a build: not a search a frame)

static var _mats := {}


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	set_meta("no_tip", true)   # no hover help over the preview
	focus_mode = FOCUS_CLICK
	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vpc.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(vpc)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.mesh_lod_threshold = 0.0   # (the full meshes: the counts are theirs)
	vp.positional_shadow_atlas_size = 0
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE   # (drawn while showing: _process - a parked tool stops processing, and drawing)
	vpc.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = environment()
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.name = "Key"
	key.light_energy = 2.2
	key.light_color = Color(1.0, 0.95, 0.88)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	key.shadow_blur = 1.2
	vp.add_child(key)
	key.look_at_from_position(Vector3(-4, 6, 5), Vector3.ZERO, Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_energy = 0.5
	fill.light_color = Color(0.62, 0.72, 1.0)
	vp.add_child(fill)
	fill.look_at_from_position(Vector3(6, 2, 3), Vector3.ZERO, Vector3.UP)
	var rim := DirectionalLight3D.new()
	rim.name = "Rim"
	rim.light_energy = 1.1
	rim.light_color = Color(1.0, 0.8, 0.6)
	vp.add_child(rim)
	rim.look_at_from_position(Vector3(1, 3, -6), Vector3.ZERO, Vector3.UP)
	ground = MeshInstance3D.new()
	ground.name = "Ground"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	ground.mesh = pm
	ground.material_override = studio_materials()[0]
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vp.add_child(ground)
	root = Node3D.new()
	root.name = "Asset"
	vp.add_child(root)
	cam = Camera3D.new()
	cam.fov = 45.0
	cam.near = 0.05
	cam.far = 60000.0
	vp.add_child(cam)
	_aim()


## The preview's world: the game's look (ACES, glow) with a soft studio sky to reflect.
static func environment() -> Environment:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.11, 0.13, 0.17)
	sky_mat.sky_horizon_color = Color(0.32, 0.29, 0.26)
	sky_mat.ground_bottom_color = Color(0.04, 0.035, 0.03)
	sky_mat.ground_horizon_color = Color(0.2, 0.18, 0.16)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.032, 0.03)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	return env


## The preview's own materials (CosmosWarm draws them at the title): the ground, a picked
## part's highlight, the paused build's partial mesh.
static func studio_materials() -> Array:
	if _mats.is_empty():
		var g := StandardMaterial3D.new()
		g.albedo_color = GROUND
		g.roughness = 0.95
		_mats["ground"] = g
		var h := StandardMaterial3D.new()
		h.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		h.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		h.albedo_color = Color(1.0, 0.55, 0.12, 0.45)
		h.cull_mode = BaseMaterial3D.CULL_DISABLED
		h.no_depth_test = true
		h.render_priority = 2
		_mats["hl"] = h
		var p := StandardMaterial3D.new()
		p.albedo_color = Color(1.0, 0.62, 0.25)
		p.roughness = 0.6
		p.emission_enabled = true
		p.emission = Color(1.0, 0.45, 0.1)
		p.emission_energy_multiplier = 0.35
		p.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["partial"] = p
		var b := StandardMaterial3D.new()
		b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.vertex_color_use_as_albedo = true
		b.no_depth_test = true
		b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b.cull_mode = BaseMaterial3D.CULL_DISABLED
		b.render_priority = 3
		_mats["bones"] = b
	return [_mats["ground"], _mats["hl"], _mats["partial"], _mats["bones"]]


# --- What's shown ---------------------------------------------------------------------

## Clears the view for a new build's result (the old one stays until this is called).
func clear() -> void:
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
	parts.clear()
	_queue.clear()
	_hl = null
	bone_sk = null
	bone = -1
	_bone_drag = false
	_skin_to = {}
	_skels = []
	anim.unbind()


## A build's result (made on the worker - its pieces' arrays and triangle meshes): the meshes
## made a piece a frame (ready_shown when the last is in).
func show_result(r: Dictionary, frame_it: bool) -> void:
	clear()
	_t_show = Time.get_ticks_usec()
	if r.get("node") is Node3D:
		root.add_child(r["node"])
	var an: Dictionary = r.get("anim", {})
	if an.get("skeleton") is Skeleton3D and an.get("skin") is Skin:
		_skin_to = {"sk": an["skeleton"], "skin": an["skin"]}
	var si := 0
	for sf: Dictionary in r.get("surfaces", []):
		var off := 0
		for pc: Dictionary in sf.get("pieces", []):
			_queue.append({"sf": sf, "si": si, "piece": pc, "off": off})
			off += int(pc.get("tris", 0))
		si += 1
	radius = maxf(float(r.get("size", 0.0)), 0.5)
	if frame_it:
		frame(radius)
	if _queue.is_empty():
		_done_showing()


func _process(dt: float) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not _queue.is_empty():
		_add_piece(_queue.pop_front())   # (one mesh a frame)
		if _queue.is_empty():
			_done_showing()
	if root.visible:
		anim.advance(dt)
	_draw_bones()


func _done_showing() -> void:
	_skels = []   # (looked for again: everything's in)
	if radius <= 0.5 or root.get_child_count() > 0:
		var b := bounds()
		if b.size != Vector3.ZERO:
			radius = maxf(radius, b.size.length() * 0.5)
	ground.mesh.size = Vector2.ONE * maxf(radius * 8.0, 20.0)
	var b2 := bounds()
	ground.position.y = b2.position.y - 0.02 if b2.size != Vector3.ZERO else 0.0
	ready_shown.emit((Time.get_ticks_usec() - _t_show) / 1000.0)


func _add_piece(q: Dictionary) -> void:
	var sf: Dictionary = q["sf"]
	var pc: Dictionary = q["piece"]
	var mesh: Mesh = pc.get("mesh")
	if mesh == null:
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pc["arrays"], [], {}, int(sf.get("format", 0)))
		mesh = am
	var mat := MorpheasAdapters.material(sf.get("material", "plain"))
	if not sf.has("_mat"):
		sf["_mat"] = mat
	var node: GeometryInstance3D
	var sc := float(sf.get("scale", 1.0))
	if sf.has("custom"):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), Vector3.ZERO))
		mm.set_instance_custom_data(0, sf["custom"])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		node = mmi
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.scale = Vector3.ONE * sc
		node = mi
	node.name = str(sf.get("name", "Surface")).replace(" ", "_").replace(".", "_")
	node.material_override = sf["_mat"]
	if sf.get("xform") is Transform3D:   # (placed: a part of a node-built asset - MorpheasAdaptersWorld.harvest)
		node.transform = (sf["xform"] as Transform3D) * node.transform
	for k in sf.get("instance", {}):     # (instance uniforms: a deposit's mineral)
		node.set_instance_shader_parameter(k, sf["instance"][k])
	node.set_meta("morpheas_surface", int(q["si"]))
	root.add_child(node)
	if sf.get("skinned", false) and node is MeshInstance3D and not _skin_to.is_empty() and is_instance_valid(_skin_to["sk"]):
		var smi := node as MeshInstance3D   # (bound to the build's skeleton: it moves with its rig)
		smi.skeleton = smi.get_path_to(_skin_to["sk"])
		smi.skin = _skin_to["skin"]
		smi.extra_cull_margin = radius
	parts.append({"node": node, "surface": int(q["si"]), "name": str(sf.get("name", "Surface")), "tri_offset": int(q["off"]),
		"tris": int(pc.get("tris", 0)), "tm": pc.get("tm"), "scale": sc})


func busy() -> bool:
	return not _queue.is_empty()


## The bounds of what's shown (preview space).
func bounds() -> AABB:
	var out := AABB()
	var first := true
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.visible or gi == _hl:
			continue
		var a := gi.global_transform * gi.get_aabb()
		if first:
			out = a
			first = false
		else:
			out = out.merge(a)
	return out


## Triangles, vertices and surfaces of what's shown.
func stats() -> Dictionary:
	var tris := 0
	var verts := 0
	var surfaces := 0
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var k := 1
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			mesh = (g as MultiMeshInstance3D).multimesh.mesh
			k = (g as MultiMeshInstance3D).multimesh.instance_count
		if mesh == null or g == _hl or g == _ghost or not _drawn(g):
			continue   # (hidden parts - a character's solids merged into its Body - aren't drawn)
		for s in mesh.get_surface_count():
			var st := mesh_surface_stats(mesh, s)
			tris += st[0] * k
			verts += st[1] * k
			surfaces += 1
	return {"tris": tris, "verts": verts, "surfaces": surfaces}


## Shown under the asset's root (its own and its parents' visibility - not the root's: a paused
## build hides that).
func _drawn(n: Node) -> bool:
	while n and n != root:
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


## [triangles, vertices] of a mesh's surface.
static func mesh_surface_stats(mesh: Mesh, s: int) -> Array:
	if mesh is ArrayMesh:
		var am := mesh as ArrayMesh
		var ni := am.surface_get_array_index_len(s)
		var nv := am.surface_get_array_len(s)
		return [(ni if ni > 0 else nv) / 3, nv]
	var arr := mesh.surface_get_arrays(s)
	var nv2 := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var ix: Variant = arr[Mesh.ARRAY_INDEX]
	return [((ix as PackedInt32Array).size() if ix is PackedInt32Array and not (ix as PackedInt32Array).is_empty() else nv2) / 3, nv2]


func set_ground(on: bool) -> void:
	ground.visible = on


## The triangles drawn as lines (the engine's wireframe: meshes made from now on carry it).
func set_wire(on: bool) -> void:
	wire = on
	if on:
		RenderingServer.set_debug_generate_wireframes(true)
	vp.debug_draw = Viewport.DEBUG_DRAW_WIREFRAME if on else Viewport.DEBUG_DRAW_DISABLED


# --- The paused build's partial mesh, a picked part lit ----------------------------------

## The paused build's mesh so far (arrays) shown over the last build, or hidden (null).
## `fit`: a build in its own units (a ship's, made at unit size, scaled at its end) shown at the last one's.
func show_partial(arrays: Variant, fit := false) -> void:
	if _ghost and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	var shown := bounds()
	root.visible = arrays == null
	if arrays == null:
		return
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_ghost = MeshInstance3D.new()
	_ghost.name = "PartialBuild"
	_ghost.mesh = am
	_ghost.material_override = studio_materials()[2]
	var pb := am.get_aabb()
	var big := maxf(pb.size.x, maxf(pb.size.y, pb.size.z))
	var want := maxf(shown.size.x, maxf(shown.size.y, shown.size.z))
	if fit and big > 0.0 and want > big * 4.0:
		_ghost.scale = Vector3.ONE * (want / big) * 0.9
	vp.add_child(_ghost)


## Lights the triangles [from, to) of part `pi` (or nothing: -1).
func highlight(pi: int, from := 0, to := 0) -> void:
	if _hl and is_instance_valid(_hl):
		_hl.queue_free()
	_hl = null
	for p in parts:
		SelectOutline.show(p["node"], false)
	if pi < 0 or pi >= parts.size():
		return
	var p: Dictionary = parts[pi]
	var node: GeometryInstance3D = p["node"]
	if to <= from:
		SelectOutline.show(node, true)
		return
	var tm: TriangleMesh = p.get("tm")
	if tm == null:
		SelectOutline.show(node, true)
		return
	var faces := tm.get_faces()
	var a := clampi((from - int(p["tri_offset"])) * 3, 0, faces.size())
	var b := clampi((to - int(p["tri_offset"])) * 3, 0, faces.size())
	if b <= a:
		SelectOutline.show(node, true)
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(a, b):
		st.add_vertex(faces[i])
	_hl = MeshInstance3D.new()
	_hl.name = "Picked"
	_hl.mesh = st.commit()
	_hl.material_override = studio_materials()[1]
	_hl.transform = node.transform
	root.add_child(_hl)


## A selected node (the inspector's) outlined.
func outline(n: Node, on: bool) -> void:
	SelectOutline.show(n, on)


# --- The skeleton -----------------------------------------------------------------------

func set_bones(on: bool) -> void:
	bones_on = on


## The skeletons shown.
func skeletons() -> Array:
	if _skels.is_empty() or (_skels[0] != null and not is_instance_valid(_skels[0])):
		_skels = root.find_children("*", "Skeleton3D", true, false) if root.get_child_count() > 0 else []
		if _skels.is_empty():
			_skels = [null]   # (none: looked once)
	return [] if _skels[0] == null else _skels


## Each bone drawn: [{sk, bone, name, parent, at (world, posed now), rest (the skeleton's space)}].
func shown_bones() -> Array:
	var out: Array = []
	for sk: Skeleton3D in skeletons():
		if not sk.is_visible_in_tree():
			continue
		for i in sk.get_bone_count():
			out.append({"sk": sk, "bone": i, "name": sk.get_bone_name(i), "parent": sk.get_bone_parent(i),
				"at": sk.global_transform * sk.get_bone_global_pose(i).origin, "rest": sk.get_bone_global_rest(i).origin})
	return out


## Picks bone `i` of `sk` (-1: none) - lit in the drawing.
func select_bone(sk: Skeleton3D, i: int) -> void:
	bone_sk = sk if i >= 0 else null
	bone = i if sk != null else -1
	_bone_name = sk.get_bone_name(i) if sk != null and i >= 0 else ""


## The bone picked before a rebuild picked again (by its name) - or none.
func reselect_bone() -> bool:
	if _bone_name == "":
		return false
	for sk: Skeleton3D in skeletons():
		var i := sk.find_bone(_bone_name)
		if i >= 0:
			bone_sk = sk
			bone = i
			return true
	return false


## The bone whose joint is nearest `at` (the view's local position) within `px`: {sk, bone} or {}.
func pick_bone(at: Vector2, px := 12.0) -> Dictionary:
	if not bones_on:
		return {}
	var best := {}
	var best_d := px
	for b in shown_bones():
		var w: Vector3 = b["at"]
		if cam.is_position_behind(w):
			continue
		var d := to_view(w).distance_to(at)
		if d < best_d:
			best_d = d
			best = {"sk": b["sk"], "bone": b["bone"]}
	return best


## A world point where the view shows it (its local position).
func to_view(w: Vector3) -> Vector2:
	var p := cam.unproject_position(w)
	var vsz := Vector2(vp.size)
	return p * size / vsz if vsz.x > 0 and vsz.y > 0 else p


## The bones drawn, a frame (one ImmediateMesh, two surfaces): each bone a slim translucent
## shape from its parent's joint to its own (filled: it reads over any model), outlined, and a
## diamond at each joint; the picked one lit.
func _draw_bones() -> void:
	var list := shown_bones() if bones_on and root.visible else []
	if list.is_empty():
		if _bones:
			_bones.visible = false
		return
	if _bones == null:
		_bones = MeshInstance3D.new()
		_bones.name = "BoneLines"
		_bones.mesh = ImmediateMesh.new()
		_bones.material_override = studio_materials()[3]
		_bones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vp.add_child(_bones)
	_bones.visible = true
	var r := clampf(radius * 0.012, 0.004, 2.0)
	var at_of := {}
	for b in list:
		var w: Vector3 = b["at"]
		if _bone_drag and b["sk"] == bone_sk and int(b["bone"]) == bone:
			w = _drag_at
		at_of[[b["sk"], int(b["bone"])]] = w
	# [from, to, lit] each bone from its parent's joint.
	var segs: Array = []
	for b in list:
		var p := int(b["parent"])
		if p >= 0 and at_of.has([b["sk"], p]):
			segs.append([at_of[[b["sk"], p]], at_of[[b["sk"], int(b["bone"])]], b["sk"] == bone_sk and (int(b["bone"]) == bone or p == bone)])
	var im := _bones.mesh as ImmediateMesh
	im.clear_surfaces()
	var fill := Color(0.15, 0.6, 1.0, 0.42)
	var fill_lit := Color(1.0, 0.8, 0.15, 0.65)
	var line := Color(0.45, 0.85, 1.0, 1.0)
	var joint := Color(1.0, 0.5, 0.1, 1.0)
	var lit := Color(1.0, 0.95, 0.4, 1.0)
	if not segs.is_empty():
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for sg in segs:
			var ring := _bone_ring(sg[0], sg[1], r)
			if ring.is_empty():
				continue
			var c: Color = fill_lit if sg[2] else fill
			for i in 4:
				for v in [sg[0], ring[i], ring[(i + 1) % 4], sg[1], ring[(i + 1) % 4], ring[i]]:
					im.surface_set_color(c)
					im.surface_add_vertex(v)
		im.surface_end()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for sg in segs:
		var c2: Color = lit if sg[2] else line
		var ring := _bone_ring(sg[0], sg[1], r)
		var pairs: Array = [[sg[0], sg[1]]]
		for i in ring.size():
			pairs.append([sg[0], ring[i]])
			pairs.append([ring[i], sg[1]])
			pairs.append([ring[i], ring[(i + 1) % ring.size()]])
		for e in pairs:
			im.surface_set_color(c2)
			im.surface_add_vertex(e[0])
			im.surface_set_color(c2)
			im.surface_add_vertex(e[1])
	for b in list:
		var me: bool = b["sk"] == bone_sk and int(b["bone"]) == bone
		var w: Vector3 = at_of[[b["sk"], int(b["bone"])]]
		var c := lit if me else joint
		var k := r * (2.0 if me else 1.0)
		var tips := [Vector3(k, 0, 0), Vector3(-k, 0, 0), Vector3(0, k, 0), Vector3(0, -k, 0), Vector3(0, 0, k), Vector3(0, 0, -k)]
		for e in [[0, 2], [0, 3], [0, 4], [0, 5], [1, 2], [1, 3], [1, 4], [1, 5], [2, 4], [4, 3], [3, 5], [5, 2]]:
			im.surface_set_color(c)
			im.surface_add_vertex(w + tips[e[0]])
			im.surface_set_color(c)
			im.surface_add_vertex(w + tips[e[1]])
	im.surface_end()


## A bone's waist: four points round the line a to b, a fifth of the way along, its width by its length.
static func _bone_ring(a: Vector3, b: Vector3, r: float) -> Array:
	var d := b - a
	var ln := d.length()
	if ln < 1e-5:
		return []
	var n := d / ln
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var w := clampf(ln * 0.1, r * 0.4, r * 2.5)
	var m := a + d * 0.2
	return [m + u * w, m + v * w, m - u * w, m - v * w]


## (Dragging the picked joint) where the mouse at `at` puts it: in the plane through `through` facing the camera.
func _drag_point(at: Vector2, through: Vector3) -> Vector3:
	var vsz := Vector2(vp.size)
	var p := at * vsz / size if size.x > 0 and size.y > 0 else at
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var n := -cam.global_basis.z
	var den := d.dot(n)
	if absf(den) < 1e-5:
		return through
	return o + d * ((through - o).dot(n) / den)


## The picked joint dragged to `w` (world): its rest position moved as much (the skeleton's space).
func drag_bone_to(w: Vector3) -> Vector3:
	if bone_sk == null or bone < 0:
		return Vector3.ZERO
	var now := bone_sk.global_transform * bone_sk.get_bone_global_pose(bone).origin
	var rest := bone_sk.get_bone_global_rest(bone).origin
	return rest + bone_sk.global_transform.basis.inverse() * (w - now)


# --- Picking ---------------------------------------------------------------------------

## What's under `at` (the view's local position): {node, part, face, point} - the nearest.
func pick(at: Vector2) -> Dictionary:
	var vsz := Vector2(vp.size)
	var p := at * vsz / size if size.x > 0 and size.y > 0 else at
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	var best := {}
	var best_t := INF
	var i := 0
	for part in parts:
		var node: GeometryInstance3D = part["node"]
		var tm: TriangleMesh = part.get("tm")
		var inv := (node.global_transform * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(part["scale"])) if node is MultiMeshInstance3D else Transform3D.IDENTITY)).affine_inverse()
		if tm:
			var r := tm.intersect_ray(inv * o, (inv.basis * d).normalized())
			if not r.is_empty():
				var wp: Vector3 = inv.affine_inverse() * (r["position"] as Vector3)
				var t := o.distance_to(wp)
				if t < best_t:
					best_t = t
					best = {"node": node, "part": i, "face": int(r["face_index"]) + int(part["tri_offset"]), "point": wp}
		i += 1
	# (a node's own meshes - a station's, an animal's: by their boxes, nearest first)
	for g in root.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.has_meta("morpheas_surface") or mi == _hl or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var inv2 := mi.global_transform.affine_inverse()
		var lo := inv2 * o
		var ld := (inv2.basis * d).normalized()
		var hit: Variant = mi.get_aabb().intersects_ray(lo, ld)
		if hit == null:
			continue
		var wp2: Vector3 = mi.global_transform * (hit as Vector3)
		var t2 := o.distance_to(wp2)
		if t2 < best_t:
			best_t = t2
			best = {"node": mi, "part": -1, "face": -1, "point": wp2}
	return best


# --- The camera ------------------------------------------------------------------------

func frame(r := -1.0) -> void:
	if r > 0.0:
		radius = r
	var b := bounds()
	target = b.get_center() if b.size != Vector3.ZERO else Vector3.ZERO
	if b.size != Vector3.ZERO and r <= 0.0:
		radius = b.size.length() * 0.5
	dist = clampf(radius / tan(deg_to_rad(cam.fov * 0.5)) * 1.1, 1.0, 50000.0)
	_aim()


func _aim() -> void:
	if cam == null:
		return
	var from := target + Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw)) * dist
	cam.transform = Transform3D(Basis.looking_at(target - from, Vector3.UP), from)
	cam.near = clampf(dist * 0.002, 0.02, 5.0)
	cam.far = maxf(dist * 40.0, 1000.0)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb:
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			if mb.pressed:
				_drag = true
				_moved = 0.0
				_panning = mb.button_index == MOUSE_BUTTON_MIDDLE or mb.shift_pressed
				# (the picked joint grabbed: dragging it moves its rest position - where the code has it)
				_bone_drag = mb.button_index == MOUSE_BUTTON_LEFT and not mb.shift_pressed and anim.bones_editable and bones_on and bone_sk != null \
					and bone >= 0 and is_instance_valid(bone_sk) and to_view(bone_sk.global_transform * bone_sk.get_bone_global_pose(bone).origin).distance_to(mb.position) < 12.0
				if _bone_drag:
					_drag_at = bone_sk.global_transform * bone_sk.get_bone_global_pose(bone).origin
				grab_focus()
			else:
				if _bone_drag and _moved >= 4.0:
					bone_moved.emit(bone_sk, bone, drag_bone_to(_drag_at))
				elif _drag and _moved < 4.0 and mb.button_index == MOUSE_BUTTON_LEFT:
					var bp := pick_bone(mb.position)
					if not bp.is_empty() and not mb.ctrl_pressed:
						select_bone(bp["sk"], int(bp["bone"]))
						bone_picked.emit(bp["sk"], int(bp["bone"]))
					else:
						var hit := pick(mb.position)
						hit["ctrl"] = mb.ctrl_pressed
						picked.emit(hit)
				_drag = false
				_bone_drag = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(0.3, dist * 0.88)
			_aim()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(60000.0, dist / 0.88)
			_aim()
		accept_event()
	var mm := event as InputEventMouseMotion
	if mm and _drag:
		_moved += mm.relative.length()
		if _bone_drag:
			_drag_at = _drag_point(mm.position, _drag_at)
		elif _panning:
			var k := dist * 0.0016
			target += (-cam.global_basis.x * mm.relative.x + cam.global_basis.y * mm.relative.y) * k
		else:
			yaw -= mm.relative.x * 0.008
			pitch = clampf(pitch + mm.relative.y * 0.008, -1.45, 1.45)
		_aim()
		accept_event()
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_F and not k.ctrl_pressed:
		frame()
		accept_event()
