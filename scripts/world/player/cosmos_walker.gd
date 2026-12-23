class_name CosmosWalker
extends Node3D
## You on foot in the 3D game (Cosmos, stage 2): the automaton's actual model
## (art/player_3d - its cel shaders and animations: idle, walk, run, leap)
## walking a planet's procedural ground. "Down" is the planet's middle: the
## walker stands along the local up, the ground under it is the planet's
## height field (PlanetShape - the same one the terrain patches are built
## from), seas are waded (shallows) or swum (head above water), an ice sheet
## walked on. W A S D move relative to the camera, Shift runs, Space jumps;
## it turns to face where it goes. Boulders and the landed ship are solid.
## The jet thrusters in the soles of its boots: Space held after a jump fires them -
## a climb while their charge lasts (refilled on the ground), the arms out, the legs
## straight down, a flame from under each foot. Upgraded (Leg Servos: Jet thrusters, five levels) they
## burns longer and harder - and at the top for as long as you like: out of
## the air into space, hovering when Space is let go, F / Ctrl to come down,
## W A S D faster the higher you are (Shift: faster still) - to another world,
## whose gravity then takes you.

const WALK := 3.4               # m/s
const RUN := 8.0
const STRIDE_UP := 12.0         # s: forward held on the ground, the walk building up to a run in this long
var stride_t := 0.0             # s forward's been held on the ground (STRIDE_UP)
const ROAD_PACE := 1.35         # on a road or a town's street (CosmosRoads.on_way): walking, running and the stride's build-up this much quicker
const ROAD_EASE := 2.5          # (the pace eased on and off it: a second or so)
var road_k := 1.0               # the pace now (1 off the roads, ROAD_PACE on one)
var _on_road := false
var _road_t := 0.0
const ACCEL := 22.0
const AIR_ACCEL := 6.0
const JUMP := 5.6               # m/s up
const GRAVITY := 11.0
const TURN := 10.0              # how fast it turns to face its way
var _turn := SmoothTurn.new(8.0, 7.5, 14.0)
var _still_t := 0.0   # (how long it's been all but still: standing only after a moment)
var _aim_turn := SmoothTurn.new(14.0, 12.0, 24.0)
const SWIM_DEPTH := 1.25        # deeper water than this: swimming, head above it
const BODY_R := 0.45
const CLIPS := {"idle": "idle", "walk": "walk", "run": "run", "air": "fall", "jump": "jump", "jet": "jet", "down": "ko",
	"gun_idle": "gun_idle", "gun_walk": "gun_walk", "gun_run": "gun_run", "sit": "sit", "stool": "stool",
	"carry": "carry", "carry_idle": "carry_idle", "put_down": "put_down", "pick_up": "pick_up",
	"swim": "swim", "swim_idle": "swim_idle", "dive": "dive", "dive_idle": "dive_idle", "climb": "climb", "climb_side": "climb_side", "slide": "slide",
	"crouch_idle": "crouch_still", "crouch_walk": "crouch_walk", "gun_crouch_idle": "gun_crouch_still", "gun_crouch_walk": "gun_crouch_walk",
	"prone": "prone", "prone_crawl": "prone_crawl"}
## Stances (C: crouch, X: lying flat - again: up; Space: up): slower, no running - and far harder for enemies to make
## out (NpcTactics.STANCE_SEEN), lower behind cover. Lying flat the rifle's put away. The meta "stance": stand / crouch / prone.
const CROUCH_SPEED := 1.6       # m/s crouched
const PRONE_SPEED := 0.65       # m/s crawling
## Climbing: Space against a wall (a building's, a boulder's, what you've built,
## a dug pit's) takes hold of it - W / S up and down it, A / D along it, Space
## again jumps off; over its top you pull yourself up onto it. Ground too
## steep to walk (a cliff, a canyon's wall: steeper than STEEP) you climb up,
## facing it - and slide down on your feet, facing down it, faster as you go.
const CLIMB := 1.2              # m/s up or down (the "climb" clip's stride a second - moves.py CLIMB_STRIDE)
const CRAWL := "res://scripts/world/player/climb_crawl.gd"   # (climbing: the crawl over a surface)
const CLIMB_PROBE := "res://scripts/world/player/climb_probe.gd"
const CLIMB_SIDE := CLIMB * 0.6 # m/s along a wall (the "climb_side" clip's - moves.py CLIMB_SIDE_STRIDE)
const STEEP := 1.1              # the ground's rise a metre (~48 degrees): steeper is climbed
const WALL_HOLD := 0.2          # s without touching the wall: let go (or over the top)
const SLIDE := 7.5              # m/s along the ground: the fastest down a steep slope on your feet
const SLIDE_ACCEL := 9.0
const DIVE_SPEED := 3.2         # m/s under water (Shift: faster)
## Swimming builds up as the walk does: forward held, a gentle stroke to a fast crawl over
## SWIM_UP s (kept while it's held; stopped, back to the gentle one) - at the surface and under.
const SWIM_SLOW := 1.3          # m/s at the surface, as you start
const SWIM_FAST := 3.4          # ...after SWIM_UP s (Shift: at once)
const DIVE_SLOW := 1.4          # m/s under water, as you start
const SWIM_UP := 11.0
var swim_t := 0.0               # s forward's been held swimming
const DIVE_RISE := 2.6          # m/s up (Space) or down (F / Ctrl)
const DIVE_DRIFT := 0.3         # m/s: a slow drift up when you neither rise nor sink
## A package carried in both hands: its middle between them (as the port's cargo hands' crates).
const CARRY_AT := Vector3(0, 1.06, -0.33)
const PUT_DOWN_LET_GO := 0.733  # s into "put_down" the hands let go (moves.py: frame 22)
const PICK_UP_GRIP := 0.6       # s into "pick_up" the hands take hold
## The jet thrusters by their level (0: as it comes): [charge (s of burn), thrust (m/s2), its top climb (m/s)].
const JET := [[0.7, 17.0, 6.0], [1.6, 20.0, 9.0], [3.2, 24.0, 14.0], [6.5, 30.0, 22.0], [14.0, 38.0, 40.0], [INF, 46.0, 60.0]]
const JET_DELAY := 0.22          # s after the jump before holding Space fires it
const SPACE_TOP := 2600.0        # m/s: the top level's speed across, far out (W A S D; Shift x2)
const MAX_HP := 100.0
const REGEN := 6.0              # health a second, 5 s after the last hit
## The energy shield (as a ship's): it takes an attack's damage before health - a hit's
## shimmer on a bubble round you, a crackle when it gives out - and comes back
## SHIELD_REGEN a second, SHIELD_DELAY s after the last hit. Falls go through it.
const MAX_SHIELD := 60.0
const SHIELD_REGEN := 15.0
const SHIELD_DELAY := 3.0
const FIRE_EVERY := 0.17        # s between bolts, the trigger held
const BOLT_DAMAGE := 18.0

var planet: CosmosPlanet
var weightless := false         # (off a deck's floors, far from any world: no gravity - floating)
var deck: Node3D = null         # (a hangar's or a ship's inside - CosmosHangar / CosmosShipInterior: its floor instead of a planet's ground)
var _dl := Vector3.ZERO         # (where on the deck: kept in its own space - a moving ship carries you)
var cosmos: Node
var velocity := Vector3.ZERO    # world
var on_ground := false
var swimming := false
var diving := false              # (under the sea: F / Ctrl down, Space up - swimming in three dimensions)
var control := true
var facing := Vector3.FORWARD   # world, along the ground
var drive := {}                 # (tests: {move: Vector2 (x right, y forward), run, jump})
var heading := Vector3.FORWARD  # the camera's way along the ground (CosmosCam keeps it)
var hp := MAX_HP
var shield := MAX_SHIELD
var max_shield := MAX_SHIELD
var downed := false
var trigger := false            # (the fire button held: Cosmos sets it)
var _scan_was := false          # (the fire button held last frame, the scanner in hand)
var reach := 0.6
var _cool := 0.0
var _gun_t := 0.0               # (the rifle out for a while after firing)
## The rifle: "slung" - put away (the state's old name kept): folded at the right hip and shrunk out of sight,
## "drawing" it (grown back at the hip, it unfolds as it comes up), "carry" in hand, "aiming" (shooting),
## "holstering" it (folding as it goes down to the hip - then it shrinks away).
var gun_state := "slung"
var arms: ArmsLayer = null
var _shot_t := 9.0              # (since the last shot)
var _aim_flat := Vector3.ZERO   # (to where the shots go, along the ground)
const DRAW_SPEED := 2.2         # (the draw and the holster twice as brisk as they were - 2026-12-16, the user's call: ~0.5 s, the rifle unfolding piece by piece)
const GUN_KEEP := 60.0          # (s the rifle stays out after the last shot - the user's call, 2026-12-16; then holstered)
const GUN_POP := 0.16           # (s: the rifle shrinking to nothing once it's folded at the hip, growing back as it's drawn - no box on the hip, 2026-12-06)
var _since_hit := 99.0
var _anim: AnimationPlayer
var _clip := ""
var _model: Node3D
var jet_level := 0
var jet_fuel := 0.7              # s of burn left
var jetting := false
var _flying := false             # (the top level's thrusters on: flying, hovering)
var _air_t := 0.0                # (s since it left the ground)
var _jet_t := 0.0                # (the level re-read now and then)
var _plumes: Array = []          # (the soles' thrusters: [holder, flame] a foot)
var climbing := false            # (holding on to a wall)
var _wall := Vector3.ZERO        # (its face's way out, along the ground - walker_bumps: note_wall)
var _wall_t := 9.0               # (s since it last held you out)
var _jump_was := false           # (Space last frame: a press grabs or lets go, holding it doesn't)
var _steep := Vector3.ZERO       # (the ground's rise a metre, uphill, where it's too steep to walk; else zero)
var sliding := false             # (down a steep slope on your feet)


func _ready() -> void:
	name = "Walker"
	process_priority = 5   # (after the ships have moved this frame - on a deck it's put where its ship is now, not a frame behind; before the camera, 10)
	_make_model()
	_ready_rest()


## Its body (art/player_3d: merged with its gear - CosmosModels), its clips, the arms over the legs, the boots' thrusters.
func _make_model() -> void:
	if Stage3D.has_model("player"):
		_model = Stage3D._scene("player").instantiate()
		_model.rotation.y = PI       # (the model faces +z; the walker's forward is -z)
		add_child(_model)
		CosmosModels.apply(_model, "player", [], ["gear:rifle"] if _rifle_hidden() else [])   # (two draws: its parts merged, colours in the vertices; the rifle left out when another weapon's in hand)
		_anim = _model.find_child("AnimationPlayer", true, false)
		if _anim:
			Stage3D.loop_clips(_anim, "player", ["idle", "walk", "run", "gun_idle", "gun_walk", "gun_run"])   # (every clip model.json marks a loop - swim, dive, carry too - a whole cycle long: no jump at the seam)
			var sks := _model.find_children("*", "Skeleton3D", true, false)
			if not sks.is_empty() and _anim.has_animation("draw"):
				arms = ArmsLayer.new()   # (the upper body over the legs: drawing, holstering and aiming the rifle)
				arms.name = "Arms"
				arms.setup(_anim)
				arms.set_meta("gun_scale", 0.0)   # (put away: out of sight from the start)
				(sks[0] as Skeleton3D).add_child(arms)
		_dress()
		_thrusters_on()
	else:
		var cap := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.4
		cm.height = 1.9
		cap.mesh = cm
		cap.position.y = 0.95
		add_child(cap)
	_play("idle")


