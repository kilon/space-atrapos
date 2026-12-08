extends Node3D
## A ship's cargo arm (its look: cargo_arm_look.gd) - the gantry in its hold over the cargo hatch that moves the
## port's containers between a hover loader parked beside the hatch and the hold: it opens the hatch, runs its stages
## out through the top of the doorway, lowers its spreader onto the container on the loader's deck, locks its jaws on
## the top corner castings, hoists it up to its carrying height (clear of the open leaf), runs it in, sets it down just
## in from the hatch and lets go, back to its rest over it; or the other way, bringing one out and setting it at the
## pick point for the loader to take. The hatch shut a few seconds after its last move; what it set down in the hold is
## rolled on in out of the doorway's sight when the next one comes, and taken into the hold's stock (freed) once the
## hatch is shut. Its motions eased, at a crane's speeds - a container moved in 8-12 s each way.
## A child "CargoArm" of the ship (made if missing - of(ship)), in the ship's own space; driven by its own _process or
## by step(delta) (the tests', by hand: its process_mode disabled).
##   var Arm := load("res://scripts/world/station/cargo_arm.gd")
##   var arm = Arm.of(ship)              # null: no cargo hatch
##   arm.pick_point()                    # where a container stands on the loader's deck for it (ship space)
##   arm.take_in(container)              # false: busy
##   arm.bring_out()                     # then arm.delivered() - the container at the pick point
##   arm.clear() / arm.busy()
## Metas read: the arm's "deck_h" (a container's bottom over the floor the ship stands on - the loader's deck; 1.0),
## the ship's "floor_y" (that floor in its space, if the port knows better than its legs) and "container_drop" (where a
## container is set down in the hold - its bottom middle, ship space - if the hold's layout says).
## No class name (the live-code rule: a new script loaded by path).

const SELF := "res://scripts/world/station/cargo_arm.gd"
const LOOK := "res://scripts/world/looks/cargo_arm_look.gd"
const CONTAINER := "res://scripts/world/looks/container_look.gd"

const TRAVERSE := 0.9        # m/s along the rails (eased in and out)
const HOIST := 0.7           # m/s up and down
const CLAMP_TIME := 1.2      # s the jaws take to lock or let go
const MIN_MOVE := 0.6        # s a move takes at the least
const SHUT_AFTER := 3.0      # s after its last move the hatch shuts
const OPEN_K := 0.98         # the hatch this open before it reaches out
const INSET := 0.6           # m: a container set down inside - its outer end in from the hull's face
const LEAF_CLEAR := 0.25     # m: the pick point's load clear of the open leaf's edge
const HOUSE_OUT := 0.5       # m: the housing's outer end in from the hull's face
const ROLL_TIME := 3.5       # s a container takes rolling on into the hold (or out of it)
const DOOR_OUT := 0.1        # m its doors' bars and handles stand out at its rear end (+z)

var ship: Node3D = null
var _g := {}                 # its frame (_frame): at, y0, zc, size, xr0, xr1, drop, pick_x, lh, n, the look's numbers
var _sig := ""               # (what its frame was made from: rebuilt when that changes - a new hull, a new container)
var hx := 0.0                # the spreader's middle (x, ship space)
var lower := 0.0             # how far the spreader's let down from its top
var jaw := 0.0               # its jaws: 0 open .. 1 locked
var _plan: Array = []        # its moves to make ({k: open / x / d / jaw / roll / call, to, ...})
var _mv := {}                # the move under way
var _busy := false
var _idle := 0.0             # s since its last move
var _opened := false         # (it opened the hatch: it shuts it)
var _carry: Node3D = null    # the container it's working
var _out: Node3D = null      # the one it set at the pick point
var _stowed: Array = []      # [container, rolled in?] set down in the hold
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
	step(minf(delta, 0.1))


# --- Its interface -----------------------------------------------------------------------------------------------

## Where a container's bottom middle stands on the loader's deck for it (ship space): beside the hatch, out past the
## open leaf, its deck "deck_h" over the floor the ship stands on; its basis the container's (its length, z, outward:
## end-on through the hatch).
func pick_point() -> Transform3D:
	if not _frame():
		return Transform3D()
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(_g["pick_x"], _pick_y(), _g["zc"]))


