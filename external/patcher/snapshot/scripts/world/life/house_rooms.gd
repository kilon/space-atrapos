extends RefCounted
## A town house's rooms (no class name - CosmosTown preloads it: HouseRooms): its floors cut on the kit's 4 m cells into a
## hall and rooms - on the ground floor (the front door's) a living room, a kitchen, a bathroom, an office and, a house of
## one storey, its bedrooms; upstairs bedrooms and a bathroom - each room one or a few cells, its doorway onto the hall
## (or, cut off from it, onto a room that is). The hall: the cells in a line from the front door through the house and on
## the ground floor the way to the stairs' foot (a spiral staircase in the corner cell 0,0 - CosmosTown.Builder.block - one
## turn a storey round its column: its foot and its head both on cell 1,0's side), upstairs a line from its head. Partitions:
## kit walls between rooms, a doorway in each room's own. Furnished as lived in - beds, a hearth, a table and benches,
## couches, a bath and a basin, a desk - never in front of a doorway. Its posts: where its people sleep, sit, cook, work
## and wash ([kind, at (town-local), face, clip, the way there from the front door: points]) - their life: town_homes.gd.
##   var hp := HouseRooms.plan(nx, nz, storeys, door, dcell, rng)
##   HouseRooms.walls(hp, st, at, y, pc)              # (block: the partitions of storey st, as kit pieces)
##   HouseRooms.furnish(b, hp, mn, base, door, dcell) # (block: what's in it - returns its posts)

const C := 4.0                 # m: a cell (BuildKit.CELL)
const T := 0.24                # m: a wall's inner face from the cell's edge (half a wall and a little)
const CLEAR := 1.15            # m: kept free before every doorway
const ROOM_LEAST := 2           # cells a room at the least (8 x 4 m: room to walk round what's in it)
const ROOM_MOST := 6            # cells a room at the most
const SPIRAL := 12             # its spiral staircase's treads a turn (BuildKit's stairs_spiral)
const HALL := -1
const STAIR := -2              # (the stairs' cell: the flight below, the stairwell above)

## What each floor's rooms are, in turn (the largest first; bathrooms the smallest rooms).
const ONE_FLOOR := ["living", "kitchen", "bath", "bed", "bed", "bath", "office", "bed"]
const GROUND := ["living", "kitchen", "office", "bath", "bed"]   # (the bathrooms made sure of after: _split)
const UPSTAIRS := ["bath", "bed", "bed", "bed", "bath", "bed"]
const NAMES := {"living": "living room", "kitchen": "kitchen", "bath": "bathroom", "bed": "bedroom", "office": "study", "hall": "hall"}


# --- The plan ------------------------------------------------------------------------------------------------------

## A house `nx` x `nz` cells, `storeys` high, its front door on side `door` (0 -x, 1 +x, 2 -z, 3 +z) at cell `dcell`
## along it: {nx, nz, storeys, door, dcell, floors: [{cell: room index a cell (i * nz + j; HALL, STAIR), rooms: [{kind,
## r: Rect2i (cells), door: [cell in, cell out]}]}]}.
static func plan(nx: int, nz: int, storeys: int, door: int, dcell: int, rng: RandomNumberGenerator) -> Dictionary:
	var floors: Array = []
	for f in storeys:
		var cell := PackedInt32Array()
		cell.resize(nx * nz)
		cell.fill(-9)
		for c: Vector2i in _hall(nx, nz, storeys, f, door, dcell):
			cell[c.x * nz + c.y] = HALL
		if storeys > 1:
			cell[0] = STAIR
		var rects: Array = []
		for i in nx:
			for j in nz:
				if cell[i * nz + j] == -9:
					rects.append(Rect2i(i, j, 1, 1))
		var kinds: Array = (ONE_FLOOR if storeys == 1 else (GROUND if f == 0 else UPSTAIRS)).duplicate()
		kinds.resize(mini(kinds.size(), maxi(1, rects.size() / ROOM_LEAST)))   # (spacious: two cells a room at the least - 8 x 4 m)
		while rects.size() > kinds.size() or rects.any(func(r): return r.get_area() < ROOM_LEAST):   # (the two smallest side by side that make a rectangle: one room)
			var best := Vector2i(-1, -1)
			var ba := 99
			for a in rects.size():
				for b in range(a + 1, rects.size()):
					var u := _union(rects[a], rects[b])
					if u.size.x == 0 or u.get_area() > ROOM_MOST:
						continue
					var ar := u.get_area() * 10 + rng.randi() % 10
					if ar < ba:
						ba = ar
						best = Vector2i(a, b)
			if best.x < 0:
				break
			rects[best.x] = _union(rects[best.x], rects[best.y])
			rects.remove_at(best.y)
		kinds.resize(mini(kinds.size(), rects.size()))
		var big: Array = kinds.filter(func(k): return k != "bath")
		var baths := kinds.size() - big.size()
		var order := range(rects.size())
		order.sort_custom(func(a, b): return rects[a].get_area() > rects[b].get_area())
		var rooms: Array = []
		rooms.resize(rects.size())
		for k in order.size():
			var kind: String = big[k] if k < big.size() else ("bath" if k >= order.size() - baths else "bed")
			rooms[order[k]] = {"kind": kind, "r": rects[order[k]], "door": []}
		floors.append({"cell": cell, "rooms": rooms})
	# A house has two bedrooms and two bathrooms at the least: the largest room that can spare it cut in two for them.
	for need in [["bed", 2], ["bath", 2]]:
		while _count(floors, need[0]) < int(need[1]):
			if not _split(floors, str(need[0])):
				break
	for fl: Dictionary in floors:
		var cell: PackedInt32Array = fl["cell"]
		var rooms: Array = fl["rooms"]
		for ri in rooms.size():
			var r: Rect2i = rooms[ri]["r"]
			for i in range(r.position.x, r.end.x):
				for j in range(r.position.y, r.end.y):
					cell[i * nz + j] = ri
		_doorways(rooms, cell, nx, nz, rng)
	return {"nx": nx, "nz": nz, "storeys": storeys, "door": door, "dcell": dcell, "floors": floors}


