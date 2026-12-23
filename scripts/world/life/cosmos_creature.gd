class_name CosmosCreature
extends Node3D
## An animal of a planet in the 3D game (stage 3), built from its species
## (CosmosFauna): a body, legs on hip pivots, a neck and head (eyes that
## glow, horns, a crest), a tail - all shared unit meshes scaled, in the
## species' patterned skin (creature.gdshader). It walks the planet's ground
## (PlanetShape) like the walker, legs swinging with its speed. Grazers
## wander and flee when you come close; skittish ones bolt sooner; predators
## hunt you within their range and bite; hit, it flinches, and at no health
## it falls over and is gone a few seconds later.

const SHADER := preload("res://shaders/world/creature.gdshader")
const CLIPS := preload("res://scripts/world/life/creature_clips.gd")   # (the clips saved in the Animation editor: they drive the pivots / skeleton)
const SIGHT := {"grazer": 14.0, "skittish": 26.0, "predator": 38.0, "calm": 0.0}   # (calm: it lets you come - a mushroom mammoth)

var _turn := SmoothTurn.new(6.0, 6.0, 12.0)
var kind := {}
var planet: CosmosPlanet
var cosmos: Node
var hp := 40.0
var max_hp := 40.0
var dead := false
var velocity := Vector3.ZERO
var facing := Vector3.FORWARD
var state := "wander"            # wander, idle, flee, hunt, dead
var _goal := Vector3.ZERO        # planet-local
var _t := 0.0
var _phase := 0.0
var _bite_cd := 0.0
var _hurt := 0.0
var _dead_t := 0.0
var _legs: Array = []            # [pivot, side offset in the gait]
var _head: Node3D
var _tail: Node3D
var _body: Node3D
var _rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial
var reach := 1.0                 # its size (collisions, bites, hits)
var _wings: Array = []           # [pivot, side] (birds, moths, rays)
var _tentacles: Array = []       # [pivot, phase] (drifting jellies)
var _alt := 0.0                  # (how high it flies or floats now)
var _fly: MeshInstance3D         # (a dragonfly: its own model - CosmosDragonfly)
var _wmat: ShaderMaterial        # (... its wings, beaten in their shader)
var _fly_wait := false           # (... its mesh still being made on a worker)
var _beat := 0.0
var _dart_t := 0.0
var _darting := false
var _hover := 0.0
var _last_flat := Vector3.ZERO
var _ray: MeshInstance3D         # (an aeromanta: its own model - CosmosAeromanta)
var _ray_wait := false
var _wave := 0.3                 # (... how deep its wing waves are now)
var _stroking := false
var _bend := 0.0
var _fox: MeshInstance3D         # (a model on its own rig - a red fox's (CosmosFox), a mushroom mammoth's (CosmosMammoth))
var _rig                         # (... its Rig: CosmosFox.Rig / CosmosMammoth.Rig)
var _fox_wait := false
var _pace := 1.0
var _kit: CreatureLook.Baked     # (the kit's meshes on their way from a worker - CreatureLook.dress)
var _kit_groups: Array = []      # (... the pivots they hang on)
var _swing := 0.0                # (how far its legs swing now: eased, no snap between a walk and a stand)
var _fold := 1.0                 # (its wings: 1 folded along its flanks, 0 spread)



func setup(k: Dictionary, pl: CosmosPlanet, seed: int) -> void:
	kind = k
	planet = pl
	_rng.seed = seed
	max_hp = float(k["hp"])
	hp = max_hp
	name = str(k["name"])
	_mat = CreatureLook.shared_material(k) if pl != null else null
	var shared := _mat != null
	if not shared:
		_mat = CreatureLook.material(k)
	var s: float = float(k["size"]) * float(k["scale"])
	var root := Node3D.new()
	root.scale = Vector3.ONE * s
	add_child(root)
	var b: Vector3 = k["body"]
	var legs: int = k["legs"]
	var ll: float = k["leg_len"]
	var hip := ll if legs > 0 else b.y * 0.45
	_body = Node3D.new()
	_body.position.y = hip + b.y * 0.35
	root.add_child(_body)
	if str(k.get("model", "")) == "dragonfly":
		_dragonfly(k)
		reach = maxf(b.z, b.x) * 0.55 * s + 0.2
		_new_goal()
		return
	if str(k.get("model", "")) in ["fox", "mammoth"] or RIGGED.has(str(k.get("model", ""))):
		_fox_build(k)
		reach = maxf(b.z, b.x) * 0.55 * s + 0.2
		if _giant():
			var dino := not (_rig is CosmosMammoth.Rig)   # (a dinosaur: its model's own measures, in metres)
			reach = float(_rigged().REACH) * s if dino else 1.1 * s   # (its bulk: shots, bites - a towering beast)
			add_to_group("cam_solid")   # (the camera stops short of it - cam_hit)
			set_meta("cam_reach", float(_rigged().CAM_REACH) * s if dino else 2.2 * s)
		_new_goal()
		return
	if str(k.get("model", "")) == "aeromanta":
		_aeromanta(k)
		reach = maxf(b.z, b.x) * 0.55 * s + 0.2
		_new_goal()
		return
	set_meta("skin_shared", shared)   # (_own_skin; not the rigged ones' above: each has its own)
	var parts := CreatureLook.dress(_body, k, _mat, pl != null)   # (its body, legs, head, tail... - CreatureLook's kit, edited in Morpheas)
	_kit = parts.get("kit")   # (the game's: its species' meshes being made on a worker - hung on its pivots when they're done)
	_kit_groups = parts.get("groups", [])
	_legs = parts["legs"]
	_head = parts["head"]
	_tail = parts["tail"]
	_wings = parts["wings"]
	_tentacles = parts["tentacles"]
	if CreatureLook.plan_of(k) == "serpent":
		set_meta("dragon_v", int(k.get("dragon", 0)))   # (the look it was built with - _dragon_due)
	reach = maxf(b.z, b.x) * 0.55 * s + 0.2
	_new_goal()


## A dragonfly: one mesh (its body and four wings - two surfaces), shared by
## them all; its own two materials (the flash, the beat). The mesh is made on a
## worker - until it's ready nothing shows.
func _dragonfly(k: Dictionary) -> void:
	var mats := CosmosDragonfly.materials(k["c1"], k["c2"])
	_mat = mats[0]
	_wmat = mats[1]
	_fly = MeshInstance3D.new()
	_fly.visibility_range_end = 220.0
	_body.add_child(_fly)
	_head = Node3D.new()   # (its head part of the one mesh: nothing to turn)
	_body.add_child(_head)
	_beat = _rng.randf() * TAU
	_dart_t = _rng.randf_range(0.3, 1.5)
	_hover = _rng.randf() * 10.0
	if CosmosDragonfly.is_ready():
		_fly_attach()
	else:
		CosmosDragonfly.start()
		_fly_wait = true


