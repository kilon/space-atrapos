extends TestCase
## The effects' meshes as ECurve quad cages (fx_ec.gd - track D8; the Engine meta "fx_ec", off by default): a glow's
## card, the spells' arcs, beam and dome, gas-giant lightning, the star's body and glows, the solar storm's draw passes,
## the twister's funnel, the weather's streaks, flakes and bolts, the far trees' impostor cards, the plumes' cones and
## the hyperspace tube - each valid quads, every object neutral, the same vertex channels the shaders read and the same
## bounds as the old mesh; with the switch off the old meshes as they were.

const FX := preload("res://scripts/world/fx/fx_ec.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const SPELL := "res://scripts/world/looks/spell_look.gd"
const THRUST := preload("res://scripts/world/models/ship_thrusters.gd")
const TUNNEL := preload("res://scripts/world/space/hyper_tunnel.gd")


func teardown() -> void:
	FX.set_on(false)


## [old, ec] of `fn` (called once with the switch off, once on).
func _both(fn: Callable) -> Array:
	FX.set_on(false)
	var a: Variant = fn.call()
	FX.set_on(true)
	var b: Variant = fn.call()
	FX.set_on(false)
	return [a, b]


func _arrays(v: Variant) -> Array:
	if v is Mesh:
		return (v as Mesh).surface_get_arrays(0)
	return v


## The channels a mesh has (index and tangents left out: the effects' shaders read none of them).
func _channels(v: Variant) -> Array:
	var a := _arrays(v)
	var out: Array = []
	for k in Mesh.ARRAY_MAX:
		if k != Mesh.ARRAY_INDEX and k != Mesh.ARRAY_TANGENT and a[k] != null and (a[k] as Variant) is not Object:
			if (a[k] is PackedVector3Array or a[k] is PackedVector2Array or a[k] is PackedColorArray or a[k] is PackedFloat32Array) and a[k].size() > 0:
				out.append(k)
	return out


func _aabb(v: Variant) -> AABB:
	var vs: PackedVector3Array = _arrays(v)[Mesh.ARRAY_VERTEX]
	var b := AABB(vs[0], Vector3.ZERO)
	for p in vs:
		b = b.expand(p)
	return b


## The same contract: the same channels, the bounds within `tol` (of the old's size), every ECurve object valid.
func _same(pair: Array, tag: String, tol := 0.03) -> void:
	check_eq(_channels(pair[1]), _channels(pair[0]), tag + ": the same vertex channels")
	var a := _aabb(pair[0])
	var b := _aabb(pair[1])
	var s := maxf(a.size.length(), 1e-6)
	check(a.position.distance_to(b.position) <= tol * s and a.end.distance_to(b.end) <= tol * s,
		"%s: bounds %s vs old %s" % [tag, b, a])
	if pair[1] is Resource:
		_valid(FX.objects_of(pair[1]), tag)


func _valid(objs: Array, tag: String) -> void:
	check(not objs.is_empty(), tag + ": carries its ECurve objects")
	for o: Dictionary in objs:
		check_eq(ECO.validate(o), "", tag + ": a valid quad cage")
		check_eq(int(o.get("state", 0)), ECO.NEUTRAL, tag + ": neutral")


func test_card_is_quadmeshs() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 1)
	FX.set_on(true)
	_same([q, FX.card(Vector2(2, 1))], "card", 0.001)
	var uv: PackedVector2Array = _arrays(FX.card(Vector2(2, 1)))[Mesh.ARRAY_TEX_UV]
	var vs: PackedVector3Array = _arrays(FX.card(Vector2(2, 1)))[Mesh.ARRAY_VERTEX]
	for i in vs.size():   # (UV (0, 0) at the top left, as QuadMesh's)
		check(uv[i].is_equal_approx(Vector2(0.0 if vs[i].x < 0 else 1.0, 0.0 if vs[i].y > 0 else 1.0)), "card: UV of corner %d" % i)


func test_spells() -> void:
	var L: GDScript = load(SPELL)
	var arc := func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		return L.call("arc_mesh", Vector3(-3, 1.2, 0), Vector3(3, 1.0, 0), Vector3(0, 1.5, 8), rng, 0.09)
	_same(_both(arc), "spell arc", 0.06)
	_same(_both(func() -> ArrayMesh: return L.call("beam_mesh", Vector3(-3, 2.2, 0), Vector3(3, 2.2, 0), Vector3(0, 1.5, 8), 0.22)), "beam")
	var dome := _both(func() -> Mesh: return L.call("dome_mesh"))
	check(_aabb(dome[1]).position.y >= -1e-4 and absf(_aabb(dome[1]).end.y - 1.0) < 1e-3, "dome: a hemisphere y 0..1")
	check(_channels(dome[1]).has(Mesh.ARRAY_NORMAL), "dome: normals (its fresnel)")
	_valid(FX.objects_of(dome[1]), "dome")
	FX.set_on(true)
	var root: Node3D = L.call("build", 3, {})
	check_eq(FX.check(root.get_meta("ec_model")), "", "spells: the model valid")
	root.free()


func test_gas_lightning() -> void:
	for kind in GasLightningLook.KINDS:
		var p := _both(func() -> Dictionary: return GasLightningLook.build(11, {"kind": kind}))
		_same([p[0]["arrays"], p[1]["arrays"]], "lightning " + kind, 0.01)
		check_eq(p[1]["made"], p[0]["made"], kind + ": the same segments and branches")
		check_eq(FX.check(p[1]["model"]), "", kind + ": the model valid")


