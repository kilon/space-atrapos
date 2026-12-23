extends RefCounted
## The Minoans' station's look: a palace and a castle at once, kilometres long - after the reference sheets
## external/images/minoa_palace_station_1..6.png. A long, low slab of cream panelled stone floating in space: at
## both ends of its front a battered bastion (a truncated pyramid, the red triskelion on its faces, red wave bands
## round it, a turret on its crown, spires and beacons); between them the mouth - one huge opening two thirds of the
## front's width, framed by pairs of colossal red Minoan columns (tapering downward, black and gold capitals) under a
## deep lintel band (the architrave, the running wave frieze, the great roundel in the middle). Behind the front,
## the roof rises in terraces of palace buildings - colonnades of small red columns, horns of consecration along
## the parapets, domes, slender spires, roof gardens and cypresses - the old station's spire of stacked discs over
## them all; smaller towers with turrets along its flanks; under it a heavy stepped hull tapering to a keel, small
## spires and lamps hanging from it; warm windows in rows, teal strips along its base.
## Inside, one vast hall: a polished floor with four lines of landing pads (small, medium, large - the game's hulls'
## sizes) - two along the side walls, two either side of a low spine down the middle - each line's port a bay
## in the wall behind its pads (CosmosHangar's rooms, reached on foot off the hall floor), over the bays two
## storeys of red colonnades and balconies; lit gold. Ships come in through the mouth in the entry lane (green,
## low, the left half) and leave in the exit lane (red, high, the right half) - dotted lines of lamps on the
## apron and out into space, square frames of lamps at the lanes' gates.
## Plain data (`plan`, any thread): the station's solid parts (boxes, cylinders - CosmosStation's Parts: the ships
## and the camera bump into them), what's drawn only (EmpireKit.Mesher's calls), the colonnades (one column mesh,
## placed and scaled: a MultiMesh), the lamps (by colour: MultiMeshes), the pads' lines (their platforms - each a
## port - their pads, each pad's way in: "gate" out in front of the mouth in the entry lane, "inside" over it,
## "gate_out" in the exit lane, "clear" the height it climbs to before it leaves), the guns, the hall's lights.
## `build` (Morpheas: "Palace station", Stations): all of it in one mesh.
## No class name (the live-code rule): load("res://scripts/world/looks/minoan_palace_station_look.gd").
## Its frame: x across its front, y up, the mouth facing -z; the origin in the hall's middle (its floor FLOOR down).

## As ECurve quad cages (station_ec.gd - track S2, always): the column, the lamp, the stairs and Morpheas's whole
## build recorded as quads (build's "ecm": body, part:stairs, part:columns, part:lamps); the plan the same data.
const SEC := preload("res://scripts/world/models/station_ec.gd")
const DRESS := preload("res://scripts/world/looks/palace_dress.gd")   # (the detail over its masses)
const VERSION := 6             # (a station built from an older one rebuilds itself - CosmosStation.palace_stale)
# The hall
const HALL_W := 2400.0         # m inside, across
const HALL_D := 2700.0         # front to back
const HALL_H := 600.0          # floor to ceiling
const FLOOR := -240.0          # its floor's top
const WALL := 80.0             # the walls' thickness
const SLAB := 60.0             # the floor's
const APRON := 160.0           # m the floor reaches out in front of the mouth
const MOUTH_W := 2000.0        # the mouth: two thirds of the front's width
const MOUTH_H := 460.0         # floor to lintel: the bastions' height without their crowns
# The bastions (truncated pyramids): half their foot, half their top, foot to top
const TOWER_X := 1420.0
const TOWER_FOOT := 220.0
const TOWER_HEAD := 140.0
const TOWER_Y := Vector2(-420.0, 450.0)
# The pads (m across) and their lines
const PAD_S := 60.0            # fighters, shuttles, small traders (reach up to ~30 m)
const PAD_M := 130.0           # freighters (~110 m)
const PAD_L := 230.0           # the haulers (~200 m) - CosmosStation.PAD_LARGE
const LINE := [["s", 3], ["s", 3], ["m", 2], ["m", 2], ["l", 1], ["l", 1]]   # each line's platforms from the front: [size, pads]
const LINE_FRONT := 700.0      # m in from the mouth: the forecourt before the lines start
const BAY_GAP := 6.0           # between platforms (their bays' end walls back to back)
const SPINE_W := 100.0         # the spine down the hall's middle (its core)
const ROOMS := 40.0            # a port's rooms out past its platform (CosmosStation.PORT_ROOMS)
const BAY_H := 33.6            # a port's hall wall's height (HangarLook.HALL_H): the bays' terraces over it
const STOREY := 46.0           # a gallery's columns
# The lanes: heights over the floor, how far out the gates are
const IN_ALT := 250.0
const OUT_ALT := 360.0
const GATE_OUT := 380.0
const LANE_X := Vector2(80.0, 700.0)   # the lanes' gates across the mouth (each half: from, to)
const COL_K := 0.075           # a column's top radius / its height (Minoan: stout, wider at the top)
const COL_FOOT := 0.75         # its foot's radius / its top's
const COL_SIDES := 12          # the sides round its shaft

const HW := HALL_W * 0.5
const HD := HALL_D * 0.5
const OX := HW + WALL          # the outer faces
const OZ := HD + WALL
const TOP := FLOOR + HALL_H    # the ceiling
const ROOF := TOP + 50.0       # the roof's top
const MW := MOUTH_W * 0.5
const MTOP := FLOOR + MOUTH_H

# EmpireKit's zones (its enum: MAIN, ACCENT, IRON, STEEL, LAMP, SCREEN, ROUNDEL, BANNER, LEATHER, CLOTH, LEAVES,
# HAZARD, FRIEZE, GOLD, ACCENT2, WOOD)
const Z_MAIN := 0
const Z_RED := 1
const Z_IRON := 2
const Z_STEEL := 3
const Z_LAMP := 4
const Z_ROUNDEL := 6
const Z_LEAVES := 10
const Z_FRIEZE := 12
const Z_GOLD := 13
const Z_TEAL := 14


## The plan: plain arrays (any thread).
class Plan:
	var parts: Array = []      # [kind (0 box, 1 cylinder, 2 ball), size (a cylinder's: top r, height, foot r), Transform3D, look, sides, phase, solid?]
	var dress: Array = []      # [call, args]: EmpireKit.Mesher's (drawn only)
	var columns: Array = []    # Transform3D: column_mesh() placed, scaled by its height
	var lamps := {"own": [], "green": [], "red": [], "white": [], "blue": []}   # [at, size]
	var platforms: Array = []  # {centre, yaw, pd, pw, big, holes}
	var pads: Array = []       # {at, size, yaw, platform, along, gate, inside, gate_out, clear, lift}
	var guns: Array = []       # [at, yaw]
	var lights: Array = []     # [at, range, energy]
	var reach := 2700.0
	var rng := RandomNumberGenerator.new()

	func box(size: Vector3, at: Vector3, look: String, yaw := 0.0, solid := true) -> void:
		parts.append([0, size, Transform3D(Basis(Vector3.UP, yaw), at), look, 0, 0.0, solid])

	## A cylinder standing (or as `b` turns it), its middle `at`.
	func cyl(top: float, foot: float, h: float, at: Vector3, look: String, sides := 16, phase := 0.0, solid := true, b := Basis.IDENTITY) -> void:
		parts.append([1, Vector3(top, h, foot), Transform3D(b, at), look, sides, phase, solid])

	## A truncated pyramid (a battered bastion): half its foot `f`, half its top `t`, from y0 to y1 - drawn; solid as
	## a box its middle's size.
	func frustum(c: Vector3, f: float, t: float, y0: float, y1: float, look: String) -> void:
		cyl(t * sqrt(2.0), f * sqrt(2.0), y1 - y0, Vector3(c.x, (y0 + y1) * 0.5, c.z), look, 4, PI * 0.25, false)
		box(Vector3(f + t, y1 - y0, f + t), Vector3(c.x, (y0 + y1) * 0.5, c.z), "ghost")

	func ball(r: float, at: Vector3, look: String) -> void:
		parts.append([2, Vector3(r, r, r), Transform3D(Basis.IDENTITY, at), look, 0, 0.0, false])

	func d(call: String, args: Array) -> void:
		dress.append([call, args])

	func dbox(size: Vector3, at: Vector3, zone: int, yaw := 0.0) -> void:
		dress.append(["boxat", [size, at, zone, yaw]])

	## Lamps of `tone` (EmpireKit.LAMP_*) from here on, drawn ones.
	func tone(t: float) -> void:
		dress.append(["set", ["tone", t]])

	func lamp(key: String, at: Vector3, size := 3.0) -> void:
		(lamps[key] as Array).append([at, size])

	## A column `h` tall standing at `foot` (solid: a ghost cylinder its size).
	func column(foot: Vector3, h: float, solid := false) -> void:
		columns.append(Transform3D(Basis().scaled(Vector3.ONE * h), foot))
		if solid:
			cyl(h * COL_K, h * COL_K * COL_FOOT, h, foot + Vector3(0, h * 0.5, 0), "ghost", 12)

	## Horns of consecration (gold) standing on `foot`, facing `n`, `w` wide.
	func horns(foot: Vector3, n: Vector3, w: float) -> void:
		var h := w * 0.9
		var pts := PackedVector2Array([Vector2(-0.5, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 0.22), Vector2(0.44, 0.3), Vector2(0.5, 0.62),
			Vector2(0.56, 1.0), Vector2(0.38, 0.78), Vector2(0.26, 0.4), Vector2(0.12, 0.3), Vector2(-0.12, 0.3), Vector2(-0.26, 0.4),
			Vector2(-0.38, 0.78), Vector2(-0.56, 1.0), Vector2(-0.5, 0.62), Vector2(-0.44, 0.3), Vector2(-0.5, 0.22)])
		var sc := PackedVector2Array()
		for p in pts:
			sc.append(Vector2(p.x * w, p.y * h))
		var tan := Vector3.UP.cross(n).normalized()
		d("slab", [sc, Transform3D(Basis(tan, n, Vector3.UP), foot), w * 0.12, Z_GOLD, Z_GOLD])


