extends Node3D
## A river barge in the 3D game (river_boats.gd makes them near you; no class name - loaded by path): a hover barge
## (hover_barge_look.gd - barge_meshes.gd's shared meshes) riding over the water on its glowing pads, its thrusters
## pushing it - posed where its timetable has it (river_traffic.gd's state: a function of the galaxy's clock, held back
## a little - its meta "late" - while it gives way), its height read from the water under it now (a canal's, a
## river's, the sea's: never through it), its heading eased round its bends (never faster than RT.MAX_TURN), banking
## into them; at a stop its deck brought level with the landing (a canal's step, a harbour's quay) - walked across, no
## jump. Its crew aboard (vessel_crew.gd: the helmsman at the helm console, a deckhand at the bow, a passenger or two
## on the benches). A deck you stand on and ride: CosmosWalker's deck (floor_y / ceiling_y / confine / floorless), its
## seats on its benches (deck["seats"]), the camera kept off its hull (cam_hit). Made before the hover barges (no meta
## "hover"): the old oared barge, posed as it was (river_boats.gd replaces it once you're off it).

const RT := preload("res://scripts/world/sea/river_traffic.gd")
const LOOK := preload("res://scripts/world/looks/hover_barge_look.gd")
const VC := preload("res://scripts/world/life/vessel_crew.gd")
const BM := preload("res://scripts/world/sea/barge_meshes.gd")

var planet: Node3D
var ln: Dictionary = {}
var deck: Dictionary = {}       # (hover_barge_look.gd's: y, rail, z0, z1, half, seats, crew, helm, gates...)
var st: Dictionary = {}         # (its state now: RT.state)
var _oars: Array = []           # [[pivot, side]] (the old barge's)
var _lamps: MeshInstance3D


func setup(pl: Node3D, line: Dictionary, meshes: Dictionary) -> void:
	planet = pl
	ln = line
	deck = meshes["deck"]
	name = "RiverBoat_%s" % str(line["id"])
	var emp := str(line["empire"])
	var mat := EmpireKit.mat("hull", emp)
	if meshes.has("glow"):   # (a hover barge)
		set_meta("hover", true)
		var hull := MeshInstance3D.new()
		hull.name = "Hull"
		hull.mesh = meshes["hull"]
		hull.material_override = mat
		hull.visibility_range_end = 1600.0
		add_child(hull)
		var gl := MeshInstance3D.new()
		gl.name = "Glow"
		gl.mesh = meshes["glow"]
		gl.material_override = BM.glow_mat()
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gl.visibility_range_end = 900.0
		add_child(gl)
		_crew()
	else:
		_setup_old(meshes, mat)
	set_meta("river_barge", true)   # (river_boats.gd: the deck you're on is one of these)
	add_to_group("cam_solid")   # (on foot, the camera stops short of its hull)
	set_meta("cam_reach", float(deck.get("len", 10.5)) + 6.0)


func _setup_old(meshes: Dictionary, mat: Material) -> void:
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


## Its people: the helmsman standing at the helm console, a deckhand at the bow, a passenger or two on the benches
## (their seats taken - the meta "taken": not offered to you).
func _crew() -> void:
	var spots: Array = []
	var helm: Dictionary = deck.get("helm", {})
	if not helm.is_empty():
		spots.append({"role": "helm", "at": helm["at"], "face": helm["face"], "clip": "console", "title": "helmsman"})
	var cr: Array = deck.get("crew", [])
	if cr.size() > 1:
		spots.append({"role": "hand", "at": cr[1], "face": Vector3(0.3, 0, -1), "clip": "idle", "title": "deckhand"})
	var seats: Array = deck.get("seats", [])
	var sd := int(ln.get("seed", 0))
	var taken: Array = []
	for k in 1 + sd % 2:
		var i := (sd / 7 + k * 3) % maxi(seats.size(), 1)
		if i < seats.size() and not taken.has(i):
			taken.append(i)
			spots.append({"role": "passenger", "at": seats[i][0], "face": seats[i][1], "clip": "sit", "title": "passenger"})
	set_meta("taken", taken)
	VC.ensure(self, spots, str(ln.get("empire", "minoa")), sd)


