extends RefCounted
## How a fighter shoots and moves under fire (no class_name: loaded by path; npc_tactics calls it, its state in the NPC's "tac"
## Dictionary and its group's in "tac_groups" - no member variables).
##   REACTION   a foe just seen isn't shot at the same instant: REACT s to bring the gun up (half that when already on alert).
##   AIM        its aim settles the longer it holds on a foe (AIM_T s), thrown off by its own running, by being hit, by a foe
##              moving fast across it: the first shots go wide, standing still in the open is what gets you hit. It leads a runner.
##   BURSTS     a rifle fires in bursts (BURST rounds BURST_GAP s apart), then a breath - the damage a second as single shots'.
##   FRIENDS    never through one of its own: it holds, and side-steps for a clear line.
##   PINNED     a shot of yours striking or passing within PIN_R m: in cover it stays down a while longer - never past PIN_MAX s
##              on end; caught in the open it looks for cover at once.
##   KEEP DOWN  while the others close in on a foe gone behind cover, those on watch fire at the edge it went behind.
##   MOVE UP    a fighter that has fired PEEKS times from one cover with its foe still there leaves it for one nearer - one of the
##              group at a time, the others firing to cover it.
##   FLANK      a foe that stays put FLANK_AFTER s: one of a group of three or more runs wide round to its side.
##   CAMP       a camp's barricades, crates, stores and machines are cover (camp_cover).

const REACT := [0.3, 0.7]
const AIM_T := 2.2
const SPREAD_FIRST := 0.055     # rad: a snap shot's
const SPREAD_BEST := 0.007      # rad: a settled one's
const BURST := [3, 5]
const BURST_GAP := 0.17
const BURST_REST := [1.3, 2.3]
const BURST_DMG := 0.62         # (a burst's round: this share of a single shot's)
const FRIEND_R := 0.75
const PIN_R := 3.0
const PIN_T := [0.8, 1.6]
const PIN_MAX := 4.0
const PEEKS := 3
const NEAREST := 8.0            # m: no nearer than this by moving up
const FLANK_AFTER := 5.0
const FLANK_R := 13.0
const FLANK_T := 9.0            # s at most on its way round
const KEEP_DOWN_T := 9.0        # s after it was last seen
const COVER_KINDS := ["barrier", "crate", "loot", "generator", "rack", "rock", "barrels", "tent", "shack"]


static func _t() -> float:
	return Time.get_ticks_msec() / 1000.0


# --- Aim ---------------------------------------------------------------------------------------

## (each frame of a fight) How settled its aim on `tgt` is, 0 .. 1 (st "aim").
static func settle(st: Dictionary, tgt: Node3D, seen: bool, moving: bool, delta: float) -> void:
	var id := tgt.get_instance_id() if tgt else 0
	if id != int(st.get("aim_id", 0)):
		st["aim_id"] = id
		st["aim"] = 0.0
		if id != 0:
			var k := 0.5 if str(st.get("aw", "neutral")) != "neutral" else 1.0
			st["react_t"] = randf_range(REACT[0], REACT[1]) * k
	st["react_t"] = maxf(float(st.get("react_t", 0.0)) - delta, 0.0)
	var a := float(st.get("aim", 0.0))
	if not seen:
		a -= delta * 0.5
	elif moving:
		a = move_toward(a, 0.35, delta)
	else:
		a += delta / AIM_T
	st["aim"] = clampf(a, 0.0, 1.0)


static func hurt(st: Dictionary) -> void:
	st["aim"] = float(st.get("aim", 0.0)) * 0.35
	st["burst"] = 0


static func ready(st: Dictionary) -> bool:
	return float(st.get("react_t", 0.0)) <= 0.0


## The spread (rad) of a shot over `d` m at a foe moving `across` m/s over its line.
static func spread(aim: float, d: float, across: float) -> float:
	return lerpf(SPREAD_FIRST, SPREAD_BEST, sqrt(clampf(aim, 0.0, 1.0))) + d * 0.0003 + minf(across, 8.0) * 0.0035


