extends Node3D
## A ship's crew (no class name - loaded by path): a child of its insides ("Crew" - CosmosNpcInterior's, a trader's, a
## freighter's, a pad's shuttle's; CosmosShipInterior's, yours), made when you come near it or aboard, let go once
## you're far. Its people in their empire's dress (CosmosNpc's models - people_id, dress), a few by its size (two on
## a deck and a half, six on a freighter's four decks; three on yours), each with a station of his own and the others
## the insides list (TraderInteriorLook._post; ShipInteriorLook.CREW_POSTS): the helm, the sensors and the comms at
## the bridge's consoles (your bridge: its crew's seats), the reactor in the engine room, the workshop's benches and
## the ship's panels, the hold's stores; the barman behind the lounge's bar. At one a while, then to another - along the
## decks, up and down the stairs or by the lift (called to his deck, ridden to the other) - never two at one. Mending (the
## engine room's pipes, a workshop's bench or panel): sparks at his hands. Their watches by the game's clock (Galaxy.time):
## three a round (SHIFT each), two on duty and one off, each a watch apart from the next - so the ship's never left
## unmanned (its helm the pilot's, in his seat; yours, you): off duty a while at ease in the lounge (its tables, the bar's
## stools), then to his own cabin (through its doorway: a post's way in) to sleep in his bunk, up again for his next
## watch. A word with one: E near him (prompt / use).
##   const CREW := preload("res://scripts/world/life/ship_crew.gd")
##   CREW.tick(inn, emp, delta)       # each frame, from its insides' _process: made, let go
##   CREW.prompt(cosmos) / use(cosmos, id)   # (cw_life's E: a word with one, the lift to another deck)

const SELF := "res://scripts/world/life/ship_crew.gd"
const NEAR := 70.0            # m from its insides' middle (past its own length): its crew made
const FAR := 110.0            # and let go past this
const SPEED := 1.35           # m/s walking
const STAY := [25.0, 70.0]    # s at a station
const COUNT := [0, 2, 3, 4, 6]   # its people by its decks (one .. four)
const YOURS := ["helm", "engine", "sensors"]
const HOME := ["helm", "engine", "sensors", "repair", "comms", "hold", "repair", "rest"]   # (their own stations, in turn)
const MAKE_EVERY := 0.2       # s between one made and the next (no hitch)
const LIFT_GIVE_UP := 25.0    # s waiting for the lift: the stairs instead
const TITLES := {"helm": "helmsman", "engine": "engineer", "sensors": "sensor officer", "comms": "signaller",
	"repair": "mechanic", "hold": "quartermaster", "rest": "deckhand", "bar": "barman"}
const SHIFT := 60.0           # s of the game's clock a watch: each one's round three of them - two on duty, one off
const AT_EASE := 0.3          # of his watch off: in the lounge first, then to bed
const LINES := {
	"helm": ["Course plotted, the engines warm. We lift when we're told.", "Steady hands at the helm - she flies true."],
	"engine": ["The reactor's running sweet. Mind the hazard line.", "Core temperature nominal. I like it that way."],
	"sensors": ["Nothing on the scopes but traffic. Quiet skies.", "I keep watch for pirates. So far, only traders."],
	"comms": ["The port's chatter, mostly. Prices, berths, weather.", "Signals clear. Anyone calls, I'll hear it."],
	"repair": ["A coupling worked loose - nothing a wrench won't mend.", "Always something to fix aboard. Keeps me busy."],
	"hold": ["The cargo's lashed and counted.", "Mind the crates - they're heavier than they look."],
	"rest": ["My watch is over. A bite, then the bunk.", "Off duty. The galley's stew isn't bad today."],
	"bar": ["What'll it be? The wine's from the last port; the ale's from the engineer's still. I'd take the wine.",
		"Sit, rest your feet. Nothing's so bad a cup won't mend it.", "A quiet watch. Good for my trade, anyway."],
	"asleep": ["(He's fast asleep - his watch is over.)", "(Snoring softly. Best let him sleep.)"],
}

