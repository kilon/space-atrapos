extends RefCounted
## A ship's cargo hatch (no class name - loaded by path: CosmosShip, CosmosNpcShip, the walker's - Cosmos): a square
## doorway in its starboard flank into its hold - its hole in the hull cut square and lined by a flat frame standing out
## of the skin (ShipKit.fuselage: _hatch_frame; the design's lay "hatch" {z0, z1, y0, y1, x - the frame's face, xs - the
## skin's innermost round it}), its passage through to the hold the insides' (ShipInteriorLook.hatch_passage). Shut by
## two leaves hinged at its fore and aft jambs that swing out and right round, folded back flat against the frame either
## side - nothing left across the doorway: the sill, the passage and the hold's floor one flat way at one level, the
## loader's deck brought up to it (HangarLoader, the cargo arm's pick point). Then a boarding stair slides out from
## under the sill at the doorway's fore edge and lets itself down to the floor - the way up for someone on foot, beside
## the loader's lane, never in it. Shut: the stair in first, then the leaves.
## Its nodes the ship's ("CargoDoors": LeafF, LeafA, Stair - made if missing, made again when the hatch changes; an old
## single leaf "CargoHatch" goes), its state the ship's metas ("cargo_to" where it's going: 0 shut, 1 open; "cargo_k"
## where it is). The leaves and the frame are solid to someone on foot (push), the stair and the sill a floor (floor_at).
##   const Hatch := preload("res://scripts/world/models/cargo_hatch.gd")
##   Hatch.step(ship, holder, hatch, emp, delta)       # each frame
##   Hatch.door_of(hatch, hold_x)                      # its points: at, out, lip, inside

const OPEN_TIME := 4.0        # s from shut to open (the leaves, then the stair)
const LEAVES_K := 0.5         # (of the opening) the leaves swing round by here
const SLIDE_K := 0.72         # the stair slid out by here; then let down
const LEAF_T := 0.1           # a leaf's thickness (ShipKit.HATCH_LEAF_T)
const LEAF_OVER := 0.12       # m a leaf reaches over the jamb, the sill and the lintel (onto the frame's face)
const LEAF_GAP := ShipKit.HATCH_LEAF_GAP   # m between a leaf and the frame's face (its rim stands 1.5 cm proud of it, its handle 4 cm - folded back, toward the hull: never in a plane of the frame's, never into it)
const STAIR_IN := ShipKit.HATCH_STAIR_IN   # m the stair's strip in from the opening's fore edge (ShipKit's slot in the sill)
const STAIR_DROP := 0.07      # m its top under the sill stowed: in the sill's slot (ShipKit.HATCH_STAIR_SLOT: 0.035..0.21 under)
const STAIR_SECTION := 1.5    # m a section of it at most (its sections nest, stowed: telescoped out, let down)
const STEP := 0.3             # m between its treads
const BODY_H := 1.85          # m: someone on foot (CosmosWalker's height - its head)

static var _meshes := {}      # (its leaves, its stair's sections, one a size: shared)


## Its points (ship space) from its lay `hatch` ({z0, z1, y0, y1, x, xs}) and the hold's wall's x `hold_x`: {at (its
## sill's middle at the frame's face), out (outward), w, h, lip (the outermost of it at its sill's height - the shut
## leaves' face: the loader's deck meets the sill past it), inside (on the hold's floor, in from its doorway), xs (the
## skin's innermost round it: the passage's lining from there out), hold_x}.
static func door_of(hatch: Dictionary, hold_x: float) -> Dictionary:
	if hatch.is_empty():
		return {}
	var zc := (float(hatch["z0"]) + float(hatch["z1"])) * 0.5
	var h := float(hatch["y1"]) - float(hatch["y0"])
	var at := Vector3(float(hatch["x"]), float(hatch["y0"]), zc)
	return {"at": at, "out": Vector3.RIGHT, "w": float(hatch["z1"]) - float(hatch["z0"]), "h": h, "lip": at + Vector3(LEAF_GAP + LEAF_T, 0, 0),
		"inside": Vector3(hold_x - 1.0, float(hatch["y0"]), zc), "xs": float(hatch.get("xs", at.x - 0.6)), "hold_x": hold_x}


# --- Its parts' poses ------------------------------------------------------------------------------------------

