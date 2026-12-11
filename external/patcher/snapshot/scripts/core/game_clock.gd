extends Node
## The world's clock for the shaders (global shader parameter `game_time`, project.godot's [shader_globals]): the
## seconds the game has run, standing still while the tree is paused - the Esc menu, a talk, the Automaton. Every
## 3D world shader animates by it (clouds, water, trees in the wind, lights, engines, creatures) instead of TIME, the
## engine's clock, which runs on through a pause. Wraps at an hour like TIME. Settings makes it (a child, "GameClock").

var t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# (made at start from project.godot; a game started before it existed gets it here, once)
	if not ProjectSettings.has_setting("shader_globals/game_time") and not Engine.has_meta("game_time_added"):
		Engine.set_meta("game_time_added", true)
		RenderingServer.global_shader_parameter_add("game_time", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)


	load("res://scripts/world/life/ambient_clips.gd").ensure()   # (the ambient motion clips' globals: amb_*)


func _process(delta: float) -> void:
	t = fmod(t + delta, 3600.0)
	RenderingServer.global_shader_parameter_set("game_time", t)


## Makes it under `host` when missing (Settings at start; a live reload calls it too).
static func ensure(host: Node) -> void:
	if host.get_node_or_null("GameClock") == null:
		var n: Node = load("res://scripts/core/game_clock.gd").new()
		n.name = "GameClock"
		host.add_child(n)
