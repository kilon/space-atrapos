extends RefCounted
## A station port's warehouse's look (scripts/world/station/warehouse.gd keeps it - one a port, against a wall of its
## hall): an industrial hangar in the hall - ribbed wall panels between steel buttresses, a roof of beams with light
## strips, a front wall with a huge doorway and its two sliding leaves (they run in a track over it and a rail on the
## deck, out along the wall's face), hazard chevrons round the doorway, a warning lamp over it; inside, a high rack of
## containers along its back wall (three levels, each container on two beams under its side rails - a loader's deck
## slips between them), the hover loaders' parking places either side of the doorway painted on its floor.
## Meshes: the shell (walls, roof, floor marks), a door leaf, the rack - in the empire's look (EmpireKit zones, the
## hull's paint: EmpireKit.mat("hull", emp)). Its frame: x along its wall, z from the hall (-, its doorway) to the
## wall it stands against (+), y up; its origin on the floor at its middle.
## No class name (the live-code rule: a new script loaded by path) - load("res://scripts/world/looks/warehouse_look.gd").
## Edited live in Morpheas (Talos): this file is the "Cargo warehouse" entry's source.

const LEN := 44.0              # m along its wall
const DEEP := 22.0             # m out from it
const HEIGHT := 10.5           # its walls' height
const WALL := 0.5              # their thickness
const DOOR_W := 11.0           # the doorway's width
const DOOR_H := 7.6            # and its height
const LEAF_W := 5.8            # a door leaf's width (they overlap a little, shut)
const LEAF_T := 0.32           # and thickness
const COLS := 10               # the rack's columns
const LEVELS := 3              # its levels
const COL_W := 2.9             # m a column
const LEVEL_Y := [1.25, 3.55, 5.85]   # each level's beams' top (a container's bottom there)
const RACK_Z := 8.6            # a container's middle in the rack (z)
const RACK_FRONT := 7.05       # the rack's front uprights
const RACK_BACK := 10.45       # its back ones
const PARK_N := 10             # the loaders' parking places (half each side of the doorway)
const PARK_X0 := 7.6           # the nearest to the doorway (x, each side)
const PARK_STEP := 3.0
const PARK_Z := -7.65          # a parked loader's middle (z: its tail to the front wall, its nose to the rack)

static var _cache := {}


## {shell, door (one leaf: its middle at x 0, its foot at y 0, its outer face toward -z), rack - ArrayMeshes; lamps
## (the lights' places, its frame)}. `params`: {empire} (the paint is the material's).
static func build(_seed := 0, _params := {}) -> Dictionary:
	if _cache.is_empty():
		_cache = {"shell": _shell(), "door": _leaf(), "rack": _rack(), "lamps": lamps()}
	return _cache


## The lights inside (its frame): along the roof over the aisle.
static func lamps() -> Array:
	return [Vector3(-12.0, HEIGHT - 1.4, 1.0), Vector3(0.0, HEIGHT - 1.4, 1.0), Vector3(12.0, HEIGHT - 1.4, 1.0)]


## Rack place `k`'s container's bottom centre (its frame): column k / LEVELS, level k % LEVELS.
static func slot_local(k: int) -> Vector3:
	return Vector3(col_x(k / LEVELS), float(LEVEL_Y[k % LEVELS]), RACK_Z)


static func col_x(col: int) -> float:
	return (col - (COLS - 1) * 0.5) * COL_W


## Parking place `k`'s loader's middle (its frame): half to the left of the doorway, half to the right, outward.
static func park_local(k: int) -> Vector3:
	var side := -1.0 if k % 2 == 0 else 1.0
	return Vector3(side * (PARK_X0 + (k / 2) * PARK_STEP), 0, PARK_Z)


## A door leaf's middle (its frame) `open_k` open (0 shut .. 1 open): `side` -1 the left one, 1 the right.
static func leaf_at(side: float, open_k: float) -> Vector3:
	var shut := DOOR_W * 0.25 + 0.1
	var open := DOOR_W * 0.5 + LEAF_W * 0.5 + 0.3
	return Vector3(side * lerpf(shut, open, smoothstep(0.0, 1.0, open_k)), 0, -DEEP * 0.5 - WALL * 0.5 - LEAF_T * 0.5 - 0.05)


