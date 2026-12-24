extends Node
## The asset browser's pictures, made in the background from the browser's first opening (the user's call,
## 2026-12-10: not at the game's start - too slow there): every generated asset's turntable (MorpheasThumbs.make, the
## browser's own key and size - MorpheasModel.gen_key: its generator, empire, type and its code file's time) made where
## it's missing or stale and kept on disk (user://cache/mesh_thumbs/ - MeshThumbs), then each one's first picture held
## in memory, small (ICON px). The browser shows each the moment it's in (`pictured`), the folder it shows first
## (want()), and a slim bar while they're being made; later openings only read the disk. Also: the asset index and
## Talos's icons, warmed as it starts.
## Bounded: MAKERS turntables at once (the builds take turns - one worker building), one worker reading, pictures
## drawn only while no game is played (Talos pauses it), each built model freed after its picture, the turntable not
## kept in memory. Never headless, in tests or in tools (allowed()). It carries on with the browser closed.
## One node at /root/AssetPreviews (ensure(): made when missing - no class name, loaded by path).
##   var w: Node = load("res://scripts/editor/morpheas/morpheas_preview_warm.gd").ensure(get_tree())
##   w.icon(MorpheasModel.gen_key(entry))   # its picture (null: not in yet)

signal pictured(key: String, tex: Texture2D)   # a picture in (made or read)

const NAME := "AssetPreviews"
const LOG := "user://cache/previews.log"
const MeshThumbs := preload("res://scripts/editor/mesh/mesh_thumbs.gd")
const NONE := ".none3"     # the "nothing to picture" marker's ending - raised when markers were written by a build that failed (2: primitive meshes; 3: ECurve-model looks, 2026-12-11)
const MAKERS := 3          # pictures drawn at once (each some frames on its way back from the GPU); the builds take turns
                           # (MeshThumbs._building): one worker, the machine left free
const ICON := 96           # the pictures kept in memory (the browser's icons are 88 px)
const READ_BATCH := 48     # cached pictures read on a worker at a time
const TEX_US := 3000       # what's spent a frame making those textures
const PACK := "user://cache/previews.pack"   # every picture as it's kept in memory, in one file (key -> its pixels): 1,400
                           # files read one by one took 6-17 s, this a tenth of one
const ICONS_A_FRAME := 12  # Talos's icons painted / read a frame

var adapters: Array = []   # (the generators: MorpheasAdapters.all - and MorpheasModel.entries reads them here)
var entries: Array = []    # the browser's entries
var _model: MorpheasModel
var _icons := {}           # key -> Texture2D (ICON px)
var _total := 0
var _made := 0             # made this run
var _none := {}            # keys with nothing to picture (a texture, an effect) - their marker on disk
var _to_make: Array = []   # [key, entry, adapter] not on disk
var _making := {}          # key -> true (asked of a maker)
var _to_read: Array = []   # [key, disk file]
var _read_task := -1
var _read_out: Array = []  # [[key, Image]...] (the worker's)
var _read_ready: Array = []
var _batch_keys := {}      # the keys being read now
var _early: Array = []     # keys the browser asked for before the disk was checked
var _makers: Array = []
var _icon_names: Array = []
var _lock := Mutex.new()
var _nothing: Array = []   # keys whose build gave nothing (the workers')
var _t0 := 0
var times := {}            # "index", "checked", "read", "made": ms since it started (the report's)
var _stage := "index"     # index, check, read, make, done


## The node (made and started when missing) - null where it must never run: headless (tests, tools, a server), a
## `-s` script's run (tools, tours), a test run. (Started in every test process that reached the title, it built
## generators for the rest of each one's life - a dozen at a time: the machine slowed to a crawl, 2026-12-10.)
static func ensure(tree: SceneTree) -> Node:
	if not allowed(tree):
		return null
	var n := tree.root.get_node_or_null(NAME)
	if n == null:   # (one being added - deferred - is the one: a browser's first refresh asks for hundreds of pictures
		var p: Variant = tree.root.get_meta(NAME) if tree.root.has_meta(NAME) else null   # in a frame, and a node each was thousands indexing, 13 GB)
		if is_instance_valid(p) and p is Node and not (p as Node).is_queued_for_deletion():
			return p
		n = load("res://scripts/editor/morpheas/morpheas_preview_warm.gd").new()
		n.name = NAME
		tree.root.add_child.call_deferred(n)
	tree.root.set_meta(NAME, n)   # (where MorpheasThumbs finds it)
	return n


