extends Node
## The rivers' and lakes' life round you on foot (the user's, 2026-12-16: "plants and rocks inside the rivers and lakes,
## as well as fish and other river creatures"): reeds at the shallow shores, water lilies on still lake water (some in
## flower, a frog sitting on a few), pondweed on the beds, stones and boulders in the water, crayfish on the beds, and
## small schools of fish - trout in the rivers, perch and carp in the lakes - and an eel, swimming between the beds and the
## surface, darting off when you come close. Seen through the water from the bank, met wading and swimming.
## The ground round you (SPAN m square, a sample every STEP m) is looked over on a worker thread when you've moved MOVE m:
## where a lake's or a river's water stands over the ground (PlanetWater - never the sea's: CosmosUnderwater's), how deep;
## each kind placed by its depth (a hash of the spot: the same every visit), all of a kind one MultiMesh, their buffers
## made there too. Its nodes are a child of the planet ("FreshLife": they turn with it). The look: freshwater_look.gd.
## A child of the Cosmos named "FreshLife" (made if missing - Cosmos._life); no class_name: loaded by path, hot-reloads.

const LOOK := "res://scripts/world/looks/freshwater_look.gd"
const UW := "res://scripts/world/looks/underwater_look.gd"
const PLANTS := preload("res://shaders/world/underwater_flora.gdshader")
const ROCK := preload("res://shaders/world/rock.gdshader")
const MMC := preload("res://scripts/world/models/mm_compat.gd")

const SPAN := 150.0         # m: the square looked over round you
const STEP := 2.0           # m: a sample every this
const MOVE := 30.0          # m: moved this far - looked over again
const ANCHOR := 600.0       # m: the grid's frame snapped to this
const SEEN := 85.0          # m: drawn within this
const SCHOOLS := 3
const FROG_SHY := 4.5       # m: a frog jumps in when you come this close
const FISH_SHY := 4.0       # m: fish dart off

var cosmos: Node
var _planet: Node3D
var _root: Node3D
var _meshes: Dictionary = {}
var _mats: Dictionary = {}
var _mmis: Dictionary = {}
var _task := -1
var _result: Dictionary = {}
var _mutex := Mutex.new()
var _at := Vector3.INF          # planet-local: where it last looked
var _spots: Array = []          # [[planet-local point, depth, river?]...] deep enough to swim in
var _swimmers: Array = []       # {node, mat, pos, vel, goal, goal_t, sample_t, bed, top, cruise, eel}
var _frogs: Array = []          # {node, at (planet-local), water, t (jumping 0..1, < 0 sitting), gone_t}
var _tick := 0.0
var _rng := RandomNumberGenerator.new()


static func ensure(c: Node) -> Node:
	var n := c.get_node_or_null("FreshLife")
	if n == null:
		n = (load("res://scripts/world/life/fresh_life.gd") as GDScript).new()
		n.name = "FreshLife"
		n.cosmos = c
		c.add_child(n)
	return n


func _ready() -> void:
	_rng.seed = 6061


func _exit_tree() -> void:
	if _task >= 0:   # (let go, not waited for - a wait on a queued job blocks till the pool reaches it: Jobs.drop)
		Jobs.drop(_task)
		_task = -1
	_drop()


func _drop() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_planet = null
	_mmis.clear()
	_swimmers.clear()
	_frogs.clear()
	_spots.clear()
	_at = Vector3.INF


## You on foot on a world with lakes or rivers: the planet, else null.
func _where() -> Node3D:
	if cosmos == null:
		return null
	var w = cosmos.get("walker")
	if w == null or not is_instance_valid(w) or w.get("deck") != null:
		return null
	var pl = w.get("planet")
	if pl == null or not is_instance_valid(pl) or pl.shape == null or pl.shape.water == null:
		return null
	return pl


