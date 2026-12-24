extends Node
## The mesh editor's previews (its models; the shape library's shapes): each thing drawn
## as a TURNTABLE - FRAMES pictures of it turned round, in one strip - once, in the
## background, kept on disk (user://cache/mesh_thumbs/, by its key: a file's path and
## time, a shape's recipe) and in memory. One at a time: the thing read or made on a
## worker, then one frame of it drawn each tick into a small lit world - never more than
## a few milliseconds in a frame. A list shows frame 0; hovered, it turns (frames()).
## Since 2026-12-24 a list's picture is ONE picture, drawn and kept on its own (<its file>.i.png): the 23 others were
## most of the wait and nearly none was ever looked at - the turntable is drawn the first time the mouse is on its item
## (frames(): its maker known from ask / know), a picture a frame. A node given its number of pictures (meta "frames")
## makes that many at once, as asked. The next thing is built while this one's drawn.

signal made(key: String, tex: Texture2D)

const SIZE := 128
const FRAMES := 24
const DIR := "user://cache/mesh_thumbs/"
const CJ := preload("res://scripts/core/cache_janitor.gd")   # (the caches' janitor: what's read stamped, kept)
const VERSION := 2

var _mem := {}            # key -> Array of AtlasTexture (the turntable)
var _queue: Array = []    # [key, Callable -> Node3D or Mesh (on a worker), disk file, pictures]
var _queued := {}         # the keys in it (asking for a thousand looked through them all each time)
var _busy := ""           # the key being made
var _busy_disk := ""
var _task := -1
var _read: Array = []
var _vp: SubViewport
var _cam: Camera3D
var _model: Node3D
var _pivot: Node3D
var _strip: Image
var _frame := 0
var _wait := 0
## While it says false (the list they're for isn't shown), no new turntable is started (the queue kept).
var gate: Callable


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_vp = SubViewport.new()
	_vp.size = Vector2i(_sz(), _sz())
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 35, 0)
	key.light_energy = 1.6
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.7
	rim.light_color = Color(0.7, 0.8, 1.0)
	_vp.add_child(rim)
	_cam = Camera3D.new()
	_cam.fov = 35.0
	_vp.add_child(_cam)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)


## Its pictures' size and how many a turntable has: SIZE and FRAMES, or (set before it's added) metas
## "size" / "frames" - the tooltips' big pictures: one, much bigger.
func _sz() -> int:
	return int(get_meta("size", SIZE))


func _nf() -> int:
	return int(get_meta("frames", FRAMES))


var _saves: Array = []   # (previews being written to disk: waited for)


static func _done_task(t: int) -> bool:
	if WorkerThreadPool.is_task_completed(t):
		WorkerThreadPool.wait_for_task_completion(t)
		return true
	return false


func _exit_tree() -> void:
	for t in _saves:
		WorkerThreadPool.wait_for_task_completion(t)
	_saves.clear()
	if int(_ahead.get("task", -1)) >= 0:
		WorkerThreadPool.wait_for_task_completion(int(_ahead["task"]))
		_building -= 1
	for n in _ahead.get("out", []):
		if n is Node:
			n.free()
	_ahead = {}
	if _read_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_read_task)
		_read_task = -1


## Frame 0 of `key`'s turntable if it's made (else null - ask() for it). `file`: a model's file.
func get_thumb(key: String, file := "") -> Texture2D:
	if _mem.has(key):
		return _mem[key][0]
	if _icons.has(key):
		return _icons[key]
	if not _reading.has(key):
		var disk := _disk(key, file)
		var from := icon_file(disk) if _icon_first() and FileAccess.file_exists(icon_file(disk)) else (disk if FileAccess.file_exists(disk) else "")
		if from != "":
			CJ.touch(from)
			_reading[key] = from
			_read_queue.append([key, from, false])
	return null


## `key`'s turntable (its pictures), or [] - not in memory yet: one made before is read from disk in the background, one
## never made is drawn now, before what else waits (made() when it's in).
func frames(key: String, file := "") -> Array:
	if _mem.has(key):
		return _mem[key]
	if _reading.has(ALL + key) or _queued.has(ALL + key) or (_busy == key and _busy_n > 1):
		return []
	var disk := _disk(key, file)
	if FileAccess.file_exists(disk):
		CJ.touch(disk)
		_reading[ALL + key] = disk
		_read_queue.push_front([key, disk, true])
	elif _know.has(key) and DisplayServer.get_name() != "headless":
		_queued[ALL + key] = true
		_queue.push_front([key, _know[key], disk, _nf()])
	return []


