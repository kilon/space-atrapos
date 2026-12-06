class_name CosmosGas
extends Node
## The gas giants as places (the 3D game; Cosmos.gas): a gas giant has no ground - your ship dives into its
## air. Near one (`planet`) this draws its air round you (GasSkyLook: a volume just over its cloud tops, the
## banded ball hidden under a mist as you sink through them), tells Cosmos how the light falls off with the
## depth (sun_k, sun_tint, ambient - cw_frame), crushes your ship below its rated depth (GasGiants.crush_dps:
## shields first, then the hull - CosmosShip.burn; the warnings, the hull's creaks, the alarm), throws it about
## in the wind, strikes lightning (GasLightningLook: bolts down through the layers and crawling sideways under
## the deck, lighting the clouds round them kilometres off; now and then one strikes your ship from any side -
## its shields take a little, never the hull), brings the sky whales near you in (CosmosSkyWhale: pods at
## GasGiants.whale_at - made as you come within WHALE_NEAR, their meshes on a worker, let go beyond WHALE_FAR)
## and sings their songs; in its night, now and then Arachne's shadow behind a stroke (CosmosArachne); the HUD's depth and pressure (draw_hud); a save made in the air (save_into, place_saved).

const TICK := 0.4               # s: who's near looked at again this often
const WHALE_NEAR := 5000.0      # m: a whale nearer than this is made
const WHALE_FAR := 6500.0       # m: ... further than this, let go
const SEEN := 3000.0            # m: a whale this near is met (the Encyclopedia)
const WHALE_LOOKS := 3          # meshes a kind (the pods' seeds share them)
const GUST := Vector2(1.2, 9.0) # m/s2: the wind's push on your ship at the tops, in the deep
const CALM_NEAR := 1500.0       # m: no wind this near a floating base (its lee: docking)
const BOLT_EVERY := Vector2(4.5, 1.1)   # s between lightning strokes: at the tops, in the deep
const FLASH_GLARE := 0.5                 # how much a stroke's flash lights the air and clouds round you (the screen's flash; the bolts as bright)
const STRIKE_EVERY := Vector2(32.0, 9.0) # s between strokes on your ship: just under the tops, in the cloud sea
const STRIKE_DAMAGE := Vector2(3.0, 7.0) # shield points a stroke on your ship takes (never the hull)
const STRIKE_FROM := Vector2(220.0, 650.0) # m: where it comes from, any side
const BOLT_LIFE := 0.9          # s a stroke is seen
const BOLT_LEADER := 0.07       # s its leader takes to reach its end
const BOLTS_MAX := 8            # strokes seen at once, at most (their nodes kept and reused)
const BOLT_LOOKS := 4           # shapes a kind (made once, on a worker)
const CRAWLER_SHARE := 0.4      # of the strokes: crawlers, running sideways under the deck
const SOUND_SPEED := 900.0      # m/s: a stroke's thunder comes this fast (and never later than 5 s)
const SONG_EVERY := Vector2(14.0, 34.0) # s between the whales' songs
const SONG_REACH := 7000.0      # m: heard this far

var cosmos: Node
var planet: CosmosPlanet = null # the giant whose air you're at (within GasSkyLook.SHOW of its tops), or null
var depth := 0.0                # m under its cloud tops: your ship (on foot at a base: you) - negative over them
var cam_depth := 0.0            # ... the camera
var inside := 0.0               # 0 over the tops .. 1 under their deck (the camera): how much of its light is the air's
var sun_k := 1.0                # the sun's strength here (x its own)
var sun_tint := Color.WHITE     # ... its colour
var ambient := Color.BLACK      # the light in the shade here
var darkness := 0.0             # 0 by day at the tops .. 1 in the deep, at night (the whales' lights)
var dps := 0.0                  # the pressure's damage a second on your ship now
var rate := 1.0                 # your ship's rating (GasGiants.rating)
var state := "above"            # above / safe / strain / critical
var whales: Array = []          # the sky whales out (CosmosSkyWhale)
var pods: Array = []            # the giant's pods (GasGiants.pods_of)

var _air: MeshInstance3D        # the volume, a child of the giant
var _air_of: CosmosPlanet
var _mat: ShaderMaterial
var _tick := 0.0
var _dead := {}                 # whale keys slain this visit (not saved: the pods are whole again another day)
var _spawned := {}              # key -> CosmosSkyWhale
var _creak_t := 3.0
var _alarm_t := 0.0
var _bolt_t := 5.0
var _flashes: Array = []        # [where (radii, the giant's frame), age s, power]: the strokes lighting the clouds
var _bolts: Array = []          # {node, age, power, ship} - the strokes seen now (ship: ending on your ship)
var _bolt_pool: Array = []      # their nodes, kept for the next
var _strike_t := 12.0
var _thunder: Array = []        # [s to go, volume db]
var _song_t := 8.0
var _wind_snd: AudioStreamPlayer
var _deep_snd: AudioStreamPlayer
var _gust_t := 0.0
var _rng := RandomNumberGenerator.new()
var _alarmed_pod := ""

