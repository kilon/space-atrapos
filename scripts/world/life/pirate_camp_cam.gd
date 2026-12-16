extends Node3D
## A pirate camp's node (no class name, no members): the camera's line (Cosmos.camera_clear -> cam_hit) stops at its palisade, walls,
## decks and props exactly where a shot does (PirateDirector.bolt_t), so the camera never clips through a building or its interior.

func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var c := get_tree().current_scene
	var pd := c.get_node_or_null("PirateDirector") if c else null
	if pd == null or not pd.has_method("bolt_t"):
		return INF
	return pd.bolt_t(get_parent(), o, dir, limit)
