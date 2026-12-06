extends SceneTree
## Playtest by hand: a new game on foot on Amnissos, set down in front of the Labyrinth's great cavern at the foot of its
## cliff, facing in -
## in daylight (the clock turned on till the sun's high over it), and immortal (your health and shield kept full every
## frame: its dead still hit you, they just can't down you).
## Walk in; close the game to end.
##   godot --path . -s external/playtests/play_labyrinth.gd -- --playtest --mute --live

const OUT := 30.0   # m out from the cliff's foot


func _init() -> void:
	await process_frame
	var art = root.get_node("ProcArt")
	while not art.ready_done:
		await process_frame
	var gal = root.get_node("Galaxy")
	gal.new_game(false)   # (the whole galaxy, running: its clock, its days)
	var CG = load("res://scripts/world/game/cosmos_game.gd")
	CG.begin(false)
	CG.start_on_foot()
	var CS = load("res://scripts/world/space/cosmos.gd")
	change_scene_to_file(CS.SCENE)
	var c = null
	while c == null or not c.has_method("build_settled") or not c.build_settled():
		await process_frame
		c = current_scene
	var pl = null
	for p in c.planets:
		if str(p.rec.get("name", "")) == "Amnissos":
			pl = p
	if pl == null:
		print("PLAYTEST: no Amnissos here")
		return
	while not pl.caves_ready:
		await process_frame
	var site := {}
	for e in c.dungeons_of(pl):
		if e[0].get("labyrinth", false):
			site = e[0]
	if site.is_empty():
		print("PLAYTEST: no Labyrinth found on Amnissos")
		return
	while c.walker == null:
		await process_frame
	var w = c.walker
	var dg: Dictionary = site["dungeon"]
	var mouth: Vector3 = dg["mouth"]
	var way: Vector3 = (dg["way"] as Vector3).normalized()
	var u: Vector3 = (mouth - way * OUT).normalized()
	var up_k: float = pl.radius + w.floor_at(u * pl.radius) + 0.3
	w.set_deck(null)
	w.planet = pl
	w.velocity = Vector3.ZERO
	w.global_position = pl.to_global(u * up_k)
	w.heading = pl.global_basis * (way - u * way.dot(u)).normalized()
	var CP = load("res://scripts/world/space/cosmos_planet.gd")   # (by path: a class_name named here fails the -s script)
	for k in 48:   # (day: the clock on a half-hour at a time till the sun's well up over the mouth)
		var up: Vector3 = (w.global_position - pl.global_position).normalized()
		if up.dot(pl.sun_dir.normalized()) > 0.7:   # (sun_dir: towards its star)
			break
		CP._clk[1] = float(CP._clk[1]) + pl.day_len / 48.0
		c._orbit_t = -1.0
		await process_frame
		await process_frame
	print("PLAYTEST: outside the Labyrinth's mouth on Amnissos - immortal; close the game to end")
	while is_instance_valid(c) and is_instance_valid(w):
		w.hp = w.MAX_HP
		w.shield = w.max_shield
		w.downed = false
		await process_frame
