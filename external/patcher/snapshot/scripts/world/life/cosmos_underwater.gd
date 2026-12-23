class_name CosmosUnderwater
extends Node3D
## Under the sea of a water world (PlanetShape.sea == 1: its surface at the
## planet's radius, its floor PlanetShape.height below it) in the 3D game:
## the look while the camera is under the surface - one full-screen pass
## (underwater.gdshader: the water's absorption and glow, darker deeper; the
## caustics; light shafts; the surface seen from below, Snell's window; a
## slight wobble) and drifting specks round the camera (underwater_snow) -
## and the life round the diver: kelp forests, sea-grass meadows, corals
## (branching, domes, fans), sponges, urchins and boulders on the floor
## (designed from the planet's seed and palette, underwater_flora.gdshader:
## swaying in the current), schools of fish, rays, an eel or sea serpent and
## a bloom of jellyfish (underwater_life.gdshader: moved in the vertex
## shader; the script steers each group).
##
## The floor's things are scattered by CELL cells round the eye, each from
## its own seed (the same cell, the same plants), built on a worker - all the
## cells of a kind in one MultiMesh (a draw a kind) - streamed in and out as
## you swim (RANGE). Only on sea worlds, only under the water (none on dry
## land); kept ready while you're near the surface (ABOVE), drawn only once
## the camera's under it (the sea's surface is opaque from above).
##
## Cosmos adds one (it watches `cosmos.cam`, `cosmos.planets`, `cosmos.walker`):
##   underwater = CosmosUnderwater.new(); underwater.cosmos = self; add_child(underwater)

const MMC := preload("res://scripts/world/models/mm_compat.gd")   # (MultiMeshes with custom data in the web's renderer: white colours too)
const FX := preload("res://shaders/world/underwater.gdshader")          # (pass 1: the absorption, the caustics - multiplied)
const GLOW := preload("res://shaders/world/underwater_glow.gdshader")   # (pass 2: the water's light, shafts, the surface - added)
const SNOW := preload("res://shaders/world/underwater_snow.gdshader")
const PLANTS := preload("res://shaders/world/underwater_flora.gdshader")
const LIFE := preload("res://shaders/world/underwater_life.gdshader")
const ROCK := preload("res://shaders/world/rock.gdshader")

const CELL := UnderwaterLook.CELL   # m: a scatter cell
const RANGE := UnderwaterLook.RANGE   # m: the floor's things this far round the eye (the water's murk hides the edge)
const ABOVE := 12.0             # m: the eye this high over a sea (or lower - a swimmer's camera): its life streamed in, ready
const LEAVE := 400.0            # m: further above it, all of it let go
const REPLAN := 8.0             # m the eye moves before the area's cells are worked out again
const CHECK_S := 0.25           # s between looks round (which sea, the area)
const SNOW_N := 480
const SNOW_BOX := 14.0
const SCHOOLS := 10
const JELLIES := 14

var cosmos: Node
var planet: CosmosPlanet = null    # the sea world the eye's at (null: none near)
var under := false                 # the camera under its surface now
var eye_depth := 0.0               # m under it (the camera)
var surface := 0.0                 # m over the radius: the surface of the water the eye's at (the sea's 0; a lake's, a river's)
var in_sea := true                 # (that water the sea's - else a lake's or a river's: their own colour, no sea life)
var design: Dictionary = {}        # the planet's sea life (design())
var cells := {}                    # Vector3i -> its built cell (cell())
var shown_cells: Array = []        # the cells drawn now
var counts := {}                   # kind -> instances drawn now

var _fx: MeshInstance3D            # (pass 1)
var _fx_mat: ShaderMaterial
var _glow: MeshInstance3D          # (pass 2)
var _glow_mat: ShaderMaterial
var _snow: MultiMeshInstance3D
var _snow_mat: ShaderMaterial
var _root: Node3D                  # (on the planet: everything of its sea)
var _mmis: Array = []              # a MultiMesh a plant kind
var _rock_mmi: MultiMeshInstance3D
var _plant_mat: ShaderMaterial
var _design_task := -1
var _design_out := {}
var _meshes: Array = []            # (built a frame at a time, from the design's arrays)
var _mesh_todo: Array = []
var _area_task := -1
var _area_out := {}
var _apply: Array = []             # (the area's buffers, set a kind a frame)
var _planned_at := Vector3(INF, INF, INF)
var _anchor := Vector3.ZERO        # (the caustics' plane: its origin and axes, planet-local)
var _axis_u := Vector3.RIGHT
var _axis_v := Vector3.BACK
var _check_t := 0.0
var _rocks: Array = []             # [planet-local position, radius, height] - the walker's bumps
var _swimmers: Array = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _shells_hid := {}              # (the air's shells hidden under the sea: put back on surfacing)


