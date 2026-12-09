class_name TownLamps
extends Node3D
## The towns' lamps (CosmosTown) and their light by night.
## Built with the town (on its worker, into its one mesh - the building shader's
## slots): lamp posts along its streets (TownStreets) and by its gates, round
## the landing field; wall lamps by its doors; oil lamps hung in the palace's
## colonnade; braziers at the palace's gates, by the altar in its court and
## before the shrine - each empire its own way:
##   Minoa - a red column wider at the top on a plinth painted with running
##     spirals, the black cushion capital, a bronze lamp bowl - or horns of
##     consecration on it and an oil lamp hung from a bronze arm;
##   Athens - a slim white marble Doric post on a plinth with the meander, a
##     bronze tripod lamp on it;
##   Sparta - a grey limestone pillar on a crimson base, the lambda band, a
##     bronze shield hung on it, a bronze fire basket on top;
##   Mycenae - a red column on a block of cyclopean stone, gold bands, rosettes,
##     a gold bowl;
##   Ionia - a slim lapis column under gold volutes, egg and dart, a gold lantern;
##   the Cyclades - a whitewashed pillar with blue bands, a little lantern under
##     a blue dome.
## Their flames (the shader's slot FLAME: lit from within, swaying) burn by
## night and dusk only - the town's `lamp_lit` (an instance parameter on its
## meshes: 0 by day, 1 by night, from its sun's height - night_of), sunk into
## their bowls by day. Their light: the nearest POOL of them round the camera
## lit by real lights (a few OmniLight3Ds reused, no shadows, each fading in
## and out as it's handed from lamp to lamp), the rest by a glow on the ground
## under each (the town's LampPools mesh: soft discs, added on, fading out near
## the camera where the real lights take over). Indoors, in your ship or under
## the ground none (no light through the walls).
##   TownLamps.of(cosmos)            # the light pool (Cosmos makes it)
##   TownLamps.place(b, kind, emp)   # (CosmosTown._make, on its worker) -> {lamps, pools}
##   TownLamps.night_of(town)        # 0 day .. 1 night

const BRONZE := 13              # (the building shader's slots: a lamp's metal, its flame)
const FLAME := 14
const POOL := 12                # real lights at most
const RANGE := 14.5             # m: their reach
const ENERGY := 3.6
const LIGHT_COLOR := Color(1.0, 0.66, 0.36)   # (an oil flame's: warm)
const NEAR_FAR := Vector2(30.0, 42.0)   # m: a real light fades out between these from the camera (the glows on the ground fade in)
const STEP := 13.0              # m between a street's lamps
const TICK := 0.25              # s between picks
const POOL_GLOW := 0.26         # the ground glows' strength (of the light's colour, added)
const POOL_NEAR := 0.3          # what's kept of a lamp's glow near the camera (its real light, if it has one, on top; a lamp past the pool not dark)
## The lamps' metal, the empire's: [colour, roughness].
const METAL := {"minoa": [[0.66, 0.43, 0.22], 0.36], "athens": [[0.7, 0.5, 0.27], 0.34], "sparta": [[0.52, 0.34, 0.18], 0.42],
	"mycenae": [[0.95, 0.74, 0.32], 0.3], "ionia": [[0.93, 0.76, 0.38], 0.3], "cyclades": [[0.62, 0.42, 0.24], 0.38],
	"": [[0.6, 0.42, 0.24], 0.4], "pirates": [[0.32, 0.29, 0.26], 0.5], "dungeon": [[0.5, 0.36, 0.2], 0.45], "cave": [[0.5, 0.36, 0.2], 0.45]}
## Lamp kinds (a lamp's [1]): its ground glow's radius.
enum { POST, SCONCE, HANG, BRAZIER }
const GLOW_R := [10.0, 6.0, 6.5, 8.5]
## Lit windows (the building shader's slot WINDOW_LIT: lamplight within, by night - folded away by day): of the
## windows (CosmosTown's builder notes them - window), how many have a lamp burning behind them; a ground floor's
## spills a glow onto the street (SPILL_R m across, its share of a lamp's).
const WINDOW_LIT := 25
const WINDOW_SHARE := {"city": 0.62, "village": 0.5}
const SPILL_R := 3.6
const SPILL := 0.55

const WALL_T := 0.3

## Their properties (AssetProps: Morpheas's sliders; the defaults the lamps as the game places them) - where they
## stand (STREETS, GATES, FIELD: the asset's own), and each kind's look (POSTS, BRAZIERS, HANGING, FLAMES, SCONCES: its
## parts'). A town shares them (CosmosTown: the same keys - its lamps the same parts).
const STREETS := ["Streets", [
	["lamp_step", 1.0, 0.4, 3.0, "How far apart the lamp posts along the streets stand (x their own 13 m)."],
	["lamp_offset", 0.0, -0.5, 3.0, "How far out from the paving's edge they stand (m more than their own)."],
	["lamp_sides", 0, ["the design's own", "both sides", "one side, by turns"], "Which sides of the streets have them: the main streets both, the others by turns - or every street alike."],
	["horned_share", 0.4, 0.0, 1.0, "How many of the Minoan posts carry horns of consecration and a hung lamp (of them)."],
]]
const GATES := ["Gates", [
	["gate_lamps", 0, ["a post either side", "none"], "The posts either side of each street's end, at the town's gates."],
	["gate_spread", 1.0, 0.3, 3.0, "How far apart the gates' posts stand (x their own)."],
]]
const FIELD := ["Landing field", [
	["field_lamps", 3, 0, 6, "The posts along each of the landing field's three outer sides."],
	["field_reach", 0.0, -6.0, 12.0, "How far out from the field's middle they stand (m more than their own)."],
]]
const PROPS := [STREETS, GATES, FIELD]

## A lamp post's look (any empire's - post; HORNED: the Minoans' horned posts').
const POST_LOOK := [
	["Post", [
		["post_style", 0, ["the empire's own", "Minoan", "Athenian", "Spartan", "Mycenaean", "Ionian", "Cycladic"], "Whose lamp posts they are: the town's empire's, or another's."],
		["post_height", 1.0, 0.5, 2.0, "How tall the posts stand (x their own)."],
		["post_lean", 0.0, -20.0, 20.0, "The posts leaning over (degrees): old and settled."],
		["post_segments", 8, 4, 16, "How round the columns are: their sides."],
		["post_flames", 1.0, 0.3, 2.5, "The posts' flames' size (x their own)."],
		["post_paint", 0, ["the design's own", "red", "white", "black", "stone"], "What the Aegean columns' shafts are painted."],
	]],
	["Plinth", [
		["plinth_width", 1.0, 0.5, 2.0, "The plinths' width (x their own)."],
		["plinth_height", 1.0, 0.3, 2.5, "How tall the plinths stand (x their own)."],
		["plinth_flare", 1.0, 0.0, 6.0, "How far the plinths' feet reach out (x their own)."],
		["cornice", 1.0, 0.0, 6.0, "How far the plinths' cornices reach out (x their own)."],
	]],
	["Column", [
		["column_radius", 1.0, 0.4, 2.5, "The columns' thickness (x their own)."],
		["column_taper", 1.0, 0.6, 1.6, "How much wider at the top the columns are (x their own)."],
		["capital_size", 1.0, 0.5, 2.0, "The columns' cushion capitals and blocks (x their own)."],
	]],
	["Lamp", [
		["bowl_size", 1.0, 0.4, 2.5, "The lamp bowls on the posts (x their own)."],
		["lamp_rise", 0.0, -0.3, 1.0, "The bowls raised over the posts' tops (m)."],
	]],
]
const HORNED := ["Horned posts", [
	["arm_reach", 1.0, 0.3, 2.5, "How far out the horned posts' bronze arms reach with their hung lamps (x their own)."],
	["horns_size", 1.0, 0.4, 2.5, "The horns of consecration on the horned posts (x their own)."],
]]
const POSTS := POST_LOOK + [HORNED]

