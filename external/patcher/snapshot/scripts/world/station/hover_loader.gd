extends Node3D
## A station port's hover loaders (their look: loader_look.gd) - a crew of them for each ship down in the port's hall
## (CosmosHangar): yours, while you're docked (what comes into your hold or goes out of it - the market, missions,
## anything: the records are instant, the loaders are the show), and each NPC trader's down its lift (its manifest -
## Galaxy.plan_load: what it sold carried off, its next load carried on - the ship stays till they're done: its meta
## "loading"). Only containers (container_look.gd - ContainerLook.UNITS a container): what's left over goes in boxes,
## by hand (split - not theirs).
## Their home is the port's warehouse (warehouse.gd: one a port, its rack the port's store of containers, their
## parking places inside, its doors sliding open for them) - nothing of theirs idles in the open. Every container is
## always somewhere: in the rack, on a loader's deck (its clamps shut on it), in the ship's cargo arm, in a hold -
## never left on the open deck, never popped in or out in view.
## A trip in: out of its parking place to the rack, its deck slipped under a container, lifted off the beams on its
## thrusters, back out, down; out through the doors (two lanes: in on the left, out on the right), round its ship
## (never through it) to the ship's cargo arm (cargo_arm.gd: the arm's pick point - its deck brought to it, square
## on); the clamps opened, the arm takes it in. Without an arm, to the cargo hatch (ship.cargo_door: opened -
## set_cargo_open - its leaf down level as a lip), its deck up to the sill, the container slid in. A trip out: the other
## way - the arm sets one down on its deck (or it's slid out onto it), clamped, carried to the rack, set down in it.
## Done, each back to its parking place. One at the ship at a time (the crew's "door" - the others wait their turn a
## little way out); they wait for you (and one another) in their way. Fast in the open (RUN), slow near things.
## The crew's lead is "Loader" (yours - made if missing while you're docked: hangar_loader.gd's of, Cosmos._port_loader;
## freed once you're not) or "Loader_pad<id>" (CosmosHangar._npc_loaders); the others "<lead>_h<k>" (made by the
## lead, freed with it). The lead watches the hold (or the manifest) and gives each trip to the least busy of its crew.
## No class name (the live-code rule): load("res://scripts/world/station/hover_loader.gd"). Its frame: the port's
## (y up from its floor); its own node on the floor, its hull ("Holder") hovering over it.

const SELF := "res://scripts/world/station/hover_loader.gd"
const LOOK := "res://scripts/world/looks/loader_look.gd"
const BOX := "res://scripts/world/looks/container_look.gd"
const WAREHOUSE := "res://scripts/world/station/warehouse.gd"
const ARM := "res://scripts/world/station/cargo_arm.gd"
const MAX_TRIPS := 6           # trips queued (each loader) at the most
const RUN := 16.0              # m/s on a long open run
const SPEED := 6.0             # m/s near things
const INSIDE := 4.5            # m/s in the warehouse and through its doors
const CREEP := 1.0             # m/s in to the rack or the ship and back out
const ACCEL := 6.0             # m/s²
const BRAKE := 14.0            # m/s² slowing
const TURN := 2.4              # rad/s
const LIFT_SPEED := 1.6        # m/s its deck rises and falls (its thrusters)
const CLAMP_TIME := 0.7        # s its clamps take to shut (or open)
const SLIDE := 2.2             # s a container takes from its deck into the hold through a hatch (or out) - no arm
const UNDER := 0.15            # m its deck under a rack's container going in (and over it, lifting it off)
const OVER := 0.12
const POLL := 0.5              # s between looks at the hold
const STAND_OFF := 5.0         # m back from the ship where it lines up
const WAIT_OUT := 6.0          # m further out the next one waits its turn at the ship
const BACK := 4.0              # m back from the rack it lines up before it creeps in
const PARK_OUT := 5.0          # m out of its parking place (toward the rack) it turns
const LANE := 2.6              # m either side of the doorway's middle: its lanes (in on the left, out on the right)
const HULL_MARGIN := 3.0       # m it keeps off its ship's hull, going round it

static var _looks := {}        # (its built look: shared meshes)

var cosmos: Node = null
var _units := -1
var _queue: Array = []         # "in" / "out" trips to make
var _trip := ""                # the trip under way ("" none)
var _phase := ""
var _t := 0.0
var _poll := 0.0
var _yaw := 0.0
var _speed := 0.0
var _h := 0.0                  # its deck's lift over its rest (its thrusters)
var _look: Dictionary = {}
var _hand: Dictionary = {}     # where it meets its ship (_hand_now)
var _slot := -1                # the rack place its trip takes a container from / puts one in
var _park := -1                # its parking place in the warehouse
var _route: Array = []         # the way it's going: points, the last its goal
var _goal := Vector3.INF
var _clamp := 0.0              # its clamps: 0 open .. 1 shut
var _carry := false            # a container on its deck
var _crate_k := 0.0            # (a slide through a hatch)
var _lean := Vector2.ZERO      # (its hull's pitch, roll)
var _last_speed := 0.0
var _last_yaw := 0.0
var _phase0 := 0.0             # (its bob's and plumes' beat: its own)
var waits := 0.0               # s it's stood waiting (tests)


## A city spaceport's crew (its lead's meta "field" - town_spaceport.gd): on a world's ground.
func _on_field() -> bool:
	var ld := _lead()
	return ld != null and ld.has_meta("field")


## How high global `p` is: its world y - on a world's ground (a spaceport's crew), up from the port's floor.
func _up_of(p: Vector3) -> float:
	var hg := get_parent() as Node3D
	return hg.to_local(p).y if hg != null and _on_field() else p.y


## The lead loader of the port `hangar` (made if missing) for `c` (Cosmos) - your ship's crew of `n`.
static func of(hangar: Node3D, c: Node, n := 3) -> Node3D:
	var ld := hangar.get_node_or_null("Loader") as Node3D
	if ld != null and ld.get_script() != load(SELF):   # (an old loader, before the hover ones: it goes)
		ld.name = "Loader_old"
		ld.queue_free()
		ld = null
	if ld == null:
		ld = (load(SELF) as GDScript).new()
		ld.name = "Loader"
		ld.set("cosmos", c)
		ld.set_meta("crew_n", n)
		hangar.add_child(ld)
	return ld


## Its look (its meshes shared - every empire's the same shape, its paint the material's).
static func look_of(_emp := "") -> Dictionary:
	var pec: GDScript = load("res://scripts/world/models/props_ec.gd")
	if pec.call("use_ec") and OS.get_thread_caller_id() == OS.get_main_thread_id():
		# (the cages': made on a worker - props_ec.soon - the old look drawn till then, swapped in by _ec_swap)
		var v: Variant = pec.call("soon", "loader|ec", func(): return (load(LOOK) as GDScript).call("build", 0, {}))
		if v is Dictionary:
			return v
		return pec.call("old", func(): return look_of(_emp))
	var key: String = pec.call("tag")   # ("" - or "|ec": the cages' own)
	if not _looks.has(key):
		_looks[key] = (load(LOOK) as GDScript).call("build", 0, {})
	return _looks[key]


