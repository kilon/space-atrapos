extends RefCounted
## Where ECurve meshes are kept (design.md §2.5), by key (ec_mesher.key / layer_key - md5s of what the mesh depends
## on): memory first (an LRU of key -> ArrayMesh, shared - every NPC ship of one design and seed draws the same
## mesh), then the bake (res://art/ecurves/<key>.res - tools/bake_ecurves.gd, the catalogue at its default seeds; made
## at export, git-ignored), then the user cache (user://cache/ecurves/<k0k1>/<key>.res, written on the worker that
## built it), else built - by `fn`, on the calling thread (a worker: ec_build runs it so).
## pause() / resume(): LiveLink quiets the builds before hot-reloading ec_*.gd (a script swapped under a worker crashed
## the game once): new builds wait, pause() returns once the running ones are done.
## Static, thread-safe; no class_name: `const Cache := preload("res://scripts/world/ecurve/ec_cache.gd")`.
##   get_or_build(key, fn: Callable -> Resource) -> Resource     peek(key) -> Resource or null
##   put(key, res, disk := true)     pause(wait_ms) -> bool     resume()     clear(memory_only := true)

const BAKED := "res://art/ecurves/"
const USER := "user://cache/ecurves/"
const CJ := preload("res://scripts/core/cache_janitor.gd")   # (the caches' janitor: what's read stamped, kept)
const MEM_N := 192   # (meshes held in memory, least recently used dropped first)

static var _mem := {}          # key -> Resource (insertion order = use order: a hit is moved to the end)
static var _lock := Mutex.new()
static var _building := {}     # key -> true: being built (another asker waits for it)
static var _busy := 0          # builds running
static var _paused := false
static var hits := {"memory": 0, "baked": 0, "user": 0, "built": 0}


static func path_baked(key: String) -> String:
	return BAKED + key + ".res"


static func path_user(key: String) -> String:
	return USER + key.substr(0, 2) + "/" + key + ".res"


## What's kept under `key` (memory, the bake, the user cache) or null - nothing built.
static func peek(key: String) -> Resource:
	_lock.lock()
	var m: Resource = _mem.get(key)
	if m != null:
		_mem.erase(key)
		_mem[key] = m
		hits["memory"] += 1
	_lock.unlock()
	if m != null:
		return m
	for at in [path_baked(key), path_user(key)]:
		if not FileAccess.file_exists(at) and not ResourceLoader.exists(at):
			continue
		var r := ResourceLoader.load(at, "", ResourceLoader.CACHE_MODE_IGNORE)
		if r != null:
			CJ.touch(at)
			_remember(key, r)
			_lock.lock()
			hits["baked" if at.begins_with(BAKED) else "user"] += 1
			_lock.unlock()
			return r
	return null


## The mesh under `key`, built by `fn` (and kept: memory and the user cache) when it's nowhere yet. Another thread
## building the same key is waited for (on a worker; the main thread builds its own). While paused, a worker waits for
## resume() first.
static func get_or_build(key: String, fn: Callable) -> Resource:
	var r := peek(key)
	if r != null:
		return r
	var main := OS.get_thread_caller_id() == OS.get_main_thread_id()
	while true:
		_lock.lock()
		var can := not _paused and not _building.has(key)
		if can or main:
			_building[key] = true
			_busy += 1
			_lock.unlock()
			break
		_lock.unlock()
		OS.delay_msec(2)
		r = peek(key)   # (the other builder done)
		if r != null:
			return r
	var made: Resource = null
	made = fn.call()
	if made != null:
		put(key, made)
	_lock.lock()
	_building.erase(key)
	_busy -= 1
	hits["built"] += 1
	_lock.unlock()
	return made


## `res` kept under `key`: in memory, and (disk) in the user cache.
## Off the main thread the file is written by the main thread, a couple a frame (_save_some): saving a mesh reads it
## back from the renderer, and a worker asking the renderer waits for the main thread - which, waiting on that worker
## (a node leaving the tree, its task still running), never came: the game froze.
static func put(key: String, res: Resource, disk := true) -> void:
	_remember(key, res)
	if not disk:
		return
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		_save(key, res)
		return
	_lock.lock()
	_to_save.append([key, res])
	_lock.unlock()
	_hook_saves.call_deferred()


static var _to_save: Array = []   # [key, res] for the main thread to write


static func _save(key: String, res: Resource) -> void:
	var at := path_user(key)
	DirAccess.make_dir_recursive_absolute(at.get_base_dir())
	var tmp := at.get_basename() + ".%d.tmp.res" % OS.get_thread_caller_id()
	if ResourceSaver.save(res, tmp, ResourceSaver.FLAG_COMPRESS) == OK:
		DirAccess.rename_absolute(tmp, at)   # (whole or not at all: a reader never meets half a file)


static func _hook_saves() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and not tree.process_frame.is_connected(_save_some):
		tree.process_frame.connect(_save_some)


## (Each frame, the main thread) The files waiting written - within ~3 ms.
static func _save_some() -> void:
	var until := Time.get_ticks_usec() + 3000
	while Time.get_ticks_usec() < until:
		_lock.lock()
		var one: Array = _to_save.pop_front() if not _to_save.is_empty() else []
		_lock.unlock()
		if one.is_empty():
			var tree := Engine.get_main_loop() as SceneTree
			if tree and tree.process_frame.is_connected(_save_some):
				tree.process_frame.disconnect(_save_some)
			return
		_save(one[0], one[1])


static func _remember(key: String, res: Resource) -> void:
	_lock.lock()
	_mem.erase(key)
	_mem[key] = res
	while _mem.size() > MEM_N:
		_mem.erase(_mem.keys()[0])
	_lock.unlock()


## New builds wait; returns true once no build is running (false: still busy after `wait_ms`). Call on the main thread
## before hot-reloading ec_*.gd, then resume().
static func pause(wait_ms := 3000) -> bool:
	_lock.lock()
	_paused = true
	_lock.unlock()
	var t0 := Time.get_ticks_msec()
	while true:
		_lock.lock()
		var b := _busy
		_lock.unlock()
		if b == 0:
			return true
		if Time.get_ticks_msec() - t0 > wait_ms:
			return false
		OS.delay_msec(2)
	return false


static func resume() -> void:
	_lock.lock()
	_paused = false
	_lock.unlock()


static func is_paused() -> bool:
	return _paused


## Builds running now.
static func busy() -> int:
	return _busy


## Memory dropped (and, memory_only false, the user cache's files - never the bake).
static func clear(memory_only := true) -> void:
	_lock.lock()
	_mem.clear()
	for k in hits:
		hits[k] = 0
	_lock.unlock()
	if memory_only:
		return
	var d := DirAccess.open(USER)
	if d == null:
		return
	for sub in d.get_directories():
		var sd := DirAccess.open(USER + sub)
		if sd == null:
			continue
		for f in sd.get_files():
			sd.remove(f)
		d.remove(sub)
