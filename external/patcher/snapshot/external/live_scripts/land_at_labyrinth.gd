## You on foot set down on the ground in front of the Labyrinth's mouth (on whichever of the system's worlds has it), facing it,
## the debug hover off. Run after mega_route.gd (the megaship carries what's near it when it moves).
## python3 tools/live.py run -f external/live_scripts/land_at_labyrinth.gd
func run():
	var w = tree.current_scene.get("walker")
	if w == null or w.planet == null:
		return "not on foot on a world"
	var pl = null
	var cave = null
	for p in tree.current_scene.planets:
		for c in p.shape.caves:
			if c.get("labyrinth", false):
				cave = c
				pl = p
	if cave == null:
		return "no Labyrinth in this system"
	w.planet = pl
	w.remove_meta("jet_top")
	w._read_jet()
	w._flying = false
	var way: Vector3 = cave["way"]
	var r: float = pl.radius
	var dir: Vector3 = ((cave["mouth"] as Vector3).normalized() * r - way * 30.0).normalized()
	var h: float = pl.shape.height(dir)
	w.velocity = Vector3.ZERO
	w.global_position = pl.global_transform * (dir * (r + h + 1.0))
	var up: Vector3 = (w.global_position - pl.global_position).normalized()
	var face: Vector3 = pl.global_basis * way
	face = (face - up * face.dot(up)).normalized()
	w.global_basis = Basis.looking_at(face, up)
	return "set down on %s, 30 m before the Labyrinth's mouth (ground %.0f m)" % [str(pl.name), h]
