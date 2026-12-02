class_name PreviewDeck
extends Node3D
## A model previewed in the game (ModelPreview) made walkable: a deck for the walker (as a ship's insides
## and a port are - floor_y / ceiling_y / confine) read off the model's own triangles - its floors stood
## on, its walls in the way, its ceilings over you - so an interior being edited (a ship's rooms, a port,
## a dungeon, what you've added to it) can be walked through as your automaton. A child of the model's
## copy: its space is the copy's. See-through parts (an insides' ghost hull) are no floor, wall or ceiling.
## The camera's kept in by its walls too (cam_hit, as a station's parts).

const STEP := 0.5        # m: a step up you take without a jump
const KNEE := 0.45       # m over your feet: what's lower is stepped over
const CHEST := 1.35

var _meshes: Array = []   # [TriangleMesh, its part's frame in the deck's space]
var _last := Vector3.INF  # (where you were: a move's walls are those between there and here)


## The deck over `copy` (the previewed model's copy): its parts' triangles gathered.
func setup(copy: Node3D) -> void:
	name = "PreviewDeck"
	var inv := copy.global_transform.affine_inverse()
	for mi: MeshInstance3D in copy.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.has_meta("see_through"):
			continue
		var tm := mi.mesh.generate_triangle_mesh()
		if tm:
			_meshes.append([tm, inv * mi.global_transform])
	add_to_group("cam_solid")
	set_meta("cam_reach", 400.0)


## The nearest of the model's surfaces along `o` + `d` t (deck space, `d` a unit) within `limit` - INF none.
func ray(o: Vector3, d: Vector3, limit: float) -> float:
	var best := INF
	for e: Array in _meshes:
		var xf: Transform3D = e[1]
		var inv := xf.affine_inverse()
		var lo := inv * o
		var ld := inv.basis * d
		var hit: Dictionary = (e[0] as TriangleMesh).intersect_ray(lo, ld.normalized())
		if hit.is_empty():
			continue
		var t := o.distance_to(xf * (hit["position"] as Vector3))
		if t <= limit and t < best:
			best = t
	return best


## The floor under you: the highest surface below your knees - a step up taken, a drop fallen down. -INF: none
## under you at all (out of its door, off its edge: floorless - weightless in space, CosmosWalker).
func floor_y(l: Vector3) -> float:
	var t := ray(l + Vector3(0, STEP, 0), Vector3.DOWN, 200.0)
	return l.y + STEP - t if t < INF else -INF


func floorless(l: Vector3) -> bool:
	return floor_y(l) == -INF


func ceiling_y(l: Vector3) -> float:
	var f := floor_y(l)
	if f == -INF:
		return INF
	var t := ray(Vector3(l.x, f + 0.3, l.z), Vector3.UP, 60.0)
	return maxf(f + 0.3 + t, f + 2.0) if t < INF else f + 60.0


## `l` kept out of the model's walls, `m` from them: the way from where you were to `l`, at your knees and your
## chest - a wall in the way stops you short of it (along it you slide: each way across tried alone).
func confine(l: Vector3, m: float) -> Vector3:
	if _last == Vector3.INF:
		_last = l
		return l
	var p := l
	var mv := Vector3(l.x - _last.x, 0, l.z - _last.z)
	if mv.length() > 1e-5:
		var ok := _clear(_last, mv, m)
		if ok.length() < mv.length() - 1e-4:   # (a wall: slide along it)
			var best := ok
			for part: Vector3 in [Vector3(mv.x, 0, 0), Vector3(0, 0, mv.z)]:
				var s := _clear(_last, part, m)
				if s.length() > best.length():
					best = s
			p = Vector3(_last.x + best.x, l.y, _last.z + best.z)
	_last = p
	return p


## How far of the move `mv` (level) from `from` is clear of walls, `m` from them.
func _clear(from: Vector3, mv: Vector3, m: float) -> Vector3:
	var L := mv.length()
	if L < 1e-5:
		return Vector3.ZERO
	var d := mv / L
	var f := floor_y(from)
	if f == -INF:
		f = from.y   # (afloat: the walls at your own height)
	var t := INF
	for h in [KNEE, CHEST]:
		t = minf(t, ray(Vector3(from.x, f + h, from.z), d, L + m))
	if t == INF:
		return mv
	return d * maxf(t - m, 0.0)


func on_ramp(_l: Vector3) -> bool:
	return false


## (Each frame) You and a world: out of its door onto a world's ground (its floors end, a world's under you) -
## off the deck, its ground and its gravity yours; back in (over its floor, at its height) - on the deck again.
## Far from any world, off its floors you float (CosmosWalker: weightless).
var _box := AABB()

func _process(_dt: float) -> void:
	var c: Node = get_tree().current_scene if is_inside_tree() else null
	var w: Node3D = c.get("walker") if c else null
	if w == null or not is_instance_valid(w):
		return
	var l := to_local(w.global_position)
	if w.get("deck") == self:
		if floorless(l):
			var pl: Node3D = c.call("planet_below", w.global_position, 3000.0) if c.has_method("planet_below") else null
			if pl != null:
				w.set("planet", pl)
				w.call("set_deck", null)   # (onto the world's ground - its gravity)
		return
	if w.get("deck") == null and w.get("planet") != null:
		if _box.size == Vector3.ZERO:
			_box = _bounds()
		if not _box.grow(0.5).has_point(l):
			return
		var f := floor_y(l + Vector3(0, 0.6, 0))
		if f != -INF and absf(f - l.y) < 0.7:
			_last = Vector3.INF
			w.call("set_deck", self)   # (back in over its floor: its floors yours again)


func _bounds() -> AABB:
	var out := AABB()
	var first := true
	for e: Array in _meshes:
		var fs: PackedVector3Array = (e[0] as TriangleMesh).get_faces()
		for i in range(0, fs.size(), maxi(1, fs.size() / 600)):
			var q: Vector3 = (e[1] as Transform3D) * fs[i]
			if first:
				out = AABB(q, Vector3.ZERO)
				first = false
			else:
				out = out.expand(q)
	return out


## The camera's ray (world) stopped short of the model's walls.
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var inv := global_transform.affine_inverse()
	var t := ray(inv * o, (inv.basis * dir).normalized(), limit)
	return maxf(t - 0.25, 0.2) if t < INF else INF
