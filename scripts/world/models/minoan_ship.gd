class_name MinoanShip
extends RefCounted
## Your ship, a Minoan armoured hauler (~58 m), built with the ships' kit (ShipKit): a long smooth hull
## under raised armour plates (cream, worn, red bands), the bridge's windows wrapped over its nose, a raised
## spine with its masts and a radar, four engine nacelles at the back (two a side, stacked) on pylons, the
## triskelion on its flanks, lamps and lit windows in rows along it, running lights, cargo pods under the
## belly, the tail a doorway (the door and its ramp: CosmosShipInterior's) - and three landing legs that
## swing out of their bays (its moving parts: ShipRig poses them). Built as data (`build` - a worker's).

## The hull's envelope: [z, half width, top, bottom, chamfer] (ship space, metres, -z the nose) - the rooms
## inside are laid out within it (CosmosShipInterior; the skin rounds its corners a little outside it).
const HULL := [[-28.0, 1.8, 0.2, -1.2, 0.6], [-25.5, 4.8, 2.0, -2.4, 1.4], [-21.0, 6.8, 3.9, -3.0, 1.9],
	[-12.0, 7.4, 4.5, -3.1, 1.6], [4.0, 7.6, 4.6, -3.2, 1.6], [16.0, 7.2, 4.4, -3.0, 1.6], [22.4, 6.2, 3.8, -2.8, 1.6]]
const SPINE := [[-15.0, 1.0, 4.9, 3.8, 0.4], [-11.0, 3.2, 6.4, 3.8, 1.0], [9.0, 3.4, 6.6, 3.8, 1.0], [14.5, 2.4, 5.8, 3.8, 0.8]]
## The nacelles' middles (x, y): two a side.
const NACELLES := [Vector2(-10.1, -0.4), Vector2(10.1, -0.4), Vector2(-9.7, 5.0), Vector2(9.7, 5.0)]
const NACELLE_R := 2.5
const NOZZLE_Z := 29.2
const LENGTH := 58.0                     # (nose to nozzles)
const S := 29.0                          # (its half length: the kit's measure)
const GROUND := -4.4                     # the ground under it, landed (CosmosShip.GEAR)
## Its legs: [x, z] (one under the nose, a pair aft).
const LEGS := [[0.0, -18.0], [-5.5, 13.0], [5.5, 13.0]]
static var _entry := {}
## The tail's door (x half width, y from, y to) - the inside's aft room.
const DOOR := [3.4, -1.4, 2.0]


