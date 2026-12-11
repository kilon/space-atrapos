class_name CosmosSkyWhale
extends Node3D
## A sky whale: one of the great animals that swim a gas giant's clear layer in pods (GasGiants.pods_of) -
## 100 to 400 m long, slow, trailing tentacles that pulse with light. One mesh and one draw (SkyWhaleLook:
## the pod's shared mesh, made on a worker, scaled to this one's length; sky_whale.gdshader moves and lights
## it). A child of its giant: its place the pod's own at the galaxy's time (GasGiants.whale_at - nothing
## saved: load a game and they are where they would have been), turned with the giant.
## Peaceful: fired on, the pod flees - away from you and down into the cloud - but its bull (the first of the
## pod, the longest) turns and rams; left alone they come back to their way. Solid: your ship is pushed out
## of it (overlap), the camera stops at it (cam_hit), bolts strike it (bolt_hit). It sings (CosmosGas plays it).

const FLEE_TIME := 28.0         # s: a frightened whale keeps away this long
const CLIPS := preload("res://scripts/world/life/creature_clips.gd")   # (the clips saved in the Animation editor: sweep and pace)
const FLEE_SPEED := 46.0        # m/s
const RAM_SPEED := 62.0         # m/s: a bull charging
const RAM_TIME := 40.0
const RAM_DAMAGE := 60.0
const RETURN := 0.035           # a second: how fast it drifts back to its way, calm again
const STRAY := 2600.0           # m: no further from its way than this

var cosmos: Node
var planet: CosmosPlanet
var pod := {}
var index := 0
var key := ""                   # (CosmosGas's: "<pod id>:<i>")
var label := "Sky whale"
var species := 0
var length := 200.0
var reach := 60.0               # (the HUD: its rough size)
var bull := false
var hull := 2000.0
var max_hull := 2000.0
var shield := 0.0               # (the target view reads both)
var max_shield := 0.0
var dead := false
var hostile := false
var velocity := Vector3.ZERO    # (the world's: a shot's lead)
var mood := "calm"              # calm / flee / ram
var built := false
var _mood_t := 0.0
var _off := Vector3.ZERO        # (the giant's frame: how far off its way it has gone)
var _vel_off := Vector3.ZERO    # (how its fleeing or charging moves it, the giant's frame, m/s)
var _mat: ShaderMaterial
var _mesh_job: Dictionary       # (the pod's shared build: CosmosGas.whale_mesh)
var _spheres: Array = []        # [centre, radius] in lengths
var _flash := 0.0
var _sing := 0.0
var _wave := 1.0
var _ram_cd := 0.0
var _last := Vector3.INF
var _q := Quaternion.IDENTITY


func setup(c: Node, pl: CosmosPlanet, p: Dictionary, i: int, job: Dictionary) -> void:
	cosmos = c
	planet = pl
	pod = p
	index = i
	key = "%s:%d" % [str(p["id"]), i]
	species = int(p["species"])
	bull = i == 0
	length = GasGiants.whale_length(p, i)
	reach = length * 0.3
	max_hull = length * (14.0 if bull else 9.0)
	hull = max_hull
	label = "%s%s - the %s pod" % [str(GasGiants.SPECIES[species][0]), " bull" if bull else "", str(p.get("name", ""))]
	name = "Whale_%s_%d" % [str(p.get("name", "pod")), i]
	_mesh_job = job
	add_to_group("cam_solid")
	set_meta("cam_reach", length)
	_place(Galaxy.time, 0.0)


## Its mesh in, once the pod's build is done (a worker's).
func poll() -> void:
	if built or not _mesh_job.has("mesh"):
		return
	var d: Dictionary = _mesh_job["data"]
	_mat = SkyWhaleLook.material(d)
	_mat.set_shader_parameter("beat", float(hash(key) % 1000) * 0.37)
	_mat.set_shader_parameter("speed", clampf(260.0 / length, 0.7, 1.6))   # (the bigger, the slower its beat)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = _mesh_job["mesh"]
	mi.material_override = _mat
	mi.scale = Vector3.ONE * length
	mi.extra_cull_margin = length * 0.12   # (it sways out of its box)
	mi.visibility_range_end = CosmosGas.WHALE_FAR
	add_child(mi)
	_spheres = d["spheres"]
	built = true


