class_name CosmosNpc
extends Node3D
## A pirate android on a planet in the 3D game (stage 3): its actual model
## (made by the game's code - Stage3D.Characters, skins/pirate.gd; its
## clips: walk, guard, gun_idle, gun_walk, fire, hit, ko). It guards its camp
## - pacing about it - until you come within SIGHT: then it raises its rifle,
## keeps 14-26 m from you, strafing, and fires bolts (CosmosBolt, a little
## wide - the further, the wider). Hit, it flinches; at no health it drops
## (ko) and is gone a few seconds later.
## Or a town's citizen (citizen_of): the automaton's model in its empire's
## colours (CosmosModels' recolouring), walking between the town's open
## spots, pausing, turning to look at you when you come close.

const SIGHT := 48.0
const TACT := preload("res://scripts/world/life/npc_tactics.gd")   # (how the enemies fight: cover, retreat, healing, surround, ambush)
const PACE := preload("res://scripts/core/pace.gd")
const SPEED := 3.0
const FIRE_EVERY := 1.15
const DAMAGE := 7.0

var _turn := SmoothTurn.new(5.0, 4.5, 9.0)   # (a citizen turns unhurried, smoothly)
var planet: CosmosPlanet
var cosmos: Node
var camp := Vector3.ZERO         # planet-local
var hp := 80.0
var max_hp := 80.0
var dead := false
var reach := 0.55
var facing := Vector3.FORWARD
var _goal := Vector3.ZERO
var _t := 0.0
var _fire := 0.0
var _anim: AnimationPlayer
var _clip := ""
var _strafe := 1.0
var _dead_t := 0.0
var _rng := RandomNumberGenerator.new()
var label := "Pirate android"
var town: CosmosTown = null      # (a citizen's)
var _tl := Vector3.ZERO          # (a citizen's place, town-local)
var _wait := 0.0
var _via: Array = []             # (a citizen's way over its town's canals to its goal: a bridge's ends - CosmosTown.route)
var _haunt: Array = []           # (where it's going to stop a while: one of its town's haunts - a bench, a stall, a fountain, a parapet)
var _sit := false                # (sat on a bench)
var _face_to := Vector3.ZERO     # (what it turns to look at, stopped there)


var model_id := "pirate"
var weapon := ""                 # (a townsperson's: rifle, bow, axe - or none)
var pid := ""                   # a town's resident: their record (People)
var role := "pirate"             # pirate, guard (armed townsfolk), kilon
var _foe: Node3D = null
var _scan := 0.0
const WEAPON_HIDE := {"rifle": ["MIN_Bow", "MIN_Axe"], "bow": ["MIN_Rifle", "MIN_Axe"], "axe": ["MIN_Rifle", "MIN_Bow"]}
const WEAPON_NAME := {"rifle": "laser rifle", "bow": "laser bow", "axe": "labrys"}


## The empires' people: each its own android (made by the game's code - a skin
## each, scripts/world/models/android/skins/<id>.gd): the Minoans' triceratops and palace
## guard, Athens' horned owl-eyed theropod, Sparta's crested tyrant, Mycenae's
## gold-domed mask, Ionia's lapis duck-bill with its long crest, the Cyclades'
## pale idol; the Sea Peoples' pirate.
const PEOPLE := {"minoa": "minoan", "athens": "athenian", "sparta": "spartan", "mycenae": "mycenaean", "ionia": "ionian", "cyclades": "cycladic",
	"pirates": "pirate"}
const WEAPONS := ["MIN_Rifle", "MIN_Bow", "MIN_Axe"]


## Which model one of `empire`'s people wears (an empire without its own yet:
## the Minoan android, recoloured - `dress`; the independents: anyone's).
static func people_id(empire: String, rng: RandomNumberGenerator) -> String:
	var emp := empire
	if not PEOPLE.has(emp):
		emp = Galaxy.MAJOR[rng.randi() % Galaxy.MAJOR.size()]
	if emp == "minoa" and rng.randf() < 0.35 and Stage3D.has_model("guard"):
		return "guard"
	var id: String = PEOPLE[emp]
	return id if Stage3D.has_model(id) else "minoan"


## The weapons `id`'s model can carry.
static func weapons_of(id: String) -> Array:
	return ["rifle", "bow", "axe"] if id == "minoan" else (["rifle"] if id in ["guard", "athenian", "spartan", "mycenaean", "ionian", "cycladic"] else [])


## Dresses a person's model (`id`, just instantiated): its parts merged into one
## draw, `weapon` shown ("": unarmed - none of them), and - the Minoan android
## standing in for another empire's - that empire's colours.
static func dress(model: Node3D, id: String, empire: String, weapon := "") -> void:
	var hide: Array = WEAPONS if weapon == "" else WEAPON_HIDE.get(weapon, [])
	var recolor: Array = []
	if id == "minoan" and empire != "minoa" and PEOPLE.has(empire):
		var L: Array = CosmosTown.LOOKS.get(empire, CosmosTown.LOOKS[""])
		var main: Array = L[CosmosTown.WALL]
		var acc: Array = L[CosmosTown.RED]
		recolor = [Color(main[0], main[1], main[2], 0.85), Color(acc[0], acc[1], acc[2], 1.0), Color(Galaxy.empire_color(empire), 0.8)]
	CosmosModels.apply(model, id, recolor, hide)


## Arms and armour (Gear.npc_kit by its model - a Spartan's spear and crested helmet, a palace guard's labrys, a
## pirate's pistol...): meta "kit" {weapon, armour, quality}; `weapon` then the way it fights ("axe" up close, a
## "rifle" from afar); its armour's soak, extra health and energy shield in metas (EquipNode.absorb). A Minoan
## android keeps its own rifle, bow or labrys now and then (only the armour).
const EQUIP_RIG := preload("res://scripts/world/models/equip_rig.gd")
const EQUIP_NODE := preload("res://scripts/world/models/equip_node.gd")


func arm() -> void:
	var rng := RandomNumberGenerator.new()   # (a draw of its own: its other choices - its aim, its rounds - as they were)
	rng.seed = hash([_rng.seed, "kit"])
	var kit := Gear.npc_kit(model_id, rng)
	if str(kit["weapon"]) == "" and (kit["armour"] as Array).is_empty():
		return
	if model_id == "minoan" and weapon != "" and rng.randf() < 0.4:
		kit["weapon"] = ""
	set_meta("kit", kit)
	if str(kit["weapon"]) != "":
		weapon = "axe" if Gear.is_melee(str(kit["weapon"])) else "rifle"
	var a := Gear.npc_armour(kit["armour"])
	max_hp += float(a["max_hp"])
	hp = max_hp
	set_meta("armour_soak", float(a["soak"]))
	if float(a["shield"]) > 0.0:
		set_meta("es_max", float(a["shield"]))
		set_meta("es", float(a["shield"]))
		set_meta("es_regen", float(a["shield_regen"]))


## Its kit's weapon's stats (Gear.weapon_stats; {} with none - its own).
func kit_weapon() -> Dictionary:
	var w := str((get_meta("kit", {}) as Dictionary).get("weapon", ""))
	return Gear.weapon_stats(w) if w != "" else {}


## What it's armed with, in words.
func weapon_name() -> String:
	var w := str((get_meta("kit", {}) as Dictionary).get("weapon", ""))
	return str(Gear.FOOT[Gear.kind_of(w)]["name"]).to_lower() if w != "" else WEAPON_NAME.get(weapon, "unarmed")


## Its kit put on its model (EquipRig: on its bones, in its body's own material - its people's colours).
func _equip(model: Node3D, id: String) -> void:
	if has_meta("kit") and (weapon == "" or has_meta("attire")):   # (made one of the town's unarmed since - a mayor, a prisoner: no kit)
		for k in ["kit", "armour_soak", "es", "es_max", "es_regen"]:
			remove_meta(k)
	var kit: Dictionary = get_meta("kit", {})
	if kit.is_empty():
		return
	var items: Array = (kit["armour"] as Array).duplicate()
	if str(kit["weapon"]) != "":
		items.append(str(kit["weapon"]))
	if is_inside_tree() and not EQUIP_RIG.ready(model, id, items):   # (made on a worker: on it a moment later)
		get_tree().create_timer(0.1, false).timeout.connect(_equip_later.bind(model.get_instance_id(), id))
		return
	var body: MeshInstance3D = model.find_child("Body", true, false)
	EQUIP_RIG.dress(model, id, items, body.get_surface_override_material(0) if body else null, self)


func _equip_later(model_iid: int, id: String) -> void:
	var m := instance_from_id(model_iid) as Node3D
	if m != null and not m.is_queued_for_deletion() and not is_queued_for_deletion():
		_equip(m, id)


var dungeon: CosmosDungeon = null   # (the dead's: a skeleton's, a demon's)
var in_cave := false                # (the dead of a cave in the ground - PlanetShape.caves: walking its carved floor)
var scale_k := 1.0
var dmg_k := 1.0                    # (its blows' and bolts' damage, x: the Labyrinth's dead hit hard)
var yielded := false                # (the Minotaur, beaten to his knees: he yields - no more fighting)
## The Labyrinth's foes beyond the dead's: "guardian" - a bronze guardian (the Minoan android, a labrys); "minotaur" -
## its master in the hall at its heart, who yields when nearly beaten (Cosmos.minotaur_yields).
const MINOTAUR_YIELD := 0.06        # (of his health: there he yields)
## His own fight - the throne, the labrys's swings, the leap and its slam (its state in metas on him; loaded by path).
const MINOTAUR := preload("res://scripts/world/life/minotaur_fight.gd")


## One of a dungeon's dead: "skeleton" (a sword and a shield), "demon"
## (claws and fire), `boss`: the demon lord by its chest.
func foe_of(d: CosmosDungeon, seed: int, kind: String, boss := false) -> void:
	dungeon = d
	planet = d.planet
	_as_foe(seed, kind, boss)


## One of a cave's dead (a cave in the planet's ground: Cosmos._cave_wake).
func cave_foe(pl: CosmosPlanet, seed: int, kind: String, boss := false) -> void:
	in_cave = true
	planet = pl
	_as_foe(seed, kind, boss)


func _as_foe(seed: int, kind: String, boss: bool) -> void:
	_rng.seed = seed
	role = kind
	model_id = kind
	if kind == "skeleton":
		label = "Skeleton warrior"
		max_hp = 60.0
	elif kind == "guardian":
		label = "Bronze guardian"
		model_id = "minoan"
		max_hp = 140.0
		scale_k = 1.15
	elif kind == "minotaur":
		label = "The Minotaur"
		model_id = "minotaur" if Stage3D.has_model("minotaur") else "demon"
		max_hp = 26000.0   # (ten times what he had: 2600)
		scale_k = 1.6 if model_id == "minotaur" else 1.9   # (the model's man-sized: half as big again)
	else:
		label = "Demon lord" if boss else "Demon"
		max_hp = 600.0 if boss else 150.0
		scale_k = 1.7 if boss else 1.25
	if dungeon and dungeon.maze:   # (the Labyrinth: its dead stronger, and deadly)
		max_hp *= 2.0 if kind != "minotaur" else 1.0
		dmg_k = 2.5
	hp = max_hp
	reach = 0.55 * scale_k * (1.6 if kind == "minotaur" else 1.0)
	name = label.replace(" ", "_")
	_fire = _rng.randf_range(0.5, 1.5)


