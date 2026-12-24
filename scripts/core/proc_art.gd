extends Node
## Autoload "ProcArt": the game's background loading at the title - the scenes (load_scenes), the characters
## (Stage3D.warm) - and its sprite loader (data/sprites/<key>.png: loaded on background threads, kept in the
## memory pool). Since 2026-12-07 there are no sprites: the ships and the people are drawn from their 3D models
## (scripts/ui/asset_view.gd - a 3D view, or a model drawn once into a texture), so the loader finds nothing to load
## and the title waits only for the scenes and the characters. (A picture dropped in data/sprites - a mod's - still
## loads: get_tex / sprite.)

signal baked
## Emitted when art was reloaded.
signal art_changed
signal progress_changed(value: float, label: String)

const LATE := preload("res://scripts/core/late.gd")   # (the world's classes, by name when needed: late.gd)
const SPRITES := "res://data/sprites/"

var progress := 0.0
var stage := ""
var ready_done := false
## The main scenes the loading screen loaded, kept loaded for the whole game
## (else they're dropped with the loading screen, and the first landing loads
## the planet surface's scene again: a 0.4 s freeze as you click Land).
var scenes := {}
var scenes_done := true   # (false only while load_scenes is at work)

## The game's scenes still to load after the title screen opened (load_scenes):
## one after another in the background (parallel loads of scenes sharing
## dependencies can race).
var _scene_queue: Array = []
var scenes_total := 0   # (load_scenes's last list: the title's work bar - TitleWork)


## The title screen opens as soon as its own scene is in (the loading screen);
## the sprites (_load_all, already going) and these scenes come in behind it.
func load_scenes(paths: Array) -> void:
	_scene_queue = paths.filter(func(p): return not scenes.has(p))
	scenes_total = _scene_queue.size()
	scenes_done = _scene_queue.is_empty()
	await LATE.wait()   # (their scripts first, all at once)
	while not _scene_queue.is_empty():
		var p: String = _scene_queue[0]
		ResourceLoader.load_threaded_request(p, "", false)
		var tries := 0
		while true:
			var st := ResourceLoader.load_threaded_get_status(p)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				scenes[p] = ResourceLoader.load_threaded_get(p)
				break
			if st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE and tries < 5:   # (the warm-up asked for it too and took it first
				if ResourceLoader.has_cached(p):                                   # - loading it here froze the title 0.5 s: in the cache, or asked for again)
					scenes[p] = load(p)
					break
				tries += 1
				ResourceLoader.load_threaded_request(p, "", false)
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_warning("Background load failed, loading normally: " + p)
				scenes[p] = load(p)
				break
			await get_tree().process_frame
		_scene_queue.pop_front()
	scenes_done = true


## Everything the game needs in (the sprites and the scenes): starting a game,
## attract mode and Talos wait for it.
func all_ready() -> bool:
	return ready_done and scenes_done


## Waits until all_ready(); `on_progress` (0..1, stage text) is called each frame meanwhile.
func wait_ready(on_progress := Callable()) -> void:
	while not all_ready():
		if on_progress.is_valid():
			on_progress.call(overall(), stage if not ready_done else "Loading scenes")
		await get_tree().process_frame


## How far the background loading is (0..1): the sprites most of it.
func overall() -> float:
	var art := 1.0 if ready_done else progress
	return art * 0.9 + (1.0 if scenes_done else 0.0) * 0.1
var _tex := {}
var _images := {}
var _loading := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # (loading on while the game's paused: menus, the veil)
	EditorIcons.warm()   # (every GUI icon painted ahead, on worker threads)
	_load_all()
	_boot_shaders()


## The 3D world's big shaders compiled while the game starts (under its splash), not in a frame of play: each one's
## first material was its whole compile - 15 to 110 ms (the towns' buildings) - and on a worker it held the main
## thread as long. Kept for the run (a shader's compiled form lives while it's used).
const BOOT_SHADERS := ["building", "creature", "aeromanta", "leaf_flora", "road", "rock", "empire", "monster", "mammoth",
	"terrain", "underwater_life", "fox", "flora", "water_surface", "dragonfly", "cave",
	"sky_whale", "deposit", "farm", "creature_skin", "underwater_flora", "fish"]   # (18 ms and more each; the lighter ones a frame each, behind the title)


