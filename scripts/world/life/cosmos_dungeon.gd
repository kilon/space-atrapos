class_name CosmosDungeon
extends Node3D
## A dungeon under a planet's ground (the 3D game): built under its gateway on
## the surface, in the planet's own ground (PlanetShape.dungeons: its rooms and
## corridors carved out of it as boxes - `boxes_of` - and a passage down to it
## from the gateway), walked straight into: its floors, its walls (`push`,
## `floor_top` - Cosmos.walker_bumps / town_floor) and the planet's carved
## ground round it. Laid out by its seed on a grid: rooms joined by corridors
## (a tree from the entrance - its west doorway, the passage - to the deepest
## room, where its chest waits). Built from the towns'
## pieces (CosmosTown.Builder: one mesh, the building shader in its own
## palette - "dungeon": the old labyrinths, dressed stone, red pillars,
## horns; "cave": rough rock, boulders, stalagmites), its walls solid (you,
## your bolts, the camera). Torches burn on the walls (a few lights, no
## shadows). Its dead walk in it: skeleton warriors in the rooms, demons
## deeper in, a demon lord by the chest (CosmosNpc, roles skeleton / demon).
## "labyrinth" (site["dungeon"]["maze"]): the Labyrinth - one on its world (PlanetShape.labyrinth_site), in a
## mountain behind a great cave mouth: a maze of passages (layout(seed, true): MAZE x MAZE cells, every way but one
## a dead end), one way in and out, the Minotaur's hall at its heart - its plan the old labyrinths' stone.

const CELL := 15.0             # m: a grid cell (a room and the way to the next)
const H := 4.6                 # m: the ceiling's height
const WALL := 0.6
const LAMPS := 6               # torch lights at once (the nearest torches')
const MAZE := 11               # the Labyrinth: cells a side ...
const MAZE_CELL := 8.0         # ... this far apart (m) ...
const MAZE_WAY := 4.4          # ... each a stretch of passage this wide (the ways between them 3 m)
const MAZE_HALL := 10.5        # the hall at its heart (m across)

var style := "dungeon"
var maze := false              # (the Labyrinth)
var planet: CosmosPlanet
var site := {}
var built := false
var start := Vector3.ZERO      # (dungeon-local) where you come down
var exit_at := Vector3.ZERO    # the stairs back up
var chest_at := Vector3.ZERO
var chest_open := false
var rooms: Array = []          # [Rect2 (x, z), depth from the entrance]
var spots: Array = []
var lights: Array = []         # torch positions (dungeon-local)
var _solids: Array = []
var _grid := {}
var _task := -1
var _out := {}
var _lamps: Array = []         # the torches' lights: on the torches nearest you
var _boxes: Array = []         # its insides (boxes_of): where you're in it
var _lamp_t := 0.0


func setup(pl: CosmosPlanet, s: Dictionary) -> void:
	planet = pl
	site = s
	style = str(s.get("kind", "dungeon"))
	maze = bool((s.get("dungeon", {}) as Dictionary).get("maze", false))
	if maze:
		style = "labyrinth"
	name = "Labyrinth" if maze else ("Dungeon" if style == "dungeon" else "Cave")
	add_to_group("cam_solid")
	set_meta("cam_reach", CELL * 8.0)
	var seed: int = s["seed"]
	set_meta("edit_key", "dungeon/%s/%d" % [style, seed])   # (the Live Editor's edits: this one - its seed lays it out)
	var st := style
	_boxes = boxes_of(seed, maze)
	_task = Jobs.add(func(): _out = _make(st, seed), false, "dungeon")


func poll() -> bool:
	if built:
		return true
	if _task < 0 or not Jobs.done(_task):
		return false
	Jobs.wait(_task)
	_task = -1
	var mi := MeshInstance3D.new()
	mi.mesh = _out["mesh"]
	mi.material_override = CosmosTown.material("dungeon" if style == "labyrinth" else style)
	add_child(mi)
	var flames := MeshInstance3D.new()
	flames.mesh = _out["flames"]
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.5, 0.12)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.42, 0.08) * 2.5
	flames.material_override = fm
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flames)
	var rocks: PackedFloat32Array = _out["rocks"]
	if rocks.size() > 0:   # (a cave's boulders, one draw)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = CosmosPlanet.rock_mesh()
		mm.instance_count = rocks.size() / 12
		mm.buffer = rocks
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = CosmosStation._mat(Color(0.3, 0.26, 0.22), 0.0, 0.92)
		add_child(mmi)
	_solids = _out["solids"]
	_grid = _out["grid"]
	SolidsEdit.installed(self)   # (its solids as edited in the Live Editor, if they were)
	spots = _out["spots"]
	rooms = _out["rooms"]
	start = _out["start"]
	exit_at = _out["exit"]
	chest_at = _out["chest"]
	lights = _out["lights"]
	for p in lights.slice(0, LAMPS):   # (the torches' light, no shadows: moved to the ones round you)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = 4.0
		l.omni_range = 12.0
		l.omni_attenuation = 1.0
		l.shadow_enabled = false
		l.position = p
		add_child(l)
		_lamps.append(l)
	_out = {}
	built = true
	return true


