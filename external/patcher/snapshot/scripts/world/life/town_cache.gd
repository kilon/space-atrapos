extends RefCounted
## A town's build kept on disk (user://cache/towns/<signature>/): a town is the same every time for its kind, seed,
## empire and ground (an ice / lava / river world) - so once built (CosmosTown._make, ~4 s a city alone, 20 s and more
## with the rest of a world loading beside it) it's read back the next time (a save continued, the planet visited
## again) in a fraction of that. Its meshes kept as their surface arrays (they have no materials of their own: the
## town's node gives them theirs), the rest as it is - compressed. The signature: the game's world and rules code
## (a hash of scripts/world and scripts/sim - any change there makes them anew), or in an exported game its version
## and patch. Older signatures' folders are cleared. Read and written on the town's worker. Loaded by path (live code).

const ROOT := "user://cache/towns/"
const CJ := preload("res://scripts/core/cache_janitor.gd")   # (the caches' janitor: what's read stamped, kept)
const FORMAT := 2   # (2: each mesh's extra channels' formats kept - without them a mesh that has any can't be made again)
const EXTRA := 0xFFF << Mesh.ARRAY_FORMAT_CUSTOM_BASE   # the bits that say what CUSTOM0-3 hold

static var _sig := ""
static var _mx := Mutex.new()


## The file for one town's build.
static func path_of(kind: String, seed: int, empire: String, cold: bool, hot: bool, river: bool) -> String:
	return ROOT + signature() + "/%s_%d_%s_%d%d%d.bin" % [kind, seed, empire if empire != "" else "none", int(cold), int(hot), int(river)]


## The build read back - {} when there's none (or it can't be read).
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	CJ.touch(path)
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var v = f.get_var(false)
	f.close()
	if not v is Dictionary or int((v as Dictionary).get("_format", 0)) != FORMAT:
		return {}
	var out: Dictionary = _thaw(v)
	out.erase("_format")
	var meshes: Array = []
	var fmts: Array = out.get("mesh_formats", [])
	for a: Array in out.get("mesh_arrays", []):
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, int(fmts[meshes.size()]) if meshes.size() < fmts.size() else 0)
		LodKit.later(m, [a], 0, true)   # (its levels of detail made as a fresh one's are)
		meshes.append(m)
	out.erase("mesh_arrays")
	out.erase("mesh_formats")
	out["meshes"] = meshes
	return out


## The build kept (a fresh one: its meshes one surface each - TownEc.meshes_by).
static func write(path: String, out: Dictionary) -> void:
	if out.is_empty() or not out.has("meshes"):
		return
	var keep := {}
	for k in out:
		if k != "meshes":
			keep[k] = out[k]
	var arrays: Array = []
	var fmts: Array = []
	for m in out["meshes"]:
		if not m is ArrayMesh:
			return   # (not the kind it knows: not kept)
		LodKit.swap_lock.lock()   # (its levels of detail swapped in on the main thread at any moment: its surfaces gone in between)
		var arr: Array = []
		var fmt := 0
		if (m as ArrayMesh).get_surface_count() > 0:
			arr = LodKit.source(m)   # (as it was made: read back from the graphics card, a city froze the game up to half a second)
			if arr.is_empty():
				arr = (m as ArrayMesh).surface_get_arrays(0)
			fmt = int((m as ArrayMesh).surface_get_format(0)) & EXTRA
		LodKit.swap_lock.unlock()
		if arr.is_empty():
			return   # (an empty piece must never be kept)
		arrays.append(arr)
		fmts.append(fmt)
	keep["mesh_arrays"] = arrays
	keep["mesh_formats"] = fmts
	keep["_format"] = FORMAT
	var ok := [true]
	keep = _freeze(keep, ok)
	if not ok[0]:
		return   # (something in it it can't keep: not kept - built each time, as before)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".part"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_var(keep, false)
	f.close()
	DirAccess.rename_absolute(tmp, path)   # (whole or not at all: a half-written one is never read)


## Any build's file, by what it's made from (`parts`: plain data - its hash names it): a world's roads, say.
static func path_for(what: String, parts: Array) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(var_to_bytes(parts))
	return ROOT + signature() + "/%s_%s.bin" % [what, ctx.finish().hex_encode().substr(0, 16)]


## Plain data (with prisms and frames, at most) read back: null when there's none.
static func read_var(path: String):
	if not FileAccess.file_exists(path):
		return null
	CJ.touch(path)
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return null
	var v = f.get_var(false)
	f.close()
	if not v is Dictionary or int((v as Dictionary).get("_format", 0)) != FORMAT:
		return null
	return _thaw((v as Dictionary).get("v"))


