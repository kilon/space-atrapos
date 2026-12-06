extends RefCounted
## The Labyrinth grown again in a world that's running (live code): a world whose Labyrinth was made by an older
## PlanetShape.LAB_GEN - its cliff, its great cavern, its maze - has it made again the new way on a worker, then put in
## in one go: the mountain's ground built again, the caves' cells and props made again, the maze's dungeon and
## doorway again, the Minotaur and all. CosmosPlanet calls `poll` with its caves (its meta "lab_gen": the making it
## has, "lab_regrow": the work under way). A script of its own, no class name: loaded by path.


## Each look at the world's caves: started if its Labyrinth's out of date, put in when it's made.
static func poll(pl: Node) -> void:
	var sh: PlanetShape = pl.shape
	if not pl.caves_ready or not sh.labyrinth_here or sh.lab_cave.is_empty():
		return
	_cut_in_step(pl)
	if not pl.has_meta("lab_gen"):
		pl.set_meta("lab_gen", PlanetShape.LAB_GEN if not _stale(sh) else 0)
	if int(pl.get_meta("lab_gen")) == PlanetShape.LAB_GEN:
		return
	var job: Variant = pl.get_meta("lab_regrow") if pl.has_meta("lab_regrow") else null
	if job == null:
		var out := []
		var task := WorkerThreadPool.add_task(func(): out.append(_grow(sh)), false, "the Labyrinth again")
		pl.set_meta("lab_regrow", [task, out])
		return
	if not WorkerThreadPool.is_task_completed(job[0]):
		return
	WorkerThreadPool.wait_for_task_completion(job[0])
	pl.remove_meta("lab_regrow")
	pl.set_meta("lab_gen", PlanetShape.LAB_GEN)
	var got: Dictionary = (job[1] as Array)[0] if not (job[1] as Array).is_empty() else {}
	if got.is_empty():
		return
	_put_in(pl, got)


## The terrain shader's cut of its mouth as the voxels draw it (VoxelsLook.lab_cut: its clip's plane, LAB_IN) - kept in
## step here: CosmosPlanet._portal sets it as you come near, and a running world's may be an older one's.
static func _cut_in_step(pl: Node) -> void:
	var mat: ShaderMaterial = pl.material
	var pc: Variant = mat.get_shader_parameter("portal_c") if mat != null else null   # (null: never set - its mouth not cut yet)
	if not (pc is Vector4) or (pc as Vector4).w <= 0.0:
		return
	var lc: Dictionary = pl.shape.lab_cave
	var want: Vector4 = lc.get("cut", Vector4.ZERO)
	if mat.get_shader_parameter("portal_w") != want:
		mat.set_shader_parameter("portal_w", want)
		mat.set_shader_parameter("portal_r", Vector2(float(lc["rh"]) - VoxelsLook.LAB_IN, float(lc["rv"]) - VoxelsLook.LAB_IN))


## Whether `sh`'s Labyrinth was made the old way (its cavern's height not what LAB_LOW makes it now, no great stalactites).
static func _stale(sh: PlanetShape) -> bool:
	for c: Dictionary in sh.caves:
		if c.get("labyrinth", false):
			var H: Dictionary = c["hall"]
			var full := float(H["top"]) - float(H["hf"]) - PlanetShape.LAB_COVER - PlanetShape.LAB_MID - 4.0
			return absf(float(H["rv"]) - full * PlanetShape.LAB_LOW) > 0.5 or (c.get("giants", []) as Array).size() < 3   # (or no great stalactites yet)
	return false


## (Worker) The Labyrinth made again: {lab (its cavern's site), dg (the maze's), bluff, lab_cave, cav (the caves grown
## again, its cavern the new one)} - or {} (nowhere for it now).
static func _grow(sh: PlanetShape) -> Dictionary:
	var keep_dg: Array = sh._dg_new
	sh._dg_new = []
	var lab := sh._make_labyrinth()
	var dg: Dictionary = sh._dg_new[0] if not sh._dg_new.is_empty() else {}
	sh._dg_new = keep_dg
	var bl := sh._bluff_new
	var lc := sh._lab_cave_new
	sh._bluff_new = PackedFloat64Array()
	if lab.is_empty() or dg.is_empty():
		return {}
	var sites: Array = []
	for c: Dictionary in sh.caves:
		sites.append(lab if c.get("labyrinth", false) else c.duplicate(true))   # (copies: the old ones read meanwhile)
	var me: Variant = sh
	var cav := PlanetCaves.grow(me, sites, sh.cave_seed, sh.world_type)
	return {"lab": lab, "dg": dg, "bluff": bl, "lab_cave": lc, "cav": cav, "sites": sites}


## (Main thread) Put in: the shape's, the voxels', the ground's, the Cosmos's.
static func _put_in(pl: Node, got: Dictionary) -> void:
	var sh: PlanetShape = pl.shape
	var vx = pl.voxels
	if vx != null:   # (the caves' cells: their work waited for, all let go - made again from the new caves)
		for k in vx.cells.keys():
			var c: Dictionary = vx.cells[k]
			if int(c["task"]) != -1:
				WorkerThreadPool.wait_for_task_completion(c["task"])
			for n in c["nodes"]:
				if is_instance_valid(n):
					(n as Node).queue_free()
		vx.cells.clear()
		vx._cq.clear()
		vx._cbusy = 0
		vx._how.clear()
		for si in vx._props.keys():
			if (vx._props[si] as Node).has_meta("worms"):
				Jobs.adopt(int((vx._props[si] as Node).get_meta("worms")[0]))
			(vx._props[si] as Node).queue_free()
		vx._props.clear()
	sh.caves = got["sites"]
	sh.cav = got["cav"]
	sh.bluff = got["bluff"]
	sh.lab_cave = got["lab_cave"]
	var dg: Dictionary = got["dg"]
	for i in sh.dungeons.size():   # (the maze's dungeon: its place and boxes - new lists, whole: the workers read the old)
		if not (sh.dungeons[i] as Dictionary).get("maze", false):
			continue
		var ds := sh.dungeons.duplicate()
		ds[i] = dg
		var inv := sh._dg_inv.duplicate()
		inv[i] = (dg["frame"] as Transform3D).affine_inverse()
		var cs := sh._dg_c.duplicate()
		cs[i] = dg["centre"]
		var rs := sh._dg_reach.duplicate()
		rs[i] = dg["reach"]
		var bx := sh._dg_box.duplicate()
		bx[i] = dg["boxes"]
		sh._dg_box = bx
		sh._dg_inv = inv
		sh._dg_reach = rs
		sh._dg_c = cs
		sh.dungeons = ds
	pl._reshape_near((got["lab_cave"] as Dictionary)["c"], PlanetShape.BLUFF_BACK + 200.0)
	pl.set_meta("portal_mode", -1)
	_cut_in_step(pl)   # (the cut only past its dome's clip - set here too: a world made before CosmosPlanet._portal knew it)
	pl._cuts_at = Vector3(INF, INF, INF)
	if vx != null:
		vx._at = Vector3(INF, INF, INF)
	var cz: Node = pl.get_tree().current_scene if pl.is_inside_tree() else null
	if cz != null and "_dungeons" in cz:   # (the Cosmos: this world's dungeons and caves looked up again, their doorways and the maze built again)
		if cz._dungeons.has(pl):
			for e: Array in cz._dungeons[pl]:
				if e[1] != null and is_instance_valid(e[1]):
					(e[1] as Node).queue_free()
			cz._dungeons.erase(pl)
		for key in cz._dungeon_live.keys():
			if cz._dungeon_live[key]["pl"] == pl:
				cz._dungeon_sleep(key)
