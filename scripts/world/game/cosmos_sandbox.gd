class_name CosmosSandbox
extends Node
## The sandbox's ways to make a living (a child of Cosmos): every city's people
## by its landing field - the ore buyer (your pack's raw minerals for drachmas),
## the courier's office (a package to carry to a town on another world or a
## station: in your hands - set down, picked up - handed over there for its pay),
## the local pilot (a ride for a fee: their ship comes down on the field, he
## walks over and up its ramp to its pilot's seat, you walk up after him, he
## flies you to a town on another world or a station); your
## scanner (Z: the deposits round you and the places - towns, caves, dungeons,
## pirate camps, lairs, armed foes - marked for a while); raiders' bounties as
## vouchers, handed in at a station's harbour office. Their state rides in the
## save (CosmosGame.extra: "package", "bounties"). A fine owed to a town's empire
## (CosmosLaw.empire_fine): none of its people deal with you (refused_talk) - the
## courier's office takes the fine.

const ROLES := {"vendor": "ore buyer", "courier": "courier's office", "pilot": "local pilot"}
const SCAN_TIME := 60.0          # s the scan's marks stay
const SCAN_ORE := 600.0          # m: deposits found within this
const SCAN_FAR := 14000.0        # m: places found within this
const VENDOR_PAY := 1.5          # of a mineral's value (raw ore's worth more to a town than in a station's market)

var cosmos: Cosmos
var scan_marks: Array = []       # [world position (planet-local if planet), planet or null, label, kind, until]
var scan_pulse := 0.0            # (the pulse's ring on the HUD: 1 -> 0)
var _box: Node3D                 # the package set down
var _box_deck: Node3D            # (on a deck: the port, a ship's insides) or null (the ground)
var _box_pl: CosmosPlanet
var _box_at := Vector3.ZERO      # deck-local or planet-local
var _ride: CosmosNpcShip         # the ride you hired, on its way or waiting


func _process(delta: float) -> void:
	scan_pulse = maxf(0.0, scan_pulse - delta)
	var now := Time.get_ticks_msec() / 1000.0
	if not scan_marks.is_empty() and float(scan_marks[0][4]) < now:
		scan_marks = scan_marks.filter(func(m): return float(m[4]) >= now)
	if _box:   # (moved with its world or deck)
		if _box_deck and is_instance_valid(_box_deck):
			_box.global_transform = _box_deck.global_transform * Transform3D(Basis(), _box_at)
		elif _box_pl and is_instance_valid(_box_pl):
			var u := _box_at.normalized()   # (planet-local: it turns with its world)
			_box.global_transform = _box_pl.global_transform * Transform3D(Basis.looking_at(u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.FORWARD), u), _box_at)
		else:
			_box.queue_free()
			_box = null
			holding(true)   # (its world gone: it's in your hands again)


# --- Who's who by the field ------------------------------------------------------------

## A city's people beside its landing field: [role, spot from the field's middle (CosmosTown.port)] -
## the ore buyer sat at his desk in his own house (OFFICES; on his chair - CosmosTown.ORE_SEAT_X - facing the door), the
## local pilot just inside his own house's door, the courier's office the clerk behind the logistics house's counter
## (CosmosTown.LOGISTICS).
static func spots() -> Array:
	return [["vendor", Vector3(-26.58, 0.0, -20.0)], ["courier", Vector3(-46.0, 0.0, 13.0)], ["pilot", Vector3(-24.0, 0.0, 20.0)]]


## The ore buyer's and the local pilot's houses on the field's corners by the town (town-local, a city's - CosmosTown
## builds them): [role, min corner (x, z), max corner, where along its side the door is (0..1)] - one storey,
## three cells square (12 m; clear of the field's corner lamps), the door on the field's side (+x), their keeper standing just in from it (spots).
const OFFICES := [["vendor", Vector2(89.5, -30.0), Vector2(101.5, -18.0), 1.0], ["pilot", Vector2(89.5, 18.0), Vector2(101.5, 30.0), 0.0]]


