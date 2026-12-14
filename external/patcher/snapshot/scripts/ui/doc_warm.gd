extends Node
## The docs' 3D examples (DocExample's `::asset` views): every model a page of the Archive shows is made here - on a
## worker, one at a time, as Morpheas makes it (MorpheasThumbs.make) - when a page asks for it, and the last KEEP made are
## kept in memory: a view shows a copy (duplicate: its meshes and materials shared), so going back to a page, or the same
## model on another, is instant - nothing built twice while it's kept. Not built at the title (the user's call, 2026-12-14:
## all of them at the first loading screen took 200+ s and ~1.1 GB, and so many kept models filled the renderer's buffer
## of per-instance shader values - the game crashed).
## One node, /root/DocWarm (made when missing). No class name (loaded by path - live reload).

const SELF := "res://scripts/ui/doc_warm.gd"
const BOOKS := ["res://data/docs/tutorial.md", "res://data/docs/game.md", "res://data/docs/editor.md", "res://data/docs/proteas.md"]

## How many built models are kept (the least recently shown let go first).
const KEEP := 8

## key ("<adapter> <args...>") -> the model as built (never in the tree: views get duplicates).
static var models := {}
## The kept models' keys, the least recently shown first.
static var order: Array = []
## keys that couldn't be built (an unknown asset, a build that failed).
static var failed := {}
## key -> ms its build took (what's slow to warm).
static var times := {}

var _queue: Array = []        # [key, args]
var _task := -1
var _holder: Array = [null]
var _doing := ""
var _total := 0
var _done := 0


## The builder (made under the root when missing); `warm` queues every book's examples too.
static func node(tree: SceneTree, warm := false) -> Node:
	var n := tree.root.get_node_or_null("DocWarm")
	if n == null:
		n = (load(SELF) as GDScript).new()
		n.name = "DocWarm"
		tree.root.add_child.call_deferred(n)
	if warm and not n.has_meta("warmed"):
		n.set_meta("warmed", true)
		for args: Array in book_assets():
			n.call("want", args, false)
	return n


## Every `::asset` line of the books: [args...] each, once.
static func book_assets() -> Array:
	var seen := {}
	var out: Array = []
	for f in BOOKS:
		if not FileAccess.file_exists(f):
			continue
		for line in FileAccess.get_file_as_string(f).split("\n"):
			if not line.begins_with("::asset "):
				continue
			var args: Array = Array(line.substr(8).split("|", true, 1)[0].strip_edges().split(" ", false))
			var k := key_of(args)
			if args.is_empty() or seen.has(k):
				continue
			seen[k] = true
			out.append(args)
	return out


static func key_of(args: Array) -> String:
	return " ".join(args.map(func(a): return str(a)))


## A copy of the model for `args` if it's built (null: not yet - or failed()).
static func copy(args: Array) -> Node3D:
	var k := key_of(args)
	var m: Variant = models.get(k)
	if m is Node3D and is_instance_valid(m):
		order.erase(k)
		order.append(k)   # (shown now: kept longest)
		return (m as Node3D).duplicate() as Node3D
	return null


## The least recently shown let go past KEEP (the views showing it keep their copies).
static func _trim() -> void:
	while order.size() > KEEP:
		var k: String = order.pop_front()
		var m: Variant = models.get(k)
		models.erase(k)
		if m is Node and is_instance_valid(m):
			(m as Node).free()


static func did_fail(args: Array) -> bool:
	return failed.has(key_of(args))


## Asks for a model: queued (`first`: at the front - a page wants it now) unless it's built or on its way.
func want(args: Array, first := true) -> void:
	var k := key_of(args)
	if models.has(k) or failed.has(k) or k == _doing:
		return
	for i in _queue.size():
		if _queue[i][0] == k:
			if first and i > 0:
				_queue.push_front(_queue.pop_at(i))
			return
	if first:
		_queue.push_front([k, args])
	else:
		_queue.append([k, args])
	_total += 1


## [done, total] of the books' examples (TitleWork's bar).
func progress() -> Vector2i:
	return Vector2i(_done, _total)


func busy() -> bool:
	return _task >= 0 or not _queue.is_empty()


func _process(_delta: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var m: Variant = _holder[0]
		_holder = [null]
		times[_doing] = Time.get_ticks_msec() - int(get_meta("t0", 0))
		if m is Node3D:
			(m as Node3D).rotation = Vector3.ZERO   # (the thumbnails' quarter turn off: the views frame it themselves)
			models[_doing] = m
			order.erase(_doing)
			order.append(_doing)
			_trim()
		else:
			failed[_doing] = true
		_doing = ""
		_done += 1
	if _queue.is_empty():
		return
	var next: Array = _queue.pop_front()
	var args: Array = next[1]
	var a: Dictionary = load("res://scripts/ui/doc_example.gd").adapter(str(args[0]))
	if a.is_empty():
		failed[next[0]] = true
		_done += 1
		return
	var emp: Variant = null
	var params := {}
	for i in range(1, args.size()):
		var kv := str(args[i]).split("=", true, 1)
		if kv.size() < 2:
			continue
		if kv[0] == "emp":
			emp = kv[1]
		else:
			params[kv[0]] = load("res://scripts/ui/doc_example.gd")._value(kv[1])
	_doing = next[0]
	set_meta("t0", Time.get_ticks_msec())
	var holder := _holder
	# As the game draws it - its own materials and shaders - not as Morpheas opens it (its ECurve cages: the editor's,
	# uncoloured for creatures and monsters): this worker's thread asks for the plain look (MorpheasAdapters.cage_wanted).
	_task = WorkerThreadPool.add_task(func() -> void:
		var tid := OS.get_thread_caller_id()
		MorpheasAdapters.plain_thread(tid, true)
		holder[0] = MorpheasThumbs.make(a, emp, params)
		MorpheasAdapters.plain_thread(tid, false))


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)   # (never a worker left running)
		_task = -1
		if _holder[0] is Node:
			(_holder[0] as Node).free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for m in models.values():
			if m is Node and is_instance_valid(m):
				(m as Node).free()
		models.clear()
