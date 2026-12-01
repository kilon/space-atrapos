class_name CosmosNpcInterior
extends Node3D
## A trader's insides, walkable - made when you come near one down in a port
## (on a worker), fitted to its hull: the hull sliced across every metre, each
## slice's room as wide and as high as the hull leaves there (a little in from
## its skin; not out into the engine pods beside it), from the door at the top
## of its stern ramp forward as far as there's room to stand. The cargo hold aft
## (crates along its sides), the crew's quarters (bunks), the bridge at the
## front (consoles, the pilot's seat) - their look its design's rooms' model at
## its size and the furniture's (TraderInteriorLook; merged on a worker; a design
## without one at that size: no way in). A doorway cut in the hull over the ramp
## while it's down (EmpireKit.cut_mat). A deck for the walker as
## CosmosShipInterior's and CosmosHangar's are: floor_y, ceiling_y, confine.
## In the ship's own space (a child of it, unmoved).

const SLICE := TraderInteriorLook.SLICE
const DOOR_HW := TraderInteriorLook.DOOR_HW
const DOOR_H := TraderInteriorLook.DOOR_H
const MAX_HW := TraderInteriorLook.MAX_HW
const HEAD := TraderInteriorLook.HEAD

var ship: Node3D
var emp := ""
var built := false
var ok := false               # (rooms fitted - a hull too slight for any: no way in)
var sill := 0.0               # the floor (the ramp's top)
var z_aft := 0.0              # the door, at the ramp's hinge
var z_fore := 0.0
var z0 := 0.0                 # slice 0's aft... its fore edge (hws[i]: [z0 + i, z0 + i + 1])
var hws: Array = []
var ceils: Array = []
var walls: Array = []         # the rooms' partitions (z)
var rooms: Array = []         # [name, z fore, z aft]
var blocks: Array = []        # furniture: [x0, z0, x1, z1]
var seat_pos := Vector3.INF   # the passenger seat beside the pilot's (its sitting point), if there's room for one
var seat := {"face": Vector3(0, 0, -1), "kind": "sit", "who": null}   # (the walker's seat: facing the nose)
var pilot_pos := Vector3.INF  # the pilot's seat at the consoles (its sitting point) - its own pilot's, never the walker's
var pilot_seat := {"face": Vector3(0, 0, -1), "kind": "sit", "who": null}
var ramp_hw := 1.2
var foot := Vector3.ZERO      # the ramp's foot (ship space)
var ramp_lift := 0.1          # the ramp's top face over its middle line (its plank's half thickness, along its slope)
var door := AABB()            # the doorway through the hull (ship space: its solid's - CosmosHullGrid - cut out while the ramp's down)
var _cut_lo := Vector3.ZERO   # the doorway in the hull (its mesh's space)
var _cut_hi := Vector3.ZERO
var _hull: MeshInstance3D
var _task := -1
var _out := {}
var _lights: Array = []
var _light_t := 0.0


func setup(s: Node3D, e: String) -> void:
	ship = s
	emp = e
	name = "Interior"
	var rng = s.get("_rng")   # (the Live Editor's edits: this hull - its kind and seed shape the rooms)
	set_meta("edit_key", "interior/%s/%s/%d" % [e, str(s.get("hull_kind")), int(rng.seed) if rng is RandomNumberGenerator else 0])
	_hull = hull_of(s)
	var ramp: Node3D = s.get("_ramp")
	if _hull == null or ramp == null:
		built = true
		return
	var plank: Node3D = ramp.get_child(0)
	var ang: float = s.get("_ramp_ang")
	foot = ramp.position + Vector3(0, -sin(ang), cos(ang)) * float(s.get("_ramp_len"))
	ramp_lift = plank.scale.y * 0.5 / maxf(cos(ang), 0.2)
	var args := args_of(s, _hull)
	sill = args[3]
	z_aft = args[4]
	ramp_hw = args[5]
	var shell := TraderInteriorLook.model_path(str(_hull.mesh.get_meta("design", "")), str(s.get("hull_kind")))
	if not ResourceLoader.exists(ModelParts.source(shell)) and not FileAccess.file_exists(ModelParts.source(shell)):
		built = true   # (no rooms made for this design at this size: no way in)
		return
	_paths = [shell] + InteriorModels.prop_paths(PROPS.map(func(id): return [id]))
	InteriorModels.request(_paths)
	_task = Jobs.add(func(): _out = _make(args), false, "trader interior")


const PROPS := ["seat", "seat_crest", "console", "bunk", "crate", "crate_red"]
var _paths: Array = []        # its models: its rooms', its furniture's
var _merging := false