## The station laid out by `seed` (params: none yet - the look's own numbers).
static func plan(seed: int, _params: Dictionary = {}) -> Plan:
	var P := Plan.new()
	P.rng.seed = seed
	var sec: Array = []   # ([name, parts' end, dress's end]: each section's - the cages' layers, SEC; its meta "sections")
	_shell(P)
	sec.append(["shell", P.parts.size(), P.dress.size()])
	_front(P)
	sec.append(["front", P.parts.size(), P.dress.size()])
	_bastions(P)
	sec.append(["bastions", P.parts.size(), P.dress.size()])
	_underside(P)
	sec.append(["underside", P.parts.size(), P.dress.size()])
	_outside(P)
	sec.append(["outside", P.parts.size(), P.dress.size()])
	_hall(P)
	sec.append(["hall", P.parts.size(), P.dress.size()])
	_lines(P)
	sec.append(["bays", P.parts.size(), P.dress.size()])
	_lanes(P)
	sec.append(["lanes", P.parts.size(), P.dress.size()])
	_roof(P)
	sec.append(["roof", P.parts.size(), P.dress.size()])
	# (what's drawn, a section one op: ten thousand calls copied one by one were 26 ms of the main thread's)
	var runs: Array = []
	var from := 0
	for q: Array in sec:
		runs.append(["run", [P.dress.slice(from, int(q[2]))]])
		from = int(q[2])
		q[2] = runs.size()
	P.dress = runs
	P.set_meta("sections", sec)
	return P


# --- The shell: the floor, the walls, the roof, the front round the mouth ---------------------------------------

static func _shell(P: Plan) -> void:
	P.box(Vector3(OX * 2.0, SLAB, OZ * 2.0), Vector3(0, FLOOR - SLAB * 0.5, 0), "hull")
	P.box(Vector3(OX * 2.0, SLAB, APRON), Vector3(0, FLOOR - SLAB * 0.5, -OZ - APRON * 0.5), "hull")
	for s: float in [-1.0, 1.0]:
		P.box(Vector3(WALL, HALL_H, OZ * 2.0), Vector3(s * (HW + WALL * 0.5), FLOOR + HALL_H * 0.5, 0), "hull")
		P.box(Vector3(HW - MW, HALL_H, WALL), Vector3(s * (MW + HW) * 0.5, FLOOR + HALL_H * 0.5, -HD - WALL * 0.5), "hull")   # (the piers)
	P.box(Vector3(HW * 2.0, HALL_H, WALL), Vector3(0, FLOOR + HALL_H * 0.5, HD + WALL * 0.5), "hull")
	P.box(Vector3(MOUTH_W, TOP - MTOP, WALL), Vector3(0, (MTOP + TOP) * 0.5, -HD - WALL * 0.5), "hull")   # (the lintel's wall)
	P.box(Vector3(OX * 2.0, ROOF - TOP, OZ * 2.0), Vector3(0, (TOP + ROOF) * 0.5, 0), "hull")
	# (the floor polished dark - the hall's and the apron's - over the slab: its faces under it hidden)
	P.dbox(Vector3(HALL_W, 0.06, HALL_D + WALL + APRON), Vector3(0, FLOOR + 0.03, -(WALL + APRON) * 0.5), Z_IRON)


# --- The front: the colossal columns, the architrave, the frieze band, the roundel; lamps round the mouth --------

