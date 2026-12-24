extends SubViewportContainer
## A 3D view of one of the game's assets - a ship, a character - in a window of the UI: its own little world
## (own_world_3d: it never sees the game's), a camera framing the model by its box, a key light, a fill and a rim,
## the model turning slowly. Drawn only while it's on screen (UPDATE_WHEN_VISIBLE). The model is made by the same
## code the game makes it with - the empires' designs (EmpireHulls, as CosmosHull gives them to a ship of that class),
## your ship (MinoanShip), the characters (Characters, merged as the game's people - CosmosModels) - their builds on
## workers (nothing heavy in a frame): the view is empty till it's in. No class name (loaded by path - live reload):
##   const AssetView := preload("res://scripts/ui/asset_view.gd")
##   var v := AssetView.new(); v.custom_minimum_size = Vector2(420, 300); box.add_child(v)
##   v.show_ship("traced_athens_dromeus")    # a ship class (a design id - Shipyard / EnemyTypes)
##   v.show_character("minoan")               # a character (an art id of Characters)
##   v.show_character("guard", "bust")         # head and shoulders (a comms portrait)
## Where a live view a row would be too much (a list's icons, the HUD gauge's outline), the model rendered once into
## a texture kept for the run (`icon`: handed out at once, filled in when it's drawn):
##   pic.texture = AssetView.icon("ship", "traced_athens_dromeus", 192)
##   gauge.silhouette = AssetView.icon("ship", "traced_minoa_atrapos", 256, "top")    # seen from above, nose up

const SELF := "res://scripts/ui/asset_view.gd"
const Characters := preload("res://scripts/world/models/android/characters.gd")

## The ship classes' hulls in 3D: ShipDesigns.hull_of's (its empire's EmpireHulls design, or the Atrapos's
## MinoanShip). (BIG_CLASSES: unused since hull_of - kept till a publish, live reload.)
const BIG_CLASSES := ["freighter", "frigate", "cruiser", "battleship", "dreadnought"]
const FOV := 30.0
const TURN := 0.32                     # (rad a second: the slow turn)

var kind := ""                         # "ship" / "character" / "" (nothing yet)
var id := ""
var framing := "three_quarter"         # three_quarter / top (from above, nose up) / bust (head and shoulders) / full /
                                       # portrait (as bust, turned to the right) / front (a character face on, flat - an outline)
var turning := true
var _vp: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _model: Node3D
var _wait := false                     # (its build not in yet: looked at each frame)
var _yaw := 0.0


func _init() -> void:
	stretch = true
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS   # (the menus it's in pause the game: it turns on)
	_vp = SubViewport.new()
	_vp.name = "View"
	_setup_viewport(_vp)
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	_pivot = _vp.get_node("Pivot")
	_cam = _vp.get_node("Camera")


## A ship class's hull (a design id - Shipyard / EnemyTypes; "": the Atrapos).
func show_ship(ship_id: String, how := "three_quarter") -> void:
	_show("ship", ship_id, how)


## A character (Characters' art id: "player" - the automaton, "minoan", "guard", "pirate", "kilon"...).
func show_character(art_id: String, how := "full") -> void:
	_show("character", art_id, how)


func _show(k: String, i: String, how: String) -> void:
	if k == kind and i == id and how == framing and (_model != null or _wait):
		return
	kind = k
	id = i
	framing = how
	if _model:
		_model.queue_free()
		_model = null
	_wait = true
	_yaw = 0.0
	_try()


## The model put in once its build is (a frame each till then).
func _try() -> void:
	if not _wait or not ModelSource.ready(kind, id):
		return
	_wait = false
	_model = ModelSource.make(kind, id)
	if _model == null:
		return
	_pivot.add_child(_model)
	_frame(_cam, _model, framing, size.x / maxf(1.0, size.y))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _model:
		_frame(_cam, _model, framing, size.x / maxf(1.0, size.y))   # (a wider or taller window: framed again)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _wait:
		_try()
	if _model and turning and not framing in ["top", "front"]:
		_yaw += delta * TURN
		_pivot.rotation.y = _yaw if framing in ["three_quarter", "full"] else sin(_yaw * 0.8) * 0.35


# --- The little world: lights, sky, camera (shared by the icons' studio) -------------------------------------------

static var _env: Environment = null


