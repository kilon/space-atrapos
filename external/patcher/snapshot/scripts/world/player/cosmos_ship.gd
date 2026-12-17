class_name CosmosShip
extends Node3D
## Your ship in the 3D game (Cosmos): a procedural hull (MinoanShip, built with the ships' kit - an armoured
## hauler, its landing legs swinging out of their bays as it sets down) and
## its flight: the mouse is a virtual stick (its offset from the middle sets
## the pitch and yaw rates; C or the middle button centres it), A / D roll,
## W / S the throttle (it stays where you leave it, stops at zero on the way
## through - S on into reverse thrust, a negative throttle; X stops), Shift
## boosts; thrusters: R / F (or Space / Ctrl) up and down, Q / E sideways
## (landing on pads).
## J engages the Hyperion drive: after a two-second charge it races across
## the system - to your target (T) if you have one, steering itself there
## while you leave the stick alone - its top speed a share of the distance
## left (up to 250 km/s: any planet in well under a minute), so it slows by
## itself as you arrive and drops you out HYPER_ARRIVE short of it; passing
## close to anything else slows it too, and it drops out rather than hit it. Flight assist always steers the velocity toward the nose.
## Bumps: the ground (it skims along it), stations, rocks, the star.

const MAX_SPEED := 180.0        # m/s, full throttle
const BOOST := 2.6              # times that with Shift
const ACCEL := 70.0             # m/s2
const RATES := Vector3(1.25, 0.8, 2.2)   # pitch, yaw, roll (rad/s at full stick)
const CRUISE_CHARGE := 2.0      # s (the Hyperion drive spooling up)
const CRUISE_MIN := 800.0       # m/s
const CRUISE_MAX := 250000.0    # m/s
const CRUISE_SHARE := 0.8       # top speed = this x the distance left (to the target, else to the nearest thing) a second
const CRUISE_DROP := 450.0      # m: drop out this close to something in the way (an exclusion zone)
const HYPER_ARRIVE := 1600.0    # m: dropped out this far from the target's surface
const ASSIST := 1.3             # rad/s: turning to the target by itself
const ALIGN := 0.2              # rad: the drive engages only with the nose this close to the target
const DEADZONE := 0.06
const THRUST := 45.0            # m/s: the manoeuvring thrusters' (up / down, sideways)
const HULL_R := 24.0            # m (bumps): the hull ~58 m long (MinoanShip)

var velocity := Vector3.ZERO
var throttle := 0.0             # -REVERSE .. 1 (negative: thrust backward)
const REVERSE := 0.25
var stick := Vector2.ZERO       # x right, y down (mouse); |stick| <= 1
var roll := 0.0
var boosting := false
var lift := 0.0                 # -1 .. 1: the thrusters, up / down
var strafe := 0.0               # -1 .. 1: right / left
var cruise := 0                 # 0 off, 1 charging, 2 engaged
var cruise_t := 0.0
var _aim := Vector3.ZERO        # (the way the drive's assist steers: to the target, round what's between)
var well: Array = [1.0, null]   # (the gravity slowing the Hyperion drive: [factor, body] - the HUD)
var cosmos: Node                # (Cosmos: clearance, bumps)
var control := true             # (off: tests drive it, menus open)
var held := 0.0                 # s still held fast (Arachne's silk: CosmosArachne) - no moving till it's gone
var _ang := Vector3.ZERO
var _headless := DisplayServer.get_name() == "headless"
var _glows: Array = []
var _plumes: Array = []
## The input for this frame when not read from the devices (tests): {throttle, stick, roll, boost}.
var drive := {}
## Combat (stage 4): shields soak hits and come back after a moment; the hull
## doesn't. The left button fires twin lasers from the wingtips at what the
## sights are on (leading a targeted ship).
const MAX_SHIELD := 120.0
const MAX_HULL := 200.0
const HULL_REGEN := 0.5         # hull points a second every ship's hull mends by itself, at the least (yours; CosmosNpcShip's too)
const LASER_EVERY := 0.14
const LASER_DAMAGE := 14.0
var max_shield := MAX_SHIELD    # (from your fittings - apply_upgrades)
var max_hull := MAX_HULL
var laser_damage := LASER_DAMAGE
var speed_k := 1.0
var shield := MAX_SHIELD
var hull := MAX_HULL
var trigger := false
var reach := 18.0
var _laser := 0.0
var _side := 1.0
var _since_hit := 99.0
## On a planet (stage 2): "fly", "landing" (settling onto its spot), "landed", "takeoff".
var state := "fly"
const LAND_TIME := 2.6
const GEAR := 4.4               # m: the hull's middle over the ground, landed (on its legs)
var _land_from := Transform3D.IDENTITY
var _land_to := Transform3D.IDENTITY
var _land_t := 0.0


func _ready() -> void:
	name = "Ship"
	add_to_group("cam_solid")   # (on foot, the camera stops short of the hull)
	set_meta("cam_reach", 60.0)
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if not control:
		return
	if event is InputEventMouseMotion and (cosmos.mouse_steers() if cosmos else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) and not Input.is_action_pressed("free_mouse"):
		stick += event.relative * Vector2(1.0, 1.0) / 260.0
		if stick.length() > 1.0:
			stick = stick.normalized()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		stick = Vector2.ZERO
	elif event is InputEventKey and event.pressed and not event.echo and state == "fly":
		if Keybinds.pressed(event, "hyperion"):
			toggle_cruise()
		elif Keybinds.pressed(event, "stop"):
			throttle = 0.0
		elif Keybinds.pressed(event, "centre"):
			stick = Vector2.ZERO
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_Y:
				toggle_cruise()
			JOY_BUTTON_B:
				throttle = 0.0


