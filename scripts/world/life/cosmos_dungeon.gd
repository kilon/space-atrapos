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
## mountain behind a great cave mouth: a maze of long, wide passages (layout(seed, true): MAZE x MAZE meeting places
## MAZE_CELL apart, every way but one a dead end), one way in and out, the Minotaur's hall at its heart, treasure
## rooms at its deepest dead ends (their chests: `chests`) - its plan the old labyrinths' stone. Torches all through
## it, brighter (MAZE_LAMPS); Ariadne's thread - a golden line on its floor - follows you from its doorway, the way you
## came (`thread`), and what you've seen of it is charted (CosmosGame.extra "labyrinth_seen": the planet map's plan).

const CELL := 15.0             # m: a grid cell (a room and the way to the next)
const H := 4.6                 # m: the ceiling's height
const WALL := 0.6
const LAMPS := 6               # torch lights at once (the nearest torches')
const MAZE := 9                # the Labyrinth: meeting places a side ...
const MAZE_CELL := 20.0        # ... this far apart (m): long passages between them ...
const MAZE_WAY := 6.5          # ... each this wide ...
const MAZE_GAP := 5.0          # ... the passages between them this wide
const MAZE_HALL := 52.0        # the hall at its heart (m across: the 3 x 3 places there - the eight round it rock)
const MAZE_H := 10.0           # m: its ceiling's height (the dungeons' H)
const MAZE_ROOM := 13.0        # a treasure room (m across) ...
const MAZE_ROOMS := 7          # ... at as many of its deepest dead ends
const MAZE_LAMPS := 12         # its torches' lights at once
const WALK := "res://scripts/world/life/labyrinth_walk.gd"   # (the Labyrinth's: its chests, Ariadne's thread, its chart)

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
	var seed: int = s["seed"]
	set_meta("edit_key", "dungeon/%s/%d" % [style, seed])   # (the Live Editor's edits: this one - its seed lays it out)
	var st := style
	_boxes = boxes_of(seed, maze)
	set_meta("cam_reach", reach_of(_boxes))
	var out := {}   # (its own holder: the dungeon may be gone before it's done - _exit_tree lets it go)
	_out = out
	_task = Jobs.add(func(): out.merge(_make(st, seed)), false, "dungeon")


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
	add_child(DungeonLook.fire(_out["torch_at"]))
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
	set_meta("throne", _out.get("throne", {}))   # (the Labyrinth's hall: its master's throne - {at, face, seat_h}, dungeon-local)
	lights = _out["lights"]
	if maze:   # (its treasure chests, Ariadne's thread, its chart: LabyrinthWalk - a child of its own)
		var lw: Node = load(WALK).new()
		lw.name = "Walk"
		add_child(lw)
		lw.setup(self, _out.get("chests", []))
	for p in lights.slice(0, MAZE_LAMPS if maze else LAMPS):   # (the torches' light, no shadows: moved to the ones round you)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = 6.0 if maze else 4.0
		l.omni_range = 17.0 if maze else 12.0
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
	if not built or lights.size() <= _lamps.size():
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
		Jobs.drop(_task)   # (not waited for: up to half a second)
		_task = -1


# --- The walker's deck --------------------------------------------------------------------

func floor_y(hl: Vector3) -> float:
	return floor_top(hl)


func ceiling_y(hl: Vector3) -> float:
	var best := (MAZE_H if maze else H) + 3.0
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


## The camera at global `p` kept `r` m clear of its blocks - their faces, edges and corners (the near plane's corners
## reach past the camera's own point: no wall cut through on a slant): pushed out of each one near it; one it's got
## into, back towards `pivot` (where it looks from - you) till it's out. Global.
func cam_keep(p: Vector3, r: float, pivot: Vector3) -> Vector3:
	if not built:
		return p
	var l := to_local(p)
	var pv := to_local(pivot)
	for it in 16:
		var moved := false
		var seen := {}
		var c0 := _cell(l)
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for i in _grid.get(c0 + Vector2i(dx, dz), PackedInt32Array()):
					if seen.has(i):
						continue
					seen[i] = true
					var b: AABB = _solids[i]
					var q := l.clamp(b.position, b.end)
					var dv := l - q
					var dd := dv.length()
					if dd >= r:
						continue
					if dd < 0.0001:   # (in it: back towards you)
						l = l.move_toward(pv, 0.2)
					else:
						l = q + dv / dd * r
					moved = true
		if not moved:
			break
	return to_global(l)


