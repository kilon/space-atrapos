extends RefCounted
## The air of a world, by its kind (PlanetGen's templates) and a little by its own seed: its pressure at the ground (atm),
## what it's made of (percent) and what it is to breathe. Shown on the HUD's weather panel; nothing else reads it (the
## automaton doesn't breathe). No class_name: loaded by path.

## kind: [atm, O2, CO2 (the rest N2, but for `other`), other %, word]
const KINDS := {
	"ocean": [1.02, 21.0, 0.1, 0.9, "BREATHABLE"],
	"alien": [0.84, 19.2, 1.1, 1.4, "BREATHABLE"],
	"glacier": [0.74, 20.4, 0.2, 0.8, "BREATHABLE"],
	"inferno": [1.62, 5.8, 23.5, 7.0, "TOXIC"],
	"barren": [0.16, 1.4, 61.0, 3.0, "THIN AIR"],
}


## A gas giant's, `depth` m under its cloud tops (GasGiants' pressure): {atm, h2, he, ch4, word}.
static func of_giant(rec: Dictionary, depth: float, radius: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("air:%s:%s" % [rec.get("id", ""), rec.get("seed", 0)])
	var he := rng.randf_range(9.0, 17.0)
	var ch4 := rng.randf_range(0.2, 2.2)
	return {"atm": GasGiants.pressure(radius, depth) * 0.987, "he": he, "ch4": ch4, "h2": 100.0 - he - ch4, "word": "TOXIC"}


## {atm, o2, n2, co2, word} of the world `rec` (Galaxy's), `alt` m up on a world of `radius` m.
static func of(rec: Dictionary, alt := 0.0, radius := 1000.0) -> Dictionary:
	var k: Array = KINDS.get(str(rec.get("template", rec.get("type", ""))), KINDS["alien"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("air:%s:%s" % [rec.get("id", ""), rec.get("seed", 0)])
	var atm: float = k[0] * rng.randf_range(0.93, 1.07) * exp(-maxf(alt, 0.0) / maxf(radius * 0.12, 1.0))
	var o2: float = k[1] * rng.randf_range(0.97, 1.03)
	var co2: float = k[2] * rng.randf_range(0.8, 1.2)
	return {"atm": atm, "o2": o2, "co2": co2, "n2": maxf(100.0 - o2 - co2 - float(k[3]), 0.0), "word": str(k[4])}
