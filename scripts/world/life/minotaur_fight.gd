extends RefCounted
## The Minotaur's own fight (CosmosNpc, role "minotaur": the Labyrinth's master, in the hall at its heart) - loaded by
## path (no class of its own: a live reload takes it), its state on him as metas (his script gains no variables):
##   on his throne ("throne", "throne_seat_l" - in the maze's frame, "arena_in" - set by Cosmos._labyrinth_wake): seated (throne_idle) till
##     you come into his hall or hurt him - then up with a roar (throne_rise) and at you;
##   "mino": what he's doing - {"do": "rise" / "swing" / "leap", "t": s in it, ...}; none: closing on you;
##   "leap_cd": s till he may leap again.
## His blows: the labrys swung in both fists (axe_swing, axe_overhead, axe_backhand - each landing on its clip's "hit"
## frame, REACH m in front of him); at range (LEAP_MIN..LEAP_MAX m, you in sight, now and then) he leaps at you - a
## crouch, an arc through the air to where you stood, a slam into the ground (leap_slam's "land"): everything within
## SLAM_R m hurt, the nearer the worse; the camera jolted, dust thrown up, a boom. Kept in the maze's solids throughout
## (CosmosDungeon.push / floor_top: the hall's size isn't his business).

const REACH := 3.4          # m from him: where his blows land (the bits ~1.1 m in front of the model, x1.6, and their width)
const CLOSE := 2.6          # m: he closes to this, then swings (each swing steps in)
const ARC := 0.42           # (cos: you within ~65 degrees of his front, for a blow to land)
const STEP_IN := 2.4        # m/s: his step into a blow, till its hit
const RUN := 4.4            # m/s: closing on you
## A blow's damage (before the Labyrinth's dmg_k, 2.5: 75 / 95 / 65), its clip's hit frame (moves.py) and its frames.
const BLOWS := {"axe_swing": [30.0, 14, 31], "axe_overhead": [38.0, 15, 37], "axe_backhand": [26.0, 12, 29]}
const AFTER_BLOW := [0.35, 0.9]   # s before the next blow, after one ends
## The leap: from LEAP_MIN to LEAP_MAX m away; LEAP_EVERY s apart (and not at once after the throne); the clip's frames
## (moves.py leap_slam: the feet leave the ground at OFF, land at LAND, the clip N long); the flight's time and height
## by its length; the slam's reach and damage (before dmg_k: 90 at its middle, a quarter of that at its edge).
const LEAP_MIN := 8.0
const LEAP_MAX := 30.0
const LEAP_EVERY := [6.0, 10.0]
const LEAP_OFF := 13
const LEAP_LAND := 27
const LEAP_N := 53
const LEAP_SHORT := 1.6     # m: he lands that much short of where you stood (his labrys comes down on you)
const SLAM_R := 5.5
const SLAM_DMG := 36.0
const SLAM_EDGE := 0.25
const RISE_N := 57          # (throne_rise: its frames, its roar's)
const ROAR_AT := 34
const FPS := 30.0


## His frame (Cosmos's _dungeon_fight, for the Minotaur): true when it's been handled here.
static func step(n, delta: float, me: Node3D, to: Vector3, d: float) -> bool:
	var dg: CosmosDungeon = n.dungeon
	var st: Dictionary = n.get_meta("mino", {})
	if n.yielded or n.dead:
		if not st.is_empty():   # (beaten mid-leap or mid-blow: down where he is)
			_settle(n)
		return false
	if n.has_meta("throne"):
		_throne(n, me)
		return true
	var you: bool = me != null and d < INF
	n.set_meta("leap_cd", float(n.get_meta("leap_cd", 3.0)) - delta)
	match str(st.get("do", "")):
		"rise":
			_rising(n, st, delta)
			return true
		"leap":
			_leaping(n, st, delta, me)
			return true
		"swing":
			_swinging(n, st, delta, me, to, d)
			return true
	n._fire -= delta
	var move := Vector3.ZERO
	if you and d < 40.0:
		n.facing = to.normalized() if d > 0.1 else n.facing
		if d >= LEAP_MIN and d <= LEAP_MAX and float(n.get_meta("leap_cd")) <= 0.0 and _sees(n, me) and _leap(n, me):
			return true
		if d > CLOSE:
			move = n.facing * RUN
			n._play("run")
		elif n._fire <= 0.0:
			_blow(n)
			return true
		else:
			n._play("guard")
	else:
		n._play("guard")
	_place(n, move * delta)
	return true


