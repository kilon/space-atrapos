class_name ShipInteriorLook
extends RefCounted
## Your ship's insides' look (CosmosShipInterior walks them, lights them, swings the
## door): the bridge in the nose - the captain's throne on its lit dais, the crew's
## seats at the consoles under the windows, the bull's banners, the star map's
## pedestal - through an arch the quarters (a bed, a couch, shelves, a rug), then the
## loading bay (crates, a crane, lamps along the deck), the boarding bay at the tail (an airlock:
## suit lockers, a bench, its controls, an inner door that slides open before you) and the
## tail's door and its ramp, in the Minoan way (EmpireKit's "inside" material). The rooms' layout (ROOMS...) is the
## walker's deck too.
## Edited live in Morpheas (Talos): this file is the "Your ship's insides" entry's source.

const FLOOR := -1.4
const CEIL := 2.0
## The rooms: [name, x half width, z from, z to, ceiling] (ship space: -z is the nose).
const ROOMS := [["bridge", 5.2, -20.0, -9.0, 2.4], ["quarters", 3.8, -9.0, 2.0, 2.0],
	["hold", 5.4, 2.0, 18.0, 2.8], ["aft", 3.4, 18.0, 22.4, 2.0]]
const RAMP := [3.0, 22.4, 6.6]           # half width, its hinge's z (the tail's door), its length
const DOOR_T := 0.26                     # the door's thickness
const SEAT := Vector3(0, FLOOR, -14.0)
## [label, what it opens - an Automaton tab (int) or a device of the ship's own ("refinery", "fabricator": DeviceMenu), position]
const TERMINALS := [["Fabricator", "fabricator", Vector3(4.5, 0, -17.2)], ["Star Map", 2, Vector3(3.3, 0, -11.2)],
	["Inventory", 0, Vector3(-4.7, 0, 6.0)], ["Refinery", "refinery", Vector3(4.7, 0, 6.0)]]
const HOLO := Vector3(3.3, FLOOR, -11.2)   # (the star map's globe, on its pedestal)
## The boarding bay (the aft room, an airlock): its inner door - [z, half width, height] - in a wall across the
## way from the hold; what stands in it (walked round): [x0, z0, x1, z1].
const LOCK := [18.0, 1.6, 2.6]
const BLOCKS := [[-3.4, 18.7, -2.86, 21.9], [2.9, 18.9, 3.4, 21.5]]


## The rooms' mesh arrays, the door's and the ramp's meshes (any thread).
static func build(_seed := 0, _params := {}) -> Dictionary:
	var aft: Array = ROOMS[ROOMS.size() - 1]
	return {"rooms": dress(), "door": _door_mesh(float(aft[1]), float(aft[4]) - FLOOR), "plank": _plank_mesh(RAMP[0] - 0.2, _ext_len()), "leaf": _leaf_mesh()}


# --- The rooms' mesh ---------------------------------------------------------------

static func dress() -> Array:
	var m := EmpireKit.Mesher.new()
	_shell(m)
	_bridge(m)
	_quarters(m)
	_bay(m)
	_lock(m)
	return m.arrays()