## A group of the sea's animals: a school, a ray, an eel, a bloom of jellies.
class Swimmer:
	var kind := ""
	var node: GeometryInstance3D
	var mat: ShaderMaterial
	var pos := Vector3.ZERO      # planet-local
	var vel := Vector3.ZERO
	var goal := Vector3.ZERO
	var cruise := 1.0            # m/s
	var turn := 1.0
	var lo := 1.0                # m over the floor, at least...
	var hi := 4.0                # ...at most (and under the surface)
	var flee := 0.0              # m: it bolts from you closer than this
	var scale := 1.0
	var floor_h := 0.0
	var floor_t := 0.0
	var goal_t := 0.0
	var placed := false
	var scared := false
	var far_t := 0.0


func _ready() -> void:
	_rng.seed = 4242
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	q.custom_aabb = AABB(Vector3.ONE * -1e7, Vector3.ONE * 2e7)   # (never culled: it covers the screen)
	_fx_mat = fx_material(FX)
	_fx = _screen_quad(q, _fx_mat, "UnderwaterLook")
	_glow_mat = fx_material(GLOW)
	_glow = _screen_quad(q, _glow_mat, "UnderwaterGlow")
	_snow_mat = snow_material()
	_snow = MultiMeshInstance3D.new()
	_snow.name = "UnderwaterSpecks"
	_snow.multimesh = snow_multimesh(SNOW_N)
	_snow.material_override = _snow_mat
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow.visible = false
	add_child(_snow)


func _screen_quad(q: Mesh, mat: Material, label: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


static func fx_material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = 100 if shader == FX else 101   # (after the transparent things: the air's shells it covers)
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	return m


static func snow_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SNOW
	m.render_priority = 110
	m.set_shader_parameter("box", SNOW_BOX)
	return m


static func snow_multimesh(n: int) -> MultiMesh:
	var q := QuadMesh.new()
	q.custom_aabb = AABB(Vector3.ONE * -1e7, Vector3.ONE * 2e7)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	MMC.prep(mm)
	mm.mesh = q
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in n:
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), pow(rng.randf(), 3.0)))
	MMC.white(mm)
	mm.custom_aabb = q.custom_aabb
	return mm


func _process(delta: float) -> void:
	_t += delta
	var cam: Camera3D = cosmos.get("cam") if cosmos else null
	if cam == null or not is_instance_valid(cam):
		_set_under(false)
		return
	var eye := cam.global_position
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = CHECK_S
		_look_round(eye)
	_collect()
	if planet == null:
		_set_under(false)
		return
	var local := planet.to_local(eye)   # (planet-local: its sea's plants, rocks and animals are)
	var r := local.length()
	surface = planet.shape.water_level(local / r)   # (the sea's - or a lake's, a river's: the water you're in)
	eye_depth = planet.radius + surface - r
	in_sea = surface <= 0.01
	_set_under(eye_depth > (0.0 if under else 0.06) and _in_open_water(local))   # (a little hysteresis: no flicker at the waterline)
	if _root:
		_root.visible = under or (eye_depth > -ABOVE * 0.75 and in_sea)   # (near over the sea: its floor's life seen through it)
	if under:
		_update_look(local)
		if in_sea:
			_swim(delta, local)


## Whether the camera's out in the sea (not in a ship, a hangar, a dungeon or the ground).
func _in_open_water(local: Vector3) -> bool:
	if cosmos.get("dungeon") != null or cosmos.get("docked") == true:
		return false
	var w: Node = cosmos.get("walker")
	if w != null and is_instance_valid(w) and w.get("deck") != null:
		return false
	return local.length() > planet.radius + planet.shape.height(local.normalized()) - 1.0


func _set_under(on: bool) -> void:
	if on == under and _fx.visible == on:
		return
	under = on
	_fx.visible = on
	_glow.visible = on
	_snow.visible = on
	if _root:
		_root.visible = on   # (from above the sea's opaque: nothing of it drawn)
	_shells(not on)
	_near_sight(on)


## Under the sea the camera sees no further than the water lets it (at 150 m
## the clearest light is down to 0.2%): its far plane brought in to FAR_UNDER,
## the world beyond (the land, its plants, towns, the sky's bodies) not drawn
## at all - put back on surfacing.
const FAR_UNDER := 250.0
var _far_was := 0.0

func _near_sight(on: bool) -> void:
	var cam: Camera3D = cosmos.get("cam") if cosmos else null
	if cam == null or not is_instance_valid(cam):
		_far_was = 0.0
		return
	if on and _far_was == 0.0:
		_far_was = cam.far
		cam.far = FAR_UNDER
	elif not on and _far_was > 0.0:
		cam.far = _far_was
		_far_was = 0.0


## The planet's air shells (its atmosphere, its clouds): hidden under the sea -
## the passes cover them whole (their per-pixel work saved) - put back as they were.
func _shells(show: bool) -> void:
	if planet == null or not is_instance_valid(planet):
		_shells_hid = {}
		return
	for n in ["Atmosphere", "Clouds", "CloudsLow", "CloudsHigh"]:
		var sh := planet.get_node_or_null(n) as Node3D
		if sh == null:
			continue
		if not show and sh.visible:
			_shells_hid[n] = true
			sh.visible = false
		elif show and _shells_hid.has(n):
			sh.visible = true
	if show:
		_shells_hid = {}