## (The start's loading screen: boot_veil.gd) [how many are in, of how many, the one at work] - empty: none being made.
var boot_shaders: Array = []
const SHADER_MS := 24   # a frame's share of them under the loading screen (at least one a frame)


## The game started the usual way: its first scene is the loading screen (not a tool's script or a scene of its own).
static func _boots() -> bool:
	for a in OS.get_cmdline_args():
		if a in ["-s", "--script"] or a.ends_with(".tscn"):
			return false
	return str(ProjectSettings.get_setting("application/run/main_scene", "")).ends_with("boot.tscn")


func _boot_shaders() -> void:
	if DisplayServer.get_name() == "headless" or Settings.on_web() or Engine.has_meta("boot_shaders"):
		return
	var keep: Array = []
	var paths: Array = []
	for n: String in BOOT_SHADERS:
		paths.append("res://shaders/world/%s.gdshader" % n)
	paths += ["res://shaders/pbr_vc.gdshader", "res://shaders/world/ecurve/ec_material.gdshader", "res://shaders/world/ecurve/ec_glass.gdshader"]   # (the ECurves' two:
	# 110-130 ms each - they froze the title just after it showed)
	var first := paths.size()
	for f: String in DirAccess.get_files_at("res://shaders/world"):   # (then every other world shader: the air under water, the
		f = f.trim_suffix(".remap")                                     # giants' insides, the shield... - each a hitch at the title)
		if f.ends_with(".gdshader") and not "res://shaders/world/" + f in paths:
			paths.append("res://shaders/world/" + f)
	paths += ["res://shaders/outline.gdshader", "res://shaders/outline_mark.gdshader"]
	Engine.set_meta("boot_shaders", keep)
	var stepped := _boots()   # (a few a frame, the loading screen drawn between them)
	if stepped:
		boot_shaders = [0, first, ""]
		for i in 4:   # (the screen up first)
			await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	for i in paths.size():
		var path: String = paths[i]
		if stepped and i == first:
			boot_shaders = [first, first, ""]
		elif stepped and i < first:
			boot_shaders = [i, first, path.get_file().get_basename().replace("_", " ")]
			if Time.get_ticks_msec() - t0 > SHADER_MS:
				await get_tree().process_frame
				t0 = Time.get_ticks_msec()
		if i >= first:
			await get_tree().process_frame
		if ResourceLoader.exists(path):
			var m := ShaderMaterial.new()
			m.shader = load(path)
			keep.append(m)
	Engine.set_meta("boot_shaders", keep)
	await LATE.wait()   # (behind the title)
	for i in 4:   # (not all in the frame it's in: the title's warm-up begins there)
		await get_tree().process_frame
	var ek := LATE.of("EmpireKit")
	keep.append(ek.cut_mat(ek.make_mat("hull", "minoa")))   # (the hulls' cutaway shader compiled: a material of its own -
	# never mat()'s shared one, cached here before the noise exists: every Minoan hull drawn grey, without its paint)


## Quitting: the memory pool emptied while what it points at still exists
## (its entries - static, holding calls bound to this - outlived it at exit:
## the game crashed as it closed, a double free).
func _exit_tree() -> void:
	var gs: int = Engine.get_meta("warm_gs_task", -1)   # (the title's game-script warm-up: a load on a worker - collected
	if gs >= 0:   # like every other task, never left in the pool at exit)
		Engine.remove_meta("warm_gs_task")
		WorkerThreadPool.wait_for_task_completion(gs)
	AssetPool.reset()
	# (the builds kept for the whole run - the empires' ship designs, your hull and its rooms, the noise,
	# the planets' maps - collected: a task left in the pool at exit was freed after its script went,
	# and the game crashed as it closed)
	load("res://scripts/core/talos_ahead.gd").finish()
	LATE.finish()   # (quit while the world's code was still coming in: the one at work let finish - never left on its thread)
	for c: Array in [["EmpireHulls", "finish"], ["CosmosShip", "finish_tasks"], ["CosmosShipInterior", "finish_tasks"], ["Cosmos", "finish_tasks"],
			["PlanetMapPage", "finish_tasks"], ["CosmosHullGrid", "finish_tasks"]]:
		var s := LATE.loaded(c[0])
		if s != null:
			s.call(c[1])
	LodKit.finish_tasks()
	Jobs.finish_dropped()   # (the jobs let go - a town's build, its owner gone - still running)


