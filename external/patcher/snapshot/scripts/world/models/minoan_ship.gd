class_name MinoanShip
extends RefCounted
## Your ship, a Minoan armoured hauler (~58 m): a long hull of chamfered plates
## (cream, worn, red bands), the bridge's windows wrapped over its nose, a
## raised spine with masts, four engine nacelles at the back (two a side,
## stacked), the triskelion on its flanks, amber lamps in rows along it, cargo
## pods under the belly, the tail a door (the ramp: CosmosShipInterior). An ECurve
## model (art/models/ships/minoan_ship.glb - modelled in Morpheas: the hull and the
## spine lofts, the nacelles revolved, the pods extruded, the details on them; its
## windows the parts named "Glass") read on a worker (`build`) into one mesh, the
## glass apart. (Baked once from the old build code: on 2026-12-01.)

## The hull: [z, half width, top, bottom, chamfer] (ship space, metres, -z the nose) - the model's sections (what
## the rooms, the door and the hull's finish are fitted to).
const HULL := [[-28.0, 1.8, 0.2, -1.2, 0.6], [-25.5, 4.8, 2.0, -2.4, 1.4], [-21.0, 6.8, 3.9, -3.0, 1.9],
	[-12.0, 7.4, 4.5, -3.1, 1.6], [4.0, 7.6, 4.6, -3.2, 1.6], [16.0, 7.2, 4.4, -3.0, 1.6], [22.4, 6.2, 3.8, -2.8, 1.6]]
## The nacelles' middles (x, y): two a side.
const NACELLES := [Vector2(-10.1, -0.4), Vector2(10.1, -0.4), Vector2(-9.7, 5.0), Vector2(9.7, 5.0)]
const NACELLE_R := 2.5
const NOZZLE_Z := 29.2
const LENGTH := 58.0                     # (nose to nozzles)
static var _mesh: ArrayMesh
static var _glass: ArrayMesh
## The tail's door (x half width, y from, y to) - the inside's aft room.
const DOOR := [3.4, -1.4, 2.0]
const MODEL := "res://art/models/ships/minoan_ship.glb"
const SELF := "res://scripts/world/models/minoan_ship.gd"   # (its solids' finishes: armour, nacelle, painted)
## The nacelles' profile (lathed about each one's axis): [z, radius (x NACELLE_R), zone].
const NACELLE_PROF := [[9.5, 0.0, 0], [9.5, 0.55, 0], [11.5, 0.92, 0], [13.0, 1.0, 0], [16.5, 1.0, 1], [17.0, 1.02, 3], [17.6, 1.02, 3],
	[17.6, 1.0, 0], [24.5, 1.0, 0], [24.5, 1.1, 3], [26.5, 1.1, 3], [27.0, 1.05, 2], [29.2, 0.98, 2], [29.2, 0.8, 2],
	[27.6, 0.45, 2], [27.6, 0.0, 2]]


## (Any thread) {hull, glass} - the hull's mesh arrays (every part of its model, one triangle list) and its windows'.
static func build() -> Dictionary:
	return EmpireHulls.model_arrays(MODEL)


# --- Its solids' finishes (kept in the model: made again after every edit in ECurves) ----------------

