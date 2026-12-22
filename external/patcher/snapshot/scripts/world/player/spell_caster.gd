extends Node
## The automaton's spells in the 3D game: a toolbar slot holding a spell ("skill:<id>", Skills' arcana - learned
## through recipes.gd) pressed on foot (its 1-9 key or a click: ToolbarUse) casts it here - for aether (AETHER_MAX,
## back at AETHER_REGEN a second; the gauge over the toolbar: aether_gauge.gd), with its cooldown (Skills.cooldown).
##   chain_lightning  a bolt from your hand to the enemy in your sights (else the nearest in reach), arcing on to
##                    the next nearest enemies one after another - Skills.spell's "chains" leaps, each "falloff" as
##                    strong as the last;
##   keraunos         the thunderbolt from the sky on one of them, leaping on to others at half strength;
##   phlox            a ball of fire flung where you aim: it bursts (a blast over "radius") and leaves them burning;
##   lance            a beam from your hand through everything in its line, a few times over half a second;
##   aegis            a dome of light round you: it soaks up what's thrown at you ("soak") until it breaks or its
##                    time is up (CosmosWalker.hurt asks soak()), and burns those standing too close as it rises.
## Enemies are hurt the way your rifle's bolts hurt them (meta "player_hit", then hurt(damage, from): their deaths,
## loot and experience as ever). The looks: spell_look.gd (light - glowing ribbons, glows, a shell - and real
## lights, short-lived); the effects live in the world's "SpellFx" node (moved with the floating origin and turned
## with the world as everything on it is: their points kept in its space, not the world's).
## One a game: the Cosmos' child "Spells" (of(): made when missing - a running game takes it live).
## No class_name (loaded by path: hot-reloaded).

const SELF := "res://scripts/world/player/spell_caster.gd"
const LOOK := preload("res://scripts/world/looks/spell_look.gd")
const RECIPES := preload("res://scripts/sim/recipes.gd")
const GAUGE := "res://scripts/ui/aether_gauge.gd"

## The spells the 3D game casts (Skills' arcana; eidola - spectral fighters - not yet).
const CASTABLE := ["chain_lightning", "phlox", "lance", "aegis", "keraunos"]
const PX := 0.05                  # m a 2D px: Skills' ranges and radii in the 3D world
const AETHER_MAX := 100.0
const AETHER_REGEN := 6.0         # a second
const AETHER_PER_STAMINA := 3.0   # a spell's aether: Skills' stamina for it x this
const ARC_LIFE := 0.45            # s an arc of lightning flickers
const ARC_CRAWL := 0.045          # s between an arc's new shapes
const LEAP_DELAY := 0.07          # s between one leap of the chain and the next
const BEAM_LIFE := 0.6
const FIREBALL_SPEED := 32.0      # m/s
const DOME_R := 2.3               # m: the dome's size round you
const BURN_TICK := 0.5            # s
const FLARE_LIFE := 0.55          # s a fireball's burst burns
const BEAM_CORE := 0.12           # m: the lance's ribbon, half its width (what it hits: Skills' width)
const BEAM_GLOWS := 14            # glows strung along it

var cosmos: Node
var aether := AETHER_MAX
var _ready_at := {}               # spell -> Time msec it's ready again
var _cd := {}                     # spell -> its cooldown (s) as last cast (the toolbar's curtain)
var _fx: Array = []               # live effects: {kind, node, t, ...}
var _burns: Array = []            # [target, damage a tick, ticks left, s to the next]
var _dome := {}                   # {node, soak, left, hit}
var _rng := RandomNumberGenerator.new()
var _gauge_t := 0.0


## The game's caster (Cosmos `c`'s "Spells"), made if it's missing.
static func of(c: Node) -> Node:
	if c == null or not is_instance_valid(c):
		return null
	var n := c.get_node_or_null("Spells")
	if n == null:
		n = load(SELF).new()
		n.name = "Spells"
		n.cosmos = c
		c.add_child(n)
	return n


func _ready() -> void:
	_rng.randomize()


# --- Casting ----------------------------------------------------------------------------