## One of a town's people: in a Minoan town its palace guards and its
## androids (laser rifle, laser bow or labrys), in another empire's the
## android in that empire's colours; `kind` "kilon": Kilon Alios.
func citizen_of(t: CosmosTown, seed: int, kind := "") -> void:
	town = t
	planet = t.planet
	_rng.seed = seed
	_wait = _rng.randf_range(0.0, 3.0)
	var empire := str(t.site["empire"])
	if kind in ["vendor", "courier", "pilot"]:   # (the city's people by its landing field: CosmosSandbox)
		role = kind
		model_id = people_id(empire, _rng)
		weapon = ""
		label = str(CosmosSandbox.ROLES[kind]).capitalize()
		name = kind.capitalize()
		if kind == "courier":
			facing = Vector3.RIGHT   # (behind the logistics house's counter, facing its door)
		elif kind == "vendor":
			facing = Vector3.RIGHT   # (sat at his desk, facing his door - CosmosSandbox.spots)
			_sit = true
		return
	role = "guard"
	name = "Citizen"
	model_id = people_id(empire, _rng)
	var ws := weapons_of(model_id)
	weapon = ws[_rng.randi() % ws.size()] if not ws.is_empty() else ""
	if weapon != "":
		arm()
	if model_id == "guard":
		label = "Minoan palace guard"
		return
	label = "%s android (%s)" % [Galaxy.EMPIRES.get(empire, {}).get("short", "Independent"), weapon_name()]


func setup(pl: CosmosPlanet, camp_local: Vector3, seed: int) -> void:
	planet = pl
	camp = camp_local
	_rng.seed = seed
	_fire = _rng.randf_range(0.5, 1.5)
	name = "Pirate"
	weapon = "rifle"
	arm()


func _ready() -> void:
	var id := model_id
	if not Stage3D.has_model(id):
		id = "player"
	if Stage3D.has_model(id):
		var model: Node3D = Stage3D._scene(id).instantiate()
		model.rotation.y = PI
		model.scale = Vector3.ONE * scale_k
		add_child(model)
		if dungeon or in_cave:
			CosmosModels.apply(model, id, [], ["MIN_Rifle", "MIN_Bow"] if role == "guardian" else [])   # (a guardian: its labrys only)
		elif town and has_meta("attire"):   # (a town's civic people - town_civic.gd: the mayor's finery, a prisoner's drab, a trader's own - unarmed)
			CosmosModels.apply(model, id, get_meta("attire"), WEAPONS)
			_tl = town.to_local(global_position) if is_inside_tree() else Vector3.ZERO
		elif town:
			var own_gun: bool = str((get_meta("kit", {}) as Dictionary).get("weapon", "")) == ""
			dress(model, id, str(town.site["empire"]), ("" if not own_gun else (weapon if weapon != "" else "rifle")))   # (a kit's weapon in place of its own)
			_tl = town.to_local(global_position) if is_inside_tree() else Vector3.ZERO
		elif has_meta("posse"):   # (an empire's bounty hunters - bounty.gd: its dress, its kit's gun or its own rifle)
			dress(model, id, str(get_meta("posse")), weapon if str((get_meta("kit", {}) as Dictionary).get("weapon", "")) == "" else "")
		elif has_meta("crew_of"):   # (a ship's crew - ShipCrew: its empire's dress, unarmed - a pirate ship's, armed)
			dress(model, id, str(get_meta("crew_of")), weapon if str(get_meta("crew_of")) == "pirates" else "")
		else:
			CosmosModels.apply(model, id, [], ["bone:gun"] if has_meta("kit") and id == "pirate" else [])   # (two draws: its parts merged, colours in the vertices; a kit's gun in place of its own)
		_equip(model, id)
		_anim = model.find_child("AnimationPlayer", true, false)
		Stage3D.loop_clips(_anim, id, ["walk", "guard", "idle", "gun_idle", "gun_walk", "run", "sit", "console"])   # (a whole cycle long: no jump at the seam)
	else:
		var cap := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.4
		cm.height = 1.9
		cap.mesh = cm
		cap.position.y = 0.95
		add_child(cap)
	if yielded and _anim and _anim.has_animation("yield_idle"):
		_play("yield_idle")
		return
	_play("guard" if dungeon or in_cave else (("gun_idle" if weapon != "" else "idle") if town else "guard"))


## Its `facing` in a town's or a dungeon's own frame (not the world's): not turned
## with the world's spin by Cosmos._spin_carry (its place comes from that frame).
func spin_local() -> bool:
	return is_instance_valid(town) or is_instance_valid(dungeon)


func up() -> Vector3:
	if dungeon:
		return dungeon.global_basis.y
	if planet == null:   # (a ship's crew: its insides' up)
		var par := get_parent()
		return (par as Node3D).global_basis.y if par is Node3D else Vector3.UP
	return (global_position - planet.global_position).normalized()


func hurt(dmg: float, _from: Vector3) -> void:
	if dead or yielded:
		return
	var MD: GDScript = load("res://scripts/world/life/npc_medic.gd")
	MD.ensure(self)   # (a fighter: its personal shield and medkits - npc_medic)
	if has_meta("armour_soak"):
		var es0: float = EQUIP_NODE.charge_of(self) if has_meta("es_max") else 0.0
		dmg = EQUIP_NODE.absorb(self, dmg)   # (its energy shield first, then its armour's share)
		if es0 > 0.0:
			MD.shield_fx(self, EQUIP_NODE.charge_of(self) <= 0.01)
	hp -= dmg
	if role == "minotaur" and hp <= max_hp * MINOTAUR_YIELD:   # (beaten to his knees: he yields)
		hp = max_hp * MINOTAUR_YIELD
		yielded = true
		MINOTAUR.on_hurt(self)   # (mid-leap or on his throne: down where he is)
		_play("yield" if _anim and _anim.has_animation("yield") else "ko", true)
		if cosmos and cosmos.has_method("minotaur_yields"):
			cosmos.minotaur_yields(self)
		return
	var armed := (_clip.begins_with("gun") or _clip in ["fire", "raise"]) and _anim != null and _anim.has_animation("gun_hit")   # (the rifle in hand: kept in it)
	if not (role == "minotaur" and MINOTAUR.on_hurt(self)):   # (he doesn't stagger - on his throne, he rises)
		_play("gun_hit" if armed else "hit", true)
	_t = 0.0
	if hp <= 0.0:
		dead = true
		_play("gun_ko" if armed and _anim.has_animation("gun_ko") else "ko", true)   # (shot down: the rifle falls from his hands)
		load("res://scripts/world/life/ragdoll.gd").fall(self, planet, _from, dmg)   # (a body falling - the clip where it can't)
		if cosmos:
			cosmos.npc_died(self)


## Past LAZY_NEAR m of you it thinks 60 times a second, past LAZY_FAR 30, past 90 m 15 - the time it missed added in;
## nearer, every frame.
const LAZY_NEAR := 10.0
const LAZY_FAR := 35.0
var _lazy := 0
var _lazy_dt := 0.0
var _anim_manual := false


func _lazy_step(delta: float) -> float:
	_lazy_dt += delta
	var f: Node3D = cosmos.focus() if cosmos and cosmos.has_method("focus") else null
	var d2: float = f.global_position.distance_squared_to(global_position) if f != null else 0.0
	var far := d2 > LAZY_NEAR * LAZY_NEAR
	if _anim and (far != _anim_manual or (_anim.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL) != far):   # (its animation too: far, posed a frame in three - the player's own mode checked, not only the flag: a model comes from Stage3D posed by hand)
		_anim_manual = far
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if far else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	if far and _lazy_dt < 1.0 / (60.0 if d2 < LAZY_FAR * LAZY_FAR else (30.0 if d2 < 8100.0 else 15.0)):
		return -1.0
	var d := minf(_lazy_dt, 0.15)
	_lazy_dt = 0.0
	if _anim_manual and _anim:
		_anim.advance(d)
	return d


## Its clips played every frame by the AnimationPlayer itself - for what thinks every frame and never calls
## _lazy_step (the pirates' fights - npc_tactics, a dungeon's or a cave's, the alarm run, the fall): posed by hand
## there, nothing would advance them - the clip frozen on its first frame.
func _anim_live() -> void:
	if _anim and _anim.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	_anim_manual = false


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if planet == null:
		return
	if dead:
		_anim_live()
		_dead_t += delta
		if _dead_t > 14.0:   # (lying where it fell a while)
			queue_free()
		return
	if ride != null:   # (a local pilot off to his hired ship: across the field, up its ramp, to its pilot's seat)
		if role == "pirate" and _crew >= 2 and not has_meta("band_board") and is_instance_valid(ride):   # (the raid over, not freed: out again)
			var sh := ride
			disembark(sh)
			return
		if _crew == 4:
			_lazy_step(delta)   # (seated: a child of its insides, carried with it - only its clip to pose)
			return
		var d := _lazy_step(delta)
		if d >= 0.0:
			_to_ride(d)
		elif _crew == 1 and _dl != Vector3.INF and is_instance_valid(ride):
			global_position = ride.to_global(_dl)   # (a frame he doesn't think: still where he was by it)
		return
	if _off in [1, 4]:   # (a landing field's pilot on his ship's ramp: down it, or back up it)
		if not is_instance_valid(off_ship):
			_off = (0 if role == "pirate" else 2) if _off == 1 else 5
			process_priority = 0
			return
		var d := _lazy_step(delta)
		if d >= 0.0:
			_walk_ramp(d)
		else:
			global_position = off_ship.to_global(_dl)
		return
	if _off == 5:
		return   # (back aboard: gone with it)
	if has_meta("alerting"):
		_anim_live()
	if has_meta("alerting") and load("res://scripts/world/life/bounty.gd").run_step(self, delta):   # (a witness of your kill, running to raise the alarm - bounty.gd)
		return
	if town:
		var d := _lazy_step(delta)
		if d >= 0.0:
			_citizen(d)
		return
	_anim_live()   # (everything below thinks every frame)
	if dungeon:
		_dungeon_fight(delta)
		return
	if in_cave:
		_cave_fight(delta)
		return
	if role in ["pirate", "posse"]:   # (over 12 m from you: 60 steps a second at most, 30 past 60 m - its clip's every frame)
		var eye: Node3D = cosmos.focus() if cosmos and cosmos.has_method("focus") else null
		var away := eye.global_position.distance_squared_to(global_position) if eye != null else 0.0
		if away > 144.0:
			delta = minf(PACE.due(self, delta, 60.0 if away < 3600.0 else 30.0), 0.05)
			if delta <= 0.0:
				return
	if role in ["pirate", "posse"] and TACT.planet_step(self, delta):   # (the pirates: bands, cover, retreat, healing, ambush - npc_tactics.gd)
		return
	var u := up()
	var me := planet.to_local(global_position)   # (planet-local, as its camp: the world turns)
	var player: Node3D = cosmos.walker if cosmos else null
	var to := Vector3.ZERO
	var pd := INF
	if player and not player.get("downed"):
		to = player.global_position - global_position
		pd = to.length()
		if pd < SIGHT:   # (seen? - its stance, and what's between: looked at a few times a second, kept a while once seen)
			var now := Time.get_ticks_msec()
			if now - int(get_meta("sees_ms", 0)) > 400:
				set_meta("sees_ms", now)
				if TACT.sees(self, player, SIGHT):
					set_meta("seen_ms", now)
			if now - int(get_meta("seen_ms", -100000)) > int(TACT.RECALL * 1000.0):
				pd = INF
	var move := Vector3.ZERO
	var busy := _anim != null and _clip in ["hit", "gun_hit", "fire"] and _anim.is_playing()
	if pd < SIGHT:
		var flat := to - u * to.dot(u)
		facing = flat.normalized()
		var side := facing.cross(u) * _strafe
		var want := 0.0
		if pd > 26.0:
			want = 1.0
		elif pd < 14.0:
			want = -1.0
		move = facing * want + side * 0.6
		_t -= delta
		if _t <= 0.0:
			_t = _rng.randf_range(1.5, 3.5)
			_strafe = -_strafe
		_fire -= delta
		if _fire <= 0.0 and not busy:
			_fire = FIRE_EVERY * _rng.randf_range(0.8, 1.3)
			var muzzle := global_position + u * 1.35 + facing * 0.7
			var aim: Vector3 = player.global_position + player.up() * 1.1 - muzzle
			var spread := 0.008 + pd * 0.0004
			aim = aim.normalized() + Vector3(_rng.randfn(0, spread), _rng.randfn(0, spread), _rng.randfn(0, spread))
			var kw := kit_weapon()   # (its kit's gun: its blow and pace)
			_fire *= clampf(float(kw.get("interval", 0.22)) / 0.22, 0.6, 3.0)
			if load("res://scripts/sim/ammo.gd").npc_shoot(self):   # (a round out of its magazine - none while reloading or dry)
				CosmosBolt.fire(cosmos, muzzle, aim, "enemy", DAMAGE * float(kw.get("damage", 14.0)) / 14.0)
				_play("fire", true)
		elif not busy:
			_play("gun_walk" if move.length() > 0.3 else "gun_idle")
	else:
		# On guard: pacing about the camp.
		_t -= delta
		if _t <= 0.0:
			_t = _rng.randf_range(3.0, 7.0)
			var t := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, _rng.randf() * TAU)
			_goal = camp + planet.dir_local(t) * _rng.randf_range(3.0, 14.0)
		var g := planet.dir_world(_goal - me)
		g -= u * g.dot(u)
		if g.length() > 1.0:
			move = g.normalized() * 0.6
			facing = g.normalized()
		if not busy:
			_play("walk" if move.length() > 0.1 else "guard")
	global_position += move * SPEED * delta
	var local := global_position - planet.global_position
	var d := local.normalized()
	global_position = planet.global_position + d * (planet.radius + maxf(planet.shape.height(planet.dir_local(d)), 0.0))
	if cosmos and cosmos.get("builds") and cosmos.builds.planet == planet:   # (kept out of what you've built - an unlocked door pushed open)
		global_position += cosmos.builds.push_body(global_position, 0.45, true)
	facing = (facing - d * facing.dot(d)).normalized()
	if facing.length() < 0.5:
		facing = d.cross(Vector3.RIGHT).normalized()
	global_basis = Basis.looking_at(facing, d)


