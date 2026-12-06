## The debug hover, 650 m over the system's megaship (see debug_hover.gd) - to look at it from above.
## python3 tools/live.py run -f external/live_scripts/debug_hover_over_mega.gd
func run():
	var c = tree.current_scene
	var f = c.get_node_or_null("MegaFleet")
	var m = f.mega() if f else null
	var w = c.get("walker")
	if m == null:
		return "no megaship in this system"
	if w == null or w.planet == null or w.deck != null:
		return "not on foot on a world"
	w.set_meta("jet_top", true)
	w._read_jet()
	w.global_position = m.global_position + (m.global_position - w.planet.global_position).normalized() * 650.0
	w.velocity = Vector3.ZERO
	w._flying = true
	w.on_ground = false
	return "hovering 650 m over the %s" % m.record.get("name")