## Which sea the eye's at; the area round it, worked out again when it's moved.
func _look_round(eye: Vector3) -> void:
	var best: CosmosPlanet = null
	var planets: Array = cosmos.get("planets") if cosmos.get("planets") != null else []
	for p: CosmosPlanet in planets:
		if not is_instance_valid(p) or p.shape == null or p.shape.sea != 1 or p.shape.kind == "gas":
			continue
		var r := (eye - p.global_position).length()
		if r < p.radius + LEAVE and r > p.radius - p.shape.amp * 3.0:
			best = p
			break
	if best != planet:
		_drop()
		planet = best
		if planet:
			_begin(planet)
	if planet == null or not design.has("plants") or _area_task != -1 or not _mesh_todo.is_empty() or not _apply.is_empty():
		return
	var local := planet.to_local(eye)
	var r := local.length()
	if r > planet.radius + ABOVE:
		return
	var g := local.normalized() * planet.radius
	if g.distance_to(_planned_at) < REPLAN:
		return
	if r > planet.radius and planet.shape.height(local.normalized()) > 3.0:
		return   # (over dry land: no sea below to stream)
	_plan(g)


func _begin(pl: CosmosPlanet) -> void:
	_root = Node3D.new()
	_root.name = "Undersea"
	_root.visible = under
	pl.add_child(_root)
	var shape := pl.shape
	var seed := int(pl.rec.get("seed", 1))
	var hold := {}   # (the worker writes only into this - never into self, which may be gone: _drop lets it go)
	_design_out = hold
	_design_task = WorkerThreadPool.add_task(func(): hold["v"] = design_of(shape, seed), false, "undersea design")


## (Main) The worker's results taken in: the design, then its meshes (one a
## frame), then the area's cells (their buffers set a kind a frame).
func _collect() -> void:
	if _design_task != -1 and WorkerThreadPool.is_task_completed(_design_task):
		WorkerThreadPool.wait_for_task_completion(_design_task)
		_design_task = -1
		design = _design_out.get("v", {})
		_design_out = {}
		_mesh_todo = []
		for sp: Dictionary in design["plants"]:
			_mesh_todo.append(sp["arrays"])
		for f: Dictionary in design["fish"]:
			_mesh_todo.append(f["arrays"])
		for k in ["ray", "eel", "jelly", "turtle", "shark"]:
			_mesh_todo.append(design[k]["arrays"])
		_meshes = []
		return
	if not _mesh_todo.is_empty():
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _mesh_todo.pop_front())
		_meshes.append(m)
		if _mesh_todo.is_empty():
			_make_nodes()
		return
	if _area_task != -1 and WorkerThreadPool.is_task_completed(_area_task):
		WorkerThreadPool.wait_for_task_completion(_area_task)
		_area_task = -1
		var out: Dictionary = _area_out.get("v", {})
		_area_out = {}
		for k in out["fresh"]:
			cells[k] = out["fresh"][k]
		var keep := {}
		for k in out["keys"]:
			keep[k] = true
		# (the cells left behind kept a while - swim back and they're there - then let go)
		for k in cells.keys():
			if not keep.has(k) and ((Vector3(k) + Vector3.ONE * 0.5) * CELL).distance_to(_planned_at) > RANGE * 2.5:
				cells.erase(k)
		shown_cells = out["keys"]
		_rocks = out["rocks"]
		for i in (out["bufs"] as Array).size():
			_apply.append([i, out["bufs"][i]])
		_apply.append([-1, out["rock_buf"]])
		return
	if not _apply.is_empty():
		var a: Array = _apply.pop_front()
		var buf: PackedFloat32Array = a[1]
		var mmi: MultiMeshInstance3D = _rock_mmi if int(a[0]) < 0 else _mmis[int(a[0])]
		var w := 16 if int(a[0]) < 0 else 12
		var mm := mmi.multimesh
		mm.instance_count = buf.size() / w
		if buf.size() > 0:
			mm.buffer = MMC.buffer(buf) if int(a[0]) < 0 else buf   # (the rocks': custom data - white colours too in the web's renderer)
		counts["rock" if int(a[0]) < 0 else str(design["plants"][int(a[0])]["kind"])] = buf.size() / w


