extends RefCounted
## The Sea Peoples' pirates on the planets, as people (no class_name: loaded by path,
## `load("res://scripts/sim/pirate_empire.gd")`; its state lives in People - the records in People.persons, the camps in
## People's meta "pirate_camps", saved with them).
##
## Every pirate of a camp is a People record: job "pirate", a rank (lord - the world's lord, one a camp: its master;
## captain; raider), a home "camp:<key>", a ship of their own (the camp's landed ships), kills, a bounty on their head,
## and a story log - and their own drachmas ("money": carried on them, dropped where they fall - CosmosLoot). A camp is a
## record too: its size (how many it keeps), its raids and losses - no purse of its own: its means are what its people
## carry between them (purse; recruits paid out of them, the richest first; the user, 2026-12-17). The camp's
## people go on living with People's tick; those not near you are simulated as numbers (`tick_world` - raids by their
## odds, logged), those near you are real NPCs (PirateDirector). Raids won raise the system's pirate activity and the
## raiders' purses (and so the camp's size); losses lower them; a fallen captain's place goes to a raider, a fallen lord's to a captain
## (and the camp is shaken).

const LORD := "lord"
const CAPTAIN := "captain"
const RAIDER := "raider"
const SIZE_MIN := 4
const SIZE_MAX := 9
const RAID_EVERY := 90.0          # s of galaxy time: an unwatched camp's band tries a raid this often (by a chance)
const BOUNTY_PER_KILL := 150
const RECRUIT_EVERY := 150.0      # s of galaxy time between a camp's recruiting ships (one shipload at most each time)
const RECRUIT_COST := 60          # dr a recruit costs, paid out of the camp's people's purses (a poor camp stays thin)
const SHIP_LOAD := 4              # recruits a ship brings at once
const FIGHT_QUIET := 90.0         # s: nobody joins a camp that has fought this lately (clearing it clears it)
const RESETTLE_AFTER := 360.0     # s: a wiped-out camp lies abandoned at least this long (6 min; was an hour - the user, 2026-12-17) before the Sea Peoples settle it again
const NICKS := ["the Gull", "Red-Hand", "Saltbeard", "One-Eye", "the Kite", "Black Anchor", "the Weasel", "Ironhide", "Sharktooth",
	"the Limp", "Cutter", "the Whisper", "Gorgon", "Hook", "the Jackal", "Dry-Tongue"]
const SHIPS := ["traced_pirate_reaver", "traced_pirate_bonescythe", "traced_pirate_corsair", "traced_pirate_ribcage", "traced_pirate_banner",
	"traced_pirate_maw", "traced_pirate_twinaxe", "traced_pirate_scythe", "traced_pirate_skullbarge"]   # (ShipDesigns ids, the smaller ones: they fit a camp)
const PATH := "res://scripts/sim/pirate_empire.gd"
const STASH := "res://scripts/world/life/camp_stash.gd"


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


## The camp record of `key` (made the first time): a planet's, in a system, its size and its ships (design ids). ("wealth": unused since 2026-12-17 - the money is the
## people's own - still drawn, so the camps' sizes come out as they always did.)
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
	for id in People._group(key):   # (People's own index of the living by home - kept on every move and death: no scan of everyone)
		var p: Dictionary = People.persons.get(id, {})
		if not p.is_empty() and p["alive"] and p["job"] == "pirate" and str(p["home"]) == key:
			out.append(id)
	out.sort_custom(func(a, b): return _rank_ord(People.persons[a]) < _rank_ord(People.persons[b]) \
		or (_rank_ord(People.persons[a]) == _rank_ord(People.persons[b]) and int(People.persons[a]["kills"]) > int(People.persons[b]["kills"])))
	return out


## The camp's means: the drachmas its people `ids` carry between them (a camp has no purse of its own).
static func purse_of(ids: Array) -> int:
	var t := 0
	for id in ids:
		t += maxi(0, int(People.persons.get(id, {}).get("money", 0)))
	return t


