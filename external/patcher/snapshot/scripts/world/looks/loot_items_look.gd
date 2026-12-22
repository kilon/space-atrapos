extends RefCounted
## What the dead leave, each thing as itself (CosmosLoot.scatter: a piece a kind of thing in the loot - no pouch, no
## picture over it): a model a SHAPE, built of ECurve objects (every face a quad) - coins, a haunch of meat, a rolled
## hide, bones, ore, crystals, a gem, jars, amphorae, vials, canisters, cable coils, circuit boards, cloth bales, a
## basket heaped with grain, ingots, a blade, a figurine, a shield, scrolls, herbs, a clay tablet, a scale, a lyre, a
## fish, an orb, a crate, an energy cell, a pistol, a helmet, an armour plate, scrap. Each item picks its shape
## (shape_of: the trade goods' own "shape", the others by kind) and its two colours (colours_of: its picture's c1 / c2)
## - the shapes' "loot.tint*" / "loot.gem" / "loot.glow" faces take them (the palette's main and accent: the material
## CosmosLoot makes an item). Origin at the middle of its foot, Y up, metres - about a hand to a forearm long, bigger
## than life a little (seen on the ground from a few metres off).
## build(seed, params) - params: shape (SHAPES; "crate" when unknown) - returns {"model": ECM, "size"}. No class_name:
## loaded by path. Edited in Morpheas: Items > Loot (pick the shape).

const K := preload("res://scripts/world/ecurve/ec_kit.gd")

const LAYERS := [["body", "Loot"]]
const SHAPES := ["coins", "meat", "hide", "bone", "ore", "crystal", "gem", "jar", "amphora", "vial", "canister", "coil",
	"chip", "bale", "heap", "ingot", "blade", "statue", "shield", "scroll", "leaf", "tablet", "scale", "lyre", "fish",
	"orb", "crate", "cell", "gun", "helmet", "plate", "scrap", "rubble"]

# the materials (data/ecurve/material_ids.json; ec_materials._loot)
const T := "loot.tint"          # (the item's first colour, painted)
const T2 := "loot.tint2"        # (its second)
const TM := "loot.tint_metal"   # (its first, as metal)
const GEM := "loot.gem"         # (its first, glossy, glowing a little)
const GLOW := "loot.glow"       # (its second, lit)
const MEAT := "loot.meat"
const FAT := "loot.fat"
const BONE := "loot.bone"
const CLAY := "loot.clay"
const PAPER := "loot.paper"
const WICKER := "loot.wicker"
const GOLD := "empire.gold"
const WOOD := "pirate.wood"
const ROPE := "pirate.rope"
const HIDE := "pirate.hide"
const BRONZE := "pirate.bronze"
const GUNMETAL := "pirate.gunmetal"
const RUST := "pirate.rust"
const STONE := "pirate.stone"   # (the ores' and crystals' mother rock)

## The trade goods' shapes (TradeGoods' "shape") that aren't a shape of their own here.
const ALIAS := {"sack": "heap", "box": "crate"}
## The other items: id -> shape (the trade goods carry their own).
const BY_ID := {"credits": "coins", "game_meat": "meat", "raw_hide": "hide", "beast_bone": "bone", "titan_bones": "bone",
	"scrap": "scrap", "energy_cell": "cell", "alien_alloy": "ingot", "cyber_matter": "orb", "research_data": "chip",
	"data_core": "chip", "stone": "rubble", "iron_ore": "ore", "titanium_ore": "ore", "platinum_ore": "ore",
	"food": "heap", "water": "jar", "medicine": "vial", "machinery": "crate", "electronics": "chip", "ice": "crystal",
	"fuel": "canister", "luxury_goods": "amphora", "weapons": "crate", "phaistos_fragment": "tablet",
	"upkit_1": "crate", "upkit_2": "crate", "upkit_3": "crate", "missile": "canister", "energy_drink": "vial",
	"rifle_charges": "cell", "pulse_cells": "cell", "rail_slugs": "cell", "cryo_cartridges": "cell", "bolt_rounds": "cell", "plasma_cells": "cell"}
## Their colours [c1, c2] (sRGB; the trade goods carry their own).
const COLOURS := {"credits": [Color(0.85, 0.66, 0.3), Color(0.6, 0.42, 0.16)], "scrap": [Color(0.45, 0.42, 0.4), Color(0.5, 0.3, 0.18)],
	"energy_cell": [Color(0.3, 0.33, 0.36), Color(0.35, 0.85, 1.0)], "rifle_charges": [Color(0.32, 0.3, 0.28), Color(1.0, 0.55, 0.2)],
	"pulse_cells": [Color(0.24, 0.32, 0.38), Color(0.3, 0.85, 1.0)], "rail_slugs": [Color(0.5, 0.52, 0.56), Color(0.75, 0.8, 1.0)],
	"cryo_cartridges": [Color(0.7, 0.8, 0.88), Color(0.45, 0.8, 1.0)], "bolt_rounds": [Color(0.42, 0.3, 0.18), Color(1.0, 0.85, 0.35)],
	"plasma_cells": [Color(0.2, 0.24, 0.2), Color(0.45, 1.0, 0.5)],
	"alien_alloy": [Color(0.62, 0.78, 0.82), Color(0.3, 0.9, 0.8)], "cyber_matter": [Color(0.45, 0.85, 0.55), Color(0.25, 0.3, 0.28)],
	"research_data": [Color(0.15, 0.3, 0.45), Color(0.4, 0.8, 1.0)], "data_core": [Color(0.12, 0.14, 0.2), Color(0.7, 0.5, 1.0)],
	"iron_ore": [Color(0.55, 0.3, 0.18), Color(0.4, 0.36, 0.33)], "titanium_ore": [Color(0.55, 0.62, 0.68), Color(0.3, 0.9, 1.0)],
	"platinum_ore": [Color(0.8, 0.8, 0.82), Color(1.0, 0.8, 0.3)], "stone": [Color(0.55, 0.52, 0.48), Color(0.4, 0.38, 0.35)],
	"food": [Color(0.85, 0.7, 0.35), Color(0.5, 0.65, 0.25)], "water": [Color(0.4, 0.62, 0.8), Color(0.7, 0.85, 0.95)],
	"medicine": [Color(0.85, 0.2, 0.2), Color(0.95, 0.95, 0.95)], "machinery": [Color(0.5, 0.5, 0.48), Color(0.85, 0.6, 0.1)],
	"electronics": [Color(0.12, 0.4, 0.22), Color(0.4, 0.9, 1.0)], "ice": [Color(0.75, 0.9, 1.0), Color(0.5, 0.75, 0.95)],
	"fuel": [Color(0.75, 0.45, 0.1), Color(1.0, 0.6, 0.15)], "luxury_goods": [Color(0.5, 0.12, 0.3), Color(0.9, 0.75, 0.3)],
	"weapons": [Color(0.3, 0.32, 0.3), Color(0.8, 0.2, 0.15)], "phaistos_fragment": [Color(0.7, 0.45, 0.28), Color(0.4, 0.25, 0.15)],
	"missile": [Color(0.75, 0.75, 0.72), Color(1.0, 0.35, 0.15)], "energy_drink": [Color(0.95, 0.7, 0.2), Color(0.4, 0.15, 0.08)],
	"game_meat": [Color(0.5, 0.1, 0.08), Color(0.86, 0.78, 0.66)], "raw_hide": [Color(0.42, 0.3, 0.2), Color(0.6, 0.48, 0.3)],
	"beast_bone": [Color(0.82, 0.76, 0.62), Color(0.6, 0.55, 0.45)], "titan_bones": [Color(0.75, 0.72, 0.68), Color(0.5, 0.45, 0.6)]}


