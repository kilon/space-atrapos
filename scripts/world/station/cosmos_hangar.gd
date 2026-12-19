class_name CosmosHangar
extends Node3D
## A station's port - the module under one of its landing platforms
## (CosmosStation.port_transform): the pads' lifts come down through its roof
## into its hall, your ship and the traders' side by side on their decks, and
## past the hall a concourse (windows onto the ships) and a row of rooms along
## the station's outer wall, a band of windows out to space in each: the
## services hall (its terminals - the market, outfitting, the shipyard...),
## the bar, the lounge, the harbour offices (missions), the stores. All in the
## empire's look (EmpireKit, one mesh: built on a worker), lit by its lamps.
## Its people - the empire's own (CosmosNpc.people_id) - work the deck (some
## carrying boxes between the warehouse and the ships: box_carriers.gd), stand at the terminals, keep the bar, sit at their desks,
## walk from room to room; you can talk to them (E) - who they are, the news,
## work (a mission). You walk it on foot (CosmosWalker's deck mode: floor at
## y = 0 in its own space, its walls the rects of `_walk`, the furniture's
## `_blocks`).
## Its frame (the port's): x out from the station (the pads at x = 0), z along
## the platform, y up from the floor.

const HALL_H := HangarLook.HALL_H
const ROOM_H := HangarLook.ROOM_H
const CONC := HangarLook.CONC
const ROOM_W := HangarLook.ROOM_W
## [label, the Station Menu's tab, the room it's in] (StationMenu.TABS: WORKSHOP 0, MARKET 1, OUTFITTING 2, SHIPYARD 3, DESIGNER 4, REPUTATION 6, MISSIONS 8)
const TERMINALS := HangarLook.TERMINALS
const KINDS := HangarLook.KINDS
const ROOM_NAMES := HangarLook.ROOM_NAMES
## Who works where: [role, room kind ("hall": the deck), how many]
const STAFF := [["dock", "hall", 3], ["carrier", "hall", 2], ["guard", "hall", 2], ["visitor", "services", 3], ["bartender", "bar", 1],
	["patron", "bar", 2], ["officer", "offices", 2], ["traveller", "lounge", 2], ["traveller", "walk", 3]]
const CREW := 20                # (STAFF's total)
const ROLE_NAMES := {"dock": "Dock worker", "carrier": "Dock worker", "guard": "Port guard", "visitor": "Merchant", "bartender": "Bartender",
	"patron": "Spacer", "officer": "Harbour officer", "traveller": "Traveller", "foreman": "Warehouse foreman"}
const GIVEN := ["Alkmene", "Ariston", "Damon", "Eudora", "Glaukos", "Hermione", "Iason", "Kallias", "Lysandra", "Melitta", "Nikias",
	"Phaidra", "Philon", "Rhode", "Sostratos", "Thais", "Timon", "Xanthe", "Zenon", "Kleio", "Myron", "Ione", "Teukros", "Eirene"]

var station: CosmosStation
var platform := 0
var H := 80.0                   # half the platform's depth (the hall: x -H .. H + 2)
var W := 175.0                  # half its width
var xi := -74.0                 # the hall's inner wall (clear of the ring: CosmosStation.PORT_INSET in from the platform's inner edge)
var xa := 82.0                  # the hall's wall (to the concourse)
var xb := 92.0                  # the concourse's wall (to the rooms)
var xr := 120.0                 # the outer wall (the windows)
var emp := ""
var built := false              # (its mesh built - the walls, the furniture)
var terminals: Array = []       # [label, tab, local position (where you stand)]
var rooms: Array = []           # {kind, z0, z1, door (B, its middle), name}
var people: Array = []          # {node, anim, role, name, path, wait, stand, walk, home, talk, area, offer}
var _crew: Array = []           # (people: the old name the tests use)
var _walk: Array = []           # walkable rects [x0, z0, x1, z1, ceiling]
var _blocks: Array = []         # furniture [x0, z0, x1, z1]
var _cells := {}                # (the blocks by where they are: Vector2i cell -> their indices; see _near_blocks)
var _cells_n := -1
var _boxes: Array = []          # the camera's solids [centre, half size]
var _glass: Array = []          # panes [centre, size, normal axis 0 x / 2 z]
var seats: Array = []           # {at (floor under it), yaw (its sitter's facing), face, kind "sit" / "stool", who (its sitter or null)}
var _lamps: Array = []          # room lights [position, colour]
var _spots: Dictionary = {}     # room kind / "hall" -> [[position, facing yaw, used]]
var _rng := RandomNumberGenerator.new()
var _task := -1
var _mesh: ArrayMesh
var _look: HangarLook.Port
var _spawned := 0
var _staff: Array = []          # [role, area] to bring in, one a frame
var _near_t := 0.0
var _sync_t := 2.0
var _present := {}              # person id -> true: who's in the port now (its people, from People)
const MAX_PEOPLE := 26
const JOB_ROLE := {"bartender": ["bartender", "bar"], "officer": ["officer", "offices"], "guard": ["guard", "hall"],
	"dock": ["dock", "hall"], "carrier": ["carrier", "hall"]}
var _lights: Array = []         # the rooms' (on near the camera)


func setup(st: CosmosStation, i := 0) -> void:
	station = st
	platform = clampi(i, 0, maxi(st.platforms.size() - 1, 0))
	name = "Port%d" % platform
	add_to_group("cam_solid")   # (the camera stops short of its walls)
	_rng.seed = hash(str(st.record.get("id", ""))) + platform
	emp = str(st.record.get("empire", ""))
	if not EmpireKit.LOOKS.has(emp):
		emp = ""
	set_meta("edit_key", "hangar/%s/%s/%d" % [emp, str(st.record.get("id", "")), platform])   # (the Live Editor's edits: this port - its station's id and platform lay it out)
	if not st.platforms.is_empty():
		var pf: Dictionary = st.platforms[platform]
		H = float(pf["pd"]) * 0.5
		W = float(pf["pw"]) * 0.5
		transform = st.port_transform(platform)
	set_meta("cam_reach", H + W + 60.0)
	_look = HangarLook.plan(emp, H, W, {"open_hall": 1.0} if st.has_meta("palace") else {})   # (its look - the layout now, the mesh on a worker: HangarLook, edited in Morpheas)
	xi = _look.xi
	xa = _look.xa
	xb = _look.xb
	xr = _look.xr
	terminals = _look.terminals   # (the look's own arrays: filled by its layout and its build)
	rooms = _look.rooms
	_walk = _look._walk
	_blocks = _look._blocks
	_boxes = _look._boxes
	_glass = _look._glass
	seats = _look.seats
	_lamps = _look._lamps
	_spots = _look._spots
	var holes: Array = st.platforms[platform]["holes"] if not st.platforms.is_empty() else [[0.0, CosmosStation.PAD_SMALL]]
	# (the worker writes only into what it captured - the look, a holder - never into self: _exit_tree lets it go)
	var look := _look
	var hold := {}
	set_meta("build_out", hold)
	var nav_in := [xi, xr, W, _walk, _blocks]
	var sd := _rng.seed
	_task = WorkerThreadPool.add_task(func():
		look.make(holes, sd)
		hold["mesh"] = look.mesh
		hold["nav"] = nav_of(nav_in[0], nav_in[1], nav_in[2], nav_in[3], nav_in[4], holes))
	_staff = _plan_people()
	if _staff.is_empty():   # (no one in the records - a test's bare galaxy: the port's usual hands)
		for s in STAFF:
			for k in int(s[2]):
				_staff.append([s[0], s[1], "", ""])