## `amount` paid out of the purses of `ids`, the richest first (the lord, a captain...) - as far as they go.
static func _pay(ids: Array, amount: int) -> void:
	var rich := ids.duplicate()
	rich.sort_custom(func(a, b): return int(People.persons[a]["money"]) > int(People.persons[b]["money"]))
	for id in rich:
		if amount <= 0:
			return
		var p: Dictionary = People.persons[id]
		var take := mini(amount, maxi(0, int(p["money"])))
		p["money"] = int(p["money"]) - take
		amount -= take


static func _rank_ord(p: Dictionary) -> int:
	return {LORD: 0, CAPTAIN: 1}.get(str(p.get("rank", RAIDER)), 2)


## The camp's people, made the first time (a lord, captains, raiders - each with a past), and any gap refilled up to its
## size. The ids of the living, ranked.
static func folk(key: String, system := "", world := "") -> Array:
	var c := camp(key, system, world)
	var ids := members(key)
	if ids.is_empty() and int(c["raids"]) == 0 and int(c["lost"]) == 0 and str(c["lord"]) == "" and float(c.get("abandoned", -1.0)) < 0.0:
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
		_reinforce(c, ids)
		ids = members(key)
	return ids


static func _recruit(c: Dictionary, rank: String, r: RandomNumberGenerator, age: float) -> Dictionary:
	Engine.remove_meta("pe_idx")   # (a new person: the index of tick_world's turn is made again)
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


## Reinforcements: a camp's gaps filled only by recruits who come by ship (flagged "arriving" - PirateDirector lands their
## ship outside the palisade and they walk in down its ramp; out of your sight they land unseen), a shipload at most every
## RECRUIT_EVERY, each paid out of its people's purses, and none while the camp is fighting. A camp with nobody left is
## abandoned; after RESETTLE_AFTER the Sea Peoples may send a new lord and crew to it.
static func _reinforce(c: Dictionary, ids: Array) -> void:
	var now := Galaxy.time
	if ids.is_empty():
		if float(c.get("abandoned", -1.0)) < 0.0:
			c["abandoned"] = now   # (no hoard: each one's drachmas were on him where he fell)
			c["lord"] = ""
			_activity(c, -0.05)
			_news(c, "The pirate camp on %s is wiped out and abandoned" % _where(c))
		elif now - float(c["abandoned"]) >= RESETTLE_AFTER:
			var r := RandomNumberGenerator.new()
			r.seed = hash([c["key"], "settle", int(c["abandoned"])])
			if r.randf() < 0.5:
				c["abandoned"] = now - RESETTLE_AFTER * 0.5   # (not this time: asked again in half the wait)
				return
			_resettle(c, r)
		return
	if str(c["lord"]) == "" or not People.person(str(c["lord"])).get("alive", false):
		_promote(c)
	if now < float(c.get("next_recruit", 0.0)) or now - float(c.get("fight_t", -999.0)) < FIGHT_QUIET:
		return
	var gap := int(c["size"]) - ids.size()
	if gap <= 0:
		return
	c["next_recruit"] = now + RECRUIT_EVERY
	var n := mini(mini(gap, SHIP_LOAD), purse_of(ids) / RECRUIT_COST)
	if n <= 0:
		return   # (too poor to pay anyone: thin it stays)
	_pay(ids, n * RECRUIT_COST)
	var r := RandomNumberGenerator.new()
	r.seed = hash([c["key"], c["raids"], c["lost"], ids.size(), int(now)])
	var lord := People.person(str(c["lord"]))
	load(STASH).bring(c, n, r)   # (they bring the camp's crates a share of loot)
	for i in n:
		var p := _recruit(c, RAIDER, r, r.randf_range(19.0, 40.0))
		p["arriving"] = now
		People._log(p, "Paid to join %s's camp; came in on a ship" % (People.full_name(lord) if not lord.is_empty() else "the"))
		ids.append(p["id"])


