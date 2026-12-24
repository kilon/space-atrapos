extends RefCounted
## What a load is doing now, step by step (the start of the game, a new game, a save): whoever does the work says so
## (`STEPS.note("worlds", 3, 7, "Krystallos")` - the galaxy, the world's code coming in, Cosmos._build...), the loading
## screen (scripts/ui/load_screen.gd) shows it. Each step's share of the bar is the time it took the last times on this
## machine (KEPT), so the bar moves as the clock does, and the time left can be told. Nothing loading: a note costs nothing.
## Main thread only. No class name: preload it.

const KEPT := "user://load_times.json"
## kind -> its steps in order: [id, what the screen calls it, ms the first time (this machine, 2026-12-24)]
const KINDS := {
	"start": [
		["title", "Opening the title", 300],
		["shaders", "Preparing light and materials", 950],
		["menu", "Setting up the menu", 500]],
	"new": [
		["galaxy", "Charting a new galaxy", 2500],
		["code", "Bringing in the world's code", 5500],
		["sky", "Lighting the star", 350],
		["worlds", "Setting the worlds in orbit", 300],
		["stations", "Raising the stations", 500],
		["ship", "Readying the ships", 300],
		["hud", "Your instruments", 500],
		["ground", "Shaping the ground under you", 1200],
		["places", "Building what's near you", 900],
		["sights", "A first look at it all", 700]],
	"save": [
		["save", "Reading your save", 700],
		["code", "Bringing in the world's code", 5000],
		["sky", "Lighting the star", 350],
		["worlds", "Setting the worlds in orbit", 300],
		["stations", "Raising the stations", 500],
		["ship", "Readying your ship", 300],
		["hud", "Your instruments", 500],
		["ground", "Shaping the ground under you", 1200],
		["places", "Building what's near you", 900],
		["sights", "A first look at it all", 700]],
}

static var kind := ""            # "" - nothing loading
static var _i := -1              # the step at work (in KINDS[kind])
static var _steps: Array = []    # {id, title, ms (expected), done, total, what, t0, took}
static var _began := 0
static var _share := 0.0
static var _times := {}          # KEPT: {kind: {step: ms}, "scripts": n}


static func start(k: String) -> void:
	if _times.is_empty() and FileAccess.file_exists(KEPT):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEPT))
		if d is Dictionary:
			_times = d
	var had: Dictionary = _times.get(k, {}) if _times.get(k) is Dictionary else {}
	kind = k
	_i = -1
	_share = 0.0
	_began = Time.get_ticks_msec()
	_steps = []
	for s: Array in KINDS[k]:
		_steps.append({"id": s[0], "title": s[1], "ms": clampf(float(had.get(s[0], s[2])), 20.0, 60000.0), "done": 0, "total": 0, "what": "", "t0": 0, "took": -1})


## At step `id` now (those before it done): `done` of `total` (0: not counted), on `what`.
static func note(id: String, done := 0, total := 0, what := "") -> void:
	if kind == "":
		return
	var i := _find(id)
	if i < _i or i < 0:
		return   # (one gone by - or not of this load)
	var now := Time.get_ticks_msec()
	if i > _i:
		for k in range(maxi(_i, 0), i):
			var p: Dictionary = _steps[k]
			if int(p["took"]) < 0:
				p["took"] = now - int(p["t0"]) if int(p["t0"]) > 0 else 0
		_i = i
		_steps[i]["t0"] = now
		_steps[i]["from"] = clampf(float(done) / total, 0.0, 0.98) if total > 0 else 0.0   # (part done before this load began: only the rest counts)
	var s: Dictionary = _steps[i]
	s["done"] = done
	s["total"] = total
	if what != "":
		s["what"] = what


static func _find(id: String) -> int:
	for k in _steps.size():
		if str(_steps[k]["id"]) == id:
			return k
	return -1


## The load over: each step's time kept for the next one's bar (`keep`: not for one that failed).
static func finish(keep := true) -> void:
	if kind == "":
		return
	if _i >= 0:
		_steps[_i]["took"] = Time.get_ticks_msec() - int(_steps[_i]["t0"])
	if keep and DisplayServer.get_name() != "headless":
		var had: Dictionary = _times.get(kind, {}) if _times.get(kind) is Dictionary else {}
		for s: Dictionary in _steps:
			if int(s["took"]) < 0 or float(s.get("from", 0.0)) > 0.5:
				continue   # (never come to, or mostly done before)
			var ms := float(s["took"]) / (1.0 - float(s.get("from", 0.0)))
			had[s["id"]] = roundf(lerpf(float(had[s["id"]]), ms, 0.6) if had.has(s["id"]) else ms)
		_times[kind] = had
		var f := FileAccess.open(KEPT, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(_times))
	kind = ""


## A number kept beside the times (how many scripts the world's code is), and read again.
static func keep_count(key: String, n: int) -> void:
	_times[key] = n


static func kept_count(key: String, otherwise: int) -> int:
	return int(_times.get(key, otherwise)) if not _times.get(key) is Dictionary else otherwise


static func _need(s: Dictionary) -> float:
	return float(s["ms"]) * (1.0 - float(s.get("from", 0.0)))


## How far step `k` is, 0..1: by its count, or by the time it's been at it - the further of the two.
static func _far(k: int) -> float:
	if k < _i:
		return 1.0
	if k > _i:
		return 0.0
	var s: Dictionary = _steps[k]
	var from := float(s.get("from", 0.0))
	var by_time := 0.95 * (1.0 - exp(-1.6 * float(Time.get_ticks_msec() - int(s["t0"])) / maxf(_need(s), 1.0)))
	var by_count := (float(s["done"]) / float(s["total"]) - from) / (1.0 - from) if int(s["total"]) > 0 else 0.0
	return clampf(maxf(by_time, by_count), 0.0, 1.0)


## How far the whole load is, 0..1 (never back).
static func share() -> float:
	if kind == "":
		return 1.0
	var all := 0.0
	var got := 0.0
	for k in _steps.size():
		var n := _need(_steps[k])
		all += n
		got += n * _far(k)
	_share = maxf(_share, got / maxf(all, 1.0))
	return _share


## Seconds left, by the times kept.
static func left() -> float:
	var ms := 0.0
	for k in _steps.size():
		ms += _need(_steps[k]) * (1.0 - _far(k))
	return ms / 1000.0


static func elapsed() -> float:
	return (Time.get_ticks_msec() - _began) / 1000.0


## The steps for the screen: {title, state ("done", "now", "next"), far, took (ms), done, total, what, ends (0..1 of the bar)}.
static func rows() -> Array:
	var out: Array = []
	var all := 0.0
	for s: Dictionary in _steps:
		all += _need(s)
	var at := 0.0
	for k in _steps.size():
		var s: Dictionary = _steps[k]
		at += _need(s)
		out.append({"title": s["title"], "state": "done" if k < _i or int(s["took"]) >= 0 else ("now" if k == _i else "next"), "far": _far(k), "took": s["took"],
			"done": s["done"], "total": s["total"], "what": s["what"], "ends": at / maxf(all, 1.0)})
	return out
