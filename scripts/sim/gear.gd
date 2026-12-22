class_name Gear
## Equipment: pieces you fit to your ship or equip on your automaton (you on
## foot), each in a quality from E (common) to A (the best), which scales
## what it does. Gear is an item like any other - "gear:<kind>:<quality>",
## e.g. "gear:plasma_rifle:3" (a Plasma Rifle B): it sits in your hold or what
## you carry (stacks of the same kind and quality), is bought at stations'
## outfitters, dropped by ships, pirates and beasts, and won in encounters.
##
## Ship gear: Shipyard.MODULES (internal and utility slots - stat modules,
## weapon modifiers, resistance plating, passives); fitted ones are the
## player's `modules` [{id, rating}]. Ship weapons stay on the hardpoints.
## Automaton gear: FOOT below, worn in the loadout (LOADOUT slots, the
## player's "loadout" {slot: item id}).
##
## Damage has a type (DAMAGE_TYPES); resistances ("resist_<type>", a share
## of that damage taken off, up to RESIST_CAP) come from gear and the tech
## tree. Heat and cold resistance also offset a planet's environment
## (Planets.environment: Akrotiri's heat, the ice moons' footing).

const PREFIX := "gear:"
const QUALITY := ["E", "D", "C", "B", "A"]
const QUALITY_NAMES := ["Common", "Fine", "Superior", "Rare", "Masterwork"]
const QUALITY_COLORS := [Color(0.75, 0.78, 0.82), Color(0.45, 0.9, 0.5), Color(0.4, 0.7, 1.0), Color(0.75, 0.5, 1.0), Color(1.0, 0.7, 0.25)]
## What a step of quality does to an effect (the outfitters' ratings: Shipyard.RATING_MULT).
const EFFECT_MULT := [1.0, 1.3, 1.65, 2.05, 2.5]
## ... and to a weapon's damage.
const WEAPON_MULT := [1.0, 1.15, 1.3, 1.45, 1.6]
const PRICE_MULT := [1.0, 2.4, 5.5, 12.0, 26.0]
## Selling gear back: this share of its price.
const SELL_SHARE := 0.6

const DAMAGE_TYPES := ["energy", "kinetic", "explosive", "heat", "cold", "electric", "beam"]
const TYPE_NAMES := {"energy": "Energy", "kinetic": "Kinetic", "explosive": "Explosive", "heat": "Heat", "cold": "Cold", "electric": "Electric", "beam": "Beam"}
## How a damage type splits between shields and hull: [x on shields, x on the
## hull once they're down]. Most hit both the same (the Pulse Cannon); a
## beam (the Beam Emitter) drains shields fast and barely scratches a hull.
const SHIELD_HULL := {"beam": [2.0, 0.35]}


## A hit of `amount` (type `dtype`) on `shields`: [taken off the shields,
## left for the hull] - after SHIELD_HULL.
static func split(dtype: String, shields: float, amount: float) -> Vector2:
	var k: Array = SHIELD_HULL.get(dtype, [1.0, 1.0])
	var on_shields := minf(shields, amount * float(k[0]))
	var left := amount - on_shields / float(k[0])
	return Vector2(on_shields, maxf(0.0, left) * float(k[1]))
const RESIST_CAP := 0.75

## The automaton's loadout: its slots, and which kind of gear each takes. Its armour: a helmet, the body
## armour ("armour"), arm guards on both forearms ("arms") and an energy shield on the off arm ("shield").
const LOADOUT := ["weapon", "mod1", "mod2", "armour", "core", "passive1", "passive2", "helmet", "arms", "shield"]
const SLOT_KIND := {"weapon": "weapon", "mod1": "mod", "mod2": "mod", "armour": "armour", "core": "core",
	"passive1": "passive", "passive2": "passive", "helmet": "helmet", "arms": "arms", "shield": "shield"}
const SLOT_NAMES := {"weapon": "Weapon", "mod1": "Weapon mod", "mod2": "Weapon mod", "armour": "Armour",
	"core": "Core", "passive1": "Passive", "passive2": "Passive", "helmet": "Helmet", "arms": "Arm guards", "shield": "Energy shield"}
const DEFAULT_LOADOUT := {"weapon": "gear:laser_rifle:0"}
## Where each slot is on the automaton (its equipment screen: EquipDoll) - the
## rifle in its right arm, a mod in its right hand, the other on its left arm,
## armour on the torso, the core in the head, passives in the legs and back.
const AREA_OF_SLOT := {"weapon": "Right arm", "mod1": "Right hand", "mod2": "Left arm", "armour": "Torso",
	"core": "Head", "passive1": "Legs", "passive2": "Back", "helmet": "Helm", "arms": "Forearms", "shield": "Off arm"}

