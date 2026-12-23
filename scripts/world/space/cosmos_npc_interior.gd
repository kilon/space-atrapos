class_name CosmosNpcInterior
extends Node3D
## A ship's insides, walkable - made when you come near one down in a port
## (on a worker), fitted to its hull: its fuselage sliced across every metre, each
## slice's room as wide and as high as the hull leaves there (a little in from
## its skin), from the door at the top of its stern ramp forward as far as
## there's room to stand. The boarding bay at the door (an airlock: lockers, a
## bench, an inner door that slides open before you and shuts behind); two decks
## where the hull's tall enough - the engine room and the cargo hold under, the
## crew's quarters (bunks) and the bridge at the front (consoles, the pilot's seat)
## over, a stair and a lift between them (meta "up": the upper deck's layout; its
## lift's platform and gates children of their own, LiftPlatform / LiftGate0-1);
## else one, its rooms in a row - TraderInteriorLook. The doorway's the
## hull's own (its door lets down as the ramp: ShipKit, ShipRig). A deck for the walker as
## CosmosShipInterior's and CosmosHangar's are: floor_y, ceiling_y, confine - at the
## level of the point asked about (its y). Its hold's containers: places the ship is told of (metas "hold_slots",
## "hold_aisle", "hold_count" - the cargo arm's), drawn as many as it holds (a child "HoldContainers").
## In the ship's own space (a child of it, unmoved).

const SLICE := TraderInteriorLook.SLICE
const CREW := preload("res://scripts/world/life/ship_crew.gd")
const CABIN_DOORS := preload("res://scripts/world/space/cabin_doors.gd")   # (its crew rooms' doors: a child "CabinDoors")
const DOOR_HW := TraderInteriorLook.DOOR_HW
const DOOR_H := TraderInteriorLook.DOOR_H
const MAX_HW := TraderInteriorLook.MAX_HW
const HEAD := TraderInteriorLook.HEAD

var ship: Node3D
var emp := ""
var built := false
var ok := false               # (rooms fitted - a hull too slight for any: no way in)
var sill := 0.0               # the floor (the ramp's top)
var z_aft := 0.0              # the door, at the ramp's hinge
var z_fore := 0.0
var z0 := 0.0                 # slice 0's aft... its fore edge (hws[i]: [z0 + i, z0 + i + 1])
var hws: Array = []
var ceils: Array = []
var walls: Array = []         # the rooms' partitions (z)
var rooms: Array = []         # [name, z fore, z aft]
var blocks: Array = []        # furniture: [x0, z0, x1, z1]
var seat_pos := Vector3.INF   # the passenger seat beside the pilot's (its sitting point), if there's room for one
var seat := {"face": Vector3(0, 0, -1), "kind": "sit", "who": null}   # (the walker's seat: facing the nose)
var pilot_pos := Vector3.INF  # the pilot's seat at the consoles (its sitting point) - its own pilot's, never the walker's
var pilot_seat := {"face": Vector3(0, 0, -1), "kind": "sit", "who": null}
var ramp_hw := 1.2
var foot := Vector3.ZERO      # the ramp's foot (ship space)
var ramp_lift := 0.02         # the ramp's walked face over the line from its hinge to its foot
var door := AABB()            # the doorway through the hull (ship space: its solid's - CosmosHullGrid - cut out while the ramp's down)
var door_h := DOOR_H          # the stern doorway's height
var lock_z := INF             # the inner door (the boarding bay's fore wall) - INF: a single cabin, none
var _leaves: Array = []       # its two leaves, sliding apart
var _lock_k := 0.0            # (0 shut .. 1 open)
var _hull: MeshInstance3D
var _task := -1
var _out := {}
var _lights: Array = []
var _light_t := 0.0


func setup(s: Node3D, e: String) -> void:
	ship = s
	emp = e
	name = "Interior"
	var rng = s.get("_rng")   # (the Live Editor's edits: this hull - its kind and seed shape the rooms)
	set_meta("edit_key", "interior/%s/%s/%d" % [e, str(s.get("hull_kind")), int(rng.seed) if rng is RandomNumberGenerator else 0])
	_hull = hull_of(s)
	var info: Dictionary = s.call("ramp_info") if s.has_method("ramp_info") else {}
	if _hull == null or info.is_empty():
		built = true
		return
	foot = info["foot"]
	door_h = info["h"]
	var args := args_of(s, _hull)
	sill = args[3]
	z_aft = args[4]
	ramp_hw = args[5]
	var out := {}
	_out = out   # (the job writes only into this - never into the interior, which may be gone: let go, not waited for)
	_task = Jobs.add(CosmosNpcInterior._job.bind(out, args), s is CosmosShip, "trader interior")   # (your own ship's: soon)


static func _job(out: Dictionary, args: Array) -> void:
	out.merge(_make(args), true)


