class_name DungeonLook
extends RefCounted
## A dungeon's (or a cave's) look under a planet's ground (CosmosDungeon lights it,
## walks it, peoples it): its rooms and corridors over its layout (CosmosDungeon.layout:
## the same plan the ground is carved by) - "dungeon": dressed stone, red pillars,
## horns; "cave": rough rock, boulders, stalagmites - torches on the walls, the stairs
## back up, the chest in the deepest room. The town shader's slots (CosmosTown.Builder),
## the torches' flames a mesh of their own, a cave's boulders a MultiMesh's buffer.
## Edited live in Morpheas (Talos): this file is the "Dungeons and caves" entry's source.


## A dungeon of `params.style` ("dungeon" / "cave") by its seed (any thread).
static func build(seed: int, params: Dictionary) -> Dictionary:
	return make(str(params.get("style", "dungeon")), seed)


## (A worker) {mesh, flames, rocks (MultiMesh buffer), solids, grid, spots, rooms, start, exit, chest, lights}.
static func make(st: String, seed: int) -> Dictionary:
	var L := CosmosDungeon.layout(seed)
	var rng: RandomNumberGenerator = L["rng"]
	var n: int = L["n"]
	var depth: Dictionary = L["depth"]
	var parent: Dictionary = L["parent"]
	var start_c: Vector2i = L["start_c"]
	var deepest: Vector2i = L["deepest"]
	var b := CosmosTown.Builder.new()
	b.rng.seed = seed + 1
	b.taper = 1.35
	var W := CosmosDungeon.CELL * n
	# The floor and the roof over all of it.
	b.box(Vector3(-2, -0.6, -2), Vector3(W + 2, 0.0, W + 2), CosmosTown.STONE)
	b.box(Vector3(-2, CosmosDungeon.H, -2), Vector3(W + 2, CosmosDungeon.H + 0.6, W + 2), CosmosTown.ROOF)
	var rects: Dictionary = L["rects"]
	var out_rooms: Array = []
	for c in depth:
		out_rooms.append([rects[c], int(depth[c])])
	# Walls round every room, a doorway where a corridor meets it; the corridors' walls.
	var links := {}
	for c in parent:
		links[[c, parent[c]]] = true
		links[[parent[c], c]] = true
	var flames: Array = []
	var torch_pos: Array = []
	var rocks := PackedFloat32Array()   # (a cave's: boulders lining its walls, lumps overhead - one multimesh)
	for c in depth:
		var r: Rect2 = rects[c]
		for side in 4:
			var d: Vector2i = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)][side]
			var open: bool = links.has([c, c + d]) or (c == start_c and side == 0)   # (the entrance: its west doorway, the passage down from the gateway)
			_room_wall(b, r, side, open)
			if open and (side == 1 or side == 3):
				_corridor(b, r, rects[c + d], side == 1)
		# Its torches (two a room), its dressing.
		for k in 2:
			var tp := Vector3(r.position.x + CosmosDungeon.WALL + 0.25, 2.6, r.position.y + r.size.y * (0.3 + 0.4 * k)) if k == 0 else Vector3(r.end.x - CosmosDungeon.WALL - 0.25, 2.6, r.position.y + r.size.y * 0.6)
			b.box(tp + Vector3(-0.08, -0.5, -0.08), tp + Vector3(0.08, 0.0, 0.08), CosmosTown.BLACK, false)
			flames.append(tp)
			torch_pos.append(tp + Vector3(0, 0.3, 0))
		if st == "cave":
			var per := 2.0 * (r.size.x + r.size.y)
			for k in int(per / 1.4):
				var t := float(k) / int(per / 1.4) * per
				var p: Vector3
				if t < r.size.x:
					p = Vector3(r.position.x + t, 0, r.position.y)
				elif t < r.size.x + r.size.y:
					p = Vector3(r.end.x, 0, r.position.y + t - r.size.x)
				elif t < 2.0 * r.size.x + r.size.y:
					p = Vector3(r.end.x - (t - r.size.x - r.size.y), 0, r.end.y)
				else:
					p = Vector3(r.position.x, 0, r.end.y - (t - 2.0 * r.size.x - r.size.y))
				# (not in a doorway)
				var c2 := r.get_center()
				if (absf(p.x - c2.x) < 2.0 and (absf(p.z - r.position.y) < 0.1 or absf(p.z - r.end.y) < 0.1)) or (absf(p.z - c2.y) < 2.0 and (absf(p.x - r.position.x) < 0.1 or absf(p.x - r.end.x) < 0.1)):
					continue
				var sc := rng.randf_range(0.55, 1.0)
				var bas := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3(sc, sc * rng.randf_range(1.0, 1.8), sc))
				var outward := (p - Vector3(c2.x, 0, c2.y))
				outward = Vector3(signf(outward.x) if absf(p.x - r.position.x) < 0.1 or absf(p.x - r.end.x) < 0.1 else 0.0, 0,
					signf(outward.z) if absf(p.z - r.position.y) < 0.1 or absf(p.z - r.end.y) < 0.1 else 0.0)
				_rock(rocks, Transform3D(bas, p + outward * 0.5 + Vector3(0, rng.randf_range(0.0, 2.2), 0)))   # (set into the wall)
			for k in int(r.size.x * r.size.y / 14.0):   # (lumps overhead)
				var p := Vector3(rng.randf_range(r.position.x, r.end.x), CosmosDungeon.H - 0.2, rng.randf_range(r.position.y, r.end.y))
				var sc := rng.randf_range(0.6, 1.3)
				_rock(rocks, Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3(sc, sc * 0.5, sc)), p + Vector3(0, 0.3, 0)))
			for k in rng.randi_range(4, 9):   # (boulders along the walls, stalagmites)
				var p := Vector3(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), 0, rng.randf_range(r.position.y + 1.0, r.end.y - 1.0))
				var near_edge := minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.z - r.position.y, r.end.y - p.z)) < 2.2
				if near_edge:
					var sz := rng.randf_range(0.8, 2.2)
					b.box(p - Vector3(sz, 0, sz) * 0.5, p + Vector3(sz * 0.5, sz * rng.randf_range(0.5, 1.2), sz * 0.5), CosmosTown.WALL)
				elif rng.randf() < 0.5:
					var hh := rng.randf_range(0.6, 2.4)
					b.box(p - Vector3(0.25, 0, 0.25), p + Vector3(0.25, hh, 0.25), CosmosTown.STONE)
					b.box(p - Vector3(0.12, -hh, 0.12), p + Vector3(0.12, hh + 0.4, 0.12), CosmosTown.STONE)
				var drip := p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))   # (stalactites, overhead)
				b.box(drip + Vector3(-0.2, CosmosDungeon.H - rng.randf_range(0.6, 1.6), -0.2), drip + Vector3(0.2, CosmosDungeon.H, 0.2), CosmosTown.STONE, false)
		elif r.size.x > 9.5 and r.size.y > 9.5 and c != start_c:
			for k in 4:   # (the old labyrinth's pillars - red, wider at the top)
				var p := Vector3(r.position.x + r.size.x * (0.3 if k % 2 == 0 else 0.7), 0, r.position.y + r.size.y * (0.3 if k < 2 else 0.7))
				b.column(p, CosmosDungeon.H, 0.35)
		b.spots.append(Vector3(r.get_center().x, 0, r.get_center().y))
	# The entrance: the west doorway of the first room (the passage up to the gateway beyond it).
	var sr: Rect2 = rects[start_c]
	var exit: Vector3 = L["door"]
	var start := Vector3(sr.position.x + CosmosDungeon.WALL + 2.0, 0.0, sr.get_center().y)
	# The chest in the deepest room, on a dais; horns on it in the labyrinth.
	var dr: Rect2 = rects[deepest]
	var chest := Vector3(dr.get_center().x, 0.3, dr.get_center().y)
	b.box(chest + Vector3(-1.6, -0.3, -1.2), chest + Vector3(1.6, 0.0, 1.2), CosmosTown.STONE)
	b.box(chest + Vector3(-0.6, 0.0, -0.4), chest + Vector3(0.6, 0.7, 0.4), CosmosTown.WOOD)
	b.box(chest + Vector3(-0.65, 0.7, -0.45), chest + Vector3(0.65, 0.8, 0.45), CosmosTown.TRIM, false)
	if st == "dungeon":
		b.horns(chest + Vector3(0, 0.0, -1.0), true)
	# The flames: a separate mesh (they glow).
	var fb := CosmosTown.Builder.new()
	for p: Vector3 in flames:
		fb.box(p + Vector3(-0.1, 0.0, -0.1), p + Vector3(0.1, 0.32, 0.1), 0, false)
	return {"mesh": b.mesh(), "flames": fb.mesh(), "solids": b.solids, "grid": b.grid(), "spots": b.spots, "rooms": out_rooms,
		"start": start, "exit": exit, "chest": chest, "lights": torch_pos, "rocks": rocks}