## Automaton gear: kind -> {slot kind, name, price (quality E), desc, and
## for weapons damage / interval (s) / range / type / bolt colour; for the
## rest `effects` per quality step (times EFFECT_MULT)}.
## Effect keys: max_hp (flat), damage_mult, fire_rate_mult (negative: faster),
## range_mult, regen_mult, speed_mult, overcharge_mult, resist_<type>, accuracy,
## shield_capacity (flat: the energy shield's), shield_regen_mult (its recharge).
## Weapons: "class" - "rifle" (none given: the rifles), "pistol" (fast, short reach), or melee: "axe" / "spear"
## ("muzzle": its shot's speed leaving the barrel, m/s; "drag": how fast the air slows it, per metre - its speed after x m is
## muzzle * e^(-drag * x) - each after a real firearm of its kind (an assault rifle ~900 m/s, a pistol ~370, a sniper's ~850
## and slow to lose it, a railgun's slug ~2000); "range" how far the shot carries. CosmosBolt.ballistic flies them.)
## ("melee": swung or thrust up close - "reach" in metres, "arc" the degrees in front it sweeps, "clip" the
## automaton's blow it's swung with; "range" then its reach too). Their looks: EquipmentLook (the models on the body).
const FOOT := {
	"laser_rifle": {"slot": "weapon", "name": "Laser Rifle", "price": 300, "damage": 14.0, "interval": 0.22, "range": 700.0, "muzzle": 900.0, "drag": 0.0011,
		"type": "energy", "color": Color(1.0, 0.55, 0.2), "desc": "The automaton's standard rifle: quick laser bolts."},
	"pulse_carbine": {"slot": "weapon", "name": "Pulse Carbine", "price": 500, "damage": 8.0, "interval": 0.11, "range": 560.0, "muzzle": 760.0, "drag": 0.0014,
		"type": "energy", "color": Color(0.4, 0.9, 1.0), "desc": "A storm of light bolts, close in."},
	"plasma_rifle": {"slot": "weapon", "name": "Plasma Rifle", "price": 800, "damage": 26.0, "interval": 0.38, "range": 650.0, "muzzle": 620.0, "drag": 0.0016,
		"type": "heat", "color": Color(1.0, 0.35, 0.15), "desc": "Slow, searing plasma: heat damage."},
	"rail_rifle": {"slot": "weapon", "name": "Rail Rifle", "price": 1100, "damage": 44.0, "interval": 0.7, "range": 950.0, "muzzle": 2000.0, "drag": 0.0004,
		"type": "kinetic", "color": Color(0.85, 0.9, 1.0), "desc": "A magnetic slug: the longest reach, the heaviest hit."},
	"cryo_rifle": {"slot": "weapon", "name": "Cryo Rifle", "price": 900, "damage": 18.0, "interval": 0.28, "range": 680.0, "muzzle": 820.0, "drag": 0.0012,
		"type": "cold", "color": Color(0.6, 0.85, 1.0), "desc": "Freezing bolts: cold damage."},
	"bolt_pistol": {"slot": "weapon", "class": "pistol", "name": "Bolt Pistol", "price": 260, "damage": 10.0, "interval": 0.15, "range": 420.0, "muzzle": 370.0, "drag": 0.0022,
		"type": "energy", "color": Color(1.0, 0.78, 0.35), "desc": "A sidearm: quick light bolts, short reach."},
	"plasma_pistol": {"slot": "weapon", "class": "pistol", "name": "Plasma Pistol", "price": 640, "damage": 21.0, "interval": 0.32, "range": 380.0, "muzzle": 300.0, "drag": 0.0024,
		"type": "heat", "color": Color(1.0, 0.45, 0.18), "desc": "A heavy sidearm: searing plasma close in."},
	"marksman_rifle": {"slot": "weapon", "class": "rifle", "name": "Marksman Rifle", "price": 1300, "damage": 56.0, "interval": 0.95, "range": 1150.0, "muzzle": 850.0, "drag": 0.0008,
		"type": "energy", "color": Color(0.7, 1.0, 0.55), "scope": 4.0, "desc": "A long, scoped rifle: one hard shot at a time, the farthest reach."},
	"labrys": {"slot": "weapon", "class": "axe", "melee": true, "clip": "hook", "name": "Labrys", "price": 480, "damage": 36.0, "interval": 0.8,
		"reach": 2.3, "arc": 150.0, "range": 2.3, "type": "kinetic", "color": Color(1.0, 0.75, 0.4),
		"desc": "The double axe: a wide, heavy sweep that catches everyone in front of you."},
	"storm_labrys": {"slot": "weapon", "class": "axe", "melee": true, "clip": "hook", "name": "Storm Labrys", "price": 1150, "damage": 48.0, "interval": 0.85,
		"reach": 2.4, "arc": 160.0, "range": 2.4, "type": "electric", "color": Color(0.55, 0.8, 1.0),
		"desc": "A double axe with lightning in its edges: electric damage, a wide sweep."},
	"dory_spear": {"slot": "weapon", "class": "spear", "melee": true, "clip": "cross", "name": "Dory Spear", "price": 420, "damage": 25.0, "interval": 0.6,
		"reach": 3.4, "arc": 50.0, "range": 3.4, "type": "kinetic", "color": Color(0.95, 0.85, 0.6),
		"desc": "The hoplite's spear: a quick thrust that reaches further than any axe."},
	"lightning_spear": {"slot": "weapon", "class": "spear", "melee": true, "clip": "cross", "name": "Lightning Spear", "price": 1050, "damage": 33.0, "interval": 0.62,
		"reach": 3.6, "arc": 55.0, "range": 3.6, "type": "electric", "color": Color(0.5, 0.85, 1.0),
		"desc": "A spear whose head holds a storm: electric damage, the longest reach up close."},
	"scope": {"slot": "mod", "name": "Long Scope", "price": 260, "effects": {"range_mult": 0.08},
		"desc": "Weapon mod: more reach."},
	"amplifier": {"slot": "mod", "name": "Bolt Amplifier", "price": 340, "effects": {"damage_mult": 0.07},
		"desc": "Weapon mod: harder-hitting shots."},
	"capacitor": {"slot": "mod", "name": "Rapid Capacitor", "price": 360, "effects": {"fire_rate_mult": -0.06},
		"desc": "Weapon mod: shoots faster."},
	"stabiliser": {"slot": "mod", "name": "Gyro Stabiliser", "price": 420, "effects": {"damage_mult": 0.04, "range_mult": 0.04},
		"desc": "Weapon mod: steadier aim - a little more damage and reach."},
	"bronze_plating": {"slot": "armour", "name": "Bronze Plating", "price": 300, "effects": {"max_hp": 14.0, "resist_kinetic": 0.04},
		"desc": "Armour: more health, turns claws and slugs."},
	"ceramic_carapace": {"slot": "armour", "name": "Ceramic Carapace", "price": 450, "effects": {"max_hp": 10.0, "resist_energy": 0.06, "resist_heat": 0.03},
		"desc": "Armour: glazed ceramic that scatters laser bolts."},
	"insulated_shell": {"slot": "armour", "name": "Insulated Shell", "price": 420, "effects": {"max_hp": 8.0, "resist_cold": 0.07, "resist_heat": 0.06},
		"desc": "Armour: keeps out the cold of the ice and the heat of the magma."},
	"blast_harness": {"slot": "armour", "name": "Blast Harness", "price": 400, "effects": {"max_hp": 12.0, "resist_explosive": 0.08},
		"desc": "Armour: shrugs off blasts."},
	"bronze_helmet": {"slot": "helmet", "name": "Bronze Helmet", "price": 280, "effects": {"max_hp": 8.0, "resist_kinetic": 0.04},
		"desc": "Helmet: a hoplite's bronze, cheek guards and a nose guard."},
	"crested_helmet": {"slot": "helmet", "name": "Crested Helmet", "price": 520, "effects": {"max_hp": 12.0, "resist_kinetic": 0.05, "resist_energy": 0.02},
		"desc": "Helmet: bronze under a tall crest - an officer's."},
	"visor_helmet": {"slot": "helmet", "name": "Visor Helmet", "price": 640, "effects": {"max_hp": 8.0, "resist_energy": 0.06, "accuracy": 0.03},
		"desc": "Helmet: a sealed shell with a glowing targeting visor - steadier aim."},
	"bronze_vambraces": {"slot": "arms", "name": "Bronze Vambraces", "price": 260, "effects": {"max_hp": 6.0, "resist_kinetic": 0.03},
		"desc": "Arm guards: bronze over both forearms."},
	"plated_vambraces": {"slot": "arms", "name": "Plated Vambraces", "price": 520, "effects": {"max_hp": 10.0, "resist_kinetic": 0.04, "damage_mult": 0.03},
		"desc": "Arm guards: overlapping steel plates, servo-braced - your blows land harder."},
	"buckler_field": {"slot": "shield", "name": "Buckler Field", "price": 450, "effects": {"shield_capacity": 35.0, "shield_regen_mult": 0.15},
		"desc": "Energy shield: a small round field on the off arm that soaks hits until it gives out, then recharges."},
	"aegis_field": {"slot": "shield", "name": "Aegis Field", "price": 1100, "effects": {"shield_capacity": 80.0, "shield_regen_mult": 0.3, "resist_energy": 0.03},
		"desc": "Energy shield: a great round field like a hoplite's aspis - soaks far more, recharges faster."},
	"standard_core": {"slot": "core", "name": "Standard Core", "price": 300, "effects": {"regen_mult": 0.15},
		"desc": "Core: you heal faster out of a fight."},
	"servo_core": {"slot": "core", "name": "Servo Core", "price": 380, "effects": {"speed_mult": 0.05},
		"desc": "Core: you walk faster."},
	"fusion_core": {"slot": "core", "name": "Fusion Core", "price": 520, "effects": {"regen_mult": 0.08, "overcharge_mult": 0.15, "max_hp": 6.0},
		"desc": "Core: energy cells overcharge longer; a little more health and healing."},
	"med_injector": {"slot": "passive", "name": "Med Injector", "price": 280, "effects": {"regen_mult": 0.12},
		"desc": "Passive: faster healing."},
	"heat_sink": {"slot": "passive", "name": "Heat Sink", "price": 300, "effects": {"resist_heat": 0.08},
		"desc": "Passive: heat resistance (and Akrotiri's heat wears on you less)."},
	"thermal_lining": {"slot": "passive", "name": "Thermal Lining", "price": 300, "effects": {"resist_cold": 0.08},
		"desc": "Passive: cold resistance (and the ice slows you less)."},
	"lead_lining": {"slot": "passive", "name": "Lead Lining", "price": 320, "effects": {"resist_radiation": 0.1},
		"desc": "Passive: radiation shielding (a solar storm's rays burn you less)."},
	"targeting_ai": {"slot": "passive", "name": "Targeting AI", "price": 460, "effects": {"damage_mult": 0.03, "range_mult": 0.03},
		"desc": "Passive: a little more damage and reach."},
	"reinforced_frame": {"slot": "passive", "name": "Reinforced Frame", "price": 340, "effects": {"max_hp": 9.0},
		"desc": "Passive: more health."},
}


