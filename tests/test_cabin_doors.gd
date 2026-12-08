extends TestCase
## The crew rooms' doors (scripts/world/space/cabin_doors.gd: a child "CabinDoors" of a ship's insides) and the corridors
## two people pass in side by side: every cabin's doorway and every partition's into the crew's quarters has a door, on
## every empire's ships from the patrol craft to the hauler and on your Atrapos; shut, it holds the walker back; it opens
## as he comes up to it and lets him through; the crew walking to their bunks find their doors open before them; the
## quarters' corridor and the ways past the stair and the lift 2 m clear at the least.

const DOORS := preload("res://scripts/world/space/cabin_doors.gd")
const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates", ""]
const KINDS := ["patrol", "shuttle", "trader", "freighter", "hauler"]
const WIDE := 2.0      # m: two abreast
const M := 0.45        # the walker's margin (CosmosWalker's confine)
const DT := 1.0 / 60.0


static func _kinds(emp: String) -> Array:
	return ["pirate", "trader"] if emp == "pirates" else KINDS


## A design's rooms as an NPC ship's insides would have them (TraderInteriorLook.make) - {} none.
static func _out(emp: String, kind: String) -> Dictionary:
	var big: bool = CosmosHull.DESIGN.get(kind, kind) in EmpireHulls.BIG_KINDS
	var dz := EmpireHulls.design(emp, big, 0, CosmosHull.size_of(kind, emp) * 11.0)
	var door: Dictionary = dz["lay"]["door"]
	if door.is_empty():
		return {}
	var out := TraderInteriorLook.make([dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]), dz["lay"].get("hatch", {}), dz["lay"].get("ports", [])])
	if not out.is_empty():
		out["_door"] = door
	return out


## Its insides (CosmosNpcInterior) laid out from `out` as _finish lays them - no ship, no meshes - its doors made.
static func _inn(out: Dictionary) -> CosmosNpcInterior:
	var inn := CosmosNpcInterior.new()
	inn._out = out
	inn.set_meta("up", out.get("up", {}))
	inn.set_meta("decks", out.get("decks", []))
	inn.set_meta("posts", out.get("posts", []))
	for k in ["z_fore", "z0", "hws", "ceils", "walls", "rooms", "blocks"]:
		inn.set(k, out[k])
	var door: Dictionary = out["_door"]
	inn.sill = float(door["sill"])
	inn.z_aft = float(door["z"])
	inn.ramp_hw = float(door["hw"])
	inn.built = true
	inn.ok = true
	DOORS.tick(inn, 0.0)
	return inn


## The walker from `a` toward `b` (a short step a frame through the insides' confine), the doors opening before him
## (`open`) or not - where he gets to.
static func _walk(inn: Node3D, a: Vector3, b: Vector3, open: bool) -> Vector3:
	var doors := inn.get_node("CabinDoors")
	var p := a
	for i in 240:
		if open:
			doors.call("step", DT, [p])
		p = inn.call("confine", p + (b - p).limit_length(0.06), M)
	return p


## Each of `inn`'s doors: shut, the walker held on his side of it; coming up to it, it opens and he's through.
func _through(inn: Node3D, tag: String) -> void:
	var doors := inn.get_node("CabinDoors")
	for d: Dictionary in doors.get("doors"):
		var n: int = d["n"]
		var a := 2 - n
		var mid := (float(d["a0"]) + float(d["a1"])) * 0.5
		var s := signf(float(d["c"])) if n == 0 else 1.0   # (a cabin's: from the corridor out into it)
		var c := float(d["c"])
		var from := Vector3.ZERO
		from[a] = mid
		from[n] = c - s * 0.8
		from.y = float(d["y"])
		var to := from
		to[n] = c + s * 0.8
		d["k"] = 0.0
		var p := _walk(inn, from, to, false)
		check(signf(p[n] - c) == -s, "%s: a shut door holds you back (%s - at %.2f, the door at %.2f)" % [tag, "cabin" if d["slide"] else "partition", p[n], c])
		d["k"] = 1.0   # (open all along: is there room in there for you at all - a bunk filling a shallow cabin, not)
		var room := _walk(inn, from, to, false)
		d["k"] = 0.0
		p = _walk(inn, from, to, true)
		check(float(d["k"]) >= DOORS.PASS, "%s: it opens before you (%.2f open)" % [tag, float(d["k"])])
		if signf(room[n] - c) == s and absf(room[n] - c) > 0.3:
			check(signf(p[n] - c) == s and absf(p[n] - c) > 0.3, "%s: you're through (at %.2f past %.2f)" % [tag, p[n], c])
		else:
			print("  %s: a cabin its bunk fills (no floor for you beside it): %.2f" % [tag, room[n]])
		for i in 120:   # (you gone: it shuts behind you)
			doors.call("step", DT, [])
		check(float(d["k"]) < 0.01, "%s: shut again behind you" % tag)


