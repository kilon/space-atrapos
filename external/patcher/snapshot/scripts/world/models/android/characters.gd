extends RefCounted
## The game's characters - the automaton you walk as, the pirates, Kilon Alios, each empire's android, the skeletons,
## the demon, the Minotaur - and their gear (the rifles, the bow and its quiver, the labryses: each an asset of its own,
## on its own skeleton, made by a maker of its own - weapons/*.gd - and put on at run time): every one made by the
## game's own code (scripts/world/models/android/: the kit's parts, the skeleton, the pose solver and the moves, one
## skin a character - build.gd puts them together), never a model file. Stage3D asks here for a character's scene and its facts (what
## model.json used to hold: its clips, marks, points, materials).
##
## Built on a worker (half a second to ten seconds - the coats' drape is the slow part), each kept in memory and on
## disk, in a folder named by the signature - a hash of the code that makes them, so a change to any of it makes them
## all anew (older folders are cleared): res://art/characters/<signature>/ when the game runs from its project (your
## runs, the tests - and the exported game carries it: tools/bake_characters.gd makes it before an export), else
## user://cache/characters/<signature>/. In the running game a changed source is noticed (stale(), polled by
## Stage3D.refresh): the built characters are dropped, made again and put back on the people (live reload).
## Builds aren't locked: the makers keep no shared state, so different characters are made side by side, and a thread
## that needs one being made elsewhere makes its own (never waiting: a build needs the main thread's frames).
##   const Characters := preload("res://scripts/world/models/android/characters.gd")

const SRC := "res://scripts/world/models/android/"
const BUILD := SRC + "build.gd"
const EC := SRC + "ec/char_ec.gd"   # (the ECurve quad cages)
const CACHE := "user://cache/characters/"
const CJ := preload("res://scripts/core/cache_janitor.gd")   # (the caches' janitor: what's read stamped, kept)
const BAKED := "res://art/characters/"
const CURRENT := "current.txt"   # (in BAKED: the signature the bake was made for - an exported game's)
## The characters (art ids - the automaton is "player") and the gear (build.gd GEAR: gear -> who carries it - its
## palette's) - made apart, a character's gear made after it when it's made.
const IDS := ["player", "pirate", "kilon", "minoan", "guard", "athenian", "spartan", "mycenaean", "ionian", "cycladic",
	"skeleton", "demon", "minotaur"]
const GEAR_OF := {"rifle": "player", "pirate_rifle": "pirate", "minotaur_labrys": "minotaur",
	"minoan_rifle": "minoan", "minoan_bow": "minoan", "minoan_quiver": "minoan", "minoan_axe": "minoan",
	"guard_rifle": "guard", "athenian_rifle": "athenian", "spartan_rifle": "spartan", "mycenaean_rifle": "mycenaean",
	"ionian_rifle": "ionian", "cycladic_rifle": "cycladic", "fishing_rod": "player"}

## Stage3D.warm's count: (made, of) - the title's TitleWork shows it while they're being made.
static var progress := Vector2i.ZERO
static var _built := {}        # id -> {"scene": PackedScene, "info": Dictionary}
static var _lock := Mutex.new()        # (the table: held only for a moment)
static var _sig := ""          # the sources' hash (the cache's folder)
static var _stamp := -1        # the sources' newest modification time when _sig was taken


## Every character (not its gear).
static func ids() -> Array:
	return IDS.duplicate()


static func is_gear(id: String) -> bool:
	return GEAR_OF.has(id)


static func has(id: String) -> bool:
	return id in IDS or GEAR_OF.has(id)


## Made (in memory) already: scene() and info() return at once.
static func ready(id: String) -> bool:
	_lock.lock()
	var r := _built.has(id)
	_lock.unlock()
	return r


## `id`'s scene - made now if it wasn't (a second or two: call ensure() on a worker first where it matters).
static func scene(id: String) -> PackedScene:
	return ensure(id).get("scene")


