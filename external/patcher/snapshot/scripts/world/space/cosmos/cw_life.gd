@abstract
extends "res://scripts/world/space/cosmos/cw_talk.gd"
## Cosmos 8/10 - life on the planet you're on; docking at stations.
## Cosmos is one class in a chain of files, each extending the one before (scripts/world/space/cosmos/):
## cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd - the class the scene runs. A function may call any in
## its own file or below; one defined higher up but called lower down is declared @abstract at the end of cw_base.

# --- Life (stage 3) --------------------------------------------------------------

## The planet whose life is about you: on foot, landed, or flying low.
func life_planet() -> CosmosPlanet:
	if walker:
		return walker.planet
	if ship and ship.state != "fly":
		return planet_below(ship.global_position, 100.0)
	return planet_below(ship.global_position, 600.0) if ship else null


func fauna_of(pl: CosmosPlanet) -> Array:
	if int(get_meta("fauna_v", 0)) != CosmosFauna.KINDS_V:   # (its worlds' kinds chosen anew since: live)
		_fauna.clear()
		set_meta("fauna_v", CosmosFauna.KINDS_V)
	if not _fauna.has(pl):
		_fauna[pl] = CosmosFauna.design(pl.shape, int(pl.rec.get("seed", 1)), str(pl.rec.get("type", "rocky")))
	return _fauna[pl]


## A planet's pirate camps: a few, where its seed puts them, on dry and
## gentle ground.
func camps_of(pl: CosmosPlanet) -> Array:
	if _camps.has(pl):
		return _camps[pl]
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pl.rec.get("seed", 1)) * 13 + 5
	var want := rng.randi_range(3, 6)
	var tries := 0
	while out.size() < want and tries < 400:
		tries += 1
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var h := pl.shape.height(d)
		if pl.shape.sea > 0 and h < 2.0 or pl.shape.cleared(d):
			continue   # (not in the sea, not in a town)
		var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		if absf(pl.shape.height((d * pl.radius + t * 12.0).normalized()) - h) > 3.0:
			continue
		out.append([d * (pl.radius + h), null, 0])
	_camps[pl] = out
	return out


func _life() -> void:
	_safe_note()
	load("res://scripts/world/player/death_marker.gd").ensure(self)   # (a fall on record: its mark on the HUD - after a load too)
	load("res://scripts/world/life/fresh_life.gd").ensure(self)   # (the rivers' and lakes' plants, stones, fish, frogs - FreshLife)
	creatures = creatures.filter(func(x): return is_instance_valid(x))
	npcs = npcs.filter(func(x): return is_instance_valid(x))
	var pl := life_planet()
	var f := focus()
	for list in [creatures, npcs]:
		for x in list:
			if pl == null or x.get("planet") != pl or x.global_position.distance_to(f.global_position) > LIFE_GONE * 1.3:
				x.queue_free()
	if pl == null or pl.shape.kind == "gas":
		return
	var here := pl.to_local(f.global_position)   # (where you are on it: its own frame - its caves, camps, towns' sites)
	_dungeon_mouths(pl, here)
	_cave_life(pl, here)
	_dungeon_life(pl, here)
	dungeon = _dungeon_here()
	if dungeon:
		_surface_shown(false)   # (the ground's patches made since: not drawn either)
		return   # (below: the surface's life waits)
	# Animals.
	var kinds := fauna_of(pl)
	var cap: int = LIFE_CAP.get(str(pl.rec.get("type", "")), 4)
	var herds: GDScript = load("res://scripts/world/life/herds.gd")   # (who may come, how many together, where)
	var alive := 0
	var near := 0
	for x: CosmosCreature in creatures:
		if is_instance_valid(x) and not x.dead:
			var xd := x.global_position.distance_to(f.global_position)
			alive += 1
			near += int(xd < herds.ABOUT)
	alive = herds.counted(near, alive, cap)
	# (who you meet: drawn from the world's numbers - eco.gd: the more of a kind live on it, the likelier; none left, none)
	var eco: GDScript = load("res://scripts/world/life/eco.gd")
	var about := {}
	if alive < cap and not kinds.is_empty():
		for x: CosmosCreature in creatures:
			if is_instance_valid(x) and not x.dead and x.planet == pl:
				about[eco.kid(x.kind)] = int(about.get(eco.kid(x.kind), 0)) + 1
	var k: Dictionary = eco.pick(pl, herds.welcome(kinds, about, cap, eco), about, _life_rng) if alive < cap and not kinds.is_empty() else {}
	if not k.is_empty():
		var u := here.normalized()
		var t := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, _life_rng.randf() * TAU)
		var at: Vector3 = herds.spot(self, pl, here, k, _life_rng)
		var n := mini(herds.together(k, _life_rng), mini(eco.left(pl, kinds, k, about), cap + 4 - alive))
		if not has_meta("herd_in"):   # (one lot at a time, one animal a frame: a herd in at once was 15 to 40 ms)
			_herd_in(pl, kinds, k, at, t, u, n)
	# Pirate camps nearby: their props, and their guards turned out.
	var camps := camps_of(pl)
	for ci in camps.size():
		var camp: Array = camps[ci]
		var cp: Vector3 = camp[0]
		var dist := cp.distance_to(here)
		if dist < CAMP_NEAR * 3.0 and camp[1] == null and bool((load("res://scripts/world/life/pirate_director.gd") as GDScript).call("plan_ready", pl, ci)):
			camp[1] = _build_camp(pl, cp)
		elif dist > CAMP_NEAR * 4.0 and camp[1] != null:
			(camp[1] as Node3D).queue_free()
			camp[1] = null
		(load("res://scripts/world/life/pirate_director.gd") as GDScript).call("of", self).camp_tick(pl, ci, camp, here)   # (its people out, its bands driven - the PirateDirector)


## `n` animals of kind `k` come in round `at` (a direction from the world's centre), one a frame.
func _herd_in(pl: CosmosPlanet, kinds: Array, k: Dictionary, at: Vector3, t: Vector3, u: Vector3, n: int) -> void:
	set_meta("herd_in", true)
	var eco: GDScript = load("res://scripts/world/life/eco.gd")
	var brood: GDScript = load("res://scripts/world/life/brood.gd")
	var mother0: CosmosCreature = null
	var apart := maxf(4.0, float(k.get("apart", float(k["size"]) * float(k["scale"]) * 2.6)))   # (a herd of giants: room between them)
	for i in n:
		if i > 0:
			await get_tree().process_frame
			if not is_instance_valid(pl) or not is_inside_tree():
				break
		var d := (at * pl.radius + t.rotated(u, i * 1.7) * i * apart).normalized()
		if pl.shape.sea > 0 and pl.shape.height(d) < 0.5:
			continue
		if town_keep_out(pl, d * pl.radius, 30.0 + apart) != Vector3.ZERO:
			continue   # (animals keep out of towns)
		var c := CosmosCreature.new()
		c.cosmos = self
		c.setup(k, pl, _life_rng.randi())
		if c.has_method("_shuns") and c._shuns() and c._shunned(d * pl.radius):
			c.free()   # (a mushroom mammoth: none on a mountain, none by a town or a harbour)
			continue
		world.add_child(c)
		c.global_position = pl.to_global(d * (pl.radius + maxf(pl.shape.height(d), 0.0)))
		# (female or male; young as many of its kind are - a herd's first a grown female, its young with her)
		var young: bool = i > 0 and _life_rng.randf() < eco.young_share(pl, kinds, k) * 1.5
		brood.begin(c, "f" if i == 0 and n > 1 else "", _life_rng.randf_range(0.05, 0.9) if young else 1.0, _life_rng)
		if young and mother0 != null:
			c.set_meta("mother", mother0)
		if i == 0:
			mother0 = c
		creatures.append(c)
	remove_meta("herd_in")