## The look's inputs from a ship (its hull mesh `hull`, its doorway - CosmosNpcShip.ramp_info): [its
## fuselage's triangles, their frame in the ship's, its box, the sill, the door's z, its half width, its height, its
## cargo hatch, its windows].
static func args_of(s: Node3D, hull: MeshInstance3D) -> Array:
	var info: Dictionary = s.call("ramp_info")
	return [hull.mesh.get_meta("shell"), Transform3D.IDENTITY, s.call("_hull_box"), float(info["sill"]), float(info["z"]), float(info["hw"]), float(info["h"]), ShipRig.layout(s).get("hatch", {}), ShipRig.layout(s).get("ports", []),
		ShipRig.layout(s).get("canopy", {})]


## The ship's hull mesh the rooms are fitted into (the one carrying its triangles).
static func hull_of(s: Node3D) -> MeshInstance3D:
	for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.mesh.has_meta("shell"):
			return mi
	return null


## (A worker) Its rooms' layout and mesh: TraderInteriorLook's (edited in Morpheas).
static func _make(args: Array) -> Dictionary:
	return TraderInteriorLook.make(args)


func _exit_tree() -> void:
	if _task >= 0:
		Jobs.drop(_task)   # (leaving - a jump, a ship gone: not waited for, collected once done - a wait here was a 360 ms frame)
		_task = -1


func _process(delta: float) -> void:
	if _task >= 0:
		if not Jobs.done(_task):
			return
		Jobs.wait(_task)
		_task = -1
		_finish()
	if built and str(get_meta("plan", "")) != TraderInteriorLook.PLAN and not _aboard_now() and not _crewed():
		_remake()   # (made by older code: made again, while no one's aboard - live code)
		return
	var eye := get_viewport().get_camera_3d()
	if eye != null and eye.global_position.distance_squared_to(global_position) > 14400.0:   # (120 m off and more: its crew and doors 15 times a second)
		delta = (load("res://scripts/core/pace.gd") as GDScript).due(self, delta, 15.0)
		if delta <= 0.0:
			return
	_lift_process(delta)
	_hold_redraw()
	CREW.tick(self, emp, delta)   # (its crew: made as you come near, let go as you leave)
	CABIN_DOORS.tick(self, delta)   # (its cabins' doors: made if missing, open before whoever comes up to them)
	_light_t -= delta
	if _light_t <= 0.0 and not _lights.is_empty():   # (its lamps lit only with you aboard - from outside, their strips glow through the door)
		_light_t = 0.25
		var c: Node = ship.get("cosmos") if ship else null
		var w: Node = c.get("walker") if c else null
		var aboard: bool = w != null and w.get("deck") == self
		for o: OmniLight3D in _lights:
			o.visible = aboard
	_lock_step(delta)


const LAMP_PITCH := 7.0   # m: a lamp down each room every this far (its rooms' lamps - CosmosNpcInterior._finish)
const LAMPS_MAX := 26.0   # (at most about this many along a ship's rooms - the longest's further apart)


## A lamp of its rooms' (lit only with you aboard - _process): at `at`, reaching `reach` m; no shadows.
func _lamp(at: Vector3, reach: float, energy: float, col: Color) -> void:
	var o := OmniLight3D.new()
	o.position = at
	o.omni_range = reach
	o.omni_attenuation = 0.9
	o.light_energy = energy
	o.light_color = col
	o.shadow_enabled = false
	o.visible = false
	add_child(o)
	_lights.append(o)


## The inner door: its leaves slide apart as someone comes up to it (you; its own people while the ramp's
## down - it stands open in port), and shut again.
func _lock_step(delta: float) -> void:
	if _leaves.is_empty():
		return
	var open := ramp_open()
	if not open:
		var c: Node = ship.get("cosmos") if ship else null
		var w: Node3D = c.get("walker") if c else null
		if w != null and w.get("deck") == self:
			var l := to_local(w.global_position)
			open = absf(l.z - lock_z) < 2.4 and absf(l.x) < DOOR_HW + 1.2
	var to := 1.0 if open else 0.0
	if is_equal_approx(_lock_k, to):
		return
	_lock_k = move_toward(_lock_k, to, delta * float((load("res://scripts/world/life/more_clips.gd") as GDScript).call("door_rate", "door_airlock", to > 0.5, 1.6)))
	var k := float((load("res://scripts/world/life/more_clips.gd") as GDScript).call("door_shape", "door_airlock", _lock_k, to > 0.5, smoothstep(0.0, 1.0, _lock_k)))   # (the clip saved in the Animation editor, else the ease)
	for i in 2:
		(_leaves[i] as Node3D).position.x = (1.0 if i == 0 else -1.0) * k * (DOOR_HW - 0.06)


