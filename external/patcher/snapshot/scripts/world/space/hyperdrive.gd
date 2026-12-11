extends Node
## Your ship's hyperdrive - the jump to another star (a child of Cosmos, "Hyperdrive":
## Cosmos._hyperdrive() makes it if missing; no class name - loaded by path, so it
## hot-reloads). Not the Hyperion drive (J: across a system) - this one leaves it.
##
## The jump key (Keybinds "hyperjump", Shift + J; the galaxy map's JUMP button) jumps to
## the star set as the drive's target (Galaxy.jump_target: picked in the HUD's
## navigation list or on the galaxy map, or the next star of your route on arriving)
## if it's within your ship's jump range (Shipyard.jump_range: its hull, the engines'
## upgrades) and the tank holds the fuel it burns (Shipyard.jump_fuel - by distance).
## The jump: CHARGE seconds of charge-up - a countdown on the HUD, the drive's hum
## building, the ship turning onto the star - then a flash and the tunnel
## (hyper_tunnel.gd: over the scene change, on the root) while the next system is
## built behind it (Cosmos.jump - LoadVeil); there, the tunnel breaks into the new
## star's light (arrived(), from the new Cosmos) and the ship is out, clear of the
## star, facing it (Cosmos._place_ship). The key again while charging: called off.
## The traders' jumps: npc_flash - a flash of their own at their exits.

const CHARGE := 5.0              # s: the charge-up
const TURN := 0.9                # rad/s: the ship coming round onto the star
const HUM_FROM := -34.0          # dB: the hum at the charge's start ...
const HUM_TO := -6.0             # ... and at its end
const FLASH_LIFE := 1.1          # s: a trader's jump flash
const FLASH_SHADER := "res://shaders/world/jump_flash.gdshader"
const TUNNEL := "res://scripts/world/space/hyper_tunnel.gd"
## Clear of a world's air by this much (m) to jump.
const CLEAR_AIR := 2000.0

var cosmos: Node
var state := ""                  # "" idle, "charge"
var to := ""                     # (the star it's charging for)
var t := 0.0
var _hum: AudioStreamPlayer
static var _flash_mat: ShaderMaterial
static var _flash_mesh: Mesh


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if not InputMap.has_action("hyperjump"):
		Keybinds.load_binds()   # (a live reload: the new actions into the InputMap)


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey or ev is InputEventJoypadButton) or not ev.is_pressed() or ev.is_echo():
		return
	if Keybinds.pressed(ev, "hyperjump"):
		get_viewport().set_input_as_handled()
		if state == "charge":
			cancel("Hyperdrive jump called off")
		else:
			engage()


## Why the drive can't jump to `id` now ("" if it can): in words for the HUD.
func refuse(id: String) -> String:
	if id == "" or not Galaxy.SYSTEMS.has(id):
		return "No star targeted - pick one in the navigation list or on the galaxy map"
	if cosmos == null or not cosmos.built or cosmos._jumping:
		return "The hyperdrive isn't ready"
	if id == cosmos.system_id:
		return "You're in the %s system already" % Galaxy.SYSTEMS[id]["name"]
	var ship: Node3D = cosmos.ship
	if cosmos.walker != null or ship == null or cosmos.riding() != null:
		return "The hyperdrive answers only from the pilot's seat"
	if cosmos.docked or str(ship.get("state")) != "fly":
		return "The hyperdrive engages only in flight - take off first"
	for pl in cosmos.planets:
		if is_instance_valid(pl) and pl.global_position.distance_to(ship.global_position) < pl.atmo_radius + CLEAR_AIR:
			return "Too deep in %s's pull - climb clear of it to jump" % cosmos.label_of(pl)
	var d := Galaxy.ly(cosmos.system_id, id)
	var reach := Galaxy.player_reach()
	if d > reach:
		return "%s is %.1f ly away - beyond your drive's %.1f ly. Plot a route on the galaxy map" % [Galaxy.SYSTEMS[id]["name"], d, reach]
	var need := Galaxy.jump_fuel(d)
	var have: float = CosmosGame.data.fuel_level() if is_instance_valid(CosmosGame.data) else need
	if have < need:
		return "Not enough fuel - the jump to %s burns %.1f, the tank holds %.1f" % [Galaxy.SYSTEMS[id]["name"], need, have]
	return ""