## A citizen's day: to a spot, a pause, the next; facing you when you're near.
## Armed, it takes on the pirates and the hunting beasts that come near (rifle
## and bow fire; the labrys closes in and strikes). Kilon Alios stays where he
## stands, watching you.
const FAR_TOWN := 110.0


func _citizen(delta: float) -> void:
	if not is_instance_valid(town) or not town.built:
		return
	_tl = town.to_local(global_position)
	var y_was := _tl.y
	_tl.y = 0.0
	# (across town, out past FAR_TOWN: not drawn, not animated - they walk on unseen)
	var cam := get_viewport().get_camera_3d()
	var far := cam != null and cam.global_position.distance_squared_to(global_position) > FAR_TOWN * FAR_TOWN
	if visible == far:
		visible = not far
		if _anim:
			_anim.active = not far
	var me: Node3D = cosmos.walker if cosmos else null
	var move := Vector3.ZERO
	var speed := 1.3
	var near := me != null and _hands == "" and me.global_position.distance_to(global_position) < (9.0 if role in ["vendor", "courier", "pilot"] else 3.5)
	var armed := weapon != ""
	_scan -= delta
	if role == "guard" and _scan <= 0.0:
		_scan = 0.4
		_foe = _nearest_foe(45.0)
		if CosmosLandingField.hostile_town(town) and me and me.get("deck") == null and not me.get("downed") \
				and me.global_position.distance_to(global_position) < 45.0:
			_foe = me   # (a trespasser come back after the warning: shot on sight)
		elif me and me.get("deck") == null and not me.get("downed") and me.global_position.distance_to(global_position) < 45.0 \
				and load("res://scripts/world/life/bounty.gd").wanted(cosmos, str(town.site["empire"])) and TACT.sees(self, me, 45.0):
			_foe = me   # (a price on your head here: shot on sight - bounty.gd)
	if role == "warden" and _hostile and _scan <= 0.0 and _off == 2:
		_scan = 0.4
		_foe = me if me and me.get("deck") == null and not me.get("downed") and me.global_position.distance_to(global_position) < 45.0 else null
	var scare: Dictionary = (load("res://scripts/world/life/town_scare.gd") as GDScript).step(self, town, _tl, cosmos) if _hands == "" and _off == 0 else {}
	if not scare.is_empty():   # (shots in the town: the unarmed run indoors - town_scare.gd)
		_sit = false
		move = scare["move"]
		speed = scare["speed"]
		if (scare["face"] as Vector3).length() > 0.1:
			facing = _turn.step(facing, scare["face"], Vector3.UP, delta)
		_play(str(scare["clip"]) if _anim and _anim.has_animation(str(scare["clip"])) else "idle")
	elif role in ["guard", "warden"] and _foe and is_instance_valid(_foe) and not _foe.get("dead") and not _foe.get("downed"):
		var to: Vector3 = town.to_local(_foe.global_position) - _tl
		to.y = 0.0
		facing = to.normalized() if to.length() > 0.1 else facing
		_fire -= delta
		var tz: Dictionary = TACT.act(self, delta, [_foe]) if role == "guard" else {}   # (a guard: cover, retreat to a house's doorway, surround - npc_tactics.gd)
		var tmove := Vector3.ZERO
		if not tz.is_empty() and tz["mode"] != "idle":
			var tw: Vector3 = town.global_basis.inverse() * (tz["move"] as Vector3)
			tmove = Vector3(tw.x, 0.0, tw.z)
			if tmove.length() > 0.01:
				tmove = tmove.normalized()
		var fire_ok: bool = tz.is_empty() or tz["mode"] == "idle" or bool(tz["fire"])
		var kw := kit_weapon()   # (a kit's weapon: its reach, pace and blow - Gear.weapon_stats; {} its own)
		if weapon == "axe":
			if to.length() > float(kw.get("reach", 1.6)) + 0.4:
				move = tmove if tmove != Vector3.ZERO else to.normalized()
				speed = 4.5
				_play("run")
			elif _fire <= 0.0:
				_fire = 1.1 * float(kw.get("interval", 0.8)) / 0.8
				_foe.hurt(18.0 * float(kw.get("damage", 36.0)) / 36.0, global_position)
				_play(str(kw.get("clip", "cross")) if _anim and _anim.has_animation(str(kw.get("clip", "cross"))) else "cross", true)
		else:
			if tmove != Vector3.ZERO:   # (moving to cover, a doorway, back from the foe)
				move = tmove
				speed = float(tz["speed"])
				if tz["mode"] in ["retreat", "room"]:
					facing = tmove
			var gclip := str(tz["clip"]) if not tz.is_empty() and tz["mode"] != "idle" else "gun_idle"
			var gg: Array = TACT.gait(self, gclip, move, speed, facing, Vector3.UP, not tz.is_empty() and tz["mode"] in ["cover", "ring", "ambush", "room"])   # (the gait by the way it moves against the way it faces: the feet planted)
			gclip = gg[0]
			speed = gg[1]
			if _clip == "fire" and _anim and _anim.is_playing():
				move = Vector3.ZERO   # (the shot: planted)
			if _fire <= 0.0 and fire_ok and not load("res://scripts/sim/ammo.gd").npc_shoot(self):
				_fire = 0.4   # (reloading, or dry: no round)
			elif _fire <= 0.0 and fire_ok:
				_fire = (1.0 if weapon == "rifle" else 1.6) * _rng.randf_range(0.85, 1.2) * clampf(float(kw.get("interval", 0.22)) / 0.22, 0.6, 3.0)
				var muzzle := global_position + up() * 1.35 + (town.global_basis * facing) * 0.7
				var aim: Vector3 = _foe.global_position + (_foe.up() if _foe.has_method("up") else Vector3.UP) * 0.8 - muzzle
				var b := CosmosBolt.fire(cosmos, muzzle, aim, "enemy" if _foe == me else "player", ((8.0 if _foe == me else 14.0) if weapon == "rifle" else 22.0) * float(kw.get("damage", 14.0)) / 14.0)
				b.gun(weapon)   # (its gun's flight: a rifle's, a pistol's, an arrow's)
				if weapon == "bow":
					b.tint = Color(0.4, 0.95, 1.0)
				elif kw.has("color"):
					b.tint = kw["color"]
				_play("fire", true)
			elif not (_clip == "fire" and _anim and _anim.is_playing()):
				_play(gclip)
				if _anim and TACT.GAIT.has(gclip):
					_anim.speed_scale = float(gg[2])
	elif role in ["captain", "warden"] and _off == 3 and (not is_instance_valid(off_ship) or (not (off_ship.get("hire") as Dictionary).is_empty() and off_ship.call("hire_state") != "wait")):
		_off = 2   # (his ship gone without him: one of the town's people a while yet)
		off_ship = null
		_off_goal = Vector3.INF
	elif role in ["captain", "warden"] and _off == 3:   # (his time ashore up - a warden called: back through the town to the ship's ramp)
		if _hands != "":
			_hands_step(delta)
		else:
			move = _ashore_step(_ramp_foot(), delta)
			speed = CREW_RUN if _off_hurry else CREW_SPEED
			if move == Vector3.ZERO:
				if is_instance_valid(off_ship):
					_board_own()   # (at its ramp's foot: up it, in, along its deck - to its pilot's seat, or to the trespasser)
				_play("carry_idle" if _box else "idle")
			else:
				_play("carry" if _box else ("run" if _off_hurry else "walk"))
	elif near:
		var to: Vector3 = town.to_local(me.global_position) - _tl
		to.y = 0.0
		if to.length() > 0.1 and not _sit:
			facing = _turn.step(facing, to, Vector3.UP, delta)   # (round smoothly - never snapped; sat: stays sat)
		_play("sit" if _sit else str(get_meta("pose", "gun_idle" if armed else "idle")))   # (a civic post's own clip: the speaker's at his lectern - town_civic.gd POSE)
	elif role in ["captain", "warden"]:   # (ashore: round the town's stops - the square, a door, the colonnade, the logistics house - a while at each)
		move = _round_step(delta)
	elif role in ["vendor", "courier", "pilot"] or _wait > 0.0:
		_wait -= delta
		if _face_to != Vector3.ZERO:   # (stopped at a haunt: turned to what it came for)
			facing = _turn.step(facing, _face_to, Vector3.UP, delta)
		_play("sit" if _sit else str(get_meta("pose", "gun_idle" if armed else "idle")))   # (a civic post's own clip: the speaker's at his lectern - town_civic.gd POSE)
	else:
		_sit = false
		_face_to = Vector3.ZERO
		var tgt: Vector3 = _via[0] if not _via.is_empty() else _goal
		var g := tgt - _tl
		g.y = 0.0
		_t -= delta
		if not _via.is_empty() and (g.length() < 0.8 or _t <= 0.0):
			_via.pop_front()   # (a bridge's end reached: on over it - then the next canal in the way, if any)
			if _via.is_empty() and _t > 0.0:
				_via = town.route(_tl, _goal)
		elif g.length() < ((0.9 if int(_haunt[2]) == 1 else 0.5) if not _haunt.is_empty() else 1.0) or _t <= 0.0:
			if not _haunt.is_empty() and (_t > 0.0 or g.length() < 1.6):   # (there - or as near as the crowd lets him)
				# (there: a while looking at what it came for - the fountain, the stall's goods, the water - or sat on the bench)
				var look: Vector3 = (_haunt[1] as Vector3) - _tl
				look.y = 0.0
				_face_to = look.normalized() if look.length() > 0.1 else Vector3.ZERO
				_sit = int(_haunt[2]) == 1
				if _sit:
					_tl = Vector3((_haunt[3] as Vector3).x, 0.0, (_haunt[3] as Vector3).z)
					if _face_to != Vector3.ZERO:
						facing = _face_to
				_wait = _rng.randf_range(10.0, 30.0) if _sit else _rng.randf_range(4.0, 14.0)
				_haunt = []
			else:
				_haunt = []
				if not town.haunts.is_empty() and _rng.randf() < 0.45:   # (to one of its squares', parks' and canals' haunts - a near one)
					_haunt = _near_haunt()
				if not _haunt.is_empty():
					_goal = _haunt[0]
					_t = 50.0
				else:
					_goal = _next_spot() + Vector3(_rng.randf_range(-1.5, 1.5), 0, _rng.randf_range(-1.5, 1.5))
					_t = 25.0
					_wait = _rng.randf_range(1.0, 6.0) if _rng.randf() < 0.6 else 0.0
				_via = town.route(_tl, _goal)
		else:
			move = g.normalized()
			facing = _turn.step(facing, move, Vector3.UP, delta)
			_play("gun_walk" if armed else "walk")
			_stuck_t += delta
			if _stuck_t > 2.0:   # (held up - a post, a wall, someone in the way: not walking on the spot - elsewhere)
				if _tl.distance_to(_stuck_at) < 0.5:
					_t = 0.0
				_stuck_t = 0.0
				_stuck_at = _tl
	var before := _tl
	var over := not town.wet.is_empty() and town.is_wet(_tl)   # (over a canal: on its bridge - its height kept, so the deck's a floor, not a wall)
	var up_on := over or y_was > 0.2   # (...and up on a deck past the water - a bridge's ramp over its quays: still on it, not pushed off its side as a wall)
	if up_on:
		_tl.y = maxf(y_was, 0.0)
	var want := move * speed * delta
	_tl += want
	if not _sit:   # (sat: on the bench - not pushed off it)
		var pu := town.push(_tl, 0.4)
		_tl += pu
		if pu.length() > 0.0001 and want.length() > 0.0001:   # (glancing off a wall - a parapet's corner: on along it at a walk, not inching sideways on the spot)
			var n := Vector3(pu.x, 0.0, pu.z).normalized()
			var along := want - n * want.dot(n)
			if along.length() > 0.0001 and along.length() < want.length() * 0.7:
				_tl += along.normalized() * want.length() - along
				_tl += town.push(_tl, 0.4)
	var r: float = town.site["r"]
	_tl.x = clampf(_tl.x, -r, r)
	_tl.z = clampf(_tl.z, -r, r)
	var wet := over or (not town.wet.is_empty() and town.is_wet(_tl))
	_tl.y = town.floor_top(Vector3(_tl.x, maxf(y_was, 0.0) if (wet or up_on) else 0.0, _tl.z))   # (on what he stands on: the paving, a pad's deck, a building's floor - not sunk in it)
	if not _sit and not wet and _tl.y > maxf(y_was, 0.0) + 0.45:   # (higher than a stair's step - a bench, a sill: a wall to him - slid along it, round)
		var y0 := maxf(y_was, 0.0)
		var best := Vector3(before.x, y0, before.z)
		for q: Vector3 in [Vector3(_tl.x, y0, before.z), Vector3(before.x, y0, _tl.z)]:
			var fy := town.floor_top(Vector3(q.x, y0, q.z))
			if fy <= y0 + 0.45 and Vector2(q.x - before.x, q.z - before.z).length() > Vector2(best.x - before.x, best.z - before.z).length():
				best = Vector3(q.x, fy, q.z)
		_tl = best
	if wet and (_tl.y < -0.2 or _tl.y > maxf(y_was, 0.0) + 0.4):   # (a canal's edge: not into the water, nor up onto a bridge's parapet - back, and another way: over a bridge)
		_tl = Vector3(before.x, 0.0, before.z)
		_tl.y = town.floor_top(Vector3(_tl.x, maxf(y_was, 0.0), _tl.z))
		_via = town.route(_tl, _goal)
		_t = minf(_t, 4.0) if _via.is_empty() else _t
		_off_goal = Vector3.INF   # (ashore - a pilot's round: his way worked out afresh from here)
	if _sit:
		_tl.y = (_tl.y + 0.06) if role == "vendor" or has_meta("civic") else 0.06   # (sat: its feet on the ground - the ore buyer's on his house's floor, a king's on his dais, a politician's on his tier - the seat under it, the clip's)
	global_position = town.to_global(_tl)
	var u := town.global_basis.y
	var f := town.global_basis * facing
	f = (f - u * f.dot(u)).normalized()
	if f.length() > 0.5:
		global_basis = Basis.looking_at(f, u)