## The ship's numbers from your real fittings (the 2D game's): its class
## (Shipyard), the modules, tech and upgrades (PlayerData.mod) - as the 2D ship
## (Ship.apply_tech) - scaled to the 3D game's (the starting ship = MAX_HULL,
## MAX_SHIELD, MAX_SPEED); and its guns: the weapons on its hardpoints, each
## firing with its own damage, rate and colour (Hardpoints.stats).
var guns: Array = []            # [{id, kind, name, damage, interval, cool, color, ammo}]
var gun_on := 0                 # (the toolbar's pick: -1 all)
const DAMAGE_K := 1.6           # the 2D game's damage -> the 3D game's (its hulls are bigger)
const KIND_COLOR := {"pulse_cannon": Color(0.45, 0.9, 1.0), "plasma_cannon": Color(0.5, 1.0, 0.45), "missile_launcher": Color(1.0, 0.6, 0.25),
	"beam_emitter": Color(1.0, 0.3, 0.3), "electro": Color(0.65, 0.55, 1.0), "bouncer": Color(1.0, 0.85, 0.35)}


func apply_upgrades() -> void:
	var data: Node = CosmosGame.data
	if data == null:
		return
	var base := Shipyard.stats(Shipyard.STARTER)   # (the Atrapos's: the 3D game's numbers are its)
	var cls := Shipyard.stats(Shipyard.design_id(str(data.ship_class)))
	max_hull = MAX_HULL * (float(cls["hull"]) + data.mod("max_hull")) / float(base["hull"])
	max_shield = MAX_SHIELD * (float(cls["shields"]) + data.mod("max_shields")) * maxf(0.1, 1.0 + data.mod("max_shields_mult")) / float(base["shields"])
	speed_k = float(cls["speed"]) * (1.0 + data.mod("speed_mult")) / float(base["speed"])
	set_meta("hull_regen", maxf(HULL_REGEN, data.mod("hull_regen")))   # (gear or an upgrade with "hull_regen" mends it faster, never slower)
	shield = minf(shield, max_shield)
	hull = minf(hull, max_hull)
	guns.clear()
	for id in data.weapons:
		if str(id) == "":
			continue
		var w := Hardpoints.stats(str(id))
		var kind := Hardpoints.kind(str(id))
		guns.append({"id": id, "kind": kind, "name": Hardpoints.title(str(id)), "damage": float(w["damage"]) * DAMAGE_K * (float(w["interval"]) if w.get("style", "") == "beam" else 1.0),
			"interval": maxf(float(w.get("interval", 0.3)), 0.08), "cool": 0.0, "color": KIND_COLOR.get(kind, Color(0.45, 0.9, 1.0)),
			"ammo": "missile" if kind == "missile_launcher" else ""})
	if guns.is_empty():
		guns.append({"id": "", "kind": "pulse_cannon", "name": "Pulse lasers", "damage": LASER_DAMAGE, "interval": LASER_EVERY, "cool": 0.0, "color": KIND_COLOR["pulse_cannon"], "ammo": ""})
	laser_damage = guns[0]["damage"]


## Every gun ready (or the toolbar's pick) fires at what the sights are on -
## missiles take one from the hold each.
func _fire_guns(delta: float) -> void:
	var at: Vector3 = cosmos.ship_aim()
	for i in guns.size():
		var g: Dictionary = guns[i]
		g["cool"] = float(g["cool"]) - delta
		if g["cool"] > 0.0 or (gun_on >= 0 and gun_on < guns.size() and i != gun_on):
			continue
		if CosmosGame.data.weapons_off.has(str(g.get("kind", ""))):   # (switched off on the toolbar)
			continue
		if g["ammo"] != "" and not CosmosGame.data.remove_item(str(g["ammo"]), 1):
			continue
		g["cool"] = g["interval"]
		_side = -_side
		var muzzle := global_position + global_basis.x * float(get_meta("muzzle_x", 17.0)) * _side - global_basis.z * float(get_meta("muzzle_z", 8.0))
		var b := CosmosBolt.fire(cosmos, muzzle, at - muzzle, "player", float(g["damage"]), true)
		b.velocity = (at - muzzle).normalized() * CosmosBolt.PULSE_SPEED + velocity   # (fast, and carried on your own speed)
		b.life = CosmosBolt.PULSE_LIFE
		b.slack = CosmosBolt.PULSE_SLACK
		b.tint = g["color"]


func up() -> Vector3:
	return global_basis.y


func hurt(dmg: float, _from: Variant = null) -> void:
	if state != "fly":
		return
	_since_hit = 0.0
	var sh := minf(shield, dmg)
	shield -= sh
	hull -= dmg - sh
	if cosmos and cosmos.hud:
		cosmos.hud.hit_flash = 0.4
	if _from != null and cosmos and cosmos.hud:   # (where it came from: a marker round the screen's middle)
		var src: Vector3 = _from if _from is Vector3 else ((_from as Node3D).global_position if _from is Node3D and is_instance_valid(_from) else global_position)
		load("res://scripts/world/player/hit_dirs.gd").add(cosmos.hud, src, self)
	if cruise != 0:
		_drop_cruise(MAX_SPEED)   # (hit: knocked out of the Hyperion drive)
	if hull <= 0.0 and cosmos:
		cosmos.ship_lost()


