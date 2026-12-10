extends Node3D
## A ship's cargo arm (its look: cargo_arm_look.gd) - the gantry in its hold that moves the port's containers between a
## hover loader beside the cargo hatch and the hold's slots. A bridge under the hatch's lintel height, across the hold
## from wall to wall, rides along the ship on runway rails under the ceiling; a trolley pair runs along it (and out on
## its telescoping stages through the open hatch), the spreader hung from them. A container comes in end-on through the
## hatch at its carrying height (clear of the open leaf), is run into the hold's aisle, carried along the aisle to its
## slot's row, let down to the slot's height there and slid sideways into its slot, set down and let go; the arm goes
## back to its rest over the aisle by the hatch. Out: the last filled slot's container the same way back, to the pick
## point for the loader. Every move in the clear: along the ship only over the aisle (clear floor to ceiling), across it
## only at a slot's own height into its own (empty) slot, through the hull only in the hatch's opening.
## The hold's slots are the ship's: its metas (ship space) "hold_slots" (each slot's bottom middle, a container's length
## across the ship, in fill order: the bottom level first, the far end of a column before its near end), "hold_aisle"
## ({x, x0, x1, z0, z1, floor, ceiling, hatch_z, hatch_h, wall0, wall1}) and "hold_count" (the first so many slots
## filled) - set by its interior (CosmosShipInterior.stack_cargo / CosmosNpcInterior), which draws what stands there by
## "hold_count". The arm is the only one that changes it while the ship is in port: +1 as it lets go in a slot, -1 as
## it takes one out (the container a node of its own only while it's in the arm's hands). No free slot: no container
## taken in (take_in false - the loaders don't bring one: free_slots()).
## The hatch opened before it reaches out, shut a few seconds after its last move. Eased motions at a crane's speeds.
## A child "CargoArm" of the ship (made if missing - of(ship)), in the ship's own space; driven by its own _process or
## by step(delta) (the tests', by hand: its process_mode disabled).
##   var Arm := load("res://scripts/world/station/cargo_arm.gd")
##   var arm = Arm.of(ship)              # null: no cargo hatch
##   arm.pick_point()                    # where a container stands on the loader's deck for it (ship space)
##   arm.take_in(container)              # false: busy, or the hold full
##   arm.bring_out()                     # then arm.delivered() - the container at the pick point
##   arm.free_slots() / arm.stocked()    # empty slots / containers in the hold
##   arm.clear() / arm.busy()
## The pick point is level with the hatch's sill: the loader hovers up to it (its deck's top the sill's height - the
## loader's deck, the sill and the hold's floor one level), and the arm sets a container down on that deck's top as the
## loader says it is ("deck_gy", world y - set while it's at the hatch, one source for that height), else on the sill's.
## Metas read: the arm's "deck_gy" (the loader's deck's top, world y), "deck_h" and "floor_gy" (the loader's: its deck
## over its floor, that floor), the ship's "floor_y" (the floor in its space, if the port knows better than its legs).
## Its own state beyond the first version's members (the live-code rule) in metas: "bz" (the bridge's z).
## No class name (the live-code rule: a new script loaded by path).

const SELF := "res://scripts/world/station/cargo_arm.gd"
const LOOK := "res://scripts/world/looks/cargo_arm_look.gd"
const PEC := "res://scripts/world/models/props_ec.gd"
const CONTAINER := "res://scripts/world/looks/container_look.gd"

