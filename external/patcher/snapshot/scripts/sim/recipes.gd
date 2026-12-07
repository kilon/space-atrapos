extends RefCounted
## The automaton's recipes - the Automaton's RECIPES tab (recipes_page.gd): what
## it learns to make and to cast. A recipe takes materials from your inventory
## (minerals, metals, components, hides: Items, Mining, Industry's goods) and,
## from its level on (the automaton's level: Skills - fighting earns it, and
## every recipe made a little), makes its target:
##   "spell"  - learns a spell (Skills' arcana, cast from the toolbar: spell_caster.gd) - once; it goes on a free
##              toolbar slot and into the Spell Book (the SPELLS tab), where skill points raise it;
##   "weapon" - makes an automaton weapon (Gear.FOOT kind, at the recipe's quality) - again whenever you like;
##   "armour" - makes an armour set (Gear's ARMOUR_SETS: every piece of it) - again whenever you like.
## A recipe whose target the game doesn't have (yet) is skipped - shown greyed, never made.
## Kept with the player (PlayerData meta "recipes", saved as "recipes"): {"made": {recipe id: times}}.
## No class_name (loaded by path: the game hot-reloads it).
##   var R = load("res://scripts/sim/recipes.gd"); R.make(data, "chain_lightning")

const KINDS := ["spell", "weapon", "armour"]
const KIND_NAMES := {"spell": "Spells", "weapon": "Weapons", "armour": "Armour sets"}
const KIND_COLORS := {"spell": Color(0.55, 0.75, 1.0), "weapon": Color(1.0, 0.62, 0.3), "armour": Color(0.95, 0.82, 0.45)}
const XP_MAKE := 12        # experience for making a recipe the first time (again: a third of it)

## id -> {kind, target (a Skills id / a Gear.FOOT kind / an ARMOUR_SETS set), level, cost {item: n}, quality (weapons)}
const RECIPES := {
	# Spells (Skills' arcana)
	"chain_lightning": {"kind": "spell", "target": "chain_lightning", "level": 1, "cost": {"copper_ore": 6, "silver_ore": 2, "capacitors": 1}},
	"phlox": {"kind": "spell", "target": "phlox", "level": 1, "cost": {"sulphur": 8, "obsidian": 2, "coolant": 1}},
	"lance": {"kind": "spell", "target": "lance", "level": 2, "cost": {"glass": 3, "silver_ore": 3, "optic_fibre": 2}},
	"aegis": {"kind": "spell", "target": "aegis", "level": 3, "cost": {"titanium_ore": 6, "silver_ore": 3, "reactor_coils": 1}},
	"keraunos": {"kind": "spell", "target": "keraunos", "level": 4, "cost": {"copper_ore": 10, "gold_ore": 2, "capacitors": 3}},
	# Weapons (Gear.FOOT kinds)
	"bolt_pistol": {"kind": "weapon", "target": "bolt_pistol", "level": 1, "cost": {"iron_ore": 8, "copper_ore": 3, "circuit_boards": 1}},
	"labrys": {"kind": "weapon", "target": "labrys", "level": 1, "cost": {"bronze_ingots": 4, "iron_ore": 4}},
	"dory_spear": {"kind": "weapon", "target": "dory_spear", "level": 1, "cost": {"bronze_ingots": 2, "iron_ore": 6, "raw_hide": 1}},
	"pulse_carbine": {"kind": "weapon", "target": "pulse_carbine", "level": 2, "cost": {"iron_ore": 8, "copper_ore": 4, "capacitors": 1}},
	"plasma_pistol": {"kind": "weapon", "target": "plasma_pistol", "level": 2, "cost": {"titanium_ore": 4, "cobalt": 2, "capacitors": 1}},
	"cryo_rifle": {"kind": "weapon", "target": "cryo_rifle", "level": 3, "cost": {"titanium_ore": 4, "ice": 10, "coolant": 3, "capacitors": 1}},
	"plasma_rifle": {"kind": "weapon", "target": "plasma_rifle", "level": 3, "cost": {"titanium_ore": 6, "cobalt": 3, "capacitors": 2}},
	"marksman_rifle": {"kind": "weapon", "target": "marksman_rifle", "level": 3, "cost": {"iron_ore": 10, "glass": 2, "optic_fibre": 1, "bearings": 1}},
	"storm_labrys": {"kind": "weapon", "target": "storm_labrys", "level": 4, "cost": {"bronze_ingots": 4, "capacitors": 2, "orichalcum": 2}},
	"lightning_spear": {"kind": "weapon", "target": "lightning_spear", "level": 4, "cost": {"bronze_ingots": 3, "capacitors": 3, "orichalcum": 2}},
	"rail_rifle": {"kind": "weapon", "target": "rail_rifle", "level": 5, "cost": {"titanium_ore": 8, "reactor_coils": 2, "processors": 1}},
	# Armour sets (Gear's ARMOUR_SETS)
	"hoplite": {"kind": "armour", "target": "hoplite", "level": 2, "cost": {"bronze_ingots": 8, "raw_hide": 4, "rivets": 8}},
	"myrmidon": {"kind": "armour", "target": "myrmidon", "level": 3, "cost": {"titanium_ore": 8, "hull_plates": 3, "servos": 2}},
	"argonaut": {"kind": "armour", "target": "argonaut", "level": 5, "cost": {"orichalcum": 4, "gold_ore": 4, "reactor_coils": 2, "processors": 1}},
}
const ORDER := ["chain_lightning", "phlox", "lance", "aegis", "keraunos",
	"bolt_pistol", "labrys", "dory_spear", "pulse_carbine", "plasma_pistol", "cryo_rifle", "plasma_rifle", "marksman_rifle",
	"storm_labrys", "lightning_spear", "rail_rifle",
	"hoplite", "myrmidon", "argonaut"]