static func _front(P: Plan) -> void:
	var az := -OZ - 55.0            # (the architrave's and the columns' middle)
	var fr := Vector3(0, 0, -1)
	P.box(Vector3(2540.0, 36.0, 110.0), Vector3(0, MTOP + 18.0, az), "dark")
	P.dbox(Vector3(2544.0, 3.0, 112.0), Vector3(0, MTOP + 1.5, az), Z_GOLD)
	P.dbox(Vector3(2544.0, 3.0, 112.0), Vector3(0, MTOP + 34.5, az), Z_GOLD)
	var k := -31
	while k <= 31:   # (the beams' ends under the band, red and black)
		P.dbox(Vector3(16.0, 22.0, 9.0), Vector3(k * 40.0, MTOP + 18.0, az - 58.0), Z_RED if k % 2 else Z_GOLD)
		k += 1
	# The band over it: cream, the wave frieze left and right of the gable, red lines and gold rails along it.
	var by := MTOP + 36.0 + 70.0
	P.box(Vector3(2580.0, 140.0, 60.0), Vector3(0, by, -OZ - 30.0), "hull")
	var fz := -OZ - 60.5
	for s: float in [-1.0, 1.0]:
		P.d("panel", [Vector3(s * 650.0, by, fz), Vector3(370.0, 0, 0), Vector3(0, -36.0, 0), Z_FRIEZE, fr, 10.0 / 40.0])
		for y: float in [by - 48.0, by + 48.0]:
			P.dbox(Vector3(740.0, 8.0, 4.0), Vector3(s * 650.0, y, fz - 0.6), Z_RED)
			P.dbox(Vector3(740.0, 3.0, 7.0), Vector3(s * 650.0, y + signf(y - by) * 8.0, fz - 0.6), Z_GOLD)
		# (its end blocks over the columns: stone, a gold cap, horns on them)
		P.box(Vector3(230.0, 176.0, 84.0), Vector3(s * 1110.0, by + 8.0, -OZ - 72.0), "hull")
		P.dbox(Vector3(240.0, 8.0, 92.0), Vector3(s * 1110.0, by + 92.0, -OZ - 72.0), Z_GOLD)
		P.dbox(Vector3(240.0, 8.0, 92.0), Vector3(s * 1110.0, by - 70.0, -OZ - 72.0), Z_GOLD)
		P.dbox(Vector3(236.0, 12.0, 88.0), Vector3(s * 1110.0, by + 66.0, -OZ - 72.0), Z_RED)
		P.d("panel", [Vector3(s * 1110.0, by, -OZ - 114.6), Vector3(100.0, 0, 0), Vector3(0, -36.0, 0), Z_FRIEZE, fr, 3.0 / 40.0])
		P.horns(Vector3(s * 1110.0, by + 96.0, -OZ - 72.0), fr, 120.0)
	DRESS.gable(P, Vector3(0, by, fz), 104.0)
	P.box(Vector3(560.0, 236.0, 36.0), Vector3(0, by + 14.0, fz - 18.0), "ghost")
	P.box(Vector3(2600.0, 12.0, 90.0), Vector3(0, by + 76.0, -OZ - 25.0), "hull")   # (the cornice)
	P.dbox(Vector3(2602.0, 4.0, 92.0), Vector3(0, by + 76.0, -OZ - 25.0), Z_GOLD)
	# The colossal columns, in pairs either side of the mouth: on the apron, under the architrave - each on a stepped
	# plinth, gold hoops round its foot and its neck, light at its foot.
	for s: float in [-1.0, 1.0]:
		P.dbox(Vector3(214.0, 10.0, 104.0), Vector3(s * 1110.0, FLOOR + 5.0, az), Z_MAIN)
		P.dbox(Vector3(217.0, 2.5, 107.0), Vector3(s * 1110.0, FLOOR + 9.0, az), Z_GOLD)
		for x: float in [1060.0, 1160.0]:
			var f := Vector3(s * x, FLOOR, az)
			var h := MTOP - FLOOR
			P.column(f, h, true)
			P.dbox(Vector3(90.0, 12.0, 90.0), f + Vector3(0, 16.0, 0), Z_IRON)
			for y: Array in [[0.05, 1.2, 7.0], [0.072, 1.12, 4.0], [0.765, 1.05, 5.0], [0.788, 1.06, 5.0]]:
				var r := h * COL_K * lerpf(COL_FOOT, 1.0, float(y[0])) * float(y[1])
				P.d("cyl", [f + Vector3(0, h * float(y[0]), 0), f + Vector3(0, h * float(y[0]) + float(y[2]), 0), r, r, Z_GOLD, 16, true])
		# (the piers' faces behind them: stone panels, tall windows, a banner; the jambs' ribs and light)
		for q in 3:
			DRESS.windows(P, Vector3(s * (1040.0 + q * 70.0), FLOOR + 230.0, -OZ - 1.0), Vector3(18.0, 0, 0), Vector3(0, -170.0, 0), fr, DRESS.TALL)
			P.dbox(Vector3(14.0, MOUTH_H, 12.0), Vector3(s * (1006.0 + q * 70.0), FLOOR + MOUTH_H * 0.5, -OZ - 5.0), Z_MAIN)
		P.dbox(Vector3(1.6, MOUTH_H - 30.0, 60.0), Vector3(s * (MW - 0.6), FLOOR + MOUTH_H * 0.5, -HD - WALL * 0.5), Z_RED)
		P.dbox(Vector3(2.4, MOUTH_H, 8.0), Vector3(s * (MW - 1.0), FLOOR + MOUTH_H * 0.5, -OZ + 6.0), Z_GOLD)
		P.dbox(Vector3(2.4, MOUTH_H, 8.0), Vector3(s * (MW - 1.0), FLOOR + MOUTH_H * 0.5, -HD - 6.0), Z_GOLD)
		# (the apron's ends: a low bastion's block at each, a rail along its edge)
		P.dbox(Vector3(180.0, 26.0, 40.0), Vector3(s * 1110.0, FLOOR - 13.0, -OZ - APRON - 16.0), Z_STEEL)
	# The apron's edge: dark plate, windows along it, gold lips.
	DRESS.windows(P, Vector3(0, FLOOR - 34.0, -OZ - APRON - 0.8), Vector3(OX, 0, 0), Vector3(0, -13.0, 0), fr, DRESS.WARM)
	P.dbox(Vector3(OX * 2.0, 4.0, 5.0), Vector3(0, FLOOR - 9.0, -OZ - APRON - 1.5), Z_GOLD)
	P.dbox(Vector3(OX * 2.0, 10.0, 8.0), Vector3(0, FLOOR - 55.0, -OZ - APRON - 2.0), Z_STEEL)
	# Lamps round the mouth: along the architrave's foot, up the piers, along the apron's edge.
	var x := -MW + 12.0
	while x < MW:
		P.lamp("own", Vector3(x, MTOP - 2.0, az - 56.0), 3.5)
		P.lamp("white", Vector3(x, FLOOR + 1.0, -OZ - APRON + 2.0), 3.0)
		x += 25.0
	for s: float in [-1.0, 1.0]:
		var y := FLOOR + 10.0
		while y < MTOP:
			P.lamp("own", Vector3(s * (MW - 2.0), y, -OZ - 2.0), 3.5)
			y += 25.0
	P.tone(EmpireKit.LAMP_OWN)
	P.dbox(Vector3(MOUTH_W, 1.2, 2.0), Vector3(0, MTOP - 1.0, -HD + 1.0), Z_LAMP)   # (a line of light along the lintel's inner edge)


# --- The bastions: the two great ones on the front, smaller ones down the flanks and at the back corners --------

static func _bastions(P: Plan) -> void:
	for s: float in [-1.0, 1.0]:
		_bastion(P, Vector3(s * TOWER_X, 0, -OZ), TOWER_FOOT, TOWER_HEAD, TOWER_Y.x, TOWER_Y.y, s, 2)
		for z: float in [-420.0, 480.0]:
			_bastion(P, Vector3(s * (HW + 150.0), 0, z), 140.0, 95.0, -360.0, ROOF + 40.0, s, 1)
		_bastion(P, Vector3(s * 1340.0, 0, HD + 190.0), 180.0, 120.0, -400.0, ROOF + 30.0, s, 1)


## A battered bastion at `c` (x, z): solid as its boxes (half `f` at its foot, `t` at its top, its crown's stage), its skin
## DRESS.bastion's; its guns on the crown, masts and beacons at its corners, horns.
static func _bastion(P: Plan, c: Vector3, f: float, t: float, y0: float, y1: float, side: float, guns: int) -> void:
	P.box(Vector3(f + t, y1 - y0, f + t), Vector3(c.x, (y0 + y1) * 0.5, c.z), "ghost")
	var st := t * 0.72
	P.box(Vector3(st * 2.0, 90.0, st * 2.0), Vector3(c.x, y1 + 45.0, c.z), "ghost")
	var faces := [Vector3(0, 0, -1), Vector3(side, 0, 0), Vector3(0, 0, 1)]
	if absf(c.x) == TOWER_X:
		faces = [Vector3(0, 0, -1), Vector3(side, 0, 0)]
	DRESS.bastion(P, c, f, t, y0, y1, faces)
	if guns == 2:
		P.guns.append([Vector3(c.x - st * 0.45, y1 + 90.0, c.z - st * 0.3), PI])
		P.guns.append([Vector3(c.x + st * 0.45, y1 + 90.0, c.z - st * 0.3), PI])
	else:
		P.guns.append([Vector3(c.x, y1 + 90.0, c.z), PI if c.z < 0.0 else 0.0])
	for k in 4:
		var q := Vector3(c.x + (st - 14.0) * (1.0 if k & 1 else -1.0), y1 + 90.0, c.z + (st - 14.0) * (1.0 if k & 2 else -1.0))
		var sh := 70.0 + 50.0 * float(posmod(k + int(c.x), 2))
		P.cyl(0.6, 3.5, sh, q + Vector3(0, sh * 0.5, 0), "dark", 6)
		P.lamp("white" if k % 2 == 0 else "red", q + Vector3(0, sh + 2.0, 0), 5.0)
	P.horns(Vector3(c.x, y1 + 90.0, c.z + (st - 16.0 if c.z < 0.0 else -st + 16.0)), Vector3(0, 0, -1.0 if c.z < 0.0 else 1.0), st * 0.8)


# --- Underneath: the stepped hull to its keel, small spires and lamps hanging from it -----------------------------

