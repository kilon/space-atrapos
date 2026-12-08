extends Node
## A station port's boxes carried by hand (a child "BoxCarriers" of its CosmosHangar - of): the cargo too little for a
## container (ShipInteriorLook.split - the port's: hangar_loader.gd's) goes in boxes, and its dock hands (the port's
## "carrier" people) carry them, one a trip, between the port's warehouse (warehouse.gd: in through its doorway, out of
## sight) and a ship's stern ramp - up it and in through its door when loading, out and down when unloading. A box is
## always somewhere: in the warehouse, in a hand's arms, in a ship past its door - never left on the open deck, never
## popped in or out in view (a hand vanishes only inside: the warehouse past its doors, the ship past its door).
## Whose: your ship while you're docked (each change of the hold's count, its remainder in boxes - Cosmos._cargo_units)
## and each trader down its lift (its visit's manifest - Galaxy.plan_load: the boxes of what it unloads carried off, of
## what it loads carried on; a few each way at the most). A trader stays down while a hand's on its ramp or aboard
## (its meta "loading" - CosmosNpcShip waits). Without a warehouse (none yet): the port's stores (its room past the
## concourse) instead.
## A hand's trip in its person's Dictionary (CosmosHangar.people - "bh": phase, job, t...; "by_hand": the port's own
## wander left off), walked by CosmosHangar._step along its "path" (this sets the path, its height on a ramp, the clips).
## No class name (the live-code rule): load("res://scripts/world/station/box_carriers.gd").of(hangar).

const SELF := "res://scripts/world/station/box_carriers.gd"
const WAREHOUSE := "res://scripts/world/station/warehouse.gd"
const WH_LOOK := "res://scripts/world/looks/warehouse_look.gd"
const POLL := 0.5             # s between looks at the holds and the ships down
const NPC_MAX := 3            # boxes each way for a trader down its lift, at the most
const YOURS_MAX := 10         # boxes waiting for your ship, at the most
const IN_STORE := 2.5         # s a hand's inside the warehouse (a box taken off its shelf, or put on it)
const IN_SHIP := 3.0          # s inside a ship (a box set down in its hold, or picked up)
const OUT := 1.4              # m out from a ramp's foot where a hand lines up to climb it
const DEEP := 2.2             # m in past a ship's door where it goes out of sight
const SIDE := 1.7             # the warehouse's doorway: the hands' way through (its lanes' widths out: by its jamb, clear of the loaders')

var _jobs: Array = []         # boxes to carry: {ship, dir ("in": aboard, "out": ashore)}
var _units := -1              # your hold's count, last looked at
var _served := {}             # traders whose visit's boxes were given out (instance id -> true)
var _poll := 0.0


## The port `hangar`'s hands (made if missing).
static func of(hangar: Node3D) -> Node:
	var n := hangar.get_node_or_null("BoxCarriers")
	if n == null:
		n = (load(SELF) as GDScript).new()
		n.name = "BoxCarriers"
		hangar.add_child(n)
	return n


func _process(delta: float) -> void:
	var h := get_parent() as Node3D
	if h == null or not bool(h.get("built")):
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		_watch_yours(h)
		_watch_traders(h)
	var k := 0
	for p: Dictionary in h.get("people"):
		if str(p.get("role", "")) == "carrier":
			_hand(h, p, k, delta)
			k += 1


## Boxes waiting (tests).
func pending() -> int:
	return _jobs.size()


## `n` boxes for `ship`, aboard (`dir` "in") or ashore ("out") - the hook for tests and what isn't in a hold's count.
func carry(ship: Node3D, dir: String, n: int) -> void:
	for i in n:
		_jobs.append({"ship": ship, "dir": dir})


# --- What's to carry -------------------------------------------------------------------------------