const TRAVERSE := 0.9        # m/s along the bridge (eased in and out)
const BRIDGE := 1.0          # m/s the bridge along the ship (on short runs)
const BRIDGE_RUN := 20.0     # s at most a run along the ship takes (a long hold's far end)
const HOIST := 0.7           # m/s up and down
const CLAMP_TIME := 1.2      # s the jaws take to lock or let go
const MIN_MOVE := 0.6        # s a move takes at the least
const SHUT_AFTER := 3.0      # s after its last move the hatch shuts
const OPEN_K := 0.98         # the hatch this open before it reaches out
const INSET := 0.6           # (the first version's)
const LEAF_CLEAR := 0.3      # m: the pick point's load clear of the hatch's face (the leaves folded back: the loader's nose clear of the frame)
const HOUSE_OUT := 0.5       # m: the bridge's outer end in from the hull's face (and from the starboard wall: WALL_IN)
const WALL_IN := 0.05        # m: the bridge's ends in from the hold's walls
const END_CLEAR := 0.27      # m: the trolleys kept in from the bridge's inner end (its end beam: 0.15, a trolley's half 0.15)
const SLOT_CARRY := 0.08     # m: a container slid into its slot this far over its place
const TOP_GAP := 0.31        # m: the spreader's bottom, all the way up, under the hatch's top (cables and trolleys over it)
const LEVEL_ROOM := 2.30     # m: a slot level's bottom this far under the hatch's top at least (SLOT_CARRY + its height + the rig)
const ROLL_TIME := 3.5       # (the first version's)
const DOOR_OUT := 0.1        # (the first version's)

var ship: Node3D = null
var _g := {}                 # its frame (_frame): at, y0, zc, size, xr0, xr1, pick_x, lh, n, aisle, slots, cap, the look's numbers
var _sig := ""               # (what its frame was made from: rebuilt when that changes - a new hull, a new hold)
var hx := 0.0                # the spreader's middle (x, ship space)
var lower := 0.0             # how far the spreader's let down from its carrying height (negative: higher)
var jaw := 0.0               # its jaws: 0 open .. 1 locked
var _plan: Array = []        # its moves to make ({k: open / x / z / d / jaw / call, to, ...})
var _mv := {}                # the move under way
var _busy := false
var _idle := 0.0             # s since its last move
var _opened := false         # (it opened the hatch: it shuts it)
var _carry: Node3D = null    # the container it's working
var _out: Node3D = null      # the one it set at the pick point
var _stowed: Array = []      # (the first version's: unused)
var _posed := ""


## The ship's arm (a child "CargoArm", made if missing); null if it has no cargo hatch.
static func of(s: Node3D) -> Node3D:
	if s == null or not s.has_method("cargo_door") or (s.call("cargo_door") as Dictionary).is_empty():
		return null
	var a := s.get_node_or_null("CargoArm") as Node3D
	if a == null:
		a = (load(SELF) as GDScript).new()
		a.name = "CargoArm"
		a.set("ship", s)
		s.add_child(a)
	return a


func _ready() -> void:
	if ship == null:
		ship = get_parent() as Node3D


func _process(delta: float) -> void:
	if has_meta("ec_wait") and (load(PEC) as GDScript).call("ready", str(get_meta("ec_wait"))):
		_parts()   # (the cages made: its parts' meshes now theirs)
		_posed = ""
	step(minf(delta, 0.1))


# --- Its interface -----------------------------------------------------------------------------------------------

## Where a container's bottom middle stands on the loader's deck for it (ship space): beside the hatch, out past the
## open leaf, the loader's deck where it rides; its basis the container's (its length, z, outward: end-on through the
## hatch).
func pick_point() -> Transform3D:
	if not _frame():
		return Transform3D()
	return Transform3D(_basis(), Vector3(_g["pick_x"], _pick_y(), _g["zc"]))


## Takes `container` (reparented to it, where it stands) into the hold - to the first empty slot - and lets go there,
## back to its rest; false if busy or the hold's full (nothing taken).
func take_in(container: Node3D) -> bool:
	if _busy or container == null or not _frame() or free_slots() <= 0:
		return false
	_adopt(container, self)
	_carry = container
	var slot: Vector3 = (_g["slots"] as Array)[stocked()]
	var p := container.position
	var ax := float(_g["ax"])
	_go([{"k": "open"}, {"k": "d", "to": _up()}, {"k": "x", "to": ax}, {"k": "z", "to": _g["zc"]}, {"k": "d", "to": 0.0},
		{"k": "x", "to": p.x}, {"k": "d", "to": _lower_to(p.y + _size().y)},
		{"k": "jaw", "to": 1.0, "align": Transform3D(_basis(), Vector3(p.x, p.y, _g["zc"]))},
		{"k": "call", "f": _grab}, {"k": "d", "to": 0.0}, {"k": "x", "to": ax},
		{"k": "z", "to": slot.z}, {"k": "d", "to": _lower_to(slot.y + SLOT_CARRY + _size().y)}, {"k": "x", "to": slot.x},
		{"k": "d", "to": _lower_to(slot.y + _size().y)}, {"k": "jaw", "to": 0.0}, {"k": "call", "f": _set_down},
		{"k": "d", "to": _up()}, {"k": "x", "to": ax}, {"k": "z", "to": _g["zc"]}, {"k": "d", "to": 0.0}])
	return true