const ALL := "all|"       # (a turntable's name beside its one picture's, in _queued and _reading)
var _icons := {}          # key -> its one picture
var _know := {}           # key -> how it's made (its turntable drawn when it's first looked at)
var last_image: Image     # the picture just made (whoever hears made() needn't fetch it back from the GPU)


## One picture first, the turntable when it's hovered? (Not a node told how many pictures.)
func _icon_first() -> bool:
	return not has_meta("frames")


static func icon_file(disk: String) -> String:
	return disk.trim_suffix(".png") + ".i.png"


## How `key` is made, for the turntable asked later (its picture came from elsewhere).
func know(key: String, maker: Callable) -> void:
	_know[key] = maker


var _reading := {}        # key -> its disk file (being read, or waiting to be)
var _read_queue: Array = []   # [key, file, the whole turntable?]
var _read_task := -1
var _read_out: Array = []   # [[key, Image]...] (the worker's)
var _read_done: Array = []  # read, waiting to become textures


## The disk reads: a few at a time on a worker; their textures made here as they come in.
func _pump_reads() -> void:
	if _read_task >= 0:
		if not WorkerThreadPool.is_task_completed(_read_task):
			return
		WorkerThreadPool.wait_for_task_completion(_read_task)
		_read_task = -1
		_read_done.append_array(_read_out)
		_read_out = []
	# (as many made into textures as fit in 3 ms: a batch at once was a 40 ms frame)
	var until := Time.get_ticks_usec() + 3000
	while not _read_done.is_empty():
		var e: Array = _read_done.pop_front()
		var key: String = e[0]
		_reading.erase((ALL + key) if e[2] else key)
		var img: Image = e[1]
		if img and e[2] and img.get_width() == _sz() * _nf():
			_mem[key] = _cut(ImageTexture.create_from_image(img))
			made.emit(key, _mem[key][0])
		elif img and not e[2]:
			_icons[key] = ImageTexture.create_from_image(img)
			made.emit(key, _icons[key])
		if Time.get_ticks_usec() > until:
			break
	if _read_queue.is_empty() or _read_task >= 0 or _read_done.size() > 32:
		return
	var batch: Array = _read_queue.slice(0, 16)
	_read_queue = _read_queue.slice(16)
	var one := _sz()
	_read_task = WorkerThreadPool.add_task(func():
		var out := []
		for b: Array in batch:
			var img := Image.load_from_file(ProjectSettings.globalize_path(b[1]))
			if img != null and not b[2] and img.get_width() > one:   # (a turntable of before: its first picture, kept on its own)
				img = img.get_region(Rect2i(0, 0, one, one))
				img.save_png(icon_file(b[1]))
			out.append([b[0], img, b[2]])
		_read_out = out, false, "mesh editor: previews from disk")


func _cut(strip: Texture2D) -> Array:
	var out := []
	for i in _nf():
		var a := AtlasTexture.new()
		a.atlas = strip
		a.region = Rect2(i * _sz(), 0, _sz(), _sz())
		out.append(a)
	return out


## A model file's turntable to be made, in turn (made() when it is).
func ask(path: String, file: String) -> void:
	var MeshIO: GDScript = load("res://scripts/editor/mesh/mesh_io.gd")
	_enqueue(path, func(): return MeshIO.read(file), _disk(path, file))


## Something made by `maker` (on a worker: a Node3D or a Mesh) - a shape - under `key`.
func ask_mesh(key: String, maker: Callable) -> void:
	_enqueue(key, maker, _disk(key, ""))


func _enqueue(key: String, maker: Callable, disk: String) -> void:
	_know[key] = maker
	if _mem.has(key) or _icons.has(key) or _reading.has(key) or key == _busy or key == str(_ahead.get("key", "")) or DisplayServer.get_name() == "headless":
		return   # (in memory, on its way from disk, or being drawn)
	if _queued.has(key):
		return
	_queued[key] = true
	_queue.append([key, maker, disk, 1 if _icon_first() else _nf()])


## Forget the queue (the list changed): only what's asked again is made.
func clear_queue() -> void:
	_queue.clear()
	_queued.clear()


func _disk(key: String, file: String) -> String:
	var t := FileAccess.get_modified_time(file) if file != "" and FileAccess.file_exists(file) else 0
	var sz := "" if _sz() == SIZE and _nf() == FRAMES else "%dx%d|" % [_sz(), _nf()]   # (a big one apart from the list's)
	if has_meta("fill"):
		sz += "fill%s|" % str(get_meta("fill"))   # (framed closer: apart from the others)
	return DIR + (sz + "%d|%s|%d" % [VERSION, key, t]).md5_text() + ".png"


