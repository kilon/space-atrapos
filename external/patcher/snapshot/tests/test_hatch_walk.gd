extends TestCase
## A ship's cargo hatch on foot (cargo_hatch.gd; Cosmos's walker - cw_foot): its two leaves and its frame solid at
## every point of their swing - walked into shut, walked into folded back, caught in the swing and pushed clear (never
## into the corner against the hull); open, its stair let down and its sill a floor - walked up from the ground, in
## through the passage onto the ship's insides, back out and down again.

const HATCH := "res://scripts/world/models/cargo_hatch.gd"
const DT := 1.0 / 30.0
const R := 0.4   # (someone's body's radius - about CosmosWalker.BODY_R)


func setup() -> void:
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func _ship(emp: String, design: String) -> CosmosNpcShip:
	var s := CosmosNpcShip.new()
	tree.root.add_child(s)
	s.setup("trader", null, 5, emp, "trader", design)
	return s


## Walked from `from` along `dir` (ship space, at the sill's height) `frames` steps of 5 cm, pushed out of the hatch's
## parts each step: where it ends.
func _walk_into(s: Node3D, from: Vector3, dir: Vector3, frames: int) -> Vector3:
	var H := load(HATCH)
	var p := from
	for k in frames:
		p += dir * 0.05
		p += H.push(s, p, R)
	return p


func test_its_leaves_and_frame_stop_you() -> void:
	for pair in [["minoa", "traced_minoa_lily"], ["", "traced_drifter"]]:
		var s := _ship(pair[0], pair[1])
		var tag: String = pair[1]
		var H := load(HATCH)
		var hc: Dictionary = H.hatch_of(s)
		if not check(not hc.is_empty(), "%s: a cargo hatch" % tag):
			s.free()
			continue
		var cd := s.cargo_door()
		var at: Vector3 = cd["at"]
		var y0 := at.y
		var face: float = at.x + H.LEAF_GAP + H.LEAF_T   # (the shut leaves' outer face)
		# Shut: walked straight at them, outside the doorway's middle - stopped at their face.
		s.set_meta("cargo_k", 0.0)
		var p: Vector3 = _walk_into(s, Vector3(at.x + 2.0, y0, at.z + 0.7), Vector3.LEFT, 80)
		check(p.x >= face + R - 0.02, "%s: the shut leaves stop you (%.2f m off their face, %.2f wanted)" % [tag, p.x - face, R])
		# Open: folded back flat either side - walked into the fore one, square on, stopped at it.
		s.set_meta("cargo_k", 1.0)
		var lz: float = float(hc["z0"]) - H.LEAF_OVER - 1.0   # (in front of the folded fore leaf's middle)
		p = _walk_into(s, Vector3(at.x + 2.0, y0, lz), Vector3.LEFT, 80)
		check(p.x >= face + R - 0.02 and p.x < face + R + 0.1, "%s: a folded leaf stops you (%.2f m off it)" % [tag, p.x - face])
		var ap: float = float(hc["z1"]) + H.LEAF_OVER + 1.0
		p = _walk_into(s, Vector3(at.x + 2.0, y0, ap), Vector3.LEFT, 80)
		check(p.x >= face + R - 0.02, "%s: and the aft one (%.2f m off it)" % [tag, p.x - face])
		# The frame: in the passage, walked sideways into a jamb - stopped at it.
		p = _walk_into(s, Vector3(at.x - 0.06, y0, at.z), Vector3.FORWARD, 80)
		check(p.z >= float(hc["z0"]) + R - 0.02, "%s: the fore jamb stops you (%.2f m in from it)" % [tag, p.z - float(hc["z0"])])
		p = _walk_into(s, Vector3(at.x - 0.06, y0, at.z), Vector3.BACK, 80)
		check(p.z <= float(hc["z1"]) - R + 0.02, "%s: the aft jamb (%.2f m in from it)" % [tag, float(hc["z1"]) - p.z])
		# Caught in the swing: wherever someone stands beside the doorway, the leaves swing round and push them clear -
		# never left in a leaf, never shut in against the hull.
		for spot: Vector3 in [Vector3(at.x + 0.5, y0, float(hc["z0"]) - 1.0), Vector3(at.x + 1.2, y0, float(hc["z0"]) - 0.6), Vector3(at.x + 0.35, y0, float(hc["z1"]) + 1.6), Vector3(at.x + 1.6, y0, float(hc["z1"]) + 0.3)]:
			var q := spot
			var inside := false
			for k in 200:
				s.set_meta("cargo_k", k / 199.0)
				q += H.push(s, q, R)
				if _in_leaf(H, hc, k / 199.0, q, R - 0.08):
					inside = true
			check(not inside, "%s: from %s - never left inside a leaf on its swing" % [tag, spot - at])
			check(H.push(s, q, R).length() < 0.01, "%s: from %s - clear of them once they're folded back (%s)" % [tag, spot - at, q - at])
			var shut_in: bool = q.x < face + R - 0.05 and q.z > float(hc["z0"]) - H.LEAF_OVER - H.leaf_size(hc).x - R and q.z < float(hc["z1"]) + H.LEAF_OVER + H.leaf_size(hc).x + R and (q.z < float(hc["z0"]) or q.z > float(hc["z1"]))
			check(not shut_in, "%s: from %s - not caught between a leaf and the hull (%s)" % [tag, spot - at, q - at])
		s.free()
	EmpireHulls.finish()
	await tree.process_frame


