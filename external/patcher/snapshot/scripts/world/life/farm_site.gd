extends Node3D
## One city's farmland in the 3D game (town_farms.gd makes it near the city, a child of its planet in the city's frame -
## CosmosTown.frame: town-local; no class name - loaded by path). Its plan and every mesh made on a worker
## (town_farms.gd plan, farmland_look.gd's fields and buildings, each on the world's ground), put in a piece a frame:
## each field's ground and standing grain (seen from afar), its walls and vines (near), its olive trees (a MultiMesh -
## its buffer the worker's), the farmhouses and the market (farm_building.gd: solid, their doors swinging). No plants or
## boulders on its fields (PlanetShape.set_bare - the ground round you redone without them). Within LIFE_NEAR of you
## its life: the hover vehicles at their rounds (farm_vehicle.gd - their farmers at the helm), its folk on foot
## (farm_folk.gd - the farmers between their parked vehicles and their doors, the hands along the rows, the keeper
## behind the market's counter), the hover loaders on the freight's runs (farm_freight.gd: from the farm warehouses to
## the city's warehouse, from there to the spaceport's container warehouse - its doors called open, the container they
## bring set down in its rack), all of it a function of the galaxy's clock: let go and made again, it's where it was.
## (Its loaders: children of its child "Freight" - found by name, nothing added to this live node's members.)

const TF := preload("res://scripts/world/life/town_farms.gd")
const FL := preload("res://scripts/world/looks/farmland_look.gd")
const FP := preload("res://scripts/world/looks/farm_plants.gd")
const FY := preload("res://scripts/world/looks/farm_yard.gd")
const FHL := preload("res://scripts/world/looks/farm_hover_look.gd")
const FV := preload("res://scripts/world/life/farm_vehicle.gd")
const RIDE := "res://scripts/world/life/hover_ride.gd"   # (how they lean, their dust)
const FOLK := preload("res://scripts/world/life/farm_folk.gd")
const FB := preload("res://scripts/world/life/farm_building.gd")
const FWL := preload("res://scripts/world/looks/farm_warehouse_look.gd")
const FF := preload("res://scripts/world/life/farm_freight.gd")
const BOX := preload("res://scripts/world/looks/container_look.gd")
const DOOR_CALL := 34.0         # m from the spaceport warehouse's doorway: a loader calls its doors open
const LIFE_NEAR := 900.0        # m from the city's middle: its vehicles and folk out
const LIFE_FAR := 1150.0
const PEOPLE_NEAR := 320.0      # m from the camera: a person's model made
const PEOPLE_FAR := 420.0
const FIELD_VIS := 3200.0       # m: a field's ground seen this far
const NEAR_VIS := 650.0         # ...its walls and vines
const WHOLE := 110.0            # m past a field's edge: its grain and hedges one mesh each (nearer: their 16 m blocks)
const TREE_VIS := 1100.0        # ...its olive trees
const WAIT_ROADS := 25.0        # s: the most it waits for its world's roads (and waters) to be made
const WALK := 1.3               # m/s: a farmer on foot
const HAND_STEP := 10.0         # m: a hand's walk between stops along a row
const HAND_STOP := 9.0          # s stooped to the plants at each

static var _vmeshes := {}       # "kind|emp" -> {hull, glow, deck} - or [job, out] while it's made
static var _mat: ShaderMaterial

var cosmos: Node
var planet: Node3D
var site := {}
var index := 0
var plan := {}
var _job := -1
var _out := {}
var _queue: Array = []          # (the worker's pieces still to put in: one a tick)
var _b: Array = []              # its buildings (farm_building.gd)
var _v: Array = []              # its vehicles (farm_vehicle.gd), each its plan's - or null
var _f: Array = []              # its folk (farm_folk.gd)
var _rounds := {}               # vehicle index -> [cycle, round]
var _ground: Callable
var _c := Vector3.ZERO          # (its planet's middle, town-local: the ground's up)
var _t := 0.0
var _waited := 0.0


func setup(c: Node, pl: Node3D, s: Dictionary, i: int) -> void:
	cosmos = c
	planet = pl
	site = s
	index = i
	transform = CosmosTown.frame(s, pl.radius)
	_c = transform.affine_inverse() * Vector3.ZERO
	_ground = ground_fn(pl.shape, transform)


## The world's ground under town-local (x, z) as a town-local point (`xf` the city's frame) - any thread.
static func ground_fn(shape: PlanetShape, xf: Transform3D) -> Callable:
	var inv := xf.affine_inverse()
	var R := shape.radius
	return func(x: float, z: float) -> Vector3:
		var d := (xf * Vector3(x, 0.0, z)).normalized()
		return inv * (d * (R + shape.height(d)))


## As ground_fn, but over the water too (a lake's, a river's, the sea's surface where it's over the ground): what the
## hover vehicles ride on - they hover over everything.
static func hover_fn(shape: PlanetShape, xf: Transform3D) -> Callable:
	var inv := xf.affine_inverse()
	var R := shape.radius
	return func(x: float, z: float) -> Vector3:
		var d := (xf * Vector3(x, 0.0, z)).normalized()
		return inv * (d * (R + maxf(shape.height(d), shape.water_level(d))))


func buildings() -> Array:
	return _b


func vehicles() -> Array:
	return _v.filter(func(v): return v != null and is_instance_valid(v)) + loaders()


## Its freight's hover loaders now made (children of its "Freight" node; each its meta "li": its plan's).
func loaders() -> Array:
	var fr := get_node_or_null("Freight")
	if fr == null:
		return []
	return fr.get_children().filter(func(v): return is_instance_valid(v) and not v.is_queued_for_deletion())


func folk() -> Array:
	return _f.filter(func(x): return is_instance_valid(x))


## Built: its plan in and every piece put in.
func is_built() -> bool:
	return not plan.is_empty() and _queue.is_empty() and _job < 0


# --- Made: the plan and its meshes on a worker, put in a piece a tick ----------------------------------------------

func tick(dt: float, focus: Vector3) -> void:
	if plan.is_empty():
		if _job < 0:
			_start(dt)
		elif Jobs.done(_job):
			Jobs.wait(_job)
			_job = -1
			_take(_out)
			_out = {}
		return
	if not _queue.is_empty():
		_put_one()
		return
	var d := global_position.distance_to(focus)
	_t -= dt
	if _t <= 0.0:
		_t = 0.25
		_life(d)
		_holes(d)
		_beds(focus)
		_grove_wind()
	_trees(focus)
	_animate(dt, focus)