## Brings the last filled slot's container out of the hold and sets it at the pick point (then delivered() gives it);
## false if busy (or no hold).
func bring_out() -> bool:
	if _busy or not _frame() or int(_g["cap"]) <= 0:
		return false
	if stocked() <= 0:   # (asked for one it hasn't: the loaders count - one there all the same, not to leave them waiting)
		_set_count(1)
	var slot: Vector3 = (_g["slots"] as Array)[stocked() - 1]
	var ax := float(_g["ax"])
	set_meta("slot", slot)
	_go([{"k": "open"}, {"k": "d", "to": _up()}, {"k": "x", "to": ax}, {"k": "z", "to": slot.z}, {"k": "x", "to": slot.x},
		{"k": "d", "to": _lower_to(slot.y + _size().y)}, {"k": "call", "f": _from_slot},
		{"k": "jaw", "to": 1.0, "align": Transform3D(_basis(), slot)}, {"k": "call", "f": _grab},
		{"k": "d", "to": _lower_to(slot.y + SLOT_CARRY + _size().y)}, {"k": "x", "to": ax}, {"k": "d", "to": 0.0},
		{"k": "z", "to": _g["zc"]}, {"k": "x", "to": _g["pick_x"]}, {"k": "d", "to": _lower_to(_pick_y() + _size().y)},
		{"k": "jaw", "to": 0.0}, {"k": "call", "f": _deliver}, {"k": "d", "to": 0.0}, {"k": "x", "to": ax}])
	return true


## The container it set at the pick point - till the loader takes it (reparents it); null till then and after.
func delivered() -> Node3D:
	if _out != null and (not is_instance_valid(_out) or _out.get_parent() != self):
		_out = null
	return _out


## Up and in: nothing of it out over the deck beside the hatch (the loader's way clear).
func clear() -> bool:
	if not _frame():
		return true
	return lower < 0.05 and hx + float(_g["cross"]) + 0.2 <= float(_g["at"].x) + 0.3


func busy() -> bool:
	return _busy


## How many containers stand in the hold's slots (the ship's "hold_count").
func stocked() -> int:
	if not _frame():
		return 0
	return clampi(int(ship.get_meta("hold_count", 0)), 0, int(_g["cap"]))


## Empty slots it can fill (0: the hold full - or none).
func free_slots() -> int:
	if not _frame():
		return 0
	return maxi(0, int(_g["cap"]) - stocked())


# --- Its moves ---------------------------------------------------------------------------------------------------

## (Each frame) Its moves made, the hatch kept open while it works and shut after; its parts posed.
func step(delta: float) -> void:
	if ship == null or not _frame():
		return
	if _busy:
		_idle = 0.0
		if _opened:
			ship.call("set_cargo_open", true)   # (held open while it works - whoever else shuts it)
		_run(delta)
	else:
		_idle += delta
		if _opened and _idle > SHUT_AFTER and clear() and not has_meta("deck_gy"):   # (never while a loader's at the hatch: its leaves would sweep its deck)
			ship.call("set_cargo_open", false)
			_opened = false
	_pose()


func _go(plan: Array) -> void:
	_plan = plan
	_mv = {}
	_busy = true