## The shape item `id` is drawn as.
static func shape_of(id: String) -> String:
	if BY_ID.has(id):
		return str(BY_ID[id])
	var g: Dictionary = TradeGoods.GOODS.get(id, {})
	if g.has("shape"):
		var s := str(g["shape"])
		s = str(ALIAS.get(s, s))
		return s if SHAPES.has(s) else "crate"
	if id.begins_with("frag:"):
		return "rubble" if id == "frag:rubble" else "ore"
	if id.begins_with("fish:"):
		return "fish"
	if Gear.is_gear(id):
		var k := Gear.kind_of(id)
		var f: Dictionary = Gear.FOOT.get(k, {})
		if str(f.get("slot", "")) == "weapon":
			return "blade" if bool(f.get("melee", false)) else "gun"
		if k.contains("helmet"):
			return "helmet"
		if k.contains("field") or k.contains("shield"):
			return "shield"
		return "plate"
	return "crate"


## The glowing outline's colour by the kind of thing (CosmosLoot): money gold, gear (weapons, armour) red, food and the
## hunt's spoils green, ores and minerals cyan, power and parts violet, relics and art orange, other goods white.
const KIND_GLOW := {"money": Color(1.0, 0.78, 0.2), "gear": Color(1.0, 0.28, 0.22), "food": Color(0.4, 1.0, 0.3),
	"mineral": Color(0.25, 0.85, 1.0), "tech": Color(0.65, 0.45, 1.0), "relic": Color(1.0, 0.55, 0.15), "goods": Color(0.95, 0.95, 0.88)}
const SHAPE_KIND := {"coins": "money", "meat": "food", "hide": "food", "bone": "food", "fish": "food", "leaf": "food", "heap": "food",
	"ore": "mineral", "crystal": "mineral", "gem": "mineral", "ingot": "mineral", "rubble": "mineral", "scrap": "mineral",
	"cell": "tech", "chip": "tech", "coil": "tech", "canister": "tech", "orb": "tech", "vial": "tech",
	"statue": "relic", "tablet": "relic", "scroll": "relic", "lyre": "relic", "scale": "relic",
	"gun": "gear", "blade": "gear", "helmet": "gear", "plate": "gear", "shield": "gear"}

const CAT_KIND := {"Food & drink": "food", "Medicine": "food", "Machinery": "tech", "Technology": "tech", "Energy": "tech",
	"Minerals": "mineral", "Luxuries": "relic", "Arms": "gear", "Wares & salvage": "goods", "Exotics": "relic"}

static func kind_of(id: String) -> String:
	if id == "credits":
		return "money"
	if Gear.is_gear(id):
		return "gear"
	var g: Dictionary = TradeGoods.GOODS.get(id, {})
	if CAT_KIND.has(str(g.get("cat", ""))):   # (a trade good: by its market's category)
		return str(CAT_KIND[str(g["cat"])])
	return str(SHAPE_KIND.get(shape_of(id), "goods"))

static func glow_of(id: String) -> Color:
	return KIND_GLOW[kind_of(id)]


## Item `id`'s two colours (sRGB) - its picture's.
static func colours_of(id: String) -> Array:
	if COLOURS.has(id):
		return COLOURS[id]
	var g: Dictionary = TradeGoods.GOODS.get(id, {})
	if g.has("c1"):
		return [g["c1"], g.get("c2", g["c1"])]
	if id.begins_with("frag:"):
		var mc := Mining.mineral_color(Mining.mineral_of(id)) if id != "frag:rubble" else Color(0.46, 0.42, 0.37)
		return [mc, mc.lightened(0.25)]
	if id.begins_with("fish:"):
		return [Color(0.55, 0.62, 0.66), Color(0.85, 0.8, 0.7)]
	if Gear.is_gear(id):
		var f: Dictionary = Gear.FOOT.get(Gear.kind_of(id), {})
		var c: Color = f.get("color", Color(0.35, 0.85, 1.0))
		return [Color(0.62, 0.6, 0.58), c]
	return [Color(0.55, 0.45, 0.32), Color(0.7, 0.55, 0.25)]


static func build(seed: int, params := {}) -> Dictionary:
	var shape := str(params.get("shape", "crate"))
	if not SHAPES.has(shape):
		shape = "crate"
	var M := K.start("loot_" + shape, LAYERS)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + hash(shape)
	var size: Vector3 = (load("res://scripts/world/looks/loot_items_look.gd") as GDScript).call("_" + shape, rng)
	return {"model": K.finish(M), "size": size}


