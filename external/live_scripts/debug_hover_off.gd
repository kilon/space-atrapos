## The debug hover off: the boot thrusters back to your upgrades' level (you fall if that level can't hover).
## python3 tools/live.py run -f external/live_scripts/debug_hover_off.gd
func run():
	var w = tree.current_scene.get("walker")
	if w == null:
		return "no walker"
	w.remove_meta("jet_top")
	w._read_jet()
	return "thrusters back to level %d" % w.jet_level
