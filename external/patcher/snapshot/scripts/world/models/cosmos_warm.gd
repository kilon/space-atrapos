class_name CosmosWarm
extends Node
## The 3D game's first-use work done at the title screen (as Warmup does for
## the 2D game), so the first flight into 3D space has no long frames: the
## noise texture made (on a worker), the shared unit spheres made, and one of
## every kind of 3D thing drawn - one a frame - in a small off-screen
## viewport set up as Cosmos's (the sky, a shadowed sun): the terrain, sea,
## atmosphere, clouds, gas giant, rings, star, glows, gate, engine, effects, rocks and
## the plain materials of the hulls - their shaders compiled, their pipelines
## made (shadow passes too) - and the HUD's text sizes drawn once (the
## glyphs cached). And the scripts and scenes a first game needs loaded on
## a thread meanwhile (PRELOAD: the player's data, the missions, the HUD) -
## else pressing New game stops for their loading. Once a run; frees itself.

const MMC := preload("res://scripts/world/models/mm_compat.gd")   # (MultiMeshes with custom data in the web's renderer: white colours too)
const PER_FRAME := 1
## Loaded in the background at the title; kept (`_pre`), so the game's own load() finds them ready.
## First what a new game needs to show (the scene, the HUD, you, the start city's people -
## the game waits for these: loads_done), then the rest (asked for once those are in, not
## sharing the threads with them: in a browser, each model takes seconds).
const PRELOAD := ["res://scenes/world/cosmos.tscn", "res://scripts/sim/player_data.gd", "res://scripts/sim/missions.gd", "res://scenes/ui/hud.tscn"]
## The megaships' scripts (loaded by path - no class names; ~40 ms each to compile): loaded on a thread at the title
## (with LATER), and the game makes its megaship once they're in (mega_fleet.gd) - never compiled in a frame of play.
const MEGA := ["res://scripts/sim/megaships.gd", "res://scripts/world/space/mega_fleet.gd", "res://scripts/world/space/megaship.gd", "res://scripts/world/space/mega_city.gd"]
## The game's other scripts loaded by path (no class names: each compiled at its first load() - a sea's boats, a kraken,
## a palace's look were 40-170 ms frames in play): loaded on a thread at the title, one at a time, once the warm-up's own
## builds are in (_game_scripts: many compiled at once while the creatures' meshes were made on workers emptied them).
const GAME_SCRIPTS := [
	"res://scripts/core/esc_catcher.gd",
	"res://scripts/sim/fish.gd",
	"res://scripts/sim/recipes.gd",
	"res://scripts/ui/aether_gauge.gd",
	"res://scripts/ui/dialogue.gd",
	"res://scripts/ui/edge_shine.gd",
	"res://scripts/ui/pages/galaxy_page.gd",
	"res://scripts/ui/pages/industry_page.gd",
	"res://scripts/ui/pages/inventory_page.gd",
	"res://scripts/ui/pages/labyrinth_plan.gd",
	"res://scripts/ui/pages/map_page.gd",
	"res://scripts/ui/pages/maps_page.gd",
	"res://scripts/ui/pages/quest_page.gd",
	"res://scripts/ui/pages/recipes_page.gd",
	"res://scripts/ui/pages/skill_book_page.gd",
	"res://scripts/ui/ship_menu.gd",
	"res://scripts/ui/talk_keys.gd",
	"res://scripts/ui/tip_view.gd",
	"res://scripts/world/life/cosmos_fishing.gd",
	"res://scripts/world/life/labyrinth_walk.gd",
	"res://scripts/world/life/minotaur_fight.gd",
	"res://scripts/world/life/road_bridges.gd",
	"res://scripts/world/life/sea_kraken.gd",
	"res://scripts/world/life/sea_wrecks.gd",
	"res://scripts/world/life/ship_crew.gd",
	"res://scripts/world/life/town_civic.gd",
	"res://scripts/world/life/town_doors.gd",
	"res://scripts/world/life/town_signs.gd",
	"res://scripts/world/life/vessel_crew.gd",
	"res://scripts/world/life/town_farms.gd",
	"res://scripts/world/life/farm_site.gd",
	"res://scripts/world/looks/cargo_arm_look.gd",
	"res://scripts/world/looks/container_look.gd",
	"res://scripts/world/looks/equipment_look.gd",
	"res://scripts/world/looks/fish_look.gd",
	"res://scripts/world/looks/glowworm_look.gd",
	"res://scripts/world/looks/hover_barge_look.gd",
	"res://scripts/world/looks/hover_ship_look.gd",
	"res://scripts/world/looks/kraken_look.gd",
	"res://scripts/world/looks/loader_look.gd",
	"res://scripts/world/looks/minoan_palace_station_look.gd",
	"res://scripts/world/looks/spell_look.gd",
	"res://scripts/world/looks/warehouse_look.gd",
	"res://scripts/world/looks/weapon_look.gd",
	"res://scripts/world/looks/wreck_look.gd",
	"res://scripts/world/models/cargo_hatch.gd",
	"res://scripts/world/models/equip_node.gd",
	"res://scripts/world/models/equip_rig.gd",
	"res://scripts/world/models/mm_compat.gd",
	"res://scripts/world/models/ship_thrusters.gd",
	"res://scripts/world/player/flight_minimap.gd",
	"res://scripts/world/player/fp_gun.gd",
	"res://scripts/world/player/hull_watch.gd",
	"res://scripts/world/player/nav_list.gd",
	"res://scripts/world/player/quick_pause.gd",
	"res://scripts/world/player/spell_caster.gd",
	"res://scripts/world/player/your_hull_interior.gd",
	"res://scripts/world/sea/barge_meshes.gd",
	"res://scripts/world/sea/river_barge.gd",
	"res://scripts/world/sea/river_boats.gd",
	"res://scripts/world/sea/river_traffic.gd",
	"res://scripts/world/sea/vessel_space.gd",
	"res://scripts/world/space/cabin_doors.gd",
	"res://scripts/world/space/hyperdrive.gd",
	"res://scripts/world/space/hyper_tunnel.gd",
	"res://scripts/world/space/labyrinth_regrow.gd",
	"res://scripts/world/station/box_carriers.gd",
	"res://scripts/world/station/cargo_arm.gd",
	"res://scripts/world/station/hangar_loader.gd",
	"res://scripts/world/station/hover_loader.gd",
	"res://scripts/world/station/warehouse.gd",
	"res://scripts/world/life/town_homes.gd", "res://scripts/world/life/town_spaceport.gd", "res://scripts/world/life/town_palace.gd", "res://scripts/world/life/house_rooms.gd",
	"res://scripts/world/life/port_traffic.gd", "res://scripts/world/fx/fx_ec.gd",
	# (2026-12-23: a pirate camp near, a herd come, a dinosaur, the first loot - each stopped the game 50-280 ms, compiling these)
	"res://scripts/sim/pirate_empire.gd", "res://scripts/sim/ammo.gd", "res://scripts/ui/item_render.gd",
	"res://scripts/world/assets/variants.gd", "res://scripts/world/ecurve/ec_materials.gd", "res://scripts/world/ecurve/ec_build.gd",
	"res://scripts/world/looks/pirate_camp_look.gd", "res://scripts/world/life/pirate_director.gd", "res://scripts/world/life/npc_tactics.gd",
	"res://scripts/world/life/camp_life.gd", "res://scripts/world/life/npc_medic.gd", "res://scripts/world/life/shock_grenade.gd",
	"res://scripts/world/looks/shock_grenade_look.gd", "res://scripts/world/life/pirate_camp_cam.gd", "res://scripts/world/life/eco.gd",
	"res://scripts/world/life/herds.gd", "res://scripts/world/life/brood.gd", "res://scripts/world/life/rampage.gd",
	"res://scripts/world/life/bounty.gd", "res://scripts/world/life/ragdoll.gd", "res://scripts/world/life/fresh_life.gd",
	"res://scripts/world/life/plant_clips.gd", "res://scripts/world/looks/triceratops_look.gd", "res://scripts/world/looks/trex_look.gd",
	"res://scripts/world/looks/device_look.gd", "res://scripts/world/looks/loot_items_look.gd", "res://scripts/world/models/props_ec.gd",
	"res://scripts/world/space/water_body.gd", "res://scripts/world/space/water_touch.gd", "res://scripts/world/player/death_marker.gd",
	"res://scripts/world/collide/collide.gd"]
const LATER := ["res://scenes/ui/ship_menu.tscn", "res://scenes/ui/station_menu.tscn"] + MEGA
static var _later_asked := false
static var done := false
static var _pre := {}
## Every material drawn here, kept for the run: a standard material's shader (and
## the pipelines made for it) lives only while a material with its features does.
static var _kept: Array = []

var _vp: SubViewport
var _queue: Array = []          # Callables, each adding one thing
var _wait := 3                  # frames to draw after the last one
const REVEAL_PER_FRAME := 1
var _reveal: Array = []         # drawn by the last one, hidden: shown REVEAL_PER_FRAME a frame (their shaders' compiles spread out)
var _log := OS.has_environment("ATRAPOS_WARM_LOG")   # (each one's own time printed)
## The heavy ones built on a worker - into `_dest`, a Node3D not yet in the tree (nodes, meshes and materials may be
## made off the main thread there), put into the viewport when done: their tens of milliseconds off the title's frames.
const ON_WORKER := ["_terrain", "_caves", "_water", "_weather", "_storms", "_rocks", "_deposit", "_minoan", "_flora", "_creature", "_dinos",
	"_underwater", "_ecurve", "_hulls", "_walker", "_pirate", "_citizen", "_town", "_roads", "_loot", "_builds", "_maps", "_morpheas"]
