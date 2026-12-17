class_name CosmosCam
extends Camera3D
## The third-person camera of the 3D game (Cosmos): behind and above the
## ship, turning after it a moment late (you see the ship bank and pitch),
## widening its view with speed. The wheel pulls it in and out (gliding there); one notch in past the
## nearest and you're in the pilot's seat - first person from the cockpit, the view turning with the ship
## (the right button looks round, let go: ahead again); a notch out, behind it again. On foot the same:
## in past the nearest, through your own eyes (the head hidden, the arms and the rifle still there).
## Holding the right button looks round the ship with the mouse (let go: it swings back).
## It never dips under the ground. (Its newer state in metas - live code: "fp_ship", "fp_foot", "zoom_s"...)

const OFFSET := Vector3(0.0, 13.0, 54.0)   # (the ship's ~49 m long)
const LOOK_AHEAD := 70.0
## How high over the ship the camera aims (in OFFSET.y): the ship low in the view, clear of the
## centre's reticle - about a quarter of the screen's height under the middle (was 0.35: ~an eighth).
const LOOK_UP := 1.85

const ZOOM_HOME := 1.35        # (the wheel's zoom to start with - and after a middle click)
const FOOT_ZOOM_HOME := 1.0
const ZOOM_MIN := 0.45         # (the nearest behind the ship; a notch in past it: the cockpit)
const FOOT_ZOOM_MIN := 0.4     # (the nearest over your shoulder; a notch in past it: your own eyes)
const FP_FOV := 78.0           # (the cockpit's view: wide - the canopy's panorama)
const FOOT_FP_FOV := 74.0
const EASE_OUT := 2.5          # m/s at the least: the camera on foot easing back out after it was drawn in (in: at once)

var target: Node3D
var zoom := ZOOM_HOME
var zoom_max := 4.0               # (a big ship watched from its passenger seat: further out)
var cosmos: Node
var _q := Quaternion.IDENTITY
var _look := Vector2.ZERO       # free look (yaw, pitch)
var free_look := false          # (watching a ship you're aboard from its passenger seat: the mouse turns the view round it, as on foot - and it stays)
var _fov := 70.0
## On foot (stage 2): the walker it orbits instead of the ship - the mouse
## turns the view round it (its `heading`) and up and down.
var walker: Node3D = null
var foot_zoom := FOOT_ZOOM_HOME
var _pitch := 0.25


func _ready() -> void:
	near = 0.25
	far = 600000.0
	fov = 70.0
	if target:
		_q = target.global_basis.get_rotation_quaternion()


