@abstract
extends "res://scripts/world/space/cosmos/cw_ship.gd"
## Cosmos 6/10 - caves and dungeons.
## Cosmos is one class in a chain of files, each extending the one before (scripts/world/space/cosmos/):
## cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd - the class the scene runs. A function may call any in
## its own file or below; one defined higher up but called lower down is declared @abstract at the end of cw_base.

# --- Caves and dungeons ---------------------------------------------------------------


func dungeons_of(pl: CosmosPlanet) -> Array:
	if _dungeons.has(pl):
		return _dungeons[pl]
	var out: Array = []
	if pl.shape.kind == "rocky":
		var di := 0
		for dg: Dictionary in pl.shape.dungeons:
			var m: Vector3 = dg["mouth"]
			if dg.get("maze", false):   # (the Labyrinth: on the map once found - labyrinth_found)
				out.append([{"dir": m.normalized(), "kind": "dungeon", "seed": int(dg["seed"]), "dungeon": dg, "labyrinth": true,
					"name": "The Labyrinth"}, null])
				continue
			out.append([{"dir": m.normalized(), "kind": "dungeon", "seed": int(dg["seed"]), "dungeon": dg,
				"name": DUNGEON_NAMES[(int(pl.rec.get("seed", 1)) + di * 2 + 1) % DUNGEON_NAMES.size()]}, null])
			di += 1
		var ci := 0
		for cave: Dictionary in pl.shape.caves:
			if cave.get("labyrinth", false):
				continue   # (the Labyrinth's great cavern: the Labyrinth's own mouth - none of a cave's dead, its chest)
			var under := bool(cave["under"])
			var names: Array = ABYSS_NAMES if under else CAVE_NAMES
			var m: Vector3 = cave["mouth"]
			out.append([{"dir": m.normalized(), "kind": "cave", "seed": int(cave["seed"]), "cave": cave, "under": under,
				"name": names[(int(pl.rec.get("seed", 1)) + ci) % names.size()]}, null])
			ci += 1
	if pl.caves_ready:   # (kept once its caves and dungeons are in)
		_dungeons[pl] = out
	return out


## Their mouths, built within 600 m (freed past 900) - called with the life tick.
func _dungeon_mouths(pl: CosmosPlanet, here: Vector3) -> void:
	for e in dungeons_of(pl):
		var site: Dictionary = e[0]
		var at: Vector3 = (site["dir"] as Vector3) * (pl.radius + pl.shape.height(site["dir"]))
		var dist := at.distance_to(here)
		if site.get("under", false):
			continue   # (an abyss's cave: its mouth in the abyss's wall, no arch)
		if site.get("labyrinth", false) and dist < LABYRINTH_SEEN and not labyrinth_found(pl):   # (found: on your maps from now on)
			var found: Dictionary = CosmosGame.extra.get("labyrinth_found", {})
			found[str(pl.rec.get("name", pl.name))] = true
			CosmosGame.extra["labyrinth_found"] = found
			if hud:
				hud.flash("Found: the Labyrinth - a great cave in the mountain's side", 4.0)
		if dist < 600.0 and e[1] == null:
			e[1] = _build_mouth(pl, site)
		elif dist > 900.0 and e[1] != null:
			(e[1] as Node).queue_free()
			e[1] = null


