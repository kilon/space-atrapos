extends RefCounted
## The Sea Peoples' pirates on the planets, as people (no class_name: loaded by path,
## `load("res://scripts/sim/pirate_empire.gd")`; its state lives in People - the records in People.persons, the camps in
## People's meta "pirate_camps", saved with them).
##
## Every pirate of a camp is a People record: job "pirate", a rank (lord - the world's lord, one a camp: its master;
## captain; raider), a home "camp:<key>", a ship of their own (the camp's landed ships), kills, a bounty on their head,
## and a story log. A camp is a record too: its wealth, its size (how many it keeps), its raids and losses. The camp's
## people go on living with People's tick; those not near you are simulated as numbers (`tick_world` - raids by their
## odds, logged), those near you are real NPCs (PirateDirector). Raids won raise the system's pirate activity and the
## camp's wealth and size; losses lower them; a fallen captain's place goes to a raider, a fallen lord's to a captain
## (and the camp is shaken).

const LORD := "lord"
const CAPTAIN := "captain"
const RAIDER := "raider"
const SIZE_MIN := 4
const SIZE_MAX := 9
const RAID_EVERY := 90.0          # s of galaxy time: an unwatched camp's band tries a raid this often (by a chance)
const BOUNTY_PER_KILL := 150
const NICKS := ["the Gull", "Red-Hand", "Saltbeard", "One-Eye", "the Kite", "Black Anchor", "the Weasel", "Ironhide", "Sharktooth",
	"the Limp", "Cutter", "the Whisper", "Gorgon", "Hook", "the Jackal", "Dry-Tongue"]
const SHIPS := ["traced_pirate_reaver", "traced_pirate_bonescythe", "traced_pirate_corsair", "traced_pirate_ribcage", "traced_pirate_banner",
	"traced_pirate_maw", "traced_pirate_twinaxe", "traced_pirate_scythe", "traced_pirate_skullbarge"]   # (ShipDesigns ids, the smaller ones: they fit a camp)
const PATH := "res://scripts/sim/pirate_empire.gd"


static func ship_name(id: String) -> String:
	if id == "":
		return ""
	return str(ShipDesigns.types().get(id, {}).get("name", id.trim_prefix("traced_pirate_")))


static func camps() -> Dictionary:
	if not People.has_meta("pirate_camps"):
		People.set_meta("pirate_camps", {})
	return People.get_meta("pirate_camps")


static func key_of(planet_id: String, i: int) -> String:
	return "camp:%s:%d" % [planet_id, i]


## The camp record of `key` (made the first time): a planet's, in a system, its wealth, its size and its ships (design ids).
static func camp(key: String, system := "", world := "") -> Dictionary:
	var all := camps()
	if not all.has(key):
		var r := RandomNumberGenerator.new()
		r.seed = hash(key)
		var ships: Array = []
		for k in r.randi_range(1, 2):
			ships.append(SHIPS[r.randi() % SHIPS.size()])
		all[key] = {"key": key, "system": system, "world": world, "wealth": 200 + r.randi_range(0, 400), "size": r.randi_range(5, 7),
			"raids": 0, "lost": 0, "lord": "", "ships": ships, "live": -999.0, "t": 0.0, "name": ""}
	var c: Dictionary = all[key]
	if system != "" and str(c.get("system", "")) == "":
		c["system"] = system
		c["world"] = world
	return c


## The camp's alive pirates (ids), the lord first, then captains, then raiders (the most kills first).
static func members(key: String) -> Array:
	var out: Array = []
	for id in People.persons:
		var p: Dictionary = People.persons[id]
		if p["alive"] and p["job"] == "pirate" and str(p["home"]) == key:
			out.append(id)
	out.sort_custom(func(a, b): return _rank_ord(People.persons[a]) < _rank_ord(People.persons[b]) \
		or (_rank_ord(People.persons[a]) == _rank_ord(People.persons[b]) and int(People.persons[a]["kills"]) > int(People.persons[b]["kills"])))
	return out