func _unhandled_input(event: InputEvent) -> void:
	if walker:
		if event is InputEventMouseMotion and (cosmos.mouse_steers() if cosmos else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
			# (drawn in - down the sights, a scope - the mouse turns the view less, by the field: the same feel on screen at
			# every zoom; then the player's speed and acceleration (Settings.MOUSE: the normal view's and the scope's,
			# blended as the scope comes up); the turn is kept and laid on in _look_ease, as smoothly as they set)
			var zk := clampf(fov / (FOOT_FP_FOV if first_person(true) else 68.0), 0.08, 1.0)
			var sk := _scope_k()
			var spd := lerpf(Settings.mouse("look_speed"), Settings.mouse("scope_speed"), sk)
			var acc := lerpf(Settings.mouse("look_accel"), Settings.mouse("scope_accel"), sk)
			var gain := spd * (1.0 + acc * minf((event as InputEventMouseMotion).velocity.length() / 1000.0, 3.0))
			var iy := -1.0 if Settings.mouse("invert_y") > 0.5 else 1.0
			set_meta("look_pend", (get_meta("look_pend", Vector2.ZERO) as Vector2) + Vector2(-event.relative.x * 0.004, event.relative.y * 0.003 * iy) * zk * gain)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				if foot_zoom <= FOOT_ZOOM_MIN + 0.001:
					set_first_person(true, true)   # (in past the nearest: through your own eyes)
				foot_zoom = maxf(FOOT_ZOOM_MIN, foot_zoom / 1.12)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if first_person(true):
					set_first_person(false, true)   # (out of your eyes: over your shoulder, at the nearest)
				else:
					foot_zoom = minf(5.0, foot_zoom * 1.12)
			elif event.button_index == MOUSE_BUTTON_MIDDLE and not _builder_out():
				foot_zoom = FOOT_ZOOM_HOME   # (the middle button: the wheel's zoom back to its start)
				set_first_person(false, true)
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if zoom <= ZOOM_MIN + 0.001 and has_cockpit():
				set_first_person(true, false)   # (in past the nearest: the pilot's seat)
			zoom = maxf(ZOOM_MIN, zoom / 1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if first_person(false):
				set_first_person(false, false)   # (out of the cockpit: behind the ship, at the nearest)
			else:
				zoom = minf(zoom_max, zoom * 1.12)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			zoom = float(get_meta("zoom_home", ZOOM_HOME))   # (the middle button: the wheel's zoom back to its start - the stick centred too, CosmosShip)
			set_first_person(false, false)
	elif event is InputEventMouseMotion and free_look and (cosmos.mouse_steers() if cosmos else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		_look += event.relative * 0.004
		_look.y = clampf(_look.y, -1.3, 1.3)
	elif event is InputEventMouseMotion and Input.is_action_pressed("free_mouse"):
		_look += event.relative * 0.005
		_look.y = clampf(_look.y, -1.2, 1.2)


## The mouse's turn on foot (meta "look_pend", gathered by _unhandled_input): all of it at once, or - through a scope,
## where a twitch of the hand is metres downrange - eased on over a few frames, so the picture glides.
func _look_ease(delta: float) -> void:
	if not has_meta("look_pend"):
		return
	var pend: Vector2 = get_meta("look_pend")
	if walker == null or not is_instance_valid(walker) or pend.length_squared() < 1e-12:
		set_meta("look_pend", Vector2.ZERO)
		return
	var sm := lerpf(Settings.mouse("look_smooth"), Settings.mouse("scope_smooth"), _scope_k())
	var step := pend if sm <= 0.001 else pend * (1.0 - exp(-delta * lerpf(40.0, 5.0, sm)))   # (smoothing 0: at once; 1: a slow glide)
	var u: Vector3 = walker.up()
	walker.heading = walker.heading.rotated(u, step.x).normalized()
	_pitch = clampf(_pitch + step.y, -1.35, 1.25)   # (up to ~77 degrees up: the sky)
	set_meta("look_pend", pend - step)


## How far into a scope's picture you are (0: not aiming a scoped gun, 1: eye to it).
func _scope_k() -> float:
	if walker == null or not is_instance_valid(walker):
		return 0.0
	var SV: GDScript = load("res://scripts/world/player/scope_view.gd")
	var ads := smoothstep(0.0, 1.0, float(walker.get_meta("ads_k", 0.0)))
	return smoothstep(SV.IN_FROM, 1.0, ads) if ads > SV.IN_FROM and SV.zoom_of(walker) > 1.0 else 0.0


## The builder out (on foot): the middle button turns its piece instead.
func _builder_out() -> bool:
	var b = cosmos.get("builds") if cosmos else null
	return b != null and is_instance_valid(b) and b.tool_out()


func _process(delta: float) -> void:
	_look_ease(minf(delta, 0.05))
	follow(minf(delta, 0.05))
	_shaken(minf(delta, 0.05))
	_hull_watch(delta)


## (Once a second) Your ship's hull and rooms made anew if the code shaping them changed (hull_watch.gd - live code).
func _hull_watch(delta: float) -> void:
	var t := float(get_meta("hull_t", 0.0)) - delta
	set_meta("hull_t", t)
	if t > 0.0:
		return
	set_meta("hull_t", 1.0)
	var s: Node = cosmos.get("ship") if cosmos else null
	if s:
		load("res://scripts/world/player/hull_watch.gd").step(s, self)


## A jolt - a slam on the ground near you, thunder on the hull: the view shaken a moment, `amount` 0..1 (fading out
## over ~0.6 s; a bigger one takes over). Turned, not moved: it never shakes into a wall. (Its state a meta: live code.)
func shake(amount: float) -> void:
	set_meta("shake", maxf(float(get_meta("shake", 0.0)), clampf(amount, 0.0, 1.0)))


func _shaken(delta: float) -> void:
	var s := float(get_meta("shake", 0.0))
	if s <= 0.0:
		return
	s = maxf(0.0, s - delta * 1.7)
	set_meta("shake", s)
	var t := Time.get_ticks_msec() * 0.001
	var k := s * s * 0.06   # (radians at most)
	rotate_object_local(Vector3.RIGHT, sin(t * 47.0) * k)
	rotate_object_local(Vector3.UP, sin(t * 39.0 + 1.3) * k * 0.7)


# --- First person: the cockpit (flying), your own eyes (on foot) ---------------------------------

## First person now: `foot` - on foot (through your eyes), else flying (from the pilot's seat).
func first_person(foot := false) -> bool:
	return bool(get_meta("fp_foot" if foot else "fp_ship", false))


## In (or out of) first person; out: back behind at the nearest zoom.
func set_first_person(on: bool, foot := false) -> void:
	set_meta("fp_foot" if foot else "fp_ship", on)
	if not on and foot:
		_show_head(true)


## Seated in the cockpit, looking out (not on foot).
func in_cockpit() -> bool:
	return walker == null and first_person(false) and has_cockpit()


## The ship it follows has a pilot's seat to look out from (yours: CosmosShip - not a trader you ride in).
func has_cockpit() -> bool:
	return target != null and is_instance_valid(target) and target is CosmosShip


## The pilot's eyes, in the ship's own space (its insides' layout: ShipInteriorLook).
func cockpit_eye() -> Vector3:
	return target.call("pilot_eye") if target != null and target.has_method("pilot_eye") else ShipInteriorLook.PILOT_EYE   # (another design's hull: its own seat's)


func _follow_cockpit(delta: float) -> void:
	near = 0.05
	_q = target.global_basis.get_rotation_quaternion()   # (turning with it: no lag in the seat)
	if not Input.is_action_pressed("free_mouse"):
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-delta * 3.0))
	var b := Basis(_q) * Basis(Vector3.UP, -_look.x * 1.4) * Basis(Vector3.RIGHT, -_look.y)
	global_transform = Transform3D(b, target.global_transform * cockpit_eye())
	var spd: float = target.speed() if target.has_method("speed") else 0.0
	var want := FP_FOV + clampf(spd / 400.0, 0.0, 1.0) * 4.0 + clampf(log(maxf(spd, 1.0)) / log(40000.0), 0.0, 1.0) * 6.0
	_fov = lerpf(_fov, want, 1.0 - exp(-delta * 3.0))
	fov = _fov


## The walker's skeleton (found once, again after it's remade).
func _walker_skel() -> Skeleton3D:
	var sk = get_meta("fp_skel") if has_meta("fp_skel") else null
	if sk == null or not is_instance_valid(sk) or walker == null or not walker.is_ancestor_of(sk):
		sk = walker.find_child("Skeleton3D", true, false) if walker else null
		set_meta("fp_skel", sk)
	return sk


## The walker's head shrunk away (first person: never in the view) - or back.
func _show_head(on: bool) -> void:
	if on and get_node_or_null("FPGun"):
		load("res://scripts/world/player/fp_gun.gd").off(self)   # (out of your eyes: the weapon's copy gone)
	var got = get_meta("fp_skel") if has_meta("fp_skel") else null
	if got == null or not is_instance_valid(got) or not got is Skeleton3D:
		return
	var sk: Skeleton3D = got
	var hb := sk.find_bone("head")
	if hb >= 0:
		sk.set_bone_pose_scale(hb, Vector3.ONE if on else Vector3.ONE * 0.001)


## Through the walker's eyes: at its head (smoothed - no bobbing), along the heading and the pitch; its body
## turned with the view (the rifle where you look), its head hidden.
func _follow_eyes(delta: float, u: Vector3, h: Vector3, look: Vector3) -> void:
	near = 0.05
	var sk := _walker_skel()
	var off := u * 1.62
	if sk:
		var hb := sk.find_bone("head")
		if hb >= 0:
			var neck := sk.global_transform * sk.get_bone_global_pose(hb).origin
			off = neck - walker.global_position + u * 0.1
			sk.set_bone_pose_scale(hb, Vector3.ONE * 0.001)
	var was: Vector3 = get_meta("fp_off", off)
	off = was.lerp(off, 1.0 - exp(-delta * 10.0))
	set_meta("fp_off", off)
	var busy: bool = walker.get("climbing") or walker.get("sliding") or not (walker.get("seat") as Dictionary).is_empty() or walker.get("escort") != null
	if not busy:
		walker.facing = h
		walker.global_basis = Basis.looking_at(h, u)
	var pos: Vector3 = walker.global_position + off + h * 0.14 + u * float(get_meta("step_lag", 0.0))
	global_position = pos
	look_at(pos + look * 10.0, u if absf(look.dot(u)) < 0.98 else h)
	load("res://scripts/world/player/fp_gun.gd").step(self, walker, asin(clampf(look.dot(u), -1.0, 1.0)), delta)   # (the weapon in your hands, in view)
	var ads := smoothstep(0.0, 1.0, float(walker.get_meta("ads_k", 0.0)))   # (down the sights: the view drawn in)
	var want := FOOT_FP_FOV - 28.0 * ads
	var scoped: float = load("res://scripts/world/player/scope_view.gd").step(self, walker, ads, FOOT_FP_FOV - 28.0)   # (a scoped gun: through its lens)
	if scoped > 0.0:
		want = scoped
	_fov = lerpf(_fov, want, 1.0 - exp(-delta * (3.0 + 9.0 * ads)))
	fov = _fov
	_q = global_basis.get_rotation_quaternion()


## A soft fill light in the cockpit while you sit in it (the dash and the frames read as metal, not black) - a
## child of its own, made when missing.
func _fill(on: bool) -> void:
	var l := get_node_or_null("CockpitFill") as OmniLight3D
	if l == null:
		if not on:
			return
		l = OmniLight3D.new()
		l.name = "CockpitFill"
		l.omni_range = 7.0
		l.light_energy = 0.55
		l.light_specular = 0.35
		l.light_color = Color(1.0, 0.86, 0.7)
		l.shadow_enabled = false
		add_child(l)
	l.visible = on
	if on:
		l.global_position = target.global_transform * (cockpit_eye() + Vector3(0, 0.5, -1.6))


func follow(delta: float) -> void:
	_fill(walker == null and in_cockpit())
	if walker:
		_follow_walker(delta)
		return
	if target == null:
		return
	if in_cockpit():
		_follow_cockpit(delta)
		return
	near = 0.25
	var tq := target.global_basis.get_rotation_quaternion()
	_q = _q.slerp(tq, 1.0 - exp(-delta * 7.0)).normalized()
	if not Input.is_action_pressed("free_mouse") and not free_look:
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-delta * 3.0))
	var b := Basis(_q) * Basis(Vector3.UP, -_look.x) * Basis(Vector3.RIGHT, -_look.y)
	var at := target.global_position
	var zs := lerpf(float(get_meta("zoom_s", zoom)), zoom, 1.0 - exp(-delta * 9.0))   # (the wheel's steps glided through)
	set_meta("zoom_s", zs)
	var ks: float = target.call("cam_scale") if target.has_method("cam_scale") else 1.0   # (as far back as its hull's long: your design's)
	var pos := at + b * (OFFSET * zs * ks)
	if cosmos:
		pos = cosmos.keep_above_ground(pos, 2.0)
		pos = cosmos.camera_clear(at + b * Vector3(0, OFFSET.y * zs * ks * 0.5, 0), pos, target)
	global_position = pos
	var ahead := at + (Basis(_q) * Vector3.FORWARD) * LOOK_AHEAD * (1.0 if _look.length() < 0.05 else 0.0)
	if ahead.distance_to(pos) > 0.01:
		look_at(ahead + b * Vector3(0, OFFSET.y * zs * ks * LOOK_UP, 0), b * Vector3.UP)
	var spd: float = target.speed() if target.has_method("speed") else 0.0
	var want := 70.0 + clampf(spd / 400.0, 0.0, 1.0) * 6.0 + clampf(log(maxf(spd, 1.0)) / log(40000.0), 0.0, 1.0) * 10.0
	_fov = lerpf(_fov, want, 1.0 - exp(-delta * 3.0))
	fov = _fov


