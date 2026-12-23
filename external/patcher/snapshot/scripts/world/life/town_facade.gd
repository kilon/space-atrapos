extends RefCounted
## The outsides of a rich town's houses (Minoa's), over the plain blocks CosmosTown.Builder.block puts together: what
## stands out of their walls and on their roofs, as geometry - from the reference sheets (external/images/
## minoan_palace_tile_sheet.png, minoan_extra_tile_sheet.png, minoa_palace_station_*.png): a dressed plinth, corner
## stones, floor beams' ends under each storey's ledge, framed and shuttered windows, flower boxes; a front of its own
## (a columned porch with a balcony, a colonnade along it, or oriels over a hooded door); on the roof corner blocks,
## horns, a blue glass dome, sun panels, storage jars. Added round what's there: rooms, doors, walls and the town's
## layout stay as they are (its own dice: Builder.dress). A few thousand triangles a house; far off the town's levels of
## detail drop them. Loaded by path (live code).

const T := preload("res://scripts/world/life/cosmos_town.gd")
const F := preload("res://scripts/world/looks/town_form.gd")   # (the curved forms: turned corners, hoods, mouldings)
const FACE := 0.15          # m: a wall's outer face from its cells' edge (BuildKit.WALL_T / 2)
const H := 3.2              # a storey (BuildKit.WALL_H)
const PORCH := 1.41         # m from the wall's line: a porch's columns
const OUTS := [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
const INNER := [16, 32, 8, 4]   # (Builder.box's skip: each side's face against the wall)


## A box on side `s` of the block mn..mx: u0..u1 along the wall (m from its low corner), y0..y1, d0..d1 out from the cells' edge.
static func _bx(b, s: int, mn: Vector2, mx: Vector2, u0: float, u1: float, y0: float, y1: float, d0: float, d1: float, slot: int, solid := false, skip := -1) -> void:
	var p := _at(s, mn, mx, u0, y0, d0)
	var q := _at(s, mn, mx, u1, y1, d1)
	b.box(p, q, slot, solid, INNER[s] if skip < 0 else skip)


static func _at(s: int, mn: Vector2, mx: Vector2, u: float, y: float, d: float) -> Vector3:
	match s:
		0: return Vector3(mn.x - d, y, mn.y + u)
		1: return Vector3(mx.x + d, y, mn.y + u)
		2: return Vector3(mn.x + u, y, mn.y - d)
	return Vector3(mn.x + u, y, mx.y + d)


## Is there a fresco on this wall piece (Builder._dress_piece's own throw)?
static func _painted(p: Vector3, up: bool) -> bool:
	return hash([roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0), 5]) % 1000 < (130 if up else 260)


## The front a house gets, by where it stands: 0 a columned porch with a balcony, 1 a colonnade along it, 2 oriels.
static func front_of(mn: Vector2, L: float) -> int:
	var k := hash([roundi(mn.x * 10.0), roundi(mn.y * 10.0), 31]) % 100
	return 1 if (k < 34 and L >= 11.9) else (0 if k < 68 else 2)


## A house block's walls dressed: `pieces` its outer wall pieces [type, foot's middle, out].
## `house` false: a palace's wing, a shrine (no front of a house's; its windows glazed, never shuttered); `ways`: its
## doorways [side, cell] when it has more than the one.
static func walls(b, mn: Vector2, mx: Vector2, y0: float, storeys: int, door: int, dcell: int, pieces: Array, house := true, ways: Array = []) -> void:
	var base := y0 + T.FLOOR
	var top := base + storeys * H
	b.dress(Vector3(mn.x + 0.3, top, mn.y + 0.7))
	var rng: RandomNumberGenerator = b.rng
	var ground := y0 < 0.1
	var shut: int = [T.RED, T.WOOD, T.WOOD, T.BLACK][rng.randi() % 4]
	var shuttered := rng.randf() < 0.6 and house
	if ways.is_empty() and door >= 0:
		ways = [[door, dcell]]
	var frame: int = T.PALE if rng.randf() < 0.65 else T.STONE
	var W := [mx.y - mn.y, mx.y - mn.y, mx.x - mn.x, mx.x - mn.x]
	b.dsub("trim", Vector3((mn.x + mx.x) * 0.5, base, (mn.y + mx.y) * 0.5))
	for s in 4:
		var L: float = W[s]
		var e := 0.0 if s < 2 else 1.0   # (the corners: the z sides' runs go round them)
		if ground:   # (the plinth: dressed blocks, a pale moulding on them - open at the door)
			var runs := [[-FACE - 0.14 * e, L + FACE + 0.14 * e]]
			for w: Array in ways:   # (in order along the side)
				if int(w[0]) == s:
					var du := (int(w[1]) + 0.5) * 4.0
					var last: Array = runs.pop_back()
					runs.append([last[0], du - 1.02])
					runs.append([du + 1.02, last[1]])
			for r: Array in runs:
				_bx(b, s, mn, mx, r[0], r[1], y0, y0 + 0.62, FACE, FACE + 0.14, T.STONE, false, INNER[s] | 2)
				_bx(b, s, mn, mx, r[0], r[1], y0 + 0.62, y0 + 0.72, FACE, FACE + 0.19, T.PALE)
		for st in range(1, storeys + 1):   # (a ledge over each storey, the floor beams' ends under it)
			var y := base + st * H
			var o := 0.3 if st < storeys else 0.42
			F.sweep(b, _at(s, mn, mx, 0.0, y - 0.15, FACE), _at(s, mn, mx, L, y - 0.15, FACE), OUTS[s], F.roll(0.15, o), T.PALE)   # (rolled: the corners' towers take its ends)
			var n := maxi(2, roundi((L - 0.6) / 1.3))
			for i in n:
				var u := 0.3 + (L - 0.6) * (i + 0.5) / n
				_bx(b, s, mn, mx, u - 0.09, u + 0.09, y - 0.31, y - 0.13, FACE, FACE + o - 0.07, T.WOOD, false, INNER[s] | 1)
	var ck := 1.0 if ground else 0.66
	for c: Array in F._corners(mn, mx):   # (the corners: round towers of dressed courses, pale and grey by turns, swelling to the foot)
		var n := storeys * 3 + (1 if ground else 0)
		var y1 := top - 0.2
		for k in n:
			var ra := lerpf(0.78, 0.6, sqrt(float(k) / n)) * ck
			var rb := lerpf(0.78, 0.6, sqrt((k + 1.0) / n)) * ck
			var g := 0.0 if k % 2 == 0 else 0.05
			F.turn(b, (c[0] as Vector3) + Vector3(0, lerpf(y0, y1, float(k) / n), 0), [Vector2(ra - g, 0.0), Vector2(rb - g, (y1 - y0) / n)], float(c[1]) - PI * 0.5, float(c[1]) + PI, 8, T.PALE if k % 2 == 0 else T.STONE)
	var style := front_of(mn, W[door]) if door >= 0 and house else -1
	var made := 0
	for q: Array in pieces:
		var s := OUTS.find(q[2])
		var p: Vector3 = q[1]
		var u := (p.z - mn.y) if s < 2 else (p.x - mn.x)
		var up := p.y > base + 0.5
		if str(q[0]) == "window":
			if made == 0:
				b.dsub("window_frames", p + Vector3(0, 1.5, 0), q[2])
			made += 1
			_window(b, s, mn, mx, u, p.y, frame, shut if shuttered and (up or not ground) else -1, up and house and rng.randf() < 0.45)
	if style >= 0 and ground:
		_front(b, mn, mx, y0, base, storeys, door, dcell, style, frame, pieces)
	b.dressed()


