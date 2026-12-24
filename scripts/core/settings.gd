extends Node
## Autoload "Settings": display, text-size, sound and CRT-filter settings,
## stored in user://settings.cfg and applied at startup.

## Emitted when any text size changes, so open screens can rescale.
signal text_scale_changed

const PATH := "user://settings.cfg"
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1152, 648),
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

const DEFAULT_RESOLUTION := Vector2i(1920, 1080)

## No text smaller than this (px), anywhere - menus, HUD, text drawn on
## screen - whatever the text size settings: it stays easy to read.
const MIN_FONT := 14
## Text size slider range (1.0 = 100%).
const TEXT_SCALE_MIN := 0.5
const TEXT_SCALE_MAX := 3.0
const TEXT_SCALE_STEP := 0.05
## Kinds of text, each with its own size setting (id -> label in the menu).
const TEXT_CATEGORIES := {
	"hud": "HUD",
	"dialogue": "Story dialogue",
	"menu": "Menus & panels",
	"world": "Labels in space",
}

var resolution := DEFAULT_RESOLUTION
var fullscreen := false
var text_scale := {"hud": 1.0, "dialogue": 1.0, "menu": 1.0, "world": 1.0}
## Volumes, 0 (off) .. 1 (full): everything (the Master bus), the music (the
## Music bus, see Music), the sound effects (the SFX bus, see Sfx) and the
## characters' voices (the Voice bus, see Voice).
const VOLUMES := {"master": "Master", "music": "Music", "sfx": "Sound effects", "voice": "Voices"}
const VOLUME_DEFAULTS := {"master": 1.0, "music": 0.7, "sfx": 1.0, "voice": 0.8}
var master_volume := 1.0
var music_volume := 0.7
var sfx_volume := 1.0
var voice_volume := 0.8

## The CRT filter (CrtFilter, shaders/crt.gdshader): off in normal play by
## default, on during attract mode by default. Every shader parameter can be
## tuned on its own settings page: [id, label, min, max, step, default,
## shown x (so 0.38 reads 38), unit, tooltip].
const CRT_PARAMS := [
	["curvature", "Curvature", 0.0, 0.2, 0.005, 0.07, 100.0, "", "How much the glass bulges (0 = flat)."],
	["corner", "Round corners", 0.0, 0.15, 0.005, 0.035, 100.0, "", "How rounded the tube's corners are (0 = square)."],
	["scanline_px", "Scanline size", 2.0, 8.0, 0.5, 3.0, 1.0, " px", "Screen pixels per scanline."],
	["scanline_strength", "Scanlines", 0.0, 1.0, 0.01, 0.38, 100.0, "%", "How dark the gaps between the scanlines are."],
	["mask_strength", "Phosphor mask", 0.0, 0.5, 0.01, 0.14, 100.0, "%", "The red, green and blue stripes of the screen."],
	["fringe_px", "Colour fringe", 0.0, 4.0, 0.1, 1.2, 1.0, " px", "Red and blue drift apart toward the edges."],
	["vignette", "Dark rim", 0.0, 1.0, 0.01, 0.32, 100.0, "%", "How much darker the edges of the tube are."],
	["brightness", "Brightness", 0.6, 1.8, 0.01, 1.2, 100.0, "%", "Overall brightness (makes up for the dark scanlines)."],
	["flicker", "Flicker", 0.0, 0.06, 0.002, 0.012, 100.0, "%", "A fast shimmer of the picture."],
	["roll", "Rolling band", 0.0, 0.2, 0.005, 0.04, 100.0, "%", "A faint bright band slowly rolling down the screen."],
]
## The FPS counter (FpsCounter): a small frame-rate readout in a corner, with
## its graph; the settings page has a switch for it. On by default while the
## game is run from the project (development), off in exported builds (the
## versions players get: itch.io, the downloads).
static func fps_counter_default() -> bool:
	return not OS.has_feature("template")
var fps_counter := fps_counter_default()

## Autosaves (SaveGame.autosave): every this many minutes (0: never), and
## (autosave_events) on docking, arriving in a system and landing.
const AUTOSAVE_CHOICES := [0, 2, 5, 10, 15, 30]
const AUTOSAVE_DEFAULT := 5
var autosave_minutes := AUTOSAVE_DEFAULT
var autosave_events := true