var _dest: Node                 # where the one being drawn puts its things: the viewport, or (on a worker) a holder
var _job := -1
var _job_name := ""
var _job_t := 0
var _ending: Variant = null      # (done) what's drawn, being let go FREE_PER_FRAME a frame before the viewport goes
const FREE_PER_FRAME := 6
var _text_left := 0             # the HUD's text sizes still to draw (_text: one a frame)
var _text_c: Control
var _post: Array = []           # (a worker's) what must be done on the main thread once it's in: Callables
## (The title's work bar - TitleWork) the one at work, how many there were, what the one now is called.
static var current: CosmosWarm = null
var _total := 0
var _now := ""
const NAMES := {"_premerge": "people's meshes", "_beasts": "animals", "_beasts_made": "animals", "_beast_in": "animals", "_dinos": "animals", "_ec_shader": "materials", "_ec_glass": "materials", "_sky": "the sky", "_terrain": "ground", "_caves": "caves", "_water": "seas",
	"_atmosphere": "air", "_clouds": "clouds", "_weather": "weather", "_storms": "storms", "_gas": "gas giants", "_ring": "rings",
	"_star": "stars", "_glow": "glows", "_jump": "the hyperdrive", "_engine": "engines", "_fx": "effects", "_fx_smoke": "smoke",
	"_fx_debris": "debris", "_rocks": "rocks", "_deposit": "deposits", "_minoan": "Minoan ships", "_ecurve": "ECurve models", "_flora": "plants",
	"_creature": "creatures", "_veins": "ore veins", "_underwater": "under the sea", "_hulls": "hulls",
	"_premerged": "people's meshes", "_walker": "you", "_pirate": "pirates", "_citizen": "townspeople", "_town": "towns",
	"_roads": "roads", "_loot": "loot", "_builds": "buildings", "_maps": "maps", "_morpheas": "Morpheas", "_text": "text"}


## {done, total, now} - total 0 when there's nothing left to draw (it's letting go, or done).
func progress() -> Dictionary:
	if _ending != null or _winding or _total == 0:
		return {"done": 0, "total": 0, "now": ""}
	var left := _queue.size() + (1 if _job >= 0 else 0)
	return {"done": clampi(_total - left, 0, _total), "total": _total, "now": NAMES.get(_now, _now.trim_prefix("_"))}


## The models and scenes loaded in the background: [in, of how many].
static func loads_count() -> Vector2i:
	var all := _preloads()
	var later := _later()
	var n := 0
	for path in all:   # (in, or failed: the ones under way, and the later ones not asked for yet, still to come)
		if path in later and not _later_asked:
			continue
		if _pre.has(path) or not ResourceLoader.exists(path) or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			n += 1
	return Vector2i(n, all.size())


## `f` now - or, on a worker, on the main thread when it's done (what touches nodes or resources in the tree).
func _on_main(f: Callable) -> void:
	if _dest != _vp:
		_post.append(f)
	else:
		f.call()


## (A browser) A few of the drawings, under the loading screen while the 3D scene builds
## (Cosmos._build): what's seen in the first seconds - you, the townspeople, the town, the
## plants, the creatures - else each first draw stopped the game a fifth of a second as it
## came into view (the shader compiled, the people's meshes merged). `drawn`: done.
static var drawn := false
var draw_only: Array = []


static func draw_in(parent: Node, which: Array) -> void:
	if drawn or DisplayServer.get_name() == "headless":
		drawn = true
		return
	var w := CosmosWarm.new()
	w.draw_only = which
	parent.add_child(w)


func _ready() -> void:
	if (done and draw_only.is_empty()) or DisplayServer.get_name() == "headless":
		queue_free()
		return
	done = true
	current = self
	_ask(_first())
	if not OS.has_feature("web"):
		_ask(_later())   # (the desktop: all at once, as ever - it takes them in its stride)
	Cosmos.start_noise()
	CosmosDragonfly.start()   # (its shared mesh on a worker now: ready when _creature draws it)
	CosmosAeromanta.start()
	CosmosFox.start()
	CosmosMammoth.start()
	_ask(CosmosCreature.RIGGED.values())   # (the dinosaurs' code: compiled on a thread - 0.6 s of a frozen title here; begun by _beasts)
	if not OS.has_feature("web"):   # (in a browser: started by the game, when it needs them - not sharing the threads with the first loads)
		CosmosShip.start_hull()                 # (your ship's hull and rooms: made on workers now)
		CosmosShipInterior.start_dress()
	for k in [[64, 32], [384, 192], [128, 64]]:
		CosmosPlanet.unit_sphere(k[0], k[1]).get_rid()   # (made now, not in a build)
	_vp = SubViewport.new()
	_dest = _vp
	_vp.size = Vector2i(96, 96)
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var cam := Camera3D.new()
	cam.near = 0.25
	cam.far = 600000.0
	_vp.add_child(cam)
	cam.position = Vector3(0, 0, 6)
	var light := DirectionalLight3D.new()
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.rotation = Vector3(-0.8, 0.5, 0)
	_vp.add_child(light)
	# (a point light and a spot too, as the game has - stations' floodlights, the ship's lamps,
	# the walker's: everything's pipelines made for a scene lit that way)
	var omni := OmniLight3D.new()
	omni.position = Vector3(0, 1.5, 2)
	omni.omni_range = 8.0
	omni.shadow_enabled = false
	_vp.add_child(omni)
	var spot := SpotLight3D.new()
	spot.position = Vector3(1.5, 0, 4)
	spot.spot_range = 10.0
	spot.shadow_enabled = false
	_vp.add_child(spot)
	# The ship's mask (CosmosHud: drawn alone, on a clear see-through ground) - the same world seen in its own
	# viewport, from the start: each thing's pipelines for it made as that thing's first drawn (made last, they
	# were all made in one frame of 0.1 s).
	var mvp := SubViewport.new()
	mvp.size = Vector2i(48, 48)
	mvp.transparent_bg = true
	mvp.positional_shadow_atlas_size = 0
	mvp.world_3d = _vp.find_world_3d()
	mvp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var mcam := Camera3D.new()
	mcam.environment = Environment.new()
	mcam.environment.background_mode = Environment.BG_CLEAR_COLOR
	mcam.position = Vector3(0, 0, 6)
	mvp.add_child(mcam)
	add_child(mvp)
	if not draw_only.is_empty():
		for f in draw_only:
			_queue.append(Callable(self, f))
		return
	if OS.has_feature("web"):
		# (In a browser each shader's compile stops the page for up to a second: drawn here, the
		# title froze for ~15 s and Start game seemed dead. There a few are drawn under the
		# loading screen (draw_in) and the rest as they're first seen; the loads above still run.)
		_queue.append(_text)
		_total = 1
		return
	_queue.append(_premerge)   # (the people's merged meshes made on a worker meanwhile - _walker's merge was 0.8 s of the title)
	_queue.append(_ec_shader)   # (the longest first, under the starting screen)
	_queue.append(_ec_glass)
	_queue.append(_sky)
	_queue.append(_beasts)
	for f in [_terrain, _caves, _water, _atmosphere, _clouds, _weather, _storms, _gas, _ring, _star, _glow, _spells, _jump, _engine, _fx, _fx_smoke, _fx_debris, _rocks, _deposit, _minoan, _ecurve, _flora, _veins, _underwater, _hulls, _beasts_made, _creature, _dinos, _premerged, _walker, _pirate, _citizen, _town, _roads, _loot, _builds, _maps, _morpheas, _text]:
		_queue.append(f)
	_total = _queue.size()
	if has_meta("soon"):   # (made by a game already begun: carry_on)
		_soon_first()


## The title left before it's through (MainMenu): nothing more drawn; the one on a worker finished (never waited
## for - it may need the main thread, which would then wait on it), then let go as when done.
func wind_down() -> void:
	_queue.clear()
	_winding = true


## A game begun before the title's warm-up was through (or had begun): it carries on, never dropped (2026-12-23 - dropped,
## a tyrannosaur's first look stopped the game 3.6 s, a pirate camp's 0.2). What you may meet in the first minutes first;
## under the loading screen as fast as at the title (LoadVeil waits WARM_WAIT s for it at the most), in play a step
## every PLAY_EVERY ms.
const PLAY_EVERY := 700
const SOON := ["_ec_shader", "_dinos", "_beasts", "_creature", "_beasts_made", "_flora", "_town", "_fx", "_weather"]

static func carry_on(tree: SceneTree) -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	if not done:
		var w := CosmosWarm.new()
		w.set_meta("soon", true)
		tree.root.add_child.call_deferred(w)
	elif is_instance_valid(current):
		current._soon_first()


func _soon_first() -> void:
	var soon := _queue.filter(func(f: Callable): return str(f.get_method()) in SOON)
	soon.sort_custom(func(a: Callable, b: Callable): return SOON.find(str(a.get_method())) < SOON.find(str(b.get_method())))
	_queue = soon + _queue.filter(func(f: Callable): return not str(f.get_method()) in SOON)


## (The loading screen: LoadVeil) How many of SOON are still to be drawn.
func soon_left() -> int:
	if _ending != null or _winding:
		return 0
	var names: Array = SOON + ["_beast_in"]
	var n := _queue.filter(func(f: Callable): return str(f.get_method()) in names).size()
	if _job >= 0 and _job_name in names:
		n += 1
	elif not _reveal.is_empty() and _now in names:
		n += 1
	return n


## (In play - no title, no loading screen) Not this frame: its next step waits its turn.
func _paced() -> bool:
	var sc := get_tree().current_scene
	if not sc is Cosmos or get_tree().root.has_node("LoadVeil"):
		return false
	var now := Time.get_ticks_msec()
	if now - int(get_meta("step_ms", 0)) < PLAY_EVERY:
		return true
	set_meta("step_ms", now)
	return false


var _winding := false


