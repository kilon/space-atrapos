extends RefCounted
## A beast that goes for everything alive near it (a species' "rampage": the tyrannosaur) - CosmosCreature calls
## step() each frame in place of its own wander / flee / hunt while there's prey:
##  - prey: you, every other animal (not its own kind, nothing flying out of reach), every person - the nearest in
##    sight (SIGHT m; a town's ground is left alone: animals keep out of towns), looked for every SCAN s; what hurt it
##    last comes first for a while.
##  - it roars when it first sees prey and over a kill, runs it down turning as a great body turns (TURN rad/s - it
##    walks where it faces), and picks its move by where the prey stands: its jaws for what's ahead (down low for what's
##    small), a foot for the small thing right under it, its tail for what's beside or behind; a bite that didn't kill
##    something small may be worried and thrown. Each move is its rig's (cosmos_trex.gd: strike / HIT / LASTS / BITE_AT)
##    and lands when the animation's blow does, on what's then in its way - step aside in time and it misses.
##  - what it hurts knows who did it (meta "foe": an animal flees from it, or turns on it - a triceratops levels its
##    horns); what it kills isn't your kill (meta "beast_kill").
## Its state is a Dictionary in the creature's meta "rampage" (live code: no new members there). No class_name.

const SIGHT := 70.0      # m: how far it finds prey
const SCAN := 0.4        # s between looks
const TURN := 1.5        # rad/s it comes round at (standing; less at a run)
const GRUDGE := 8.0      # s what hurt it comes first
const ROAR_EVERY := 22.0 # s between roars at the least
const DMG := {"bite": 1.0, "shake": 0.5, "stomp": 0.8, "tail": 0.6}   # (of the species' bite)


## One frame of creature `c` (its up `u`): [want (a direction, world), speed] while it has prey - else [] (the
## creature's own wandering goes on).
static func step(c: Node3D, delta: float, u: Vector3) -> Array:
	var st: Dictionary = c.get_meta("rampage", {})
	if st.is_empty():
		st = {"target": null, "scan": 0.0, "cd": 0.0, "roar_cd": 4.0, "blow": [], "busy": 0.0, "grudge": 0.0, "bitten": null}
		c.set_meta("rampage", st)
	st["cd"] = maxf(0.0, float(st["cd"]) - delta)
	st["roar_cd"] = maxf(0.0, float(st["roar_cd"]) - delta)
	st["busy"] = maxf(0.0, float(st["busy"]) - delta)
	st["grudge"] = maxf(0.0, float(st["grudge"]) - delta)
	var blow: Array = st["blow"]
	if not blow.is_empty():   # (a blow on its way: it lands when the move's does)
		blow[0] = float(blow[0]) - delta
		if float(blow[0]) <= 0.0:
			st["blow"] = []
			_land(c, st, str(blow[1]), float(blow[2]), u)
	var tg: Variant = st["target"]
	if not _alive(tg) or (tg as Node3D).global_position.distance_to(c.global_position) > SIGHT * 1.5:
		tg = null
	st["scan"] = float(st["scan"]) - delta
	if float(st["scan"]) <= 0.0 and float(st["busy"]) <= 0.0:
		st["scan"] = SCAN
		var had: Variant = tg
		tg = _pick(c, st, u)
		if tg != null and had == null and float(st["roar_cd"]) <= 0.0:   # (prey: it roars before it comes)
			_move(c, st, "roar", 0.0, 1.0)
	st["target"] = tg
	if tg == null:
		if float(st["busy"]) > 0.0:
			return [Vector3.ZERO, 0.0]
		if str(c.get("state")) == "rampage":
			c.call("_new_goal")
		return []
	c.set("state", "rampage")
	if float(st["busy"]) > 0.0:   # (in a move: its feet planted)
		return [Vector3.ZERO, 0.0]
	var kind: Dictionary = c.get("kind")
	var size := float(kind["size"]) * float(kind["scale"])
	var M: GDScript = c.call("_rigged")
	var to: Vector3 = (tg as Node3D).global_position - c.global_position
	var flat := to - u * to.dot(u)
	var dist := flat.length()
	var facing: Vector3 = c.get("facing")
	var dirn := flat / dist if dist > 0.01 else facing
	var ang := facing.signed_angle_to(dirn, u)   # (+ : the prey to its left)
	var small := _reach_of(tg) < 1.3
	var bite_at := float(M.BITE_AT) * size
	if float(st["cd"]) <= 0.0:
		if small and dist < 3.4 * size and (absf(ang) > 0.5 or dist < 2.4 * size):   # (right under it: a foot - the one on its side)
			_move(c, st, "stomp", 0.0, -1.0 if ang > 0.0 else 1.0)
			return [Vector3.ZERO, 0.0]
		if absf(ang) > 1.25 and dist > 2.5 * size and dist < 8.5 * size:   # (beside or behind: the tail, swept to its side)
			_move(c, st, "tail", 0.0, -1.0 if ang > 0.0 else 1.0)
			return [Vector3.ZERO, 0.0]
		if absf(ang) < 0.28 and dist < bite_at + 0.8:   # (ahead: the jaws - low for what's small, short for what's close)
			var low := clampf((3.7 - _height_of(tg, c, u)) / 2.6, 0.0, 1.0)
			st["bitten"] = tg
			st["bite_d"] = clampf(dist, bite_at - 2.6 * size, bite_at)
			_move(c, st, "bite", low, 1.0)
			return [Vector3.ZERO, 0.0]
	# Onto it: round as a great body comes round, walking where it faces - a run once the prey's ahead; too close for
	# its jaws, it backs its turn with a step.
	var turn := TURN * (0.65 if dist > bite_at * 2.0 else 1.0)
	facing = facing.rotated(u, clampf(ang, -turn * delta, turn * delta)).normalized()
	c.set("facing", facing)
	var speed := 0.0
	if dist > bite_at + 0.3:
		speed = float(kind["run"]) if absf(ang) < 0.7 else float(kind["walk"]) * 0.8
		if dist < bite_at + 6.0:
			speed = minf(speed, maxf(float(kind["walk"]), (dist - bite_at) * 1.6))   # (slowing into its bite)
	elif absf(ang) > 0.28:
		speed = float(kind["walk"]) * 0.45   # (stepping round to bring its head on)
	return [facing, speed]