## A window's surround: jambs, a lintel under a hood, a sill on two brackets; shutters laid open (`shut`: their slot, -1
## none), a box of flowers on the sill's brackets.
static func _window(b, s: int, mn: Vector2, mx: Vector2, u: float, y: float, frame: int, shut: int, flowers: bool) -> void:
	for d: float in [-1.0, 1.0]:
		_bx(b, s, mn, mx, u + d * 0.7, u + d * 0.9, y + 0.98, y + 2.02, FACE, FACE + 0.1, frame, false, INNER[s] | 3)
		_bx(b, s, mn, mx, u + d * 0.62, u + d * 0.8, y + 0.68, y + 0.86, FACE, FACE + 0.2, frame)
		if shut >= 0:
			_bx(b, s, mn, mx, u + d * 0.93, u + d * 1.5, y + 0.98, y + 2.02, FACE, FACE + 0.06, shut)
			for k in 2:   # (its rails)
				var ry := y + 1.08 + k * 0.76
				_bx(b, s, mn, mx, u + d * 0.98, u + d * 1.45, ry, ry + 0.08, FACE + 0.06, FACE + 0.09, shut, false, INNER[s] | 2 | (12 if s < 2 else 48))   # (its face and top: 3 cm thick, the rest never seen)
	_bx(b, s, mn, mx, u - 1.0, u + 1.0, y + 0.86, y + 0.98, FACE, FACE + 0.26, T.PALE)
	_bx(b, s, mn, mx, u - 1.0, u + 1.0, y + 2.02, y + 2.24, FACE, FACE + 0.15, frame)
	F.hood(b, _at(s, mn, mx, u, y + 2.22, FACE), OUTS[s], 0.92, 0.32, 0.26, 0.12, T.PALE if frame != T.PALE else T.RED, 6)
	if flowers:
		_bx(b, s, mn, mx, u - 0.72, u + 0.72, y + 0.98, y + 1.12, FACE + 0.02, FACE + 0.24, T.JAR)
		for k in 3:
			var c := _at(s, mn, mx, u - 0.48 + k * 0.48, y + 1.08, FACE + 0.14)
			_batter(b, Vector2(c.x, c.z), c.y, c.y + 0.12, 0.13, 0.15, T.LEAF)
			_batter(b, Vector2(c.x, c.z), c.y + 0.12, c.y + 0.26, 0.15, 0.03, T.BLOOM)


static func _rail(b, s: int, mn: Vector2, mx: Vector2, u0: float, u1: float, y: float, d: float) -> void:
	# (a balustrade: posts at its corners, thin balusters under a pale rail - round three sides)
	_bx(b, s, mn, mx, u0, u1, y + 0.84, y + 0.95, d - 0.12, d + 0.04, T.PALE, false, 0)
	_bx(b, s, mn, mx, u0, u1, y, y + 0.1, d - 0.1, d + 0.02, T.PALE, false, 2)
	b.solids.append(_aabb(_at(s, mn, mx, u0, y, d - 0.12), _at(s, mn, mx, u1, y + 0.95, d + 0.04)))
	var n := maxi(2, roundi((u1 - u0) / 0.6))
	for i in range(1, n):
		var u := lerpf(u0, u1, float(i) / n)
		_bx(b, s, mn, mx, u - 0.045, u + 0.045, y + 0.1, y + 0.84, d - 0.085, d + 0.005, T.PALE, false, 3)
	for u: float in [u0 + 0.06, u1 - 0.06]:
		_bx(b, s, mn, mx, u - 0.1, u + 0.1, y, y + 1.06, d - 0.14, d + 0.06, T.STONE, false, 2)
		_bx(b, s, mn, mx, u - 0.06, u + 0.06, y + 0.84, y + 0.93, FACE, d - 0.12, T.PALE, false, 0)
		b.solids.append(_aabb(_at(s, mn, mx, u - 0.06, y, FACE), _at(s, mn, mx, u + 0.06, y + 0.95, d)))
		for k in range(1, 4):
			var dd := lerpf(FACE, d, k / 4.0)
			_bx(b, s, mn, mx, u - 0.04, u + 0.04, y, y + 0.84, dd - 0.04, dd + 0.04, T.PALE, false, 3)


