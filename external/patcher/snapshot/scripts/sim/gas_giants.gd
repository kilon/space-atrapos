class_name GasGiants
extends RefCounted
## The gas giants' rules (no visuals): a gas giant has no ground - a ship dives into its air. Everything is
## measured from its cloud tops (its radius) down: the DEPTH, in metres, and in shares of the radius (`k`) -
## a bigger giant's layers are thicker.
##   - the cloud tops' deck (0 .. DECK), then the clear layer between it and the cloud sea (to SAFE): the safe
##     layer - no pressure damage: the floating bases hang in it (BASE_DEPTH), the sky whales live in it;
##   - below SAFE the pressure crushes: damage a second growing smoothly from nothing (crush_dps) - shields
##     first, then the hull; a stronger ship (rating: its hull and shields against the first ship's) is rated
##     deeper;
##   - no floor: the depth goes on to the middle - nothing gets there.
## Its floating bases (bases_of: which giants of a system carry them, where on each, their names - from the
## galaxy's data alone: Galaxy makes each a station of the system, economy "refinery") and its whales' pods
## (pods_of, whale_at: where each whale is at a galaxy time - a pure function, nothing saved).

const SIZE_TO_R := 4.0        # a world's size (the 2D map's px) -> its radius (m): PlanetShape's
const DECK := 0.03            # x radius: the cloud tops' deck is this thick
const SAFE := 0.16            # x radius: the safe layer's floor (the cloud sea) - below it the pressure crushes
const SEA := 0.24             # x radius: the cloud sea's underside - below it the deep
const BASE_DEPTH := 0.085     # x radius: the floating bases' decks
const NPC_DEPTH := 0.11       # x radius: other ships never go deeper (CosmosGame's bump_npc)
const WHALE_DEPTH := Vector2(0.05, 0.135)   # x radius: the whales swim between these
const HAZE := 0.03            # x radius: the haze over the cloud tops (the volume's shell)
const CRUSH_SCALE := 0.07     # x radius: how fast the crushing grows past the safe depth (an e-fold of it)
const CRUSH_DPS := 6.0        # damage a second where the law's curve bends (see crush_dps)
const CRITICAL_DPS := 20.0    # a second: from here the alarm's critical
const P_TOP := 0.5            # bar at the cloud tops
const P_SAFE := 3.0           # bar at the safe layer's floor
const FIRST_SHIP := 320.0     # the first ship's hull + shields (CosmosShip.MAX_HULL + MAX_SHIELD): rating 1
const RATING_MAX := 1.6       # the strongest ship's safe depth: x the first ship's
const BASES_MAX := 3          # floating bases in one system, at most
const BIG := 1350.0           # a giant this size (the 2D map's px) or more carries two
const POD_NAMES := ["Nephelai", "Aitherios", "Okeanid", "Thalassic", "Kyanos", "Halcyon", "Zephyrid", "Pelagic"]
## The whales' kinds (SkyWhaleLook's species): [name, length (m) low, high].
const SPECIES := [["Cloud leviathan", 240.0, 400.0], ["Lantern whale", 140.0, 240.0], ["Veil drifter", 100.0, 170.0]]


## Whether planet record `rec` is a gas giant.
static func is_gas(rec: Dictionary) -> bool:
	return str(rec.get("type", "")) == "gas_giant" or str(rec.get("template", "")) in ["ringed_giant", "storm_giant"]


## A gas giant's radius - its cloud tops (m).
static func radius_of(rec: Dictionary) -> float:
	return float(rec.get("size", 500.0)) * SIZE_TO_R


## How much deeper than the first ship a ship of this hull and these shields is rated (1 .. RATING_MAX).
static func rating(max_hull: float, max_shield: float) -> float:
	return clampf(0.75 + 0.25 * (max_hull + max_shield) / FIRST_SHIP, 1.0, RATING_MAX)


## The depth (m below the cloud tops) down to which a ship of `rate` takes no damage.
static func safe_depth(radius: float, rate := 1.0) -> float:
	return radius * SAFE * rate


