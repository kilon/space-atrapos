@abstract
extends Node
## CurveTools 1/11 - the state (every member), the curves' shapes (sample, arcs, splines), the construction plane and
## snapping, and small lookups every part uses.
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

const Shapes := preload("res://scripts/editor/mesh/shapes.gd")
const MeshIO := preload("res://scripts/editor/mesh/mesh_io.gd")

const KINDS := ["line", "spline", "circle", "arc", "bezier", "path"]
const TOOLS := {
	"line": ["Line", "m_cv_line", "{key:cv_line}", "Click vertices on the plane: a polyline. Click its first vertex to close it; Enter, right-click\nor a double click ends it. Type a length + Enter for the next segment along the mouse's way."],
	"spline": ["Spline", "m_cv_spline", "{key:cv_spline}", "Click vertices: a smooth edge through them. Click the first vertex to close it; Enter or\nright-click ends it."],
	"circle": ["Circle", "m_cv_circle", "{key:cv_circle}", "Click the centre, then a vertex on the rim (or type the radius + Enter)."],
	"arc": ["Arc", "m_cv_arc", "{key:cv_arc}", "Three vertices: its start, its end, then one it passes through."],
	"rect": ["Rectangle", "m_cv_rect", "{key:cv_rect}", "Click a corner, then the opposite one (or type \"width height\" + Enter).\nAlt held: from the centre."],
	"polygon": ["Polygon", "m_cv_polygon", "{key:cv_polygon}", "Click the centre, then a corner. The wheel or + / - sets how many sides (or type the radius + Enter)."],
}
const PICK_PX := 9.0
const HANDLE_PX := 10.0
const SNAP_PX := 12.0
const CURVE_COL := Color(0.45, 0.85, 1.0)
const PICKED_PT_COL := Color(1.0, 0.62, 0.15)
const SEL_COL := Color(1.0, 0.72, 0.38)

var ed: Control
var layer: Control                 # (draws over the view)
var curves: Array = []:             # the model's curves (Dictionaries)
	set(v):
		curves = v
		_id_index = {}   # (a list swapped in - undo, a bake - may hold other curves at the same count: looked up afresh)
var sel: Array = []                # selected curve indices, in the order picked
## Object mode / Edit mode (Tab - as in Blender): in Object mode clicks pick whole solids; in Edit mode the
## edited solids' (ec_parts - instance ids) vertices, edges or faces, by ec_kind (0 / 1 / 2 - keys 1 / 2 / 3;
## 3: Auto - a click picks a vertex, again its edge, a face, the solid).
var ec_edit := false
var ec_kind := 0
var ec_parts: Array = []
var tool := ""                     # the sketching tool on ("" - none)
var placed := PackedVector3Array() # the tool's points so far (model space)
var cursor := Vector3.INF          # where the next point would go (snapped)
var snap_kind := ""                # "grid", "point", "end", "mid", "centre", "vertex", "" (free)
var typed := ""                    # numbers typed while sketching / in an operation
var sides := 6
## The construction plane: "auto", "ground", "front", "side", "view", "selection".
var plane_mode := "auto"
var plane := {}                    # {o, n, u, v} model space (the one in use)
var grid_step := 0.05
var snap_grid := true
var snap_points := true
var pipe_r := 0.05
var segs := 32                     # (revolve / round things: steps round)
var op := {}                       # an interactive operation (extrude / offset / fillet): its state
var _drag := {}                    # a handle or curve being dragged
var _cam_was := Transform3D()
var _vertex_cache := PackedVector3Array()
var _vertex_key := -1
var _preview: MeshInstance3D
var _panel_btns := {}
var _plane_btns := {}
var _info: Label
var _last_click := 0
# (The SOLID box's controls are kept in _panel_btns as "w_<name>", and the next curve id in a meta:
# no new member variables - so a change hot reloads into an editor that's open.)


## Each curve's placement in the model, by id: the part made from it (the first) carries it - move,
## turn or scale a solid and its curves go with it; a live boolean's B: A's place times B's place in A.
## Curves no solid uses aren't in it (they're where their points say).
func owner_xfs() -> Dictionary:
	var out := {}
	if ed == null or ed.model == null:
		return out
	var inv := _mx().affine_inverse()
	for p: MeshInstance3D in ed.parts():
		if p.has_meta("curve_solid"):
			_own(p.get_meta("curve_solid"), inv * p.global_transform, out)
	return out


static func _own(spec: Dictionary, xf: Transform3D, out: Dictionary) -> void:
	for id in spec.get("ids", []) + [spec.get("axis", -1)]:
		if int(id) >= 0 and not out.has(int(id)):
			out[int(id)] = xf