var inn: Node3D
var emp := ""
var members: Array = []       # {npc, home (kind), post (index), legs, leg, sub, t, wait, bed (his bunk's post), watch, mode}
var _posts: Array = []        # [kind, at, face, clip] (the insides' space)
var _busy := {}               # post index: member index
var _todo := 0
var _make_t := 0.0
var _rng := RandomNumberGenerator.new()


# --- Made and let go ------------------------------------------------------------------------

## (Each frame) The crew of `inn` (its empire `emp`): made once you're near or aboard and its insides are in, let go
## once you're far.
static func tick(n: Node3D, e: String, delta: float) -> void:
	var crew := n.get_node_or_null("Crew")
	var d := _far_from(n)
	if crew == null:
		if d < NEAR and _in(n) and not _posts_of(n).is_empty():
			crew = (load(SELF) as GDScript).new()
			crew.name = "Crew"
			n.add_child(crew)
			crew.call("setup", n, e)
		return
	if d > FAR:
		n.remove_child(crew)
		crew.queue_free()
		return
	crew.call("step", delta)


## How far you are from it (m past its own reach - 0 aboard).
static func _far_from(n: Node3D) -> float:
	var c := _cosmos(n)
	if c == null:
		return INF
	var w = c.get("walker")   # (untyped: freed in a jump)
	if w != null and is_instance_valid(w) and w.get("deck") == n:
		return 0.0
	var f: Node3D = c.call("focus") if c.has_method("focus") else null
	if f == null or not is_instance_valid(f):
		return INF
	var l := n.to_local(f.global_position)
	return maxf(l.length() - 30.0, 0.0)


static func _cosmos(n: Node3D) -> Node:
	var s: Node = n.get("ship") if n.get("ship") != null else n.get_parent()
	return s.get("cosmos") if s != null else null


## Its insides made (their worker done)?
static func _in(n: Node3D) -> bool:
	return bool(n.get("built")) and (n.get("ok") == null or bool(n.get("ok")))


## Its stations: [kind, at, face, clip] (the insides' space).
static func _posts_of(n: Node3D) -> Array:
	if n is CosmosNpcInterior:
		return n.get_meta("posts", [])
	return ShipInteriorLook.CREW_POSTS


func setup(n: Node3D, e: String) -> void:
	inn = n
	emp = e
	_rng.seed = hash(str(n.get_instance_id()) + e)
	_posts = _posts_of(n)
	var decks: int = n.call("deck_count") if n.has_method("deck_count") else 2
	var homes: Array = YOURS.duplicate() if not n is CosmosNpcInterior else []
	if homes.is_empty():
		var want: int = COUNT[clampi(decks, 0, COUNT.size() - 1)]
		var taken := {}
		for k: String in HOME:
			if homes.size() >= want:
				break
			for i in _posts.size():
				if str(_posts[i][0]) == k and not taken.has(i):
					taken[i] = true
					homes.append(k)
					break
	if _posts.any(func(q): return str(q[0]) == "bar"):
		homes.append("bar")   # (the lounge's barman, behind its bar)
	var beds: Array = []
	for i in _posts.size():
		if str(_posts[i][0]) == "bed":
			beds.append(i)
	for k in homes.size():
		var h: String = homes[k]
		members.append({"npc": null, "home": h, "post": -1, "legs": [], "leg": 0, "sub": "", "t": 0.0, "wait": 0.0,
			"bed": beds[k] if k < beds.size() else -1, "watch": k % 3, "mode": ""})
	_todo = members.size()