func _fly_attach() -> void:
	_fly_wait = false
	_fly.mesh = CosmosDragonfly.mesh()
	_fly.set_surface_override_material(0, _mat)
	_fly.set_surface_override_material(1, _wmat)


## The rigged animals whose model is a script loaded by path (no class name - live code): the dinosaurs, ECurve looks
## on skeletons (DinoKit).
const RIGGED := {"triceratops": "res://scripts/world/life/cosmos_triceratops.gd", "trex": "res://scripts/world/life/cosmos_trex.gd"}
const RAMPAGE := "res://scripts/world/life/rampage.gd"   # (a species' "rampage": it goes for everything alive near it - the tyrannosaur)


## The model class of a rigged animal (kind "model"): CosmosFox, CosmosMammoth, a dinosaur's (RIGGED).
func _rigged() -> GDScript:
	var id := str(kind.get("model", ""))
	if RIGGED.has(id):
		return load(RIGGED[id])
	return CosmosMammoth if id == "mammoth" else CosmosFox


## A towering beast (a mushroom mammoth, a dinosaur): the camera, the walker and shots mind its bulk.
func _giant() -> bool:
	return _rig is CosmosMammoth.Rig or (_rig != null and _rig.get("giant") == true)


## A red fox, a mushroom mammoth: one skinned mesh (one surface) shared by all of
## its kind - made on a worker, nothing shown until it's ready - on its own
## skeleton, which its Rig poses.
func _fox_build(k: Dictionary) -> void:
	var m := _rigged()
	_mat = m.material(k["c1"], k["c2"])
	_body.position.y = 0.0   # (its model stands on the ground)
	var sk: Skeleton3D = m.skeleton()
	_body.add_child(sk)
	_fox = MeshInstance3D.new()
	_fox.visibility_range_end = 480.0 if m == CosmosMammoth or RIGGED.has(str(k.get("model", ""))) else 220.0   # (a mammoth, a dinosaur tower: seen as far as animals live)
	sk.add_child(_fox)
	_fox.skeleton = NodePath("..")
	_fox.skin = m.skin()
	_head = Node3D.new()
	_body.add_child(_head)
	_rig = m.rig(sk, _rng.randi())
	if m.is_ready():
		_fox_attach()
	else:
		m.start()
		_fox_wait = true


func _fox_attach() -> void:
	_fox_wait = false
	_fox.mesh = _rigged().mesh()
	_fox.material_override = _mat


## The camera's ray o + dir * s (s up to `limit`) against a mammoth's bulk: where it enters, or `limit`.
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	if not _giant() or dead:
		return limit
	var inv := global_transform.affine_inverse()
	var hit: float = _rigged().ray_hit(inv * o, inv.basis * dir, limit, float(kind["size"]) * float(kind["scale"]))
	return minf(hit, limit)


## Keeps the walker `w` out of a mammoth's legs - pillars you walk between and under it.
func push_walker(w: Node3D, body_r: float) -> void:
	if not _giant() or dead or _fox == null:
		return
	if w.global_position.distance_squared_to(global_position) > reach * reach * 4.0:
		return
	var sk := _fox.get_parent() as Skeleton3D
	var u := up()
	if not (_rig is CosmosMammoth.Rig):   # (a dinosaur's body hangs low: out of its bulk too, where it's at your height)
		var sz := float(kind["size"]) * float(kind["scale"])
		var inv := global_transform.affine_inverse()
		var wl := inv * w.global_position
		for e: Array in _rigged().BULK:
			var c: Vector3 = (e[0] as Vector3) * sz
			var r: Vector3 = (e[1] as Vector3) * sz
			var hy := clampf(1.0 - absf(wl.y + 0.9 - c.y) / (r.y + 0.9), 0.0, 1.0)   # (the bulk's girth at your height)
			if hy <= 0.0:
				continue
			var k := sqrt(1.0 - (1.0 - hy) * (1.0 - hy))
			var q := Vector2((wl.x - c.x) / (r.x * k + body_r), (wl.z - c.z) / (r.z * k + body_r))
			if q.length() < 1.0 and q.length() > 0.01:
				var out := q.normalized()
				wl = Vector3(c.x + out.x * (r.x * k + body_r), wl.y, c.z + out.y * (r.z * k + body_r))
				w.global_position = global_transform * wl
	var leg_r: Variant = _rig.get("leg_r")   # (a dinosaur's own leg; a mammoth's)
	var need := (float(leg_r) if leg_r != null else 0.17) * float(kind["size"]) * float(kind["scale"]) + body_r
	for c: Vector3 in (_rig.feet as Dictionary).values():
		var d := w.global_position - sk.global_transform * c
		d -= u * d.dot(u)
		if d.length() < need and d.length() > 0.01:
			w.global_position += d.normalized() * (need - d.length())


## An aeromanta: one mesh of one surface, shared by them all (made on a worker -
## nothing shows until it's ready), its own material (the flash, the waves).
func _aeromanta(k: Dictionary) -> void:
	_mat = CosmosAeromanta.material(k["c1"], k["c2"])
	_ray = MeshInstance3D.new()
	_ray.visibility_range_end = 260.0
	_body.add_child(_ray)
	_head = Node3D.new()
	_body.add_child(_head)
	_beat = _rng.randf() * TAU
	_dart_t = _rng.randf_range(1.0, 4.0)
	_hover = _rng.randf() * 10.0
	if CosmosAeromanta.is_ready():
		_ray_attach()
	else:
		CosmosAeromanta.start()
		_ray_wait = true


func _ray_attach() -> void:
	_ray_wait = false
	_ray.mesh = CosmosAeromanta.mesh()
	_ray.material_override = _mat


## The aeromanta swimming the air: bouts of strokes - waves rolling out along
## its wings - and long glides between them (fleeing, strokes all the way);
## banking into its turns, pitching a little with the beat, its tail trailing
## the turn.
func _ray_motion(delta: float, flat: Vector3, d: Vector3) -> void:
	_dart_t -= delta
	if _dart_t <= 0.0:
		_stroking = not _stroking
		_dart_t = _rng.randf_range(2.5, 5.0) if _stroking else _rng.randf_range(3.0, 7.0)
	var hard := state == "flee"
	var want_wave := 1.0 if hard else (0.75 if _stroking else 0.12)
	_wave = lerpf(_wave, want_wave, 1.0 - exp(-delta * 0.8))
	var clip := CLIPS.motion("creature_" + str(kind.get("id", "")), "fly")   # (the "fly" clip saved in the Animation editor: its pace and its sweep)
	_beat = fmod(_beat + delta * float(clip["speed"]) * lerpf(1.0, 2.6 if hard else 2.0, clampf(_wave, 0.0, 1.0)), TAU * 64.0)
	var acc := (flat - _last_flat) / maxf(delta, 1e-4)
	_last_flat = flat
	var lat := facing.cross(d).dot(acc)
	var k := 1.0 - exp(-delta * 1.8)
	_body.rotation.z = lerpf(_body.rotation.z, clampf(lat * 0.09, -0.6, 0.6), k)
	_body.rotation.x = lerpf(_body.rotation.x, sin(_beat - 0.6) * 0.06 * _wave + clampf(facing.dot(acc) * -0.02, -0.15, 0.15), k)
	_bend = lerpf(_bend, clampf(-lat * 0.06, -0.5, 0.5), 1.0 - exp(-delta * 1.2))
	_mat.set_shader_parameter("phase", _beat)
	_mat.set_shader_parameter("wave", _wave * float(clip["amp"]))
	_mat.set_shader_parameter("bend", _bend)