func _finish() -> void:
	built = true
	set_meta("plan", TraderInteriorLook.PLAN)
	if _out.is_empty():
		_hold_contract()   # (no rooms: no places for containers)
		return
	ok = true
	set_meta("up", _out.get("up", {}))
	set_meta("decks", _out.get("decks", []))
	set_meta("posts", _out.get("posts", []))   # (its crew's stations: TraderInteriorLook._post - ShipCrew)
	for k in ["z_fore", "z0", "hws", "ceils", "walls", "rooms", "blocks"]:
		set(k, _out[k])
	_hold_contract()
	SolidsEdit.installed(self)   # (its furniture as edited in the Live Editor, if it was)
	seat_pos = _out.get("seat", Vector3.INF)
	pilot_pos = _out.get("pilot", Vector3.INF)
	var nz: Dictionary = _out.get("nose", {})
	set_meta("nose", nz)   # (the bridge's cockpit under the glass - walked into from its deck: nose())
	set_meta("eye", _out.get("eye", Vector3.INF))   # (the pilot's eyes in his seat - first person flying: CosmosShip.pilot_eye)
	if not nz.is_empty():   # (its seats and console where they stand in the bridge's room itself: kept clear of there too)
		var kb := int(nz["k"])
		for b: Array in nz["blocks"]:
			if float(b[3]) > float(nz["z1"]):
				(blocks if kb == 0 else (_decks()[kb - 1]["blocks"] as Array)).append(b)
	var tunnel: float = _out["tunnel"]
	var mi := MeshInstance3D.new()
	mi.name = "Rooms"
	mi.mesh = _out["mesh"]
	mi.material_override = EmpireKit.mat("inside", emp)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var up := _up()
	var lit: Array = rooms.map(func(r): return [r, 0])
	for k in _decks().size():
		lit.append_array((_decks()[k]["rooms"] as Array).map(func(r): return [r, k + 1]))
	var total := 0.0
	for e: Array in lit:
		total += float(e[0][2]) - float(e[0][1])
	var pitch := maxf(LAMP_PITCH, total / LAMPS_MAX)   # (a lamp every so many metres down each room - fewer, further apart, on the longest ships)
	for e: Array in lit:
		var r: Array = e[0]
		var n := maxi(1, roundi((float(r[2]) - float(r[1])) / pitch))
		var step := (float(r[2]) - float(r[1])) / n
		for j in n:
			var zm := float(r[1]) + (j + 0.5) * step
			var ch := _deck_ceil(int(e[1]), zm) - deck_y(int(e[1]))   # (a tall hold's: reaching its floor)
			_lamp(Vector3(0, _deck_ceil(int(e[1]), zm) - 0.35, zm), maxf(maxf(step * 1.15, 6.0), ch + 3.5), 1.15 if ch < 4.0 else 1.6, Color(1.0, 0.86, 0.68) if r[0] != "Bridge" else Color(0.85, 0.92, 1.0))
	if not nz.is_empty() and not (nz["hws"] as Array).is_empty():   # (the cockpit's: under the glass, over the seats)
		var zm := (float(nz["z0"]) + float(nz["z1"])) * 0.5
		_lamp(Vector3(0, TraderInteriorLook.nose_floor(nz, zm) + 2.1, zm), maxf(float(nz["z1"]) - float(nz["z0"]), 5.0) + 2.0, 1.0, Color(0.85, 0.92, 1.0))
	var lf: Array = up.get("lift", [])
	if not lf.is_empty():   # (the lift's landings: a lamp before its gate on every deck)
		var lv := ShipInteriorLook.lift_levels(lf)
		var zl := (float(lf[2]) + float(lf[3])) * 0.5
		var xl := float(lf[0]) - 1.0 if float(lf[6]) < 0.0 else float(lf[1]) + 1.0
		for k in lv.size():
			_lamp(Vector3(xl, _deck_ceil(k, zl) - 0.3, zl), 4.5, 0.9, Color(1.0, 0.9, 0.75))


	if not up.is_empty():
		_lift_build()
	# The inner door's leaves.
	lock_z = float(_out.get("lock", INF))
	if lock_z < INF and _out.get("leaf") != null:
		for sx in [1.0, -1.0]:
			var leaf := MeshInstance3D.new()
			leaf.name = "InnerDoor"
			leaf.mesh = _out["leaf"]
			leaf.material_override = EmpireKit.mat("inside", emp)
			leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			leaf.position = Vector3(0, sill, lock_z)
			leaf.rotation.y = 0.0 if sx > 0.0 else PI   # (the other leaf: turned round, not mirrored - its faces stay outward)
			add_child(leaf)
			_leaves.append(leaf)
	# The doorway through the hull: over the ramp's top, from just inside the stern out past it.
	var lo := Vector3(-ramp_hw - 0.05, sill - 0.4, minf(tunnel, z_aft - 0.6) - 0.4)
	var hi := Vector3(ramp_hw + 0.05, sill + door_h + 0.25, z_aft + 40.0)
	door = AABB(lo, hi - lo)
	add_to_group("cam_solid")   # (its walls between rooms stop the camera - aboard: cam_hit)
	set_meta("cam_reach", 120.0)


# --- Its hold's containers (the ship's metas: the cargo arm's contract - cargo_arm.gd) ---------------------------------

