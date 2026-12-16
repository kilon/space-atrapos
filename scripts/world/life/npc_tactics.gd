extends RefCounted
## How the enemies fight (no class_name: loaded by path - `load("res://scripts/world/life/npc_tactics.gd")`).
## Used by every fighting CosmosNpc: the pirates on a planet (planet_step - the whole of their frame), the armed
## townsfolk and guards (act - the town's code keeps its own aiming and shooting). Its state lives in the NPC's
## meta "tac" (a Dictionary) and the groups' in the cosmos node's meta "tac_groups" - no member variables anywhere.
##
##   COVER     ranged fighters pick a point the enemy's line to is blocked at (rocks, hulls, a town's walls, a ridge) that
##             has a peek point beside it; they go to it, crouch, step out to fire, and look for another when flanked.
##   ROOMS     in a town a wounded fighter walks (through the door - no teleporting) into the nearest house and holds
##             its doorway.
##   RETREAT   under RETREAT_HP of its health it breaks off - a room, cover away from the foe, else back to its lead /
##             camp - and returns above HEALED_HP.
##   HEALING   out of combat the band's medic (one a band) walks to a wounded ally and heals them, kneeling, with a glow.
##   SURROUND  a group takes slots round its target (slot_point): melee closes from several sides, gunmen hold the ring.
##   AMBUSH    a roaming / hunting band that sees a target first goes down behind cover and waits; all open fire
##             together when it's close, when one of them is hurt, or after AMBUSH_MAX seconds.
## Thinking is paced (THINK s, staggered); the cover search is budgeted (one a frame in the whole world).

const THINK := 0.4
const SIGHT := 48.0
const RETREAT_HP := 0.3
const HEALED_HP := 0.7
const AMBUSH_CLOSE := 16.0
const AMBUSH_MAX := 25.0
const AMBUSH_COOL := 60.0
const HEAL_RANGE := 2.4
const HEAL_RATE := 0.12      # of max health a second
const HEAL_BELOW := 0.85     # (an ally under this much is worth healing)
const REGEN := 1.5           # hp/s out of combat, slowly (no medic: still back on its feet)
const COVER_RANGE := 30.0
const RING_R := 18.0
const NOT_FOES := ["pirate", "skeleton", "demon", "minotaur", "guardian", "kilon"]
const FIRE_CLIPS := ["fire"]


# --- State ---------------------------------------------------------------------------------

static func st_of(n: Node) -> Dictionary:
	if not n.has_meta("tac"):
		n.set_meta("tac", {"think": randf() * THINK, "mode": "idle", "fire_t": 0.0, "hp_prev": float(n.get("hp")), "cool": 0.0})
	return n.get_meta("tac")


static func group_state(c: Node, gid: String) -> Dictionary:
	var all: Dictionary = c.get_meta("tac_groups") if c.has_meta("tac_groups") else {}
	if not c.has_meta("tac_groups"):
		c.set_meta("tac_groups", all)
	if not all.has(gid):
		all[gid] = {"ambush": false, "alerted": false, "cool_until": 0.0, "medic": 0, "t0": 0.0}
	return all[gid]


static func gid_of(n: Node) -> String:
	if is_instance_valid(n.get("dungeon")):
		return "d%d" % (n.get("dungeon") as Node).get_instance_id()
	var b := str(n.get_meta("band", ""))
	if b != "":
		return "b" + b
	if is_instance_valid(n.get("town")):
		return "t%d" % (n.get("town") as Node).get_instance_id()
	if str(n.get("role")) in ["skeleton", "demon", "guardian"]:
		return "cave" if n.get("in_cave") else "dead"   # (a cave's dead, or a dungeon's with no dungeon set: one pack by role)
	var cp := str(n.get_meta("camp", ""))
	if cp != "":
		return "c" + cp
	if n.get("role") == "pirate" and n.get("camp") != null and n.get("camp") != Vector3.ZERO:
		return "c" + str(n.get("camp"))
	return "n%d" % n.get_instance_id()


## (World space) A nudge out of its packmates' way - none of a group stood in one another (a slot each, a body apart):
## away from each closer than `r` m. The groups' lists shared (the cosmos meta "tac_space", made again twice a second).
static func spacing(n: Node3D, r := 0.9) -> Vector3:
	var c: Node = n.get("cosmos")
	if c == null:
		return Vector3.ZERO
	var sp: Dictionary = c.get_meta("tac_space") if c.has_meta("tac_space") else {}
	if now() - float(sp.get("t", -9.0)) > 0.5:
		var lists := {}
		for x in (c.get("npcs") as Array):
			if alive(x):
				var g := gid_of(x)
				if not lists.has(g):
					lists[g] = []
				lists[g].append(x)
		sp = {"t": now(), "lists": lists}
		c.set_meta("tac_space", sp)
	var out := Vector3.ZERO
	var p := n.global_position
	for x in (sp["lists"] as Dictionary).get(gid_of(n), []):
		if x == n or not is_instance_valid(x):
			continue
		var v: Vector3 = p - (x as Node3D).global_position
		var dd := v.length()
		if dd < r:
			out += (v / dd if dd > 0.01 else Vector3(cos(n.get_instance_id()), 0.0, sin(n.get_instance_id()))) * (r - dd) * 0.5
	return out


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


static func alive(x: Variant) -> bool:
	return x != null and is_instance_valid(x) and not x.get("dead") and not x.get("yielded")


## The fighters of `n`'s group (itself included), sorted by id - the same order for each of them.
static func group_of(n: Node) -> Array:
	var gid := gid_of(n)
	var out: Array = []
	var c: Node = n.get("cosmos")
	if c:
		for x in (c.get("npcs") as Array):
			if alive(x) and x.get("role") == n.get("role") and gid_of(x) == gid:
				out.append(x)
	if not out.has(n):
		out.append(n)
	out.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	return out


# --- Foes ------------------------------------------------------------------------------------

