class_name CosmosWaters
extends Node3D
## A sea world's waters in the 3D game, on its planet (CosmosPlanet adds one): its
## lakes' and rivers' surfaces (PlanetWater - built on a worker, a mesh a frame: each
## river a ribbon along it at its water's level, sloping down with it - its u metres down
## it, v across, its colour the current's speed, its rapids, its depth, a fade at its ends;
## each lake its basin's water, flat at its level, out to under its lip), the sea's near
## grid (round the camera: its vertices moved by the waves - water_waves.gdshaderinc), the
## waves' clock, and the sound of the river nearest you (a calm one's murmur, a rapids'
## roar). All drawn with water_surface.gdshader (`body`: 1 the near grid, 2 a lake, 3 a river).

const SHADER := WatersLook.SHADER
const NEAR_R := WatersLook.NEAR_R   # m: the near grid's reach
const NEAR_SHOW := 600.0         # m over the sea: the near grid drawn below this
const RIVER_SEEN := 2600.0       # m: a river's surface drawn within this
const LAKE_SEEN := 6000.0
const SOUND_REACH := 70.0        # m: a river heard within this
const MESH_BUDGET_US := 1200

static var clock := 0.0          # (s: the waves' - the shader's and the swimmers' the same)
static var _clock_frame := -1
static var wave_amp := 0.3       # m (the sea's biggest wave)

var planet: CosmosPlanet
var sea_mat: ShaderMaterial       # (the far sphere's: CosmosPlanet's)
var near_mat: ShaderMaterial
var lake_mat: ShaderMaterial
var river_mat: ShaderMaterial
var near_mi: MeshInstance3D
var meshes: Array = []            # MeshInstance3D a river or a lake (built)
var built := false
var _task := -1
var _out := {}
var _todo: Array = []
var _snd: AudioStreamPlayer3D
var _snd_key := ""
var _snd_t := 0.0


func _ready() -> void:
	name = "Waters"
	if DisplayServer.get_name() != "headless":
		Sfx.warm("water")   # (the rivers' sounds loaded ahead, in the background)
	var L: Dictionary = planet.shape.look
	sea_mat = planet._sea_mi.material_override as ShaderMaterial if planet._sea_mi else null
	near_mat = material(L, 1)
	lake_mat = material(L, 2)
	river_mat = material(L, 3)
	if sea_mat and sea_mat.shader == SHADER:
		near_mi = MeshInstance3D.new()
		near_mi.name = "SeaNear"
		near_mi.mesh = near_mesh()
		near_mi.material_override = near_mat
		near_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		near_mi.visible = false
		add_child(near_mi)
	var w := planet.shape.water
	if w and (not w.rivers.is_empty() or not w.lakes.is_empty()):
		var shape := planet.shape
		var out := {}
		_out = out
		var stop := _stop
		_task = WorkerThreadPool.add_task(func(): out["r"] = build(shape, stop), Jobs.loading, "planet waters")
	else:
		built = true


## Its lakes' and rivers' surfaces built again (on a worker - the old ones kept till then):
## the rivers changed (fords - PlanetWater.ford).
func rebuild() -> void:
	if planet.shape.water == null:
		return
	if _task != -1:
		_again = true   # (one under way: once more after it)
		return
	var shape := planet.shape
	var out := {}
	_out = out
	_replace = true
	var stop := _stop
	_task = WorkerThreadPool.add_task(func(): out["r"] = build(shape, stop), Jobs.loading, "planet waters")


var _replace := false
var _again := false


# --- Its looks: WatersLook's (edited in Morpheas) -----------------------------------------

static func material(L: Dictionary, body: int) -> ShaderMaterial:
	return WatersLook.material(L, body)


static func sea_material(L: Dictionary, radius: float) -> ShaderMaterial:
	return WatersLook.sea_material(L, radius)


static func near_mesh() -> ArrayMesh:
	return WatersLook.near_mesh()