## One of its town's haunts near (of a few looked at): [stand at, look at, sit, seat] - or [] (none).
func _near_haunt() -> Array:
	var hs: Array = town.haunts
	var best: Array = []
	var bd := INF
	for k in 5:
		var h: Array = hs[_rng.randi() % hs.size()]
		var d := Vector2((h[0] as Vector3).x - _tl.x, (h[0] as Vector3).z - _tl.z).length()
		if d >= 90.0:
			continue
		d *= 0.4 if int(h[2]) == 1 else 1.0   # (a bench to sit on: rather that)
		if d < bd:
			bd = d
			best = h
	return best


## Where to walk next in its town: one of its spots near (the next along a street,
## mostly - its spots are its streets', a few apart), not where it stands.
func _next_spot() -> Vector3:
	var best: Vector3 = town.spots[_rng.randi() % town.spots.size()]
	var bd := INF
	for k in 6:
		var p: Vector3 = town.spots[_rng.randi() % town.spots.size()]
		var d := Vector2(p.x - _tl.x, p.z - _tl.z).length()
		if d > 5.0 and d < bd:
			bd = d
			best = p
	return best


## A town's local pilot hired (CosmosSandbox._hire): when his ship is down on
## the field, its ramp down (CosmosNpcShip._hire_fly "wait"), he walks to it -
## round its hull to the ramp's foot, up the ramp (from there a child of its
## insides, CosmosNpcInterior, in its space - no longer one of the town's
## people), along the deck to the pilot's seat at its consoles, and sits there,
## carried with the ship wherever it flies. Its ship climbs only once he's
## seated (or after CosmosNpcShip.PILOT_WAIT).
var ride: Node3D = null          # (a local pilot's: the ship he's hired out with)
var _crew := 0                   # 1 across the ground, 2 up the ramp and along the deck, 3 into the seat, 4 seated
var _dl := Vector3.ZERO          # (aboard: where he is in its insides' space)
var _sit_t := 0.0
var _from := Vector3.ZERO
var _path: Array = []            # (aboard: the deck's points to walk through, its space)
const CREW_SPEED := 1.6          # m/s walking to it
const CREW_RUN := 4.2            # (you aboard already, waiting: he runs)


func board_ride(s: Node3D) -> void:
	if role == "captain" and _off in [2, 3]:   # (a landing field's pilot, in the town: back through it to his ship's ramp first)
		if _off == 2:
			go_back(true)
		if not is_instance_valid(town) or Vector2(_tl.x - _ramp_foot().x, _tl.z - _ramp_foot().z).length() > 1.2:
			return
		_off = 0
	ride = s
	process_priority = 4   # (after the ships each frame: moved with his, never a frame behind)
	if _crew == 0:
		_crew = 1
		_dl = Vector3.INF   # (where he is by it: taken on his first step)


## A pirate off to board the ship `s` (its band's raid: band_mode "roam", meta "band_board"): the crew's walk - round its hull
## to the ramp's foot, up the ramp, in at its door and a few steps along the deck. Aboard, meta "boarded" goes true (the
## director frees it then). Called by npc_tactics.planet_step; the walk stops, and it walks back out (disembark), if its
## band_board meta is taken away.
func board_pirate(s: Node3D) -> void:
	if ride == s or not is_instance_valid(s):
		return
	if s.has_method("make_interior"):
		s.call("make_interior")
	remove_meta("boarded")
	ride = s
	process_priority = 4
	_crew = 1
	_dl = Vector3.INF


## A pirate coming off the ship `s` (the director lands its band): put inside it at its door, it walks down the ramp to the
## foot and a step past it (the crew's walk of a landing field's pilot, _walk_ramp), then is the planet's again (tactics,
## its band metas). Meta "disembarking" while on the ramp; "disembarked" true once at the foot.
func disembark(s: Node3D) -> void:
	if not is_instance_valid(s):
		return
	var par := get_parent()
	if par and cosmos and cosmos.get("world") and par != cosmos.world and par is CosmosNpcInterior:
		reparent(cosmos.world, true)
	ride = null
	_crew = 0
	remove_meta("boarded")
	set_meta("disembarking", true)
	remove_meta("disembarked")
	off_ship = s
	process_priority = 4
	_off = 1
	var e := _ramp_ends(s)
	_off_path = [e[1], e[2], e[3]]
	_dl = e[0]
	if is_inside_tree():
		global_position = s.to_global(_dl)
	if _anim:
		_anim.active = true
	visible = true


## Seated at the consoles (or at the controls of a cabin with no seat).
func seated() -> bool:
	return _crew == 4


## Off the ride before he boarded (it left without him): one of the town's people again.
func drop_ride() -> void:
	if _crew <= 1:
		ride = null
		_crew = 0
		process_priority = 0


func _to_ride(delta: float) -> void:
	if not is_instance_valid(ride):
		ride = null
		if _crew >= 2:
			queue_free()   # (its ship gone with him aboard)
		_crew = 0
		return
	var inn: CosmosNpcInterior = ride.get("interior")
	if inn == null:
		inn = ride.call("make_interior")
	if _anim and not visible:
		visible = true
		_anim.active = true
	var hurry: bool = (cosmos != null and cosmos.walker != null and cosmos.walker.get("deck") == inn and _crew <= 2 and _seek == null) \
		or (has_meta("panic") and _crew <= 2)   # (a pirate fleeing its camp: running for the ship - pirate_director._panic_tick)
	var speed := CREW_RUN if hurry else CREW_SPEED
	var clip := "carry" if _box else ("run" if hurry else "walk")
	if _crew >= 5:
		_on_deck(inn, delta)   # (a trespasser aboard: to him, facing him, his arm taken and out down the ramp - or fired on)
		return
	if role == "pirate" and _crew == 1 and not has_meta("band_board"):   # (the raid called off before he got there)
		ride = null
		_crew = 0
		process_priority = 0
		return
	if _crew == 1:   # (across the field, round its hull, to the foot of its ramp - in its space: carried with its world as it turns)
		var foot: Vector3 = inn.foot if inn and inn.built else Vector3(0, -float(ride.call("rest_height")), 0)
		if _dl == Vector3.INF:
			_dl = ride.to_local(global_position)
		var go := _ground_goal(_dl, foot, inn)
		var to := go - _dl
		to.y = 0.0
		if Vector2(_dl.x - foot.x, _dl.z - foot.z).length() < 0.35:
			if inn and inn.ok and float(ride.get("_ramp_k")) > 0.99:   # (up the ramp: aboard from here, in its space)
				_aboard(inn)
				return
			_play("carry_idle" if _box else "idle")   # (its insides not made yet, or the ramp not down: he waits at its foot)
		elif to.length() > 0.001:
			var step := to.normalized() * minf(speed * delta, to.length())
			_dl += step
			_play(clip)
			global_basis = Basis.looking_at(ride.global_basis * step.normalized(), ride.global_basis.y)
		_dl.y = foot.y
		global_position = ride.to_global(_dl)
		return
	if _crew == 2:   # (up the ramp, along the deck, through its doorways, round beside the pilot's seat)
		if not inn.ramp_open():
			_dl.z = minf(_dl.z, inn.z_aft - 0.4)   # (its ramp up behind him)
		while not _path.is_empty() and Vector2(_dl.x - _path[0].x, _dl.z - _path[0].z).length() < 0.05:
			_path.pop_front()
		if _path.is_empty():
			if role == "pirate":   # (a few steps in along the deck: aboard - the director frees him now)
				_crew = 4
				_play("guard")
				set_meta("boarded", true)
				return
			if _seek != null:   # (in at its door, a trespasser aboard: to him)
				_crew = 5
				_seek_t = 0.0
				return
			if _box:
				set_carry(false)   # (the parcel stowed in its hold)
			if inn.pilot_pos == Vector3.INF:   # (no seat in a cabin this small: he stands at its controls)
				_crew = 4
				transform = Transform3D(Basis(), Vector3(_dl.x, inn.floor_y(_dl), _dl.z))
				_play("idle")
				return
			_crew = 3
			_sit_t = 0.0
			_from = _dl
			return
		_deck_walk(inn, speed, clip, delta)
		return
	# Into the seat: a step across into it from beside it, turning to the consoles, sitting down.
	_sit_t = minf(_sit_t + delta / 0.8, 1.0)
	var k := smoothstep(0.0, 1.0, _sit_t)
	_dl = _from.lerp(inn.pilot_pos, k)
	_dl.y = lerpf(inn.floor_y(_dl), inn.pilot_pos.y, k)   # (up onto its dais, under a canopy)
	var turn := Basis.looking_at(Vector3.RIGHT, Vector3.UP)
	transform = Transform3D(turn.slerp(Basis(), smoothstep(0.0, 1.0, minf(k * 1.6, 1.0))), _dl)
	_play("sit" if k > 0.35 else "idle")
	if _sit_t >= 1.0:
		_crew = 4
		inn.pilot_seat["who"] = self
		transform = Transform3D(Basis(), inn.pilot_pos)