## Whether `q` (ship space) is more than `r` into a leaf of `hc` at `k`.
static func _in_leaf(H: GDScript, hc: Dictionary, k: float, q: Vector3, r: float) -> bool:
	var ls: Vector3 = H.leaf_size(hc)
	for fore: bool in [true, false]:
		var p: Vector3 = (H.leaf_xf(hc, fore, k) as Transform3D).affine_inverse() * q
		var along := p.z * (1.0 if fore else -1.0)
		if absf(p.x) < ls.z * 0.5 + r and along > 0.0 and along < ls.x:
			return true
	return false


# --- Walked in and out --------------------------------------------------------------------------------------

func _cosmos() -> Cosmos:
	Galaxy.current_system = "atrapos"
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	c.dry_run = true
	return c


func _on_foot(c: Cosmos) -> CosmosWalker:
	var i := 0
	for k in c.planets.size():
		if (c.planets[k] as CosmosPlanet).shape.sea == 1:
			i = k
			break
	c.warp_to(i, 40.0, 0.0, 0.0, c.land_up(i))
	c.land()
	for k in 200:
		c.ship._process(DT)
	c.disembark()
	return c.walker


## A trader of design `design` landed on the ground `ahead` m past your ship's tail, its legs down, a town field's
## ship (walked into), its cargo hatch open (its stair let down); its grid made, its insides in.
func _landed(c: Cosmos, w: CosmosWalker, emp: String, design: String, ahead: float) -> CosmosNpcShip:
	var x := CosmosNpcShip.new()
	x.setup("trader", c, 3, emp, "trader", design)
	c.world.add_child(x)
	x.set_process(false)
	x._make_gear()
	x._gear_k = 1.0
	x._ramp_k = 1.0
	x._gear_show()
	c.npc_ships.append(x)
	x.traffic = RefCounted.new()
	var u := w.up()
	var back := c.ship.global_basis.z
	back = (back - u * back.dot(u)).normalized()
	var at := c.ship.global_position + back * (CosmosShip.HULL_R + ahead + x.reach)
	x.global_transform = Transform3D(Basis.looking_at(back, u), at)
	var pl := w.planet
	var g := x.to_global(Vector3(0, float(ShipRig.layout(x).get("ground", -4.0)), 0))
	var gl := pl.to_local(g)
	x.global_position += u * (pl.to_global(gl.normalized() * (pl.radius + pl.shape.height(gl.normalized()))) - g).dot(u)
	check(CosmosHullGrid.now(x) != null, "%s: its hull's grid made" % design)
	x.set_meta("cargo_to", 1.0)
	x.set_meta("cargo_k", 1.0)
	x._cargo_step(DT)
	c._hulls_at = -1000
	return x