func _ready_rest() -> void:
	_read_jet()
	jet_fuel = float(JET[jet_level][0]) if jet_level < JET.size() - 1 else 1.0
	lamp = SpotLight3D.new()   # (the lamp on the shoulder: down in dug ground, at night - lamp_step)
	lamp.name = "Lamp"
	lamp.light_color = Color(1.0, 0.93, 0.82)
	lamp.light_energy = 0.0
	lamp.spot_range = 32.0
	lamp.spot_angle = 38.0
	lamp.spot_attenuation = 0.9
	lamp.shadow_enabled = false
	lamp.visible = false
	add_child(lamp)


## The lamp: on (faded in) down in dug ground - a pit, a tunnel, under the
## ground as it was - or where the sun's down; it shines where the camera looks.
var lamp: SpotLight3D
var lamp_on := false
var _lamp_t := 0.0
const LAMP_ENERGY := 2.6


func _lamp_step(delta: float) -> void:
	_lamp_t -= delta
	if _lamp_t <= 0.0:
		_lamp_t = 0.3   # (looked at a few times a second)
		lamp_on = false
		set_meta("lamp_k", 1.0)
		if planet and deck == null and not (cosmos and cosmos.get("dungeon") != null):   # (in a dungeon: its torches, the light that goes with you indoors)
			var local := planet.to_local(global_position)   # (planet-local: its own frame - it turns)
			var u := local.normalized()
			if planet.shape.carved_near(local) and planet.shape.height(u) - (local.length() - planet.radius) > 1.2:
				lamp_on = true   # (down in what's been dug)
			elif u.dot(planet.sun_local) < -0.05:
				lamp_on = true   # (night)
			elif planet.shape.sea == 1 and planet.radius - local.length() > 12.0:
				lamp_on = true   # (deep under the sea: brighter, by what the water takes of every light as deep as it is)
				set_meta("lamp_k", minf(exp(0.036 * (planet.radius - local.length())), 5.0))
	var want := LAMP_ENERGY * float(get_meta("lamp_k", 1.0)) if lamp_on else 0.0
	lamp.light_energy = move_toward(lamp.light_energy, want, delta * LAMP_ENERGY * 2.5)
	lamp.visible = lamp.light_energy > 0.01
	if lamp.visible:
		var cam := get_viewport().get_camera_3d()
		var fwd: Vector3 = -cam.global_basis.z if cam else facing
		var u := up()
		lamp.global_transform = Transform3D(Basis.looking_at(fwd, u if absf(fwd.dot(u)) < 0.98 else facing), global_position + u * 1.55 + facing.cross(u) * 0.2)


func up() -> Vector3:
	if deck:
		return deck.global_basis.y
	if planet == null or not is_instance_valid(planet):
		return global_basis.y   # (out in space, no world near: up as you stand)
	return (global_position - planet.global_position).normalized()


## The ground's height (metres above the radius) under `local` - and the
## level to stand on there (the sea's surface less the swim depth, an ice
## sheet's top).
## Onto `d` (a deck) at its point `local`, or off it (null).
func set_deck(d: Node3D) -> void:
	if d != null and d.get_parent() is CosmosShip and d == d.get_parent().get("interior") and not bool(d.get("built")):
		(d.get_parent() as CosmosShip).parts_in(true)   # (aboard before its rooms were in: made now)
	deck = d
	if d:
		_dl = d.to_local(global_position)


func floor_at(local: Vector3) -> float:
	if deck:
		return 0.0
	var dgf: float = cosmos.dungeon_floor(planet, local) if cosmos and cosmos.get("dungeon") != null else -INF
	var h := dgf if dgf > -INF else (planet.shape.floor_below(local) if planet.shape.carved_near(local) else planet.shape.height(local.normalized()))   # (in a dungeon: its floor; dug: the voxels' floor - a pit's, a tunnel's)
	if cosmos:
		h = maxf(h, cosmos.town_floor(planet, local))   # (a town's steps and roofs)
		h = maxf(h, cosmos.hull_floor(planet, local))   # (a landed ship's back, a wing - jetted up onto)
		var col := planet.get_node_or_null("Collide")   # (the hybrid's bodies: a boulder's top, a camp's roofs, treads, palisade - climbed onto)
		if col:
			h = maxf(h, col.floor_top(local, planet.radius))
	h = maxf(h, CosmosRoads.deck_floor(planet, local))   # (a bridge's deck, over the water)
	h = maxf(h, CosmosSea.floor_at(planet, local))       # (a harbour's quays and piers)
	if planet.shape.sea == 1:   # (the sea, a lake, a river: its surface - the highest over the ground here)
		var lu := local.normalized()
		var wl := planet.shape.water_level(lu)
		if planet.shape.height(lu) >= wl:
			return h   # (dry land - or under it: a cave, a dungeon; no water over you)
		return h if diving else maxf(h, wl - SWIM_DEPTH + (CosmosWaters.wave_height(local) * 0.8 if wl <= 0.01 else 0.0))   # (diving: the floor; else afloat at swimming depth - riding the sea's waves)
	if planet.shape.sea > 0 and planet.shape.height(local.normalized()) >= 0.0:
		return h   # (under dry land - a cave, a dungeon: no sea over you)
	match planet.shape.sea:
		2:
			return maxf(h, 0.0)
		3:
			return maxf(h, -0.4)
	return h


## In the water (the sea, a lake, a river - PlanetShape.water_level): how deep it is
## round you, its current (world, m/s: a river's - fast in its rapids, a lake's drift),
## pushing you along with it - all of it swimming or diving, less wading the shallower
## it is - and the wading's drag (_wade_k: deep water slows a walk); white water
## thrown up round you where it runs fast.
var current := Vector3.ZERO      # (the water's push on you now: world, m/s)
var wind := Vector3.ZERO         # (the wind's push on you now: world, m/s - a cyclone's, a twister's: CosmosStorms sets it)
var water_depth := 0.0           # (m of water over the ground where you stand; 0 dry)
var _wade_k := 1.0
var _stroke_k := 1.0             # (swimming in fast water: the stroke worth less)
var _water_t := 0.0
var _flow_l := Vector3.ZERO      # (the current there, planet-local - looked up a few times a second)
var _spray_t := 0.0


func _water_step(delta: float) -> void:
	_wade_k = 1.0
	if deck != null or planet == null or planet.shape.sea != 1:
		current = Vector3.ZERO
		water_depth = 0.0
		return
	var lp := planet.to_local(global_position)
	var lu := lp.normalized()
	_water_t -= delta
	if _water_t <= 0.0:
		_water_t = 0.1
		var wl := planet.shape.water_level(lu)
		var gh := planet.shape.height(lu)
		water_depth = maxf(wl - gh, 0.0) if wl > -INF and lp.length() < planet.radius + wl + 0.6 else 0.0
		_flow_l = planet.shape.water_flow(lu) if water_depth > 0.05 else Vector3.ZERO
	var k := 1.0 if swimming or diving else clampf(water_depth / SWIM_DEPTH, 0.0, 1.0) * 0.75
	var push := _flow_l
	if (swimming or diving) and planet.shape.water_level(lu) <= 0.01:   # (out at sea: swayed to and fro by its waves)
		push += load("res://scripts/world/space/water_body.gd").sway(lp, planet.radius - lp.length() - SWIM_DEPTH)
	var want := planet.dir_world(push) * k
	current = current.lerp(want, clampf(delta * 3.0, 0.0, 1.0))   # (eased: no jolt at a stretch's edge)
	var fast := _flow_l.length()
	_stroke_k = lerpf(1.0, 0.55, smoothstep(1.8, 3.4, fast))
	if not swimming and not diving and water_depth > 0.15:   # (wading: deep water slows you - fast water all the more, off your feet)
		var dk := clampf(water_depth / SWIM_DEPTH, 0.0, 1.0)
		_wade_k = lerpf(1.0, 0.5, dk) * lerpf(1.0, 0.4, clampf((fast - 1.0) / 3.0, 0.0, 1.0) * dk)
	_spray_t -= delta
	if fast > 1.6 and water_depth > 0.2 and _spray_t <= 0.0 and not diving:
		_spray_t = lerpf(0.5, 0.18, clampf((fast - 1.6) / 2.5, 0.0, 1.0))
		_splash(planet.to_global(lu * (planet.radius + planet.shape.water_level(lu))), up(), clampf(fast / 3.0, 0.5, 1.4))


## White water thrown up at `at` (global, on the surface), `k` its size.
func _splash(at: Vector3, u: Vector3, k: float) -> void:
	if _headless() or cosmos == null:
		return
	Fx.spawn("water_spray", cosmos.world, at + facing * 0.35, k, Fx.basis_up(u))
	load("res://scripts/world/space/water_touch.gd").at(planet, at, 1.2 + k * 1.4, 0.5)


## The ground's rise a metre under you (uphill; its length the gradient), from
## the heightfield either side - where it's dug, flat (its own walls: walker_bumps).
func _rise(u: Vector3, right: Vector3) -> Vector3:
	var lp := planet.to_local(global_position)
	if planet.shape.carved_near(lp) or (cosmos and cosmos.town_at(planet, global_position)) or CosmosRoads.deck_floor(planet, lp) > -INF or CosmosSea.floor_at(planet, lp) > -INF:   # (on a bridge, a quay: its level, not the ground under it)
		return Vector3.ZERO
	var fwd := u.cross(right)
	var s := 0.8
	var h0 := planet.shape.height(lp.normalized())
	var hf := planet.shape.height((lp + planet.dir_local(fwd) * s).normalized())   # (the ground's in its own frame; the rise in the world's)
	var hr := planet.shape.height((lp + planet.dir_local(right) * s).normalized())
	return (fwd * (hf - h0) + right * (hr - h0)) / s


## Whether something built is over global `p` (0.3 to 8 m above it: a town's roof
## or upper floor, a window's lintel, what you've built) - not open sky: a
## climber's ledge is a wall's top, not a window's sill.
func _covered(p: Vector3) -> bool:
	if cosmos == null:
		return false
	var t = cosmos.town_at(planet, p)
	if t and t.covered(t.to_local(p), 0.3, 8.0):
		return true
	var b = cosmos.get("builds")
	if b and b.planet == planet:
		for st in b.structures:
			var l: Vector3 = st.to_local(p)
			if st.near(l) and st.covered(l, 0.3, 8.0):
				return true
	return false


## Cosmos.walker_bumps: how far a wall held you out this frame (world, along
## the ground) - something to climb.
func note_wall(push: Vector3) -> void:
	if push.length() > 0.002:
		if not climbing or push.normalized().dot(_wall) > 0.3:   # (holding on: the same face - not flipped by what's past its top)
			_wall = push.normalized()
		_wall_t = 0.0


## The top of a tall boulder under `local` (planet-local), if it's within a
## step of the feet (climbed onto: stood on) - metres above the radius, or -INF.
func _rock_top(local: Vector3) -> float:
	var best := -INF
	var feet := local.length() - planet.radius
	var u := local.normalized()
	for rk in planet.rocks_near(local, 3.0, "walker"):
		if float(rk[2]) <= 0.5:
			continue   # (low ones you step over)
		var d: Vector3 = local - (rk[0] as Vector3)
		var fl := (d - u * d.dot(u)).length()
		var rr: float = rk[1]
		if fl >= rr * 0.85:
			continue
		var top: float = ((rk[0] as Vector3) + u * float(rk[2]) * sqrt(1.0 - pow(fl / rr, 2.0))).length() - planet.radius
		var shaped = (load(CLIMB_PROBE) as GDScript).call("_xf_of", planet, rk)   # (a boulder as it's shaped: its top where it is)
		if shaped != null:
			var o := local + u * (float(rk[2]) * 2.0 + 1.0)
			var td: float = (load(CLIMB_PROBE) as GDScript).call("_rock_t", shaped, o, -u, float(rk[2]) * 3.0 + 1.0)
			if td == INF:
				continue
			top = (o - u * td).length() - planet.radius
		if top <= feet + 0.7:
			best = maxf(best, top)
	return best