## A container (a Node3D: its mesh a child, its origin its bottom centre, meta "container") in style `style`
## (ContainerLook's seed) in the containers' one paint (ContainerLook.material - `emp` kept for its callers) - the
## loaders', the arms', the holds' look alike.
static func make_container(style := 0, emp := "") -> Node3D:
	var n := Node3D.new()
	n.name = "Container"
	n.set_meta("container", true)
	n.set_meta("style", style)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = (load(BOX) as GDScript).call("mesh_of", style)
	mi.material_override = (load(BOX) as GDScript).call("material")   # (the containers' one paint, wherever they are: `emp` not theirs)
	n.add_child(mi)
	return n


func _ready() -> void:
	var hangar := get_parent() as Node3D
	var emp := str(hangar.get("emp")) if hangar else ""
	_look = look_of(emp)
	if (load("res://scripts/world/models/props_ec.gd") as GDScript).call("use_ec") and not _look.has("model"):
		set_meta("ec_wait", true)   # (the old look till the cages are made: _ec_swap)
	_phase0 = randf() * TAU
	var mat := EmpireKit.mat("hull", emp if EmpireKit.LOOKS.has(emp) else "minoa")
	var holder := Node3D.new()
	holder.name = "Holder"
	add_child(holder)
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = _look["body"]
	hull.material_override = mat
	holder.add_child(hull)
	for nm in ["ClampF", "ClampR"]:
		var cl := MeshInstance3D.new()
		cl.name = nm
		cl.mesh = _look["clamp"]
		cl.material_override = mat
		holder.add_child(cl)
	var pl := MeshInstance3D.new()
	pl.name = "Plumes"
	pl.mesh = _look["plumes"]
	pl.material_override = (load(LOOK) as GDScript).call("plume_mat")
	pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(pl)
	var wh := _wh()
	_park = wh.call("take_park", get_instance_id())
	position = wh.call("park_at", _park)
	_yaw = _yaw_of(wh.call("inward"))
	_last_yaw = _yaw
	_place()
	if _is_lead():   # (its crew: made beside it - an old loader in a helper's name goes)
		for k in range(1, int(get_meta("crew_n", 3))):
			var hn := "%s_h%d" % [name, k]
			var o := hangar.get_node_or_null(hn)
			if o != null and o.get_script() != get_script():
				o.name = hn + "_old"
				o.queue_free()
				o = null
			if o == null:
				var h: Node3D = (load(SELF) as GDScript).new()
				h.name = hn
				h.set("cosmos", cosmos)
				h.set_meta("lead", str(name))
				hangar.add_child.call_deferred(h)


func _exit_tree() -> void:
	var hangar := get_parent()
	var wh := hangar.get_node_or_null("Warehouse") if hangar else null
	if wh:
		wh.call("free_park", get_instance_id())
		if _slot >= 0:
			wh.call("let_go", _slot)


## (props_ec on) The cages' look put on once it's made (the same shape and numbers: only the meshes change).
func _ec_swap() -> void:
	var lk := look_of()
	if not lk.has("model"):
		if not (load("res://scripts/world/models/props_ec.gd") as GDScript).call("use_ec"):
			remove_meta("ec_wait")
		return
	remove_meta("ec_wait")
	_look = lk
	for e: Array in [["Hull", "body"], ["ClampF", "clamp"], ["ClampR", "clamp"], ["Plumes", "plumes"]]:
		var mi := find_child(str(e[0]), true, false) as MeshInstance3D
		if mi:
			mi.mesh = lk[e[1]]


## The port's warehouse (made if missing).
func _wh() -> Node3D:
	return (load(WAREHOUSE) as GDScript).call("of", get_parent())


func _is_lead() -> bool:
	return not has_meta("lead")


## Its crew's lead (itself, or its sibling) - null once it's gone.
func _lead() -> Node3D:
	if _is_lead():
		return self
	return get_parent().get_node_or_null(str(get_meta("lead"))) as Node3D if get_parent() else null


## The crew: the lead and its helpers.
func crew() -> Array:
	var ld := _lead()
	var out: Array = []
	if ld == null:
		return out
	out.append(ld)
	for k in range(1, int(ld.get_meta("crew_n", 3))):
		var h := get_parent().get_node_or_null("%s_h%d" % [ld.name, k])
		if h and h.get_script() == get_script():
			out.append(h)
	return out


func _process(delta: float) -> void:
	if has_meta("ec_wait"):
		_ec_swap()
	if not _is_lead():
		var ld := _lead()
		if ld == null or ld.is_queued_for_deletion():
			queue_free()
			return
		step(delta)
		return
	if has_meta("pad"):
		_serve_npc(delta)
		return
	if has_meta("field"):   # (a city spaceport's crew, your ship landed on its field - town_spaceport.gd makes it and lets it go)
		_poll -= delta
		if _poll <= 0.0:
			_poll = POLL
			_watch()
		step(delta)
		return
	var c := cosmos
	var hangar := get_parent() as Node3D
	if c == null or not is_instance_valid(c) or not bool(c.get("docked")) or c.get("hangar") != hangar:
		_shut()
		for h in crew():
			if h != self:
				h.queue_free()
		queue_free()
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		_watch()
	step(delta)


## An NPC trader's crew (its lead a child "Loader_pad<id>" of the port - CosmosHangar._npc_loaders, or a city
## spaceport's: town_spaceport.gd, its meta "field" too - its ship the meta "ship"): once its ship is down its lift in
## the hall (or on its pad: the ship's meta "field_down"), its manifest (Galaxy.plan_load - kept on the ship as its meta
## "cargo_plan" for the hands who carry the boxes): its sold goods off (trips out) and its next load on (trips in), a
## trip a container. While they work the ship stays (its meta "loading", set each frame - CosmosNpcShip waits to lift
## off, clearing it). Then home to the warehouse, till the next ship down on its pad.
func _serve_npc(delta: float) -> void:
	var s := _ship()
	var down: bool = s != null and (CosmosStation.ship_down(s) or bool(s.get_meta("field_down", false)))   # (down its lift - or set down on a hall's floor: no lift; or on a city's pad - port_traffic.gd)
	if has_meta("served"):   # (the ship it was serving gone - lifted off, let go, another on its pad: its trips given up)
		var sv: Variant = get_meta("served")
		if sv == null or not is_instance_valid(sv) or sv != s or not down:
			remove_meta("served")
			set_meta("door_by", 0)
			for h in crew():
				h.call("_abandon")
	if down and (not has_meta("served") or get_meta("served") != s) and _hold_known(s, delta):
		set_meta("served", s)
		var plan: Dictionary = s.get_meta("cargo_plan") if s.has_meta("cargo_plan") else {}
		var rid := str(s.get("rec_id")) if s.get("rec_id") != null else ""
		if plan.is_empty() and rid != "":
			plan = Galaxy.plan_load(rid)
			s.set_meta("cargo_plan", plan)
		var takes := _takes_containers()
		var off := int(split(_total(plan.get("unload", {})))[0]) if takes else 0
		var on := int(split(_total(plan.get("load", {})))[0]) if takes else 0
		var arm := _arm() if takes else null
		if arm != null and arm.has_method("free_slots"):   # (out what its hold has; in what room it has then)
			off = mini(off, int(arm.call("stocked")))
			on = mini(on, int(arm.call("free_slots")) + off)
		for k in off:
			_give("out")
		for k in on:
			_give("in")
	if not down:   # (its ship gone up - or none yet: nothing more to start; what's under way finished)
		for h in crew():
			(h.get("_queue") as Array).clear()
	var any := false
	for h in crew():
		if h.busy():
			any = true
	if down and any:
		s.set_meta("loading", true)
	step(delta)