static func _count(floors: Array, kind: String) -> int:
	var n := 0
	for fl: Dictionary in floors:
		for rm: Dictionary in fl["rooms"]:
			n += 1 if str(rm["kind"]) == kind else 0
	return n


## A room of `kind` cut from the largest that can spare one (each half two cells at the least - a bathroom one): its
## longer side halved. Upstairs first for a bedroom; never the kitchen, nor the last living room. False: none could.
static func _split(floors: Array, kind: String) -> bool:
	var least := 1 if kind == "bath" else ROOM_LEAST
	var best: Array = []
	var ba := -1
	for f in floors.size():
		for ri in (floors[f]["rooms"] as Array).size():
			var rm: Dictionary = floors[f]["rooms"][ri]
			var r: Rect2i = rm["r"]
			var k := str(rm["kind"])
			if k in ["kitchen", "living"] and r.get_area() < 2 * ROOM_LEAST + least:
				continue
			if k == "bath" and _count(floors, "bath") <= 2 and kind == "bed":
				continue
			var long := maxi(r.size.x, r.size.y)
			var keep := ROOM_LEAST if k != "bath" else 1
			var cut := mini(r.size.x, r.size.y)
			if long < 2 or (long - long / 2) * cut < keep or (long / 2) * cut < least:
				continue
			var score := r.get_area() * 10 + (5 if f > 0 else 0) - (20 if k in ["kitchen", "living"] else 0)
			if score > ba:
				ba = score
				best = [f, ri]
	if best.is_empty():
		return false
	var rm: Dictionary = floors[best[0]]["rooms"][best[1]]
	var r: Rect2i = rm["r"]
	var a: Rect2i
	var b: Rect2i
	if r.size.x >= r.size.y:
		var h := r.size.x / 2
		a = Rect2i(r.position, Vector2i(r.size.x - h, r.size.y))
		b = Rect2i(r.position + Vector2i(r.size.x - h, 0), Vector2i(h, r.size.y))
	else:
		var h := r.size.y / 2
		a = Rect2i(r.position, Vector2i(r.size.x, r.size.y - h))
		b = Rect2i(r.position + Vector2i(0, r.size.y - h), Vector2i(r.size.x, h))
	rm["r"] = a
	(floors[best[0]]["rooms"] as Array).append({"kind": kind, "r": b, "door": []})
	return true


## The hall's cells on floor `f`: from the front door in a line through the house and (stairs) to the stairs' foot - or
## upstairs a line from the stairs' head along the house's length.
static func _hall(nx: int, nz: int, storeys: int, f: int, door: int, dcell: int) -> Array:
	var out: Array = []
	if f == 0:
		for k in (nx if door < 2 else nz):
			out.append(Vector2i(k, dcell) if door < 2 else Vector2i(dcell, k))
		if storeys > 1:   # (the stairs' foot: cell 1,0 beside the flight - and the way to it from the line)
			for c in _way(Vector2i(1, 0), out, nx, nz):
				if not c in out:
					out.append(c)
	else:   # (from the spiral's head, cell 1,0: along the house's length)
		if nx >= nz:
			for i in range(1, nx):
				out.append(Vector2i(i, 0))
		else:
			for j in nz:
				out.append(Vector2i(1, j))
	return out


## The cells from `a` to the nearest of `to` (not through the stairs' corner): a breadth-first way.
static func _way(a: Vector2i, to: Array, nx: int, nz: int) -> Array:
	var from := {a: a}
	var q: Array = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c in to:
			var out: Array = []
			while c != a:
				out.append(c)
				c = from[c]
			out.append(a)
			return out
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= nx or n.y >= nz or from.has(n) or n == Vector2i.ZERO:
				continue
			from[n] = c
			q.append(n)
	return [a]


## Two cells' rectangles as one, if they make one (side by side, a whole side shared) - else an empty one.
static func _union(a: Rect2i, b: Rect2i) -> Rect2i:
	if a.position.y == b.position.y and a.size.y == b.size.y and (a.end.x == b.position.x or b.end.x == a.position.x):
		return a.merge(b)
	if a.position.x == b.position.x and a.size.x == b.size.x and (a.end.y == b.position.y or b.end.y == a.position.y):
		return a.merge(b)
	return Rect2i()