## A hit (a bite, a bolt).
func hurt(dmg: float, _from: Variant = null) -> void:
	if downed:
		return
	_since_hit = 0.0
	var spells: Node = cosmos.get_node_or_null("Spells") if cosmos and _from != null else null
	if spells and spells.has_method("soak"):   # (an attack with the Aegis Dome up: it takes it first - spell_caster.gd)
		dmg = spells.soak(dmg)
		if dmg <= 0.0:
			return
	if _from != null and shield > 0.0:   # (an attack - not a fall: the shield first)
		var sh := minf(shield, dmg)
		shield -= sh
		dmg -= sh
		_shield_hit(_from, shield <= 0.0)
		set_meta("es_flash", Time.get_ticks_msec())   # (an energy shield's field flares: EquipNode)
	if _from != null:   # (what's left, through the armour: a blow or a bite is kinetic, a bolt energy - Gear.resist)
		dmg *= 1.0 - Gear.resist(get_meta("equip_fx", {}), "kinetic" if _from is Node else "energy")
	hp -= dmg
	if cosmos and cosmos.hud:
		cosmos.hud.hit_flash = 0.5
	if _from != null and cosmos and cosmos.hud:   # (where it came from: a marker round the screen's middle)
		var src: Vector3 = _from if _from is Vector3 else ((_from as Node3D).global_position if _from is Node3D and is_instance_valid(_from) else global_position)
		load("res://scripts/world/player/hit_dirs.gd").add(cosmos.hud, src, self)
	if hp <= 0.0:
		hp = 0.0
		downed = true
		_play("down")
		load("res://scripts/world/life/ragdoll.gd").fall(self, planet, _from, dmg)   # (falling as a body where it can)
		if cosmos:
			cosmos.walker_downed()


## A slow burn (a solar storm's rays - CosmosStorms): the shield first, then health; no flash, no knock - it only
## keeps both from coming back while it lasts.
func burn(dmg: float) -> void:
	if downed or dmg <= 0.0:
		return
	_since_hit = 0.0
	var sh := minf(shield, dmg)
	shield -= sh
	hp -= dmg - sh
	if hp <= 0.0:
		hp = 0.0
		downed = true
		_play("down")
		load("res://scripts/world/life/ragdoll.gd").fall(self, planet, null, dmg)
		if cosmos:
			cosmos.walker_downed()


## Its body made again (its model.json changed - its gear, its parts: live code, no restart): the old one let go.
func remodel() -> void:
	if _model:
		_model.queue_free()
		remove_child(_model)
	_model = null
	_anim = null
	arms = null
	_clip = ""
	CosmosModels.forget("player")
	_make_model()


## (Every couple of seconds) The code that makes the characters looked at (Stage3D.refresh): changed since it was
## dressed - the automaton made anew on a worker, then put on.
func _model_watch(delta: float) -> void:
	var t := float(get_meta("model_t", 0.0)) - delta
	set_meta("model_t", t)
	if t > 0.0:
		return
	set_meta("model_t", 2.0)
	if has_meta("remake"):
		var tk := int(get_meta("remake"))
		if WorkerThreadPool.is_task_completed(tk):
			WorkerThreadPool.wait_for_task_completion(tk)
			remove_meta("remake")
			remodel()
		return
	if Stage3D.refresh():
		set_meta("remake", WorkerThreadPool.add_task(func(): Stage3D.Characters.ensure("player"), false, "the automaton made anew"))


