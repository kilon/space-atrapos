class_name CosmosArachne
extends RefCounted
## Arachne in a gas giant's night (CosmosGas keeps one): when the giant is dark round you - its night side, or the
## deep - now and then a stroke of lightning flares behind a cloud bank ahead of you, and against the lit cloud stands
## a shadow: a web filling all the view, ships caught in it, and the spider hung at its heart (ArachneLook). The
## light flickers - four strokes. She looks at you: her eyes flare (STARE); then she turns and runs, fast, across her
## web (RUN: her legs stepping - the scuttle's frames); then the dark again, and her red eyes glowing on where she
## stopped a moment longer before they close. Sometimes (CHARGE) your own ship is caught in her web - its plane through
## you, a slope of silk up ahead into the cloud: she comes straight down it at you, filling all the view - spits a cloud of acid at your ship (SPIT: it eats your shields down to half)
## - and is gone as she's on you. A groan and a chitter through the cloud; the first time, the
## Encyclopedia's entry. The silhouettes are made on a worker the first time the dark comes; never saved.

const EVERY := Vector2(40.0, 95.0)    # s between its showings (a random spell between these)
const FIRST := Vector2(12.0, 28.0)    # ... before the first, once the dark has come
const DARK := 0.75                    # CosmosGas.darkness from which it may show (its night side - or the deep)
const WEB_K := 0.09                   # the spider's unit (ArachneLook: its legs ~1 long): x the giant's radius - its web
                                      # ArachneLook.SPAN of them: the whole view
const DIST_K := Vector2(0.18, 0.24)   # how far off it hangs: x the radius
const YAW := 0.15                     # rad off your heading, at most (it's shown where you look)
const PULSES := [[0.0, 1.0], [0.3, 0.6], [0.85, 0.95], [1.22, 0.7]]   # the strokes: [s after the first, power]
const STARE := Vector2(0.18, 0.62)    # s: she looks at you - her eyes flare to GLARE
const GLARE := 1.8
const RUN := Vector2(0.66, 1.5)       # s: she runs across the web ...
const RUN_LEN := 2.8                  # ... this far (spider units: ~1.5 km on a 6 km giant)
const TURN_S := 0.1                   # s she takes to turn to it
const FRAME_HZ := 14.0                # her scuttle's frames a second
const LIGHT_END := 1.9                # s: the light's gone by now
const BLINK := 2.3                    # s: her eyes blink ...
const EYES_END := 3.4                 # s: ... and close
const SOUND_AT := 1.2                 # s: its groan
const CHARGE := 0.35                  # the chance your ship is caught in her web and she comes for it:
const TILT := 74.0                    # deg: her web's plane through your ship, leaning back from you this far
const CHARGE_FROM := 2.6              # her hub this far up it (spider units: ~1.4 km)
const STOP := 0.4                     # she runs down at you till this short of your ship (huge: all the view) ...
const CHARGE_END := 1.48              # ... and is gone, here
const SPIT := 1.34                    # s: (charge) her acid flung at your ship ...
const ACID_HIT := 1.58                # ... on it here: your shields down to ACID_SHIELD of full ...
const ACID_END := 3.3                 # ... the cloud thinned away by here
const ACID_SHIELD := 0.5

var gas: Node                         # the CosmosGas
var t := -1.0                         # s since it was shown (< 0: not now)
var charge := false                   # this showing: she comes for your ship
var _wait := 0.0                      # s till it may show again (counting down once the dark has come: _counting)
var _counting := false
var _job := {}                        # {task, out} while a worker makes its meshes
var _meshes: Array = []               # [the web's ArrayMesh, her scuttle's frames...]
var _web: MeshInstance3D
var _spider: MeshInstance3D           # (the web's child: in its units)
var _glow: MeshInstance3D
var _acid: MeshInstance3D             # (charge) her spit
var _silk: MeshInstance3D             # (charge) the dark silk round your ship
var _held: Node3D                     # (charge) your ship, held fast in it
var _mouth := Vector3.ZERO            # (charge) where she spat from (the giant's frame)
var _spat := false
var _hit := false
var _run_dir := Vector2.RIGHT         # where she runs (the web's plane)
var _ship_at := Vector3.ZERO          # (charge) your ship, in the web's units
var _sounded := false
var _rng := RandomNumberGenerator.new()
static var _mat: ShaderMaterial
static var _smat: ShaderMaterial
static var _gmat: ShaderMaterial
static var _amat: ShaderMaterial
static var _cmat: ShaderMaterial
static var _cocoon: ArrayMesh


