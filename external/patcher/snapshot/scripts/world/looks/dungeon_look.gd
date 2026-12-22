class_name DungeonLook
extends RefCounted
## A dungeon's (or a cave's) look under a planet's ground (CosmosDungeon lights it,
## walks it, peoples it): its rooms and corridors over its layout (CosmosDungeon.layout:
## the same plan the ground is carved by) - "dungeon": dressed stone, red pillars,
## horns; "cave": rough rock, boulders, stalagmites - torches on the walls, the stairs
## back up, the chest in the deepest room. The town shader's slots (CosmosTown.Builder),
## the torches' flames a mesh of their own, a cave's boulders a MultiMesh's buffer.
## Edited live in Morpheas (Talos): this file is the "Dungeons and caves" entry's source.


## Its properties (AssetProps - Morpheas's sliders; the game builds it without any: their defaults are its own plan).
const PROPS := [
	["Plan", [
		["room_size", 1.0, 0.6, 1.2, "The rooms' size (x their own): bigger halls, shorter corridors between them."],
		["room_shape", 1.0, 0.7, 1.4, "The rooms stretched east to west (over 1) or north to south (under 1)."],
		["cell_size", 1.0, 0.8, 1.6, "How far apart the rooms are on the plan (x its own): longer corridors between them."],
		["max_depth", 12, 1, 12, "How many rooms deep it goes from the entrance: the rooms past this left out."],
		["start_room", 9.0, 6.0, 12.0, "The entrance room's size across (m)."],
	]],
	["Height", [
		["ceiling", 4.6, 3.0, 8.0, "The ceiling's height over the floor (m): the walls, the pillars and the roof with it."],
	]],
]

## Its parts (AssetParts): [kind, label, the Parts browser's category, its own properties, its entities' names] - each
## entity a part of its own: "halls#floor", "halls#roof", "halls#room<n>_<side>" (each of a room's walls - its
## pilasters, lintels, beams parts of their own), "halls#corridor<n>_left/_right", "halls#steps", a cave's stones and
## boulders; "pillars#<n>_base/_shaft/_capital"; "torches#<n>_bracket/_flame"; "chest#dais/box/lid/horns".
const PARTS := [
	["halls", "Halls", "Dungeon halls", [
		["Walls", [
			["wall_thickness", 0.6, 0.2, 1.5, "How thick the rooms' and corridors' walls are (m)."],
			["doorway_width", 3.0, 1.5, 6.0, "The doorways' width through the rooms' walls (m)."],
			["corridor_width", 3.0, 1.5, 6.0, "The corridors' width between their walls (m)."],
			["lintel", 0.6, 0.0, 2.0, "A lintel over each doorway, hanging this far down from the ceiling (m; 0 none)."],
			["plinth", 0.14, 0.0, 0.4, "A plinth along the foot of the rooms' walls, standing this far out (m; 0 none)."],
			["cornice", 0.18, 0.0, 0.4, "A cornice along the top of the rooms' walls, standing this far out (m; 0 none)."],
			["pilasters", 1, 0, 4, "Flat pillars set into each closed wall of a room."],
			["room_variety", 0.0, 0.0, 0.3, "Each room's size varied by up to this much of it, its own way: a less regular warren."],
		]],
		["Floor and roof", [
			["floor_thickness", 0.6, 0.2, 2.0, "How thick the floor slab is (m)."],
			["roof_thickness", 0.6, 0.2, 2.0, "How thick the roof slab is (m)."],
			["slab_margin", 2.0, 0.0, 6.0, "How far the floor and the roof reach past the plan's edge (m)."],
			["roof_beams", 3, 0, 8, "Beams across each room under its roof."],
			["entrance_steps", 0, 0, 6, "Steps down at the entrance's doorway, out towards the passage."],
			["corridor_kerb", 0.14, 0.0, 0.3, "A kerb along the corridors' walls this high (m; 0 none)."],
			["room_floor", 0.0, 0.0, 0.3, "The rooms' floors raised on the slab (m): a step up at each doorway."],
		]],
	], ["floor", "roof", "room0_west", "corridor0_left", "steps"]],
	["pillars", "Pillars", "Dungeon pillars", [
		["Placing", [
			["pillar_layout", 0, ["four in a square", "two in a row", "six in two rows", "eight round"], "How the pillars stand in a big room."],
			["pillar_inset", 0.3, 0.1, 0.45, "How far in from the room's walls the pillars stand (as much of its size)."],
			["pillar_min_room", 9.5, 6.0, 12.0, "How big a room must be (m both ways) to have pillars."],
			["pillar_entrance", 0, ["not in the entrance", "in the entrance too"], "Whether the entrance room has pillars as well, whatever its size."],
			["pillar_height", 1.0, 0.4, 1.0, "The pillars' height (x the ceiling's): short ones stand free."],
		]],
		["Shape", [
			["pillar_radius", 0.35, 0.15, 0.8, "The shaft's radius at its foot (m)."],
			["pillar_taper", 1.35, 0.7, 2.0, "The shaft's width at its top (x its foot's): the old labyrinths' widen upward."],
			["pillar_swell", 0.0, -0.3, 0.5, "The shaft fuller (over 0) or pinched (under 0) half-way up (x its radius)."],
			["pillar_sides", 12, 4, 24, "The sides round the shaft, the base and the capital."],
			["base_width", 1.45, 1.0, 2.5, "The base's width (x the shaft's radius)."],
			["base_height", 1.0, 0.3, 3.0, "The base's height (x its own)."],
			["base_tiers", 1, 1, 3, "Steps in the base, each wider than the one on it."],
			["capital_width", 1.25, 0.8, 2.0, "The cushion capital's width (x the shaft's top)."],
			["capital_height", 1.0, 0.3, 2.5, "The cushion capital's height (x its own)."],
			["abacus_width", 1.55, 1.0, 2.5, "The square block on top's width (x the shaft's top)."],
		]],
	], ["0_base", "0_shaft", "0_capital"]],
	["torches", "Torches", "Dungeon torches", [
		["Placing", [
			["torches_per_room", 2, 1, 4, "Torches on each room's walls."],
			["torch_height", 2.6, 1.5, 3.8, "How high the torches burn over the floor (m)."],
			["torch_along", 0.3, 0.1, 0.5, "Where the first torch is along its wall (as much of the room's length)."],
			["wall_gap", 0.25, 0.0, 0.8, "How far the torches stand off the wall's face (m): an arm reaches out to them."],
		]],
		["Bracket", [
			["bracket_drop", 0.5, 0.15, 1.2, "How far the bracket reaches down under the flame (m)."],
			["bracket_width", 0.08, 0.03, 0.2, "The bracket's half width (m)."],
			["bracket_arm", 0.06, 0.0, 0.5, "An arm from the wall to the bracket, this thick (m; 0 none)."],
			["bracket_cup", 0.05, 0.0, 0.2, "A cup round the flame's foot, this far out round it (m; 0 none)."],
			["back_plate", 0.12, 0.0, 0.4, "A plate on the wall behind each torch, this big (half width, m; 0 none)."],
		]],
		["Flame", [
			["flame_width", 0.1, 0.04, 0.3, "The flame's half width (m)."],
			["flame_height", 0.32, 0.1, 0.9, "The flame's height (m)."],
			["flame_tiers", 1, 1, 3, "The flame in tiers, each narrower than the one under it."],
			["flame_lean", 0.0, -0.15, 0.15, "The flame leaning out from the wall (m)."],
			["flame_glow", 2.5, 0.5, 6.0, "How bright the flames glow."],
			["flame_hue", 0.0, -0.1, 0.4, "The flames' colour turned: redder (under 0), yellow, green, blue (over 0)."],
		]],
	], ["0_bracket", "0_flame"]],
	["chest", "Chest", "Dungeon chests", [
		["Dais", [
			["dais_width", 1.6, 0.8, 3.0, "The dais's half width (m)."],
			["dais_depth", 1.2, 0.6, 3.0, "The dais's half depth (m)."],
			["dais_height", 0.3, 0.1, 1.0, "The dais's height (m)."],
			["dais_steps", 1, 1, 3, "Steps up the dais, each smaller than the one under it."],
		]],
		["Chest", [
			["chest_width", 0.6, 0.3, 1.2, "The chest's half width (m)."],
			["chest_depth", 0.4, 0.2, 0.9, "The chest's half depth (m)."],
			["chest_height", 0.7, 0.3, 1.4, "The chest's height under its lid (m)."],
			["lid_height", 0.1, 0.04, 0.4, "The lid's thickness (m)."],
			["lid_overhang", 0.05, 0.0, 0.2, "How far the lid reaches past the chest's sides (m)."],
			["chest_bands", 0, 0, 4, "Metal bands round the chest."],
			["chest_turn", 0, ["across the room", "along the room"], "Which way the chest faces."],
		]],
		["Horns", [
			["horns_size", 1.0, 0.4, 2.0, "The horns of consecration's size behind the chest (x their own)."],
			["horns_rise", 0.85, 0.3, 1.8, "How high the horns rise from their base (m, at their own size)."],
			["horns_spread", 0.45, 0.2, 0.9, "How far apart the horns stand (m from the middle, at their own size)."],
			["horns_back", 1.0, 0.4, 2.5, "How far behind the chest the horns stand (m)."],
		]],
	], ["dais", "box", "lid", "horns"]],
]


