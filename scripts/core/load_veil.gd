class_name LoadVeil
extends CanvasLayer
## A scene change to the game (a new game, a save loaded, back from Talos) -
## with NO loading screen: nothing is shown over the game (its screen is made
## but hidden, and lets clicks through), the space scene comes into view as
## it's built, pictures not loaded yet stand in as placeholders (ProcArt.sprite)
## and a new game's economy warms up while you play (Galaxy.new_game_async).
## It still follows the load (what it's waiting for, the bar's value - tests).
## A save made in space: the galaxy and the system are rebuilt (one long
## frame); one made on a planet: then the surface is built too (the bar
## follows its build_progress). It fades out once the game scene is ready
## (SaveGame.travelling back to false; a surface built) - or after TIMEOUT
## seconds, whatever happened.
##   LoadVeil.change_to("res://main.tscn", "Loading slot 2")

const LATE := preload("res://scripts/core/late.gd")   # (the world's classes, by name when needed: late.gd)
const TIMEOUT := 30.0
## (In a browser the world can take a minute or more to build: the screen stays till it's ready.)
const WEB_TIMEOUT := 240.0
const FADE := 0.3
## Of the bar: the space scene; the rest, a planet's surface if there's one.
const SPACE_SHARE := 0.3
## (Shown) the most it waits, once the world's built, for what would otherwise load in play.
const BEHIND := ["farmland", "town", "roads", "road piece", "camp plan", "pirate camps", "veins", "harbour", "spaceport", "landing pads", "sea routes",
	"river boats", "old wrecks", "farm vehicle"]   # (far off when you're not by a town: they come in behind as you play, never waited for - 4 s of a Continue in space, 2026-12-23)
const WARM_WAIT := 3.0   # s at the most for the warm-up's draws (the rest of them in play, a step now and then)
const EXTRA_WAIT := 20.0

var _bar: ProgressBar
var _stage: Label
var _root: Control
var _t := 0.0
var _shown := 0.0
var _ready_frames := 0
var _closing := false
## The scene to wait for (tests); else the current scene.
var watch: Node = null
## The scene showing when the load began (it may be a game too: loading
## from its menu) - only a new one counts.
var _from: Node = null
var _changed := false


## Shows the veil, lets it draw, then changes to `path` under it. `prepare`:
## work done first, under the veil, across frames (a coroutine taking a
## progress Callable(share) - a new game's galaxy: Galaxy.new_game_async),
## with its own `stage` line.
## `shown`: a loading screen over it all till the game is ready (starting a game from the title - a new one, Continue, a
## save loaded); else (a jump) the game shows as it's built.
static func change_to(path: String, title := "Loading", prepare := Callable(), stage := "", shown := false) -> LoadVeil:
	var tree := Engine.get_main_loop() as SceneTree
	var v := LoadVeil.new()
	v.name = "LoadVeil"
	tree.root.add_child(v)
	Jobs.loading = true   # (the world's jobs on every worker till it's in - a jump's too, under its tunnel)
	v.tree_exiting.connect(func(): Jobs.loading = false)
	v._build(title)
	if shown:
		v.set_meta("shown", true)
		v._root.visible = true
		v._root.mouse_filter = Control.MOUSE_FILTER_STOP   # (no clicks through to the title while it loads)
		var bd: Control = load("res://scripts/ui/load_backdrop.gd").new()   # (the sky and the world you're bound for, behind the words)
		bd.name = "Backdrop"
		v._root.add_child(bd)
		v._root.move_child(bd, 1)
		if title == "New game":
			v.set_meta("new_game", true)
		var at := v._place(title == "New game")
		bd.set_place(at[0], at[1])
	v._prepare = prepare
	if stage != "":
		v._stage.text = stage
	v._go.call_deferred(path)
	return v


var _prepare := Callable()
var _prep_share := -1.0   # the preparation's progress (-1: none)
var _art_wait := false   # (nothing waits for the art now: kept for the time-out check)
var _art_part := 0.0