## Its trips to a ship that's gone given up: carrying a container - back to a place in the rack with it (an empty one
## taken for it); empty-handed - its place in the rack let go, home.
func _abandon() -> void:
	_queue.clear()
	if _trip == "" or (_trip == "out" and _carry and not _phase in ["to_door", "line_up", "in_to_pick", "hand", "back_out", "lower"]):
		return   # (idle - or bringing one off a ship into the rack already: on it goes)
	var wh := _wh()
	if not _carry:
		if wh:
			wh.call("let_go", _slot)
		_done()
		return
	if _trip == "in" and wh:   # (its container off the rack already: a place to put it back)
		_slot = int(wh.call("take_slot", false))
	_trip = "out"
	_phase = "to_rack"
	_route = []
	_speed = minf(_speed, CREEP)


## Whether its ship's hold is known (its slots told - "hold_slots": its insides built, on a worker - asked for here; or
## no containers for it at all); a ship whose insides don't come in 20 s served as it is.
func _hold_known(s: Node3D, delta: float) -> bool:
	if s.has_meta("hold_slots") or not _takes_containers() or not s.has_method("make_interior"):
		remove_meta("hold_wait")
		return true
	s.call("make_interior")
	var w := float(get_meta("hold_wait", 0.0)) + delta
	set_meta("hold_wait", w)
	return w > 20.0


## Units of a manifest's goods ({good: units}).
static func _total(goods: Variant) -> int:
	var n := 0
	if goods is Dictionary:
		for g in goods:
			n += int(goods[g])
	return n


## `units` of cargo as [containers, boxes]: a container a ContainerLook.UNITS; the rest - half a container or more - one
## more container, else boxes (ContainerLook.BOX_UNITS each, carried by hand - not the loaders').
static func split(units: int) -> Array:
	var BL := load(BOX) as GDScript
	var cu: int = BL.get("UNITS")
	var bu: int = BL.get("BOX_UNITS")
	units = absi(units)
	var c := units / cu
	var rest := units % cu
	if rest * 2 >= cu:
		return [c + 1, 0]
	return [c, int(ceil(rest / float(bu)))]


## The ship it serves: an NPC trader's (the lead's meta "ship") or yours.
func _ship() -> Node3D:
	var ld := _lead()
	if ld and ld.has_meta("pad"):
		var o: Variant = ld.get_meta("ship") if ld.has_meta("ship") else null
		return o as Node3D if o != null and is_instance_valid(o) else null
	var s: Variant = cosmos.get("ship") if cosmos else null
	return s as Node3D if s != null and is_instance_valid(s) else null


## The hold watched: units come in - trips in; gone out - trips out (a trip a container: split).
func _watch() -> void:
	var u := int(cosmos.call("_cargo_units")) if cosmos.has_method("_cargo_units") else 0
	if _units < 0:
		_units = u
		return
	var d := u - _units
	_units = u
	if d != 0:
		carry(d)


## Trips for `n` units in (or out, `n` < 0) - the hold's count (_watch), and the hook for what isn't in it (tests,
## packages): a trip a container (split), given out among the crew.
func carry(n: int) -> void:
	if not _takes_containers():
		return
	var k := mini(int(split(n)[0]), MAX_TRIPS * 3)
	var arm := _arm()
	if arm != null and arm.has_method("free_slots"):   # (no more in than the hold has room for, no more out than it holds)
		if n > 0:
			k = mini(k, int(arm.call("free_slots")) - _pending("in"))
		else:
			k = mini(k, int(arm.call("stocked")) - _pending("out"))
	for i in maxi(k, 0):
		_give("in" if n > 0 else "out")


## The crew's trips of `kind` ("in" / "out") queued or under way, not yet handed over at the ship.
func _pending(kind: String) -> int:
	var n := 0
	for h in crew():
		n += (h.get("_queue") as Array).count(kind)
		if str(h.get("_trip")) == kind and str(h.get("_phase")) not in ["hand", "back_out", "lower"]:
			n += 1
	return n


## Whether its ship takes containers: it has a cargo arm (cargo_arm.gd's of: null - no hatch - boxes only); or, that
## script not there, a cargo hatch.
func _takes_containers() -> bool:
	var s := _ship()
	if s == null:
		return false
	if ResourceLoader.exists(ARM):
		return _arm() != null
	return s.has_method("cargo_door") and not (s.call("cargo_door") as Dictionary).is_empty()


## A trip to the least busy of the crew.
func _give(kind: String) -> void:
	var best: Node3D = null
	var bn := 1 << 20
	for h in crew():
		var n: int = (h.get("_queue") as Array).size() + (1 if str(h.get("_trip")) != "" else 0)
		if n < bn:
			bn = n
			best = h
	if best and bn < MAX_TRIPS:
		(best.get("_queue") as Array).append(kind)


## Busy (a trip under way or waiting)?
func busy() -> bool:
	return _trip != "" or not _queue.is_empty()


# --- The trips ----------------------------------------------------------------------

