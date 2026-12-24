extends CosmosNpcInterior
## Your ship's insides when it's a design of another hull than the Atrapos's (no class name - loaded by path:
## CosmosShip.FITTED): the rooms fitted to its fuselage as any ship's are (CosmosNpcInterior, TraderInteriorLook - the
## same for you as for whoever else flies it), and what your ship has over theirs - the pilot's seat is yours (E there
## takes the controls), your terminals (the star map by the helm, the inventory in the hold, the fabricator and the
## refinery in the engine room - or wherever there's room on a small one: a console each, its name over it), your cargo
## in its hold (the containers in its places, the cargo arm's contract), its door and ramp opened and shut by you (the
## hull's own - ShipRig poses them from door_t). In the ship's own space; the walker's deck as CosmosShipInterior's is:
## floor_y, ceiling_y, confine, terminal_near, at_seat, ramp_foot, foot_z, set_ramp, stack_cargo, set_lit.

const RAMP_SPEED := 0.4                # (the door letting down as the ramp: 2.5 s, as an NPC's - CosmosNpcShip._gear_step)
const TERM_GAP := 3.0                  # m between one terminal and the next, and from the pilot's seat, where there's room
## [label, what it opens - an Automaton tab (int) or a device ("refinery", "fabricator": DeviceMenu), the rooms it goes in
## (the first there is)] - CosmosShipInterior's TERMINALS, placed by the rooms this hull has.
const WANT := [["Star Map", 2, ["Bridge", "Cockpit", "Cabin"]], ["Inventory", 0, ["Cargo hold", "Engine room", "Crew quarters", "Bridge", "Cockpit", "Cabin"]],
	["Fabricator", "fabricator", ["Engine room", "Workshop", "Cargo hold", "Crew quarters", "Bridge", "Cockpit", "Cabin"]],
	["Refinery", "refinery", ["Engine room", "Workshop", "Cargo hold", "Crew quarters", "Bridge", "Cockpit", "Cabin"]]]

var ramp_end_y := 0.0                  # where the ground is under its foot (ship space - cw_foot.ramp_ground; the boarding check's)
var want_open := false
var door_t := 0.0                      # 0 shut .. 1 down: the hull's door and ramp (ShipRig.pose's "ramp")
var ramp_t := 0.0                      # (the same: CosmosShipInterior's two stages in one)
var ramp_down := false                 # (down: walkable)
var terminals: Array = []              # [label, tab or device, position (ship space, its deck's floor)]
var _lit_on := false


## Its door and ramp down (it opens over a couple of seconds) or up.
func set_ramp(down: bool) -> void:
	want_open = down


func ramp_open() -> bool:
	return door_t > 0.5


func _process(delta: float) -> void:
	door_t = move_toward(door_t, 1.0 if want_open else 0.0, delta * RAMP_SPEED)
	ramp_t = door_t
	ramp_down = door_t >= 0.99
	super(delta)


## Its rooms made now if their worker isn't done (you're boarding, a save resumed aboard).
func finish_now() -> void:
	if _task >= 0:
		Jobs.wait(_task)
		_task = -1
		_finish()


func _finish() -> void:
	super()
	if ramp_end_y == 0.0:
		ramp_end_y = foot.y
	_terminals()


## The ramp's foot (ship space) and its z.
func ramp_foot() -> Vector3:
	return Vector3(0, ramp_end_y if ramp_end_y != 0.0 else foot.y, foot.z)


func foot_z() -> float:
	return foot.z


func ramp_half_w() -> float:
	return ramp_hw


## Where the pilot's seat is (its deck's floor under it): yours - the bridge's, the cockpit's; a cabin too small for one,
## at its front.
func seat_at() -> Vector3:
	if pilot_pos != Vector3.INF:
		return pilot_pos
	if seat_pos != Vector3.INF:
		return seat_pos
	return Vector3(0, sill, z_fore + 1.2)


func at_seat(l: Vector3) -> bool:
	var s := seat_at()
	return ok and Vector2(l.x - s.x, l.z - s.z).length() < 1.8 and absf(l.y - s.y) < 1.4


## The deck at `l` (CosmosShipInterior's word for it).
func deck_at(l: Vector3) -> int:
	return level_of(l)


## The terminal within reach of ship-space `l` (on its deck) - not when you're nearer the pilot's seat: [label, Automaton
## tab or device, position] or [].
func terminal_near(l: Vector3) -> Array:
	var s := seat_at()
	var to_seat := Vector2(l.x - s.x, l.z - s.z).length() if at_seat(l) else INF
	for t: Array in terminals:
		var p: Vector3 = t[2]
		var d := Vector2(l.x - p.x, l.z - p.z).length()
		if d < 1.6 and absf(l.y - p.y) < 1.2 and d < to_seat:
			return t
	return []


## Its lamps are lit by whoever's aboard (CosmosNpcInterior._process); the terminals' names only to someone walking it.
func set_lit(on: bool, labels := true) -> void:
	var lab := on and labels
	if on == _lit_on and bool(get_meta("labels", false)) == lab:
		return
	_lit_on = on
	set_meta("labels", lab)
	for l in get_children():
		if l is Label3D and l.name.begins_with("TerminalLabel"):
			(l as Label3D).visible = lab


# --- Your cargo in its hold ------------------------------------------------------------------------------------------

## What you carry: as many containers in its hold's places as it takes (ShipInteriorLook.split - a container a
## CONTAINER_UNITS), filled from the hatch; in port the cargo arm's count kept (it sets them down one by one).
func stack_cargo(units: int) -> void:
	set_meta("hold_units", units)
	if ship == null or not built:
		return   # (its rooms not in: stacked when they are - _hold_contract)
	var slots: Array = ship.get_meta("hold_slots", [])
	var want := mini(int(ShipInteriorLook.split(units)[0]), slots.size())
	var c: Node = ship.get("cosmos")
	var in_port: bool = c != null and bool(c.get("docked")) and ship.has_meta("hold_count")
	ship.set_meta("hold_count", clampi(int(ship.get_meta("hold_count", want)), 0, slots.size()) if in_port else want)
	hold_changed()


