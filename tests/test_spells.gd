extends TestCase
## The automaton's spells and recipes (the 3D game): recipes.gd - every recipe's target and materials in the game,
## made from the inventory (a spell learned and put on the toolbar, a weapon or an armour set's pieces given), gated
## by level, saved and loaded (an older save without them loads); spell_caster.gd - chain lightning leaping from
## the nearest enemy to the next (never a townsperson), weaker each leap, its aether and cooldown; the fireball's
## burst and burn, the lance's line, the Aegis Dome's soak; cast from the toolbar (ToolbarUse); the RECIPES and
## SPELLS tabs (their pages, the Automaton's bar).

const R := preload("res://scripts/sim/recipes.gd")
const CASTER := "res://scripts/world/player/spell_caster.gd"

const FAKE_BODY := """extends Node3D
var dead := false
var hp := 100.0
var max_hp := 100.0
var reach := 0.5
var role := "pirate"
var hits: Array = []
func up() -> Vector3:
	return Vector3.UP
func hurt(d: float, _from: Vector3) -> void:
	hits.append(d)
	hp -= d
	if hp <= 0.0:
		dead = true
"""

const FAKE_WALKER := """extends Node3D
var facing := Vector3(1, 0, 0)
var deck = null
var downed := false
func up() -> Vector3:
	return Vector3.UP
"""

const FAKE_COSMOS := """extends Node3D
var walker: Node3D
var creatures: Array = []
var npcs: Array = []
var world: Node3D
var hud2d = null
"""

var _old_data: Node = null


func _data() -> Node:
	return load("res://scripts/sim/player_data.gd").new()


func _script(src: String) -> GDScript:
	var g := GDScript.new()
	g.source_code = src
	g.reload()
	return g


func setup() -> void:
	_old_data = CosmosGame.data


func teardown() -> void:
	CosmosGame.data = _old_data


## A stand-in world: you at the origin facing +x, and pirates (or whoever) at `xs` m along x.
func _world(xs: Array, roles: Array = []) -> Dictionary:
	var c: Node3D = _script(FAKE_COSMOS).new()
	tree.root.add_child(c)
	c.world = Node3D.new()
	c.add_child(c.world)
	var w: Node3D = _script(FAKE_WALKER).new()
	c.world.add_child(w)
	c.walker = w
	var body := _script(FAKE_BODY)
	var foes: Array = []
	for i in xs.size():
		var f: Node3D = body.new()
		if i < roles.size():
			f.role = roles[i]
		c.world.add_child(f)
		f.global_position = Vector3(float(xs[i]), 0, 0)
		c.npcs.append(f)
		foes.append(f)
	return {"c": c, "w": w, "foes": foes}


func _learn(pd: Node, spell: String, rank := 1) -> void:
	R.book(pd)["ranks"][spell] = rank


func _give(pd: Node, id: String) -> void:
	for k in R.cost(id):
		pd.add_item(str(k), int(R.cost(id)[k]))


# --- Recipes ----------------------------------------------------------------------------

func test_every_recipe_makes_something_the_game_has() -> void:
	check_eq(R.ORDER.size(), R.RECIPES.size(), "every recipe in the tab's order")
	for id in R.ORDER:
		var r: Dictionary = R.RECIPES[id]
		check(r["kind"] in R.KINDS, "%s: a spell, a weapon or an armour set" % id)
		check(R.target_exists(id), "%s: its %s '%s' is in the game" % [id, r["kind"], r["target"]])
		check(not R.cost(id).is_empty(), "%s: takes materials" % id)
		for k in R.cost(id):
			check(Items.exists(str(k)), "%s: its material %s is an item of the game" % [id, k])
	var spells: Array = R.ORDER.filter(func(i): return R.RECIPES[i]["kind"] == "spell").map(func(i): return R.RECIPES[i]["target"])
	var C: GDScript = load(CASTER)
	for s in C.CASTABLE:
		check(spells.has(s), "a recipe teaches %s" % s)
	for want in ["bolt_pistol", "plasma_pistol", "marksman_rifle", "labrys", "storm_labrys", "dory_spear", "lightning_spear",
			"laser_rifle", "pulse_carbine", "plasma_rifle", "rail_rifle", "cryo_rifle"]:
		if want != "laser_rifle":   # (the one you start with)
			check(R.RECIPES.has(want), "a recipe for the %s" % want)
	for want in ["hoplite", "myrmidon", "argonaut"]:
		check(R.RECIPES.has(want) and R.RECIPES[want]["kind"] == "armour", "a recipe for the %s armour" % want)