static func build(shape: PlanetShape, stop: Array = [false]) -> Array:
	return WatersLook.make(shape, stop)


func _process(delta: float) -> void:
	if Engine.get_process_frames() != _clock_frame:
		_clock_frame = Engine.get_process_frames()
		clock = fmod(clock + delta, 3600.0)
	if _task != -1 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_todo = _out.get("r", [])
		_out = {}
		if _replace:   # (the new ones in place of the old)
			_replace = false
			for mi in meshes:
				mi.queue_free()
			meshes.clear()
		if _again:
			_again = false
			_todo = []
			rebuild()
	if not _todo.is_empty():
		var until := Time.get_ticks_usec() + MESH_BUDGET_US
		while not _todo.is_empty() and Time.get_ticks_usec() < until:
			_make(_todo.pop_back())
		if _todo.is_empty():
			built = true
	if get_node_or_null("Touch") == null and planet.shape.sea == 1:   # (rings, wash, what floats: WaterTouch)
		var tw: Node = load("res://scripts/world/space/water_touch.gd").new()
		tw.name = "Touch"
		add_child(tw)
	var cam := get_viewport().get_camera_3d()
	var sun := planet.sun_dir
	for m: ShaderMaterial in [sea_mat, near_mat, lake_mat, river_mat]:
		if m == null:
			continue
		m.set_shader_parameter("ww_t", clock)
		m.set_shader_parameter("sun_dir", sun)
		m.set_shader_parameter("ww_amp", wave_amp)
		m.set_shader_parameter("radius", planet.radius)
	if cam == null:
		return
	var local := planet.to_local(cam.global_position)
	_near_grid(local)
	_snd_t -= delta
	if _snd_t <= 0.0:
		_snd_t = 0.25
		_sound(local)
		_fords(local)


## Its roads made (CosmosRoads): fords where they cross its rivers (PlanetWater.ford, on a
## worker) - then the rivers' surfaces and the ground near you there made again.
func _fords(local: Vector3) -> void:
	var w := planet.shape.water
	if w == null or w.pts.is_empty():
		return
	if _ford_task != -1:
		if not WorkerThreadPool.is_task_completed(_ford_task):
			return
		WorkerThreadPool.wait_for_task_completion(_ford_task)
		_ford_task = -1
		for p in w.fords:
			if p.distance_to(local) < 2500.0:
				planet._rebuild_near(p, 30.0)
		rebuild()
		return
	if _forded:
		return
	var roads: Array = CosmosRoads._cache.get(CosmosRoads._pid(planet), [])
	if roads.is_empty():
		return
	_forded = true
	if not w.fords.is_empty():
		return   # (this world's water's been through it: kept from the last visit)
	var stop := _stop
	_ford_task = WorkerThreadPool.add_task(func():
		if not stop[0]:
			w.ford(roads, stop), false, "planet fords")


var _ford_task := -1
var _forded := false


