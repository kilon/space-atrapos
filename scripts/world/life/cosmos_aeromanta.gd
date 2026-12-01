class_name CosmosAeromanta
extends RefCounted
## The aeromanta (CosmosFauna "aeromanta", kind "model": "aeromanta") - a manta
## ray of the sky, its own model, not the generic flyer: one shared mesh of one
## surface (one draw call) - its model, art/models/fauna/aeromanta.glb (ECurve
## solids - on 2026-12-01 made it; edited in Morpheas's modelling):
##  - the disc: a broad diamond that IS the wings - a closed loft across the span,
##    each station an airfoil (blunt rounded leading edge, thick over the body,
##    thinning to the falcate tips; the back domed, the belly flatter), its
##    leading edges curved and swept back, its trailing edge concave;
##  - the cephalic fins (two scrolled lobes forward of the wide mouth), eyes at the
##    head's sides, a small dorsal fin, the pelvic fins either side of the tail's
##    root, the long thin whip tail (UV2.x: how far along it, 0 off it).
## COLOR: g the eyes, b the cephalic and pelvic fins. The skin, its gill slits, the
## mouth, the back's pale shoulder marks and the belly's spots are the shader's
## (aeromanta.gdshader), which also moves it: waves travelling from the body out
## to the tips (`phase`, `wave`), the tail rippling and trailing a turn (`bend`).
## Unit space: CosmosCreature scales it by the species' size; forward is -z.

const SHADER := preload("res://shaders/world/aeromanta.gdshader")
const SPAN := 1.45          # (half the wingspan)
const TAIL := 1.9           # (the whip tail's length)

const MODEL := "res://art/models/fauna/aeromanta.glb"

static var _mesh: ArrayMesh


## Its model read on a worker now (FaunaModels: art/models/fauna/aeromanta.glb - edited in Morpheas's modelling).
static func start() -> void:
	if _mesh == null:
		FaunaModels.start(MODEL)


static func is_ready() -> bool:
	return _mesh != null or FaunaModels.is_ready(MODEL)


## The shared mesh (waits for its model if it's still being read).
static func mesh() -> ArrayMesh:
	if _mesh == null:
		var arr: Array = (FaunaModels.arrays(MODEL) as Array)[0]
		var m := FaunaModels.mesh_of(arr)
		LodKit.later(m, [arr])   # (its levels of detail - LodKit)
		m.custom_aabb = AABB(Vector3(-SPAN - 0.2, -0.6, -1.0), Vector3(SPAN * 2.0 + 0.4, 1.2, TAIL + 1.8))   # (the waves and the tail inside)
		_mesh = m
	return _mesh


## (A save in Morpheas) Its model read again for the next aeromanta made.
static func forget() -> void:
	_mesh = null
	FaunaModels.forget(MODEL)


## Its own material (its hit flash, its waves).
static func material(c1: Color, c2: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("span", SPAN)
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	return m