## Its people made a time each (no hitch), each at a station: his own if it's free.
func _make_one() -> void:
	var i := members.size() - _todo
	_todo -= 1
	var m: Dictionary = members[i]
	m["mode"] = _mode(m)
	var p := _post_for(m)
	if p < 0:
		return
	var x := CosmosNpc.new()
	x.model_id = CosmosNpc.people_id(emp if emp != "" else "minoa", _rng)
	x.role = "crew"
	x.label = TITLES.get(str(m["home"]), "deckhand").capitalize()
	x.name = "Crewman%d" % i
	x.set_meta("crew_of", emp if emp != "" else "minoa")
	x.set_meta("crew_home", str(m["home"]))
	if emp == "pirates":   # (a pirate ship's: armed, and your shots find them - group "bolt_foe")
		x.weapon = "rifle"
		x.add_to_group("bolt_foe")
	add_child(x)
	if x.get("_anim"):
		Stage3D.loop_clips(x._anim, x.model_id, ["console", "stool", "sleep"])
	x.set_meta("crew_mode", str(m["mode"]))
	m["npc"] = x
	_take(i, p)
	_at_post(m)
	m["t"] = _rng.randf_range(STAY[0] * 0.3, STAY[1])


# --- Their watches -------------------------------------------------------------------------------------------------

## What `m` should be doing now by the game's clock: "duty", "rest" (off, at ease in the lounge) or "sleep" (off, in his
## bunk) - his watch a third of a round apart from the next one's; on duty all the time without a bunk of his own.
func _mode(m: Dictionary) -> String:
	if int(m["bed"]) < 0:
		return "duty"
	var w := Galaxy.time / SHIFT + float(m["watch"])
	if posmod(int(floor(w)), 3) != 2:
		return "duty"
	return "rest" if fposmod(w, 1.0) < AT_EASE else "sleep"


## The post `m` goes to for what he's doing (_mode): his own station (or, taken, another of its kind) on duty; a free
## chair or stool in the lounge at ease (none: his bunk); his bunk asleep. -1 none.
func _post_for(m: Dictionary) -> int:
	match str(m["mode"]):
		"sleep":
			return int(m["bed"])
		"rest":
			var p := _free_post("rest", false)
			return p if p >= 0 else int(m["bed"])
	var h := _free_post(str(m["home"]), true)
	return h if h >= 0 else _free_post("hold", false)


## His watch turned (_mode another): on his way to where it puts him.
func _turn(i: int) -> void:
	var m: Dictionary = members[i]
	m["mode"] = _mode(m)
	var x: CosmosNpc = m["npc"]
	x.set_meta("crew_mode", str(m["mode"]))
	m["t"] = _rng.randf_range(STAY[0], STAY[1])
	var p := _post_for(m)
	if p < 0 or p == int(m["post"]):
		return
	_spark_off(x)
	m["legs"] = _legs_to(m, p)
	m["leg"] = 0
	m["sub"] = ""
	_take(i, p)


## Post `p`'s way in ([] none): points walked from the corridor to it (a cabin's doorway, round a counter).
func _via(p: int) -> Array:
	var q: Array = _posts[p]
	return q[4] if q.size() > 4 else []


## The legs from where `m` is to post `p`: out of his post's way in (back the way he came), along the decks (_route) to
## the new one's way in, through it (to a bunk: beside it - then laid on it, _at_post).
func _legs_to(m: Dictionary, p: int) -> Array:
	var x: CosmosNpc = m["npc"]
	var legs: Array = []
	var from: Vector3 = x.position
	var cur := int(m["post"])
	if cur >= 0 and (m["legs"] as Array).is_empty():
		var back: Array = _via(cur).duplicate()
		if not back.is_empty():
			back.reverse()
			legs.append(["walk", back])
			from = back.back()
	var to: Vector3 = _posts[p][1]
	var vi := _via(p)
	if vi.is_empty():
		legs.append_array(_route(from, to))
		return legs
	legs.append_array(_route(from, vi[0]))
	var tail: Array = vi.slice(1)
	if str(_posts[p][3]) != "sleep":
		tail.append(to)
	if not tail.is_empty():
		legs.append(["walk", tail])
	return legs


func _exit_tree() -> void:
	for m: Dictionary in members:   # (anyone riding its lift: no call left behind)
		if str(m["sub"]) != "" and inn and is_instance_valid(inn) and inn.has_meta("lift_call"):
			inn.remove_meta("lift_call")


# --- Their rounds ---------------------------------------------------------------------------