## (Finish: the hull's and the spine's lofts) The loft's sections read back to their corners (ECurves lofts
## eight-cornered outlines through their corners; an outline edited to other points, sampled evenly - its corners
## cut, found again where its sides' lines cross), made again as an armoured loft through them: eight flat faces a
## segment, each its zone (args.zones; -1 - the windows' - left out), the ends capped (args.caps: front, back;
## -1 open). As light as the old loft; a section edited out of eight corners: the loft as ECurves makes it.
static func armour(mesh: ArrayMesh, args: Dictionary) -> ArrayMesh:
	var defaults: Array = args.get("rings", [])
	var rings := _corners(mesh, defaults)
	if rings.is_empty():
		return painted(mesh, {"zone": EmpireKit.MAIN})
	var zones: Array = args.get("zones", [])
	var caps: Array = args.get("caps", [-1, -1])
	var m := EmpireKit.Mesher.new()
	var mids: Array = rings.map(func(r): return _mid(r))
	for k in rings.size() - 1:
		var r0: PackedVector3Array = rings[k]
		var r1: PackedVector3Array = rings[k + 1]
		var inner: Vector3 = (mids[k] + mids[k + 1]) * 0.5
		for f in 8:
			var z: int = int(zones[k][f]) if k < zones.size() else EmpireKit.MAIN
			if z < 0:
				continue
			var j: int = (f + 1) % 8
			m.quad(r0[f], r0[j], r1[j], r1[f], z, inner)
	var dirn: Vector3 = ((mids[mids.size() - 1] as Vector3) - (mids[0] as Vector3)).normalized()
	for e in 2:
		var zc := int(caps[e])
		if zc < 0:
			continue
		var r: PackedVector3Array = rings[0 if e == 0 else rings.size() - 1]
		var mid: Vector3 = mids[0 if e == 0 else mids.size() - 1]
		for f in 8:
			m.tri(mid, r[f], r[(f + 1) % 8], zc, mid + (dirn if e == 0 else -dirn))
	return ECurveKit.of_arrays(m.arrays())