## Takes `container` (reparented to it, where it stands) and carries it into the hold, sets it down just in from the
## hatch and lets go, back to its rest; false if busy.
func take_in(container: Node3D) -> bool:
	if _busy or container == null or not _frame():
		return false
	_roll_on()
	_adopt(container, self)
	_carry = container
	var p := container.position
	var top := p.y + _size().y
	_go([{"k": "open"}, {"k": "d", "to": 0.0}, {"k": "x", "to": p.x}, {"k": "d", "to": _lower_to(top)},
		{"k": "jaw", "to": 1.0, "align": Transform3D(_basis(), Vector3(p.x, p.y, _g["zc"]))},
		{"k": "call", "f": _grab}, {"k": "d", "to": 0.0}, {"k": "x", "to": _g["drop"]},
		{"k": "d", "to": _lower_to(float(_g["drop_y"]) + _size().y)}, {"k": "jaw", "to": 0.0},
		{"k": "call", "f": _set_down}, {"k": "d", "to": 0.0}, {"k": "x", "to": _g["drop"]}])
	return true


## Brings a container out of the hold and sets it at the pick point (then delivered() gives it); false if busy.
func bring_out() -> bool:
	if _busy or not _frame():
		return false
	var c: Node3D = null
	var rolled := false
	for k in range(_stowed.size() - 1, -1, -1):   # (one it set down, if there is: taken back out)
		if is_instance_valid(_stowed[k][0]):
			c = _stowed[k][0]
			rolled = bool(_stowed[k][1])
			_stowed.remove_at(k)
			break
	for e: Array in _stowed:   # (anything else at the doorway rolled on in)
		if is_instance_valid(e[0]) and not bool(e[1]):
			_roll(e)
	var plan: Array = [{"k": "open"}]
	if c == null:
		c = _new_container()
		add_child(c)
		var shut := float(ship.call("cargo_open_k")) < 0.05   # (behind the shut leaf: there at once; else out of the hold)
		rolled = not shut
		c.transform = Transform3D(_basis(), _drop_at(rolled))
		set_meta("held", maxi(0, int(get_meta("held", 0)) - 1))
	if rolled:
		plan.append({"k": "roll", "who": c, "from": c.position, "to": _drop_at(false)})
	_carry = c
	plan.append_array([{"k": "d", "to": 0.0}, {"k": "x", "to": _g["drop"]}, {"k": "d", "to": _lower_to(float(_g["drop_y"]) + _size().y)},
		{"k": "jaw", "to": 1.0, "align": Transform3D(_basis(), _drop_at(false))}, {"k": "call", "f": _grab},
		{"k": "d", "to": 0.0}, {"k": "x", "to": _g["pick_x"]}, {"k": "d", "to": _lower_to(_pick_y() + _size().y)},
		{"k": "jaw", "to": 0.0}, {"k": "call", "f": _deliver}, {"k": "d", "to": 0.0}, {"k": "x", "to": _g["drop"]}])
	_go(plan)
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
		if _opened and _idle > SHUT_AFTER and clear():
			ship.call("set_cargo_open", false)
			_opened = false
		if not _opened and float(ship.call("cargo_open_k")) < 0.01:
			_stock()
	_rolling(delta)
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
					"d":
						lower = lerpf(float(_mv["from"]), float(_mv["to"]), k)
					"jaw":
						jaw = lerpf(float(_mv["from"]), float(_mv["to"]), k)
						if _mv.has("align") and is_instance_valid(_carry):   # (the jaws closing square it up on its deck)
							_carry.transform = (_mv["xf0"] as Transform3D).interpolate_with(_mv["align"], k)
					"roll":
						if is_instance_valid(_mv["who"]):
							(_mv["who"] as Node3D).position = (_mv["from"] as Vector3).lerp(_mv["to"], k)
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
		"d":
			mv["from"] = lower
			mv["dur"] = _dur(absf(float(mv["to"]) - lower), HOIST)
		"jaw":
			mv["from"] = jaw
			mv["dur"] = CLAMP_TIME
			if mv.has("align") and is_instance_valid(_carry):
				mv["xf0"] = _carry.transform
		"roll":
			mv["dur"] = ROLL_TIME