func _process(_delta: float) -> void:
	tick_loads()   # (the background loads: taken as they finish, the later ones asked for after the first)
	if _ending != null:
		for i in FREE_PER_FRAME:
			if (_ending as Array).is_empty():
				queue_free()
				return
			var n: Node = (_ending as Array).pop_back()
			if is_instance_valid(n):
				var tf := Time.get_ticks_usec()
				var info := str(n.name) + " " + str((n as MeshInstance3D).mesh) if _log and n is MeshInstance3D else ""
				n.free()
				if _log:
					print("CosmosWarm free %s: %.1f ms" % [info, (Time.get_ticks_usec() - tf) / 1000.0])
		return
	var pq: Array = get_meta("post_q", [])
	if not pq.is_empty():   # (the main thread's share of what was made: as many as fit in a few ms a frame - one a frame
		var tq := Time.get_ticks_usec()   # was 5 s of the title for the townspeople's clips alone)
		while not pq.is_empty() and Time.get_ticks_usec() - tq < 6000:
			var pf: Callable = pq.pop_front()
			if pf.is_valid():
				pf.call()
		return
	if _job >= 0:   # (one on a worker: its holder put in when it's done)
		if not WorkerThreadPool.is_task_completed(_job):
			return
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		if _log:
			print("CosmosWarm %s (worker): %.1f ms" % [_job_name, (Time.get_ticks_usec() - _job_t) / 1000.0])
		var held := _dest
		_dest = _vp
		var t0 := Time.get_ticks_usec()
		_vp.add_child(held)
		var t1 := Time.get_ticks_usec()
		var pq2: Array = get_meta("post_q", [])   # (what it left for the main thread: one a frame below - a town's people's clips mended
		pq2.append_array(_post)                   # all at once were a 47 ms frame at the title)
		set_meta("post_q", pq2)
		_post.clear()
		if _log:
			print("CosmosWarm %s put in: %.1f ms, then %.1f ms" % [_job_name, (t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
		for n in held.find_children("*", "GeometryInstance3D", true, false):
			if (n as Node3D).visible:
				(n as Node3D).visible = false
				_reveal.append(n)
		return
	if _winding:
		if _merge_task >= 0 and not WorkerThreadPool.is_task_completed(_merge_task):
			return
		Engine.set_meta("warm_built", true)
		_reveal.clear()
		_text_left = 0
		_ending = _vp.find_children("*", "GeometryInstance3D", true, false) if is_instance_valid(_vp) else []
		return
	if _text_left > 0 and is_instance_valid(_text_c):
		_text_c.queue_redraw()
	if _queue.is_empty() and _reveal.is_empty() and _text_left <= 0:
		Engine.set_meta("warm_built", true)   # (its builds on workers all taken: the game's scripts may load now - _game_scripts)
		_wait -= 1
		if _wait <= 0 and _preloads_in() and (Engine.has_meta("warm_gs_in") or OS.has_feature("web")):
			for n in _vp.find_children("*", "GeometryInstance3D", true, false):
				var mat: Material = (n as GeometryInstance3D).material_override
				if mat != null and not _kept.has(mat):
					_kept.append(mat)
			# (the labels themselves kept, hidden, for the run: their material is their own)
			var keep := Node3D.new()
			keep.name = "CosmosWarmKept"
			keep.visible = false
			get_tree().root.add_child.call_deferred(keep)
			for n in _vp.get_children():
				if n.has_meta("keep"):
					_vp.remove_child(n)
					keep.add_child(n)
			if not draw_only.is_empty():
				drawn = true
			_ending = _vp.find_children("*", "GeometryInstance3D", true, false)   # (let go a few a frame: all at once was a frame of 0.1 s)
		return
	var noise := Cosmos.noise_ready()
	if noise == null:
		return   # (most of them sample it)
	if not _reveal.is_empty():   # (what the last one drew: shown a few a frame - each first draw compiles its pipelines)
		for i in REVEAL_PER_FRAME:
			if _reveal.is_empty():
				break
			var g: Node = _reveal.pop_front()
			if is_instance_valid(g):
				g.visible = true
		return
	if _paced():
		return
	for i in PER_FRAME:
		if _queue.is_empty():
			break
		var before := {}
		for n in _vp.find_children("*", "GeometryInstance3D", true, false):
			before[n] = true
		var f: Callable = _queue.pop_front()
		_now = str(f.get_method())
		if str(f.get_method()) in ON_WORKER and not OS.has_feature("web"):
			_dest = Node3D.new()
			_job_name = str(f.get_method())
			_job_t = Time.get_ticks_usec()
			_job = WorkerThreadPool.add_task(f, true, "CosmosWarm " + _job_name)
			return
		var t0 := Time.get_ticks_usec()
		f.call()
		if _log:
			print("CosmosWarm %s: %.1f ms" % [f.get_method(), (Time.get_ticks_usec() - t0) / 1000.0])
		for n in _vp.find_children("*", "GeometryInstance3D", true, false):
			if not before.has(n) and (n as Node3D).visible:
				(n as Node3D).visible = false
				_reveal.append(n)


## The background loads all taken (or failed: not waited for).
## What's loaded in the background: PRELOAD, and the people's models (a town's, a
## hangar's crew - each a few MB: not loaded the moment you dock).
static func _preloads() -> Array:
	return _first() + _later()


## (A browser) Scripts and the scenes made of them, loaded on the main thread a thing a
## frame under the loading screen (load_direct) - not on a thread: there a script's load
## waits on the main thread step by step, and the HUD's (with all it uses) took ~30 s.
const DIRECT := ["res://scripts/sim/player_data.gd", "res://scripts/sim/missions.gd", "res://scenes/ui/hud.tscn", "res://scenes/ui/ship_menu.tscn", "res://scenes/ui/station_menu.tscn"] + MEGA


## (A browser) The next of DIRECT loaded now (a frame's work); false once all are in.
static func load_direct() -> bool:
	for path in DIRECT:
		if not _pre.has(path):
			_pre[path] = load(path)
			return true
	return false


static func _first() -> Array:
	var out: Array = PRELOAD.duplicate()
	if OS.has_feature("web"):
		out = out.filter(func(p): return not p in DIRECT)
	return out   # (the characters aren't files to load: Stage3D.warm makes them)


static func _later() -> Array:
	var out: Array = LATER.duplicate() if not OS.has_feature("web") else []
	return out


static func _ask(paths: Array) -> void:
	for path in paths:
		if ResourceLoader.exists(path) and not _pre.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(path)


## True when these are all loaded (in the cache); else they're asked for on a thread (if they weren't) - for what the
## game makes only once its scripts are in (the megaships: MEGA), never load()ed and compiled in a frame.
static func in_or_ask(paths: Array) -> bool:
	var all := true
	for path: String in paths:
		if not ResourceLoader.has_cached(path):
			all = false
	if not all:
		_ask(paths.filter(func(p): return not ResourceLoader.has_cached(p)))
	return all


## The loads under way taken as they finish, the later ones asked for once the first are
## in (the title, and the game a few times a second - CosmosWarm's node goes with the title).
## True when all are in.
static func tick_loads() -> bool:
	_game_scripts()
	var first := true
	for path in _first():
		if not _take(path):
			first = false
	if not first:
		return false
	if not _later_asked:
		_later_asked = true
		_ask(_later())
	if Engine.has_meta("warm_later_in"):
		return true
	var all := true
	var t0 := Time.get_ticks_usec()
	for path in _later():
		if Time.get_ticks_usec() - t0 > 2000:   # (a few taken a frame: each one done may finish on the main thread)
			return false
		if not _take(path):
			all = false
	if all:
		Engine.set_meta("warm_later_in", true)   # (all in: not looked over again each frame)
	return all


## GAME_SCRIPTS loaded - once the warm-up's builds on workers are all taken (Engine meta "warm_built": many scripts
## compiled while the creatures' meshes were made emptied them) - on the MAIN thread, a few a call (GS_BUDGET_US):
## loaded on loader threads, many at once beside the title's other loads, they crashed the game now and then at the
## title (a text resource parsed corrupt - "Error when trying to parse Variant" - then a native crash). True when all are in.
static func _game_scripts() -> bool:
	if OS.has_feature("web") or not Engine.has_meta("warm_built") or Engine.has_meta("warm_gs_in"):
		return true
	var i := int(Engine.get_meta("warm_gs_i", 0))
	# (one script at a time on a loader thread - the big ones compiled on the main thread were 50-150 ms frames; one at a
	# time, after the builds on workers, so they don't meet them: the old crash was many at once beside those)
	var cur: String = Engine.get_meta("warm_gs_cur", "")
	if cur != "":
		var task: int = Engine.get_meta("warm_gs_task", -1)
		if not WorkerThreadPool.is_task_completed(task):
			return false
		WorkerThreadPool.wait_for_task_completion(task)
		Engine.remove_meta("warm_gs_task")   # (collected: ProcArt's exit waits only for one under way)
		_pre[cur] = load(cur)   # (in the cache now: instant)
		Engine.set_meta("warm_gs_cur", "")
	while i < GAME_SCRIPTS.size():
		var path: String = GAME_SCRIPTS[i]
		i += 1
		if _pre.has(path) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.has_cached(path) or ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_pre[path] = load(path)
			continue
		Engine.set_meta("warm_gs_cur", path)
		Engine.set_meta("warm_gs_task", WorkerThreadPool.add_task(func(): load(path), false, "game script"))   # (low priority: a long job - urgent ones (shader compiles) keep a thread)
		break
	Engine.set_meta("warm_gs_i", i)
	if i >= GAME_SCRIPTS.size() and Engine.get_meta("warm_gs_cur", "") == "":
		Engine.set_meta("warm_gs_in", true)
		return true
	return false


const GS_BUDGET_US := 4000   # (GAME_SCRIPTS: a frame's share of their loading)


## (One path) Loaded (now kept in _pre) - or not being loaded at all.
static func _take(path: String) -> bool:
	if _pre.has(path) or not ResourceLoader.exists(path):
		return true
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		ResourceLoader.THREAD_LOAD_LOADED:
			_pre[path] = ResourceLoader.load_threaded_get(path)
	return true


## (Cosmos._build waits on it, a frame at a time) The background loads all in: a load()
## of one still loading stops the frame till it's done - in a browser, a second or more.
static func loads_done() -> bool:
	tick_loads()
	if not _game_scripts():   # (the game's scripts too, once asked for: under the veil, not compiled in a frame of play)
		return false
	for path in _first():
		if not _take(path):
			return false
	return true


func _preloads_in() -> bool:
	return tick_loads()


func _put(mesh: Mesh, mat: Material, at := Vector3.ZERO, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dest.add_child(mi)
	return mi


## `mesh` in the morphing levels' vertex layout (LodMorph: CUSTOM2, CUSTOM3 - zero here,
## a level of detail too), its node bound as LodDriver binds the big models' (their
## instance uniforms).
func _morph_put(mesh: Mesh, mat: Material, at: Vector3, shadow := true) -> MeshInstance3D:
	var a := mesh.surface_get_arrays(0)
	var nv := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var z := PackedByteArray()
	z.resize(nv * 8)
	a[Mesh.ARRAY_CUSTOM2] = z
	a[Mesh.ARRAY_CUSTOM3] = z
	var fmt := LodMorph.FMT
	if a[Mesh.ARRAY_CUSTOM0] != null:
		fmt |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var lods := {}
	if a[Mesh.ARRAY_INDEX] != null and (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() >= 6:
		lods[0.001] = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(0, 3)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, fmt)
	var mi := _put(m, mat, at, shadow)
	LodDriver.bind(mi)
	return mi


func _shader(path: String) -> ShaderMaterial:
	load("res://scripts/world/looks/surface_tex.gd").ensure()
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	return m


func _sky() -> void:
	var sm := _shader("res://shaders/world/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true      # (as Cosmos: the bloom's shaders compiled here)
	env.adjustment_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	_dest.add_child(we)


func _terrain() -> void:
	# (a patch's mesh as the planets make them: vertices, normals, UVs, an index)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(-1, -1, 0), Vector3(1, 1, 0), Vector3(1, -1, 0)]:
		st.set_normal(Vector3.BACK)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(v)
	st.index()
	var mi := _put(st.commit(), _shader("res://shaders/world/terrain.gdshader"), Vector3.ZERO, true)   # (the carved ground's chunks)
	mi.set_instance_shader_parameter("patch_info", Vector4(0, 0, 1000, 0))
	# (and with the geomorph's channels - CosmosPlanet.MORPH_FMT: a layout of its own)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, 1, 0), Vector3(1, -1, 0)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)])
	var c0 := PackedFloat32Array()
	c0.resize(12)
	var c1 := PackedFloat32Array()
	c1.resize(12)
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_CUSTOM1] = c1
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var pm := ArrayMesh.new()
	pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, CosmosPlanet.MORPH_FMT)
	var pmi := _put(pm, _shader("res://shaders/world/terrain.gdshader"), Vector3(0.5, 0, 0), true)
	pmi.set_instance_shader_parameter("patch_info", Vector4(0, 0, 1000, 0))


## The caves' (CaveLook): the rock (a chunk's layout: vertices, normals, UVs, an index), the dripstone and the
## crystals instanced, a lake's surface, a skylight's beam.
func _caves() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(-1, -1, 0), Vector3(1, 1, 0), Vector3(1, -1, 0)]:
		st.set_normal(Vector3.BACK)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(v)
	st.index()
	var noise := Cosmos.noise_ready()
	_put(st.commit(), CaveLook.rock_material("karst", 1.0, noise), Vector3(-0.5, 0, 0))
	var ms := CaveLook.meshes()
	var mats := [CaveLook.drip_material("karst", 1.0, noise), CaveLook.gem_material(1.0, noise)]
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ms["cone"] if k == 0 else ms["gem"]
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.3), Vector3(k * 0.4, 0, 0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mats[k]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dest.add_child(mmi)
	var gw: Array = load("res://scripts/world/looks/glowworm_look.gd").materials()   # (the Labyrinth cavern's glow-worms: as MultiMeshes)
	for k in gw.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ms["gem"]
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.2), Vector3(-0.4 - k * 0.3, 0, 0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = gw[k]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dest.add_child(mmi)
	var wm := CaveLook.water_material("water")
	wm.set_shader_parameter("noise_tex", noise)
	_put(CaveLook.lake_mesh(0.5), wm, Vector3(0, -0.5, 0))
	var sm := CaveLook.shaft_material()
	sm.set_shader_parameter("noise_tex", noise)
	_put(CaveLook.shaft_mesh(0.3, 1.0), sm, Vector3(0.5, 0.5, 0))
	var rope := ImmediateMesh.new()   # (Ariadne's thread in the Labyrinth: its rope's gold - LabyrinthWalk, its layout: vertices, normals)
	rope.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(0, 0, 0), Vector3(0.1, 0.1, 0), Vector3(0.1, 0, 0)]:
		rope.surface_set_normal(Vector3.BACK)
		rope.surface_add_vertex(v)
	rope.surface_end()
	_put(rope, load("res://scripts/world/life/labyrinth_walk.gd").thread_material(), Vector3(0.3, -0.3, 0))


func _water() -> void:
	_put(CosmosPlanet.unit_sphere(64, 32), _shader("res://shaders/world/water.gdshader"), Vector3(-1, 0, 0))
	# (a sea world's water - CosmosWaters: the far sphere, the near grid, a lake's, a river's - each its mesh's own layout)
	var L := {}
	_put(CosmosPlanet.unit_sphere(64, 32), CosmosWaters.sea_material(L, 1.0), Vector3(-1, 0.5, 0))
	_put(CosmosWaters.near_mesh(), CosmosWaters.material(L, 1), Vector3(-1, -0.5, 0))
	var wm := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	arr[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	wm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr.duplicate())   # (a lake's)
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ONE, Vector2.RIGHT])
	var rm := ArrayMesh.new()
	rm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)   # (a river's)
	_put(wm, CosmosWaters.material(L, 2), Vector3(-1.5, 0, 0))
	_put(rm, CosmosWaters.material(L, 3), Vector3(-1.5, 0.5, 0))