## Walked toward `to` (ship space of `x`, its height ignored) for `frames` at most - stopping within `near`, or once
## `stop` says so; each frame the boardings.
func _walk(c: Cosmos, w: CosmosWalker, x: Node3D, to: Vector3, frames: int, near := 0.3, stop := Callable()) -> void:
	for k in frames:
		var d := x.to_global(to) - w.global_position
		d -= w.up() * d.dot(w.up())
		if d.length() < near or (stop.is_valid() and stop.call()):
			break
		w.heading = d.normalized()
		w.drive = {"move": Vector2(0, 1)}
		w._process(DT)
		c._npc_boarding()
	w.drive = {}


func test_walked_in_and_out_through_the_hatch() -> void:
	var c := await _cosmos()
	var w := _on_foot(c)
	var ahead := 40.0
	var H := load(HATCH)
	for pair in [["minoa", "traced_minoa_lily"], ["", "traced_drifter"]]:
		var tag: String = pair[1]
		var x := _landed(c, w, pair[0], pair[1], ahead)
		ahead += 30.0
		var inn := x.make_interior()
		var t0 := Time.get_ticks_msec()
		while inn and not inn.built and Time.get_ticks_msec() - t0 < patience(15000):
			await tree.process_frame
		if not check(inn != null and inn.ok, "%s: its insides in" % tag):
			continue
		var hc: Dictionary = H.hatch_of(x)
		var cd := x.cargo_door()
		var at: Vector3 = cd["at"]
		var st: Dictionary = H.stair_of(hc, float(ShipRig.layout(x)["ground"]))
		var sp: Dictionary = H.stair_pose(hc, st, 1.0, H.floor_y(x))
		var o: Vector3 = sp["o"]
		var run := float(st["len"]) * cos(float(sp["a"]))
		# At the stair's foot, on the ground.
		var foot := Vector3(o.x + run + 1.5, 0, o.z)
		var fg := x.to_global(foot)
		var pl := w.planet
		var fl := pl.to_local(fg).normalized()
		w.set_deck(null)
		w.global_position = pl.to_global(fl * (pl.radius + pl.shape.height(fl)))
		w.velocity = Vector3.ZERO
		c._hulls_at = -1000
		# Up the stair to the sill.
		_walk(c, w, x, Vector3(at.x + 0.1, 0, o.z), 400, 0.15)
		var l := x.to_local(w.global_position)
		check(absf(l.y - at.y) < 0.15, "%s: up its stair to the sill (%.2f m off it, %.2f out from the face)" % [tag, l.y - at.y, l.x - at.x])
		# In through the passage: aboard.
		_walk(c, w, x, Vector3(float(cd["inside"].x), 0, o.z), 300, 0.3, func() -> bool: return w.deck == inn)
		check(w.deck == inn, "%s: in through the hatch - aboard (%s from the sill)" % [tag, x.to_local(w.global_position) - at])
		_walk(c, w, x, Vector3(float(cd["inside"].x), 0, at.z), 120, 0.3)
		l = x.to_local(w.global_position)
		check(w.deck == inn and absf(l.y - at.y) < 0.1, "%s: on its hold's floor (%.2f off the sill)" % [tag, l.y - at.y])
		# And back out: onto the stair, down to the ground.
		_walk(c, w, x, Vector3(at.x + 0.6, 0, o.z), 300, 0.2, func() -> bool: return w.deck == null)
		check(w.deck == null, "%s: out through the hatch, off its deck (%s from the sill)" % [tag, x.to_local(w.global_position) - at])
		_walk(c, w, x, foot, 400, 0.3)
		l = x.to_local(w.global_position)
		check(Vector2(l.x - foot.x, l.z - foot.z).length() < 0.6 and w.on_ground, "%s: down its stair, on the ground again (%s off its foot)" % [tag, l - foot])
		x.queue_free()
		c.npc_ships.erase(x)
	c.queue_free()
	for i in 2:
		await tree.process_frame
	EmpireHulls.finish()


