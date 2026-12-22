extends RefCounted
## After a change to PlanetShape's ground (its script reloaded): every world's ground built again in place, whoever stands
## on it set on top of it. Run: python3 tools/live.py run -f external/live_scripts/reshape_ground.gd
var tree: SceneTree
func run():
	var c = tree.current_scene
	var out := []
	for p in c.planets:
		if p.shape.kind == "gas":
			continue
		p.shape.crags_clear()
		p._reshape_near(Vector3.ZERO, p.radius * 3.0)
		out.append(str(p.name))
	var w = c.get("walker")
	for n in [w, c.ship]:
		if n == null or not is_instance_valid(n) or not n.is_inside_tree():
			continue
		for p in c.planets:
			if p.shape.kind == "gas":
				continue
			var l: Vector3 = p.to_local(n.global_position)
			var g: float = p.radius + p.shape.surface(l.normalized())
			if l.length() < g and l.length() > g - 40.0 and not p.shape.carved_near(l):
				n.global_position = p.to_global(l.normalized() * (g + (0.3 if n == w else 3.0)))
				out.append("%s lifted %.1f m" % [n.name, g - l.length()])
	return out