## Floors, ceilings, walls (open where the rooms join; the bridge's front open
## above its consoles - the windows in the nose), ribs, lamps, trims.
static func _shell(m: EmpireKit.Mesher) -> void:
	for i in ROOMS.size():
		var r: Array = ROOMS[i]
		var hw: float = r[1]
		var z0: float = r[2]
		var z1: float = r[3]
		var ceil: float = r[4]
		var h := ceil - FLOOR
		var mid := (z0 + z1) * 0.5
		var len := z1 - z0
		m.boxat(Vector3(hw * 2.0, 0.2, len), Vector3(0, FLOOR - 0.1, mid), EmpireKit.IRON)
		m.boxat(Vector3(hw * 2.0, 0.2, len), Vector3(0, ceil + 0.1, mid), EmpireKit.IRON)
		for side in [-1.0, 1.0]:
			m.boxat(Vector3(0.2, h, len), Vector3(side * (hw + 0.1), FLOOR + h * 0.5, mid), EmpireKit.MAIN)
			m.boxat(Vector3(0.05, 0.14, len), Vector3(side * hw, FLOOR + 1.05, mid), EmpireKit.ACCENT)     # (a red band)
			m.boxat(Vector3(0.12, 0.04, len - 0.4), Vector3(side * (hw - 0.06), FLOOR + 0.02, mid), EmpireKit.LAMP)   # (the deck's edge lit)
		# Ribs across, lamps between them.
		var n := maxi(2, int(len / 2.6))
		for k in n + 1:
			var z := z0 + 0.2 + (len - 0.4) * k / n
			for side in [-1.0, 1.0]:
				m.boxat(Vector3(0.3, h, 0.35), Vector3(side * (hw - 0.15), FLOOR + h * 0.5, z), EmpireKit.STEEL)
			m.boxat(Vector3(hw * 2.0, 0.28, 0.35), Vector3(0, ceil - 0.14, z), EmpireKit.STEEL)
			if k < n:
				for side in [-1.0, 1.0]:
					m.boxat(Vector3(0.5, 0.06, len / n - 0.9), Vector3(side * hw * 0.45, ceil - 0.03, z + (len - 0.4) / n * 0.5), EmpireKit.LAMP)
		# End walls, open where the next room joins (the tail: its door; the bridge's front: the windows).
		for e in [[z0, i - 1], [z1, i + 1]]:
			if e[1] >= ROOMS.size():
				continue
			if e[1] < 0:
				m.boxat(Vector3(hw * 2.0, 1.0, 0.2), Vector3(0, FLOOR + 0.5, e[0]), EmpireKit.MAIN)
				for sx in [-2.6, 2.6]:   # (the windows' posts)
					m.boxat(Vector3(0.22, h - 1.0, 0.22), Vector3(sx, FLOOR + 1.0 + (h - 1.0) * 0.5, e[0]), EmpireKit.STEEL)
				continue
			var other_hw := minf(ROOMS[e[1]][1], hw)
			var other_ceil := minf(ROOMS[e[1]][4], ceil)
			if other_hw < hw:
				for side in [-1.0, 1.0]:
					m.boxat(Vector3(hw - other_hw, h, 0.2), Vector3(side * (hw + other_hw) * 0.5, FLOOR + h * 0.5, e[0]), EmpireKit.MAIN)
			if other_ceil < ceil:
				m.boxat(Vector3(other_hw * 2.0, ceil - other_ceil, 0.2), Vector3(0, (ceil + other_ceil) * 0.5, e[0]), EmpireKit.MAIN)
	# The nose under the windows (not walked): a lower deck, consoles facing back.
	m.boxat(Vector3(9.0, 0.2, 2.6), Vector3(0, FLOOR - 0.1, -21.3), EmpireKit.IRON)
	m.boxat(Vector3(6.0, 0.2, 2.6), Vector3(0, FLOOR - 0.1, -23.9), EmpireKit.IRON)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(2.4, 0.8, 0.7), Vector3(sx * 1.8, FLOOR + 0.4, -23.2), EmpireKit.IRON)
		m.panel(Vector3(sx * 1.8, FLOOR + 0.95, -22.9), Vector3(1.0, 0, 0), Vector3(0, -0.15, 0.2), EmpireKit.SCREEN, Vector3(0, 0.8, 0.6))
	# The tail's door frame, lamps up its sides.
	var aft: Array = ROOMS[ROOMS.size() - 1]
	var dz: float = aft[3]
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.1, float(aft[4]) - FLOOR - 0.3, 0.12), Vector3(sx * (float(aft[1]) - 0.1), (float(aft[4]) + FLOOR) * 0.5, dz - 0.2), EmpireKit.LAMP)
	m.boxat(Vector3(float(aft[1]) * 2.0, 0.04, 0.6), Vector3(0, FLOOR + 0.01, dz - 0.4), EmpireKit.HAZARD)