func step(delta: float) -> void:
	delta = minf(delta, 0.1)
	if _todo > 0:
		_make_t -= delta
		if _make_t <= 0.0:
			_make_t = MAKE_EVERY
			_make_one()
	if _fight(delta):
		return   # (a pirate ship's crew, you aboard: at you, not at their rounds)
	for i in members.size():
		var m: Dictionary = members[i]
		var x: CosmosNpc = m["npc"]
		if x == null or not is_instance_valid(x):
			continue
		if (m["legs"] as Array).is_empty():
			if _mode(m) != str(m["mode"]):
				_turn(i)   # (his watch over - or his next one begun)
				continue
			m["t"] = float(m["t"]) - delta
			_spark(m, x, delta)
			if float(m["t"]) <= 0.0 and str(m["mode"]) == "duty":
				_next(i)
			continue
		_go(m, delta)


## On to another station (or a while longer at this one): his own half the time, else a rest, a mending, the stores.
func _next(i: int) -> void:
	var m: Dictionary = members[i]
	m["t"] = _rng.randf_range(STAY[0], STAY[1])
	if str(m["home"]) == "bar":
		return   # (the barman: behind his bar all his watch)
	var kinds: Array = [str(m["home"])] if _rng.randf() < 0.5 else ["repair", "hold", str(m["home"])]
	var p := _free_post(kinds[_rng.randi() % kinds.size()], false)
	if p < 0 or p == int(m["post"]):
		return
	var x: CosmosNpc = m["npc"]
	_spark_off(x)
	m["legs"] = _legs_to(m, p)
	m["leg"] = 0
	m["sub"] = ""
	_take(i, p)


func _take(i: int, p: int) -> void:
	var old := int(members[i]["post"])
	if old >= 0 and _busy.get(old, -1) == i:
		_busy.erase(old)
	_busy[p] = i
	members[i]["post"] = p


## A free station of `kind` (random among them; `first`: the first) - -1 none.
func _free_post(kind: String, first: bool) -> int:
	var free: Array = []
	for i in _posts.size():
		if str(_posts[i][0]) == kind and not _busy.has(i):
			free.append(i)
	if free.is_empty():
		return -1
	return free[0] if first else free[_rng.randi() % free.size()]


## There: in place, facing its way, at its work (sat, at a console, mending).
func _at_post(m: Dictionary) -> void:
	var x: CosmosNpc = m["npc"]
	var q: Array = _posts[int(m["post"])]
	var at: Vector3 = q[1]
	var f: Vector3 = q[2]
	x.transform = Transform3D(Basis.looking_at(f, Vector3.UP), at)
	x.call("_play", str(q[3]) if x._anim and x._anim.has_animation(str(q[3])) else "idle")


# --- A pirate ship's crew: they fight you aboard -------------------------------------------------

const FIGHT_SEE := 14.0       # m: on your deck and in the open this near, they fire
const FIGHT_CLOSE := 2.5      # m: no nearer than this (they shoot, they don't hug)
const FIGHT_SPEED := 2.6      # m/s after you along the decks
const FIGHT_DMG := 6.0        # a bolt's
const FIGHT_EVERY := [1.4, 2.2]   # s between shots (three of them: about 9 a second at you - a fight, not an execution)

## You aboard a pirate ship (its crew's empire "pirates"), on your feet: every one of them comes for you - along the
## decks and the stairs (deck_path), rifle up; on your deck with an open line to you, he stops and fires. You gone (or
## down), they go back to their stations. True while they fight (their rounds wait). State in each one's meta "crew_fight".
func _fight(delta: float) -> bool:
	if emp != "pirates" or inn == null or not is_instance_valid(inn):
		return false
	var c := _cosmos(inn)
	var w = c.get("walker") if c != null else null
	var on: bool = w != null and is_instance_valid(w) and w.get("deck") == inn and w.get("downed") != true
	if not on:
		if has_meta("fighting"):
			remove_meta("fighting")
			for i in members.size():
				_stand_down(i)
		return false
	set_meta("fighting", true)
	var wl: Vector3 = inn.to_local(w.global_position)
	for m: Dictionary in members:
		var x = m["npc"]
		if x == null or not is_instance_valid(x) or x.dead:
			continue
		_fight_one(m, x, w, wl, c, delta)
	return true