## Your ship, docked here: its hold's count watched - each change's remainder (past the containers) in boxes.
func _watch_yours(h: Node3D) -> void:
	var c: Node = get_meta("cosmos") if has_meta("cosmos") else (get_tree().current_scene if is_inside_tree() else null)
	if c == null or not c.has_method("_cargo_units") or not bool(c.get("docked")) or c.get("hangar") != h:
		_units = -1
		return
	var u := int(c.call("_cargo_units"))
	if _units < 0:
		_units = u
		return
	var d := u - _units
	_units = u
	if d == 0:
		return
	var ship: Node3D = c.get("ship")
	var n := mini(int(ShipInteriorLook.split(absi(d))[1]), YOURS_MAX - _jobs.filter(func(j): return j["ship"] == ship).size())
	carry(ship, "in" if d > 0 else "out", maxi(n, 0))


## The traders down this port's lifts: each visit's manifest (Galaxy.plan_load) - the boxes of what it unloads ashore
## first, then those of what it loads aboard.
func _watch_traders(h: Node3D) -> void:
	var st: CosmosStation = h.get("station")
	if st == null:
		return
	var down := {}
	for pd: Dictionary in st.pads:
		if int(pd.get("platform", -1)) != int(h.get("platform")):
			continue
		var o: Variant = pd.get("owner")
		if not (o is CosmosNpcShip) or not is_instance_valid(o):
			continue
		var s := o as CosmosNpcShip
		if float(s._down) < Cosmos.LIFT_DEPTH * 0.95 or int(s._pad_phase) != 3 or s.ramp_info().is_empty():
			continue
		var id := s.get_instance_id()
		down[id] = true
		if _served.has(id) or s.rec_id == "" or s.leaving_soon():
			continue
		_served[id] = true
		var plan: Dictionary = Galaxy.plan_load(s.rec_id)
		for e: Array in [["unload", "out"], ["load", "in"]]:
			var n := 0
			for g in (plan.get(e[0], {}) as Dictionary):
				n += int(ShipInteriorLook.split(int(plan[e[0]][g]))[1])
			carry(s, e[1], mini(n, NPC_MAX))
	for id in _served.keys():   # (gone up: its next visit its own)
		if not down.has(id):
			_served.erase(id)


# --- Where: the warehouse, a ship's ramp -----------------------------------------------------------

## The warehouse's way in for the hands: {out (on its apron, before its doorway), in (inside, past its doors), node
## (its warehouse - null: the stores instead)} (the port's frame).
func _store(h: Node3D) -> Dictionary:
	var wh: Node3D = h.get_node_or_null("Warehouse") as Node3D
	if (wh == null or wh.is_queued_for_deletion()) and ResourceLoader.exists(WAREHOUSE):
		wh = (load(WAREHOUSE) as GDScript).call("of", h)
	if wh and wh.has_method("door_out"):
		return {"out": wh.call("door_out", SIDE), "in": wh.call("door_in", SIDE), "node": wh}
	var best: Dictionary = {}
	for r: Dictionary in h.get("rooms"):   # (the stores: through its door off the concourse)
		if str(r["kind"]) == "stores" and (best.is_empty() or absf(float(r["door"].z)) < absf(float(best["door"].z))):
			best = r
	if best.is_empty():
		return {}
	var d: Vector3 = best["door"]
	return {"out": d - Vector3(2.0, 0, 0), "in": d + Vector3(5.0, 0, 0), "node": null}


## Where a hand waits for its next box: by the warehouse, off its apron (the `k`th).
func _idle_at(h: Node3D, k: int) -> Vector3:
	var s := _store(h)
	if s.is_empty():
		return Vector3.ZERO
	var wh: Node3D = s["node"]
	if wh and wh.has_method("to_port"):
		var WL := load(WH_LOOK) as GDScript
		return wh.call("to_port", Vector3(float(WL.get("DOOR_W")) * 0.5 + 3.0 + k * 1.4, 0, -float(WL.get("DEEP")) * 0.5 - 2.5))
	return (s["out"] as Vector3) + Vector3(-1.5, 0, 1.5 + k * 1.4)


