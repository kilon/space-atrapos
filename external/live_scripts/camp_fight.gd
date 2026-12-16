## A new game (if none) and you on foot 30 m from the first pirate camp of the system, made tough (hp 100000) - to watch
## them fight: press in, take cover, throw shock grenades. Run it twice: once to start the game, again once it's loaded.
## python3 tools/live.py run -f external/live_scripts/camp_fight.gd
func run():
	var c = tree.current_scene
	if c == null or not c.has_method("walker_bumps"):
		tree.current_scene.call("_on_space3d", false)   # (the title's New game)
		return "starting a new game - run again once it's in"
	for i in c.planets.size():
		var pl = c.planets[i]
		var camps: Array = c.camps_of(pl)
		if camps.is_empty():
			continue
		if c.walker == null or c.walker.planet == null:
			c.warp_to(i, 40.0, 0.0, 0.0, c.land_up(i))
			c.land()
			for k in 200:
				c.ship._process(1.0 / 30.0)
			c.disembark()
		var w = c.walker
		var camp: Vector3 = camps[0][0]
		var d := camp.normalized()
		var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var at := (camp + t * 30.0).normalized()
		w.planet = pl
		w.velocity = Vector3.ZERO
		w.global_position = pl.to_global(at * (pl.radius + w.floor_at(at * pl.radius) + 0.05))
		var up: Vector3 = (w.global_position - pl.global_position).normalized()
		var face: Vector3 = pl.to_global(camp) - w.global_position
		face = (face - up * face.dot(up)).normalized()
		w.global_basis = Basis.looking_at(face, up)
		w.hp = 100000.0
		return "on foot 30 m from a camp on %s" % pl.name
	return "no camp in this system"
