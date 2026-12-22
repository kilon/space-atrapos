extends SceneTree
## The tyrannosaur's mesh saved for the game: tools/make_trex.py's numbers (~/.cache/space-atrapos/trex.bin) as one skinned
## surface with its levels of detail (Godot's own - ImporterMesh), its rest place and normal kept for creature_skin.gdshader.
##   godot --headless --path . -s tools/bake_trex.gd
const OUT := "res://assets/creatures/trex/trex.res"
const TRIS := 60000   # (the nearest level: the maker's fine surface thinned to about this)


func _init() -> void:
	var f := FileAccess.open(OS.get_environment("HOME") + "/.cache/space-atrapos/trex.bin", FileAccess.READ)
	var head := f.get_buffer(8).to_int32_array()
	var n := head[0]
	var m := head[1]
	var fl := func(k: int) -> PackedFloat32Array: return f.get_buffer(k * 4).to_float32_array()
	var p: PackedFloat32Array = fl.call(n * 3)
	var nr: PackedFloat32Array = fl.call(n * 3)
	var at: PackedFloat32Array = fl.call(n * 3)
	var bones := f.get_buffer(n * 16).to_int32_array()
	var w: PackedFloat32Array = fl.call(n * 4)
	var idx := f.get_buffer(m * 12).to_int32_array()
	var v := PackedVector3Array()
	var ns := PackedVector3Array()
	var tg := PackedFloat32Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var col := PackedColorArray()
	for i in n:
		var a := Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
		var b := Vector3(nr[i * 3], nr[i * 3 + 1], nr[i * 3 + 2]).normalized()
		v.append(a)
		ns.append(b)
		var t := (Vector3.BACK - b * b.z + Vector3(0, 1e-4, 0)).normalized()
		tg.append_array([t.x, t.y, t.z, 1.0])
		c0.append_array([a.x, a.y, a.z, at[i * 3]])
		var part := int(at[i * 3])
		col.append(Color(float(part == 1), float(part == 2), float(part == 3)))
		c1.append_array([b.x, b.y, b.z, maxf(at[i * 3 + 1], at[i * 3 + 2])])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TANGENT] = tg
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_CUSTOM1] = c1
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = w
	arr[Mesh.ARRAY_INDEX] = idx
	var fmt := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "skin", fmt)
	im.generate_lods(60.0, -1.0, [])
	var lods := {}
	var base := idx
	for k in im.get_surface_lod_count(0):
		var li := im.get_surface_lod_indices(0, k)
		print("  level %d: %d triangles, %.4f m" % [k, li.size() / 3, im.get_surface_lod_size(0, k)])
		if li.size() / 3 > TRIS:
			base = li
		elif base == idx or lods.is_empty() and base.size() / 3 > TRIS * 1.4:
			base = li
		else:
			lods[im.get_surface_lod_size(0, k)] = li
	# (only the points its nearest level uses)
	var re := PackedInt32Array()
	re.resize(n)
	re.fill(-1)
	var keep := PackedInt32Array()
	for i in base:
		if re[i] < 0:
			re[i] = keep.size()
			keep.append(i)
	for k in lods:
		for i: int in lods[k]:
			if re[i] < 0:
				re[i] = keep.size()
				keep.append(i)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for e: Array in [[Mesh.ARRAY_VERTEX, 1], [Mesh.ARRAY_NORMAL, 1], [Mesh.ARRAY_TANGENT, 4], [Mesh.ARRAY_COLOR, 1], [Mesh.ARRAY_CUSTOM0, 4], [Mesh.ARRAY_CUSTOM1, 4], [Mesh.ARRAY_BONES, 4], [Mesh.ARRAY_WEIGHTS, 4]]:
		var src = arr[e[0]]
		var dst = src.duplicate()
		dst.resize(keep.size() * int(e[1]))
		for i in keep.size():
			for q in int(e[1]):
				dst[i * int(e[1]) + q] = src[keep[i] * int(e[1]) + q]
		out[e[0]] = dst
	var map := func(a: PackedInt32Array) -> PackedInt32Array:
		var o := PackedInt32Array()
		o.resize(a.size())
		for i in a.size():
			o[i] = re[a[i]]
		return o
	out[Mesh.ARRAY_INDEX] = map.call(base)
	for k in lods:
		lods[k] = map.call(lods[k])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], lods, fmt)
	mesh.surface_set_name(0, "skin")
	print("%d points, %d triangles, %d levels more -> %s: %s" % [keep.size(), base.size() / 3, lods.size(), OUT, error_string(ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS))])
	quit()