## The pressure (bar) `depth` m below the cloud tops (above them: thinning out).
static func pressure(radius: float, depth: float) -> float:
	return P_TOP * pow(P_SAFE / P_TOP, depth / (radius * SAFE))


## The crushing's damage a second at `depth` for a ship of `rate`: nothing down to its safe depth, then
## CRUSH_DPS x (e^x - 1 - x), x the depth past it in CRUSH_SCALE x radius - smooth from zero (x^2 / 2 at
## first), ever steeper: 0.9 a second half a scale down, 4 at one, 26 at two, 97 at three.
static func crush_dps(radius: float, depth: float, rate := 1.0) -> float:
	var x := (depth - safe_depth(radius, rate)) / (radius * CRUSH_SCALE)
	if x <= 0.0:
		return 0.0
	x = minf(x, 12.0)
	return CRUSH_DPS * (exp(x) - 1.0 - x)


## The depth at which a ship of `rate` takes `dps` a second (the HUD's marks: where it turns critical).
static func depth_of_dps(radius: float, dps: float, rate := 1.0) -> float:
	var lo := 0.0
	var hi := 12.0
	for i in 30:
		var mid := (lo + hi) * 0.5
		if CRUSH_DPS * (exp(mid) - 1.0 - mid) < dps:
			lo = mid
		else:
			hi = mid
	return safe_depth(radius, rate) + hi * radius * CRUSH_SCALE


## How it stands at `depth`: "above" (over the clouds), "safe", "strain" (damage), "critical".
static func state(radius: float, depth: float, rate := 1.0) -> String:
	if depth < 0.0:
		return "above"
	var d := crush_dps(radius, depth, rate)
	return "safe" if d <= 0.0 else ("critical" if d >= CRITICAL_DPS else "strain")


# --- The floating bases ---------------------------------------------------------------------

## The gas giants among planet records `recs` that carry floating bases in a system owned by `owner`, and
## where: [{planet, name, dir (planet-local, unit: the spot it hangs over), yaw, k (its depth x radius), n (its
## number in the system)}] - the same every time (the records' own seeds); none in an ownerless system.
static func bases_of(owner: String, recs: Array) -> Array:
	var out: Array = []
	if owner == "":
		return out
	for r: Dictionary in recs:
		if not is_gas(r) or str(r.get("moon_of", "")) != "":
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("gasbase:" + str(r.get("id", "")) + ":" + str(r.get("seed", 0)))
		var n := 2 if float(r.get("size", 0.0)) >= BIG else 1
		var lon := rng.randf() * TAU
		for i in n:
			if out.size() >= BASES_MAX:
				return out
			var lat := rng.randf_range(-0.3, 0.3)
			var a := lon + PI * i + rng.randf_range(-0.4, 0.4)   # (a second one: the far side)
			var label := "%s %s" % [str(r.get("name", "Giant")), base_title(owner, i)]
			out.append({"planet": str(r.get("id", "")), "name": label, "dir": Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat)),
				"yaw": rng.randf() * TAU, "k": BASE_DEPTH, "n": out.size()})
	return out


## What an empire calls its floating bases (the first on a giant, the second).
static func base_title(owner: String, i: int) -> String:
	var names: Array = {"athens": ["Nephele Stoa", "Aither Emporion"], "sparta": ["Storm Bastion", "Cloud Arsenal"],
		"minoa": ["Sky Harbour", "Cloud Palace"], "mycenae": ["Cloud Citadel", "Storm Forge"],
		"ionia": ["Aither Garden", "Cloud Observatory"], "cyclades": ["Wind Sanctuary", "Sky Beacon"],
		"pirates": ["Storm Den", "Cloud Wreckyard"]}.get(owner, ["Aerostat", "Cloud Refinery"])
	return str(names[i % names.size()])


## Where a floating base hangs in its giant's own frame (m from its middle).
static func base_local(radius: float, dir: Vector3, k: float) -> Vector3:
	return dir.normalized() * radius * (1.0 - k)