static func _rank_ord(p: Dictionary) -> int:
	return {LORD: 0, CAPTAIN: 1}.get(str(p.get("rank", RAIDER)), 2)


## The camp's people, made the first time (a lord, captains, raiders - each with a past), and any gap refilled up to its
## size. The ids of the living, ranked.
static func folk(key: String, system := "", world := "") -> Array:
	var c := camp(key, system, world)
	var ids := members(key)
	if ids.is_empty() and int(c["raids"]) == 0 and str(c["lord"]) == "":
		var r := RandomNumberGenerator.new()
		r.seed = hash([key, "folk"])
		for i in int(c["size"]):
			var rank := LORD if i == 0 else (CAPTAIN if i <= 1 + int(c["size"]) / 4 else RAIDER)
			var p := _recruit(c, rank, r, r.randf_range(22.0, 58.0))
			if rank == LORD:
				c["lord"] = p["id"]
		_rivalries(c, r)
		ids = members(key)
	else:
		_refill(c, ids)
		ids = members(key)
	return ids


static func _recruit(c: Dictionary, rank: String, r: RandomNumberGenerator, age: float) -> Dictionary:
	var p: Dictionary = People._new("pirates", str(c["key"]), "pirate", str(c["key"]), age)
	p["rank"] = rank
	p["kills"] = 0 if rank == RAIDER else r.randi_range(1, 6)
	p["bounty"] = int(p["kills"]) * BOUNTY_PER_KILL
	p["nick"] = NICKS[r.randi() % NICKS.size()]
	var ships: Array = c["ships"]
	p["pship"] = ships[r.randi() % ships.size()] if rank != RAIDER else ""
	p["money"] = r.randi_range(20, 600)
	var where := str(c.get("world", "")) if str(c.get("world", "")) != "" else "the camp"
	match rank:
		LORD:
			People._log(p, "Took the camp at %s by the knife, and keeps it" % where)
			People._log(p, "Owns the %s" % ship_name(str(p["pship"])))
		CAPTAIN:
			People._log(p, "Won a captain's share in a raid on %s" % where)
			People._log(p, "Flies the %s" % ship_name(str(p["pship"])))
		_:
			People._log(p, "Ran from home and signed on at the camp on %s" % where)
	return p


## Rivals and a scar: a captain's grudge against another of the camp, a wound on some of them.
static func _rivalries(c: Dictionary, r: RandomNumberGenerator) -> void:
	var ids := members(str(c["key"]))
	for id in ids:
		var p: Dictionary = People.persons[id]
		if ids.size() > 1 and r.randf() < 0.5:
			var o: Dictionary = People.persons[ids[r.randi() % ids.size()]]
			if o["id"] != p["id"]:
				p["rival"] = o["id"]
				People._log(p, "Has a grudge against %s" % People.full_name(o))
		if r.randf() < 0.4:
			People._log(p, "Carries a scar from a raid gone wrong")


static func _refill(c: Dictionary, ids: Array) -> void:
	if ids.is_empty() and int(c["wealth"]) < 50:
		return   # (a dead camp: nobody comes)
	var r := RandomNumberGenerator.new()
	r.seed = hash([c["key"], c["raids"], c["lost"], ids.size()])
	var n := 0
	while ids.size() + n < int(c["size"]) and n < 3:
		n += 1
		var p := _recruit(c, RAIDER, r, r.randf_range(19.0, 40.0))
		People._log(p, "Joined %s's camp, after the last losses" % ("the" if str(c["lord"]) == "" else People.full_name(People.person(str(c["lord"])))))
		ids.append(p["id"])
	if str(c["lord"]) == "" or not People.person(str(c["lord"])).get("alive", false):
		_promote(c)


## Who is lord of the world: the camp's lord, "" none.
static func lord_of(key: String) -> Dictionary:
	var c: Dictionary = camps().get(key, {})
	return People.person(str(c.get("lord", ""))) if not c.is_empty() else {}