## How long the worlds' days are (CosmosPlanet's day: each world turns on its axis):
## a multiple of each world's own day - 1: its own, 16-24 min (day and night each at
## most 12 min where its towns are); 0: no turning (a place's hour comes only from
## its world going round its star). Changed in play: the worlds go on from where they are.
# The mouse on foot: how fast it turns the view, how much a quicker hand turns it further (acceleration), how smoothly the
# turn is laid on - each for the normal view and for a scope (blended as the scope comes up); and the vertical inverted.
# Kept as metas ("mouse_<id>"), read by CosmosCam - live code. id -> [label, default, min, max, step, tooltip]; a step of
# 0: a switch.
const MOUSE := {
	"look_speed": ["Look speed", 1.0, 0.1, 3.0, 0.05, "How far the mouse turns the view (100% = the default)."],
	"look_accel": ["Look acceleration", 0.0, 0.0, 2.0, 0.05, "How much more a quick flick turns the view than a slow move (0% = none: the same for every speed)."],
	"look_smooth": ["Look smoothing", 0.0, 0.0, 1.0, 0.05, "How smoothly the turn is laid on (0% = at once, more = gliding but a little behind your hand)."],
	"scope_speed": ["Scope speed", 1.0, 0.1, 3.0, 0.05, "Through a scope: how far the mouse turns the view, on top of the zoom's own slowing (100% = the default)."],
	"scope_accel": ["Scope acceleration", 0.0, 0.0, 2.0, 0.05, "Through a scope: how much more a quick flick turns the view than a slow move."],
	"scope_smooth": ["Scope smoothing", 0.6, 0.0, 1.0, 0.05, "Through a scope: how smoothly the turn is laid on (0% = at once)."],
	"invert_y": ["Invert vertical", 0.0, 0.0, 1.0, 0.0, "Mouse forward looks down, back looks up."],
}

func mouse(id: String) -> float:
	return float(get_meta("mouse_" + id, MOUSE[id][1])) if MOUSE.has(id) else 0.0

func set_mouse(id: String, v: float) -> void:
	if not MOUSE.has(id):
		return
	var spec: Array = MOUSE[id]
	set_meta("mouse_" + id, clampf(v, float(spec[2]), float(spec[3])))
	_queue_save()


const DAY_LENGTHS := [[0.4, "Short (about 8 min)"], [0.6, "About 12 min"], [1.0, "Each world's own (16-24 min)"],
	[2.0, "About 40 min"], [3.0, "About 1 hour"], [6.0, "About 2 hours"], [0.0, "No turning"]]
const DAY_LENGTH_DEFAULT := 1.0
var day_length := DAY_LENGTH_DEFAULT

func set_day_length(mult: float) -> void:
	day_length = mult if DAY_LENGTHS.any(func(d): return is_equal_approx(float(d[0]), mult)) else DAY_LENGTH_DEFAULT
	_queue_save()

## How see-through the HUD is on foot (hud_visor.gd): 0 solid .. HUD_CLEAR_MAX. Kept as a meta - live code.
const HUD_CLEAR := 0.5
const HUD_CLEAR_MAX := 0.9

func hud_clear() -> float:
	return float(get_meta("hud_clear", HUD_CLEAR))

func set_hud_clear(v: float) -> void:
	set_meta("hud_clear", clampf(v, 0.0, HUD_CLEAR_MAX))
	_queue_save()


func set_fps_counter(on: bool) -> void:
	fps_counter = on
	_queue_save()


## How the characters on foot are drawn: "3d" - the automaton's actual 3D model,
## live (Stage3D; the pirates from the sprites rendered from theirs); "sprites" -
## the animations rendered from the models, for all; "classic" - the hand-drawn
## two-pose sheets (the backup). Characters made after the change follow it (the
## next landing).
const CHARACTER_GRAPHICS := [["3d", "3D model"], ["sprites", "Rendered sprites"], ["classic", "Classic sprites"]]
var character_graphics := "3d"

func set_character_graphics(mode: String) -> void:
	character_graphics = mode if CHARACTER_GRAPHICS.any(func(m): return m[0] == mode) else "3d"
	_apply_character_graphics()
	_queue_save()


func _apply_character_graphics() -> void:
	pass   # (the 2D game's character graphics: gone - the 3D game draws its models)


## Anti-aliasing (the 3D game's view: edges, the stars, thin plants): its
## modes, from none to the smoothest. MSAA smooths geometry's edges, FXAA
## blurs jagged edges cheaply after the picture's drawn, TAA (temporal) also
## steadies what shimmers from frame to frame (stars, grass) at a little blur.
const ANTIALIAS := [["off", "Off"], ["fxaa", "FXAA (fastest)"], ["msaa2", "MSAA 2x"], ["msaa4", "MSAA 4x"],
	["msaa8", "MSAA 8x"], ["taa", "TAA + MSAA 2x (steadiest)"]]