## A dungeon of `params.style` ("dungeon" / "cave") by its seed (any thread); `params.props` its properties
## (Morpheas's - the game's own without), `params.split` its parts' meshes apart (Morpheas).
static func build(seed: int, params: Dictionary) -> Dictionary:
	return make(str(params.get("style", "dungeon")), seed, params.get("props", {}), bool(params.get("split", false)))


## (A worker) {mesh, flames, rocks (MultiMesh buffer), solids, grid, spots, rooms, start, exit, chest, lights} -
## `split`: and "parts" {part id: its mesh} - an entity a part (PARTS' header), "flame_parts" {a flame's id: its
## mesh}, "rock_rooms" (a cave's boulders by room: [id, from, to] of `rocks`), "joints" (AssetParts').
static func make(st: String, seed: int, props: Dictionary = {}, split := false) -> Dictionary:
	var P := props
	var maze := st == "labyrinth"   # (the Labyrinth: its maze's plan - CosmosDungeon.maze_layout)
	var L := CosmosDungeon.layout(seed, maze)
	var rng: RandomNumberGenerator = L["rng"]
	var n: int = L["n"]
	var depth: Dictionary = L["depth"]
	var parent: Dictionary = L["parent"]
	var start_c: Vector2i = L["start_c"]
	var deepest: Vector2i = L["deepest"]
	var H := float(P.get("ceiling", CosmosDungeon.H))
	var WALL := float(P.get("wall_thickness", CosmosDungeon.WALL))
	var b := CosmosTown.Builder.new()
	b.rng.seed = seed + 1
	b.taper = float(P.get("pillar_taper", 1.35))
	# (each part's builder - an entity a part, "<kind>#<name>": the floor, the roof, each room's walls, each corridor,
	# each pillar, each torch, the chest; one builder in the game - the same draws from the same rng, in the same order)
	var inst := {}
	var bk := func(id: String) -> CosmosTown.Builder:
		if not split:
			return b
		if not inst.has(id):
			var o := CosmosTown.Builder.new()
			o.rng = b.rng
			o.taper = b.taper
			inst[id] = o
		return inst[id]
	# The plan: its rooms as the properties have them (the deepest kept within max_depth).
	var cap := int(P.get("max_depth", 12))
	if cap < 12:
		for c in depth.keys():
			if int(depth[c]) > cap:
				depth.erase(c)
				parent.erase(c)
		deepest = start_c
		for c in depth:
			if int(depth[c]) > int(depth[deepest]):
				deepest = c
	var rects: Dictionary = L["rects"]
	var cell_k := float(P.get("cell_size", 1.0))
	var size_k := float(P.get("room_size", 1.0))
	var shape_k := float(P.get("room_shape", 1.0))
	var start_w := float(P.get("start_room", 9.0))
	var jit := float(P.get("room_variety", 0.0))
	if cell_k != 1.0 or size_k != 1.0 or shape_k != 1.0 or start_w != 9.0 or jit > 0.0:
		var r2 := {}
		for c in rects:
			var r: Rect2 = rects[c]
			var ctr := r.get_center() * cell_k
			var sz := r.size * size_k * Vector2(shape_k, 1.0 / shape_k) if c != start_c else Vector2(start_w, start_w)
			if jit > 0.0 and c != start_c:   # (by the cell's own numbers, not the rng's: the rest stays as it was)
				sz *= Vector2(1.0 + jit * sin(c.x * 12.9898 + c.y * 78.233 + seed), 1.0 + jit * cos(c.x * 39.346 + c.y * 11.135 + seed))
			r2[c] = Rect2(ctr - sz * 0.5, sz)
		rects = r2
	var W := float(L.get("w", CosmosDungeon.CELL * n)) * cell_k
	var fl_t := float(P.get("floor_thickness", 0.6))
	var rf_t := float(P.get("roof_thickness", 0.6))
	var mg := float(P.get("slab_margin", 2.0))
	# The floor and the roof over all of it (the Labyrinth's: over its rooms and ways only - none out past its doorway
	# into the cave passage that comes to it).
	var lo := Vector2(-mg, -mg)
	var hi := Vector2(W + mg, W + mg)
	if maze:
		lo = Vector2(INF, INF)
		hi = -lo
		for c in rects:
			var r: Rect2 = rects[c]
			lo = Vector2(minf(lo.x, r.position.x), minf(lo.y, r.position.y))
			hi = Vector2(maxf(hi.x, r.end.x), maxf(hi.y, r.end.y))
		lo -= Vector2(WALL, WALL)
		hi += Vector2(WALL, WALL)
	(bk.call("halls#floor") as CosmosTown.Builder).box(Vector3(lo.x, -fl_t, lo.y), Vector3(hi.x, 0.0, hi.y), CosmosTown.STONE)
	(bk.call("halls#roof") as CosmosTown.Builder).box(Vector3(lo.x, H, lo.y), Vector3(hi.x, H + rf_t, hi.y), CosmosTown.ROOF)
	var out_rooms: Array = []
	for c in depth:
		out_rooms.append([rects[c], int(depth[c])])
	# Walls round every room, a doorway where a corridor meets it; the corridors' walls.
	var links := {}
	for c in parent:
		var pc: Vector2i = parent[c]
		var dv := Vector2i(signi(pc.x - c.x), signi(pc.y - c.y))   # (the Labyrinth's hall: its one way in from two places out, past its block of rock)
		links[[c, c + dv]] = true
		links[[pc, pc - dv]] = true
	var gap := float(P.get("doorway_width", 3.0))
	var cgap := float(P.get("corridor_width", 3.0))
	var flames: Array = []
	var torch_pos: Array = []
	var walls_at: Array = []    # (each torch's wall: where it's set on it, which room's - the joints')
	var joints: Array = []      # (where each part meets its parent: rooms, corridors and pillars on the floor, torches on their walls)
	var room_n := 0
	var pillar_n := 0
	var corridor_n := 0
	var rocks := PackedFloat32Array()   # (a cave's: boulders lining its walls, lumps overhead - one multimesh)
	var per_room := int(P.get("torches_per_room", 2))
	var t_h := float(P.get("torch_height", 2.6))
	var t_al := float(P.get("torch_along", 0.3))
	var t_gap := float(P.get("wall_gap", 0.25))
	var start_room := ""
	var rock_rooms: Array = []   # (a cave's boulders, room by room: [part id, first float, past the last] of `rocks`)
	for c in depth:
		var r: Rect2 = rects[c]
		var rid := "halls#room%d" % room_n
		room_n += 1
		if c == start_c:
			start_room = rid
		# (its four walls, each a part on the floor - joined at its foot's middle, facing into the room)
		for side in 4:
			var d: Vector2i = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)][side]
			var open: bool = links.has([c, c + d]) or (c == start_c and side == 0)   # (the entrance: its west doorway, the passage down from the gateway)
			var wid := "%s_%s" % [rid, SIDES[side]]
			_room_wall(bk.call(wid), r, side, open, H, WALL, gap)
			joints.append(["halls#floor", wid, _wall_foot(r, side, WALL), Vector3.UP, -Vector3(d.x, 0, d.y)])
			if open and (side == 1 or side == 3):
				var cid := "halls#corridor%d" % corridor_n
				corridor_n += 1
				var r2: Rect2 = rects[c + d] if rects.has(c + d) else rects[c + d * 2]
				var a_id := cid + "_left"
				var b_id := cid + "_right"
				var mid := Vector3((r.end.x + r2.position.x) * 0.5, 0.0, r.get_center().y) if side == 1 else Vector3(r.get_center().x, 0.0, (r.end.y + r2.position.y) * 0.5)
				var across := Vector3(0, 0, 1) if side == 1 else Vector3(1, 0, 0)
				var half := (cgap + WALL) * 0.5
				joints.append(["halls#floor", a_id, mid - across * half, Vector3.UP, across])
				joints.append(["halls#floor", b_id, mid + across * half, Vector3.UP, -across])
				_corridor(bk.call(a_id), r, r2, side == 1, H, WALL, cgap, float(P.get("corridor_kerb", 0.14)), bk.call(b_id))
		_hall_extras(bk, rid, r, c, links, start_c, P, H, WALL, gap, joints, maze)
		# Its torches (two a room - the Labyrinth's: one at each meeting place on a closed wall, two a wall in its halls),
		# each on its wall's face (an arm out to it), never in a doorway.
		for sp: Array in _torch_spots(r, c, links, start_c, maze, per_room, t_al, gap):
			var side: int = sp[0]
			var wall_at := _wall_face(r, side, sp[1], t_h)
			var out_d := _into(side)
			var tp := wall_at + out_d * t_gap
			var tid := "torches#%d" % flames.size()
			_torch(bk.call(tid + "_bracket"), tp, wall_at, out_d, P)
			joints.append(["%s_%s" % [rid, SIDES[side]], tid + "_bracket", wall_at, tp - Vector3(0, float(P.get("bracket_drop", 0.5)) * 0.5, 0) - wall_at, Vector3.UP])
			joints.append([tid + "_bracket", tid + "_flame", tp, Vector3.UP, out_d])   # (the flame in its bracket)
			flames.append(tp)
			torch_pos.append(tp + Vector3(0, 0.3, 0) + out_d * 0.3)
			walls_at.append([wall_at, out_d])
		if maze:   # (the Labyrinth's long passages: a torch half-way along each, on its wall)
			for side in [1, 3]:
				var d2: Vector2i = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)][side]
				if not links.has([c, c + d2]):
					continue
				var r2: Rect2 = rects[c + d2] if rects.has(c + d2) else rects[c + d2 * 2]
				var cg := float(P.get("corridor_width", 3.0))
				var wall_at := Vector3((r.end.x + r2.position.x) * 0.5, t_h, r.get_center().y - cg * 0.5) if side == 1 else Vector3(r.get_center().x - cg * 0.5, t_h, (r.end.y + r2.position.y) * 0.5)
				var out_d := Vector3(0, 0, 1) if side == 1 else Vector3(1, 0, 0)
				if (c.x + c.y) % 2 == 1:   # (the other wall, every other one)
					wall_at += out_d * cg
					out_d = -out_d
				var tp := wall_at + out_d * t_gap
				var tid := "torches#%d" % flames.size()
				_torch(bk.call(tid + "_bracket"), tp, wall_at, out_d, P)
				joints.append([tid + "_bracket", tid + "_flame", tp, Vector3.UP, out_d])
				flames.append(tp)
				torch_pos.append(tp + Vector3(0, 0.3, 0) + out_d * 0.3)
				walls_at.append([wall_at, out_d])
		if st == "cave":
			var rock0 := rocks.size()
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
				var p := Vector3(rng.randf_range(r.position.x, r.end.x), H - 0.2, rng.randf_range(r.position.y, r.end.y))
				var sc := rng.randf_range(0.6, 1.3)
				_rock(rocks, Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3(sc, sc * 0.5, sc)), p + Vector3(0, 0.3, 0)))
			rock_rooms.append([rid + "_boulders", rock0, rocks.size()])
			joints.append(["halls#floor", rid + "_boulders", Vector3(r.get_center().x, 0.0, r.get_center().y), Vector3.UP, Vector3.BACK])
			for k in rng.randi_range(4, 9):   # (boulders along the walls, stalagmites - each a part on the floor, its stalactite on the roof)
				var p := Vector3(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), 0, rng.randf_range(r.position.y + 1.0, r.end.y - 1.0))
				var near_edge := minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.z - r.position.y, r.end.y - p.z)) < 2.2
				var sid := "%s_stone%d" % [rid, k]
				if near_edge:
					var sz := rng.randf_range(0.8, 2.2)
					(bk.call(sid) as CosmosTown.Builder).box(p - Vector3(sz, 0, sz) * 0.5, p + Vector3(sz * 0.5, sz * rng.randf_range(0.5, 1.2), sz * 0.5), CosmosTown.WALL)
					joints.append(["halls#floor", sid, p, Vector3.UP, Vector3.BACK])
				elif rng.randf() < 0.5:
					var hh := rng.randf_range(0.6, 2.4)
					(bk.call(sid) as CosmosTown.Builder).box(p - Vector3(0.25, 0, 0.25), p + Vector3(0.25, hh, 0.25), CosmosTown.STONE)
					(bk.call(sid) as CosmosTown.Builder).box(p - Vector3(0.12, -hh, 0.12), p + Vector3(0.12, hh + 0.4, 0.12), CosmosTown.STONE)
					joints.append(["halls#floor", sid, p, Vector3.UP, Vector3.BACK])
				var drip := p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))   # (stalactites, overhead)
				var did := "%s_drip%d" % [rid, k]
				(bk.call(did) as CosmosTown.Builder).box(drip + Vector3(-0.2, H - rng.randf_range(0.6, 1.6), -0.2), drip + Vector3(0.2, H, 0.2), CosmosTown.STONE, false)
				joints.append(["halls#roof", did, Vector3(drip.x, H, drip.z), Vector3.DOWN, Vector3.BACK])
		else:
			var big := float(P.get("pillar_min_room", 9.5))
			if (r.size.x > big and r.size.y > big and c != start_c) or (c == start_c and int(P.get("pillar_entrance", 0)) == 1):
				for p: Vector3 in _pillar_spots(r, P):   # (the old labyrinth's pillars - red, wider at the top)
					var pid := "pillars#%d" % pillar_n
					pillar_n += 1
					var ys := _column([bk.call(pid + "_base"), bk.call(pid + "_shaft"), bk.call(pid + "_capital")], p, H * float(P.get("pillar_height", 1.0)), P)
					joints.append(["halls#floor", pid + "_base", p, Vector3.UP, Vector3.BACK])   # (its foot on the floor, the shaft on the base, the capital on the shaft)
					joints.append([pid + "_base", pid + "_shaft", p + Vector3(0, ys[0], 0), Vector3.UP, Vector3.BACK])
					joints.append([pid + "_shaft", pid + "_capital", p + Vector3(0, ys[1], 0), Vector3.UP, Vector3.BACK])
		b.spots.append(Vector3(r.get_center().x, 0, r.get_center().y))
	# The entrance: the west doorway of the first room (the passage up to the gateway beyond it).
	var sr: Rect2 = rects[start_c]
	var exit := Vector3(sr.position.x - WALL, 0.0, sr.get_center().y)   # (CosmosDungeon.layout's door, on this plan)
	var start := Vector3(sr.position.x + WALL + 2.0, 0.0, sr.get_center().y)
	var steps := int(P.get("entrance_steps", 0))
	if steps > 0:
		var hb: CosmosTown.Builder = bk.call("halls#steps")
		joints.append(["halls#floor", "halls#steps", Vector3(sr.position.x - WALL, 0.0, sr.get_center().y), Vector3.LEFT, Vector3.UP])   # (down from the entrance's doorway)
		var s0 := hb.rng.state   # (aside: what a property adds leaves the rest's colours as they were)
		for k in steps:   # (up to the doorway from the passage: out west, each lower)
			var x0 := sr.position.x - WALL - 0.4 * (k + 1)
			hb.box(Vector3(x0, -0.18 * (k + 1), sr.get_center().y - gap * 0.5), Vector3(x0 + 0.4, -0.18 * k, sr.get_center().y + gap * 0.5), CosmosTown.STONE)
		hb.rng.state = s0
	# The chest in the deepest room, on a dais; horns on it in the labyrinth - the Labyrinth's beside its master's throne.
	var dr: Rect2 = rects[deepest]
	var chest_p := Vector3(dr.get_center().x, 0.0, dr.get_center().y)
	var throne := {}
	if maze and parent.has(deepest):
		var wi: Vector2i = parent[deepest]
		var fw := Vector3(signi(wi.x - deepest.x), 0.0, signi(wi.y - deepest.y))   # (towards its one way in)
		var t_at := chest_p - fw * (dr.size.x * 0.5 - 7.0)
		throne = _throne(bk.call("halls#throne"), t_at, fw, P)
		joints.append(["halls#floor", "halls#throne", t_at, Vector3.UP, fw])
		chest_p = t_at + fw.cross(Vector3.UP) * 8.5 + fw * 2.0
	var chest := _chest(bk, chest_p, st != "cave", P, joints)
	var chests: Array = []   # (the Labyrinth's treasure rooms: a chest in each, the old ones' bones and jars round it)
	for lc: Vector2i in L.get("loot", []):
		if not rects.has(lc):
			continue
		var lr: Rect2 = rects[lc]
		chests.append(_chest(bk, Vector3(lr.get_center().x, 0.0, lr.get_center().y), false, P, joints))
		_dress(bk.call("halls#dress"), rng, lr)
	# The flames: a separate mesh (they glow).
	var fb := CosmosTown.Builder.new()
	fb.rng.seed = seed + 2   # (its colours by the seed too: the same dungeon every time)
	var fbs := {}   # (Morpheas's: each torch's flame a mesh of its own, beside its bracket)
	for i in flames.size():
		var f := fb
		if split:
			f = CosmosTown.Builder.new()
			f.rng = fb.rng
			fbs["torches#%d_flame" % i] = f
		_flame(f, flames[i], walls_at[i][1], P)
	var TE: GDScript = load("res://scripts/world/life/town_ec.gd")   # (as ECurve cages - town_ec.gd)
	var out := {"mesh": TE.builder_mesh(b, "halls") if not split else ArrayMesh.new(), "flames": TE.builder_mesh(fb, "torches") if not split else ArrayMesh.new(), "solids": b.solids, "grid": b.grid(), "spots": b.spots, "rooms": out_rooms,
		"start": start, "exit": exit, "chest": chest, "lights": torch_pos, "rocks": rocks, "chests": chests, "throne": throne, "torch_at": flames}
	if split:
		# (each part's mesh, the flames' apart - they glow; the parts' solids together, as the game's)
		var parts := {}
		var sol: Array = b.solids.duplicate()
		for id: String in inst:
			var o: CosmosTown.Builder = inst[id]
			if not o.verts.is_empty():
				parts[id] = o.mesh()
			sol.append_array(o.solids)
		var fparts := {}
		for id: String in fbs:
			fparts[id] = (fbs[id] as CosmosTown.Builder).mesh()
		out["parts"] = parts
		out["flame_parts"] = fparts
		out["rock_rooms"] = rock_rooms
		out["solids"] = sol
		joints.append([start_room + "_north", "halls#roof", Vector3(sr.get_center().x, H, sr.position.y - WALL * 0.5), Vector3.UP, Vector3.BACK])   # (on the entrance room's north wall)
		# (only the parts built: a property's extras come and go)
		var built := {}
		for id in parts:
			built[id] = true
		for id in fparts:
			built[id] = true
		for e: Array in rock_rooms:
			if int(e[2]) > int(e[1]):
				built[e[0]] = true
		out["joints"] = joints.filter(func(j): return built.has(j[0]) and built.has(j[1]))
	return out