## A crewman walking each bunk's way in (its post's points, from the corridor - ShipCrew's): every door he passes open
## before he's in its doorway.
func _crew_ways(inn: Node3D, posts: Array, tag: String) -> void:
	var doors := inn.get_node("CabinDoors")
	var n_beds := 0
	for q: Array in posts:
		if str(q[0]) != "bed" or q.size() < 5:
			continue
		n_beds += 1
		var pts: Array = (q[4] as Array).duplicate()
		pts.append(Vector3(float(q[1].x), float(pts.back().y), float(q[1].z)))
		for d: Dictionary in doors.get("doors"):
			d["k"] = 0.0
			doors.call("_pose", d)
		var p: Vector3 = pts.pop_front()
		var ok := true
		var crossed := 0
		var guard := 0
		while not pts.is_empty() and guard < 4000:
			guard += 1
			var to: Vector3 = pts[0]
			var st := Vector3(to.x - p.x, 0, to.z - p.z)
			if st.length() < 0.02:
				pts.pop_front()
				continue
			p += st.limit_length(1.35 * DT)
			doors.call("step", DT, [["crew", 1, p]])
			for d: Dictionary in doors.get("doors"):
				var nn: int = d["n"]
				var a := 2 - nn
				if absf(p[nn] - float(d["c"])) < float(d["t"]) + 0.2 and p[a] > float(d["a0"]) and p[a] < float(d["a1"]) and absf(p.y - float(d["y"])) < 1.0:
					crossed += 1
					if float(d["k"]) < DOORS.PASS:
						ok = false
		check(ok and crossed > 0, "%s: a crewman's way to his bunk through its door, open before him (%d steps in doorways)" % [tag, crossed])
	check(n_beds > 0 or posts.is_empty() or not posts.any(func(q): return str(q[0]) == "bed"), "%s: bunks" % tag)


# --- Every doorway into a crew room has its door ---------------------------------------------------------------------