# --- On the main thread: the mesh in, the glass, lights, signs, its people ----------

func _process(delta: float) -> void:
	if station and is_instance_valid(station) and station.has_meta("palace"):
		_palace_hand_over(delta)
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var hold: Dictionary = get_meta("build_out", {})
		remove_meta("build_out")
		if hold.has("mesh"):
			_mesh = hold["mesh"]
			_nav = hold["nav"][0]
			_nav_o = hold["nav"][1]
		_finish()
		return
	if _spawned < _staff.size():   # (its people: one a frame)
		var e: Array = _staff[_spawned]
		_person(e[0], e[1], _spawned, str(e[2]) if e.size() > 2 else "", str(e[3]) if e.size() > 3 else "", e.size() > 4 and bool(e[4]))
		_spawned += 1
		return
	_prune_people()
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = 2.0
		_sync_people()
		_npc_loaders()
		_boxes_by_hand()
	_near_t -= delta
	var f := _focus_local()
	if _near_t <= 0.0:   # (far ones stand still - their animations off - and further, not drawn; the rooms' lights only near)
		_near_t = 0.4
		for p in people:
			var n: Node3D = p["node"]
			var d := n.position.distance_to(f)
			var anim: AnimationPlayer = p["anim"]
			if anim:
				anim.active = d < 60.0
			n.visible = d < 110.0
		for o: OmniLight3D in _lights:
			o.visible = o.position.distance_to(f) < 34.0
	for p in people:
		_step(p, delta)
	var gone := people.filter(func(q): return q.get("gone", false))
	for q in gone:
		people.erase(q)
		_present.erase(str(q.get("pid", "")))
		var gn = q.get("node")
		if is_instance_valid(gn):
			(gn as Node).queue_free()


## Its people whose figure is gone (freed under it - a reload, a remake of the characters, the port torn down): dropped
## from its lists before anything reads them (a freed node in a typed variable is an error every frame).
func _prune_people() -> void:
	var dead := people.filter(func(q): return not is_instance_valid(q.get("node")) or (q.get("anim") != null and not is_instance_valid(q.get("anim"))))
	for q in dead:
		people.erase(q)
		_present.erase(str(q.get("pid", "")))
		var qn = q.get("node")
		if is_instance_valid(qn):
			(qn as Node).queue_free()
	if not dead.is_empty():
		_crew = _crew.filter(func(c): return is_instance_valid(c[0]))


## The doors from the hall to the concourse (z): one each side of every other room.
func doors_a() -> Array:
	return _look.doors_a()


## (A worker) Its mesh (HangarLook's) and its people's ways.
func _build(holes: Array, seed: int) -> void:
	_look.make(holes, seed)
	_mesh = _look.mesh
	_nav = _make_nav(holes)


func _exit_tree() -> void:
	if _task >= 0:
		Jobs.adopt(_task)   # (let go, not waited for: it writes only into its holder and the look)
		_task = -1
		remove_meta("build_out")


func _focus_local() -> Vector3:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	return to_local(c.global_position) if c else Vector3.ZERO


func _finish() -> void:
	built = true
	SolidsEdit.installed(self)   # (its walls and things as edited in the Live Editor, if they were)
	var mi := MeshInstance3D.new()
	mi.name = "Bay"
	mi.mesh = _mesh
	mi.material_override = EmpireKit.mat("inside", emp)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# The windows onto the hall (the concourse's): glass seen from both sides.
	var gm := _glass_mat()
	for g in _glass:
		var q := MeshInstance3D.new()
		q.mesh = HangarLook.SEC.quad_mesh(g[1])   # (a quad: station_ec.gd)
		q.material_override = gm
		q.position = g[0]
		q.rotation.y = PI * 0.5 if int(g[2]) == 0 else 0.0
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
	# Lights: each room its own (warm in the bar, cool in the offices); the hall's the station's "sun" overhead.
	for l in _lamps:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.omni_range = 20.0
		o.omni_attenuation = 0.8
		o.light_energy = 1.4
		o.light_color = {"bar": Color(1.0, 0.72, 0.45), "offices": Color(0.85, 0.92, 1.0), "lounge": Color(1.0, 0.86, 0.7)}.get(l[1], Color(1.0, 0.95, 0.88))
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_lights.append(o)
	# Signs: each room's name over its door, the terminals' over them.
	var accent: Color = Galaxy.empire_color(str(station.record.get("empire", ""))) if station else Color.WHITE
	for r in rooms:
		_sign(str(r["name"]), (r["door"] as Vector3) + Vector3(-0.45, 4.3, 0), -PI * 0.5, accent, 56)
	for t in terminals:
		_sign(str(t[0]), (t[4] as Vector3) + Basis(Vector3.UP, float(t[3])) * Vector3(0, 3.5, 0.3), float(t[3]) + PI, accent, 48)