## A room's sides' names (its walls' parts: "halls#room<n>_west"...), as _room_wall numbers them.
const SIDES := ["west", "east", "north", "south"]


## Where a room's torches go: [side, along (0..1 of its wall)] - never in a doorway. A dungeon's: `per_room` on its
## west and east walls (west, east, west, east), moved off a doorway onto the wall beside it; the Labyrinth's: one on
## a closed wall of each meeting place (none where four ways meet), two on each wall of its halls and rooms.
static func _torch_spots(r: Rect2, c: Vector2i, links: Dictionary, start_c: Vector2i, maze: bool, per_room: int, t_al: float, gap: float) -> Array:
	var out: Array = []
	var open := func(side: int) -> bool:
		var d: Vector2i = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)][side]
		return links.has([c, c + d]) or (c == start_c and side == 0)
	if maze and r.size.x < CosmosDungeon.MAZE_WAY + 1.0:
		for k in 4:
			var side := (k + c.x * 3 + c.y) % 4
			if not open.call(side):
				out.append([side, 0.5])
				break
		return out
	if maze:   # (its rooms: two a wall - its hall, four)
		for side in 4:
			for along in ([0.12, 0.31, 0.69, 0.88] if r.size.x > 30.0 else [0.2, 0.8]):
				out.append([side, along])
		return out
	for k in per_room:
		var side := 0 if k % 2 == 0 else 1
		var along: float = [t_al, 0.6, 1.0 - t_al, 0.25][k]
		var len := r.size.y
		if open.call(side) and absf(along - 0.5) * len < gap * 0.5 + 0.4:   # (in the doorway: onto the wall beside it)
			var stub := (len - gap) * 0.5
			if stub < 1.0:
				continue
			var off := (gap * 0.5 + stub * 0.5) / len
			along = 0.5 + (off if along >= 0.5 else -off)
		out.append([side, along])
	return out


