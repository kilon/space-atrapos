extends RefCounted
## A planet's animals as populations: each kind of its fauna (CosmosFauna.design) a number living on the whole world -
## fixed by what the world can feed, kept in the save (CosmosGame.extra["eco"][planet]). The plant eaters breed toward
## what the land holds (logistic); the hunters eat them - each needs its own weight in meat every so often, so a pack
## of wolves thins the goats and a tyrannosaur takes a triceratops - and breed when fed, starve when not; a kind gone
## from the world comes back in time (a few wander in). Steady numbers, not a fixed show.
## Births as the animals' own (brood.gd): only a pair breeds - half of the grown ones female; the egg-layers' clutches
## ("e": eggs) hatch after their time, the others are born live; the young ("y", counted in "n" too) grow up over
## their time and are the hunters' easier catch (weaker, a third of a grown one's meat).
## The animals you meet are drawn from these numbers (cw_life: the more of a kind, the likelier you meet one; none left,
## none met); one killed - by you or by a hunter - is one fewer (died). Run on Galaxy.time: a visit catches up on the
## time you were away, coarsely.
## No class_name (live reload): load("res://scripts/world/life/eco.gd").

const STEP := 60.0          # s of game time a step of the numbers
const MAX_STEPS := 240      # steps at most a catch-up (longer away: bigger steps)
const MAX_AWAY := 6.0 * 3600.0   # s: away longer than this, caught up as if this long (it had settled by then)
const GROW := 1.0 / 3600.0  # /s: a plant eater's breeding at low numbers
const HUNT_GROW := 1.0 / 1800.0  # /s: a hunter's, fed well
const STARVE := 1.0 / 2400.0     # /s: a hunter's dying off, unfed
const MEAL := 1800.0        # s: a wolf eats its own weight (health) in meat about this often (bigger ones less for
                            # their weight - weight^0.75, as animals do)
const SHARE := 0.6         # of what its prey breed at best, the most the hunters after them take
const FED_LINE := 0.55      # its share of what it wants: over it, it breeds; under, it starves
const RETURN_S := 1200.0    # s a kind is gone before a few wander back in
const RETURN_N := 3.0       # ...how many (hunters: 2 - a pair)
const CAPS_V := 2.0          # (the numbers' own version, in a save: cap_of raised since)
const BROOD := "res://scripts/world/life/brood.gd"
## Kinds whose numbers are set by hand (the user's, 2026-12-16: "360 triceratops for an earth planet like this and 120 t
## rexes"): [what its world holds, where it settles]. The giants' herds hold near 360 under 120 tyrannosaurs - so a
## tyrannosaur eats rarely (MEAL_X: its meals that many times further apart - a giant gorges, then fasts for days).
const STOCK := {"triceratops": [400.0, 360.0], "trex": [120.0, 120.0]}
const MEAL_X := {"trex": 12.0}


## Is `k` a hunter (eats meat)?
static func hunter(k: Dictionary) -> bool:
	return str(k.get("temper", "")) == "predator"


## Its name in the numbers.
static func kid(k: Dictionary) -> String:
	return str(k.get("id", k.get("name", "?")))


## How many of `k` a world holds at most (its health standing for its weight: many hares, few giants).
static func cap_of(k: Dictionary) -> float:
	if STOCK.has(kid(k)):
		return float(STOCK[kid(k)][0])
	var hp := maxf(float(k.get("hp", 30.0)), 4.0)
	if hunter(k):
		if bool(k.get("monster", false)) or bool(k.get("rampage", false)):
			return clampf(roundf(80.0 / sqrt(hp)), 2.0, 5.0)
		return clampf(roundf(60.0 / sqrt(hp)), 3.0, 16.0)
	return clampf(roundf(2400.0 / sqrt(hp)), 15.0, 550.0)   # (2026-12-22: two and a half times what it was)


## A hunter's meat (health) a second: a wolf its own weight a MEAL, bigger ones less for their weight (weight^0.75, as
## animals do; 2.59 = 45^0.25 - the wolf's).
static func appetite(k: Dictionary) -> float:
	return pow(float(k.get("hp", 30.0)), 0.75) * 2.59 / MEAL / float(MEAL_X.get(kid(k), 1.0))