func _build(title: String) -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # (no clicks through while loading)
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(NeonTheme.BG, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 18)
	_root.add_child(box)
	var head := Label.new()
	head.text = title.to_upper()
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 40)
	head.add_theme_color_override("font_color", NeonTheme.CYAN)
	box.add_child(head)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(620, 22)
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var back := NeonBox.new()
	back.bg_color = Color(NeonTheme.BG, 0.9)
	back.border_color = NeonTheme.HEAD
	var fill := NeonBox.new()
	fill.bg_color = NeonTheme.CYAN
	fill.border_color = NeonTheme.PINK
	fill.light = 0.5
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
	_stage = Label.new()
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_theme_font_size_override("font_size", 22)
	_stage.add_theme_color_override("font_color", Color(NeonTheme.HEAD, 0.85))
	_stage.text = "Restoring the galaxy"
	box.add_child(_stage)
	# (No loading screen: the game shows as it's made - but in a browser, where the
	# world takes half a minute to build, the screen and its bar: else it looked dead.)
	_root.visible = OS.has_feature("web")
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _go(path: String) -> void:
	# Two frames so the veil is on screen before the long frame of the load.
	await get_tree().process_frame
	await get_tree().process_frame
	# (The game's art isn't waited for: it keeps loading in the background,
	# placeholders standing in for pictures not in yet - ProcArt.sprite.)
	if _prepare.is_valid():
		_prep_share = 0.0
		await _prepare.call(func(share: float): _prep_share = _art_part + share * (1.0 - _art_part))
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
	var target := 0.05 if _prep_share < 0.0 else _prep_share * SPACE_SHARE
	var done := false
	if (watch != null or (_changed and s != _from)) and s != null and s.has_method("get_save_data"):
		var surface := s.get("is_built") != null
		if surface:
			target = SPACE_SHARE + (1.0 - SPACE_SHARE) * float(s.get("build_progress"))
			var p := str(SaveGame.landed_planet)
			_stage.text = "Landing on " + str(Planets.get_planet(p).get("name", p)) if p != "" else "Landing"
			done = s.get("is_built") == true and not SaveGame.travelling and (not s.has_method("world_settled") or s.world_settled())
		else:
			target = SPACE_SHARE
			if has_meta("shown"):   # (the world's own build has no count: the bar creeps on towards the end meanwhile)
				target = SPACE_SHARE + (1.0 - SPACE_SHARE) * 0.95 * (1.0 - exp(-_t / 6.0))
				_stage.text = "Building the world"
			done = not SaveGame.travelling and (not s.has_method("build_settled") or s.build_settled())
			if done and has_meta("shown"):   # (and what would load in play loaded now - up to EXTRA_WAIT s more)
				if not has_meta("built_at"):
					set_meta("built_at", _t)
				var more := _more_to_load()
				if more != "" and OS.has_environment("ATRAPOS_WARM_LOG") and int(_t * 2.0) != int(get_meta("logged_h", -1)):
					set_meta("logged_h", int(_t * 2.0))
					var yt := _your_town()
					print("LoadVeil at %.1f s: %s (your town: %s, built %s)" % [_t, more, str(yt.name) if yt else "-", str(yt.call("is_built")) if yt else "-"])
				if more != "" and _t - float(get_meta("built_at")) < EXTRA_WAIT:
					done = false
					_stage.text = more
					target = maxf(target, 0.9)
	_shown = move_toward(_shown, target, delta * 2.0)
	if done:
		_ready_frames += 1
		_shown = 1.0
	_bar.value = _shown
	if has_meta("shown") and _prep_share >= 1.0 and not has_meta("placed"):   # (the save read: where it left you)
		set_meta("placed", true)
		var bd := _root.get_node_or_null("Backdrop")
		if bd != null and not has_meta("new_game"):
			var at := _place(false)
			bd.set_place(at[0], at[1])
	var preparing := _prep_share >= 0.0 and _prep_share < 1.0   # (never timed out mid-preparation: freeing the veil then ended its _go - the game never came; the time-out counts from its end)
	if _ready_frames >= 3 or (_t > (WEB_TIMEOUT if OS.has_feature("web") else TIMEOUT) and not _art_wait and not preparing):   # (a few frames for the first picture)
		_close()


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
## stations, ships: Jobs), the warm-up's draws (CosmosWarm). Waited for up to EXTRA_WAIT s after the world's built.
func _more_to_load() -> String:
	if Galaxy.get_meta("warming", false):
		return "Opening the markets"
	var yours := _your_town()   # (by a town: only it waited for - the rest of the world's builds come in behind, as you play;
	if yours != null:           # the user's call, 2026-12-17 - before, every job: a first new game waited the 20 s cap)
		if not yours.call("is_built"):
			return "Raising the city"
	elif Jobs.busy() and Jobs.busy_names().any(func(n: String) -> bool: return not n in BEHIND):
		if OS.has_environment("ATRAPOS_WARM_LOG") and int(_t) != int(get_meta("logged_s", -1)):   # (what it waits on, once a second)
			set_meta("logged_s", int(_t))
			print("LoadVeil waits on jobs at %.1f s: %s" % [_t, str(Jobs.busy_names())])
		return "Raising the city"
	var cw := LATE.loaded("CosmosWarm")   # (found by its script: its node has no name of its own)
	var w: Variant = cw.get("current") if cw != null else null
	if is_instance_valid(w) and int(w.progress().get("total", 0)) > 0 and _t - float(get_meta("built_at", _t)) < WARM_WAIT:
		return "Readying the sights"
	return ""


func _close() -> void:
	_closing = true
	load("res://scripts/core/memory_back.gd").soon()   # (what the loading freed, back to the system)
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, FADE)
	tw.tween_callback(queue_free)
