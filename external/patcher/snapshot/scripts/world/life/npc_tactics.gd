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
##   PRESS     a foe gone behind cover isn't forgotten: the group shares where it was last seen (MEMORY s) and closes in
##             on it by bounds - half of them move (PRESS_STEP m nearer, each on its own angle, fanned out to both sides,
##             so the cover stops covering), the other half hold crouched, aimed at the spot, and fire the moment it shows;
##             then they swap (BOUND_T s). Seen again: the fight as before.
##   FORMATION in a fight they take cover at different angles round the foe (pick_cover's `taken`), and while one of
##             them runs to new cover the others peek and fire to cover it.
##   GRENADES  a pirate whose foe has been out of sight a while behind cover (pressing, or in cover itself) lobs a shock
##             grenade at where it was last seen - over the cover - never where its own people stand; one thrower a
##             group at a time (NADE_GROUP_CD), NADES each (shock_grenade.gd: the blast, then the electric field).
##   GUNPLAY   how it aims, fires in bursts, is pinned down, moves up and flanks: npc_gunplay.gd.
## Thinking is paced (THINK s, staggered); the cover search is budgeted (one a frame in the whole world).

const THINK := 0.4
const SIGHT := 48.0
const CALM_V := 1.7       # m/s: the most it moves while it has noticed nothing (a walk - npc_awareness)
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
const COVER_TRIES := 16      # (the best places looked at in one search)
const COVER_US := 2500       # us a frame of looking along the lines to them
const NOT_FOES := ["pirate", "skeleton", "demon", "minotaur", "guardian", "kilon"]
const FIRE_CLIPS := ["fire"]
const NADE := "res://scripts/world/life/shock_grenade.gd"
const AWARE := "res://scripts/world/life/npc_awareness.gd"
const PD := "res://scripts/world/life/pirate_director.gd"
const LIFE := "res://scripts/world/life/camp_life.gd"
const MEDIC := "res://scripts/world/life/npc_medic.gd"
const GUNPLAY := preload("res://scripts/world/life/npc_gunplay.gd")
const NADES := 2             # a pirate's grenades
const NADE_MIN := 7.0        # m: not at its own feet...
const NADE_MAX := 26.0       # ...nor past a throw
const NADE_HIDDEN := 1.5     # s the foe's been out of sight before one's thrown
const NADE_CD := 14.0        # s between one pirate's throws
const NADE_GROUP_CD := 7.0   # s between the group's
const NADE_RELEASE := 13.0 / 30.0   # (gun_throw's "release" mark)
const NADE_CLIP_T := 28.0 / 30.0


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


## (World space) A nudge out of the way of anyone near - no two people stood in one another, a formation's members, a band
## and strangers alike: away from each closer than `r` m. Everyone filed by SPACE_CELL m cells of their own world (planet-
## or dungeon-local - the floating origin moves the world's frame), made again twice a second (the cosmos meta "tac_space");
## a look reads its own cell and the ones round it.
const SPACE_CELL := 6.0

static func _space_frame(x: Node) -> Node3D:
	var f = x.get("dungeon")
	if f == null or not is_instance_valid(f):
		f = x.get("planet")
	return f if f != null and is_instance_valid(f) else null


static func spacing(n: Node3D, r := 0.9) -> Vector3:
	var c: Node = n.get("cosmos")
	if c == null:
		return Vector3.ZERO
	var sp: Dictionary = c.get_meta("tac_space") if c.has_meta("tac_space") else {}
	if now() - float(sp.get("t", -9.0)) > 0.5 or not sp.has("cells"):
		var cells := {}
		for x in (c.get("npcs") as Array):
			if not alive(x):
				continue
			var f := _space_frame(x)
			if f == null:
				continue
			var fk := f.get_instance_id()
			if not cells.has(fk):
				cells[fk] = {}
			var k := Vector3i((f.to_local((x as Node3D).global_position) / SPACE_CELL).floor())
			if not cells[fk].has(k):
				cells[fk][k] = []
			cells[fk][k].append(x)
		sp = {"t": now(), "cells": cells}
		c.set_meta("tac_space", sp)
	var f0 := _space_frame(n)
	if f0 == null:
		return Vector3.ZERO
	var mine: Dictionary = (sp["cells"] as Dictionary).get(f0.get_instance_id(), {})
	var out := Vector3.ZERO
	var p := n.global_position
	var k0 := Vector3i((f0.to_local(p) / SPACE_CELL).floor())
	for dx in 3:
		for dy in 3:
			for dz in 3:
				for x in mine.get(k0 + Vector3i(dx - 1, dy - 1, dz - 1), []):
					if x == n or not is_instance_valid(x):
						continue
					var v: Vector3 = p - (x as Node3D).global_position
					var dd := v.length()
					if dd < r:
						out += (v / dd if dd > 0.01 else Vector3(cos(n.get_instance_id()), 0.0, sin(n.get_instance_id()))) * (r - dd) * 0.5
	return out


