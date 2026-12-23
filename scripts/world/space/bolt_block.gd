extends RefCounted
## What stops a shot on a world before it reaches anyone (CosmosBolt.step: a target behind it is safe - the shot strikes
## this): a pirate camp's palisade, gate leaves and bigger props (PirateDirector.bolt_t), a town's buildings and the
## farmland's (CosmosSolids.cam_hit), a harbour, a sea ship, a river barge, a farm vehicle (their cam_hit), and tree
## trunks and boulders (the planet's rocks_near - upright cylinders). The ground, bridges, landed hulls, what you've built
## and dungeons are CosmosBolt's own checks. In space: nothing here. Static; no class name - loaded by path (live code).

const ROCK_KEY := "bolt"
## cam_solid nodes whose own cam_hit is a solid outside worth stopping a shot (not interiors - their walls hold the
## camera in, a shot fired inside them would stop at once; not creatures - they're targets).
const SOLID_DIRS := ["/sea/", "farm_vehicle"]


## The distance along a + dir * s (s up to `limit`) to the first thing in the way, or INF.
static func block_t(c: Node, a: Vector3, dir: Vector3, limit: float, rocks := true, over: CosmosPlanet = null) -> float:
	if c == null or limit <= 0.0:
		return INF
	var best := INF
	var pl: CosmosPlanet = over if over != null else (c.planet_below(a, 60.0) if c.has_method("planet_below") else null)   # (`over`: its world, when the caller has it)
	if pl == null:
		return INF
	var mid := a + dir * (limit * 0.5)
	# A pirate camp's parts.
	var pd := c.get_node_or_null("PirateDirector")
	if pd and pd.has_method("bolt_t"):
		best = minf(best, pd.bolt_t(pl, a, dir, minf(limit, best)))
	# A town's buildings.
	if c.has_method("town_at"):
		var tn: CosmosTown = c.town_at(pl, mid)
		if tn:
			best = minf(best, tn.cam_hit(a, dir, minf(limit, best)))
	# The farmland's buildings.
	var farms := c.get_node_or_null("Farmland")
	if farms and farms.has_method("_live"):
		for s in farms._live():
			if not is_instance_valid(s) or s.get_parent() != pl or (s as Node3D).global_position.distance_to(mid) > limit * 0.5 + 120.0:
				continue
			for b in s.buildings():
				if is_instance_valid(b) and (b as Node3D).global_position.distance_to(mid) < limit * 0.5 + 40.0:
					best = minf(best, b.cam_hit(a, dir, minf(limit, best)))
	# Harbours, sea ships, barges, farm vehicles.
	for n in c.get_tree().get_nodes_in_group("cam_solid"):
		var n3 := n as Node3D
		if n3 == null or not n3.has_method("cam_hit") or not n3.is_visible_in_tree():
			continue
		var sc: Script = n3.get_script()
		var path := sc.resource_path if sc else ""
		var ok := false
		for d: String in SOLID_DIRS:
			if path.contains(d):
				ok = true
				break
		if not ok:
			continue
		if n3.global_position.distance_to(mid) > float(n3.get_meta("cam_reach", 600.0)) + limit * 0.5:
			continue
		best = minf(best, n3.cam_hit(a, dir, minf(limit, best)))
	# Tree trunks and boulders (upright cylinders: [centre, radius, height] planet-local) - not when the caller has its own
	# (ClimbProbe: boulders as they're shaped).
	if not rocks:
		return best
	var la := pl.to_local(a)
	var ld := pl.global_basis.inverse() * dir
	var up := pl.to_local(mid).normalized()
	for rk in pl.rocks_near(pl.to_local(mid), limit * 0.5 + 2.0, ROCK_KEY):
		var h := float(rk[2])
		if h < 0.4:
			continue   # (low ones: over them)
		var t := _cylinder(la, ld, rk[0], float(rk[1]), h, up, minf(limit, best))
		best = minf(best, t)
	return best


## Where a ray (o + d * s) enters an upright cylinder (base `c`, radius r, height h along `up`) - its side or its flat
## top - or INF; from inside: INF.
static func _cylinder(o: Vector3, d: Vector3, c: Vector3, r: float, h: float, up: Vector3, limit: float) -> float:
	var v := o - c
	var best := INF
	# Its top: a ray coming down onto it from over it (a shot from above; a climber's hand, feet onto a boulder's top).
	var dy := d.dot(up)
	var oy := v.dot(up)
	if dy < -1e-6 and oy > h:
		var tt := (h - oy) / dy
		if tt >= 0.0 and tt <= limit:
			var q := v + d * tt
			if (q - up * q.dot(up)).length() <= r:
				best = tt
	var vf := v - up * oy
	var df := d - up * dy
	var A := df.length_squared()
	if A < 1e-8:
		return best
	var B := 2.0 * vf.dot(df)
	var C := vf.length_squared() - r * r
	if C <= 0.0:
		return best   # (from inside its radius: only its top)
	var disc := B * B - 4.0 * A * C
	if disc < 0.0:
		return best
	var t := (-B - sqrt(disc)) / (2.0 * A)
	if t < 0.0 or t > limit:
		return best
	var y := (v + d * t).dot(up)
	return minf(best, t) if y > -0.3 and y < h else best