# --- helpers ------------------------------------------------------------------------------------------------------

static func _m(id: String) -> PackedStringArray:
	return PackedStringArray([id])


## A profile of [radius, height] pairs as revolve's points.
static func _prof(pts: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Vector2 in pts:
		out.append(Vector3(p.x, p.y, 0.0))
	return out


## A round section of `n` points, radius r (for sweep).
static func _ring2(n: int, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


static func _xf(at: Vector3, yaw := 0.0, pitch := 0.0, roll := 0.0, sc := Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(Vector3(pitch, yaw, roll)).scaled(sc)
	return Transform3D(b, at)


# --- the shapes (each returns its size) ---------------------------------------------------------------------------

## Drachmas: a short stack and a few lying round it - bronze-gold discs with a raised rim.
static func _coins(rng: RandomNumberGenerator) -> Vector3:
	var r := 0.034
	var h := 0.007
	var prof := _prof([Vector2(0, 0), Vector2(r, 0), Vector2(r, h), Vector2(r * 0.82, h), Vector2(r * 0.8, h * 0.8), Vector2(0, h * 0.8)])
	for i in 5:
		var o := K.revolve("coin", prof, Vector3.UP, 12, {"mats": _m(GOLD), "level": 1})
		K.place(o, _xf(Vector3(rng.randf_range(-0.003, 0.003), i * h, rng.randf_range(-0.003, 0.003)), rng.randf() * TAU))
	for i in 3:
		var a := TAU * i / 3.0 + rng.randf() * 0.8
		var o := K.revolve("coin", prof, Vector3.UP, 12, {"mats": _m(GOLD), "level": 1})
		var tilt := 0.0 if i != 2 else 0.35
		K.place(o, _xf(Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.07, 0.1) + Vector3(0, 0.004 if tilt > 0.0 else 0.0, 0), rng.randf() * TAU, tilt))
	return Vector3(0.24, 0.04, 0.24)


## A haunch of game meat: a lofted joint, red with a cap of fat, the bone's end standing out of it.
static func _meat(_rng: RandomNumberGenerator) -> Vector3:
	var secs := []
	var radii := [[0.012, 0.010], [0.055, 0.045], [0.085, 0.065], [0.09, 0.07], [0.07, 0.055], [0.04, 0.032]]
	for i in radii.size():
		var x := -0.13 + i * 0.052
		var ring := PackedVector3Array()
		for k in 8:
			var a := TAU * k / 8.0
			ring.append(Vector3(x, 0.065 + sin(a) * float(radii[i][1]) * (1.0 if sin(a) > 0.0 else 0.85), cos(a) * float(radii[i][0])))
		secs.append(ring)
	K.loft("haunch", secs, {"mats": PackedStringArray([MEAT, FAT]), "caps": "quad",
		"slot_of": func(i: int, j: int) -> int: return 1 if (j == 2 and i in [1, 2]) else 0})   # (a strip of fat along its top)
	K.tube("shank", Vector3(0.12, 0.062, 0), Vector3(0.2, 0.068, 0), 0.016, 0.014, 8, {"mats": _m(BONE)})
	K.quad_sphere("knuckle", 0.024, _xf(Vector3(0.21, 0.068, 0)), 1, {"mats": _m(BONE)})
	return Vector3(0.44, 0.15, 0.2)


## A raw hide rolled up and tied with two cords.
static func _hide(_rng: RandomNumberGenerator) -> Vector3:
	K.tube("roll", Vector3(-0.17, 0.065, 0), Vector3(0.17, 0.065, 0), 0.065, 0.06, 12, {"mats": _m(HIDE), "rings": 3})
	K.revolve("end", _prof([Vector2(0, 0), Vector2(0.02, 0.004), Vector2(0.045, 0.01), Vector2(0.06, 0.006)]), Vector3.UP, 12, {"mats": _m(HIDE), "caps": "open"})
	for x in [-0.09, 0.09]:
		K.tube("cord", Vector3(x - 0.008, 0.065, 0), Vector3(x + 0.008, 0.065, 0), 0.069, 0.069, 12, {"mats": _m(ROPE)})
	# (the hide's loose flap, lying out from under the roll)
	K.box("flap", Vector3(0.3, 0.008, 0.11), _xf(Vector3(0, 0.004, 0.085), 0.0, 0.0, 0.0), {"round": 0.003, "mats": _m(HIDE)})
	return Vector3(0.36, 0.14, 0.24)


## Bones: two long bones crossed, their knobbed ends.
static func _bone(rng: RandomNumberGenerator) -> Vector3:
	for i in 2:
		var yaw := (0.5 if i == 0 else -0.6) + rng.randf_range(-0.1, 0.1)
		var y := 0.024 + i * 0.03
		var d := Vector3(cos(yaw), 0.0, sin(yaw))
		var a := d * -0.15 + Vector3(0, y, 0)
		var b := d * 0.15 + Vector3(0, y, 0)
		K.tube("shaft", a, b, 0.017, 0.017, 8, {"mats": _m(BONE), "rings": 2})
		var side := d.cross(Vector3.UP)
		for e in [a, b]:
			for s in [-1.0, 1.0]:
				K.quad_sphere("knob", 0.022, _xf(e + side * s * 0.014 + (e - Vector3(0, y, 0)).normalized() * 0.006), 1, {"mats": _m(BONE)})
	return Vector3(0.36, 0.1, 0.3)


## A many-faced stone: rings of `n` points, [radius, height] each, joined by flat faces - their points put a little
## out of true by `rough` (0: a cut stone, a crystal).
static func _facets(id: String, rings: Array, n: int, mat: String, xf: Transform3D, rough := 0.0, rng: RandomNumberGenerator = null, turn := 0.0) -> Dictionary:
	var secs := []
	for k in rings.size():
		var ring := PackedVector3Array()
		for i in n:
			var a := TAU * (i + (0.5 if turn > 0.0 and k % 2 else 0.0) * turn) / n
			var r: float = rings[k][0]
			var y: float = rings[k][1]
			if rng and rough > 0.0:
				r *= 1.0 + rng.randf_range(-rough, rough)
				y += rng.randf_range(-rough, rough) * float(rings[k][0]) * 0.4
			ring.append(Vector3(cos(a) * r, y, sin(a) * r))
		secs.append(ring)
	var o := K.loft(id, secs, {"mats": _m(mat), "level": 0, "rail_auto": false, "caps": "quad"})
	K._all_sharp(o)
	return K.place(o, xf)


## A broken stone about `r` across its half, sitting at `at`.
static func _stone(at: Vector3, r: float, mat: String, rng: RandomNumberGenerator, flat := 0.8) -> void:
	_facets("stone", [[r * 0.62, 0.0], [r * 1.0, r * 0.4 * flat], [r * 0.92, r * 0.95 * flat], [r * 0.5, r * 1.45 * flat]], 8, mat,
		_xf(at, rng.randf() * TAU, rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12)), 0.2, rng)


## Ore: a broken lump of rock and a piece off it, the mineral (its colour, metallic) breaking out of it in nuggets
## and a seam.
static func _ore(rng: RandomNumberGenerator) -> Vector3:
	_stone(Vector3(-0.02, 0, 0), 0.085, STONE, rng, 0.95)
	_stone(Vector3(0.085, 0, 0.05), 0.045, STONE, rng)
	_stone(Vector3(-0.06, 0, 0.07), 0.034, TM, rng)
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		var up := rng.randf_range(0.15, 1.0)
		var d := Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up))
		var at := Vector3(-0.02, 0.05, 0) + d * Vector3(0.078, 0.068, 0.078)
		var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var r := rng.randf_range(0.014, 0.027)
		_facets("nugget", [[r * 0.7, -r * 0.7], [r, 0.0], [r * 0.8, r * 0.5], [r * 0.3, r * 0.85]], 6, TM, Transform3D(Basis(side, d, side.cross(d)), at), 0.18, rng)
	return Vector3(0.24, 0.14, 0.2)