## Whom a pirate fights: you, and any NPC that isn't one of the dead / a pirate (townsfolk, guards, travellers...).
## Animals are ignored.
static func foes_for(n: Node) -> Array:
	var out: Array = []
	var c: Node = n.get("cosmos")
	if c == null:
		return out
	var w: Node3D = c.get("walker")
	if w and is_instance_valid(w) and not w.get("downed") and w.get("deck") == null:
		out.append(w)
	for x in (c.get("npcs") as Array):
		if x == n or not alive(x) or str(x.get("role")) in NOT_FOES or x.get("dungeon") != null or x.get("in_cave"):
			continue
		if x.get("friendly") == false or (x.has_meta("band") and str(x.get_meta("band")) != "" and x.get("role") == "pirate"):
			continue
		if x.get("_off") == 5 or x.get("ride") != null:
			continue
		out.append(x)
	return out


## Seeing: how far off each stance is made out (x the reach), and where its eyes - its head - are over its feet.
const STANCE_SEEN := {"stand": 1.0, "crouch": 0.55, "prone": 0.3}
const STANCE_EYE := {"stand": 1.5, "crouch": 0.95, "prone": 0.35}
const RECALL := 4.0   # s a target gone out of sight is still known (where it went to cover)


## How far off `x` is made out by someone whose sight reaches `reach`: less crouched, far less lying flat (meta "stance").
static func seen_reach(x: Node, reach: float) -> float:
	return reach * float(STANCE_SEEN.get(str(x.get_meta("stance", "stand")), 1.0))


## Does `n` see `x`: within its reach (x's stance shortening it) and a clear line from its eyes to x's head - no
## building, palisade, prop, boulder, trunk, hull or rise of the ground between.
static func sees(n: Node3D, x: Node3D, reach: float) -> bool:
	if not alive(x):
		return false
	if n.global_position.distance_to(x.global_position) > seen_reach(x, reach):
		return false
	var nu: Vector3 = n.up() if n.has_method("up") else Vector3.UP
	var xu: Vector3 = x.up() if x.has_method("up") else nu
	var eye := n.global_position + nu * 1.6
	var head := x.global_position + xu * float(STANCE_EYE.get(str(x.get_meta("stance", "stand")), 1.4))
	return not blocked(n, eye, head)


## The nearest of `list` that `n` sees within `reach` (the three nearest in reach looked at - a line each).
static func nearest_seen(n: Node3D, list: Array, reach: float) -> Node3D:
	var near: Array = []
	for x in list:
		if not alive(x):
			continue
		var d := (x as Node3D).global_position.distance_to(n.global_position)
		if d < seen_reach(x, reach):
			near.append([d, x])
	near.sort_custom(func(p, q): return p[0] < q[0])
	for i in mini(near.size(), 3):
		if sees(n, near[i][1], reach):
			return near[i][1]
	return null


static func nearest(n: Node3D, list: Array, reach: float) -> Node3D:
	var best: Node3D = null
	var bd := reach * reach
	for x in list:
		if not alive(x):
			continue
		var d := (x as Node3D).global_position.distance_squared_to(n.global_position)
		if d < bd:
			bd = d
			best = x
	return best


# --- Geometry (pure: tests call these) ---------------------------------------------------------

static func flat(v: Vector3, up: Vector3) -> Vector3:
	return v - up * v.dot(up)


## Slot `idx` of `count` round `target`, `radius` m off: the first on the side `base` (a direction from the target),
## the rest evenly round it.
static func slot_point(target: Vector3, up: Vector3, idx: int, count: int, radius: float, base: Vector3) -> Vector3:
	var b := flat(base, up)
	if b.length() < 0.01:
		b = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD)
	b = b.normalized()
	return target + b.rotated(up, TAU * float(idx) / float(maxi(count, 1))) * radius


## The cover from `cands` (world points): one the foe's line is blocked at (chest height), with a peek point beside it the
## line is open from. `blocked` is Callable(a, b) -> bool for the line a-b. {} when none. Scored by the walk to it and by how
## near `want` m from the foe it is; `away` > 0 asks the far ones (a retreat).
static func pick_cover(cands: Array, me: Vector3, foe: Vector3, up: Vector3, blocked: Callable, want := 18.0, away := 0.0) -> Dictionary:
	var best := {}
	var bs := INF
	var eye := up * 1.3
	var feye := foe + up * 1.4
	for c: Vector3 in cands:
		if not blocked.call(feye, c + eye):
			continue
		var to := flat(foe - c, up)
		if to.length() < 1.0:
			continue
		var side := to.normalized().cross(up).normalized()
		var peek := Vector3.INF
		for k in [1.7, 3.2]:
			for s in [1.0, -1.0]:
				var p: Vector3 = c + side * s * k
				if peek == Vector3.INF and not blocked.call(feye, p + eye):
					peek = p
		if peek == Vector3.INF:
			continue
		var score := me.distance_to(c) + absf(c.distance_to(foe) - want) * 0.5
		if away > 0.0:
			score = me.distance_to(c) - c.distance_to(foe) * away
		if score < bs:
			bs = score
			best = {"pos": c, "peek": peek}
	return best


## May it fire? An ambush holds until the target's close or it's been given away.
static func ambush_fire_ok(dist: float, alerted: bool) -> bool:
	return alerted or dist <= AMBUSH_CLOSE


## Has it been hurt enough to break off? (hysteresis: on under RETREAT_HP, off over HEALED_HP)
static func retreating_now(hp: float, max_hp: float, was: bool) -> bool:
	var f := hp / maxf(max_hp, 1.0)
	if was:
		return f < HEALED_HP
	return f < RETREAT_HP


# --- The world's lines --------------------------------------------------------------------------