## Only in a windowed game started as the game (its own main loop - not a `-s` script's), not in a test run.
static func allowed(tree: SceneTree) -> bool:
	if DisplayServer.get_name() == "headless" or tree == null or tree.get_script() != null:
		return false
	var args := OS.get_cmdline_args()
	return not ("-s" in args or "--script" in args or "--test" in args)


func _ready() -> void:
	if name != NAME:   # (a second one - renamed by the tree: only one works)
		queue_free()
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS   # (a paused game under Talos: still made)
	_t0 = Time.get_ticks_msec()
	_note("begin")
	_stage = "index"
	_icon_names = EditorIcons.NAMES.duplicate()


## Asset `key`'s picture (ICON px) - null: not in yet (or nothing to picture).
func icon(key: String) -> Texture2D:
	return _icons.get(key)


## (The browser) Asset `key`'s picture still to come from this work: true - it's put first (made or read next) and
## `pictured` says when it's in; false - not this work's (the browser makes it itself).
func want(key: String) -> bool:
	if _stage == "index" or _stage == "check":
		_early.append(key)   # (the disk not checked yet: put first once it is)
		return true
	for i in _to_read.size():
		if str(_to_read[i][0]) == key:
			_to_read.push_front(_to_read.pop_at(i))
			return true
	for i in _to_make.size():
		if str(_to_make[i][0]) == key:
			_to_make.push_front(_to_make.pop_at(i))
			return true
	if _making.has(key) or _batch_keys.has(key):
		return true
	for r: Array in _read_ready:
		if str(r[0]) == key:
			return true
	return false


## Whether it's still at work - and [done, total, what] for the browser's bar.
func busy() -> bool:
	return _stage != "done"


func progress() -> Array:
	match _stage:
		"index", "check":
			return [0, 0, "Indexing the assets"]
		"read":
			return [_icons.size() + _none.size(), _total, "Reading previews"]
		"make":
			return [_icons.size() + _none.size(), _total, "Making previews"]
	return [_total, _total, ""]


## May pictures be drawn now: not while a game is played (its frame rate) - Talos, the title, a pause are fine.
func _may_draw() -> bool:
	var t := get_tree()
	var cs := t.current_scene
	return t.paused or cs == null or not str(cs.scene_file_path).ends_with("cosmos.tscn")


func _process(_dt: float) -> void:
	_paint_icons()
	match _stage:
		"index":
			_index()
		"check":
			pass   # (the worker's checking the disk)
		"read":
			_pump_reads()
			if _to_read.is_empty() and _read_task < 0 and _read_ready.is_empty():
				times["read"] = Time.get_ticks_msec() - _t0
				_note("read: %d pictures" % _icons.size())
				_stage = "make" if not _to_make.is_empty() else "done"
				_write_pack()
				if _stage == "done":
					times["made"] = times["read"]
		"make":
			_pump_reads()
			_pump_makes()


## Talos's icons, a few a frame (each painted once ever, then read from its own cache - EditorIcons).
func _paint_icons() -> void:
	for i in ICONS_A_FRAME:
		if _icon_names.is_empty():
			return
		EditorIcons.get_icon(str(_icon_names.pop_back()))