## A Minoan seat: a steel base on a pedestal, cream leather, red bolsters, its armrests' screens; facing -z.
static func _chair(m: EmpireKit.Mesher, at: Vector3, k: float, crest := false) -> void:
	var b := func(size: Vector3, p: Vector3, zone: int, tilt: float) -> void:
		m.box(size * k, Transform3D(Basis(Vector3.RIGHT, tilt), at + p * k), zone)
	m.cyl(at, at + Vector3(0, 0.38 * k, 0), 0.42 * k, 0.32 * k, EmpireKit.STEEL, 12)
	b.call(Vector3(1.0, 0.22, 0.9), Vector3(0, 0.5, 0), EmpireKit.STEEL, 0.0)
	b.call(Vector3(0.62, 0.18, 0.84), Vector3(0, 0.68, -0.02), EmpireKit.LEATHER, 0.0)
	for sx in [-1.0, 1.0]:
		b.call(Vector3(0.14, 0.22, 0.86), Vector3(sx * 0.36, 0.72, -0.02), EmpireKit.CLOTH, 0.0)
		b.call(Vector3(0.26, 0.5, 0.9), Vector3(sx * 0.56, 0.75, -0.05), EmpireKit.STEEL, 0.0)
		b.call(Vector3(0.26, 0.08, 0.86), Vector3(sx * 0.56, 1.03, -0.05), EmpireKit.LEATHER, 0.0)
		m.panel(at + Vector3(sx * 0.56, 1.075, -0.32) * k, Vector3(0.1 * k, 0, 0), Vector3(0, 0, 0.13 * k), EmpireKit.SCREEN, Vector3.UP)
		b.call(Vector3(0.16, 1.0, 0.24), Vector3(sx * 0.4, 1.3, 0.42), EmpireKit.CLOTH, 0.12)
	b.call(Vector3(0.66, 1.0, 0.22), Vector3(0, 1.3, 0.44), EmpireKit.LEATHER, 0.12)
	b.call(Vector3(0.9, 1.1, 0.12), Vector3(0, 1.3, 0.58), EmpireKit.STEEL, 0.12)
	b.call(Vector3(0.7, 0.32, 0.26), Vector3(0, 1.95, 0.52), EmpireKit.CLOTH, 0.12)
	if crest:
		m.disc(at + Vector3(0, 1.95, 0.37) * k, Vector3(0, 0.12, -1).normalized(), Vector3.UP, 0.12 * k, EmpireKit.ROUNDEL, 16)


## A potted plant (a few broad leaves).
static func _plant(m: EmpireKit.Mesher, at: Vector3, s := 1.0) -> void:
	m.cyl(at, at + Vector3(0, 0.55 * s, 0), 0.26 * s, 0.34 * s, EmpireKit.MAIN, 10)
	for i in 9:
		var a := TAU * i / 9.0 + 0.3
		var lean := 0.5 + 0.35 * float(i % 3) / 2.0
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, lean)
		m.box(Vector3(0.28, 0.9, 0.05) * s, Transform3D(b, at + Vector3(0, 0.55 * s, 0) + b * Vector3(0, 0.45 * s, 0)), EmpireKit.LEAVES)


## A console against a wall (`side`: which wall), its screen tilted to you.
static func _console(m: EmpireKit.Mesher, at: Vector3, side: float) -> void:
	m.boxat(Vector3(0.7, 1.05, 1.5), at + Vector3(side * 0.1, 0.525, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.72, 0.06, 1.52), at + Vector3(side * 0.1, 1.06, 0), EmpireKit.IRON)
	m.boxat(Vector3(0.06, 0.06, 1.3), at + Vector3(side * -0.26, 0.2, 0), EmpireKit.LAMP)
	var scr := at + Vector3(side * -0.05, 1.5, 0)
	m.boxat(Vector3(0.12, 0.85, 1.4), scr + Vector3(side * 0.08, 0, 0), EmpireKit.IRON)
	m.panel(scr + Vector3(side * 0.01, 0, 0), Vector3(0, 0, 0.62), Vector3(side * 0.08, -0.38, 0), EmpireKit.SCREEN, Vector3(-side, 0.2, 0))