## The walker's height eased for the camera: a stair's steps (each one a lift of the feet in one frame), a kerb, a
## ledge pulled up onto - glided through instead of jolting the view. The rise is measured in the frame it stands in
## (the planet's centre, the deck it's on), so the floating origin's shifts are never taken for a step; a jump of more
## than 2 m (a teleport, boarding) is let through at once. Metres to add along the up (<= 0 going up); its state metas.
func _step_lag(delta: float) -> float:
	var frame: Node3D = walker.get("deck") if is_instance_valid(walker.get("deck")) else null
	var ref: Node3D = frame if frame else walker.get("planet")
	if ref == null or not is_instance_valid(ref):
		set_meta("step_lag", 0.0)
		return 0.0
	var lp := ref.to_local(walker.global_position)
	var hgt := lp.y if frame else lp.length()
	var lag := float(get_meta("step_lag", 0.0))
	if has_meta("step_ref") and get_meta("step_ref") == ref:
		var dh := hgt - float(get_meta("step_h", hgt))
		if absf(dh) > 2.0:
			lag = 0.0
		elif bool(walker.get("on_ground")):   # (on its feet: steps eased; a jump, a fall - followed as they are)
			lag = clampf(lag - dh, -0.6, 0.6)
	else:
		lag = 0.0
	lag *= exp(-delta * 9.0)   # (about a tenth of a second to catch up: smooth, never trailing behind)
	set_meta("step_ref", ref)
	set_meta("step_h", hgt)
	set_meta("step_lag", lag)
	return lag