static func _aabb(p: Vector3, q: Vector3) -> AABB:
	return AABB(p.min(q), (q - p).abs())


## A porch's column: the Aegean one (Builder.column), slighter and in fewer faces - a town has a hundred of them.
static func _column(b, at: Vector3, h: float, r: float) -> void:
	var r1 := r * 1.35
	var cy := h - 0.42
	b.lathe(at, [Vector2(r * 1.45, 0.0), Vector2(r * 1.45, 0.14), Vector2(r, 0.2)], 12, [T.BLACK, T.GILT], false)
	b.lathe(at, [Vector2(r, 0.2), Vector2(r1, cy)], 12, T.RED, false)
	b.lathe(at, [Vector2(r1, cy), Vector2(r1 * 1.4, cy + 0.12), Vector2(r1 * 1.1, cy + 0.26)], 12, T.GILT, false)
	b.box(at + Vector3(-r1 * 1.55, cy + 0.26, -r1 * 1.55), at + Vector3(r1 * 1.55, h, r1 * 1.55), T.BLACK, false, 1)
	b.solids.append(AABB(at - Vector3(r1, 0, r1), Vector3(r1 * 2.0, h, r1 * 2.0)))


## The house's front: its porch, colonnade or hooded door with oriels.
static func _front(b, mn: Vector2, mx: Vector2, y0: float, base: float, storeys: int, s: int, dcell: int, style: int, frame: int, pieces: Array) -> void:
	var L := (mx.y - mn.y) if s < 2 else (mx.x - mn.x)
	var du := (dcell + 0.5) * 4.0
	var out: Vector3 = OUTS[s]
	var y1 := base + H
	var over := {}   # (what's in each cell of the storey over it)
	for q: Array in pieces:
		var p: Vector3 = q[1]
		if q[2] == out and absf(p.y - y1) < 0.1:
			over[int(((p.z - mn.y) if s < 2 else (p.x - mn.x)) / 4.0)] = "fresco" if q[0] == "wall" and _painted(p, true) else q[0]
	# (the doorway's own surround)
	for d: float in [-1.0, 1.0]:
		_bx(b, s, mn, mx, du + d * 0.79, du + d * 1.02, y0, base + 2.5, FACE, FACE + 0.12, frame, false, INNER[s] | 3)
	_bx(b, s, mn, mx, du - 1.1, du + 1.1, base + 2.5, base + 2.74, FACE, FACE + 0.17, frame)
	F.hood(b, _at(s, mn, mx, du, base + 2.72, FACE), out, 1.06, 0.42, 0.34, 0.14, T.GILT, 8)
	if style != 0:   # (its front's parapet rising in a curve over the street)
		var top := base + storeys * H + 0.45
		F.crest(b, _at(s, mn, mx, L * 0.5, top, FACE + 0.12), out, minf(L * 0.46, 6.4), 1.2, T.RED if style == 1 else T.WALL, T.PALE, style == 2)
	if style == 2:
		b.dsub("oriels", _at(s, mn, mx, du, y1 + 1.0, FACE), out)
		if storeys < 2:
			b.horns(_at(s, mn, mx, du, y1 + 0.5, 0.0), s >= 2)
			return
		var put := 0
		for c in int(L / 4.0 + 0.1):
			if str(over.get(c, "")) == "wall" and put < 2 and absi(c - dcell) % 2 == 0:
				_oriel(b, s, mn, mx, (c + 0.5) * 4.0, y1)
				put += 1
		return
	var u0 := du - 1.95
	var u1 := du + 1.95
	var cols := [du - 1.62, du + 1.62]
	if style == 1:
		u0 = 0.0
		u1 = L
		cols = []
		var n := roundi(L / 4.0)
		for k in n + 1:
			cols.append(lerpf(0.34, L - 0.34, float(k) / n))
	b.dsub("porch", _at(s, mn, mx, du, y0, PORCH), out)
	for u: float in cols:
		_column(b, _at(s, mn, mx, u, y0, PORCH), y1 - 0.52 - y0, 0.2)
	_bx(b, s, mn, mx, u0, u1, y1 - 0.52, y1 - 0.24, PORCH - 0.2, PORCH + 0.2, T.RED, false, 0)
	for u: float in [u0 + 0.2, u1 - 0.2]:   # (the beams back to the wall)
		_bx(b, s, mn, mx, u - 0.16, u + 0.16, y1 - 0.5, y1 - 0.24, FACE, PORCH - 0.2, T.RED, false, INNER[s])
	var nb := roundi((u1 - u0) / 0.55)
	for i in nb:   # (the joists' ends)
		var u := lerpf(u0 + 0.12, u1 - 0.12, (i + 0.5) / nb)
		_bx(b, s, mn, mx, u - 0.08, u + 0.08, y1 - 0.24, y1 - 0.1, PORCH + 0.05, PORCH + 0.32, T.WOOD, false, INNER[s] | 1)
	_bx(b, s, mn, mx, u0 - 0.1, u1 + 0.1, y1 - 0.1, y1 + 0.03, FACE, PORCH + 0.4, T.PALE, true, INNER[s])
	if storeys < 2:   # (a porch only: horns on it)
		b.horns(_at(s, mn, mx, du, y1 + 0.03, PORCH), s >= 2)
		return
	_rail(b, s, mn, mx, u0, u1, y1 + 0.03, PORCH + 0.28)
	for c in int(L / 4.0 + 0.1):   # (the glass doors onto it, where the wall's plain)
		var cu := (c + 0.5) * 4.0
		if cu < u0 or cu > u1 or str(over.get(c, "")) != "wall":
			continue
		if c != dcell and (c - dcell) % 2 != 0:
			continue
		_glass_door(b, s, mn, mx, cu, y1, frame)
	for u: float in [u0 + 0.55, u1 - 0.55]:
		b.planter(_at(s, mn, mx, u, y1 + 0.03, PORCH - 0.2), 1, 0.7)