## Armour sets (gear kinds, any quality): all four worn - helmet, body armour, arm guards and energy shield -
## their bonus (SET_BONUS, flat) is added to the loadout's effects.
const ARMOUR_SETS := {
	"hoplite": ["bronze_helmet", "bronze_plating", "bronze_vambraces", "buckler_field"],
	"myrmidon": ["crested_helmet", "blast_harness", "plated_vambraces", "aegis_field"],
	"argonaut": ["visor_helmet", "insulated_shell", "plated_vambraces", "buckler_field"],
}
const SET_NAMES := {"hoplite": "Hoplite", "myrmidon": "Myrmidon", "argonaut": "Argonaut"}
const SET_BONUS := {
	"hoplite": {"max_hp": 20.0, "resist_kinetic": 0.08},
	"myrmidon": {"damage_mult": 0.1, "resist_explosive": 0.06, "shield_capacity": 20.0},
	"argonaut": {"speed_mult": 0.06, "resist_cold": 0.06, "resist_heat": 0.06, "regen_mult": 0.15},
}

## What the people who fight carry and wear, by their model (CosmosNpc.people_id / the pirates'): weapons (gear
## kinds: one picked) and armour pieces (each worn or not - `always` ones always). Gear.npc_kit picks.
const NPC_KITS := {
	"spartan": {"weapons": ["dory_spear", "dory_spear", "lightning_spear"], "armour": ["crested_helmet", "bronze_vambraces", "buckler_field"], "always": ["crested_helmet"]},
	"guard": {"weapons": ["labrys", "labrys", "storm_labrys"], "armour": ["bronze_helmet", "plated_vambraces", "buckler_field"], "always": ["bronze_helmet"]},
	"minoan": {"weapons": ["labrys", "dory_spear", "bolt_pistol"], "armour": ["bronze_helmet", "bronze_vambraces"]},
	"athenian": {"weapons": ["dory_spear", "marksman_rifle", "bolt_pistol"], "armour": ["visor_helmet", "bronze_vambraces", "aegis_field"]},
	"mycenaean": {"weapons": ["labrys", "dory_spear"], "armour": ["bronze_helmet", "plated_vambraces", "buckler_field"]},
	"ionian": {"weapons": ["plasma_pistol", "marksman_rifle", "dory_spear"], "armour": ["visor_helmet", "buckler_field"]},
	"cycladic": {"weapons": ["dory_spear", "bolt_pistol"], "armour": ["bronze_helmet", "bronze_vambraces"]},
	"pirate": {"weapons": ["bolt_pistol", "plasma_pistol", "bolt_pistol", "marksman_rifle"], "armour": ["bronze_vambraces", "buckler_field"]},
}


