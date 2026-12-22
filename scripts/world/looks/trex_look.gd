extends RefCounted
## The tyrannosaur's look: one seamless skin, 12.2 m long at its real size - the deep boxed skull with its rust brow
## ridges and deep-set golden eyes, the mouth a little open on its teeth, scutes down the neck and back, folds at the neck
## and the joints, thick legs on three clawed toes, the little two-fingered arms; a scaled hide in olive and bronze,
## dark bands down from the back, a sandy belly.
##   The mesh and its skin are traced from the user's reference sheet by tools/make_trex.py (its outlines the sections of
##   one volume whose surface is the mesh - no part stuck on another; its colours and relief the sheet's, laid on in the
##   rest pose by creature_skin.gdshader), then saved by tools/bake_trex.gd: to change its shape, change the maker's tables
##   and run both.
## build(seed, params) -> {mesh, material, size}. Used by the game (scripts/world/life/cosmos_trex.gd: its bones and
## moves) and Morpheas. No class_name (loaded by path - live code).

const DIR := "res://assets/creatures/trex/"
const MESH := DIR + "trex.res"
const SHADER := "res://shaders/world/creature_skin.gdshader"
const SIZE := Vector3(2.8, 4.95, 12.2)
const TINT := Color(0.86, 0.84, 0.82)   # (over the whole hide)


static func build(_seed := 0, _params := {}) -> Dictionary:
	return {"mesh": load(MESH), "material": material(), "size": SIZE}


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	m.set_shader_parameter("skin_tex", load(DIR + "skin.png"))
	m.set_shader_parameter("relief_tex", load(DIR + "relief.png"))
	m.set_shader_parameter("tint", TINT)
	return m