func _sign(text: String, at: Vector3, yaw: float, accent: Color, size: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.position = at
	l.rotation.y = yaw
	l.modulate = accent.lerp(Color.WHITE, 0.55)
	l.outline_size = 0
	add_child(l)


static var _gm: StandardMaterial3D


static func _glass_mat() -> StandardMaterial3D:
	if _gm == null:
		_gm = EmpireKit.glass().duplicate()
		_gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_gm.albedo_color = Color(0.3, 0.38, 0.42, 0.18)
	return _gm


# --- Its people ----------------------------------------------------------------------

func _person(role: String, area: String, i: int, pid := "", tid := "", arriving := false) -> void:
	var e := str(station.record.get("empire", "")) if station else ""
	var who: Dictionary = People.person(pid) if pid != "" else {}
	if not who.is_empty() and str(who.get("emp", "")) != "":
		e = str(who["emp"])   # (their own people's look: a ship's crew from elsewhere)
	var face := RandomNumberGenerator.new()   # (the same face every time you meet them)
	face.seed = hash(pid) if pid != "" else _rng.randi()
	var id := CosmosNpc.people_id(e, face)
	if not Stage3D.has_model(id):
		id = "player"
		if not Stage3D.has_model(id):
			return
	var armed := role == "guard" and not CosmosNpc.weapons_of(id).is_empty()
	var m: Node3D = Stage3D._scene(id).instantiate()
	if id == "player":
		CosmosModels.apply(m, id)
	else:
		CosmosNpc.dress(m, id, e, "rifle" if armed else "")
	var holder := Node3D.new()
	holder.name = "Crew%d" % i
	holder.set_meta("model", id)
	holder.add_child(m)
	m.rotation.y = PI
	add_child(holder)
	if role == "carrier":   # (a box in its arms, between its hands - while it carries one: box_carriers.gd)
		var c := MeshInstance3D.new()
		c.name = "Box"
		c.mesh = EmpireKit.crate_mesh(i % 2 == 0)
		c.material_override = EmpireKit.mat("inside", emp)
		c.scale = Vector3(0.33, 0.36, 0.25)   # (0.40 wide - between the hands, 0.42 apart - 0.32 high, 0.33 deep)
		c.position = Vector3(0, CARRY_AT.y - 0.88 * 0.36 * 0.5, -CARRY_AT.z)   # (the crate's foot at the origin: its middle at the hands)
		holder.add_child(c)
	var anim: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	var stand := ""
	var walk := ""
	if anim:
		Stage3D.loop_clips(anim, id, ["walk", "idle", "gun_idle", "gun_walk", "guard", "sit", "stool", "carry", "carry_idle"])   # (a whole cycle long: no jump at the seam)
		for c in (["gun_idle", "guard", "idle"] if armed else ["idle"]):   # (the "guard" clip is a fighter's stance: only the armed)
			if stand == "" and anim.has_animation(c):
				stand = c
		for c in (["gun_walk", "walk"] if armed else ["walk", "gun_walk"]):
			if walk == "" and anim.has_animation(c):
				walk = c
		if role == "carrier" and anim.has_animation("carry"):
			walk = "carry"
			stand = "carry_idle" if anim.has_animation("carry_idle") else stand
		if stand != "":
			anim.play(stand)
			anim.seek(_rng.randf() * 2.0, true)
	var p := {"node": holder, "anim": anim, "role": role, "name": GIVEN[(i * 7 + int(_rng.seed % 97)) % GIVEN.size()], "path": [],
		"wait": _rng.randf_range(1.0, 6.0), "stand": stand, "walk": walk, "area": area, "home": Vector3.ZERO, "yaw": 0.0, "talking": false,
		"pid": pid, "tid": tid}
	if not who.is_empty():
		p["name"] = People.full_name(who)
	var spot := _take_spot(role, area)
	# (the bar's spacers, the officers at their desks, the lounge's travellers: in a seat)
	var room_kind: String = {"patron": "bar", "officer": "offices"}.get(role, "lounge" if role == "traveller" and area == "lounge" else "")
	var seat: Dictionary = _free_seat(room_kind) if room_kind != "" else {}
	if role == "foreman":   # (the warehouse's foreman: at the desk in its office - warehouse.gd)
		var wh := get_node_or_null("Warehouse")
		seat = wh.call("office_seat") if wh and wh.has_method("office_seat") else {}
		if seat.is_empty() or _taken(seat):
			holder.queue_free()
			return
	if not seat.is_empty():
		seat["who"] = holder
		p["seat"] = seat
		spot = [sit_point(seat), float(seat["yaw"])]
		if anim and anim.has_animation(str(seat["kind"])):
			p["stand"] = str(seat["kind"])
			anim.play(p["stand"])
			anim.seek(_rng.randf() * 2.0, true)
	if role == "visitor":
		p["state"] = "using" if spot.size() > 2 else "leaving"
		p["term"] = int(spot[2]) if spot.size() > 2 else -1
		p["idle"] = p["stand"]
		if spot.size() > 2:
			p["stand"] = _console_clip(anim, p["stand"])
			if anim and p["stand"] != "":
				anim.play(p["stand"])
		p["wait"] = _rng.randf_range(3.0, 12.0)
	holder.position = spot[0]
	holder.rotation.y = spot[1]
	p["home"] = spot[0]
	p["yaw"] = spot[1]
	if arriving:   # (in from their ship on its lift, or from the quarters: walking to it)
		var from := _ship_spot(tid) if tid != "" else _quarters_door()
		holder.position = from
		p["path"] = _way(from, spot[0])
		if p.has("seat"):   # (the seat theirs when they get there)
			p["seat_pending"] = p["seat"]
			p.erase("seat")
			p["stand"] = str(p["idle"]) if p.has("idle") else stand
		if role == "visitor" and spot.size() > 2:
			p["state"] = "to_term"
			p["stand"] = stand
	if area == "walk":
		p["area"] = str(rooms[_rng.randi() % rooms.size()]["kind"])
	if role == "foreman":
		p["office"] = true   # (talked to from inside its office only: person_near)
	people.append(p)
	_crew.append([holder, anim, holder.position, 0.0, armed, stand, walk])


## Where one of `role` stands (and faces) to start: its post.
func _take_spot(role: String, area: String) -> Array:
	match role:
		"guard":
			var zs := doors_a()
			var z: float = zs[(people.filter(func(q): return q["role"] == "guard").size()) % zs.size()]
			return [Vector3(xa - 3.0, 0, z + (4.0 if people.size() % 2 == 0 else -4.0)), PI * 0.5]
		"visitor":   # (at a free terminal of the services hall, using it)
			var k := _free_terminal()
			if k >= 0:
				_term_busy[k] = true
				return [terminals[k][2], _term_yaw(k), k]
		"bartender":
			return _spots.get("bartender", [[Vector3(xb + 8.0, 0, 0), 0.0]])[0]
		"dock", "carrier":
			var hs: Array = _spots.get("hall", [])
			if not hs.is_empty():
				return hs[_rng.randi() % hs.size()]
			return [Vector3(_rng.randf_range(-H * 0.5, H * 0.5), 0, _rng.randf_range(-W * 0.8, W * 0.8)), 0.0]
	var list: Array = _spots.get(area if area != "walk" else str(rooms[_rng.randi() % rooms.size()]["kind"]), [])
	for s in list:
		if s.size() < 3:
			s.append(true)
			return s
	if not list.is_empty():
		return list[_rng.randi() % list.size()]
	return [Vector3(xb - 4.0, 0, _rng.randf_range(-W * 0.8, W * 0.8)), PI * 0.5]


## Its walk: dock workers about the hall (the carriers' boxes between the warehouse
## and the ships' ramps: box_carriers.gd sets their ways), travellers from room to
## room by the concourse; the rest at their posts.
func _step(p: Dictionary, delta: float) -> void:
	if not is_instance_valid(p.get("node")) or (p.get("anim") != null and not is_instance_valid(p.get("anim"))):
		p["gone"] = true   # (its figure freed under it: dropped)
		return
	var n: Node3D = p["node"]
	var anim: AnimationPlayer = p["anim"]
	if p["talking"]:
		return
	if p.get("leaving", false) and (p["path"] as Array).is_empty():
		p["gone"] = true   # (aboard their ship, or home in the quarters)
		return
	if p.has("seat_pending") and (p["path"] as Array).is_empty():   # (at the seat they came for: sitting)
		var seat: Dictionary = p["seat_pending"]
		p.erase("seat_pending")
		p["seat"] = seat
		p["sit_at"] = sit_point(seat)
		p["yaw"] = float(seat["yaw"])
		if anim and anim.has_animation(str(seat["kind"])):
			p["stand"] = str(seat["kind"])
			anim.play(p["stand"], 0.3)
	if p.has("seat"):   # (seated: where it sits - eased onto the seat and round, not snapped)
		var k := minf(delta * 6.0, 1.0)
		n.rotation.y = lerp_angle(n.rotation.y, float(p["yaw"]), k)
		if p.has("sit_at"):
			n.position = n.position.lerp(p["sit_at"], k)
		return
	var path: Array = p["path"]
	if path.is_empty() and p.get("state", "") == "to_term":   # (at the terminal: using it a while)
		p["state"] = "using"
		p["stand"] = _console_clip(anim, str(p["idle"]))
		p["wait"] = _rng.randf_range(5.0, 12.0)
	if path.is_empty():
		p["wait"] -= delta
		if anim and p["stand"] != "" and anim.current_animation != p["stand"]:
			anim.play(p["stand"], 0.25)
		n.rotation.y = lerp_angle(n.rotation.y, float(p["yaw"]), minf(delta * 3.0, 1.0))
		if p["wait"] > 0.0:
			return
		p["wait"] = _rng.randf_range(5.0, 14.0)
		match str(p["role"]):
			"visitor":
				_visitor_next(p)
			"dock", "carrier":
				var hs: Array = _spots.get("hall", [])
				var pads: Array = _spots.get("pads", [])
				if p.get("by_hand", false):
					pass   # (its boxes' trips: box_carriers.gd walks it)
				elif p["role"] == "carrier" and not pads.is_empty() and n.position.distance_to(p["home"]) < 3.0:
					var sp: Array = pads[_rng.randi() % pads.size()]
					var a := _rng.randf_range(-PI, PI)
					p["path"] = _way(n.position, Vector3(cos(a) * float(sp[1]), 0, float(sp[0]) + sin(a) * float(sp[1])))
					p["wait"] = _rng.randf_range(2.0, 4.0)
				elif p["role"] == "carrier":
					p["path"] = _way(n.position, p["home"])
					p["wait"] = _rng.randf_range(2.0, 4.0)
				elif not hs.is_empty():
					var s: Array = hs[_rng.randi() % hs.size()]
					p["path"] = _way(n.position, s[0])
					p["yaw"] = s[1]
			"traveller":
				if _rng.randf() < 0.5:
					var to: Dictionary = rooms[_rng.randi() % rooms.size()]
					var list: Array = _spots.get(str(to["kind"]), [])
					var goal: Vector3 = (list[_rng.randi() % list.size()][0] as Vector3) if not list.is_empty() else (to["door"] as Vector3) + Vector3(6, 0, 0)
					# (goal in that room: the nearest spot of its kind to its door)
					var best := goal
					for s in list:
						if absf((s[0] as Vector3).z - float(to["door"].z)) < (float(to["z1"]) - float(to["z0"])) * 0.5:
							best = s[0]
							p["yaw"] = s[1]
					p["path"] = _way(n.position, best)
		return
	var goal: Vector3 = path[0]
	var to: Vector3 = goal - n.position
	to.y = 0.0
	var speed := 1.3 if p["role"] != "carrier" else 1.1
	if to.length() < 0.25:
		path.pop_front()
		return
	n.position += to.normalized() * minf(speed * delta, to.length())
	n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(delta * 6.0, 1.0))
	if anim and p["walk"] != "" and anim.current_animation != p["walk"]:
		anim.play(p["walk"], 0.25)