func _atmosphere() -> void:
	_put(CosmosPlanet.unit_sphere(64, 32), _shader("res://shaders/world/atmosphere.gdshader"), Vector3(1, 0, 0))


func _clouds() -> void:
	_put(CosmosPlanet.unit_sphere(128, 64), _shader("res://shaders/world/clouds.gdshader"), Vector3(0, 1, 0))
	_put(CosmosPlanet.unit_sphere(128, 64), _shader("res://shaders/world/clouds_volume.gdshader"), Vector3(0, 1, 0))


func _weather() -> void:   # (the rain, the snow, the ash, a bolt of lightning: their particles' and looks' shaders)
	for k in CosmosWeatherFx.KINDS:
		var gp := CosmosWeatherFx.make_particles(k)
		gp.amount = 8
		gp.position = Vector3(0, 0, 2)
		gp.emitting = true
		_dest.add_child(gp)
	_put(QuadMesh.new(), CosmosWeatherFx.bolt_mat(), Vector3(0.5, 0.5, 0))
	_put(QuadMesh.new(), _shader("res://shaders/world/rain_veil.gdshader"), Vector3(-0.5, 0.5, 0))


func _storms() -> void:
	CosmosStorms.warm_into(_dest)   # (a twister's funnel and what it carries, a solar storm's sky, stream and static)


func _gas() -> void:
	_put(CosmosPlanet.unit_sphere(128, 64), _shader("res://shaders/world/gas_giant.gdshader"), Vector3(0, -1, 0))


func _ring() -> void:
	_put(QuadMesh.new(), _shader("res://shaders/world/ring.gdshader"), Vector3(1, 1, 0))


func _star() -> void:
	_put(CosmosPlanet.unit_sphere(64, 32), _shader("res://shaders/world/star.gdshader"), Vector3(-1, 1, 0))


func _glow() -> void:
	if not _script_in("res://scripts/world/looks/pirate_camp_look.gd", _glow):
		return
	_put(QuadMesh.new(), _shader("res://shaders/world/glow.gdshader"), Vector3(1, -1, 0))
	_put(QuadMesh.new(), _shader("res://shaders/world/star_corona.gdshader"), Vector3(1, -1, 1))
	var _fire: Node3D = load("res://scripts/world/looks/pirate_camp_look.gd").fire_fx()   # (a camp fire's particles)
	_fire.position = Vector3(0, -1, 0)
	_dest.add_child(_fire)


## A step's script compiled on a thread first (a load() in the step froze the title 100+ ms for it): false while it's
## coming - the step put back at the queue's end (`next`: its front), to be asked again.
func _script_in(path: String, step: Callable, next := false) -> bool:
	var ls := ResourceLoader.load_threaded_get_status(path)
	var key := "tries_" + path.md5_text()
	if (ls == ResourceLoader.THREAD_LOAD_IN_PROGRESS or (ls == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE and not ResourceLoader.has_cached(path))) \
			and int(get_meta(key, 0)) < 900:
		set_meta(key, int(get_meta(key, 0)) + 1)
		_ask([path])
		if next:
			_queue.push_front(step)
		else:
			_queue.append(step)
		return false
	return true


