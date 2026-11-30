class_name CosmosGate
extends Node3D
## A jump gate in the 3D game (Cosmos): a great ring facing the system's
## middle, its field swirling inside; fly through it to jump to `to`.

const RADIUS := GateLook.RADIUS
const SHADER := GateLook.SHADER

var to := ""


func setup(dest: String, noise: Texture3D) -> void:
	to = dest
	name = "Gate_" + dest
	var accent: Color = Galaxy.empire_color(Galaxy.owner_of(dest))
	GateLook.dress(self, {"accent": accent, "noise": noise})   # (its look: GateLook - edited in Morpheas)


## How far `p` (global) is through the ring's plane, and from its axis.
func crossing(p: Vector3) -> Vector2:
	var l := global_transform.affine_inverse() * p
	return Vector2(l.z, Vector2(l.x, l.y).length())