## A pirate camp (PirateDirector.build_camp): small - a palisade, tents, a shack, crates, a mast with a red light, a glowing fire
## (no light of its own: a point light is another set of shaders for everything near it) - and its lord's ship landed.
func _build_camp(pl: CosmosPlanet, at: Vector3) -> Node3D:
	return (load("res://scripts/world/life/pirate_director.gd") as GDScript).call("build_camp", self, pl, at)


## aim(), as it's asked every frame for what's only shown (the sights, the rifle's pose): looked for AIM_HZ times a
## second, the point kept on the camera's line in between. (A shot fired looks afresh: aim().)
const AIM_HZ := 30.0
func aim_soft() -> Array:
	var c: Array = get_meta("aim_soft", [])
	var now := Time.get_ticks_msec()
	if c.is_empty() or now - int(c[0]) >= int(1000.0 / AIM_HZ):
		c = [now, aim()]
		set_meta("aim_soft", c)
	var a: Array = c[1]
	var b: Variant = a[0]
	return [b if is_instance_valid(b) else null, cam.global_position - cam.global_basis.z * float(a[2]), a[2]]


## The thing under the sights (on foot), the point aimed at, and how far.
func aim() -> Array:
	var o := cam.global_position
	var dir := -cam.global_basis.z
	var best: Node3D = null
	var bt := 400.0
	for d: CosmosDungeon in dungeons_live():
		bt = minf(bt, d.cam_hit(o, dir, bt))   # (a dungeon's walls)
	for list in [creatures, npcs]:
		for x in list:
			if not is_instance_valid(x) or x.get("dead"):
				continue
			var r: float = x.get("reach")
			var c: Vector3 = x.global_position + x.up() * maxf(r * 0.8, 0.9)
			var t := (c - o).dot(dir)
			if t > 0.0 and t < bt and (o + dir * t).distance_to(c) < r + 0.3:
				bt = t
				best = x
	if best == null and walker and walker.planet:
		var pl := walker.planet
		var t := 2.0
		while t < bt:
			var p := o + dir * t
			var local := pl.to_local(p)
			if pl.shape.carved_near(local):   # (dug ground - a cave, a tunnel, a dungeon: its rock, not the face above)
				if pl.shape.density(local) < 0.0:
					bt = t
					break
				t += 0.5
				continue
			if local.length() < pl.radius + pl.shape.surface(local.normalized()):
				bt = t
				break
			t += 2.0 + t * 0.03
	if walker and walker.deck == null:   # (never between the camera and you: the rifle doesn't turn round to fire behind you)
		var past := (walker.global_position - o).dot(dir) + 1.5
		if bt < past:
			bt = past
			best = null
	return [best, o + dir * bt, bt]


## The walker's gun: a bolt from the muzzle at what the sights are on - its weapon's (the loadout's: Gear), its
## damage scaled from the rifle's (BOLT_DAMAGE), flown as a bullet (its muzzle speed, drag and range - CosmosBolt.ballistic), its mods' too; a gun of its own (a pistol, the
## marksman rifle) in its own colour.
func walker_fire(w: CosmosWalker) -> void:
	var a := aim()
	var muzzle := w.muzzle()   # (the rifle's own muzzle, raised and aimed at where this goes)
	var st := w.weapon()
	var fx: Dictionary = w.get_meta("equip_fx", {})
	var dmg := CosmosWalker.BOLT_DAMAGE * float(st["damage"]) / CosmosWalker.RIFLE_DAMAGE * (1.0 + float(fx.get("damage_mult", 0.0)))
	var b := CosmosBolt.fire(self, muzzle, (a[1] as Vector3) - muzzle, "player", dmg)
	var gun: Array = CosmosBolt.GUN["pistol" if str(st.get("class", "rifle")) == "pistol" else "rifle"]   # (a gun with no numbers of its own: its class's)
	b.ballistic((a[1] as Vector3) - muzzle, float(st.get("muzzle", gun[0])) if float(st.get("muzzle", 0.0)) > 0.0 else gun[0],
		float(st.get("drag", gun[1])) if float(st.get("drag", 0.0)) > 0.0 else gun[1],
		float(st["range"]) * (1.0 + float(fx.get("range_mult", 0.0))))   # (a bullet's flight: its muzzle speed, the air's drag, carried its range)
	if w._rifle_hidden():
		b.tint = st["color"]


## The walker's blow (a labrys's sweep, a spear's thrust - CosmosWalker._strike_step, its clip's moment): everything
## alive within the weapon's reach in front of it, inside its arc, takes the blow (Gear's damage x BLOW_K, its
## mods'). The count struck.
func walker_strike(w: CosmosWalker) -> int:
	var st := w.weapon()
	var fx: Dictionary = w.get_meta("equip_fx", {})
	var dmg := float(st["damage"]) * CosmosWalker.BLOW_K * (1.0 + float(fx.get("damage_mult", 0.0)))
	var reach := float(st["reach"])
	var half := deg_to_rad(float(st["arc"]) * 0.5)
	var u := w.up()
	var f: Vector3 = w._aim_flat if w._aim_flat.length() > 0.5 else w.facing
	var n := 0
	for list in [creatures, npcs, get_tree().get_nodes_in_group("bolt_foe")]:   # (and the giant squid, the wrecks' sharks)
		for x in list:
			if not is_instance_valid(x) or x.get("dead") or x == w:
				continue
			var to: Vector3 = x.global_position - w.global_position
			var flat := to - u * to.dot(u)
			var r: float = x.get("reach") if x.get("reach") != null else 0.6
			if flat.length() > reach + r or absf(to.dot(u)) > 2.5:
				continue
			if flat.length() > 0.3 and f.angle_to(flat) > half + atan2(r, maxf(flat.length(), 0.1)):
				continue
			x.set_meta("player_hit", true)
			x.hurt(dmg, w.global_position)
			n += 1
	if n > 0 and not CosmosWalker._headless():
		Sfx.play("skill/punch", -4.0, 0.1)
	return n


func creature_died(c: CosmosCreature) -> void:
	CosmosLoot.of(self).drop_for(c)   # (what it leaves: a pouch by the body)
	if c.planet != null:   # (one fewer of its kind on its world - eco.gd)
		load("res://scripts/world/life/eco.gd").died(c.planet, c.kind, c.has_meta("age") and float(c.get_meta("age")) < 1.0)
	if c.has_meta("beast_kill") and not c.has_meta("player_hit"):
		return   # (a tyrannosaur's prey: not your kill)
	kills += 1
	_kill_xp(c)
	if hud:
		hud.flash("%s down" % c.kind["name"], 2.0)