# --- The game's things a recipe makes ----------------------------------------------------

## Gear's armour sets (set id -> its pieces), {} while gear.gd has none: read, not named (a missing const
## must not stop this script compiling).
static func armour_sets() -> Dictionary:
	var m: Dictionary = (load("res://scripts/sim/gear.gd") as Script).get_script_constant_map()
	return m.get("ARMOUR_SETS", {}) if m.get("ARMOUR_SETS") is Dictionary else {}


## An armour set's pieces as item ids ("gear:<kind>:0" for a bare kind).
static func set_items(set_id: String) -> Array:
	var out: Array = []
	for it in armour_sets().get(set_id, []):
		var id := str(it)
		out.append(id if id.begins_with(Gear.PREFIX) else Gear.item_id(id, 0))
	return out


## Whether the game has what recipe `id` makes (a spell, a weapon kind, an armour set and its pieces).
static func target_exists(id: String) -> bool:
	var r: Dictionary = RECIPES.get(id, {})
	if r.is_empty():
		return false
	var t := str(r["target"])
	match str(r["kind"]):
		"spell":
			return Skills.SKILLS.has(t)
		"weapon":
			return Gear.FOOT.has(t) and str(Gear.FOOT[t].get("slot", "")) == "weapon"
		"armour":
			var items := set_items(t)
			return not items.is_empty() and items.all(func(x): return not Gear.parse(str(x)).is_empty())
	return false


## What it makes, by name: the spell's, the weapon's, the set's.
static func title(id: String) -> String:
	var r: Dictionary = RECIPES.get(id, {})
	if r.is_empty():
		return id
	var t := str(r["target"])
	match str(r["kind"]):
		"spell":
			return str(Skills.SKILLS[t]["name"]) if Skills.SKILLS.has(t) else t.capitalize()
		"weapon":
			return str(Gear.FOOT[t]["name"]) if Gear.FOOT.has(t) else t.capitalize()
	return "%s Armour" % t.capitalize()


## Its lines for the tab: what it makes, and what that does.
static func describe(id: String) -> String:
	var r: Dictionary = RECIPES.get(id, {})
	if r.is_empty():
		return ""
	var t := str(r["target"])
	if not target_exists(id):
		return "Not in the game yet."
	match str(r["kind"]):
		"spell":
			var s: Dictionary = Skills.SKILLS[t]
			return "%s\nAether %d  ·  cooldown %s s" % [s["desc"], roundi(Skills.stamina(t) * 3.0), str(snappedf(Skills.cooldown(t, 1), 0.1)).trim_suffix(".0")]
		"weapon":
			return Gear.describe(Gear.item_id(t, quality(id)))
	var names := PackedStringArray()
	for it in set_items(t):
		names.append(Gear.title(str(it)))
	return "A full set: " + ", ".join(names) + "."


static func quality(id: String) -> int:
	return int(RECIPES.get(id, {}).get("quality", 0))


## What recipe `id` costs: {item: n}.
static func cost(id: String) -> Dictionary:
	return RECIPES.get(id, {}).get("cost", {})


# --- The player's ------------------------------------------------------------------------

## The player's recipes made: {recipe id: times} (PlayerData meta "recipes" - made the first time).
static func made(data: Object) -> Dictionary:
	var st = data.get_meta("recipes") if data.has_meta("recipes") else null
	if not st is Dictionary or not st.get("made") is Dictionary:
		st = {"made": {}}
		data.set_meta("recipes", st)
	return st["made"]


static func times(data: Object, id: String) -> int:
	return int(made(data).get(id, 0))


## A saved "recipes" made safe (PlayerData.load_save_data): unknown recipes dropped; none - empty.
static func clean(d: Variant) -> Dictionary:
	var out := {}
	if d is Dictionary and d.get("made") is Dictionary:
		for k in d["made"]:
			if RECIPES.has(str(k)) and int(d["made"][k]) > 0:
				out[str(k)] = int(d["made"][k])
	return {"made": out}