var _arachne: CosmosArachne     # Arachne, in its night (made when first wanted: arachne())
static var _meshes := {}        # kind * 8 + look -> {task, out} then {mesh, data}: the whales' meshes, shared
static var _bolt_shapes := {}   # kind -> [ArrayMesh...]: the lightning's shapes, shared
static var _bolt_job := {}      # {task, out} while a worker makes them


func _ready() -> void:
	_rng.seed = hash("gas") + int(Time.get_ticks_usec())
	process_priority = 5


func _exit_tree() -> void:
	if _arachne:
		_arachne.drop()
	if _bolt_job.has("task"):
		Jobs.drop(int(_bolt_job["task"]))
		_bolt_job = {}
	for k in _meshes.keys():
		var j: Dictionary = _meshes[k]
		if j.has("task"):   # (still being made: let go - made again when next wanted)
			Jobs.drop(int(j["task"]))
			_meshes.erase(k)


## The gas giant whose air point `p` (the world's) is at, or null: within `over` x its radius of its tops.
func giant_at(p: Vector3, over := GasSkyLook.SHOW) -> CosmosPlanet:
	if cosmos == null:
		return null
	for pl: CosmosPlanet in cosmos.planets:
		if is_instance_valid(pl) and pl.shape != null and pl.shape.kind == "gas" \
				and p.distance_to(pl.global_position) < pl.radius * (1.0 + over):
			return pl
	return null


## How deep (m under giant `pl`'s cloud tops) point `p` is.
static func depth_at(pl: CosmosPlanet, p: Vector3) -> float:
	return pl.radius - p.distance_to(pl.global_position)


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	if cosmos == null or cosmos.get("cam") == null or cosmos.ship == null:
		return
	_meshes_in()
	var cam: Camera3D = cosmos.cam
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK
		var pl := giant_at(cam.global_position)
		if pl != planet:
			_leave()
			planet = pl
			if pl:
				_enter(pl)
		if planet:
			_whales_tick()
	if planet == null or not is_instance_valid(planet):
		planet = null
		inside = 0.0
		depth = -1.0
		cam_depth = -1.0
		dps = 0.0
		state = "above"
		darkness = 0.0
		_sounds(delta, 0.0, 0.0)
		return
	var R := planet.radius
	var ship: CosmosShip = cosmos.ship
	var flying: bool = ship.state == "fly" and not cosmos.ship_elsewhere and cosmos.walker == null
	cam_depth = depth_at(planet, cam.global_position)
	depth = depth_at(planet, ship.global_position if cosmos.walker == null else cosmos.walker.global_position)
	var k := cam_depth / R
	var up := (cam.global_position - planet.global_position).normalized()
	var day := smoothstep(-0.12, 0.12, up.dot(planet.sun_dir))
	inside = GasSkyLook.inside(k)
	sun_k = GasSkyLook.sun_k(k, day)
	sun_tint = GasSkyLook.sun_tint(k)
	ambient = GasSkyLook.ambient(_tint(), k, day)
	darkness = clampf(inside * (1.0 - day * exp(-maxf(k, 0.0) * GasSkyLook.SUN_FALL)), 0.0, 1.0)
	# The air round you: the volume's light and mist; the banded ball gone under the mist.
	var fl := _flash_light(delta, planet.to_local(cam.global_position) / R)
	ambient += Color(0.5, 0.56, 0.7) * fl
	if _mat:
		_mat.set_shader_parameter("sun_local", planet.sun_local)
		_mat.set_shader_parameter("veil", GasSkyLook.veil(-k))
		_mat.set_shader_parameter("flashes", _flash_vecs())
	var shown := GasSkyLook.body_shown(-k)
	for part in ["Body", "Atmosphere", "Rings"]:
		var n := planet.get_node_or_null(part) as Node3D
		var want := shown if part != "Rings" else k < GasGiants.DECK   # (its rings: till you're under the tops' deck)
		if n and n.visible != want:
			n.visible = want
	# The pressure on your ship.
	rate = GasGiants.rating(ship.max_hull, ship.max_shield)
	dps = GasGiants.crush_dps(R, depth, rate) if flying else 0.0
	var was := state
	state = GasGiants.state(R, depth, rate) if flying else ("above" if depth < 0.0 else "safe")
	if flying:
		if dps > 0.0:
			ship.burn(dps * delta)
		if state != was:
			_warn(was)
		_strain(delta)
		_wind(ship, delta, depth / R)
	_lightning(delta, k)
	arachne().tick(delta, k)
	_songs(delta)
	_sounds(delta, inside, depth / R)