## A dragonfly's pace: hovering still (a slow creep), then a dart - fast, short -
## and hovering again; fleeing, the hovers short.
func _fly_speed(delta: float, want: Vector3, speed: float) -> float:
	_dart_t -= delta
	if _dart_t <= 0.0:
		_darting = not _darting
		var hurry := 0.35 if state == "flee" else 1.0
		_dart_t = _rng.randf_range(0.25, 0.55) if _darting else _rng.randf_range(0.5, 2.0) * hurry
	if want == Vector3.ZERO:
		return 0.0
	return maxf(speed, 1.0) * (4.0 if _darting else 0.12)


func up() -> Vector3:
	return (global_position - planet.global_position).normalized()


## The mushroom mammoth keeps to the lowlands: none of the mountains', none near the towns' or the harbours' levelled
## sites (PlanetShape.flats - their buildings, their fields, their quays).
const SHUN_FLAT := 140.0    # (m past a site's levelled ground it keeps)
const SHUN_RISE := 1.1      # (x the planet's relief, PlanetShape.amp: ground higher - a mountain's)
const SHUN_SLOPE := 0.4     # (rise a metre, over SHUN_RUN m: steeper - a mountainside)
const SHUN_RUN := 12.0
const SHUN_TRIES := 8       # (goals tried round it)
const SHUN_LOOK := 1.0      # (s: its way ahead looked at this often)
const SHUN_AHEAD := 18.0    # (m ahead looked at)


func _shuns() -> bool:
	return str(kind.get("model", "")) == "mammoth" or bool(kind.get("shun", false))


## Ground planet-local `local` a mushroom mammoth keeps off: a mountain's (high or steep) or by a town or harbour.
func _shunned(local: Vector3) -> bool:
	return _shun_cost(local) > 0.0


## How far into ground it keeps off planet-local `local` is (m-ish; 0: fine ground): the metres over a mountain's
## height, the steepness past a mountainside's, the metres inside a town's or harbour's margin (the deepest counts).
func _shun_cost(local: Vector3) -> float:
	if planet == null or planet.shape == null:
		return 0.0
	var sh: PlanetShape = planet.shape
	var d := local.normalized()
	var h := sh.height(d)
	var cost := maxf(0.0, h - sh.amp * SHUN_RISE)
	var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var step := SHUN_RUN / sh.radius
	for t: Vector3 in [t1, d.cross(t1)]:
		cost += maxf(0.0, absf(sh.height((d + t * step).normalized()) - h) - SHUN_SLOPE * SHUN_RUN)
	for f: Array in sh.flats:
		var reach := acos(clampf(float(f[2]), -1.0, 1.0)) + SHUN_FLAT / sh.radius
		var ang := acos(clampf(d.dot(f[0]), -1.0, 1.0))
		cost += maxf(0.0, reach - ang) * sh.radius
	return cost


## How far out of a town's edge it keeps (m): more for the big ones.
func _town_margin() -> float:
	return 25.0 + float(kind.get("size", 1.0)) * float(kind.get("scale", 1.0)) * 1.5 if kind else 25.0


## The way out of a town (planet-local) if planet-local `local` is in one or near its edge, else ZERO.
func _town_out(local: Vector3) -> Vector3:
	if cosmos == null or planet == null or not cosmos.has_method("town_keep_out"):
		return Vector3.ZERO
	return cosmos.town_keep_out(planet, local, _town_margin())


func _new_goal() -> void:
	var u := up() if planet and is_inside_tree() else Vector3.UP
	var t := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, _rng.randf() * TAU)
	_goal = planet.to_local(global_position) + planet.dir_local(t) * _rng.randf_range(8.0, 30.0) if planet and is_inside_tree() else Vector3.ZERO   # (planet-local: fixed to the ground as the world turns)
	if _shuns() and planet and is_inside_tree():   # (a mushroom mammoth: its goal on low, gentle ground, far from the towns
		var here := planet.to_local(global_position)   # and the harbours - else the try least in them: down off the heights, out of the margins)
		var best := _goal
		var best_c := INF
		for i in SHUN_TRIES:
			var tt := t.rotated(u, TAU * float(i) / float(SHUN_TRIES))
			var g := here + planet.dir_local(tt) * _rng.randf_range(15.0, 45.0)
			var gc := _shun_cost(g)
			if gc < best_c:
				best_c = gc
				best = g
			if gc <= 0.0:
				break
		_goal = best
	var out := _town_out(_goal)
	if out != Vector3.ZERO:   # (a goal in a town: out past its edge instead)
		_goal += out * (40.0 + _town_margin())
	_t = _rng.randf_range(3.0, 8.0)
	state = "wander" if _rng.randf() < 0.7 else "idle"


## A hit: `dmg` from `from` (a world point).
func hurt(dmg: float, from: Vector3) -> void:
	if dead:
		return
	hp -= dmg
	_hurt = 0.25
	if hp <= 0.0:
		dead = true
		state = "dead"
		_dead_t = 0.0
		if cosmos:
			cosmos.creature_died(self)
		return
	if kind.get("rampage", false):   # (a tyrannosaur: what hurt it comes first - Rampage)
		(load(RAMPAGE) as GDScript).hurt_from(self, from)
	elif kind["temper"] == "predator":
		var foe: Variant = get_meta("foe") if has_meta("foe") else null   # (a beast far greater than it went for it: it runs)
		if is_instance_valid(foe) and float(foe.get("max_hp")) > max_hp * 3.0:
			state = "flee"
			_t = 6.0
		else:
			state = "hunt"
	elif kind["temper"] == "calm":   # (a mammoth: it turns on you and trumpets, then strides off - or, hurt badly, charges)
		if _rig != null and _rig.has_method("call_out") and float(_rig.get("trumpet")) < 0.0:
			_rig.call_out()
		if state != "hunt":
			if hp < max_hp * 0.5:
				state = "hunt"
				_t = 8.0
			elif state == "flee":
				_t = minf(_t, 6.0) + 2.0 if _t <= 6.0 else _t   # (already striding off: on, no stopping again)
			else:
				state = "flee"
				_t = 8.0
	else:
		state = "flee"
		_t = 6.0