## The next point of his walk to the ramp's foot (ship space): out to the side
## of its hull if he's beside or ahead of it, back past its stern, in to the foot.
func _ground_goal(l: Vector3, foot: Vector3, inn: CosmosNpcInterior) -> Vector3:
	var hb: AABB = ride.call("_hull_box")
	var side := maxf(absf(hb.position.x), absf(hb.end.x)) + 2.0
	var aft := foot.z + 2.5
	var sx := 1.0 if l.x >= 0.0 else -1.0
	var hw: float = inn.ramp_hw if inn and inn.built else 1.2
	if l.z > foot.z - 0.2 and absf(l.x - foot.x) < hw * 0.6:
		return Vector3(foot.x, foot.y, foot.z)   # (behind it, in line with its ramp: straight in)
	if l.z > aft - 0.3:
		return Vector3(foot.x, foot.y, aft)   # (behind its stern: across, in line with the ramp)
	if absf(l.x) < side - 0.3:
		return Vector3(sx * side, foot.y, l.z)   # (under or ahead of it: out to its side)
	return Vector3(sx * side, foot.y, aft)   # (along its side, back past the stern)


func _aboard(inn: CosmosNpcInterior) -> void:
	_crew = 2
	if cosmos:
		cosmos.citizens.erase(self)   # (no longer the town's: its field may get a new pilot once his ship's gone)
	reparent(inn, true)
	_dl = inn.to_local(global_position)
	_dl.x = clampf(_dl.x, -inn.ramp_hw + 0.4, inn.ramp_hw - 0.4)
	# (his way: in through the door at the ramp's top, along the middle of the deck - its
	# doorways all on it - to behind the pilot's seat, round its left side, beside it)
	_path = [Vector3(0, 0, inn.z_aft - 0.6)]
	if role == "pirate":
		_path.append(Vector3(0, 0, maxf(inn.z_aft - 3.0, inn.z_fore + 1.0)))
	elif _seek != null:
		pass   # (to the trespasser from the door: _on_deck)
	elif inn.pilot_pos == Vector3.INF:
		_path.append(Vector3(0, 0, inn.z_fore + 1.2))
	elif not inn.stair_w().is_empty():   # (two decks: up the stair to the bridge)
		_path.append_array(deck_path(inn, Vector3(0, inn.sill, inn.z_aft - 0.6), beside_seat(inn)))
	else:
		var sz := inn.pilot_pos.z
		var sx := -clampf(inn._hw_at(sz) - 1.15, 0.68, 0.95)   # (clear of its arms, and of the consoles along the walls)
		_path.append_array([Vector3(0, 0, sz + 0.75), Vector3(sx, 0, sz + 0.75), Vector3(sx, 0, sz)])
	if _anim_manual and _anim:   # (aboard, near you: posed every frame)
		_anim_manual = false
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


## Back aboard his own ship from its ramp's foot (a landing field's pilot, his time
## ashore up - or a warden called to it): the crew's walk (_to_ride) up its ramp, in
## at its door, along its deck to its pilot's seat - he sits; it lifts off once he's
## seated (CosmosLandingField). A warden goes to the trespasser instead (_on_deck).
func _board_own() -> void:
	if not is_instance_valid(off_ship):
		return
	_off = 6
	off_ship.call("make_interior")
	ride = off_ship
	process_priority = 4
	_crew = 1
	_dl = Vector3.INF


## Aboard a ship's insides: his walk along its deck (`_path`, its space) - each step
## turned to where it goes. False once there.
func _deck_walk(inn: CosmosNpcInterior, speed: float, clip: String, delta: float) -> bool:
	while not _path.is_empty() and Vector2(_dl.x - _path[0].x, _dl.z - _path[0].z).length() < 0.05:
		_path.pop_front()
	if _path.is_empty():
		return false
	var to: Vector3 = _path[0] - _dl
	to.y = 0.0
	var step := to.normalized() * minf(speed * delta, to.length())
	_dl += step
	_dl.y = inn.floor_y(_dl)
	if step.length() > 0.0001:
		transform = Transform3D(Basis.looking_at(step.normalized(), Vector3.UP), _dl)
	else:
		transform.origin = _dl
	_play(clip)
	return true


## A way along a ship's decks (its insides' space) from `a` to `b`: on one deck - across to its
## middle (its doorways all on it), along it, round the pilot's seat by its left side where either
## end is forward of it, to `b`; from one deck to the other - to the foot (or the top) of its stair,
## up (down) it, on from there.
static func deck_path(inn: CosmosNpcInterior, a: Vector3, b: Vector3) -> Array:
	var la := inn.level_of(a)
	var lb := inn.level_of(b)
	if la == lb or inn.stair_w().is_empty():
		return _deck_path(inn, a, b)
	var out: Array = []
	var at := a
	var k := la
	while k != lb:   # (a stair at a time: to its foot (its top), up (down) it)
		var st: Array = inn.stair_to(k + 1 if lb > k else k)
		var xs := (float(st[0]) + float(st[1])) * 0.5
		var low := Vector3(xs, float(st[4]), float(st[3]) + 0.7)
		var high := Vector3(xs, float(st[5]), float(st[2]) - 0.7)
		var from := low if lb > k else high
		var to := high if lb > k else low
		out.append_array(_deck_path(inn, at, from))
		out.append(to)
		at = to
		k += 1 if lb > k else -1
	out.append_array(_deck_path(inn, at, b))
	return out


static func _deck_path(inn: CosmosNpcInterior, a: Vector3, b: Vector3) -> Array:
	if inn.pilot_pos == Vector3.INF:
		return [Vector3(0, 0, a.z), Vector3(0, 0, b.z), Vector3(b.x, 0, b.z)]
	var front := inn.pilot_pos.z + 0.75
	var sx := beside_seat(inn).x
	var b_fore := b.z < front
	var out: Array = []
	if a.z < front - 0.2:   # (forward of the seat's back: on its left)
		out.append(Vector3(sx, 0, a.z))
		if not b_fore:
			out.append_array([Vector3(sx, 0, front), Vector3(0, 0, front)])
	elif a.z > front + 0.2:   # (aft of it: the middle)
		out.append(Vector3(0, 0, a.z))
		if b_fore:
			out.append_array([Vector3(0, 0, front), Vector3(sx, 0, front)])
	else:   # (at the crossing behind it: on the way he's going - never back and forth across it)
		out.append(Vector3(sx if b_fore else 0.0, 0, front))
	out.append_array([Vector3(sx if b_fore else 0.0, 0, b.z), Vector3(b.x, 0, b.z)])
	return out


## Beside the pilot's seat (its left side: where he steps into it from), its space.
static func beside_seat(inn: CosmosNpcInterior) -> Vector3:
	var sz := inn.pilot_pos.z
	var n: Dictionary = inn.get_meta("nose", {})
	if not n.is_empty() and n.has("eye"):   # (the bridge's seat under the glass: stepped into from behind it, its seats abreast)
		var bz := sz + 0.75
		return Vector3(inn.pilot_pos.x, inn.floor_y(Vector3(inn.pilot_pos.x, inn.pilot_pos.y, bz)), bz)
	return Vector3(-clampf(inn._deck_hw(inn.level_of(inn.pilot_pos), sz) - 1.15, 0.68, 0.95), inn.pilot_pos.y, sz)


# --- A trespasser aboard (CosmosLandingField) -------------------------------------------

## A landing field's ship's pilot finding you aboard - up from his seat, to you, facing
## you (CosmosLandingField says his warning); `hostile`: you were warned before - he
## fires on you. A town's warden (role "warden", called to the ship) the same, but takes
## your arm and walks you out, down its ramp (hold_point: you held beside him).
var _seek: Node3D = null         # (aboard: the trespasser he's going to)
var _hostile := false
var _seek_t := 0.0
var _seek_at := Vector3.INF
var _hold := Vector3.ZERO        # (escorting: where you're held - beside him, in the ship's space)
var escorting: Node3D = null     # (a warden: the one he's walking out)
var _back_after := false         # (called back while still coming down his ramp)
var _out_t := 0.0


func confront(who: Node3D, hostile := false) -> void:
	_seek = who
	if hostile and not _hostile:
		_hostile = true
		if weapon == "":
			weapon = "rifle"   # (his rifle from its holster - his model carries it)
		_fire = 0.8
	if ride == null or _crew in [0, 1, 3]:
		return   # (not aboard yet - or sitting down: he gets up once he's sat)
	match _crew:
		4:   # (up from his seat)
			_crew = 9
			_sit_t = 1.0
			var inn: CosmosNpcInterior = ride.get("interior")
			if inn and inn.pilot_seat.get("who") == self:
				inn.pilot_seat["who"] = null
		2:
			_crew = 5
			_seek_t = 0.0
		6:
			if _hostile:
				_crew = 8


## Off it, the trespasser gone (or the warden's job done): a pilot back to his seat; a warden out down its ramp.
func stand_down() -> void:
	_seek = null
	_hostile = _hostile and role == "warden"
	if ride == null or not is_instance_valid(ride):
		return
	var inn: CosmosNpcInterior = ride.get("interior")
	if inn == null or not inn.ok or _crew < 2:
		return
	if role == "warden":
		_crew = 7
		_path = _out_path(inn)
		return
	if _crew in [5, 6, 8]:
		_path = deck_path(inn, _dl, beside_seat(inn)) if inn.pilot_pos != Vector3.INF else deck_path(inn, _dl, Vector3(0, 0, inn.z_fore + 1.2))
		_crew = 2


## He's facing the trespasser, within arm's reach (or, hostile, within his rifle's).
func facing_you() -> bool:
	return _crew in [6, 8]


## A warden walking you out: his hold on you (your place, the world's - beside him).
func hold_point() -> Vector3:
	var inn: CosmosNpcInterior = ride.get("interior") if is_instance_valid(ride) else null
	if inn == null:
		return global_position
	var l := _dl + _hold
	l.y = inn.floor_y(l)
	return inn.to_global(l)


## A warden's way out of the ship with you (its space): along its deck to its door,
## down its ramp, a few steps out past its foot onto the pad.
func _out_path(inn: CosmosNpcInterior) -> Array:
	var p := deck_path(inn, _dl, Vector3(0, inn.sill, inn.z_aft - 0.6))
	var e := _ramp_ends(ride)
	p.append_array([Vector3(0, 0, inn.z_aft + 0.3), Vector3(0, 0, (e[2] as Vector3).z), Vector3(0, 0, (e[2] as Vector3).z + 3.2)])
	return p