func _process(delta: float) -> void:
	var pl := _where()
	if pl != _planet:
		if _task >= 0:
			return   # (its look over the old ground first)
		_drop()
		_planet = pl
	if pl == null:
		return
	_tick += delta
	if fmod(_tick, 2.0) < delta and _task < 0:   # (its look's file saved: the meshes made again, everything put back - live)
		var mt := FileAccess.get_modified_time(LOOK)
		if int(get_meta("look_mt", mt)) != mt:
			_drop()
			_meshes.clear()
			_planet = pl
		set_meta("look_mt", mt)
	if _meshes.is_empty():
		_make_kit()
	if _root == null or not is_instance_valid(_root) or _root.get_parent() != pl:
		_root = Node3D.new()
		_root.name = "FreshLife"
		pl.add_child(_root)
		_mmis.clear()
		_swimmers.clear()
		_frogs.clear()
	var me: Vector3 = pl.to_local(cosmos.walker.global_position)
	if _task >= 0 and Jobs.done(_task):
		Jobs.wait(_task)
		_task = -1
		var r: Dictionary = _result.get("r", {})
		_result = {}
		if not r.is_empty():
			_apply(r)
	elif _task < 0 and (_at == Vector3.INF or _at.distance_to(me) > MOVE):
		_at = me
		var shape = pl.shape
		var R: float = pl.radius
		_result = {}   # (the job's holder: it writes only into this - never into the node, which may be gone by then)
		_task = Jobs.add(_scan.bind(_result, shape, R, me), true, "Rivers' and lakes' life")
	_move_swimmers(delta, me)
	_frog_watch(delta, me)


## The meshes and materials, once.
func _make_kit() -> void:
	_meshes = (load(LOOK) as GDScript).build(7)
	var plant := ShaderMaterial.new()
	plant.shader = PLANTS
	plant.set_shader_parameter("current", Vector3(0.2, 0.0, 0.1))
	plant.set_shader_parameter("swell", 0.5)
	_mats["plant"] = plant
	var rock := ShaderMaterial.new()
	load("res://scripts/world/looks/surface_tex.gd").ensure()
	rock.shader = ROCK
	rock.set_shader_parameter("noise_tex", cosmos.noise_ready())
	rock.set_shader_parameter("tone", Color(0.36, 0.34, 0.3))
	rock.set_shader_parameter("moss", 0.5)
	_mats["rock"] = rock


