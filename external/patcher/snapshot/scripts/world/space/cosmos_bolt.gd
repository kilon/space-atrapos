class_name CosmosBolt
extends Node3D
## A rifle bolt on a planet in the 3D game: a tracer's glow, hitting the first
## creature, pirate or walker (whoever it's aimed at: `side` "player" hits animals
## and pirates, "enemy" hits you) in its way, or the ground. Checked as a segment
## each frame - no tunnelling at any speed.
## On a planet a shot flies as a real bullet does (the user's, 2026-12-17: "make bullet in game to have realistic numbers
## and mechanics"): it leaves the barrel at its gun's muzzle speed (a rifle ~900 m/s, a pistol ~370 - Gear's "muzzle"),
## the air slows it (quadratic drag: its speed after x m is muzzle * e^(-drag * x)), the world's gravity pulls it down
## (towards the planet's centre - a long shot drops: aim high), and it hits with the energy it has left (damage times
## (speed / muzzle)^2, never under a fifth). It flies till it's carried its gun's range, slowed under SLOWEST, or BALLISTIC_LIFE.
## In space and the monsters' orbs: straight, as before. (Its state in metas - live bolts hot-reload.)

const SPEED := 150.0              # (no longer a planet's shot's: those are ballistic - GUN, Gear's "muzzle")
const WATER := "res://scripts/world/space/water_body.gd"
const GUN := {"rifle": [880.0, 0.0011, 900.0], "pistol": [370.0, 0.0022, 420.0], "bow": [95.0, 0.0012, 260.0]}   # muzzle m/s, drag 1/m, range m - the people's guns (a bow: an arrow's)
const BALLISTIC_LIFE := 6.0       # s at most
const SLOWEST := 90.0             # m/s: slower than this it's spent - dropped (or under SPENT of its muzzle speed: an arrow)
const SPENT := 0.3
const LEAST_HIT := 0.2            # a spent shot's damage never under this share
const LIFE := 1.4
const SPACE_SPEED := 900.0       # (ships' lasers in space)
const PULSE_SPEED := 2600.0      # (yours: fast, on top of your ship's own speed - easy to land on a raider)
const PULSE_LIFE := 1.5
const PULSE_SLACK := 3.0         # m: your bolts' hits a little forgiving (a ship's outline isn't a ball)
const SPACE_LIFE := 2.6
const GLOW := preload("res://shaders/world/glow.gdshader")

static var _mesh: Mesh
const FXC := preload("res://scripts/world/fx/fx_ec.gd")
static var _mats := {}

var side := "player"
var damage := 20.0
var cosmos: Node
var velocity := Vector3.ZERO
var space := false
var tint := Color(0, 0, 0, 0)    # (a gun's own colour; none: the side's)
var orb := false                 # (a monster's slow orb: big, lives long)
var life := 0.0                  # s (0: the kind's own)
var slack := 0.0                 # m added to what it hits' reach
var big := false                 # (a station's heavy gun's: drawn bigger)
var _t := 0.0
var _hit := Vector3.INF          # (where it struck, when it's known nearer than the segment's end: a hull)
var _streak: MeshInstance3D


## `speed` (> 0): slower orbs (the monsters': bigger, longer-lived), `col` their colour.
static func fire(c: Node, from: Vector3, dir: Vector3, who: String, dmg: float, in_space := false, speed := 0.0, col := Color(0, 0, 0, 0)) -> CosmosBolt:
	var b := CosmosBolt.new()
	b.cosmos = c
	b.side = who
	b.damage = dmg
	b.space = in_space
	b.velocity = dir.normalized() * (speed if speed > 0.0 else (SPACE_SPEED if in_space else SPEED))
	if speed > 0.0:
		b.orb = true
		b.tint = col
	elif not in_space and who != "station" and who != "invader":   # (on a planet: a bullet's flight - a rifle's, unless told)
		var g: Array = GUN["rifle"]
		b.ballistic(dir, g[0], g[1], g[2])
	c.world.add_child(b)
	b.global_position = from
	var w = c.get("walker")
	if who == "player" and not in_space and w != null and is_instance_valid(w) and w.get("planet") != null:   # (heard: your gunshot on your world - where and when, planet-local - pirate_director's ships)
		var pl: Node3D = w.get("planet")
		c.set_meta("gunfire", [pl.get_instance_id(), pl.to_local(from), Time.get_ticks_msec()])
	return b