## The point on room `r`'s wall face on `side`, `along` it (0..1), `h` up.
static func _wall_face(r: Rect2, side: int, along: float, h: float) -> Vector3:
	match side:
		0: return Vector3(r.position.x, h, r.position.y + r.size.y * along)
		1: return Vector3(r.end.x, h, r.position.y + r.size.y * along)
		2: return Vector3(r.position.x + r.size.x * along, h, r.position.y)
	return Vector3(r.position.x + r.size.x * along, h, r.end.y)


## Into the room from its wall on `side`.
static func _into(side: int) -> Vector3:
	return [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]


## The middle of the foot of room `r`'s wall on `side` (in its thickness).
static func _wall_foot(r: Rect2, side: int, WALL: float) -> Vector3:
	match side:
		0: return Vector3(r.position.x - WALL * 0.5, 0.0, r.get_center().y)
		1: return Vector3(r.end.x + WALL * 0.5, 0.0, r.get_center().y)
		2: return Vector3(r.get_center().x, 0.0, r.position.y - WALL * 0.5)
	return Vector3(r.get_center().x, 0.0, r.end.y + WALL * 0.5)


## A room's extras (the properties': plinths, cornices, pilasters and lintels on its walls, beams under the roof, its
## floor raised) - each in its part: a wall's on that wall, a lintel a part of its own over its doorway.
static func _hall_extras(bk: Callable, rid: String, r: Rect2, c: Vector2i, links: Dictionary, start_c: Vector2i, P: Dictionary, H: float, WALL: float, gap: float, joints: Array, maze := false) -> void:
	var pl := float(P.get("plinth", 0.14))
	var co := float(P.get("cornice", 0.18))
	var pi := int(P.get("pilasters", 1))
	var bm := int(P.get("roof_beams", 3))
	var li := float(P.get("lintel", 0.6))
	var rf := float(P.get("room_floor", 0.0))
	if pl <= 0.0 and co <= 0.0 and pi == 0 and bm == 0 and li <= 0.0 and rf <= 0.0:
		return
	var rng: RandomNumberGenerator = (bk.call("halls#floor") as CosmosTown.Builder).rng
	var s0 := rng.state   # (aside: what a property adds leaves the rest's colours as they were)
	var mn := Vector3(r.position.x, 0, r.position.y)
	var mx := Vector3(r.end.x, H, r.end.y)
	if rf > 0.0:   # (its floor raised: a slab of its own on the floor)
		(bk.call(rid + "_floor") as CosmosTown.Builder).box(Vector3(mn.x, 0, mn.z), Vector3(mx.x, rf, mx.z), CosmosTown.STONE)
		joints.append(["halls#floor", rid + "_floor", Vector3(r.get_center().x, 0.0, r.get_center().y), Vector3.UP, Vector3.BACK])
	for side in 4:
		var d: Vector2i = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)][side]
		var open: bool = links.has([c, c + d]) or (c == start_c and side == 0)
		var wid := "%s_%s" % [rid, SIDES[side]]
		var wb: CosmosTown.Builder = bk.call(wid)
		var x_side := side < 2
		var at := mn.x if side == 0 else (mx.x if side == 1 else 0.0)
		var at_z := mn.z if side == 2 else (mx.z if side == 3 else 0.0)
		var inward := 1.0 if side % 2 == 0 else -1.0
		var into := -Vector3(d.x, 0, d.y)
		for band in [[pl, 0.0, 0.35], [co, H - 0.3, H]]:   # (plinth, cornice: along the wall, of it)
			var k: float = band[0]
			if k <= 0.0:
				continue
			var w0 := mn.z if x_side else mn.x
			var w1 := mx.z if x_side else mx.x
			var door := (w0 + w1) * 0.5
			for run: Array in ([[w0, door - gap * 0.5], [door + gap * 0.5, w1]] if open and band[1] == 0.0 else [[w0, w1]]):   # (never across a doorway)
				if x_side:
					wb.box(Vector3(at, band[1], run[0]), Vector3(at + k * inward, band[2], run[1]), CosmosTown.STONE, false)
				else:
					wb.box(Vector3(run[0], band[1], at_z), Vector3(run[1], band[2], at_z + k * inward), CosmosTown.STONE, false)
		if open and li > 0.0:   # (a lintel over its doorway: a part on the wall)
			var mid := (mn.z + mx.z) * 0.5 if x_side else (mn.x + mx.x) * 0.5
			var lb: CosmosTown.Builder = bk.call(wid + "_lintel")
			if x_side:
				lb.box(Vector3(at - WALL * inward, H - li, mid - gap * 0.5), Vector3(at, H, mid + gap * 0.5), CosmosTown.WALL, false)
				joints.append([wid, wid + "_lintel", Vector3(at - WALL * 0.5 * inward, H, mid - gap * 0.5), Vector3(0, 0, 1), Vector3.UP])
			else:
				lb.box(Vector3(mid - gap * 0.5, H - li, at_z - WALL * inward), Vector3(mid + gap * 0.5, H, at_z), CosmosTown.WALL, false)
				joints.append([wid, wid + "_lintel", Vector3(mid - gap * 0.5, H, at_z - WALL * 0.5 * inward), Vector3(1, 0, 0), Vector3.UP])
		if not open and pi > 0 and not maze:   # (not the Labyrinth's: its torches hang there; pilasters: each a part on its wall)
			for k in pi:
				var f := (k + 1.0) / (pi + 1.0)
				var pid := "%s_pilaster%d" % [wid, k]
				if x_side:
					var z := lerpf(mn.z, mx.z, f)
					(bk.call(pid) as CosmosTown.Builder).box(Vector3(at, 0, z - 0.3), Vector3(at + 0.25 * inward, H, z + 0.3), CosmosTown.WALL)
					joints.append([wid, pid, Vector3(at, H * 0.5, z), into, Vector3.UP])
				else:
					var x := lerpf(mn.x, mx.x, f)
					(bk.call(pid) as CosmosTown.Builder).box(Vector3(x - 0.3, 0, at_z), Vector3(x + 0.3, H, at_z + 0.25 * inward), CosmosTown.WALL)
					joints.append([wid, pid, Vector3(x, H * 0.5, at_z), into, Vector3.UP])
	bm = roundi(bm * maxf(r.size.y / 9.0, 1.0)) if bm > 0 else 0   # (a long hall: more of them)
	for k in bm:   # (beams across it, east to west, under the roof: each a part on it)
		var z := lerpf(mn.z, mx.z, (k + 1.0) / (bm + 1.0))
		var bid := "%s_beam%d" % [rid, k]
		(bk.call(bid) as CosmosTown.Builder).box(Vector3(mn.x, H - 0.35, z - 0.15), Vector3(mx.x, H, z + 0.15), CosmosTown.WOOD, false)
		joints.append(["halls#roof", bid, Vector3(r.get_center().x, H, z), Vector3.DOWN, Vector3.BACK])
	rng.state = s0


