extends TestCase
## The caches' janitor (scripts/core/cache_janitor.gd): a cached file not made or read for two weeks goes, one read
## (stamped) stays; a folder over its cap loses the longest unused first, never one used lately; empty folders go;
## the restart copy of a save is gone once it's loaded back.

const CJ := "res://scripts/core/cache_janitor.gd"


func _put(rel: String, n := 1024) -> String:
	var p := "user://cache/" + rel
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	var b := PackedByteArray()
	b.resize(n)
	f.store_buffer(b)
	f.close()
	return p


func _stamp(stamps: Dictionary) -> void:
	var J: GDScript = load(CJ)
	var all: Dictionary = J._read_used()
	all.merge(stamps, true)
	J._write_used(all)


func test_old_files_go_used_ones_stay() -> void:
	var J: GDScript = load(CJ)
	var now := int(Time.get_unix_time_from_system())
	var a := _put("jt_age/a.bin")
	var b := _put("jt_age/sub/b.bin")
	var c := _put("jt_age/sub/c.bin")
	var later := now + 15 * 86400   # (two weeks and a day on)
	_stamp({"jt_age/sub/b.bin": later - 3600})   # (b read an hour before then)
	var r: Dictionary = J.sweep(later, J.KEEP_DAYS, J.CAPS, ["jt_age"])
	check(not FileAccess.file_exists(a) and not FileAccess.file_exists(c), "unused for two weeks: gone")
	check(FileAccess.file_exists(b), "read lately: kept")
	check_eq(int(r["removed"]), 2, "two removed")
	check_eq(int(r["freed"]), 2048, "their bytes freed")
	check(J._read_used().has("jt_age/sub/b.bin"), "its stamp kept")
	J.sweep(later + 30 * 86400, J.KEEP_DAYS, J.CAPS, ["jt_age"])
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://cache/jt_age/sub")), "an emptied folder goes")
	check(not J._read_used().has("jt_age/sub/b.bin"), "a gone file's stamp dropped")


func test_a_folder_held_under_its_cap() -> void:
	var J: GDScript = load(CJ)
	var now := int(Time.get_unix_time_from_system())
	var then := now + 3 * 86400   # (three days on: nothing two weeks old, nothing made "lately")
	var d := _put("jt_cap/d.bin")
	var e := _put("jt_cap/e.bin")
	var f := _put("jt_cap/f.bin")
	_stamp({"jt_cap/e.bin": then - 86400 * 2 - 600, "jt_cap/f.bin": then - 60})   # (e read two days ago, f a minute ago)
	J.sweep(then, J.KEEP_DAYS, {"jt_cap": 1500}, ["jt_cap"])
	check(not FileAccess.file_exists(d), "the longest unused goes first")
	check(not FileAccess.file_exists(e), "then the next, while over its cap")
	check(FileAccess.file_exists(f), "the one used lately stays, over the cap or not")


func test_touch_stamps_reads() -> void:
	var J: GDScript = load(CJ)
	var p := _put("jt_touch/x.bin")
	J.touch(p)
	J.touch("res://not/a/cache.bin")
	J.flush()
	var u: Dictionary = J._read_used()
	check(u.has("jt_touch/x.bin"), "a cache file read: stamped")
	check(not u.has("not/a/cache.bin") and u.keys().all(func(k): return not str(k).begins_with("res:")), "nothing outside the caches")


func test_restart_copy_dropped_once_loaded() -> void:
	var path: String = SaveGame.slot_path(SaveGame.LIVE)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SaveGame.VERSION, "state": {"x": 1}, "summary": {}}))
	f.close()
	var ok: bool = SaveGame.queue_load(SaveGame.LIVE)
	check(ok, "the restart copy read")
	check(not FileAccess.file_exists(path), "and deleted: no 30 MB left lying")
	SaveGame.pending = {}