## Is the line a-b (world) blocked - a landed hull, a boulder, the ground's rise, a town's walls? (A test's world: the
## Callable in the NPC's meta "tac_blocked".)
static func blocked(n: Node, a: Vector3, b: Vector3, rocks: Array = []) -> bool:
	if n.has_meta("tac_blocked"):
		return (n.get_meta("tac_blocked") as Callable).call(a, b)
	var c: Node = n.get("cosmos")
	var pl: CosmosPlanet = n.get("planet")
	var seg := b - a
	var L := seg.length()
	if L < 0.1:
		return false
	var dir := seg / L
	if c and c.has_method("hull_hit") and c.hull_hit(a, dir, L) < L:
		return true
	var dg = n.get("dungeon")
	if is_instance_valid(dg):   # (a dungeon's walls and pillars: its solids)
		return (dg as CosmosDungeon).cam_hit(a, dir, L) < L
	if pl == null:
		return false
	var al := pl.to_local(a)
	var bl := pl.to_local(b)
	if hits_rocks(al, bl, rocks):
		return true
	if n.get("in_cave"):   # (a cave: its carved rock between)
		for f in [0.25, 0.5, 0.75]:
			if pl.shape.density(al.lerp(bl, f)) < 0.0:
				return true
		return false
	var ns := clampi(ceili(L / 2.0), 3, 16)   # (the ground's rise between: a sample every ~2 m - a knoll, a ridge's crest)
	for i in range(1, ns):
		var q := al.lerp(bl, float(i) / ns)
		var h := maxf(pl.shape.height(q.normalized()), 0.0)   # (q is the planet's own frame already)
		if q.length() < pl.radius + h + 0.35:
			return true
	if c and (load("res://scripts/world/space/bolt_block.gd") as GDScript).call("block_t", c, a, dir, L) < L:
		return true   # (a camp's palisade and tents, a town's or a farm's buildings, a harbour, trunks and boulders: what a shot would strike)
	if c and c.has_method("town_at"):
		var t: CosmosTown = c.town_at(pl, a.lerp(b, 0.5))
		if t:
			for i in 8:
				var tp := t.to_local(a.lerp(b, (i + 1.0) / 9.0))
				tp.y = 0.6
				if t.push(tp, 0.05).length() > 0.001:
					return true
	return false


## Does the line a-b (any one space) pass through a boulder or a tree's trunk of `rocks` ([position, radius, ...] - the
## planet's rocks_near: its boulders AND its trees' trunks)?
static func hits_rocks(a: Vector3, b: Vector3, rocks: Array, up := Vector3.ZERO) -> bool:
	if a.distance_to(b) < 0.01:
		return false
	for r in rocks:
		var p: Vector3 = r[0]
		var u := up if up != Vector3.ZERO else p.normalized()   # (planet-local: up is away from its centre)
		var h := float((r as Array)[2]) if (r as Array).size() > 2 else float(r[1]) * 2.0
		var pa := a - u * (a - p).dot(u)   # (a and b flattened to the rock's level: along the ground)
		var pb := b - u * (b - p).dot(u)
		var seg := pb - pa
		var sl := seg.length_squared()
		var t := clampf((p - pa).dot(seg) / sl, 0.0, 1.0) if sl > 0.0001 else 0.0
		var v := (a.lerp(b, t) - p).dot(u)   # (how high the line is over its foot there)
		if v < -0.3 or v > maxf(h, 1.5) + 0.3:
			continue
		if (pa + seg * t).distance_to(p) < maxf(float(r[1]) * 0.9, 0.2):
			return true
	return false


## Cover points behind boulders and trunks (space of `rocks`), nearest to `me` first: a point `radius + 1` m behind each
## as seen from `foe`; at most `cap`.
static func rock_cover(rocks: Array, me: Vector3, foe: Vector3, up: Vector3, cap := 9) -> Array:
	var near: Array = []
	for r in rocks:
		var d := (r[0] as Vector3).distance_to(me)
		if d < COVER_RANGE and d > 1.0:
			near.append([d, r])
	near.sort_custom(func(x, y): return x[0] < y[0])
	var out: Array = []
	for e in near:
		if out.size() >= cap:
			break
		var r: Array = e[1]
		var away := flat((r[0] as Vector3) - foe, up)
		if away.length() < 0.1:
			continue
		out.append((r[0] as Vector3) + away.normalized() * (float(r[1]) + 1.0))
	return out


static func _ground_at(pl: CosmosPlanet, w: Vector3) -> Vector3:
	var l := pl.to_local(w)
	var d := l.normalized()
	return pl.to_global(d * (pl.radius + maxf(pl.shape.height(pl.dir_local(d)), 0.0)))


## Cover candidates round `me` (world): behind each near boulder as seen from `foe`, and a ring of points (hulls, walls, rises).
static func cover_candidates(n: Node3D, foe: Vector3, up: Vector3, rocks: Array) -> Array:
	var pl: CosmosPlanet = n.get("planet")
	var out: Array = []
	var me := n.global_position
	var dg = n.get("dungeon")
	if pl:
		var world_rocks: Array = []
		for r in rocks:
			world_rocks.append([pl.to_global(r[0]), r[1]])
		out = rock_cover(world_rocks, me, foe, up)
	for rad in [4.0, 9.0, 15.0]:
		for i in 6:
			out.append(me + flat(Vector3.FORWARD, up).rotated(up, TAU * i / 6.0 + rad) * rad)
	var res: Array = []
	for p in out:
		if is_instance_valid(dg):   # (inside a dungeon: only where it can stand - not in a wall, not a drop)
			var d: CosmosDungeon = dg
			var tl := d.to_local(p)
			tl.y = d.to_local(me).y
			if d.push(tl, 0.4).length() < 0.01 and absf(d.floor_top(tl + Vector3(0, 0.05, 0)) - tl.y) < 0.6:
				res.append(p)
		elif n.get("in_cave") and pl:
			var l := pl.to_local(p).normalized()
			res.append(pl.to_global(l * (pl.radius + pl.shape.floor_below(pl.to_local(p)))))
		else:
			res.append(_ground_at(pl, p) if pl else p)
	return res


## At most one cover search a frame in the whole world.
static func budget_ok(n: Node) -> bool:
	var c: Node = n.get("cosmos")
	if c == null:
		return true
	var f := Engine.get_process_frames()
	if int(c.get_meta("tac_frame", -1)) == f:
		return false
	c.set_meta("tac_frame", f)
	return true


# --- Thinking -----------------------------------------------------------------------------------