static func _banner(m: EmpireKit.Mesher, at: Vector3, facing: Vector3, w := 0.75, h := 1.3) -> void:
	var right := facing.cross(Vector3.UP).normalized() * w
	m.panel(at, right, Vector3(0, -h, 0), EmpireKit.BANNER, facing)
	m.cyl(at + Vector3(0, h + 0.06, 0) - right * 1.15, at + Vector3(0, h + 0.06, 0) + right * 1.15, 0.035, 0.035, EmpireKit.STEEL, 6)


static func _bridge(m: EmpireKit.Mesher) -> void:
	# The dais, its lit rim, the throne.
	m.cyl(SEAT, SEAT + Vector3(0, 0.1, 0), 2.4, 2.4, EmpireKit.STEEL, 40)
	m.cyl(SEAT + Vector3(0, 0.02, 0), SEAT + Vector3(0, 0.08, 0), 2.43, 2.43, EmpireKit.LAMP, 40, false)
	m.cyl(SEAT + Vector3(0, 0.1, 0), SEAT + Vector3(0, 0.16, 0), 1.5, 1.5, EmpireKit.IRON, 32)
	for k in 4:   # (lamps round its foot)
		var a := TAU * (k + 0.5) / 4.0
		m.boxat(Vector3(0.5, 0.14, 0.18), SEAT + Vector3(cos(a) * 2.5, 0.07, sin(a) * 2.5), EmpireKit.LAMP, -a)
	_chair(m, SEAT + Vector3(0, 0.16, 0), 1.15, true)
	# The consoles under the windows, the crew's seats at them.
	m.boxat(Vector3(9.8, 0.95, 0.9), Vector3(0, FLOOR + 0.475, -19.35), EmpireKit.STEEL)
	m.boxat(Vector3(9.8, 0.06, 0.95), Vector3(0, FLOOR + 0.97, -19.35), EmpireKit.IRON)
	m.boxat(Vector3(9.6, 0.05, 0.05), Vector3(0, FLOOR + 0.2, -18.88), EmpireKit.LAMP)
	for x in [-3.6, -1.2, 1.2, 3.6]:
		m.panel(Vector3(x, FLOOR + 1.25, -19.45), Vector3(1.0, 0, 0), Vector3(0, -0.24, -0.12), EmpireKit.SCREEN, Vector3(0, 0.45, 1))
	for sx in [-2.6, 2.6]:
		_chair(m, Vector3(sx, FLOOR, -17.6), 0.85)
	# The banners, the plants, the hologram's pedestal.
	for sx in [-1.0, 1.0]:
		_banner(m, Vector3(sx * 5.15, 0.75, -14.2), Vector3(-sx, 0, 0))
		_plant(m, Vector3(sx * 4.5, FLOOR, -9.8))
	m.cyl(HOLO, HOLO + Vector3(0, 0.9, 0), 0.7, 0.5, EmpireKit.STEEL, 20)
	m.cyl(HOLO + Vector3(0, 0.9, 0), HOLO + Vector3(0, 0.98, 0), 0.62, 0.62, EmpireKit.LAMP, 20)
	m.disc(HOLO + Vector3(0, 0.985, 0), Vector3.UP, Vector3.FORWARD, 0.55, EmpireKit.SCREEN, 24)
	# The other terminals.
	for t in TERMINALS:
		if t[0] == "Star Map" or float(t[2].z) > 0.0:
			continue
		_console(m, t[2] + Vector3(0, FLOOR, 0), signf(t[2].x))
	# The floor's medallion; the runner into the quarters.
	m.disc(Vector3(0, FLOOR + 0.012, -10.4), Vector3.UP, Vector3.FORWARD, 0.75, EmpireKit.ROUNDEL, 32)
	m.panel(Vector3(0, FLOOR + 0.01, -5.0), Vector3(0.7, 0, 0), Vector3(0, 0, 4.2), EmpireKit.CLOTH, Vector3.UP, 1.0)