## A pointed six-sided prism (a crystal) from `at` along `dir`.
static func _spike(at: Vector3, dir: Vector3, r: float, h: float, mat: String) -> void:
	var up := dir.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_facets("crystal", [[r * 0.8, 0.0], [r, h * 0.3], [r * 0.94, h], [r * 0.12, h + r * 1.7]], 6, mat, Transform3D(Basis(side, up, side.cross(up)), at))


## A cluster of crystals out of a bit of rock.
static func _crystal(rng: RandomNumberGenerator) -> Vector3:
	_stone(Vector3(0, -0.012, 0), 0.066, STONE, rng, 0.5)
	_spike(Vector3(0, 0.02, 0), Vector3(0.05, 1, 0.02), 0.025, 0.12, GEM)
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf() * 0.5
		var out := Vector3(cos(a), 0, sin(a))
		_spike(out * 0.026 + Vector3(0, 0.02, 0), out * rng.randf_range(0.45, 1.05) + Vector3.UP, rng.randf_range(0.011, 0.018), rng.randf_range(0.045, 0.092), GEM)
	return Vector3(0.18, 0.2, 0.16)


## A cut gem, big as a fist, its crown and pavilion in facets, held in three gold claws; two small ones by it.
static func _gem(rng: RandomNumberGenerator) -> Vector3:
	_facets("gem", [[0.004, 0.014], [0.034, 0.05], [0.056, 0.074], [0.056, 0.08], [0.044, 0.097], [0.03, 0.103]], 8, GEM, _xf(Vector3(0, 0, 0), 0.2), 0.0, null, 1.0)
	K.revolve("foot", _prof([Vector2(0, 0), Vector2(0.034, 0), Vector2(0.03, 0.008), Vector2(0.012, 0.018), Vector2(0, 0.018)]), Vector3.UP, 12, {"mats": _m(GOLD)})
	for i in 3:
		var q := Basis(Vector3.UP, TAU * i / 3.0 + 0.4)
		K.sweep("claw", _ring2(6, 0.004), PackedVector3Array([q * Vector3(0.012, 0.01, 0), q * Vector3(0.036, 0.04, 0), q * Vector3(0.06, 0.07, 0), q * Vector3(0.053, 0.088, 0)]), {"mats": _m(GOLD), "level": 1})
	for i in 2:
		_facets("small", [[0.003, 0.0], [0.018, 0.018], [0.018, 0.021], [0.01, 0.029]], 8, GEM, _xf(Vector3(0.06 - i * 0.13, 0.004, 0.05), rng.randf() * TAU, 0.5), 0.0, null, 1.0)
	return Vector3(0.18, 0.11, 0.16)


## A lidded jar (honey, ointment, garum): its body in the item's colour, a lid and a cord tied round the neck.
static func _jar(_rng: RandomNumberGenerator) -> Vector3:
	var band := [0, 0, 1, 0, 0, 0]
	K.revolve("jar", _prof([Vector2(0, 0), Vector2(0.045, 0.002), Vector2(0.062, 0.03), Vector2(0.066, 0.07), Vector2(0.055, 0.11),
		Vector2(0.04, 0.125), Vector2(0.042, 0.135), Vector2(0, 0.135)]), Vector3.UP, 12,
		{"mats": PackedStringArray([CLAY, T]), "slot_of": func(i: int, _j: int) -> int: return int(band[clampi(i, 0, band.size() - 1)])})
	K.revolve("lid", _prof([Vector2(0, 0.132), Vector2(0.048, 0.132), Vector2(0.05, 0.142), Vector2(0.03, 0.152), Vector2(0, 0.155)]), Vector3.UP, 12, {"mats": _m(T2)})
	K.tube("cord", Vector3(0, 0.118, 0), Vector3(0, 0.126, 0), 0.046, 0.044, 12, {"mats": _m(ROPE)})
	return Vector3(0.14, 0.16, 0.14)


