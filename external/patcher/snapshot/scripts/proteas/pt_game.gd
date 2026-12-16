extends RefCounted
## Proteas's Game: the game at a high level, for scripts and the console's Proteas tab (`Game.credits()`,
## `Game.give("ore", 5)`, `Game.after(2, func(): Game.say("hi"))`). No class_name (load by path: const Game :=
## preload(...)); every function static. Safe from any thread: called off the main thread (a debugged script runs on a
## worker) it waits for the main thread to do it. HELP is the reference (Game.help() - and the Archive's Proteas book).

## [the call as GDScript writes it, what it does] - the reference, in order.
const HELP := [
	["Game.help()", "this list"],
	["Game.world()", "the 3D game's root (the Cosmos node) - null at the title"],
	["Game.playing()", "true when a game is loaded"],
	["Game.player()", "your data (PlayerData: credits, items, equipment, skills...)"],
	["Game.credits()", "your credits (drachmae)"],
	["Game.giveCredits(n)", "n credits more (fewer when negative)"],
	["Game.items()", "your cargo: {item id -> count}"],
	["Game.count(id)", "how many of item `id` you hold"],
	["Game.give(id, n)", "n of item `id` into your cargo (as much as fits) - the number taken"],
	["Game.take(id, n)", "n of item `id` out of your cargo - true when you had them"],
	["Game.itemIds()", "every item id the game knows"],
	["Game.fuel()", "your ship's fuel, 0 to 1"],
	["Game.refuel()", "fills the tank"],
	["Game.ship()", "your ship (CosmosShip) - null when it's elsewhere"],
	["Game.hull()", "your hull's strength now"],
	["Game.repair()", "hull and shield full again"],
	["Game.walker()", "you on foot (CosmosWalker) - null when in the ship"],
	["Game.onFoot()", "true when you're walking"],
	["Game.position()", "where you are in the world (a Vector3, metres)"],
	["Game.system()", "the star system you're in (its id)"],
	["Game.systems()", "every system's id"],
	["Game.systemInfo(id)", "a system's record (name, owner, planets, stations...)"],
	["Game.planets()", "the planets of this system (CosmosPlanet nodes)"],
	["Game.planet()", "the planet you're on or nearest (CosmosPlanet) - null in deep space"],
	["Game.ships()", "the other ships here (CosmosNpcShip nodes)"],
	["Game.say(text)", "a line in the event log"],
	["Game.say(text, kind)", "... coloured as kind: info, combat, danger, good, loot, mission, quest"],
	["Game.show(value)", "a value printed in the console's Proteas tab"],
	["Game.pause()", "the game paused"],
	["Game.resume()", "running again"],
	["Game.speed(x)", "time runs x times as fast (1 = normal; 0.25 slow motion)"],
	["Game.after(s, func(): ...)", "the function run once, s seconds from now - a handle (Game.cancel(it))"],
	["Game.every(s, func(): ...)", "the function run every s seconds - a handle (Game.cancel(it))"],
	["Game.cancel(handle)", "an after / every stopped"],
	["Game.cancelAll()", "every after / every stopped"],
	["Game.find(name)", "the first node in the world called `name` (* wildcards) - null none"],
	["Game.findAll(name)", "every node in the world called `name` (* wildcards)"],
	["Game.group(g)", "the nodes in group `g`"],
	["Game.inspect(object)", "an object's properties as text"],
	["Game.shot(path)", "a screenshot saved to `path` (user://... or a folder)"],
	["Game.save()", "the game saved (as the Esc menu's Save)"],
	["Game.run(path)", "a .cpc / .gd script's run (or main) called - what it returns"],
	["Game.setting(key)", "a setting's value (Settings: master_volume, fov...)"],
	["Game.setting(key, v)", "a setting changed (and applied)"],
	["Game.collisions()", "the collision shapes near you shown or hidden (true / false to set it)"],
]

## after: / every: handles still running: id -> {t, every, cb, left}
static var _timers := {}
static var _next := 1
## The console's Proteas tab output (show) - set by it; prints when none.
static var out: Callable = Callable()


## Runs `c` on the main thread (now when already on it, else waits for it).
static func _m(c: Callable) -> Variant:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		return c.call()
	var box := [null]
	var sem := Semaphore.new()
	var job := func():
		box[0] = c.call()
		sem.post()
	job.call_deferred()
	sem.wait()
	return box[0]


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func help() -> String:
	var lines: Array = []
	for h: Array in HELP:
		lines.append("%-30s %s" % [h[0], h[1]])
	lines.append("")
	lines.append("The game as objects (Delphi style - Game.api() lists their members):")
	for k in OBJECTS:
		lines.append("%-30s %s" % ["Game." + k, OBJECTS[k][1]])
	return "\n".join(lines)


# --- The game as objects (scripts/proteas/api/ - Delphi style: TPlayer, TShip, TPlanet...) ----------------------------