func test_a_spell_recipe_learns_it_and_puts_it_on_the_toolbar() -> void:
	var pd := _data()
	check(R.cant_make(pd, "chain_lightning").begins_with("Short of"), "no materials: can't (%s)" % R.cant_make(pd, "chain_lightning"))
	check(R.make(pd, "chain_lightning").is_empty(), "...and nothing made")
	_give(pd, "chain_lightning")
	check_eq(R.cant_make(pd, "chain_lightning"), "", "the materials there: it can")
	var got := R.make(pd, "chain_lightning")
	check_eq(got, ["skill:chain_lightning"], "it gives the spell")
	check_eq(R.spell_rank(pd, "chain_lightning"), 1, "learned: rank 1")
	check(pd.toolbar_foot.has("skill:chain_lightning"), "on a free slot of the automaton's toolbar")
	check_eq(Inventory.toolbar_kind("skill:chain_lightning", true), "skill", "a spell on the toolbar")
	for k in R.cost("chain_lightning"):
		check_eq(pd.count(str(k)), 0, "its %s taken" % k)
	check(R.unlocked(pd, "chain_lightning"), "unlocked")
	check_eq(R.cant_make(pd, "chain_lightning"), "Learned.", "a spell's learned once")
	check(int(R.book(pd)["xp"]) > 0, "making it earned experience")
	pd.free()


func test_level_gates_and_experience() -> void:
	var pd := _data()
	_give(pd, "keraunos")
	check(R.cant_make(pd, "keraunos").begins_with("Needs level"), "a level 4 recipe at level 1: refused")
	var gained := R.gain_xp(pd, 5000)
	check(gained >= 3 and R.level(pd) >= 4, "fighting raises the level (%d)" % R.level(pd))
	check_eq(int(R.book(pd)["points"]), gained, "a skill point a level")
	check_eq(R.cant_make(pd, "keraunos"), "", "...then it can")
	check(not R.make(pd, "keraunos").is_empty(), "made")
	check(R.raise_spell(pd, "keraunos"), "a skill point raises the spell")
	check_eq(R.spell_rank(pd, "keraunos"), 2, "rank 2")
	check(not R.raise_spell(pd, "lance"), "a spell not learned can't be raised")
	pd.free()


func test_weapons_and_armour_sets_go_into_the_inventory() -> void:
	var pd := _data()
	R.gain_xp(pd, 100000)
	for id in R.ORDER:
		var r: Dictionary = R.RECIPES[id]
		if r["kind"] == "spell":
			continue
		if not R.target_exists(id):
			check(not R.cant_make(pd, id).is_empty() and R.make(pd, id).is_empty(), "%s: not in the game yet - greyed, never made" % id)
			continue
		pd.items.clear()   # (room in the hold for what's made)
		_give(pd, id)
		var got := R.make(pd, id)
		check(not got.is_empty(), "%s made (%s)" % [id, R.cant_make(pd, id)])
		for it in got:
			check(pd.count(str(it)) >= 1, "%s: %s in the inventory" % [id, it])
		if r["kind"] == "weapon":
			check_eq(Gear.slot_of(str(got[0])), "weapon", "%s: a weapon for the automaton" % id)
		else:
			check_eq(got.size(), R.set_items(str(r["target"])).size(), "%s: every piece of the set" % id)
		_give(pd, id)
		check(not R.make(pd, id).is_empty() and R.times(pd, id) == 2, "%s: made again" % id)
	pd.free()


