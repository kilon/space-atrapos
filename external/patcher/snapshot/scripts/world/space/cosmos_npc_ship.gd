class_name CosmosNpcShip
extends Node3D
## Another ship in the 3D game's space (stage 4): a procedural hull
## (CosmosHull) of its kind - a trader plying between the system's stations
## and planets (on its own Hyperion drive between them: a streak across the
## sky), a patrol of the system's empire circling a station, or a pirate who
## comes for you: closing in, circling, firing its lasers (CosmosBolt, space
## speed) when its nose is on you. Shields soak hits and come back; the hull
## doesn't. At none it blows up (CosmosBoom). Each flies a design of the one
## catalogue (ShipDesigns - the ships you can buy too): its hull exactly as
## yours of that design would be, its numbers that design's (setup).

const TURN := 1.1               # rad/s
const TURN_ACC := 0.9           # rad/s a second: how fast its turn builds and dies away
const EASY_TURN := 0.42         # rad/s, rad/s a second: ...going about its business, not fighting - slow and wide
const EASY_ACC := 0.22
const ROLL := 0.32              # rad/s: how fast it rolls level again (ship_nav.gd up_of)
const CRUISE := 9000.0          # m/s: its own Hyperion drive's most (with you aboard: RIDE_CRUISE)
const RIDE_CRUISE := 30000.0
const SQUARE_AT := 700.0        # m (and four of its reach): from here in it comes square with its pad, before it's over it
const Nav := preload("res://scripts/world/space/ship_nav.gd")
const LASER_EVERY := 0.55
const LASER_DAMAGE := 9.0

var kind := "trader"
var hull_kind := "trader"      # (its build: CosmosHull.SIZE's kinds - the target view says it)
var cosmos: Node
var faction := ""
var shield := 60.0
var max_shield := 60.0
var hull := 80.0
var max_hull := 80.0
var dead := false
var velocity := Vector3.ZERO
var speed_max := 160.0
var reach := 12.0
var dest: Node3D = null          # a trader's next stop
var home: Node3D = null          # a patrol's station
var hostile := false
var label := ""
var _cruise := false
var _fire := 1.0
var _since_hit := 99.0
var _rng := RandomNumberGenerator.new()
var _orbit := 1.0
var _breakoff := 0.0             # (s left of breaking away from an attack run)
var _glows: Array = []
## Docking (traders): the station's pad it was given, and how far along:
## 1 flying over it, 2 setting down, 3 sitting on it, 4 lifting off.
var pad := {}
var rec_id := ""                 # a trader's: its record in the economy (Galaxy.traders) - its route, its people (People)
var _pad_phase := 0
var _pad_t := 0.0
var _pad_stay := 60.0          # (s on the pad: down its lift, unloading, back up)
var _down := 0.0               # (m its lift is down)
## Its landing gear and the stern's door and boarding ramp - its design's moving parts (ShipKit; posed by
## ShipRig): the legs out on the pad (its wings folded up), the ramp down in the port. What the walkers
## bump and walk is noted the first time it lands (_make_gear): each leg's foot, the ramp's hinge.
var _gear: Array = []            # [null, null, the foot's marker (its scale.x: the pad's width), the leg's length]
var _ramp: Node3D = null         # (a marker at the door's sill, on the hinge)
var _ramp_len := 4.0
var _ramp_ang := 0.3
var _gear_k := 0.0               # (0 stowed - 1 down)
var _ramp_k := 0.0               # (0 shut - 1 down to the deck)
var _gear_shown := Vector2(-1, -1)
var _hold: Node3D = null         # (its hull's holder: what banks, what ShipRig poses)
var _bank := 0.0                 # (rad: leaning into its turn)
var interior: CosmosNpcInterior   # (its insides, walkable - made when you come near it in port)
## Hired (a town's local pilot - CosmosSandbox.hire_ride): its flight as a dictionary -
## state (arrive, wait, climb, out, transfer, in, descend, landed, leave), the planet and
## field it set out from (planet-local, as transforms), where it's going, its clock.
var hire := {}
var traffic: Object = null      # (a town's landing pad's ship: CosmosLandingField flies it - its round's schedule)

static var _glow_mats := {}


## `design`: the ship class it flies (ShipDesigns - the one catalogue, yours and theirs; its meta "design_id"): its hull
## (ShipDesigns.hull_of - exactly as yours would be of that design) and its numbers (Shipyard.stats). "" - one fitting its
## kind and empire picked (design_for; `hull_as` the build asked for: a field's shuttle, a local pilot's small trader).
func setup(k: String, c: Node, seed: int, empire: String, hull_as := "", design := "") -> void:
	kind = k
	set_meta("copy_seed", seed)   # (which of its design's variants it is - EmpireHulls.place)
	add_to_group("cam_solid")   # (the camera stops short of its parts)
	set_meta("cam_reach", 80.0)
	cosmos = c
	_rng.seed = seed
	faction = empire
	hostile = k == "pirate" or (k == "invader" and Galaxy.is_hostile_to_player(empire))
	if design == "" or not ShipDesigns.types().has(design):
		design = design_for(k, empire, _rng, hull_as)
	set_meta("design_id", design)
	var whose := empire if k != "pirate" else "pirates"
	var nozzles: Array = []
	if design != "":
		var h := ShipDesigns.hull_of(design)
		hull_kind = str(h["kind"])
		nozzles = CosmosHull.place_of(self, h, int(get_meta("copy_seed", -1)))
		reach = float(h["reach"])
		_rate(design)
	else:   # (no design of that build anywhere - a pirate's hauler: the kind's own hull, its old numbers)
		hull_kind = hull_as if hull_as != "" else {"patrol": "patrol", "invader": "patrol", "pirate": "pirate"}.get(k, "trader")
		nozzles = CosmosHull.build(self, _rng, hull_kind, whose)
		reach = CosmosHull.size_of(hull_kind, whose) * 11.0
		_rate_kind(k)
	match k:
		"trader":
			label = "%s %s" % [Galaxy.EMPIRES.get(empire, {}).get("short", "Independent"), "hauler" if hull_kind == "hauler" else "trader"]
		"patrol":
			label = "%s patrol" % Galaxy.EMPIRES.get(empire, {}).get("short", "System")
		"pirate":
			label = "Pirate raider"
		"invader":   # (an invasion fleet's warship, at the station it besieges: CosmosLaw)
			label = "%s warship" % Galaxy.EMPIRES.get(empire, {}).get("short", "Enemy")
	shield = max_shield
	hull = max_hull
	name = label.replace(" ", "_")
	if not _glow_mats.has(whose):   # (its engines' light: the empire's lamps')
		var gm := ShaderMaterial.new()
		gm.shader = preload("res://shaders/world/glow.gdshader")
		gm.set_shader_parameter("tint", (EmpireKit.look(whose)["lamp"] as Color).lerp(Color(0.8, 0.9, 1.0), 0.25))
		gm.set_shader_parameter("intensity", 1.6)
		_glow_mats[whose] = gm
	_hold = get_node_or_null("Hull")
	_make_glows(nozzles, whose)
	_orbit = 1.0 if _rng.randf() < 0.5 else -1.0


