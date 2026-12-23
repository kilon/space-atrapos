extends Node
## The river boats in the 3D game (the Sea node's child "Rivers" - CosmosSea makes it): a sea world's barges
## sailing its rivers between its Minoan cities and to their harbours (river_traffic.gd's timetable: where each
## is a function of the galaxy's clock, nothing saved). Far from you a boat is only its timetable; within
## NEAR it's there - its hull, its oars pulling (shipped when it's moored), its lanterns by night - one mesh of
## its empire's barge shared by all of them (CosmosSea.meshes_for), posed every frame near, less often further.
## You ride them: step aboard from the steps their berth lies beside (or drop onto a deck from the quay, or climb up
## out of the water), sit on a thwart, and it carries you on its round - round the ring, out by the outlet, down the
## rivers to the next city or the harbour (river_barge.gd: its deck under your feet, CosmosWalker's deck API). Off
## onto a step or a quay level with it, or over the side into the water; a save made aboard loads aboard.
## Live: a world whose water was made before the cities' cuts and the forks (PlanetWater.VERSION) has it made
## again here on a worker and put in whole - its harbours, sea routes and the ground near you made again (heal).

const RT := preload("res://scripts/world/sea/river_traffic.gd")
const BARGE := preload("res://scripts/world/sea/river_barge.gd")
const BM := preload("res://scripts/world/sea/barge_meshes.gd")
const VS := preload("res://scripts/world/sea/vessel_space.gd")
const VC := preload("res://scripts/world/life/vessel_crew.gd")
const LOOK := preload("res://scripts/world/looks/hover_barge_look.gd")
const STOP_NEAR := 400.0         # m: a stop's sign made within this of you
const CLIMB_V := 9.0             # m/s: a barge going slower than this you can climb aboard (a click by it)
const DUG_V := 5                 # (TownPlaces.ground's: the canals' dug ground - with TownCivic 4, Minoa's wider; 5 deeper: TownPlaces.HEADROOM)
const NEAR := 1300.0             # m: a boat there within this of you
const GONE := 1600.0
const NEAR_WORLD := 9000.0       # m over its ground: a world's river traffic worked out
const FAR_POSE_M := 260.0
const FAR_HZ := 20.0
const SAY_EVERY := 6.0            # s: where a barge is bound named again at the most this often

var _w := {}                     # CosmosPlanet -> {job, out, lines, boats {id: Node3D}, ready, key}
var _heal := {}                  # CosmosPlanet -> {job, out} (its water made again)
var _check_t := 0.0
var _restore := {}               # (a save made aboard: CosmosGame.extra "river")
var _restore_t := 0.0
var _note_t := 0.0
var _say_t := 0.0
var _said: Node3D = null
static var _data := {}           # world key -> lines (made once a session)


func _sea() -> Node:
	return get_parent()


func _ready() -> void:
	process_priority = -4   # (after the Sea, before the walker: its deck where it is this frame)
	if CosmosGame.extra.has("river"):
		_restore = (CosmosGame.extra["river"] as Dictionary).duplicate()


func _exit_tree() -> void:
	for pl in _w:
		if int(_w[pl].get("job", -1)) >= 0:
			Jobs.drop(int(_w[pl]["job"]))
	for pl in _heal:
		if int(_heal[pl].get("job", -1)) >= 0:
			Jobs.drop(int(_heal[pl]["job"]))


static func _key(pl) -> String:
	return "%s:%d:v%d:f%d" % [str(pl.rec.get("id", pl.rec.get("name", ""))), int(pl.rec.get("seed", 0)), PlanetWater.VERSION, RT.FMT]