## How far its insides reach from its origin (its doorway), m - and a margin: the camera checks its walls only that
## near (Cosmos.camera_clear's "cam_reach"; the Labyrinth, ~180 m across, went past a fixed 64 m and later 120 m).
static func reach_of(boxes: Array) -> float:
	var r := CELL * 8.0
	for b: AABB in boxes:
		for k in 8:
			r = maxf(r, b.get_endpoint(k).length() + 10.0)
	return r


## Indoors everywhere (the light that goes with you).
func indoors(_p: Vector3) -> bool:
	return true


## The way from local `from` to local `to` through its rooms (its dead coming for you from another room): where to
## head now - the doorway of this room on the way (its rooms are a tree: one way between any two), past it down the
## corridor to the next room's middle; `to` itself in the same room (or the Labyrinth: the Minotaur's own way).
func way_to(from: Vector3, to: Vector3) -> Vector3:
	if maze:
		return to
	if not has_meta("route_L"):   # (its plan: the rooms' cells and the tree's links - laid out once, kept)
		set_meta("route_L", layout(int(site.get("seed", 0))))
	var L: Dictionary = get_meta("route_L")
	var rects: Dictionary = L["rects"]
	var a := Vector2i(floori(from.x / CELL), floori(from.z / CELL))
	var b := Vector2i(floori(to.x / CELL), floori(to.z / CELL))
	if a == b or not rects.has(a) or not rects.has(b):
		return to
	var par: Dictionary = L["parent"]
	var up_b: Array = [b]   # (b's line back to the entrance)
	while par.has(up_b[-1]):
		up_b.append(par[up_b[-1]])
	var nxt: Vector2i = par.get(a, a)   # (up towards the entrance - unless b is down this room's branch)
	var i := up_b.find(a)
	if i > 0:
		nxt = up_b[i - 1]
	if nxt == a:
		return to
	var r: Rect2 = rects[a]
	var ca := r.get_center()
	var dn := Vector2(nxt - a)
	if r.grow(0.3).has_point(Vector2(from.x, from.z)):   # (in the room: to its doorway on that side, a step past it)
		var edge := ca + dn * (absf(dn.x) * r.size.x + absf(dn.y) * r.size.y) * 0.5 + dn * 1.5
		return Vector3(edge.x, from.y, edge.y)
	var rel := Vector2(from.x, from.z) - ca
	if rel.dot(dn) > 0.0 and absf(rel.dot(Vector2(dn.y, -dn.x))) < 1.5:   # (in that corridor: along it to the next room)
		var cn: Vector2 = (rects[nxt] as Rect2).get_center()
		return Vector3(cn.x, from.y, cn.y)
	return Vector3(ca.x, from.y, ca.y)   # (in another corridor off this room: back into it first)


