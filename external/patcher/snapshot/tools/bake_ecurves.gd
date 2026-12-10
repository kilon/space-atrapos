extends SceneTree
## Bakes the ECurve catalogue's meshes into the project (res://art/ecurves/<key>.res - git-ignored; ec_cache.gd reads
## them before the user cache), so the exported game and the tests read them instead of meshing them. Like
## bake_characters.gd: run before an export (in the export's worktree). Nothing to do for a mesh already there (the
## key is an md5 of the cage and the mesher's version: changed code or a changed look gives new keys); the files no
## entry made any more are removed.
## The catalogue: every look script (scripts/world/looks/*_look.gd, and the paths in CATALOGUE) declaring
##   const EC_BAKE := [[seed, {params}], ...]   (or plain seeds)
## its default seeds - built through ec_build exactly as the game builds them.
##   godot --headless --path . -s tools/bake_ecurves.gd [-- --test] [--out=DIR]
## --test: a test model (a box, a cylinder of arcs and a moving part) instead of the catalogue - proof the bake works.
## --out=DIR: write there instead of res://art/ecurves/ (nothing removed).

const LOOKS := "res://scripts/world/looks/"
## Looks elsewhere that bake (paths); the ports add theirs.
const CATALOGUE := []


func _initialize() -> void:
	var ECB = load("res://scripts/world/ecurve/ec_build.gd")
	var Cache = load("res://scripts/world/ecurve/ec_cache.gd")
	var args := OS.get_cmdline_user_args()
	var out_dir: String = Cache.BAKED
	var prune := true
	for a in args:
		if a.begins_with("--out="):
			out_dir = a.substr(6)
			prune = false
	if not out_dir.ends_with("/"):
		out_dir += "/"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var t0 := Time.get_ticks_msec()
	var entries := []   # [look (script or model), seed, params, label]
	if "--test" in args:
		entries.append([_test_model(), 0, {}, "test model"])
		prune = false
	else:
		for path in _looks():
			var s: Script = load(path)
			if s == null or not s.can_instantiate():
				printerr("bake_ecurves: %s doesn't load" % path)
				continue
			var list: Variant = s.get_script_constant_map().get("EC_BAKE")
			if not list is Array:
				continue
			for e in list:
				var seed: int = int(e[0]) if e is Array else int(e)
				var params: Dictionary = e[1] if e is Array and e.size() > 1 and e[1] is Dictionary else {}
				entries.append([s, seed, params, "%s seed %d" % [path.get_file(), seed]])
	var keep := {}
	var made := 0
	var failed := 0
	for e in entries:
		var t := Time.get_ticks_msec()
		var res: Dictionary = ECB.run(e[0], e[1], e[2])
		if res.has("error"):
			printerr("bake_ecurves: %s - %s" % [e[3], res["error"]])
			failed += 1
			continue
		var wrote := 0
		for k: String in res["meshes"]:
			keep[k + ".res"] = true
			var at: String = out_dir + k + ".res"
			if FileAccess.file_exists(at) or res["meshes"][k] == null:
				continue
			if ResourceSaver.save(res["meshes"][k], at, ResourceSaver.FLAG_COMPRESS) != OK:
				printerr("bake_ecurves: %s couldn't be written" % at)
				failed += 1
				continue
			wrote += 1
		made += wrote
		print("bake_ecurves: %s - %d mesh(es), %d new, %d ms" % [e[3], (res["meshes"] as Dictionary).size(), wrote, Time.get_ticks_msec() - t])
	var removed := 0
	if prune and failed == 0:
		var d := DirAccess.open(out_dir)
		if d != null:
			for f in d.get_files():
				if f.ends_with(".res") and not keep.has(f):
					d.remove(f)
					removed += 1
	print("bake_ecurves: %s - %d entries, %d written, %d removed, %d failed, %d ms" % [out_dir, entries.size(), made, removed,
		failed, Time.get_ticks_msec() - t0])
	quit(1 if failed > 0 else 0)


func _looks() -> Array:
	var out := []
	var d := DirAccess.open(LOOKS)
	if d != null:
		for f in d.get_files():
			if f.ends_with("_look.gd"):
				out.append(LOOKS + f)
	out.append_array(CATALOGUE)
	return out


## A small model: a body layer (a sharp box and a cylinder of arcs) and a moving part (a box on a pivot).
func _test_model() -> Dictionary:
	var T = load("res://tests/test_ec_mesher.gd")
	var body := [T.box(Vector3(2, 1, 3), 2), T.cylinder(0.5, 1.0, 3)]
	body[1]["id"] = "body/cyl"
	body[1]["xf"] = Transform3D(Basis(), Vector3(0, 1, 0))
	var arm: Dictionary = T.box(Vector3(0.3, 0.3, 2), 1)
	arm["id"] = "arm/beam"
	return {"model": {"format": "ecm", "v": 2, "name": "bake_test", "layers": [
		{"id": "body", "name": "Body", "visible": true, "xf": Transform3D(), "part": "", "pivot": {}, "objects": body},
		{"id": "part:arm", "name": "Arm", "visible": true, "xf": Transform3D(Basis(), Vector3(1, 0.5, 0)), "part": "arm",
			"pivot": {"axis": Vector3.UP}, "objects": [arm]}], "guides": [], "rig": {}}}
