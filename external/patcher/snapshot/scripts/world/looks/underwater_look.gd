class_name UnderwaterLook
extends RefCounted
## The sea's life's look (CosmosUnderwater scatters, schools and steers it): a sea world's plants - kelp, sea grass,
## corals (branching, domes, fans), sponges, urchins - its boulders, three kinds of fish, a ray, an eel and a
## jellyfish, each an ECurve model (art/models/sea/<kind>.glb - on 2026-12-01 made them; edited in Morpheas's
## modelling: the Models browser's Creatures) in its kind's reference colours (REF), recoloured to the world's palette
## (its seed's: recolour - each colour turned by the hue, saturation and brightness between its kind's reference and
## the world's), with vertex colours; UV.x how supple or which part, UV.y the height up it, UV2.x its height - swaying
## in underwater_flora.gdshader or moved in underwater_life.gdshader.

const PLANTS := preload("res://shaders/world/underwater_flora.gdshader")
const LIFE := preload("res://shaders/world/underwater_life.gdshader")
const ROCK := preload("res://shaders/world/rock.gdshader")
const CELL := 24.0              # m: a scatter cell
const RANGE := 60.0             # m: the floor's things this far round the eye (the water's murk hides the edge)
## The models' kinds and the colour each was made in (a world's own colour for it turns the model's from this).
const REF := {"kelp": Color(0.396, 0.362, 0.146), "seagrass": Color(0.252, 0.432, 0.208), "coral_branch": Color(0.8, 0.29, 0.24),
	"coral_dome": Color(0.82, 0.3, 0.62), "coral_fan": Color(0.25, 0.55, 0.85), "sponge": Color(0.85, 0.55, 0.3),
	"urchin": Color(0.22, 0.1, 0.2), "fish_shoal": Color(0.2, 0.3, 0.38), "fish_striped": Color(0.2, 0.28, 0.4),
	"ray": Color(0.22, 0.25, 0.17), "eel": Color(0.3, 0.35, 0.16), "jelly": Color(0.62, 0.4, 1.0), "rock": Color.WHITE}
const STRIPE_REF := Color(0.95, 0.78, 0.19)   # (the striped fish's stripe as made)


## A sea world's life (design_of): params {shape (its PlanetShape - its look)}.
static func build(seed: int, params: Dictionary) -> Dictionary:
	return design_of(params["shape"], seed)


