extends SceneTree
## The bare masses of a look meshed, for tools/ref_marks.py (and ref_marks_trex): `godot --headless --path . -s tools/ref_surf_dump.gd
## -- <look.gd> <out surf.txt>` - the look built with {"bare": true}, each object meshed (object space = model space), as
## "O <id>", the vertices (float32 xyz, base64), the triangle indices (int32, base64). No class_name: loads by path.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var look: Script = load(args[0])
	var ECM := load("res://scripts/world/ecurve/ec_model.gd")
	var Mesher := load("res://scripts/world/ecurve/ec_mesher.gd")
	var out: Dictionary = look.build(1, {"bare": true})
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	for o: Dictionary in ECM.objects(out["model"]):
		var m: Dictionary = Mesher.mesh_object(o)
		for s: Dictionary in m["surfaces"]:
			var arr: Array = s["arrays"]
			f.store_line("O " + str(o["id"]))
			f.store_line(Marshalls.raw_to_base64((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array()))
			f.store_line(Marshalls.raw_to_base64((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array()))
	f.close()
	quit()
