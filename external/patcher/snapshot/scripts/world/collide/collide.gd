extends Node3D
## The world's collisions (a planet's) - the hybrid: things standing on the ground (boulders, trunks, a pirate camp's
## parts...) are Jolt static bodies here, the ground / water / caves stay the planet's own (PlanetShape - exact, no
## meshes to build). One node "Collide" under each CosmosPlanet (identity: its frame is the planet's), made when missing
## (of(pl)) - no class_name: loaded by path.
##
## Why a private physics space a planet (PhysicsServer3D.space_create) in the planet's own frame: the floating origin and
## the planets' motion never move a body (nothing to update a frame), and queries are asked in planet-local terms - the
## frame every walker / NPC already works in. Jolt answers the queries natively (a capsule's contacts ~2 us, a ray ~2 us).
##
## Memory / loading: bodies only near the one walking (NEAR m - made a few a frame as you go, dropped behind you);
## nothing at load time; one simple shape a thing (a sphere a boulder, a capsule a trunk, boxes for built parts), shapes
## shared by size.
##
## Others put their own bodies in: put(key, parts) / drop(key) - parts: [[Shape3D, Transform3D planet-local], ...].
## Asking: push(feet, r) - how far a body standing at `feet` (planet-local) must move sideways to be out of everything;
## floor(feet) - the top of what's under the feet within a step (metres over the radius, -INF none).
## The view (Proteas: Game.collisions()): every body's shape near you drawn with Godot's own debug meshes.

const NEAR := 45.0          # m: things this near the walker are bodies
const DROP := 70.0          # m: ...dropped beyond this
const SYNC_S := 0.25        # s between the near sweeps
const MAKE_PER_FRAME := 40  # bodies made a frame at most (~35 us each)
const STEP := 0.5           # m: what's this low under the feet is stepped onto, not a wall
const BODY_H := 1.8         # m: a person's height (the capsule asked with)
const WALKABLE := 0.6      # (a floor: its slope under ~53 degrees)
const VIEW_R := 100.0       # m: the view draws what's this near (bodies made out to here while it's on)
const VIEW_MOVE := 5.0      # m: walked this far, the view drawn again (what came in range, what left it)
const VIEW_META := "collide_view"   # (Engine meta: the view on)

var space := RID()
## key -> [body RID, parts: Array[[Shape3D, Transform3D]], centre: Vector3, revision: int (the view redraws a changed one)]
var bodies := {}
var _queue: Array = []      # [key, parts] waiting to be made
var _sync_t := 0.0
var _view_t := 0.0
var _shapes := {}           # (shared shapes by kind and size)
var _rev := 0


static func of(pl: Node) -> Node:
	if pl == null or not is_instance_valid(pl):
		return null
	var c := pl.get_node_or_null("Collide")
	if c == null:
		c = Node3D.new()
		c.name = "Collide"
		c.set_script(load("res://scripts/world/collide/collide.gd"))
		pl.add_child(c)
	return c


func _ready() -> void:
	_space()


func _space() -> RID:
	if not space.is_valid():
		space = PhysicsServer3D.space_create()
		PhysicsServer3D.space_set_active(space, false)   # (never stepped: static bodies, queries only)
	return space


func _exit_tree() -> void:
	for k in bodies:
		PhysicsServer3D.free_rid(bodies[k][0])
	bodies.clear()
	_queue.clear()
	if space.is_valid():
		PhysicsServer3D.free_rid(space)
		space = RID()


# --- Bodies -------------------------------------------------------------------------------------------------------------

## Body `key` set to `parts` ([[Shape3D, Transform3D planet-local], ...]) - made again if it was there.
## `layer`: 1, the world's (every push, floor and ceiling asks those); more bits for what's also asked for alone (ray()).
func put(key: String, parts: Array, layer := 1) -> void:
	drop(key)
	if parts.is_empty():
		return
	var b := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
	if layer != 1:
		PhysicsServer3D.body_set_collision_layer(b, layer)
	var c := Vector3.ZERO
	for p: Array in parts:
		PhysicsServer3D.body_add_shape(b, (p[0] as Shape3D).get_rid(), p[1])
		c += (p[1] as Transform3D).origin
	PhysicsServer3D.body_set_space(b, _space())
	_rev += 1
	bodies[key] = [b, parts, c / parts.size(), _rev]
	_view_dirty()


