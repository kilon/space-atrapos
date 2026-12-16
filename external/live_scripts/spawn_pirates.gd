## Debug: a few pirates round you (12-20 m), weak (a hit or two drops them) - to watch them fall (ragdolls).
## python3 tools/live.py run -f external/live_scripts/spawn_pirates.gd
func run():
	var c = tree.current_scene
	var w = c.get("walker")
	if w == null or w.planet == null or w.deck != null:
		return "not on foot on a world"
	var pl = w.planet
	var me: Vector3 = pl.to_local(w.global_position)
	var u := me.normalized()
	var side := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	var made := []
	for k in 4:
		var npc := CosmosNpc.new()
		npc.cosmos = c
		npc.setup(pl, me, randi())
		npc.max_hp = 12.0
		npc.hp = 12.0
		npc.set_meta("band", "")
		npc.set_meta("band_mode", "camp")
		npc.set_meta("band_goal", me)
		npc.set_meta("band_target", null)
		npc.set_meta("band_lead", false)
		c.world.add_child(npc)
		var off := side.rotated(u, k * TAU / 4.0 + 0.4) * (12.0 + k * 2.5)
		var d := (me + off).normalized()
		npc.global_position = pl.to_global(d * (pl.radius + maxf(pl.shape.height(d), 0.0)))
		c.npcs.append(npc)
		made.append(npc.name)
	return "%d pirates round you (12 hp each)" % made.size()