func _init(owner_gas: Node) -> void:
	gas = owner_gas
	_rng.seed = hash("arachne") + int(Time.get_ticks_usec())


## Each frame in a giant's air (`k`: the camera's depth, x radius): its meshes asked for when the dark first comes,
## the count to its next showing, a showing played on.
func tick(delta: float, k: float) -> void:
	if t >= 0.0:
		_play(delta)
		return
	if gas.darkness < DARK or k < GasGiants.DECK:
		return
	if not _ready_meshes():
		return
	if not _counting:
		_counting = true
		_wait = _rng.randf_range(FIRST.x, FIRST.y)
	_wait -= delta   # (run out: it waits there for the next stroke - due())


## Whether the next stroke of lightning should be its showing (CosmosGas asks as it strikes).
func due(k: float) -> bool:
	return t < 0.0 and _counting and _wait <= 0.0 and gas.darkness >= DARK and k >= GasGiants.DECK and _meshes.size() > 1


## Shown now: placed ahead of the camera in the giant's layers, the lightning behind it, the light's flicker begun.
## `force_charge`: 1 she comes for your ship, 0 she doesn't, -1 chance (CHARGE).
func show_now(force_charge := -1) -> void:
	var pl: CosmosPlanet = gas.planet
	var cam: Camera3D = gas.cosmos.cam
	if pl == null or cam == null or _meshes.size() < 2:
		return
	var R := pl.radius
	var W := WEB_K * R
	var lp := pl.to_local(cam.global_position)
	var up := lp.normalized()
	var gb := pl.global_basis.inverse() * cam.global_basis   # (the camera's axes, the giant's frame)
	var look := (-gb.z).normalized().rotated(up, _rng.randf_range(-YAW, YAW))
	var D := _rng.randf_range(DIST_K.x, DIST_K.y) * R
	var p := lp + look * D + gb.y.normalized() * D * 0.18   # (where you look, its heart a little over the middle)
	# (its heart a little over your eye line - seen over your ship; between the cloud deck and the deep - its web runs
	# off past them both, out of sight in the mist)
	var kk := clampf(R - p.length(), 0.0, R) / R
	kk = clampf(kk, GasGiants.DECK * 1.5, GasGiants.SEA)
	p = p.normalized() * R * (1.0 - kk)
	var z := (lp - p).normalized()   # (it faces you)
	var y := p.normalized()
	y = (y - z * y.dot(z)).normalized().rotated(z, _rng.randf_range(-0.2, 0.2))
	var x := y.cross(z).normalized()
	charge = _rng.randf() < CHARGE if force_charge < 0 else force_charge == 1
	var ship: Node3D = gas.cosmos.ship if "ship" in gas.cosmos else null
	var sp := Vector3.ZERO
	if charge and ship != null and is_instance_valid(ship) and ship.is_visible_in_tree():
		# Your ship caught in her web: its plane through your ship, leaning back from you (TILT) - a slope of silk
		# running up ahead of you into the cloud - her hub up it, CHARGE_FROM off; she comes straight down it at you.
		sp = pl.to_local(ship.global_position)
		var a := deg_to_rad(TILT)
		z = (gb.z.normalized() * cos(a) + gb.y.normalized() * sin(a)).normalized()
		x = gb.x.normalized()
		y = z.cross(x).normalized()
		x = y.cross(z).normalized()
		var hub := sp + y * CHARGE_FROM * W
		p = hub - (x * ArachneLook.HUB_AT.x + y * ArachneLook.HUB_AT.y) * W
		p -= z * ArachneLook.surf_z(ArachneLook.HUB_AT - Vector2(0.0, CHARGE_FROM)) * W   # (its sagging silk right through your ship)
		D = lp.distance_to(hub)
	else:
		charge = false
	if _web == null or not is_instance_valid(_web):
		_web = MeshInstance3D.new()
		_web.name = "Arachne"
		_web.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_web.material_override = _shadow_mat(gas.cosmos.noise)
		_spider = MeshInstance3D.new()
		_spider.name = "Spider"
		_spider.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spider.material_override = _spider_mat(gas.cosmos.noise)
		_web.add_child(_spider)
		_glow = MeshInstance3D.new()
		_glow.name = "ArachneLight"
		_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glow.mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("card", Vector2.ONE)
		_glow.material_override = _glow_mat(gas.cosmos.noise)
		pl.add_child(_glow)
		pl.add_child(_web)
	_web.mesh = _meshes[0]
	_spider.mesh = _meshes[1]
	_web.transform = Transform3D(Basis(x * W, y * W, z * W), p)
	_run_dir = Vector2.from_angle(_rng.randf_range(-0.9, 0.9) + (PI if _rng.randf() < 0.5 else 0.0))   # (off to a side)
	if charge:   # (your ship on her web: where she runs - at it)
		_ship_at = _web.transform.affine_inverse() * sp
		_run_dir = (Vector2(_ship_at.x, _ship_at.y) - ArachneLook.HUB_AT).normalized()
	var behind := p - z * W * 0.45
	var c := Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.3, 0.6))   # (the stroke, on the card: round the spider)
	var card := W * ArachneLook.SPAN * 2.2   # (the lit cloud behind all of the web)
	_glow.transform = Transform3D(Basis(x * card, y * card, z * card), behind)
	_glow.set_instance_shader_parameter("centre", Vector2(0.5, 0.5) + c * W / card * Vector2(1, -1))
	var fm := 1.1 * R   # (the mist: as thick as the giant's air is - it shows through it, dimmed)
	_glow.get_active_material(0).set_shader_parameter("fog_m", fm * 1.4)
	_web.get_active_material(0).set_shader_parameter("fog_m", fm)
	_spider.get_active_material(0).set_shader_parameter("fog_m", fm)
	_web.visible = true
	_spider.visible = true
	_glow.visible = true
	t = 0.0
	_sounded = false
	_hit = false
	_spat = false
	# The strokes behind it: their bolts and the light they throw on the clouds round (CosmosGas's own).
	var bolt_at := behind + (x * c.x + y * c.y) * W
	_light_from(pl.global_basis * (bolt_at - p).normalized())
	if charge:
		_trap(ship, x, y, z)
	gas._bolt("crawler", bolt_at - x * W * 0.9, bolt_at + x * W * 0.9 + y * W * 0.2, 1.0, false, y)
	gas._flash(bolt_at / R, 1.2)
	gas._thunder.append([clampf(D / CosmosGas.SOUND_SPEED, 0.15, 5.0), -4.0])
	_show_at(0.0)


