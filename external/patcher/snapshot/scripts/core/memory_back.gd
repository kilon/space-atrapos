extends RefCounted
## Memory the game has freed but the C library still keeps for itself, given back to the system (Linux: 0.3 GB in a game,
## 0.5 GB back at the title; Windows does it by itself) - on a worker, 30-45 ms, asked for where nothing's played: a
## loading screen closing, the title. The native library does it (AtrMemory); without it, nothing. No class name: preload it.

const NATIVE := preload("res://scripts/core/native.gd")


static func soon(after_s := 0.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if after_s > 0.0:
		await tree.create_timer(after_s, true, false, true).timeout
	if tree.has_meta("quitting"):
		return
	var nat: RefCounted = NATIVE.make(&"AtrMemory")
	if nat != null:
		Jobs.drop(Jobs.add(func(): nat.trim(), false, "memory given back"))