func prompt_for(x: Node) -> Array:
	if x.role == "captain":   # (a landing pad's ship's pilot, ashore: CosmosLandingField)
		return ["Talk to %s" % str(x.label), "svc:%d" % x.get_instance_id()]
	return ["Talk to the %s" % ROLES[x.role], "svc:%d" % x.get_instance_id()]


func talk(x: Node) -> void:
	var no := refused_talk(x)
	if not no.is_empty():   # (a fine owed to the town's empire: no dealings - the courier's office takes the fine)
		cosmos.converse(no[0], no[1])
		return
	match str(x.role):
		"vendor": _vendor(x)
		"courier": _courier(x)
		"pilot": _pilot(x)
		"captain": _captain(x)


func _who(x: Node) -> String:
	if x.role == "captain":
		return str(x.get_meta("who", "The pilot"))
	return "The %s" % ROLES.get(x.role, "townsman")


# --- A fine owed to the town's empire (CosmosLaw.empire_fine) ------------------------------

## Town `t`'s empire.
static func empire_of(t: Node) -> String:
	return str(t.site.get("empire", "minoa")) if t != null and is_instance_valid(t) and t.get("site") is Dictionary else ""


## Why town `t`'s people won't deal with you - "" if they will (no fine owed to its empire).
static func refused_in(t: Node) -> String:
	var emp := empire_of(t)
	return CosmosLaw.refusal(emp, "cities") if emp != "" else ""


## Talking to `x` (the ore buyer, the courier's office, the local pilot, a pad's pilot) while
## a fine's owed to his town's empire: [lines, choices] - his refusal, and at the courier's
## office the fine to pay; [] - no fine, his own talk.
func refused_talk(x: Node) -> Array:
	var t: Node = x.get("town")
	var no := refused_in(t)
	if no == "":
		return []
	var who := _who(x)
	var choices: Array = []
	if x.role == "courier":
		choices = CosmosLaw.pay_choices(empire_of(t), func(words: String): cosmos.converse([[who, words]], []))
	choices.append(_bye(x))
	return [[[who, no]], choices]


func _bye(x: Node) -> Array:
	return ["Farewell", func(): cosmos.converse([[_who(x), "Good roads to you."]], [])]


# --- The ore buyer ------------------------------------------------------------------------

func _ore_in_pack() -> Dictionary:
	var out := {}
	for id in Mining.MINERALS:
		var n: int = CosmosGame.data.count(id)
		if n > 0:
			out[id] = n
	return out


static func ore_price(id: String) -> int:
	return maxi(1, roundi(float(Items.info(id).get("value", 10)) * VENDOR_PAY))


func _vendor(x: Node) -> void:
	var ore := _ore_in_pack()
	var total := 0
	var units := 0
	for id in ore:
		total += ore_price(id) * int(ore[id])
		units += int(ore[id])
	var choices: Array = []
	if units > 0:
		choices.append(["Sell all my ore (%d units: %d dr)" % [units, total], func():
			for id in ore:
				CosmosGame.data.remove_item(id, int(ore[id]))
			CosmosGame.data.add_credits(total)
			cosmos.note_event("ore_sold")
			cosmos.converse([[_who(x), "%d drachmas - counted out. Bring me more." % total]], [_bye(x)])])
	choices.append(["What do you buy?", func():
		var list: Array = []
		for id in Mining.MINERALS:
			list.append("%s %d" % [Items.info(id).get("name", id), ore_price(id)])
		cosmos.converse([[_who(x), "Raw ore, dug or cut from the ground - your mining beam on a deposit (your scanner finds them). Per unit: " + ", ".join(list.slice(0, 8)) + "."]], [_bye(x)])])
	choices.append(_bye(x))
	cosmos.converse([[_who(x), "Ore buyer. I pay fair for what you dig." if units == 0 else "Let's see what you've brought - %d units." % units]], choices)


# --- The courier's office: packages ------------------------------------------------------

func package() -> Dictionary:
	return CosmosGame.extra.get("package", {})