## The world's ground not drawn under its fields (terrain.gdshader's fields - the nearest farm's; their ground is
## this farm's mesh): its built fields handed to its planet's ground, each HOLE_IN m inside its own.
const HOLE_IN := 0.4
func _holes(d: float) -> void:
	var mat = planet.get("material") if is_instance_valid(planet) else null
	if not (mat is ShaderMaterial):
		return
	var me := get_instance_id()
	var owner := int(mat.get_meta("farm_owner", 0))
	var o = instance_from_id(owner) if owner != 0 and owner != me else null
	if o is Node and (o as Node).is_inside_tree() and float(mat.get_meta("farm_d", 1e18)) < d - 50.0:
		return   # (a nearer farm's)
	mat.set_meta("farm_d", d)
	var fs: Array = plan.get("fields", [])
	var list := PackedVector4Array()
	var lo := 1e18
	var hi := 0.0
	for i in fs.size():
		if list.size() >= 128 or not has_node("Field%d" % i):
			continue
		var fd: Dictionary = fs[i]
		var r0 := float(fd["r0"]) + HOLE_IN
		var r1 := float(fd["r1"]) - HOLE_IN
		var da := HOLE_IN / maxf(r0, 1.0)
		var a0 := float(fd["a0"]) + da
		var a1 := float(fd["a1"]) - da
		if r1 <= r0 or a1 <= a0:
			continue
		list.append(Vector4(a0, a1, r0, r1))
		lo = minf(lo, r0)
		hi = maxf(hi, r1)
	var on := d < FIELD_VIS - 200.0   # (its fields drawn: the ground's holes under them only then)
	var sig := "%d|%d|%s|%s" % [me, list.size(), transform, on]
	if owner == me and str(mat.get_meta("farm_sig", "")) == sig:
		return
	mat.set_meta("farm_owner", me)
	mat.set_meta("farm_sig", sig)
	var c := transform.affine_inverse() * Vector3.ZERO   # (the planet's middle, in its frame)
	mat.set_shader_parameter("farm_inv", transform.affine_inverse())
	mat.set_shader_parameter("farm_c", Vector4(c.x, c.y, c.z, 1.0 if on else 0.0))
	mat.set_shader_parameter("farm_r", Vector2(lo, hi))
	mat.set_shader_parameter("fields", list)
	mat.set_shader_parameter("field_n", list.size())


## (Gone) its fields' holes in the ground given back.
func _holes_off() -> void:
	var mat = planet.get("material") if is_instance_valid(planet) else null
	if mat is ShaderMaterial and int(mat.get_meta("farm_owner", 0)) == get_instance_id():
		mat.set_shader_parameter("field_n", 0)
		mat.set_meta("farm_owner", 0)
		mat.set_meta("farm_sig", "")
		mat.set_meta("farm_d", 1e18)


func _start(dt: float) -> void:
	var sh: PlanetShape = planet.shape
	var roads: Array = []
	if planet.towns.size() > 1:
		roads = CosmosRoads.of(cosmos).roads_of(planet) if cosmos else []
	var waiting: bool = (planet.towns.size() > 1 and roads.is_empty()) or (sh.sea == 1 and sh.water == null)
	if waiting and _waited < WAIT_ROADS:
		_waited += dt
		return
	var pts: Array = []
	for rd in roads:
		pts.append(rd.get("pts", PackedVector3Array()))
	var s := site.duplicate()
	var towns: Array = planet.towns.duplicate()
	var cold := sh.sea == 2
	var L: Dictionary = sh.look if sh.look is Dictionary else {}
	var soil: Color = (L.get("land_low", FL.SOIL_C) as Color).lerp(FL.SOIL_C, 0.65)
	var emp := str(site.get("empire", ""))
	var out := {}
	_out = out
	var F: GDScript = get_script()   # (called on the script, never on this node: the job goes on by itself when you leave - _exit_tree)
	_job = Jobs.add(func(): F.call("_work_out", out, sh, s, towns, pts, cold, soil, emp), false, "farmland")


## (A worker's) The farmland worked out into `out`.
static func _work_out(out: Dictionary, sh: PlanetShape, s: Dictionary, towns: Array, pts: Array, cold: bool, soil: Color, emp: String) -> void:
	var r := _made(sh, s, towns, pts, cold, soil, emp)
	for f: Dictionary in r.get("fields", []):   # (each field's 16 m blocks as one mesh too, for further off: _put_one)
		f["whole"] = {"Canopy": _joined(f.get("canopy", [])), "Hedges": _joined(f.get("hedges", []))}
	out.merge(r)