## The designs of the ships a camp keeps landed: its lord's, then each captain's (their record's), else the camp's own.
static func ships_of(key: String) -> Array:
	var out: Array = []
	for id in members(key):
		var d := str(People.persons[id].get("pship", ""))
		if d != "" and str(People.persons[id].get("rank", RAIDER)) != RAIDER:
			out.append(d)
	if out.is_empty():
		out = (camp(key)["ships"] as Array).duplicate()
	return out


static func camp_name(planet_id: String, i: int) -> String:
	var l := lord_of(key_of(planet_id, i))
	return "Pirate camp of %s" % People.full_name(l) if not l.is_empty() and l["alive"] else "Pirate camp"


static func rank_name(p: Dictionary) -> String:
	var rk := str(p.get("rank", RAIDER))
	var title: String = {LORD: "lord of the world", CAPTAIN: "pirate captain", RAIDER: "pirate raider"}.get(rk, "pirate")
	return title


static func title_of(p: Dictionary) -> String:
	return "%s, %s" % ["%s %s %s" % [p["n"], p["f"], p.get("nick", "")], rank_name(p)] if not p.is_empty() else ""


# --- Deaths -------------------------------------------------------------------------------

## A pirate of People dies (People._die): the place filled, the camp shaken or lessened, said where you are.
static func fell(p: Dictionary, why: String) -> void:
	var c: Dictionary = camps().get(str(p["home"]), {})
	if c.is_empty():
		return
	c["lost"] = int(c["lost"]) + 1
	c["wealth"] = maxi(0, int(c["wealth"]) - 40)
	var rk := str(p.get("rank", RAIDER))
	_news(c, "%s of the Sea Peoples is dead: %s" % [title_of(p), why.to_lower()] if rk != RAIDER else "A raider of the Sea Peoples, %s %s, is dead" % [p["n"], p["f"]])
	_activity(c, -0.01)
	if rk == LORD:
		c["wealth"] = int(c["wealth"]) / 2   # (the lord's death shakes the camp: half its hoard goes with the quarrel)
		c["lord"] = ""
		_promote(c)
		_news(c, "The camp on %s is shaken: its lord is dead" % (str(c.get("world", "")) if str(c.get("world", "")) != "" else "the world"))
	elif rk == CAPTAIN:
		_promote(c)
	for id in members(str(c["key"])):   # (the dead one's rival, glad of it)
		var q: Dictionary = People.persons[id]
		if str(q.get("rival", "")) == str(p["id"]):
			People._log(q, "Their rival %s is dead" % People.full_name(p))


## Fill the lord's and the captains' places from below: the one of most kills steps up (the log says so).
static func _promote(c: Dictionary) -> void:
	var ids := members(str(c["key"]))
	if ids.is_empty():
		return
	var lord_ok: bool = str(c["lord"]) != "" and bool(People.person(str(c["lord"])).get("alive", false))
	if not lord_ok:
		var pick := -1
		for i in ids.size():
			if str(People.persons[ids[i]].get("rank", RAIDER)) == CAPTAIN:
				pick = i
				break
		if pick < 0:
			pick = 0
		var l: Dictionary = People.persons[ids[pick]]
		l["rank"] = LORD
		c["lord"] = l["id"]
		People._log(l, "Took the camp as its lord")
		_news(c, "%s is the new lord of the camp" % People.full_name(l))
	var caps := 0
	for id in ids:
		if str(People.persons[id].get("rank", RAIDER)) == CAPTAIN:
			caps += 1
	var want := 1 + int(c["size"]) / 4
	for id in ids:
		if caps >= want:
			break
		var q: Dictionary = People.persons[id]
		if str(q.get("rank", RAIDER)) == RAIDER and int(q["kills"]) >= 0:
			q["rank"] = CAPTAIN
			if str(q.get("pship", "")) == "":
				q["pship"] = (c["ships"] as Array)[0]
			People._log(q, "Made a captain, in the place of the fallen")
			caps += 1