## An amphora lying on its side: fired clay, a band of the item's colour, two handles.
static func _amphora(rng: RandomNumberGenerator) -> Vector3:
	var band := [0, 0, 0, 1, 0, 0, 0, 0]
	var o := K.revolve("amphora", _prof([Vector2(0, 0), Vector2(0.018, 0.01), Vector2(0.05, 0.06), Vector2(0.075, 0.13), Vector2(0.07, 0.2),
		Vector2(0.04, 0.25), Vector2(0.026, 0.27), Vector2(0.026, 0.33), Vector2(0.036, 0.34), Vector2(0, 0.345)]), Vector3.UP, 12,
		{"mats": PackedStringArray([CLAY, T]), "slot_of": func(i: int, _j: int) -> int: return int(band[clampi(i, 0, band.size() - 1)])})
	var lie := Transform3D(Basis(Vector3.FORWARD, PI * 0.5 - 0.12), Vector3(0.17, 0.072, 0)).rotated(Vector3.UP, rng.randf_range(-0.3, 0.3))
	K.place(o, lie)
	for s in [-1.0, 1.0]:
		var path := PackedVector3Array([Vector3(0.028 * s, 0.31, 0), Vector3(0.06 * s, 0.31, 0), Vector3(0.065 * s, 0.27, 0), Vector3(0.05 * s, 0.235, 0)])
		var h := K.sweep("handle", _ring2(4, 0.008), path, {"mats": _m(CLAY), "level": 1})
		K.place(h, lie)
	return Vector3(0.36, 0.16, 0.16)


## A glass vial stoppered with cork: its contents glowing a little in the item's colour.
static func _vial(rng: RandomNumberGenerator) -> Vector3:
	for i in 2:
		var o := K.revolve("vial", _prof([Vector2(0, 0), Vector2(0.022, 0.0), Vector2(0.026, 0.01), Vector2(0.026, 0.09), Vector2(0.012, 0.105), Vector2(0.012, 0.115), Vector2(0, 0.115)]),
			Vector3.UP, 8, {"mats": _m(GEM)})
		var c := K.tube("cork", Vector3(0, 0.11, 0), Vector3(0, 0.13, 0), 0.013, 0.015, 8, {"mats": _m(WOOD)})
		var xf := _xf(Vector3(-0.03, 0, 0), 0.0) if i == 0 else Transform3D(Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, rng.randf() * TAU), Vector3(0.05, 0.026, 0.03))
		K.place(o, xf)
		K.place(c, xf)
	return Vector3(0.18, 0.14, 0.14)


## A metal canister (fuel, gas, plasma): ribbed, banded in its second colour, a valve on top.
static func _canister(_rng: RandomNumberGenerator) -> Vector3:
	var band := [0, 0, 1, 1, 0, 0, 0]
	K.revolve("can", _prof([Vector2(0, 0), Vector2(0.05, 0.0), Vector2(0.055, 0.012), Vector2(0.055, 0.08), Vector2(0.055, 0.1),
		Vector2(0.055, 0.17), Vector2(0.045, 0.19), Vector2(0, 0.195)]), Vector3.UP, 12,
		{"mats": PackedStringArray([TM, T2]), "slot_of": func(i: int, _j: int) -> int: return int(band[clampi(i, 0, band.size() - 1)])})
	K.tube("valve", Vector3(0, 0.19, 0), Vector3(0, 0.215, 0), 0.014, 0.012, 8, {"mats": _m(GUNMETAL)})
	K.box("tap", Vector3(0.05, 0.01, 0.012), _xf(Vector3(0, 0.218, 0)), {"round": 0.003, "mats": _m(GUNMETAL)})
	for y in [0.03, 0.15]:
		K.tube("rib", Vector3(0, y, 0), Vector3(0, y + 0.008, 0), 0.058, 0.058, 12, {"mats": _m(GUNMETAL)})
	return Vector3(0.12, 0.23, 0.12)


## A coil of cable or wire (its colour, metal) round a wooden spool's core.
static func _coil(_rng: RandomNumberGenerator) -> Vector3:
	var path := PackedVector3Array()
	var turns := 4.0
	var n := 48
	for i in n + 1:
		var t := float(i) / n
		var a := t * turns * TAU
		path.append(Vector3(cos(a) * 0.075, 0.018 + t * 0.07, sin(a) * 0.075))
	K.sweep("coil", _ring2(4, 0.013), path, {"mats": _m(TM), "level": 1})
	K.tube("core", Vector3(0, 0, 0), Vector3(0, 0.1, 0), 0.06, 0.06, 12, {"mats": _m(WOOD)})
	for y in [0.0, 0.1]:
		K.tube("flange", Vector3(0, y, 0), Vector3(0, y + 0.01, 0), 0.1, 0.1, 12, {"mats": _m(WOOD)})
	return Vector3(0.2, 0.11, 0.2)


## A circuit board in its colour: chips, a glowing strip, a connector.
static func _chip(rng: RandomNumberGenerator) -> Vector3:
	K.box("board", Vector3(0.2, 0.01, 0.13), _xf(Vector3(0, 0.005, 0), rng.randf_range(-0.4, 0.4)), {"round": 0.002, "mats": _m(T)})
	for i in 4:
		var at := Vector3(-0.06 + (i % 2) * 0.09, 0.016, -0.03 + float(i >> 1) * 0.055)
		K.box("chip", Vector3(0.045, 0.012, 0.035), _xf(at), {"round": 0.002, "mats": _m(GUNMETAL)})
	K.box("strip", Vector3(0.16, 0.006, 0.008), _xf(Vector3(0, 0.013, 0.05)), {"mats": _m(GLOW)})
	K.box("plug", Vector3(0.02, 0.016, 0.1), _xf(Vector3(0.105, 0.012, 0)), {"round": 0.002, "mats": _m(BRONZE)})
	return Vector3(0.24, 0.03, 0.16)


## A bale of cloth, wool or silk: a soft block of its colour, roped twice.
static func _bale(_rng: RandomNumberGenerator) -> Vector3:
	K.box("bale", Vector3(0.26, 0.13, 0.17), _xf(Vector3(0, 0.065, 0)), {"round": 0.035, "mats": _m(T)})
	for x in [-0.07, 0.07]:
		K.box("rope", Vector3(0.014, 0.138, 0.178), _xf(Vector3(x, 0.065, 0)), {"round": 0.006, "mats": _m(ROPE)})
	K.box("fold", Vector3(0.2, 0.01, 0.15), _xf(Vector3(0, 0.133, 0)), {"round": 0.004, "mats": _m(T2)})
	return Vector3(0.28, 0.15, 0.2)


