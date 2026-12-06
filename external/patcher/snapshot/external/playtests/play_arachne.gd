extends SceneTree
## Playtest by hand: a new game (in your ship), dropped into the home gas giant's air on its night side, under the
## cloud deck - Arachne shows on a stroke a few seconds in, then about every 20 s (the game's own wait is 40-95 s).
## Fly about; close the game to end.
##   godot --path . -s external/playtests/play_arachne.gd -- --playtest --mute --live

const AGAIN := 20.0
const DEPTH_K := 0.1


func _init() -> void:
	await process_frame
	var art = root.get_node("ProcArt")
	while not art.ready_done:
		await process_frame
	var gal = root.get_node("Galaxy")
	gal._new_game_begin(true, false)
	load("res://scripts/world/game/cosmos_game.gd").begin(false)
	var CS = load("res://scripts/world/space/cosmos.gd")
	change_scene_to_file(CS.SCENE)
	var c = null
	while c == null or not c.has_method("build_settled") or not c.build_settled():
		await process_frame
		c = current_scene
	var pl = null
	for p in c.planets:
		if p.shape.kind == "gas":
			pl = p
	if pl == null:
		print("PLAYTEST: no gas giant here")
		return
	var ship = c.ship
	var up: Vector3 = -pl.sun_dir.normalized()
	ship.global_position = pl.global_position + up * (pl.radius * (1.0 - DEPTH_K))
	ship.velocity = Vector3.ZERO
	print("PLAYTEST: in the gas giant's night, %d m deep - Arachne in a few seconds, then every ~%d s" % [int(pl.radius * DEPTH_K), int(AGAIN)])
	var ar = c.gas.arachne()
	var shown := 0
	while is_instance_valid(c):
		await process_frame
		var most := 6.0 if shown == 0 else AGAIN
		if ar._counting and ar.t < 0.0 and ar._wait > most:
			ar._wait = most
		if ar.t >= 0.0 and ar.t < 0.05:
			shown += 1
			print("PLAYTEST: Arachne shown (%d)" % shown)