## Its floor as a grid for its people's ways (1 m cells): walkable where its
## floor's rects are, solid where its furniture, pillars and stacks stand (a
## margin round them) - found by the engine's A* (AStarGrid2D): round things,
## through doors, never through a crate. Built on the worker with the mesh.
var _nav: AStarGrid2D
var _nav_o := Vector2i.ZERO


func _make_nav(holes: Array) -> AStarGrid2D:
	var r := nav_of(xi, xr, W, _walk, _blocks, holes)
	_nav_o = r[1]
	return r[0]


## (Any thread) The walking grid of a hall: [AStarGrid2D, its origin cell] - from the hall's inner wall and far end, half
## width, walkable rects, blocks and lift holes (no member read: a worker builds it).
static func nav_of(ixi: float, ixr: float, hw: float, walk: Array, blocks: Array, holes: Array) -> Array:
	var g := AStarGrid2D.new()
	var o := Vector2i(floori(ixi) - 1, floori(-hw) - 1)
	var size := Vector2i(ceili(ixr - ixi) + 3, ceili(hw * 2.0) + 3)
	g.region = Rect2i(Vector2i.ZERO, size)
	g.cell_size = Vector2.ONE
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	g.fill_solid_region(g.region, true)
	for r in walk:   # (the floor: a cell walkable when its middle is 0.5 m inside a rect)
		for x in range(ceili(float(r[0]) + 0.5 - 0.5), floori(float(r[2]) - 0.5 - 0.5) + 1):
			for z in range(ceili(float(r[1]) + 0.5 - 0.5), floori(float(r[3]) - 0.5 - 0.5) + 1):
				g.set_point_solid(Vector2i(x, z) - o, false)
	for b in blocks:   # (round its things: 0.5 m clear)
		for x in range(floori(float(b[0]) - 0.5 - 0.5), ceili(float(b[2]) + 0.5 - 0.5) + 1):
			for z in range(floori(float(b[1]) - 0.5 - 0.5), ceili(float(b[3]) + 0.5 - 0.5) + 1):
				var c := Vector2i(x, z) - o
				if g.is_in_boundsv(c):
					g.set_point_solid(c, true)
	for h in holes:   # (the lifts: ships come down on them - walked round, not across)
		var hs := float(h[1]) * 0.5 + 1.0
		for x in range(floori(-hs), ceili(hs) + 1):
			for z in range(floori(float(h[0]) - hs), ceili(float(h[0]) + hs) + 1):
				var c := Vector2i(x, z) - o
				if g.is_in_boundsv(c):
					g.set_point_solid(c, true)
	return [g, o]


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z)) - _nav_o


## The nearest walkable cell to `c` (itself if it is): from a seat, a terminal's foot.
func _open_cell(c: Vector2i) -> Vector2i:
	if _nav.is_in_boundsv(c) and not _nav.is_point_solid(c):
		return c
	for r in range(1, 6):
		for dx in range(-r, r + 1):
			for dz in [-r, r]:
				for q in [c + Vector2i(dx, dz), c + Vector2i(dz, dx)]:
					if _nav.is_in_boundsv(q) and not _nav.is_point_solid(q):
						return q
	return c


## A way for one of its people from `a` to `b` (port-local): the grid's path,
## its corners only, then `b` itself. (Without the grid: straight.)
func _way(a: Vector3, b: Vector3) -> Array:
	if _nav == null:
		return [b]
	var pts := _nav.get_point_path(_open_cell(_cell(a)), _open_cell(_cell(b)), true)
	var out: Array = []
	var last_dir := Vector2.ZERO
	for i in range(1, pts.size()):
		var d := (pts[i] - pts[i - 1]).normalized()
		if i > 1 and not d.is_equal_approx(last_dir):
			var q: Vector2 = pts[i - 1] + Vector2(_nav_o) + Vector2(0.5, 0.5)
			out.append(Vector3(q.x, 0, q.y))
		last_dir = d
	out.append(b)
	return out