## What hurt it (from where): the prey nearest there comes first for a while.
static func hurt_from(c: Node3D, from: Vector3) -> void:
	var st: Dictionary = c.get_meta("rampage", {})
	if st.is_empty():
		return
	st["from"] = from
	st["grudge"] = GRUDGE
	st["scan"] = 0.0


static func _alive(x: Variant) -> bool:
	if not is_instance_valid(x) or not (x is Node3D) or not (x as Node).is_inside_tree():
		return false
	return not (x.get("dead") == true or x.get("downed") == true)


static func _reach_of(x: Variant) -> float:
	var r: Variant = x.get("reach")
	return float(r) if r != null else 0.6


## How high the prey's middle is over the beast's ground (m).
static func _height_of(x: Variant, c: Node3D, u: Vector3) -> float:
	return ((x as Node3D).global_position - c.global_position).dot(u) + maxf(_reach_of(x) * 0.8, 0.9)


## Everything it may go for: you, the other animals, the people - on its world, alive, not in a town's ground.
static func _prey(c: Node3D) -> Array:
	var out: Array = []
	var cosmos: Node = c.get("cosmos")
	if cosmos == null:
		return out
	var planet: Variant = c.get("planet")
	var kind: Dictionary = c.get("kind")
	var w: Variant = cosmos.get("walker")
	if _alive(w) and w.get("planet") == planet and w.get("deck") == null:
		out.append(w)
	for x: Variant in cosmos.get("creatures"):
		if x == c or not _alive(x) or x.get("planet") != planet:
			continue
		var k: Dictionary = x.get("kind")
		if str(k.get("id", "")) == str(kind.get("id", "?")) or float(k.get("alt", 0.0)) > 1.5:
			continue   # (its own kind; what flies out of its reach)
		out.append(x)
	for x: Variant in cosmos.get("npcs"):
		if _alive(x) and x.get("planet") == planet and x.get("dungeon") == null:
			out.append(x)
	return out


static func _pick(c: Node3D, st: Dictionary, u: Vector3) -> Variant:
	var cosmos: Node = c.get("cosmos")
	var planet: Variant = c.get("planet")
	var best: Variant = null
	var bd := SIGHT
	var from: Variant = st.get("from")
	var grudge := float(st["grudge"]) > 0.0 and from is Vector3
	var margin: float = c.call("_town_margin") if c.has_method("_town_margin") else 25.0
	for x: Variant in _prey(c):
		var p: Vector3 = (x as Node3D).global_position
		var d := p.distance_to(c.global_position)
		if d > SIGHT:
			continue
		if absf((p - c.global_position).dot(u)) > 6.0 + d * 0.5:
			continue   # (far over or under it - up a cliff, down a cave: out of its reach)
		if planet != null and cosmos.has_method("town_keep_out") and cosmos.town_keep_out(planet, planet.to_local(p), margin - 4.0) != Vector3.ZERO:
			continue   # (safe in a town's ground)
		if grudge and p.distance_to(from) < 6.0:
			d *= 0.2   # (what hurt it)
		elif x == st["target"]:
			d *= 0.75   # (it keeps to what it's after)
		if d < bd:
			bd = d
			best = x
	return best