## A labyrinth room's things: storage jars in its corners, the bones of the
## ones who came before (heaps of them, a skull), a bench along a wall.
static func _dress(b: CosmosTown.Builder, rng: RandomNumberGenerator, r: Rect2) -> void:
	var m := 1.0
	var corners := [Vector3(r.position.x + m, 0, r.position.y + m), Vector3(r.end.x - m, 0, r.position.y + m),
		Vector3(r.position.x + m, 0, r.end.y - m), Vector3(r.end.x - m, 0, r.end.y - m)]
	for k in corners.size():
		match rng.randi() % 3:
			0:
				b._jar(corners[k])
				if rng.randf() < 0.5:
					b._jar(corners[k] + Vector3(0.9 * (1.0 if k % 2 == 0 else -1.0), 0, 0))
			1:   # (bones: long ones strewn, a skull)
				var at: Vector3 = corners[k] + Vector3(0.6 * (1.0 if k % 2 == 0 else -1.0), 0, 0.6 * (1.0 if k < 2 else -1.0))
				for j in rng.randi_range(3, 6):
					var o := at + Vector3(rng.randf_range(-0.7, 0.7), 0.0, rng.randf_range(-0.7, 0.7))
					if rng.randf() < 0.5:
						b.box(o + Vector3(-0.35, 0, -0.04), o + Vector3(0.35, 0.07, 0.04), CosmosTown.HORNS, false)
					else:
						b.box(o + Vector3(-0.04, 0, -0.35), o + Vector3(0.04, 0.07, 0.35), CosmosTown.HORNS, false)
				b.box(at + Vector3(-0.1, 0, -0.12), at + Vector3(0.1, 0.18, 0.12), CosmosTown.HORNS, false)
	if rng.randf() < 0.5:   # (a stone bench)
		var z := r.position.y + 0.3
		b.box(Vector3(r.get_center().x - 1.8, 0, z), Vector3(r.get_center().x - 0.6, 0.45, z + 0.5), CosmosTown.STONE)
		b.box(Vector3(r.get_center().x + 0.6, 0, z), Vector3(r.get_center().x + 1.8, 0.45, z + 0.5), CosmosTown.STONE)


