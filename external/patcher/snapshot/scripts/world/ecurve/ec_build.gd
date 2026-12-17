extends RefCounted
## The game's entry for an ECurve asset (design §3.2): a look's model built, its recipe applied, meshed and cached on a
## worker, then its nodes made on the main thread a piece a frame.
##   var job := ECB.build(look, seed, params, recipe)        # starts it on a worker; a plain Dictionary
##   await ECB.wait(job, tree)                               # (or poll ECB.done(job))
##   var node: Node3D = await ECB.nodes(job, parent)          # a piece a frame (pass `opts.now` for all at once)
## `look`: a look script (or its path) with `static func build(seed, params) -> {"model": ECM, ...extras}`, an ECM itself,
## or a Callable(seed, params) -> the same. `recipe`: recipe format 2 (null: the one registered for the asset -
## Recipes.for_asset(opts.asset or the look's file name)).
## The result (job.result, or run()'s): {model (the ECM as built: recipe applied), extras (the look's other keys),
## body (ArrayMesh: the static layers merged - one opaque, one glass surface; null when none), parts: [{id, name, part,
## pivot, xf, mesh}] (the moving layers, each in its own space), meshes: {key: ArrayMesh}, stats}.
## Meshes come from ec_cache by key (memory, the bake, the user cache, else made here): a model met before costs a
## look build and the keys, no meshing.
## Nodes: `<name>` (Node3D; metas "ec_model", "ec_extras") > "Body" (MeshInstance3D) + a Node3D a part layer (meta
## "ec_layer" = its id, "pivot") > its MeshInstance3D. Surfaces get materials by family: opts.material
## (Callable(family, layer id) -> Material), else ec_materials.palette_mat(opts.palette, opts.kind / "glass").
## No class_name; jobs are Dictionaries and nodes carry metas (live reload).

