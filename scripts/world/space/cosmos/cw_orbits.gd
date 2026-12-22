@abstract
extends "res://scripts/world/space/cosmos/cw_base.gd"
## Cosmos 2/10 - the worlds in motion: orbits, places at a time, what rides with each world; placing the ship over a world.
## Cosmos is one class in a chain of files, each extending the one before (scripts/world/space/cosmos/):
## cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd - the class the scene runs. A function may call any in
## its own file or below; one defined higher up but called lower down is declared @abstract at the end of cw_base.

# --- The worlds in motion: orbits ----------------------------------------------------
## Every world goes round its star (a moon round its world) on the galaxy's clock
## (Galaxy.time) - in the game as on the maps, from these same functions. What
## lies in a world's orbit band - stations, asteroid fields, lairs - co-orbits
## that world, keeping its place from it (so a world never sweeps through one);
## what's further out stays put. In the game (_orbit_tick) whatever is near a
## moving body - you, your ship, the camera, ships, creatures - is carried along
## with it: by the body whose reach holds it (the smallest).




















## Where everything that moves in system `sid` is at galaxy time `t` (m, round
## the star): "planet:<id>", "station:<id>", "field:<i>" (its laid-out places as
## the game makes them) - for the maps away from the game (the game's own nodes
## are moved by _orbit_tick).
static func system_places(sid: String, t: float) -> Dictionary:
	var where := planet_places(sid, t)
	var out := {}
	for id in where:
		out["planet:" + str(id)] = where[id]
	var sys: Dictionary = Galaxy.system(sid)
	for stid in sys.get("stations", []):
		var st: Dictionary = Galaxy.stations.get(stid, {})
		if bool(st.get("floating", false)) and where.has(str(st.get("planet", ""))):
			out["station:" + str(stid)] = where[str(st["planet"])]   # (a gas giant's floating base: in its giant - the maps' scale: at it)
		elif not st.is_empty():
			out["station:" + str(stid)] = co_orbit(sid, "station:" + str(stid), _map3(st["pos"], hash(stid)), STATION_CLEAR, t, where)
	var i := 0
	for f in sys.get("fields", []):
		out["field:%d" % i] = co_orbit(sid, "field:%d" % i, _map3(f, i * 31), CosmosRocks.SPREAD * 1.5, t, where)
		i += 1
	return out


func _orbit_body(n: Node3D, key: String, p0: Vector3, clear: float, reach: float) -> void:
	_bodies.append([n, key, p0, clear, reach, float(n.radius) if n is CosmosPlanet else 0.0])


## The world's nodes followed as they come and go (the bodies' riders).
func _orbit_watch() -> void:
	var is_body := {}
	for b in _bodies:
		is_body[b[0]] = true
	for f in _floating:
		is_body[f[0]] = true   # (a gas giant's floating base: placed in its giant's frame each step - _orbit_tick)
	for c in world.get_children():
		if not is_body.has(c) and c is Node3D:
			_movers.append(c)
			_ride_new.append(c)
	world.child_entered_tree.connect(func(n: Node):
		if n.get_parent() == world and n is Node3D and not is_body.has(n):
			_movers.append(n)
			_ride_new.append(n))
	world.child_exiting_tree.connect(func(n: Node):
		if _rides.has(n):
			_rides.erase(n)
		_movers.erase(n)
		_ride_new.erase(n))


## The body a node rides with, or -1: of those whose reach holds it, the one
## whose surface is nearest (on a world's ground: that world - not a moon overhead
## whose reach happens to cover it; a ship docked at a station: the station).
func _ride_of(n: Node3D) -> int:
	var p := n.position
	var best := -1
	var best_d := INF
	for i in _bodies.size():
		var b: Array = _bodies[i]
		var r: float = b[4]
		var d2 := p.distance_squared_to((b[0] as Node3D).position)
		if d2 < r * r:
			var d := sqrt(d2) - float(b[5])   # (how far from its surface)
			if d < best_d:
				best = i
				best_d = d
	return best


