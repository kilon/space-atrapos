extends RefCounted
## Climbing as a crawl over any surface (CosmosWalker): held on to a wall, a cliff, a slab, an overhang, a ceiling, a top,
## the ground - only Space lets go (a jump off a wall; on a top or the ground, up on your feet) - the
## body laid along it at HOLD from it (its pivot, the hips), its head the way it goes, moved over it as the keys say
## (into a wall: up it; the sides: along it; on a ceiling: where the camera looks), round its corners - into a new face
## ahead (a wall's foot, its eave), round an edge (a corner, a lintel, an overhang's lip) - and onto a top or the ground
## where the face turns into a floor. Everything from ClimbProbe's rays: no collision boxes of its own. The state in the
## walker's metas (live code): "crawl_n" (the surface's normal), "crawl_up" (the head's way along it), "crawl_md" (the
## last way moved), "crawl_cd" (s: no grab again till it runs out - a jump off, a let go; counted down by the walker). Static; loaded by path.

const PROBE := "res://scripts/world/player/climb_probe.gd"
const HOLD := 0.38        # m: the hips' pivot from the surface (the clips' hands and feet reach it - ClimbIK the rest)
const PIVOT := 1.0        # m: the pivot over the walker's feet (the model turned round it)
const GRAB := 0.95        # m: a surface this near the body (in front of it) caught hold of
const SPEED := 2.2        # m/s over a surface
const FAST := 3.6         # m/s running (Shift)
const FLOOR := 0.68       # a face whose normal's this much up is a floor: stood on, not held
const SNAP := 18.0        # /s the body drawn to its distance from the surface
const SNAP_MAX := 2.5     # m/s at most that pull (round a corner, onto a new face: a few frames, never a leap)
const N_EASE := 8.0       # /s the held normal follows the face's (smooth over seams and ripples)
const TURN := 4.5         # rad/s the head turns to a new way (a reversal in ~0.7 s)
const BODY_TURN := 5.0    # rad/s the model's turn at most (eased within it)
const BRIDGE := [0.5, 0.9, 1.3, 1.7]   # m on past a gap in the face, looked for (a window's height)


static func _probe() -> GDScript:
	return load(PROBE)


## Catch hold of the surface in front (`dir` world, along the ground) - true if there's one to climb (and set up on it).
## `low`: a knee-high wall caught too (Space against one) - not by a jump on the run (a hop over a parapet, a kerb).
static func grab(w: Node3D, dir: Vector3, low := true) -> bool:
	var pl = w.get("planet")
	var c = w.get("cosmos")
	if pl == null or c == null or w.get("deck") != null:
		return false
	var u: Vector3 = w.up()
	var at := w.global_position + u * PIVOT
	var s: Dictionary = _probe().call("surface", c, pl, at, dir, GRAB + HOLD)
	if s.is_empty() and low:
		s = _probe().call("surface", c, pl, w.global_position + u * 0.45, dir, GRAB + HOLD)   # (a low wall: by the knees)
	if s.is_empty():
		return false
	var n: Vector3 = s["n"]
	if n.dot(u) > FLOOR:
		return false   # (a floor, a gentle slope: walked)
	w.set_meta("crawl_n", n)
	var up := u - n * n.dot(u)
	w.set_meta("crawl_up", up.normalized() if up.length() > 0.2 else _flat(dir - n * dir.dot(n), n))
	w.set_meta("crawl_md", Vector3.ZERO)
	return true


static func _flat(v: Vector3, n: Vector3) -> Vector3:
	var p := v - n * v.dot(n)
	if p.length() < 1e-3:
		p = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD)
	return p.normalized()