## A person's own pace and rhythm (0.92..1.08, the same for them always): no two walk or stand quite alike - their gait's
## pace and clip rate, their idle's, their cross-fades.
static func jitter(n: Object) -> float:
	return 0.92 + 0.16 * float(posmod(int(n.get_instance_id()) * 2654435761, 1000)) / 1000.0


## The world points the state keeps (cover, peek spot, goals, where the foe was last seen).
const POS_KEYS := ["goal", "cover", "peek", "press_goal", "lk", "aw_spot", "search_goal", "flank_goal"]


## A world moves under its people: in the game's frame a spot on a planet's ground goes ~50 m a second (its orbit,
## the floating origin), so a point kept from one think to the next would be metres off. Each state remembers the
## planet's transform its points were taken in ("xf"); here they're carried to where that ground is now.
static func rebase(d: Dictionary, keys: Array, pl: Node3D) -> void:
	var now_xf: Transform3D = pl.global_transform
	if d.has("xf") and d.get("xf_of") == pl.get_instance_id():
		var old: Transform3D = d["xf"]
		if not old.is_equal_approx(now_xf):
			var fix := now_xf * old.affine_inverse()
			for k in keys:
				var v = d.get(k)
				if v is Vector3 and (v as Vector3).is_finite():
					d[k] = fix * (v as Vector3)
			var nd = d.get("nade")
			if nd is Dictionary and (nd as Dictionary).get("at") is Vector3:
				nd["at"] = fix * (nd["at"] as Vector3)
	d["xf"] = now_xf
	d["xf_of"] = pl.get_instance_id()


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
		if str(n.get("role")) == "posse" and str(x.get("role")) != "pirate":
			continue   # (an empire's bounty hunters: after you - and the pirates - never the townsfolk)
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
const MEMORY := 45.0      # s the group remembers where a foe was last seen (and presses in on it)
const PRESS_STEP := 6.0   # m nearer a bound
const PRESS_MIN := 7.0    # m: as near as a bound goes - then on to the spot itself
const BOUND_T := 3.5      # s a bound: the movers move, the others cover them - then they swap
const COVER_APART := 0.45 # rad: allies' covers at least this far apart round the foe (a formation, not a queue)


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
static func pick_cover(cands: Array, me: Vector3, foe: Vector3, up: Vector3, blocked: Callable, want := 18.0, away := 0.0, taken: Array = []) -> Dictionary:
	return try_cover(rank_cover(cands, me, foe, up, want, away, taken), foe, up, blocked)


## The covers of `cands` worth looking at, the best first (scored - that's cheap; the lines are what costs: try_cover).
static func rank_cover(cands: Array, me: Vector3, foe: Vector3, up: Vector3, want := 18.0, away := 0.0, taken: Array = []) -> Array:
	var order: Array = []
	for c: Vector3 in cands:
		if flat(foe - c, up).length() < 1.0:
			continue
		var score := me.distance_to(c) + absf(c.distance_to(foe) - want) * 0.5
		if away > 0.0:
			score = me.distance_to(c) - c.distance_to(foe) * away
		for tk: Vector3 in taken:   # (an ally's cover on much the same line to the foe, or beside it: elsewhere, round the foe)
			var a := flat(c - foe, up)
			var b := flat(tk - foe, up)
			if c.distance_to(tk) < 3.0 or (a.length() > 0.1 and b.length() > 0.1 and a.angle_to(b) < COVER_APART):
				score += 12.0
		order.append([score, order.size(), c])
	order.sort()
	return order.slice(0, COVER_TRIES).map(func(o): return o[2])