## Aboard with a trespasser (crew 5 to him, 6 facing him - a warden takes his arm -,
## 7 out down the ramp, 8 firing on him, 9 up from the seat).
func _on_deck(inn: CosmosNpcInterior, delta: float) -> void:
	var me: Node3D = _seek if is_instance_valid(_seek) else null
	var wl := inn.to_local(me.global_position) if me else Vector3.INF
	var gun := weapon != "" and _hostile
	match _crew:
		9:   # (up from his seat: a step out of it, to its side)
			_sit_t = maxf(_sit_t - delta / 0.8, 0.0)
			var k := smoothstep(0.0, 1.0, _sit_t)
			var side := beside_seat(inn)
			_dl = side.lerp(inn.pilot_pos, k)
			_dl.y = lerpf(inn.floor_y(_dl), inn.pilot_pos.y, k)
			transform = Transform3D(Basis.looking_at(Vector3.RIGHT, Vector3.UP).slerp(Basis(), smoothstep(0.0, 1.0, minf(k * 1.6, 1.0))), _dl)
			_play("sit" if k > 0.35 else "idle")
			if _sit_t <= 0.0:
				_crew = 5 if me else 2
				_seek_t = 0.0
				if me == null:
					_path = [side]
		5:   # (to him along the deck)
			if me == null:
				stand_down()
				return
			var reach := 4.5 if _hostile else 1.15
			var flat := Vector2(wl.x - _dl.x, wl.z - _dl.z).length()
			if flat < reach:
				_crew = 8 if _hostile else 6
				_play("gun_idle" if gun else "idle")
				return
			if _path.is_empty() or _seek_t <= 0.0 or wl.distance_to(_seek_at) > 0.6:   # (his way to you worked out again only when you've moved)
				_seek_t = 1.0
				_seek_at = wl
				_path = deck_path(inn, _dl, wl)
			if not _deck_walk(inn, 2.1 if role == "warden" else 1.5, "gun_walk" if gun else "walk", delta):
				_crew = 6   # (as near as he gets)
		6, 8:   # (facing him: his warning - a warden takes hold; hostile, firing)
			if me == null:
				stand_down()
				return
			var to := Vector3(wl.x - _dl.x, 0, wl.z - _dl.z)
			if to.length() > 0.05:
				var f := transform.basis * Vector3.FORWARD
				f.y = 0.0
				transform = Transform3D(Basis.looking_at(_turn.step(f.normalized() if f.length() > 0.1 else to.normalized(), to.normalized(), Vector3.UP, delta), Vector3.UP), _dl)
			if to.length() > (6.5 if _crew == 8 else 2.2):
				_crew = 5
				return
			if _crew == 8:
				_fire -= delta
				if _fire <= 0.0 and to.length() > 0.5:
					_fire = 1.1 * _rng.randf_range(0.85, 1.25)
					var muzzle := global_position + global_basis.y * 1.35 - global_basis.z * 0.7
					var aim: Vector3 = me.global_position + me.global_basis.y * 1.1 - muzzle
					CosmosBolt.fire(cosmos, muzzle, aim, "enemy", 7.0)
					_play("fire", true)
				elif not (_clip == "fire" and _anim and _anim.is_playing()):
					_play("gun_idle")
			else:
				_play("idle")
				if role == "warden" and not _hostile:   # (his hand on your arm: out with you)
					escorting = me
					var side := 1.0 if wl.x >= _dl.x else -1.0
					_hold = Vector3(side * 0.62, 0, 0.3)
					if me.has_method("set_escort"):
						me.call("set_escort", self)
					_crew = 7
					_path = _out_path(inn)
		7:   # (out with you - or alone - down its ramp onto the pad)
			if not _deck_walk(inn, CREW_SPEED, "walk", delta):
				_release()


## A warden's job done: out of the ship if he's aboard (then in the town), back to his
## post a while (`wait` s there first).
func back_to_town(wait := 0.0) -> void:
	_seek = null
	if ride != null:
		stand_down()   # (out down its ramp first: _release)
		return
	_off = 2
	_off_hurry = false
	_off_goal = Vector3.INF
	var post: Vector3 = stops[stops.size() - 1] if not stops.is_empty() else _tl
	stops = [_tl, post] if wait > 0.0 else [post]   # (a while where he stands, watching you - then to his post)
	stay_at = stops[0]
	_stop_i = 0
	_stop_t = -1.0


## Off the ship's ramp on the pad: his hold let go - you on your feet on the ground, he
## one of the town's people again (CosmosLandingField has him say his warning, takes him away later).
func _release() -> void:
	var w: Node3D = escorting if is_instance_valid(escorting) else null
	escorting = null
	if w and w.get("escort") == self:
		w.call("set_escort", null)
		w.call("set_deck", null)
		w.set("planet", planet)
		w.set("velocity", Vector3.ZERO)
	var inn: Node = get_parent()
	var u: Vector3 = (inn as Node3D).global_basis.y if inn is Node3D else up()
	var f := -global_basis.z
	if cosmos and cosmos.get("world"):
		reparent(cosmos.world, true)
	ride = null
	_crew = 0
	_off = 2
	_seek = null
	_off_goal = Vector3.INF
	if is_instance_valid(town):
		_tl = town.to_local(global_position)
		_tl.y = 0.0
		stay_at = _tl
		stops = [_tl, stops[stops.size() - 1]] if not stops.is_empty() else [_tl]   # (a while here, then back to his post)
		_stop_i = 0
		var lf: Vector3 = town.global_basis.inverse() * (f - u * f.dot(u))
		lf.y = 0.0
		if lf.length() > 0.01:
			facing = lf.normalized()
	if cosmos and not self in cosmos.citizens:
		cosmos.citizens.append(self)
	_stop_t = -1.0
	set_meta("released", Time.get_ticks_msec() / 1000.0)


# --- His round ashore, a parcel in his hands ----------------------------------------------

var stops: Array = []            # (town-local: his stops ashore in turn - the square, a door, the colonnade, the logistics house)
var _stop_i := 0
var _stop_t := -1.0              # (s left at this stop; -1 on his way to it)
var parcel := ""                 # (a courier's: "in" - one for the logistics house; "out" - one from it, for his ship)
var _hands := ""                 # ("put_down" / "pick_up": its clip playing - _hands_done at its moment)
var _hands_t := 0.0
var _hands_done := Callable()
var _box: Node3D = null
const STOP_T := [9.0, 22.0]      # s at a stop
const LET_GO := 0.733            # (the clips' moments: as the walker's - moves.py)
const GRIP := 0.6


## A step of his round: on his way to his stop (a walk - with a parcel, its carry), there
## a while (a courier's parcel set down at the logistics house first - or one picked up),
## then the next. ZERO standing.
func _round_step(delta: float) -> Vector3:
	if _hands != "":
		_hands_step(delta)
		return Vector3.ZERO
	var mv := _ashore_step(stay_at, delta)
	if mv != Vector3.ZERO:
		_stop_t = -1.0
		_play("carry" if _box else "walk")
		return mv
	if _stop_t < 0.0:
		_stop_t = _rng.randf_range(STOP_T[0], STOP_T[1])
		_at_stop()
	_stop_t -= delta
	if _hands == "":
		_play("carry_idle" if _box else ("gun_idle" if _hostile else "idle"))
	if _stop_t <= 0.0 and stops.size() > 1:
		_stop_i = (_stop_i + 1) % stops.size()
		stay_at = stops[_stop_i]
		_stop_t = -1.0
	return Vector3.ZERO


## At a stop: a courier at the logistics house's pallet sets his parcel down on it (into
## its store - CosmosLandingField.parcel_in), and may take one for his ship.
func _at_stop() -> void:
	if not is_instance_valid(town) or role != "captain":
		return
	var drop := CosmosTown.drop_of(str(town.site.get("kind", "")))
	if Vector2(_tl.x - drop.x, _tl.z - drop.z).length() > 1.5:
		return
	var at: Vector3 = CosmosTown.PALLET if CosmosTown.layout(str(town.site.get("kind", ""))).has("logistics") else drop + Vector3(0, 0, -3)
	var to := Vector3(at.x - _tl.x, 0, at.z - _tl.z)
	if to.length() > 0.1:
		facing = to.normalized()
	if parcel == "in" and _box:
		_hands_go("put_down", func():
			set_carry(false)
			parcel = ""
			CosmosLandingField.parcel_in(town, 1, self)
			if _rng.randf() < 0.55 and CosmosCaravans.parcels(town.planet, CosmosCaravans.town_index(town)) > 0:
				_stop_t = maxf(_stop_t, 3.0)
				_next_hands = "pick_up")


var _next_hands := ""


func _hands_go(clip: String, done: Callable) -> void:
	_hands = clip
	_hands_t = 0.0
	_hands_done = done


func _hands_step(delta: float) -> void:
	_hands_t += delta
	if _hands_done.is_valid() and _hands_t >= (LET_GO if _hands == "put_down" else GRIP):
		var d := _hands_done
		_hands_done = Callable()
		d.call()
	var long := 1.4
	if _anim and _anim.has_animation(_hands):
		long = _anim.get_animation(_hands).length
	_play(_hands)
	if _hands_t >= long:
		_hands = ""
		if _next_hands == "pick_up":   # (one from the store for his ship)
			_next_hands = ""
			_hands_go("pick_up", func():
				CosmosLandingField.parcel_in(town, -1, self)
				parcel = "out"
				set_carry(true))


## A parcel in his hands (`on`) - a crate held before him, as yours is - or not.
func set_carry(on: bool) -> void:
	if on and _box == null:
		var c := MeshInstance3D.new()
		c.name = "Parcel"
		c.mesh = EmpireKit.crate_mesh(true)
		c.material_override = EmpireKit.mat("inside", str(town.site.get("empire", "minoa")) if is_instance_valid(town) else "minoa")
		c.scale = Vector3(0.33, 0.36, 0.25)
		c.position = CosmosWalker.CARRY_AT - Vector3(0, 0.88 * 0.36 * 0.5, 0)
		add_child(c)
		_box = c
	elif not on and _box:
		_box.queue_free()
		_box = null


## A blow's damage (before dmg_k): a skeleton's sword 10, a guardian's labrys 14, a demon's claws 16 - a lord's twice
## that - the Minotaur's axe 30 (his own swings: MINOTAUR.BLOWS).
func _blow() -> float:
	match role:
		"minotaur":
			return 30.0
		"guardian":
			return 14.0
		"demon":
			return 16.0 * (2.0 if scale_k > 1.5 else 1.0)
	return 10.0 * (2.0 if scale_k > 1.5 else 1.0)


