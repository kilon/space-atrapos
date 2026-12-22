extends RefCounted
## What a camp's pirates do while nothing's wrong (no class_name: loaded by path; npc_tactics' planet frame asks for it when
## they're calm at home): instead of drifting about, each takes a post of the camp's and keeps it a while, then another -
##   FIRE   the seats round the camp fire (the log, the crates), sat facing it; two more stand and warm themselves
##   GATE   a pair inside each gate, looking out - the home guard's (meta "garrison") first of all
##   DOOR   a pair either side of the lord's doorway
##   WORK   at the stalls' counters and the crates in the open: bent over the gear
##   TALK   two and two, face to face, in the open ground
## One pirate a post (the camp node's meta "life_posts": post -> [who, till]). They walk round the buildings and the ships
## (path) - never through them. The moment anything's noticed npc_tactics takes over: up and at it, the post given back.

const HOLD := {"fire": [40.0, 100.0], "warm": [15.0, 40.0], "gate": [50.0, 120.0], "door": [50.0, 120.0], "work": [20.0, 50.0], "talk": [18.0, 45.0]}
const V := "1"             # (bumped when the posts change: standing camps lay them out again)
const REACH := 0.45          # m: there
const GIVE_UP := 45.0        # s on the way at most (something in it): another post
const BODY := 0.7            # m kept off a building's sides
const SEATS := [[Vector3(-0.6, 0, 1.98), 0.0], [Vector3(0.6, 0, 1.93), 0.0], [Vector3(1.95, 0, -0.7), 0.0], [Vector3(-1.6, 0, -1.3), 0.0]]


## The camp node `n` lives at (null: none standing near).
static func camp_of(n: Node3D) -> Node3D:
	var had = n.get_meta("life_camp") if n.has_meta("life_camp") else null
	if had != null and is_instance_valid(had) and (had as Node).is_inside_tree():
		return had
	var key := str(n.get_meta("camp", ""))
	if key == "":
		return null
	for x in n.get_tree().get_nodes_in_group("pirate_camp"):
		if is_instance_valid(x) and str(x.get_meta("camp_key", "")) == key and x.get_parent() == n.get("planet"):
			n.set_meta("life_camp", x)
			return x
	return null


## Every post of a camp's layout: [kind, where, facing (both camp-local, flat), clip].
static func posts(lay: Dictionary) -> Array:
	var out := []
	var cen: Vector3 = lay.get("centre", Vector3.ZERO)
	var crates := 0
	for o: Dictionary in lay.get("props", []):
		var b := Basis(Vector3.UP, float(o["yaw"]))
		var at: Vector3 = o["pos"]
		match str(o["kind"]):
			"fire":
				for s: Array in SEATS:
					var p: Vector3 = s[0]
					out.append(["fire", at + b * p, b * -p.normalized(), "sit"])
				for a in [0.35, 2.75]:
					var q := Vector3(cos(a), 0, -sin(a)) * 2.5
					out.append(["warm", at + b * q, b * -q.normalized(), "gun_idle"])
			"mast":
				for sx in [-2.1, 2.1]:
					out.append(["door", at + b * Vector3(sx, 0, 6.3), b * Vector3.BACK, "gun_idle"])
				for sx in [-15.5, -11.0, 11.0, 15.5]:
					out.append(["work", at + b * Vector3(sx, 0, 2.6), b * Vector3.FORWARD, "console"])
			"shack":
				for sx in [-6.4, 6.4]:
					out.append(["work", at + b * Vector3(sx, 0, 6.25), b * Vector3.FORWARD, "console"])
			"tent":
				out.append(["talk", at + b * Vector3(-0.75, 0, 3.6), b * Vector3.RIGHT, "gun_idle"])
				out.append(["talk", at + b * Vector3(0.75, 0, 3.6), b * Vector3.LEFT, "gun_idle"])
			"crate", "loot", "rack":
				crates += 1
				if crates % 2 == 0:
					var d := (cen - at)
					d.y = 0.0
					d = d.normalized() if d.length() > 0.5 else Vector3.BACK
					out.append(["work", at + d * (float(o["r"]) + 0.75), -d, "console"])
	for g: Vector3 in lay.get("gates", [lay["gate"]] if lay.has("gate") else []):
		var o2 := Vector3(g.x - cen.x, 0, g.z - cen.z).normalized()
		var sd := Vector3(-o2.z, 0, o2.x)
		for s in [-1.0, 1.0]:
			out.append(["gate", g - o2 * 4.0 + sd * float(s) * 3.4, o2, "gun_idle"])
	var bl := _blocks(lay)   # (none where a hull or a wall stands)
	return out.filter(func(p: Array) -> bool:
		var q := Vector2((p[1] as Vector3).x, (p[1] as Vector3).z)
		return not bl.any(func(b: Array) -> bool: return _inside(b, q, 0.1)))