static func _glass_door(b, s: int, mn: Vector2, mx: Vector2, u: float, y: float, frame: int) -> void:
	_bx(b, s, mn, mx, u - 0.72, u + 0.72, y + 0.05, y + 2.2, FACE, FACE + 0.02, T.GLASS)
	for k: float in [-0.72, 0.0, 0.72]:
		_bx(b, s, mn, mx, u + k - 0.045, u + k + 0.045, y + 0.03, y + 2.2, FACE, FACE + 0.06, T.GILT)
	for k: float in [0.72, 1.46, 2.15]:
		_bx(b, s, mn, mx, u - 0.72, u + 0.72, y + k, y + k + 0.06, FACE, FACE + 0.05, T.GILT)
	for d: float in [-1.0, 1.0]:
		_bx(b, s, mn, mx, u + d * 0.76, u + d * 0.96, y + 0.03, y + 2.24, FACE, FACE + 0.12, frame, false, INNER[s] | 3)
	_bx(b, s, mn, mx, u - 1.06, u + 1.06, y + 2.24, y + 2.46, FACE, FACE + 0.17, frame)
	F.hood(b, _at(s, mn, mx, u, y + 2.44, FACE), OUTS[s], 0.98, 0.3, 0.28, 0.12, T.PALE, 6)


## An oriel: a glazed bay hung out of the upper storey on brackets, its own little roof on it.
static func _oriel(b, s: int, mn: Vector2, mx: Vector2, u: float, y: float) -> void:
	# (a round bay: a bowl out of the wall, a red band, glass between slim posts, a red cornice, a little gilt-tipped dome)
	var d := 0.95
	var out: Vector3 = OUTS[s]
	var a := atan2(out.z, out.x)
	var at := _at(s, mn, mx, u, y, FACE - 0.05)
	var R := 1.12
	for q: Array in [[[Vector2(0.12, -1.0), Vector2(0.5, -0.62), Vector2(0.98, -0.1), Vector2(R + 0.06, 0.2), Vector2(R + 0.06, 0.2)], T.PALE],
			[[Vector2(R - 0.02, 0.2), Vector2(R - 0.06, 0.86)], T.RED], [[Vector2(R - 0.06, 0.86), Vector2(R + 0.06, 0.9), Vector2(R - 0.08, 0.98)], T.PALE],
			[[Vector2(R - 0.14, 0.95), Vector2(R - 0.14, 2.15)], T.GLASS], [[Vector2(R - 0.12, 2.13), Vector2(R, 2.2), Vector2(R + 0.16, 2.42)], T.RED],
			[[Vector2(R + 0.16, 2.42), Vector2(R * 0.92, 2.62), Vector2(R * 0.6, 2.95), Vector2(R * 0.24, 3.14), Vector2(0.0, 3.2)], T.GLASS]]:
		F.turn(b, at, q[0], a - PI * 0.5, a + PI * 0.5, 8, q[1])
	for k in 5:   # (its posts)
		var v := a + PI * (k / 4.0 - 0.5) * 0.92
		var p := at + Vector3(cos(v), 0, sin(v)) * (R - 0.12)
		b.lathe(p, [Vector2(0.05, 0.95), Vector2(0.05, 2.16)], 5, T.GILT, false)
	b.solids.append(_aabb(_at(s, mn, mx, u - 1.1, y - 0.1, FACE), _at(s, mn, mx, u + 1.1, y + 2.48, d + 0.05)))