## Every so often the lights go to the torches nearest the camera (paced by time).
func _process(delta: float) -> void:
	if not built or lights.size() <= LAMPS:
		return
	_lamp_t -= delta
	if _lamp_t > 0.0:
		return
	_lamp_t = 0.4
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := to_local(cam.global_position)
	var near := lights.duplicate()
	near.sort_custom(func(a: Vector3, b: Vector3): return a.distance_squared_to(at) < b.distance_squared_to(at))
	for i in _lamps.size():
		(_lamps[i] as OmniLight3D).position = near[i]


func _exit_tree() -> void:
	if _task >= 0:
		Jobs.wait(_task)
		_task = -1


# --- The walker's deck --------------------------------------------------------------------

func floor_y(hl: Vector3) -> float:
	return floor_top(hl)


func ceiling_y(hl: Vector3) -> float:
	var best := H + 3.0
	for i in _grid.get(_cell(hl), PackedInt32Array()):
		var b: AABB = _solids[i]
		if hl.x > b.position.x and hl.z > b.position.z and hl.x < b.end.x and hl.z < b.end.z and b.position.y > hl.y + 1.0:
			best = minf(best, b.position.y)
	return best


func confine(hl: Vector3, r: float) -> Vector3:
	return hl + push(hl, r)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CosmosTown.CELL), floori(p.z / CosmosTown.CELL))


func floor_top(p: Vector3) -> float:
	var best := -50.0
	for i in _grid.get(_cell(p), PackedInt32Array()):
		var b: AABB = _solids[i]
		if p.x < b.position.x or p.z < b.position.z or p.x > b.end.x or p.z > b.end.z:
			continue
		if b.end.y <= p.y + CosmosSolids.STEP and b.end.y > best:
			best = b.end.y
	return best


func push(p: Vector3, r: float) -> Vector3:
	var out := Vector3.ZERO
	for i in _grid.get(_cell(p), PackedInt32Array()):
		var b: AABB = _solids[i]
		if b.end.y <= p.y + CosmosSolids.STEP or b.position.y >= p.y + 1.8:
			continue
		var q := p + out
		var dx0 := q.x - (b.position.x - r)
		var dx1 := (b.end.x + r) - q.x
		var dz0 := q.z - (b.position.z - r)
		var dz1 := (b.end.z + r) - q.z
		if dx0 <= 0.0 or dx1 <= 0.0 or dz0 <= 0.0 or dz1 <= 0.0:
			continue
		var m := minf(minf(dx0, dx1), minf(dz0, dz1))
		if m == dx0:
			out.x -= dx0
		elif m == dx1:
			out.x += dx1
		elif m == dz0:
			out.z -= dz0
		else:
			out.z += dz1
	return out


## A line through it (the camera, your bolts, the sights): where it first meets a block, or INF.
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	if not built:
		return INF
	var lo := to_local(o)
	var ld := global_basis.inverse() * dir
	var seen := {}
	var best := INF
	var steps := int(limit / (CosmosTown.CELL * 0.5)) + 1
	for k in mini(steps, 60) + 1:
		var p := lo + ld * minf(k * CosmosTown.CELL * 0.5, limit)
		for i in _grid.get(_cell(p), PackedInt32Array()):
			if seen.has(i):
				continue
			seen[i] = true
			var t := CosmosSolids._ray_box(lo, ld, _solids[i], minf(limit, best))
			if t < best:
				best = t
	return best


## Indoors everywhere (the light that goes with you).
func indoors(_p: Vector3) -> bool:
	return true


## Whether local `p` is in its rooms, its corridors or its doorway (in its ground: under its roof).
func inside(p: Vector3) -> bool:
	if p.y < -1.0 or p.y > H + 0.5:
		return false
	for b: AABB in _boxes:
		if b.grow(0.2).has_point(p):
			return true
	return false


# --- The layout (on a worker) ----------------------------------------------------------

## Its plan by its seed (the rooms' grid cells, their depth from the entrance,
## the tree's links, the rooms' rects) - the same for its mesh and its carving.
static func layout(seed: int, labyrinth := false) -> Dictionary:
	if labyrinth:
		return maze_layout(seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := 5
	# A tree of rooms over the grid, from the entrance (west edge, middle).
	var start_c := Vector2i(0, n / 2)
	var depth := {start_c: 0}
	var parent := {}
	var frontier: Array = [start_c]
	var want := rng.randi_range(9, 13)
	while depth.size() < want and not frontier.is_empty():
		var c: Vector2i = frontier[rng.randi() % frontier.size()]
		var opts: Array = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			if nb.x >= 0 and nb.y >= 0 and nb.x < n and nb.y < n and not depth.has(nb):
				opts.append(nb)
		if opts.is_empty():
			frontier.erase(c)
			continue
		var nb: Vector2i = opts[rng.randi() % opts.size()]
		depth[nb] = int(depth[c]) + 1
		parent[nb] = c
		frontier.append(nb)
	var deepest := start_c
	for c in depth:
		if int(depth[c]) > int(depth[deepest]):
			deepest = c
	var rects := {}
	for c in depth:
		var size := Vector2(rng.randf_range(8.0, 12.0), rng.randf_range(8.0, 12.0)) if c != start_c else Vector2(9, 9)
		var ctr := Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)
		rects[c] = Rect2(ctr - size * 0.5, size)
	var sr: Rect2 = rects[start_c]
	return {"n": n, "depth": depth, "parent": parent, "start_c": start_c, "deepest": deepest, "rects": rects, "rng": rng,
		"door": Vector3(sr.position.x - WALL, 0.0, sr.get_center().y)}


