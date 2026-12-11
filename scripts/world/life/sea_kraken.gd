extends Node
## The giant squid of the sea worlds (KrakenLook): now and then - rarely, more by night - one rises from the deep
## under a ship sailing deep water near you. First the sea trembles over it (the water churning, a rumble from below),
## then it comes up beside the hull, its arms out of the water and over the rail, wrapped round the ship; she heels
## over to it, timbers groaning. Then either it lets go and sinks back - or it drags her down: down by the bow, her
## deck awash, debris and bubbles left on the churned water - and she's gone. Shoot it (its head, its arms: its HP)
## and it lets go and flees into the deep.
## A ship it sank is gone from the timetable (CosmosGame.extra "sea_sunk": world|ship -> the galaxy's time she went
## down) till her replacement sails, REPLACE_S later (CosmosSea skips her - sunk()); her wreck lies on the floor under
## where she sank (sea_wrecks.gd - the "Wrecks" child of this node: its loot and its sharks).
## The ship is held fast while it's on her (meta "kraken": CosmosSea leaves her pose to this node - heeled, sunk).
## One node, "Kraken", a child of the Sea (CosmosSea makes it when missing). No class_name (loaded by path - live code).

const LOOK := preload("res://scripts/world/looks/kraken_look.gd")
const CLIPS := preload("res://scripts/world/life/creature_clips.gd")   # (the clips saved in the Animation editor: sweep and pace)
const WRECKS := "res://scripts/world/life/sea_wrecks.gd"
const CHECK_S := 3.0            # s: how often the ships near you are looked over
const RATE := 1.0 / 1800.0      # attacks a second on a ship near you sailing deep water, by day...
const NIGHT_X := 3.0            # ...this many times likelier by night
const NEAR := 650.0             # m: only a ship this near you (one you'd see)
const DEEP := 30.0              # m of water under her at least
const REPLACE_S := 1440.0       # s (a game day): a sunk ship's replacement sails
const HP := 900.0               # what it takes before it lets go and flees
const SINK_CHANCE := 0.55       # (a ship you're aboard is never dragged down)
const T := {"tremor": 7.0, "rise": 5.0, "wrap": 20.0, "sinking": 24.0, "letgo": 8.0, "flee": 5.0}
const SINK_M := 34.0            # m she goes down before she's gone
const WRAP := 2.3               # rad: an arm's bend round her (up her side, over the rail, down on her deck)
const HEEL := 0.4               # rad she heels over to it, wrapped
const BODY_Y := 0.25            # m: its head at the water by her side (her waterline 0)

var cosmos: Node = null
var att := {}                   # the attack: {ship, pl, key, id, phase, t, sink, hp, side, node, arms, foes, base, heel...}
var pace := 1.0                 # (tests: its phases quicker)
var rng := RandomNumberGenerator.new()
var _check := CHECK_S
static var _look := {}          # (KrakenLook.build's data, made once on a worker)
static var _job := -1


## A proxy you can hit (CosmosBolt and the melee look for group "bolt_foe"): its owner takes the blow.
class Foe extends Node3D:
	var reach := 2.5
	var dead := false
	var kraken: Node = null

	func hurt(dmg: float, from: Variant = null) -> void:
		if kraken and is_instance_valid(kraken):
			kraken.hit(dmg, from)

	func up() -> Vector3:
		return Vector3.ZERO


func _ready() -> void:
	rng.randomize()
	var sea := get_parent()
	cosmos = sea.get("cosmos") if sea else null


## Is ship `id` of world `key` at the bottom now (galaxy time `t`)? Past REPLACE_S her replacement sails: forgotten.
static func sunk(key: String, id: String, t: float) -> bool:
	var S: Dictionary = CosmosGame.extra.get("sea_sunk", {})
	var k := key + "|" + id
	if not S.has(k):
		return false
	if t - float(S[k]) >= REPLACE_S or t < float(S[k]) - 1.0:
		S.erase(k)
		return false
	return true


## A world's key (CosmosSea's: its id and seed) - for a stand-in world too (the tests).
static func key_of(pl: Node) -> String:
	if pl is CosmosPlanet:
		return CosmosSea._key(pl)
	var rec: Dictionary = pl.get("rec") if pl.get("rec") is Dictionary else {}
	return "%s:%d" % [str(rec.get("id", rec.get("name", ""))), int(rec.get("seed", 0))]


