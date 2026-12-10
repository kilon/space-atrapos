extends RefCounted
## An edge's shape (Edit mode, edge select; the toolbar's Straight / Arc / Curve / Auto-smooth, Sharp, Seam; V cycles
## the shape, Shift+E sharp): every picked edge made
##   straight - a line;  arc - an exact arc (a straight edge bowed out 15% of its length along its faces' normal; a
##   curved one through its own middle);  curve - a Bezier path of the same shape (handles to drag);  auto - smooth
##   along its loop (Catmull-Rom handles from the neighbours);  sharp / seam - the flag set (on: true / false, else
##   toggled by the first edge's state);  cycle - the next of straight > arc > curve > auto > straight.
## The faces are untouched: still quads.
##   run(o, sel, {shape: "straight" | "arc" | "curve" | "auto" | "cycle" | "sharp" | "seam", on: bool}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const ECC := U.ECC
const SHAPES := ["straight", "arc", "curve", "auto"]


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var edges := U.edges_touched(o, sel)   # (a face: its four sides; vertices: the edges between them)
	if edges.is_empty():
		return U.fail(o, sel, "Edge shape: pick edges, faces or vertices first (Edit mode)")
	var shape := str(args.get("shape", "cycle"))
	var w := ECO.copy(o)
	if shape == "cycle":
		shape = SHAPES[(SHAPES.find(shape_of(w, edges[0])) + 1) % SHAPES.size()]
	var flag := ECO.SHARP if shape == "sharp" else ECO.SEAM if shape == "seam" else 0
	var on := bool(args.get("on", not (int(ECO.edge(w, edges[0].x, edges[0].y)["s"]) & flag))) if flag != 0 else false
	var p: PackedVector3Array = w["p"]
	var ef: Dictionary = ECO.adj(w)["edge_faces"]
	for k: Vector2i in edges:
		var a := k.x
		var b := k.y
		var e := ECO.edge(w, a, b)
		var s := int(e["s"])
		match shape:
			"straight":
				ECO.set_edge(w, a, b, ECO.LINE, PackedVector3Array(), s & ~ECO.AUTO)
			"arc":
				var full := ECC.of(w, a, b)
				var mid := ECC.point(full, p[a], p[b], 0.5)
				var line_mid := (p[a] + p[b]) * 0.5
				if mid.distance_to(line_mid) < p[a].distance_to(p[b]) * 0.01:
					var n := Vector3.ZERO
					for fi in (ef.get(k, PackedInt32Array()) as PackedInt32Array):
						n += U.normal(w, fi)
					if n.length() < 1e-9:
						n = (p[b] - p[a]).cross(Vector3.UP)
					mid = line_mid + n.normalized() * p[a].distance_to(p[b]) * 0.15
				ECO.set_edge(w, a, b, ECO.ARC, PackedVector3Array([mid]), s & ~ECO.AUTO)
			"curve":
				var bz := ECC.to_bezier(ECC.of(w, a, b), p[a], p[b])
				ECO.set_edge(w, a, b, ECO.BEZIER, bz["c"], s & ~ECO.AUTO)
			"auto":
				ECO.set_edge(w, a, b, ECO.BEZIER, PackedVector3Array(), s | ECO.AUTO)
			"sharp", "seam":
				var ns := (s | flag) if on else (s & ~flag)
				if flag == ECO.SHARP and on:
					ns &= ~(8 | 16)   # (one state: sharp is not Freestyle - element_state.gd)
				ECO.set_edge(w, a, b, int(e["k"]) if not (s & ECO.AUTO) else ECO.BEZIER, e["c"] if not (s & ECO.AUTO) else PackedVector3Array(), ns)
			_:
				return U.fail(o, sel, "Edge shape: no shape \"%s\"" % shape)
	return U.checked(w, sel, o, sel, "Edge shape")


## An edge's shape by name: straight, arc, curve or auto.
static func shape_of(o: Dictionary, k: Vector2i) -> String:
	var e := ECO.edge(o, k.x, k.y)
	if int(e["s"]) & ECO.AUTO:
		return "auto"
	match int(e["k"]):
		ECO.ARC: return "arc"
		ECO.BEZIER: return "curve"
	return "straight"