static func _mid(r: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in r:
		c += p
	return c / maxf(1.0, r.size())


## A loft's sections' corners: its points grouped by section (along z), each outline's straight runs found
## and the corners where they meet (a cut corner: its two sides' lines crossed), turned to start as the design's
## (`defaults`). [] if a section hasn't as many corners as the design's.
static func _corners(mesh: ArrayMesh, defaults: Array) -> Array:
	if mesh == null or mesh.get_surface_count() == 0 or defaults.is_empty():
		return []
	var seen := {}
	var pts: Array = []
	for p: Vector3 in ECurveKit.arrays_of(mesh)[Mesh.ARRAY_VERTEX]:
		var key := Vector3i((p * 1e4).round())
		if not seen.has(key):
			seen[key] = true
			pts.append(p)
	pts.sort_custom(func(a, b): return a.z < b.z)
	var groups: Array = [[pts[0]]]
	for i in range(1, pts.size()):
		if (pts[i] as Vector3).z - (pts[i - 1] as Vector3).z > 0.3:
			groups.append([])
		(groups[groups.size() - 1] as Array).append(pts[i])
	if groups.size() != defaults.size():
		return []
	var out := []
	for gi in groups.size():
		var nc: int = (defaults[gi] as PackedVector3Array).size()
		var cs := _by_angle(groups[gi]) if (groups[gi] as Array).size() == nc else _ring_corners(groups[gi])   # (lofted through its corners: they're its points)
		if cs.size() != nc:
			return []
		# (turned and started as the design's section: its faces' order)
		var best := INF
		var best_r := PackedVector3Array()
		for rev in 2:
			var t := cs.duplicate()
			if rev == 1:
				t.reverse()
			for sh in nc:
				var d := 0.0
				for q in nc:
					d += t[(q + sh) % nc].distance_squared_to(defaults[gi][q])
				if d < best:
					best = d
					best_r = PackedVector3Array()
					for q in nc:
						best_r.append(t[(q + sh) % nc])
		out.append(best_r)
	return out


## A section's points in order round its middle.
static func _by_angle(g: Array) -> PackedVector3Array:
	var c := Vector3.ZERO
	for p: Vector3 in g:
		c += p
	c /= g.size()
	g.sort_custom(func(a, b): return atan2(a.y - c.y, a.x - c.x) < atan2(b.y - c.y, b.x - c.x))
	return PackedVector3Array(g)


## One section's outline (its points, any order - sampled evenly round it, its corners cut) to its corners, round it.
static func _ring_corners(g: Array) -> PackedVector3Array:
	g = Array(_by_angle(g))
	var n := g.size()
	if n < 3:
		return PackedVector3Array()
	var dirs: Array = []
	for i in n:
		dirs.append(Vector2((g[(i + 1) % n] as Vector3).x - (g[i] as Vector3).x, (g[(i + 1) % n] as Vector3).y - (g[i] as Vector3).y).normalized())
	var turns: Array = []
	for i in n:
		turns.append(absf((dirs[(i - 1 + n) % n] as Vector2).angle_to(dirs[i])) > 0.02)
	var s0 := turns.find(false)
	if s0 < 0:
		return PackedVector3Array()
	var out := PackedVector3Array()
	var i := 0
	while i < n:
		var k := (s0 + i) % n
		if not turns[k]:
			i += 1
			continue
		var run := 1
		while run < 5 and turns[(k + run) % n]:
			run += 1
		var p: Vector3 = g[k]
		var d: Vector2 = dirs[(k - 1 + n) % n]
		if run == 1:
			out.append(p)   # (a point on the corner)
		elif run == 2:
			# (a corner cut: the sides' lines either side crossed)
			var q: Vector3 = g[(k + 1) % n]
			out.append(_cross(p, d, q, dirs[(k + 1) % n]))
		elif run <= 4:
			# (a short side with a point or two on it - between the two sides' cut corners: its line through
			# them - through one, along the sides' bisector, a chamfer's)
			var q: Vector3 = g[(k + 1) % n]
			var r: Vector3 = g[(k + run - 1) % n]
			var e: Vector2 = dirs[(k + run - 1) % n]
			var mdir: Vector2 = (d + e).normalized() if run == 3 else dirs[(k + 1) % n]
			if mdir == Vector2.ZERO:
				return PackedVector3Array()
			out.append(_cross(p, d, q, mdir))
			out.append(_cross(q, mdir, r, e))
		else:
			return PackedVector3Array()   # (sides too short to read: not a section's outline)
		i += run
	return out


## Where the line through `p` along `d` meets the one through `q` along `e` (in the section's plane).
static func _cross(p: Vector3, d: Vector2, q: Vector3, e: Vector2) -> Vector3:
	var den := d.cross(e)
	if absf(den) < 1e-6:
		return (p + q) * 0.5
	var t := (Vector2(q.x, q.y) - Vector2(p.x, p.y)).cross(e) / den
	return Vector3(p.x + d.x * t, p.y + d.y * t, (p.z + q.z) * 0.5)


## (Finish: a nacelle) Each face its zone by the profile's stretch it's on (NACELLE_PROF's - nearest, about
## the nacelle's axis args.c), no face collapsed to a point.
static func nacelle(mesh: ArrayMesh, args: Dictionary) -> ArrayMesh:
	var c: Vector2 = args.get("c", Vector2.ZERO)
	var pa := PackedVector2Array()
	var zs := PackedInt32Array()
	for q: Array in NACELLE_PROF:
		pa.append(Vector2(q[0], q[1]))
		zs.append(int(q[2]))
	return _paint(mesh, func(cen: Vector3) -> int:
		var at := Vector2(cen.z, Vector2(cen.x, cen.y).distance_to(c) / NACELLE_R)
		var best := INF
		var zone := 0
		for k in pa.size() - 1:
			if at.x < minf(pa[k].x, pa[k + 1].x) - 0.6 or at.x > maxf(pa[k].x, pa[k + 1].x) + 0.6:
				continue   # (only the stretches about its place along)
			var d := at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, pa[k], pa[k + 1]))
			if d < best:
				best = d
				zone = zs[k + 1]
		return zone)


## (Finish) The mesh in one zone (args.zone).
static func painted(mesh: ArrayMesh, args: Dictionary) -> ArrayMesh:
	var z := int(args.get("zone", EmpireKit.MAIN))
	return _paint(mesh, func(_c: Vector3) -> int: return z)


