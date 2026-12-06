class_name GasSkyLook
extends RefCounted
## A gas giant's air as you see it inside it (CosmosGas): the volume's material (gas_inside.gdshader - the
## giant's own band colours, its layers: GasGiants' depths), when the mist over the tops hides the change from
## the banded ball to the air (veil, body_shown), and how the light falls off with the depth - the sun's
## strength and colour on what flies in it, the light in the shade.
## Edited live in Morpheas (Planets > Gas giant's air): build() is a small giant cut open - its layers as a
## ball of cloud.

const SHADER := preload("res://shaders/world/gas_inside.gdshader")
const STEPS := 14               # samples a pixel (jittered: 22 cost 4.5 ms of GPU at 1080p - 2026-12-05)
const SHOW := 0.09              # x radius over the tops: the volume's drawn nearer than this
const VEIL_FROM := 0.03         # ... the mist over the tops begins
const BODY_HIDE := 0.012        # ... the banded ball is gone (the mist full: nothing seen of it going)
const CLOUD_K := 220.0          # the clouds' thickness
const HAZE_K := 2.2             # the clear air's
const SUN_FALL := 7.0           # how fast the sun's strength falls with the depth (x radius)
const SUN_DEEP := Color(1.0, 0.42, 0.2)    # the sun's colour far down
const AMB_TOP := Color(0.5, 0.5, 0.52)     # the light in the shade under the tops (x the giant's own tint)
const AMB_DEEP := Color(0.07, 0.03, 0.025) # ... far down


## (Morpheas) A small giant's air: {material, radius, shell} - its layers by `params` ("radius", the look's colours).
static func build(seed: int, params: Dictionary) -> Dictionary:
	var r := float(params.get("radius", 600.0))
	var L: Dictionary = params.get("look", {})
	if L.is_empty():
		L = PlanetShape.of({"id": "morpheas", "type": "gas_giant", "template": "storm_giant" if seed % 2 == 0 else "ringed_giant",
			"variant": absi(seed) % 97, "size": r / PlanetShape.SIZE_TO_R, "seed": seed}, false).look
	return {"material": material(L, r, params.get("noise")), "radius": r, "shell": r * (1.0 + GasGiants.HAZE)}


## The volume's material for a giant of look `L` (PlanetGen's: its bands) and `radius`.
static func material(L: Dictionary, radius: float, noise: Texture3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	for k in ["gas_a", "gas_b", "gas_c", "gas_d", "band_count", "seed"]:
		if L.has(k):
			m.set_shader_parameter(k, L[k])
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("shell", 1.0 + GasGiants.HAZE)
	m.set_shader_parameter("deck", GasGiants.DECK)
	m.set_shader_parameter("safe", GasGiants.SAFE)
	m.set_shader_parameter("sea", GasGiants.SEA)
	m.set_shader_parameter("steps", STEPS)
	m.set_shader_parameter("cloud_k", CLOUD_K)
	m.set_shader_parameter("haze_k", HAZE_K)
	m.render_priority = 2   # (after the giant's own shell of air: over it)
	return m


## The mist right over the tops for a camera `alt_k` (x radius) over them: none far up, full where the banded
## ball goes (BODY_HIDE), thinning again as you sink through it - what's under comes out of it.
static func veil(alt_k: float) -> float:
	return (1.0 - smoothstep(BODY_HIDE, VEIL_FROM, alt_k)) * smoothstep(0.0, BODY_HIDE * 0.85, alt_k)


## Whether the banded ball is drawn for a camera `alt_k` over the tops.
static func body_shown(alt_k: float) -> bool:
	return alt_k > BODY_HIDE


## How far inside (0 over the tops .. 1 under their deck) a thing `k` (x radius) deep is: the light's change.
static func inside(k: float) -> float:
	return smoothstep(-GasGiants.HAZE * 0.5, GasGiants.DECK, k)


## The sun's strength `k` deep where it stands `day` high (0 night .. 1).
static func sun_k(k: float, day: float) -> float:
	return lerpf(1.0, exp(-maxf(k, 0.0) * SUN_FALL) * 0.85 * day, inside(k))


## The sun's colour `k` deep: redder the deeper.
static func sun_tint(k: float) -> Color:
	return Color(1.0, 0.95, 0.86).lerp(SUN_DEEP, smoothstep(GasGiants.DECK, GasGiants.SEA * 1.6, k))


## The light in the shade `k` deep in a giant of tint `tint` (its bands' middle colour), by `day`.
static func ambient(tint: Color, k: float, day: float) -> Color:
	var top := Color(AMB_TOP.r * lerpf(1.0, tint.r, 0.6), AMB_TOP.g * lerpf(1.0, tint.g, 0.6), AMB_TOP.b * lerpf(1.0, tint.b, 0.6))
	var c := top.lerp(AMB_DEEP, smoothstep(GasGiants.DECK, GasGiants.SEA * 1.7, k))
	return c * (0.12 + 0.88 * day)
