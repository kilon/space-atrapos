extends CanvasLayer
## The game's start (scenes/ui/boot.tscn, the project's first scene): the loading screen up as soon as the engine and the
## autoloads are, and behind it what the title needs, a step at a time (load_steps.gd's "start"): the title's scene and
## its scripts on a loader thread; the big shaders (ProcArt: a few a frame); the menu set up. Then the title, already
## drawn under it, comes through. The world's code (late.gd) begins compiling as soon as the title's own scripts are in -
## not once the title's up, as before (2026-12-24): 2 s sooner for whoever presses Continue at once.
## On the root (over the scene change). Keys and clicks stop here meanwhile.

const STEPS := preload("res://scripts/core/load_steps.gd")
const LATE := preload("res://scripts/core/late.gd")
const TITLE := "res://scenes/ui/main_menu.tscn"
## What the title loads as it's set up, in before the world's code: one script compiling holds every other script's load.
const AHEAD := ["res://scripts/ui/title_flight.gd", "res://scripts/core/cache_janitor.gd", "res://scripts/core/memory_back.gd",
	"res://scripts/editor/mesh/curve/cage_prefs.gd"]

var _screen: Control
var _closing := false


func _ready() -> void:
	name = "BootVeil"
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS
	STEPS.start("start")
	_screen = load("res://scripts/ui/load_screen.gd").new()
	_screen.set("title", "Space Atrapos")
	add_child(_screen)
	_go()


func _input(event: InputEvent) -> void:
	if not _closing and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()   # (the title waits under it)


func _go() -> void:
	var tree := get_tree()
	STEPS.note("title")
	await tree.process_frame
	await tree.process_frame   # (on your screen first)
	var paths: Array = [TITLE] + AHEAD
	for p: String in paths:
		ResourceLoader.load_threaded_request(p)
	var kept: Array = []
	for i in paths.size():
		while ResourceLoader.load_threaded_get_status(paths[i]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			STEPS.note("title", i, paths.size())
			await tree.process_frame
		kept.append(ResourceLoader.load_threaded_get(paths[i]))
	Engine.set_meta("title_ahead", kept.slice(1))   # (kept: loaded once a run)
	LATE.hold(false)
	LATE.begin()
	while not ProcArt.boot_shaders.is_empty() and ProcArt.boot_shaders[0] < ProcArt.boot_shaders[1]:
		STEPS.note("shaders", ProcArt.boot_shaders[0], ProcArt.boot_shaders[1], ProcArt.boot_shaders[2])
		await tree.process_frame
	STEPS.note("menu")
	await tree.process_frame
	if kept[0] is PackedScene:
		tree.change_scene_to_packed(kept[0])
	else:
		tree.change_scene_to_file(TITLE)
	for i in 4:   # (the title set up, its first frames drawn under it)
		await tree.process_frame
	STEPS.finish()
	_closing = true
	var tw := create_tween()
	tw.tween_property(_screen, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)