## The first of `order` (taken off it as they're looked at) that hides one from the foe, with its peek point; {} for none -
## or none yet, the time (`until`, ticks us; 0: all of them) being up: `order` still holds the rest.
static func try_cover(order: Array, foe: Vector3, up: Vector3, blocked: Callable, until := 0) -> Dictionary:
	var eye := up * 1.3
	var feye := foe + up * 1.4
	while not order.is_empty():
		if until > 0 and Time.get_ticks_usec() > until:
			return {}
		var c: Vector3 = order.pop_front()
		if not blocked.call(feye, c + eye):
			continue
		var side := flat(foe - c, up).normalized().cross(up).normalized()
		for k in [1.7, 3.2]:
			for s in [1.0, -1.0]:
				var p: Vector3 = c + side * s * k
				if not blocked.call(feye, p + eye):
					return {"pos": c, "peek": p}
	return {}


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
	if c and (load("res://scripts/world/space/bolt_block.gd") as GDScript).call("block_t", c, a, dir, L, rocks.is_empty(), pl) < L:
		return true   # (a camp's palisade and tents, a town's or a farm's buildings, a harbour, trunks and boulders: what a shot would strike)
	var ns := clampi(ceili(L / 2.0), 3, 16)   # (the ground's rise between: a sample every ~2 m - a knoll, a ridge's crest)
	for i in range(1, ns):
		var q := al.lerp(bl, float(i) / ns)
		var h := maxf(pl.shape.height(q.normalized()), 0.0)   # (q is the planet's own frame already)
		if q.length() < pl.radius + h + 0.35:
			return true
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
		if not n.get("in_cave") and n.is_inside_tree():   # (a camp's barricades, crates and stores)
			world_rocks.append_array(GUNPLAY.camp_props((load(PD) as GDScript)._camp_nodes(n.get_tree()), pl, me, COVER_RANGE))
		out = rock_cover(world_rocks, me, foe, up, 12)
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
		GUNPLAY.hurt(st)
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
		if float(st.get("seen_t", -99.0)) == t or sees(n, tgt, SIGHT * 1.1):   # (seen now: told to the whole group)
			gs["lk"] = tgt.global_position
			gs["lk_t"] = t
			gs["foe"] = tgt.get_instance_id()
	var w_you: Node = c.get("walker") if c else null
	(load(AWARE) as GDScript).think(n, st, tgt, tgt != null and float(st.get("seen_t", -99.0)) == t, gs, t, c, w_you != null and foes.has(w_you))   # (neutral / alert / attack: npc_awareness)
	# its own care: a medkit when badly hurt; a medic's beam on the worst-hurt ally near (fighting or not - npc_medic)
	var MD: GDScript = load(MEDIC)
	MD.ensure(n)
	if MD.medkit_due(n, hp, mx):
		MD.use_medkit(n, st)
		hp = float(n.get("hp"))
	if n.get_meta("medic", false):
		var pat: Node3D = MD.patient(n)
		if pat != null:
			st["mode"] = "beam"
			st["beam"] = pat
			st["goal"] = pat.global_position
			return
	st["beam"] = null
	var fighting := tgt != null
	var was_ret: bool = st.get("retreat", false)
	var ret := retreating_now(hp, mx, was_ret)
	st["retreat"] = ret
	st["room"] = null
	var me := n.global_position
	if tgt == null and not given and not ret and _press(n, st, gs, group, up, t):
		return   # (a foe gone behind cover: not forgotten - closed in on, by bounds)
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
		if (load(AWARE) as GDScript).state(st) == "alert" and not given:   # (heard something, or lost you: searching round it)
			st["mode"] = "search"
			st["goal"] = (load(AWARE) as GDScript).search_goal(n, st, up, t)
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
			var cv := try_cover(rank_cover(cands, me, foe_p, up, 30.0, 0.5), foe_p, up, func(a, b): return blocked(n, a, b, rocks), Time.get_ticks_usec() + COVER_US)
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
	# one of a group round to its side, while the others hold it there
	var share := hp / maxf(mx, 1.0)
	if not given:
		var fl := GUNPLAY.flank(n, st, gs, group, foe_p, up, share)
		if fl != Vector3.INF:
			st["mode"] = "flank"
			st["goal"] = fl
			st["cover"] = null
			gs["cover_fire_until"] = t + 1.0
			return
	# ranged: cover to cover, a peek to fire - or the ring
	var cover = st.get("cover")
	if cover != null and GUNPLAY.moves_up(st, gs, share, d, group.size()):
		_to_cover(n, st, foe_p, up, maxf(GUNPLAY.NEAREST, d - 9.0))   # (on to a nearer one)
		cover = st.get("cover")
	var flanked := cover != null and not blocked(n, foe_p + up * 1.4, (cover as Vector3) + up * 1.3, n.get("planet").rocks_near(n.get("planet").to_local(me), 40.0, "tac") if n.get("planet") else [])
	if cover == null or flanked or me.distance_to(cover as Vector3) > COVER_RANGE * 1.5:
		_to_cover(n, st, foe_p, up, 20.0)
	if st.get("cover") != null:
		st["mode"] = "cover"
		return
	st["mode"] = "ring"
	st["goal"] = slot_point(foe_p, up, idx, group.size(), RING_R + (idx % 2) * 4.0, base)