## Your package in your hands (`on`): the walker carrying it.
func holding(on: bool) -> void:
	var w := cosmos.walker
	if w:
		w.set_carry(on and not package().is_empty())


## Delivery jobs from town `t`'s logistics house: a parcel from its store for another
## city's logistics house - on this world or another of the system's - or for one of its
## stations; a few (no more than it has in store), each its pay by the distance.
func jobs_from(t: Node) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(t.site.get("name", "")) + str(int(Galaxy.time / 300.0)))   # (new ones every five minutes)
	var all: Array = []
	for pl: CosmosPlanet in cosmos.planets:
		for s in pl.towns:
			if str(s.get("kind", "")) != "city" or (pl == t.planet and s == t.site):
				continue   # (a city's logistics house: none in a village)
			var at: Vector3 = pl.to_global((s["dir"] as Vector3) * (pl.radius + float(s.get("h", 0.0))))
			all.append({"kind": "town", "planet": str(pl.rec.get("name", "")), "town": str(s["name"]), "label": "%s on %s" % [s["name"], pl.rec.get("name", "")],
				"far": at.distance_to(t.global_position)})
	for st: CosmosStation in cosmos.stations:
		all.append({"kind": "station", "id": str(st.record.get("id", "")), "label": cosmos.label_of(st), "far": st.global_position.distance_to(t.global_position)})
	var out: Array = []
	var stock := CosmosCaravans.parcels(t.planet, CosmosCaravans.town_index(t))
	var towns := all.filter(func(d): return d["kind"] == "town").size()   # (the towns first in the list)
	for i in mini(mini(3, stock), all.size()):
		var j := rng.randi_range(0, all.size() - 1)
		if i == 0 and towns > 0:
			j = rng.randi_range(0, towns - 1)   # (one for another city's house at least, if there is one - the stations are many)
		var d: Dictionary = all[j]
		all.remove_at(j)
		d["reward"] = 280 + roundi(clampf(float(d["far"]) / 1000.0, 0.0, 120.0)) + rng.randi_range(0, 60) + (40 if d["kind"] == "station" else 0)   # (~30 of them and the tutorial's rewards: a first ship, ~13,800 dr)
		d["from"] = str(t.site.get("name", ""))
		out.append(d)
	return out


## The courier's office - the clerk behind the logistics house's counter: what he says, what
## you can do there - [lines, choices] (talk: converse; tests read them).
func courier_talk(x: Node) -> Array:
	var no := refused_talk(x)
	if not no.is_empty():
		return no
	var p := package()
	var here := str(x.town.site.get("name", ""))
	var here_pl := str(x.town.planet.rec.get("name", ""))
	var stock := CosmosCaravans.parcels(x.town.planet, CosmosCaravans.town_index(x.town))
	var choices: Array = []
	if not p.is_empty():
		var dest: Dictionary = p["dest"]
		if dest["kind"] == "town" and dest["town"] == here and dest["planet"] == here_pl:
			if cosmos.walker and cosmos.walker.carrying:
				choices.append(["Hand over the package (%d dr)" % int(p["reward"]), func(): _deliver(x, p)])
			else:
				return [[[_who(x), "That's for our house? Bring it here - I'll not fetch it off the ground."]], [_bye(x)]]
		else:
			choices.append(["Give the package back (no pay)", func():
				CosmosGame.extra.erase("package")
				holding(false)
				_clear_box()
				CosmosLandingField.parcel_in(x.town, 1)
				cosmos.converse([[_who(x), "Back on the shelf it goes."]], [_bye(x)])])
		choices.append(_bye(x))
		if choices.size() > 1 and str(choices[0][0]).begins_with("Hand over"):
			return [[[_who(x), "From %s, for our house - signed for on the spot." % str(p.get("from", "?"))]], choices]
		var how := "the local pilot by the field flies there - for a fee" if dest["kind"] == "station" or dest.get("planet", "") != here_pl else "the main road runs there, or the local pilot by the field flies you - for a fee"
		return [[[_who(x), "Yours is for %s - %s." % [dest["label"], how]]], choices]
	for j in jobs_from(x.town):
		var job: Dictionary = j
		choices.append(["A package for %s - %d dr" % [job["label"], int(job["reward"])], func(): _accept(x, job)])
	choices.append(_bye(x))
	if stock <= 0:
		return [[[_who(x), "The racks are bare - the couriers' skiffs bring more in. Come back later."]], choices]
	return [[[_who(x), "Logistics - %d parcels in store. Couriers wanted, for the other cities' houses and the stations; you carry it, the pay's on delivery." % stock]], choices]