## Each room's doorway: onto the hall where it touches it (a cell along that side, near its middle) - else onto a room
## that's already reached.
static func _doorways(rooms: Array, cell: PackedInt32Array, nx: int, nz: int, rng: RandomNumberGenerator) -> void:
	var reached := {HALL: true}
	for pass_n in rooms.size() + 1:
		var more := false
		for ri in rooms.size():
			if not (rooms[ri]["door"] as Array).is_empty():
				continue
			var r: Rect2i = rooms[ri]["r"]
			var opts: Array = []
			for i in range(r.position.x, r.end.x):
				for j in range(r.position.y, r.end.y):
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var n: Vector2i = Vector2i(i, j) + d
						if n.x < 0 or n.y < 0 or n.x >= nx or n.y >= nz:
							continue
						var o := cell[n.x * nz + n.y]
						if o != ri and reached.has(o):
							opts.append([Vector2i(i, j), n, 0 if o == HALL else 1])
			if opts.is_empty():
				more = true
				continue
			var hall_ones := opts.filter(func(o): return int(o[2]) == 0)
			var pick: Array = hall_ones if not hall_ones.is_empty() else opts
			var o: Array = pick[(pick.size() - 1) / 2 if pick.size() > 2 else rng.randi() % pick.size()]
			rooms[ri]["door"] = [o[0], o[1]]
			reached[ri] = true
		if not more:
			return


# --- The partitions --------------------------------------------------------------------------------------------------

## Storey `st`'s partitions as kit pieces (pc: CosmosTown.Builder.block's - type, place, turn, part name, out): a wall
## between two rooms or a room and the hall, a doorway where a room's door is; none along the hall, nor between it and
## the stairs.
static func walls(hp: Dictionary, st: int, at: Callable, y: float, pc: Callable) -> void:
	var nx: int = hp["nx"]
	var nz: int = hp["nz"]
	var fl: Dictionary = hp["floors"][st]
	var cell: PackedInt32Array = fl["cell"]
	var doors := {}
	for rm: Dictionary in fl["rooms"]:
		var d: Array = rm["door"]
		if not d.is_empty():
			doors[_edge(d[0], d[1])] = true
	for i in nx:
		for j in nz:
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n: Vector2i = Vector2i(i, j) + d
				if n.x >= nx or n.y >= nz:
					continue
				var a := cell[i * nz + j]
				var b := cell[n.x * nz + n.y]
				if a == b or (a < 0 and b < 0):
					continue
				var t := "doorway" if doors.has(_edge(Vector2i(i, j), n)) else "wall"
				if d.x == 1:
					pc.call(t, at.call(n.x, j + 0.5, y), 3, "room_%s%d_%d_%d" % [t, st, i, j], Vector3.UP)
				else:
					pc.call(t, at.call(i + 0.5, n.y, y), 0, "room_%s%d_%d_%d" % [t, st, i, j], Vector3.UP)


static func _edge(a: Vector2i, b: Vector2i) -> String:
	var lo := a if (a.x < b.x or (a.x == b.x and a.y < b.y)) else b
	var hi := b if lo == a else a
	return "%d,%d|%d,%d" % [lo.x, lo.y, hi.x, hi.y]


# --- What's in it, and its posts -----------------------------------------------------------------------------------

## Its rooms furnished (b: the builder - its box, sub, _jar; mn: its cells' corner, town-local; base: its ground floor's
## top) - and its people's posts: {posts: [[kind, at, face, clip, way]], entry: the front door's inside, out: outside
## it, rooms: [[kind name, floor, middle]]}.
static func furnish(b, hp: Dictionary, mn: Vector2, base: float) -> Dictionary:
	var posts: Array = []
	var names: Array = []
	var nb := 0   # (bedrooms so far: the first the parents' - a big bed)
	for f in (hp["floors"] as Array).size():
		var y := base + f * BuildKit.WALL_H
		var fl: Dictionary = hp["floors"][f]
		for ri in (fl["rooms"] as Array).size():
			var rm: Dictionary = fl["rooms"][ri]
			if (rm["door"] as Array).is_empty():
				continue   # (never reached: left bare)
			var fr := _frame(hp, f, ri, mn, y)
			names.append([str(NAMES.get(rm["kind"], rm["kind"])), f, fr["mid"]])
			var way := _route(hp, f, ri, mn, base)
			var got: Array = []
			match str(rm["kind"]):
				"bed":
					got = _bedroom(b, fr, nb == 0)
					nb += 1
				"kitchen": got = _kitchen(b, fr)
				"living": got = _living(b, fr)
				"bath": got = _bath(b, fr)
				"office": got = _office(b, fr)
			for p: Array in got:   # [kind, at, face, clip, stand]
				var w: Array = way.duplicate()
				w.append(p[4])
				w.append(p[1])
				posts.append([p[0], p[1], p[2], p[3], w])
	var e := _entry(hp, mn, base)
	return {"posts": posts, "entry": e[0], "out": e[1], "rooms": names}