static func cost_of(id: String) -> float:
	return Skills.stamina(id) * AETHER_PER_STAMINA if Skills.SKILLS.has(id) else 0.0


func cooldown_left(id: String) -> float:
	return maxf(0.0, (float(_ready_at.get(id, 0)) - Time.get_ticks_msec()) / 1000.0)


## The cooldown the spell was last cast with (the toolbar's curtain falls over it).
func cooldown_total(id: String) -> float:
	return float(_cd.get(id, 1.0))


## Casts spell `id`: "" when it went off (it shows itself), else why not.
func cast(id: String) -> String:
	var name := str(Skills.SKILLS.get(id, {}).get("name", id))
	if not CASTABLE.has(id):
		return "%s - not cast in this world yet" % name
	var w: Node3D = cosmos.get("walker") if cosmos and is_instance_valid(cosmos.get("walker")) else null
	if w == null or not is_instance_valid(w) or w.get("downed"):
		return "Spells are cast on foot"
	if w.get("deck") != null:
		return "No spells aboard"
	var data: Object = CosmosGame.data
	var r: int = RECIPES.spell_rank(data, id) if data else 0
	if r <= 0:
		return "%s: not learned - make its recipe" % name
	var left := cooldown_left(id)
	if left > 0.0:
		return "%s: ready in %.1f s" % [name, left]
	var cost := cost_of(id)
	if aether < cost:
		return "Not enough aether for %s" % name
	var s := Skills.spell(id, r)
	var why := ""
	match id:
		"chain_lightning":
			why = _cast_chain(w, s, false)
		"keraunos":
			why = _cast_chain(w, s, true)
		"phlox":
			why = _cast_fireball(w, s)
		"lance":
			why = _cast_lance(w, s)
		"aegis":
			why = _cast_dome(w, s)
	if why != "":
		return why
	aether -= cost
	var cd := Skills.cooldown(id, r)
	_cd[id] = maxf(0.1, cd)
	_ready_at[id] = Time.get_ticks_msec() + int(cd * 1000.0)
	return ""


## Where a spell leaves the automaton: its right hand, raised before it.
static func hand(w: Node3D) -> Vector3:
	var u: Vector3 = w.up()
	var f: Vector3 = w.facing
	return w.global_position + u * 1.3 + f * 0.5 + f.cross(u) * 0.28


## The middle of a creature's / a person's body (where a spell strikes it).
static func centre(x: Node3D) -> Vector3:
	var r: float = x.get("reach") if x.get("reach") != null else 0.6
	return x.global_position + (x.up() if x.has_method("up") else Vector3.UP) * maxf(r * 0.8, 0.9)


## An enemy: the dungeons' dead and their master, pirates, a warden turned on you, a predator or a beast hunting
## you - or anything you've hit.
static func is_foe(x: Node) -> bool:
	if not is_instance_valid(x) or x.get("dead") or x.get("yielded"):
		return false
	if x.has_meta("player_hit"):
		return true
	var role = x.get("role")
	if role != null:
		return str(role) in ["pirate", "minotaur", "skeleton", "demon", "guardian"] or (str(role) == "warden" and bool(x.get("_hostile")))
	var kind = x.get("kind")
	return (kind is Dictionary and str(kind.get("temper", "")) == "predator") or str(x.get("state")) == "hunt"


## What a spell's blast or beam harms: enemies, and the wild animals (never the townsfolk).
static func hittable(x: Node) -> bool:
	if not is_instance_valid(x) or x.get("dead"):
		return false
	return is_foe(x) or x is CosmosCreature


func _all() -> Array:
	var out: Array = []
	if cosmos == null:
		return out
	for list in [cosmos.get("creatures"), cosmos.get("npcs")]:
		if list is Array:
			for x in list:
				if is_instance_valid(x) and not x.get("dead"):
					out.append(x)
	return out


## The enemies within `reach` m of `p`, nearest first.
func foes_near(p: Vector3, reach: float, except: Array = []) -> Array:
	var out: Array = []
	for x in _all():
		if is_foe(x) and not except.has(x) and centre(x).distance_to(p) <= reach:
			out.append(x)
	out.sort_custom(func(a, b): return centre(a).distance_squared_to(p) < centre(b).distance_squared_to(p))
	return out


