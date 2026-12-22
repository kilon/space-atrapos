extends Node3D
## A town's households at home (no class name - loaded by path): "Homes", a child of its CosmosTown (town-local space),
## made once you're near a built town. Each house (its rooms and posts: HouseRooms.furnish - the town's "homes" meta) has
## its own people - as many grown-ups as its beds sleep (People.house_folk: the town's own folk, more made to live there if
## it hasn't enough), the same ones every time - made when you come within NEAR of it, let go past FAR (MAX at once). By
## night (the town's lamps lit) each to bed - their own bed, lying in it; by day about the house a while at each thing:
## at the study's desk (its first-born works there most of the day), cooking at the hearth, eating at the kitchen's table,
## resting on the living room's couch and bench, washing at the basin - never two at one. They walk there through the
## house: along the hall, through doorways, up the spiral staircase (each post's way in from the front door - the shared
## part of two ways walked once). Indoors they're off the streets (the town's "home_pids" meta: cw_talk's street folk
## leave them out). A word with one: E near them (prompt / use).
##   load(SELF).tick(cosmos, town, d)     # (cw_talk._town_people, each tick a town's near)
##   load(SELF).prompt(cosmos) / use(cosmos, id)

const SELF := "res://scripts/world/life/town_homes.gd"
const NEAR := 36.0            # m from a house's middle: its people made
const FAR := 55.0             # and let go past this
const MAX := 18               # people at home at once in a town, at the most
const SPEED := 1.25           # m/s walking indoors
const MAKE_EVERY := 0.15      # s between one made and the next (no hitch)
const STAY := {"bed": [50.0, 110.0], "work": [80.0, 200.0], "cook": [30.0, 70.0], "eat": [35.0, 80.0], "rest": [40.0, 120.0], "wash": [12.0, 25.0]}
const DAY := {"work": 4.0, "cook": 2.0, "eat": 2.5, "rest": 3.0, "wash": 1.0}   # (by day: how likely each is, the next thing)
const LINES := {
	"bed": ["(Fast asleep. Best let them sleep.)", "(Breathing slowly, deep in sleep.)"],
	"work": ["The household's accounts, the letters, the harvest's tallies - a study's work is never done.", "Sit a while if you like. I've a letter to finish first."],
	"cook": ["Mind the hearth - the stew's nearly ready.", "Barley, oil, a little fish. It'll do us well."],
	"eat": ["Sit, if you like - there's bread enough for one more.", "A good meal at the end of the day. Nothing better."],
	"rest": ["A quiet hour at home. The best kind.", "The house is quiet now. I like it that way."],
	"wash": ["A little privacy, if you please!", "Can't a body wash in peace?"],
}

var cosmos: Node
var town: Node3D
var members: Array = []       # {npc, house, pid, name, post (index - its house's posts) , legs (points), t, mode, bed}
var _made := {}               # house n: true (its people made)
var _busy := {}               # "house:post": member
var _todo: Array = []         # [house n, pid, name, bed post] still to make
var _make_t := 0.0
var _sig := ""
var _rng := RandomNumberGenerator.new()


# --- Made and let go ------------------------------------------------------------------------

## (Each tick a town's near) Town `t`'s households: its Homes node made once it's built and you're within 400 m.
static func tick(c: Node, t: Node3D, d: float) -> void:
	if t.get_node_or_null("Homes") != null or d > 400.0 or not t.get("built") or (t.get_meta("homes", []) as Array).is_empty():
		return
	var h: Node3D = load(SELF).new()
	h.name = "Homes"
	h.cosmos = c
	h.town = t
	t.add_child(h)


func _ready() -> void:
	_rng.seed = hash(str(town.site.get("name", ""))) if town else 1


func _exit_tree() -> void:
	if town and is_instance_valid(town):
		town.set_meta("home_pids", {})