func _build_mouth(pl: CosmosPlanet, site: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "CaveMouth" if site["kind"] == "cave" else "DungeonGate"
	n.add_to_group("cam_solid")
	n.set_meta("cam_reach", 15.0)
	pl.add_child(n)   # (on its world: moves with it)
	var u: Vector3 = site["dir"]
	var f := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	var at := u * (pl.radius + pl.shape.height(u))
	var into: Dictionary = site.get("cave", site.get("dungeon", {}))
	if not into.is_empty():   # (round its real opening: facing in along the passage)
		var w: Vector3 = into["way"]
		f = (w - u * w.dot(u)).normalized()
		at = into.get("gate_at", into["mouth"])   # (the Labyrinth's: in its cavern's way on, before the maze's doorway)
	n.transform = Transform3D(Basis.looking_at(f, u), at)   # (planet-local: its child)
	var stone := CosmosStation._mat(Color(0.45, 0.42, 0.38), 0.0, 0.9)
	var dark := CosmosStation._mat(Color(0.01, 0.01, 0.01), 0.0, 1.0)
	var red := CosmosStation._mat(Color(0.5, 0.1, 0.07), 0.0, 0.8)
	var add := func(mesh: Mesh, mat: Material, at: Vector3, sc := Vector3.ONE) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = at
		mi.scale = sc
		n.add_child(mi)
		return mi
	if site.get("labyrinth", false):
		_labyrinth_gate(n, add, stone, red)
	elif site["kind"] == "cave":
		var rock: Mesh = CosmosPlanet.rock_mesh()
		var rm := CosmosStation._mat(Color(0.36, 0.32, 0.28), 0.0, 0.95)
		for k in 7:   # (an arch of boulders round its opening)
			var a := PI * k / 6.0
			add.call(rock, rm, Vector3(cos(a) * 3.6, sin(a) * 3.2 - 0.6, 0.6), Vector3.ONE * (1.6 + 0.4 * sin(k * 2.0)))
	else:
		for sx in [-1.0, 1.0]:
			add.call(CosmosStation._box(Vector3(1.0, 4.2, 1.0)), stone, Vector3(2.0 * sx, 2.1, 0))
		add.call(CosmosStation._box(Vector3(5.4, 0.8, 1.2)), stone, Vector3(0, 4.6, 0))
		for sx in [-1.0, 1.0]:   # (horns of consecration on the lintel)
			add.call(CosmosStation._box(Vector3(0.35, 0.9, 0.35)), red, Vector3(0.7 * sx, 5.45, 0))
		add.call(CosmosStation._box(Vector3(2.2, 0.3, 0.4)), red, Vector3(0, 5.1, 0))
	return n


## The Labyrinth's gate, in its cave mouth: two great red columns wider at the top, black-banded, on stone bases, a
## lintel with horns of consecration, a frieze of spirals' squares - the old palaces' look, twice their size.
func _labyrinth_gate(n: Node3D, add: Callable, stone: Material, red: Material) -> void:
	var black := CosmosStation._mat(Color(0.03, 0.03, 0.03), 0.0, 0.7)
	var ochre := CosmosStation._mat(Color(0.75, 0.52, 0.2), 0.0, 0.8)
	var at := Vector3.ZERO   # (in the way on from its cavern, before the maze's doorway)
	for sx in [-1.0, 1.0]:
		add.call(CosmosStation._box(Vector3(2.2, 0.8, 2.2)), stone, at + Vector3(3.6 * sx, 0.4, 0))
		var col: Mesh = CosmosStation._cyl(0.95, 0.7, 6.6, 32)   # (a quad cage with the stations': SEC)
		add.call(col, red, at + Vector3(3.6 * sx, 4.1, 0))
		add.call(CosmosStation._box(Vector3(2.4, 0.5, 2.4)), black, at + Vector3(3.6 * sx, 7.65, 0))
	add.call(CosmosStation._box(Vector3(10.0, 1.2, 2.6)), stone, at + Vector3(0, 8.5, 0))
	for k in 6:
		add.call(CosmosStation._box(Vector3(1.2, 0.8, 0.1)), ochre if k % 2 == 0 else black, at + Vector3(-3.6 + k * 1.44, 8.5, 1.32))
	for sx in [-1.0, 1.0]:   # (horns of consecration)
		add.call(CosmosStation._box(Vector3(0.6, 1.6, 0.6)), red, at + Vector3(1.4 * sx, 9.9, 0))
	add.call(CosmosStation._box(Vector3(3.8, 0.5, 0.7)), red, at + Vector3(0, 9.35, 0))


func _cave_life(pl: CosmosPlanet, here: Vector3) -> void:
	for e in dungeons_of(pl):
		var site: Dictionary = e[0]
		if not site.has("cave"):
			continue
		var cave: Dictionary = site["cave"]
		var dmin := (cave["mouth"] as Vector3).distance_to(here)
		for ch in cave["chambers"]:
			dmin = minf(dmin, (ch[0] as Vector3).distance_to(here))
		var key := _chest_key(pl, site)
		if dmin < CAVE_NEAR and not _cave_live.has(key):
			_cave_wake(pl, site, key)
		elif dmin > CAVE_NEAR * 2.0 and _cave_live.has(key):
			_cave_sleep(key)
	for key in _cave_live.keys():   # (another world now)
		if _cave_live[key]["pl"] != pl:
			_cave_sleep(key)


## The floor in a cave at planet-local `p` (in its air): planet-local.
static func cave_floor(pl: CosmosPlanet, p: Vector3) -> Vector3:
	return p.normalized() * (pl.radius + pl.shape.floor_below(p))


## Its dead in its chambers - skeleton warriors, demons deeper in, a demon lord
## by the chest in the deepest - and the chest.
func _cave_wake(pl: CosmosPlanet, site: Dictionary, key: String) -> void:
	var cave: Dictionary = site["cave"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site["seed"]) + 9
	var chambers: Array = cave["chambers"]
	var deepest := int(cave["deepest"])
	var foes: Array = []
	var chest_at := Vector3.ZERO
	for k in chambers.size():
		var c: Vector3 = chambers[k][0]
		var cr: float = chambers[k][1]
		var u := c.normalized()
		var t1 := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
		if k == deepest:
			chest_at = cave_floor(pl, c + t1 * cr * 0.3)
		for j in rng.randi_range(1, 2):
			var kind := "demon" if k == deepest and rng.randf() < 0.5 else "skeleton"
			var at := cave_floor(pl, c + t1.rotated(u, rng.randf() * TAU) * cr * 0.4)
			foes.append(_cave_foe(pl, at, kind, rng.randi(), false))
	if not chambers.is_empty():
		foes.append(_cave_foe(pl, cave_floor(pl, (chambers[deepest][0] as Vector3)), "demon", rng.randi(), true))
	var looted: bool = key in CosmosGame.extra.get("looted", [])
	var chest := _cave_chest(pl, chest_at, looted)
	_cave_live[key] = {"pl": pl, "site": site, "foes": foes, "chest": chest, "at": chest_at, "open": looted}


func _cave_sleep(key: String) -> void:
	var e: Dictionary = _cave_live[key]
	for x in e["foes"]:
		if is_instance_valid(x):
			x.queue_free()
	if is_instance_valid(e["chest"]):
		(e["chest"] as Node).queue_free()
	_cave_live.erase(key)


func _cave_foe(pl: CosmosPlanet, at: Vector3, kind: String, seed: int, boss: bool) -> CosmosNpc:
	var npc := CosmosNpc.new()
	npc.cosmos = self
	npc.cave_foe(pl, seed, kind, boss)
	world.add_child(npc)
	npc.global_position = pl.to_global(at)
	npcs.append(npc)
	return npc


## A bronze chest on a cave's floor (planet-local `at`), its lid up when it's been opened; a warm glow while it's shut.
func _cave_chest(pl: CosmosPlanet, at: Vector3, open: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "CaveChest"
	pl.add_child(n)
	var u := at.normalized()
	var f := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis.looking_at(f, u), at)   # (planet-local: its child)
	var bronze := CosmosStation._mat(Color(0.55, 0.36, 0.14), 0.85, 0.35)
	var body := MeshInstance3D.new()
	body.mesh = CosmosStation._box(Vector3(1.1, 0.6, 0.7))
	body.material_override = bronze
	body.position = Vector3(0, 0.3, 0)
	n.add_child(body)
	var lid := MeshInstance3D.new()
	lid.name = "Lid"
	lid.mesh = CosmosStation._box(Vector3(1.14, 0.14, 0.74))
	lid.material_override = bronze
	n.add_child(lid)
	_chest_lid(n, open)
	return n


func _chest_lid(n: Node3D, open: bool) -> void:
	var lid := n.get_node("Lid") as Node3D
	lid.transform = Transform3D(Basis(Vector3.RIGHT, -1.9), Vector3(0, 0.62, -0.35) + Basis(Vector3.RIGHT, -1.9) * Vector3(0, 0, 0.37)) if open else Transform3D(Basis(), Vector3(0, 0.67, 0))
	var glow := n.get_node_or_null("Glow")
	if not open and glow == null:
		var l := OmniLight3D.new()
		l.name = "Glow"
		l.light_color = Color(1.0, 0.7, 0.3)
		l.light_energy = 1.2
		l.omni_range = 7.0
		l.shadow_enabled = false
		l.position = Vector3(0, 1.0, 0)
		n.add_child(l)
	elif open and glow:
		glow.queue_free()


## A shut cave chest within reach of you: its _cave_live entry, or {}.
func cave_chest_here() -> Dictionary:
	if walker == null or walker.deck != null:
		return {}
	for key in _cave_live:
		var e: Dictionary = _cave_live[key]
		if not e["open"] and e["pl"] == walker.planet and (e["pl"] as CosmosPlanet).to_global(e["at"] as Vector3).distance_to(walker.global_position) < 2.2:
			return e
	return {}


func open_cave_chest() -> void:
	var e := cave_chest_here()
	if e.is_empty():
		return
	e["open"] = true
	_chest_lid(e["chest"], true)
	_loot(e["pl"], e["site"])


func _dungeon_life(pl: CosmosPlanet, here: Vector3) -> void:
	for e in dungeons_of(pl):
		var site: Dictionary = e[0]
		if not site.has("dungeon"):
			continue
		var dg: Dictionary = site["dungeon"]
		var dist := minf((dg["mouth"] as Vector3).distance_to(here), (dg["centre"] as Vector3).distance_to(here))
		var key := _chest_key(pl, site)
		if dist < DUNGEON_NEAR and not _dungeon_live.has(key):
			var d := CosmosDungeon.new()
			d.set_meta("cosmos", self)   # (the Labyrinth's walk: where you are in it)
			d.setup(pl, site)
			pl.add_child(d)   # (on its world: in its ground, under its gateway)
			d.transform = maze_frame(dg) if dg.get("maze", false) else dg["frame"]
			d.set_meta("plan", maze_plan() if dg.get("maze", false) else "")
			_dungeon_live[key] = {"pl": pl, "site": site, "node": d, "foes": [], "woke": false}
		elif dist > DUNGEON_NEAR * 1.7 and _dungeon_live.has(key):
			_dungeon_sleep(key)
	for key in _dungeon_live.keys():
		var e: Dictionary = _dungeon_live[key]
		if e["pl"] != pl:
			_dungeon_sleep(key)
		elif not e["woke"] and (e["node"] as CosmosDungeon).poll():
			e["woke"] = true
			_dungeon_wake(e)
		elif e["woke"] and (e["node"] as CosmosDungeon).maze and str((e["node"] as Node).get_meta("plan", "")) != maze_plan():
			_dungeon_sleep(key)   # (the Labyrinth's plan changed under it - live: built again, the new way, next time round)


## The Labyrinth's plan's numbers (its layout's: a Labyrinth built to other ones is built again - live code).
static func maze_plan() -> String:
	return "%d/%.1f/%.1f/%.1f/%.1f/%.1f/%d/%.2f/%.2f/%.2f" % [CosmosDungeon.MAZE, CosmosDungeon.MAZE_CELL, CosmosDungeon.MAZE_WAY, CosmosDungeon.MAZE_GAP,
		CosmosDungeon.MAZE_HALL, CosmosDungeon.MAZE_ROOM, CosmosDungeon.MAZE_ROOMS,
		DungeonLook.THRONE_SEAT_H, DungeonLook.THRONE_SEAT_BACK, DungeonLook.THRONE_SEAT_D]   # (and its throne: built again for another seat)


## The Labyrinth's frame: its doorway where its passage in from the cave mouth meets it (the site's "door_at" -
## PlanetShape._sink), its plan laid behind it as it is now (its doorway at the plan's own).
static func maze_frame(dg: Dictionary) -> Transform3D:
	var xf: Transform3D = dg["frame"]
	if not dg.has("door_at"):
		return xf
	var L := CosmosDungeon.layout(int(dg["seed"]), true)
	return Transform3D(xf.basis, (dg["door_at"] as Vector3) - xf.basis * (L["door"] as Vector3))


## Its dead: skeletons in the rooms, demons deeper in, the lord by the chest.
func _dungeon_wake(e: Dictionary) -> void:
	var d: CosmosDungeon = e["node"]
	var site: Dictionary = e["site"]
	d.chest_open = _chest_key(e["pl"], site) in CosmosGame.extra.get("looted", [])   # (once, ever: kept in the save)
	var lw := d.walk()
	if lw:
		for i in lw.chests.size():   # (the Labyrinth's treasure rooms' chests: each once)
			lw.chests_open[i] = "%s:r%d" % [_chest_key(e["pl"], site), i] in CosmosGame.extra.get("looted", [])
	if d.maze:
		_labyrinth_wake(e)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site["seed"]) + 9
	var deepest := 0
	for r in d.rooms:
		deepest = maxi(deepest, int(r[1]))
	for r in d.rooms:
		var depth := int(r[1])
		if depth == 0:
			continue
		var rect: Rect2 = r[0]
		for k in rng.randi_range(1, 3):
			var kind := "demon" if depth > deepest / 2 and rng.randf() < 0.45 else "skeleton"
			e["foes"].append(_dungeon_foe(d, kind, Vector3(rng.randf_range(rect.position.x + 1.5, rect.end.x - 1.5), 0.0, rng.randf_range(rect.position.y + 1.5, rect.end.y - 1.5)), rng.randi(), false))
	e["foes"].append(_dungeon_foe(d, "demon", d.chest_at + Vector3(0, 0, 2.5), rng.randi(), true))