## The automaton's level, experience and spells (PlayerData.skills: Skills' shape), made the first time - empty:
## no spell until a recipe teaches it.
static func book(data: Object) -> Dictionary:
	var st = data.get("skills")
	if not st is Dictionary or not st.get("ranks") is Dictionary:
		st = {"level": 1, "xp": 0, "points": 0, "ranks": {}}
		data.set("skills", st)
	return st


static func level(data: Object) -> int:
	return int(book(data).get("level", 1))


static func spell_rank(data: Object, spell: String) -> int:
	return int(book(data)["ranks"].get(spell, 0))


## Experience earned (a kill, a recipe made): Skills.add_xp on the player's book - the levels gained (a skill point each).
static func gain_xp(data: Object, n: int) -> int:
	return Skills.add_xp({"skills": book(data)}, n)


## Whether the materials are there: {item: [have, need]}.
static func have(data: Object, id: String) -> Dictionary:
	var out := {}
	var c := cost(id)
	for k in c:
		out[k] = [int(data.count(str(k))), int(c[k])]
	return out


## Why recipe `id` can't be made now ("" - it can).
static func cant_make(data: Object, id: String) -> String:
	var r: Dictionary = RECIPES.get(id, {})
	if r.is_empty():
		return "No such recipe."
	if not target_exists(id):
		return "Not in the game yet."
	if str(r["kind"]) == "spell" and spell_rank(data, str(r["target"])) > 0:
		return "Learned."
	if level(data) < int(r.get("level", 1)):
		return "Needs level %d." % int(r.get("level", 1))
	var short := PackedStringArray()
	var h := have(data, id)
	for k in h:
		if int(h[k][0]) < int(h[k][1]):
			short.append("%d %s" % [int(h[k][1]) - int(h[k][0]), Items.display_name(str(k))])
	if not short.is_empty():
		return "Short of " + ", ".join(short) + "."
	if str(r["kind"]) == "armour" and data.has_method("room_for"):
		for it in set_items(str(r["target"])):
			if data.room_for(str(it)) <= 0:
				return "No room in the hold."
	elif str(r["kind"]) == "weapon" and data.has_method("room_for") and data.room_for(Gear.item_id(str(r["target"]), quality(id))) <= 0:
		return "No room in the hold."
	return ""


## Makes recipe `id`: the materials taken, its target given (a spell learned and put on the toolbar, a weapon or
## an armour set's pieces into the inventory). What it gave: item ids, or the spell's "skill:<id>" - [] if it couldn't.
static func make(data: Object, id: String) -> Array:
	if cant_make(data, id) != "":
		return []
	var r: Dictionary = RECIPES[id]
	var c := cost(id)
	for k in c:
		data.remove_item(str(k), int(c[k]))
	var t := str(r["target"])
	var out: Array = []
	match str(r["kind"]):
		"spell":
			book(data)["ranks"][t] = maxi(1, spell_rank(data, t))
			var it := Skills.item_of(t)
			var bar: Array = data.toolbar_foot
			if not bar.has(it) and bar.has(""):
				bar[bar.find("")] = it
			out.append(it)
		"weapon":
			var it := Gear.item_id(t, quality(id))
			data.add_item(it, 1)
			out.append(it)
		"armour":
			for it in set_items(t):
				data.add_item(str(it), 1)
				out.append(str(it))
	var first := times(data, id) == 0
	made(data)[id] = times(data, id) + 1
	gain_xp(data, XP_MAKE if first else XP_MAKE / 3)
	if data.has_signal("changed"):
		data.changed.emit()
	return out


## Unlocked: made at least once (a spell: learned - so too one learned elsewhere, an older save's).
static func unlocked(data: Object, id: String) -> bool:
	var r: Dictionary = RECIPES.get(id, {})
	if not r.is_empty() and str(r["kind"]) == "spell":
		return spell_rank(data, str(r["target"])) > 0
	return times(data, id) > 0


## A spell's rank raised with a skill point (the Spell Book). True if it was.
static func raise_spell(data: Object, spell: String) -> bool:
	if cant_raise(data, spell) != "":
		return false
	var st := book(data)
	st["points"] = int(st["points"]) - 1
	st["ranks"][spell] = spell_rank(data, spell) + 1
	if data.has_signal("changed"):
		data.changed.emit()
	return true


## Why a spell can't be raised now ("" - it can).
static func cant_raise(data: Object, spell: String) -> String:
	var r := spell_rank(data, spell)
	if r <= 0:
		return "Learn it first: its recipe."
	if r >= Skills.MAX_RANK:
		return "At its highest rank."
	if int(book(data)["points"]) <= 0:
		return "No skill points - fight to earn a level."
	return ""