## A brazier's look (brazier).
const BRAZIERS := [
	["Stand", [
		["brazier_style", 0, ["the empire's own", "Minoan", "Athenian", "Spartan", "Mycenaean", "Ionian", "Cycladic"], "Whose braziers they are: the town's empire's, or another's."],
		["brazier_height", 1.0, 0.5, 2.5, "How tall the braziers stand (x their own)."],
		["brazier_width", 1.0, 0.5, 2.0, "How wide they are (x their own)."],
		["brazier_foot", 1.0, 0.5, 2.0, "Their stands' feet (x their own)."],
		["brazier_waist", 1.0, 0.4, 2.5, "Their stands' waists (x their own)."],
		["brazier_rim", 1.0, 0.5, 2.0, "Their stands' tops under the bowl (x their own)."],
		["brazier_segments", 12, 4, 24, "How round their stands are: their sides."],
		["brazier_ring", 0.0, 0.0, 0.1, "A bronze ring round each stand's waist (m thick; 0 none)."],
		["brazier_base", 0.0, 0.0, 0.8, "A stone base under each (m tall; 0 none)."],
		["brazier_lean", 0.0, -20.0, 20.0, "The braziers leaning over (degrees)."],
		["brazier_sink", 0.0, 0.0, 0.3, "How far they've sunk into the ground (m)."],
		["brazier_spread", 1.0, 0.5, 2.5, "How far apart the braziers by the gates, the altar and the shrine stand (x their own)."],
	]],
	["Fire", [
		["brazier_bowl", 1.0, 0.4, 2.0, "Their fire bowls (x their own)."],
		["brazier_bowl_depth", 1.0, 0.3, 2.5, "How deep their bowls are (x their own)."],
		["brazier_bowl_flare", 1.0, 0.6, 1.8, "How wide their bowls' rims open (x their own)."],
		["brazier_flames", 1.0, 0.3, 2.5, "Their fires' size (x their own)."],
	]],
]

## An oil lamp hung from a ceiling's look (hang), and where the palace's hang.
const HANGING := [
	["Chain", [
		["chain_length", 1.0, 0.2, 3.0, "How long the lamps' chains are (x their own)."],
		["chain_thickness", 1.0, 0.5, 4.0, "How thick the chains are (x their own)."],
		["hang_chains", 1, 1, 4, "How many chains each lamp hangs from (more: to its rim)."],
		["rose_size", 1.0, 0.3, 3.0, "The bronze rose under each lamp's chain (x its own)."],
		["hang_segments", 8, 4, 16, "How round the roses are: their sides."],
		["hang_twist", 0.0, 0.0, 90.0, "Each lamp turned on its chain (degrees)."],
		["hang_sway", 0.0, -25.0, 25.0, "Each lamp swung on its chain (degrees)."],
	]],
	["Lamp", [
		["hang_bowl", 1.0, 0.4, 2.5, "The hung lamps' bowls (x their own)."],
		["hang_bowl_depth", 1.0, 0.3, 2.5, "How deep the bowls are (x their own)."],
		["hang_bowl_flare", 1.0, 0.6, 1.8, "How wide the bowls' rims open (x their own)."],
		["hanging_flames", 1.0, 0.3, 2.5, "Their flames' size (x their own)."],
	]],
	["In the palace", [
		["hanging_count", 5, 1, 9, "How many lamps hang in the palace's colonnade."],
		["hanging_spacing", 1.0, 0.5, 1.5, "How far apart they hang (x their own)."],
		["hang_inset", 1.0, 0.5, 2.0, "How far in from the colonnade's front they hang (x their own)."],
		["hang_height", 0.0, -0.8, 0.4, "How high they hang (m over their own)."],
	]],
]

## A flame's look (flame): every lamp's.
const FLAMES := [
	["Shape", [
		["flame_width", 1.0, 0.3, 2.5, "The flames' width (x their own)."],
		["flame_height", 1.0, 0.3, 2.5, "How tall the flames burn (x their own)."],
		["flame_sides", 0, -3, 10, "Sides added round each flame (under 0 fewer)."],
		["flame_rings", 0, 0, 3, "Rings added between each two up each flame (smoother)."],
		["flame_base", 1.0, 0.3, 1.6, "The flames' feet (x their own)."],
		["flame_belly", 1.0, 0.3, 1.6, "The flames' bellies (x their own)."],
		["flame_neck", 1.0, 0.2, 2.0, "The flames' necks, near their tips (x their own)."],
		["flame_tip", 0.0, 0.0, 0.6, "The flames' tips blunted (of their width)."],
		["flame_waist", 1.0, 0.5, 1.6, "How high up the flames their bellies are (x their own)."],
		["flame_flare", 1.0, 0.6, 1.25, "How high up the flames their necks are (x their own)."],
	]],
	["Motion", [
		["flame_lift", 0.0, -0.1, 0.5, "The flames raised off their bowls (m)."],
		["flame_lean_x", 0.0, -0.5, 0.5, "The flames' tips blown along x (of their height)."],
		["flame_lean_z", 0.0, -0.5, 0.5, "The flames' tips blown along z (of their height)."],
		["flame_twist", 0.0, -180.0, 180.0, "The flames twisted up their height (degrees at the tip)."],
		["flame_wobble", 0.0, 0.0, 0.3, "The flames' rings shaken from side to side (of their width)."],
	]],
]

## A wall lamp's look (sconce), and how many doors have them.
const SCONCES := [
	["Plate", [
		["sconce_plate", 1.0, 0.4, 3.0, "The plates the wall lamps are fixed on (x their own)."],
		["sconce_plate_depth", 1.0, 0.3, 4.0, "How far the plates stand off the wall (x their own)."],
		["sconce_paint", 0, ["the empire's own", "red", "white", "bronze", "black"], "What the plates are painted."],
		["sconce_bracket", 0.0, 0.0, 0.5, "A bracket under each plate (m tall; 0 none)."],
		["sconce_height", 0.0, -0.8, 0.8, "How high on the wall they're fixed (m over their own)."],
		["sconce_out", 1.0, 0.3, 3.0, "How far from the doorway's side they're fixed (x their own)."],
	]],
	["Arm", [
		["sconce_reach", 1.0, 0.3, 2.5, "How far out their bronze arms reach (x their own)."],
		["sconce_rise", 1.0, 0.0, 3.0, "How far up the arms curve (x their own)."],
		["sconce_arm", 1.0, 0.4, 3.0, "How thick the arms are (x their own)."],
		["sconce_bowl", 1.0, 0.4, 2.5, "The wall lamps' bowls (x their own)."],
		["sconce_bowl_depth", 1.0, 0.3, 2.5, "How deep their bowls are (x their own)."],
		["sconce_flames", 1.0, 0.3, 2.5, "Their flames' size (x their own)."],
		["sconce_turn", 0.0, -60.0, 60.0, "The lamps turned on the wall (degrees)."],
	]],
	["Doors", [
		["sconce_share", 0.9, 0.0, 1.0, "How many of the houses' doors have a wall lamp (of them)."],
		["sconce_sides", 0, ["the design's own", "both sides", "one side"], "Either side of a door: the public buildings' both, the houses' one - or every door alike."],
	]],
]

