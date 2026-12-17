extends Node3D
## A clutch of eggs (brood.gd): laid on the ground by a mother, each an egg the size her kind's are (a dragonfly's a
## few centimetres, a tyrannosaur's half a metre), shell coloured from her kind's markings; after its time (brood.gd
## hatch_s - game time) it hatches: the eggs split and tiny young come out beside it. Gone with the rest of life when
## you go far (its eggs still in its world's numbers - eco.gd - and hatching there). A child of its planet: it turns
## with its ground.
## No class_name (live reload): load("res://scripts/world/life/egg.gd").

const BROOD := "res://scripts/world/life/brood.gd"
const ECO := "res://scripts/world/life/eco.gd"
const GONE := 390.0   # m from you: gone (as the animals - cw_life's LIFE_GONE x 1.3)

static var _mesh: Mesh
static var _mats := {}

var cosmos: Node
var planet
var kind := {}
var count := 1
var laid := 0.0
var _check := 0.0


## A clutch of `n` of `k`'s eggs on `pl` at `at` (world).
static func lay(cosmos: Node, pl, k: Dictionary, at: Vector3, n: int) -> Node3D:
	var e: Node3D = (load("res://scripts/world/life/egg.gd") as GDScript).new()
	e.name = "Eggs"
	e.cosmos = cosmos
	e.planet = pl
	e.kind = k
	e.count = n
	e.laid = Galaxy.time
	pl.add_child(e)
	var d: Vector3 = pl.to_local(at).normalized()
	e.position = d * (float(pl.radius) + maxf(pl.shape.height(d), 0.0))
	var up := d
	var f := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	e.basis = Basis(f, up, f.cross(up)).orthonormalized()
	e._build()
	return e


## One egg's length (m) for `k`.
static func size_of(k: Dictionary) -> float:
	return clampf(0.05 + 0.02 * sqrt(maxf(float(k.get("hp", 30.0)), 1.0)), 0.06, 0.5)


func _build() -> void:
	if _mesh == null:
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 16
		s.rings = 8
		_mesh = s
	var id := str(kind.get("id", kind.get("name", "")))
	if not _mats.has(id):
		var m := StandardMaterial3D.new()
		var c2: Color = kind.get("c2", Color(0.9, 0.88, 0.8))
		m.albedo_color = Color(0.93, 0.9, 0.82).lerp(c2, 0.35)
		m.roughness = 0.45
		_mats[id] = m
	var L := size_of(kind)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(laid * 10.0) + count
	for i in count:
		var mi := MeshInstance3D.new()
		mi.name = "Egg%d" % i
		mi.mesh = _mesh
		mi.material_override = _mats[id]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * i / maxf(count, 1) + rng.randf() * 0.4
		var r := 0.0 if count == 1 else L * 0.75
		mi.position = Vector3(cos(a) * r, L * 0.36, sin(a) * r)
		mi.scale = Vector3(L * 0.72, L, L * 0.72)
		mi.rotation = Vector3(rng.randf_range(1.1, 1.5), a, 0.0)   # (lying on their sides, every way)
		add_child(mi)


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 1.0
	var B: GDScript = load(BROOD)
	var f: Node3D = cosmos.focus() if cosmos and cosmos.has_method("focus") else null
	if f == null or not is_instance_valid(planet) or f.global_position.distance_to(global_position) > GONE:
		queue_free()   # (the world's numbers keep them)
		return
	if Galaxy.time - laid < B.hatch_s(kind):
		return
	# (hatched: the young out beside the shells - counted as hatched in the world's numbers)
	var eco: GDScript = load(ECO)
	var kinds: Array = cosmos.fauna_of(planet)
	var mother: Node3D = null
	var bd := 40.0
	for x in cosmos.creatures:
		if is_instance_valid(x) and not x.dead and str(x.get_meta("sex", "")) == "f" and B.same(x.kind, kind):
			var d: float = x.global_position.distance_to(global_position)
			if d < bd:
				bd = d
				mother = x
	for i in count:
		eco.hatched(planet, kinds, kind)
		var at := global_position + global_basis.x.rotated(global_basis.y, TAU * i / maxf(count, 1)) * (size_of(kind) * 1.5 + 0.2)
		var b: Node3D = B.spawn(cosmos, kind, planet, at, 0.0)
		if b and mother:
			b.set_meta("mother", mother)
	queue_free()