## The star's heat: shields first, then the hull (no knock out of the drive).
var heat := 0.0                 # 0 .. 1 (the HUD's)


func burn(dmg: float) -> void:
	if state != "fly" or dmg <= 0.0:
		return
	_since_hit = 0.0
	var sh := minf(shield, dmg)
	shield -= sh
	hull -= dmg - sh
	if hull <= 0.0 and cosmos:
		cosmos.ship_lost()


func toggle_cruise() -> void:
	if cruise == 0:
		cruise = 1
		cruise_t = 0.0
	else:
		_drop_cruise(MAX_SPEED)


func _drop_cruise(speed: float) -> void:
	cruise = 0
	velocity = velocity.normalized() * minf(velocity.length(), speed) if velocity.length() > 0.0 else Vector3.ZERO


## Sets down on `spot` (its basis: level with the ground; its origin GEAR over it).
func land_at(spot: Transform3D) -> void:
	state = "landing"
	_land_from = global_transform
	_land_to = spot
	_land_t = 0.0
	velocity = Vector3.ZERO
	cruise = 0
	throttle = 0.0
	stick = Vector2.ZERO
	_ang = Vector3.ZERO
	_gear_to = 1.0   # (its legs out on the way down)


func take_off() -> void:
	if state == "landed":
		state = "takeoff"
		_land_t = 0.0
		set_legs(false)


func _ground_states(delta: float) -> void:
	match state:
		"landing":
			_land_t += delta / LAND_TIME
			var k := smoothstep(0.0, 1.0, minf(_land_t, 1.0))
			global_transform = _land_from.interpolate_with(_land_to, k)
			if _land_t >= 1.0:
				global_transform = _land_to
				state = "landed"
				set_legs(true)
		"takeoff":
			_land_t += delta
			var u := _land_to.basis.y
			velocity = u * minf(4.0 + _land_t * 14.0, 26.0)
			global_position += velocity * delta
			if _land_t >= 1.6:
				state = "fly"
				throttle = 0.3
	_engines(delta)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_hull_heal(delta)
	_gear_step(delta)
	_cargo_step(delta)
	if hull > 0.0 and hull < max_hull:
		hull = minf(max_hull, hull + float(get_meta("hull_regen", HULL_REGEN)) * delta)   # (slowly, always: in flight, landed, docked)
	if state != "fly":
		if cosmos and cosmos.mining and cosmos.mining.active:
			cosmos.mining.step(delta, false)   # (the beam off)
		_ground_states(delta)
		return
	_read_input(delta)
	if held > 0.0:   # (caught - Arachne's silk round you: no speed, no steering, no drive)
		held = maxf(held - delta, 0.0)
		velocity = Vector3.ZERO
		_ang = Vector3.ZERO
		throttle = 0.0
		boosting = false
		if cruise != 0:
			cruise = 0
		_since_hit += delta
		return
	_since_hit += delta
	if _since_hit > 3.0:
		shield = minf(max_shield, shield + 12.0 * delta)
	var firing := (trigger or bool(drive.get("fire", false))) and cruise == 0
	var mining: CosmosMining = cosmos.mining if cosmos else null
	if mining:
		mining.cool(delta)
	if mining and mining.step(delta, firing):
		pass   # (the beam on a rock: the guns hold their fire)
	elif firing and cosmos:
		_fire_guns(delta)
	var s := stick
	if s.length() < DEADZONE:
		s = Vector2.ZERO
	var want := Vector3(-s.y * RATES.x, -s.x * RATES.y, -roll * RATES.z)
	if cruise == 2:
		want *= 0.6
	_ang = _ang.lerp(want, 1.0 - exp(-delta * 6.0))
	basis = (basis * Basis.from_euler(_ang * delta)).orthonormalized()
	var tgt: Node3D = cosmos.target if cosmos and is_instance_valid(cosmos.target) and cosmos.target != self else null
	if cruise > 0 and tgt and s == Vector2.ZERO and absf(roll) < 0.1:
		# (the drive's assist: the nose comes round to the target)
		var to := (tgt.global_position - global_position).normalized()
		if cosmos:
			to = cosmos.steer(global_position, to, tgt)
		_aim = to
		var f := -basis.z
		var ang := f.angle_to(to)
		if ang > 0.0005:
			basis = (Basis(f.cross(to).normalized(), minf(ang, ASSIST * delta)) * basis).orthonormalized()
	var fwd := -basis.z
	var clear: float = (cosmos.clearance(global_position, null, velocity.normalized() if velocity.length() > 1.0 else -basis.z) if cruise > 0 else cosmos.clearance(global_position)) if cosmos else 1e9
	var target: Vector3
	var accel := ACCEL
	if cruise == 1:
		cruise_t += delta
		target = fwd * MAX_SPEED * maxf(throttle, 0.5)
		var aligned := tgt == null or fwd.angle_to(_aim if _aim != Vector3.ZERO else tgt.global_position - global_position) < ALIGN
		if cruise_t >= CRUISE_CHARGE and aligned:
			if cosmos and cosmos.clearance(global_position, tgt, fwd) < CRUISE_DROP * 1.2:
				cruise = 0     # (too close to something ahead to engage)
				if cosmos:
					cosmos.hyper_dropped(null)
			else:
				cruise = 2
	if cruise == 2:
		var cap := clear * CRUISE_SHARE
		var arrived := false
		if tgt:
			var left: float = cosmos.surface_distance(tgt, global_position)
			var other: float = cosmos.clearance(global_position, tgt, velocity.normalized() if velocity.length() > 1.0 else fwd)
			cap = minf(left * CRUISE_SHARE, other * 2.0)
			clear = other
			arrived = left < HYPER_ARRIVE
		if cosmos:
			well = cosmos.gravity(global_position)
			cap = minf(cap, CRUISE_MAX * float(well[0]))
		cap = clampf(cap, CRUISE_MIN, CRUISE_MAX)
		target = fwd * cap
		accel = maxf(cap * 1.5, 1200.0)
		if clear < CRUISE_DROP or arrived:
			_drop_cruise(MAX_SPEED * 1.4)
			target = fwd * MAX_SPEED * throttle
			if cosmos:
				cosmos.hyper_dropped(tgt if arrived else null)
	elif cruise == 0:
		var top := MAX_SPEED * speed_k * (BOOST if boosting else 1.0)
		target = fwd * top * throttle + basis.y * lift * THRUST + basis.x * strafe * THRUST
		accel = ACCEL * (2.2 if boosting else 1.0)
	# (Faster than the cap - just out of cruise - bleeds off quickly.)
	if velocity.length() > target.length() + 50.0:
		accel = maxf(accel, velocity.length() * 1.5)
	velocity = velocity.move_toward(target, accel * delta)
	global_position += velocity * delta
	if cosmos:
		cosmos.bump(self)
	_engines(delta)


