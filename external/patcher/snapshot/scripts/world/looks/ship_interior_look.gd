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
## Its properties are the ship's (MinoanShip: its hull, its parts, what the rooms need of it - one set for the two)
## and its own below (PROPS): the rooms follow the hull as those shape it (layout - MinoanShip.fit), the furniture
## with them; what the rooms need of the hull (MinoanShip's Insides) grows it. Built in its pieces (Morpheas's: "split"),
## each thing in it - the throne, a seat, a plant, a banner, the bed, a helmet - is a piece of its own ("pieces").
## Edited live in Morpheas (Talos): this file is the "Your ship's insides" entry's source.

const PROPS_FROM := "res://scripts/world/models/minoan_ship.gd"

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

## The insides' own properties (AssetProps; the ship's come first - PROPS_FROM): the rooms' layout, the shell, the
## furnishing room by room. Each default is the insides as the game makes them.
const PROPS := [
	["Layout", [
		["bridge_length", 0.0, -4.0, 4.0, "The wall between the bridge and the quarters moved aft (over 0) or forward (m): a longer or shorter bridge."],
		["quarters_length", 0.0, -4.0, 5.0, "The way from the quarters into the hold moved aft (over 0) or forward (m)."],
		["airlock_length", 0.0, -2.0, 3.0, "The boarding bay longer (over 0) or shorter (m): the wall with its inner door moved forward or back."],
		["bridge_ceiling", 0.0, -0.3, 1.2, "The bridge's ceiling higher (over 0) or lower (m)."],
		["quarters_ceiling", 0.0, -0.3, 1.2, "The quarters' ceiling higher (over 0) or lower (m)."],
		["hold_ceiling", 0.0, -0.6, 1.0, "The hold's ceiling higher (over 0) or lower (m)."],
	]],
	["Shell", [
		["rib_pitch", 2.6, 1.4, 5.0, "How far apart the ribs across the rooms are (m)."],
		["rib_size", 1.0, 0.3, 2.5, "How heavy the ribs are (x their own)."],
		["wall_band", 1.0, 0.0, 3.0, "The red band along the walls (x its height; 0 none)."],
		["deck_lamps", 1.0, 0.0, 3.0, "The lit strips along the deck's edges (x their width; 0 none)."],
		["ceiling_lamps", 1.0, 0.0, 2.0, "The lamps between the ribs overhead (x their width; 0 none)."],
		["window_posts", 2.6, 1.0, 4.5, "How far either side of the middle the posts between the bridge's front windows stand (m)."],
	]],
	["Bridge", [
		["dais_size", 1.0, 0.5, 1.5, "The throne's lit dais (x its own)."],
		["throne_size", 1.15, 0.7, 1.6, "The captain's throne (its size)."],
		["crew_seats", 2, 0, 4, "The crew's seats at the consoles under the windows."],
		["console_screens", 4, 1, 8, "The screens along the consoles under the windows."],
		["holo_size", 1.0, 0.4, 2.0, "The star map's pedestal (x its own)."],
		["medallion", 0.75, 0.0, 1.5, "The emblem in the bridge's floor (its radius, m; 0 none)."],
	]],
	["Quarters", [
		["bed_size", 1.0, 0.7, 1.4, "The bed (x its own)."],
		["shelf_rows", 3, 0, 6, "The shelves on the quarters' wall."],
		["couch_length", 2.6, 1.2, 3.6, "The couch's length (m)."],
		["rug_size", 1.0, 0.0, 2.0, "The rug, and the runner from the bridge (x their own; 0 none)."],
		["arch_lintel", 0.4, 0.1, 1.0, "How deep the arch's lintel from the bridge is (m)."],
	]],
	["Hold and boarding bay", [
		["crane", 0, ["the design's own", "none"], "The crane on its rails over the hold, a crate on its hook."],
		["crane_position", 11.5, 4.0, 16.0, "Where along the hold the crane stands (m along the ship)."],
		["hazard_lines", 0.4, 0.0, 1.2, "How wide the hazard stripes across the hold's floor are (m; 0 none)."],
		["locker_pitch", 0.64, 0.5, 1.2, "How wide each suit locker in the boarding bay is (m)."],
		["helmets", 0, ["on the shelf", "none"], "The helmets on the shelf over the suit lockers."],
		["bench_size", 1.0, 0.3, 1.5, "The bench along the boarding bay's wall (x its own)."],
		["inner_door_width", 1.6, 1.0, 2.6, "The boarding bay's inner door (its half width, m)."],
		["inner_door_height", 2.6, 2.1, 3.2, "The boarding bay's inner door's height (m)."],
	]],
	["Furnishing", [
		["banner_size", 1.0, 0.0, 2.0, "The bull's banners on the walls (x their own; 0 none)."],
		["plants", 1.0, 0.0, 2.0, "The potted plants (x their own; 0 none)."],
	]],
]