## Where its timetable has it at `t` (less its meta "late": held back giving way): over the water under it now, on
## its heading (eased, RT.MAX_TURN at most), banked into its bends, its deck brought level with the landing at a stop.
func pose(t: float) -> void:
	if not has_meta("hover"):
		_pose_old(t)
		return
	var tt := t - float(get_meta("late", 0.0))
	st = RT.state(ln, tt)
	var pos: Vector3 = st["pos"]
	var up := pos.normalized()
	var wat := _water(pos, int(st.get("town", -1)), st["fwd"])
	# (its height: the water's now - eased over a step in a cut's water, never under it)
	var dh := wat.length() - pos.length()
	var pt := float(get_meta("pt", -1e9))
	var dt := clampf(t - pt, 0.0, 0.25)
	var was := float(get_meta("dh", dh))
	dh = maxf(maxf(move_toward(was, dh, 2.5 * maxf(dt, 0.0)) if absf(t - pt) < 1.0 else dh, wat.length() - pos.length() - 0.3), 0.0)   # (never under its way: over a shoal, its way's own height)
	set_meta("dh", dh)
	var dk := float(st.get("dk", 0.0))
	var ends: Array = ln.get("ends", [])
	var ei := 0 if str(st.get("end", "a")) == "a" else 1
	var dock := RT.dock_h(ends[ei]) if ends.size() == 2 else LOOK.DECK_Y
	var lift := lerpf(0.0, dock - LOOK.DECK_Y, dk)
	var sd := float(int(ln["seed"]) % 17)
	var bob := sin(t * 1.7 + sd) * 0.025 * (1.0 - dk)
	# (its heading: toward its way's, swung at RT.MAX_TURN at most)
	var fw: Vector3 = st["fwd"]
	fw = fw - up * fw.dot(up)
	if fw.length_squared() < 1e-6:
		fw = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD)
	fw = fw.normalized()
	if has_meta("fw") and absf(t - pt) < 1.0:
		var sw: Array = RT.steer(get_meta("fw"), fw, up, float(get_meta("wr", 0.0)), dt)
		fw = sw[0]
		set_meta("wr", sw[1])
	else:
		set_meta("wr", 0.0)
	set_meta("fw", fw)
	set_meta("pt", t)
	var bank := float(st.get("bank", 0.0)) * (1.0 - dk)
	var bas := Basis.looking_at(fw, up) * Basis(Vector3.BACK, bank) * Basis(Vector3.RIGHT, sin(t * 1.1 + sd) * 0.006 * (1.0 - dk))
	var shove: Vector3 = get_meta("shove", Vector3.ZERO)
	shove += fw.cross(up).normalized() * float(get_meta("dodge", 0.0))   # (edged over to its right: one met head on - vessel_space.gd)
	transform = Transform3D(bas, pos + up * (dh + lift + bob) + shove)
	_spray(float(st.get("speed", 0.0)), t)


## The water's surface under `pos` (planet-local) now: a city's canals' (TownPlaces.WATER_Y on its frame) - town `ti`
## - else the world's (a river's, a lake's, the sea's: PlanetShape.water_level); where none is found, its way's own.
func _water(pos: Vector3, ti: int, fwd := Vector3.ZERO) -> Vector3:
	var up := pos.normalized()
	if planet == null:
		return pos
	var towns: Array = planet.get("towns") if planet.get("towns") != null else []
	if ti >= 0 and ti < towns.size():
		var xf := CosmosTown.frame(towns[ti], float(planet.get("radius")))
		var l := xf.affine_inverse() * pos
		l.y = TownPlaces.WATER_Y
		return xf * l
	var sh = planet.get("shape")
	if sh == null:
		return pos
	var lv: float = sh.water_level(up) if fwd == Vector3.ZERO or not has_meta("hover") else RT.water_top(sh, pos, fwd, LOOK.LEN * 0.5, LOOK.BEAM * 0.5)
	if lv == -INF or absf(lv - (pos.length() - float(planet.get("radius")))) > 8.0:
		return pos
	return up * (float(planet.get("radius")) + lv)


## Spray off the water at its stern while it's going fast (near the camera only).
func _spray(sp: float, t: float) -> void:
	if sp < 8.0 or DisplayServer.get_name() == "headless":
		return
	var nt := float(get_meta("spray_t", 0.0))
	if t < nt and t > nt - 5.0:
		return
	set_meta("spray_t", t + lerpf(0.5, 0.2, clampf(sp / RT.RIVER_V, 0.0, 1.0)))
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := to_global(Vector3(0, 0.1, LOOK.LEN * 0.5 + 1.0))
	if at.distance_to(cam.global_position) < 120.0:
		var world: Node = planet.get_parent() if planet else null
		if world:
			Fx.spawn("water_spray", world, at, 0.5 + sp / RT.RIVER_V * 0.6, Fx.basis_up(global_basis.y))


