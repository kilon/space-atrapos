extends RefCounted
## Talos's code compiled ahead of the first click on it (2026-12-24: opening it the first time took 9 s, nearly all of it
## its own 2 MB of scripts and the assets' code compiled then). One file at a time on a loader thread, once the world's
## own scripts are in (late.gd) and the title's warm-up is through; it waits while a game loads (what loads then needs the
## compiler more) and carries on in the game, a breath between two files. Kept for the run. begin() at the title;
## finish() at the exit. No class name: preload it.

const LATE := preload("res://scripts/core/late.gd")
const FIRST := ["res://scenes/editor/editor.tscn", "res://scenes/editor/morpheas.tscn"]
const GAP_MS := 60          # between two files
const WAIT_WARM_MS := 60000 # the title's warm-up waited for at most this long


static func begin() -> void:
	if Engine.has_meta("talos_ahead") or DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	Engine.set_meta("talos_ahead", {"todo": FIRST.duplicate(), "cur": "", "kept": [], "next": Time.get_ticks_msec() + 1500, "t0": Time.get_ticks_msec(), "more": false})
	(Engine.get_main_loop() as SceneTree).process_frame.connect(_tick)


## All in?
static func done() -> bool:
	return bool((Engine.get_meta("talos_ahead", {}) as Dictionary).get("done", false))


static func _tick() -> void:
	var st: Dictionary = Engine.get_meta("talos_ahead", {})
	if st.is_empty() or st.get("done", false):
		return
	var cur: String = st["cur"]
	if cur != "":
		match ResourceLoader.load_threaded_get_status(cur):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return
			ResourceLoader.THREAD_LOAD_LOADED:
				(st["kept"] as Array).append(ResourceLoader.load_threaded_get(cur))
			_:
				if ResourceLoader.has_cached(cur):   # (taken by who needed it meanwhile)
					(st["kept"] as Array).append(load(cur))
		st["cur"] = ""
		st["next"] = Time.get_ticks_msec() + GAP_MS
		return
	var now := Time.get_ticks_msec()
	if now < int(st["next"]):
		return
	if LATE.busy() or not LATE.ready() or Jobs.loading or (not Engine.has_meta("warm_gs_in") and now - int(st["t0"]) < WAIT_WARM_MS):
		st["next"] = now + 250
		return
	var todo: Array = st["todo"]
	while not todo.is_empty() and ResourceLoader.has_cached(todo[0]):
		(st["kept"] as Array).append(load(todo.pop_front()))
	if todo.is_empty():
		if st["more"]:
			st["done"] = true
			(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_tick)
			return
		st["more"] = true
		st["todo"] = _rest()
		return
	st["cur"] = todo.pop_front()
	ResourceLoader.load_threaded_request(st["cur"])


## After Talos itself: its other tools, then what makes each asset (the Parts list and the asset browser load them all).
static func _rest() -> Array:
	var out: Array = (load("res://scripts/editor/talos_nav.gd").SCENES as Dictionary).values().filter(func(p): return str(p).begins_with("res://scenes/editor/"))
	for a: Dictionary in load("res://scripts/editor/morpheas/morpheas_adapters.gd").all():
		var src := str(a.get("source", ""))
		if src.ends_with(".gd") and not src in out and ResourceLoader.exists(src):
			out.append(src)
	return out


## (The exit) The one being compiled let finish, what's kept let go.
static func finish() -> void:
	var st: Dictionary = Engine.get_meta("talos_ahead", {})
	if st.is_empty():
		return
	var cur: String = st["cur"]
	while cur != "" and ResourceLoader.load_threaded_get_status(cur) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		OS.delay_msec(5)
	st["done"] = true
	st["kept"] = []
	Engine.remove_meta("talos_ahead")