var _busy_n := 1          # how many pictures of it
var _ahead := {}          # the next thing, built while this one's drawn: {key, disk, n, task, out}
static var _building := 0 # builds on workers now, of every list's (the generators take turns anyway: one worker, not one each)


func _process(_dt: float) -> void:
	_pump_reads()
	if _ahead.is_empty() and not _queue.is_empty() and _building < 1 and (not gate.is_valid() or gate.call()):
		# (its list not shown: none made - each new one's first picture compiles its look, a hitch)
		var q: Array = _queue.pop_front()
		_queued.erase(q[0])
		_queued.erase(ALL + str(q[0]))
		var out: Array = []
		var maker: Callable = q[1]
		_ahead = {"key": q[0], "disk": q[2], "n": int(q[3]) if q.size() > 3 else _nf(), "out": out}
		_building += 1
		_ahead["task"] = WorkerThreadPool.add_task(func(): out.append(maker.call()), false, "mesh editor: a preview")
	if not _ahead.is_empty() and int(_ahead["task"]) >= 0 and WorkerThreadPool.is_task_completed(int(_ahead["task"])):
		WorkerThreadPool.wait_for_task_completion(int(_ahead["task"]))
		_ahead["task"] = -1
		_building -= 1
	if _busy == "":
		if _ahead.is_empty():
			return
		_busy = str(_ahead["key"])
		_busy_disk = str(_ahead["disk"])
		_busy_n = int(_ahead["n"])
	if _model == null:
		if _ahead.is_empty() or str(_ahead["key"]) != _busy:
			_busy = ""
			return
		if int(_ahead["task"]) >= 0:
			return
		var got: Array = _ahead["out"]
		_ahead = {}
		_mount(got[0] if not got.is_empty() else null)
		return
	_draw_step()


## The thing built, put on the turntable (nothing: the next).
func _mount(n: Variant) -> void:
	if n is Mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = n
		n = mi
	if not n is Node3D:
		if n is Node:
			n.free()
		_busy = ""
		return
	_model = n
	_pivot.rotation = Vector3.ZERO
	_pivot.add_child(_model)
	_at = _model.position
	_t_model = Time.get_ticks_msec()
	_aim()
	_strip = Image.create_empty(_sz() * _busy_n, _sz(), false, Image.FORMAT_RGBA8)
	_frame = 0
	_got = 0
	_serial += 1
	_shoot()


## A picture's worth: the one drawn last frame fetched, the next drawn. The first is looked at before the others follow
## (a model that isn't there yet is waited for); the rest one a frame, fetched as they come.
func _draw_step() -> void:
	_wait -= 1
	if _wait > 0:
		return
	if _frame < _busy_n and _frame_at < _frame:
		_frame_at = _frame
		_fetch(_frame)
		if _frame > 0:
			_frame += 1
			if _frame < _busy_n:
				_shoot()
	if _frame == 0:
		if _first == null:
			return   # (still on its way from the GPU)
		var img := _first
		_first = null
		if (img.is_empty() or img.is_invisible()) and Time.get_ticks_msec() - _t_model < SETTLE_MS:
			_model.position = _at   # (nothing drawn yet: a model that finishes itself a moment later - its mesh from a
			_aim()                  # worker, its shader compiling - waited for, framed again)
			_shoot()
			return
		_put(0, img)
		_frame = 1
		if _busy_n > 1:
			_shoot()
			return
	if _got < _busy_n:
		return
	_finish()


func _put(i: int, img: Image) -> void:
	if img and not img.is_empty() and _strip != null:
		img.convert(Image.FORMAT_RGBA8)
		_strip.blit_rect(img, Rect2i(0, 0, _sz(), _sz()), Vector2i(i * _sz(), 0))
	_got += 1


func _finish() -> void:
	var key := _busy
	_model.queue_free()
	_model = null
	_busy = ""
	var strip := _strip
	_strip = null
	_saves = _saves.filter(func(t): return not _done_task(t))
	var to := _busy_disk
	var one := _sz()
	if _icon_first():
		last_image = strip if _busy_n == 1 else strip.get_region(Rect2i(0, 0, one, one))
		if to != "":
			var small := last_image
			var whole := _busy_n > 1
			_saves.append(WorkerThreadPool.add_task(func():   # (a PNG's encoding: ms - never in the frame)
				if whole:
					strip.save_png(to)
				small.save_png(icon_file(to)), false, "mesh editor: a preview saved"))
	else:
		last_image = strip
		if to != "":
			_saves.append(WorkerThreadPool.add_task(func(): strip.save_png(to), false, "mesh editor: a preview saved"))
	if _busy_n == 1 and _icon_first():
		_icons[key] = ImageTexture.create_from_image(last_image)
		made.emit(key, _icons[key])
		return
	_mem[key] = _cut(ImageTexture.create_from_image(strip))
	made.emit(key, _mem[key][0])


