class_name MorpheasView
extends Control
## The generator's layer in ECurves' viewport - Morpheas has one viewport, ECurves' (MeshView: its camera,
## light, sky, grid, wireframe, gizmos, its selection), and what a generator builds is shown in it as the
## open ECurve scene's **base**: a collection ("Generated", meta "morpheas_base") of plain mesh parts in
## ECurves' scene and overview - each with its own materials, shaders and vertex data (colours, custom
## channels, bones), each part marked meta "morpheas_part". A rebuild (the code, the seed, the knobs) puts
## new parts in place of just those: what you added in ECurves (solids, edges) stays (MorpheasModel says
## which scene the base goes into).
##
## What a build gives (MorpheasAdapters: surfaces of arrays, or a node) comes in as meshes a piece a frame
## (show_result) - never one long frame - and every picked surface has a triangle mesh of its own (made on
## the build's worker) so a click finds the very triangle, and from it the part (MorpheasDebug's trace).
## A surface drawn with per-instance data (a plant's, a rock's: INSTANCE_CUSTOM) is a part too: a plain
## mesh part (not drawn itself - layers 0) carrying a one-instance MultiMesh child (meta "morpheas_draw")
## that draws it, kept on the part's mesh, material and place (_sync_carriers).
## In motion (anim: MorpheasAnim - an animal's Rig, a character's clips, a shader's beat) and its skeleton
## drawn over it (bones: one ImmediateMesh of lines a frame - each bone to its parent, a small diamond at
## each joint, the picked one lit): a click near a joint picks its bone (bone_picked); dragging the picked
## joint moves its rest position (bone_moved - written into the code's BONES).
## This Control is laid over ECurves' view (input passes through it to ECurves: view_input / clicked are
## ECurves' hooks into it, through Morpheas); the view draws only while it's shown and something moves.

signal picked(hit: Dictionary)       # {node, part (index into parts), face, point} or {} (nothing)
signal ready_shown(ms: float)        # every piece of the build is in
signal clearing                      # the build's parts are about to go (a new one's coming)
signal bone_picked(sk: Skeleton3D, bone: int)
signal bone_moved(sk: Skeleton3D, bone: int, rest: Vector3)   # (its new rest position, the skeleton's space)

const GROUND := Color(0.075, 0.07, 0.065)
## The meta on the base's collection (the generator, label, source, seed, empire, knobs) and on each of its parts.
const BASE_META := "morpheas_base"
const PART_META := "morpheas_part"

var ed: Control                  # ECurves (the MeshEditor)
var ev: Control                  # its view (MeshView)
var vp: SubViewport
var cam: Camera3D
## What's shown: the base's collection - in ECurves' scene once a build is shown there (else not in the tree).
var root: Node3D
var radius := 10.0
## The pieces drawn: [{node, surface, name, tri_offset, tris, tm, scale}]
var parts: Array = []
var _queue: Array = []           # pieces waiting for their mesh (one a frame)
var _t_show := 0
var _ghost: MeshInstance3D       # the paused build's partial mesh
var _hl: MeshInstance3D          # a picked part's triangles, lit
## The motion played (kept across builds of the same asset).
var anim := MorpheasAnim.new()
## The skeletons' bones drawn over the model (the viewport toolbar's Bones switch).
var bones_on := true
## The picked bone: its skeleton and index (-1 none); its name kept across builds.
var bone_sk: Skeleton3D
var bone := -1
var _bone_name := ""
var _bones: MeshInstance3D       # the bones' lines (in the view's world: not a part of the scene)
var _bone_drag := false
var _bone_press := false         # (a press on a joint: a pick, or the picked one's drag)
var _press_at := Vector2.ZERO
var _drag_at := Vector3.ZERO     # (the dragged joint now, world)
var _skin_to := {}               # the build's skeleton and skin, for its skinned surfaces
var _skels: Array = []           # the skeletons shown (found once a scene: not a search a frame)
var _skels_key: Array = []       # (the scene they were found in: its id, its children)
var _carriers: Array = []        # [part MeshInstance3D, its MultiMeshInstance3D]
var _ground_t := 0.0
var _ground_on := true
## The parts' snapping points drawn over the model (the viewport toolbar's Sockets switch): each socket a small
## diamond - a mount gold, a plug blue - with a line out along its joint's way and a tick for its up; the selected
## part's lit and bigger, and the sockets it would snap onto; a part being moved: a line from its plug to the mount
## it will snap onto (within reach).
var sockets_on := true
var _socks: MeshInstance3D
var _sock_nodes: Array = []      # (the nodes with sockets: looked for again every half second, not every frame)
var _sock_t := 0.0
var _sock_sig := 0
## The base's info (BASE_META) set on the collection each build.
var base_info := {}
## The build's parts' sockets ({part id: [socket...]}, the asset's space - AssetParts.finish).
var _sockets := {}
var _cages := {}        # (the build's parts' shape curves: AssetParts' cages)