# --- Item ids ---------------------------------------------------------------------------

static func item_id(kind: String, quality: int) -> String:
	return "%s%s:%d" % [PREFIX, kind, clampi(quality, 0, QUALITY.size() - 1)]


static func is_gear(id: String) -> bool:
	return id.begins_with(PREFIX)


## [kind, quality] of a gear item id, or [] if it isn't one (or unknown).
static func parse(id: String) -> Array:
	if not is_gear(id):
		return []
	var parts := id.substr(PREFIX.length()).split(":")
	if parts.size() != 2 or not (FOOT.has(parts[0]) or Shipyard.MODULES.has(parts[0])):
		return []
	return [parts[0], clampi(int(parts[1]), 0, QUALITY.size() - 1)]


## "ship" or "foot" (or "" if it isn't gear).
static func side(id: String) -> String:
	var p := parse(id)
	if p.is_empty():
		return ""
	return "foot" if FOOT.has(p[0]) else "ship"


## The catalogue entry of a gear item's kind ({} if none).
static func entry(id: String) -> Dictionary:
	var p := parse(id)
	if p.is_empty():
		return {}
	return FOOT[p[0]] if FOOT.has(p[0]) else Shipyard.MODULES[p[0]]


## Its slot: automaton "weapon" / "mod" / "armour" / "core" / "passive", ship "internal" / "utility".
static func slot_of(id: String) -> String:
	return str(entry(id).get("slot", ""))


