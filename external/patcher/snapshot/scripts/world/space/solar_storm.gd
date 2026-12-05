class_name SolarStorm
extends RefCounted
## A star's storms: now and then it flares, and a storm of charged particles
## sweeps its system - quiet most of the time, then a warning (the flare seen,
## its particles on their way), the storm itself, its fading. A pure function of
## the system's seed and the galaxy's clock (Galaxy.time): the same storm at the
## same time for anyone, after a save too - nothing of it is saved. A world's air
## stops it; on a world without air it reaches the ground on the sunlit side
## (PlanetWeather.at: "solar", the radioactivity climbing), and burns whoever
## stands in it unsheltered (CosmosStorms: aboard, indoors, under the ground or on
## the night side you're safe).

const WARN_S := 60.0            # s of warning before it arrives
const RISE_S := 20.0            # s it takes to build
const FADE_S := 45.0            # s it takes to die away
const PERIOD := [1000.0, 1700.0]   # s: a star's rhythm - one chance of a flare in each
const LAST := [80.0, 150.0]     # s a storm lasts at its strength
## How likely a star is to flare in one of its periods, by its kind (the small cool ones and the dead ones: restless).
const ODDS := {"yellow": 0.55, "orange": 0.6, "white": 0.65, "blue": 0.7, "red": 0.8, "brown": 0.85, "pulsar": 0.95, "magnetar": 0.95}
const RAD_K := 400.0            # x the radioactivity on the open ground at its height (an airless moon: 30 µSv/h -> ~17 mSv/h)
const FOOT_DPS := 5.0           # health a second on foot in the open at its height (the shield first)
const SHIP_DPS := 2.5           # ... off a ship flying in it (its shields, then its hull)
const SPACE_REACH := 16.0       # star radii: in open space the storm burns within this of the star, strongest near it
const PHASES := ["quiet", "warning", "storm", "fade"]

## (Tests, pictures: a state put in place of the clock's - {} none. As `at` returns.)
static var forced := {}


## A number 0..1 from whole numbers: the same on every machine, every run.
static func h01(a: int, b := 0, c := 0, d := 0) -> float:
	var x := (a * 0x27d4eb2d + b * 0x165667b1 + c * 0x9e3779b1 + d * 0x85ebca6b + 0x1b873593) & 0xFFFFFFFF
	x = ((x ^ (x >> 15)) * 0x2c1b3c6d) & 0xFFFFFFFF
	x = ((x ^ (x >> 12)) * 0x297a2d39) & 0xFFFFFFFF
	x = x ^ (x >> 15)
	return float(x & 0xFFFFFF) / 16777216.0


## A system's seed (its id's letters: the same in every game).
static func seed_of(system_id: String) -> int:
	var s := 7
	for i in system_id.length():
		s = (s * 31 + system_id.unicode_at(i)) & 0x7FFFFFFF
	return s


## The star's kind in system `system_id` (Galaxy.STARS' key).
static func star_of(system_id: String) -> String:
	return str(Galaxy.system(system_id).get("star", "yellow")) if Galaxy.systems.has(system_id) else "yellow"


## The star's weather at time `t` (system seed `seed`, its star's kind):
## {phase (PHASES), k 0..1 (the storm's strength), eta (s till it arrives - in the warning; else -1),
## left (s of it left - the storm and its fading; else 0)}.
static func at(seed: int, t: float, star := "yellow") -> Dictionary:
	if not forced.is_empty():
		return forced
	var period := lerpf(PERIOD[0], PERIOD[1], h01(seed, 11))
	var ft := t / period + h01(seed, 12)
	var c := int(floorf(ft))
	var tau := (ft - floorf(ft)) * period
	var quiet := {"phase": "quiet", "k": 0.0, "eta": -1.0, "left": 0.0}
	if h01(seed, c, 13) >= float(ODDS.get(star, 0.6)):
		return quiet
	var last := lerpf(LAST[0], LAST[1], h01(seed, c, 14))
	var start := period * (0.2 + 0.5 * h01(seed, c, 15))   # (the storm's first second in its period: the warning before it, the fading after it inside the period too)
	var x := tau - start
	if x < -WARN_S or x >= last + FADE_S:
		return quiet
	if x < 0.0:
		return {"phase": "warning", "k": 0.0, "eta": -x, "left": 0.0}
	if x < last:
		var gust := 0.85 + 0.15 * sin(x * 0.37 + h01(seed, c, 16) * TAU)   # (it comes in waves)
		return {"phase": "storm", "k": smoothstep(0.0, RISE_S, x) * gust, "eta": -1.0, "left": last - x + FADE_S}
	var f := 1.0 - (x - last) / FADE_S
	return {"phase": "fade", "k": f * f * 0.85, "eta": -1.0, "left": last + FADE_S - x}


## The next time from `t0` (within `span` s) the star's weather is in `phase` - -1: none. (Tests, pictures.)
static func next(seed: int, t0: float, phase := "storm", star := "yellow", span := 20000.0) -> float:
	var t := t0
	while t < t0 + span:
		if str(at(seed, t, star)["phase"]) == phase:
			return t
		t += 5.0
	return -1.0


## How much of a storm of strength `k` reaches the ground at `d` (unit) of a world without air, the star
## towards `sun`: all of it by day, none of it on the night side - the world itself in the way.
static func exposure(k: float, d: Vector3, sun: Vector3) -> float:
	return k * smoothstep(-0.02, 0.2, d.dot(sun))


## The share of the storm's burn your gear takes off (its summed effects - Gear.loadout_effects, or a
## ship's modules'): radiation shielding and energy resistance, up to Gear.RESIST_CAP.
static func protection(effects: Dictionary) -> float:
	return clampf(float(effects.get("resist_radiation", 0.0)) + float(effects.get("resist_energy", 0.0)), 0.0, Gear.RESIST_CAP)


## The storm's strength in open space at `dist` from a star of radius `star_r`: strongest near it, none past SPACE_REACH radii.
static func in_space(k: float, dist: float, star_r: float) -> float:
	return k * clampf(1.0 - (dist - star_r) / (star_r * SPACE_REACH), 0.0, 1.0)