## The front door's inside (its cell's middle) and the step outside it (town-local).
static func _entry(hp: Dictionary, mn: Vector2, base: float) -> Array:
	var c := _door_cell(hp)
	var mid := Vector3(mn.x + (c.x + 0.5) * C, base, mn.y + (c.y + 0.5) * C)
	var out: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][int(hp["door"])]
	return [mid, mid + out * (C * 0.5 + 1.0)]


static func _door_cell(hp: Dictionary) -> Vector2i:
	var dc: int = hp["dcell"]
	match int(hp["door"]):
		0: return Vector2i(0, dc)
		1: return Vector2i(int(hp["nx"]) - 1, dc)
		2: return Vector2i(dc, 0)
	return Vector2i(dc, int(hp["nz"]) - 1)


static func _mid(mn: Vector2, c: Vector2i, y: float) -> Vector3:
	return Vector3(mn.x + (c.x + 0.5) * C, y, mn.y + (c.y + 0.5) * C)


## The way from the front door's inside to room `ri` of floor `f`: along the hall (up the stairs for one upstairs), to
## the room's doorway - through the room it opens onto first, if not the hall (points, town-local).
static func _route(hp: Dictionary, f: int, ri: int, mn: Vector2, base: float) -> Array:
	var fl: Dictionary = hp["floors"][f]
	var rm: Dictionary = fl["rooms"][ri]
	var d: Array = rm["door"]
	var y := base + f * BuildKit.WALL_H
	var cin: Vector2i = d[0]
	var cout: Vector2i = d[1]
	var dp := (_mid(mn, cin, y) + _mid(mn, cout, y)) * 0.5   # (the doorway's middle)
	var o := (fl["cell"] as PackedInt32Array)[cout.x * int(hp["nz"]) + cout.y]
	var way: Array = []
	if o >= 0:
		way = _route(hp, f, o, mn, base)   # (through the room it opens onto)
	else:
		way = _hall_way(hp, f, cout, mn, base)
	way.append(dp)
	way.append(dp + (_mid(mn, cin, y) - dp).normalized() * 0.8)   # (a step in through it)
	return way


## Along the hall from the front door's inside to hall cell `to` of floor `f` - upstairs by the spiral staircase: across
## to its foot (from cell 1,0), round it a turn up (its treads' middles), off at its head back into cell 1,0 (points).
static func _hall_way(hp: Dictionary, f: int, to: Vector2i, mn: Vector2, base: float) -> Array:
	var nz: int = hp["nz"]
	var nx: int = hp["nx"]
	var start := _door_cell(hp)
	var out: Array = []
	if f == 0:
		for c: Vector2i in _cells_way(hp, 0, start, to):
			out.append(_mid(mn, c, base))
		return out
	for c: Vector2i in _cells_way(hp, 0, start, Vector2i(1, 0)):
		out.append(_mid(mn, c, base))
	var c0 := Vector3(mn.x + C * 0.5, base, mn.y + C * 0.5)   # (its column)
	var top := base + BuildKit.WALL_H
	for k in range(-1, SPIRAL):   # (its treads' middles, a turn: from just before its first to its last - then straight off its head onto the landing, never over the open well)
		var a := TAU * (k + 0.5) / SPIRAL
		var h := clampf((k + 1) * BuildKit.WALL_H / SPIRAL, 0.0, BuildKit.WALL_H)
		out.append(c0 + Vector3(cos(a) * 1.0, h, sin(a) * 1.0))
	for c: Vector2i in _cells_way(hp, f, Vector2i(1, 0), to):
		out.append(_mid(mn, c, top))
	return out


## The hall's cells from `a` to `b` on floor `f` (breadth first; a and b included).
static func _cells_way(hp: Dictionary, f: int, a: Vector2i, b: Vector2i) -> Array:
	var nx: int = hp["nx"]
	var nz: int = hp["nz"]
	var cell: PackedInt32Array = hp["floors"][f]["cell"]
	var from := {a: a}
	var q: Array = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == b:
			var out: Array = []
			while c != a:
				out.push_front(c)
				c = from[c]
			out.push_front(a)
			return out
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= nx or n.y >= nz or from.has(n) or cell[n.x * nz + n.y] != HALL:
				continue
			from[n] = c
			q.append(n)
	return [a, b]


