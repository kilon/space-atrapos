extends Control
## Where a hit came from: a red marker round the middle of the screen for each - an arc on a ring with an arrowhead
## pointing out toward the shooter - turning with the view as you turn (the hit's way kept, the camera's read each frame),
## held a moment, then faded. Hits from about the same way share one marker (refreshed). Made when missing as a child
## "HitDirs" of the HUD (CosmosHud) by add() - called from CosmosWalker.hurt and CosmosShip.hurt. No class_name: loaded
## by path (live code).

const HOLD := 0.45          # s at full strength...
const FADE := 1.1           # ...then faded over this long
const SAME := 0.35          # rad: a new hit this near an old one's way refreshes it
const RING := 0.16          # of the screen's shorter side: the ring's radius
const SPAN := 0.42          # rad: an arc's length round the ring
const RED := Color(1.0, 0.18, 0.12)


## A hit on `who` (the walker or your ship) from world point `from`.
static func add(hud: Node, from: Vector3, who: Node3D) -> void:
	if hud == null or not is_instance_valid(hud) or who == null:
		return
	var n := hud.get_node_or_null("HitDirs") as Control
	if n == null:
		n = Control.new()
		n.set_script(load("res://scripts/world/player/hit_dirs.gd"))
		n.name = "HitDirs"
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.set_anchors_preset(Control.PRESET_FULL_RECT)
		hud.add_child(n)
	var off := from - who.global_position   # (the way: kept relative - the floating origin moves the world, not this)
	if off.length_squared() < 0.01:
		return
	var hits: Array = n.get_meta("hits", [])
	var now := Time.get_ticks_msec()
	for h: Array in hits:
		if (h[0] as Vector3).normalized().angle_to(off.normalized()) < SAME:
			h[0] = off
			h[1] = now
			n.set_meta("hits", hits)
			return
	hits.append([off, now])
	n.set_meta("hits", hits)
	n.queue_redraw()


func _process(delta: float) -> void:
	var hits: Array = get_meta("hits", [])
	if hits.is_empty() or (load("res://scripts/core/pace.gd") as GDScript).due(self, delta, 60.0) <= 0.0:   # (redrawn 60 times a second at most)
		return
	var now := Time.get_ticks_msec()
	hits = hits.filter(func(h): return (now - int(h[1])) * 0.001 < HOLD + FADE)
	set_meta("hits", hits)
	queue_redraw()


func _draw() -> void:
	var hits: Array = get_meta("hits", [])
	var cam := get_viewport().get_camera_3d()
	if hits.is_empty() or cam == null:
		return
	var c := get_parent()
	var cosmos = c.get("cosmos") if c else null
	var w = cosmos.get("walker") if cosmos else null
	var on_foot: bool = w != null and is_instance_valid(w) and (w as Node3D).is_visible_in_tree() and w.get("planet") != null
	var up: Vector3 = (w as Node3D).global_basis.y if on_foot else cam.global_basis.y
	var fwd := -cam.global_basis.z if on_foot else cam.global_basis.y   # (on foot: round you, ahead at the top; in the ship: the screen's own way, up at the top)
	fwd = (fwd - up * fwd.dot(up))
	if fwd.length_squared() < 1e-6:
		fwd = cam.global_basis.y
	fwd = fwd.normalized()
	var right := fwd.cross(up).normalized()
	var vs := size
	var mid := vs * 0.5
	var R := minf(vs.x, vs.y) * RING
	var now := Time.get_ticks_msec()
	for h: Array in hits:
		var t := (now - int(h[1])) * 0.001
		var k := 1.0 if t < HOLD else clampf(1.0 - (t - HOLD) / FADE, 0.0, 1.0)
		if k <= 0.0:
			continue
		var d: Vector3 = h[0]
		var ang := atan2(d.dot(right), d.dot(fwd)) if on_foot else atan2(d.dot(cam.global_basis.x), d.dot(cam.global_basis.y))   # (0: the top of the ring)
		var col := Color(RED, 0.85 * k)
		var pts := PackedVector2Array()
		for i in 13:
			var a := ang - SPAN * 0.5 + SPAN * float(i) / 12.0
			pts.append(mid + Vector2(sin(a), -cos(a)) * R)
		draw_polyline(pts, Color(0, 0, 0, 0.35 * k), 13.0, true)   # (a dark edge: read over a bright sky)
		draw_polyline(pts, col, 8.0, true)
		var dir := Vector2(sin(ang), -cos(ang))
		var side := Vector2(-dir.y, dir.x)
		var tip := mid + dir * (R + 32.0)
		var base := mid + dir * (R + 8.0)
		var tri := PackedVector2Array([tip, base + side * 16.0, base - side * 16.0])
		draw_colored_polygon(tri, col)
		draw_polyline(PackedVector2Array([tip, base + side * 16.0, base - side * 16.0, tip]), Color(0, 0, 0, 0.35 * k), 2.0, true)
