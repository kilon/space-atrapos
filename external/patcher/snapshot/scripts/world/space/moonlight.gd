extends RefCounted
## Moonlight (no class_name: loaded by path - `load("res://scripts/world/space/moonlight.gd")`): by night the brightest
## moon in your sky lights the ground - a second directional light ("Moonlight", the Cosmos's child, made when missing),
## cool, its strength by how full the moon is (the sun's side of it turned to you), how big it looks and how high it
## stands; on a moon, the world it circles lights it the same way. Night only (it fades out with the daylight). It casts
## the shadows by night in the sun's place (the sun's own switched off then) - one shadow map either way, no extra cost.
## Godot's own DirectionalLight3D: nothing drawn in the sky for it (SKY_MODE_LIGHT_ONLY - the moon's mesh is its disc).

const MAX_E := 0.42                      # its energy, a full moon high in a dark sky (the sun's is 1.0)
const COLOR := Color(0.72, 0.8, 1.0)     # cool, silvery
const SIZE_REF := 0.03                   # rad (radius / distance): a moon this big or bigger counts in full
const SIZE_MIN := 0.45                   # (a small far moon: still this much)
const AMBIENT_K := 0.35                  # how much it lifts the night's ambient (x its energy x COLOR)


## The light (made if missing). Called each frame by Cosmos (cw_frame.gd) with the world you're on (`lp`, may be null),
## the daylight there (`day` 0 night - 1 day) and `on`: false indoors, underground, in a port. Returns its energy now
## (0 when off) - the caller lifts the ambient with it.
static func step(c: Node3D, lp: Node3D, day: float, on: bool, shadows: bool) -> float:
	var ml: DirectionalLight3D = c.get_node_or_null("Moonlight")
	if ml == null:
		ml = DirectionalLight3D.new()
		ml.name = "Moonlight"
		ml.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		ml.light_color = COLOR
		ml.shadow_blur = 1.5
		ml.shadow_bias = 0.08
		ml.shadow_normal_bias = 2.5
		ml.light_energy = 0.0
		ml.visible = false
		c.add_child(ml)
	var best := 0.0
	var dir := Vector3.ZERO
	var night := 1.0 - day
	if on and lp != null and night > 0.01:
		var eye: Vector3 = c.focus().global_position
		var up := (eye - lp.global_position).normalized()
		var star: Node3D = c.get("star")
		var lid := str(lp.get("rec").get("id", ""))
		var parent := str(lp.get("rec").get("moon_of", ""))
		for p in (c.get("planets") as Array):
			if p == lp or not is_instance_valid(p):
				continue
			var rec: Dictionary = p.get("rec")
			var id := str(rec.get("id", ""))
			if not (str(rec.get("moon_of", "")) == lid or (parent != "" and (id == parent or str(rec.get("moon_of", "")) == parent))):
				continue   # (only this world's moons, or - on a moon - its world and its sister moons)
			var to: Vector3 = (p as Node3D).global_position - eye
			var dist := to.length()
			if dist < 1.0:
				continue
			var d := to / dist
			var high := smoothstep(-0.03, 0.2, d.dot(up))
			if high <= 0.0:
				continue
			var sun_from: Vector3 = (star.global_position - (p as Node3D).global_position).normalized() if star else -d
			var full := 0.5 * (1.0 + sun_from.dot(-d))   # (the lit side turned to you: 1 full, 0 new)
			var size := clampf(float(p.get("radius")) / dist / SIZE_REF, SIZE_MIN, 1.0)
			var e := MAX_E * full * size * high * night
			if e > best:
				best = e
				dir = -d   # (the light travels from the moon to you)
	var shown := best > 0.005
	if ml.visible != shown:
		ml.visible = shown
	ml.light_energy = best
	ml.shadow_enabled = shown and shadows and best > 0.05
	if shown:
		ml.global_basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
		var sun: DirectionalLight3D = c.get("light")
		if sun:   # (its shadows as the sun's: the same reach and splits)
			ml.directional_shadow_mode = sun.directional_shadow_mode
			ml.directional_shadow_max_distance = sun.directional_shadow_max_distance
			ml.directional_shadow_split_1 = sun.directional_shadow_split_1
			ml.directional_shadow_split_2 = sun.directional_shadow_split_2
			ml.directional_shadow_split_3 = sun.directional_shadow_split_3
			ml.directional_shadow_blend_splits = sun.directional_shadow_blend_splits
	return best
