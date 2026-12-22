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
const CLOUDS_VOLUME := preload("res://shaders/world/clouds_volume.gdshader")   # (the middle layer: heaped clouds with depth - 2026-12-22)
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

## Morpheas's properties (AssetProps): the whole world's here, each part's in PARTS - read from params.props by build
## (the game makes its worlds without: each at its default is the world as the game draws it).
const PROPS := [
	["World", [
		["palette_hue", 0.0, -0.5, 0.5, "Every colour of the world - ground, water, air, clouds - turned round the colour wheel."],
		["air_height", 1.0, 0.4, 2.5, "How high its air reaches over the ground (x its own): the clouds' layers and the atmosphere's shell with it."],
	]],
]
## Its parts (AssetParts): the ground, its sea, each cloud layer (low, mid, high) and the atmosphere round them.
const PARTS := [
	["ground", "Ground", "Planet ground", [
		["Land colours", [
			["low_hue", 0.0, -0.5, 0.5, "The lowlands' colour turned round the colour wheel."],
			["low_light", 1.0, 0.3, 2.0, "How light the lowlands are (x their own)."],
			["mid_hue", 0.0, -0.5, 0.5, "The middle heights' colour turned round the colour wheel."],
			["mid_light", 1.0, 0.3, 2.0, "How light the middle heights are (x their own)."],
			["high_hue", 0.0, -0.5, 0.5, "The highlands' colour turned round the colour wheel."],
			["high_light", 1.0, 0.3, 2.0, "How light the highlands are (x their own)."],
			["peak_hue", 0.0, -0.5, 0.5, "The peaks' colour turned round the colour wheel."],
			["peak_light", 1.0, 0.3, 1.5, "How light the peaks are (x their own)."],
			["land_sat", 1.0, 0.0, 2.0, "How vivid all the land's colours are (x their own)."],
			["land_contrast", 1.0, 0.0, 2.0, "How far apart the lowlands', heights' and peaks' colours are (x their own)."],
		]],
		["Cover", [
			["greek_ground", 1.0, 0.0, 2.0, "How much the ground close up is the Greek ground - terra rossa, limestone, dry grass (x its own)."],
			["biome_patches", 0.0, 0.0, 1.0, "Patches of a second ground colour - deserts, rust, moss - added over the land."],
			["biome_hue", 0.0, -0.5, 0.5, "The patches' colour turned round the colour wheel."],
			["ice_caps", 0.0, 0.0, 1.0, "Ice and snow added over the poles and the heights."],
			["lava_flows", 0.0, 0.0, 1.0, "Glowing lava added in the ground's cracks and low places."],
		]],
	]],
	["sea", "Sea", "Planet seas", [
		["Water", [
			["sea_rise", 0.0, -40.0, 40.0, "The sea's surface raised (over 0) or lowered (m): more or less of the shores under it."],
			["sea_detail", 64, 16, 128, "How finely the sea's sphere is made (segments round it)."],
			["sea_oblate", 0.0, -0.1, 0.1, "The sea flattened at its poles (over 0) or drawn out along its axis (under 0)."],
			["sea_murk", 1.0, 0.2, 4.0, "How murky the water is: its own colour scattered back (x its own)."],
			["sea_absorb", 1.0, 0.2, 4.0, "How fast the light fades into the water, reds first (x its own)."],
			["sea_clarity", 1.0, 0.2, 3.0, "How far the view goes into the water (x its own)."],
		]],
		["Colour", [
			["shallow_hue", 0.0, -0.5, 0.5, "The shallows' hue turned round the colour wheel."],
			["shallow_sat", 1.0, 0.0, 2.0, "How vivid the shallows are (x their own)."],
			["shallow_light", 1.0, 0.3, 2.0, "How light the shallows are (x their own)."],
			["deep_hue", 0.0, -0.5, 0.5, "The deep water's hue turned round the colour wheel."],
			["deep_sat", 1.0, 0.0, 2.0, "How vivid the deep water is (x its own)."],
			["deep_light", 1.0, 0.3, 3.0, "How light the deep water is (x its own)."],
			["sky_hue", 0.0, -0.5, 0.5, "The sky the water mirrors: its hue turned round the colour wheel."],
			["sky_sat", 1.0, 0.0, 2.0, "How vivid the mirrored sky is (x its own)."],
			["sky_light", 1.0, 0.3, 2.0, "How bright the mirrored sky is (x its own)."],
		]],
	]],
	["clouds", "Clouds", "Planet clouds", [
		["Layers", [
			["cloud_layers", 3, 1, 3, "How many layers of cloud: the low heavy one, the heaped middle one, the high streaks."],
			["cloud_height", 1.0, 0.3, 2.5, "How high the layers float over the ground (x their own)."],
			["cloud_gap", 0.0, 0.0, 60.0, "More room between the layers (m between each and the next)."],
			["cloud_detail", 128, 32, 192, "How finely each layer's sphere is made (segments round it)."],
			["cloud_seed", 0, 0, 50, "Another pattern of clouds with the same settings (0: the world's own)."],
		]],
		["Shape", [
			["cloud_cover", 1.0, 0.0, 2.5, "How much of the sky the clouds cover (x their own)."],
			["cloud_scale", 1.0, 0.3, 3.0, "How small and many the clouds are (x their own)."],
			["cloud_stretch", 1.0, 0.3, 3.0, "How drawn out along the winds the clouds are (x their own)."],
			["cloud_soft", 1.0, 0.2, 3.0, "How soft the clouds' edges are: crisp heaps or veils (x their own)."],
			["cloud_opacity", 1.0, 0.2, 1.08, "How thick the clouds look (x their own)."],
			["cloud_speed", 1.0, 0.0, 4.0, "How fast the layers drift (x their own)."],
		]],
		["Weather", [
			["cloud_warmth", 0.0, -1.0, 1.0, "The clouds' tint: warmer (over 0, dusty) or colder (under 0, icy)."],
			["cloud_dark", 1.0, 0.2, 1.0, "How bright the clouds are (x their own; under 1 dirtier, greyer)."],
			["cloud_weather", 1.0, 0.0, 3.0, "How much the weather thickens the clouds (x its own)."],
			["cloud_storm", 1.0, 0.0, 2.0, "How dark a storm makes the clouds (x its own)."],
		]],
	], ["low", "mid", "high"]],
	["atmosphere", "Atmosphere", "Planet air", [
		["Shell", [
			["atmo_thickness", 1.0, 0.0, 3.0, "How thick the air is: how strongly it glows and veils the ground (x its own)."],
			["atmo_height", 1.0, 0.5, 2.0, "How far the atmosphere's shell reaches past the clouds (x its own)."],
			["atmo_inner", 1.0, 0.9, 1.1, "Where the air's scattering begins (x the ground's radius)."],
			["atmo_detail", 64, 16, 128, "How finely the atmosphere's shell is made (segments round it)."],
		]],
		["Colour", [
			["atmo_hue", 0.0, -0.5, 0.5, "The air's colour turned round the colour wheel."],
			["atmo_sat", 1.0, 0.0, 2.0, "How vivid the air's colour is (x its own)."],
			["atmo_light", 1.0, 0.3, 2.0, "How bright the air's glow is (x its own)."],
		]],
		["Make-up", [
			["atmo_blue", 0.0, 0.0, 1.0, "Clean air's blue scattering added: a deep blue sky."],
			["atmo_dust", 0.0, 0.0, 1.0, "Dust in the air: an ochre, desert sky."],
			["atmo_haze", 0.0, 0.0, 1.0, "Haze: a pale, washed-out sky."],
			["atmo_red", 0.0, 0.0, 1.0, "A red cast, as at sunset all day: iron dust, thick air."],
			["atmo_ozone", 0.0, 0.0, 1.0, "A violet cast high up, as from ozone."],
			["atmo_smog", 0.0, 0.0, 1.0, "A sickly yellow-green smog."],
			["atmo_methane", 0.0, 0.0, 1.0, "Methane's cold cyan."],
			["atmo_sulphur", 0.0, 0.0, 1.0, "Sulphur's yellow, as over a volcanic world."],
		]],
	]],
]


