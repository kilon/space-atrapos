extends RefCounted
## Smooth, sharp or Freestyle - one state for each vertex, edge and face, never two (the user, 2026-12-10: "an edge,
## vertex or face can be either sharp, smooth or free, only one state"; "selecting a face and marking it sharp marks all
## its edges as sharp and the face itself as sharp, the same applies for the other modes too"). What it works on is what
## the selection holds:
##   vertices (nothing else picked) - their type, vertex_type.gd: smooth (one tangent through), sharp (a corner: the
##            edges leave it straight), free (handles of its own to drag);
##   edges / faces (a face: its four sides) - each edge's state: sharp (a crease across it), free (handles of its own
##            at both ends, the shape kept), smooth (neither - its shape kept).
## A face's state is its sides' when they all share one.
##   run(o, sel, {state: "smooth" | "sharp" | "free"}) -> {o, sel, error}
## No class_name (loaded by path - ct_ops.op_script).

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const VT := preload("res://scripts/editor/ecurve/ops/vertex_type.gd")
const ECO := U.ECO
const ECC := U.ECC
const STATES := ["smooth", "sharp", "free"]
const FREE_BOTH := VT.FREE_LO | VT.FREE_HI


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var state := str(args.get("state", "smooth"))
	if not state in STATES:
		return U.fail(o, sel, "State: no state \"%s\"" % state)
	if kind_of(sel) == "vertex":
		return VT.run(o, sel, {"type": state})
	var edges := U.edges_touched(o, sel)
	if edges.is_empty():
		return U.fail(o, sel, "State: pick vertices, edges or faces first (Edit mode)")
	var w := ECO.copy(o)
	var p: PackedVector3Array = w["p"]
	for k: Vector2i in edges:
		var e := ECO.edge(w, k.x, k.y)
		var s := int(e["s"]) & ~ECO.SHARP & ~FREE_BOTH
		match state:
			"sharp":
				ECO.set_edge(w, k.x, k.y, int(e["k"]) if not (s & ECO.AUTO) else ECO.BEZIER, e["c"] if not (s & ECO.AUTO) else PackedVector3Array(), s | ECO.SHARP)
			"smooth":
				ECO.set_edge(w, k.x, k.y, int(e["k"]) if not (s & ECO.AUTO) else ECO.BEZIER, e["c"] if not (s & ECO.AUTO) else PackedVector3Array(), s)
			"free":   # (its shape now as a cubic's handles - a line at its thirds - to drag)
				ECO.set_edge(w, k.x, k.y, ECO.BEZIER, VT.handles(w, k.x, k.y), (s & ~ECO.AUTO) | FREE_BOTH)
	return U.checked(w, sel, o, sel, "State")


## What a selection's state applies to: "face" (faces picked), "edge" (edges), "vertex" (only vertices), "" (nothing).
static func kind_of(sel: Dictionary) -> String:
	var s := U.sel_of(sel)
	if not (s["f"] as PackedInt32Array).is_empty():
		return "face"
	if not (s["e"] as Array).is_empty():
		return "edge"
	if not (s["p"] as PackedInt32Array).is_empty():
		return "vertex"
	return ""


## Edge `k`'s state: sharp (a crease), free (handles of its own at an end), else smooth.
static func edge_state(o: Dictionary, k: Vector2i) -> String:
	var r: Variant = (o["e"] as Dictionary).get(k)
	var fl := int((r as Dictionary).get("s", 0)) if r is Dictionary else 0
	if fl & ECO.SHARP:
		return "sharp"
	if fl & FREE_BOTH:
		return "free"
	return "smooth"


## Vertex `v`'s type: free (a Freestyle mark at it), sharp (every edge leaves it straight), else smooth.
static func vertex_state(o: Dictionary, v: int, nbs: PackedInt32Array) -> String:
	var p: PackedVector3Array = o["p"]
	var straight := true
	for nb in nbs:
		var r: Variant = (o["e"] as Dictionary).get(ECO.ekey(v, nb))
		if r == null:
			continue   # (a line: straight)
		var fl := int((r as Dictionary).get("s", 0))
		if fl & (VT.FREE_LO if v < nb else VT.FREE_HI):
			return "free"
		var k := int((r as Dictionary).get("k", 0))
		if fl & ECO.AUTO or k == ECO.ARC:
			straight = false
		elif k == ECO.BEZIER:
			var c: PackedVector3Array = ECO.edge(o, v, nb)["c"]
			var d := p[nb] - p[v]
			if c.size() >= 2 and d.length() > 1e-9 and (c[0] - p[v]).length() > 1e-9 and (c[0] - p[v]).normalized().dot(d.normalized()) < 0.9998:
				straight = false
	return "sharp" if straight else "smooth"


## The selection's state when everything in it shares one, else "".
static func state_of(o: Dictionary, sel: Dictionary) -> String:
	var got := ""
	if kind_of(sel) == "vertex":
		var pe: Array = ECO.adj(o)["point_edges"]
		for v in U.points_of(o, sel):
			var st := vertex_state(o, v, pe[v])
			if got != "" and st != got:
				return ""
			got = st
		return got
	for k: Vector2i in U.edges_touched(o, sel):
		var st := edge_state(o, k)
		if got != "" and st != got:
			return ""
		got = st
	return got
