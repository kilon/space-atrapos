extends Node
## A price on your head (no class_name: loaded by path - `load("res://scripts/world/life/bounty.gd")`; one node a game,
## "Bounty" under the Cosmos, made when first wanted - `of(c)`). Its state lives in the node's meta "st" (no member
## variables: it hot-reloads into the running game).
##
##   WITNESS   you kill one of a side's people (a pirate; an empire's townsperson or guard - Cosmos.npc_died, your hit:
##             meta "player_hit"): the nearest of the same side who has fully detected YOU (sees you now, or is in
##             npc_awareness's ATTACK - alert alone, a body found or a shot heard, is never enough) runs off to raise the
##             alarm (meta "alerting": CosmosNpc._process hands it to run_step - away from you, at a run). Got clear
##             (ALERT_SAFE m off and out of your sight ALERT_HIDDEN s, or ALERT_MAX s alive): the bounty is posted.
##             Shot down before that: nothing posted.
##   BOUNTY    st["wanted"][side] = {pl: the world's instance id, lk: where you were last seen (planet-local), t: when}.
##             Any of the side's hunters - or a wanted town's guard - that sees you puts lk where you stand.
##   HUNTERS   the pirates on that world (up to HUNTERS, within PULL_R of lk) leave their camps in pairs (band
##             "bounty:<side>:<k>", hunt mode - npc_tactics.planet_step); an empire sends a posse of POSSE bounty
##             hunters (role "posse") from its nearest town on the world, topped up every POSSE_EVERY s while you live.
##   SEARCH    a pair goes to lk while it's fresh (FRESH s); past that, to points round it, the ring widening with the
##             time since you were seen (SEARCH_MIN + SEARCH_GROW a second, at most SEARCH_MAX m). In sight: a fight.
##   LIFTED    you die (the walker "downed"): every bounty is off - the pirates go back to what they were doing (their
##             band metas as before), the posses walk home and are gone once out of your way.

const TACT := preload("res://scripts/world/life/npc_tactics.gd")
const WITNESS_R := 55.0      # m from the body a witness may be
const ALERT_SAFE := 70.0     # m from you a runner must be...
const ALERT_HIDDEN := 3.0    # ...and out of your sight this long
const ALERT_MAX := 25.0      # s: alive this long, it got the word out anyway
const RUN_SPEED := 5.2       # m/s
const HUNTERS := 8
const PULL_R := 900.0
const POSSE := 4
const POSSE_EVERY := 60.0
const FRESH := 4.0
const SEARCH_MIN := 12.0
const SEARCH_GROW := 3.0
const SEARCH_MAX := 160.0
const GOAL_OLD := 25.0       # s on one search point at most
const TICK := 0.25


static func of(c: Node) -> Node:
	if c == null:
		return null
	var b := c.get_node_or_null("Bounty")
	if b == null:
		b = Node.new()
		b.name = "Bounty"
		b.set_script(load("res://scripts/world/life/bounty.gd"))
		c.add_child(b)
	return b


## The side `n` is on: "pirates", an empire's id (a townsperson's, a posse's), "" for none (the dead, beasts, crews...).
static func side_of(n: Node) -> String:
	if n == null or not is_instance_valid(n):
		return ""
	var r := str(n.get("role"))
	if r == "pirate":
		return "pirates"
	if r == "posse":
		return str(n.get_meta("posse", ""))
	var t = n.get("town")
	if r == "guard" and t != null and is_instance_valid(t):
		return str((t as Node).get("site").get("empire", ""))
	return ""


## Whether `side` has a price on your head (for a town's guards: shoot on sight).
static func wanted(c: Node, side: String) -> bool:
	var b := c.get_node_or_null("Bounty") if c else null
	return b != null and side != "" and (b.call("_st")["wanted"] as Dictionary).has(side)


func _st() -> Dictionary:
	if not has_meta("st"):
		set_meta("st", {"wanted": {}, "runners": [], "hunters": [], "pairs": {}, "posse_t": {}, "t": 0.0, "was_down": false})
	return get_meta("st")


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# --- A kill seen ------------------------------------------------------------------------------