## Curve `c`'s placement (from owner_xfs()).
static func cx(c: Dictionary, own: Dictionary) -> Transform3D:
	return own.get(int(c.get("id", -1)), Transform3D())


## A copy of `c` with its placement put into its points (a copy made from a placed curve: where it shows).
static func baked(c: Dictionary, x: Transform3D) -> Dictionary:
	var o := c.duplicate(true)
	if x == Transform3D():
		return o
	var k: PackedVector3Array = (o["ctrl"] as PackedVector3Array).duplicate()
	for j in k.size():
		k[j] = x * k[j]
	o["ctrl"] = k
	o["n"] = (x.basis * (c.get("n", Vector3.UP) as Vector3)).normalized()
	_xf_tangents(o, x.basis)
	return o


## A manual vertex's tangents (directions: no move) turned by `b` with the curve's points.
static func _xf_tangents(c: Dictionary, b: Basis) -> void:
	for key_ in ["tin", "tout"]:
		if c.has(key_):
			var tv: PackedVector3Array = (c[key_] as PackedVector3Array).duplicate()
			for j in tv.size():
				tv[j] = b * tv[j]
			c[key_] = tv


## A transform as 12 numbers (JSON, the glb's extras) and back.
static func xf_arr(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]


static func xf_of(a: Variant) -> Transform3D:
	if not a is Array or (a as Array).size() < 12:
		return Transform3D()
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))


## The next id a curve gets (each curve's id: what a solid's recipe names it by).
func _nid() -> int:
	return int(get_meta("next_curve_id", 1))


func _set_nid(n: int) -> void:
	set_meta("next_curve_id", n)


## A control of the SOLID box (null: not built).
func _w(k: String) -> Variant:
	var c = _panel_btns.get("w_" + k)
	return c if c != null and is_instance_valid(c) else null


# --- the curves' shapes (static: tests call them) ---------------------------------------

## Points along curve `c` (model space): a line's corners (rounded by its radii), a spline through
## its points, a circle, an arc, a bezier.
static func sample(c: Dictionary, per := 12) -> PackedVector3Array:
	var k: PackedVector3Array = c["ctrl"]
	var closed: bool = c.get("closed", false)
	match str(c["kind"]):
		"line":
			return _rounded(k, c.get("radii", PackedFloat32Array()), closed, c.get("n", Vector3.UP))
		"spline":
			return catmull(k, closed, per)
		"path":
			return path_pts(k, c.get("sharp", PackedByteArray()), closed, per, c.get("tin", PackedVector3Array()), c.get("tout", PackedVector3Array()))
		"circle":
			if k.size() < 2:
				return k.duplicate()
			return circle_pts(k[0], k[0].distance_to(k[1]), c.get("n", Vector3.UP), k[1] - k[0], int(c.get("steps", 64)))   # (64 round - fewer when the curve says: a generator's tube)
		"arc":
			return arc3(k[0], k[2], k[1], 48) if k.size() >= 3 else k.duplicate()
		"bezier":
			var out := PackedVector3Array()
			if k.size() < 4:
				return k.duplicate()
			for i in 33:
				var t := i / 32.0
				var u := 1.0 - t
				out.append(k[0] * (u * u * u) + k[1] * (3.0 * u * u * t) + k[2] * (3.0 * u * t * t) + k[3] * (t * t * t))
			return out
	return k.duplicate()


## A path: a curve through its points, smooth through most, broken at the `sharp` ones (corners):
## between two corners a smooth run (a spline through the points between) or, with none between, a
## straight side. (What a boolean of curves leaves: straight sides and arcs with few points.)
static func path_pts(k: PackedVector3Array, sharp: PackedByteArray, closed: bool, per := 12, tin := PackedVector3Array(), tout := PackedVector3Array()) -> PackedVector3Array:
	var n := k.size()
	var corners := PackedInt32Array()
	for i in n:
		if (i < sharp.size() and sharp[i] >= 1) or (not closed and (i == 0 or i == n - 1)):
			corners.append(i)   # (a corner - or a vertex shaped by hand: the runs either side end there)
	if corners.is_empty():
		return catmull(k, closed, per)
	var out := PackedVector3Array()
	var cn := corners.size()
	var runs := cn if closed else cn - 1
	for r in runs:
		var a := corners[r]
		var b := corners[(r + 1) % cn]
		var piece := PackedVector3Array()
		var j := a
		while true:
			piece.append(k[j])
			if j == b and piece.size() > 1:
				break
			j = (j + 1) % n
			if piece.size() > n + 1:
				break
		var manual := (a < sharp.size() and sharp[a] == 2) or (b < sharp.size() and sharp[b] == 2)
		if manual:
			# (a run ending at a vertex shaped by hand: span by span, each a cubic - its tangent there the
			# one dragged out, the others as a smooth run's)
			var s := a
			while true:
				var t := (s + 1) % n
				var sp := _path_span(k, sharp, closed, tin, tout, s, per)
				sp.remove_at(sp.size() - 1)
				out.append_array(sp)
				s = t
				if s == b:
					break
		elif piece.size() <= 2:
			out.append(piece[0])   # (a straight side: its corner)
		else:
			var arc := _arc_run(piece)   # (its points on one circle - a boolean's arc: drawn exactly)
			var sp := arc if not arc.is_empty() else catmull(piece, false, per)
			sp.remove_at(sp.size() - 1)
			out.append_array(sp)
	if not closed:
		out.append(k[n - 1])
	return out