## Arachne in this giant's night (CosmosArachne) - made the first time it's asked for.
func arachne() -> CosmosArachne:
	if _arachne == null:
		_arachne = CosmosArachne.new(self)
	return _arachne


## The giant's own tint: its bands' middle colour (the light in its shade).
func _tint() -> Color:
	var L: Dictionary = planet.shape.look
	var a: Color = L.get("gas_a", Color(0.8, 0.7, 0.6))
	var b: Color = L.get("gas_b", Color(0.6, 0.5, 0.4))
	return a.lerp(b, 0.5)


func _enter(pl: CosmosPlanet) -> void:
	pods = GasGiants.pods_of(pl.rec)
	_dead = {}
	if _air_of != pl or not is_instance_valid(_air):
		_air = MeshInstance3D.new()
		_air.name = "GasAir"
		_air.mesh = CosmosPlanet.unit_sphere(64, 32)
		_air.scale = Vector3.ONE * pl.radius * (1.0 + GasGiants.HAZE)
		_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mat = GasSkyLook.material(pl.shape.look, pl.radius, cosmos.noise)
		_air.material_override = _mat
		pl.add_child(_air)
		_air_of = pl
	_air.visible = true


func _leave() -> void:
	if is_instance_valid(_air):
		_air.visible = false
	if planet and is_instance_valid(planet):
		for part in ["Body", "Atmosphere", "Rings"]:
			var n := planet.get_node_or_null(part) as Node3D
			if n:
				n.visible = true
	for w in whales:
		if is_instance_valid(w):
			w.queue_free()
	whales.clear()
	_spawned.clear()
	pods = []
	_thunder.clear()
	_flashes.clear()
	if _arachne:
		_arachne.leave()
	for b in _bolts:
		_bolt_pool.append(b["node"])
		(b["node"] as Node3D).visible = false
	_bolts.clear()
	for n in _bolt_pool:   # (they hang on that giant: let go with it)
		if is_instance_valid(n):
			n.queue_free()
	_bolt_pool.clear()


# --- The pressure: warnings, the hull's creaks, the alarm ----------------------------------------

func _warn(was: String) -> void:
	var hud: Node = cosmos.hud
	if hud == null:
		return
	if state == "strain" and was != "critical":
		hud.flash("Pressure over the hull's rating - climb", 4.0)
		Sfx.play("gas/creak", -4.0)
	elif state == "critical":
		hud.flash("CRUSH DEPTH - the hull is failing", 4.0)
		Sfx.play("gas/alarm", -6.0)
		_alarm_t = 1.4
	elif state == "safe" and was in ["strain", "critical"]:
		hud.flash("Pressure within the hull's rating", 3.0)


func _strain(delta: float) -> void:
	if dps <= 0.0:
		return
	_creak_t -= delta
	if _creak_t <= 0.0:   # (the hull creaks: the more often the harder it's pressed)
		_creak_t = lerpf(4.5, 0.9, clampf(dps / GasGiants.CRITICAL_DPS, 0.0, 1.0)) * _rng.randf_range(0.7, 1.3)
		Sfx.play("gas/creak", lerpf(-12.0, -2.0, clampf(dps / GasGiants.CRITICAL_DPS, 0.0, 1.0)), 0.12)
		if cosmos.cam and cosmos.cam.has_method("shake"):
			cosmos.cam.shake(clampf(dps / 40.0, 0.05, 0.5))
	if state == "critical":
		_alarm_t -= delta
		if _alarm_t <= 0.0:
			_alarm_t = 1.4
			Sfx.play("gas/alarm", -8.0, 0.0)


## The wind throws your ship about: a little at the tops, hard in the deep - none in a floating base's lee.
func _wind(ship: CosmosShip, delta: float, k: float) -> void:
	if k < -GasGiants.HAZE * 0.3:
		return
	var calm := 1.0
	for f in cosmos._floating:
		var b: Node3D = f[0]
		if is_instance_valid(b) and f[1] == planet:
			calm = minf(calm, smoothstep(b.reach + 200.0, b.reach + CALM_NEAR, ship.global_position.distance_to(b.global_position)))
	_gust_t += delta
	var t := _gust_t
	var g := Vector3(sin(t * 0.9) + sin(t * 2.3 + 1.7), sin(t * 1.3 + 0.4) + sin(t * 3.1), sin(t * 0.7 + 2.2) + sin(t * 2.7 + 0.9)) * 0.5
	var force := lerpf(GUST.x, GUST.y, smoothstep(GasGiants.DECK, GasGiants.SEA * 1.3, k)) * smoothstep(-GasGiants.HAZE * 0.3, GasGiants.DECK * 0.5, k)
	ship.velocity += g * force * calm * delta


# --- Lightning: strokes in the layers, crawlers under the deck, now and then one on your ship ---------------