## (Worker) A sea world's undersea life, from its seed and palette: the
## plants' kinds (their models' arrays in the world's colours, how thick, how deep,
## how big, how clustered), the fish (three kinds), a ray, an eel, a jellyfish.
static func design_of(shape: PlanetShape, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 53 + 17
	var L := shape.look
	var leaf: Color = L.get("land_mid", Color(0.3, 0.45, 0.25))
	if L.has("flora"):
		leaf = leaf.lerp(L["flora"], float(L.get("flora_k", 0.0)) * 0.6)
	var sand: Color = L.get("land_low", Color(0.7, 0.65, 0.5))
	var noise := FastNoiseLite.new()
	noise.seed = seed + 5
	noise.frequency = 1.0 / 70.0
	noise.fractal_octaves = 2
	var kelp_c := Color(0.42, 0.34, 0.12).lerp(leaf, 0.2)
	var grass_c := Color(0.22, 0.42, 0.18).lerp(leaf, 0.4)
	var plants: Array = []
	# [kind, arrays, per m^2, patchy 0..1, per cluster, spread m, min depth, max depth, size, height, solid]
	plants.append(_kind("kelp", model("kelp", kelp_c), 0.015, 0.9, 14, 4.5, 4.0, 60.0, Vector2(0.6, 1.3), 9.0, 0.0))
	plants.append(_kind("seagrass", model("seagrass", grass_c), 0.09, 0.85, 30, 3.5, 0.5, 11.0, Vector2(0.7, 1.4), 1.0, 0.0, 44.0))
	plants.append(_kind("coral_branch", model("coral_branch", _vivid(rng)), 0.012, 0.95, 7, 2.5, 1.2, 18.0, Vector2(0.6, 1.5), 1.1, 0.4, 48.0))
	plants.append(_kind("coral_dome", model("coral_dome", _vivid(rng)), 0.008, 0.95, 5, 3.0, 1.0, 20.0, Vector2(0.5, 1.6), 0.6, 0.7, 48.0))
	plants.append(_kind("coral_fan", model("coral_fan", _vivid(rng)), 0.007, 0.9, 5, 3.0, 2.5, 26.0, Vector2(0.7, 1.4), 1.3, 0.0, 48.0))
	plants.append(_kind("sponge", model("sponge", _vivid(rng).lerp(Color(0.85, 0.6, 0.2), 0.4)), 0.007, 0.8, 4, 3.0, 3.0, 60.0, Vector2(0.6, 1.4), 0.9, 0.25, 56.0))
	plants.append(_kind("urchin", model("urchin", Color(0.12, 0.06, 0.12).lerp(_vivid(rng), 0.25)), 0.02, 0.7, 8, 2.0, 0.8, 40.0, Vector2(0.7, 1.3), 0.25, 0.0, 40.0))
	var fish: Array = []
	for i in 3:
		var hue := rng.randf()
		var back := Color.from_hsv(hue, rng.randf_range(0.3, 0.7), rng.randf_range(0.25, 0.5))
		rng.randf_range(0.1, 0.5)   # (the stripe's hue was drawn here: the model's stripe turns with its back now)
		if i == 0:   # (one silver shoal fish, small and many - as its model is)
			back = REF["fish_shoal"]
		fish.append({"arrays": model("fish_shoal", back) if i == 0 else model("fish_striped", back), "size": rng.randf_range(0.16, 0.24) if i == 0 else rng.randf_range(0.25, 0.45),
			"n": 46 if i == 0 else rng.randi_range(14, 24), "spread": 3.5 if i == 0 else 2.2})
	var ray_c := Color.from_hsv(rng.randf_range(0.05, 0.6), rng.randf_range(0.2, 0.5), rng.randf_range(0.18, 0.32))
	var eel_c := Color.from_hsv(rng.randf_range(0.1, 0.4), rng.randf_range(0.4, 0.7), rng.randf_range(0.25, 0.45))
	var jelly_c := Color.from_hsv(rng.randf_range(0.45, 0.95), rng.randf_range(0.4, 0.8), 1.0)
	return {"seed": seed, "noise": noise, "plants": plants, "fish": fish,
		"rocks": 0.009, "rock_tone": sand.lerp(Color(0.32, 0.36, 0.3), 0.6).darkened(0.25),
		"ray": {"arrays": model("ray", ray_c), "size": 1.0},
		"eel": {"arrays": model("eel", eel_c), "size": rng.randf_range(3.5, 6.0)},
		"jelly": {"arrays": model("jelly", jelly_c), "size": rng.randf_range(0.28, 0.42), "glow": rng.randf_range(0.8, 1.6)}}


static func _kind(kind: String, arrays: Array, dens: float, patchy: float, per: int, spread: float, mn: float, mx: float, size: Vector2, h: float, solid: float, near := RANGE + CELL) -> Dictionary:
	return {"kind": kind, "arrays": arrays, "dens": dens, "patchy": patchy, "per": per, "spread": spread, "min": mn, "max": mx, "size": size, "h": h, "solid": solid, "near": near}


static func _vivid(rng: RandomNumberGenerator) -> Color:
	var hues := [0.0, 0.03, 0.08, 0.13, 0.55, 0.8, 0.88, 0.95]   # (reefs' reds, oranges, yellows, blues, purples, pinks)
	return Color.from_hsv(fmod(hues[rng.randi() % hues.size()] + rng.randf_range(-0.02, 0.02) + 1.0, 1.0), rng.randf_range(0.5, 0.85), rng.randf_range(0.6, 0.95))


static var _rock: Mesh


## A boulder of the sea floor (its model: art/models/sea/rock.glb).
static func rock_mesh() -> Mesh:
	if _rock == null:
		_rock = FaunaModels.mesh_of(arrays_of("rock"))
	return _rock


## (A save in Morpheas) The boulder made again (the sea's next design reads its models again: FaunaModels.forget).
static func forget() -> void:
	_rock = null


## (Any thread) Kind `kind`'s model's arrays as made (FaunaModels: read once, shared).
static func arrays_of(kind: String) -> Array:
	return (FaunaModels.arrays(FaunaModels.sea(kind)) as Array)[0]


## (Any thread) Kind `kind`'s model in colour `col` (its colours turned from its reference's, REF, to it): a copy.
static func model(kind: String, col: Color) -> Array:
	return recolour(arrays_of(kind), REF.get(kind, col), col)


## Arrays `a` (a copy) with each vertex colour turned as `from` turns to `to`: its hue by theirs, its saturation and
## brightness in proportion.
static func recolour(a: Array, from: Color, to: Color) -> Array:
	var out := a.duplicate()
	if not a[Mesh.ARRAY_COLOR] is PackedColorArray or from.is_equal_approx(to):
		return out
	var dh := to.h - from.h
	var ks := to.s / maxf(from.s, 0.02)
	var kv := to.v / maxf(from.v, 0.02)
	var cols: PackedColorArray = (a[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	for i in cols.size():
		var c := cols[i]
		cols[i] = Color.from_hsv(fposmod(c.h + dh, 1.0), clampf(c.s * ks, 0.0, 1.0), clampf(c.v * kv, 0.0, 1.0), c.a)
	out[Mesh.ARRAY_COLOR] = cols
	return out


static func life_material(kind: int, size: float, spread: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LIFE
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("spread", spread)
	return m
