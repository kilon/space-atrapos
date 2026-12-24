extends RefCounted
## A station port's warehouse's look (scripts/world/station/warehouse.gd keeps it - one a port, against a wall of its
## hall): an industrial hangar in the hall - ribbed wall panels between steel buttresses, a roof of beams with light
## strips, a front wall with a huge doorway and its two sliding leaves (they run in a track over it and a rail on the
## deck, out along the wall's face), hazard chevrons round the doorway, a warning lamp over it; inside, a high rack of
## containers along its back wall (three levels, each container on two beams under its side rails - a loader's deck
## slips between them), the hover loaders' parking places either side of the doorway painted on its floor - on a
## floor plate of its own (FLOOR_T: over the hall's floor marks under it, none showing through); in its back corner
## beyond the rack's end the foreman's office: a glazed room (a solid base, glass, mullions, a roof), its doorway to
## the floor, a desk with its screens and a chair, cabinets, a wall display of the rack.
## The leaves run in two tracks (the left one's behind the right one's: never in one plane - EmpireKit's paint draws
## both faces), every decal and band off the face under it (DECAL) - no two faces fight.
## Meshes: the shell (walls, roof, floor, the office), a door leaf, the rack - in the empire's look (EmpireKit zones,
## the hull's paint: EmpireKit.mat("hull", emp)); the office's glass (office_glass: the port's glass material). Its frame: x along its wall, z from the hall (-, its doorway) to the
## wall it stands against (+), y up; its origin on the floor at its middle.
## No class name (the live-code rule: a new script loaded by path) - load("res://scripts/world/looks/warehouse_look.gd").
## Edited live in Morpheas (Talos): this file is the "Cargo warehouse" entry's source.

const F := preload("res://scripts/world/looks/soft_form.gd")   # (its curved bodies)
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
const VERSION := 6             # (its build: a warehouse built from an older one remakes itself - warehouse.gd's plan)
const FLOOR_T := 0.09          # its floor plate's top (over the hall's floor marks: theirs reach 0.06)
const DECAL := 0.03            # a decal's (a panel's) gap off the face under it
const JAMB_OUT := 0.25         # the doorway's jambs out from the wall's face
const LEAF_HALF := 0.22        # a leaf's half depth, its ribs and frame in
const TRACK_GAP := 0.06        # between the two leaves' tracks
const SILL := 0.3              # the doorway's sill out from the wall's face (short of the leaves' tracks)
# The foreman's office (its frame): in the back corner beyond the rack's end, clear of the loaders' parking places,
# their turns out of them and their lines in to the rack.
const OFF_X0 := 17.4           # its glazed side (to the rack's end); its other walls the warehouse's
const OFF_Z0 := 3.5            # its glazed front (to the floor)
const OFF_T := 0.12            # its partitions' thickness
const OFF_H := 2.9             # their height (its roof's underside)
const OFF_SILL := 1.0          # their solid base's top (the glass over it)
const OFF_DOOR := Vector2(17.85, 19.45)   # its doorway in its front (x from, to)
const OFF_DOOR_H := 2.3
const DESK := Vector3(19.75, 0, 6.6)      # its desk's middle (on the floor), along z
const DESK_SIZE := Vector3(0.9, 0.78, 1.9)
const CHAIR := Vector3(20.7, 0, 6.6)      # the foreman's chair (facing -x: across the desk, out over the floor)

static var _cache := {}


## {shell, door (one leaf: its middle at x 0, its foot at y 0, its outer face toward -z), rack - ArrayMeshes; lamps
## (the lights' places, its frame)}. `params`: {empire} (the paint is the material's).
static func build(_seed := 0, _params := {}) -> Dictionary:
	if int(_cache.get("v", -1)) != VERSION:
		_cache = {"shell": _shell(), "door": _leaf(), "rack": _rack(), "lamps": lamps(), "office_glass": _office_glass(), "v": VERSION}
	return _cache


## The kit's mesher - recording ECurve quad cages (ship_cage.gd's: the spline cages' recorder, game level 1).
static func _mesher() -> EmpireKit.Mesher:
	var CAGE: GDScript = load("res://scripts/world/models/ship_cage.gd")
	var r: EmpireKit.Mesher = CAGE.get_script_constant_map()["Rec"].new()
	r.set_meta("mesh_level", CAGE.get_script_constant_map()["GAME_LEVEL"])
	return r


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


## A door leaf's middle (its frame) `open_k` open (0 shut .. 1 open): `side` -1 the left one (the back track: just
## clear of the jambs' decals), 1 the right (the front track: clear of the left one) - shut, they overlap a little,
## one in front of the other.
static func leaf_at(side: float, open_k: float) -> Vector3:
	var shut := DOOR_W * 0.25 + 0.1
	var open := DOOR_W * 0.5 + LEAF_W * 0.5 + 0.3
	return Vector3(side * lerpf(shut, open, smoothstep(0.0, 1.0, open_k)), 0, track_z(side))


