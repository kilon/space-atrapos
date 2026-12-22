## What disturbs a world's waters: rings spreading from whoever wades, swims, lands in them or is shot into them, the
## ruffled, foaming patch a hovering ship's thrusters blow, and what floats (loot) riding the waves. CosmosWaters adds
## one; the rings are drawn by water_surface.gdshader (`touch_a`: planet-local place, when; `touch_b`: how strong, how wide
## a source) - no meshes of their own.
extends Node

const N := 16            # rings kept at once (the shader's array)
const LIFE := 5.0        # s: a ring's life
const REACH := 90.0      # m round the camera: whose rings are made
const EVERY := 0.28      # s between looks at who's in the water
const WASH := 45.0       # m over the water: a ship's thrusters reach it
const TOUCH_PATH := "Touch"

var _a := PackedVector4Array()
var _b := PackedVector4Array()
var _i := 0
var _t := 0.0
var _was := {}           # instance id -> planet-local place at the last look
var _loot_t := 0.0
var _afloat: Array = []  # [node, planet-local direction, radius at rest]


func _init() -> void:
	_a.resize(N)
	_b.resize(N)
	for k in N:
		_a[k] = Vector4(0, 0, 0, -1e4)


## A ring from global `at` (on or by the water), `k` how strong (1 a swimmer's stroke, 3 a body falling in), `r` m across.
static func at(pl: Node, p: Vector3, k := 1.0, r := 0.3) -> void:
	if pl == null:
		return
	var w: Node = pl.get_node_or_null("Waters/" + TOUCH_PATH)
	if w:
		w.call("ring", pl.to_local(p), k, r)


func ring(local: Vector3, k: float, r: float) -> void:
	_a[_i] = Vector4(local.x, local.y, local.z, CosmosWaters.clock)
	_b[_i] = Vector4(k, r, 0.0, 0.0)
	_i = (_i + 1) % N


func _process(delta: float) -> void:
	var ws := get_parent() as CosmosWaters
	var pl := ws.planet
	var cam := get_viewport().get_camera_3d()
	if cam == null or pl.shape.sea != 1:
		return
	var eye := pl.to_local(cam.global_position)
	if eye.length() > pl.radius + 600.0 + pl.shape.amp:
		return
	_t -= delta
	if _t <= 0.0:
		_t = EVERY
		_look(pl, eye)
	_float(pl, eye, delta)
	var live := 0
	for k in N:
		if CosmosWaters.clock - _a[k].w < LIFE and CosmosWaters.clock >= _a[k].w:
			live = N
	for m: ShaderMaterial in [ws.near_mat, ws.lake_mat, ws.river_mat]:
		if m == null:
			continue
		m.set_shader_parameter("touch_n", live)
		if live > 0:
			m.set_shader_parameter("touch_a", _a)
			m.set_shader_parameter("touch_b", _b)


## Who's in the water near, and moved since the last look.
func _look(pl: CosmosPlanet, eye: Vector3) -> void:
	var c: Node = pl.get("cosmos")
	if c == null:
		c = get_tree().current_scene
	if c == null or c.get("walker") == null:
		return
	var who: Array = [c.walker]
	who.append_array(c.get("creatures") if c.get("creatures") is Array else [])
	who.append_array(c.get("npcs") if c.get("npcs") is Array else [])
	var seen := {}
	for b in who:
		if not is_instance_valid(b) or not (b as Node3D).is_inside_tree() or b.get("deck") != null:
			continue
		var p := pl.to_local((b as Node3D).global_position)
		if p.distance_squared_to(eye) > REACH * REACH:
			continue
		var d := p.normalized()
		var wl := pl.shape.water_level(d)
		var up := p.length() - pl.radius - wl
		if wl == -INF or up > 0.25 or up < -2.2:
			continue
		var id: int = b.get_instance_id()
		seen[id] = p
		if not _was.has(id):
			ring(d * (pl.radius + wl), 2.2, 0.5)   # (just in: a bigger one)
			continue
		var sp: float = (p - (_was[id] as Vector3)).length() / EVERY
		if sp > 0.35:
			ring(d * (pl.radius + wl), clampf(sp * 0.4, 0.3, 1.6), 0.3)
	_was = seen
	# (a ship low over the water: its thrusters' wash)
	var s: Node3D = c.get("ship")
	if s != null and is_instance_valid(s) and s.visible:
		var p := pl.to_local(s.global_position)
		var d := p.normalized()
		var wl := pl.shape.water_level(d)
		var up := p.length() - pl.radius - wl
		if wl > -INF and up > 0.0 and up < WASH and p.distance_to(eye) < 260.0 and str(s.get("state")) != "landed":
			var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
			for k in 2:
				ring((p + side.rotated(d, randf() * TAU) * randf_range(1.0, 7.0)).normalized() * (pl.radius + wl), 2.6 * (1.0 - up / WASH), 3.0)


## Loot on the water: up and down with the waves, turning a little.
func _float(pl: CosmosPlanet, eye: Vector3, delta: float) -> void:
	_loot_t -= delta
	if _loot_t <= 0.0:
		_loot_t = 0.5
		_afloat.clear()
		for n: Node in pl.get_children():
			if n is Node3D and str(n.name).begins_with("Loot"):
				var p: Vector3 = (n as Node3D).position
				if p.distance_squared_to(eye) > REACH * REACH:
					continue
				var d := p.normalized()
				var wl := pl.shape.water_level(d)
				if wl > -INF and pl.shape.height(d) < wl - 0.3 and absf(p.length() - pl.radius - wl) < 1.6:
					_afloat.append([n, d, pl.radius + wl, wl == 0.0])
	for f: Array in _afloat:
		if not is_instance_valid(f[0]):
			continue
		var n: Node3D = f[0]
		if n.position.normalized().distance_to(f[1]) * pl.radius > 0.4:
			continue   # (flying to you)
		var h := CosmosWaters.wave_height((f[1] as Vector3) * pl.radius) if f[3] else 0.0
		n.position = (f[1] as Vector3) * (float(f[2]) + h - 0.06)