## A foe the group saw (gs "lk", within MEMORY s) but none of them sees now: pressed in on. False when there's none to
## press (forgotten, gone aboard, down, far off). Bounding overwatch: by turns (BOUND_T) half the group moves - each to its
## own angle round the last-seen spot, PRESS_STEP m nearer, fanned out to both sides so the cover stops covering - while
## the other half holds, crouched, aimed at it (they think twice as often: the foe peeking out is fired at at once).
static func _press(n: Node3D, st: Dictionary, gs: Dictionary, group: Array, up: Vector3, t: float) -> bool:
	if not gs.has("lk") or t - float(gs.get("lk_t", -99.0)) > MEMORY:
		return false
	var foe = instance_from_id(int(gs.get("foe", 0)))
	if foe == null or not alive(foe) or foe.get("deck") != null or foe.get("downed") == true:
		gs.erase("lk")
		return false
	var lk: Vector3 = gs["lk"]
	var me := n.global_position
	var dnow := flat(me - lk, up).length()
	if dnow > SIGHT * 2.5:
		return false
	var cnt := group.size()
	var idx := maxi(group.find(n), 0)
	if t - float(gs.get("bound_t", -99.0)) > BOUND_T:
		gs["bound_t"] = t
		gs["phase"] = 1 - int(gs.get("phase", 0))
	var phase := int(gs.get("phase", 0))
	var moving := phase == 0 if cnt == 1 else idx % 2 == phase
	# the approach: from where the group stands; each its own angle off it, both sides by turns, wider down the list
	var cen := Vector3.ZERO
	for m in group:
		cen += (m as Node3D).global_position
	cen /= maxf(cnt, 1)
	var base := flat(cen - lk, up)
	if base.length() < 0.5:
		base = flat(me - lk, up)
	if base.length() < 0.01:
		base = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD)
	var side := -1.0 if idx % 2 == 0 else 1.0
	if cnt == 1:
		side = -1.0 if n.get_instance_id() % 2 == 0 else 1.0
	var spread := deg_to_rad(35.0 + 20.0 * float((idx / 2) % 3))
	var dir := base.normalized().rotated(up, side * spread)
	var r := maxf(PRESS_MIN, dnow - PRESS_STEP)
	if dnow <= PRESS_MIN + 1.0 and moving:
		r = 1.5   # (close and still not seen: on round to the spot itself - it's moved)
	if not st.has("press_goal") or bool(st.get("press_move", false)) != moving or int(st.get("press_phase_t", -1)) != int(float(gs["bound_t"]) * 10.0):
		st["press_goal"] = lk + dir * r   # (a new bound: its next point - kept till the next, not chased about)
		st["press_phase_t"] = int(float(gs["bound_t"]) * 10.0)
	st["mode"] = "press"
	st["goal"] = st["press_goal"]
	st["lk"] = lk
	st["press_move"] = moving
	st["cover"] = null
	st["peek_out"] = false
	if not moving:
		st["think"] = THINK * 0.5   # (on watch: quick to see the foe show)
	return true


## Where the group's others are taking cover (world points) - a formation spreads round the foe rather than queueing.
static func _allies_cover(n: Node3D) -> Array:
	var out: Array = []
	for m in group_of(n):
		if m != n and st_of(m).get("cover") != null:
			out.append(st_of(m)["cover"])
	return out


