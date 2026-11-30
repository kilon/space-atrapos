class_name PlanetLook
extends RefCounted
## A planet's look round its ground (CosmosPlanet builds the ground's patches, streams
## them, turns it, weathers it): the terrain's material (its PlanetGen colours, Greek
## ground close up on the green worlds), a gas giant's bands, its sea (an ice sheet, a
## lava sea - a water sea's is CosmosWaters'), its three cloud layers, its atmosphere's
## shell and a ringed world's rings. Spheres are the planet's shared unit spheres
## (CosmosPlanet.unit_sphere) scaled to their radius.
## Edited live in Morpheas (Talos): this file is the "Planets" entry's source (its ground's
## shape is PlanetShape's: the "Planet ground" entry).

const TERRAIN := preload("res://shaders/world/terrain.gdshader")
const WATER := preload("res://shaders/world/water.gdshader")
const ATMO := preload("res://shaders/world/atmosphere.gdshader")
const CLOUDS := preload("res://shaders/world/clouds.gdshader")
const GAS := preload("res://shaders/world/gas_giant.gdshader")
const RING := preload("res://shaders/world/ring.gdshader")
## How Greek its ground is close up, by its type (terra rossa, limestone, dry grass).
const GREEK := {"ocean": 1.0, "ice": 0.25, "volcanic": 0.3, "moon": 0.4}
## Its cloud layers: [name, height (x its highest ground, + m), scale, speed, stretch,
## edge softness, opacity, its share of the world's cover, how much the weather
## thickens it, how dark a storm makes it] - low and heavy (the weather's own),
## heaped mid, thin high streaks racing.
const CLOUD_LAYERS := [
	["CloudsLow", 0.85, 25.0, 1.3, 1.0, Vector3(0.6, 1.0, 0.6), 0.2, 0.88, 0.45, 1.25, 0.8],
	["Clouds", 1.3, 40.0, 1.0, 0.65, Vector3(0.55, 1.0, 0.55), 0.14, 0.92, 1.0, 0.75, 0.5],
	["CloudsHigh", 2.0, 120.0, 0.75, 2.6, Vector3(0.2, 1.0, 1.0), 0.3, 0.5, 0.55, 0.25, 0.15],
]
const RING_SEGMENTS := 160


## Its looks round the ground for a shape (`params`: shape, type, noise): {gas or terrain
## material, sea, clouds [[material, radius]...], atmosphere [material, radius], rings
## [mesh, material] or []} - any thread.
static func build(_seed: int, params: Dictionary) -> Dictionary:
	var shape: PlanetShape = params["shape"]
	var noise: Texture3D = params.get("noise")
	var L := shape.look
	var r := shape.radius
	var out := {}
	var atmo_col: Color = L.get("atmosphere", Color(0.5, 0.7, 1.0))
	var atmo_k := float(L.get("atmo_strength", 0.5))
	if shape.kind == "gas":
		out["gas"] = gas_material(L, noise)
		out["atmosphere"] = [atmo_material(atmo_col, atmo_k * 0.7, r, r * 1.04), r * 1.04]
		out["rings"] = [rings_mesh(L, r), rings_material(L, r)] if float(L.get("rings", 0.0)) > 0.0 else []
		return out
	out["terrain"] = terrain_material(L, str(params.get("type", "")), shape, noise)
	if shape.sea > 1:
		out["sea"] = sea_material(L, shape.sea, r, noise)
	var ar := r + maxf(shape.top() * 2.5, r * 0.06)
	var clouds: Array = []
	if shape.kind == "rocky" and atmo_k > 0.3:
		for i in CLOUD_LAYERS.size():
			clouds.append([cloud_material(L, i, noise), r + cloud_height(i, shape.top(), ar - r)])
	out["clouds"] = clouds
	out["atmosphere"] = [atmo_material(atmo_col, atmo_k, r, ar), ar]
	out["rings"] = []
	return out


