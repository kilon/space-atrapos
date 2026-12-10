extends TestCase
## The wheel's zoom into first person (CosmosCam): flying, a notch in past the nearest puts you in the pilot's seat -
## the cockpit round you, the view turning with the ship, its lamps on; a notch out, behind the ship again. On foot,
## through your own eyes (the head hidden, the body facing the view; aiming from there); a notch out, over the
## shoulder. And the cockpits' panorama: from the pilot's eyes most of the view ahead is glass - your ship's and
## every empire's - with nothing opaque at the eyes (the camera never in a wall).

var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""


func _cosmos(sid := "atrapos") -> Cosmos:
	Galaxy.current_system = sid
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _wheel(cam: CosmosCam, up: bool, n := 1) -> void:
	for i in n:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = true
		cam._unhandled_input(e)


func test_wheel_into_the_cockpit_and_out() -> void:
	var c := await _cosmos()
	var cam := c.cam
	var ship := c.ship
	for k in 60:
		if ship.parts_in(true):
			break
		await _frames(1)
	cam.zoom = 1.0
	_wheel(cam, true, 3)
	check(not cam.first_person(), "a few notches in: still behind the ship (zoom %.2f)" % cam.zoom)
	_wheel(cam, true, 20)
	check(cam.first_person() and cam.in_cockpit(), "in past the nearest: the pilot's seat")
	check(is_equal_approx(cam.zoom, CosmosCam.ZOOM_MIN), "the zoom held at its nearest (%.2f)" % cam.zoom)
	await _frames(3)
	var eye := ship.global_transform * ShipInteriorLook.PILOT_EYE
	check(cam.global_position.distance_to(eye) < 0.05, "the camera at the pilot's eyes (%.2f m off)" % cam.global_position.distance_to(eye))
	check((-cam.global_basis.z).dot(-ship.global_basis.z) > 0.98, "looking ahead, along the ship")
	check(cam.near <= 0.06, "a near plane for the cockpit close round you (%.2f)" % cam.near)
	check(ship.interior._lit and not bool(ship.interior.get_meta("labels", false)), "the cockpit's lamps on, seated in it - no terminals' names in the view")
	# The view turns with the ship - no lag.
	ship.rotate_object_local(Vector3.UP, 0.6)
	cam.follow(1.0 / 60.0)
	check((-cam.global_basis.z).dot(-ship.global_basis.z) > 0.98, "turned with the ship at once")
	check(cam.global_position.distance_to(ship.global_transform * ShipInteriorLook.PILOT_EYE) < 0.05, "still in the seat")
	# A notch out: behind it again.
	_wheel(cam, false)
	check(not cam.first_person(), "a notch out: out of the cockpit")
	await _frames(20)
	var back := ship.to_local(cam.global_position)
	check(back.z > 8.0, "behind the ship again (%.1f m aft of its middle)" % back.z)
	check(ship.interior._lit and not bool(ship.interior.get_meta("labels", false)), "at the controls: the bridge lit behind its glass, no terminals' names")
	c.queue_free()
	await _frames(2)


func test_wheel_into_your_own_eyes_on_foot() -> void:
	var c := await _cosmos()
	var i := 0
	for k in c.planets.size():
		if (c.planets[k] as CosmosPlanet).shape.sea == 1:
			i = k
			break
	c.warp_to(i, 40.0, 0.0, 0.0, c.land_up(i))
	c.land()
	for k in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	var w := c.walker
	var cam := c.cam
	check(w != null and cam.walker == w, "on foot: the camera on you")
	cam.foot_zoom = 1.0
	_wheel(cam, true, 2)
	check(not cam.first_person(true), "a couple of notches in: over the shoulder still")
	_wheel(cam, true, 20)
	check(cam.first_person(true), "in past the nearest: through your own eyes")
	w.heading = (w.heading + w.heading.cross(w.up()) * 0.8).normalized()   # (the view turned: the body turns with it)
	await _frames(6)
	var u := w.up()
	var head := w.global_position + u * 1.6
	check(cam.global_position.distance_to(head) < 0.45, "the camera at the head (%.2f m from it)" % cam.global_position.distance_to(head))
	check(w.facing.dot(w.heading) > 0.98, "the body facing where you look")
	var sk: Skeleton3D = w.find_child("Skeleton3D", true, false)
	if sk:
		var hb := sk.find_bone("head")
		check(hb >= 0 and sk.get_bone_pose_scale(hb).x < 0.01, "the head hidden - never in the view")
	var aim: Array = c.aim()
	var to: Vector3 = (aim[1] as Vector3) - cam.global_position
	check(to.normalized().dot(-cam.global_basis.z) > 0.99, "aiming from your eyes, where you look")
	_wheel(cam, false)
	check(not cam.first_person(true), "a notch out: over the shoulder again")
	await _frames(20)
	check(cam.global_position.distance_to(head) > 1.0, "the camera back behind you (%.2f m)" % cam.global_position.distance_to(head))
	if sk:
		check(sk.get_bone_pose_scale(sk.find_bone("head")).x > 0.99, "the head back")
	c.queue_free()
	await _frames(2)