func _ready() -> void:
	if _mesh == null:
		_mesh = FXC.card(Vector2(1.1, 1.1))   # (a level-0 quad object)
	if not _mats.has(side):
		var m := ShaderMaterial.new()
		m.shader = GLOW
		m.set_shader_parameter("tint", Color(0.4, 0.9, 1.0) if side == "player" else Color(1.0, 0.35, 0.2))
		m.set_shader_parameter("intensity", 3.0)
		m.set_shader_parameter("core", 0.3)
		_mats[side] = m
	var mi := MeshInstance3D.new()   # (one glow: a bolt is one draw)
	mi.mesh = _mesh
	if tint.a > 0.0:
		var key := tint.to_html()
		if not _mats.has(key):
			var m := ShaderMaterial.new()
			m.shader = GLOW
			m.set_shader_parameter("tint", tint)
			m.set_shader_parameter("intensity", 3.0)
			m.set_shader_parameter("core", 0.3)
			_mats[key] = m
		mi.material_override = _mats[key]
	if space:
		mi.scale = Vector3.ONE * (16.0 if orb else (11.0 if big else 5.0))
	if mi.material_override == null:
		mi.material_override = _mats[side]
	mi.material_override.render_priority = 4   # (after a gas giant's air (2, GasSkyLook): seen inside it)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.95 else Vector3.RIGHT)


## A bullet's flight (on a planet): `muzzle` m/s along `dir`, `drag` per metre, carried at most `reach` m. Called by fire()
## (a rifle's); again by a gun of its own (the walker's: Gear's numbers; an NPC's pistol: gun()). Its state one Dictionary
## (meta "ball", changed in place each frame - one lookup, nothing written back: cheap however many fly).
func ballistic(dir: Vector3, muzzle: float, drag: float, reach: float) -> void:
	velocity = dir.normalized() * muzzle
	var pl = get_meta("ball")["pl"] if has_meta("ball") else null
	set_meta("ball", {"v0": muzzle, "k": drag, "reach": reach, "dmg0": damage, "gone": 0.0,
		"slow": minf(SLOWEST, muzzle * SPENT), "pl": pl})


## An NPC's gun by its class ("rifle", "pistol", "bow"): its muzzle speed, drag and range.
func gun(kind: String) -> CosmosBolt:
	if has_meta("ball"):
		var g: Array = GUN.get(kind, GUN["rifle"])
		ballistic(velocity, g[0], g[1], g[2])
	return self


## Not a bullet: a spell's fire (a demon's) - straight and slow, at SPEED, as before.
func spell() -> CosmosBolt:
	if has_meta("ball"):
		remove_meta("ball")
	velocity = velocity.normalized() * SPEED
	return self


## This frame's flight of a bullet: drag and gravity on its velocity, the segment it covers (from where it is), its
## damage what its speed has left; Vector3.INF when it's spent (carried its range, too slow). A few multiplies: no
## lookups but its own Dictionary, the world found once.
func _fly(a: Vector3, delta: float) -> Vector3:
	var st: Dictionary = get_meta("ball")
	var v0 := velocity
	var s := v0.length()
	var v := v0 / (1.0 + float(st["k"]) * s * delta)   # (quadratic drag, stepped implicitly: never turns it round)
	var pl = st["pl"]
	if pl == null:   # (its world: once)
		pl = cosmos.planet_below(a, 200.0) if cosmos != null and cosmos.has_method("planet_below") else null
		st["pl"] = pl if pl != null else false
	if pl is Node3D and is_instance_valid(pl):
		v += (pl.global_position - a).normalized() * (CosmosWalker.GRAVITY * delta)   # (the world's pull: the shot drops)
	velocity = v
	var b := a + (v0 + v) * (0.5 * delta)
	var gone: float = float(st["gone"]) + a.distance_to(b)
	st["gone"] = gone
	var sv := v.length()
	var r := sv / float(st["v0"])
	damage = float(st["dmg0"]) * maxf(r * r, LEAST_HIT)   # (the energy left)
	if gone > float(st["reach"]) or sv < float(st["slow"]):
		return Vector3.INF
	return b


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	var a := global_position
	var b := a + velocity * delta
	if has_meta("ball"):   # (a bullet: drag, gravity, its range)
		b = _fly(a, delta)
		if b == Vector3.INF or _t > BALLISTIC_LIFE:
			queue_free()
			return
	elif _t > (12.0 if orb else (life if life > 0.0 else (SPACE_LIFE if space else LIFE))):
		queue_free()
		return
	if step(a, b):
		_impact(_hit if _hit != Vector3.INF else b)
		queue_free()
		return
	global_position = b