## Where to aim: at `at`, ahead of it by its own way in the bullet's flight - as well as its aim has settled.
static func lead(at: Vector3, vel: Vector3, d: float, muzzle_v: float, aim: float) -> Vector3:
	return at + vel * (d / maxf(muzzle_v, 1.0)) * clampf(aim, 0.0, 1.0)


## The pause after a shot: within a burst, or the breath between two. `slow`: a gun of single shots (x its interval).
static func pause(st: Dictionary, slow: float) -> float:
	if slow > 1.6:   # (a marksman's gun: single shots)
		st["burst"] = 0
		return 1.15 * randf_range(0.8, 1.3) * minf(slow, 3.0)
	var left := int(st.get("burst", 0))
	if left <= 0:
		left = randi_range(BURST[0], BURST[1])
	left -= 1
	st["burst"] = left
	return BURST_GAP * randf_range(0.85, 1.2) if left > 0 else randf_range(BURST_REST[0], BURST_REST[1]) * clampf(slow, 0.6, 1.6)


## One of `group` in the way of a shot from `a` to `b`.
static func friend_in_line(n: Node, group: Array, a: Vector3, b: Vector3) -> bool:
	var ab := b - a
	var L2 := ab.length_squared()
	if L2 < 0.01:
		return false
	for m in group:
		if m == n or not is_instance_valid(m) or m.get("dead"):
			continue
		var p: Vector3 = (m as Node3D).global_position
		p += (m.up() if m.has_method("up") else Vector3.UP) * 1.1
		var t := (p - a).dot(ab) / L2
		if t > 0.0 and t < 1.0 and (a + ab * t).distance_to(p) < FRIEND_R:
			return true
	return false


# --- Under fire ---------------------------------------------------------------------------------

## A shot of yours struck within PIN_R m of it since it last looked.
static func shot_near(n: Node3D, c: Node, st: Dictionary) -> bool:
	var hit = c.get_meta("bolt_struck") if c != null and c.has_meta("bolt_struck") else null   # ([planet id, planet-local point, msec]: CosmosBolt)
	var pl = n.get("planet")
	if not hit is Array or not pl is Node3D or int(hit[0]) != pl.get_instance_id() or int(hit[2]) <= int(st.get("pin_seen", 0)):
		return false
	st["pin_seen"] = int(hit[2])
	return Time.get_ticks_msec() - int(hit[2]) < 900 and (pl as Node3D).to_global(hit[1]).distance_to(n.global_position) < PIN_R


## (each frame) Keeps it down when shot at, never for good: how long more it stays (s), 0 when it isn't pinned.
static func pin(st: Dictionary, near: bool, delta: float) -> float:
	var left := maxf(float(st.get("pin", 0.0)) - delta, 0.0)
	var had := float(st.get("pin_had", 0.0))
	if near and had < PIN_MAX:
		left = maxf(left, randf_range(PIN_T[0], PIN_T[1]))
		st["aim"] = float(st.get("aim", 0.0)) * 0.6
	st["pin_had"] = had + delta if left > 0.0 else maxf(had - delta * 0.7, 0.0)
	if float(st["pin_had"]) >= PIN_MAX:
		left = 0.0   # (enough: up and at it)
	st["pin"] = left
	return left


# --- Moving on the foe --------------------------------------------------------------------------

## Whether it leaves its cover for one nearer now: fired from it enough, sound, nobody else of the group on the move.
static func moves_up(st: Dictionary, gs: Dictionary, hp_share: float, d: float, count: int) -> bool:
	if int(st.get("peeks", 0)) < PEEKS or hp_share < 0.5 or d < NEAREST + 3.0 or count < 2 or _t() < float(gs.get("move_until", 0.0)):
		return false
	gs["move_until"] = _t() + 5.0
	st["peeks"] = 0
	return true