## A pirate killed in the world (a real NPC downed): People's record dies of it.
static func killed(person_id: String, by: String) -> void:
	var p := People.person(person_id)
	if p.is_empty() or not p["alive"]:
		return
	People._die(p, "Killed by %s" % by if by != "" else "Killed in a fight")


## A hunt won: the band's lead credited, a bounty on them.
static func kill_credit(person_id: String, who: String) -> void:
	var p := People.person(person_id)
	if p.is_empty() or not p["alive"]:
		return
	p["kills"] = int(p["kills"]) + 1
	p["bounty"] = int(p["bounty"]) + BOUNTY_PER_KILL
	People._log(p, "Killed %s" % who)
	var c: Dictionary = camps().get(str(p["home"]), {})
	if not c.is_empty():
		c["wealth"] = int(c["wealth"]) + 60
		_grow(c)
		_activity(c, 0.005)


# --- Influence ----------------------------------------------------------------------------

static func _activity(c: Dictionary, d: float) -> void:
	var sys: Dictionary = Galaxy.systems.get(str(c.get("system", "")), {})
	if not sys.is_empty():
		sys["pirates"] = clampf(float(sys.get("pirates", 0.3)) + d, 0.05, 1.5)


static func _grow(c: Dictionary) -> void:
	if int(c["wealth"]) > 400 + 250 * (int(c["size"]) - 5) and int(c["size"]) < SIZE_MAX:
		c["size"] = int(c["size"]) + 1
		_news(c, "The pirate camp on %s grows" % (str(c.get("world", "")) if str(c.get("world", "")) != "" else "the world"))
	elif int(c["wealth"]) < 80 * (int(c["size"]) - 4) and int(c["size"]) > SIZE_MIN:
		c["size"] = int(c["size"]) - 1


static func _news(c: Dictionary, text: String) -> void:
	if str(c.get("system", "")) == str(Galaxy.current_system) and Engine.get_main_loop() != null and Engine.get_main_loop().root.has_node("GameLog"):
		GameLog.post(text, "info")


# --- Raids by the numbers (a band far from anyone's eyes) -----------------------------------

## A band of 3-6 of the camp's raiders (the lord stays) falls on someone out of your sight: by the odds - the band's strength
## (its kills, the camp's wealth) against a target's - the loot, the dead, the logs, the system's activity. Returns
## {"won": bool, "dead": [ids], "loot": int, "band": [ids]}; {} when the camp has no band to send.
static func abstract_raid(key: String, r: RandomNumberGenerator, band: Array = []) -> Dictionary:
	var c: Dictionary = camps().get(key, {})
	if c.is_empty():
		return {}
	if band.is_empty():
		var ids := members(key).filter(func(i): return str(People.persons[i].get("rank", RAIDER)) != LORD)
		if ids.size() < 3:
			return {}
		ids.shuffle()
		band = ids.slice(0, mini(ids.size(), r.randi_range(3, 6)))
	var power := 0.0
	for id in band:
		power += 1.0 + 0.15 * float(int(People.persons[id]["kills"]))
	var foe := r.randf_range(2.0, 5.5)
	var won := power * r.randf_range(0.7, 1.3) > foe + 1.0
	var out := {"won": won, "dead": [], "loot": 0, "band": band}
	c["raids"] = int(c["raids"]) + 1
	var where := str(c.get("world", "")) if str(c.get("world", "")) != "" else "the road"
	var victims := ["a caravan", "some farm folk", "a pair of travellers", "a trader's wagon", "a town's herders"]
	var target: String = victims[r.randi() % victims.size()]
	if won:
		var loot := r.randi_range(80, 320)
		out["loot"] = loot
		c["wealth"] = int(c["wealth"]) + loot
		var lead: Dictionary = People.persons[band[0]]
		for id in band:
			var p: Dictionary = People.persons[id]
			p["money"] = int(p["money"]) + loot / band.size()
			if r.randf() < 0.6:
				p["kills"] = int(p["kills"]) + 1
				p["bounty"] = int(p["bounty"]) + BOUNTY_PER_KILL
		People._log(lead, "Led a raid on %s on %s: %d dr" % [target, where, loot])
		_activity(c, 0.01)
		_grow(c)
		_news(c, "Sea Peoples raiders fell on %s on %s" % [target, where])
	else:
		c["wealth"] = maxi(0, int(c["wealth"]) - r.randi_range(30, 120))
		for id in band:
			var p: Dictionary = People.persons[id]
			if r.randf() < 0.35:
				(out["dead"] as Array).append(id)
			else:
				People._log(p, "Wounded, driven off from %s on %s" % [target, where])
		for id in out["dead"]:
			People._die(People.persons[id], "Killed in a raid on %s" % target)
		_activity(c, -0.01)
		_grow(c)
	return out