## Where it struck: a flash and sparks (the effects "bolt_hit" in space, "bolt_hit_ground"
## on a planet - data/effects.json), in its colour, sprayed back the way it came.
func _impact(at: Vector3) -> void:
	if cosmos == null or cosmos.get("world") == null:
		return
	var col := tint if tint.a > 0.0 else (Color(0.4, 0.9, 1.0) if side == "player" else Color(1.0, 0.35, 0.2))
	var back := -velocity.normalized()
	var fx: Fx
	if has_meta("water") and is_instance_valid(get_meta("water")):   # (into the water)
		var wp: Node3D = get_meta("water")
		(load(WATER) as GDScript).call("splash", cosmos, wp, wp.to_local(at), 0.7)
	elif space:
		fx = Fx.spawn("bolt_hit", cosmos.world, at, 2.5 if orb else (1.8 if big else 1.0), Fx.basis_up(back))
	else:
		var pl = cosmos.planet_below(at, 50.0) if cosmos.has_method("planet_below") else null
		var up: Vector3 = (at - pl.global_position).normalized() if pl else back
		fx = Fx.spawn("bolt_hit_ground", cosmos.world, at, 1.0, Fx.basis_up((up + back).normalized()))
	if fx:
		fx.set_tint(col.lerp(Color.WHITE, 0.3))
	if side == "player" and not space and cosmos.get("walker") != null:   # (heard where it struck: npc_awareness - [planet id, planet-local, msec])
		var pw = cosmos.walker.get("planet") if is_instance_valid(cosmos.walker) else null
		if pw is Node3D:
			cosmos.set_meta("bolt_struck", [pw.get_instance_id(), (pw as Node3D).to_local(at), Time.get_ticks_msec()])