## A ship's ramp, down (the port's frame): {approach (on the deck, before its foot), foot, top (at its door's sill),
## inside (past its door, out of sight)} - {} its ramp not down (or no ship).
static func ramp_of(h: Node3D, ship: Node3D) -> Dictionary:
	if ship == null or not is_instance_valid(ship) or not ship.is_inside_tree():
		return {}
	var foot := Vector3.ZERO
	var top := Vector3.ZERO
	var inside := Vector3.ZERO
	if ship is CosmosNpcShip:
		var d: Dictionary = (ship as CosmosNpcShip).ramp_info()
		if d.is_empty() or float(ship.get("_ramp_k")) < 0.99:
			return {}
		foot = h.to_local(ship.to_global(d["foot"]))
		top = h.to_local(ship.to_global(Vector3(0, float(d["sill"]), float(d["z"]))))
		inside = h.to_local(ship.to_global(Vector3(0, float(d["sill"]), float(d["z"]) - DEEP)))
	else:
		var inn: Node3D = ship.get("interior")
		if inn == null or not bool(inn.get("ramp_down")) or float(inn.get("ramp_t")) < 0.98:
			return {}
		# (the ramp's lay by its hull: the Atrapos's rooms, or a fitted hull's door - ship space)
		var g: Array = ship.call("ramp_geom") if ship.has_method("ramp_geom") else [float(CosmosShipInterior.RAMP[1]), CosmosShipInterior.FLOOR]
		var sp: Node3D = ship if ship.has_method("fitted") and bool(ship.call("fitted")) else inn
		var rz := float(g[0])
		var fl := float(g[1])
		foot = h.to_local(inn.to_global(Vector3(0, float(inn.get("ramp_end_y")), float(inn.call("foot_z")))))
		top = h.to_local(sp.to_global(Vector3(0, fl, rz)))
		inside = h.to_local(sp.to_global(Vector3(0, fl, rz - DEEP)))
	var out := Vector3(foot.x - top.x, 0, foot.z - top.z)
	if out.length() < 0.1:
		return {}
	out = out.normalized()
	return {"approach": Vector3(foot.x, 0, foot.z) + out * OUT, "foot": foot, "top": top, "inside": inside}


## The height of the floor under port-local `p` on the way up ramp `r` (ramp_of's): the hall's deck off it, its slope
## on it, its door's sill past its top.
static func ramp_y(r: Dictionary, p: Vector3) -> float:
	var foot: Vector3 = r["foot"]
	var top: Vector3 = r["top"]
	var u := Vector2(top.x - foot.x, top.z - foot.z)
	var len := u.length()
	var a := Vector2(p.x - foot.x, p.z - foot.z).dot(u / len)
	if a <= 0.0:
		return lerpf(foot.y, 0.0, clampf(-a / OUT, 0.0, 1.0))
	if a < len:
		return lerpf(foot.y, top.y, a / len)
	return top.y


# --- A hand's trips ---------------------------------------------------------------------------------