var _first: Image = null    # the first picture, back from the GPU
var _frame_at := -1         # the last picture fetched
var _got := 0               # how many are back
var _serial := 0            # which thing's (a picture come late isn't the next one's)

var _at := Vector3.ZERO      # the model's own place (framed from there each time)
var _t_model := 0           # when it was put on the turntable
const SETTLE_MS := 4000     # how long a model drawing nothing yet is waited for before it's pictured as it is


## Picture `i` (drawn last frame) fetched from the GPU without waiting for it (it hands it over a frame or two later - a
## plain read stalled the editor's frame each time) - the plain way where that can't be done.
func _fetch(i: int) -> void:
	var serial := _serial
	var take := func(img: Image):
		if serial != _serial or _model == null:
			return
		if i == 0:
			_first = img
		else:
			_put(i, img)
	var rd := RenderingServer.get_rendering_device()
	var rid := RenderingServer.texture_get_rd_texture(_vp.get_texture().get_rid()) if rd != null else RID()
	var fmt := rd.texture_get_format(rid) if rid.is_valid() else null
	if fmt != null and fmt.format in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM, RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB]:
		var w := fmt.width
		var h := fmt.height
		if rd.texture_get_data_async(rid, 0, func(data: PackedByteArray):
				take.call(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data) if data.size() == w * h * 4 else Image.create_empty(w, h, false, Image.FORMAT_RGBA8))) == OK:
			return
	take.call(_vp.get_texture().get_image())


## The next frame: the thing turned on, drawn once.
func _shoot() -> void:
	_pivot.rotation.y = TAU * float(_frame) / _busy_n + (0.6 if _nf() == 1 else 0.0)   # (one picture: turned a little, three-quarters on)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_frame_at = _frame - 1
	_wait = 2 if _frame == 0 else 1


## `vi`'s box in its own space - a MultiMesh's from its mesh and its instances (its own box is empty until the
## renderer has seen it: a plant drawn as the planet draws it).
static func _box_of(vi: GeometryInstance3D) -> AABB:
	var mmi := vi as MultiMeshInstance3D
	if mmi == null or mmi.multimesh == null or mmi.multimesh.mesh == null or vi.get_aabb().size != Vector3.ZERO:
		return vi.get_aabb()
	var mm := mmi.multimesh
	var mb := mm.mesh.get_aabb()
	var out := AABB()
	for i in mini(mm.instance_count, 256):
		var ib := mm.get_instance_transform(i) * mb
		out = ib if i == 0 else out.merge(ib)
	return out


## The camera framing the thing (centred on the turntable's axis): from the front,
## a little above, far enough for it to stay in view all the way round.
func _aim() -> void:
	var box := AABB()
	var first := true
	for v in _model.find_children("*", "GeometryInstance3D", true, false) + ([_model] if _model is GeometryInstance3D else []):
		var vi := v as GeometryInstance3D   # (what's drawn: not a light's reach - a town's lamps framed, not their glow)
		var own := _box_of(vi)
		if vi.layers == 0 or not vi.visible or own.size == Vector3.ZERO:
			continue   # (not drawn, or nothing yet)
		var b: AABB = vi.global_transform * own if vi.is_inside_tree() else own
		box = b if first else box.merge(b)
		first = false
	if first:
		box = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	var c := box.get_center()
	_model.position -= Vector3(c.x, 0, c.z)   # (turning about its own middle)
	var r := maxf(Vector2(box.size.x, box.size.z).length() * 0.5, box.size.y * 0.5)
	r = maxf(Vector3(r, box.size.y * 0.5, r).length() * 0.8, 0.05)
	var dir := Vector3(0.0, 0.32, 1.0).normalized()
	var dist := r / sin(deg_to_rad(_cam.fov * 0.5)) * 1.02 / float(get_meta("fill", 1.0))   # (meta "fill": framed closer - Morpheas's generated assets)
	var look := Vector3(0, c.y, 0)
	_cam.look_at_from_position(look + dir * dist, look, Vector3.UP)
	_cam.near = maxf(dist * 0.01, 0.001)
	_cam.far = dist * 4.0
