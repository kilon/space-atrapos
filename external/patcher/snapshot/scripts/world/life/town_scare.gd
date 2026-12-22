extends RefCounted
## What a town's unarmed people do when shots are fired (no class_name: loaded by path; CosmosNpc._citizen asks each frame):
## they start, run for the nearest doorway on the side away from the shooting, in through the door, and keep down inside till
## it's been quiet CALM s - then back to their day. State: the NPC's meta "scare" {at, until, goal, via, start}.

const HEAR := 70.0          # m
const FRESH := 1500         # ms: a shot this recent
const CALM := 14.0          # s
const RUN := 4.2            # m/s
const START := [0.15, 0.9]  # s before it runs (no two alike)
const SELF_ROLES := ["guard", "warden", "captain", "pilot", "kilon", "bounty"]   # (their own business, or no fear)


## {} when it isn't frightened; else {"move": town-local, "speed", "clip", "face"}.
static func step(n: Node3D, town: Node3D, tl: Vector3, c: Node) -> Dictionary:
	var gf = c.get_meta("gunfire") if c != null and c.has_meta("gunfire") else null   # ([planet id, planet-local muzzle, msec]: CosmosBolt.fire)
	if not n.has_meta("scare") and (gf == null or Time.get_ticks_msec() - int(gf[2]) > FRESH):
		return {}   # (almost always: nothing read but the time of the last shot)
	if str(n.get("weapon")) != "" or str(n.get("role")) in SELF_ROLES or n.has_meta("civic"):
		return {}
	var t := Time.get_ticks_msec() / 1000.0
	if gf is Array and Time.get_ticks_msec() - int(gf[2]) < FRESH and town.get_parent() is Node3D:
		var pl = instance_from_id(int(gf[0]))
		if pl is Node3D:
			var at: Vector3 = town.to_local((pl as Node3D).to_global(gf[1]))
			if at.distance_to(tl) < HEAR:
				var had: Dictionary = n.get_meta("scare", {})
				if had.is_empty():
					var goal := shelter(town.get("doors"), tl, at)
					had = {"start": t + randf_range(START[0], START[1]), "goal": goal, "via": town.route(tl, goal) if town.has_method("route") else [], "best": INF, "best_t": t}
					n.set_meta("scare", had)
				had["at"] = at
				had["until"] = t + CALM * randf_range(0.8, 1.3)
	if not n.has_meta("scare"):
		return {}
	var s: Dictionary = n.get_meta("scare")
	if t > float(s["until"]):
		n.remove_meta("scare")
		return {}
	var away: Vector3 = (s["at"] as Vector3) - tl
	away.y = 0.0
	if t < float(s["start"]):   # (startled: turned to the noise)
		return {"move": Vector3.ZERO, "speed": 0.0, "clip": "idle", "face": away.normalized()}
	var via: Array = s["via"]
	var goal: Vector3 = via[0] if not via.is_empty() else s["goal"]
	var g := goal - tl
	g.y = 0.0
	if not via.is_empty() and g.length() < 0.9:
		via.pop_front()
	if g.length() < float(s["best"]) - 0.2:
		s["best"] = g.length()
		s["best_t"] = t
	elif not via.is_empty() and g.length() < 0.9:
		s["best"] = INF
	if (via.is_empty() and g.length() < 0.7) or t - float(s["best_t"]) > 3.0:   # (in - or held up: down where it is)
		return {"move": Vector3.ZERO, "speed": 0.0, "clip": "crouch", "face": away.normalized()}
	return {"move": g.normalized(), "speed": RUN, "clip": "run", "face": g.normalized()}


## Inside the nearest doorway not toward the shooting (town-local); with none, a run straight away from it.
static func shelter(doors: Variant, tl: Vector3, at: Vector3) -> Vector3:
	var best := INF
	var goal := tl + (Vector3(tl.x - at.x, 0, tl.z - at.z).normalized() if Vector2(tl.x - at.x, tl.z - at.z).length() > 0.1 else Vector3.RIGHT) * 22.0
	if doors is Array:
		for d in doors:
			var p: Vector3 = (d[0] as Vector3) - (d[1] as Vector3) * 1.6
			p.y = 0.0
			var k := Vector2(p.x - tl.x, p.z - tl.z).length()
			var near := Vector2(p.x - at.x, p.z - at.z).length()
			if k > 60.0 or near < 8.0:
				continue
			var score := k + maxf(0.0, Vector2(tl.x - at.x, tl.z - at.z).length() - near) * 1.5
			if score < best:
				best = score
				goal = p
	return goal