## The old oared barge's pose (made before the hover barges - until you're off it): on the water under it now.
func _pose_old(t: float) -> void:
	st = RT.state(ln, t)
	var pos: Vector3 = st["pos"]
	pos = _water(pos, int(st.get("town", -1)))
	var up := pos.normalized()
	var fw: Vector3 = st["fwd"]
	fw = fw - up * fw.dot(up)
	if fw.length_squared() < 1e-6:
		fw = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD)
	fw = fw.normalized()
	var pt := float(get_meta("pt", -1e9))
	if has_meta("fw") and absf(t - pt) < 1.0:
		var pf: Vector3 = get_meta("fw")
		pf = (pf - up * pf.dot(up)).normalized()
		var ang := pf.angle_to(fw)
		var cap := RT.MAX_TURN * clampf(t - pt, 0.0, 0.25)
		if ang > cap and ang > 1e-4 and ang < 2.6:
			fw = pf.slerp(fw, cap / ang).normalized()
	set_meta("fw", fw)
	set_meta("pt", t)
	var sd := float(int(ln["seed"]) % 17)
	var moored := bool(st["moored"])
	var bob := sin(t * 1.3 + sd) * (0.012 if moored else 0.03)
	transform = Transform3D(Basis.looking_at(fw, up), pos + up * bob + (get_meta("shove", Vector3.ZERO) as Vector3))
	var sp := float(st["speed"])
	for o: Array in _oars:
		var pv: Node3D = o[0]
		pv.visible = not moored
		pv.rotation = Vector3(0, 0, -float(o[1]) * sin(t * (2.0 + sp * 0.3)) * 0.2)
	if _lamps and planet != null and planet.get("sun_dir") != null:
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
	if st.has("to"):
		return ln[str(st["to"])]
	var e := fposmod(Galaxy.time + float(ln["phase"]), float(ln["cycle"]))
	return ln["b"] if e < float(ln["stay"]) + float(ln["trip"][0]) else ln["a"]


## Its hull's half extents and middle (its own space): what's solid of it from outside.
func hull_box() -> AABB:
	if has_meta("hover"):
		var hb := LOOK.BEAM * 0.5
		return AABB(Vector3(-hb, LOOK.HOVER, -LOOK.LEN * 0.5), Vector3(LOOK.BEAM, LOOK.DECK_Y - LOOK.HOVER + LOOK.RAIL, LOOK.LEN))
	var K: Dictionary = SeaShipLook.KINDS["barge"]
	return AABB(Vector3(-float(K["beam"]) * 0.5, -float(K["draft"]), -float(K["len"]) * 0.5), Vector3(float(K["beam"]), float(K["draft"]) + float(K["deck"]) + float(K["rail"]), float(K["len"])))


## At one of its gates (amidships, in its rails: walked through) - the old barge: anywhere along its side.
func at_gate(z: float) -> bool:
	var g: Array = deck.get("gates", [])
	return g.is_empty() or (z >= float(g[0]) - 0.1 and z <= float(g[1]) + 0.1)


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


## `l` kept on its deck (`m` in from its side) and off its people - over the side when you're up higher than its rail
## (a jump).
func confine(l: Vector3, m: float) -> Vector3:
	if l.y > rail_top() + 0.1 or not _inside(l, 0.6):
		return l
	var z := clampf(l.z, float(deck["z0"]) + m, float(deck["z1"]) - m)
	var hw := maxf(SeaShipLook.deck_half(deck, z) - m, 0.05)
	var out := Vector3(clampf(l.x, -hw, hw), l.y, z)
	out = VC.push(self, out)
	out.x = clampf(out.x, -hw, hw)
	out.z = clampf(out.z, float(deck["z0"]) + m, float(deck["z1"]) - m)
	return out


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
	var bx := hull_box()
	bx.size.y = float(deck["y"]) - 0.1 - bx.position.y
	if bx.has_point(a):
		return INF
	var hit: Variant = bx.intersects_segment(a, b)
	if hit == null:
		return INF
	return a.distance_to(hit) / maxf(a.distance_to(b), 1e-4) * limit