## Every sprite loaded at start-up: [key, path, label].
func bake_jobs() -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(SPRITES):
		return out   # (none: the ships and people are 3D - AssetView)
	# (ResourceLoader's listing: in an exported game the folder holds the
	# imported pictures, not the PNGs - DirAccess found next to none there)
	for f in ResourceLoader.list_directory(SPRITES):
		if f.ends_with(".png"):
			var key := f.get_basename()
			out.append([key, SPRITES + f, _label(key)])
	return out


static func _label(key: String) -> String:
	return "Pictures: " + key.replace("_", " ")


## Sprites being loaded at once (IN_FLIGHT), and the main thread's time a frame for taking
## them in (making each one's texture): loading all 1000+ at once froze a
## browser tab for seconds at a time.
var IN_FLIGHT := 3 if OS.has_feature("web") else 8   # (a browser froze with more at once; a desktop takes them in its stride)
const TAKE_BUDGET_US := 3000

var _queue: Array = []       # keys still to load, in order
var _urgent: Array = []      # keys asked for (get_tex) before they're in: first
var _flight := {}            # key -> path, loading now
var _ph := {}                # key -> the placeholder handed out for it (ImageTexture), real picture to come
var _sizes := {}             # (unused since the sprites went, 2026-12-07 - kept till a publish: live reload)
var _meta := {}              # (unused, as _sizes)
## Every placeholder drawn (the real pictures load only after: _load_all).
var placeholders_done := false


var _labels := {}
var _total := 1.0


## Every frame (for the whole game - pictures asked for later come in too):
## a few sprites loading at once, the asked-for ones first; the ones done taken
## in within the time budget.
## In a browser: loaded on the main thread, a few a frame within this budget
## (the threaded loader there handed each texture back to the main thread in
## stalls of 1-2 s, and took the worker threads a planet's making needs).
const WEB_BUDGET_US := 8000
const WEB_GAME_BUDGET_US := 1500   # (in the 3D game: the pictures asked for)
var _web := OS.has_feature("web")


## What was built from placeholder images (the ground's pieces and atlases, the
## buildings' walls, floors and roofs) made again from the real pictures as
## they come in: checked a few times a second while pictures arrive.
const REFRESH_EVERY := 0.3
var _refresh_at := 0.0
var _refreshed_serial := 0

