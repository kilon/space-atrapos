extends RefCounted
## A vertex's type (back 2026-12-10, the user: "bring back smooth, sharp and freestyle type of vertices in the right click
## menu as before"): every picked vertex's edges made Bezier curves whose handle at that vertex is
##   smooth - along one tangent through the vertex (each edge's handle points away from the edge across the vertex
##            on the same loop: the curve runs on through it without a kink; no loop through it - a corner of 3 or 5
##            edges: the edge's direction laid onto the vertex's tangent plane);
##   sharp  - straight at the edge (a corner there: the edge leaves the vertex towards its other end);
##   free   - as the edge's shape is now, a handle of its own to drag (Edit mode draws the picked vertices' handles).
## The handle at each edge's other end is kept. An edge straight at both ends is a line again. The faces are untouched.
##   run(o, sel, {type: "smooth" | "sharp" | "free"}) -> {o, sel, error}

## Edge flags (s) marking an end Freestyle - the lower-numbered point's / the higher's: only those ends show handles in
## Edit mode (the user, 2026-12-10: "all vertices should be smooth or sharp by default depending on the shape they
## define, only me will change something to freestyle"). Set here only.
const FREE_LO := 8
const FREE_HI := 16

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const ECC := U.ECC


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var pts := U.points_of(o, sel)
	if pts.is_empty():
		return U.fail(o, sel, "Vertex type: pick vertices first (Edit mode)")
	var type := str(args.get("type", "smooth"))
	if not type in ["smooth", "sharp", "free"]:
		return U.fail(o, sel, "Vertex type: no type \"%s\"" % type)
	var w := ECO.copy(o)
	var p: PackedVector3Array = w["p"]
	var ad := ECO.adj(w)
	var pe: Array = ad["point_edges"]
	var pf: Array = ad["point_faces"]
	for v in pts:
		for nb in (pe[v] as PackedInt32Array):
			var h := handles(w, v, nb)
			var fb := FREE_LO if v < nb else FREE_HI   # (this end's Freestyle mark)
			var s := (int(ECO.edge(w, v, nb)["s"]) & ~ECO.AUTO & ~fb) | (fb if type == "free" else 0)
			var len := p[v].distance_to(p[nb])
			match type:
				"smooth":
					var m := ECO.loop_next(w, nb, v)   # (the point across v on the edge's loop)
					var d := p[nb] - p[m] if m >= 0 else Vector3.ZERO
					if d.length() < 1e-9:   # (no loop through it - a corner of 3 or 5 edges: along its tangent plane)
						var nn := Vector3.ZERO
						for fi in (pf[v] as PackedInt32Array):
							nn += U.normal(w, fi)
						d = p[nb] - p[v]
						if nn.length() > 1e-9:
							nn = nn.normalized()
							d -= nn * d.dot(nn)
					if d.length() < 1e-9:
						d = p[nb] - p[v]
					h[0] = p[v] + d.normalized() * len / 3.0
				"sharp":
					h[0] = p[v] + (p[nb] - p[v]) / 3.0
			if type != "free" and _straight(p[v], p[nb], h):
				ECO.set_edge(w, v, nb, ECO.LINE, PackedVector3Array(), s)
			else:
				ECO.set_edge(w, v, nb, ECO.BEZIER, h, s)
	return U.checked(w, sel, o, sel, "Vertex type")


## Edge a -> b as one cubic's handles [at a, at b] (its shape now: a line - at its thirds; an arc, a path - its end
## tangents).
static func handles(o: Dictionary, a: int, b: int) -> PackedVector3Array:
	var p: PackedVector3Array = o["p"]
	var e := ECC.of(o, a, b)
	if int(e["k"]) == ECO.LINE:
		return PackedVector3Array([p[a] + (p[b] - p[a]) / 3.0, p[b] + (p[a] - p[b]) / 3.0])
	var c: PackedVector3Array = ECC.to_bezier(e, p[a], p[b]).get("c", PackedVector3Array())
	if c.size() < 2:
		return PackedVector3Array([p[a] + (p[b] - p[a]) / 3.0, p[b] + (p[a] - p[b]) / 3.0])
	return PackedVector3Array([c[0], c[c.size() - 1]])


static func _straight(a: Vector3, b: Vector3, h: PackedVector3Array) -> bool:
	var tol := a.distance_to(b) * 1e-4 + 1e-7
	return h[0].distance_to(a + (b - a) / 3.0) < tol and h[1].distance_to(b + (a - b) / 3.0) < tol
