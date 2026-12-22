extends TestCase
## The Aesculapian snake's own attack (CosmosCreature._cobra, creature.gdshader's `cobra`): squaring up it rears with its
## hood spread; a bite throws its front out with the jaw wide, then draws it back.


func test_strike() -> void:
	var cr := CosmosCreature.new()
	cr.setup(CosmosFauna.species("snake", RandomNumberGenerator.new()), null, 5)
	tree.root.add_child(cr)
	cr.set_process(false)
	await tree.process_frame
	for i in 60:
		cr.animate(1.0 / 60.0, 0.0, true, false)
	var rest: Vector4 = cr._mat.get_shader_parameter("cobra")
	check(rest.x < 0.1 and rest.y == 0.0 and rest.w == 0.0, "at rest: low, its mouth shut (%s)" % rest)
	var most := Vector4()
	var last := 0.0
	var shut := true
	for i in 200:
		cr.animate(1.0 / 60.0, 0.0, false, true)
		var c: Vector4 = cr._mat.get_shader_parameter("cobra")
		most = most.max(c)
		shut = shut and (c.y > 0.0 or c.w < 0.45)   # (parted as it winds up, hissing)
		last = c.y
	check(most.x > 0.5 and most.z > 0.8, "squaring up: reared, its hood spread (%s)" % most)
	check(most.y > 0.95 and most.w > 0.8, "the strike: thrown out, its jaw wide (%s)" % most)
	check(shut, "its jaw wide only as it strikes")
	check((cr._mat.get_shader_parameter("cobra_c") as Vector4).y > 0.0, "its shader told where its neck stands")
	cr.queue_free()
	await tree.process_frame


## Its strike in the hunt: nothing while it winds up, the bite as it lands; stepped away from in time - a miss.
func test_blow_lands_after_its_wind_up() -> void:
	var cr := CosmosCreature.new()
	cr.setup(CosmosFauna.species("snake", RandomNumberGenerator.new()), null, 5)
	tree.root.add_child(cr)
	cr.set_process(false)
	var foe := CosmosCreature.new()
	foe.setup(CosmosFauna.species("goat", RandomNumberGenerator.new()), null, 6)
	tree.root.add_child(foe)
	foe.set_process(false)
	await tree.process_frame
	var hits := []
	for dodge: bool in [false, true]:
		cr._bite_cd = 0.0
		foe.hp = 1000.0
		var at := -1.0
		for i in 150:
			var d := 9.0 if dodge and i > 20 else 3.0
			cr._snake_blow(foe, d, 3.5, Vector3.FORWARD, 7.0)
			cr.animate(1.0 / 60.0, 0.0, true, false)
			if at < 0.0 and foe.hp < 1000.0:
				at = i / 60.0
			cr._bite_cd = maxf(cr._bite_cd, 0.1)
		hits.append(at)
	check(hits[0] > 0.45 and hits[0] < 0.75, "the bite lands as the strike does (%.2f s)" % hits[0])
	check(hits[1] < 0.0, "out of reach in time: it bites the air")
	cr.queue_free()
	foe.queue_free()
	await tree.process_frame