static var _mats := {}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE   # (ECurves' view under it takes the input)
	set_meta("no_tip", true)
	root = _new_root()


## Laid over ECurves' view: its world, camera, light - the one viewport.
func attach(editor: Control) -> void:
	ed = editor
	ev = editor.view
	vp = ev.sv
	cam = ev.cam
	if get_parent() != ev:
		if get_parent():
			get_parent().remove_child(self)
		ev.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if ev.has_method("set_ground"):
		ev.set_ground(_ground_on)


func _exit_tree() -> void:
	if is_instance_valid(root) and root.get_parent() == null and not root.is_queued_for_deletion():
		root.free()   # (a collection never put in a scene)


func _new_root() -> Node3D:
	var r := Node3D.new()
	r.name = "Generated"
	r.set_meta("part_group", true)   # (a collection in ECurves' overview: hide, lock, select it whole)
	r.set_meta(BASE_META, {})
	return r


## The camera: ECurves' own (its orbit, kept on the view).
var yaw: float:
	get: return ev.yaw if ev else 0.7
	set(v):
		if ev:
			ev.yaw = v
var pitch: float:
	get: return -ev.pitch if ev else 0.32   # (ECurves' pitch is the other way round: looking down is < 0)
	set(v):
		if ev:
			ev.pitch = -v
var dist: float:
	get: return ev.dist if ev else 30.0
	set(v):
		if ev:
			ev.dist = v
var target: Vector3:
	get: return ev.target if ev else Vector3.ZERO
	set(v):
		if ev:
			ev.target = v


## The view-level studio materials (CosmosWarm draws them at the title): the ground, a picked part's
## highlight, the paused build's partial mesh, the bones.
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


# --- The base in the scene ----------------------------------------------------------------

## The collection in `model` (ECurves' scene), its parts made again by the next build: false - no scene.
func place_in(model: Node3D) -> bool:
	if model == null or not is_instance_valid(model):
		return false
	if not is_instance_valid(root) or root.is_queued_for_deletion():
		root = _new_root()
		parts.clear()
	if root.get_parent() != model:
		if root.get_parent():
			root.get_parent().remove_child(root)
		model.add_child(root)
	return true


## In ECurves' scene now (its collection there).
func placed() -> bool:
	return ed != null and is_instance_valid(root) and not root.is_queued_for_deletion() and ed.model != null and root.get_parent() == ed.model


## The scene went (ECurves opened another): nothing of the build's left to point at.
func _lost() -> void:
	root = _new_root()
	parts.clear()
	_queue.clear()
	_carriers.clear()
	_hl = null
	bone_sk = null
	bone = -1
	_skin_to = {}
	_skels = []
	_skels_key = []
	anim.unbind()


## The base's parts taken out (a new build's coming in their place): what you put in its collection
## (a solid, an edge's - anything not the generator's) moved out to the scene first, kept.
func clear() -> void:
	clearing.emit()   # (the build's ECurve objects let go first - your edits to them kept: MorpheasModel)
	if not is_instance_valid(root) or root.is_queued_for_deletion():
		_lost()
		return
	var model: Node = root.get_parent()
	for n in root.find_children("*", "Node3D", true, false):
		if not n.has_meta(PART_META) and model and not _inside_part(n):
			var gx := (n as Node3D).global_transform if n.is_inside_tree() else (n as Node3D).transform
			n.get_parent().remove_child(n)
			model.add_child(n)
			if n.is_inside_tree():
				(n as Node3D).global_transform = gx
	var gone: Array = []
	for c in root.get_children():
		root.remove_child(c)
		gone.append(c)
	if ed and ed.has_method("base_parts_gone"):
		ed.base_parts_gone(gone)   # (ECurves lets go of them: its selection, its undo steps on them)
	for c in gone:
		c.queue_free()
	parts.clear()
	_queue.clear()
	_carriers.clear()
	if _hl and is_instance_valid(_hl):
		_hl.queue_free()
	_hl = null
	bone_sk = null
	bone = -1
	_bone_drag = false
	_skin_to = {}
	_skels = []
	_skels_key = []
	anim.unbind()