func _fight_one(m: Dictionary, x: CosmosNpc, w: Node3D, wl: Vector3, c: Node, delta: float) -> void:
	var f: Dictionary = x.get_meta("crew_fight", {})
	if f.is_empty():
		f = {"cd": _rng.randf_range(1.0, 1.8), "path": [], "pt": 0.0, "open": false}   # (a moment to see you and raise his rifle)
		x.set_meta("crew_fight", f)
		_spark_off(x)
		m["legs"] = []
	f["cd"] = float(f["cd"]) - delta
	f["pt"] = float(f["pt"]) - delta
	var me: Vector3 = x.position
	if float(f["pt"]) <= 0.0:   # (his way to you worked out twice a second)
		f["pt"] = 0.5
		var p: Array = _path(me, wl)
		f["path"] = p
		f["open"] = absf(wl.y - me.y) < 1.6 and p.size() <= 2   # (the same deck, nothing between: a straight line)
	var to := Vector3(wl.x - me.x, 0, wl.z - me.z)
	var flat := to.length()
	if absf(wl.y - me.y) < 1.6 and flat < FIGHT_CLOSE * 1.6:
		f["open"] = true   # (at arm's length on your deck: he sees you - and stops, never walking into you)
	if bool(f["open"]) and flat < FIGHT_SEE:
		if flat > 0.05:
			x.transform = Transform3D(Basis.looking_at(to.normalized(), Vector3.UP), me)
		if flat > FIGHT_CLOSE * 2.0 and float(f["cd"]) > 0.4 and flat < FIGHT_SEE:
			_walk(x, [wl], delta, INF, FIGHT_SPEED * 0.5, "gun_advance")   # (closing in between his shots)
			x.transform = Transform3D(Basis.looking_at(to.normalized(), Vector3.UP), x.position)
		elif float(f["cd"]) > 0.0 and not (x._clip == "fire" and x._anim and x._anim.is_playing()):
			x.call("_play", "gun_aim" if x._anim and x._anim.has_animation("gun_aim") else "gun_idle")
		if float(f["cd"]) <= 0.0:
			f["cd"] = _rng.randf_range(FIGHT_EVERY[0], FIGHT_EVERY[1])
			var muzzle := x.global_position + x.global_basis.y * 1.35 - x.global_basis.z * 0.7
			var aim: Vector3 = w.global_position + w.global_basis.y * 1.1 - muzzle
			CosmosBolt.fire(c, muzzle, aim, "enemy", FIGHT_DMG)
			x.call("_play", "fire", true)
		return
	if (f["path"] as Array).is_empty():
		f["pt"] = 0.0
		return
	_walk(x, f["path"], delta, INF, FIGHT_SPEED, "gun_run" if flat > 8.0 else "gun_walk")


## The fight over (you off the ship, or down): back to his station.
func _stand_down(i: int) -> void:
	var m: Dictionary = members[i]
	var x = m["npc"]
	if x == null or not is_instance_valid(x) or x.dead or not x.has_meta("crew_fight"):
		return
	x.remove_meta("crew_fight")
	var p := int(m["post"])
	if p < 0:
		return
	m["post"] = -1   # (no way out of the post he left: from where he stands)
	m["legs"] = _legs_to(m, p)
	m["post"] = p
	m["leg"] = 0
	m["sub"] = ""


# --- The way between: legs walked, the lift ridden ------------------------------------------

## His way from `a` to `b` (the insides' space): [["walk", points]] - or, between decks, now and then by the lift:
## [["walk", to its gate], ["lift", from y, to y], ["walk", on from its gate]].
func _route(a: Vector3, b: Vector3) -> Array:
	var la := _level(a)
	var lb := _level(b)
	var lf: Array = inn.call("lift_w")
	if la != lb and not lf.is_empty() and _rng.randf() < 0.45:
		var lv := ShipInteriorLook.lift_levels(lf)
		if la < lv.size() and lb < lv.size():
			var ga := _gate(lf, float(lv[la]))
			var gb := _gate(lf, float(lv[lb]))
			return [["walk", _path(a, ga)], ["lift", float(lv[la]), float(lv[lb])], ["walk", _path(gb, b)]]
	return [["walk", _path(a, b)]]