## (Built) The cargo arm's contract on the ship: its hold's places and aisle (the first hold with places), how many stand
## there - your cargo's (in port: the arm's count, kept).
func _hold_contract() -> void:
	if ship == null:
		return
	var hd := {}
	for h: Dictionary in _out.get("holds", []):
		if not (h.get("slots", []) as Array).is_empty():
			hd = h
			break
	var slots: Array = hd.get("slots", [])
	ship.set_meta("hold_slots", slots)
	ship.set_meta("hold_aisle", hd.get("aisle", {}))
	if ship.has_meta("container_drop"):
		ship.remove_meta("container_drop")
	if has_meta("hold_drawn"):
		remove_meta("hold_drawn")   # (its containers drawn again)
	var units := int(get_meta("hold_units", -1))
	if units < 0:
		var c: Node = ship.get("cosmos")
		units = int(c.call("_cargo_units")) if c != null and c.has_method("_cargo_units") and CosmosGame.data != null else 0
	stack_cargo(units)


# --- Your terminals ---------------------------------------------------------------------------------------------------

## Its rooms by deck: [[name, z fore, z aft, deck]...].
func _rooms_all() -> Array:
	var out: Array = []
	for r: Array in rooms:
		out.append([r[0], r[1], r[2], 0])
	var ds := _decks()
	for k in ds.size():
		for r: Array in ds[k]["rooms"]:
			out.append([r[0], r[1], r[2], k + 1])
	return out


## Each terminal in the first of its rooms the hull has, against a wall, where you can walk up to it (confined: clear of
## the furniture), TERM_GAP from the pilot's seat and the others where there's room; a console there (walked round) and
## its name over it.
func _terminals() -> void:
	terminals = []
	for ch in get_children():
		if ch.name.begins_with("TerminalLabel") or ch.name == "Terminals":
			remove_child(ch)
			ch.queue_free()
	if not ok:
		return
	var all := _rooms_all()
	var taken: Array = [seat_at()]
	var m := ShipInteriorLook.SEC.mesher("terminals")   # (quads when the cages are on: station_ec.gd)
	for w: Array in WANT:
		var at := Vector3.INF
		for gap in [TERM_GAP, 1.8, 0.0]:
			for rn: String in (w[2] as Array) + ["*"]:   # (none of its rooms in this hull: wherever there's room)
				for r: Array in all:
					if (str(r[0]) != rn and rn != "*") or str(r[0]) == "Boarding bay":
						continue
					at = _spot_in(r, taken, gap)
					if at != Vector3.INF:
						break
				if at != Vector3.INF:
					break
			if at != Vector3.INF:
				break
		if at == Vector3.INF:
			continue
		taken.append(at)
		terminals.append([w[0], w[1], at])
		var k := level_of(at + Vector3(0, 0.5, 0))
		var side := signf(at.x) if absf(at.x) > 0.05 else 1.0
		var cx := minf(absf(at.x) + 0.55, _deck_hw(k, at.z, 0.8) - 0.4) * side   # (the console against the wall, you before it)
		ShipInteriorLook._console(m, Vector3(cx, at.y, at.z), side, ShipInteriorLook.DISPLAYS.get(w[0], EmpireKit.SCR.SYSTEMS))
		var blk := [cx - 0.45, at.z - 0.8, cx + 0.45, at.z + 0.8]
		if k == 0:
			blocks.append(blk)
		else:
			(_decks()[k - 1]["blocks"] as Array).append(blk)
		var l := Label3D.new()
		l.name = "TerminalLabel%d" % terminals.size()
		l.text = w[0]
		l.font_size = 48
		l.pixel_size = 0.006
		l.position = Vector3(cx, at.y + 2.35, at.z)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate = Color(1.0, 0.86, 0.66)
		l.visible = bool(get_meta("labels", false))
		add_child(l)
	if not terminals.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "Terminals"
		mi.mesh = m.commit()
		mi.material_override = EmpireKit.mat("inside", emp)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## A place to stand before a console in room `r` ([name, z fore, z aft, deck]): along either wall, the walker free
## there (confine moves it little) and `gap` from every place `taken` - Vector3.INF none.
func _spot_in(r: Array, taken: Array, gap: float) -> Vector3:
	var k := int(r[3])
	var y := deck_y(k)
	var za := float(r[1]) + 1.0
	var zb := float(r[2]) - 1.0
	if zb < za:
		za = (float(r[1]) + float(r[2])) * 0.5
		zb = za
	var n := maxi(1, int((zb - za) / 0.8) + 1)
	for i in n:
		var z := lerpf(za, zb, (i + 0.5) / n) if n > 1 else za
		for sx in [1.0, -1.0]:
			var hw := _deck_hw(k, z, 0.9)
			if hw < 1.25:
				continue
			var want := Vector3(sx * maxf(hw - 1.05, 0.25), y, z)   # (a narrow one's: its console against the wall, you in the way down its middle)
			var p := confine(want + Vector3(0, 0.05, 0), 0.45)
			p.y = y
			if level_of(p + Vector3(0, 0.5, 0)) != k or Vector2(p.x - want.x, p.z - want.z).length() > 0.3:
				continue
			if absf(p.x) > 0.15 and taken.all(func(q: Vector3): return absf(q.y - y) > 1.2 or Vector2(q.x - p.x, q.z - p.z).length() >= gap):
				return p
	return Vector3.INF