## (a node the user put in the base collection) Inside one the generator made (a part's own child)?
func _inside_part(n: Node) -> bool:
	var p := n.get_parent()
	while p and p != root:
		if not p.has_meta(PART_META):
			return true   # (its parent already moved out with it)
		p = p.get_parent()
	return false


## A build's result (made on the worker - its pieces' arrays and triangle meshes) shown as the base's
## parts, in place of the last build's: the meshes made a piece a frame (ready_shown when the last is in).
func show_result(r: Dictionary, frame_it: bool) -> void:
	clear()
	root.set_meta(BASE_META, base_info.duplicate(true))
	root.set_meta("morpheas_built", str(base_info.get("adapter", "")))   # (whose parts these are: the scene's record is only theirs)
	var saved := base_info.duplicate(true)   # (as the scene's file keeps it: plain values - the knobs as text)
	saved["params"] = var_to_str(base_info.get("params", {}))
	root.set_meta("extras", {"atrapos_group": true, "morpheas_base": saved})
	var label := str(base_info.get("label", ""))
	root.name = ("%s (generated)" % label).validate_node_name() if label != "" else "Generated"
	_t_show = Time.get_ticks_usec()
	_sockets = r.get("sockets", {})
	_cages = r.get("cages", {})
	if r.get("node") is Node3D:
		var n: Node3D = r["node"]
		_mark(n)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):   # (its parts' sockets, in each one's space)
			if mi.has_meta("asset_part"):
				mi.set_meta("asset_sockets", AssetParts.local_sockets(_sockets.get(str(mi.get_meta("asset_part")), []), n.transform * AssetParts._to_root(mi, n)))
				if _cages.has(str(mi.get_meta("asset_part"))):   # (its shape curves' cage, its space: Tab edits them - MorpheasCurves)
					mi.set_meta("asset_cage", AssetParts.local_cage(_cages[str(mi.get_meta("asset_part"))], n.transform * AssetParts._to_root(mi, n)))
		root.add_child(n)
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
	for l: Array in r.get("lights", []):   # (an interior's lamps, as the game lights it: seen here and in a preview of it)
		var o := OmniLight3D.new()
		o.name = "Lamp"
		o.position = l[0]
		o.omni_range = float(l[1])
		o.light_energy = float(l[2])
		o.light_color = l[3]
		o.omni_attenuation = 0.9
		o.shadow_enabled = false
		o.set_meta(PART_META, true)
		root.add_child(o)
	radius = maxf(float(r.get("size", 0.0)), 0.5)
	if frame_it:
		frame(radius)
		if r.get("eye") is Array and ev != null:
			stand_in(r["eye"][0], r["eye"][1])   # (an interior: you inside it, looking round from there)
	if _queue.is_empty():
		_done_showing()


## Every node of a node-built asset marked the generator's.
static func _mark(n: Node) -> void:
	n.set_meta(PART_META, true)
	for c in n.find_children("*", "Node", true, false):
		c.set_meta(PART_META, true)


func _process(dt: float) -> void:
	if ev == null:
		return
	if not is_instance_valid(root) or root.is_queued_for_deletion() or (root.get_parent() != null and root.get_parent().is_queued_for_deletion()):
		_lost()   # (ECurves opened another scene: the collection went with the old one)
	var moving := false
	if not _queue.is_empty():
		if placed():
			_add_piece(_queue.pop_front())   # (one mesh a frame)
			if _queue.is_empty():
				_done_showing()
		moving = true
	if root.visible and placed():
		anim.advance(dt)
		moving = moving or (anim.has_motion() and anim.playing)
	if not _carriers.is_empty():
		_sync_carriers()
	if _draw_bones():
		moving = true
	_sock_t -= dt
	_draw_sockets()
	_ground_t -= dt
	if _ground_t <= 0.0:
		_ground_t = 0.5   # (paced by time: the scene's bounds, under them the ground)
		_place_ground()
	if moving and is_visible_in_tree():
		ev.request()   # (ECurves' view draws on request: a moving build, each frame - only while it's shown)