## Whether local `p` is in its rooms, its corridors or its doorway (in its ground: under its roof).
func inside(p: Vector3) -> bool:
	if p.y < -1.0 or p.y > (MAZE_H if maze else H) + 0.5:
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
		opts = opts.filter(func(x): return absi(x.x - hall.x) > 1 or absi(x.y - hall.y) > 1)   # (the hall's block left out: the hall last)
		if opts.is_empty():
			stack.pop_back()
			continue
		var nb: Vector2i = opts[rng.randi() % opts.size()]
		depth[nb] = int(depth[c]) + 1
		parent[nb] = c
		stack.append(nb)
	var way_in := start_c
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:   # (the hall: one way in - from the deepest place straight out from it, past its block)
		var nb: Vector2i = hall + d * 2
		if depth.has(nb) and int(depth[nb]) > int(depth.get(way_in, -1)):
			way_in = nb
	depth[hall] = int(depth[way_in]) + 1
	parent[hall] = way_in
	# Its treasure rooms: at its deepest dead ends (a way in, none on), none side by side, none by the hall.
	var has_kids := {}
	for c in parent:
		has_kids[parent[c]] = true
	var ends: Array = depth.keys().filter(func(c): return not has_kids.has(c) and c != start_c and c != hall)
	ends.sort_custom(func(a, b): return int(depth[a]) > int(depth[b]))
	var loot: Array = []
	for c: Vector2i in ends:
		if loot.size() >= MAZE_ROOMS:
			break
		if absi(c.x - hall.x) <= 2 and absi(c.y - hall.y) <= 2:
			continue
		if loot.any(func(o: Vector2i): return absi(o.x - c.x) <= 1 and absi(o.y - c.y) <= 1):
			continue
		loot.append(c)
	var rects := {}
	for c in depth:
		var w := MAZE_HALL if c == hall else (MAZE_ROOM if c in loot else MAZE_WAY)
		var ctr := Vector2((c.x + 0.5) * MAZE_CELL, (c.y + 0.5) * MAZE_CELL)
		rects[c] = Rect2(ctr - Vector2(w, w) * 0.5, Vector2(w, w))
	var sr: Rect2 = rects[start_c]
	return {"n": n, "depth": depth, "parent": parent, "start_c": start_c, "deepest": hall, "hall": hall, "rects": rects, "rng": rng,
		"door": Vector3(sr.position.x - WALL, 0.0, sr.get_center().y), "w": MAZE_CELL * n, "loot": loot}


## Its insides as boxes (dungeon-local): each room, each corridor from room to
## room, the entrance's doorway - a little into its walls (the carved rock's face
## behind them). PlanetShape carves them out of the ground.
static func boxes_of(seed: int, labyrinth := false) -> Array:
	var L := layout(seed, labyrinth)
	var rects: Dictionary = L["rects"]
	var out: Array = []
	var g := 0.3
	var hh := MAZE_H if labyrinth else H   # (the Labyrinth's ceiling higher)
	for c in rects:
		var r: Rect2 = rects[c]
		out.append(AABB(Vector3(r.position.x - g, -g, r.position.y - g), Vector3(r.size.x + g * 2.0, hh + g * 2.0, r.size.y + g * 2.0)))
	for c in L["parent"]:
		var a: Rect2 = rects[c]
		var b: Rect2 = rects[L["parent"][c]]
		var lo := Vector2(minf(a.get_center().x, b.get_center().x), minf(a.get_center().y, b.get_center().y))
		var hi := Vector2(maxf(a.get_center().x, b.get_center().x), maxf(a.get_center().y, b.get_center().y))
		var half := (MAZE_GAP if labyrinth else 3.0) * 0.5 + g   # (the corridor's 3 m - the Labyrinth's wider - into its walls)
		if absf(a.get_center().y - b.get_center().y) < 0.01:
			out.append(AABB(Vector3(lo.x, -g, lo.y - half), Vector3(hi.x - lo.x, hh + g * 2.0, half * 2.0)))
		else:
			out.append(AABB(Vector3(lo.x - half, -g, lo.y), Vector3(half * 2.0, hh + g * 2.0, hi.y - lo.y)))
	var d: Vector3 = L["door"]
	var dw := MAZE_GAP if labyrinth else 3.0
	out.append(AABB(Vector3(d.x - 1.5, -g, d.z - dw * 0.5 - g), Vector3(2.5, hh + g * 2.0, dw + g * 2.0)))   # (the doorway west: the passage comes in there)
	return out


## (A worker) Its mesh, its torches' flames, a cave's boulders, its solids and spots: DungeonLook's (edited in Morpheas).
static func _make(st: String, seed: int) -> Dictionary:
	if st == "labyrinth":   # (its ways wide; its torches DungeonLook's maze placing - one at every meeting place, more in its rooms)
		return DungeonLook.make(st, seed, {"doorway_width": MAZE_GAP, "corridor_width": MAZE_GAP, "ceiling": MAZE_H, "torch_height": 3.4})
	return DungeonLook.make(st, seed)



## The Labyrinth's walk (LabyrinthWalk: its chests, Ariadne's thread, its chart), or null (not the Labyrinth, not built).
func walk() -> Node:
	return get_node_or_null("Walk")


## The place (its plan's cell) under dungeon-local `p` (the Labyrinth's).
static func maze_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / MAZE_CELL), floori(p.z / MAZE_CELL))
