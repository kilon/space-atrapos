class_name TownLamps
extends Node3D
## The towns' lamps (CosmosTown) and their light by night.
## Models (TownLook.lamps(look): an ECurve object of each look's lamps - edited in
## Morpheas, baked once: on 2026-12-01) laid out with the town (on its
## worker, into its meshes - the building shader's slots): lamp posts along its
## streets (TownStreets) and by its gates, round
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
const POOL := 8                 # real lights at most
const RANGE := 11.0             # m: their reach
const ENERGY := 3.0
const LIGHT_COLOR := Color(1.0, 0.66, 0.36)   # (an oil flame's: warm)
const NEAR_FAR := Vector2(24.0, 34.0)   # m: a real light fades out between these from the camera (the glows on the ground fade in)
const STEP := 19.0              # m between a street's lamps
const TICK := 0.25              # s between picks
## The lamps' metal, the empire's: [colour, roughness].
const METAL := {"minoa": [[0.66, 0.43, 0.22], 0.36], "athens": [[0.7, 0.5, 0.27], 0.34], "sparta": [[0.52, 0.34, 0.18], 0.42],
	"mycenae": [[0.95, 0.74, 0.32], 0.3], "ionia": [[0.93, 0.76, 0.38], 0.3], "cyclades": [[0.62, 0.42, 0.24], 0.38],
	"": [[0.6, 0.42, 0.24], 0.4], "pirates": [[0.32, 0.29, 0.26], 0.5], "dungeon": [[0.5, 0.36, 0.2], 0.45], "cave": [[0.5, 0.36, 0.2], 0.45]}
## Lamp kinds (a lamp's [1]): its ground glow's radius.
enum { POST, SCONCE, HANG, BRAZIER }
const GLOW_R := [7.0, 4.0, 4.5, 5.5]

const WALL_T := 0.3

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
		_pool_mat.set_shader_parameter("glow", LIGHT_COLOR)
		_pool_mat.set_shader_parameter("near_far", NEAR_FAR - Vector2(6.0, 2.0))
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
	o.omni_attenuation = 1.1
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
static func place(b, kind: String, emp: String) -> Dictionary:
	var lay := CosmosTown.layout(kind)
	var H: float = lay["half"]
	var port: Vector3 = lay["port"]
	var P := _Placer.new(b)
	P.avoid_spots(b.spots)
	for sp in CosmosSandbox.spots():
		P.avoid_spots([port + (sp[1] as Vector3)])
	var out: Array = []
	var rng: RandomNumberGenerator = b.rng
	# Along the streets: posts every STEP m, the sides taking turns (the main ones both sides) - beside the
	# paving, never on it (a crossing street's either).
	var paved: Array = []
	for s0 in TownStreets.pieces(kind, emp):
		paved.append((s0["r"] as Rect2).grow(0.45))
	for s in TownStreets.pieces(kind, emp):
		var r: Rect2 = s["r"]
		var ax: int = s["along"]
		var L: float = r.size[ax]
		var n := maxi(1, roundi(L / STEP))
		var off: float = float(s["w"]) * 0.5 + 0.75
		for k in n:
			var t := (k + 0.5) / n
			var c := r.get_center()
			var at := Vector2(r.position.x + r.size.x * t, c.y) if ax == 0 else Vector2(c.x, r.position.y + r.size.y * t)
			var sides: Array = [-1.0, 1.0] if s["main"] else [1.0 if k % 2 == 0 else -1.0]
			for sd in sides:
				var q := at + (Vector2(0, sd * off) if ax == 0 else Vector2(sd * off, 0))
				if paved.any(func(pr: Rect2): return pr.has_point(q)):
					continue   # (on a street's paving - a crossing's: not there)
				_try_post(P, out, Vector3(q.x, 0.04, q.y), emp, rng)
	# By the gates: a post either side of each street's end.
	for g in TownStreets.gates(kind, emp):
		var at: Vector3 = g["at"] - (g["out"] as Vector3) * 1.2
		var side := Vector3(-(g["out"] as Vector3).z, 0, (g["out"] as Vector3).x)
		for sd in [-1.0, 1.0]:
			_try_post(P, out, at + side * sd * (maxf(float(g["w"]), CosmosRoads.MAIN_WIDTH) * 0.5 + 1.0) + Vector3(0, 0.04, 0), emp, rng)   # (clear of the road coming in too - it's wider)
	# Round the landing field (its three outer sides; its corners have their beacons).
	for k in 3:
		for f in [-17.0, 0.0, 17.0]:
			var q: Vector3 = [Vector3(f, 0, -35.6), Vector3(f, 0, 35.6), Vector3(35.6, 0, f)][k]
			_try_post(P, out, port + q + Vector3(0, 0.05, 0), emp, rng)
	if kind == "city":
		# The palace: oil lamps hung in its colonnade, braziers at its gates and by the altar.
		var cx := 18.0
		var cz := 12.0
		for i in 5:
			var at := Vector3(-cx + 2.6, CosmosTown.STOREY, -cz + 4.0 + i * 4.0)
			out.append([hang(b, at, emp), HANG, at - Vector3(0, 0.95, 0), Vector3(at.x, 0.08, at.z)])
		for z in [cz + 15.6, -cz - 15.6]:
			for x in [-3.8, 3.8]:
				_try_brazier(P, out, Vector3(x, 0.04, z), emp)
		for x in [-2.8, 2.8]:
			_try_brazier(P, out, Vector3(x, 0.08, 0.0), emp)
	var sh: Vector3 = lay["shrine"]
	for x in [-4.6, 4.6]:
		_try_brazier(P, out, sh + Vector3(x, 0.04, 10.6), emp)
	# By the doors: a wall lamp beside most of them (the palace's, the shrine's, the storehouse's both sides).
	for d in b.doors:
		var p: Vector3 = d[0]
		var n: Vector3 = d[1]
		var side := Vector3(-n.z, 0, n.x)
		var public := absf(p.x) < 36.0 and absf(p.z) < 28.0 and kind == "city"
		public = public or Vector2(p.x - sh.x, p.z - sh.z).length() < 14.0 or Vector2(p.x - (lay["store"] as Vector3).x, p.z - (lay["store"] as Vector3).z).length() < 14.0
		var sides: Array = [-1.0, 1.0] if public else ([1.0 if rng.randf() < 0.5 else -1.0] if rng.randf() < 0.45 else [])
		for sd in sides:
			var at: Vector3 = p + n * (WALL_T * 0.5) + side * sd * (BuildKit.DOOR_W * 0.5 + 0.5)
			var fl := sconce(b, at, n, emp)
			out.append([fl, SCONCE, fl + n * 0.35 + Vector3(0, 0.1, 0), Vector3(at.x, p.y - 0.1, at.z) + n * 1.4])
	return {"lamps": out, "pools": _pools(out)}