func _courier(x: Node) -> void:
	var t := courier_talk(x)
	cosmos.converse(t[0], t[1])


func _accept(x: Node, job: Dictionary) -> void:
	CosmosLandingField.parcel_in(x.town, -1)   # (off its racks)
	CosmosGame.extra["package"] = {"dest": job, "reward": int(job["reward"]), "from": job["from"]}
	if cosmos.walker:
		cosmos.walker.hands("pick_up", func(): holding(true))
	cosmos.note_event("package_taken")
	cosmos.converse([[_who(x), "Here - mind it. For %s; the local pilot can fly you there. Set it down when you must (%s), but don't leave it." % [job["label"], Keybinds.keys_text("drop")]]], [])


func _deliver(x: Node, p: Dictionary) -> void:
	CosmosGame.extra.erase("package")
	if x and x.get("town"):
		CosmosLandingField.parcel_in(x.town, 1)   # (onto its racks)
	if cosmos.walker:
		cosmos.walker.hands("put_down", func(): holding(false))
	CosmosGame.data.add_credits(int(p["reward"]))
	CosmosGame.extra["deliveries"] = int(CosmosGame.extra.get("deliveries", 0)) + 1
	cosmos.note_event("package_delivered")
	cosmos.converse([[_who(x) if x else "The harbour officer", "Signed for - %d drachmas. Come back for more." % int(p["reward"])]], [])


## At a station's port: the harbour officer takes a package for this station, and bounty vouchers.
func port_choices(role: String, who: String) -> Array:
	var out: Array = []
	if role != "officer":
		return out
	var p := package()
	var st := cosmos.port_station()
	var emp := str(st.record.get("empire", "")) if st else ""
	if st and CosmosLaw.empire_fine(emp) > 0:   # (a fine owed to its empire: paying it, nothing else)
		return CosmosLaw.pay_choices(emp, func(words: String): cosmos.converse([[who, words]], []))
	if not p.is_empty() and st and p["dest"]["kind"] == "station" and str(p["dest"]["id"]) == str(st.record.get("id", "")):
		if cosmos.walker and cosmos.walker.carrying:
			out.append(["Hand over the package (%d dr)" % int(p["reward"]), func(): _deliver(null, p)])
	var b := bounties()
	if int(b.get("dr", 0)) > 0:
		out.append(["Hand in my bounty vouchers (%d: %d dr)" % [int(b["n"]), int(b["dr"])], func():
			CosmosGame.data.add_credits(int(b["dr"]))
			CosmosGame.extra.erase("bounties")
			cosmos.note_event("bounty_claimed")
			cosmos.converse([[who, "%d drachmas from the empire's treasury - for the raiders. Good hunting." % int(b["dr"])]], [])])
	return out


# --- A package set down, picked up -----------------------------------------------------

## H: the package out of your hands onto the ground (or the deck), or back into them.
func drop_or_pick() -> void:
	var w := cosmos.walker
	if w == null or w.busy() or package().is_empty():
		return
	if w.carrying:
		w.hands("put_down", func(): _set_down(w))
	elif _box and _box.global_position.distance_to(w.global_position) < 2.2:
		w.hands("pick_up", func():
			_clear_box()
			holding(true)
			cosmos.note_event("box_up"))


func box_near() -> bool:
	var w := cosmos.walker
	return w != null and _box != null and not w.carrying and _box.global_position.distance_to(w.global_position) < 2.2