func _process(delta: float) -> void:
	var sea := _sea()
	if sea == null or sea.cosmos == null or not sea.cosmos.get("built"):
		return
	var f: Node3D = sea.cosmos.focus()
	if f == null:
		return
	if _aboard() == null:   # (none of them under your feet: 60 times a second)
		delta = (load("res://scripts/core/pace.gd") as GDScript).due(self, delta, 60.0)
		if delta <= 0.0:
			return
	var t: float = Galaxy.time
	_check_t -= delta
	var check := _check_t <= 0.0
	if check:
		_check_t = 0.5
	for pl in sea.cosmos.planets:
		if check and is_instance_valid(pl) and pl.shape != null and not pl.towns.is_empty() and (pl.shape.sea != 1 or pl.shape.water == null):
			_heal_dug(pl, f)
		if not is_instance_valid(pl) or pl.shape == null or pl.shape.sea != 1 or pl.towns.is_empty() or pl.shape.water == null:
			continue
		var fl: Vector3 = pl.to_local(f.global_position)
		var near: bool = fl.length() < pl.radius + NEAR_WORLD
		if not near and not _w.has(pl):
			continue
		if int(pl.shape.water.stats.get("v", 1)) < PlanetWater.VERSION:
			_heal_water(pl)   # (its water made again on a worker - the boats sail on meanwhile, on the old: never held up by it)
		if _w.has(pl) and str(_w[pl]["key"]) != _key(pl):
			_retire(pl)   # (its lines made another way since - the hover barges': the boats near carried onto the new)
		var W := _world(pl)
		if not W["ready"]:
			if int(W["job"]) >= 0 and Jobs.done(int(W["job"])):
				Jobs.wait(int(W["job"]))
				W["job"] = -1
				W["lines"] = (W["out"] as Dictionary).get("lines", [])
				_data[W["key"]] = W["lines"]
				W["ready"] = true
			if not W["ready"]:
				continue
		if check:
			_boats(pl, W, fl, near, t)
		var fp := f.global_position
		for id in W["boats"]:
			var b: Node3D = W["boats"][id]
			if not is_instance_valid(b):
				continue
			var acc := float(b.get_meta("acc", 0.0)) + delta
			if acc < 1.0 / FAR_HZ and b.global_position.distance_squared_to(fp) > FAR_POSE_M * FAR_POSE_M:
				b.set_meta("acc", acc)
				continue
			b.set_meta("acc", 0.0)
			b.pose(t)
		_carry_step(pl, W, t)
		_space(pl, W, t)
		if check:
			_stops(pl, W, fl)
	_walker(delta)


## A world's boats (worked out on a worker once you're near it; then kept for the session).
func _world(pl) -> Dictionary:
	if _w.has(pl):
		return _w[pl]
	var key := _key(pl)
	var W := {"job": -1, "ready": false, "lines": [], "boats": {}, "key": key, "out": {}}
	if _data.has(key):
		W["lines"] = _data[key]
		W["ready"] = true
	else:
		var sh: PlanetShape = pl.shape
		var towns: Array = pl.towns
		var ports: Array = CosmosSea.ports_of(pl)
		var out: Dictionary = W["out"]
		W["job"] = Jobs.add(func(): out["lines"] = RT.lines(sh, towns, ports), false, "river boats")
	_w[pl] = W
	return W


