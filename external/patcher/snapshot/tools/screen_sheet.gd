extends SceneTree
## Makes assets/textures/screens.png - what every lit display in the 3D world shows (EmpireKit.SCREEN: the ports' terminals,
## the ships' consoles, the wall boards; shaders/world/screens.gdshaderinc picks a picture of the sheet and brings it to life).
## Red: the lines, in the game's orange; green: the bright marks and names; blue: a bar that moves - how high up it is, 0..1.
## Run again after a change here, then import:
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/screen_sheet.gd -- --bot --mute

func _init() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(4096, 2560)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.size = vp.size
	vp.add_child(back)
	vp.add_child((load("res://tools/screen_sheet_art.gd") as GDScript).new())
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	print("screens.png: ", img.save_png("res://assets/textures/screens.png"))
	quit()