## Its looks round the ground for a shape (`params`: shape, type, noise, props - Morpheas's properties, PROPS and
## PARTS' keys): {gas or terrain material, sea, clouds [[material, radius]...], atmosphere [material, radius], rings
## [mesh, material] or []} - any thread. With properties moved also: look (its colours as they tint them - the sea's
## water's), sea_radius, sea_detail, sea_oblate, cloud_detail, atmo_detail.
static func build(_seed: int, params: Dictionary) -> Dictionary:
	var shape: PlanetShape = params["shape"]
	var noise: Texture3D = params.get("noise")
	var P: Dictionary = params.get("props", {})
	var L := tuned_look(shape.look, P)
	var r := shape.radius
	var out := {}
	if L != shape.look:
		out["look"] = L
	var atmo_col: Color = L.get("atmosphere", Color(0.5, 0.7, 1.0))
	var atmo_k := float(L.get("atmo_strength", 0.5))
	var air_k := float(P.get("air_height", 1.0))
	var ak := float(P.get("atmo_thickness", 1.0))
	if shape.kind == "gas":
		out["gas"] = gas_material(L, noise)
		var gr := r + r * 0.04 * air_k * float(P.get("atmo_height", 1.0))
		out["atmosphere"] = [_atmo_tuned(atmo_material(atmo_col, atmo_k * 0.7 * ak, r, gr), P, r), gr]
		out["rings"] = [rings_mesh(L, r), rings_material(L, r)] if float(L.get("rings", 0.0)) > 0.0 else []
		return out
	out["terrain"] = terrain_material(L, str(params.get("type", "")), shape, noise)
	var gk := float(P.get("greek_ground", 1.0))
	if gk != 1.0:
		out["terrain"].set_shader_parameter("greek", float(GREEK.get(str(params.get("type", "")), 0.5)) * gk)
	if shape.sea > 1:
		out["sea"] = sea_material(L, shape.sea, r, noise)
		water_tuned(out["sea"], P, L)
	var span := maxf(shape.top() * 2.5, r * 0.06) * air_k
	var ar := r + span
	var clouds: Array = []
	if shape.kind == "rocky" and atmo_k > 0.3:
		var hk := float(P.get("cloud_height", 1.0))
		var gap := float(P.get("cloud_gap", 0.0))
		for i in mini(int(P.get("cloud_layers", CLOUD_LAYERS.size())), CLOUD_LAYERS.size()):
			var m := cloud_material(L, i, noise)
			_cloud_tuned(m, P, i)
			var h := cloud_height(i, shape.top(), ar - r)
			if hk != 1.0 or gap != 0.0:
				h = minf(h * hk + gap * i, span * 0.98)
			if i == 1:
				m.set_shader_parameter("r_ground", r / (r + h))
			clouds.append([m, r + h])
	out["clouds"] = clouds
	var tr := ar
	if float(P.get("atmo_height", 1.0)) != 1.0:   # (past its clouds: the shell's own reach)
		tr = r + span * float(P.get("atmo_height", 1.0))
	out["atmosphere"] = [_atmo_tuned(atmo_material(atmo_col, atmo_k * ak, r, tr), P, r), tr]
	out["rings"] = []
	if float(P.get("sea_rise", 0.0)) != 0.0:
		out["sea_radius"] = r + float(P.get("sea_rise", 0.0))
	for k in [["sea_detail", 64], ["cloud_detail", 128], ["atmo_detail", 64]]:
		if int(P.get(k[0], k[1])) != int(k[1]):
			out[k[0]] = int(P[k[0]])
	if float(P.get("sea_oblate", 0.0)) != 0.0:
		out["sea_oblate"] = float(P["sea_oblate"])
	return out