static func quality(id: String) -> int:
	var p := parse(id)
	return p[1] if not p.is_empty() else 0


static func title(id: String) -> String:
	var e := entry(id)
	return "%s %s" % [e.get("name", id), QUALITY[quality(id)]] if not e.is_empty() else id


static func price(id: String) -> int:
	var e := entry(id)
	return roundi(float(e.get("price", 0)) * PRICE_MULT[quality(id)])


## Its effects at its quality.
static func effects(id: String) -> Dictionary:
	var e := entry(id)
	var out := {}
	var m: float = EFFECT_MULT[quality(id)]
	for k in e.get("effects", {}):
		out[k] = float(e["effects"][k]) * m
	return out


## An automaton weapon's stats at its quality: {damage, interval, range, type, color, class, melee, reach, arc, clip}.
static func weapon_stats(id: String) -> Dictionary:
	var e := entry(id)
	if e.get("slot", "") != "weapon":
		e = FOOT["laser_rifle"]
	return {"damage": float(e["damage"]) * WEAPON_MULT[quality(id)], "interval": float(e["interval"]),
		"range": float(e["range"]), "type": str(e["type"]), "color": e["color"], "class": str(e.get("class", "rifle")),
		"melee": bool(e.get("melee", false)), "reach": float(e.get("reach", 0.0)), "arc": float(e.get("arc", 0.0)),
		"clip": str(e.get("clip", "")), "muzzle": float(e.get("muzzle", 0.0)), "drag": float(e.get("drag", 0.0))}


## The gear kind of an item id ("" if it isn't gear).
static func kind_of(id: String) -> String:
	var p := parse(id)
	return str(p[0]) if not p.is_empty() else ""


## Whether a weapon (item id) is swung or thrust up close.
static func is_melee(id: String) -> bool:
	return bool(entry(id).get("melee", false))


## The armour sets fully worn in loadout `lo` (set ids).
static func sets_worn(lo: Dictionary) -> Array:
	var kinds := {}
	for s in LOADOUT:
		var k := kind_of(str(lo.get(s, "")))
		if k != "":
			kinds[k] = true
	var out := []
	for set_id in ARMOUR_SETS:
		if (ARMOUR_SETS[set_id] as Array).all(func(k): return kinds.has(k)):
			out.append(set_id)
	return out


## A share of damage of type `dtype` taken off by effects `fx` (its resistance, capped).
static func resist(fx: Dictionary, dtype: String) -> float:
	return clampf(float(fx.get("resist_" + dtype, 0.0)), 0.0, RESIST_CAP)


## A fighter's kit for model `model_id` (NPC_KITS): {weapon: item id ("" none), armour: [item ids], quality}.
## `quality_max`: the best quality it may roll (0..4).
static func npc_kit(model_id: String, rng: RandomNumberGenerator, quality_max := 2) -> Dictionary:
	var k: Dictionary = NPC_KITS.get(model_id, {})
	if k.is_empty():
		return {"weapon": "", "armour": [], "quality": 0}
	var q := rng.randi_range(0, clampi(quality_max, 0, QUALITY.size() - 1))
	var ws: Array = k["weapons"]
	var armour := []
	for a in k["armour"]:
		if (k.get("always", []) as Array).has(a) or rng.randf() < 0.6:
			armour.append(item_id(str(a), q))
	return {"weapon": item_id(str(ws[rng.randi() % ws.size()]), q), "armour": armour, "quality": q}


## What a fighter's worn armour (item ids) does for it: {soak (the share of every hit taken off), shield (its
## energy shield's capacity), shield_regen (a second), max_hp (more health)}.
static func npc_armour(armour: Array) -> Dictionary:
	var fx := {}
	for id in armour:
		var e := effects(str(id))
		for k in e:
			fx[k] = float(fx.get(k, 0.0)) + e[k]
	var soak := clampf(float(fx.get("resist_kinetic", 0.0)) * 0.5 + float(fx.get("resist_energy", 0.0)) * 0.5 + float(fx.get("max_hp", 0.0)) / 120.0, 0.0, 0.6)
	var cap := float(fx.get("shield_capacity", 0.0))
	return {"soak": soak, "shield": cap, "shield_regen": cap * 0.15 * (1.0 + float(fx.get("shield_regen_mult", 0.0))), "max_hp": float(fx.get("max_hp", 0.0))}


## Items-style info for a gear item (Items.info): name, kind "gear", value, price, desc.
static func info(id: String) -> Dictionary:
	var e := entry(id)
	if e.is_empty():
		return {}
	return {"name": title(id), "kind": "gear", "value": roundi(price(id) * SELL_SHARE), "price": price(id),
		"desc": "%s %s gear (%s). %s %s" % [QUALITY_NAMES[quality(id)], "automaton" if side(id) == "foot" else "ship",
			_slot_label(id), e.get("desc", ""), describe(id)]}