static func _underside(P: Plan) -> void:
	var y := FLOOR - SLAB
	for t: Array in [[OX - 30.0, OZ - 30.0, 70.0], [960.0, 1120.0, 80.0], [660.0, 780.0, 80.0]]:   # (solid: its steps; drawn: the faceted hull)
		P.box(Vector3(t[0] * 2.0, t[2], t[1] * 2.0), Vector3(0, y - float(t[2]) * 0.5, 0), "ghost")
		y -= float(t[2])
	DRESS.keel(P, FLOOR - SLAB, OX, OZ)
	y = FLOOR - SLAB - 282.0
	# The keel: an eight-sided cone in steps, windows round it, its spike, its beacon.
	P.box(Vector3(560.0, 290.0, 560.0), Vector3(0, y - 95.0, 0), "ghost")
	for k: Array in [[Z_STEEL, [[-4.0, 548.0], [14.0, 566.0], [34.0, 540.0]]], [Z_MAIN, [[34.0, 506.0], [58.0, 497.0], [84.0, 462.0], [106.0, 406.0], [120.0, 340.0]]],
			[Z_IRON, [[120.0, 340.0], [160.0, 330.0]]], [Z_RED, [[158.0, 340.0], [168.0, 351.0], [178.0, 336.0]]],
			[Z_MAIN, [[176.0, 322.0], [200.0, 312.0], [226.0, 276.0], [250.0, 218.0], [270.0, 140.0]]]]:   # (a turned bowl in stages)
		DRESS.body(P, Vector3.ZERO, (k[1] as Array).map(func(q: Array) -> Array: return [y - float(q[0]), q[1]]), k[0], 0.0, [true, true], 2.0, 36)
	P.tone(EmpireKit.LAMP_BLUE)
	P.d("cyl", [Vector3(0, y - 136.0, 0), Vector3(0, y - 144.0, 0), 338.0, 336.0, Z_LAMP, 36, false])
	P.cyl(110.0, 90.0, 40.0, Vector3(0, y - 290.0, 0), "dark", 24)
	P.d("cyl", [Vector3(0, y - 284.0, 0), Vector3(0, y - 290.0, 0), 112.0, 111.0, Z_LAMP, 24, false])
	DRESS.body(P, Vector3.ZERO, [[y - 308.0, 84.0], [y - 330.0, 82.0], [y - 370.0, 56.0], [y - 430.0, 30.0], [y - 510.0, 14.0], [y - 590.0, 5.0]], Z_STEEL, 0.0, [true, true], 2.0, 20)
	P.box(Vector3(90.0, 280.0, 90.0), Vector3(0, y - 450.0, 0), "ghost")
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * k
		P.cyl(8.0, 1.0, 190.0, Vector3(cos(a) * 130.0, y - 355.0, sin(a) * 130.0), "dark", 6)
		P.lamp("blue", Vector3(cos(a) * 130.0, y - 453.0, sin(a) * 130.0), 5.0)
	P.ball(12.0, Vector3(0, y - 600.0, 0), "glow")


# --- The outer walls: bands, the frieze, rows of windows between dark posts, teal strips along the foot -----------

static func _outside(P: Plan) -> void:
	for s: float in [-1.0, 1.0]:   # (the bastions' places along each wall left out: `u` runs along UP x n)
		var skip: Array = []
		for z: Array in [[-OZ, 240.0], [-420.0, 125.0], [480.0, 125.0], [HD + 190.0, 170.0]]:
			var u := -s * float(z[0])
			skip.append(Vector2(u - float(z[1]), u + float(z[1])))
		DRESS.flank(P, Vector3(s * OX, 0, 0), Vector3(s, 0, 0), OZ * 2.0, FLOOR, TOP, skip)
	DRESS.flank(P, Vector3(0, 0, OZ), Vector3(0, 0, 1), OX * 2.0, FLOOR, TOP, [Vector2(-OX - 9.0, -1160.0), Vector2(1160.0, OX + 9.0), Vector2(-190.0, 190.0)])
	# The back wall's great roundel, on a stone panel of its own.
	P.box(Vector3(400.0, 420.0, 26.0), Vector3(0, 60.0, OZ + 13.0), "hull")
	P.dbox(Vector3(410.0, 8.0, 30.0), Vector3(0, 270.0, OZ + 14.0), Z_GOLD)
	P.dbox(Vector3(410.0, 8.0, 30.0), Vector3(0, -150.0, OZ + 14.0), Z_GOLD)
	P.d("cyl", [Vector3(0, 60.0, OZ + 26.0), Vector3(0, 60.0, OZ + 31.0), 152.0, 149.0, Z_GOLD, 48, true])
	P.d("disc", [Vector3(0, 60.0, OZ + 31.6), Vector3(0, 0, 1), Vector3.UP, 138.0, Z_ROUNDEL, 64])


# --- The hall: its ceiling's lamps and coffers, the back wall's portal and roundel, the walls over the galleries --

static func _hall(P: Plan) -> void:
	P.tone(EmpireKit.LAMP_OWN)
	for x: float in [-HW + 260.0, -330.0, 330.0, HW - 260.0]:   # (a line of light over each line of pads)
		P.dbox(Vector3(16.0, 2.0, HALL_D - 200.0), Vector3(x, TOP - 3.0, 100.0), Z_LAMP)
	DRESS.hall(P, HW, HD, FLOOR, TOP)
	# The back wall: a portal - the throne hall's front - its columns, the great roundel over it.
	var bz := HD - 30.0
	P.box(Vector3(440.0, 180.0, 60.0), Vector3(0, FLOOR + 90.0, bz), "hull")
	P.box(Vector3(470.0, 14.0, 74.0), Vector3(0, FLOOR + 187.0, bz - 4.0), "paint")
	P.dbox(Vector3(160.0, 120.0, 2.0), Vector3(0, FLOOR + 60.0, bz - 31.0), Z_IRON)
	P.tone(EmpireKit.LAMP_OWN)
	P.dbox(Vector3(150.0, 4.0, 2.4), Vector3(0, FLOOR + 118.0, bz - 31.2), Z_LAMP)
	for k in 6:
		P.column(Vector3(-200.0 + k * 80.0, FLOOR, bz - 60.0), 180.0, true)
	P.box(Vector3(470.0, 12.0, 70.0), Vector3(0, FLOOR + 186.0, bz - 50.0), "dark")
	P.horns(Vector3(0, FLOOR + 194.0, bz - 40.0), Vector3(0, 0, -1), 110.0)
	P.d("cyl", [Vector3(0, FLOOR + 380.0, HD - 0.2), Vector3(0, FLOOR + 380.0, HD - 2.0), 150.0, 150.0, Z_RED, 48, true])
	P.d("disc", [Vector3(0, FLOOR + 380.0, HD - 2.2), Vector3(0, 0, -1), Vector3.UP, 136.0, Z_ROUNDEL, 64])
	# Its lights: warm, high over the lines.
	for x: float in [-650.0, 650.0]:
		for zz: float in [-700.0, 150.0, 950.0]:
			P.lights.append([Vector3(x, FLOOR + 320.0, zz), 1300.0, 3.4])
	P.lights.append([Vector3(0, FLOOR + 260.0, -HD + 200.0), 900.0, 2.6])


# --- The lines of pads: their platforms (ports), bays, galleries; the spine down the middle -----------------------