## Let go - `kick` (Space): on a top or the ground, up on your feet there; on a wall, off it and down onto your feet (no
## leap); else (lost hold) just dropped.
static func let_go(w: Node3D, kick: bool) -> void:
	var n: Vector3 = w.get_meta("crawl_n", Vector3.ZERO)
	var u: Vector3 = w.up()
	w.set_meta("hold_jump", true)   # (Space let go of it: no jump till the key's let up - CosmosWalker)
	if kick and n.dot(u) > FLOOR:   # (on a top, the ground: up on your feet there)
		var feet := w.global_position + u * PIVOT - n * HOLD
		stand(w, feet)
		w.set_meta("crawl_end", "stood up")
		return
	w.set("climbing", false)
	if not kick and str(w.get_meta("crawl_end", "")) != "lost":
		w.set_meta("crawl_end", "let go")
	elif kick:
		w.set_meta("crawl_end", "jumped off")
	w.set_meta("crawl_cd", 1.0 if kick else 0.6)   # (let go: not caught again on the way down)
	var nh := n - u * n.dot(u)
	w.velocity = nh * 1.2 if nh.length() > 0.05 else Vector3.ZERO   # (off the wall onto your feet below - no leap)
	_ease_from(w)


## One frame on the surface: `wish` the keys' way (world, along the ground; 0..1), `running`. Returns {"v": velocity to
## move by} - or {"stand": a world point} (a top, the ground: stood on there now) or {"lost": true} (nothing held).
static func step(w: Node3D, delta: float, wish: Vector3, running: bool) -> Dictionary:
	var pl = w.get("planet")
	var c = w.get("cosmos")
	var u: Vector3 = w.up()
	var n: Vector3 = w.get_meta("crawl_n", -w.global_basis.z)
	var piv := w.global_position + u * PIVOT
	var P := _probe()
	# Held to it: the surface behind the body's front (round an edge if it ran out - the face past it, toward where
	# the body came from).
	var s: Dictionary = P.call("surface", c, pl, piv + n * 0.3, -n, HOLD + 0.3 + 0.55)
	if s.is_empty():
		var md: Vector3 = w.get_meta("crawl_md", Vector3.ZERO)
		if md.length() < 0.1:
			md = w.get_meta("crawl_up", u)
		# (a gap in the face - a window, a doorway's top: the same face on past it, crossed - not into it)
		for k: float in BRIDGE:
			var b: Dictionary = P.call("surface", c, pl, piv + md * k + n * 0.3, -n, HOLD + 0.3 + 0.4)
			if not b.is_empty() and (b["n"] as Vector3).dot(n) > 0.8:
				var go: Vector3 = (b["p"] as Vector3) + (b["n"] as Vector3) * HOLD
				w.set_meta("crawl_n", _ease_n(n, b["n"], delta))
				return {"v": (piv.move_toward(go, (FAST + 1.0) * delta) - piv) / maxf(delta, 1e-4)}
		s = P.call("surface", c, pl, piv - n * (HOLD + 0.3), -md, 1.1)
		if s.is_empty():
			w.set_meta("crawl_end", "lost")
			return {"lost": true}
	var nm: Vector3 = s["n"]   # (a top, a floor too: crawled on - only Space lets go)
	var at: Vector3 = s["p"] + nm * HOLD   # (held at its distance from the face as measured...)
	n = _ease_n(n, nm, delta)              # (...but turned with it smoothly: a face's ripples, a seam - never a twitch)
	# The keys onto the surface: the ground's plane turned onto it (into a wall - up it; on a slab - up the slab); on a
	# ceiling (no up along it), the way they point, flat on it.
	var move := Vector3.ZERO
	if wish.length() > 0.05:
		# (the ground's plane turned onto the face about the level line along it - under a ceiling, where there's none,
		# about the last one: up a wall and on under its overhang, W still takes you onward - out to its lip)
		var ax := u.cross(n)
		if ax.length() > 0.25:
			ax = ax.normalized()
			w.set_meta("crawl_ax", ax)
		else:
			ax = w.get_meta("crawl_ax", Vector3.ZERO)
			ax = ax - u * ax.dot(u)
			if ax.length() < 0.1:
				ax = Vector3.ZERO
		move = wish.rotated(ax.normalized(), u.signed_angle_to(n, ax.normalized())) if ax != Vector3.ZERO else wish
		move = move - n * move.dot(n)
		if move.length() > 1e-4:
			move = move.normalized() * minf(wish.length(), 1.0) * (FAST if running else SPEED)
	var to := piv + ((at - piv) * (1.0 - exp(-delta * SNAP))).limit_length(SNAP_MAX * delta) + move * delta   # (round an edge: drawn round it, not leapt)
	# A new face ahead (a wall's foot, an eave, the next wall in a corner): onto it.
	if move.length() > 0.05:
		var md := move.normalized()
		var a: Dictionary = P.call("surface", c, pl, piv, md, HOLD + move.length() * delta + 0.06)
		if not a.is_empty() and (a["n"] as Vector3).dot(md) < -0.35:
			n = _ease_n(n, a["n"], delta)   # (round the inside corner: turned onto it over a few frames)
			to = piv + md * maxf(float(a["t"]) - HOLD, 0.0)
		w.set_meta("crawl_md", md)
		w.set_meta("crawl_up", _turn_to(_flat(w.get_meta("crawl_up", u), n), md, n, delta))   # (the head leads - turning to it)
	else:
		w.set_meta("crawl_md", Vector3.ZERO)
		w.set_meta("crawl_up", _flat(w.get_meta("crawl_up", u), n))
	w.set_meta("crawl_n", n)
	return {"v": (to - piv) / maxf(delta, 1e-4)}