func _refresh_built() -> void:
	_refreshed_serial = real_serial
	pass


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 60 == 0 and not (get_tree().current_scene != null and get_tree().current_scene.has_method("build_settled")):
		LodKit.sweep()   # (at the title nothing else lets go of a left world's levels of detail)
	if real_serial != _refreshed_serial and Time.get_ticks_msec() / 1000.0 >= _refresh_at:
		_refresh_at = Time.get_ticks_msec() / 1000.0 + REFRESH_EVERY
		_refresh_built()
	if not placeholders_done or (_queue.is_empty() and _urgent.is_empty() and _flight.is_empty()):
		return   # (the placeholders all first)
	if _web:
		var t0 := Time.get_ticks_usec()
		# (In the 3D game only the pictures asked for (urgent) - their placeholders shown a frame or
		# two meanwhile; the rest wait for the title: there each load is the main thread's
		# (decoded here), and 8 ms of them a frame held the game at ~40 FPS for ~20 s.)
		var cs := get_tree().current_scene
		var in_game := cs != null and cs.has_method("build_settled")
		if in_game and _urgent.is_empty():
			return
		var budget := WEB_GAME_BUDGET_US if in_game else WEB_BUDGET_US
		while (not _urgent.is_empty() or (not _queue.is_empty() and not in_game)) and Time.get_ticks_usec() - t0 < budget:
			var key: String = _urgent.pop_front() if not _urgent.is_empty() else _queue.pop_front()
			if _tex.has(key) and not _ph.has(key):
				continue
			_queue.erase(key)
			_take(key, load(path_of(key)))
			stage = _labels.get(key, key)
		if _loading:
			var left := _queue.size() + _urgent.size()
			progress = 0.9 * (_total - left) / _total
			progress_changed.emit(progress, stage)
		return
	while _flight.size() < IN_FLIGHT and (not _urgent.is_empty() or not _queue.is_empty()):
		var key: String = _urgent.pop_front() if not _urgent.is_empty() else _queue.pop_front()
		if _flight.has(key) or (_tex.has(key) and not _ph.has(key)):
			continue
		_queue.erase(key)
		if DisplayServer.get_name() == "headless":
			# (No screen - the tests, exports: loaded here, on the main thread. The headless
			# renderer's texture table isn't thread-safe: loader threads making textures at once
			# corrupted it, and later tests failed with "already initialized RID" at random.)
			_take(key, ResourceLoader.load(path_of(key), "Texture2D"))
			continue
		_flight[key] = path_of(key)
		ResourceLoader.load_threaded_request(_flight[key], "Texture2D", false)
	var t0 := Time.get_ticks_usec()
	for key in _flight.keys():
		if Time.get_ticks_usec() - t0 > TAKE_BUDGET_US:
			break
		var st := ResourceLoader.load_threaded_get_status(_flight[key])
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_take(key, ResourceLoader.load_threaded_get(_flight[key]))
			_flight.erase(key)
			stage = _labels.get(key, key)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_warning("Sprite failed to load: " + str(_flight[key]))
			_flight.erase(key)
	if _loading:
		var left := _queue.size() + _urgent.size() + _flight.size()
		progress = 0.9 * (_total - left) / _total
		progress_changed.emit(progress, stage)


func _load_all() -> void:
	_loading = true
	var jobs := bake_jobs()
	var labels := {}
	for j in jobs:
		labels[j[0]] = j[2]
		if not _tex.has(j[0]) or _ph.has(j[0]):
			_queue.append(j[0])
	_labels = labels
	_total = maxf(1.0, jobs.size())
	AssetPool.set_need(0)   # (no sprites to keep room for: the pool unbounded - nothing unloaded)
	placeholders_done = true
	set_process(true)
	while not _queue.is_empty() or not _urgent.is_empty() or not _flight.is_empty():
		await get_tree().process_frame
	stage = "Characters: 3D models"
	progress_changed.emit(progress, stage)
	await LATE.wait()
	for i in 8:
		await get_tree().process_frame
	await LATE.of("Stage3D").warm(get_tree())           # (loaded, made, their shaders compiled - unseen)
	progress = 1.0
	stage = "Ready"
	_loading = false
	ready_done = true
	baked.emit()


## A sprite's texture - always the real picture (one not in yet is loaded now,
## and fills in a placeholder handed out for it): for anything that reads its
## pixels or bakes it into something (atlases, tile caches). Drawing it as it
## is: sprite().
func get_tex(key: String) -> Texture2D:
	if _tex.has(key) and not _ph.has(key):
		AssetPool.touch(key)
		return _tex[key]
	var p := path_of(key)
	if p == "" or not ResourceLoader.exists(p):
		return null
	var real: Texture2D = load(p)
	_take(key, real)
	return _tex.get(key)


## Sprites whose keys start with any of `prefixes` loaded next (a planet
## about to be landed on: its tiles and creatures).
func prefetch(prefixes: Array) -> void:
	# (in the order of `prefixes`: the first ones first)
	for p in prefixes:
		var first: Array = []
		for k in _queue:
			if str(k).begins_with(p):
				first.append(k)
		for k in first:
			_queue.erase(k)
			if not k in _urgent:
				_urgent.append(k)
		if not _loading:   # (the pool unloaded some: back they come)
			for k in _labels:
				if str(k).begins_with(p) and not _tex.has(k) and not k in _urgent and not _flight.has(k):
					_urgent.append(k)