## Room `ri`'s frame: its back wall (across from its own doorway) the origin's line, `inn` toward the doorway, `side`
## along the back wall; its width and depth inside its walls; the doorways in its walls (kept clear); y its floor.
static func _frame(hp: Dictionary, f: int, ri: int, mn: Vector2, y: float) -> Dictionary:
	var fl: Dictionary = hp["floors"][f]
	var rm: Dictionary = fl["rooms"][ri]
	var r: Rect2i = rm["r"]
	var d: Array = rm["door"]
	var x0 := mn.x + r.position.x * C + T
	var x1 := mn.x + r.end.x * C - T
	var z0 := mn.y + r.position.y * C + T
	var z1 := mn.y + r.end.y * C - T
	var dir: Vector2i = (d[1] as Vector2i) - (d[0] as Vector2i)
	var inn := Vector3(dir.x, 0, dir.y)
	var side := Vector3(-inn.z, 0, inn.x)
	var mid := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	var depth := absf(inn.x) * (x1 - x0) + absf(inn.z) * (z1 - z0)
	var width := absf(side.x) * (x1 - x0) + absf(side.z) * (z1 - z0)
	var back := mid - inn * depth * 0.5
	var keep: Array = []   # (every doorway in its walls: its own and any room's opening onto it)
	for k in (fl["rooms"] as Array).size():
		var dd: Array = fl["rooms"][k]["door"]
		if dd.is_empty():
			continue
		if r.has_point(dd[0]) or r.has_point(dd[1]):
			keep.append((_mid(mn, dd[0], y) + _mid(mn, dd[1], y)) * 0.5)
	return {"back": back, "inn": inn, "side": side, "w": width, "d": depth, "y": y, "keep": keep, "mid": mid}


## A box in a room's frame: `u` along its back wall (from its middle), `v` out from the back wall, `h` up from its floor
## (each [from, to]) - in its place if clear of the doorways (false: left out).
static func _box(b, fr: Dictionary, u: Array, v: Array, h: Array, slot: int, solid := false, force := false) -> bool:
	var p0: Vector3 = fr["back"] + (fr["side"] as Vector3) * float(u[0]) + (fr["inn"] as Vector3) * float(v[0])
	var p1: Vector3 = fr["back"] + (fr["side"] as Vector3) * float(u[1]) + (fr["inn"] as Vector3) * float(v[1])
	var a := Vector3(minf(p0.x, p1.x), float(fr["y"]) + float(h[0]), minf(p0.z, p1.z))
	var c := Vector3(maxf(p0.x, p1.x), float(fr["y"]) + float(h[1]), maxf(p0.z, p1.z))
	if not force:
		for k: Vector3 in fr["keep"]:
			var q := Vector2(clampf(k.x, a.x, c.x), clampf(k.z, a.z, c.z))
			if q.distance_to(Vector2(k.x, k.z)) < CLEAR:
				return false
	b.box(a, c, slot, false)
	if solid:
		b.solids.append(AABB(a, c - a))
	return true


## A point in a room's frame (u along, v out, h up).
static func _at(fr: Dictionary, u: float, v: float, h: float) -> Vector3:
	return fr["back"] + (fr["side"] as Vector3) * u + (fr["inn"] as Vector3) * v + Vector3(0, h, 0)


## Does a piece [u0, u1] x [v0, v1] stay clear of the doorways?
static func _clear(fr: Dictionary, u: Array, v: Array) -> bool:
	var p0: Vector3 = _at(fr, float(u[0]), float(v[0]), 0.0)
	var p1: Vector3 = _at(fr, float(u[1]), float(v[1]), 0.0)
	for k: Vector3 in fr["keep"]:
		var q := Vector2(clampf(k.x, minf(p0.x, p1.x), maxf(p0.x, p1.x)), clampf(k.z, minf(p0.z, p1.z), maxf(p0.z, p1.z)))
		if q.distance_to(Vector2(k.x, k.z)) < CLEAR:
			return false
	return true


## A bed against the back wall at `u` (its head there): its frame, mattress, blanket, pillows, headboard; `w` wide.
## Its sleepers' posts: lying along it, head to the wall.
static func _bed(b, fr: Dictionary, u: float, w: float) -> Array:
	var h := w * 0.5
	if not _clear(fr, [u - h - 0.05, u + h + 0.05], [0.0, 2.15]):
		return []
	_box(b, fr, [u - h, u + h], [0.0, 2.1], [0.0, 0.4], CosmosTown.WOOD, false, true)
	_box(b, fr, [u - h + 0.04, u + h - 0.04], [0.06, 2.06], [0.4, 0.56], CosmosTown.PALE, false, true)
	_box(b, fr, [u - h + 0.02, u + h - 0.02], [0.75, 2.08], [0.56, 0.6], CosmosTown.RED, false, true)   # (the blanket)
	var n := 2 if w > 1.2 else 1
	for k in n:
		var pu := u + (0.0 if n == 1 else (-0.38 if k == 0 else 0.38))
		_box(b, fr, [pu - 0.3, pu + 0.3], [0.12, 0.5], [0.56, 0.68], CosmosTown.PALE, false, true)   # (a pillow)
	_box(b, fr, [u - h - 0.04, u + h + 0.04], [0.0, 0.08], [0.0, 1.05], CosmosTown.WOOD, false, true)   # (the headboard)
	_box(b, fr, [u - h - 0.05, u + h + 0.05], [0.0, 0.1], [1.0, 1.08], CosmosTown.TRIM, false, true)
	b.solids.append(_aabb(fr, [u - h, u + h], [0.0, 2.1], [0.0, 0.56]))
	var out: Array = []
	for k in n:
		var pu := u + (0.0 if n == 1 else (-0.38 if k == 0 else 0.38))
		var stand := _at(fr, pu + (h + 0.55 if pu >= u else -h - 0.55), 1.1, 0.0)
		out.append(["bed", _at(fr, pu, 0.93, 0.56), fr["inn"], "sleep", stand])
	return out