## The Labyrinth's plan (as layout's, and "w" - its width, "hall" - the cell at its heart): MAZE x MAZE cells, a maze
## dug through them from the entrance (west edge, middle) by a random walk that backs up at dead ends - every cell
## reached by one way only: long winding passages, blind ends everywhere - and the hall at its heart last, by one way
## in from the furthest of its neighbours (deepest: the Minotaur's, its treasure).
static func maze_layout(seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := MAZE
	var start_c := Vector2i(0, n / 2)
	var hall := Vector2i(n / 2, n / 2)
	var depth := {start_c: 0}
	var parent := {}
	var stack: Array = [start_c]
	while not stack.is_empty():
		var c: Vector2i = stack[-1]
		var opts: Array = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			if nb.x >= 0 and nb.y >= 0 and nb.x < n and nb.y < n and not depth.has(nb):
				opts.append(nb)
		opts = opts.filter(func(x): return x != hall)   # (the hall last: through its deepest neighbour)
		if opts.is_empty():
			stack.pop_back()
			continue
		var nb: Vector2i = opts[rng.randi() % opts.size()]
		depth[nb] = int(depth[c]) + 1
		parent[nb] = c
		stack.append(nb)
	var way_in := start_c
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:   # (the hall: one way in - from the deepest)
		var nb: Vector2i = hall + d
		if depth.has(nb) and int(depth[nb]) > int(depth.get(way_in, -1)):
			way_in = nb
	depth[hall] = int(depth[way_in]) + 1
	parent[hall] = way_in
	var rects := {}
	for c in depth:
		var size := Vector2(MAZE_HALL, MAZE_HALL) if c == hall else Vector2(MAZE_WAY, MAZE_WAY)
		var ctr := Vector2((c.x + 0.5) * MAZE_CELL, (c.y + 0.5) * MAZE_CELL)
		rects[c] = Rect2(ctr - size * 0.5, size)
	var sr: Rect2 = rects[start_c]
	return {"n": n, "depth": depth, "parent": parent, "start_c": start_c, "deepest": hall, "hall": hall, "rects": rects, "rng": rng,
		"door": Vector3(sr.position.x - WALL, 0.0, sr.get_center().y), "w": MAZE_CELL * n}


## Its insides as boxes (dungeon-local): each room, each corridor from room to
## room, the entrance's doorway - a little into its walls (the carved rock's face
## behind them). PlanetShape carves them out of the ground.
static func boxes_of(seed: int, labyrinth := false) -> Array:
	var L := layout(seed, labyrinth)
	var rects: Dictionary = L["rects"]
	var out: Array = []
	var g := 0.3
	for c in rects:
		var r: Rect2 = rects[c]
		out.append(AABB(Vector3(r.position.x - g, -g, r.position.y - g), Vector3(r.size.x + g * 2.0, H + g * 2.0, r.size.y + g * 2.0)))
	for c in L["parent"]:
		var a: Rect2 = rects[c]
		var b: Rect2 = rects[L["parent"][c]]
		var lo := Vector2(minf(a.get_center().x, b.get_center().x), minf(a.get_center().y, b.get_center().y))
		var hi := Vector2(maxf(a.get_center().x, b.get_center().x), maxf(a.get_center().y, b.get_center().y))
		var half := 1.5 + g   # (the corridor's 3 m, into its walls)
		if absf(a.get_center().y - b.get_center().y) < 0.01:
			out.append(AABB(Vector3(lo.x, -g, lo.y - half), Vector3(hi.x - lo.x, H + g * 2.0, half * 2.0)))
		else:
			out.append(AABB(Vector3(lo.x - half, -g, lo.y), Vector3(half * 2.0, H + g * 2.0, hi.y - lo.y)))
	var d: Vector3 = L["door"]
	out.append(AABB(Vector3(d.x - 1.5, -g, d.z - 1.5 - g), Vector3(2.5, H + g * 2.0, 3.0 + g * 2.0)))   # (the doorway west: the passage comes in there)
	return out


## (A worker) Its mesh, its torches' flames, a cave's boulders, its solids and spots: DungeonLook's (edited in Morpheas).
static func _make(st: String, seed: int) -> Dictionary:
	if st == "labyrinth":   # (a torch every other stretch of passage: a long, dim maze)
		return DungeonLook.make(st, seed, {"torches_per_room": 1})
	return DungeonLook.make(st, seed)
