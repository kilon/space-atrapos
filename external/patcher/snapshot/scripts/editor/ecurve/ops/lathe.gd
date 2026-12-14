extends RefCounted
## Lathe (the right-click menu's Add row / an object's menu in Layers): each selected ECurve object's rim - its profile -
## turned a full circle round the model's up axis (Y, through its origin: Blender's Spin round the 3D cursor), a new
## object of quads; its rings arcs. A profile clear of the axis makes a ring (a disc off the axis - a torus; a rectangle -
## a washer); one with a side along the axis makes a solid, its poles capped with quads (a rectangle against the axis -
## a cylinder, a half disc - a sphere). The profile's curved edges are followed (resampled by arc length).
##   run(ECO, Transform3D object -> model, {seg, id}) -> {o (in model space), error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const LOFT := preload("res://scripts/editor/ecurve/ops/loft.gd")
const ECO := U.ECO
const K := U.K
const SEG := 16
const MAX_COUNT := 48


static func run(o: Dictionary, xf: Transform3D, args := {}) -> Dictionary:
	var s: Dictionary = LOFT.section(o, xf)
	if s.is_empty():
		return {"o": {}, "error": "%s has no open rim to turn (a closed object - a box, a sphere: use a plane or a disc as the profile)" % str(o.get("name", "it"))}
	var seg := maxi(4, int(args.get("seg", SEG)) / 4 * 4)
	var id := str(args.get("id", "lathe"))
	var n := clampi(int(s["n"]) + int(s["n"]) % 2, 4, MAX_COUNT)
	var pts: PackedVector3Array = LOFT.resample(s["pts"], bool(s["closed"]), n)
	var size := 0.0
	for q in pts:
		size = maxf(size, Vector2(q.x, q.z).length())
	if size < 1e-4:
		return {"o": {}, "error": "the profile lies on the axis - move it off the model's up axis"}
	var eps := size * 0.02
	var on := PackedByteArray()
	var any_on := false
	for q in pts:
		var b := Vector2(q.x, q.z).length() < eps
		on.append(1 if b else 0)
		any_on = any_on or b
	var out: Dictionary
	if not any_on or not bool(s["closed"]):
		out = _ring(id, pts, bool(s["closed"]), seg)
	else:
		# the run of points on the axis cut out: the profile from one end of it round to the other, its ends on the axis
		var start := -1
		for i in n:
			if on[i] and not on[(i + 1) % n]:
				start = i
				break
		if start < 0:
			return {"o": {}, "error": "the whole profile lies on the axis"}
		var prof := PackedVector3Array()
		var i := start
		prof.append(Vector3(0, pts[i].y, 0))
		i = (i + 1) % n
		while not on[i]:
			prof.append(pts[i])
			i = (i + 1) % n
		prof.append(Vector3(0, pts[i].y, 0))
		if prof.size() < 3:
			return {"o": {}, "error": "too little of the profile off the axis"}
		out = K.revolve(id, prof, Vector3.UP, seg, {"caps": "quad"})
		K._unemit(out)
	var err := str(ECO.validate(out))
	if err != "":
		return {"o": {}, "error": "the result isn't valid (%s)" % err}
	return {"o": out, "error": ""}


## A profile off the axis turned round it: a ring of rings - each profile point's circle (arcs), bands between them (the
## last back to the first when the profile is a loop).
static func _ring(id: String, prof: PackedVector3Array, closed: bool, seg: int) -> Dictionary:
	var o := K._new(id)
	var rs: Array = []
	for q in prof:
		var r := PackedInt32Array()
		for j in seg:
			r.append(K._add_point(o, Basis(Vector3.UP, TAU * j / seg) * q))
		for j in seg:
			var m := Basis(Vector3.UP, TAU * (j + 0.5) / seg) * q
			ECO.set_edge(o, r[j], r[(j + 1) % seg], ECO.ARC, PackedVector3Array([m]), 0)
		rs.append(r)
	for i in (rs.size() if closed else rs.size() - 1):
		K._band(o, rs[i], rs[(i + 1) % rs.size()], true, func(_j: int) -> int: return 0)
	K._outward(o)
	return o