## The Labyrinth's dead and its guardians: skeletons all through its passages, bronze guardians and demons deeper
## in, thicker near its heart - one meeting place in three peopled (LABYRINTH_FOES at most) - three to four in each of
## its treasure rooms, guarding the chest, and the Minotaur in the hall at its heart (on his knees, if he's yielded to
## you before: minotaur_beaten).
func _labyrinth_wake(e: Dictionary) -> void:
	var d: CosmosDungeon = e["node"]
	var site: Dictionary = e["site"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site["seed"]) + 9
	var deepest := 1
	for r in d.rooms:
		deepest = maxi(deepest, int(r[1]))
	var hall := Rect2()
	var n := 0
	for r in d.rooms:
		var depth := int(r[1])
		var rect: Rect2 = r[0]
		if rect.size.x >= CosmosDungeon.MAZE_HALL - 0.5:
			hall = rect
			continue
		if rect.size.x > CosmosDungeon.MAZE_WAY + 1.0:   # (a treasure room: its guards round the chest)
			for k in rng.randi_range(3, 4):
				var a := TAU * (k + rng.randf() * 0.5) / 4.0
				var kind2: String = ["guardian", "skeleton", "demon", "guardian"][k] if depth > deepest / 2 else ["skeleton", "guardian", "skeleton", "demon"][k]
				e["foes"].append(_dungeon_foe(d, kind2, Vector3(rect.get_center().x + cos(a) * 3.2, 0.0, rect.get_center().y + sin(a) * 3.2), rng.randi(), false))
			continue
		if depth < 2 or rng.randf() > 0.33 or n >= LABYRINTH_FOES:
			continue
		var deep := float(depth) / deepest
		var roll := rng.randf()
		var kind := "skeleton"
		if roll < deep * 0.45:
			kind = "guardian"
		elif roll < deep * 0.6:
			kind = "demon"
		e["foes"].append(_dungeon_foe(d, kind, Vector3(rect.get_center().x, 0.0, rect.get_center().y), rng.randi(), false))
		n += 1
	var th: Dictionary = d.get_meta("throne", {})
	var m_at := Vector3(hall.get_center().x, 0.0, hall.get_center().y + 1.5)
	if not th.is_empty() and not minotaur_beaten(d.planet):
		m_at = th["at"]
	var m := _dungeon_foe(d, "minotaur", m_at, rng.randi(), true)
	if minotaur_beaten(d.planet):
		m.yielded = true
		m.hp = m.max_hp * CosmosNpc.MINOTAUR_YIELD
	elif not th.is_empty():   # (on his throne till you come into his hall - or hurt him: then he rises - CosmosNpc's minotaur)
		m.set_meta("throne", true)
		m.set_meta("throne_seat_l", Transform3D(Basis.looking_at(th["face"] as Vector3, Vector3.UP), th["at"]))   # (in the maze's frame: the world's origin moves under it)
		var arena := hall.grow(-0.5)
		m.set_meta("arena_in", func(p: Vector3) -> bool:
			if not is_instance_valid(d):
				return false
			var l := d.to_local(p)
			return l.y > -1.0 and l.y < CosmosDungeon.MAZE_H and arena.has_point(Vector2(l.x, l.z)))
		m.global_basis = d.global_basis * (m.get_meta("throne_seat_l") as Transform3D).basis
	e["foes"].append(m)