## (Built) Its hold's containers' places on the ship (its own space): "hold_slots" (each container's bottom middle,
## its length across the ship - Basis(UP, PI / 2) - in the order they fill: TraderInteriorLook._slots), "hold_aisle"
## (the arm's way: {x, x0, x1, z0, z1, floor, ceiling, hatch_z, hatch_h, wall0, wall1}), "hold_count" (how many stand in
## them - the first so many; kept if the ship has one, else its hold's own share) - none: [] / {} / 0.
func _hold_contract() -> void:
	if ship == null:
		return
	var hd := {}
	for h: Dictionary in _out.get("holds", []):
		if not (h.get("slots", []) as Array).is_empty():
			hd = h
			break
	var slots: Array = hd.get("slots", [])
	ship.set_meta("hold_slots", slots)
	ship.set_meta("hold_aisle", hd.get("aisle", {}))
	ship.set_meta("hold_count", clampi(int(ship.get_meta("hold_count", hd.get("count", 0))), 0, slots.size()))
	if ship.has_meta("container_drop"):
		ship.remove_meta("container_drop")   # (the old single drop spot: the places now)
	if has_meta("hold_drawn"):
		remove_meta("hold_drawn")   # (its containers drawn again)
	_hold_redraw()


## The ship's "hold_count" changed (the cargo arm's set a container down or taken one out): drawn as it is now.
func hold_changed() -> void:
	_hold_redraw()


## (Each frame - and hold_changed) The containers standing in its hold drawn as the ship's "hold_count" has it, each in
## its own style ("hold_styles") and the containers' one paint (ContainerLook.draw: "HoldContainers0".."2", made if
## missing - redrawn only when that changes), the lowest level's in the walker's way (meta "hold_blocks").
func _hold_redraw() -> void:
	if ship == null or not ok:
		return
	var slots: Array = ship.get_meta("hold_slots", [])
	var n := clampi(int(ship.get_meta("hold_count", 0)), 0, slots.size())
	var CL := load("res://scripts/world/looks/container_look.gd")
	var styles: Array = CL.call("hold_styles", ship, n)
	var key := "%d/%s" % [n, str(styles)]
	if str(get_meta("hold_drawn", "")) == key:
		return
	set_meta("hold_drawn", key)
	var old := get_node_or_null("HoldContainers")   # (the one paint they all had before: drawn again as the port's own - ContainerLook.draw)
	if old:
		remove_child(old)
		old.queue_free()
	var c := ShipInteriorLook.CONTAINER
	var xfs: Array = []
	var hb: Array = []
	for i in n:
		var p: Vector3 = slots[i]
		xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5), p))
		if absf(p.y - sill) < 0.1:
			hb.append([p.x - c.z * 0.5 - 0.05, p.z - c.x * 0.5 - 0.05, p.x + c.z * 0.5 + 0.05, p.z + c.x * 0.5 + 0.05])
	CL.call("draw", self, "HoldContainers", xfs, styles)   # (the port's containers, as they came off the arm: their own look and paint)
	set_meta("hold_blocks", hb)


# --- The walker's deck --------------------------------------------------------------------

func _slice(z: float) -> int:
	return clampi(int(floor((z - z0) / SLICE)), 0, hws.size() - 1)


func _hw_at(z: float, m := 0.0) -> float:
	return minf(float(hws[_slice(z - m)]), float(hws[_slice(z + m)]))


func _ceil_at(z: float) -> float:
	return float(ceils[_slice(z)])


## Off the ship, at `l` (its space): stepping onto its ramp - over it, no lower than
## a step under its top face (from its foot, or from the side where it's low).
func steps_on(l: Vector3) -> bool:
	if not ok or not ramp_open() or absf(l.x) > ramp_hw or l.z < z_aft or l.z > foot.z + 0.8:
		return false
	var f := floor_y(Vector3(0, 0, minf(l.z, foot.z)))
	return l.y > f - 0.7 and l.y < f + 1.5


func on_ramp(l: Vector3) -> bool:
	return l.z > z_aft and ramp_open()


## Its ramp down (in port): the door at its top open.
func ramp_open() -> bool:
	return ship != null and float(ship.get("_ramp_k")) > 0.5


func floor_y(l: Vector3) -> float:
	if on_ramp(l):
		return lerpf(sill, foot.y + ramp_lift, clampf((l.z - z_aft) / maxf(foot.z - z_aft, 0.1), 0.0, 1.0))   # (its top face, not its middle)
	if in_nose(l):
		return TraderInteriorLook.nose_floor(nose(), l.z)
	if _decks().is_empty():
		return sill
	if ShipInteriorLook.on_lift(lift_w(), l, lift_y()):
		return lift_y()
	var st := _stair_at(l)
	if not st.is_empty():
		return ShipInteriorLook.stair_y(st, l.z)
	return deck_y(level_of(l))


func ceiling_y(l: Vector3) -> float:
	if on_ramp(l) or not ok:
		return floor_y(l) + 3.2
	if in_nose(l):
		var n := nose()
		var nc: Array = n.get("heads", n["ceils"])   # (its headroom along its middle: under the glass, the glass)
		return float(nc[clampi(int(floor((l.z - float(n["z0"])) / SLICE)), 0, nc.size() - 1)])
	var ds := _decks()
	if ds.is_empty():
		return _ceil_at(l.z)
	if ShipInteriorLook.in_shaft(lift_w(), l):
		return _deck_ceil(ds.size(), l.z)
	var k := level_of(l)
	for j in ds.size():   # (in a stairwell: up to the ceiling of the deck it climbs to)
		if ShipInteriorLook.over_stair(ds[j]["stair"], l) and j + 1 >= k:
			return _deck_ceil(j + 1, l.z)
	return _deck_ceil(k, l.z)