func _make_nodes() -> void:
	var noise := Cosmos.noise_ready()
	_plant_mat = ShaderMaterial.new()
	_plant_mat.shader = PLANTS
	var plants: Array = design["plants"]
	for i in plants.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[i]
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Sea_" + str(plants[i]["kind"])
		mmi.multimesh = mm
		mmi.material_override = _plant_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mmi)
		_mmis.append(mmi)
	var rmat := ShaderMaterial.new()
	load("res://scripts/world/looks/surface_tex.gd").ensure()
	rmat.shader = ROCK
	rmat.set_shader_parameter("noise_tex", noise)
	rmat.set_shader_parameter("tone", design["rock_tone"])
	rmat.set_shader_parameter("crust", 1.0)
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	rm.use_custom_data = true
	MMC.prep(rm)
	rm.mesh = rock_mesh()
	_rock_mmi = MultiMeshInstance3D.new()
	_rock_mmi.name = "Sea_rocks"
	_rock_mmi.multimesh = rm
	_rock_mmi.material_override = rmat
	_rock_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(_rock_mmi)
	# The animals.
	var np := plants.size()
	var fish: Array = design["fish"]
	for i in SCHOOLS:
		var f: Dictionary = fish[i % fish.size()]
		var sw := Swimmer.new()
		sw.kind = "school"
		sw.mat = life_material(0, f["size"], f["spread"])
		sw.node = _group(_meshes[np + i % fish.size()], int(f["n"]), 900 + i, sw.mat)
		sw.cruise = _rng.randf_range(1.1, 1.8)
		sw.turn = 1.4
		sw.lo = 1.0 + f["spread"] * 0.4
		sw.hi = 6.0
		sw.flee = 5.0 + f["spread"]
		_swimmers.append(sw)
	var nf := np + fish.size()
	for i in 2:
		var sw := Swimmer.new()
		sw.kind = "ray"
		sw.mat = life_material(1, 1.0, 0.0)
		sw.node = _single(_meshes[nf], sw.mat)
		sw.cruise = _rng.randf_range(0.9, 1.4)
		sw.turn = 0.5
		sw.lo = 0.7
		sw.hi = 3.0
		sw.flee = 4.0
		sw.scale = _rng.randf_range(1.1, 2.0) * float(design["ray"]["size"])
		_swimmers.append(sw)
	var eel := Swimmer.new()
	eel.kind = "eel"
	eel.mat = life_material(2, 1.0, 0.0)
	eel.node = _single(_meshes[nf + 1], eel.mat)
	eel.cruise = 0.8
	eel.turn = 1.1
	eel.lo = 0.3
	eel.hi = 1.4
	eel.scale = float(design["eel"]["size"])
	_swimmers.append(eel)
	var jl := Swimmer.new()
	jl.kind = "jelly"
	jl.mat = life_material(3, float(design["jelly"]["size"]), 7.0)
	jl.mat.set_shader_parameter("glow", float(design["jelly"]["glow"]))
	jl.node = _group(_meshes[nf + 2], JELLIES, 1700, jl.mat)
	jl.cruise = 0.15
	jl.turn = 0.3
	jl.lo = 3.0
	jl.hi = 10.0
	_swimmers.append(jl)
	for i in 3:   # (two turtles, a shark: it keeps its own way, and lets you be)
		var sw := Swimmer.new()
		sw.kind = "turtle" if i < 2 else "shark"
		sw.mat = life_material(4 if i < 2 else 5, 1.0, 0.0)
		sw.node = _single(_meshes[nf + (3 if i < 2 else 4)], sw.mat)
		sw.cruise = _rng.randf_range(0.7, 1.0) if i < 2 else 1.9
		sw.turn = 0.45 if i < 2 else 0.4
		sw.lo = 0.8 if i < 2 else 1.6
		sw.hi = 5.0 if i < 2 else 9.0
		sw.flee = 2.5 if i < 2 else 0.0
		sw.scale = _rng.randf_range(0.9, 1.3) * float(design["turtle"]["size"]) if i < 2 else float(design["shark"]["size"])
		_swimmers.append(sw)
	for sw: Swimmer in _swimmers:
		sw.node.visible = false


