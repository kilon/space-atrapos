extends Node3D
## A river barge in the 3D game (river_boats.gd makes them near you; no class name - loaded by path): its hull, its
## lanterns, its two banks of oars, posed where its timetable has it (river_traffic.gd's state - a function of the
## galaxy's clock) - and a deck you stand on and ride: CosmosWalker's deck (floor_y / ceiling_y / confine / floorless,
## like SeaShip's), its passengers' seats on its thwarts (SeaShipLook's "barge": deck["seats"]), the camera kept off its
## hull (cam_hit). Moored at a city's berth it lies alongside the canal's steps, its deck level with one of them.

const RT := preload("res://scripts/world/sea/river_traffic.gd")

var planet: Node3D
var ln: Dictionary = {}
var deck: Dictionary = {}       # (SeaShipLook.make's: y, rail, z0, z1, half, seats...)
var st: Dictionary = {}         # (its state now: RT.state)
var _oars: Array = []           # [[pivot, side]]
var _lamps: MeshInstance3D


func setup(pl: Node3D, line: Dictionary, meshes: Dictionary) -> void:
	planet = pl
	ln = line
	deck = meshes["deck"]
	name = "RiverBoat_%s" % str(line["id"])
	var mat := EmpireKit.mat("hull", str(line["empire"]))
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = meshes["hull"]
	hull.material_override = mat
	hull.visibility_range_end = 1600.0
	add_child(hull)
	_lamps = MeshInstance3D.new()
	_lamps.name = "Lamps"
	_lamps.mesh = meshes["lamps"]
	_lamps.material_override = mat
	_lamps.visibility_range_end = 900.0
	_lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lamps)
	var oars: Array = meshes.get("oars", [])
	for i in oars.size():
		var side := -1.0 if i == 0 else 1.0
		var line_at: Array = SeaShipLook.thole_line(SeaShipLook.KINDS["barge"], side)
		var pv := Node3D.new()
		pv.name = "Oars%d" % i
		pv.position = line_at[0]
		add_child(pv)
		var mi := MeshInstance3D.new()
		mi.mesh = oars[i]
		mi.material_override = mat
		mi.position = -(line_at[0] as Vector3)
		mi.visibility_range_end = 700.0
		pv.add_child(mi)
		_oars.append([pv, side])
	set_meta("river_barge", true)   # (river_boats.gd: the deck you're on is one of these)
	add_to_group("cam_solid")   # (on foot, the camera stops short of its hull)
	set_meta("cam_reach", float(SeaShipLook.KINDS["barge"]["len"]) + 6.0)


## Where its timetable has it at `t`: on the water, heading along its way (a gentle bob), its oars pulling -
## harder upstream - or shipped while it's moored; its lanterns lit by night.
func pose(t: float) -> void:
	st = RT.state(ln, t)
	var pos: Vector3 = st["pos"]
	var up := pos.normalized()
	var fw: Vector3 = st["fwd"]
	fw = fw - up * fw.dot(up)
	if fw.length_squared() < 1e-6:
		fw = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD)
	fw = fw.normalized()
	var sd := float(int(ln["seed"]) % 17)
	var moored := bool(st["moored"])
	var bob := sin(t * 1.3 + sd) * (0.012 if moored else 0.03)
	var bas := Basis.looking_at(fw, up) * Basis(Vector3.RIGHT, sin(t * 0.9 + sd) * (0.004 if moored else 0.012))
	transform = Transform3D(bas, pos + up * bob)
	var sp := float(st["speed"])
	for o: Array in _oars:
		var pv: Node3D = o[0]
		pv.visible = not moored
		pv.rotation = Vector3(0, 0, -float(o[1]) * sin(t * (2.0 + sp * 0.3)) * 0.2)
	if planet != null and planet.get("sun_dir") != null:
		_lamps.visible = global_basis.y.normalized().dot(planet.sun_dir) < 0.0


func moored() -> bool:
	return bool(st.get("moored", false))


## Where it's bound: the end of its way it's under way to (or moored at - then the other, its next).
func bound_for() -> Array:
	var at := str(st.get("at", ""))
	if at == "a":
		return ln["b"]
	if at == "b":
		return ln["a"]
	var e := fposmod(Galaxy.time + float(ln["phase"]), float(ln["cycle"]))
	return ln["b"] if e < float(ln["stay"]) + float(ln["trip"][0]) else ln["a"]


# --- Its deck (CosmosWalker) ----------------------------------------------------------------

func _inside(l: Vector3, m := 0.0) -> bool:
	var hw := SeaShipLook.deck_half(deck, l.z)
	return hw > 0.0 and absf(l.x) <= hw + m and l.z >= float(deck["z0"]) - m and l.z <= float(deck["z1"]) + m


func rail_top() -> float:
	return float(deck["y"]) + float(deck["rail"])


func floor_y(l: Vector3) -> float:
	if not _inside(l, 0.25):
		return -1000.0   # (over the side: nothing under you but the water - river_boats.gd lets you go)
	return float(deck["y"])


func ceiling_y(_l: Vector3) -> float:
	return float(deck["y"]) + 60.0


func floorless(l: Vector3) -> bool:
	return not _inside(l, 0.25)


## `l` kept on its deck (`m` in from its side) - over the side when you're up higher than its rail (a jump).
func confine(l: Vector3, m: float) -> Vector3:
	if l.y > rail_top() + 0.1 or not _inside(l, 0.6):
		return l
	var z := clampf(l.z, float(deck["z0"]) + m, float(deck["z1"]) - m)
	var hw := maxf(SeaShipLook.deck_half(deck, z) - m, 0.05)
	return Vector3(clampf(l.x, -hw, hw), l.y, z)


## Its point on the deck nearest `l` (boat-local), the deck's height.
func on_deck(l: Vector3) -> Vector3:
	var z := clampf(l.z, float(deck["z0"]) + 0.5, float(deck["z1"]) - 0.5)
	var hw := maxf(SeaShipLook.deck_half(deck, z) - 0.5, 0.1)
	return Vector3(clampf(l.x, -hw, hw), float(deck["y"]), z)


## The camera's way blocked by its hull (below its deck): where, or INF.
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var inv := global_transform.affine_inverse()
	var a := inv * o
	var b := inv * (o + dir * limit)
	var K: Dictionary = SeaShipLook.KINDS["barge"]
	var box := AABB(Vector3(-float(K["beam"]) * 0.45, -float(K["draft"]), float(deck["z0"])), Vector3(float(K["beam"]) * 0.9, float(K["draft"]) + float(deck["y"]) - 0.1, float(deck["z1"]) - float(deck["z0"])))
	var hit: Variant = box.intersects_segment(a, b)
	if hit == null:
		return INF
	return a.distance_to(hit) / maxf(a.distance_to(b), 1e-4) * limit