# --- The panorama: rays from the pilot's eyes -------------------------------------------------------

## Of the rays ahead from `eye` (a fan: round to either side, a little down to well up), the share whose first
## hit is glass (or nothing); and the nearest opaque thing's distance in any direction.
func _view(eye: Vector3, opaque: Array, glass: Array) -> Array:
	var om := _tm(opaque)
	var gm := _tm(glass)
	var n := 0
	var clear := 0
	for yi in 13:
		for pk in 6:
			var yaw := deg_to_rad(-60.0 + 10.0 * yi)
			var pitch := deg_to_rad(-6.0 + 10.0 * pk)
			var dir := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
			var ho: Dictionary = om.intersect_ray(eye, dir) if om else {}
			var hg: Dictionary = gm.intersect_ray(eye, dir) if gm else {}
			var d_o := (ho["position"] as Vector3).distance_to(eye) if not ho.is_empty() else INF
			var dg := (hg["position"] as Vector3).distance_to(eye) if not hg.is_empty() else INF
			n += 1
			if dg < d_o or d_o == INF:
				clear += 1
	var near := INF
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				if x == 0 and y == 0 and z == 0:
					continue
				var h: Dictionary = om.intersect_ray(eye, Vector3(x, y, z).normalized())
				if not h.is_empty():
					near = minf(near, (h["position"] as Vector3).distance_to(eye))
	return [float(clear) / n, near]


func _tm(arrays: Array) -> TriangleMesh:
	var faces := PackedVector3Array()
	for a: Array in arrays:
		if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
			continue
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix = a[Mesh.ARRAY_INDEX]
		if ix != null and (ix as PackedInt32Array).size() > 0:
			for k in (ix as PackedInt32Array):
				faces.append(vs[k])
		else:
			faces.append_array(vs)
	if faces.is_empty():
		return null
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	return tm


func test_your_cockpit_is_a_panorama() -> void:
	var hull: Dictionary = CosmosShip.hull_arrays()
	var rooms: Array = ShipInteriorLook.dress()
	var v: Array = _view(ShipInteriorLook.PILOT_EYE, [hull["full"], rooms], [hull["glass"]])
	check(v[0] >= 0.75, "from the pilot's seat most of the view ahead is through the glass (%d%%)" % roundi(v[0] * 100.0))
	check(v[1] > 0.12, "nothing opaque at the pilot's eyes (the nearest %.2f m)" % v[1])


func test_empire_cockpits_are_panoramas() -> void:
	for emp in ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates", ""]:
		for big in [false, true]:
			var dz: Dictionary = EmpireHulls.design(emp, big, 0, EmpireHulls.BIG if big else EmpireHulls.SMALL)
			var eye = dz["lay"].get("pilot")
			check(eye is Vector3, "%s %s: a pilot's seat" % [emp, "big" if big else "small"])
			if not eye is Vector3:
				continue
			var v: Array = _view(eye, [dz["full"]] + ([dz["cockpit"]] if (dz.get("cockpit", []) as Array).size() > 0 else []), [dz["glass"]])   # (its seats and console too)
			check(v[0] >= 0.6, "%s %s: most of the view ahead through the canopy (%d%%)" % [emp, "big" if big else "small", roundi(v[0] * 100.0)])
			check(v[1] > 0.1, "%s %s: nothing opaque at the pilot's eyes (%.2f m)" % [emp, "big" if big else "small", v[1]])