func _done_showing() -> void:
	_skels = []   # (looked for again: everything's in)
	_skels_key = []
	if radius <= 0.5 or root.get_child_count() > 0:
		var b := bounds()
		if b.size != Vector3.ZERO:
			radius = maxf(radius, b.size.length() * 0.5)
	_place_ground()
	if ed and ed.has_method("base_parts_shown"):
		ed.base_parts_shown()   # (ECurves' overview and selection see them)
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
	var sc := float(sf.get("scale", 1.0))
	var mi := MeshInstance3D.new()   # (the part: ECurves' plain mesh)
	mi.mesh = mesh
	mi.scale = Vector3.ONE * sc
	mi.name = _unique(str(sf.get("name", "Surface")).replace(" ", "_").replace(".", "_").validate_node_name())
	mi.material_override = sf["_mat"]
	if sf.has("ecurve") and (sf.get("pieces", []) as Array).size() <= 1:
		mi.set_meta(ECurveKit.META, sf["ecurve"])   # (a generator's ECurve object: MorpheasModel.link_ecurves makes it live)
	if sf.get("xform") is Transform3D:   # (placed: a part of a node-built asset - MorpheasAdaptersWorld.harvest)
		mi.transform = (sf["xform"] as Transform3D) * mi.transform
	var drawn: GeometryInstance3D = mi
	if sf.has("custom"):
		# (per-instance data: a one-instance MultiMesh draws it, the part carries it - not drawn itself)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, sf["custom"])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Draw"
		mmi.multimesh = mm
		mmi.material_override = sf["_mat"]
		mmi.set_meta(PART_META, true)
		mi.layers = 0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(mmi)
		mi.set_meta("morpheas_draw", mmi)
		_carriers.append([mi, mmi])
		drawn = mmi
	for k in sf.get("instance", {}):     # (instance uniforms: a deposit's mineral)
		drawn.set_instance_shader_parameter(k, sf["instance"][k])
	if sf.has("part"):   # (a part of the asset: its properties in the Properties tab, its sockets to snap to)
		mi.set_meta("asset_part", str(sf["part"]))
		mi.set_meta("asset_sockets", AssetParts.local_sockets(_sockets.get(str(sf["part"]), []), mi.transform))
		if _cages.has(str(sf["part"])):   # (its shape curves' cage, its space: Tab edits them - MorpheasCurves)
			mi.set_meta("asset_cage", AssetParts.local_cage(_cages[str(sf["part"])], mi.transform))
	mi.set_meta("morpheas_surface", int(q["si"]))
	mi.set_meta("morpheas_mat_key", Recipes.mat_kind(sf.get("material", "plain")))   # (its kind: found again after a reroll - Recipes.match_paths)
	mi.set_meta(PART_META, true)
	if sf.get("locked", false):
		mi.set_meta("no_select", true)   # (a part to see, not to pick - an insides' hull: ECurves' "not selectable", undone in the overview)
		mi.set_meta("gen_locked", true)   # (locked by its generator: never in a selection, never outlined - not "kept" as one you locked is)
	if sf.has("in_game"):
		mi.set_meta("in_game_material", MorpheasAdapters.material(sf["in_game"]))   # (in a preview in the game: drawn as the game draws it - an insides' hull solid, not a ghost)
	if sf.get("see_through", false):
		mi.set_meta("see_through", true)   # (a ghost: it hides nothing behind it - ECurves' points and edges inside it can be picked)
	root.add_child(mi)
	if sf.get("skinned", false) and not _skin_to.is_empty() and is_instance_valid(_skin_to["sk"]):
		mi.skeleton = mi.get_path_to(_skin_to["sk"])   # (bound to the build's skeleton: it moves with its rig)
		mi.skin = _skin_to["skin"]
		mi.extra_cull_margin = radius
	parts.append({"node": mi, "surface": int(q["si"]), "name": str(sf.get("name", "Surface")), "tri_offset": int(q["off"]),
		"tris": int(pc.get("tris", 0)), "tm": pc.get("tm"), "scale": 1.0})


func _unique(n: String) -> String:
	var s := n if n != "" else "Surface"
	var k := 2
	var out := s
	while root.has_node(NodePath(out)):
		out = "%s_%d" % [s, k]
		k += 1
	return out


## (each frame, cheap) A carried part's drawing kept on it: its mesh (ECurves edited it), its material
## (given one in ECurves - on the mesh's surface, or the part's override), its visibility.
func _sync_carriers() -> void:
	for c in _carriers:
		var mi: MeshInstance3D = c[0]
		var mmi: MultiMeshInstance3D = c[1]
		if not is_instance_valid(mi) or not is_instance_valid(mmi):
			continue
		if mmi.multimesh.mesh != mi.mesh and mi.mesh != null:
			mmi.multimesh.mesh = mi.mesh
		var want: Material = mi.material_override
		if want == null and mi.mesh and mi.mesh.get_surface_count() > 0:
			want = mi.mesh.surface_get_material(0)
		if want != null and mmi.material_override != want:
			mmi.material_override = want


