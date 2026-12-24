extends RefCounted
## The world's scripts, asked for by name when they're needed (2026-12-23, the start: 11 s to the title). Naming a class in
## a script compiles it - and all it names in turn - before that script runs: the autoloads naming a dozen of the 3D
## world's compiled the whole game (219 scripts, 6 MB) before the title could show. What the title stands on (the autoloads,
## the menu, scripts/sim) asks for them here instead: `LATE.of("Cosmos").planet_records(id)`.
## RULE: no script of scripts/core, scripts/sim or the title's names a class of scripts/world (tests/test_late.gd).
## They come in on a thread behind the title (begin); wait() before what needs them all. No class name: preload it.

const STEPS := preload("res://scripts/core/load_steps.gd")
const PATHS := {
	"Cosmos": "res://scripts/world/space/cosmos.gd",
	"CosmosGame": "res://scripts/world/game/cosmos_game.gd",
	"CosmosHull": "res://scripts/world/space/cosmos_hull.gd",
	"CosmosHullGrid": "res://scripts/world/space/cosmos_hull_grid.gd",
	"CosmosLandingField": "res://scripts/world/life/cosmos_landing_field.gd",
	"CosmosShip": "res://scripts/world/player/cosmos_ship.gd",
	"CosmosShipInterior": "res://scripts/world/player/cosmos_ship_interior.gd",
	"CosmosTown": "res://scripts/world/life/cosmos_town.gd",
	"CosmosWarm": "res://scripts/world/models/cosmos_warm.gd",
	"EmpireHulls": "res://scripts/world/models/empire_hulls.gd",
	"EmpireKit": "res://scripts/world/models/empire_kit.gd",
	"LiveEditor": "res://scripts/world/live/live_editor.gd",
	"MinoanShip": "res://scripts/world/models/minoan_ship.gd",
	"PlanetMapPage": "res://scripts/ui/pages/planet_map_page.gd",
	"PlanetShape": "res://scripts/world/space/planet_shape.gd",
	"Stage3D": "res://scripts/world/models/stage3d.gd",
	"StormIcons": "res://scripts/world/player/storm_icons.gd",
}
## Compiled in this order, one at a time: the first names nearly all the rest; then what the title's warm-up and the first
## frames of a game load by path - asked for all at once beside the title's own loads, they stopped it for over a second.
const ORDER := ["res://scripts/world/models/cosmos_warm.gd",
	"res://scripts/world/models/android/ec/char_ec.gd",
	"res://scripts/world/life/plant_rig.gd", "res://scripts/world/life/creature_rig.gd", "res://scripts/sim/fish.gd",
	"res://scripts/world/life/control_rig.gd", "res://scripts/world/life/more_clips.gd", "res://scripts/world/life/farm_rig.gd",
	"res://scripts/world/life/cosmos_triceratops.gd", "res://scripts/world/life/cosmos_trex.gd",
	"res://scripts/sim/player_data.gd", "res://scripts/sim/missions.gd",
	"res://scenes/world/cosmos.tscn", "res://scenes/ui/hud.tscn", "res://scenes/ui/ship_menu.tscn", "res://scenes/ui/station_menu.tscn",
	"res://scripts/sim/megaships.gd", "res://scripts/world/space/megaship.gd", "res://scripts/world/space/mega_city.gd",
	"res://scripts/world/space/mega_fleet.gd", "res://scripts/world/late_more.gd"]


## The class `n` (loaded now if it isn't in yet: the whole world's code, seconds - the title waits for ready() first).
static func of(n: String) -> GDScript:
	return load(PATHS[n])


## The class `n` if it's in, else null: for what has nothing to do before it is (a quit, a state looked at).
static func loaded(n: String) -> GDScript:
	return load(PATHS[n]) if not busy() and ResourceLoader.has_cached(PATHS[n]) else null