static func _aabb(fr: Dictionary, u: Array, v: Array, h: Array) -> AABB:
	var p0: Vector3 = _at(fr, float(u[0]), float(v[0]), float(h[0]))
	var p1: Vector3 = _at(fr, float(u[1]), float(v[1]), float(h[1]))
	var a := Vector3(minf(p0.x, p1.x), p0.y, minf(p0.z, p1.z))
	return AABB(a, Vector3(maxf(p0.x, p1.x), p1.y, maxf(p0.z, p1.z)) - a)


## A seat (a bench or a chair's, 0.47 high - as the squares' benches: the sit clip's) at `u`, `v` (its middle), sat
## on facing `face` (a unit along the frame: inn or side, either way): the post on it.
static func _seat_post(fr: Dictionary, u: float, v: float, face: Vector3, kind: String) -> Array:
	var at := _at(fr, u, v, 0.06) + face * 0.12
	return [kind, at, face, "sit", _at(fr, u, v, 0.0) + face * 0.75]


static func _bedroom(b, fr: Dictionary, parents: bool) -> Array:
	var W: float = fr["w"]
	var out: Array = []
	if W >= 5.5:   # (a wide room: two beds)
		out.append_array(_bed(b, fr, -W * 0.25, 1.0))
		out.append_array(_bed(b, fr, W * 0.25, 1.0))
	else:
		out.append_array(_bed(b, fr, 0.0, 1.6 if parents else 1.0))
	var bw := 0.8 if (W < 5.5 and parents) else (0.5 if W < 5.5 else W * 0.25 + 0.5)
	for sd: float in [-1.0, 1.0]:   # (night stands by its head, a lamp on one)
		var u0 := sd * (bw + 0.12)
		if _box(b, fr, [minf(u0, u0 + sd * 0.45), maxf(u0, u0 + sd * 0.45)], [0.05, 0.5], [0.0, 0.55], CosmosTown.WOOD, true) and sd > 0.0:
			var c := _at(fr, u0 + sd * 0.22, 0.27, 0.55)
			b.box(c - Vector3(0.07, 0, 0.07), c + Vector3(0.07, 0.28, 0.07), CosmosTown.JAR, false)
	# A chest at the foot of the bed, a wardrobe against a side wall.
	if W < 5.5:
		_box(b, fr, [-0.55, 0.55], [2.2, 2.7], [0.0, 0.5], CosmosTown.WOOD, true)
		_box(b, fr, [-0.57, 0.57], [2.18, 2.72], [0.42, 0.47], CosmosTown.TRIM)
	for sd: float in [1.0, -1.0]:
		if _box(b, fr, [sd * (W * 0.5 - 0.62), sd * W * 0.5], [2.3, 3.4], [0.0, 2.05], CosmosTown.WOOD, true):
			_box(b, fr, [sd * (W * 0.5 - 0.64), sd * (W * 0.5 - 0.6)], [2.85, 2.87], [0.2, 1.9], CosmosTown.DARK, false, true)   # (its doors' seam)
			break
	_box(b, fr, [-1.1, 1.1], [2.15, 3.1], [0.0, 0.015], CosmosTown.RED)   # (a rug)
	return out