## How many of hunter `k` its world (its fauna `kinds`) can feed: no more than its prey can make good - SHARE of what
## they breed at their best (a logistic's: GROW x holds / 4), shared with the other hunters after them - nor than its
## own cap. So the hunt thins its prey but never eats them out.
static func room(k: Dictionary, kinds: Array) -> float:
	var y := 0.0
	for p: Dictionary in kinds:
		if not eats(k, p):
			continue
		var rivals := 0
		for o: Dictionary in kinds:
			if eats(o, p):
				rivals += 1
		y += GROW * cap_of(p) / 4.0 * float(p.get("hp", 30.0)) * SHARE / maxi(rivals, 1)
	return minf(cap_of(k), maxf(floorf(y / appetite(k)), 1.0))   # (one at least: a world's hunter never starved out of it for good)


## Does hunter `h` eat `p`? Plant eaters (no hunter eats another), not far greater than it (a great beast - a
## tyrannosaur - eats any), nothing with wings unless it flies too.
static func eats(h: Dictionary, p: Dictionary) -> bool:
	if not hunter(h) or hunter(p) or kid(h) == kid(p):
		return false
	if float(p.get("wings", 0.0)) > 0.0 and float(h.get("wings", 0.0)) <= 0.0:
		return false
	if bool(h.get("monster", false)) or bool(h.get("rampage", false)):
		return true
	return float(p.get("hp", 30.0)) <= float(h.get("hp", 30.0)) * 1.6


## The planet's key in the numbers.
static func key_of(pl: Node) -> String:
	var r: Dictionary = pl.get("rec") if pl.get("rec") is Dictionary else {}
	return str(r.get("id", r.get("name", str(pl.name))))


## The numbers of `pl` (its fauna `kinds`), caught up to now: {kind id: count (a float)}.
static func numbers(pl: Node, kinds: Array, now := -1.0) -> Dictionary:
	if now < 0.0:
		now = Galaxy.time
	var st := _state(key_of(pl), kinds, now)
	_catch_up(st, kinds, now)
	return st["n"]


## A creature of kind `k` died on `pl` (shot, or eaten): one fewer (`young`: one of its young).
static func died(pl: Node, k: Dictionary, young := false) -> void:
	var all: Dictionary = CosmosGame.extra.get("eco", {})
	var st: Variant = all.get(key_of(pl))
	if st is Dictionary:
		var n: Dictionary = st["n"]
		var id := kid(k)
		if n.has(id):
			n[id] = maxf(float(n[id]) - 1.0, 0.0)
		var y: Dictionary = st.get("y", {})
		if young and y.has(id):
			y[id] = maxf(float(y[id]) - 1.0, 0.0)


## `count` of `k` born on `pl` near you (brood.gd): as eggs (`eggs`) or live young.
static func born(pl: Node, kinds: Array, k: Dictionary, count: int, eggs: bool) -> void:
	var st := _state(key_of(pl), kinds, Galaxy.time)
	var id := kid(k)
	if eggs:
		st["e"][id] = float(st["e"].get(id, 0.0)) + count
	else:
		st["n"][id] = float(st["n"].get(id, 0.0)) + count
		st["y"][id] = float(st["y"].get(id, 0.0)) + count


## One of `k`'s eggs hatched on `pl` near you: a young one.
static func hatched(pl: Node, kinds: Array, k: Dictionary) -> void:
	var st := _state(key_of(pl), kinds, Galaxy.time)
	var id := kid(k)
	if float(st["e"].get(id, 0.0)) >= 1.0:
		st["e"][id] = float(st["e"][id]) - 1.0
	st["n"][id] = float(st["n"].get(id, 0.0)) + 1.0
	st["y"][id] = float(st["y"].get(id, 0.0)) + 1.0


## How much room `k`'s world has for young now (0 full .. 1 empty) - a mother's chance to breed.
static func room_to_breed(pl: Node, kinds: Array, k: Dictionary) -> float:
	var st := _state(key_of(pl), kinds, Galaxy.time)
	_catch_up(st, kinds, Galaxy.time)
	var id := kid(k)
	var cap := room(k, kinds) if hunter(k) else cap_of(k)
	return clampf(1.0 - (float(st["n"].get(id, 0.0)) + float(st["e"].get(id, 0.0))) / maxf(cap, 1.0), 0.0, 1.0)


## How many young of `k` its world has room for.
static func room_for(pl: Node, kinds: Array, k: Dictionary) -> int:
	var st := _state(key_of(pl), kinds, Galaxy.time)
	var id := kid(k)
	var cap := room(k, kinds) if hunter(k) else cap_of(k)
	return maxi(int(floorf(cap - float(st["n"].get(id, 0.0)) - float(st["e"].get(id, 0.0)))), 0)


