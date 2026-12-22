class_name SkyLook
extends RefCounted
## A star system's sky (shaders/world/sky.gdshader): its stars in three layers, the galaxy's
## band and the system's nebulae (the shared 3D noise, tinted in its owner's colour).
## Cosmos.sky_material makes the game's with material(); edited live in Morpheas (Talos): this
## file is the "Space sky" entry's source. Its properties (PROPS) set the shader's numbers -
## at their defaults (the game sets none) the sky is as it always was (the shader's own).

const SKY := preload("res://shaders/world/sky.gdshader")
const GREAT := "res://assets/textures/nebulae.png"   # the great nebulae's maps (tools/make_nebula_maps.py)
const NEB_SHADE := 0.3          # (the nebulae's first colour: the owner's, this much darker)
const NEB2_TURN := 0.5          # (the second: round the colour wheel from it - and up to 0.2 more by the seed)
const NEB2_SV := Vector2(0.6, 0.6)   # (its saturation and value)

## What the sky's like (AssetProps).
const PROPS := [
	["Stars", [
		["star_density", 1.0, 0.0, 4.0, "How many stars, every layer (x its own)."],
		["star_brightness", 1.0, 0.0, 4.0, "How bright the stars are (x their own)."],
		["star_size", 0.16, 0.05, 0.5, "How big a star is (its share of its cell)."],
		["star_jitter", 0.7, 0.0, 1.0, "How far the stars stray from an even grid (0: in rows)."],
		["star_colour", 1.0, 0.0, 1.0, "The stars' colours: all white (0) to warm and cool ones (1)."],
		["star_temperature", 0.0, -1.0, 1.0, "The stars' colours pushed warm (under 0) or cool (over 0)."],
		["fine_scale", 180.0, 60.0, 600.0, "The fine stars' grid: higher, smaller and closer together."],
		["fine_density", 0.05, 0.0, 0.3, "How many fine stars (a share of their grid's cells)."],
		["fine_brightness", 1.0, 0.0, 4.0, "How bright the fine stars are."],
		["far_scale", 420.0, 150.0, 1200.0, "The faint far stars' grid: higher, smaller and closer together."],
		["far_density", 0.06, 0.0, 0.3, "How many faint far stars."],
		["far_brightness", 0.6, 0.0, 4.0, "How bright the faint far stars are."],
		["bright_scale", 75.0, 20.0, 300.0, "The bright stars' grid: lower, bigger and further apart."],
		["bright_density", 0.012, 0.0, 0.1, "How many bright stars."],
		["bright_brightness", 1.5, 0.0, 6.0, "How bright the bright stars are."],
	]],
	["Galaxy band", [
		["band_width", 3.2, 0.5, 12.0, "How sharp the galaxy's band is: higher, narrower."],
		["band_brightness", 1.0, 0.0, 4.0, "How bright the band's haze is (x its own)."],
		["band_haze", 0.04, 0.0, 0.3, "The band's even glow."],
		["band_mottle", 0.08, 0.0, 0.4, "The band's mottled glow (by the noise)."],
		["band_hue", 0.0, -0.5, 0.5, "The band's colour turned round the colour wheel."],
		["band_saturation", 1.0, 0.0, 3.0, "How strong the band's colour is (x its own)."],
		["band_star_density", 0.12, 0.0, 0.5, "How many tiny stars crowd the band."],
		["band_star_brightness", 0.5, 0.0, 3.0, "How bright the band's crowd of stars is."],
		["band_tilt_x", 0.0, -1.0, 1.0, "The band tipped one way across the sky."],
		["band_tilt_z", 0.0, -1.0, 1.0, "The band tipped the other way across the sky."],
	]],
	["Nebulae", [
		["neb_strength", 1.0, 0.0, 4.0, "How bright the nebulae are (x their own)."],
		["neb_scale", 0.55, 0.1, 3.0, "The nebulae's size: higher, smaller clouds and more of them."],
		["neb_detail", 1.3, 0.2, 6.0, "The finer detail in the clouds: higher, finer."],
		["neb_mottle", 3.7, 0.5, 12.0, "How finely the two colours are mottled together."],
		["neb_low", 0.5, 0.0, 0.9, "Where the clouds start: lower, more of the sky clouded."],
		["neb_high", 0.95, 0.1, 1.0, "Where they're at their thickest: lower, hard-edged bright clouds."],
		["neb_power", 1.6, 0.3, 5.0, "The clouds' falloff: higher, thinner wisps; lower, broad veils."],
		["neb_mix", 0.5, 0.0, 1.0, "Where the second colour takes over from the first."],
		["neb_hue", 0.0, -0.5, 0.5, "The first colour (the owner's) turned round the colour wheel."],
		["neb_shade", 0.3, 0.0, 1.0, "How much darker the first colour is than the owner's."],
		["neb2_turn", 0.5, 0.0, 1.0, "The second colour: how far round the colour wheel from the owner's."],
		["neb2_saturation", 0.6, 0.0, 1.0, "How strong the second colour is."],
		["neb2_value", 0.6, 0.0, 1.0, "How bright the second colour is."],
		["neb_seed", 0, 0, 996, "Other nebulae: the pattern moved on."],
	]],
	["Great nebula", [
		["great_kind", 0, ["its own", "none", "a remnant", "a planetary nebula", "a nursery", "a galaxy"], "The one great thing in this sky: a burst star's remnant, a dying star's shells, a stars' nursery or a spiral galaxy."],
		["great_scale", 1.0, 0.3, 2.5, "How wide it is across the sky (x its own)."],
		["great_brightness", 1.0, 0.0, 3.0, "How bright it is (x its own)."],
	]],
]