## A hunter's hunger (eco.gd: the world's numbers; here the ones near you): unfed, now and then it looks round for an
## animal it eats (eco.gd eats) nearer than you - that its "foe" (hunted below, as one that went for it), and the prey
## told so (it runs from it). A kill: it stands over it and eats (meta "eat_t"), then it's fed a while (meta "fed_ms").
const PREY_LOOK := 1.0     # s between looks round
const BROOD := "res://scripts/world/life/brood.gd"
const PREY_SIGHT := 45.0   # m: how far it picks out prey
const EAT_S := 10.0        # s over a kill
const FED_S := 120.0       # s fed after (real time)


func _prey_look(delta: float, you_at: float) -> void:
	if has_meta("eat_t"):   # (eating: it stays over the kill)
		var et := float(get_meta("eat_t")) - delta
		if et <= 0.0:
			remove_meta("eat_t")
		else:
			set_meta("eat_t", et)
			if state != "hunt":
				state = "idle"
				_t = maxf(_t, et)
		return
	if has_meta("foe") or Time.get_ticks_msec() < int(get_meta("fed_ms", 0)):
		return
	var lt := float(get_meta("prey_t", 0.0)) - delta
	if lt > 0.0:
		set_meta("prey_t", lt)
		return
	set_meta("prey_t", PREY_LOOK)
	if cosmos == null or not ("creatures" in cosmos):
		return
	var eco: GDScript = load("res://scripts/world/life/eco.gd")
	var best: Node3D = null
	var bd := minf(PREY_SIGHT, you_at)   # (you nearer: you're what it goes for)
	for x in cosmos.creatures:
		if not is_instance_valid(x) or x == self or x.dead or x.planet != planet:
			continue
		var d: float = (x as Node3D).global_position.distance_to(global_position)
		if x.has_meta("age"):   # (the young: the easier prey - gone for first)
			d *= lerpf(0.5, 1.0, clampf(float(x.get_meta("age")), 0.0, 1.0))
		if d < bd and eco.eats(kind, x.kind):
			bd = d
			best = x
	if best != null:
		set_meta("foe", best)
		state = "hunt"
		_t = 10.0
		if not best.has_meta("foe"):
			best.set_meta("foe", self)   # (it sees the hunter coming: runs from it - or, a giant, turns on it)


func _feed(prey: Node3D) -> void:
	remove_meta("foe")
	set_meta("eat_t", EAT_S)
	set_meta("fed_ms", Time.get_ticks_msec() + int((EAT_S + FED_S) * 1000.0))
	state = "idle"
	_t = EAT_S
	var to := prey.global_position - global_position
	var u := up()
	to -= u * to.dot(u)
	if to.length() > 0.01:
		facing = to.normalized()


## Far from you (LAZY_FAR m), or behind the camera, it steps some times a second only - the time it
## missed added in; near, every frame.
const LAZY_FAR := 35.0
var _lazy := 0
var _lazy_dt := 0.0


func _lazy_step(delta: float) -> float:
	_lazy_dt += delta
	if _lazy > 0 and _lazy_dt * _lazy < 1.0:   # (not due by its rate at its last step: how far, seen or not is asked again when it is)
		return -1.0
	var f: Node3D = cosmos.focus() if cosmos and cosmos.has_method("focus") else null
	if f:
		var to := global_position - f.global_position
		var d2 := to.length_squared()
		var rate := 60.0 if d2 > 100.0 else 0.0   # (steps a second; 0: every frame - only within 10 m of you)
		if d2 > LAZY_FAR * LAZY_FAR:
			rate = 30.0 if d2 < 3600.0 else (20.0 if d2 < 14400.0 else 10.0)
			if state == "idle" or state == "wander":   # (grazing, strolling: a step's a few cm - half as often does)
				rate = 15.0 if d2 < 3600.0 else (10.0 if d2 < 14400.0 else 6.0)
		var cam := get_viewport().get_camera_3d() if d2 > 225.0 else null
		if cam and state != "hunt" and (global_position - cam.global_position).dot(-cam.global_basis.z) < -float(kind["size"]) * float(kind["scale"]) * 4.0:
			rate = 10.0   # (behind you)
		_lazy = int(rate)
		if rate > 0.0 and _lazy_dt < 1.0 / rate:
			return -1.0
	var d := minf(_lazy_dt, 0.2)
	_lazy_dt = 0.0
	return d