## The spell's target: what's in your sights (if it can be harmed, in reach), else the nearest enemy in reach.
func _target(w: Node3D, reach: float) -> Node3D:
	var best := _aimed(w, reach)
	if best:
		return best
	var near := foes_near(w.global_position, reach)
	return near[0] if not near.is_empty() else null


## What's in your sights, if it can be harmed and it's in reach (a flung spell goes where you aim: phlox, the lance).
func _aimed(w: Node3D, reach: float) -> Node3D:
	if cosmos and cosmos.has_method("aim") and cosmos.get("cam"):
		var best = cosmos.aim()[0]
		if best != null and hittable(best) and centre(best).distance_to(w.global_position) <= reach:
			return best
	return null


## Which way a flung spell goes from `from`: at what's in your sights, else level with the ground toward the sights'
## point (the third-person camera looks down: its ray meets the ground a few metres off).
func _aim_dir(w: Node3D, from: Vector3, reach: float) -> Vector3:
	var tgt := _aimed(w, reach)
	if tgt:
		return (centre(tgt) - from).normalized()
	var u: Vector3 = w.up()
	var d := _aim_point(w, reach) - from
	d -= u * d.dot(u)
	return d.normalized() if d.length_squared() > 0.01 else w.facing


## Where you aim: the sights' point (the camera's ray), else straight ahead.
func _aim_point(w: Node3D, reach: float) -> Vector3:
	if cosmos and cosmos.has_method("aim") and cosmos.get("cam"):
		var a: Array = cosmos.aim()
		return a[1]
	return hand(w) + w.facing * reach


## Harm, the way the rifle's bolts do it (CosmosBolt.step): marked yours, then hurt.
func _harm(x: Node, dmg: float, from: Vector3) -> void:
	if not is_instance_valid(x) or x.get("dead") or dmg <= 0.0:
		return
	x.set_meta("player_hit", true)
	x.hurt(dmg, from)


# --- Chain lightning, keraunos ----------------------------------------------------------

## The chain's targets from `first`: each next the nearest enemy not struck yet within `reach` m of the last.
func chain_from(first: Node3D, leaps: int, reach: float) -> Array:
	var hit: Array = [first]
	var cur := first
	for i in leaps:
		var near := foes_near(centre(cur), reach, hit)
		if near.is_empty():
			break
		cur = near[0]
		hit.append(cur)
	return hit


func _cast_chain(w: Node3D, s: Dictionary, sky: bool) -> String:
	var first := _target(w, float(s["range"]) * PX)
	if first == null:
		return "No enemy in reach"
	var chain := chain_from(first, int(s["chains"]), float(s["chain_range"]) * PX)
	var dmg := float(s["damage"])
	var fall := float(s.get("falloff", 0.5))
	var u: Vector3 = w.up()
	for i in chain.size():
		var x: Node3D = chain[i]
		var at := centre(x)
		var from: Variant = (at + u * 28.0 + Vector3(_rng.randfn(), 0, _rng.randfn()) * 3.0) if (sky and i == 0) else (w if i == 0 else chain[i - 1])
		_arc(from, x, i * LEAP_DELAY, 0.42 if sky and i == 0 else (0.17 if i == 0 else 0.14), u)
		_harm(x, dmg, hand(w) if i == 0 else centre(chain[i - 1]))
		dmg *= fall
	Sfx.play("skill/thunder", -5.0 if sky else -9.0)
	return ""


## An arc of lightning from `from` (a node: the walker's hand / a body's middle; or a point) to `to`, `delay` s
## from now: remade every ARC_CRAWL s while it lasts, a light where it strikes.
func _arc(from: Variant, to: Variant, delay: float, width: float, up: Vector3) -> void:
	var holder := fx_holder()
	if holder == null:
		return
	var mi := MeshInstance3D.new()
	mi.material_override = LOOK.arc_mat(LOOK.ARC_TINT)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	holder.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(0.65, 0.78, 1.0)
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.visible = false
	holder.add_child(light)
	var flash := LOOK.orb(LOOK.ARC_TINT, 1.1)   # (where it strikes: a glare on the body)
	flash.name = "Flash"
	light.add_child(flash)
	_fx.append({"kind": "arc", "node": mi, "light": light, "from": from, "to": to, "t": -delay, "crawl": 0.0,
		"width": width, "a": holder.to_local(_point(from)), "b": holder.to_local(_point(to)), "up": up, "sparked": false})