static func _up(n: Node3D) -> Vector3:
	var dg = n.get("dungeon")
	if is_instance_valid(dg):
		return (dg as Node3D).global_basis.y
	var t = n.get("town")
	if is_instance_valid(t):
		return (t as Node3D).global_basis.y
	if n.get("planet") != null and n.has_method("up"):
		return n.up()
	return Vector3.UP


## One think (every THINK s): who it fights and how - sets st mode / goal (world) / target.
static func _think(n: Node3D, st: Dictionary, up: Vector3, foes: Array) -> void:
	var t := now()
	st["think"] = THINK * randf_range(0.85, 1.2)
	var hp := float(n.get("hp"))
	var mx := float(n.get("max_hp"))
	var c: Node = n.get("cosmos")
	var group := group_of(n)
	var gs := group_state(c if c else n, gid_of(n))
	if hp < float(st["hp_prev"]) - 0.01:
		st["hurt_t"] = t
		if gs["ambush"]:
			gs["alerted"] = true   # (one of them shot: the ambush is sprung)
	st["hp_prev"] = hp
	var mode_band := str(n.get_meta("band_mode", "camp"))
	var tgt: Node3D = st.get("target") if is_instance_valid(st.get("target")) and alive(st.get("target")) \
			and st.get("target").get("deck") == null and st.get("target").get("downed") != true else null   # (you gone aboard a ship, or down: not shot at through its hull)
	var given := bool(st.get("given", false))
	if tgt != null and given:
		if tgt.global_position.distance_to(n.global_position) > SIGHT * 1.1:
			tgt = null
	elif tgt != null:   # (kept while it's seen - or for RECALL s once it's gone out of sight: where it went)
		if sees(n, tgt, SIGHT * 1.1):
			st["seen_t"] = t
		elif t - float(st.get("seen_t", -99.0)) > RECALL:
			tgt = null
	if tgt == null and given:
		tgt = nearest(n, foes, SIGHT)
	elif tgt == null:
		tgt = nearest_seen(n, foes, SIGHT)
		if tgt == null and t - float(st.get("hurt_t", -99.0)) < 1.0:
			tgt = nearest(n, foes, SIGHT)   # (shot at: it turns on the nearest foe, seen or not - the shot gave it away)
		if tgt:
			st["seen_t"] = t
	var hunt: Node = n.get_meta("band_target") if n.has_meta("band_target") else null
	if tgt == null and mode_band == "hunt" and alive(hunt):
		st["hunt_far"] = true   # (the band's quarry, out of sight: on toward it)
	else:
		st["hunt_far"] = false
	st["target"] = tgt
	if tgt:
		st["fight_t"] = t
	var fighting := tgt != null
	var was_ret: bool = st.get("retreat", false)
	var ret := retreating_now(hp, mx, was_ret)
	st["retreat"] = ret
	st["room"] = null
	var me := n.global_position
	if tgt == null:
		st["peek_out"] = false
		st["cover"] = null
		if gs["ambush"] and t - float(st.get("fight_t", 0.0)) > 6.0:
			gs["ambush"] = false
		if t - float(st.get("fight_t", -99.0)) > 8.0 and hp < mx:
			n.set("hp", minf(mx, hp + REGEN * THINK))
		# healing: the band's medic, never with a foe near, never while anyone of the group's been fighting
		var calm := true
		for m in group:
			if t - float(st_of(m).get("fight_t", -99.0)) < 5.0:
				calm = false
		var med: Node = null
		if int(gs["medic"]) != 0 and instance_from_id(int(gs["medic"])) != null and alive(instance_from_id(int(gs["medic"]))):
			med = instance_from_id(int(gs["medic"]))
		elif group.size() > 1:
			med = group[0]
			gs["medic"] = med.get_instance_id()
		st["heal"] = null
		if calm and med == n:
			var worst: Node3D = null
			var wf := HEAL_BELOW
			for m in group:
				var f := float(m.get("hp")) / maxf(float(m.get("max_hp")), 1.0)
				if m != n and f < wf and (m as Node3D).global_position.distance_to(me) < 60.0:
					wf = f
					worst = m
			if worst:
				st["heal"] = worst
				st["mode"] = "heal"
				st["goal"] = worst.global_position
				return
		if ret:
			st["mode"] = "rest"   # (wounded and out of sight of the foe: waits to be healed, near its lead)
			st["goal"] = _rally(n, group)
			return
		st["mode"] = "idle"
		return
	# --- a foe in sight ---
	var d := tgt.global_position.distance_to(me)
	var foe_p := tgt.global_position
	var melee := str(n.get("weapon")) == "axe" or str(n.get("role")) in ["skeleton", "guardian"]
	if ret:
		var pl: CosmosPlanet = n.get("planet")
		var tn = n.get("town")
		var rm: Variant = _room_for(n, foe_p) if (is_instance_valid(tn) or st.get("town") != null) else null
		if rm != null:
			st["mode"] = "room"
			st["goal"] = rm
			st["room"] = rm
			return
		if pl and budget_ok(n) and not melee:
			var rocks: Array = pl.rocks_near(pl.to_local(me), 40.0, "tac")
			var cands := cover_candidates(n, foe_p, up, rocks)
			var cv := pick_cover(cands, me, foe_p, up, func(a, b): return blocked(n, a, b, rocks), 30.0, 0.5)
			if not cv.is_empty():
				st["mode"] = "retreat"
				st["goal"] = cv["pos"]
				return
		st["mode"] = "retreat"
		st["goal"] = me + flat(me - foe_p, up).normalized() * 12.0 if flat(me - foe_p, up).length() > 0.1 else _rally(n, group)
		var rl := _rally(n, group)
		if rl.distance_to(me) > 4.0 and rl.distance_to(foe_p) > d:
			st["goal"] = rl   # (back to its lead / camp, when that's away from the foe)
		return
	# ambush: a roaming band that saw its target first
	if mode_band in ["roam", "hunt"] and group.size() >= 2 and str(n.get("role")) == "pirate":
		if not gs["ambush"] and not gs["alerted"] and t > float(gs["cool_until"]) and d > AMBUSH_CLOSE + 2.0:
			gs["ambush"] = true
			gs["alerted"] = false
			gs["t0"] = t
		if gs["ambush"]:
			var near := INF
			for m in group:
				near = minf(near, (m as Node3D).global_position.distance_to(foe_p))
			if near <= AMBUSH_CLOSE or t - float(gs["t0"]) > AMBUSH_MAX or (t - float(st.get("hurt_t", -99.0)) < 1.5):
				gs["alerted"] = true
			if gs["alerted"]:
				gs["ambush"] = false
				gs["cool_until"] = t + AMBUSH_COOL
			else:
				if st.get("cover") == null:
					_to_cover(n, st, foe_p, up, 22.0)
				st["mode"] = "ambush"
				return
	if not gs["ambush"] and t > float(gs["cool_until"]):
		gs["alerted"] = false
	# surround: a slot each round the target
	var idx := group.find(n)
	var base := Vector3.ZERO
	var cen := Vector3.ZERO
	for m in group:
		cen += (m as Node3D).global_position
	cen /= group.size()
	base = cen - foe_p
	if melee:
		var rad := 1.7 if d < 11.0 else 9.0
		st["mode"] = "melee"
		st["goal"] = slot_point(foe_p, up, idx, group.size(), rad, base)
		return
	# ranged: cover to cover, a peek to fire - or the ring
	var cover = st.get("cover")
	var flanked := cover != null and not blocked(n, foe_p + up * 1.4, (cover as Vector3) + up * 1.3, n.get("planet").rocks_near(n.get("planet").to_local(me), 40.0, "tac") if n.get("planet") else [])
	if cover == null or flanked or me.distance_to(cover as Vector3) > COVER_RANGE * 1.5:
		_to_cover(n, st, foe_p, up, 20.0)
	if st.get("cover") != null:
		st["mode"] = "cover"
		return
	st["mode"] = "ring"
	st["goal"] = slot_point(foe_p, up, idx, group.size(), RING_R + (idx % 2) * 4.0, base)


