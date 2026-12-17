extends RefCounted
## How animals come into the world: each one female or male (meta "sex": "f" / "m"); an adult female and a male of her
## kind meet, court a while and mate; then she lays a clutch of eggs (the egg-layers: reptiles and dinosaurs, birds,
## insects and the like) that hatch after a while, or gives birth to live young (the mammals) beside her. The young are
## tiny and weak (meta "age" 0 .. 1; "born": the Galaxy.time it was 0) and grow - in size, health, bite and speed - to
## full grown; the small keep near their mother (meta "mother"). The world's numbers (eco.gd) breed the same way: only
## pairs, eggs that hatch, young that grow - this is how it's kept up.
## No class_name (live reload): load("res://scripts/world/life/brood.gd").

const EGG := "res://scripts/world/life/egg.gd"
const ECO := "res://scripts/world/life/eco.gd"
const LOOK_S := 3.0          # s between a free adult female's looks round for a mate
const MATE_SIGHT := 40.0     # m she finds one within
const COURT_S := 5.0         # s they stand together
const REST_S := 300.0        # s (real) before they mate again
const TINY := 0.22           # a newborn's size (of full grown)
const LIVE_PLANS := ["hoof", "canine", "small", "heavy"]
const LIVE_IDS := ["pangolin"]                        # (a mammal on a shelled plan)
const EGG_IDS := ["toad", "triceratops", "trex"]      # (an egg-layer on a mammal's plan)


## Are `a` and `b` the same kind?
static func same(a: Dictionary, b: Dictionary) -> bool:
	return is_same(a, b) or str(a.get("id", a.get("name", "a"))) == str(b.get("id", b.get("name", "b")))


## Does `k` lay eggs (else it bears live young)?
static func lays_eggs(k: Dictionary) -> bool:
	var id := str(k.get("id", ""))
	if EGG_IDS.has(id):
		return true
	if LIVE_IDS.has(id):
		return false
	if id == "":   # (a world's own made-up beast: four legs bear live young, the rest lay)
		return int(k.get("legs", 4)) != 4
	return not LIVE_PLANS.has(str(k.get("plan", "")))


## How many young at a time (eggs a clutch, or a litter): the small many, the great one.
static func litter(k: Dictionary) -> int:
	return clampi(int(roundf(6.0 / sqrt(maxf(float(k.get("hp", 30.0)), 1.0) / 10.0))), 1, 6)


## s of game time from newborn to full grown (a hare 20 min, a tyrannosaur over two hours).
static func grow_s(k: Dictionary) -> float:
	return clampf(1200.0 * sqrt(maxf(float(k.get("hp", 30.0)), 4.0) / 10.0), 1200.0, 9000.0)


## s of game time an egg takes to hatch.
static func hatch_s(k: Dictionary) -> float:
	return clampf(240.0 * sqrt(maxf(float(k.get("hp", 30.0)), 4.0) / 10.0), 240.0, 2400.0)


## Its size at `age` (of full grown).
static func size_at(age: float) -> float:
	return lerpf(TINY, 1.0, sqrt(clampf(age, 0.0, 1.0)))   # (fast at first, then slowly to full size)


## Its strength at `age` - health and bite (of full grown): the younger, the weaker.
static func strength_at(age: float) -> float:
	return lerpf(0.12, 1.0, clampf(age, 0.0, 1.0))


## Its speed at `age` (of full grown).
static func pace_at(age: float) -> float:
	return lerpf(0.55, 1.0, clampf(age, 0.0, 1.0))


## `c` (a CosmosCreature just set up) made `sex` ("" a coin's toss) and `age` old (1 full grown).
static func begin(c: Node, sex := "", age := 1.0, rng: RandomNumberGenerator = null) -> void:
	if sex == "":
		sex = "f" if (rng.randf() if rng else randf()) < 0.5 else "m"
	c.set_meta("sex", sex)
	c.set_meta("base_hp", float(c.kind["hp"]))
	c.set_meta("base_reach", float(c.reach))
	c.set_meta("born", Galaxy.time - clampf(age, 0.0, 1.0) * grow_s(c.kind))
	c.set_meta("age", clampf(age, 0.0, 1.0))
	_apply(c, true)