## Hurt (CosmosNpc.hurt): true when he doesn't flinch - on his throne he rises instead; mid-blow, mid-leap or
## rising he takes it unmoved; in a fight he never staggers.
static func on_hurt(n) -> bool:
	if n.yielded or n.dead:
		_settle(n)
		return false
	if n.has_meta("throne"):
		_rise(n)
	return true


## Seated, waiting: held on the throne's seat (its transform: his feet's place, facing out) till you come into his
## hall (arena_in) - or near him without it.
static func _throne(n, me: Node3D) -> void:
	var seat: Transform3D = n.get_meta("throne_seat", n.global_transform)   # (an old one: in world space)
	if n.has_meta("throne_seat_l"):   # (the maze's frame: the floating origin shifts the world, not the maze's own)
		seat = n.dungeon.global_transform * (n.get_meta("throne_seat_l") as Transform3D)
	n.global_transform = seat
	n._tl = n.dungeon.to_local(seat.origin)
	var f: Vector3 = n.dungeon.global_basis.inverse() * -seat.basis.z
	f.y = 0.0
	if f.length() > 0.1:
		n.facing = f.normalized()
	n._play("throne_idle")
	if me == null or not is_instance_valid(me) or me.get("downed"):
		return
	var cb = n.get_meta("arena_in", null)
	var inside: bool = cb.call(me.global_position) if cb is Callable and (cb as Callable).is_valid() \
		else me.global_position.distance_to(seat.origin) < 14.0
	if inside:
		_rise(n)


static func _rise(n) -> void:
	n.remove_meta("throne")
	n.set_meta("mino", {"do": "rise", "t": 0.0, "roared": false})
	n.set_meta("leap_cd", 2.5)
	n._play("throne_rise", true)


## Up from the throne where he sat (the clip stands him on the root - his feet's place): a roar at its moment, then the fight.
static func _rising(n, st: Dictionary, delta: float) -> void:
	st["t"] = float(st["t"]) + delta
	if not st["roared"] and float(st["t"]) >= ROAR_AT / FPS:
		st["roared"] = true
		_sound(n, "space/monster_roar", -2.0, 0.05, 0.75)
		_shake(n, 0.25)
	if float(st["t"]) >= RISE_N / FPS:
		n.remove_meta("mino")
		n._fire = 0.4
		n._play("guard")
	_place(n, Vector3.ZERO)


## A blow: one of the three swings, a step in toward you till it lands.
static func _blow(n) -> void:
	var names := BLOWS.keys()
	var last := str(n.get_meta("last_blow", ""))
	var clip: String = names[n._rng.randi() % names.size()]
	if clip == last:   # (not the same one twice running)
		clip = names[(names.find(clip) + 1 + n._rng.randi() % (names.size() - 1)) % names.size()]
	n.set_meta("last_blow", clip)
	n.set_meta("mino", {"do": "swing", "clip": clip, "t": 0.0, "hit": false})
	n._play(clip, true)


static func _swinging(n, st: Dictionary, delta: float, me: Node3D, to: Vector3, d: float) -> void:
	var b: Array = BLOWS[st["clip"]]
	var hit_t := float(b[1]) / FPS
	st["t"] = float(st["t"]) + delta
	var t := float(st["t"])
	var move := Vector3.ZERO
	if t < hit_t and d < INF:
		if t < hit_t - 0.12 and d > 0.1:   # (turning after you till just before it falls)
			n.facing = n.facing.slerp(to.normalized(), minf(1.0, delta * 6.0)).normalized()
		if d > CLOSE * 0.75:
			move = n.facing * STEP_IN
	if t >= hit_t and not st["hit"]:
		st["hit"] = true
		_sound(n, "skill/whoosh", -3.0, 0.1, 0.7)
		if d <= REACH and d < INF and n.facing.dot(to.normalized() if d > 0.1 else n.facing) >= ARC:
			me.hurt(float(b[0]) * n.dmg_k, n)
			_sound(n, "skill/punch", 0.0, 0.1, 0.6)
			_shake(n, 0.12)
		if st["clip"] == "axe_overhead":   # (the bits into the floor)
			_dust(n, n.global_position + n.global_basis * Vector3(0, 0, -1.8), 2.2)
	if t >= float(b[2] - 1) / FPS:
		n.remove_meta("mino")
		n._fire = n._rng.randf_range(AFTER_BLOW[0], AFTER_BLOW[1])
		n._play("guard")
	_place(n, move * delta)