func _homes() -> Array:
	return town.get_meta("homes", []) if town and is_instance_valid(town) else []


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	if town == null or not is_instance_valid(town):
		queue_free()
		return
	var hs := _homes()
	var sig := "%d:%s" % [hs.size(), str(hs[0]["mid"]) if not hs.is_empty() else ""]
	if sig != _sig:   # (the town built anew - its houses changed: everyone let go, made again as they were)
		_sig = sig
		_clear()
	var w: Node3D = cosmos.get("walker") if cosmos and is_instance_valid(cosmos) and is_instance_valid(cosmos.get("walker")) else null
	var me := Vector3.INF
	if w and is_instance_valid(w) and w.is_inside_tree() and w.get("planet") == town.get("planet"):
		me = town.to_local(w.global_position)
	for hd: Dictionary in hs:
		var n: int = hd["n"]
		var d := INF if me == Vector3.INF else Vector2(me.x - (hd["mid"] as Vector3).x, me.z - (hd["mid"] as Vector3).z).length()
		if d < NEAR and not _made.has(n) and members.size() + _todo.size() < MAX:
			_plan_house(hd)
		elif d > FAR and _made.has(n):
			_let_go(n)
	if not _todo.is_empty():
		_make_t -= delta
		if _make_t <= 0.0:
			_make_t = MAKE_EVERY
			_make_one(_todo.pop_front())
	var night := float(town.get("lit")) > 0.5
	for m: Dictionary in members:
		var x: CosmosNpc = m["npc"]
		if x == null or not is_instance_valid(x):
			continue
		if (m["legs"] as Array).is_empty():
			m["t"] = float(m["t"]) - delta
			var want := "night" if night else "day"
			if want != str(m["mode"]) or (want == "day" and float(m["t"]) <= 0.0):
				m["mode"] = want
				_next(m)
			continue
		_walk(m, delta)


## House `hd`'s people to be made: its grown-ups, one a bed (at least one, five at the most).
func _plan_house(hd: Dictionary) -> void:
	var n: int = hd["n"]
	_made[n] = true
	var beds: Array = []
	for i in (hd["posts"] as Array).size():
		if str(hd["posts"][i][0]) == "bed":
			beds.append(i)
	var want := clampi(beds.size(), 1, 5)
	var pids: Array = []
	var key := "%s:%s" % [str(town.planet.rec.get("id", "")), str(town.site.get("name", ""))] if town.get("planet") else ""
	if People.populated and key != "":
		pids = People.house_folk(key, str(town.site.get("empire", "")), str(town.site.get("kind", "")) == "city", n + 1, want)
	var out: Dictionary = {}
	for x in cosmos.get("citizens") if cosmos else []:
		if is_instance_valid(x) and str(x.get("pid")) != "":
			out[str(x.pid)] = true
	for k in want:
		var pid: String = pids[k] if k < pids.size() else ""
		if pid != "" and out.has(pid):
			continue   # (out in the streets now)
		var nm := People.full_name(People.person(pid)) if pid != "" else "Householder"
		_todo.append([n, pid, nm, beds[k] if k < beds.size() else -1])


func _make_one(td: Array) -> void:
	var n: int = td[0]
	if not _made.has(n):
		return
	var hd: Dictionary = _house(n)
	if hd.is_empty():
		return
	var x := CosmosNpc.new()
	var emp := str(town.site.get("empire", "minoa"))
	x.model_id = CosmosNpc.people_id(emp if emp != "" else "minoa", _rng)
	x.role = "resident"
	x.label = str(td[2])
	x.name = "Resident%d_%d" % [n, members.size()]
	x.set_meta("crew_of", emp if emp != "" else "minoa")
	if str(td[1]) != "":
		x.pid = str(td[1])
	add_child(x)
	if x.get("_anim"):
		Stage3D.loop_clips(x._anim, x.model_id, ["sleep", "sit", "idle", "walk"])
	var m := {"npc": x, "house": n, "pid": str(td[1]), "name": str(td[2]), "post": -1, "legs": [], "t": 0.0,
		"mode": "", "bed": int(td[3]), "first": (members.filter(func(o): return int(o["house"]) == n)).is_empty()}
	members.append(m)
	var p := _choose(m, float(town.get("lit")) > 0.5)
	if p < 0:
		x.queue_free()
		members.erase(m)
		return
	m["mode"] = "night" if float(town.get("lit")) > 0.5 else "day"
	_take(m, p)
	_at_post(m)
	m["t"] = _rng.randf_range(0.2, 1.0) * _stay(m)
	_mark()