func test_your_ship_walked_in_and_out_through_its_hatch() -> void:
	var c := await _cosmos()
	var w := _on_foot(c)
	var x := c.ship
	var H := load(HATCH)
	var hc: Dictionary = H.hatch_of(x)
	if not check(not hc.is_empty() and x.interior != null, "your ship: a cargo hatch, its insides"):
		c.queue_free()
		return
	check(CosmosHullGrid.now(x) != null, "your ship: its hull's grid made")
	x.set_meta("cargo_to", 1.0)
	x.set_meta("cargo_k", 1.0)
	x._cargo_step(DT)
	var cd: Dictionary = x.cargo_door()
	var at: Vector3 = cd["at"]
	var pl0 := w.planet
	var gu := pl0.to_local(x.to_global(Vector3(at.x + 3.0, 0, at.z))).normalized()
	var gy := x.to_local(pl0.to_global(gu * (pl0.radius + pl0.shape.height(gu)))).y
	# Set down where its stair reaches the ground (a ship of yours has no landed ground of its own yet - its
	# stair is cut for its resting height).
	x.global_position += x.global_basis.y.normalized() * (gy - float(H._ground(x)))
	gy = x.to_local(pl0.to_global(gu * (pl0.radius + pl0.shape.height(gu)))).y
	x.set_meta("floor_y", gy)   # (the ground under its stair, where it's landed)
	var st: Dictionary = H.stair_of(hc, H._ground(x))
	var sp: Dictionary = H.stair_pose(hc, st, 1.0, H.floor_y(x))
	var o: Vector3 = sp["o"]
	var foot := Vector3(o.x + float(st["len"]) * cos(float(sp["a"])) + 1.5, 0, o.z)
	var pl := w.planet
	var fl := pl.to_local(x.to_global(foot)).normalized()
	w.set_deck(null)
	w.global_position = pl.to_global(fl * (pl.radius + pl.shape.height(fl)))
	w.velocity = Vector3.ZERO
	c._hulls_at = -1000
	var walk := func(to: Vector3, frames: int, near: float, stop: Callable) -> void:
		for k in frames:
			var d := x.to_global(to) - w.global_position
			d -= w.up() * d.dot(w.up())
			if d.length() < near or stop.call():
				break
			w.heading = d.normalized()
			w.drive = {"move": Vector2(0, 1)}
			w._process(DT)
			c._ramp_crossing()
		w.drive = {}
	walk.call(Vector3(at.x + 0.1, 0, o.z), 400, 0.15, func() -> bool: return false)
	var l := x.to_local(w.global_position)
	check(absf(l.y - at.y) < 0.15, "your ship: up its stair to the sill (%.2f m off it)" % (l.y - at.y))
	walk.call(Vector3(float(cd["inside"].x), 0, o.z), 300, 0.3, func() -> bool: return w.deck == x.interior)
	check(w.deck == x.interior, "your ship: in through the hatch - aboard (%s from the sill)" % [x.to_local(w.global_position) - at])
	walk.call(Vector3(float(cd["inside"].x), 0, at.z), 120, 0.3, func() -> bool: return false)
	walk.call(Vector3(at.x + 0.6, 0, o.z), 300, 0.2, func() -> bool: return w.deck == null)
	check(w.deck == null, "your ship: out through the hatch (%s from the sill)" % [x.to_local(w.global_position) - at])
	walk.call(foot, 400, 0.3, func() -> bool: return false)
	l = x.to_local(w.global_position)
	check(Vector2(l.x - foot.x, l.z - foot.z).length() < 0.6 and w.on_ground, "your ship: down its stair, on the ground (%s off its foot)" % [l - foot])
	c.queue_free()
	for i in 2:
		await tree.process_frame