## Whether you're in his sight: nothing of the maze's between his eyes and you.
static func _sees(n, me: Node3D) -> bool:
	var u: Vector3 = n.up()
	var a: Vector3 = n.global_position + u * 2.6
	var b := me.global_position + u * 1.2
	var cb = n.get_meta("arena_in", null)
	if cb is Callable and (cb as Callable).is_valid() and not cb.call(me.global_position):
		return false   # (out of his hall: he won't leap out of it)
	return n.dungeon.cam_hit(a, (b - a).normalized(), a.distance_to(b)) == INF


## A leap at you: where you stand (a little short), on the floor there, kept out of the maze's solids - its
## flight's time and height by its length. False if there's nowhere to land.
static func _leap(n, me: Node3D) -> bool:
	var dg: CosmosDungeon = n.dungeon
	var yl := dg.to_local(me.global_position)
	var from: Vector3 = n._tl
	var flat := Vector3(yl.x - from.x, 0.0, yl.z - from.z)
	var L := flat.length()
	if L < 1.0:
		return false
	var dir := flat / L
	var at := Vector3(yl.x, yl.y, yl.z) - dir * LEAP_SHORT
	at += dg.push(at, 0.4 * n.scale_k)
	at.y = dg.floor_top(Vector3(at.x, yl.y + 0.6, at.z))
	if at.y < -40.0:
		return false
	var cb = n.get_meta("arena_in", null)
	if cb is Callable and (cb as Callable).is_valid() and not cb.call(dg.to_global(at)):
		return false
	var span := Vector2(at.x - from.x, at.z - from.z).length()
	var T := clampf(0.3 + span * 0.036, 0.6, 1.4)
	n.facing = dir
	n.set_meta("mino", {"do": "leap", "t": 0.0, "from": from, "to": at, "T": T, "h": 1.4 + span * 0.11, "air": false, "landed": false})
	n.set_meta("leap_cd", n._rng.randf_range(LEAP_EVERY[0], LEAP_EVERY[1]))
	n._play("leap_slam", true)
	return true


static func _leaping(n, st: Dictionary, delta: float, me: Node3D) -> void:
	var off := LEAP_OFF / FPS
	var T := float(st["T"])
	st["t"] = float(st["t"]) + delta
	var t := float(st["t"])
	var from: Vector3 = st["from"]
	var to: Vector3 = st["to"]
	if t < off:   # (the crouch: still, gathering)
		_place(n, Vector3.ZERO)
		return
	if t < off + T:   # (in the air: along the arc, the clip's flight stretched to it)
		if not st["air"]:
			st["air"] = true
			if n._anim:
				n._anim.speed_scale = ((LEAP_LAND - LEAP_OFF) / FPS) / T
			_sound(n, "skill/leap", -2.0, 0.08, 0.7)
		var u := (t - off) / T
		var p := from.lerp(to, u)
		p.y += 4.0 * float(st["h"]) * u * (1.0 - u)
		p += n.dungeon.push(p, 0.4 * n.scale_k)   # (out of the maze's walls and pillars, in the air too)
		n._tl = p
		_put(n)
		return
	if not st["landed"]:
		st["landed"] = true
		if n._anim:
			n._anim.speed_scale = 1.0
			n._anim.seek(LEAP_LAND / FPS, true)
		n._tl = Vector3(to.x, n._tl.y, to.z)
		_place(n, Vector3.ZERO)
		_slam(n, me)
	_place(n, Vector3.ZERO)
	if t >= off + T + (LEAP_N - LEAP_LAND) / FPS:
		n.remove_meta("mino")
		n._fire = n._rng.randf_range(AFTER_BLOW[0], AFTER_BLOW[1])
		n._play("guard")