## How far round its leaves are (0 shut .. PI folded back flat) at `k` (0 shut .. 1 open).
static func leaf_angle(k: float) -> float:
	return PI * smoothstep(0.0, 1.0, clampf(k / LEAVES_K, 0.0, 1.0))


## A leaf's size {w (along the ship), h, t} for the hatch `hatch`.
static func leaf_size(hatch: Dictionary) -> Vector3:
	return Vector3((float(hatch["z1"]) - float(hatch["z0"])) * 0.5 + LEAF_OVER - 0.008, float(hatch["y1"]) - float(hatch["y0"]) + 2.0 * LEAF_OVER, LEAF_T)


## Leaf `fore` (true: hinged at the fore jamb, z0) of `hatch` at `k`: its frame (ship space) - its hinge's foot at the
## origin, its width along its +z (the fore one's; the aft one's -z), its thickness across x either side of 0.
static func leaf_xf(hatch: Dictionary, fore: bool, k: float) -> Transform3D:
	var a := leaf_angle(k)
	var x := float(hatch["x"]) + LEAF_GAP + LEAF_T * 0.5
	var y := float(hatch["y0"]) - LEAF_OVER
	if fore:
		return Transform3D(Basis(Vector3.UP, a), Vector3(x, y, float(hatch["z0"]) - LEAF_OVER))
	return Transform3D(Basis(Vector3.UP, -a), Vector3(x, y, float(hatch["z1"]) + LEAF_OVER))


## The boarding stair of `hatch` (its design's floor `ground`, ship y): {z (its strip's middle), w, len, n (sections),
## sec (a section's length), slope (as it's built: its treads level at it)}.
static func stair_of(hatch: Dictionary, ground: float) -> Dictionary:
	var drop := maxf(float(hatch["y0"]) - ground, 0.4)
	var slope := float(ShipKit.HATCH_STAIR_SLOPE)
	var L := drop / sin(slope) + 0.25
	var n := maxi(2, ceili(L / STAIR_SECTION))
	var w := float(ShipKit.HATCH_STAIR_W)
	return {"z": float(hatch["z0"]) + STAIR_IN + w * 0.5, "w": w, "len": L, "n": n, "sec": L / n + 0.2, "slope": slope}


## The stair's pose at `k` with the floor at `floor_y` (ship y): {o (its top end's middle, ship space), dir (down its
## length), a (its slope now), ext (0 nested .. 1 out: its sections), down (true: let down all the way - a floor)}.
static func stair_pose(hatch: Dictionary, st: Dictionary, k: float, floor_y: float) -> Dictionary:
	var xo := float(hatch["x"])
	var y0 := float(hatch["y0"])
	var s1 := smoothstep(0.0, 1.0, clampf((k - LEAVES_K) / (SLIDE_K - LEAVES_K), 0.0, 1.0))
	var s2 := smoothstep(0.0, 1.0, clampf((k - SLIDE_K) / (1.0 - SLIDE_K), 0.0, 1.0))
	var sec := float(st["sec"])
	var L := float(st["len"])
	var want := asin(clampf((y0 - floor_y) / L, 0.15, 0.98))   # (its foot on the floor under it)
	var a := want * s2
	var o := Vector3(lerpf(xo - 0.04 - sec, xo + 0.03, s1), y0 - STAIR_DROP * (1.0 - s2), float(st["z"]))
	return {"o": o, "dir": Vector3(cos(a), -sin(a), 0), "a": a, "ext": s2, "down": k >= 0.999}


# --- Each frame ------------------------------------------------------------------------------------------------

## (Each frame) The hatch of `ship` (its parts children of `holder`, made if missing; `hatch` its lay's) moved along:
## open or shut as "cargo_to" says - the leaves swung round on their hinges, the stair out and down (or up and in).
static func step(ship: Node3D, holder: Node3D, hatch: Dictionary, emp: String, delta: float) -> void:
	if hatch.is_empty() or holder == null:
		return
	if idle(ship):
		return
	var old := holder.get_node_or_null("CargoHatch")   # (the single drop-down leaf it had: gone - two leaves now)
	if old:
		holder.remove_child(old)
		old.queue_free()
	var to := float(ship.get_meta("cargo_to", 0.0))
	var k := move_toward(float(ship.get_meta("cargo_k", 0.0)), to, delta / OPEN_TIME)
	ship.set_meta("cargo_k", k)
	var doors := _parts(ship, holder, hatch, emp)
	_pose(ship, doors, hatch, k)
	_lamp(holder, hatch, emp, k)