static func _to_cover(n: Node3D, st: Dictionary, foe_p: Vector3, up: Vector3, want: float) -> void:
	var pl: CosmosPlanet = n.get("planet")
	var cv := {}
	var t_now := now()
	var taken := _allies_cover(n)
	if n.has_meta("tac_blocked"):
		var cands: Array = n.get_meta("tac_cands") if n.has_meta("tac_cands") else []
		cv = pick_cover(cands, n.global_position, foe_p, up, n.get_meta("tac_blocked"), want, 0.0, taken)
	elif (pl or is_instance_valid(n.get("dungeon"))) and budget_ok(n):
		var rocks: Array = pl.rocks_near(pl.to_local(n.global_position), 40.0, "tac") if pl and not is_instance_valid(n.get("dungeon")) else []
		# (a few ms of it a frame; the rest of the places at its next thought, soon - kept in the planet's own frame: it turns)
		var left: Array = st.get("cover_left", []) if t_now - float(st.get("cover_left_t", -9.0)) < 1.0 else []
		if pl and not left.is_empty():
			left = left.map(func(p): return pl.to_global(p))
		else:
			left = rank_cover(cover_candidates(n, foe_p, up, rocks), n.global_position, foe_p, up, want, 0.0, taken)
		cv = try_cover(left, foe_p, up, func(a, b): return blocked(n, a, b, rocks), Time.get_ticks_usec() + COVER_US if pl else 0)
		st.erase("cover_left")
		if cv.is_empty() and not left.is_empty():
			st["cover_left"] = left.map(func(p): return pl.to_local(p))
			st["cover_left_t"] = t_now
			st["think"] = 0.05
			if st.get("cover") != null:
				return   # (the one it has meanwhile)
	elif st.get("cover") != null:
		return   # (no budget this frame: keeps the one it has)
	if cv.is_empty():
		st["cover"] = null
		return
	if st.get("cover") != cv["pos"] and n.global_position.distance_to(cv["pos"]) > 3.0:
		var c: Node = n.get("cosmos")
		group_state(c if c else n, gid_of(n))["cover_fire_until"] = now() + 2.5   # (on the move to it: the others cover it)
	if st.get("cover") != cv["pos"]:
		st["peeks"] = 0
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
	var pl0 = n.get("planet")
	if pl0 != null and is_instance_valid(pl0):   # (the points kept are world points: carried along as the world moves)
		rebase(st, POS_KEYS, pl0)
		rebase(group_state(n.get("cosmos") if n.get("cosmos") else n, gid_of(n)), ["lk", "foe_at"], pl0)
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
	if mode != "beam" and n.get_node_or_null("HealBeam") != null:
		(load(MEDIC) as GDScript).beam_off(n)
	var to_foe := flat(tgt.global_position - me, up) if tgt else Vector3.ZERO
	var dist := to_foe.length()
	var pinned := 0.0
	if tgt or mode == "press":
		var shot := GUNPLAY.shot_near(n, n.get("cosmos"), st)
		pinned = GUNPLAY.pin(st, shot, delta)
		if shot and mode == "ring":
			st["think"] = minf(float(st["think"]), 0.1)   # (shot at in the open: cover looked for at once)
	match mode:
		"cover":
			var cover: Vector3 = st["cover"]
			var pk: Vector3 = st["peek"] if st.get("peek_out", false) else cover
			var there := flat(pk - me, up).length() < 0.7
			st["peek_t"] = float(st.get("peek_t", 1.0)) - delta * (1.0 if there else 0.25)   # (its time out - and in - is counted there, not on the way: it was back in before it had fired)
			if st["peek_t"] <= 0.0:
				st["peek_out"] = not st.get("peek_out", false)
				if not st["peek_out"]:
					st["peeks"] = int(st.get("peeks", 0)) + 1
				st["peek_t"] = randf_range(1.6, 2.8) if st["peek_out"] else randf_range(0.8, 1.8)
			if now() < float(gs.get("cover_fire_until", 0.0)) and flat(cover - me, up).length() < 0.7:
				st["peek_out"] = true   # (an ally on the move: out to fire, covering it)
			if pinned > 0.0:   # (shots striking round it: down, till they stop)
				st["peek_out"] = false
				st["peek_t"] = maxf(float(st["peek_t"]), 0.2)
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
		"press":   # (closing in on where the foe went to cover: by bounds, carefully, aimed at the spot)
			var lk: Vector3 = st.get("lk", me)
			out["face"] = flat(lk - me, up)
			if st.get("press_move", false):
				out["clip"] = "gun_walk"
				out["speed"] = 2.0
			else:
				goal = Vector3.INF
				out["clip"] = _crouch(n)
				out["keep_down"] = pinned <= 0.0 and GUNPLAY.keeps_down(n, st, gs)   # (planet_step: a burst at the edge it went behind)
		"flank":   # (wide round to its side, at a run)
			out["speed"] = 4.6
			out["clip"] = "gun_run" if _has(n, "gun_run") else "run"
		"search":   # (alert: walking, rifle up, to where it heard something - then about it, looking round)
			var at3 := flat(goal - me, up).length() < 1.2
			out["clip"] = "gun_idle" if at3 else "gun_walk"
			out["speed"] = 2.2
			if at3:
				goal = Vector3.INF
				var spin := float(st.get("look_t", 0.0)) - delta
				if spin <= 0.0:
					spin = randf_range(1.2, 2.4)
					st["look_dir"] = (n.global_basis.z.rotated(up, randf_range(-2.0, 2.0)))
				st["look_t"] = spin
				out["face"] = flat(Vector3(st.get("look_dir", n.global_basis.z)), up)
			st["goal"] = (load(AWARE) as GDScript).search_goal(n, st, up, now())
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
		"beam":   # (a medic: the healing gun's beam on its ally, closing to BEAM_HOLD m, facing it)
			var pat: Node3D = st.get("beam") if alive(st.get("beam")) else null
			var MD: GDScript = load(MEDIC)
			if pat == null:
				st["mode"] = "idle"
				MD.beam_off(n)
			else:
				var to := flat(pat.global_position - me, up)
				out["face"] = to
				out["clip"] = "gun_aim" if _has(n, "gun_aim") else "gun_idle"
				if to.length() > MD.BEAM_HOLD:
					goal = pat.global_position
					out["clip"] = "gun_walk"
					out["speed"] = 3.2
				else:
					goal = Vector3.INF
				if to.length() < MD.BEAM_REACH:
					MD.beam(n, pat, delta, up)
				else:
					MD.beam_off(n)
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
		elif mode == "press" and st.get("press_move", false):
			out["clip"] = _crouch(n)   # (there: down, on watch, till the next bound)
		elif mode == "heal" or mode == "idle":
			pass
	out["goal"] = goal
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
	if v > CALM_V and _calm(n):   # (nothing noticed: it walks - a run only once it's alert or fighting; the user, 2026-12-17)
		speed *= CALM_V / v
		v = CALM_V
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
	var jt := jitter(n)   # (each its own pace: the feet still planted - the clip's rate follows the pace)
	return [c, v * jt / maxf(move.length(), 0.001), clampf(v * jt / float(GAIT[c]), 0.55, 1.7)]