## The look's inputs from a ship (its hull mesh `hull`, its ramp - CosmosNpcShip._make_gear):
## [the hull's triangles, their frame in the ship's, its box, the sill, the door's z, the ramp's half width].
static func args_of(s: Node3D, hull: MeshInstance3D) -> Array:
	var ramp: Node3D = s.get("_ramp")
	var plank: Node3D = ramp.get_child(0)
	var xf := Transform3D()
	var at: Node = hull
	while at != s and at != null:
		xf = (at as Node3D).transform * xf
		at = at.get_parent()
	return [hull.mesh.get_meta("verts"), xf, s.call("_hull_box"), ramp.position.y + plank.scale.y * 0.5, ramp.position.z, plank.scale.x * 0.5]   # (the sill: the ramp's top face at its hinge)


## The ship's hull mesh the rooms are fitted into (the one carrying its triangles).
static func hull_of(s: Node3D) -> MeshInstance3D:
	for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.mesh.has_meta("verts"):
			return mi
	return null


## (A worker) Its rooms' layout: TraderInteriorLook's.
static func _make(args: Array) -> Dictionary:
	return TraderInteriorLook.make(args)


func _to_ship(n: Node3D) -> Transform3D:
	var xf := Transform3D()
	var at: Node = n
	while at != ship and at != null:
		xf = (at as Node3D).transform * xf
		at = at.get_parent()
	return xf


func _exit_tree() -> void:
	if _task >= 0:
		Jobs.wait(_task)
		_task = -1


func _process(delta: float) -> void:
	if _task >= 0:
		if not Jobs.done(_task):
			return
		Jobs.wait(_task)
		_task = -1
		if _merging or _out.is_empty():
			if _merging and not _out.is_empty():
				InteriorModels.keep(_paths[0], _out["mesh"])
			_merging = false
			_finish()
		else:
			_merging = true   # (its layout made: its look merged once its models are in)
	if _merging and _task < 0:
		var m := InteriorModels.made(_paths[0])
		if m != null:
			_out["mesh"] = m
			_merging = false
			_finish()
		else:
			var got := InteriorModels.parts_of(_paths)
			if not got.is_empty():
				var lay := _out
				var shell: Array = got.get(_paths[0], [])
				_task = Jobs.add(func(): lay["mesh"] = InteriorModels.merge(shell, lay["props"], got), false, "trader interior look")
	_light_t -= delta
	if _light_t <= 0.0 and not _lights.is_empty():   # (its lamps lit only with you aboard - from outside, their strips glow through the door)
		_light_t = 0.25
		var c: Node = ship.get("cosmos") if ship else null
		var w: Node = c.get("walker") if c else null
		var aboard: bool = w != null and w.get("deck") == self
		for o: OmniLight3D in _lights:
			o.visible = aboard


func _finish() -> void:
	built = true
	if _out.is_empty():
		return
	ok = true
	for k in ["z_fore", "z0", "hws", "ceils", "walls", "rooms", "blocks"]:
		set(k, _out[k])
	SolidsEdit.installed(self)   # (its furniture as edited in the Live Editor, if it was)
	seat_pos = _out.get("seat", Vector3.INF)
	pilot_pos = _out.get("pilot", Vector3.INF)
	var tunnel: float = _out["tunnel"]
	var mi := MeshInstance3D.new()
	mi.name = "Rooms"
	mi.mesh = _out["mesh"]
	mi.material_override = EmpireKit.mat("inside", emp)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for r in rooms:
		var o := OmniLight3D.new()
		var zm := (float(r[1]) + float(r[2])) * 0.5
		o.position = Vector3(0, _ceil_at(zm) - 0.35, zm)
		o.omni_range = maxf(float(r[2]) - float(r[1]), 6.0)
		o.omni_attenuation = 0.9
		o.light_energy = 1.3
		o.light_color = Color(1.0, 0.86, 0.68) if r[0] != "Bridge" else Color(0.85, 0.92, 1.0)
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_lights.append(o)
	# The doorway through the hull: over the ramp's top, from the rooms' aft end out past the stern.
	var inv := _to_ship(_hull).affine_inverse()
	var lo := Vector3(-ramp_hw - 0.05, sill - 0.4, tunnel - 0.4)
	var hi := Vector3(ramp_hw + 0.05, sill + DOOR_H + 0.25, z_aft + 40.0)
	door = AABB(lo, hi - lo)
	var a := inv * lo
	var b := inv * hi
	_cut_lo = Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	_cut_hi = Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	add_to_group("cam_solid")   # (its walls between rooms stop the camera - aboard: cam_hit)
	set_meta("cam_reach", 120.0)
	if _hull.material_override is ShaderMaterial:
		_hull.material_override = EmpireKit.cut_mat(_hull.material_override)
	set_cut(true)


## The doorway open in the hull (the ramp down) or not (it's shut: the hull whole).
func set_cut(open: bool) -> void:
	if _hull == null or not ok:
		return
	_hull.set_instance_shader_parameter("cut_lo", _cut_lo if open else Vector3.ZERO)
	_hull.set_instance_shader_parameter("cut_hi", _cut_hi if open else Vector3.ZERO)