var _flash_on := false


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if planet != null and not dead:   # (first: skipping a step costs next to nothing)
		delta = _lazy_step(delta)
		if delta < 0.0:
			return
	if _fly_wait and CosmosDragonfly.is_ready():
		_fly_attach()
	if _ray_wait and CosmosAeromanta.is_ready():
		_ray_attach()
	if _fox_wait and _rigged().is_ready():
		_fox_attach()
	elif _fox != null and not _fox_wait and RIGGED.has(str(kind.get("model", ""))):   # (a dinosaur whose look was edited: its mesh made again - live)
		var cur: ArrayMesh = _rigged().current()
		if cur != null and _fox.mesh != cur:
			_fox.mesh = cur
	if (Engine.get_process_frames() + get_instance_id()) % 32 == 0 and _dragon_due():   # (a drakaina built before its look changed: built again, here and now - live)
		_restyle()
	if _kit and CreatureLook.ready(_kit):
		CreatureLook.attach(_kit_groups, _kit.meshes, _mat)
		_kit = null
		_kit_groups = []
	if planet == null:
		return
	var u := up()
	if dead:
		_dead_t += delta
		_body.rotation.z = lerpf(_body.rotation.z, PI * 0.5, 1.0 - exp(-delta * 5.0))
		if _wmat and _dead_t < 0.1:
			_wmat.set_shader_parameter("flap", 0.0)
		if _ray and _dead_t < 0.1:
			_mat.set_shader_parameter("wave", 0.0)
		if _dead_t > 4.0:
			_body.position.y -= delta * 0.6
		if _dead_t > 7.0:
			queue_free()
		return
	var brood: GDScript = load(BROOD)
	brood.tick(self, delta)   # (its life: growing up; a mate, the young - brood.gd)
	if _hurt > 0.0 or _flash_on:   # (its hit flash: set only while it shows)
		_hurt = maxf(0.0, _hurt - delta)
		_own_skin()
		_mat.set_shader_parameter("flash", _hurt * 4.0)
		_flash_on = _hurt > 0.0
	_bite_cd = maxf(0.0, _bite_cd - delta)
	var me := planet.to_local(global_position)   # (planet-local, as its goal)
	var player: Node3D = cosmos.walker if cosmos else null
	var to_player := Vector3.ZERO
	var pd := INF
	if player and not player.get("downed"):
		to_player = player.global_position - global_position
		pd = to_player.length()
	if kind["temper"] == "predator" and not kind.get("rampage", false):
		_prey_look(delta, pd)   # (a hunter: hungry, it goes for an animal it eats near it - its meta "foe" below)
	if has_meta("foe"):   # (a beast went for it - a tyrannosaur: that's what it flees from or turns on, not you)
		var foe: Variant = get_meta("foe")
		if is_instance_valid(foe) and foe is Node3D and not foe.get("dead") and (foe as Node3D).global_position.distance_to(global_position) < 90.0:
			player = foe
			to_player = (foe as Node3D).global_position - global_position
			pd = to_player.length()
		else:
			remove_meta("foe")
	var sight: float = SIGHT[kind["temper"]] * (1.4 if kind["monster"] else 1.0)
	var calm: bool = kind["temper"] == "calm"
	if calm and state == "hunt":
		sight = 30.0   # (charging you: as far as it follows)
	var want := Vector3.ZERO
	var speed := 0.0
	var ramp := bool(kind.get("rampage", false))
	if ramp:   # (a tyrannosaur: while there's prey Rampage drives it - its state "rampage"; with none it wanders as below)
		var rw: Array = (load(RAMPAGE) as GDScript).step(self, delta, u)
		if not rw.is_empty():
			want = rw[0]
			speed = rw[1]
	match state:
		"wander", "idle":
			_t -= delta
			if _t <= 0.0:
				_new_goal()
			if state == "wander":
				var g := planet.dir_world(_goal - me)
				g -= u * g.dot(u)
				if g.length() < 1.5:
					state = "idle"
				else:
					want = g.normalized()
					speed = float(kind["walk"])
					if _shuns():   # (a mushroom mammoth: its way ahead looked at now and then - a mountain or a town there, turned aside)
						var lt := float(get_meta("shun_t", 0.0)) - delta
						if lt <= 0.0:
							lt = SHUN_LOOK
							if _shunned(me + planet.dir_local(want) * SHUN_AHEAD):
								_new_goal()
						set_meta("shun_t", lt)
			if pd < sight and not ramp:
				state = "hunt" if kind["temper"] == "predator" else "flee"
				_t = 6.0
		"flee":
			_t -= delta
			if pd < INF:
				var away := -to_player
				away -= u * away.dot(u)
				want = away.normalized()
			speed = float(kind["run"])
			if calm and _t > 6.0:   # (first it stops, turns to face you, and calls)
				speed = 0.0
				if pd < INF:
					facing = _turn.step(facing, to_player, u, delta)
				want = Vector3.ZERO
			if _t <= 0.0 and pd > sight * 1.5:
				_new_goal()
		"hunt":
			_t -= delta
			if pd > sight * 2.2 or (calm and _t <= 0.0):
				_new_goal()
			elif pd < INF:
				var go := to_player - u * to_player.dot(u)
				want = go.normalized()
				var bite_at := reach + 0.9
				speed = float(kind["run"]) if pd > bite_at else 0.0
				if str(kind.get("form", "")) == "hooded_snake":   # (its strike: wound up first, its bite landing as it lands)
					if _snake_blow(player, pd, bite_at, want, float(kind["bite"]) * brood.strength_at(brood.age_of(self))):
						speed = 0.0
				elif pd <= bite_at + 0.3:
					facing = want
					if _bite_cd <= 0.0:
						_bite_cd = 1.2
						if player is CosmosCreature:   # (the beast that went for it - or its prey: a blow from where it stands)
							player.set_meta("beast_kill", true)   # (if it dies of this: not your kill)
							player.hurt(float(kind["bite"]) * brood.strength_at(brood.age_of(self)), global_position)
							if player.dead:
								_feed(player)
						else:
							player.hurt(float(kind["bite"]) * brood.strength_at(brood.age_of(self)), self)   # (the young bite weaker)
						_head.position.z -= 0.15
						if _rig != null and _rig.has_method("attack"):   # (a dinosaur's blow: its own move)
							_rig.attack()
	if not _fly:   # (animals keep out of towns: in one or near its edge - out, a hunt given up there)
		# (clear of every town: looked at again a third of a second on - each look goes through all the world's towns)
		var tw := float(get_meta("town_t", 0.0)) - delta
		var out := _town_out(me) if tw <= 0.0 else Vector3.ZERO
		set_meta("town_t", tw if tw > 0.0 else (0.0 if out != Vector3.ZERO else 0.33))
		if out != Vector3.ZERO:
			var wout := planet.dir_world(out)
			wout -= u * wout.dot(u)
			if state == "hunt":
				_new_goal()
				state = "wander"
			if wout.length() > 0.01:
				want = (want * 0.25 + wout.normalized()).normalized()
				speed = maxf(speed, float(kind["walk"]))
	if _fly:
		speed = _fly_speed(delta, want, speed)
	if _rig:   # (a fox: wandering, now trotting, now walking with its nose down; leaping when it pounces)
		if state == "wander" and _rng.randf() < delta * 0.12:
			_pace = 0.4 if _pace > 0.5 else 1.0
		if state == "wander":
			speed *= _pace
		var leap: float = _rig.leap_speed()
		if leap >= 0.0:
			want = facing
			speed = leap
	if _ray:   # (a manta never stops: it cruises on, gliding)
		if want == Vector3.ZERO:
			want = facing
		if state != "flee":
			speed = maxf(speed, 2.2)
	speed *= brood.pace_at(brood.age_of(self))   # (the young: slower)
	var flat := velocity - u * velocity.dot(u)
	flat = flat.move_toward(want * speed, (30.0 if _fly else 10.0) * delta)
	velocity = flat
	# (standing where it stood: its ground's height known - the noise summed, the bridges looked through, for every
	# grazing animal each step; asked again now and then: the ground can be dug)
	var stood := float(get_meta("stood_h", INF))
	var resting := stood < INF and flat.length_squared() < 0.0001 and not _fly and not _ray and randf() > 0.05
	global_position += velocity * delta
	# Stand on the ground (out of the sea: grazers don't swim - turn back).
	var local := global_position - planet.global_position
	var d := local.normalized()
	var h := stood if resting else planet.shape.height(planet.dir_local(d))   # (the ground in its own frame: it turns)
	var dk := -INF if resting else CosmosRoads.deck_top(planet, planet.dir_local(d) * planet.radius)   # (a bridge: over the water on its deck)
	if resting:
		pass
	elif dk > -INF:
		h = maxf(h, dk)
	elif planet.shape.sea > 0 and h < 0.3:
		global_position -= velocity * delta * 2.0
		velocity = -velocity * 0.5
		_new_goal()
		local = global_position - planet.global_position
		d = local.normalized()
		h = maxf(planet.shape.height(planet.dir_local(d)), 0.3)
	set_meta("stood_h", h)
	# Flying or floating: its height over the ground (birds take off when they flee).
	var fly_to := float(kind.get("alt", 0.0))
	if state == "hunt":
		fly_to = minf(fly_to, 0.4)   # (hunters come down to bite)
	if _wings.size() > 0 and fly_to <= 0.0 and state == "flee":
		fly_to = 7.0
	_alt = lerpf(_alt, fly_to, 1.0 - exp(-delta * 1.5))
	var bob := sin(_phase * 0.3) * 0.25 if fly_to > 0.0 else 0.0
	if _fly:   # (a dragonfly hovers steady: tiny bobs)
		_hover += delta
		bob = sin(_hover * 5.3) * 0.025 + sin(_hover * 1.9) * 0.06
	if _ray:   # (rising a little with each stroke, sinking in the glides)
		_hover += delta
		bob = sin(_beat) * 0.12 * _wave + sin(_hover * 0.3) * 0.5
	global_position = planet.global_position + d * (planet.radius + h + _alt + bob)
	if cosmos and cosmos.get("builds") and cosmos.builds.planet == planet:   # (kept out of what's built - a hunter pushes an unlocked door open)
		global_position += cosmos.builds.push_body(global_position, 0.5, state == "hunt")
	if flat.length() > 0.3:
		facing = _turn.step(facing, flat, d, delta)   # (round smoothly - a reversal turned, not snapped)
	facing = (facing - d * facing.dot(d)).normalized()
	if facing.length() < 0.5:
		facing = d.cross(Vector3.RIGHT).normalized()
	global_basis = Basis.looking_at(facing, d) * Basis.from_scale(Vector3.ONE * brood.size_of(self))   # (its size: a newborn tiny, grown full - brood.gd)
	if _fly:
		_fly_motion(delta, flat, d)
		return
	if _ray:
		_ray_motion(delta, flat, d)
		return
	if _rig:
		_rig.step(delta, flat.length(), float(kind["size"]) * float(kind["scale"]), state == "idle", state == "flee" or state == "hunt" or state == "rampage")
		_body.position.y = _rig.leap_height()
		CLIPS.apply_skeleton(self, delta, flat.length())
		return
	_gait(delta, flat.length())