## (worker) The ground round `me` looked over: each kind's transforms as a buffer, the spots deep enough to swim in -
## into `holder` ("r").
static func _scan(holder: Dictionary, shape: Object, R: float, me: Vector3) -> void:
	# (a grid fixed to the ground - its frame from a point snapped to ANCHOR m, its samples at whole STEPs in it: the
	# same spots, the same plants, whatever the look over them starts from)
	var anchor := (me / ANCHOR).round() * ANCHOR
	var a := anchor.normalized() if anchor.length() > 1.0 else me.normalized()
	var u := a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := a.cross(u)
	var water = shape.get("water")
	if water == null:
		return
	var kinds := {"reeds": [], "lily": [], "lily_flower": [], "weed": [], "rock": [], "crayfish": [], "frog": []}
	var spots: Array = []
	var n := int(SPAN / STEP)
	var o := a * R
	var mp := me.normalized() * R
	var ix0 := int(floorf((mp - o).dot(u) / STEP)) - n / 2
	var iy0 := int(floorf((mp - o).dot(v) / STEP)) - n / 2
	var ak := _hash(anchor / ANCHOR)
	for gy in n:
		for gx in n:
			var ix := ix0 + gx
			var iy := iy0 + gy
			var key := hash(Vector3i(ak & 0xFFFF, ix, iy))
			var j := Vector3(_h(key, 1) - 0.5, 0.0, _h(key, 2) - 0.5) * STEP
			var d: Vector3 = (o + u * (ix * STEP + j.x) + v * (iy * STEP + j.z)).normalized()
			var lv: float = water.level(d)
			if lv == -INF:
				continue
			var h: float = shape.height(d)
			var depth := lv - h
			if depth < -0.3:
				continue
			var lake: bool = water.lake_at(d) >= 0
			var bed: Vector3 = d * (R + h)
			var top: Vector3 = d * (R + lv)
			var r0 := _h(key, 3)
			var turn := _h(key, 4) * TAU
			var size := 0.7 + _h(key, 5) * 0.6
			if depth > 0.7 and (ix + iy) % 2 == 0:
				spots.append([bed.lerp(top, 0.5), depth, not lake])
			if depth < 0.45:
				if r0 < 0.22:
					kinds["reeds"].append(_at_place(bed - d * 0.05, d, turn, size))
				elif depth > 0.05 and r0 < 0.3:
					kinds["rock"].append(_at_place(bed, d, turn, 0.15 + _h(key, 6) * 0.3))
				continue
			if lake and depth < 2.6 and r0 < 0.07:
				var flower := _h(key, 7) < 0.25
				kinds["lily_flower" if flower else "lily"].append(_at_place(top + d * 0.01, d, turn, size))
				if _h(key, 8) < 0.12:
					kinds["frog"].append(_at_place(top + d * 0.025, d, turn, 1.0))
			elif r0 < 0.42 and depth < 4.5:
				kinds["weed"].append(_at_place(bed - d * 0.05, d, turn, size * minf(depth * 0.55, 1.6)))
			elif r0 < (0.6 if not lake else 0.5):
				var big := _h(key, 9) < 0.08
				kinds["rock"].append(_at_place(bed - d * (0.2 if big else 0.05), d, turn, (0.8 + _h(key, 6) * 1.0) if big else (0.2 + _h(key, 6) * 0.35)))
			elif r0 < 0.62:
				kinds["crayfish"].append(_at_place(bed, d, turn, 0.9 + _h(key, 6) * 0.5))
	var out := {"spots": spots, "bufs": {}}
	for k: String in kinds:
		var list: Array = kinds[k]
		var rocks := k == "rock"
		var w := 16 if rocks else 12
		var buf := PackedFloat32Array()
		buf.resize(list.size() * w)
		for i in list.size():
			var t: Transform3D = list[i]
			var b := t.basis
			var vals := [b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z]
			for e in 12:
				buf[i * w + e] = vals[e]
			if rocks:   # (the rock shader's custom: no tumbling - a planet's boulder)
				for e in 4:
					buf[i * w + 12 + e] = 0.5
		out["bufs"][k] = buf
	holder["r"] = out


static func _at_place(p: Vector3, up: Vector3, turn: float, s: float) -> Transform3D:
	var f := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized().rotated(up, turn)
	var b := Basis(f.cross(up).normalized(), up, f)
	return Transform3D(b.scaled(Vector3.ONE * s), p)


static func _hash(p: Vector3) -> int:
	return hash(Vector3i(int(p.x), int(p.y), int(p.z)))


static func _h(key: int, salt: int) -> float:
	return float(hash(key * 31 + salt) & 0xFFFFFF) / 16777215.0


## (main) A look over the ground's result in place: the MultiMeshes' buffers, the swimmers put where they can swim.
func _apply(r: Dictionary) -> void:
	_spots = r["spots"]
	var bufs: Dictionary = r["bufs"]
	for k: String in bufs:
		var buf: PackedFloat32Array = bufs[k]
		var mmi: MultiMeshInstance3D = _mmis.get(k)
		if mmi == null or not is_instance_valid(mmi):
			if k == "frog":
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			if k == "rock":
				mm.use_custom_data = true
				MMC.prep(mm)
			mm.mesh = _meshes[k]
			mmi = MultiMeshInstance3D.new()
			mmi.name = "Fresh_" + k
			mmi.multimesh = mm
			mmi.material_override = _mats["rock"] if k == "rock" else (_mats["plant"] if k != "crayfish" else _creature_mat())
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if k != "rock" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mmi.visibility_range_end = SEEN
			_root.add_child(mmi)
			_mmis[k] = mmi
		var w := 16 if k == "rock" else 12
		mmi.multimesh.instance_count = buf.size() / w
		if buf.size() > 0:
			mmi.multimesh.buffer = MMC.buffer(buf) if k == "rock" else buf
	_place_frogs(bufs.get("frog", PackedFloat32Array()))
	_place_swimmers()