## Where it is at galaxy time `t`: on the pod's way, and as far off it as it has fled or charged.
func _place(t: float, delta: float) -> void:
	var R := planet.radius
	var p := GasGiants.whale_at(R, pod, index, t) + _off
	var ahead := GasGiants.whale_at(R, pod, index, t + 3.0) + _off
	# (kept in the clear layer, whatever it does)
	var r := clampf(p.length(), R * (1.0 - GasGiants.WHALE_DEPTH.y - 0.015), R * (1.0 - GasGiants.DECK * 1.3))
	p = p.normalized() * r
	var up := p.normalized()
	var fwd := ahead - p
	if mood != "calm" and _vel_off.length() > 1.0:
		fwd = fwd.normalized() * 12.0 + _vel_off   # (fleeing, charging: its nose the way it goes)
	fwd = fwd - up * fwd.dot(up) * 0.6
	if fwd.length() < 0.001:
		fwd = up.cross(Vector3.RIGHT)
	var want := Basis.looking_at(fwd.normalized(), up).get_rotation_quaternion()
	_q = want if delta <= 0.0 else _q.slerp(want, 1.0 - exp(-delta * 0.9))
	transform = Transform3D(Basis(_q), p)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if dead or cosmos == null or not is_instance_valid(planet):
		return
	poll()
	_flash = maxf(0.0, _flash - delta)
	_sing = maxf(0.0, _sing - delta * 0.25)
	_ram_cd -= delta
	var ship: Node3D = cosmos.ship
	var want_v := Vector3.ZERO
	if mood != "calm":
		_mood_t -= delta
		var to: Vector3 = planet.to_local(ship.global_position) - position if ship else Vector3.ZERO
		if mood == "flee":
			var up := position.normalized()
			var away := (-to - up * (-to).dot(up)).normalized() if to.length() > 1.0 else Vector3.ZERO
			want_v = (away - up * 0.35).normalized() * FLEE_SPEED
		elif to.length() > 1.0:
			want_v = to.normalized() * RAM_SPEED
		if _mood_t <= 0.0 or ship == null or ship.state != "fly" or to.length() > 9000.0:
			mood = "calm"
			hostile = false
	_vel_off = _vel_off.move_toward(want_v, 22.0 * delta)
	_off += _vel_off * delta
	if mood == "calm":
		_off *= exp(-delta * RETURN)
	if _off.length() > STRAY:
		_off = _off.normalized() * STRAY
	_wave = move_toward(_wave, 1.0 if mood == "calm" else 1.7, delta * 0.5)
	_place(Galaxy.time, delta)
	if _last != Vector3.INF and delta > 0.0:
		velocity = (global_position - _last) / delta
	_last = global_position
	# Solid: your ship pushed out of it - a charging bull rams it.
	if built and ship and ship.state == "fly":
		var hit := push_of(ship.global_position, float(ship.call("hull_r")) * 0.7)
		if hit != Vector3.ZERO:
			ship.global_position += hit
			var n := hit.normalized()
			var vn: float = ship.velocity.dot(n)
			if vn < 0.0:
				if vn < -60.0:
					ship.hurt(-vn * 0.3, global_position)   # (flown into it)
				ship.velocity -= n * vn
			if mood == "ram" and _ram_cd <= 0.0:
				_ram_cd = 2.5
				ship.hurt(RAM_DAMAGE * length / 300.0, global_position)
				ship.velocity += n * 140.0
				_mood_t = minf(_mood_t, 6.0)   # (its blow struck: it turns away soon)
	if _mat:
		var g: Object = cosmos.gas
		_mat.set_shader_parameter("dark", float(g.darkness) if g else 0.0)
		_mat.set_shader_parameter("flash", _flash)
		_mat.set_shader_parameter("sing", _sing)
		var clip := CLIPS.motion("sky_" + str(GasGiants.SPECIES[species][0]).to_lower().replace(" ", "_"))   # (the clips saved in the Animation editor)
		_mat.set_shader_parameter("wave", _wave * float(clip["amp"]))
		_mat.set_shader_parameter("speed", clampf(260.0 / length, 0.7, 1.6) * float(clip["speed"]))


## It sings (CosmosGas: the sound): its lights swell.
func sing() -> void:
	_sing = 1.0


## Fired on (or one of its pod was): it flees - a bull charges.
func alarm() -> void:
	mood = "ram" if bull else "flee"
	hostile = bull
	_mood_t = RAM_TIME if bull else FLEE_TIME


func hurt(dmg: float, _from: Variant = null) -> void:
	if dead:
		return
	_flash = 0.4
	hull -= dmg
	if cosmos and cosmos.gas:
		cosmos.gas.whale_hurt(self)
	if hull <= 0.0:
		dead = true
		if cosmos and cosmos.gas:
			cosmos.gas.whale_died(self)
		CosmosBoom.at(cosmos, global_position, length * 0.2)
		queue_free()


func up() -> Vector3:
	return global_basis.y


## A bolt's segment a -> a + dir * L: does it meet the body? (CosmosBolt)
func bolt_hit(a: Vector3, dir: Vector3, L: float) -> bool:
	if not built or global_position.distance_to(a) > length + L:
		return false
	for s in _spheres:
		var c: Vector3 = to_global((s[0] as Vector3) * length)
		var t := clampf((c - a).dot(dir), 0.0, L)
		if (a + dir * t).distance_to(c) < float(s[1]) * length:
			return true
	return false


## How far to move a ball (at `p`, radius `r`, the world's) to get it out of the body (zero: clear of it).
func push_of(p: Vector3, r: float) -> Vector3:
	if global_position.distance_to(p) > length * 0.6 + r:
		return Vector3.ZERO
	var best := 0.0
	var out := Vector3.ZERO
	for s in _spheres:
		var c: Vector3 = to_global((s[0] as Vector3) * length)
		var d := p - c
		var o := float(s[1]) * length + r - d.length()
		if o > best and d.length() > 0.01:
			best = o
			out = d.normalized() * o
	return out


## The camera's line from `o` along `dir`: where it first meets the body (or INF) - Cosmos.camera_clear.
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var best := INF
	if not built or global_position.distance_to(o) > length * 0.6 + limit:
		return best
	for s in _spheres:
		var c: Vector3 = to_global((s[0] as Vector3) * length)
		var r := float(s[1]) * length
		var oc := o - c
		var b := oc.dot(dir)
		var disc := b * b - (oc.dot(oc) - r * r)
		if disc <= 0.0:
			continue
		var t := -b - sqrt(disc)
		if t > 0.0 and t < limit:
			best = minf(best, t)
	return best