## The kit's gait at speed `v` (m/s): the legs swinging on their pivots, the body bobbing, the
## tail, the wings, the tentacles, the head - its parts' nodes turned, no skeleton.
func _gait(delta: float, v: float) -> void:
	if kind.get("dragon", 0):
		_slither(delta, v)
		return
	if str(kind.get("form", "")) == "hooded_snake":
		_cobra(delta, v)
	var size := maxf(float(kind["size"]) * float(kind["scale"]), 0.05)
	var b: Vector3 = kind["body"]
	_swing = lerpf(_swing, clampf(v / maxf(float(kind["walk"]), 0.5), 0.0, 1.6) * 0.45, minf(1.0, delta * 8.0))
	# Its pace: a stride as long as its legs reach at this swing - its feet keep their ground, they don't slide.
	var reach_m := 2.0 * (float(kind["leg_len"]) + b.y * 0.35) * size * sin(_swing)
	_phase += delta * (clampf(v * PI / maxf(reach_m, 0.05), 2.0, 26.0) if v > 0.05 and not _legs.is_empty() else 2.0 + v * 2.2 / maxf(size, 0.5))
	for l in _legs:
		if not is_instance_valid(l[0]):
			continue   # (its model being made again / the world going: the old legs freed)
		var s := sin(_phase + l[1]) * _swing
		if l.size() > 3 and float(l[3]) != 0.0:   # (splayed - an insect's: swung about its hip, fore and aft)
			(l[0] as Node3D).rotation.y = float(l[3]) * s * 0.9
			continue
		(l[0] as Node3D).rotation.x = s
		if l.size() > 2 and l[2] != null:   # (its knee: bent as the foot comes forward off the ground)
			(l[2] as Node3D).rotation.x = -maxf(0.0, cos(_phase + l[1])) * _swing * 1.5
	_body.position.y += (absf(sin(_phase)) * 0.06 * _swing - (_body.position.y - _body_base())) * minf(1.0, delta * 10.0)
	if _tail:
		_tail.rotation.y = sin(_phase * 0.5) * 0.4
	var flying := _alt > 0.5 or float(kind.get("alt", 0.0)) > 0.0
	_fold = lerpf(_fold, 0.0 if flying else 1.0, minf(1.0, delta * 5.0))
	for w in _wings:   # (beating in the air; on the ground folded back along its flanks)
		var p := w[0] as Node3D
		p.rotation = Vector3(1.2 * _fold, -float(w[1]) * 1.35 * _fold, float(w[1]) * (sin(_phase * (2.5 if flying else 0.6)) * lerpf(0.6, 0.04, _fold) + 0.12 * _fold))
		p.scale.x = lerpf(1.0, 0.5, _fold)
		if kind.has("upright"):   # (an owl: it stands tall, its wings hung down its sides - flying it leans forward, they level)
			var pitch := float(kind["upright"]) * (1.0 - _fold)
			p.rotation = Vector3(pitch, 0, float(w[1]) * (-1.42 * _fold + sin(_phase * (2.5 if flying else 0.6)) * lerpf(0.6, 0.015, _fold)))
			p.scale.x = lerpf(1.0, 0.8, _fold)
			_body.rotation.x = -pitch
	for t in _tentacles:
		(t[0] as Node3D).rotation = Vector3(sin(_phase * 0.8 + float(t[1])) * 0.3, 0, cos(_phase * 0.7 + float(t[1])) * 0.3)
	if has_meta("cb_head"):   # (a hooded snake: its shader's - _cobra)
		CLIPS.apply(self, delta, v)
		return
	_head.rotation.x = sin(_phase * 0.5) * 0.08 + (0.25 if state == "idle" and not kind.has("upright") else 0.0) + float(kind.get("upright", 0.0)) * (1.0 - _fold) * 0.8
	_head.position.z = lerpf(_head.position.z, float(kind["body"].z) * (float(kind.get("head_z", 0.0)) - 0.5) - float(kind["neck"]) * 0.3, delta * 4.0)
	CLIPS.apply(self, delta, v)   # (a species with clips saved in the Animation editor: its pivots turned to them)