## A calm pirate's frame: {goal (world), face (world), clip, there}; {} - no camp, no post free (the old wander then).
static func step(n: Node3D, delta: float) -> Dictionary:
	var cn := camp_of(n)
	if cn == null:
		return {}
	var lay: Dictionary = cn.get_meta("layout", {})
	if not lay.has("props"):
		return {}
	var ps: Array = cn.get_meta("life_list", [])
	if ps.is_empty() or str(cn.get_meta("life_v", "")) != V:
		ps = posts(lay)
		cn.set_meta("life_list", ps)
		cn.set_meta("life_v", V)
		cn.set_meta("life_blocks", _blocks(lay))
		cn.set_meta("life_posts", {})
	var held: Dictionary = cn.get_meta("life_posts", {})
	var me := n.get_instance_id()
	var st: Dictionary = n.get_meta("life", {})
	if not st.is_empty():
		st["t"] = float(st["t"]) - delta
		if float(st["t"]) <= 0.0 or not held.has(st["i"]) or int(held[st["i"]]) != me:
			leave(n)
			st = {}
	if st.is_empty():
		var i := _pick(n, cn, ps, held)
		if i < 0:
			return {}
		held[i] = me
		cn.set_meta("life_posts", held)
		st = {"i": i, "t": GIVE_UP, "there": false}
		n.set_meta("life", st)
	var p: Array = ps[int(st["i"])]
	var lp := cn.to_local(n.global_position)
	var to := Vector2((p[1] as Vector3).x - lp.x, (p[1] as Vector3).z - lp.z)
	var near := REACH if not st["there"] else 1.1   # (settled: a nudge doesn't send it walking round again)
	if to.length() < near:
		if not st["there"]:
			st["there"] = true
			var h: Array = HOLD[p[0]]
			st["t"] = randf_range(h[0], h[1])
		var turn := 0.0
		if str(p[3]) == "gun_idle":   # (a sentry looks about; those talking shift a little)
			turn = sin(Time.get_ticks_msec() * 0.00035 + float(me % 97)) * (0.7 if p[0] == "gate" or p[0] == "door" else 0.18)
		return {"goal": n.global_position, "face": cn.global_basis * (p[2] as Vector3).rotated(Vector3.UP, turn), "clip": p[3], "there": true}
	var here := Vector2(lp.x, lp.z)
	var goal := here + to
	if st["there"] or not st.has("path"):
		st["there"] = false
		st["path"] = path(cn.get_meta("life_blocks", []), here, goal)
	var pa: Array = st["path"]
	while pa.size() > 1 and here.distance_to(pa[0]) < 0.5:
		pa.pop_front()
	var w: Vector2 = pa[0] if not pa.is_empty() else goal
	return {"goal": cn.to_global(Vector3(w.x, lp.y, w.y)), "face": Vector3.ZERO, "clip": "walk", "there": false}


## Its post given back (it was called away, or its time there is up).
static func leave(n: Node3D) -> void:
	if not n.has_meta("life"):
		return
	var st: Dictionary = n.get_meta("life")
	n.remove_meta("life")
	var cn = n.get_meta("life_camp") if n.has_meta("life_camp") else null
	if cn != null and is_instance_valid(cn):
		var held: Dictionary = cn.get_meta("life_posts", {})
		if int(held.get(st.get("i", -1), 0)) == n.get_instance_id():
			held.erase(st["i"])
	n.set_meta("life_last", int(st.get("i", -1)))


## A free post: the nearer the likelier, the guards at the gates and the door, someone already waiting to talk joined; -1 none.
static func _pick(n: Node3D, cn: Node3D, ps: Array, held: Dictionary) -> int:
	var lp := cn.to_local(n.global_position)
	var guard: bool = n.get_meta("garrison", false)
	var last := int(n.get_meta("life_last", -1))
	var best := -1
	var bs := -INF
	for i in ps.size():
		if held.has(i):
			var x = instance_from_id(int(held[i]))
			if x != null and is_instance_valid(x) and not x.get("dead"):
				continue
			held.erase(i)   # (whoever had it is gone)
		if i == last:
			continue
		var p: Array = ps[i]
		var kind := str(p[0])
		var s := randf() * 30.0 - Vector2((p[1] as Vector3).x - lp.x, (p[1] as Vector3).z - lp.z).length() * 0.35
		if kind in ["gate", "door"]:
			s += 26.0 if guard else -12.0
		elif kind == "fire":
			s += 9.0 if not guard else -4.0
		elif kind == "talk":
			s += 16.0 if held.has(i - 1 if i > 0 and ps[i - 1][0] == "talk" and (ps[i - 1][1] as Vector3).distance_to(p[1]) < 2.0 else i + 1) else -3.0
		if s > bs:
			bs = s
			best = i
	return best