## Whether you've found the Labyrinth on world `pl` (it's on your maps).
func labyrinth_found(pl: CosmosPlanet) -> bool:
	return bool((CosmosGame.extra.get("labyrinth_found", {}) as Dictionary).get(str(pl.rec.get("name", pl.name)), false))


func minotaur_beaten(pl: CosmosPlanet) -> bool:
	return bool((CosmosGame.extra.get("minotaur_beaten", {}) as Dictionary).get(str(pl.rec.get("name", pl.name)), false))


## The Minotaur beaten to his knees: he yields - his words to you, and the Labyrinth's treasure (the first time):
## a fortune in drachmas, the old kings' alloys and data cores, a cloak and a plasma cannon. Kept in the save.
func minotaur_yields(m: CosmosNpc) -> void:
	var pl: CosmosPlanet = m.planet
	if pl == null or minotaur_beaten(pl):
		return
	var beaten: Dictionary = CosmosGame.extra.get("minotaur_beaten", {})
	beaten[str(pl.rec.get("name", pl.name))] = true
	CosmosGame.extra["minotaur_beaten"] = beaten
	if hud:
		hud.flash("The Minotaur kneels: \"Enough! None has stood against me since Minos sealed me here. You are worthy - take the Labyrinth's treasure.\"", 7.0)
	if CosmosGame.data:
		CosmosGame.data.add_credits(MINOTAUR_DRACHMAS)
		for it in MINOTAUR_LOOT:
			CosmosGame.data.add_item(str(it[0]), int(it[1]))
	if m.cosmos:
		CosmosLoot.of(self).drop_for(m)   # (and what falls from him, as from any foe)
	get_tree().create_timer(7.5, false).timeout.connect(func():
		if hud:
			hud.flash("The Minotaur's treasure: %d drachmas, alien alloy, data cores, cyber matter, a cloak, a plasma cannon" % MINOTAUR_DRACHMAS, 6.0))


