class_name CosmosStar
extends Node3D
## The system's star in the 3D game (Cosmos): a boiling sphere (its StarGen
## colours - the 2D game's sun) and a glow around it seen from anywhere in the
## system.

const SIZE_TO_R := 9.0         # a 2D star's radius (px) -> its radius (m)
const SHADER := StarLook.SHADER
const GLOW := StarLook.GLOW

var radius := 8000.0
var color := Color(1.0, 0.9, 0.6)


func setup(system_id: String, noise: Texture3D) -> void:
	name = "Star"
	var t: Dictionary = Galaxy.STARS.get(str(Galaxy.system(system_id).get("star", "yellow")), Galaxy.STARS["yellow"])
	radius = float(t["radius"]) * SIZE_TO_R
	color = t["color"]
	var spec := {}
	if Galaxy.SYSTEMS.has(system_id):
		spec = Galaxy.star_spec(system_id)
	StarLook.dress(self, {"radius": radius, "color": color, "spec": spec, "noise": noise})   # (its look: StarLook - edited in Morpheas)
