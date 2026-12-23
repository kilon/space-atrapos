class_name CosmosShipInterior
extends Node3D
## The inside of your ship (the 3D game), in the Minoan way (EmpireKit's look) - two decks
## (ShipInteriorLook). The upper: the bridge in the nose - the captain's throne on its lit
## dais (E takes the controls), two crew seats at the consoles under the windows, the bull's
## banners, a hologram of the stars; through an arch the quarters (a corridor between the
## cabins - yours, the captain's, and the crew's); the lounge (its windows, its bar). The lower, level with the tail's door: the hold - your cargo in
## containers by the cargo hatch, the rest in boxes on racks aft - the engine room (the reactor, the Fabricator and the Refinery), the
## boarding bay and the tail's door, its ramp let down when landed (the way in and out).
## Between them a stair, and a lift whose platform rides its shaft (step on: it takes you
## to the other deck; come up to its gate: it comes to you). A deck for CosmosWalker:
## floor_y / ceiling_y / confine in the ship's own space, by the walker's height - which
## deck you're on (deck_at), on the stair (a slope), on the lift's platform (its height).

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
const UP := ShipInteriorLook.UP          # (the upper deck's floor; FLOOR the lower's)
const STAIR := ShipInteriorLook.STAIR
const LIFT := ShipInteriorLook.LIFT
const CREW := preload("res://scripts/world/life/ship_crew.gd")
const CABIN_DOORS := preload("res://scripts/world/space/cabin_doors.gd")   # (the cabins' doors: a child "CabinDoors")

var ramp_down := false                   # (open and out: walkable)
var want_open := false
var door_t := 0.0                        # 0 shut .. 1 up in the hull
var ramp_t := 0.0                        # 0 in .. 1 out on the ground
var ramp_end_y := -CosmosShip.GEAR       # where the ground is under its foot (ship space)
var _ramp: Node3D                        # (the hinge, at the deck's end)
var _ramp_plank: MeshInstance3D          # (the second section, sliding out of the door)
var _door: MeshInstance3D                # (the door: shut it stands in the tail; down, the ramp's first part)
var _struts: Array = []                  # [cylinder, its end on the hull] - the rams pushing it
var _crates: Array = []                  # [plain boxes, red boxes, containers]: MultiMeshInstance3D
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
	var sh := get_parent()
	if sh and not sh.has_meta("hold_slots"):   # (the cargo arm's contract from the start: its slots, its aisle - stack_cargo keeps it)
		var plan := ShipInteriorLook.hold_plan()
		sh.set_meta("hold_slots", plan["bays"])
		sh.set_meta("hold_aisle", plan["aisle"])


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
		l.name = "TerminalLabel"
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
	_crates.append(_container_mmi())   # (the containers: the third)
	# Warm lamps (on while you're aboard - CosmosShip.set_aboard): a room each (the engine room's the reactor's blue).
	for l in ShipInteriorLook.LIGHTS:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.omni_range = l[1]
		o.light_energy = l[2]
		o.light_color = l[3]
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_lights.append(o)
	_lift_build()
	set_meta("plan", plan_sig())
	set_ramp(false)
	if _cargo_wait >= 0:
		stack_cargo(_cargo_wait)
		_cargo_wait = -1
	if _lit:
		_lit = false
		set_lit(true)


## Its lamps on (you're aboard - walking it, or at the controls: the bridge lit through its glass) or off (nothing
## in here to see from outside); the terminals' names only to someone walking it (`labels`).
func set_lit(on: bool, labels := true) -> void:
	var lab := on and labels
	if on == _lit and bool(get_meta("labels", false)) == lab:
		return
	_lit = on
	set_meta("labels", lab)
	for o: OmniLight3D in _lights:
		o.visible = on
	for l: Label3D in _labels:
		l.visible = lab


static func dress() -> Array:
	return ShipInteriorLook.dress()


static func _ext_len() -> float:
	return ShipInteriorLook._ext_len()


static func _chair(m: EmpireKit.Mesher, at: Vector3, k: float, crest := false) -> void:
	ShipInteriorLook._chair(m, at, k, crest)