## The rooms' mesh arrays, the door's and the ramp's meshes, the layout (any thread). params: "props" - the values
## (AssetProps; none: the game's); "split" (true): the rooms in their pieces too ("pieces": {name: arrays} - "shell" the
## floors, walls and ribs; the rest each a thing in them: the very same triangles).
static func build(_seed := 0, params := {}) -> Dictionary:
	var lay := layout(params.get("props", {}))
	if bool(params.get("split", false)):
		lay["marks"] = [["shell", 0]]
	var aft: Array = lay["rooms"][3]
	var rooms := dress(lay)
	var out := {"rooms": rooms, "door": _door_mesh(float(aft[1]), float(aft[4]) - float(lay["floor"])), "plank": _plank_mesh(float(lay["ramp"][0]) - 0.2, _ext_len(lay)),
		"leaf": _leaf_mesh(float(lay["lock"][1]), float(lay["lock"][2])), "layout": lay}
	if lay.has("marks"):
		out["pieces"] = _pieces(rooms, lay["marks"])
		lay.erase("marks")
	return out


## (Split) What's drawn from here on is the piece `name` (the layout's "marks": [[name, the triangle it starts at]...]) -
## the game's builds have none: nothing.
static func _mark(m: EmpireKit.Mesher, lay: Dictionary, name: String) -> void:
	if lay.has("marks"):
		(lay["marks"] as Array).append([name, m.n])


## (Split) The rooms' arrays `a` cut where `marks` say: {name: arrays} (a name marked more than once: its stretches joined).
static func _pieces(a: Array, marks: Array) -> Dictionary:
	var by := {}
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in marks.size():
		var t0 := int(marks[i][1]) * 3
		var t1 := int(marks[i + 1][1]) * 3 if i + 1 < marks.size() else vs.size()
		if t1 <= t0:
			continue
		var g := []
		g.resize(Mesh.ARRAY_MAX)
		for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
			if a[ch] != null and a[ch].size() == vs.size():
				g[ch] = a[ch].slice(t0, t1)
		var k := str(marks[i][0])
		if not by.has(k):
			by[k] = []
		(by[k] as Array).append(g)
	var out := {}
	for k in by:
		out[k] = ShipKit.joined(by[k])
	return out


# --- The layout: the rooms in the hull as it's shaped ------------------------------------------------

## The rooms as the ship's properties and their own lay them out (`v` the values - {} the game's): {floor, rooms
## [[name, half width, z from, z to, ceiling]...], lock [z, half width, height], ramp [half width, hinge z, length],
## walls (where ROOMS' walls are now), stretch [the nose's, the tail's], same (true: as the constants have them), v
## (every value)}.
static func layout(v := {}) -> Dictionary:
	var vals := {}
	for c: Array in PROPS:
		for r: Array in c[1]:
			vals[r[0]] = r[1]
	vals.merge(v, true)
	var f: Dictionary = MinoanShip.fit(v)
	var door: Array = f["door"]
	var fl: float = door[1]   # (the deck: level with the doorway's sill)
	var k: Array = f["z"]
	var zf := func(z: float) -> float: return z * (float(k[0]) if z < 0.0 else float(k[1]))
	var w: Array = [zf.call(ROOMS[0][2]), zf.call(ROOMS[1][2]) + float(vals["bridge_length"]), zf.call(ROOMS[2][2]) + float(vals["quarters_length"]),
		zf.call(ROOMS[3][2]) - float(vals["airlock_length"]), f["tail"]]
	w[1] = maxf(float(w[1]), float(w[0]) + 4.0)
	w[2] = maxf(float(w[2]), float(w[1]) + 4.0)
	w[3] = minf(maxf(float(w[3]), float(w[2]) + 4.0), float(w[4]) - 2.4)
	var lift := [vals["bridge_ceiling"], vals["quarters_ceiling"], vals["hold_ceiling"]]
	var rooms: Array = []
	for i in 3:
		var r: Array = ROOMS[i]
		var g := MinoanShip.grown(f, (float(w[i]) + float(w[i + 1])) * 0.5)   # (the hull grown round it: the room with it)
		rooms.append([r[0], float(r[1]) + g.x, w[i], w[i + 1], maxf(float(r[4]) + g.y + float(lift[i]), fl + 2.1)])
	rooms.append([ROOMS[3][0], door[0], w[3], w[4], door[2]])   # (the boarding bay: the doorway's width and height)
	var walls: Array = []
	for r: Array in ROOMS:
		walls.append(r[2])
	walls.append(ROOMS[3][3])
	var same: bool = rooms == ROOMS and fl == FLOOR and w == walls
	var lock := [w[3], minf(float(vals["inner_door_width"]), float(door[0]) - 0.6), minf(float(vals["inner_door_height"]), float(door[2]) - fl - 0.1)]
	return {"floor": fl, "rooms": rooms, "lock": lock, "ramp": RAMP.duplicate() if same else [float(door[0]) - 0.4, w[4], RAMP[2]],
		"walls": w, "from": walls, "stretch": k, "same": same, "v": vals}


