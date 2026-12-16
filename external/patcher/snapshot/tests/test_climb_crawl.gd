extends "res://tests/test_cosmos.gd"
## Climbing (ClimbCrawl): smooth - no jitter, no jumps. Up a town's palace wall, along it, over its top: each frame's
## move no more than the crawl's speed allows (plus its pull to the surface), the surface's normal and the body's turn
## changing a little a frame, the head not flipping about.


func test_climbing_is_smooth() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var i := -1
	for k in c.planets.size():
		if not c.planets[k].towns.is_empty():
			i = k
			break
	check(i >= 0, "a world with towns")
	if i < 0:
		c.queue_free()
		return
	var pl: CosmosPlanet = c.planets[i]
	var s: Dictionary = pl.towns[0]
	var xf := CosmosTown.frame(s, pl.radius)
	c.warp_to(i, 30.0, 0.0, 0.0, pl.dir_world((xf * Vector3(123, 0, 0)).normalized()))
	c._towns_tick()
	var t: CosmosTown = c._towns[pl][0]
	for k in patience(6000):
		if t.poll():
			break
		await tree.process_frame
	c.land()
	for k in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	var w := c.walker
	w.global_position = t.to_global(Vector3(-5, 0.1, -20))
	w.velocity = Vector3.ZERO
	for k in 240:
		w.heading = -t.global_basis.x
		w._process(1.0 / 30.0)
	w.drive = {"move": Vector2(0, 1), "jump": true}
	w._process(1.0 / 30.0)
	check(w.climbing, "holding on to the wing's wall")
	var stats := {"jump": 0.0, "dn": 0.0, "dq": 0.0, "dup": 0.0, "frames": 0}
	var legs := [[Vector2(0, 1), 50], [Vector2(1, 0), 40], [Vector2(-1, 0.6), 40], [Vector2(0, 1), 200]]
	var prev_p := Vector3.INF
	var prev_n := Vector3.ZERO
	var prev_q := Quaternion.IDENTITY
	var prev_up := Vector3.ZERO
	var worst := []
	for leg: Array in legs:
		w.drive = {"move": leg[0]}
		for k in int(leg[1]):
			w.heading = -t.global_basis.x
			w._process(1.0 / 30.0)
			if not w.climbing:
				prev_p = Vector3.INF
				continue
			var p := t.to_local(w.global_position)
			var n: Vector3 = t.global_basis.inverse() * (w.get_meta("crawl_n", Vector3.ZERO) as Vector3)
			var q: Quaternion = w.get_meta("crawl_q", Quaternion.IDENTITY)
			var hu: Vector3 = t.global_basis.inverse() * (w.get_meta("crawl_up", Vector3.ZERO) as Vector3)
			if prev_p != Vector3.INF:
				var j := p.distance_to(prev_p) / (1.0 / 30.0)
				if j > stats["jump"]:
					stats["jump"] = j
					worst = [leg[0], k, p, prev_p, n, prev_n]
				stats["dn"] = maxf(stats["dn"], rad_to_deg(n.angle_to(prev_n)))
				stats["dq"] = maxf(stats["dq"], rad_to_deg(q.angle_to(prev_q)))
				if hu.length() > 0.5 and prev_up.length() > 0.5:
					stats["dup"] = maxf(stats["dup"], rad_to_deg(hu.angle_to(prev_up)))
				stats["frames"] += 1
			prev_p = p
			prev_n = n
			prev_q = q
			prev_up = hu
	var fast: float = load("res://scripts/world/player/climb_crawl.gd").FAST
	check(stats["frames"] > 60, "climbed for a while (%d frames)" % stats["frames"])
	check(stats["jump"] < fast * 1.6, "no jumps: the fastest frame %.1f m/s (%s)" % [stats["jump"], str(worst)])
	check(stats["dn"] < 25.0, "the surface's normal steady (%.1f° a frame at most)" % stats["dn"])
	check(stats["dq"] < 12.0, "the body turning smoothly (%.1f° a frame at most)" % stats["dq"])
	check(stats["dup"] < 25.0, "the head not flipping about (%.1f° a frame at most)" % stats["dup"])
	w.drive = {}
	c.queue_free()
	await _frames(2)
