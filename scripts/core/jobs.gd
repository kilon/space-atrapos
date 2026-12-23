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


## Under a loading screen (LoadVeil, shown): nothing on the screen to keep smooth, so the world's jobs - these and the
## ground's - go on every worker thread, not only the few background ones that keep out of the game's way in play.
static var loading := false


## ...but never on all of them at once: the renderer sorts what it draws on the pool too and waits for it - every thread
## at a station (half a second each), the world's first picture stood still that long under the loading screen. Past
## this many the next ones take the background threads (three of the project's twelve): some always left for drawing.
const FAST := 4


## How many of the loading's own jobs are at work or waiting.
static func _fast() -> int:
	var n := 0
	for id in _jobs.keys():
		var j = _jobs.get(id)
		if j != null and j.get("fast", false) and not WorkerThreadPool.is_task_completed(int(j["task"])):
			n += 1
	return n


## A job (as WorkerThreadPool.add_task): its id.
static func add(f: Callable, high_priority := false, description := "") -> int:
	_n += 1
	if high_priority or not OS.has_feature("web"):
		var fast := not high_priority and loading and _fast() < FAST
		_jobs[_n] = {"task": WorkerThreadPool.add_task(f, high_priority or fast, description), "name": description, "fast": fast}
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


## A pool's task waited for from anywhere: asked by a worker for a task older than its own, the engine refuses (it
## could never come back) and returns at once, nothing done - the title's warm-up stopped half way on that, and the
## first dinosaur's shader was a 0.1 s freeze in play. There it's looked at till it's done, `cap_s` at most. True: done.
static func wait_pool(task: int, cap_s := 20.0) -> bool:
	if WorkerThreadPool.wait_for_task_completion(task) != ERR_BUSY:
		return true
	var t0 := Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(task):
		if Time.get_ticks_msec() - t0 > cap_s * 1000.0:
			return false
		OS.delay_msec(2)
	return true


## `one`(i) for each i under `n`, side by side on the pool, done when it returns - from anywhere, a worker too: the caller
## does its share, and waits only for parts already under way on another thread, never for the pool to begin one. (A group
## waited for from inside a pool's task, a few such tasks at once: every low-priority thread waiting, none left to do the
## parts - the characters, the first ECurve meshes stood still for good.) `helpers`: other threads asked, at the most.
static func side_by_side(n: int, one: Callable, name := "side by side", helpers := 9) -> void:
	_side_collect()
	if n <= 1 or OS.has_feature("web"):
		for i in n:
			one.call(i)
		return
	var st := {"next": 0, "done": 0}
	var lock := Mutex.new()
	var all := Semaphore.new()
	var work := func(_k := 0) -> void:
		while true:
			lock.lock()
			var i: int = st["next"]
			st["next"] = i + 1
			lock.unlock()
			if i >= n:
				return
			one.call(i)
			lock.lock()
			st["done"] = int(st["done"]) + 1
			var last: bool = int(st["done"]) == n
			lock.unlock()
			if last:
				all.post()
	var gid := WorkerThreadPool.add_group_task(work, mini(n - 1, helpers), -1, false, name)
	work.call()
	all.wait()
	_side_lock.lock()
	_side.append(gid)   # (its helpers may not even have begun: they'll find nothing left - collected later)
	_side_lock.unlock()


static var _side: Array = []        # side_by_side's groups, still to be collected
static var _side_lock := Mutex.new()


## The finished groups of side_by_side let go (`wait`: all of them, waited for - quitting).
static func _side_collect(wait := false) -> void:
	_side_lock.lock()
	var ids := _side.filter(func(g): return wait or WorkerThreadPool.is_group_task_completed(g))
	_side = _side.filter(func(g): return not g in ids)
	_side_lock.unlock()
	for g: int in ids:
		WorkerThreadPool.wait_for_group_task_completion(g)


## Every job started, waited for and let go (quitting: a task the pool still holds at exit - done or not -
## is freed after the scripts are, its captured state with it: the exit crashed or hung).
static func wait_all() -> void:
	_queue.clear()
	_dropped.clear()
	_side_collect(true)
	var said := Engine.print_error_messages
	Engine.print_error_messages = false   # (a task already collected another way: no task, its complaint muted)
	for id in _jobs.keys():
		var t := int(_jobs[id].get("task", -1))
		if t >= 0:
			WorkerThreadPool.wait_for_task_completion(t)
	Engine.print_error_messages = said
	_jobs.clear()
	_running = -1