static func look() -> Dictionary:
	if not _look.is_empty():
		return _look
	if _job < 0:
		var out := _look
		_job = Jobs.add(func(): out.merge(LOOK.build(7)), false, "giant squid")
	return {}


static func look_now() -> Dictionary:
	while look().is_empty():
		if _job >= 0:
			Jobs.wait(_job)
	return _look


func wrecks() -> Node:
	var w := get_node_or_null("Wrecks")
	if w == null:
		w = load(WRECKS).new()
		w.name = "Wrecks"
		w.set("cosmos", cosmos)
		add_child(w)
	return w


func _process(dt: float) -> void:
	if cosmos == null:
		_ready()
		if cosmos == null:
			return
	wrecks()
	if att.is_empty():
		_check -= dt
		if _check <= 0.0:
			_check = CHECK_S
			_look_round()
		return
	_step(dt * pace)


# --- when it rises --------------------------------------------------------------------------------------------------

func _sea() -> Node:
	return get_parent()


## The ships near you sailing deep water: each a chance.
func _look_round() -> void:
	var sea := _sea()
	var f: Node3D = cosmos.focus() if cosmos.has_method("focus") else null
	if sea == null or f == null:
		return
	for pl in cosmos.get("planets"):
		if not is_instance_valid(pl) or pl.shape == null or int(pl.shape.sea) != 1:
			continue
		var W: Dictionary = sea.world(pl)
		if W.is_empty() or not W.get("ready", false):
			continue
		for id in W["ships"]:
			var s: Node3D = W["ships"][id]
			if not candidate(s, f.global_position):
				continue
			var p := RATE * CHECK_S * (NIGHT_X if _night(pl, s) else 1.0)
			if rng.randf() < p:
				start(s)
				return


## Can it rise under ship `s` (sailing, deep water under her, within NEAR of `from`)?
func candidate(s: Node3D, from: Vector3) -> bool:
	if s == null or not is_instance_valid(s) or s.has_meta("kraken"):
		return false
	var st: Dictionary = s.get("st")
	if st.is_empty() or bool(st.get("moored", true)) or int(st.get("leg", 0)) != 3:
		return false
	if s.global_position.distance_to(from) > NEAR:
		return false
	return depth_under(s) >= DEEP


func depth_under(s: Node3D) -> float:
	var pl: Node3D = s.get("planet")
	var d := (pl.to_local(s.global_position)).normalized()
	return float(pl.shape.water_level(d)) - float(pl.shape.height(d))


func _night(pl: Node3D, s: Node3D) -> bool:
	var st = cosmos.get("star")
	if st == null or not is_instance_valid(st):
		return false
	var up := (s.global_position - pl.global_position).normalized()
	return up.dot(((st as Node3D).global_position - pl.global_position).normalized()) < -0.06


## It rises under ship `s` (`sink`: 1 drags her down, 0 lets go, -1 chance decides).
func start(s: Node3D, sink := -1) -> void:
	if not att.is_empty() or s == null:
		return
	var pl: Node3D = s.get("planet")
	var aboard: bool = cosmos.get("walker") != null and cosmos.walker.get("deck") == s
	var will := (rng.randf() < SINK_CHANCE) if sink < 0 else sink == 1
	var ln: Dictionary = s.get("ln")
	att = {"ship": s, "pl": pl, "key": key_of(pl), "id": str(ln["id"]), "phase": "tremor", "t": 0.0, "age": 0.0,
		"sink": will and not aboard, "hp": HP, "side": 1.0 if rng.randf() < 0.5 else -1.0, "node": null, "arms": [], "foes": [],
		"heel": 0.0, "pitch": 0.0, "down": 0.0, "base": Transform3D(), "fx_t": 0.0, "snd_t": 0.0, "flash": 0.0}
	s.set_meta("kraken", true)
	att["base"] = s.transform   # (where it caught her: she's held there - CosmosSea leaves her to it)
	look()
	_sound("weather/thunder", -6.0)
	GameLog.post("The sea churns round the %s" % _ship_name(s), "danger")
	if cosmos.get("hud"):
		cosmos.hud.flash("Something rises under the %s" % _ship_name(s), 3.0)


func _ship_name(s: Node3D) -> String:
	var ln: Dictionary = s.get("ln")
	return "%s %s" % [str(SeaTraffic.KINDS.get(str(ln.get("kind", "")), {}).get("title", "ship")), str(ln.get("name", ""))]