static func _lines(P: Plan) -> void:
	# [the way to its bays (+1: +x), the bays' back (x)]
	var lines := [[-1.0, -HW], [1.0, -SPINE_W * 0.5], [-1.0, SPINE_W * 0.5], [1.0, HW]]
	var z_front := -HD + LINE_FRONT
	var z_back := z_front
	var id := 1
	for li in lines.size():
		var o: float = lines[li][0]
		var face: float = lines[li][1]
		var yaw := 0.0 if o > 0.0 else PI
		var b := Basis(Vector3.UP, yaw)
		var z0 := z_front
		for e in LINE:
			var size: float = {"s": PAD_S, "m": PAD_M, "l": PAD_L}[e[0]]
			var n: int = e[1]
			var gap := {"s": 16.0, "m": 24.0, "l": 0.0}[e[0]] as float
			var pd := size + (60.0 if e[0] == "l" else 70.0)
			var pw := n * size + (n - 1) * gap + 60.0
			var H := pd * 0.5
			var W := pw * 0.5
			var centre := Vector3(face - o * (H + ROOMS), FLOOR + 0.1 - 12.4, z0 + W)
			var holes: Array = []
			for j in n:
				holes.append([(j - (n - 1) * 0.5) * (size + gap) * signf(b.z.z), size])
			var pi := P.platforms.size()
			P.platforms.append({"centre": centre, "yaw": yaw, "pd": pd, "pw": pw, "big": e[0] == "l", "holes": holes})
			for h in holes:
				var at: Vector3 = centre + b.z * float(h[0]) + Vector3(0, 12.4, 0)
				var gx := clampf(at.x * 0.45, -LANE_X.y, -LANE_X.x)
				var ox := clampf(at.x * 0.45, LANE_X.x, LANE_X.y)
				P.pads.append({"id": id, "at": at, "size": size, "yaw": yaw, "platform": pi, "along": float(h[0]),
					"gate": Vector3(gx, FLOOR + IN_ALT, -OZ - GATE_OUT), "inside": Vector3(at.x, FLOOR + IN_ALT, at.z),
					"gate_out": Vector3(ox, FLOOR + OUT_ALT, -OZ - GATE_OUT), "clear": FLOOR + OUT_ALT - at.y, "lift": 0.0})
				id += 1
			_bay(P, centre, b, H, W, li == 0 or li == 3)
			z0 += pw + BAY_GAP
		z_back = maxf(z_back, z0)
		# (a line of light on the floor along its pads' open side, chevrons at its front)
		P.tone(EmpireKit.LAMP_OWN)
		var lx := face - o * (ROOMS + 2.0 * PAD_L * 0.5 + 40.0)
		P.dbox(Vector3(2.0, 0.05, z0 - z_front), Vector3(lx, FLOOR + 0.085, (z0 + z_front) * 0.5), Z_LAMP)
	# The spine: its core between the two middle lines, a roof garden on it, its front - a propylon - to the mouth.
	var len := z_back - z_front
	var mz := (z_front + z_back) * 0.5
	P.box(Vector3(SPINE_W, 120.0, len), Vector3(0, FLOOR + 60.0, mz), "hull")
	P.box(Vector3(SPINE_W + 8.0, 6.0, len + 8.0), Vector3(0, FLOOR + 123.0, mz), "trim")
	P.dbox(Vector3(SPINE_W - 16.0, 1.5, len - 30.0), Vector3(0, FLOOR + 126.75, mz), Z_LEAVES)
	var z := z_front + 40.0
	while z < z_back - 30.0:
		P.d("cyl", [Vector3(-26.0, FLOOR + 126.0, z), Vector3(-26.0, FLOOR + 152.0, z), 4.0, 0.3, Z_LEAVES, 6, true])
		P.d("cyl", [Vector3(26.0, FLOOR + 126.0, z), Vector3(26.0, FLOOR + 152.0, z), 4.0, 0.3, Z_LEAVES, 6, true])
		z += 60.0
	z = z_front + 120.0
	while z < z_back:
		P.horns(Vector3(-SPINE_W * 0.5 + 6.0, FLOOR + 126.0, z), Vector3(-1, 0, 0), 22.0)
		P.horns(Vector3(SPINE_W * 0.5 - 6.0, FLOOR + 126.0, z), Vector3(1, 0, 0), 22.0)
		z += 240.0
	var fz := z_front - 4.0
	P.box(Vector3(SPINE_W + 80.0, 130.0, 12.0), Vector3(0, FLOOR + 65.0, fz - 6.0), "hull")
	P.d("cyl", [Vector3(0, FLOOR + 80.0, fz - 12.2), Vector3(0, FLOOR + 80.0, fz - 13.5), 32.0, 32.0, Z_RED, 40, true])
	P.d("disc", [Vector3(0, FLOOR + 80.0, fz - 13.7), Vector3(0, 0, -1), Vector3.UP, 28.0, Z_ROUNDEL, 48])
	P.horns(Vector3(0, FLOOR + 130.0, fz - 6.0), Vector3(0, 0, -1), 60.0)
	for k in 4:
		P.column(Vector3(-60.0 + k * 40.0, FLOOR, fz - 30.0), 100.0, true)
	P.box(Vector3(180.0, 8.0, 30.0), Vector3(0, FLOOR + 104.0, fz - 25.0), "paint")
	# (the floor's guide lines from the mouth into the aisles, gold)
	for x: float in [-HW * 0.5 - 40.0, HW * 0.5 + 40.0]:
		P.dbox(Vector3(6.0, 0.05, HALL_D - 200.0), Vector3(x, FLOOR + 0.085, 0), Z_LAMP)


## A platform's bay in the wall behind its pads (its port's rooms go there: CosmosHangar - its hall wall at H + 2,
## its rooms to H + ROOMS): its end walls, a terrace over it at the port's hall wall's top, and over that the
## galleries - colonnades of red columns carrying balconies (two storeys on the side walls, one on the spine).
## `b` the port's frame (x out to the bay), its floor at the hall's.
static func _bay(P: Plan, centre: Vector3, b: Basis, H: float, W: float, tall: bool) -> void:
	var o := Vector3(centre.x, FLOOR + 0.1, centre.z)
	var put := func(size: Vector3, l: Vector3, look: String, solid := true) -> void:
		P.parts.append([0, size, Transform3D(b, o + b * Vector3(l.x, 0, l.z) + Vector3(0, l.y, 0)), look, 0, 0.0, solid])
	var xa := H + 2.0
	var xr := H + ROOMS
	var depth := xr - xa + 4.0
	var mid := (xa - 4.0 + xr) * 0.5
	for sz: float in [-1.0, 1.0]:
		put.call(Vector3(depth, BAY_H, 3.0), Vector3(mid, BAY_H * 0.5, sz * (W + 1.5)), "hull")
	put.call(Vector3(depth, 4.0, W * 2.0 + 6.0), Vector3(mid, BAY_H + 2.0, 0), "hull")
	put.call(Vector3(1.0, 1.4, W * 2.0 + 6.0), Vector3(xa - 4.0, BAY_H + 5.0, 0), "trim")
	var storeys := 2 if tall else 1
	var y := BAY_H + 4.0
	for k in storeys:
		var cx := xa - 1.0 + k * 6.0
		var n := maxi(2, int((W * 2.0) / 24.0))
		for j in n + 1:
			var zz := -W + (W * 2.0) * j / n
			P.column(o + b * Vector3(cx, 0, zz) + Vector3(0, y, 0), STOREY)
			P.lamp("own", o + b * Vector3(cx - 4.0, 0, zz + W / n) + Vector3(0, y + STOREY - 2.0, 0), 2.2)
		put.call(Vector3(5.0, STOREY, W * 2.0), Vector3(cx, y + STOREY * 0.5, 0), "ghost")
		var sd := xr - cx + 5.0
		put.call(Vector3(sd, 4.0, W * 2.0 + 6.0), Vector3(cx - 5.0 + sd * 0.5, y + STOREY + 2.0, 0), "paint")
		var rail := o + b * Vector3(cx - 4.0, 0, 0) + Vector3(0, y + STOREY + 5.0, 0)
		P.d("box", [Vector3(0.6, 1.2, W * 2.0), Transform3D(b, rail), Z_GOLD])
		P.tone(EmpireKit.LAMP_OWN)
		P.d("box", [Vector3(0.3, 2.5, W * 2.0 - 4.0), Transform3D(b, o + b * Vector3(xr - 0.4, 0, 0) + Vector3(0, y + STOREY * 0.5, 0)), Z_LAMP])
		y += STOREY + 4.0
	if not tall:
		for j in int(W / 60.0) + 1:
			var zz := -W + 30.0 + j * 120.0
			if zz < W - 20.0:
				P.horns(o + b * Vector3(xa + 4.0, 0, zz) + Vector3(0, y, 0), -b.x, 16.0)


# --- On foot: the hall's floor, the galleries' decks, the stairs up to them ----------------------------------------

const WALKS_V := 1             # (walks / stairs changed: raise it - the live palaces ask for them again)
const TREAD := 0.8              # m a stair's step deep (its rise STEP_UP: the walker's easy step)
const STEP_UP := 0.4
const STAIR_W := 6.0


## The lines (as `_lines` lays them out): [the way to its bays (+1 +x), the bays' back (x), two storeys of galleries].
static func _line_defs() -> Array:
	return [[-1.0, -HW, true], [1.0, -SPINE_W * 0.5, false], [-1.0, SPINE_W * 0.5, false], [1.0, HW, true]]


## A line's length front to back, its bays and their gaps (the last gap included - z_front + this is its z0 at the end).
static func _line_len() -> float:
	var t := 0.0
	for e in LINE:
		var size: float = {"s": PAD_S, "m": PAD_M, "l": PAD_L}[e[0]]
		var n: int = e[1]
		var gap := {"s": 16.0, "m": 24.0, "l": 0.0}[e[0]] as float
		t += n * size + (n - 1) * gap + 60.0 + BAY_GAP
	return t