static func _to_cover(n: Node3D, st: Dictionary, foe_p: Vector3, up: Vector3, want: float) -> void:
	var pl: CosmosPlanet = n.get("planet")
	var cv := {}
	if n.has_meta("tac_blocked"):
		var cands: Array = n.get_meta("tac_cands") if n.has_meta("tac_cands") else []
		cv = pick_cover(cands, n.global_position, foe_p, up, n.get_meta("tac_blocked"), want)
	elif (pl or is_instance_valid(n.get("dungeon"))) and budget_ok(n):
		var rocks: Array = pl.rocks_near(pl.to_local(n.global_position), 40.0, "tac") if pl and not is_instance_valid(n.get("dungeon")) else []
		cv = pick_cover(cover_candidates(n, foe_p, up, rocks), n.global_position, foe_p, up, func(a, b): return blocked(n, a, b, rocks), want)
	elif st.get("cover") != null:
		return   # (no budget this frame: keeps the one it has)
	if cv.is_empty():
		st["cover"] = null
		return
	st["cover"] = cv["pos"]
	st["peek"] = cv["peek"]
	st["goal"] = cv["pos"]
	st["peek_t"] = randf_range(1.0, 2.2)
	st["peek_out"] = true   # (it steps out to fire first: a fighter in cover that never shot would be no threat)


## Where it falls back to: its band's lead, else its camp (world).
static func _rally(n: Node3D, group: Array) -> Vector3:
	for m in group:
		if m != n and m.get_meta("band_lead", false) and alive(m):
			return (m as Node3D).global_position
	var pl: CosmosPlanet = n.get("planet")
	var cp: Vector3 = n.get("camp")
	if pl and cp != Vector3.ZERO:
		return pl.to_global(cp)
	return n.global_position


## A house's doorway near it in a town (world): in through the door - null if none within 40 m.
static func _room_for(n: Node3D, foe_p: Vector3) -> Variant:
	var t: CosmosTown = n.get("town")
	if not is_instance_valid(t):
		var c: Node = n.get("cosmos")
		t = c.town_at(n.get("planet"), n.global_position) if c and c.has_method("town_at") and n.get("planet") else null
	if t == null or t.doors.is_empty():
		return null
	var tl := t.to_local(n.global_position)
	var best: Variant = null
	var bd := 40.0
	for d in t.doors:
		var thr: Vector3 = d[0]
		var out: Vector3 = d[1]
		var inside := thr - out * 1.3
		inside.y = 0.0
		var dd := Vector2(inside.x - tl.x, inside.z - tl.z).length()
		var fd := Vector2(inside.x, inside.z).distance_to(Vector2(t.to_local(foe_p).x, t.to_local(foe_p).z))
		if dd < bd and fd > 6.0:
			bd = dd
			best = t.to_global(inside)
	return best


# --- Acting -------------------------------------------------------------------------------------