## The middle (z) of side `side`'s track (as leaf_at).
static func track_z(side: float) -> float:
	var back := -DEEP * 0.5 - JAMB_OUT - DECAL - 0.05 - LEAF_HALF
	return back if side < 0.0 else back - LEAF_HALF * 2.0 - TRACK_GAP


## Its floor's height at `l` (its frame): its plate's top inside and on the doorway's sill, else the hall's (0).
static func floor_at(l: Vector3) -> float:
	var hz := DEEP * 0.5
	if absf(l.x) < LEN * 0.5 and l.z > -hz and l.z < hz:
		return FLOOR_T
	if absf(l.x) < DOOR_W * 0.5 and l.z > -hz - SILL and l.z <= -hz:
		return FLOOR_T
	return 0.0


## Is `l` (its frame) in the office (its walls `m` in)?
static func in_office(l: Vector3, m := 0.0) -> bool:
	return l.x > OFF_X0 + m and l.x < LEN * 0.5 - WALL - m and l.z > OFF_Z0 + m and l.z < DEEP * 0.5 - WALL - m


## The foreman's seat (its frame): [the floor under the chair's middle, the way the one in it faces].
static func office_seat() -> Array:
	return [Vector3(CHAIR.x, FLOOR_T, CHAIR.z), Vector3(-1, 0, 0)]


## The office's solid parts (its frame): {feet: rects [x0, z0, x1, z1] - its partitions either side of its doorway,
## the desk with the chair behind it, the cabinets; cam: [rect, y0, y1] - its partitions and its roof (the camera stays out)}.
static func office_parts() -> Dictionary:
	var x1 := LEN * 0.5 - WALL
	var z1 := DEEP * 0.5 - WALL
	var t := OFF_T * 0.5
	var walls := [[OFF_X0 - t, OFF_Z0 - t, OFF_X0 + t, z1], [OFF_X0 - t, OFF_Z0 - t, OFF_DOOR.x, OFF_Z0 + t], [OFF_DOOR.y, OFF_Z0 - t, x1, OFF_Z0 + t]]
	var feet: Array = walls.duplicate()
	feet.append([DESK.x - DESK_SIZE.x * 0.5, DESK.z - DESK_SIZE.z * 0.5, CHAIR.x + 0.32, DESK.z + DESK_SIZE.z * 0.5])   # (the desk and the chair behind it: one - no squeezing between)
	for cx: float in cabinets():
		feet.append([cx - 0.45, z1 - 0.62, cx + 0.45, z1])
	var cam: Array = []
	for w: Array in walls:
		cam.append([w, 0.0, OFF_H])
	cam.append([[OFF_X0 - t, OFF_Z0 - t, x1, z1], OFF_H, OFF_H + 0.16])
	return {"feet": feet, "cam": cam}


## The cabinets along its back wall (their middles' x, its frame).
static func cabinets() -> Array:
	return [OFF_X0 + 0.75, OFF_X0 + 1.7, LEN * 0.5 - WALL - 0.6]


## Its solid parts for feet and the camera (its frame, flat rects [x0, z0, x1, z1], its full height): the walls (the
## front's either side of the doorway), the rack. The doors' are the warehouse's (they move), the office's
## office_parts.
static func walls() -> Array:
	var hx := LEN * 0.5
	var hz := DEEP * 0.5
	var hd := DOOR_W * 0.5
	var rx := col_x(COLS - 1) + COL_W * 0.5 + 0.2
	return [[-hx, -hz, -hx + WALL, hz], [hx - WALL, -hz, hx, hz], [-hx, hz - WALL, hx, hz],
		[-hx, -hz, -hd, -hz + WALL], [hd, -hz, hx, -hz + WALL], [-rx, RACK_FRONT - 0.15, rx, RACK_BACK + 0.15]]


## A round buttress from its foot `c`, `h` tall, thickest at its foot.
static func _post(m: EmpireKit.Mesher, c: Vector3, h: float) -> void:
	F.turned(m, c, [[0.0, 0.5], [h * 0.3, 0.42], [h * 0.75, 0.38], [h, 0.42]], EmpireKit.IRON, 14)