func busy() -> bool:
	return not _queue.is_empty()


## The bounds of what's shown (the base: world space).
func bounds() -> AABB:
	var out := AABB()
	var first := true
	if not placed():
		return out
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi == _hl:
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
	if not placed():
		return {"tris": 0, "verts": 0, "surfaces": 0}
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var k := 1
		if g is MeshInstance3D:
			if (g as MeshInstance3D).has_meta("morpheas_draw"):
				continue   # (a carried part: its MultiMesh counts it)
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


## Shown under the base (its own and its parents' visibility - not the collection's: a paused build hides that).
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


## The dark floor under the scene (ECurves' view's: off - it floats, as in space).
func set_ground(on: bool) -> void:
	_ground_on = on
	if ev and ev.has_method("set_ground"):
		ev.set_ground(on)
		_place_ground()


func _place_ground() -> void:
	if ev == null or not _ground_on or not ev.has_method("place_ground") or ed == null or ed.model == null:
		return
	var b := AABB()
	var first := true
	for p in ed.parts():
		var mi := p as MeshInstance3D
		if not mi.is_visible_in_tree():
			continue
		var a := mi.global_transform * mi.get_aabb()
		b = a if first else b.merge(a)
		first = false
	ev.place_ground(b if not first else AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2)))


## The triangles drawn as lines: ECurves' wireframe (its Wireframe, Shift+W).
func set_wire(on: bool) -> void:
	if ed and ed.wire_on() != on:
		ed.toggle_wire()


var wire: bool:
	get: return ed != null and ed.wire_on()


# --- The paused build's partial mesh, a picked part lit ----------------------------------

## The paused build's mesh so far (arrays) shown over the last build, or hidden (null).
## `fit`: a build in its own units (a ship's, made at unit size, scaled at its end) shown at the last one's.
func show_partial(arrays: Variant, fit := false) -> void:
	if _ghost and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	var shown := bounds()
	root.visible = arrays == null
	if ev:
		ev.request()
	if arrays == null or vp == null:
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
	vp.add_child(_ghost)   # (in the view's world: not a part of the scene)


## Lights the triangles [from, to) of part `pi` (or nothing: -1).
func highlight(pi: int, from := 0, to := 0) -> void:
	if _hl and is_instance_valid(_hl):
		_hl.queue_free()
	_hl = null
	for p in parts:
		if is_instance_valid(p["node"]):
			SelectOutline.show(p["node"], false)
	if ev:
		ev.request()
	if pi < 0 or pi >= parts.size() or not is_instance_valid(parts[pi]["node"]):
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
	vp.add_child(_hl)   # (in the view's world, over the part: not a part of the scene)
	_hl.global_transform = node.global_transform


## A selected node (the inspector's) outlined.
func outline(n: Node, on: bool) -> void:
	SelectOutline.show(n, on)
	if ev:
		ev.request()


# --- The skeleton -----------------------------------------------------------------------

func set_sockets(on: bool) -> void:
	sockets_on = on
	_sock_sig = 0
	if ev:
		ev.request()