static func _quarters(m: EmpireKit.Mesher) -> void:
	# The arch from the bridge: a lintel with a red band.
	m.boxat(Vector3(7.6, 0.4, 0.3), Vector3(0, 1.8, -8.9), EmpireKit.STEEL)
	m.panel(Vector3(0, 1.8, -9.06), Vector3(3.6, 0, 0), Vector3(0, -0.14, 0), EmpireKit.CLOTH, Vector3(0, 0, -1), 1.0)
	# The bed (head to the front wall), its lamp, the shelves.
	var bed := Vector3(-2.65, FLOOR, -6.6)
	m.boxat(Vector3(1.9, 0.42, 2.5), bed + Vector3(0, 0.21, 0), EmpireKit.STEEL)
	m.boxat(Vector3(1.8, 0.22, 2.4), bed + Vector3(0, 0.53, 0), EmpireKit.LEATHER)
	m.boxat(Vector3(1.84, 0.06, 1.5), bed + Vector3(0, 0.66, 0.45), EmpireKit.CLOTH)
	for sx in [-0.45, 0.45]:
		m.boxat(Vector3(0.7, 0.14, 0.42), bed + Vector3(sx, 0.7, -0.9), EmpireKit.LEATHER)
	m.boxat(Vector3(1.9, 1.0, 0.16), bed + Vector3(0, 0.6, -1.32), EmpireKit.CLOTH)
	m.boxat(Vector3(0.5, 0.5, 0.5), bed + Vector3(1.25, 0.25, -1.0), EmpireKit.STEEL)
	m.cyl(bed + Vector3(1.25, 0.5, -1.0), bed + Vector3(1.25, 0.85, -1.0), 0.04, 0.04, EmpireKit.STEEL, 6)
	m.boxat(Vector3(0.22, 0.2, 0.22), bed + Vector3(1.25, 0.92, -1.0), EmpireKit.LAMP)
	for k in 3:
		var y := FLOOR + 0.8 + k * 0.5
		m.boxat(Vector3(0.36, 0.05, 2.2), Vector3(-3.6, y, -2.8), EmpireKit.STEEL)
		for j in 4:
			m.boxat(Vector3(0.22, 0.2 + 0.08 * ((j + k) % 3), 0.18), Vector3(-3.55, y + 0.13, -3.6 + j * 0.5 + k * 0.1), [EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.LEATHER, EmpireKit.IRON][(j + k) % 4])
	# The couch, a low table, a plant, the rug.
	var couch := Vector3(2.85, FLOOR, -4.6)
	m.boxat(Vector3(0.9, 0.42, 2.6), couch + Vector3(0, 0.21, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.84, 0.18, 2.4), couch + Vector3(-0.02, 0.51, 0), EmpireKit.LEATHER)
	m.boxat(Vector3(0.22, 0.7, 2.6), couch + Vector3(0.38, 0.75, 0), EmpireKit.CLOTH)
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(0.9, 0.62, 0.2), couch + Vector3(0, 0.45, sz * 1.3), EmpireKit.CLOTH)
	m.boxat(Vector3(0.7, 0.36, 1.2), Vector3(1.5, FLOOR + 0.18, -4.6), EmpireKit.STEEL)
	_plant(m, Vector3(3.1, FLOOR, -1.2), 0.9)
	_plant(m, Vector3(-3.2, FLOOR, -8.3), 0.8)
	m.panel(Vector3(-1.2, FLOOR + 0.012, -4.2), Vector3(1.0, 0, 0), Vector3(0, 0, 1.6), EmpireKit.CLOTH, Vector3.UP, 1.0)
	_banner(m, Vector3(0, 0.6, 1.82), Vector3(0, 0, -1), 0.55, 0.9)   # (over the way into the bay - hung high)