## The slam: around where the labrys struck (in front of his feet) everything within SLAM_R m is hurt, the nearer
## the worse; the ground jolts (the camera, by how near you are), dust, a boom.
static func _slam(n, me: Node3D) -> void:
	var at: Vector3 = n.global_position + n.global_basis * Vector3(0, 0, -1.2)
	var u: Vector3 = n.up()
	var hurt := []
	if me != null and is_instance_valid(me) and not me.get("downed"):
		hurt.append(me)
	if n.cosmos:
		for x in n.cosmos.npcs:
			if is_instance_valid(x) and x != n and not x.get("dead") and x.get("dungeon") == n.dungeon:
				hurt.append(x)
	for x: Node3D in hurt:
		var v := x.global_position - at
		var dist := (v - u * v.dot(u)).length()
		if dist < SLAM_R and absf(v.dot(u)) < 3.0:
			var dmg: float = SLAM_DMG * n.dmg_k * lerpf(1.0, SLAM_EDGE, dist / SLAM_R)
			if x == me:
				x.hurt(dmg, n)
			else:
				x.hurt(dmg, n.global_position)
	var near := INF
	if me != null and is_instance_valid(me):
		near = me.global_position.distance_to(at)
	_shake(n, clampf(1.1 - near / 22.0, 0.15, 0.9))
	_sound(n, "space/boom_big", 2.0, 0.08, 0.55)
	_sound(n, "skill/land", 0.0, 0.1, 0.6)
	_dust(n, at, 6.0)


## Beaten mid-leap or mid-blow: on the floor where he is, the clip's speed back.
static func _settle(n) -> void:
	n.remove_meta("mino")
	n.remove_meta("throne")
	if n._anim:
		n._anim.speed_scale = 1.0
	if is_instance_valid(n.dungeon):
		n._tl.y = n.dungeon.floor_top(n._tl + Vector3(0, 0.6, 0))
		_put(n)


## Moved by `move` (dungeon-local) along the floor - out of the solids, up a step at most - and placed, facing.
static func _place(n, move: Vector3) -> void:
	var dg: CosmosDungeon = n.dungeon
	n._tl += move
	n._tl += dg.push(n._tl, 0.4 * n.scale_k)
	n._tl.y = dg.floor_top(n._tl + Vector3(0, 0.05, 0))
	_put(n)


static func _put(n) -> void:
	var dg: CosmosDungeon = n.dungeon
	n.global_position = dg.to_global(n._tl)
	var u := dg.global_basis.y
	var f: Vector3 = dg.global_basis * n.facing
	f = (f - u * f.dot(u)).normalized()
	if f.length() > 0.5:
		n.global_basis = Basis.looking_at(f, u)


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


## A sound of his, fainter the further you are (Sfx's own players aren't placed in the world).
static func _sound(n, key: String, db: float, pitch: float, pitch_k := 1.0) -> void:
	if _headless() or Sfx.takes(key).is_empty():
		return
	var f: Node3D = n.cosmos.focus() if n.cosmos and n.cosmos.has_method("focus") else null
	var dist: float = f.global_position.distance_to(n.global_position) if f else 0.0
	var p := Sfx.play(key, db - clampf(dist * 0.35, 0.0, 30.0), pitch)
	if p:
		p.pitch_scale *= pitch_k   # (a big beast's: deeper)


static func _shake(n, amount: float) -> void:
	var cam = n.cosmos.get("cam") if n.cosmos else null
	if cam and is_instance_valid(cam) and cam.has_method("shake"):
		cam.shake(amount)


static func _dust(n, at: Vector3, size: float) -> void:
	if _headless() or n.cosmos == null or n.cosmos.get("world") == null:
		return
	var u: Vector3 = n.up()
	var fx: Fx = Fx.spawn("dust_land", n.cosmos.world, at + u * 0.2, size / 2.0, Fx.basis_up(u))
	if fx:
		fx.set_tint(Color(0.62, 0.56, 0.48))