## Plain data kept (not when it holds an object it can't keep).
static func write_var(path: String, v) -> void:
	var ok := [true]
	var keep = _freeze(v, ok)
	if not ok[0]:
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".part"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_var({"_format": FORMAT, "v": keep}, false)
	f.close()
	DirAccess.rename_absolute(tmp, path)


## Its objects as plain data (the solids' prisms, the places' frames - the only ones a town's build holds): `ok` false
## for any other. Containers copied only where they hold one (their types kept).
static func _freeze(v, ok: Array):
	if v is Object:
		if "planes" in v and "poly" in v:
			return {"__k": "prism", "poly": v.poly, "y0": v.y0, "y1": v.y1, "planes": v.planes, "mode": v.mode}
		if "ux" in v and "L" in v and "vx" in v:
			return {"__k": "frame", "o": v.o, "ux": v.ux, "vx": v.vx, "L": v.L, "D": v.D}
		ok[0] = false
		return null
	if v is Array:
		var c: Array = v
		for i in c.size():
			var e = c[i]
			if e is Object or e is Array or e is Dictionary:
				var f = _freeze(e, ok)
				if not is_same(f, e):
					if is_same(c, v):
						c = (v as Array).duplicate()
					c[i] = f
		return c
	if v is Dictionary:
		var d: Dictionary = v
		for k in d:
			var e = d[k]
			if e is Object or e is Array or e is Dictionary:
				var f = _freeze(e, ok)
				if not is_same(f, e):
					if is_same(d, v):
						d = (v as Dictionary).duplicate()
					d[k] = f
		return d
	return v


## Back: each prism and frame made again.
static func _thaw(v):
	if v is Dictionary:
		var d: Dictionary = v
		if d.has("__k"):
			if d["__k"] == "prism":
				var P = (load("res://scripts/world/build/cosmos_solids.gd") as GDScript).get_script_constant_map()["Prism"]
				return P.new(d["poly"], d["y0"], d["y1"], d["planes"], d["mode"])
			if d["__k"] == "frame":
				var F = (load("res://scripts/world/life/town_places.gd") as GDScript).get_script_constant_map()["Frame"]
				var f = F.new()
				for k in ["o", "ux", "vx", "L", "D"]:
					f.set(k, d[k])
				return f
		for k in d:
			var e = d[k]
			if e is Array or e is Dictionary:
				var t = _thaw(e)
				if not is_same(t, e):
					d[k] = t
		return d
	if v is Array:
		var a: Array = v
		for i in a.size():
			var e = a[i]
			if e is Array or e is Dictionary:
				var t = _thaw(e)
				if not is_same(t, e):
					a[i] = t
		return a
	return v


## The code's signature (made once, on whichever thread asks first; the old folders cleared then).
static func signature() -> String:
	_mx.lock()
	if _sig == "":
		if OS.has_feature("template"):
			_sig = ("v%s-%d" % [str(ProjectSettings.get_setting("application/config/version", "0")), _patches()]).validate_filename()
		else:
			var ctx := HashingContext.new()
			ctx.start(HashingContext.HASH_MD5)
			for dir in ["res://scripts/world", "res://scripts/sim"]:
				_hash_dir(ctx, ProjectSettings.globalize_path(dir))
			_sig = ctx.finish().hex_encode().substr(0, 16)
		var real := ProjectSettings.globalize_path(ROOT)
		if DirAccess.dir_exists_absolute(real):
			for old in DirAccess.get_directories_at(real):
				if old != _sig:
					_wipe(real.path_join(old))
	var s := _sig
	_mx.unlock()
	return s


static func _hash_dir(ctx: HashingContext, real: String) -> void:
	if not DirAccess.dir_exists_absolute(real):
		return
	var files := Array(DirAccess.get_files_at(real))
	files.sort()
	for f: String in files:
		if f.ends_with(".gd"):
			ctx.update(f.to_utf8_buffer())
			ctx.update(FileAccess.get_file_as_bytes(real.path_join(f)))
	var dirs := Array(DirAccess.get_directories_at(real))
	dirs.sort()
	for d: String in dirs:
		_hash_dir(ctx, real.path_join(d))


static func _patches() -> int:   # (the newest patch's number: an exported game's code is that patch's)
	var best := 0
	for f in DirAccess.get_files_at("res://data/patches"):
		if f.length() > 4 and f.substr(0, 4).is_valid_int():
			best = maxi(best, f.substr(0, 4).to_int())
	return best


static func _wipe(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