func _creature_mat() -> Material:
	if not _mats.has("creature"):
		var m := ShaderMaterial.new()
		m.shader = PLANTS   # (still things: vertex colours, no sway - flex 0)
		_mats["creature"] = m
	return _mats["creature"]


## The frogs: a node each (they jump), on lily pads near you.
func _place_frogs(buf: PackedFloat32Array) -> void:
	for f: Dictionary in _frogs:
		if is_instance_valid(f["node"]):
			f["node"].queue_free()
	_frogs.clear()
	for i in mini(buf.size() / 12, 12):
		var t := Transform3D(Basis(Vector3(buf[i * 12], buf[i * 12 + 4], buf[i * 12 + 8]), Vector3(buf[i * 12 + 1], buf[i * 12 + 5], buf[i * 12 + 9]),
			Vector3(buf[i * 12 + 2], buf[i * 12 + 6], buf[i * 12 + 10])), Vector3(buf[i * 12 + 3], buf[i * 12 + 7], buf[i * 12 + 11]))
		var mi := MeshInstance3D.new()
		mi.mesh = _meshes["frog"]
		mi.material_override = _creature_mat()
		mi.transform = t
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mi)
		_frogs.append({"node": mi, "at": t, "t": -1.0, "gone_t": 0.0})


func _frog_watch(delta: float, me: Vector3) -> void:
	for f: Dictionary in _frogs:
		var mi: MeshInstance3D = f["node"]
		if not is_instance_valid(mi):
			continue
		var at: Transform3D = f["at"]
		if float(f["t"]) < 0.0:
			if f["gone_t"] > 0.0:   # (in the water: back on its pad once you've gone)
				f["gone_t"] = float(f["gone_t"]) - delta
				if f["gone_t"] <= 0.0 and at.origin.distance_to(me) > FROG_SHY * 3.0:
					mi.transform = at
					mi.visible = true
				elif f["gone_t"] <= 0.0:
					f["gone_t"] = 5.0
			elif at.origin.distance_to(me) < FROG_SHY:
				f["t"] = 0.0
			continue
		# (a jump: an arc away from you, a splash into the water, gone)
		f["t"] = float(f["t"]) + delta * 2.2
		var up := at.origin.normalized()
		var away := (at.origin - me)
		away = (away - up * away.dot(up)).normalized()
		var k: float = f["t"]
		var p := at.origin + away * 1.2 * k + up * (sin(k * PI) * 0.5 - k * 0.15)
		mi.transform = Transform3D(Basis.looking_at(away, up).scaled(at.basis.get_scale()), p)
		if k >= 1.0:
			mi.visible = false
			f["t"] = -1.0
			f["gone_t"] = 30.0


## The schools and an eel: made once, put at spots near you (again when you've gone far from them).
func _place_swimmers() -> void:
	if _spots.is_empty():
		for s: Dictionary in _swimmers:
			s["node"].visible = false
		return
	if _swimmers.is_empty():
		var U: GDScript = load(UW)
		var L: GDScript = load(LOOK)
		var kinds := ["trout", "perch", "carp"]
		for i in SCHOOLS:
			var f: String = kinds[i]
			var d: Array = L.FISH[f]
			var mat: ShaderMaterial = U.life_material(0, d[5], d[7])
			_swimmers.append({"node": _school(_meshes[f], int(d[6]), 700 + i, mat), "mat": mat, "kind": f, "eel": false, "cruise": 0.7 + i * 0.15})
		var em: ShaderMaterial = U.life_material(2, 1.0, 0.0)
		var eel := MeshInstance3D.new()
		eel.mesh = _meshes["eel"]
		eel.material_override = em
		eel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(eel)
		_swimmers.append({"node": eel, "mat": em, "kind": "eel", "eel": true, "cruise": 0.5})
	var me: Vector3 = _planet.to_local(cosmos.walker.global_position)
	for s: Dictionary in _swimmers:
		if s.has("pos") and (s["pos"] as Vector3).distance_to(me) < SPAN * 0.45:
			continue
		var spot := _spot_for(s, me, SPAN * 0.45)
		if spot.is_empty():
			s["node"].visible = false
			s.erase("pos")
			continue
		s["pos"] = spot[0]
		s["vel"] = Vector3.ZERO
		s["goal"] = spot[0]
		s["goal_t"] = 0.0
		s["sample_t"] = 0.0
		s["node"].visible = true


