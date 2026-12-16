extends RefCounted
## The pirates' shock grenade as ECurve objects (design §3.2's look contract): `build(seed, params) -> {"model": ECM,
## "size"}`. A palm-sized gunmetal can, turned (one revolve - every face a quad): hazard bands top and bottom, a glowing
## blue core band in a groove round its waist (the charge), a red arming stud on the cap and three electrode prongs
## splayed out of it - what throws the field when it goes off. Its origin at the base's centre, Y up, metres.
## Drawn with the pirates' palette (palette_mat("pirates", "hull") - pirate.steel / .hazard / .core / .lamp). The game's
## side (flight, fuse, blast, field): scripts/world/life/shock_grenade.gd. No class_name: loaded by path.

const K := preload("res://scripts/world/ecurve/ec_kit.gd")

const R := 0.046        # the can's radius
const H := 0.108        # its height (to the cap's centre)
const PRONG := 0.034    # the electrodes' reach above the cap
const LAYERS := [["body", "Shock grenade"]]

const STEEL := "pirate.steel"
const HAZARD := "pirate.hazard"
const CORE := "pirate.core"
const LAMP := "pirate.lamp"


static func build(_seed: int, params := {}) -> Dictionary:
	var k := float(params.get("scale", 1.0))
	var M := K.start("shock_grenade", LAYERS)
	# the can: base pole, a rounded heel, the lower hazard band, a groove with the core band, the upper hazard band, the cap
	var prof := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(R * 0.70, 0.003, 0.0),
		Vector3(R * 0.96, 0.016, 0.0),
		Vector3(R, 0.030, 0.0),            # (heel .. here: hazard)
		Vector3(R, 0.036, 0.0),
		Vector3(R * 0.87, 0.040, 0.0),
		Vector3(R * 0.87, 0.070, 0.0),     # (the groove: the core)
		Vector3(R, 0.074, 0.0),
		Vector3(R, 0.084, 0.0),            # (hazard)
		Vector3(R * 0.82, 0.098, 0.0),
		Vector3(R * 0.42, 0.106, 0.0),
		Vector3(0.0, H, 0.0)])
	for i in prof.size():
		prof[i] *= k
	var band_mat := [0, 1, 0, 0, 2, 0, 1, 0, 0]   # (the bands between the profile's points, the poles dropped)
	K.revolve("can", prof, Vector3.UP, 16, {"mats": PackedStringArray([STEEL, HAZARD, CORE]), "level": 2,
		"slot_of": func(i: int, _j: int) -> int: return int(band_mat[clampi(i, 0, band_mat.size() - 1)])})
	# the arming stud
	K.tube("stud", Vector3(0, H - 0.004, 0) * k, Vector3(0, H + 0.008, 0) * k, 0.011 * k, 0.009 * k, 8,
		{"mats": PackedStringArray([LAMP]), "level": 1})
	# three electrodes: steel stems, glowing tips
	for p in 3:
		var a := TAU * p / 3.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var base := out * R * 0.55 + Vector3(0, H - 0.006, 0)
		var tip := out * R * 0.85 + Vector3(0, H + PRONG, 0)
		var knee := base.lerp(tip, 0.78)
		K.tube("prong", base * k, knee * k, 0.0045 * k, 0.0035 * k, 4, {"mats": PackedStringArray([STEEL]), "level": 1})
		K.tube("tip", knee * k, tip * k, 0.0042 * k, 0.003 * k, 4, {"mats": PackedStringArray([CORE]), "level": 1})
	return {"model": K.finish(M), "size": Vector3(R * 2.0, H + PRONG, R * 2.0) * k}