## The worlds on along their orbits and turned on their axes (CosmosPlanet's day)
## to Galaxy.time, and what rides with them: each node near one carried by as much
## as its body moved - near a world's ground (within its air) turned round with it
## too, its own way and its velocities with it (it stands still on the ground); out
## past its air less and less of the turn (SPIN_FREE: in space nothing's dragged round).
func _orbit_tick(_delta: float) -> void:
	var t: float = Galaxy.time
	var rate_changed := CosmosPlanet.spin_rate(Settings.day_length, t)   # (the day's length set otherwise: from where the worlds are)
	# (on foot on a world: everything near you turns with it, so a coarser step isn't seen - and each places anew all that
	# stands on that world, thousands of things)
	var hz := ORBIT_FOOT_HZ if walker != null and int(_rides.get(walker, -1)) >= 0 and walker.deck == null else ORBIT_HZ
	if _bodies.is_empty() or (absf(t - _orbit_t) < 1.0 / hz and not rate_changed):
		return
	var step := clampf(t - _orbit_t, 0.0, 1.0) if _orbit_t >= 0.0 else 0.0
	_orbit_t = t
	var where := planet_places(system_id, t)
	var moved: Array = []
	moved.resize(_bodies.size())
	var turned: Array = []
	turned.resize(_bodies.size())
	for i in _bodies.size():
		var b: Array = _bodies[i]
		var n: Node3D = b[0]
		var key: String = b[1]
		var at: Vector3
		if key.begins_with("planet:"):
			at = where.get(key.substr(7), n.position + origin)
		else:
			at = co_orbit(system_id, key, b[2], b[3], t, where)
		var d: Vector3 = at - origin - n.position
		if n is CosmosPlanet:
			var pl: CosmosPlanet = n
			var a1 := pl.spin_angle(t)
			turned[i] = [pl.dir_world(Vector3.UP), a1 - pl.spin_now, pl.position, pl.atmo_radius]   # (its turn this step: round its axis, about where its centre was)
			pl.spin_now = a1
			pl.transform = Transform3D(pl.tilt_basis * _turn_y(a1), pl.position + d)   # (CosmosPlanet.basis_at - its turn in doubles: no jitter)
			pl.spin_sun()
		else:
			n.position += d
		moved[i] = d
		if n is CosmosLair and is_instance_valid(n.monster):
			n.monster.lair += d   # (its monster's home ground goes with it)
	for f in _floating:   # (the gas giants' floating bases: each where it hangs in its giant, turned with it)
		(f[0] as CosmosGasBase).follow(f[1])
	for n in _ride_new:   # (newly added: their body)
		if is_instance_valid(n):
			_rides[n] = _ride_of(n)
	_ride_new.clear()
	var m := _movers.size()
	for k in mini(RIDE_LOOKS, m):   # (a few a frame looked at again: who's come into or left a body's reach)
		_ride_i = (_ride_i + 1) % m
		var n: Node3D = _movers[_ride_i]
		if is_instance_valid(n):
			_rides[n] = _ride_of(n)
	for n in [walker, ship, cam]:   # (you, your ship, the camera: looked at every step - never left behind on a turning world)
		if n != null and is_instance_valid(n) and _rides.has(n):
			_rides[n] = _ride_of(n)
	for n in _rides:
		var i: int = _rides[n]
		if i < 0:
			continue
		var d: Vector3 = moved[i]
		var nd := n as Node3D
		if turned[i] != null:
			_spin_carry(nd, turned[i], d)
		else:
			nd.position += d
			if n == ship:
				ship._land_from.origin += d   # (a landing or take-off under way: its ends move too)
				ship._land_to.origin += d
	_sun_t -= step
	if _sun_t <= 0.0:
		_sun_t = 0.5
		for p: CosmosPlanet in planets:
			p.set_sun((star.global_position - p.global_position).normalized())


## A rider of a world carried with it this step: `turn` [its axis, the angle it
## turned, where its centre was, its air's radius]; `d` its move. Within its air all
## of the turn - standing still on its ground it stays on the same spot, facing the
## same way - beyond it less. (Its place turned in double precision, its distance
## from the centre kept: a parked ship doesn't creep off its spot over the hours.)
func _spin_carry(n: Node3D, turn: Array, d: Vector3) -> void:
	var ax: Vector3 = turn[0]
	var ang: float = turn[1]
	var c0: Vector3 = turn[2]
	var air: float = turn[3]
	var off := n.position - c0
	var r := off.length()
	if r > air:
		ang *= 1.0 - smoothstep(air, air * (1.0 + SPIN_FREE) + 1500.0, r)
		if absf(ang) < 1e-9:
			n.position += d
			if n == ship:
				ship._land_from.origin += d
				ship._land_to.origin += d
			return
	var q := Quaternion(ax, ang)
	var R := Basis(q)
	n.position = c0 + d + _turned(off, ax, ang)
	n.quaternion = (q * n.quaternion).normalized()
	if n.has_method("spin_local") and n.spin_local():
		return   # (its ways kept in a town's or a dungeon's own frame: turning with it already)
	var sc: Variant = n.get_script()
	if not _spin_props.has(sc):
		var have: Array = []
		for pr in n.get_property_list():
			if pr["name"] in SPIN_VECS and int(pr["type"]) == TYPE_VECTOR3:
				have.append(pr["name"])
		_spin_props[sc] = have
	for pn in _spin_props[sc]:
		n.set(pn, R * (n.get(pn) as Vector3))
	if n == ship:
		ship._land_from = Transform3D(Basis((q * ship._land_from.basis.get_rotation_quaternion()).normalized()), c0 + d + _turned(ship._land_from.origin - c0, ax, ang))   # (a landing or take-off under way: its ends turn too)
		ship._land_to = Transform3D(Basis((q * ship._land_to.basis.get_rotation_quaternion()).normalized()), c0 + d + _turned(ship._land_to.origin - c0, ax, ang))
	elif n == cam:
		cam._q = (q * cam._q).normalized()