## A house's roof: blocks on its corners, horns at its front's; in the corner its upper storey and pergola leave free a
## blue glass dome, sun panels or jars under a shelter.
static func roof(b, mn: Vector2, mx: Vector2, top: float, upper: bool, small := false) -> void:
	b.dress(Vector3(mx.x - 0.2, top, mx.y - 0.4))
	var rng: RandomNumberGenerator = b.rng
	b.dsub("roof_corners", Vector3(mn.x, top + 0.5, mn.y))
	for cx in 2:
		for cz in 2:
			var c := Vector3((mx.x + 0.22) if cx else (mn.x - 0.22), top + 0.5, (mx.y + 0.22) if cz else (mn.y - 0.22))
			var ck := 0.7 if small else 1.0
			var f := Vector3(mx.x if cx else mn.x, top, mx.y if cz else mn.y)   # (the corner towers' heads: a red neck, a pale cushion, a gilt bud)
			b.lathe(f, [Vector2(0.6 * ck, -0.24), Vector2(0.72 * ck, 0.02), Vector2(0.7 * ck, 0.5), Vector2(0.88 * ck, 0.66), Vector2(0.84 * ck, 0.84), Vector2(0.3 * ck, 0.96)], 12, [T.PALE, T.RED, T.PALE, T.PALE, T.PALE], false)
			b.lathe(f, [Vector2(0.3 * ck, 0.92), Vector2(0.17 * ck, 1.02), Vector2(0.27 * ck, 1.22), Vector2(0.0, 1.62)], 8, T.GILT, false)
	if small or mx.x - mn.x < 9.0 or mx.y - mn.y < (10.0 if upper else 8.0):
		b.dressed()
		return
	var c := Vector3(mn.x + 2.1, top, mx.y - 2.0)
	match rng.randi() % 4:
		0, 1:   # (a dome of blue glass in gilt ribs on a pale drum)
			b.dsub("dome", c)
			var r := 1.35
			b.lathe(c, [Vector2(r + 0.2, 0.0), Vector2(r + 0.2, 0.3), Vector2(r + 0.06, 0.34), Vector2(r + 0.06, 0.55), Vector2(r, 0.58)], 12, [T.STONE, T.PALE, T.RED, T.GILT], false)
			var prof := []
			for k in 5:
				var a := PI * 0.5 * k / 4.0
				prof.append(Vector2(r * cos(a), 0.58 + r * 0.8 * sin(a)))
			b.lathe(c, prof, 12, T.GLASS, false)
			for k in 6:
				var pts := []
				for i in 5:
					var a := PI * 0.5 * i / 4.0
					var g := TAU * k / 6.0
					pts.append(c + Vector3(cos(g) * r * cos(a), 0.6 + r * 0.8 * sin(a), sin(g) * r * cos(a)))
				_rib(b, pts, c, 0.05)
			b.lathe(c + Vector3(0, 0.58 + r * 0.8, 0), [Vector2(0.2, 0.0), Vector2(0.14, 0.14), Vector2(0.05, 0.2), Vector2(0.0, 0.62)], 6, T.GILT, false)
			b.solids.append(AABB(c - Vector3(r, 0, r), Vector3(r * 2.0, 1.5, r * 2.0)))
		2:   # (sun panels, tilted, in gilt frames)
			b.dsub("sun_panels", c)
			for k in 2:
				var p := c + Vector3(0, 0, -0.75 + k * 1.5)
				var a := p + Vector3(-1.3, 0.32, 0.55)
				var e := p + Vector3(1.3, 0.32, 0.55)
				var f := p + Vector3(1.3, 0.95, -0.45)
				var g := p + Vector3(-1.3, 0.95, -0.45)
				var nn := Vector3(0, 1.0, 0.63).normalized()
				b.quad(a, e, f, g, nn, Color(T.BLACK / 255.0, 0.5, 0.0))
				b.quad(a, e, f, g, -nn, Color(T.DARK / 255.0, 0.5, 0.0))
				for q: Array in [[a, e], [e, f], [f, g], [g, a]]:
					b.tube(q, [0.045, 0.045], 4, T.GILT)
				for i in range(1, 4):
					b.tube([a.lerp(e, i / 4.0) + nn * 0.01, g.lerp(f, i / 4.0) + nn * 0.01], [0.015, 0.015], 4, T.PALE)
				for sx: float in [-1.1, 1.1]:
					b.box(p + Vector3(sx - 0.05, 0, -0.42), p + Vector3(sx + 0.05, 0.92, -0.32), T.STONE, false, 3)
					b.box(p + Vector3(sx - 0.05, 0, 0.42), p + Vector3(sx + 0.05, 0.36, 0.52), T.STONE, false, 3)
				b.solids.append(AABB(p - Vector3(1.3, 0, 0.5), Vector3(2.6, 0.9, 1.05)))
		3:   # (jars against the parapet, a tree in a trough)
			b.dsub("roof_jars", c)
			for k in 3:
				b._jar(c + Vector3(-1.2 + k * 0.95, 0, 1.0))
			b.planter(c + Vector3(-1.2, 0, -0.4), 0, 0.95)
	b.dressed()


# ------------------------------------------------------------------ the palace, the temple

## A palace range's outside (`lv` storeys, `ways` its doorways [side, cell]): the walls' trim, corner towers narrowing as
## they rise (`towers`: which of its corners - 0 low x low z, 1 low x high z, 2 high x low z, 3 high x high z), a gallery
## of red columns along its top storey, a set-back storey on its roof under horns, masts with lights.
static func range_of(b, mn: Vector2, mx: Vector2, y0: float, lv: int, top: float, ways: Array, pieces: Array, towers: Array) -> void:
	walls(b, mn, mx, y0, lv, -1, 0, pieces, false, ways)
	b.dress(Vector3(mn.x + 1.1, top, mx.y - 0.9))
	if lv >= 3:
		for s in 4:
			_gallery(b, s, mn, mx, y0 + T.FLOOR + (lv - 1) * H, top)
	for k: int in towers:
		_tower(b, Vector2(mx.x if k >= 2 else mn.x, mx.y if k % 2 else mn.y), Vector2(1.0 if k >= 2 else -1.0, 1.0 if k % 2 else -1.0), top)
	if lv >= 3:
		_terrace(b, mn, mx, top)
	b.dressed()


## A gallery along side `s`'s top storey: a shelf on brackets, slim red columns on it at the bays' lines, a beam over them.
static func _gallery(b, s: int, mn: Vector2, mx: Vector2, y: float, top: float) -> void:
	var L := (mx.y - mn.y) if s < 2 else (mx.x - mn.x)
	b.dsub("gallery", _at(s, mn, mx, L * 0.5, y, 0.7), OUTS[s])
	_bx(b, s, mn, mx, 2.7, L - 2.7, y - 0.02, y + 0.14, FACE, 0.98, T.PALE)
	_bx(b, s, mn, mx, 2.7, L - 2.7, top - 0.62, top - 0.14, FACE, 0.92, T.RED)
	var n := int(L / 4.0 + 0.1)
	for i in range(1, n):
		var u := i * 4.0
		_bx(b, s, mn, mx, u - 0.16, u + 0.16, y - 0.42, y - 0.02, FACE, 0.8, T.WOOD)
		var at := _at(s, mn, mx, u, y + 0.14, 0.68)
		var h := top - 0.62 - y - 0.14
		b.box(at + Vector3(-0.23, 0, -0.23), at + Vector3(0.23, 0.14, 0.23), T.GILT, false, 2)
		b.lathe(at, [Vector2(0.16, 0.14), Vector2(0.21, h - 0.3)], 12, T.RED, false)
		b.lathe(at, [Vector2(0.21, h - 0.3), Vector2(0.3, h - 0.1)], 12, T.GILT, false)
		b.box(at + Vector3(-0.32, h - 0.1, -0.32), at + Vector3(0.32, h, 0.32), T.BLACK, false, 1)
		if i < n - 1:   # (a low rail between them)
			_bx(b, s, mn, mx, u + 0.24, u + 3.76, y + 0.62, y + 0.72, 0.62, 0.74, T.PALE, false, 0)