func _read_input(delta: float) -> void:
	if not drive.is_empty():
		throttle = float(drive.get("throttle", throttle))
		stick = drive.get("stick", stick)
		roll = float(drive.get("roll", 0.0))
		boosting = bool(drive.get("boost", false))
		lift = float(drive.get("lift", 0.0))
		strafe = float(drive.get("strafe", 0.0))
		return
	if not control or Keybinds.typing():   # (typing in the console: the keys are its)
		roll = 0.0
		boosting = false
		lift = 0.0
		strafe = 0.0
		return
	var t := 0.0
	if Input.is_action_pressed("forward"):
		t += 1.0
	if Input.is_action_pressed("back"):
		t -= 1.0
	t += Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	_set_throttle(t, delta)
	roll = 0.0
	if Input.is_action_pressed("left"):
		roll -= 1.0
	if Input.is_action_pressed("right"):
		roll += 1.0
	roll += Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var joy := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if joy.length() > 0.15:
		stick = joy.limit_length(1.0)
	boosting = Input.is_action_pressed("boost")   # (the controls: Keybinds - Settings > Controls)
	lift = float(Input.is_action_pressed("up")) - float(Input.is_action_pressed("down"))
	strafe = float(Input.is_action_pressed("use")) - float(Input.is_action_pressed("strafe_left"))


## W / S move the throttle; it stops at zero on the way through (a detent:
## let go and press again to go on into reverse, or back to ahead), and a
## nudge left near zero snaps to it - stopping is one press, not a balancing act.
var _detent := false
const SNAP := 0.06


func _set_throttle(t: float, delta: float) -> void:
	if absf(t) < 0.05:
		_detent = false
		if absf(throttle) < SNAP:
			throttle = 0.0
		return
	if _detent:
		return
	var was := throttle
	throttle = clampf(throttle + t * delta * 0.7, -REVERSE, 1.0)
	if (was > 0.0 and throttle <= 0.0) or (was < 0.0 and throttle >= 0.0):
		throttle = 0.0
		_detent = true


func speed() -> float:
	return velocity.length()


## The engines' glow and plumes follow the thrust.
func _engines(_delta: float) -> void:
	if _headless:
		return   # (no picture: and the dummy renderer can't hold instance parameters)
	var k := clampf(absf(throttle) * (1.6 if boosting else 1.0), 0.05, 1.6)
	if state == "landed":
		k = 0.0
	elif state == "landing" or state == "takeoff":
		k = 0.7
	elif cruise == 2:
		k = 2.2
	elif cruise == 1:
		k = 0.6 + cruise_t / CRUISE_CHARGE
	var th: Vector3 = (load("res://scripts/world/life/more_clips.gd") as GDScript).call("thrust", "fx_thrust", k)   # (the engine glow clip saved in the Animation editor: size, brightness, length; ONE - today's)
	var tuned := th != Vector3.ONE
	for g: MeshInstance3D in _glows:
		g.set_instance_shader_parameter("level", k * th.y)
		if tuned or g.scale != Vector3.ONE:
			g.scale = Vector3.ONE * th.x
	for h: Node3D in _plumes:
		h.scale = Vector3(th.x, th.x, (0.3 + k * 1.4) * th.z)
		(h.get_meta("mesh") as MeshInstance3D).set_instance_shader_parameter("level", k * th.y)
	# (its manoeuvring thrusters - ship_thrusters.gd: flown, the thrust you ask for up, down and to the sides; landing
	# and lifting off, read from how it moves)
	var push := Vector3(strafe, lift, 0.0) if state == "fly" else Vector3.INF
	load("res://scripts/world/models/ship_thrusters.gd").drive(self, _delta, push)


# --- The hull ------------------------------------------------------------------