## A school (or a bloom): `n` of a mesh, each its slot and rhythm (custom data).
func _group(mesh: Mesh, n: int, seed: int, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	MMC.prep(mm)
	mm.mesh = mesh
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in n:
		var s := Vector3(rng.randf(), rng.randf(), rng.randf())
		mm.set_instance_transform(i, Transform3D.IDENTITY)   # (the shader places each: its slot)
		mm.set_instance_custom_data(i, Color(s.x, s.y, s.z, rng.randf()))
	MMC.white(mm)
	mm.custom_aabb = AABB(Vector3.ONE * -16.0, Vector3.ONE * 32.0)   # (the slots' wander: within this)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mmi)
	return mmi


func _single(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	_root.add_child(mi)
	return mi


## The cells round planet-local ground point `g` to have, the missing ones built (worker).
func _plan(g: Vector3) -> void:
	_planned_at = g
	var up := g.normalized()
	if _anchor == Vector3.ZERO or _anchor.normalized().dot(up) < 0.9995:
		_anchor = g   # (the caustics' plane: moved rarely - its pattern jumps then, unseen in the shimmer)
		_axis_u = up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		_axis_v = up.cross(_axis_u)
	var keys := cells_round(planet.radius, g, RANGE)
	var todo: Array = keys.filter(func(k): return not cells.has(k))
	var shape := planet.shape
	var dz := design
	var have := cells
	var hold := {}   # (written by the worker alone - never self: _drop lets the task go)
	_area_out = hold
	_area_task = WorkerThreadPool.add_task(func(): hold["v"] = _build_area(shape, dz, keys, todo, have, g), false, "undersea cells")


## (Worker) The missing cells built, then every kind's instances of all the cells joined.
static func _build_area(shape: PlanetShape, dz: Dictionary, keys: Array, todo: Array, have: Dictionary, g: Vector3) -> Dictionary:
	var fresh := {}
	for k in todo:
		fresh[k] = cell(shape, dz, k)
	var n: int = (dz["plants"] as Array).size()
	var all: Array = []
	var off: Array = []   # (each cell's middle's distance from the eye's ground)
	for k in keys:
		all.append(fresh[k] if fresh.has(k) else have[k])
		off.append(((Vector3(k) + Vector3.ONE * 0.5) * CELL).distance_to(g))
	var bufs: Array = []
	for i in n:
		var near: float = dz["plants"][i]["near"]   # (the small kinds only nearer: unseen further in the murk)
		var b := PackedFloat32Array()
		for j in all.size():
			if off[j] <= near:
				b.append_array(all[j]["bufs"][i])
		bufs.append(b)
	var rock_buf := PackedFloat32Array()
	var rocks: Array = []
	for c: Dictionary in all:
		rock_buf.append_array(c["rock_buf"])
		rocks.append_array(c["rocks"])
	return {"fresh": fresh, "keys": keys, "bufs": bufs, "rock_buf": rock_buf, "rocks": rocks}


## The scatter cells (CELL cubes, planet-local) within `reach` of ground point
## `g` that the sea's shell passes through - each owns the things whose spot
## (a point in its cube) is near the radius: every spot in exactly one cell.
static func cells_round(radius: float, g: Vector3, reach: float) -> Array:
	var c0 := Vector3i((g / CELL).floor())
	var n := ceili(reach / CELL)
	var out: Array = []
	for x in range(-n, n + 1):
		for y in range(-n, n + 1):
			for z in range(-n, n + 1):
				var k := c0 + Vector3i(x, y, z)
				var mid := (Vector3(k) + Vector3.ONE * 0.5) * CELL
				if mid.distance_to(g) > reach + CELL * 0.87 or absf(mid.length() - radius) > CELL * 1.37:
					continue
				out.append(k)
	return out


## (Worker) One cell's things: for each kind a few clusters (meadows,
## forests, reefs - thicker where the kind's patch noise says), each spot
## put down on the floor if the water there is as deep as the kind likes.
## Deterministic: its own seed, the same draws whatever's kept.
static func cell(shape: PlanetShape, dz: Dictionary, key: Vector3i) -> Dictionary:
	var R := shape.radius
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(dz["seed"]), key.x, key.y, key.z])
	var lo := Vector3(key) * CELL
	var mid := lo + Vector3.ONE * CELL * 0.5
	var noise: FastNoiseLite = dz["noise"]
	var plants: Array = dz["plants"]
	var bufs: Array = []
	var rocks: Array = []
	var area := CELL * CELL
	for i in plants.size():
		var sp: Dictionary = plants[i]
		var patch := smoothstep(-0.3, 0.35, noise.get_noise_3dv(mid + (Vector3(i * 1777.0, i * 913.0, 0.0) if str(sp.get("grp", "")) == "" else Vector3(absi(hash(sp["grp"])) % 9000, 0.0, 0.0)))) * 2.0
		var want := float(sp["dens"]) * area * lerpf(1.0 - float(sp["patchy"]), patch, float(sp["patchy"]))
		var count := int(want + rng.randf())
		var per: int = sp["per"]
		var xs: Array = []
		var left := count
		while left > 0:
			var c3 := lo + Vector3(rng.randf(), rng.randf(), rng.randf()) * CELL
			var m := mini(left, per + rng.randi_range(-per / 3, per / 3))
			left -= maxi(m, 1)
			var in_band := absf(c3.length() - R) < CELL * 0.5
			for j in m:
				var off := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * float(sp["spread"])
				var sc := rng.randf_range(sp["size"].x, sp["size"].y)
				var turn := rng.randf() * TAU
				if not in_band:
					continue
				var d := (c3 + off).normalized()
				var h := shape.height(d)
				var depth := -h
				if depth < float(sp["min"]) or depth > float(sp["max"]):
					continue
				var tall: float = sp["h"]
				if tall * sc > depth * 0.85:
					sc = depth * 0.85 / tall   # (kelp to below the surface)
					if sc < float(sp["size"].x) * 0.45:
						continue
				var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized().rotated(d, turn)
				var b := Basis(t, d, t.cross(d)).scaled(Vector3.ONE * sc)
				if sp.has("lay"):   # (flat on the floor's slope, not on the level)
					var e := 0.3 / R
					var bt := t.cross(d)
					var nn := (d - t * (shape.height((d + t * e).normalized()) - h) / 0.3 - bt * (shape.height((d + bt * e).normalized()) - h) / 0.3).normalized()
					b = Basis(Quaternion(d, nn)) * b
				var at := d * (R + h - (0.06 + float(sp["solid"]) * 0.22) * sc)   # (the broad ones sunk in: no gap under them on a slope)
				xs.append(Transform3D(b, at))
				if float(sp["solid"]) > 0.0:
					rocks.append([at, float(sp["solid"]) * sc, tall * sc])
		bufs.append(CosmosPlanet._buffer(xs, false))
	# Boulders: scattered, and now and then a field of them.
	var rx: Array = []
	var nr := int(float(dz["rocks"]) * area * (1.0 if rng.randf() < 0.8 else 4.0) + rng.randf())
	for i in nr:
		var x3 := lo + Vector3(rng.randf(), rng.randf(), rng.randf()) * CELL
		var size := pow(rng.randf(), 3.0) * 2.6 + 0.25
		var e := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		var sy := rng.randf_range(0.45, 0.85)
		if absf(x3.length() - R) >= CELL * 0.5:
			continue
		var d := x3.normalized()
		var h := shape.height(d)
		if h > -0.3:
			continue   # (only under the water)
		var at := d * (R + h - size * 0.36)
		rx.append(Transform3D(Basis.from_euler(e).scaled(Vector3(size, size * sy, size)), at))
		rocks.append([at, size * 0.8, size * 0.7])
	return {"bufs": bufs, "rock_buf": CosmosPlanet._buffer(rx, true), "rocks": rocks}