## How long a move of `dist` at `speed` takes (none: nothing to move).
func _dur(dist: float, speed: float) -> float:
	return 0.0 if dist < 0.001 else maxf(MIN_MOVE, dist / speed)


## The spreader let down so its bottom sits on a roof at `top` (ship y).
func _lower_to(top: float) -> float:
	return maxf(0.0, float(_g["y0"]) + float(_g["su"]) - (top + 0.01))


## The load locked on: carried with the spreader.
func _grab() -> void:
	if is_instance_valid(_carry):
		_adopt(_carry, get_node("Spreader"))


## Let go in the hold: it stays where it's set (the hold's - rolled on in when the next comes).
func _set_down() -> void:
	if is_instance_valid(_carry):
		_adopt(_carry, get_node("Stowed"))
		_stowed.append([_carry, false])
		_carry = null


## Let go at the pick point: there for the loader.
func _deliver() -> void:
	if is_instance_valid(_carry):
		_adopt(_carry, self)
		_carry.set_meta("container", true)
		_out = _carry
		_carry = null


## Whatever it set down at the doorway rolled on in (out of the way of the next), anything rolled in before taken
## into the hold's stock.
func _roll_on() -> void:
	for e: Array in _stowed.duplicate():
		if not is_instance_valid(e[0]):
			_stowed.erase(e)
		elif bool(e[1]):
			_stowed.erase(e)
			(e[0] as Node3D).queue_free()
			set_meta("held", int(get_meta("held", 0)) + 1)
		else:
			_roll(e)


func _roll(e: Array) -> void:
	e[1] = true
	var c := e[0] as Node3D
	c.set_meta("roll", [c.position, _drop_at(true), 0.0])


## (Each frame) The containers rolling on into the hold (its floor's rollers).
func _rolling(delta: float) -> void:
	for e: Array in _stowed:
		var c := e[0] as Node3D
		if not is_instance_valid(c) or not c.has_meta("roll"):
			continue
		var r: Array = c.get_meta("roll")
		r[2] = minf(1.0, float(r[2]) + delta / ROLL_TIME)
		c.position = (r[0] as Vector3).lerp(r[1], smoothstep(0.0, 1.0, r[2]))
		if float(r[2]) >= 1.0:
			c.remove_meta("roll")


## The hatch shut: what it set down taken into the hold's stock (freed; counted in its meta "held").
func _stock() -> void:
	for e: Array in _stowed:
		if is_instance_valid(e[0]):
			(e[0] as Node3D).queue_free()
			set_meta("held", int(get_meta("held", 0)) + 1)
	_stowed.clear()


## `n` moved under `parent`, where it is.
func _adopt(n: Node3D, parent: Node) -> void:
	var xf := n.global_transform
	if n.get_parent() != null:
		n.get_parent().remove_child(n)
	parent.add_child(n)
	n.global_transform = xf


## A container (container_look's mesh in the ship's paint), its origin its bottom middle.
func _new_container() -> Node3D:
	var c := Node3D.new()
	c.name = "Container"
	c.set_meta("container", true)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	if ResourceLoader.exists(CONTAINER):
		mi.mesh = (load(CONTAINER) as GDScript).call("build", randi(), {})["mesh"]
	else:
		var bm := BoxMesh.new()
		bm.size = _size()
		mi.mesh = bm
		mi.position.y = _size().y * 0.5
	mi.material_override = _mat()
	c.add_child(mi)
	return c


# --- Its frame and its parts -------------------------------------------------------------------------------------