## (Each frame, time-paced) Its trips (above).
func step(delta: float) -> void:
	_t += delta
	var wh := _wh()
	if _trip == "":
		if _queue.is_empty():
			_home(wh, delta)
			_door_free()
			_place(delta)
			return
		_trip = _queue.pop_front()
		_hand = _hand_now()
		_crate_k = 0.0
		_slot = wh.call("take_slot", _trip == "in")
		_phase = "to_rack" if _trip == "in" else "to_door"
		_route = []
		if _trip == "in":
			_carry = false
	var hd := _hand
	var f: Vector3 = wh.call("inward")
	var slot: Vector3 = wh.call("slot_at", _slot)
	var at_slot := Vector3(slot.x, 0, slot.z) + f * float(_look["deck_z"])
	var off := at_slot - f * BACK
	var under := slot.y - UNDER - float(_look["deck_h"])
	var over := slot.y + OVER - float(_look["deck_h"])
	match _phase:
		"to_rack":   # (to the front of its place in the rack, square on)
			_lift_to(0.0, delta)
			if _follow(off, f, delta):
				_phase = "rack_line"
		"rack_line":   # (its deck under the container - or, carrying, a little over its place)
			var turned := _turn_to(f, delta)
			if _lift_to(over if _carry else under, delta) and turned:
				_phase = "rack_in"
		"rack_in":
			if _drive_to(at_slot, f, delta, CREEP, true):
				_phase = "rack_lift"
				if not _carry:
					wh.call("set_slot", _slot, false)   # (off the beams: on its deck)
					_carry = true
					_set_load_style(int(wh.call("style_in", _slot)) if wh.has_method("style_in") else int(wh.call("style_of", _slot)))
		"rack_lift":   # (in: lifted off the beams, clamped; out: unclamped, set down on them)
			if _trip == "in":
				_clamp_to(1.0, delta)
				if _lift_to(over, delta) and _clamp >= 1.0:
					_phase = "rack_out"
			elif _clamp_to(0.0, delta) and _lift_to(under, delta):
				var ld := get_node_or_null("Holder/Load") as Node3D
				if ld and wh.has_method("set_style"):
					wh.call("set_style", _slot, int(ld.get_meta("style", 0)))   # (its place shows it as it came: its own style)
				wh.call("set_slot", _slot, true)   # (on the beams)
				_carry = false
				_phase = "rack_out"
		"rack_out":
			if _drive_to(off, f, delta, CREEP, true, true):
				_phase = "rack_down"
		"rack_down":
			if _lift_to(0.0, delta):
				if _trip == "in":
					_phase = "to_door"
					_route = []
				else:
					_done()
		"to_door":   # (out of the warehouse, round its ship to where it lines up - its turn there, or waiting a way out)
			_lift_to(0.0, delta)
			if _door_mine():
				if hd.get("arm") == null:
					_ship_call("set_cargo_open", [true])
				if _follow(hd["stand"], hd["face"], delta):
					_phase = "line_up"
			else:
				_follow(_wait_at(), hd["face"], delta)
		"line_up":   # (square on, its deck up to the arm's pick point - or the hatch's sill - the hatch open)
			var turned := _turn_to(hd["face"], delta)
			var lifted := _lift_to(float(hd["lift"]), delta)
			var arm: Node = _arm_of(hd)
			_ship_call("set_cargo_open", [true])   # (its leaves swung back before it comes in: they sweep the deck in front of the hatch)
			if turned and lifted and _open_k() >= 0.98 and (arm == null or not is_instance_valid(arm) or bool(arm.call("clear"))):
				_phase = "in_to_pick"   # (the hatch open, the arm up and in out of its way)
		"in_to_pick":
			_tell_deck(hd)
			if _drive_to(hd["at"], hd["face"], delta, CREEP, true):
				_phase = "hand"
				_t = 0.0
				if has_meta("asked"):
					remove_meta("asked")
				if _trip == "out" and _hand.get("arm") == null:
					_set_load_style(randi() % 3)
		"hand":   # (the container across: to the arm or from it - or slid through the hatch)
			_tell_deck(hd)
			if _hand_over(hd, delta):
				_phase = "back_out"
		"back_out":
			var arm0: Node = _arm_of(hd)
			if arm0 != null and is_instance_valid(arm0) and arm0.has_meta("deck_gy") and int(arm0.get_meta("deck_by", 0)) == get_instance_id():
				arm0.remove_meta("deck_gy")   # (gone from the hatch: its deck no longer the arm's to reach)
				arm0.remove_meta("deck_gp")
			if _drive_to(hd["stand"], hd["face"], delta, CREEP, true, true):
				_phase = "lower"
				if hd.get("arm") == null and not _crew_coming():
					_ship_call("set_cargo_open", [false])   # (the crew's last trip: its hatch shut)
		"lower":
			if _lift_to(0.0, delta):
				if _trip == "out":
					_phase = "to_rack"
					_route = []
				else:
					_done()
	_door_free()
	_place(delta)


## (At the hatch, its deck held up level with the sill) The arm told where its deck's top is - world y (its meta
## "deck_gy", "deck_by" this loader): the container set on it and taken off it there, no other height.
func _tell_deck(hd: Dictionary) -> void:
	var arm: Node = _arm_of(hd)
	var holder := get_node_or_null("Holder") as Node3D
	if arm == null or not is_instance_valid(arm) or holder == null:
		return
	arm.set_meta("deck_gy", (global_transform * Vector3(0, _h + float(_look["deck_h"]), 0)).y)
	arm.set_meta("deck_by", get_instance_id())
	if _on_field():   # (on a world's ground its up isn't the world's y: the deck's top as a point - cargo_arm.gd reads it)
		arm.set_meta("deck_gp", global_transform * Vector3(0, _h + float(_look["deck_h"]), 0))


## The arm at the hatch `hd` serves - null when none, or when it's been freed under it (its ship gone, a reload): read
## untyped first (a freed node put in a typed variable is an error every frame).
func _arm_of(hd: Dictionary) -> Node:
	var a = hd.get("arm")
	return a if a != null and is_instance_valid(a) else null


## The trip done: home next (or the next trip).
func _done() -> void:
	_trip = ""
	_phase = ""
	_slot = -1
	_route = []


## Idle: home to its parking place (backed into it, facing the rack), its deck down, its clamps open.
func _home(wh: Node3D, delta: float) -> void:
	_lift_to(0.0, delta)
	_clamp_to(0.0, delta)
	var p: Vector3 = wh.call("park_at", _park)
	if Vector2(position.x - p.x, position.z - p.z).length() < 0.06:
		_turn_to(wh.call("inward"), delta)
		_speed = 0.0
		return
	_follow(p, wh.call("inward"), delta)


## The container across at the ship: with an arm - its clamps open, the arm takes it (or brings one out, set down on
## its deck, clamped), then it waits till the arm's up out of its way; without - slid through the hatch over its lip.
## True once done.
func _hand_over(hd: Dictionary, delta: float) -> bool:
	var arm: Node = _arm_of(hd)
	if arm != null and is_instance_valid(arm):
		if _trip == "in":
			if _carry:
				if arm.has_method("free_slots") and int(arm.call("free_slots")) <= 0 and not bool(arm.call("busy")):
					if _clamp_to(1.0, delta):
						_trip = "out"   # (the hold full: no room for it - taken back to its place in the rack)
						return true
					return false
				if not _clamp_to(0.0, delta):
					return false
				var ld := get_node_or_null("Holder/Load") as Node3D
				if ld and bool(arm.call("take_in", ld)):
					_carry = false
					set_meta("given", [ld, _up_of(ld.global_position)])
				return false
			if has_meta("given"):   # (its container lifted off its deck before it goes)
				var g: Array = get_meta("given")
				if is_instance_valid(g[0]) and (g[0] as Node3D).is_inside_tree() and _up_of((g[0] as Node3D).global_position) < float(g[1]) + 0.15:
					return false
				remove_meta("given")
			return bool(arm.call("clear"))
		if not _carry:
			if not has_meta("asked"):
				arm.set_meta("deck_h", float(_look["deck_h"]))
				if bool(arm.call("bring_out")):
					set_meta("asked", true)
				return false
			var got: Variant = arm.call("delivered")
			if is_instance_valid(got) and got is Node3D:
				_adopt(got as Node3D)
				_carry = true
			return false
		return _clamp_to(1.0, delta) and bool(arm.call("clear"))
	# (no arm: through the hatch)
	if _t < 0.05:
		return false
	_crate_k = clampf(_t / SLIDE, 0.0, 1.0)
	if _trip == "in":
		_clamp_to(0.0, delta)
		if _crate_k >= 1.0:
			_carry = false
			return true
		return false
	if _crate_k >= 1.0:
		_carry = true
		return _clamp_to(1.0, delta)
	return false