## A spell's end as a point in the world: a node's (the walker - its hand; a body - its middle) or the point itself.
func _point(v: Variant) -> Vector3:
	if v is CosmosWalker and is_instance_valid(v):
		return hand(v)
	if v is Node3D and is_instance_valid(v):
		return centre(v)
	return v if v is Vector3 else Vector3.ZERO


# --- Phlox ------------------------------------------------------------------------------

func _cast_fireball(w: Node3D, s: Dictionary) -> String:
	var holder := fx_holder()
	if holder == null:
		return "Nowhere to cast it"
	var from := hand(w)
	var dir := _aim_dir(w, from, float(s["range"]) * PX)
	var ball := LOOK.orb(LOOK.FIRE_TINT, 0.7)
	holder.add_child(ball)
	ball.global_position = from
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 2.5
	light.omni_range = 8.0
	light.shadow_enabled = false
	ball.add_child(light)
	_fx.append({"kind": "fireball", "node": ball, "t": 0.0, "vel": dir * FIREBALL_SPEED, "range": float(s["range"]) * PX,
		"gone": 0.0, "s": s})
	Sfx.play("skill/fire", -8.0)
	return ""


## The fireball's flight this frame: it bursts on the first body in its way, the ground, or at the end of its reach.
func _fly_ball(e: Dictionary, delta: float) -> bool:
	var ball: Node3D = e["node"]
	var a := ball.global_position
	var step: Vector3 = e["vel"] * delta
	var b := a + step
	e["gone"] = float(e["gone"]) + step.length()
	var burst := float(e["gone"]) >= float(e["range"])
	for x in _all():
		if hittable(x) and Geometry3D.get_closest_point_to_segment(centre(x), a, b).distance_to(centre(x)) < float(x.get("reach")) + 0.6:
			burst = true
			b = Geometry3D.get_closest_point_to_segment(centre(x), a, b)
			break
	var pl = cosmos.planet_below(b, 50.0) if cosmos.has_method("planet_below") else null
	if pl and pl.get("shape"):
		var local: Vector3 = pl.to_local(b)
		if local.length() < pl.radius + pl.shape.surface(local.normalized()) + 0.2:
			burst = true
	ball.global_position = b
	(ball.get_child(1) as Node3D).scale = Vector3.ONE * 0.63 * (0.85 + 0.15 * sin(float(e["t"]) * 40.0))   # (the core flickers)
	if burst:
		_burst(b, e["s"])
	return burst


func _burst(at: Vector3, s: Dictionary) -> void:
	var radius := float(s["radius"]) * PX
	_flare(at, radius)
	for k in [["bolt_hit_ground", 2.2], ["dust_land", radius / 3.0]]:   # (sparks of fire, the dust it throws up)
		var fx := Fx.spawn(str(k[0]), cosmos.world, at, float(k[1]), Fx.basis_up(cosmos.walker.up() if cosmos.get("walker") else Vector3.UP))
		if fx and k[0] == "bolt_hit_ground":
			fx.set_tint(Color(1.0, 0.55, 0.2))
	for x in _all():
		if not hittable(x):
			continue
		var d := centre(x).distance_to(at)
		if d <= radius + float(x.get("reach")):
			_harm(x, float(s["damage"]) * lerpf(1.0, 0.5, clampf(d / radius, 0.0, 1.0)), at)
			if is_instance_valid(x) and not x.get("dead"):
				_burns.append([x, float(s["burn"]) * BURN_TICK, int(float(s["burn_time"]) / BURN_TICK), BURN_TICK])
	Sfx.play("skill/burst", -6.0)