# --- The bridge's cockpit under the canopy (meta "nose": TraderInteriorLook._nose) -------------------------------------

## The cockpit: forward of the bridge's room, open to it, under the glass - {} none (a hull without glass, or made by
## older code).
func nose() -> Dictionary:
	return get_meta("nose", {})


## `l` in the cockpit (forward of the bridge's room, on its floor or its stair - up to its seats' dais).
func in_nose(l: Vector3) -> bool:
	var n := nose()
	if n.is_empty() or (n["hws"] as Array).is_empty() or l.z >= float(n["z1"]) or l.z < float(n["z0"]) - 0.6:
		return false
	var f := TraderInteriorLook.nose_floor(n, l.z)
	return l.y > f - 0.8 and l.y < f + 1.7


## The cockpit's width (half) at `z`, `m` either side of it.
func _nose_hw(z: float, m := 0.0) -> float:
	var n := nose()
	var h: Array = n["hws"]
	var z0n := float(n["z0"])
	return minf(float(h[clampi(int(floor((z - m - z0n) / SLICE)), 0, h.size() - 1)]), float(h[clampi(int(floor((z + m - z0n) / SLICE)), 0, h.size() - 1)]))


## The way from the bridge's room into the cockpit (half its width) - 0: none (too low to walk into: its seats reached
## from the room).
func nose_way() -> float:
	var n := nose()
	if n.is_empty() or (n["hws"] as Array).is_empty() or not bool(n.get("walk", true)):
		return 0.0
	var k := int(n["k"])
	var rw := float(hws[0]) if k == 0 else float((_decks()[k - 1]["hws"] as Array)[0])
	return minf(rw, float((n["hws"] as Array).back()))


## `p` kept in the cockpit, `m` in from its sides and its seats and console.
func _confine_nose(p: Vector3, m: float) -> Vector3:
	var n := nose()
	p.z = maxf(p.z, float(n["z0"]) + m)
	var hw := maxf(_nose_hw(p.z, m) - m, 0.05)
	p.x = clampf(p.x, -hw, hw)
	for b: Array in n["blocks"]:
		p = ShipInteriorLook.push_out_of(b, p, m)
	hw = maxf(_nose_hw(p.z, m) - m, 0.05)
	p.x = clampf(p.x, -hw, hw)
	p.z = maxf(p.z, float(n["z0"]) + m)
	return p


# --- Its decks (meta "decks": TraderInteriorLook._decks' - over the lower one; "up" the first) -------------------

func _up() -> Dictionary:
	return get_meta("up", {})


func _decks() -> Array:
	var ds: Array = get_meta("decks", [])
	if ds.is_empty() and not _up().is_empty():
		return [_up()]
	return ds


## How many decks it has (the lower one counted).
func deck_count() -> int:
	return _decks().size() + 1


## Deck `k`'s floor (0 the lower, the door's).
func deck_y(k: int) -> float:
	return sill if k <= 0 else float(_decks()[mini(k, _decks().size()) - 1]["y"])


## Which deck `l` is on: 0 the lower (the door's), up from there (by its height - on a stair, the nearer).
func level_of(l: Vector3) -> int:
	if in_nose(l):
		return int(nose()["k"])
	var k := 0
	for j in _decks().size():
		if l.y > (deck_y(j) + deck_y(j + 1)) * 0.5 + 0.2:
			k = j + 1
	return k


## Deck `k`'s ceiling at `z` (the lower deck's: its slices').
func _deck_ceil(k: int, z: float) -> float:
	if k <= 0:
		return _ceil_at(z)
	var d: Dictionary = _decks()[mini(k, _decks().size()) - 1]
	var c: Array = d["ceils"]
	return float(c[clampi(int(floor((z - float(d["z0"])) / SLICE)), 0, c.size() - 1)])


## Deck `k`'s width (half) at `z`, `m` either side of it.
func _deck_hw(k: int, z: float, m := 0.0) -> float:
	var n := nose()
	if not n.is_empty() and k == int(n["k"]) and z < float(n["z1"]) and not (n["hws"] as Array).is_empty():
		return _nose_hw(z, m)
	if k <= 0:
		return _hw_at(z, m)
	var d: Dictionary = _decks()[mini(k, _decks().size()) - 1]
	var h: Array = d["hws"]
	var z0u := float(d["z0"])
	return minf(float(h[clampi(int(floor((z - m - z0u) / SLICE)), 0, h.size() - 1)]), float(h[clampi(int(floor((z + m - z0u) / SLICE)), 0, h.size() - 1)]))


func _up_ceil(z: float) -> float:
	return _deck_ceil(1, z)


func _up_hw(z: float, m := 0.0) -> float:
	return _deck_hw(1, z, m)


## The stair up to deck `k` from the one under it (the walker's form: [x from, x to, z top, z foot, y foot, y top]) -
## [] none.
func stair_to(k: int) -> Array:
	var ds := _decks()
	return ds[k - 1]["stair"] if k >= 1 and k <= ds.size() else []