## A container the arm set down on its deck: its own now (on its deck, square - either way round).
func _adopt(c: Node3D) -> void:
	var holder := get_node("Holder") as Node3D
	var old := holder.get_node_or_null("Load")
	if old and old != c:
		old.name = "Load_old"
		old.queue_free()
	var g := c.global_transform
	if c.get_parent():
		c.get_parent().remove_child(c)
	holder.add_child(c)
	c.name = "Load"
	var l := holder.global_transform.affine_inverse() * g
	var turned := l.basis.z.dot(Vector3.BACK) < 0.0
	c.transform = Transform3D(Basis(Vector3.UP, PI) if turned else Basis(), Vector3(0, float(_look["deck_h"]), float(_look["deck_z"])))


## Its container node on its deck ("Holder/Load" - made if missing: the last went to the arm).
func _load_node() -> Node3D:
	var holder := get_node_or_null("Holder") as Node3D
	if holder == null:
		return null
	var ld := holder.get_node_or_null("Load") as Node3D
	if ld == null:
		var hangar := get_parent()
		ld = make_container(0, str(hangar.get("emp")) if hangar else "")
		ld.name = "Load"
		ld.position = Vector3(0, float(_look["deck_h"]), float(_look["deck_z"]))
		ld.visible = false
		holder.add_child(ld)
	return ld


func _set_load_style(style: int) -> void:
	var ld := _load_node()
	if ld and int(ld.get_meta("style", -1)) != style:
		ld.set_meta("style", style)
		var mi := ld.get_node_or_null("Mesh") as MeshInstance3D
		if mi:
			mi.mesh = (load(BOX) as GDScript).call("mesh_of", style)
			mi.material_override = (load(BOX) as GDScript).call("material")


## The crew's turn at the ship: free, or this one's - taken; else another's.
func _door_mine() -> bool:
	var ld := _lead()
	if ld == null:
		return true
	var by := int(ld.get_meta("door_by", 0))
	if by == get_instance_id():
		return true
	if by != 0 and is_instance_id_valid(by):
		var o := instance_from_id(by) as Node3D
		if o and o.get_parent() == get_parent():
			return false
	ld.set_meta("door_by", get_instance_id())
	return true


## Its footprint as circles in the port's floor plan, [centre, radius] (flat, y 0), along its length: the nose and the
## carried container (3 m long, 2.2 m wide over its deck - 1.15 m circles; empty, its 2 m wide hull's), then the cab.
func _discs(at := Vector3.INF) -> Array:
	var p := position if at == Vector3.INF else at
	var fz := Basis(Vector3.UP, _yaw) * Vector3(0, 0, 1)
	var r := 1.15 if _carry else 1.0
	return [[p + fz * -1.4, r], [p + fz * 0.0, r], [p + fz * 1.75, 1.0]]


const APART := 1.0   # m kept clear between two loaders' footprints (their containers never touch)


## How far two loaders' footprints are into the clear space kept between them (APART) - > 0: too close.
func _overlap(o: Node3D, at := Vector3.INF) -> Array:
	var worst := 0.0
	var push := Vector3.ZERO
	for a: Array in _discs(at):
		for b: Array in o.call("_discs"):
			var d := Vector3(a[0].x - b[0].x, 0, a[0].z - b[0].z)
			var into: float = float(a[1]) + float(b[1]) + APART - d.length()
			if into > worst:
				worst = into
				push = d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0)
	return [worst, push]


## Would going `reach` m along `dir` bring it too close to `o`? (and closer than it is now).
func _too_close_ahead(o: Node3D, dir: Vector3, reach: float) -> bool:
	var now := float(_overlap(o)[0])
	for f: float in [0.5, 1.0]:
		var into := float(_overlap(o, position + dir * reach * f)[0])
		if into > 0.0 and into > now + 0.01:
			return true
	return false


## Its right of way among the port's loaders (higher keeps its line, lower steps aside): close work at the rack or the
## ship first, then the turn at the hatch, then a trip under way; idle ones in their places are never moved.
func _rank() -> int:
	if _phase in ["rack_line", "rack_in", "rack_lift", "rack_out", "line_up", "in_to_pick", "hand", "back_out", "lower"]:
		return 4
	if _door_mine_now():
		return 3
	if busy():
		return 2
	var wh := _wh()
	if wh and _park >= 0 and Vector2(position.x - (wh.call("park_at", _park) as Vector3).x, position.z - (wh.call("park_at", _park) as Vector3).z).length() > 1.0:
		return 1   # (done, on its way home: it gives way - ranked as parked, the one going to the hatch eased off it forever)
	return 5   # (parked: it stays put)


## (Each frame) Out of another loader's clear space: the one of lower rank (ties: the newer) eases aside - never through.
func _keep_apart() -> void:
	var hangar := get_parent()
	if hangar == null:
		return
	var mine := _rank()
	if mine >= 4:
		return
	var wh := hangar.get_node_or_null("Warehouse")
	if wh and bool(wh.call("contains", position, 0.0)):
		return   # (inside: its lanes and places keep them apart)
	for o in hangar.get_children():
		if o == self or not (o is Node3D) or o.get_script() != get_script() or o.is_queued_for_deletion():
			continue
		if Vector2(o.position.x - position.x, o.position.z - position.z).length() > 9.0:
			continue
		if wh and bool(wh.call("contains", o.position, 0.0)):
			continue
		var r := _overlap(o)
		if float(r[0]) <= 0.0:
			continue
		var theirs := int(o.call("_rank"))
		if theirs < mine or (theirs == mine and o.get_instance_id() > get_instance_id()):
			continue   # (it's the one to yield)
		var step := minf(float(r[0]), 4.0 * get_process_delta_time() + 0.02)
		position += (r[1] as Vector3) * step


## (Holding the turn at the ship's hatch now? - asking, not taking it.)
func _door_mine_now() -> bool:
	var ld := _lead()
	return ld != null and int(ld.get_meta("door_by", 0)) == get_instance_id()


## Its turn at the ship given up once it's done there and away.
func _door_free() -> void:
	var ld := _lead()
	if ld == null or int(ld.get_meta("door_by", 0)) != get_instance_id():
		return
	if _phase in ["line_up", "in_to_pick", "hand", "back_out", "lower"]:
		return
	if _phase == "to_door" and _trip != "":
		return
	if _hand.is_empty() or Vector2(position.x - _hand["stand"].x, position.z - _hand["stand"].z).length() > 3.5:
		ld.set_meta("door_by", 0)


## Where it waits its turn at the ship: further out, to one side or the other - the side clear of the way the one at
## the hatch is taking to it (a waiting place in its path deadlocked them: it stood still for one that waited for it).
func _wait_at() -> Vector3:
	var fc: Vector3 = _hand["face"]
	var side := fc.cross(Vector3.UP)
	var i := maxi(1, crew().find(self))
	var stand := Vector3(_hand["stand"])
	var pick := Vector3.INF
	var best := -1.0
	var holder := _door_holder()
	for sg: float in ([1.0, -1.0] if i % 2 == 1 else [-1.0, 1.0]):
		var q := stand - fc * WAIT_OUT + side * (3.6 * sg)
		if holder == null:
			return q
		var d := _seg_dist(Vector2(q.x, q.z), Vector2(holder.position.x, holder.position.z), Vector2(stand.x, stand.z))
		if d > 5.0:
			return q
		if d > best:
			best = d
			pick = q
	return pick


