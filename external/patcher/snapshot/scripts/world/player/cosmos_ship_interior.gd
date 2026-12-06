class_name CosmosShipInterior
extends Node3D
## The inside of your ship (the 3D game), in the Minoan way (EmpireKit's look):
## the bridge in the nose - the captain's throne on its lit dais (E takes the
## controls), two crew seats at the consoles under the windows, the bull's
## banners, a hologram of the stars; through an arch the quarters (a bed, a
## couch, shelves, a rug); then the loading bay - your cargo in the stores'
## crates, a crane over them, lamps along the deck - and the tail's door, its
## ramp let down when landed (the way in and out). The ship's terminals (the
## Automaton's pages) on the bridge and in the bay. A deck for
## CosmosWalker: floor_y / ceiling_y / confine in the ship's own space.

const FLOOR := ShipInteriorLook.FLOOR     # (its layout: ShipInteriorLook's - its look, edited in Morpheas)
const CEIL := ShipInteriorLook.CEIL
const ROOMS := ShipInteriorLook.ROOMS
const RAMP := ShipInteriorLook.RAMP
const DOOR_TIME := 2.2                   # (the door swinging down, on its hinge at the deck)
const RAMP_TIME := 1.4                   # (its second section sliding out to the ground)
const DOOR_T := ShipInteriorLook.DOOR_T
const SEAT := ShipInteriorLook.SEAT
const TERMINALS := ShipInteriorLook.TERMINALS
const HOLO := ShipInteriorLook.HOLO
const LOCK := ShipInteriorLook.LOCK      # (the boarding bay's inner door: z, half width, height)

var ramp_down := false                   # (open and out: walkable)
var want_open := false
var door_t := 0.0                        # 0 shut .. 1 up in the hull
var ramp_t := 0.0                        # 0 in .. 1 out on the ground
var ramp_end_y := -CosmosShip.GEAR       # where the ground is under its foot (ship space)
var _ramp: Node3D                        # (the hinge, at the deck's end)
var _ramp_plank: MeshInstance3D          # (the second section, sliding out of the door)
var _door: MeshInstance3D                # (the door: shut it stands in the tail; down, the ramp's first part)
var _struts: Array = []                  # [cylinder, its end on the hull] - the rams pushing it
var _crates: Array = []                  # [plain, red]: MultiMeshInstance3D
var _globe: Node3D
var _lights: Array = []
var _labels: Array = []
var _lit := false
var _leaves: Array = []                  # (the inner door's two leaves, sliding apart)
var _lock_k := 0.0                       # 0 shut .. 1 open

static var _arrays: Array = []
static var _task := -1


## The rooms' mesh (all that doesn't move): on a worker from the title (CosmosWarm), else here.
static func start_dress(soon := false) -> void:
	if _arrays.is_empty() and _task < 0:
		_task = Jobs.add(func(): _arrays = dress(), soon, "ship interior")


static func dress_ready() -> bool:
	return not _arrays.is_empty() or (_task >= 0 and Jobs.done(_task))


## Its build collected if it was started (leaving the game: no task left in the pool).
static func finish_tasks() -> void:
	if _task >= 0:
		Jobs.wait(_task)
		_task = -1


static func dress_arrays() -> Array:
	start_dress()
	if _task >= 0:
		Jobs.wait(_task)
		_task = -1
	return _arrays


var built := false      # (its rooms made - CosmosShip.parts_in: when their worker's done)
var _cargo_wait := -1   # (cargo stacked before the rooms were in)


func _ready() -> void:
	name = "Interior"