## Settled (open or shut, not moving): its parts looked over twice a second, not each frame - a ship's sig (its
## hatch's dictionary as text) and pose were 0.02 ms each a frame, a port's twenty ships 0.4 ms. Moving: every frame.
static func idle(ship: Node3D) -> bool:
	var to := float(ship.get_meta("cargo_to", 0.0))
	if not is_equal_approx(to, float(ship.get_meta("cargo_k", 0.0))):
		ship.set_meta("cargo_chk", 0)
		return false
	var now := Time.get_ticks_msec()
	if now < int(ship.get_meta("cargo_chk", 0)):
		return true
	ship.set_meta("cargo_chk", now + 400 + ship.get_instance_id() % 200)
	return false


## Its parts' node ("CargoDoors" under `holder`): made if missing, made again when the hatch (or its floor) changes.
static func _parts(ship: Node3D, holder: Node3D, hatch: Dictionary, emp: String) -> Node3D:
	var st := stair_of(hatch, _ground(ship))
	var sig := "%s|%s|%s|rails" % [hatch, st, emp]
	var doors := holder.get_node_or_null("CargoDoors") as Node3D
	if doors and str(doors.get_meta("sig", "")) == sig:
		return doors
	if doors:
		holder.remove_child(doors)
		doors.queue_free()
	doors = Node3D.new()
	doors.name = "CargoDoors"
	doors.set_meta("sig", sig)
	doors.set_meta("posed", "")
	var mat := EmpireKit.mat("hull", emp) if emp != "" else EmpireKit.mat("hull")
	var ls := leaf_size(hatch)
	for e: Array in [["LeafF", 1.0], ["LeafA", -1.0]]:
		var mi := MeshInstance3D.new()
		mi.name = e[0]
		mi.mesh = leaf_mesh(ls.x, ls.y, float(e[1]))
		mi.material_override = mat
		mi.visibility_range_end = 900.0   # (its hole in the hull too small to see past this)
		doors.add_child(mi)
	var stair := Node3D.new()
	stair.name = "Stair"
	doors.add_child(stair)
	for i in int(st["n"]):
		var mi := MeshInstance3D.new()
		mi.name = "S%d" % i
		mi.mesh = stair_mesh(float(st["sec"]), float(st["w"]) - 0.06 * i, float(st["slope"]))
		mi.material_override = mat
		mi.visibility_range_end = 400.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stair.add_child(mi)
		if i == 0:   # (its handrails: down in its stringers stowed and sliding out, up as it's let down - through no sill)
			var rails := MeshInstance3D.new()
			rails.name = "Rails"
			rails.mesh = rails_mesh(float(st["sec"]), float(st["w"]), float(st["slope"]))
			rails.material_override = mat
			rails.visibility_range_end = 400.0
			rails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(rails)
	holder.add_child(doors)
	return doors


## Its parts where `k` puts them (only when that changed).
static func _pose(ship: Node3D, doors: Node3D, hatch: Dictionary, k: float) -> void:
	var fy := floor_y(ship)
	var key := "%.4f/%.3f" % [k, fy]
	if str(doors.get_meta("posed", "")) == key:
		return
	doors.set_meta("posed", key)
	(doors.get_node("LeafF") as Node3D).transform = leaf_xf(hatch, true, k)
	(doors.get_node("LeafA") as Node3D).transform = leaf_xf(hatch, false, k)
	var st := stair_of(hatch, _ground(ship))
	var sp := stair_pose(hatch, st, k, fy)
	var stair := doors.get_node("Stair") as Node3D
	stair.visible = k > LEAVES_K - 0.02   # (stowed: under the sill, out of sight)
	var n := int(st["n"])
	var reach := (float(st["len"]) - float(st["sec"])) / maxf(n - 1, 1)
	for i in n:
		var s := stair.get_node_or_null("S%d" % i) as Node3D
		if s:
			s.transform = Transform3D(Basis(Vector3.BACK, -float(sp["a"])), (sp["o"] as Vector3) + (sp["dir"] as Vector3) * reach * i * float(sp["ext"]) + Vector3(0, -0.012 * i, 0))
			var rails := s.get_node_or_null("Rails") as Node3D
			if rails:
				rails.scale = Vector3(1.0, maxf(float(sp["ext"]), 0.01), 1.0)