## Its first stair (up from the lower deck) - [] one deck.
func stair_w() -> Array:
	return stair_to(1)


## The stair `l` is on - [] none.
func _stair_at(l: Vector3) -> Array:
	for d: Dictionary in _decks():
		if ShipInteriorLook.on_stair(d["stair"], l, 0.6):
			return d["stair"]
	return []


## Its lift ([x from, x to, z from, z to, y lowest, y highest, its open side, every deck's y]) - [] one deck.
func lift_w() -> Array:
	return _up().get("lift", [])


## Its lift's platform's height.
func lift_y() -> float:
	return float(get_meta("lift_y", sill))


## Its lift sent to deck `k` (the interact key's, a crewman's).
func lift_go(k: int) -> void:
	if not lift_w().is_empty():
		set_meta("lift_call", deck_y(clampi(k, 0, _decks().size())))


## You aboard (walking its decks)?
func _aboard_now() -> bool:
	var c: Node = ship.get("cosmos") if ship else null
	var w: Node = c.get("walker") if c else null
	return w != null and is_instance_valid(w) and w.get("deck") == self


## Its lift's platform and the gates at its openings, a deck each (children of their own, made if missing).
func _lift_build() -> void:
	var lf := lift_w()
	var w := float(lf[1]) - float(lf[0])
	var dd := float(lf[3]) - float(lf[2])
	if not has_meta("lift_y"):
		set_meta("lift_y", sill)
		set_meta("lift_to", sill)
	var plat := get_node_or_null("LiftPlatform") as MeshInstance3D
	if plat == null:
		plat = MeshInstance3D.new()
		plat.name = "LiftPlatform"
		plat.mesh = ShipInteriorLook.lift_platform(w, dd, float(lf[6]))
		plat.material_override = EmpireKit.mat("inside", emp)
		plat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(plat)
	plat.position = Vector3((float(lf[0]) + float(lf[1])) * 0.5, lift_y(), (float(lf[2]) + float(lf[3])) * 0.5)
	var lv := ShipInteriorLook.lift_levels(lf)
	for k in lv.size():
		var g := get_node_or_null("LiftGate%d" % k) as MeshInstance3D
		if g == null:
			g = MeshInstance3D.new()
			g.name = "LiftGate%d" % k
			g.mesh = ShipInteriorLook.lift_gate(dd - 0.1, 1.05)
			g.material_override = EmpireKit.mat("inside", emp)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(g)
		var ox := float(lf[0]) if float(lf[6]) < 0.0 else float(lf[1])
		g.position = Vector3(ox + float(lf[6]) * 0.02, float(lv[k]), (float(lf[2]) + float(lf[3])) * 0.5)


## (Each frame) Its lift moved along (ShipInteriorLook.lift_step: you on it, you at its gate, a deck asked for) - its
## platform where it is, each gate down in its slot while the platform stands at its deck.
func _lift_process(delta: float) -> void:
	var plat := get_node_or_null("LiftPlatform") as Node3D
	if plat == null or _up().is_empty():
		return
	var wl := Vector3.INF
	if _aboard_now():
		wl = to_local((ship.get("cosmos").get("walker") as Node3D).global_position)
	var lf := lift_w()
	var py := ShipInteriorLook.lift_step(self, lf, wl, delta)
	plat.position.y = py
	var lv := ShipInteriorLook.lift_levels(lf)
	for k in lv.size():
		var g := get_node_or_null("LiftGate%d" % k) as Node3D
		if g == null:
			continue
		var y := float(lv[k])
		var gk := move_toward(float(g.get_meta("open", 0.0)), 1.0 if ShipInteriorLook.lift_at(py, y) else 0.0, delta * 2.5)
		g.set_meta("open", gk)
		g.position.y = y - 1.08 * smoothstep(0.0, 1.0, gk)


## Someone of its own aboard (its pilot in his seat, its crew walking it - children of it)?
func _crewed() -> bool:
	for ch in get_children():
		if not (ch is GeometryInstance3D or ch is OmniLight3D) and ch.name != "Crew" and ch.name != "CabinDoors":   # (its crew: let go with the rest; its doors)
			return true
	return false


## Made by older code (TraderInteriorLook.PLAN another): everything in it dropped and made again on a worker.
func _remake() -> void:
	if _task >= 0:
		Jobs.wait(_task)
		_task = -1
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_lights.clear()
	_leaves.clear()
	for k in ["up", "decks", "lift_y", "lift_to", "lift_from", "lift_t", "lift_wait", "lift_rode", "lift_dir", "lift_call", "hold_blocks"]:
		if has_meta(k):
			remove_meta(k)
	built = false
	ok = false
	lock_z = INF
	_lock_k = 0.0
	seat_pos = Vector3.INF
	pilot_pos = Vector3.INF
	set_meta("plan", TraderInteriorLook.PLAN)
	setup(ship, emp)