## In front of the lift's gate on the deck at `y`.
func _gate(lf: Array, y: float) -> Vector3:
	var d := ShipInteriorLook.lift_door(lf)
	return Vector3(d.x + float(lf[6]) * 0.9, y, d.y)


func _level(p: Vector3) -> int:
	return int(inn.call("level_of", p)) if inn.has_method("level_of") else int(inn.call("deck_at", p))


## The walk from `a` to `b`: a trader's decks (CosmosNpc.deck_path - its stairs); yours - down its middle, round its
## throne's dais, up or down its stair.
func _path(a: Vector3, b: Vector3) -> Array:
	if inn is CosmosNpcInterior:
		var p := CosmosNpc.deck_path(inn, a, b)
		p.append(b)
		return p
	var la := _level(a)
	var lb := _level(b)
	if la == lb:
		return _aisle(a, b)
	var st := ShipInteriorLook.STAIR
	var xs := (float(st[0]) + float(st[1])) * 0.5
	var foot := Vector3(xs, ShipInteriorLook.FLOOR, float(st[3]) + 0.7)
	var top := Vector3(xs, ShipInteriorLook.UP, float(st[2]) - 0.7)
	var out: Array = _aisle(a, foot if la < lb else top)
	out.append(top if la < lb else foot)
	out.append_array(_aisle(top if la < lb else foot, b))
	return out


const DAIS_Z := -15.6   # (your bridge: forward of this the throne's dais in the middle - round it)


func _aisle(a: Vector3, b: Vector3) -> Array:
	var out: Array = []
	if a.z < DAIS_Z:
		out.append_array([Vector3(a.x, a.y, DAIS_Z), Vector3(0, a.y, DAIS_Z)])
	else:
		out.append(Vector3(0, a.y, a.z))
	if b.z < DAIS_Z:
		out.append_array([Vector3(0, b.y, DAIS_Z), Vector3(b.x, b.y, DAIS_Z)])
	else:
		out.append(Vector3(0, b.y, b.z))
	out.append(b)
	return out


func _go(m: Dictionary, delta: float) -> void:
	var x: CosmosNpc = m["npc"]
	var legs: Array = m["legs"]
	var leg: Array = legs[int(m["leg"])]
	var done := false
	if str(leg[0]) == "walk":
		done = not _walk(x, leg[1], delta)
	else:
		done = _ride(m, x, leg, delta)
	if done:
		m["leg"] = int(m["leg"]) + 1
		m["sub"] = ""
		if int(m["leg"]) >= legs.size():
			m["legs"] = []
			_at_post(m)


## A step along `pts` (popped as he passes them) - false once there.
func _walk(x: CosmosNpc, pts: Array, delta: float, y := INF, spd := SPEED, clip := "walk") -> bool:
	var at: Vector3 = x.position
	while not pts.is_empty() and Vector2(at.x - pts[0].x, at.z - pts[0].z).length() < 0.05:
		pts.pop_front()
	if pts.is_empty():
		return false
	var to: Vector3 = pts[0] - at
	to.y = 0.0
	var st := to.normalized() * minf(spd * delta, to.length())
	at += st
	at.y = y if y != INF else float(inn.call("floor_y", at))
	x.transform = Transform3D(Basis.looking_at(st.normalized(), Vector3.UP) if st.length() > 0.0001 else x.transform.basis, at)
	x.call("_play", clip if x._anim and x._anim.has_animation(clip) else "walk")
	return true


