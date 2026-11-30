extends RefCounted
## Bend along a guide: a modifier (Morpheas's recipes - Recipes.run_steps). The asset's parts laid along a
## guide curve: each point's place along `axis` (the asset's length, from its one end to the other) becomes
## the same fraction of the way along the guide, its offset across the axis turned with the guide's
## direction there and scaled by the taper. A straight guide along the axis, end to end, changes nothing.
## No guide of that name: bent round an arc of `bend` degrees instead, its far end up (0: just the taper).
## The parts keep everything else (materials, colours, custom data); their normals are turned with them.

const PARAMS := {
	"guide": ["spine"],
	"axis": ["z", ["x", "y", "z"]],
	"taper": [1.0, 0.0, 3.0],
	"bend": [0.0, -270.0, 270.0],
	"amount": [1.0, 0.0, 1.0],
}


static func modify(parts: Array, _seed: int, params: Dictionary, guides: Dictionary) -> Array:
	var ax := {"x": 0, "y": 1, "z": 2}.get(str(params["axis"]), 2) as int
	var along := Vector3.ZERO
	along[ax] = 1.0
	# The asset's extent along the axis (every part, where it sits).
	var lo := INF
	var hi := -INF
	for p in parts:
		var x := _xf(p)
		for v: Vector3 in p["arrays"][Mesh.ARRAY_VERTEX]:
			var w := x * v
			lo = minf(lo, w[ax])
			hi = maxf(hi, w[ax])
	if hi - lo < 1e-5:
		return parts
	var L := hi - lo
	var g: Dictionary = guides.get(str(params["guide"]), {})
	var taper := float(params["taper"])
	var bend := deg_to_rad(float(params["bend"]))
	var amount := float(params["amount"])
	if g.is_empty() and absf(bend) < 1e-4 and absf(taper - 1.0) < 1e-4:
		return parts
	# The arc (no guide): its far end turning towards `toward` - up for a length along x or z, +z along y.
	var toward := Vector3.UP if ax != 1 else Vector3.BACK
	var turn := along.cross(toward).normalized()   # (the axis it turns about)
	for p in parts:
		var x := _xf(p)
		var inv := x.affine_inverse()
		var a: Array = p["arrays"]
		var vs: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		var ns: Variant = a[Mesh.ARRAY_NORMAL]
		var nn: PackedVector3Array = (ns as PackedVector3Array).duplicate() if ns is PackedVector3Array and (ns as PackedVector3Array).size() == vs.size() else PackedVector3Array()
		for i in vs.size():
			var w := x * vs[i]
			var t := (w[ax] - lo) / L
			var off := w
			off[ax] = 0.0
			var at: Vector3
			var dir: Vector3
			if not g.is_empty():
				var pt: Array = MorpheasGuides.at(g, t)
				at = pt[0]
				dir = pt[1]
			elif absf(bend) > 1e-4:
				var r := L / bend
				var th := bend * t
				at = along * (lo + r * sin(th)) + toward * (r * (1.0 - cos(th)))
				dir = (along * cos(th) + toward * sin(th)).normalized()
			else:
				at = along * w[ax]
				dir = along
			var q := Quaternion(along, dir) if along.dot(dir) > -0.9999 else Quaternion(turn, PI)
			var moved := at + q * (off * lerpf(1.0, taper, t))
			vs[i] = inv * w.lerp(moved, amount)
			if not nn.is_empty():
				var wn := (x.basis * nn[i]).normalized()
				nn[i] = (inv.basis * wn.lerp(q * wn, amount)).normalized()
		a[Mesh.ARRAY_VERTEX] = vs
		if not nn.is_empty():
			a[Mesh.ARRAY_NORMAL] = nn
		a[Mesh.ARRAY_TANGENT] = null   # (made again from the normals when drawn)
	return parts


static func _xf(p: Dictionary) -> Transform3D:
	var x: Transform3D = p["xform"] if p.get("xform") is Transform3D else Transform3D.IDENTITY
	var s := float(p.get("scale", 1.0))
	return x.scaled_local(Vector3.ONE * s) if s != 1.0 else x