## A gas giant's bands and storm.
static func gas_material(L: Dictionary, noise: Texture3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GAS
	for k in ["gas_a", "gas_b", "gas_c", "gas_d", "band_count", "band_turb", "storm", "storm_pos", "storm_size", "storm_color", "seed"]:
		if L.has(k):
			m.set_shader_parameter(k, L[k])
	m.set_shader_parameter("noise_tex", noise)
	return m


## The ground's material (a world of `type`; `shape` its relief and sea).
static func terrain_material(L: Dictionary, type: String, shape: PlanetShape, noise: Texture3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TERRAIN
	for k in ["land_low", "land_mid", "land_high", "land_peak", "biome", "biome_color", "ice_cover", "ice_color",
			"lava", "lava_color", "lava_hot", "water_shallow", "water_deep"]:
		if L.has(k):
			m.set_shader_parameter(k, L[k])
	# (its ground close up: Greece's on the green worlds - terra rossa, limestone, dry grass; a touch of it elsewhere)
	m.set_shader_parameter("greek", GREEK.get(type, 0.5))
	m.set_shader_parameter("amp", shape.amp)
	m.set_shader_parameter("radius", shape.radius)
	m.set_shader_parameter("sea", shape.sea)
	m.set_shader_parameter("noise_tex", noise)
	return m


## An ice sheet's or a lava sea's material (`kind`: PlanetShape.sea - 2 ice, 3 lava).
static func sea_material(L: Dictionary, kind: int, radius: float, noise: Texture3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("shallow", L.get("water_shallow", Color(0.15, 0.45, 0.65)))
	m.set_shader_parameter("deep", L.get("water_deep", Color(0.05, 0.1, 0.35)))
	m.set_shader_parameter("ice", L.get("ice_color", Color(0.85, 0.92, 1.0)))
	m.set_shader_parameter("lava", L.get("lava_color", Color(1.0, 0.4, 0.05)))
	m.set_shader_parameter("lava_hot", L.get("lava_hot", Color(1.0, 0.9, 0.4)))
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("radius", radius)
	return m


## Cloud layer `i`'s material (CLOUD_LAYERS).
static func cloud_material(L: Dictionary, i: int, noise: Texture3D) -> ShaderMaterial:
	var ly: Array = CLOUD_LAYERS[i]
	var m := ShaderMaterial.new()
	m.shader = CLOUDS
	m.render_priority = 1 + i
	m.set_shader_parameter("cover", float(L.get("clouds", 0.4)) * float(ly[8]))
	m.set_shader_parameter("scale", float(L.get("cloud_scale", 2.2)) * float(ly[3]))
	m.set_shader_parameter("tint", L.get("cloud_color", Color.WHITE))
	m.set_shader_parameter("seed", float(L.get("seed", 0.0)) + i * 37.0)
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("speed", float(ly[4]))
	m.set_shader_parameter("stretch", ly[5])
	m.set_shader_parameter("soft", float(ly[6]))
	m.set_shader_parameter("opacity", float(ly[7]))
	m.set_shader_parameter("weather_k", float(ly[9]))
	m.set_shader_parameter("storm_dark", float(ly[10]))
	return m


## Cloud layer `i`'s height over the ground's radius (`top`: its highest ground; `span`: up to its air's edge).
static func cloud_height(i: int, top: float, span: float) -> float:
	var ly: Array = CLOUD_LAYERS[i]
	return minf(top * float(ly[1]) + float(ly[2]), span * 0.92)


## The air's shell (scattering per pixel against the depth buffer).
static func atmo_material(col: Color, k: float, radius: float, atmo_radius: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ATMO
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("strength", k)
	m.set_shader_parameter("r_planet", radius)
	m.set_shader_parameter("r_atmo", atmo_radius)
	return m


## A ringed world's rings: a flat annulus in its equator's plane (ring_inner .. ring_outer x its radius).
static func rings_mesh(L: Dictionary, radius: float) -> ArrayMesh:
	var inner := float(L.get("ring_inner", 1.4)) * radius
	var outer := float(L.get("ring_outer", 2.2)) * radius
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := RING_SEGMENTS
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p := [Vector3(cos(a0) * inner, 0, sin(a0) * inner), Vector3(cos(a0) * outer, 0, sin(a0) * outer),
			Vector3(cos(a1) * outer, 0, sin(a1) * outer), Vector3(cos(a1) * inner, 0, sin(a1) * inner)]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for t in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[t])
			st.set_normal(Vector3.UP)
			st.add_vertex(p[t])
	return st.commit()


static func rings_material(L: Dictionary, radius: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = RING
	m.set_shader_parameter("ring_a", L.get("ring_a", Color(0.8, 0.7, 0.6)))
	m.set_shader_parameter("ring_b", L.get("ring_b", Color(0.5, 0.45, 0.4)))
	m.set_shader_parameter("density", float(L.get("rings", 1.0)))
	m.set_shader_parameter("seed", float(L.get("seed", 0.0)))
	m.set_shader_parameter("r_planet", radius)
	return m
