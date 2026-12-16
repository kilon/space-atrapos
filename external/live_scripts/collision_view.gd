## The collision view on / off - the same as typing Game.collisions() in the console's Proteas tab.
## python3 tools/live.py run -f external/live_scripts/collision_view.gd
func run():
	var on: bool = load("res://scripts/proteas/pt_game.gd").collisions()
	return "collision view " + ("on" if on else "off")