## The mesh's faces, each in the zone `zone_at(its middle)` (EmpireKit's colours), as one triangle list.
static func _paint(mesh: ArrayMesh, zone_at: Callable) -> ArrayMesh:
	var a := ECurveKit.arrays_of(mesh)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, ix.size(), 3):
		var p0 := v[ix[t]]
		var p1 := v[ix[t + 1]]
		var p2 := v[ix[t + 2]]
		if (p1 - p0).cross(p2 - p0).length_squared() < 1e-10:
			continue   # (collapsed at a pole)
		var col := Color(int(zone_at.call((p0 + p1 + p2) / 3.0)) / 16.0, 0.0, 0.0, 1.0)
		for k in 3:
			st.set_color(col)
			st.set_normal(nr[ix[t + k]] if not nr.is_empty() else (p2 - p0).cross(p1 - p0).normalized())
			st.set_uv(uv[ix[t + k]] if not uv.is_empty() else Vector2.ZERO)
			st.add_vertex(v[ix[t + k]])
	return ECurveKit.of_arrays(st.commit_to_arrays())


## (Its model saved in Morpheas) Read again for the next ship made of it.
static func forget() -> void:
	CosmosShip.finish_tasks()
	CosmosShip._arrays = {}
	_mesh = null
	_glass = null


## The hull as meshes (made once a run, shared - the Minoan haulers wear it too).
static func meshes() -> Array:
	if _mesh == null:
		var a: Dictionary = CosmosShip.hull_arrays()
		_mesh = ArrayMesh.new()
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a["hull"])
		_mesh.set_meta("verts", a["hull"][Mesh.ARRAY_VERTEX])   # (its shape, for the rooms inside it: CosmosNpcInterior)
		_mesh.set_meta("design", MODEL.get_file().get_basename())   # (which rooms' model fits it: TraderInteriorLook)
		LodKit.later(_mesh, [a["hull"]], 0, true)   # (its levels of detail, morphing - LodKit, LodMorph)
		_glass = ArrayMesh.new()
		_glass.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a["glass"])
		_glass.set_meta("hull_verts", a["glass"][Mesh.ARRAY_VERTEX])   # (its windows solid too: CosmosHullGrid)
		_mesh.set_meta("seal", seal())   # (the tail's doorway closed - open only while its ramp's down)
	return [_mesh, _glass]


## The tail's doorway as two triangles (ship space): what closes it for the hull's
## solid (CosmosHullGrid) - the door itself is the inside's.
static func seal() -> PackedVector3Array:
	var z: float = HULL[HULL.size() - 1][0]
	var x: float = DOOR[0]
	var a := Vector3(-x, DOOR[1], z)
	var b := Vector3(x, DOOR[1], z)
	var c := Vector3(x, DOOR[2], z)
	var d := Vector3(-x, DOOR[2], z)
	return PackedVector3Array([a, b, c, a, c, d])


## Another ship of this kind into `root`, scaled `k` (its middle at the root's,
## no rooms inside - dark behind its windows): the nozzles' places, for their glows.
static func place(root: Node3D, k: float) -> Array:
	var ms := meshes()
	var holder := Node3D.new()
	holder.name = "MinoanHull"
	holder.scale = Vector3.ONE * k
	holder.position = Vector3(0, 0, -0.5 * k)   # (nose -28 .. nozzles +29: about its middle)
	root.add_child(holder)
	var body := MeshInstance3D.new()
	body.mesh = ms[0]
	body.material_override = EmpireKit.mat("hull")
	holder.add_child(body)
	LodDriver.bind(body)   # (its levels' slide measured from its box)
	var gl := MeshInstance3D.new()
	gl.mesh = ms[1]
	gl.material_override = EmpireKit.glass()
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(gl)
	var out: Array = []
	for nc: Vector2 in NACELLES:
		out.append(holder.position + Vector3(nc.x, nc.y, NOZZLE_Z + 0.2) * k)
	return out