## The move under way stepped on (the instant ones - calls, an open hatch - straight on to the next).
func _run(delta: float) -> void:
	for guard in 12:
		if _mv.is_empty():
			if _plan.is_empty():
				_busy = false
				return
			_mv = _plan.pop_front()
			_start(_mv)
		match str(_mv["k"]):
			"open":
				ship.call("set_cargo_open", true)
				_opened = true
				if float(ship.call("cargo_open_k")) < OPEN_K:
					return
				_mv = {}
			"call":
				(_mv["f"] as Callable).call()
				_mv = {}
			_:
				_mv["t"] = float(_mv["t"]) + delta
				var k := smoothstep(0.0, 1.0, clampf(float(_mv["t"]) / maxf(float(_mv["dur"]), 0.0001), 0.0, 1.0))
				match str(_mv["k"]):
					"x":
						hx = lerpf(float(_mv["from"]), float(_mv["to"]), k)
					"z":
						set_meta("bz", lerpf(float(_mv["from"]), float(_mv["to"]), k))
					"d":
						lower = lerpf(float(_mv["from"]), float(_mv["to"]), k)
					"jaw":
						jaw = lerpf(float(_mv["from"]), float(_mv["to"]), k)
						if _mv.has("align") and is_instance_valid(_carry):   # (the jaws closing square it up)
							_carry.transform = (_mv["xf0"] as Transform3D).interpolate_with(_mv["align"], k)
				if float(_mv["t"]) < float(_mv["dur"]):
					return
				_mv = {}
	return


func _start(mv: Dictionary) -> void:
	mv["t"] = 0.0
	match str(mv["k"]):
		"x":
			mv["from"] = hx
			mv["dur"] = _dur(absf(float(mv["to"]) - hx), TRAVERSE)
		"z":
			mv["from"] = _bz()
			var dz := absf(float(mv["to"]) - _bz())
			mv["dur"] = _dur(dz, maxf(BRIDGE, dz / BRIDGE_RUN))   # (a long hold's far end: the bridge faster on a long run)
		"d":
			mv["from"] = lower
			mv["dur"] = _dur(absf(float(mv["to"]) - lower), HOIST)
		"jaw":
			mv["from"] = jaw
			mv["dur"] = CLAMP_TIME
			if mv.has("align") and is_instance_valid(_carry):
				mv["xf0"] = _carry.transform


## How long a move of `dist` at `speed` takes (none: nothing to move).
func _dur(dist: float, speed: float) -> float:
	return 0.0 if dist < 0.001 else maxf(MIN_MOVE, dist / speed)


## The bridge's z (ship space) - at rest over the hatch.
func _bz() -> float:
	return float(get_meta("bz", _g.get("zc", 0.0)))


## The spreader let down so its bottom sits on a roof at `top` (ship y) - up to its highest (_up) at the most.
func _lower_to(top: float) -> float:
	return maxf(_up(), float(_g["y0"]) + float(_g["su"]) - (top + 0.01))


## The spreader all the way up (empty, crossing the hold's stacks: its jaws over the tallest).
func _up() -> float:
	return float(_g["su"]) - float(_g["su_max"])


## The load locked on: carried with the spreader.
func _grab() -> void:
	if is_instance_valid(_carry):
		_adopt(_carry, get_node("Spreader"))


## Let go in its slot: the hold's now - drawn there by its interior (the ship's "hold_count" one up), this node gone.
func _set_down() -> void:
	var i := stocked()
	if is_instance_valid(_carry):
		var hs: Array = (ship.get_meta("hold_styles", []) as Array).duplicate()   # (its style the slot's now: drawn there as it was carried)
		while hs.size() <= i:
			hs.append(-1)
		hs[i] = int(_carry.get_meta("style", 0))
		ship.set_meta("hold_styles", hs)
		_carry.queue_free()
		_carry = null
	_set_count(i + 1)


## The last filled slot's container taken up: a node of its own where it stands, the hold's count one down.
func _from_slot() -> void:
	var slot: Vector3 = get_meta("slot", Vector3.ZERO)
	var c := _new_container(int((load(CONTAINER) as GDScript).call("hold_styles", ship, stocked())[stocked() - 1]) if stocked() > 0 else 0)
	add_child(c)
	c.transform = Transform3D(_basis(), slot)
	_carry = c
	_set_count(stocked() - 1)


## Let go at the pick point: there for the loader.
func _deliver() -> void:
	if is_instance_valid(_carry):
		_adopt(_carry, self)
		_carry.set_meta("container", true)
		_out = _carry
		_carry = null


## The hold's count set (the ship's "hold_count") and its interior told (redrawn now: hold_changed, if it has one).
func _set_count(n: int) -> void:
	ship.set_meta("hold_count", clampi(n, 0, int(_g["cap"])))
	var inside: Variant = ship.get("interior")
	if inside is Object and is_instance_valid(inside) and (inside as Object).has_method("hold_changed"):
		(inside as Object).call("hold_changed")