## The floor the ship stands on (ship y): the port's word (its meta "floor_y"), else its design's ground.
static func floor_y(ship: Node3D) -> float:
	if ship.has_meta("floor_y"):
		return float(ship.get_meta("floor_y"))
	return _ground(ship)


static func _ground(ship: Node3D) -> float:
	var lay := ShipRig.layout(ship)
	if lay.has("ground"):
		return float(lay["ground"])
	if ship.has_method("rest_height"):
		return -float(ship.call("rest_height"))
	return -4.4


## The ship's hatch lay (its design's, else the one its cargo door was made from) - {} none.
static func hatch_of(ship: Node3D) -> Dictionary:
	if ship == null:
		return {}
	if ship.has_method("_hatch"):
		return ship.call("_hatch")
	return ShipRig.layout(ship).get("hatch", {})


# --- Someone on foot -------------------------------------------------------------------------------------------

## How far someone on foot standing at `l` (ship space: their feet; `r` their body's radius) is pushed out of the
## hatch's solid parts now - its two leaves wherever they are on their swing, its frame's jambs and lintel (its sill
## stepped over: the floor - floor_at) (Vector3.ZERO: nothing in the way). Out of a leaf by the nearer of its faces - but never into the corner it's closing
## on against the hull (past its free edge, then): no one is caught between a leaf and the ship.
static func push(ship: Node3D, l: Vector3, r: float) -> Vector3:
	var hatch := hatch_of(ship)
	if hatch.is_empty():
		return Vector3.ZERO
	var k := float(ship.get_meta("cargo_k", 0.0))
	var out := Vector3.ZERO
	var ls := leaf_size(hatch)
	for fore: bool in [true, false]:
		var xf := leaf_xf(hatch, fore, k)
		var p := xf.affine_inverse() * (l + out)
		if p.y + BODY_H < 0.0 or p.y > ls.y:
			continue
		var sg := 1.0 if fore else -1.0
		var along := p.z * sg
		var ht := ls.z * 0.5 + r
		if absf(p.x) >= ht or along < -r or along > ls.x + r:
			continue
		var side := Vector3((ht - absf(p.x)) * (1.0 if p.x >= 0.0 else -1.0), 0, 0)
		var edge := Vector3(0, 0, (ls.x + r - along) * sg)
		var use := side if side.length() < edge.length() else edge
		if leaf_angle(k) > PI * 0.5 and p.x > 0.0:   # (its outer face turned to the hull: the corner closing - out past its edge)
			use = edge
		out += xf.basis * use
	for b: AABB in frame_boxes(hatch).slice(0, 3):   # (its jambs and lintel - its sill under the stair's top: stepped over)
		var p := l + out
		if p.y + BODY_H < b.position.y or b.end.y < p.y + 0.5:
			continue   # (over your head - or under your knees: the sill stepped over, onto its passage)
		var g := b.grow(r)
		if p.x <= g.position.x or p.x >= g.end.x or p.z <= g.position.z or p.z >= g.end.z:
			continue
		var opts := [Vector3(g.position.x - p.x, 0, 0), Vector3(g.end.x - p.x, 0, 0), Vector3(0, 0, g.position.z - p.z), Vector3(0, 0, g.end.z - p.z)]
		var best: Vector3 = opts[0]
		for o: Vector3 in opts:
			if o.length() < best.length():
				best = o
		out += best
	return out


## The frame's members out past the skin (ship space): its jambs, sill and lintel - from the skin's outermost to its face.
static func frame_boxes(hatch: Dictionary) -> Array:
	var z0 := float(hatch["z0"])
	var z1 := float(hatch["z1"])
	var y0 := float(hatch["y0"])
	var y1 := float(hatch["y1"])
	var xo := float(hatch["x"])
	var xi := float(hatch.get("xf", xo - 0.12))
	var fw := float(ShipKit.HATCH_FRAME_W)
	return [AABB(Vector3(xi, y0 - fw, z0 - fw), Vector3(xo - xi, y1 - y0 + 2.0 * fw, fw)),
		AABB(Vector3(xi, y0 - fw, z1), Vector3(xo - xi, y1 - y0 + 2.0 * fw, fw)),
		AABB(Vector3(xi, y1, z0), Vector3(xo - xi, fw, z1 - z0)),
		AABB(Vector3(xi, y0 - fw, z0), Vector3(xo - xi, fw - 0.02, z1 - z0))]