## The jump key: the charge-up toward `id` (else the drive's target). False (and the
## HUD says why) if it can't.
func engage(id := "") -> bool:
	if id == "":
		id = Galaxy.jump_target()
	var why := refuse(id)
	if why != "":
		_say(why, 4.0)
		return false
	var comp: Variant = cosmos.get("_computer")
	if comp is Control and (comp as Control).visible and comp.has_method("close"):
		comp.close()   # (from the galaxy map: back to the cockpit for the charge)
	Galaxy.set_jump_target(id)
	to = id
	state = "charge"
	t = 0.0
	var ship = cosmos.ship
	if ship.cruise != 0:
		ship._drop_cruise(ship.velocity.length())   # (out of the Hyperion drive: one drive at a time)
	_hum_start()
	_say("Hyperdrive charging - jump to %s, %.1f ly" % [Galaxy.SYSTEMS[id]["name"], Galaxy.ly(cosmos.system_id, id)], 3.0)
	_charge_ui()
	return true


func cancel(why := "") -> void:
	state = ""
	to = ""
	if _hum:
		_hum.stop()
	var ui := _charge_ui(false)
	if ui:
		ui.queue_free()
	if why != "":
		_say(why, 3.0)


func _process(delta: float) -> void:
	if state != "charge":
		return
	t += delta
	var why := refuse(to)
	if why != "":
		cancel("Jump called off - " + why.to_lower())
		return
	var ship: Node3D = cosmos.ship
	var k := clampf(t / CHARGE, 0.0, 1.0)
	# The ship comes round onto the star (where it lies across the galaxy, from here).
	var f := -ship.global_basis.z
	var want := heading(to)
	var ang := f.angle_to(want)
	if ang > 0.001:
		var axis := f.cross(want)
		if axis.length() < 0.001:
			axis = ship.global_basis.y
		ship.global_basis = (Basis(axis.normalized(), minf(ang, TURN * (0.4 + k) * delta)) * ship.global_basis).orthonormalized()
	if _hum:
		_hum.volume_db = lerpf(HUM_FROM, HUM_TO, k)
		_hum.pitch_scale = lerpf(0.55, 1.35, k * k)
	var ui := _charge_ui(false)
	if ui:
		ui.queue_redraw()
	if t >= CHARGE and ang < 0.25:
		_jump()


## The way to star `id` from here, in the system's frame (the galaxy's own axes: its
## plane the system's).
func heading(id: String) -> Vector3:
	var g: Vector3 = (Galaxy.SYSTEMS[id]["pos3"] as Vector3) - (Galaxy.SYSTEMS[cosmos.system_id]["pos3"] as Vector3)
	return g.normalized() if g.length() > 0.01 else Vector3.FORWARD


## The charge done: the fuel burnt, the flash and the tunnel - the next system built under it.
func _jump() -> void:
	var id := to
	var d := Galaxy.ly(cosmos.system_id, id)
	if is_instance_valid(CosmosGame.data):
		CosmosGame.data.use_fuel(Galaxy.jump_fuel(d))
	cancel()
	tunnel(id)
	GameLog.post("Hyperdrive jump: %s to %s, %.1f ly" % [Galaxy.system(cosmos.system_id).get("name", "?"), Galaxy.SYSTEMS[id]["name"], d], "info")
	var tw := get_tree().create_timer(0.14)   # (the flash white over the old system first)
	tw.timeout.connect(func():
		if is_instance_valid(cosmos):
			cosmos.jump(id))


## The tunnel round you (a jump of yours, or a ride's): over the scene change, till
## the next system's built (arrived()).
func tunnel(id: String) -> CanvasLayer:
	if cosmos and cosmos.get("dry_run"):
		return null
	var d := Galaxy.ly(cosmos.system_id, id) if cosmos else 0.0
	return (load(TUNNEL) as GDScript).start(get_tree(), str(Galaxy.SYSTEMS.get(id, {}).get("name", id)), d)


## The new system built (Cosmos, at the end of its build): a tunnel running breaks
## into this star's light.
func arrived() -> void:
	var tn: CanvasLayer = (load(TUNNEL) as GDScript).running(get_tree())
	if tn == null:
		return
	var col := Color(1.0, 0.92, 0.75)
	if cosmos and cosmos.star:
		col = cosmos.star.color
	tn.finish(col)