## The sockets of the scene's parts drawn (only when something about them changed: where they are, what's picked).
func _draw_sockets() -> void:
	var scene: Node = ed.model if ed and is_instance_valid(ed.model) else null
	if _sock_t <= 0.0:
		_sock_t = 0.5
		_sock_nodes = []
		if scene:
			for n in scene.find_children("*", "Node3D", true, false):
				if n.has_meta("asset_sockets") and not (n.get_meta("asset_sockets") as Array).is_empty():
					_sock_nodes.append(n)
	var shown: Array = _sock_nodes.filter(func(n): return is_instance_valid(n) and (n as Node).is_inside_tree() and (n as Node3D).is_visible_in_tree()) if sockets_on else []
	var sel: Array = ed.selected_parts() if ed and ed.has_method("selected_parts") else []
	var moving: bool = ed != null and ed.get("xf") is Dictionary and not (ed.get("xf") as Dictionary).is_empty()
	# (ready to snap: a selected part's socket right up to one of its kind - both glow, blinking green)
	var ready := {}
	for n in sel:
		if not is_instance_valid(n) or not (n as Node).has_meta("asset_sockets") or not n is Node3D:
			continue
		var reach := MorpheasParts.reach_of(n)
		var gx0 := (n as Node3D).global_transform
		for o: Node3D in shown:
			if o == n:
				continue
			var ox := o.global_transform
			var theirs: Array = o.get_meta("asset_sockets")
			var mine0: Array = (n as Node).get_meta("asset_sockets")
			for ai in mine0.size():
				var a: Dictionary = mine0[ai]
				for bi in theirs.size():
					var b: Dictionary = theirs[bi]
					if str(a["kind"]) == str(b["kind"]) and bool(a["plug"]) != bool(b["plug"]) and (gx0 * (a["at"] as Vector3)).distance_to(ox * (b["at"] as Vector3)) <= reach:
						ready[[n.get_instance_id(), ai]] = true
						ready[[o.get_instance_id(), bi]] = true
	var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012) if not ready.is_empty() else 0.0
	var sig := hash([shown.map(func(n): return (n as Node3D).global_transform), sel.map(func(n): return n.get_instance_id() if is_instance_valid(n) else 0), moving, radius, ready.keys(), snappedf(blink, 0.05)])
	if sig == _sock_sig:
		return
	_sock_sig = sig
	if shown.is_empty() or not sel.any(func(n): return is_instance_valid(n) and (n as Node).has_meta("asset_sockets")):
		if _socks and _socks.visible:
			_socks.visible = false
			ev.request()
		return
	if _socks == null or not is_instance_valid(_socks):
		_socks = MeshInstance3D.new()
		_socks.name = "SocketMarks"
		_socks.mesh = ImmediateMesh.new()
		_socks.material_override = studio_materials()[3]
		_socks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vp.add_child(_socks)
	_socks.visible = true
	var kinds := {}   # (the kinds the selected parts plug into or take: their partners lit)
	for n in sel:
		if is_instance_valid(n) and (n as Node).has_meta("asset_sockets"):
			for sk: Dictionary in (n as Node).get_meta("asset_sockets"):
				kinds[[str(sk["kind"]), not bool(sk["plug"])]] = true
	var r := clampf(radius * 0.005, 0.0125, 0.75)   # (small: a quarter of what they were - the user's call)
	var marks: Array = []   # [at, dir, up, colour, size]
	for n: Node3D in shown:
		var gx := n.global_transform
		var mine := n in sel
		var socks: Array = n.get_meta("asset_sockets")
		for si in socks.size():
			var sk: Dictionary = socks[si]
			if ready.has([n.get_instance_id(), si]):   # (ready to snap: glowing, blinking green - a halo round it)
				var at0 := gx * (sk["at"] as Vector3)
				var d0 := (gx.basis * (sk["dir"] as Vector3)).normalized()
				var u0 := (gx.basis * (sk["up"] as Vector3)).normalized()
				marks.append([at0, d0, u0, Color(0.3, 1.0, 0.45, 0.35 + 0.35 * blink), r * (2.2 + 0.8 * blink), "glow"])
				marks.append([at0, d0, u0, Color(0.3, 1.0, 0.45).lerp(Color(0.85, 1.0, 0.9), blink), r * 1.1])
				continue
			var plug := bool(sk["plug"])
			if not mine and not kinds.has([str(sk["kind"]), plug]):
				continue   # (only what the picked part has, and where it could snap: the markers follow what's selected)
			var c := (Color(0.3, 0.75, 1.0) if plug else Color(1.0, 0.78, 0.2))
			if not mine:
				c = c.lightened(0.35)   # (a partner's: where it would go)
			marks.append([gx * (sk["at"] as Vector3), (gx.basis * (sk["dir"] as Vector3)).normalized(), (gx.basis * (sk["up"] as Vector3)).normalized(), c, r * (1.3 if not mine else 1.0)])
	var im := _socks.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var cb := cam.global_transform.basis if cam else Basis.IDENTITY
	for mk: Array in marks:   # (a glow: a disc facing you, bright in its middle, fading to nothing at its edge - soft)
		if mk.size() < 6:
			continue
		var at1: Vector3 = mk[0]
		var s1: float = mk[4]
		var c1: Color = mk[3]
		for k in 20:
			var a0 := TAU * float(k) / 20.0
			var a1 := TAU * float(k + 1) / 20.0
			im.surface_set_color(c1)
			im.surface_add_vertex(at1)
			im.surface_set_color(Color(c1, 0.0))
			im.surface_add_vertex(at1 + (cb.x * cos(a0) + cb.y * sin(a0)) * s1)
			im.surface_set_color(Color(c1, 0.0))
			im.surface_add_vertex(at1 + (cb.x * cos(a1) + cb.y * sin(a1)) * s1)
	for mk: Array in marks:   # (a diamond: six points round the socket)
		if mk.size() > 5:
			continue
		var at: Vector3 = mk[0]
		var s: float = mk[4]
		var ax := [Vector3.RIGHT * s, Vector3.UP * s, Vector3.BACK * s]
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var a: Vector3 = at + ax[0] * sx
					var b: Vector3 = at + ax[1] * sy
					var cc: Vector3 = at + ax[2] * sz
					for v in [a, b, cc]:
						im.surface_set_color(mk[3] * Color(1, 1, 1, 0.85))
						im.surface_add_vertex(v)
	im.surface_end()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for mk: Array in marks:   # (its way out, its up)
		if mk.size() > 5:
			continue
		var at2: Vector3 = mk[0]
		for v in [at2, at2 + (mk[1] as Vector3) * float(mk[4]) * 4.0, at2, at2 + (mk[2] as Vector3) * float(mk[4]) * 2.0]:
			im.surface_set_color(mk[3])
			im.surface_add_vertex(v)
	if moving:   # (a part being moved: where it will snap)
		for n in sel:
			if not is_instance_valid(n) or not (n as Node).has_meta("asset_sockets"):
				continue
			var s2 := AssetParts.snap(n, shown, MorpheasParts.reach_of(n))   # (as MorpheasParts snaps it)
			if s2.is_empty():
				continue
			for sk2: Dictionary in (n as Node).get_meta("asset_sockets"):
				if str(sk2["kind"]) == str(s2["kind"]):
					var from: Vector3 = (n as Node3D).global_transform * (sk2["at"] as Vector3)
					var to: Vector3 = (s2["xform"] as Transform3D) * (sk2["at"] as Vector3)
					for v in [from, to]:
						im.surface_set_color(Color(0.4, 1.0, 0.5))
						im.surface_add_vertex(v)
	im.surface_end()
	ev.request()