## A move begun: its rig's animation, its blow on its way, its feet planted till it's done.
static func _move(c: Node3D, st: Dictionary, move: String, low: float, side: float) -> void:
	var rig: Variant = c.get("_rig")
	var M: GDScript = c.call("_rigged")
	if rig == null or not rig.has_method("strike"):
		return
	rig.strike(move, low, side)
	var lasts := float((M.LASTS as Dictionary).get(move, 1.0))
	st["busy"] = lasts * (0.8 if move == "roar" else 1.0)
	if move == "roar":
		st["roar_cd"] = ROAR_EVERY
		st["blow"] = [float(M.HIT["roar"]), "roar", side]
		return
	st["cd"] = lasts + 0.35
	st["blow"] = [float((M.HIT as Dictionary).get(move, 0.4)), move, side]


## A move's blow landing: what's in its way now takes it.
static func _land(c: Node3D, st: Dictionary, move: String, side: float, u: Vector3) -> void:
	var kind: Dictionary = c.get("kind")
	var size := float(kind["size"]) * float(kind["scale"])
	var M: GDScript = c.call("_rigged")
	var facing: Vector3 = c.get("facing")
	var right := facing.cross(u).normalized()
	var dmg := float(kind["bite"]) * float(DMG.get(move, 0.0))
	var here := c.global_position
	if move == "roar":   # (its roar: the animals near take fright)
		for x: Variant in c.get("cosmos").get("creatures") if c.get("cosmos") != null else []:
			if x != c and _alive(x) and not bool((x.get("kind") as Dictionary).get("rampage", false)) and (x as Node3D).global_position.distance_to(here) < SIGHT * 0.7:
				x.set_meta("foe", c)
				if str(x.get("state")) in ["wander", "idle"]:
					x.set("state", "flee")
					x.set("_t", 6.0)
		return
	var killed := false
	match move:
		"bite":   # (one thing: the nearest to where its jaws shut)
			var at := here + facing * float(st.get("bite_d", float(M.BITE_AT) * size))
			var best: Variant = null
			var bd := INF
			for x: Variant in _prey(c):
				var off: Vector3 = (x as Node3D).global_position - at
				off -= u * off.dot(u)
				var d := off.length() - _reach_of(x)
				if d < 1.9 * size and d < bd:
					bd = d
					best = x
			st["bitten"] = best
			if best != null:
				killed = _hurt(c, best, dmg)
				if not killed and _reach_of(best) < 1.3 and randf() < 0.5:   # (small, and still alive: worried and thrown)
					_move(c, st, "shake", 0.0, 1.0)
		"shake":
			var b: Variant = st["bitten"]
			if _alive(b) and (b as Node3D).global_position.distance_to(here) < (float(M.BITE_AT) + 4.0) * size:
				killed = _hurt(c, b, dmg)
		"stomp":   # (everything under the foot)
			var at2 := here + right * side * 0.75 * size - facing * 0.4 * size
			for x: Variant in _prey(c):
				var off2: Vector3 = (x as Node3D).global_position - at2
				off2 -= u * off2.dot(u)
				if off2.length() - _reach_of(x) < 1.7 * size:
					killed = _hurt(c, x, dmg) or killed
		"tail":   # (everything its tail sweeps: behind it and on that side)
			for x: Variant in _prey(c):
				var off3: Vector3 = (x as Node3D).global_position - here
				off3 -= u * off3.dot(u)
				var d3 := off3.length() - _reach_of(x)
				if d3 > 8.0 * size or off3.length() < 1.2 * size:
					continue
				var back := -off3.dot(facing)
				var lat := off3.dot(right) * side   # (+ on the side it sweeps to: its right when side is 1)
				if back > -1.0 * size and (lat > -1.0 * size or back > 3.0 * size):
					killed = _hurt(c, x, dmg) or killed
	if killed and float(st["roar_cd"]) <= ROAR_EVERY * 0.6:   # (over its kill)
		st["roar_cd"] = 0.0
		st["target"] = null
		_move(c, st, "roar", 0.0, 1.0)


## `x` takes `dmg` from beast `c`: true when it died of it. (Nothing far over or under it: a cave's roof between.)
static func _hurt(c: Node3D, x: Variant, dmg: float) -> bool:
	if not _alive(x):
		return false
	var up: Vector3 = c.call("up")
	if absf(((x as Node3D).global_position - c.global_position).dot(up)) > 7.0:
		return false
	x.set_meta("foe", c)
	if not x.has_meta("player_hit"):
		x.set_meta("beast_kill", true)   # (if it dies of this: not your kill)
	var walker: Variant = c.get("cosmos").get("walker") if c.get("cosmos") != null else null
	if x == walker:
		x.hurt(dmg, c)   # (a body's blow: kinetic - the shield, the armour)
	else:
		x.hurt(dmg, c.global_position)
	return not _alive(x)
