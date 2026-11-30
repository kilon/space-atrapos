class_name MorpheasGuides
extends RefCounted
## Curve guides: named ECurves curves of an asset's scene, handed to the code that builds it - a generator
## can follow a hand-drawn profile, a modifier (Recipes) bend along a line or scatter along it.
## A guide is plain data (any thread):
##   {"name", "kind", "points": PackedVector3Array (sampled along it, the asset's space, metres),
##    "ctrl": PackedVector3Array (its control points), "closed": bool, "n": Vector3 (its plane's normal),
##    "radii": PackedFloat32Array (a line's rounded corners), "length": float}
## Modifiers get them as their `guides` argument (name -> guide). A generator's code asks for one by name:
##   var g := MorpheasGuides.curve("outline")     # {} when there's none - build as always
## which is the guides of the build running on this thread (Morpheas's worker sets them with begin() / end();
## the game's builds set none, so a generator that asks gets {} and builds exactly as it did).

static var _by_thread := {}     # thread id -> {name: guide}
static var _asked := {}         # thread id -> {name: true} (the names asked for in that build)
static var _lock := Mutex.new()


## The guides of the build that starts now on this thread.
static func begin(guides: Dictionary) -> void:
	var id := OS.get_thread_caller_id()
	_lock.lock()
	_by_thread[id] = guides
	_asked[id] = {}
	_lock.unlock()


## That build's done: the names it asked for (whether they were there or not).
static func end() -> Array:
	var id := OS.get_thread_caller_id()
	_lock.lock()
	var asked: Dictionary = _asked.get(id, {})
	_by_thread.erase(id)
	_asked.erase(id)
	_lock.unlock()
	return asked.keys()


## Guide `name` of the build running on this thread ({} - none: the generator's default).
static func curve(name: String) -> Dictionary:
	if _by_thread.is_empty():
		return {}   # (the game: no build has guides - nothing locked, nothing looked up)
	var id := OS.get_thread_caller_id()
	_lock.lock()
	var g: Dictionary = (_by_thread.get(id, {}) as Dictionary).get(name, {})
	if _asked.has(id):
		_asked[id][name] = true
	_lock.unlock()
	return g


## Every guide of this thread's build.
static func all() -> Dictionary:
	if _by_thread.is_empty():
		return {}
	_lock.lock()
	var g: Dictionary = _by_thread.get(OS.get_thread_caller_id(), {})
	_lock.unlock()
	return g


## A guide from an ECurves curve dictionary ({kind, ctrl, closed, n, radii, name}) - its points sampled by
## `sampler` (CurveTools.sample: the curve's own shape - a line's rounded corners, a spline, an arc...).
static func of_curve(c: Dictionary, sampler: Callable) -> Dictionary:
	var pts: PackedVector3Array = sampler.call(c)
	if bool(c.get("closed", false)) and pts.size() > 2 and not pts[0].is_equal_approx(pts[pts.size() - 1]):
		pts.append(pts[0])   # (closed: its last point back at the first - walking it goes round)
	return {"name": str(c.get("name", "")), "kind": str(c.get("kind", "line")), "points": pts, "ctrl": (c["ctrl"] as PackedVector3Array).duplicate(),
		"closed": bool(c.get("closed", false)), "n": c.get("n", Vector3.UP), "radii": c.get("radii", PackedFloat32Array()), "length": length_of(pts)}


static func length_of(pts: PackedVector3Array) -> float:
	var s := 0.0
	for i in range(1, pts.size()):
		s += pts[i].distance_to(pts[i - 1])
	return s


## The point `t` (0..1) of the way along `g` by length, and the direction there: [point, tangent].
static func at(g: Dictionary, t: float) -> Array:
	var pts: PackedVector3Array = g.get("points", PackedVector3Array())
	if pts.size() < 2:
		return [pts[0] if pts.size() == 1 else Vector3.ZERO, Vector3.FORWARD]
	var want := clampf(t, 0.0, 1.0) * float(g.get("length", length_of(pts)))
	var s := 0.0
	for i in range(1, pts.size()):
		var d := pts[i].distance_to(pts[i - 1])
		if s + d >= want or i == pts.size() - 1:
			var f := clampf((want - s) / d, 0.0, 1.0) if d > 0.0 else 0.0
			return [pts[i - 1].lerp(pts[i], f), (pts[i] - pts[i - 1]).normalized() if d > 0.0 else Vector3.FORWARD]
		s += d
	return [pts[pts.size() - 1], Vector3.FORWARD]


## Guides as JSON (the recipe file keeps them for the game) and back.
static func to_json(guides: Dictionary) -> Dictionary:
	var out := {}
	for k in guides:
		var g: Dictionary = guides[k]
		var n: Vector3 = g.get("n", Vector3.UP)
		out[k] = {"kind": g.get("kind", "line"), "points": _v3s(g.get("points", PackedVector3Array())), "ctrl": _v3s(g.get("ctrl", PackedVector3Array())),
			"closed": bool(g.get("closed", false)), "n": [n.x, n.y, n.z], "radii": Array(g.get("radii", PackedFloat32Array()))}
	return out


static func from_json(d: Variant) -> Dictionary:
	var out := {}
	if not d is Dictionary:
		return out
	for k in d:
		var e: Variant = d[k]
		if not e is Dictionary:
			continue
		var n: Array = e.get("n", [0, 1, 0])
		var pts := _pv3(e.get("points", []))
		out[str(k)] = {"name": str(k), "kind": str(e.get("kind", "line")), "points": pts, "ctrl": _pv3(e.get("ctrl", [])), "closed": bool(e.get("closed", false)),
			"n": Vector3(float(n[0]), float(n[1]), float(n[2])) if n.size() >= 3 else Vector3.UP, "radii": PackedFloat32Array(e.get("radii", [])), "length": length_of(pts)}
	return out


static func _v3s(a: PackedVector3Array) -> Array:
	var out := []
	for p in a:
		out.append([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)])
	return out


static func _pv3(a: Variant) -> PackedVector3Array:
	var out := PackedVector3Array()
	if a is Array:
		for q in a:
			if q is Array and q.size() >= 3:
				out.append(Vector3(float(q[0]), float(q[1]), float(q[2])))
	return out
