extends TestCase
## The effects' meshes as ECurve quad cages (fx_ec.gd - track D8, always on since S7): a glow's
## card, the spells' arcs, beam and dome, gas-giant lightning, the star's body and glows, the solar storm's draw passes,
## the twister's funnel, the weather's streaks, flakes and bolts, the far trees' impostor cards, the plumes' cones and
## the hyperspace tube - each valid quads, every object neutral, the same vertex channels the shaders read and the same
## bounds as the old mesh; the cages have few points (rings of 8, level-0 cards).

const FX := preload("res://scripts/world/fx/fx_ec.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const SPELL := "res://scripts/world/looks/spell_look.gd"
const THRUST := preload("res://scripts/world/models/ship_thrusters.gd")
const TUNNEL := preload("res://scripts/world/space/hyper_tunnel.gd")



## (The game builds plain meshes; these tests are of the cages - ec_edited.gd: on, as in Morpheas.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _arrays(v: Variant) -> Array:
	if v is Mesh:
		return (v as Mesh).surface_get_arrays(0)
	return v


func _has(v: Variant, k: int) -> bool:
	var a := _arrays(v)
	return a[k] != null and (a[k] as Variant).size() > 0


func _aabb(v: Variant) -> AABB:
	var vs: PackedVector3Array = _arrays(v)[Mesh.ARRAY_VERTEX]
	var b := AABB(vs[0], Vector3.ZERO)
	for p in vs:
		b = b.expand(p)
	return b


## The mesh has the channels asked (Mesh.ARRAY_* list), its bounds are `box` (within `tol` of its size) when given, and
## every ECurve object it carries is a valid neutral quad cage.
func _same(v: Variant, tag: String, chans: Array, box := AABB(), tol := 0.03) -> void:
	for k: int in chans:
		check(_has(v, k), "%s: channel %d" % [tag, k])
	if box.size != Vector3.ZERO:
		var b := _aabb(v)
		var s := maxf(box.size.length(), 1e-6)
		check(b.position.distance_to(box.position) <= tol * s and b.end.distance_to(box.end) <= tol * s,
			"%s: bounds %s vs %s" % [tag, b, box])
	if v is Resource:
		_valid(FX.objects_of(v), tag)


func _valid(objs: Array, tag: String) -> void:
	check(not objs.is_empty(), tag + ": carries its ECurve objects")
	for o: Dictionary in objs:
		check_eq(ECO.validate(o), "", tag + ": a valid quad cage")
		check_eq(int(o.get("state", 0)), ECO.NEUTRAL, tag + ": neutral")


## Points in a mesh's cage(s).
func _points(v: Variant) -> int:
	var n := 0
	for o: Dictionary in FX.objects_of(v):
		n += (o["p"] as PackedVector3Array).size()
	return n


func test_card_is_a_quad() -> void:
	var m := FX.card(Vector2(2, 1))
	_same(m, "card", [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV], AABB(Vector3(-1, -0.5, 0), Vector3(2, 1, 0)), 0.001)
	check_eq(_points(m), 4, "card: four points, one face")
	var uv: PackedVector2Array = _arrays(m)[Mesh.ARRAY_TEX_UV]
	var vs: PackedVector3Array = _arrays(m)[Mesh.ARRAY_VERTEX]
	for i in vs.size():   # (UV (0, 0) at the top left, as QuadMesh's)
		check(uv[i].is_equal_approx(Vector2(0.0 if vs[i].x < 0 else 1.0, 0.0 if vs[i].y > 0 else 1.0)), "card: UV of corner %d" % i)


func test_spells() -> void:
	var L: GDScript = load(SPELL)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_same(L.call("arc_mesh", Vector3(-3, 1.2, 0), Vector3(3, 1.0, 0), Vector3(0, 1.5, 8), rng, 0.09), "spell arc", [Mesh.ARRAY_TEX_UV])
	_same(L.call("beam_mesh", Vector3(-3, 2.2, 0), Vector3(3, 2.2, 0), Vector3(0, 1.5, 8), 0.22), "beam", [Mesh.ARRAY_TEX_UV])
	var dome: Mesh = L.call("dome_mesh")
	check(_aabb(dome).position.y >= -1e-4 and absf(_aabb(dome).end.y - 1.0) < 1e-3, "dome: a hemisphere y 0..1")
	_same(dome, "dome", [Mesh.ARRAY_NORMAL])
	var root: Node3D = L.call("build", 3, {})
	check_eq(FX.check(root.get_meta("ec_model")), "", "spells: the model valid")
	root.free()


func test_gas_lightning() -> void:
	for kind in GasLightningLook.KINDS:
		var p: Dictionary = GasLightningLook.build(11, {"kind": kind})
		var a: Array = p["arrays"]
		for k in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			check(a[k] != null and (a[k] as Variant).size() > 0, "lightning %s: channel %d" % [kind, k])
		check(int(p["made"]["segments"]) > 5, kind + ": segments")
		check_eq(FX.check(p["model"]), "", kind + ": the model valid")


func test_star() -> void:
	var star := StarLook.build(0, {"radius": 100.0})
	var body := (star.get_node("Body") as MeshInstance3D)
	var bb := body.transform * body.mesh.get_aabb()
	check(absf(bb.size.x - 200.0) < 4.0, "star body about 200 m across: %s" % bb)
	check(star.get_node("Halo") is MeshInstance3D and star.get_node("Glare") is MeshInstance3D, "star: the glows")
	_valid(FX.objects_of(body.mesh), "star body")
	check_eq(FX.check(star.get_meta("ec_model")), "", "star: the model valid")
	star.free()


func test_twister_and_weather() -> void:
	var fn: ArrayMesh = TwisterLook.funnel_mesh({"segments": 20})
	_same(fn, "twister funnel", [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2])
	var fd: ArrayMesh = TwisterLook.funnel_mesh()
	_same(fd, "twister funnel (the game's)", [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2])
	check_lt(float(_points(fd)), 300.0, "funnel: the cage's points (3 shells of rings of 8)")
	print("funnel aabb ", _aabb(fd))
	_same(WeatherLook.rain_mesh(), "rain streak", [], AABB(Vector3(-0.0045, -0.45, -0.0045), Vector3(0.009, 0.9, 0.009)), 0.001)
	_same(WeatherLook._rain_mesh_of({"strips": 2}), "rain streak (3 strips)", [])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_same(WeatherLook.bolt_mesh(Vector3(0, 300, 0), Vector3(20, 0, 0), Vector3(0, 10, 200), rng), "weather bolt", [])
	var snow := WeatherLook.make_particles("snow")
	_same(snow.draw_pass_1, "snow flake card", [Mesh.ARRAY_TEX_UV])
	check(snow.draw_pass_1.surface_get_material(0) != null, "snow: its card carries the flake material")
	snow.free()


func test_impostor_cards() -> void:
	var a: Array = FloraLods.impostor_arrays()
	check_eq((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, 4, "impostor: two cards, four triangles")
	check(a[Mesh.ARRAY_TEX_UV2] != null and a[Mesh.ARRAY_COLOR] != null, "impostor: UV2 and colour")


func test_cones_and_tunnel() -> void:
	var c: ArrayMesh = THRUST.cone()
	_same(c, "thruster cone", [Mesh.ARRAY_TEX_UV], AABB(Vector3(-1, -1, 0), Vector3(2, 2, 1)), 0.02)
	check_lt(float(_points(c)), 40.0, "cone: a ring of 8, a tiny ring and its cap")
	_same(CosmosNpcShip._plume_cone(), "plume cone", [Mesh.ARRAY_TEX_UV], AABB(Vector3(-1, -1, 0), Vector3(2, 2, 1)), 0.02)
	var t: ArrayMesh = TUNNEL.tube_mesh()
	_same(t, "hyperspace tube", [Mesh.ARRAY_TEX_UV])
	check_lt(float(_points(t)), 40.0, "tube: three rings of 8 and a cap")


func test_tubes_and_balls() -> void:
	var tb: ArrayMesh = FX.tube(8, 0.35, 0.35, 1.0, 0, true)
	_same(tb, "beam tube", [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV], AABB(Vector3(-0.35, -0.5, -0.35), Vector3(0.7, 1.0, 0.7)), 0.01)
	var ball: ArrayMesh = FX.ball(2.0, 2, 1)
	_same(ball, "ball", [Mesh.ARRAY_NORMAL], AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0), 0.03)
	check_eq(_points(ball), 26, "ball: a cube-sphere cage of 26 points")
	var sh: Mesh = CosmosWalker.shield_mesh()
	check(absf(_aabb(sh).size.x - 2.0) < 0.05, "walker shield: radius 1 %s" % _aabb(sh))


func test_solar_storm() -> void:
	var noise := ImageTexture3D.new()
	var n: Node3D = SolarStormLook.build(0, {"noise": noise})
	_same((n.get_node("Stream") as GPUParticles3D).draw_pass_1, "solar stream", [])
	check(n.get_node("Stream") is GPUParticles3D and n.get_node("Glints") is GPUParticles3D, "storm: the particles stay particles")
	check_eq(FX.check(n.get_meta("ec_model")), "", "storm: the model valid")
	n.free()


func test_timings() -> void:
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