func _dungeon_sleep(key: String) -> void:
	var e: Dictionary = _dungeon_live[key]
	for x in e["foes"]:
		if is_instance_valid(x):
			x.queue_free()
	if is_instance_valid(e["node"]):
		if dungeon == e["node"]:
			dungeon = null
		(e["node"] as Node).queue_free()
	_dungeon_live.erase(key)


func _dungeon_foe(d: CosmosDungeon, kind: String, at: Vector3, seed: int, boss: bool) -> CosmosNpc:
	var npc := CosmosNpc.new()
	npc.cosmos = self
	npc.foe_of(d, seed, kind, boss)
	world.add_child(npc)
	npc.global_position = d.to_global(at)
	npcs.append(npc)
	return npc


## In a dungeon: the worlds' surfaces (their ground, seas, skies, towns, plants)
## and the star not drawn - out of sight overhead; the dungeon and the carved
## rock (its passage up) are.
func _surface_shown(on: bool) -> void:
	var door := Vector3.INF
	if dungeon and is_instance_valid(dungeon):
		door = dungeon.to_global(dungeon.exit_at)
	for p: CosmosPlanet in planets:
		for ch in p.get_children():
			if ch is CosmosVoxels:   # (the carved rock: only by its doorway - the passage up; the rest behind its walls)
				for mi in ch.get_children():
					if mi is Node3D:
						var keep: bool = on or (mi as Node3D).global_position.distance_to(door) < 24.0
						if (mi as Node3D).visible != keep:
							(mi as Node3D).visible = keep
			elif ch is Node3D and not ch is CosmosDungeon and (ch as Node3D).visible != on:
				(ch as Node3D).visible = on
	if star:
		star.visible = on