func test_saved_and_loaded_and_older_saves() -> void:
	var pd := _data()
	_give(pd, "chain_lightning")
	R.make(pd, "chain_lightning")
	if R.target_exists("labrys"):
		_give(pd, "labrys")
		R.make(pd, "labrys")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(pd.get_save_data()))
	check(saved.has("recipes"), "the recipes made are saved")
	var pd2 := _data()
	pd2.load_save_data(saved)
	check_eq(R.spell_rank(pd2, "chain_lightning"), 1, "the spell learned, loaded back")
	check_eq(R.times(pd2, "chain_lightning"), 1, "the recipe made, loaded back")
	if R.target_exists("labrys"):
		check_eq(R.times(pd2, "labrys"), 1, "the weapon's recipe too")
	check(pd2.toolbar_foot.has("skill:chain_lightning"), "the spell's slot loaded back")
	var old := saved.duplicate(true)
	old.erase("recipes")
	old.erase("skills")
	old["recipes_typo"] = 1
	var pd3 := _data()
	pd3.load_save_data(old)
	check(R.made(pd3).is_empty() and R.spell_rank(pd3, "chain_lightning") == 0, "an older save: nothing made, no spell")
	old["recipes"] = {"made": {"no_such_recipe": 3, "phlox": "2"}}
	pd3.load_save_data(old)
	check_eq(R.made(pd3), {"phlox": 2}, "unknown recipes dropped")
	pd.free()
	pd2.free()
	pd3.free()


# --- Spells -----------------------------------------------------------------------------

func test_chain_lightning_leaps_from_enemy_to_enemy() -> void:
	var pd := _data()
	CosmosGame.data = pd
	var W := _world([5.0, 9.0, 11.0, 15.0, 19.0, 23.0, 70.0], ["pirate", "pirate", "citizen", "pirate", "pirate", "pirate", "pirate"])
	var c: Node3D = W["c"]
	var foes: Array = W["foes"]
	var sp: Node = load(CASTER).of(c)
	check(sp != null and c.get_node_or_null("Spells") == sp, "the caster: the world's child Spells, made when missing")
	check(sp.cast("chain_lightning").contains("not learned"), "not learned: no spell")
	_learn(pd, "chain_lightning")
	var aether0: float = sp.aether
	check_eq(sp.cast("chain_lightning"), "", "cast")
	var s := Skills.spell("chain_lightning", 1)
	var struck: Array = foes.filter(func(f): return not f.hits.is_empty())
	check_eq(struck.size(), int(s["chains"]) + 1, "the first enemy and %d leaps" % int(s["chains"]))
	check(foes[2].hits.is_empty(), "never the townsperson in between")
	check(foes[6].hits.is_empty(), "nor an enemy out of a leap's reach")
	var order: Array = [foes[0], foes[1], foes[3], foes[4]]
	check(order.all(func(f): return not f.hits.is_empty()), "nearest first, then the nearest to the last")
	for i in range(1, order.size()):
		check_lt(float(order[i].hits[0]), float(order[i - 1].hits[0]), "weaker each leap (%.1f < %.1f)" % [order[i].hits[0], order[i - 1].hits[0]])
	check(absf(float(foes[0].hits[0]) - float(s["damage"])) < 0.01, "the first takes the spell's damage")
	check(foes[0].has_meta("player_hit"), "marked yours, as the rifle's bolts do")
	check_lt(sp.aether, aether0 - 1.0, "it cost aether (%.0f)" % (aether0 - sp.aether))
	check(sp.cooldown_left("chain_lightning") > 0.0 and sp.cast("chain_lightning").contains("ready in"), "then its cooldown")
	var holder: Node3D = c.world.get_node_or_null("SpellFx")
	check(holder != null and holder.get_children().filter(func(n): return n is MeshInstance3D).size() >= order.size(), "an arc for each leap")
	check(holder.get_children().any(func(n): return n is OmniLight3D), "its light where it strikes")
	for i in 30:
		sp._process(1.0 / 30.0)
	await tree.process_frame
	check_eq(holder.get_children().filter(func(n): return n is MeshInstance3D).size(), 0, "the arcs gone after their flash")
	c.queue_free()
	await tree.process_frame
	pd.free()


func test_no_enemy_no_spell_and_aether() -> void:
	var pd := _data()
	CosmosGame.data = pd
	_learn(pd, "chain_lightning")
	var W := _world([80.0])
	var sp: Node = load(CASTER).of(W["c"])
	check_eq(sp.cast("chain_lightning"), "No enemy in reach", "nothing in reach: nothing cast")
	check_eq(sp.cooldown_left("chain_lightning"), 0.0, "...and no cooldown")
	sp.aether = 1.0
	W["foes"][0].global_position = Vector3(6, 0, 0)
	check(sp.cast("chain_lightning").begins_with("Not enough aether"), "too little aether")
	sp._process(30.0)
	check_eq(sp.aether, sp.AETHER_MAX, "the aether comes back")
	W["w"].deck = Node3D.new()
	check_eq(sp.cast("chain_lightning"), "No spells aboard", "not aboard a ship")
	W["w"].deck.free()
	W["c"].queue_free()
	await tree.process_frame
	pd.free()