## The crew-mate holding the turn at the ship's hatch (not this one), or null.
func _door_holder() -> Node3D:
	var ld := _lead()
	var by := int(ld.get_meta("door_by", 0)) if ld else 0
	if by == 0 or by == get_instance_id() or not is_instance_id_valid(by):
		return null
	var o := instance_from_id(by) as Node3D
	return o if o and o.get_parent() == get_parent() else null


## The distance from `p` to the segment `a`-`b` (flat).
static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Another of the crew with a trip to the ship still to make (the hatch kept open for it)?
func _crew_coming() -> bool:
	for h in crew():
		if h == self:
			if not _queue.is_empty():
				return true
			continue
		var ph := str(h.get("_phase"))
		if not (h.get("_queue") as Array).is_empty():
			return true
		var tr := str(h.get("_trip"))
		if tr == "in" and ph in ["to_rack", "rack_line", "rack_in", "rack_lift", "rack_out", "rack_down", "to_door", "line_up", "in_to_pick"]:
			return true
		if tr == "out" and ph in ["to_door", "line_up", "in_to_pick"]:
			return true
	return false


# --- Moving -------------------------------------------------------------------------

## Along its way to `to` (facing `face` there; made when the goal changes): out of its parking place, through the
## warehouse's doors in its lane (they're called open; it waits for them), round its ship's hull, fast on the long
## open runs, slow inside. The last leg into its parking place backed in. True once there.
func _follow(to: Vector3, face: Vector3, delta: float) -> bool:
	if _route.is_empty() or _goal.distance_to(to) > 0.05:
		_route = _plan(to, face)
		_goal = to
	var wh := _wh()
	while _route.size() > 1 and Vector2(position.x - _route[0].x, position.z - _route[0].z).length() < 0.6:
		_route.pop_front()
	var tgt: Vector3 = _route[0]
	var last := _route.size() == 1
	var p_in: bool = wh.call("contains", position, 0.0)
	var t_in: bool = wh.call("contains", tgt, 0.0)
	var d_door := minf(position.distance_to(wh.call("door_in", 0.0)), position.distance_to(wh.call("door_out", 0.0)))
	if d_door < 40.0 and (p_in != t_in or _route.any(func(q): return bool(wh.call("contains", q, 0.0)) != p_in)):
		wh.call("want_open")
	if p_in != t_in and not bool(wh.call("is_open")):   # (its doors not open yet: it waits)
		_speed = move_toward(_speed, 0.0, BRAKE * delta)
		return false
	var slow: bool = p_in or t_in or d_door < 9.0
	var via := Vector3.INF if p_in or t_in else _round_ship(position, tgt)
	if via != Vector3.INF:   # (its ship in the way: round a corner of it first)
		var dv := Vector3(via.x - position.x, 0, via.z - position.z)
		_drive_to(via, dv.normalized() if dv.length() > 0.01 else face, delta, RUN if dv.length() > 12.0 else SPEED, false, false, true)
		return false
	if last:
		var parking: bool = p_in and has_meta("park_leg")
		if parking and Vector2(position.x - tgt.x, position.z - tgt.z).length() > 0.3 and not _turn_to(face, delta):
			_speed = 0.0   # (square on first, then backed in)
			return false
		return _drive_to(tgt, face, delta, CREEP * 1.5 if parking else (INSIDE if slow else SPEED), parking, parking)
	var nxt: Vector3 = _route[1]
	if bool(wh.call("contains", nxt, 0.0)) != t_in and not bool(wh.call("is_open")):   # (the doors next and not open yet: it stops at them)
		var on := Vector3(nxt.x - tgt.x, 0, nxt.z - tgt.z)
		_drive_to(tgt, on.normalized() if on.length() > 0.01 else face, delta, INSIDE)
		return false
	var dv := Vector3(tgt.x - position.x, 0, tgt.z - position.z)
	_drive_to(tgt, dv.normalized() if dv.length() > 0.01 else face, delta, INSIDE if slow else (RUN if dv.length() > 12.0 else SPEED), false, false, true)
	return false


## The way to `to`: out of its parking place (straight out first), through the doors in its lane, then `to` - into its
## parking place by the point straight out of it (the last leg backed in: meta "park_leg").
func _plan(to: Vector3, _face: Vector3) -> Array:
	var wh := _wh()
	var out: Array = []
	var f: Vector3 = wh.call("inward")
	var p_in: bool = wh.call("contains", position, 0.0)
	var g_in: bool = wh.call("contains", to, 0.0)
	var my_park: Vector3 = wh.call("park_at", _park)
	if p_in and Vector2(position.x - my_park.x, position.z - my_park.z).length() < 2.0:
		out.append(my_park + f * PARK_OUT)
	if p_in and not g_in:
		out.append(wh.call("door_in", 1.0))
		out.append(wh.call("door_out", 1.0))
	elif g_in and not p_in:
		out.append(wh.call("door_out", -1.0))
		out.append(wh.call("door_in", -1.0))
	var parking := g_in and Vector2(to.x - my_park.x, to.z - my_park.z).length() < 0.1
	if parking:
		out.append(my_park + f * PARK_OUT)
		set_meta("park_leg", true)
	elif has_meta("park_leg"):
		remove_meta("park_leg")
	out.append(to)
	return out


## The box round its ship (the port's frame: [centre, x axis, z axis, half x, half z] flat) - or [] none.
func _ship_box() -> Array:
	var s := _ship()
	var hangar := get_parent() as Node3D
	if s == null or hangar == null:
		return []
	var hb: AABB = AABB(Vector3(-8, -2, -30), Vector3(16, 8, 60))
	if s.has_method("_hull_box"):
		hb = s.call("_hull_box")
	elif s.has_meta("hull_grid"):
		hb = (s.get_meta("hull_grid") as CosmosHullGrid).bounds
	var c := hangar.to_local(s.to_global(hb.get_center()))
	var ax := hangar.global_basis.inverse() * s.global_basis.x
	var az := hangar.global_basis.inverse() * s.global_basis.z
	ax.y = 0.0
	az.y = 0.0
	return [Vector3(c.x, 0, c.z), ax.normalized(), az.normalized(), hb.size.x * 0.5 + HULL_MARGIN, hb.size.z * 0.5 + HULL_MARGIN]