func test_every_crew_doorway_has_a_door() -> void:
	var total := {}
	for emp: String in EMPIRES:
		for kind: String in _kinds(emp):
			var out := _out(emp, kind)
			if out.is_empty():
				continue
			var tag := "%s %s" % [emp if emp != "" else "plain", kind]
			var inn := _inn(out)
			var doors: Array = inn.get_node("CabinDoors").get("doors")
			var cabins: Array = out["cabins"]
			var slides := doors.filter(func(d): return d["slide"])
			check_eq(slides.size(), cabins.size(), "%s: a door to every cabin" % tag)
			for c: Array in cabins:
				var dz := float(c[4]) - 0.25 - TraderInteriorLook.CABIN_DOOR
				var has := slides.any(func(d): return absf((float(d["a0"]) + float(d["a1"])) * 0.5 - dz) < 0.01 and absf(absf(float(d["c"])) - (minf(absf(float(c[1])), absf(float(c[3]))) + 0.06)) < 0.05 and absf(float(d["y"]) - inn.deck_y(int(c[5]))) < 0.01)
				check(has, "%s: the %s's cabin's door in its doorway" % [tag, c[0]])
				check(absf(float(c[1]) - float(c[3])) >= 1.29, "%s: a cabin deep enough beside the corridor (%.2f)" % [tag, absf(float(c[1]) - float(c[3]))])
			var levels: Array = [[out["walls"], out["rooms"]]]
			for d: Dictionary in out["decks"]:
				levels.append([d["walls"], d["rooms"]])
			for k in levels.size():
				for wz: float in levels[k][0]:
					var crew: bool = (levels[k][1] as Array).any(func(r): return str(r[0]) == "Crew quarters" and (absf(float(r[1]) - wz) < 0.05 or absf(float(r[2]) - wz) < 0.05))
					if crew:
						check(doors.any(func(d): return not d["slide"] and absf(float(d["c"]) - wz) < 0.01 and absf(float(d["y"]) - inn.deck_y(k)) < 0.01), "%s: the crew's quarters' doorway at %.1f (deck %d) has its door" % [tag, wz, k + 1])
			for d: Dictionary in doors:
				check((d["nodes"] as Array).size() == (1 if d["slide"] else 2) and (d["nodes"][0] as MeshInstance3D).mesh != null, "%s: its leaves" % tag)
			total[kind] = int(total.get(kind, 0)) + doors.size()
			inn.free()
	print("  doors by kind (all empires): %s" % str(total))


func test_atrapos_cabins_have_doors() -> void:
	var inn := CosmosShipInterior.new()
	inn.built = true
	DOORS.tick(inn, 0.0)
	var doors: Array = inn.get_node("CabinDoors").get("doors")
	check_eq(doors.size(), ShipInteriorLook.CABINS.size(), "a door to every cabin - yours and your crew's")
	_through(inn, "Atrapos")
	_crew_ways(inn, ShipInteriorLook.CREW_POSTS, "Atrapos")
	inn.free()


# --- Shut it holds you; it opens before you, the crew -----------------------------------------------------------------

func test_doors_hold_then_let_through_small_ships() -> void:
	for e: Array in [["sparta", "shuttle"], ["ionia", "shuttle"], ["cyclades", "shuttle"], ["athens", "patrol"], ["", "patrol"]]:
		var out := _out(e[0], e[1])
		if out.is_empty():
			continue
		var inn := _inn(out)
		_through(inn, "%s %s" % e)
		_crew_ways(inn, out["posts"], "%s %s" % e)
		inn.free()


func test_doors_hold_then_let_through_big_ships() -> void:
	for e: Array in [["minoa", "trader"], ["mycenae", "trader"], ["cyclades", "trader"], ["pirates", "trader"], ["ionia", "freighter"], ["athens", "hauler"]]:
		var out := _out(e[0], e[1])
		if out.is_empty():
			continue
		var inn := _inn(out)
		_through(inn, "%s %s" % e)
		_crew_ways(inn, out["posts"], "%s %s" % e)
		inn.free()


## Made again with its insides: their layout another (their plan) - the doors made anew for it.
func test_doors_follow_the_layout() -> void:
	var out := _out("athens", "trader")
	var inn := _inn(out)
	var d0 := inn.get_node("CabinDoors")
	DOORS.tick(inn, DT)
	check(inn.get_node("CabinDoors") == d0, "kept while the insides are the same")
	inn.set_meta("plan", "another")
	DOORS.tick(inn, DT)
	var d1 := inn.get_node_or_null("CabinDoors")
	check(d1 != null and d1 != d0 and str(d1.get_meta("plan")).ends_with("another"), "made anew for new insides")
	check(not inn.call("_crewed"), "not taken for someone aboard (the insides still made again when they change)")
	inn.free()


# --- Corridors: two abreast --------------------------------------------------------------------------------------------