## (Each frame) Hand `p` (the `k`th): its trip along - phases: idle; to_store, enter, in_store, leave (the warehouse);
## to_foot, up, in_ship, down (the ship). Its box in its arms from where it took it up to where it set it down.
func _hand(h: Node3D, p: Dictionary, k: int, delta: float) -> void:
	var n: Node3D = p["node"]
	if p.get("leaving", false):   # (off home: its box, if it held one, with it - its trip given back if not begun)
		if p.has("bh"):
			var bh0: Dictionary = p["bh"]
			if bh0.has("job") and not bool(bh0.get("laden", false)) and str(bh0["phase"]) in ["to_store", "to_foot"]:
				_jobs.push_front(bh0["job"])
			_show(p, true)
			n.position.y = 0.0
			p.erase("bh")
		return
	if not p.get("by_hand", false):
		p["by_hand"] = true
		p["bh"] = {"phase": "idle", "laden": false}
		_laden(p, false)
		p["path"] = h.call("_way", n.position, _idle_at(h, k))
		return
	if not p.has("bh"):
		p["bh"] = {"phase": "idle", "laden": false}
	if p["talking"]:
		return
	var bh: Dictionary = p["bh"]
	var path: Array = p["path"]
	var job: Dictionary = bh.get("job", {})
	var ship: Node3D = job.get("ship") as Node3D if job.get("ship") != null and is_instance_valid(job.get("ship")) else null
	var ph := str(bh["phase"])
	if ph in ["up", "in_ship", "down"] and ship is CosmosNpcShip:
		ship.set_meta("loading", true)   # (a hand on its ramp or aboard: it waits)
	match ph:
		"idle":
			if not path.is_empty():
				return
			var j := _next_job()
			if j.is_empty():
				if n.position.distance_to(_idle_at(h, k)) > 3.0:
					p["path"] = h.call("_way", n.position, _idle_at(h, k))
				return
			bh["job"] = j
			bh["laden"] = false
			if str(j["dir"]) == "in":   # (a box from the warehouse, aboard)
				_to_store(h, p, true)
			else:   # (to the ship for one)
				_to_ship(h, p)
		"to_store":
			var s := _store(h)
			if s.is_empty():
				return
			if n.position.distance_to(s["out"]) < 12.0 and s["node"]:
				(s["node"] as Node).call("want_open")
			if path.is_empty():
				if s["node"] == null or bool((s["node"] as Node).call("is_open")):
					p["path"] = [s["in"]]
					bh["phase"] = "enter"
		"enter":
			var s := _store(h)
			if s.get("node"):
				(s["node"] as Node).call("want_open")
			if path.is_empty():   # (inside, past its doors: out of sight)
				_show(p, false)
				bh["phase"] = "in_store"
				bh["t"] = IN_STORE
		"in_store":
			bh["t"] = float(bh["t"]) - delta
			var s := _store(h)
			if s.get("node"):
				(s["node"] as Node).call("want_open")
			if float(bh["t"]) > 0.0 or (s.get("node") and not bool((s["node"] as Node).call("is_open"))):
				return
			_laden(p, bool(bh.get("take", false)))
			bh["laden"] = bool(bh.get("take", false))
			_show(p, true)
			p["path"] = [s["out"]]
			bh["phase"] = "leave"
		"leave":
			var s := _store(h)
			if s.get("node"):
				(s["node"] as Node).call("want_open")
			if not path.is_empty():
				return
			if bool(bh["laden"]):   # (a box for a ship: to its ramp - or, the ship gone, back in with it)
				if ramp_of(h, ship).is_empty():
					_to_store(h, p, false)
				else:
					_to_ship(h, p)
			else:
				bh.erase("job")
				bh["phase"] = "idle"
		"to_foot":
			var r := ramp_of(h, ship)
			if r.is_empty() or (ship is CosmosNpcShip and (ship as CosmosNpcShip).leaving_soon()):
				if bool(bh["laden"]):
					_to_store(h, p, false)   # (its ship gone: the box back to the warehouse)
				else:
					bh.erase("job")
					bh["phase"] = "idle"
				return
			if path.is_empty():
				bh["ramp"] = r
				p["path"] = [r["foot"], r["top"], r["inside"]]
				bh["phase"] = "up"
		"up":
			n.position.y = ramp_y(bh["ramp"], n.position)
			if ramp_of(h, ship).is_empty():
				_ashore(h, p)
				return
			if path.is_empty():   # (in past its door: out of sight)
				_show(p, false)
				bh["phase"] = "in_ship"
				bh["t"] = IN_SHIP
		"in_ship":
			bh["t"] = float(bh["t"]) - delta
			if ramp_of(h, ship).is_empty():   # (its ramp up with the hand aboard: it's off by the warehouse later)
				_ashore(h, p)
				return
			if float(bh["t"]) > 0.0:
				return
			var take := str(job.get("dir", "")) == "out"
			_laden(p, take)
			bh["laden"] = take
			_show(p, true)
			var r: Dictionary = bh["ramp"]
			p["path"] = [r["top"], r["foot"], r["approach"]]
			bh["phase"] = "down"
		"down":
			n.position.y = ramp_y(bh["ramp"], n.position)
			if not path.is_empty():
				return
			n.position.y = 0.0
			if bool(bh["laden"]):   # (a box off the ship: to the warehouse with it)
				_to_store(h, p, false)
			else:
				bh.erase("job")
				bh["phase"] = "idle"