## The ECurve materials' two shaders (the biggest of all: ~80 ms each on the main thread, wherever they're made from) -
## first, one a frame, while the starting screen's still up.
func _ec_shader() -> void:
	_ec_one("res://shaders/world/ecurve/ec_material.gdshader")


func _ec_glass() -> void:
	_ec_one("res://shaders/world/ecurve/ec_glass.gdshader")


func _ec_one(path: String) -> void:
	var m := ShaderMaterial.new()   # (put on a material: only then is it made)
	m.shader = load(path)
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	_kept.append(m)


## The spells' looks (spell_caster.gd: spell_look.gd) - a lightning arc's ribbon, the Aegis Dome - as they're drawn,
## their per-instance fade set.
func _spells() -> void:
	var lp := "res://scripts/world/looks/spell_look.gd"
	if not _script_in(lp, _spells):
		return
	var look: GDScript = load(lp)
	var rng := RandomNumberGenerator.new()
	var arc := _put(look.arc_mesh(Vector3(-1, 0, 0), Vector3(1, 0.2, 0), Vector3(0, 0, 6), rng), look.arc_mat(look.ARC_TINT), Vector3(0, 0.5, 0))
	arc.set_instance_shader_parameter("fade", 1.0)
	var dome := _put(look.dome_mesh(), look.dome_mat(), Vector3(0, -0.5, 0))
	dome.set_instance_shader_parameter("fade", 1.0)


## The hyperdrive's: its tunnel (HyperTunnel - drawn in a world of its own, its shader
## made here) and a trader's jump flash (an instance uniform each).
func _jump() -> void:
	_put(QuadMesh.new(), _shader("res://shaders/world/hyper_tunnel.gdshader"), Vector3(-1, -1, 0))
	_put(QuadMesh.new(), _shader("res://shaders/world/jump_flash.gdshader"), Vector3(1, -1, 0)).set_instance_shader_parameter("k", 0.5)


func _engine() -> void:
	if not _script_in("res://scripts/world/life/shock_grenade.gd", _engine):
		return
	var m := _shader("res://shaders/world/engine.gdshader")
	_put(QuadMesh.new(), m, Vector3(0.5, 0.5, 0)).set_instance_shader_parameter("level", 1.0)
	var m2 := _shader("res://shaders/world/engine.gdshader")
	m2.set_shader_parameter("glow", false)
	_put(CylinderMesh.new(), m2, Vector3(-0.5, 0.5, 0)).set_instance_shader_parameter("level", 1.0)
	var arc := ImmediateMesh.new()   # (the shock grenades' arcs: vertex-coloured, added - shock_grenade.gd)
	arc.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(0, 0, 0), Vector3(0.1, 0, 0), Vector3(0, 0.1, 0)]:
		arc.surface_set_color(Color(0.8, 0.9, 1.0))
		arc.surface_add_vertex(v)
	arc.surface_end()
	_put(arc, load("res://scripts/world/life/shock_grenade.gd").arc_material(), Vector3(0.5, -0.5, 0))


## The particle effects' materials (Fx: data/effects.json), as their emitters draw them
## (a shader a frame).
func _fx() -> void:
	Fx.warm_into(_dest, "add")


func _fx_smoke() -> void:
	Fx.warm_into(_dest, "smoke")


func _fx_debris() -> void:
	Fx.warm_into(_dest, "debris")


func _rocks() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	MMC.prep(mm)
	mm.mesh = CosmosRocks._rock_mesh(1)[0]
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.3), Vector3(0.5, -0.5, 0)))
	mm.set_instance_custom_data(0, Color(0.3, 0.6, 0.2, 0.7))
	MMC.white(mm)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _shader("res://shaders/world/rock.gdshader")
	_dest.add_child(mmi)


func _deposit() -> void:
	var ms := CosmosDeposits.meshes()
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = ms[k]
		mi.material_override = CosmosDeposits._mat
		CosmosDeposits._mat.set_shader_parameter("noise_tex", Cosmos.noise_ready())
		_dest.add_child(mi)
		mi.position = Vector3(-0.6 + k * 1.2, -0.3, 0)
		mi.scale = Vector3.ONE * 0.4


func _minoan() -> void:
	# The empires' look (EmpireKit): the hulls', the insides', a station's - on a mesh of its own
	# kind (the Mesher's: colours and UVs in its vertices) - the windows, the hologram, the pads' shutters.
	var m := EmpireKit.Mesher.new()
	m.boxat(Vector3.ONE * 0.5, Vector3.ZERO, EmpireKit.MAIN)
	m.disc(Vector3(0, 0.26, 0), Vector3.UP, Vector3.FORWARD, 0.2, EmpireKit.ROUNDEL, 8)
	m.panel(Vector3(0, 0, 0.26), Vector3(0.2, 0, 0), Vector3(0, -0.2, 0), EmpireKit.FRIEZE, Vector3(0, 0, 1), 0.1)
	var mesh := m.commit()
	_put(mesh, EmpireKit.mat("hull"), Vector3(-0.6, 0.4, 0), true)
	_put(mesh, EmpireKit.cut_mat(EmpireKit.mat("hull")), Vector3(-0.3, 0.4, 0.3), true)   # (a trader's hull with its doorway: CosmosNpcInterior)
	_put(mesh, EmpireKit.mat("inside"), Vector3(0.6, 0.4, 0))
	_put(mesh, EmpireKit.mat("station"), Vector3(0, 0.4, -0.5), true)
	# (the big models' morphing levels of detail - LodMorph: another vertex layout)
	_morph_put(mesh, EmpireKit.mat("hull"), Vector3(-0.6, 0.1, 0))
	_morph_put(mesh, EmpireKit.cut_mat(EmpireKit.mat("hull")), Vector3(-0.3, 0.1, 0.3))
	_morph_put(mesh, EmpireKit.mat("station"), Vector3(0, 0.1, -0.5))
	_put(mesh, EmpireKit.glass(), Vector3(-0.6, -0.4, 0))
	_put(mesh, EmpireKit.canopy(), Vector3(-0.3, -0.4, 0.3))   # (the ships' canopies: clear coat, rim)
	_put(BoxMesh.new(), EmpireKit.zone_mat(EmpireKit.STEEL), Vector3(0.6, -0.4, 0))
	_put(SphereMesh.new(), EmpireKit.holo(), Vector3(0, 0, 0.5))
	for mat in [EmpireKit.zone_mat(EmpireKit.IRON, "station"), CosmosStation._mat(Color(1, 0.6, 0.25), 0.0, 0.5, Color(1, 0.6, 0.25) * 3.0), EmpireKit.mat("inside")]:
		var mm := MultiMesh.new()   # (the shutters: instances of a box; the hold's crates: of the Mesher's)
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new() if mat != EmpireKit.mat("inside") else mesh
		mm.instance_count = 2
		mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.2), Vector3(-0.3, -0.8, 0)))
		mm.set_instance_transform(1, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.2), Vector3(0.3, -0.8, 0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		_dest.add_child(mmi)


func _ecurve() -> void:
	# ECurve objects (design §5.3): the one shader their meshes wear (ec_material - each face's material a row of the
	# table texture) and its see-through family, on the mesher's own vertex layout (CUSTOM0: the material's row; LODs).
	var K: Script = load("res://scripts/world/ecurve/ec_kit.gd")
	var MAT: Script = load("res://scripts/world/ecurve/ec_materials.gd")
	var MESHER: Script = load("res://scripts/world/ecurve/ec_mesher.gd")
	var o: Dictionary = K.box("warm", Vector3.ONE * 0.5, Transform3D.IDENTITY, {"round": 0.08, "level": 1, "mats": PackedStringArray(["empire.main"])})
	var mesh: ArrayMesh = MESHER.to_mesh(MESHER.mesh_object(o)["surfaces"])
	_put(mesh, MAT.palette_mat("minoa", "hull"), Vector3(-0.3, 0.7, 0), true)
	_put(mesh, MAT.palette_mat("minoa", "glass"), Vector3(0.3, 0.7, 0))
	_put(mesh, MAT.palette_mat("pirates", "hull"), Vector3(0.0, 0.7, 0.3))   # (the pirate camps' props - pirate_camp_look.gd - wear it)
	ShipInteriorLook.lift_gate_made(2.0, 1.05)   # (a cage with rounds: the mesher's first-use set-up here, not in the ship's build)
	ShipInteriorLook.lift_platform_made(2.0, 2.0, 1.0)
	CosmosStation.gun_meshes()   # (the stations' guns: kept for the run - else the first station's finish made them, 280 ms in a loading frame)


func _flora() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var m := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, CosmosFlora._crystal(rng, Color.CYAN))
	mm.mesh = m
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.4), Vector3(-0.5, -0.5, 0.5)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/world/flora.gdshader")
	mmi.material_override = mat
	_dest.add_child(mmi)
	# (the trees' own shader - their leaf cards cut into leaves - and their vertex layout: UV2)
	var lm := ArrayMesh.new()
	lm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, CosmosFlora.warm_arrays())
	var lmi := MeshInstance3D.new()
	lmi.mesh = lm
	var lmat := ShaderMaterial.new()
	lmat.shader = load("res://shaders/world/leaf_flora.gdshader")
	lmi.material_override = lmat
	lmi.scale = Vector3.ONE * 0.4
	lmi.position = Vector3(0.5, -0.5, 0.5)
	_dest.add_child(lmi)
	# (the trees' and shrubs' levels of detail: a MultiMesh with custom data - each plant's size and
	# reach - and the impostor's cards, from its atlas: FloraLods)
	var im := MultiMesh.new()
	im.transform_format = MultiMesh.TRANSFORM_3D
	im.use_custom_data = true
	MMC.prep(im)
	im.mesh = FloraLods.impostor_mesh()
	im.instance_count = 1
	im.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.4), Vector3(0.5, -0.5, -0.5)))
	im.set_instance_custom_data(0, Color(0.01, 1000.0, 0.6, 0.0))
	MMC.white(im)
	var imi := MultiMeshInstance3D.new()
	imi.multimesh = im
	imi.material_override = lmat
	_dest.add_child(imi)
	for caster: String in ["leaf_cast", "crown_cast"]:   # (their shadows' casters)
		var cmi := lmi.duplicate() as MeshInstance3D
		var cmat := ShaderMaterial.new()
		cmat.shader = load("res://shaders/world/%s.gdshader" % caster)
		cmi.material_override = cmat
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_dest.add_child(cmi)
	# (the trees' level meshes: their parts' anchors and timings in CUSTOM0 - another vertex layout)
	var oa := CosmosFlora.warm_arrays()
	var ocu := PackedFloat32Array()
	ocu.resize((oa[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4)
	oa[Mesh.ARRAY_CUSTOM0] = ocu
	oa[Mesh.ARRAY_CUSTOM1] = ocu
	var om := ArrayMesh.new()
	om.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, oa, [], {}, FloraLods.FMT)
	var omm := MultiMesh.new()
	omm.transform_format = MultiMesh.TRANSFORM_3D
	omm.use_custom_data = true
	MMC.prep(omm)
	omm.mesh = om
	omm.instance_count = 1
	omm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.4), Vector3(-0.5, 0.5, 0.5)))
	omm.set_instance_custom_data(0, Color(1.0, 1000.0, 0.0, 0.0))
	MMC.white(omm)
	var ommi := MultiMeshInstance3D.new()
	ommi.multimesh = omm
	ommi.material_override = lmat
	ommi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_dest.add_child(ommi)