func _play(delta: float) -> void:
	var was := t
	t += delta
	for pu in PULSES:   # (each later stroke: its own bolt and flash)
		var at := float(pu[0])
		if at > 0.0 and was < at and t >= at and gas.planet:
			var R: float = gas.planet.radius
			var b: Vector3 = _web.transform.origin - _web.transform.basis.z.normalized() * WEB_K * R * 0.45
			var side: Vector3 = _web.transform.basis.x.normalized() * WEB_K * R * _rng.randf_range(0.4, 1.0)
			gas._bolt("vertical", b + side + _web.transform.basis.y * 0.5, b - side * 0.3 - _web.transform.basis.y * 0.6, float(pu[1]), false, _web.transform.basis.y.normalized())
			gas._flash(b / R, float(pu[1]))
	if not _sounded and t >= SOUND_AT:
		_sounded = true
		Sfx.play("gas/arachne", -3.0, 0.06)
	if charge:
		_spit()
		_hold(t)
	if charge and t >= CHARGE_END and _web.visible:   # (she's gone - only her acid left)
		_web.visible = false
		_glow.visible = false
	if t >= (ACID_END if charge else EYES_END):
		t = -1.0
		_wait = _rng.randf_range(EVERY.x, EVERY.y)
		hide()
		_discover()
		return
	if not charge or t < CHARGE_END:
		_show_at(t)