func _lightning(delta: float, k: float) -> void:
	for i in range(_thunder.size() - 1, -1, -1):
		_thunder[i][0] -= delta
		if _thunder[i][0] <= 0.0:
			Sfx.play("gas/thunder", float(_thunder[i][1]), 0.15)
			_thunder.remove_at(i)
	_bolts_tick(delta)
	if k < -0.012:
		return
	if not _shapes_ready():
		return
	var ship: CosmosShip = cosmos.ship
	if ship.state == "fly" and not cosmos.ship_elsewhere and cosmos.walker == null and depth > 0.0:
		_strike_t -= delta
		if _strike_t <= 0.0:
			_strike_t = lerpf(STRIKE_EVERY.x, STRIKE_EVERY.y, smoothstep(GasGiants.DECK, GasGiants.SEA, depth / planet.radius)) * _rng.randf_range(0.6, 1.4)
			strike_ship()
	_bolt_t -= delta
	if _bolt_t > 0.0:
		return
	_bolt_t = lerpf(BOLT_EVERY.x, BOLT_EVERY.y, smoothstep(0.0, GasGiants.SEA, k)) * _rng.randf_range(0.5, 1.5)
	if arachne().due(k):   # (this stroke behind Arachne: its shadow shown)
		arachne().show_now()
		return
	# (somewhere in the layers round you - ahead of the camera more often than not)
	var cam: Camera3D = cosmos.cam
	var R := planet.radius
	var lp := planet.to_local(cam.global_position)
	var up := lp.normalized()
	var look := planet.global_basis.inverse() * -cam.global_basis.z
	var flat := (look - up * look.dot(up)).normalized()
	if flat.length() < 0.5:
		flat = up.cross(Vector3.RIGHT).normalized()
	var side := flat.rotated(up, _rng.randf_range(-1.3, 1.3))
	var away := _rng.randf_range(0.05, 0.3) * R
	var crawler := _rng.randf() < CRAWLER_SHARE
	var kk: float
	if crawler:   # (under the deck, or the cloud sea's roof)
		kk = _rng.randf_range(GasGiants.DECK * 1.3, GasGiants.SAFE * 0.8) if _rng.randf() < 0.6 else _rng.randf_range(GasGiants.SAFE * 0.9, GasGiants.SEA)
	else:
		kk = maxf(_rng.randf_range(GasGiants.DECK * 2.0, GasGiants.SEA * 1.15), k + _rng.randf_range(-0.02, 0.03))
	var at_up := (up * lp.length() + side * away).normalized()
	var p := at_up * R * (1.0 - kk)
	var a: Vector3
	var b: Vector3
	if crawler:   # (sideways, along the layer)
		var dir := side.rotated(at_up, _rng.randf_range(-1.2, 1.2)).normalized()
		var L := _rng.randf_range(0.25, 0.7) * R
		a = p - dir * L * 0.5
		b = p + dir * L * 0.5 + at_up * _rng.randf_range(-0.02, 0.02) * R
	else:   # (down through the layers, a little slanted)
		var L := _rng.randf_range(0.08, 0.3) * R
		var tilt := at_up.rotated(side.cross(at_up).normalized(), _rng.randf_range(-0.35, 0.35))
		a = p + tilt * L * 0.5
		b = p - tilt * L * 0.5
	var d := p.distance_to(lp)
	var power := clampf(exp(-absf(kk - k) * R / 4000.0) * 1.6, 0.35, 1.0)
	_bolt("crawler" if crawler else "vertical", a, b, power, false, at_up)
	_flash((a + b) * 0.5 / R, power * (1.3 if crawler else 1.0))
	_thunder.append([clampf(d / SOUND_SPEED, 0.15, 5.0), clampf(-3.0 - d / 350.0, -28.0, -3.0)])


## A stroke on your ship, from any side: a short bolt ending on it, a flash, thunder at once, a jolt; its
## shields take STRIKE_DAMAGE - never the hull (none left: it passes through harmlessly).
func strike_ship() -> void:
	if planet == null or not _shapes_ready():
		return
	var ship: CosmosShip = cosmos.ship
	var sp := planet.to_local(ship.global_position)
	var from := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()   # (any side: over, under, round)
	var a := sp + from * _rng.randf_range(STRIKE_FROM.x, STRIKE_FROM.y)
	_bolt("strike", a, sp, 1.0, true, sp.normalized())
	_flash((a + sp) * 0.5 / planet.radius, 0.8)   # (its light along it: a glare right at the ship washed the view out)
	Sfx.play("gas/thunder", -1.0, 0.1)
	var dmg := shield_hit(ship.shield, _rng.randf_range(STRIKE_DAMAGE.x, STRIKE_DAMAGE.y))
	if dmg > 0.0:
		ship.hurt(dmg, ship.global_position + planet.global_basis * (a - sp))
	if cosmos.cam and cosmos.cam.has_method("shake"):
		cosmos.cam.shake(0.35)


