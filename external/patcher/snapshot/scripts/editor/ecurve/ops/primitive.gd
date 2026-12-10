extends RefCounted
## Primitives (the toolbar's Add group): a new ECurve object from the kit (ec_kit.gd) - every face a quad, neutral,
## level 2. Kinds: box, sphere (a cube-sphere: no poles), tube (a cylinder, quad caps), torus, plane (a grid).
##   make(kind, args{size, radius, segments, rings, id}) -> ECO
##   run({}, sel, {kind, ...}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const K := U.K
const KINDS := ["box", "sphere", "tube", "torus", "plane"]


static func run(_o: Dictionary, _sel: Dictionary, args := {}) -> Dictionary:
	var kind := str(args.get("kind", "box"))
	if not kind in KINDS:
		return U.fail({}, U.sel_empty(), "Add: no primitive \"%s\"" % kind)
	var o := make(kind, args)
	return U.checked(o, U.sel_empty(), {}, U.sel_empty(), "Add " + kind)


static func make(kind: String, args := {}) -> Dictionary:
	var id := str(args.get("id", kind))
	var s := float(args.get("size", 1.0))
	var seg := maxi(4, int(args.get("segments", 16)) / 4 * 4)
	var o: Dictionary
	match kind:
		"sphere":
			o = K.quad_sphere(id, s * 0.5, Transform3D.IDENTITY, maxi(1, int(args.get("rings", 2))))
		"tube":
			o = K.tube(id, Vector3(0, -s * 0.5, 0), Vector3(0, s * 0.5, 0), s * 0.5, s * 0.5, seg)
		"torus":
			o = torus(id, s * 0.5, s * 0.15, seg, maxi(4, int(args.get("rings", 8)) / 4 * 4))
		"plane":
			o = grid(id, s, maxi(1, int(args.get("rings", 2))))
		_:
			o = K.box(id, Vector3.ONE * s)
	K._unemit(o)
	o["name"] = str(args.get("name", kind.capitalize()))
	return o


## A torus round Y: `seg` steps round, `ring` steps round the tube - quads that wrap both ways.
static func torus(id: String, r: float, tr: float, seg: int, ring: int) -> Dictionary:
	var o := ECO.make(id)
	for i in seg:
		var a := TAU * i / seg
		var c := Vector3(cos(a), 0, sin(a))
		for j in ring:
			var b := TAU * j / ring
			ECO.add_point(o, c * (r + tr * cos(b)) + Vector3.UP * tr * sin(b))
	for i in seg:
		for j in ring:
			var i2 := (i + 1) % seg
			var j2 := (j + 1) % ring
			ECO.add_face(o, i * ring + j, i * ring + j2, i2 * ring + j2, i2 * ring + j)
	if K._newell_of(o, 0).dot(U.centre(o, 0) - Vector3(U.centre(o, 0).x, 0, U.centre(o, 0).z).normalized() * r) < 0.0:
		for fi in ECO.face_count(o):
			K._flip(o, fi)
	return o


## A flat square grid on the ground, n x n quads facing up.
static func grid(id: String, size: float, n: int) -> Dictionary:
	var o := ECO.make(id)
	for i in n + 1:
		for j in n + 1:
			ECO.add_point(o, Vector3((float(i) / n - 0.5) * size, 0, (float(j) / n - 0.5) * size))
	for i in n:
		for j in n:
			var a := i * (n + 1) + j
			ECO.add_face(o, a, a + 1, a + n + 2, a + n + 1)
	if K._newell_of(o, 0).y < 0.0:
		for fi in ECO.face_count(o):
			K._flip(o, fi)
	return o
