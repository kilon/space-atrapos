extends RefCounted
## Ammunition (the user, 2026-12-17: "npcs and player guns use ammo, npcs carry that ammo for the gun they are using and
## consume it, if they die they drop it as loot for whatever remains, each weapon used difirent kind of ammo"):
## - each gun kind its own ammo item, a magazine of so many rounds and a reload time (OF); a round is one item;
## - you: the rounds in your inventory (never the ship's hold) are your reserve; the magazine in the gun (PlayerData meta
##   "ammo": {"mags": {weapon id: rounds}}, saved) empties a round a shot and is reloaded from the reserve by itself when
##   it's empty or on R (its reload time; nothing fires meanwhile) - out of the inventory alone: none there, the gun runs dry; shown by the ammo panel (ammo_panel.gd, bottom right);
## - NPCs: a fighter carries rounds for its own gun (metas "ammo_id", "ammo" reserve, "mag"), fires them, reloads, and
##   runs dry; what's left is on its body as loot (CosmosLoot).
## Melee weapons and bows take none. No class_name: loaded by path (live code).

## gun kind -> [ammo item, rounds a magazine, reload s]
const OF := {
	"laser_rifle": ["rifle_charges", 30, 1.6],
	"pulse_carbine": ["pulse_cells", 36, 1.5],
	"plasma_rifle": ["plasma_canisters", 20, 2.0],
	"rail_rifle": ["rail_slugs", 6, 2.4],
	"cryo_rifle": ["cryo_cartridges", 24, 1.8],
	"bolt_pistol": ["bolt_rounds", 12, 1.2],
	"plasma_pistol": ["plasma_cells", 10, 1.3],
	"marksman_rifle": ["ammunition", 5, 2.2],
}
const DEFAULT_KIND := "laser_rifle"   # (a gun with no kind of its own - an NPC's plain "rifle": the laser rifle's)
## The new ammo items (the others - rifle charges, plasma canisters, ammunition - are trade goods already).
const NEW_ITEMS := {
	"pulse_cells": {"name": "Pulse Cells", "kind": "ammo", "value": 2, "price": 4,
		"desc": "Stacked capacitor cells for the Pulse Carbine: one a shot, 36 a magazine."},
	"rail_slugs": {"name": "Rail Slugs", "kind": "ammo", "value": 6, "price": 12,
		"desc": "Ferrous slugs for the Rail Rifle: one a shot, 6 a magazine."},
	"cryo_cartridges": {"name": "Cryo Cartridges", "kind": "ammo", "value": 3, "price": 6,
		"desc": "Supercooled gas cartridges for the Cryo Rifle: one a shot, 24 a magazine."},
	"bolt_rounds": {"name": "Bolt Rounds", "kind": "ammo", "value": 2, "price": 3,
		"desc": "Short energy bolts for the Bolt Pistol: one a shot, 12 a magazine."},
	"plasma_cells": {"name": "Plasma Cells", "kind": "ammo", "value": 3, "price": 5,
		"desc": "Small plasma cells for the Plasma Pistol: one a shot, 10 a magazine."},
}
const NPC_MAGS := [3, 6]       # magazines a fighter carries (besides the one in its gun)
const DROP_MAGS := [4, 7]      # magazines dropped with a gun a body leaves (2026-12-22: "in a considerable quantity")
const START_MAGS := 4          # magazines of your gun's ammo you're given the first time (a game from before ammo)


## The new items in the catalogue (a game running since before them: added live).
static func register() -> void:
	for id in NEW_ITEMS:
		if not Items.ITEMS.has(id):
			Items.ITEMS[id] = NEW_ITEMS[id]


## A gun's [ammo id, magazine, reload s] by its gear id or kind ([] - none: melee, a bow, not a gun).
static func spec(weapon: String) -> Array:
	var kind := Gear.kind_of(weapon) if weapon.contains(":") else weapon
	if kind == "rifle" or kind == "":
		kind = DEFAULT_KIND
	if not OF.has(kind):
		return []
	return OF[kind]


