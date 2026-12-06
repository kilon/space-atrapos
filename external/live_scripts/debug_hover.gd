## The debug hover (the user's: "a hover mode for debugging things"): you on foot given the boot thrusters' top level for
## this session only (walker meta "jet_top" - the save's upgrades untouched): hover where you are when you let go, W / S fly
## along where the camera looks (up and down too), A / D to the side, Space up, F / Ctrl down.
## Run it in the playtest:  python3 tools/live.py run -f external/live_scripts/debug_hover.gd
## Over the megaship instead: debug_hover_over_mega.gd. Off: debug_hover_off.gd.
func run():
	var w = tree.current_scene.get("walker")
	if w == null or w.planet == null:
		return "not on foot on a world"
	w.set_meta("jet_top", true)
	w._read_jet()
	w._flying = true
	w.on_ground = false
	w.velocity = Vector3.ZERO
	w.global_position += (w.global_position - w.planet.global_position).normalized() * 3.0
	return "hovering (thrusters level %d)" % w.jet_level
