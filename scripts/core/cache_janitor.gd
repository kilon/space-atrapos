extends RefCounted
## The caches' janitor (no class name - loaded by path): the game's own files under user://cache/ kept from growing
## for no reason. Every cache there names its files by a hash of what they were made from, so a model or a maker
## changed leaves the old file behind for good - and the disk keeps no last-read time we could trust (noatime mounts,
## Windows' NTFS): so each cache stamps what it reads (touch - in memory, written now and then to USED), and once a
## day, at the title, on a worker (sweep): a file not made or read for KEEP_DAYS goes; then each cache's folder is held
## under its CAPS size, the longest unused going first (never one used in the last RECENT s - this session's); empty
## folders go; the stamps of files gone are dropped. Nothing of the bake (res://) or of the saves is touched. What it
## did: JANITOR_LOG (the last run: when, files, bytes freed, each folder's size after).
##   const CJ := preload("res://scripts/core/cache_janitor.gd")
##   CJ.touch(path)       # a cache's file read (any thread)
##   CJ.start()           # the title: the sweep on a worker, once a day

const ROOT := "user://cache/"
const USED := "user://cache/used.json"
const JANITOR_LOG := "user://cache/janitor.json"
const KEEP_DAYS := 14
const EVERY_S := 20 * 3600          # s between sweeps (about once a day)
const RECENT := 2 * 86400            # s: a file used this recently never goes for the size cap
const FLUSH_S := 120                 # s between the stamps written out
const MB := 1048576
## Each cache folder's size cap (bytes); the others DEFAULT_CAP.
const CAPS := {"lod": 700 * MB, "ecurves": 500 * MB, "mesh_thumbs": 300 * MB, "towns": 200 * MB, "characters": 300 * MB,
	"icons": 50 * MB}
const DEFAULT_CAP := 100 * MB

static var _used := {}               # path under ROOT -> unix time last read (this session, not yet written)
static var _lock := Mutex.new()
static var _flushed := 0
static var _task := -1


## `path` (user://cache/...) read just now: stamped (kept from the sweep). Cheap - any thread.
static func touch(path: String) -> void:
	if not path.begins_with(ROOT):
		return
	var now := int(Time.get_unix_time_from_system())
	_lock.lock()
	_used[path.substr(ROOT.length())] = now
	var due := now - _flushed > FLUSH_S
	if due:
		_flushed = now
	_lock.unlock()
	if due:
		flush()


## The stamps so far merged into USED (read, merged, written whole - a small file).
static func flush() -> void:
	_lock.lock()
	var fresh := _used.duplicate()
	_used.clear()
	_lock.unlock()
	if fresh.is_empty():
		return
	var all := _read_used()
	all.merge(fresh, true)
	_write_used(all)


static func _read_used() -> Dictionary:
	if not FileAccess.file_exists(USED):
		return {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(USED))
	return v if v is Dictionary else {}


static func _write_used(all: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var f := FileAccess.open(USED + ".part", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(all))
	f.close()
	DirAccess.rename_absolute(USED + ".part", USED)


## The title: the sweep on a worker (Jobs - waited for at quit), when the last was more than EVERY_S ago.
static func start() -> void:
	if _task != -1 and not Jobs.done(_task):
		return
	var last := 0
	if FileAccess.file_exists(JANITOR_LOG):
		var v = JSON.parse_string(FileAccess.get_file_as_string(JANITOR_LOG))
		if v is Dictionary:
			last = int(v.get("at", 0))
	if int(Time.get_unix_time_from_system()) - last < EVERY_S:
		return
	_task = Jobs.add(func(): sweep(), false, "cleaning the caches")


## One sweep (on a worker; a test calls it straight, `only` its own folders). Its report (also written to JANITOR_LOG).
static func sweep(now := -1, keep_days := KEEP_DAYS, caps := CAPS, only: Array = []) -> Dictionary:
	if now < 0:
		now = int(Time.get_unix_time_from_system())
	flush()
	var used := _read_used()
	var report := {"at": now, "removed": 0, "freed": 0, "folders": {}}
	var root_abs := ProjectSettings.globalize_path(ROOT)
	if not DirAccess.dir_exists_absolute(root_abs):
		return report
	var keep_used := {}
	for top in DirAccess.get_directories_at(root_abs):
		if not only.is_empty() and not only.has(top):
			continue   # (a test: its own folders only)
		var files: Array = []   # [rel, abs, size, last]
		_walk(root_abs.path_join(top), top, files, used)
		var total := 0
		var left: Array = []
		for f in files:
			if now - int(f[3]) > keep_days * 86400:
				if DirAccess.remove_absolute(f[1]) == OK:
					report["removed"] += 1
					report["freed"] += int(f[2])
					continue
			left.append(f)
			total += int(f[2])
		var cap: int = int(caps.get(top, DEFAULT_CAP))
		if total > cap:
			left.sort_custom(func(a, b): return int(a[3]) < int(b[3]))   # (the longest unused first)
			var keep: Array = []
			for f in left:
				if total > cap and now - int(f[3]) > RECENT and DirAccess.remove_absolute(f[1]) == OK:
					total -= int(f[2])
					report["removed"] += 1
					report["freed"] += int(f[2])
				else:
					keep.append(f)
			left = keep
		for f in left:
			if used.has(f[0]):
				keep_used[f[0]] = used[f[0]]
		_drop_empty(root_abs.path_join(top), true)
		report["folders"][top] = total
	_write_used(keep_used)
	if only.is_empty():   # (a live restart's copy of your game left behind - loaded back, it deletes itself; one a day old was never)
		var lr := "user://saves/live_restart.json"
		if FileAccess.file_exists(lr) and now - int(FileAccess.get_modified_time(lr)) > 86400:
			var sz := FileAccess.get_size(lr)
			if DirAccess.remove_absolute(lr) == OK:
				report["removed"] += 1
				report["freed"] += sz
	var f := FileAccess.open(JANITOR_LOG, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report))
		f.close()
	return report


## Every file under `abs` (its path under ROOT `rel`): [rel, abs, size, last made or read].
static func _walk(abs: String, rel: String, out: Array, used: Dictionary) -> void:
	for fn in DirAccess.get_files_at(abs):
		var a := abs.path_join(fn)
		var r := rel.path_join(fn)
		var t := maxi(int(FileAccess.get_modified_time(a)), int(used.get(r, 0)))
		out.append([r, a, FileAccess.get_size(a), t])
	for dn in DirAccess.get_directories_at(abs):
		_walk(abs.path_join(dn), rel.path_join(dn), out, used)


static func _drop_empty(abs: String, top: bool) -> void:
	for dn in DirAccess.get_directories_at(abs):
		_drop_empty(abs.path_join(dn), false)
	if not top and DirAccess.get_files_at(abs).is_empty() and DirAccess.get_directories_at(abs).is_empty():
		DirAccess.remove_absolute(abs)