## The per-frame intent of a fighting `n` (thinks when its time's up): {"move": world flat dir, "speed", "face": world flat dir
## or ZERO, "fire": may fire now, "clip": the pose} - for the caller to apply (a town's guards: in town-local space).
static func act(n: Node3D, delta: float, foes: Array) -> Dictionary:
	var st := st_of(n)
	var up := _up(n)
	st["think"] = float(st["think"]) - delta
	if float(st["think"]) <= 0.0:
		_think(n, st, up, foes)
	var mode := str(st["mode"])
	var out := {"move": Vector3.ZERO, "speed": 3.0, "face": Vector3.ZERO, "fire": false, "clip": "gun_idle", "mode": mode}
	var tgt: Node3D = st.get("target") if alive(st.get("target")) else null
	var me := n.global_position
	var goal := Vector3.INF
	if st.get("goal") != null and mode not in ["idle"]:
		goal = st["goal"]
	var gs := group_state(n.get("cosmos") if n.get("cosmos") else n, gid_of(n))
	var to_foe := flat(tgt.global_position - me, up) if tgt else Vector3.ZERO
	var dist := to_foe.length()
	match mode:
		"cover":
			var cover: Vector3 = st["cover"]
			st["peek_t"] = float(st.get("peek_t", 1.0)) - delta
			if st["peek_t"] <= 0.0:
				st["peek_out"] = not st.get("peek_out", false)
				st["peek_t"] = randf_range(1.2, 2.0) if st["peek_out"] else randf_range(1.0, 2.4)
			goal = st["peek"] if st.get("peek_out", false) else cover
			out["face"] = to_foe
			var at := flat(goal - me, up).length() < 0.7
			out["clip"] = "gun_walk" if not at else ("gun_idle" if st.get("peek_out", false) else _crouch(n))
			out["fire"] = at and st.get("peek_out", false)
		"ring":
			out["face"] = to_foe
			out["fire"] = dist < SIGHT   # (strafing to its slot, firing as it goes: a slot it's pushed off - a palisade,
			# a hull - never held its fire for good)
			out["clip"] = "gun_walk"
		"ambush":
			var at2 := st.get("cover") == null or flat(Vector3(st["cover"]) - me, up).length() < 0.7
			out["face"] = to_foe
			out["clip"] = _crouch(n) if at2 else "gun_walk"
			out["fire"] = ambush_fire_ok(dist, gs["alerted"]) and at2
			if st.get("cover") == null:
				goal = Vector3.INF
		"melee":
			out["face"] = to_foe
			out["speed"] = 4.5
			out["clip"] = "run"
		"retreat", "room":
			out["speed"] = 4.4
			out["clip"] = "gun_run" if _has(n, "gun_run") else "run"
			out["fire"] = mode == "room" and flat(goal - me, up).length() < 1.2 and dist < SIGHT
			if out["fire"]:
				out["face"] = to_foe
				out["clip"] = "gun_idle"
		"rest":
			out["clip"] = _crouch(n) if flat(goal - me, up).length() < 4.0 else "gun_walk"
			if t_healing(n):
				goal = Vector3.INF
				out["clip"] = "crouch" if _has(n, "crouch") else "idle"
		"heal":
			var ally: Node3D = st.get("heal") if alive(st.get("heal")) else null
			if ally == null:
				st["mode"] = "idle"
			else:
				goal = ally.global_position
				var dd := flat(goal - me, up).length()
				if dd < HEAL_RANGE:
					goal = Vector3.INF
					out["face"] = flat(ally.global_position - me, up)
					out["clip"] = "heal" if _has(n, "heal") else "idle"
					_heal(n, ally, delta)
				else:
					out["clip"] = "gun_walk"
	if goal != Vector3.INF:
		var g := flat(goal - me, up)
		if g.length() > (0.5 if mode in ["cover", "ambush"] else 1.0):
			out["move"] = g.normalized()
			if out["face"] == Vector3.ZERO:
				out["face"] = g
			if out["speed"] == 3.0:
				out["speed"] = 2.2 if mode in ["cover", "ring"] else 3.0
		elif mode == "heal" or mode == "idle":
			pass
	return out


static func _crouch(n: Node) -> String:
	var a: AnimationPlayer = n.get("_anim")
	if a and a.has_animation("gun_crouch"):
		return "gun_crouch"
	return "gun_idle"


## The gaits' own pace (m/s at their clip's own rate: the stride a cycle over the cycle's time - moves.gd), and the most
## a body steps sideways / backwards with the rifle up (realistic: aimed movement is slow).
const GAIT := {"walk": 1.07, "gun_walk": 1.07, "gun_advance": 1.39, "gun_back": 0.92, "gun_strafe_l": 0.94, "gun_strafe_r": 0.94,
		"run": 2.99, "gun_run": 2.99}
const SIDE_MAX := 1.3
const ADVANCE_MAX := 2.0
const BACK_MAX := 1.15
const CLOSE_R := 2.0          # m: in this close a rifleman strikes (the butt, a kick) rather than shoots
const BUTT_DMG := 16.0
const KICK_DMG := 12.0


## The gait for moving `move` (a unit way, or ZERO) at `speed` m/s while facing `facing` (both flat on `up`): the clip by
## the way it goes against the way it faces (ahead, sideways, backwards - aiming; or a carry / a run), the speed held to
## what that gait can do, and the clip's rate matched to it (the feet planted: no sliding). [clip, speed, rate] - the
## clip as asked when it isn't a gait or the body hasn't the clip.
static func gait(n: Node, clip: String, move: Vector3, speed: float, facing: Vector3, up: Vector3, aiming: bool) -> Array:
	var armed := _has(n, "gun_aim") and (str(n.get("role")) == "pirate" or str(n.get("weapon")) in ["rifle", "bow"])
	var v := move.length() * speed
	if not (clip in GAIT or clip in ["gun_idle", "guard", "idle", "gun_aim"]):
		return [clip, speed, 1.0]
	if v < 0.15:   # (standing: on the sights, or easy)
		if armed:
			return ["gun_aim" if aiming else "gun_idle", speed, 1.0]
		return [clip, speed, 1.0]
	var c := clip
	var md := flat(move, up).normalized()
	var f := flat(facing, up).normalized()
	var fw := md.dot(f)
	if armed and aiming:
		if fw > 0.7:
			c = "gun_advance"   # (closing in on the sights - never faster than a body steadies a rifle at)
			v = minf(v, ADVANCE_MAX)
		elif fw < -0.6:
			c = "gun_back"
			v = minf(v, BACK_MAX)
		else:
			c = "gun_strafe_l" if md.dot(up.cross(f)) > 0.0 else "gun_strafe_r"
			v = minf(v, SIDE_MAX)
	elif armed:
		c = "gun_walk" if v < 1.9 else "gun_run"
	elif clip in ["walk", "run"]:
		c = "walk" if v < 2.2 else "run"
	if not _has(n, c) or not GAIT.has(c):
		return [clip, speed, 1.0]
	return [c, v / maxf(move.length(), 0.001), clampf(v / float(GAIT[c]), 0.55, 1.7)]


static func _has(n: Node, clip: String) -> bool:
	var a: AnimationPlayer = n.get("_anim")
	return a != null and a.has_animation(clip)