static func _console(m: EmpireKit.Mesher, at: Vector3, side: float) -> void:
	ShipInteriorLook._console(m, at, side)


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye != null and eye.global_position.distance_squared_to(global_position) > 14400.0:   # (120 m off and more: 15 times a second)
		delta = (load("res://scripts/core/pace.gd") as GDScript).due(self, delta, 15.0)
		if delta <= 0.0:
			return
	_heal()
	_lift_process(delta)
	CREW.tick(self, "minoa", delta)   # (your crew: aboard while you're near or in it)
	CABIN_DOORS.tick(self, delta)   # (the cabins' doors: made if missing, open before whoever comes up to them)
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
	_lock_k = move_toward(_lock_k, to, delta * float((load("res://scripts/world/life/more_clips.gd") as GDScript).call("door_rate", "door_airlock", to > 0.5, 1.5)))
	var k := float((load("res://scripts/world/life/more_clips.gd") as GDScript).call("door_shape", "door_airlock", _lock_k, to > 0.5, smoothstep(0.0, 1.0, _lock_k)))   # (the clip saved in the Animation editor, else the ease)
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


## What you carry in the hold (ShipInteriorLook.hold_plan): the containers in their bays by the cargo hatch, filled from
## it outward (ShipInteriorLook.split: a container a CONTAINER_UNITS), the rest in boxes on the racks aft, the lowest
## shelves first - instances of three meshes (none made when the cargo changes). The walker walks round what stands.
func stack_cargo(units: int) -> void:
	if _crates.size() < 3:
		_cargo_wait = units   # (the rooms not in yet: stacked when they are)
		return
	var plan := ShipInteriorLook.hold_plan()
	var cb := ShipInteriorLook.split(units)
	var bays: Array = plan["bays"]
	var shelves: Array = plan["shelves"]
	var want := mini(int(cb[0]), bays.size())
	var sh := get_parent() as Node3D
	var nc := want
	if sh:   # (the cargo arm's contract: the slots, its aisle, how many stand - the arm's to change in port, one by one)
		sh.set_meta("hold_slots", bays)
		sh.set_meta("hold_aisle", plan["aisle"])
		var cos: Node = sh.get("cosmos")
		var in_port: bool = cos != null and bool(cos.get("docked")) and sh.has_meta("hold_count")
		nc = clampi(int(sh.get_meta("hold_count", want)), 0, bays.size()) if in_port else want
		sh.set_meta("hold_count", nc)
		if sh.has_meta("container_drop"):
			sh.remove_meta("container_drop")
	set_meta("hold_units", units)
	var nb := mini(int(cb[1]) + maxi(int(cb[0]) - bays.size(), 0) * 2, shelves.size())   # (more containers than bays: boxes on the racks too)
	var xfs := [[], [], []]
	var bs := Basis.from_scale(ShipInteriorLook.BOX_SCALE)
	for i in nb:
		var p: Vector3 = shelves[i]
		xfs[1 if (i * 7) % 5 == 0 else 0].append(Transform3D(Basis(Vector3.UP, sin(i * 1.7) * 0.06) * bs, p))
	for k in 3:
		var mm: MultiMesh = _crates[k].multimesh
		mm.instance_count = xfs[k].size()
		for i in xfs[k].size():
			mm.set_instance_transform(i, xfs[k][i])
	_draw_containers(bays, nc)
	set_meta("hold_blocks", ShipInteriorLook.hold_blocks(nc, plan))


## The ship's "hold_count" changed (its cargo arm set one down in a slot, or took one out): the containers drawn again.
func hold_changed() -> void:
	if _crates.size() < 3:
		return
	var plan := ShipInteriorLook.hold_plan()
	var bays: Array = plan["bays"]
	var sh := get_parent() as Node3D
	var nc := clampi(int(sh.get_meta("hold_count", 0)), 0, bays.size()) if sh else 0
	_draw_containers(bays, nc)
	set_meta("hold_blocks", ShipInteriorLook.hold_blocks(nc, plan))


## The first `nc` of the hold's bays `bays` with a container standing in them - each in its own style (the ship's
## "hold_styles": as the cargo arm set it down) and the containers' one paint, the port's look (ContainerLook.draw:
## "HoldContainers0".."2"); the third of its instances (the old single-paint ones) left empty.
func _draw_containers(bays: Array, nc: int) -> void:
	if _crates.size() > 2:
		_crates[2].multimesh.instance_count = 0
	var CL := load("res://scripts/world/looks/container_look.gd")
	var xfs: Array = []
	for i in nc:
		xfs.append(Transform3D(Basis(Vector3.UP, PI * 0.5), bays[i]))
	CL.call("draw", self, "HoldContainers", xfs, CL.call("hold_styles", get_parent(), nc))


