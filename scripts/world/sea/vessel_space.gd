extends RefCounted
## Every vessel afloat near you, and the room between them (no class name - loaded by path): the river barges
## (river_boats.gd) and the sea ships and fishing boats (CosmosSea - SeaShip) as boxes on the water's plane - their
## middle, heading, half length and half beam. A barge gives way: it eases off (its clock held back: its meta "late")
## when what's ahead of it would be within CLEAR m of its hull a few seconds on - to a sea ship always (their
## timetables are fixed), to another barge the higher id to the lower; never for more than HOLD_MAX s at a time (it
## goes on - no barge ever stuck). The safety net: two hulls that touch anyway are pushed apart (the barge's meta
## "shove": an offset on the water, eased away once clear) - never drawn through each other.
##   const VS := preload("res://scripts/world/sea/vessel_space.gd")
##   VS.box(node)                      # {c, f, r, hl, hw} (global; on the water's plane) or {}
##   VS.apart(a, b, margin)            # how far `a` must move to be clear of `b` (Vector3.ZERO: clear)
##   VS.step(barges, others, t, dt)    # each frame (river_boats.gd): giving way, pushing apart

const RT := preload("res://scripts/world/sea/river_traffic.gd")
const CLEAR := 1.5            # m kept between hulls ahead
const LOOK_S := 4.0           # s ahead it looks (at 50 m/s: 200 m)
const HOLD_MAX := 6.0         # s it eases off at the most, then goes on (HOLD_COOL s before it eases off again)
const HOLD_COOL := 8.0
const EASE := 0.85            # of its clock held back while it gives way (it creeps on at the rest)
const SHOVE_MAX := 6.0        # m
const DODGE_MAX := 3.0        # m it edges over to its right at the most, meeting one head on
const DODGE_V := 3.0          # m/s it edges over (back at half that)


## A vessel's box (global, its axes flattened onto the water's plane under it) - {} if it has none.
static func box(n: Node3D) -> Dictionary:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return {}
	var hl := 0.0
	var hw := 0.0
	if n.has_method("hull_box"):
		var b: AABB = n.call("hull_box")
		hl = b.size.z * 0.5
		hw = b.size.x * 0.5
	else:
		var d: Variant = n.get("deck")
		if not d is Dictionary or not (d as Dictionary).has("len"):
			return {}
		hl = float(d["len"]) * 0.5
		hw = float(d["beam"]) * 0.5
	var up := n.global_basis.y.normalized()
	var f := -n.global_basis.z
	f = (f - up * f.dot(up)).normalized()
	return {"c": n.global_position, "f": f, "r": f.cross(up).normalized(), "hl": hl, "hw": hw, "up": up}


## How far box `a` must move (global) to be clear of box `b` by `margin` m: the shortest way out (separating axes) -
## Vector3.ZERO when they're apart.
static func apart(a: Dictionary, b: Dictionary, margin := 0.0) -> Vector3:
	if a.is_empty() or b.is_empty():
		return Vector3.ZERO
	var d: Vector3 = (a["c"] as Vector3) - (b["c"] as Vector3)
	var up: Vector3 = a["up"]
	d -= up * d.dot(up)
	var best := INF
	var axis := Vector3.ZERO
	for ax: Vector3 in [a["f"], a["r"], b["f"], b["r"]]:
		var ra := _reach(a, ax) + margin * 0.5
		var rb := _reach(b, ax) + margin * 0.5
		var dist := d.dot(ax)
		var o := ra + rb - absf(dist)
		if o <= 0.0:
			return Vector3.ZERO
		if o < best:
			best = o
			axis = ax * (1.0 if dist >= 0.0 else -1.0)
	return axis * best


static func _reach(bx: Dictionary, ax: Vector3) -> float:
	return absf((bx["f"] as Vector3).dot(ax)) * float(bx["hl"]) + absf((bx["r"] as Vector3).dot(ax)) * float(bx["hw"])


## A vessel's box `s` seconds on: a hover barge's from its timetable (its clock held back by its "late"), anything else
## where it is now.
static func _future(v: Node3D, cur: Dictionary, t: float, s: float) -> Dictionary:
	if not v.has_meta("hover") or not (v.ln as Dictionary).has("vel") or v.planet == null:
		return cur
	var st: Dictionary = RT.state(v.ln, t - float(v.get_meta("late", 0.0)) + s)
	var out := cur.duplicate()
	var pb: Basis = v.planet.global_basis
	out["c"] = v.planet.to_global(st["pos"])
	var up: Vector3 = (pb * (st["pos"] as Vector3)).normalized()
	var f: Vector3 = pb * (st["fwd"] as Vector3)
	f = (f - up * f.dot(up)).normalized()
	out["f"] = f
	out["r"] = f.cross(up).normalized()
	out["up"] = up
	return out