## `v` turned `ang` round unit axis `ax` - worked out in doubles, its length kept.
## Basis(Vector3.UP, a) with its cosine and sine in doubles (as CosmosPlanet.turn_y: that one takes its angle as a
## 32-bit float - a world's turn of tens of radians a centimetre off on its ground each step, against _turned's doubles).
static func _turn_y(a: float) -> Basis:
	var c := cos(a)
	var s := sin(a)
	return Basis(Vector3(c, 0.0, -s), Vector3.UP, Vector3(s, 0.0, c))


static func _turned(v: Vector3, ax: Vector3, ang: float) -> Vector3:
	var x: float = v.x
	var y: float = v.y
	var z: float = v.z
	var ux: float = ax.x
	var uy: float = ax.y
	var uz: float = ax.z
	var ul := sqrt(ux * ux + uy * uy + uz * uz)
	ux /= ul
	uy /= ul
	uz /= ul
	var co := cos(ang)
	var si := sin(ang)
	var dt := ux * x + uy * y + uz * z
	var nx := x * co + (uy * z - uz * y) * si + ux * dt * (1.0 - co)
	var ny := y * co + (uz * x - ux * z) * si + uy * dt * (1.0 - co)
	var nz := z * co + (ux * y - uy * x) * si + uz * dt * (1.0 - co)
	var k := sqrt((x * x + y * y + z * z) / maxf(nx * nx + ny * ny + nz * nz, 1e-30))
	return Vector3(nx * k, ny * k, nz * k)


## Every world's place now (m, round the star) - for place_now.
func places_now() -> Dictionary:
	return planet_places(system_id, Galaxy.time)


## Where `n` is at this moment of the galaxy's clock (m, round the star) -
## between _orbit_tick's steps (30 a second): a world, or what co-orbits one,
## worked out from Galaxy.time; what rides one (you, your ship, a ship near a
## station) moved on by as much as its body has moved since its last step.
## The solar map draws from it each frame: smooth, not 30 steps a second.
## `where`: places_now().
func place_now(n: Node3D, where: Dictionary) -> Vector3:
	var at := n.global_position + origin
	if _bodies.is_empty():
		return at
	if _body_i.size() != _bodies.size():
		_body_i = {}
		for i in _bodies.size():
			_body_i[_bodies[i][0]] = i
	var top: Node = n   # (the world's child it's in: a walker in a ship rides with the ship)
	while top.get_parent() != null and top.get_parent() != world:
		top = top.get_parent()
	var i: int = _body_i.get(top, -1)
	var own := i >= 0
	if not own:
		i = _rides.get(top, -1)
		if i < 0:
			return at
	var b: Array = _bodies[i]
	var bn: Node3D = b[0]
	if not is_instance_valid(bn):
		return at
	var key: String = b[1]
	var now: Vector3 = where.get(key.substr(7), bn.position + origin) if key.begins_with("planet:") else co_orbit(system_id, key, b[2], b[3], Galaxy.time, where)
	return at + now - (bn.position + origin)




func _clear_of_planets(p: Vector3, gap: float) -> Vector3:
	for pl: CosmosPlanet in planets:
		var d := p - pl.position
		var need := pl.radius + (pl.atmo_radius - pl.radius) + gap
		if d.length() < need:
			p = pl.position + (d.normalized() if d.length() > 1.0 else Vector3.UP) * need
	return p


## Out of a hyperdrive jump: this many star radii out from the star's surface
## (its heat reaches HEAT_FROM).
const ARRIVE_STAR := HEAT_FROM + 2.5


