extends SkeletonModifier3D
## The walker's pose as it's drawn (the last of its skeleton's modifiers - after the arms layer, the equipment, the climb's
## IK - "FPCopy", made when missing by FPGun): each bone's global pose kept in meta "poses" (an Array of Transform3D, by
## bone index) for the arms seen through your eyes (fp_arms.gd) to take up. Loaded by path (live code).


func _process_modification_with_delta(_delta: float) -> void:
	_keep()


func _process_modification() -> void:
	_keep()


func _keep() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var n := sk.get_bone_count()
	var a: Array = get_meta("poses", [])
	if a.size() != n:
		a.resize(n)
	for i in n:
		a[i] = sk.get_bone_global_pose(i)
	set_meta("poses", a)
