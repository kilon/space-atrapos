extends TestCase
## The background work's scheduling (2026-11-30): the world's long jobs (terrain
## patches, plants, water, caves, veins...) go to the worker pool as LOW priority, so
## they never hold every thread - Godot compiles shaders and pipelines on the same
## pool, high priority, and the main thread waits for those when a material is first
## drawn: behind two dozen long terrain jobs that was a 60-140 ms frame. And the HUD's
## markers look for hills between you and them a time budget a frame (CosmosHud.
## _behind_ground), not all at once.

## The jobs allowed at high priority: short, and wanted at once where you are.
const HIGH_OK := ["voxel chunk", "carved rock", "planet plants near", "cosmos noise"]


func test_world_jobs_are_low_priority() -> void:
	var bad: Array = []
	for f in _scripts("res://scripts/world"):
		var src := FileAccess.get_file_as_string(f)
		# (each add_task's priority and name: the first `, <priority>, "<name>")` after it)
		var rx := RegEx.create_from_string(",\\s*([\\w.]+)\\s*,\\s*\"([^\"]+)\"\\s*\\)")
		var at := src.find("add_task(")
		while at >= 0:
			var m := rx.search(src, at)
			if m and m.get_string(1) == "true" and not m.get_string(2) in HIGH_OK:
				bad.append("%s: %s" % [f.get_file(), m.get_string(2)])
			at = src.find("add_task(", at + 9)
	check(bad.is_empty(), "the world's long jobs low priority (high: %s)" % [bad])


func test_low_priority_jobs_leave_threads_for_urgent_ones() -> void:
	# (as the engine's shader compiles: high priority, started at once though the pool's busy)
	var ids: Array = []
	for i in OS.get_processor_count() * 2:
		ids.append(WorkerThreadPool.add_task(func(): OS.delay_msec(150), false, "test long job"))
	var t0 := Time.get_ticks_usec()
	var hp := WorkerThreadPool.add_task(func(): pass, true, "test urgent")
	WorkerThreadPool.wait_for_task_completion(hp)
	var waited := (Time.get_ticks_usec() - t0) / 1000.0
	for id in ids:
		WorkerThreadPool.wait_for_task_completion(id)
	check_lt(waited, patience(60), "an urgent task not queued behind the long jobs (ms)")


func test_hud_marker_looks_are_budgeted() -> void:
	var hud := CosmosHud.new()   # (no world: a look past the budget must not be made)
	hud._occ[7] = [Time.get_ticks_msec() - 10000, false]   # (stale: due again)
	hud._occ_frame = Engine.get_process_frames()
	hud._occ_spent = CosmosHud.OCC_BUDGET_US
	check_eq(hud._behind_ground(Vector3.ZERO, 7), false, "over the budget: the last answer kept")
	check_eq(hud._behind_ground(Vector3.ZERO, 8), true, "over the budget, never looked at: hidden for now")
	hud.free()


func _scripts(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


## Parts done side by side from inside background jobs, more of them at once than there are threads - each in turn with parts
## of its own: all come back (waited for as pool groups they locked the pool up for good - characters, ECurve meshes).
func test_side_by_side_inside_jobs_never_locks_up() -> void:
	var sums := []
	sums.resize(40)
	var ids := []
	for k in 40:
		ids.append(WorkerThreadPool.add_task(func():
			var got := []
			got.resize(8)
			Jobs.side_by_side(8, func(i: int) -> void:
				var inner := []
				inner.resize(5)
				Jobs.side_by_side(5, func(j: int) -> void:
					OS.delay_usec(200)
					inner[j] = i * j)
				got[i] = inner.reduce(func(a, b): return a + b, 0))
			sums[k] = got.reduce(func(a, b): return a + b, 0), false, "nested"))
	var t0 := Time.get_ticks_msec()
	while not ids.all(func(t): return WorkerThreadPool.is_task_completed(t)) and Time.get_ticks_msec() - t0 < 20000:
		await tree.process_frame
	var all_in: bool = ids.all(func(t): return WorkerThreadPool.is_task_completed(t))
	check(all_in, "every job came back")
	if all_in:
		for t in ids:
			WorkerThreadPool.wait_for_task_completion(t)
		check(sums.all(func(s): return s == 280), "every part done once")
	Jobs.side_by_side(0, func(_i): check(false, "nothing to do"))