## The light now (0 .. ~2): the strokes' flickering sum.
static func light_at(time: float) -> float:
	var f := 0.0
	for pu in PULSES:
		var x := time - float(pu[0])
		if x >= 0.0:
			f += float(pu[1]) * (exp(-x * 6.0) * (0.6 + 0.4 * sin(x * 70.0)) + exp(-x * 28.0) * 1.2)
	return f * (1.0 - smoothstep(LIGHT_END - 0.4, LIGHT_END, time))


## Her eyes now (0 .. 1, GLARE as she stares at you): lit with the first stroke, flaring as she looks at you, on through
## the dark, a blink, then closing.
static func eyes_at(time: float) -> float:
	var on := smoothstep(0.0, 0.15, time) * (1.0 - smoothstep(EYES_END - 0.35, EYES_END, time))
	var blink := 1.0 - (smoothstep(BLINK, BLINK + 0.06, time) - smoothstep(BLINK + 0.14, BLINK + 0.2, time))
	var stare := smoothstep(STARE.x, STARE.x + 0.08, time) * (1.0 - smoothstep(STARE.y - 0.1, STARE.y, time))
	return on * blink * (1.0 + (GLARE - 1.0) * stare)


## How far along her run she is (0 .. 1): off fast, slowing at its end.
static func run_at(time: float) -> float:
	var u := clampf((time - RUN.x) / (RUN.y - RUN.x), 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 2.2)


## (charge) How far down her web at you (0 .. 1, by SPIT): faster and faster.
static func charge_at(time: float) -> float:
	return pow(clampf((time - RUN.x) / (SPIT - RUN.x), 0.0, 1.0), 1.5)


## Where she is at `time` (the web's units: on its sagging silk - ArachneLook.surf_z).
func spider_at(time: float) -> Vector3:
	if not charge:
		var at := ArachneLook.HUB_AT + _run_dir * RUN_LEN * run_at(time)
		return Vector3(at.x, at.y, ArachneLook.surf_z(at))
	var e2 := Vector2(_ship_at.x, _ship_at.y) - _run_dir * STOP
	var at2 := ArachneLook.HUB_AT.lerp(e2, charge_at(time))
	return Vector3(at2.x, at2.y, ArachneLook.surf_z(at2))   # (over the silk's sag)


## Her place and heading on the web and her scuttle's frame at `time`.
func _pose_at(time: float) -> void:
	var at := spider_at(time)
	var turn := smoothstep(RUN.x - TURN_S, RUN.x, time)
	var ang := lerp_angle(-PI * 0.5, _run_dir.angle(), turn)   # (head down at the start - then where she runs)
	_spider.transform = Transform3D(Basis(Vector3(0, 0, 1), ang - PI * 0.5), at)
	var end := CHARGE_END if charge else RUN.y
	if time > RUN.x - TURN_S and time < end and _meshes.size() > 2:
		_spider.mesh = _meshes[1 + int(time * FRAME_HZ) % (_meshes.size() - 1)]


func _show_at(time: float) -> void:
	var f := light_at(time)
	var sh := clampf(f * 2.5, 0.0, 1.0)
	_web.set_instance_shader_parameter("shadow", sh)
	_web.set_instance_shader_parameter("eyes", 0.0)
	var eyes := eyes_at(time)
	if charge and time >= RUN.x + 0.25:   # (coming at you: lit by the strokes, her eyes full on)
		sh = maxf(sh, 0.85)
		eyes = GLARE
	_spider.set_instance_shader_parameter("shadow", sh)
	_spider.set_instance_shader_parameter("eyes", eyes)
	_glow.set_instance_shader_parameter("flash", f)
	_glow.visible = f > 0.002
	_pose_at(time)
	_web_motion(time)