## The burst's fire: a ball of flame swelling to the blast's size and burning out, its light over the ground.
func _flare(at: Vector3, radius: float) -> void:
	var holder := fx_holder()
	if holder == null:
		return
	var ball := LOOK.orb(LOOK.FIRE_TINT, 1.0)
	holder.add_child(ball)
	ball.global_position = at
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.omni_range = radius * 3.0
	light.shadow_enabled = false
	ball.add_child(light)
	_fx.append({"kind": "flare", "node": ball, "t": 0.0, "radius": radius})


func _flare_step(e: Dictionary) -> bool:
	var t := float(e["t"])
	if t >= FLARE_LIFE:
		return true
	var k := t / FLARE_LIFE
	var ball: Node3D = e["node"]
	var size := float(e["radius"]) * 2.0 * (0.35 + 0.65 * sqrt(k))
	(ball.get_child(0) as Node3D).scale = Vector3.ONE * size * 2.2 * (1.0 - k * 0.5)
	(ball.get_child(1) as Node3D).scale = Vector3.ONE * size * 0.9 * (1.0 - k)
	(ball.get_child(2) as OmniLight3D).light_energy = 9.0 * (1.0 - k) * (1.0 - k)
	return false


# --- Helios Lance -----------------------------------------------------------------------

func _cast_lance(w: Node3D, s: Dictionary) -> String:
	var holder := fx_holder()
	if holder == null:
		return "Nowhere to cast it"
	var reach := float(s["range"]) * PX
	var from := hand(w)
	var to := from + _aim_dir(w, from, reach) * reach
	var mi := MeshInstance3D.new()
	mi.material_override = LOOK.arc_mat(LOOK.BEAM_TINT)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.55)
	light.omni_range = 14.0
	light.shadow_enabled = false
	holder.add_child(light)
	light.global_position = from.lerp(to, 0.25)
	var q: Mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("card", Vector2.ONE)   # (a level-0 quad object; glows strung along it: the beam reads as light from any side - a ribbon end-on doesn't)
	for i in BEAM_GLOWS:
		var g := MeshInstance3D.new()
		g.mesh = q
		g.material_override = LOOK.glow_mat(LOOK.BEAM_TINT, 1.6)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(g)
	_fx.append({"kind": "beam", "node": mi, "light": light, "a": holder.to_local(from), "b": holder.to_local(to), "t": 0.0, "ticks": int(s["ticks"]), "done": 0,
		"width": float(s["width"]) * PX * 0.5, "s": s})
	Sfx.play("skill/beam", -7.0)
	return ""


## A tick of the beam: everything harmable within its width of the line.
func _beam_tick(e: Dictionary) -> void:
	var holder := (e["node"] as Node3D).get_parent() as Node3D
	var a: Vector3 = holder.to_global(e["a"])
	var b: Vector3 = holder.to_global(e["b"])
	for x in _all():
		if not hittable(x):
			continue
		var c := centre(x)
		if Geometry3D.get_closest_point_to_segment(c, a, b).distance_to(c) <= float(e["width"]) + float(x.get("reach")):
			_harm(x, float(e["s"]["damage"]), a)


# --- Aegis Dome -------------------------------------------------------------------------

func _cast_dome(w: Node3D, s: Dictionary) -> String:
	var holder := fx_holder()
	if holder == null:
		return "Nowhere to cast it"
	if not _dome.is_empty() and is_instance_valid(_dome.get("node")):
		_dome["node"].queue_free()
	var mi := MeshInstance3D.new()
	mi.mesh = LOOK.dome_mesh()
	mi.material_override = LOOK.dome_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = LOOK.DOME_TINT
	light.light_energy = 1.2
	light.omni_range = 7.0
	light.shadow_enabled = false
	light.position = Vector3(0, 1.0, 0)
	mi.add_child(light)
	_dome = {"node": mi, "soak": float(s["soak"]), "left": float(s["time"]), "hit": 0.0, "t": 0.0}
	_place_dome(w)
	for x in foes_near(w.global_position, float(s["radius"]) * PX):   # (those too close: burnt as it rises)
		_harm(x, float(s["damage"]), w.global_position)
	Sfx.play("skill/dome", -6.0)
	return ""