## The corner to make for on the way from `a` to `b` round its ship's box, or INF (the straight way's clear).
func _round_ship(a: Vector3, b: Vector3) -> Vector3:
	var bx := _ship_box()
	if bx.is_empty():
		return Vector3.INF
	var loc := func(p: Vector3) -> Vector2:
		var d: Vector3 = p - bx[0]
		return Vector2(d.dot(bx[1]), d.dot(bx[2]))
	var hx: float = bx[3]
	var hz: float = bx[4]
	var la: Vector2 = loc.call(a)
	var lb: Vector2 = loc.call(b)
	if not _seg_hits_box(la, lb, hx, hz):
		return Vector3.INF
	if absf(la.x) < hx - 0.5 and absf(la.y) < hz - 0.5:
		return Vector3.INF   # (already by it - at its door: straight)
	if absf(lb.x) < hx - 0.5 and absf(lb.y) < hz - 0.5:
		return Vector3.INF
	if absf(lb.x) < hx and absf(lb.y) < hz:   # (it's in the margin round its ship: made for where that margin's edge is nearest it)
		if hx - absf(lb.x) < hz - absf(lb.y):
			lb.x = signf(lb.x) * (hx + 0.3)
		else:
			lb.y = signf(lb.y) * (hz + 0.3)
		if not _seg_hits_box(la, lb, hx, hz):
			return Vector3.INF   # (that edge in sight: straight on)
	var best := Vector2.INF
	var bl := INF
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var cn := Vector2(cx * (hx + 0.6), cz * (hz + 0.6))
			if _seg_hits_box(la, cn, hx, hz):
				continue
			var l := la.distance_to(cn) + (cn.distance_to(lb) if not _seg_hits_box(cn, lb, hx, hz) else 1e5 + cn.distance_to(lb))
			if l < bl:
				bl = l
				best = cn
	if best == Vector2.INF:
		return Vector3.INF
	var w: Vector3 = bx[0] + (bx[1] as Vector3) * best.x + (bx[2] as Vector3) * best.y
	return Vector3(w.x, 0, w.z)


static func _seg_hits_box(a: Vector2, b: Vector2, hx: float, hz: float) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for ax in 2:
		var p := a[ax]
		var v := d[ax]
		var h := hx if ax == 0 else hz
		if absf(v) < 1e-6:
			if p < -h or p > h:
				return false
			continue
		var ta := (-h - p) / v
		var tb := (h - p) / v
		if ta > tb:
			var x := ta
			ta = tb
			tb = x
		t0 = maxf(t0, ta)
		t1 = minf(t1, tb)
		if t0 > t1:
			return false
	return true


## Toward `to` (the port's floor), facing `face` when it gets there (nose first - or backing, `back`); `creep`:
## straight in or out, square on. True once there. It waits while you (or another loader) are in its way.
## `through`: a waypoint - no stopping there, no turning to a face.
func _drive_to(to: Vector3, face: Vector3, delta: float, top: float, creep := false, back := false, through := false) -> bool:
	var p := position
	var dv := Vector3(to.x - p.x, 0, to.z - p.z)
	var dist := dv.length()
	if dist < 0.05:
		position = Vector3(to.x, 0, to.z)
		if through:
			return true
		_speed = 0.0
		return _turn_to(face, delta)
	var dir := dv / dist
	if not creep:
		_turn_to(dir if not back else -dir, delta)
	var align := _fwd().dot(-dir if back else dir)
	var cap := top * clampf(align * align * align, 0.0, 1.0) if not creep else top
	if not through:
		cap = minf(cap, sqrt(2.0 * ACCEL * dist) + 0.1)   # (slowing for where it stops)
	if _blocked(dir):
		cap = 0.0
		waits += delta
		set_meta("waiting", true)
	elif has_meta("waiting"):
		remove_meta("waiting")
	_speed = move_toward(_speed, cap, (BRAKE if cap < _speed else ACCEL) * delta)
	var s := minf(_speed * delta, dist)
	position = Vector3(p.x + dir.x * s, 0, p.z + dir.z * s)
	return false


## Turned toward `face` (flat) - true once it is.
func _turn_to(face: Vector3, delta: float) -> bool:
	var want := atan2(-face.x, -face.z)
	var dy := wrapf(want - _yaw, -PI, PI)
	_yaw += clampf(dy, -TURN * delta, TURN * delta)
	return absf(dy) < 0.02


## Its deck toward `h` over its rest (its thrusters) - true once there.
func _lift_to(h: float, delta: float) -> bool:
	h = clampf(h, float(_look.get("lift_min", -0.3)), float(_look.get("lift_max", 6.6)))
	_h = move_toward(_h, h, LIFT_SPEED * delta)
	return is_equal_approx(_h, h)


## Its clamps toward `k` (0 open .. 1 shut) - true once there.
func _clamp_to(k: float, delta: float) -> bool:
	_clamp = move_toward(_clamp, k, delta / CLAMP_TIME)
	return is_equal_approx(_clamp, k)


func _fwd() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


## You (walking the port's deck), or another loader, ahead of where it's going - as far as it takes to stop: it waits
## (of two loaders nose to nose, the one made later).
func _blocked(dir: Vector3) -> bool:
	var hangar := get_parent() as Node3D
	var reach := 3.4 + _speed * _speed / (2.0 * BRAKE)
	var w: Node3D = cosmos.get("walker") if cosmos and is_instance_valid(cosmos) and is_instance_valid(cosmos.get("walker")) else null
	if w != null and is_instance_valid(w):
		var l := hangar.to_local(w.global_position)
		var to := Vector3(l.x - position.x, 0, l.z - position.z)
		if absf(l.y) < 2.5 and to.length() < reach and to.normalized().dot(dir) > 0.3:
			return true
	for o in hangar.get_children():
		if o == self or not (o is Node3D) or o.get_script() != get_script() or not o.busy():
			continue   # (one parked, idle: not in the way of anything that matters)
		var to := Vector3(o.position.x - position.x, 0, o.position.z - position.z)
		if _too_close_ahead(o, dir, reach) or (to.length() < minf(reach, 6.0) and to.normalized().dot(dir) > 0.5):
			if _door_mine_now() and str(o.get("_phase")) == "to_door" and o.call("_door_holder") == self:
				continue   # (one waiting its turn at the hatch - for this one: it never holds this one up, it moves aside)
			if not o.has_meta("waiting") or o.get_instance_id() < get_instance_id():
				return true
	return false


func _open_k() -> float:
	return float(_ship_call("cargo_open_k", [], 1.0))


func _ship_call(m: String, args: Array, fallback: Variant = null) -> Variant:
	var s: Node = _ship()
	if s == null or not s.has_method(m):
		return fallback
	return s.callv(m, args)


func _shut() -> void:
	if _trip != "" and _hand.get("arm") == null:
		_ship_call("set_cargo_open", [false])


# --- Where things are -----------------------------------------------------------------

## Its ship's cargo arm (cargo_arm.gd's of - made if missing) - null without one (that script not there yet, or no ship).
func _arm() -> Node:
	var s := _ship()
	if s == null or not ResourceLoader.exists(ARM):
		return null
	var A := load(ARM) as GDScript
	if A == null or not A.has_method("of"):
		return null
	var a: Variant = A.call("of", s)
	if a is Node and a.has_method("pick_point") and a.has_method("take_in"):
		return a
	return null


