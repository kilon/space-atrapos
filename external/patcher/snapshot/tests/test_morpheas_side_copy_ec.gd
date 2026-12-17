extends TestCase
## Morpheas's real build route (MorpheasBuild.work: the look's script compiled on the side) opens every entry whose
## family records cages as its ECurve model - plants and armour too, whose recorders are the game script's own.



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func test_side_copy_builds_open_as_models() -> void:
	var want := ["flora", "armour_bronze_helmet", "armour_aegis_field", "farmland", "ship", "fauna", "char_player"]
	for a in MorpheasAdapters.all():
		if not str(a["id"]) in want:
			continue
		var c := {"seed": 7, "emp": str((a["empires"] as Array)[0]) if not (a["empires"] as Array).is_empty() else "", "params": MorpheasAdapters.defaults(a)}
		var out := {}
		var path := str(a["source"])
		var src := FileAccess.get_file_as_string(path)
		var build: Callable = a["build"]
		var t := WorkerThreadPool.add_task(func(): MorpheasBuild.work(out, path, src, false, build, c), false, "side copy")
		for i in 3000:
			if WorkerThreadPool.is_task_completed(t):
				break
			await tree.process_frame
		WorkerThreadPool.wait_for_task_completion(t)
		var r: Dictionary = out.get("result", {})
		check(r.get("model") is Dictionary, "%s opens as its ECurve model through Morpheas's build (%s)" % [a["id"], str(r.keys())])
		want.erase(str(a["id"]))
	check(want.is_empty(), "every entry checked (%s left)" % str(want))