static func _slot_label(id: String) -> String:
	var s := slot_of(id)
	return {"weapon": "weapon", "mod": "weapon mod", "armour": "armour", "core": "core", "passive": "passive",
		"helmet": "helmet", "arms": "arm guards", "shield": "energy shield",
		"internal": "internal slot", "utility": "utility slot"}.get(s, s)


## What it does, in words ("+14 health, +4% kinetic resistance").
static func describe(id: String) -> String:
	var parts := []
	if slot_of(id) == "weapon" and side(id) == "foot":
		var w := weapon_stats(id)
		if w["melee"]:
			parts.append("%.0f %s damage, %.1f blows/s, reach %.1f m, a %.0f-degree sweep" % [w["damage"], TYPE_NAMES[w["type"]].to_lower(), 1.0 / w["interval"], w["reach"], w["arc"]])
		else:
			parts.append("%.0f %s damage, %.1f shots/s, reach %.0f" % [w["damage"], TYPE_NAMES[w["type"]].to_lower(), 1.0 / w["interval"], w["range"]])
	var fx := effects(id)
	for k in fx:
		parts.append(effect_text(k, fx[k]))
	return ", ".join(parts)


static func effect_text(key: String, v: float) -> String:
	if key.begins_with("resist_"):
		return "+%d%% %s resistance" % [roundi(v * 100.0), key.trim_prefix("resist_")]
	match key:
		"max_hp": return "+%.0f health" % v
		"max_hull": return "+%.0f hull" % v
		"max_shields": return "+%.0f shields" % v
		"shield_capacity": return "+%.0f energy shield" % v
		"accuracy": return "+%d%% accuracy" % roundi(v * 100.0)
		"cargo": return "+%d hold slots" % roundi(v / Shipyard.RACK_UNITS_PER_SLOT)
		"fire_rate_mult": return "+%d%% fire rate" % roundi(-v * 100.0)
	var label: String = {"damage_mult": "damage", "range_mult": "reach", "regen_mult": "healing", "speed_mult": "speed",
		"overcharge_mult": "overcharge time", "shield_regen_mult": "shield recharge", "handling_mult": "handling"}.get(key, key)
	return "+%d%% %s" % [roundi(v * 100.0), label]


# --- The automaton's loadout ---------------------------------------------------------------

## The player's loadout (the save format's "loadout": {slot: item id}), made if missing.
static func loadout(player: Dictionary) -> Dictionary:
	if not player.get("loadout") is Dictionary:
		player["loadout"] = DEFAULT_LOADOUT.duplicate()
	return player["loadout"]


## Whether gear item `id` goes in loadout slot `slot`.
static func fits(id: String, slot: String) -> bool:
	return side(id) == "foot" and SLOT_KIND.get(slot, "") == slot_of(id)


## The summed effects of a loadout (weapon included, and the bonus of every armour set fully worn).
static func loadout_effects(lo: Dictionary) -> Dictionary:
	var total := {}
	for s in LOADOUT:
		var id := str(lo.get(s, ""))
		if id == "":
			continue
		var fx := effects(id)
		for k in fx:
			total[k] = float(total.get(k, 0.0)) + fx[k]
	for set_id in sets_worn(lo):
		for k in SET_BONUS[set_id]:
			total[k] = float(total.get(k, 0.0)) + float(SET_BONUS[set_id][k])
	return total


## Equips gear item `id` from inventory `inv` into slot `slot` of loadout
## `lo`; what was there goes back into `inv` (it needs room: `cap` slots).
## True if done.
static func equip(lo: Dictionary, inv: Dictionary, cap: int, id: String, slot: String) -> bool:
	if not fits(id, slot) or int(inv.get(id, 0)) <= 0:
		return false
	var old := str(lo.get(slot, ""))
	Inventory.take(inv, id, 1)
	if old != "" and Inventory.add(inv, old, 1, cap) < 1:
		Inventory.add(inv, id, 1, cap + 1)   # (no room for the old one: undone)
		return false
	lo[slot] = id
	return true


## The slot a piece of gear would go in: the first empty one that takes it,
## else the first that takes it ("" if none).
static func slot_for(lo: Dictionary, id: String) -> String:
	var first := ""
	for s in LOADOUT:
		if fits(id, s):
			if str(lo.get(s, "")) == "":
				return s
			if first == "":
				first = s
	return first


## Takes off what's in slot `slot` of loadout `lo` into `inv`. True if done
## (the weapon slot is never left empty: the standard rifle goes back in).
static func unequip(lo: Dictionary, inv: Dictionary, cap: int, slot: String) -> bool:
	var old := str(lo.get(slot, ""))
	if old == "" or (slot == "weapon" and old == DEFAULT_LOADOUT["weapon"]):
		return false
	if Inventory.add(inv, old, 1, cap) < 1:
		return false
	if slot == "weapon":
		lo[slot] = DEFAULT_LOADOUT["weapon"]
	else:
		lo.erase(slot)
	return true