## `id`'s facts: fps, elevation, clips {name: {n, loop, gun, marks, air, points}}, materials, triangles, gear...
static func info(id: String) -> Dictionary:
	return ensure(id).get("info", {})


## `id`'s facts without its model: from memory, else the facts' own small file beside the scene - {} when it isn't made yet
## (never made here, nor its scene read: Talos lists every character's materials as it opens).
static func facts_only(id: String) -> Dictionary:
	_lock.lock()
	var got: Dictionary = (_built.get(id, {}) as Dictionary).get("info", {})
	_lock.unlock()
	if not got.is_empty():
		return got
	var path := cached(id)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".json")) if path != "" else null
	return _settled(d) if d is Dictionary else {}


## `id` made: from memory, else from the disk cache, else built (and cached). Safe on any thread.
static func ensure(id: String) -> Dictionary:
	if not has(id):
		return {}
	_lock.lock()
	var got: Dictionary = _built.get(id, {})
	_lock.unlock()
	if not got.is_empty():
		return got
	got = _from_cache(id)
	if got.is_empty():
		_make(id)
		_lock.lock()
		got = _built.get(id, {})
		_lock.unlock()
	else:
		_lock.lock()
		_built[id] = got
		_lock.unlock()
	return got


## The code that makes them changed since they were made (live reload): drop them all - the next ask makes them anew.
static func stale() -> bool:
	if _stamp < 0 or _newest() == _stamp:
		return false
	_lock.lock()
	_built.clear()
	_sig = ""
	_stamp = -1
	_lock.unlock()
	load(EC).forget_signature()
	return true


## Forget what's made (tests; the cache on disk stays).
static func forget() -> void:
	_lock.lock()
	_built.clear()
	_lock.unlock()


# --- making --------------------------------------------------------------------------------------------------------

## Builds `id` (a character, then its gear not made yet - or a gear alone), keeps it and writes it to the cache.
static func _make(id: String) -> void:
	var made: Dictionary = load(BUILD).build(id)
	if made.is_empty() or made.get("scene") == null:
		push_error("Characters: %s couldn't be made" % id)
		return
	_keep(id, made["scene"], made.get("info", {}))
	for g in GEAR_OF:
		if GEAR_OF[g] == id and not ready(g) and cached(g) == "":
			var gm: Dictionary = load(BUILD).build(g)
			if not gm.is_empty() and gm.get("scene") != null:
				_keep(g, gm["scene"], gm.get("info", {}))


static func _keep(id: String, ps: PackedScene, facts: Dictionary) -> void:
	_lock.lock()
	_built[id] = {"scene": ps, "info": _settled(facts)}
	_lock.unlock()
	var dir := _home() + signature() + "/"
	DirAccess.make_dir_recursive_absolute(dir)
	# (Written aside, then renamed into place - one step: the engine's threaded loader may be reading the file of the same
	# name now (Stage3D.warm; another worker making it too) - written over in place, it read half a file and crashed.)
	var tmp := "%s%s.%d.tmp" % [dir, id, OS.get_thread_caller_id()]
	if ResourceSaver.save(ps, tmp + ".scn", ResourceSaver.FLAG_COMPRESS) != OK:
		DirAccess.remove_absolute(tmp + ".scn")
		return
	var f := FileAccess.open(tmp + ".json", FileAccess.WRITE)
	if f == null:
		DirAccess.remove_absolute(tmp + ".scn")
		return
	f.store_string(JSON.stringify(facts))
	f.close()
	DirAccess.rename_absolute(tmp + ".scn", dir + id + ".scn")   # (the scene first: the facts' file is what says it's there - cached())
	DirAccess.rename_absolute(tmp + ".json", dir + id + ".json")


## Where made ones are written: in the project while the game runs from it, else the player's own folder.
static func _home() -> String:
	return BAKED if not OS.has_feature("template") else CACHE


static func _from_cache(id: String) -> Dictionary:
	var path := cached(id)
	if path == "":
		return {}
	var ps = ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE)
	return _facts_with(path, ps)