## Game.<name> -> [its class's file in api/, what it is] (Code Insight completes them and their members).
const OBJECTS := {
	"Player": ["player", "you: TPlayer - Credits, Fuel, Cargo, Give(id, n), Reputation(e)..."],
	"Ship": ["ship", "your ship: TShip - Hull, Shield, Position, Speed, Repair(), Damage(n)..."],
	"Ships": ["ships", "the other ships here: TShips - Items, Count, Near(m), Nearest, OfEmpire(e)..."],
	"Planet": ["planet", "the planet you're on or nearest: TPlanet - Radius, Sea, HeightAt(dir)..."],
	"Planets": ["planets", "this system's planets and the recipe kitchen: TPlanets - Items, Make(template, variant, seed)..."],
	"Missions": ["missions", "your missions and the offers where you're docked: TMissions - Active, Offers..."],
	"NPCs": ["npcs", "the people about: TNpcs - Items, Citizens, Hostile, Near(m), Nearest..."],
	"Universe": ["galaxy", "the star systems and the empires: TGalaxy - Current, Systems, System(id), Relation(a, b)..."],
}
const API := "res://scripts/proteas/api/api.gd"

static var Player: Object:
	get: return load(API).make("player")
static var Ship: Object:
	get: return load(API).make("ship", ship())
static var Ships: Object:
	get: return load(API).make("ships")
static var Planet: Object:
	get:
		var n := planet()
		return load(API).make("planet", n) if n else null
static var Planets: Object:
	get: return load(API).make("planets")
static var Missions: Object:
	get: return load(API).make("missions")
static var NPCs: Object:
	get: return load(API).make("npcs")
static var Universe: Object:
	get: return load(API).make("galaxy")


## Every object's members, by class (TPlayer: Credits ...).
static func api() -> String:
	return load(API).help()


# --- The world -------------------------------------------------------------------------------------------------------

static func world() -> Node:
	return _m(func():
		var t := _tree()
		if t == null:
			return null
		var cs := t.current_scene
		if cs and cs.has_method("walker_bumps"):
			return cs
		for c in t.root.get_children():
			if c.has_method("walker_bumps"):
				return c
		return null)


static func playing() -> bool:
	return world() != null


static func player() -> Node:
	return CosmosGame.data


static func credits() -> int:
	return int(CosmosGame.data.credits) if CosmosGame.data else 0


static func giveCredits(n: int) -> int:
	return _m(func():
		if CosmosGame.data == null:
			return 0
		if n >= 0:
			CosmosGame.data.add_credits(n)
		else:
			CosmosGame.data.credits = maxi(0, int(CosmosGame.data.credits) + n)
		return int(CosmosGame.data.credits))


static func items() -> Dictionary:
	return (CosmosGame.data.items as Dictionary).duplicate() if CosmosGame.data else {}


static func count(id: String) -> int:
	return int(CosmosGame.data.count(id)) if CosmosGame.data else 0


static func give(id: String, n := 1) -> int:
	return _m(func():
		if CosmosGame.data == null or not Items.exists(id):
			return 0
		var k := mini(n, int(CosmosGame.data.room_for(id)))
		if k > 0:
			CosmosGame.data.add_item(id, k)
		return k)


static func take(id: String, n := 1) -> bool:
	return _m(func(): return CosmosGame.data != null and bool(CosmosGame.data.remove_item(id, n)))


static func itemIds() -> Array:
	return Items.ITEMS.keys()


static func fuel() -> float:
	return float(CosmosGame.data.fuel_level()) if CosmosGame.data else 0.0


static func refuel() -> void:
	_m(func():
		if CosmosGame.data:
			CosmosGame.data.add_fuel(float(CosmosGame.data.fuel_max())))


static func ship() -> Node:
	var w := world()
	return w.get("ship") if w else null


static func hull() -> float:
	var s := ship()
	return float(s.hull) if s else 0.0


static func repair() -> void:
	_m(func():
		var s := ship()
		if s:
			s.hull = s.max_hull
			s.shield = s.max_shield)


static func walker() -> Node:
	var w := world()
	return w.get("walker") if w else null


static func onFoot() -> bool:
	var wk := walker()
	return wk != null and is_instance_valid(wk) and wk.is_inside_tree()


static func position() -> Vector3:
	return _m(func():
		var wk := walker()
		if wk and is_instance_valid(wk) and wk.is_inside_tree():
			return (wk as Node3D).global_position
		var s := ship()
		return (s as Node3D).global_position if s else Vector3.ZERO)


static func system() -> String:
	var w := world()
	return str(w.get("system_id")) if w else str(Galaxy.current_system)


static func systems() -> Array:
	return Galaxy.systems.keys()


static func systemInfo(id: String) -> Dictionary:
	return Galaxy.system(id)


static func planets() -> Array:
	var w := world()
	return (w.get("planets") as Array).duplicate() if w else []


static func planet() -> Node:
	return _m(func():
		var w := world()
		if w == null:
			return null
		var at := position()
		var best: Node = null
		var bd := INF
		for p in w.get("planets"):
			if is_instance_valid(p):
				var d := (p as Node3D).global_position.distance_to(at) - float(p.get("radius") if "radius" in p else 0.0)
				if d < bd:
					bd = d
					best = p
		return best)