## A glow in each engine's nozzle and its plume (with the hull: they bank with it) - `nozzles` where the hull put them.
func _make_glows(nozzles: Array, whose: String) -> void:
	var engines: Array = EmpireHulls.engines_of(self)
	for i in nozzles.size():   # (a glow in each nozzle - with the hull: it banks with it)
		var g := MeshInstance3D.new()
		g.mesh = _glow_quad()
		g.material_override = _glow_mats[whose]
		g.position = nozzles[i]
		g.scale = Vector3.ONE * (float(engines[i][3]) * 3.4 if i < engines.size() else reach * 0.3)
		g.set_meta("size", g.scale.x)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(_hold if _hold else self).add_child(g)
		_glows.append(g)
		# (its plume: a cone of light astern of the nozzle, as long as it's pushing hard - seen from near only;
		# not in a browser: the plume's shader takes an instance parameter, and its renderer has few to give)
		if LodDriver._compat():
			continue
		var er: float = float(engines[i][3]) if i < engines.size() else reach * 0.08
		var pl := MeshInstance3D.new()
		pl.mesh = _plume_cone()
		pl.material_override = _plume_mat(whose)
		pl.position = nozzles[i] + Vector3(0, 0, er * 0.4)
		pl.scale = Vector3(er * 0.8, er * 0.8, er * 5.0)
		pl.set_meta("len", er * 5.0)
		pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pl.visibility_range_end = reach * 45.0
		pl.visible = false
		(_hold if _hold else self).add_child(pl)
		_plumes.append(pl)


## Its hull made again from the designs' code as it is now (live code: hull_watch.gd marks the ships flying - "rehull" -
## when the designs change): only while it flies - its legs and ramp up, no insides made - and once its design's new
## hull is in (else asked again next frame). True when done.
func rehull() -> bool:
	var design := design_id()
	if design == "" or _gear_k > 0.0 or _ramp_k > 0.0 or interior != null or not hire.is_empty():
		return design == ""
	var h := ShipDesigns.hull_of(design)
	if not CosmosHull.ready_of(h):
		return false
	var old := get_node_or_null("Hull")
	if old:
		remove_child(old)
		old.queue_free()
	for g: Array in _gear:
		if g[2] is Node and is_instance_valid(g[2]):
			(g[2] as Node).queue_free()
	_gear.clear()
	if _ramp:
		_ramp.queue_free()
		_ramp = null
	_glows.clear()
	_plumes.clear()
	for m in ["cargo_k", "cargo_to", "cargo_chk"]:
		remove_meta(m)
	_gear_shown = Vector2(-1, -1)
	_rest_h = -1.0
	_thrust_shown = -1.0
	_bank = 0.0
	var nozzles := CosmosHull.place_of(self, h, int(get_meta("copy_seed", -1)))
	reach = float(h["reach"])
	_hold = get_node_or_null("Hull")
	_make_glows(nozzles, faction if kind != "pirate" else "pirates")
	return true


## Its manoeuvring thrusters (ship_thrusters.gd): fired by how it moves - lifting off a pad, settling onto one, sliding
## into line, turning; and its hull made again when the designs' code changed.
func _thrusters(delta: float) -> void:
	if has_meta("rehull") and rehull():
		remove_meta("rehull")
	if _gear_k >= 1.0:   # (standing on its legs: they went dark as it settled - looked at 10 times a second, for a lift-off)
		delta = (load("res://scripts/core/pace.gd") as GDScript).due(self, delta, 10.0, &"_rcs_pace")
		if delta <= 0.0:
			return
	load("res://scripts/world/models/ship_thrusters.gd").drive(self, delta)



## The 3D game's measure of a design's numbers (Shipyard.stats), yours (CosmosShip.apply_upgrades): CosmosShip's
## MAX_HULL, MAX_SHIELD and MAX_SPEED stand for these - the Atrapos's hull, shields and speed.
const SIM_REF := Vector3(100.0, 100.0, 420.0)
## Theirs against yours: the same scale, then their hull and shields cut to these shares - a raider of the commonest
## designs about as tough as they always were (a few of your volleys), a frigate or a big hauler much tougher.
const NPC_HULL_K := 0.25
const NPC_SHIELD_K := 0.3
## The Minoans' own Atrapos (MinoanShip's hull): flown by their patrols and escorts now and then, as by you.
const ATRAPOS := "traced_minoa_atrapos"
## What each kind of ship flies: hull classes (one drawn, then a design of it), or a civil role ("trader").
const FLIES := {
	"patrol": ["fighter", "fighter", "interceptor", "gunship", "frigate"],   # (ShipDesigns.warship's mix)
	"invader": ["fighter", "fighter", "interceptor", "gunship", "frigate"],
	"pirate": ["fighter", "fighter", "fighter", "interceptor", "interceptor", "gunship"],   # (raiders: light, a gunship now and then)
	"trader": ["trader"],
}


## The design it flies (its meta "design_id"; "" none).
func design_id() -> String:
	return str(get_meta("design_id", ""))


## Its hull, shields and speed from its design's numbers (Shipyard.stats), scaled into 3D as yours are.
func _rate(design: String) -> void:
	if not ShipDesigns.types().has(design):
		return   # (no design at all: as it was made)
	var st := Shipyard.stats(design)
	max_hull = roundf(float(st["hull"]) * CosmosShip.MAX_HULL / SIM_REF.x * NPC_HULL_K)
	max_shield = roundf(float(st["shields"]) * CosmosShip.MAX_SHIELD / SIM_REF.y * NPC_SHIELD_K)
	speed_max = roundf(float(st["speed"]) * CosmosShip.MAX_SPEED / SIM_REF.z)


## (No design) Its numbers by its kind, as they were before ships flew designs.
func _rate_kind(k: String) -> void:
	var v: Array = {"trader": [80.0, 160.0 * CosmosHull.SIZE.get(hull_kind, 1.0) * 0.5, 80.0 if hull_kind == "hauler" else 120.0],
		"patrol": [120.0, 140.0, 200.0], "pirate": [50.0, 90.0, 210.0], "invader": [140.0, 190.0, 220.0]}.get(k, [60.0, 80.0, 160.0])
	max_shield = v[0]
	max_hull = v[1]
	speed_max = v[2]