## Its age now (1 full grown; one made before this was: grown).
static func age_of(c: Node) -> float:
	return float(c.get_meta("age", 1.0)) if c.has_meta("age") else 1.0


## Its size now (of its kind's full grown - a male a little bigger, a female a little smaller).
static func size_of(c: Node) -> float:
	var s := size_at(age_of(c))
	if c.has_meta("sex"):
		s *= 1.04 if str(c.get_meta("sex")) == "m" else 0.96
	return s


## Its life now and then (CosmosCreature._process: every frame, cheap): growing; a female looking for a mate,
## courting, laying or bearing; the small keeping near their mother.
static func tick(c: Node, delta: float) -> void:
	if not c.has_meta("sex"):
		begin(c, "", 1.0)
	var t := float(c.get_meta("brood_t", 0.0)) - delta
	if t > 0.0:
		c.set_meta("brood_t", t)
		_courting(c, delta)
		return
	c.set_meta("brood_t", 1.0)
	if age_of(c) < 1.0:
		var age := clampf((Galaxy.time - float(c.get_meta("born"))) / grow_s(c.kind), 0.0, 1.0)
		c.set_meta("age", age)
		_apply(c, false)
		_follow(c)
		return
	if str(c.get_meta("sex")) == "f" and not c.has_meta("mate"):
		_look_for_mate(c)


## Size, health, reach as its age makes them (`fresh`: its health full).
static func _apply(c: Node, fresh: bool) -> void:
	var a := age_of(c)
	var mh := float(c.get_meta("base_hp", c.kind["hp"])) * strength_at(a)
	if fresh:
		c.hp = mh
	elif c.max_hp > 0.0 and mh > c.max_hp:
		c.hp += mh - c.max_hp   # (grown: what it gained it has)
	c.max_hp = mh
	c.reach = float(c.get_meta("base_reach", c.reach)) * size_of(c)


## A young one keeps near its mother (or, she gone, the nearest grown one of its kind).
static func _follow(c: Node) -> void:
	if age_of(c) > 0.6 or c.state != "wander" and c.state != "idle":
		return
	var m: Variant = c.get_meta("mother") if c.has_meta("mother") else null
	if not is_instance_valid(m) or m.dead:
		m = null
		var bd := 60.0
		for x in c.cosmos.creatures if c.cosmos and "creatures" in c.cosmos else []:
			if is_instance_valid(x) and x != c and not x.dead and same(x.kind, c.kind) and age_of(x) >= 1.0:
				var d: float = x.global_position.distance_to(c.global_position)
				if d < bd:
					bd = d
					m = x
		if m != null:
			c.set_meta("mother", m)
	if m == null:
		return
	var d: float = (m as Node3D).global_position.distance_to(c.global_position)
	if d > 5.0:
		var pl = c.planet
		c._goal = pl.to_local((m as Node3D).global_position) + pl.to_local(c.global_position).normalized().cross(Vector3.UP).normalized() * c._rng.randf_range(-2.0, 2.0)
		c.state = "wander"
		c._t = maxf(c._t, 3.0)


static func _free_adult(c: Variant) -> bool:   # (untyped: one freed meanwhile is just "no")
	return is_instance_valid(c) and not c.dead and age_of(c) >= 1.0 and not c.has_meta("mate") \
		and not c.has_meta("foe") and not c.has_meta("eat_t") and (c.state == "wander" or c.state == "idle") \
		and Time.get_ticks_msec() >= int(c.get_meta("rest_ms", 0))


## An adult female, free and rested, when her world has room for more of her kind: the nearest free male of it.
static func _look_for_mate(c: Node) -> void:
	var lt := float(c.get_meta("mate_look", 0.0)) - 1.0
	if lt > 0.0:
		c.set_meta("mate_look", lt)
		return
	c.set_meta("mate_look", LOOK_S)
	if not _free_adult(c) or c.cosmos == null or not ("creatures" in c.cosmos):
		return
	var eco: GDScript = load(ECO)
	var room: float = eco.room_to_breed(c.planet, c.cosmos.fauna_of(c.planet), c.kind)
	if c._rng.randf() >= room:
		return   # (a full world: fewer young)
	var best: Node = null
	var bd := MATE_SIGHT
	for x in c.cosmos.creatures:
		if not is_instance_valid(x) or x == c or not _free_adult(x) or not same(x.kind, c.kind) or str(x.get_meta("sex", "")) != "m":
			continue
		var d: float = x.global_position.distance_to(c.global_position)
		if d < bd:
			bd = d
			best = x
	if best != null:
		c.set_meta("mate", best)
		best.set_meta("mate", c)
		c.set_meta("court_t", -1.0)   # (-1: still coming together)
		best.set_meta("court_t", -1.0)