func test_star() -> void:
	var p := _both(func() -> Node3D: return StarLook.build(0, {"radius": 100.0}))
	for part in ["Body", "Halo", "Glare"]:
		var a: MeshInstance3D = p[0].get_node(part)
		var b: MeshInstance3D = p[1].get_node(part)
		var ba := a.transform * a.mesh.get_aabb()
		var bb := b.transform * b.mesh.get_aabb()
		check(ba.position.distance_to(bb.position) < ba.size.length() * 0.02 and ba.end.distance_to(bb.end) < ba.size.length() * 0.02,
			"star %s: placed bounds %s vs old %s" % [part, bb, ba])
	check_eq(FX.check(p[1].get_meta("ec_model")), "", "star: the model valid")
	p[0].free()
	p[1].free()


func test_twister_and_weather() -> void:
	_same(_both(func() -> ArrayMesh: return TwisterLook.funnel_mesh({"segments": 20})), "twister funnel", 0.01)
	_same(_both(func() -> ArrayMesh: return WeatherLook.rain_mesh()), "rain streak", 0.001)
	_same(_both(func() -> ArrayMesh: return WeatherLook._rain_mesh_of({"strips": 2})), "rain streak (3 strips)", 0.001)
	var bolt := func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		return WeatherLook.bolt_mesh(Vector3(0, 300, 0), Vector3(20, 0, 0), Vector3(0, 10, 200), rng)
	_same(_both(bolt), "weather bolt", 0.06)
	var snow := _both(func() -> GPUParticles3D: return WeatherLook.make_particles("snow"))
	_same([snow[0].draw_pass_1, snow[1].draw_pass_1], "snow flake card", 0.001)
	check(snow[1].draw_pass_1.surface_get_material(0) != null, "snow: its card carries the flake material")
	snow[0].free()
	snow[1].free()


func test_impostor_cards() -> void:
	var p := _both(func() -> Array: return FloraLods.impostor_arrays())
	_same(p, "impostor", 0.001)
	check_eq((p[1][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, 4, "impostor: two cards, four triangles")
	var u2a: Array = Array(p[0][Mesh.ARRAY_TEX_UV2])
	for q: Vector2 in p[1][Mesh.ARRAY_TEX_UV2]:
		check(u2a.any(func(x: Vector2) -> bool: return x.is_equal_approx(q)), "impostor: UV2 %s one of the old's" % q)


func test_cones_and_tunnel() -> void:
	_same(_both(func() -> ArrayMesh: return THRUST.cone()), "thruster cone", 0.01)
	_same(_both(func() -> ArrayMesh: return CosmosNpcShip._plume_cone()), "plume cone", 0.01)
	_same(_both(func() -> ArrayMesh: return TUNNEL.tube_mesh()), "hyperspace tube", 0.01)


func test_solar_storm() -> void:
	var noise := ImageTexture3D.new()
	var p := _both(func() -> Node3D: return SolarStormLook.build(0, {"noise": noise}))
	_same([(p[0].get_node("Stream") as GPUParticles3D).draw_pass_1, (p[1].get_node("Stream") as GPUParticles3D).draw_pass_1], "solar stream", 0.001)
	check(p[1].get_node("Stream") is GPUParticles3D and p[1].get_node("Glints") is GPUParticles3D, "storm: the particles stay particles")
	check_eq(FX.check(p[1].get_meta("ec_model")), "", "storm: the model valid")
	p[0].free()
	p[1].free()


func test_switch_off_is_the_old() -> void:
	FX.set_on(false)
	check(load(SPELL).call("dome_mesh") is SphereMesh, "off: the dome a SphereMesh")
	var star := StarLook.build(0, {})
	check((star.get_node("Body") as MeshInstance3D).mesh is SphereMesh and (star.get_node("Halo") as MeshInstance3D).mesh is QuadMesh, "off: the star as before")
	star.free()
	check(FloraLods.impostor_arrays()[Mesh.ARRAY_TEX_UV2] != null, "off: the impostor arrays")


func test_timings() -> void:
	FX.set_on(true)
	var L: GDScript = load(SPELL)
	var rng := RandomNumberGenerator.new()
	var t := Time.get_ticks_usec()
	for i in 10:
		L.call("arc_mesh", Vector3(-6, 1, 0), Vector3(6, 1, 0), Vector3(0, 1.5, 8), rng, 0.09)
	var arc_us := (Time.get_ticks_usec() - t) / 10
	t = Time.get_ticks_usec()
	GasLightningLook.build(3, {"kind": "crawler"})
	var bolt_us := Time.get_ticks_usec() - t
	FX.clear()
	t = Time.get_ticks_usec()
	FX.sphere_rec(3, 3, "fx.glow").arrays(["normal", "face_uv2"])
	var star_us := Time.get_ticks_usec() - t
	t = Time.get_ticks_usec()
	TwisterLook.funnel_mesh({"segments": 48})
	var funnel_us := Time.get_ticks_usec() - t
	print("  fx_ec timings: spell arc %d us, crawler bolt %d us, star body (54 faces L3) %d us, funnel %d us" % [arc_us, bolt_us, star_us, funnel_us])
	check_lt(arc_us, 8000.0, "a spell arc remade in under 8 ms")