## Calm: nothing noticed (npc_awareness NEUTRAL) and not running for its ship (the camp's panic).
static func _calm(n: Node) -> bool:
	if n.has_meta("panic"):
		return false
	return str((n.get_meta("tac") as Dictionary).get("aw", "neutral")) == "neutral" if n.has_meta("tac") else true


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
	heal_glow(ally)


## The mended one's green glow, a moment (made the first time; faded by its own timer).
static func heal_glow(ally: Node) -> void:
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
	GUNPLAY.settle(st, tgt, tgt != null and now() - float(st.get("seen_t", -99.0)) < THINK * 2.0, move.length() > 0.01, delta)
	var rgoal: Vector3 = it.get("goal", Vector3.INF)   # (where it's going: the camps' gates route the way there)
	if mode == "idle":
		var bm := str(n.get_meta("band_mode", "camp"))
		var goal := Vector3.INF
		if bm == "camp" and n.has_meta("patrol") and str(n.get_meta("band", "")) == "":   # (the round outside the palisade)
			goal = (load(PD) as GDScript).patrol_goal(n)
		if goal != Vector3.INF:
			pass
		elif bm in ["roam", "return", "hunt"] and n.has_meta("band_goal"):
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
			var life: Dictionary = (load(LIFE) as GDScript).step(n, delta) if not busy else {}
			if not life.is_empty():   # (at home, nothing wrong: a post of the camp's - camp_life.gd)
				rgoal = life["goal"]
				if life["there"]:
					clip = str(life["clip"])
					facing = n.get("_turn").step(facing, life["face"], u, delta) if n.get("_turn") else (life["face"] as Vector3).normalized()
				else:
					var gl := flat(rgoal - n.global_position, u)
					move = gl.normalized() * 0.6
					facing = n.get("_turn").step(facing, move.normalized(), u, delta) if n.get("_turn") else move.normalized()
					clip = "walk"
			else:
				var t: float = n.get("_t") - delta
				if t <= 0.0:
					t = randf_range(3.0, 7.0)
					var tt := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, randf() * TAU)
					n.set("_goal", n.get("camp") + pl.dir_local(tt) * randf_range(3.0, 14.0))
				n.set("_t", t)
				goal = pl.to_global(n.get("_goal"))
				rgoal = goal
				var g0 := flat(goal - n.global_position, u)
				if g0.length() > 1.0:
					move = g0.normalized() * 0.6
					facing = g0.normalized()
					clip = "walk"
				else:
					clip = "guard"
			goal = Vector3.INF
		if goal != Vector3.INF:
			rgoal = goal
			var g := flat(goal - n.global_position, u)
			if g.length() > 2.0:
				move = g.normalized() * (1.0 if g.length() > 14.0 else 0.6)
				facing = g.normalized()
				clip = "walk"
				speed = 3.0 * (1.6 if g.length() > 14.0 and str(n.get_meta("band_mode", "")) in ["return", "hunt"] else 1.0)
			else:
				clip = "guard"
	elif not (it["face"] as Vector3).is_zero_approx():
		if n.has_meta("life"):   # (called away: the post given back)
			(load(LIFE) as GDScript).leave(n)
		facing = n.get("_turn").step(facing, it["face"], u, delta) if n.get("_turn") else (it["face"] as Vector3).normalized()
	if move.length() > 0.01:   # (through a camp's gates, never into its palisade)
		var m0 := move
		move = (load(PD) as GDScript).route(n, move, rgoal)
		if mode == "idle" and move != m0 and not n.has_meta("life"):
			facing = move.normalized() if move.length() > 0.01 else facing
			if move.length() <= 0.01:
				clip = "guard"
	if move.length() < 0.01 and mode in ["retreat", "room", "flank"]:
		clip = _crouch(n)
	# the gait: the clip by the way it moves against the way it faces, its pace matched (the feet planted)
	var aiming: bool = (tgt != null and mode in ["cover", "ring", "ambush", "room"] or mode == "press") and not (it["face"] as Vector3).is_zero_approx()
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
	# a shock grenade over the cover the foe hides behind - let go on the throw clip's own frame
	if st.has("nade"):
		_nade_step(n, st, delta, pl, c, u)
		move = Vector3.ZERO
	elif not busy and not st.has("strike") and str(n.get("role")) == "pirate" and _nade_wanted(n, st, delta, c, u):
		_nade_start(n, st, c)
		move = Vector3.ZERO
	if mode == "melee" and tgt and not busy and float(st["fire_t"]) <= 0.0 and n.global_position.distance_to(tgt.global_position) < 2.3:
		st["fire_t"] = 1.2
		tgt.call("hurt", 12.0, n.global_position)
		n.call("_play", "cross", true)
		st["busy_t"] = 0.5
	# shooting
	var fire_t: float = float(st["fire_t"]) - delta
	if it["fire"] and tgt and not busy and fire_t <= 0.0 and GUNPLAY.ready(st):
		fire_t = _shoot(n, tgt, u)
		if fire_t == HELD:   # (one of its own in the way: a step aside for a clear line)
			move = facing.cross(u).normalized() * (1.0 if n.get_instance_id() % 2 == 0 else -1.0)
			speed = 1.4
			fire_t = 0.0
		else:
			st["busy_t"] = minf(0.25, fire_t * 0.8)
			move = Vector3.ZERO   # (planted for the shot)
	elif it.get("keep_down", false) and tgt == null and not busy and fire_t <= 0.0 and not st.has("nade"):
		fire_t = _shoot(n, null, u, (st["lk"] as Vector3) + u * randf_range(0.5, 1.5)) * 1.25
		st["busy_t"] = minf(0.25, fire_t * 0.8)
	st["fire_t"] = fire_t
	# moving
	if move.length() > 0.01:
		n.global_position += move * speed * delta
	var sk = n.get("scale_k")
	n.global_position += spacing(n, 1.0 * (float(sk) if sk != null else 1.0))   # (a body apart from anyone near: no one walks in another)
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
## Whether `n` throws a grenade now: in a fight (pressing, or in cover) at a foe the group last saw NADE_HIDDEN s or
## more ago, NADE_MIN..NADE_MAX m off, no packmate near where it would land, its own and the group's cooldowns over,
## one left - and then only now and again (a chance a second), so they don't all come at once.
static func _nade_wanted(n: Node3D, st: Dictionary, delta: float, c: Node, u: Vector3) -> bool:
	if str(st.get("mode", "")) not in ["press", "cover"] or int(n.get_meta("nades", NADES)) <= 0:
		return false
	var t := now()
	if t < float(st.get("nade_cd", 0.0)) or randf() > delta * 0.6:
		return false
	var gs := group_state(c, gid_of(n))
	if not gs.has("lk") or t - float(gs.get("lk_t", -99.0)) > MEMORY or t < float(gs.get("nade_t", 0.0)):
		return false
	if t - float(st.get("seen_t", -99.0)) < NADE_HIDDEN or t - float(gs.get("lk_t", -99.0)) < NADE_HIDDEN * 0.5:
		return false   # (seen now: shot at, not bombed)
	var foe = instance_from_id(int(gs.get("foe", 0))) if int(gs.get("foe", 0)) != 0 else null
	if foe == null or not alive(foe) or foe.get("deck") != null or foe.get("downed") == true:
		return false
	var lk: Vector3 = gs["lk"]
	var d := flat(lk - n.global_position, u).length()
	if d < NADE_MIN or d > NADE_MAX:
		return false
	var r: float = load(NADE).FIELD_R + 1.5
	for m in group_of(n):
		if alive(m) and (m as Node3D).global_position.distance_to(lk) < r:
			return false   # (never onto its own people)
	return true