## A path's span from point `a` to the next: a cubic whose ends leave and arrive along each point's tangent
## (_path_tangent) - `per` + 1 points, both ends included.
static func _path_span(k: PackedVector3Array, sharp: PackedByteArray, closed: bool, tin: PackedVector3Array, tout: PackedVector3Array, a: int, per := 12) -> PackedVector3Array:
	var n := k.size()
	var b := (a + 1) % n
	var p0 := k[a]
	var p3 := k[b]
	var p1 := p0 + _path_tangent(k, sharp, closed, tin, tout, a, true) / 3.0
	var p2 := p3 - _path_tangent(k, sharp, closed, tin, tout, b, false) / 3.0
	var out := PackedVector3Array()
	for i in per + 1:
		var t := float(i) / per
		var u := 1.0 - t
		out.append(p0 * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + p3 * (t * t * t))
	return out


## A path's tangent at point `i`, leaving it (`out`) or arriving: a vertex shaped by hand - the one dragged
## out of it (tout / tin); a corner or an open end - straight along its side; a smooth bend - along the line
## from the point before it to the one after.
static func _path_tangent(k: PackedVector3Array, sharp: PackedByteArray, closed: bool, tin: PackedVector3Array, tout: PackedVector3Array, i: int, out: bool) -> Vector3:
	var n := k.size()
	var mode := int(sharp[i]) if i < sharp.size() else 0
	if mode == 2:
		var tv := tout if out else tin
		if i < tv.size():
			return tv[i]
	var has_prev := closed or i > 0
	var has_next := closed or i < n - 1
	var prev := k[(i - 1 + n) % n]
	var next := k[(i + 1) % n]
	if mode == 1 or mode == 2 or not has_prev or not has_next:
		# (a corner or an end: along the bend of the next two points that way, as a smooth run keeps it to
		# its end - straight when the next is a corner too: a straight side)
		var dir_ok := has_next if out else has_prev
		if not dir_ok:
			return (next - k[i]) if has_next else (k[i] - prev)
		var i1 := (i + 1) % n if out else (i - 1 + n) % n
		var i2 := (i + 2) % n if out else (i - 2 + n) % n
		var far_ok := closed or (i + 2 < n if out else i - 2 >= 0)
		var m1 := int(sharp[i1]) if i1 < sharp.size() else 0
		if not far_ok or m1 == 1 or (not closed and (i1 == 0 or i1 == n - 1)):
			return (k[i1] - k[i]) if out else (k[i] - k[i1])
		var d := (-3.0 * k[i] + 4.0 * k[i1] - k[i2]) * 0.5
		return d if out else -d
	return (next - prev) * 0.5


## A centripetal Catmull-Rom spline through `k` (`per` points a span).
static func catmull(k: PackedVector3Array, closed: bool, per := 12) -> PackedVector3Array:
	var n := k.size()
	if n < 3:
		return k.duplicate()
	var out := PackedVector3Array()
	var spans := n if closed else n - 1
	for s in spans:
		var p1 := k[s]
		var p2 := k[(s + 1) % n]
		# (an open end: a point beyond it carrying on the bend of the last three - an arc stays round
		# to its end, not straightened)
		var p0 := k[(s - 1 + n) % n] if (closed or s > 0) else _beyond(k[0], k[1], k[2])
		var p3 := k[(s + 2) % n] if (closed or s + 2 < n) else _beyond(k[n - 1], k[n - 2], k[n - 3])
		var t0 := 0.0
		var t1 := t0 + maxf(sqrt(p0.distance_to(p1)), 1e-4)
		var t2 := t1 + maxf(sqrt(p1.distance_to(p2)), 1e-4)
		var t3 := t2 + maxf(sqrt(p2.distance_to(p3)), 1e-4)
		for i in per:
			var t := lerpf(t1, t2, float(i) / per)
			var a1 := p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
			var a2 := p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
			var a3 := p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
			var b1 := a1 * ((t2 - t) / (t2 - t0)) + a2 * ((t - t0) / (t2 - t0))
			var b2 := a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
			out.append(b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1)))
	if not closed:
		out.append(k[n - 1])
	return out