## Point `p` of the rooms as the constants have them where it is in `lay`: along the ship as the walls moved, out
## to the side as its room widened, up as the deck rose (`up`: as its room's ceiling did - hung from it).
static func place(lay: Dictionary, p: Vector3, up := false) -> Vector3:
	if bool(lay["same"]):
		return p
	var a: Array = lay["from"]
	var b: Array = lay["walls"]
	var i := 0
	while i < 3 and p.z >= float(a[i + 1]):
		i += 1
	var z := p.z
	if p.z < float(a[0]):
		z = float(b[0]) + (p.z - float(a[0])) * float(lay["stretch"][0])
	elif p.z > float(a[4]):
		z = float(b[4]) + (p.z - float(a[4])) * float(lay["stretch"][1])
	else:
		z = lerpf(float(b[i]), float(b[i + 1]), (p.z - float(a[i])) / (float(a[i + 1]) - float(a[i])))
	var r0: Array = ROOMS[i]
	var r1: Array = lay["rooms"][i]
	var x := p.x + signf(p.x) * (float(r1[1]) - float(r0[1])) * clampf(absf(p.x) / float(r0[1]), 0.0, 1.0)
	var y := p.y + ((float(r1[4]) - float(r0[4])) if up else (float(lay["floor"]) - FLOOR))
	return Vector3(x, y, z)


## How much wider (each side) room `i` is than ROOMS has it.
static func _wider(lay: Dictionary, i: int) -> float:
	return 0.0 if bool(lay["same"]) else float(lay["rooms"][i][1]) - float(ROOMS[i][1])


## How much longer room `i` is than ROOMS has it (x its own).
static func _longer(lay: Dictionary, i: int) -> float:
	if bool(lay["same"]):
		return 1.0
	return (float(lay["rooms"][i][3]) - float(lay["rooms"][i][2])) / (float(ROOMS[i][3]) - float(ROOMS[i][2]))


# --- The rooms' mesh ---------------------------------------------------------------

## The rooms' mesh arrays (`lay`: layout's - none: the game's).
static func dress(lay := {}) -> Array:
	if lay.is_empty():
		lay = layout()
	var m := EmpireKit.Mesher.new()
	_shell(m, lay)
	_bridge(m, lay)
	_quarters(m, lay)
	_bay(m, lay)
	_lock(m, lay)
	return m.arrays()