## `v`'s properties that aren't at their defaults ({} - none: the sky as it is).
static func moved(v: Dictionary) -> Dictionary:
	var out := {}
	for c: Array in PROPS:
		for d: Array in c[1]:
			if v.has(d[0]) and v[d[0]] != d[1]:
				out[d[0]] = v[d[0]]
	return out


static func val(m: Dictionary, k: String) -> Variant:
	if m.has(k):
		return m[k]
	for c: Array in PROPS:
		for d: Array in c[1]:
			if d[0] == k:
				return d[1]
	return null


## A system's sky: its nebulae by `key` (the system's id) in its owner's `tint` (`params`: its properties).
static func material(key: String, tint: Color, noise_tex: Texture3D, params := {}) -> ShaderMaterial:
	var m := moved(params)
	var f := func(k: String) -> float: return float(val(m, k))
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY
	sky_mat.set_shader_parameter("noise_tex", noise_tex)
	sky_mat.set_shader_parameter("great_tex", load(GREAT))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key + ":sky")
	sky_mat.set_shader_parameter("seed", float(rng.randi() % 997 + int(val(m, "neb_seed"))))
	var a := tint
	if m.has("neb_hue"):
		a = Color.from_hsv(fposmod(a.h + f.call("neb_hue"), 1.0), a.s, a.v)
	sky_mat.set_shader_parameter("neb_a", a.darkened(f.call("neb_shade") if m.has("neb_shade") else NEB_SHADE))
	var turn: float = f.call("neb2_turn") if m.has("neb2_turn") else NEB2_TURN
	var sv := Vector2(f.call("neb2_saturation"), f.call("neb2_value")) if m.has("neb2_saturation") or m.has("neb2_value") else NEB2_SV
	sky_mat.set_shader_parameter("neb_b", Color.from_hsv(fmod(tint.h + turn + rng.randf() * 0.2, 1.0), sv.x, sv.y))
	var axis := Vector3(rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.4, 0.4))
	sky_mat.set_shader_parameter("band_axis", axis + Vector3(f.call("band_tilt_x"), 0, f.call("band_tilt_z")) if m.has("band_tilt_x") or m.has("band_tilt_z") else axis)
	# (its great nebula or galaxy: one to a system, where and which by its seed - in the seed's order after the rest)
	var up := rng.randf_range(-0.45, 0.6)
	var az := rng.randf() * TAU
	var kind := rng.randi() % 4
	if m.has("great_kind"):
		kind = int(val(m, "great_kind")) - 2
	sky_mat.set_shader_parameter("great_kind", kind)
	sky_mat.set_shader_parameter("great_dir", Vector3(cos(az), up, sin(az)).normalized())
	sky_mat.set_shader_parameter("great_turn", rng.randf_range(-0.9, 0.9))
	sky_mat.set_shader_parameter("great_size", rng.randf_range(0.36, 0.55) * (1.15 if kind == 3 else 1.0) * f.call("great_scale"))
	sky_mat.set_shader_parameter("great_bright", 0.6 * f.call("great_brightness"))
	if m.is_empty():
		return sky_mat
	# (the shader's numbers: only those moved set - the rest its own)
	for k in ["star_density", "star_brightness", "star_size", "star_jitter", "star_temperature", "band_width", "band_brightness",
			"band_haze", "band_mottle", "neb_scale", "neb_detail", "neb_low", "neb_high", "neb_power", "neb_mix"]:
		if m.has(k):
			sky_mat.set_shader_parameter(k, f.call(k))
	if m.has("star_colour"):
		sky_mat.set_shader_parameter("star_colours", f.call("star_colour"))
	if m.has("neb_mottle"):
		sky_mat.set_shader_parameter("neb_mottle_scale", f.call("neb_mottle"))
	if m.has("neb_strength"):
		sky_mat.set_shader_parameter("neb_strength", f.call("neb_strength"))
	for layer in ["fine", "far", "bright"]:
		if m.has(layer + "_scale") or m.has(layer + "_density") or m.has(layer + "_brightness"):
			sky_mat.set_shader_parameter(layer + "_layer", Vector3(f.call(layer + "_scale"), f.call(layer + "_density"), f.call(layer + "_brightness")))
	if m.has("band_star_density") or m.has("band_star_brightness"):
		sky_mat.set_shader_parameter("band_stars", Vector3(600.0, f.call("band_star_density"), f.call("band_star_brightness")))
	if m.has("band_hue") or m.has("band_saturation"):
		var bc := Color(0.5, 0.55, 0.7)
		bc = Color.from_hsv(fposmod(bc.h + f.call("band_hue"), 1.0), clampf(bc.s * f.call("band_saturation"), 0.0, 1.0), bc.v)
		sky_mat.set_shader_parameter("band_color", Vector3(bc.r, bc.g, bc.b))
	return sky_mat
