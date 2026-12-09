extends Node3D
## One city's farmland in the 3D game (town_farms.gd makes it near the city, a child of its planet in the city's frame -
## CosmosTown.frame: town-local; no class name - loaded by path). Its plan and every mesh made on a worker
## (town_farms.gd plan, farmland_look.gd's fields and buildings, each on the world's ground), put in a piece a frame:
## each field's ground and standing grain (seen from afar), its walls and vines (near), its olive trees (a MultiMesh -
## its buffer the worker's), the farmhouses and the market (farm_building.gd: solid, their doors swinging). No plants or
## boulders on its fields (PlanetShape.set_bare - the ground round you redone without them). Within LIFE_NEAR of you
## its life: the hover vehicles at their rounds (farm_vehicle.gd - their farmers at the helm), its folk on foot
## (farm_folk.gd - the farmers between their parked vehicles and their doors, the hands along the rows, the keeper
## behind the market's counter), all of it a function of the galaxy's clock: let go and made again, it's where it was.

const TF := preload("res://scripts/world/life/town_farms.gd")
const FL := preload("res://scripts/world/looks/farmland_look.gd")
const FHL := preload("res://scripts/world/looks/farm_hover_look.gd")
const FV := preload("res://scripts/world/life/farm_vehicle.gd")
const FOLK := preload("res://scripts/world/life/farm_folk.gd")
const FB := preload("res://scripts/world/life/farm_building.gd")
const LIFE_NEAR := 900.0        # m from the city's middle: its vehicles and folk out
const LIFE_FAR := 1150.0
const PEOPLE_NEAR := 320.0      # m from the camera: a person's model made
const PEOPLE_FAR := 420.0
const FIELD_VIS := 3200.0       # m: a field's ground seen this far
const NEAR_VIS := 650.0         # ...its walls and vines
const TREE_VIS := 1100.0        # ...its olive trees
const WAIT_ROADS := 25.0        # s: the most it waits for its world's roads (and waters) to be made
const WALK := 1.3               # m/s: a farmer on foot
const HAND_STEP := 10.0         # m: a hand's walk between stops along a row
const HAND_STOP := 9.0          # s stooped to the plants at each

static var _vmeshes := {}       # "kind|emp" -> {hull, glow, deck} - or [job, out] while it's made
static var _mat: ShaderMaterial
static var _olive: ArrayMesh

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


func buildings() -> Array:
	return _b


func vehicles() -> Array:
	return _v.filter(func(v): return v != null and is_instance_valid(v))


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
	_animate(dt, focus)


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
	_job = Jobs.add(func(): out.merge(make(sh, s, towns, pts, cold, soil, emp)), false, "farmland")


## (A worker's) the city's farmland made: {plan, fields [{far, near, trees}], buildings [{arrays, solids, doors,
## posts, xf}], olive}.
static func make(sh: PlanetShape, s: Dictionary, towns: Array, roads: Array, cold: bool, soil: Color, emp: String) -> Dictionary:
	var P: Dictionary = TF.plan(sh, s, towns, roads, cold)
	var xf := CosmosTown.frame(s, sh.radius)
	var ctx := {"ground": ground_fn(sh, xf), "c": xf.affine_inverse() * Vector3.ZERO, "soil": soil, "cold": cold}
	var fields: Array = []
	for fd: Dictionary in P["fields"]:
		var f: Dictionary = FL.field(fd, ctx)
		f["buffer"] = _tree_buffer(f["trees"])
		fields.append(f)
	var bl: Array = []
	for st: Dictionary in P["steads"]:
		var fr := stead_frame(sh, xf, st)
		var b: Dictionary = FL.market(emp, int(st["seed"]), float(fr["drop"])) if st["kind"] == "market" else FL.farmhouse(emp, int(st["seed"]), float(fr["drop"]))
		b["xf"] = fr["xf"]
		b["kind"] = st["kind"]
		bl.append(b)
	return {"plan": P, "fields": fields, "buildings": bl, "olive": FL.olive_tree()}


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
	for u: float in [-7.5, -3.0, 2.0, 6.0, 10.0]:
		for v: float in [-5.5, 0.0, 5.5]:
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


## A MultiMesh's buffer (3D transforms: 12 floats each) for `xfs`.
static func _tree_buffer(xfs: Array) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(xfs.size() * 12)
	for i in xfs.size():
		var t: Transform3D = xfs[i]
		var b := t.basis
		var o := i * 12
		buf[o] = b.x.x; buf[o + 1] = b.y.x; buf[o + 2] = b.z.x; buf[o + 3] = t.origin.x
		buf[o + 4] = b.x.y; buf[o + 5] = b.y.y; buf[o + 6] = b.z.y; buf[o + 7] = t.origin.y
		buf[o + 8] = b.x.z; buf[o + 9] = b.y.z; buf[o + 10] = b.z.z; buf[o + 11] = t.origin.z
	return buf