## `n` moved under `parent`, where it is.
func _adopt(n: Node3D, parent: Node) -> void:
	var xf := n.global_transform
	if n.get_parent() != null:
		n.get_parent().remove_child(n)
	parent.add_child(n)
	n.global_transform = xf


## A container of style `style` (container_look's mesh and its one paint - as it stood in the hold), its origin its
## bottom middle.
func _new_container(style := 0) -> Node3D:
	var c := Node3D.new()
	c.name = "Container"
	c.set_meta("container", true)
	c.set_meta("style", style)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = (load(CONTAINER) as GDScript).call("mesh_of", style)
	mi.material_override = (load(CONTAINER) as GDScript).call("material")
	c.add_child(mi)
	return c


# --- Its frame and its parts -------------------------------------------------------------------------------------

## Its numbers from the ship's hatch (cargo_door), its hold (the metas) and the container's size - worked out again
## (its parts made again) when any changes; false: no hatch.
func _frame() -> bool:
	if ship == null:
		ship = get_parent() as Node3D
	if ship == null or not ship.has_method("cargo_door"):
		return false
	var door: Dictionary = ship.call("cargo_door")
	if door.is_empty():
		return false
	var size := _container_size()
	var aisle: Dictionary = ship.get_meta("hold_aisle", {})
	var slots: Array = ship.get_meta("hold_slots", [])
	var sig := "%s/%s/%s/%s/%s/%d" % [door["at"], door["w"], door["h"], size, aisle, slots.size()]
	if sig == _sig:
		return true
	var at: Vector3 = door["at"]
	var L := size.z
	var h := float(door["h"])
	if aisle.has("hatch_h"):
		h = minf(h, float(aisle["hatch_h"]))   # (the opening into the hold - lower than the hull's, maybe)
	var f: Dictionary = (load(LOOK) as GDScript).call("frame", h, float(door["w"]), size)
	var g := f.duplicate()
	g["at"] = at
	g["y0"] = at.y
	g["zc"] = at.z
	g["size"] = size
	g["h"] = h
	g["w"] = float(door["w"])
	g["su_max"] = maxf(float(f["su"]), h - TOP_GAP)
	g["pick_x"] = float((door["lip"] as Vector3).x) + LEAF_CLEAR + L * 0.5
	var wall0 := float(aisle.get("wall0", at.x - 2.0 * L))
	var wall1 := float(aisle.get("wall1", at.x))
	g["xr1"] = minf(at.x - HOUSE_OUT, wall1 - WALL_IN)
	g["xr0"] = minf(wall0 + WALL_IN, float(g["xr1"]) - L - 0.4)
	g["lh"] = float(g["xr1"]) - float(g["xr0"])
	g["ax"] = float(aisle.get("x", float(g["xr1"]) - float(f["cross"]) - 0.2))   # (its rest: over the aisle)
	g["hx_min"] = float(g["xr0"]) + END_CLEAR + float(f["cross"])
	var reach := float(g["pick_x"]) + float(f["cross"]) + 0.2 - float(g["xr1"])
	g["n"] = maxi(2, ceili(reach / maxf(float(g["lh"]) - 0.4, 0.5)))
	g["aisle"] = aisle
	# The slots it can work: in fill order, up to the first it can't (too high for its rig, out of its reach).
	var ok: Array = []
	for s: Vector3 in slots:
		if aisle.is_empty() or s.y + LEVEL_ROOM > at.y + h + 0.001 or s.x < float(g["hx_min"]) - 0.001 \
				or s.x + float(f["cross"]) > float(g["xr1"]) + 0.001:
			break
		ok.append(s)
	g["slots"] = ok
	g["cap"] = ok.size()
	var first := _sig == ""
	_g = g
	_sig = sig
	_parts()
	if first or not _busy:
		hx = float(g["ax"])
		lower = 0.0
		set_meta("bz", float(g["zc"]))
	_posed = ""
	return true