## The sun's rays (CosmosGodRays): where it is on screen; how strong - in a world's air by
## day, the sun ahead of you (on screen or near it), less under cloud, none under a storm;
## golden low.
func _god_rays(lp: CosmosPlanet, w: Dictionary, inside: bool) -> void:
	if _rays == null or star == null or cam == null:
		return
	var k := 0.0
	var e := 1.0
	var sp := star.global_position
	var to_sun := (sp - cam.global_position).normalized()
	var facing := to_sun.dot(-cam.global_basis.z)
	if lp and not inside and dungeon == null and facing > 0.05 and lp.atmo_radius > lp.radius:
		var local := cam.global_position - lp.global_position
		var near := 1.0 - smoothstep(0.3, 1.0, (local.length() - lp.radius) / (lp.atmo_radius - lp.radius))
		e = local.normalized().dot(to_sun)
		var uv := cam.unproject_position(sp) / get_viewport().get_visible_rect().size
		var on := 1.0 - smoothstep(0.25, 0.7, maxf(maxf(-uv.x, uv.x - 1.0), maxf(-uv.y, uv.y - 1.0)))   # (the sun on screen, or not far off it)
		k = lerpf(0.95, 0.5, smoothstep(0.1, 0.6, e)) * near * smoothstep(-0.04, 0.1, e) * smoothstep(0.05, 0.45, facing) * on
		k *= 1.0 - 0.55 * float(w.get("cover", 0.0)) - 0.4 * float(w.get("storm", 0.0)) - 0.3 * float(w.get("precip", 0.0))
		_rays.sun_uv = uv
	_rays.strength = maxf(k, 0.0)
	_rays.tint = Color(1.0, 0.94, 0.82).lerp(Color(1.0, 0.6, 0.3), 1.0 - smoothstep(0.0, 0.35, e))
	_rays.reach = 0.8
	_air_light(lp, w, inside, e)


## The light in the air near you (Godot's volumetric fog: the sun's shadows stand in it - shafts between the trees, the
## houses, the hills, wherever you look): thick while the sun's low, a trace by day, more in damp air; none by night,
## indoors, underground, high up or in space - and none without shadows (a plain haze then).
func _air_light(lp: CosmosPlanet, w: Dictionary, inside: bool, e: float) -> void:
	if _env == null or CosmosPlanet.COMPAT:
		return
	var dens := 0.0
	if lp and not inside and dungeon == null and light.shadow_enabled and lp.atmo_radius > lp.radius:
		var alt := (cam.global_position - lp.global_position).length() - lp.radius
		var near := 1.0 - smoothstep(200.0, 700.0, alt)
		var day := smoothstep(-0.02, 0.06, e)
		dens = near * day * (lerpf(0.009, 0.0012, smoothstep(0.08, 0.5, e)) + 0.004 * float(w.get("precip", 0.0)))
		dens *= 1.0 - 0.5 * float(w.get("storm", 0.0))
	var mist := float(weather_fx.get_meta("mist", 0.0)) if weather_fx and not inside and dungeon == null else 0.0   # (mist lying: its fog is this one's - WeatherAir)
	var warm := float(weather_fx.get_meta("air_warm", 0.0)) > 0.0 if weather_fx else false
	var on := dens > 0.0004 or mist > 0.01 or warm
	if _env.volumetric_fog_temporal_reprojection_enabled:   # (never blended with the frames before: the world steps with its planet's turn
		_env.volumetric_fog_temporal_reprojection_enabled = false   # (ORBIT_FOOT_HZ), each step throwing the blend away - far walls pulsed 10 times a second)
	if _env.volumetric_fog_enabled != on:
		_env.volumetric_fog_enabled = on
	var an := lerpf(0.7, 0.15, minf(mist * 1.5, 1.0))   # (mist glows all round, not only towards the sun)
	if on and absf(_env.volumetric_fog_anisotropy - an) > 0.01:
		_env.volumetric_fog_anisotropy = an
	if on and absf(_env.volumetric_fog_density - dens) > dens * 0.02:
		_env.volumetric_fog_density = dens
		_env.volumetric_fog_length = 110.0
		_env.volumetric_fog_detail_spread = 1.6
		_env.volumetric_fog_ambient_inject = 0.0
		_env.volumetric_fog_sky_affect = 0.0   # (the sky's own air: atmosphere.gdshader)