## A way from `a` to `b` (in room `to`): out of the room it's in by its door,
## along the concourse, in by the other's door.
func _route(a: Vector3, b: Vector3, to: Dictionary) -> Array:
	var out: Array = []
	var cx := xa + 1.0 + CONC * 0.5
	if a.x > xb:   # (in a room: out by its door)
		for r in rooms:
			if a.z >= float(r["z0"]) and a.z <= float(r["z1"]):
				out.append(Vector3(xb + 2.0, 0, float(r["door"].z)))
				out.append(Vector3(cx, 0, float(r["door"].z)))
	elif a.x < xa:
		var zs := doors_a()
		var best: float = zs[0]
		for z in zs:
			if absf(z - a.z) < absf(best - a.z):
				best = z
		out.append(Vector3(xa - 2.0, 0, best))
		out.append(Vector3(cx, 0, best))
	out.append(Vector3(cx, 0, float(to["door"].z)))
	out.append(Vector3(xb + 2.0, 0, float(to["door"].z)))
	out.append(b)
	return out


## Where the one sitting in `seat` stands its feet (its origin): the seat's
## middle, moved by where its hips come down in the sitting clip (SIT_FWD).
const SIT_FWD := {"sit": 0.02, "stool": 0.02}   # m forward of the origin the hips sit (moves.py's seated clips: 0.46 / 0.80 m up)
const CARRY_AT := Vector3(0, 1.06, 0.33)        # (the carrying clips' crate: its middle between the hands, up and forward of the origin)


func sit_point(seat: Dictionary) -> Vector3:
	return (seat["at"] as Vector3) - (seat["face"] as Vector3) * float(SIT_FWD.get(seat["kind"], 0.0))


## A free seat in a room of `kind` (none: {}).
func _free_seat(kind: String) -> Dictionary:
	var list: Array = []
	for st in seats:
		if _taken(st):
			continue
		for r in rooms:
			if r["kind"] == kind and (st["at"] as Vector3).z > float(r["z0"]) and (st["at"] as Vector3).z < float(r["z1"]) and (st["at"] as Vector3).x > xb:
				list.append(st)
				break
	return list[_rng.randi() % list.size()] if not list.is_empty() else {}


static func _taken(st: Dictionary) -> bool:
	return st["who"] != null and is_instance_valid(st["who"])


## The free seat within reach of port-local `p` (its index), or -1.
func seat_near(p: Vector3, reach := 1.3) -> int:
	var best := -1
	var bd := reach
	for i in seats.size():
		if _taken(seats[i]):
			continue
		var d := Vector2(p.x - (seats[i]["at"] as Vector3).x, p.z - (seats[i]["at"] as Vector3).z).length()
		if d < bd:
			bd = d
			best = i
	return best


# --- Its people from the sector's (People) ------------------------------------------------

## Who's in the port now, as [role, area, person id, their ship's id, arriving]:
## its staff on shift at their posts; off duty and their households - a few - in
## the bar and the lounge; the captains and crews of the ships down on its
## lifts ashore (captains at the terminals, crews in the bar and the lounge).
func _plan_people() -> Array:
	if not People.populated or station == null:
		return []
	var sid := str(station.record.get("id", ""))
	var out: Array = []
	var rest: Array = []
	for id in People.at_station(sid):
		if out.size() >= MAX_PEOPLE:
			break
		var q := People.person(id)
		if q.is_empty() or float(q["age"]) < People.ADULT or _present.has(id):
			continue
		var job := str(q["job"])
		if JOB_ROLE.has(job) and str(q["at"]) == sid:
			if People.on_shift(q):
				out.append([JOB_ROLE[job][0], JOB_ROLE[job][1], id, "", false])
			else:
				rest.append(id)
		elif job in ["crew", "captain"]:
			if _ship_here(str(q["at"])):
				out.append(["visitor" if job == "captain" else "traveller", "bar" if absi(hash(id)) % 2 == 0 else "lounge", id, str(q["at"]), false])
		elif job == "":
			rest.append(id)
	for k in mini(rest.size(), 6):   # (off duty, at home here: a few of them out in the bar and the lounge)
		if out.size() >= MAX_PEOPLE:
			break
		out.append(["patron" if k % 2 == 0 else "traveller", "bar" if k % 2 == 0 else "lounge", rest[k], "", false])
	for e in out:
		_present[e[2]] = true
	return out


## The traders' ships down on this port's lifts: a crew of hover loaders each (scripts/world/station/hover_loader.gd,
## its lead a child "Loader_pad<id>" - made when one first comes down with a cargo hatch, kept for the next on that
## pad; it carries its manifest's containers off and on, the ship staying till it's done; home in the port's
## warehouse). Your own pad's: yours ("Loader") serves you.
func _npc_loaders() -> void:
	if not built or station == null:
		return
	for pd in station.pads:
		if int(pd.get("platform", -1)) != platform:
			continue
		var o = pd.get("owner")
		var nm := "Loader_pad%d" % int(pd.get("id", 0))
		var ld := get_node_or_null(nm)
		if o is CosmosNpcShip and is_instance_valid(o) and CosmosStation.ship_down(o, 0.5):
			if (o as CosmosNpcShip).cargo_door().is_empty():
				continue
			if ld == null:
				ld = (load("res://scripts/world/station/hover_loader.gd") as GDScript).new()
				ld.name = nm
				ld.set("cosmos", get_tree().current_scene)
				ld.set_meta("pad", int(pd.get("id", 0)))
				ld.set_meta("ship", o)
				add_child(ld)
			elif not ld.has_meta("ship") or ld.get_meta("ship") != o:
				ld.set_meta("ship", o)
		elif ld and o != null and not (o is CosmosNpcShip):   # (your ship on it: yours does the work)
			ld.queue_free()


## The port's dock hands' boxes, carried by hand between its warehouse and the ships' ramps (a child "BoxCarriers":
## scripts/world/station/box_carriers.gd - made once the port's built).
func _boxes_by_hand() -> void:
	if built and get_node_or_null("BoxCarriers") == null:
		(load("res://scripts/world/station/box_carriers.gd") as GDScript).call("of", self)


## A ship of the economy down on one of this port's lifts, staying a while yet.
func _ship_here(tid: String) -> bool:
	var r: Dictionary = Galaxy.traders.get(tid, {})
	if r.is_empty() or r["state"] != "docked" or str(r["station"]) != str(station.record.get("id", "")) or not r.has("pad"):
		return false
	for pd in station.pads:
		if int(pd["id"]) == int(r["pad"]):
			return int(pd.get("platform", -1)) == platform and float(r.get("wait", 0.0)) > 25.0
	return false