## A drakaina's motion, drawn by its shader (creature.gdshader's `snake`; its state in metas - it lives through a
## reload): the wave carrying it, its phase moving as far as it goes (the wave stands in the world, the body follows
## its path - no sliding), long and wide going, coiled tight at rest and swaying slowly; its front reared in an S
## when it rests or squares up to you (hunting, close), its head level, its jaw parted, hissing; a strike when it
## bites - its front thrown forward, its jaw wide (Morpheas's preview, upset and still: one every few seconds).
func _slither(delta: float, v: float) -> void:
	var size := maxf(float(kind["size"]) * float(kind["scale"]), 0.05)
	var bz: float = (kind["body"] as Vector3).z
	var t: float = float(get_meta("sl_t", 0.0)) + delta
	set_meta("sl_t", t)
	var go := lerpf(float(get_meta("sl_go", 0.0)), clampf(v / maxf(float(kind["walk"]), 0.3), 0.0, 1.0), 1.0 - exp(-delta * 3.0))
	set_meta("sl_go", go)
	var clip := CLIPS.motion("creature_" + str(kind.get("id", "")), "slither")   # (the "slither" clip saved in the Animation editor: its sweep and pace; 1 and 1 - today's)
	var amp := lerpf(CreatureLook.DRAGON_COIL.x, CreatureLook.DRAGON_GO.x, go) * float(clip["amp"])
	var kw := lerpf(CreatureLook.DRAGON_COIL.y, CreatureLook.DRAGON_GO.y, go) / bz
	var ph: float = float(get_meta("sl_phase", _rng.randf() * TAU)) + kw * v / size * delta
	ph = fmod(ph, TAU * 1000.0)
	set_meta("sl_phase", ph)
	# Upset: squaring up (hunting you, close, still), rearing; a strike when it bites.
	var threat := (state == "hunt" or (planet == null and state == "flee")) and v < 0.6
	var cd := float(get_meta("sl_cd", 0.0))
	var st := float(get_meta("sl_strike", -1.0))
	if _bite_cd > cd + 0.5 or (planet == null and threat and st < 0.0 and fmod(t, 2.8) < delta):
		st = 0.0
	set_meta("sl_cd", _bite_cd)
	var sk := 0.0
	var jaw := (0.22 + 0.08 * sin(t * 5.0)) if threat else 0.0
	if st >= 0.0:
		st += delta
		sk = smoothstep(0.0, 0.13, st) if st < 0.13 else 1.0 - smoothstep(0.13, 0.7, st)
		jaw = maxf(jaw, smoothstep(0.0, 0.09, st) * (1.0 - smoothstep(0.32, 0.5, st)))
		if st > 0.75:
			st = -1.0
	set_meta("sl_strike", st)
	var rear_to := 1.0 if threat else (0.55 if state == "idle" else (0.0 if state == "flee" else 0.12))
	var rear := lerpf(float(get_meta("sl_rear", 0.0)), rear_to, 1.0 - exp(-delta * 2.2))
	set_meta("sl_rear", rear)
	var jw := lerpf(float(get_meta("sl_jaw", 0.0)), jaw, 1.0 - exp(-delta * 14.0))
	set_meta("sl_jaw", jw)
	var sway := sin(t * 0.45 * float(clip["speed"])) * 0.6 * (1.0 - go)   # (at rest: its coils shifting, slowly)
	_mat.set_shader_parameter("snake", Vector4(ph + sway, amp, kw, CreatureLook.dragon_lean(amp, kw, ph + sway, CreatureLook.dragon_span(kind).y)))
	_mat.set_shader_parameter("snake_pose", Vector4(rear * (1.0 - 0.65 * sk), sk, jw, 0.0))
	if not has_meta("sl_head"):
		set_meta("sl_head", _head.position)
	_head.position = get_meta("sl_head")   # (its head rides its body in the shader: its pivot kept still)


## A hooded snake's blow at `foe`, `pd` m off along `want`: begun when it's in reach; turned after it while it winds up,
## then set - so a step aside in time is a miss; the bite lands when the fangs do. True while it strikes (it stands).
const SNAKE_EVERY := 2.0   # s: from one strike to the next
const SNAKE_WIND := 0.55   # s: drawn back, its hood flared, hissing
const SNAKE_OUT := 0.10    # s: thrown out
const SNAKE_HOLD := 0.34   # s: its jaws shut on it, shaking
const SNAKE_BACK := 0.60   # s: drawn back into its coils
func _snake_blow(foe: Node3D, pd: float, bite_at: float, want: Vector3, harm: float) -> bool:
	var st := float(get_meta("cb_strike", -1.0))
	if st < 0.0:
		if pd > bite_at + 0.3:
			return false
		facing = want
		if _bite_cd <= 0.0:
			_bite_cd = SNAKE_EVERY
			set_meta("cb_strike", 0.0)
			set_meta("cb_hit", false)
		return true
	if st < SNAKE_WIND * 0.8:
		facing = want
	if st >= SNAKE_WIND + SNAKE_OUT * 0.6 and not bool(get_meta("cb_hit", true)):
		set_meta("cb_hit", true)
		if pd <= bite_at + 0.9 and facing.dot(want) > 0.8:
			harm *= SNAKE_EVERY / 1.2   # (as much in a minute as the other hunters' quicker bites)
			if foe is CosmosCreature:
				foe.set_meta("beast_kill", true)   # (if it dies of this: not your kill)
				foe.hurt(harm, global_position)
				if foe.dead:
					_feed(foe)
			else:
				foe.hurt(harm, self)
	return true