## A spot for swimmer `s` within `reach` of `p`: its kind's water (trout and the eel the rivers', perch and carp the
## lakes' - either, if there's only one kind near), deep enough.
func _spot_for(s: Dictionary, p: Vector3, reach: float) -> Array:
	var want_river: bool = s["kind"] == "trout" or s["eel"]
	var ok: Array = []
	var any: Array = []
	for sp: Array in _spots:
		if (sp[0] as Vector3).distance_to(p) > reach:
			continue
		any.append(sp)
		if bool(sp[2]) == want_river:
			ok.append(sp)
	var pool := ok if not ok.is_empty() else any
	return [] if pool.is_empty() else pool[_rng.randi() % pool.size()]


func _school(mesh: Mesh, n: int, seed: int, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	MMC.prep(mm)
	mm.mesh = mesh
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)   # (the shader places each: its slot)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	MMC.white(mm)
	mm.custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mmi)
	return mmi


## Each swimmer toward its goal - a spot near it - kept between its bed and the surface (the ground and the water looked up
## a few times a second), darting off from you; a new goal when it's there, or when the water ahead runs shallow.
func _move_swimmers(dt: float, me: Vector3) -> void:
	if _planet == null or _spots.is_empty():
		return
	var shape = _planet.shape
	var R: float = _planet.radius
	for s: Dictionary in _swimmers:
		if not s.has("pos"):
			continue
		var pos: Vector3 = s["pos"]
		var near := pos.distance_to(me) < FISH_SHY
		s["goal_t"] = float(s["goal_t"]) - dt
		if s["goal_t"] <= 0.0 or pos.distance_to(s["goal"]) < 1.5:
			var sp := _spot_for(s, pos, 25.0)
			if not sp.is_empty():
				s["goal"] = sp[0]
			s["goal_t"] = _rng.randf_range(5.0, 11.0)
		s["sample_t"] = float(s["sample_t"]) - dt
		if s["sample_t"] <= 0.0 or not s.has("bed"):
			s["sample_t"] = 0.25
			var d := pos.normalized()
			s["bed"] = R + float(shape.height(d))
			var lv: float = shape.water_level(d)
			s["top"] = R + lv if lv > -INF else float(s["bed"])
			if float(s["top"]) - float(s["bed"]) < 0.45:   # (ran shallow: back to where it's deep)
				var back := _spot_for(s, pos, 30.0)
				if not back.is_empty():
					s["goal"] = back[0]
					s["goal_t"] = 8.0
		var up := pos.normalized()
		var want := ((s["goal"] as Vector3) - pos).normalized() * float(s["cruise"])
		if near:
			var away := pos - me
			want += (away - up * away.dot(up)).normalized() * 2.5
		var r := pos.length()
		var mid := lerpf(float(s["bed"]), float(s["top"]), 0.2 if s["eel"] else 0.45)
		want += up * (mid - r) * 1.2
		s["vel"] = (s["vel"] as Vector3).lerp(want, minf(dt * 1.5, 1.0))
		pos += (s["vel"] as Vector3) * dt
		var rr := clampf(pos.length(), float(s["bed"]) + 0.15, maxf(float(s["top"]) - 0.2, float(s["bed"]) + 0.15))
		pos = pos.normalized() * rr
		s["pos"] = pos
		var fwd: Vector3 = s["vel"]
		fwd -= up * fwd.dot(up) * 0.7
		if fwd.length() < 0.02:
			fwd = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP)
		var node: Node3D = s["node"]
		node.transform = Transform3D(Basis.looking_at(fwd.normalized(), up).scaled(Vector3.ONE * (0.8 if s["eel"] else 1.0)), pos)
		(s["mat"] as ShaderMaterial).set_shader_parameter("pace", 2.4 if near else 1.0)