## A wicker basket heaped with its goods (grain, lentils, salt, dates) - the heap its colour.
static func _heap(_rng: RandomNumberGenerator) -> Vector3:
	K.revolve("basket", _prof([Vector2(0, 0), Vector2(0.07, 0.0), Vector2(0.095, 0.05), Vector2(0.1, 0.075), Vector2(0.09, 0.075), Vector2(0.085, 0.052), Vector2(0, 0.04)]),
		Vector3.UP, 12, {"mats": _m(WICKER)})
	K.revolve("heap", _prof([Vector2(0.088, 0.06), Vector2(0.075, 0.09), Vector2(0.045, 0.115), Vector2(0, 0.125)]), Vector3.UP, 12, {"mats": _m(T), "caps": "open"})
	K.tube("rim", Vector3(0, 0.072, 0), Vector3(0, 0.08, 0), 0.1, 0.1, 12, {"mats": _m(ROPE)})
	return Vector3(0.2, 0.13, 0.2)


## Ingots: two cast bars, one across the other.
static func _ingot(rng: RandomNumberGenerator) -> Vector3:
	var bar := PackedVector2Array([Vector2(-0.07, 0.0), Vector2(0.07, 0.0), Vector2(0.055, 0.035), Vector2(-0.055, 0.035)])
	for i in 2:
		var o := K.extrude("ingot", bar, Transform3D.IDENTITY, 0.05, {"both": true, "mats": _m(TM)})
		K.place(o, _xf(Vector3(0, i * 0.035, 0), (0.0 if i == 0 else PI * 0.5 + rng.randf_range(-0.2, 0.2))))
	return Vector3(0.16, 0.08, 0.16)


## A blade: a short sword lying flat - its steel, a bronze guard, a wrapped grip, a pommel.
static func _blade(_rng: RandomNumberGenerator) -> Vector3:
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)   # (the blade's length along -Z, its flat facing up)
	var pts := PackedVector2Array([Vector2(-0.022, 0.0), Vector2(0.022, 0.0), Vector2(0.026, 0.12), Vector2(0.0, 0.26), Vector2(-0.026, 0.12), Vector2(-0.024, 0.06)])
	K.extrude("blade", pts, Transform3D(flat, Vector3(0, 0.012, 0.03)), 0.008, {"both": true, "mats": _m(TM)})
	K.box("guard", Vector3(0.1, 0.018, 0.02), _xf(Vector3(0, 0.012, 0.03)), {"round": 0.005, "mats": _m(BRONZE)})
	K.tube("grip", Vector3(0, 0.012, 0.04), Vector3(0, 0.012, 0.12), 0.013, 0.013, 8, {"mats": _m(HIDE), "rings": 2})
	K.quad_sphere("pommel", 0.019, _xf(Vector3(0, 0.014, 0.13)), 1, {"mats": _m(BRONZE)})
	return Vector3(0.1, 0.04, 0.4)


## A figurine: a robed figure on a plinth, in its colour (marble, bronze, clay).
static func _statue(_rng: RandomNumberGenerator) -> Vector3:
	K.box("plinth", Vector3(0.07, 0.02, 0.07), _xf(Vector3(0, 0.01, 0)), {"round": 0.004, "mats": _m(T2)})
	K.revolve("robe", _prof([Vector2(0, 0.02), Vector2(0.03, 0.02), Vector2(0.026, 0.07), Vector2(0.022, 0.12), Vector2(0.026, 0.14), Vector2(0.012, 0.155), Vector2(0, 0.155)]),
		Vector3.UP, 8, {"mats": _m(T)})
	K.quad_sphere("head", 0.016, _xf(Vector3(0, 0.17, 0)), 1, {"mats": _m(T)})
	for s in [-1.0, 1.0]:
		K.tube("arm", Vector3(0.024 * s, 0.135, 0), Vector3(0.03 * s, 0.095, 0.012), 0.007, 0.006, 4, {"mats": _m(T)})
	return Vector3(0.08, 0.19, 0.08)


## A round shield lying face up: dished, its rim, a boss in the middle, its face its colour.
static func _shield(_rng: RandomNumberGenerator) -> Vector3:
	var face := [0, 0, 0, 1, 1]
	K.revolve("shield", _prof([Vector2(0, 0.045), Vector2(0.12, 0.03), Vector2(0.15, 0.014), Vector2(0.155, 0.0), Vector2(0.14, 0.0), Vector2(0, 0.012)]),
		Vector3.UP, 16, {"mats": PackedStringArray([T, BRONZE]), "slot_of": func(i: int, _j: int) -> int: return int(face[clampi(i, 0, face.size() - 1)])})
	K.revolve("boss", _prof([Vector2(0.035, 0.044), Vector2(0.03, 0.058), Vector2(0, 0.065)]), Vector3.UP, 12, {"mats": _m(TM), "caps": "open"})
	return Vector3(0.31, 0.07, 0.31)


## Scrolls: two rolls of papyrus, wooden knobs at the ends, a cord round one.
static func _scroll(rng: RandomNumberGenerator) -> Vector3:
	for i in 2:
		var yaw := rng.randf_range(-0.3, 0.3) + (0.0 if i == 0 else 0.5)
		var d := Vector3(cos(yaw), 0, sin(yaw))
		var at := Vector3(0, 0.022 + i * 0.04, (i - 0.5) * 0.02)
		K.tube("roll", at - d * 0.11, at + d * 0.11, 0.022, 0.022, 8, {"mats": _m(PAPER), "rings": 2})
		for s in [-1.0, 1.0]:
			K.tube("knob", at + d * s * 0.11, at + d * s * 0.135, 0.01, 0.012, 8, {"mats": _m(WOOD)})
		if i == 0:
			K.tube("tie", at - d * 0.006, at + d * 0.006, 0.024, 0.024, 8, {"mats": _m(T)})
	return Vector3(0.3, 0.09, 0.14)


