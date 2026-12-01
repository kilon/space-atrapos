class_name DepositsLook
extends RefCounted
## The mineral deposits' look (CosmosDeposits stands them on the ground): two
## shared meshes, unit sized - a crystal cluster (ice, salt, sulphur, obsidian,
## orichalcum) and an ore boulder (the metals) - in one material, deposit.gdshader,
## each deposit its mineral's tint, metal and glow (instance uniforms - CosmosDeposits.LOOK).
## Their models (edited in Morpheas): art/models/deposits/crystal.glb - nine hexagonal crystals (Crystal1..9: ECurve
## solids, each its profile revolved six steps about its lean, finished by faceted() - kept in the model, made again by
## ECurves after an edit) out of a stub of rock (Stub); art/models/deposits/ore.glb - an ore boulder (Boulder, Knob).
## The rocks are plain meshes (lumps of noise when they were made).

const SHADER := preload("res://shaders/world/deposit.gdshader")
const MODELS := ["res://art/models/deposits/crystal.glb", "res://art/models/deposits/ore.glb"]


## (the title: CosmosWarm) Their models loaded on a worker now.
static func start() -> void:
	for f in MODELS:
		ModelParts.request(f)


## (Main thread) {crystal, ore}: each model's parts merged into one surface's arrays (vertex, normal, colour - the
## crystals marked red = 1 -, index), unit sized.
static func build() -> Dictionary:
	var out := {}
	for k in 2:
		var ps := ModelParts.now(MODELS[k])
		out[["crystal", "ore"][k]] = ModelParts.merged(ModelParts.parts(ps)) if ps else []
	return out


## (Finish: a crystal) Flat faces (a crystal's facets), each facing out of it, marked crystal (red 1); none
## collapsed at its point.
static func faceted(m: ArrayMesh, _args: Dictionary) -> ArrayMesh:
	var a := ECurveKit.arrays_of(m)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var mid := Vector3.ZERO
	for p in v:
		mid += p
	mid /= maxf(1.0, v.size())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(1, 0, 0))
	for t in range(0, ix.size(), 3):
		var p := [v[ix[t]], v[ix[t + 1]], v[ix[t + 2]]]
		var fn: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])   # (Godot's clockwise fronts: out)
		if fn.length_squared() < 1e-14:
			continue
		if fn.dot((p[0] + p[1] + p[2]) / 3.0 - mid) < 0.0:
			p = [p[0], p[2], p[1]]
			fn = -fn
		st.set_normal(fn.normalized())
		for q: Vector3 in p:
			st.add_vertex(q)
	return ECurveKit.of_arrays(st.commit_to_arrays())