## The weather's veil: rain, snow, ash falling round you close the distance in - a grey
## wall of rain, a blizzard's whiteout, an ash storm's murk (the environment's fog).
func _weather_fog(w: Dictionary, indoors: bool) -> void:
	if _cave_air(indoors):
		return   # (in a cave: its haze, not the weather's)
	var p := 0.0 if indoors or weather_fx == null or weather_fx.sheltered else float(w.get("precip", 0.0))
	var falls := str(w.get("falls", "rain"))
	var storm := float(w.get("storm", 0.0))
	var dens := p * (0.004 + 0.012 * storm) * (2.2 if falls == "snow" else (1.6 if falls == "ash" else 1.0))
	var mist := float(weather_fx.get_meta("mist", 0.0)) if weather_fx and not indoors else 0.0
	dens = maxf(dens, mist * 0.0035)   # (mist: the distance lost in it too)
	var on := dens > 0.0004
	if _env.fog_enabled != on:
		_env.fog_enabled = on
	if not on:
		return
	var col := Color(0.62, 0.65, 0.7) if falls == "rain" else (Color(0.85, 0.88, 0.93) if falls == "snow" else Color(0.38, 0.35, 0.32))
	if mist > 0.0 and p < 0.05:
		col = Color(0.74, 0.78, 0.84).lerp(light.light_color, 0.35)
	_env.fog_light_color = col * (0.35 + 0.65 * light.light_energy)
	_env.fog_density = dens
	_env.fog_sky_affect = 0.85 if p > 0.05 else 0.25
	_env.fog_sun_scatter = 0.0


var _cave_t := 0.0
var _cave_in := false
var _cave_drip_t := 2.0
var _cave_snd: AudioStreamPlayer = null
var _cave_verb := -1          # (the SFX bus's cave reverb: its index, -1 till first needed)
var _cave_kind := "dry"

## (Each frame, by the weather's fog) Down in a cave: its haze (the far walls of a great cavern fading into a cool dark
## murk: its size reads, your lamp's light short of it), its sound - the air's slow breathing, drops falling into pools
## now and then where it's wet - and the rock's echo on every sound (the SFX bus's reverb). True while under.
func _cave_air(indoors: bool) -> bool:
	var dt := get_process_delta_time()
	_cave_t -= dt
	if _cave_t <= 0.0:
		_cave_t = 0.25
		_cave_in = not indoors and dungeon == null and _under_ground()
		if _cave_in and walker.planet.voxels:
			_cave_kind = walker.planet.voxels._kind_at(walker.planet.to_local(walker.global_position))
		_cave_echo(_cave_in)
	var want := -14.0 if _cave_in else -60.0
	if _cave_snd != null or _cave_in:
		if _cave_snd == null:
			Sfx.warm("cave")
			var takes: Array = Sfx.takes("cave/air")
			if not takes.is_empty():
				var st: AudioStream = (takes[0] as AudioStream).duplicate()
				if st is AudioStreamOggVorbis:
					st.loop = true
				_cave_snd = AudioStreamPlayer.new()
				_cave_snd.stream = st
				_cave_snd.bus = Sfx.BUS
				_cave_snd.volume_db = -50.0
				add_child(_cave_snd)
				_cave_snd.play()
		if _cave_snd != null:
			_cave_snd.volume_db = move_toward(_cave_snd.volume_db, want, dt * 20.0)
			if not _cave_in and _cave_snd.volume_db <= -55.0:
				_cave_snd.queue_free()
				_cave_snd = null
	if not _cave_in:
		return false
	var wet: float = CaveLook.KINDS.get(_cave_kind, {}).get("wet", 0.0)
	_cave_drip_t -= dt
	if _cave_drip_t <= 0.0:
		_cave_drip_t = _life_rng.randf_range(0.6, 3.5) / maxf(wet, 0.15)
		if wet > 0.2:
			Sfx.play("cave/drip", _life_rng.randf_range(-22.0, -8.0), 0.15)
	var col := Color(0.05, 0.06, 0.07) if _cave_kind != "ice" else Color(0.08, 0.12, 0.16)
	if _cave_kind == "lava":
		col = Color(0.09, 0.04, 0.03)
	if not _env.fog_enabled:
		_env.fog_enabled = true
	_env.fog_light_color = col
	_env.fog_density = 0.012
	_env.fog_sky_affect = 0.0
	_env.fog_sun_scatter = 0.0
	return true


## The rock's echo: a reverb on the SFX bus, on while you're in a cave.
func _cave_echo(on: bool) -> void:
	var bus := AudioServer.get_bus_index(Sfx.BUS)
	if bus < 0:
		return
	if _cave_verb < 0:
		if not on:
			return
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.75
		rv.damping = 0.35
		rv.spread = 0.8
		rv.wet = 0.28
		rv.dry = 1.0
		rv.predelay_msec = 40.0
		AudioServer.add_bus_effect(bus, rv)
		_cave_verb = AudioServer.get_bus_effect_count(bus) - 1
		tree_exiting.connect(_cave_echo_off)
	if _cave_verb < AudioServer.get_bus_effect_count(bus) and AudioServer.is_bus_effect_enabled(bus, _cave_verb) != on:
		AudioServer.set_bus_effect_enabled(bus, _cave_verb, on)


func _cave_echo_off() -> void:
	var bus := AudioServer.get_bus_index(Sfx.BUS)
	if _cave_verb >= 0 and bus >= 0 and _cave_verb < AudioServer.get_bus_effect_count(bus):
		AudioServer.remove_bus_effect(bus, _cave_verb)   # (the bus is the game's, not this scene's)
		_cave_verb = -1