## The next box to carry whose ship is ready for it (its ramp down, not about to leave) - {} none; those of ships gone
## dropped.
func _next_job() -> Dictionary:
	var h := get_parent() as Node3D
	for j: Dictionary in _jobs.duplicate():
		var s: Variant = j["ship"]
		if s == null or not is_instance_valid(s):
			_jobs.erase(j)
			continue
		if ramp_of(h, s).is_empty() or (s is CosmosNpcShip and (s as CosmosNpcShip).leaving_soon()):
			continue
		_jobs.erase(j)
		return j
	return {}


## Off to the warehouse: to take a box out (`take`) or put one away.
func _to_store(h: Node3D, p: Dictionary, take: bool) -> void:
	var s := _store(h)
	var bh: Dictionary = p["bh"]
	bh["take"] = take
	bh["phase"] = "to_store"
	p["path"] = h.call("_way", (p["node"] as Node3D).position, s["out"]) if not s.is_empty() else []


## Off to its job's ship, to the foot of its ramp.
func _to_ship(h: Node3D, p: Dictionary) -> void:
	var bh: Dictionary = p["bh"]
	var r := ramp_of(h, bh["job"].get("ship"))
	bh["phase"] = "to_foot"
	p["path"] = h.call("_way", (p["node"] as Node3D).position, r["approach"]) if not r.is_empty() else []


## Its ship's ramp up while it was on it or aboard: it comes back out of sight - inside the warehouse (its box put away).
func _ashore(h: Node3D, p: Dictionary) -> void:
	var s := _store(h)
	var n: Node3D = p["node"]
	_show(p, false)
	if not s.is_empty():
		n.position = s["in"]
	n.position.y = 0.0
	p["path"] = []
	var bh: Dictionary = p["bh"]
	bh["take"] = false
	bh["phase"] = "in_store"
	bh["t"] = IN_STORE


## Its box in its arms (or not): the box shown, the carrying clips.
func _laden(p: Dictionary, on: bool) -> void:
	var anim: AnimationPlayer = p.get("anim")
	var bx := _box(p)
	if bx:
		bx.visible = on and not p.get("hidden", false)
	p["walk"] = "carry" if on and anim and anim.has_animation("carry") else ("walk" if anim and anim.has_animation("walk") else str(p["walk"]))
	p["stand"] = ("carry_idle" if on and anim and anim.has_animation("carry_idle") else ("idle" if anim and anim.has_animation("idle") else str(p["stand"])))
	if anim and anim.current_animation != "" and anim.has_animation(str(p["stand"])):
		anim.play(str(p["walk"]) if not (p["path"] as Array).is_empty() else str(p["stand"]), 0.25)


## Seen (or out of sight: inside the warehouse or a ship) - its body and its box; not to be talked to while it's not.
func _show(p: Dictionary, on: bool) -> void:
	var n: Node3D = p["node"]
	p["hidden"] = not on
	for ch in n.get_children():
		if ch is Node3D:
			(ch as Node3D).visible = on
	var bx := _box(p)
	if bx:
		bx.visible = on and bool((p.get("bh", {}) as Dictionary).get("laden", false))


## The box a hand carries (CosmosHangar._person's: a crate between its hands).
static func _box(p: Dictionary) -> MeshInstance3D:
	var n: Node3D = p["node"]
	var b := n.get_node_or_null("Box") as MeshInstance3D
	if b:
		return b
	for ch in n.get_children():
		if ch is MeshInstance3D:
			return ch
	return null