## The hatch's way through for someone on foot while it's open (ship space): its passage from the hold's wall out to
## the frame's face, the opening's width and height - AABB() while it's shut (or moving).
static func passage(ship: Node3D) -> AABB:
	if float(ship.get_meta("cargo_k", 0.0)) < 0.999 or not ship.has_method("cargo_door"):
		return AABB()
	var cd: Dictionary = ship.call("cargo_door")
	if cd.is_empty():
		return AABB()
	var at: Vector3 = cd["at"]
	var x0 := float(cd.get("hold_x", at.x - 2.0)) - 0.3
	var hw := float(cd["w"]) * 0.5
	return AABB(Vector3(x0, at.y, at.z - hw), Vector3(at.x + 0.05 - x0, float(cd["h"]), hw * 2.0))


## The floor under someone on foot at `l` (ship space) of the hatch's: the stair let down (its treads' line) or the sill
## and its passage - ship y, or -INF (none of it under them, or it's not open).
static func floor_at(ship: Node3D, l: Vector3) -> float:
	var hatch := hatch_of(ship)
	if hatch.is_empty() or float(ship.get_meta("cargo_k", 0.0)) < 0.999:
		return -INF
	var y0 := float(hatch["y0"])
	var pa := passage(ship)
	if pa.has_volume() and l.x >= pa.position.x and l.x <= pa.end.x + 0.02 and l.z > pa.position.z and l.z < pa.end.z:
		return y0
	var st := stair_of(hatch, _ground(ship))
	var sp := stair_pose(hatch, st, 1.0, floor_y(ship))
	var o: Vector3 = sp["o"]
	var hw := float(st["w"]) * 0.5
	if absf(l.z - o.z) > hw:
		return -INF
	var run := float(st["len"]) * cos(float(sp["a"]))
	var dx := l.x - o.x
	if dx < -0.05 or dx > run + 0.1:
		return -INF
	return maxf(o.y - maxf(dx, 0.0) * tan(float(sp["a"])), floor_y(ship))


## The hull's solid (CosmosHullGrid) opened at the hatch for someone at `l` (ship space) near it while it's open: its
## passage carved out of the seal over it (the grid's door - its sides the passage's walls, its floor the sill), from the
## hold's wall out past the frame's face - AABB() when it's shut or they're not near it (the ship's own doorway then).
static func way(ship: Node3D, l: Vector3) -> AABB:
	var pa := passage(ship)
	if not pa.has_volume():
		return AABB()
	var w := AABB(pa.position - Vector3(1.5, 0, 0), pa.size + Vector3(3.0, 0, 0))   # (on into the hold past where you're handed aboard: no wall of it in your way)
	if not w.grow(1.5).has_point(l + Vector3(0, 1.0, 0)):
		return AABB()
	return w


## (Aboard: an interior's confine) `l` (ship space) kept in the open hatch's passage, `m` in from its jambs, as far out
## as a step past the frame's face (off there: Cosmos puts you on the floor outside) - while it's in the passage, or at
## the hold's wall `wall_x` in front of it, coming out; Vector3.INF else (the rooms' own walls then).
static func passage_keep(ship: Node3D, l: Vector3, m: float, wall_x: float) -> Vector3:
	var pa := passage(ship)
	if not pa.has_volume() or absf(l.y - pa.position.y) > 1.0 or l.z < pa.position.z or l.z > pa.end.z:
		return Vector3.INF
	var z0 := pa.position.z + m
	var z1 := pa.end.z - m
	var square := l.z >= z0 and l.z <= z1
	if l.x < wall_x - m - 0.01 or (not square and l.x <= wall_x - m + 0.05):
		return Vector3.INF
	return Vector3(minf(l.x, pa.end.x + 0.4), l.y, clampf(l.z, z0, z1))


## Someone on foot at `l` (ship space) walked in through the open hatch: in its passage at the sill's height, past the
## skin (or the hold's wall, if that's further out) - their deck the ship's insides from here.
static func walked_in(ship: Node3D, l: Vector3) -> bool:
	var pa := passage(ship)
	if not pa.has_volume() or absf(l.y - pa.position.y) > 0.5 or l.z < pa.position.z + 0.1 or l.z > pa.end.z - 0.1:
		return false
	var cd: Dictionary = ship.call("cargo_door")
	return l.x > pa.position.x and l.x < maxf(float(cd.get("xs", pa.end.x - 0.6)), float(cd.get("hold_x", 0.0)) + 0.1)