## `dead` went down (Cosmos.npc_died): yours? - a witness of its side runs for help (or, wanted already, the word is
## that you're here).
func on_kill(dead: Node) -> void:
	var c := get_parent()
	if not dead.has_meta("player_hit") or c == null:
		return
	var side := side_of(dead)
	var w: Node3D = c.get("walker")
	var pl: Node3D = dead.get("planet")
	if side == "" or w == null or pl == null:
		return
	var st := _st()
	var best: Node3D = null
	var bd := WITNESS_R
	for x in (c.get("npcs") as Array):
		if x == dead or not TACT.alive(x) or x.get("planet") != pl or side_of(x) != side or x.has_meta("alerting"):
			continue
		if x.get("ride") != null or int(x.get("_off")) == 5 or x.get("dungeon") != null or x.get("in_cave"):
			continue
		var d: float = (x as Node3D).global_position.distance_to((dead as Node3D).global_position)
		var knows_you: bool = x.has_meta("tac") and str((x.get_meta("tac") as Dictionary).get("aw", "")) == "attack"   # (fully detected you: npc_awareness's ATTACK)
		if d < bd and (knows_you or TACT.sees(x, w, WITNESS_R)):   # (only one who has seen YOU - a body found, a shot heard, alert alone: no bounty)
			bd = d
			best = x
	if (st["wanted"] as Dictionary).has(side):
		_seen(side, pl, w)   # (they know you're about already: here you are)
		return
	if best == null:
		return
	best.set_meta("alerting", {"side": side, "t0": _now(), "hid": 0.0, "lk": pl.to_local(w.global_position), "pl": pl.get_instance_id()})
	(st["runners"] as Array).append(best)
	var hud = c.get("hud")
	if hud:
		hud.flash("A witness runs to raise the alarm", 3.0)
	GameLog.post("%s saw that, and runs for help" % str(best.get("label")), "warn")


## A runner's frame (CosmosNpc._process, while it has meta "alerting"): away from you at a run, on the ground.
## True: it moved (its frame is done).
static func run_step(n: Node3D, delta: float) -> bool:
	var pl: CosmosPlanet = n.get("planet")
	var c: Node = n.get("cosmos")
	if pl == null or c == null or n.get("dead"):
		return false
	var w: Node3D = c.get("walker")
	var u: Vector3 = n.up()
	var away := TACT.flat(n.global_position - (w.global_position if w else n.global_position - n.global_basis.z), u)
	if away.length() < 0.1:
		away = TACT.flat(-n.global_basis.z, u)
	away = away.normalized()
	var facing: Vector3 = n.get("facing")
	facing = facing.slerp(away, minf(1.0, delta * 6.0)) if facing.dot(away) > -0.95 else away
	n.global_position += away * RUN_SPEED * delta
	var d := (n.global_position - pl.global_position).normalized()
	n.global_position = pl.global_position + d * (pl.radius + maxf(pl.shape.height(pl.dir_local(d)), 0.0))
	if c.get("builds") and c.builds.planet == pl:
		n.global_position += c.builds.push_body(n.global_position, 0.45, true)
	var tn = n.get("town")
	if tn == null and c.has_method("town_at") and Engine.get_process_frames() % 4 == int(n.get_instance_id() % 4):
		tn = c.town_at(pl, n.global_position)
	if tn != null and is_instance_valid(tn):
		var tl: Vector3 = tn.to_local(n.global_position)
		var pu: Vector3 = tn.push(Vector3(tl.x, 0.5, tl.z), 0.4)
		if pu.length() > 0.0001:
			n.global_position += tn.global_basis * Vector3(pu.x, 0.0, pu.z)
	facing = (facing - d * facing.dot(d)).normalized()
	if facing.length() < 0.5:
		facing = d.cross(Vector3.RIGHT).normalized()
	n.set("facing", facing)
	n.global_basis = Basis.looking_at(facing, d)
	var an: AnimationPlayer = n.get("_anim")
	n.call("_play", "run" if an and an.has_animation("run") else "walk")
	return true


# --- The tick ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var st := _st()
	st["t"] = float(st["t"]) - delta
	if float(st["t"]) > 0.0:
		return
	st["t"] = TICK
	var c := get_parent()
	var w: Node3D = c.get("walker") if c else null
	if w == null or not is_instance_valid(w):
		return
	var down := bool(w.get("downed"))
	if down and not bool(st["was_down"]):
		lift("dead")
	st["was_down"] = down
	_runners(c, w)
	if (st["wanted"] as Dictionary).is_empty():
		_posse_home(c, w)
		return
	_sightings(c, w)
	for side in (st["wanted"] as Dictionary).keys():
		_hunt(c, w, side)
	_posse_home(c, w)


func _runners(c: Node, w: Node3D) -> void:
	var st := _st()
	var keep: Array = []
	for n in (st["runners"] as Array):
		if not TACT.alive(n) or not n.has_meta("alerting"):
			if is_instance_valid(n) and n.get("dead") and n.has_meta("alerting"):
				GameLog.post("The witness is silenced", "info")
				n.remove_meta("alerting")
			continue
		var a: Dictionary = n.get_meta("alerting")
		var far := (n as Node3D).global_position.distance_to(w.global_position) > ALERT_SAFE
		var seen := TACT.sees(n, w, 200.0) if not far else TACT.sees(w, n, ALERT_SAFE * 2.0)
		if seen:
			a["lk"] = (n.get("planet") as Node3D).to_local(w.global_position)
		a["hid"] = (float(a["hid"]) + TICK) if far and not seen else 0.0
		if float(a["hid"]) >= ALERT_HIDDEN or _now() - float(a["t0"]) > ALERT_MAX:
			n.remove_meta("alerting")
			post(str(a["side"]), n.get("planet"), a["lk"])
			continue
		keep.append(n)
	st["runners"] = keep