## Herbs or leaves: a bundle of long leaves fanned out, tied at the stems.
static func _leaf(rng: RandomNumberGenerator) -> Vector3:
	for i in 6:
		var yaw := -0.5 + i * 0.2 + rng.randf_range(-0.05, 0.05)
		var o := K.quad_sphere("leaf", 1.0, Transform3D.IDENTITY, 1, {"mats": _m(T if i % 2 == 0 else T2)})
		K.place(o, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.022, 0.005, 0.08)), Vector3(sin(yaw) * 0.07, 0.008 + i * 0.002, cos(yaw) * 0.07)))
	K.tube("stems", Vector3(0, 0.008, -0.03), Vector3(0, 0.008, 0.02), 0.012, 0.01, 8, {"mats": _m(T2)})
	K.tube("tie", Vector3(0, 0.008, -0.012), Vector3(0, 0.008, -0.002), 0.014, 0.014, 8, {"mats": _m(ROPE)})
	return Vector3(0.2, 0.03, 0.2)


## A clay tablet (Linear signs, a relic, a disc's fragment): its incised rows.
static func _tablet(rng: RandomNumberGenerator) -> Vector3:
	K.box("tablet", Vector3(0.16, 0.022, 0.11), _xf(Vector3(0, 0.011, 0), rng.randf_range(-0.4, 0.4)), {"round": 0.008, "mats": _m(T)})
	for r in 4:
		K.box("signs", Vector3(0.12, 0.004, 0.008), _xf(Vector3(0, 0.022, -0.035 + r * 0.023)), {"mats": _m(T2)})
	return Vector3(0.17, 0.03, 0.13)


## A great scale (a hydra's, a siren's shell): a curved, glossy lens of its colour.
static func _scale(rng: RandomNumberGenerator) -> Vector3:
	var o := K.quad_sphere("scale", 1.0, Transform3D.IDENTITY, 2, {"mats": _m(GEM)})
	K.place(o, _xf(Vector3(0, 0.02, 0), rng.randf() * TAU, 0.0, 0.0, Vector3(0.09, 0.02, 0.11)))
	K.quad_sphere("ridge", 1.0, _xf(Vector3(0, 0.035, 0.0), 0.0, 0.0, 0.0, Vector3(0.012, 0.012, 0.08)), 1, {"mats": _m(T2)})
	return Vector3(0.18, 0.05, 0.22)


## A lyre lying on its back: a sound box, two curved arms, a crossbar, strings.
static func _lyre(_rng: RandomNumberGenerator) -> Vector3:
	var flat := func(p: Vector3) -> Vector3: return Vector3(p.x, 0.02 + p.z, -p.y)   # (drawn standing, laid on its back)
	K.box("box", Vector3(0.12, 0.03, 0.07), _xf(Vector3(0, 0.02, 0.0)), {"round": 0.012, "mats": _m(T)})
	for s in [-1.0, 1.0]:
		var path := PackedVector3Array([flat.call(Vector3(0.04 * s, 0.03, 0)), flat.call(Vector3(0.075 * s, 0.1, 0)), flat.call(Vector3(0.06 * s, 0.17, 0)), flat.call(Vector3(0.075 * s, 0.21, 0))])
		K.sweep("arm", _ring2(4, 0.009), path, {"mats": _m(T2), "level": 1})
	K.tube("bar", flat.call(Vector3(-0.07, 0.18, 0)), flat.call(Vector3(0.07, 0.18, 0)), 0.007, 0.007, 4, {"mats": _m(T2)})
	for k in 5:
		var x := -0.03 + k * 0.015
		K.tube("string", flat.call(Vector3(x, 0.03, 0.012)), flat.call(Vector3(x, 0.178, 0.004)), 0.0016, 0.0016, 4, {"mats": _m(BRONZE), "level": 1})
	return Vector3(0.18, 0.05, 0.25)


## A fish: a lofted body, its tail - its back its first colour, its belly its second.
static func _fish(_rng: RandomNumberGenerator) -> Vector3:
	var secs := []
	var prof := [[0.005, 0.004], [0.025, 0.03], [0.034, 0.042], [0.03, 0.038], [0.018, 0.024], [0.006, 0.01]]
	for i in prof.size():
		var z := -0.12 + i * 0.044
		var ring := PackedVector3Array()
		for k in 8:
			var a := TAU * k / 8.0
			ring.append(Vector3(cos(a) * float(prof[i][0]), 0.035 + sin(a) * float(prof[i][1]), z))
		secs.append(ring)
	var o := K.loft("body", secs, {"mats": PackedStringArray([T, T2]), "caps": "quad",
		"slot_of": func(_i: int, j: int) -> int: return 1 if j >= 4 else 0})
	K.place(o, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.035, 0.035, 0)))   # (on its side: its back to one side)
	var tail := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.03, 0.035), Vector2(0.0, 0.022), Vector2(-0.03, 0.035)])
	var t := K.extrude("tail", tail, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.0, 0.1)), 0.004, {"both": true, "mats": _m(T)})
	K.place(t, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.0, 0.035, 0)))
	return Vector3(0.1, 0.07, 0.3)


## An orb: a glossy sphere of its colour in a metal cradle.
static func _orb(_rng: RandomNumberGenerator) -> Vector3:
	K.quad_sphere("orb", 0.055, _xf(Vector3(0, 0.07, 0)), 2, {"mats": _m(GEM)})
	K.tube("cradle", Vector3(0, 0.0, 0), Vector3(0, 0.03, 0), 0.04, 0.048, 12, {"mats": _m(GUNMETAL)})
	K.tube("band", Vector3(0, 0.068, 0), Vector3(0, 0.076, 0), 0.057, 0.057, 12, {"mats": _m(GLOW)})
	return Vector3(0.12, 0.13, 0.12)