## Where a ship's people come off it and go back aboard: by its lift, toward the concourse.
func _ship_spot(tid: String) -> Vector3:
	var r: Dictionary = Galaxy.traders.get(tid, {})
	for pd in station.pads:
		if int(pd["id"]) == int(r.get("pad", -1)):
			return pad_spot(float(pd.get("along", 0.0)))
	return _quarters_door()


## The way to the station's quarters (where its people live): the concourse's ends.
func _quarters_door() -> Vector3:
	return Vector3(xa + 1.0 + CONC * 0.5, 0, (W - 3.0) * (1.0 if _rng.randf() < 0.5 else -1.0))


## Every couple of seconds: staff off shift go home (the quarters), crews back
## aboard as their ship's time runs out; those new here come in - staff on
## shift from the quarters, a ship's people off its lift.
func _sync_people() -> void:
	if not People.populated or not built:
		return
	var sid := str(station.record.get("id", ""))
	for p in people:
		var pid := str(p.get("pid", ""))
		if pid == "" or p.get("leaving", false):
			continue
		var q := People.person(pid)
		var go: bool = q.is_empty() or not q["alive"]
		var to := _quarters_door()
		if not go and str(p.get("tid", "")) != "":
			go = not _ship_here(str(p["tid"]))
			to = _ship_spot(str(p["tid"]))
		elif not go and JOB_ROLE.has(str(q["job"])) and str(q["at"]) == sid:
			go = not People.on_shift(q)
		if go:
			_send_off(p, to)
	if people.size() >= MAX_PEOPLE:
		return
	for e in _plan_people():
		e[4] = true   # (they walk in)
		_staff.append(e)


func _send_off(p: Dictionary, to: Vector3) -> void:
	p["leaving"] = true
	p["talking"] = false
	var n: Node3D = p["node"]
	if p.has("seat"):
		(p["seat"] as Dictionary)["who"] = null
		p.erase("seat")
	if p.has("seat_pending"):
		(p["seat_pending"] as Dictionary)["who"] = null
		p.erase("seat_pending")
	if int(p.get("term", -1)) >= 0:
		_term_busy.erase(int(p["term"]))
		p["term"] = -1
	p["state"] = "leaving_port"
	p["path"] = _way(n.position, to)
	p["stand"] = str(p.get("idle", p["stand"]))


## The services hall's terminals a visitor may use: free ones (index), or -1.
var _term_busy := {}


func _free_terminal() -> int:
	var free: Array = []
	for k in terminals.size():
		if not _term_busy.has(k) and str(TERMINALS[k][2]) == "services":
			free.append(k)
	return free[_rng.randi() % free.size()] if not free.is_empty() else -1


## Facing terminal `k` from where one stands to use it.
func _term_yaw(k: int) -> float:
	var f: Vector3 = (terminals[k][4] as Vector3) - (terminals[k][2] as Vector3)
	return atan2(-f.x, -f.z)


## Working a console: the clip for it if the model has one, else the hands held forward as on a panel.
static func _console_clip(anim: AnimationPlayer, fallback: String) -> String:
	if anim:
		for c in ["console", "carry_idle"]:
			if anim.has_animation(c):
				return c
	return fallback


## A visitor's next move: done at its terminal - off to another room a while;
## back from there - to a free terminal (or a little longer where it is).
func _visitor_next(p: Dictionary) -> void:
	var n: Node3D = p["node"]
	if p["state"] == "using":
		_term_busy.erase(int(p["term"]))
		p["term"] = -1
		var sz: float = rooms.filter(func(r): return r["kind"] == "services")[0]["door"].z
		var away := rooms.filter(func(r): return r["kind"] in ["bar", "lounge", "offices", "stores"] and absf(float(r["door"].z) - sz) < 70.0)   # (an errand nearby, not the port's far end)
		if away.is_empty():
			away = rooms.filter(func(r): return r["kind"] != "services")
		var to: Dictionary = away[_rng.randi() % away.size()]
		var goal := (to["door"] as Vector3) + Vector3(_rng.randf_range(4.0, 10.0), 0, _rng.randf_range(-4.0, 4.0))
		p["path"] = _way(n.position, goal)
		p["state"] = "leaving"
		p["stand"] = str(p["idle"])
		p["yaw"] = _rng.randf_range(-PI, PI)
		p["wait"] = _rng.randf_range(6.0, 16.0)   # (lingering there once it arrives)
	else:
		var k := _free_terminal()
		if k < 0:
			p["wait"] = _rng.randf_range(2.0, 5.0)
			return
		_term_busy[k] = true
		p["term"] = k
		var serv: Dictionary = rooms.filter(func(r): return r["kind"] == "services")[0]
		p["path"] = _way(n.position, terminals[k][2])
		p["state"] = "to_term"
		p["yaw"] = _term_yaw(k)


## The person within talking reach of port-local `p` (its index), or -1.
func person_near(p: Vector3, reach := 3.0) -> int:
	var best := -1
	var bd := reach
	for i in people.size():
		if people[i].get("hidden", false) or not is_instance_valid(people[i].get("node")):
			continue   # (out of sight: in the warehouse, aboard a ship)
		if people[i].get("office", false) and not _in_office(p):
			continue   # (the warehouse's foreman: behind its office's glass - not through it)
		var d := (people[i]["node"] as Node3D).position.distance_to(Vector3(p.x, 0, p.z))
		if d < bd:
			bd = d
			best = i
	return best


## Is port-local `p` in the warehouse's office?
func _in_office(p: Vector3) -> bool:
	var wh := get_node_or_null("Warehouse")
	return wh != null and wh.has_method("in_office") and bool(wh.call("in_office", p, 0.0))


## A line of their own for one of its people (`kind` "hello" / "who"; the talk's - cw_talk._port_line): the warehouse's
## foreman tells you its stock and its loaders' work; "" - the usual lines.
func staff_line(kind: String, role: String) -> String:
	if role == "foreman":
		var wh := get_node_or_null("Warehouse")
		if wh and wh.has_method("foreman_line"):
			return str(wh.call("foreman_line", kind))
	return ""


## Turns them to you while you talk (and back to their walk after).
func face(i: int, at: Vector3, talking: bool) -> void:
	var p: Dictionary = people[i]
	p["talking"] = talking
	var n: Node3D = p["node"]
	if talking:
		var to := at - n.position
		n.rotation.y = atan2(-to.x, -to.z)
		var anim: AnimationPlayer = p["anim"]
		if anim and p["stand"] != "":
			anim.play(p["stand"], 0.2)


func role_name(i: int) -> String:
	var q := People.person(str(people[i].get("pid", "")))
	if not q.is_empty():
		return People.job_name(q).capitalize()
	return str(ROLE_NAMES.get(people[i]["role"], "Spacer"))


## The terminal within reach of port-local `p`, or [].
func terminal_near(p: Vector3) -> Array:
	for t in terminals:
		if (t[2] as Vector3).distance_to(Vector3(p.x, 0, p.z)) < 2.0:
			return t
	return []