func build(_accent: Color) -> void:
	built = true
	name = "Interior"
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dress_arrays())
	var mi := MeshInstance3D.new()
	mi.name = "Rooms"
	mi.mesh = mesh
	mi.material_override = EmpireKit.mat("inside")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (the inside: lit by its lamps)
	add_child(mi)
	# The terminals' names over them.
	for t in TERMINALS:
		var at: Vector3 = t[2] + Vector3(0, FLOOR, 0)
		var l := Label3D.new()
		l.text = t[0]
		l.font_size = 48
		l.pixel_size = 0.006
		l.position = at + Vector3(-signf(at.x) * 0.4 if t[0] != "Star Map" else 0.0, 2.35, 0)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate = Color(1.0, 0.86, 0.66)
		l.visible = false   # (aboard only: not through the windows)
		add_child(l)
		_labels.append(l)
	# The star map's globe: a hologram over its pedestal, turning.
	_globe = Node3D.new()
	_globe.position = HOLO + Vector3(0, 1.75, 0)
	add_child(_globe)
	var sphere := SphereMesh.new()
	sphere.radius = 0.55
	sphere.height = 1.1
	sphere.radial_segments = 24
	sphere.rings = 12
	for k in 3:
		var part := MeshInstance3D.new()
		if k == 0:
			part.mesh = sphere
		else:
			var t := TorusMesh.new()
			t.inner_radius = 0.72 + k * 0.12
			t.outer_radius = 0.75 + k * 0.12
			t.rings = 48
			t.ring_segments = 4
			part.mesh = t
			part.rotation = Vector3(0.35 * k, 0, 0.25 * k)
		part.material_override = EmpireKit.holo()
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_globe.add_child(part)
	# The tail's door (slides up into the hull).
	var aft: Array = ROOMS[ROOMS.size() - 1]
	# The loading door: hinged at the deck's end - shut, it stands in the tail's
	# opening (its outside the hull's paint); it swings out and down, its inside
	# (a steel deck, hazard edges, lamps) the ramp's first part; the second part
	# slides out of it to the ground. Two rams push it.
	_ramp = Node3D.new()
	_ramp.position = Vector3(0, FLOOR, RAMP[1])
	add_child(_ramp)
	_door = MeshInstance3D.new()
	_door.mesh = ShipInteriorLook._door_mesh(float(aft[1]), float(aft[4]) - FLOOR)
	_door.material_override = EmpireKit.mat("hull")
	_ramp.add_child(_door)
	_ramp_plank = MeshInstance3D.new()
	_ramp_plank.mesh = ShipInteriorLook._plank_mesh(RAMP[0] - 0.2, _ext_len())
	_ramp_plank.material_override = EmpireKit.mat("hull")
	_ramp_plank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ramp.add_child(_ramp_plank)
	for sx in [1.0, -1.0]:   # (the boarding bay's inner door: two leaves)
		var leaf := MeshInstance3D.new()
		leaf.name = "InnerDoor"
		leaf.mesh = ShipInteriorLook._leaf_mesh()
		leaf.material_override = EmpireKit.mat("inside")
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.position = Vector3(0, FLOOR, LOCK[0])
		leaf.rotation.y = 0.0 if sx > 0.0 else PI   # (turned round, not mirrored: its faces stay outward)
		add_child(leaf)
		_leaves.append(leaf)
	for sx in [-1.0, 1.0]:
		var c := MeshInstance3D.new()
		c.mesh = CosmosStation._cyl(0.09, 0.13, 1.0, 8)
		c.material_override = EmpireKit.zone_mat(EmpireKit.STEEL)
		add_child(c)
		_struts.append([c, Vector3(sx * (float(aft[1]) - 0.35), float(aft[4]) - 0.4, RAMP[1] - 0.9)])
	for red in [false, true]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = EmpireKit.crate_mesh(red)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = EmpireKit.mat("inside")
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_crates.append(mmi)
	# Warm lamps (on while you're aboard - CosmosShip.set_aboard): the bridge, the quarters, the bay.
	for l in [[Vector3(0, 1.9, -14.5), 10.0, 0.7], [Vector3(0, 1.6, -3.5), 7.0, 0.5], [Vector3(0, 2.3, 10.0), 11.0, 0.6]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.omni_range = l[1]
		o.light_energy = l[2]
		o.light_color = Color(1.0, 0.78, 0.55)
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_lights.append(o)
	set_ramp(false)
	if _cargo_wait >= 0:
		stack_cargo(_cargo_wait)
		_cargo_wait = -1
	if _lit:
		_lit = false
		set_lit(true)


## Its lamps on (you're aboard) or off (nothing in here to see from outside).
func set_lit(on: bool) -> void:
	if on == _lit:
		return
	_lit = on
	for o: OmniLight3D in _lights:
		o.visible = on
	for l: Label3D in _labels:
		l.visible = on


static func dress() -> Array:
	return ShipInteriorLook.dress()


static func _ext_len() -> float:
	return ShipInteriorLook._ext_len()


static func _chair(m: EmpireKit.Mesher, at: Vector3, k: float, crest := false) -> void:
	ShipInteriorLook._chair(m, at, k, crest)


static func _console(m: EmpireKit.Mesher, at: Vector3, side: float) -> void:
	ShipInteriorLook._console(m, at, side)


func _process(delta: float) -> void:
	if want_open:
		if door_t < 1.0:
			door_t = minf(1.0, door_t + delta / DOOR_TIME)
		else:
			ramp_t = minf(1.0, ramp_t + delta / RAMP_TIME)
	else:
		if ramp_t > 0.0:
			ramp_t = maxf(0.0, ramp_t - delta / RAMP_TIME)
		else:
			door_t = maxf(0.0, door_t - delta / DOOR_TIME)
	ramp_down = ramp_t >= 1.0
	if _lit and _globe:
		_globe.rotation.y += delta * 0.4
	_lock_step(delta)
	_pose()


## The inner door: open while the tail's is (in port, landed: it stands open), and before you as you come up
## to it aboard; shut again behind.
func _lock_step(delta: float) -> void:
	if _leaves.is_empty():
		return
	var open := want_open or door_t > 0.0
	if not open and _lit:
		var sh := get_parent()
		var c: Node = sh.get("cosmos") if sh else null
		var w: Node3D = c.get("walker") if c else null
		if w != null and w.get("deck") == self:
			var l := to_local(w.global_position)
			open = absf(l.z - float(LOCK[0])) < 2.6 and absf(l.x) < float(LOCK[1]) + 1.4
	var to := 1.0 if open else 0.0
	if is_equal_approx(_lock_k, to):
		return
	_lock_k = move_toward(_lock_k, to, delta * 1.5)
	var k := smoothstep(0.0, 1.0, _lock_k)
	for i in 2:
		(_leaves[i] as Node3D).position.x = (1.0 if i == 0 else -1.0) * k * (float(LOCK[1]) - 0.08)


## Opens (the door up, then the ramp out) or shuts (the ramp in, then the door) - over a few seconds.
func set_ramp(down: bool) -> void:
	want_open = down


## The door and ramp where door_t / ramp_t put them: the door swung from
## standing (shut) down to the ground's slope, then the second part slid out
## along it; the rams from the hull to the door's middle.
func _pose() -> void:
	if not is_instance_valid(_door) or not is_instance_valid(_ramp) or not is_inside_tree():   # (not while it's being freed)
		return
	var aft: Array = ROOMS[ROOMS.size() - 1]
	var dl := float(aft[4]) - FLOOR
	var drop := FLOOR - ramp_end_y
	var ang := asin(clampf(drop / RAMP[2], -1.0, 1.0))
	# (about x: -90 degrees stands the door's +z up; +ang turns it out of the tail and down to the ground)
	var swing := smoothstep(0.0, 1.0, door_t)
	swing = swing * swing * (3.0 - 2.0 * swing)   # (slow to unlatch, slow to settle)
	_ramp.rotation.x = lerpf(-PI * 0.5, ang, swing)
	var e := _ext_len()
	var out := smoothstep(0.0, 1.0, ramp_t)
	_ramp_plank.visible = door_t > 0.98
	_ramp_plank.position = Vector3(0, -0.05, lerpf(dl - e + 0.05, RAMP[2] - e, out))   # (in under the door's deck, then out past its end)
	for st in _struts:
		if not is_instance_valid(st[0]):   # (freed under it - a jump's teardown: nothing to pose)
			continue
		var c: MeshInstance3D = st[0]
		var a: Vector3 = st[1]
		var b: Vector3 = _ramp.transform * Vector3(a.x, 0.0, dl * 0.55)   # (on the door's inner face)
		var d := b - a
		var len := d.length()
		if len < 0.05:
			c.visible = false
			continue
		c.visible = true
		var y := d / len
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		c.transform = Transform3D(Basis(x, y * len, x.cross(y)), (a + b) * 0.5)


## The ramp's foot (its z, ship space) as it lies now.
func foot_z() -> float:
	var drop := FLOOR - ramp_end_y
	return RAMP[1] + sqrt(maxf(RAMP[2] * RAMP[2] - drop * drop, 1.0))


## Crates in the bay for what you carry (a crate a few units): the stores'
## crates, plain and red, stacked two high along both walls - instances of
## two meshes (no mesh made when the cargo changes).
func stack_cargo(units: int) -> void:
	if _crates.size() < 2:
		_cargo_wait = units   # (the rooms not in yet: stacked when they are)
		return
	var n := mini(units / 4 + (1 if units > 0 else 0), 32)
	var xfs := [[], []]
	for i in n:
		var row := i / 16              # (the second layer)
		var j := i % 16
		var side := -1.0 if j % 2 == 0 else 1.0
		var slot := j / 2
		var x := side * (3.85 - (slot % 2) * 1.35)
		var z := 3.4 + (slot / 2) * 1.5 + (0.6 if slot % 2 else 0.0)
		xfs[1 if (i * 7) % 5 == 0 else 0].append(Transform3D(Basis(Vector3.UP, sin(i * 1.7) * 0.08), Vector3(x, FLOOR + row * 0.9, z)))
	for k in 2:
		var mm: MultiMesh = _crates[k].multimesh
		mm.instance_count = xfs[k].size()
		for i in xfs[k].size():
			mm.set_instance_transform(i, xfs[k][i])


# --- The walker's deck --------------------------------------------------------

func _rects() -> Array:
	var out: Array = []
	for r in ROOMS:
		out.append([-float(r[1]), float(r[2]), float(r[1]), float(r[3])])
	if ramp_down:
		out.append([-float(RAMP[0]), float(RAMP[1]), float(RAMP[0]), foot_z()])
	return out


## On the ramp (ship space)?
func on_ramp(l: Vector3) -> bool:
	return ramp_down and absf(l.x) <= RAMP[0] + 0.01 and l.z > RAMP[1]   # (past its foot: its foot's height - you step off level)


## The floor's height at ship-space `l` (the ramp slopes down to the ground).
func floor_y(l: Vector3) -> float:
	if on_ramp(l):
		var k := clampf((l.z - RAMP[1]) / (foot_z() - RAMP[1]), 0.0, 1.0)
		return lerpf(FLOOR, ramp_end_y, k)
	return FLOOR


func ceiling_y(l: Vector3) -> float:
	if on_ramp(l):
		return floor_y(l) + 3.2
	for r in ROOMS:
		if l.z >= float(r[2]) - 0.01 and l.z <= float(r[3]) + 0.01 and absf(l.x) <= float(r[1]) + 0.01:
			return float(r[4])
	return CEIL


## `l` kept within the rooms (and the ramp), `m` in from their walls.
func confine(l: Vector3, m: float) -> Vector3:
	var best := l
	var bd := INF
	var first := float(ROOMS[0][2])
	var last := float(ROOMS[ROOMS.size() - 1][3])
	for r in _rects():
		# (margins off the side walls and the outer ends - not where rooms join)
		var x := clampf(l.x, r[0] + m, r[2] - m)
		# (the tail's end: a wall only while the door's shut - open, the ramp goes on from it)
		var z := clampf(l.z, r[1] + (m if is_equal_approx(r[1], first) else 0.0), r[3] - (m if is_equal_approx(r[3], last) and not ramp_down else 0.0))
		var d := Vector2(x - l.x, z - l.z).length()
		if d < bd:
			bd = d
			best = Vector3(x, l.y, z)
	# The boarding bay: through its inner doorway only; round its lockers and its bench.
	var lz: float = LOCK[0]
	if absf(best.z - lz) < m + 0.1 and absf(best.x) > float(LOCK[1]) - m:
		best.z = lz + (m + 0.1) * (1.0 if l.z > lz else -1.0)
	for b: Array in ShipInteriorLook.BLOCKS:
		var x0: float = b[0] - m
		var z0: float = b[1] - m
		var x1: float = b[2] + m
		var z1: float = b[3] + m
		if best.x > x0 and best.x < x1 and best.z > z0 and best.z < z1:
			var opts := [[best.x - x0, Vector3(x0, best.y, best.z)], [x1 - best.x, Vector3(x1, best.y, best.z)],
				[best.z - z0, Vector3(best.x, best.y, z0)], [z1 - best.z, Vector3(best.x, best.y, z1)]]
			opts.sort_custom(func(a, c): return a[0] < c[0])
			best = opts[0][1]
	return best


## The terminal within reach of ship-space `l`: [label, Automaton tab or device, position] or [].
func terminal_near(l: Vector3) -> Array:
	for t in TERMINALS:
		if Vector2(l.x - t[2].x, l.z - t[2].z).length() < 1.6:
			return t
	return []


func at_seat(l: Vector3) -> bool:
	return Vector2(l.x - SEAT.x, l.z - SEAT.z).length() < 1.8


## The end of the lowered ramp (ship space): stepping off it, you're outside.
func ramp_foot() -> Vector3:
	return Vector3(0, ramp_end_y, foot_z())
