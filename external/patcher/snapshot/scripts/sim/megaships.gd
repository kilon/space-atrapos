extends RefCounted
## The empires' megaships (the rules, no visuals): a city that flies - a station in every way (its record in
## Galaxy.stations: a market, a shipyard, its people, its stock) - one to each empire's system with two worlds or
## more, sailing round them with its escorts: over each world a while (its first town's sky, or a gas giant's
## cloud tops), then on to the next. Where it is is a function of the galaxy's time (`leg`: nothing saved - load a
## game and it's where it would have been). The 3D world flies it (scripts/world/space/mega_fleet.gd).
## A script of its own, no class name: loaded by path.

const HOLD := 120.0            # s over a world (a short call: it spends most of its time under way, round the whole system)
const TRAVEL := 360.0          # s between two
const LEG := HOLD + TRAVEL
## Each empire's ships' names (not the story's people, nor its stations', towns' or ships' classes').
const NAMES := {
	"athens": ["Paralos", "Salaminia", "Parthenos", "Nike Apteros", "Pnyx", "Eleutheria"],
	"sparta": ["Leonidas", "Thermopylai", "Lakedaimon", "Taygetos", "Eurotas", "Agesilaos"],
	"minoa": ["Potnia", "Thalassa", "Kefti", "Kamares", "Labrys", "Kourotrophos"],
	"mycenae": ["Argolis", "Tiryns", "Atreia", "Lion Throne", "Gorgon", "Perseia"],
	"ionia": ["Panionion", "Ephesia", "Samia", "Chia", "Maiandros", "Mykale"],
	"cyclades": ["Delia", "Naxia", "Paria", "Melia", "Thera", "Keos"],
}
const ECONOMY := {"sparta": "military", "mycenae": "military"}   # (the rest: a trade hub - a city's markets)
static var _routes := {}       # (route's: by system)


## System `sid`'s megaship's record (Galaxy.stations: made the first time it's asked for), or {} where none sails:
## not an empire's, or fewer than two worlds to sail between.
static func record(sid: String) -> Dictionary:
	var sys: Dictionary = Galaxy.systems.get(sid, {})
	if sys.is_empty():
		return {}
	var emp := str(sys.get("owner", ""))
	if not emp in Galaxy.MAJOR or Galaxy.system_planets(sid).size() < 2:
		return {}
	var id := sid + ":mega"
	if Galaxy.stations.has(id):
		var st: Dictionary = Galaxy.stations[id]
		st["empire"] = emp   # (a conquered system: its new masters' ship sails there now)
		if not str(st.get("name", "")) in NAMES[emp]:   # (... under one of their names)
			st["name"] = str(NAMES[emp][absi(hash(sid)) % NAMES[emp].size()])
		return st
	var names: Array = NAMES[emp]
	var econ: String = ECONOMY.get(emp, "trade_hub")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var st := {"id": id, "system": sid, "name": str(names[absi(hash(sid)) % names.size()]), "economy": econ,
		"pos": Vector2.ZERO, "stock": {}, "last": {}, "impact": {}, "empire": emp, "health": 100.0, "mega": true}
	var e: Dictionary = Galaxy.ECONOMIES[econ]
	for c in Galaxy.BASE_COMMODITIES:
		var base := 160.0 if e["produce"].has(c) else (25.0 if e["consume"].has(c) else 100.0)
		st["stock"][c] = base * rng.randf_range(0.7, 1.3) if c != "alien_alloy" else 2.0
	Galaxy.stations[id] = st   # (not among its system's stations: the 3D world builds those where they stand - this one sails)
	if not Galaxy._econ_goods.is_empty():
		Galaxy._stock_goods(st)
	return st


## The worlds it sails between, in its order (their record ids: the system's planets and moons, shuffled by its id).
static func route(sid: String) -> Array:
	var own: Array = Galaxy.systems.get(sid, {}).get("planets", [])   # (the home system's: fixed - HOME_ORBITS)
	var key := sid if own.is_empty() else "%s:%s:%d" % [sid, str(own[0].get("id", "")), own.size()]   # (another galaxy: another key)
	if _routes.has(key):   # (asked every frame: worked out once)
		return _routes[key]
	var ids: Array = []
	for r: Dictionary in Galaxy.system_planets(sid):
		ids.append(str(r["id"]))
	ids.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sid + ":route")
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x = ids[i]
		ids[i] = ids[j]
		ids[j] = x
	if _routes.size() > 64:
		_routes.clear()
	_routes[key] = ids
	return ids


## Where it is on its way at time `t`: {from, to (world ids), hold (true: over `from`), k (0..1 of the hold or the
## travel), n (its leg's number - which town it hangs over)}.
static func leg(sid: String, t: float) -> Dictionary:
	var ids := route(sid)
	if ids.size() < 2:
		return {}
	var at := t + float(absi(hash(sid)) % 10000)   # (each system's its own phase)
	var n := int(floor(at / LEG))
	var u := fposmod(at, LEG)
	var a: String = ids[posmod(n, ids.size())]
	var b: String = ids[posmod(n + 1, ids.size())]
	if u < HOLD:
		return {"from": a, "to": b, "hold": true, "k": u / HOLD, "n": n}
	return {"from": a, "to": b, "hold": false, "k": (u - HOLD) / TRAVEL, "n": n}