## The lift: called to his deck, on, ridden to the other, off through its gate. True once off - or, waited too long,
## the stairs instead.
func _ride(m: Dictionary, x: CosmosNpc, leg: Array, delta: float) -> bool:
	var lf: Array = inn.call("lift_w")
	var ya := float(leg[1])
	var yb := float(leg[2])
	var py: float = inn.call("lift_y")
	var still := is_equal_approx(float(inn.get_meta("lift_to", py)), py)
	match str(m["sub"]):
		"":   # (at its gate: called)
			m["wait"] = float(m["wait"]) + delta
			if still and ShipInteriorLook.lift_at(py, ya):
				m["sub"] = "on"
				m["pts"] = [Vector3((float(lf[0]) + float(lf[1])) * 0.5, ya, (float(lf[2]) + float(lf[3])) * 0.5)]
			elif still and not inn.has_meta("lift_call"):
				inn.set_meta("lift_call", ya)
			x.call("_play", "idle")
			if float(m["wait"]) > LIFT_GIVE_UP:   # (it's not coming: the stairs)
				m["wait"] = 0.0
				var b: Vector3 = _posts[int(m["post"])][1]
				var vi := _via(int(m["post"]))
				var pts := _path(x.position, vi[0] if not vi.is_empty() else b)
				if not vi.is_empty():
					pts.append_array(vi.slice(1))
					if str(_posts[int(m["post"])][3]) != "sleep":
						pts.append(b)
				m["legs"] = [["walk", pts]]
				m["leg"] = -1
				return true
		"on":
			if not _walk(x, m["pts"], delta, py):
				m["sub"] = "ride"
				inn.set_meta("lift_call", yb)
				x.call("_play", "idle")
		"ride":   # (carried: its platform's height)
			x.position.y = py
			if still and ShipInteriorLook.lift_at(py, yb):
				m["sub"] = "off"
				m["pts"] = [_gate(lf, yb)]
			elif still and not inn.has_meta("lift_call"):
				inn.set_meta("lift_call", yb)   # (taken elsewhere first - you called it: asked again)
		"off":
			if not _walk(x, m["pts"], delta, yb if ShipInteriorLook.in_shaft(lf, x.position) else INF):
				m["wait"] = 0.0
				return true
	return false


# --- Mending: sparks at his hands -----------------------------------------------------------

static var _spark_mesh: ArrayMesh


static func _sparks_mesh() -> ArrayMesh:
	if _spark_mesh == null:
		var k := EmpireKit.Mesher.new()
		k.tone = EmpireKit.LAMP_WHITE
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for i in 9:   # (a spray of slivers)
			var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.2, 1), r.randf_range(-1, 0.3)).normalized()
			var ln := r.randf_range(0.08, 0.26)
			k.box(Vector3(0.022, 0.022, ln), Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT), d * (0.05 + ln * 0.5)), EmpireKit.LAMP)
		k.box(Vector3(0.07, 0.07, 0.07), Transform3D.IDENTITY, EmpireKit.LAMP)   # (the bright point at the work)
		_spark_mesh = k.commit()
	return _spark_mesh


func _spark(m: Dictionary, x: CosmosNpc, delta: float) -> void:
	var p := int(m["post"])
	if p < 0 or not str(_posts[p][0]) in ["repair", "engine"]:
		return
	var s := x.get_node_or_null("Sparks") as Node3D
	if s == null:
		s = Node3D.new()
		s.name = "Sparks"
		s.position = Vector3(0.0, 1.08, -0.42)
		var mi := MeshInstance3D.new()
		mi.name = "Spray"
		mi.mesh = _sparks_mesh()
		mi.material_override = EmpireKit.mat("inside", emp)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(mi)
		var o := OmniLight3D.new()
		o.name = "Glow"
		o.light_color = Color(1.0, 0.75, 0.45)
		o.omni_range = 2.6
		o.shadow_enabled = false
		s.add_child(o)
		x.add_child(s)
	s.visible = true
	var t := float(s.get_meta("t", 0.0)) - delta
	if t > 0.0:
		s.set_meta("t", t)
		return
	var on := _rng.randf() < 0.55   # (bursts and gaps - a welder's rhythm)
	s.set_meta("t", _rng.randf_range(0.04, 0.12) if on else _rng.randf_range(0.1, 0.9))
	var mi := s.get_node("Spray") as MeshInstance3D
	var o := s.get_node("Glow") as OmniLight3D
	mi.visible = on
	o.light_energy = _rng.randf_range(1.5, 3.0) if on else 0.0
	if on:
		mi.rotation = Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, 0.0)
		mi.scale = Vector3.ONE * _rng.randf_range(0.7, 1.4)