func _process(delta: float) -> void:
	_model_watch(delta)
	delta = minf(delta, 0.05)
	if planet == null and deck == null:
		return
	if downed:
		return
	if typeof(deck) == TYPE_OBJECT and not is_instance_valid(deck):
		return   # (its deck gone under it: Cosmos sets it down - _npc_boarding)
	if deck:
		global_position = deck.to_global(_dl)   # (carried along with the deck)
	if escort != null:
		_escorted(delta)
		return
	if not seat.is_empty():
		_seated()
		return
	if lamp:
		_lamp_step(delta)
	_since_hit += delta
	_equip_watch(delta)
	var fx: Dictionary = get_meta("equip_fx", {})
	if _since_hit > 5.0:
		hp = minf(max_hp(), hp + REGEN * (1.0 + float(fx.get("regen_mult", 0.0))) * delta)
	if _since_hit > SHIELD_DELAY:
		shield = minf(max_shield, shield + SHIELD_REGEN * (1.0 + float(fx.get("shield_regen_mult", 0.0))) * delta)
	_shield_step(delta)
	_cool -= delta
	_gun_t -= delta
	var firing := (trigger or bool(drive.get("fire", false))) and not carrying and _hands == ""   # (hands full: no rifle, no beam)
	if cosmos and ToolbarUse.held(cosmos) == "tool:scanner":   # (the scanner in hand: a click sends its pulse - once a press)
		if firing and not _scan_was and cosmos.get("sandbox"):
			cosmos.sandbox.scan()
		_scan_was = firing
		firing = false
	if cosmos and deck == null and ToolbarUse.held(cosmos) == "tool:build" and cosmos.get("builds"):   # (the builder in hand: a click places a piece)
		cosmos.builds.trigger(firing)
		firing = false
	if cosmos and cosmos.walker == self and not Keybinds.typing() and InputMap.has_action("reload") and Input.is_action_just_pressed("reload"):
		load("res://scripts/sim/ammo.gd").reload_now(CosmosGame.data, self)   # (R: a fresh magazine now, from the pack)
	var dep: CosmosDeposits = cosmos.deposits if cosmos and deck == null else null
	var aim_req := false
	if dep and dep.planet == planet and cosmos.walker == self and dep.step(delta, firing):   # (not in the frame it's let go - boarded, freed)
		_gun_t = maxf(_gun_t, 3.0)   # (the mining beam on a deposit: the rifle holds its fire)
		aim_req = true
	elif firing and melee():   # (a labrys, a spear: a blow, not a shot)
		_gun_t = maxf(_gun_t, 2.5)
		if _cool <= 0.0 and cosmos and not swimming and not diving and not climbing:
			_cool = float(weapon()["interval"]) * maxf(0.25, 1.0 + float(fx.get("fire_rate_mult", 0.0)))
			_strike_start()
	elif firing:
		_gun_t = maxf(_gun_t, 3.0)
		aim_req = true
		if _cool <= 0.0 and cosmos and (arms == null or (gun_state == "aiming" and arms.weight > 0.85 and arms.blended())) \
				and not load("res://scripts/sim/ammo.gd").shoot(CosmosGame.data, self):
			_cool = 0.25   # (no round: the magazine empty - reloading - or none left; nothing fires)
		elif _cool <= 0.0 and cosmos and (arms == null or (gun_state == "aiming" and arms.weight > 0.85 and arms.blended())):
			_cool = FIRE_EVERY * float(weapon()["interval"]) / RIFLE_INTERVAL * maxf(0.25, 1.0 + float(fx.get("fire_rate_mult", 0.0)))
			_shot_t = 0.0
			_gun_t = GUN_KEEP   # (out for a minute after the last shot)
			cosmos.walker_fire(self)   # (from the rifle's muzzle, raised and aimed - not till it is)
			if arms:
				arms.play("fire", 0.0, 0.0)   # (its recoil)
	var ads := _ads_held(carrying)   # (the right button held: down the sights - raised, the view drawn in, slower)
	if ads:
		aim_req = true
		_gun_t = maxf(_gun_t, 0.6)
	set_meta("ads_k", move_toward(float(get_meta("ads_k", 0.0)), 1.0 if ads else 0.0, delta * 6.0))
	if melee():
		_strike_step(delta)
	else:
		_gun_step(delta, aim_req)
	var u := up()
	# The way the camera looks, along the ground.
	heading = (heading - u * heading.dot(u)).normalized()
	var right := heading.cross(u).normalized()
	var mv := Vector2.ZERO
	var running := false
	var jump := false
	if not drive.is_empty():
		mv = drive.get("move", Vector2.ZERO)
		running = bool(drive.get("run", false))
		jump = bool(drive.get("jump", false))
	elif control and not Keybinds.typing():   # (typing in the console: the keys are its)
		mv.x = float(Input.is_action_pressed("right")) - float(Input.is_action_pressed("left"))
		mv.y = float(Input.is_action_pressed("forward")) - float(Input.is_action_pressed("back"))
		mv.x += float(Input.is_action_pressed("use")) - float(Input.is_action_pressed("strafe_left"))   # (E / Q: strafing, as the ship's thrusters)
		var joy := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		if joy.length() > 0.2:
			mv = joy
		running = Input.is_action_pressed("boost") or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK)
		jump = (Input.is_action_pressed("up") and not (InputMap.has_action("reload") and Input.is_action_pressed("reload"))) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)   # (R reloads on foot - the ship's up-thrust key, not a jump)
		if has_meta("jump_spent"):   # (Space still down from closing a talk or a menu: not a jump - till it's let go)
			if jump:
				jump = false
			else:
				remove_meta("jump_spent")
	if not control and drive.is_empty():
		set_meta("jump_spent", true)   # (meta, not a variable: live code)
	if _hands != "":   # (setting a package down or picking it up: standing still for it)
		mv = Vector2.ZERO
		jump = false
	if carrying:
		running = false   # (a package in both hands: walking)
	mv = mv.limit_length(1.0)
	var stance := _stance_step(jump)
	if stance != "stand":
		running = false
		jump = false   # (Space stood you up: no jump with it)
	# (forward held on the ground: the pace building from a walk to a run over STRIDE_UP s, kept
	# while it's held; stopped, or forward let go - back to a walk)
	var striding := mv.y > 0.5 and not swimming and not carrying and not climbing and deck == null
	_road_t -= delta
	if _road_t <= 0.0:   # (on a road or a street? looked up a few times a second - planet-local: the worlds turn)
		_road_t = 0.15
		if deck != null or planet == null or swimming:
			_on_road = false
		elif on_ground:
			_on_road = CosmosRoads.on_way(planet, planet.to_local(global_position))
	road_k = move_toward(road_k, ROAD_PACE if _on_road else 1.0, delta * ROAD_EASE * (ROAD_PACE - 1.0))
	if not striding:
		stride_t = 0.0
	elif on_ground:   # (off it a moment - a bump, a hop: kept, not grown)
		stride_t = minf(stride_t + delta * road_k, STRIDE_UP)
	var top := (RUN if running else lerpf(WALK, RUN, smoothstep(0.0, STRIDE_UP, stride_t))) * (0.45 if swimming else road_k) * (1.0 + float(fx.get("speed_mult", 0.0)))
	top *= lerpf(1.0, 0.55, float(get_meta("ads_k", 0.0)))   # (down the sights: a slow, steady walk)
	var shocked := Time.get_ticks_msec() / 1000.0 < float(get_meta("shock_until", 0.0))   # (a shock grenade's field: shock_grenade.gd)
	if shocked:
		top *= 0.3   # (electrocuted: the legs barely answer)
	if stance == "crouch":
		top = minf(top, CROUCH_SPEED)
	elif stance == "prone":
		top = minf(top, PRONE_SPEED)
	swim_t = minf(swim_t + delta, SWIM_UP) if (swimming or diving) and mv.y > 0.5 and deck == null else 0.0
	var swim_k := 1.0 if running else smoothstep(0.0, SWIM_UP, swim_t)   # (the stroke building: gentle to a fast crawl)
	if swimming and not diving:
		top = lerpf(SWIM_SLOW, SWIM_FAST, swim_k) * _stroke_k   # (in rapids, the churning water spoils the stroke)
	var jump_press := jump and not _jump_was
	_water_step(delta)
	top *= _wade_k   # (wading: the water holds your legs back)
	_jump_was = jump
	if not jump and has_meta("hold_jump"):
		remove_meta("hold_jump")   # (Space let up after letting go of a climb: jumps again)
	_wall_t += delta
	var into := -_wall
	var reach_in := (heading * mv.y + right * mv.x).dot(into)   # (how much you press into the wall)
	if climbing and (deck != null or swimming or carrying or planet == null):
		climbing = false   # (aboard, in the water, hands full: let go)
	if has_meta("crawl_cd"):
		set_meta("crawl_cd", clampf(float(get_meta("crawl_cd")) - delta, 0.0, 1.0))
	if not climbing and deck == null and planet and not swimming and not carrying and _hands == "" and not jetting \
			and float(get_meta("crawl_cd", 0.0)) <= 0.0:
		# Holding on (ClimbCrawl): Space against a wall - or in the air (a jump at it, a fall past it) pressing toward one.
		var gw := heading * mv.y + right * mv.x
		var gdir := into if _wall_t < 0.15 and reach_in > 0.3 else (gw.normalized() if gw.length() > 0.3 else Vector3.ZERO)
		if gdir != Vector3.ZERO and ((jump_press and (_wall_t < 0.15 or gw.length() > 0.3)) or (not on_ground and (_air_t > 0.25 or velocity.dot(u) > 1.0) and gw.length() > 0.3 and not _flying)):
			if (load(CRAWL) as GDScript).call("grab", self, gdir, _wall_t < 0.15):   # (knee-high walls only when against one)
				climbing = true
				on_ground = false
				jump = false
				jump_press = false
	_steep = Vector3.ZERO
	if deck == null and planet and on_ground and not swimming and not climbing and mv.length() > 0.05:
		_steep = _rise(u, right)
		var up_k := (heading * mv.y + right * mv.x).dot(_steep)
		if _steep.length() < STEEP and up_k > 0.4:
			top *= lerpf(1.0, 0.55, clampf((up_k - 0.4) / (STEEP - 0.4), 0.0, 1.0))   # (uphill steep: slower)
		if _steep.length() < STEEP:
			_steep = Vector3.ZERO
	# The jet thrusters: their level, its charge (refilled on the ground), how high above the ground and the air.
	_jet_t -= delta
	if _jet_t <= 0.0:
		_jet_t = 1.0
		_read_jet()
	var j: Array = JET[jet_level]
	var unlimited := jet_level >= JET.size() - 1
	var alt := 0.0
	var gk := 1.0                    # (gravity, weaker far out: the inverse square)
	if deck == null and planet:
		var r0 := (global_position - planet.global_position).length()
		alt = r0 - planet.radius
		gk = pow(planet.radius / maxf(r0, planet.radius), 2.0)
	weightless = false
	if deck and deck.has_method("floorless") and deck.floorless(deck.to_local(global_position)):
		# (off a deck's floors - out of a previewed ship's door: no artificial gravity out here; a world's own
		# if one's near, else none - floating, as in space)
		var near: Node3D = planet if planet != null and is_instance_valid(planet) else null
		var r1 := (global_position - near.global_position).length() if near else INF
		gk = pow(float(near.radius) / maxf(r1, float(near.radius)), 2.0) if near and r1 - float(near.radius) < float(near.atmo_radius - near.radius) else 0.0
		weightless = gk == 0.0
	if on_ground or swimming:
		_air_t = 0.0
		if not unlimited:
			jet_fuel = minf(float(j[0]), jet_fuel + float(j[0]) / 1.5 * delta)
	else:
		_air_t += delta
	var descend := (control and drive.is_empty() and not Keybinds.typing() and Input.is_action_pressed("down")) or bool(drive.get("dive", false))
	if swimming and not diving and descend and deck == null:
		diving = true   # (under: F / Ctrl at the surface)
	# (the top level: once fired it flies on - hovering when Space is let go - till you're down again)
	var free_fly := unlimited and deck == null and planet != null   # (the top level's free flight: out in the open - aboard, in a port, they lift you as the others do)
	_flying = _flying and free_fly and not on_ground and not swimming
	jetting = not swimming and not on_ground and not climbing and _air_t > JET_DELAY and (jump or _flying) and (unlimited or jet_fuel > 0.0) and not has_meta("hold_jump")
	if jetting and free_fly:
		_flying = true
	if jetting:
		var far := free_fly and alt > maxf(planet.atmo_radius - planet.radius, 400.0) * 0.5
		top = RUN * 1.6 if not free_fly else clampf(alt * 0.9, RUN * 2.0, SPACE_TOP) * (2.0 if running and far else 1.0)
	var want := (heading * mv.y + right * mv.x) * top + current + wind   # (in a river: carried along; in a storm's wind: pushed)
	var vert := velocity.dot(u)
	var flat := velocity - u * vert
	var acc := ACCEL if on_ground or swimming else (maxf(14.0, top * 0.6) if jetting else AIR_ACCEL)
	flat = flat.move_toward(want, acc * delta)
	sliding = false
	if _steep != Vector3.ZERO:
		var way := heading * mv.y + right * mv.x
		if way.dot(_steep) < -0.05:   # (down it: a slide on your feet, faster as you go - steered across it a little)
			sliding = true
			var down := -_steep.normalized()
			var across := way - down * way.dot(down)
			var along := 1.0 / sqrt(1.0 + _steep.length_squared())   # (SLIDE along the slope itself: steeper, less of it across the ground)
			flat = flat.move_toward((down * SLIDE + across * 2.0) * along, SLIDE_ACCEL * along * delta)
		else:   # (up it, or across: climbed, a metre and a bit a second)
			flat = flat.limit_length(CLIMB / _steep.length() + 0.15)
	if climbing:   # (on the surface - ClimbCrawl: laid along it, moved over it, round its corners and onto its top; Space off it)
		var cc: GDScript = load(CRAWL)
		if jump_press:
			cc.call("let_go", self, true)
			flat = velocity - u * velocity.dot(u)
			vert = velocity.dot(u)
		else:   # (only Space lets go)
			var got: Dictionary = cc.call("step", self, delta, heading * mv.y + right * mv.x, running)
			if got.has("stand"):
				cc.call("stand", self, got["stand"])
				flat = Vector3.ZERO
				vert = 0.0
			elif got.has("lost"):
				cc.call("let_go", self, false)
				flat = velocity - u * velocity.dot(u)
				vert = velocity.dot(u)
			else:
				var cv: Vector3 = got["v"]
				flat = cv - u * cv.dot(u)
				vert = cv.dot(u)
				var cn: Vector3 = get_meta("crawl_n", Vector3.ZERO)
				var ch := cn - u * cn.dot(u)
				if ch.length() > 0.3:
					_wall = ch.normalized()   # (facing it: the camera, the walker's own frame)
				_wall_t = 0.0
	elif jump and (on_ground or swimming) and vert <= 0.5 and not has_meta("hold_jump"):
		vert = JUMP * (0.6 if swimming else 1.0)
		if swimming:
			set_meta("leap", true)   # (out of the water: WaterBody)
		on_ground = false
		_air_t = 0.0
	if jetting:
		if not unlimited:
			jet_fuel = maxf(0.0, jet_fuel - delta)
		var climb := float(j[2]) if not free_fly else clampf(alt * 0.5, float(j[2]), SPACE_TOP * 0.5)
		if descend and free_fly:
			vert = move_toward(vert, -climb * 0.6, float(j[1]) * 2.0 * delta)   # (F / Ctrl: down, braking)
		elif jump:
			vert = minf(vert + float(j[1]) * delta, maxf(climb, vert))
		elif free_fly:
			vert = move_toward(vert, 0.0, float(j[1]) * 3.0 * delta)   # (hovering: neither up nor down - braking hard)
		if has_meta("jet_top") and free_fly and not jump and not descend and mv.length() > 0.01 and cosmos and cosmos.cam:
			# (the debug hover: W / S along where the camera looks - up and down too - A / D to the side)
			var want3: Vector3 = (-cosmos.cam.global_basis.z * mv.y + right * mv.x) * top
			var wv := want3.dot(u)
			vert = move_toward(vert, wv, acc * delta)
			flat = flat.move_toward(want3 - u * wv, acc * delta)
	if diving:   # (under water: no weight - up and down by hand, a slow drift up between)
		if mv.length() > 0.01:
			flat = flat.move_toward((heading * mv.y + right * mv.x) * lerpf(DIVE_SLOW, DIVE_SPEED * 1.25, swim_k) * _stroke_k + current, 4.0 * delta)   # (the stroke building, as at the surface)
		else:
			flat = flat.move_toward(current, 3.0 * delta)
		var want_v := DIVE_RISE if jump else (-DIVE_RISE if descend else DIVE_DRIFT)
		vert = move_toward(vert, want_v, 6.0 * delta)
	elif weightless:   # (no gravity: you keep your height - the jets (Space) up, F / Ctrl down, a drift braked)
		if descend:
			vert = move_toward(vert, -3.0, 6.0 * delta)
		elif not jetting:
			vert = move_toward(vert, 0.0, 2.0 * delta)
	elif swimming and deck == null and planet and planet.shape.sea == 1 and not jetting and not climbing:   # (borne up by the water, dragged on by it - water_body.gd)
		vert = load("res://scripts/world/space/water_body.gd").walker_step(self, vert, GRAVITY * gk, delta)
	elif not (jetting and free_fly and not descend) and not climbing:
		vert -= GRAVITY * gk * delta
	velocity = flat + u * vert
	global_position += velocity * delta
	# The ground (or the hangar's deck, within its walls).
	var was_ground := on_ground
	var fall_v := -velocity.dot(u)
	if deck and cosmos and cosmos.has_method("off_ramp_side"):
		var rl := deck.to_local(global_position)
		var rhw := _ramp_hw(deck, rl)
		if rhw > 0.0 and absf(rl.x) > rhw:
			cosmos.off_ramp_side(self)   # (over a ramp's side edge: off it, falling to the ground below)
	if deck:
		var hl := deck.to_local(global_position)
		var fy: float = deck.floor_y(hl)
		if cosmos:
			fy = maxf(fy, cosmos.hull_deck_floor(deck, hl))   # (in a port: a ship's back, stood on)
		if hl.y < fy or (hl.y <= fy + 0.02 and velocity.dot(u) <= 0.0) or (was_ground and hl.y < fy + 0.55 and velocity.dot(u) <= 0.0):   # (not while rising: a jump's first frames at a high frame rate are within the 2 cm; down a stair, a lift going down: kept on it)
			hl.y = fy
			if velocity.dot(u) < 0.0:
				velocity -= u * velocity.dot(u)
			on_ground = true
		elif hl.y > fy + 0.3:
			on_ground = false
		var roof := float(deck.ceiling_y(hl)) - 1.9
		if hl.y > roof:   # (jetted up to its ceiling: stopped there, your head under it)
			hl.y = roof
			if velocity.dot(u) > 0.0:
				velocity -= u * velocity.dot(u)
		var kept: Vector3 = deck.confine(hl, 0.45)
		if _ramp_hw(deck, hl) > 0.0:
			kept.x = hl.x   # (on a ramp: across all its width - its edges no wall; past one, off it - above)
		hl = kept
		global_position = deck.to_global(hl)
		_dl = hl
		swimming = false
	else:
		var local := planet.to_local(global_position)   # (the ground's queries: planet-local; u, the velocity: the world's)
		var r := local.length()
		var stand := planet.radius + floor_at(local)
		u = (global_position - planet.global_position) / r
		var wl := planet.shape.water_level(local / r) if planet.shape.sea == 1 else -INF   # (the sea's, a lake's, a river's)
		var was_in := swimming or diving
		swimming = wl > -INF and planet.shape.height(local / r) < wl - SWIM_DEPTH * 0.8 and r <= planet.radius + wl + 0.6
		if diving and (not swimming or (r >= planet.radius + wl - SWIM_DEPTH and velocity.dot(u) >= 0.0)):
			diving = false   # (back up at swimming depth, or into the shallows: afloat again)
			stand = planet.radius + floor_at(local)
		var afloat := false
		if swimming and not diving and not climbing:   # (held up by the water, not by a floor in it: in with a splash, under with the fall's speed, up again, bobbing)
			var wb: GDScript = load("res://scripts/world/space/water_body.gd")
			var fl: float = wb.line(local, wl, SWIM_DEPTH)
			diving = true
			var bed := floor_at(local)   # (the bed under it, or what stands in it - a pier, a wreck)
			diving = false
			afloat = bed < fl
			if afloat:
				stand = planet.radius + bed
				set_meta("deep", planet.radius + fl - r)
				set_meta("lift", clampf((fl - float(get_meta("line", fl))) / maxf(delta, 0.001), -3.0, 3.0) if was_in else 0.0)
				set_meta("line", fl)
				if not was_in:
					wb.plunge(self, fall_v, wl)
				on_ground = absf(planet.radius + fl - r) < 0.35
				if r < stand:
					global_position = planet.global_position + u * stand
					velocity -= u * minf(velocity.dot(u), 0.0)
		if afloat:
			pass
		elif climbing:
			on_ground = false   # (held on to a surface - ClimbCrawl keeps the body off it; it says when you stand)
		elif r < stand or (r <= stand + 0.02 and velocity.dot(u) <= 0.0) \
				or (_steep != Vector3.ZERO and was_ground and r < stand + maxf(0.8, (velocity - u * velocity.dot(u)).length() * _steep.length() * delta * 1.5) and velocity.dot(u) <= 0.0) \
				or (was_ground and r < stand + 0.55 and velocity.dot(u) <= 0.0 and not climbing):   # (down a stair, off a kerb: walked down it, feet on each step - never a drop through the air)   # (not while rising: a jump's first frames at a high frame rate are within the 2 cm; climbing down a cliff: kept on it)
			global_position = planet.global_position + u * stand
			if velocity.dot(u) < 0.0:
				velocity -= u * velocity.dot(u)
			on_ground = true
		elif r > stand + 0.25:
			on_ground = false
	if on_ground and not was_ground and not swimming:
		_landed(fall_v, u)
	if deck == null and jetting and cosmos and _dust_t <= 0.0 and height_above_ground() < 3.5:
		_dust_t = 0.12   # (the jet's blast raising dust off the ground under it)
		_puff(global_position - u * height_above_ground(), u, 1.6, 2)
	_dust_t -= delta
	_jet_sound(delta)
	if deck == null and not on_ground and cosmos and alt > 200.0:
		_nearer_world()
	if cosmos and not climbing:
		cosmos.walker_bumps(self)   # (climbing: the crawl's rays hold the body off what it's on)
	# Face the way it goes; stand along the local up.
	var go := velocity - u * velocity.dot(u)
	if climbing or (_steep != Vector3.ZERO and not sliding):
		facing = _turn.step(facing, into if climbing else _steep, u, delta)   # (facing the wall, the cliff)
	elif sliding:
		facing = _turn.step(facing, go if go.length() > 0.3 else -_steep, u, delta)   # (facing down it, the way you go)
	elif _gun_t > 0.0:
		var aim_way := _aim_flat if gun_state == "aiming" and _aim_flat.length() > 0.5 else heading
		facing = _aim_turn.step(facing, aim_way, u, delta)   # (the rifle out: facing where the camera looks; aiming, where the shots go - quicker)
		_turn.w = _aim_turn.w
	elif go.length() > 0.4:
		facing = _turn.step(facing, go, u, delta)   # (round to its way: speeding up, easing off - a reversal a half-second turn, never a snap)
		_aim_turn.w = _turn.w
	facing = (facing - u * facing.dot(u)).normalized()
	if facing.length() < 0.5:
		facing = heading
	global_basis = Basis.looking_at(facing, u)
	# Animation.
	var speed := go.length()
	var gun := "gun_" if (gun_state in ["carry", "aiming", "holstering"] if arms else _gun_t > 0.0) else ""
	_thrust_step(delta, go)
	if shocked and on_ground and not swimming and not diving and _anim and _anim.has_animation(gun + "shocked"):
		_play(gun + "shocked")   # (electrocuted: the tremble - shock_grenade.gd)
	elif has_meta("pose_clip") and on_ground and speed < 0.6 and _anim and _anim.has_animation(str(get_meta("pose_clip"))):
		_pose_play(str(get_meta("pose_clip")))   # (a clip someone else asks for while you stand: fishing's - cosmos_fishing.gd)
	elif _hands_step(delta):
		pass   # (setting a package down or picking one up)
	elif (diving or swimming) and deck == null:
		var stroke := speed > 0.3 or (diving and absf(velocity.dot(u)) > 0.5)
		var k := ("dive" if diving else "swim") + ("" if stroke else "_idle")
		var sp := velocity.length() if diving else speed
		if stroke and _anim and _anim.has_animation("swim_slow"):   # (the automaton's: a breaststroke, then a crawl - under water a dolphin's kick; each kept a little past where the next begins)
			if diving and sp > (2.5 if _clip == "dive_fast" else 2.9):
				_play("dive_fast", sp / 3.4)
			elif diving:
				_play("dive", maxf(sp, 1.0) / 1.9)
			elif sp > (1.9 if _clip == "swim" else 2.2):
				_play("swim", sp / 2.7)
			else:
				_play("swim_slow", maxf(sp, 0.9) / 1.6)
		elif _anim and _anim.has_animation(k):
			_play(k, maxf(speed, 1.0) / 2.0)
		else:
			_play("walk" if stroke else "idle", speed / WALK)
	elif sliding:
		_play("slide" if _anim and _anim.has_animation("slide") else "run", 1.0)
	elif climbing or _steep != Vector3.ZERO:
		var rate := velocity.length() / CLIMB if climbing else go.dot(_steep) / CLIMB   # (climbing: the head leads - always the clip forwards)   # (the holds keep still: up forwards, down backwards)
		if climbing and _anim and _anim.has_animation("climb_run"):   # (the automaton's: at the pace it goes - the hands never slide - and a hold of its own when it stops)
			var cs := velocity.length()
			if cs < (0.25 if _clip == "climb_idle" else 0.12):
				_play("climb_idle")
			elif cs > (2.7 if _clip == "climb_run" else 3.0):
				_play("climb_run", cs / _pace("climb_run", 3.6))
			else:
				_play("climb", cs / _pace("climb", 2.2))
		elif _anim and _anim.has_animation("climb"):
			_play("climb", rate * CLIMB / _pace("climb", CLIMB) if _anim.has_animation("climb_run") else rate)
		else:
			_play("walk", absf(rate))
	elif carrying and on_ground and _anim and _anim.has_animation("carry"):
		if speed > 0.3:
			_play("carry", speed / WALK)
		else:
			_play("carry_idle" if _anim.has_animation("carry_idle") else "idle")
	elif not on_ground and not swimming:
		_play(_flight_clip(speed, velocity.dot(u)) if jetting else ("jump" if (_air_t < 0.66 if _clip == "jump" else _air_t < 0.42) and velocity.dot(u) > -2.0 and _anim and (_clip != "fall") else "air"))
	elif str(get_meta("stance", "stand")) == "prone":
		_play("prone_crawl" if speed > 0.12 else "prone", 1.0)
	elif str(get_meta("stance", "stand")) == "crouch":
		_play(gun + ("crouch_walk" if speed > 0.2 else "crouch_idle"), speed / _pace("crouch_walk", CROUCH_SPEED))
	elif speed > 0.3:
		_still_t = 0.0
		var gait := _gait(speed)
		_play(gun + gait, speed / _pace(gait, RUN if gait == "run" else WALK))
	elif gun == "" and _landing():
		_play("land")   # (come down on the spot: the knees take it)
	else:
		_still_t += delta
		if _still_t > 0.15 or not (_clip.ends_with("walk") or _clip.ends_with("jog") or _clip.ends_with("run")):
			_play(gun + "idle")   # (stopped a moment: a reversal passing through still keeps its stride, no flick to standing and back)
		else:
			_play(_clip if _clip.begins_with("gun_") == (gun != "") else gun + "walk", 0.5)