func drop(key: String) -> void:
	var e: Variant = bodies.get(key)
	if e != null:
		PhysicsServer3D.free_rid(e[0])
		bodies.erase(key)
		_view_dirty()


## Every body whose key begins with `prefix` dropped (a camp's parts: "camp:<key>/").
func drop_prefix(prefix: String) -> void:
	for k in bodies.keys():
		if str(k).begins_with(prefix):
			drop(k)


## A body's parts moved (a gate's leaf swinging): the same shapes, new transforms.
func move(key: String, xfs: Array) -> void:
	var e: Variant = bodies.get(key)
	if e == null:
		return
	for i in mini(xfs.size(), (e[1] as Array).size()):
		PhysicsServer3D.body_set_shape_transform(e[0], i, xfs[i])
		e[1][i][1] = xfs[i]
	_rev += 1
	e[3] = _rev
	_view_dirty()


func sphere(r: float) -> Shape3D:
	var k := "s%.2f" % r
	if not _shapes.has(k):
		var s := SphereShape3D.new()
		s.radius = maxf(0.05, snappedf(r, 0.01))
		_shapes[k] = s
	return _shapes[k]


func capsule(r: float, h: float) -> Shape3D:
	var k := "c%.2f/%.1f" % [r, h]
	if not _shapes.has(k):
		var s := CapsuleShape3D.new()
		s.radius = maxf(0.05, snappedf(r, 0.01))
		s.height = maxf(s.radius * 2.0, snappedf(h, 0.1))
		_shapes[k] = s
	return _shapes[k]


func box(size: Vector3) -> Shape3D:
	var q := size.snapped(Vector3(0.05, 0.05, 0.05)).max(Vector3(0.05, 0.05, 0.05))
	var k := "b%s" % q
	if not _shapes.has(k):
		var s := BoxShape3D.new()
		s.size = q
		_shapes[k] = s
	return _shapes[k]


## A frame whose y is `up` (planet-local), at `at`.
static func upright(at: Vector3, up: Vector3, yaw_dir := Vector3.ZERO) -> Transform3D:
	var u := up.normalized()
	var x := yaw_dir - u * yaw_dir.dot(u) if yaw_dir != Vector3.ZERO else Vector3.ZERO
	if x.length() < 1e-4:
		x = u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT)
	x = x.normalized()
	return Transform3D(Basis(x, u, x.cross(u)), at)


# --- Asking -------------------------------------------------------------------------------------------------------------

## How far (planet-local, sideways - the floor's height is floor()'s business) a body of radius `r` standing at `feet`
## must move to be out of every body here. Zero when it's clear. A few rounds: out of one, maybe into the next.
func push(feet: Vector3, r: float, height := BODY_H) -> Vector3:
	if bodies.is_empty():
		return Vector3.ZERO
	var st := PhysicsServer3D.space_get_direct_state(_space())
	var up := feet.normalized()
	var cap: CapsuleShape3D = _probe_shape(r, height)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1   # (the world's bodies only - not a ragdoll's bones (2) or its ground patch (4): ragdoll.gd)
	var total := Vector3.ZERO
	for round in 4:
		q.transform = upright(feet + total + up * (STEP + cap.height * 0.5), up)
		var hits: Array = st.collide_shape(q, 8)
		if hits.is_empty():
			break
		var best := Vector3.ZERO
		for i in range(0, hits.size() - 1, 2):
			var d: Vector3 = (hits[i + 1] as Vector3) - (hits[i] as Vector3)
			var side := d - up * d.dot(up)
			if side.length() < 1e-5:
				continue
			# (sideways only - so as far sideways as clears the depth along the contact: a rounded top leans the contact up)
			var k := side.normalized().dot(d.normalized())
			side = side.normalized() * minf(d.length() / maxf(k, 0.35), d.length() * 3.0)
			if side.length() > best.length():
				best = side
		if best.length() < 0.002:
			break
		total += best * 1.02
	return total