## Where a big room's pillars stand (pillar_layout, pillar_inset).
## The Minotaur's throne (the Labyrinth's hall): at `at` on the floor, facing `fw` (its way in) - a dais of three steps,
## the seat (pale stone, a red front), its high back's wavy crest (the old throne's, of gypsum), gilt bands and lines of
## glowing blue glass on its edges (its master's age's), red arms, horns of consecration on its crest, two red columns
## by it. Where he sits: {at (his feet's place on the dais - the seat's front THRONE_SEAT_BACK m behind it), face}.
const THRONE_SEAT_H := 0.88     # m: the seat over the dais (his seated pose's: throne_idle)
const THRONE_SEAT_BACK := 0.51  # m: the seat's front behind his feet
const THRONE_SEAT_D := 0.75     # m: the seat's depth - its back where his is, 1.24 m behind his feet
static func _throne(b: CosmosTown.Builder, at: Vector3, fw: Vector3, P: Dictionary) -> Dictionary:
	var rt := fw.cross(Vector3.UP)
	var bx := func(u0: float, u1: float, y0: float, y1: float, v0: float, v1: float, slot: int, solid := true) -> void:
		var a := at + rt * u0 + fw * v0 + Vector3(0, y0, 0)
		var c := at + rt * u1 + fw * v1 + Vector3(0, y1, 0)
		b.box(a.min(c), a.max(c), slot, solid)
	var sh := float(P.get("throne_seat", THRONE_SEAT_H))
	var sb := float(P.get("throne_seat_back", THRONE_SEAT_BACK))
	var steps := [[6.5, -4.0, 4.4], [5.5, -3.8, 3.5], [4.5, -3.6, 2.6]]
	for k in 3:   # (the dais: three steps, gilt-edged, a line of glass along each tread's front)
		var st: Array = steps[k]
		bx.call(-st[0], st[0], k * 0.4, k * 0.4 + 0.4, st[1], st[2], CosmosTown.STONE)
		bx.call(-st[0], st[0], k * 0.4 + 0.36, k * 0.4 + 0.42, st[2] - 0.08, st[2] + 0.02, CosmosTown.GLASS, false)
	var top := 1.2
	var seat_f := -sb   # (the seat's front: behind his feet)
	bx.call(-1.7, 1.7, top, top + sh, seat_f - THRONE_SEAT_D, seat_f, CosmosTown.PALE)   # (the seat)
	bx.call(-1.5, 1.5, top + 0.15, top + sh - 0.15, seat_f - 0.02, seat_f + 0.04, CosmosTown.RED, false)
	bx.call(-1.75, 1.75, top + sh - 0.08, top + sh + 0.06, seat_f - THRONE_SEAT_D - 0.05, seat_f + 0.05, CosmosTown.GILT, false)
	for sd in [-1.0, 1.0]:   # (its arms)
		bx.call(sd * 1.7, sd * 2.3, top, top + sh + 1.1, seat_f - THRONE_SEAT_D, seat_f + 0.2, CosmosTown.RED)
		bx.call(sd * 1.66, sd * 2.34, top + sh + 1.1, top + sh + 1.22, seat_f - THRONE_SEAT_D - 0.04, seat_f + 0.24, CosmosTown.GILT, false)
	var bk0 := seat_f - THRONE_SEAT_D
	var crest := [[1.9, 6.0], [1.5, 6.6], [1.0, 6.25], [0.5, 6.9], [0.0, 7.2]]   # (its back's wavy crest: half-widths, heights over the seat)
	for k in crest.size():
		var w0: float = crest[k][0]
		var w1: float = crest[k - 1][0] if k > 0 else 2.0
		var hk: float = crest[k][1]
		for sd in ([-1.0, 1.0] if k < crest.size() - 1 else [1.0]):
			var u0: float = sd * w0 if k < crest.size() - 1 else -0.5
			var u1: float = sd * w1 if k < crest.size() - 1 else 0.5
			bx.call(minf(u0, u1), maxf(u0, u1), top + sh, top + sh + hk, bk0 - 0.7, bk0, CosmosTown.PALE)
	for sd in [-1.0, 1.0]:   # (glass up its edges, gilt on its face)
		bx.call(sd * 1.95, sd * 2.05, top + sh, top + sh + 6.0, bk0 + 0.0, bk0 + 0.06, CosmosTown.GLASS, false)
	bx.call(-1.4, 1.4, top + sh + 2.2, top + sh + 2.45, bk0, bk0 + 0.05, CosmosTown.GILT, false)
	bx.call(-0.12, 0.12, top + sh + 0.3, top + sh + 5.6, bk0, bk0 + 0.06, CosmosTown.GLASS, false)
	for sd in [-1.0, 1.0]:   # (horns of consecration on its crest)
		bx.call(sd * 0.55, sd * 1.05, top + sh + 7.2, top + sh + 8.6, bk0 - 0.55, bk0 - 0.15, CosmosTown.HORNS, false)
	bx.call(-1.1, 1.1, top + sh + 6.9, top + sh + 7.25, bk0 - 0.6, bk0 - 0.1, CosmosTown.HORNS, false)
	for sd in [-1.0, 1.0]:   # (two red columns by it)
		b.column(at + rt * sd * 5.2 + fw * -2.6 + Vector3(0, 1.2, 0), 7.6, 0.55, true)
	return {"at": at + fw * 0.0 + Vector3(0, top, 0), "face": fw, "seat_h": top + sh}