## The run of points `piece` as an exact arc when they all lie on one circle (through its ends and
## middle point; [] - they don't: a spline then).
static func _arc_run(piece: PackedVector3Array) -> PackedVector3Array:
	var a := piece[0]
	var b := piece[piece.size() - 1]
	var mid := piece[piece.size() / 2]
	var ctr := circumcentre(a, mid, b)
	if ctr == Vector3.INF:
		return PackedVector3Array()
	var r := a.distance_to(ctr)
	var tol := maxf(r * 4e-3, 1e-5)   # (a boolean's corners lie on the outline's straight sides: up to ~0.12% of r inside the circle)
	var nn := (mid - a).cross(b - a)
	for q in piece:
		if absf(q.distance_to(ctr) - r) > tol or absf((q - a).dot(nn.normalized())) > tol:
			return PackedVector3Array()
	var ang := (a - ctr).angle_to(mid - ctr) + (mid - ctr).angle_to(b - ctr)
	return arc3(a, b, mid, maxi(4, int(ceil(rad_to_deg(ang) / 4.0))))


## A point beyond end `a` carrying on the bend of `a`, `b`, `c` (the circle through them, as far
## before `a` as `b` is after it; in a row: straight on).
static func _beyond(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ctr := circumcentre(a, b, c)
	var nn := (b - a).cross(c - a)
	if ctr == Vector3.INF or nn.length() < 1e-12:
		return a * 2.0 - b
	nn = nn.normalized()
	var ang := (a - ctr).signed_angle_to(b - ctr, nn)
	return ctr + (a - ctr).rotated(nn, -ang)


## A circle round `c` of radius `r` in the plane facing `n`, starting towards `start`.
static func circle_pts(c: Vector3, r: float, n: Vector3, start: Vector3, count := 64) -> PackedVector3Array:
	var nn := n.normalized()
	var u := (start - nn * start.dot(nn))
	u = u.normalized() if u.length() > 1e-6 else _any_perp(nn)
	var v := nn.cross(u)
	var out := PackedVector3Array()
	for i in count:
		var a := TAU * i / count
		out.append(c + (u * cos(a) + v * sin(a)) * r)
	return out


## The arc from `a` to `b` through `m` (a straight line if the three are in a row).
static func arc3(a: Vector3, b: Vector3, m: Vector3, count := 48) -> PackedVector3Array:
	var ctr := circumcentre(a, m, b)
	if ctr == Vector3.INF:
		return PackedVector3Array([a, b])
	var n := (m - a).cross(b - a).normalized()
	var u := (a - ctr).normalized()
	var v := n.cross(u)
	var r := a.distance_to(ctr)
	var ang_b := fposmod(atan2((b - ctr).dot(v), (b - ctr).dot(u)), TAU)
	var out := PackedVector3Array()
	for i in count + 1:
		var t := ang_b * i / count
		out.append(ctr + (u * cos(t) + v * sin(t)) * r)
	return out


## The centre of the circle through three points (INF: they're in a row).
static func circumcentre(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var n := ab.cross(ac)
	var d := 2.0 * n.length_squared()
	if d < 1e-12:
		return Vector3.INF
	return a + (n.cross(ab) * ac.length_squared() + ac.cross(n) * ab.length_squared()) / d


static func _any_perp(n: Vector3) -> Vector3:
	var a := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	return n.cross(a).normalized()


## A polyline with its corners rounded: corner i by radii[i] (an arc tangent to both sides).
static func _rounded(k: PackedVector3Array, radii: PackedFloat32Array, closed: bool, n: Vector3) -> PackedVector3Array:
	var m := k.size()
	if radii.is_empty() or m < 3:
		return k.duplicate()   # (a copy: callers turn it round - never the curve's own points)
	var out := PackedVector3Array()
	for i in m:
		var r := radii[i] if i < radii.size() else 0.0
		var ends := (i == 0 or i == m - 1) and not closed
		if r <= 1e-6 or ends:
			out.append(k[i])
			continue
		var p := k[i]
		var a := k[(i - 1 + m) % m]
		var b := k[(i + 1) % m]
		var da := (a - p).normalized()
		var db := (b - p).normalized()
		var cosang := clampf(da.dot(db), -1.0, 1.0)
		var half := acos(cosang) * 0.5
		if half < 1e-3 or half > PI * 0.5 - 1e-3:
			out.append(p)
			continue
		# (the tangent points: as far back as the radius needs, no further than half a side)
		var back := r / tan(half)
		var lim := minf(p.distance_to(a), p.distance_to(b)) * 0.5
		if back > lim:
			back = lim
			r = back * tan(half)
		if r < 1e-6 or (da + db).length() < 1e-6:
			out.append(p)   # (a point on top of its neighbour, or no room: left sharp)
			continue
		var t0 := p + da * back
		var t1 := p + db * back
		var ctr := p + (da + db).normalized() * (r / sin(half))
		var steps := maxi(3, int(ceil((PI - 2.0 * half) / deg_to_rad(10.0))))
		var u := (t0 - ctr).normalized()
		var ax := (t0 - ctr).cross(t1 - ctr).normalized()
		var sweep := (PI - 2.0 * half)
		for s in steps + 1:
			out.append(ctr + u.rotated(ax, sweep * s / steps) * r)
	return out


# --- the construction plane ----------------------------------------------------------------

static func plane_of(mode: String, cam_basis := Basis()) -> Dictionary:
	match mode:
		"front": return _plane(Vector3.ZERO, Vector3.BACK, Vector3.RIGHT)
		"side": return _plane(Vector3.ZERO, Vector3.RIGHT, Vector3.BACK * -1.0)
		"view": return _plane(Vector3.ZERO, cam_basis.z, cam_basis.x)
	return _plane(Vector3.ZERO, Vector3.UP, Vector3.RIGHT)


static func _plane(o: Vector3, n: Vector3, u: Vector3) -> Dictionary:
	n = n.normalized()
	u = (u - n * u.dot(n))
	u = u.normalized() if u.length() > 1e-6 else _any_perp(n)
	return {"o": o, "n": n, "u": u, "v": n.cross(u)}


## The model's transform (model space <-> the view's world).
func _mx() -> Transform3D:
	return ed.model.global_transform if ed.model else Transform3D()


## The plane for a new sketch from the mouse at `at`: Auto - the part's surface under it.
func _plane_for(at: Vector2) -> Dictionary:
	if plane_mode == "auto":
		var hit := _surface_hit(at)
		if not hit.is_empty():
			return _plane(hit["p"], hit["n"], Vector3.RIGHT if absf(hit["n"].x) < 0.9 else Vector3.BACK)
		return plane_of("ground")
	if plane_mode == "view":
		return plane_of("view", _mx().basis.inverse() * ed.view.cam.global_basis)
	if plane_mode == "selection":
		var p := selection_plane()
		return p if not p.is_empty() else plane_of("ground")
	return plane_of(plane_mode)


## The selection's plane: the selected faces' (edit mode), else the first selected curve's.
func selection_plane() -> Dictionary:
	if ed.mode == "edit" and ed.em != null and ed.part != null:
		var ids: PackedInt32Array = ed.selected_points()
		if ids.size() >= 3:
			var DT: GDScript = load("res://scripts/editor/mesh/deform_tools.gd")
			var n: Vector3 = DT.faces_normal(ed.em, ed.sel_t) if ed.sel_kind != 0 else Vector3.ZERO
			if n == Vector3.ZERO:
				n = DT.fit_normal(ed.em.points, ids)
			var pxf: Transform3D = _mx().affine_inverse() * ed.part.global_transform
			var c: Vector3 = pxf * ed.em.centroid(ids)
			return _plane(c, (pxf.basis * n).normalized(), Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.BACK)
	if not sel.is_empty():
		var c := baked(curves[sel[0]], cx(curves[sel[0]], owner_xfs()))
		var k: PackedVector3Array = c["ctrl"]
		return _plane(k[0], c.get("n", Vector3.UP), (k[1] - k[0]) if k.size() > 1 else Vector3.RIGHT)
	return {}


## A part's surface under the mouse: {p, n} in model space ({} - none).
func _surface_hit(at: Vector2) -> Dictionary:
	var r: Array = ed.view.ray(at)
	var best := INF
	var out := {}
	for p: MeshInstance3D in ed.parts():
		if not p.visible or p.mesh == null:
			continue
		var tm := p.mesh.generate_triangle_mesh()
		if tm == null:
			continue
		var inv := p.global_transform.affine_inverse()
		var o: Vector3 = inv * (r[0] as Vector3)
		var d: Vector3 = (inv.basis * (r[1] as Vector3)).normalized()
		var hit := tm.intersect_ray(o, d)
		if hit.is_empty():
			continue
		var wp: Vector3 = p.global_transform * (hit["position"] as Vector3)
		var dist := wp.distance_to(r[0])
		if dist < best:
			best = dist
			var mi := _mx().affine_inverse()
			var wn: Vector3 = (p.global_transform.basis.inverse().transposed() * (hit["normal"] as Vector3)).normalized()
			out = {"p": mi * wp, "n": (mi.basis * wn).normalized()}
	return out


## The mouse on plane `pl` (model space), INF if the plane's edge-on.
func _on_plane(at: Vector2, pl: Dictionary) -> Vector3:
	var mx := _mx()
	var hit = ed.view.on_plane(at, mx * (pl["o"] as Vector3), (mx.basis * (pl["n"] as Vector3)).normalized())
	return mx.affine_inverse() * (hit as Vector3) if hit != null else Vector3.INF


func _screen(p: Vector3) -> Vector2:
	var w := _mx() * p
	return Vector2(-1e6, -1e6) if ed.view.behind(w) else ed.view.project(w)


## Where a point goes for the mouse at `at` on plane `pl`: a curve's or part's point near it, else
## the grid (Ctrl: free). Sets snap_kind.
func snap(at: Vector2, pl: Dictionary, free := false) -> Vector3:
	var p := _on_plane(at, pl)
	snap_kind = ""
	if p == Vector3.INF or free:
		return p
	if snap_points:
		var best := SNAP_PX
		var got := Vector3.INF
		for cand in _snap_candidates():
			var d := _screen(cand[0]).distance_to(at)
			if d < best:
				best = d
				got = cand[0]
				snap_kind = cand[1]
		if got != Vector3.INF:
			return got
	if snap_grid and grid_step > 0.0:
		var o: Vector3 = pl["o"]
		var u: Vector3 = pl["u"]
		var v: Vector3 = pl["v"]
		var a := snappedf((p - o).dot(u), grid_step)
		var b := snappedf((p - o).dot(v), grid_step)
		snap_kind = "grid"
		return o + u * a + v * b
	return p


## Points to snap to: [model-space point, kind].
func _snap_candidates() -> Array:
	var out := []
	var own := owner_xfs()
	for c0 in curves:
		if c0.get("hidden", false):
			continue
		var c := baked(c0, cx(c0, own))
		var k: PackedVector3Array = c["ctrl"]
		match str(c["kind"]):
			"circle":
				out.append([k[0], "centre"])
				for q in circle_pts(k[0], k[0].distance_to(k[1]), c["n"], k[1] - k[0], 4):
					out.append([q, "point"])
			_:
				var s := sample(c)
				if not s.is_empty() and not c.get("closed", false):
					out.append([s[0], "end"])
					out.append([s[s.size() - 1], "end"])
				for i in k.size():
					out.append([k[i], "point"])
					if str(c["kind"]) == "line" and (i + 1 < k.size() or c.get("closed", false)):
						out.append([(k[i] + k[(i + 1) % k.size()]) * 0.5, "mid"])
	for q in placed:
		out.append([q, "point"])
	for q in _part_vertices():
		out.append([q, "vertex"])
	return out


## The visible parts' corner points (model space; kept till the model changes) - at most a few thousand.
func _part_vertices() -> PackedVector3Array:
	var key: int = ed._edit_count * 7919 + ed.parts().size() * 31 + (ed._undo.size() as int)
	if key == _vertex_key:
		return _vertex_cache
	_vertex_key = key
	var out := PackedVector3Array()
	var seen := {}
	var mi := _mx().affine_inverse()
	for p: MeshInstance3D in ed.parts():
		if not p.visible or p.mesh == null:
			continue
		var xf := mi * p.global_transform
		var fs := p.mesh.get_faces()
		if fs.size() > 12000:
			continue
		for q in fs:
			var w := xf * q
			var kk := Vector3i((w * 1000.0).round())
			if not seen.has(kk):
				seen[kk] = true
				out.append(w)
	_vertex_cache = out
	return out


func stop() -> void:
	tool = ""
	placed = PackedVector3Array()
	typed = ""
	plane = {}
	ed.view.hint = ""
	ed.view.queue_redraw()
	_refresh_panel()
	layer.queue_redraw()


## Adds curve `c` (one undo step); its index.
func add_curve(c: Dictionary) -> int:
	c = c.duplicate(true)
	_fresh(c)
	if not c.has("name"):
		c["name"] = "%s %d" % [str(c["kind"]).capitalize(), curves.size() + 1]
	var before := _state()
	curves.append(c)
	sel = [curves.size() - 1]
	_changed("Add " + str(c["kind"]), before)
	return curves.size() - 1


## `c` given an id of its own (a new curve, or a copy).
func _fresh(c: Dictionary) -> Dictionary:
	c["id"] = _nid()
	_set_nid(_nid() + 1)
	return c


## The curve with id `id` ({} - none).
func curve_by_id(id: int) -> Dictionary:
	# (looked up by id through a map that checks itself - made again when it's out of date: thousands of
	# edges, a search each, every frame of a drag was most of its time)
	var i := int(_id_index.get(id, -1))
	if i >= 0 and i < curves.size() and int(curves[i].get("id", -1)) == id:
		return curves[i]
	if i < 0 and id <= int(_id_index.get(-2, -1)) and int(_id_index.get(-3, -1)) == curves.size():
		return {}   # (not there when the map was made, and older than it: gone - no search)
	_id_index = {}
	var top := -1
	for k in curves.size():
		var ck := int(curves[k].get("id", -1))
		_id_index[ck] = k
		top = maxi(top, ck)
	_id_index[-2] = top   # (the newest id then)
	_id_index[-3] = curves.size()
	i = int(_id_index.get(id, -1))
	return curves[i] if i >= 0 else {}


var _id_index := {}   # curve id -> its index in curves (checked on each use; -2: the newest id, -3: how many)


## The curves with these ids, in order ([] if one of them is gone).
func curves_of(ids: Array) -> Array:
	var out := []
	for id in ids:
		var c := curve_by_id(int(id))
		if c.is_empty():
			return []
		out.append(c)
	return out


# --- symmetry and mirroring -------------------------------------------------------------------

## Whether symmetry's on (the editor's X / Y / Z: a dragged vertex's twin across the model follows).
func _sym_on() -> bool:
	return ed != null and (ed.sym[0] or ed.sym[1] or ed.sym[2])


# --- curve operations ----------------------------------------------------------------------

func _need(n: int, what: String) -> bool:
	if sel.size() < n:
		ed._say("%s: select %s first (click an edge in the view; Shift+click: more)." % [what, "an edge" if n == 1 else "%d edges" % n])
		return false
	return true


## Every curve id recipe `spec` uses.
static func spec_ids(spec: Dictionary) -> Array:
	var out: Array = (spec.get("ids", []) as Array).duplicate()
	if int(spec.get("axis", -1)) >= 0:
		out.append(spec["axis"])
	return out


# --- the tab --------------------------------------------------------------------------------

## The selected part's recipe ({} - not made from curves, or a plain mesh now).
func part_spec() -> Dictionary:
	var p: MeshInstance3D = ed.part
	return p.get_meta("curve_solid") if p and is_instance_valid(p) and p.has_meta("curve_solid") else {}


## The step at `path` (keys "a" / "b" down a boolean's sides) of recipe `spec`.
static func node_at(spec: Dictionary, path: Array) -> Dictionary:
	var n := spec
	for k in path:
		n = n.get(k, {})
	return n


## Recipe `spec` with the step at `path` replaced by `node` (a new copy).
static func with_node(spec: Dictionary, path: Array, node: Dictionary) -> Dictionary:
	if path.is_empty():
		return node.duplicate(true)
	var out := spec.duplicate(true)
	out[path[0]] = with_node(spec.get(path[0], {}), path.slice(1), node)
	return out


# --- parts: groups of solids (a Node3D in the model, saved in the glb) -------------------------------

## `n` is a part - a group of solids / meshes (made here, or read back from a glb: its extras say so).
static func is_group(n: Node) -> bool:
	if n == null or not n is Node3D or n is MeshInstance3D:
		return false
	if n.has_meta("part_group"):
		return true
	var ex = n.get_meta("extras", {})
	return ex is Dictionary and bool(ex.get("atrapos_group", false))


## The part (group) solid / mesh `p` is in (null: none).
func group_of(p: Node) -> Node3D:
	var n := p.get_parent() if p else null
	while n and n != ed.model:
		if is_group(n):
			return n
		n = n.get_parent()
	return null


## The solids and meshes in part `g`.
func group_parts(g: Node) -> Array:
	return ed.parts().filter(func(p): return g.is_ancestor_of(p))


func _mark_group(g: Node3D) -> void:
	g.set_meta("part_group", true)
	var ex: Dictionary = (g.get_meta("extras", {}) as Dictionary).duplicate() if g.get_meta("extras", {}) is Dictionary else {}
	ex["atrapos_group"] = true
	g.set_meta("extras", ex)


## The meshes baked solids' edges move (by their net id; kept for the session - after a load, the
## part's mesh as it was saved).
func _edge_bases() -> Dictionary:
	if not has_meta("edge_bases"):
		set_meta("edge_bases", {})
	return get_meta("edge_bases")


func _curve_index(id: int) -> int:
	if has_meta("idx_of"):
		return int((get_meta("idx_of") as Dictionary).get(id, -1))   # (while the overview's filled: looked up, not searched)
	if not curve_by_id(id).is_empty():
		return int(_id_index.get(id, -1))   # (the id map, made again if it's out of date)
	for i in curves.size():
		if int(curves[i].get("id", -1)) == id:
			return i
	return -1


# --- defined in the files above, called from below them ----------------------------------------
## Does mesh `m` carry vertex colours (a generator's paint: the empire hull shader reads its zones from them)?
static func _has_colors(m: Mesh) -> bool:
	return m != null and m.get_surface_count() > 0 and (LodKit.fmt(m, 0) & Mesh.ARRAY_FORMAT_COLOR) != 0


## Every edge id recipe `spec` is made from - the edges of its booleans' other sides too (into `out`).
static func all_ids(spec: Dictionary, out := {}) -> Dictionary:
	_own(spec, Transform3D(), out)
	for k in spec:
		if str(k) in ["mesh", "c0", "chains", "fv", "mats", "ids", "orig", "res_stack"]:
			continue
		var v: Variant = spec[k]
		if v is Dictionary:
			all_ids(v, out)
		elif v is Array:
			for e in v:
				if e is Dictionary:
					all_ids(e, out)
	return out


## ECurve objects `gone` deleted (already out of the scene): the edges only they were made from deleted with them -
## edges another ECurve object still uses, and a generator's own ("gen"), stay. How many went. (The caller's
## undo puts them back: _set_state of the state before.)
func drop_edges_of(gone: Array) -> int:
	var mine := {}
	for p in gone:
		if is_instance_valid(p) and p is Node:
			for q in ([p] + (p as Node).find_children("*", "MeshInstance3D", true, false)):
				if (q as Node).has_meta("curve_solid"):
					all_ids((q as Node).get_meta("curve_solid"), mine)
	if mine.is_empty():
		return 0
	var used := {}
	if ed and ed.model:
		for q in ed.parts():
			if (q as Node).has_meta("curve_solid") and (q as Node).is_inside_tree() and not gone.any(func(g): return is_instance_valid(g) and (g == q or (g as Node).is_ancestor_of(q))):
				all_ids((q as Node).get_meta("curve_solid"), used)
	var keep := []
	for c in curves:
		var id := int(c.get("id", -1))
		if mine.has(id) and not used.has(id) and not (c as Dictionary).has("gen"):
			continue
		keep.append(c)
	var n := curves.size() - keep.size()
	if n > 0:
		curves = keep
		sel = []
		if has_meta("idx_of"):
			remove_meta("idx_of")
		refresh_solids()
		_refresh_panel()
		layer.queue_redraw()
	return n


@abstract func _state() -> Array
@abstract func _set_state(st: Array) -> void
@abstract func _changed(name: String, before: Array) -> void
@abstract func _record(name: String, before: Array) -> void
@abstract func picked_patch() -> Dictionary
@abstract func _any_baked(idx: Array) -> bool
@abstract func _move_corner(ci: int, was: Vector3, to: Vector3) -> void
@abstract func _drag_solids() -> Dictionary
@abstract func _drag_delta(at: Vector2, stepped: bool) -> Vector3
@abstract func _warm_face_levels_done() -> bool
@abstract func _dragged_points() -> Array
@abstract func _find_twins(pts: Array) -> Array
@abstract func _move_twins(twins: Array) -> void
@abstract func _op_motion(at: Vector2) -> void
@abstract func confirm_op() -> void
@abstract func cancel_op() -> void
@abstract func set_recipe(new: Dictionary, what: String) -> void
@abstract func _fill_recipe(box: VBoxContainer, spec: Dictionary) -> void
@abstract func _curve_box_values() -> void
@abstract func _fill_tree() -> void
@abstract func edge_solid(p: MeshInstance3D, spec: Dictionary) -> ArrayMesh
@abstract func _all_items() -> Array
@abstract func update_ghosts() -> void
@abstract func _refresh_panel() -> void
@abstract func refresh_solids() -> void
@abstract func _sync_pick_overlay() -> void
@abstract func _begin_occ(drawing: bool) -> void
@abstract func _end_occ() -> void
@abstract func _hidden(w3: Vector3) -> bool
@abstract func auto_join(ps: Array = [], quiet := false, must: Array = []) -> bool
@abstract func merge_by_distance() -> int
@abstract func begin_face_extrude() -> void
@abstract func _face_extrude_preview(d: float) -> void
@abstract func _face_extrude_apply(d: float, before: Array) -> void
@abstract func convert_item(p: MeshInstance3D) -> Array