## Waits (frames go on) until every sprite whose key starts with one of
## `prefixes` is in - loaded first (prefetch): for what must have the real
## pictures (a planet's surface baking its tiles) without loading them on the
## spot (a browser froze seconds for a dozen).
func ensure(prefixes: Array) -> void:
	prefetch(prefixes)
	while true:
		var pending := false
		for k in _urgent + _flight.keys() + _ph.keys():
			for p in prefixes:
				if str(k).begins_with(p):
					pending = true
					break
			if pending:
				break
		if not pending:
			return
		await get_tree().process_frame


## Any sprite starting with one of `prefixes` still to load (not waiting for it).
func pending(prefixes: Array) -> bool:
	if _queue.is_empty() and _urgent.is_empty() and _flight.is_empty():
		return false
	for k in _queue + _urgent + _flight.keys():
		for p in prefixes:
			if str(k).begins_with(p):
				return true
	return false


## How many sprites are in, of how many (the loading bar).
func counts() -> Vector2i:
	return Vector2i(int(_total) - (_queue.size() + _urgent.size() + _flight.size()), int(_total))


## A sprite to draw (none in yet: loaded now - get_tex).
func sprite(key: String) -> Texture2D:
	if _tex.has(key):
		AssetPool.touch(key)
		return _tex[key]
	return get_tex(key)


## Is its real picture in (not a placeholder)?
func is_in(key: String) -> bool:
	return _tex.has(key) and not _ph.has(key)


## Counts the real pictures arriving: whatever was built from placeholder
## images (the ground's tiles, the buildings' walls and floors) is redone when
## this moves on and its pictures are in (TerrainTiles / MinoanTiles.refresh).
var real_serial := 0
var _ph_img := {}            # (unused since the placeholders went - kept till a publish: live reload)


## The real picture in: a placeholder handed out for it takes it on (its RID stays).
func _take(key: String, tex: Texture2D) -> void:
	if tex == null:
		return
	real_serial += 1
	_ph_img.erase(key)
	if _ph.has(key):
		var img := tex.get_image()
		if img:
			(_ph[key] as ImageTexture).set_image(img)
		_ph.erase(key)
	else:
		_tex[key] = tex
	AssetPool.add(key, tex.get_width() * tex.get_height() * 4, _unload.bind(key), _held.bind(key), false, _labels.get(key, key))


## The pool unloads it (it ran out of room): asked for again, it comes back
## (a placeholder meanwhile).
func _unload(key: String) -> void:
	_tex.erase(key)


## Something besides ProcArt holds it (a sprite on screen, an atlas): it stays.
func _held(key: String) -> bool:
	var t: RefCounted = _tex.get(key)
	return t != null and t.get_reference_count() > 2   # (the dictionary's and this one's)


## The PNG behind a key.
func path_of(key: String) -> String:
	return SPRITES + key + ".png"


func has_sprite(key: String) -> bool:
	return ResourceLoader.exists(path_of(key))


## A sprite as an Image (for building textures from tile pieces).
func get_image(key: String) -> Image:
	if not _images.has(key):
		var t: Texture2D = get_tex(key)
		# Headless (tests, tools) has no GPU copy to read back: use the PNG.
		var img: Image = t.get_image() if t and DisplayServer.get_name() != "headless" else null
		if img == null and has_sprite(key):
			# No GPU copy to read back (headless runs): the PNG itself.
			img = Image.load_from_file(ProjectSettings.globalize_path(path_of(key)))
		if img:
			img.decompress()
			AssetPool.add("image:" + key, img.get_data_size(), func(): _images.erase(key), _image_held.bind(key), false, "Picture data: " + key)
		_images[key] = img
	AssetPool.touch("image:" + key)
	return _images[key]


func _image_held(key: String) -> bool:
	var i: RefCounted = _images.get(key)
	return i != null and i.get_reference_count() > 2


## Pixel position of a sprite's anchor (its centre).
func origin(key: String) -> Vector2:
	var t := get_tex(key)
	return t.get_size() / 2.0 if t else Vector2.ZERO


## Re-reads every sprite (after tools/extract_sprites.py ran).
func rebake() -> void:
	if _loading:
		return
	for k in _tex:
		AssetPool.forget(k)
	for k in _images:
		AssetPool.forget("image:" + k)
	_tex.clear()
	_images.clear()
	ready_done = false
	await _load_all()
	art_changed.emit()