func _veins() -> void:
	# (a scanned vein's hologram: its skin and its wire cage - triangles and lines)
	var mi := MeshInstance3D.new()
	mi.mesh = CosmosVeins.holo_mesh([{"pts": [Vector3(-1, 0, 0), Vector3(0, 0.3, 0), Vector3(1, 0, 0)], "r": 0.3, "col": Color(1, 0.6, 0.2, 1.0)}])
	var mats := CosmosVeins.holo_mats()
	mi.set_surface_override_material(0, mats[0])
	mi.set_surface_override_material(1, mats[1])
	_dest.add_child(mi)


func _underwater() -> void:
	# (under a sea: the full-screen look, its specks, the plants' and animals' shaders)
	CosmosUnderwater.warm(_dest)


func _hulls() -> void:
	# The stations' and ships' plain materials: lit, metal, glowing, shadowed.
	_put(BoxMesh.new(), CosmosStation._mat(Color(0.6, 0.6, 0.65), 0.55, 0.45), Vector3(-0.5, -0.5, 0), true)
	_put(BoxMesh.new(), CosmosStation._mat(Color(1, 0.8, 0.5), 0.0, 0.5, Color(1, 0.8, 0.5) * 3.0), Vector3(0, 0.5, 0), true)
	_put(TorusMesh.new(), CosmosStation._mat(Color(0.5, 0.5, 0.55), 0.7, 0.4), Vector3(0, -0.5, 0), true)
	# A space monster's (monster.gdshader: its sway in CUSTOM0; its levels morphing - LodMorph).
	var mm := ShaderMaterial.new()
	mm.shader = CosmosMonster.SHADER
	# (a scrap of a body with the real thing's channels - colour, UV, CUSTOM0 - and each kind of surface on it)
	_morph_put(CosmosMonster.warm_mesh(), mm, Vector3(0.5, -0.5, 0))
	# A sky whale's (sky_whale.gdshader: its sway and lights in CUSTOM0 - the same vertex format), and a gas
	# giant's air seen from inside it (gas_inside.gdshader: the volume, reading the depth).
	var wm := SkyWhaleLook.Mesher.new()   # (a ball made as a whale is: its vertex format)
	wm.sway(3, 0.0, 1.0, 0.0, 0.1)
	wm.ball(Vector3.ZERO, 0.4, Color(0.2, 0.3, 0.4), 1.0)
	_put(SkyWhaleLook.mesh_of(wm.arrays()), SkyWhaleLook.material({}), Vector3(0.5, 0.5, 0), true)
	var air := SphereMesh.new()
	air.radial_segments = 16
	air.rings = 8
	_put(air, GasSkyLook.material({}, 1.0, null), Vector3(-0.5, 0.5, 0))
	# Its lightning (gas_lightning.gdshader: a bolt's ribbons, NORMAL / UV / UV2 - the same vertex format).
	_put(GasLightningLook.mesh_of(GasLightningLook.build(1, {"kind": "strike"})["arrays"]), GasLightningLook.material(), Vector3(0.0, 0.5, 0))
	# Arachne's shadow and the lit cloud behind it (arachne.gdshader, arachne_glow.gdshader: a scrap of its mesh - a
	# thread and an eye, its vertex format - a card, and her spit's).
	var am := ArachneLook.Mesher.new()
	am.eye(Vector3.ZERO, 0.2)
	am.thread([Vector2(-0.4, 0.0), Vector2(0.4, 0.1)], 0.05)
	var ami := _put(ArachneLook.mesh_of(am.arrays()), ArachneLook.material(null), Vector3(0.0, -0.5, 0))
	ami.set_instance_shader_parameter("shadow", 1.0)
	ami.set_instance_shader_parameter("eyes", 1.0)
	var glow := _put(QuadMesh.new(), ArachneLook.glow_material(null), Vector3(0.0, -0.5, -0.2))
	glow.set_instance_shader_parameter("flash", 1.0)
	var acid := _put(QuadMesh.new(), ArachneLook.acid_material(null), Vector3(0.6, -0.5, -0.1))
	acid.set_instance_shader_parameter("amount", 1.0)
	# The dust under a farm's hover vehicles (hover_ride.gd: its particles).
	var hd: GPUParticles3D = (load("res://scripts/world/life/hover_ride.gd") as GDScript).call("make", {})
	_put(QuadMesh.new(), hd.draw_pass_1.surface_get_material(0), Vector3(0.6, 0.0, -1.5)).add_child(hd)
	# A station port's hover loader (its meshes made now - shared - in the hulls' material; its plumes' additive light),
	# the containers it carries and the port's warehouse (their meshes made now too), the crates carried by hand.
	var ld: Dictionary = (load("res://scripts/world/station/hangar_loader.gd") as GDScript).call("look_of", "")
	_put(ld["body"], EmpireKit.mat("hull", "minoa"), Vector3(0.0, 0.0, -1.5))
	_put(ld["plumes"], (load("res://scripts/world/looks/loader_look.gd") as GDScript).call("plume_mat"), Vector3(0.3, 0.0, -1.5))
	_put((load("res://scripts/world/looks/container_look.gd") as GDScript).call("mesh_of", 0), EmpireKit.mat("hull", "minoa"), Vector3(-0.6, 0.0, -1.5))
	(load("res://scripts/world/looks/warehouse_look.gd") as GDScript).call("build", 0, {})
	_put(EmpireKit.crate_mesh(false), EmpireKit.mat("hull", "minoa"), Vector3(0.6, 0.0, -1.5))


## The people the warm-up draws (_walker, _pirate, _citizen): their merged meshes made on a worker
## (CosmosModels.premerge) while the rest is drawn - kept by _premerged, so apply() finds them made.
const PEOPLE := [["player", []], ["player", ["gear:rifle"]], ["pirate", []], ["pirate", ["bone:gun"]], ["minoan", ["MIN_Bow", "MIN_Axe"]], ["minoan", ["MIN_Rifle", "MIN_Axe"]],
	["minoan", ["MIN_Rifle", "MIN_Bow"]], ["minoan", ["MIN_Rifle", "MIN_Bow", "MIN_Axe"]], ["guard", []], ["guard", ["MIN_Rifle", "MIN_Bow", "MIN_Axe"]],
	["athenian", []], ["athenian", ["MIN_Rifle", "MIN_Bow", "MIN_Axe"]], ["spartan", []], ["spartan", ["MIN_Rifle", "MIN_Bow", "MIN_Axe"]], ["mycenaean", []], ["mycenaean", ["MIN_Rifle", "MIN_Bow", "MIN_Axe"]], ["ionian", []], ["ionian", ["MIN_Rifle", "MIN_Bow", "MIN_Axe"]], ["cycladic", []], ["cycladic", ["MIN_Rifle", "MIN_Bow", "MIN_Axe"]], ["kilon", []], ["skeleton", []], ["demon", []], ["minotaur", []]]
var _merge_task := -1
var _merge_jobs: Array = []     # [id, PackedScene, hide]
var _merged: Array = []         # their meshes (the worker's)


func _premerge() -> void:
	# (a person a frame: all at once were 200 ms of the title)
	var at := int(get_meta("pm_at", 0))
	if at < PEOPLE.size():
		set_meta("pm_at", at + 1)
		_queue.push_front(_premerge)
	for v in PEOPLE.slice(at, at + 1):
		if not Stage3D.has_model(v[0]):
			continue
		var names: Array = (Stage3D.info(v[0]).get("materials", {}) as Dictionary).keys() + CosmosModels.gear_materials(v[0])   # (read here, on the main thread; its weapons' too - assets
		# of their own, left out of this, no variant was ever the one asked for: the first of each people in a town was a 60 ms stutter)
		var hh: Array = (v[1] as Array).filter(func(x): return str(x).begins_with("bone:") or str(x).begins_with("gear:") or names.any(func(nm): return str(nm).begins_with(str(x))))   # (a bone's parts: a kit's pirate)
		_merge_jobs.append([v[0], Stage3D._scene(v[0]), hh])
	if at < PEOPLE.size():
		return
	_merged.resize(_merge_jobs.size())
	var jobs := _merge_jobs
	var got := _merged
	_merge_task = WorkerThreadPool.add_task(func():
		for i in jobs.size():
			got[i] = CosmosModels.premerge(jobs[i][1], jobs[i][0], jobs[i][2]), false, "CosmosWarm: the people's meshes")


## The animals with models of their own: their meshes started on the workers...
static func _beast_looks() -> Array:
	return [CosmosDragonfly, CosmosAeromanta, CosmosFox, CosmosMammoth] + CosmosCreature.RIGGED.values().map(func(p): return load(p))


func _beasts() -> void:
	for dino: String in CosmosCreature.RIGGED.values():
		if not _take(dino):
			_queue.push_front(_beasts)
			return   # (looked at again next frame)
	for b in _beast_looks():
		b.start()


## ...and (before _creature) made - looked at a frame at a time: _creature runs on a worker, where waiting for them could
## stand in their own way (a pool with one thread for slow work never got to them).
func _beasts_made() -> void:
	if _beast_looks().any(func(b): return not b.is_ready()):
		_queue.push_front(_beasts_made)
		return
	for b in _beast_looks():   # (each one's mesh put on the graphics card in a frame of its own: all at once, 80 MB in 90 ms)
		_queue.push_front(_beast_in.bind(b))


func _beast_in(b: GDScript) -> void:
	b.mesh()


## (Before _walker) The worker's meshes kept - waited for a frame at a time.
func _premerged() -> void:
	if _merge_task < 0:
		return
	if not WorkerThreadPool.is_task_completed(_merge_task):
		_queue.push_front(_premerged)
		return
	WorkerThreadPool.wait_for_task_completion(_merge_task)
	_merge_task = -1
	for i in _merge_jobs.size():
		CosmosModels.keep(_merge_jobs[i][0], _merged[i], _merge_jobs[i][2])


func _exit_tree() -> void:
	if current == self:
		current = null
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		if is_instance_valid(_dest) and _dest != _vp and not _dest.is_inside_tree():
			_dest.free()   # (its holder, never put in)
	if _merge_task >= 0:   # (worker tasks always waited for)
		WorkerThreadPool.wait_for_task_completion(_merge_task)
		_merge_task = -1
	load("res://scripts/world/models/equip_rig.gd").finish(false)   # (the equipment's looks: EquipRig.warm - taken if done, never waited
	# for here: the game takes them when it's done - EquipRig.look_of - and the quit waits for it, Settings)


func _walker() -> void:
	load("res://scripts/world/looks/pirate_camp_look.gd").warm()   # (the pirate camps' pieces, on one worker)
	load("res://scripts/world/models/props_ec.gd").warm()   # (props_ec on: the props' cages the game would make in a frame, on workers now)
	# The automaton on foot (its cel shaders, skinned, in this lighting).
	if not Stage3D.has_model("player"):
		return
	var model: Node3D = Stage3D._scene("player").instantiate()
	model.scale = Vector3.ONE * 0.5
	_dest.add_child(model)
	CosmosModels.apply(model, "player")   # (the merged mesh made now, its shaders compiled)
	load("res://scripts/world/models/equip_rig.gd").warm(model)   # (its equipment: a helmet, a shield's field - and every piece's look on a worker)
	for f: Callable in Stage3D.smooth_steps(model.find_child("AnimationPlayer", true, false), "player"): _on_main(f)
	# (its landing dust, its jet's heat haze; a port's glass, seen from both sides)
	_put(CosmosWalker.puff_mesh(), CosmosWalker.shimmer_mat(), Vector3(0.3, 0.2, 0.4))
	_put(QuadMesh.new(), CosmosHangar._glass_mat(), Vector3(0.0, -0.2, 0.4))
	_put(CylinderMesh.new(), CosmosWalker._flame_mat(), Vector3(0.0, 0.3, 0.4))   # (the boots' jet thrusters: their flames)
	_put(CosmosWalker.shield_mesh(), CosmosWalker.shield_mat(), Vector3(0.3, 0.3, 0.4))   # (the automaton's shield: its bubble on a hit)
	_put(BoxMesh.new(), LiveEditor.box_material(), Vector3(0.0, -0.5, 0.4))   # (the Live Editor's lines: what's picked)
	_put(BoxMesh.new(), SelectOutline.material(), Vector3(-0.6, -0.5, 0.4))   # (the outline round what's picked)
	var ct: GDScript = load("res://scripts/world/live/tabs/collision_tab.gd")
	for through in [false, true]:   # (the Collision tab's lines: solids, seen through walls or not)
		_put(BoxMesh.new(), ct._material(through), Vector3(0.6, -0.5, 0.4))


func _creature() -> void:
	# The animals' kit (CreatureLook): its coat shader on a mesh made as its own are (CreatureMesh: colours, the
	# resting place a vertex - the same vertex format, so the same pipeline).
	var m := _shader("res://shaders/world/creature.gdshader")
	var kit := CreatureMesh.Bin.new()
	kit.add(CreatureMesh.shape("ball:14"), Transform3D.IDENTITY)
	_put(kit.mesh(), m, Vector3(0.3, -0.3, 0.5), true)
	var skin := CreatureMesh.Bin.new()   # (and as its body's pieces are: the way its skin faces with them - CUSTOM1)
	skin.add(CreatureMesh.shape("ball:14"), Transform3D.IDENTITY)
	skin.set_meta("face", skin.rest.duplicate())
	_put(skin.mesh(), m, Vector3(0.3, -0.5, 0.5), true)
	# The dragonfly's own model (CosmosDragonfly): its body and glassy wings (two shaders), the shared mesh made now.
	var dm := CosmosDragonfly.materials(Color(0.2, 0.45, 0.7), Color(0.6, 0.85, 0.9))
	var df := _put(CosmosDragonfly.mesh(), null, Vector3(-0.3, -0.3, 0.5), true)
	df.set_surface_override_material(0, dm[0])
	df.set_surface_override_material(1, dm[1])
	# The aeromanta's own model (CosmosAeromanta): its skin and wave shader, the shared mesh made now.
	_put(CosmosAeromanta.mesh(), CosmosAeromanta.material(Color(0.2, 0.35, 0.6), Color(0.85, 0.9, 1.0)), Vector3(0.0, -0.4, 0.6), true)
	# The red fox's own model (CosmosFox): its fur shader on a skinned mesh, the shared mesh made now.
	var fox_sk := CosmosFox.skeleton()
	fox_sk.position = Vector3(-0.6, -0.6, 0.5)
	fox_sk.scale = Vector3.ONE * 0.5
	_dest.add_child(fox_sk)
	var fox := MeshInstance3D.new()
	fox.mesh = CosmosFox.mesh()
	fox.skin = CosmosFox.skin()
	fox.material_override = CosmosFox.material(Color(0.85, 0.42, 0.15), Color(0.95, 0.92, 0.88))
	fox_sk.add_child(fox)
	fox.skeleton = NodePath("..")
	# The mushroom mammoth's own model (CosmosMammoth): its skin-and-fungus shader on a skinned mesh, the shared mesh made now.
	var mam_sk := CosmosMammoth.skeleton()
	mam_sk.position = Vector3(0.6, -0.6, 0.4)
	mam_sk.scale = Vector3.ONE * 0.3
	_dest.add_child(mam_sk)
	var mam := MeshInstance3D.new()
	mam.mesh = CosmosMammoth.mesh()
	mam.skin = CosmosMammoth.skin()
	mam.material_override = CosmosMammoth.material(Color(0.45, 0.4, 0.38), Color(0.75, 0.2, 0.15))
	mam_sk.add_child(mam)
	mam.skeleton = NodePath("..")


func _dinos() -> void:
	# The dinosaurs' own models (cosmos_triceratops.gd, cosmos_trex.gd): the ECurve materials' rest shader on skinned
	# meshes, the shared meshes made now.
	var dn := 0
	for dino: String in CosmosCreature.RIGGED.values():
		var ds: GDScript = load(dino)
		var d_sk: Skeleton3D = ds.skeleton()
		d_sk.position = Vector3(-0.2 + 0.5 * dn, -0.6, 0.8)
		d_sk.scale = Vector3.ONE * 0.06
		_dest.add_child(d_sk)
		var d_mi := MeshInstance3D.new()
		d_mi.mesh = ds.mesh()
		d_mi.skin = ds.skin()
		d_mi.material_override = ds.material()
		d_sk.add_child(d_mi)
		d_mi.skeleton = NodePath("..")
		dn += 1


func _pirate() -> void:
	if not Stage3D.has_model("pirate"):
		return
	var model: Node3D = Stage3D._scene("pirate").instantiate()
	model.scale = Vector3.ONE * 0.5
	model.position = Vector3(0.6, -1, 0)
	_dest.add_child(model)
	CosmosModels.apply(model, "pirate")   # (the merged mesh made now, its shaders compiled)
	for f: Callable in Stage3D.smooth_steps(model.find_child("AnimationPlayer", true, false), "pirate"): _on_main(f)   # (its clips' glitches mended now, not when one first appears)


func _citizen() -> void:
	# A town's citizen: the automaton recoloured (its own material).
	if not Stage3D.has_model("player"):
		return
	var model: Node3D = Stage3D._scene("player").instantiate()
	model.position = Vector3(1.0, -1.0, 0)
	_dest.add_child(model)
	CosmosModels.apply(model, "player", [Color(0.9, 0.8, 0.6, 0.85), Color(0.6, 0.1, 0.07), Color(1, 0.6, 0.2, 0.8)])
	# The towns' people: the Minoan android with each weapon, the guard, Kilon Alios.
	for v in [["minoan", ["MIN_Bow", "MIN_Axe"]], ["minoan", ["MIN_Rifle", "MIN_Axe"]], ["minoan", ["MIN_Rifle", "MIN_Bow"]], ["guard", []], ["kilon", []], ["skeleton", []], ["demon", []], ["minotaur", []]]:
		if Stage3D.has_model(v[0]):
			var m2: Node3D = Stage3D._scene(v[0]).instantiate()
			m2.position = Vector3(-1.0, -1.0, 0)
			_dest.add_child(m2)
			CosmosModels.apply(m2, v[0], [], v[1])
			for f: Callable in Stage3D.smooth_steps(m2.find_child("AnimationPlayer", true, false), v[0]): _on_main(f)


func _town() -> void:
	# The towns' buildings (one shader: their palette as parameters).
	_put(BoxMesh.new(), CosmosTown.material("minoa"), Vector3(-1.5, 0, 0), true).set_instance_shader_parameter("lamp_lit", 1.0)
	_morph_put(BoxMesh.new(), CosmosTown.material("minoa"), Vector3(-1.5, 0.5, 0)).set_instance_shader_parameter("lamp_lit", 1.0)   # (their blocks' morphing levels - LodMorph)
	# Their lamps' glows on the ground by night (TownLamps: added on, unshaded).
	_put(QuadMesh.new(), TownLamps.pool_material(), Vector3(1.5, 0, 0)).set_instance_shader_parameter("lamp_lit", 1.0)
	# The sea ships' wakes (CosmosSea: their hulls and harbours are on the empires' and towns' shaders).
	_put(QuadMesh.new(), CosmosSea.wake_material(), Vector3(0, -1.0, 0)).set_instance_shader_parameter("speed_k", 1.0)


func _builds() -> void:
	# The building kit (BuildKit): its own copy of the building shader (paints, the
	# flames' glow, bronze trim) and the builder's translucent previews.
	_put(BoxMesh.new(), BuildKit.material("minoa"), Vector3(-1.5, 0, 0), true)
	for k in ["ok", "bad", "pick"]:
		_put(BoxMesh.new(), BuildKit.ghost_material(k), Vector3(1.5, 0, 0))


func _maps() -> void:
	# The Automaton's 3D maps (MapKit): a world and a star (one shader), lines,
	# glows, the reference plane (with a fog texture), the planet map's globe and points.
	var L := MapKit.Lines.new()
	L.seg(Vector3(-1, 0, 0), Vector3(1, 0, 0), Color.WHITE, 2.0, 3.0, 1.0)
	_dest.add_child(L.into(null))
	_put(MapKit.sphere(), MapKit.body_material({"color_light": Color.WHITE}), Vector3(-1.5, 0, 0))
	_put(MapKit.sphere(), MapKit.body_material({}, true), Vector3(1.5, 0, 0))
	var g := MapKit.glows(1)
	MapKit.set_glow(g, 0, Vector3.ZERO, 1.0, Color.WHITE)
	_dest.add_child(g)
	var pm := PlaneMesh.new()
	var mat := MapKit.plane_material()
	mat.set_shader_parameter("has_fog", 1.0)
	var img := Image.create(4, 4, false, Image.FORMAT_LA8)
	mat.set_shader_parameter("fog_tex", ImageTexture.create_from_image(img))
	_put(pm, mat)
	var fimg := Image.create(4, 4, false, Image.FORMAT_L8)
	var gm := MapKit.globe_material(ImageTexture.create_from_image(fimg))
	var garr := []   # (the globe's own vertex format: positions, normals, colours, UVs, indices)
	garr.resize(Mesh.ARRAY_MAX)
	garr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, 1, 0), Vector3(1, 1, 0), Vector3(0, 2, 0)])
	garr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	garr[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	garr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	garr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1])
	var ball := ArrayMesh.new()
	ball.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, garr)
	gm.set_shader_parameter("sea_kind", 1.0)
	_put(ball, gm)
	var pts := MeshInstance3D.new()
	pts.mesh = MapKit.points(PackedVector3Array([Vector3.ZERO]), PackedColorArray([Color.WHITE]), PackedFloat32Array([1.0]))
	pts.material_override = MapKit.points_material()
	_dest.add_child(pts)


func _text() -> void:
	# The flight HUD's text: its own font (the game's theme's), every size it draws at, outlined
	# and plain - the glyphs made now, not in the game's first frame. A pad's number too (a Label3D).
	var c := Control.new()
	c.size = Vector2(96, 96)
	_text_left = 2 * CosmosHud.SIZES.size()
	var k := [0]
	c.draw.connect(func():   # (one font at one size a frame: all of them in one was a frame of 0.09 s)
		var f0 := c.get_theme_default_font()
		var fonts: Array = [f0, ThemeDB.fallback_font] if f0 != ThemeDB.fallback_font else [f0]
		var chars := "0123456789 abcdefghijklmnopqrstuvwxyz ABCDEFGHIJKLMNOPQRSTUVWXYZ .,:;-+()/%'!?<>=°x·"
		var i: int = k[0]
		if i >= fonts.size() * CosmosHud.SIZES.size():
			return
		var font: Font = fonts[i / CosmosHud.SIZES.size()]
		var fs: int = CosmosHud.SIZES[i % CosmosHud.SIZES.size()]
		c.draw_string_outline(font, Vector2(0, 40), chars, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color.BLACK)
		c.draw_string(font, Vector2(0, 40), chars, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		k[0] = i + 1
		_text_left = fonts.size() * CosmosHud.SIZES.size() - k[0])
	_text_c = c   # (redrawn once a frame by _process till all are done)
	_dest.add_child(c)
	# The flight sights' cut (CosmosHud: the ship over them) - its canvas shader on lines, arcs,
	# polygons and text; and the ship's mask drawn as it is (alone, on a clear, see-through ground).
	var m := Control.new()
	m.size = Vector2(96, 96)
	m.material = CosmosHud.mask_material()
	m.draw.connect(func():
		m.draw_arc(Vector2(40, 40), 20.0, 0, TAU, 16, Color.WHITE, 3.0)
		m.draw_line(Vector2(0, 0), Vector2(90, 90), Color.WHITE, 1.0)
		m.draw_multiline(PackedVector2Array([Vector2(0, 5), Vector2(9, 5)]), Color.WHITE, 1.0)
		m.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(9, 0), Vector2(5, 9)]), Color.WHITE)
		m.draw_string(m.get_theme_default_font(), Vector2(0, 60), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE))
	_dest.add_child(m)
	for billboard in [false, true]:   # (a pad's number; a terminal's name, turned to you)
		var l := Label3D.new()
		l.text = "0123456789"
		l.font_size = 64
		l.pixel_size = 0.01
		l.position = Vector3(0, -0.9, 0)
		if billboard:
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.set_meta("keep", true)
		_dest.add_child(l)


## The roads between the towns (CosmosRoads: their ribbons' shader).
func _roads() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/world/road.gdshader")
	_put(CosmosRoads.warm_mesh(), m, Vector3(0, -1, 0))
	# The cities' farmland (farm.gdshader: its fields, walls, vines - a plant drawn plain and instanced).
	var FL: GDScript = load("res://scripts/world/looks/farmland_look.gd")
	var fm: Material = FL.material()
	var olive: Mesh = FL.mesh_of((load("res://scripts/world/looks/farm_plants.gd") as GDScript).call("plant", "cabbage"))   # (the groves' trees: the flora's own material)
	_put(olive, fm, Vector3(0.2, -1, 0))
	var omm := MultiMesh.new()
	omm.transform_format = MultiMesh.TRANSFORM_3D
	omm.mesh = olive
	omm.instance_count = 1
	var ommi := MultiMeshInstance3D.new()
	ommi.multimesh = omm
	ommi.material_override = fm
	ommi.position = Vector3(0.4, -1, 0)
	_dest.add_child(ommi)


## The loot of the dead (CosmosLoot: each thing as itself - its models started on the workers; their material the ECurve
## materials' shader, drawn here with an item's colours).
func _loot() -> void:
	CosmosLoot.warm_items()
	var lm0 := _put(BoxMesh.new(), CosmosLoot.item_material("credits"), Vector3(0.8, -0.6, 0))
	lm0.material_overlay = CosmosLoot.glow_material()   # (its glow too)
	var FL: GDScript = load("res://scripts/world/looks/fish_look.gd")   # (a catch's model and the float: the fish material; the fishing line's)
	_put(FL.float_mesh(), FL.material(), Vector3(0.6, -0.6, 0))
	_put(BoxMesh.new(), FL.skin_material(), Vector3(0.7, -0.6, 0))
	var lm := ImmediateMesh.new()
	lm.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	lm.surface_add_vertex(Vector3.ZERO)
	lm.surface_add_vertex(Vector3(0.1, 0.1, 0))
	lm.surface_end()
	_put(lm, FL.line_material(), Vector3(0.5, -0.6, 0))
	var KL: GDScript = load("res://scripts/world/looks/kraken_look.gd")   # (the giant squid: its body and its bending arms - one shader)
	var i := 0
	for part: String in ["body", "arm", "tentacle"]:
		_put(BoxMesh.new(), KL.material(part), Vector3(0.3 + i * 0.15, -0.6, 0), true)
		i += 1
	var mm := MultiMesh.new()   # (a wreck's loot: the fish material, instanced)
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = FL.float_mesh()
	mm.instance_count = 1
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = FL.material()
	mmi.position = Vector3(0.75, -0.45, 0)
	_dest.add_child(mmi)


## Morpheas's preview (Talos): its studio's ground, a picked part's light, the paused
## build's partial mesh - and your own assets' plain materials (CustomAssets).
func _morpheas() -> void:
	var i := 0
	for m in MorpheasView.studio_materials() + CustomAssets.plain_materials():
		_put(BoxMesh.new(), m, Vector3(-0.8 + i * 0.25, 0.8, 0), i == 0)
		i += 1