## A base's frame on its giant (planet-local): its up along `dir`, turned `yaw` about it.
static func base_basis(dir: Vector3, yaw: float) -> Basis:
	var u := dir.normalized()
	var x := u.cross(Vector3.UP if absf(u.y) < 0.95 else Vector3.RIGHT).normalized()
	return Basis(x, u, x.cross(u)) * Basis(Vector3.UP, yaw)


# --- The sky whales ------------------------------------------------------------------------

## A gas giant's pods of sky whales: [{id, species, n, bull (the pod's first is a bull), axis (the pod circles
## the giant round it), a0 (where on that circle at time 0), speed (m/s), k (its middle depth x radius), dk,
## seed}] - from its record's seed alone.
static func pods_of(rec: Dictionary) -> Array:
	var out: Array = []
	if not is_gas(rec):
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("whales:" + str(rec.get("id", "")) + ":" + str(rec.get("seed", 0)))
	var n := rng.randi_range(4, 6)
	for i in n:
		# (each pod on its own great circle, tilted a little off the equator - spread round the giant)
		var tilt := rng.randf_range(-0.5, 0.5)
		var turn := rng.randf() * TAU
		var axis := Vector3.UP.rotated(Vector3.RIGHT, tilt).rotated(Vector3.UP, turn).normalized()
		var sp := rng.randi() % SPECIES.size()
		out.append({"id": "%s:pod%d" % [str(rec.get("id", "")), i], "species": sp, "n": rng.randi_range(2, 5) if sp > 0 else rng.randi_range(2, 3),
			"axis": axis, "a0": TAU * i / n + rng.randf_range(-0.3, 0.3), "speed": rng.randf_range(9.0, 15.0) * (1.0 if rng.randf() < 0.5 else -1.0),
			"k": rng.randf_range(WHALE_DEPTH.x + 0.02, WHALE_DEPTH.y - 0.02), "dk": rng.randf_range(0.012, 0.02),
			"seed": rng.randi(), "name": POD_NAMES[(i + absi(int(rec.get("seed", 0)))) % POD_NAMES.size()]})
	return out


## A whale's length (m): pod `pod`'s whale `i` (the bull the longest of its kind, calves smaller).
static func whale_length(pod: Dictionary, i: int) -> float:
	var s: Array = SPECIES[int(pod["species"])]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([pod["seed"], i, "len"])
	if i == 0:
		return lerpf(float(s[1]), float(s[2]), rng.randf_range(0.8, 1.0))
	return lerpf(float(s[1]), float(s[2]), rng.randf_range(0.0, 0.6))


## Where pod `pod`'s whale `i` swims at galaxy time `t`, in its giant's own frame (m from its middle; `radius`
## the giant's): round the giant on the pod's circle, slowly; each whale off the pod's middle, weaving, rising
## and diving through the clear layer (never out of it: WHALE_DEPTH).
static func whale_at(radius: float, pod: Dictionary, i: int, t: float) -> Vector3:
	var axis: Vector3 = pod["axis"]
	var seed := float(int(pod["seed"]) % 1000)
	var ph := seed * 0.37 + i * 2.1
	var rr := radius * (1.0 - float(pod["k"]))
	var ang := float(pod["a0"]) + t * float(pod["speed"]) / rr
	# (its own place in the pod: behind and beside its leader, a slow weave)
	var back := i * 0.85 * 260.0 / rr * signf(float(pod["speed"]))
	var side := (((i * 7) % 5) - 2.0) * 180.0 + sin(t * 0.021 + ph) * 120.0
	var k := float(pod["k"]) + float(pod["dk"]) * sin(t * 0.017 + ph * 1.3) + 0.006 * sin(t * 0.043 + ph)
	k = clampf(k, WHALE_DEPTH.x, WHALE_DEPTH.y)
	var ref := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var d := ref.rotated(axis, ang - back)
	d = (d + axis * (side / rr)).normalized()
	return d * radius * (1.0 - k)