## You on foot under the ground: down in what's carved (a cave, a tunnel, a pit) more
## than a couple of metres under the ground's face.
func _under_ground() -> bool:
	if walker == null or walker.deck != null or walker.planet == null:
		return false
	var local := walker.planet.to_local(walker.global_position)
	var sh := walker.planet.shape
	return sh.carved_near(local) and sh.height(local.normalized()) - (local.length() - walker.planet.radius) > 2.0


## The built dungeons round you (their walls: the camera's, your bolts', the sights').
func dungeons_live() -> Array:
	var out: Array = []
	for key in _dungeon_live:
		var d = _dungeon_live[key]["node"]
		if is_instance_valid(d) and (d as CosmosDungeon).built:
			out.append(d)
	return out


## The floor in a built dungeon under planet-local `local` (m above the radius),
## or -INF if it's not in one - its own floors, walls and roof stand for the rock
## there (the walker's floor, the camera: none of the carved ground's sums).
func dungeon_floor(pl: CosmosPlanet, local: Vector3) -> float:
	for d: CosmosDungeon in dungeons_live():
		if d.planet == pl:
			var dl: Vector3 = d.to_local(pl.to_global(local))
			if d.inside(dl):
				return (d.to_global(Vector3(dl.x, d.floor_top(dl), dl.z)) - pl.global_position).length() - pl.radius
	return -INF


## The dungeon you're in (its rooms, its corridors, its doorway), or null.
func _dungeon_here() -> CosmosDungeon:
	if walker == null or walker.deck != null:
		return null
	for d: CosmosDungeon in dungeons_live():
		if d.planet == walker.planet and d.inside(d.to_local(walker.global_position)):
			return d
	return null


## A cave's or dungeon's chest, by its world and its seed (CosmosGame.extra "looted").
static func _chest_key(pl: CosmosPlanet, site: Dictionary) -> String:
	return "%s:%d" % [str(pl.rec.get("name", pl.name)), int(site.get("seed", 0))]


## The chest in its deepest room: drachmas, once (the Labyrinth's treasure rooms' too: theirs, LABYRINTH_ROOM_LOOT).
func open_dungeon_chest() -> void:
	var d := dungeon_chest_here()
	if d == null:
		return
	var i := int(d.get_meta("room_chest", -1))
	if i >= 0 and d.walk():
		d.walk().chests_open[i] = true
		_room_loot(d, i)
		return
	d.chest_open = true
	_loot(d.planet, d.site)


## A treasure room's chest in the Labyrinth: drachmas and a few of the old kings' things, once ever.
func _room_loot(d: CosmosDungeon, i: int) -> void:
	var looted: Array = CosmosGame.extra.get("looted", [])
	looted.append("%s:r%d" % [_chest_key(d.planet, d.site), i])
	CosmosGame.extra["looted"] = looted
	var dr := 2000 + _life_rng.randi_range(0, 2500)
	CosmosGame.data.add_credits(dr)
	var got: Array = []
	for k in 2:
		var it: Array = LABYRINTH_ROOM_LOOT[_life_rng.randi() % LABYRINTH_ROOM_LOOT.size()]
		var nn := _life_rng.randi_range(1, int(it[1]))
		CosmosGame.data.add_item(str(it[0]), nn)
		got.append("%d %s" % [nn, str(it[2])])
	hud.flash("The chest: %d drachmas, %s" % [dr, " and ".join(got)], 5.0)


## The dungeon whose shut chest is within reach of you, or null.
func dungeon_chest_here() -> CosmosDungeon:
	if walker == null or walker.deck != null:
		return null
	for d: CosmosDungeon in dungeons_live():
		var hl := d.to_local(walker.global_position)
		d.set_meta("room_chest", -1)   # (a treasure room's chest within reach: its index - open_dungeon_chest's; -1 the main one)
		if not d.chest_open and absf(hl.y - d.chest_at.y) < 2.0 and Vector2(hl.x - d.chest_at.x, hl.z - d.chest_at.z).length() < 2.2:
			return d
		var lw := d.walk()
		for i in (lw.chests.size() if lw else 0):
			var at: Vector3 = lw.chests[i]
			if not lw.chests_open[i] and absf(hl.y - at.y) < 2.0 and Vector2(hl.x - at.x, hl.z - at.z).length() < 2.2:
				d.set_meta("room_chest", i)
				return d
	return null


## A chest's drachmas, once ever (its key in the save's "looted").
func _loot(pl: CosmosPlanet, site: Dictionary) -> void:
	var looted: Array = CosmosGame.extra.get("looted", [])
	looted.append(_chest_key(pl, site))
	CosmosGame.extra["looted"] = looted
	var dr := 800 + _life_rng.randi_range(0, 1200)
	if str(site.get("kind", "")) == "dungeon":
		dr *= 2
	CosmosGame.data.add_credits(dr)
	hud.flash("The chest: %d drachmas" % dr, 4.0)
