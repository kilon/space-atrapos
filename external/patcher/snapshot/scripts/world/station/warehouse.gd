extends Node3D
## A station port's warehouse (its look: warehouse_look.gd) - one a port (a child "Warehouse" of its CosmosHangar,
## made the first time its loaders ask for it: of), against a wall of the hall, clear of the lifts, the ramps' ways
## ashore and its people's places. The port's store of containers is its rack (a state a place: 0 empty, 1 a
## container, 2 one promised to a loader, 3 empty but promised); its hover loaders park inside (hover_loader.gd) -
## nothing of theirs idles in the open. Its doors slide open as a loader comes to them (want_open) - or you, on foot
## near its doorway either side (_doors_for_you) - and shut again a few seconds after the last has gone through.
## Solid: its walls, its rack, its office's partitions and furniture and its shut doors are blocks for your feet (the
## port's `_blocks`) and boxes for the camera (`_boxes`) - an open doorway you walk through; its floor plate the
## port's floor under you there (floor_at). In its back corner its office: its foreman at the desk (one of the port's
## people - CosmosHangar._person, role "foreman" - in its seat, talked to with E inside: foreman_line).
## Live: a warehouse built by an older version of this file or its look remakes itself (its plan - PLAN and the look's
## VERSION - in a meta: its meshes, its solids, its office's seat and foreman made again).
## No class name (the live-code rule): load("res://scripts/world/station/warehouse.gd").
## Its frame: warehouse_look's (x along its wall, z toward it, y up) - placed in the port's by its node's transform.

const SELF := "res://scripts/world/station/warehouse.gd"
const LOOK := "res://scripts/world/looks/warehouse_look.gd"
const BOX := "res://scripts/world/looks/container_look.gd"
const OPEN_TIME := 3.2         # s its doors take from shut to open
const LINGER := 4.0            # s they stay open after the last call
const STOCK := 0.55            # of its rack's places full at first
const APRON := 9.0             # m kept clear in front of its doorway
const LANE := 2.6              # m either side of its doorway's middle: the loaders' lanes in and out
const PLAN := "office-1"       # (its own build's: with the look's VERSION, the meta "plan" - stale, it remakes itself)
const CALL_OUT := 9.0          # m out in front of its doorway you call its doors open (on foot)
const CALL_IN := 7.0           # m in from it, inside
const CALL_SIDE := 2.5         # m either side of the doorway's edges

var rack: Array = []           # a state each place (above)
var park_by: Array = []        # each parking place's loader's instance id (0 free)
var door_k := 0.0              # its doors: 0 shut .. 1 open
var _want := 0.0               # s left of their last call to open
var _mine: Array = []          # the blocks and boxes it added to the port's (taken out again when it goes)
var _door_blocks: Array = []   # the two leaves' blocks (moved as they slide)
var _door_boxes: Array = []
var _near_t := 0.0


## The port's warehouse (made if missing - the old painted bay "LoaderBay" cleared away).
static func of(hangar: Node3D) -> Node3D:
	var wh := hangar.get_node_or_null("Warehouse") as Node3D
	if wh != null and not wh.is_queued_for_deletion():
		return wh
	var old := hangar.get_node_or_null("LoaderBay")
	if old:
		old.name = "LoaderBay_old"
		old.queue_free()
	if hangar.has_meta("loader_bay"):
		hangar.remove_meta("loader_bay")
	wh = (load(SELF) as GDScript).new()
	wh.name = "Warehouse"
	var site := site_of(hangar)
	wh.transform = Transform3D(Basis(site[1], Vector3.UP, site[2]), site[0])
	hangar.add_child(wh)
	return wh