## The containers' instances (a child "Containers": the port's container (container_look.gd) - else the holds' own).
func _container_mmi() -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var own: Variant = ShipInteriorLook._container_own()
	if own is Mesh:
		mm.mesh = own
	else:
		var m := ShipInteriorLook.SEC.mesher("cargo")
		ShipInteriorLook.container(m, Vector3.ZERO)
		mm.mesh = m.commit()
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Containers"
	mmi.multimesh = mm
	mmi.material_override = EmpireKit.mat("inside")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_container_later(mmi)
	return mmi


## (Loading) The port's container's cage still being made on a worker: the stand-in drawn till it's in, then swapped.
func _container_later(mmi: MultiMeshInstance3D) -> void:
	var pec: GDScript = load("res://scripts/world/models/props_ec.gd")
	if not pec.call("use_ec") or pec.call("ready", "container|ec0"):
		return
	while is_instance_valid(mmi) and is_inside_tree() and not pec.call("ready", "container|ec0"):
		await get_tree().create_timer(0.5).timeout
	if is_instance_valid(mmi) and is_inside_tree():
		var own: Variant = ShipInteriorLook._container_own()
		if own is Mesh:
			mmi.multimesh.mesh = own


# --- The walker's deck --------------------------------------------------------

## The stair and the lift in the walker's form (ShipInteriorLook.on_stair / on_lift).
static func stair_w() -> Array:
	return [STAIR[0], STAIR[1], STAIR[2], STAIR[3], FLOOR, UP]


static func lift_w() -> Array:
	return [LIFT[0], LIFT[1], LIFT[2], LIFT[3], FLOOR, UP, LIFT[4]]


## The lift's platform's height now.
func lift_y() -> float:
	return float(get_meta("lift_y", FLOOR))


## The deck at ship-space `l` by its height: 1 the upper, 0 the lower (on the stair: the one it's nearer).
func deck_at(l: Vector3) -> int:
	return 1 if l.y > (FLOOR + UP) * 0.5 + 0.6 else 0


func _rects(deck := 0) -> Array:
	var out: Array = []
	for r in ROOMS:
		if int(r[5]) == deck:
			out.append([-float(r[1]), float(r[2]), float(r[1]), float(r[3])])
	if ramp_down and deck == 0:
		out.append([-float(RAMP[0]), float(RAMP[1]), float(RAMP[0]), foot_z()])
	if deck == 1:
		out.append_array(ShipInteriorLook.nooks())   # (the lounge's window bays: out to the glass)
	return out


## On the ramp (ship space)?
func on_ramp(l: Vector3) -> bool:
	return ramp_down and absf(l.x) <= RAMP[0] + 0.01 and l.z > RAMP[1]   # (past its foot: its foot's height - you step off level)


## The floor's height at ship-space `l` (the ramp slopes down to the ground; the stair up between the decks; the lift's
## platform where it is now; else the deck you're on).
func floor_y(l: Vector3) -> float:
	if on_ramp(l):
		var k := clampf((l.z - RAMP[1]) / (foot_z() - RAMP[1]), 0.0, 1.0)
		return lerpf(FLOOR, ramp_end_y, k)
	var py := lift_y()
	if ShipInteriorLook.on_lift(lift_w(), l, py):
		return py
	var st := stair_w()
	if ShipInteriorLook.on_stair(st, l, 0.6):
		return ShipInteriorLook.stair_y(st, l.z)
	return UP if deck_at(l) == 1 else FLOOR


func ceiling_y(l: Vector3) -> float:
	if on_ramp(l):
		return floor_y(l) + 3.2
	if ShipInteriorLook.in_shaft(lift_w(), l) or ShipInteriorLook.over_stair(stair_w(), l):
		return float(ROOMS[2][4])   # (the stairwell, the shaft: open up to the lounge's ceiling)
	var d := deck_at(l)
	for r in ROOMS:
		if int(r[5]) == d and l.z >= float(r[2]) - 0.01 and l.z <= float(r[3]) + 0.01 and absf(l.x) <= float(r[1]) + 0.01:
			return float(r[4])
	if d == 1:
		for n: Array in ShipInteriorLook.nooks():
			if l.x >= float(n[0]) - 0.01 and l.x <= float(n[2]) + 0.01 and l.z >= float(n[1]) - 0.01 and l.z <= float(n[3]) + 0.01:
				return UP + ShipInteriorLook.NOOK_H
	return CEIL if d == 1 else ShipInteriorLook.LOW