func _place_ship() -> void:
	if _place_ship_left():
		return
	if CosmosGas.place_saved(self):   # (a save made in a gas giant's air: back there, as deep)
		return
	var at := Vector3(0, 0, 60000)
	var face := Vector3.ZERO
	var saved: Array = CosmosGame.state.get("ship", {}).get("position", [])
	if CosmosGame.from_save and not _placed_from_save and arrive_from == "" and saved.size() == 2:
		# (where the save left you - the 2D game's map units)
		_placed_from_save = true
		at = _clear_of_planets(Vector3(float(saved[0]), 0, float(saved[1])) * PlanetShape.PX_TO_M - origin, 1500.0)
		face = (stations[0].position if not stations.is_empty() else star.position)
		ship.position = at
		if face.distance_to(at) > 1.0:
			ship.look_at(face, Vector3.UP)
		_shift_origin(true)
		return
	if arrive_from != "" and Galaxy.SYSTEMS.has(arrive_from) and star:
		# (out of a hyperdrive jump: on the side of the star you came from, clear of
		# its heat and of the worlds, facing its light - ARRIVE_STAR its radii out)
		var g: Vector3 = (Galaxy.SYSTEMS[arrive_from]["pos3"] as Vector3) - (Galaxy.SYSTEMS[system_id]["pos3"] as Vector3)
		var dir := Vector3(g.x, g.y * 0.25, g.z).normalized() if g.length() > 0.1 else Vector3.BACK
		at = _clear_of_planets(star.position + dir * (star.radius * (1.0 + ARRIVE_STAR) + 6000.0), 3000.0)
		face = star.position + dir.cross(Vector3.UP).normalized() * star.radius * 0.6   # (the star a little off the middle)
	if face == Vector3.ZERO and not stations.is_empty():
		var s: CosmosStation = stations[0]
		# (beside it, the star to one side: the station lit, not a silhouette)
		var away := (s.position - star.position).normalized()
		var side := away.cross(Vector3.UP).normalized()
		at = s.position + (side * 0.8 + away * 0.6).normalized() * (s.reach + 2400.0) + Vector3(0, 300, 0)
		face = s.position
	ship.position = at
	var look := face if face != Vector3.ZERO else Vector3.ZERO
	if look.distance_to(at) > 1.0:   # (arriving at the origin itself: nothing to face)
		ship.look_at(look, Vector3.UP)
	_shift_origin(true)


## Puts the ship `alt` metres over planet `i`'s ground on its day side
## (`tilt` turns from the sub-solar point), level, looking along the
## horizon - or `pitch` radians down (tests, screenshots).
func warp_to(i: int, alt: float, tilt := 0.6, pitch := 0.0, at_up := Vector3.ZERO) -> void:
	var pl: CosmosPlanet = planets[i]
	var up := pl.sun_dir.rotated(pl.sun_dir.cross(Vector3.UP).normalized(), tilt).normalized()
	if at_up != Vector3.ZERO:
		up = at_up
	var r := pl.radius + pl.ground_at(pl.dir_local(up)) + alt
	var p := pl.global_position + up * r
	var fwd := up.cross(Vector3.UP).normalized()
	ship.global_position = p
	ship.look_at(p + fwd, up)
	ship.rotate_object_local(Vector3.RIGHT, -pitch)
	ship.velocity = Vector3.ZERO
	ship.cruise = 0
	ship.throttle = 0.0
	ship.state = "fly"
	ship.stick = Vector2.ZERO
	_shift_origin(true)
	cam.follow(1.0)
	cam._q = ship.global_basis.get_rotation_quaternion()


## A spot of dry, gentle ground on planet `i`'s day side (its up vector) -
## for warp_to (tests, screenshots, the tour); its sub-solar point if none.
func land_up(i: int) -> Vector3:
	var pl: CosmosPlanet = planets[i]
	var s := pl.sun_local   # (in its own frame: its ground's - the answer turned back to the world's)
	var a := s.cross(Vector3.UP).normalized()
	var b := s.cross(a)
	for k in 600:
		var ang := 0.25 + 0.0025 * k
		var u := s.rotated(a.rotated(s, k * 2.39996), ang).normalized()
		var h := pl.shape.height(u)
		if h > 3.0 and h < pl.shape.amp * 0.9:
			var t := u.cross(b).normalized()
			var ok := true
			for o in [t, -t, u.cross(t), -u.cross(t)]:
				if absf(pl.shape.height((u * pl.radius + o * 16.0).normalized()) - h) > 1.8:
					ok = false
			if ok:
				return pl.dir_world(u)
	return pl.dir_world(s)
