extends "res://tests/test_case.gd"
## An animal whose model is still coming in never stops the frame for it (2026-12-23: a tyrannosaur's current() waited
## for its mesh's file - 2 to 3.6 s of a frozen game when the workers were busy).

const TREX := "res://scripts/world/life/cosmos_trex.gd"


func test_trex_never_waits_for_its_file() -> void:
	var T: GDScript = load(TREX)
	T.set("_mesh", null)
	T.set("_asked", false)
	var go := [false]
	var ids: Array = []
	for i in OS.get_processor_count() * 2:   # (every worker busy: the file can't come in)
		ids.append(WorkerThreadPool.add_task(func() -> void:
			var t := Time.get_ticks_msec()
			while not go[0] and Time.get_ticks_msec() - t < 1500:
				OS.delay_msec(5), true))
	T.start()
	var t0 := Time.get_ticks_msec()
	var m: ArrayMesh = T.current()
	var took := Time.get_ticks_msec() - t0
	go[0] = true
	for id in ids:
		WorkerThreadPool.wait_for_task_completion(id)
	check(took < 200, "asked for while it loads: answers at once (%d ms)" % took)
	check(m == null, "not in yet: null")
	check(T.mesh() != null, "then it's in")
	check(T.current() == T.mesh(), "and current")