## Its solid parts for feet (its frame, flat rects [x0, z0, x1, z1]): the walls (the front's either side of the
## doorway), the rack. The doors' are the warehouse's (they move).
static func walls() -> Array:
	var hx := LEN * 0.5
	var hz := DEEP * 0.5
	var hd := DOOR_W * 0.5
	var rx := col_x(COLS - 1) + COL_W * 0.5 + 0.2
	return [[-hx, -hz, -hx + WALL, hz], [hx - WALL, -hz, hx, hz], [-hx, hz - WALL, hx, hz],
		[-hx, -hz, -hd, -hz + WALL], [hd, -hz, hx, -hz + WALL], [-rx, RACK_FRONT - 0.15, rx, RACK_BACK + 0.15]]


static func _shell() -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	var hx := LEN * 0.5
	var hz := DEEP * 0.5
	var hd := DOOR_W * 0.5
	var H := HEIGHT
	var w := WALL
	# The walls: back, sides, the front either side of the doorway and over it; a plinth along their foot.
	m.boxat(Vector3(LEN, H, w), Vector3(0, H * 0.5, hz - w * 0.5), EmpireKit.MAIN)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(w, H, DEEP), Vector3(sx * (hx - w * 0.5), H * 0.5, 0), EmpireKit.MAIN)
		m.boxat(Vector3(hx - hd, H, w), Vector3(sx * (hd + (hx - hd) * 0.5), H * 0.5, -hz + w * 0.5), EmpireKit.MAIN)
	m.boxat(Vector3(DOOR_W, H - DOOR_H, w), Vector3(0, DOOR_H + (H - DOOR_H) * 0.5, -hz + w * 0.5), EmpireKit.MAIN)
	# Ribbed panels on the outside: an upright rib each metre and a half, a band of accent paint, buttresses at the corners
	# and every 7 m along.
	var ribs := func(a: Vector3, b: Vector3, out: Vector3, h0: float, h1: float) -> void:
		var n := int(a.distance_to(b) / 1.5)
		for k in n + 1:
			var p := a.lerp(b, (k + 0.5) / float(n + 1))
			m.boxat(Vector3(0.12 if absf(out.x) < 0.5 else 0.1, h1 - h0, 0.1 if absf(out.x) < 0.5 else 0.12), p + out * 0.05 + Vector3(0, (h0 + h1) * 0.5, 0), EmpireKit.STEEL)
	for sx in [-1.0, 1.0]:
		ribs.call(Vector3(sx * hx, 0, -hz + 1.0), Vector3(sx * hx, 0, hz - 1.0), Vector3(sx, 0, 0), 0.6, H - 1.2)
		ribs.call(Vector3(sx * (hd + 1.6), 0, -hz), Vector3(sx * (hx - 1.0), 0, -hz), Vector3(0, 0, -1), 0.6, H - 1.2)
		m.boxat(Vector3(0.08, 0.7, DEEP - 0.6), Vector3(sx * (hx + 0.06), H - 0.85, 0), EmpireKit.ACCENT)
		m.boxat(Vector3(hx - hd - 0.6, 0.7, 0.08), Vector3(sx * (hd + (hx - hd) * 0.5), H - 0.85, -hz - 0.06), EmpireKit.ACCENT)
		for z: float in [-hz, -hz + 7.0, -hz + 14.0, hz]:
			m.boxat(Vector3(0.7, H + 0.3, 0.7), Vector3(sx * (hx - 0.1), (H + 0.3) * 0.5, clampf(z, -hz + 0.1, hz - 0.1)), EmpireKit.IRON)
		for x: float in [hd + LEAF_W + 1.2, hd + LEAF_W + 7.5]:   # (clear of the leaves' way)
			m.boxat(Vector3(0.7, H + 0.3, 0.7), Vector3(sx * x, (H + 0.3) * 0.5, -hz - 0.1), EmpireKit.IRON)
		m.boxat(Vector3(0.14, 0.5, DEEP), Vector3(sx * (hx + 0.05), 0.25, 0), EmpireKit.IRON)
		m.boxat(Vector3(hx - hd, 0.5, 0.14), Vector3(sx * (hd + (hx - hd) * 0.5), 0.25, -hz - 0.05), EmpireKit.IRON)
	# The roof: a deck on deep beams across, a light strip down its middle (seen from in and out), a parapet.
	m.boxat(Vector3(LEN, 0.3, DEEP), Vector3(0, H + 0.15, 0), EmpireKit.IRON)
	for k in 7:
		m.boxat(Vector3(0.3, 0.7, DEEP - 1.0), Vector3(-hx + 3.0 + k * (LEN - 6.0) / 6.0, H - 0.35, 0), EmpireKit.STEEL)
	m.tone = EmpireKit.LAMP_WHITE
	for x: float in [-12.0, 0.0, 12.0]:
		m.boxat(Vector3(6.0, 0.06, 0.5), Vector3(x, H - 0.73, 1.0), EmpireKit.LAMP)
	m.tone = 0.0
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(LEN + 0.2, 0.5, 0.2), Vector3(0, H + 0.45, sz * (hz + 0.05)), EmpireKit.MAIN)
	# The doorway: its frame (deep jambs, a lintel), hazard chevrons up the jambs, the door track over it and its rail
	# along the deck, a warning lamp (amber, flashing) and the empire's emblem over it.
	var dzf := -hz - 0.05
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.6, DOOR_H + 0.4, w + 0.5), Vector3(sx * (hd + 0.3), (DOOR_H + 0.4) * 0.5, -hz + w * 0.5), EmpireKit.STEEL)
		for k in 6:
			m.panel(Vector3(sx * (hd + 0.3), 0.7 + k * 1.15, dzf - 0.22), Vector3(0.24, 0, 0), Vector3(0, 0.3, 0), EmpireKit.HAZARD, Vector3.FORWARD)
	m.boxat(Vector3(DOOR_W + 1.2, 0.6, w + 0.5), Vector3(0, DOOR_H + 0.3, -hz + w * 0.5), EmpireKit.STEEL)
	var track_z := leaf_at(1.0, 0.0).z
	m.boxat(Vector3(DOOR_W * 2.0 + 2.0, 0.35, LEAF_T + 0.2), Vector3(0, DOOR_H + 0.37, track_z), EmpireKit.IRON)
	m.boxat(Vector3(DOOR_W * 2.0 + 2.0, 0.05, LEAF_T + 0.1), Vector3(0, 0.025, track_z), EmpireKit.STEEL)
	m.cyl(Vector3(0, DOOR_H + 0.75, dzf - 0.45), Vector3(0, DOOR_H + 0.95, dzf - 0.45), 0.16, 0.16, EmpireKit.IRON, 12)
	for k in 4:
		var d := Basis(Vector3.UP, k * PI * 0.5) * Vector3(0, 0, 0.12)
		m.panel(Vector3(0, DOOR_H + 1.08, dzf - 0.45) + d, Basis(Vector3.UP, k * PI * 0.5) * Vector3(0.1, 0, 0), Vector3(0, 0.1, 0), EmpireKit.LAMP, d, 0.6)
	m.disc(Vector3(0, DOOR_H + 1.9, -hz - 0.02), Vector3.FORWARD, Vector3.UP, 0.85, EmpireKit.ROUNDEL, 28)
	# The floor inside: its plate, the parking places' lines, the aisle's edge in front of the rack (hazard paint).
	m.boxat(Vector3(LEN - w * 2.0, 0.02, DEEP - w * 2.0), Vector3(0, 0.01, 0), EmpireKit.IRON)
	for k in PARK_N:
		var p := park_local(k)
		for sx in [-1.0, 1.0]:
			m.boxat(Vector3(0.12, 0.02, 5.0), Vector3(p.x + sx * 1.45, 0.025, p.z + 0.2), EmpireKit.HAZARD)
	m.boxat(Vector3(COLS * COL_W, 0.02, 0.14), Vector3(0, 0.025, RACK_FRONT - 0.5), EmpireKit.HAZARD)
	m.boxat(Vector3(DOOR_W, 0.02, 0.14), Vector3(0, 0.025, -hz + w + 0.6), EmpireKit.HAZARD)
	return m.commit()