func _set_down(w: CosmosWalker) -> void:
	w.set_carry(false)
	cosmos.note_event("box_down")
	_clear_box()
	var c := MeshInstance3D.new()
	c.mesh = EmpireKit.crate_mesh(true)
	c.material_override = EmpireKit.mat("inside", "minoa")
	c.scale = Vector3(0.33, 0.36, 0.25)
	cosmos.world.add_child(c)
	_box = c
	var at := w.global_position + w.facing * 0.42
	if w.deck:
		_box_deck = w.deck
		var l: Vector3 = w.deck.to_local(at)
		l.y = float(w.deck.floor_y(l)) if w.deck.has_method("floor_y") else 0.0
		_box_at = l
	else:
		_box_pl = w.planet
		var local: Vector3 = w.planet.to_local(at)
		_box_at = local.normalized() * (w.planet.radius + w.floor_at(local))


func _clear_box() -> void:
	if _box:
		_box.queue_free()
	_box = null
	_box_deck = null
	_box_pl = null


# --- The local pilot: rides ----------------------------------------------------------------

## A town's landing field on `pl` (planet-local): level, x along it, on its deck.
static func field_of(pl: CosmosPlanet, site: Dictionary) -> Transform3D:
	var xf := CosmosTown.frame(site, pl.radius)
	var half := 85.0 if str(site.get("kind", "")) == "city" else 45.0
	return Transform3D(xf.basis, xf * Vector3(half + 38.0, 0.05, 0.0))


## A hired ride still waiting on town `t`'s field (its pilot gone aboard or on his way): no new pilot there yet.
func pilot_busy(t: Node) -> bool:
	return _ride != null and is_instance_valid(_ride) and _ride.hire.get("town") == t and _ride.hire_state() in ["arrive", "wait"]


func _fee(far: float) -> int:
	return clampi(25 + roundi(far / 2500.0), 25, 140)


func _pilot(x: Node) -> void:
	if _ride and is_instance_valid(_ride) and _ride.hire.get("pilot") == x:
		cosmos.converse([[_who(x), "My ship's coming down on the field for you - I'll be aboard; up the ramp when you're ready."]], [_bye(x)])
		return
	var choices: Array = []
	for o in ride_offers(x.town):
		var d: Dictionary = o[2]
		var fee: int = o[1]
		choices.append(["Fly me to %s - %d dr" % [o[0], fee], func(): _hire(x, d, fee)])
	choices.append(_bye(x))
	cosmos.converse([[_who(x), "Need a ride? I fly to this world's other cities, the other worlds' towns, the stations - and by hyperdrive to the stars near. Pay up front."]], choices)


## Where a pilot of town `t` flies you, and for how much: [[label, fee, destination]] -
## your package's place first, a city on each other world, the system's stations,
## the stars its hyperdrive reaches in a jump or two (RIDE_JUMPS of RIDE_REACH light-years).
const RIDE_JUMPS := 2
const RIDE_REACH := 26.0         # ly a jump (a shuttle's hyperdrive)
const JUMP_FEE := 150            # dr a jump (and a run out to jump: JUMP_BASE)
const JUMP_BASE := 60