## Floors, ceilings, walls (open where the rooms join; the bridge's front open
## above its consoles - the windows in the nose), ribs, lamps, trims.
static func _shell(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var rooms: Array = lay["rooms"]
	var fl: float = lay["floor"]
	var rs := float(v["rib_size"])
	var wb := float(v["wall_band"])
	var dl := float(v["deck_lamps"])
	var cl := float(v["ceiling_lamps"])
	for i in rooms.size():
		var r: Array = rooms[i]
		var hw: float = r[1]
		var z0: float = r[2]
		var z1: float = r[3]
		var ceil: float = r[4]
		var h := ceil - fl
		var mid := (z0 + z1) * 0.5
		var len := z1 - z0
		m.boxat(Vector3(hw * 2.0, 0.2, len), Vector3(0, fl - 0.1, mid), EmpireKit.IRON)
		m.boxat(Vector3(hw * 2.0, 0.2, len), Vector3(0, ceil + 0.1, mid), EmpireKit.IRON)
		for side in [-1.0, 1.0]:
			m.boxat(Vector3(0.2, h, len), Vector3(side * (hw + 0.1), fl + h * 0.5, mid), EmpireKit.MAIN)
			if wb > 0.0:
				m.boxat(Vector3(0.05, 0.14 * wb, len), Vector3(side * hw, fl + 1.05, mid), EmpireKit.ACCENT)     # (a red band)
			if dl > 0.0:
				m.boxat(Vector3(0.12 * dl, 0.04, len - 0.4), Vector3(side * (hw - 0.06 * dl), fl + 0.02, mid), EmpireKit.LAMP)   # (the deck's edge lit)
		# Ribs across, lamps between them.
		var n := maxi(2, int(len / float(v["rib_pitch"])))
		for k in n + 1:
			var z := z0 + 0.2 + (len - 0.4) * k / n
			for side in [-1.0, 1.0]:
				m.boxat(Vector3(0.3 * rs, h, 0.35 * rs), Vector3(side * (hw - 0.15 * rs), fl + h * 0.5, z), EmpireKit.STEEL)
			m.boxat(Vector3(hw * 2.0, 0.28 * rs, 0.35 * rs), Vector3(0, ceil - 0.14 * rs, z), EmpireKit.STEEL)
			if k < n and cl > 0.0:
				for side in [-1.0, 1.0]:
					m.boxat(Vector3(0.5 * cl, 0.06, len / n - 0.9), Vector3(side * hw * 0.45, ceil - 0.03, z + (len - 0.4) / n * 0.5), EmpireKit.LAMP)
		# End walls, open where the next room joins (the tail: its door; the bridge's front: the windows).
		for e in [[z0, i - 1], [z1, i + 1]]:
			if e[1] >= rooms.size():
				continue
			if e[1] < 0:
				m.boxat(Vector3(hw * 2.0, 1.0, 0.2), Vector3(0, fl + 0.5, e[0]), EmpireKit.MAIN)
				var wp := float(v["window_posts"])
				for sx in [-wp, wp]:   # (the windows' posts)
					m.boxat(Vector3(0.22, h - 1.0, 0.22), Vector3(sx, fl + 1.0 + (h - 1.0) * 0.5, e[0]), EmpireKit.STEEL)
				continue
			var other_hw := minf(rooms[e[1]][1], hw)
			var other_ceil := minf(rooms[e[1]][4], ceil)
			if other_hw < hw:
				for side in [-1.0, 1.0]:
					m.boxat(Vector3(hw - other_hw, h, 0.2), Vector3(side * (hw + other_hw) * 0.5, fl + h * 0.5, e[0]), EmpireKit.MAIN)
			if other_ceil < ceil:
				m.boxat(Vector3(other_hw * 2.0, ceil - other_ceil, 0.2), Vector3(0, (ceil + other_ceil) * 0.5, e[0]), EmpireKit.MAIN)
	# The nose under the windows (not walked): a lower deck, consoles facing back.
	var w0 := _wider(lay, 0)
	m.boxat(Vector3(9.0 + w0 * 2.0, 0.2, 2.6), place(lay, Vector3(0, FLOOR - 0.1, -21.3)), EmpireKit.IRON)
	m.boxat(Vector3(6.0 + w0 * 2.0, 0.2, 2.6), place(lay, Vector3(0, FLOOR - 0.1, -23.9)), EmpireKit.IRON)
	for sx in [-1.0, 1.0]:
		_mark(m, lay, "nose_console_" + ("R" if sx > 0.0 else "L"))
		m.boxat(Vector3(2.4, 0.8, 0.7), place(lay, Vector3(sx * 1.8, FLOOR + 0.4, -23.2)), EmpireKit.IRON)
		m.panel(place(lay, Vector3(sx * 1.8, FLOOR + 0.95, -22.9)), Vector3(1.0, 0, 0), Vector3(0, -0.15, 0.2), EmpireKit.SCREEN, Vector3(0, 0.8, 0.6))
	_mark(m, lay, "shell")
	# The tail's door frame, lamps up its sides.
	var aft: Array = rooms[rooms.size() - 1]
	var dz: float = aft[3]
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.1, float(aft[4]) - fl - 0.3, 0.12), Vector3(sx * (float(aft[1]) - 0.1), (float(aft[4]) + fl) * 0.5, dz - 0.2), EmpireKit.LAMP)
	m.boxat(Vector3(float(aft[1]) * 2.0, 0.04, 0.6), Vector3(0, fl + 0.01, dz - 0.4), EmpireKit.HAZARD)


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
	if s <= 0.0:
		return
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
	if w <= 0.0:
		return
	var right := facing.cross(Vector3.UP).normalized() * w
	m.panel(at, right, Vector3(0, -h, 0), EmpireKit.BANNER, facing)
	m.cyl(at + Vector3(0, h + 0.06, 0) - right * 1.15, at + Vector3(0, h + 0.06, 0) + right * 1.15, 0.035, 0.035, EmpireKit.STEEL, 6)