## A dungeon's dead: they come for you when you're near (in its rooms), the
## skeletons with their swords, the demons hurling fire from afar and clawing
## up close.
func _dungeon_fight(delta: float) -> void:
	if not is_instance_valid(dungeon) or not dungeon.built:
		return
	_tl = dungeon.to_local(global_position)
	var me: Node3D = cosmos.walker if cosmos else null
	var to := Vector3.ZERO
	var d := INF
	if me and me.get("deck") == null and me.get("planet") == dungeon.planet and not me.get("downed"):
		to = dungeon.to_local(me.global_position) - _tl
		if absf(to.y) < 3.0:   # (in its rooms with it - not up on the ground over them)
			to.y = 0.0
			d = to.length()
	# (rooms away, behind its walls: not drawn, not animated - nor moving, it waits)
	var far := d > 36.0 * scale_k
	if yielded:   # (the Minotaur on his knees: still, as he knelt - he doesn't turn after you)
		far = false
		d = INF
	if visible == far:
		visible = not far
		if _anim:
			_anim.active = not far
	if far:
		return
	if role == "minotaur" and MINOTAUR.step(self, delta, me, to, d):   # (his own: the throne, the labrys, the leap)
		return
	var move := Vector3.ZERO
	var speed := 1.0
	var demon := role == "demon"
	var big := scale_k > 1.5 or role == "minotaur"
	_fire -= delta
	var busy := _anim != null and _clip in ["jab", "cross", "hook", "hit", "yield"] and _anim.is_playing()
	if yielded:   # (down on his knee, breathing hard - once he's knelt)
		if not busy and _anim and _anim.has_animation("yield_idle"):
			_play("yield_idle")
	elif d < (30.0 if big else 22.0):
		facing = to.normalized() if d > 0.1 else facing
		var hit_at := 1.7 * scale_k * (1.5 if role == "minotaur" else 1.0)
		var tz: Dictionary = TACT.foe_intent(self, delta, me, d)   # (slots round you, cover behind its pillars, a retreat when low)
		var tmove := Vector3.ZERO
		if not tz.is_empty() and (d > 3.0 or tz["mode"] in ["retreat", "room"]):
			var tw: Vector3 = dungeon.global_basis.inverse() * (tz["move"] as Vector3)
			tmove = Vector3(tw.x, 0.0, tw.z)
			var g = (get_meta("tac") as Dictionary).get("goal") if tz["mode"] == "melee" and has_meta("tac") else null
			if g is Vector3:   # (its slot round you in the rock or another room: straight for you - the way through)
				var gl := dungeon.to_local(g)
				var me_l := _tl + to
				if not dungeon.inside(Vector3(gl.x, 1.0, gl.z)) or Vector2i(floori(gl.x / CosmosDungeon.CELL), floori(gl.z / CosmosDungeon.CELL)) != Vector2i(floori(me_l.x / CosmosDungeon.CELL), floori(me_l.z / CosmosDungeon.CELL)):
					tmove = to
		if not tz.is_empty() and tz["mode"] in ["retreat", "room"]:
			facing = tmove.normalized() if tmove.length() > 0.01 else facing
		if d > hit_at:
			var use_t: bool = not tz.is_empty() and (d > 3.0 or tz["mode"] in ["retreat", "room"])
			move = (tmove.normalized() if tmove.length() > 0.01 else Vector3.ZERO) if use_t else facing
			if move != Vector3.ZERO and (tz.is_empty() or not tz["mode"] in ["retreat", "room"]) and dungeon.has_method("way_to"):
				var tgt := _tl + to   # (you in another room: through its doorways to you, not into the wall between)
				var wp: Vector3 = dungeon.way_to(_tl, tgt)
				if wp.distance_to(tgt) > 0.5:
					var wv := Vector3(wp.x - _tl.x, 0.0, wp.z - _tl.z)
					if wv.length() > 0.1:
						move = wv.normalized()
						facing = move
			speed = 3.9 if demon else (4.4 if role == "minotaur" else (3.6 if role == "guardian" else 3.3))
			if demon and d > 5.0 and _fire <= 0.0 and (tz.is_empty() or tz["fire"]):
				_fire = _rng.randf_range(2.2, 3.2)
				var muzzle := global_position + up() * 1.6 * scale_k + (dungeon.global_basis * facing) * 0.6 * scale_k
				var aim: Vector3 = me.global_position + me.up() * 1.0 - muzzle
				var b := CosmosBolt.fire(cosmos, muzzle, aim, "enemy", 12.0 * (2.0 if scale_k > 1.5 else 1.0) * dmg_k)
				b.tint = Color(1.0, 0.45, 0.1)
				b.spell()   # (fire, not a bullet)
				_play("cross", true)
			elif not busy:
				_play("run")
		else:
			if _fire <= 0.0:
				_fire = 1.1 if demon else (1.5 if role == "minotaur" else 1.3)
				me.hurt(_blow() * dmg_k, self)
				_play(["jab", "cross", "hook"][_rng.randi() % 3], true)
			elif not busy:
				_play("guard")
	elif not busy:
		_play("guard")
	_tl += move * speed * delta
	var gap := dungeon.global_basis.inverse() * TACT.spacing(self, 0.9 * scale_k)   # (a body apart from its packmates)
	_tl += Vector3(gap.x, 0.0, gap.z)
	if d < INF:   # (never shoved into you by the pack: a body's width off)
		var me_l := _tl - move * speed * delta - Vector3(gap.x, 0.0, gap.z) + to
		var off := Vector3(_tl.x - me_l.x, 0.0, _tl.z - me_l.z)
		if off.length() < 0.8 * scale_k:
			_tl += (off.normalized() if off.length() > 0.01 else -to.normalized()) * (0.8 * scale_k - off.length())
	_tl += dungeon.push(_tl, 0.4 * scale_k)
	_tl.y = dungeon.floor_top(_tl + Vector3(0, 0.05, 0))   # (up a step at most, like you)
	global_position = dungeon.to_global(_tl)
	var u := dungeon.global_basis.y
	var f := dungeon.global_basis * facing
	f = (f - u * f.dot(u)).normalized()
	if f.length() > 0.5:
		global_basis = Basis.looking_at(f, u)


## A cave's dead: as a dungeon's (they come for you when you're near, the
## skeletons' swords, the demons' fire and claws), on the planet's carved
## ground - its floor, kept out of its walls; out of sight, still.
func _cave_fight(delta: float) -> void:
	var me: Node3D = cosmos.walker if cosmos else null
	var u := up()
	var to := Vector3.ZERO
	var d := INF
	var far := true
	if me and me.get("deck") == null and me.get("planet") == planet and not me.get("downed"):
		to = me.global_position - global_position
		far = to.length() > 40.0 * scale_k
		var vd := to.dot(u)
		if absf(vd) < 3.5 * scale_k:   # (about its level: a passage above or below isn't the way to you)
			to -= u * vd
			d = to.length()
	if visible == far:
		visible = not far
		if _anim:
			_anim.active = not far
	if far:
		return
	var move := Vector3.ZERO
	var speed := 1.0
	var demon := role == "demon"
	_fire -= delta
	var busy := _anim != null and _clip in ["jab", "cross", "hook", "hit"] and _anim.is_playing()
	if d < (30.0 if scale_k > 1.5 else 22.0):
		facing = to.normalized() if d > 0.1 else facing
		var tz: Dictionary = TACT.foe_intent(self, delta, me, d)
		var tmove := Vector3.ZERO
		if not tz.is_empty() and (d > 3.0 or tz["mode"] in ["retreat", "room"]):
			tmove = (tz["move"] as Vector3) - u * (tz["move"] as Vector3).dot(u)
		if not tz.is_empty() and tz["mode"] in ["retreat", "room"] and tmove.length() > 0.01:
			facing = tmove.normalized()
		if d > 1.7 * scale_k:
			var use_t: bool = not tz.is_empty() and (d > 3.0 or tz["mode"] in ["retreat", "room"])
			move = (tmove.normalized() if tmove.length() > 0.01 else Vector3.ZERO) if use_t else facing
			speed = 3.9 if demon else 3.3
			if demon and d > 5.0 and _fire <= 0.0 and (tz.is_empty() or tz["fire"]):
				_fire = _rng.randf_range(2.2, 3.2)
				var muzzle := global_position + u * 1.6 * scale_k + facing * 0.6 * scale_k
				var b := CosmosBolt.fire(cosmos, muzzle, me.global_position + me.up() * 1.0 - muzzle, "enemy", 12.0 * (2.0 if scale_k > 1.5 else 1.0))
				b.tint = Color(1.0, 0.45, 0.1)
				b.spell()   # (fire, not a bullet)
				_play("cross", true)
			elif not busy:
				_play("run")
		else:
			if _fire <= 0.0:
				_fire = 1.1 if demon else 1.3
				me.hurt((16.0 if demon else 10.0) * (2.0 if scale_k > 1.5 else 1.0), self)
				_play(["jab", "cross", "hook"][_rng.randi() % 3], true)
			elif not busy:
				_play("guard")
	elif not busy:
		_play("guard")
	var sh := planet.shape
	var local := planet.to_local(global_position) + planet.dir_local(move * speed * delta)   # (planet-local: the carved ground's frame)
	var ul := local.normalized()
	var gap := planet.dir_local(TACT.spacing(self, 0.9 * scale_k))   # (a body apart from its packmates)
	local += gap - ul * gap.dot(ul)
	if d < INF:   # (never shoved into you by the pack: a body's width off)
		var off := local - planet.to_local(me.global_position)
		off -= ul * off.dot(ul)
		if off.length() < 0.8 * scale_k and off.length() > 0.01:
			local += off.normalized() * (0.8 * scale_k - off.length())
	for hgt: float in [0.55, 1.5]:   # (its walls: the knees and the head kept out of them, along the ground)
		var pt: Vector3 = local + ul * hgt * scale_k
		var mv: Vector3 = sh.push_out(pt, 0.4 * scale_k) - pt
		local += mv - ul * mv.dot(ul)
	local = local.normalized() * (planet.radius + sh.floor_below(local))
	global_position = planet.to_global(local)
	u = planet.dir_world(local.normalized())
	var f := (facing - u * facing.dot(u)).normalized()
	if f.length() > 0.5:
		facing = f
		global_basis = Basis.looking_at(f, u)


## The nearest pirate or hunting beast within `reach` m.
func _nearest_foe(reach: float) -> Node3D:
	var best: Node3D = null
	var bd := reach
	for list in [cosmos.npcs, cosmos.creatures]:
		for x in list:
			if not is_instance_valid(x) or x.get("dead") or x == self:
				continue
			if x.get("friendly") or x.get("role") == "posse":
				continue   # (an empire's bounty hunters: not the town's foes either; roads: the travellers - CosmosTraveller - aren't the town's foes; their raiders are)
			if x is CosmosCreature and (x as CosmosCreature).kind.get("temper") != "predator":
				continue
			var d: float = x.global_position.distance_to(global_position)
			if d < bd:
				bd = d
				best = x
	return best


func _play(clip: String, restart := false) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	if clip != _clip or restart:
		var jt := TACT.jitter(self)   # (each their own rhythm: no two in step - npc_tactics.jitter)
		_anim.play(clip, 0.3 * jt)   # (cross-faded about a third of a second: no jump to the new pose)
		if restart:
			_anim.seek(0.0, true)
		else:
			var a := _anim.get_animation(clip)
			if a and a.loop_mode != Animation.LOOP_NONE and a.length > 0.0:
				_anim.seek(randf() * a.length, false)   # (a loop - a walk, an idle - taken up anywhere in it, never all on one beat)
		_clip = clip
		_anim.speed_scale = (Stage3D.IDLE_RATE if clip.ends_with("idle") else 1.0) * jt   # (standing: the idle at a quarter speed - the user's call)


# --- A landing field's pilot (CosmosLandingField) ---------------------------------------

## Down his ship's ramp from inside its door into the town (`ashore`: in it already,
## where he spends his time), there a while, back to it and up the ramp (go_back) - or,
## hired, to its pilot's seat (board_ride). His walk through the town: the spots of its
## streets one after another toward where he's going (_route), round what's in the way.
var off_ship: Node3D = null      # (his ship on its pad)
var stay_at := Vector3.ZERO      # (town-local: where he spends his time ashore)
var _off := 0                    # 1 down its ramp, 2 ashore, 3 back to its ramp's foot, 4 up it, 5 aboard (gone)
var _off_path: Array = []        # (on the ramp: ship-space points; ashore: town-local spots on his way)
var _off_goal := Vector3.INF
var _off_end := Vector3.ZERO     # (where his walk ends: his goal, or the nearest the streets go to it)
var _off_hurry := false
var _stuck_t := 0.0
var _stuck_at := Vector3.ZERO