## The counterattack's men (PirateDirector: a ship that fled comes back with others, and they storm the camp): up to `n`
## new raiders of the camp `key` - its gaps filled (at least 3, the camp at most SIZE_MAX), free (the Sea Peoples send
## them), flagged "arriving" (the director lands them down the ramps). Their ids; [] for none (a camp gone, or full).
static func storm_recruits(key: String, n: int) -> Array:
	var c: Dictionary = camps().get(key, {})
	if c.is_empty() or float(c.get("abandoned", -1.0)) >= 0.0:
		return []
	var ids := members(key)
	var k := mini(n, mini(maxi(int(c["size"]) - ids.size(), 3), SIZE_MAX - ids.size()))
	if k <= 0:
		return []
	c["size"] = clampi(maxi(int(c["size"]), ids.size() + k), SIZE_MIN, SIZE_MAX)
	var r := RandomNumberGenerator.new()
	r.seed = hash([key, "storm", int(Galaxy.time)])
	load(STASH).bring(c, k, r)
	var out: Array = []
	for i in k:
		var p := _recruit(c, RAIDER, r, r.randf_range(19.0, 40.0))
		p["arriving"] = Galaxy.time
		People._log(p, "Came with the ships that stormed back to the camp on %s" % _where(c))
		out.append(p["id"])
	return out


## A new lord and crew for an abandoned camp, all arriving by ship.
static func _resettle(c: Dictionary, r: RandomNumberGenerator) -> void:
	c["abandoned"] = -1.0
	c.erase("claimed")   # (the old crew's ships salvaged: the new crew's own come down - PirateDirector._ships_heal)
	c["size"] = SIZE_MIN + 1
	c["next_recruit"] = Galaxy.time + RECRUIT_EVERY
	c["fight_t"] = -999.0
	load(STASH).fresh(c, r)   # (the new crew's own loot in the crates)
	for i in int(c["size"]):
		var rank := LORD if i == 0 else (CAPTAIN if i <= 1 else RAIDER)
		var p := _recruit(c, rank, r, r.randf_range(22.0, 50.0))
		p["arriving"] = Galaxy.time
		if rank == LORD:
			c["lord"] = p["id"]
			People._log(p, "Came to settle the abandoned camp on %s" % _where(c))
	_rivalries(c, r)
	_news(c, "The Sea Peoples have settled the old camp on %s again" % _where(c))


## A camp fought (a member hurt, in a fight, or dead): no recruits till it's been quiet a while.
static func fighting(key: String) -> void:
	var c: Dictionary = camps().get(key, {})
	if not c.is_empty():
		c["fight_t"] = Galaxy.time


static func abandoned(key: String) -> bool:
	return float(camps().get(key, {}).get("abandoned", -1.0)) >= 0.0


## Whoever is still flagged as on the way (no one watched them land): landed, home.
static func landed_unseen(key: String) -> void:
	for id in members(key):
		People.persons[id].erase("arriving")


static func _where(c: Dictionary) -> String:
	return str(c.get("world", "")) if str(c.get("world", "")) != "" else "the world"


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
	if abandoned(key_of(planet_id, i)):
		return "Abandoned pirate camp"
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
	c["fight_t"] = Galaxy.time
	var rk := str(p.get("rank", RAIDER))
	_news(c, "%s of the Sea Peoples is dead: %s" % [title_of(p), why.to_lower()] if rk != RAIDER else "A raider of the Sea Peoples, %s %s, is dead" % [p["n"], p["f"]])
	_activity(c, -0.01)
	if rk == LORD:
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
	p["money"] = int(p["money"]) + 60   # (what the dead carried: his now)
	var c: Dictionary = camps().get(str(p["home"]), {})
	if not c.is_empty():
		_grow(c)
		_activity(c, 0.005)


# --- Influence ----------------------------------------------------------------------------

static func _activity(c: Dictionary, d: float) -> void:
	var sys: Dictionary = Galaxy.systems.get(str(c.get("system", "")), {})
	if not sys.is_empty():
		sys["pirates"] = clampf(float(sys.get("pirates", 0.3)) + d, 0.05, 1.5)


static func _grow(c: Dictionary) -> void:
	var w := purse_of(members(str(c["key"])))   # (its people's drachmas between them)
	if w > 400 + 250 * (int(c["size"]) - 5) and int(c["size"]) < SIZE_MAX:
		c["size"] = int(c["size"]) + 1
		_news(c, "The pirate camp on %s grows" % (str(c.get("world", "")) if str(c.get("world", "")) != "" else "the world"))
	elif w < 80 * (int(c["size"]) - 4) and int(c["size"]) > SIZE_MIN:
		c["size"] = int(c["size"]) - 1