# --- Ship gear ---------------------------------------------------------------------------

## Fits ship gear item `id` from the hold: true if it had a free slot.
static func fit(data: Node, id: String) -> bool:
	if side(id) != "ship" or data.count(id) <= 0:
		return false
	var p := parse(id)
	if Shipyard.free_for(data, id) <= 0:
		return false
	Inventory.take(data.items, id, 1)
	data.modules.append({"id": p[0], "rating": p[1]})
	return true


## Takes fitted module `i` out into the hold: true if there was room.
static func unfit(data: Node, i: int) -> bool:
	if i < 0 or i >= data.modules.size():
		return false
	var m: Dictionary = data.modules[i]
	var id := item_id(m["id"], int(m["rating"]))
	if Inventory.room_for(data.items, id, Shipyard.cargo_capacity(data)) < 1:
		return false
	Inventory.add(data.items, id, 1, Shipyard.cargo_capacity(data))
	data.modules.remove_at(i)
	return true


# --- Where gear comes from ------------------------------------------------------------------

## A random piece of gear: `side` "ship" / "foot" / "" (either); `level` 0..1
## (how tough what dropped it was: the better, the likelier a high quality).
static func roll(rng: RandomNumberGenerator, side_ := "", level := 0.3) -> String:
	var s := side_ if side_ != "" else ("ship" if rng.randf() < 0.5 else "foot")
	var kinds: Array = FOOT.keys() if s == "foot" else Shipyard.MODULES.keys()
	var kind: String = kinds[rng.randi() % kinds.size()]
	# Quality: mostly E-C; the tougher the source, the more B and A.
	var r := rng.randf() + clampf(level, 0.0, 1.0) * 0.55
	var q := 0
	for t in [0.55, 0.85, 1.12, 1.38]:
		if r > t:
			q += 1
	return item_id(kind, q)


# --- Icons --------------------------------------------------------------------------------