# --- You ---------------------------------------------------------------------------------------------------------------

static func _state(data: Node) -> Dictionary:
	if not data.has_meta("ammo"):
		data.set_meta("ammo", {"mags": {}})
	return data.get_meta("ammo")


## Your rounds of `ammo_id` not in the gun: the ones in your inventory (the user, 2026-12-17: "weapons consume ammo
## located in the inventory of none exists then the weapon will run out of bullets") - never the ship's hold.
static func reserve(data: Node, ammo_id: String) -> int:
	return int(data.carried.get(ammo_id, 0))


static func _take(data: Node, ammo_id: String, n: int) -> int:
	var got := 0
	for inv: Dictionary in [data.carried]:
		var k := mini(n - got, int(inv.get(ammo_id, 0)))
		if k > 0:
			Inventory.take(inv, ammo_id, k)
			got += k
	return got


## The worn gun's id ("" - none, or not a gun).
static func gun_of(data: Node) -> String:
	if data == null or not data.get("loadout") is Dictionary:
		return ""
	var wid := str(data.loadout.get("weapon", ""))
	return wid if not spec(wid).is_empty() else ""


## The rounds in your gun's magazine (its first look: a full one, out of the reserve).
static func loaded(data: Node, wid: String) -> int:
	var mags: Dictionary = _state(data)["mags"]
	if not mags.has(wid):
		var sp := spec(wid)
		if sp.is_empty():
			return 0
		if not bool(_state(data).get("seeded", false)):   # (a game from before ammo: a few magazines to start with)
			_state(data)["seeded"] = true
			data.carried[str(sp[0])] = int(data.carried.get(str(sp[0]), 0)) + int(sp[1]) * START_MAGS
		mags[wid] = _take(data, str(sp[0]), int(sp[1]))
	return int(mags[wid])


## A shot from your gun: a round out of its magazine (true) - or none (false: empty, or reloading; an empty magazine
## starts its reload from the reserve). `w`: the walker (its "reload" meta: [weapon id, ends at s]).
static func shoot(data: Node, w: Node) -> bool:
	register()
	var wid := gun_of(data)
	if wid == "":
		return true   # (not a gun - a labrys, a spear, a bow: no ammo)
	tick(data, w)
	if reloading(w):
		return false
	var n := loaded(data, wid)
	if n <= 0:
		_start_reload(data, w, wid)
		return false
	(_state(data)["mags"] as Dictionary)[wid] = n - 1
	if n - 1 <= 0:
		_start_reload(data, w, wid)
	return true


## R (the "reload" key): the magazine topped up from the reserve now - false when it's full, already reloading, not a
## gun, or nothing's left to load.
static func reload_now(data: Node, w: Node) -> bool:
	register()
	var wid := gun_of(data)
	if wid == "" or w == null or reloading(w):
		return false
	var sp := spec(wid)
	if loaded(data, wid) >= int(sp[1]):
		return false
	_start_reload(data, w, wid)
	return reloading(w)


static func reloading(w: Node) -> bool:
	return w != null and w.has_meta("reload") and Time.get_ticks_msec() / 1000.0 < float((w.get_meta("reload") as Array)[1])


## How far the reload is (0..1; -1 not reloading).
static func reload_k(w: Node) -> float:
	if w == null or not w.has_meta("reload"):
		return -1.0
	var r: Array = w.get_meta("reload")
	var sp := spec(str(r[0]))
	var t := float(sp[2]) if not sp.is_empty() else 1.5
	return clampf(1.0 - (float(r[1]) - Time.get_ticks_msec() / 1000.0) / t, 0.0, 1.0)


static func _start_reload(data: Node, w: Node, wid: String) -> void:
	var sp := spec(wid)
	if sp.is_empty() or reserve(data, str(sp[0])) <= 0 or w == null or reloading(w):
		return
	w.set_meta("reload", [wid, Time.get_ticks_msec() / 1000.0 + float(sp[2])])