static func _news(c: Dictionary, text: String) -> void:
	if str(c.get("system", "")) == str(Galaxy.current_system) and Engine.get_main_loop() != null and Engine.get_main_loop().root.has_node("GameLog"):
		GameLog.post(text, "info")


# --- Raids by the numbers (a band far from anyone's eyes) -----------------------------------

## A band of 3-6 of the camp's raiders (the lord stays) falls on someone out of your sight: by the odds - the band's strength
## (its kills) against a target's - the loot, the dead, the logs, the system's activity. Returns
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
		for id in band:
			var p: Dictionary = People.persons[id]
			p["money"] = maxi(0, int(p["money"]) - r.randi_range(10, 40))   # (driven off: what they spent and lost)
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
	c["raids"] = int(c["raids"]) + 1
	var lead: Dictionary = People.person(lead_id)
	var rest := credits
	if not lead.is_empty() and lead["alive"]:
		lead["money"] = int(lead["money"]) + credits / 4
		rest -= credits / 4
	var ids := members(key)   # (the rest shared out among the camp: in their purses)
	for id in ids:
		People.persons[id]["money"] = int(People.persons[id]["money"]) + rest / ids.size()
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
		Engine.set_meta("pe_idx_on", true)   # (members() reads one index of the pirates built once for this camp's turn)
		Engine.remove_meta("pe_idx")
		landed_unseen(str(key))   # (their ships came down out of anyone's sight)
		folk(str(key))
		var r := RandomNumberGenerator.new()
		r.seed = hash([key, int(Galaxy.time)])
		if r.randf() < 0.6:
			abstract_raid(str(key), r)
		folk(str(key))   # (the gaps filled, as far as the time, their purses and the quiet allow)
		Engine.remove_meta("pe_idx_on")
		Engine.remove_meta("pe_idx")
		return   # (one camp a call: the others' turns come on the next frames, never all in one)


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
	rad = maxf(rad, 56.0)   # (room for the lord's compound, 36 m wide, and the big stall buildings)
	var props: Array = []
	var tries := 0
	var to_ship0: Vector2 = Vector2(ships[0]["pos"].x, ships[0]["pos"].z) - centre
	var ga0 := (to_ship0.angle() + PI) if to_ship0.length() > 0.5 else 0.0
	var gate_pt := centre + Vector2(cos(ga0), sin(ga0)) * rad
	# the lord's compound first, on a stream of its own: its back to the palisade off to a side of the gate, its front toward the middle
	var rm := RandomNumberGenerator.new()
	rm.seed = seed ^ 0x6d617374
	var mast_ok := false
	for da in [70.0, -70.0, 90.0, -90.0, 50.0, -50.0, 110.0, -110.0, 130.0, -130.0, 30.0, -30.0]:
		for dd in [16.0, 18.0, 20.0, 23.0, 27.0]:
			if mast_ok:
				break
			var da_f: float = da
			var dd_f: float = dd
			var an: float = ga0 + deg_to_rad(da_f + rm.randf_range(-6.0, 6.0))
			var pc: Vector2 = centre + Vector2(cos(an), sin(an)) * (rad - dd_f)
			var dir: Vector2 = (centre - pc).normalized()
			var yw := atan2(dir.x, dir.y)
			if _rect_free(pc, yw, MAST_HALF, ramps, feet, props, centre, rad, gate_pt):
				props.append({"kind": "mast", "pos": Vector3(pc.x, 0, pc.y), "r": 26.0, "yaw": yw, "rect": MAST_HALF})
				mast_ok = true
	var want := [["tent", 1 + size / 4, 3.4], ["shack", 1 + size / 5, 2.8], ["crate", 4 + size / 2, 0.9], ["rock", 3, 1.6]]
	for w in want:
		var n := 0
		tries = 0   # (a budget of tries for each kind: the big buildings' many misses mustn't starve the crates)
		while n < int(w[1]) and tries < 800:
			tries += 1
			var a := r.randf() * TAU
			var d := r.randf_range(7.0, rad - 4.0)
			var p := Vector2(cos(a), sin(a)) * d + centre
			var yaw0 := r.randf() * TAU
			if w[0] == "shack":   # (a stall building, 18 x 10 m: its front toward the camp's middle)
				var dirs := (centre - p).normalized()
				yaw0 = atan2(dirs.x, dirs.y) + r.randf_range(-0.5, 0.5)
				if not _rect_free(p, yaw0, SHACK_HALF, ramps, feet, props, centre, rad, gate_pt):
					continue
				props.append({"kind": w[0], "pos": Vector3(p.x, 0, p.y), "r": 14.0, "yaw": yaw0, "rect": SHACK_HALF})
				n += 1
				continue
			if _hits(p, float(w[2]) + 1.6, ramps, feet, props):
				continue
			props.append({"kind": w[0], "pos": Vector3(p.x, 0, p.y), "r": float(w[2]), "yaw": yaw0})
			n += 1
	for k in ["fire"]:
		var placed := false
		while not placed and tries < 1200:
			tries += 1
			var a := r.randf() * TAU
			var p := Vector2(cos(a), sin(a)) * r.randf_range(4.0, rad * 0.7) + centre
			if not _hits(p, 1.5, ramps, feet, props):
				props.append({"kind": k, "pos": Vector3(p.x, 0, p.y), "r": 1.0, "yaw": 0.0})
				placed = true
	# the lived-in extras (a weapon rack, a tarp lean-to, a loot pile, a barrel cluster): from a stream of their own, after the
	# rest, so the props above and the camp's size and ground never change with them
	var rx := RandomNumberGenerator.new()
	rx.seed = seed ^ 0x51ab7
	var extra := [["rack", 1 + size / 6, 1.5], ["lean_to", size / 6, 2.4], ["loot", 1 + size / 7, 1.3], ["barrels", 1 + size / 5, 1.1]]
	var xtries := 0
	for w in extra:
		var n := 0
		while n < int(w[1]) and xtries < 600:
			xtries += 1
			var a := rx.randf() * TAU
			var d := rx.randf_range(6.0, rad - 4.0)
			var p := Vector2(cos(a), sin(a)) * d + centre
			var yaw1 := rx.randf() * TAU
			if w[0] == "lean_to":   # (an 11 m stall: its front toward the middle)
				var dirl := (centre - p).normalized()
				yaw1 = atan2(dirl.x, dirl.y) + rx.randf_range(-0.4, 0.4)
				if not _rect_free(p, yaw1, LEAN_HALF, ramps, feet, props, centre, rad, gate_pt):
					continue
				props.append({"kind": w[0], "pos": Vector3(p.x, 0, p.y), "r": 8.0, "yaw": yaw1, "rect": LEAN_HALF})
				n += 1
				continue
			if _hits(p, float(w[2]) + 1.6, ramps, feet, props):
				continue
			props.append({"kind": w[0], "pos": Vector3(p.x, 0, p.y), "r": float(w[2]), "yaw": yaw1})
			n += 1
	# the sci-fi lamp posts: along the palisade's inside, and either side of the gate's way in
	var lamp_pts: Array = []
	var nlp := int(TAU * (rad - 2.8) / 16.0)
	for i in nlp:
		var la := TAU * float(i) / nlp + 0.2
		lamp_pts.append(centre + Vector2(cos(la), sin(la)) * (rad - 2.8))
	var way := centre - gate_pt
	var wayn := way.normalized()
	var wside := Vector2(-wayn.y, wayn.x)
	for k in range(1, int(way.length() / 12.0)):
		for sd in [-1.0, 1.0]:
			var sdf: float = sd
			lamp_pts.append(gate_pt + wayn * (k * 12.0 - 3.0) + wside * sdf * 5.0)
	for q: Vector2 in lamp_pts:
		if q.distance_to(gate_pt) < 5.0 or q.distance_to(centre) > rad - 1.5 or _hits(q, 1.3, ramps, feet, props):
			continue
		var dl := (centre - q).normalized()
		props.append({"kind": "lamp_post", "pos": Vector3(q.x, 0, q.y), "r": 0.6, "yaw": atan2(-dl.y, dl.x)})
	var posts: Array = []
	var n_posts := int(TAU * rad / 2.6)
	var to_ship: Vector2 = Vector2(ships[0]["pos"].x, ships[0]["pos"].z) - centre
	var ga := (to_ship.angle() + PI) if to_ship.length() > 0.5 else 0.0   # (the main gate: across the camp from the lord's ship)
	var main_gate := centre + Vector2(cos(ga), sin(ga)) * rad
	var gas: Array = [ga]   # (the side gates: about a quarter and a half round from the main one - each where its way in and
	# out, 8 m deep either side of the wall, is clear of the props, the ships and their ramps; none where none is)
	for wq in [PI * 0.5, -PI * 0.5, PI]:
		for off in [0.0, 0.12, -0.12, 0.24, -0.24, 0.36, -0.36, 0.5, -0.5]:
			var a1: float = ga + float(wq) + float(off)
			var dr := Vector2(cos(a1), sin(a1))
			var clear := true
			for dd in [-8.0, -5.0, -2.5, 2.5, 5.0]:
				if _hits(centre + dr * (rad + float(dd)), 2.2, ramps, feet, props):
					clear = false
					break
			for g0 in gas:
				if absf(angle_difference(a1, float(g0))) * rad < 20.0:
					clear = false
			if clear:
				gas.append(a1)
				break
	var gate_pts: Array = []
	for g1 in gas:
		gate_pts.append(Vector3(centre.x + cos(float(g1)) * rad, 0, centre.y + sin(float(g1)) * rad))
	_yard(seed, props, ramps, feet, centre, rad, gate_pts)
	for i in n_posts:
		var a := TAU * float(i) / n_posts
		var p := centre + Vector2(cos(a), sin(a)) * rad
		var gate := false   # (a gap of two or three posts' room at each gate: its leaves close it)
		for g1 in gas:
			if absf(angle_difference(a, float(g1))) * rad < 2.6:
				gate = true
		for rp in ramps:
			if (rp as Rect2).grow(3.0).has_point(p):
				gate = true
		if not gate:
			posts.append(Vector3(p.x, 0, p.y))
	return {"ship": ships[0]["pos"], "ship_yaw": 0.0, "ships": ships, "ramp": ramps[0], "ramps": ramps, "feet": feet, "props": props,
		"posts": posts, "centre": Vector3(centre.x, 0, centre.y), "radius": rad + centre.length(), "gate": Vector3(main_gate.x, 0, main_gate.y),
		"gates": gate_pts, "ring": rad}