## The held normal eased toward the one measured (an edge's big turn quicker, a ripple's slower - never in one frame).
static func _ease_n(cur: Vector3, want: Vector3, delta: float) -> Vector3:
	if cur.length() < 0.5:
		return want
	var k := 1.0 - exp(-delta * N_EASE)
	var r := cur.slerp(want, k)
	return r.normalized() if r.length() > 1e-4 else want


## The head's way along the face turned toward `to` at TURN a second at most (about the face's normal `n`).
static func _turn_to(cur: Vector3, to: Vector3, n: Vector3, delta: float) -> Vector3:
	var tf := _flat(to, n)
	var a := cur.signed_angle_to(tf, n)
	var stp := clampf(a, -TURN * delta, TURN * delta)
	return cur.rotated(n, stp).normalized()


## Stood up at `p` (world) off the surface - a top climbed onto, the ground at a wall's foot: the body eased from where it
## was (the model's lag, ClimbCrawl.ease_model).
static func stand(w: Node3D, p: Vector3) -> void:
	var before := w.global_position
	w.global_position = p
	w.set("climbing", false)
	w.set("on_ground", true)
	w.velocity = Vector3.ZERO
	w.set_meta("crawl_cd", 0.3)
	w.set_meta("mantle_off", w.global_basis.inverse() * (before - p))
	_ease_from(w)


static func _ease_from(w: Node3D) -> void:
	pass   # (the model's tilt eases itself back upright - model_basis)


## The model's turn (walker-local, round its pivot) - laid along the surface while climbing, upright otherwise; eased.
## And its lag after a pull-up (metres, walker-local). Called from the walker's model step every frame.
static func model_pose(w: Node3D, delta: float) -> Transform3D:
	var want := Quaternion.IDENTITY
	if bool(w.get("climbing")) and w.has_meta("crawl_n"):
		var n: Vector3 = w.get_meta("crawl_n")
		var hd: Vector3 = _flat(w.get_meta("crawl_up", w.up()), n)
		var bw := Basis.looking_at(-n, hd)
		want = (w.global_basis.inverse() * bw).get_rotation_quaternion()
	var cur: Quaternion = w.get_meta("crawl_q", Quaternion.IDENTITY)
	var ang := cur.angle_to(want)
	if ang > 1e-4:
		var stp := minf(ang * (1.0 - exp(-delta * 10.0)), BODY_TURN * delta)
		cur = cur.slerp(want, stp / ang).normalized()
	w.set_meta("crawl_q", cur)
	var off: Vector3 = w.get_meta("mantle_off", Vector3.ZERO)
	off *= exp(-delta * 7.0)
	if off.length() < 0.005:
		off = Vector3.ZERO
	w.set_meta("mantle_off", off)
	var b := Basis(cur)
	var pv := Vector3(0, PIVOT, 0)
	return Transform3D(b, pv - b * pv + off)