## `l` kept within the rooms of its deck (and the ramp), `m` in from their walls; on the stair, on its treads; on the
## lift's platform, on it (off it through its gate while it stands at a deck).
func confine(l: Vector3, m: float) -> Vector3:
	var sh := get_parent() as Node3D
	if sh and sh.has_method("cargo_door") and float(sh.get_meta("cargo_k", 0.0)) >= 0.999:   # (its cargo hatch open: its passage walked)
		var cd: Dictionary = sh.call("cargo_door")
		var hp: Vector3 = load("res://scripts/world/models/cargo_hatch.gd").passage_keep(sh, l, m, float(cd.get("hold_x", 0.0)))
		if hp != Vector3.INF:
			return hp
	var lf := lift_w()
	var py := lift_y()
	if ShipInteriorLook.on_lift(lf, l, py):
		return ShipInteriorLook.keep_on_lift(lf, l, m, py)
	var st := stair_w()
	if ShipInteriorLook.on_stair(st, l, 0.6):
		return ShipInteriorLook.keep_on_stair(st, l, m)
	var d := deck_at(l)
	var best := l
	var bd := INF
	var rects := _rects(d)
	var first := INF
	var last := -INF
	for r in ROOMS:
		if int(r[5]) == d:
			first = minf(first, float(r[2]))
			last = maxf(last, float(r[3]))
	for r in rects:
		# (margins off the side walls and the outer ends - not where rooms join)
		var x := clampf(l.x, r[0] + m, r[2] - m)
		# (the tail's end: a wall only while the door's shut - open, the ramp goes on from it)
		var z := clampf(l.z, r[1] + (m if is_equal_approx(r[1], first) else 0.0), r[3] - (m if is_equal_approx(r[3], last) and not (d == 0 and ramp_down) else 0.0))
		var dd := Vector2(x - l.x, z - l.z).length()
		if dd < bd:
			bd = dd
			best = Vector3(x, l.y, z)
	if d == 0:
		# The boarding bay: through its inner doorway only; round its lockers and its bench.
		var lz: float = LOCK[0]
		if absf(best.z - lz) < m + 0.1 and absf(best.x) > float(LOCK[1]) - m:
			best.z = lz + (m + 0.1) * (1.0 if l.z > lz else -1.0)
	for b: Array in ShipInteriorLook.BLOCKS + ShipInteriorLook.cabin_walls() + (get_meta("hold_blocks", []) as Array):   # (its things; the cabins' walls - through their doorways only; the hold's racks and containers)
		if int(b[4]) == d:
			best = ShipInteriorLook.push_out_of(b, best, m)
	# The stair: its well in the upper deck's floor (a railing round it - in from its top end only), the space under it
	# in the lower's (in from its foot only); the lift's shaft - closed but where its platform stands at your deck.
	var mm := m + 0.05
	if d == 1:
		best = ShipInteriorLook.push_out_of([st[0], float(st[2]) + mm, st[1], st[3]], best, m)
	else:
		best = ShipInteriorLook.push_out_of([st[0], st[2], st[1], float(st[3]) - mm], best, m)
	if not ShipInteriorLook.lift_at(py, UP if d == 1 else FLOOR):
		best = ShipInteriorLook.push_out_of([lf[0], lf[2], lf[1], lf[3]], best, m)
	return CABIN_DOORS.shut(self, best, l, m)   # (through the cabins' doors only while they're open)


## The terminal within reach of ship-space `l` (on its deck): [label, Automaton tab or device, position] or [].
func terminal_near(l: Vector3) -> Array:
	for t in TERMINALS:
		if Vector2(l.x - t[2].x, l.z - t[2].z).length() < 1.6 and absf(l.y - (FLOOR + float(t[2].y))) < 1.2:
			return t
	return []


func at_seat(l: Vector3) -> bool:
	return Vector2(l.x - SEAT.x, l.z - SEAT.z).length() < 1.8 and absf(l.y - SEAT.y) < 1.4


## The end of the lowered ramp (ship space): stepping off it, you're outside.
func ramp_foot() -> Vector3:
	return Vector3(0, ramp_end_y, foot_z())


## Its ramp's half width (as a fitted hull's insides answer: your_hull_interior.gd).
func ramp_half_w() -> float:
	return float(RAMP[0])


## The pilot's seat (ship space, the deck's floor under it).
func seat_at() -> Vector3:
	return SEAT


# --- The lift (its platform, its gates: nodes of their own; its state in metas) and new code taken in -------------