## Deck `k` (over the lower one): `p` within its rooms, `m` in from their walls and things - its stairwell's railing,
## the next stair's underside, the lift's gate while its platform's not there.
func _confine_up(p: Vector3, m: float, k := 1) -> Vector3:
	var d: Dictionary = _decks()[k - 1]
	var st: Array = d["stair"]
	var lf := lift_w()
	p.z = clampf(p.z, float(d["z0"]) + m, float(d["z1"]) - m)
	for wz: float in d["walls"]:
		if absf(p.z - wz) < m + 0.1 and absf(p.x) > DOOR_HW - m:
			p.z = wz + (m + 0.1) * (1.0 if p.z > wz else -1.0)
	var hw := _deck_hw(k, p.z, m)
	p.x = clampf(p.x, -hw + m, hw - m)
	for b in d["blocks"]:
		p = ShipInteriorLook.push_out_of(b, p, m)
	p = ShipInteriorLook.push_out_of([float(st[0]) - 9.0, float(st[2]) + m + 0.05, float(st[1]), float(st[3]) + 1.0], p, m)   # (the well: in only at its top)
	var nx := stair_to(k + 1)
	if not nx.is_empty():   # (under the stair up to the next deck: on it at its foot only)
		p = ShipInteriorLook.push_out_of([float(nx[0]) - 9.0, float(nx[2]), float(nx[1]), float(nx[3]) - m - 0.05], p, m)
	if not ShipInteriorLook.lift_at(lift_y(), float(d["y"])):
		p = ShipInteriorLook.push_out_of([lf[0], lf[2], float(lf[1]) + 9.0, lf[3]], p, m)   # (out its open side or its ends - never out past the hull's wall it stands by)
	p.x = clampf(p.x, -hw + m, hw - m)
	return p


## `l` kept within its rooms (and on the ramp), `m` in from their walls and things - on its deck (its y), on a stair,
## on the lift.
func confine(l: Vector3, m: float) -> Vector3:
	if not ok:
		return l
	if ship and ship.has_method("cargo_door") and float(ship.get_meta("cargo_k", 0.0)) >= 0.999:   # (its cargo hatch open: its passage walked)
		var hp: Vector3 = load("res://scripts/world/models/cargo_hatch.gd").passage_keep(ship, l, m, _hw_at(l.z))
		if hp != Vector3.INF:
			return hp
	var nw := nose_way()
	if nw > 0.0 and not on_ramp(l):   # (into the cockpit through the bridge's open front - out of it the same way)
		var nz1 := float(nose()["z1"])
		if in_nose(l):
			if absf(l.x) > nw - m and l.z > nz1 - m:
				l.z = nz1 - m   # (the bulkhead either side of the way through)
			return _confine_nose(l, m)
		if l.z < nz1 + m and level_of(l) == int(nose()["k"]) and absf(l.x) < nw - m:   # (through the way in)
			var t := l
			t.y = TraderInteriorLook.nose_floor(nose(), minf(l.z, nz1 - 0.01))
			return _confine_nose(t, m)
	var up := _up()
	if not up.is_empty() and not on_ramp(l):
		if ShipInteriorLook.on_lift(lift_w(), l, lift_y()):
			return ShipInteriorLook.keep_on_lift(lift_w(), l, m, lift_y())
		var st := _stair_at(l)
		if not st.is_empty():
			return ShipInteriorLook.keep_on_stair(st, l, m)
		var k := level_of(l)
		if k >= 1:
			return CABIN_DOORS.shut(self, _confine_up(l, m, k), l, m)   # (and through its crew rooms' doors only while they're open)
	var p := l
	if not ramp_open():
		p.z = minf(p.z, z_aft - m)   # (its ramp up: the door shut behind you)
	elif p.z > z_aft:   # (the ramp: down to its foot - off it, Cosmos puts you on the port's floor)
		p.x = clampf(p.x, -ramp_hw + m, ramp_hw - m)
		p.z = minf(p.z, foot.z + 0.6)
		return p
	p.z = maxf(p.z, z_fore + m)
	if p.z > z_aft - m and absf(p.x) > ramp_hw - m:   # (the aft wall, either side of the door)
		p.z = z_aft - m
	for wz: float in walls:   # (the partitions: through their doorways only)
		if absf(p.z - wz) < m + 0.1 and absf(p.x) > DOOR_HW - m:
			p.z = wz + (m + 0.1) * (1.0 if p.z > wz else -1.0)
	var hw := _hw_at(p.z, m)   # (its width where it ends up along the ship)
	p.x = clampf(p.x, -hw + m, hw - m)
	for b in blocks + (get_meta("hold_blocks", []) as Array):   # (its furniture; the containers standing in its hold)
		var x0: float = b[0] - m
		var zz0: float = b[1] - m
		var x1: float = b[2] + m
		var zz1: float = b[3] + m
		if p.x > x0 and p.x < x1 and p.z > zz0 and p.z < zz1:
			var opts := [[p.x - x0, Vector3(x0, p.y, p.z)], [x1 - p.x, Vector3(x1, p.y, p.z)],
				[p.z - zz0, Vector3(p.x, p.y, zz0)], [zz1 - p.z, Vector3(p.x, p.y, zz1)]]
			opts.sort_custom(func(a, c): return a[0] < c[0])
			p = opts[0][1]
	if not up.is_empty():   # (the space under the stair - on it at its foot only; the lift's shaft while its platform's not here)
		var st: Array = up["stair"]
		var lf: Array = lift_w()
		p = ShipInteriorLook.push_out_of([float(st[0]) - 9.0, float(st[2]), float(st[1]), float(st[3]) - m - 0.05], p, m)
		if not ShipInteriorLook.lift_at(lift_y(), sill):
			p = ShipInteriorLook.push_out_of([lf[0], lf[2], float(lf[1]) + 9.0, lf[3]], p, m)   # (out its open side or its ends - never out past the hull's wall it stands by)
	p.x = clampf(p.x, -hw + m, hw - m)   # (never out through a wall, pushed off a thing)
	return CABIN_DOORS.shut(self, p, l, m)   # (through its crew rooms' doors only while they're open)