static func ships() -> Array:
	var w := world()
	return (w.get("npc_ships") as Array).duplicate() if w else []


# --- Talking ---------------------------------------------------------------------------------------------------------

static func say(text: Variant, kind := "info") -> void:
	_m(func(): GameLog.post(str(text), kind))


static func show(v: Variant) -> void:
	_m(func():
		if out.is_valid():
			out.call(v)
		else:
			print(v))


# --- Time ------------------------------------------------------------------------------------------------------------

static func pause() -> void:
	_m(func(): _tree().paused = true)


static func resume() -> void:
	_m(func(): _tree().paused = false)


static func speed(x: float) -> void:
	_m(func(): Engine.time_scale = clampf(x, 0.0, 16.0))


static func after(s: float, cb: Callable) -> int:
	return _timer(s, cb, false)


static func every(s: float, cb: Callable) -> int:
	return _timer(s, cb, true)


static func cancel(handle: int) -> void:
	_timers.erase(handle)


static func cancelAll() -> void:
	_timers.clear()


static func _timer(s: float, cb: Callable, repeat: bool) -> int:
	return _m(func():
		var id := _next
		_next += 1
		_timers[id] = {"every": maxf(0.01, s) if repeat else 0.0, "cb": cb}
		_tick(id, s)
		return id)


static func _tick(id: int, s: float) -> void:
	var t := _tree()
	if t == null:
		return
	t.create_timer(maxf(0.0, s), false).timeout.connect(func():
		var e: Variant = _timers.get(id)
		if e == null:
			return
		var cb: Callable = e["cb"]
		if not cb.is_valid():
			_timers.erase(id)
			return
		cb.call()
		if float(e["every"]) > 0.0 and _timers.has(id):
			_tick(id, float(e["every"]))
		else:
			_timers.erase(id))


# --- Nodes -----------------------------------------------------------------------------------------------------------

static func find(pattern: String) -> Node:
	var all := findAll(pattern, 1)
	return all[0] if not all.is_empty() else null


static func findAll(pattern: String, most := 1000) -> Array:
	return _m(func():
		var out_n: Array = []
		var w := world()
		var from: Node = w if w else _tree().root
		var todo: Array = [from]
		while not todo.is_empty() and out_n.size() < most:
			var n: Node = todo.pop_back()
			if str(n.name).matchn(pattern):
				out_n.append(n)
			todo.append_array(n.get_children())
		return out_n)


static func group(g: String) -> Array:
	return _m(func(): return _tree().get_nodes_in_group(g))


static func inspect(o: Variant) -> String:
	if not (o is Object) or not is_instance_valid(o):
		return "%s (%s)" % [str(o), type_string(typeof(o))]
	var obj: Object = o
	var lines: Array = ["%s (%s%s)" % [str(obj), obj.get_class(), (", " + str((obj.get_script() as Script).resource_path.get_file())) if obj.get_script() else ""]]
	for p: Dictionary in obj.get_property_list():
		if int(p["usage"]) & (PROPERTY_USAGE_SCRIPT_VARIABLE | PROPERTY_USAGE_EDITOR) and not str(p["name"]).begins_with("_"):
			var v: Variant = obj.get(p["name"])
			var t := str(v)
			lines.append("  %s = %s" % [p["name"], t.substr(0, 80) + ("..." if t.length() > 80 else "")])
	return "\n".join(lines)


static func shot(path: String) -> String:
	return _m(func():
		var p := path
		if DirAccess.dir_exists_absolute(p) or p.ends_with("/"):
			p = p.path_join("proteas_%d.png" % Time.get_unix_time_from_system())
		var img := _tree().root.get_texture().get_image()
		img.save_png(p)
		return p)


static func save() -> bool:
	return _m(func():
		var w := world()
		return w != null and bool(CosmosGame.save(w)))


static func run(path: String) -> Variant:
	var R: GDScript = load("res://scripts/proteas/pt_run.gd")
	return R.run_file(path)


## The collision view: the world's collision shapes near you drawn (Godot's own debug meshes of the Jolt shapes the
## walker and the people are held out by - scripts/world/collide/collide.gd). `on`: null toggles it. True when it's on after.
static func collisions(on: Variant = null) -> bool:
	return _m(func():
		var want: bool = not bool(Engine.get_meta("collide_view", false)) if on == null else bool(on)
		Engine.set_meta("collide_view", want)
		var w := world()
		if w:
			var old := w.get_node_or_null("CollisionView")   # (the first view - sampled; gone)
			if old:
				old.queue_free()
			var wk = w.get("walker")
			var pl = wk.get("planet") if wk else null
			var col: Node = pl.get_node_or_null("Collide") if pl is Node else null
			if col:   # (drawn now - paused too: the view's own refresh runs with the game)
				col.call("_view", wk)
		return want)


static func setting(key: String, to: Variant = null) -> Variant:
	return _m(func():
		if to != null and key in Settings:
			Settings.set(key, to)
			Settings.apply()
			Settings.save_settings()
		return Settings.get(key) if key in Settings else null)