## The group's one flanker's way (world), or INF: chosen once the foe's stayed within 4 m for FLANK_AFTER s; let go when it's
## there, hurt, too long about it, or the foe's moved off.
static func flank(n: Node3D, st: Dictionary, gs: Dictionary, group: Array, foe: Vector3, up: Vector3, hp_share: float) -> Vector3:
	var t := _t()
	if not gs.has("foe_at") or (gs["foe_at"] as Vector3).distance_to(foe) > 4.0:
		gs["foe_at"] = foe
		gs["foe_since"] = t
	var id := n.get_instance_id()
	if int(gs.get("flanker", 0)) == id:
		var goal: Vector3 = st.get("flank_goal", Vector3.INF)
		if goal == Vector3.INF or t > float(gs.get("flank_until", 0.0)) or hp_share < 0.45 or n.global_position.distance_to(goal) < 2.0:
			gs["flanker"] = 0
			gs["flank_next"] = t + 14.0
			st.erase("flank_goal")
			return Vector3.INF
		return goal
	if group.size() < 3 or t - float(gs.get("foe_since", t)) < FLANK_AFTER or t < float(gs.get("flank_next", 0.0)) or hp_share < 0.7 \
			or n.get_meta("band_lead", false) or n.get_meta("medic", false):
		return Vector3.INF
	var cur = instance_from_id(int(gs.get("flanker", 0))) if int(gs.get("flanker", 0)) != 0 else null
	if cur != null and is_instance_valid(cur) and not cur.get("dead") and t < float(gs.get("flank_until", 0.0)):
		return Vector3.INF
	var me := n.global_position - foe
	me -= up * me.dot(up)
	if me.length() < 4.0:
		return Vector3.INF
	var cen := Vector3.ZERO   # (round the side it's already nearer to, away from the rest)
	for m in group:
		cen += (m as Node3D).global_position
	cen = cen / group.size() - foe
	cen -= up * cen.dot(up)
	var side := 1.0 if cen.cross(me).dot(up) >= 0.0 else -1.0
	var goal := foe + cen.normalized().rotated(up, side * deg_to_rad(95.0)) * FLANK_R if cen.length() > 0.5 else foe + me.normalized().rotated(up, deg_to_rad(95.0)) * FLANK_R
	gs["flanker"] = id
	gs["flank_until"] = t + FLANK_T
	st["flank_goal"] = goal
	return goal


## May one on watch fire at the edge a foe went behind (st "lk") - a burst now and again, for KEEP_DOWN_T s after it was seen.
static func keeps_down(n: Node3D, st: Dictionary, gs: Dictionary) -> bool:
	var since := _t() - float(gs.get("lk_t", -99.0))
	return since > 0.4 and since < KEEP_DOWN_T and not st.get("press_move", false) and str(n.get("weapon")) == "rifle" \
		and int(n.get_meta("ammo", 0)) > int(n.get_meta("mag_size", 30))   # (not its last magazine)


# --- Cover in a camp -----------------------------------------------------------------------------

## The standing camps' solid props round `me` as [world point, radius], for NpcTactics.rock_cover.
static func camp_props(nodes: Array, pl: Node, me: Vector3, reach: float) -> Array:
	var out: Array = []
	for cn in nodes:
		if not is_instance_valid(cn) or cn.get_parent() != pl:
			continue
		var lay: Dictionary = cn.get_meta("layout", {})
		if (cn as Node3D).global_position.distance_to(me) > float(lay.get("radius", 40.0)) + reach:
			continue
		var lm := (cn as Node3D).to_local(me)
		for o: Dictionary in lay.get("props", []):
			if not str(o["kind"]) in COVER_KINDS:
				continue
			var p: Vector3 = o["pos"]
			if Vector2(p.x - lm.x, p.z - lm.z).length() < reach:
				out.append([(cn as Node3D).to_global(p), clampf(float(o.get("r", 1.5)) * 0.75, 0.7, 12.0)])
	return out
