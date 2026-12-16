extends Node
## How long the game takes to load (tools/load_time.py): started by the user arg `--load-probe=<new|continue>[@now]`
## (Settings adds it), it notes when the title shows, when its warm-up is done, then presses New game / Continue (at
## once with "@now", else after the warm-up, as a player would) and times the game till it's playable - the Cosmos scene
## built (build_settled) and the loading screen gone - with the longest frames on the way. Prints one line
## "LOAD_PROBE {json}" and quits. Nothing of it runs without the argument. Loaded by path (live code).

var mode := "new"
var now := false
var marks := {}
var _t_click := -1
var _worst := 0.0
var _long := 0
var _frames := 0
var _stalls: Array = []   # (the longest frames while loading: [ms, at ms, what was on])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--load-probe="):
			var m := a.trim_prefix("--load-probe=")
			now = m.ends_with("@now")
			mode = m.trim_suffix("@now")
	marks["probe_ready"] = Time.get_ticks_msec()


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec()
	var tree := get_tree()
	var sc := tree.current_scene
	if t - int(get_meta("said", 0)) > 5000:
		set_meta("said", t)
		print("load_probe %d ms: %s, scene %s" % [t, str(marks.keys()), sc.name if sc else "-"])
	var us := Time.get_ticks_usec()
	var real := (us - int(get_meta("last_us", us))) / 1000.0   # (the wall clock's: the engine's delta is capped)
	set_meta("last_us", us)
	if _t_click >= 0:
		_frames += 1
		var ms := maxf(real, delta * 1000.0)
		if ms > 33.0:
			_long += 1
		_worst = maxf(_worst, ms)
		if ms > 50.0:
			_stalls.append([snappedf(ms, 0.1), t - _t_click, _what()])
	if not marks.has("title") and sc != null and sc.scene_file_path.ends_with("main_menu.tscn"):
		marks["title"] = t
		print("@@profile title")   # (tools/load_time.py --profile: the title's time, then the load's)
		if OS.has_environment("ATRAPOS_PROBE_SCRIPTS"):   # (which scripts were compiled before the title)
			var got: Array = []
			_cached("res://scripts", got)
			print("PROBE_SCRIPTS " + JSON.stringify(got))
	if marks.has("title") and not marks.has("boot_gone") and sc != null:   # (the start's loading screen over the title: lifted)
		var bv := sc.get_node_or_null("BootVeil")
		if bv == null:
			marks["boot_gone"] = t
		elif t - int(get_meta("boot_said", 0)) > 1000:
			set_meta("boot_said", t)
			var w = bv.get("work")
			var bj: Array = get_meta("boot_jobs", [])
			bj.append([t, (w.jobs() as Array).map(func(j): return "%s %s/%s" % [j[1], j[2], j[3]]) if w != null and is_instance_valid(w) else []])
			set_meta("boot_jobs", bj)
	if marks.has("title") and not marks.has("title_warm"):
		var warming := tree.root.get_children().any(func(n): return n.get_script() != null and str(n.get_script().resource_path).ends_with("cosmos_warm.gd"))
		if not warming and t - int(marks["title"]) > 200:
			marks["title_warm"] = t
	if _t_click < 0 and marks.has("title") and (now or (marks.has("title_warm") and marks.has("boot_gone"))) and t - int(marks["title"]) > 300:
		_t_click = t
		marks["click"] = t
		print("@@profile load")   # (tools/load_time.py --profile: the scripts' time from here)
		if mode == "continue":
			sc.call("_on_space3d", true)
		else:
			sc.call("_on_start")
		return
	if _t_click < 0:
		return
	if not marks.has("scene") and sc != null and sc.name == "Cosmos":
		marks["scene"] = t
	if marks.has("scene") and not marks.has("settled") and sc != null and sc.name == "Cosmos" and sc.has_method("build_settled") and sc.build_settled():
		marks["settled"] = t
	if marks.has("settled") and not marks.has("veil_gone") and tree.root.get_node_or_null("LoadVeil") == null:
		marks["veil_gone"] = t
	if _t_click >= 0 and not marks.has("veil_gone") and t - int(get_meta("jobs_said", 0)) > 1000:   # (what the jobs are, each second)
		set_meta("jobs_said", t)
		var names := {}
		for id in Jobs._jobs:
			var j: Dictionary = Jobs._jobs[id]
			if int(j["task"]) >= 0 and not WorkerThreadPool.is_task_completed(int(j["task"])):
				var nm := str(j.get("name", "?"))
				names[nm] = int(names.get(nm, 0)) + 1
		var js: Array = get_meta("jobs", [])
		js.append([t - _t_click, _what(), names])
		set_meta("jobs", js)
	if marks.has("veil_gone") or t - _t_click > 120000:
		var stay := float(OS.get_environment("ATRAPOS_PROBE_STAY")) * 1000.0 if OS.has_environment("ATRAPOS_PROBE_STAY") else 0.0
		if marks.has("veil_gone") and t - int(marks["veil_gone"]) < stay:   # (a while in the game first: what it does then)
			if t - int(get_meta("stay_said", 0)) > 5000:
				set_meta("stay_said", t)
				var vis: Array = []
				for n in tree.get_nodes_in_group("npc_ships"):
					vis.append(str(n.name))
				print("PROBE_STAY %d s: %s" % [(t - int(marks["veil_gone"])) / 1000, str(_ships())])
			return
		_done()


func _cached(d: String, out: Array) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd") and ResourceLoader.has_cached(d.path_join(f)):
			out.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_cached(d.path_join(s), out)


func _ships() -> Array:   # (pirate visits under way: PirateDirector's)
	var out: Array = []
	for n in get_tree().root.find_children("*", "", true, false):
		if n.name.begins_with("PirateVisit") or n.name.begins_with("Recruit") or n.has_meta("visit"):
			out.append(str(n.name))
	return out


func _what() -> String:
	var v := get_tree().root.get_node_or_null("LoadVeil")
	if v and v.get("_stage") is Label:
		return str((v.get("_stage") as Label).text)
	var sc := get_tree().current_scene
	return str(sc.name) if sc else ""


func _done() -> void:
	var out := {"mode": mode + ("@now" if now else ""), "frames": _frames, "worst_ms": snappedf(_worst, 0.1), "frames_over_33ms": _long}
	for k: String in marks:
		out[k + "_ms"] = marks[k]
	if marks.has("click"):
		for k in ["scene", "settled", "veil_gone"]:
			if marks.has(k):
				out["load_" + k + "_s"] = snappedf((int(marks[k]) - int(marks["click"])) / 1000.0, 0.01)
	_stalls.sort_custom(func(a, b): return a[0] > b[0])
	out["stalls"] = _stalls.slice(0, 15)
	out["jobs"] = get_meta("jobs", [])
	out["boot_jobs"] = get_meta("boot_jobs", [])
	print("@@profile -")
	if OS.has_environment("ATRAPOS_PROBE_SHOT"):   # (what it looked like once playable)
		get_viewport().get_texture().get_image().save_png(OS.get_environment("ATRAPOS_PROBE_SHOT"))
	print("LOAD_PROBE " + JSON.stringify(out))
	set_process(false)
	get_tree().quit()