## The share of `k` on `pl` that are young (0 .. 1) - and how far grown, on average, they'd be met.
static func young_share(pl: Node, kinds: Array, k: Dictionary) -> float:
	var st := _state(key_of(pl), kinds, Galaxy.time)
	var id := kid(k)
	return clampf(float(st["y"].get(id, 0.0)) / maxf(float(st["n"].get(id, 0.0)), 1.0), 0.0, 1.0)


## The kind to meet next on `pl` (its `kinds`): one with some left over those already about (`about`: {kind id: count}),
## the likelier the more there are of it - {} none.
static func pick(pl: Node, kinds: Array, about: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var n := numbers(pl, kinds)
	var ws: Array = []
	var tot := 0.0
	for k: Dictionary in kinds:
		var free := floorf(float(n.get(kid(k), 0.0))) - float(about.get(kid(k), 0))
		var w := sqrt(free) if free >= 1.0 else 0.0   # (the many - the hares - not everywhere: the rare still met)
		ws.append(w)
		tot += w
	if tot <= 0.0:
		return {}
	var r := rng.randf() * tot
	for i in kinds.size():
		r -= float(ws[i])
		if r <= 0.0 and float(ws[i]) > 0.0:
			return kinds[i]
	return {}


## How many more of `k` can be about now (its number over those already about).
static func left(pl: Node, kinds: Array, k: Dictionary, about: Dictionary) -> int:
	var n := numbers(pl, kinds)
	return maxi(int(floorf(float(n.get(kid(k), 0.0)))) - int(about.get(kid(k), 0)), 0)


static func _state(key: String, kinds: Array, now: float) -> Dictionary:
	if not CosmosGame.extra.has("eco") or not (CosmosGame.extra["eco"] is Dictionary):
		CosmosGame.extra["eco"] = {}
	var all: Dictionary = CosmosGame.extra["eco"]
	var st: Variant = all.get(key)
	if not (st is Dictionary) or not (st.get("n") is Dictionary):
		st = {"t": now, "n": {}, "gone": {}}
		all[key] = st
	var n: Dictionary = st["n"]
	for part in ["gone", "y", "e", "set"]:   # (eggs and young: a save from before them - none yet)
		if not (st.get(part) is Dictionary):
			st[part] = {}
	for k: Dictionary in kinds:   # (a kind new to it - a world seen first, a kind added since: settled numbers, a share young)
		var id := kid(k)
		var stock: Array = STOCK.get(id, [])
		if not n.has(id) or (not stock.is_empty() and float(st["set"].get(id, -1.0)) != float(stock[0])):
			if not stock.is_empty():   # (set by hand - or set anew: where it settles, at once)
				n[id] = minf(float(stock[1]), room(k, kinds)) if hunter(k) else float(stock[1])
				st["set"][id] = float(stock[0])
			else:
				n[id] = room(k, kinds) * 0.6 if hunter(k) else cap_of(k) * 0.7
			st["y"][id] = floorf(float(n[id]) * 0.2)
		elif float(st.get("v", 1.0)) < CAPS_V and stock.is_empty() and not hunter(k):   # (a save from when worlds held fewer: as many more at once)
			n[id] = minf(float(n[id]) * 2.5, cap_of(k))
	st["v"] = CAPS_V
	return st


static func _catch_up(st: Dictionary, kinds: Array, now: float) -> void:
	var dt := now - float(st.get("t", now))
	if dt < STEP:
		if dt < 0.0:
			st["t"] = now   # (a clock set back - a save loaded: from here)
		return
	var span := minf(dt, MAX_AWAY)
	var steps := mini(int(span / STEP), MAX_STEPS)
	var h := span / steps
	for s in steps:
		step(st, kinds, h)
	st["t"] = now


## One step of `h` s: births, the hunt, hunger, the ones that come back.
static func step(st: Dictionary, kinds: Array, h: float) -> void:
	var B: GDScript = load(BROOD)
	var n: Dictionary = st["n"]
	var gone: Dictionary = st["gone"]
	for part in ["y", "e"]:
		if not (st.get(part) is Dictionary):
			st[part] = {}
	var yg: Dictionary = st["y"]
	var eg: Dictionary = st["e"]
	var eaten := {}
	var eaten_y := {}
	for k: Dictionary in kinds:
		if not hunter(k):
			continue
		var c := float(n.get(kid(k), 0.0))
		if c <= 0.0:
			continue
		# (what it wants: its weight in meat a MEAL; what it gets: the more prey about, the more it catches - fewer
		# when they're few, they hide better; the young the easier caught, a third of the meat)
		var want := c * appetite(k) * h
		var prey: Array = []
		var bio := 0.0
		for p: Dictionary in kinds:
			if eats(k, p):
				var pn := float(n.get(kid(p), 0.0))
				var yf := clampf(float(yg.get(kid(p), 0.0)) / maxf(pn, 1e-6), 0.0, 1.0)
				var catch := pn / (pn + cap_of(p) * 0.3)
				var b := pn * float(p.get("hp", 30.0)) * (1.0 - 0.67 * yf) * catch
				prey.append([p, b, yf])
				bio += b
		var got := 0.0
		if bio > 0.0:
			for e: Array in prey:
				var p: Dictionary = e[0]
				var yf: float = e[2]
				var each := float(p.get("hp", 30.0)) * (1.0 - 0.67 * yf)   # (a kill's meat: young in it as they're caught)
				var meat := want * float(e[1]) / bio
				var kills := minf(meat / maxf(each, 1e-6), float(n.get(kid(p), 0.0)) * 0.5)
				eaten[kid(p)] = float(eaten.get(kid(p), 0.0)) + kills
				eaten_y[kid(p)] = float(eaten_y.get(kid(p), 0.0)) + kills * minf(yf * 2.0, 1.0)   # (the young twice as often)
				got += kills * each
		var fed := clampf(got / maxf(want, 1e-6), 0.0, 1.0)
		var cap := room(k, kinds)
		if fed >= FED_LINE:   # (fed: its pairs breed)
			_breed(B, k, n, yg, eg, HUNT_GROW * 2.0 * (fed - FED_LINE) / (1.0 - FED_LINE), cap, h)
		else:   # (unfed: they starve, the young first)
			var die := STARVE * c * (FED_LINE - fed) / FED_LINE * h
			n[kid(k)] = maxf(c - die, 0.0)
			yg[kid(k)] = maxf(float(yg.get(kid(k), 0.0)) - die * 0.7, 0.0)
	for k: Dictionary in kinds:
		if hunter(k):
			continue
		var id := kid(k)
		n[id] = maxf(float(n.get(id, 0.0)) - float(eaten.get(id, 0.0)), 0.0)
		yg[id] = maxf(float(yg.get(id, 0.0)) - float(eaten_y.get(id, 0.0)), 0.0)
		_breed(B, k, n, yg, eg, GROW * 2.0, cap_of(k), h)
	for k: Dictionary in kinds:   # (eggs hatch, the young grow up)
		var id := kid(k)
		var cap := room(k, kinds) if hunter(k) else cap_of(k)
		var e := float(eg.get(id, 0.0))
		if e > 0.0:
			var he := minf(e, e * h / B.hatch_s(k) + (e if e < 0.05 else 0.0))
			eg[id] = e - he
			var into := minf(he, maxf(cap - float(n.get(id, 0.0)), 0.0))   # (no room: the rest don't make it)
			n[id] = float(n.get(id, 0.0)) + into
			yg[id] = float(yg.get(id, 0.0)) + into
		var y := minf(float(yg.get(id, 0.0)), float(n.get(id, 0.0)))
		yg[id] = maxf(y - y * h / B.grow_s(k), 0.0)
	for k: Dictionary in kinds:   # (gone from the world: after a while a few wander back in)
		var id := kid(k)
		if float(n.get(id, 0.0)) < 1.0:
			var g := float(gone.get(id, 0.0)) + h
			if g >= RETURN_S:
				n[id] = float(n.get(id, 0.0)) + (2.0 if hunter(k) else RETURN_N)
				g = 0.0
			gone[id] = g
		elif gone.has(id):
			gone.erase(id)


## Births of `k` over `h` s: its grown females (half the grown) each at `rate`, slowing as its world fills (the young
## and the eggs counted) - none without a pair; eggs (an egg-layer) or the young straight into its numbers.
static func _breed(B: GDScript, k: Dictionary, n: Dictionary, yg: Dictionary, eg: Dictionary, rate: float, cap: float, h: float) -> void:
	var id := kid(k)
	var c := float(n.get(id, 0.0))
	var grown := c - float(yg.get(id, 0.0))
	if grown < 2.0 or cap <= 0.0:
		return   # (no pair, no young)
	var e := float(eg.get(id, 0.0))
	var births := maxf(rate * grown * 0.5 * (1.0 - (c + e) / cap), 0.0) * h
	if B.lays_eggs(k):
		eg[id] = e + births
	else:
		var into := minf(births, maxf(cap - c, 0.0))
		n[id] = c + into
		yg[id] = float(yg.get(id, 0.0)) + into