## Its parts (AssetParts): each lamp its own (a post, a brazier, a hung lamp - "posts#3"), each flame its own on it.
const PARTS := [
	["posts", "Lamp posts", "Town lamps", POSTS],
	["braziers", "Braziers", "Town lamps", BRAZIERS],
	["hanging", "Hung lamps", "Town lamps", HANGING],
	["flames", "Flames", "Town lamps", FLAMES],
]
const STYLES := ["", "minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]   # (post_style's: 0 the town's own)

static var _pool_mat: ShaderMaterial
static var test_night := -1.0   # (tests: the night forced, 0..1; < 0 the sun's)

var cosmos: Node
var focus_at := Vector3.INF     # (tests: the lamps lit round here, not the camera)
var _lights: Array = []         # [OmniLight3D, key ("" free), target energy]
var _t := 0.0


## The Cosmos's lamp light (made as its child the first time).
static func of(c: Node) -> TownLamps:
	var n := c.get_node_or_null("TownLamps") as TownLamps
	if n == null:
		n = load("res://scripts/world/life/town_lamps.gd").new()
		n.name = "TownLamps"
		n.cosmos = c
		c.add_child(n)
	return n


## How dark it is at a town: 0 the sun well up .. 1 it's set (lit from a little before sunset to a little after sunrise).
static func night_of(t: Node3D) -> float:
	if test_night >= 0.0:
		return test_night
	var pl = t.get("planet")
	if pl == null or not is_instance_valid(pl):
		return 0.0
	var e: float = t.global_basis.y.normalized().dot((pl as CosmosPlanet).sun_dir)
	return 1.0 - smoothstep(-0.07, 0.1, e)


## The ground glows' material (shared; CosmosWarm draws it at the title).
static func pool_material() -> ShaderMaterial:
	if _pool_mat == null:
		_pool_mat = ShaderMaterial.new()
		_pool_mat.shader = load("res://shaders/world/lamp_pool.gdshader")
	_pool_mat.set_shader_parameter("glow", LIGHT_COLOR)   # (set each time: a live reload's new values reach the shared one)
	_pool_mat.set_shader_parameter("near_far", NEAR_FAR - Vector2(8.0, 2.0))
	_pool_mat.set_shader_parameter("strength", POOL_GLOW)
	_pool_mat.set_shader_parameter("near_keep", POOL_NEAR)
	return _pool_mat


# --- The light by night -------------------------------------------------------------------

func _process(delta: float) -> void:
	if cosmos == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = TICK
		_pick()
	for L in _lights:
		var o: OmniLight3D = L[0]
		if not is_instance_valid(o):
			continue
		o.light_energy = move_toward(o.light_energy, float(L[2]), delta * ENERGY * 2.5)
		var on := o.light_energy > 0.004
		if o.visible != on:
			o.visible = on
		if not on and float(L[2]) <= 0.0:
			L[1] = ""


## The nearest lamps of the towns about you (the camera; `at`: there instead) lit -
## their towns' glow set by their night.
func _pick(at := Vector3.INF) -> void:
	_lights = _lights.filter(func(L): return is_instance_valid(L[0]))   # (their world gone: gone with it)
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	var towns: Dictionary = cosmos.get("_towns") if cosmos.get("_towns") != null else {}
	if at == Vector3.INF:
		at = focus_at
	var f: Vector3 = at if at != Vector3.INF else (cam.global_position if cam else Vector3.INF)
	var dark := _shut_in()
	var cands: Array = []
	for pl in towns:
		for t in towns[pl]:
			if t == null or not is_instance_valid(t) or not t.built:
				continue
			var lit := night_of(t)
			t.set_lit(lit)
			if lit <= 0.01 or dark or f == Vector3.INF or (t.lamps as Array).is_empty():
				continue
			var lf: Vector3 = t.to_local(f)
			if absf(lf.x) > float(t.site["r"]) + NEAR_FAR.y or absf(lf.z) > float(t.site["r"]) + NEAR_FAR.y or absf(lf.y) > 80.0:
				continue
			var lamps: Array = t.lamps
			for i in lamps.size():
				var p: Vector3 = lamps[i][0]
				var d2 := p.distance_squared_to(lf)
				if d2 < NEAR_FAR.y * NEAR_FAR.y:
					cands.append([d2, t, i, lit])
	var rd = cosmos.get_node_or_null("Roads")   # (and the bridges' lamps: CosmosRoads.lamps_near - [d2, null, key, lit, where, its planet])
	if rd and rd.has_method("lamps_near") and not dark and f != Vector3.INF:
		for e in rd.lamps_near(f, NEAR_FAR.y):
			cands.append([(e[1] as Vector3).distance_squared_to(f), null, e[0], e[2], e[1], e[3]])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	cands.resize(mini(cands.size(), POOL))
	var want := {}
	for c in cands:
		want[str(c[2]) if c[1] == null else "%d:%d" % [(c[1] as Node).get_instance_id(), c[2]]] = c
	for L in _lights:   # (those lit on: their targets; the rest fade out, then free)
		var c = want.get(L[1])
		if c == null:
			L[2] = 0.0
			continue
		want.erase(L[1])
		L[2] = _energy(c)
	for k in want:
		var c: Array = want[k]
		var L = null
		for M in _lights:
			if M[1] == "" or (float(M[2]) <= 0.0 and (M[0] as OmniLight3D).light_energy < 0.05):
				L = M
				break
		if L == null:
			if _lights.size() >= POOL + 2:
				continue
			L = [_new_light(), "", 0.0]
			_lights.append(L)
		var o: OmniLight3D = L[0]
		if c[1] == null:   # (a bridge's)
			var bh = c[5]
			if bh == null or not is_instance_valid(bh):
				continue
			if o.get_parent() != bh:
				if o.get_parent():
					o.reparent(bh, false)
				else:
					(bh as Node).add_child(o)
			o.light_energy = 0.0
			o.global_position = c[4]
			L[1] = k
			L[2] = _energy(c)
			continue
		var t: CosmosTown = c[1]
		var holder: Node3D = t.planet if is_instance_valid(t.planet) else t
		if o.get_parent() != holder:
			if o.get_parent():
				o.reparent(holder, false)
			else:
				holder.add_child(o)
		o.light_energy = 0.0
		o.global_position = t.to_global(t.lamps[c[2]][2])
		L[1] = k
		L[2] = _energy(c)


func _energy(c: Array) -> float:
	var d := sqrt(float(c[0]))
	return ENERGY * float(c[3]) * (1.0 - smoothstep(NEAR_FAR.x, NEAR_FAR.y, d)) * (0.75 if c[1] != null and int((c[1] as CosmosTown).lamps[c[2]][1]) == SCONCE else 1.0)


func _new_light() -> OmniLight3D:
	var o := OmniLight3D.new()
	o.name = "TownLamp"
	o.light_color = LIGHT_COLOR
	o.light_energy = 0.0
	o.omni_range = RANGE
	o.omni_attenuation = 0.9
	o.shadow_enabled = false
	o.light_specular = 0.4
	o.visible = false
	return o


## Indoors (a town's rooms, what you've built), aboard or under the ground: no lamps' light through the walls.
func _shut_in() -> bool:
	if cosmos.get("dungeon") != null:
		return true
	var w = cosmos.get("walker")
	if w == null or not is_instance_valid(w):
		return false
	if w.get("deck") != null:
		return true
	if w.planet and cosmos.has_method("town_at"):
		var t = cosmos.town_at(w.planet, w.global_position)
		if t != null and t.indoors(t.to_local(w.global_position)):
			return true
	var bl = cosmos.get("builds")
	return bl != null and bl.has_method("indoors") and bl.indoors(w.global_position)


func lit_count() -> int:
	return _lights.filter(func(L): return is_instance_valid(L[0]) and (L[0] as OmniLight3D).visible).size()


## The lights wanted lit now: [[OmniLight3D, its target energy]].
func wanted() -> Array:
	return _lights.filter(func(L): return is_instance_valid(L[0]) and float(L[2]) > 0.0).map(func(L): return [L[0], float(L[2])])


# --- Placing them (on the town's worker) -------------------------------------------------

## The town's lamps into its builder `b` (after its buildings - they're placed
## round them): {lamps: [[flame (town-local), kind, light's place]...], pools: mesh arrays (the ground's glows)}.
## Their properties from b.props (b.pv: their defaults the game's); split, each lamp a part of its own (b.use).
static func place(b, kind: String, emp: String) -> Dictionary:
	var lay := CosmosTown.layout(kind)
	var H: float = lay["half"]
	var port: Vector3 = lay["port"]
	var P := _Placer.new(b)
	P.avoid_spots(b.spots)
	for sp in CosmosSandbox.spots():
		P.avoid_spots([port + (sp[1] as Vector3)])
	for cn: Dictionary in b.plan.get("canals", []):
		P.avoid_spots(TownCanal.approaches(cn))   # (no post in the way onto a bridge)
	var out: Array = []
	out.append_array(b.place_lamps)   # (its squares' and canals' own: braziers by a centrepiece, at a bridge's ends)
	var rng: RandomNumberGenerator = b.rng
	# Along the streets: posts every STEP m, the sides taking turns (the main ones both sides) - beside the
	# paving, never on it (a crossing street's either).
	var paved: Array = []
	for s0 in TownStreets.pieces(kind, emp):
		paved.append((s0["r"] as Rect2).grow(0.45))
	var step := STEP * float(b.pv("lamp_step", 1.0))
	var sides_of := int(b.pv("lamp_sides", 0))
	for s in TownStreets.pieces(kind, emp):
		var r: Rect2 = s["r"]
		var ax: int = s["along"]
		var L: float = r.size[ax]
		var n := maxi(1, roundi(L / step))
		var off: float = float(s["w"]) * 0.5 + 0.75 + float(b.pv("lamp_offset", 0.0))
		for k in n:
			var t := (k + 0.5) / n
			var c := r.get_center()
			var at := Vector2(r.position.x + r.size.x * t, c.y) if ax == 0 else Vector2(c.x, r.position.y + r.size.y * t)
			var both: bool = s["main"] if sides_of == 0 else sides_of == 1
			var sides: Array = [-1.0, 1.0] if both else [1.0 if k % 2 == 0 else -1.0]
			for sd in sides:
				var q := at + (Vector2(0, sd * off) if ax == 0 else Vector2(sd * off, 0))
				if paved.any(func(pr: Rect2): return pr.has_point(q)):
					continue   # (on a street's paving - a crossing's: not there)
				_try_post(P, out, Vector3(q.x, 0.04, q.y), emp, rng)
	# By the gates: a post either side of each street's end.
	if int(b.pv("gate_lamps", 0)) == 0:
		for g in TownStreets.gates(kind, emp):
			var at: Vector3 = g["at"] - (g["out"] as Vector3) * 1.2
			var side := Vector3(-(g["out"] as Vector3).z, 0, (g["out"] as Vector3).x)
			for sd in [-1.0, 1.0]:
				_try_post(P, out, at + side * sd * ((maxf(float(g["w"]), CosmosRoads.MAIN_WIDTH) * 0.5 + 1.0) * float(b.pv("gate_spread", 1.0))) + Vector3(0, 0.04, 0), emp, rng)   # (clear of the road coming in too - it's wider)
	# Round the landing field (its three outer sides; its corners have their beacons) - a village's: a city's is a spaceport,
	# lit by its floodlight masts (town_spaceport.gd), its posts would stand before its terminal and its warehouse.
	var fn := int(b.pv("field_lamps", 3)) if kind != "city" else 0
	var fr := 35.6 + float(b.pv("field_reach", 0.0))
	for k in 3:
		for i in fn:
			var f := (i - (fn - 1) * 0.5) * 17.0
			var q: Vector3 = [Vector3(f, 0, -fr), Vector3(f, 0, fr), Vector3(fr, 0, f)][k]
			_try_post(P, out, port + q + Vector3(0, 0.05, 0), emp, rng)
	var spread := float(b.pv("brazier_spread", 1.0))
	if kind == "city":
		# The palace: oil lamps hung in its colonnade, braziers at its gates and by the altar.
		var cx := 18.0
		var cz := 12.0
		for i in int(b.pv("hanging_count", 5)):
			var at := Vector3(-cx + 2.6 * float(b.pv("hang_inset", 1.0)), CosmosTown.STOREY + float(b.pv("hang_height", 0.0)), -cz + 4.0 + i * 4.0 * float(b.pv("hanging_spacing", 1.0)))
			out.append([hang(b, at, emp), HANG, at - Vector3(0, 0.95, 0), Vector3(at.x, 0.08, at.z)])
		for z in [cz + 15.6, -cz - 15.6]:
			for x in [-3.8, 3.8]:
				_try_brazier(P, out, Vector3(x * spread, 0.04, z), emp)
		for x in [-2.8, 2.8]:
			_try_brazier(P, out, Vector3(x * spread, 0.08, 0.0), emp)
	var sh: Vector3 = lay["shrine"]
	for x in [-4.6, 4.6]:
		_try_brazier(P, out, sh + Vector3(x * spread, 0.04, 10.6), emp)
	# By the doors: a wall lamp beside most of them (the palace's, the shrine's, the storehouse's both sides).
	var share := float(b.pv("sconce_share", 0.9))
	var s_sides := int(b.pv("sconce_sides", 0))
	for d in b.doors:
		if d.size() > 2 and float(d[2]) >= 2.0:
			continue   # (a great doorway - a city's temple's, town_temple.gd: lit by its own braziers, no lamp in its opening)
		var p: Vector3 = d[0]
		var n: Vector3 = d[1]
		var side := Vector3(-n.z, 0, n.x)
		var public := absf(p.x) < 36.0 and absf(p.z) < 28.0 and kind == "city"
		public = public or Vector2(p.x - sh.x, p.z - sh.z).length() < 14.0 or Vector2(p.x - (lay["store"] as Vector3).x, p.z - (lay["store"] as Vector3).z).length() < 14.0
		if s_sides > 0:
			public = s_sides == 1
		var sides: Array = [-1.0, 1.0] if public else ([1.0 if rng.randf() < 0.5 else -1.0] if rng.randf() < share else [])
		for sd in sides:
			var at: Vector3 = p + n * (WALL_T * 0.5) + side * sd * (BuildKit.DOOR_W * 0.5 + 0.5 * float(b.pv("sconce_out", 1.0)))
			var fl := sconce(b, at, n, emp)
			out.append([fl, SCONCE, fl + n * 0.35 + Vector3(0, 0.1, 0), Vector3(at.x, p.y - 0.1, at.z) + n * 1.4])
	var lw := _windows(b, kind)   # (lamplight in the windows; on the street under the ground floors')
	return {"lamps": out, "pools": _pools(out, lw[1]), "windows_lit": lw[0]}


static func _try_post(P: _Placer, out: Array, at: Vector3, emp: String, rng: RandomNumberGenerator) -> void:
	if not P.clear_at(at, 0.75):
		return
	var b = P.b
	var hanging := emp in ["minoa", "", "pirates"] and rng.randf() < float(b.pv("horned_share", 0.4))
	var fl := post(b, at, emp, 1 if hanging else 0)
	P.took(at, 0.6)
	out.append([fl, POST, fl + Vector3(0, 0.35, 0), at])


static func _try_brazier(P: _Placer, out: Array, at: Vector3, emp: String) -> void:
	if not P.clear_at(at, 0.6):
		return
	var fl := brazier(P.b, at, emp)
	P.took(at, 0.5)
	out.append([fl, BRAZIER, fl + Vector3(0, 0.55, 0), at])


## Where lamps can stand: clear of the town's solids (walls, columns, jars...), its doorways and the spots people walk to.
class _Placer:
	var b
	var _cells := {}               # Vector2i (4 m) -> [Rect2] (the solids' footprints, low ones out)
	var _spots: Array = []
	var _doors: Array = []

	func _init(builder) -> void:
		b = builder
		for s in b.solids:
			if not (s is AABB):
				continue
			var a: AABB = s
			if a.end.y < 0.2 or a.position.y > 2.4:
				continue   # (floors, roofs over your head)
			_add(Rect2(a.position.x, a.position.z, a.size.x, a.size.z))
		for d in b.doors:
			var p: Vector3 = d[0]
			_doors.append(p + (d[1] as Vector3) * 1.2)

	func _add(r: Rect2) -> void:
		for i in range(floori(r.position.x / 4.0), floori(r.end.x / 4.0) + 1):
			for j in range(floori(r.position.y / 4.0), floori(r.end.y / 4.0) + 1):
				var k := Vector2i(i, j)
				if not _cells.has(k):
					_cells[k] = []
				_cells[k].append(r)

	func avoid_spots(pts: Array) -> void:
		_spots.append_array(pts)

	func clear_at(at: Vector3, clear: float) -> bool:
		var q := Vector2(at.x, at.z)
		var k := Vector2i(floori(at.x / 4.0), floori(at.z / 4.0))
		for i in range(-1, 2):
			for j in range(-1, 2):
				for r: Rect2 in _cells.get(k + Vector2i(i, j), []):
					if r.grow(clear).has_point(q):
						return false
		for p: Vector3 in _doors:
			if Vector2(p.x, p.z).distance_to(q) < 2.2:
				return false
		for p: Vector3 in _spots:
			if Vector2(p.x, p.z).distance_to(q) < 1.4:
				return false
		return true

	func took(at: Vector3, r: float) -> void:
		_add(Rect2(at.x - r, at.z - r, r * 2.0, r * 2.0))


# --- The pieces (in the town's frame, y up) ----------------------------------------------

## (Split) A new lamp of kind `kind` begun - a part of its own (b.use): [its id, the part it was in] (["", ""] unsplit).
static func _begin(b, kind: String) -> Array:
	if not b.split:
		return ["", ""]
	var id: String = b.next(kind)
	return [id, b.use(id)]


static func _end(b, w: Array) -> void:
	if b.split:
		b.use(w[1])


## (Split) What's drawn next is a piece of lamp `w` of its own - "posts#3-lamp" (its bowl, its arm, its horns...),
## joined to the lamp at `at` (out along `dir`). Not split: nothing.
static func _sub(b, w: Array, name: String, at: Vector3, dir := Vector3.UP) -> void:
	if not b.split or str(w[0]) == "":
		return
	var id := "%s-%s" % [w[0], name]
	if not b._count.has(id):   # (one joint a piece)
		b._count[id] = 1
		b.joints.append([w[0], id, at, dir, Vector3(1, 0, 0) if absf(dir.y) > 0.9 else Vector3.UP])
	b.use(id)


## A lamp's flame on `fl` (flame), a part of its own on lamp `owner` (split: joined where it stands in its bowl).
static func _flame_on(b, owner: String, fl: Vector3, r: float, h: float, segs := 6) -> void:
	if not b.split:
		flame(b, fl, r, h, segs)
		return
	var id: String = b.next("flames")
	b.joints.append([owner, id, fl, Vector3.UP, Vector3(1, 0, 0)])
	var was: String = b.use(id)
	flame(b, fl, r, h, segs)
	b.use(was)


## What a lamp's faces since vertex `v0` are moved by (about its foot `at`): `k` its height (x), `w` its width (x),
## `lean` (degrees, over towards +z), `turn` (degrees round the vertical) - its normals with them. Nothing at
## the defaults (the game's: untouched). `p` - a point of it (its flame's foot) - moved the same: returned.
static func _shape(b, v0: int, at: Vector3, k: float, w: float, lean: float, p: Vector3, turn := 0.0) -> Vector3:
	if k == 1.0 and w == 1.0 and lean == 0.0 and turn == 0.0:
		return p
	var bs := Basis(Vector3.UP, deg_to_rad(turn)) * Basis(Vector3.RIGHT, deg_to_rad(lean)) * Basis.from_scale(Vector3(w, k, w))
	var nb := bs.inverse().transposed()
	for i in range(v0, b.verts.size()):
		b.verts[i] = at + bs * (b.verts[i] - at)
		b.norms[i] = (nb * b.norms[i]).normalized()
	return at + bs * (p - at)


## A flame on `at` (its foot), `r` across, `h` high: its own vertex colours - the
## FLAME slot, how far up it each ring is (g) and its height (b): the shader
## sways it, and sinks it into its bowl by day. Its shape the lamps' properties (FLAMES - b.pv).
static func flame(b, at: Vector3, r: float, h: float, segs := 6) -> void:
	r *= float(b.pv("flame_width", 1.0))
	h *= float(b.pv("flame_height", 1.0))
	segs = maxi(3, segs + int(b.pv("flame_sides", 0)))
	at += Vector3(0, float(b.pv("flame_lift", 0.0)), 0)
	var prof: Array = [Vector2(r * 0.8 * float(b.pv("flame_base", 1.0)), 0.0), Vector2(r, 0.2), Vector2(r * 0.76 * float(b.pv("flame_belly", 1.0)), 0.48 * float(b.pv("flame_waist", 1.0))),
		Vector2(r * 0.36 * float(b.pv("flame_neck", 1.0)), 0.78 * float(b.pv("flame_flare", 1.0))), Vector2(0.0 + r * float(b.pv("flame_tip", 0.0)), 1.0)]
	var rings := int(b.pv("flame_rings", 0))
	if rings > 0:   # (rings between each two: smoother)
		var p2: Array = []
		for i in prof.size():
			if i > 0:
				for e in rings:
					p2.append((prof[i - 1] as Vector2).lerp(prof[i], float(e + 1) / (rings + 1)))
			p2.append(prof[i])
		prof = p2
	var lean := Vector3(float(b.pv("flame_lean_x", 0.0)), 0.0, float(b.pv("flame_lean_z", 0.0))) * h
	var twist := deg_to_rad(float(b.pv("flame_twist", 0.0)))
	var wob := float(b.pv("flame_wobble", 0.0)) * r
	var ring_off := func(i: int, y: float) -> Vector3:   # (a ring's middle moved: leaning, shaken - none at the defaults)
		return lean * y + Vector3(wob * sin(i * 2.3), 0, wob * cos(i * 1.7)) * y
	for i in prof.size() - 1:
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var t := Vector2(p1.x - p0.x, (p1.y - p0.y) * h).normalized()
		var n2 := Vector2(t.y, -t.x)
		var c0 := Color(FLAME / 255.0, p0.y, h, 1.0)
		var c1 := Color(FLAME / 255.0, p1.y, h, 1.0)
		var o0: Vector3 = ring_off.call(i, p0.y)
		var o1: Vector3 = ring_off.call(i + 1, p1.y)
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var e0 := d0
			var e1 := d1
			if twist != 0.0:   # (each ring turned further up)
				e0 = d0.rotated(Vector3.UP, twist * p1.y)
				e1 = d1.rotated(Vector3.UP, twist * p1.y)
				d0 = d0.rotated(Vector3.UP, twist * p0.y)
				d1 = d1.rotated(Vector3.UP, twist * p0.y)
			var v := [at + d0 * p0.x + Vector3(0, p0.y * h, 0) + o0, at + d1 * p0.x + Vector3(0, p0.y * h, 0) + o0,
				at + e1 * p1.x + Vector3(0, p1.y * h, 0) + o1, at + e0 * p1.x + Vector3(0, p1.y * h, 0) + o1]
			var nn := [(d0 * n2.x + Vector3(0, n2.y, 0)).normalized(), (d1 * n2.x + Vector3(0, n2.y, 0)).normalized(),
				(e1 * n2.x + Vector3(0, n2.y, 0)).normalized(), (e0 * n2.x + Vector3(0, n2.y, 0)).normalized()]
			var base: int = b.verts.size()
			b.verts.append_array(v)
			b.norms.append_array(nn)
			b.cols.append_array([c0, c0, c1, c1])
			if ((v[1] as Vector3) - (v[0] as Vector3)).cross((v[2] as Vector3) - (v[0] as Vector3)).dot(nn[0] + nn[2]) > 0.0:
				b.idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
			else:
				b.idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## A lamp bowl on `at` (its foot): bronze, `r` across its rim, its oil level the top - the flame on it (`depth`, `flare`:
## how deep it is and how its rim opens, x their own). The flame's foot.
static func bowl(b, at: Vector3, r: float, slot := BRONZE, depth := 1.0, flare := 1.0, segs := 8) -> Vector3:
	b.lathe(at, [Vector2(r * 0.3, 0.0), Vector2(r * 0.7, r * 0.3 * depth), Vector2(r * flare, r * 0.62 * depth), Vector2(r * 0.96 * flare, r * 0.7 * depth)], segs, slot, true)
	return at + Vector3(0, r * 0.7 * depth + 0.012, 0)


## A plinth: its foot, a 0.5 m band (the empire's frieze: the FRESCO slot), a cornice (its size the posts' properties).
static func _plinth(b, at: Vector3, w: float, foot: int, top: int) -> float:
	w *= float(b.pv("plinth_width", 1.0))
	var ph := float(b.pv("plinth_height", 1.0))
	var fo := 0.05 * float(b.pv("plinth_flare", 1.0))
	var co := 0.04 * float(b.pv("cornice", 1.0))
	b.box(at + Vector3(-w - fo, 0, -w - fo), at + Vector3(w + fo, 0.22 * ph, w + fo), foot, false)
	b.box(at + Vector3(-w, 0.22 * ph, -w), at + Vector3(w, 0.72 * ph, w), CosmosTown.FRESCO, false)
	b.box(at + Vector3(-w - co, 0.72 * ph, -w - co), at + Vector3(w + co, 0.82 * ph, w + co), top, false)
	return 0.82 * ph


## A lamp post on `at` (its foot on the ground) in the empire's style (`variant` 1: the
## Minoans' horned post with its hanging lamp). Solid. Its flame's foot. Its look the posts' properties
## (POSTS - b.pv); split, a part of its own (its flame one on it).
static func post(b, at: Vector3, emp: String, variant := 0) -> Vector3:
	var w := _begin(b, "posts")
	var v0: int = b.verts.size()
	var style := int(b.pv("post_style", 0))
	if style > 0:
		emp = STYLES[style]
	var bs := float(b.pv("bowl_size", 1.0))
	var lr := float(b.pv("lamp_rise", 0.0))
	var fl: Vector3
	var top := 3.1
	var fr := 0.1 if emp != "sparta" else 0.13   # (its flame's size)
	var fh := 0.36 if emp != "sparta" else 0.44
	var sol := 0.34   # (its solid's half width)
	match emp:
		"athens":
			b.box(at + Vector3(-0.36, 0, -0.36), at + Vector3(0.36, 0.14, 0.36), CosmosTown.STONE, false)
			var y := _plinth(b, at + Vector3(0, 0.14, 0), 0.26, CosmosTown.STONE, CosmosTown.PALE) + 0.14
			b.lathe(at, [Vector2(0.13, y), Vector2(0.105, 2.72)], 10, CosmosTown.PALE, false)
			b.lathe(at, [Vector2(0.105, 2.72), Vector2(0.17, 2.84), Vector2(0.18, 2.86)], 10, CosmosTown.PALE, false)
			b.box(at + Vector3(-0.2, 2.86, -0.2), at + Vector3(0.2, 2.96, 0.2), CosmosTown.PALE, false)
			for k in 3:   # (the tripod)
				var a := TAU * k / 3.0
				b.tube([at + Vector3(cos(a) * 0.17, 2.96, sin(a) * 0.17), at + Vector3(cos(a) * 0.14, 3.2, sin(a) * 0.14), at + Vector3(cos(a) * 0.09, 3.36, sin(a) * 0.09)],
					[0.018, 0.016, 0.014], 5, BRONZE)
			_sub(b, w, "lamp", at + Vector3(0, 2.96, 0))
			fl = bowl(b, at + Vector3(0, 3.3 + lr, 0), 0.22 * bs)
			top = 3.0
		"ionia":
			b.lathe(at, [Vector2(0.34, 0.0), Vector2(0.34, 0.1), Vector2(0.28, 0.16), Vector2(0.31, 0.24), Vector2(0.26, 0.3)], 10, CosmosTown.PALE)
			b.box(at + Vector3(-0.22, 0.3, -0.22), at + Vector3(0.22, 0.8, 0.22), CosmosTown.FRESCO, false)
			b.lathe(at, [Vector2(0.13, 0.8), Vector2(0.11, 2.62)], 10, CosmosTown.RED, false)
			b.box(at + Vector3(-0.2, 2.62, -0.15), at + Vector3(0.2, 2.78, 0.15), CosmosTown.BLACK, false)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					b.disc(at + Vector3(sx * 0.2, 2.7, sz * 0.13), Vector3(0, 0, sz), 0.08, 0.04, CosmosTown.BLACK, 8)
			b.box(at + Vector3(-0.22, 2.78, -0.18), at + Vector3(0.22, 2.86, 0.18), CosmosTown.PALE, false)
			_sub(b, w, "lamp", at + Vector3(0, 2.86, 0))
			fl = _lantern(b, at + Vector3(0, 2.86 + lr, 0), CosmosTown.BLACK, BRONZE)
			top = 3.0
		"sparta":
			b.box(at + Vector3(-0.3, 0, -0.3), at + Vector3(0.3, 0.5, 0.3), CosmosTown.RED, false)
			b.box(at + Vector3(-0.24, 0.5, -0.24), at + Vector3(0.24, 1.0, 0.24), CosmosTown.FRESCO, false)
			b.box(at + Vector3(-0.17, 1.0, -0.17), at + Vector3(0.17, 2.78, 0.17), CosmosTown.STONE, false)
			b.box(at + Vector3(-0.24, 2.78, -0.24), at + Vector3(0.24, 2.9, 0.24), CosmosTown.RED, false)
			b.disc(at + Vector3(0, 1.95, 0.17), Vector3(0, 0, 1), 0.24, 0.06, CosmosTown.TRIM, 8)   # (a bronze shield hung on it, its boss)
			b.disc(at + Vector3(0, 1.95, 0.23), Vector3(0, 0, 1), 0.07, 0.04, CosmosTown.TRIM, 6)
			_sub(b, w, "lamp", at + Vector3(0, 2.9, 0))
			for k in 4:   # (the fire basket: bronze bars round its bowl)
				var a := TAU * (k + 0.5) / 4.0
				b.tube([at + Vector3(cos(a) * 0.1, 2.9, sin(a) * 0.1), at + Vector3(cos(a) * 0.26, 3.2, sin(a) * 0.26), at + Vector3(cos(a) * 0.3, 3.42, sin(a) * 0.3)],
					[0.02, 0.02, 0.018], 5, BRONZE)
			fl = bowl(b, at + Vector3(0, 2.98 + lr, 0), 0.26 * bs)
			top = 2.9
		"mycenae":
			b.box(at + Vector3(-0.42, 0, -0.42), at + Vector3(0.42, 0.6, 0.42), CosmosTown.STONE, false)
			b.box(at + Vector3(-0.43, 0.6, -0.43), at + Vector3(0.43, 0.68, 0.43), CosmosTown.TRIM, false)
			b.box(at + Vector3(-0.3, 0.68, -0.3), at + Vector3(0.3, 1.18, 0.3), CosmosTown.FRESCO, false)
			b.box(at + Vector3(-0.32, 1.18, -0.32), at + Vector3(0.32, 1.26, 0.32), CosmosTown.TRIM, false)
			_aegean(b, at, 1.26, 2.86, 0.12, 1.3)
			_sub(b, w, "lamp", at + Vector3(0, 2.86, 0))
			fl = bowl(b, at + Vector3(0, 3.02 + lr, 0), 0.25 * bs)
			top = 3.0
		"cyclades":
			b.box(at + Vector3(-0.2, 0, -0.2), at + Vector3(0.2, 2.7, 0.2), CosmosTown.PALE, false)
			for y in [0.42, 2.32]:
				b.box(at + Vector3(-0.21, y, -0.21), at + Vector3(0.21, y + 0.16, 0.21), CosmosTown.RED, false)
			b.box(at + Vector3(-0.27, 2.7, -0.27), at + Vector3(0.27, 2.78, 0.27), CosmosTown.PALE, false)
			_sub(b, w, "lamp", at + Vector3(0, 2.78, 0))
			fl = _lantern(b, at + Vector3(0, 2.78 + lr, 0), CosmosTown.RED, CosmosTown.PALE)
			top = 2.8
		_:
			var y := _plinth(b, at, 0.27, CosmosTown.BLACK, CosmosTown.BLACK)
			if variant == 1:
				# Horns of consecration on its capital, an oil lamp hung from a bronze arm.
				_aegean(b, at, y, 3.25, 0.12, 1.35)
				_sub(b, w, "horns", at + Vector3(0, 3.35, 0))
				_little_horns(b, at + Vector3(0, 3.35, 0), float(b.pv("horns_size", 1.0)))
				var ar := float(b.pv("arm_reach", 1.0))
				var arm := [at + Vector3(0, 3.0, 0.16), at + Vector3(0, 3.06, 0.45 + 0.29 * (ar - 1.0)), at + Vector3(0, 3.02, 0.74 + 0.58 * (ar - 1.0))]
				_sub(b, w, "arm", arm[0], Vector3.BACK)
				b.tube(arm, [0.03, 0.026, 0.022], 6, BRONZE)
				var hz := 0.74 + 0.58 * (ar - 1.0)
				_sub(b, w, "lamp", arm[2], Vector3.DOWN)
				b.box(at + Vector3(-0.012, 2.6, 0.73 + 0.58 * (ar - 1.0)), at + Vector3(0.012, 3.0, 0.75 + 0.58 * (ar - 1.0)), BRONZE, false)   # (its chain)
				fl = bowl(b, at + Vector3(0, 2.5 + lr, hz), 0.17 * bs)
				fr = 0.065
				fh = 0.24
				top = 3.3
				sol = 0.32
			else:
				_aegean(b, at, y, 3.0, 0.12, 1.35)
				_sub(b, w, "lamp", at + Vector3(0, 3.0, 0))
				fl = bowl(b, at + Vector3(0, 3.1 + lr, 0), 0.24 * bs)
	fl = _shape(b, v0, at, float(b.pv("post_height", 1.0)), 1.0, float(b.pv("post_lean", 0.0)), fl)
	var pf := float(b.pv("post_flames", 1.0))
	_flame_on(b, b.part if b.split else w[0], fl, fr * pf, fh * pf)
	b.solids.append(AABB(at - Vector3(sol, 0, sol), Vector3(sol * 2.0, top, sol * 2.0)))
	_end(b, w)
	return fl


## An Aegean column y0..y1 on `at` (the red shaft wider at the top, the black cushion capital, its block) - its
## thickness, taper, capital and sides the posts' properties.
static func _aegean(b, at: Vector3, y0: float, y1: float, r: float, taper: float) -> void:
	r *= float(b.pv("column_radius", 1.0))
	var r1 := r * taper * float(b.pv("column_taper", 1.0))
	var rc := r1 * float(b.pv("capital_size", 1.0))
	var segs := int(b.pv("post_segments", 8))
	var cy := y1 - 0.3
	b.lathe(at, [Vector2(r, y0), Vector2(r1, cy)], segs, [CosmosTown.RED, CosmosTown.RED, CosmosTown.PALE, CosmosTown.BLACK, CosmosTown.STONE][int(b.pv("post_paint", 0))], false)
	var cap: Array = [Vector2(r1, cy), Vector2(rc * 1.25, cy + 0.03)]
	for k in 3:
		var a := PI * (0.25 + 0.5 * k / 2.0)
		cap.append(Vector2(rc * 1.05 + rc * 0.4 * sin(a), cy + 0.09 - 0.09 * cos(a) + 0.03))
	cap.append(Vector2(rc * 1.1, cy + 0.2))
	b.lathe(at, cap, segs, CosmosTown.BLACK)
	b.box(at + Vector3(-rc * 1.6, cy + 0.2, -rc * 1.6), at + Vector3(rc * 1.6, y1 + 0.1, rc * 1.6), CosmosTown.BLACK, false)


## Small horns of consecration (a post's), facing along x (`k`: their size, x their own).
static func _little_horns(b, at: Vector3, k := 1.0) -> void:
	b.box(at + Vector3(-0.26, -0.1, -0.07) * k, at + Vector3(0.26, 0.0, 0.07) * k, CosmosTown.HORNS, false)
	for s in [-1.0, 1.0]:
		var pts: Array = []
		var radii: Array = []
		for j in 5:
			var q := j / 4.0
			pts.append(at + Vector3(s * (0.13 + 0.07 * q * q), 0.32 * q - 0.02, 0) * k)
			radii.append(lerpf(0.055, 0.018, q) * k)
		b.tube(pts, radii, 6, CosmosTown.HORNS)


## A lantern on `at`: a dish, four slim posts round its flame, a little dome on them. Its flame's foot.
static func _lantern(b, at: Vector3, roof: int, posts: int) -> Vector3:
	b.lathe(at, [Vector2(0.06, 0.0), Vector2(0.2, 0.06), Vector2(0.22, 0.1)], 8, posts, true)
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		var p := at + Vector3(cos(a) * 0.17, 0.1, sin(a) * 0.17)
		b.box(p - Vector3(0.018, 0, 0.018), p + Vector3(0.018, 0.42, 0.018), posts, false)
	var prof: Array = [Vector2(0.27, 0.0), Vector2(0.27, 0.04)]
	for k in 4:
		var a := PI * 0.5 * (k + 1) / 4.0
		prof.append(Vector2(0.25 * cos(a), 0.04 + 0.2 * sin(a)))
	b.lathe(at + Vector3(0, 0.52, 0), prof, 8, roof, false)
	return at + Vector3(0, 0.112, 0)


## A wall lamp on the wall at `at` (its face; `y` its floor), out along `n`: a plate, a bronze arm, a bowl. Its
## flame's foot. Its look the wall lamps' properties (SCONCES - b.pv); split, a part of its own.
static func sconce(b, at: Vector3, n: Vector3, emp: String) -> Vector3:
	var w := _begin(b, "sconces")
	var v0: int = b.verts.size()
	var plate: int = {"minoa": CosmosTown.RED, "athens": CosmosTown.PALE, "sparta": CosmosTown.TRIM, "mycenae": CosmosTown.TRIM,
		"ionia": CosmosTown.BLACK, "cyclades": CosmosTown.RED}.get(emp, CosmosTown.RED)
	var paint := int(b.pv("sconce_paint", 0))
	if paint > 0:
		plate = [CosmosTown.RED, CosmosTown.PALE, CosmosTown.TRIM, CosmosTown.BLACK][paint - 1]
	var side := Vector3(-n.z, 0, n.x)
	var p0 := at + Vector3(0, 1.98 + float(b.pv("sconce_height", 0.0)), 0)
	var ps := float(b.pv("sconce_plate", 1.0))
	var a := p0 - side * 0.1 * ps + Vector3(0, -0.12 * ps, 0)
	var c := p0 + side * 0.1 * ps + n * 0.05 * float(b.pv("sconce_plate_depth", 1.0)) + Vector3(0, 0.26 * ps, 0)
	b.box(a, c, plate, false)
	var br := float(b.pv("sconce_bracket", 0.0))
	if br > 0.0:
		b.box(p0 - side * 0.04 + Vector3(0, -0.12 * ps - br, 0), p0 + side * 0.04 + n * 0.04 + Vector3(0, -0.12 * ps, 0), plate, false)
	var re := float(b.pv("sconce_reach", 1.0))
	var ri := float(b.pv("sconce_rise", 1.0))
	var th := float(b.pv("sconce_arm", 1.0))
	_sub(b, w, "arm", p0 + n * 0.04, n)
	b.tube([p0 + n * 0.04, p0 + n * 0.22 * re + Vector3(0, 0.04 * ri, 0), p0 + n * 0.34 * re + Vector3(0, 0.16 * ri, 0)], [0.022 * th, 0.02 * th, 0.018 * th], 6, BRONZE)
	_sub(b, w, "bowl", p0 + n * 0.34 * re + Vector3(0, 0.16 * ri, 0), n)
	var fl := bowl(b, p0 + n * 0.36 * re + Vector3(0, 0.16 * ri, 0), 0.12 * float(b.pv("sconce_bowl", 1.0)), BRONZE, float(b.pv("sconce_bowl_depth", 1.0)))
	fl = _shape(b, v0, at, 1.0, 1.0, 0.0, fl, float(b.pv("sconce_turn", 0.0)))
	var sf := float(b.pv("sconce_flames", 1.0))
	_flame_on(b, b.part if b.split else w[0], fl, 0.05 * sf, 0.2 * sf)
	_end(b, w)
	return fl


## An oil lamp hung from the ceiling at `at`: its chain, a bronze bowl. Its flame's foot. Its look the hung lamps'
## properties (HANGING - b.pv); split, a part of its own.
static func hang(b, at: Vector3, _emp: String) -> Vector3:
	var w := _begin(b, "hanging")
	var v0: int = b.verts.size()
	var cl := float(b.pv("chain_length", 1.0))
	var ct := 0.012 * float(b.pv("chain_thickness", 1.0))
	var drop := 0.62 * (cl - 1.0)   # (the lamp lower on a longer chain)
	b.box(at + Vector3(-ct, -0.62 * cl, -ct), at + Vector3(ct, 0, ct), BRONZE, false)
	var rs := float(b.pv("rose_size", 1.0))
	b.lathe(at + Vector3(0, -0.66 - drop, 0), [Vector2(0.0, 0.0), Vector2(0.05 * rs, 0.02 * rs), Vector2(0.08 * rs, 0.06 * rs)], int(b.pv("hang_segments", 8)), BRONZE, false)
	var hb := 0.18 * float(b.pv("hang_bowl", 1.0))
	_sub(b, w, "bowl", at + Vector3(0, -0.66 - drop, 0), Vector3.DOWN)
	var fl := bowl(b, at + Vector3(0, -0.84 - drop, 0), hb, BRONZE, float(b.pv("hang_bowl_depth", 1.0)), float(b.pv("hang_bowl_flare", 1.0)))
	var nc := int(b.pv("hang_chains", 1))
	for k in nc - 1:   # (more chains: from the rose's to the bowl's rim)
		var a := TAU * k / (nc - 1)
		var q := at + Vector3(cos(a) * hb * 0.9, -0.84 - drop + hb * 0.6, sin(a) * hb * 0.9)
		b.tube([at + Vector3(0, -0.7 - drop, 0), q], [ct, ct], 4, BRONZE)
	fl = _shape(b, v0, at, 1.0, 1.0, float(b.pv("hang_sway", 0.0)), fl, float(b.pv("hang_twist", 0.0)))
	var hf := float(b.pv("hanging_flames", 1.0))
	_flame_on(b, b.part if b.split else w[0], fl, 0.07 * hf, 0.24 * hf)
	_end(b, w)
	return fl


## A brazier on `at`, the empire's way: a bronze tripod (Athens, Ionia), a stone
## block (Sparta), a drum with a gold bowl (Mycenae), a marble pedestal (the
## Cyclades), a dark stone stand (Minoa). Solid. Its flame's foot. Its look the braziers' properties
## (BRAZIERS - b.pv); split, a part of its own.
static func brazier(b, at: Vector3, emp: String) -> Vector3:
	var w := _begin(b, "braziers")
	var v0: int = b.verts.size()
	var style := int(b.pv("brazier_style", 0))
	if style > 0:
		emp = STYLES[style]
	var foot := at
	at -= Vector3(0, float(b.pv("brazier_sink", 0.0)), 0)
	var base := float(b.pv("brazier_base", 0.0))
	if base > 0.0:   # (a stone base: the brazier on it)
		b.box(at + Vector3(-0.5, 0, -0.5), at + Vector3(0.5, base, 0.5), CosmosTown.STONE, false)
		at += Vector3(0, base, 0)
	var bb := float(b.pv("brazier_bowl", 1.0))
	var bd := float(b.pv("brazier_bowl_depth", 1.0))
	var bf := float(b.pv("brazier_bowl_flare", 1.0))
	var fl: Vector3
	var v1: int = b.verts.size()
	match emp:
		"athens", "ionia":
			for k in 3:
				var a := TAU * k / 3.0
				b.tube([at + Vector3(cos(a) * 0.42, 0.0, sin(a) * 0.42), at + Vector3(cos(a) * 0.3, 0.55, sin(a) * 0.3), at + Vector3(cos(a) * 0.2, 0.96, sin(a) * 0.2)],
					[0.035, 0.03, 0.028], 6, BRONZE)
			fl = bowl(b, at + Vector3(0, 0.86, 0), 0.46 * bb, BRONZE, bd, bf)
		"sparta":
			b.box(at + Vector3(-0.36, 0, -0.36), at + Vector3(0.36, 0.72, 0.36), CosmosTown.STONE, false)
			b.box(at + Vector3(-0.4, 0.72, -0.4), at + Vector3(0.4, 0.8, 0.4), CosmosTown.RED, false)
			fl = bowl(b, at + Vector3(0, 0.8, 0), 0.44 * bb, BRONZE, bd, bf)
		"mycenae":
			b.lathe(at, [Vector2(0.4, 0.0), Vector2(0.4, 0.1), Vector2(0.3, 0.18), Vector2(0.3, 0.7), Vector2(0.38, 0.78)], 12, CosmosTown.STONE)
			b.lathe(at + Vector3(0, 0.7, 0), [Vector2(0.39, 0.0), Vector2(0.39, 0.08)], 12, CosmosTown.TRIM, false)
			fl = bowl(b, at + Vector3(0, 0.78, 0), 0.44 * bb, BRONZE, bd, bf)
		"cyclades":
			b.lathe(at, [Vector2(0.34, 0.0), Vector2(0.34, 0.12), Vector2(0.18, 0.22), Vector2(0.16, 0.74), Vector2(0.3, 0.84)], 12, CosmosTown.PALE)
			fl = bowl(b, at + Vector3(0, 0.84, 0), 0.42 * bb, CosmosTown.PALE, bd, bf)
		_:
			var fo := float(b.pv("brazier_foot", 1.0))
			var wa := float(b.pv("brazier_waist", 1.0))
			var ri := float(b.pv("brazier_rim", 1.0))
			b.lathe(at, [Vector2(0.32 * fo, 0.0), Vector2(0.32 * fo, 0.1), Vector2(0.17 * wa, 0.2), Vector2(0.14 * wa, 0.72), Vector2(0.3 * ri, 0.84)], int(b.pv("brazier_segments", 12)), CosmosTown.BLACK)
			fl = bowl(b, at + Vector3(0, 0.84, 0), 0.44 * bb, BRONZE, bd, bf)
	var ring := float(b.pv("brazier_ring", 0.0))
	if ring > 0.0:
		b.lathe(at + Vector3(0, 0.46, 0), [Vector2(0.2 + ring, 0.0), Vector2(0.2 + ring, 0.12)], 12, BRONZE, false)
	fl = _shape(b, v1, at, float(b.pv("brazier_height", 1.0)), float(b.pv("brazier_width", 1.0)), 0.0, fl)
	fl = _shape(b, v0, foot, 1.0, 1.0, float(b.pv("brazier_lean", 0.0)), fl)
	var ff := float(b.pv("brazier_flames", 1.0))
	_flame_on(b, w[0], fl, 0.2 * ff, 0.55 * ff, 8)
	b.solids.append(AABB(foot - Vector3(0.45, 0, 0.45), Vector3(0.9, 1.2, 0.9)))
	_end(b, w)
	return fl


## The ground's glows under the lamps: a soft disc each (its UVs -1..1 across it), one mesh's arrays. `spills`: lit
## windows' glows on the street too ([ground, radius] - lamp_pool.gdshader: weaker, not faded near you).
static func _pools(lamps: Array, spills: Array = []) -> Array:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	var discs: Array = []
	for L in lamps:
		discs.append([L[3], GLOW_R[int(L[1])], Color(1, 1, 1, 1)])
	for sp in spills:
		discs.append([sp[0], sp[1], Color(SPILL, 0, 0, 1)])
	for dc in discs:
		var g: Vector3 = dc[0]
		var r: float = dc[1]
		var y := g.y + 0.06
		var base := verts.size()
		for k in 4:
			var u := Vector2(-1.0 if k == 0 or k == 3 else 1.0, -1.0 if k < 2 else 1.0)
			verts.append(Vector3(g.x + u.x * r, y, g.z + u.y * r))
			uvs.append(u)
			norms.append(Vector3.UP)
			colors.append(dc[2])
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	if verts.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## (CosmosTown's builder, as it puts a window: its wall's middle `p` (the storey's foot), outside along `out`, its
## size `ws` (x its own), the building's foot `base`) - noted, for place: lamplight behind some of them.
static func window(b, p: Vector3, out: Vector3, ws: float, base: float) -> void:
	var w: Array = b.get_meta("lamp_windows", [])
	w.append([p, out, ws, base])
	b.set_meta("lamp_windows", w)


## Lamplight behind the windows noted (window): a share of them (WINDOW_SHARE, the same ones each build - by where they
## are) a warm pane just inside the wall, facing out (one-sided: from the room nothing), the building shader's
## WINDOW_LIT - glowing by night, folded away by day. [how many lit, their ground floors' spills on the street:
## [[ground, radius]...]].
static func _windows(b, kind: String) -> Array:
	var spills: Array = []
	var lit := 0
	var share: float = WINDOW_SHARE.get(kind, 0.5)
	for wi in b.get_meta("lamp_windows", []):
		var p: Vector3 = wi[0]
		var n: Vector3 = wi[1]
		var ws: float = wi[2]
		var k := absi(hash([roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0), 11])) % 1000
		if k >= share * 1000.0:
			continue
		var rt := Vector3.UP.cross(n).normalized()
		var c := p + Vector3(0, 1.0 + 0.5 * ws, 0) - n * (BuildKit.WALL_T * 0.5 + 0.03)
		var hw := 0.7 * ws + 0.1
		var hh := 0.5 * ws + 0.1
		var col := Color(WINDOW_LIT / 255.0, k / (share * 1000.0), 0.0, 1.0)   # (g: how bright its lamp burns)
		lit += 1
		b.quad(c - rt * hw - Vector3(0, hh, 0), c + rt * hw - Vector3(0, hh, 0), c + rt * hw + Vector3(0, hh, 0), c - rt * hw + Vector3(0, hh, 0), n, col)
		if p.y < float(wi[3]) + 0.5:
			spills.append([p + n * (BuildKit.WALL_T * 0.5 + 1.2), SPILL_R * ws])
	b.remove_meta("lamp_windows")
	return [lit, spills]