## The container's size (container_look.gd's SIZE - x across, y up, z long).
func _container_size() -> Vector3:
	if ResourceLoader.exists(CONTAINER):
		var s = (load(CONTAINER) as GDScript).get("SIZE")
		if s is Vector3:
			return s
	return Vector3(2.2, 1.9, 3.0)


func _size() -> Vector3:
	return _g.get("size", Vector3(2.2, 1.9, 3.0))


## A container's basis here: its length (z) along the ship's x - end-on through the hatch, across the ship in its slot.
func _basis() -> Basis:
	return Basis(Vector3.UP, PI * 0.5)


## The floor the ship stands on (ship y): a loader's word for it (its floor, world y), else the port's, else its legs'
## (its design's ground), else its rest.
func floor_y() -> float:
	if has_meta("floor_gp"):   # (a spaceport's loaders on a world's ground: that floor as a point - its up not the world's y)
		return ship.to_local(get_meta("floor_gp")).y
	if has_meta("floor_gy"):   # (the floor its loaders ride on, world y - what they stand over: the truth)
		var sp := ship.global_position
		return ship.to_local(Vector3(sp.x, float(get_meta("floor_gy")), sp.z)).y
	if ship.has_meta("floor_y"):
		return float(ship.get_meta("floor_y"))
	var lay := ShipRig.layout(ship)
	if lay.has("ground"):
		return float(lay["ground"])
	if ship.has_method("rest_height"):
		return -float(ship.call("rest_height"))
	return -4.4


## The pick point's height (ship y): the loader's deck's top as it says it is while it's at the hatch ("deck_gy" - the
## one source for it: the container set on it, taken off it there), else the sill's - where the loader brings it: its
## deck, the sill and the hold's floor at one level, nothing let down outside.
func _pick_y() -> float:
	if has_meta("deck_gy") and has_meta("deck_gp"):   # (a spaceport's loader on a world's ground: its deck's top as a point)
		return ship.to_local(get_meta("deck_gp")).y
	if has_meta("deck_gy"):
		var sp := ship.global_position
		return ship.to_local(Vector3(sp.x, float(get_meta("deck_gy")), sp.z)).y
	return float(_g["y0"])


func _mat() -> Material:
	var emp := str(ship.get("faction")) if ship.get("faction") != null else ""
	return EmpireKit.mat("hull", emp) if emp != "" else EmpireKit.mat("hull")


## Its parts' nodes (made again for a new frame): the runway (fixed to the ceiling), the bridge's housing, the stages,
## the trolleys, the spreader with its jaws, the cables.
func _parts() -> void:
	var a: Dictionary = _g["aisle"]
	var ceil_gap := float(a.get("ceiling", float(_g["y0"]) + float(_g["h"]) + 0.1)) - float(_g["y0"]) - float(_g["rail_top"])
	var rz0 := minf(float(a.get("z0", _g["zc"])), float(_g["zc"])) - float(_g["zo"])
	var rz1 := maxf(float(a.get("z1", _g["zc"])), float(_g["zc"])) + float(_g["zo"])
	var params := {"h": _g["h"], "w": _g["w"], "size": _g["size"], "lh": _g["lh"], "n": _g["n"],
		"runway": [rz1 - rz0, clampf(ceil_gap, 0.0, 0.3)]}
	var d: Dictionary
	var pec: GDScript = load(PEC)
	if pec.call("use_ec"):   # (the cages made on a worker - props_ec.soon - the old parts till then: _process swaps)
		var key := "arm|" + var_to_str(params)
		var v: Variant = pec.call("soon", key, func():
			var p2 := params.duplicate()
			p2["uncached"] = true
			return (load(LOOK) as GDScript).call("build", 0, p2))
		if v is Dictionary:
			d = v
			remove_meta("ec_wait")
		else:
			d = pec.call("old", func(): return (load(LOOK) as GDScript).call("build", 0, params))
			set_meta("ec_wait", key)
	else:
		remove_meta("ec_wait")
		d = (load(LOOK) as GDScript).call("build", 0, params)
	var mat := _mat()
	for k in get_children():
		if k.name in ["Spreader"] or k == _out or k == _carry:
			continue
		if k is MeshInstance3D or k.name == "Stowed":
			remove_child(k)
			k.queue_free()
	var sp := get_node_or_null("Spreader") as MeshInstance3D
	if sp == null:
		sp = MeshInstance3D.new()
		sp.name = "Spreader"
		add_child(sp)
	for k in sp.get_children():
		if k is MeshInstance3D:
			sp.remove_child(k)
			k.queue_free()
	sp.mesh = d["spreader"]
	sp.material_override = mat
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.visibility_range_end = 300.0
	for j in [["JawsP", "jaws_p"], ["JawsN", "jaws_n"]]:
		var mi := _mi(d[j[1]], mat)
		mi.name = j[0]
		sp.add_child(mi)
	if d.get("runway") is Mesh:
		for e in [["Runway0", float(_g["xr0"]) + 0.35], ["Runway1", float(_g["xr1"]) - 0.35]]:
			var r := _mi(d["runway"], mat)
			r.name = e[0]
			r.position = Vector3(float(e[1]), float(_g["y0"]), (rz0 + rz1) * 0.5)
			add_child(r)
	var h := _mi(d["housing"], mat)
	h.name = "Housing"
	add_child(h)
	for k in (d["stages"] as Array).size():
		var s := _mi(d["stages"][k], mat)
		s.name = "Stage%d" % k
		add_child(s)
	for k in 2:
		var t := _mi(d["trolley"], mat)
		t.name = "Trolley%d" % k
		add_child(t)
	for k in 4:
		var c := _mi(d["cable"], mat)
		c.name = "Cable%d" % k
		add_child(c)