## A raid won in the world (PirateDirector): `credits` of loot (goods valued) to the camp and its lead, the system a little worse.
static func add_loot(key: String, credits: int, what: String, lead_id: String) -> void:
	var c: Dictionary = camps().get(key, {})
	if c.is_empty():
		return
	c["wealth"] = int(c["wealth"]) + credits
	c["raids"] = int(c["raids"]) + 1
	var lead: Dictionary = People.person(lead_id)
	if not lead.is_empty() and lead["alive"]:
		lead["money"] = int(lead["money"]) + credits / 4
		People._log(lead, "Led a raid on %s: %d dr of loot" % [what, credits])
	_activity(c, 0.01)
	_grow(c)
	_news(c, "Sea Peoples raiders took %s" % what)


## Every camp not being played in goes on: now and then a band tries a raid by the numbers. Called from People._process.
static func tick_world(dt: float) -> void:
	for key in camps():
		var c: Dictionary = camps()[key]
		if Galaxy.time - float(c.get("live", -999.0)) < 40.0:
			continue   # (near you: its people are real, the director rules)
		c["t"] = float(c.get("t", 0.0)) + dt
		if float(c["t"]) < RAID_EVERY:
			continue
		c["t"] = 0.0
		folk(str(key))
		var r := RandomNumberGenerator.new()
		r.seed = hash([key, int(Galaxy.time)])
		if r.randf() < 0.6:
			abstract_raid(str(key), r)
		folk(str(key))   # (the gaps filled)


## A pirate's life told: for People.story.
static func story_lines(p: Dictionary) -> Array:
	var c: Dictionary = camps().get(str(p["home"]), {})
	var world := str(c.get("world", "")) if not c.is_empty() and str(c.get("world", "")) != "" else "the camp"
	var lines: Array = []
	var ship := ship_name(str(p.get("pship", "")))
	lines.append("%s %s %s, %s of the Sea Peoples' camp on %s, %d years old.%s" % [p["n"], p["f"], p.get("nick", ""), rank_name(p), world,
		int(p["age"]), (" My ship is the %s." % ship) if ship != "" else ""])
	lines.append("%d kills; the price on my head is %d dr." % [int(p.get("kills", 0)), int(p.get("bounty", 0))])
	var rv: Dictionary = People.person(str(p.get("rival", "")))
	if not rv.is_empty():
		lines.append("%s %s has it coming - %s." % [rv["n"], rv["f"], "they live yet" if rv["alive"] else "they're dead already"])
	var lg: Array = (p["log"] as Array).slice(-3)
	if not lg.is_empty():
		lines.append("Lately: " + "; ".join(lg.map(func(e): return str(e[1]))) + ".")
	return lines


## A camp's small layout, in metres, camp-local (y up, the ships' noses toward -z, their stern doors and ramps toward +z):
## the ships in a row (`halves`: each one's half length, m - a float for one ship), the open ground each ramp comes down on
## (`ramps`: Rect2s in x,z the props keep out of; "ramp" the first), the props around, and the palisade with a gate at the
## ramps - all within `radius`. Tiny beside a town: as many of the ships as fit in 70 m (the lord's first), at least one.
## Deterministic by `seed`.
static func layout(seed: int, size: int, halves: Variant, ramp_len := 7.0, ramp_hw := 2.5) -> Dictionary:
	var hs: Array = halves if halves is Array else [float(halves)]
	for n in range(hs.size(), 0, -1):
		var lay := _layout(seed, size, hs.slice(0, n), ramp_len, ramp_hw)
		if float(lay["radius"]) <= 70.0 or n == 1:
			return lay
	return {}