## The camera's ray (`o`, `dir`, world) stopped short of the walls across its
## rooms - outside their doorways - while you're aboard (else nothing here).
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var c: Node = ship.get("cosmos") if ship else null
	var w: Node = c.get("walker") if c else null
	if w == null or w.get("deck") != self or (c.get("cam") and c.cam.walker == null):
		return INF   # (not aboard - or in the passenger seat, looking at it from outside)
	var lo := to_local(o)
	var ld := global_basis.inverse() * dir
	if absf(ld.z) < 1e-5:
		return INF
	var best := INF
	var ds := _decks()
	var mid := deck_y(1) - TraderInteriorLook.SLAB * 0.5 if not ds.is_empty() else INF   # (decks over it: the floor between)
	var across: Array = walls.duplicate()
	across.append(z_aft)
	for wz: float in across:
		var t := (wz - lo.z) / ld.z
		if t <= 0.0 or t > limit:
			continue
		var p := lo + ld * t
		if p.y > mid and p.z > float(ds[0]["z0"]) and p.z < float(ds[0]["z1"]):
			continue   # (over the floor between the decks: not this deck's wall)
		var aft := is_equal_approx(wz, z_aft)
		var dhw := ramp_hw if aft else DOOR_HW
		if absf(p.x) > dhw - 0.15 or p.y > sill + (door_h if aft else DOOR_H) - 0.15:
			best = minf(best, t)
	for k in ds.size():
		var d: Dictionary = ds[k]
		var y := float(d["y"])
		var lo_y := y - TraderInteriorLook.SLAB * 0.5
		var hi_y := deck_y(k + 2) - TraderInteriorLook.SLAB * 0.5 if k + 1 < ds.size() else INF
		var ends: Array = (d["walls"] as Array).duplicate()
		ends.append_array([float(d["z0"]), float(d["z1"])])
		for wz: float in ends:   # (each deck's partitions - its ends closed)
			var t := (wz - lo.z) / ld.z
			if t <= 0.0 or t > limit:
				continue
			var p := lo + ld * t
			if p.y < lo_y or p.y > hi_y:
				continue
			var shut := is_equal_approx(wz, float(d["z0"])) or is_equal_approx(wz, float(d["z1"]))
			if shut and is_equal_approx(wz, float(d["z0"])) and k + 1 == int(nose().get("k", -1)) and absf(p.x) < nose_way() - 0.15:
				shut = false   # (the bridge's front: open into the cockpit)
			if shut or absf(p.x) > DOOR_HW - 0.15 or p.y > y + DOOR_H - 0.15:
				best = minf(best, t)
		if absf(ld.y) > 1e-5:   # (its floor - but for its stairwell and the lift's shaft)
			var t := (lo_y - lo.y) / ld.y
			if t > 0.0 and t < limit:
				var p := lo + ld * t
				if p.z > float(d["z0"]) and p.z < float(d["z1"]) and not ShipInteriorLook.over_stair(d["stair"], p) and not ShipInteriorLook.in_shaft(lift_w(), p):
					best = minf(best, t)
	return maxf(best - 0.25, 0.2) if best < INF else INF


## Where you are aboard: its room's name.
func room_at(l: Vector3) -> String:
	if on_ramp(l):
		return "the ramp"
	if in_nose(l):
		var k := int(nose()["k"])
		var rs: Array = rooms if k == 0 else _decks()[k - 1]["rooms"]
		return str(rs[0][0]).to_lower() if not rs.is_empty() else "the bridge"
	if not _decks().is_empty():
		if ShipInteriorLook.on_lift(lift_w(), l, lift_y()):
			return "the lift"
		var st := _stair_at(l)
		if not st.is_empty() and ShipInteriorLook.on_stair(st, l):
			return "the stair"
		var k := level_of(l)
		if k >= 1:
			for r in _decks()[k - 1]["rooms"]:
				if l.z >= float(r[1]) and l.z <= float(r[2]):
					return str(r[0]).to_lower()
			return "deck %d" % (k + 1)
	for r in rooms:
		if l.z >= float(r[1]) and l.z <= float(r[2]):
			return str(r[0]).to_lower()
	return "the corridor"


