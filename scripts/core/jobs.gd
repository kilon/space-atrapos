class_name Jobs
extends RefCounted
## Heavy background jobs (a town's buildings, a ship's design or hull or rooms, a
## station's bake, a dungeon, a monster, a trader's rooms): WorkerThreadPool tasks,
## asked for the same way (add / done / wait in place of add_task /
## is_task_completed / wait_for_task_completion).
##
## On the desktop they're the pool's own tasks. In a browser the low-priority ones
## run ONE AT A TIME, in the order asked: there several at once - each making
## hundreds of thousands of vertices - held the main thread back (the page's one
## memory allocator, its lock), the game at ~40 frames a second for ten seconds as
## it came in; one at a time it stays at 60. A job waited for (wait) starts at once.
##
## A job whose result isn't wanted any more (its owner leaving the tree) is let go with
## drop(), not waited for: a wait on one still queued blocks till the pool reaches it
## (a town's build: a gate jump's 360 ms frame) - it's collected once it's done. Its
## function then writes only into what it captured (a holder Dictionary), never into
## its owner, which may be gone.

static var _n := 0
static var _jobs := {}         # id -> {task: pool task (-1: not started), f, name}
static var _queue: Array = []  # (a browser) ids not started yet, in order
static var _running := -1      # (a browser) the one started from the queue
static var _hooked := false
static var _dropped: Array = []   # ids let go (drop): collected once done


## A job (as WorkerThreadPool.add_task): its id.
static func add(f: Callable, high_priority := false, description := "") -> int:
	_n += 1
	if high_priority or not OS.has_feature("web"):
		_jobs[_n] = {"task": WorkerThreadPool.add_task(f, high_priority, description), "name": description}
		return _n
	_jobs[_n] = {"task": -1, "f": f, "name": description}
	_queue.append(_n)
	_hook()
	_pump()
	return _n


static func _hook() -> void:
	if not _hooked:
		_hooked = true
		(Engine.get_main_loop() as SceneTree).process_frame.connect(_pump)


## Let go: its result not wanted - not waited for now (it may still be queued); collected
## once done (each frame's _pump). One not started yet (a browser's queue) never runs.
## A WorkerThreadPool task made elsewhere let go as drop() lets go of a job: collected once done.
static var _log := OS.has_environment("ATRAPOS_WARM_LOG")   # (a wait over 5 ms printed)


static func adopt(task: int) -> void:
	_n += 1
	_jobs[_n] = {"task": task}
	drop(_n)


static func drop(id: int) -> void:
	var j = _jobs.get(id)
	if j == null:
		return
	if int(j["task"]) < 0:   # (still in a browser's queue: never started)
		_queue.erase(id)
		_jobs.erase(id)
		return
	if WorkerThreadPool.is_task_completed(int(j["task"])):
		wait(id)
		return
	_dropped.append(id)
	_hook()


## Every job let go, waited for (leaving the game: no task left in the pool).
static func finish_dropped() -> void:
	var all := _dropped.duplicate()
	_dropped.clear()
	for id in all:
		wait(id)


## Whether any job is running on a worker now (LiveLink holds a script reload till none is: code changed under a
## running job corrupts memory).
static func busy() -> bool:
	for id in _jobs:
		var t := int(_jobs[id]["task"])
		if t >= 0 and not WorkerThreadPool.is_task_completed(t):
			return true
	return false


## Done (as WorkerThreadPool.is_task_completed) - collect it with wait().
static func done(id: int) -> bool:
	var j = _jobs.get(id)
	if j == null:
		return true
	return int(j["task"]) >= 0 and WorkerThreadPool.is_task_completed(int(j["task"]))


## Waited for (as WorkerThreadPool.wait_for_task_completion): one not started yet starts now.
static func wait(id: int) -> void:
	var j = _jobs.get(id)
	if j == null:
		return
	if int(j["task"]) < 0:
		_queue.erase(id)
		j["task"] = WorkerThreadPool.add_task(j["f"], true, str(j["name"]))
	var t0 := Time.get_ticks_usec()
	WorkerThreadPool.wait_for_task_completion(int(j["task"]))
	if _log and Time.get_ticks_usec() - t0 > 5000:
		print("Jobs.wait %s: %.1f ms" % [j.get("name", "?"), (Time.get_ticks_usec() - t0) / 1000.0])
	_jobs.erase(id)
	if _running == id:
		_running = -1
		_pump()


## (Each frame) The jobs let go collected once done; (a browser) the next job started once the last is done.
static func _pump() -> void:
	if not _dropped.is_empty():
		var gone: Array = _dropped.filter(func(id): return not _jobs.has(id) or WorkerThreadPool.is_task_completed(int(_jobs[id]["task"])))
		for id in gone:
			_dropped.erase(id)
		for id in gone:
			wait(id)
	if _running >= 0:
		var r = _jobs.get(_running)
		if r != null and not WorkerThreadPool.is_task_completed(int(r["task"])):
			return
		_running = -1
	while not _queue.is_empty():
		var id: int = _queue.pop_front()
		var j = _jobs.get(id)
		if j == null or int(j["task"]) >= 0:
			continue
		j["task"] = WorkerThreadPool.add_task(j["f"], false, str(j["name"]))
		_running = id
		return