static func _layout(seed: int, size: int, hs: Array, ramp_len: float, ramp_hw: float) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var half := 0.0
	var span := 0.0   # (the row's width)
	for h in hs:
		half = maxf(half, float(h))
		span += float(h) * 0.9 * 2.0 + 8.0
	span -= 8.0
	var ship_z := -(half + 3.0)
	var ships: Array = []
	var ramps: Array = []
	var x := -span * 0.5
	var feet: Array = []   # (Rect2s: each hull's ground)
	for h in hs:
		var hw := float(h) * 0.9
		x += hw
		var z := ship_z + half - float(h)   # (the sterns in a line: the ramps all come down on the open side)
		ships.append({"pos": Vector3(x, 0, z), "yaw": 0.0, "half": float(h)})
		ramps.append(Rect2(x - ramp_hw - 2.0, ship_z + half - 1.0, (ramp_hw + 2.0) * 2.0, ramp_len + 5.0))
		feet.append(Rect2(x - hw - 1.5, z - float(h) - 1.5, hw * 2.0 + 3.0, float(h) * 2.0 + 3.0))
		x += hw + 8.0
	var centre := Vector2(0, ship_z * 0.2 + half * 0.4)
	var rad := maxf(half * 1.3 + 12.0, span * 0.5 + 12.0)
	var props: Array = []
	var tries := 0
	var want := [["tent", 1 + size / 4, 3.4], ["shack", 1 + size / 5, 2.8], ["crate", 4 + size / 2, 0.9], ["rock", 3, 1.6]]
	for w in want:
		var n := 0
		while n < int(w[1]) and tries < 800:
			tries += 1
			var a := r.randf() * TAU
			var d := r.randf_range(7.0, rad - 4.0)
			var p := Vector2(cos(a), sin(a)) * d + centre
			if _hits(p, float(w[2]) + 1.0, ramps, feet, props):
				continue
			props.append({"kind": w[0], "pos": Vector3(p.x, 0, p.y), "r": float(w[2]), "yaw": r.randf() * TAU})
			n += 1
	for k in ["fire", "mast"]:
		var placed := false
		while not placed and tries < 1200:
			tries += 1
			var a := r.randf() * TAU
			var p := Vector2(cos(a), sin(a)) * r.randf_range(4.0, rad * 0.7) + centre
			if not _hits(p, 1.5, ramps, feet, props):
				props.append({"kind": k, "pos": Vector3(p.x, 0, p.y), "r": 1.0, "yaw": 0.0})
				placed = true
	var posts: Array = []
	var n_posts := int(TAU * rad / 2.6)
	for i in n_posts:
		var a := TAU * float(i) / n_posts
		var p := centre + Vector2(cos(a), sin(a)) * rad
		var gate := false
		for rp in ramps:
			if (rp as Rect2).grow(3.0).has_point(p):
				gate = true
		if not gate:
			posts.append(Vector3(p.x, 0, p.y))
	return {"ship": ships[0]["pos"], "ship_yaw": 0.0, "ships": ships, "ramp": ramps[0], "ramps": ramps, "feet": feet, "props": props,
		"posts": posts, "radius": rad + centre.length()}


static func _hits(p: Vector2, rr: float, ramps: Array, feet: Array, props: Array) -> bool:
	for rp in ramps:
		if (rp as Rect2).grow(rr).has_point(p):
			return true
	for f in feet:
		if (f as Rect2).grow(rr).has_point(p):
			return true
	for o in props:
		if Vector2(o["pos"].x, o["pos"].z).distance_to(p) < float(o["r"]) + rr:
			return true
	return false