## (Any thread) Meshes' arrays joined into one.
static func _joined(arrs: Array) -> Array:
	var out: Array = []
	if arrs.size() < 2:
		return out
	for a: Array in arrs:
		if a.size() != Mesh.ARRAY_MAX or a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		if out.is_empty():
			out = a.duplicate()
			if out[Mesh.ARRAY_INDEX] == null:   # (not indexed: as it is, its corners in order)
				out[Mesh.ARRAY_INDEX] = PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
			continue
		var n: int = (out[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var ix: PackedInt32Array = out[Mesh.ARRAY_INDEX]
		if a[Mesh.ARRAY_INDEX] == null:
			for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				ix.append(n + i)
		else:
			for i: int in a[Mesh.ARRAY_INDEX]:
				ix.append(n + i)
		out[Mesh.ARRAY_INDEX] = ix
		for k in Mesh.ARRAY_MAX:
			if k != Mesh.ARRAY_INDEX and out[k] != null and a[k] != null:
				var v: Variant = out[k]
				v.append_array(a[k])
				out[k] = v
	return out


## (A worker's) make()'s result - read back if made before for this world, city and roads with this code (town_cache.gd).
static func _made(sh: PlanetShape, s: Dictionary, towns: Array, roads: Array, cold: bool, soil: Color, emp: String) -> Dictionary:
	var TC: GDScript = load("res://scripts/world/life/town_cache.gd")
	var path: String = TC.path_for("farmland", [sh._cont.seed, sh.radius, sh.kind, sh.sea, sh.look, s, towns, roads, cold, soil, emp])
	var got = TC.read_var(path)
	if got is Dictionary and (got as Dictionary).has("fields"):
		_trees_made()   # (the groves' trees: made once, here on the worker)
		return got
	_trees_made()
	var r := make(sh, s, towns, roads, cold, soil, emp)
	TC.write_var(path, r)
	return r


static func _trees_made() -> void:
	for k: String in FP.DESIGN:
		FP.groves(k)


## (A worker's) the city's farmland made: {plan, fields [{far, near, trees}], buildings [{arrays, solids, doors,
## posts, xf}], olive}.
static func make(sh: PlanetShape, s: Dictionary, towns: Array, roads: Array, cold: bool, soil: Color, emp: String) -> Dictionary:
	var P: Dictionary = TF.plan(sh, s, towns, roads, cold)
	var xf := CosmosTown.frame(s, sh.radius)
	var ctx := {"ground": ground_fn(sh, xf), "c": xf.affine_inverse() * Vector3.ZERO, "soil": soil, "cold": cold}
	var fields: Array = []
	for fd: Dictionary in P["fields"]:
		var f: Dictionary = FL.field(fd, ctx)
		fields.append(f)
	var bl: Array = []
	for st: Dictionary in P["steads"]:
		var fr := stead_frame(sh, xf, st)
		var b: Dictionary
		match str(st["kind"]):
			"market": b = FL.market(emp, int(st["seed"]), float(fr["drop"]))
			"warehouse", "depot": b = FWL.warehouse(emp, int(st["seed"]), float(fr["drop"]), str(st["kind"]))
			_: b = FL.farmhouse(emp, int(st["seed"]), float(fr["drop"]))
		b["xf"] = fr["xf"]
		b["kind"] = st["kind"]
		if str(st["kind"]) in ["house", "market"]:   # (what stands about it, on its own ground: farm_yard.gd)
			var bx: Transform3D = fr["xf"]
			var gf: Callable = ctx["ground"]
			var C: Vector3 = ctx["c"]
			var stand := func(lx: float, lz: float) -> Transform3D:
				var q := bx * Vector3(lx, 0, lz)
				var p: Vector3 = gf.call(q.x, q.z)
				var u := (p - C).normalized()
				var x := (bx.basis.x - u * bx.basis.x.dot(u)).normalized()
				return Transform3D(Basis(x, u, x.cross(u)), p + u * 0.09)   # (over the world's ground: its triangles are longer than the yard's)
			var y: Dictionary = FY.yard(stand, bx, C, int(st["seed"]), FL.door_z(b), str(st["kind"]) == "market")
			(b["solids"] as Array).append_array(y["solids"])
			b["yard"] = y["arrays"]
			b["trees"] = y["trees"]
			b["tree"] = y["tree"]
		bl.append(b)
	return {"plan": P, "fields": fields, "buildings": bl}


## A building's frame on stead `st` (town-local: its door - its +x - towards the city, y the world's up at its
## middle, its terrace's top over the highest ground under it) and how far the ground falls under it: {xf, drop}.
static func stead_frame(sh: PlanetShape, xf: Transform3D, st: Dictionary) -> Dictionary:
	var inv := xf.affine_inverse()
	var R := sh.radius
	var a := float(st["a"])
	var c := Vector2(float(st["x"]), float(st["z"]))
	var bx := Vector2(-cos(a), -sin(a))
	var bz := Vector2(-bx.y, bx.x)
	var lo := INF
	var hi := -INF
	var us: Array = [-7.5, -3.0, 2.0, 6.0, 10.0]
	var vs: Array = [-5.5, 0.0, 5.5]
	if str(st.get("kind", "")) in ["warehouse", "depot"]:   # (a warehouse's terrace and its yard)
		var fr := FWL.foot(str(st["kind"]))
		us = [fr.position.x, lerpf(fr.position.x, fr.end.x, 0.25), lerpf(fr.position.x, fr.end.x, 0.5), lerpf(fr.position.x, fr.end.x, 0.75), fr.end.x]
		vs = [fr.position.y, lerpf(fr.position.y, fr.end.y, 0.33), lerpf(fr.position.y, fr.end.y, 0.67), fr.end.y]
	for u: float in us:
		for v: float in vs:
			var p := c + bx * u + bz * v
			var h := sh.height((xf * Vector3(p.x, 0.0, p.y)).normalized())
			lo = minf(lo, h)
			hi = maxf(hi, h)
	var top := hi + 0.05
	var d0 := (xf * Vector3(c.x, 0.0, c.y)).normalized()
	var o := inv * (d0 * (R + top))
	var up := (o - inv * Vector3.ZERO).normalized()
	var x3 := Vector3(bx.x, 0.0, bx.y)
	x3 = (x3 - up * x3.dot(up)).normalized()
	return {"xf": Transform3D(Basis(x3, up, x3.cross(up)), o), "drop": top - lo}


func _take(out: Dictionary) -> void:
	if not out.has("plan"):
		plan = {"fields": [], "steads": [], "vehicles": [], "folk": [], "goods": []}
		return
	plan = out["plan"]
	for i in (out["fields"] as Array).size():
		_queue.append(["field", i, out["fields"][i]])
	for i in (out["buildings"] as Array).size():
		_queue.append(["building", i, out["buildings"][i]])
	_queue.append(["bare", 0, null])
	_v.resize((plan["vehicles"] as Array).size())


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = FL.material()
	return _mat


func _put_one() -> void:
	var q: Array = _queue.pop_front()
	match str(q[0]):
		"field":
			var f: Dictionary = q[2]
			var far := MeshInstance3D.new()
			far.name = "Field%d" % int(q[1])
			far.mesh = FL.mesh_of(f["far"], false)
			far.material_override = material()
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			far.visibility_range_end = FIELD_VIS
			add_child(far)
			var nr: Array = f["near"]
			if nr.size() == Mesh.ARRAY_MAX and not (nr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				var near := MeshInstance3D.new()
				near.name = "Near%d" % int(q[1])
				near.mesh = FL.mesh_of(nr)
				near.material_override = material()
				near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				near.visibility_range_end = NEAR_VIS
				_shelve(near)
			_grove(f.get("trees", []), int(q[1]), FL.orchard(plan["fields"][int(q[1])]))
			# What grows on it near you (farmland_look._plants: rows of grain, vegetables, vines, wild flowers), a block
			# each - put in as you come by the field, taken out behind you (_beds); from further off the grain's canopy
			# and the vines' leafy rows stand in (shown beyond them).
			if not has_meta("beds"):
				set_meta("beds", [])
			var fd: Dictionary = plan["fields"][int(q[1])]
			var am := (float(fd["a0"]) + float(fd["a1"])) * 0.5
			var rm := (float(fd["r0"]) + float(fd["r1"])) * 0.5
			var rad := Vector2((float(fd["a1"]) - float(fd["a0"])) * float(fd["r1"]), float(fd["r1"]) - float(fd["r0"])).length() * 0.5
			for pl: Dictionary in f.get("plants", []):
				(get_meta("beds") as Array).append({"i": int(q[1]), "at": _ground.call(cos(am) * rm, sin(am) * rm), "r": rad, "pl": pl, "nodes": []})
			for part: Array in [["Canopy", f.get("canopy", []), 58.0, FIELD_VIS], ["Hedges", f.get("hedges", []), 108.0, NEAR_VIS]]:
				var arrs: Array = part[1]
				# (from WHOLE m past its edge the field's blocks are one mesh - Godot's visibility parent: the blocks show only
				# while it's hidden, by its range's beginning - four hundred blocks were a quarter of a farmland's draw calls)
				var whole: Array = (f.get("whole", {}) as Dictionary).get(str(part[0]), [])
				var one := ""
				if not whole.is_empty():
					var wm := MeshInstance3D.new()
					wm.name = "%sAll%d" % [str(part[0]), int(q[1])]
					wm.mesh = FL.mesh_of(whole)
					wm.material_override = material()
					wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					wm.visibility_range_begin = rad + WHOLE
					wm.visibility_range_end = float(part[3])
					add_child(wm)
					one = "../" + String(wm.name)
				for bi in arrs.size():
					var cm := MeshInstance3D.new()
					cm.name = "%s%d_%d" % [str(part[0]), int(q[1]), bi]
					cm.mesh = FL.mesh_of(arrs[bi])
					cm.material_override = material()
					cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					cm.visibility_range_begin = float(part[2])   # (near you: the plants themselves instead)
					cm.visibility_range_end = float(part[3])
					if one != "":
						cm.visibility_parent = NodePath(one)
						cm.visibility_range_end = rad * 2.0 + WHOLE + 20.0
					_shelve(cm)
		"building":
			var d: Dictionary = q[2]
			var b: Node3D = FB.new()
			b.name = "%s%d" % [{"market": "Market", "warehouse": "Warehouse", "depot": "CityWarehouse"}.get(str(d["kind"]), "Farmhouse"), int(q[1])]
			add_child(b)
			b.transform = d["xf"]
			b.setup(d, str(site.get("empire", "")), str(d["kind"]))
			if d.has("yard"):
				var yn := MeshInstance3D.new()
				yn.name = "Yard%d" % int(q[1])
				yn.mesh = FL.mesh_of(d["yard"])
				yn.material_override = material()
				yn.visibility_range_end = NEAR_VIS
				_shelve(yn)
				_grove(d["trees"], 1000 + int(q[1]), str(d["tree"]))
			if d.has("stack"):   # (the containers in its yard: the spaceport's own, their one paint)
				BOX.draw(b, "Stack", d["stack"], d["styles"])
			_b.append(b)
		"bare":
			_bare()


## The plants of the fields near `focus` in, those left behind out (a couple of beds a look: no hitch).
func _beds(focus: Vector3) -> void:
	var at := to_local(focus)
	var done := 0
	for b: Dictionary in get_meta("beds", []):
		var d := maxf((b["at"] as Vector3).distance_to(at) - float(b["r"]), 0.0)
		var vis := float(b["pl"]["vis"])
		var nodes: Array = b["nodes"]
		if nodes.is_empty() and d < vis + 25.0 and done < 5:
			b["nodes"] = _bed(int(b["i"]), b["pl"])
			done += 1
		elif not nodes.is_empty() and d > vis + 60.0:
			for n in nodes:
				if is_instance_valid(n):
					n.queue_free()
			b["nodes"] = []


func _bed(fi: int, pl: Dictionary) -> Array:
	if not has_meta("pmesh"):
		set_meta("pmesh", {})
	var pm: Dictionary = get_meta("pmesh")
	var key := str(pl["mesh"])
	if not pm.has(key):
		pm[key] = FL.mesh_of(FP.plant(key))
	var out: Array = []
	var blocks: Array = pl["blocks"]
	for bi in blocks.size():
		var bb: PackedFloat32Array = blocks[bi]
		if bb.is_empty():
			continue
		var gm := MultiMesh.new()
		gm.transform_format = MultiMesh.TRANSFORM_3D
		gm.mesh = pm[key]
		gm.instance_count = bb.size() / 12
		gm.buffer = bb
		var gi := MultiMeshInstance3D.new()
		gi.name = "Plants%d_%s_%d" % [fi, key.replace(".", "_"), bi]
		gi.multimesh = gm
		gi.material_override = sway_material(int(pl.get("sway", 0)))
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key in ["vine", "bean", "stook", "stook~", "cabbage", "pumpkin"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_begin = float(pl["from"])
		gi.visibility_range_end = float(pl["vis"])
		_shelve(gi)
		out.append(gi)
	return out


## The fields' material moved by the wind: 2 the grain's, 3 the vines' (farm.gdshader farm_sway - a material each: an
## instance uniform on every block overran the renderer's buffer).
static var _smats := {}
static func sway_material(kind: int) -> ShaderMaterial:
	if kind == 0:
		return material()
	if not _smats.has(kind):
		var m := FL.material()
		m.set_shader_parameter("farm_sway", kind)
		_smats[kind] = m
	return _smats[kind]


## The groves' wind: the planet's plants' (CosmosWeatherFx), by the olive's saved wind clip (farm_rig.gd).
func _grove_wind() -> void:
	var lm = planet.get("_leaf_mat") if is_instance_valid(planet) else null
	if _tmat == null or not (lm is ShaderMaterial):
		return
	var w = lm.get_shader_parameter("wind")
	var mo: Array = (load("res://scripts/world/life/farm_rig.gd") as GDScript).call("motion", "olive")
	_tmat.set_shader_parameter("wind", (float(w) if w != null else 0.35) * (float(mo[0]) if not mo.is_empty() else 1.0))


const MMC := preload("res://scripts/world/models/mm_compat.gd")
const GROVE := 28.0            # m: a grove's trees drawn in squares this wide, each level of detail seen only where it can be
static var _tmat: ShaderMaterial
static var _tmeshes := {}      # "tree|level" -> its mesh


## A grove's olive trees (`xfs`), the wild ones' meshes (farm_plants.gd olives): by squares, each square's trees in every
## level of detail (the shader picks each tree's - flora.gdshaderinc), a level hidden where none of them is in it.
func _grove(xfs: Array, fi: int, what := "olive") -> void:
	if xfs.is_empty():
		return
	if _tmat == null:
		_tmat = FL.tree_material()
	var kinds := FP.groves(what)
	var sq := {}
	for i in xfs.size():
		var t: Transform3D = xfs[i]
		var k := i * 7 % 13 % kinds.size()
		var key := Vector3i(floori(t.origin.x / GROVE), k, floori(t.origin.z / GROVE))
		if not sq.has(key):
			sq[key] = []
		(sq[key] as Array).append(t)
	var n := 0
	for key: Vector3i in sq:
		var kd: Dictionary = kinds[key.y]
		var list: Array = sq[key]
		var h: float = kd["h"]
		var mid := Vector3.ZERO
		for t: Transform3D in list:
			mid += t.origin / list.size()
		var r := 0.0
		var s0 := INF
		var s1 := 0.0
		for t: Transform3D in list:
			var s := t.basis.x.length()
			r = maxf(r, mid.distance_to(t.origin))
			s0 = minf(s0, s * h)
			s1 = maxf(s1, s * h)
		var buf := PackedFloat32Array()
		for t: Transform3D in list:
			var b := t.basis
			var o := t.origin - mid
			buf.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, b.x.length() * h, TREE_VIS, 0.0, 0.0])
		for e: Array in kd["lods"]:
			var mk := "%s%d|%d" % [what, key.y, int(e[1])]
			if not _tmeshes.has(mk):
				var m := ArrayMesh.new()
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0], [], {}, FloraLods.FMT if e[0][Mesh.ARRAY_CUSTOM0] != null else 0)
				_tmeshes[mk] = m
			var bx := FloraLods.band_x(int(e[1]), int(e[2]))
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			MMC.prep(mm)
			mm.mesh = _tmeshes[mk]
			mm.instance_count = list.size()
			mm.buffer = MMC.buffer(buf)
			var mi := MultiMeshInstance3D.new()
			mi.name = "Trees%d_%d_%d" % [fi, n, int(e[1])]
			mi.multimesh = mm
			mi.material_override = _tmat
			mi.position = mid
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if int(e[1]) < FloraLods.FAR else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_begin = maxf(bx.x * s0 - r - 2.0, 0.0)
			mi.visibility_range_end = minf(bx.y * s1 + r + 2.0, TREE_VIS)
			_shelve(mi)
		n += 1