## (The title) Compiling them all begins, on a loader thread.
static func begin() -> void:
	if not Engine.has_meta("late_in") and not Engine.has_meta("late_at"):
		Engine.set_meta("late_at", 0)
		Engine.set_meta("late_kept", [])
		_ask(0)


static func _ask(i: int) -> void:
	if ResourceLoader.load_threaded_get_status(ORDER[i]) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE and not ResourceLoader.has_cached(ORDER[i]):
		ResourceLoader.load_threaded_request(ORDER[i])


## All in? (Asked every frame by wait: each one done, the next is begun - one at a time. Kept for the run.)
static func ready() -> bool:
	if Engine.has_meta("late_in"):
		return true
	if not Engine.has_meta("late_at"):
		return false
	var i: int = Engine.get_meta("late_at")
	match ResourceLoader.load_threaded_get_status(ORDER[i]):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		ResourceLoader.THREAD_LOAD_LOADED:
			(Engine.get_meta("late_kept") as Array).append(ResourceLoader.load_threaded_get(ORDER[i]))
		_:
			(Engine.get_meta("late_kept") as Array).append(load(ORDER[i]))   # (taken by another meanwhile: in the cache)
	if i + 1 < ORDER.size():
		Engine.set_meta("late_at", i + 1)
		_ask(i + 1)
		return false
	Engine.remove_meta("late_at")
	Engine.set_meta("late_in", true)
	return true


## Being compiled now (behind the title): what would need one waits a frame, rather than stopping for it.
static func busy() -> bool:
	return Engine.has_meta("late_at")


## (The exit) The one being compiled let finish, no more begun.
static func finish() -> void:
	if busy():
		var p: String = ORDER[Engine.get_meta("late_at")]
		while ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			OS.delay_msec(5)
		Engine.remove_meta("late_at")
	if Engine.has_meta("late_kept"):
		Engine.remove_meta("late_kept")


## Until they're all in, a frame at a time. While the title is still being put up (hold) the compiling hasn't begun: one
## script compiled on a thread keeps every other load waiting, the title's own too (it froze for 5 s). `now`: a game or
## Talos asked for - at once.
static func wait(now := false) -> void:
	if ready():
		return
	if now:
		hold(false)
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame   # (the first scene in: a title holds it)
	while not ready():
		if not Engine.has_meta("late_hold"):
			begin()
		if now:   # (the load itself waiting - not the title's art, waiting beside it)
			_tell()
		await tree.process_frame
	if STEPS.kind != "" and not _known.is_empty():
		STEPS.keep_count("scripts", _in.size())


## (A loading screen up) How many of the world's scripts are in, and the last one: they show in the resource cache as they
## compile. Of how many: as many as the last time (not every script in the folder is the game's to load).
static var _known: Array = []   # the world's scripts not in yet
static var _in := {}
static var _told := 0

static func _tell() -> void:
	if STEPS.kind == "" or Time.get_ticks_msec() - _told < 80:
		return
	_told = Time.get_ticks_msec()
	if _known.is_empty() and _in.is_empty():
		_scripts("res://scripts/world", _known)
	var newest := ""
	for i in range(_known.size() - 1, -1, -1):
		if ResourceLoader.has_cached(_known[i]):
			newest = _known[i]
			_in[newest] = true
			_known.remove_at(i)
	var n := _in.size()
	STEPS.note("code", n, maxi(STEPS.kept_count("scripts", 210), n + 1), newest.get_file().get_basename().trim_prefix("cosmos_").replace("_", " "))


static func _scripts(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		f = f.trim_suffix(".remap").replace(".gdc", ".gd")   # (as an exported game has them)
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scripts(dir.path_join(d), out)


## (The title) Nothing compiled till it's up and answering.
static func hold(on: bool) -> void:
	if on and not ready():
		Engine.set_meta("late_hold", true)
	elif Engine.has_meta("late_hold"):
		Engine.remove_meta("late_hold")