func test_fireball_lance_and_dome() -> void:
	var pd := _data()
	CosmosGame.data = pd
	for s in ["phlox", "lance", "aegis"]:
		_learn(pd, s)
	var W := _world([12.0, 12.5, 30.0])
	var foes: Array = W["foes"]
	var sp: Node = load(CASTER).of(W["c"])
	check_eq(sp.cast("phlox"), "", "a fireball flung")
	for i in 60:
		sp._process(1.0 / 30.0)
	check(not foes[0].hits.is_empty() and not foes[1].hits.is_empty(), "it bursts: both near the blast")
	check(foes[2].hits.is_empty(), "not the one far off")
	var n0: int = foes[0].hits.size()
	for i in 60:
		sp._process(1.0 / 30.0)
	check(foes[0].hits.size() > n0 or foes[0].dead, "and they burn")
	var W2 := _world([6.0, 14.0, 24.0])
	for f in W2["foes"]:   # (their middles level with your hand: the beam's line)
		f.global_position = Vector3(f.global_position.x, 0.4, 0.28)
	var sp2: Node = load(CASTER).of(W2["c"])
	check_eq(sp2.cast("lance"), "", "the lance")
	for i in 30:
		sp2._process(1.0 / 30.0)
	check(W2["foes"].all(func(f): return not f.hits.is_empty()), "through everything in its line")
	check_eq(W2["foes"][0].hits.size(), int(Skills.spell("lance", 1)["ticks"]), "its ticks")
	check_eq(sp2.cast("aegis"), "", "the dome")
	check(sp2.dome_up(), "up")
	check_eq(sp2.soak(40.0), 0.0, "it takes the blow")
	check(absf(sp2.soak(40.0) - 20.0) < 0.01, "until its soak's spent (60): the rest through")
	for i in 20:
		sp2._process(1.0 / 30.0)
	check(not sp2.dome_up(), "broken")
	W["c"].queue_free()
	W2["c"].queue_free()
	await tree.process_frame
	pd.free()


func test_cast_from_the_toolbar() -> void:
	var pd := _data()
	CosmosGame.data = pd
	_give(pd, "chain_lightning")
	R.make(pd, "chain_lightning")
	var W := _world([5.0])
	check_eq(ToolbarUse.use(W["c"], pd, "skill:chain_lightning", true), "", "a spell's slot pressed: cast")
	check(not W["foes"][0].hits.is_empty(), "it struck")
	W["c"].queue_free()
	await tree.process_frame
	pd.free()


# --- The tabs ---------------------------------------------------------------------------

func test_recipes_and_spell_book_pages() -> void:
	var pd := _data()
	_give(pd, "chain_lightning")
	var page: Control = load("res://scripts/ui/pages/recipes_page.gd").new()
	page.data = pd
	tree.root.add_child(page)
	page.refresh()
	var buttons: Array = page.find_children("*", "Button", true, false)
	check(buttons.size() >= R.RECIPES.size(), "a button a recipe (%d)" % buttons.size())
	var learn: Array = buttons.filter(func(b): return b.text == "Learn" and not b.disabled)
	check_eq(learn.size(), 1, "one recipe with its materials there: chain lightning")
	learn[0].pressed.emit()
	check_eq(R.spell_rank(pd, "chain_lightning"), 1, "pressed: learned")
	var texts: Array = page.find_children("*", "Button", true, false).map(func(b): return b.text)
	check(texts.has("Learned"), "shown learned")
	for l in page.find_children("*", "Label", true, false):
		check(int((l as Label).get_theme_font_size("font_size")) >= Settings.MIN_FONT, "text at least %d px: %s" % [Settings.MIN_FONT, (l as Label).text.left(30)])
	var book: Control = load("res://scripts/ui/pages/skill_book_page.gd").new()
	book.data = pd
	tree.root.add_child(book)
	book.refresh()
	var names: Array = book.find_children("*", "Label", true, false).map(func(l): return l.text)
	check(names.has("Chain Lightning"), "the Spell Book lists it")
	page.queue_free()
	book.queue_free()
	await tree.process_frame
	pd.free()