## (Morpheas) Look `L` with the properties `P`'s colours done - the land's, the patches', the ice's and lava's, the
## water's, the air's, the clouds' (a copy; `L` itself when none's moved).
static func tuned_look(L: Dictionary, P: Dictionary) -> Dictionary:
	var moved := false
	for k in P:
		if str(k) in TINTS:
			moved = moved or float(P[k]) != float(TINTS[str(k)])
	if not moved:
		return L
	var o := L.duplicate()
	var ph := float(P.get("palette_hue", 0.0))
	var sat := float(P.get("land_sat", 1.0))
	var ck := float(P.get("land_contrast", 1.0))
	var land := ["land_low", "land_mid", "land_high", "land_peak"]
	var dflt := [Color(0.35, 0.3, 0.22), Color(0.5, 0.4, 0.3), Color(0.3, 0.28, 0.27), Color(0.75, 0.73, 0.7)]
	var mean := Color(0, 0, 0)
	for i in 4:
		mean += (o.get(land[i], dflt[i]) as Color) * 0.25
	for i in 4:
		var pre: String = ["low", "mid", "high", "peak"][i]
		var c: Color = o.get(land[i], dflt[i])
		c = mean.lerp(c, ck)
		c.a = 1.0
		o[land[i]] = _hsv(c, ph + float(P.get(pre + "_hue", 0.0)), sat, float(P.get(pre + "_light", 1.0)))
	if float(P.get("biome_patches", 0.0)) > 0.0:
		o["biome"] = minf(float(o.get("biome", 0.0)) + float(P["biome_patches"]), 1.0)
	o["biome_color"] = _hsv(o.get("biome_color", Color(0.7, 0.35, 0.15)), ph + float(P.get("biome_hue", 0.0)), sat, 1.0)
	if float(P.get("ice_caps", 0.0)) > 0.0:
		o["ice_cover"] = minf(float(o.get("ice_cover", 0.0)) + float(P["ice_caps"]), 1.0)
	if float(P.get("lava_flows", 0.0)) > 0.0:
		o["lava"] = minf(float(o.get("lava", 0.0)) + float(P["lava_flows"]), 1.0)
	o["water_shallow"] = _hsv(o.get("water_shallow", Color(0.15, 0.45, 0.65)), ph + float(P.get("shallow_hue", 0.0)), float(P.get("shallow_sat", 1.0)), float(P.get("shallow_light", 1.0)))
	o["water_deep"] = _hsv(o.get("water_deep", Color(0.05, 0.1, 0.35)), ph + float(P.get("deep_hue", 0.0)), float(P.get("deep_sat", 1.0)), float(P.get("deep_light", 1.0)))
	# (the air: its own colour, then what's in it - each a colour mixed in)
	var air: Color = _hsv(o.get("atmosphere", Color(0.5, 0.7, 1.0)), ph + float(P.get("atmo_hue", 0.0)), float(P.get("atmo_sat", 1.0)), float(P.get("atmo_light", 1.0)))
	for e: Array in AIRS:
		air = air.lerp(e[1], float(P.get(e[0], 0.0)) * 0.6)
	o["atmosphere"] = air
	o["water_sky"] = _hsv(air, float(P.get("sky_hue", 0.0)), float(P.get("sky_sat", 1.0)), float(P.get("sky_light", 1.0)))
	var cc: Color = o.get("cloud_color", Color.WHITE)
	var w := float(P.get("cloud_warmth", 0.0))
	cc = cc.lerp(Color(1.0, 0.78, 0.55) if w > 0.0 else Color(0.62, 0.8, 1.0), absf(w))
	o["cloud_color"] = _hsv(cc, ph, 1.0, float(P.get("cloud_dark", 1.0)))
	return o