var _hull: Node3D
var interior: Node3D            # (its insides: CosmosShipInterior - the Atrapos's; a fitted hull's, your_hull_interior.gd)
const FITTED := "res://scripts/world/player/your_hull_interior.gd"


func _build() -> void:
	var sp := _wanted_spec()
	set_meta("hull_spec", sp)
	set_meta("hull_plan", str(sp))
	_accent = Galaxy.empire_color(Galaxy.HOME_EMPIRE)
	if not bool(sp["minoan"]):
		_build_fitted(sp)
		return
	_hull = Node3D.new()
	_hull.name = "Hull"
	add_child(_hull)
	# The hull: a Minoan armoured hauler (MinoanShip - one mesh, its windows apart) - made on a
	# worker; till it's in, a plain stand-in its size (never waited for: the game comes in at once).
	if hull_ready():
		_body()
	else:
		var box := BoxMesh.new()
		box.size = Vector3(11.0, 7.0, 52.0)
		_stand_in = _add(box, EmpireKit.mat("hull"))
		_stand_in.name = "StandIn"
	var nz: Array = []
	for nc: Vector2 in MinoanShip.NACELLES:
		nz.append([nc.x, nc.y, MinoanShip.NOZZLE_Z, MinoanShip.NACELLE_R])
	_nozzles(nz)
	# The walkable inside (CosmosShipInterior); its landing legs are the hull's own parts (ShipRig).
	interior = CosmosShipInterior.new()
	add_child(interior)
	if CosmosShipInterior.dress_ready() and not (cosmos != null and cosmos.has_meta("ship_rooms_later")):   # (a game's build: its own step - parts_in)
		interior.build(_accent)
	set_legs(false)
	_gear_k = 0.0


## A glow and a plume at each nozzle ([x, y, z, radius]... - ship space) on the hull.
func _nozzles(nz: Array) -> void:
	_glows = []
	_plumes = []
	for e: Array in nz:
		var r := float(e[3])
		var g := MeshInstance3D.new()
		g.mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("card", Vector2.ONE * r * 2.4)   # (a level-0 quad object)
		g.material_override = _engine_mat(true)
		g.position = Vector3(float(e[0]), float(e[1]), float(e[2]) - 0.2)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hull.add_child(g)
		_glows.append(g)
		var plume_h := 16.0 * r / MinoanShip.NACELLE_R
		var holder := Node3D.new()
		holder.position = Vector3(float(e[0]), float(e[1]), float(e[2]) - 0.3)
		_hull.add_child(holder)
		var p := MeshInstance3D.new()
		p.mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("tube", 8, r * 0.75, 0.1, plume_h, 1, true)   # (ECurve: a ring of 8 on arcs)
		p.material_override = _engine_mat(false)
		p.rotation.x = -PI * 0.5
		p.position = Vector3(0, 0, plume_h * 0.5)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(p)
		holder.set_meta("mesh", p)     # (the plume's instance parameter lives on the mesh)
		_plumes.append(holder)


var _accent := Color.WHITE
var _stand_in: MeshInstance3D = null


## The hull's real mesh (its arrays made on a worker).
func _body() -> void:
	if fitted():
		_fitted_body()
		return
	var ms := MinoanShip.meshes()
	var body := _add(ms["full"], EmpireKit.mat("hull"))
	body.name = "Body"
	LodDriver.bind(body)   # (its levels' slide measured from its box: LodMorph)
	var gm := _add(ms["glass"], EmpireKit.canopy())
	gm.name = "Windows"
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ShipRig.attach(_hull, body, ms)   # (its legs: swung out of their bays when it lands)
	_gear_shown = -1.0
	if _stand_in:
		_stand_in.queue_free()
		_stand_in = null


## (Each frame till they're in) The hull and the rooms put in as their workers finish -
## or now, waited for (`now`: you're boarding, a save resumed aboard).
func parts_in(now := false) -> bool:
	start_hull(true)   # (not started yet - no ship till now: soon, then)
	if fitted():
		if _stand_in and (now or _fitted_ready(hull_spec())):
			_fitted_body()
		if interior != null and interior.has_method("finish_now") and not bool(interior.get("built")) and now and interior.get("ship") != null:
			interior.call("finish_now")
		return _stand_in == null and interior != null and bool(interior.get("built"))
	CosmosShipInterior.start_dress(true)
	if _stand_in and (now or hull_ready()):
		_body()
	if interior and not interior.built and (now or CosmosShipInterior.dress_ready()):
		interior.build(_accent)
	return _stand_in == null and interior != null and interior.built


## The hull's mesh data (MinoanShip.build), made once a run - on a worker from
## the title (CosmosWarm starts it), else here.
static var _arrays := {}
static var _arrays_task := -1


static func start_hull(soon := false) -> void:
	if _arrays.is_empty() and _arrays_task < 0:
		_arrays_task = Jobs.add(func(): _arrays = MinoanShip.build(), soon, "ship hull")   # (soon: your ship's here - not behind the low-priority queue)
	var sp := _wanted_spec()
	if not bool(sp["minoan"]):
		_fitted_ready(sp)   # (another design's: its hull's build started too - EmpireHulls)


static func hull_ready() -> bool:
	return not _arrays.is_empty() or (_arrays_task >= 0 and Jobs.done(_arrays_task))


## Its build collected if it was started (leaving the game: no task left in the pool).
static func finish_tasks() -> void:
	if _arrays_task >= 0:
		Jobs.wait(_arrays_task)
		_arrays_task = -1