## What's in the way on deck `k` of `out` ([x0, z0, x1, z1]): its furniture and walls (blocks), the lift's shaft, the stair's
## well over it and the stair up from it.
static func _obstacles(out: Dictionary, k: int) -> Array:
	var ds: Array = out.get("decks", [])
	var obs: Array = (out["blocks"] if k == 0 else ds[k - 1]["blocks"]).duplicate()
	if not ds.is_empty():
		var lf: Array = ds[0]["lift"]
		obs.append([lf[0], lf[2], lf[1], lf[3]])
		if k >= 1:
			var st: Array = ds[k - 1]["stair"]
			obs.append([float(st[0]) - 0.03, st[2], st[1], st[3]])
		if k < ds.size():
			var nx: Array = ds[k]["stair"]
			obs.append([float(nx[0]) - 0.03, nx[2], nx[1], nx[3]])
	return obs


## The clear way across deck `k` at `z` through x `x`: from what's in the way on one side to what's on the other (the
## walls of the hull at the most) - 0 if `x` is in something.
static func _span(obs: Array, hw: float, z: float, x := 0.0) -> float:
	var lo := -hw
	var hi := hw
	for b in obs:
		if z <= float(b[1]) or z >= float(b[3]):
			continue
		if float(b[2]) <= x:
			lo = maxf(lo, float(b[2]))
		elif float(b[0]) >= x:
			hi = minf(hi, float(b[0]))
		else:
			return 0.0
	return hi - lo


## Every ship's quarters' corridor (between its cabins - less their doorways' frames, 0.03 m proud of the walls) and the
## ways past its stair and its lift: 2 m clear at the least.
func test_corridors_two_abreast() -> void:
	var narrow := INF
	for emp: String in EMPIRES:
		for kind: String in _kinds(emp):
			var out := _out(emp, kind)
			if out.is_empty():
				continue
			var tag := "%s %s" % [emp if emp != "" else "plain", kind]
			var ds: Array = out["decks"]
			var hw_at := func(k: int, z: float) -> float:
				var hws: Array = out["hws"] if k == 0 else ds[k - 1]["hws"]
				var z0: float = out["z0"] if k == 0 else ds[k - 1]["z0"]
				return float(hws[clampi(int(floor(z - z0)), 0, hws.size() - 1)])
			var hall := INF
			for c: Array in out["cabins"]:
				var k := int(c[5])
				var obs := _obstacles(out, k)
				var z := float(c[2]) + 0.2
				while z < float(c[4]) - 0.2:
					hall = minf(hall, _span(obs, hw_at.call(k, z), z) - 0.06)
					z += 0.25
			if hall < INF:
				check(hall >= WIDE, "%s: its quarters' corridor two abreast (%.2f m clear)" % [tag, hall])
				narrow = minf(narrow, hall)
			var way := INF
			for k in ds.size():
				for kk in [k, k + 1]:
					var obs := _obstacles(out, kk)
					for r: Array in [[ds[k]["stair"][2], ds[k]["stair"][3]], [ds[0]["lift"][2], ds[0]["lift"][3]]]:
						var z := float(r[0]) + 0.1
						while z < float(r[1]) - 0.1:
							way = minf(way, _span(obs, hw_at.call(kk, z), z))
							z += 0.25
			if way < INF:
				check(way >= WIDE, "%s: the way past its stair and its lift two abreast (%.2f m)" % [tag, way])
	print("  the narrowest quarters' corridor: %.2f m" % narrow)


## Your Atrapos's quarters' corridor: 2 m clear between its cabins' walls (less their doorways' frames - 0.18 m posts on
## 0.12 m walls) from the bridge to the lounge; nothing in it.
func test_atrapos_corridor_two_abreast() -> void:
	var obs: Array = (ShipInteriorLook.BLOCKS + ShipInteriorLook.cabin_walls()).filter(func(b): return int(b[4]) == 1)
	var hall := INF
	var z := -8.8
	while z < 1.8:
		hall = minf(hall, _span(obs, 9.0, z) - 0.06)
		z += 0.25
	check(hall >= WIDE, "its quarters' corridor two abreast (%.2f m clear)" % hall)
	print("  the Atrapos's quarters' corridor: %.2f m" % hall)