static func t_healing(n: Node) -> bool:
	return now() - float(n.get_meta("healed_t", -99.0)) < 0.7


## The medic's work: `ally` mends HEAL_RATE of its health a second while it's near; a green glow over them.
static func _heal(n: Node3D, ally: Node3D, delta: float) -> void:
	var mx := float(ally.get("max_hp"))
	ally.set("hp", minf(mx, float(ally.get("hp")) + mx * HEAL_RATE * delta))
	ally.set_meta("healed_t", now())
	var st := st_of(ally)
	st["hp_prev"] = float(ally.get("hp"))
	var fx: MeshInstance3D = ally.get_node_or_null("HealFx")
	if fx == null:
		fx = MeshInstance3D.new()
		fx.name = "HealFx"
		var m := SphereMesh.new()
		m.radius = 0.7
		m.height = 1.4
		fx.mesh = m
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.3, 1.0, 0.5, 0.22)
		mat.emission_enabled = true
		mat.emission = Color(0.3, 1.0, 0.5)
		fx.material_override = mat
		fx.position = Vector3(0, 1.0, 0)
		fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ally.add_child(fx)
	fx.visible = true
	fx.scale = Vector3.ONE * (1.0 + 0.12 * sin(now() * 7.0))
	fx.set_meta("until", now() + 0.5)
	if not ally.has_meta("heal_fx_t"):
		ally.set_meta("heal_fx_t", true)
		var tm := ally.get_tree().create_timer(0.6)
		tm.timeout.connect(func(): _fade(ally))


static func _fade(ally: Node) -> void:
	if not is_instance_valid(ally):
		return
	ally.remove_meta("heal_fx_t")
	var fx: Node3D = ally.get_node_or_null("HealFx")
	if fx == null:
		return
	if now() < float(fx.get_meta("until", 0.0)):
		var tm := ally.get_tree().create_timer(0.3)
		ally.set_meta("heal_fx_t", true)
		tm.timeout.connect(func(): _fade(ally))
	else:
		fx.visible = false


# --- A pirate on a planet: its whole frame -------------------------------------------------------

## The pirates' planet frame (CosmosNpc._process calls it): true when it handled the frame.
static func planet_step(n: Node3D, delta: float) -> bool:
	var pl: CosmosPlanet = n.get("planet")
	var c: Node = n.get("cosmos")
	if pl == null or c == null:
		return false
	var bs = n.get_meta("band_board") if n.has_meta("band_board") else null
	if bs != null and is_instance_valid(bs) and n.get("ride") == null and str(n.get_meta("band_mode", "")) == "roam" and n.get("_off") == 0:
		n.call("board_pirate", bs)   # (the band's raid: up its ramp - CosmosNpc._to_ride walks it)
		return true
	var u: Vector3 = n.up()
	var st := st_of(n)
	var foes := foes_for(n) if float(st["think"]) - delta <= 0.0 else []
	var it := act(n, delta, foes)
	var mode := str(it["mode"])
	var move: Vector3 = it["move"]
	var speed: float = it["speed"]
	var clip: String = it["clip"]
	var facing: Vector3 = n.get("facing")
	# (busy: a flinch playing, or just after a shot or a blow - timed by the game's own delta, never by the clip's playback,
	# which a frame stepped by hand never advances)
	st["busy_t"] = float(st.get("busy_t", 0.0)) - delta
	var busy: bool = float(st["busy_t"]) > 0.0 or (n.get("_anim") != null and str(n.get("_clip")) in ["hit", "gun_hit"] and (n.get("_anim") as AnimationPlayer).is_playing())
	var tgt: Node3D = st.get("target") if alive(st.get("target")) else null
	if mode == "idle":
		var bm := str(n.get_meta("band_mode", "camp"))
		var goal := Vector3.INF
		if bm in ["roam", "return", "hunt"] and n.has_meta("band_goal"):
			goal = pl.to_global(n.get_meta("band_goal"))
			var group := group_of(n)
			if not n.get_meta("band_lead", false):
				for m in group:
					if m != n and m.get_meta("band_lead", false) and alive(m):
						var idx := group.find(n)
						goal = slot_point((m as Node3D).global_position, u, idx, group.size(), 3.5 + (idx % 3) * 1.5, (m as Node3D).global_position - goal)
						break
			if st.get("hunt_far", false) and n.has_meta("band_target") and alive(n.get_meta("band_target")):
				goal = (n.get_meta("band_target") as Node3D).global_position
		elif bm == "camp" or not n.has_meta("band_goal"):
			var t: float = n.get("_t") - delta
			if t <= 0.0:
				t = randf_range(3.0, 7.0)
				var tt := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, randf() * TAU)
				n.set("_goal", n.get("camp") + pl.dir_local(tt) * randf_range(3.0, 14.0))
			n.set("_t", t)
			goal = pl.to_global(n.get("_goal"))
			var g0 := flat(goal - n.global_position, u)
			if g0.length() > 1.0:
				move = g0.normalized() * 0.6
				facing = g0.normalized()
				clip = "walk"
			else:
				clip = "guard"
			goal = Vector3.INF
		if goal != Vector3.INF:
			var g := flat(goal - n.global_position, u)
			if g.length() > 2.0:
				move = g.normalized() * (1.0 if g.length() > 14.0 else 0.6)
				facing = g.normalized()
				clip = "walk"
				speed = 3.0 * (1.6 if g.length() > 14.0 and str(n.get_meta("band_mode", "")) in ["return", "hunt"] else 1.0)
			else:
				clip = "guard"
	elif not (it["face"] as Vector3).is_zero_approx():
		facing = n.get("_turn").step(facing, it["face"], u, delta) if n.get("_turn") else (it["face"] as Vector3).normalized()
	if move.length() < 0.01 and mode in ["retreat", "room"]:
		clip = _crouch(n)
	# the gait: the clip by the way it moves against the way it faces, its pace matched (the feet planted)
	var aiming: bool = tgt != null and mode in ["cover", "ring", "ambush", "room"] and not (it["face"] as Vector3).is_zero_approx()
	var ga := gait(n, clip, move, speed, facing, u, aiming)
	clip = ga[0]
	speed = ga[1]
	if st.has("strike") or (str(n.get("_clip")) in ["fire", "gun_butt", "gun_kick"] and float(st["busy_t"]) > 0.0):
		move = Vector3.ZERO   # (mid-blow, or the shot: planted - the feet never slide under a standing pose)
	if not busy:
		n.call("_play", clip)
		var an: AnimationPlayer = n.get("_anim")
		if an and GAIT.has(clip):
			an.speed_scale = float(ga[2])
	# in close: the rifle's butt or a kick, rather than a shot - the blow landing on the clip's own frame
	if mode != "melee" and tgt and not busy and not st.has("strike") and float(st["fire_t"]) <= 0.0 and _has(n, "gun_butt") \
			and flat(tgt.global_position - n.global_position, u).length() < CLOSE_R:
		var kick := _has(n, "gun_kick") and randf() < 0.35
		n.call("_play", "gun_kick" if kick else "gun_butt", true)
		st["strike"] = {"t": (6.0 if kick else 8.0) / 30.0, "tgt": tgt, "dmg": KICK_DMG if kick else BUTT_DMG}
		st["fire_t"] = 1.6
		st["busy_t"] = 0.6 if kick else 0.75
		move = Vector3.ZERO
	if st.has("strike"):
		var sk: Dictionary = st["strike"]
		sk["t"] = float(sk["t"]) - delta
		if float(sk["t"]) <= 0.0:
			var t2 = sk["tgt"]
			if is_instance_valid(t2) and not t2.get("dead") and not t2.get("downed") and n.global_position.distance_to((t2 as Node3D).global_position) < CLOSE_R + 0.8:
				t2.call("hurt", float(sk["dmg"]), n.global_position)
			st.erase("strike")
	if mode == "melee" and tgt and not busy and float(st["fire_t"]) <= 0.0 and n.global_position.distance_to(tgt.global_position) < 2.3:
		st["fire_t"] = 1.2
		tgt.call("hurt", 12.0, n.global_position)
		n.call("_play", "cross", true)
		st["busy_t"] = 0.5
	# shooting
	var fire_t: float = float(st["fire_t"]) - delta
	if it["fire"] and tgt and not busy and fire_t <= 0.0:
		fire_t = _shoot(n, tgt, u)
		st["busy_t"] = 0.25
		move = Vector3.ZERO   # (planted for the shot)
	st["fire_t"] = fire_t
	# moving
	if move.length() > 0.01:
		n.global_position += move * speed * delta
	var local := n.global_position - pl.global_position
	var d := local.normalized()
	n.global_position = pl.global_position + d * (pl.radius + maxf(pl.shape.height(pl.dir_local(d)), 0.0))
	if c.get("builds") and c.builds.planet == pl:
		n.global_position += c.builds.push_body(n.global_position, 0.45, true)
	var tn: CosmosTown = c.town_at(pl, n.global_position) if c.has_method("town_at") and Engine.get_process_frames() % 4 == int(n.get_instance_id() % 4) else null
	if tn:
		var tl := tn.to_local(n.global_position)
		var pu := tn.push(Vector3(tl.x, 0.5, tl.z), 0.4)
		if pu.length() > 0.0001:
			n.global_position += tn.global_basis * Vector3(pu.x, 0.0, pu.z)
	facing = (facing - d * facing.dot(d)).normalized()
	if facing.length() < 0.5:
		facing = d.cross(Vector3.RIGHT).normalized()
	n.set("facing", facing)
	n.global_basis = Basis.looking_at(facing, d)
	return true