static func _pillar_spots(r: Rect2, P: Dictionary) -> Array:
	var f := float(P.get("pillar_inset", 0.3))
	var out: Array = []
	if r.size.x > 30.0:   # (the Labyrinth's hall: a colonnade either side of the way up to its throne - both ways: it faces its way in)
		var ctr := r.get_center()
		for k in 6:
			var al := -14.0 + k * 6.0
			for sd in [-13.0, 13.0]:
				out.append(Vector3(ctr.x + sd, 0, ctr.y + al))
				out.append(Vector3(ctr.x + al, 0, ctr.y + sd))
		var uniq: Array = []
		for p: Vector3 in out:
			if not uniq.any(func(q: Vector3): return q.distance_to(p) < 3.0):
				uniq.append(p)
		return uniq
	match int(P.get("pillar_layout", 0)):
		1:
			for k in 2:
				out.append(Vector3(r.position.x + r.size.x * (f if k == 0 else 1.0 - f), 0, r.get_center().y))
		2:
			for k in 6:
				out.append(Vector3(r.position.x + r.size.x * lerpf(f, 1.0 - f, (k % 3) / 2.0), 0, r.position.y + r.size.y * (f if k < 3 else 1.0 - f)))
		3:
			for k in 8:
				var a := TAU * k / 8.0
				var ctr := r.get_center()
				out.append(Vector3(ctr.x + cos(a) * r.size.x * (0.5 - f), 0, ctr.y + sin(a) * r.size.y * (0.5 - f)))
		_:
			for k in 4:
				out.append(Vector3(r.position.x + r.size.x * (f if k % 2 == 0 else 1.0 - f), 0, r.position.y + r.size.y * (f if k < 2 else 1.0 - f)))
	return out


