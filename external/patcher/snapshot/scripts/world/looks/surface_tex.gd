## The built and grown surfaces' baked materials (tools/make_surface_textures.py - stone, brick, bark, wood...): set as
## each shader's own default, so one load serves every wall, rock and tree (as PlanetLook.ground_layers does the ground's).
extends RefCounted

const TEX := "res://assets/textures/surfaces/surface_layers.png"
const SHADERS := ["building", "rock", "leaf_flora", "farm"]
const WATER := "res://assets/textures/surfaces/water_layers.png"   # (tools/make_water_textures.py)
const WATERS := ["water_surface", "underwater", "underwater_glow"]


static func ensure() -> void:
	var last: Shader = load("res://shaders/world/%s.gdshader" % SHADERS[-1])
	if last.get_default_texture_parameter("surface_tex") != null:
		return
	var t: Texture = load(TEX)
	for s: String in SHADERS:
		(load("res://shaders/world/%s.gdshader" % s) as Shader).set_default_texture_parameter("surface_tex", t)
	var w: Texture = load(WATER)
	for s: String in WATERS:
		(load("res://shaders/world/%s.gdshader" % s) as Shader).set_default_texture_parameter("water_tex", w)