static func hull_arrays() -> Dictionary:
	start_hull()
	if _arrays_task >= 0:
		Jobs.wait(_arrays_task)
		_arrays_task = -1
	return _arrays


## Legs and ramp down (landed) or up (flying): the legs swing out of their bays over a couple of seconds.
func set_legs(down: bool) -> void:
	_gear_to = 1.0 if down else 0.0
	if interior:
		interior.set_ramp(down)


var _gear_to := 0.0     # (where the legs are going: 0 up, 1 down)
var _gear_k := 0.0
var _gear_shown := -1.0


func _gear_step(delta: float) -> void:
	_gear_k = move_toward(_gear_k, _gear_to, delta * 0.5)
	if fitted():   # (another design's hull: its door lets down as the ramp - a part of the hull's rig too)
		var now := Vector2(_gear_k, float(interior.get("door_t")) if interior != null else 0.0)
		if now != get_meta("rig_shown", Vector2(-1, -1)) and _hull != null and _hull.has_meta("rig"):
			set_meta("rig_shown", now)
			ShipRig.pose(_hull, now.x, now.y)
	elif _gear_k != _gear_shown and _hull != null and _hull.has_meta("rig"):
		_gear_shown = _gear_k
		ShipRig.pose(_hull, _gear_k, 0.0)
	if _gear_k > 0.0:
		ShipRig.turn(_hull, delta)   # (landed: its radar turning)


# --- The cargo hatch (CargoHatch: its leaf, its state in metas) ------------------------------------------

## Its lay's hatch ({z0, z1, y0, y1, x} - the hull's, MinoanShip/ShipKit; its constants' till the hull's in).
func _hatch() -> Dictionary:
	if fitted():
		return ShipRig.layout(self).get("hatch", {})   # (its design's - {} a small one: none)
	var h: Dictionary = ShipRig.layout(_hull).get("hatch", {}) if _hull else {}
	if h.is_empty():
		var zc := MinoanShip.CARGO
		h = {"z0": zc - ShipKit.HATCH_W * 0.5, "z1": zc + ShipKit.HATCH_W * 0.5, "y0": CosmosShipInterior.FLOOR, "y1": CosmosShipInterior.FLOOR + ShipInteriorLook.hatch_height(), "x": MinoanShip.flank_x(zc)}
	return h


## Its cargo hatch's points (ship space): {at, out, w, h, lip, inside} - CargoHatch.door_of.
func cargo_door() -> Dictionary:
	if fitted():
		var hh := _hatch()
		if hh.is_empty():
			return {}
		var ok: bool = interior != null and bool(interior.get("ok"))
		var hx: float = float(interior.call("_hw_at", (float(hh["z0"]) + float(hh["z1"])) * 0.5)) + 0.12 if ok else float(hh["x"]) - 1.4
		return load("res://scripts/world/models/cargo_hatch.gd").door_of(hh, hx)
	return load("res://scripts/world/models/cargo_hatch.gd").door_of(_hatch(), float(ShipInteriorLook.ROOMS[ShipInteriorLook.LOWER[0]][1]))


## Its cargo hatch opened (its leaf down level: a lip) or shut.
func set_cargo_open(open: bool) -> void:
	set_meta("cargo_to", 1.0 if open else 0.0)


## How open its cargo hatch is (0 shut .. 1 open).
func cargo_open_k() -> float:
	return float(get_meta("cargo_k", 0.0))


func _cargo_step(delta: float) -> void:
	if _hull and _stand_in == null:
		var h := _hatch()
		if not h.is_empty():
			load("res://scripts/world/models/cargo_hatch.gd").step(self, _hull, h, str(hull_spec().get("emp", "")) if fitted() else "", delta)


## The doorway through the tail (ship space) while the door's open - its hull's solid
## (CosmosHullGrid) cut there, as the inside's door is; else none.
func door_box() -> AABB:
	if interior == null or float(interior.get("door_t")) < 0.3:
		return AABB()
	if fitted():
		return interior.get("door") if bool(interior.get("ok")) and float(interior.get("door_t")) > 0.5 else AABB()
	var lo := Vector3(-MinoanShip.DOOR[0], CosmosShipInterior.FLOOR - 0.4, float(CosmosShipInterior.RAMP[1]) - 1.5)
	var hi := Vector3(MinoanShip.DOOR[0], float(MinoanShip.DOOR[2]) + 0.25, float(CosmosShipInterior.RAMP[1]) + 40.0)
	return AABB(lo, hi - lo)


