extends Node3D
## A station port's cargo loader (its look: loader_look.gd) - while your ship stands docked in the port's hall
## (CosmosHangar), what you buy, sell or pick up there is carried for you: the cargo's already yours in the
## records (the market's instant), the loader is the show. A crate stack by the ship's starboard side (its
## "Stack"); for each few units come in, a trip - a crate off the stack onto its forks, across the deck to
## your ship's cargo door (ship.cargo_door: its hatch opened - set_cargo_open - its leaf let down level as a
## lip), the forks raised to the door's sill, in onto the lip, the crate slid inside, back out, the forks
## down, back to the stack; for each few units gone out, the same the other way. Its hatch shut after the
## last trip. It waits for you if you're in its way; it never drives into the ship (its stack, its approach
## and the door's all on the door's side).
## A child of the port (named "Loader"), made if missing while you're docked (Cosmos._port_loader), freed
## once you're not. No class name (the live-code rule): load("res://scripts/world/station/hangar_loader.gd").
## Its frame: the port's (y up from its floor).

const LOOK := "res://scripts/world/looks/loader_look.gd"
const PER_TRIP := 4            # cargo units a trip carries
const MAX_TRIPS := 4           # trips queued at the most
const SPEED := 3.2             # m/s across the deck
const CREEP := 0.9             # m/s in to the door and back out
const ACCEL := 1.6             # m/s²
const TURN := 1.4              # rad/s
const LIFT_SPEED := 1.1        # m/s the forks rise and fall
const SLIDE := 1.6             # s a crate takes from the forks into the hold (or out)
const CARRY_H := 0.18          # the forks' height driving
const POLL := 0.5              # s between looks at the hold
const STAND_OFF := 4.0         # m out from the door where it lines up
const HOME_OUT := 13.0         # m out from the door its stack stands

static var _looks := {}        # (its built look: shared meshes)

var cosmos: Node = null
var _units := -1
var _queue: Array = []         # "in" / "out" trips to make
var _trip := ""                # the trip under way ("" none)
var _phase := ""
var _t := 0.0
var _poll := 0.0
var _yaw := 0.0
var _speed := 0.0
var _h := CARRY_H              # the forks' height (their top over the floor)
var _look: Dictionary = {}
var _door: Dictionary = {}     # the door's places in the port's frame (_door_now)
var _crate_k := 0.0            # (the slide in / out)
var waits := 0.0               # s it's stood waiting for you (tests)


## The loader of the port `hangar` (made if missing) for `c` (Cosmos).
static func of(hangar: Node3D, c: Node) -> Node3D:
	var n := hangar.get_node_or_null("Loader") as Node3D
	if n == null:
		n = (load("res://scripts/world/station/hangar_loader.gd") as GDScript).new()
		n.name = "Loader"
		n.set("cosmos", c)
		hangar.add_child(n)
	return n


## Its look (its meshes shared - every empire's the same shape, its paint the material's).
static func look_of(_emp := "") -> Dictionary:
	if not _looks.has(""):
		_looks[""] = (load(LOOK) as GDScript).call("build", 0, {})
	return _looks[""]


func _ready() -> void:
	var emp := str(get_parent().get("emp")) if get_parent() else ""
	_look = look_of(emp)
	var mat := EmpireKit.mat("hull", emp if EmpireKit.LOOKS.has(emp) else "minoa")
	for p: Array in [["Body", "body", Vector3.ZERO], ["Mast", "mast", _look["mast_at"]], ["Forks", "forks", _look["forks_at"]]]:
		var mi := MeshInstance3D.new()
		mi.name = p[0]
		mi.mesh = _look[p[1]]
		mi.material_override = mat
		mi.position = p[2]
		add_child(mi)
	var cr := MeshInstance3D.new()   # (the crate it carries: in the port's frame, moved by hand)
	cr.name = "Crate"
	cr.mesh = EmpireKit.crate_mesh(false)
	cr.material_override = mat
	cr.top_level = true
	cr.visible = false
	add_child(cr)
	var st := MeshInstance3D.new()   # (its stack: a few crates on the deck)
	st.name = "Stack"
	var m := EmpireKit.Mesher.new()
	for k in 7:
		var lay := [Vector3(-0.7, 0, -0.75), Vector3(0.7, 0, -0.75), Vector3(-0.7, 0, 0.75), Vector3(0.7, 0, 0.75), Vector3(0, 0.88, -0.75), Vector3(-0.7, 0.88, 0.75), Vector3(0.7, 0.88, 0.75)]
		EmpireKit.crate(m, lay[k], Vector3(1.2, 0.88, 1.3), k % 3 == 1, sin(k * 2.3) * 0.08)
	st.mesh = m.commit()
	st.material_override = mat
	st.top_level = true
	add_child(st)
	_door = _door_now()
	position = _door["home"]
	_yaw = _yaw_of(-(_door["out"] as Vector3))
	_place()


func _process(delta: float) -> void:
	var c := cosmos
	var hangar := get_parent() as Node3D
	if c == null or not is_instance_valid(c) or not bool(c.get("docked")) or c.get("hangar") != hangar:
		_shut()
		queue_free()
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		_watch()
	step(delta)