## The bounty is up: `side` hunts you from `lk` (planet-local, on `pl`).
func post(side: String, pl: Node3D, lk: Vector3) -> void:
	var st := _st()
	var c := get_parent()
	var first := not (st["wanted"] as Dictionary).has(side)
	st["wanted"][side] = {"pl": pl.get_instance_id(), "lk": lk, "t": _now()}
	if not first:
		return
	var who := "the Sea Peoples" if side == "pirates" else "the " + str(Galaxy.EMPIRES.get(side, {}).get("name", side))
	var hud = c.get("hud") if c else null
	if hud:
		hud.flash("A bounty on you from %s - they are hunting you" % who, 4.0)
	GameLog.post("A price is on your head from %s - they are hunting you" % who, "danger")


func _seen(side: String, pl: Node3D, w: Node3D) -> void:
	var e: Dictionary = _st()["wanted"].get(side, {})
	if e.is_empty():
		return
	e["pl"] = pl.get_instance_id()
	e["lk"] = pl.to_local(w.global_position)
	e["t"] = _now()


## Who of the wanted sides sees you now: their hunters, and a wanted town's guards (who also open fire - _citizen).
func _sightings(c: Node, w: Node3D) -> void:
	if w.get("deck") != null:
		return
	var wanted: Dictionary = _st()["wanted"]
	for x in (c.get("npcs") as Array):
		if not TACT.alive(x) or x.has_meta("alerting"):
			continue
		var side := side_of(x)
		if side == "" or not wanted.has(side):
			continue
		var xn := x as Node3D
		if xn.global_position.distance_squared_to(w.global_position) > TACT.SIGHT * TACT.SIGHT:
			continue
		if TACT.sees(x, w, TACT.SIGHT):
			_seen(side, x.get("planet"), w)


func _hunt(c: Node, w: Node3D, side: String) -> void:
	var st := _st()
	var e: Dictionary = st["wanted"][side]
	var pl: Node3D = instance_from_id(int(e["pl"])) as Node3D
	if pl == null or not is_instance_valid(pl):
		return
	var lk: Vector3 = e["lk"]
	var hunters: Array = (st["hunters"] as Array).filter(func(h): return TACT.alive(h) and side_of(h) == side and h.get("planet") == pl)
	# the pirates of the world: pulled off their camps, in pairs
	if side == "pirates" and hunters.size() < HUNTERS:
		var lkw := pl.to_global(lk)
		for x in (c.get("npcs") as Array):
			if hunters.size() >= HUNTERS:
				break
			if not TACT.alive(x) or str(x.get("role")) != "pirate" or x.get("planet") != pl or x in hunters or x.has_meta("alerting") or x.get_meta("garrison", false):
				continue
			if x.get("ride") != null or int(x.get("_off")) != 0 or x.get("dungeon") != null or x.get("in_cave") or x.has_meta("crew_of"):
				continue   # (not a ship's crew at its posts)
			if (x as Node3D).global_position.distance_to(lkw) > PULL_R:
				continue
			var prev := {}
			for k in ["band", "band_mode", "band_goal", "band_target", "band_lead"]:
				if x.has_meta(k):
					prev[k] = x.get_meta(k)
			x.set_meta("bounty_prev", prev)
			hunters.append(x)
	# an empire's posse: from its nearest town on the world (else from out of sight), topped up while you live
	if side != "pirates":
		var alive_posse := hunters.filter(func(h): return str(h.get("role")) == "posse")
		var pt: Dictionary = st["posse_t"]
		if alive_posse.size() < POSSE and _now() >= float(pt.get(side, 0.0)):
			pt[side] = _now() + POSSE_EVERY
			for i in POSSE - alive_posse.size():
				var p := _posse(c, pl, side, lk, i)
				if p:
					hunters.append(p)
	st["hunters"] = (st["hunters"] as Array).filter(func(h): return TACT.alive(h) and side_of(h) != side) + hunters
	# the search: pair k to lk while fresh, else to points round it, widening
	var pairs: Dictionary = st["pairs"]
	var since := _now() - float(e["t"])
	for i in hunters.size():
		var h: Node3D = hunters[i]
		var k := i / 2
		var key := "%s:%d" % [side, k]
		h.set_meta("band", "bounty:" + key)
		h.set_meta("band_mode", "hunt")
		h.set_meta("band_target", null)
		if h.has_meta("posse_leave"):
			h.remove_meta("posse_leave")   # (sent home, then wanted again: back on the hunt)
		h.set_meta("band_lead", i % 2 == 0)
		var pr: Dictionary = pairs.get_or_add(key, {"goal": lk, "t": -999.0})
		if i % 2 == 0:
			var near := pl.to_local(h.global_position).distance_to(pr["goal"]) < 6.0
			if since < FRESH:
				pr["goal"] = lk
				pr["t"] = _now()
			elif near or _now() - float(pr["t"]) > GOAL_OLD:
				var r := clampf(SEARCH_MIN + since * SEARCH_GROW, SEARCH_MIN, SEARCH_MAX)
				var up := lk.normalized()
				var t := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized().rotated(up, randf() * TAU)
				var g := (lk + t * r * randf_range(0.4, 1.0)).normalized() * lk.length()
				pr["goal"] = g
				pr["t"] = _now()
		h.set_meta("band_goal", pr["goal"])