func set_bones(on: bool) -> void:
	bones_on = on
	if ev:
		ev.request()


## The skeletons shown: every one in the open scene - the generator's build's and a model's of yours (a
## character's rig) - looked for again when the scene changes.
func skeletons() -> Array:
	var base: Node = ed.model if ed != null and is_instance_valid(ed.model) else (root if is_instance_valid(root) else null)
	var key := [base.get_instance_id(), base.get_child_count()] if base else []
	if key != _skels_key or (not _skels.is_empty() and _skels[0] != null and not is_instance_valid(_skels[0])):
		_skels_key = key
		_skels = base.find_children("*", "Skeleton3D", true, false) if base and base.get_child_count() > 0 else []
		if _skels.is_empty():
			_skels = [null]   # (none: looked once)
	return [] if _skels.is_empty() or _skels[0] == null else _skels


## True when `sk` is the generator's build's (its joints picked and dragged into the code's BONES); a
## model's own skeleton is shown only.
func is_build_skeleton(sk: Skeleton3D) -> bool:
	return sk != null and is_instance_valid(root) and root.is_ancestor_of(sk)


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
		if not is_build_skeleton(b["sk"]):
			continue   # (a model's own skeleton: shown, not edited here)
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
	return p * size / vsz if vsz.x > 0 and vsz.y > 0 and size.x > 0 else p


## The bones drawn, a frame (one ImmediateMesh, two surfaces): each bone a slim translucent shape from its
## parent's joint to its own (filled: it reads over any model), outlined, and a diamond at each joint; the
## picked one lit. True when drawn (the view asked for a frame).
func _draw_bones() -> bool:
	var list := shown_bones() if bones_on else []
	if list.is_empty():
		if _bones and _bones.visible:
			_bones.visible = false
			ev.request()
		return false
	if _bones == null or not is_instance_valid(_bones):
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
	return true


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


# --- ECurves' view's input, first (its hooks: MeshEditor._view_input) ----------------------------