static func _bridge(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var fl: float = lay["floor"]
	var bs := float(v["banner_size"])
	var ps := float(v["plants"])
	# The dais, its lit rim, the throne.
	var seat := place(lay, SEAT)
	var ds := float(v["dais_size"])
	_mark(m, lay, "dais")
	m.cyl(seat, seat + Vector3(0, 0.1, 0), 2.4 * ds, 2.4 * ds, EmpireKit.STEEL, 40)
	m.cyl(seat + Vector3(0, 0.02, 0), seat + Vector3(0, 0.08, 0), 2.43 * ds, 2.43 * ds, EmpireKit.LAMP, 40, false)
	m.cyl(seat + Vector3(0, 0.1, 0), seat + Vector3(0, 0.16, 0), 1.5 * ds, 1.5 * ds, EmpireKit.IRON, 32)
	for k in 4:   # (lamps round its foot)
		var a := TAU * (k + 0.5) / 4.0
		m.boxat(Vector3(0.5, 0.14, 0.18), seat + Vector3(cos(a) * 2.5 * ds, 0.07, sin(a) * 2.5 * ds), EmpireKit.LAMP, -a)
	_mark(m, lay, "throne")
	_chair(m, seat + Vector3(0, 0.16, 0), float(v["throne_size"]), true)
	# The consoles under the windows, the crew's seats at them.
	var w0 := _wider(lay, 0)
	_mark(m, lay, "bridge_console")
	m.boxat(Vector3(9.8 + w0 * 2.0, 0.95, 0.9), place(lay, Vector3(0, FLOOR + 0.475, -19.35)), EmpireKit.STEEL)
	m.boxat(Vector3(9.8 + w0 * 2.0, 0.06, 0.95), place(lay, Vector3(0, FLOOR + 0.97, -19.35)), EmpireKit.IRON)
	m.boxat(Vector3(9.6 + w0 * 2.0, 0.05, 0.05), place(lay, Vector3(0, FLOOR + 0.2, -18.88)), EmpireKit.LAMP)
	var xs: Array = [-3.6, -1.2, 1.2, 3.6]
	var nsc := int(v["console_screens"])
	if nsc != 4:
		xs = []
		for i in nsc:
			xs.append(lerpf(-3.6, 3.6, (i + 0.5) / nsc) if nsc == 1 else lerpf(-3.6, 3.6, float(i) / (nsc - 1)))
	for x: float in xs:
		m.panel(place(lay, Vector3(x, FLOOR + 1.25, -19.45)), Vector3(minf(1.0, 4.0 / nsc), 0, 0), Vector3(0, -0.24, -0.12), EmpireKit.SCREEN, Vector3(0, 0.45, 1))
	var seats: Array = [-2.6, 2.6]
	var cs := int(v["crew_seats"])
	if cs != 2:
		seats = []
		for i in cs:
			seats.append((i - (cs - 1) * 0.5) * 2.4)
	for i in seats.size():
		_mark(m, lay, "crew_seat%d" % i)
		_chair(m, place(lay, Vector3(float(seats[i]), FLOOR, -17.6)), 0.85)
	# The banners, the plants, the hologram's pedestal.
	for sx in [-1.0, 1.0]:
		var sd := "R" if sx > 0.0 else "L"
		_mark(m, lay, "bridge_banner_" + sd)
		_banner(m, place(lay, Vector3(sx * 5.15, 0.75, -14.2)), Vector3(-sx, 0, 0), 0.75 * bs, 1.3 * bs)
		_mark(m, lay, "bridge_plant_" + sd)
		_plant(m, place(lay, Vector3(sx * 4.5, FLOOR, -9.8)), ps)
	_mark(m, lay, "star_map")
	var holo := place(lay, HOLO)
	var hs := float(v["holo_size"])
	m.cyl(holo, holo + Vector3(0, 0.9 * hs, 0), 0.7 * hs, 0.5 * hs, EmpireKit.STEEL, 20)
	m.cyl(holo + Vector3(0, 0.9 * hs, 0), holo + Vector3(0, 0.98 * hs, 0), 0.62 * hs, 0.62 * hs, EmpireKit.LAMP, 20)
	m.disc(holo + Vector3(0, 0.985 * hs, 0), Vector3.UP, Vector3.FORWARD, 0.55 * hs, EmpireKit.SCREEN, 24)
	# The other terminals.
	for t in TERMINALS:
		if t[0] == "Star Map" or float(t[2].z) > 0.0:
			continue
		_mark(m, lay, str(t[0]).to_snake_case())
		_console(m, place(lay, t[2] + Vector3(0, FLOOR, 0)), signf(t[2].x))
	# The floor's medallion; the runner into the quarters.
	if float(v["medallion"]) > 0.0:
		_mark(m, lay, "medallion")
		m.disc(place(lay, Vector3(0, FLOOR + 0.012, -10.4)), Vector3.UP, Vector3.FORWARD, float(v["medallion"]), EmpireKit.ROUNDEL, 32)
	var rug := float(v["rug_size"])
	if rug > 0.0:
		_mark(m, lay, "runner")
		m.panel(place(lay, Vector3(0, FLOOR + 0.01, -5.0)), Vector3(0.7 * rug, 0, 0), Vector3(0, 0, 4.2 * _longer(lay, 1)), EmpireKit.CLOTH, Vector3.UP, 1.0)


static func _quarters(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var ps := float(v["plants"])
	var w1 := _wider(lay, 1)
	# The arch from the bridge: a lintel with a red band.
	var al := float(v["arch_lintel"])
	_mark(m, lay, "arch")
	m.boxat(Vector3(7.6 + w1 * 2.0, al, 0.3), place(lay, Vector3(0, 1.8 + (0.4 - al) * 0.5, -8.9), true), EmpireKit.STEEL)
	m.panel(place(lay, Vector3(0, 1.8, -9.06), true), Vector3(3.6 + w1, 0, 0), Vector3(0, -0.14, 0), EmpireKit.CLOTH, Vector3(0, 0, -1), 1.0)
	# The bed (head to the front wall), its lamp, the shelves.
	var bed := place(lay, Vector3(-2.65, FLOOR, -6.6))
	var bz := float(v["bed_size"])
	_mark(m, lay, "bed")
	m.boxat(Vector3(1.9, 0.42, 2.5) * bz, bed + Vector3(0, 0.21, 0) * bz, EmpireKit.STEEL)
	m.boxat(Vector3(1.8, 0.22, 2.4) * bz, bed + Vector3(0, 0.53, 0) * bz, EmpireKit.LEATHER)
	m.boxat(Vector3(1.84, 0.06, 1.5) * bz, bed + Vector3(0, 0.66, 0.45) * bz, EmpireKit.CLOTH)
	for sx in [-0.45, 0.45]:
		m.boxat(Vector3(0.7, 0.14, 0.42) * bz, bed + Vector3(sx, 0.7, -0.9) * bz, EmpireKit.LEATHER)
	m.boxat(Vector3(1.9, 1.0, 0.16) * bz, bed + Vector3(0, 0.6, -1.32) * bz, EmpireKit.CLOTH)
	_mark(m, lay, "bedside_lamp")
	m.boxat(Vector3(0.5, 0.5, 0.5), bed + Vector3(1.25, 0.25, -1.0) * bz, EmpireKit.STEEL)
	m.cyl(bed + Vector3(1.25 * bz, 0.5, -1.0 * bz), bed + Vector3(1.25 * bz, 0.85, -1.0 * bz), 0.04, 0.04, EmpireKit.STEEL, 6)
	m.boxat(Vector3(0.22, 0.2, 0.22), bed + Vector3(1.25 * bz, 0.92, -1.0 * bz), EmpireKit.LAMP)
	_mark(m, lay, "shelves")
	for k in int(v["shelf_rows"]):
		var y := FLOOR + 0.8 + k * 0.5
		m.boxat(Vector3(0.36, 0.05, 2.2), place(lay, Vector3(-3.6, y, -2.8)), EmpireKit.STEEL)
		for j in 4:
			m.boxat(Vector3(0.22, 0.2 + 0.08 * ((j + k) % 3), 0.18), place(lay, Vector3(-3.55, y + 0.13, -3.6 + j * 0.5 + k * 0.1)), [EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.LEATHER, EmpireKit.IRON][(j + k) % 4])
	# The couch, a low table, a plant, the rug.
	var couch := place(lay, Vector3(2.85, FLOOR, -4.6))
	var cl := float(v["couch_length"])
	_mark(m, lay, "couch")
	m.boxat(Vector3(0.9, 0.42, cl), couch + Vector3(0, 0.21, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.84, 0.18, 2.4 + (cl - 2.6)), couch + Vector3(-0.02, 0.51, 0), EmpireKit.LEATHER)
	m.boxat(Vector3(0.22, 0.7, cl), couch + Vector3(0.38, 0.75, 0), EmpireKit.CLOTH)
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(0.9, 0.62, 0.2), couch + Vector3(0, 0.45, sz * cl * 0.5), EmpireKit.CLOTH)
	_mark(m, lay, "table")
	m.boxat(Vector3(0.7, 0.36, 1.2), place(lay, Vector3(1.5, FLOOR + 0.18, -4.6)), EmpireKit.STEEL)
	_mark(m, lay, "quarters_plant_R")
	_plant(m, place(lay, Vector3(3.1, FLOOR, -1.2)), 0.9 * ps)
	_mark(m, lay, "quarters_plant_L")
	_plant(m, place(lay, Vector3(-3.2, FLOOR, -8.3)), 0.8 * ps)
	var rug := float(v["rug_size"])
	if rug > 0.0:
		_mark(m, lay, "rug")
		m.panel(place(lay, Vector3(-1.2, FLOOR + 0.012, -4.2)), Vector3(1.0 * rug, 0, 0), Vector3(0, 0, 1.6 * rug), EmpireKit.CLOTH, Vector3.UP, 1.0)
	var bs := float(v["banner_size"])
	_mark(m, lay, "quarters_banner")
	_banner(m, place(lay, Vector3(0, 0.6, 1.82)), Vector3(0, 0, -1), 0.55 * bs, 0.9 * bs)   # (over the way into the bay - hung high)


static func _bay(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var fl: float = lay["floor"]
	var w2 := _wider(lay, 2)
	for t in TERMINALS:
		if float(t[2].z) > 0.0:
			_mark(m, lay, str(t[0]).to_snake_case())
			_console(m, place(lay, t[2] + Vector3(0, FLOOR, 0)), signf(t[2].x))
	# The crane: rails overhead, its bridge, a crate on the hook (all hung from the ceiling).
	if int(v["crane"]) == 0:
		var cz := float(v["crane_position"])
		_mark(m, lay, "crane")
		for sx in [-2.2, 2.2]:
			m.boxat(Vector3(0.25, 0.3, 15.0 * _longer(lay, 2)), place(lay, Vector3(sx, 2.45, 10.0), true), EmpireKit.STEEL)
		m.boxat(Vector3(5.0 + w2 * 2.0, 0.35, 0.5), place(lay, Vector3(0, 2.2, cz), true), EmpireKit.ACCENT)
		m.boxat(Vector3(0.6, 0.4, 0.6), place(lay, Vector3(0.4, 1.9, cz), true), EmpireKit.IRON)
		for sx in [0.1, 0.7]:
			m.cyl(place(lay, Vector3(sx, 1.7, cz), true), place(lay, Vector3(sx, 1.15, cz), true), 0.025, 0.025, EmpireKit.IRON, 4, false)
		_mark(m, lay, "crane_crate")
		EmpireKit.crate(m, place(lay, Vector3(0.4, 0.45, cz), true), Vector3(1.3, 0.7, 1.0))
	# Hazard stripes round the bay's floor, its banner.
	var hz := float(v["hazard_lines"])
	_mark(m, lay, "shell")
	if hz > 0.0:
		var same := bool(lay["same"])
		m.boxat(Vector3(10.4 + w2 * 2.0, 0.02, hz), Vector3(0, fl + 0.01, 2.4 if same else float(lay["rooms"][2][2]) + 0.4), EmpireKit.HAZARD)
		m.boxat(Vector3(10.4 + w2 * 2.0, 0.02, hz), Vector3(0, fl + 0.01, 17.6 if same else float(lay["rooms"][2][3]) - 0.4), EmpireKit.HAZARD)
	var bs := float(v["banner_size"])
	_mark(m, lay, "bay_banner_L")
	_banner(m, place(lay, Vector3(-5.25, 1.1, 11.0)), Vector3(1, 0, 0), 0.7 * bs, 1.3 * bs)
	_mark(m, lay, "bay_banner_R")
	_banner(m, place(lay, Vector3(5.25, 1.1, 11.0)), Vector3(-1, 0, 0), 0.7 * bs, 1.3 * bs)


## The boarding bay: the wall across from the hold with its doorway (the inner door's leaves:
## CosmosShipInterior slides them), its frame and hazard sill, a warning light over each door, the
## controls beside the inner one; suit lockers along one wall (helmets over them), a bench and packs
## along the other, handrails.
static func _lock(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var fl: float = lay["floor"]
	var aft: Array = lay["rooms"][3]
	var z: float = lay["lock"][0]
	var dw: float = lay["lock"][1]
	var hw: float = aft[1]
	var ceil: float = aft[4]
	var top: float = fl + float(lay["lock"][2])
	_mark(m, lay, "bulkhead")
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(hw - dw, ceil - fl, 0.2), Vector3(sx * (hw + dw) * 0.5, (ceil + fl) * 0.5, z), EmpireKit.MAIN)
		m.boxat(Vector3(0.16, top - fl, 0.34), Vector3(sx * (dw + 0.08), (top + fl) * 0.5, z), EmpireKit.STEEL)
		m.boxat(Vector3(0.05, top - fl - 0.3, 0.05), Vector3(sx * (dw + 0.08), (top + fl) * 0.5, z + 0.19), EmpireKit.LAMP)
	m.boxat(Vector3(dw * 2.0, ceil - top, 0.2), Vector3(0, (ceil + top) * 0.5, z), EmpireKit.MAIN)
	m.boxat(Vector3(dw * 2.0 + 0.32, 0.16, 0.34), Vector3(0, top + 0.08, z), EmpireKit.STEEL)
	m.boxat(Vector3(dw * 2.0, 0.02, 0.5), Vector3(0, fl + 0.011, z), EmpireKit.HAZARD)
	m.tone = EmpireKit.LAMP_RED
	for lz in [z + 0.24, float(aft[3]) - 0.5]:
		_mark(m, lay, "warning_light_inner" if lz < z + 1.0 else "warning_light_outer")
		ShipKit._box_col(m, Vector3(0.7, 0.12, 0.12), Transform3D(Basis.IDENTITY, Vector3(0, top + 0.26 if lz < z + 1.0 else ceil - 0.08, lz)), m._c(EmpireKit.LAMP, 0.5))
	m.tone = 0.0
	# (the inner door's controls)
	_mark(m, lay, "door_controls")
	m.boxat(Vector3(0.36, 0.5, 0.08), Vector3(dw + 0.62, fl + 1.35, z + 0.14), EmpireKit.IRON)
	m.panel(Vector3(dw + 0.62, fl + 1.4, z + 0.185), Vector3(-0.14, 0, 0), Vector3(0, -0.15, 0), EmpireKit.SCREEN, Vector3(0, 0, 1))
	m.tone = EmpireKit.LAMP_GREEN
	m.boxat(Vector3(0.07, 0.07, 0.03), Vector3(dw + 0.62, fl + 1.16, z + 0.19), EmpireKit.LAMP)
	m.tone = 0.0
	# Suit lockers along the left wall, helmets on the shelf over them.
	var b0: Array = BLOCKS[0] if bool(lay["same"]) else [-hw, z + 0.7, -hw + 0.54, float(aft[3]) - 0.5]
	var lp := float(v["locker_pitch"])
	var n := int((float(b0[3]) - float(b0[1])) / lp)
	var lw := 0.6 + (lp - 0.64)
	for i in n:
		var lz := float(b0[1]) + (i + 0.5) * lp
		var x := -(hw - 0.27)
		_mark(m, lay, "lockers")
		m.boxat(Vector3(0.5, 2.0, lw), Vector3(x, fl + 1.0, lz), EmpireKit.STEEL)
		m.boxat(Vector3(0.02, 1.8, 0.52 + (lp - 0.64)), Vector3(x + 0.255, fl + 1.0, lz), EmpireKit.MAIN)
		m.boxat(Vector3(0.025, 0.12, 0.52 + (lp - 0.64)), Vector3(x + 0.26, fl + 1.5, lz), EmpireKit.ACCENT)
		m.boxat(Vector3(0.03, 0.22, 0.04), Vector3(x + 0.27, fl + 1.05, lz + 0.19), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_GREEN if i % 3 != 1 else EmpireKit.LAMP_RED
		m.boxat(Vector3(0.02, 0.04, 0.04), Vector3(x + 0.27, fl + 1.78, lz - 0.19), EmpireKit.LAMP)
		m.tone = 0.0
		if int(v["helmets"]) == 0:
			_mark(m, lay, "helmet%d" % i)
			ShipKit.dome(m, Vector3(x, fl + 2.02, lz), 0.18, EmpireKit.LEATHER if i % 2 == 0 else EmpireKit.STEEL, Vector3.UP, 1.0, 8)
	# A bench along the right wall, packs under it; a rail over it.
	var b1: Array = BLOCKS[1] if bool(lay["same"]) else [hw - 0.5, z + 0.9, hw, float(aft[3]) - 0.9]
	var bk := float(v["bench_size"])
	var bl := (float(b1[3]) - float(b1[1])) * bk
	var bz := (float(b1[1]) + float(b1[3])) * 0.5
	var bx := hw - 0.27
	_mark(m, lay, "bench")
	m.boxat(Vector3(0.46, 0.08, bl), Vector3(bx, fl + 0.44, bz), EmpireKit.STEEL)
	m.boxat(Vector3(0.42, 0.08, bl - 0.06), Vector3(bx, fl + 0.51, bz), EmpireKit.LEATHER)
	for e in [-1.0, 1.0]:
		m.boxat(Vector3(0.42, 0.42, 0.06), Vector3(bx, fl + 0.21, bz + e * (bl * 0.5 - 0.08)), EmpireKit.STEEL)
	_mark(m, lay, "pack0")
	m.boxat(Vector3(0.3, 0.26, 0.42), Vector3(bx, fl + 0.13, bz - bl * 0.2), EmpireKit.CLOTH)
	_mark(m, lay, "pack1")
	m.boxat(Vector3(0.3, 0.22, 0.36), Vector3(bx, fl + 0.11, bz + bl * 0.22), EmpireKit.LEATHER)
	_mark(m, lay, "handrail")
	m.cyl(Vector3(hw - 0.08, fl + 1.3, float(b1[1])), Vector3(hw - 0.08, fl + 1.3, float(b1[3])), 0.025, 0.025, EmpireKit.STEEL, 6)


## One leaf of the boarding bay's inner door (its inner edge at x 0, along +x): steel, a band of the accent,
## a window, a handle, a hazard edge. `w`: the doorway's half width, `ht` its height.
static func _leaf_mesh(w: float = LOCK[1], ht: float = LOCK[2]) -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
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


## How long the second part is (with the door, the ramp's whole length; a little overlap). `lay`: layout's
## (none: the game's).
static func _ext_len(lay := {}) -> float:
	if lay.is_empty():
		var aft: Array = ROOMS[ROOMS.size() - 1]
		return RAMP[2] - (float(aft[4]) - FLOOR) + 0.3
	return float(lay["ramp"][2]) - (float(lay["rooms"][3][4]) - float(lay["floor"])) + 0.3