func ride_offers(t: Node) -> Array:
	var dests: Array = []
	var p := package()
	var here_pl := str(t.planet.rec.get("name", ""))
	var here := str(t.site.get("name", ""))
	if not p.is_empty() and str(p["dest"].get("kind", "")) in ["town", "station"] \
			and not (str(p["dest"].get("town", "")) == here and str(p["dest"].get("planet", "")) == here_pl):
		dests.append(p["dest"])   # (your package's place, wherever it is - on this world too: always offered)
	for s in t.planet.towns:   # (the other cities of this world: a hop over the roads)
		if str(s.get("kind", "")) == "city" and str(s["name"]) != here:
			dests.append({"kind": "town", "planet": here_pl, "town": str(s["name"]), "label": "%s on %s" % [s["name"], here_pl]})
	for pl: CosmosPlanet in cosmos.planets:
		if pl == t.planet or pl.towns.is_empty():
			continue
		for s in pl.towns:
			if str(s.get("kind", "")) == "city":
				dests.append({"kind": "town", "planet": str(pl.rec.get("name", "")), "town": str(s["name"]), "label": "%s on %s" % [s["name"], pl.rec.get("name", "")]})
				break
	for st: CosmosStation in cosmos.stations:
		dests.append({"kind": "station", "id": str(st.record.get("id", "")), "label": cosmos.label_of(st)})
	var seen := {}
	var out: Array = []
	for d in dests:
		var key := str(d["label"])
		if seen.has(key) or (d["kind"] == "station" and out.filter(func(o): return o[2]["kind"] == "station").size() >= 6):
			continue   # (the stations: six at most - the towns all)
		seen[key] = true
		var node := _dest_node(d)
		if node == null:
			continue
		out.append([str(d["label"]), _fee(node.global_position.distance_to(t.global_position)), d])
	for d in systems_near():
		out.append([str(d["label"]), int(d["fee"]), d])
	return out


## The systems a ride reaches from here: the stars its hyperdrive reaches in a jump, or
## two (each with a station to set you down at) - [{kind "system", sys, via (the first
## jump's star), jumps, label, fee}], the nearest few.
func systems_near() -> Array:
	var here := str(cosmos.system_id)
	var out: Array = []
	var seen := {here: true}
	var ring: Array = [[here, ""]]
	for jumps in range(1, RIDE_JUMPS + 1):
		var next: Array = []
		for e in ring:
			for nb in Galaxy.stars_within(str(e[0]), RIDE_REACH):
				var sid := str(nb[0])
				if seen.has(sid) or not Galaxy.systems.has(sid):
					continue
				seen[sid] = true
				var via: String = sid if jumps == 1 else str(e[1])
				next.append([sid, via])
				if (Galaxy.system(sid).get("stations", []) as Array).is_empty():
					continue   # (nowhere to set you down)
				out.append({"kind": "system", "sys": sid, "via": via, "jumps": jumps, "fee": JUMP_BASE + JUMP_FEE * jumps,
					"label": "the %s system (%d jump%s)" % [Galaxy.system(sid).get("name", sid), jumps, "" if jumps == 1 else "s"]})
		ring = next
	out.sort_custom(func(a, b): return int(a["jumps"]) < int(b["jumps"]))
	return out.slice(0, 4)


func _dest_node(d: Dictionary) -> Node3D:
	if d["kind"] == "station":
		return cosmos._station_by_id(str(d["id"]))
	if d["kind"] == "system":
		return cosmos.exit_to(str(d["via"]), true)   # (where it jumps out: toward the first star)
	for pl: CosmosPlanet in cosmos.planets:
		if str(pl.rec.get("name", "")) == str(d["planet"]):
			return pl
	return null


## Where a hired ride flies (CosmosNpcShip.hire_ride's `to`) for destination `d`: {} if it's not there.
func ride_to(d: Dictionary) -> Dictionary:
	if d["kind"] == "station":
		var st := _dest_node(d)
		return {"station": st} if st else {}
	if d["kind"] == "system":
		var g := _dest_node(d)
		return {"exit": g, "sys": str(d["sys"])} if g else {}
	var dpl: CosmosPlanet = _dest_node(d)
	if dpl:
		for s in dpl.towns:
			if str(s["name"]) == str(d["town"]):
				return {"pl": dpl, "field": field_of(dpl, s)}
	return {}