static func _kitchen(b, fr: Dictionary) -> Array:
	var W: float = fr["w"]
	var out: Array = []
	# The hearth against the back wall: its oven, the fire, the hood and flue over it, a pot.
	if _box(b, fr, [-0.8, 0.8], [0.0, 0.75], [0.0, 0.85], CosmosTown.STONE, true):
		_box(b, fr, [-0.38, 0.38], [0.74, 0.77], [0.15, 0.55], CosmosTown.BLACK, false, true)
		_box(b, fr, [-0.3, 0.3], [0.7, 0.75], [0.18, 0.4], 12, false, true)   # (the fire - the kit's flame)
		_box(b, fr, [-0.6, 0.6], [0.0, 0.55], [1.6, 2.0], CosmosTown.STONE, false, true)   # (the hood)
		_box(b, fr, [-0.3, 0.3], [0.0, 0.35], [2.0, 2.95], CosmosTown.STONE, false, true)   # (its flue)
		var c := _at(fr, 0.25, 0.35, 0.85)
		b.box(c - Vector3(0.16, 0, 0.16), c + Vector3(0.16, 0.24, 0.16), CosmosTown.TRIM, false)   # (a bronze pot)
		out.append(["cook", _at(fr, 0.0, 1.2, 0.0), -(fr["inn"] as Vector3), "idle", _at(fr, 0.0, 1.5, 0.0)])
	# A worktop along one side wall: stone, a wooden top, jars and bowls on it.
	for sd: float in [1.0, -1.0]:
		var u := [sd * (W * 0.5 - 0.62), sd * W * 0.5]
		u.sort()
		if _box(b, fr, u, [0.1, 2.5], [0.0, 0.88], CosmosTown.STONE, true):
			_box(b, fr, [float(u[0]) - 0.02, float(u[1]) + 0.02], [0.08, 2.52], [0.88, 0.93], CosmosTown.WOOD)
			for k in 3:
				var c := _at(fr, sd * (W * 0.5 - 0.3), 0.5 + k * 0.75, 0.93)
				b.box(c - Vector3(0.1, 0, 0.1), c + Vector3(0.1, 0.18 + 0.08 * (k % 2), 0.1), [CosmosTown.JAR, CosmosTown.RED, CosmosTown.PALE][k], false)
			# The table against the other wall, its bench before it: where they eat.
			var tu := [-sd * (W * 0.5 - 0.9), -sd * W * 0.5]
			tu.sort()
			if _box(b, fr, tu, [1.1, 2.6], [0.72, 0.78], CosmosTown.WOOD, true):
				for e: float in [1.2, 2.5]:
					_box(b, fr, [float(tu[0]) + 0.1, float(tu[1]) - 0.1], [e - 0.05, e + 0.05], [0.0, 0.72], CosmosTown.WOOD, false, true)
				var bu := -sd * (W * 0.5 - 1.3)
				_box(b, fr, [bu - 0.2, bu + 0.2], [1.1, 2.6], [0.38, 0.47], CosmosTown.WOOD, false, true)
				_box(b, fr, [bu - 0.15, bu + 0.15], [1.2, 1.3], [0.0, 0.38], CosmosTown.WOOD, false, true)
				_box(b, fr, [bu - 0.15, bu + 0.15], [2.4, 2.5], [0.0, 0.38], CosmosTown.WOOD, false, true)
				var face: Vector3 = (fr["side"] as Vector3) * -sd   # (toward the table)
				out.append(_seat_post(fr, bu, 1.5, face, "eat"))
				out.append(_seat_post(fr, bu, 2.2, face, "eat"))
				for k in 2:
					var c := _at(fr, -sd * (W * 0.5 - 0.45), 1.5 + k * 0.7, 0.78)
					b.box(c - Vector3(0.12, 0, 0.12), c + Vector3(0.12, 0.05, 0.12), CosmosTown.PALE, false)   # (a plate each)
			break
	return out


static func _living(b, fr: Dictionary) -> Array:
	var W: float = fr["w"]
	var D: float = fr["d"]
	var out: Array = []
	# The couch against the back wall: its base, its cushions, its back - three sit on it.
	if _box(b, fr, [-1.15, 1.15], [0.0, 0.7], [0.0, 0.39], CosmosTown.WOOD, true):
		_box(b, fr, [-1.12, 1.12], [0.15, 0.68], [0.39, 0.47], CosmosTown.PALE, false, true)
		_box(b, fr, [-1.12, 1.12], [0.0, 0.2], [0.39, 0.95], CosmosTown.RED, false, true)
		for sd: float in [-1.0, 1.0]:
			_box(b, fr, [sd * 1.15 - 0.1, sd * 1.15 + 0.1], [0.0, 0.7], [0.39, 0.62], CosmosTown.WOOD, false, true)
		for u: float in [-0.65, 0.0, 0.65]:
			out.append(_seat_post(fr, u, 0.42, fr["inn"], "rest"))
		# Before it a low table, a bowl of fruit on it; a rug under them.
		_box(b, fr, [-0.6, 0.6], [1.15, 1.75], [0.32, 0.4], CosmosTown.WOOD, true)
		_box(b, fr, [-0.5, 0.5], [1.25, 1.65], [0.0, 0.32], CosmosTown.DARK)
		var c := _at(fr, 0.0, 1.45, 0.4)
		b.box(c - Vector3(0.16, 0, 0.16), c + Vector3(0.16, 0.08, 0.16), CosmosTown.JAR, false)
		_box(b, fr, [-1.5, 1.5], [0.75, minf(2.6, D - 0.6)], [0.0, 0.015], CosmosTown.RED)
	# A bench along a side wall; a cabinet along the other, jars on it.
	var benched := false
	for sd: float in [1.0, -1.0]:
		var u := [sd * (W * 0.5 - 0.45), sd * W * 0.5]
		u.sort()
		if not benched and _box(b, fr, u, [1.0, 2.4], [0.0, 0.47], CosmosTown.STONE, true):
			benched = true
			out.append(_seat_post(fr, sd * (W * 0.5 - 0.22), 1.7, (fr["side"] as Vector3) * -sd, "rest"))
		elif _box(b, fr, u, [0.9, 2.3], [0.0, 1.3], CosmosTown.WOOD, true):
			for k in 3:
				var c := _at(fr, sd * (W * 0.5 - 0.22), 1.1 + k * 0.5, 1.3)
				b.box(c - Vector3(0.09, 0, 0.09), c + Vector3(0.09, 0.3, 0.09), CosmosTown.JAR, false)
			break
	for sd: float in [-1.0, 1.0]:   # (big jars in the back corners)
		var at := _at(fr, sd * (W * 0.5 - 0.4), 0.4, 0.0)
		if _clear(fr, [sd * (W * 0.5 - 0.7), sd * (W * 0.5 - 0.1)], [0.1, 0.7]) and absf(sd * (W * 0.5 - 0.4)) > 1.45:
			b._jar(at)
	return out