## Its platform and its gates (made if missing - a ship built before the lift was gets them).
func _lift_build() -> void:
	var lf := lift_w()
	var w := float(lf[1]) - float(lf[0])
	var dd := float(lf[3]) - float(lf[2])
	var plat := get_node_or_null("LiftPlatform") as MeshInstance3D
	if plat == null:
		plat = MeshInstance3D.new()
		plat.name = "LiftPlatform"
		plat.mesh = ShipInteriorLook.lift_platform(w, dd, float(lf[6]))
		plat.material_override = EmpireKit.mat("inside")
		plat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(plat)
	plat.position = Vector3((float(lf[0]) + float(lf[1])) * 0.5, lift_y(), (float(lf[2]) + float(lf[3])) * 0.5)
	for k in 2:
		var g := get_node_or_null("LiftGate%d" % k) as MeshInstance3D
		if g == null:
			g = MeshInstance3D.new()
			g.name = "LiftGate%d" % k
			g.mesh = ShipInteriorLook.lift_gate(dd - 0.1, 1.05)
			g.material_override = EmpireKit.mat("inside")
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(g)
		var ox := float(lf[0]) if float(lf[6]) < 0.0 else float(lf[1])
		g.position = Vector3(ox + float(lf[6]) * 0.02, float(lf[4 + k]), (float(lf[2]) + float(lf[3])) * 0.5)


## (Each frame) The lift moved along (ShipInteriorLook.lift_step: you on it, you at its gate), its platform where it is,
## each gate down into its slot while the platform stands at its deck.
func _lift_process(delta: float) -> void:
	var plat := get_node_or_null("LiftPlatform") as Node3D
	if plat == null:
		return
	var wl := Vector3.INF
	var sh := get_parent()
	var c: Node = sh.get("cosmos") if sh else null
	var wv = c.get("walker") if c else null   # (untyped: a walker freed in a jump is not a Node3D to assign)
	if wv != null and is_instance_valid(wv) and wv.get("deck") == self:
		wl = to_local((wv as Node3D).global_position)
	var lf := lift_w()
	var py := ShipInteriorLook.lift_step(self, lf, wl, delta)
	plat.position.y = py
	for k in 2:
		var g := get_node_or_null("LiftGate%d" % k) as Node3D
		if g == null:
			continue
		var y := float(lf[4 + k])
		var open := ShipInteriorLook.lift_at(py, y)
		var gk := move_toward(float(g.get_meta("open", 0.0)), 1.0 if open else 0.0, delta * 2.5)
		g.set_meta("open", gk)
		g.position.y = y - 1.08 * smoothstep(0.0, 1.0, gk)


## What its build follows (the layout's constants): changed by new code - it's made again (live code).
## Read each frame (_heal) but made at most once a second (a big md5 - 0.4 ms a frame): new code still noticed within it.
static func plan_sig() -> String:
	var now := Time.get_ticks_msec()
	if Engine.has_meta("ship_plan_sig") and now - int(Engine.get_meta("ship_plan_sig_t", 0)) < 1000:
		return str(Engine.get_meta("ship_plan_sig"))
	var s := _plan_sig_now()
	Engine.set_meta("ship_plan_sig", s)
	Engine.set_meta("ship_plan_sig_t", now)
	return s


static func _plan_sig_now() -> String:
	return str([ROOMS, STAIR, LIFT, TERMINALS, HOLO, ShipInteriorLook.LIGHTS, ShipInteriorLook.BLOCKS, ShipInteriorLook.RECESS, ShipInteriorLook.CABINS, MinoanShip.LOUNGE_PORTS, ShipInteriorLook.hold_plan(), ShipInteriorLook.CONTAINER]).md5_text()   # (RECESS: the mesh's own fixes - its version)


## Built by older code (its plan another): the rooms' mesh made anew on a worker, then everything in it made again -
## you're kept where you stand.
func _heal() -> void:
	if not built:
		return
	var plan := plan_sig()
	if str(get_meta("plan", "")) == plan:
		return
	if str(Engine.get_meta("ship_rooms_plan", "")) != plan:
		if _task >= 0:
			Jobs.wait(_task)
			_task = -1
		_arrays = []
		Engine.set_meta("ship_rooms_plan", plan)
		start_dress(true)
	if not dress_ready():
		return
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_labels = []
	_lights = []
	_leaves = []
	_struts = []
	_crates = []
	var lit := _lit
	_lit = false
	build(_accent_of())
	if lit:
		set_lit(true, bool(get_meta("labels", true)))
	var sh := get_parent()
	var c: Node = sh.get("cosmos") if sh else null
	if c and c.has_method("_cargo_units"):
		stack_cargo(int(c.call("_cargo_units")))


func _accent_of() -> Color:
	var sh := get_parent()
	return sh.get("_accent") if sh and sh.get("_accent") is Color else Color.WHITE
