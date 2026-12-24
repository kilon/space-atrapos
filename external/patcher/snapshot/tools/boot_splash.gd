extends SceneTree
## Makes assets/boot_splash.png - what the engine shows before the game's first scene is up: the start's loading screen
## (scripts/ui/load_screen.gd) as it begins, so the one becomes the other unseen. Run again when that screen's look
## changes, then import:  godot --path . --position 0,30 --resolution 1600x900 -s tools/boot_splash.gd -- --bot --mute


func _init() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var steps: GDScript = load("res://scripts/core/load_steps.gd")
	steps.call("start", "start")
	var s: Control = load("res://scripts/ui/load_screen.gd").new()
	s.set("title", "Space Atrapos")
	s.set("splash", true)
	vp.add_child(s)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	print(vp.get_texture().get_image().save_png("res://assets/boot_splash.png"))
	quit()