## An Aegean column on `at`, `h` high (`bs`: its base's, shaft's and capital's builders; the town's -
## CosmosTown.Builder.column's - in the properties' proportions): a
## dark stone base, the red shaft (wider at the top), the round cushion capital and its square block.
static func _column(bs: Array, at: Vector3, h: float, P: Dictionary) -> Array:
	var b: CosmosTown.Builder = bs[0]   # (its base, its shaft, its capital: each its own builder - one in the game)
	var r := float(P.get("pillar_radius", 0.35))
	var segs := int(P.get("pillar_sides", 12))
	var bw := float(P.get("base_width", 1.45))
	var bk := float(P.get("base_height", 1.0))
	var ck := float(P.get("capital_height", 1.0))
	var cw := float(P.get("capital_width", 1.25)) / 1.25
	var aw := float(P.get("abacus_width", 1.55))
	var sw := float(P.get("pillar_swell", 0.0))
	var r1 := r * b.taper
	var b0 := 0.2 * bk
	var shaft := h - 0.75 if bk == 1.0 and ck == 1.0 else h - b0 - 0.3 * ck - 0.25
	var tiers := int(P.get("base_tiers", 1))
	if tiers > 1:
		var s0 := b.rng.state   # (aside: the rest's colours as they were)
		for t in range(tiers - 1, 0, -1):   # (its lower steps, wider, under the base's own)
			b.lathe(at, [Vector2(r * (bw + 0.3 * t), 0.0), Vector2(r * (bw + 0.3 * t), 0.1 * t * bk)], segs, CosmosTown.BLACK)
		b.rng.state = s0
	b.lathe(at, [Vector2(r * bw, 0.0), Vector2(r * bw, 0.14 * bk), Vector2(r * (bw - 0.3), b0)], segs, CosmosTown.BLACK)
	(bs[1] as CosmosTown.Builder).lathe(at, [Vector2(r, b0), Vector2(lerpf(r, r1, 0.5) + sw * r, b0 + shaft * 0.5), Vector2(r1, b0 + shaft)], segs, CosmosTown.RED, false)
	var cy := b0 + shaft
	var cap: Array = [Vector2(r1, cy), Vector2(r1 * 1.25 * cw, cy + 0.04 * ck)]
	for k in 5:   # (the cushion: a round roll)
		var a := PI * (0.25 + 0.5 * k / 4.0)
		cap.append(Vector2((r1 * 1.05 + r1 * 0.35 * sin(a)) * cw, cy + (0.12 - 0.12 * cos(a) + 0.04) * ck))
	cap.append(Vector2(r1 * 1.1 * cw, cy + 0.3 * ck))
	(bs[2] as CosmosTown.Builder).lathe(at, cap, segs, CosmosTown.BLACK)
	(bs[2] as CosmosTown.Builder).box(at + Vector3(-r1 * aw, cy + 0.3 * ck, -r1 * aw), at + Vector3(r1 * aw, h, r1 * aw), CosmosTown.BLACK, false)
	b.solids.append(AABB(at - Vector3(r1, 0, r1), Vector3(r1 * 2.0, h, r1 * 2.0)))
	return [b0, cy]   # (where the shaft stands on the base, the capital on the shaft)


## A torch's bracket at `tp` (its flame's foot), on the wall at `wall` facing `out` (the properties' extras aside).
static func _torch(b: CosmosTown.Builder, tp: Vector3, wall: Vector3, out: Vector3, P: Dictionary) -> void:
	var bw := float(P.get("bracket_width", 0.08))
	b.box(tp + Vector3(-bw, -float(P.get("bracket_drop", 0.5)), -bw), tp + Vector3(bw, 0.0, bw), CosmosTown.BLACK, false)
	var arm := float(P.get("bracket_arm", 0.06))
	var cup := float(P.get("bracket_cup", 0.05))
	var plate := float(P.get("back_plate", 0.12))
	if arm <= 0.0 and cup <= 0.0 and plate <= 0.0:
		return
	var s0 := b.rng.state   # (aside: the rest's colours as they were)
	if arm > 0.0:   # (from the wall's face out to the bracket, whichever way the wall faces)
		var y := tp.y - float(P.get("bracket_drop", 0.5)) * 0.6
		var w0 := Vector3(wall.x, y, wall.z)
		var w1 := Vector3(tp.x, y, tp.z)
		var lo := Vector3(minf(w0.x, w1.x), y, minf(w0.z, w1.z)) - Vector3(arm, arm, arm) * 0.5
		var hi := Vector3(maxf(w0.x, w1.x), y, maxf(w0.z, w1.z)) + Vector3(arm, arm, arm) * 0.5
		b.box(lo, hi, CosmosTown.BLACK, false)
	if cup > 0.0:
		b.box(tp + Vector3(-bw - cup, -0.12, -bw - cup), tp + Vector3(bw + cup, 0.02, bw + cup), CosmosTown.BLACK, false)
	if plate > 0.0:   # (flat on the wall's face)
		var across := Vector3(absf(out.z), 0.0, absf(out.x)) * plate
		var a := wall - across + Vector3(0, -plate * 1.5 - float(P.get("bracket_drop", 0.5)) * 0.4, 0)
		var e := wall + across + out * 0.05 + Vector3(0, plate * 0.5, 0)
		b.box(Vector3(minf(a.x, e.x), a.y, minf(a.z, e.z)), Vector3(maxf(a.x, e.x), e.y, maxf(a.z, e.z)), CosmosTown.TRIM, false)
	b.rng.state = s0


## A torch's flame on `p` (flame_* properties: tiers narrowing up, leaning out from its wall).
static func _flame(fb: CosmosTown.Builder, p: Vector3, out: Vector3, P: Dictionary) -> void:
	var w := float(P.get("flame_width", 0.1))
	var h := float(P.get("flame_height", 0.32))
	var tiers := int(P.get("flame_tiers", 1))
	var lean := float(P.get("flame_lean", 0.0))
	if tiers == 1 and lean == 0.0:
		# (its bright heart: a drop - the fire itself round it: `fire`)
		fb.lathe(p, [Vector2(0.02, 0.0), Vector2(w * 0.55, h * 0.16), Vector2(w * 0.5, h * 0.36), Vector2(w * 0.22, h * 0.7), Vector2(0.004, h)], 7, 0, false)
		return
	for t in tiers:
		var k := 1.0 - 0.3 * t
		var o := out * lean * (t + 1.0) / tiers
		fb.box(p + o + Vector3(-w * k, h * t / tiers, -w * k), p + o + Vector3(w * k, h * (t + 1.0) / tiers, w * k), 0, false)


## The torches' fire at `at` (each a flame's foot): four tongues each, drawn soft and always moving (camp_fire.gdshader's,
## turned to you about the upright) - one MultiMesh, one draw.
static func fire(at: Array, P := {}) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = at.size() * 4
	var h := float(P.get("flame_height", 0.32))
	for i in at.size():
		for k in 4:
			var s := h * [2.3, 1.7, 1.45, 1.1][k] as float
			var a := i * 1.7 + k * 2.1
			var p: Vector3 = at[i] + Vector3(cos(a) * 0.05, s * 0.44, sin(a) * 0.05) * (1.0 if k else 0.99)
			mm.set_instance_transform(i * 4 + k, Transform3D(Basis.from_scale(Vector3(s, s, s)), p))
			mm.set_instance_color(i * 4 + k, Color(0.8, 0.27 + 0.05 * k, 0.04 + 0.015 * k, 0.42))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world/camp_fire.gdshader")
	m.set_shader_parameter("mode", 0)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Fire"
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


## The flames' glowing material as Morpheas shows them (flame_hue, flame_glow - the game's own: CosmosDungeon's).
static func flame_material(P: Dictionary) -> StandardMaterial3D:
	var hue := float(P.get("flame_hue", 0.0))
	var glow := float(P.get("flame_glow", 2.5))
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.5, 0.12)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.42, 0.08)
	if hue != 0.0:
		fm.albedo_color.h = fposmod(fm.albedo_color.h + hue, 1.0)
		fm.emission.h = fposmod(fm.emission.h + hue, 1.0)
	fm.emission = fm.emission * glow
	return fm