## The gait for `speed` (m/s): walk, jog, run - each kept a little past where the next begins, no flicker between two.
func _gait(speed: float) -> String:
	if _anim == null or not _anim.has_animation("jog"):
		return "run" if speed > (WALK + RUN) * 0.5 - 0.5 else "walk"
	if speed > (5.2 if _clip.ends_with("run") else 5.8):
		return "run"
	return "jog" if speed > (2.0 if _clip.ends_with("jog") or _clip.ends_with("run") else 2.4) else "walk"


## The speed `clip` covers the ground at, played as it is (aut_moves.gd's PACE; `dflt`: a body without gaits of its own).
func _pace(clip: String, dflt: float) -> float:
	if _anim == null or not _anim.has_animation("jog"):
		return dflt
	return float((load("res://scripts/world/models/android/aut_moves.gd") as GDScript).get_script_constant_map()["PACE"].get(clip, dflt))


## On the boot thrusters: flying forward, climbing, or hovering (each kept a little past where the next begins).
func _flight_clip(speed: float, rise: float) -> String:
	if _anim == null or not _anim.has_animation("jet_fly"):
		return "jet"
	if speed > (2.6 if _clip == "jet_fly" else 4.0):
		return "jet_fly"
	return "jet_up" if rise > (1.0 if _clip == "jet_up" else 2.2) else "jet"


## Just come down (the meta "land_at", ms - _landed): the landing's clip still to play.
func _landing() -> bool:
	return _anim != null and _anim.has_animation("land") and Time.get_ticks_msec() - int(get_meta("land_at", -9999)) < 640


# --- A package in your hands -----------------------------------------------------------

var carrying := false
var _box: Node3D
var _hands := ""                 # (setting it down / picking it up: "put_down" / "pick_up")
var _hands_t := 0.0
var _hands_done := Callable()


## The package in your hands (`on`), or not - at once.
func set_carry(on: bool) -> void:
	carrying = on
	if on and _box == null:
		var c := MeshInstance3D.new()
		c.mesh = EmpireKit.crate_mesh(true)
		c.material_override = EmpireKit.mat("inside", "minoa")
		c.scale = Vector3(0.33, 0.36, 0.25)
		c.position = CARRY_AT - Vector3(0, 0.88 * 0.36 * 0.5, 0)   # (the crate's foot below its middle)
		add_child(c)
		_box = c
	elif not on and _box:
		_box.queue_free()
		_box = null


## Setting it down (its clip; `done` when the hands let go) or picking one up.
func hands(clip: String, done: Callable) -> void:
	_hands = clip
	_hands_t = 0.0
	_hands_done = done
	velocity = Vector3.ZERO


func busy() -> bool:
	return _hands != ""


func _hands_step(delta: float) -> bool:
	if _hands == "":
		return false
	_hands_t += delta
	var at := PUT_DOWN_LET_GO if _hands == "put_down" else PICK_UP_GRIP
	if _hands_done.is_valid() and _hands_t >= at:
		var d := _hands_done
		_hands_done = Callable()
		d.call()
	var long := 1.4
	if _anim and _anim.has_animation(_hands):
		long = _anim.get_animation(_hands).length
	_play(_hands)
	if _hands_t >= long:
		_hands = ""
	return true