## A door leaf: a heavy frame, ribbed panels, a dark band with a light strip under it, chevrons down its leading
## edges, its rollers in the track (its frame: middle at x 0, foot at y 0, its outer face -z).
static func _leaf() -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	var w := LEAF_W
	var h := DOOR_H + 0.2
	var t := LEAF_T
	m.boxat(Vector3(w, h, t), Vector3(0, h * 0.5, 0), EmpireKit.MAIN)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.3, h, t + 0.08), Vector3(sx * (w * 0.5 - 0.15), h * 0.5, 0), EmpireKit.IRON)
		for k in 8:
			m.panel(Vector3(sx * (w * 0.5 - 0.15), 0.5 + k * 0.92, -t * 0.5 - 0.045), Vector3(0.12, 0, 0), Vector3(0, 0.22, 0), EmpireKit.HAZARD, Vector3.FORWARD)
	for y: float in [0.2, h * 0.5, h - 0.2]:
		m.boxat(Vector3(w, 0.3, t + 0.08), Vector3(0, y, 0), EmpireKit.IRON)
	for side in [-1.0, 1.0]:   # (ribs both faces)
		var n := 9
		for k in n:
			var x := -w * 0.5 + 0.5 + k * (w - 1.0) / (n - 1)
			m.boxat(Vector3(0.12, h * 0.5 - 0.55, 0.06), Vector3(x, h * 0.25 + 0.1, side * (t * 0.5 + 0.03)), EmpireKit.STEEL)
		m.panel(Vector3(0, h * 0.72, side * (t * 0.5 + 0.005)), Vector3(w * 0.5 - 0.6, 0, 0), Vector3(0, 0.35, 0), EmpireKit.IRON, Vector3(0, 0, side))
		m.tone = EmpireKit.LAMP_WHITE
		m.panel(Vector3(0, h * 0.72 - 0.37, side * (t * 0.5 + 0.01)), Vector3(w * 0.5 - 0.6, 0, 0), Vector3(0, 0.025, 0), EmpireKit.LAMP, Vector3(0, 0, side))
		m.tone = 0.0
		m.boxat(Vector3(w - 0.6, 0.25, 0.04), Vector3(0, h * 0.72 + 0.6, side * (t * 0.5 + 0.02)), EmpireKit.ACCENT)
	for sx in [-1.0, 1.0]:   # (its rollers)
		m.cyl(Vector3(sx * (w * 0.5 - 0.8), h + 0.05, -0.15), Vector3(sx * (w * 0.5 - 0.8), h + 0.05, 0.15), 0.14, 0.14, EmpireKit.STEEL, 10)
	return m.commit()