static func _bay(m: EmpireKit.Mesher) -> void:
	for t in TERMINALS:
		if float(t[2].z) > 0.0:
			_console(m, t[2] + Vector3(0, FLOOR, 0), signf(t[2].x))
	# The crane: rails overhead, its bridge, a crate on the hook.
	for sx in [-2.2, 2.2]:
		m.boxat(Vector3(0.25, 0.3, 15.0), Vector3(sx, 2.45, 10.0), EmpireKit.STEEL)
	m.boxat(Vector3(5.0, 0.35, 0.5), Vector3(0, 2.2, 11.5), EmpireKit.ACCENT)
	m.boxat(Vector3(0.6, 0.4, 0.6), Vector3(0.4, 1.9, 11.5), EmpireKit.IRON)
	for sx in [0.1, 0.7]:
		m.cyl(Vector3(sx, 1.7, 11.5), Vector3(sx, 1.15, 11.5), 0.025, 0.025, EmpireKit.IRON, 4, false)
	EmpireKit.crate(m, Vector3(0.4, 0.45, 11.5), Vector3(1.3, 0.7, 1.0))
	# Hazard stripes round the bay's floor, its banner.
	m.boxat(Vector3(10.4, 0.02, 0.4), Vector3(0, FLOOR + 0.01, 2.4), EmpireKit.HAZARD)
	m.boxat(Vector3(10.4, 0.02, 0.4), Vector3(0, FLOOR + 0.01, 17.6), EmpireKit.HAZARD)
	_banner(m, Vector3(-5.25, 1.1, 11.0), Vector3(1, 0, 0), 0.7, 1.3)
	_banner(m, Vector3(5.25, 1.1, 11.0), Vector3(-1, 0, 0), 0.7, 1.3)