const YARD_SPOTS := {   # where stores stand by each building, in its frame (x across, z its front)
	"mast": [Vector2(-9.5, 10.8), Vector2(9.5, 11.0), Vector2(-19.0, 10.6), Vector2(19.5, 10.8), Vector2(-27.2, 2.0), Vector2(27.2, 1.0)],
	"shack": [Vector2(-10.0, 10.4), Vector2(10.4, 10.2), Vector2(-16.2, 0.0), Vector2(16.2, -1.0)],
	"lean_to": [Vector2(-9.9, 3.0), Vector2(9.9, 2.4), Vector2(4.0, 8.0)],
	"tent": [Vector2(-5.0, 0.4), Vector2(4.9, -0.8), Vector2(0.4, -4.6)]}
const YARD_KINDS := ["crate", "crate", "generator", "crate", "barrels", "crate", "generator", "loot"]

## The camp's yard filled in, last of all (from a stream of its own: nothing laid out before it moves): stores and machines by
## each building, barricades either side of each gate's way in and out in the open facing the wall, hoses and cables over the
## ground - never on a gate's way in, a ramp or a hull's ground.
static func _yard(seed: int, props: Array, ramps: Array, feet: Array, centre: Vector2, rad: float, gate_pts: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed ^ 0x3a7d1
	var put := func(kind: String, p: Vector2, size: float, yaw: float, gap := 0.5) -> bool:
		if p.distance_to(centre) > rad - 4.5 - size or _hits(p, size + gap, ramps, feet, props):
			return false
		for g: Vector3 in gate_pts:   # (each gate's way in, 14 m deep and 4 m to a side, stays open)
			var q := p - Vector2(g.x, g.z)
			var n := (centre - Vector2(g.x, g.z)).normalized()
			var along := q.dot(n)
			if along > -2.0 and along < (14.0 if g != gate_pts[0] else rad) and absf(q.dot(Vector2(-n.y, n.x))) < 4.0 + size:
				return false
		props.append({"kind": kind, "pos": Vector3(p.x, 0, p.y), "r": size, "yaw": yaw})
		return true
	var k := r.randi() % YARD_KINDS.size()
	for o: Dictionary in props.duplicate():
		for s: Vector2 in YARD_SPOTS.get(str(o["kind"]), []):
			var yw: float = o["yaw"]
			var at := Vector2(o["pos"].x, o["pos"].z) + Vector2(s.x * cos(yw) + s.y * sin(yw), -s.x * sin(yw) + s.y * cos(yw)) + Vector2(r.randf_range(-0.4, 0.4), r.randf_range(-0.4, 0.4))
			if put.call(YARD_KINDS[k % YARD_KINDS.size()], at, 1.3, yw + r.randf_range(-0.25, 0.25) + (PI * 0.5 if r.randf() < 0.3 else 0.0)):
				k += 1
	for g: Vector3 in gate_pts:
		var gp := Vector2(g.x, g.z)
		var n := (centre - gp).normalized()
		for sd in [-1.0, 1.0]:
			put.call("barrier", gp + n * 9.5 + Vector2(-n.y, n.x) * (float(sd) * 6.3), 1.7, atan2(-n.x, -n.y) + float(sd) * 0.25)
	for want in [["barrier", 5, 1.7], ["cable", 5, 1.8], ["crate", 5, 1.3]]:
		var left: int = want[1]
		for t in 90:
			if left <= 0:
				break
			var a := r.randf() * TAU
			var d := r.randf_range(0.25, 0.85) * rad
			var yaw := PI * 0.5 - a if want[0] == "barrier" else r.randf() * TAU
			if put.call(want[0], centre + Vector2(cos(a), sin(a)) * d, float(want[2]), yaw, 1.2):
				left -= 1


static func _hits(p: Vector2, rr: float, ramps: Array, feet: Array, props: Array) -> bool:
	for rp in ramps:
		if (rp as Rect2).grow(rr).has_point(p):
			return true
	for f in feet:
		if (f as Rect2).grow(rr).has_point(p):
			return true
	for o in props:
		if o.has("rect"):
			var q := p - Vector2(o["pos"].x, o["pos"].z)   # (into the piece's frame: x right, z its front; yaw turns a point as Vector3.rotated(UP, yaw))
			var yw: float = o["yaw"]
			var lx := q.x * cos(yw) - q.y * sin(yw)
			var lz := q.x * sin(yw) + q.y * cos(yw)
			var h: Vector2 = o["rect"]
			if maxf(absf(lx) - h.x, 0.0) ** 2 + maxf(absf(lz) - h.y, 0.0) ** 2 < rr * rr:
				return true
		elif Vector2(o["pos"].x, o["pos"].z).distance_to(p) < float(o["r"]) + rr:
			return true
	return false


const MAST_HALF := Vector2(24.8, 8.8)    # (the lord's compound's ground, half extents in its frame: x across, z front)
const SHACK_HALF := Vector2(13.6, 7.8)
const LEAN_HALF := Vector2(8.0, 5.6)


## Whether an oriented rectangle (centre c, yaw, half extents) lies inside the palisade, clear of the ramps, the ships' ground, the
## other props and the gate's way in: sampled every 2 m.
static func _rect_free(c: Vector2, yaw: float, half: Vector2, ramps: Array, feet: Array, props: Array, centre: Vector2, rad: float, gate_pt: Vector2) -> bool:
	var nx := maxi(2, int(ceil(half.x * 2.0 / 2.0)))
	var nz := maxi(2, int(ceil(half.y * 2.0 / 2.0)))
	for i in nx + 1:
		for j in nz + 1:
			var lx := -half.x + half.x * 2.0 * i / nx
			var lz := -half.y + half.y * 2.0 * j / nz
			var w := c + Vector2(lx * cos(yaw) + lz * sin(yaw), -lx * sin(yaw) + lz * cos(yaw))
			if w.distance_to(centre) > rad - 1.5:
				return false
			if _hits(w, 1.6, ramps, feet, props):
				return false
			# (the way in: a corridor 8 m wide from the gate to the middle)
			var ab := centre - gate_pt
			var k := clampf((w - gate_pt).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			if w.distance_to(gate_pt + ab * k) < 5.0:
				return false
	return true