## A left press on a joint (the bones shown): its bone picked on release, the picked one dragged - taken
## from ECurves (true); anything else is ECurves' (orbit, select, its tools).
func view_input(e: InputEvent) -> bool:
	var mb := e as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			if mb.shift_pressed or mb.ctrl_pressed or mb.alt_pressed or not bones_on or not placed():
				return false
			var bp := pick_bone(mb.position)
			if bp.is_empty():
				return false
			_bone_press = true
			_press_at = mb.position
			# (the picked joint grabbed: dragging it moves its rest position - where the code has it)
			_bone_drag = anim.bones_editable and bone_sk == bp["sk"] and bone == int(bp["bone"]) and is_instance_valid(bone_sk)
			if _bone_drag:
				_drag_at = bone_sk.global_transform * bone_sk.get_bone_global_pose(bone).origin
			return true
		if not _bone_press:
			return false
		_bone_press = false
		var moved := mb.position.distance_to(_press_at) >= 4.0
		if _bone_drag and moved:
			bone_moved.emit(bone_sk, bone, drag_bone_to(_drag_at))
		elif not moved:
			var bp2 := pick_bone(mb.position)
			if not bp2.is_empty():
				select_bone(bp2["sk"], int(bp2["bone"]))
				bone_picked.emit(bp2["sk"], int(bp2["bone"]))
		_bone_drag = false
		ev.request()
		return true
	var mm := e as InputEventMouseMotion
	if mm and _bone_press:
		if _bone_drag:
			_drag_at = _drag_point(mm.position, _drag_at)
			ev.request()
		return true
	return false


## ECurves' click (it has selected - or let go of - what's under it): the generator's part under it, its
## triangle, given to the inspector (picked); Ctrl: and the code line that made it.
func clicked(at: Vector2, ctrl: bool) -> void:
	if not placed():
		return
	var hit := pick(at)
	hit["ctrl"] = ctrl
	picked.emit(hit)


# --- Picking ---------------------------------------------------------------------------

## What's under `at` (the view's local position): {node, part, face, point} - the nearest.
func pick(at: Vector2) -> Dictionary:
	if cam == null or not placed():
		return {}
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
		if not is_instance_valid(node) or not node.is_visible_in_tree() or (ed and ed.has_method("local_out") and ed.local_out(node)):
			i += 1
			continue   # (hidden - by you or a local view)
		var inv := node.global_transform.affine_inverse()
		if tm:
			var r := tm.intersect_ray(inv * o, (inv.basis * d).normalized())
			if not r.is_empty():
				var wp: Vector3 = node.global_transform * (r["position"] as Vector3)
				var t := o.distance_to(wp)
				if t < best_t:
					best_t = t
					best = {"node": node, "part": i, "face": int(r["face_index"]) + int(part["tri_offset"]), "point": wp}
		i += 1
	# (a node's own meshes - a station's, an animal's: by their boxes, nearest first)
	for g in root.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.has_meta("morpheas_surface") or mi.mesh == null or not mi.is_visible_in_tree():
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

## ECurves' camera framing the base (`r` > 0: that radius about its centre).
## The camera put inside what's built (an interior): standing at `at` (the build's own space), looking `look` -
## orbiting turns you round where you stand, the wheel walks you in and out, a pan steps you sideways.
func stand_in(at: Vector3, look: Vector3) -> void:
	var l := look.normalized()
	ev.target = root.global_transform * at
	ev.dist = 0.05
	ev.yaw = atan2(-l.x, -l.z)
	ev.pitch = asin(clampf(l.y, -1.0, 1.0))
	ev.min_far = maxf(100.0, radius * 4.0)   # (the far end of a big hall not cut off)
	_grid_inside(true)
	ev.update_camera()


## The editor's floor grid hidden while you stand inside (it would cut through the rooms at its height), back after.
func _grid_inside(inside: bool) -> void:
	var g: Node3D = ev.grid_mi if ev.grid_mi != null and is_instance_valid(ev.grid_mi) else ev.sv.get_node_or_null("Grid") as Node3D
	if g == null:
		return
	if inside:
		if g.visible:
			g.visible = false
			g.set_meta("hidden_inside", true)
	elif g.has_meta("hidden_inside"):
		g.remove_meta("hidden_inside")
		g.visible = true


func frame(r := -1.0) -> void:
	if ev == null:
		return
	if r > 0.0:
		radius = r
	var b := bounds()
	var c := b.get_center() if b.size != Vector3.ZERO else Vector3.ZERO
	if b.size != Vector3.ZERO and r <= 0.0:
		radius = b.size.length() * 0.5
	_grid_inside(false)
	ev.min_far = 100.0
	ev.target = c
	ev.dist = clampf(radius / tan(deg_to_rad(cam.fov * 0.5)) * 1.1, 0.3, 50000.0)
	ev.update_camera()
