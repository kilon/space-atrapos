extends RefCounted
## Point shaping (the toolbar's Shape group): spherize - the selected points pushed onto a sphere round their middle,
## as big as they are from it on average; flatten - pressed onto their best-fit plane (or an axis plane). `amount` 0..1
## how far. Moves points only: the faces stay the quads they were.
##   run(o, sel, {kind: "spherize" | "flatten", amount: float, axis: -1 | 0 | 1 | 2}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var pts := U.points_of(o, sel)
	if pts.size() < 3:
		return U.fail(o, sel, "Shape: select three or more vertices")
	var w := ECO.copy(o)
	var p: PackedVector3Array = w["p"]
	var c := Vector3.ZERO
	for q in pts:
		c += p[q]
	c /= pts.size()
	var amt := clampf(float(args.get("amount", 1.0)), 0.0, 1.0)
	match str(args.get("kind", "spherize")):
		"spherize":
			var r := 0.0
			for q in pts:
				r += p[q].distance_to(c)
			r /= pts.size()
			for q in pts:
				var d := p[q] - c
				if d.length() > 1e-9:
					p[q] = p[q].lerp(c + d.normalized() * r, amt)
		"flatten":
			var n := Vector3.ZERO
			var ax := int(args.get("axis", -1))
			if ax >= 0 and ax <= 2:
				n[ax] = 1.0
			else:
				n = _fit_normal(p, pts, c)
			for q in pts:
				p[q] = p[q].lerp(p[q] - n * (p[q] - c).dot(n), amt)
		_:
			return U.fail(o, sel, "Shape: no such kind")
	w["p"] = p
	return U.checked(w, sel, o, sel, "Shape")


## The best-fit plane's normal through points `pts` round `c` (the smallest spread's direction).
static func _fit_normal(p: PackedVector3Array, pts: PackedInt32Array, c: Vector3) -> Vector3:
	var xx := 0.0; var xy := 0.0; var xz := 0.0; var yy := 0.0; var yz := 0.0; var zz := 0.0
	for q in pts:
		var r := p[q] - c
		xx += r.x * r.x; xy += r.x * r.y; xz += r.x * r.z
		yy += r.y * r.y; yz += r.y * r.z; zz += r.z * r.z
	var dx := yy * zz - yz * yz
	var dy := xx * zz - xz * xz
	var dz := xx * yy - xy * xy
	var n := Vector3.UP
	if dx >= dy and dx >= dz:
		n = Vector3(dx, xz * yz - xy * zz, xy * yz - xz * yy)
	elif dy >= dz:
		n = Vector3(xz * yz - xy * zz, dy, xy * xz - yz * xx)
	else:
		n = Vector3(xy * yz - xz * yy, xy * xz - yz * xx, dz)
	return n.normalized() if n.length() > 1e-12 else Vector3.UP