## A blow on it (a bolt, a spell, a blade): enough and it lets go and flees.
func hit(dmg: float, _from: Variant = null) -> void:
	if att.is_empty() or str(att["phase"]) in ["flee", "letgo", "tremor"]:
		return
	att["hp"] = float(att["hp"]) - dmg
	att["flash"] = 1.0
	if float(att["hp"]) <= 0.0:
		_phase("flee")
		GameLog.post("The giant squid lets go of the %s and sinks into the deep" % _ship_name(att["ship"]), "good")
		if cosmos.get("hud"):
			cosmos.hud.flash("Driven off", 2.5)
		_sound("gas/whale", -2.0)


func _phase(p: String) -> void:
	att["phase"] = p
	att["t"] = 0.0
	if p == "sinking":
		GameLog.post("The giant squid drags the %s down" % _ship_name(att["ship"]), "danger")
		_sound("gas/creak", 0.0)
	elif p == "letgo":
		GameLog.post("The giant squid lets go of the %s" % _ship_name(att["ship"]), "info")


# --- its course -----------------------------------------------------------------------------------------------------

func _step(dt: float) -> void:
	var s: Node3D = att["ship"]
	if not is_instance_valid(s):   # (freed under it - you went far: it's over)
		_end(false)
		return
	att["t"] = float(att["t"]) + dt
	att["age"] = float(att["age"]) + dt
	att["flash"] = maxf(0.0, float(att["flash"]) - dt * 3.0)
	var ph: String = att["phase"]
	var k := clampf(float(att["t"]) / float(T[ph]), 0.0, 1.0)
	if att["node"] == null and ph != "tremor" or (ph == "tremor" and k > 0.6):
		_build(s)
	var B: float = (s.get("deck") as Dictionary).get("beam", 6.0)
	var side: float = att["side"]
	var heel := 0.0
	var body_y := -14.0
	var reach := 0.0
	var curl := 0.2
	var writhe := 1.2
	match ph:
		"tremor":
			body_y = lerpf(-16.0, -6.0, k)
			_churn(s, dt, 0.55, B)
			if float(att["snd_t"]) <= 0.0:
				att["snd_t"] = 2.5
				_sound("weather/thunder", -12.0)
			if k >= 1.0:
				_phase("rise")
		"rise":
			body_y = lerpf(-6.0, BODY_Y, smoothstep(0.0, 1.0, k))
			reach = smoothstep(0.1, 1.0, k)
			curl = lerpf(0.2, 1.2, k)
			heel = 0.05 * k
			_churn(s, dt, 0.35, B)
			if att.get("roared") == null:
				att["roared"] = true
				_sound("gas/whale", 0.0)
			if k >= 1.0:
				_phase("wrap")
		"wrap":
			body_y = BODY_Y
			reach = 1.0
			curl = 1.2 + smoothstep(0.0, 0.4, k) * (WRAP - 1.2)
			writhe = lerpf(1.2, 0.35, smoothstep(0.0, 0.4, k))
			heel = lerpf(0.05, HEEL, smoothstep(0.0, 0.6, k)) + sin(float(att["age"]) * 1.3) * 0.03
			if float(att["snd_t"]) <= 0.0:
				att["snd_t"] = 3.2
				_sound("gas/creak", -4.0)
			if k >= 1.0:
				_phase("sinking" if bool(att["sink"]) else "letgo")
		"sinking":
			body_y = BODY_Y
			reach = 1.0
			curl = WRAP + 0.2
			writhe = 0.3
			heel = lerpf(HEEL, 0.7, k)
			att["pitch"] = -0.32 * smoothstep(0.0, 0.7, k)
			att["down"] = SINK_M * pow(k, 1.7)
			_churn(s, dt, 0.25, B)
			if float(att["snd_t"]) <= 0.0:
				att["snd_t"] = 2.0
				_sound("gas/creak", -2.0)
				_debris(s, 3)
			if k >= 1.0:
				_sunk(s)
				return
		"letgo", "flee":
			body_y = lerpf(BODY_Y, -16.0, smoothstep(0.2, 1.0, k))
			reach = 1.0 - smoothstep(0.0, 0.7, k)
			curl = lerpf(WRAP, 0.3, smoothstep(0.0, 0.5, k))
			writhe = 1.4
			heel = lerpf(float(att["heel"]), 0.0, smoothstep(0.0, 0.8, k)) if k < 1.0 else 0.0
			if k >= 1.0:
				_end(true)
				return
	att["snd_t"] = float(att["snd_t"]) - dt
	if ph != "letgo" and ph != "flee":
		att["heel"] = heel
	# The ship: held fast where it caught her, heeled over to it (and in the end down by the bow, going under);
	# let go, she lurches back onto her course (her timetable's place, caught up with as it sinks away).
	var roll := -side * heel   # (towards it: its side's mast over)
	var hold := Transform3D(Basis(Vector3(0, 0, 1), roll) * Basis(Vector3(1, 0, 0), float(att["pitch"])), Vector3(0, -float(att["down"]), 0))
	var held: Transform3D = att["base"]
	if ph == "letgo" or ph == "flee":
		s.call("pose", Galaxy.time, 0.0)
		held = held.interpolate_with(s.transform, smoothstep(0.0, 1.0, k))
	s.transform = held * hold
	# Its body and arms.
	var n: Node3D = att["node"]
	if n:
		var body: Node3D = n.get_node("Body")
		body.position.y = body_y
		var kr := CLIPS.motion("sea_kraken", "sway")   # (the "sway" clip saved in the Animation editor: its arms' sweep)
		for a: MeshInstance3D in att["arms"]:
			var tent := bool(a.get_meta("tent"))
			a.set_instance_shader_parameter("reach", reach)
			a.set_instance_shader_parameter("curl", curl * (0.85 if tent else 1.0) + float(a.get_meta("dc")))
			a.set_instance_shader_parameter("writhe", writhe * (1.3 if tent else 1.0) * float(kr["amp"]))
			a.set_instance_shader_parameter("flash", float(att["flash"]))
			a.visible = reach > 0.01
			a.position.y = float(a.get_meta("y0")) - (1.0 - reach) * 1.5
		for f: Node3D in att["foes"]:
			f.visible = reach > 0.3
			(f as Object).set("dead", reach < 0.3 or ph in ["flee", "letgo"])