## A corner tower at `c` (its range's corner; `d`: outward): dressed stone narrowing upward in two stages, ledges, a slit of
## blue light, a gilt-rimmed roundel on its faces, a crown stepping out with horns on it.
static func _tower(b, c: Vector2, d: Vector2, top: float) -> void:
	var mid := c - d * 0.85
	b.dsub("tower", Vector3(mid.x, 0, mid.y))
	var y2 := top + 1.7
	var stages := [[0.0, 1.1, 2.1, 2.05], [1.1, y2 * 0.62, 1.95, 1.72], [y2 * 0.62, y2, 1.66, 1.5]]
	for q: Array in stages:   # (round, narrowing upward)
		var m0 := Vector3(mid.x, q[0], mid.y)
		b.lathe(m0, [Vector2(float(q[2]) * 1.06, 0.0), Vector2(lerpf(q[2], q[3], 0.62) * 1.05, (float(q[1]) - float(q[0])) * 0.5), Vector2(float(q[3]) * 1.04, float(q[1]) - float(q[0]))], 16, T.STONE if q[0] == 0.0 else T.WALL, false)
	for q: Array in [[1.1, 2.12, 0.22], [y2 * 0.62, 1.86, 0.24], [y2, 1.75, 0.3], [y2 + 0.3, 1.95, 0.16]]:   # (its ledges rolled)
		b.lathe(Vector3(mid.x, float(q[0]) - 0.02, mid.y), [Vector2(float(q[1]) * 0.94, 0.0), Vector2(float(q[1]) * 1.1, float(q[2]) * 0.55), Vector2(float(q[1]) * 0.96, float(q[2]) + 0.02)], 16, T.PALE if q[2] != 0.3 else T.RED)
	b.solids.append(AABB(Vector3(mid.x - 2.0, 0, mid.y - 2.0), Vector3(4.0, y2 + 0.46, 4.0)))
	for v: Vector3 in [Vector3(d.x, 0, 0), Vector3(0, 0, d.y)]:
		var m := Vector3(mid.x, 0, mid.y)
		var rt := Vector3.UP.cross(v).normalized()
		var f := m + v * 1.88 + Vector3(0, y2 * 0.36, 0)
		b.disc(f - v * 0.1, v, 1.02, 0.14, T.GILT, 14)
		b.hang(T.P_ROUNDEL, f + v * 0.06, 1.3, 1.3, v)
		var g := m + v * 1.6 + Vector3(0, y2 * 0.62 + 0.7, 0)
		var a: Vector3 = g - rt * 0.16 - v * 0.2
		b.box(a, g + rt * 0.16 + v * 0.06 + Vector3(0, y2 * 0.38 - 1.4, 0), T.GLASS, false)
		for q: float in [-0.26, 0.26]:
			b.box(g + rt * (q - 0.08) - v * 0.2 - Vector3(0, 0.1, 0), g + rt * (q + 0.08) + v * 0.12 + Vector3(0, y2 * 0.38 - 1.3, 0), T.GILT, false)
	_great_horns(b, Vector3(mid.x, y2 + 0.46, mid.y), true, 1.25)


## A square block round `m` from `y0` (half `r0` across) to `y1` (`r1`): four leaning faces.
static func _batter(b, m: Vector2, y0: float, y1: float, r0: float, r1: float, slot: int) -> void:
	var v0: int = b.verts.size()
	var col := Color(slot / 255.0, b.rng.randf(), fposmod(y0, 8.0) / 8.0)
	for k in 4:
		var n := Vector2.from_angle(PI * 0.5 * k)
		var t := Vector2(-n.y, n.x)
		var p := [m + (n - t) * r0, m + (n + t) * r0, m + (n + t) * r1, m + (n - t) * r1]
		var nn := Vector3(n.x, (r0 - r1) / maxf(y1 - y0, 0.01), n.y).normalized()
		b.quad(Vector3(p[0].x, y0, p[0].y), Vector3(p[1].x, y0, p[1].y), Vector3(p[2].x, y1, p[2].y), Vector3(p[3].x, y1, p[3].y), nn, col)


## Horns of consecration `k` times the houses' size, gilt, on a stepped base.
static func _great_horns(b, at: Vector3, along_x: bool, k: float) -> void:
	var w := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var t := (Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)) * 0.3 * k
	b.box(at - w * 0.95 * k - t, at + w * 0.95 * k + t + Vector3(0, 0.3 * k, 0), T.PALE, false, 2)
	for s: float in [-1.0, 1.0]:
		var pts := []
		var radii := []
		for i in 6:
			var q := i / 5.0
			pts.append(at + w * (s * k * (0.35 + 0.62 * sin(q * 2.2))) + Vector3(0, k * (0.25 + 1.25 * q * q + 0.25 * q), 0))
			radii.append(lerpf(0.2, 0.03, q * q) * k)
		b.tube(pts, radii, 7, T.GILT)