func npc_died(n: CosmosNpc) -> void:
	CosmosLoot.of(self).drop_for(n)
	if n.has_meta("beast_kill") and not n.has_meta("player_hit"):
		return   # (a tyrannosaur's prey: not your kill - no price on your head for it)
	load("res://scripts/world/life/bounty.gd").of(self).on_kill(n)   # (seen? - a witness runs for help: a price on your head)
	kills += 1
	_kill_xp(n)
	if hud:
		hud.flash("%s down" % (n.label if n.label != "" else "Pirate"), 2.0)


## Your kill (your bolts', your spells' - meta "player_hit"): the automaton's experience (Skills.xp_for_kill: its
## health) - a level gained, a skill point for the Spell Book (recipes.gd).
func _kill_xp(x: Node) -> void:
	if not x.has_meta("player_hit") or CosmosGame.data == null:
		return
	var lv: int = load("res://scripts/sim/recipes.gd").gain_xp(CosmosGame.data, Skills.xp_for_kill(float(x.get("max_hp"))))
	if lv > 0 and hud:
		hud.flash("Level %d - a skill point for the Spell Book" % int(CosmosGame.data.skills.get("level", 1)), 3.0)


## Where you've stood safe lately (the walker's meta "safe_trail": [[ms, world's name, its local spot]...], newest
## last; noted at 2 Hz by _life): on the ground, not swimming, not in a ship or a hangar, no foe near.
const SAFE_SPACING := 3.0     # m between notes (or SAFE_EVERY s, standing still)
const SAFE_EVERY := 2000      # ms
const SAFE_KEEP := 120        # notes kept (a minute or two of walking)
const SAFE_BEFORE := 4000     # ms: you wake where you stood at least this long before you went down (not at the cliff's edge)
const SAFE_FOE_R := 20.0      # m: no foe alive this near the spot


func _safe_note() -> void:
	var w := walker
	if w == null or not is_instance_valid(w) or w.planet == null or w.deck != null or w.downed:
		return
	if not w.on_ground or w.swimming or w.hp < w.MAX_HP * 0.5 or _foe_near(w.global_position):
		return
	var trail: Array = w.get_meta("safe_trail", [])
	var now := Time.get_ticks_msec()
	var pl_name := str(w.planet.name)
	var local := w.planet.to_local(w.global_position)
	if not trail.is_empty():
		var last: Array = trail[-1]
		if str(last[1]) == pl_name and (last[2] as Vector3).distance_to(local) < SAFE_SPACING and now - int(last[0]) < SAFE_EVERY:
			return
	trail.append([now, pl_name, local])
	while trail.size() > SAFE_KEEP:
		trail.pop_front()
	w.set_meta("safe_trail", trail)


## A foe alive within SAFE_FOE_R m of world point `p`: the dungeons' dead and their master, pirates, a warden turned on
## you, a predator.
func _foe_near(p: Vector3, r := SAFE_FOE_R) -> bool:
	for n in npcs:
		if _is_foe(n) and n.global_position.distance_to(p) < r:
			return true
	for c in creatures:
		if is_instance_valid(c) and not c.dead and c.global_position.distance_to(p) < r and str(c.kind.get("temper", "")) == "predator":
			return true
	return false


## One of the people who'd kill you (alive): the dungeons' dead and their master, pirates, a warden turned on you.
func _is_foe(n: Variant) -> bool:
	return is_instance_valid(n) and not n.dead and (n.role in ["pirate", "minotaur", "skeleton", "demon", "guardian"] or (n.role == "warden" and n.get("_hostile")))


## The safe spot near where you went down (world space), or Vector3.INF: the newest from SAFE_BEFORE ms before, on this
## world, with no foe near it now.
func _safe_spot() -> Vector3:
	var w := walker
	var trail: Array = w.get_meta("safe_trail", [])
	var down_at := int(w.get_meta("downed_ms", Time.get_ticks_msec()))
	for i in range(trail.size() - 1, -1, -1):
		var e: Array = trail[i]
		if str(e[1]) != str(w.planet.name) or down_at - int(e[0]) < SAFE_BEFORE:
			continue
		var at: Vector3 = w.planet.to_global(e[2] as Vector3)
		if at.distance_to(w.global_position) > SAFE_MAX:
			continue   # (where you stood safe, but too far back: open ground near instead)
		if not _foe_near(at, SAFE_WAKE_R):
			w.set_meta("safe_trail", trail.slice(0, i + 1))   # (what came after it: where things went wrong)
			return at
	return Vector3.INF


const SAFE_WAKE_R := 60.0     # m: where you wake, no foe this near (out of a pirate's sight - SIGHT 48 m)
const SAFE_RINGS := [35.0, 60.0, 90.0, 130.0, 180.0, 240.0, 300.0]   # m from where you fell: the open spot's search
const SAFE_MAX := 300.0      # m: you never wake further than this from where you fell (on open ground)