## The world's look, shared by every view: an even studio sky for the metals' reflections and the ambient light, the
## game's tone mapping, a little glow for the lamps; the background clear (the panel behind shows through).
static func environment() -> Environment:
	if _env == null:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.32, 0.4, 0.52)
		sky_mat.sky_horizon_color = Color(0.55, 0.58, 0.62)
		sky_mat.ground_horizon_color = Color(0.3, 0.3, 0.32)
		sky_mat.ground_bottom_color = Color(0.08, 0.08, 0.1)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_64
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.55
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.05
		env.tonemap_white = 6.0
		env.glow_enabled = true
		env.glow_intensity = 0.4
		env.glow_hdr_threshold = 1.2
		_env = env
	return _env


static func _setup_viewport(vp: SubViewport) -> void:
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.mesh_lod_threshold = 0.0           # (the models whole, at every size)
	vp.positional_shadow_atlas_size = 0
	vp.size = Vector2i(256, 256)
	var we := WorldEnvironment.new()
	we.environment = environment()
	vp.add_child(we)
	# Key (warm, high on the left), fill (cool, low on the right), rim (behind).
	for l in [[Vector3(-0.75, -2.4, 0.0), 1.5, Color(1.0, 0.95, 0.88)], [Vector3(-0.2, 0.9, 0.0), 0.45, Color(0.7, 0.8, 1.0)],
			[Vector3(-0.35, 0.3, 0.0), 0.9, Color(0.85, 0.92, 1.0)]]:
		var d := DirectionalLight3D.new()
		d.rotation = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		vp.add_child(d)
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	vp.add_child(pivot)
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.fov = FOV
	cam.near = 0.05
	cam.far = 5000.0
	vp.add_child(cam)