## A small crate (tools, machinery, wares): planks, two bands of its colour.
static func _crate(rng: RandomNumberGenerator) -> Vector3:
	K.box("crate", Vector3(0.22, 0.15, 0.16), _xf(Vector3(0, 0.075, 0), rng.randf_range(-0.3, 0.3)), {"round": 0.006, "mats": _m(WOOD)})
	for x in [-0.075, 0.075]:
		K.box("band", Vector3(0.018, 0.154, 0.164), _xf(Vector3(x, 0.075, 0)), {"round": 0.002, "mats": _m(T2)})
	K.box("plate", Vector3(0.08, 0.05, 0.004), _xf(Vector3(0, 0.08, 0.081)), {"mats": _m(T)})
	return Vector3(0.24, 0.16, 0.18)


## An energy cell (charges): a short gunmetal cylinder, glowing rings at its ends, a contact cap.
static func _cell(rng: RandomNumberGenerator) -> Vector3:
	for i in 2:
		var at := Vector3(-0.03 + i * 0.06, 0.028, (i - 0.5) * 0.03)
		var d := Vector3(sin(0.2 + i), 0, cos(0.2 + i)) * 0.05
		K.tube("cell", at - d, at + d, 0.026, 0.026, 12, {"mats": _m(T)})
		for s in [-1.0, 1.0]:
			K.tube("ring", at + d * s * 0.85, at + d * s * 1.02, 0.028, 0.028, 12, {"mats": _m(GLOW)})
		K.tube("cap", at + d, at + d * 1.18, 0.012, 0.01, 8, {"mats": _m(BRONZE)})
	return Vector3(0.18, 0.06, 0.16)


## A pistol lying on its side: gunmetal frame, a grip, its glowing coil in its colour.
static func _gun(_rng: RandomNumberGenerator) -> Vector3:
	K.box("frame", Vector3(0.03, 0.16, 0.045), Transform3D(Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.024, 0)), {"round": 0.008, "mats": _m(GUNMETAL)})
	K.box("grip", Vector3(0.03, 0.09, 0.032), Transform3D(Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, 0.3), Vector3(0.045, 0.018, 0.05)), {"round": 0.008, "mats": _m(T)})
	K.tube("barrel", Vector3(-0.08, 0.03, 0), Vector3(-0.12, 0.03, 0), 0.011, 0.01, 8, {"mats": _m(TM)})
	K.box("coil", Vector3(0.08, 0.012, 0.05), _xf(Vector3(-0.01, 0.045, 0)), {"round": 0.004, "mats": _m(GLOW)})
	return Vector3(0.26, 0.06, 0.16)


## A helmet lying on its side: a domed shell, cheek guards, a crest's ridge in its second colour.
static func _helmet(_rng: RandomNumberGenerator) -> Vector3:
	var lie := Transform3D(Basis(Vector3.RIGHT, PI * 0.42), Vector3(0, 0.1, 0))
	var o := K.revolve("dome", _prof([Vector2(0.105, -0.06), Vector2(0.11, 0.0), Vector2(0.1, 0.05), Vector2(0.07, 0.095), Vector2(0, 0.11)]), Vector3.UP, 16, {"mats": _m(TM), "caps": "open"})
	K.place(o, lie)
	for s in [-1.0, 1.0]:
		var c := K.box("cheek", Vector3(0.01, 0.08, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.1 * s, -0.08, 0.04)), {"round": 0.004, "mats": _m(TM)})
		K.place(c, lie)
	var r := K.box("ridge", Vector3(0.02, 0.03, 0.18), Transform3D(Basis.IDENTITY, Vector3(0, 0.115, 0.0)), {"round": 0.008, "mats": _m(T2)})
	K.place(r, lie)
	return Vector3(0.24, 0.2, 0.26)


## An armour plate: a curved breastplate lying on its back, its colour, leather straps.
static func _plate(_rng: RandomNumberGenerator) -> Vector3:
	var o := K.quad_sphere("plate", 1.0, Transform3D.IDENTITY, 2, {"mats": _m(TM)})
	K.place(o, _xf(Vector3(0, 0.03, 0), 0.0, 0.0, 0.0, Vector3(0.12, 0.035, 0.15)))
	for z in [-0.06, 0.06]:
		K.box("strap", Vector3(0.27, 0.006, 0.022), _xf(Vector3(0, 0.02, z)), {"round": 0.002, "mats": _m(HIDE)})
	K.box("rib", Vector3(0.02, 0.012, 0.25), _xf(Vector3(0, 0.063, 0)), {"round": 0.005, "mats": _m(T2)})
	return Vector3(0.28, 0.08, 0.3)


## Scrap: torn plates of hull, bent, one rusted, a cut cable.
static func _scrap(rng: RandomNumberGenerator) -> Vector3:
	for i in 3:
		K.box("plate", Vector3(rng.randf_range(0.1, 0.16), 0.008, rng.randf_range(0.06, 0.1)), _xf(Vector3(rng.randf_range(-0.03, 0.03), 0.008 + i * 0.018, rng.randf_range(-0.03, 0.03)),
			rng.randf() * TAU, rng.randf_range(-0.3, 0.3), rng.randf_range(-0.25, 0.25)), {"mats": _m(RUST if i == 1 else T)})
	K.sweep("cable", _ring2(4, 0.006), PackedVector3Array([Vector3(-0.08, 0.01, 0.04), Vector3(-0.02, 0.03, 0.07), Vector3(0.05, 0.015, 0.06), Vector3(0.1, 0.03, 0.02)]),
		{"mats": _m(T2), "level": 1})
	return Vector3(0.22, 0.08, 0.18)


## Rubble: broken stones, one on two.
static func _rubble(rng: RandomNumberGenerator) -> Vector3:
	_stone(Vector3(-0.055, 0, -0.01), 0.054, T, rng, 0.8)
	_stone(Vector3(0.05, 0, 0.024), 0.05, T, rng, 0.75)
	_stone(Vector3(0.002, 0.058, 0.0), 0.04, T, rng, 0.8)
	_stone(Vector3(-0.015, 0, 0.07), 0.024, T, rng, 0.8)
	return Vector3(0.2, 0.12, 0.2)
