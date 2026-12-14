extends RefCounted
## Proteas's game API, Delphi style (a draft - TODO Proteas 2): the game as objects with properties and methods, named
## the Delphi way (TPlayer, TShip, TPlanet, TMission, TNpc, TGalaxy; PascalCase properties you read and set - `Game.Player.
## Credits += 100` - and verbs for methods - `Game.Ship.Repair()`), easy to type in the console. Reached from Game
## (pt_game.gd): Game.Player, Game.Ship, Game.Ships, Game.Planet, Game.Planets, Game.Missions, Game.NPCs, Game.Universe (a TGalaxy).
## Each object wraps the game's own (a node or a record) and is made when asked for - cheap, never stored by the game.
## Safe off the main thread (a debugged script): changes wait for the main thread. No class_name: loaded by path.
##
## The classes (each file here one): player.gd TPlayer, ship.gd TShip, ships.gd TShips, planet.gd TPlanet, planets.gd
## TPlanets, mission.gd TMission, missions.gd TMissions, npc.gd TNpc, npcs.gd TNpcs, galaxy.gd TGalaxy + TSystem.

const DIR := "res://scripts/proteas/api/"
const GAME := "res://scripts/proteas/pt_game.gd"


static func make(cls: String, arg: Variant = null) -> Object:
	var o: Object = load(DIR + cls + ".gd").new()
	if arg != null and o.has_method("_wrap"):
		o.call("_wrap", arg)
	return o


## `c` on the main thread (now when already there).
static func main(c: Callable) -> Variant:
	return load(GAME)._m(c)


static func world() -> Node:
	return load(GAME).world()


## The reference: every class's members as [class, member, what it is] (Game.Api() prints it; the docs list it).
static func members() -> Array:
	var out: Array = []
	for cls in ["player", "ship", "ships", "planet", "planets", "mission", "missions", "npc", "npcs", "galaxy", "system"]:
		var s: GDScript = load(DIR + cls + ".gd")
		var help: Variant = s.get_script_constant_map().get("HELP")
		for h in (help if help is Array else []):
			out.append([str(s.get_script_constant_map().get("NAME", cls)), h[0], h[1]])
	return out


static func help() -> String:
	var lines: Array = []
	var last := ""
	for r in members():
		if r[0] != last:
			lines.append("%s:" % r[0])
			last = r[0]
		lines.append("  %-26s %s" % [r[1], r[2]])
	return "\n".join(lines)