func leave_ship(s: Node3D, ashore := false) -> void:
	off_ship = s
	process_priority = 4   # (after the ships: moved with his, never a frame behind)
	_off_goal = Vector3.INF
	if ashore:   # (in the town already: where he spends his time - or as near as its streets go)
		_off = 2
		if is_instance_valid(town):
			var entry := Vector3(float(CosmosTown.layout(str(town.site.get("kind", "")))["half"]) + 3.0, 0, town.to_local(s.global_position).z)
			var way := _route(entry, stay_at)
			if not way.is_empty() and not _clear(way[way.size() - 1], stay_at):
				stay_at = way[way.size() - 1]
			_tl = stay_at
			global_position = town.to_global(stay_at)
		return
	_off = 1
	var e := _ramp_ends(s)
	_off_path = [e[1], e[2], e[3]]
	_dl = e[0]
	global_position = s.to_global(_dl)


## Back to his ship (his time ashore up - or hired: `hurry`, he runs).
func go_back(hurry := false) -> void:
	_off_hurry = _off_hurry or hurry
	if _off == 1:   # (still on its ramp coming down: off it, then straight back - round to its foot and up)
		_back_after = true
	elif _off == 2:
		_off = 3
		_off_goal = Vector3.INF


## Gone back aboard (up its ramp, in at its door).
func back_aboard() -> bool:
	return _off == 5


## His ship's ramp (ship space): [inside its door, its top, its foot, a step past it].
func _ramp_ends(s: Node3D) -> Array:
	var info: Dictionary = s.call("ramp_info") if s.has_method("ramp_info") else {}
	if info.is_empty():
		return [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var top := Vector3(0, float(info["sill"]), float(info["z"]))
	var foot: Vector3 = info["foot"]
	foot.y = -float(s.call("rest_height"))   # (on the deck it stands on)
	return [top + Vector3(0, 0, -2.2), top, foot, foot + Vector3(0, 0, 2.5)]


## The step past his ship's ramp's foot (town-local).
func _ramp_foot() -> Vector3:
	if not is_instance_valid(off_ship) or not is_instance_valid(town):
		return _tl
	var p := town.to_local(off_ship.to_global(_ramp_ends(off_ship)[3]))
	p.y = 0.0
	return p


func _walk_ramp(delta: float) -> void:
	if _anim and not visible:
		visible = true
		_anim.active = true
	var left := (CREW_RUN if _off_hurry else CREW_SPEED) * delta
	var dir := Vector3.ZERO
	while left > 0.0 and not _off_path.is_empty():
		var to: Vector3 = _off_path[0] - _dl
		if to.length() <= left:
			_dl = _off_path.pop_front()
			left -= to.length()
		else:
			dir = to.normalized()
			_dl += dir * left
			left = 0.0
	global_position = off_ship.to_global(_dl)
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() > 0.01:
		global_basis = Basis.looking_at(off_ship.global_basis * flat.normalized(), off_ship.global_basis.y)
	_play("run" if _off_hurry else "walk")
	if not _off_path.is_empty():
		return
	if role == "pirate":   # (a pirate off its ship: the planet's frame again)
		_off = 0
		off_ship = null
		process_priority = 0
		remove_meta("disembarking")
		set_meta("disembarked", true)
		return
	if _off == 1:   # (off it: one of the town's people a while)
		_off = 2
		_off_goal = Vector3.INF
		if _back_after:
			_back_after = false
			_board_own()
			return
		if is_instance_valid(town):
			var f := town.global_basis.inverse() * (off_ship.global_basis * flat)
			f.y = 0.0
			if f.length() > 0.01:
				facing = f.normalized()
	else:
		_off = 5   # (in at its door: aboard - CosmosLandingField takes him off with it)
		visible = false


## A step of his walk ashore toward `goal` (town-local): the way along the town's
## spots, then straight to it - ZERO once he's there.
func _ashore_step(goal: Vector3, delta: float) -> Vector3:
	if _off_goal == Vector3.INF or Vector2(_off_goal.x - goal.x, _off_goal.z - goal.z).length() > 0.75:   # (a new goal - not the same one a hair off: his ship's ramp foot is worked out afresh each frame from the turning world, and a way re-routed every frame walks on the spot)
		_off_goal = goal
		_off_path = _over_canals(_tl, _route(_tl, goal), goal)
		_off_end = goal
		if not _off_path.is_empty() and not _clear(_off_path[_off_path.size() - 1], goal):
			_off_end = _off_path[_off_path.size() - 1]   # (no way to it from the streets: as near as they go)
		_stuck_t = 0.0
		_stuck_at = _tl
	var at: Vector3 = _off_path[0] if not _off_path.is_empty() else _off_end
	var g := at - _tl
	g.y = 0.0
	if g.length() < (0.35 if _off_path.is_empty() else 1.2):
		if _off_path.is_empty():
			return Vector3.ZERO
		_off_path.pop_front()
		return _ashore_step(goal, delta)
	_stuck_t += delta
	if _stuck_t > 1.5:   # (held up against a wall: on to the next spot of his way - or, its last stretch, there as near as he gets)
		if Vector2(at.x - _tl.x, at.z - _tl.z).length() > Vector2(at.x - _stuck_at.x, at.z - _stuck_at.z).length() - 0.5:   # (not half a metre nearer it - sliding along a wall counts too)
			if not has_meta("rerouted"):   # (first: his way worked out afresh from here - over a canal by its bridge, round what's in the way)
				set_meta("rerouted", true)
				_off_goal = Vector3.INF
				return Vector3.ZERO
			remove_meta("rerouted")
			if not _off_path.is_empty():
				_off_path.pop_front()
			else:
				_off_end = _tl   # (no walking on the spot against it for ever: he stands where he is)
				_stuck_t = 0.0
				return Vector3.ZERO
		_stuck_t = 0.0
		_stuck_at = _tl
	var mv := g.normalized()
	facing = _turn.step(facing, mv, Vector3.UP, delta)
	return mv


## A way (`path` from `a`, then `goal`) over its town's canals: each hop that crosses one by a bridge's (or a
## crossing's) ends - the way itself, `goal` left off as it came.
func _over_canals(a: Vector3, path: Array, goal: Vector3) -> Array:
	if not is_instance_valid(town) or town.wet.is_empty():
		return path
	var out: Array = []
	var prev := a
	for p: Vector3 in path + [goal]:
		out.append_array(town.route(prev, p))
		out.append(p)
		prev = p
	out.pop_back()
	return out


## A way across the town from `a` to `b` (town-local): along its spots (its streets'),
## the shortest chain of them from the nearest to `a` to the nearest to `b` - each hop
## along a street (TownStreets' pieces) or a short one (a crossing) - then `b`.
const HOP := 26.0
const PALACE_WAY := [Vector3(0, 0, 19), Vector3(0, 0, -19), Vector3(0, 0, 8), Vector3(0, 0, -8)]   # (a city's palace: through its gateways into its court)
static var _spot_graphs := {}   # town instance id -> {cells: Vector2i -> [spot index]}


func _route(a: Vector3, b: Vector3) -> Array:
	var out: Array = []
	if not is_instance_valid(town) or town.spots.is_empty() or Vector2(b.x - a.x, b.z - a.z).length() < HOP:
		return out
	var sp: Array = town.spots + (PALACE_WAY if str(town.site.get("kind", "")) == "city" else [])
	var gk := town.get_instance_id()
	if not _spot_graphs.has(gk) or int(_spot_graphs[gk]["n"]) != sp.size():
		var cells := {}
		for i in sp.size():
			var k := Vector2i(floori(sp[i].x / HOP), floori(sp[i].z / HOP))
			if not cells.has(k):
				cells[k] = []
			cells[k].append(i)
		_spot_graphs[gk] = {"cells": cells, "n": sp.size()}
	var cells: Dictionary = _spot_graphs[gk]["cells"]
	var wet: bool = not town.wet.is_empty()
	var near := func(p: Vector3) -> int:
		var best := -1
		var bd := INF
		for i in sp.size():
			var d := Vector2(sp[i].x - p.x, sp[i].z - p.z).length_squared()
			if d < bd:
				bd = d
				best = i
		return best
	var s0: int = near.call(a)
	var s1: int = near.call(b)
	if s0 < 0 or s0 == s1:
		return out
	# (A*: the spots as nodes, a hop between any two within HOP of each other)
	var g := {s0: 0.0}
	var from := {}
	var open: Array = [s0]
	var done := {}
	var found := false
	var closest := s0   # (no way to b's: the nearest to it there is a way to)
	var cd := INF
	for guard in 4000:
		if open.is_empty():
			break
		var bi := 0
		var bf := INF
		for j in open.size():
			var n: int = open[j]
			var f: float = g[n] + Vector2(sp[n].x - sp[s1].x, sp[n].z - sp[s1].z).length()
			if f < bf:
				bf = f
				bi = j
		var cur: int = open[bi]
		open.remove_at(bi)
		if cur == s1:
			found = true
			break
		var hd := Vector2(sp[cur].x - b.x, sp[cur].z - b.z).length()
		if hd < cd:
			cd = hd
			closest = cur
		done[cur] = true
		var c := Vector2i(floori(sp[cur].x / HOP), floori(sp[cur].z / HOP))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for nb in cells.get(c + Vector2i(dx, dz), []):
					if done.has(nb):
						continue
					var hop := Vector2(sp[nb].x - sp[cur].x, sp[nb].z - sp[cur].z).length()
					if hop > HOP or (hop > 9.0 and not _on_street(sp[cur], sp[nb]) and not _clear(sp[cur], sp[nb])):
						continue
					var ng: float = g[cur] + hop
					if wet:   # (a hop over a canal's water: its cost the way over it - by its bridge - so the way crosses once, where it's cheapest, never zigzagging quay to quay)
						var wy := town.route(sp[cur], sp[nb])
						if not wy.is_empty():
							ng = g[cur] + Vector2(sp[cur].x - wy[0].x, sp[cur].z - wy[0].z).length() + (wy[0] as Vector3).distance_to(wy[1]) \
								+ Vector2(sp[nb].x - wy[1].x, sp[nb].z - wy[1].z).length()
					if not g.has(nb) or ng < float(g[nb]):
						g[nb] = ng
						from[nb] = cur
						if not nb in open:
							open.append(nb)
	if not found:
		s1 = closest
		if s1 == s0:
			return [Vector3(sp[s0].x, 0, sp[s0].z)]
	var n: int = s1
	while n != s0:
		out.push_front(Vector3(sp[n].x, 0, sp[n].z))
		n = from[n]
	out.push_front(Vector3(sp[s0].x, 0, sp[s0].z))
	# (to or from the landing field, out past the town's edge: along the street out of it, then along its edge)
	var edge: float = float(CosmosTown.layout(str(town.site.get("kind", "")))["half"]) + 3.0
	if b.x > edge - 3.0:
		var last: Vector3 = out[out.size() - 1]
		out.append_array([Vector3(edge, 0, last.z), Vector3(edge, 0, b.z)])
	if a.x > edge - 3.0:
		var first: Vector3 = out[0]
		out = [Vector3(edge, 0, a.z), Vector3(edge, 0, first.z)] + out
	return out


## Nothing of the town's in the way from `p` to `q` (town-local), at a body's height (a little to each side).
func _clear(p: Vector3, q: Vector3) -> bool:
	var d := Vector3(q.x - p.x, 0, q.z - p.z)
	var l := d.length()
	if l < 0.01:
		return true
	d /= l
	var side := Vector3(-d.z, 0, d.x) * 0.45
	for o in [Vector3.ZERO, side, -side]:
		if float(town.ray_hit(Vector3(p.x, 0.9, p.z) + o, d, l)[0]) < l:
			return false
	return true


## The way from `p` to `q` (town-local) along one of the town's streets (its middle and quarters on its paving).
func _on_street(p: Vector3, q: Vector3) -> bool:
	for k in [0.25, 0.5, 0.75]:
		var m := Vector2(lerpf(p.x, q.x, k), lerpf(p.z, q.z, k))
		var on := false
		for st in town.streets:
			if (st["r"] as Rect2).grow(1.5).has_point(m):
				on = true
				break
		if not on:
			return false
	return true