func _hire(x: Node, d: Dictionary, fee: int) -> void:
	if refused_in(x.town) != "":
		cosmos.converse([[_who(x), refused_in(x.town)]], [])
		return
	if not CosmosGame.data.spend(fee):
		cosmos.converse([[_who(x), "That's %d drachmas - come back when you have it." % fee]], [])
		return
	var t: Node = x.town
	var to := ride_to(d)
	if to.is_empty():
		CosmosGame.data.add_credits(fee)
		return
	var s := CosmosNpcShip.new()
	s.setup("trader", cosmos, randi(), str(t.site.get("empire", "minoa")), "trader")   # (a small trader: its pilot's walk to its bridge a short one)
	s.label = "The local pilot's ship"
	cosmos.world.add_child(s)
	cosmos.npc_ships.append(s)
	s.hire_ride(t.planet, field_of(t.planet, t.site), to)
	s.hire["pilot"] = x   # (he walks over to it once it's down, up its ramp, to its pilot's seat - and flies you)
	s.hire["town"] = t
	_ride = s
	cosmos.note_event("ride_hired")
	cosmos.converse([[_who(x), "Done. My ship's coming down on the field - walk up the ramp when it's down; I'll take you to %s." % d["label"]]], [])


# --- The landing pads' pilots: rides off their pads ----------------------------------------

## A landing pad's ship's pilot ashore (CosmosLandingField): a ride in his own ship -
## off its pad, where you pay to go; a courier takes no passengers.
func _captain(x: Node) -> void:
	var who := str(x.get_meta("who", "The pilot"))
	var bye := ["Farewell", func(): cosmos.converse([[who, "Clear skies."]], [])]
	if x.get_meta("hired", false):
		cosmos.converse([[who, "Up the ramp after me - we're off once you're aboard and I'm at the controls."]], [])
		return
	var lf = CosmosLandingField.of(cosmos)
	if lf.record_of(x).is_empty():
		cosmos.converse([[who, "My ship's due off - another time."]], [bye])
		return
	if x.get_meta("courier", false):
		cosmos.converse([[who, "A courier's skiff, that one - room for me and the post, no more. The shuttles' pilots take passengers."]], [bye])
		return
	var choices: Array = []
	for o in ride_offers(x.town):
		var d: Dictionary = o[2]
		var fee: int = o[1]
		choices.append(["Fly me to %s - %d dr" % [o[0], fee], func(): hire_captain(x, d, fee)])
	choices.append(bye)
	cosmos.converse([[who, "%s - that's my shuttle on pad %d. A ride? This system's stations, the other worlds - and by hyperdrive to the stars near. Pay up front." % [who, int(x.get_meta("pad", 1))]]], choices)


## Pilot `x` hired: the fee taken, his ship yours to `d` - he walks back to it, you after him.
func hire_captain(x: Node, d: Dictionary, fee: int) -> bool:
	var who := str(x.get_meta("who", "The pilot"))
	if refused_in(x.town) != "":
		cosmos.converse([[who, refused_in(x.town)]], [])
		return false
	var to := ride_to(d)
	if to.is_empty():
		return false
	if not CosmosGame.data.spend(fee):
		cosmos.converse([[who, "That's %d drachmas - come back when you have it." % fee]], [])
		return false
	var s: CosmosNpcShip = CosmosLandingField.of(cosmos).hire(x, to)
	if s == null:
		CosmosGame.data.add_credits(fee)
		return false
	x.set_meta("hired", true)
	cosmos.note_event("ride_hired")
	cosmos.converse([[who, "Done - %s it is. Follow me to my ship; up the ramp after me." % d["label"]]], [])
	return true


# --- The scanner -------------------------------------------------------------------------