## The groves' squares, each level of detail in the scene only while it can be seen from `focus`: a world turns with its
## day, and everything on it is placed again at each step - 1,900 squares of trees nobody saw cost 5 ms a step.
## Looked over again only once you've moved a few metres (the margins below are wider) or pieces were added, a slice a
## frame: all of them four times a second was a 3 ms jolt each.
const TREES_STEP := 5.0
const TREES_SLICE := 120
func _trees(focus: Vector3) -> void:
	var list: Array = get_meta("trees", [])
	if list.is_empty():
		return
	var i := int(get_meta("trees_i", -1))
	if i < 0 or i >= list.size():   # (the last look done: another one due?)
		var now := to_local(focus)
		if int(get_meta("trees_n", -1)) == list.size() and now.distance_squared_to(get_meta("trees_at", Vector3.INF)) < TREES_STEP * TREES_STEP:
			return
		set_meta("trees_at", now)
		set_meta("trees_n", list.size())
		i = 0
	var at: Vector3 = get_meta("trees_at")
	var end := mini(i + TREES_SLICE, list.size())
	var left := 12   # (put in or taken out a frame)
	var gone := false
	while i < end and left > 0:
		var e: Array = list[i]
		i += 1
		if not is_instance_valid(e[0]) or (e[0] as Node).is_queued_for_deletion():   # (a bed left behind: _beds)
			gone = true
			continue
		var mi: Node3D = e[0]
		var d := (e[1] as Vector3).distance_to(at)
		var inside := mi.get_parent() != null
		var gap := 45.0 if inside else 20.0
		if (d > float(e[2]) - gap and d < float(e[3]) + gap) == inside:
			continue
		if inside:
			remove_child(mi)
		else:
			add_child(mi)
		left -= 1
	set_meta("trees_i", i)
	if gone:
		set_meta("trees", list.filter(func(e): return is_instance_valid(e[0]) and not (e[0] as Node).is_queued_for_deletion()))
		set_meta("trees_i", -1)