func _let_go(n: int) -> void:
	_made.erase(n)
	_todo = _todo.filter(func(td): return int(td[0]) != n)
	for m: Dictionary in members.duplicate():
		if int(m["house"]) == n:
			_free_post(m)
			if is_instance_valid(m["npc"]):
				(m["npc"] as Node).queue_free()
			members.erase(m)
	_mark()


func _clear() -> void:
	for m: Dictionary in members:
		if is_instance_valid(m["npc"]):
			(m["npc"] as Node).queue_free()
	members.clear()
	_made.clear()
	_busy.clear()
	_todo.clear()
	_mark()


## Who's indoors (the town's meta - its street folk leave them out).
func _mark() -> void:
	var at := {}
	for m: Dictionary in members:
		if str(m["pid"]) != "":
			at[str(m["pid"])] = true
	for td: Array in _todo:
		if str(td[1]) != "":
			at[str(td[1])] = true
	town.set_meta("home_pids", at)


func _house(n: int) -> Dictionary:
	for hd: Dictionary in _homes():
		if int(hd["n"]) == n:
			return hd
	return {}


# --- What they're doing ----------------------------------------------------------------------------------------------

## The next post for `m`: by night its own bed; by day a thing about the house (the first-born at the study's desk
## most) - a free one. -1 none.
func _choose(m: Dictionary, night: bool) -> int:
	var hd := _house(int(m["house"]))
	if hd.is_empty():
		return -1
	var posts: Array = hd["posts"]
	if night:
		var b: int = m["bed"]
		if b >= 0 and not _taken(m, b):
			return b
	var pool: Array = []
	var weights: Array = []
	for i in posts.size():
		var k := str(posts[i][0])
		if not DAY.has(k) or _taken(m, i) or i == int(m["post"]):
			continue
		var wt: float = DAY[k]
		if k == "work":
			wt = 8.0 if bool(m["first"]) else 0.6
		pool.append(i)
		weights.append(wt)
	if pool.is_empty():
		return int(m["post"]) if int(m["post"]) >= 0 else (int(m["bed"]) if night else -1)
	var tot := 0.0
	for wt in weights:
		tot += wt
	var r := _rng.randf() * tot
	for i in pool.size():
		r -= float(weights[i])
		if r <= 0.0:
			return pool[i]
	return pool[-1]


func _taken(m: Dictionary, p: int) -> bool:
	var who = _busy.get("%d:%d" % [int(m["house"]), p])
	return who != null and who != m


func _take(m: Dictionary, p: int) -> void:
	_free_post(m)
	m["post"] = p
	_busy["%d:%d" % [int(m["house"]), p]] = m


func _free_post(m: Dictionary) -> void:
	var k := "%d:%d" % [int(m["house"]), int(m["post"])]
	if _busy.get(k) == m:
		_busy.erase(k)


func _stay(m: Dictionary) -> float:
	var hd := _house(int(m["house"]))
	var k := str(hd["posts"][int(m["post"])][0]) if not hd.is_empty() and int(m["post"]) >= 0 else "rest"
	var s: Array = STAY.get(k, [40.0, 90.0])
	return _rng.randf_range(float(s[0]), float(s[1]))