## (Each frame, river_boats.gd - after the barges are posed) Each barge under way looks LOOK_S ahead (both its way and
## the other barges' along their timetables): meeting one head on, both edge over to their right (the barge's meta
## "dodge", m, eased - a sea ship: it alone, all the way); crossing or catching one up, the one that should gives way
## (its clock eased: meta "late"; HOLD_MAX s at most); and any two hulls touching are pushed apart (its "shove").
## `barges`: the river barges (river_barge.gd); `others`: the other vessels (SeaShip); `t` the galaxy's clock, `dt` its
## step (game time: it fast-forwards with it).
static func step(barges: Array, others: Array, t: float, dt: float) -> void:
	if dt <= 0.0:
		return
	dt = minf(dt, 2.0)
	var boxes := {}
	for v in barges + others:
		if is_instance_valid(v):
			boxes[v] = box(v)
	for b in barges:
		if not is_instance_valid(b) or (boxes.get(b, {}) as Dictionary).is_empty() or not b.has_meta("hover"):
			continue
		var me: Dictionary = boxes[b]
		var moored: bool = b.call("moored")
		var hold := float(b.get_meta("hold_t", 0.0))
		var cool := float(b.get_meta("hold_cool", 0.0))
		var yielding := false
		var dodge_to := 0.0
		if not moored:
			for o in boxes:
				if o == b or (boxes[o] as Dictionary).is_empty():
					continue
				var ob: Dictionary = boxes[o]
				var reach := (absf(float(b.st.get("speed", 0.0))) + (absf(float(o.st.get("speed", 0.0))) if o.get("st") is Dictionary else 0.0)) * LOOK_S
				if (ob["c"] as Vector3).distance_to(me["c"]) > float(me["hl"]) + float(ob["hl"]) + CLEAR + reach + 2.0:
					continue   # (out of reach of each other within LOOK_S at their speeds)
				# (when they'd first be within CLEAR of each other, a half second at a time)
				var s := 0.0
				while s <= LOOK_S + 0.01:
					var fa := _future(b, me, t, s)
					var fo := _future(o, ob, t, s)
					if apart(fa, fo, CLEAR) != Vector3.ZERO:
						# (their sides apart, as they'd pass - by their timetables alone: met head on, it on its left, both
						# edge over to their right by what's short of their beams and CLEAR; on its right - their ways
						# crossing - the one that should gives way)
						var side := ((fo["c"] as Vector3) - (fa["c"] as Vector3)).dot(fa["r"])
						var head_on := (fa["f"] as Vector3).dot(fo["f"]) < -0.4 and side <= 0.0
						if head_on:
							var need := float(me["hw"]) + float(ob["hw"]) + CLEAR + side
							var share := 0.5 if o.has_meta("river_barge") else 1.0
							dodge_to = maxf(dodge_to, clampf(need * share, 0.0, DODGE_MAX))
						elif cool <= 0.0 and not (o.has_meta("river_barge") and str(o.ln.get("id", "")) > str(b.ln.get("id", ""))):
							var to: Vector3 = (fo["c"] as Vector3) - (fa["c"] as Vector3)
							if to.dot(fa["f"]) > -float(me["hl"]):   # (ahead of it, or alongside)
								yielding = true
						break
					s += 0.5
		var dodge := float(b.get_meta("dodge", 0.0))
		b.set_meta("dodge", move_toward(dodge, dodge_to, dt * (DODGE_V if dodge_to > dodge else DODGE_V * 0.5)))
		if yielding:
			b.set_meta("late", float(b.get_meta("late", 0.0)) + dt * EASE)
			hold += dt
			if hold > HOLD_MAX:
				hold = 0.0
				b.set_meta("hold_cool", HOLD_COOL)
		else:
			hold = 0.0
			b.set_meta("hold_cool", maxf(cool - dt, 0.0))
			if moored and float(b.get_meta("late", 0.0)) > 0.0 and float(b.st.get("left", 0.0)) > 10.0:
				b.set_meta("late", maxf(float(b.get_meta("late", 0.0)) - dt, 0.0))   # (made up at its stop: its wait cut short)
		b.set_meta("hold_t", hold)
		b.set_meta("yielding", yielding)
		# The safety net: pushed clear of any hull it touches.
		var shove: Vector3 = b.get_meta("shove", Vector3.ZERO)
		var push := Vector3.ZERO
		for o in boxes:
			if o == b or (boxes[o] as Dictionary).is_empty():
				continue
			var mv := apart(me, boxes[o], 0.4)
			if mv != Vector3.ZERO:
				push += mv * (0.5 if o.has_meta("river_barge") else 1.0)
		var lp: Vector3 = b.planet.global_basis.inverse() * push if b.planet else push
		if push != Vector3.ZERO:
			shove += lp.limit_length(dt * 4.0 + 0.05)
		else:
			shove = shove.move_toward(Vector3.ZERO, dt * 0.6)
		b.set_meta("shove", shove.limit_length(SHOVE_MAX))