## Boulders and corals within `reach` of planet-local `local` (the walker's
## bumps): [planet-local position, radius, height] each.
func rocks_near(local: Vector3, reach: float) -> Array:
	# (asked every frame by a swimmer, there are thousands: found with a margin, kept till it's moved past it - or a
	# quarter of a second, as new ones come)
	var c: Array = get_meta("rocks_near", [])
	if c.is_empty() or Time.get_ticks_msec() - int(c[0]) > 250 or (c[1] as Vector3).distance_to(local) + reach > float(c[2]):
		var wide := reach + 5.0
		var found: Array = []
		for r in _rocks:
			if (r[0] as Vector3).distance_to(local) < wide + float(r[1]):
				found.append(r)
		c = [Time.get_ticks_msec(), local, wide, found]
		set_meta("rocks_near", c)
	return c[3]


## Metres under the sea's surface of world point `p` on planet `pl` (< 0: above it; no sea: -INF).
static func depth_of(pl: CosmosPlanet, p: Vector3) -> float:
	if pl == null or pl.shape.sea != 1:
		return -INF
	return pl.radius - (p - pl.global_position).length()


# --- The look -----------------------------------------------------------------------------

func _update_look(local: Vector3) -> void:
	var up := planet.dir_world(local.normalized())   # (the shaders' rays are the world's: all in its axes - the world turns)
	var L := planet.shape.look
	var sun := planet.sun_dir.normalized()
	var ca := sun.dot(up)
	var lw := up
	if ca > 0.0:   # (the sun's light bent down into the water: Snell, 1.333)
		var sw := sqrt(maxf(1.0 - ca * ca, 0.0)) / 1.333
		var tdir := sun - up * ca
		if tdir.length() > 1e-4:
			lw = (up * sqrt(1.0 - sw * sw) + tdir.normalized() * sw).normalized()
	var energy := 1.0
	var lt: Node = cosmos.get("light")
	if lt is DirectionalLight3D:
		energy = (lt as DirectionalLight3D).light_energy
	var body := 0 if in_sea else (1 if planet.shape.water and planet.shape.water.lake_at(local.normalized()) >= 0 else 2)
	for m: ShaderMaterial in [_fx_mat, _glow_mat]:
		m.set_shader_parameter("eye_rel", planet.dir_world(local))
		m.set_shader_parameter("up", up)
		m.set_shader_parameter("radius", planet.radius + surface)
		if int(m.get_meta("body", -1)) != body:   # (the water's own: the sea's, a lake's peaty green, a river's clear)
			m.set_meta("body", body)
			var wcol: Color = water_colour(L)
			if body == 1:
				wcol = wcol.lerp(Color(0.1, 0.22, 0.14), 0.55)
			elif body == 2:
				wcol = wcol.lerp(Color(0.16, 0.3, 0.22), 0.45)
			m.set_shader_parameter("water", wcol)
			m.set_shader_parameter("absorb", [Vector3(0.075, 0.036, 0.026), Vector3(0.3, 0.12, 0.16), Vector3(0.24, 0.09, 0.1)][body])
			m.set_shader_parameter("extinct", [Vector3(0.066, 0.041, 0.032), Vector3(0.3, 0.17, 0.19), Vector3(0.22, 0.12, 0.13)][body])
		m.set_shader_parameter("eye_depth", eye_depth)
		m.set_shader_parameter("light_dir", lw)
		m.set_shader_parameter("sun_dir", sun)
		m.set_shader_parameter("light", energy)
		m.set_shader_parameter("anchor", planet.dir_world(_anchor))   # (kept planet-local: the pattern fixed to the floor)
		m.set_shader_parameter("axis_u", planet.dir_world(_axis_u))
		m.set_shader_parameter("axis_v", planet.dir_world(_axis_v))
		if not m.has_meta("tinted"):
			m.set_meta("tinted", true)
			m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
			m.set_shader_parameter("sky", (L.get("atmosphere", Color(0.5, 0.75, 1.0)) as Color).lightened(0.25))
	var day := energy * smoothstep(-0.05, 0.15, ca)
	var wc: Color = _glow_mat.get_shader_parameter("water")
	var k := Vector3(exp(-0.16 * eye_depth), exp(-0.045 * eye_depth), exp(-0.032 * eye_depth)) * (0.25 + 0.9 * day)
	_snow_mat.set_shader_parameter("tint", Color(0.5 + wc.r * k.x * 2.0, 0.5 + wc.g * k.y * 1.2, 0.5 + wc.b * k.z, 0.5) * (0.35 + 0.65 * day))
	if _plant_mat and int(_t * 2.0) != int((_t - get_process_delta_time()) * 2.0):
		# (the current: slowly turning along the floor)
		var a := _t * 0.03
		_plant_mat.set_shader_parameter("current", planet.dir_world(_axis_u * cos(a) + _axis_v * sin(a)) * 0.8)   # (the shader's current is the world's)
		# (the water's own light all round, as deep as you are: the plants' and animals' shade lit by it)
		var fill := Color(wc.r * k.x, wc.g * k.y, wc.b * k.z) * 1.6
		_plant_mat.set_shader_parameter("fill", fill)
		if _rock_mmi:
			(_rock_mmi.material_override as ShaderMaterial).set_shader_parameter("fill", fill)
		# (what glows by itself: faint by day near the surface, bright in the deep and the night - and up by what pass 1
		# takes from everything as deep as it is, a light down here not having come from the sun)
		var dark := 1.0 - day * exp(-0.05 * eye_depth)
		var up_by := Vector3(minf(exp(0.075 * eye_depth), 6.0), minf(exp(0.036 * eye_depth), 6.0), minf(exp(0.026 * eye_depth), 6.0))
		_plant_mat.set_shader_parameter("glow_k", up_by * lerpf(0.12, 0.9, clampf(dark, 0.0, 1.0)))
		for sw: Swimmer in _swimmers:
			sw.mat.set_shader_parameter("fill", fill)
			if sw.kind == "jelly":
				sw.mat.set_shader_parameter("glow", float(design["jelly"]["glow"]) * lerpf(0.8, 1.3, clampf(dark, 0.0, 1.0)) * up_by.y)