## The way from p to q (camp-local, flat) round the camp's buildings and ships: the shortest over their corners (A*, a
## corner's sight to the next asked only when it's come to - worked out once a trip). [] when there's none: straight on.
static func path(blocks: Array, p: Vector2, q: Vector2) -> Array:
	if _clear(blocks, p, q):
		return [q]
	var pts: Array = [p, q]
	for b: Array in blocks:
		var h: Vector2 = (b[2] as Vector2) + Vector2.ONE * (BODY + 0.3)
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var c: Vector2 = (b[0] as Vector2) + _turn(k * h, float(b[1]))
			var free := true
			for x: Array in blocks:
				if not is_same(x, b) and _inside(x, c, BODY):
					free = false
					break
			if free:
				pts.append(c)
	var g := {0: 0.0}
	var from := {}
	var open := {0: p.distance_to(q)}
	var shut := {}
	while not open.is_empty():
		var i := -1
		for k: int in open:
			if i < 0 or float(open[k]) < float(open[i]):
				i = k
		if i == 1:
			var out := [q]
			while from.has(i) and int(from[i]) != 0:
				i = from[i]
				out.push_front(pts[i])
			return out
		open.erase(i)
		shut[i] = true
		for k in range(1, pts.size()):
			if shut.has(k):
				continue
			var l: float = float(g[i]) + (pts[i] as Vector2).distance_to(pts[k])
			if l < float(g.get(k, INF)) and _clear(blocks, pts[i], pts[k]):
				g[k] = l
				from[k] = i
				open[k] = l + (pts[k] as Vector2).distance_to(q)
	return []


static func _clear(blocks: Array, p: Vector2, q: Vector2) -> bool:
	for b: Array in blocks:
		if _enter(b, p, q) < INF:
			return false
	return true


static func _inside(b: Array, p: Vector2, m: float) -> bool:
	var o := _turn(p - (b[0] as Vector2), -float(b[1]))
	var h: Vector2 = b[2]
	return absf(o.x) < h.x + m and absf(o.y) < h.y + m


## What's walked round: [centre, yaw, half extents] - the buildings' footprints and the ships' hulls.
static func _blocks(lay: Dictionary) -> Array:
	var out := []
	for o: Dictionary in lay.get("props", []):
		var at := Vector2((o["pos"] as Vector3).x, (o["pos"] as Vector3).z)
		var bl: Array = BUILT.get(str(o["kind"]), [])
		for b: Array in bl:
			out.append([at + _turn(b[0], float(o["yaw"])), float(o["yaw"]), b[1]])
	for s: Dictionary in lay.get("ships", []):
		var h := float(s["half"])
		out.append([Vector2((s["pos"] as Vector3).x, (s["pos"] as Vector3).z), float(s["yaw"]), Vector2(h * 0.55, h * 0.95)])
	return out


## The walls' own footprints (pirate_camp_look.gd's pieces): [middle, half extents], in the piece's frame.
const BUILT := {"mast": [[Vector2(0, -2.6), Vector2(24.0, 5.1)], [Vector2(0, 1.6), Vector2(7.2, 3.6)]], "shack": [[Vector2(0, -0.3), Vector2(11.4, 6.0)]],
	"lean_to": [[Vector2(0, -0.6), Vector2(6.3, 3.0)]], "tent": [[Vector2(0, 0.0), Vector2(2.2, 1.6)]], "fire": [[Vector2.ZERO, Vector2(1.0, 1.0)]],
	"barrier": [[Vector2.ZERO, Vector2(1.6, 0.5)]], "generator": [[Vector2.ZERO, Vector2(1.35, 0.7)]]}


## A camp-local flat vector turned as a node's rotation.y turns it.
static func _turn(v: Vector2, yaw: float) -> Vector2:
	var r := Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y)
	return Vector2(r.x, r.z)


## Where p -> q enters the block `b` grown by a body (0..1; INF never, or it starts inside - it walks out freely).
static func _enter(b: Array, p: Vector2, q: Vector2) -> float:
	var o := _turn(p - (b[0] as Vector2), -float(b[1]))
	var d := _turn(q - p, -float(b[1]))
	var h: Vector2 = (b[2] as Vector2) + Vector2.ONE * BODY
	var e := _turn(q - (b[0] as Vector2), -float(b[1]))
	if absf(e.x) < h.x and absf(e.y) < h.y:   # (it ends right by it: only the thing itself is in the way)
		h = b[2]
	if absf(o.x) < h.x and absf(o.y) < h.y:
		h = (b[2] as Vector2)   # (setting out from right by it: the same)
		if absf(o.x) < h.x and absf(o.y) < h.y:
			return INF
	var t0 := 0.0
	var t1 := 1.0
	for k in 2:
		if absf(d[k]) < 1e-6:
			if absf(o[k]) >= h[k]:
				return INF
			continue
		var a := (-h[k] - o[k]) / d[k]
		var c := (h[k] - o[k]) / d[k]
		t0 = maxf(t0, minf(a, c))
		t1 = minf(t1, maxf(a, c))
	return t0 if t0 < t1 else INF