func _spark_off(x: CosmosNpc) -> void:
	var s := x.get_node_or_null("Sparks") as Node3D
	if s:
		s.visible = false


# --- A word with one; the lift to another deck ----------------------------------------------

## (cw_life's E) Aboard a ship with a crew: one of them near you - a word with him; on its lift's platform, still at a
## deck - up (or down) a deck. [label, id] or [].
static func prompt(c: Node) -> Array:
	var w: Node3D = c.get("walker")
	if w == null:
		return []
	var n: Node3D = w.get("deck") as Node3D
	if n == null or not (n is CosmosNpcInterior or n is CosmosShipInterior):
		return []
	var l := n.to_local(w.global_position)
	var crew := n.get_node_or_null("Crew")
	if crew != null:
		for m: Dictionary in crew.get("members"):
			var x: CosmosNpc = m["npc"]
			if x != null and is_instance_valid(x) and not x.dead and not x.has_meta("crew_fight") and x.position.distance_to(l) < 2.2:
				return ["Talk to the %s" % str(TITLES.get(str(m["home"]), "deckhand")), "crew:%d" % x.get_instance_id()]
	var lf: Array = n.call("lift_w")
	if lf.is_empty():
		return []
	var py: float = n.call("lift_y")
	if not ShipInteriorLook.on_lift(lf, l, py) or not is_equal_approx(float(n.get_meta("lift_to", py)), py):
		return []
	var lv := ShipInteriorLook.lift_levels(lf)
	var i := ShipInteriorLook.lift_nearest(lv, py)
	var up := i + 1 < lv.size() and (int(n.get_meta("lift_dir", 1)) > 0 or i == 0)
	var k := i + 1 if up else i - 1
	if k < 0 or k >= lv.size():
		return []
	return ["Lift %s to %s" % ["up" if up else "down", deck_name(n, k)], "lift:%d" % k]


## Deck `k`'s name (its rooms').
static func deck_name(n: Node3D, k: int) -> String:
	if k == 0:
		return "the hold and the engine room"
	if n is CosmosNpcInterior:
		var ds: Array = n.get_meta("decks", [])
		if k - 1 < ds.size() and not (ds[k - 1]["rooms"] as Array).is_empty():
			return "the " + " and the ".join((ds[k - 1]["rooms"] as Array).map(func(r): return str(r[0]).to_lower()))
		return "deck %d" % k
	return "the bridge and the quarters"


static func use(c: Node, id: String) -> void:
	var w: Node3D = c.get("walker")
	var n: Node3D = w.get("deck") as Node3D if w else null
	if n == null:
		return
	if id.begins_with("lift:"):
		var lv := ShipInteriorLook.lift_levels(n.call("lift_w"))
		var k := clampi(int(id.trim_prefix("lift:")), 0, lv.size() - 1)
		n.set_meta("lift_call", float(lv[k]))
		return
	var x := instance_from_id(int(id.trim_prefix("crew:"))) as CosmosNpc
	if x == null or not is_instance_valid(x):
		return
	var home := str(x.get_meta("crew_home", "rest"))
	var said: Array = LINES.get(home, LINES["rest"])
	if str(x.get_meta("crew_mode", "")) == "sleep":
		said = LINES["asleep"]
	elif str(x.get_meta("crew_mode", "")) == "rest" and home != "bar":
		said = LINES["rest"]
	var line := str(said[(int(Time.get_ticks_msec() / 1000) + x.get_instance_id()) % said.size()])
	if n is CosmosShipInterior:
		line = "Captain. " + line
	c.call("converse", [["The " + str(TITLES.get(home, "deckhand")), line]], [])