## The sea's own colour (what its water scatters): its shallows', bluer.
static func water_colour(L: Dictionary) -> Color:
	var s: Color = L.get("water_shallow", Color(0.12, 0.5, 0.6))
	return s.lerp(Color(0.03, 0.3, 0.5), 0.55) * 0.78


# --- The animals ---------------------------------------------------------------------------

func _swim(delta: float, eye: Vector3) -> void:
	for sw: Swimmer in _swimmers:
		var dt := delta
		if sw.placed and sw.pos.distance_to(eye) > 45.0:
			sw.far_t += delta   # (far in the murk: steered less often)
			if sw.far_t < 0.1:
				continue
			dt = sw.far_t
		sw.far_t = 0.0
		_step(sw, dt, eye)


func _step(sw: Swimmer, dt: float, eye: Vector3) -> void:
	var shape := planet.shape
	var R := planet.radius
	if not sw.placed or sw.pos.distance_to(eye) > RANGE * 0.9:
		if not _place(sw, eye):
			sw.node.visible = false
			return
		sw.node.visible = true
	var away := sw.pos - eye
	var scared := sw.flee > 0.0 and away.length() < sw.flee
	if scared != sw.scared:
		sw.scared = scared
		sw.mat.set_shader_parameter("pace", 2.2 if scared else 1.0)
	sw.goal_t -= dt
	if sw.goal_t <= 0.0 or sw.pos.distance_to(sw.goal) < 2.0 or (scared and away.normalized().dot((sw.goal - sw.pos).normalized()) < 0.3):
		sw.goal = _goal_for(sw, eye, scared)
		sw.goal_t = _rng.randf_range(6.0, 12.0)
	sw.floor_t -= dt
	if sw.floor_t <= 0.0:
		sw.floor_t = 0.3
		sw.floor_h = shape.height(sw.pos.normalized())
	var r := sw.pos.length()
	var up := sw.pos / r
	var want := (sw.goal - sw.pos).normalized() * sw.cruise * (2.6 if scared else 1.0)
	var alt := r - (R + sw.floor_h)
	if alt < sw.lo:
		want += up * (sw.lo - alt) * 1.5
	if r > R - 1.0:
		want -= up * (r - (R - 1.0) + 0.3) * 2.0
	sw.vel = sw.vel.lerp(want, minf(dt * sw.turn, 1.0))
	sw.pos += sw.vel * dt
	var fwd := sw.vel - up * sw.vel.dot(up) * 0.6   # (it pitches a little, not much)
	if fwd.length() < 0.02:
		fwd = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP)
	var bs := Basis.looking_at(fwd.normalized(), up)
	sw.node.transform = Transform3D(bs.scaled(Vector3.ONE * sw.scale), sw.pos)


