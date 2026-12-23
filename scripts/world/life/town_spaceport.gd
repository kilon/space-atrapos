extends Node3D
## A city's spaceport (its look: spaceport_look.gd) - a child "Spaceport" of the city's CosmosTown, made by its landing
## field (CosmosLandingField._meshes, once the town's built: ensure) and built on a worker: the passenger terminal, the
## control tower, the floodlight masts, the apron's markings - and the container warehouse (the station ports' own:
## warehouse.gd, a child "Warehouse" of this node, in the place of the field's first pad on its side).
##   Solid: its blocks added to the town's solids (CosmosLandingField.add_solids - walked on, walked round, the camera's);
##     a town made again (its solids a new list) gets them again.
##   Its doors: sliding glass leaves in the terminal's two doorways and the tower lobby's - they open as you (or one of
##     its people) come near either side, and shut again after.
##   By night: its lamps (the town shader's lamp slot: the masts' banks, the tower's cab, the strips under the
##     terminal's ceilings) lit with the town (its `lit`), the masts' glows on the ground (lamp_pool.gdshader, cold), and
##     the FLOODS masts nearest you lit by real lights (no shadows; faded in and out as they're handed on). Its rooms'
##     own lights on while you're near (day or night).
##   Its people (while you're within NEAR m): the clerk at the passengers' counter, the guide at the other, travellers
##     on the benches and at the glass, the controller in the tower's lobby, the foreman in the warehouse's office - each
##     at their post, talked to (prompt / use - Cosmos's terminal_here / use_terminal). The foreman deals in cargo: the
##     market (the station menu's) of the station of this system its trade goes through (market_of), your ship on the
##     field - what you buy carried to it in containers by the hover loaders (hover_loader.gd, their lead's meta "field":
##     out of the warehouse, round your ship to its cargo arm - as in a station's port; what you sell carried back).
##   The economy's freighters on its pads (CityPorts' schedule - CosmosLandingField flies them, port_traffic.gd): a crew
##     of its loaders each ("Loader_pad<id>": its containers off into the warehouse, its next load - the farms' produce
##     the farm freight brought in - out to its hold); the ship waits for them before it lifts off.
## Live: built by an older look (its VERSION) it makes itself again (the meta "plan"). No class name (the live-code
## rule): load("res://scripts/world/life/town_spaceport.gd"); its state beyond the members below in `st` (a dictionary).

const SELF := "res://scripts/world/life/town_spaceport.gd"
const LOOK := "res://scripts/world/looks/spaceport_look.gd"
const WAREHOUSE := "res://scripts/world/station/warehouse.gd"
const WH_LOOK := "res://scripts/world/looks/warehouse_look.gd"
const HOVER := "res://scripts/world/station/hover_loader.gd"
const PORT_TRAFFIC := "res://scripts/world/life/port_traffic.gd"   # (the economy's freighters on its pads)
const POOL_SHADER := "res://shaders/world/lamp_pool.gdshader"
const TICK := 0.25             # s between its looks round (its build, solids, lights, people, loaders)
const NEAR := 280.0            # m from its middle: its people at their posts within this
const FAR := 420.0             # ...and gone past this
const MIDDLE := Vector3(140.0, 0, 0)   # (its middle, town-local: between the field, the terminal and the tower)
const FLOODS := 3              # real lights at the masts at the most
const FLOOD_NEAR := 170.0      # m: a mast's real light fades out from here (the camera's)
const FLOOD_RANGE := 58.0
const FLOOD_ENERGY := 2.6
const FLOOD_COLOR := Color(0.86, 0.92, 1.0)   # (a floodlight's: cold white)
const POOL_GLOW := 0.2         # its glows' strength on the ground
const ROOM_NEAR := 75.0        # m: its rooms' lights on within this of the camera
const DOOR_TIME := 0.9         # s its doors take to open
const DOOR_CALL := 3.4         # m from a doorway (either side) its doors open for you or its people
const DOOR_LINGER := 1.6       # s they stay open after
const ON_FIELD := 26.0         # m from the field's middle: your ship's on it (its loaders out)

# (What a port's warehouse and its loaders read of the port they're in - CosmosHangar's names: none of its staff here.)
var emp := ""
var built := false
var platform := 0
var _blocks: Array = []
var _boxes: Array = []
var _cells_n := 0
var seats: Array = []
var people: Array = []
var _staff: Array = []
var _spawned := 0
# Its own.
var town: Node3D = null
var cosmos: Node = null
var st := {}                   # (everything else: its build's job, its solids, doors, lights, people...)