## A hooded snake's temper, drawn by its shader (creature.gdshader's `cobra`; its state in metas): hunting you, close, it
## stands tall, its hood spread, weaving from side to side, its jaw parted; its strike (_snake_blow) - drawn far back,
## its hood flared wide, trembling; thrown out at the height of your waist, its jaw wide over its fangs; shut on what it
## meets and shaken; then drawn back into its coils (Morpheas's preview, upset and still: one every few seconds).
func _cobra(delta: float, v: float) -> void:
	var t: float = float(get_meta("cb_t", 0.0)) + delta
	set_meta("cb_t", t)
	if t <= delta:   # (alive since before it could: its shader told where its neck stands)
		CreatureLook.cobra_material(_mat, kind)
	var near := state == "hunt" or (planet == null and state == "flee")
	var st := float(get_meta("cb_strike", -1.0))
	var threat := near and v < 0.6 or st >= 0.0
	if planet == null and threat and st < 0.0 and fmod(t, 2.4) < delta:
		st = 0.0
	var sk := 0.0
	var jaw := 0.12 + 0.06 * sin(t * 6.0) if threat else 0.0
	var rear_to := 0.6 if threat else (0.3 if near else 0.0)
	var hood_to := 0.95 if near else (0.45 if state == "idle" else 0.2)
	var weave := sin(t * 2.3) * 0.22 * float(threat)
	if st >= 0.0:
		st += delta
		var hit := SNAKE_WIND + SNAKE_OUT
		if st < SNAKE_WIND:
			var w := smoothstep(0.0, SNAKE_WIND * 0.75, st)
			rear_to = 0.6 + 0.75 * w
			hood_to = 0.95 + 0.4 * w
			jaw = lerpf(jaw, 0.4, w)
			weave = weave * (1.0 - w) + sin(t * 47.0) * 0.012 * w   # (it stops weaving: still, but for a tremble)
		elif st < hit + SNAKE_HOLD:
			var k := clampf((st - SNAKE_WIND) / SNAKE_OUT, 0.0, 1.0)
			sk = 1.0 - pow(1.0 - k, 2.5)
			jaw = smoothstep(0.0, 0.5, k) * (1.0 - smoothstep(hit - 0.01, hit + 0.06, st))
			weave = sin((st - hit) * 34.0) * 0.16 * smoothstep(hit + 0.04, hit + 0.1, st) * (1.0 - smoothstep(hit + SNAKE_HOLD - 0.1, hit + SNAKE_HOLD, st))
		else:
			sk = 1.0 - smoothstep(0.0, SNAKE_BACK, st - hit - SNAKE_HOLD)
			weave *= 1.0 - sk
		if st > hit + SNAKE_HOLD + SNAKE_BACK:
			st = -1.0
	set_meta("cb_strike", st)
	var rear := lerpf(float(get_meta("cb_rear", 0.0)), rear_to, 1.0 - exp(-delta * 9.0))
	set_meta("cb_rear", rear)
	var hood := lerpf(float(get_meta("cb_hood", 0.25)), hood_to, 1.0 - exp(-delta * 7.0))
	set_meta("cb_hood", hood)
	_mat.set_shader_parameter("cobra", Vector4(rear + 0.06 * sin(t * 1.7) * rear, sk, hood * (1.0 - 0.6 * sk), jaw))
	_mat.set_shader_parameter("cobra_weave", weave)
	if not has_meta("cb_head"):
		set_meta("cb_head", _head.position)
	_head.position = get_meta("cb_head")   # (its head rides its neck in the shader: its pivot kept still)


## Its skin its own from now on (CreatureLook.shared_material: its kind's till then) - to flash alone.
func _own_skin() -> void:
	if not get_meta("skin_shared", false):
		return
	set_meta("skin_shared", false)
	var was := _mat
	_mat = was.duplicate()
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override == was:
			mi.material_override = _mat


## Whether this serpent was built with another look than its species' now (CosmosFauna's "dragon": its look's
## version) - a drakaina alive since before a change to it.
func _dragon_due() -> bool:
	if CosmosFauna.SPECIES.has(str(kind.get("id", ""))) and str(kind.get("form", "")) != str(CosmosFauna.looks(str(kind["id"])).get("form", "")):
		return true   # (sculpted since: creature_forms.gd)
	if str(kind.get("plan", "")) != "serpent" or not CosmosFauna.SPECIES.has(str(kind.get("id", ""))):
		return false
	return int(get_meta("dragon_v", 0)) != int(CosmosFauna.looks(str(kind["id"])).get("dragon", 0))


## Built again with its species' look as it is now: its parts and skin made anew (on a worker, as at first), its
## motion's state let go.
func _restyle() -> void:
	var want: Dictionary = CosmosFauna.looks(str(kind["id"]))
	kind.merge(want, true)
	set_meta("dragon_v", int(want.get("dragon", 0)))
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_mat = CreatureLook.material(kind)
	set_meta("skin_shared", false)
	var parts := CreatureLook.dress(_body, kind, _mat, planet != null)
	_kit = parts.get("kit")
	_kit_groups = parts.get("groups", [])
	_legs = parts["legs"]
	_head = parts["head"]
	_tail = parts["tail"]
	_wings = parts["wings"]
	_tentacles = parts["tentacles"]
	for m in ["sl_head", "sl_phase", "sl_go", "sl_rear", "sl_jaw", "sl_strike", "sl_cd", "sl_t"]:
		remove_meta(m)
	_flash_on = true   # (its new skin's flash set right)


## Its motion with no planet under it (Morpheas's preview): moving at `v` m/s along its facing,
## standing about (`idle`) or upset (`alarm` - fleeing, hunting): a rigged model's Rig.step, the
## dragonfly's and the aeromanta's beats, else the kit's gait.
func animate(delta: float, v: float, idle: bool, alarm: bool) -> void:
	state = "flee" if alarm else ("idle" if idle else "wander")
	var flat := facing * v
	_hover += delta
	if _fly:
		_alt = 1.0 if v > 0.05 or alarm else 0.0
		_fly_motion(delta, flat, Vector3.UP)
		return
	if _ray:
		_ray_motion(delta, flat, Vector3.UP)
		return
	if _rig:
		_rig.step(delta, v, float(kind["size"]) * float(kind["scale"]), idle, alarm)
		_body.position.y = _rig.leap_height()
		CLIPS.apply_skeleton(self, delta, v)
		return
	_gait(delta, v)


## The dragonfly's wings beating (faster darting), its body pitching with how it
## speeds up or slows, rolling a little in turns, the abdomen held straight with a slight flex.
func _fly_motion(delta: float, flat: Vector3, d: Vector3) -> void:
	var acc := (flat - _last_flat) / maxf(delta, 1e-4)
	_last_flat = flat
	var fwd := facing.dot(acc)
	var lat := facing.cross(d).dot(acc)
	var k := 1.0 - exp(-delta * 6.0)
	_body.rotation.x = lerpf(_body.rotation.x, clampf(-fwd * 0.02, -0.35, 0.3) + sin(_hover * 1.3) * 0.02, k)
	_body.rotation.z = lerpf(_body.rotation.z, clampf(lat * 0.015, -0.3, 0.3), k)
	var hz := 18.0 if _darting and flat.length() > 1.0 else 13.0
	var clip := CLIPS.motion("creature_dragonfly", "fly")   # (the "fly" clip saved in the Animation editor: its pace and its sweep)
	hz *= float(clip["speed"])
	_beat = fmod(_beat + delta * hz * TAU, TAU * 64.0)
	_wmat.set_shader_parameter("phase", _beat)
	_wmat.set_shader_parameter("flap", (1.0 if _alt > 0.3 else 0.15) * float(clip["amp"]))
	_mat.set_shader_parameter("flex", sin(_hover * 0.9) * 0.25 + clampf(fwd * 0.01, -0.4, 0.4))
	_mat.set_shader_parameter("sway", sin(_hover * 0.7 + 1.0) * 0.2)


func _body_base() -> float:
	var b: Vector3 = kind["body"]
	var ll: float = kind["leg_len"]
	return (ll if int(kind["legs"]) > 0 else b.y * 0.45) + b.y * 0.35