func _engine_mat(glow: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/world/engine.gdshader")
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("tint", Color(0.45, 0.75, 1.0))
	return m


func _add(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	(_hull if _hull else self).add_child(mi)
	return mi


# --- The hull you fly: your design's (ShipDesigns.hull_of) - made again in place when you buy another ------------------

## The hull design `id` is built as (ShipDesigns.hull_of - the same as whoever else flies it): the Atrapos's hand-made
## one (MinoanShip) for a design whose "hull" is "minoan", for no ship and for one the catalogue doesn't know; else its
## empire's (EmpireHulls) at its class's size.
static func spec_of(id: String) -> Dictionary:
	var d := Shipyard.design_id(id)   # ("" and the old "player": the Atrapos)
	if not ShipDesigns.types().has(d):
		return {"emp": "minoa", "kind": "trader", "reach": MinoanShip.LENGTH * 0.5, "variant": 0, "minoan": true}
	return ShipDesigns.hull_of(d)


## The hull of the design you own now.
static func _wanted_spec() -> Dictionary:
	var d: Node = CosmosGame.data
	return spec_of(str(d.get("ship_class")) if d != null else "")


## The hull it's built as now ({emp, kind, reach, variant, minoan}).
func hull_spec() -> Dictionary:
	return get_meta("hull_spec", spec_of(""))


## Another design's hull than the Atrapos's (its insides fitted to it: your_hull_interior.gd)?
func fitted() -> bool:
	return not bool(hull_spec().get("minoan", true))


## (EmpireHulls' kind: a courier's, an explorer's "shuttle" wears its trader's design - CosmosHull.DESIGN.)
static func _design_kind(sp: Dictionary) -> String:
	return str(CosmosHull.DESIGN.get(str(sp["kind"]), str(sp["kind"])))


## Is the hull of `sp` made (its build started on a worker if not)?
static func _fitted_ready(sp: Dictionary) -> bool:
	return EmpireHulls.ready(str(sp["emp"]), _design_kind(sp), float(sp["reach"]))


## Its middle over the ground, landed (on its legs): the Atrapos's GEAR, another's by its design (ShipKit's lay.ground).
func gear_h() -> float:
	return float(get_meta("gear_h", GEAR))


## Its bumps' radius (HULL_R: the Atrapos's).
func hull_r() -> float:
	return float(get_meta("hull_r", HULL_R))


## How long a pad it needs (the Atrapos's 62 m; another's as long as an NPC of its size needs - CosmosNpcShip).
func pad_need() -> float:
	return float(get_meta("pad_need", HULL_R * 2.6))


## The camera's distance behind it, by its size (CosmosCam: 1 the Atrapos's).
func cam_scale() -> float:
	return float(get_meta("cam_scale", 1.0))


## The pilot's eyes, seated (ship space - CosmosCam's cockpit).
func pilot_eye() -> Vector3:
	if not fitted():
		return ShipInteriorLook.PILOT_EYE
	if interior != null and bool(interior.get("ok")):
		return (interior.call("seat_at") as Vector3) + Vector3(0, 1.25, 0)
	var lay := ShipRig.layout(self)
	if lay.has("pilot"):   # (the bridge's seat under the canopy - EmpireHulls._bridge)
		return lay["pilot"]
	var b := _hull_box()
	return Vector3(0, b.position.y + b.size.y * 0.7, b.position.z + b.size.z * 0.15)


## The ramp's lay ([its hinge's z, the deck's height there, its length, its half width] - ship space): cw_foot's
## where-it-meets-the-ground.
func ramp_geom() -> Array:
	if fitted():
		var d := ramp_info()
		if not d.is_empty():
			return [float(d["z"]), float(d["sill"]), float(d["len"]), float(d["hw"])]
	return [float(CosmosShipInterior.RAMP[1]), CosmosShipInterior.FLOOR, float(CosmosShipInterior.RAMP[2]), float(CosmosShipInterior.RAMP[0])]


## Its landing legs' feet (ship space): solid to a walker outside.
func leg_feet() -> Array:
	if fitted():
		var out: Array = []
		for l: Array in ShipRig.layout(self).get("legs", []):
			out.append(l[0])
		return out
	return [Vector3(0, 0, -18), Vector3(-5.5, 0, 13), Vector3(5.5, 0, 13)]


## The stern's doorway and its ramp (a fitted hull's design: ShipKit.ramp - as CosmosNpcShip.ramp_info), {} the Atrapos.
func ramp_info() -> Dictionary:
	return ShipRig.layout(self).get("door", {}) if fitted() else {}


## The hull's bounds in its own space (as CosmosNpcShip._hull_box).
func _hull_box() -> AABB:
	var rig := ShipRig.of(self)
	if rig.has("box"):
		return rig["box"]
	var r := float(hull_spec().get("reach", 29.0))
	return AABB(Vector3(-r * 0.3, -r * 0.15, -r), Vector3(r * 0.6, r * 0.3, r * 2.0))


## A fitted hull: its design's, placed - else a stand-in its size till its build's in (parts_in, _hull_heal).
func _build_fitted(sp: Dictionary) -> void:
	interior = (load(FITTED) as GDScript).new()
	interior.name = "Interior"
	add_child(interior)
	if _fitted_ready(sp):
		_fitted_body()
	else:
		_hull = Node3D.new()
		_hull.name = "Hull"
		add_child(_hull)
		var r := float(sp["reach"])
		var box := BoxMesh.new()
		box.size = Vector3(r * 0.35, r * 0.22, r * 1.8)
		_stand_in = _add(box, EmpireKit.mat("hull", str(sp["emp"])))
		_stand_in.name = "StandIn"
	set_legs(false)
	_gear_k = 0.0


## The design's hull put on (EmpireHulls.place - as an NPC's is), its nozzles lit, its size's numbers set, its insides
## fitted to it (on a worker).
func _fitted_body() -> void:
	var sp := hull_spec()
	var old := get_node_or_null("Hull")
	if old:
		old.name = "HullGone"
		remove_child(old)
		old.queue_free()
	_stand_in = null
	var emp := str(sp["emp"])
	EmpireHulls.place(self, emp, _design_kind(sp), float(sp["reach"]), int(sp["variant"]))
	_hull = get_node("Hull")
	_nozzles(EmpireHulls.engines_of(self))
	reach = float(sp["reach"])
	var lay := ShipRig.layout(self)
	var box := _hull_box()
	set_meta("gear_h", -float(lay["ground"]) if lay.has("ground") else -box.position.y + clampf(reach * 0.04, 1.2, 4.0))
	set_meta("hull_r", reach * 0.83)
	set_meta("pad_need", reach * 1.7)
	set_meta("cam_scale", clampf(reach / (MinoanShip.LENGTH * 0.5), 0.55, 3.5))
	set_meta("cam_reach", reach * 2.2)
	set_meta("muzzle_x", maxf(box.size.x * 0.4, 1.5))
	set_meta("muzzle_z", minf(8.0, reach * 0.3))
	if has_meta("rig_shown"):
		remove_meta("rig_shown")
	if interior == null:
		interior = (load(FITTED) as GDScript).new()
		add_child(interior)
	interior.call("setup", self, emp)


## (Each frame) The hull of the design you own: its parts put in as their workers finish; another design bought (or the
## hull's code changed - hull_watch.gd) - made again in place, once its hull's made (the old one flown till then).
func _hull_heal(delta: float) -> void:
	if _stand_in != null or (not fitted() and interior != null and not bool(interior.get("built"))):
		parts_in()
	var t := float(get_meta("heal_t", 0.0)) - delta
	if t > 0.0:
		set_meta("heal_t", t)
		return
	set_meta("heal_t", 0.5)
	if CosmosGame.data == null:
		return
	if not has_meta("hull_plan"):   # (built by older code: the Atrapos's hull)
		set_meta("hull_spec", spec_of(""))
		set_meta("hull_plan", str(spec_of("")))
	var sp := _wanted_spec()
	if str(sp) == str(get_meta("hull_plan")):
		return
	if bool(sp["minoan"]):
		start_hull(true)
		if not hull_ready():
			return
	elif not _fitted_ready(sp):
		return
	rebuild()


## Made again in place as the design you own now has it: the hull, its nozzles, its insides - landed or docked, it stays
## so (on its legs, its ramp as it was, its middle at the new hull's height); you aboard are walked off first (landed:
## onto the ground or the port's floor at the foot of its ramp; in flight: aboard the new one, by its pilot's seat).
func rebuild() -> void:
	var c: Node = cosmos
	var w: Node3D = c.get("walker") if c else null
	var aboard: bool = w != null and is_instance_valid(w) and interior != null and w.get("deck") == interior
	var landed := state != "fly"
	var old_gear := gear_h()
	var was_open: bool = interior != null and bool(interior.get("want_open"))
	var door: float = float(interior.get("door_t")) if interior != null else 0.0
	if aboard and landed:
		var at: Vector3 = interior.to_global(interior.call("ramp_foot") + Vector3(0, 0, 2.5))
		w.global_position = at
		var hg: Node3D = c.get("hangar")
		if bool(c.get("docked")) and hg != null and is_instance_valid(hg):
			w.call("set_deck", hg)
		else:
			var pl: Node3D = c.call("planet_below", at, 120.0)
			w.set("planet", pl)
			w.call("set_deck", null)
			if pl != null:
				var l := pl.to_local(at)
				w.global_position = pl.to_global(l.normalized() * (float(pl.get("radius")) + float(w.call("floor_at", l)) + 0.05))
	var wd: Node = c.get("world") if c else null
	if wd != null and interior != null:
		for x in wd.get_children():   # (one let go this frame - up into the seat - still on the old decks: off them)
			if x is CosmosWalker and x != w and x.get("deck") == interior:
				x.set("deck", null)
	for n: Node in [interior, get_node_or_null("Hull")]:
		if n != null and is_instance_valid(n):
			n.name = str(n.name) + "Gone"
			remove_child(n)
			n.queue_free()
	interior = null
	_hull = null
	_stand_in = null
	_glows = []
	_plumes = []
	for k in ["hold_slots", "hold_aisle", "hold_count", "hold_units", "container_drop", "hull_grid", "hull_grid_key", "cargo_k", "cargo_to",
			"rig_shown", "gear_h", "hull_r", "pad_need", "cam_scale", "muzzle_x", "muzzle_z"]:
		if has_meta(k):
			remove_meta(k)
	reach = 18.0
	set_meta("cam_reach", 60.0)
	_build()
	parts_in(aboard)
	if landed:   # (on its legs as it was, its middle where the new hull's legs hold it)
		var dy := gear_h() - old_gear
		global_position += global_basis.y * dy
		_land_to.origin += _land_to.basis.y * dy
		_land_from.origin += _land_from.basis.y * dy
		_gear_to = 1.0
		_gear_k = 1.0
		interior.set("ramp_end_y", -gear_h())
	interior.call("set_ramp", was_open)
	interior.set("door_t", door)
	interior.set("ramp_t", door)
	interior.set("ramp_down", door >= 0.99)
	if c and c.has_method("_cargo_units") and CosmosGame.data != null:
		interior.call("stack_cargo", int(c.call("_cargo_units")))
	if aboard and not landed:
		w.global_position = interior.to_global(seat_point() + Vector3(0, 0, 1.6))
		w.call("set_deck", interior)


## The pilot's seat (ship space, its deck's floor under it).
func seat_point() -> Vector3:
	if interior != null and interior.has_method("seat_at"):
		return interior.call("seat_at")
	return CosmosShipInterior.SEAT