## The model's box (its meshes', in the pivot's space).
static func box_of(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.visible:
			continue
		var t := model.global_transform.affine_inverse() * m.global_transform if model.is_inside_tree() else _local_to(model, m)
		var b := t * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


static func _local_to(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var at: Node = n
	while at != null and at != root:
		if at is Node3D:
			t = (at as Node3D).transform * t
		at = at.get_parent()
	return t


## The camera set to show the model whole (or its head and shoulders): by its box.
static func _frame(cam: Camera3D, model: Node3D, how: String, aspect := 1.0) -> void:
	var box: AABB = model.get_meta("box") if model.has_meta("box") else box_of(model)
	if box.size == Vector3.ZERO:
		return
	model.set_meta("box", box)   # (its box as made: framed again on a resize, wherever it's moved to)
	model.position = -box.get_center() if not how in ["bust", "portrait", "full", "front"] else Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
	if how == "portrait":
		model.position = Vector3(0, -box.position.y, 0)   # (what it holds out is in its box: its head stands over its feet)
	var c := Vector3.ZERO
	var dir := Vector3(-0.85, 0.5, -1.15).normalized()   # (from ahead, above and to the side: the nose turned to you)
	# (turning round its upright axis, seen from a little above: its footprint's diagonal across, foreshortened up and
	# down - the window's narrower side fits whichever is more)
	var span := Vector2(box.size.x, box.size.z).length()
	var el := asin(dir.y)
	var tall := (span * sin(el) + box.size.y * cos(el)) * 0.5
	var r := (maxf(tall, span * 0.5 / aspect) if aspect >= 1.0 else maxf(tall * maxf(aspect, 0.01), span * 0.5)) * 1.2   # (and a margin: the near end looms larger)
	match how:
		"top":
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.keep_aspect = Camera3D.KEEP_HEIGHT
			cam.size = maxf(box.size.z, box.size.x) * 1.04
			_aim(cam, Vector3(0, box.size.y + 10.0, 0), Vector3.ZERO, Vector3(0, 0, -1))
			cam.near = 0.05
			cam.far = box.size.y + 30.0
			return
		"front":
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.keep_aspect = Camera3D.KEEP_HEIGHT
			cam.size = maxf(box.size.y, box.size.x) * 1.04
			_aim(cam, Vector3(0, box.size.y * 0.5, box.size.z + 10.0), Vector3(0, box.size.y * 0.5, 0), Vector3.UP)
			cam.near = 0.05
			cam.far = box.size.z * 2.0 + 30.0
			return
		"bust":
			var h := box.size.y
			c = Vector3(0, h * 0.8, 0)
			r = h * 0.24
			dir = Vector3(0.1, 0.06, 1.0).normalized()
		"portrait":   # (head and shoulders, turned three quarters to the picture's right: the health panel's)
			var h := box.size.y
			c = Vector3(0, h * 0.868, 0.02)
			r = h * 0.138
			dir = Vector3(-0.78, 0.06, 0.62).normalized()
		"full":
			var h := box.size.y
			c = Vector3(0, h * 0.5, 0)
			r = h * 0.55
			dir = Vector3(0.3, 0.12, 1.0).normalized()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = FOV
	cam.keep_aspect = Camera3D.KEEP_HEIGHT if aspect >= 1.0 else Camera3D.KEEP_WIDTH   # (the narrower side fits it)
	var dist := r / sin(deg_to_rad(FOV) * 0.5) * 1.02
	_aim(cam, c + dir * dist, c, Vector3.UP)
	cam.near = maxf(0.02, dist - r * 2.0)
	cam.far = dist + r * 3.0


## The camera at `from`, looking at `at` (in or out of the tree).
static func _aim(cam: Camera3D, from: Vector3, at: Vector3, up: Vector3) -> void:
	cam.transform = Transform3D(Basis.looking_at(at - from, up), from)


# --- The icons: a model rendered once into a texture kept for the run ----------------------------------------------

static var _icons := {}                # key -> ImageTexture (filled in when drawn)
static var _queue: Array = []          # [key, kind, id, px, how] still to draw
static var _pumping := false


## `kind`'s `id` drawn once at `px` square (`how`: as a view's framing) - the texture at once (clear), its picture in
## a few frames later (a build first: on a worker). Headless (tests): stays clear.
static func icon(k: String, i: String, px := 192, how := "three_quarter") -> Texture2D:
	var key := "%s|%s|%d|%s" % [k, i, px, how]
	if _icons.has(key):
		return _icons[key]
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	_icons[key] = tex
	if DisplayServer.get_name() != "headless":
		_queue.append([key, k, i, px, how])
		if not _pumping:
			_pump()
	return tex


## Whether an icon's picture is in (drawn).
static func icon_done(k: String, i: String, px := 192, how := "three_quarter") -> bool:
	var key := "%s|%s|%d|%s" % [k, i, px, how]
	return _icons.has(key) and not _queue.any(func(q): return q[0] == key)


## Every icon drawn again (the models' code changed: live reload).
static func redraw_icons() -> void:
	for key in _icons:
		var p: PackedStringArray = str(key).split("|")
		if not _queue.any(func(q): return q[0] == key):
			_queue.append([key, p[0], p[1], int(p[2]), p[3]])
	if not _pumping and not _queue.is_empty():
		_pump()


## (A coroutine) The icons drawn, one at a time, in a studio of their own (an off-screen viewport under the root).
static func _pump() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_pumping = true
	var studio: SubViewport = tree.root.get_node_or_null("ModelIcons")
	if studio == null:
		studio = SubViewport.new()
		studio.name = "ModelIcons"
		_setup_viewport(studio)
		studio.render_target_update_mode = SubViewport.UPDATE_DISABLED
		tree.root.add_child(studio)
	while not _queue.is_empty():
		var q: Array = _queue[0]
		while not ModelSource.ready(q[1], q[2]):
			await tree.process_frame
			if not is_instance_valid(studio):
				_pumping = false
				return
		var model := ModelSource.make(q[1], q[2])
		if model == null:
			_queue.pop_front()
			continue
		var pivot: Node3D = studio.get_node("Pivot")
		pivot.add_child(model)
		_frame(studio.get_node("Camera"), model, q[4])
		studio.size = Vector2i(int(q[3]), int(q[3]))
		studio.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_instance_valid(studio):
			_pumping = false
			return
		var img := await _read_back(studio, tree)   # (not get_image(): it waited on the GPU - a 20-80 ms frame after a load)
		if not is_instance_valid(studio):
			_pumping = false
			return
		model.queue_free()
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			var tex: ImageTexture = _icons.get(q[0])
			if tex:
				tex.set_image(img)
		_queue.pop_front()
		await tree.process_frame
	_pumping = false


## (A coroutine) Viewport `vp`'s picture read back from the GPU without waiting on it (the device's async read, a frame or
## two later) - get_image() where that isn't to be had (another renderer, another format).
static func _read_back(vp: SubViewport, tree: SceneTree) -> Image:
	var rd := RenderingServer.get_rendering_device()
	var rid := RenderingServer.texture_get_rd_texture(vp.get_texture().get_rid()) if rd else RID()
	if rd == null or not rid.is_valid():
		return vp.get_texture().get_image()
	var fmt := rd.texture_get_format(rid)
	if fmt == null or not fmt.format in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM, RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB]:
		return vp.get_texture().get_image()
	var got: Array = []
	if rd.texture_get_data_async(rid, 0, func(data: PackedByteArray): got.append(data)) != OK:
		return vp.get_texture().get_image()
	for i in 120:
		if not got.is_empty() or not is_instance_valid(vp):
			break
		await tree.process_frame
	if got.is_empty() or (got[0] as PackedByteArray).size() != int(fmt.width) * int(fmt.height) * 4:
		return vp.get_texture().get_image() if is_instance_valid(vp) else null
	return Image.create_from_data(int(fmt.width), int(fmt.height), false, Image.FORMAT_RGBA8, got[0])


# --- Where the models come from -------------------------------------------------------------------------------------

## The models, from the game's own code (ready: its build is in - started if it isn't; make: the node, a moment's work).
class ModelSource:
	static var _char_jobs := {}        # art id -> Jobs id (a character being made on a worker)

	## A ship class's design: [empire (EmpireHulls'), hull kind (CosmosHull's), its half length (m), variant] -
	## ShipDesigns.hull_of's, the one mapping of a design to its hull (for you and everyone).
	static func ship_spec(ship_id: String) -> Array:
		var h := ShipDesigns.hull_of(Shipyard.design_id(ship_id))
		return [h["emp"], h["kind"], h["reach"], h["variant"]]

	## Built as MinoanShip's hand-made hull (the Atrapos - hull_of's "minoan")?
	static func _yours(ship_id: String) -> bool:
		return bool(ShipDesigns.hull_of(Shipyard.design_id(ship_id)).get("minoan", false))

	static func ready(k: String, i: String) -> bool:
		if k == "ship":
			Cosmos.start_noise()   # (the hulls' materials draw their wear from it: made before them)
			if Cosmos.noise_ready() == null:
				return false
			if _yours(i):
				CosmosShip.start_hull(true)
				return CosmosShip.hull_ready()
			var s := ship_spec(i)
			return EmpireHulls.ready(s[0], s[1], s[2])
		if k == "character":
			if not Characters.has(i) or Characters.ready(i):
				return true
			if not _char_jobs.has(i):
				_char_jobs[i] = Jobs.add(func(): Characters.ensure(i), false, "character view")
			if Jobs.done(int(_char_jobs[i])):
				Jobs.wait(int(_char_jobs[i]))
				_char_jobs.erase(i)
				return true
			return false
		return true

	static func make(k: String, i: String) -> Node3D:
		if k == "ship":
			return _ship(i)
		if k == "character":
			return _character(i)
		return null

	static func _ship(i: String) -> Node3D:
		var root := Node3D.new()
		root.name = "Ship"
		var full: Mesh
		var glass: Mesh
		var mat: Material
		if _yours(i):
			var ms := MinoanShip.meshes()
			full = ms["full"]
			glass = ms["glass"]
			mat = EmpireKit.mat("hull")
		else:
			var s := ship_spec(i)
			var e := EmpireHulls._meshes(EmpireHulls._emp(s[0]), s[1] in EmpireHulls.BIG_KINDS, s[3], s[2])
			full = e["full"]
			glass = e["glass"]
			mat = EmpireKit.mat("hull", EmpireHulls._emp(s[0]))
		var body := MeshInstance3D.new()
		body.name = "Body"
		body.mesh = full
		body.material_override = mat
		root.add_child(body)
		if glass:
			var gl := MeshInstance3D.new()
			gl.name = "Glass"
			gl.mesh = glass
			gl.material_override = EmpireKit.canopy()
			root.add_child(gl)
		return root

	static func _character(i: String) -> Node3D:
		var ps: PackedScene = Characters.scene(i) if Characters.has(i) else null
		if ps == null:
			return null
		var model: Node3D = ps.instantiate()
		CosmosModels.apply(model, i)
		var body: MeshInstance3D = model.find_child("Body", true, false)
		for n in model.find_children("*", "MeshInstance3D", true, false):
			if n != body:
				(n as MeshInstance3D).visible = false   # (its layers: merged into the Body - CosmosModels)
		var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		if anim and anim.has_animation("idle"):
			anim.play("idle")
		return model