## Port-local spot where a ship's ramp comes down on pad `along` (for tests and
## tours): beside the lift, towards the concourse.
func pad_spot(along: float) -> Vector3:
	var s := CosmosStation.PAD_SMALL * 0.5
	for h in (station.platforms[platform]["holes"] if station and not station.platforms.is_empty() else []):
		if absf(float(h[0]) - along) < 1.0:
			s = float(h[1]) * 0.5
	return Vector3(s + 6.0, 0, along)


# --- The walker's deck (as CosmosShipInterior's) ---------------------------------

## The floor's height at port-local `l`: the hall's (0) - the warehouse's floor plate inside it.
func floor_y(l: Vector3) -> float:
	var wh := get_node_or_null("Warehouse")
	if wh and wh.has_method("floor_at"):
		var y: float = wh.call("floor_at", l)
		if y > 0.0:
			return y
	if _palace_hall(l):
		return maxf(0.0, _hall_floor(l))   # (a gallery's deck, a stair - or the hall's floor)
	return 0.0


func ceiling_y(l: Vector3) -> float:
	if _palace_hall(l):
		return _hall_ceiling(l)
	var c := ROOM_H
	for r in _walk:
		if l.x >= r[0] and l.x <= r[2] and l.z >= r[1] and l.z <= r[3]:
			c = maxf(c, float(r[4]))
	return c


func confine(l: Vector3, m: float) -> Vector3:
	var c := inside(l, m, false)   # (you: the ships down their lifts held off by their hulls' own shapes - Cosmos._hull_bumps - under one where it's high enough)
	var o := _off_loaders(c, m)   # (its hover loaders solid: out of their footprints - then the walls again)
	if o != c:
		c = inside(o, m, false)
	return Vector3(c.x, l.y, c.z)


const LOADER_MARGIN := 0.3   # m kept round a hover loader's footprint (you on foot)