const ANTIALIAS_DEFAULT := "msaa2"
var antialias := ANTIALIAS_DEFAULT

func set_antialias(mode: String) -> void:
	antialias = mode if ANTIALIAS.any(func(m): return m[0] == mode) else ANTIALIAS_DEFAULT
	apply_antialias()
	_queue_save()


func apply_antialias() -> void:
	var vp := get_tree().root if is_inside_tree() else null
	if vp == null:
		return
	vp.msaa_3d = {"msaa2": Viewport.MSAA_2X, "msaa4": Viewport.MSAA_4X, "msaa8": Viewport.MSAA_8X, "taa": Viewport.MSAA_2X}.get(antialias, Viewport.MSAA_DISABLED)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if antialias == "fxaa" else Viewport.SCREEN_SPACE_AA_DISABLED   # (FXAA on top of MSAA only blurred, at its own cost)
	vp.use_taa = antialias == "taa"


## Shadows: how detailed and steady the sun's and the lamps' shadows are. Each level: the sun's shadow map (px), its
## soft filter, its cascades (more: sharper near you, less swimming as you move), how far they reach on foot and
## flying (m), the cascades blended (no seam where one hands over), the lamps' shadow atlas (px). Applies at once.
## (Kept in a meta - live code: no new variable on the running Settings.)
const SHADOWS := [["off", "Off"], ["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]]
const SHADOWS_DEFAULT := "medium"
const SHADOW_SPECS := {
	"off": {"on": false, "atlas": 1024, "filter": RenderingServer.SHADOW_QUALITY_HARD, "splits": 1, "foot": 100.0, "fly": 600.0, "blend": false, "lamps": 1024},
	"low": {"on": true, "atlas": 2048, "filter": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "splits": 2, "foot": 100.0, "fly": 600.0, "blend": false, "lamps": 2048},
	"medium": {"on": true, "atlas": 4096, "filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "splits": 4, "foot": 150.0, "fly": 900.0, "blend": false, "lamps": 4096},
	"high": {"on": true, "atlas": 4096, "filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "splits": 4, "foot": 200.0, "fly": 1200.0, "blend": true, "lamps": 4096},
	"ultra": {"on": true, "atlas": 8192, "filter": RenderingServer.SHADOW_QUALITY_SOFT_ULTRA, "splits": 4, "foot": 300.0, "fly": 1500.0, "blend": true, "lamps": 8192},
}

func shadows() -> String:
	return str(get_meta("shadows", SHADOWS_DEFAULT))

## The current level's spec (SHADOW_SPECS) - the world's sun reads it each frame (cw_frame).
func shadow_spec() -> Dictionary:
	return SHADOW_SPECS.get(shadows(), SHADOW_SPECS[SHADOWS_DEFAULT])

func set_shadows(level: String) -> void:
	set_meta("shadows", level if SHADOW_SPECS.has(level) else SHADOWS_DEFAULT)
	apply_shadows()
	_queue_save()


func apply_shadows() -> void:
	var s := shadow_spec()
	RenderingServer.directional_shadow_atlas_set_size(int(s["atlas"]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(s["filter"]))
	RenderingServer.positional_soft_shadow_filter_set_quality(int(s["filter"]))
	var vp := get_tree().root if is_inside_tree() else null
	if vp:
		vp.positional_shadow_atlas_size = int(s["lamps"])


## Detail: how far each 3D thing keeps its finer levels (LodKit - every mesh's chain;
## FloraLods - the plants'): the error allowed on screen, in pixels. Lower: more
## triangles (towards one a pixel), higher: cheaper. Applies at once.
const DETAILS := [[0.5, "Finest (0.5 px)"], [1.0, "Fine (1 px)"], [2.0, "Balanced (2 px)"], [4.0, "Fast (4 px)"]]
const DETAIL_DEFAULT := 1.0
## In a browser: Fast (its renderer's draw calls cost the page's one thread - 52 -> 59 FPS at 1080p on the
## test machine); elsewhere DETAIL_DEFAULT.
const DETAIL_WEB := 4.0
var detail := detail_default()


static func detail_default() -> float:
	return DETAIL_WEB if OS.has_feature("web") else DETAIL_DEFAULT

func set_detail(px: float) -> void:
	detail = px if DETAILS.any(func(d): return is_equal_approx(float(d[0]), px)) else detail_default()
	apply_detail()
	_queue_save()


func apply_detail() -> void:
	var vp := get_tree().root if is_inside_tree() else null
	if vp:
		vp.mesh_lod_threshold = detail   # (the engine's pick of each mesh's level: LodKit's chains; the plants' bands
		# follow it too - CosmosPlanet reads `detail`)


## The planets' ground as 3D geometry (Ground3D) - off: the 2D tiles drawn as
## pictures (the fallback). From the next landing.
var terrain_3d := true

func set_terrain_3d(on: bool) -> void:
	terrain_3d = on
	_queue_save()


const CRT_ON_DEFAULT := false
const CRT_ATTRACT_DEFAULT := true
var crt_on := CRT_ON_DEFAULT                # always on
var crt_attract := CRT_ATTRACT_DEFAULT      # on during attract mode
var crt_preview := false                    # (the CRT settings page is open)
var crt := {}                               # id -> value


static func crt_default(id: String) -> float:
	for p in CRT_PARAMS:
		if p[0] == id:
			return p[5]
	return 0.0


func set_crt(id: String, value: float) -> void:
	for p in CRT_PARAMS:
		if p[0] == id:
			crt[id] = clampf(value, p[2], p[3])
	_queue_save()


func set_crt_switch(attract: bool, on: bool) -> void:
	if attract:
		crt_attract = on
	else:
		crt_on = on
	_queue_save()


## The CRT filter's parameters (not the switches) back to their defaults.
func reset_crt() -> void:
	for p in CRT_PARAMS:
		crt[p[0]] = p[5]
	_queue_save()


func _ready() -> void:
	load("res://scripts/core/native.gd").up()   # (the C++ library: before anything makes a world's ground)
	get_tree().auto_accept_quit = false   # (closing the window quits once the workers are quiet: _notification)
	load("res://scripts/core/game_clock.gd").ensure(self)   # (the shaders' game_time: stops with a pause)
	load("res://scripts/ui/wheel_scrolls.gd").ensure(self)   # (the mouse wheel scrolls panels - never changes a number field or a slider)
	if bot_arg() and DisplayServer.get_name() != "headless":
		_bot_window()
	if Array(OS.get_cmdline_user_args()).any(func(a): return str(a).begins_with("--load-probe=")):   # (tools/load_time.py: how long loading takes)
		get_tree().root.add_child.call_deferred(load("res://scripts/core/load_probe.gd").new())
	reset_crt()
	load_settings()
	apply()
	apply_volumes()
	load("res://scripts/ui/neon_cursor.gd").use(true)   # (the game's own cursor everywhere: title, Talos, settings, the game)
	# The neon GUI look (see NeonTheme), merged into Godot's default theme:
	# every Control falls back to it - including those under CanvasLayers
	# (HUD, panels) and popup windows (menus, dropdowns, tooltips), which a
	# theme set on the root window doesn't reach.
	ThemeDB.get_default_theme().merge_with(NeonTheme.build())
	get_tree().node_added.connect(_on_node_added)
	get_tree().root.add_child.call_deferred(CrtFilter.new())
	get_tree().root.add_child.call_deferred(FpsCounter.new())


# --- Text sizes ------------------------------------------------------------------

## Text added after its screen was built - a page rebuilt after a change, a
## row added to a list - gets that screen's text size (UI.fit_text: the
## screens UI.scale_fonts scaled are marked) and never less than MIN_FONT.
## Gathered as they come, fitted once at the end of the frame (before it's drawn).
var _text_added: Array[Control] = []

func _on_node_added(n: Node) -> void:
	if not n is Control:
		return   # (most nodes added in play - shots, sparks, creatures - aren't: one check)
	if n is Label or n is Button or n is RichTextLabel or n is LineEdit or n is TextEdit or n is ItemList or n is Tree:
		if _text_added.is_empty():
			_fit_added_text.call_deferred()
		_text_added.append(n)


func _fit_added_text() -> void:
	var list := _text_added
	_text_added = []
	for n in list:
		if is_instance_valid(n) and n.is_inside_tree():
			UI.fit_text(n)


func font_scale(category: String) -> float:
	return text_scale.get(category, 1.0)


## A font size for `category`, scaled from the size it was designed at.
func fs(category: String, base_size: int) -> int:
	return maxi(MIN_FONT, roundi(base_size * font_scale(category)))


func set_text_scale(category: String, value: float) -> void:
	value = clampf(value, TEXT_SCALE_MIN, TEXT_SCALE_MAX)
	if is_equal_approx(text_scale.get(category, 1.0), value):
		return
	text_scale[category] = value
	text_scale_changed.emit()
	_queue_save()


func volume(kind: String) -> float:
	return get(kind + "_volume")


## Sets a volume ("master", "music" or "sfx", 0..1) and applies it at once.
func set_volume(kind: String, value: float) -> void:
	set(kind + "_volume", clampf(value, 0.0, 1.0))
	apply_volumes()
	_queue_save()


func set_sfx_volume(value: float) -> void:
	set_volume("sfx", value)


func apply_volumes() -> void:
	var m := AudioServer.get_bus_index("Master")
	# (--mute among the user args: playtests run silent - the saved volumes untouched)
	AudioServer.set_bus_mute(m, master_volume <= 0.001 or muted_arg())
	AudioServer.set_bus_volume_db(m, linear_to_db(maxf(master_volume, 0.001)))
	for n in ["/root/Sfx", "/root/Music", "/root/Voice"]:
		var node := get_node_or_null(n)
		if node:
			node.apply_volume()


## Sliders change values many times a second; write the file once they settle.
var _save_queued := false

func _queue_save() -> void:
	if not is_inside_tree():  # too early for timers: just save now
		save_settings()
		return
	if _save_queued:
		return
	_save_queued = true
	await get_tree().create_timer(0.5, true).timeout
	_save_queued = false
	save_settings()


## Everything back to its default: resolution, fullscreen, text sizes,
## volumes and the CRT filter.
func reset_to_defaults() -> void:
	resolution = DEFAULT_RESOLUTION
	fullscreen = false
	for category in text_scale:
		text_scale[category] = 1.0
	for k in VOLUME_DEFAULTS:
		set(k + "_volume", VOLUME_DEFAULTS[k])
	crt_on = CRT_ON_DEFAULT
	crt_attract = CRT_ATTRACT_DEFAULT
	fps_counter = fps_counter_default()
	set_meta("hud_clear", HUD_CLEAR)
	character_graphics = "3d"
	_apply_character_graphics()
	antialias = ANTIALIAS_DEFAULT
	apply_antialias()
	detail = detail_default()
	apply_detail()
	set_meta("shadows", SHADOWS_DEFAULT)
	apply_shadows()
	terrain_3d = true
	autosave_minutes = AUTOSAVE_DEFAULT
	autosave_events = true
	day_length = DAY_LENGTH_DEFAULT
	for k in MOUSE:
		set_meta("mouse_" + k, MOUSE[k][1])
	reset_crt()
	apply_volumes()
	apply()
	save_settings()
	text_scale_changed.emit()


## The window closed: quit once every task in flight has finished (Jobs.quit_when_quiet - else the exit could hang
## or crash).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Jobs.quit_when_quiet(get_tree())


func _exit_tree() -> void:
	if _save_queued:  # quitting right after moving a slider
		save_settings()
	Icons.wait_all()   # (painting tasks still running at exit: waited for)
	Jobs.wait_all()   # (and every background job's task, done or not, collected)
	if ResourceLoader.has_cached("res://scripts/world/models/equip_rig.gd"):
		load("res://scripts/world/models/equip_rig.gd").finish(true)   # (its looks' worker, if still at work: waited for)
	if ResourceLoader.has_cached("res://scripts/world/models/ecurve_kit.gd"):   # (by path: named, it compiled the whole world before the title)
		load("res://scripts/world/models/ecurve_kit.gd").wait_all()   # (the looks' ECurve meshes warmed on workers - a task never waited for aborts the quit)
	# Script loggers removed: the engine's errors while it shuts down went to loggers whose scripts were
	# already freed - the exit hung or crashed after Talos opened on Morpheas.
	for pair in [["res://scripts/editor/morpheas/morpheas_shader.gd", "uninstall_logger"],
			["res://scripts/editor/morpheas/morpheas_debug.gd", "uninstall_logger"], ["res://scripts/proteas/pt_run.gd", "unhook"]]:
		if ResourceLoader.has_cached(pair[0]):
			load(pair[0]).call(pair[1])
	Jobs.sweep_pool()   # (last: any task still in the pool, made anywhere, collected - else the exit hung or crashed)
	for k in Engine.get_meta_list():   # (what's kept on the Engine - the stations' meshes, the palaces' plans... - let go
		Engine.remove_meta(k)          # now: freed after the renderer had gone, they crashed the exit)
	load("res://scripts/core/statics.gd").let_go()   # (what scripts keep in statics: freed after the renderer had gone, it crashed the exit)
	Engine.print_error_messages = false   # (the engine's own shutdown then waits on tasks collected above: "Invalid Task ID")


# --- Display ---------------------------------------------------------------------

## Resolutions that fit on the current screen.
func available_resolutions() -> Array[Vector2i]:
	var screen := DisplayServer.screen_get_size()
	var result: Array[Vector2i] = []
	for r in RESOLUTIONS:
		if r.x <= screen.x and r.y <= screen.y:
			result.append(r)
	if result.is_empty():
		result.append(RESOLUTIONS[0])
	if not screen in result and screen.x >= RESOLUTIONS[0].x:
		result.append(screen)   # (the screen's own size too - fullscreen's sharpest)
	return result


## A web build (itch.io and the like): the browser owns the window - no
## sizes to pick, no window to move, fullscreen only from a click.
static func on_web() -> bool:
	return OS.has_feature("web")


## A phone or a tablet (the web build on one, or a mobile export).
static func on_phone() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")


func apply() -> void:
	if DisplayServer.get_name() == "headless":
		return   # (no window: a test run - its view's size left as the run made it)
	if on_web():
		if fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	# (through the game's own window, not the display server behind it: set there, the window shrank back from
	# fullscreen while the game still drew its frames at the screen's size - 4K squeezed into a 1080p window)
	var win := get_tree().root if is_inside_tree() else null
	if fullscreen:
		if win:
			win.mode = Window.MODE_FULLSCREEN
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		var was_full := (win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN) if win else false
		if win:
			win.mode = Window.MODE_WINDOWED
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if was_full:
			# (out of fullscreen the window manager puts the window back by itself - resized now, mid-way,
			# it was a 0.75 s frame: sized once it's back, only if it isn't the size picked)
			set_meta("size_when_back", true)
		else:
			_resize_window.call_deferred()   # (after the mode change has taken effect)
	_apply_render_scale()


## How the frame is drawn - always the same way, windowed or fullscreen: at the resolution picked (never
## more than the screen), laid out as ever (`base`, the project's size), scaled to fill the window -
## [the drawing size, the 2D scale inside it]. (One way always: going in or out of fullscreen changes only
## the window - switching the stretch itself laid every text out again, a 0.6 s frame.)
static func frame_plan(full: bool, res: Vector2i, screen: Vector2i, base: Vector2i) -> Array:
	var r := res
	if screen.x > 0 and screen.y > 0:
		r = Vector2i(mini(res.x, screen.x), mini(res.y, screen.y))
	if base.y <= 0 or r.y <= 0:
		return [base, 1.0]
	return [r, float(r.y) / base.y]


## The frame drawn by frame_plan - and the setting kept true to the window: left fullscreen (or put in it)
## some other way - the window manager's keys - the setting follows, saved, and the menus show it.
func _apply_render_scale() -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	if not root.size_changed.is_connected(_window_changed):
		root.size_changed.connect(_window_changed)   # (self-healing: connected on the first apply)
	var base := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width", 1920)), int(ProjectSettings.get_setting("display/window/size/viewport_height", 1080)))
	var plan := frame_plan(fullscreen and not on_web(), resolution, DisplayServer.screen_get_size(DisplayServer.window_get_current_screen()), base)
	root.scaling_3d_scale = 1.0
	if root.content_scale_mode != Window.CONTENT_SCALE_MODE_VIEWPORT:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	if root.content_scale_size != (plan[0] as Vector2i):
		root.content_scale_size = plan[0]
	if not is_equal_approx(root.content_scale_factor, plan[1]):
		root.content_scale_factor = plan[1]


signal display_changed   # (fullscreen or the resolution changed - the settings page shows it)


## (four times a second) The window as it really is: drawing at a fixed size, the game hears no resize when
## only the window changes - fullscreen left with the window manager's keys is found here.
func _process(_d: float) -> void:
	var now := Time.get_ticks_msec()
	if now - int(get_meta("window_check_at", 0)) < 250:
		return
	set_meta("window_check_at", now)
	_window_changed()


func _window_changed() -> void:
	if on_web() or DisplayServer.get_name() == "headless":
		return
	var m := DisplayServer.window_get_mode()
	var full := m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	var root := get_tree().root
	var os_size := DisplayServer.window_get_size()
	if not full and m == DisplayServer.WINDOW_MODE_WINDOWED and root.size != os_size and os_size.x > 0:
		root.size = os_size   # (the window's real size: frames drawn at what it shows, never more)
	if not full and has_meta("size_when_back") and os_size.x > 0 and os_size.x < DisplayServer.screen_get_size().x:
		remove_meta("size_when_back")
		if os_size != resolution:
			_resize_window.call_deferred()   # (back from fullscreen at another size than the one picked)
	if full != fullscreen:
		fullscreen = full
		_apply_render_scale()
		save_settings()
		display_changed.emit()


func _resize_window() -> void:
	# Don't open a window bigger than the screen (e.g. 1920x1080 on a laptop).
	var fits := available_resolutions()
	var size := resolution if resolution in fits else fits[-1]
	var screen := DisplayServer.window_get_current_screen()
	var origin := DisplayServer.screen_get_position(screen)
	var screen_size := DisplayServer.screen_get_size(screen)
	var at := window_at_arg()
	var pos := at if at != Vector2i(-1, -1) else origin + (screen_size - size) / 2
	pos = on_screen(pos, size, DisplayServer.screen_get_usable_rect(screen))
	if is_inside_tree():
		var win := get_tree().root
		# (only what's not so already: out of fullscreen the window comes back at its size and place by itself -
		# setting them again then waited on the window manager, a 0.6 s frame)
		if win.size != size:
			win.size = size   # (the game's window: its frames drawn at this size)
			win.position = pos
		elif at != Vector2i(-1, -1) and win.position != pos:
			win.position = pos
	else:
		DisplayServer.window_set_size(size)
		DisplayServer.window_set_position(pos)


## Where a window of `size` at `pos` goes so as much of it as can is on the screen's usable part (`usable`:
## the screen less its panels) - a window the size of the resolution picked, asked for at the bottom-left,
## moved up instead of left hanging off the screen.
static func on_screen(pos: Vector2i, size: Vector2i, usable: Rect2i) -> Vector2i:
	if usable.size.x <= 0 or usable.size.y <= 0:
		return pos
	var hi := usable.end - size
	return Vector2i(clampi(pos.x, usable.position.x, maxi(usable.position.x, hi.x)), clampi(pos.y, usable.position.y, maxi(usable.position.y, hi.y)))


## `-- --window-at=X,Y` on the command line (playtests): the window goes there
## instead of the screen's centre. (-1, -1) if not given.
## The user arg --mute: the master volume at zero for this run (playtests).
static func muted_arg() -> bool:
	return "--mute" in OS.get_cmdline_user_args()


## The user arg --bot: a window opened by Claude's tools (tests, tours, shots):
## it never takes the keyboard focus, and the 3D game doesn't capture the
## mouse in it - the user works on undisturbed.
static func bot_arg() -> bool:
	return "--bot" in OS.get_cmdline_user_args()


## A window of Claude's (`--bot`): a normal window - framed, in the taskbar - that never takes your focus. It's made
## minimized (its user folder's bot_override.cfg - project.godot's config/project_settings_override - sets the window
## mode before the window exists: the window manager focuses a window that appears normally), then shown again behind
## your windows a few frames on. (Not WINDOW_FLAG_NO_FOCUS: on X11 that makes it a frameless utility window, out of the
## taskbar.)
func _bot_window() -> void:
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_MINIMIZED:
		return
	for k in 3:
		await get_tree().process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


## Where this run's window goes (the rule, since 2026-12-04: Claude's windows at the upper-left, your
## playtests at the lower-left - the rest of the screen left to what you're working on):
## `--window-at=X,Y` there; else `--bot` (Claude's tools) the upper-left, `--playtest` (a playtest opened
## for you) the lower-left - _resize_window keeps it on the screen, above the panel. (-1, -1): the centre.
static func window_at_arg() -> Vector2i:
	return window_at(OS.get_cmdline_user_args())


const UP_LEFT := Vector2i(0, 30)
const LOW_LEFT := Vector2i(0, 1 << 20)   # (as low as the screen lets it: on_screen brings it up to fit)

static func window_at(args: PackedStringArray) -> Vector2i:
	for a in args:
		if a.begins_with("--window-at="):
			var xy := a.trim_prefix("--window-at=").split(",")
			if xy.size() == 2:
				return Vector2i(int(xy[0]), int(xy[1]))
	if "--bot" in args:
		return UP_LEFT
	if "--playtest" in args:
		return LOW_LEFT
	return Vector2i(-1, -1)


# --- Saving ----------------------------------------------------------------------

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "resolution", resolution)
	cfg.set_value("display", "fullscreen", fullscreen)
	for category in text_scale:
		cfg.set_value("text", category, text_scale[category])
	for k in VOLUMES:
		cfg.set_value("audio", k, volume(k))
	cfg.set_value("display", "fps_counter", fps_counter)
	cfg.set_value("display", "hud_clear", hud_clear())
	cfg.set_value("display", "character_graphics", character_graphics)
	cfg.set_value("display", "terrain_3d", terrain_3d)
	cfg.set_value("display", "antialias", antialias)
	cfg.set_value("display", "shadows", shadows())
	cfg.set_value("display", "detail_web" if on_web() else "detail", detail)   # (the web's own key: its default became Fast - the old default saved under "detail" isn't carried over)
	cfg.set_value("game", "autosave_minutes", autosave_minutes)
	cfg.set_value("game", "autosave_events", autosave_events)
	cfg.set_value("game", "day_length", day_length)
	for k in MOUSE:
		cfg.set_value("mouse", k, mouse(k))
	cfg.set_value("crt", "on", crt_on)
	cfg.set_value("crt", "attract", crt_attract)
	for k in crt:
		cfg.set_value("crt", k, crt[k])
	cfg.save(PATH)


## The first run on a phone: the text a size up (a 1080-line screen a few inches across).
const PHONE_TEXT := {"hud": 1.3, "dialogue": 1.3, "menu": 1.25, "world": 1.2}

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		if on_phone():
			text_scale.merge(PHONE_TEXT, true)
		return
	resolution = cfg.get_value("display", "resolution", resolution)
	fullscreen = cfg.get_value("display", "fullscreen", fullscreen)
	for category in text_scale:
		text_scale[category] = clampf(float(cfg.get_value("text", category, 1.0)), TEXT_SCALE_MIN, TEXT_SCALE_MAX)
	for k in VOLUMES:
		set(k + "_volume", clampf(float(cfg.get_value("audio", k, VOLUME_DEFAULTS[k])), 0.0, 1.0))
	fps_counter = bool(cfg.get_value("display", "fps_counter", fps_counter_default()))
	set_meta("hud_clear", clampf(float(cfg.get_value("display", "hud_clear", HUD_CLEAR)), 0.0, HUD_CLEAR_MAX))
	character_graphics = str(cfg.get_value("display", "character_graphics", "3d"))
	if not CHARACTER_GRAPHICS.any(func(m): return m[0] == character_graphics):
		character_graphics = "3d"
	_apply_character_graphics()
	terrain_3d = bool(cfg.get_value("display", "terrain_3d", true))
	antialias = str(cfg.get_value("display", "antialias", ANTIALIAS_DEFAULT))
	apply_antialias.call_deferred()
	set_meta("shadows", str(cfg.get_value("display", "shadows", SHADOWS_DEFAULT)))
	if not SHADOW_SPECS.has(shadows()):
		set_meta("shadows", SHADOWS_DEFAULT)
	apply_shadows.call_deferred()
	detail = float(cfg.get_value("display", "detail_web" if on_web() else "detail", detail_default()))
	if not DETAILS.any(func(d): return is_equal_approx(float(d[0]), detail)):
		detail = detail_default()
	apply_detail.call_deferred()
	pass
	autosave_minutes = int(cfg.get_value("game", "autosave_minutes", AUTOSAVE_DEFAULT))
	if not autosave_minutes in AUTOSAVE_CHOICES:
		autosave_minutes = AUTOSAVE_DEFAULT
	autosave_events = bool(cfg.get_value("game", "autosave_events", true))
	for k in MOUSE:
		set_meta("mouse_" + k, clampf(float(cfg.get_value("mouse", k, MOUSE[k][1])), float(MOUSE[k][2]), float(MOUSE[k][3])))
	day_length = float(cfg.get_value("game", "day_length", DAY_LENGTH_DEFAULT))
	if not DAY_LENGTHS.any(func(d): return is_equal_approx(float(d[0]), day_length)):
		day_length = DAY_LENGTH_DEFAULT
	crt_on = bool(cfg.get_value("crt", "on", CRT_ON_DEFAULT))
	crt_attract = bool(cfg.get_value("crt", "attract", CRT_ATTRACT_DEFAULT))
	for p in CRT_PARAMS:
		crt[p[0]] = clampf(float(cfg.get_value("crt", p[0], p[5])), p[2], p[3])