## Aboard, at `l` (ship space): at the open hatch's threshold, on the sill at the frame's face - off the ship from here.
static func walked_out(ship: Node3D, l: Vector3) -> bool:
	var pa := passage(ship)
	if not pa.has_volume() or absf(l.y - pa.position.y) > 0.5 or l.z < pa.position.z or l.z > pa.end.z:
		return false
	return l.x > pa.end.x - 0.2


# --- Its meshes ------------------------------------------------------------------------------------------------

## (A mesh) A leaf `w` wide (along its +z, `sg` -1: its -z) and `h` high, its hinge's foot at 0, its thickness across x
## either side of 0 (+x its outside when shut): a plate in a frame, ribs across its inside, hazard stripes down its
## free edge, its hinge's knuckles, a handle, a band of the empire's accent across its outside.
static func leaf_mesh(w: float, h: float, sg := 1.0) -> ArrayMesh:
	var key := "leaf %.2f/%.2f/%d" % [w, h, int(sg)]
	if _meshes.has(key):
		return _meshes[key]
	var m := EmpireKit.Mesher.new()
	var t := LEAF_T
	var zc := sg * w * 0.5
	m.boxat(Vector3(t, h, w), Vector3(0, h * 0.5, zc), EmpireKit.MAIN)
	for e: float in [0.06, w - 0.06]:   # (its frame: its edges, top and bottom)
		m.boxat(Vector3(t + 0.03, h, 0.12), Vector3(0, h * 0.5, sg * e), EmpireKit.IRON)
	for y: float in [0.06, h - 0.06]:
		m.boxat(Vector3(t + 0.03, 0.12, w), Vector3(0, y, zc), EmpireKit.IRON)
	m.boxat(Vector3(0.02, 0.16, w * 0.8), Vector3(t * 0.5 + 0.015, h * 0.62, zc), EmpireKit.ACCENT)   # (a band across its outside)
	var n := maxi(int(h / 0.9), 2)
	for k in n:   # (ribs across its inside)
		m.boxat(Vector3(0.04, 0.08, w - 0.3), Vector3(-t * 0.5 - 0.02, (k + 1) * h / (n + 1), zc), EmpireKit.STEEL)
	m.boxat(Vector3(0.015, h - 0.3, 0.08), Vector3(t * 0.5 + 0.01, h * 0.5, sg * (w - 0.2)), EmpireKit.HAZARD)   # (down its free edge)
	m.boxat(Vector3(0.03, 0.5, 0.05), Vector3(t * 0.5 + 0.025, h * 0.4, sg * (w - 0.35)), EmpireKit.STEEL)   # (its handle: low - folded back, it faces the hull)
	var nk := maxi(int(h / 1.6), 3)
	for k in nk:   # (its hinge's knuckles)
		var y := lerpf(0.3, h - 0.3, float(k) / (nk - 1))
		m.cyl(Vector3(0, y - 0.18, 0), Vector3(0, y + 0.18, 0), 0.07, 0.07, EmpireKit.STEEL, 8)
	var mesh := m.commit()
	_meshes[key] = mesh
	return mesh


## (A mesh) A section of the boarding stair `len` long, `w` wide: its top end at 0, along +x, its treads' tops on the
## line y 0 when it lies flat - built at `slope` (its treads level when it's let down that far): two stringers, treads
## between them, a handrail along each side on the top section (`top`).
static func stair_mesh(len: float, w: float, slope: float) -> ArrayMesh:
	var key := "stair %.2f/%.2f/%.3f" % [len, w, slope]
	if _meshes.has(key):
		return _meshes[key]
	var m := EmpireKit.Mesher.new()
	for sz: float in [-1.0, 1.0]:   # (its stringers)
		m.boxat(Vector3(len, 0.16, 0.05), Vector3(len * 0.5, -0.05, sz * (w * 0.5 - 0.025)), EmpireKit.IRON)
	var n := maxi(int(len / STEP), 2)
	for k in n:   # (its treads: level once it's let down)
		var x := (k + 0.5) * len / n
		m.box(Vector3(0.24, 0.035, w - 0.1), Transform3D(Basis(Vector3.BACK, slope), Vector3(x, -0.02, 0)), EmpireKit.STEEL)
		m.box(Vector3(0.2, 0.012, w - 0.14), Transform3D(Basis(Vector3.BACK, slope), Vector3(x, 0.0, 0)), EmpireKit.HAZARD if k == 0 else EmpireKit.IRON)
	var mesh := m.commit()
	_meshes[key] = mesh
	return mesh