## The colour properties and their defaults (tuned_look: any moved - a look of its own).
const TINTS := {"palette_hue": 0.0, "low_hue": 0.0, "low_light": 1.0, "mid_hue": 0.0, "mid_light": 1.0, "high_hue": 0.0, "high_light": 1.0,
	"peak_hue": 0.0, "peak_light": 1.0, "land_sat": 1.0, "land_contrast": 1.0, "biome_patches": 0.0, "biome_hue": 0.0, "ice_caps": 0.0,
	"lava_flows": 0.0, "shallow_hue": 0.0, "shallow_sat": 1.0, "shallow_light": 1.0, "deep_hue": 0.0, "deep_sat": 1.0, "deep_light": 1.0,
	"sky_hue": 0.0, "sky_sat": 1.0, "sky_light": 1.0, "atmo_hue": 0.0, "atmo_sat": 1.0, "atmo_light": 1.0, "atmo_blue": 0.0, "atmo_dust": 0.0,
	"atmo_haze": 0.0, "atmo_red": 0.0, "atmo_ozone": 0.0, "atmo_smog": 0.0, "atmo_methane": 0.0, "atmo_sulphur": 0.0, "cloud_warmth": 0.0, "cloud_dark": 1.0}
## What the air may hold: [its property, the colour it gives the sky].
const AIRS := [["atmo_blue", Color(0.25, 0.45, 1.0)], ["atmo_dust", Color(0.85, 0.6, 0.32)], ["atmo_haze", Color(0.86, 0.88, 0.9)],
	["atmo_red", Color(0.95, 0.3, 0.18)], ["atmo_ozone", Color(0.6, 0.4, 0.95)], ["atmo_smog", Color(0.7, 0.72, 0.3)],
	["atmo_methane", Color(0.35, 0.9, 0.85)], ["atmo_sulphur", Color(0.95, 0.85, 0.25)]]