## The top of what's under `feet` (planet-local) no higher than a step over them - metres over the planet's radius
## (CosmosPlanet.radius `rad`), or -INF.
func floor_top(feet: Vector3, rad: float) -> float:
	if bodies.is_empty():
		return -INF
	var up := feet.normalized()
	var st := PhysicsServer3D.space_get_direct_state(_space())
	var q := PhysicsRayQueryParameters3D.create(feet + up * STEP, feet - up * 3.0, 1)
	var hit := st.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).dot(up) < WALKABLE:
		return -INF   # (nothing - or a side too steep to stand on: a wall, held off by push())
	return (hit["position"] as Vector3).length() - rad


## (Going up - a jump, the jet) How far over `feet` (planet-local) the underside of something above is, if it's within
## `head` of them - a roof, a deck, a beam: the head stops under it; else INF. A ray up the body from the knees (push()
## is sideways only: a flat roof met from under it has nothing to the side to push - you went up through it).
func ceiling(feet: Vector3, head: float) -> float:
	if bodies.is_empty():
		return INF
	var up := feet.normalized()
	var st := PhysicsServer3D.space_get_direct_state(_space())
	var q := PhysicsRayQueryParameters3D.create(feet + up * 0.5, feet + up * head, 1)
	var hit := st.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).dot(up) > -0.5:
		return INF   # (nothing - or a side, not an underside: a wall, push()'s)
	return ((hit["position"] as Vector3) - feet).dot(up)


## How far along from + dir * s (planet-local, dir's length 1) a ray first enters a body with a bit of `mask`, within
## `limit` - INF if none. One it starts inside of doesn't count.
func ray(from: Vector3, dir: Vector3, limit: float, mask: int) -> float:
	if bodies.is_empty() or limit <= 0.0:
		return INF
	var hit := PhysicsServer3D.space_get_direct_state(_space()).intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * limit, mask))
	return INF if hit.is_empty() else (hit["position"] as Vector3).distance_to(from)


func _probe_shape(r: float, height: float) -> Shape3D:
	var k := "q%.2f/%.2f" % [r, height]
	if not _shapes.has(k):
		var s := CapsuleShape3D.new()
		s.radius = r
		s.height = maxf(r * 2.0, height - STEP)
		_shapes[k] = s
	return _shapes[k]


# --- The near sweep: the planet's boulders and trunks as bodies round the walker ----------------------------------------

func _process(_delta: float) -> void:
	var pl := get_parent()
	var cw := pl.get_parent()
	while cw != null and not cw.has_method("walker_bumps"):
		cw = cw.get_parent()
	var w = cw.get("walker") if cw else null
	var here: bool = w != null and is_instance_valid(w) and w.get("planet") == pl and w.get("deck") == null
	_sync_t -= _delta
	if here and _sync_t <= 0.0:
		_sync_t = SYNC_S
		_near(pl, pl.to_local(w.global_position))
	var made := 0
	while not _queue.is_empty() and made < MAKE_PER_FRAME:
		var e: Array = _queue.pop_back()
		if not bodies.has(e[0]):
			put(e[0], e[1])
			made += 1
	_view_t -= _delta
	if Engine.get_meta("hull_view_busy", false):   # (a ship's view being made a slice a frame: every frame till done)
		Engine.set_meta("hull_view_busy", false)
		_view_t = 0.0
	if _view_t <= 0.0:
		_view_t = 0.5
		_view(w if here else null)