func _place_dome(w: Node3D) -> void:
	var mi: Node3D = _dome["node"]
	var u: Vector3 = w.up()
	var f: Vector3 = w.facing - u * w.facing.dot(u)
	if f.length_squared() < 0.01:
		f = u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.FORWARD)
	var bas := Basis(u.cross(f).normalized() * -1.0, u, f.normalized()).orthonormalized()
	var grow := clampf(float(_dome["t"]) / 0.25, 0.05, 1.0)
	mi.global_transform = Transform3D(bas.scaled(Vector3.ONE * DOME_R * grow), w.global_position - u * 0.1)


## The dome up: it takes `dmg` first - what's left over (CosmosWalker.hurt).
func soak(dmg: float) -> float:
	if _dome.is_empty() or float(_dome["soak"]) <= 0.0:
		return dmg
	var took := minf(float(_dome["soak"]), dmg)
	_dome["soak"] = float(_dome["soak"]) - took
	_dome["hit"] = 1.0
	if float(_dome["soak"]) <= 0.0:
		_dome["left"] = minf(float(_dome["left"]), 0.25)   # (broken: it fades at once)
	return dmg - took


func dome_up() -> bool:
	return not _dome.is_empty() and float(_dome["soak"]) > 0.0 and float(_dome["left"]) > 0.0


# --- Each frame -------------------------------------------------------------------------

## The effects' holder in the world (moved with the floating origin, like the rest of the world's children).
func fx_holder() -> Node3D:
	var world: Node3D = cosmos.get("world") if cosmos else null
	if world == null:
		return null
	var h := world.get_node_or_null("SpellFx") as Node3D
	if h == null:
		h = Node3D.new()
		h.name = "SpellFx"
		world.add_child(h)
	return h


func _process(delta: float) -> void:
	aether = minf(AETHER_MAX, aether + AETHER_REGEN * delta)
	_gauge_t -= delta
	if _gauge_t <= 0.0:
		_gauge_t = 0.5
		_gauge()
	if _fx.is_empty() and _burns.is_empty() and _dome.is_empty():
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	var eye := cam.global_position if cam else Vector3.ZERO
	for i in range(_fx.size() - 1, -1, -1):
		var e: Dictionary = _fx[i]
		if not is_instance_valid(e["node"]):
			_fx.remove_at(i)
			continue
		e["t"] = float(e["t"]) + delta
		var over := false
		match str(e["kind"]):
			"arc":
				over = _arc_step(e, delta, eye)
			"beam":
				over = _beam_step(e, eye)
			"fireball":
				over = _fly_ball(e, delta)
			"flare":
				over = _flare_step(e)
		if over:
			e["node"].queue_free()
			if e.has("light") and is_instance_valid(e["light"]):
				e["light"].queue_free()
			_fx.remove_at(i)
	_burn_step(delta)
	_dome_step(delta)


func _arc_step(e: Dictionary, delta: float, eye: Vector3) -> bool:
	var t := float(e["t"])
	if t < 0.0:
		return false
	var mi: MeshInstance3D = e["node"]
	var light: OmniLight3D = e["light"]
	var holder := mi.get_parent() as Node3D
	if t >= ARC_LIFE:
		return true
	e["crawl"] = float(e["crawl"]) - delta
	if float(e["crawl"]) <= 0.0:   # (a new shape: the arc crawls; its ends follow what they're on)
		e["crawl"] = ARC_CRAWL
		var inv := holder.global_transform.affine_inverse()
		var a: Vector3 = inv * _point(e["from"]) if (e["from"] is Node3D and is_instance_valid(e["from"])) else e["a"]
		var b: Vector3 = inv * _point(e["to"]) if (e["to"] is Node3D and is_instance_valid(e["to"])) else e["b"]
		e["a"] = a
		e["b"] = b
		mi.mesh = LOOK.arc_mesh(a, b, inv * eye, _rng, float(e["width"]))
		mi.transform = Transform3D.IDENTITY
		light.position = b
	var k := 1.0 - t / ARC_LIFE
	mi.visible = true
	mi.set_instance_shader_parameter("fade", k * (0.55 + 0.45 * float(_rng.randf() > 0.25)))
	mi.set_instance_shader_parameter("flicker", 0.6)
	light.visible = true
	light.light_energy = 6.0 * k * k
	(light.get_child(0) as Node3D).scale = Vector3.ONE * maxf(0.05, k * (0.8 + 0.4 * _rng.randf()))
	if not bool(e["sparked"]):   # (where it strikes: a burst of sparks)
		e["sparked"] = true
		var fx := Fx.spawn("bolt_hit_ground", cosmos.world, holder.to_global(e["b"]), 1.0, Fx.basis_up(e["up"]))
		if fx:
			fx.set_tint(Color(0.7, 0.82, 1.0))
	return false