## The index (the generators, the browser's entries; a few ms), then the disk checked on a worker.
func _index() -> void:
	adapters = MorpheasAdapters.all(EditTarget.read_path(CustomAssets.REGISTRY))
	_model = MorpheasModel.new()
	_model.m = self
	entries = _model.entries()
	times["index"] = Time.get_ticks_msec() - _t0
	var probe: Node = _maker_node()   # (its disk files: the browser's own - the same size and framing)
	var jobs: Array = []
	for e: Dictionary in entries:
		var a := MorpheasAdapters.find(adapters, str(e["id"]))
		if a.is_empty():
			continue
		var key := MorpheasModel.gen_key(e)
		jobs.append([key, e, a, probe._disk(key, "")])
	probe.free()
	_total = jobs.size()
	_stage = "check"
	WorkerThreadPool.add_task(func():
		var read: Array = []
		var make: Array = []
		var none: Array = []
		var pack := _read_pack()
		var ready: Array = []
		for j: Array in jobs:
			var icon_at := MeshThumbs.icon_file(str(j[3]))
			if pack.has(j[0]):
				ready.append([j[0], Image.create_from_data(ICON, ICON, false, Image.FORMAT_RGBA8, pack[j[0]])])
			elif FileAccess.file_exists(icon_at):
				read.append([j[0], icon_at])
			elif FileAccess.file_exists(str(j[3])):
				read.append([j[0], j[3]])
			elif FileAccess.file_exists(str(j[3]) + NONE):
				none.append(j[0])
			else:
				make.append([j[0], j[1], j[2]])
		_checked.call_deferred(read, make, none, ready), false, "asset previews: the disk checked")


## (Worker) The pictures of the last time, all in one file.
static func _read_pack() -> Dictionary:
	var f := FileAccess.open_compressed(PACK, FileAccess.READ, FileAccess.COMPRESSION_ZSTD) if FileAccess.file_exists(PACK) else null
	var d: Variant = f.get_var() if f != null else null
	var out := {}
	if d is Dictionary and int((d as Dictionary).get("icon", 0)) == ICON:
		for k in d["all"]:
			if d["all"][k] is PackedByteArray and (d["all"][k] as PackedByteArray).size() == ICON * ICON * 4:
				out[k] = d["all"][k]
	return out


## The pictures not in that file yet, put in it (a worker); those of assets changed or gone let go.
func _write_pack() -> void:
	if _fresh.is_empty():
		return
	var more := _fresh
	_fresh = {}
	var keep := {}
	for e: Dictionary in entries:
		keep[MorpheasModel.gen_key(e)] = true
	WorkerThreadPool.add_task(func():
		var all := _read_pack()
		for k in all.keys():
			if not keep.has(k):
				all.erase(k)
		for k in more:
			var img: Image = more[k]
			img.convert(Image.FORMAT_RGBA8)
			all[k] = img.get_data()
		var tmp := PACK + ".tmp"
		var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		if f == null:
			return
		f.store_var({"icon": ICON, "all": all})
		f.close()
		DirAccess.rename_absolute(tmp, PACK), false, "asset previews: kept")


var _fresh := {}           # key -> its small Image, not in the pack yet


func _checked(read: Array, make: Array, none: Array, ready: Array = []) -> void:
	_to_read = read
	_read_ready = ready
	_to_make = make
	for k in none:
		_none[k] = true
	_stage = "read"   # (before the wants below: at "check" each would be noted early again - a loop without end, 2026-12-10)
	var early := _early
	_early = []
	early.reverse()   # (each want puts its key first: the first asked ends up first)
	for k in early:   # (asked for meanwhile - the open folder's: first)
		want(str(k))
	times["checked"] = Time.get_ticks_msec() - _t0
	_note("checked: %d on disk, %d to make, %d with nothing to picture, %d asked for meanwhile" % [read.size(), make.size(), none.size(), early.size()])


## The cached pictures read on a worker (each strip's first picture, made small), their textures made a few a frame.
func _pump_reads() -> void:
	var until := Time.get_ticks_usec() + TEX_US
	while not _read_ready.is_empty() and Time.get_ticks_usec() < until:
		var r: Array = _read_ready.pop_back()
		_icons[r[0]] = ImageTexture.create_from_image(r[1])
		pictured.emit(r[0], _icons[r[0]])
	if _read_task >= 0:
		if not WorkerThreadPool.is_task_completed(_read_task):
			return
		WorkerThreadPool.wait_for_task_completion(_read_task)
		_read_task = -1
		for r in _read_out:
			if r != null:
				_read_ready.append(r)
				_fresh[r[0]] = r[1]
		_batch_keys = {}
	if _to_read.is_empty():
		return
	var batch: Array = _to_read.slice(0, READ_BATCH)
	_to_read = _to_read.slice(READ_BATCH)
	_batch_keys = {}
	for b: Array in batch:
		_batch_keys[b[0]] = true
	_read_out = []
	_read_out.resize(batch.size())
	var out := _read_out
	_read_task = WorkerThreadPool.add_task(func():   # (one worker, one picture after another: not every core)
		for i in batch.size():
			var img := Image.load_from_file(str(batch[i][1]))
			if img != null and not img.is_empty():
				out[i] = [batch[i][0], _small(img)], false, "asset previews: read")


