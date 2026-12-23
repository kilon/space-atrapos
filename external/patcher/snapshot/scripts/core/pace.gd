extends RefCounted
## Work paced by time, not by frames: what doesn't show between two frames (the weather's director, a far fleet, a queue
## looked over) done some times a second, the time missed handed over whole - so the frame rate isn't spent on it. Its
## clock is a meta of the node it's for (live code: no variables added); each starts at its own moment, so they don't all
## fall in the same frame. Loaded by path (no class name).

## The time since `n` last did this if it's due (`hz` times a second), else 0. Slower than `hz` frames: every frame.
static func due(n: Object, delta: float, hz: float, key := &"_pace") -> float:
	var a: float = n.get_meta(key, -1.0)
	if a < 0.0:   # (the first time: now - the next at a moment of its own)
		n.set_meta(key, randf() * 0.5 / hz)
		return maxf(delta, 0.0001)
	a += delta
	if a < 1.0 / hz:
		n.set_meta(key, a)
		return 0.0
	n.set_meta(key, 0.0)
	return a