static func _shell() -> ArrayMesh:
	var m: EmpireKit.Mesher = _mesher()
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
		# (the band over the ribs: their faces 3 cm inside it, none in one plane)
		m.boxat(Vector3(0.08, 0.7, DEEP - 0.6), Vector3(sx * (hx + 0.09), H - 0.85, 0), EmpireKit.ACCENT)
		m.boxat(Vector3(hx - hd - 0.6, 0.7, 0.08), Vector3(sx * (hd + (hx - hd) * 0.5), H - 0.85, -hz - 0.09), EmpireKit.ACCENT)
		for z: float in [-hz, -hz + 7.0, -hz + 14.0, hz]:
			_post(m, Vector3(sx * (hx - 0.1), 0, clampf(z, -hz + 0.1, hz - 0.1)), H + 0.3)
		for x: float in [hd + LEAF_W + 1.2, hd + LEAF_W + 7.5]:   # (clear of the leaves' way)
			_post(m, Vector3(sx * x, 0, -hz - 0.1), H + 0.3)
		m.boxat(Vector3(0.14, 0.5, DEEP), Vector3(sx * (hx + 0.05), 0.25, 0), EmpireKit.IRON)
		m.boxat(Vector3(hx - hd - 0.7, 0.5, 0.14), Vector3(sx * (hd + 0.7 + (hx - hd - 0.7) * 0.5), 0.25, -hz - 0.05), EmpireKit.IRON)   # (from the jamb out)
	# The roof: a deck on deep beams across, a light strip down its middle (seen from in and out), a parapet.
	m.boxat(Vector3(LEN, 0.3, DEEP), Vector3(0, H + 0.15, 0), EmpireKit.IRON)
	for k in 7:
		m.boxat(Vector3(0.3, 0.7, DEEP - 1.0), Vector3(-hx + 3.0 + k * (LEN - 6.0) / 6.0, H - 0.35, 0), EmpireKit.STEEL)
	m.tone = EmpireKit.LAMP_WHITE
	for x: float in [-12.0, 0.0, 12.0]:
		m.boxat(Vector3(6.0, 0.06, 0.5), Vector3(x, H - 0.73, 1.0), EmpireKit.LAMP)
	m.tone = 0.0
	for sz in [-1.0, 1.0]:
		F.tube(m, [Vector3(-hx - 0.1, H + 0.42, sz * (hz + 0.05)), Vector3(hx + 0.1, H + 0.42, sz * (hz + 0.05))], 0.36, EmpireKit.MAIN, 12, 1)   # (a rolled parapet)
	# The doorway: its frame (deep jambs, a lintel), hazard chevrons up the jambs, the leaves' two tracks over it (one
	# box round both, on brackets back to the wall) and their rail along the deck, a warning lamp (amber, flashing) on
	# the track and the empire's emblem over it.
	var jf := -hz - JAMB_OUT   # (the jambs' and the lintel's face)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.63, DOOR_H + 0.4, w + JAMB_OUT * 2.0), Vector3(sx * (hd + 0.285), (DOOR_H + 0.4) * 0.5, -hz + w * 0.5), EmpireKit.STEEL)   # (3 cm into the doorway: its face not in the wall's end's plane)
		for k in 6:
			m.panel(Vector3(sx * (hd + 0.3), 0.7 + k * 1.15, jf - DECAL), Vector3(0.24, 0, 0), Vector3(0, 0.3, 0), EmpireKit.HAZARD, Vector3.FORWARD)
	m.boxat(Vector3(DOOR_W + 1.3, 0.65, w + JAMB_OUT * 2.0 + 0.04), Vector3(0, DOOR_H + 0.275, -hz + w * 0.5), EmpireKit.STEEL)   # (the lintel: its faces past the jambs' and under the wall's)
	var tz0 := track_z(1.0) - LEAF_HALF - 0.08   # (the front track's front)
	var tz1 := jf + 0.05                         # (into the lintel: no gap, no shared face)
	var tw := DOOR_W * 2.0 + 2.0
	m.boxat(Vector3(tw, 0.4, tz1 - tz0), Vector3(0, DOOR_H + 0.35, (tz0 + tz1) * 0.5), EmpireKit.IRON)
	for x: float in [-tw * 0.5 + 0.6, -hd - 2.4, hd + 2.4, tw * 0.5 - 0.6]:   # (its brackets back to the wall)
		m.boxat(Vector3(0.22, 0.28, -hz - tz1 + 0.16), Vector3(x, DOOR_H + 0.35, (tz1 - hz + 0.1) * 0.5), EmpireKit.STEEL)
	var rz0 := track_z(1.0) - LEAF_HALF - 0.12
	var rz1 := track_z(-1.0) + LEAF_HALF - 0.04  # (the rail: under both leaves, short of the sill)
	m.boxat(Vector3(tw, 0.075, rz1 - rz0), Vector3(0, 0.0375, (rz0 + rz1) * 0.5), EmpireKit.STEEL)
	var lz := (tz0 + tz1) * 0.5
	var ly := DOOR_H + 0.55   # (the track's top)
	m.cyl(Vector3(0, ly, lz), Vector3(0, ly + 0.2, lz), 0.16, 0.16, EmpireKit.IRON, 12)
	for k in 4:
		var d := Basis(Vector3.UP, k * PI * 0.5) * Vector3(0, 0, 0.12)
		m.panel(Vector3(0, ly + 0.33, lz) + d, Basis(Vector3.UP, k * PI * 0.5) * Vector3(0.1, 0, 0), Vector3(0, 0.1, 0), EmpireKit.LAMP, d, 0.6)
	m.disc(Vector3(0, DOOR_H + 1.9, -hz - DECAL - 0.01), Vector3.FORWARD, Vector3.UP, 0.85, EmpireKit.ROUNDEL, 28)
	# The floor inside: its plate (into the walls), the doorway's sill out toward the tracks, the parking places' lines,
	# the aisle's edge in front of the rack (hazard paint) - the marks just proud of the plate.
	var ft := FLOOR_T
	m.boxat(Vector3(LEN - w * 2.0 + 0.1, ft, DEEP - w * 2.0 + 0.1), Vector3(0, ft * 0.5, 0), EmpireKit.IRON)
	var pz := -hz + w - 0.05   # (the plate's front edge: the sill up to it, not over it)
	m.boxat(Vector3(DOOR_W + 0.1, ft, pz + hz + SILL - 0.05), Vector3(0, ft * 0.5, (pz - hz - SILL + 0.05) * 0.5), EmpireKit.STEEL)
	var mark := func(size: Vector3, at: Vector3) -> void:
		m.boxat(Vector3(size.x, 0.016, size.z), Vector3(at.x, ft, at.z), EmpireKit.HAZARD)   # (8 mm proud of the plate)
	mark.call(Vector3(DOOR_W - 0.4, 0, 0.1), Vector3(0, 0, -hz - SILL + 0.12))   # (the sill's nosing)
	for k in PARK_N:
		var p := park_local(k)
		for sx in [-1.0, 1.0]:
			mark.call(Vector3(0.08, 0, 5.0), Vector3(p.x + sx * 1.45, 0, p.z + 0.2))   # (neighbours' lines 2 cm apart, not over each other)
	mark.call(Vector3(COLS * COL_W, 0, 0.14), Vector3(0, 0, RACK_FRONT - 0.5))
	mark.call(Vector3(DOOR_W, 0, 0.14), Vector3(0, 0, -hz + w + 0.6))
	_office(m)
	_dress(m)
	return m.commit()