## Port-local `p` (a margin `m` round it) out of its hover loaders' footprints (hover_loader.gd's _discs - circles
## along its length): each a capsule through their middles, the widest's radius + LOADER_MARGIN - parked or moving
## (one moving pushes you along).
func _off_loaders(p: Vector3, m: float) -> Vector3:
	if not built:
		return p
	for o in get_children():
		if not (o is Node3D) or not o.has_method("_discs") or not str(o.name).begins_with("Loader"):
			continue
		var at: Vector3 = (o as Node3D).position
		if absf(at.x - p.x) > 8.0 or absf(at.z - p.z) > 8.0:
			continue
		var d: Array = o.call("_discs")
		if d.is_empty():
			continue
		var a := Vector2((d[0][0] as Vector3).x, (d[0][0] as Vector3).z)
		var b := Vector2((d[d.size() - 1][0] as Vector3).x, (d[d.size() - 1][0] as Vector3).z)
		var r := 0.0
		for e in d:
			r = maxf(r, float(e[1]))
		r += LOADER_MARGIN + m
		var ab := b - a
		var t := clampf((Vector2(p.x, p.z) - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var q := a + ab * t
		var dd := Vector2(p.x, p.z) - q
		if dd.length() < r:
			var dir := dd.normalized() if dd.length() > 0.001 else Vector2(-ab.y, ab.x).normalized()
			if dir == Vector2.ZERO:
				dir = Vector2(1, 0)
			p = Vector3(q.x + dir.x * r, p.y, q.y + dir.y * r)
	return p


## Keeps port-local `p` on its floor: in a room, the hall, the concourse or a
## door between (a margin `m` in), out of the furniture.
func inside(p: Vector3, m: float, ships := true) -> Vector3:
	var q := Vector3(p.x, clampf(p.y, 0.0, ceiling_y(p) - m), p.z)
	var best := Vector3.INF
	var bd := INF
	var hall := _palace_hall(q)
	if hall:   # (a palace's port: the whole hall round it - its floor, its galleries, their stairs)
		best = _hall_clamp(q, m)
		bd = 0.0
	for r in (_walk if not hall else []):
		var x0: float = r[0] + m
		var z0: float = r[1] + m
		var x1: float = r[2] - m
		var z1: float = r[3] - m
		if x0 > x1 or z0 > z1:
			continue
		var c := Vector3(clampf(q.x, x0, x1), q.y, clampf(q.z, z0, z1))
		var d := Vector2(c.x - q.x, c.z - q.z).length_squared()
		if d < bd:
			bd = d
			best = c
			if d == 0.0:
				break
	if best == Vector3.INF:
		return q
	if built and best.y < 4.0:   # (its furniture, its people, the ships down on its pads: on the floor)
		var solids := _round_solids(ships)
		for pass_n in 2:   # (twice: out of one piece, not left in the next)
			for b in _near_blocks(best, m):
				var x0: float = b[0] - m
				var z0: float = b[1] - m
				var x1: float = b[2] + m
				var z1: float = b[3] + m
				if best.x > x0 and best.x < x1 and best.z > z0 and best.z < z1:
					var opts := [[best.x - x0, Vector3(x0, best.y, best.z)], [x1 - best.x, Vector3(x1, best.y, best.z)],
						[best.z - z0, Vector3(best.x, best.y, z0)], [z1 - best.z, Vector3(best.x, best.y, z1)]]
					opts.sort_custom(func(a, b): return a[0] < b[0])
					best = opts[0][1]
			# (its people, and the traders parked on their lifts: round, solid)
			for c in solids:
				var d := Vector2(best.x - c.x, best.z - c.z)
				var r: float = c.y + m
				if d.length() < r:
					var dir := d.normalized() if d.length() > 0.001 else Vector2(1, 0)
					best = Vector3(c.x + dir.x * r, best.y, c.z + dir.y * r)
	if hall:
		best = _hall_push(best, m)
	return best


# --- A palace's port: the walker anywhere in the hall ------------------------------------------------------------

## A palace's port, and port-local `l` out in its hall (not its own rooms: under the bay's terrace, behind its hall
## wall's line - those keep the port's own walls and doors).
func _palace_hall(l: Vector3) -> bool:
	if station == null or not is_instance_valid(station) or not station.has_meta("palace"):
		return false
	return not (l.x >= xa - 4.0 and l.x <= xr + 3.0 and absf(l.z) <= W + 3.0 and l.y < 30.0)


## The highest of the palace's walks (station space `s`) under `s` - within a step up of it; -INF: none.
func _walk_top(s: Vector3, walks: Array) -> float:
	var best := -INF
	for w: Array in walks:
		if s.x < float(w[0]) or s.x > float(w[2]) or s.z < float(w[1]) or s.z > float(w[3]):
			continue
		var y := lerpf(float(w[4]), float(w[5]), clampf((s.z - float(w[1])) / maxf(float(w[3]) - float(w[1]), 0.001), 0.0, 1.0))
		if y <= s.y + 0.6 and y > best:
			best = y
	return best


## Port-local `q` kept on the hall's walks: on the one you stand on - or one level with it (its stair, the deck it
## leads to) - never off a gallery's edge or the apron's; jetting (nothing under you within a step), in the hall.
func _hall_clamp(q: Vector3, m: float) -> Vector3:
	var s := transform * q
	var walks := station.palace_walks()
	var best := Vector3.INF
	var bd := INF
	for w: Array in walks:
		var x0 := float(w[0]) + m
		var x1 := float(w[2]) - m
		var z0 := float(w[1]) + (m if float(w[4]) == float(w[5]) else 0.0)   # (a stair's ends meet the floor and the deck: no margin)
		var z1 := float(w[3]) - (m if float(w[4]) == float(w[5]) else 0.0)
		if x0 > x1 or z0 > z1:
			continue
		var c := Vector3(clampf(s.x, x0, x1), s.y, clampf(s.z, z0, z1))
		var y := lerpf(float(w[4]), float(w[5]), clampf((c.z - float(w[1])) / maxf(float(w[3]) - float(w[1]), 0.001), 0.0, 1.0))
		if y > s.y + 0.6 or y < s.y - 0.7:
			continue   # (not the level you're on)
		var d := Vector2(c.x - s.x, c.z - s.z).length_squared()
		if d < bd:
			bd = d
			best = c
			if d == 0.0:
				break
	if best == Vector3.INF:   # (up off them, on your jets: anywhere in the hall)
		var f: Array = walks[0]
		best = Vector3(clampf(s.x, float(f[0]) + m, float(f[2]) - m), s.y, clampf(s.z, float(f[1]) + m, float(f[3]) - m))
	return transform.affine_inverse() * best


## Port-local `p` out of the palace's solid parts (its walls, the bays' ends, the galleries' colonnades, the spine): at
## the waist and the head, sideways only.
func _hall_push(p: Vector3, m: float) -> Vector3:
	var s := transform * p
	var inv := station.global_basis.inverse()
	for h: float in [1.0, 1.7]:
		var v: Vector3 = inv * station.push_out(station.to_global(s + Vector3(0, h, 0)), m)
		s.x += v.x
		s.z += v.z
	return transform.affine_inverse() * s


## The palace's floor under port-local `l` (its walks') - port-local; -INF: none.
func _hall_floor(l: Vector3) -> float:
	var s := transform * l
	var y := _walk_top(s, station.palace_walks())
	return y - transform.origin.y if y > -INF else -INF


## Under the palace's slabs (a gallery over you): the lowest one's underside over your head - port-local.
func _hall_ceiling(l: Vector3) -> float:
	var s := transform * l
	var c := INF
	for w: Array in station.palace_walks():
		if s.x < float(w[0]) or s.x > float(w[2]) or s.z < float(w[1]) or s.z > float(w[3]):
			continue
		var y := lerpf(float(w[4]), float(w[5]), clampf((s.z - float(w[1])) / maxf(float(w[3]) - float(w[1]), 0.001), 0.0, 1.0)) - float(w[6])
		if y > s.y + 1.0 and y < c:
			c = y
	var top := float((load(CosmosStation.PALACE_LOOK) as GDScript).get("TOP"))
	return minf(c, top) - transform.origin.y


## (Every quarter second) The walker crossing into another bay's port: that one opened - the deck handed over.
func _palace_hand_over(delta: float) -> void:
	var cz: Node = get_parent()
	while cz != null and not cz.has_method("_open_port"):   # (the Cosmos it's in)
		cz = cz.get_parent()
	if cz == null or cz.get("walker") == null or not is_instance_valid(cz.get("walker")):
		return
	var w: Node3D = cz.get("walker")
	if w.get("deck") != self:
		return
	var t := float(get_meta("hand_t", 0.0)) - delta
	set_meta("hand_t", t)
	if t > 0.0:
		return
	set_meta("hand_t", 0.25)
	var l := to_local(w.global_position)
	if l.y > 4.0:
		return   # (up on a gallery: the port it's from stays)
	var s := transform * l
	for j in station.platforms.size():
		if j == platform:
			continue
		var pf: Dictionary = station.platforms[j]
		var fl := Basis(Vector3.UP, float(pf["yaw"])).inverse() * (s - (pf["centre"] as Vector3))
		var h := float(pf["pd"]) * 0.5
		if absf(fl.z) <= float(pf["pw"]) * 0.5 and fl.x >= -h + 4.0 and fl.x <= h + 40.0:
			cz.call("_open_port", station, {"platform": j})
			var nh = cz.get("hangar")
			if nh != null and nh != self:
				w.call("set_deck", nh)
			return


const CELL := 6.0
const CELL_PAD := 2.0


## The blocks that might hold `p` (with a margin `m` round them): those of its
## cell - each cell lists the blocks within CELL_PAD of it (all of them for a wider margin).
func _near_blocks(p: Vector3, m: float) -> Array:
	if m > CELL_PAD:
		return _blocks
	if _cells_n != _blocks.size():
		_cells = {}
		_cells_n = _blocks.size()
		for i in _blocks.size():
			var b: Array = _blocks[i]
			for cx in range(floori((b[0] - CELL_PAD) / CELL), floori((b[2] + CELL_PAD) / CELL) + 1):
				for cz in range(floori((b[1] - CELL_PAD) / CELL), floori((b[3] + CELL_PAD) / CELL) + 1):
					var k := Vector2i(cx, cz)
					if not _cells.has(k):
						_cells[k] = []
					_cells[k].append(b)
	return _cells.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), [])


## Round things in the way: [x, radius, z] as Vector3(x, r, z) - the people
## (seated ones too), the traders' ships down on this port's lifts.
func _round_solids(ships := true) -> Array:
	var out: Array = []
	for p in people:
		if (p["node"] as Node3D).visible:
			var q: Vector3 = (p["node"] as Node3D).position
			out.append(Vector3(q.x, 0.38, q.z))
	if station and ships:
		for pd in station.pads:
			var o = pd.get("owner")
			if int(pd.get("platform", -1)) == platform and o is CosmosNpcShip and is_instance_valid(o) and CosmosStation.ship_down(o, 0.66):
				var l := to_local((o as Node3D).global_position)
				out.append(Vector3(l.x, float(o.reach) * 0.55, l.z))
	return out


## The camera stopped short of its walls (`o`, `dir` in the world).
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	if not built:
		return INF
	var lo := to_local(o)
	var ld := global_basis.inverse() * dir
	var best := INF
	for bx in _boxes:
		var c: Vector3 = bx[0]
		var h: Vector3 = bx[1]
		var a := lo - c
		var t0 := 0.0
		var t1 := minf(limit, best)
		var hit := true
		for k in 3:
			if absf(ld[k]) < 1e-8:
				if absf(a[k]) > h[k]:
					hit = false
					break
				continue
			var ta := (-h[k] - a[k]) / ld[k]
			var tb := (h[k] - a[k]) / ld[k]
			if ta > tb:
				var x := ta
				ta = tb
				tb = x
			t0 = maxf(t0, ta)
			t1 = minf(t1, tb)
			if t0 > t1:
				hit = false
				break
		if hit and t0 > 0.0:
			best = t0
	return best