## The web's own motion (the Animation editor's "arachne_web" clip - default: sway 1, tremble 1, pace 1): it drifts a little, and
## a ripple runs out from her while she runs (strongest as she sets off) and dies away after.
func _web_motion(time: float) -> void:
	var wv: Vector3 = (load("res://scripts/world/life/more_clips.gd") as GDScript).call("web")
	var u := clampf((time - RUN.x) / (RUN.y - RUN.x), 0.0, 1.0)
	var vel := 0.0
	if time > RUN.x:
		vel = pow(1.0 - u, 1.2) if time <= RUN.y else exp(-(time - RUN.y) * 2.5) * 0.4
	var at := spider_at(time)
	_web.set_instance_shader_parameter("web_move", Vector4(wv.x, wv.y * vel, time * wv.z, 0.0))
	_web.set_instance_shader_parameter("web_at", Vector2(at.x, at.y))


func hide() -> void:
	if is_instance_valid(_web):
		_web.visible = false
	if is_instance_valid(_glow):
		_glow.visible = false
	if is_instance_valid(_acid):
		_acid.visible = false
	_release()


## The giant left: its nodes and meshes let go (the next giant's web its own), a showing cut short.
func leave() -> void:
	t = -1.0
	_counting = false
	drop()
	_meshes.clear()
	_release()
	for n in [_web, _glow, _acid, _silk]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_web = null
	_spider = null
	_glow = null
	_acid = null
	_silk = null


## (CosmosGas's _exit_tree) A worker still making its meshes: let go.
func drop() -> void:
	if _job.has("task"):
		Jobs.drop(int(_job["task"]))
		_job = {}


## The web's mesh and her scuttle's frames: made on a worker the first time (ArachneLook.build, .spider), in on the
## main thread. True once in.
func _ready_meshes() -> bool:
	if not _meshes.is_empty():
		return true
	if _job.is_empty():
		var out: Array = []
		var seed := 7 + int(hash(str(gas.planet.name)) % 1000) if gas.planet else 7
		_job = {"out": out, "task": Jobs.add(func():
			out.append(ArachneLook.build(seed, {})["arrays"])
			for f in ArachneLook.GAIT:
				out.append(ArachneLook.spider(seed, {"frame": f})["arrays"])
			out.append(ArachneLook.cocoon(3)), false, "arachne")}   # (and the cocoon she wraps your ship in: last)
		return false
	if not Jobs.done(int(_job["task"])):
		return false
	Jobs.wait(int(_job["task"]))
	var out: Array = _job["out"]
	for i in out.size() - 1:
		_meshes.append(ArachneLook.mesh_of(out[i], ArachneLook.SPAN * 2.4 if i == 0 else 2.0))
	if _cocoon == null:
		_cocoon = ArachneLook.mesh_of(out[out.size() - 1], 8.0)
	_job = {}
	return true


## Where the strokes' light comes from (world): her and her web lit from it - a rim round them from behind.
func _light_from(dir: Vector3) -> void:
	for mat in [_shadow_mat(gas.cosmos.noise), _spider_mat(gas.cosmos.noise), _silk_mat(gas.cosmos.noise)]:
		(mat as ShaderMaterial).set_shader_parameter("key_dir", dir)


## (charge) Your ship caught: dark silk wound round it, strands out to her web (its plane: x, y; facing z - the giant's
## frame), the ship held still - no speed, no steering - till the showing's over (_release).
func _trap(ship: Node3D, x: Vector3, y: Vector3, z: Vector3) -> void:
	var pl: CosmosPlanet = gas.planet
	if _silk == null or not is_instance_valid(_silk):
		if _cocoon == null:
			_cocoon = ArachneLook.mesh_of(ArachneLook.cocoon(3), 8.0)
		_silk = MeshInstance3D.new()
		_silk.name = "ArachneSilk"
		_silk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_silk.mesh = _cocoon
		_silk.material_override = _silk_mat(gas.cosmos.noise)
		pl.add_child(_silk)
	var rr: float = float(ship.get("reach")) if ship.get("reach") != null else 18.0
	_silk.transform = Transform3D(Basis(x, y, z) * rr * 1.1, pl.to_local(ship.global_position))
	_silk.visible = true
	_silk.set_instance_shader_parameter("shadow", 0.0)
	_held = ship
	_hold(0.0)


