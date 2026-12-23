extends TestCase
## The ECurve mesher in C++ (native/src/mesher.cpp) makes the scripts' meshes to the last bit: straight, curved and smooth
## cages at every level, n-gons, mirrored and placed ones, bones, paint and glass - and whole looks of the game.

const NATIVE := preload("res://scripts/core/native.gd")
const M := preload("res://scripts/world/ecurve/ec_mesher.gd")
const CAGES := preload("res://tests/test_ec_mesher.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")

var _us := [0, 0]
var _n := 0
var _tris := 0


func _same(o: Dictionary, opts: Dictionary, label: String) -> void:
	var got: Array = []
	for q in 2:
		var op := opts.duplicate()
		if q == 1:
			op["plain"] = true
		var t0 := Time.get_ticks_usec()
		var r: Dictionary = M.mesh_object(o, op)
		_us[q] += Time.get_ticks_usec() - t0
		check((r["stats"] as Dictionary).has("parts") == (q == 1), "%s: %s" % [label, ["native", "the scripts'"][q]])
		(r["stats"] as Dictionary).erase("us")
		(r["stats"] as Dictionary).erase("parts")
		got.append(r)
	_n += 1
	_tris += int(got[1]["stats"]["tris"])
	if var_to_bytes(got[0]) == var_to_bytes(got[1]):
		return
	var bad: Array = []
	for k in got[1]:
		if var_to_bytes(got[0][k]) != var_to_bytes(got[1][k]):
			bad.append(k)
	for s in mini((got[0]["surfaces"] as Array).size(), (got[1]["surfaces"] as Array).size()):
		for i in Mesh.ARRAY_MAX:
			if var_to_bytes(got[0]["surfaces"][s]["arrays"][i]) != var_to_bytes(got[1]["surfaces"][s]["arrays"][i]):
				bad.append("surface %d array %d" % [s, i])
	check(false, "%s: the same mesh (not: %s)" % [label, bad])


func test_cages_the_same() -> void:
	if not NATIVE.up():
		check(not OS.has_feature("linux"), "the library loads")
		return
	var turned := Transform3D(Basis.from_euler(Vector3(0.4, 1.1, -0.3)).scaled(Vector3(1.3, 0.7, 2.1)), Vector3(12.5, -3.25, 88.1))
	for level in 5:
		for smooth in [false, true]:
			for kind in 5:
				var o: Dictionary = [CAGES.box(Vector3(2, 3, 1.3), level, kind == 1), CAGES.box(Vector3(2, 3, 1.3), level, true), CAGES.cylinder(1.3, 2.2, level),
					CAGES.ball(level, smooth), CAGES.box(Vector3(1, 1, 4), level, false)][kind]
				o["smooth"] = smooth
				var label := "cage %d, level %d%s" % [kind, level, ", smooth" if smooth else ""]
				_same(o, {}, label)
				_same(o, {"xf": turned, "lods": false}, label + ", placed")
				_same(o, {"xf": Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3(4, 0, 0)), "split_material": false}, label + ", mirrored")
				# Painted, of two materials (one glass), its corners marked, an edge smooth, its own uvs, a bone.
				var c := o.duplicate(true)
				var nf := (c["f"] as PackedInt32Array).size() / 4
				var fa := PackedColorArray()
				var fuv := PackedFloat32Array()
				var fm := PackedInt32Array()
				for f in nf:
					fa.append(Color(f * 0.13, 0.4, 1.0 - f * 0.1, 0.5))
					fm.append(f % 3)
					for q in 8:
						fuv.append(sin(f * 8.0 + q) * 3.0)
				c["fa"] = fa
				c["fuv"] = fuv
				c["fm"] = fm
				c["mats"] = PackedStringArray(["test.a", "glass.canopy"])   # (the third slot: none)
				c["pf"] = PackedByteArray([1, 0, 0, 1, 0, 1, 0, 0])
				c["bone"] = "hand.R"
				_same(c, {"bones": PackedStringArray(["hips", "hand.R"])}, label + ", painted")
				# A side of six corners (an n-gon beside quads).
				var g := o.duplicate(true)
				var fc: PackedInt32Array = g["f"]
				var last := fc.slice(fc.size() - 4)
				g["f"] = fc.slice(0, fc.size() - 4)
				g["fm"] = PackedInt32Array(fm.slice(0, nf - 1))
				g["mats"] = PackedStringArray(["test.a", "test.b", "glass.canopy"])
				g["ng"] = last
				g["ngc"] = PackedInt32Array([4])
				g["ngm"] = PackedInt32Array([1])
				_same(g, {}, label + ", an n-gon")
	print("cages: %d, %d triangles, native %.0f ms, scripts %.0f ms" % [_n, _tris, _us[0] / 1000.0, _us[1] / 1000.0])


func test_looks_the_same() -> void:
	if not NATIVE.up():
		return
	var models: Array = []
	var pl = load("res://scripts/world/looks/pirate_camp_look.gd")
	for kind in pl.KINDS.slice(0, 5) if pl.KINDS is Array else pl.KINDS.keys().slice(0, 5):
		models.append(pl.build(7, {"kind": kind, "variant": 1, "r": pl._r_of(kind)})["model"])
	for f in ["triceratops_look", "weapon_look", "deposits_look"]:
		var got: Variant = load("res://scripts/world/looks/%s.gd" % f).build(3, {})
		if got is Dictionary and got.get("model") is Dictionary:
			models.append(got["model"])
	var seen := {}
	for m: Dictionary in models:
		var q := 0
		for l: Dictionary in ECM.flatten(m):
			for o: Dictionary in l["objects"]:
				q += 1
				if q % 5 == 0 or bool(o.get("smooth", false)) and q % 2 == 0:
					seen["smooth" if o.get("smooth", false) else "plain"] = true
					_same(o, M.object_opts(o), "%s / %s" % [m.get("name", ""), o.get("name", "")])
	check(_n > 200, "plenty compared (%d, %s)" % [_n, seen.keys()])
	print("looks: %d, %d triangles, native %.0f ms, scripts %.0f ms" % [_n, _tris, _us[0] / 1000.0, _us[1] / 1000.0])