static func _rock(buf: PackedFloat32Array, t: Transform3D) -> void:
	var b := t.basis
	buf.append_array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])


## One side of a room's walls (0 -x, 1 +x, 2 -z, 3 +z), a doorway in its middle if `open`.
static func _room_wall(b: CosmosTown.Builder, r: Rect2, side: int, open: bool) -> void:
	var gap := 3.0
	var a: Vector3
	var e: Vector3
	match side:
		0: a = Vector3(r.position.x - CosmosDungeon.WALL, 0, r.position.y - CosmosDungeon.WALL); e = Vector3(r.position.x, CosmosDungeon.H, r.end.y + CosmosDungeon.WALL)
		1: a = Vector3(r.end.x, 0, r.position.y - CosmosDungeon.WALL); e = Vector3(r.end.x + CosmosDungeon.WALL, CosmosDungeon.H, r.end.y + CosmosDungeon.WALL)
		2: a = Vector3(r.position.x, 0, r.position.y - CosmosDungeon.WALL); e = Vector3(r.end.x, CosmosDungeon.H, r.position.y)
		_: a = Vector3(r.position.x, 0, r.end.y); e = Vector3(r.end.x, CosmosDungeon.H, r.end.y + CosmosDungeon.WALL)
	if not open:
		b.box(a, e, CosmosTown.WALL)
		return
	var ax := 2 if side < 2 else 0
	var mid := (a[ax] + e[ax]) * 0.5
	var e1 := e
	e1[ax] = mid - gap * 0.5
	b.box(a, e1, CosmosTown.WALL)
	var a2 := a
	a2[ax] = mid + gap * 0.5
	b.box(a2, e, CosmosTown.WALL)


## The walls of the way from room `r` to the next (`along_x`: to the east, else south).
static func _corridor(b: CosmosTown.Builder, r: Rect2, r2: Rect2, along_x: bool) -> void:
	var gap := 3.0
	if along_x:
		var z := r.get_center().y
		var x0 := r.end.x + CosmosDungeon.WALL
		var x1 := r2.position.x - CosmosDungeon.WALL
		b.box(Vector3(x0, 0, z - gap * 0.5 - CosmosDungeon.WALL), Vector3(x1, CosmosDungeon.H, z - gap * 0.5), CosmosTown.WALL)
		b.box(Vector3(x0, 0, z + gap * 0.5), Vector3(x1, CosmosDungeon.H, z + gap * 0.5 + CosmosDungeon.WALL), CosmosTown.WALL)
	else:
		var x := r.get_center().x
		var z0 := r.end.y + CosmosDungeon.WALL
		var z1 := r2.position.y - CosmosDungeon.WALL
		b.box(Vector3(x - gap * 0.5 - CosmosDungeon.WALL, 0, z0), Vector3(x - gap * 0.5, CosmosDungeon.H, z1), CosmosTown.WALL)
		b.box(Vector3(x + gap * 0.5, 0, z0), Vector3(x + gap * 0.5 + CosmosDungeon.WALL, CosmosDungeon.H, z1), CosmosTown.WALL)