func _mi(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 300.0   # (inside a hull: out of sight far off)
	return mi


## Its parts where its state puts them (only when that changed).
func _pose() -> void:
	var key := "%.4f/%.4f/%.3f/%.4f" % [hx, lower, jaw, _bz()]
	if key == _posed or get_node_or_null("Housing") == null:
		return
	_posed = key
	var o := Vector3(0, float(_g["y0"]), _bz())
	var xr1 := float(_g["xr1"])
	var cx := float(_g["cross"])
	var e := maxf(0.0, hx + cx + 0.2 - xr1)   # (the stages out as far as the outer trolley needs)
	var n := int(_g["n"])
	(get_node("Housing") as Node3D).position = o + Vector3(xr1, 0, 0)
	for k in n:
		var s := get_node_or_null("Stage%d" % k) as Node3D
		if s:
			s.position = o + Vector3(xr1 + e * (k + 1) / n, 0, 0)
	for k in 2:
		(get_node("Trolley%d" % k) as Node3D).position = o + Vector3(hx + (cx if k == 1 else -cx), 0, 0)
	var sp := get_node("Spreader") as Node3D
	sp.position = o + Vector3(hx, float(_g["su"]) - lower, 0)
	var jt := float(_g["jaw_travel"]) * (1.0 - jaw)
	(sp.get_node("JawsP") as Node3D).position = Vector3(0, 0, jt)
	(sp.get_node("JawsN") as Node3D).position = Vector3(0, 0, -jt)
	var top := float(_g["su"]) - lower + float(_g["spread_t"])   # (the cross bars' top: the cables' ends)
	var len := float(_g["trolley_bot"]) - top
	var cz := float(_g["cable_z"])
	for k in 4:
		var c := get_node("Cable%d" % k) as Node3D
		c.visible = len > 0.02
		c.position = o + Vector3(hx + (cx if k % 2 == 1 else -cx), float(_g["trolley_bot"]), cz if k < 2 else -cz)
		c.scale = Vector3(1, maxf(len, 0.01), 1)


## The boxes of its parts and its load (ship space) - the tests' (nothing through the hull, nor through the load).
func boxes() -> Dictionary:
	var out := {}
	for n in _walk(self):
		if n is MeshInstance3D and n.visible and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var xf := ship.global_transform.affine_inverse() * mi.global_transform
			var who := str(mi.name)
			if mi.get_parent() and mi.get_parent().has_meta("container"):
				who = "container:" + str(mi.get_parent().get_instance_id())
			out[who] = xf * mi.get_aabb()
	return out


func _walk(n: Node) -> Array:
	var out: Array = [n]
	for k in n.get_children():
		out.append_array(_walk(k))
	return out