## A design for a ship of kind `k` ("trader", "patrol", "pirate", "invader") of `empire` ("pirates": a raider's),
## drawn with `rng` (the same seed, the same ship): its own empire's designs, else the independents' ("" none at all).
## `hull_as`: the build asked for (CosmosHull's kinds) - a design built so (_of_hull): "shuttle" a field's big pad's (a
## courier), "fighter" its small pad's (an interceptor), "trader" a local pilot's (a small trader).
static func design_for(k: String, empire: String, rng: RandomNumberGenerator, hull_as := "") -> String:
	var emp := "pirates" if k == "pirate" else empire
	if hull_as != "":
		return _of_hull(emp, hull_as, rng)
	var keys: Array = FLIES.get(k, FLIES["patrol"])
	if emp == "minoa" and k in ["patrol", "invader"] and ShipDesigns.types().has(ATRAPOS) and rng.randf() < 0.3:
		return ATRAPOS   # (the Minoans' own light fighter - yours too)
	return _pick(emp, [keys[rng.randi() % keys.size()]], rng, Callable(), keys)


## One of `emp`'s designs (else the independents') built as CosmosHull's kind `hk` (ShipDesigns.hull_of) - those of
## its very size first, even an independent's (a field's pad fits it), its own empire's next, civil ones before
## warships; never MinoanShip's (no rooms fitted in it). "" none.
static func _of_hull(emp: String, hk: String, rng: RandomNumberGenerator) -> String:
	var want := CosmosHull.size_of(hk, emp) * 11.0
	var best: Array = []
	var top := -1
	for id in ShipDesigns.ids():
		var t: Dictionary = ShipDesigns.types()[id]
		var o := ShipDesigns.owner_of(id)
		if t.get("unique", false) or t.get("capital", false) or not (o == emp or o == "independent"):
			continue
		var h := ShipDesigns.hull_of(id)
		if str(h["kind"]) != hk or h["minoan"]:
			continue
		var score := (4 if absf(float(h["reach"]) - want) < 0.5 else 0) + (2 if o == emp else 0) + (1 if str(t.get("role", "")) != "" else 0)
		if score > top:
			best = []
			top = score
		if score == top:
			best.append(id)
	return str(best[rng.randi() % best.size()]) if not best.is_empty() else ""


## One of `emp`'s designs of a class or civil role in `keys` (never a capital, never a one-off; `ok` further
## narrowing them), else the independents' (not if `own_only`) - else (none of either) one of `wider`'s. "" none.
static func _pick(emp: String, keys: Array, rng: RandomNumberGenerator, ok := Callable(), wider: Array = [], own_only := false) -> String:
	var own: Array = []
	var any: Array = []
	for id in ShipDesigns.ids():
		var t: Dictionary = ShipDesigns.types()[id]
		if t.get("unique", false) or t.get("capital", false) or not (str(t.get("class", "")) in keys or str(t.get("role", "")) in keys):
			continue
		if ok.is_valid() and not ok.call(id):
			continue
		var o := ShipDesigns.owner_of(id)
		if o == emp:
			own.append(id)
		elif o == "independent" and not own_only:
			any.append(id)
	var from: Array = own if not own.is_empty() else any
	if from.is_empty():
		return _pick(emp, wider, rng, ok) if not wider.is_empty() and wider != keys else ""
	return str(from[rng.randi() % from.size()])


static var _plume_mats := {}
var _plumes: Array = []


## A plume's cone (one for every engine: its mouth a circle of radius 1 at z 0, its point at z 1; UV.y along it).
static func _plume_cone() -> ArrayMesh:
	var fx: GDScript = load("res://scripts/world/fx/fx_ec.gd")   # (ECurve: a cone cage - a ring of 8 on arcs, its tip a tiny ring, grid-capped)
	return fx.call("shared", "plume_cone", func() -> ArrayMesh: return fx.call("cone_rec", 8).call("mesh", ["uv"]))


static func _plume_mat(whose: String) -> ShaderMaterial:
	if not _plume_mats.has(whose):
		var pm := ShaderMaterial.new()
		pm.shader = preload("res://shaders/world/engine.gdshader")
		pm.set_shader_parameter("glow", false)
		pm.set_shader_parameter("tint", (EmpireKit.look(whose)["lamp"] as Color).lerp(Color(0.5, 0.8, 1.0), 0.5))
		_plume_mats[whose] = pm
	return _plume_mats[whose]