const Mesher := preload("res://scripts/world/ecurve/ec_mesher.gd")
const Cache := preload("res://scripts/world/ecurve/ec_cache.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const _MATS := "res://scripts/world/ecurve/ec_materials.gd"


## Starts building on a worker; the job: {state ("running" / "done" / "failed"), error, result, task, us}.
static func build(look: Variant, seed := 0, params := {}, recipe: Variant = null, opts := {}) -> Dictionary:
	var job := {"state": "running", "error": "", "result": {}, "task": -1, "us": 0, "waited": false}
	var lk: Variant = _look_of(look)
	job["task"] = WorkerThreadPool.add_task(_work.bind(job, lk, seed, params, recipe, opts), false, "ECurve build")
	return job


## Whether the job has finished (done or failed); its worker task waited for once it has.
static func done(job: Dictionary) -> bool:
	if str(job["state"]) == "running":
		return false
	if not job["waited"] and int(job["task"]) >= 0:
		job["waited"] = true
		WorkerThreadPool.wait_for_task_completion(job["task"])
	return true


## Waits (a frame at a time) for the job.
static func wait(job: Dictionary, tree: SceneTree) -> void:
	while not done(job):
		await tree.process_frame


## The build done on this thread (tools, tests, the bake; a worker): the result, or {error}.
static func run(look: Variant, seed := 0, params := {}, recipe: Variant = null, opts := {}) -> Dictionary:
	var job := {"state": "running", "error": "", "result": {}, "task": -1, "us": 0, "waited": true}
	_work(job, _look_of(look), seed, params, recipe, opts)
	if str(job["state"]) == "failed":
		return {"error": job["error"]}
	return job["result"]


static func _look_of(look: Variant) -> Variant:
	if look is String:
		return load(look)
	return look


static func _work(job: Dictionary, look: Variant, seed: int, params: Dictionary, recipe: Variant, opts: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var got: Variant = null
	var asset := str(opts.get("asset", ""))
	if asset == "" and look is Script:
		asset = (look as Script).resource_path.get_file().get_basename()
	var vr: Dictionary = {}
	if recipe == null and asset != "" and not bool(opts.get("original", false)):   # (the kind's variants: which this copy is - Variants.pick)
		var kp: Variant = (look as Script).get_script_constant_map().get("KIND_PARAMS") if look is Script else null
		vr = load("res://scripts/world/assets/variants.gd").pick(asset, params, seed, kp)
		if int(vr.get("id", 0)) > 0:
			params = load("res://scripts/world/assets/variants.gd").params_with(params, vr, kp)
	if look is Script:
		got = (look as Script).call("build", seed, params)
	elif look is Callable:
		got = (look as Callable).call(seed, params)
	elif look is Dictionary:
		got = look
	var model: Dictionary = {}
	var extras := {}
	if got is Dictionary and (got as Dictionary).has("model"):
		model = got["model"]
		for k in got:
			if k != "model":
				extras[k] = got[k]
	elif got is Dictionary and (got as Dictionary).has("layers"):
		model = got
	if model.is_empty():
		job["error"] = "not an ECurve look (its build gives no \"model\")"
		job["state"] = "failed"
		return
	var r: Variant = recipe
	if r == null and int(vr.get("id", 0)) > 0:
		r = vr["recipe"]   # (a variant: its recipe on the code's model)
	elif r == null and asset != "":
		r = Recipes.for_asset(asset)   # (recipes registered in data/assets.json as layers of it)
	if r is Dictionary and not (r as Dictionary).is_empty():
		model = Recipes.apply_ecm(model, r)   # (normalized, then ec_model.apply_recipe)
	var flat: Array = ECM.flatten(model)
	var meshes := {}
	var stats := {"layers": flat.size(), "built": 0, "cached": 0}
	# the static layers, merged: one mesh under the key of all of them
	var stat := []
	var moving := []
	for L: Dictionary in flat:
		(moving if str(L["part"]) != "" else stat).append(L)
	var body: ArrayMesh = null
	if not stat.is_empty():
		var lkeys := []
		for L: Dictionary in stat:
			lkeys.append([Mesher.layer_key_of(L, opts), L["xf"]])
		var bkey := Mesher._md5(var_to_bytes(["body", lkeys]))
		var made := [false]
		body = Cache.get_or_build(bkey, func() -> Resource:
			made[0] = true
			var ls := []
			for L: Dictionary in stat:
				ls.append(Mesher.mesh_layer(L, opts))
			return Mesher.to_mesh(Mesher.merge(ls)["surfaces"]))
		stats["built" if made[0] else "cached"] += 1
		meshes[bkey] = body
	var parts := []
	for L: Dictionary in moving:
		var k := Mesher.layer_key_of(L, opts)
		var made := [false]
		var m: Resource = Cache.get_or_build(k, func() -> Resource:
			made[0] = true
			return Mesher.to_mesh(Mesher.mesh_layer(L, opts)["surfaces"]))
		stats["built" if made[0] else "cached"] += 1
		meshes[k] = m
		parts.append({"id": L["id"], "name": L["name"], "part": L["part"], "pivot": L["pivot"], "xf": L["xf"], "mesh": m})
	stats["us"] = Time.get_ticks_usec() - t0
	job["result"] = {"model": model, "extras": extras, "body": body, "parts": parts, "meshes": meshes, "stats": stats}
	job["us"] = stats["us"]
	job["state"] = "done"


## The job's (or a run() result's) nodes under `parent` (may be null): a piece a frame - awaits process frames between
## them when `parent` is in the tree and not opts.now. opts: name, material (Callable(family, layer id) -> Material),
## palette (default "minoa"), kind (default "hull"). Returns the root, or null when the build failed.
static func nodes(job_or_result: Dictionary, parent: Node = null, opts := {}) -> Node3D:
	var res: Dictionary = job_or_result.get("result", job_or_result) if job_or_result.has("state") else job_or_result
	if res.is_empty() or res.has("error"):
		return null
	var tree: SceneTree = parent.get_tree() if parent != null and parent.is_inside_tree() else null
	var slow := tree != null and not bool(opts.get("now", false))
	var root := Node3D.new()
	root.name = str(opts.get("name", (res["model"] as Dictionary).get("name", "ECurveModel"))).validate_node_name()
	if root.name == "":
		root.name = "ECurveModel"
	if bool(load("res://scripts/world/ecurve/ec_edited.gd").cages()):   # (the model kept only where ECurves are wanted - Morpheas; the game keeps meshes, the user 2026-12-17)
		root.set_meta("ec_model", res["model"])
	root.set_meta("ec_extras", res["extras"])
	if parent != null:
		parent.add_child(root)
	var body: ArrayMesh = res["body"]
	if body != null and body.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.name = "Body"
		mi.mesh = body
		_dress(mi, "body", opts)
		root.add_child(mi)
		if slow:
			await tree.process_frame
	for p: Dictionary in res["parts"]:
		if p["mesh"] == null or not is_instance_valid(root):
			continue
		var pv := Node3D.new()
		pv.name = str(p["part"] if str(p["part"]) != "" else p["id"]).validate_node_name()
		pv.transform = p["xf"]
		pv.set_meta("ec_layer", p["id"])
		pv.set_meta("pivot", p["pivot"])
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = p["mesh"]
		_dress(mi, str(p["id"]), opts)
		pv.add_child(mi)
		root.add_child(pv)
		if slow:
			await tree.process_frame
	return root


## Each surface its material by family (the surface's name).
static func _dress(mi: MeshInstance3D, layer_id: String, opts: Dictionary) -> void:
	var m: Mesh = mi.mesh
	var fn: Variant = opts.get("material")
	for s in m.get_surface_count():
		var fam: String = (m as ArrayMesh).surface_get_name(s) if m is ArrayMesh else Mesher.OPAQUE
		var mat: Material = null
		if fn is Callable:
			mat = (fn as Callable).call(fam, layer_id)
		elif ResourceLoader.exists(_MATS):
			var MS: Script = load(_MATS)
			if MS != null and MS.can_instantiate():
				mat = MS.palette_mat(str(opts.get("palette", "minoa")), "glass" if fam == Mesher.GLASS else str(opts.get("kind", "hull")))
		if mat != null:
			mi.set_surface_override_material(s, mat)