## The rifle's states each frame: grown back at the hip and drawn (unfolding) when it's wanted (shooting, mining),
## raised to aim while shooting (the chest pitched to where the shots go), lowered to
## carry a moment after, folded back down to the hip when it's no longer wanted, then shrunk out of sight - each
## over the legs' walk or stand (ArmsLayer), each move eased in and out of.
## Aiming down the sights: the right button held (alone - with the left it's the mouse's own chord) by you, on foot
## with a gun out (not a blade, hands free, not climbing, swimming or seated) and the mouse yours.
func _ads_held(carrying: bool) -> bool:
	if carrying or _hands != "" or melee() or climbing or swimming or diving:
		return false
	if not drive.is_empty():
		return bool(drive.get("ads", false))   # (tests: {ads = true})
	if not control or carrying or _hands != "" or melee() or climbing or swimming or diving:
		return false
	if cosmos == null or bool(cosmos.get("free_mouse")) or bool(cosmos.get_meta("toggle_chord", false)):
		return false
	if not cosmos.has_method("mouse_steers") or not cosmos.mouse_steers():
		return false
	var tool := str(ToolbarUse.held(cosmos))
	if tool.begins_with("tool:") and tool != "tool:rifle":
		return false   # (the scanner, the digger, the mining beam in hand: no sights - the rifle is a toolbar tool too, "tool:rifle")
	return Input.is_action_pressed("free_mouse")


func _gun_step(delta: float, aim_req: bool) -> void:
	_shot_t += delta
	if arms == null:
		return
	var want := _gun_t > 0.0 and not carrying and _hands == "" and not swimming and not diving and seat.is_empty() and str(get_meta("stance", "stand")) != "prone"
	var w_to := 0.0
	match gun_state:
		"slung":
			if want:
				gun_state = "drawing"
				arms.play("draw", 0.0, 0.0)
		"drawing":
			arms.step(delta, DRAW_SPEED)
			w_to = 1.0
			if arms.done():
				gun_state = "aiming" if aim_req else "carry"
				if aim_req:
					arms.play("fire", 0.0, 0.15)   # (from the draw's end straight up to the aim)
		"carry":
			if not want:
				gun_state = "holstering"
				arms.play("holster", 0.0, 0.0)
			elif aim_req:
				gun_state = "aiming"
				arms.play("fire", 0.0, 0.0)
				arms.weight = 0.0   # (raised from the carry: the weight eases it up)
		"aiming":
			arms.step(delta)
			w_to = 1.0
			if not want:
				gun_state = "holstering"
				arms.play("holster", 0.0, 0.25)
			elif not aim_req and _shot_t > 0.8:
				gun_state = "carry"
		"holstering":
			arms.step(delta, DRAW_SPEED)
			w_to = 1.0
			if arms.done():
				gun_state = "slung"
	if gun_state == "carry" or gun_state == "slung":
		w_to = 0.0
	# Its size: shrunk away once it's put away (the holster clip's end), grown back the moment it's drawn.
	var gk := move_toward(float(get_meta("gun_k", 0.0 if gun_state == "slung" else 1.0)), 0.0 if gun_state == "slung" else 1.0, delta / GUN_POP)
	set_meta("gun_k", gk)   # (meta, not a variable: live code - a reload adds none to the walker you're playing)
	arms.set_meta("gun_scale", smoothstep(0.0, 1.0, gk))
	var rate := 9.0 if w_to > arms.weight else 4.0   # (up to an aim in ~0.12 s; let go of over ~0.25 s)
	arms.weight = move_toward(arms.weight, w_to, delta * rate)
	# The aim: up or down to where the shots go, and round to it along the ground.
	var aiming := gun_state == "aiming"
	if aiming and cosmos and cosmos.has_method("aim_soft"):
		var u := up()
		var to: Vector3 = (cosmos.aim_soft()[1] as Vector3) - (global_position + u * 1.3)
		var flat := to - u * to.dot(u)
		_aim_flat = flat.normalized() if flat.length() > 0.5 else Vector3.ZERO
		var p := clampf(atan2(to.dot(u), maxf(flat.length(), 0.01)), -1.1, 1.1)
		arms.pitch = lerpf(arms.pitch, p, 1.0 - exp(-delta * 14.0))
	arms.aim_k = move_toward(arms.aim_k, 1.0 if aiming else 0.0, delta * (8.0 if aiming else 4.0))


## The rifle's muzzle, as the model holds it now (shots leave from here).
func muzzle() -> Vector3:
	if arms and arms.is_inside_tree():
		var eq: Node = arms.get_parent().get_node_or_null("Equip")   # (a gun of its own - EquipNode: its muzzle)
		if eq and eq.get("muzzle") != Vector3.ZERO and arms.has_gun_pose:
			return (arms.get_parent() as Skeleton3D).global_transform * (arms.gun_pose * (eq.get("muzzle") as Vector3))
		return arms.muzzle()
	var u := up()
	return global_position + u * 1.35 + facing * 0.7 + facing.cross(u) * -0.25


## Cross-fade times into a clip (s): a third of a second unless listed.
const BLENDS := {"swim": 0.55, "swim_slow": 0.55, "swim_idle": 0.6, "dive": 0.55, "dive_fast": 0.55, "dive_idle": 0.6, "climb": 0.18, "climb_run": 0.18, "climb_idle": 0.28, "jump": 0.12, "jet": 0.55, "jet_up": 0.45, "jet_fly": 0.6, "land": 0.08, "walk": 0.22, "jog": 0.22, "run": 0.22, "gun_jog": 0.22, "air": 0.35, "gun_idle": 0.22, "gun_walk": 0.22, "gun_run": 0.22, "pick_up": 0.25, "put_down": 0.25}


func _play(kind: String, rate := 1.0) -> void:
	if _anim == null:
		return
	var clip: String = CLIPS.get(kind, kind)   # (a clip not in the table: by its own name - "shocked")
	if not _anim.has_animation(clip):
		return
	if clip != _clip:
		var ph := _stride_phase()
		_anim.play(clip, BLENDS.get(kind, 0.3))   # (cross-faded: locomotion and poses a third of a second, a jump's spring quicker)
		if ph >= 0.0 and _strides(clip):
			_anim.seek(ph * _anim.current_animation_length)   # (from one gait into another on the same foot)
		_clip = clip
	if kind.begins_with("climb") and kind != "climb_idle":
		_anim.speed_scale = clampf(rate, -1.6, 1.6)   # (stopped on the wall: still, holding on)
		return
	_anim.speed_scale = clampf(rate, 0.5, 1.6) if _strides(kind) or kind == "carry" or ((kind.begins_with("swim") or kind.begins_with("dive")) and not kind.ends_with("_idle")) \
		else (Stage3D.IDLE_RATE if clip.ends_with("idle") or kind.ends_with("_idle") else 1.0)   # (standing: the idle's breathing at a quarter speed - the user's call)


static func _strides(clip: String) -> bool:
	return clip.ends_with("walk") or clip.ends_with("jog") or clip.ends_with("run")


## Where in its stride the gait playing is (0..1), -1 when none is.
func _stride_phase() -> float:
	if not _strides(_clip) or _anim.current_animation != _clip or _anim.current_animation_length <= 0.0:
		return -1.0
	return _anim.current_animation_position / _anim.current_animation_length


## C / X (Cosmos's keys): crouched, or lying flat - the same again, up.
func stance_toggle(to: String) -> void:
	var st := str(get_meta("stance", "stand"))
	set_meta("stance", "stand" if st == to else to)


## The stance kept, or given up: standing again in the water, on a wall, in the air, carrying, in a seat, downed - or Space.
func _stance_step(jump: bool) -> String:
	var st := str(get_meta("stance", "stand"))
	if st == "stand":
		return st
	if swimming or diving or climbing or carrying or downed or jetting or not seat.is_empty() or (not on_ground and _air_t > 0.4):
		st = "stand"
	elif jump:
		st = "stand"
		set_meta("jump_spent", true)   # (Space held on: no jump as you rise - till it's let go)
	set_meta("stance", st)
	return st


## Clip `clip` played as it is (not one of CLIPS' kinds - the meta "pose_clip"'s: fishing's cast, wait and reel),
## cross-faded in, at its own speed.
func _pose_play(clip: String) -> void:
	if clip != _clip:
		_anim.play(clip, 0.25)
		_clip = clip
	_anim.speed_scale = 1.0


## The jet thrusters' level: their upgrade (the automaton's Leg Servos), as much as they work.
func _read_jet() -> void:
	var lv := 0
	var data = CosmosGame.data if Engine.get_main_loop() and CosmosGame.data else null
	if data:
		lv = roundi(Upgrades.mod(data.upgrades, "automaton", "jet_pack"))
	if has_meta("jet_top"):   # (a session's own - a look round from above: the top level, the save untouched)
		lv = JET.size() - 1
	jet_level = clampi(lv, 0, JET.size() - 1)
	if jet_level < JET.size() - 1:
		jet_fuel = minf(jet_fuel, float(JET[jet_level][0]))


## Flying: the world whose ground is nearest takes over (its gravity, its ground) - not a gas giant's.
func _nearer_world() -> void:
	var best: CosmosPlanet = planet
	var bd := INF
	for p: CosmosPlanet in cosmos.planets:
		if p.shape.kind == "gas" and p != planet:
			continue
		var d := global_position.distance_to(p.global_position) - p.radius
		if d < bd:
			bd = d
			best = p
	if best != planet:
		planet = best
		if cosmos.hud:
			cosmos.hud.flash("Over %s" % best.rec.get("name", ""), 3.0)


## The jet thrusters in the soles of its boots (each foot's bone carries one): a flame
## out of the sole (the ship's engine shader), a glowing vent ring round it and the heat's
## shimmer under it - shown while they fire (_thrust_step).
const SOLE := Vector3(0.0, 0.07, -0.105)   # (the sole's middle: the foot bone's axes - y toward the toes, z up)


func _thrusters_on() -> void:
	var sk: Skeleton3D = _model.find_child("Skeleton3D", true, false)
	if sk == null:
		return
	_plumes = []   # (made again: only its own)
	for b in ["foot.L", "foot.R"]:
		if sk.find_bone(b) < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = b
		att.name = "Thruster_" + b
		sk.add_child(att)
		var holder := Node3D.new()   # (its -Y out of the sole: the bone's -z)
		holder.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), SOLE)
		att.add_child(holder)
		var pl := MeshInstance3D.new()
		pl.mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("tube", 8, 0.065, 0.008, 0.45, 1, true)   # (ECurve: a ring of 8 on arcs)
		pl.material_override = _flame_mat()
		pl.position = Vector3(0, -0.225, 0)
		pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(pl)
		var vent := MeshInstance3D.new()   # (the sole's vent, glowing)
		vent.mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("tube", 8, 0.058, 0.058, 0.012, 1, true)
		vent.material_override = _flame_mat()
		vent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(vent)
		var hz := MeshInstance3D.new()   # (the heat haze below it)
		hz.mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("card", Vector2(0.3, 0.45))   # (a level-0 quad object)
		hz.material_override = shimmer_mat()
		hz.position = Vector3(0, -0.6, 0)
		hz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(hz)
		holder.visible = false
		_plumes.append([holder, pl, vent])


static var _flame: ShaderMaterial


static func _flame_mat() -> ShaderMaterial:
	if _flame == null:
		_flame = ShaderMaterial.new()
		_flame.shader = preload("res://shaders/world/engine.gdshader")
		_flame.set_shader_parameter("glow", false)
		_flame.set_shader_parameter("tint", Color(0.45, 0.75, 1.0))
	return _flame