## The hold watched: units come in - trips in; gone out - trips out (a trip per few, so many at the most).
func _watch() -> void:
	var u := int(cosmos.call("_cargo_units")) if cosmos.has_method("_cargo_units") else 0
	if _units < 0:
		_units = u
		return
	var d := u - _units
	_units = u
	if d == 0:
		return
	var n := mini(int(ceil(absf(d) / float(PER_TRIP))), MAX_TRIPS)
	for k in n:
		if _queue.size() + (1 if _trip != "" else 0) < MAX_TRIPS:
			_queue.append("in" if d > 0 else "out")


## A trip for `n` units in (or out, `n` < 0) - the hook for what isn't in the hold's count (tests, packages).
func carry(n: int) -> void:
	for k in mini(int(ceil(absf(n) / float(PER_TRIP))), MAX_TRIPS):
		if _queue.size() + (1 if _trip != "" else 0) < MAX_TRIPS:
			_queue.append("in" if n > 0 else "out")


## Busy (a trip under way or waiting)?
func busy() -> bool:
	return _trip != "" or not _queue.is_empty()


## (Each frame, time-paced) Its trips: to the door, the forks up, in, the crate across, out, the forks down, back.
func step(delta: float) -> void:
	_t += delta
	var d := _door
	var out: Vector3 = d["out"]
	if _trip == "":
		if _queue.is_empty():
			_drive_to(d["home"], -out, delta, SPEED)
			_lift_to(CARRY_H, delta)
			_place()
			return
		_trip = _queue.pop_front()
		_door = _door_now()
		d = _door
		out = d["out"]
		_phase = "out_to_door"
		_crate_k = 0.0
		_ship_call("set_cargo_open", [true])
	var carrying := (_trip == "in" and _phase in ["out_to_door", "line_up", "raise", "in_to_lip"]) or (_trip == "out" and _phase in ["back_out", "lower", "home"])
	match _phase:
		"out_to_door":
			_lift_to(CARRY_H, delta)
			if _drive_to(d["stand"], -out, delta, SPEED):
				_phase = "line_up"
		"line_up":   # (square on to the door)
			if _turn_to(-out, delta):
				_phase = "raise"
		"raise":
			if _lift_to(float(d["sill"]) + (0.02 if _trip == "in" else 0.0), delta) and _open_k() >= 0.98:
				_phase = "in_to_lip"
		"in_to_lip":
			if _drive_to(d["at_lip"], -out, delta, CREEP, true):
				_phase = "slide"
				_t = 0.0
		"slide":   # (the crate across: off the forks, over the lip, into the hold - or the other way)
			_crate_k = clampf(_t / SLIDE, 0.0, 1.0)
			if _crate_k >= 1.0:
				_phase = "back_out"
		"back_out":
			if _drive_to(d["stand"], -out, delta, CREEP, true, true):
				_phase = "lower"
				if _queue.is_empty():
					_ship_call("set_cargo_open", [false])   # (the last trip: its hatch shut)
		"lower":
			if _lift_to(CARRY_H, delta):
				_phase = "home"
		"home":
			if _drive_to(d["home"], -out, delta, SPEED):
				_trip = ""
				_phase = ""
	_place(carrying)


# --- Moving -------------------------------------------------------------------------

## Toward `to` (the port's floor), facing `face` when it gets there (driving forward - or backing, `back`); `creep`:
## straight in or out, square on. True once there. It waits while you're in its way.
func _drive_to(to: Vector3, face: Vector3, delta: float, top: float, creep := false, back := false) -> bool:
	var p := position
	var dv := Vector3(to.x - p.x, 0, to.z - p.z)
	var dist := dv.length()
	if dist < 0.05:
		position = Vector3(to.x, 0, to.z)
		_speed = 0.0
		return _turn_to(face, delta)
	var dir := dv / dist
	if not creep:
		var want := dir if not back else -dir
		_turn_to(want, delta)
	var fwd := _fwd()
	var align := fwd.dot(-dir if back else dir)
	var cap := top * clampf(align, 0.0, 1.0) if not creep else top
	cap = minf(cap, sqrt(2.0 * ACCEL * dist) + 0.1)   # (slowing for where it stops)
	if _blocked(dir):
		cap = 0.0
		waits += delta
	_speed = move_toward(_speed, cap, ACCEL * delta)
	var s := minf(_speed * delta, dist)
	position = Vector3(p.x + dir.x * s, 0, p.z + dir.z * s)
	return false


## Turned toward `face` (flat) - true once it is.
func _turn_to(face: Vector3, delta: float) -> bool:
	var want := atan2(-face.x, -face.z)
	var dy := wrapf(want - _yaw, -PI, PI)
	_yaw += clampf(dy, -TURN * delta, TURN * delta)
	return absf(dy) < 0.02


func _lift_to(h: float, delta: float) -> bool:
	_h = move_toward(_h, h, LIFT_SPEED * delta)
	return is_equal_approx(_h, h)


func _fwd() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