## `id`'s scene file made already for the code as it is (the bake, else the player's cache) - "" when there's none. Stage3D.warm
## reads it with the engine's threaded loader and hands it to adopt() (a load on a worker of ours held the game's exit:
## it waits for the main thread, which waits for it).
static func cached(id: String) -> String:
	for home in [BAKED, CACHE]:
		var dir: String = home + signature() + "/"
		if FileAccess.file_exists(dir + id + ".scn") and FileAccess.file_exists(dir + id + ".json"):
			CJ.touch(dir + id + ".scn")
			CJ.touch(dir + id + ".json")
			return dir + id + ".scn"
	return ""


## `ps`, read from cached(id) `path`, kept as `id` with its facts (the .json beside it). False if either didn't read.
static func adopt(id: String, path: String, ps: Resource) -> bool:
	var got := _facts_with(path, ps)
	if got.is_empty():
		return false
	_lock.lock()
	_built[id] = got
	_lock.unlock()
	return true


static func _facts_with(path: String, ps: Resource) -> Dictionary:
	var facts = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".json"))
	if not (facts is Dictionary) or not (ps is PackedScene):
		return {}
	return {"scene": ps, "info": _settled(facts)}


## The facts as the game reads them (numbers it counts on always there).
static func _settled(facts: Dictionary) -> Dictionary:
	var d := facts.duplicate(true)
	d["fps"] = float(d.get("fps", 30))
	d["stand_m"] = float(d.get("stand_m", 1.89))
	if not d.has("clips"):
		d["clips"] = {}
	if not d.has("materials"):
		d["materials"] = {}
	return d


# --- the sources' signature ------------------------------------------------------------------------------------------

## A hash of every script that makes the characters: the cache's folder (older folders are cleared). An exported game
## can't hash them (its scripts are compiled; the code can't change there): it takes the bake's own (CURRENT, written
## by tools/bake_characters.gd).
static func signature() -> String:
	if OS.has_feature("template"):
		return _base_signature()   # (the bake's own, whichever way it was made)
	return _base_signature() + "-" + str(load(EC).signature())   # (the cages' part: ec/char_ec.gd)


static func _base_signature() -> String:
	if _sig != "":
		return _sig
	if OS.has_feature("template"):
		_sig = FileAccess.get_file_as_string(BAKED + CURRENT).strip_edges()
		if _sig == "":
			_sig = "unbaked"
		_stamp = _newest()
		return _sig
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for f in _sources():
		ctx.update(FileAccess.get_file_as_bytes(f))
	_sig = ctx.finish().hex_encode().substr(0, 16)
	_stamp = _newest()
	for home in [CACHE, BAKED] if not OS.has_feature("template") else [CACHE]:
		var real := ProjectSettings.globalize_path(home)   # (on disk - never a mounted mod's listing)
		if DirAccess.dir_exists_absolute(real):
			for old in DirAccess.get_directories_at(real):
				if old != _sig + "-" + str(load(EC).signature()):   # (only the cages' bake of this code is kept)
					_wipe(real.path_join(old))
	return _sig


static func _sources() -> Array:
	var out: Array = []
	for sub in ["", "skins/", "weapons/"]:
		var dir: String = SRC + sub
		var real := ProjectSettings.globalize_path(dir)   # (the folder on disk: with a mod mounted over res://, res://'s
		if not DirAccess.dir_exists_absolute(real):      # listings are the mod's pack alone)
			continue
		for f in DirAccess.get_files_at(real):
			if f.ends_with(".gd") and f != "characters.gd":
				out.append(dir + f)
	out.sort()
	return out


static func _newest() -> int:
	if OS.has_feature("template"):
		return 0   # (an exported game: its code never changes)
	var t: int = load(EC).newest()
	for f in _sources():
		t = maxi(t, FileAccess.get_modified_time(f))
	return t


static func _wipe(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