## The boarding bay: the wall across from the hold with its doorway (the inner door's leaves:
## CosmosShipInterior slides them), its frame and hazard sill, a warning light over each door, the
## controls beside the inner one; suit lockers along one wall (helmets over them), a bench and packs
## along the other, handrails.
static func _lock(m: EmpireKit.Mesher) -> void:
	var aft: Array = ROOMS[ROOMS.size() - 1]
	var z: float = LOCK[0]
	var dw: float = LOCK[1]
	var hw: float = aft[1]
	var ceil: float = aft[4]
	var top: float = FLOOR + float(LOCK[2])
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(hw - dw, ceil - FLOOR, 0.2), Vector3(sx * (hw + dw) * 0.5, (ceil + FLOOR) * 0.5, z), EmpireKit.MAIN)
		m.boxat(Vector3(0.16, top - FLOOR, 0.34), Vector3(sx * (dw + 0.08), (top + FLOOR) * 0.5, z), EmpireKit.STEEL)
		m.boxat(Vector3(0.05, top - FLOOR - 0.3, 0.05), Vector3(sx * (dw + 0.08), (top + FLOOR) * 0.5, z + 0.19), EmpireKit.LAMP)
	m.boxat(Vector3(dw * 2.0, ceil - top, 0.2), Vector3(0, (ceil + top) * 0.5, z), EmpireKit.MAIN)
	m.boxat(Vector3(dw * 2.0 + 0.32, 0.16, 0.34), Vector3(0, top + 0.08, z), EmpireKit.STEEL)
	m.boxat(Vector3(dw * 2.0, 0.02, 0.5), Vector3(0, FLOOR + 0.011, z), EmpireKit.HAZARD)
	m.tone = EmpireKit.LAMP_RED
	for lz in [z + 0.24, float(aft[3]) - 0.5]:
		ShipKit._box_col(m, Vector3(0.7, 0.12, 0.12), Transform3D(Basis.IDENTITY, Vector3(0, top + 0.26 if lz < z + 1.0 else ceil - 0.08, lz)), m._c(EmpireKit.LAMP, 0.5))
	m.tone = 0.0
	# (the inner door's controls)
	m.boxat(Vector3(0.36, 0.5, 0.08), Vector3(dw + 0.62, FLOOR + 1.35, z + 0.14), EmpireKit.IRON)
	m.panel(Vector3(dw + 0.62, FLOOR + 1.4, z + 0.185), Vector3(-0.14, 0, 0), Vector3(0, -0.15, 0), EmpireKit.SCREEN, Vector3(0, 0, 1))
	m.tone = EmpireKit.LAMP_GREEN
	m.boxat(Vector3(0.07, 0.07, 0.03), Vector3(dw + 0.62, FLOOR + 1.16, z + 0.19), EmpireKit.LAMP)
	m.tone = 0.0
	# Suit lockers along the left wall, helmets on the shelf over them.
	var b0: Array = BLOCKS[0]
	var n := int((float(b0[3]) - float(b0[1])) / 0.64)
	for i in n:
		var lz := float(b0[1]) + (i + 0.5) * 0.64
		var x := -(hw - 0.27)
		m.boxat(Vector3(0.5, 2.0, 0.6), Vector3(x, FLOOR + 1.0, lz), EmpireKit.STEEL)
		m.boxat(Vector3(0.02, 1.8, 0.52), Vector3(x + 0.255, FLOOR + 1.0, lz), EmpireKit.MAIN)
		m.boxat(Vector3(0.025, 0.12, 0.52), Vector3(x + 0.26, FLOOR + 1.5, lz), EmpireKit.ACCENT)
		m.boxat(Vector3(0.03, 0.22, 0.04), Vector3(x + 0.27, FLOOR + 1.05, lz + 0.19), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_GREEN if i % 3 != 1 else EmpireKit.LAMP_RED
		m.boxat(Vector3(0.02, 0.04, 0.04), Vector3(x + 0.27, FLOOR + 1.78, lz - 0.19), EmpireKit.LAMP)
		m.tone = 0.0
		ShipKit.dome(m, Vector3(x, FLOOR + 2.02, lz), 0.18, EmpireKit.LEATHER if i % 2 == 0 else EmpireKit.STEEL, Vector3.UP, 1.0, 8)
	# A bench along the right wall, packs under it; a rail over it.
	var b1: Array = BLOCKS[1]
	var bl := float(b1[3]) - float(b1[1])
	var bz := (float(b1[1]) + float(b1[3])) * 0.5
	var bx := hw - 0.27
	m.boxat(Vector3(0.46, 0.08, bl), Vector3(bx, FLOOR + 0.44, bz), EmpireKit.STEEL)
	m.boxat(Vector3(0.42, 0.08, bl - 0.06), Vector3(bx, FLOOR + 0.51, bz), EmpireKit.LEATHER)
	for e in [-1.0, 1.0]:
		m.boxat(Vector3(0.42, 0.42, 0.06), Vector3(bx, FLOOR + 0.21, bz + e * (bl * 0.5 - 0.08)), EmpireKit.STEEL)
	m.boxat(Vector3(0.3, 0.26, 0.42), Vector3(bx, FLOOR + 0.13, bz - bl * 0.2), EmpireKit.CLOTH)
	m.boxat(Vector3(0.3, 0.22, 0.36), Vector3(bx, FLOOR + 0.11, bz + bl * 0.22), EmpireKit.LEATHER)
	m.cyl(Vector3(hw - 0.08, FLOOR + 1.3, float(b1[1])), Vector3(hw - 0.08, FLOOR + 1.3, float(b1[3])), 0.025, 0.025, EmpireKit.STEEL, 6)


## One leaf of the boarding bay's inner door (its inner edge at x 0, along +x): steel, a band of the accent,
## a window, a handle, a hazard edge.
static func _leaf_mesh() -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	var w: float = LOCK[1]
	var ht: float = LOCK[2]
	m.boxat(Vector3(w, ht, 0.08), Vector3(w * 0.5, ht * 0.5, 0), EmpireKit.STEEL)
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(w - 0.14, ht * 0.14, 0.012), Vector3(w * 0.5, ht * 0.3, sz * 0.045), EmpireKit.ACCENT)
		m.boxat(Vector3(w * 0.5, ht * 0.16, 0.012), Vector3(w * 0.45, ht * 0.66, sz * 0.045), EmpireKit.LAMP)
		m.boxat(Vector3(0.06, 0.34, 0.06), Vector3(0.14, ht * 0.48, sz * 0.055), EmpireKit.IRON)
	m.boxat(Vector3(0.04, ht, 0.1), Vector3(0.02, ht * 0.5, 0), EmpireKit.HAZARD)
	return m.commit()