## You (walking the port's deck) within a couple of metres ahead of where it's going: it waits.
func _blocked(dir: Vector3) -> bool:
	var w: Node3D = cosmos.get("walker") if cosmos else null
	if w == null or not is_instance_valid(w):
		return false
	var l := (get_parent() as Node3D).to_local(w.global_position)
	var to := Vector3(l.x - position.x, 0, l.z - position.z)
	return absf(l.y) < 2.5 and to.length() < 3.2 and to.normalized().dot(dir) > 0.3


func _open_k() -> float:
	return float(_ship_call("cargo_open_k", [], 1.0))


func _ship_call(m: String, args: Array, fallback: Variant = null) -> Variant:
	var s: Node = cosmos.get("ship") if cosmos else null
	if s == null or not is_instance_valid(s) or not s.has_method(m):
		return fallback
	return s.callv(m, args)


func _shut() -> void:
	if _trip != "" and cosmos and is_instance_valid(cosmos):
		_ship_call("set_cargo_open", [false])


# --- Where things are -----------------------------------------------------------------

## The cargo door's places in the port's frame (your ship's cargo_door - a fallback beside its hull while it has
## none): its sill's height, "out" (flat, away from the hull), the crate on the lip ("lip"), in the hold ("inside"),
## where it stands with its crate over the lip ("at_lip"), lines up ("stand"), its stack ("home").
func _door_now() -> Dictionary:
	var hangar := get_parent() as Node3D
	var s: Node3D = cosmos.get("ship") if cosmos else null
	var cd: Dictionary = {}
	if s != null and is_instance_valid(s) and s.has_method("cargo_door"):
		cd = s.call("cargo_door")
	if cd.is_empty():
		cd = {"at": Vector3(7.6, -1.4, -7.0), "out": Vector3(1, 0, 0), "w": 2.6, "h": 2.2, "lip": Vector3(8.8, -1.4, -7.0), "inside": Vector3(4.6, -1.4, -7.0)}
	var gx := func(p: Vector3) -> Vector3: return hangar.to_local(s.to_global(p)) if s else p
	var at: Vector3 = gx.call(cd["at"])
	var lip: Vector3 = gx.call(cd["lip"])
	var inside: Vector3 = gx.call(cd["inside"])
	var out: Vector3 = hangar.global_basis.inverse() * (s.global_basis * (cd["out"] as Vector3)) if s else cd["out"]
	out.y = 0.0
	out = out.normalized() if out.length() > 0.01 else Vector3.RIGHT
	var on_lip := (at + lip) * 0.5
	var reach: float = _look.get("reach", 1.8)
	var at_lip := Vector3(on_lip.x, 0, on_lip.z) + out * reach
	var home := at_lip + out * HOME_OUT
	if hangar.get("xi") != null:   # (on the hall's deck: within its walls)
		home.x = clampf(home.x, float(hangar.get("xi")) + 4.0, float(hangar.get("xa")) - 4.0)
		home.z = clampf(home.z, -float(hangar.get("W")) + 4.0, float(hangar.get("W")) - 4.0)
	return {"sill": at.y, "out": out, "lip": on_lip, "inside": inside, "at_lip": at_lip, "stand": at_lip + out * STAND_OFF, "home": home}


## Its parts where they are: its body (turned), the mast's stage and the forks at their height, the crate - on the
## forks, sliding over the lip into the hold, or not there; the stack beside its home.
func _place(carrying := false) -> void:
	basis = Basis(Vector3.UP, _yaw)
	var LL := load(LOOK) as GDScript
	var mast := get_node_or_null("Mast") as Node3D
	var forks := get_node_or_null("Forks") as Node3D
	if mast:
		mast.position = (_look["mast_at"] as Vector3) + Vector3(0, float(LL.call("stage_y", _h)), 0)
	if forks:
		forks.position = (_look["forks_at"] as Vector3) + Vector3(0, _h, 0)
	var cr := get_node_or_null("Crate") as Node3D
	var st := get_node_or_null("Stack") as Node3D
	var hangar := get_parent() as Node3D
	if st and hangar and not _door.is_empty():
		var side := Vector3(_door["out"]).cross(Vector3.UP)
		st.global_transform = hangar.global_transform * Transform3D(Basis(Vector3.UP, _yaw_of(side)), (_door["home"] as Vector3) + side * 3.2)
	if cr == null or hangar == null:
		return
	var on_forks := forks.position + Vector3(0, 0, float(_look["crate_at"])) if forks else Vector3.ZERO
	var fk := hangar.global_transform * transform * Transform3D(Basis(), on_forks)
	if _phase == "slide":
		var a := fk.origin
		var lip := hangar.to_global(_door["lip"])
		var inn := hangar.to_global(_door["inside"])
		var k := _crate_k if _trip == "in" else 1.0 - _crate_k
		var p := a.lerp(lip, clampf(k * 2.0, 0.0, 1.0)) if k < 0.5 else lip.lerp(inn, (k - 0.5) * 2.0)
		cr.global_transform = Transform3D(fk.basis, p)
		cr.visible = true
	elif carrying:
		cr.global_transform = fk
		cr.visible = true
	else:
		cr.visible = false


func _yaw_of(face: Vector3) -> float:
	return atan2(-face.x, -face.z)