func _posse(c: Node, pl: Node3D, side: String, lk: Vector3, i: int) -> Node3D:
	var lkw := pl.to_global(lk)
	var from := Vector3.INF
	var bd := INF
	for t in (c.get("_towns") as Dictionary).get(pl, []):
		if t != null and is_instance_valid(t) and str(t.site.get("empire", "")) == side:
			var d: float = (t as Node3D).global_position.distance_to(lkw)
			if d < bd:
				bd = d
				from = (t as Node3D).global_position
	var u := (lkw - pl.global_position).normalized()
	var dir: Vector3
	if from == Vector3.INF:
		dir = u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, randf() * TAU)
		bd = 140.0
	else:
		dir = TACT.flat(from - lkw, u).normalized()
		bd = minf(bd, 150.0)
	var side_v := dir.cross(u).normalized()
	var at := lkw + dir * bd + side_v * (float(i) - 1.5) * 2.5
	var dl: Vector3 = pl.to_local(at).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([side, i, Time.get_ticks_msec()])
	var npc := CosmosNpc.new()
	npc.cosmos = c
	npc.model_id = CosmosNpc.people_id(side, rng)
	npc.setup(pl, dl * (pl.radius + maxf(pl.shape.height(dl), 0.0)), rng.randi())
	npc.role = "posse"
	npc.name = "Posse"
	npc.set_meta("posse", side)
	npc.label = "%s bounty hunter" % str(Galaxy.EMPIRES.get(side, {}).get("short", "Empire"))
	if i % 3 == 2:   # (a posse has its medic: npc_medic)
		npc.set_meta("medic", true)
		npc.label += " (medic)"
	c.world.add_child(npc)
	npc.global_position = pl.to_global(npc.camp)
	(c.get("npcs") as Array).append(npc)
	return npc


## Every bounty off (`why` "dead": you died): the pirates back to what they were doing, the posses home.
func lift(why := "") -> void:
	var st := _st()
	if (st["wanted"] as Dictionary).is_empty() and (st["runners"] as Array).is_empty():
		return
	for n in (st["runners"] as Array):
		if is_instance_valid(n) and n.has_meta("alerting"):
			n.remove_meta("alerting")
	for h in (st["hunters"] as Array):
		if not TACT.alive(h):
			continue
		if str(h.get("role")) == "posse":
			h.set_meta("band_mode", "return")
			h.set_meta("band_goal", h.get("camp"))
			h.set_meta("posse_leave", _now())
			continue
		var prev: Dictionary = h.get_meta("bounty_prev", {})
		for k in ["band", "band_mode", "band_goal", "band_target", "band_lead"]:
			if prev.has(k):
				h.set_meta(k, prev[k])
			elif h.has_meta(k):
				h.remove_meta(k)
		h.remove_meta("bounty_prev")
	var had := not (st["wanted"] as Dictionary).is_empty()
	st["wanted"] = {}
	st["runners"] = []
	st["hunters"] = (st["hunters"] as Array).filter(func(h): return TACT.alive(h) and str(h.get("role")) == "posse")
	st["pairs"] = {}
	st["posse_t"] = {}
	if had:
		GameLog.post("The bounty on you is lifted" + (" - they saw you fall" if why == "dead" else ""), "info")


## Posses sent home: gone once well out of your way (or a while after).
func _posse_home(c: Node, w: Node3D) -> void:
	var st := _st()
	var keep: Array = []
	for h in (st["hunters"] as Array):
		if not TACT.alive(h):
			continue
		if h.has_meta("posse_leave") and ((h as Node3D).global_position.distance_to(w.global_position) > 110.0 or _now() - float(h.get_meta("posse_leave")) > 90.0):
			(c.get("npcs") as Array).erase(h)
			h.queue_free()
			continue
		keep.append(h)
	st["hunters"] = keep