## The stairs: [x0, z0, x1, z1, y at z0, y at z1] (station space) - up to the first gallery at each line's end (the side
## lines' at their front, out in the forecourt; the spine's at their back), and up to the second on the side walls.
static func stairs() -> Array:
	var out: Array = []
	var f := FLOOR + 0.1
	var z_front := -HD + LINE_FRONT
	var z_end := z_front + _line_len() - BAY_GAP
	var d1 := f + BAY_H + 4.0
	var d2 := d1 + STOREY + 4.0
	for l: Array in _line_defs():
		var o: float = l[0]
		var face: float = l[1]
		var xs := func(k0: float, k1: float) -> Array:
			var a := face - o * k0
			var b := face - o * k1
			return [minf(a, b), maxf(a, b)]
		var L1 := (d1 - f) / STEP_UP * TREAD
		if bool(l[2]):
			var x1: Array = xs.call(34.0, 34.0 - STAIR_W)
			out.append([x1[0], z_front - 3.0 - L1, x1[1], z_front - 3.0, f, d1])
			var L2 := (d2 - f) / STEP_UP * TREAD
			var x2: Array = xs.call(4.0 + STAIR_W, 4.0)
			out.append([x2[0], z_front - 3.0 - L2, x2[1], z_front - 3.0, f, d2])
		else:
			var x1: Array = xs.call(34.0, 34.0 - STAIR_W)
			out.append([x1[0], z_end + 3.0, x1[1], z_end + 3.0 + L1, d1, f])
	return out


## Where you can stand: [x0, z0, x1, z1, y at z0, y at z1, thickness] (station space; tops) - the hall's floor (to the
## apron's edge), each line's gallery decks (a deck a storey, the bays' terraces end to end) and the slabs over them,
## the stairs. The same for every palace (no randomness): a live one asks for them.
static func walks() -> Array:
	var f := FLOOR + 0.1
	var out: Array = [[-HW, -OZ - APRON, HW, HD, f, f, SLAB]]
	var z_front := -HD + LINE_FRONT
	var z_end := z_front + _line_len() - BAY_GAP
	for l: Array in _line_defs():
		var o: float = l[0]
		var face: float = l[1]
		var y := f + BAY_H + 4.0
		var front := face - o * (ROOMS + 2.0)
		out.append([minf(front, face), z_front - 3.0, maxf(front, face), z_end + 3.0, y, y, 4.0])
		for k in (2 if bool(l[2]) else 1):   # (each storey's ceiling: the next deck)
			y += STOREY + 4.0
			var fx := face - o * (ROOMS + 4.0 - k * 6.0)   # (the slab from its colonnade's line - 5 m out - to the wall)
			out.append([minf(fx, face), z_front - 3.0, maxf(fx, face), z_end + 3.0, y, y, 4.0])
	for st: Array in stairs():
		out.append(st + [1.0])
	return out


## The stairs drawn (into Mesher `m`): a step a STEP_UP, a stringer under them, gold rails, a lit nosing strip.
static func stairs_into(m: EmpireKit.Mesher) -> void:
	for st: Array in stairs():
		var x0: float = st[0]
		var x1: float = st[2]
		var z0: float = st[1]
		var z1: float = st[3]
		var ya: float = st[4]
		var yb: float = st[5]
		var n := maxi(1, roundi(absf(yb - ya) / STEP_UP))
		var cx := (x0 + x1) * 0.5
		var w := x1 - x0
		var up_z := 1.0 if yb > ya else -1.0   # (the way it climbs)
		var lo := minf(ya, yb)
		var low_z := z0 if ya < yb else z1
		for k in n:
			var top := lo + (k + 1) * STEP_UP
			var zc := low_z + up_z * (k + 0.5) * TREAD
			m.boxat(Vector3(w, STEP_UP, TREAD), Vector3(cx, top - STEP_UP * 0.5, zc), Z_MAIN)
			if k % 4 == 0:
				m.tone = EmpireKit.LAMP_OWN
				m.boxat(Vector3(w - 0.4, 0.04, 0.12), Vector3(cx, top + 0.02, zc - up_z * (TREAD * 0.5 - 0.08)), Z_LAMP)
		# (under them: a stringer slab on the slope, rails on both sides)
		var a := Vector3(cx, lo - 0.6, low_z)
		var b := Vector3(cx, lo + n * STEP_UP - 0.6, low_z + up_z * n * TREAD)
		var len := a.distance_to(b)
		var fwd := (b - a).normalized()
		var upn := fwd.cross(Vector3.RIGHT).normalized()
		if upn.y < 0.0:
			upn = -upn
		var bas := Basis(Vector3.RIGHT, upn, fwd)
		m.box(Vector3(w, 1.2, len), Transform3D(bas, (a + b) * 0.5), Z_IRON)
		for sx: float in [x0 + 0.15, x1 - 0.15]:
			m.box(Vector3(0.12, 0.12, len), Transform3D(bas, (a + b) * 0.5 + Vector3(sx - cx, 1.6, 0)), Z_GOLD)
			for k in range(0, n + 1, 5):
				var py := lo + k * STEP_UP
				m.boxat(Vector3(0.08, 1.0, 0.08), Vector3(sx, py + 0.5, low_z + up_z * k * TREAD), Z_GOLD)


## The stairs' mesh (CosmosStation adds it - "PalaceStairs" - to a palace, a built one too).
static func stairs_mesh() -> ArrayMesh:
	var m := SEC.mesher("stairs")
	stairs_into(m)
	return m.commit()


# --- The lanes: dotted lines of lamps on the apron and out into space (green in, red out); their gates' frames ----

static func _lanes(P: Plan) -> void:
	for s: float in [-1.0, 1.0]:
		var key := "green" if s < 0.0 else "red"
		for k in 4:
			var x := s * (LANE_X.x + (LANE_X.y - LANE_X.x) * (k + 0.5) / 4.0)
			var z := -HD + LINE_FRONT - 80.0
			while z > -OZ - APRON:   # (on the floor, in from the mouth)
				P.lamp(key, Vector3(x, FLOOR + 1.0, z), 2.5)
				z -= 30.0
			while z > -OZ - APRON - 1300.0:   # (out over nothing, the lane's way in)
				P.lamp(key, Vector3(x, FLOOR - 2.0, z), 3.0)
				z -= 60.0
		# The gate's frame: lamps round the lane's square, out where the ships line up for it.
		var alt := IN_ALT if s < 0.0 else OUT_ALT
		for gz: float in [-OZ - GATE_OUT, -OZ - GATE_OUT - 500.0]:
			var x0 := s * (LANE_X.x - 40.0)
			var x1 := s * (LANE_X.y + 40.0)
			var y0 := FLOOR + alt - 90.0
			var y1 := FLOOR + alt + 90.0
			for q in 21:
				var x := lerpf(x0, x1, q / 20.0)
				P.lamp(key, Vector3(x, y0, gz), 4.0)
				P.lamp(key, Vector3(x, y1, gz), 4.0)
			for q in range(1, 6):
				var y := lerpf(y0, y1, q / 6.0)
				P.lamp(key, Vector3(x0, y, gz), 4.0)
				P.lamp(key, Vector3(x1, y, gz), 4.0)


# --- The roof: parapets and horns along its edges; terraces of palace buildings; the spire ------------------------