## What a stroke of `dmg` takes from a ship with `shield` left: from the shields only.
static func shield_hit(shield: float, dmg: float) -> float:
	return clampf(dmg, 0.0, maxf(shield, 0.0))


func _flash(at: Vector3, power: float) -> void:
	_flashes.append([at, 0.0, power])
	if _flashes.size() > 3:
		_flashes.pop_front()


## The flashes' ages on; the light they throw on what's at `cam_r` (radii, the giant's frame) - the ships', the whales'.
func _flash_light(delta: float, cam_r: Vector3) -> float:
	var light := 0.0
	for i in range(_flashes.size() - 1, -1, -1):
		var f: Array = _flashes[i]
		f[1] = float(f[1]) + delta
		if float(f[1]) > BOLT_LIFE:
			_flashes.remove_at(i)
			continue
		var q := (f[0] as Vector3).distance_to(cam_r)
		light += _flash_w(f) * 0.12 * FLASH_GLARE * (1.0 / (1.0 + q * q * 60.0) + 0.22 * exp(-q / 0.3))
	return light


func _flash_w(f: Array) -> float:
	var t := float(f[1])
	return 4.0 * float(f[2]) * exp(-t * 5.0) * (0.55 + 0.45 * sin(t * 83.0)) + 3.0 * float(f[2]) * exp(-t * 30.0)


func _flash_vecs() -> PackedVector4Array:
	var out := PackedVector4Array()
	out.resize(3)
	for i in _flashes.size():
		var f: Array = _flashes[i]
		var p: Vector3 = f[0]
		out[i] = Vector4(p.x, p.y, p.z, _flash_w(f) * FLASH_GLARE)
	return out


## A bolt of `kind` seen from `a` to `b` (the giant's frame, m): a shape stretched between them. `flat_up`:
## a crawler lies flat across it.
func _bolt(kind: String, a: Vector3, b: Vector3, power: float, on_ship: bool, flat_up: Vector3) -> void:
	var shapes: Array = _bolt_shapes.get(kind, [])
	if shapes.is_empty():
		return
	var n: MeshInstance3D
	if not _bolt_pool.is_empty():
		n = _bolt_pool.pop_back()
	elif _bolts.size() < BOLTS_MAX:
		n = MeshInstance3D.new()
		n.name = "Lightning"
		n.material_override = _bolt_mat()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		planet.add_child(n)
	else:   # (the oldest makes way)
		var old: Dictionary = _bolts.pop_front()
		n = old["node"]
	n.mesh = shapes[_rng.randi() % shapes.size()]
	n.visible = true
	var bd := {"node": n, "age": 0.0, "power": power, "ship": on_ship, "a": a, "up": flat_up}
	_place(n, a, b, flat_up)
	_bolts.append(bd)
	_bolt_params(bd)


func _place(n: MeshInstance3D, a: Vector3, b: Vector3, flat_up: Vector3) -> void:
	var d := b - a
	var L := d.length()
	if L < 1.0:
		return
	var y := d / L
	var z := flat_up - y * flat_up.dot(y)   # (the shape's flat side: crawlers spread out along the layer)
	if z.length() < 0.1:
		z = y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD)
	z = z.normalized()
	var x := y.cross(z).normalized()
	n.transform = Transform3D(Basis(x * L, y * L, z * L), a)


func _bolts_tick(delta: float) -> void:
	for i in range(_bolts.size() - 1, -1, -1):
		var bd: Dictionary = _bolts[i]
		bd["age"] = float(bd["age"]) + delta
		var n: MeshInstance3D = bd["node"]
		if float(bd["age"]) > BOLT_LIFE or not is_instance_valid(n):
			if is_instance_valid(n):
				n.visible = false
				_bolt_pool.append(n)
			_bolts.remove_at(i)
			continue
		if bd["ship"] and planet and cosmos.ship:   # (it follows the ship it struck)
			_place(n, bd["a"], planet.to_local(cosmos.ship.global_position), bd["up"])
		_bolt_params(bd)


func _bolt_params(bd: Dictionary) -> void:
	var n: MeshInstance3D = bd["node"]
	var t := float(bd["age"])
	n.set_instance_shader_parameter("age", maxf(t - BOLT_LEADER, 0.0))
	n.set_instance_shader_parameter("reach", 1.6 * clampf(t / BOLT_LEADER, 0.0, 1.0))
	n.set_instance_shader_parameter("power", float(bd["power"]) * (0.35 if t < BOLT_LEADER else 1.0))


static var _bmat: ShaderMaterial
static func _bolt_mat() -> ShaderMaterial:
	if _bmat == null:
		_bmat = GasLightningLook.material()
	return _bmat