## A range's set-back storey on its roof: a painted hall with glass doors behind columns, its own ledges, a dome between
## horns; cypresses in troughs and two lit masts beside it.
static func _terrace(b, mn: Vector2, mx: Vector2, top: float) -> void:
	var along_z := (mx.y - mn.y) > (mx.x - mn.x)
	var c := (mn + mx) * 0.5
	var hl := 7.5
	var hw := minf(((mx.x - mn.x) if along_z else (mx.y - mn.y)) * 0.5 - 2.7, 4.0)
	var r := Vector2(hw, hl) if along_z else Vector2(hl, hw)
	var pn := c - r
	var px := c + r
	var hh := H + T.FLOOR
	b.dsub("terrace", Vector3(c.x, top, c.y))
	var v0: int = b.verts.size()
	b.box(Vector3(pn.x - FACE, top, pn.y - FACE), Vector3(px.x + FACE, top + hh, px.y + FACE), T.WALL, true, 3)
	b._repaint(v0, top + T.FLOOR, 1, false)
	b.box(Vector3(pn.x - 0.6, top + hh, pn.y - 0.6), Vector3(px.x + 0.6, top + hh + 0.22, px.y + 0.6), T.PALE, false)
	b.box(Vector3(pn.x - 0.4, top + hh + 0.22, pn.y - 0.4), Vector3(px.x + 0.4, top + hh + 0.55, px.y + 0.4), T.RED, false, 2)
	b.box(Vector3(pn.x - 0.5, top + hh + 0.55, pn.y - 0.5), Vector3(px.x + 0.5, top + hh + 0.68, px.y + 0.5), T.PALE, false)
	F.belt(b, pn - Vector2(0.55, 0.55), px + Vector2(0.55, 0.55), top + hh - 0.06, F.roll(0.32, 0.3), T.PALE)
	for s: int in ([0, 1] if along_z else [2, 3]):
		for i in 3:
			_glass_door(b, s, pn, px, 3.5 + i * 4.0, top + 0.1, T.PALE)
		for i in 4:
			var u := 1.5 + i * 4.0
			_bx(b, s, pn, px, u - 0.2, u + 0.2, top, top + hh, FACE, FACE + 0.2, T.RED)
			_bx(b, s, pn, px, u - 0.28, u + 0.28, top + hh - 0.35, top + hh, FACE, FACE + 0.3, T.GILT)
	var dc := Vector3(c.x, top + hh + 0.68, c.y)
	var R := minf(hw - 0.6, 2.6)
	b.lathe(dc, [Vector2(R + 0.2, 0.0), Vector2(R + 0.2, 0.35), Vector2(R, 0.45)], 14, [T.PALE, T.GILT], false)
	var prof := []
	for k in 5:
		var a := PI * 0.5 * k / 4.0
		prof.append(Vector2(R * cos(a), 0.45 + R * 0.75 * sin(a)))
	b.lathe(dc, prof, 14, T.GLASS, false)
	for k in 7:
		var pts := []
		for i in 5:
			var a := PI * 0.5 * i / 4.0
			pts.append(dc + Vector3(cos(TAU * k / 7.0) * R * cos(a), 0.47 + R * 0.75 * sin(a), sin(TAU * k / 7.0) * R * cos(a)))
		_rib(b, pts, dc, 0.08)
	b.lathe(dc + Vector3(0, 0.45 + R * 0.75, 0), [Vector2(0.3, 0.0), Vector2(0.1, 0.25), Vector2(0.0, 1.3)], 6, T.GILT, false)
	var w := Vector3(0, 0, 1) if along_z else Vector3(1, 0, 0)
	for sd: float in [-1.0, 1.0]:
		_great_horns(b, dc + w * (sd * (hl - 1.4)), not along_z, 1.3)
		var m := Vector3(c.x, top, c.y) + w * (sd * (hl + 1.1))
		b.lathe(m, [Vector2(0.3, 0.0), Vector2(0.3, 0.5), Vector2(0.09, 0.6), Vector2(0.05, 6.4)], 6, [T.STONE, T.GILT, T.PALE], false)
		b.box(m + Vector3(-0.09, 6.4, -0.09), m + Vector3(0.09, 6.9, 0.09), T.GLASS, false)
		var x := Vector3(w.z, 0, w.x)
		for e: float in [-1.0, 1.0]:
			b.planter(m + x * (e * 1.4), 0, 1.15)


## The palace's gate (`z` its outer face, `sd` which way it looks): a painted panel over the lintel, a roundel in the middle
## between gilt mouldings, great horns on it - as over the great station's harbour mouth.
static func gate(b, cx: float, z: float, y: float, sd: float) -> void:
	b.dress(Vector3(cx, y, z))
	b.dsub("gate_panel", Vector3(cx, y, z))
	var n := Vector3(0, 0, sd)
	b.box(Vector3(cx - 4.9, y, z), Vector3(cx + 4.9, y + 0.16, z - sd * 1.0), T.GILT, false)
	b.box(Vector3(cx - 4.7, y + 0.16, z - sd * 0.12), Vector3(cx + 4.7, y + 1.5, z - sd * 0.9), T.RED, false)
	b.box(Vector3(cx - 4.4, y + 0.45, z - sd * 0.06), Vector3(cx + 4.4, y + 1.2, z - sd * 0.5), T.FRESCO, false, 3)   # (its back inside the red's: level, they flickered)
	b.box(Vector3(cx - 5.0, y + 1.5, z + sd * 0.08), Vector3(cx + 5.0, y + 1.7, z - sd * 1.05), T.PALE, false)
	b.box(Vector3(cx - 1.5, y + 1.7, z - sd * 0.02), Vector3(cx + 1.5, y + 2.3, z - sd * 0.95), T.PALE, false)
	var f := Vector3(cx, y + 1.0, z - sd * 0.08)
	b.disc(f, n, 1.2, 0.2, T.GILT, 16)
	b.hang(T.P_ROUNDEL, f + n * 0.22, 1.55, 1.55, n)
	_great_horns(b, Vector3(cx, y + 2.3, z - sd * 0.48), true, 1.2)
	b.dressed()