## A turntable strip's first picture, ICON px.
static func _small(strip: Image) -> Image:
	var h := strip.get_height()
	var one := strip.get_region(Rect2i(0, 0, h, h))
	one.resize(ICON, ICON, Image.INTERPOLATE_LANCZOS)
	return one


## A turntable maker as the browser's (MorpheasThumbs.attach: 160 px, framed close).
func _maker_node() -> Node:
	var th: Node = MeshThumbs.new()
	th.set_meta("size", 160)
	th.set_meta("fill", 1.45)
	return th   # (one picture each: MeshThumbs draws the turntable when it's hovered)


## The missing ones handed to the makers, a few at a time each (drawn only when _may_draw).
func _pump_makes() -> void:
	if _makers.is_empty():
		for i in MAKERS:
			var th := _maker_node()
			th.name = "Maker%d" % i
			th.gate = _may_draw
			add_child(th)
			th.made.connect(_on_made.bind(th))
			_makers.append(th)
	_lock.lock()
	var nothing := _nothing
	_nothing = []
	_lock.unlock()
	for k in nothing:
		_making.erase(k)
		_none[k] = true
		var probe: Node = _makers[0]
		var f := FileAccess.open(probe._disk(str(k), "") + NONE, FileAccess.WRITE)   # (nothing to picture: not built again)
		if f:
			f.close()
	for th: Node in _makers:
		var queued: int = (th.get("_queue") as Array).size() + (1 if str(th.get("_busy")) != "" else 0) + (0 if (th.get("_ahead") as Dictionary).is_empty() else 1)
		while queued < 2 and not _to_make.is_empty():
			var j: Array = _to_make.pop_front()
			var key := str(j[0])
			var e: Dictionary = j[1]
			var a: Dictionary = j[2]
			_making[key] = true
			_note("start %s %s %s" % [e["id"], e.get("emp"), e["set"]])
			var emp: Variant = e.get("emp")
			var st: Dictionary = e["set"]
			th.ask_mesh(key, func():
				var n: Variant = MorpheasThumbs.make(a, emp, st)
				if n == null:
					_lock.lock()
					_nothing.append(key)
					_lock.unlock()
				return n)
			queued += 1
	if _to_make.is_empty() and _making.is_empty() and _read_ready.is_empty():
		times["made"] = Time.get_ticks_msec() - _t0
		_note("done: %d made, %d in all" % [_made, _icons.size()])
		_stage = "done"
		_write_pack()
		for th: Node in _makers:
			th.queue_free()   # (their viewports: not kept)
		_makers = []


func _on_made(key: String, tex: Texture2D, th: Node) -> void:
	_making.erase(key)
	_note("made %s" % key.get_slice("|", 1))
	_made += 1
	var mem: Dictionary = th.get("_mem")
	mem.erase(key)
	(th.get("_icons") as Dictionary).erase(key)   # (kept here, small)
	(th.get("_know") as Dictionary).erase(key)
	var img: Image = (th.get("last_image") as Image).duplicate() if tex and th.get("last_image") != null else null
	if img != null and not img.is_empty():
		img.resize(ICON, ICON, Image.INTERPOLATE_LANCZOS)
		_icons[key] = ImageTexture.create_from_image(img)
		_fresh[key] = img
		pictured.emit(key, _icons[key])
	else:
		_none[key] = true


## A line in user://cache/previews.log (what it started and finished, when: a hang names its asset).
func _note(t: String) -> void:
	var f := FileAccess.open(LOG, FileAccess.READ_WRITE if FileAccess.file_exists(LOG) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line("%d %s" % [Time.get_ticks_msec() - _t0, t])