## A gear item's icon: a medallion in its quality's colour (as a skill's is in its school's) - a solid
## glyph for its slot on it, the quality's letter on a tag at its upper right.
static func draw_icon(ci: CanvasItem, id: String, rect: Rect2, dim := false) -> void:
	var c := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.5
	var qc: Color = QUALITY_COLORS[quality(id)]
	if dim:
		qc = qc.darkened(0.5)
	var g := Color(0.92, 0.94, 1.0) if not dim else Color(0.5, 0.52, 0.56)
	ci.draw_circle(c, r * 0.96, Color(qc.darkened(0.82), 0.95), true, -1.0, true)
	ci.draw_arc(c, r * 0.92, 0, TAU, 40, Color(qc, 0.95), maxf(1.5, r * 0.09), true)
	var w := maxf(1.5, r * 0.12)
	var m := c + Vector2(-r * 0.06, r * 0.08)   # (the glyph's middle: clear of the tag)
	match slot_of(id):
		"weapon":
			match str(entry(id).get("class", "rifle")):
				"pistol":   # a pistol: its slide, its grip
					ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.5, -r * 0.3), m + Vector2(r * 0.5, -r * 0.3),
						m + Vector2(r * 0.5, -r * 0.08), m + Vector2(-r * 0.5, -r * 0.08)]), g)
					ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.42, -r * 0.08), m + Vector2(-r * 0.14, -r * 0.08),
						m + Vector2(-r * 0.04, r * 0.5), m + Vector2(-r * 0.34, r * 0.5)]), g)
					ci.draw_circle(m + Vector2(r * 0.42, -r * 0.19), r * 0.07, Color(qc.lightened(0.2), 1.0), true, -1.0, true)
				"axe":   # a double axe: its haft, its two crescent blades
					ci.draw_line(m + Vector2(0, r * 0.62), m + Vector2(0, -r * 0.62), g, w * 1.1, true)
					for sx in [-1.0, 1.0]:
						ci.draw_colored_polygon(PackedVector2Array([m + Vector2(sx * r * 0.06, -r * 0.4), m + Vector2(sx * r * 0.56, -r * 0.62),
							m + Vector2(sx * r * 0.44, -r * 0.3), m + Vector2(sx * r * 0.56, r * 0.02), m + Vector2(sx * r * 0.06, -r * 0.18)]), g)
				"spear":   # a spear: its shaft, its leaf-shaped head
					var a := m + Vector2(-r * 0.5, r * 0.5)
					var b := m + Vector2(r * 0.28, -r * 0.28)
					ci.draw_line(a, b, g, w * 1.0, true)
					var d := (b - a).normalized()
					var n := Vector2(-d.y, d.x)
					ci.draw_colored_polygon(PackedVector2Array([b - n * r * 0.02, b + d * r * 0.08 + n * r * 0.13, b + d * r * 0.42,
						b + d * r * 0.08 - n * r * 0.13]), g)
				_:
					Items.draw_rifle(ci, m, r * 0.6, g, qc)
		"helmet":   # a crested helmet: its dome, its crest, the cheek guards
			ci.draw_arc(m + Vector2(0, r * 0.08), r * 0.42, PI, TAU, 20, g, w * 2.2, true)
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.46, r * 0.06), m + Vector2(-r * 0.2, r * 0.06),
				m + Vector2(-r * 0.24, r * 0.5), m + Vector2(-r * 0.44, r * 0.42)]), g)
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(r * 0.46, r * 0.06), m + Vector2(r * 0.2, r * 0.06),
				m + Vector2(r * 0.24, r * 0.5), m + Vector2(r * 0.44, r * 0.42)]), g)
			ci.draw_arc(m + Vector2(0, r * 0.08), r * 0.58, PI * 1.15, PI * 1.85, 16, Color(qc.lightened(0.15), 1.0), w * 1.6, true)
		"arms":   # an arm guard: a tapered sleeve, its bands
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.3, -r * 0.52), m + Vector2(r * 0.3, -r * 0.52),
				m + Vector2(r * 0.22, r * 0.52), m + Vector2(-r * 0.22, r * 0.52)]), g)
			for t in [-0.3, 0.05, 0.38]:
				ci.draw_line(m + Vector2(-r * 0.3, r * t), m + Vector2(r * 0.3, r * t), Color(qc.darkened(0.25), 1.0), w * 0.8, true)
		"shield":   # an energy shield: a round field, its rings, the emitter in its middle
			ci.draw_arc(m, r * 0.5, 0, TAU, 32, g, w * 1.2, true)
			ci.draw_arc(m, r * 0.32, 0, TAU, 28, Color(qc.lightened(0.25), 0.9), w * 0.8, true)
			ci.draw_circle(m, r * 0.14, g, true, -1.0, true)
		"mod":   # a cog
			for k in 8:
				var a := TAU * k / 8.0
				ci.draw_line(m + Vector2.from_angle(a) * r * 0.3, m + Vector2.from_angle(a) * r * 0.56, g, w * 1.5, true)
			ci.draw_circle(m, r * 0.4, g, true, -1.0, true)
			ci.draw_circle(m, r * 0.16, Color(qc.darkened(0.7), 1.0), true, -1.0, true)
		"armour", "internal":   # a shield, its boss
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.46, -r * 0.48), m + Vector2(r * 0.46, -r * 0.48),
				m + Vector2(r * 0.46, r * 0.08), m + Vector2(0, r * 0.6), m + Vector2(-r * 0.46, r * 0.08)]), g)
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.24, -r * 0.26), m + Vector2(r * 0.24, -r * 0.26),
				m + Vector2(r * 0.24, r * 0.02), m + Vector2(0, r * 0.3), m + Vector2(-r * 0.24, r * 0.02)]), Color(qc.darkened(0.25), g.a))
		"core":   # a reactor: its ring, the fire in it
			ci.draw_arc(m, r * 0.46, 0, TAU, 28, g, w * 1.2, true)
			ci.draw_circle(m, r * 0.22, Color(qc.lightened(0.2), 1.0), true, -1.0, true)
			for k in 4:
				var a := PI * 0.25 + k * PI * 0.5
				ci.draw_line(m + Vector2.from_angle(a) * r * 0.5, m + Vector2.from_angle(a) * r * 0.66, g, w, true)
		_:   # passive, utility: a chip
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -r * 0.56), m + Vector2(r * 0.5, 0), m + Vector2(0, r * 0.56),
				m + Vector2(-r * 0.5, 0)]), g)
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -r * 0.26), m + Vector2(r * 0.23, 0), m + Vector2(0, r * 0.26),
				m + Vector2(-r * 0.23, 0)]), Color(qc.darkened(0.25), g.a))
	draw_tag(ci, id, rect)


## The quality's letter, on a tag of its colour, in the icon's upper right corner.
static func draw_tag(ci: CanvasItem, id: String, rect: Rect2) -> void:
	var c := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.5
	var qc: Color = QUALITY_COLORS[quality(id)]
	var font := ThemeDB.fallback_font
	var fs := maxi(Settings.MIN_FONT, int(minf(r * 0.42, 24.0)))
	var letter: String = QUALITY[quality(id)]
	var tag := c + Vector2(r * 0.64, -r * 0.64)
	var q := minf(r * 0.3, 17.0)   # (a dark cut plate, its edge and letter in the quality's colour)
	var plate := PackedVector2Array([tag + Vector2(-q * 0.5, -q), tag + Vector2(q, -q), tag + Vector2(q, q * 0.5), tag + Vector2(q * 0.5, q), tag + Vector2(-q, q), tag + Vector2(-q, -q * 0.5)])
	ci.draw_colored_polygon(plate, Color(0.05, 0.035, 0.025, 0.92))
	plate.append(plate[0])
	ci.draw_polyline(plate, qc, maxf(1.0, r * 0.035), true)
	var tw := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, tag + Vector2(-tw * 0.5, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, qc)