## The top section's handrails (its section `len` long, `w` wide, let down at `slope`): posts up from its stringers
## (plumb let down), a rail along them - their own mesh, raised out of the stringers as it's let down (_pose).
static func rails_mesh(len: float, w: float, slope: float) -> ArrayMesh:
	var key := "rails %.2f/%.2f/%.3f" % [len, w, slope]
	if _meshes.has(key):
		return _meshes[key]
	var m := EmpireKit.Mesher.new()
	for sz: float in [-1.0, 1.0]:
		for x: float in [0.25, len - 0.25]:
			m.box(Vector3(0.04, 0.9, 0.04), Transform3D(Basis(Vector3.BACK, slope), Vector3(x - 0.45 * sin(slope), 0.45 * cos(slope), sz * (w * 0.5 - 0.025))), EmpireKit.STEEL)
		m.boxat(Vector3(len - 0.4, 0.05, 0.05), Vector3(len * 0.5 - 0.9 * sin(slope), 0.9 * cos(slope), sz * (w * 0.5 - 0.025)), EmpireKit.STEEL)
	var mesh := m.commit()
	_meshes[key] = mesh
	return mesh


# --- Its floodlight --------------------------------------------------------------------------------------------

## Its floodlight (a child of `holder`, "CargoLamp", made if missing): a lamp in a hood over the doorway, outside,
## lighting the sill, the deck under it and the loader at work - lit while the hatch is open (or opening); no shadows.
static func _lamp(holder: Node3D, hatch: Dictionary, emp: String, k: float) -> void:
	var lamp := holder.get_node_or_null("CargoLamp") as Node3D
	if lamp == null:
		lamp = Node3D.new()
		lamp.name = "CargoLamp"
		var mi := MeshInstance3D.new()
		mi.name = "Hood"
		mi.mesh = _hood_mesh()
		mi.material_override = EmpireKit.mat("hull", emp) if emp != "" else EmpireKit.mat("hull")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(mi)
		var sp := SpotLight3D.new()
		sp.name = "Flood"
		sp.light_color = Color(1.0, 0.9, 0.75)
		sp.spot_range = 14.0
		sp.spot_angle = 58.0
		sp.spot_attenuation = 0.8
		sp.shadow_enabled = false
		sp.distance_fade_enabled = true   # (out of sight far off: not drawn)
		sp.distance_fade_begin = 120.0
		sp.distance_fade_length = 30.0
		sp.rotation = Vector3(-PI * 0.5 + 0.55, 0, 0)   # (down and out: its -z towards the deck beyond the sill)
		sp.position = Vector3(0, -0.12, 0)
		lamp.add_child(sp)
		holder.add_child(lamp)
	lamp.position = Vector3(float(hatch["x"]) + 0.05, float(hatch["y1"]) + float(ShipKit.HATCH_FRAME_W) + 0.3, (float(hatch["z0"]) + float(hatch["z1"])) * 0.5)
	lamp.rotation = Vector3(0, -PI * 0.5, 0)   # (its -z outward: +x, off the starboard flank)
	var sp := lamp.get_node("Flood") as SpotLight3D
	sp.visible = k > 0.01
	sp.light_energy = 4.0 * smoothstep(0.0, 0.3, k)


static var _hood: ArrayMesh


## (A mesh) The floodlight's hood: a bracket off the hull, a housing, its lit face down and out (its -z outward).
static func _hood_mesh() -> ArrayMesh:
	if _hood == null:
		var m := EmpireKit.Mesher.new()
		m.boxat(Vector3(0.7, 0.08, 0.3), Vector3(0, 0.04, 0.05), EmpireKit.IRON)   # (its bracket on the hull)
		m.boxat(Vector3(0.62, 0.2, 0.36), Vector3(0, -0.04, -0.2), EmpireKit.STEEL)   # (the housing)
		m.tone = EmpireKit.LAMP_WHITE
		m.boxat(Vector3(0.52, 0.03, 0.28), Vector3(0, -0.15, -0.22), EmpireKit.LAMP)   # (its lit face)
		m.tone = 0.0
		_hood = m.commit()
	return _hood
