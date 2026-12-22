extends TestCase
## The dinosaurs (cosmos_triceratops.gd, cosmos_trex.gd over dino_kit.gd): each look one skinned mesh on its skeleton,
## every bone holding skin; in the forest worlds' set at their real size in the mushroom mammoth's place; their gaits
## with the feet on the ground; the tyrannosaur's moves (roar, bite, prey shake, stomp, tail whip) and its rampage - it
## goes for everything alive near it, and what it kills isn't your kill.

const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const TRIKE := "res://scripts/world/life/cosmos_triceratops.gd"
const TREX := "res://scripts/world/life/cosmos_trex.gd"

var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""


func _creature(id: String) -> CosmosCreature:
	var k := CosmosFauna.species(id, RandomNumberGenerator.new())
	var cr := CosmosCreature.new()
	cr.setup(k, null, 5)
	tree.root.add_child(cr)
	for i in patience(240):   # (its mesh on its way from a worker)
		if cr._fox.mesh != null:
			break
		cr._process(0.016)
		await tree.process_frame
	return cr


func test_trex_look() -> void:
	var look: Script = load("res://scripts/world/looks/trex_look.gd")
	var out: Dictionary = look.build(1, {})
	var m: ArrayMesh = out["mesh"]
	var a := m.surface_get_arrays(0)
	var tris := (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check(tris > 20000 and tris < 70000, "its triangles near to (%d)" % tris)
	var size := m.get_aabb().size
	check(size.z > 11.5 and size.z < 13.0 and size.y > 4.5, "its size: 12 m long, near 5 m high (%s)" % size)
	# one skin: every point but the teeth's reached from the next (nothing stuck on, nothing apart)
	var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var root := PackedInt32Array(range(vp.size()))
	var find := func(i: int) -> int:
		while root[i] != i:
			root[i] = root[root[i]]
			i = root[i]
		return i
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in tris:
		var r: int = find.call(ix[t * 3])
		root[find.call(ix[t * 3 + 1])] = r
		root[find.call(ix[t * 3 + 2])] = r
	var pieces := {}
	for i in vp.size():
		if col[i].g < 0.5:
			var r: int = find.call(i)
			pieces[r] = int(pieces.get(r, 0)) + 1
	var most := 0
	for n: int in pieces.values():
		most = maxi(most, n)
	check(most > vp.size() * 0.85, "one seamless skin (%d of %d points in it, %d pieces)" % [most, vp.size(), pieces.size()])
	var mat: ShaderMaterial = out["material"]
	check(mat.get_shader_parameter("skin_tex") is Texture2D and mat.get_shader_parameter("relief_tex") is Texture2D, "its picture and relief")


func test_in_the_forest_worlds_at_real_size() -> void:
	var fo: Array = CosmosFauna.SETS["fo"]
	check(fo.has("triceratops"), "the triceratops lives on the forest worlds")
	check(not fo.has("mykelephas"), "in the mushroom mammoth's place")
	check_eq(str(CosmosFauna.APEX["fo"][0]), "trex", "the tyrannosaur the forest worlds' great beast")
	var with := 0
	for seed in 200:   # (a share of the forest worlds has one - beside the animals the world had, never in their place)
		var kinds := CosmosFauna.design(null, seed, "ocean")
		var ids := kinds.map(func(k): return str(k["id"]))
		if ids.has("trex"):
			with += 1
			var at := ids.find("trex")
			check(at >= 7, "world %d: the tyrannosaur beside its other animals (at %d)" % [seed, at])
			check(ids.has("triceratops"), "world %d: and its prey, the triceratops" % seed)
			check(at == 7 and (ids.find("triceratops") <= 8), "world %d: its seven species first, then the tyrannosaur (and its triceratops) (%s)" % [seed, ids])
		var plain := ids.filter(func(i): return (CosmosFauna.GRAZERS["fo"][0] as Array).has(i)).size()
		check(plain >= 5 and ids.size() >= 7 and ids.size() <= 14, "world %d: its seven species, and its plain grazers made up to five (%s)" % [seed, ids])
		check(ids.all(func(i): return ids.count(i) == 1), "world %d: no kind twice" % seed)
	check(with > 35 and with < 90, "about three forest worlds in ten have a tyrannosaur (%d of 200)" % with)
	var rng := RandomNumberGenerator.new()
	var t := CosmosFauna.species("triceratops", rng)
	var r := CosmosFauna.species("trex", rng)
	check_eq(float(t["size"]), 1.0, "the triceratops its model's own metres")
	check_eq(float(r["size"]), 1.0, "the tyrannosaur its model's own metres")
	check_eq(str(t["temper"]), "calm", "the triceratops calm")
	check(str(r["temper"]) == "predator" and bool(r.get("rampage", false)), "the tyrannosaur a hunter on a rampage")
	check(float(r["hp"]) > float(t["hp"]) * 2.0 and float(r["bite"]) > float(t["bite"]), "and very powerful (%.0f hp, %.0f a bite)" % [float(r["hp"]), float(r["bite"])])
	check(float(r["run"]) > 6.0, "it runs you down (%.1f m/s)" % float(r["run"]))


func test_one_skinned_mesh_every_bone_used() -> void:
	for e: Array in [["triceratops", TRIKE, 7.5], ["trex", TREX, 11.5]]:
		var M: GDScript = load(e[1])
		var cr: CosmosCreature = await _creature(e[0])
		var mesh: ArrayMesh = cr._fox.mesh
		if not check(mesh != null, "%s: its mesh made" % e[0]):
			continue
		check_eq(mesh.get_surface_count(), 1, "%s: one surface" % e[0])
		var a := mesh.surface_get_arrays(0)
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var used := {}
		for i in bones.size():
			if weights[i] > 0.05:
				used[bones[i]] = true
		check_eq(used.size(), (M.BONES as Array).size(), "%s: every bone holds skin (%d of %d)" % [e[0], used.size(), (M.BONES as Array).size()])
		var box := mesh.get_aabb()
		var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var lo := INF
		var zmin := INF
		var zmax := -INF
		for v in vp:
			lo = minf(lo, v.y)
			zmin = minf(zmin, v.z)
			zmax = maxf(zmax, v.z)
		check(zmax - zmin > float(e[2]), "%s: its true length (%.1f m)" % [e[0], zmax - zmin])
		check(absf(lo) < 0.05, "%s: standing on the ground (%.2f)" % [e[0], lo])
		check(box.size.z > float(e[2]), "%s: its box covers it" % e[0])
		check(cr._giant(), "%s: a towering beast (the camera, the walker and shots mind its bulk)" % e[0])
		check(cr.reach >= 3.0, "%s: its reach (%.1f m)" % [e[0], cr.reach])
		cr.queue_free()
	await tree.process_frame


## Each gait through two strides: the ankles stay over the ground and under the hips, never jumping between frames.
func test_gaits_feet_on_the_ground() -> void:
	for e: Array in [["triceratops", 1.6, 6.3, 0.35, 2.2], ["trex", 2.2, 7.5, 0.7, 3.0]]:
		var cr: CosmosCreature = await _creature(e[0])
		var rig: Variant = cr._rig
		for v: float in [float(e[1]), float(e[2])]:
			for i in 180:
				cr.animate(1.0 / 60.0, v, false, v > 4.0)
			var last := {}
			var worst := 0.0
			var low := INF
			var high := -INF
			for i in 240:
				cr.animate(1.0 / 60.0, v, false, v > 4.0)
				for key: Variant in (rig.feet as Dictionary).keys():
					var p: Vector3 = rig.feet[key]
					low = minf(low, p.y)
					high = maxf(high, p.y)
					if last.has(key):
						worst = maxf(worst, p.distance_to(last[key]))
					last[key] = p
			check(low > float(e[3]), "%s at %.1f m/s: no ankle in the ground (%.2f m)" % [e[0], v, low])
			check(high < float(e[4]), "%s at %.1f m/s: no ankle flung up (%.2f m)" % [e[0], v, high])
			check(worst < 0.45, "%s at %.1f m/s: no foot jumps (%.2f m a frame)" % [e[0], v, worst])
		cr.queue_free()
	await tree.process_frame


func test_trex_moves() -> void:
	var M: GDScript = load(TREX)
	var cr: CosmosCreature = await _creature("trex")
	var rig: Variant = cr._rig
	var sk: Skeleton3D = rig.sk
	for i in 60:
		cr.animate(1.0 / 60.0, 0.0, false, true)
	var jaw0 := sk.get_bone_pose_rotation(M.JAW).get_euler().x
	var head0 := (sk.get_bone_global_pose(M.HEAD)).origin
	for move: String in ["roar", "bite", "shake", "stomp", "tail"]:
		check(not rig.busy(), "%s: free to begin" % move)
		rig.strike(move, 1.0 if move == "bite" else 0.0, 1.0)
		check(rig.busy(), "%s: begun" % move)
		var jaw := 0.0     # (how wide its jaws went)
		var down := 0.0    # (how far its head came down)
		var foot := 0.0    # (how high a foot rose)
		var swung := 0.0   # (how far its tail's end swung aside)
		var n := int(float(M.LASTS[move]) * 60.0) + 30
		for i in n:
			cr.animate(1.0 / 60.0, 0.0, false, true)
			jaw = maxf(jaw, jaw0 - sk.get_bone_pose_rotation(M.JAW).get_euler().x)
			down = maxf(down, head0.y - sk.get_bone_global_pose(M.HEAD).origin.y)
			for p: Vector3 in (rig.feet as Dictionary).values():
				foot = maxf(foot, p.y)
			swung = maxf(swung, absf(sk.get_bone_global_pose(M.TAIL5).origin.x))
		check(not rig.busy(), "%s: over in its time" % move)
		match move:
			"roar":
				check(jaw > 0.5, "the roar: its jaws wide (%.2f rad)" % jaw)
			"bite":
				check(jaw > 0.4, "the bite: its jaws open (%.2f rad)" % jaw)
				check(down > 1.5, "the bite at a man: its head down to him (%.1f m lower)" % down)
			"stomp":
				check(foot > 2.2, "the stomp: a foot raised high (ankle %.1f m)" % foot)
			"tail":
				check(swung > 2.5, "the tail whip: its tail thrown round (%.1f m aside)" % swung)
			"shake":
				check(jaw > 0.2, "the shake: thrown at the end, the jaws opening (%.2f rad)" % jaw)
	check(float(M.HIT["bite"]) < float(M.LASTS["bite"]), "each blow lands inside its move")
	cr.queue_free()
	await tree.process_frame


func _cosmos(sid := "atrapos") -> Cosmos:
	Galaxy.current_system = sid
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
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
		c.ship._process(1.0 / 30.0)
	c.disembark()
	return c.walker


func _put(c: Cosmos, id: String, at: Vector3, seed: int) -> CosmosCreature:
	var w: CosmosWalker = c.walker
	var m := CosmosCreature.new()
	m.cosmos = c
	m.setup(CosmosFauna.species(id, RandomNumberGenerator.new()), w.planet, seed)
	c.world.add_child(m)
	c.creatures.append(m)
	var d := w.planet.to_local(at).normalized()
	m.global_position = w.planet.to_global(d * (w.planet.radius + maxf(w.planet.shape.height(d), 0.0)))
	return m


## In a world: the tyrannosaur goes for the animal near it, then for you; its kill isn't yours; a triceratops it bites
## knows who did it.
func test_trex_rampage() -> void:
	var c := await _cosmos()
	var w := _on_foot(c)
	var pl := w.planet
	var u := w.up()
	var side := w.heading.cross(u).normalized()
	# open ground, out of any town's: the walker set there
	var here := pl.to_local(w.global_position)
	for k in 40:
		var p := pl.to_local(w.global_position + (side * cos(k * 0.9) + w.heading * sin(k * 0.9)) * 60.0 * k)
		if c.town_keep_out(pl, p, 120.0) == Vector3.ZERO and pl.shape.height(p.normalized()) > 1.0 and not pl.shape.cleared(p.normalized()):
			here = p
			break
	var hd := here.normalized()
	w.global_position = pl.to_global(hd * (pl.radius + w.floor_at(hd * pl.radius) + 0.05))
	for x in c.creatures:   # (none but the test's)
		x.queue_free()
	c.creatures.clear()
	u = w.up()
	side = u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	var rex := _put(c, "trex", w.global_position + side * 45.0, 7)
	var goat := _put(c, "goat", w.global_position + side * 62.0, 8)
	for i in patience(240):
		if rex._fox.mesh != null:
			break
		rex._process(1.0 / 30.0)
		await tree.process_frame
	var kills0: int = c.kills
	var seen_rampage := false
	var moves := {}
	for i in 30 * 40:   # (up to 40 s)
		rex._process(1.0 / 30.0)
		if is_instance_valid(goat) and not goat.dead:
			goat._process(1.0 / 30.0)
		seen_rampage = seen_rampage or rex.state == "rampage"
		var st: Dictionary = rex.get_meta("rampage", {})
		if not (st.get("blow", []) as Array).is_empty():
			moves[str(st["blow"][1])] = true
		if not is_instance_valid(goat) or goat.dead:
			break
	check(seen_rampage, "it goes for what's near (its state: %s)" % rex.state)
	check(moves.has("roar"), "it roars as it comes (%s)" % str(moves.keys()))
	check(not is_instance_valid(goat) or goat.dead, "the goat near it: killed")
	check_eq(c.kills, kills0, "its kill isn't yours")
	# then you: it comes, and its blows land
	w.shield = 0.0
	var hp0 := w.hp
	for i in 30 * 45:
		rex._process(1.0 / 30.0)
		var st: Dictionary = rex.get_meta("rampage", {})
		if not (st.get("blow", []) as Array).is_empty():
			moves[str(st["blow"][1])] = true
		if w.hp < hp0 or w.downed:
			break
	check(w.hp < hp0 or w.downed, "then it comes for you (%.0f -> %.0f; %.0f m off, moves %s)" % [hp0, w.hp, rex.global_position.distance_to(w.global_position), str(moves.keys())])
	check(moves.has("bite") or moves.has("stomp") or moves.has("tail"), "with its jaws, its feet or its tail (%s)" % str(moves.keys()))
	# a triceratops it hurts knows who did it - and you get no blame
	var trike := _put(c, "triceratops", rex.global_position + rex.facing * 6.0, 9)
	load("res://scripts/world/life/rampage.gd")._hurt(rex, trike, 30.0)
	check(trike.get_meta("foe", null) == rex, "what it bites knows its foe")
	check(trike.hp < trike.max_hp, "and is hurt (%.0f of %.0f)" % [trike.hp, trike.max_hp])
	# shot from afar: it turns on who shot it
	rex.set_meta("rampage", {})
	rex.hurt(10.0, w.global_position)
	check(rex.hp < rex.max_hp and not rex.dead, "hurt, it stands (%.0f of %.0f)" % [rex.hp, rex.max_hp])
	c.queue_free()
	await tree.process_frame
	await tree.process_frame


## In a world: a triceratops lets you come; you're kept out of its legs and its bulk, the camera stops at its flank;
## hurt it bellows, hurt badly it charges.
func test_triceratops_calm_and_solid() -> void:
	var M: GDScript = load(TRIKE)
	var c := await _cosmos()
	var w := _on_foot(c)
	for x in c.creatures:
		x.queue_free()
	c.creatures.clear()
	var u := w.up()
	var side := w.heading.cross(u).normalized()
	var m := _put(c, "triceratops", w.global_position + side * 12.0, 7)
	for i in patience(240):
		if m._fox.mesh != null:
			break
		m._process(1.0 / 30.0)
		await tree.process_frame
	for i in 90:
		m._process(1.0 / 30.0)
	check(m.state != "flee" and m.state != "hunt", "a triceratops lets you come (%s)" % m.state)
	u = m.up()
	# its legs: you're kept out of them
	var foot: Vector3 = m._fox.get_parent().global_transform * (m._rig.feet[M.FL_UP] as Vector3)
	w.global_position = foot + m.global_basis.x * 0.15
	c.walker_bumps(w)
	var d := w.global_position - foot
	d -= u * d.dot(u)
	check(d.length() > 0.4, "kept out of its leg (%.2f m from its middle)" % d.length())
	# its bulk, at your height: not walked through
	var belly := m.global_position + m.global_basis.z * 0.3 + m.global_basis.x * 0.4   # (walked in from its side)
	w.global_position = belly
	c.walker_bumps(w)
	var off := m.global_transform.affine_inverse() * w.global_position
	check(absf(off.x) > 0.9 or absf(off.z - 0.3) > 1.5, "kept out of its body (%.1f, %.1f from its middle)" % [off.x, off.z])
	# the camera: stopped at its flank
	var sidew := m.global_basis.x
	var pivot := m.global_position + u * 2.4 - sidew * 12.0
	var want := m.global_position + u * 2.4 + sidew * 12.0
	var cam := c.camera_clear(pivot, want)
	check(cam.distance_to(pivot) < 12.0, "the camera stops short of its bulk (%.1f m of 24)" % cam.distance_to(pivot))
	# hurt: it bellows; hurt badly: it charges
	w.global_position = m.global_position + sidew * 14.0
	m.hurt(20.0, w.global_position)
	check(float(m._rig.trumpet) >= 0.0, "hurt, it bellows")
	check(m.state == "flee", "and turns to face you before it goes (%s)" % m.state)
	m.hurt(m.max_hp * 0.6, w.global_position)
	check(m.state == "hunt", "hurt badly, it charges (%s)" % m.state)
	w.shield = 0.0
	var hp0 := w.hp
	var gored := false
	for i in 30 * 25:
		m._process(1.0 / 30.0)
		gored = gored or float(m._rig.gore) >= 0.0
		if w.hp < hp0:
			break
	check(w.hp < hp0 and gored, "its horns find you (%.0f -> %.0f, the blow shown: %s)" % [hp0, w.hp, str(gored)])
	c.queue_free()
	await tree.process_frame
	await tree.process_frame