## Boats within NEAR of you made (their kind's meshes shared: river_barge.gd), those further let go - not the one
## you're aboard.
func _boats(pl, W: Dictionary, fl: Vector3, near: bool, t: float) -> void:
	var boats: Dictionary = W["boats"]
	var on := _aboard()
	for ln: Dictionary in W["lines"]:
		var id := str(ln["id"])
		var b: Node3D = boats.get(id)
		var st := RT.state(ln, t)
		var d := fl.distance_to(pl.to_local(b.global_position) if b != null and is_instance_valid(b) else st["pos"])
		if b == null and near and d < NEAR:
			var m := BM.barge(str(ln["empire"])) if ln.has("vel") else CosmosSea.meshes_for(str(ln["empire"]), "barge")
			if m.is_empty():
				continue   # (its meshes on a worker: next look)
			b = BARGE.new()
			b.setup(pl, ln, m)
			pl.add_child(b)
			boats[id] = b
			b.pose(t)
		elif b != null and b != on and (not near or d > GONE):
			b.queue_free()
			boats.erase(id)
		if b != null and is_instance_valid(b):
			var cast := d < 220.0
			for c in b.find_children("*", "MeshInstance3D", true, false):
				(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- You aboard: stepping on and off, its seats, where it's bound, saved aboard --------------------

## The barge you're aboard (or null).
func _aboard() -> Node3D:
	var sea := _sea()
	var w: Variant = sea.cosmos.get("walker") if sea and sea.cosmos else null
	if w == null or not is_instance_valid(w):
		return null
	var d: Variant = w.get("deck")
	if d == null or not is_instance_valid(d) or not (d as Node).has_meta("river_barge"):
		return null
	return d


## Where barge `b` is bound, by name.
func dest_of(b: Node3D) -> String:
	var e: Array = b.bound_for()
	var pl = b.planet
	if str(e[0]) == "town":
		return str(pl.towns[int(e[1])].get("name", "the city")) if int(e[1]) < pl.towns.size() else "the city"
	var ports: Array = CosmosSea.ports_of(pl)
	return str(ports[int(e[1])].get("name", "the harbour")) if int(e[1]) < ports.size() else "the harbour"


func _title(b: Node3D) -> String:
	return "the barge %s" % str(b.ln["name"])


## (Each frame) You and the barges: onto a deck from a step level with it (or the quay, dropped onto it), off onto a
## step, a quay or a pier level enough with it, over its side into the water; where it's bound named as you come near;
## where you are aboard kept for a save.
func _walker(delta: float) -> void:
	var sea := _sea()
	var w: Variant = sea.cosmos.get("walker")
	if not _restore.is_empty():
		_restore_aboard(w if w != null and is_instance_valid(w) else null)
		return
	if w == null or not is_instance_valid(w):
		CosmosGame.extra.erase("river")
		return
	_say_t -= delta
	var b := _aboard()
	if b:
		var l: Vector3 = w.get("_dl")   # (where on its deck - its pose this frame already moved it: not where you were)
		var dy := float(b.deck["y"])
		# Over the side (a jump over its rail): into the water.
		if b.floorless(l) and l.y < dy - 0.6:
			if not w.seat.is_empty():
				w.stand_up()
			w.set_deck(null)
			sea.cosmos.hud.flash("Over the side of %s" % _title(b), 3.0)
			CosmosGame.extra.erase("river")
			return
		# Off its side onto a step, a quay, a pier about level with its deck (walking that way, at its rail).
		var hw := SeaShipLook.deck_half(b.deck, l.z)
		var side := signf(l.x)
		if w.seat.is_empty() and absf(l.x) > hw - 0.5 and b.at_gate(l.z) and (w.velocity as Vector3).dot(b.global_basis.x * side) > 0.3:
			var p: Vector3 = b.to_global(Vector3(side * (hw + 0.45), dy, l.z))
			var lp: Vector3 = b.planet.to_local(p)
			var deck_h: float = b.planet.to_local(b.to_global(Vector3(0, dy, l.z))).length() - b.planet.radius
			w.set_deck(null)
			var fh: float = w.floor_at(lp)
			if fh > deck_h - 0.45 and fh < deck_h + 1.75 and not (b.planet.shape.sea == 1 and fh <= b.planet.shape.water_level(lp.normalized()) - 0.2):
				w.global_position = b.planet.to_global(lp.normalized() * (b.planet.radius + fh + 0.02))
				w.velocity = Vector3.ZERO
				sea.cosmos.hud.flash("Off %s" % _title(b))
				CosmosGame.extra.erase("river")
				return
			w.set_deck(b)   # (nothing to step onto there: still aboard)
			w.global_position = b.to_global(l)
			w.set_deck(b)
		_say_stops(b)
		if _say_t <= 0.0:
			_say_t = SAY_EVERY
			if b != _said:
				_said = b
				sea.cosmos.hud.flash("Aboard %s - to %s" % [_title(b), dest_of(b)], 3.5)
		_note_t -= delta
		if _note_t <= 0.0:
			_note_t = 0.5
			CosmosGame.extra["river"] = {"planet": str(b.planet.rec.get("name", "")), "line": str(b.ln["id"]), "dl": [l.x, l.y, l.z]}
		return
	CosmosGame.extra.erase("river")
	if w.deck != null or w.planet == null or not _w.has(w.planet):
		return
	# Onto a deck: over it from a step level with it, dropped onto it from the quay - or climbed up from the water at its side.
	for id in _w[w.planet]["boats"]:
		var x: Node3D = _w[w.planet]["boats"][id]
		if not is_instance_valid(x) or x.global_position.distance_to(w.global_position) > 14.0:
			continue
		var l: Vector3 = x.to_local(w.global_position)
		var dy := float(x.deck["y"])
		if x._inside(l, 0.05) and l.y > dy - 0.45 and l.y < dy + 2.6 and (x.at_gate(l.z) or l.y > x.rail_top() - 0.25):
			w.set_deck(x)
			sea.cosmos.hud.flash("Aboard %s - to %s" % [_title(x), dest_of(x)], 3.5)
			_said = x
			_say_t = SAY_EVERY
			return
		if x._inside(l, 0.7) and l.y > dy - (2.6 if x.has_meta("hover") else 1.7) and l.y <= dy - 0.45 and (w.velocity as Vector3).dot(x.global_basis.x * -signf(l.x)) > 0.3:
			w.set_deck(x)   # (out of the water over its side: hauled up)
			w.global_position = x.to_global(x.on_deck(l))
			w.set_deck(x)
			sea.cosmos.hud.flash("Up over the side of %s - to %s" % [_title(x), dest_of(x)], 3.5)
			_said = x
			_say_t = SAY_EVERY
			return
		_hull_out(w, x)
		if _say_t <= 0.0 and x != _said and x.global_position.distance_to(w.global_position) < 9.0:
			_said = x
			_say_t = SAY_EVERY
			sea.cosmos.hud.flash("%s - to %s" % [_title(x).capitalize(), dest_of(x)], 3.0)


## What a click does aboard (CosmosSea.prompt - its ids "sea:river:...", CosmosSea.use hands them back): sit on a
## thwart, get up - or [].
func prompt() -> Array:
	var sea := _sea()
	var w: Variant = sea.cosmos.get("walker") if sea and sea.cosmos else null
	var b := _aboard()
	if w == null:
		return []
	if b == null:
		return _prompt_ashore(w)
	if not w.seat.is_empty():
		return ["Get up from the %s" % ("bench" if b.has_meta("hover") else "thwart"), "sea:river:stand"]
	var l: Vector3 = b.to_local(w.global_position)
	var who := VC.near(b, l)
	if not who.is_empty():
		return ["Talk to the %s" % str(who["title"]), "sea:river:talk:%s:%d" % [str(b.ln["id"]), int(who["k"])]]
	var seats: Array = b.deck["seats"]
	var taken: Array = b.get_meta("taken", [])
	for i in seats.size():
		var at: Vector3 = seats[i][0]
		if not taken.has(i) and Vector2(l.x - at.x, l.z - at.z).length() < 1.1:
			return ["Sit on the %s - %s, to %s" % ["bench" if b.has_meta("hover") else "thwart", _title(b), dest_of(b)], "sea:river:sit:%d" % i]
	return []


## (Not aboard) By a barge - in the water at its side, on a quay by it: climb aboard (one going slower than CLIMB_V) - or a
## word with its people from the landing.
func _prompt_ashore(w: Node3D) -> Array:
	if w.get("deck") != null or w.get("planet") == null or not _w.has(w.planet):
		return []
	for id in _w[w.planet]["boats"]:
		var x: Node3D = _w[w.planet]["boats"][id]
		if not is_instance_valid(x) or x.global_position.distance_to(w.global_position) > 10.0:
			continue
		var l: Vector3 = x.to_local(w.global_position)
		var hb: AABB = x.hull_box()
		var cz := hb.position.z + hb.size.z * 0.5
		if absf(l.x) < hb.size.x * 0.5 + 1.6 and absf(l.z - cz) < hb.size.z * 0.5 + 1.2 and float(x.st.get("speed", 0.0)) < CLIMB_V:
			var who := VC.near(x, l, 2.4)
			if not who.is_empty() and absf(l.y - float(x.deck["y"])) < 0.6:
				return ["Talk to the %s" % str(who["title"]), "sea:river:talk:%s:%d" % [str(x.ln["id"]), int(who["k"])]]
			return ["Climb aboard %s - to %s" % [_title(x), dest_of(x)], "sea:river:climb:%s" % str(x.ln["id"])]
	return []


## A barge of yours (near you) by its line's id - or null.
func _boat(id: String) -> Node3D:
	for pl in _w:
		var b: Node3D = (_w[pl]["boats"] as Dictionary).get(id)
		if b != null and is_instance_valid(b):
			return b
	return null


## What one of a barge's people says: the helmsman - where it's bound and when; the others - a word.
func _crew_line(b: Node3D, k: int) -> Array:
	var spots: Array = VC.of(b).get_meta("spots", []) if VC.of(b) else []
	var role := str(spots[k].get("role", "")) if k < spots.size() else ""
	var title := str(spots[k].get("title", "deckhand")) if k < spots.size() else "deckhand"
	var dest := dest_of(b)
	var line := ""
	match role:
		"helm":
			if b.moored():
				line = "%s - to %s. We leave in %d seconds: step aboard by the gate, a bench is yours." % [_title(b).capitalize(), dest, int(ceilf(float(b.st.get("left", 0.0))))]
			else:
				line = "%s - to %s. We're there in about %d seconds. Keep inside the rails." % [_title(b).capitalize(), dest, int(ceilf(float(b.st.get("eta", 0.0))))]
		"hand":
			line = "Bound for %s. Mind the cargo - the crates are lashed, but the river isn't always kind." % dest
		_:
			line = ["To %s - I've family there." % dest, "These barges fly. In my grandmother's day they rowed it - took all day.", "Quiet trip so far. I like the hum of the pads."][(k + int(b.ln.get("seed", 0))) % 3]
	return ["The " + title, line]


func use(id: String) -> void:
	var sea := _sea()
	var w: Variant = sea.cosmos.get("walker") if sea and sea.cosmos else null
	if w == null:
		return
	if id == "river:stand":
		w.stand_up()
	elif id.begins_with("river:talk:"):
		var parts := id.trim_prefix("river:talk:").rsplit(":", true, 1)
		var b := _boat(parts[0])
		if b and parts.size() == 2:
			_sea().cosmos.converse([_crew_line(b, int(parts[1]))], [])
	elif id.begins_with("river:climb:"):
		var b := _boat(id.trim_prefix("river:climb:"))
		if b:
			var l: Vector3 = b.to_local(w.global_position)
			var g: Array = b.deck.get("gates", [])
			if not g.is_empty():
				l.z = clampf(l.z, float(g[0]), float(g[1]))
			w.set_deck(null)
			w.global_position = b.to_global(b.on_deck(l))
			w.set_deck(b)
			w.velocity = Vector3.ZERO
			_said = b
			_say_t = SAY_EVERY
			_sea().cosmos.hud.flash("Aboard %s - to %s" % [_title(b), dest_of(b)], 3.5)
	elif id.begins_with("river:sit:"):
		var b := _aboard()
		if b:
			var seat: Array = b.deck["seats"][int(id.trim_prefix("river:sit:"))]
			w.sit({"kind": "sit", "face": seat[1], "who": null, "river": true}, seat[0])


## (A save made aboard) Back aboard: once its barge is there (you're set down where it is), onto its deck.
func _restore_aboard(w: Variant) -> void:
	var sea := _sea()
	_restore_t += get_process_delta_time()
	if _restore_t > 40.0 or w == null:
		_restore = {}
		return
	for pl in sea.cosmos.planets:
		if str(pl.rec.get("name", "")) != str(_restore.get("planet", "")) or not _w.has(pl):
			continue
		var x: Node3D = (_w[pl]["boats"] as Dictionary).get(str(_restore.get("line", "")))
		if x == null or not is_instance_valid(x) or x.deck.is_empty():
			return
		var dl: Array = _restore.get("dl", [0, 0, 0])
		w.planet = pl
		w.set_deck(x)
		w.global_position = x.to_global(x.on_deck(Vector3(float(dl[0]), float(dl[1]), float(dl[2]))))
		w.set_deck(x)
		w.velocity = Vector3.ZERO
		_restore = {}
		sea.cosmos.hud.flash("Aboard %s - to %s" % [_title(x), dest_of(x)])


# --- Live: a world's water made again (the cuts, the forks, the harbours by the mouths) -----------------

## (Main) A world whose water is an older PlanetWater.VERSION's: made again on a worker - on a shape of its own,
## its towns' flats with their dug ground (TownPlaces.ground: the cities' outlets), as at the world's making; once
## in, put in whole: its harbours again (CosmosPlanet._sea_dry - the flats with the new dug ground and any river
## harbour's yard), the sea's traffic and these boats worked out again, the ground near you and the waters' surfaces
## rebuilt.
func _heal_water(pl) -> void:
	var H: Dictionary = _heal.get(pl, {})
	if H.is_empty():
		if not pl.water_ready:
			return
		var rec: Dictionary = pl.rec
		var towns: Array = pl.towns
		var R: float = pl.radius
		var out := {}
		var stop: Array = [false]
		H = {"out": out, "stop": stop, "job": Jobs.add(func():
			var sh2 := PlanetShape.of(rec, false)
			sh2.set_flats(CosmosTown.flats_of(towns, R))
			out["w"] = PlanetWater.make(sh2, stop), false, "planet water again")}
		_heal[pl] = H
		return
	if int(H["job"]) < 0 or not Jobs.done(int(H["job"])) or CosmosPlanet.tasks > 0:
		return   # (and its ground not being built: the flats swapped under no build)
	Jobs.wait(int(H["job"]))
	H["job"] = -1
	var w: PlanetWater = (H["out"] as Dictionary).get("w")
	_heal.erase(pl)
	if w == null or not w.stats.has("rivers"):
		return
	var sh: PlanetShape = pl.shape
	sh.water = w
	CosmosPlanet._water_cache[pl._water_key()] = w
	pl._sea_dry()
	var sea := _sea()
	if sea:
		CosmosSea._data.erase(CosmosSea._key(pl))
		var SW: Dictionary = sea._w.get(pl, {})
		if int(SW.get("job", -1)) >= 0:
			Jobs.drop(int(SW["job"]))
		for h in SW.get("harbours", []):
			if h != null and is_instance_valid(h):
				h.queue_free()
		for id in SW.get("ships", {}):
			var s = SW["ships"][id]
			if is_instance_valid(s):
				s.queue_free()
		sea._w.erase(pl)
	if _w.has(pl):
		_retire(pl)   # (the boats near you - yours too - carried onto their new ways once they're worked out)
	if pl.waters and is_instance_valid(pl.waters):
		pl.waters.rebuild()
	var f: Node3D = sea.cosmos.focus() if sea and sea.cosmos else null
	if f:
		pl._rebuild_near(pl.to_local(f.global_position), 2500.0)
	print("river boats: %s's water made again (v%d: %d cuts, %d deltas, %d braids)" % [str(pl.rec.get("name", "")), PlanetWater.VERSION,
		int(w.stats.get("cuts", 0)), int(w.stats.get("deltas", 0)), int(w.stats.get("braids", 0))])


## (Main) A world without rivers whose towns' dug ground (their canals: TownPlaces.ground) is an older
## DUG_V's: its flats set again and the ground near you rebuilt (a sea world's: _heal_water / _sea_dry).
func _heal_dug(pl, f: Node3D) -> void:
	if int(pl.get_meta("dug_v", 0)) == DUG_V or CosmosPlanet.tasks > 0 or not pl.water_ready:
		return
	pl.set_meta("dug_v", DUG_V)
	var fl: Array = CosmosTown.flats_of(pl.towns, pl.radius)
	var same := true
	for i in mini(fl.size(), pl.shape._fdug.size()):
		var g: Variant = fl[i][5] if fl[i].size() > 5 else null
		var old: Variant = pl.shape._fdug[i]
		if (g is Dictionary) != (old != null) or (g is Dictionary and (g["dug"] != old[2] or absf(float(g["depth"]) - float(old[3])) > 0.01)):
			same = false
	if same:
		return
	if pl.shape.sea == 1:
		return   # (its water still to come: its flats set with it)
	pl.shape.set_flats(fl)
	var fp: Vector3 = pl.to_local(f.global_position)
	if fp.length() < pl.radius + 4000.0:
		pl._rebuild_near(fp, 2500.0)


# --- Hover barges: carried onto new ways, giving way, their stops' signs ------------------------------------------

## (A world's lines made another way - or its water made again) Its boats near you kept to be carried onto their new
## ways (_carry_step: each its line's barge put where its old one is - you with it), the rest let go; its lines made
## again.
func _retire(pl) -> void:
	var W: Dictionary = _w[pl]
	if int(W.get("job", -1)) >= 0:
		Jobs.drop(int(W["job"]))
	var carry: Array = get_meta("carry", [])
	var on := _aboard()
	var sea := _sea()
	var f: Node3D = sea.cosmos.focus() if sea and sea.cosmos else null
	for id in W["boats"]:
		var b: Node3D = W["boats"][id]
		if not is_instance_valid(b):
			continue
		if b == on or (f != null and b.global_position.distance_to(f.global_position) < 700.0):
			carry.append(b)
		else:
			b.queue_free()
	set_meta("carry", carry)
	_w.erase(pl)


## (Each frame) The boats being carried over: posed on their old ways till their world's new lines are in, then each
## swapped for its line's new barge put where it is (its clock set so: the meta "late") - you aboard carried across.
func _carry_step(pl, W: Dictionary, t: float) -> void:
	var carry: Array = get_meta("carry", [])
	if carry.is_empty():
		return
	var keep: Array = []
	for b in carry:
		if not is_instance_valid(b):
			continue
		if b.planet != pl:
			keep.append(b)
			continue
		var ln: Dictionary = {}
		if W["ready"]:
			for l: Dictionary in W["lines"]:
				if str(l["id"]) == str(b.ln["id"]):
					ln = l
		var m := {}
		if not ln.is_empty():
			m = BM.barge(str(ln["empire"])) if ln.has("vel") else CosmosSea.meshes_for(str(ln["empire"]), "barge")
		if not W["ready"] or m.is_empty():
			b.pose(t)
			keep.append(b)
			continue
		if ln.is_empty():
			if b == _aboard():
				b.pose(t)
				keep.append(b)
			else:
				b.queue_free()
			continue
		var id := str(ln["id"])
		var was: Node3D = (W["boats"] as Dictionary).get(id)
		if was != null and is_instance_valid(was) and was != b:
			was.queue_free()
		var nb: Node3D = BARGE.new()
		nb.setup(pl, ln, m)
		pl.add_child(nb)
		var fw: Vector3 = pl.global_basis.inverse() * (-b.global_basis.z)
		nb.set_meta("late", late_for(ln, pl.to_local(b.global_position), fw, t, b.moored()))
		nb.pose(t)
		W["boats"][id] = nb
		_hand_over(b, nb)
		b.queue_free()
	set_meta("carry", keep)


## How far behind its timetable line `ln`'s barge must run (s) to be at the point of its way nearest `p` (planet-local,
## heading `fw`) now - `moored`: at its stop, a little while before it leaves.
static func late_for(ln: Dictionary, p: Vector3, fw: Vector3, t: float, moored := false) -> float:
	var best := INF
	var et := 0.0
	var stay := float(ln["stay"])
	for leg in 2:
		var tr: PackedVector3Array = ln["tracks"][leg]
		var times: PackedFloat32Array = ln["times"][leg]
		var base := stay if leg == 0 else stay * 2.0 + float(ln["trip"][0])
		var n := tr.size()
		for i in n:
			var d := tr[i].distance_squared_to(p)
			if d >= best:
				continue
			var tg := (tr[mini(i + 1, n - 1)] - tr[maxi(i - 1, 0)]).normalized()
			if tg.dot(fw) < 0.2 and d > 36.0:
				continue
			best = d
			et = base + times[i]
			if i == 0 and moored:
				et -= minf(10.0, stay * 0.5)
	var cyc := float(ln["cycle"])
	return fposmod(fposmod(t + float(ln["phase"]), cyc) - et, cyc)


## You (aboard `old`) put aboard `nb` where you were on its deck.
func _hand_over(old: Node3D, nb: Node3D) -> void:
	var sea := _sea()
	var w: Variant = sea.cosmos.get("walker") if sea and sea.cosmos else null
	if w == null or not is_instance_valid(w) or w.deck != old:
		return
	var l: Vector3 = old.to_local(w.global_position)
	if not w.seat.is_empty():
		w.stand_up()
	w.set_deck(null)
	w.global_position = nb.to_global(nb.on_deck(l))
	w.set_deck(nb)
	w.velocity = Vector3.ZERO
	_said = nb
	sea.cosmos.hud.flash("Aboard %s - to %s" % [_title(nb), dest_of(nb)], 3.5)


## (Each frame) The barges near you and the sea's ships near them: each barge giving way, none through another
## (vessel_space.gd) - by the galaxy's clock (it fast-forwards with it).
func _space(pl, W: Dictionary, t: float) -> void:
	var dt := t - float(get_meta("gt", t))
	set_meta("gt", t)
	var sea := _sea()
	var f: Node3D = sea.cosmos.focus() if sea and sea.cosmos else null
	if f == null:
		return
	var barges: Array = []
	for id in W["boats"]:
		var b: Node3D = W["boats"][id]
		if is_instance_valid(b) and b.global_position.distance_to(f.global_position) < 900.0:
			barges.append(b)
	if barges.is_empty():
		return
	var others: Array = []
	var SW: Dictionary = sea._w.get(pl, {})
	for id in SW.get("ships", {}):
		var s: Node3D = SW["ships"][id]
		if is_instance_valid(s) and s.global_position.distance_to(f.global_position) < 1000.0:
			others.append(s)
	VS.step(barges, others, t, dt)


## The name of end `e` of a barge's way (["town", i] / ["port", i]).
func end_name(pl, e: Array) -> String:
	if str(e[0]) == "town":
		return str(pl.towns[int(e[1])].get("name", "the city")) if int(e[1]) < pl.towns.size() else "the city"
	var ports: Array = CosmosSea.ports_of(pl)
	return str(ports[int(e[1])].get("name", "the harbour")) if int(e[1]) < ports.size() else "the harbour"


## (Twice a second) The stops near you marked: a sign on the landing by each (hover_barge_look.gd's "stop" - a post, a
## plate with the empire's roundel, a lamp lit bright while a barge is in), made once its landing is found (the quay
## by its berth: the town's floor, the harbour's), let go far off.
func _stops(pl, W: Dictionary, fl: Vector3) -> void:
	var made: Dictionary = get_meta("stops", {})
	var seen := {}
	var lit := {}
	for id in W["boats"]:
		var b: Node3D = W["boats"][id]
		if is_instance_valid(b) and b.moored() and (b.ln as Dictionary).has("ends"):
			var e: Array = b.ln["ends"][0 if str(b.st.get("at", "a")) == "a" else 1]
			lit["%s%s:%s" % [e[0], e[1], str(e[2])]] = true
	for ln: Dictionary in W["lines"]:
		if not ln.has("ends"):
			continue
		for e in 2:
			var end: Array = ln["ends"][e]
			var key := "%s%s:%s" % [end[0], end[1], str(end[2])]
			var tr: PackedVector3Array = ln["tracks"][e]
			var at: Vector3 = tr[0]
			if fl.distance_to(at) > STOP_NEAR or seen.has(key):
				continue
			seen[key] = true
			var n: Node3D = made.get(key)
			if n == null or not is_instance_valid(n):
				n = _make_stop(pl, ln, at, (ln["tan"][e] as PackedVector3Array)[0])
				if n == null:
					continue
				made[key] = n
			var g := n.get_node_or_null("Glow")
			if g:
				g.visible = lit.has(key)
	for k in made.keys():
		if not seen.has(k) or not is_instance_valid(made[k]):
			if is_instance_valid(made[k]):
				made[k].queue_free()
			made.erase(k)
	set_meta("stops", made)


## A stop's sign by the berth at `at` (planet-local, on the water; `tan` its way there): on the landing beside it -
## the side whose floor is a quay's (the town's, a harbour's) - or null (its town not in yet: the next look).
func _make_stop(pl, ln: Dictionary, at: Vector3, tan: Vector3) -> Node3D:
	var sea := _sea()
	var parts := BM.stop(str(ln["empire"]))
	if parts.is_empty() or sea == null or sea.cosmos == null:
		return null
	var up := at.normalized()
	var right := tan.cross(up).normalized()
	var R: float = pl.radius
	var wl := at.length() - R
	for sd: float in [1.0, -1.0]:
		var q := at + right * sd * (LOOK.BEAM * 0.5 + 2.2)
		var h := maxf(float(sea.cosmos.town_floor(pl, q)), CosmosSea.floor_at(pl, q))
		if h > wl + 0.9 and h < wl + 4.0:
			var n := Node3D.new()
			n.name = "BargeStop"
			var p := q.normalized() * (R + h)
			n.transform = Transform3D(Basis.looking_at((-right * sd - up * (-right * sd).dot(up)).normalized(), up), p)
			var mi := MeshInstance3D.new()
			mi.mesh = parts["post"]
			mi.material_override = EmpireKit.mat("hull", str(ln["empire"]))
			mi.visibility_range_end = 600.0
			n.add_child(mi)
			var gl := MeshInstance3D.new()
			gl.name = "Glow"
			gl.mesh = parts["glow"]
			gl.material_override = BM.glow_mat()
			gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gl.visible = false
			n.add_child(gl)
			pl.add_child(n)
			return n
	return null


## A barge's hull kept solid against you from outside (on a quay, in the water): you're put out of its box - by its
## gate at its deck's level you aren't (that's the way aboard).
func _hull_out(w: Node3D, x: Node3D) -> void:
	if not x.has_method("hull_box"):
		return
	var l: Vector3 = x.to_local(w.global_position)
	var hb: AABB = x.hull_box()
	if l.y > hb.end.y + 0.05 or l.y + 1.8 < hb.position.y:
		return
	var dy := float(x.deck["y"])
	if x.at_gate(l.z) and l.y > dy - 0.5:
		return
	var cz := hb.position.z + hb.size.z * 0.5
	var gx := hb.size.x * 0.5 + CosmosWalker.BODY_R
	var gz := hb.size.z * 0.5 + CosmosWalker.BODY_R
	if absf(l.x) >= gx or absf(l.z - cz) >= gz:
		return
	if gx - absf(l.x) < gz - absf(l.z - cz):
		l.x = gx * (1.0 if l.x >= 0.0 else -1.0)
	else:
		l.z = cz + gz * (1.0 if l.z >= cz else -1.0)
	w.global_position = x.to_global(l)


## (Aboard) Its arrivals and departures named in the log: "The barge Kephissa at Mochlos harbour", and on.
func _say_stops(b: Node3D) -> void:
	var sea := _sea()
	var now := str(b.st.get("at", ""))
	var was := str(b.get_meta("was_at", now))
	b.set_meta("was_at", now)
	if now == was:
		return
	if now != "":
		sea.cosmos.hud.flash("%s at %s" % [_title(b).capitalize(), end_name(b.planet, b.ln[now])], 4.0)
	else:
		sea.cosmos.hud.flash("%s - next stop %s" % [_title(b).capitalize(), dest_of(b)], 4.0)