func _near(pl: Node, at: Vector3) -> void:
	var seen := {}
	var viewing: bool = Engine.get_meta(VIEW_META, false)
	for rk: Array in pl.rocks_near(at, VIEW_R if viewing else NEAR):   # (the view on: out to its radius, to be seen)
		var c: Vector3 = rk[0]
		var key := "r:%d,%d,%d" % [roundi(c.x * 8.0), roundi(c.y * 8.0), roundi(c.z * 8.0)]
		seen[key] = true
		if bodies.has(key):
			continue
		var r: float = rk[1]
		var h: float = rk[2] if rk.size() > 2 else r
		var up := c.normalized()
		if h > r * 2.0:   # (a trunk: a capsule up from its foot)
			_queue.append([key, [[capsule(r, h), upright(c + up * (h * 0.5), up)]]])
		elif h > STEP:   # (a boulder: a ball - its middle under the ground as much as it's sunk)
			_queue.append([key, [[sphere(r), Transform3D(Basis(), c)]]])
	for k in bodies.keys():
		if str(k).begins_with("r:") and not seen.has(k) and (bodies[k][2] as Vector3).distance_to(at) > (VIEW_R + 20.0 if viewing else DROP):
			drop(k)


# --- The view -----------------------------------------------------------------------------------------------------------

func _view_dirty() -> void:
	_view_t = minf(_view_t, 0.05)


## The view's materials (shared - Engine metas): the outline cyan, the fill a faint cyan, both seen through nothing.
static func _view_mat(line: bool) -> Material:
	var k := "collide_view_line2" if line else "collide_view_fill2"
	if not Engine.has_meta(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.25, 0.95, 1.0, 0.9) if line else Color(0.1, 0.7, 0.9, 0.12)
		m.no_depth_test = true   # (drawn over the scene, an X-ray: a shape lies on the very faces it copies - depth-tested
		                         #  they'd fight them (z-fighting); this way the hidden ones show too)
		m.render_priority = 1 if line else 0
		Engine.set_meta(k, m)
	return Engine.get_meta(k)


## Every body's shape near the walker drawn (Godot's debug mesh of the shape: its outline and a light fill).
func _view(w) -> void:
	var on: bool = Engine.get_meta(VIEW_META, false) and w != null
	var cw := get_parent().get_parent()
	while cw != null and not cw.has_method("walker_bumps"):
		cw = cw.get_parent()
	if on or not Engine.get_meta(VIEW_META, false):   # (the ships' hulls - their own grids; only the walker's world's
		load("res://scripts/world/collide/hull_view.gd").sync(cw, w, on, VIEW_R)   #  Collide keeps them - the others leave them be)
	var v := get_node_or_null("View")
	if not on:
		if v:
			v.queue_free()
		return
	if v == null:
		v = Node3D.new()
		v.name = "View"
		add_child(v)
	var at: Vector3 = get_parent().to_local(w.global_position)
	var moved := not v.has_meta("at") or (v.get_meta("at") as Vector3).distance_to(at) > VIEW_MOVE
	if moved:
		v.set_meta("at", at)
	var here: Vector3 = v.get_meta("at")   # (where it was drawn from: the parts within VIEW_R of there)
	var want := {}
	for k in bodies:
		if (bodies[k][1] as Array).any(func(p: Array) -> bool: return (p[1] as Transform3D).origin.distance_to(here) < VIEW_R):
			want[k] = true
	for ch in v.get_children():
		var k = ch.get_meta("key", "")
		if want.has(k) and int(ch.get_meta("rev", -1)) == int(bodies[k][3]) and not (moved and (bodies[k][1] as Array).size() > 1):
			want.erase(k)   # (drawn already, unchanged - a body of many parts drawn again as you move: its parts in range)
		else:
			ch.queue_free()
	for k in want:
		var holder := Node3D.new()
		holder.set_meta("key", k)
		holder.set_meta("rev", bodies[k][3])
		for p: Array in bodies[k][1]:
			if (p[1] as Transform3D).origin.distance_to(here) > VIEW_R:
				continue   # (only what's within VIEW_R)
			var mi := MeshInstance3D.new()
			mi.mesh = (p[0] as Shape3D).get_debug_mesh()
			for si in mi.mesh.get_surface_count():   # (Godot's debug colour is set only with the engine's "visible collision shapes" on - ours instead)
				mi.set_surface_override_material(si, _view_mat(mi.mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES))
			mi.transform = p[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
		v.add_child(holder)