## A pirate's shot at `tgt`: you - a real bolt; anyone else - a harmless bolt for the look and a hit by chance with the
## weapon's damage. Returns the pause till the next.
static func _shoot(n: Node3D, tgt: Node3D, u: Vector3) -> float:
	var c: Node = n.get("cosmos")
	var facing: Vector3 = n.get("facing")
	var muzzle := n.global_position + u * 1.35 + facing * 0.7
	var aim: Vector3 = tgt.global_position + (tgt.up() if tgt.has_method("up") else u) * 1.1 - muzzle
	var pd := aim.length()
	var spread := 0.008 + pd * 0.0004
	var dir := aim.normalized() + Vector3(randfn(0, spread), randfn(0, spread), randfn(0, spread))
	var kw: Dictionary = n.call("kit_weapon")
	var dmg := 7.0 * float(kw.get("damage", 14.0)) / 14.0
	if tgt == c.get("walker"):
		CosmosBolt.fire(c, muzzle, dir, "enemy", dmg)
	else:
		CosmosBolt.fire(c, muzzle, dir, "enemy", 0.0)
		if randf() < clampf(0.85 - pd * 0.012, 0.2, 0.8):
			tgt.call("hurt", dmg * 1.4, n.global_position)
	n.call("_play", "fire", true)
	return 1.15 * randf_range(0.8, 1.3) * clampf(float(kw.get("interval", 0.22)) / 0.22, 0.6, 3.0)


# --- The dead of a dungeon or a cave --------------------------------------------------------------------

## What a skeleton, a demon or a guardian (not a lord - scale over 1.5 - nor the Minotaur) does about `tgt` at `d` m: act's
## intent, or {} (idle / not theirs: the caller's own fight). Skeletons and guardians close from slots; demons take cover
## behind pillars and walls and fire from it; all fall back when low.
static func foe_intent(n: Node3D, delta: float, tgt: Node3D, d: float) -> Dictionary:
	if str(n.get("role")) not in ["skeleton", "demon", "guardian"] or float(n.get("scale_k")) > 1.5 or n.get("yielded"):
		return {}
	st_of(n)["given"] = true   # (the dungeon's own fight chose its target: no sight test - NpcTactics.sees is the camps' and the bands')
	var it := act(n, delta, [tgt] if tgt and d < 22.0 else [])
	if it["mode"] == "idle" or it["mode"] == "rest" or not alive(st_of(n).get("target")):
		return {}
	return it