## The deepest room's dais, the chest on it (its lid), horns behind in the labyrinth: where the chest is.
static func _chest(bk: Callable, at: Vector3, horned: bool, P: Dictionary, joints: Array) -> Vector3:
	var b: CosmosTown.Builder = bk.call("chest#dais")   # (the dais, the box, its lid, the horns: each a part - one builder in the game)
	var dw := float(P.get("dais_width", 1.6))
	var dd := float(P.get("dais_depth", 1.2))
	var dh := float(P.get("dais_height", 0.3))
	var turned := int(P.get("chest_turn", 0)) == 1
	var cw := float(P.get("chest_width", 0.6))
	var cd := float(P.get("chest_depth", 0.4))
	if turned:
		var t := cw
		cw = cd
		cd = t
	var ch := float(P.get("chest_height", 0.7))
	var lh := float(P.get("lid_height", 0.1))
	var lo := float(P.get("lid_overhang", 0.05))
	var chest := at + Vector3(0, dh, 0)
	var steps := int(P.get("dais_steps", 1))
	for k in range(steps - 1, 0, -1):   # (its lower steps, wider)
		var s0 := b.rng.state   # (aside: the rest's colours as they were)
		b.box(at + Vector3(-dw - 0.4 * k, 0.0, -dd - 0.4 * k), at + Vector3(dw + 0.4 * k, dh * (steps - k) / steps, dd + 0.4 * k), CosmosTown.STONE)
		b.rng.state = s0
	b.box(chest + Vector3(-dw, -dh, -dd), chest + Vector3(dw, 0.0, dd), CosmosTown.STONE)
	var box: CosmosTown.Builder = bk.call("chest#box")
	box.box(chest + Vector3(-cw, 0.0, -cd), chest + Vector3(cw, ch, cd), CosmosTown.WOOD)
	(bk.call("chest#lid") as CosmosTown.Builder).box(chest + Vector3(-cw - lo, ch, -cd - lo), chest + Vector3(cw + lo, ch + lh, cd + lo), CosmosTown.TRIM, false)
	joints.append(["halls#floor", "chest#dais", at, Vector3.UP, Vector3.BACK])
	joints.append(["chest#dais", "chest#box", chest, Vector3.UP, Vector3.BACK])
	joints.append(["chest#box", "chest#lid", chest + Vector3(0, ch, 0), Vector3.UP, Vector3.BACK])
	var bands := int(P.get("chest_bands", 0))
	if bands > 0:
		var s0 := b.rng.state
		for k in bands:
			var x := lerpf(-cw, cw, (k + 1.0) / (bands + 1.0))
			box.box(chest + Vector3(x - 0.03, 0.0, -cd - 0.02), chest + Vector3(x + 0.03, ch, cd + 0.02), CosmosTown.TRIM, false)
		b.rng.state = s0
	if horned:
		var hat := chest + Vector3(0, 0.0, -float(P.get("horns_back", 1.0)))
		_horns(bk.call("chest#horns"), hat, P)
		joints.append(["chest#dais", "chest#horns", hat, Vector3.UP, Vector3.BACK])
	return chest


## Horns of consecration at `at` along x (CosmosTown.Builder.horns's, in the properties' size): a base, two horns
## curving up and out from it.
static func _horns(b: CosmosTown.Builder, at: Vector3, P: Dictionary) -> void:
	var s := float(P.get("horns_size", 1.0))
	var rise := float(P.get("horns_rise", 0.85))
	var sp := float(P.get("horns_spread", 0.45))
	var w := Vector3(1, 0, 0)
	var t := Vector3(0, 0, 0.2) * s
	b.box(at - w * 0.85 * s - t, at + w * 0.85 * s + t + Vector3(0, 0.28 * s, 0), CosmosTown.HORNS, false)
	for side in [-1.0, 1.0]:
		var pts: Array = []
		var radii: Array = []
		for k in 6:
			var q := k / 5.0
			pts.append(at + w * side * (sp + 0.22 * q * q) * s + Vector3(0, 0.24 + rise * q, 0) * s)
			radii.append(lerpf(0.17, 0.05, q) * s)
		b.tube(pts, radii, 8, CosmosTown.HORNS)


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
static func _room_wall(b: CosmosTown.Builder, r: Rect2, side: int, open: bool, H := CosmosDungeon.H, WALL := CosmosDungeon.WALL, gap := 3.0) -> void:
	var a: Vector3
	var e: Vector3
	match side:
		0: a = Vector3(r.position.x - WALL, 0, r.position.y - WALL); e = Vector3(r.position.x, H, r.end.y + WALL)
		1: a = Vector3(r.end.x, 0, r.position.y - WALL); e = Vector3(r.end.x + WALL, H, r.end.y + WALL)
		2: a = Vector3(r.position.x, 0, r.position.y - WALL); e = Vector3(r.end.x, H, r.position.y)
		_: a = Vector3(r.position.x, 0, r.end.y); e = Vector3(r.end.x, H, r.end.y + WALL)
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
static func _corridor(b: CosmosTown.Builder, r: Rect2, r2: Rect2, along_x: bool, H := CosmosDungeon.H, WALL := CosmosDungeon.WALL, gap := 3.0, kerb := 0.0, b2: CosmosTown.Builder = null) -> void:
	if b2 == null:   # (its two walls: each its own builder in Morpheas)
		b2 = b
	if along_x:
		var z := r.get_center().y
		var x0 := r.end.x + WALL
		var x1 := r2.position.x - WALL
		b.box(Vector3(x0, 0, z - gap * 0.5 - WALL), Vector3(x1, H, z - gap * 0.5), CosmosTown.WALL)
		b2.box(Vector3(x0, 0, z + gap * 0.5), Vector3(x1, H, z + gap * 0.5 + WALL), CosmosTown.WALL)
	else:
		var x := r.get_center().x
		var z0 := r.end.y + WALL
		var z1 := r2.position.y - WALL
		b.box(Vector3(x - gap * 0.5 - WALL, 0, z0), Vector3(x - gap * 0.5, H, z1), CosmosTown.WALL)
		b2.box(Vector3(x + gap * 0.5, 0, z0), Vector3(x + gap * 0.5 + WALL, H, z1), CosmosTown.WALL)
	if kerb > 0.0:   # (a kerb along its walls' foot - aside: the rest's colours as they were)
		var s0 := b.rng.state
		if along_x:
			var z := r.get_center().y
			b.box(Vector3(r.end.x + WALL, 0, z - gap * 0.5), Vector3(r2.position.x - WALL, kerb, z - gap * 0.5 + 0.25), CosmosTown.STONE, false)
			b2.box(Vector3(r.end.x + WALL, 0, z + gap * 0.5 - 0.25), Vector3(r2.position.x - WALL, kerb, z + gap * 0.5), CosmosTown.STONE, false)
		else:
			var x := r.get_center().x
			b.box(Vector3(x - gap * 0.5, 0, r.end.y + WALL), Vector3(x - gap * 0.5 + 0.25, kerb, r2.position.y - WALL), CosmosTown.STONE, false)
			b2.box(Vector3(x + gap * 0.5 - 0.25, 0, r.end.y + WALL), Vector3(x + gap * 0.5, kerb, r2.position.y - WALL), CosmosTown.STONE, false)
		b.rng.state = s0