## A piece seen only between two distances (its visibility range): put in the scene, and taken out, by _trees.
func _shelve(mi: GeometryInstance3D) -> void:
	if not has_meta("trees"):
		set_meta("trees", [])
	var box: AABB = mi.multimesh.get_aabb() if mi is MultiMeshInstance3D else mi.get_aabb()
	var end := mi.visibility_range_end if mi.visibility_range_end > 0.0 else INF
	(get_meta("trees") as Array).append([mi, mi.position + box.get_center(), mi.visibility_range_begin, end])


## No plants or boulders on its fields and round its buildings (PlanetShape.set_bare - its owner this farmland): the
## ground near you redone without them.
func _bare() -> void:
	var dirs := PackedVector3Array()
	var coss := PackedFloat32Array()
	var R: float = planet.radius
	for fd: Dictionary in plan["fields"]:
		var a0 := float(fd["a0"])
		var a1 := float(fd["a1"])
		var r0 := float(fd["r0"])
		var r1 := float(fd["r1"])
		var r := r0 + 9.0
		while r < r1:
			var n := maxi(1, ceili((a1 - a0) * r / 20.0))
			for k in n:
				var a := lerpf(a0, a1, (k + 0.5) / n)
				dirs.append((transform * Vector3(cos(a) * r, 0.0, sin(a) * r)).normalized())
				coss.append(cos(16.0 / R))
			r += 20.0
	for st: Dictionary in plan["steads"]:
		dirs.append((transform * Vector3(float(st["x"]), 0.0, float(st["z"]))).normalized())
		coss.append(cos({"warehouse": 30.0, "depot": 36.0, "house": 32.0, "market": 32.0}.get(str(st["kind"]), 24.0) / R))
	for rt: Dictionary in plan.get("routes", []):   # (the loaders' ways: no bushes or boulders on them)
		var line: Array = rt["line"]
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var n := maxi(1, ceili(a.distance_to(b) / 12.0))
			for k in n:
				var p := a.lerp(b, float(k) / n)
				dirs.append((transform * Vector3(p.x, 0.0, p.y)).normalized())
				coss.append(cos(8.0 / R))
	planet.shape.set_bare("farm:%d" % index, dirs, coss)
	var f: Node3D = cosmos.focus() if cosmos and cosmos.has_method("focus") else null
	if f and global_position.distance_to(f.global_position) < 2500.0 and planet.has_method("_rebuild_near"):
		planet._rebuild_near(planet.to_local(global_position), float(site["r"]) + TF.RING0 + TF.RINGS * (TF.RING_D + TF.RING_GAP))


# --- Its life: the vehicles at their rounds, its folk ----------------------------------------------------------------

