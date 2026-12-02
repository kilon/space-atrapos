class_name CosmosNpcInterior
extends Node3D
## A ship's insides, walkable - made when you come near one down in a port
## (on a worker), fitted to its hull: its fuselage sliced across every metre, each
## slice's room as wide and as high as the hull leaves there (a little in from
## its skin), from the door at the top of its stern ramp forward as far as
## there's room to stand. The boarding bay at the door (an airlock: lockers, a
## bench, an inner door that slides open before you and shuts behind), the cargo
## hold (crates along its sides), the crew's quarters (bunks), the bridge at the
## front (consoles, the pilot's seat) - TraderInteriorLook. The doorway's the
## hull's own (its door lets down as the ramp: ShipKit, ShipRig). A deck for the walker as
## CosmosShipInterior's and CosmosHangar's are: floor_y, ceiling_y, confine.
## In the ship's own space (a child of it, unmoved).

const SLICE := TraderInteriorLook.SLICE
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
	_task = Jobs.add(func(): _out = _make(args), false, "trader interior")


## The look's inputs from a ship (its hull mesh `hull`, its doorway - CosmosNpcShip.ramp_info): [its
## fuselage's triangles, their frame in the ship's, its box, the sill, the door's z, its half width, its height].
static func args_of(s: Node3D, hull: MeshInstance3D) -> Array:
	var info: Dictionary = s.call("ramp_info")
	return [hull.mesh.get_meta("shell"), Transform3D.IDENTITY, s.call("_hull_box"), float(info["sill"]), float(info["z"]), float(info["hw"]), float(info["h"])]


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
		Jobs.wait(_task)
		_task = -1


func _process(delta: float) -> void:
	if _task >= 0:
		if not Jobs.done(_task):
			return
		Jobs.wait(_task)
		_task = -1
		_finish()
	_light_t -= delta
	if _light_t <= 0.0 and not _lights.is_empty():   # (its lamps lit only with you aboard - from outside, their strips glow through the door)
		_light_t = 0.25
		var c: Node = ship.get("cosmos") if ship else null
		var w: Node = c.get("walker") if c else null
		var aboard: bool = w != null and w.get("deck") == self
		for o: OmniLight3D in _lights:
			o.visible = aboard
	_lock_step(delta)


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
	_lock_k = move_toward(_lock_k, to, delta * 1.6)
	var k := smoothstep(0.0, 1.0, _lock_k)
	for i in 2:
		(_leaves[i] as Node3D).position.x = (1.0 if i == 0 else -1.0) * k * (DOOR_HW - 0.06)


func _finish() -> void:
	built = true
	if _out.is_empty():
		return
	ok = true
	for k in ["z_fore", "z0", "hws", "ceils", "walls", "rooms", "blocks"]:
		set(k, _out[k])
	SolidsEdit.installed(self)   # (its furniture as edited in the Live Editor, if it was)
	seat_pos = _out.get("seat", Vector3.INF)
	pilot_pos = _out.get("pilot", Vector3.INF)
	var tunnel: float = _out["tunnel"]
	var mi := MeshInstance3D.new()
	mi.name = "Rooms"
	mi.mesh = _out["mesh"]
	mi.material_override = EmpireKit.mat("inside", emp)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for r in rooms:
		var o := OmniLight3D.new()
		var zm := (float(r[1]) + float(r[2])) * 0.5
		o.position = Vector3(0, _ceil_at(zm) - 0.35, zm)
		o.omni_range = maxf(float(r[2]) - float(r[1]), 6.0)
		o.omni_attenuation = 0.9
		o.light_energy = 1.3
		o.light_color = Color(1.0, 0.86, 0.68) if r[0] != "Bridge" else Color(0.85, 0.92, 1.0)
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_lights.append(o)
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
	return sill


func ceiling_y(l: Vector3) -> float:
	if on_ramp(l) or not ok:
		return floor_y(l) + 3.2
	return _ceil_at(l.z)


## `l` kept within its rooms (and on the ramp), `m` in from their walls and things.
func confine(l: Vector3, m: float) -> Vector3:
	if not ok:
		return l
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
	for b in blocks:
		var x0: float = b[0] - m
		var zz0: float = b[1] - m
		var x1: float = b[2] + m
		var zz1: float = b[3] + m
		if p.x > x0 and p.x < x1 and p.z > zz0 and p.z < zz1:
			var opts := [[p.x - x0, Vector3(x0, p.y, p.z)], [x1 - p.x, Vector3(x1, p.y, p.z)],
				[p.z - zz0, Vector3(p.x, p.y, zz0)], [zz1 - p.z, Vector3(p.x, p.y, zz1)]]
			opts.sort_custom(func(a, c): return a[0] < c[0])
			p = opts[0][1]
	p.x = clampf(p.x, -hw + m, hw - m)   # (never out through a wall, pushed off a thing)
	return p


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
	var across: Array = walls.duplicate()
	across.append(z_aft)
	for wz: float in across:
		var t := (wz - lo.z) / ld.z
		if t <= 0.0 or t > limit:
			continue
		var p := lo + ld * t
		var aft := is_equal_approx(wz, z_aft)
		var dhw := ramp_hw if aft else DOOR_HW
		if absf(p.x) > dhw - 0.15 or p.y > sill + (door_h if aft else DOOR_H) - 0.15:
			best = minf(best, t)
	return maxf(best - 0.25, 0.2) if best < INF else INF


## Where you are aboard: its room's name.
func room_at(l: Vector3) -> String:
	if on_ramp(l):
		return "the ramp"
	for r in rooms:
		if l.z >= float(r[1]) and l.z <= float(r[2]):
			return str(r[0]).to_lower()
	return "the corridor"