static var _pool_mat: ShaderMaterial


## City `t`'s spaceport (made if missing) - null for a village (its field as it is).
static func ensure(t: Node3D, c: Node) -> Node3D:
	if t == null or str(t.site.get("kind", "")) != "city":
		return null
	var n := t.get_node_or_null("Spaceport") as Node3D
	if n == null or n.is_queued_for_deletion():
		n = (load(SELF) as GDScript).new()
		n.name = "Spaceport"
		n.set("town", t)
		n.set("cosmos", c)
		n.set("emp", str(t.site.get("empire", "")))
		t.add_child(n)
	return n


## Its build's signature (the look's VERSION and this file's PLAN).
static func plan_of() -> String:
	return "port-1|%d" % int((load(LOOK) as GDScript).get("VERSION"))


## The masts' glows' material (shared: the town lamps' shader, a floodlight's cold white).
static func pool_material() -> ShaderMaterial:
	if _pool_mat == null:
		_pool_mat = ShaderMaterial.new()
		_pool_mat.shader = load(POOL_SHADER)
	_pool_mat.set_shader_parameter("glow", FLOOD_COLOR)
	_pool_mat.set_shader_parameter("near_far", Vector2(30.0, 70.0))
	_pool_mat.set_shader_parameter("strength", POOL_GLOW)
	_pool_mat.set_shader_parameter("near_keep", 0.55)
	return _pool_mat


func _exit_tree() -> void:
	if st.has("job"):
		Jobs.drop(int(st["job"]))
		st.erase("job")
	_people_gone()


func _process(delta: float) -> void:
	if town == null or not is_instance_valid(town) or not town.built:
		return
	_doors_step(delta)
	_lights_fade(delta)
	st["t"] = float(st.get("t", 0.0)) - delta
	if float(st["t"]) > 0.0:
		return
	st["t"] = TICK
	if not _build_step():
		return
	_solids_step()
	_lit_step()
	_floods_step()
	_people_step()
	_loaders_step()


# --- Its build ------------------------------------------------------------------------------------------

## Built (as the look is now)? Else its build started on a worker - or, done, put in. True once it's in.
func _build_step() -> bool:
	var want := plan_of()
	if str(get_meta("plan", "")) == want and st.has("made"):
		return true
	if st.has("job"):
		if not Jobs.done(int(st["job"])):
			return false
		Jobs.wait(int(st["job"]))
		st.erase("job")
		var out: Dictionary = (st["box"] as Dictionary).get("v", {})
		st.erase("box")
		if out.is_empty():
			return false
		_put_in(out)
		set_meta("plan", want)
		return true
	if not _warmed():
		return false
	var LK := load(LOOK) as GDScript   # (loaded here: no load() on a worker)
	var site: Dictionary = town.site.duplicate()
	var box := {"v": {}}
	st["box"] = box
	var SP := load(SELF) as GDScript
	st["job"] = Jobs.add(func():
		var v: Dictionary = LK.call("build", 0, {"site": site})
		if not v.is_empty():
			for k in ["body", "lamps", "glass", "pools", "leaf", "leaf_glass"]:   # (its meshes made here too)
				v[k] = SP.call("_mesh_of", v[k])
		box["v"] = v, false, "spaceport")
	return false


## The warehouse's look and its containers' (kept by theirs once made) made on a worker before the first port puts them
## in - in its frame they were 40 ms. True when they are.
static func _warmed() -> bool:
	if Engine.has_meta("port_warmed"):
		return true
	if not Engine.has_meta("port_warming"):
		var WL := load(WH_LOOK) as GDScript
		var CL := load("res://scripts/world/looks/container_look.gd") as GDScript
		Engine.set_meta("port_warming", Jobs.add(func():
			WL.call("build", 0, {})
			for i in 3:
				CL.call("mesh_of", i), false, "warehouse"))
		return false
	var id := int(Engine.get_meta("port_warming"))
	if not Jobs.done(id):
		return false
	Jobs.wait(id)
	Engine.remove_meta("port_warming")
	Engine.set_meta("port_warmed", true)
	return true