func _say(text: String, secs: float) -> void:
	if cosmos and cosmos.hud:
		cosmos.hud.flash(text, secs)


func _hum_start() -> void:
	if _hum == null:
		var path := "res://sounds/space/hyperdrive_hum_1.ogg"
		if not ResourceLoader.exists(path):
			return
		var st: AudioStream = (load(path) as AudioStream).duplicate()
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		_hum = AudioStreamPlayer.new()
		_hum.name = "Hum"
		_hum.stream = st
		_hum.bus = Sfx.BUS
		add_child(_hum)
	_hum.volume_db = HUM_FROM
	_hum.pitch_scale = 0.55
	_hum.play()


# --- The countdown on the HUD ---------------------------------------------------------

## The charge's panel on the HUD ("JumpCharge": made if `make` and missing).
func _charge_ui(make := true) -> Control:
	if cosmos == null or cosmos.hud == null:
		return null
	var c := cosmos.hud.get_node_or_null("JumpCharge") as Control
	if c == null and make:
		c = Control.new()
		c.name = "JumpCharge"
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cosmos.hud.add_child(c)
		c.draw.connect(func(): _draw_charge(c))
	return c


func _draw_charge(c: Control) -> void:
	if state != "charge" or not Galaxy.SYSTEMS.has(to):
		return
	var font := NeonTheme.heavy_font()
	var k := clampf(t / CHARGE, 0.0, 1.0)
	var left := maxf(CHARGE - t, 0.0)
	var w := 420.0
	var mid := Vector2(c.size.x * 0.5, c.size.y * 0.24)
	var acc := NeonTheme.CYAN
	var warm := Color(1.0, 0.72, 0.35)
	var fs := maxi(Settings.MIN_FONT, 16)
	var big := 44
	var head := "HYPERDRIVE  ·  %s  ·  %.1f LY" % [str(Galaxy.SYSTEMS[to]["name"]).to_upper(), Galaxy.ly(cosmos.system_id, to)]
	c.draw_string(font, mid + Vector2(-w * 0.5, -40), head, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(acc, 0.95))
	c.draw_string(font, mid + Vector2(-w * 0.5, 14), "%.1f" % left, HORIZONTAL_ALIGNMENT_CENTER, w, big, acc.lerp(warm, k))
	var bar := Rect2(mid + Vector2(-w * 0.5, 30), Vector2(w, 6))
	c.draw_rect(bar, Color(NeonTheme.BG, 0.6))
	c.draw_rect(Rect2(bar.position, Vector2(w * k, 6)), acc.lerp(warm, k))
	c.draw_rect(bar.grow(2), Color(acc, 0.55), false, 1.0)
	var sub := "ALIGNING" if k < 1.0 else "JUMP"
	c.draw_string(font, mid + Vector2(-w * 0.5, 58), sub, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(NeonTheme.TEXT_DIM, 0.9))


# --- The traders' jumps ----------------------------------------------------------------

## A ship's hyperdrive flash at `at` (world): out of the system or into it - its way
## `fwd`, its size `size` (m). Shared mesh and material (one instance uniform each).
func npc_flash(at: Vector3, fwd: Vector3, size: float) -> void:
	if cosmos == null or cosmos.world == null or DisplayServer.get_name() == "headless":
		return
	if _flash_mat == null:
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = load(FLASH_SHADER)
		_flash_mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("card", Vector2(2, 2))   # (a level-0 quad object)
	var m := MeshInstance3D.new()
	m.mesh = _flash_mesh
	m.material_override = _flash_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 1000.0
	cosmos.world.add_child(m)
	m.global_position = at
	m.scale = Vector3.ONE * maxf(size * 7.0, 160.0)
	var cam := get_viewport().get_camera_3d()
	var sd := Vector3(1, 0, 0)
	if cam:
		sd = cam.global_basis.inverse() * fwd
		var dist := cam.global_position.distance_to(at)
		if dist < 40000.0:
			Sfx.play("space/jump", -4.0 - dist / 2500.0, 0.08)
	m.set_instance_shader_parameter("streak_dir", sd)
	m.set_instance_shader_parameter("k", 0.0)
	var tw := m.create_tween()
	tw.tween_method(func(v: float): m.set_instance_shader_parameter("k", v), 0.0, 1.0, FLASH_LIFE)
	tw.tween_callback(m.queue_free)
