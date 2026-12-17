extends RefCounted
## A pirate camp's stash: its crates hold its loot - drachmas, rifle charges, salvage, trade goods (the camp record's
## "stash": item id -> how many, "credits" the drachmas). Stand at one of the camp's crates and click: the stash comes out
## of it as loot (CosmosLoot) and the stash is empty. Reinforcements refill it slowly - each recruit brings a share
## (PirateEmpire calls bring()); a camp settled again starts with a fresh one. The user, 2026-12-17: "the camp has loot
## crates with loot inside that can be looted including dracmas, that loot is slowly replenished by reinforcements".
## No class_name: loaded by path (live code). Called from Cosmos.terminal_here / use_terminal (cw_life.gd).

const REACH := 2.4                 # m from a crate's middle (flat, camp-local): within reach
const START_CREDITS := [150, 400]  # a camp's first stash's drachmas (also a camp settled again)
const PER_RECRUIT := [25, 70]      # drachmas each recruit brings
const CAP_CREDITS := 900           # a stash holds at most this many drachmas...
const CAP_ITEMS := 14              # ...and this many things
const GOODS := ["scrap_electronics", "capacitors", "targeting_scopes", "iron_ore", "copper_ore", "wine", "olive_oil", "figs"]
const PE := "res://scripts/sim/pirate_empire.gd"


## The stash of camp record `c` (made the first time: a starting stash from the camp's key).
static func of(c: Dictionary) -> Dictionary:
	if not c.has("stash"):
		var r := RandomNumberGenerator.new()
		r.seed = hash([str(c.get("key", "")), "stash"])
		c["stash"] = {}
		_fill(c["stash"], r, r.randi_range(START_CREDITS[0], START_CREDITS[1]), 3 + r.randi_range(0, 3))
	return c["stash"]


## Reinforcements in (`n` recruits): the stash refilled by their share, up to its caps.
static func bring(c: Dictionary, n: int, r: RandomNumberGenerator) -> void:
	var st := of(c)
	for i in n:
		_fill(st, r, r.randi_range(PER_RECRUIT[0], PER_RECRUIT[1]), 1 if r.randf() < 0.7 else 0)


## A camp settled again: a fresh stash.
static func fresh(c: Dictionary, r: RandomNumberGenerator) -> void:
	c["stash"] = {}
	_fill(c["stash"], r, r.randi_range(START_CREDITS[0], START_CREDITS[1]), 3 + r.randi_range(0, 3))


static func _fill(st: Dictionary, r: RandomNumberGenerator, credits: int, things: int) -> void:
	st["credits"] = mini(CAP_CREDITS, int(st.get("credits", 0)) + credits)
	for k in things:
		var n := 0
		for id in st:
			if id != "credits":
				n += int(st[id])
		if n >= CAP_ITEMS:
			return
		var id: String = "rifle_charges" if r.randf() < 0.4 else GOODS[r.randi() % GOODS.size()]
		if Items.exists(id):
			st[id] = int(st.get(id, 0)) + (r.randi_range(1, 3) if id == "rifle_charges" else 1)


## The camp crate in your reach: [camp node, camp record, crate's camp-local point] - or [].
static func _crate_near(cosmos: Node) -> Array:
	var w = cosmos.get("walker")
	if w == null or not is_instance_valid(w) or w.get("deck") != null or w.get("planet") == null:
		return []
	var pl: Node = w.get("planet")
	for cn in cosmos.get_tree().get_nodes_in_group("pirate_camp"):
		if not is_instance_valid(cn) or cn.get_parent() != pl:
			continue
		var lay: Dictionary = cn.get_meta("layout", {})
		var lp: Vector3 = (cn as Node3D).to_local((w as Node3D).global_position)
		if Vector2(lp.x, lp.z).length() > float(lay.get("radius", 60.0)) + 4.0 or absf(lp.y) > 8.0:
			continue
		for o: Dictionary in lay.get("props", []):
			if str(o.get("kind", "")) != "crate":
				continue
			var p: Vector3 = o["pos"]
			if Vector2(lp.x - p.x, lp.z - p.z).length() < REACH:
				var key := str(cn.get_meta("camp_key", ""))
				var c: Dictionary = (load(PE) as GDScript).camps().get(key, {})
				if c.is_empty():
					return []
				return [cn, c, Vector3(p.x, lp.y, p.z)]
	return []


## Cosmos.terminal_here's: a camp crate in reach - "Open the crate" (or that it's empty).
static func prompt(cosmos: Node) -> Array:
	var cr := _crate_near(cosmos)
	if cr.is_empty():
		return []
	var st := of(cr[1])
	var any := false
	for id in st:
		if int(st[id]) > 0:
			any = true
	return ["Open the pirates' crate", "stash"] if any else ["The crate is empty", "stash_empty"]


## Cosmos.use_terminal's: the crate opened - its stash out as loot beside it, the stash emptied.
static func open(cosmos: Node, id: String) -> void:
	if id != "stash":
		return
	var cr := _crate_near(cosmos)
	if cr.is_empty():
		return
	var st := of(cr[1])
	var out := {}
	for k in st:
		if int(st[k]) > 0:
			out[k] = int(st[k])
	if out.is_empty():
		return
	cr[1]["stash"] = {}
	var cn: Node3D = cr[0]
	var pl: CosmosPlanet = cn.get_parent()
	var at: Vector3 = cn.to_global(cr[2])
	var up := pl.dir_world(pl.to_local(at).normalized()) if pl.has_method("dir_world") else cn.global_basis.y
	CosmosLoot.of(cosmos).drop(pl, at + up * 0.9, up, "the pirates' crate", out, CosmosLoot.LAST, 1.0, pl)