static func _nade_start(n: Node3D, st: Dictionary, c: Node) -> void:
	var gs := group_state(c, gid_of(n))
	var t := now()
	gs["nade_t"] = t + NADE_GROUP_CD
	st["nade_cd"] = t + NADE_CD * randf_range(0.8, 1.3)
	n.set_meta("nades", int(n.get_meta("nades", NADES)) - 1)
	st["nade"] = {"t": NADE_RELEASE, "end": NADE_CLIP_T, "at": gs["lk"], "out": false}
	st["busy_t"] = NADE_CLIP_T
	st["fire_t"] = maxf(float(st["fire_t"]), NADE_CLIP_T + 0.3)
	if _has(n, "gun_throw"):
		n.call("_play", "gun_throw", true)
	var h := _held_nade(n)
	if h:
		h.visible = true


static func _nade_step(n: Node3D, st: Dictionary, delta: float, pl: Node3D, c: Node, u: Vector3) -> void:
	var nd: Dictionary = st["nade"]
	nd["t"] = float(nd["t"]) - delta
	nd["end"] = float(nd["end"]) - delta
	var at: Vector3 = nd["at"]
	var to := flat(at - n.global_position, u)
	if to.length() > 0.5:
		n.set("facing", to.normalized())
	if not nd["out"] and float(nd["t"]) <= 0.0:
		nd["out"] = true
		var h := _held_nade(n)
		var from := h.global_position if h and h.is_inside_tree() else n.global_position + u * 1.75 + to.normalized() * 0.3
		if h:
			h.visible = false
		load(NADE).throw(c, pl, from, at, 0.5 + to.length() * 0.045)
	if float(nd["end"]) <= 0.0:
		st.erase("nade")