static func _glow_quad() -> Mesh:
	return (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("card", Vector2.ONE)   # (one for every engine: sized by its node; a level-0 quad object)


func up() -> Vector3:
	return global_basis.y


func hurt(dmg: float, _from: Vector3) -> void:
	if dead:
		return
	_since_hit = 0.0
	var s := minf(shield, dmg)
	shield -= s
	hull -= dmg - s
	if not hostile and cosmos:
		hostile = true   # (fired on: it fights back, or flees - traders run)
	if hull <= 0.0:
		dead = true
		if cosmos:
			cosmos.ship_destroyed(self)
		CosmosBoom.at(cosmos, global_position, reach)
		queue_free()


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if dead or cosmos == null:
		return
	_cargo_step(delta)
	_since_hit += delta
	if _since_hit > 4.0:
		shield = minf(max_shield, shield + 10.0 * delta)
	if hull > 0.0 and hull < max_hull:
		hull = minf(max_hull, hull + CosmosShip.HULL_REGEN * delta)   # (every ship's hull mends slowly)
	_thrusters(delta)
	if _gear_k > 0.0:
		ShipRig.turn(_hold, delta)   # (landed: its radar turning)
		_lean(0.0, delta)
	if not hire.is_empty():
		_hire_fly(delta)
		return
	if traffic != null:
		traffic.call("fly", self, delta)
		return
	if pad.is_empty() and (_gear_k > 0.0 or _ramp_k > 0.0):
		_gear_step(0.0, 0.0, delta)   # (off the pad: the ramp up, the legs in)
	if not pad.is_empty() and _pad_fly(delta):
		return
	var player: Node3D = cosmos.ship
	var want := -global_basis.z
	var spd := speed_max * 0.6
	if hostile and kind != "trader" and player and cosmos.walker == null and player.state == "fly" \
			and (kind != "invader" or global_position.distance_to(player.global_position) < 3000.0):   # (an invader keeps to its siege: you only when you come near)
		var to: Vector3 = player.global_position - global_position
		var d := to.length()
		# Attack runs: in at you firing, break away close (never stuck on you), come round again.
		var side := to.cross(global_basis.y).normalized() * _orbit
		if _breakoff > 0.0:
			_breakoff -= delta
			want = (-to / d + side * 0.5 + global_basis.y * 0.3).normalized()
			spd = speed_max * 1.3
		elif d < 220.0:
			_breakoff = _rng.randf_range(2.0, 3.8)
			_orbit = -_orbit
			want = (side - to / d).normalized()
			spd = speed_max * 1.3
		elif d > 900.0:
			want = to / d
			spd = speed_max * (4.0 if d > 4000.0 else 1.0)   # (closing in fast from afar)
		else:
			want = (to / d + side * 0.25).normalized()
			spd = speed_max
		_fire -= delta
		if _fire <= 0.0 and d < 1600.0 and (-global_basis.z).angle_to(to) < 0.18:
			_fire = LASER_EVERY * _rng.randf_range(0.8, 1.4)
			var lead: Vector3 = player.global_position + player.velocity * (d / CosmosBolt.SPACE_SPEED)
			var spread := 0.006
			var aim := (lead - global_position).normalized() + Vector3(_rng.randfn(0, spread), _rng.randfn(0, spread), _rng.randfn(0, spread))
			CosmosBolt.fire(cosmos, global_position - global_basis.z * reach * 0.6, aim, "enemy", LASER_DAMAGE, true)
	elif kind == "invader" and home and is_instance_valid(home):
		# The siege: round the station it besieges, in close to fire on it.
		var st := home as CosmosStation
		var to := st.global_position - global_position
		var d := to.length()
		var r := st.reach + 450.0
		var side := to.cross(st.global_basis.y).normalized() * _orbit
		want = (to / d * clampf((d - r) / 350.0, -1.0, 1.0) + side).normalized()
		spd = speed_max * (0.75 if d < r + 1500.0 else (4.0 if d > r + 6000.0 else 1.4))
		_fire -= delta
		if _fire <= 0.0 and d < r + 1600.0 and cosmos.law:
			_fire = _rng.randf_range(0.9, 1.8)
			var aim: Vector3 = cosmos.law.station_point(st)
			var p := st.to_global(aim)
			var b := CosmosBolt.fire(cosmos, global_position, (p - global_position).normalized(), "invader", LASER_DAMAGE, true)
			b.set_meta("st", st)
			b.set_meta("aim", aim)
			b.life = global_position.distance_to(p) / CosmosBolt.SPACE_SPEED + 0.5
	elif kind == "trader" and dest is Node3D and is_instance_valid(dest) and dest.has_meta("jump_to") and not hostile:
		var to := dest.global_position - global_position
		want = to.normalized()
		spd = clampf(to.length() * 0.25, speed_max, _cruise_most())
		if to.length() < 260.0:
			cosmos.trader_jumped(self)   # (at its exit: its hyperdrive's flash - on its way in the next system)
			return
	elif kind == "trader" and dest:
		var to := dest.global_position - global_position
		var d: float = to.length() - cosmos.radius_of(dest) - 400.0
		want = to.normalized()
		if hostile and player:
			want = (global_position - player.global_position).normalized()   # (fired on: it runs)
			spd = speed_max * 1.6
		elif dest is CosmosStation and pad.is_empty() and to.length() < (dest as CosmosStation).reach + 3000.0:
			var p: Dictionary = (dest as CosmosStation).free_pad(reach * 1.7, global_position)
			if not p.is_empty():
				p["owner"] = self
				pad = p
				_pad_phase = 1
			spd = speed_max
		elif dest is CosmosPlanet and cosmos.riding() == self and to.length() - (dest as CosmosPlanet).radius < HIRE_ARC + 600.0:
			cosmos.ride_lands(self)   # (a world, you aboard: down on its town's field to let you off - never gone with you)
			return
		elif dest is CosmosPlanet and rec_id != "" and cosmos.riding() != self \
				and (load("res://scripts/world/life/port_traffic.gd") as GDScript).call("steer", self, delta):
			return   # (bound for a city's field on it: over the city, then the field's to fly down - port_traffic.gd)
		elif d > 6000.0:
			spd = clampf(d * 0.25, speed_max, _cruise_most())   # (its own Hyperion drive)
		elif d < 200.0 and rec_id == "":
			cosmos.trader_arrived(self)
			return
		else:
			spd = speed_max
	elif home:
		var to := home.global_position - global_position
		var d := to.length()
		var r: float = cosmos.radius_of(home) + 900.0
		var side := to.cross(Vector3.UP).normalized()
		want = (to.normalized() * clampf((d - r) / 400.0, -1.0, 1.0) + side * 0.8).normalized()
		spd = speed_max * 0.5
	_turn_and_fly(want, spd, delta)
	cosmos.bump_npc(self)


## Flies its pad's approach: over it, down onto it, a while there, off it.
## True when it moved itself (sitting, setting down, lifting off).
func _pad_fly(delta: float) -> bool:
	var st := dest as CosmosStation
	if hostile or st == null or not is_instance_valid(st):
		_leave_pad()
		return false
	var xf := st.pad_transform(pad)
	var u := xf.basis.y
	var rest := xf.origin + u * rest_height()
	match _pad_phase:
		1:   # (to a point over the pad - a megaship's bay: to its opening's mouth first)
			var above := rest + u * (250.0 + reach * 2.0)
			var at_gate := true
			if pad.has("gate"):
				above = st.approach(global_position, pad)   # (round a palace first, never through it)
				at_gate = above.distance_to(st.to_global(pad["gate"])) < 1.0
			var to := above - global_position
			_gear_step(0.0, 0.0, delta)
			if at_gate and to.length() < 25.0:
				_pad_phase = 5 if pad.has("gate") else 2
			var near := SQUARE_AT + reach * 4.0
			if not pad.has("gate") and to.length() < near:
				# (the last stretch: turning square with the pad as it glides in over it - level long before it sets down)
				_glide(Cosmos._level(Cosmos.pad_nose(xf), u), to.normalized() * clampf(to.length() * 0.22, 6.0, speed_max), delta)
			else:
				_turn_and_fly(to.normalized(), clampf(to.length() * 0.3, 20.0, speed_max * 1.5), delta, to.length())
			return true
		5:   # (a megaship's bay: in through its opening, to over the pad)
			var over: Vector3 = st.to_global(pad["inside"])
			var to := over - global_position
			_gear_step(0.0, 0.0, delta)
			if to.length() < 12.0:
				_pad_phase = 2
			_turn_and_fly(to.normalized(), clampf(to.length() * 0.3, 8.0, 70.0), delta)
			return true
		2:   # (level with the pad, down onto it)
			_lean(0.0, delta)
			var level: Basis = Cosmos._level(Cosmos.pad_nose(xf), u)   # (square on the pad: nose to its top)
			_square(level, delta)
			var h := (global_position - rest).dot(u)
			_gear_step(1.0 if h < 150.0 else 0.0, 0.0, delta)   # (the legs out for the touchdown)
			var side := (rest - global_position) - u * (rest - global_position).dot(u)
			velocity = side * 0.8 - u * (clampf(h * 0.35, 2.0, 40.0) if h > 0.5 else 0.0)
			global_position += velocity * delta
			if h < 0.5 and global_basis.get_rotation_quaternion().angle_to(level.get_rotation_quaternion()) < 0.12:
				global_position = rest
				global_basis = level
				velocity = Vector3.ZERO
				_pad_phase = 3
				_pad_t = 0.0
				_pad_stay = _rng.randf_range(40.0, 90.0) if not has_meta("hired") else 180.0   # (a hired ride: time for you to walk off)
				if rec_id != "":   # (there: its cargo sold, a while in port - its people ashore)
					Galaxy.arrive_live(rec_id)
					var r: Dictionary = Galaxy.traders.get(rec_id, {})
					r["wait"] = _rng.randf_range(80.0, 160.0)
					r["pad"] = int(pad.get("id", 0))
					_pad_stay = float(r["wait"]) + Cosmos.LIFT_TIME + Cosmos.HATCH_TIME
			_engines_glow(0.6)
			return true
		3:   # (down the lift into the port's hall, shutters shut over it; unloading; back up)
			_pad_t += delta
			var lt := Cosmos.LIFT_TIME
			var ht := Cosmos.HATCH_TIME
			var up_at := _pad_stay - lt - ht   # (when the shutters start opening)
			var loading: bool = has_meta("loading") and bool(get_meta("loading"))
			set_meta("loading", false)   # (set again each frame while it works)
			if loading and _pad_t > up_at - 3.0:
				_pad_stay += _pad_t - (up_at - 3.0)   # (the port's loader still at its hold (hangar_loader.gd): it stays till it's done)
				up_at = _pad_stay - lt - ht
			var depth := Cosmos.lift_of(pad) * smoothstep(0.0, 1.0, _pad_t / lt)
			var hatch := clampf((_pad_t - lt * 0.6) / ht, 0.0, 1.0)
			if _pad_t > up_at:
				hatch = 1.0 - clampf((_pad_t - up_at) / ht, 0.0, 1.0)
				depth = Cosmos.lift_of(pad) * (1.0 - smoothstep(0.0, 1.0, (_pad_t - up_at - ht * 0.9) / lt))
			st.lower_pad(pad, depth)
			st.set_hatch(pad, hatch)
			_down = depth
			# (the ramp down once it's in the port - its people out, theirs in - and up before it rises)
			_gear_step(1.0, 1.0 if _pad_t > lt and _pad_t < up_at - 2.5 else 0.0, delta)
			global_position = rest - u * depth
			_engines_glow(0.0)
			if rec_id != "":   # (its time left in port - its people go back aboard before it)
				Galaxy.traders.get(rec_id, {})["wait"] = maxf(0.0, _pad_stay - _pad_t)
			if _pad_t >= _pad_stay:
				st.lower_pad(pad, 0.0)
				st.set_hatch(pad, 0.0)
				_down = 0.0
				_pad_phase = 4
				_pad_t = 0.0
				if rec_id != "":   # (its next run planned: where it goes from here)
					Galaxy.depart_live(rec_id)
					Galaxy.traders.get(rec_id, {}).erase("pad")
			return true
		4:   # (straight up, then on to its next stop - out of a megaship's bay: up to its way in, then out through it)
			_pad_t += delta
			var gone := _pad_t > 8.0
			if pad.has("gate"):
				gone = false
				if (global_position - rest).dot(u) < float(pad["clear"]):
					velocity = u * minf(4.0 + _pad_t * 6.0, 30.0)
					global_position += velocity * delta
				else:
					var to: Vector3 = st.to_global(pad.get("gate_out", pad["gate"])) - global_position   # (a palace's: out by its exit lane)
					gone = to.length() < 60.0 or _pad_t > 120.0
					if not gone:
						_turn_and_fly(to.normalized(), clampf(to.length() * 0.4, 20.0, speed_max), delta)
			else:
				velocity = u * minf(5.0 + _pad_t * 8.0, 60.0)
				global_position += velocity * delta
			_gear_step(0.0 if _pad_t > 2.0 else 1.0, 0.0, delta)
			_engines_glow(0.6)
			if gone:
				_leave_pad()
				if rec_id == "" and cosmos.riding() == self:
					dest = cosmos.ride_next(self, st)   # (you're still aboard: somewhere it can set you down)
				else:
					dest = cosmos.leg_end(rec_id) if rec_id != "" else cosmos.trader_next(st)
				if dest == null:
					cosmos.trader_arrived(self)
			return true
	return false


## Already down on `p` of station `st` (a docked trader when you come into the
## system): on its lift in the port, its time in port left as its record says.
func park(st: CosmosStation, p: Dictionary) -> void:
	dest = st
	pad = p
	p["owner"] = self
	var r: Dictionary = Galaxy.traders.get(rec_id, {})
	r["pad"] = int(p.get("id", 0))
	var xf := st.pad_transform(p)
	global_transform = Transform3D(Cosmos._level(Cosmos.pad_nose(xf), xf.basis.y), xf.origin + xf.basis.y * (rest_height() - Cosmos.lift_of(p)))
	_pad_phase = 3
	_pad_t = Cosmos.LIFT_TIME + Cosmos.HATCH_TIME
	_pad_stay = _pad_t + maxf(float(r.get("wait", 60.0)), 30.0) + Cosmos.LIFT_TIME + Cosmos.HATCH_TIME
	st.lower_pad(p, Cosmos.lift_of(p))
	st.set_hatch(p, 1.0)
	_down = Cosmos.lift_of(p)
	_make_gear()
	_gear_k = 1.0
	_ramp_k = 1.0
	_gear_show()


func _leave_pad() -> void:
	if not pad.is_empty() and pad.get("owner") == self:
		pad["owner"] = null
		if _down > 0.0 and dest is CosmosStation and is_instance_valid(dest):   # (off the lift halfway: back up, shutters open)
			(dest as CosmosStation).lower_pad(pad, 0.0)
			(dest as CosmosStation).set_hatch(pad, 0.0)
	_down = 0.0
	pad = {}
	_pad_phase = 0


## Its engines' light by their thrust `k` (0 off .. 1 full): the glows in its nozzles swell with it.
func _engines_glow(k: float) -> void:
	_thrust = move_toward(_thrust, k, 0.03)
	if absf(_thrust - _thrust_shown) < 0.02 and (_thrust > 0.0) == (_thrust_shown > 0.0):
		return   # (as it is: nothing set)
	_thrust_shown = _thrust
	var th: Vector3 = (load("res://scripts/world/life/more_clips.gd") as GDScript).call("thrust", "fx_thrust", _thrust)   # (the engine glow clip saved in the Animation editor: size, brightness, length; ONE - today's)
	var lit := th.y != 1.0 or has_meta("mc_lit")
	if lit:
		set_meta("mc_lit", th.y != 1.0)
	for g in _glows:
		if is_instance_valid(g):   # (its hull rebuilt: the old glows gone)
			var n := g as Node3D
			n.visible = _thrust > 0.05
			if n.visible:
				n.scale = Vector3.ONE * float(n.get_meta("size", 1.0)) * (0.55 + 0.6 * _thrust) * th.x
				if lit and DisplayServer.get_name() != "headless":
					(n as GeometryInstance3D).set_instance_shader_parameter("level", 0.5 * th.y)   # (the glow shader's own default level: 0.5)
	for p in _plumes:
		if is_instance_valid(p):
			var n := p as Node3D
			n.visible = _thrust > 0.25
			if n.visible:
				n.scale.z = float(n.get_meta("len", 1.0)) * (0.2 + 1.3 * _thrust) * th.z


var _thrust := 0.0
var _thrust_shown := -1.0


## Its hull leaning `want` rad into a turn (0: level again) - not with anyone aboard (its rooms don't lean).
func _lean(want: float, delta: float) -> void:
	if _hold == null:
		return
	if interior != null and cosmos != null and cosmos.walker != null and cosmos.walker.get("deck") == interior:
		want = 0.0
	if absf(_bank - want) < 0.0005:
		return
	_bank = lerpf(_bank, want, minf(1.0, delta * 2.5))
	if absf(_bank) < 0.0005 and want == 0.0:
		_bank = 0.0
	_hold.rotation.z = _bank


func _exit_tree() -> void:
	_leave_pad()


func _cruise_most() -> float:
	return RIDE_CRUISE if cosmos.riding() == self else CRUISE


## Turned towards standing as `b`, slowly - its rate building up and dying away.
func _square(b: Basis, delta: float) -> void:
	var q := global_basis.get_rotation_quaternion()
	var to := b.get_rotation_quaternion()
	var ang := q.angle_to(to)
	var w := move_toward(float(get_meta("turn_w", 0.0)), minf(EASY_TURN, ang * 0.9 + 0.02), EASY_ACC * delta)
	set_meta("turn_w", w)
	if ang > 0.0005:
		global_basis = Basis(q.slerp(to, minf(1.0, w * delta / ang))).orthonormalized()


## Gliding at `vel` on its thrusters while it turns to stand as `b`.
func _glide(b: Basis, vel: Vector3, delta: float) -> void:
	_lean(0.0, delta)
	_square(b, delta)
	velocity = velocity.lerp(vel, 1.0 - exp(-delta * 1.2))
	_engines_glow(0.5)
	global_position += velocity * delta


## Rolled slowly level with where it is (its turns alone left it at any roll: ships came to a station upside down).
func _roll_level(delta: float) -> void:
	var up_w := Nav.up_of(self, cosmos)
	var f := -global_basis.z
	var flat := up_w - f * up_w.dot(f)
	var want := 0.0
	if flat.length() > 0.2:   # (flying straight up or down: no level to roll to)
		want = global_basis.y.signed_angle_to(flat.normalized(), f)
	var w := move_toward(float(get_meta("roll_w", 0.0)), clampf(want * 0.8, -ROLL, ROLL), 0.25 * delta)
	set_meta("roll_w", w)
	if absf(w) > 0.0001:
		global_basis = (Basis(f, w * delta) * global_basis).orthonormalized()


func _turn_and_fly(want: Vector3, spd: float, delta: float, goal_d := INF) -> void:
	var easy := not hostile and kind != "invader"
	var by := Nav.way(self, cosmos, want, spd, goal_d)   # (round what's in the way)
	want = by[0]
	spd = by[1]
	# Turn toward `want`, fly along the nose - leaning into the turn, its engines brighter the harder it pushes.
	var f := -global_basis.z
	var ang := f.angle_to(want)
	var lean := 0.0
	if ang > 0.001:
		var axis := f.cross(want)
		if axis.length() < 0.001:
			axis = global_basis.y
		axis = axis.normalized()
		# (its turn eased: the rate grows into a turn and dies away as the nose comes round - TURN_ACC, and slower the
		# nearer it's lined up - never a snap from still to full turn; meta, not a variable: live code)
		var w := move_toward(float(get_meta("turn_w", 0.0)), minf(EASY_TURN if easy else TURN * 0.75, ang * (0.9 if easy else 1.4)), (EASY_ACC if easy else TURN_ACC) * delta)
		set_meta("turn_w", w)
		var step := minf(ang, w * delta)
		lean = clampf(axis.dot(global_basis.y) * step / maxf(delta, 0.001) / TURN, -1.0, 1.0) * 0.6   # (its yaw rate: up to ~35 degrees of bank)
		global_basis = (Basis(axis, step) * global_basis).orthonormalized()
	else:
		set_meta("turn_w", 0.0)
	if easy:
		_roll_level(delta)
		spd *= lerpf(1.0, 0.2, smoothstep(0.15, 1.2, ang))   # (easing off into a turn: a curve flown, not a pivot at full speed)
	_lean(lean, delta)
	var before := velocity.length()
	velocity = velocity.move_toward(-global_basis.z * spd, maxf(maxf(spd, 80.0), before) * (0.55 if easy else 1.2) * delta)
	_engines_glow(clampf(0.45 + (velocity.length() - before) / maxf(delta, 0.001) / 120.0 + spd / maxf(speed_max, 1.0) * 0.3, 0.3, 1.3))
	global_position += velocity * delta


## How high its middle sits over a pad's deck, landed: on its legs (its design's - ShipKit's `lay.ground`).
var _rest_h := -1.0


func rest_height() -> float:
	if _rest_h < 0.0:
		var lay := ShipRig.layout(self)
		_rest_h = -float(lay["ground"]) if lay.has("ground") else -_hull_box().position.y + clampf(reach * 0.04, 1.2, 4.0)
	return _rest_h


## The hull's bounds in the ship's own space (as it flies: not the engines' glows, not the gear).
func _hull_box() -> AABB:
	var rig := ShipRig.of(self)
	if rig.has("box"):
		return rig["box"]
	return AABB(Vector3(-reach * 0.3, -reach * 0.15, -reach), Vector3(reach * 0.6, reach * 0.3, reach * 2.0))


## The stern's doorway and its ramp (its design's: ShipKit.ramp) - {z, sill, hw, h, len, ang, foot, stair}
## in the ship's space; {} a hull without one.
func ramp_info() -> Dictionary:
	return ShipRig.layout(self).get("door", {})


## What the walkers meet of its gear, noted (the first time it lands): each leg's foot (a marker - bumped
## into), the ramp's hinge at the door's sill. The parts themselves are its design's, posed by ShipRig.
func _make_gear() -> void:
	if not _gear.is_empty():
		return
	var lay := ShipRig.layout(self)
	for l: Array in lay.get("legs", []):
		var foot := Node3D.new()
		foot.position = l[0]
		foot.scale = Vector3.ONE * float(l[1]) * 2.0
		add_child(foot)
		_gear.append([null, null, foot, rest_height()])
	var door: Dictionary = lay.get("door", {})
	if door.is_empty():
		return
	_ramp_len = door["len"]
	_ramp_ang = door["ang"]
	_ramp = Node3D.new()
	_ramp.name = "RampHinge"
	_ramp.position = Vector3(0, door["sill"], door["z"])
	add_child(_ramp)


## The gear toward `g` (legs) and `rmp` (ramp): 0 stowed, 1 down - a few seconds each way.
func _gear_step(g: float, rmp: float, delta: float) -> void:
	if (g > 0.0 or rmp > 0.0) and _gear.is_empty():
		_make_gear()
	if _gear.is_empty():
		return
	_gear_k = move_toward(_gear_k, g, delta * 0.4)
	_ramp_k = move_toward(_ramp_k, rmp, delta * 0.4)
	_gear_show()


func _gear_show() -> void:
	var now := Vector2(_gear_k, _ramp_k)
	if now == _gear_shown:
		return   # (nothing moved: nothing set)
	_gear_shown = now
	ShipRig.pose(_hold, _gear_k, _ramp_k)


## Its insides, walkable (made on a worker the first time you come near it in port).
# --- Its cargo hatch (a big ship's: CargoHatch - its leaf a child of its hull's holder, its state in metas) -----------

## Its cargo hatch's points (ship space): {at, out, w, h, lip, inside} - {} none (a small ship).
func cargo_door() -> Dictionary:
	var h: Dictionary = ShipRig.layout(self).get("hatch", {})
	if h.is_empty():
		return {}
	var hx := float(h["x"]) - 1.4
	if interior and interior.ok:
		hx = interior._hw_at((float(h["z0"]) + float(h["z1"])) * 0.5) + 0.12
	return load("res://scripts/world/models/cargo_hatch.gd").door_of(h, hx)


func set_cargo_open(open: bool) -> void:
	set_meta("cargo_to", 1.0 if open else 0.0)


func cargo_open_k() -> float:
	return float(get_meta("cargo_k", 0.0))


func _cargo_step(delta: float) -> void:
	if has_meta("cargo_chk") and Time.get_ticks_msec() < int(get_meta("cargo_chk")) \
			and is_equal_approx(float(get_meta("cargo_to", 0.0)), float(get_meta("cargo_k", 0.0))):
		return   # (settled: CargoHatch.idle - not even its layout looked up)
	var h: Dictionary = ShipRig.layout(self).get("hatch", {})
	if h.is_empty():
		return
	var holder: Node3D = _hold if _hold else self
	load("res://scripts/world/models/cargo_hatch.gd").step(self, holder, h, faction, delta)   # (its leaves out of sight far off: their own)


func make_interior() -> CosmosNpcInterior:
	if interior == null and _ramp != null:
		interior = CosmosNpcInterior.new()
		add_child(interior)
		interior.setup(self, faction)
	return interior


## The doorway through its hull (ship space) while its ramp's down and its insides are in -
## open to walk through, look through, shoot through (CosmosHullGrid's cut); else none.
func door_box() -> AABB:
	if interior == null or not interior.ok or _ramp_k < 0.5:
		return AABB()
	return interior.door


## Its time in port nearly out: its ramp about to close (anyone aboard walked off first).
func leaving_soon() -> bool:
	return _pad_phase != 3 or _pad_t > _pad_stay - Cosmos.LIFT_TIME - Cosmos.HATCH_TIME - 6.0


# --- Hired: a local pilot's ride -----------------------------------------------------------

const HIRE_ALT := 1400.0        # m: how high it comes in from and climbs to over a field
const HIRE_ARC := 4000.0        # m over the ground: round the planet to the side facing where it's going
const HIRE_WAIT := 240.0        # s it waits on the field for you
const PILOT_WAIT := 60.0        # s with you aboard it waits for its pilot to be seated, at most (a stuck pilot never strands the ride)


## Down to the field `field` (planet-local transform: its basis level, x along the
## field, origin on its deck) of `pl`, its ramp down for you; then (aboard) to `to`:
## {"pl": planet, "field": transform} (another world's town) or {"station": node}.
func hire_ride(pl: CosmosPlanet, field: Transform3D, to: Dictionary) -> void:
	_make_gear()
	hire = {"state": "arrive", "t": 0.0, "pl": pl, "field": field, "to": to}
	var wf := pl.global_transform * field   # (the field in the world's frame now: its world turns)
	global_transform = Transform3D(wf.basis, wf.origin + wf.basis.y * HIRE_ALT + wf.basis.z * 600.0)


func hire_state() -> String:
	return str(hire.get("state", ""))


## Down on a field with its ramp down (to walk on or off).
func hire_open() -> bool:
	return hire_state() in ["wait", "landed"] and _ramp_k > 0.99


func _rest_xf(pl: CosmosPlanet, field: Transform3D) -> Transform3D:
	var wf := pl.global_transform * field
	return Transform3D(wf.basis, wf.origin + wf.basis.y * rest_height())


func _hire_fly(delta: float) -> void:
	_lean(0.0, delta)
	hire["t"] = float(hire["t"]) + delta
	var t: float = hire["t"]
	var st := hire_state()
	var aboard: bool = cosmos != null and cosmos.riding() == self
	var pl: CosmosPlanet = hire["pl"]
	var field: Transform3D = hire["field"]
	if not is_instance_valid(pl):
		hire = {}
		queue_free()
		return
	var to: Dictionary = hire["to"]
	match st:
		"arrive", "descend":   # (down onto the field, legs out near the ground)
			var k := smoothstep(0.0, 1.0, minf(t / 12.0, 1.0))
			var rest := _rest_xf(pl, field)
			var from := rest.origin + rest.basis.y * HIRE_ALT + rest.basis.z * 600.0
			var bs := rest.basis
			if st == "descend":   # (in from its flight: turned to the field's way gently, not at once)
				bs = global_basis.orthonormalized().slerp(rest.basis.orthonormalized(), maxf(1.0 - exp(-delta * HIRE_TURN * 1.5), pow(k, 4.0)))
			global_transform = Transform3D(bs, from.lerp(rest.origin, k))
			_gear_step(1.0 if k > 0.7 else 0.0, 0.0, delta)
			_engines_glow(0.6)
			if k >= 1.0:
				hire["state"] = "wait" if st == "arrive" else "landed"
				hire["t"] = 0.0
		"wait":   # (on the field, its ramp down: waiting for you - and its pilot, walking over to it)
			global_transform = _rest_xf(pl, field)
			_gear_step(1.0, 1.0, delta)
			_engines_glow(0.0)
			var pilot: Variant = hire_pilot()
			if pilot and _ramp_k > 0.99 and pilot.ride != self:
				make_interior()
				pilot.board_ride(self)
			if aboard and interior and interior.ok and interior.to_local(cosmos.walker.global_position).z < interior.z_aft - 1.5:
				hire["aboard_t"] = float(hire.get("aboard_t", 0.0)) + delta
				var ready: bool = pilot == null or pilot.seated() or float(hire["aboard_t"]) > PILOT_WAIT + float(hire.get("pilot_walk", 0.0))   # (a pilot hired in the town: his walk back to it besides)
				if float(hire["aboard_t"]) > 2.5 and ready:   # (you're in, clear of the ramp, its pilot in his seat: off)
					if pilot:
						pilot.drop_ride()   # (if he never made it aboard: back to his town)
					hire["state"] = "climb"
					hire["t"] = 0.0
			elif t > HIRE_WAIT and not aboard:
				if pilot:
					pilot.drop_ride()
				hire["state"] = "leave"
				hire["t"] = 0.0
		"climb":   # (the ramp up, straight up off the field)
			_gear_step(0.0, 0.0, delta)
			var k := smoothstep(0.0, 1.0, clampf((t - 2.5) / 9.0, 0.0, 1.0))
			var rest := _rest_xf(pl, field)
			global_transform = Transform3D(rest.basis, rest.origin + rest.basis.y * HIRE_ALT * k)
			_engines_glow(0.6)
			if k >= 1.0:
				hire["state"] = "out"
				hire["t"] = 0.0
		"out", "in":   # (round the planet, over its ground, to face the way it's going / from it)
			var here: CosmosPlanet = pl if st == "out" else to["pl"]
			var fu: Vector3 = here.global_basis * (field if st == "out" else to["field"] as Transform3D).basis.y
			var aim := _hire_aim()
			var dir := (aim - here.global_position).normalized() if st == "out" else (_hire_from() - here.global_position).normalized()
			var k := smoothstep(0.0, 1.0, minf(t / 9.0, 1.0))
			var a: Vector3 = fu.slerp(dir, k) if st == "out" else dir.slerp(fu, k)
			var r: float = here.radius + lerpf(HIRE_ALT, HIRE_ARC, 1.0 - absf(k * 2.0 - 1.0)) if st == "out" else here.radius + lerpf(HIRE_ARC, HIRE_ALT, k)
			var p := here.global_position + a.normalized() * r
			_face(p - global_position, a, delta)
			global_position = p
			_engines_glow(0.6)
			if k >= 1.0:
				hire["state"] = "transfer" if st == "out" else "descend"
				hire["t"] = 0.0
				if st == "out":
					hire["from"] = global_position - pl.global_position
					hire["dur"] = clampf(global_position.distance_to(_hire_aim()) / 12000.0, 6.0, 40.0)
				else:
					hire["pl"] = to["pl"]
					hire["field"] = to["field"]
		"transfer":   # (across the system on its drive: a smooth run from its world to the other)
			var dur: float = hire["dur"]
			var k := smoothstep(0.0, 1.0, minf(t / dur, 1.0))
			var a: Vector3 = pl.global_position + (hire["from"] as Vector3)
			var p: Vector3 = Nav.clear_of(cosmos, a.lerp(_hire_aim(), k), [pl, to.get("pl")])   # (round what's between, never through it)
			_face(p - global_position, global_basis.y, delta)
			global_position = p
			_engines_glow(0.8)
			if k >= 1.0:
				if to.has("exit") or to.has("gate"):   # (another system: its hyperdrive's jump - you aboard, with it; else gone in its flash)
					hire["state"] = "jumped"
					if cosmos and cosmos.riding() == self:
						cosmos.ride_jump(self, str(to["sys"]))
					else:
						if cosmos:
							cosmos._hyperdrive().npc_flash(global_position, -global_basis.z, reach)
						cosmos.npc_ships.erase(self)
						queue_free()
				elif to.has("station"):   # (a station: its pads and its port, as any trader's)
					set_meta("home", pl)   # (stay aboard and it takes you back to its pilot's town)
					hire = {}
					dest = to["station"]
					set_meta("hired", true)
				else:
					hire["state"] = "in"
					hire["t"] = 0.0
		"landed":   # (there: its ramp down until you've walked off, then away)
			global_transform = _rest_xf(pl, field)
			_gear_step(1.0, 1.0, delta)
			_engines_glow(0.0)
			if aboard:
				hire["t"] = 0.0
			elif t > 12.0:
				hire["state"] = "leave"
				hire["t"] = 0.0
		"leave":   # (up and gone)
			_gear_step(0.0, 0.0, delta)
			var rest := _rest_xf(pl, field)
			var k := clampf((t - 2.5) / 10.0, 0.0, 1.0)
			global_transform = Transform3D(rest.basis, rest.origin + rest.basis.y * HIRE_ALT * 2.5 * k * k)
			_engines_glow(0.6)
			if k >= 1.0 and not aboard:
				if cosmos:
					cosmos.npc_ships.erase(self)
				queue_free()


## Its pilot (CosmosNpc, the town's local pilot who was hired - or, gone with his
## town's people while you were away, the one at its field now), or null.
func hire_pilot() -> Variant:
	var p: Variant = hire.get("pilot")
	if is_instance_valid(p) and not p.is_queued_for_deletion():
		return p
	hire.erase("pilot")
	var t: Variant = hire.get("town")
	if hire_state() != "wait" or not is_instance_valid(t) or cosmos == null:
		return null
	for x in cosmos.citizens:
		if is_instance_valid(x) and x.town == t and x.role == "pilot" and x.ride == null:
			hire["pilot"] = x
			return x
	return null


## Where its run across the system ends: over the far side of the other world (or off the station).
func _hire_aim() -> Vector3:
	var to: Dictionary = hire["to"]
	var from := _hire_from()
	if to.has("exit") or to.has("gate"):   # (where it jumps out)
		var g: Node3D = to.get("exit", to.get("gate"))
		return g.global_position if is_instance_valid(g) else from
	if to.has("station"):
		var st: Node3D = to["station"]
		var r: float = cosmos.radius_of(st) + 2500.0 if cosmos else 3000.0
		return st.global_position + (from - st.global_position).normalized() * r
	var dp: CosmosPlanet = to["pl"]
	return dp.global_position + (from - dp.global_position).normalized() * (dp.radius + HIRE_ARC)


func _hire_from() -> Vector3:
	var pl: CosmosPlanet = hire["pl"]
	if not is_instance_valid(pl) or pl == (hire["to"] as Dictionary).get("pl"):
		return global_position   # (come in from space, not from another world: from where it is)
	return pl.global_position


const HIRE_TURN := 0.9   # (1/s: how fast a hired ride turns to its course - eased, the same at any frame rate)


func _face(go: Vector3, up_: Vector3, delta := 1.0 / 60.0) -> void:
	if go.length() < 0.01:
		return
	var f := go.normalized()
	var u := (up_ - f * up_.dot(f)).normalized()
	if u.length() < 0.5:
		u = global_basis.y
	global_basis = global_basis.slerp(Basis.looking_at(f, u), 1.0 - exp(-delta * HIRE_TURN)).orthonormalized()