## In a seat (a port's chair, stool: CosmosHangar.seats): `seat` its record,
## sat still in its clip till you move or stand (E). The deck's point it sits at: `at`.
var seat := {}


func sit(s: Dictionary, at: Vector3) -> void:
	if deck == null:
		return
	seat = s
	s["who"] = self
	_dl = at
	velocity = Vector3.ZERO
	global_position = deck.to_global(at)


func stand_up() -> void:
	if seat.is_empty():
		return
	if seat.get("who") == self:
		seat["who"] = null
	var f: Vector3 = seat["face"]
	seat = {}
	if deck:   # (a step forward, clear of the seat - out of a cockpit's seat under the glass a step back: its console ahead)
		var n: Dictionary = deck.get_meta("nose", {}) if deck.has_meta("nose") else {}
		if not n.is_empty() and _dl.z >= float(n.get("z0", 0.0)) - 0.2 and _dl.z <= float(n.get("z1", 0.0)) + 0.2:
			var back := _dl - f * 0.85
			back.y = deck.floor_y(back)
			_dl = deck.confine(back, 0.45)
		else:
			_dl = deck.confine(_dl + f * 0.75, 0.45)
		global_position = deck.to_global(_dl)


func _seated() -> void:
	if not is_instance_valid(deck):
		return   # (its deck gone under it: Cosmos sets it down - _npc_boarding)
	var u := up()
	velocity = Vector3.ZERO
	facing = (deck.global_basis * (seat["face"] as Vector3)).normalized()
	global_basis = Basis.looking_at(facing, u)
	_play(str(seat["kind"]) if _anim and _anim.has_animation(str(seat["kind"])) else "idle")
	var mv := Vector2.ZERO
	if not drive.is_empty():
		mv = drive.get("move", Vector2.ZERO)
	elif control and not Keybinds.typing():
		mv = Vector2(float(Input.is_action_pressed("right")) - float(Input.is_action_pressed("left")), float(Input.is_action_pressed("forward")) - float(Input.is_action_pressed("back")))
	if mv.length() > 0.3 or (control and drive.is_empty() and not Keybinds.typing() and Input.is_action_pressed("up") and not (InputMap.has_action("reload") and Input.is_action_pressed("reload"))):
		stand_up()


## Held by a town's warden walking you off a ship you trespassed on (CosmosNpc's
## escort, CosmosLandingField): no control of your own - beside him, step for step
## (his hold_point; eased to it, never jumped), down its ramp onto the ground.
var escort: Node3D = null


func set_escort(by: Node3D) -> void:
	escort = by
	velocity = Vector3.ZERO
	if by != null and not seat.is_empty():
		stand_up()


func _escorted(delta: float) -> void:
	if not is_instance_valid(escort):
		escort = null
		return
	var p: Vector3 = escort.call("hold_point")
	var to := p - global_position
	var step := to.limit_length(3.0 * delta)
	global_position += step
	if deck:
		_dl = deck.to_local(global_position)
	velocity = Vector3.ZERO
	var u := up()
	var f: Vector3 = -(escort as Node3D).global_basis.z
	f -= u * f.dot(u)
	if f.length() > 0.1:
		facing = f.normalized()
		global_basis = Basis.looking_at(facing, u)
	_play("walk" if step.length() > 0.3 * delta else "idle")


## Down on the ground (or a deck) at `v` m/s: a thud, dust kicked up, and from
## higher than a few storeys a hurt (FALL_SAFE m/s and up - the jet thrusters held
## on the way down brakes it).
const FALL_SAFE := 13.0          # m/s (a fall of ~7.7 m)
const FALL_HURT := 7.0           # hp a m/s over it
var _dust_t := 0.0


func _landed(v: float, u: Vector3) -> void:
	if v > 2.5:
		set_meta("land_at", Time.get_ticks_msec())
	if v < 4.0 or cosmos == null:
		return
	if not _headless():
		Sfx.play("skill/land", clampf(-14.0 + v * 0.6, -14.0, 0.0), 0.08)
	if deck == null:
		_puff(global_position, u, clampf(v * 0.25, 1.2, 4.0), clampi(int(v * 0.6), 4, 12))
	if v > FALL_SAFE:
		hurt((v - FALL_SAFE) * FALL_HURT)
		if cosmos.hud:
			cosmos.hud.flash("A hard landing" if hp > 0.0 else "A fall too far")


## Dust round `at` on ground with up `u`, `size` m across (the effect "dust_land", or
## "dust_jet" for the jet's: data/effects.json - Fx), in the ground's colour.
func _puff(at: Vector3, u: Vector3, size: float, n: int) -> void:
	if _headless() or cosmos == null or planet == null:
		return
	var fx: Fx = Fx.spawn("dust_jet" if n <= 2 else "dust_land", cosmos.world, at + u * 0.2, size / 2.0, Fx.basis_up(u))
	if fx:
		var col = planet.shape.look.get("land_low", Color(0.55, 0.5, 0.42))
		fx.set_tint((col if col is Color else Color(0.55, 0.5, 0.42)).lerp(Color(0.8, 0.74, 0.64), 0.65))


static var _puff_mesh: Mesh
static var _shimmer: ShaderMaterial


static func puff_mesh() -> Mesh:
	if _puff_mesh == null:
		_puff_mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("card", Vector2.ONE)
	return _puff_mesh


static func shimmer_mat() -> ShaderMaterial:
	if _shimmer == null:
		_shimmer = ShaderMaterial.new()
		_shimmer.shader = preload("res://shaders/world/shimmer.gdshader")
		_shimmer.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	return _shimmer


## The jet's roar: a loop while it fires, louder with its thrust.
var _roar: AudioStreamPlayer


func _jet_sound(delta: float) -> void:
	if _headless():
		return
	var want := -60.0
	if jetting:
		want = -8.0 if velocity.dot(up()) > 0.5 else -13.0
	if _roar == null:
		if not jetting:
			return
		var takes: Array = Sfx.takes("space/afterburner")
		if takes.is_empty():
			return
		var st: AudioStream = takes[0]
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			st.loop = true
		_roar = AudioStreamPlayer.new()
		_roar.stream = st
		_roar.bus = Sfx.BUS
		_roar.volume_db = -40.0
		add_child(_roar)
		_roar.play()
	_roar.volume_db = move_toward(_roar.volume_db, want, delta * (90.0 if jetting else 45.0))
	if _roar.volume_db <= -55.0 and not jetting:
		_roar.queue_free()
		_roar = null


## The soles' flames with the thrust; the body leaning into its flight across.
func _thrust_step(delta: float, go: Vector3) -> void:
	var k := 0.0
	if jetting:
		k = 1.0 if velocity.dot(up()) > 0.5 or jet_level >= JET.size() - 1 else 0.6
	for e in _plumes:
		if not is_instance_valid(e[0]) or not is_instance_valid(e[1]):
			continue   # (made again: its old plumes gone)
		var holder: Node3D = e[0]
		holder.visible = k > 0.0
		if k > 0.0:
			var th: Vector3 = (load("res://scripts/world/life/more_clips.gd") as GDScript).call("thrust", "fx_thrust_boots", k)   # (the jet boots clip saved in the Animation editor: width, brightness, length; ONE - today's)
			holder.scale = Vector3(th.x, (0.6 + k * (0.8 + 0.25 * sin(Time.get_ticks_msec() * 0.03))) * th.z, th.x)
			if not _headless():
				(e[1] as MeshInstance3D).set_instance_shader_parameter("level", (0.8 + k) * th.y)
				(e[2] as MeshInstance3D).set_instance_shader_parameter("level", (0.6 + k * 0.5) * th.y)
	if _model:
		var lean := 0.85 * (1.0 - exp(-go.length() / 15.0)) if jetting else 0.0   # (into the way it flies: a little at a drift, laid well over at speed)
		if diving and deck == null and velocity.length() > 0.3:
			lean = clampf(-atan2(velocity.dot(up()), maxf(go.length(), 0.6)), -1.25, 1.25)   # (under water: along the way it swims, down or up)
		var cur := _model.get_meta("lean", 0.0) as float
		var lv := _model.get_meta("lean_v", 0.0) as float   # (eased in and out, as a weight swings: a spring just short of overshooting)
		var dl := minf(delta, 0.05)
		lv += ((lean - cur) * 20.0 - lv * 8.0) * dl
		cur += lv * dl
		_model.set_meta("lean_v", lv)
		_model.set_meta("lean", cur)
		var b := Basis(Vector3.RIGHT, -cur) * Basis(Vector3.BACK, _bank(dl, go)) * Basis(Vector3.UP, PI)
		var crawl: Transform3D = (load(CRAWL) as GDScript).call("model_pose", self, delta)   # (climbing: laid along the surface)
		_model.transform = crawl * Transform3D(b, Vector3(0, 1.0, 0) - b * Vector3(0, 1.0, 0) + Vector3(0, _step_ease(delta), 0))
		_climb_ik()


## Leaned into a turn (rad, + to its left): flying well over, running a little - from how fast the way it faces comes round.
func _bank(delta: float, go: Vector3) -> float:
	var was: Vector3 = _model.get_meta("bank_f", facing)
	_model.set_meta("bank_f", facing)
	var turn := was.signed_angle_to(facing, up()) / maxf(delta, 0.001) if was.length() > 0.5 and facing.length() > 0.5 else 0.0
	var want := 0.0
	if jetting:
		want = clampf(turn * 0.16 * clampf(go.length() / 6.0, 0.0, 1.0), -0.5, 0.5)
	elif swimming or diving:
		want = clampf(turn * 0.22 * clampf(go.length() / 1.5, 0.0, 1.0), -0.55, 0.55)   # (a swimmer rolls into its turn)
	elif on_ground and go.length() > 2.0 and str(get_meta("stance", "stand")) == "stand":
		want = clampf(turn * go.length() * 0.008, -0.14, 0.14)
	var k := lerpf(float(_model.get_meta("bank", 0.0)), want, 1.0 - exp(-delta * (3.5 if jetting else 6.0)))
	_model.set_meta("bank", k)
	return k


## A ramp's half width if deck-local `l` is on its outer part (past the hull's door - over the ground), else 0.
func _ramp_hw(d: Node3D, l: Vector3) -> float:
	if not d.has_method("on_ramp"):
		return 0.0
	var hw := 0.0
	if d.has_method("ramp_half_w"):
		hw = float(d.call("ramp_half_w"))
	elif d.get("ramp_hw") != null:
		hw = float(d.get("ramp_hw"))
	if hw <= 0.0 or not d.on_ramp(Vector3(0.0, l.y, l.z)):
		return 0.0
	return hw


## The hands and feet put on the surface while climbing (ClimbIK, the skeleton's last modifier - made when missing).
func _climb_ik() -> void:
	if arms == null or not is_instance_valid(arms):
		return
	var sk := arms.get_parent()
	if sk == null or sk.get_node_or_null("ClimbIK") != null:
		return
	var ik: Node = (load("res://scripts/world/player/climb_ik.gd") as GDScript).new()
	ik.name = "ClimbIK"
	ik.set_meta("walker", self)
	sk.add_child(ik)