## The rack: uprights at the columns' edges front and back, two beams along each column's place a level (under a
## container's side rails), brackets out to them, ties along its top and its foot, a plate over each upright's foot.
static func _rack() -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	var top := float(LEVEL_Y[LEVELS - 1]) + 2.1
	var x0 := col_x(0) - COL_W * 0.5
	var x1 := col_x(COLS - 1) + COL_W * 0.5
	var dz := RACK_BACK - RACK_FRONT
	var zc := (RACK_FRONT + RACK_BACK) * 0.5
	for c in COLS + 1:
		var x := x0 + c * COL_W
		for z: float in [RACK_FRONT, RACK_BACK]:
			m.boxat(Vector3(0.16, top, 0.16), Vector3(x, top * 0.5, z), EmpireKit.ACCENT)
			m.boxat(Vector3(0.36, 0.03, 0.36), Vector3(x, 0.015, z), EmpireKit.IRON)
		m.boxat(Vector3(0.08, 0.08, dz), Vector3(x, top - 0.1, zc), EmpireKit.STEEL)
		for k in 3:   # (its side's cross-bracing)
			var y0 := 0.4 + k * (top - 0.8) / 3.0
			var y1 := 0.4 + (k + 1) * (top - 0.8) / 3.0
			m.cyl(Vector3(x, y0, RACK_FRONT + 0.1), Vector3(x, y1, RACK_BACK - 0.1), 0.025, 0.025, EmpireKit.STEEL, 6)
	for z: float in [RACK_FRONT, RACK_BACK]:
		m.boxat(Vector3(x1 - x0, 0.14, 0.14), Vector3(0, top - 0.07, z), EmpireKit.IRON)
	for col in COLS:
		var cx := col_x(col)
		for ly: float in LEVEL_Y:
			for sx in [-1.0, 1.0]:
				m.boxat(Vector3(0.14, 0.12, dz), Vector3(cx + sx * 1.02, ly - 0.06, zc), EmpireKit.IRON)
				for z: float in [RACK_FRONT, RACK_BACK]:
					m.boxat(Vector3(0.43, 0.12, 0.12), Vector3(cx + sx * 1.235, ly - 0.06, z), EmpireKit.STEEL)
			m.boxat(Vector3(2.2, 0.12, 0.12), Vector3(cx, ly - 0.06, RACK_BACK + 0.06), EmpireKit.STEEL)
		m.panel(Vector3(cx, 0.35, RACK_FRONT - 0.09), Vector3(0.5, 0, 0), Vector3(0, 0.08, 0), EmpireKit.HAZARD, Vector3.FORWARD)
	return m.commit()