## The design (ShipKit.finish: "full" - as it flies, "core" - without its legs, "glass", "parts", "solid",
## "lay", "box") - "hull" the whole of it too.
static func build() -> Dictionary:
	var d := ShipKit.Design.new()
	d.S = S
	d.emp = Galaxy.HOME_EMPIRE
	d.big = true
	var m := d.core
	# The hull: the nose's upper faces glass (the bridge's windows), bands of red, a gold line.
	var secs: Array = []
	for s: Array in HULL:
		secs.append([float(s[0]) / S, float(s[1]) / S, float(s[2]) / S, float(s[3]) / S, (float(s[2]) + float(s[3])) * 0.5 / S, 4.8, 4.8])
	var n := ShipKit.RING
	var paint := func(z: float, t: float, _y: float) -> int:
		var f := t if t <= 0.5 else 1.0 - t
		if z < -21.0 / S and f < 5.0 / n:
			return -2
		if z > -12.4 / S and z < -10.6 / S and f < 0.44:
			return EmpireKit.ACCENT
		if z > 15.0 / S and z < 16.8 / S and f < 0.44:
			return EmpireKit.ACCENT
		if z > -20.9 / S and z < -20.3 / S and f < 0.44:
			return EmpireKit.GOLD
		if f > 0.43:
			return EmpireKit.IRON
		if z < -21.0 / S:
			return EmpireKit.ACCENT if f > 0.3 else EmpireKit.MAIN
		return EmpireKit.MAIN
	var h := ShipKit.fuselage(d, secs, paint, {"door": [DOOR[0], float(DOOR[2]) - float(DOOR[1]), DOOR[1]], "step": 0.06,
		"cuts": [-21.0 / S, -20.9 / S, -20.3 / S, -12.4 / S, -10.6 / S, 15.0 / S, 16.8 / S]})
	# (the windows' frames: steel ribs round the nose and along it)
	var tw := 5.0 / n
	for z in [-27.6, -25.5, -23.2, -21.0]:
		ShipKit.band(d, h, z - 0.09, z + 0.09, EmpireKit.STEEL, 0.07, 0.0, tw + 0.004)
	for t in [0.0, tw * 0.5, tw]:
		ShipKit.strip(d, h, t, -27.9, -21.0, 0.18, EmpireKit.STEEL, 5, 1.0, 0.07, t > 0.0)
	_plates(d, h)
	_tail(m)
	# The spine and its masts; the radar turning on it.
	var sp: Array = []
	for s: Array in SPINE:
		sp.append([float(s[0]) / S, float(s[1]) / S, float(s[2]) / S, float(s[3]) / S, (float(s[3]) + 0.5) / S, 3.6, 8.0])
	var hs := ShipKit.fuselage(d, sp, func(z: float, t: float, _y: float) -> int:
		var f := t if t <= 0.5 else 1.0 - t
		if f > 0.4:
			return EmpireKit.IRON
		if z > -4.0 / S and z < 3.0 / S and f > 0.16:
			return EmpireKit.ACCENT
		return EmpireKit.MAIN, {"step": 0.08})
	ShipKit.windows(d, hs, 5.2, -9.0, 8.0, 2.4, 1.2, 0.45)
	ShipKit.strip(d, hs, 0.3, -10.0, 8.0, 0.12, EmpireKit.LAMP, 7, 0.6, 0.03)
	for mast in [[-3.0, 4.2, 0.12, 0.2], [-1.2, 2.8, 0.1, 0.0], [0.8, 2.0, 0.09, 0.0]]:
		ShipKit.mast(m, Vector3(0.6, hs.top(mast[0]) - 0.1, mast[0]), Vector3.UP, mast[1], mast[2], EmpireKit.LAMP_RED, mast[3])
	m.boxat(Vector3(2.2, 0.5, 4.0), Vector3(0, hs.top(4.0) + 0.1, 4.0), EmpireKit.IRON)
	m.boxat(Vector3(1.4, 0.4, 2.0), Vector3(-1.0, hs.top(-6.0) + 0.05, -6.0), EmpireKit.IRON)
	ShipKit.radar(d, Vector3(0, hs.top(4.0) + 0.3, 4.6), 1.1)
	ShipKit.dome(m, Vector3(-1.0, hs.top(-6.0) + 0.2, -6.0), 0.55, EmpireKit.STEEL)
	ShipKit.lamp(m, Vector3(0, hs.top(10.0) + 0.15, 10.0), 0.12, EmpireKit.LAMP_WHITE, 0.3)
	# The flanks: the roundels, the lamps in rows, the lit windows (the bridge's, the quarters'), vents, hatches.
	ShipKit.roundel(d, h, 7.0, 0.25, 2.2)
	ShipKit.strip(d, h, 0.37, -22.0, 20.0, 0.14, EmpireKit.LAMP, 14, 0.55, 0.05)
	ShipKit.windows(d, h, 2.1, -18.8, -12.6, 2.0, 1.4, 0.5)
	ShipKit.windows(d, h, 0.9, -8.0, 1.6, 2.4, 1.1, 0.45)
	ShipKit.vent(d, h, -9.0, 0.31, 2.4, 1.0)
	ShipKit.vent(d, h, 12.0, 0.2, 2.6, 0.9)
	ShipKit.hatch(d, h, 2.4, 0.24, 1.3, 2.0, EmpireKit.IRON)
	ShipKit.hatch(d, h, -16.0, 0.0, 1.4, 1.4, EmpireKit.STEEL, false)
	for z in [-22.5, 19.5]:
		ShipKit.rcs(d, h, z, 0.18, 0.7)
		ShipKit.rcs(d, h, z, 0.36, 0.7)
	ShipKit.lamp(m, h.pt(0.0, 0.75) + Vector3(-0.15, 0, 0), 0.16, EmpireKit.LAMP_RED)
	ShipKit.lamp(m, h.pt(0.0, 0.25) + Vector3(0.15, 0, 0), 0.16, EmpireKit.LAMP_GREEN)
	ShipKit.lamp(m, Vector3(0, h.bot(-8.0) - 0.12, -8.0), 0.14, EmpireKit.LAMP_RED, 0.8)
	# The belly: pods, their lamp.
	for pod in [[-15.0, 9.0, 6.4], [-2.0, 10.0, 7.6], [11.0, 9.0, 6.8]]:
		m.boxat(Vector3(pod[2], 0.8, pod[1]), Vector3(0, -3.5, pod[0]), EmpireKit.IRON)
		m.boxat(Vector3(pod[2] - 1.0, 0.1, pod[1] - 1.0), Vector3(0, -3.92, pod[0]), EmpireKit.LAMP if int(pod[0]) == -2 else EmpireKit.IRON)
		for sx in [-1.0, 1.0]:
			m.boxat(Vector3(0.12, 0.5, float(pod[1]) * 0.8), Vector3(sx * (float(pod[2]) * 0.5 + 0.04), -3.5, pod[0]), EmpireKit.STEEL)
	# The nacelles: on pylons from the flanks - cream cowls, a red band, a gold hoop, the nozzles.
	for nc: Vector2 in NACELLES:
		var sx := signf(nc.x)
		var r := NACELLE_R
		ShipKit.nacelle(d, nc.x, nc.y, 9.5, NOZZLE_Z, r, EmpireKit.MAIN, EmpireKit.ACCENT)
		var from := Vector3(sx * (h.hw_at(18.5, clampf(nc.y, -2.0, 3.4)) - 0.4), clampf(nc.y, -2.0, 3.4), 18.5)
		ShipKit.pylon(m, from, Vector3(nc.x - sx * r * 0.7, nc.y, 18.5), 9.0, 1.3, EmpireKit.MAIN, EmpireKit.ACCENT)
		m.boxat(Vector3(0.1, 0.14, 5.0), Vector3(nc.x + sx * r * 1.06, nc.y, 21.0), EmpireKit.LAMP)
	# Its legs.
	d.lay["ground"] = GROUND
	for l: Array in LEGS:
		ShipKit.leg(d, h, l[0], l[1], 0.42, -1.0)
	var out := ShipKit.finish(d)
	out["hull"] = out["full"]
	return out