## The grenade in the pirate's left hand (a BoneAttachment3D on "hand.L", made when missing; hidden but for a throw).
static func _held_nade(n: Node3D) -> Node3D:
	var sk := n.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null or sk.find_bone("hand.L") < 0:
		return null
	var ba := sk.get_node_or_null("NadeHand") as Node3D
	if ba == null:
		ba = BoneAttachment3D.new()
		ba.name = "NadeHand"
		(ba as BoneAttachment3D).bone_name = "hand.L"
		sk.add_child(ba)
		var mi: MeshInstance3D = load(NADE).model()
		mi.position += Vector3(0, 0.09, 0.02)   # (in the palm)
		ba.add_child(mi)
		ba.visible = false
	return ba


## `spot`: no foe seen - rounds put down at a place, to keep whoever's behind it down. HELD: not fired, a friend in the way.
const HELD := -1.0

static func _shoot(n: Node3D, tgt: Node3D, u: Vector3, spot := Vector3.INF) -> float:
	var c: Node = n.get("cosmos")
	var st := st_of(n)
	var facing: Vector3 = n.get("facing")
	var muzzle := n.global_position + u * 1.35 + facing * 0.7
	var at: Vector3 = spot if tgt == null else tgt.global_position + (tgt.up() if tgt.has_method("up") else u) * 1.1
	if GUNPLAY.friend_in_line(n, group_of(n), muzzle, at):
		return HELD if tgt else 0.6
	if not load("res://scripts/sim/ammo.gd").npc_shoot(n):
		st["burst"] = 0
		return 0.4   # (no round: reloading, or dry - ammo.gd)
	var pd := muzzle.distance_to(at)
	var settled := float(st.get("aim", 1.0)) if tgt else 0.3
	var vel: Vector3 = tgt.get("velocity") if tgt != null and tgt.get("velocity") is Vector3 else Vector3.ZERO
	var line := (at - muzzle).normalized()
	var across := (vel - line * vel.dot(line)).length()
	var aim := GUNPLAY.lead(at, vel, pd, 880.0, settled) - muzzle
	var spread := GUNPLAY.spread(settled, pd, across) * 0.6   # (each axis)
	var dir := aim.normalized() + Vector3(randfn(0, spread), randfn(0, spread), randfn(0, spread))
	var kw: Dictionary = n.call("kit_weapon")
	var slow := clampf(float(kw.get("interval", 0.22)) / 0.22, 0.6, 3.0)
	var dmg := 7.0 * float(kw.get("damage", 14.0)) / 14.0 * (1.0 if slow > 1.6 else GUNPLAY.BURST_DMG)
	if tgt == null:
		CosmosBolt.fire(c, muzzle, dir, "enemy", dmg)
	elif tgt == c.get("walker"):
		CosmosBolt.fire(c, muzzle, dir, "enemy", dmg)
	else:
		CosmosBolt.fire(c, muzzle, dir, "enemy", 0.0)
		if randf() < clampf(0.85 - pd * 0.012, 0.2, 0.8) * lerpf(0.45, 1.0, settled):
			tgt.call("hurt", dmg * 1.4, n.global_position)
	n.call("_play", "fire", true)
	return GUNPLAY.pause(st, slow)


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
