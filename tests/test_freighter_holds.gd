extends TestCase
## The traders' holds (TraderInteriorLook: _tall_hold, _cargo_hold, _slots; CosmosNpcInterior: the ship's metas): a big
## freighter's hold rising through the decks between its lower deck and its bridge - those decks cut back aft of it -
## its containers' places in columns either side of the arm's aisle, stacked as high as the hatch and the ceiling let
## them, none in the way of anything (walls, racks, stairs, the lift, posts, the hatch's lane, the aisle, each other);
## the ship told where they are ("hold_slots", "hold_aisle") and how many stand in them ("hold_count" - drawn, walked
## round, redrawn when it changes).

const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates"]
const KINDS := ["shuttle", "trader", "freighter", "hauler"]
const T := preload("res://scripts/world/looks/trader_interior_look.gd")


## Every empire's ship of `kind`: [its design, the look's args, its layout].
func _ship(emp: String, kind: String) -> Array:
	var dz := EmpireHulls.design(emp, true, 0, CosmosHull.size_of(kind, emp) * 11.0)
	var door: Dictionary = dz["lay"]["door"]
	var args := [dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]), dz["lay"].get("hatch", {}), dz["lay"].get("ports", [])]
	return [dz, args, T.make(args)]


static func _hold(out: Dictionary) -> Dictionary:
	for h: Dictionary in out.get("holds", []):
		if str(h["room"]) == "Cargo hold":
			return h
	return {}


static func _ov(a: Array, b: Array, m := 0.0) -> bool:
	return float(a[0]) < float(b[2]) + m and float(a[2]) > float(b[0]) - m and float(a[1]) < float(b[3]) + m and float(a[3]) > float(b[1]) - m


## A container's footprint at `p` (x0, z0, x1, z1): its length across the ship.
static func _foot(p: Vector3) -> Array:
	var c := ShipInteriorLook.CONTAINER
	return [p.x - c.z * 0.5, p.z - c.x * 0.5, p.x + c.z * 0.5, p.z + c.x * 0.5]


static func _at(a: Array, z0: float, z: float) -> float:
	return float(a[clampi(int(floor((z - z0) / T.SLICE)), 0, a.size() - 1)])


## Big freighters (three decks or more): the hold up through the decks between to the bridge's floor - 2 or 3 storeys
## where it's 2.4 m on the smaller ones; the decks between cut back aft of it, their stairs and the lift too; every
## deck still reached (a stair to each, the lift through all); the hold's walls and ceiling closed under the skin.
func test_big_freighters_have_tall_holds() -> void:
	var tall := 0
	for emp: String in EMPIRES:
		for kind: String in KINDS:
			var s := _ship(emp, kind)
			var out: Dictionary = s[2]
			var args: Array = s[1]
			var tag := "%s %s" % [emp, kind]
			if not check(not out.is_empty(), tag + ": rooms"):
				continue
			var sill := float(args[3])
			var ds: Array = out["decks"]
			var hold: Array = []
			for r: Array in out["rooms"]:
				if str(r[0]) == "Cargo hold":
					hold = r
			var hmax := 0.0
			if not hold.is_empty():
				for i in (out["ceils"] as Array).size():
					var zm := float(out["z0"]) + (i + 0.5) * T.SLICE
					if zm > float(hold[1]) and zm < float(hold[2]):
						hmax = maxf(hmax, float(out["ceils"][i]) - sill)
			if ds.size() + 1 >= 3 and not hold.is_empty():
				var zt := float((ds[0] as Dictionary).get("tall_to", -INF))
				if not check(zt > float(hold[1]), "%s (%d decks): a tall hold" % [tag, ds.size() + 1]):
					continue
				tall += 1
				check(hmax >= (5.5 if ds.size() + 1 >= 4 else 4.9), "%s (%d decks): the hold %.2f m high (2.4 before)" % [tag, ds.size() + 1, hmax])
				for k in ds.size() - 1:
					var d: Dictionary = ds[k]
					check(float(d["z0"]) >= zt - 0.01, "%s: deck %d not over the tall hold (%.1f < %.1f)" % [tag, k + 1, float(d["z0"]), zt])
				for d: Dictionary in ds:
					var st: Array = d["stair"]
					check(float(st[2]) > zt, "%s: the stair up to %.1f aft of the tall hold" % [tag, float(d["y"])])
				var lf: Array = ds[0]["lift"]
				check(float(lf[2]) > zt and (lf[7] as Array).size() == ds.size() + 1, "%s: the lift aft of it, through every deck" % tag)
				for k in range(1, ds.size()):   # (each stair's foot on the deck under it)
					var st: Array = ds[k]["stair"]
					var under: Dictionary = ds[k - 1]
					check(float(under["z0"]) <= float(st[2]) and float(under["z1"]) >= float(st[3]), "%s: deck %d holds the stair up from it" % [tag, k + 1])
				# (its ceiling under the bridge's floor, or under the skin; its walls inside it)
				var top: Dictionary = ds.back()
				for i in (out["ceils"] as Array).size():
					var zm := float(out["z0"]) + (i + 0.5) * T.SLICE
					if zm < zt and zm > float(hold[1]):
						check(float(out["ceils"][i]) <= float(top["y"]) - T.SLAB + 0.001, "%s: the hold's ceiling under the bridge's floor at %.1f" % [tag, zm])
			elif not hold.is_empty():
				check(hmax <= 2.61, "%s (%d decks): the hold as it was (%.2f m)" % [tag, ds.size() + 1, hmax])
	check(tall >= 14, "the freighters' and haulers' holds tall (%d)" % tall)
	EmpireHulls.finish()
	await tree.process_frame