## Its meshes, doors, lights and warehouse in (what an older build put in taken out first).
func _put_in(out: Dictionary) -> void:
	for ch in get_children():
		if str(ch.name) in ["Body", "Lamps", "Glass", "Pools", "Doors", "Rooms"]:
			ch.name = str(ch.name) + "_old"
			ch.queue_free()
	_unsolid()
	_people_gone()
	var hull := EmpireKit.mat("hull", emp if EmpireKit.LOOKS.has(emp) else "minoa")
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _mesh_of(out["body"])
	body.material_override = hull
	body.visibility_range_end = 6000.0
	add_child(body)
	var lamps := MeshInstance3D.new()
	lamps.name = "Lamps"
	lamps.mesh = _mesh_of(out["lamps"])
	lamps.material_override = CosmosTown.material(emp)
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamps.visibility_range_end = 6000.0
	add_child(lamps)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	glass.mesh = _mesh_of(out["glass"])
	glass.material_override = CosmosHangar._glass_mat()
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.visibility_range_end = 1500.0
	add_child(glass)
	var pools := MeshInstance3D.new()
	pools.name = "Pools"
	pools.mesh = _mesh_of(out["pools"])
	pools.material_override = pool_material()
	pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pools.visibility_range_end = 3000.0
	add_child(pools)
	st["lit"] = -1.0
	# Its doors' leaves (a frame and a pane each: the two meshes shared).
	var leaf := _mesh_of(out["leaf"])
	var pane := _mesh_of(out["leaf_glass"])
	var dn := Node3D.new()
	dn.name = "Doors"
	add_child(dn)
	var LK := load(LOOK) as GDScript
	var lw: float = LK.call("leaf_w")
	var doors: Array = []
	for d: Dictionary in out["doors"]:
		var leaves: Array = []
		for i in 2:
			var lf := Node3D.new()
			lf.name = "Leaf%d_%d" % [doors.size(), i]
			for p in [[leaf, hull], [pane, CosmosHangar._glass_mat()]]:
				var mi := MeshInstance3D.new()
				mi.mesh = p[0]
				mi.material_override = p[1]
				mi.visibility_range_end = 400.0
				lf.add_child(mi)
			dn.add_child(lf)
			leaves.append(lf)
		doors.append({"at": d["at"], "in": d["in"], "w": float(d["w"]), "lw": lw, "k": 0.0, "want": 0.0, "leaves": leaves})
	st["doors"] = doors
	_place_doors()
	# Its rooms' lights (on while you're near), its masts' heads (the real lights' places).
	var rooms := Node3D.new()
	rooms.name = "Rooms"
	add_child(rooms)
	for p: Vector3 in out["inner"]:
		var o := OmniLight3D.new()
		o.position = p
		o.omni_range = 15.0
		o.omni_attenuation = 0.9
		o.light_energy = 1.2
		o.light_color = Color(1.0, 0.93, 0.82)
		o.shadow_enabled = false
		o.visible = false
		rooms.add_child(o)
	st["floods_at"] = out["floods"]
	st["posts"] = out["posts"]
	# The container warehouse (the station ports' - its meshes, rack, doors and office its own).
	var W: Array = LK.get("WAREHOUSE")
	var wh := get_node_or_null("Warehouse") as Node3D
	if wh == null:
		wh = (load(WAREHOUSE) as GDScript).new()
		wh.name = "Warehouse"
		wh.transform = Transform3D(Basis(W[1], Vector3.UP, W[2]), W[0])
		add_child(wh)
	else:
		wh.transform = Transform3D(Basis(W[1], Vector3.UP, W[2]), W[0])
	st["solids"] = (out["solids"] as Array) + _warehouse_solids(wh)
	st.erase("solids_of")
	st["made"] = true