## Its outside, dressed (2026-12-22): its buttresses' feet and gold-banded heads, armoured plates and lit slots in the bays
## between them, lamps on brackets over the doorway, and on its roof a raised spine of glazed louvres, fans in their
## housings and the ducts between them. All standing off the faces under it (never in their planes), clear of the leaves.
static func _dress(m: EmpireKit.Mesher) -> void:
	var hx := LEN * 0.5
	var hz := DEEP * 0.5
	var hd := DOOR_W * 0.5
	var H := HEIGHT
	var head := func(x: float, z: float) -> void:   # (a buttress's: a stepped foot, a black collar, a gold band, its cap)
		var c := Vector3(x, 0, z)
		F.turned(m, c, [[0.0, 0.6], [0.3, 0.58], [0.62, 0.5], [0.9, 0.45], [1.02, 0.47], [1.2, 0.47], [1.26, 0.4]], [EmpireKit.STEEL, EmpireKit.STEEL, EmpireKit.STEEL, EmpireKit.ACCENT, EmpireKit.ACCENT, EmpireKit.ACCENT], 14)
		F.turned(m, c, [[H - 1.9, 0.38], [H - 1.75, 0.46], [H - 1.6, 0.38]], EmpireKit.GOLD, 14)
		F.turned(m, c, [[H + 0.1, 0.4], [H + 0.35, 0.55], [H + 0.6, 0.6], [H + 0.72, 0.5], [H + 0.95, 0.4], [H + 1.2, 0.2], [H + 1.32, 0.05]], [EmpireKit.STEEL, EmpireKit.STEEL, EmpireKit.STEEL, EmpireKit.GOLD, EmpireKit.GOLD, EmpireKit.GOLD], 14)
	for sx: float in [-1.0, 1.0]:
		var zs := [-hz + 0.1, -hz + 7.0, -hz + 14.0, hz - 0.1]
		for z: float in zs:
			head.call(sx * (hx - 0.1), z)
		for k in 3:   # (a side's bays: a plate low, a lit slot over it, louvres high)
			var z := ((zs[k] as float) + (zs[k + 1] as float)) * 0.5
			ShipKit.pillow(m, Vector3(0.44, 2.6, 5.4), Vector3(sx * (hx + 0.03), 2.35, z), EmpireKit.MAIN, 3.6, 0.04, 0.05, 14)
			m.boxat(Vector3(0.24, 0.14, 5.3), Vector3(sx * (hx + 0.07), 3.72, z), EmpireKit.ACCENT)
			m.boxat(Vector3(0.5, 1.5, 1.1), Vector3(sx * (hx + 0.03), 2.3, z), EmpireKit.IRON)
			m.boxat(Vector3(0.2, 1.7, 4.4), Vector3(sx * (hx + 0.06), 6.4, z), EmpireKit.IRON)
			for i in 5:
				m.boxat(Vector3(0.28, 0.1, 4.2), Vector3(sx * (hx + 0.06), 5.8 + i * 0.3, z), EmpireKit.STEEL)
			m.tone = EmpireKit.LAMP_BLUE
			m.boxat(Vector3(0.22, 0.09, 4.6), Vector3(sx * (hx + 0.06), 4.3, z), EmpireKit.LAMP)
			m.tone = 0.0
		var fx := [hd + LEAF_W + 1.2, hd + LEAF_W + 7.5]
		for x: float in fx:
			head.call(sx * x, -hz - 0.1)
		var mx := sx * ((fx[0] as float) + (fx[1] as float)) * 0.5
		ShipKit.pillow(m, Vector3(0.44, 2.6, 4.8), Vector3(mx, 2.35, -hz - 0.03), EmpireKit.MAIN, 3.6, 0.04, 0.05, 14, Basis(Vector3.UP, PI * 0.5))
		m.boxat(Vector3(4.7, 0.14, 0.24), Vector3(mx, 3.72, -hz - 0.07), EmpireKit.ACCENT)
		m.disc(Vector3(mx, 6.2, -hz - 0.2), Vector3.FORWARD, Vector3.UP, 1.15, EmpireKit.ROUNDEL, 28)
		m.cyl(Vector3(mx, 6.2, -hz + 0.05), Vector3(mx, 6.2, -hz - 0.17), 1.42, 1.34, EmpireKit.IRON, 28)
		# (a lamp over each half of the doorway, on its bracket off the wall over the tracks)
		var lx := sx * hd * 0.62
		m.boxat(Vector3(0.14, 0.14, 1.5), Vector3(lx, DOOR_H + 1.75, -hz - 0.7), EmpireKit.STEEL)
		m.boxat(Vector3(1.7, 0.2, 0.42), Vector3(lx, DOOR_H + 1.75, -hz - 1.45), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_WHITE
		m.boxat(Vector3(1.5, 0.08, 0.28), Vector3(lx, DOOR_H + 1.64, -hz - 1.45), EmpireKit.LAMP)
		m.tone = 0.0
	# The roof: the spine (its lit louvres down both sides, its cap), three fans either side of it, a duct each into it.
	var ry := H + 0.3
	m.boxat(Vector3(LEN - 9.0, 1.1, 3.0), Vector3(0, ry + 0.5, 0), EmpireKit.MAIN)
	ShipKit.pillow(m, Vector3(4.0, 1.5, LEN - 7.6), Vector3(0, ry + 1.1, 0), EmpireKit.MAIN, 2.3, 0.0, 0.03, 16, Basis(Vector3.UP, PI * 0.5))   # (a long vault over it, ribs of the accent round it)
	for i in 7:
		var x := lerpf(-hx + 5.6, hx - 5.6, i / 6.0)
		ShipKit.pillow(m, Vector3(4.12, 1.62, 0.5), Vector3(x, ry + 1.1, 0), EmpireKit.ACCENT if i % 2 == 0 else EmpireKit.IRON, 2.3, 0.0, 0.03, 16, Basis(Vector3.UP, PI * 0.5))
	for sz: float in [-1.0, 1.0]:
		m.tone = EmpireKit.LAMP_OWN
		m.boxat(Vector3(LEN - 10.4, 0.42, 0.1), Vector3(0, ry + 0.62, sz * 1.5), EmpireKit.LAMP)
		m.tone = 0.0
		for i in 14:
			m.boxat(Vector3(0.22, 0.86, 0.3), Vector3(lerpf(-hx + 5.0, hx - 5.0, i / 13.0), ry + 0.55, sz * 1.5), EmpireKit.STEEL)
		for x: float in [-13.0, 0.0, 13.0]:
			var c := Vector3(x, ry, sz * 6.2)
			F.turned(m, c, [[0.0, 2.0], [0.2, 1.9], [0.42, 1.62], [0.7, 1.46], [1.0, 1.4], [1.05, 1.36]], [EmpireKit.STEEL, EmpireKit.STEEL, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN], 20)
			m.cyl(c + Vector3(0, 0.98, 0), c + Vector3(0, 1.1, 0), 1.44, 1.44, EmpireKit.ACCENT, 20)
			m.disc(c + Vector3(0, 1.12, 0), Vector3.UP, Vector3.FORWARD, 1.2, EmpireKit.IRON, 20)
			for k in 6:
				var q := Basis(Vector3.UP, TAU * k / 6.0)
				m.box(Vector3(0.36, 0.04, 0.95), Transform3D(q * Basis(Vector3.BACK, 0.3), c + Vector3(0, 1.17, 0) + q * Vector3(0, 0, 0.68)), EmpireKit.STEEL)
			m.cyl(c + Vector3(0, 1.1, 0), c + Vector3(0, 1.3, 0), 0.26, 0.2, EmpireKit.GOLD, 12)
			m.cyl(Vector3(x, ry + 0.55, sz * 1.4), Vector3(x, ry + 0.55, sz * 4.8), 0.34, 0.34, EmpireKit.IRON, 14, false)
			for z: float in [2.4, 3.8]:
				m.cyl(Vector3(x, ry + 0.55, sz * z), Vector3(x, ry + 0.55, sz * (z + 0.16)), 0.42, 0.42, EmpireKit.STEEL, 14)


## The foreman's office in the back corner (its frame): partitions on its glazed side and front - a solid base, a
## sill, the glass over it (office_glass), mullions, a band under its roof; its doorway; a desk (screens, keys) and a
## chair facing out over the floor; cabinets along the back wall, a display of the rack over them; a light panel.
static func _office(m: EmpireKit.Mesher) -> void:
	var ft := FLOOR_T
	var x1 := LEN * 0.5 - WALL
	var z1 := DEEP * 0.5 - WALL
	var t := OFF_T
	var h := OFF_H
	var run := func(a: Vector3, b: Vector3, gap: Vector2, lift: float) -> void:   # (a partition from a to b, along x or z; gap: its doorway's x [from, to]; lift: its sill's raised - two meeting at a corner not in one plane)
		var along := (b - a).normalized()
		var across := Vector3(absf(along.z), 0, absf(along.x))
		var len := a.distance_to(b)
		var segs: Array = [[0.0, len]]
		if gap != Vector2.ZERO:
			segs = [[0.0, gap.x - a.x], [gap.y - a.x, len]]
		for sg: Array in segs:
			var s0: float = sg[0]
			var s1: float = sg[1]
			var mid := a + along * (s0 + s1) * 0.5
			var ln := Vector3(absf(along.x), 0, absf(along.z)) * (s1 - s0)
			m.boxat(ln + across * t + Vector3(0, OFF_SILL, 0), Vector3(mid.x, OFF_SILL * 0.5, mid.z), EmpireKit.MAIN)   # (its base, into the plate)
			m.boxat(ln + across * (t + 0.08) + Vector3(0, 0.08 + lift * 2.0, 0), Vector3(mid.x, OFF_SILL + 0.04, mid.z), EmpireKit.STEEL)   # (its sill)
			m.boxat(ln + across * t + Vector3(0, 0.3, 0), Vector3(mid.x, h - 0.15, mid.z), EmpireKit.ACCENT)   # (the band under the roof)
			var n := maxi(int((s1 - s0) / 1.3), 1)
			for k in n + 1:   # (mullions: the glass's frame)
				var p := a + along * lerpf(s0 + 0.04, s1 - 0.04, float(k) / n)
				m.boxat(Vector3(0.08, 0, 0.08) * Vector3(absf(along.x), 0, absf(along.z)) + across * (t + 0.05) + Vector3(0, h - OFF_SILL - 0.36, 0), Vector3(p.x, (OFF_SILL + 0.08 + h - 0.3) * 0.5, p.z), EmpireKit.STEEL)
	run.call(Vector3(OFF_X0, 0, z1 + 0.05), Vector3(OFF_X0, 0, OFF_Z0 - t * 0.5), Vector2.ZERO, 0.0)
	run.call(Vector3(OFF_X0 + t * 0.5, 0, OFF_Z0), Vector3(x1 + 0.05, 0, OFF_Z0), OFF_DOOR, 0.01)
	# Its doorway: a header over it, its posts, a hazard band on its threshold.
	var dw := OFF_DOOR.y - OFF_DOOR.x
	var dc := (OFF_DOOR.x + OFF_DOOR.y) * 0.5
	m.boxat(Vector3(dw + 0.02, h - OFF_DOOR_H, t - 0.02), Vector3(dc, (OFF_DOOR_H + h) * 0.5, OFF_Z0), EmpireKit.MAIN)
	for x: float in [OFF_DOOR.x, OFF_DOOR.y]:
		m.boxat(Vector3(0.14, h - 0.02, t + 0.1), Vector3(x, (h - 0.02) * 0.5, OFF_Z0), EmpireKit.IRON)
	m.boxat(Vector3(dw - 0.2, 0.016, 0.1), Vector3(dc, ft, OFF_Z0), EmpireKit.HAZARD)
	# Its roof: a slab over it all (into the warehouse's walls), a lip round its open edges, a light panel under it.
	var rx0 := OFF_X0 - t * 0.5 - 0.03
	var rz0 := OFF_Z0 - t * 0.5 - 0.03
	m.boxat(Vector3(x1 + 0.1 - rx0, 0.16, z1 + 0.1 - rz0), Vector3((rx0 + x1 + 0.1) * 0.5, h + 0.08, (rz0 + z1 + 0.1) * 0.5), EmpireKit.IRON)
	m.boxat(Vector3(0.1, 0.3, z1 + 0.05 - rz0 + 0.1), Vector3(rx0 - 0.05, h + 0.13, (rz0 - 0.1 + z1 + 0.05) * 0.5), EmpireKit.MAIN)
	m.boxat(Vector3(x1 + 0.05 - rx0, 0.3, 0.1), Vector3((rx0 + x1 + 0.05) * 0.5, h + 0.13, rz0 - 0.05), EmpireKit.MAIN)
	m.tone = EmpireKit.LAMP_WHITE
	m.boxat(Vector3(1.2, 0.04, 3.2), Vector3((OFF_X0 + x1) * 0.5, h - 0.02, (OFF_Z0 + z1) * 0.5), EmpireKit.LAMP)
	m.tone = 0.0
	# The desk: a top on two pedestals (drawers in one), a modesty panel to the room; its screens facing the chair, the
	# keys before them.
	var d := DESK + Vector3(0, ft, 0)
	var ds := DESK_SIZE
	m.boxat(Vector3(ds.x, 0.05, ds.z), d + Vector3(0, ds.y - 0.025, 0), EmpireKit.STEEL)
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(ds.x - 0.1, ds.y - 0.03, 0.42), d + Vector3(0, (ds.y - 0.03) * 0.5 - 0.02, sz * (ds.z * 0.5 - 0.26)), EmpireKit.MAIN)   # (its foot 2 cm into the plate)
	for k in 3:
		m.boxat(Vector3(0.03, 0.02, 0.16), d + Vector3(ds.x * 0.5 - 0.05 + 0.01, 0.18 + k * 0.2, ds.z * 0.5 - 0.26), EmpireKit.GOLD)
	m.boxat(Vector3(0.04, 0.5, ds.z - 0.95), d + Vector3(-ds.x * 0.5 + 0.12, 0.4, 0), EmpireKit.MAIN)
	for k in 2:
		var at := d + Vector3(-0.2, ds.y + 0.38, (k - 0.5) * 0.62)
		var bs := Basis(Vector3.UP, (k - 0.5) * -0.35)
		m.box(Vector3(0.04, 0.36, 0.58), Transform3D(bs, at), EmpireKit.IRON)
		m.panel(at + bs * Vector3(0.04, 0, 0), bs * Vector3(0, 0, 0.26), Vector3(0, -0.15, 0), EmpireKit.SCREEN, bs * Vector3(1, 0, 0), EmpireKit.scr(EmpireKit.SCR.LOG if k else EmpireKit.SCR.FLOWS))
		m.cyl(d + Vector3(-0.2, ds.y, (k - 0.5) * 0.62), d + Vector3(-0.2, ds.y + 0.21, (k - 0.5) * 0.62), 0.03, 0.03, EmpireKit.STEEL, 6)
	m.boxat(Vector3(0.16, 0.02, 0.45), d + Vector3(0.15, ds.y + 0.01, 0), EmpireKit.IRON)
	# The chair: a pedestal on five feet, a seat, a raked back (facing -x).
	var c := CHAIR + Vector3(0, ft, 0)
	for k in 5:
		var a := TAU * k / 5.0
		m.cyl(c + Vector3(0, 0.05, 0), c + Vector3(cos(a) * 0.3, 0.025, sin(a) * 0.3), 0.025, 0.02, EmpireKit.STEEL, 6)
	m.cyl(c + Vector3(0, 0.04, 0), c + Vector3(0, 0.42, 0), 0.035, 0.035, EmpireKit.STEEL, 8)
	m.boxat(Vector3(0.48, 0.08, 0.48), c + Vector3(0, 0.45, 0), EmpireKit.LEATHER)
	m.box(Vector3(0.07, 0.55, 0.46), Transform3D(Basis(Vector3.BACK, -0.12), c + Vector3(0.25, 0.78, 0)), EmpireKit.LEATHER)
	# The cabinets along the back wall (drawer pulls), the display of the rack over them.
	for cx: float in cabinets():
		m.boxat(Vector3(0.88, 1.3, 0.62), Vector3(cx, ft + 0.65 - 0.02, z1 - 0.31 + 0.02), EmpireKit.STEEL)
		for k in 3:
			m.boxat(Vector3(0.5, 0.03, 0.03), Vector3(cx, ft + 0.3 + k * 0.4, z1 - 0.61), EmpireKit.IRON)
	m.boxat(Vector3(2.6, 1.3, 0.1), Vector3(19.35, 2.1, z1 - 0.03), EmpireKit.IRON)
	m.panel(Vector3(19.35, 2.1, z1 - 0.08 - DECAL), Vector3(1.2, 0, 0), Vector3(0, -0.55, 0), EmpireKit.SCREEN, Vector3(0, 0, -1), EmpireKit.scr(EmpireKit.SCR.BOARD))