static func _try_post(P: _Placer, out: Array, at: Vector3, emp: String, rng: RandomNumberGenerator) -> void:
	if not P.clear_at(at, 0.75):
		return
	var b = P.b
	var hanging := emp in ["minoa", "", "pirates"] and rng.randf() < 0.4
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


# --- The pieces (models: TownLook.lamps(look) - ECurve objects, edited in Morpheas) -------------------------------

## A lamp of `emp`'s (`piece`: post, post_hang, sconce, hang, brazier) put into `b` (CosmosTown.Plan) where `xf` puts
## it - its faces, its solids. Its flame's foot (where `xf` puts it).
static func put(b, emp: String, piece: String, xf: Transform3D) -> Vector3:
	var pc: Dictionary = b.put(TownLook.lamps(TownLook.lamp_look(emp)), xf, piece)
	var fl: Array = (pc.get("ex", {}) as Dictionary).get("flame", [])
	return xf * (TownLook.vec(fl[0]) if not fl.is_empty() else Vector3(0, 3.0, 0))


## A lamp post on `at` (its foot on the ground) in the empire's style (`variant` 1: the Minoans' horned post with its
## hanging lamp). Its flame's foot.
static func post(b, at: Vector3, emp: String, variant := 0) -> Vector3:
	return put(b, emp, "post_hang" if variant == 1 else "post", Transform3D(Basis(), at))


## A wall lamp on the wall at `at` (its face), out along `n`. Its flame's foot.
static func sconce(b, at: Vector3, n: Vector3, emp: String) -> Vector3:
	return put(b, emp, "sconce", Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), at))


## An oil lamp hung from the ceiling at `at`. Its flame's foot.
static func hang(b, at: Vector3, emp: String) -> Vector3:
	return put(b, emp, "hang", Transform3D(Basis(), at))


## A brazier on `at`, the empire's way. Its flame's foot.
static func brazier(b, at: Vector3, emp: String) -> Vector3:
	return put(b, emp, "brazier", Transform3D(Basis(), at))


## The ground's glows under the lamps: a soft disc each (its UVs -1..1 across it), one mesh's arrays.
static func _pools(lamps: Array) -> Array:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for L in lamps:
		var g: Vector3 = L[3]
		var r: float = GLOW_R[int(L[1])]
		var y := g.y + 0.06
		var base := verts.size()
		for k in 4:
			var u := Vector2(-1.0 if k == 0 or k == 3 else 1.0, -1.0 if k < 2 else 1.0)
			verts.append(Vector3(g.x + u.x * r, y, g.z + u.y * r))
			uvs.append(u)
			norms.append(Vector3.UP)
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	if verts.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr
