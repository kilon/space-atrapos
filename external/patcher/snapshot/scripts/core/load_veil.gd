class_name LoadVeil
extends CanvasLayer
## A scene change to the game. `shown` (a game started from the title: a new one, Continue, a save loaded): the loading
## screen over it all (scripts/ui/load_screen.gd) - what's loading, each step with its count and time, the bar - till
## you can play. Else (a hyperdrive jump: under its tunnel) nothing is drawn: the world comes into view as it's built.
## It follows the load by load_steps.gd (whoever does the work notes it: Galaxy, LATE, CosmosGame, Cosmos._build) and
## fades out once the game scene is ready - or after TIMEOUT seconds, whatever happened.
##   LoadVeil.change_to("res://scenes/world/cosmos.tscn", "Loading slot 2", prepare, "", true, 2)

const STEPS := preload("res://scripts/core/load_steps.gd")
const LATE := preload("res://scripts/core/late.gd")   # (the world's classes, by name when needed: late.gd)
const TIMEOUT := 30.0
## (In a browser the world can take a minute or more to build: the screen stays till it's ready.)
const WEB_TIMEOUT := 240.0
const FADE := 0.3
## (Shown) the most it waits, once the world's built, for what would otherwise load in play.
const BEHIND := ["farmland", "town", "roads", "road piece", "camp plan", "pirate camps", "veins", "harbour", "spaceport", "landing pads", "sea routes",
	"river boats", "old wrecks", "farm vehicle"]   # (far off when you're not by a town: they come in behind as you play, never waited for - 4 s of a Continue in space, 2026-12-23)
const WARM_WAIT := 3.0   # s at the most for the warm-up's draws (the rest of them in play, a step now and then)
const EXTRA_WAIT := 20.0

var _root: Control        # the loading screen (null: a jump)
var _t := 0.0
var _ready_frames := 0
var _closing := false
## The scene to wait for (tests); else the current scene.
var watch: Node = null
## The scene showing when the load began (it may be a game too: loading
## from its menu) - only a new one counts.
var _from: Node = null
var _changed := false


## Shows the veil, lets it draw, then changes to `path` under it. `prepare`: work done first, under the veil, across
## frames (a coroutine taking a progress Callable(share) - a new game's galaxy: Galaxy.new_game_async). `stage`: a word on
## it, for a load with no steps of its own. `shown`: the loading screen. `slot`: the save loaded (its place, date and
## purse under the title).
static func change_to(path: String, title := "Loading", prepare := Callable(), stage := "", shown := false, slot := 0) -> LoadVeil:
	var tree := Engine.get_main_loop() as SceneTree
	var v := LoadVeil.new()
	v.name = "LoadVeil"
	v.layer = 128
	v.process_mode = Node.PROCESS_MODE_ALWAYS
	v._said = stage if stage != "" else title
	tree.root.add_child(v)
	Jobs.loading = true   # (the world's jobs on more of the workers till it's in - a jump's too, under its tunnel)
	v.tree_exiting.connect(func(): Jobs.loading = false)
	if shown or OS.has_feature("web"):
		v.set_meta("shown", true)
		var new_game := title == "New game"
		STEPS.start("new" if new_game else "save")
		var info := SaveGame.slot_info(slot) if slot > 0 else {}
		var sm: Dictionary = info.get("summary", {})
		v._root = load("res://scripts/ui/load_screen.gd").new()
		v._root.set("title", title)
		if new_game:
			v.set_meta("new_game", true)
			v._root.set("under", "On foot on Amnissos, with no ship yet")
		elif not info.is_empty():
			var at_place := str(sm.get("system", ""))
			if str(sm.get("planet", "")) != "":
				at_place = "%s, %s" % [sm["planet"], at_place]
			v._root.set("under", "%s  ·  saved %s  ·  %d drachmas" % [at_place, str(info.get("saved_at", "")).replace("T", " ").left(16), int(sm.get("credits", 0))])
		v.add_child(v._root)
		var at := v._place(new_game)
		v._root.call("set_place", at[0], at[1])
	v._prepare = prepare
	v._go.call_deferred(path)
	return v


var _said := ""
var _prepare := Callable()
var _prep_share := -1.0   # the preparation's progress (-1: none)


## What it's on now, in words (the tools that time a load).
func stage_text() -> String:
	return str(_root.call("now_text")) if _root != null else _said


func _go(path: String) -> void:
	# Two frames so the veil is on screen before the long frame of the load.
	await get_tree().process_frame
	await get_tree().process_frame
	if _prepare.is_valid():
		_prep_share = 0.0
		await _prepare.call(func(share: float): _prep_share = share)
		_prep_share = 1.0
		_t = 0.0   # (the time-out counts from here)
	get_tree().paused = false
	_from = get_tree().current_scene
	_changed = true
	await UI.switch_scene(path)


func _process(delta: float) -> void:
	if _closing:
		return
	_t += delta
	var s := watch if watch != null else get_tree().current_scene
	var shown := has_meta("shown")
	var done := false
	if (watch != null or (_changed and s != _from)) and s != null and s.has_method("get_save_data"):
		done = not SaveGame.travelling and (not s.has_method("build_settled") or s.build_settled())
		if not done and shown and bool(s.get("built")):
			_ground(s)
		if done and shown:   # (and what would load in play loaded now - up to EXTRA_WAIT s more)
			if not has_meta("built_at"):
				set_meta("built_at", _t)
			var more := _more_to_load()
			if more != "" and OS.has_environment("ATRAPOS_WARM_LOG") and int(_t * 2.0) != int(get_meta("logged_h", -1)):
				set_meta("logged_h", int(_t * 2.0))
				var yt := _your_town()
				print("LoadVeil at %.1f s: %s (your town: %s, built %s)" % [_t, more, str(yt.name) if yt else "-", str(yt.call("is_built")) if yt else "-"])
			if more != "" and _t - float(get_meta("built_at")) < EXTRA_WAIT:
				done = false
	if done:
		_ready_frames += 1
	if shown and _prep_share >= 1.0 and not has_meta("placed"):   # (the save read: where it left you)
		set_meta("placed", true)
		if not has_meta("new_game"):
			var at := _place(false)
			_root.call("set_place", at[0], at[1])
	var preparing := _prep_share >= 0.0 and _prep_share < 1.0   # (never timed out mid-preparation: freeing the veil then ended its _go - the game never came; the time-out counts from its end)
	var late := _t > (WEB_TIMEOUT if OS.has_feature("web") else TIMEOUT) and not preparing
	if _ready_frames >= 3 or late:   # (a few frames for the first picture)
		if shown:
			STEPS.finish(not late)
		_close()


## The ground made round you: how many of the worlds have theirs, the one you're on named.
func _ground(s: Node) -> void:
	var ps: Variant = s.get("planets")
	if not ps is Array or (ps as Array).is_empty():
		return
	var n := 0
	for p in ps:
		if p.settled():
			n += 1
	var w: Variant = s.get("walker")
	var on: Variant = w.get("planet") if w != null and is_instance_valid(w) else null
	STEPS.note("ground", n, (ps as Array).size(), "on foot on %s" % str((on.rec as Dictionary).get("name", "")) if on != null else "")


## [system, planet id] the backdrop shows: a new game's Amnissos; else where the save left you (its planet - once it's
## read - or its system).
func _place(new_game: bool) -> Array:
	if new_game:
		return [Galaxy.HOME, "thalassa"]
	var cg := LATE.loaded("CosmosGame")
	var on: Dictionary = cg.extra.get("on_planet", {}) if cg != null else {}
	var nm := str(on.get("planet", "")) if on is Dictionary else ""
	for id in Planets.PLANETS:
		if nm != "" and str(Planets.PLANETS[id].get("name", "")) == nm:
			return [Galaxy.current_system, id]
	return [Galaxy.current_system, ""]


## The town you're in or by (the nearest within its own reach + 400 m of the camera), else null.
func _your_town() -> Node3D:
	var s := watch if watch != null else get_tree().current_scene
	var cam := get_viewport().get_camera_3d()
	if s == null or cam == null:
		return null
	var tw = s.get("_towns")
	if not tw is Dictionary:
		return null
	var best: Node3D = null
	var bd := INF
	for list in (tw as Dictionary).values():
		for t in list:
			if t == null or not is_instance_valid(t) or not t.is_inside_tree() or not t.has_method("is_built"):
				continue
			var d := cam.global_position.distance_to(t.global_position)
			var reach := float((t.get("site") as Dictionary).get("r", 200.0)) + 400.0 if t.get("site") is Dictionary else 600.0
			if d < reach and d < bd:
				bd = d
				best = t
	return best


## Shown (a game's start): what's left to make before you play - the economy's warm-up, the background builds (towns,
## stations, ships: Jobs), the first look of what you may meet at once (CosmosWarm's SOON - the rest comes in play, a step
## now and then: waiting WARM_WAIT s for as much of it as came was 2.5 s of every load, 2026-12-24). Waited for up to
## EXTRA_WAIT s after the world's built.
func _more_to_load() -> String:
	if Galaxy.get_meta("warming", false):
		STEPS.note("places", 0, 0, "the markets")
		return "Opening the markets"
	var yours := _your_town()   # (by a town: only it waited for - the rest of the world's builds come in behind, as you play;
	if yours != null:           # the user's call, 2026-12-17 - before, every job: a first new game waited the 20 s cap)
		if not yours.call("is_built"):
			STEPS.note("places", 0, 0, str(yours.name))
			return "Raising the city"
	elif Jobs.busy():
		var names := {}
		for n: String in Jobs.busy_names():
			if not n in BEHIND:
				names[n] = true
		if not names.is_empty():
			if OS.has_environment("ATRAPOS_WARM_LOG") and int(_t) != int(get_meta("logged_s", -1)):   # (what it waits on, once a second)
				set_meta("logged_s", int(_t))
				print("LoadVeil waits on jobs at %.1f s: %s" % [_t, str(Jobs.busy_names())])
			STEPS.note("places", 0, 0, ", ".join(names.keys().slice(0, 3)))
			return "Raising the city"
	var cw := LATE.loaded("CosmosWarm")   # (found by its script: its node has no name of its own)
	var w: Variant = cw.get("current") if cw != null else null
	if is_instance_valid(w) and _t - float(get_meta("built_at", _t)) < WARM_WAIT:
		var left: int = w.soon_left()
		if left > 0:
			set_meta("soon_n", maxi(int(get_meta("soon_n", 0)), left))
			var all := int(get_meta("soon_n"))
			STEPS.note("sights", all - left, all, str(w.progress().get("now", "")))
			return "Readying the sights"
	return ""


func _close() -> void:
	_closing = true
	load("res://scripts/core/memory_back.gd").soon()   # (what the loading freed, back to the system)
	if _root == null:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, FADE)
	tw.tween_callback(queue_free)
