class_name CosmosDragonfly
extends RefCounted
## The dragonfly (CosmosFauna "dragonfly", kind "model": "dragonfly") - its own
## model, not the generic flyer: a true Anisoptera at the species' size, in one
## shared mesh of two surfaces (one draw call each, every dragonfly the same mesh) -
## its model, art/models/fauna/dragonfly.glb (ECurve solids - on 2026-12-01
## made it; edited in Morpheas's modelling), read on a worker:
##  - the body: a head that is mostly two wrap-around compound eyes (their facets
##    drawn by the shader from UV2), a face, short antennae; a robust slanted
##    thorax; six thin jointed legs folded forward under it; a long abdomen of ten
##    tapering segments (UV.x: how far along it - its flex; UV.y: segment + place
##    in it - the joints and spots); the claspers at its tip. COLOR: r eye, g dark
##    chitin, b thorax. Metallic and iridescent (dragonfly.gdshader).
##  - the wings: four long narrow ones, the hind pair broader at the base, glassy,
##    veined, a dark stigma near each tip (dragonfly_wing.gdshader); UV: (along
##    the span, across the chord), UV2: (side, 0 fore / 1 hind) - the shader beats
##    them round their hinges, fore and hind out of phase.
## Unit space: CosmosCreature scales it by the species' size; forward is -z.

const BODY_SHADER := preload("res://shaders/world/dragonfly.gdshader")
const WING_SHADER := preload("res://shaders/world/dragonfly_wing.gdshader")
const WING_LEN := 0.9
const FORE_HINGE := Vector3(0.028, 0.112, -0.44)
const HIND_HINGE := Vector3(0.028, 0.106, -0.335)
const ABDOMEN := [0.045, 0.092, 0.122, 0.12, 0.118, 0.116, 0.112, 0.1, 0.08, 0.06]   # (the ten segments' lengths)
const ABD_START := -0.275
const ABD_END := 0.8

const MODEL := "res://art/models/fauna/dragonfly.glb"

static var _mesh: ArrayMesh


## Its model read on a worker now (FaunaModels: art/models/fauna/dragonfly.glb - edited in Morpheas's modelling).
static func start() -> void:
	if _mesh == null:
		FaunaModels.start(MODEL, "wings")


static func is_ready() -> bool:
	return _mesh != null or FaunaModels.is_ready(MODEL, "wings")


## The shared mesh - the body, the wings (the parts named "Wing...") - waiting for its model if it's still being read.
static func mesh() -> ArrayMesh:
	if _mesh == null:
		var two: Array = FaunaModels.arrays(MODEL, "wings")
		var m := ArrayMesh.new()
		for a: Array in two:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.set_meta("arrays", two[0])
		LodKit.later(m, two)   # (its levels of detail - LodKit)
		m.custom_aabb = AABB(Vector3(-1.0, -0.4, -0.9), Vector3(2.0, 1.2, 1.9))   # (the beating wings inside)
		_mesh = m
	return _mesh


## (A save in Morpheas) Its model read again for the next dragonfly made.
static func forget() -> void:
	_mesh = null
	FaunaModels.forget(MODEL)


## Its two materials, one dragonfly's own (its hit flash, its wings' beat): [body, wings].
static func materials(c1: Color, c2: Color) -> Array:
	var b := ShaderMaterial.new()
	b.shader = BODY_SHADER
	b.set_shader_parameter("c1", c1)
	b.set_shader_parameter("c2", c2)
	b.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	var w := ShaderMaterial.new()
	w.shader = WING_SHADER
	w.set_shader_parameter("tint", c2)
	w.set_shader_parameter("stigma", c1.darkened(0.6))
	w.set_shader_parameter("fore_hinge", FORE_HINGE)
	w.set_shader_parameter("hind_hinge", HIND_HINGE)
	return [b, w]