static func _roof(P: Plan) -> void:
	# Parapets, horns of consecration along them.
	for s: float in [-1.0, 1.0]:
		P.dbox(Vector3(6.0, 12.0, OZ * 2.0), Vector3(s * (OX - 3.0), ROOF + 6.0, 0), Z_MAIN)
		P.dbox(Vector3(OX * 2.0, 12.0, 6.0), Vector3(0, ROOF + 6.0, s * (OZ - 3.0)), Z_MAIN)
		var z := -OZ + 90.0
		while z < OZ - 60.0:
			P.horns(Vector3(s * (OX - 3.0), ROOF + 12.0, z), Vector3(s, 0, 0), 34.0)
			z += 140.0
	var x := -OX + 120.0
	while x < OX - 100.0:
		if absf(x) > TOWER_X - TOWER_HEAD - 30.0 and absf(x) < TOWER_X + TOWER_HEAD + 30.0:
			x += 100.0
			continue
		P.horns(Vector3(x, ROOF + 12.0, -OZ + 3.0), Vector3(0, 0, -1), 34.0)
		P.horns(Vector3(x, ROOF + 12.0, OZ - 3.0), Vector3(0, 0, 1), 34.0)
		x += 100.0
	# Gun emplacements along the parapets (the castle's: its front over the mouth, its back, its flanks) - each on a
	# plinth, a red band round it.
	var emp: Array = []
	for ex: float in [-900.0, -450.0, 450.0, 900.0]:
		emp.append([Vector3(ex, ROOF, -OZ + 22.0), PI])
	for ex: float in [-900.0, 900.0]:
		emp.append([Vector3(ex, ROOF, OZ - 22.0), 0.0])
	for sx: float in [-1.0, 1.0]:
		emp.append([Vector3(sx * (OX - 22.0), ROOF, 0.0), -sx * PI * 0.5])
	for e: Array in emp:
		var at: Vector3 = e[0]
		P.box(Vector3(16.0, 6.0, 16.0), at + Vector3(0, 3.0, 0), "hull")
		P.dbox(Vector3(16.4, 1.2, 16.4), at + Vector3(0, 4.6, 0), Z_RED)
		P.guns.append([at + Vector3(0, 6.0, 0), float(e[1])])
	# The roof's edge: gardens behind the parapets, low houses along the front.
	for s: float in [-1.0, 1.0]:
		DRESS.garden(P, Vector3(s * (OX - 62.0), ROOF, -1000.0), Vector3(s * (OX - 62.0), ROOF, 1180.0), 44.0, 46.0, 62.0)
		DRESS.garden(P, Vector3(s * 330.0, ROOF, -OZ + 110.0), Vector3(s * 1120.0, ROOF, -OZ + 110.0), 40.0, 44.0, 58.0)
	# The first terrace (a podium over the roof), a portico of red columns along its front, colonnades down its sides,
	# the grand stair up to it.
	var t1 := ROOF + 50.0
	var back := Vector3(0, 0, 1)
	var front := Vector3(0, 0, -1)
	DRESS.terrace(P, Vector3(0, ROOF, 75.0), 1050.0, 1125.0, 50.0, [Vector3(1, 0, 0), Vector3(-1, 0, 0), back], 44.0)
	DRESS.windows(P, Vector3(0, ROOF + 24.0, -1050.8), Vector3(1040.0, 0, 0), Vector3(0, -22.0, 0), front, DRESS.WARM)
	for k in 43:
		if absi(k - 21) > 2:
			P.column(Vector3(-1050.0 + k * 50.0, ROOF, -1080.0), 50.0)
	P.box(Vector3(2110.0, 7.0, 45.0), Vector3(0, ROOF + 54.0, -1072.0), "paint")
	P.dbox(Vector3(2116.0, 3.0, 50.0), Vector3(0, ROOF + 59.0, -1072.0), Z_GOLD)
	P.box(Vector3(2110.0, 50.0, 4.0), Vector3(0, ROOF + 25.0, -1080.0), "ghost")
	DRESS.stair(P, Vector3(0, ROOF, -1092.0), front, 170.0, 60.0)
	# The palace on it, in tiers: each a terrace with its colonnades and its garden's edge; the throne hall and its dome on
	# the last, horns before it, the great spire behind, four lesser ones at its corners.
	var y := t1
	var tiers := [[470.0, 620.0, 95.0, 120.0], [370.0, 480.0, 80.0, 170.0], [270.0, 340.0, 72.0, 230.0]]
	var all := [front, back, Vector3(1, 0, 0), Vector3(-1, 0, 0)]
	for ti in tiers.size():
		var q: Array = tiers[ti]
		var c := Vector3(0, y, q[3])
		DRESS.terrace(P, c, q[0], q[1], q[2], all, float(q[2]) * 0.55)
		DRESS.stair(P, c + front * (float(q[1]) + 20.0), front, 130.0 - ti * 20.0, float(q[2]) * 1.06)
		var yt := y + float(q[2]) * 1.06
		for s: float in [-1.0, 1.0]:
			DRESS.garden(P, Vector3(s * (float(q[0]) - 18.0), yt, float(q[3]) - float(q[1]) + 30.0), Vector3(s * (float(q[0]) - 18.0), yt, float(q[3]) + float(q[1]) - 30.0), 20.0, 40.0, 44.0)
			for e: float in [-1.0, 1.0]:   # (a pavilion at each corner)
				var pv := Vector3(s * (float(q[0]) - 50.0), yt, float(q[3]) + e * (float(q[1]) - 40.0))
				P.dbox(Vector3(70.0, 44.0, 56.0), pv + Vector3(0, 22.0, 0), Z_MAIN)
				P.dbox(Vector3(76.0, 5.0, 62.0), pv + Vector3(0, 38.0, 0), Z_RED)
				P.dbox(Vector3(80.0, 4.0, 66.0), pv + Vector3(0, 44.0, 0), Z_GOLD)
				DRESS.windows(P, pv + Vector3(0, 18.0, e * 28.6), Vector3(28.0, 0, 0), Vector3(0, -13.0, 0), Vector3(0, 0, e), DRESS.TALL)
				P.horns(pv + Vector3(0, 46.0, e * 20.0), Vector3(0, 0, e), 44.0)
		y = yt
	var b2 := y
	P.box(Vector3(330.0, 74.0, 330.0), Vector3(0, b2 + 37.0, 230.0), "hull")
	DRESS.colonnade(P, Vector3(-150.0, b2, 44.0), Vector3(150.0, b2, 44.0), 62.0, 37.5, front, 20.0)
	for s: float in [-1.0, 1.0]:
		DRESS.windows(P, Vector3(s * 165.8, b2 + 36.0, 230.0), Vector3(0, 0, 150.0), Vector3(0, -24.0, 0), Vector3(s, 0, 0), DRESS.TALL)
	P.dbox(Vector3(344.0, 6.0, 344.0), Vector3(0, b2 + 72.0, 230.0), Z_GOLD)
	P.dbox(Vector3(338.0, 10.0, 338.0), Vector3(0, b2 + 64.0, 230.0), Z_RED)
	P.horns(Vector3(0, b2 + 80.0, 62.0), front, 150.0)
	P.dbox(Vector3(190.0, 8.0, 30.0), Vector3(0, b2 + 77.0, 62.0), Z_MAIN)
	_dome(P, Vector3(0, b2 + 74.0, 245.0), 135.0, "hull")
	for s: float in [-1.0, 1.0]:
		DRESS.spire(P, Vector3(s * 215.0, b2, -20.0), 260.0)
		DRESS.spire(P, Vector3(s * 330.0, t1 + 100.0, 640.0), 330.0)
	# (the great spire: drums stacked on its column, the old station's, its beacon high over the palace)
	var sz := 490.0
	for t: Array in [[b2, 90.0, 70.0, "hull"], [b2 + 70.0, 110.0, 24.0, "paint"], [b2 + 94.0, 60.0, 120.0, "hull"], [b2 + 214.0, 80.0, 20.0, "paint"],
			[b2 + 234.0, 34.0, 140.0, "hull"]]:
		P.cyl(float(t[1]), float(t[1]), float(t[2]), Vector3(0, float(t[0]) + float(t[2]) * 0.5, sz), str(t[3]), 20)
		P.d("cyl", [Vector3(0, float(t[0]) + float(t[2]) - 4.0, sz), Vector3(0, float(t[0]) + float(t[2]), sz), float(t[1]) + 3.0, float(t[1]) + 3.0, Z_GOLD, 20, true])
		P.tone(EmpireKit.LAMP_OWN)
		P.d("cyl", [Vector3(0, float(t[0]) + float(t[2]) * 0.3, sz), Vector3(0, float(t[0]) + float(t[2]) * 0.3 + 3.0, sz), float(t[1]) + 0.8, float(t[1]) + 0.8, Z_LAMP, 20, false])
	for k in 8:   # (fins up its drum)
		var a := TAU * k / 8.0
		P.dbox(Vector3(8.0, 118.0, 26.0), Vector3(sin(a) * 66.0, b2 + 154.0, sz + cos(a) * 66.0), Z_RED if k % 2 else Z_MAIN, a)
	P.cyl(10.0, 34.0, 260.0, Vector3(0, b2 + 374.0 + 130.0, sz), "hull", 12)
	P.cyl(1.0, 10.0, 200.0, Vector3(0, b2 + 634.0 + 100.0, sz), "dark", 8)
	P.ball(9.0, Vector3(0, b2 + 845.0, sz), "glow")
	# The houses round it: on the terrace's two wings, in rows stepping up towards the palace, streets with trees between.
	for s: float in [-1.0, 1.0]:
		for row in 9:
			var z := -935.0 + row * 236.0
			for col in 2:
				var w := P.rng.randf_range(66.0, 92.0)
				var dpt := P.rng.randf_range(62.0, 84.0)
				var h := P.rng.randf_range(62.0, 84.0) + (46.0 if col == 0 else 0.0) + (18.0 if row % 3 == 1 else 0.0)
				var cx := s * (612.0 + col * 226.0 + P.rng.randf_range(-8.0, 8.0))
				var n := front if row % 3 != 2 else Vector3(s, 0, 0)
				DRESS.house(P, Vector3(cx, t1 + 3.0, z), w, dpt, h, n, P.rng.randi() % 3)
		for col in 5:   # (a street of low houses on the roof's front, over the mouth)
			DRESS.house(P, Vector3(s * (395.0 + col * 165.0), ROOF, -OZ + 205.0), 62.0, 40.0, 58.0 + 12.0 * (col % 2), front, 1 if col == 4 else 2)
		for q: Array in [[262.0, -880.0, 84.0], [262.0, -680.0, 112.0], [425.0, -960.0, 70.0]]:   # (either side of the forecourt)
			DRESS.house(P, Vector3(s * float(q[0]), t1 + 3.0, q[1]), 74.0, 66.0, q[2], front, 0 if q[2] > 100.0 else 2)
		DRESS.garden(P, Vector3(s * 1005.0, t1 + 3.0, -1000.0), Vector3(s * 1005.0, t1 + 3.0, 1150.0), 44.0, 48.0, 66.0)
		DRESS.garden(P, Vector3(s * 110.0, t1 + 3.0, -1010.0), Vector3(s * 110.0, t1 + 3.0, -590.0), 34.0, 52.0, 46.0)
		DRESS.garden(P, Vector3(s * 725.0, t1 + 3.0, -1000.0), Vector3(s * 725.0, t1 + 3.0, 1150.0), 12.0, 34.0, 118.0)
	P.reach = Vector2(TOWER_X + TOWER_FOOT, OZ + APRON).length() + 120.0