## The body eased over a stair's steps: the feet taken up (or down) a step in one frame, the model left a little behind
## and caught up in about a tenth of a second - a smooth climb, not a hop a step. Measured in the frame it stands in (the
## deck, else the planet's centre: the floating origin never read as a step); on the ground only - a jump, a fall as
## they are; a move of over 2 m (a teleport, boarding) at once. Metres along the model's up; its state in metas.
func _step_ease(delta: float) -> float:
	var ref: Node3D = deck if deck != null and is_instance_valid(deck) else (planet if planet != null and is_instance_valid(planet) else null)
	if ref == null:
		set_meta("step_ease", 0.0)
		return 0.0
	var lp := ref.to_local(global_position)
	var hgt := lp.y if ref == deck else lp.length()
	var lag := float(get_meta("step_ease", 0.0))
	if has_meta("step_ease_ref") and get_meta("step_ease_ref") == ref:
		var dh := hgt - float(get_meta("step_ease_h", hgt))
		if absf(dh) > 2.0 or not on_ground:
			lag = 0.0 if absf(dh) > 2.0 else lag
		else:
			lag = clampf(lag - dh, -0.45, 0.45)
	else:
		lag = 0.0
	lag *= exp(-delta * 12.0)
	set_meta("step_ease_ref", ref)
	set_meta("step_ease_h", hgt)
	set_meta("step_ease", lag)
	return lag


## The shield's bubble round the body: shown for a moment where a hit lands (walker_shield.gdshader -
## a hex lattice lit round the hit, a ripple out from it), all of it flaring red as it gives out.
const SHIELD_SHOW := 0.45        # s a hit's shimmer lasts
var _bubble: MeshInstance3D
var _bubble_t := 9.0


func _shield_hit(from: Variant, broke: bool) -> void:
	if _headless():
		return
	if broke:
		Sfx.play("space/hazard_zap", -4.0, 0.06)   # (the shield down: its crackle)
	else:
		Sfx.play("space/hit_shield", -8.0, 0.08)
	if _bubble == null:
		_bubble = MeshInstance3D.new()
		_bubble.name = "Shield"
		_bubble.mesh = shield_mesh()
		_bubble.material_override = shield_mat()
		_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bubble.position = Vector3(0, 0.98, 0)
		_bubble.scale = Vector3(0.62, 1.12, 0.62)
		add_child(_bubble)
	var at: Vector3 = global_position - global_basis.z
	if from is Vector3:
		at = from
	elif from is Node3D and is_instance_valid(from):
		at = (from as Node3D).global_position
	var way := _bubble.global_basis.inverse() * (at - _bubble.global_position)
	_bubble.set_instance_shader_parameter("hit_dir", way.normalized() if way.length() > 0.01 else Vector3.BACK)
	_bubble.set_instance_shader_parameter("broke", 1.0 if broke else 0.0)
	_bubble.set_instance_shader_parameter("age", 0.0)
	_bubble_t = 0.0
	_bubble.visible = true


func _shield_step(delta: float) -> void:
	if _bubble == null or not _bubble.visible:
		return
	_bubble_t += delta
	var a := _bubble_t / SHIELD_SHOW
	_bubble.set_instance_shader_parameter("age", a)
	_bubble.visible = a < 1.0


static var _shield_mesh: Mesh
static var _shield_mat: ShaderMaterial


static func shield_mesh() -> Mesh:
	if _shield_mesh == null:
		_shield_mesh = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).call("ball", 1.0, 2, 2)   # (ECurve: a cube-sphere cage of 26 points)
	return _shield_mesh


static func shield_mat() -> ShaderMaterial:
	if _shield_mat == null:
		_shield_mat = ShaderMaterial.new()
		_shield_mat.shader = preload("res://shaders/world/walker_shield.gdshader")
	return _shield_mat


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


# --- Equipment: the loadout worn (Gear: weapon, helmet, armour, arm guards, energy shield - EquipRig) ---------------

## The rifle's interval (Gear's laser rifle): FIRE_EVERY / BOLT_DAMAGE are its, in 3D - other guns scaled from it.
const RIFLE_INTERVAL := 0.22
const RIFLE_DAMAGE := 14.0
## Blows: their damage in 3D (Gear's x this - about as much a second as the rifle's bolts, on all they catch).
const BLOW_K := 1.66
const BLOW_AT := 0.45            # (the share of the blow's clip in when it lands)
const EQUIP_RIG := preload("res://scripts/world/models/equip_rig.gd")


## The loadout worn (the player's - Gear's default with none).
func loadout() -> Dictionary:
	var d: Node = CosmosGame.data
	return d.loadout if d != null and is_instance_valid(d) and d.get("loadout") is Dictionary else Gear.DEFAULT_LOADOUT


## The weapon in hand's stats (Gear.weapon_stats).
func weapon() -> Dictionary:
	if not has_meta("equip_w"):
		set_meta("equip_w", Gear.weapon_stats(str(loadout().get("weapon", Gear.DEFAULT_LOADOUT["weapon"]))))
	return get_meta("equip_w")


## A labrys or a spear in hand: blows, not shots.
func melee() -> bool:
	return bool(weapon().get("melee", false))


## Its health with its armour on.
func max_hp() -> float:
	return MAX_HP + float((get_meta("equip_fx", {}) as Dictionary).get("max_hp", 0.0))


## Whether the merged rifle is left out (another weapon in hand: its own model, EquipmentLook's).
func _rifle_hidden() -> bool:
	return EQUIP_RIG.LOOK.has_look(Gear.kind_of(str(loadout().get("weapon", ""))))


## The loadout's pieces on its body (EquipRig: on its bones, in the body's own material).
func _dress() -> void:
	if _model == null:
		return
	var lo := loadout()
	var items := []
	for s in ["weapon", "helmet", "arms", "shield"]:
		if str(lo.get(s, "")) != "":
			items.append(str(lo[s]))
	var body: MeshInstance3D = _model.find_child("Body", true, false)
	EQUIP_RIG.dress(_model, "player", items, body.get_surface_override_material(0) if body else null, self, {"sling": melee()})
	_hand_grip()
	set_meta("equip_sig", _equip_sig())
	set_meta("rifle_hide", str(["gear:rifle"] if _rifle_hidden() else []))
	if arms and melee():
		arms.set_meta("gun_scale", 1.0)   # (a blade isn't folded away: held, or slung on the back - EquipNode)


## Its hands closed on what they hold (hand_grip.gd, on its skeleton - made when missing).
func _hand_grip() -> void:
	if _model:
		load("res://scripts/world/player/hand_grip.gd").ensure(_model.find_child("Skeleton3D", true, false))


## What's worn, as a signature (a change: dressed again).
func _equip_sig() -> String:
	var lo := loadout()
	var parts := []
	for s in Gear.LOADOUT:
		parts.append(str(lo.get(s, "")))
	return ",".join(parts) + "@%d" % EQUIP_RIG.stamp()


## (Twice a second) The loadout looked at: changed - its stats read again, its pieces put on (the body made again
## when the rifle comes or goes - merged on a worker first: no hitch).
func _equip_watch(delta: float) -> void:
	var t := float(get_meta("equip_t", 0.0)) - delta
	set_meta("equip_t", t)
	if t > 0.0:
		return
	set_meta("equip_t", 0.5)
	_hand_grip()
	var sig := _equip_sig()
	if has_meta("equip_fx") and sig == str(get_meta("equip_sig", "")):
		return
	var lo := loadout()
	set_meta("equip_w", Gear.weapon_stats(str(lo.get("weapon", Gear.DEFAULT_LOADOUT["weapon"]))))
	var fx := Gear.loadout_effects(lo)
	set_meta("equip_fx", fx)
	max_shield = MAX_SHIELD + float(fx.get("shield_capacity", 0.0))
	shield = minf(shield, max_shield)
	hp = minf(hp, max_hp())
	if _model == null:
		set_meta("equip_sig", sig)
		return
	var hide: Array = ["gear:rifle"] if _rifle_hidden() else []
	if str(get_meta("rifle_hide", "[]")) == str(hide):
		_dress()   # (the same body: only the pieces again)
		return
	var key := "player" + ("|" + ",".join(hide) if not hide.is_empty() else "")
	if not CosmosModels._meshes.has(key) and not _headless():
		# (the body without - or with - the rifle merged on a worker first; dressed when it's done)
		if not has_meta("equip_task"):
			var box := [null]
			var ps := Stage3D._scene("player")
			Stage3D.info("player")
			set_meta("equip_box", box)
			set_meta("equip_task", WorkerThreadPool.add_task(func(): box[0] = CosmosModels.premerge(ps, "player", hide), false, "CosmosWalker: its weapon"))
		var tk := int(get_meta("equip_task"))
		if not WorkerThreadPool.is_task_completed(tk):
			set_meta("equip_t", 0.05)
			remove_meta("equip_fx")   # (looked at again soon)
			return
		WorkerThreadPool.wait_for_task_completion(tk)
		CosmosModels.keep("player", (get_meta("equip_box") as Array)[0], hide)
		remove_meta("equip_task")
		remove_meta("equip_box")
	# (the body again, the rifle in or out - then dressed: _make_model; its merges kept, not forgotten as remodel's)
	if _model:
		_model.queue_free()
		remove_child(_model)
	_model = null
	_anim = null
	arms = null
	_clip = ""
	gun_state = "slung"
	_make_model()


## A blow begun: the arms' clip (the weapon's - Gear "clip": a spear's thrust, a labrys's sweep) over the legs,
## the weapon in the hand (EquipNode), its hit when the clip's BLOW_AT in.
func _strike_start() -> void:
	var clip := str(weapon().get("clip", "cross"))
	set_meta("strike_t", 0.0)
	set_meta("strike_hit", false)
	if arms:
		arms.play(clip, 0.0, 0.08)
		arms.aim_k = 0.0
	if not _headless():
		Sfx.play("skill/whoosh", -6.0, 0.1)
	if cosmos and cosmos.has_method("aim_soft"):
		var u := up()
		var to: Vector3 = (cosmos.aim_soft()[1] as Vector3) - global_position
		var flat := to - u * to.dot(u)
		if flat.length() > 0.5:
			_aim_flat = flat.normalized()


## A blow's course each frame: the clip played at the weapon's pace, the hit dealt once (Cosmos.walker_strike),
## then the fighting stance held while the weapon's out (_gun_t), then let go of - the weapon back on the back.
func _strike_step(delta: float) -> void:
	_shot_t += delta
	gun_state = "slung"
	if arms == null:
		if has_meta("strike_t"):
			remove_meta("strike_t")
			if cosmos and cosmos.has_method("walker_strike"):
				cosmos.walker_strike(self)
		return
	arms.set_meta("gun_scale", 1.0)
	if has_meta("strike_t"):
		var len := maxf(arms.length(), 0.05)
		var pace := maxf(1.0, len / maxf(0.2, float(weapon()["interval"]) * 0.9))
		var t := float(get_meta("strike_t")) + delta * pace
		set_meta("strike_t", t)
		arms.step(delta, pace)
		arms.weight = move_toward(arms.weight, 1.0, delta * 14.0)
		if not bool(get_meta("strike_hit")) and t >= len * BLOW_AT:
			set_meta("strike_hit", true)
			if cosmos and cosmos.has_method("walker_strike"):
				cosmos.walker_strike(self)
		if arms.done():
			remove_meta("strike_t")
			arms.play("guard", 0.0, 0.15)   # (the stance held, the weapon up)
		return
	var hold := _gun_t > 0.0 and not carrying and _hands == "" and not swimming and not diving and seat.is_empty()
	if hold:
		arms.step(delta)
	arms.weight = move_toward(arms.weight, 1.0 if hold else 0.0, delta * (6.0 if hold else 3.0))


## Back on its feet (beside the ship), whole.
func revive(at: Vector3) -> void:
	load("res://scripts/world/life/ragdoll.gd").stop(self)   # (up from where it lay: the animation back)
	downed = false
	hp = max_hp()
	shield = max_shield
	velocity = Vector3.ZERO
	global_position = at
	_clip = ""
	_play("idle")


## Metres from its feet to the ground below (tests, the HUD).
func height_above_ground() -> float:
	if deck:
		var l := deck.to_local(global_position)
		return l.y - float(deck.floor_y(l))
	var local := planet.to_local(global_position)
	return local.length() - planet.radius - floor_at(local)