## The lightning's shapes: made on a worker the first time a giant's air is entered (BOLT_LOOKS a kind),
## their meshes on the main thread when done. True once they're in.
func _shapes_ready() -> bool:
	if not _bolt_shapes.is_empty():
		return true
	if _bolt_job.is_empty():
		var out: Array = []
		_bolt_job = {"out": out, "task": Jobs.add(func():
			for kind in GasLightningLook.KINDS:
				for i in BOLT_LOOKS:
					out.append([kind, GasLightningLook.build(i * 31 + 5, {"kind": kind})["arrays"]]), false, "gas lightning")}
		return false
	if not Jobs.done(int(_bolt_job["task"])):
		return false
	Jobs.wait(int(_bolt_job["task"]))
	for e in _bolt_job["out"]:
		if not _bolt_shapes.has(e[0]):
			_bolt_shapes[e[0]] = []
		(_bolt_shapes[e[0]] as Array).append(GasLightningLook.mesh_of(e[1]))
	_bolt_job = {}
	return true


# --- The sky whales ------------------------------------------------------------------------------

## A whale kind's mesh (one of WHALE_LOOKS a kind, by the pod's seed): the shared build - {task, out} while a
## worker makes it, then {mesh, data} (CosmosSkyWhale.poll).
static func whale_mesh(species: int, seed: int) -> Dictionary:
	var look := absi(seed) % WHALE_LOOKS
	var mk := species * 8 + look
	if not _meshes.has(mk):
		var out: Array = []
		var job := {"out": out}
		job["task"] = Jobs.add(func(): out.append(SkyWhaleLook.build(1000 + look * 37 + species, {"species": species})), false, "sky whale")
		_meshes[mk] = job
	return _meshes[mk]


## The meshes the workers have made: in (the main thread's: one a frame).
static func _meshes_in() -> void:
	for mk in _meshes:
		var j: Dictionary = _meshes[mk]
		if j.has("task") and Jobs.done(int(j["task"])):
			Jobs.wait(int(j["task"]))
			j.erase("task")
			var out: Array = j["out"]
			if not out.is_empty():
				j["data"] = out[0]
				j["mesh"] = SkyWhaleLook.mesh_of(out[0]["arrays"])
			return


## Every whale's mesh waited for (tests, pictures).
func settle_whales() -> void:
	for mk in _meshes:
		var j: Dictionary = _meshes[mk]
		if j.has("task"):
			Jobs.wait(int(j["task"]))
			j.erase("task")
			var out: Array = j["out"]
			if not out.is_empty():
				j["data"] = out[0]
				j["mesh"] = SkyWhaleLook.mesh_of(out[0]["arrays"])
	for w in whales:
		if is_instance_valid(w):
			w.poll()


## Who's near: a whale within WHALE_NEAR made (one a look), one beyond WHALE_FAR let go.
func _whales_tick() -> void:
	if planet == null or not is_instance_valid(planet):
		return
	var R := planet.radius
	var at := planet.to_local(cosmos.cam.global_position)
	var t: float = Galaxy.time
	var made := false
	for pod: Dictionary in pods:
		for i in int(pod["n"]):
			var key := "%s:%d" % [str(pod["id"]), i]
			if _dead.has(key):
				continue
			var w: CosmosSkyWhale = _spawned.get(key)
			if w != null and not is_instance_valid(w):
				_spawned.erase(key)
				w = null
			if w == null:
				if made or GasGiants.whale_at(R, pod, i, t).distance_to(at) > WHALE_NEAR:
					continue
				w = CosmosSkyWhale.new()
				w.setup(cosmos, planet, pod, i, whale_mesh(int(pod["species"]), int(pod["seed"])))
				planet.add_child(w)
				whales.append(w)
				_spawned[key] = w
				made = true
			elif w.position.distance_to(at) < SEEN and CosmosGame.data and Discovery.mark(get_tree(), "creature:sky_whale:%d" % w.species):
				if cosmos.hud:   # (a kind met for the first time: in the Encyclopedia now)
					cosmos.hud.flash("New in the Encyclopedia: %s" % str(GasGiants.SPECIES[w.species][0]), 3.5)
			elif w.position.distance_to(at) > WHALE_FAR and w.mood == "calm":
				whales.erase(w)
				_spawned.erase(key)
				if cosmos.target == w:
					cosmos.target = null
				w.queue_free()


## One of a pod fired on: all of it flees - its bull turns on you.
func whale_hurt(w: CosmosSkyWhale) -> void:
	var id := str(w.pod.get("id", ""))
	var calm := false
	for x: CosmosSkyWhale in whales:
		if is_instance_valid(x) and not x.dead and str(x.pod.get("id", "")) == id:
			calm = calm or x.mood == "calm"
			x.alarm()
	if calm and cosmos.hud:
		var bull := false
		for x: CosmosSkyWhale in whales:
			bull = bull or (is_instance_valid(x) and not x.dead and x.bull and str(x.pod.get("id", "")) == id)
		cosmos.hud.flash("The %s pod scatters%s" % [str(w.pod.get("name", "")), " - its bull turns on you" if bull else ""], 4.0)
		Sfx.play("gas/whale", -2.0, 0.2)