## A dome: drums stepping in round a quarter turn (r at its foot), a gold finial, a lamp.
static func _dome(P: Plan, foot: Vector3, r: float, look: String) -> void:
	var zone: int = {"paint": Z_RED, "paint2": Z_TEAL, "trim": Z_GOLD, "dark": Z_IRON, "steel": Z_STEEL}.get(look, Z_TEAL)
	var line: Array = []
	var fine := r > 60.0
	var n := 7 if fine else 5
	var seg := 28 if fine else 16
	for k in n + 1:
		var a := PI * 0.5 * 0.92 * k / n
		line.append([foot.y + r * sin(a), r * cos(a)])
	DRESS.body(P, foot, line, zone, 0.0, [false, true], 2.0, seg)
	for a: float in [0.42, 0.8]:   # (gold hoops round it)
		DRESS.body(P, foot, [[foot.y + r * sin(a) - r * 0.02, r * cos(a - 0.02) * 1.012], [foot.y + r * sin(a) + r * 0.02, r * cos(a + 0.02) * 1.012]], Z_GOLD, 0.0, [false, false], 2.0, seg)
	P.cyl(r * 0.62, r, r * 0.8, foot + Vector3(0, r * 0.4, 0), "ghost", 24)
	var y := foot.y + r * sin(PI * 0.5 * 0.92)
	P.cyl(2.0, r * 0.2, r * 0.3, Vector3(foot.x, y + r * 0.15, foot.z), "trim", 12, 0.0, false)
	P.lamp("own", Vector3(foot.x, y + r * 0.3 + 3.0, foot.z), 4.0)


# --- The meshes: a column (unit high), a lamp; all of it in one (Morpheas) ------------------------------------------

static var _column: ArrayMesh
static var _lamp: ArrayMesh


## The column every colonnade's made of: 1 high (scaled by its height), its foot at its origin - a plinth, the red
## shaft tapering down to its foot, a lit collar, the black cushion capital between gold rings, the abacus.
static func column_mesh() -> Mesh:
	return SEC._kept("palace_column", func() -> EmpireKit.Mesher:
		var cm := SEC.mesher("columns", false, true)
		column_into(cm, Transform3D.IDENTITY)
		return cm)


static func column_into(m: EmpireKit.Mesher, xf: Transform3D) -> void:
	var r := COL_K
	var at := func(y: float) -> Vector3: return xf * Vector3(0, y, 0)
	var s := xf.basis.get_scale().x
	m.cyl(at.call(0.0), at.call(0.025), r * 1.25 * s, r * 1.25 * s, Z_IRON, 8, true, PI / 8.0)
	m.cyl(at.call(0.025), at.call(0.8), r * COL_FOOT * s, r * s, Z_RED, COL_SIDES, false)
	m.cyl(at.call(0.8), at.call(0.815), r * 1.06 * s, r * 1.06 * s, Z_GOLD, COL_SIDES, false)
	m.cyl(at.call(0.815), at.call(0.86), r * 1.02 * s, r * 1.42 * s, Z_IRON, COL_SIDES, false)
	m.cyl(at.call(0.86), at.call(0.9), r * 1.42 * s, r * 1.3 * s, Z_IRON, COL_SIDES, false)
	m.box(Vector3(r * 3.0, 0.07, r * 3.0) * s, Transform3D(xf.basis.orthonormalized(), at.call(0.935)), Z_IRON)
	m.tone = EmpireKit.LAMP_OWN
	m.cyl(at.call(0.03), at.call(0.04), r * COL_FOOT * 1.04 * s, r * COL_FOOT * 1.04 * s, Z_LAMP, COL_SIDES, false)


## A lamp: a small bright box (1 m; scaled).
static func lamp_mesh() -> Mesh:
	return SEC.box_mesh(Vector3.ONE)


## Morpheas: the whole station in one mesh (its parts, what's drawn, the columns, the lamps as boxes) and its plan.
static func build(seed: int, params: Dictionary) -> Dictionary:
	var P := plan(seed, params)
	var m := SEC.mesher("body")
	bake_into(m, P, true)
	var out := {"mesh": m.commit(), "plan": P, "reach": P.reach}
	if SEC.is_rec(m):
		out["ecm"] = SEC.model("Palace station", [m])
	return out


## The plan's parts and its drawing into Mesher `m` (`all`: the columns and lamps too - the game's are MultiMeshes).
static func bake_into(m: EmpireKit.Mesher, P: Plan, all: bool) -> void:
	var zone := {"hull": Z_MAIN, "paint": Z_RED, "dark": Z_IRON, "lights": Z_LAMP, "glow": Z_LAMP, "trim": Z_GOLD, "paint2": Z_TEAL, "steel": Z_STEEL}
	var sec: Array = P.get_meta("sections", [])
	var si := 0
	for pi in P.parts.size():
		var p: Array = P.parts[pi]
		while si < sec.size() and pi >= int(sec[si][1]):
			si += 1
		SEC.part(m, "body" if si >= sec.size() or si == 0 else "palace#" + str(sec[si][0]))
		if str(p[3]) == "ghost":
			continue
		var xf: Transform3D = p[2]
		var sz: Vector3 = p[1]
		match int(p[0]):
			0: m.box(sz, xf, zone.get(p[3], Z_MAIN))
			1: m.cyl(xf * Vector3(0, -sz.y * 0.5, 0), xf * Vector3(0, sz.y * 0.5, 0), sz.z, sz.x, zone.get(p[3], Z_MAIN), p[4], true, p[5])
			_: m.box(Vector3.ONE * sz.x * 1.6, xf, Z_LAMP)
	si = 0
	for di in P.dress.size():
		var op: Array = P.dress[di]
		while si < sec.size() and di >= int(sec[si][2]):
			si += 1
		SEC.part(m, "body" if si >= sec.size() or si == 0 else "palace#" + str(sec[si][0]))
		m.callv(op[0], op[1])
	if all:
		SEC.part(m, "stairs")
		stairs_into(m)
		SEC.part(m, "columns")
		for c: Transform3D in P.columns:
			column_into(m, c)
		SEC.part(m, "lamps")
		m.tone = EmpireKit.LAMP_OWN
		for key in P.lamps:
			m.tone = {"own": EmpireKit.LAMP_OWN, "green": EmpireKit.LAMP_GREEN, "red": EmpireKit.LAMP_RED, "white": EmpireKit.LAMP_WHITE, "blue": EmpireKit.LAMP_BLUE}[key]
			for l in P.lamps[key]:
				m.boxat(Vector3.ONE * float(l[1]), l[0], Z_LAMP)