## On to the next thing: its post taken, the way there through the house (back along this post's way to where the two
## part, on along the other's).
func _next(m: Dictionary) -> void:
	var night := str(m["mode"]) == "night"
	var p := _choose(m, night)
	m["t"] = 0.0
	if p < 0 or p == int(m["post"]):
		m["t"] = _rng.randf_range(20.0, 40.0)
		return
	var hd := _house(int(m["house"]))
	var a: Array = hd["posts"][int(m["post"])][4] if int(m["post"]) >= 0 else []
	var b: Array = hd["posts"][p][4]
	var k := 0
	while k < a.size() and k < b.size() and (a[k] as Vector3).distance_to(b[k]) < 0.01:
		k += 1
	var legs: Array = []
	for i in range(a.size() - 2, maxi(k - 1, 0) - 1, -1):   # (back out: from its post's stand to where the ways part)
		legs.append(a[i])
	for i in range(k, b.size()):
		legs.append(b[i])
	_take(m, p)
	m["legs"] = legs
	var x: CosmosNpc = m["npc"]
	x.call("_play", "walk")


## A step along its way (points popped as it passes them); there: at its post.
func _walk(m: Dictionary, delta: float) -> void:
	var x: CosmosNpc = m["npc"]
	var pts: Array = m["legs"]
	var at := x.position
	while not pts.is_empty() and Vector2(at.x - (pts[0] as Vector3).x, at.z - (pts[0] as Vector3).z).length() < 0.06:
		pts.pop_front()
	if pts.size() <= 1:   # (the last point is the post itself: settled into it)
		m["legs"] = []
		_at_post(m)
		m["t"] = _stay(m)
		return
	var to: Vector3 = (pts[0] as Vector3) - at
	to.y = 0.0
	var st := to.normalized() * minf(SPEED * delta, to.length())
	at += st
	at.y = town.floor_top(Vector3(at.x, at.y + 0.55, at.z))
	if st.length() > 0.0001:
		x.transform = Transform3D(Basis.looking_at(st.normalized(), Vector3.UP), at)
	else:
		x.position = at
	x.call("_play", "walk")


## There: in place, facing its way, at it (lying in bed, sat, standing at the hearth or the basin).
func _at_post(m: Dictionary) -> void:
	var hd := _house(int(m["house"]))
	var q: Array = hd["posts"][int(m["post"])]
	var x: CosmosNpc = m["npc"]
	var f: Vector3 = q[2]
	x.transform = Transform3D(Basis.looking_at(f, Vector3.UP), q[1])
	var clip := str(q[3])
	x.call("_play", clip if x._anim and x._anim.has_animation(clip) else "idle")
	x.set_meta("home_doing", str(q[0]))


# --- A word with them --------------------------------------------------------------------------------------------------

## (cw_life's E) Someone at home within reach of the walker: ["Talk to <name>", "home:<id>"] - or [].
static func prompt(c: Node) -> Array:
	var w: Node3D = c.get("walker")
	if w == null or not is_instance_valid(w) or w.get("planet") == null:
		return []
	var t: Node3D = c.call("town_at", w.planet, w.global_position)
	if t == null:
		return []
	var h := t.get_node_or_null("Homes")
	if h == null:
		return []
	var me := t.to_local(w.global_position)
	for m: Dictionary in h.get("members"):
		var x: CosmosNpc = m["npc"]
		if x != null and is_instance_valid(x) and x.position.distance_to(me) < 2.3:
			return ["Talk to %s" % str(m["name"]), "home:%d" % x.get_instance_id()]
	return []


static func use(c: Node, id: String) -> void:
	var x := instance_from_id(int(id.trim_prefix("home:"))) as CosmosNpc
	if x == null or not is_instance_valid(x):
		return
	var doing := str(x.get_meta("home_doing", "rest"))
	var said: Array = LINES.get(doing, LINES["rest"])
	var line := str(said[(int(Time.get_ticks_msec() / 1000) + x.get_instance_id()) % said.size()])
	var who := str(x.label)
	if x.pid != "":
		var job := People.job_name(People.person(x.pid))
		if job != "" and doing != "bed":
			who = "%s, %s" % [who, job]
	c.call("converse", [[who, line]], [])