# --- The walker's deck --------------------------------------------------------------------

func _slice(z: float) -> int:
	return clampi(int(floor((z - z0) / SLICE)), 0, hws.size() - 1)


func _hw_at(z: float, m := 0.0) -> float:
	return minf(float(hws[_slice(z - m)]), float(hws[_slice(z + m)]))


func _ceil_at(z: float) -> float:
	return float(ceils[_slice(z)])


## Off the ship, at `l` (its space): stepping onto its ramp - over it, no lower than
## a step under its top face (from its foot, or from the side where it's low).
func steps_on(l: Vector3) -> bool:
	if not ok or not ramp_open() or absf(l.x) > ramp_hw or l.z < z_aft or l.z > foot.z + 0.8:
		return false
	var f := floor_y(Vector3(0, 0, minf(l.z, foot.z)))
	return l.y > f - 0.7 and l.y < f + 1.5


func on_ramp(l: Vector3) -> bool:
	return l.z > z_aft and ramp_open()


## Its ramp down (in port): the door at its top open.
func ramp_open() -> bool:
	return ship != null and float(ship.get("_ramp_k")) > 0.5


func floor_y(l: Vector3) -> float:
	if on_ramp(l):
		return lerpf(sill, foot.y + ramp_lift, clampf((l.z - z_aft) / maxf(foot.z - z_aft, 0.1), 0.0, 1.0))   # (its top face, not its middle)
	return sill


func ceiling_y(l: Vector3) -> float:
	if on_ramp(l) or not ok:
		return floor_y(l) + 3.2
	return _ceil_at(l.z)


## `l` kept within its rooms (and on the ramp), `m` in from their walls and things.
func confine(l: Vector3, m: float) -> Vector3:
	if not ok:
		return l
	var p := l
	if not ramp_open():
		p.z = minf(p.z, z_aft - m)   # (its ramp up: the door shut behind you)
	elif p.z > z_aft:   # (the ramp: down to its foot - off it, Cosmos puts you on the port's floor)
		p.x = clampf(p.x, -ramp_hw + m, ramp_hw - m)
		p.z = minf(p.z, foot.z + 0.6)
		return p
	p.z = maxf(p.z, z_fore + m)
	if p.z > z_aft - m and absf(p.x) > ramp_hw - m:   # (the aft wall, either side of the door)
		p.z = z_aft - m
	for wz: float in walls:   # (the partitions: through their doorways only)
		if absf(p.z - wz) < m + 0.1 and absf(p.x) > DOOR_HW - m:
			p.z = wz + (m + 0.1) * (1.0 if p.z > wz else -1.0)
	var hw := _hw_at(p.z, m)   # (its width where it ends up along the ship)
	p.x = clampf(p.x, -hw + m, hw - m)
	for b in blocks:
		var x0: float = b[0] - m
		var zz0: float = b[1] - m
		var x1: float = b[2] + m
		var zz1: float = b[3] + m
		if p.x > x0 and p.x < x1 and p.z > zz0 and p.z < zz1:
			var opts := [[p.x - x0, Vector3(x0, p.y, p.z)], [x1 - p.x, Vector3(x1, p.y, p.z)],
				[p.z - zz0, Vector3(p.x, p.y, zz0)], [zz1 - p.z, Vector3(p.x, p.y, zz1)]]
			opts.sort_custom(func(a, c): return a[0] < c[0])
			p = opts[0][1]
	p.x = clampf(p.x, -hw + m, hw - m)   # (never out through a wall, pushed off a thing)
	return p


## The camera's ray (`o`, `dir`, world) stopped short of the walls across its
## rooms - outside their doorways - while you're aboard (else nothing here).
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var c: Node = ship.get("cosmos") if ship else null
	var w: Node = c.get("walker") if c else null
	if w == null or w.get("deck") != self or (c.get("cam") and c.cam.walker == null):
		return INF   # (not aboard - or in the passenger seat, looking at it from outside)
	var lo := to_local(o)
	var ld := global_basis.inverse() * dir
	if absf(ld.z) < 1e-5:
		return INF
	var best := INF
	var across: Array = walls.duplicate()
	across.append(z_aft)
	for wz: float in across:
		var t := (wz - lo.z) / ld.z
		if t <= 0.0 or t > limit:
			continue
		var p := lo + ld * t
		var dhw := ramp_hw if is_equal_approx(wz, z_aft) else DOOR_HW
		if absf(p.x) > dhw - 0.15 or p.y > sill + DOOR_H - 0.15:
			best = minf(best, t)
	return maxf(best - 0.25, 0.2) if best < INF else INF


## Where you are aboard: its room's name.
func room_at(l: Vector3) -> String:
	if on_ramp(l):
		return "the ramp"
	for r in rooms:
		if l.z >= float(r[1]) and l.z <= float(r[2]):
			return str(r[0]).to_lower()
	return "the corridor"