## Open ground near where you went down (world space) - or Vector3.INF: the nearest of a few rings round `at` (the far
## side from the foes first) that's dry, gentle, outside any town or camp (their cleared ground), not dug, with no foe
## within SAFE_WAKE_R (with foes all about: the spot furthest from them). Never a town, never further than SAFE_MAX.
## Downed under the ground at `lp` (planet-local): the nearest cave's or dungeon's mouth (within MOUTH_R), on the
## ground (global) - or INF.
func _mouth_over(pl: CosmosPlanet, lp: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := 600.0   # m (MOUTH_R: a deep cave's far end still near its mouth; past it a bed, a town's field)
	for e in dungeons_of(pl):
		var dir: Vector3 = e[0]["dir"]
		var at := dir * (pl.radius + pl.shape.height(dir))
		var d := at.distance_to(lp)
		if d < bd:
			bd = d
			best = pl.to_global(at)
	return best


func _open_spot_near(pl: CosmosPlanet, at: Vector3) -> Vector3:
	var d0 := pl.to_local(at).normalized()
	var away := Vector3.ZERO   # (from the foes near: the side to look first)
	for n in npcs:
		if _is_foe(n) and n.global_position.distance_to(at) < 150.0:
			away += at - n.global_position
	var t := d0.cross(Vector3.UP if absf(d0.y) < 0.9 else Vector3.RIGHT).normalized()
	var a0 := 0.0
	if away.length() > 0.01:
		var al := (pl.global_basis.inverse() * away).normalized()
		a0 = atan2(al.dot(d0.cross(t)), al.dot(t))
	var best := Vector3.INF
	var best_d := -1.0
	for r: float in SAFE_RINGS:
		for k in 12:
			var ang := a0 + floorf((k + 1) * 0.5) * (1.0 if k % 2 else -1.0) * TAU / 12.0   # (straight away first, then either side)
			var dir := t.rotated(d0, ang)
			var d := (d0 * pl.radius + dir * r).normalized()
			var h := pl.shape.height(d)
			if pl.shape.sea > 0 and h < 1.0 or pl.shape.cleared(d) or pl.shape.carved_near(d * (pl.radius + h)):
				continue   # (not the sea, not a town's or a camp's ground, not a cave's mouth)
			var side := dir.cross(d).normalized()
			if absf(pl.shape.height((d * pl.radius + side * 4.0).normalized()) - h) > 2.0 or absf(pl.shape.height((d * pl.radius + dir * 4.0).normalized()) - h) > 2.0:
				continue   # (gentle ground: not a cliff's face)
			var p := pl.to_global(d * (pl.radius + h + 0.05))
			if _foe_near(p, SAFE_WAKE_R):
				var fd := _foe_dist(p)
				if fd > best_d:   # (foes all about: the spot furthest from them, still near)
					best_d = fd
					best = p
				continue
			return p
	return best


## The nearest foe's distance from world point `p` (INF: none about).
func _foe_dist(p: Vector3) -> float:
	var best := INF
	for n in npcs:
		if _is_foe(n):
			best = minf(best, n.global_position.distance_to(p))
	return best


const ROB_SHARE := 0.25      # of each stack you carry, taken when you fall (a stack of one: that chance of it)
const ROB_R := 60.0          # m: the foes this near you when you fall share it (ROB_THIEVES at most, the nearest)
const ROB_THIEVES := 3


## You fell on a planet: a share of what you carry (ROB_SHARE of each stack - never a story item, never what's on your
## toolbar) taken by the foes about you, shared among the nearest (meta "stolen" on each; a pirate's kept on his People
## record too, so he still has it when you meet him again) - kill them and it drops with their loot (CosmosLoot.
## contents_for). With no foe near (a fall, a beast), it lies in a pouch where you fell. What was taken: the event log.
func _robbed() -> void:
	var w := walker
	var data: Node = CosmosGame.data
	if w == null or w.planet == null or w.deck != null or data == null:
		return
	var keep := {}
	for k in ["toolbar_foot"]:
		var tb = data.get(k)
		if tb is Array:
			for id in tb:
				keep[str(id)] = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var taken := {}
	for id in (data.items as Dictionary).keys():
		var n := int(data.items[id])
		if n <= 0 or keep.has(str(id)) or str(Items.info(id).get("kind", "")) == "quest":
			continue
		var k := floori(n * ROB_SHARE)
		if rng.randf() < n * ROB_SHARE - k:
			k += 1   # (the fraction left by chance: a stack of one goes a quarter of the time)
		if k > 0 and data.remove_item(id, k):
			taken[id] = k
	if taken.is_empty():
		return
	var thieves: Array = []
	for n in npcs:
		if _is_foe(n) and n.global_position.distance_to(w.global_position) < ROB_R:
			thieves.append(n)
	thieves.sort_custom(func(a, b): return a.global_position.distance_squared_to(w.global_position) < b.global_position.distance_squared_to(w.global_position))
	thieves = thieves.slice(0, ROB_THIEVES)
	var names: Array = []
	for id in taken:
		names.append("%d %s" % [int(taken[id]), Items.display_name(id)])
	if thieves.is_empty():
		var loot := CosmosLoot.of(self)
		loot.drop(w.planet, w.global_position, w.up(), "your dropped gear", taken, 1800.0, 1.25, w.planet)   # (half an hour to come back for it)
		GameLog.post("You dropped %s where you fell" % ", ".join(names), "bad")
		return
	var i := 0
	for id in taken:   # (the stacks dealt round the thieves)
		var t: Node = thieves[i % thieves.size()]
		i += 1
		var st: Dictionary = t.get_meta("stolen", {})
		st[id] = int(st.get(id, 0)) + int(taken[id])
		t.set_meta("stolen", st)
		var pid := str(t.get_meta("person", ""))
		if pid != "" and has_node("/root/People"):
			var rec: Dictionary = People.person(pid)
			if not rec.is_empty():
				rec["stolen"] = st.duplicate()
	var who := str(thieves[0].get("label")) if str(thieves[0].get("label")) != "" else "the foes"
	GameLog.post("Robbed as you fell: %s - taken by %s%s. %s" % [", ".join(names), who,
		" and %d more" % (thieves.size() - 1) if thieves.size() > 1 else "",
		"Kill them to get it back" if thieves.size() > 1 else "Kill the thief to get it back"], "bad")


## Downed on foot: the ship's drones set you down whole, near where you fell - where you last stood safe (_safe_spot), or
## open ground near with no foe about (_open_spot_near); only with neither, back at your bed, a town's field or your ship.
func walker_downed() -> void:
	if walker and is_instance_valid(walker):
		walker.set_meta("downed_ms", Time.get_ticks_msec())
		load("res://scripts/world/player/death_marker.gd").fell(self, walker)   # (where you fell: marked till you're back there)
		_robbed()
	if hud:
		hud.flash("Downed! Your ship's drones are bringing you back...", 3.0)
	get_tree().create_timer(2.5, false).timeout.connect(func():
		if walker == null or not is_instance_valid(walker):
			return
		var pl := walker.planet
		if pl == null:
			walker.revive(walker.global_position)
			return
		if walker.deck is CosmosNpcInterior and str(walker.deck.get("emp")) == "pirates":
			walker.set_deck(null)   # (downed aboard a pirate ship: the drones carry you out of it, never back among its crew)
		var near := _safe_spot() if walker.deck == null else Vector3.INF
		if near != Vector3.INF:   # (where you last stood safe, a little way back)
			walker.revive(near + (near - pl.global_position).normalized() * 0.3)
			_shift_origin(true)
			if hud:
				hud.flash("Your drones set you down nearby", 2.5)
			return
		var from := walker.global_position
		if walker.deck == null and pl.shape.carved_near(pl.to_local(from)):
			from = _mouth_over(pl, pl.to_local(from))   # (under the ground - a cave's, a dungeon's: out by its mouth)
		var open := _open_spot_near(pl, from) if walker.deck == null and from != Vector3.INF else Vector3.INF
		if open != Vector3.INF:   # (no safe spot behind you: open ground near, away from the foes - never a town)
			walker.revive(pl.to_global(pl.to_local(open).normalized() * (pl.radius + walker.floor_at(pl.to_local(open)) + 0.05)))
			_shift_origin(true)
			if hud:
				hud.flash("Your drones set you down nearby", 2.5)
			return
		var bed = CosmosBuilds.bed_on(pl)
		if bed != null:   # (your bed on this world: you wake in it)
			var bl: Vector3 = bed
			walker.revive(pl.to_global(bl.normalized() * (pl.radius + walker.floor_at(bl) + 0.05)))
			_shift_origin(true)
			return
		if ship_elsewhere:   # (no ship of yours here: back on your feet by the nearest town's field)
			var best := pl.to_local(walker.global_position)
			var bd := INF
			for s in pl.towns:
				var f := CosmosSandbox.field_of(pl, s)
				var d := f.origin.distance_to(pl.to_local(walker.global_position))
				if d < bd:
					bd = d
					best = f * Vector3(-24.0, 0.0, 4.0)
			walker.revive(pl.to_global(best.normalized() * (pl.radius + walker.floor_at(best) + 0.05)))
			_shift_origin(true)
			return
		var at := ship.interior.to_global(ship.interior.ramp_foot() + Vector3(0, 0, 3.0))   # (by the foot of your ship's ramp)
		var local := pl.to_local(at)
		walker.revive(pl.to_global(local.normalized() * (pl.radius + walker.floor_at(local) + 0.05)))
		_shift_origin(true))


# --- Docking (stage 4) ------------------------------------------------------------

func station_near_to(p: Vector3, within: float) -> CosmosStation:
	for st: CosmosStation in stations:
		if st.global_position.distance_to(p) < within:
			return st
	return null


## The station near enough to dock at, or null.
func station_near() -> CosmosStation:
	for st: CosmosStation in stations:
		if st.global_position.distance_to(ship.global_position) - st.reach < DOCK_REACH:
			return st
	return null


## L near a station: ask it for a pad (L again: cancel). It lights up; you fly to
## it and set down on it yourself - the thrusters (R / F, Q / E) for
## the last metres - slower than PAD_SPEED, level with it: its lift takes the
## ship down into the hangar. `auto` (tests, tours): the docking computer
## flies it there.
func request_dock(auto := false) -> bool:
	if not dock_pad.is_empty() and not docked and _dock.is_empty() and not auto:
		_release_pad()
		hud.flash("Docking request cancelled")
		return false
	var st := station_near()
	if st == null or ship.state != "fly" or docked:
		if hud:
			hud.flash("No station near enough to dock (within %s)" % CosmosHud._dist(DOCK_REACH))
		return false
	var no := law.refuses(st) if law and not auto else ""
	if no != "":
		hud.flash(no, 4.0)
		return false
	var pad := st.free_pad(ship.pad_need(), ship.global_position)
	if pad.is_empty():
		hud.flash("%s: no pad free - wait for one" % label_of(st))
		return false
	_release_pad()
	pad["owner"] = ship
	st.light_pad(pad, true)
	dock_station = st
	dock_pad = pad
	_open_port(st, pad)   # (built as you come in: on a worker, its people a frame each)
	if auto:
		var xf := st.pad_transform(pad)
		ship.state = "docking"
		ship.velocity = Vector3.ZERO
		ship.cruise = 0
		var inv := st.global_transform.affine_inverse()   # (its path the station's: the floating origin moves under it)
		_dock = {"phase": 0, "t": 0.0, "from": inv * ship.global_transform,
			"to": inv * Transform3D(_level(pad_nose(xf), xf.basis.y), xf.origin + xf.basis.y * (ship.gear_h() + 4.0))}
		if pad.has("gate"):   # (a megaship's bay, a palace's hall: by way of its opening's mouth and over the pad - not through its hull)
			var lv := _level(pad_nose(xf), xf.basis.y)
			var way: Array = []
			var at := ship.global_position
			for k in 3:   # (round the palace first, from behind or beside it: CosmosStation.approach)
				var nx := st.approach(at, pad)
				if nx.distance_to(st.to_global(pad["gate"])) < 1.0:
					break
				way.append(inv * Transform3D(lv, nx))
				at = nx
			_dock["path"] = way + [inv * Transform3D(lv, st.to_global(pad["gate"])), inv * Transform3D(lv, st.to_global(pad["inside"]))]
			if pad.has("gate_out"):   # (each leg by its length: a palace's are kilometres)
				var pts: Array = [_dock["from"]] + _dock["path"] + [_dock["to"]]
				var durs: Array = []
				for k in pts.size() - 1:
					durs.append(clampf((pts[k] as Transform3D).origin.distance_to((pts[k + 1] as Transform3D).origin) / 280.0, 3.0, 14.0))
				_dock["durs"] = durs
	hud.flash("%s: pad %d is yours - set down on it" % [label_of(st), int(pad["id"])], 4.0)
	return true




## On the lift, settling onto the pad, lifting off it.
func is_docking() -> bool:
	return not _dock.is_empty()


func _release_pad() -> void:
	if not dock_pad.is_empty():
		if dock_pad.get("owner") == ship:
			dock_pad["owner"] = null
		if is_instance_valid(dock_station):
			dock_station.light_pad(dock_pad, false)
	dock_pad = {}
	if not docked:
		_close_port()


## Set down on your pad: inside its square, low, slow and level - touchdown.
func _pad_watch() -> void:
	if dock_pad.is_empty() or docked or not _dock.is_empty() or ship.state != "fly":
		return
	var st := dock_station
	if not is_instance_valid(st) or ship.global_position.distance_to(st.global_position) > st.reach + DOCK_REACH * 2.0:
		_release_pad()
		hud.flash("Docking cancelled - too far from the station")
		return
	var xf := st.pad_transform(dock_pad)
	var l := xf.affine_inverse() * ship.global_position
	var half := float(dock_pad["size"]) * 0.5
	if absf(l.x) > half or absf(l.z) > half or l.y < -1.0 or l.y > ship.gear_h() + 6.0:
		return
	if ship.velocity.length() > PAD_SPEED or ship.global_basis.y.dot(xf.basis.y) < 0.85:
		return
	if pad_heading_off(xf, -ship.global_basis.z) > PAD_ALIGN:
		return   # (square on the pad: the nose to its top)
	ship.land_at(Transform3D(_level(pad_nose(xf), xf.basis.y), xf * Vector3(l.x, ship.gear_h(), l.z)))
	_dock = {"phase": 1, "t": 0.0}
	hud.flash("Touchdown on pad %d" % int(dock_pad["id"]))


## The station's control clips id ("station_<empire>") when a clip was saved for it in the Animation editor, else "".
func _pad_clip(st: Node) -> String:
	var e := str(st.get("_emp"))
	var id := "station_" + ("plain" if e == "" else e)
	return id if bool(_pad_clips().call("has_saved", id)) else ""


func _pad_clips() -> GDScript:
	return load("res://scripts/world/life/control_clips.gd")


func _docking(delta: float) -> void:
	_port_loader()
	_pad_watch()
	if _dock.is_empty():
		return
	_dock["t"] += delta
	var t: float = _dock["t"]
	var st := dock_station
	match int(_dock["phase"]):
		0:   # (the docking computer: over the pad - into a megaship's bay by way of its opening)
			var pts: Array = [_dock["from"]] + _dock.get("path", []) + [_dock["to"]]
			var durs: Array = _dock.get("durs", [8.0, 6.0, 5.0] if _dock.has("path") else [5.0])
			var all := 0.0
			for d: float in durs:
				all += d
			var seg := 0
			var t0 := 0.0
			while seg < durs.size() - 1 and t > t0 + float(durs[seg]):
				t0 += float(durs[seg])
				seg += 1
			var k := smoothstep(0.0, 1.0, minf((t - t0) / float(durs[seg]), 1.0))
			ship.global_transform = st.global_transform * (pts[seg] as Transform3D).interpolate_with(pts[seg + 1], k)
			if t >= all:
				ship.state = "fly"
				ship.velocity = Vector3.ZERO
				ship.throttle = 0.0
				_dock = {}
				_pad_watch()
		1:   # (settling onto the pad)
			if ship.state == "landed":
				_dock = {"phase": 2, "t": 0.0, "at": st.to_local(ship.global_position)}
		2:   # (the lift: down its shaft into the port's hall, the shutters sliding shut over you)
			if hangar == null or hangar.station != st:
				_open_port(st, dock_pad)
			if lift_of(dock_pad) <= 0.0:   # (a pad on a hall's floor: set down, you're in its port)
				_enter_hangar(st)
				_dock = {}
				return
			var cid := _pad_clip(st)   # (a clip saved in the Animation editor - station_<empire>: "dock" - moves the pad; none: the game's own)
			var k := minf(t / (_pad_clips().call("length", cid, "dock", LIFT_TIME) if cid != "" else LIFT_TIME), 1.0)
			var depth := LIFT_DEPTH * smoothstep(0.0, 1.0, k)
			if cid != "":
				depth = LIFT_DEPTH * float(_pad_clips().call("lift_at", cid, "dock", t, k))
			st.lower_pad(dock_pad, depth)
			ship.global_position = st.to_global(_dock["at"]) - st.global_basis.y * depth
			if depth > 30.0 and not _dock.has("shut"):
				_dock["shut"] = t   # (the ship below the platform's deck: the shutters close over it)
			var h := clampf((t - float(_dock.get("shut", t))) / HATCH_TIME, 0.0, 1.0)
			if cid != "":
				h = clampf(float(_pad_clips().call("shutters_at", cid, "dock", t, h)), 0.0, 1.0)
			st.set_hatch(dock_pad, h)
			if k >= 1.0 and (h >= 1.0 or cid != ""):
				_enter_hangar(st)
				_dock = {}
		4:   # (undocking: the shutters slide open over you, then up the lift)
			_leave_hangar()
			_dock = {"phase": 5, "t": 0.0}
		5:
			if lift_of(dock_pad) <= 0.0:   # (no lift: straight off the floor)
				ship.take_off()
				_dock = {"phase": 6, "t": 0.0}
				return
			var cid := _pad_clip(st)   # (the saved clip "undock", if any)
			var h5 := 1.0 - clampf(t / HATCH_TIME, 0.0, 1.0)
			var t0 := HATCH_TIME * 0.9
			var k := clampf((t - t0) / LIFT_TIME, 0.0, 1.0)
			var depth := LIFT_DEPTH * (1.0 - smoothstep(0.0, 1.0, k))
			if cid != "":
				var all5 := float(_pad_clips().call("length", cid, "undock", t0 + LIFT_TIME))
				h5 = float(_pad_clips().call("shutters_at", cid, "undock", t, h5))
				depth = LIFT_DEPTH * float(_pad_clips().call("lift_at", cid, "undock", t, 1.0 - k))
				k = clampf(t / all5, 0.0, 1.0)
			st.set_hatch(dock_pad, clampf(h5, 0.0, 1.0))
			var xf := st.pad_transform(dock_pad)
			st.lower_pad(dock_pad, depth)
			ship.global_position = xf.origin + xf.basis.y * (ship.gear_h() - depth)
			if k >= 1.0:
				st.set_hatch(dock_pad, 0.0)
				ship.take_off()
				_dock = {"phase": 6, "t": 0.0}
		6:   # (lifting off: the pad free again once you're clear of it)
			if ship.state == "fly" and (t > 6.0 or ship.global_position.distance_to(st.pad_transform(dock_pad).origin) > 150.0):
				_release_pad()
				_dock = {}


## Docked: the port's cargo loaders (hangar_loader.gd's of - hover loaders, hover_loader.gd - made if missing; they
## free themselves once you're not docked): containers between the port's warehouse and your ship as the hold fills
## and empties.
func _port_loader() -> void:
	if docked and hangar and is_instance_valid(hangar) and hangar.built and hangar.get_node_or_null("Loader") == null \
			and int(dock_pad.get("platform", hangar.platform)) == hangar.platform:   # (a palace: you walked on to another bay's port - its loaders aren't your ship's)
		(load("res://scripts/world/station/hangar_loader.gd") as GDScript).call("of", hangar, self)


## The port under the pad's platform (CosmosHangar: its hall, its rooms, its
## people) - built as you're given the pad (on a worker; its people come in a
## frame at a time), freed when you've flown off.
func _open_port(st: CosmosStation, pad: Dictionary) -> void:
	var i := int(pad.get("platform", 0))
	if hangar and is_instance_valid(hangar) and hangar.station == st and hangar.platform == i:
		return
	_close_port()
	hangar = CosmosHangar.new()
	hangar.setup(st, i)
	st.add_child(hangar)


func _close_port() -> void:
	if hangar and is_instance_valid(hangar):
		hangar.queue_free()
	hangar = null


## Down the lift, in the port's hall: docked. (Its lift stays down, its
## shutters shut, while you're in.) Without a pad (a test, a tour): onto one.
func _enter_hangar(st: CosmosStation) -> void:
	dock_station = st
	if dock_pad.is_empty() or not st.pads.has(dock_pad):
		dock_pad = st.free_pad(ship.pad_need(), ship.global_position)
		if dock_pad.is_empty():
			dock_pad = st.pads[0]
		dock_pad["owner"] = ship
	if not (walker != null and hangar and is_instance_valid(hangar) and hangar.station == st and walker.deck == hangar):
		_open_port(st, dock_pad)   # (you on foot in this station's port already - a palace's hall, your ship recalled to another bay's pad: yours stays)
	var xf := st.pad_transform(dock_pad)
	var lift := lift_of(dock_pad)
	st.lower_pad(dock_pad, lift)
	st.set_hatch(dock_pad, 1.0)
	var l := xf.affine_inverse() * ship.global_position
	if absf(l.x) > float(dock_pad["size"]) * 0.5 or absf(l.z) > float(dock_pad["size"]) * 0.5 or absf(l.y + lift - ship.gear_h()) > 3.0:
		ship.global_transform = Transform3D(_level(pad_nose(xf), xf.basis.y), xf.origin + xf.basis.y * (ship.gear_h() - lift))
	ship.state = "landed"
	ship.set_legs(true)
	ship.interior.ramp_end_y = -ship.gear_h()
	ship.velocity = Vector3.ZERO
	ship.shield = ship.max_shield
	docked = true
	_shift_origin(true)
	if walker == null:
		note_event("docked")   # (you, at the controls - not your ship brought down the lift)
	Galaxy.visit_station(str(st.record.get("id", "")))
	CosmosGame.missions.on_docked(str(st.record.get("name", "")))
	var owed := CosmosLaw.empire_fine(str(st.record.get("empire", "")))
	if owed > 0:   # (a fine owed to its empire: its services refused till it's paid)
		hud.flash("Docked at %s - %d dr owed to the %s: no services till it's paid at the harbour office" % [label_of(st), owed, CosmosLaw.people_of(str(st.record.get("empire", "")))], 6.0)
	else:
		hud.flash("Docked at %s - %s: get up, L / Space: undock" % [label_of(st), Keybinds.keys_text("stand_up")], 4.0)
	if not dry_run:
		CosmosGame.save(self)


## L / Space in the hangar: up the lift to the pad, and off.
func undock() -> void:
	if not docked or walker or not _dock.is_empty():
		return
	_dock = {"phase": 4, "t": 0.0}


func _leave_hangar() -> void:
	var st := dock_station
	docked = false
	note_event("undocked")
	if dock_pad.is_empty() or (dock_pad.get("owner") != null and dock_pad.get("owner") != ship and is_instance_valid(dock_pad.get("owner"))):
		dock_pad = st.free_pad(ship.pad_need(), ship.global_position)
		if dock_pad.is_empty():
			dock_pad = st.pads[0]
	dock_pad["owner"] = ship
	var xf := st.pad_transform(dock_pad)
	var b := _level(pad_nose(xf), xf.basis.y)
	var lift := lift_of(dock_pad)
	st.lower_pad(dock_pad, lift)
	st.set_hatch(dock_pad, 1.0)   # (shut over you, down the shaft)
	var l := xf.affine_inverse() * ship.global_position
	if absf(l.x) > float(dock_pad["size"]) * 0.5 or absf(l.z) > float(dock_pad["size"]) * 0.5:
		ship.global_transform = Transform3D(b, xf.origin + xf.basis.y * (ship.gear_h() - lift))
	else:   # (the ship where it set down on the lift)
		b = ship.global_basis
		ship.global_position = xf.origin + xf.basis.y * (ship.gear_h() - lift) + xf.basis * Vector3(l.x, 0, l.z)
	ship._land_to = Transform3D(b, ship.global_position + xf.basis.y * lift)
	ship.state = "landed"
	ship.set_legs(true)
	ship.velocity = Vector3.ZERO
	_shift_origin(true)
	cam.to_ship()
	cam.follow(1.0)
	hud.flash("Undocking from %s - pad %d" % [label_of(st), int(dock_pad["id"])])


## E in the hangar by a terminal: the station's service (Stage 5: the menus).
func terminal_here() -> Array:
	if walker == null:
		return []
	var cp: Array = load("res://scripts/world/life/ship_crew.gd").prompt(self)   # (aboard a ship: a word with its crew; its lift to another deck)
	if not cp.is_empty():
		return cp
	if walker.deck == ship.interior:
		var t: Array = ship.interior.terminal_near(ship.interior.to_local(walker.global_position))
		if t.is_empty():
			return []
		return [t[0], ("device:%s" % t[1]) if t[1] is String else ("computer:%d" % int(t[1]))]
	if dungeon_chest_here() != null:
		return ["Open the chest", "chest"]
	if walker.deck is CosmosNpcInterior:   # (aboard a trader: the passenger seat beside its pilot's - and nothing outside its hull: not the townsfolk on the field under it)
		var inn := walker.deck as CosmosNpcInterior
		if not walker.seat.is_empty():
			return ["Get up from the seat", "npc_stand"]
		if inn.ok and inn.seat_pos != Vector3.INF and inn.seat.get("who") == null:
			var l := inn.to_local(walker.global_position)
			if Vector2(l.x - inn.seat_pos.x, l.z - inn.seat_pos.z).length() < 1.4 and absf(l.y - inn.seat_pos.y) < 1.2:   # (on its deck: two decks, the bridge the upper)
				return ["Sit in the passenger seat", "npc_sit"]
		return []
	var fp: Array = load("res://scripts/world/life/cosmos_fishing.gd").of(self).prompt()   # (a rod in hand at the water: a cast, a bite, the fight)
	if not fp.is_empty():
		return fp
	var wk: Node = get_node_or_null("Sea/Kraken/Wrecks")   # (a wreck's loot and chests under the sea - sea_wrecks.gd)
	var wp: Array = wk.prompt() if wk else []
	if not wp.is_empty():
		return wp
	var sp: Array = CosmosSea.of(self).prompt() if CosmosSea.of(self) else []   # (the harbourmaster, a ship's benches)
	if not sp.is_empty():
		return sp
	if walker.deck is SeaShip:
		return []
	if not cave_chest_here().is_empty():
		return ["Open the chest", "cave_chest"]
	var csp: Array = load("res://scripts/world/life/camp_stash.gd").prompt(self)   # (a pirate camp's crate in reach: its stash)
	if not csp.is_empty():
		return csp
	var lp := CosmosLoot.prompt(self)   # (the loot of the dead in reach)
	if not lp.is_empty():
		return lp
	if sandbox.box_near():
		return ["Pick up the package", "pkg_pick"]
	if builds and walker.deck == null:   # (a door, a gate, a chest, a bed of what you've built)
		var bp := builds.prompt(walker)
		if not bp.is_empty():
			return bp
	for x in citizens:   # (the city's ore buyer, courier's office, local pilot - and the landing pads' pilots ashore)
		if is_instance_valid(x) and (x.role in CosmosSandbox.ROLES or x.role == "captain") and x.global_position.distance_to(walker.global_position) < 3.5:
			return sandbox.prompt_for(x)
	var spp: Array = load("res://scripts/world/life/town_spaceport.gd").prompt(self)   # (a city spaceport's people - its clerks, travellers, controller, warehouse foreman)
	if not spp.is_empty():
		return spp
	for x in citizens:   # (a town's civic people - town_civic.gd: its mayor, its guards, its prisoners, its traders)
		if is_instance_valid(x) and x.has_meta("civic") and not x.dead and x.global_position.distance_to(walker.global_position) < 3.0:
			return TownPlaces.CIVIC.prompt(x)
	var hm: Array = load("res://scripts/world/life/town_homes.gd").prompt(self)   # (someone at home in their house)
	if not hm.is_empty():
		return hm
	for x in citizens:   # (a town's resident: their own life)
		if is_instance_valid(x) and x.pid != "" and not x.dead and x.global_position.distance_to(walker.global_position) < 3.0:
			return ["Talk to %s" % People.person(x.pid).get("n", "them"), "talk:person:" + x.pid]
	var farm_p: Array = load("res://scripts/world/life/town_farms.gd").prompt(self)   # (the farm folk round a city: its farmers, its hands, the farm market's keeper)
	if not farm_p.is_empty():
		return farm_p
	if hangar == null or walker.deck != hangar:
		return []
	if not walker.seat.is_empty():
		return ["Stand up", "stand"]
	var hl := hangar.to_local(walker.global_position)
	var sn := hangar.seat_near(hl, 0.8)
	if sn >= 0:
		return ["Sit down", "sit:%d" % sn]
	var t := hangar.terminal_near(hl)
	if not t.is_empty():
		return t
	var who := hangar.person_near(hl, 3.8)   # (across a counter, a desk)
	if who >= 0:
		return ["Talk to the %s" % hangar.role_name(who).to_lower(), "talk:port:%d" % who]
	sn = hangar.seat_near(hl, 1.4)
	if sn >= 0:
		return ["Sit down", "sit:%d" % sn]
	return []


func use_terminal(t: Array) -> void:
	var id := str(t[1])
	if id.begins_with("computer:"):
		open_computer(int(id.trim_prefix("computer:")))
	elif id.begins_with("device:"):
		open_device(id.trim_prefix("device:"))
	elif id.begins_with("crew:") or id.begins_with("lift:"):
		load("res://scripts/world/life/ship_crew.gd").use(self, id)
	elif id.begins_with("svc:"):
		var x := instance_from_id(int(id.trim_prefix("svc:")))
		if is_instance_valid(x):
			sandbox.talk(x)
	elif id.begins_with("home:"):
		load("res://scripts/world/life/town_homes.gd").use(self, id)
	elif id == "pkg_pick":
		sandbox.drop_or_pick()
	elif id == "loot":
		CosmosLoot.of(self).take()
	elif id.begins_with("stash"):
		load("res://scripts/world/life/camp_stash.gd").open(self, id)
	elif id.begins_with("sit:") and hangar and walker:
		var st: Dictionary = hangar.seats[int(id.trim_prefix("sit:"))]
		walker.sit(st, hangar.sit_point(st))
	elif id == "stand" and walker:
		walker.stand_up()
	elif id == "npc_sit" and walker and walker.deck is CosmosNpcInterior:
		var inn := walker.deck as CosmosNpcInterior
		walker.sit(inn.seat, inn.seat_pos)
		passenger_view(true)
	elif id == "npc_stand" and walker:
		walker.stand_up()
		passenger_view(false)
	elif id.begins_with("sea:") and CosmosSea.of(self):
		CosmosSea.of(self).use(id)
	elif id.begins_with("wreck:") and get_node_or_null("Sea/Kraken/Wrecks"):
		get_node("Sea/Kraken/Wrecks").use(id)
	elif id.begins_with("fish:"):
		load("res://scripts/world/life/cosmos_fishing.gd").of(self).use(id)
	elif id.begins_with("civic:"):
		var x := instance_from_id(int(id.trim_prefix("civic:")))
		if is_instance_valid(x):
			TownPlaces.CIVIC.talk(self, x)
	elif id.begins_with("farm:"):
		load("res://scripts/world/life/town_farms.gd").use(self, id)
	elif id.begins_with("spaceport:"):
		load("res://scripts/world/life/town_spaceport.gd").use(self, id)
	elif id.begins_with("talk:person:"):
		talk_person(id.trim_prefix("talk:person:"))
	elif id.begins_with("talk:port:"):
		talk_port(int(id.trim_prefix("talk:port:")))
	elif id == "chest":
		open_dungeon_chest()
	elif id == "cave_chest":
		open_cave_chest()
	elif id.begins_with("build:"):
		builds.use(id)
	elif port_refusal() != "" and str(t[1]) != "6":
		# (a fine owed to the station's empire: its services refused - the harbour office takes the fine)
		var ch: Array = sandbox.port_choices("officer", "The harbour office") if str(t[1]) == "8" else []
		if not ch.is_empty():
			ch.append(["Not now", func(): _talk_end()])
		converse([["The harbour office" if str(t[1]) == "8" else label_of(port_station()), port_refusal()]], ch)
	elif str(t[1]) == "8" and not sandbox.port_choices("officer", "The harbour office").is_empty():
		# (the harbour office's terminal: a package for this station, bounty vouchers - then its missions board)
		var ch: Array = sandbox.port_choices("officer", "The harbour office")
		ch.append(["The missions board", func():
			_talk_end()
			open_service(8)])
		converse([["The harbour office", "Harbour office - deliveries, bounties, the station's work."]], ch)
	else:
		open_service(t[1])


func _menus() -> CanvasLayer:
	if _menu_layer == null:
		_menu_layer = CanvasLayer.new()
		_menu_layer.name = "Menus"
		_menu_layer.layer = 5   # (over the FPS counter's 4, under the talk's 6 and the Esc menu's 50)
		add_child(_menu_layer)
	return _menu_layer


## While a menu is open the HUDs step aside (nothing of them over or round it).
func _huds_for_menus() -> void:
	var open := (_computer != null and _computer.visible) or (_station_menu != null and _station_menu.visible) or (_device_menu != null and _device_menu.visible) \
		or (_build_menu != null and _build_menu.visible) or (_chest_menu != null and _chest_menu.visible)
	if hud2d:
		hud2d.visible = not open
	if hud:
		hud.visible = not open


func open_computer(tab: int) -> void:
	_make_computer()
	if walker:
		walker.control = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_computer.open(tab)
	_huds_for_menus()


## The Automaton's screen made (hidden) - in a browser under the loading screen (its first
## opening there was a ~0.4 s frame), else the first time it's opened.
func _make_computer() -> void:
	if _computer == null:
		_computer = load("res://scenes/ui/ship_menu.tscn").instantiate()
		_computer.data = CosmosGame.data
		_computer.ship = _proxy
		_computer.world = self
		_menus().add_child(_computer)
		_computer.visibility_changed.connect(func():
			_huds_for_menus()
			if not _computer.visible:
				if walker:
					walker.control = true
				if _may_capture():
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
		_computer.visible = false


func open_device(kind: String) -> void:
	if _device_menu == null:
		_device_menu = DeviceMenu.new()
		_device_menu.data = CosmosGame.data
		_menus().add_child(_device_menu)
		_device_menu.visibility_changed.connect(func():
			_huds_for_menus()
			if not _device_menu.visible:
				if walker:
					walker.control = true
				if _may_capture():
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	if walker:
		walker.control = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_device_menu.open(kind)
	_huds_for_menus()


func open_build_menu() -> void:
	if _build_menu == null:
		_build_menu = BuildMenu.new()
		_build_menu.builds = builds
		_menus().add_child(_build_menu)
		_build_menu.visibility_changed.connect(_menu_closed.bind(_build_menu))
	if _build_menu.visible:
		_build_menu.close()
		return
	if walker:
		walker.control = false
		walker.trigger = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_menu.open()
	_huds_for_menus()


## A chest you built: what's in it and what you have, to move between them.
func open_chest(pc: Dictionary) -> void:
	if _chest_menu == null:
		_chest_menu = ChestMenu.new()
		_menus().add_child(_chest_menu)
		_chest_menu.visibility_changed.connect(_menu_closed.bind(_chest_menu))
	if walker:
		walker.control = false
		walker.trigger = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_chest_menu.open(pc)
	_huds_for_menus()


func _menu_closed(m: Control) -> void:
	_huds_for_menus()
	if not m.visible:
		if walker:
			walker.control = true
		if _may_capture():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## `sid`: a station's record whose services open here though you're not docked there (a city spaceport's cargo office -
## the market its trade goes through: town_spaceport.gd).
func open_service(tab: Variant, sid := "") -> void:
	if port_station() == null and sid == "":
		return
	if _station_menu == null:
		_station_proxy = CosmosStationProxy.new()
		add_child(_station_proxy)
		_station_menu = load("res://scenes/ui/station_menu.tscn").instantiate()
		_station_menu.data = CosmosGame.data
		_station_menu.ship = _proxy
		_station_menu.missions = CosmosGame.missions
		_station_menu.quest = CosmosGame.quest
		_menus().add_child(_station_menu)
		_station_menu.visibility_changed.connect(func():
			_huds_for_menus()
			if not _station_menu.visible:
				_bought_first_ship()
				if walker:
					walker.control = true
				ship.apply_upgrades()
				if _may_capture():
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	if sid != "":
		_station_proxy.setup_id(sid)
	else:
		_station_proxy.setup(port_station())
	if walker:
		walker.control = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_station_menu.open(_station_proxy)
	_station_menu.show_tab(int(tab) if tab is int else 1)
	_huds_for_menus()