static func _mesh_of(a) -> Mesh:
	if a is Mesh:
		return a   # (made on the worker)
	var m := ArrayMesh.new()
	if a is Array and not (a as Array).is_empty() and a[Mesh.ARRAY_VERTEX] != null and (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## The warehouse's blocks (town-local AABBs): its walls, the lintel over its doorway, its roof, its office's partitions and
## furniture, its floor plate - its leaves not (they slide open as you come).
func _warehouse_solids(wh: Node3D) -> Array:
	var WL := load(WH_LOOK) as GDScript
	var H: float = WL.get("HEIGHT")
	var hl: float = float(WL.get("LEN")) * 0.5
	var hd: float = float(WL.get("DEEP")) * 0.5
	var xf := wh.transform
	var box := func(r: Array, y0: float, y1: float) -> AABB:
		var a: Vector3 = xf * Vector3(r[0], y0, r[1])
		var b: Vector3 = xf * Vector3(r[2], y1, r[3])
		var lo := Vector3(minf(a.x, b.x), y0, minf(a.z, b.z))
		return AABB(lo, Vector3(absf(a.x - b.x), y1 - y0, absf(a.z - b.z)))
	var out: Array = []
	for r: Array in WL.call("walls"):
		out.append(box.call(r, 0.0, H))
	out.append(box.call([-float(WL.get("DOOR_W")) * 0.5, -hd, float(WL.get("DOOR_W")) * 0.5, -hd + float(WL.get("WALL"))], float(WL.get("DOOR_H")), H))
	out.append(box.call([-hl, -hd, hl, hd], H - 0.4, H + 0.3))
	out.append(box.call([-hl, -hd, hl, hd], -0.3, float(WL.get("FLOOR_T"))))
	var op: Dictionary = WL.call("office_parts")
	for r: Array in op["feet"]:
		out.append(box.call(r, 0.0, 1.3))
	return out


# --- Solid --------------------------------------------------------------------------------------------------

## Its blocks in the town's solids (again, if the town's were made anew).
func _solids_step() -> void:
	var arr = town.get("_solids")
	if not (arr is Array) or not st.has("solids"):
		return
	if st.has("solids_of") and is_same(st["solids_of"], arr):
		return
	st["idx0"] = (arr as Array).size()
	CosmosLandingField.add_solids(town, st["solids"])
	st["solids_of"] = arr


## Its blocks out of the town's (an older build's): emptied where they are - the grid's indices kept.
func _unsolid() -> void:
	var arr = town.get("_solids") if town else null
	if not (arr is Array) or not st.has("solids_of") or not is_same(st["solids_of"], arr):
		st.erase("solids_of")
		return
	var i0 := int(st.get("idx0", 0))
	var mine: Array = st.get("solids", [])
	for k in mine.size():
		var i := i0 + k
		if i < (arr as Array).size() and (arr as Array)[i] == mine[k]:
			(arr as Array)[i] = AABB(Vector3(0, -9000.0, 0), Vector3.ZERO)
	st.erase("solids_of")


# --- Its doors ----------------------------------------------------------------------------------------------

## (Each frame) Its doors: called open by you (or one of its people) near a doorway either side - opening, held a while,
## shutting.
func _doors_step(delta: float) -> void:
	var doors: Array = st.get("doors", [])
	if doors.is_empty():
		return
	var near: Array = []
	var w: Node3D = cosmos.get("walker") if cosmos and is_instance_valid(cosmos) and is_instance_valid(cosmos.get("walker")) else null
	if w != null and is_instance_valid(w):
		near.append(town.to_local(w.global_position))
	var moved := false
	for d: Dictionary in doors:
		var at: Vector3 = d["at"]
		var call := false
		for p: Vector3 in near:
			if Vector2(p.x - at.x, p.z - at.z).length() < DOOR_CALL and absf(p.y - at.y) < 3.0:
				call = true
		for x in st.get("walking", []):   # (one of its people going through)
			if is_instance_valid(x) and Vector2(x._tl.x - at.x, x._tl.z - at.z).length() < DOOR_CALL:
				call = true
		d["want"] = DOOR_LINGER if call else maxf(float(d["want"]) - delta, 0.0)
		var to := 1.0 if float(d["want"]) > 0.0 else 0.0
		if not is_equal_approx(float(d["k"]), to):
			d["k"] = move_toward(float(d["k"]), to, delta / DOOR_TIME)
			moved = true
	if moved:
		_place_doors()


## The leaves where their doors' openness puts them: shut, meeting in the middle of the doorway (just inside it); open,
## slid aside behind the wall either side - nothing in the opening.
func _place_doors() -> void:
	for d: Dictionary in st.get("doors", []):
		var inn: Vector3 = d["in"]
		var along := Vector3.UP.cross(inn)
		var lw: float = d["lw"]
		var k := smoothstep(0.0, 1.0, float(d["k"]))
		var b := Basis(along, Vector3.UP, inn)
		for i in 2:
			var sd := -1.0 if i == 0 else 1.0
			var lf: Node3D = d["leaves"][i]
			if not is_instance_valid(lf):
				continue
			var off := sd * (lw * 0.5 - 0.02 + k * (lw + 0.06))
			lf.transform = Transform3D(b, (d["at"] as Vector3) + inn * (0.06 + i * 0.09) + along * off)


# --- By night -----------------------------------------------------------------------------------------------

## Its lamps and glows with the town's light (0 day .. 1 night).
func _lit_step() -> void:
	var lit := maxf(float(town.get("lit")), 0.0)
	if absf(lit - float(st.get("lit", -1.0))) < 0.004:
		return
	st["lit"] = lit
	for nm in ["Lamps", "Pools"]:
		var mi := get_node_or_null(nm) as MeshInstance3D
		if mi:
			mi.set_instance_shader_parameter("lamp_lit", lit)
	var pl := get_node_or_null("Pools") as Node3D
	if pl:
		pl.visible = lit > 0.005


## The real lights: the FLOODS mast heads nearest the camera lit by night (out of FLOOD_NEAR, faded out); none while
## you're aboard or indoors elsewhere. Its rooms' lights on while the camera's near.
func _floods_step() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var at := town.to_local(cam.global_position) if cam else Vector3.INF
	var rooms := get_node_or_null("Rooms")
	if rooms:
		for o in rooms.get_children():
			(o as Node3D).visible = at != Vector3.INF and (o as Node3D).position.distance_to(at) < ROOM_NEAR
	var lit := float(st.get("lit", 0.0))
	var w: Node = cosmos.get("walker") if cosmos and is_instance_valid(cosmos) else null
	var aboard := w != null and is_instance_valid(w) and w.get("deck") != null
	var cands: Array = []
	if lit > 0.02 and at != Vector3.INF and not aboard:
		var heads: Array = st.get("floods_at", [])
		for i in heads.size():
			var h: Vector3 = heads[i][0]
			var d := Vector2(h.x - at.x, h.z - at.z).length()
			if d < FLOOD_NEAR:
				cands.append([d, i])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	cands.resize(mini(cands.size(), FLOODS))
	var lights: Array = st.get("lights", [])
	while lights.size() < cands.size():
		var o := OmniLight3D.new()
		o.name = "Flood%d" % lights.size()
		o.light_color = FLOOD_COLOR
		o.omni_range = FLOOD_RANGE
		o.omni_attenuation = 0.7
		o.shadow_enabled = false
		o.light_specular = 0.3
		o.light_energy = 0.0
		o.visible = false
		add_child(o)
		lights.append({"o": o, "head": -1, "want": 0.0})
	st["lights"] = lights
	var free: Array = []
	var taken := {}
	for L: Dictionary in lights:   # (those on a head still wanted keep it; the rest fade out, then go to another)
		var keep := cands.filter(func(c): return int(c[1]) == int(L["head"]))
		if keep.is_empty():
			L["want"] = 0.0
			if (L["o"] as OmniLight3D).light_energy < 0.05:
				free.append(L)
		else:
			taken[int(L["head"])] = true
			L["want"] = FLOOD_ENERGY * lit * (1.0 - smoothstep(FLOOD_NEAR * 0.7, FLOOD_NEAR, float(keep[0][0])))
	for c in cands:
		if taken.has(int(c[1])) or free.is_empty():
			continue
		var L: Dictionary = free.pop_front()
		var h: Array = st["floods_at"][int(c[1])]
		L["head"] = int(c[1])
		(L["o"] as OmniLight3D).position = (h[0] as Vector3) + (h[1] as Vector3) * 6.0 - Vector3(0, 4.0, 0)
		(L["o"] as OmniLight3D).light_energy = 0.0
		L["want"] = FLOOD_ENERGY * lit * (1.0 - smoothstep(FLOOD_NEAR * 0.7, FLOOD_NEAR, float(c[0])))


## (Each frame) The real lights toward what they're wanted at.
func _lights_fade(delta: float) -> void:
	for L: Dictionary in st.get("lights", []):
		var o: OmniLight3D = L["o"]
		if not is_instance_valid(o):
			continue
		o.light_energy = move_toward(o.light_energy, float(L["want"]), delta * FLOOD_ENERGY * 1.5)
		var on := o.light_energy > 0.004
		if o.visible != on:
			o.visible = on


# --- Its people ---------------------------------------------------------------------------------------------

## You near: its people at their posts (one a tick - each made in a frame of its own); far: gone.
func _people_step() -> void:
	var w: Node3D = cosmos.get("walker") if cosmos and is_instance_valid(cosmos) and is_instance_valid(cosmos.get("walker")) else null
	var mine: Dictionary = st.get("people", {})
	for k in mine.keys():
		if not is_instance_valid(mine[k]) or (mine[k] as Node).is_queued_for_deletion():
			mine.erase(k)
	st["people"] = mine
	if w == null or not is_instance_valid(w):
		return
	var d := town.to_local(w.global_position).distance_to(MIDDLE)
	if d > FAR:
		_people_gone()
		return
	if d > NEAR:
		return
	var posts: Array = st.get("posts", []).duplicate()
	var wh := get_node_or_null("Warehouse")
	if wh and wh.has_method("office_seat"):   # (the warehouse's foreman at his desk)
		var seat: Dictionary = wh.call("office_seat")
		if not seat.is_empty():
			posts.append(["foreman", seat["at"], seat["face"], true])
	var tname := str(town.site.get("name", ""))
	for i in posts.size():
		var key := "spaceport:%d" % i
		if mine.has(key):
			continue
		var p: Array = posts[i]
		var who := str(p[0])
		var seed := hash("%s#%s" % [tname, key])
		var x := CosmosNpc.new()
		x.cosmos = cosmos
		x.citizen_of(town, seed)
		x.role = "trader"   # (at a post: no weapon, no patrol)
		x.weapon = ""
		x.set_meta("civic", key)   # (not one of the town's own out in its streets - Cosmos counts those)
		x.set_meta("port_who", who)
		x.name = "Port" + who.capitalize()
		x.label = _label(who, seed)
		x.set("_wait", INF)
		x.facing = p[2]
		x.set("_sit", bool(p[3]))
		cosmos.world.add_child(x)
		x.global_position = town.to_global(p[1])
		cosmos.citizens.append(x)
		mine[key] = x
		return


func _people_gone() -> void:
	var mine: Dictionary = st.get("people", {})
	for k in mine:
		var x = mine[k]
		if is_instance_valid(x):
			if cosmos and is_instance_valid(cosmos):
				(cosmos.get("citizens") as Array).erase(x)
			x.queue_free()
	st["people"] = {}


## A person of the port's name and calling.
static func _label(who: String, seed: int) -> String:
	var g: String = People.GIVEN[absi(seed) % People.GIVEN.size()]
	var f: String = People.FAMILY[absi(seed / 7) % People.FAMILY.size()]
	match who:
		"clerk": return "%s %s, the port's clerk" % [g, f]
		"guide": return "%s %s, at the port's information desk" % [g, f]
		"controller": return "%s %s, the tower's controller" % [g, f]
		"foreman": return "%s %s, the warehouse's foreman" % [g, f]
	return "%s %s, a traveller" % [g, f]


## (Cosmos.terminal_here) One of a spaceport's people in reach: [prompt, "spaceport:<id>"] - or [].
static func prompt(c: Node) -> Array:
	var w: Node3D = c.get("walker")
	if w == null or not is_instance_valid(w):
		return []
	for x in c.get("citizens"):
		if is_instance_valid(x) and x.has_meta("port_who") and not x.dead and x.global_position.distance_to(w.global_position) < (3.8 if str(x.get_meta("port_who")) in ["clerk", "guide", "controller", "foreman"] else 3.0):
			var who := str(x.get_meta("port_who"))
			return ["Talk to the %s" % who, "spaceport:%d" % x.get_instance_id()]
	return []


## (Cosmos.use_terminal) Talking to one of its people.
static func use(c: Node, id: String) -> void:
	var x := instance_from_id(int(id.trim_prefix("spaceport:")))
	if not is_instance_valid(x) or not x.has_meta("port_who"):
		return
	var t: Node = x.get("town")
	if not is_instance_valid(t):
		return
	var port := t.get_node_or_null("Spaceport")
	var me := str(x.label)
	var tn := str(t.site.get("name", ""))
	var bye := ["Farewell", func(): c.converse([[me, "Safe flight."]], [])]
	var no := CosmosSandbox.refused_in(t)
	match str(x.get_meta("port_who")):
		"clerk":
			if no != "":
				c.converse([[me, no]], [bye])
				return
			c.converse([[me, "Welcome to the spaceport of %s. Shuttles and couriers come down on the pads either side of the field; your own ship sets down in the middle." % tn]],
				[["What's on the field?", func(): c.converse([[me, field_news(c, t)]], [bye])],
				["How do I get a ride?", func(): c.converse([[me, "Ask a pilot. When a ship's down, its pilot walks the town till it's time to go - find him and name your price. The local pilot keeps a house by the field too."]], [bye])],
				bye])
		"guide":
			c.converse([[me, "The tower's across the field from the warehouse. Cargo goes through the warehouse - its foreman sits in the office at the back. The ore buyer and the local pilot keep their houses where the field meets the town; parcels go to the logistics house just inside."]], [bye])
		"controller":
			c.converse([[me, "Tower. %s" % field_news(c, t)]],
				[["Can I go up?", func(): c.converse([[me, "The cab's for the watch only - the lift's keyed. You'll see the whole port from your own ship's bridge anyway."]], [bye])], bye])
		"foreman":
			var wh := port.get_node_or_null("Warehouse") if port else null
			var hello := str(wh.call("foreman_line", "hello")) if wh and wh.has_method("foreman_line") else "Warehouse office."
			if no != "":
				c.converse([[me, no]], [bye])
				return
			c.converse([[me, hello]],
				[["Buy or sell cargo", func(): _cargo(c, x, t)],
				["Who are you?", func(): c.converse([[me, str(wh.call("foreman_line", "who")) if wh else "The foreman."]], [bye])],
				bye])
		_:
			var lines := ["Waiting on the shuttle. Third time they've moved the hour.", "First time off this world. Don't tell my mother how much the fare was.",
				"They say the floodlights can be seen from orbit. I believe it.", "My crates went up on the courier this morning. I'm following them.",
				"I watch the ships come down. Never gets old."]
			c.converse([[me, str(lines[absi(hash(me)) % lines.size()])]], [])


## The foreman's cargo: the city's port's market (market_of) - your ship on the field, the loaders carrying what you buy
## to it; not on it, he tells you so.
static func _cargo(c: Node, x: Node, t: Node) -> void:
	var me := str(x.label)
	var port := t.get_node_or_null("Spaceport")
	var sid := market_of(t)
	if sid == "":
		c.converse([[me, "No trade through here today - nothing's coming up from the stations."]], [])
		return
	if port == null or not bool(port.call("ship_on_field")):
		c.converse([[me, "Land your ship on our field first - the middle, between the markings. My loaders carry the containers out to its hatch."]], [])
		return
	c.call("open_service", 1, sid)


## A city's market: its spaceport's (CityPorts - the economy's city port: its stock, its prices, the freighters'
## trade); its port not known yet, the station of this system its trade goes through (its own empire's, else any) -
## "" none.
static func market_of(t: Node) -> String:
	var cp := str((load(PORT_TRAFFIC) as GDScript).call("port_of", t))
	if cp != "" and Galaxy.has_market(cp):
		return cp
	var sys: Dictionary = Galaxy.system(Galaxy.current_system) if Galaxy.systems.has(Galaxy.current_system) else {}
	var ids: Array = sys.get("stations", [])
	var e := str(t.site.get("empire", ""))
	for id in ids:
		if Galaxy.stations.has(id) and Galaxy.station_owner(str(id)) == e:
			return str(id)
	for id in ids:
		if Galaxy.stations.has(id):
			return str(id)
	return ""


## The field now, in a controller's words: the pads with a ship down, the next one due.
static func field_news(c: Node, t: Node) -> String:
	var pads: Array = CosmosLandingField.pads_of(t.site)
	var down := 0
	var next := INF
	var emp := str(t.site.get("empire", ""))
	for p: Dictionary in pads:
		var key := CosmosLandingField.key_of(t.planet, t.site, p)
		var s := CosmosLandingField.slot_at(key, p, Galaxy.time, emp)
		if s["busy"] and Galaxy.time >= float(s["land"]) and Galaxy.time < float(s["leave"]):
			down += 1
		var n := CosmosLandingField.next_busy(key, p, Galaxy.time, emp)
		if not n.is_empty():
			next = minf(next, float(n["land"]) - Galaxy.time)
	var out := "%d of our %d pads have a ship down on them." % [down, pads.size()]
	if next < INF:
		out += " Next one's due in %s." % ("a minute" if next < 90.0 else "%d minutes" % roundi(next / 60.0))
	return out


# --- Its loaders --------------------------------------------------------------------------------------------

## Your ship landed on this city's field (its middle) - here, not in another system.
func ship_on_field() -> bool:
	var s: Node3D = cosmos.get("ship") if cosmos and is_instance_valid(cosmos) else null
	if s == null or not is_instance_valid(s) or not s.visible or bool(cosmos.get("ship_elsewhere")) or str(s.get("state")) != "landed":
		return false
	var l := town.to_local(s.global_position)
	var p: Vector3 = town.get("port")
	return Vector2(l.x - p.x, l.z - p.z).length() < ON_FIELD and absf(l.y) < 30.0


## Your ship on the field and you near: its loaders' crew out (their lead "Loader", its meta "field": they watch your
## hold - what you buy carried out to it, what you sell carried back); else they go.
func _loaders_step() -> void:
	var ld := get_node_or_null("Loader") as Node3D
	var w: Node3D = cosmos.get("walker") if cosmos and is_instance_valid(cosmos) and is_instance_valid(cosmos.get("walker")) else null
	var ship: Node3D = cosmos.get("ship") if cosmos and is_instance_valid(cosmos) else null
	var near := ship != null and is_instance_valid(ship) and (w == null or not is_instance_valid(w) or town.to_local(w.global_position).distance_to(MIDDLE) < FAR)
	var on := near and ship_on_field()
	if on and ld == null:
		ld = (load(HOVER) as GDScript).new()
		ld.name = "Loader"
		ld.set("cosmos", cosmos)
		ld.set_meta("crew_n", 3)
		ld.set_meta("field", true)
		add_child(ld)
	elif not on and ld != null and not ld.is_queued_for_deletion():
		for h in ld.call("crew"):
			if h != ld:
				h.queue_free()
		if ld.has_method("_shut"):
			ld.call("_shut")
		ld.queue_free()
	var f: Node3D = cosmos.call("focus") if cosmos and is_instance_valid(cosmos) and cosmos.has_method("focus") else null
	_freight_step(f != null and is_instance_valid(f) and town.to_local(f.global_position).distance_to(MIDDLE) < FAR)


## The freighters down on its pads (port_traffic.gd's crews_wanted - each with its cargo plan): a crew of its loaders
## each, "Loader_pad<id>" (hover_loader.gd's NPC crew: its metas "pad", "ship" and "field" - PT.CREW_N of them), out of
## the warehouse to it and back; a crew whose pad has none goes once it's home in its parking place (never in your
## sight); you far (`near` false), all go.
func _freight_step(near: bool) -> void:
	var PT := load(PORT_TRAFFIC) as GDScript
	var want: Dictionary = PT.call("crews_wanted", cosmos, town) if near else {}
	for pad in want:
		var nm := "Loader_pad%d" % int(pad)
		var ld := get_node_or_null(nm)
		if ld == null or ld.is_queued_for_deletion():
			ld = (load(HOVER) as GDScript).new()
			ld.name = nm
			ld.set("cosmos", cosmos)
			ld.set_meta("crew_n", int(PT.get("CREW_N")))
			ld.set_meta("pad", int(pad))
			ld.set_meta("field", true)
			ld.set_meta("ship", want[pad])
			add_child(ld)
		elif ld.get_meta("ship", null) != want[pad]:
			ld.set_meta("ship", want[pad])
	var wh := get_node_or_null("Warehouse")
	for ld in get_children():
		if not str(ld.name).begins_with("Loader_pad") or str(ld.name).contains("_h") or ld.is_queued_for_deletion():
			continue
		if want.has(int(ld.get_meta("pad", 0))):
			continue
		var crew: Array = ld.call("crew")
		var home := near and wh != null
		for h in crew:
			if home and (bool(h.call("busy")) or (h as Node3D).position.distance_to(wh.call("park_at", int(h.get("_park")))) > 0.6):
				home = false
		if near and not home:
			continue
		for h in crew:
			if h != ld:
				h.queue_free()
		ld.queue_free()