func _ready() -> void:
	var hangar := get_parent() as Node3D
	var emp := str(hangar.get("emp")) if hangar else ""
	var mat := EmpireKit.mat("hull", emp if EmpireKit.LOOKS.has(emp) else "minoa")
	var WL := load(LOOK) as GDScript
	var look: Dictionary = WL.call("build", 0, {})
	_dress()
	var stock := Node3D.new()   # (the rack's containers: one a place, shown as its state says)
	stock.name = "Stock"
	add_child(stock)
	var n: int = int(WL.get("COLS")) * int(WL.get("LEVELS"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(hangar.get("platform"))) ^ 0xc0de
	rack.resize(n)
	rack.fill(0)
	var levels: int = WL.get("LEVELS")
	for col in int(WL.get("COLS")):   # (full from the bottom up: none over a gap - it reads tidier)
		var k := clampi(int(round(levels * STOCK + rng.randf_range(-1.4, 1.4))), 0, levels)
		for lv in k:
			rack[col * levels + lv] = 1
	for k in n:
		var c := MeshInstance3D.new()
		c.name = "C%d" % k
		c.mesh = (load(BOX) as GDScript).call("mesh_of", style_of(k))
		c.material_override = (load(BOX) as GDScript).call("material")   # (the containers' one paint - not the port's)
		c.position = WL.call("slot_local", k)
		stock.add_child(c)
	park_by.resize(int(WL.get("PARK_N")))
	park_by.fill(0)
	for p: Vector3 in look["lamps"]:   # (its lights: on while the camera's near)
		var o := OmniLight3D.new()
		o.position = p
		o.omni_range = 19.0
		o.omni_attenuation = 0.9
		o.light_energy = 1.3
		o.light_color = Color(0.92, 0.96, 1.0)
		o.shadow_enabled = false
		o.visible = false
		o.add_to_group("warehouse_lamp")
		add_child(o)
	_solids(hangar)
	_place_doors()
	show_stock()
	_seat_up(hangar)
	set_meta("plan", _plan())


## Its meshes (made if missing, else given the look's as it is now): the shell (with its office), the rack, the two
## leaves, the office's glass.
func _dress() -> void:
	var hangar := get_parent() as Node3D
	var emp := str(hangar.get("emp")) if hangar else ""
	var mat := EmpireKit.mat("hull", emp if EmpireKit.LOOKS.has(emp) else "minoa")
	var look: Dictionary = (load(LOOK) as GDScript).call("build", 0, {})
	for p: Array in [["Shell", "shell"], ["Rack", "rack"], ["LeafL", "door"], ["LeafR", "door"], ["OfficeGlass", "office_glass"]]:
		var mi := get_node_or_null(str(p[0])) as MeshInstance3D
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = p[0]
			add_child(mi)
		mi.mesh = look[p[1]]
		if p[0] == "OfficeGlass":
			mi.material_override = CosmosHangar._glass_mat()   # (the port's own glass: drawn both sides)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.material_override = mat


## Its build's signature (its own PLAN, its look's VERSION).
func _plan() -> String:
	return "%s|%d" % [PLAN, int((load(LOOK) as GDScript).get("VERSION"))]


## Built by an older version: its meshes, its solids, its doors, its office's seat made again (its foreman too - the
## old one goes, a new one sits down).
func _remake() -> void:
	var hangar := get_parent() as Node3D
	if hangar == null:
		return
	_unsolid(hangar)
	_dress()
	_solids(hangar)
	_place_doors()
	_seat_up(hangar)
	set_meta("plan", _plan())


func _exit_tree() -> void:
	var hangar := get_parent()
	if hangar == null:
		return
	_unsolid(hangar)
	var seats: Array = hangar.get("seats") if hangar.get("seats") != null else []
	if has_meta("office_seat"):
		seats.erase(get_meta("office_seat"))


## Its blocks and boxes taken out of the port's (its foreman gone too).
func _unsolid(hangar: Node) -> void:
	var bl: Array = hangar.get("_blocks") if hangar.get("_blocks") != null else []
	var bx: Array = hangar.get("_boxes") if hangar.get("_boxes") != null else []
	for e in _mine:
		bl.erase(e)
		bx.erase(e)
	_mine.clear()
	_door_blocks.clear()
	_door_boxes.clear()
	hangar.set("_cells_n", -1)


## (Each frame) Its doors along: opening while they're called (want_open), shut again LINGER s after; its lights on
## while the camera's near.
func _process(delta: float) -> void:
	if door_k == (1.0 if _want > 0.0 else 0.0):   # (its doors still: looked over 20 times a second)
		delta = (load("res://scripts/core/pace.gd") as GDScript).due(self, delta, 20.0)
		if delta <= 0.0:
			return
	if str(get_meta("plan", "")) != _plan():
		_remake()
	_doors_for_you()
	_want = maxf(_want - delta, 0.0)
	var to := 1.0 if _want > 0.0 else 0.0
	if not is_equal_approx(door_k, to):
		set_meta("mc_up", to > 0.5)   # (the doors' clips saved in the Animation editor: "open" / "close" - their length the time, their curve the shape)
		door_k = move_toward(door_k, to, delta * float((load("res://scripts/world/life/more_clips.gd") as GDScript).call("door_rate", "door_hangar", to > 0.5, 1.0 / OPEN_TIME)))
		_place_doors()
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = 0.5
		var c := get_viewport().get_camera_3d() if is_inside_tree() else null
		var near := c != null and c.global_position.distance_to(global_position) < 70.0
		for o in get_children():
			if o is OmniLight3D:
				(o as OmniLight3D).visible = near
		_foreman()


## You on foot near its doorway (either side - CALL_OUT in front, CALL_IN inside, CALL_SIDE past its edges): its
## doors called open, held open while you're there.
func _doors_for_you() -> void:
	var w := _walker()
	if w == null:
		return
	var hangar := get_parent() as Node3D
	if door_zone(transform.affine_inverse() * hangar.to_local(w.global_position)):
		want_open()


## Is `l` (its frame) where you call its doors open?
static func door_zone(l: Vector3) -> bool:
	var WL := load(LOOK) as GDScript
	var fz := -float(WL.get("DEEP")) * 0.5
	return absf(l.x) < float(WL.get("DOOR_W")) * 0.5 + CALL_SIDE and l.z > fz - CALL_OUT and l.z < fz + CALL_IN and l.y > -1.0 and l.y < 4.0


## You on foot (the walker of the Cosmos it's in), or null.
func _walker() -> Node3D:
	var n := get_parent()
	while n != null and not (n is Cosmos):
		n = n.get_parent()
	var w: Node3D = (n as Cosmos).walker if n else null
	return w if w != null and is_instance_valid(w) and w.is_inside_tree() else null


## Its doors called open (a loader coming to them, either side): they open, and stay open LINGER s after the last call.
func want_open() -> void:
	_want = LINGER


## Open wide enough to go through?
func is_open() -> bool:
	return door_k >= 0.97


## The paint style of place `k`'s container (ContainerLook's seed).
static func style_of(k: int) -> int:
	return posmod(hash(k * 7919 + 13), 3)


## The style of the container in place `k` now (as the last one set down there came - else the place's own).
func style_in(k: int) -> int:
	var st := get_node_or_null("Stock")
	if st and k >= 0 and k < st.get_child_count():
		return int(st.get_child(k).get_meta("style", style_of(k)))
	return style_of(k)


## Place `k`'s container shown in style `style` (a loader set one down there: as it came).
func set_style(k: int, style: int) -> void:
	var st := get_node_or_null("Stock")
	if st == null or k < 0 or k >= st.get_child_count():
		return
	var c := st.get_child(k) as MeshInstance3D
	c.set_meta("style", style)
	c.mesh = (load(BOX) as GDScript).call("mesh_of", style)


## Its rack's containers shown as their places' states say.
func show_stock() -> void:
	var st := get_node_or_null("Stock")
	if st == null:
		return
	var paint: Material = (load(BOX) as GDScript).call("material")
	for k in mini(rack.size(), st.get_child_count()):
		var c := st.get_child(k) as MeshInstance3D
		c.visible = int(rack[k]) == 1 or int(rack[k]) == 2
		if c.material_override != paint:
			c.material_override = paint   # (the containers' one paint: a rack made before it had the port's)


# --- Places, in the port's frame --------------------------------------------------------------

func to_port(l: Vector3) -> Vector3:
	return transform * l


func dir_port(l: Vector3) -> Vector3:
	return transform.basis * l


## Place `k`'s container's bottom centre (the port's frame).
func slot_at(k: int) -> Vector3:
	return to_port((load(LOOK) as GDScript).call("slot_local", maxi(k, 0)))


## Parking place `k`'s loader's middle (the port's frame, on the floor).
func park_at(k: int) -> Vector3:
	return to_port((load(LOOK) as GDScript).call("park_local", maxi(k, 0)))


## Into the rack (a loader faces it there and in its parking place): toward the wall it stands against.
func inward() -> Vector3:
	return transform.basis.z


## Inside its doorway (in its aisle) and outside (on its apron), the port's frame - in lane `lane` (-1 the way in,
## 1 the way out: LANE either side of its middle; 0 the middle).
func door_in(lane := 0.0) -> Vector3:
	return to_port(Vector3(lane * LANE, 0, -(load(LOOK) as GDScript).get("DEEP") * 0.5 + 6.5))


func door_out(lane := 0.0) -> Vector3:
	return to_port(Vector3(lane * LANE, 0, -(load(LOOK) as GDScript).get("DEEP") * 0.5 - 6.0))


## Is port-local `p` inside it (its walls `m` in)?
func contains(p: Vector3, m := 0.0) -> bool:
	var l := transform.affine_inverse() * p
	var WL := load(LOOK) as GDScript
	return absf(l.x) < float(WL.get("LEN")) * 0.5 - m and absf(l.z) < float(WL.get("DEEP")) * 0.5 - m


## A parking place for loader `id`: its own if it has one, else the next free (the last when none are - two in one).
func take_park(id: int) -> int:
	for k in park_by.size():
		if int(park_by[k]) == id:
			return k
	for k in park_by.size():
		if int(park_by[k]) == 0 or not is_instance_id_valid(int(park_by[k])):
			park_by[k] = id
			return k
	return park_by.size() - 1


func free_park(id: int) -> void:
	for k in park_by.size():
		if int(park_by[k]) == id:
			park_by[k] = 0


## A place in the rack for a trip: a container to take (`full`) - the topmost of a column; or room for one - the
## lowest gap of a column - away from the columns others are working (each its own). None (the rack empty / full):
## a column restocked from the store behind - out of sight - so it never runs dry.
func take_slot(full: bool) -> int:
	var levels: int = (load(LOOK) as GDScript).get("LEVELS")
	var cols := rack.size() / levels
	var busy_cols: Array = []
	for k in rack.size():
		if int(rack[k]) >= 2:
			busy_cols.append(k / levels)
	var best := -1
	var bs := -INF
	for col in cols:
		if busy_cols.has(col):
			continue
		var k := -1
		if full:
			for lv in range(levels - 1, -1, -1):
				if int(rack[col * levels + lv]) == 1:
					k = col * levels + lv
					break
		else:
			for lv in levels:
				if int(rack[col * levels + lv]) == 0:
					k = col * levels + lv
					break
		if k < 0:
			continue
		var d := 100.0
		for bc in busy_cols:
			d = minf(d, absf(float(col - bc)))
		var s := d * 10.0 - (k % levels) * 0.5 - absf(col - (cols - 1) * 0.5) * 0.3   # (low places first, near the middle)
		if s > bs:
			bs = s
			best = k
	if best < 0:   # (none: a column refilled / emptied from the store behind)
		for col in range(cols - 1, -1, -1):
			if busy_cols.has(col):
				continue
			for lv in levels:
				rack[col * levels + lv] = 1 if full else 0
			best = col * levels + (levels - 1 if full else 0)
			break
	if best < 0:
		best = 0
	rack[best] = 2 if full else 3
	show_stock()
	return best


## Place `k` let go (its trip given up).
func let_go(k: int) -> void:
	if k >= 0 and k < rack.size() and int(rack[k]) >= 2:
		rack[k] = 1 if int(rack[k]) == 2 else 0
		show_stock()


## Place `k` now holds a container (`full`) or none.
func set_slot(k: int, full: bool) -> void:
	if k >= 0 and k < rack.size():
		rack[k] = 1 if full else 0
		show_stock()


# --- Its floor, its office, its foreman ----------------------------------------------------------

## The floor's height at port-local `p`: its plate's top inside it (and on its doorway's sill), else -1 (not its).
func floor_at(p: Vector3) -> float:
	var y: float = (load(LOOK) as GDScript).call("floor_at", transform.affine_inverse() * p)
	return y if y > 0.0 else -1.0


## Is port-local `p` in its office (its walls `m` in)?
func in_office(p: Vector3, m := 0.0) -> bool:
	return bool((load(LOOK) as GDScript).call("in_office", transform.affine_inverse() * p, m))


## Its office's seat - one of the port's seats ({at, yaw, face, kind, who}: CosmosHangar's) - made and added to the
## port's if missing (the old one, a remake's, taken out).
func _seat_up(hangar: Node) -> void:
	var seats: Array = hangar.get("seats") if hangar.get("seats") != null else []
	if has_meta("office_seat"):
		seats.erase(get_meta("office_seat"))
	var sl: Array = (load(LOOK) as GDScript).call("office_seat")
	var f := dir_port(sl[1]).normalized()
	var st := {"at": to_port(sl[0]), "yaw": atan2(-f.x, -f.z), "face": f, "kind": "sit", "who": null, "office": true}
	seats.append(st)
	set_meta("office_seat", st)
	var people: Array = hangar.get("people") if hangar.get("people") != null else []
	for p in people:   # (a foreman of the old seat's: goes - a new one sits down)
		if str(p.get("role", "")) == "foreman":
			p["gone"] = true


## Its office's seat (CosmosHangar._person seats its foreman in it), or {}.
func office_seat() -> Dictionary:
	return get_meta("office_seat", {})


## (Twice a second) Its foreman at the desk: brought in (one of the port's people) when there's none.
func _foreman() -> void:
	var hangar := get_parent()
	if hangar == null or not bool(hangar.get("built")) or not has_meta("office_seat"):
		return
	if int(hangar.get("_spawned")) < (hangar.get("_staff") as Array).size():
		return   # (the port's own people first)
	var seat: Dictionary = get_meta("office_seat")
	for p in hangar.get("people"):
		if str(p.get("role", "")) == "foreman" and not p.get("gone", false):
			if is_same(p.get("seat"), seat) or p.get("talking", false):
				return
			p["gone"] = true   # (one not in its seat - brought in before the port's code knew the office: sent off, one sat down next time)
			return
	hangar.call("_person", "foreman", "warehouse", 900)


## What its foreman says (`kind`: "hello" / "who") - the rack's stock and the loaders' work as they are.
func foreman_line(kind: String) -> String:
	var full := 0
	for v in rack:
		if int(v) == 1 or int(v) == 2:
			full += 1
	var n := 0
	var out := 0
	for o in get_parent().get_children():
		if str(o.name).begins_with("Loader") and o.has_method("busy"):
			n += 1
			if o.call("busy"):
				out += 1
	var crew := "no loaders on the floor today" if n == 0 else ("all %d loaders parked, waiting on a ship" % n if out == 0 else "%d of our %d loaders out on a job" % [out, n])
	if kind == "who":
		return "Foreman of this warehouse. Every container through the port goes across my board - what's racked, what's going out, which loader's carrying it. Right now: %d of %d places full, %s." % [full, rack.size(), crew]
	return "Warehouse office. Mind the loaders on the floor - they'll stop for you, but they don't like it. %d containers in the rack, %d places free; %s." % [full, rack.size() - full, crew]


# --- Solid: blocks for your feet, boxes for the camera ----------------------------------------

func _solids(hangar: Node3D) -> void:
	var bl: Array = hangar.get("_blocks") if hangar.get("_blocks") != null else []
	var bx: Array = hangar.get("_boxes") if hangar.get("_boxes") != null else []
	var WL := load(LOOK) as GDScript
	var H: float = WL.get("HEIGHT")
	for r: Array in WL.call("walls"):
		var e := _rect(r)
		bl.append(e)
		_mine.append(e)
		var b := _box(r, 0.0, H)
		bx.append(b)
		_mine.append(b)
	var hl: float = float(WL.get("LEN")) * 0.5
	var hd: float = float(WL.get("DEEP")) * 0.5
	var roof := _box([-hl, -hd, hl, hd], H - 0.4, H + 0.3)
	bx.append(roof)
	_mine.append(roof)
	var over := _box([-float(WL.get("DOOR_W")) * 0.5, -hd, float(WL.get("DOOR_W")) * 0.5, -hd + float(WL.get("WALL"))], float(WL.get("DOOR_H")), H)
	bx.append(over)
	_mine.append(over)
	var op: Dictionary = WL.call("office_parts")   # (its office: its partitions, desk, chair, cabinets for feet; partitions and roof for the camera)
	for r: Array in op["feet"]:
		var e := _rect(r)
		bl.append(e)
		_mine.append(e)
	for c: Array in op["cam"]:
		var b := _box(c[0], float(c[1]), float(c[2]))
		bx.append(b)
		_mine.append(b)
	for side in 2:
		var e := [0.0, 0.0, 0.0, 0.0]
		var b := [Vector3.ZERO, Vector3.ZERO]
		bl.append(e)
		bx.append(b)
		_mine.append(e)
		_mine.append(b)
		_door_blocks.append(e)
		_door_boxes.append(b)
	hangar.set("_cells_n", -1)
	var nav = hangar.get("_nav")   # (its people walk round it)
	if nav is AStarGrid2D:
		var o: Vector2i = hangar.get("_nav_o")
		var g := nav as AStarGrid2D
		var r := _rect([-hl - 0.5, -hd - 0.5, hl + 0.5, hd + 0.5])
		for x in range(floori(r[0]), ceili(r[2]) + 1):
			for z in range(floori(r[1]), ceili(r[3]) + 1):
				var c := Vector2i(x, z) - o
				if g.is_in_boundsv(c):
					g.set_point_solid(c, true)


## Its rect [x0, z0, x1, z1] (its frame) as the port's (its turn a quarter's: a rect still).
func _rect(r: Array) -> Array:
	var a := to_port(Vector3(r[0], 0, r[1]))
	var b := to_port(Vector3(r[2], 0, r[3]))
	return [minf(a.x, b.x), minf(a.z, b.z), maxf(a.x, b.x), maxf(a.z, b.z)]


## Its rect between heights y0 and y1 as a camera box [centre, half size] (the port's).
func _box(r: Array, y0: float, y1: float) -> Array:
	var q := _rect(r)
	return [Vector3((q[0] + q[2]) * 0.5, (y0 + y1) * 0.5, (q[1] + q[3]) * 0.5), Vector3((q[2] - q[0]) * 0.5, (y1 - y0) * 0.5, (q[3] - q[1]) * 0.5)]


## The leaves where door_k puts them - their nodes, their blocks and boxes moved in place (the port's cells redone).
func _place_doors() -> void:
	var WL := load(LOOK) as GDScript
	var lw: float = WL.get("LEAF_W")
	var lt: float = WL.get("LEAF_T")
	var dh: float = WL.get("DOOR_H")
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var at: Vector3 = WL.call("leaf_at", side, (load("res://scripts/world/life/more_clips.gd") as GDScript).call("door_shape", "door_hangar", door_k, bool(get_meta("mc_up", true)), door_k))
		var lf := get_node_or_null("LeafL" if i == 0 else "LeafR") as Node3D
		if lf:
			lf.position = at
		if i < _door_blocks.size():
			var r := [at.x - lw * 0.5, at.z - lt * 0.5 - 0.1, at.x + lw * 0.5, at.z + lt * 0.5 + 0.1]
			var q := _rect(r)
			var e: Array = _door_blocks[i]
			for j in 4:
				e[j] = q[j]
			var b: Array = _door_boxes[i]
			var nb := _box(r, 0.0, dh + 0.2)
			b[0] = nb[0]
			b[1] = nb[1]
	var hangar := get_parent()
	if hangar:
		hangar.set("_cells_n", -1)


# --- Where it goes --------------------------------------------------------------------------------

## Where the warehouse goes: [middle, along its wall, toward its wall] - against a wall of the hall (the inner one, the
## concourse's, the two ends), its apron clear too: clear of the hall's furniture, its people's places, the lifts and
## the ramps' ways ashore; the nearest such to the port's pads. (Every platform's port has room for it - the tests.)
static func site_of(hangar: Node3D) -> Array:
	var WL := load(LOOK) as GDScript
	var L: float = WL.get("LEN")
	var D: float = WL.get("DEEP")
	var xi := float(hangar.get("xi")) if hangar.get("xi") != null else -60.0
	var xa := float(hangar.get("xa")) if hangar.get("xa") != null else 60.0
	var W := float(hangar.get("W")) if hangar.get("W") != null else 60.0
	var blocks: Array = hangar.get("_blocks") if hangar.get("_blocks") != null else []
	var spots: Array = []
	var sp = hangar.get("_spots")
	if sp is Dictionary:
		for k in sp:
			for e in sp[k]:
				if e is Array and not e.is_empty() and e[0] is Vector3:
					spots.append(e[0])
	var lifts: Array = []   # [along, half size, ramp's foot]
	var st = hangar.get("station")
	if st != null and is_instance_valid(st) and not st.platforms.is_empty():
		var pl := int(hangar.get("platform"))
		for h in st.platforms[pl]["holes"]:
			var along := float(h[0])
			lifts.append([along, float(h[1]) * 0.5, hangar.call("pad_spot", along) if hangar.has_method("pad_spot") else Vector3(float(h[1]) * 0.5 + 6.0, 0, along)])
	if lifts.is_empty():
		lifts.append([0.0, 20.0, Vector3(26.0, 0, 0)])
	var mid := 0.0
	for p in lifts:
		mid += float(p[0])
	mid /= float(lifts.size())
	var best: Array = []
	var bs := INF
	var hl := L * 0.5
	var hd := D * 0.5
	for wall in 4:   # (the inner wall, the concourse's, the two ends)
		var into: Vector3 = [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 0, 1)][wall]
		var along: Vector3 = Vector3(into.z, 0, -into.x)
		var line: float = [xi + hd + 0.6, xa - hd - 0.6, -W + hd + 0.6, W - hd - 0.6][wall]
		var lo: float = (-W if wall < 2 else xi) + hl + 1.0
		var hi: float = (W if wall < 2 else xa) - hl - 1.0
		var t := lo
		while t <= hi:
			var c := Vector3(line, 0, t) if wall < 2 else Vector3(t, 0, line)
			t += 2.0
			# (its box and its apron in front, the port's frame: [x0, z0, x1, z1])
			var ctr := c - into * APRON * 0.5
			var ex := (hl if wall >= 2 else hd + APRON * 0.5) + 0.8
			var ez := (hd + APRON * 0.5 if wall >= 2 else hl) + 0.8
			var ok := true
			for b in blocks:
				if b[2] > ctr.x - ex and b[0] < ctr.x + ex and b[3] > ctr.z - ez and b[1] < ctr.z + ez:
					ok = false
					break
			if not ok:
				continue
			for s in spots:
				if absf(s.x - ctr.x) < ex + 2.0 and absf(s.z - ctr.z) < ez + 2.0:
					ok = false
					break
			if not ok:
				continue
			var score := absf(c.z - mid) * 0.5 + absf(c.x) * 0.2
			for p in lifts:
				var half: float = p[1] + 3.0
				if absf(ctr.x) < half + ex and absf(float(p[0]) - ctr.z) < half + ez:
					score += 1000.0   # (over a lift: only if nothing else)
				var rf: Vector3 = p[2]
				if absf(rf.z - ctr.z) < ez + 8.0 and absf(rf.x - ctr.x) < ex + 24.0:
					score += 1000.0   # (a ramp's way ashore)
			if score < bs:
				bs = score
				best = [c, along, into]
	if best.is_empty():
		best = [Vector3(xi + hd + 0.6, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	return best
