## The built and grown surfaces' baked materials (tools/make_surface_textures.py - stone, brick, bark, wood...): set as
## each shader's own default, so one load serves every wall, rock and tree (as PlanetLook.ground_layers does the ground's).
extends RefCounted

const TEX := "res://assets/textures/surfaces/surface_layers.png"
const SHADERS := ["building", "road", "farm"]
const LEAVES := "res://assets/textures/trees/leaf_layers.png"   # (tools/make_tree_textures.py: the leaf cards' sprays, the crowns' foliage)
const BARK := "res://assets/textures/trees/bark_layers.png"
const ROCK := "res://assets/textures/rocks/rock_layers.png"   # (tools/make_rock_textures.py: the stones, a grain, lichen)
const STONES := ["rock", "cave", "deposit"]
const WATER := "res://assets/textures/surfaces/water_layers.png"   # (tools/make_water_textures.py)
const WATERS := ["water_surface", "underwater", "underwater_glow"]


static func ensure() -> void:
	var last: Shader = load("res://shaders/world/%s.gdshader" % SHADERS[-1])
	if last.get_default_texture_parameter("surface_tex") != null:
		return
	var t: Texture = load(TEX)
	for s: String in SHADERS:
		(load("res://shaders/world/%s.gdshader" % s) as Shader).set_default_texture_parameter("surface_tex", t)
	var lf: Shader = load("res://shaders/world/leaf_flora.gdshader")
	lf.set_default_texture_parameter("leaf_tex", load(LEAVES))
	lf.set_default_texture_parameter("bark_tex", load(BARK))
	(load("res://shaders/world/leaf_cast.gdshader") as Shader).set_default_texture_parameter("leaf_tex", load(LEAVES))
	var rk: Texture = load(ROCK)
	for s: String in STONES:
		(load("res://shaders/world/%s.gdshader" % s) as Shader).set_default_texture_parameter("rock_tex", rk)
	var w: Texture = load(WATER)
	for s: String in WATERS:
		(load("res://shaders/world/%s.gdshader" % s) as Shader).set_default_texture_parameter("water_tex", w)