## Quitting, last of all: every pool task still held - running, or done and never collected, made anywhere (a
## mesh's LOD chain, a cage, a threaded step no one tracks) - waited for. One left in the pool when the engine shuts
## down is freed after the scripts it calls: the exit hung (one still running) or crashed (one done). Task ids count
## up from 1: every one looked at (an id already collected is no task - the engine's complaint muted; under a millisecond
## for 20000. Only the newest 20000 were, till 2026-12-23: a long game makes more, and the older ones still held - their
## meshes freed after the renderer - crashed the exit).
static func sweep_pool() -> int:
	var top := WorkerThreadPool.add_task(func(): pass, true, "exit sweep")
	WorkerThreadPool.wait_for_task_completion(top)
	var said := Engine.print_error_messages
	Engine.print_error_messages = false
	var n := 0
	for id in range(1, top):
		if WorkerThreadPool.wait_for_task_completion(id) == OK:
			n += 1
	Engine.print_error_messages = said
	return n


## Quits once the pool is quiet: every recent task (made anywhere) collected first by a helper thread while this
## one goes on running frames - a task that needs the main thread (a load it waits on) finishes too. Quitting with
## one still running hung the exit (shutting down, the main thread never came back to it); with one done but never
## collected, the exit crashed. At most `cap_s` seconds, then quits anyway.
static func quit_when_quiet(tree: SceneTree, code := 0, cap_s := 15.0) -> void:
	if tree.has_meta("quitting"):
		return
	tree.set_meta("quitting", true)
	var t0 := Time.get_ticks_msec()
	# (gone from your screen at once, silent - the rest of the exit no longer yours to watch; and the world paused: running
	# on, it kept making new work - streaming, LODs, life - so the pool was never quiet and the exit waited its whole cap)
	tree.root.get_window().mode = Window.MODE_MINIMIZED
	AudioServer.set_bus_mute(0, true)
	tree.paused = true
	var from := 1
	while Time.get_ticks_msec() - t0 < cap_s * 1000.0:
		var top := WorkerThreadPool.add_task(func(): pass, true, "quit sweep")
		WorkerThreadPool.wait_for_task_completion(top)
		if top == from:
			break   # (nothing made since the last sweep: quiet)
		var lo := from   # (every one: a task older than the newest 20000, still held, crashed the exit)
		var th := Thread.new()
		th.start(func():
			var said := Engine.print_error_messages
			Engine.print_error_messages = false   # (an id already collected is no task: the engine's complaint muted)
			for id in range(lo, top):
				WorkerThreadPool.wait_for_task_completion(id)
			Engine.print_error_messages = said)
		while th.is_alive() and Time.get_ticks_msec() - t0 < cap_s * 1000.0:
			await tree.process_frame
		if th.is_alive():
			break
		th.wait_to_finish()
		from = top + 1
	print("quit: background work finished after %d ms" % (Time.get_ticks_msec() - t0))   # (how long the exit waited for it)
	Engine.print_error_messages = false   # (the exit's own waits now meet tasks collected above: "Invalid Task ID", muted)
	tree.quit(code)


## Whether any job is running on a worker now (LiveLink holds a script reload till none is: code changed under a
## running job corrupts memory).
static func busy() -> bool:
	for id in _jobs:
		var t := int(_jobs[id]["task"])
		if t >= 0 and not WorkerThreadPool.is_task_completed(t):
			return true
	return false


## The names of the jobs at work now (busy()'s: for the logs - what a loading screen waits on).
static func busy_names() -> Array:
	var out: Array = []
	for id in _jobs:
		var t := int(_jobs[id]["task"])
		if t >= 0 and not WorkerThreadPool.is_task_completed(t):
			out.append(str(_jobs[id].get("name", "?")))
	return out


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
		var st := get_stack()   # (who waited: the caller's file and line - the long waits found without guessing)
		var by := ", ".join(st.slice(1, 8).map(func(f): return "%s:%d %s" % [str(f["source"]).get_file(), int(f["line"]), str(f["function"])]))
		print("Jobs.wait %s: %.1f ms  (by %s)" % [j.get("name", "?"), (Time.get_ticks_usec() - t0) / 1000.0, by])
	_jobs.erase(id)
	if _running == id:
		_running = -1
		_pump()


## (Each frame) The jobs let go collected once done; (a browser) the next job started once the last is done.
static func _pump() -> void:
	if not _dropped.is_empty() and not Engine.get_main_loop().has_meta("quitting"):   # (quitting: the sweep collects them all)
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