## Somewhere for it to go: round you, at its depth over the floor (away from
## you, scared); where it is if all round's dry.
func _goal_for(sw: Swimmer, eye: Vector3, scared: bool) -> Vector3:
	var R := planet.radius
	for tries in 5:
		var base := eye
		var u := eye.normalized()
		var t := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, _rng.randf() * TAU)
		var p := base + t * _rng.randf_range(8.0, 32.0)
		if scared:
			var a := sw.pos - eye
			a -= u * a.dot(u)
			p = sw.pos + (a.normalized() if a.length() > 0.01 else t) * 18.0 + t * 4.0
		var d := p.normalized()
		var h := planet.shape.height(d)
		if -h < sw.lo + 1.5:
			continue   # (too shallow - or land)
		var top := minf(R - 1.2, R + h + sw.hi)
		var r := minf(R + h + _rng.randf_range(sw.lo, sw.hi), top)
		return d * r
	return sw.pos


## Put it somewhere in the murk round you (none: false - no sea round here).
func _place(sw: Swimmer, eye: Vector3) -> bool:
	var R := planet.radius
	var u := eye.normalized()
	for tries in 6:
		var t := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, _rng.randf() * TAU)
		var d := (eye + t * _rng.randf_range(26.0, 44.0)).normalized()
		var h := planet.shape.height(d)
		if -h < sw.lo + 2.0:
			continue
		sw.pos = d * minf(R + h + _rng.randf_range(sw.lo, sw.hi), R - 1.2)
		sw.vel = t.rotated(d, _rng.randf_range(-1.5, 1.5)) * sw.cruise
		sw.goal = sw.pos + sw.vel * 5.0
		sw.goal_t = 0.0
		sw.floor_h = h
		sw.placed = true
		return true
	sw.placed = false
	return false


## Everything of the sea let go (left it, or another one).
func _drop() -> void:
	_shells(true)
	_near_sight(false)
	# (let go, not waited for - a wait here hung the teardown; each task writes only into its own holder)
	if _design_task != -1:
		Jobs.adopt(_design_task)
		_design_task = -1
	if _area_task != -1:
		Jobs.adopt(_area_task)
		_area_task = -1
	_design_out = {}
	_area_out = {}
	if _root and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_mmis = []
	_rock_mmi = null
	_swimmers = []
	_meshes = []
	_mesh_todo = []
	_apply = []
	cells = {}
	shown_cells = []
	counts = {}
	_rocks = []
	design = {}
	_planned_at = Vector3(INF, INF, INF)
	_anchor = Vector3.ZERO
	planet = null


func _exit_tree() -> void:
	_drop()


# --- Its looks: UnderwaterLook's (edited in Morpheas) ------------------------------------

static func design_of(shape: PlanetShape, seed: int) -> Dictionary:
	return UnderwaterLook.design_of(shape, seed)


static func rock_mesh() -> Mesh:
	return UnderwaterLook.rock_mesh()


static func life_material(kind: int, size: float, spread: float) -> ShaderMaterial:
	return UnderwaterLook.life_material(kind, size, spread)


static func _seagrass(rng: RandomNumberGenerator, col: Color) -> Array:
	return UnderwaterLook._seagrass(rng, col)


static func _fish(rng: RandomNumberGenerator, back: Color, belly: Color, stripe: Color, deep: float, striped: bool) -> Array:
	return UnderwaterLook._fish(rng, back, belly, stripe, deep, striped)


# --- First use: drawn at the title (CosmosWarm) -------------------------------------------


## One of each of the sea's materials and meshes kinds, in CosmosWarm's viewport.
static func warm(vp: Node) -> void:
	var rng := RandomNumberGenerator.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	for sh in [FX, GLOW]:
		var fx := MeshInstance3D.new()
		fx.mesh = q
		fx.material_override = fx_material(sh)
		vp.add_child(fx)
	var sn := MultiMeshInstance3D.new()
	sn.multimesh = snow_multimesh(4)
	sn.material_override = snow_material()
	vp.add_child(sn)
	var pm := ShaderMaterial.new()
	pm.shader = PLANTS
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _seagrass(rng, Color.SEA_GREEN))
	mm.mesh = m
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.4), Vector3(0.4, -0.5, 0.5)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = pm
	vp.add_child(mmi)
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.use_custom_data = true
	MMC.prep(fm)
	var fmesh := ArrayMesh.new()
	fmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _fish(rng, Color.SLATE_GRAY, Color.WHITE, Color.GOLD, 1.5, true))
	fm.mesh = fmesh
	fm.instance_count = 1
	fm.set_instance_transform(0, Transform3D.IDENTITY)
	fm.set_instance_custom_data(0, Color(0.5, 0.5, 0.5, 0.3))
	MMC.white(fm)
	var fmi := MultiMeshInstance3D.new()
	fmi.multimesh = fm
	fmi.material_override = life_material(0, 0.4, 0.2)
	fmi.position = Vector3(-0.4, 0.3, 0.5)
	vp.add_child(fmi)
	for kind in [1, 2, 4, 5]:   # (a ray, an eel, a turtle, a shark: the same shader, as plain meshes)
		var mi := MeshInstance3D.new()
		mi.mesh = fmesh
		mi.material_override = life_material(kind, 1.0, 0.0)
		mi.position = Vector3(-0.4 + kind * 0.3, -0.3, 0.5)
		mi.scale = Vector3.ONE * 0.4
		vp.add_child(mi)