func _beam_step(e: Dictionary, eye: Vector3) -> bool:
	var t := float(e["t"])
	if t >= BEAM_LIFE:
		return true
	var mi: MeshInstance3D = e["node"]
	var holder := mi.get_parent() as Node3D
	var inv := holder.global_transform.affine_inverse()
	var w := BEAM_CORE * (1.0 + 0.15 * sin(t * 60.0))
	var a: Vector3 = e["a"]
	var b: Vector3 = e["b"]
	mi.mesh = LOOK.beam_mesh(a, b, inv * eye, w)
	mi.transform = Transform3D.IDENTITY
	var k := clampf(t / 0.06, 0.0, 1.0) * clampf((BEAM_LIFE - t) / 0.2, 0.0, 1.0)
	var n := mi.get_child_count()
	for i in n:   # (its glows: thickest at your hand, a shimmer running along it)
		var g := mi.get_child(i) as Node3D
		var f := (i + 0.5) / n
		g.position = a.lerp(b, f * f)
		g.scale = Vector3.ONE * k * (1.6 - 0.9 * f) * (0.8 + 0.2 * sin(t * 40.0 - i * 1.3))
	mi.set_instance_shader_parameter("fade", k)
	(e["light"] as OmniLight3D).light_energy = 5.0 * k
	var ticks := int(e["ticks"])
	while int(e["done"]) < ticks and t >= float(e["done"]) * (BEAM_LIFE * 0.8 / ticks):   # (its ticks spread over its life)
		e["done"] = int(e["done"]) + 1
		_beam_tick(e)
	return false


func _burn_step(delta: float) -> void:
	for i in range(_burns.size() - 1, -1, -1):
		var b: Array = _burns[i]
		if not is_instance_valid(b[0]) or b[0].get("dead") or int(b[2]) <= 0:
			_burns.remove_at(i)
			continue
		b[3] = float(b[3]) - delta
		if float(b[3]) <= 0.0:
			b[3] = BURN_TICK
			b[2] = int(b[2]) - 1
			_harm(b[0], float(b[1]), centre(b[0]))


func _dome_step(delta: float) -> void:
	if _dome.is_empty():
		return
	var mi = _dome["node"]
	var w = cosmos.get("walker")
	_dome["left"] = float(_dome["left"]) - delta
	_dome["t"] = float(_dome["t"]) + delta
	_dome["hit"] = maxf(0.0, float(_dome["hit"]) - delta * 3.0)
	if not is_instance_valid(mi) or w == null or not is_instance_valid(w) or float(_dome["left"]) <= 0.0:
		if is_instance_valid(mi):
			mi.queue_free()
		_dome = {}
		return
	_place_dome(w)
	mi.set_instance_shader_parameter("fade", clampf(float(_dome["left"]) / 0.4, 0.0, 1.0))
	mi.set_instance_shader_parameter("hit", float(_dome["hit"]))


## The aether gauge over the toolbar (made when missing: a game running before it existed gets it too).
func _gauge() -> void:
	var hud2d = cosmos.get("hud2d") if cosmos else null
	if hud2d == null or not is_instance_valid(hud2d) or hud2d.get_node_or_null("AetherGauge"):
		return
	var g: Control = load(GAUGE).new()
	g.name = "AetherGauge"
	g.set_meta("caster", self)
	hud2d.add_child(g)