func _make(e: Array) -> void:
	var arr: Array = e[1]
	if (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		return
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = ("River" if e[0] == "river" else "Lake") + str(meshes.size())
	mi.mesh = m
	mi.material_override = river_mat if e[0] == "river" else lake_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = RIVER_SEEN if e[0] == "river" else LAKE_SEEN
	mi.visibility_range_end_margin = 200.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(mi)
	meshes.append(mi)


## The near grid under the camera (planet-local `local`) - drawn low over the sea, the far
## sphere leaving it its middle.
func _near_grid(local: Vector3) -> void:
	if near_mi == null or sea_mat == null:
		return
	var alt := local.length() - planet.radius
	var on := alt < NEAR_SHOW and alt > -40.0 and planet._sea_mi.visible
	near_mi.visible = on
	if not on:
		sea_mat.set_shader_parameter("near_r", 0.0)
		return
	var u := local.normalized()
	var c := u * planet.radius
	var t1 := u.cross(Vector3.UP if absf(u.y) < 0.95 else Vector3.RIGHT).normalized()
	var t2 := u.cross(t1)
	for m: ShaderMaterial in [near_mat, sea_mat]:
		m.set_shader_parameter("near_c", c)
		m.set_shader_parameter("near_t1", t1)
		m.set_shader_parameter("near_t2", t2)
		m.set_shader_parameter("near_r", NEAR_R)


## The planet-local height (m above the radius) of the sea's waves at `p` now - as the
## shader's (water_waves.gdshaderinc: its long waves' heights, and their sideways swing - the water over `p` is what's
## swung there from beside it: looked back for once).
static func wave_height(p: Vector3, t := INF) -> float:
	if t == INF:
		t = clock
	var up := p.normalized()
	var h := 0.0
	var swung := Vector3.ZERO
	for i in WL.size():
		var D := (WIND * cos(WANG[i]) + SIDE * sin(WANG[i])).normalized()
		var k: float = TAU / WL[i]
		swung += (D - up * D.dot(up)) * (0.55 / (k * WL.size()) * cos(k * p.dot(D) - sqrt(9.81 * k) * t + float(WPH[i])))
	p -= swung
	for i in WL.size():
		var D := (WIND * cos(WANG[i]) + SIDE * sin(WANG[i])).normalized()
		var mm := (D - up * D.dot(up)).length()
		var k: float = TAU / WL[i]
		h += wave_amp * float(WA[i]) * mm * sin(k * p.dot(D) - sqrt(9.81 * k) * t + float(WPH[i]))
	return h


const WIND := Vector3(0.8, 0.12, 0.58)
const SIDE := Vector3(-0.58, 0.0, 0.8)
const WL := [31.0, 19.0, 12.0, 7.4, 4.6]
const WA := [1.0, 0.6, 0.38, 0.22, 0.12]
const WANG := [0.0, 0.55, -0.45, 1.15, -0.9]
const WPH := [0.0, 1.7, 4.1, 2.6, 5.3]


## The river nearest you heard from where it runs: a murmur, louder where it's fast; a roar in its rapids.
func _sound(local: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var w := planet.shape.water
	var want := ""
	var at := Vector3.ZERO
	var loud := -60.0
	if w and not w.pts.is_empty() and local.length() - planet.radius < SOUND_REACH + 60.0:
		var i := w.nearest_point(local.normalized() * planet.radius, SOUND_REACH + w.BANK_MAX)
		if i >= 0:
			var d := local.distance_to(w.pts[i].normalized() * (planet.radius + w.lvl[i]))
			var fast := smoothstep(1.2, 3.2, w.spd[i])
			want = "water/rapids" if fast > 0.5 else "water/river"
			at = w.pts[i].normalized() * (planet.radius + w.lvl[i] + 0.3)
			loud = lerpf(-14.0, -4.0, fast) - 8.0 * clampf(d / SOUND_REACH, 0.0, 1.0)
	if want != _snd_key and _snd:
		_snd.queue_free()
		_snd = null
	_snd_key = want
	if want == "":
		return
	if _snd == null:
		var takes: Array = Sfx.takes(want)
		if takes.is_empty():
			return
		var st: AudioStream = takes[0]
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			st.loop = true
		_snd = AudioStreamPlayer3D.new()
		_snd.stream = st
		_snd.bus = Sfx.BUS
		_snd.unit_size = 12.0
		_snd.max_distance = SOUND_REACH * 1.6
		_snd.volume_db = loud
		add_child(_snd)
		_snd.position = at
		_snd.play()
	_snd.position = _snd.position.lerp(at, 0.5)
	_snd.volume_db = loud


var _stop := [false]            # (its workers' jobs: set leaving - they give up)


func _enter_tree() -> void:
	_stop[0] = false


func _exit_tree() -> void:
	_stop[0] = true
	# (let go, not waited for - each writes only into what it captured: the holder, the world's water; stopped above)
	if _ford_task != -1:
		Jobs.adopt(_ford_task)
		_ford_task = -1
	if _task != -1:
		Jobs.adopt(_task)
		_task = -1