## A pair coming together, then standing together a while; then the young.
static func _courting(c: Node, dt: float) -> void:
	if not c.has_meta("mate"):
		return
	var o: Variant = c.get_meta("mate")
	if not is_instance_valid(o) or o.dead or c.dead or c.has_meta("foe") or c.state == "flee" or c.state == "hunt":
		_part(c, false)
		return
	var ct := float(c.get_meta("court_t"))
	var apart: float = (o as Node3D).global_position.distance_to(c.global_position)
	var close: float = c.reach + o.reach + 1.0
	if ct < 0.0:   # (coming together: each to the other)
		if apart <= close:
			c.set_meta("court_t", COURT_S)
		else:
			c._goal = c.planet.to_local((o as Node3D).global_position)
			c.state = "wander"
			c._t = maxf(c._t, 2.0)
			if apart > MATE_SIGHT * 2.0:
				_part(c, false)
		return
	var to: Vector3 = (o as Node3D).global_position - c.global_position   # (together: face each other, still)
	var u: Vector3 = c.up()
	to -= u * to.dot(u)
	if to.length() > 0.05:
		c.facing = to.normalized()
	c.state = "idle"
	c._t = maxf(c._t, 1.0)
	ct -= dt
	c.set_meta("court_t", ct)
	if ct <= 0.0:   # (whichever of the two is done first: the young are hers - the male done first left them unborn)
		_young(c if str(c.get_meta("sex")) == "f" else o)
		_part(c, true)


static func _part(c: Node, rested: bool) -> void:
	for x in [c, c.get_meta("mate") if c.has_meta("mate") else null]:
		if x == null or not is_instance_valid(x):
			continue
		for m in ["mate", "court_t"]:
			if x.has_meta(m):
				x.remove_meta(m)
		if rested:
			x.set_meta("rest_ms", Time.get_ticks_msec() + int(REST_S * 1000.0))


## The young of mother `c`: a clutch of eggs laid by her, or her litter born beside her - no more than her world has
## room for; counted in its numbers.
static func _young(c: Node) -> void:
	var eco: GDScript = load(ECO)
	var kinds: Array = c.cosmos.fauna_of(c.planet)
	var n := mini(litter(c.kind), eco.room_for(c.planet, kinds, c.kind))
	if n <= 0:
		return
	var u: Vector3 = c.up()
	var side: Vector3 = c.facing.cross(u).normalized()
	if lays_eggs(c.kind):
		eco.born(c.planet, kinds, c.kind, n, true)
		var E: GDScript = load(EGG)
		E.lay(c.cosmos, c.planet, c.kind, c.global_position - c.facing * (c.reach * 0.6), n)
	else:
		eco.born(c.planet, kinds, c.kind, n, false)
		for i in n:
			var at: Vector3 = c.global_position + side.rotated(u, i * 1.3) * (c.reach * 0.8 + 0.3 * i)
			var b := spawn(c.cosmos, c.kind, c.planet, at, 0.0)
			if b:
				b.set_meta("mother", c)


## A creature of `k` made on `pl` at `at` (world), `age` old - the world's animals' list keeps it.
static func spawn(cosmos: Node, k: Dictionary, pl, at: Vector3, age: float, sex := "") -> Node3D:
	if cosmos == null or not ("creatures" in cosmos):
		return null
	var x := CosmosCreature.new()
	x.cosmos = cosmos
	x.setup(k, pl, randi())
	cosmos.world.add_child(x)
	var d: Vector3 = pl.to_local(at).normalized()
	x.global_position = pl.to_global(d * (pl.radius + maxf(pl.shape.height(d), 0.0)))
	begin(x, sex, age)
	cosmos.creatures.append(x)
	return x
