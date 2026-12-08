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
const DUG_V := 4                 # (TownPlaces.ground's: the canals' dug ground - with TownCivic 4, Minoa's wider)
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
	return "%s:%d:v%d" % [str(pl.rec.get("id", pl.rec.get("name", ""))), int(pl.rec.get("seed", 0)), PlanetWater.VERSION]


func _process(delta: float) -> void:
	var sea := _sea()
	if sea == null or sea.cosmos == null or not sea.cosmos.get("built"):
		return
	var f: Node3D = sea.cosmos.focus()
	if f == null:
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
			_heal_water(pl)
			continue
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
		var st := RT.state(ln, t)
		var d := fl.distance_to(st["pos"])
		var b: Node3D = boats.get(id)
		if b == null and near and d < NEAR:
			var m := CosmosSea.meshes_for(str(ln["empire"]), "barge")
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
		if w.seat.is_empty() and absf(l.x) > hw - 0.5 and (w.velocity as Vector3).dot(b.global_basis.x * side) > 0.3:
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
		if x._inside(l, 0.05) and l.y > dy - 0.45 and l.y < dy + 2.6:
			w.set_deck(x)
			sea.cosmos.hud.flash("Aboard %s - to %s" % [_title(x), dest_of(x)], 3.5)
			_said = x
			_say_t = SAY_EVERY
			return
		if x._inside(l, 0.7) and l.y > dy - 1.7 and l.y <= dy - 0.45 and (w.velocity as Vector3).dot(x.global_basis.x * -signf(l.x)) > 0.3:
			w.set_deck(x)   # (out of the water over its side: hauled up)
			w.global_position = x.to_global(x.on_deck(l))
			w.set_deck(x)
			sea.cosmos.hud.flash("Up over the side of %s - to %s" % [_title(x), dest_of(x)], 3.5)
			_said = x
			_say_t = SAY_EVERY
			return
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
	if b == null or w == null:
		return []
	if not w.seat.is_empty():
		return ["Get up from the thwart", "sea:river:stand"]
	var l: Vector3 = b.to_local(w.global_position)
	var seats: Array = b.deck["seats"]
	for i in seats.size():
		var at: Vector3 = seats[i][0]
		if Vector2(l.x - at.x, l.z - at.z).length() < 1.1:
			return ["Sit on the thwart - %s, to %s" % [_title(b), dest_of(b)], "sea:river:sit:%d" % i]
	return []


func use(id: String) -> void:
	var sea := _sea()
	var w: Variant = sea.cosmos.get("walker") if sea and sea.cosmos else null
	if w == null:
		return
	if id == "river:stand":
		w.stand_up()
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
		for id in _w[pl]["boats"]:
			if is_instance_valid(_w[pl]["boats"][id]):
				_w[pl]["boats"][id].queue_free()
		_w.erase(pl)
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
		if (g is Dictionary) != (old != null) or (g is Dictionary and g["dug"] != old[2]):
			same = false
	if same:
		return
	if pl.shape.sea == 1:
		return   # (its water still to come: its flats set with it)
	pl.shape.set_flats(fl)
	var fp: Vector3 = pl.to_local(f.global_position)
	if fp.length() < pl.radius + 4000.0:
		pl._rebuild_near(fp, 2500.0)