## Behind the walker, over its shoulder, along the camera's heading on the ground.
func _follow_walker(delta: float) -> void:
	var u: Vector3 = walker.up()
	var h: Vector3 = walker.heading
	var right := h.cross(u).normalized()
	var sh := {"crouch": 1.05, "prone": 0.6}.get(str(walker.get_meta("stance", "stand")), 1.55) as float   # (crouched, lying flat: lower)
	var ph := float(get_meta("pivot_h", sh))
	ph = lerpf(ph, sh, 1.0 - exp(-delta * 8.0))
	set_meta("pivot_h", ph)
	var pivot: Vector3 = walker.global_position + u * (ph + _step_lag(delta))
	# Where it looks comes from the pitch itself (the sky too, when the ground
	# holds the camera up behind you); it sits back along that line, over the shoulder.
	var look := (h * cos(_pitch) - u * sin(_pitch)).normalized()
	# A scoped gun aimed in the view from behind: the scope's picture fades in over it and, once it's mostly dark, the eye
	# goes to the scope - the same sights as first person (the user: "scope sights work regardless of ... camera view")
	var SV: GDScript = load("res://scripts/world/player/scope_view.gd")
	var ads0 := smoothstep(0.0, 1.0, float(walker.get_meta("ads_k", 0.0)))
	var sk0: float = smoothstep(SV.IN_FROM, 1.0, ads0) if ads0 > SV.IN_FROM and SV.zoom_of(walker) > 1.0 else 0.0
	if first_person(true) or sk0 > 0.5:
		_follow_eyes(delta, u, h, look)
		return
	if has_meta("fp_off"):
		remove_meta("fp_off")
		_show_head(true)
	var scoped_tp := -1.0
	if sk0 > 0.0:
		scoped_tp = SV.step(self, walker, ads0, 50.0)   # (fading in: the lens over the view from behind)
	else:
		var sv := get_node_or_null("ScopeView") as CanvasLayer
		if sv and sv.visible:
			sv.visible = false   # (not aiming a scope: no scope's picture)
	near = 0.25
	var fz := lerpf(float(get_meta("foot_zoom_s", foot_zoom)), foot_zoom, 1.0 - exp(-delta * 9.0))   # (the wheel's steps glided through)
	set_meta("foot_zoom_s", fz)
	var ads := smoothstep(0.0, 1.0, float(walker.get_meta("ads_k", 0.0)))   # (aiming over the shoulder: in close to it)
	var pos := pivot - look * lerpf(4.6 * fz, minf(1.7, 4.6 * fz), ads) + right * lerpf(0.55 * minf(fz, 1.5), 0.6, ads)
	var far := pos.distance_to(pivot)
	if cosmos and cosmos.has_method("aboard_cam") and cosmos.aboard_deck() != null:
		pos = cosmos.aboard_cam(pivot, pos)   # (aboard a ship: in its rooms - drawn in along the line to you, never sideways)
	elif cosmos:
		pos = cosmos.keep_above_ground(pos, 0.6)
		pos = cosmos.camera_clear(pivot, pos)
	# Drawn in at once (never through a wall, the hull, the ground); back out at ease once there's room again - no jump
	# as a doorway, a stair's well, a trunk passes, or stepping off a ramp (its state: the meta "foot_r", live code).
	var r := pos.distance_to(pivot)
	var eased := minf(r, float(get_meta("foot_r", r)) + delta * maxf(EASE_OUT, far * 0.6))
	set_meta("foot_r", eased)
	if r > 0.001 and eased < r:
		pos = pivot + (pos - pivot) * (eased / r)
	global_position = pos
	look_at(pos + look * 10.0 + right * 0.05, u if absf(look.dot(u)) < 0.98 else h)
	_fov = lerpf(_fov, scoped_tp if scoped_tp > 0.0 else 68.0 - 18.0 * ads, 1.0 - exp(-delta * (3.0 + 6.0 * ads)))
	fov = _fov
	_q = global_basis.get_rotation_quaternion()


## Back to the ship: its view from behind, from where the camera is now.
func to_ship() -> void:
	_show_head(true)
	remove_meta("fp_off")
	walker = null
	if target:
		_q = target.global_basis.get_rotation_quaternion()