## Z on foot: a pulse out from you - the deposits near you, and the places further
## off (towns, caves, dungeons, pirate camps, lairs, armed foes) marked for a minute.
func scan() -> void:
	var w := cosmos.walker
	if w == null or w.deck != null or w.planet == null:
		cosmos.hud.flash("The scanner works out on a world's ground")
		return
	var pl := w.planet
	var me := w.global_position
	var until := Time.get_ticks_msec() / 1000.0 + SCAN_TIME
	scan_marks = []
	scan_pulse = 1.0
	var n_ore := 0
	if cosmos.deposits and cosmos.deposits.planet == pl:
		for k in cosmos.deposits.deps:
			var dep: Dictionary = cosmos.deposits.deps[k]
			var at: Vector3 = pl.to_global(dep["at"] as Vector3)
			if at.distance_to(me) < SCAN_ORE:
				scan_marks.append([dep["at"], pl, "%s (%d)" % [Items.info(str(dep["mineral"])).get("name", dep["mineral"]), int(dep["units"])], "ore", until])
				n_ore += 1
	var n_veins := 0
	if cosmos.veins:   # (the veins under the ground near you: their ghosts through it, and marks)
		for m in cosmos.veins.reveal(me):
			scan_marks.append([m[0], pl, m[1], "ore", until])
			n_veins += 1
	var places: Array = []
	for s in pl.towns:
		places.append([(s["dir"] as Vector3) * (pl.radius + float(s["h"])), "%s (%s)" % [s["name"], s["kind"]], "town"])
	for e in cosmos.dungeons_of(pl):
		var site: Dictionary = e[0]
		places.append([(site["dir"] as Vector3) * (pl.radius + pl.shape.height(site["dir"])), "%s (%s)" % [site.get("name", "?"), site.get("kind", "cave")], "cave"])
	var cps: Array = cosmos.camps_of(pl)
	for ci in cps.size():
		places.append([cps[ci][0], "Pirate camp", "foe"])
		if People.populated and pl.to_global(cps[ci][0] as Vector3).distance_to(me) < SCAN_FAR:   # (scanned: found - on the compass from now on)
			var PE: GDScript = load("res://scripts/sim/pirate_empire.gd")
			PE.camp(PE.key_of(str(pl.rec.get("id", "")), ci), str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))["found"] = true
	for lr in cosmos.lairs:
		if is_instance_valid(lr) and lr.global_position.distance_to(me) < SCAN_FAR:
			places.append([pl.to_local(lr.global_position), "Bio-signature", "foe"])
	for c in cosmos.creatures:
		if is_instance_valid(c) and c.get("hostile") and c.global_position.distance_to(me) < 400.0:
			places.append([pl.to_local(c.global_position), str(c.get("label")) if c.get("label") else "Creature", "foe"])
	var found := {"town": 0, "cave": 0, "foe": 0}
	for p in places:
		var at: Vector3 = pl.to_global(p[0] as Vector3)
		if at.distance_to(me) < SCAN_FAR:
			scan_marks.append([p[0], pl, p[1], p[2], until])
			found[p[2]] = int(found[p[2]]) + 1
	var n_pads := 0
	var lf = CosmosLandingField.of(cosmos)
	for s in pl.towns:   # (the towns' landing pads near you: free, or a ship on it)
		var xf := CosmosTown.frame(s, pl.radius)
		if (pl.to_global(xf.origin) as Vector3).distance_to(me) > 4000.0:
			continue
		for pd in CosmosLandingField.pads_of(s):
			var key := CosmosLandingField.key_of(pl, s, pd)
			var sl := CosmosLandingField.slot_at(key, pd, Galaxy.time, str(s.get("empire", "")))
			var used: bool = lf.live.has(key) or (sl["busy"] and Galaxy.time >= float(sl["arrive"]) and Galaxy.time < float(sl["gone"]))
			scan_marks.append([xf * (pd["at"] as Vector3), pl, "Pad %d, %s (%s)" % [int(pd["id"]), s["name"], "a ship on it" if used else "free"], "town", until])
			n_pads += 1
	cosmos.note_event("scanned")
	cosmos.hud.flash("Scan: %d deposits near, %d veins underground, %d towns, %d landing pads, %d caves and dungeons, %d foes or camps" % [n_ore, n_veins, found["town"], n_pads, found["cave"], found["foe"]], 4.0)


# --- Bounties ----------------------------------------------------------------------------

func bounties() -> Dictionary:
	return CosmosGame.extra.get("bounties", {})


func add_bounty(dr: int) -> void:
	var b := bounties()
	b["n"] = int(b.get("n", 0)) + 1
	b["dr"] = int(b.get("dr", 0)) + dr
	CosmosGame.extra["bounties"] = b