func _take(out: Dictionary) -> void:
	if not out.has("plan"):
		plan = {"fields": [], "steads": [], "vehicles": [], "folk": [], "goods": []}
		return
	plan = out["plan"]
	if _olive == null:
		_olive = FL.mesh_of(out["olive"])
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
			far.mesh = FL.mesh_of(f["far"])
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
				add_child(near)
			var buf: PackedFloat32Array = f.get("buffer", PackedFloat32Array())
			if not buf.is_empty():
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = _olive
				mm.instance_count = buf.size() / 12
				mm.buffer = buf
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "Trees%d" % int(q[1])
				mmi.multimesh = mm
				mmi.material_override = material()
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.visibility_range_end = TREE_VIS
				add_child(mmi)
		"building":
			var d: Dictionary = q[2]
			var b: Node3D = FB.new()
			b.name = "%s%d" % ["Market" if d["kind"] == "market" else "Farmhouse", int(q[1])]
			add_child(b)
			b.transform = d["xf"]
			b.setup(d, str(site.get("empire", "")), str(d["kind"]))
			_b.append(b)
		"bare":
			_bare()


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
		coss.append(cos(24.0 / R))
	planet.shape.set_bare("farm:%d" % index, dirs, coss)
	var f: Node3D = cosmos.focus() if cosmos and cosmos.has_method("focus") else null
	if f and global_position.distance_to(f.global_position) < 2500.0 and planet.has_method("_rebuild_near"):
		planet._rebuild_near(planet.to_local(global_position), float(site["r"]) + TF.RING0 + TF.RINGS * (TF.RING_D + TF.RING_GAP))


# --- Its life: the vehicles at their rounds, its folk ----------------------------------------------------------------

func _life(d: float) -> void:
	if d > LIFE_FAR:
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


func _animate(dt: float, focus: Vector3) -> void:
	var vs: Array = plan["vehicles"]
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var cp := cam.global_position if cam else focus
	for i in _v.size():
		var v = _v[i]
		if v == null or not is_instance_valid(v):
			continue
		var cd: float = (v as Node3D).global_position.distance_to(cp)
		var k := int(v.get_meta("skip", 0)) + 1
		var every := 1 if cd < 350.0 else (4 if cd < 900.0 else 12)   # (far: posed now and then)
		v.set_meta("skip", k % every)
		if k % every == 0 or every == 1:
			_pose_vehicle(i, false)
	var openers: Array = [focus]
	for fi in _f.size():
		var x: Node3D = _f[fi]
		if not is_instance_valid(x):
			continue
		_place_folk(x, int(x.get_meta("plan_i", fi)))
		if x.visible:
			openers.append(x.global_position)
	for b in _b:
		if is_instance_valid(b):
			b.doors_tick(b.global_position.distance_to(focus) < 70.0, openers, dt)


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
	var p: Vector2 = st["p"]
	var f2: Vector2 = st["fwd"]
	var deck: Dictionary = v.get_meta("deck", {})
	var L := float(deck.get("len", 6.0)) * 0.4
	var B := float(deck.get("beam", 2.4)) * 0.4
	var s2 := Vector2(-f2.y, f2.x)
	var P: Vector3 = _ground.call(p.x, p.y)
	var pf: Vector3 = _ground.call(p.x + f2.x * L, p.y + f2.y * L)
	var pb: Vector3 = _ground.call(p.x - f2.x * L, p.y - f2.y * L)
	var pr: Vector3 = _ground.call(p.x + s2.x * B, p.y + s2.y * B)
	var pl: Vector3 = _ground.call(p.x - s2.x * B, p.y - s2.y * B)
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
	var bob := sin(Galaxy.time * 1.6 + i * 1.3) * 0.03
	var want := Transform3D(Basis(x, u, x.cross(u)), at + u * bob)
	if snap or not v.has_meta("posed"):
		v.transform = want
	else:
		v.transform = v.transform.interpolate_with(want, 0.5)
	v.set_meta("posed", true)
	v.set_meta("phase", st["phase"])
	v.driver(str(st["phase"]) != "park")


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
			var S: Vector3 = _ground.call(s2.x, s2.y)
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
			var P: Vector3 = _ground.call(p.x, p.y)
			var up := (P - _c).normalized()
			var dirv := Vector3(cos(a), 0.0, sin(a)) * (-1.0 if back else 1.0)
			x.place(P, dirv if walking else Vector3(-sin(a), 0.0, cos(a)), "walk" if walking else "pick_up", up)
			x.visible = true


# --- The vehicles' meshes: made on a worker once a kind and empire, shared ----------------------------------------

static func vmesh(kind: String, emp: String) -> Dictionary:
	var key := kind + "|" + emp
	var have = _vmeshes.get(key)
	if have is Dictionary:
		return have
	if have == null:
		var out := {}
		_vmeshes[key] = [Jobs.add(func(): out["d"] = FHL.build(absi(hash(key)), {"kind": kind, "empire": emp}), false, "farm vehicle"), out]
		return {}
	var j: Array = have
	if not Jobs.done(int(j[0])):
		return {}
	Jobs.wait(int(j[0]))
	var d: Dictionary = j[1].get("d", {})
	var made := {}
	for k in d:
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
		if j is Array:
			Jobs.wait(int(j[0]))
		m = vmesh(kind, emp)
	return m


func _exit_tree() -> void:
	if _job >= 0:
		Jobs.wait(_job)   # (its worker waited for: never left running on a freed node's data)
		_job = -1
