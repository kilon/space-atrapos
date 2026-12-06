## The megaship back on its own way: the pin and the time shift (mega_over_me.gd, ...) taken off.
## python3 tools/live.py run -f external/live_scripts/mega_route.gd
func run():
	var f = tree.current_scene.get_node_or_null("MegaFleet")
	if f == null:
		return "no megaship fleet here"
	f.s.erase("pin")
	f.s.erase("shift")
	return "back on its route"