func whale_died(w: CosmosSkyWhale) -> void:
	_dead[w.key] = true
	whales.erase(w)
	_spawned.erase(w.key)
	if cosmos.target == w:
		cosmos.target = null
	if cosmos.hud:
		cosmos.hud.flash("%s slain" % w.label.get_slice(" - ", 0), 4.0)


## Their songs: now and then one near you calls - its lights swell (CosmosSkyWhale.sing).
func _songs(delta: float) -> void:
	_song_t -= delta
	if _song_t > 0.0:
		return
	_song_t = _rng.randf_range(SONG_EVERY.x, SONG_EVERY.y)
	var near: Array = []
	var at: Vector3 = cosmos.cam.global_position
	for w: CosmosSkyWhale in whales:
		if is_instance_valid(w) and not w.dead and w.built and w.global_position.distance_to(at) < SONG_REACH:
			near.append(w)
	if near.is_empty():
		return
	var w: CosmosSkyWhale = near[_rng.randi() % near.size()]
	w.sing()
	var d := w.global_position.distance_to(at)
	var p := Sfx.play("gas/whale", lerpf(-2.0, -22.0, clampf(d / SONG_REACH, 0.0, 1.0)), 0.0)
	if p:
		p.pitch_scale = clampf(230.0 / w.length, 0.62, 1.5)   # (the bigger, the deeper its voice)
	_song_t = minf(_song_t, 22.0) if near.size() > 2 else _song_t


# --- Sound -----------------------------------------------------------------------------------------

func _sounds(delta: float, air: float, k: float) -> void:
	var ship: CosmosShip = cosmos.ship
	var speed := ship.velocity.length() if ship else 0.0
	var aboard: bool = cosmos.docked or (cosmos.walker != null)
	var wind := -80.0
	var deep := -80.0
	if air > 0.01 and not aboard:
		wind = lerpf(-30.0, -9.0, clampf(air * (0.35 + 0.65 * speed / CosmosShip.MAX_SPEED + smoothstep(GasGiants.DECK, GasGiants.SEA, k)), 0.0, 1.0))
		deep = lerpf(-40.0, -6.0, smoothstep(GasGiants.SAFE * 0.6, GasGiants.SEA * 1.4, k)) if k > GasGiants.SAFE * 0.6 else -80.0
	_wind_snd = _loop(_wind_snd, "gas/wind", wind, delta)
	_deep_snd = _loop(_deep_snd, "gas/deep", deep, delta)


func _loop(p: AudioStreamPlayer, key: String, want: float, delta: float) -> AudioStreamPlayer:
	if p == null:
		if want <= -55.0:
			return null
		var takes: Array = Sfx.takes(key)
		if takes.is_empty():
			return null
		var st: AudioStream = takes[0]
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			st.loop = true
		p = AudioStreamPlayer.new()
		p.stream = st
		p.bus = Sfx.BUS
		p.volume_db = -50.0
		add_child(p)
		p.play()
	p.volume_db = move_toward(p.volume_db, want, delta * 20.0)
	if p.volume_db <= -55.0 and want <= -55.0:
		p.queue_free()
		return null
	return p


# --- The HUD ---------------------------------------------------------------------------------------