## Its numbers from the ship's hatch (cargo_door) and the container's size - worked out again (its parts made again)
## when either changes; false: no hatch.
func _frame() -> bool:
	if ship == null:
		ship = get_parent() as Node3D
	if ship == null or not ship.has_method("cargo_door"):
		return false
	var door: Dictionary = ship.call("cargo_door")
	if door.is_empty():
		return false
	var size := _container_size()
	var drop: Vector3 = ship.get_meta("container_drop", Vector3.INF)
	var sig := "%s/%s/%s/%s/%s" % [door["at"], door["w"], door["h"], size, drop]
	if sig == _sig:
		return true
	var at: Vector3 = door["at"]
	var L := size.z
	var LL := (load(LOOK) as GDScript)
	var f: Dictionary = LL.call("frame", float(door["h"]), float(door["w"]), size)
	var g := f.duplicate()
	g["at"] = at
	g["y0"] = at.y
	g["zc"] = at.z
	g["size"] = size
	g["h"] = float(door["h"])
	g["w"] = float(door["w"])
	g["drop"] = drop.x if drop != Vector3.INF else at.x - INSET - L * 0.5 - DOOR_OUT
	g["drop_y"] = drop.y if drop != Vector3.INF else at.y + 0.02   # (on the passage's floor, its hazard strips)
	g["pick_x"] = float((door["lip"] as Vector3).x) + LEAF_CLEAR + L * 0.5
	g["xr1"] = at.x - HOUSE_OUT
	g["xr0"] = minf(float(g["drop"]) - float(f["cross"]) - 0.25, float(g["xr1"]) - L - 0.2)
	g["lh"] = float(g["xr1"]) - float(g["xr0"])
	var reach := float(g["pick_x"]) + float(f["cross"]) + 0.2 - float(g["xr1"])
	g["n"] = maxi(2, ceili(reach / (float(g["lh"]) - 0.4)))
	var first := _sig == ""
	_g = g
	_sig = sig
	_parts()
	if first:
		hx = float(g["drop"])
		lower = 0.0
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


## A container's basis here: its length (z) along the ship's x - end-on through the hatch, its doors outward.
func _basis() -> Basis:
	return Basis(Vector3.UP, PI * 0.5)


## Where it sets a container down in the hold (its bottom middle); `rolled`: rolled on in, out of the doorway's sight.
func _drop_at(rolled: bool) -> Vector3:
	var p := Vector3(float(_g["drop"]), float(_g["drop_y"]), float(_g["zc"]))
	if rolled:
		p.x = maxf(p.x - _size().z - 0.6, minf(p.x, -float(_g["at"].x) + 0.5 + _size().z * 0.5))   # (no further than the far flank)
	return p


## The floor the ship stands on (ship y): the port's word for it, else its legs' (its design's ground), else its rest.
func floor_y() -> float:
	if ship.has_meta("floor_y"):
		return float(ship.get_meta("floor_y"))
	var lay := ShipRig.layout(ship)
	if lay.has("ground"):
		return float(lay["ground"])
	if ship.has_method("rest_height"):
		return -float(ship.call("rest_height"))
	return -4.4


## The pick point's height: the loader's deck "deck_h" over the floor - no higher than it carries (under the hatch's
## sill, a deck it reaches down to).
func _pick_y() -> float:
	return minf(floor_y() + float(get_meta("deck_h", 1.0)), float(_g["y0"]) + float(_g["carry"]))


func _mat() -> Material:
	var emp := str(ship.get("faction")) if ship.get("faction") != null else ""
	return EmpireKit.mat("hull", emp) if emp != "" else EmpireKit.mat("hull")


## Its parts' nodes (made again for a new frame): the housing, the stages, the trolleys, the spreader with its jaws,
## the cables; "Stowed" (what it set down in the hold).
func _parts() -> void:
	var d: Dictionary = (load(LOOK) as GDScript).call("build", 0, {"h": _g["h"], "w": _g["w"], "size": _g["size"], "lh": _g["lh"], "n": _g["n"]})
	var mat := _mat()
	for k in get_children():
		if k.name in ["Stowed", "Spreader"] or k == _out or k == _carry:
			continue
		if k is MeshInstance3D:
			remove_child(k)
			k.queue_free()
	if get_node_or_null("Stowed") == null:
		var s := Node3D.new()
		s.name = "Stowed"
		add_child(s)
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
	var key := "%.4f/%.4f/%.3f" % [hx, lower, jaw]
	if key == _posed or get_node_or_null("Housing") == null:
		return
	_posed = key
	var o := Vector3(0, float(_g["y0"]), float(_g["zc"]))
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