## The containers' places in every hold that takes them: inside its walls and under its ceiling, apart, clear of the
## racks, the furniture, the stairs, the lift, the posts, the hatch's lane and the aisle; stacked by the rule (a level
## where a container passes the hatch that high and the arm carries it under the ceiling); filled bottom up, nearest
## the hatch first; each reached straight across from the aisle.
func test_container_places_clear() -> void:
	var with := 0
	for emp: String in EMPIRES:
		for kind: String in KINDS:
			var s := _ship(emp, kind)
			var out: Dictionary = s[2]
			var args: Array = s[1]
			var tag := "%s %s" % [emp, kind]
			if out.is_empty():
				continue
			var h := _hold(out)
			if h.is_empty() or (h["slots"] as Array).is_empty():
				continue
			with += 1
			_check_places(tag, out, h, float(args[3]))
			# (a taller hatch - ShipKit's may be: the same places, stacked higher where the ceiling lets them)
			var hc: Array = (out["hatch"] as Array).duplicate()
			hc[3] = float(hc[2]) + 7.0
			var lay := out.duplicate()
			lay["hatch"] = hc
			var p2 := {"room": "Cargo hold", "slots": [], "bays": [], "levels": 0, "count": 0, "aisle": {}, "lane": [], "racks": h["racks"]}
			var hold: Array = (out["rooms"] as Array).filter(func(r): return str(r[0]) == "Cargo hold")[0]
			var zt := float((out["decks"][0] as Dictionary).get("tall_to", -INF)) if not (out["decks"] as Array).is_empty() else -INF
			var zc_end := zt - 0.3 if zt > float(hold[1]) else float(hold[2]) - 4.2
			T._slots(lay, p2, float(hold[1]), zc_end, out["hws"], out["ceils"], out["z0"], float(args[3]), hc, T.values())
			if zt > float(hold[1]):
				check(int(p2["levels"]) >= 2, "%s: a 7 m hatch - stacked (%d levels)" % [tag, int(p2["levels"])])
				_check_places(tag + " (7 m hatch)", out, p2, float(args[3]))
	check(with >= 10, "the big ships' holds take containers (%d)" % with)
	EmpireHulls.finish()
	await tree.process_frame