## The temple's long walls (`bx`: town_temple.gd's box in the temple's own frame, `at`: its point): piers, a ledge at half
## height, a fresco in each bay under it, a tall glazed window over it.
static func temple(b, e: Dictionary, at: Callable, bx: Callable, cw: float, v0: float, v1: float, fy: float, top: float) -> void:
	b.dress(at.call(e, 0.0, v0, fy))
	var n := maxi(2, roundi((v1 - v0) / 4.4))
	var rt: Vector3 = e["rt"]
	for sd: float in [-1.0, 1.0]:
		var u := sd * cw
		for i in n + 1:
			var v := lerpf(v0 + 0.5, v1 - 0.5, float(i) / n)
			var pf: Vector3 = at.call(e, u, v, fy)   # (piers half round: a flared foot, a gilt cushion for a head)
			var po: Vector3 = (at.call(e, u + sd, v, fy) as Vector3) - pf
			var pa := atan2(po.z, po.x)
			var ph := top - 1.1 - fy
			F.turn(b, pf, [Vector2(0.92, 0.0), Vector2(0.6, 0.7), Vector2(0.5, ph * 0.5), Vector2(0.52, ph * 0.75), Vector2(0.56, ph - 0.4)], pa - PI * 0.5, pa + PI * 0.5, 8, T.STONE)
			F.turn(b, pf, [Vector2(0.56, ph - 0.45), Vector2(0.8, ph - 0.2), Vector2(0.6, ph)], pa - PI * 0.5, pa + PI * 0.5, 8, T.GILT)
		bx.call(b, e, u, v0, fy + 4.3, u + sd * 0.36, v1, fy + 4.55, T.PALE, false, 0)
		bx.call(b, e, u, v0, top - 0.5, u + sd * 0.5, v1, top - 0.3, T.PALE, false, 0)
		for i in n:
			var v := lerpf(v0 + 0.5, v1 - 0.5, (i + 0.5) / n)
			var o := rt * signf(((at.call(e, sd, 0.0, 0.0) as Vector3) - (at.call(e, 0.0, 0.0, 0.0) as Vector3)).dot(rt))
			b.hang([T.P_DOLPHINS, T.P_BULL, T.P_LILIES, T.P_SHIELDS][i % 4], (at.call(e, u, v, fy + 2.5) as Vector3) + o * 0.03, 3.0, 1.5, o)
			bx.call(b, e, u, v - 0.75, fy + 5.0, u + sd * 0.05, v + 0.75, top - 1.9, T.GLASS, false, 0)
			for q: float in [-0.75, 0.0, 0.75]:
				bx.call(b, e, u, v + q - 0.06, fy + 5.0, u + sd * 0.12, v + q + 0.06, top - 1.9, T.GILT, false, 0)
			for y: float in [fy + 5.9, fy + 6.8]:
				bx.call(b, e, u, v - 0.75, y, u + sd * 0.1, v + 0.75, y + 0.09, T.GILT, false, 0)
			bx.call(b, e, u, v - 1.05, fy + 4.8, u + sd * 0.3, v + 1.05, fy + 5.0, T.PALE, false, 0)
			bx.call(b, e, u, v - 1.05, top - 1.9, u + sd * 0.25, v + 1.05, top - 1.62, T.PALE, false, 0)
	b.dressed()


## The temple's roof at `y`: plaster inside its edge, a raised lantern down its middle - glazed sides between piers, a pale
## coping, great horns at its ends.
static func temple_roof(b, e: Dictionary, at: Callable, bx: Callable, y: float) -> void:
	bx.call(b, e, -11.3, 1.9, y, 11.3, 32.1, y + 0.04, T.ROOF, false, 2)
	bx.call(b, e, -4.2, 8.0, y, 4.2, 25.0, y + 0.5, T.STONE, true, 2)
	bx.call(b, e, -3.7, 8.5, y + 0.5, 3.7, 24.5, y + 2.1, T.GLASS, true, 3)
	for sd: float in [-1.0, 1.0]:
		for i in 6:
			var v := 8.7 + i * 3.12
			bx.call(b, e, sd * 3.5, v - 0.22, y + 0.5, sd * 3.95, v + 0.22, y + 2.1, T.RED, false, 3)
			bx.call(b, e, sd * 3.5, v - 0.3, y + 1.85, sd * 4.05, v + 0.3, y + 2.1, T.GILT, false, 0)
	bx.call(b, e, -4.4, 7.8, y + 2.1, 4.4, 25.2, y + 2.35, T.PALE, false, 0)
	bx.call(b, e, -4.0, 8.2, y + 2.35, 4.0, 24.8, y + 2.7, T.FRIEZE, false, 2)
	bx.call(b, e, -4.2, 8.0, y + 2.7, 4.2, 25.0, y + 2.85, T.ROOF, false, 0)
	var along_x := absf((e["rt"] as Vector3).x) > 0.5
	var q0: Vector3 = at.call(e, -3.9, 11.0, 0.0)   # (a long vault of blue glass on it between the horns, gilt-edged)
	var q1: Vector3 = at.call(e, 3.9, 22.0, 0.0)
	F.gable(b, Vector2(minf(q0.x, q1.x), minf(q0.z, q1.z)), Vector2(maxf(q0.x, q1.x), maxf(q0.z, q1.z)), y + 2.95, 2.3, "barrel", T.GLASS, T.RED, T.GILT, 0.15, -1, true)
	q0 = at.call(e, -11.7, 1.5, 0.0)   # (the great roof's edge: a round roll)
	q1 = at.call(e, 11.7, 32.5, 0.0)
	F.belt(b, Vector2(minf(q0.x, q1.x), minf(q0.z, q1.z)), Vector2(maxf(q0.x, q1.x), maxf(q0.z, q1.z)), y - 0.3, F.roll(0.42, 0.5), T.PALE)
	for v: float in [9.6, 23.4]:
		_great_horns(b, at.call(e, 0.0, v, y + 2.85), along_x, 1.4)


## A dome's rib: a flat gilt band `w` either side of `pts`, standing a little off the glass (`c`: the dome's middle).
static func _rib(b, pts: Array, c: Vector3, w: float) -> void:
	var d := (pts[0] as Vector3) - c
	var t := Vector3(-d.z, 0, d.x).normalized() * w
	var col := Color(T.GILT / 255.0, b.rng.randf(), 0.0)
	for i in pts.size() - 1:
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[i + 1]
		var n := t.cross(q - p).normalized()
		if n.dot((p + q) * 0.5 - c) < 0.0:
			n = -n
		var o := n * 0.04
		b.quad(p - t + o, p + t + o, q + t + o, q - t + o, n, col)