## The HUD's depth and pressure, in a giant's air: in the ship's readout beside your health gauge (CosmosHud.
## _draw_readout: under its drive, throttle, latitude and heat lines) - the depth under the cloud tops (the
## height over them, above), the pressure, and a gauge: the safe layer, your hull's rated depth, where the
## pressure turns critical, and you on it. (On foot at a base: none - the ship's readout isn't shown.)
func draw_hud(hud: CosmosHud, _vs: Vector2) -> void:
	if planet == null or cosmos.docked or cosmos.walker != null or depth < -planet.radius * GasGiants.HAZE:
		return
	var R := planet.radius
	var k := 1.0
	var g: Control = cosmos.hud2d.gauge if cosmos.get("hud2d") and cosmos.hud2d.gauge else null
	var gr := g.get_global_rect() if g else Rect2(80, 60, 180, 180)
	var ship: CosmosShip = cosmos.ship
	var at := Vector2(gr.get_center().x + gr.size.x * 0.5 + 36.0, gr.position.y + 6.0 + 34.0 + 32.0 + 22.0 - 20.0 + (22.0 if ship.heat > 0.01 else 0.0))
	var col: Color = hud.ACCENT
	var word := "SAFE"
	if state == "strain":
		col = Color(1.0, 0.78, 0.3)
		word = "HULL STRAIN"
	elif state == "critical":
		col = Color(1.0, 0.3, 0.22)
		word = "CRUSH DEPTH"
	elif depth < 0.0:
		word = "CLOUD TOPS"
	var bar := GasGiants.pressure(R, depth)
	var line := "DEPTH %s" % CosmosHud._dist(depth) if depth >= 0.0 else "OVER THE TOPS %s" % CosmosHud._dist(-depth)
	hud._text(at + Vector2(0, 20.0 * k), "%s   %s bar" % [line, ("%.1f" if bar < 20.0 else "%.0f") % bar], 17, col)
	# The gauge: from the tops to where nothing lasts (a minute's worth of the first ship: 5 a second).
	var safe := GasGiants.safe_depth(R, rate)
	var crit := GasGiants.depth_of_dps(R, GasGiants.CRITICAL_DPS, rate)
	var full := crit + (crit - safe) * 0.6
	var w := 240.0 * k
	var y := at.y + 32.0 * k
	var h := 8.0 * k
	hud.draw_rect(Rect2(at.x, y, w * safe / full, h), Color(hud.ACCENT, 0.35))
	hud.draw_rect(Rect2(at.x + w * safe / full, y, w * (crit - safe) / full, h), Color(1.0, 0.78, 0.3, 0.45))
	hud.draw_rect(Rect2(at.x + w * crit / full, y, w * (full - crit) / full, h), Color(1.0, 0.3, 0.22, 0.55))
	var x := at.x + w * clampf(depth / full, 0.0, 1.0)
	hud.draw_line(Vector2(x, y - 5.0 * k), Vector2(x, y + h + 5.0 * k), col, 3.0)
	var note := word
	if dps > 0.0:
		note = "%s  -%s/s" % [word, ("%.1f" if dps < 10.0 else "%.0f") % dps]
	hud._text(at + Vector2(0, 66.0 * k), "%s   rated %s" % [note, CosmosHud._dist(safe)], 17, col)


# --- A save made in the air --------------------------------------------------------------------------

## The save's note of your ship in a giant's air (CosmosGame.snapshot: `extra`): which giant, where in its own
## frame, facing how - a ship docked at a floating base: just over it.
static func save_into(c: Node, extra: Dictionary) -> void:
	extra.erase("gas_at")
	var g: CosmosGas = c.get("gas")
	if g == null or g.planet == null or not is_instance_valid(g.planet) or c.ship_elsewhere or not CosmosGame.has_ship():
		return
	var pl: CosmosPlanet = g.planet
	var ship: Node3D = c.ship
	var xf := ship.global_transform
	if c.docked and c.dock_station:
		if not c.dock_station is CosmosGasBase:
			return
		var st: Node3D = c.dock_station
		xf = Transform3D(st.global_basis, st.global_position + st.global_basis.y * (float(st.reach) * 0.5 + 260.0))
	elif ship.state != "fly":
		return
	if depth_at(pl, xf.origin) < -pl.radius * GasGiants.HAZE:
		return
	var p: Vector3 = pl.to_local(xf.origin)
	var inv: Basis = pl.global_basis.inverse()
	var f: Vector3 = inv * -xf.basis.z
	var u: Vector3 = inv * xf.basis.y
	extra["gas_at"] = {"system": c.system_id, "planet": str(pl.rec.get("id", "")), "at": [p.x, p.y, p.z],
		"fwd": [f.x, f.y, f.z], "up": [u.x, u.y, u.z]}


## Your ship back where a save left it in a giant's air (Cosmos._place_ship): true if it was put there.
static func place_saved(c: Node) -> bool:
	var at: Dictionary = CosmosGame.extra.get("gas_at", {})
	if at.is_empty() or not CosmosGame.from_save or Cosmos._placed_from_save or c.arrive_from != "" \
			or str(at.get("system", "")) != str(c.system_id):
		return false
	var a: Array = at.get("at", [])
	var f: Array = at.get("fwd", [])
	var u: Array = at.get("up", [])
	if a.size() != 3 or f.size() != 3 or u.size() != 3:
		return false
	for pl: CosmosPlanet in c.planets:
		if str(pl.rec.get("id", "")) != str(at.get("planet", "")) or pl.shape.kind != "gas":
			continue
		Cosmos._placed_from_save = true
		var ship: Node3D = c.ship
		var fwd := (pl.basis * Vector3(float(f[0]), float(f[1]), float(f[2]))).normalized()
		var up := (pl.basis * Vector3(float(u[0]), float(u[1]), float(u[2]))).normalized()
		ship.position = pl.transform * Vector3(float(a[0]), float(a[1]), float(a[2]))
		if fwd.length() > 0.5 and up.length() > 0.5 and absf(fwd.dot(up)) < 0.99:
			ship.basis = Basis.looking_at(fwd, up)
		ship.velocity = Vector3.ZERO
		c._shift_origin(true)
		return true
	return false