func _check_places(tag: String, out: Dictionary, h: Dictionary, sill: float) -> void:
	var C := ShipInteriorLook.CONTAINER
	var slots: Array = h["slots"]
	var a: Dictionary = h["aisle"]
	var lane: Array = h["lane"]
	var hh := float(a["hatch_h"])
	var z0 := float(out["z0"])
	check(float(a["x1"]) - float(a["x0"]) >= T.AISLE - 0.001, "%s: the aisle %.2f m wide" % [tag, float(a["x1"]) - float(a["x0"])])
	check(float(lane[3]) - float(lane[1]) >= ShipKit.HATCH_W - 0.01, "%s: the hatch's lane its width" % tag)
	check(absf(float(a["floor"]) - sill) < 0.001 and hh >= T.HATCH_PASS, "%s: the aisle's floor, the hatch passes a container" % tag)
	check(float(a["wall0"]) < float(a["x0"]) and float(a["wall1"]) >= float(a["x1"]), "%s: the aisle between the walls" % tag)
	var hz := float(a["hatch_z"])
	check(hz > float(a["z0"]) and hz < float(a["z1"]), "%s: the hatch along the aisle" % tag)
	var aisle := [float(a["x0"]), float(a["z0"]), float(a["x1"]), float(a["z1"])]
	var stuff: Array = []   # (what stands on the lower deck: the furniture, the racks, the stairs from it, the lift)
	for b: Array in out["blocks"]:
		stuff.append([b[0], b[1], b[2], b[3], "a block"])
	for rk: Array in h["racks"]:
		stuff.append([rk[0], rk[1], rk[2], rk[3], "a rack"])
	for d: Dictionary in out["decks"]:
		var st: Array = d["stair"]
		if absf(float(st[4]) - sill) < 0.1:
			stuff.append([st[0], st[2], st[1], st[3], "the stair"])
		var lf: Array = d["lift"]
		stuff.append([lf[0], lf[2], lf[1], lf[3], "the lift"])
	for q: Array in out["posts"]:
		var at: Vector3 = q[1]
		if absf(at.y - sill) < 0.3:
			stuff.append([at.x - 0.3, at.z - 0.3, at.x + 0.3, at.z + 0.3, "%s's post" % q[0]])
	var lv: Array = []
	var bad := ""
	for i in slots.size():
		var p: Vector3 = slots[i]
		var f := _foot(p)
		var k := roundi((p.y - sill) / T.LEVEL)
		lv.append(k)
		if absf(p.y - (sill + k * T.LEVEL)) > 0.001:
			bad = "slot %d not on a level (%.3f)" % [i, p.y]
		if k * T.LEVEL + T.HATCH_PASS > hh + 0.001:
			bad = "slot %d (level %d) higher than the hatch passes" % [i, k]
		var c := INF
		var w := INF
		var zz := float(f[1]) - 0.05
		while zz <= float(f[3]) + 0.05:
			c = minf(c, _at(out["ceils"], z0, zz))
			w = minf(w, _at(out["hws"], z0, zz))
			zz += 0.25
		if p.y + C.y + T.RIG > c + 0.001:
			bad = "slot %d: no room to carry it in under the ceiling (%.2f > %.2f)" % [i, p.y + C.y + T.RIG, c]
		if float(f[0]) < -w + 0.05 or float(f[2]) > w - 0.05:
			bad = "slot %d through a wall (%s, half width %.2f)" % [i, str(f), w]
		if _ov(f, aisle, -0.001):
			bad = "slot %d in the aisle" % i
		if _ov(f, lane, -0.001):
			bad = "slot %d in the hatch's lane" % i
		if float(f[2]) > float(a["x1"]) and float(f[0]) < float(a["x0"]):
			bad = "slot %d across the aisle" % i
		for b: Array in stuff:
			if _ov(f, b, 0.04):
				bad = "slot %d in %s's way (%s)" % [i, b[4], str(b)]
		for j in range(i + 1, slots.size()):
			var q: Vector3 = slots[j]
			if absf(q.y - p.y) < C.y + 0.04 and _ov(f, _foot(q), 0.04):
				bad = "slots %d and %d overlap" % [i, j]
		if k > 0 and not slots.slice(0, i).any(func(o): return absf(o.x - p.x) < 0.01 and absf(o.z - p.z) < 0.01 and absf(o.y - (p.y - T.LEVEL)) < 0.01):
			bad = "slot %d (level %d) over no slot filled before it" % [i, k]
		# (reached straight across from the aisle: nothing at its height between)
		for j in slots.size():
			var q: Vector3 = slots[j]
			if j != i and absf(q.y - p.y) < 0.01 and absf(q.z - p.z) < C.x and signf(q.x) == signf(p.x) and absf(q.x) < absf(p.x) - 0.01:
				bad = "slot %d behind slot %d from the aisle" % [i, j]
	for i in range(1, lv.size()):
		if int(lv[i]) < int(lv[i - 1]):
			bad = "the order: a lower level after a higher (%d)" % i
	check(bad == "", "%s: %s" % [tag, bad])
	# (the most levels the rule allows at each place: a level more would break it)
	for b: Vector3 in h["bays"]:
		var n := slots.filter(func(o): return absf(o.x - b.x) < 0.01 and absf(o.z - b.z) < 0.01).size()
		var c := INF
		var zz := b.z - C.x * 0.5 - 0.05
		while zz <= b.z + C.x * 0.5 + 0.05:
			c = minf(c, _at(out["ceils"], z0, zz))
			zz += 0.25
		check(n * T.LEVEL + T.HATCH_PASS > hh + 0.001 or sill + n * T.LEVEL + C.y + T.RIG > c + 0.001, "%s: the stack at %s as high as it may be (%d)" % [tag, str(b), n])