## (charge) The silk round your ship now (it moves with it - the floating origin), and your ship held in it.
func _hold(time: float) -> void:
	if _held == null or not is_instance_valid(_held) or _silk == null or not is_instance_valid(_silk):
		return
	_silk.position = gas.planet.to_local(_held.global_position)
	_silk.set_instance_shader_parameter("shadow", smoothstep(0.0, 0.25, time) * (1.0 - smoothstep(ACID_END - 0.4, ACID_END, time)))
	if _held is CosmosShip:
		var sh: CosmosShip = _held
		sh.velocity = Vector3.ZERO
		sh.held = maxf(sh.held, 0.15)


## Your ship let go, the silk gone.
func _release() -> void:
	if _held != null and is_instance_valid(_held) and _held is CosmosShip:
		(_held as CosmosShip).held = 0.0
	_held = null
	if _silk != null and is_instance_valid(_silk):
		_silk.visible = false


## (charge) Her spit: flung from her mouth at SPIT, a cloud swelling as it flies to your ship, on it at ACID_HIT -
## your shields eaten down to ACID_SHIELD of full, the hiss - then round your ship, thinning away by ACID_END.
func _spit() -> void:
	var pl: CosmosPlanet = gas.planet
	var ship: Node3D = gas.cosmos.ship if "ship" in gas.cosmos else null
	if pl == null or ship == null or not is_instance_valid(ship) or t < SPIT:
		return
	var cam: Camera3D = gas.cosmos.cam
	if not _spat:
		_spat = true
		_mouth = pl.to_local(_spider.global_transform * Vector3(0.0, 0.28, 0.0))
		if _acid == null or not is_instance_valid(_acid):
			_acid = MeshInstance3D.new()
			_acid.name = "ArachneAcid"
			_acid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_acid.mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("card", Vector2.ONE)
			_acid.material_override = _acid_mat(gas.cosmos.noise)
			pl.add_child(_acid)
		_acid.set_instance_shader_parameter("swirl", _rng.randf())
		_acid.visible = true
	var at := pl.to_local(ship.global_position)
	var near := cam.global_position.distance_to(ship.global_position) if cam else 30.0
	var big := maxf(near * 2.4, 40.0)   # (round your ship: most of the view)
	var u := clampf((t - SPIT) / (ACID_HIT - SPIT), 0.0, 1.0)
	var p := _mouth.lerp(at, u * u)
	var size := lerpf(big * 0.3, big, sqrt(u))   # (from her fangs, swelling as it comes)
	var amount := smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(ACID_HIT + 0.6, ACID_END, t))
	_acid.position = p
	_acid.scale = Vector3.ONE * size
	_acid.set_instance_shader_parameter("amount", amount)
	if not _hit and t >= ACID_HIT:
		_hit = true
		Sfx.play("gas/acid", -2.0, 0.05)
		if ship is CosmosShip and ship.state == "fly":
			ship.shield = minf(ship.shield, ship.max_shield * ACID_SHIELD)
			ship._since_hit = 0.0   # (no mending it till it's off you)
			if gas.cosmos.hud:
				gas.cosmos.hud.hit_flash = 0.6


func _discover() -> void:
	if CosmosGame.data and Discovery.mark(gas.get_tree(), "creature:arachne"):
		if gas.cosmos.hud:
			gas.cosmos.hud.flash("New in the Encyclopedia: Arachne", 3.5)


static func _shadow_mat(noise: Texture3D) -> ShaderMaterial:
	if _mat == null:
		_mat = ArachneLook.material(noise)
	return _mat


## Hers: the shadow's, drawn after the web's (she's in front of it).
static func _spider_mat(noise: Texture3D) -> ShaderMaterial:
	if _smat == null:
		_smat = ArachneLook.material(noise)
		_smat.render_priority = 6
	return _smat


## The silk round your ship: her web's, drawn after her (it's nearer).
static func _silk_mat(noise: Texture3D) -> ShaderMaterial:
	if _cmat == null:
		_cmat = ArachneLook.material(noise)
		_cmat.render_priority = 6
	return _cmat


static func _acid_mat(noise: Texture3D) -> ShaderMaterial:
	if _amat == null:
		_amat = ArachneLook.acid_material(noise)
	return _amat


static func _glow_mat(noise: Texture3D) -> ShaderMaterial:
	if _gmat == null:
		_gmat = ArachneLook.glow_material(noise)
	return _gmat