## The office's glass (its frame): a pane each between its partitions' sill and band, either side of its doorway -
## drawn both sides in the port's glass material (warehouse.gd).
static func _office_glass() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x1 := LEN * 0.5 - WALL
	var z1 := DEEP * 0.5 - WALL
	var y0 := OFF_SILL + 0.08
	var y1 := OFF_H - 0.3
	var pane := func(a: Vector3, b: Vector3) -> void:   # (a, b: its foot's ends)
		var n := (b - a).cross(Vector3.UP).normalized()
		var q := [a + Vector3(0, y0, 0), b + Vector3(0, y0, 0), b + Vector3(0, y1, 0), a + Vector3(0, y1, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(uv[i])
			st.add_vertex(q[i])
	pane.call(Vector3(OFF_X0, 0, z1), Vector3(OFF_X0, 0, OFF_Z0))
	pane.call(Vector3(OFF_X0, 0, OFF_Z0), Vector3(OFF_DOOR.x, 0, OFF_Z0))
	pane.call(Vector3(OFF_DOOR.y, 0, OFF_Z0), Vector3(x1, 0, OFF_Z0))
	return st.commit()


## A door leaf: a heavy frame, ribbed panels, a dark band with a light strip under it, chevrons down its leading
## edges, its rollers in the track (its frame: middle at x 0, foot at y 0, its outer face -z).
static func _leaf() -> ArrayMesh:
	var m: EmpireKit.Mesher = _mesher()
	var w := LEAF_W
	var h := DOOR_H + 0.2
	var t := LEAF_T
	m.boxat(Vector3(w - 0.04, h - 0.02, t), Vector3(0, h * 0.5, 0), EmpireKit.MAIN)   # (inside its frame's and its bars' faces)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.3, h, t + 0.08), Vector3(sx * (w * 0.5 - 0.15), h * 0.5, 0), EmpireKit.IRON)
		for k in 8:
			m.panel(Vector3(sx * (w * 0.5 - 0.15), 0.5 + k * 0.92, -t * 0.5 - 0.06), Vector3(0.12, 0, 0), Vector3(0, 0.22, 0), EmpireKit.HAZARD, Vector3.FORWARD)   # (2 cm off its frame)
	for y: float in [0.2, h * 0.5, h - 0.2]:   # (its bars: a little inside the frame - no face in a plane with its)
		m.boxat(Vector3(w - 0.02, 0.3, t + 0.07), Vector3(0, y, 0), EmpireKit.IRON)
	for side in [-1.0, 1.0]:   # (ribs both faces)
		var n := 9
		for k in n:
			var x := -w * 0.5 + 0.5 + k * (w - 1.0) / (n - 1)
			m.boxat(Vector3(0.12, h * 0.5 - 0.55, 0.06), Vector3(x, h * 0.25 + 0.1, side * (t * 0.5 + 0.03)), EmpireKit.STEEL)
		m.panel(Vector3(0, h * 0.72, side * (t * 0.5 + 0.02)), Vector3(w * 0.5 - 0.6, 0, 0), Vector3(0, 0.35, 0), EmpireKit.IRON, Vector3(0, 0, side))
		m.tone = EmpireKit.LAMP_WHITE
		m.panel(Vector3(0, h * 0.72 - 0.4, side * (t * 0.5 + 0.02)), Vector3(w * 0.5 - 0.6, 0, 0), Vector3(0, 0.025, 0), EmpireKit.LAMP, Vector3(0, 0, side))
		m.tone = 0.0
		m.boxat(Vector3(w - 0.6, 0.25, 0.04), Vector3(0, h * 0.72 + 0.6, side * (t * 0.5 + 0.02)), EmpireKit.ACCENT)
	for sx in [-1.0, 1.0]:   # (its rollers)
		m.cyl(Vector3(sx * (w * 0.5 - 0.8), h + 0.05, -0.15), Vector3(sx * (w * 0.5 - 0.8), h + 0.05, 0.15), 0.14, 0.14, EmpireKit.STEEL, 10)
	return m.commit()


## The rack: uprights at the columns' edges front and back, two beams along each column's place a level (under a
## container's side rails), brackets out to them, ties along its top and its foot, a plate over each upright's foot.
static func _rack() -> ArrayMesh:
	var m: EmpireKit.Mesher = _mesher()
	var top := float(LEVEL_Y[LEVELS - 1]) + 2.1
	var x0 := col_x(0) - COL_W * 0.5
	var x1 := col_x(COLS - 1) + COL_W * 0.5
	var dz := RACK_BACK - RACK_FRONT
	var zc := (RACK_FRONT + RACK_BACK) * 0.5
	for c in COLS + 1:
		var x := x0 + c * COL_W
		for z: float in [RACK_FRONT, RACK_BACK]:
			m.boxat(Vector3(0.16, top, 0.16), Vector3(x, top * 0.5, z), EmpireKit.ACCENT)
			m.boxat(Vector3(0.36, 0.04, 0.36), Vector3(x, FLOOR_T + 0.01, z), EmpireKit.IRON)   # (into the floor plate)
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
