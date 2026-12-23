extends RefCounted
## How the computer's ships find their way through a system (cosmos_npc_ship.gd _turn_and_fly): round its worlds and its
## star, never through them or close by, and level with where they are - a station's floor, a world's ground, the system's
## plane. No class name: loaded by path. (Of our own, not Godot's navigation: a handful of spheres in open space, moving
## with the floating origin - a few dot products a ship, no map to bake or agents to keep.)

const KEEP_K := 0.35          # a world's room round it: this much of its radius...
const KEEP_M := 1500.0        # m: ...and this at least
const STAR_K := 1.0           # the star's: as much again as its own radius (its heat)
const AHEAD_S := 7.0          # s of flight looked ahead
const STATION_LEVEL := 7000.0 # m past a station's reach: from here a ship levels with its floor


## How far from the middle of `b` (radius `r`) ship `s` stays - closer only when where it's going is closer.
static func keep(s: Node3D, b: Node3D, r: float, star: bool) -> float:
	var k := r + (r * STAR_K if star else maxf(r * KEEP_K, KEEP_M))
	for g: Variant in [s.get("dest"), s.get("home")]:
		if g is Node3D and is_instance_valid(g) and g != b:
			k = minf(k, (g as Node3D).global_position.distance_to(b.global_position) * 0.85)
	return maxf(k, r + 250.0)


## The worlds and the star as [node, radius, is it the star].
static func bodies(c: Node) -> Array:
	var out: Array = []
	for p: Node3D in c.get("planets"):
		if is_instance_valid(p):
			out.append([p, float(p.get("radius")), false])
	var st: Variant = c.get("star")
	if st is Node3D and is_instance_valid(st):
		out.append([st, float(st.get("radius")), true])
	return out


## The way ship `s` turns to go towards `want` (a direction) at `spd`, its goal `goal_d` m off: [direction, speed] - bent
## round the nearest world or star in the way along the edge of its room, slower the nearer it is.
static func way(s: Node3D, c: Node, want: Vector3, spd: float, goal_d := INF) -> Array:
	var at := s.global_position
	var near := INF
	var out := [want, spd]
	for b: Array in bodies(c):
		var n: Node3D = b[0]
		if n == s.get("dest"):
			continue   # (bound for it: its own way down - port_traffic.gd, ride_lands)
		var to := n.global_position - at
		var d := to.length()
		if d - float(b[1]) > maxf(spd * AHEAD_S, 4.0 * float(b[1])) or d > goal_d + float(b[1]) * 2.0 + KEEP_M:
			continue
		var k := keep(s, n, b[1], b[2])
		var along := to.dot(want)
		var u := to / maxf(d, 1.0)
		if d > k and (along <= 0.0 or along > goal_d or (to - want * along).length() >= k):
			continue   # (not in the way)
		if d >= near:
			continue
		near = d
		# (off to the side it already leans to: the direction that just touches the room's edge)
		var side := want - u * want.dot(u)
		if side.length() < 0.02:
			side = s.global_basis.x - u * s.global_basis.x.dot(u)
		side = side.normalized()
		if d <= k:
			out[0] = (side - u * clampf((k - d) / maxf(k - float(b[1]), 1.0) * 3.0, 0.15, 3.0)).normalized()
		else:
			var a := asin(clampf(k * 1.06 / d, 0.0, 1.0))
			out[0] = (u * cos(a) + side * sin(a)).normalized()
		out[1] = minf(spd, maxf(float(s.get("speed_max")), (d - k) * 0.35))   # (slow enough to turn in time)
	return out


## Up for ship `s` where it is: its station's own as it nears it, away from a world close by, else the system's.
static func up_of(s: Node3D, c: Node) -> Vector3:
	var at := s.global_position
	for g: Variant in [s.get("dest"), s.get("home")]:
		if g is CosmosStation and is_instance_valid(g) and at.distance_to((g as Node3D).global_position) < (g as CosmosStation).reach + STATION_LEVEL:
			return (g as Node3D).global_basis.y.normalized()
	for p: Node3D in c.get("planets"):
		if is_instance_valid(p) and at.distance_to(p.global_position) < float(p.get("radius")) * 1.5:
			return (at - p.global_position).normalized()
	return Vector3.UP


## `p` moved out of any world's or star's room (a ship put into the system, a ride's way across it: never inside or against one; `but`: these left out).
static func clear_of(c: Node, p: Vector3, but: Array = []) -> Vector3:
	for b: Array in bodies(c):
		if b[0] in but:
			continue
		var o: Vector3 = (b[0] as Node3D).global_position
		var k := float(b[1]) + (float(b[1]) * STAR_K if b[2] else maxf(float(b[1]) * KEEP_K, KEEP_M))
		var d := p - o
		if d.length() < k:
			p = o + (d.normalized() if d.length() > 1.0 else Vector3.UP) * k * 1.02
	return p