## The door's first part (its length the opening's height): `hw` half wide, `l` long, along +z from its hinge.
static func _door_mesh(hw: float, l: float) -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	var t := DOOR_T
	m.box(Vector3(hw * 2.0, t, l), Transform3D(Basis.IDENTITY, Vector3(0, -t * 0.5, l * 0.5)), EmpireKit.STEEL)
	# (its outside - the hull's when shut: cream, a red band, the frame's ribs)
	m.panel(Vector3(0, -t - 0.01, l * 0.5), Vector3(hw - 0.05, 0, 0), Vector3(0, 0, l * 0.5 - 0.05), EmpireKit.MAIN, Vector3.DOWN)
	m.panel(Vector3(0, -t - 0.02, l * 0.62), Vector3(hw - 0.05, 0, 0), Vector3(0, 0, 0.32), EmpireKit.ACCENT, Vector3.DOWN)
	for z in [0.35, l - 0.35]:
		m.box(Vector3(hw * 2.0 - 0.2, 0.08, 0.16), Transform3D(Basis.IDENTITY, Vector3(0, -t - 0.04, z)), EmpireKit.IRON)
	# (its inside - the deck down: hazard edges, treads, lamps along it)
	for sx in [-1.0, 1.0]:
		m.box(Vector3(0.35, 0.03, l - 0.1), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.2), 0.015, l * 0.5)), EmpireKit.HAZARD)
		m.box(Vector3(0.08, 0.06, l - 0.4), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.42), 0.03, l * 0.5)), EmpireKit.LAMP)
	for k in int(l / 0.45):
		m.box(Vector3(hw * 2.0 - 1.0, 0.03, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, 0.015, 0.3 + k * 0.45)), EmpireKit.IRON)
	return m.commit()


## The second part: a steel plank, treads, lamps; along +z from its back end.
static func _plank_mesh(hw: float, l: float) -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	m.box(Vector3(hw * 2.0, 0.16, l), Transform3D(Basis.IDENTITY, Vector3(0, -0.08, l * 0.5)), EmpireKit.STEEL)
	for sx in [-1.0, 1.0]:
		m.box(Vector3(0.3, 0.03, l - 0.1), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.18), 0.015, l * 0.5)), EmpireKit.HAZARD)
		m.box(Vector3(0.07, 0.05, 0.5), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.4), 0.025, l - 0.35)), EmpireKit.LAMP)
	for k in int(l / 0.45):
		m.box(Vector3(hw * 2.0 - 0.9, 0.03, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, 0.015, 0.25 + k * 0.45)), EmpireKit.IRON)
	return m.commit()


## How long the second part is (with the door, the ramp's whole length; a little overlap).
static func _ext_len() -> float:
	var aft: Array = ROOMS[ROOMS.size() - 1]
	return RAMP[2] - (float(aft[4]) - FLOOR) + 0.3