## (Morpheas) A water material's murk, light's fading and clearness by the properties `P` (as made at their defaults).
static func water_tuned(m: Material, P: Dictionary, L: Dictionary = {}) -> void:
	if not m is ShaderMaterial:
		return
	var sm := m as ShaderMaterial
	for e: Array in [["sea_murk", "murk", 0.06], ["sea_clarity", "clear_k", 1.0]]:
		var k := float(P.get(e[0], 1.0))
		if k != 1.0:
			var v: Variant = sm.get_shader_parameter(e[1])
			sm.set_shader_parameter(e[1], (float(v) if v != null else float(e[2])) * k)
	var ab := float(P.get("sea_absorb", 1.0))
	if ab != 1.0:
		var av: Variant = sm.get_shader_parameter("absorb")
		sm.set_shader_parameter("absorb", (av as Vector3 if av is Vector3 else Vector3(0.32, 0.07, 0.045)) * ab)
	if L.has("water_sky"):   # (the sky it mirrors)
		var sky: Color = L["water_sky"]
		sm.set_shader_parameter("sky_top", sky.lerp(Color(0.25, 0.45, 0.9), 0.3))
		sm.set_shader_parameter("sky_low", sky.lerp(Color(0.92, 0.94, 0.96), 0.6))


## Cloud layer `i`'s material with the properties `P` done (as made at their defaults).
static func _cloud_tuned(m: ShaderMaterial, P: Dictionary, i: int) -> void:
	for e: Array in [["cloud_cover", "cover"], ["cloud_scale", "scale"], ["cloud_soft", "soft"], ["cloud_opacity", "opacity"],
			["cloud_speed", "speed"], ["cloud_weather", "weather_k"], ["cloud_storm", "storm_dark"]]:
		var k := float(P.get(e[0], 1.0))
		if k != 1.0:
			m.set_shader_parameter(e[1], float(m.get_shader_parameter(e[1])) * k)
	var st := float(P.get("cloud_stretch", 1.0))
	if st != 1.0:
		var v: Vector3 = m.get_shader_parameter("stretch")
		m.set_shader_parameter("stretch", Vector3(v.x / st, v.y, v.z))
	if int(P.get("cloud_seed", 0)) != 0:
		m.set_shader_parameter("seed", float(m.get_shader_parameter("seed")) + int(P["cloud_seed"]) * 113.0 + i)


## The air's shell's material with the properties `P` done (as made at their defaults).
static func _atmo_tuned(m: ShaderMaterial, P: Dictionary, r: float) -> ShaderMaterial:
	if float(P.get("atmo_inner", 1.0)) != 1.0:
		m.set_shader_parameter("r_planet", r * float(P["atmo_inner"]))
	return m


static func _hsv(c: Color, dh: float, ks: float, kv: float) -> Color:
	if dh == 0.0 and ks == 1.0 and kv == 1.0:
		return c
	return Color.from_hsv(fposmod(c.h + dh, 1.0), clampf(c.s * ks, 0.0, 1.0), clampf(c.v * kv, 0.0, 1.0), c.a)


## A gas giant's bands and storm.
static func gas_material(L: Dictionary, noise: Texture3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GAS
	for k in ["gas_a", "gas_b", "gas_c", "gas_d", "band_count", "band_turb", "storm", "storm_pos", "storm_size", "storm_color", "seed"]:
		if L.has(k):
			m.set_shader_parameter(k, L[k])
	m.set_shader_parameter("noise_tex", noise)
	return m


## The ground's materials (tools/make_ground_textures.py): every ground's - the terrain shader's own default, so one
## load serves all worlds, the carved ground and what's warmed up at the title.
static func ground_layers() -> void:
	load("res://scripts/world/looks/surface_tex.gd").ensure()
	if TERRAIN.get_default_texture_parameter("ground_tex") == null:
		TERRAIN.set_default_texture_parameter("ground_tex", load("res://assets/textures/ground/ground_layers.png"))


## The ground's material (a world of `type`; `shape` its relief and sea).
static func terrain_material(L: Dictionary, type: String, shape: PlanetShape, noise: Texture3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TERRAIN
	ground_layers()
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
	m.shader = CLOUDS_VOLUME if i == 1 else CLOUDS
	m.render_priority = 1 + i
	if i == 1:
		m.set_shader_parameter("air", L.get("atmosphere", Color(0.45, 0.7, 1.0)))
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