## Each frame (the ammo panel's): a reload that's done fills the magazine.
static func tick(data: Node, w: Node) -> void:
	if w == null or not w.has_meta("reload"):
		return
	var r: Array = w.get_meta("reload")
	if Time.get_ticks_msec() / 1000.0 < float(r[1]):
		return
	w.remove_meta("reload")
	var wid := str(r[0])
	var sp := spec(wid)
	if sp.is_empty() or wid != gun_of(data):
		return
	var mags: Dictionary = _state(data)["mags"]
	var have := int(mags.get(wid, 0))
	mags[wid] = have + _take(data, str(sp[0]), int(sp[1]) - have)


# --- NPCs --------------------------------------------------------------------------------------------------------------

## A fighter's rounds for its own gun (made the first time: a magazine in it and NPC_MAGS more).
static func npc_ensure(n: Node) -> void:
	if n.has_meta("ammo_id") or str(n.get("weapon")) not in ["rifle", "pistol"]:
		return
	var kw := str((n.get_meta("kit", {}) as Dictionary).get("weapon", ""))
	var sp := spec(kw if kw != "" else "rifle")
	if sp.is_empty():
		return
	var mags := NPC_MAGS[0] + int(hash(n.get_instance_id()) % (NPC_MAGS[1] - NPC_MAGS[0] + 1))
	n.set_meta("ammo_id", str(sp[0]))
	n.set_meta("mag_size", int(sp[1]))
	n.set_meta("mag", int(sp[1]))
	n.set_meta("ammo", int(sp[1]) * mags)
	n.set_meta("reload_s", float(sp[2]))


## An NPC's shot: a round out (true), or none - reloading, or dry (false).
static func npc_shoot(n: Node) -> bool:
	register()
	npc_ensure(n)
	if not n.has_meta("ammo_id"):
		return true   # (a bow, a labrys, a beast: no ammo)
	var now := Time.get_ticks_msec() / 1000.0
	if now < float(n.get_meta("reload_at", 0.0)):
		return false
	var m := int(n.get_meta("mag", 0))
	if m <= 0:
		var res := int(n.get_meta("ammo", 0))
		if res <= 0:
			return false   # (dry)
		var k := mini(res, int(n.get_meta("mag_size", 30)))
		n.set_meta("ammo", res - k)
		n.set_meta("mag", k)
		n.set_meta("reload_at", now + float(n.get_meta("reload_s", 1.6)))
		return false
	n.set_meta("mag", m - 1)
	return true


## Out of rounds altogether.
static func npc_dry(n: Node) -> bool:
	return n.has_meta("ammo_id") and int(n.get_meta("mag", 0)) <= 0 and int(n.get_meta("ammo", 0)) <= 0


## What's left on a body: {ammo id: rounds} ({} none) - taken off it.
static func npc_loot(n: Node) -> Dictionary:
	register()
	npc_ensure(n)   # (killed before its first shot: it carried its rounds all the same)
	if not n.has_meta("ammo_id"):
		return {}
	var left := int(n.get_meta("mag", 0)) + int(n.get_meta("ammo", 0))
	n.set_meta("mag", 0)
	n.set_meta("ammo", 0)
	return {str(n.get_meta("ammo_id")): left} if left > 0 else {}


## The guns among a body's loot (item id -> how many) given their ammunition: DROP_MAGS magazines each, over what it had
## left - never a gun without rounds for it. Changes `out`.
static func with_guns(out: Dictionary, rng: RandomNumberGenerator) -> void:
	register()
	for id: String in out.keys():
		if not Gear.is_gear(id):
			continue
		var kind := Gear.kind_of(id)
		if not OF.has(kind):
			continue   # (armour, a blade, a bow)
		var sp: Array = OF[kind]
		out[sp[0]] = int(out.get(sp[0], 0)) + int(sp[1]) * rng.randi_range(DROP_MAGS[0], DROP_MAGS[1]) * maxi(int(out[id]), 1)