## Its body and arms, beside the ship's side (children of the ship: they heel and go down with her).
func _build(s: Node3D) -> void:
	if att["node"] != null:
		return
	var d := look()
	if d.is_empty():
		return
	var n := LOOK.node_of(d)
	n.name = "GiantSquid"
	var dk: Dictionary = s.get("deck")
	var L := float(dk.get("len", 20.0))
	var B := float(dk.get("beam", 6.0))
	var side: float = att["side"]
	s.add_child(n)
	n.transform = Transform3D.IDENTITY
	# The body: head to the hull, its mantle trailing out and down into the water.
	var body: Node3D = n.get_node("Body")
	var fwd := Vector3(-side, 0.12, 0.2).normalized()   # (its head's way, -z: at her side, its mantle out along the water behind it)
	body.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), Vector3(side * (B * 0.5 + 2.4), -14.0, 0.0))
	body.scale = Vector3.ONE
	# The arms: out of the water along her side, over the rail; the tentacles across her deck.
	var arms: Array = []
	var zs := [-0.36, -0.24, -0.12, -0.03, 0.06, 0.15, 0.27, 0.38]
	var i := 0
	for c in n.get_children():
		if not c is MeshInstance3D or not str(c.name).begins_with("Arm"):
			continue
		var mi := c as MeshInstance3D
		var tent := i >= 8   # (KrakenLook's roots: eight arms, then the two tentacles)
		var z: float = (zs[i] as float) * L if i < 8 else (-0.08 if i == 8 else 0.1) * L
		var root := Vector3(side * (B * 0.5 + (0.6 if not tent else 1.4)), -0.8 if not tent else -1.0, z)
		var up := Vector3(side * 0.05, 1.0, 0.0).normalized() if not tent else Vector3(side * 0.1, 1.0, (0.35 if i == 8 else -0.35)).normalized()
		var inward := Vector3(-side, 0.0, 0.0)
		mi.transform = Transform3D(LOOK.limb_basis(up, inward), root)
		mi.set_meta("i", i)
		mi.set_meta("tent", tent)
		mi.set_meta("y0", root.y)
		mi.set_meta("dc", rng.randf_range(-0.25, 0.2) if not tent else -0.6)
		mi.set_instance_shader_parameter("phase", i * 1.37)
		mi.set_instance_shader_parameter("reach", 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		arms.append(mi)
		i += 1
	att["node"] = n
	att["arms"] = arms
	# What you can hit: its head by the hull, and its arms over the rail.
	var foes: Array = []
	for p: Vector3 in [Vector3(side * (B * 0.5 + 2.2), 0.2, 0.0), Vector3(side * (B * 0.5 - 0.2), 2.6, -L * 0.2), Vector3(side * (B * 0.5 - 0.2), 2.6, L * 0.2)]:
		var f := Foe.new()
		f.kraken = self
		f.reach = 3.0 if foes.is_empty() else 2.2
		f.position = p
		f.add_to_group("bolt_foe")
		n.add_child(f)
		foes.append(f)
	att["foes"] = foes


## The water churning over it: spray thrown up beside her, now and then.
func _churn(s: Node3D, dt: float, every: float, B: float) -> void:
	att["fx_t"] = float(att["fx_t"]) - dt
	if float(att["fx_t"]) > 0.0 or cosmos.get("world") == null:
		return
	att["fx_t"] = every
	var side: float = att["side"]
	var p := s.to_global(Vector3(side * (B * 0.5 + rng.randf_range(1.0, 6.0)), 0.1, rng.randf_range(-8.0, 8.0)))
	var up := (s.global_position - (att["pl"] as Node3D).global_position).normalized()
	Fx.spawn("water_spray", cosmos.world, p, rng.randf_range(1.6, 2.8), Fx.basis_up(up))


## Planks and spars off her, floating where she went down (a minute, then gone).
func _debris(s: Node3D, n: int) -> void:
	var pl: Node3D = att["pl"]
	var emp := str((s.get("ln") as Dictionary).get("empire", "minoa"))
	var mat := EmpireKit.mat("hull", emp)
	for i in n:
		var m := EmpireKit.Mesher.new()
		var L := rng.randf_range(1.2, 3.5)
		m.box(Vector3(1, 1, 1), Transform3D(Basis.from_scale(Vector3(0.3, 0.12, L)), Vector3.ZERO), EmpireKit.WOOD)
		var mi := MeshInstance3D.new()
		mi.mesh = m.commit()
		mi.material_override = mat
		pl.add_child(mi)
		var at := pl.to_local(s.global_position) + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
		var d := at.normalized()
		var lvl := float(pl.shape.water_level(d))
		var fw := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized().rotated(d, rng.randf() * TAU)
		mi.transform = Transform3D(Basis.looking_at(fw, d), d * (float(pl.radius) + lvl + 0.05))
		var tw := mi.create_tween()
		tw.tween_interval(60.0)
		tw.tween_callback(mi.queue_free)


func _sound(key: String, db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Sfx.play(key, db, 0.1)


## She's gone: off the timetable, her wreck on the floor under her.
func _sunk(s: Node3D) -> void:
	var pl: Node3D = att["pl"]
	var S: Dictionary = CosmosGame.extra.get("sea_sunk", {})
	S["%s|%s" % [att["key"], att["id"]]] = Galaxy.time
	CosmosGame.extra["sea_sunk"] = S
	var base: Transform3D = att["base"]
	var ln: Dictionary = s.get("ln")
	var d := base.origin.normalized()
	var fw := -base.basis.z
	var kind := str(ln.get("kind", "merchant"))
	wrecks().add({"world": att["key"], "d": [d.x, d.y, d.z], "fwd": [fw.x, fw.y, fw.z], "kind": kind, "empire": str(ln.get("empire", "minoa")),
		"name": str(ln.get("name", "")), "t": Galaxy.time, "rich": kind == "merchant" or rng.randf() < 0.3, "seed": absi(hash("%s|%s|%d" % [att["key"], att["id"], int(Galaxy.time)]))})
	_debris(s, 5)
	GameLog.post("The %s went down - her wreck lies on the bottom" % _ship_name(s), "danger")
	if cosmos.get("hud"):
		cosmos.hud.flash("The %s is lost" % _ship_name(s), 3.0)
	_end(false)
	s.visible = false   # (CosmosSea frees her: she's sunk() now)


func _end(_ok: bool) -> void:
	var s: Node3D = att.get("ship")
	if is_instance_valid(att.get("node")):
		(att["node"] as Node).queue_free()
	if is_instance_valid(s):
		s.remove_meta("kraken")
	att = {}
	_check = CHECK_S * 4.0