## Where it meets its ship, in the port's frame: {face (flat: its nose toward the ship), at (where it stands, its
## container's bottom centre at the pick point), lift (its deck's then), stand (where it lines up, out from there),
## arm (the ship's arm, or null)} - with an arm: its pick point; without: its cargo hatch (+ lip, inside, sill - the
## slide's way), a fallback beside its hull while it has neither.
func _hand_now() -> Dictionary:
	var hangar := get_parent() as Node3D
	var s: Node3D = _ship()
	var dz: float = _look["deck_z"]
	var dh: float = _look["deck_h"]
	var arm := _arm()
	if arm != null:
		arm.set_meta("deck_h", dh)
		arm.set_meta("floor_gy", hangar.global_position.y)   # (its floor: the arm reaches down to its deck there)
		if _on_field():   # (a spaceport's: its floor under the ship as a point - its up the town's, not the world's y)
			var sl := hangar.to_local(s.global_position)
			arm.set_meta("floor_gp", hangar.to_global(Vector3(sl.x, 0.0, sl.z)))
		elif arm.has_meta("floor_gp"):
			arm.remove_meta("floor_gp")   # (in a station's port again: its world y)
		var pick: Transform3D = arm.call("pick_point")
		var P := hangar.global_transform.affine_inverse() * s.global_transform * pick
		var cz := P.basis.z
		cz.y = 0.0
		cz = cz.normalized() if cz.length() > 0.01 else Vector3.FORWARD
		var sc := hangar.to_local(s.global_position)
		var to_ship := Vector3(sc.x - P.origin.x, 0, sc.z - P.origin.z)
		var fc := cz if cz.dot(to_ship) >= 0.0 else -cz
		var at := Vector3(P.origin.x, 0, P.origin.z) + fc * dz
		return {"face": fc, "at": at, "lift": P.origin.y - dh, "stand": _stand_out(at, -fc), "arm": arm}
	var cd: Dictionary = {}
	if s != null and s.has_method("cargo_door"):
		cd = s.call("cargo_door")
	if cd.is_empty():
		cd = {"at": Vector3(7.6, -1.4, -7.0), "out": Vector3(1, 0, 0), "w": 2.6, "h": 2.2, "lip": Vector3(8.8, -1.4, -7.0), "inside": Vector3(4.6, -1.4, -7.0)}
	var gx := func(p: Vector3) -> Vector3: return hangar.to_local(s.to_global(p)) if s else p
	var door: Vector3 = gx.call(cd["at"])
	var lip: Vector3 = gx.call(cd["lip"])
	var inside: Vector3 = gx.call(cd["inside"])
	var out: Vector3 = hangar.global_basis.inverse() * (s.global_basis * (cd["out"] as Vector3)) if s else cd["out"]
	out.y = 0.0
	out = out.normalized() if out.length() > 0.01 else Vector3.RIGHT
	var csz: Vector3 = (load(BOX) as GDScript).get("SIZE")
	var centre := Vector3(lip.x, 0, lip.z) + out * (csz.z * 0.5 + 0.1)   # (its container's near end over the lip's edge)
	var at := centre + out * -dz
	return {"face": -out, "at": at, "lift": door.y - dh + 0.03, "stand": at + out * STAND_OFF, "arm": null,
		"door": door, "lip": lip, "inside": inside, "out": out}


## Where it lines up, out from `at` the way `out` (flat, the port's frame): STAND_OFF out, or further - out of the box
## it keeps round its ship (_ship_box) by half a metre, so its ways to and from there never cut under the hull.
func _stand_out(at: Vector3, out: Vector3) -> Vector3:
	var t := STAND_OFF
	var bx := _ship_box()
	if bx.size() == 5:
		var d := Vector3(at.x, 0, at.z) - (bx[0] as Vector3)
		var need := INF
		for k: Array in [[bx[1], bx[3]], [bx[2], bx[4]]]:
			var f := out.dot(k[0])
			var u := d.dot(k[0])
			if absf(u + f * t) >= float(k[1]) + 0.5:
				need = t
				break
			if absf(f) > 0.3 and signf(f) == signf(u):
				need = minf(need, (float(k[1]) + 0.5 - absf(u)) / absf(f))
		if need < INF:
			t = maxf(t, need)
	return at + out * t


## Its parts where they are: its hull hovering (its deck's lift, a gentle bob, leaning into its turns and its
## speeding up and slowing), its clamps, the plumes' beat, its container - on its deck, sliding through a hatch, or
## not there.
func _place(delta := 0.0) -> void:
	_keep_apart()
	basis = Basis(Vector3.UP, _yaw)
	var holder := get_node_or_null("Holder") as Node3D
	if holder == null:
		return
	var dt := maxf(delta if delta > 0.0 else get_process_delta_time(), 1e-3)
	var acc := clampf((_speed - _last_speed) / dt, -BRAKE, ACCEL)
	var yr := clampf(wrapf(_yaw - _last_yaw, -PI, PI) / dt, -TURN, TURN)
	_last_speed = _speed
	_last_yaw = _yaw
	var steady := _phase in ["rack_line", "rack_in", "rack_lift", "rack_out", "line_up", "in_to_pick", "hand", "back_out"]
	var want := Vector2(clampf(-acc * 0.012, -0.08, 0.08), clampf(yr * _speed * 0.012, -0.12, 0.12)) if not steady else Vector2.ZERO
	_lean = _lean.lerp(want, clampf(dt * 3.0, 0.0, 1.0))
	var bob := 0.0 if steady else sin(_t * 1.6 + _phase0) * 0.035 + sin(_t * 2.7 + _phase0 * 2.0) * 0.012
	holder.transform = Transform3D(Basis.from_euler(Vector3(_lean.x, 0, _lean.y)), Vector3(0, _h + bob, 0))
	var co: Vector3 = _look["clamp_open"]
	var cz: float = float(_look["clamp_z"])
	var dz: float = _look["deck_z"]
	var k := 1.0 - _clamp
	var cf := get_node_or_null("Holder/ClampF") as Node3D
	var cr := get_node_or_null("Holder/ClampR") as Node3D
	if cf:
		cf.transform = Transform3D(Basis(), Vector3(0, 0, dz - cz) + co * k)
	if cr:
		cr.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, dz + cz) + Basis(Vector3.UP, PI) * co * k)
	var pl := get_node_or_null("Holder/Plumes") as Node3D
	if pl:
		var beat := 1.0 + 0.12 * sin(_t * 8.0 + _phase0) + 0.06 * sin(_t * 13.0 + _phase0 * 3.0) + clampf(absf(acc) * 0.03, 0.0, 0.2)
		pl.scale = Vector3(1.0, beat, 1.0)
	var ld := get_node_or_null("Holder/Load") as Node3D
	var sliding: bool = _phase == "hand" and _hand.get("arm") == null and _hand.has("inside") and _t >= 0.05
	if ld == null and not _carry and not sliding:
		return
	ld = _load_node()
	var on_deck := Transform3D(ld.transform.basis, Vector3(0, float(_look["deck_h"]), dz))
	if sliding:
		var hangar := get_parent() as Node3D
		var a := (holder.global_transform * on_deck).origin
		var inn := hangar.to_global(Vector3(_hand["inside"]) + Vector3(0, 0.03, 0))
		var k2 := _crate_k if _trip == "in" else 1.0 - _crate_k
		ld.global_position = a.lerp(inn, smoothstep(0.0, 1.0, k2))
		ld.visible = k2 < 0.999
	else:
		ld.transform = on_deck
		ld.visible = _carry


func _yaw_of(face: Vector3) -> float:
	return atan2(-face.x, -face.z)
