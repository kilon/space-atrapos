extends RefCounted
## Whether an asset is built as ECurve cages (the user, 2026-12-17: ECurve objects are Morpheas's editing helper only -
## "there is no reason to use eCurves in game unless you have to"). In the GAME every asset made by code is built
## straight from its code's plain mesher; cages are made only
##   - for Morpheas's Tab (morpheas_ecm.gd code_model: the look built once with cages, this thread only - Morpheas opens
##     every asset plain, the user 2026-12-17: "the conversion happens only when a specific object ... enters edit mode"), or
##   - inside `with_cages(fn)` (this thread only): an asset the user EDITED in Morpheas - a recipe saved for it
##     (Recipes.for_asset - ec_build.gd applies it) or an In-game variant (variants.gd pick / in_game, id > 0) -
##     the one place the game still needs a cage, to lay the edits on.
## Looks AUTHORED as ECurves (ec_kit / ECB.run, no plain path) never ask. Plain data; any thread. No class_name (loaded by
## path - live code).

const META := "ec_cages"

static var _on := {}      # thread id -> depth: with_cages() running there
static var _lock := Mutex.new()


## Whether what's built on this thread now is made as cages.
static func cages() -> bool:
	if Engine.has_meta(META):
		return true
	_lock.lock()
	var on := _on.has(OS.get_thread_caller_id())
	_lock.unlock()
	return on


## `fn`'s result with cages on, on this thread only while it runs (the game's edited assets: a variant's, a recipe's).
static func with_cages(fn: Callable) -> Variant:
	var id := OS.get_thread_caller_id()
	_lock.lock()
	_on[id] = int(_on.get(id, 0)) + 1
	_lock.unlock()
	var v: Variant = fn.call()
	_lock.lock()
	_on[id] = int(_on[id]) - 1
	if int(_on[id]) <= 0:
		_on.erase(id)
	_lock.unlock()
	return v


## Cages on / off for everything (Morpheas's _ready / _exit_tree; the tests of the cages).
static func set_all(on: bool) -> void:
	if on:
		Engine.set_meta(META, true)
	elif Engine.has_meta(META):
		Engine.remove_meta(META)


## A cache key's tail: "|ec" when cages are made now, so plain and cage builds never serve one another.
static func tag() -> String:
	return "|ec" if cages() else ""