## A stand-in for a trader (CosmosNpcShip): its ramp up.
static func _stand_in() -> Node3D:
	var g := GDScript.new()
	g.source_code = "extends Node3D\nvar _ramp_k := 0.0\n"
	g.reload()
	var n := Node3D.new()
	n.set_script(g)
	return n


## The interior on a ship: its metas (hold_slots, hold_aisle, hold_count), its containers drawn as many as the count -
## redrawn when the arm changes it; the walker kept out of the ones standing on the floor.
func test_the_ship_told_and_drawn() -> void:
	var s := _ship("athens", "freighter")
	var args: Array = s[1]
	var out: Dictionary = s[2]
	var ship := _stand_in()
	tree.root.add_child(ship)
	var inn := CosmosNpcInterior.new()
	inn.ship = ship
	inn.emp = "athens"
	inn.sill = float(args[3])
	inn.z_aft = float(args[4])
	inn.ramp_hw = float(args[5])
	inn.process_mode = Node.PROCESS_MODE_DISABLED
	ship.add_child(inn)
	inn.set("_out", out)
	inn.call("_finish")
	var slots: Array = ship.get_meta("hold_slots", [])
	var a: Dictionary = ship.get_meta("hold_aisle", {})
	var h := _hold(out)
	check(slots.size() > 10 and slots == h["slots"], "the places on the ship (%d)" % slots.size())
	for key in ["x", "x0", "x1", "z0", "z1", "floor", "ceiling", "hatch_z", "hatch_h", "wall0", "wall1"]:
		check(a.has(key), "the aisle's %s" % key)
	var n := int(ship.get_meta("hold_count", -1))
	check_eq(n, int(h["count"]), "its containers: the hold's own share")
	check_eq(load("res://scripts/world/looks/container_look.gd").drawn(inn, "HoldContainers"), n, "the containers drawn (HoldContainers0..2, a paint each): as many as it holds")
	var p0: Vector3 = slots[0]
	var q := inn.confine(Vector3(p0.x, inn.sill, p0.z), 0.4)
	check(not _ov([q.x, q.z, q.x, q.z], _foot(p0), -0.3), "the walker round a container, not through it (%s)" % str(q))
	ship.set_meta("hold_count", 0)   # (the arm took them all out)
	inn.hold_changed()
	check_eq(load("res://scripts/world/looks/container_look.gd").drawn(inn, "HoldContainers"), 0, "taken out: none drawn")
	q = inn.confine(Vector3(p0.x, inn.sill, p0.z), 0.4)
	check(q.distance_to(Vector3(p0.x, inn.sill, p0.z)) < 0.01, "an empty place walked into")
	ship.set_meta("hold_count", 3)
	inn.hold_changed()
	check_eq(load("res://scripts/world/looks/container_look.gd").drawn(inn, "HoldContainers"), 3, "three set down: three drawn")
	ship.set_meta("hold_count", 9999)
	inn.hold_changed()
	check_eq(load("res://scripts/world/looks/container_look.gd").drawn(inn, "HoldContainers"), slots.size(), "never more than its places")
	check(not ship.has_meta("container_drop"), "no old drop spot")
	# (a small trader: no places - none to load)
	var s2 := _ship("athens", "trader")
	var ship2 := _stand_in()
	tree.root.add_child(ship2)
	var inn2 := CosmosNpcInterior.new()
	inn2.ship = ship2
	inn2.emp = "athens"
	inn2.sill = float(s2[1][3])
	inn2.z_aft = float(s2[1][4])
	inn2.process_mode = Node.PROCESS_MODE_DISABLED
	ship2.add_child(inn2)
	inn2.set("_out", s2[2])
	inn2.call("_finish")
	check((ship2.get_meta("hold_slots", [0]) as Array).size() == _hold(s2[2])["slots"].size() and int(ship2.get_meta("hold_count", -1)) <= (ship2.get_meta("hold_slots", []) as Array).size(), "a small trader's places and count told")
	ship.queue_free()
	ship2.queue_free()
	EmpireHulls.finish()
	await tree.process_frame