func _life(d: float) -> void:
	if d > LIFE_FAR:
		var fr := get_node_or_null("Freight")
		if fr:
			fr.queue_free()
			fr.name = "Freight_old"
		for v in vehicles():
			v.queue_free()
		_v.fill(null)
		for x in folk():
			x.queue_free()
		_f.clear()
		return
	if d > LIFE_NEAR:
		return
	var emp := str(site.get("empire", ""))
	var vs: Array = plan["vehicles"]
	for i in vs.size():   # (one made a tick)
		if _v[i] == null or not is_instance_valid(_v[i]):
			var m := vmesh(str(vs[i]["kind"]), emp)
			if m.is_empty():
				return
			var v: Node3D = FV.new()
			v.name = "Vehicle%d" % i
			add_child(v)
			v.setup(m, emp, int(vs[i]["seed"]))
			_v[i] = v
			_pose_vehicle(i, true)
			return
	if _make_loader(emp):   # (one a tick)
		return
	if _f.size() < (plan["folk"] as Array).size():
		var fp: Dictionary = plan["folk"][_f.size()]
		var x: Node3D = FOLK.new()
		var who := str(fp["who"])
		var seed := int(fp["seed"])
		var town := str(site.get("name", ""))
		var nm := "%s %s" % [People.GIVEN[absi(hash([town, seed, "g"])) % People.GIVEN.size()], People.FAMILY[absi(hash([town, seed, "f"])) % People.FAMILY.size()]]
		var title: String = {"farmer": "a farmer of %s" % town, "hand": "a field hand", "keeper": "keeper of the farm market"}.get(who, "a farmer")
		x.setup(who, nm, title, emp, seed)
		if who == "farmer":
			x.set_meta("vehicle", FHL.KINDS[str(vs[int(fp["vehicle"])]["kind"])]["title"])
		if fp.has("field") and int(fp["field"]) >= 0:
			x.set_meta("crop", str(plan["fields"][int(fp["field"])]["crop"]))
		x.set_meta("plan_i", _f.size())
		add_child(x)
		x.visible = false
		_f.append(x)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var made := false
	for x in folk():
		var cd: float = x.global_position.distance_to(cam.global_position)
		var m: Node = x.get_node_or_null("Model")
		if m and cd > PEOPLE_FAR:
			m.queue_free()
			x.remove_child(m)
			x.remove_meta("anim")
		elif m == null and cd < PEOPLE_NEAR and not made and x.visible:
			made = x.ensure_model()   # (one a tick)


const Pace := preload("res://scripts/core/pace.gd")


func _animate(dt: float, focus: Vector3) -> void:
	# (none of them within 15 m of you - nor you on one: 60 times a second for the near ones, 30 with all past 60 m)
	var nearest := float(get_meta("anim_near", 0.0))
	if nearest > 15.0:
		dt = Pace.due(self, dt, 60.0 if nearest < 60.0 else 30.0)
		if dt <= 0.0:
			return
	nearest = INF
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var cp := cam.global_position if cam else focus
	for i in _v.size():
		var v = _v[i]
		if v == null or not is_instance_valid(v):
			continue
		var cd: float = (v as Node3D).global_position.distance_to(cp)
		nearest = minf(nearest, cd)
		var k := int(v.get_meta("skip", 0)) + 1
		var every := 1 if cd < 60.0 else (2 if cd < 200.0 else (4 if cd < 500.0 else 12))   # (far: posed now and then - past 60 m every other time)
		v.set_meta("skip", k % every)
		if k % every == 0 or every == 1:
			_pose_vehicle(i, false)
			(load(RIDE) as GDScript).dust(v, str(v.get_meta("phase", "park")) != "park", cd)
	for v: Node3D in loaders():
		var cd: float = v.global_position.distance_to(cp)
		nearest = minf(nearest, cd)
		var k := int(v.get_meta("skip", 0)) + 1
		var every := 1 if cd < 60.0 else (2 if cd < 200.0 else (4 if cd < 500.0 else 12))
		v.set_meta("skip", k % every)
		if k % every == 0 or every == 1:
			_pose_loader(v, false)
	var openers: Array = [focus]
	for fi in _f.size():
		var x: Node3D = _f[fi]
		if not is_instance_valid(x):
			continue
		var fd: float = x.global_position.distance_to(cp)
		nearest = minf(nearest, fd)
		var fk := int(x.get_meta("skip", fi)) + 1
		var fe := 1 if fd < 50.0 else (2 if fd < 120.0 else (4 if fd < 350.0 else 10))   # (far: placed now and then, as the vehicles)
		x.set_meta("skip", fk % fe)
		if fe == 1 or fk % fe == 0:
			_place_folk(x, int(x.get_meta("plan_i", fi)))
		if x.visible:
			openers.append(x.global_position)
	set_meta("anim_near", nearest)
	for b in _b:
		if is_instance_valid(b):
			b.doors_tick(b.global_position.distance_to(focus) < 70.0, openers, dt)


## The ground under town-local (x, z) - from a 1 m grid of `_ground`'s points kept as they're asked for (meta "gq"),
## blended between its four corners: posing the vehicles, loaders and folk asked the planet's height ~90 times a frame
## (~3 ms); their lanes are fixed, so the grid fills once and is read after (a few cm off the true ground at most).
func _gq(x: float, z: float, over_water := false) -> Vector3:
	var key := "gq_hover" if over_water else "gq"
	var g: Dictionary
	if has_meta(key):
		g = get_meta(key)
	else:
		g = {}
		set_meta(key, g)
	if g.size() > 200000:
		g.clear()
	if over_water and bool(g.get("wet", false)) != (planet.shape.water != null):   # (its lakes and rivers came after: again)
		g.clear()
		g["wet"] = planet.shape.water != null
	if over_water and not g.has("fn"):
		g["fn"] = hover_fn(planet.shape, transform)
	var ix := floori(x)
	var iz := floori(z)
	var fx := x - ix
	var fz := z - iz
	var fn: Callable = g["fn"] if over_water else _ground
	var p00: Vector3 = _gq_at(g, ix, iz, fn)
	var p10: Vector3 = _gq_at(g, ix + 1, iz, fn)
	var p01: Vector3 = _gq_at(g, ix, iz + 1, fn)
	var p11: Vector3 = _gq_at(g, ix + 1, iz + 1, fn)
	return p00.lerp(p10, fx).lerp(p01.lerp(p11, fx), fz)


func _gq_at(g: Dictionary, ix: int, iz: int, fn: Callable) -> Vector3:
	var k := Vector2i(ix, iz)
	var v: Variant = g.get(k)
	if v == null:
		v = fn.call(float(ix), float(iz))
		g[k] = v
	return v