static func _bath(b, fr: Dictionary) -> Array:
	var W: float = fr["w"]
	var out: Array = []
	# The bath along the back wall: clay, painted inside, water in it.
	if _box(b, fr, [-0.9, 0.9], [0.0, 0.85], [0.0, 0.6], CosmosTown.PALE, true):
		_box(b, fr, [-0.82, 0.82], [0.08, 0.77], [0.6, 0.62], CosmosTown.TRIM, false, true)
		_box(b, fr, [-0.78, 0.78], [0.12, 0.73], [0.45, 0.5], CosmosTown.WATER, false, true)
	# The basin on its stand against one side wall, a bronze mirror over it; the latrine against the other.
	for sd: float in [1.0, -1.0]:
		var u := [sd * (W * 0.5 - 0.5), sd * W * 0.5]
		u.sort()
		if _box(b, fr, u, [1.2, 1.7], [0.0, 0.8], CosmosTown.STONE, true):
			_box(b, fr, [float(u[0]) - 0.05, float(u[1])], [1.15, 1.75], [0.8, 0.9], CosmosTown.PALE)
			_box(b, fr, [float(u[0]) + 0.1, float(u[1]) - 0.08], [1.25, 1.65], [0.86, 0.91], CosmosTown.WATER)
			var mu := [sd * (W * 0.5 - 0.04), sd * W * 0.5]
			mu.sort()
			_box(b, fr, mu, [1.2, 1.7], [1.2, 1.85], CosmosTown.TRIM, false, true)
			out.append(["wash", _at(fr, sd * (W * 0.5 - 0.95), 1.45, 0.0), (fr["side"] as Vector3) * sd, "idle", _at(fr, sd * (W * 0.5 - 1.3), 1.45, 0.0)])
			var lu := [-sd * (W * 0.5 - 0.6), -sd * W * 0.5]
			lu.sort()
			if _box(b, fr, lu, [1.2, 1.75], [0.0, 0.45], CosmosTown.PALE, true):
				var c := _at(fr, -sd * (W * 0.5 - 0.3), 1.5, 0.45)
				b.box(c - Vector3(0.13, 0, 0.13), c + Vector3(0.13, 0.01, 0.13), CosmosTown.BLACK, false)
			break
	return out


static func _office(b, fr: Dictionary) -> Array:
	var W: float = fr["w"]
	var out: Array = []
	# The desk facing the doorway, the chair behind it (by the back wall): where its keeper works.
	if _box(b, fr, [-1.0, 1.0], [1.05, 1.8], [0.72, 0.8], CosmosTown.WOOD, true):
		for sd: float in [-1.0, 1.0]:
			_box(b, fr, [sd * 0.92 - 0.08, sd * 0.92 + 0.08], [1.1, 1.75], [0.0, 0.72], CosmosTown.STONE, false, true)
		_box(b, fr, [-0.86, 0.86], [1.7, 1.76], [0.12, 0.72], CosmosTown.WOOD, false, true)   # (its front)
		_box(b, fr, [-0.5, -0.1], [1.25, 1.6], [0.8, 0.85], CosmosTown.PALE, false, true)   # (a ledger)
		_box(b, fr, [0.2, 0.6], [1.3, 1.55], [0.8, 0.83], CosmosTown.TRIM, false, true)   # (a tablet)
		var c := _at(fr, 0.75, 1.4, 0.8)
		b.box(c - Vector3(0.06, 0, 0.06), c + Vector3(0.06, 0.2, 0.06), CosmosTown.JAR, false)   # (a lamp)
		_box(b, fr, [-0.23, 0.23], [0.27, 0.73], [0.0, 0.47], CosmosTown.WOOD, false, true)   # (the chair)
		_box(b, fr, [-0.25, 0.25], [0.2, 0.28], [0.47, 1.1], CosmosTown.WOOD, false, true)
		out.append(_seat_post(fr, 0.0, 0.5, fr["inn"], "work"))
	# Shelves of scrolls and tablets against a side wall.
	for sd: float in [1.0, -1.0]:
		var u := [sd * (W * 0.5 - 0.42), sd * W * 0.5]
		u.sort()
		if _box(b, fr, u, [0.3, 1.9], [0.0, 0.06], CosmosTown.WOOD, true):
			for k in 4:
				_box(b, fr, u, [0.3, 1.9], [0.5 + k * 0.48, 0.54 + k * 0.48], CosmosTown.WOOD, false, true)
				for s in 4:
					var c := _at(fr, sd * (W * 0.5 - 0.22), 0.5 + s * 0.38, 0.54 + k * 0.48)
					b.box(c - Vector3(0.07, 0, 0.07), c + Vector3(0.07, 0.12, 0.07), CosmosTown.PALE if (k + s) % 3 else CosmosTown.TRIM, false)
			for e: float in [0.3, 1.86]:
				_box(b, fr, u, [e, e + 0.04], [0.0, 2.0], CosmosTown.WOOD, false, true)
			break
	return out