## The segment a -> b this frame: true if it hit something (and dealt it).
func step(a: Vector3, b: Vector3) -> bool:
	if cosmos == null:
		return false
	var targets: Array = []
	var shared := not space and (side == "player" or side == "enemy")   # (a world's shots: their targets gathered once a frame, for all of them)
	var key := "bolt_targets_" + side
	if shared:
		var got = cosmos.get_meta(key) if cosmos.has_meta(key) else null
		if got is Array and int(got[0]) == Engine.get_process_frames():
			targets = got[1]
	if not targets.is_empty():
		pass
	elif side == "player":
		if space:
			targets.append_array(cosmos.npc_ships)
			for m in cosmos.monsters:   # (along their bodies)
				if is_instance_valid(m) and not m.dead and m.bolt_hit(a, (b - a).normalized(), a.distance_to(b)):
					m.hurt(damage, a)
					return true
			if cosmos.gas:
				for w in cosmos.gas.whales:   # (the sky whales of a gas giant's air)
					if is_instance_valid(w) and not w.dead and w.bolt_hit(a, (b - a).normalized(), a.distance_to(b)):
						w.hurt(damage, a)
						return true
			if cosmos.law and cosmos.law.player_bolt(a, b, damage):   # (a station's parts: a crime, or war)
				return true
		else:
			targets.append_array(cosmos.creatures)
			targets.append_array(cosmos.npcs)
	elif side == "station":   # (a station's guns: at invaders and raiders)
		for x in cosmos.npc_ships:
			if is_instance_valid(x) and x.kind in ["invader", "pirate"]:
				targets.append(x)
	elif side == "invader":   # (at the station it besieges: the point it aimed at)
		return cosmos.law == null or cosmos.law.invader_bolt(self, a, b)
	elif space:
		targets.append(cosmos.ship)
	elif cosmos.walker:
		targets.append(cosmos.walker)
	if side == "player" and not (shared and cosmos.has_meta(key) and int(cosmos.get_meta(key)[0]) == Engine.get_process_frames()):   # (what else your shots can hit - group "bolt_foe": the giant squid, the wrecks' sharks)
		targets.append_array(cosmos.get_tree().get_nodes_in_group("bolt_foe"))
	if shared:
		cosmos.set_meta(key, [Engine.get_process_frames(), targets])
	var seg := b - a
	var L := seg.length()
	var dir := seg / maxf(L, 0.0001)
	var pl: CosmosPlanet = null
	var wet := INF
	if not space:   # (the water in its way: a splash, and it's spent a couple of metres under - water_body.gd)
		pl = cosmos.planet_below(b, 50.0)
		if pl and pl.shape.sea == 1:
			wet = (load(WATER) as GDScript).call("shot_in", pl, a, b)
			if wet < INF:
				L = minf(L, wet + 2.4)
				b = a + dir * L
	var hull_t: float = cosmos.hull_hit(a, dir, L) if not space and cosmos.has_method("hull_hit") else INF   # (a landed ship's hull in its way: CosmosHullGrid)
	if not space:   # (a camp's palisade and tents, a town's walls, trunks and boulders: struck, and whoever's behind them safe)
		hull_t = minf(hull_t, (load("res://scripts/world/space/bolt_block.gd") as GDScript).call("block_t", cosmos, a, dir, minf(L, hull_t), true, pl))
	for t in targets:
		if not is_instance_valid(t) or t.get("dead"):
			continue
		var r: float = t.get("reach") if t.get("reach") != null else 0.6
		if orb and t is CosmosShip:
			r = 12.0   # (the orbs: your hitbox smaller than your hull - hard to dodge, but dodgeable)
		var centre: Vector3 = t.global_position if space else t.global_position + (t.up() if t.has_method("up") else Vector3.UP) * maxf(r * 0.8, 0.9)
		var tc := clampf((centre - a).dot(dir), 0.0, L)
		if tc > hull_t:
			continue   # (behind the hull: it takes it)
		if (a + dir * tc).distance_to(centre) < r + 0.25 + slack:
			if side == "player" and space and cosmos.law:
				cosmos.law.player_hit(t)
			var calm: bool = side == "station" and not t.get("hostile")
			if has_meta("fleet"):
				t.set_meta("fleet_hit", get_meta("fleet"))   # (a megaship's escort's: its kill, not yours)
			elif side == "player":
				t.set_meta("player_hit", true)
			t.hurt(damage, a)
			if calm and is_instance_valid(t):
				t.hostile = false   # (a station's fire turns no one on you)
			return true
	if hull_t <= L:
		_hit = a + dir * hull_t
		return true   # (struck a ship's hull - sparks off it, no harm done)
	# What's been built (yours): the piece it strikes worn (CosmosBuilds) - anyone's bolts.
	if cosmos.get("builds") and cosmos.builds.bolt_hit(a, dir, L, damage):
		return true
	# A dungeon's walls.
	for d in cosmos.dungeons_live():
		if d.cam_hit(a, dir, L) < L:
			return true
	# The ground.
	if pl == null and space:
		pl = cosmos.planet_below(b, 50.0)
	if pl:
		if wet < INF:
			_hit = a + dir * wet
			set_meta("water", pl)
			return true
		var local := pl.to_local(b)   # (planet-local: its ground's frame)
		if pl.shape.carved_near(local):   # (dug ground - a cave, a dungeon, a tunnel: its rock, not the face above)
			if pl.shape.density(local) < 0.0:
				return true
		elif local.length() < pl.radius + pl.shape.surface(local.normalized()):
			return true
		if CosmosRoads.deck_solid(pl, local) or CosmosRoads.deck_solid(pl, pl.to_local(a.lerp(b, 0.5))):   # (a bridge's stone)
			return true
	return false