## Vehicle `i`'s round now ({round, t (s into it), cycle}).
func _round_now(i: int) -> Dictionary:
	var vd: Dictionary = plan["vehicles"][i]
	var fd: Dictionary = plan["fields"][int(vd["field"])]
	var seed := int(vd["seed"])
	if not _rounds.has(-1 - i):
		_rounds[-1 - i] = float((FV.round_of(vd, fd, 0) as Dictionary)["period"]) + 30.0   # (its cycle's length: its first round's and a margin - the rounds alike)
	var cy := float(_rounds[-1 - i])
	var t := Galaxy.time + float(absi(seed) % 997)
	var c := floori(t / cy)
	if not _rounds.has(i) or int(_rounds[i][0]) != c:
		_rounds[i] = [c, FV.round_of(vd, fd, c)]
	return {"round": _rounds[i][1], "t": t - c * cy, "cycle_len": cy}


func _pose_vehicle(i: int, snap: bool) -> void:
	var v: Node3D = _v[i]
	var rn := _round_now(i)
	var st: Dictionary = FV.at(rn["round"], float(rn["t"]))
	_set_pose(v, st["p"], st["fwd"], snap, i)
	v.set_meta("phase", st["phase"])
	v.driver(str(st["phase"]) != "park")


## Vehicle `v` on the ground at town-local `p`, heading `f2`: its height over the highest of the ground (or the water - a
## hover vehicle rides over a river) under it, tilted
## with it (eased there unless `snap`), a slow bob (`i` its phase).
func _set_pose(v: Node3D, p: Vector2, f2: Vector2, snap: bool, i: int) -> void:
	var deck: Dictionary = v.get_meta("deck", {})
	var L := float(deck.get("len", 6.0)) * 0.4
	var B := float(deck.get("beam", 2.4)) * 0.4
	var s2 := Vector2(-f2.y, f2.x)
	var P: Vector3 = _gq(p.x, p.y, true)
	var pf: Vector3 = _gq(p.x + f2.x * L, p.y + f2.y * L, true)
	var pb: Vector3 = _gq(p.x - f2.x * L, p.y - f2.y * L, true)
	var pr: Vector3 = _gq(p.x + s2.x * B, p.y + s2.y * B, true)
	var pl: Vector3 = _gq(p.x - s2.x * B, p.y - s2.y * B, true)
	var up := (P - _c).normalized()
	var fw := (pf - pb).normalized()
	var rt := (pr - pl).normalized()
	var tilt := rt.cross(fw).normalized()
	if tilt.dot(up) < 0.0:
		tilt = -tilt
	var u := up.lerp(tilt, 0.7).normalized()
	var top := maxf(maxf(pf.distance_to(_c), pb.distance_to(_c)), P.distance_to(_c))   # (over the highest of its ground: its pads never in it)
	var at := _c + up * top
	var z := -Vector3(f2.x, 0.0, f2.y)
	z = (z - u * z.dot(u)).normalized()
	var x := u.cross(z).normalized()
	var bob: float = (load("res://scripts/world/life/ambient_clips.gd") as GDScript).call("bob", Galaxy.time * 1.6 + i * 1.3)   # (0.03 m; the "Town and props motion" clip scales it)
	var want := Transform3D(Basis(x, u, x.cross(u)) * (load(RIDE) as GDScript).lean(v, p, f2, Galaxy.time, snap or not v.has_meta("posed")), at + u * bob)   # (leaning into its turns)
	if snap or not v.has_meta("posed"):
		v.transform = want
	else:
		v.transform = v.transform.interpolate_with(want, 0.5)
	v.set_meta("posed", true)


# --- The freight: its loaders on their runs ----------------------------------------------------------------------------

## The next of its plan's loaders not yet made, made (true) - false when all are (or their meshes aren't ready).
func _make_loader(emp: String) -> bool:
	var lds: Array = plan.get("loaders", [])
	if lds.is_empty():
		return false
	var fr := get_node_or_null("Freight")
	if fr == null:
		fr = Node3D.new()
		fr.name = "Freight"
		add_child(fr)
	for li in lds.size():
		if fr.get_node_or_null("Loader%d" % li) != null:
			continue
		var m := vmesh("loader", emp)
		if m.is_empty():
			return true
		var v: Node3D = FV.new()
		v.name = "Loader%d" % li
		v.set_meta("li", li)
		fr.add_child(v)
		v.setup(m, emp, int(lds[li]["seed"]))
		_pose_loader(v, true)
		return true
	return false


## Loader `v` where its run has it now: on the ground, its container on its bed while it's loaded, its driver at the
## helm; on the port run, the spaceport warehouse's doors called open as it comes and the container it brings set down
## in its rack.
func _pose_loader(v: Node3D, snap: bool) -> void:
	var li := int(v.get_meta("li", 0))
	var lds: Array = plan.get("loaders", [])
	if li >= lds.size():
		return
	var ld: Dictionary = lds[li]
	var rt: Dictionary = plan["routes"][int(ld["route"])]
	var lp: Dictionary = rt["loop"]
	var per := float(lp["period"])
	var t := Galaxy.time + per * float(ld["k"]) / float(maxi(int(ld["n"]), 1)) + float(int(ld["route"]) * 37)
	var st: Dictionary = FF.at(lp, t)
	_set_pose(v, st["p"], st["fwd"], snap, 50 + li)
	var cyc := floori(t / per)
	var style := posmod(int(ld["seed"]) + cyc, BOX.STYLES)
	v.cargo(bool(st["loaded"]), style)
	v.set_meta("phase", st["phase"])
	v.driver(true)
	if str(rt["kind"]) == "port":
		_port_handover(v, st, cyc, style)


## (The port run) Its doors called open as loader `v` comes near (or goes); the container it sets down (`st` its place
## now, `cyc` its round) put in the warehouse's rack - once a round.
func _port_handover(v: Node3D, st: Dictionary, cyc: int, style: int) -> void:
	var wh := _port_warehouse()
	if wh == null:
		return
	if (st["p"] as Vector2).distance_to(FF.port_door()) < DOOR_CALL and wh.has_method("want_open"):
		wh.call("want_open")
	if str(st["phase"]) == "unload" and not bool(st["loaded"]) and int(v.get_meta("handed", -1)) != cyc and wh.has_method("take_slot"):
		v.set_meta("handed", cyc)
		var k: int = wh.call("take_slot", false)
		wh.call("set_slot", k, true)
		wh.call("set_style", k, style)


## Its city's spaceport's container warehouse (warehouse.gd), if its town is in - or null.
func _port_warehouse() -> Node3D:
	var have: Variant = get_meta("port_wh") if has_meta("port_wh") else null
	if have != null and is_instance_valid(have) and have is Node3D and not (have as Node).is_queued_for_deletion():   # (validity first: `is` on a freed one is an error - a town made again)
		return have
	var c := cosmos
	var towns: Variant = c.get("_towns") if c != null and is_instance_valid(c) else null
	if not (towns is Dictionary):
		return null
	for t in (towns as Dictionary).get(planet, []):
		if t == null or not is_instance_valid(t):
			continue
		var s: Dictionary = t.get("site")
		if int(s.get("seed", 0)) == int(site.get("seed", 0)) and str(s.get("name", "")) == str(site.get("name", "")):
			var wh := t.get_node_or_null("Spaceport/Warehouse") as Node3D
			if wh != null:
				set_meta("port_wh", wh)
			return wh
	return null


