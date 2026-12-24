extends TestCase
## Morpheas's cage work in C++ (native/src/cage.cpp) gives what the scripts give, to the last bit: a mesh's cage made
## economical (morpheas_exact.gd) - turned bodies, tubes, balls, open skins, painted and creased ones, real looks.

const NATIVE := preload("res://scripts/core/native.gd")
const MX := preload("res://scripts/editor/morpheas/morpheas_exact.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")

var _us := [0, 0]


## A skin of `n` round x `m` along, its radius by `r_of`.call(along 0..1), closed round itself (or a sheet).
func _skin(n: int, m: int, r_of: Callable, sheet := false) -> Array:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for j in m + 1:
		for i in n + 1:
			var a := TAU * (i % n) / n if not sheet else 0.0
			var r: float = r_of.call(float(j) / m)
			v.append(Vector3(cos(a) * r, j * 4.0 / m, sin(a) * r) if not sheet else Vector3(i * 3.0 / n, r + sin(i * 0.4) * 0.3, j * 4.0 / m))
	for j in m:
		for i in n:
			var q := j * (n + 1) + i
			ix.append_array([q, q + 1, q + n + 2, q, q + n + 2, q + n + 1])
	var nrm := PackedVector3Array()   # (smooth all over: no creases of its own; the seam's twins alike)
	nrm.resize(v.size())
	for t in range(0, ix.size(), 3):
		var c := (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]])
		for q in 3:
			var at := ix[t + q]
			nrm[at] += c
			if not sheet and at % (n + 1) in [0, n]:
				nrm[at + (n if at % (n + 1) == 0 else -n)] += c
	for i in nrm.size():
		nrm[i] = nrm[i].normalized()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_INDEX] = ix
	return a


func _same(o: Dictionary, label: String) -> int:
	var got := []
	for q in 2:
		var c := o.duplicate(true)
		var t := Time.get_ticks_usec()
		var st: Dictionary = MX.economise(c, {"plain": q == 1})
		_us[q] += Time.get_ticks_usec() - t
		got.append([c, st])
	check(var_to_bytes(got[0]) == var_to_bytes(got[1]), "%s: the same cage (%s / %s)" % [label, got[0][1], got[1][1]])
	return int(got[1][1]["loops"])


func test_economise_the_same() -> void:
	if not NATIVE.up() or not ClassDB.class_exists(&"AtrCage"):
		check(not OS.has_feature("linux"), "the library loads")
		return
	var arrs := {
		"a drum": _skin(24, 12, func(_t): return 1.0), "a vase": _skin(32, 40, func(t): return 1.0 + 0.4 * sin(t * 5.0)),
		"a spindle": _skin(18, 30, func(t): return 0.05 + sin(t * PI)), "steps": _skin(20, 21, func(t): return 1.0 + 0.3 * floorf(t * 5.0)),
		"a sheet": _skin(28, 22, func(t): return sin(t * 6.0) * 0.4, true), "a fine tube": _skin(48, 90, func(t): return 1.0 + t * t)}
	var loops := 0
	for k in arrs:
		for o: Dictionary in ECM.objects(MX.model_of({"surfaces": [{"arrays": arrs[k], "name": k}]}, k)):
			loops += _same(o, k)
			var c := o.duplicate(true)   # (painted, its own uvs, two materials, corners marked, an edge creased)
			var nf := ECO.face_count(c)
			var fa := PackedColorArray()
			var fuv := PackedFloat32Array()
			var fm := PackedInt32Array()
			for f in nf:
				fa.append(Color(f * 0.01, 0.4, 0.2))
				fm.append(int(f > nf / 2))
				for q in 8:
					fuv.append(sin(f * 8.0 + q))
			c["fa"] = fa
			c["fuv"] = fuv
			c["fm"] = fm
			c["mats"] = PackedStringArray(["default", "test.b"])
			var pf: PackedByteArray = c["pf"]
			pf[pf.size() / 3] = 1
			c["pf"] = pf
			var es := ECO.edges(c)
			for i in range(0, es.size(), 37):
				ECO.set_edge(c, es[i].x, es[i].y, ECO.LINE, PackedVector3Array(), ECO.SHARP)
			loops += _same(c, k + ", painted")
	check(loops > 50, "loops merged (%d)" % loops)
	print("    economise: native %.1f ms, the scripts %.1f ms" % [_us[0] / 1000.0, _us[1] / 1000.0])