## Armour plates over the flanks and shoulders (raised, gaps between - the plating's seams), mostly cream,
## some red; none where the roundel is, the windows, the bands.
static func _plates(d: ShipKit.Design, h: ShipKit.Hull) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pick := func(i: int, r: int, z0: float, z1: float, n: int, side: bool) -> int:
		var zc := lerpf(z0, z1, (i + 0.5) / n)
		if side and absf(zc - 7.0) < 3.4 and r == 0:
			return -1   # (the roundel's place)
		if rng.randf() < 0.22:
			return -1   # (the bare hull showing)
		return EmpireKit.ACCENT if rng.randf() < 0.18 else EmpireKit.MAIN
	ShipKit.plates(d, h, -10.0, 14.6, 0.1, 0.2, 7, 1, func(i: int, r: int) -> int: return pick.call(i, r, -10.0, 14.6, 7, false), 0.1)
	ShipKit.plates(d, h, -9.6, 14.6, 0.205, 0.3, 8, 1, func(i: int, r: int) -> int: return pick.call(i, r, -9.6, 14.6, 8, true), 0.1)
	ShipKit.plates(d, h, -20.0, 21.6, 0.385, 0.44, 12, 1, func(i: int, r: int) -> int: return pick.call(i, r, -20.0, 21.6, 12, false), 0.1)
	ShipKit.plates(d, h, 17.2, 21.8, 0.1, 0.3, 2, 2, func(i: int, r: int) -> int: return pick.call(i, r, 17.2, 21.8, 2, false), 0.1)


## The hull as meshes (made once a run, shared): its rig's entry - "full" (as it flies), "core" (without its
## legs), "glass", "parts", "lay", "box".
static func meshes() -> Dictionary:
	if _entry.is_empty():
		var a: Dictionary = CosmosShip.hull_arrays()
		var e := {}
		for key in ["full", "core"]:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a[key])
			mesh.set_meta("verts", a["solid"])        # (its shape, landed: CosmosHullGrid's solid)
			mesh.set_meta("solid_id", "ship:yours")
			mesh.set_meta("seal", seal())             # (the tail's doorway closed - open only while its ramp's down)
			e[key] = mesh
		LodKit.later(e["full"], [a["full"]], 0, true)   # (its levels of detail, morphing - LodKit, LodMorph)
		var glass := ArrayMesh.new()
		glass.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a["glass"])
		glass.set_meta("hull_verts", a["glass"][Mesh.ARRAY_VERTEX])   # (its windows solid too: CosmosHullGrid)
		e["glass"] = glass
		var parts: Array = []
		for p: Dictionary in a["parts"]:
			var pm := ArrayMesh.new()
			pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p["arrays"])
			parts.append({"name": p["name"], "mesh": pm, "at": p["at"], "parent": p["parent"], "moves": p["moves"]})
		e["parts"] = parts
		e["lay"] = a["lay"]
		e["box"] = a["box"]
		_entry = e
	return _entry


## The tail's doorway as two triangles (ship space): what closes it for the hull's
## solid (CosmosHullGrid) - the door itself is the inside's.
static func seal() -> PackedVector3Array:
	var z: float = HULL[HULL.size() - 1][0]
	var x: float = DOOR[0]
	var a := Vector3(-x, DOOR[1], z)
	var b := Vector3(x, DOOR[1], z)
	var c := Vector3(x, DOOR[2], z)
	var d := Vector3(-x, DOOR[2], z)
	return PackedVector3Array([a, b, c, a, c, d])


## The tail: the door's frame, lit (the door itself the inside's), a beacon over it.
static func _tail(m: EmpireKit.Mesher) -> void:
	var z: float = HULL[HULL.size() - 1][0]
	var x: float = DOOR[0]
	var y0: float = DOOR[1]
	var y1: float = DOOR[2]
	m.boxat(Vector3(x * 2.0 + 0.6, 0.3, 0.3), Vector3(0, y1 + 0.15, z + 0.1), EmpireKit.STEEL)
	m.boxat(Vector3(x * 2.0 + 0.6, 0.12, 0.3), Vector3(0, y0 - 0.06, z + 0.1), EmpireKit.HAZARD)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.3, y1 - y0, 0.3), Vector3(sx * (x + 0.15), (y0 + y1) * 0.5, z + 0.1), EmpireKit.STEEL)
		m.boxat(Vector3(0.08, y1 - y0 - 0.4, 0.1), Vector3(sx * (x + 0.36), (y0 + y1) * 0.5, z + 0.12), EmpireKit.LAMP)
	ShipKit.lamp(m, Vector3(0, y1 + 0.42, z + 0.2), 0.11, EmpireKit.LAMP_RED, 0.5)