## Folk `fi` (its plan's) where it is now: a farmer off his parked vehicle (to his door, at it, back) - or aboard (out
## of sight: at the helm); a hand along its row; the keeper at his counter.
func _place_folk(x: Node3D, fi: int) -> void:
	var fp: Dictionary = plan["folk"][fi]
	var who := str(fp["who"])
	var st: Dictionary = plan["steads"][int(fp["stead"])]
	var b: Node3D = _b[int(fp["stead"])] if int(fp["stead"]) < _b.size() else null
	if b == null or not is_instance_valid(b):
		x.visible = false
		return
	match who:
		"keeper":
			if not x.has_meta("placed"):
				x.place(b.post("keeper"), b.transform.basis.x, "idle", b.transform.basis.y)
				x.set_meta("placed", true)
			x.visible = true
		"farmer":
			var vi := int(fp.get("vehicle", -1))
			if vi < 0 or vi >= _v.size():
				x.visible = false
				return
			var rn := _round_now(vi)
			var r: Dictionary = rn["round"]
			var tp := float(rn["t"]) - float(r["drive"])
			var plen := float(rn["cycle_len"]) - float(r["drive"])
			if tp < 0.0:
				x.visible = false   # (out at his work: at the helm)
				return
			x.visible = true
			var vd: Dictionary = plan["vehicles"][vi]
			var park: Vector2 = vd["park"]
			var out: Vector2 = vd["out"]
			var s2 := park + Vector2(-out.y, out.x) * 2.2
			var door: Vector3 = b.post("door")
			var d2 := Vector2(door.x, door.z)
			var wt := clampf(s2.distance_to(d2) / WALK, 2.0, 25.0)
			var S: Vector3 = _gq(s2.x, s2.y)
			var up := (S - _c).normalized()
			if tp < wt:
				x.place(S.lerp(door, tp / wt), door - S, "walk", up)
			elif tp > plen - wt:
				x.place(door.lerp(S, clampf((tp - (plen - wt)) / wt, 0.0, 1.0)), S - door, "walk", up)
			else:
				x.place(door, b.transform.basis.x, "idle", up)
		_:
			var fdi := int(fp.get("field", -1))
			if fdi < 0:
				x.visible = false
				return
			var fd: Dictionary = plan["fields"][fdi]
			var lanes: Array = FV.lanes_of(fd, 3.0)
			var lane: float = lanes[absi(int(fp["seed"])) % lanes.size()]
			var r0 := float(fd["r0"]) + 4.0
			var r1 := float(fd["r1"]) - 4.0
			var rm := (float(fd["r0"]) + float(fd["r1"])) * 0.5
			var a := float(fd["a0"]) + lane / rm
			var legs := maxi(1, ceili((r1 - r0) / HAND_STEP))
			var leg_t := HAND_STEP / 0.8 + HAND_STOP
			var one := legs * leg_t
			var t := fposmod(Galaxy.time + float(absi(int(fp["seed"])) % 500), one * 2.0)
			var back := t >= one
			var u := t - (one if back else 0.0)
			var k := floori(u / leg_t)
			var w := u - k * leg_t
			var walking := w < HAND_STEP / 0.8
			var s := minf(k * HAND_STEP + (w * 0.8 if walking else HAND_STEP), r1 - r0)
			var r := (r1 - s) if back else (r0 + s)
			var p := Vector2(cos(a), sin(a)) * r
			var P: Vector3 = _gq(p.x, p.y)
			var up := (P - _c).normalized()
			var dirv := Vector3(cos(a), 0.0, sin(a)) * (-1.0 if back else 1.0)
			x.place(P, dirv if walking else Vector3(-sin(a), 0.0, cos(a)), "walk" if walking else "pick_up", up)
			x.visible = true


# --- The vehicles' meshes: made on a worker once a kind and empire, shared ----------------------------------------

static func vmesh(kind: String, emp: String) -> Dictionary:
	var key: String = kind + "|" + emp + (load("res://scripts/world/models/props_ec.gd") as GDScript).call("tag")   # (props_ec's cages kept apart)
	var have = _vmeshes.get(key)
	if have is Dictionary:
		return have
	if have == null:
		var out := {}
		var sd := absi(hash(kind + "|" + emp))
		_vmeshes[key] = [Jobs.add(func(): out["d"] = FHL.build(sd, {"kind": kind, "empire": emp}), false, "farm vehicle"), out]
		return {}
	var j: Array = have
	if int(j[0]) >= 0:
		if not Jobs.done(int(j[0])):
			return {}
		Jobs.wait(int(j[0]))
		j[0] = -1
	var d: Dictionary = j[1].get("d", {})
	if j.size() < 3:
		j.append({})
	var made: Dictionary = j[2]
	var t0 := Time.get_ticks_usec()
	for k in d:   # (its meshes a few a frame: one whole at once was a stutter as its field came near)
		if made.has(k):
			continue
		if Time.get_ticks_usec() - t0 > 1000:
			return {}
		if d[k] is Array and (d[k] as Array).size() == Mesh.ARRAY_MAX:
			var am := ArrayMesh.new()
			if d[k][Mesh.ARRAY_VERTEX] != null and not (d[k][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d[k])
			made[k] = am
		else:
			made[k] = d[k]
	_vmeshes[key] = made
	return made


## (Tests, the warm-up) a kind's meshes made now.
static func vmesh_now(kind: String, emp: String) -> Dictionary:
	var m := vmesh(kind, emp)
	while m.is_empty():
		var j = _vmeshes.get(kind + "|" + emp)
		if j is Array and int(j[0]) >= 0:
			Jobs.wait(int(j[0]))
			j[0] = -1
		m = vmesh(kind, emp)
	return m


func _exit_tree() -> void:
	for e: Array in get_meta("trees", []):   # (the squares out of the scene: nobody else's to free)
		if is_instance_valid(e[0]) and (e[0] as Node).get_parent() == null:
			(e[0] as Node).free()
	if has_meta("trees"):
		remove_meta("trees")
	_holes_off()
	if _job >= 0:
		Jobs.drop(_job)   # (let go, not waited for - it touches nothing of this node: a jump from a city just come to stood still 6 s)
		_job = -1
