class_name CosmosSea
extends Node
## The seas' life in the 3D game: a sea world's harbours (SeaPorts: by its coastal towns), the
## routes between them over the water (SeaRoutes) and the ships that sail them (SeaTraffic: a
## merchantman and a ferry a route, fishing boats a harbour) - carrying the towns' goods and
## their people, and you.
##   Far from you a ship is only its timetable - where it is a function of the galaxy's clock,
##     nothing kept; within NEAR_SHIP it's there (SeaShip), riding the waves, its crew on deck;
##     a harbour within NEAR_PORT is built (SeaHarbour, on a worker), solid to walk.
##   Goods - each ship that casts off loads what its town has most of and the other lacks
##     (SeaTraffic.load: the roads' stocks - CosmosCaravans.stock_of), and unloads it there.
##   Passengers - people wait on the quay, walk up the gangway, ride on its benches and walk
##     off into town at the other end (SeaFigure: their places functions of the ship's clock).
##     You buy passage from a harbour's harbourmaster (the dialogue: where its ships go and
##     when, the fare), walk up the gangway when your ship's in, and it sails with you aboard:
##     its deck yours to walk, a bench to rest on (the hours pass quicker), the gangway down at
##     the other end to walk off. Over the rail, you swim - it won't wait.
## Its world's data made on a worker once you're near it; nothing saved but your passage.
##   CosmosSea.attach(cosmos)

const NEAR_PORT := 1500.0       # m: a harbour built within this of you
const GONE_PORT := 1900.0
const NEAR_SHIP := 1900.0       # m: a ship there within this
const GONE_SHIP := 2300.0
const NEAR_WORLD := 9000.0      # m over its ground: a world's sea traffic worked out
const FAR_POSE_M := 300.0       # m: a ship further than this posed POSE_FAR_HZ times a second (nearer: every frame)
const POSE_FAR_HZ := 20.0
const POSE_NEAR_HZ := 60.0     # (nearer, yet not the one you stand on - that one every frame)
const FIG_NEAR := 180.0         # m: its people out within this
const MAX_FIGS := 26
const REST_SCALE := 12.0        # resting aboard: time this much quicker
const SEA_CLASS := "res://scripts/world/sea/cosmos_sea.gd"
const VC := preload("res://scripts/world/life/vessel_crew.gd")
const HOVER_LOOK := "res://scripts/world/looks/hover_ship_look.gd"   # (the ships' look since 2026-12-08)
const RETIME_FAR := 700.0       # m: a ship this far from you (or at its berth) brought up to the new speeds, its look made again
const CLIMB_V := 4.0            # m/s: a ship going slower than this you can climb aboard from the water

static var _meshes := {}        # "empire|kind" -> {hull, sail, furled, lamps, oars, deck} (shared by every ship of them)
static var _mesh_jobs := {}     # "empire|kind" -> [job, out]
static var _cranes := {}        # empire -> ArrayMesh
static var _wake_mesh: ArrayMesh
static var _wake_mat: ShaderMaterial
static var _data := {}          # world key -> {lines, boats, routes} (made once a session)
static var ticket := {}         # your passage: {planet, line, from, to, fare, name, dest}

var cosmos: Node
var _w := {}                    # CosmosPlanet -> {ports, job, out, ready, harbours [SeaHarbour or null], ships {id: SeaShip}, cargo {id: goods}, t_goods}
var _check_t := 0.0
var _goods_t := 0.0
var _figs := {}                 # key -> SeaFigure
var _restore := {}              # (a save made aboard: put back aboard once its ship's there)
var _resting := false
var _note_t := 0.0
var _stopped_at := ""           # (the ship whose crew last turned you back)


static func attach(c: Node) -> CosmosSea:
	var n := c.get_node_or_null("Sea") as CosmosSea
	if n == null:
		n = load(SEA_CLASS).new()
		n.name = "Sea"
		n.cosmos = c
		c.add_child(n)
	return n


static func of(c: Node) -> CosmosSea:
	return c.get_node_or_null("Sea") as CosmosSea if c else null


func _ready() -> void:
	process_priority = -5   # (before the walker: its deck where it is this frame)
	ticket = CosmosGame.extra.get("sea_ticket", {}).duplicate() if CosmosGame.extra.has("sea_ticket") else {}
	if CosmosGame.extra.has("sea"):
		_restore = (CosmosGame.extra["sea"] as Dictionary).duplicate()


func _exit_tree() -> void:
	if _resting:
		Engine.time_scale = 1.0
	for k in _mesh_jobs:   # (let go, not waited for: a jump's first frame stopped for the route search - Jobs collects them)
		Jobs.drop(int(_mesh_jobs[k][0]))
	_mesh_jobs.clear()
	for pl in _w:
		var W: Dictionary = _w[pl]
		if int(W.get("job", -1)) >= 0:
			(W["stop"] as Array)[0] = true   # (the search gives up at its next step)
			Jobs.drop(int(W["job"]))


# --- A world's sea traffic ------------------------------------------------------------------

static func _key(pl: CosmosPlanet) -> String:
	return "%s:%d" % [str(pl.rec.get("id", pl.rec.get("name", ""))), int(pl.rec.get("seed", 0))]


## A world's harbours (SeaPorts: known once its towns are - CosmosPlanet.setup), or [].
static func ports_of(pl: CosmosPlanet) -> Array:
	if pl == null or pl.shape == null or pl.shape.sea != 1 or pl.towns.is_empty():
		return []
	var got: Variant = SeaPorts.cached(pl.rec, pl.towns)
	return got if got != null else []


func port_rec(pl: CosmosPlanet, i: int) -> Dictionary:
	var ports := ports_of(pl)
	return ports[i] if i >= 0 and i < ports.size() else {}


## A world's ships and boats once worked out ({} until then).
func world(pl: CosmosPlanet) -> Dictionary:
	return _w.get(pl, {})


func _world(pl: CosmosPlanet) -> Dictionary:
	if _w.has(pl):
		return _w[pl]
	var ports := ports_of(pl)
	var W := {"ports": ports, "job": -1, "ready": false, "harbours": [], "ships": {}, "cargo": {}, "t_goods": -1.0, "stop": [false], "lines": [], "boats": []}
	(W["harbours"] as Array).resize(ports.size())
	var key := _key(pl)
	if _data.has(key):
		W["lines"] = _data[key]["lines"]
		W["boats"] = _data[key]["boats"]
		W["routes"] = _data[key]["routes"]
		W["ready"] = true
	elif ports.size() > 0:
		var sh := pl.shape
		var out := {}
		var stop: Array = W["stop"]
		W["out"] = out
		W["job"] = Jobs.add(func():
			var routes := SeaRoutes.network(sh, ports, stop)
			out["routes"] = routes
			out["lines"] = SeaTraffic.lines(sh, ports, routes)
			out["boats"] = SeaTraffic.boats(sh, ports), false, "sea routes")
	_w[pl] = W
	return W


func _process(delta: float) -> void:
	if cosmos == null or not cosmos.get("built"):
		return
	if get_node_or_null("Rivers") == null:   # (the river boats: a child of its own - river_boats.gd)
		var rv: Node = load("res://scripts/world/sea/river_boats.gd").new()
		rv.name = "Rivers"
		add_child(rv)
	if get_node_or_null("Kraken") == null:   # (the giant squid, the wrecks it leaves: a child of its own - sea_kraken.gd)
		var kr: Node = load("res://scripts/world/life/sea_kraken.gd").new()
		kr.name = "Kraken"
		add_child(kr)
	var f: Node3D = cosmos.focus()
	if f == null:
		return
	var t: float = Galaxy.time
	_check_t -= delta
	var check := _check_t <= 0.0
	if check:
		_check_t = 0.5
	_goods_t -= delta
	var goods := _goods_t <= 0.0
	if goods:
		_goods_t = 1.0
	for pl: CosmosPlanet in cosmos.planets:
		if not is_instance_valid(pl) or pl.shape == null or pl.shape.sea != 1 or pl.towns.is_empty():
			continue
		var fl := pl.to_local(f.global_position)
		var near := fl.length() < pl.radius + NEAR_WORLD
		if not near and not _w.has(pl):
			continue
		var W := _world(pl)
		if not W["ready"]:
			if int(W["job"]) >= 0 and Jobs.done(int(W["job"])):
				Jobs.wait(int(W["job"]))
				W["job"] = -1
				var out: Dictionary = W["out"]
				W["lines"] = out.get("lines", [])
				W["boats"] = out.get("boats", [])
				W["routes"] = out.get("routes", [])
				_data[_key(pl)] = {"lines": W["lines"], "boats": W["boats"], "routes": W["routes"]}
				W["ready"] = true
			if not W["ready"]:
				continue
		if goods:
			_goods(pl, W, t)
		if check:
			_harbours(pl, W, fl, near)
			_ships(pl, W, fl, near, t)
		for h in W["harbours"]:
			if h != null and is_instance_valid(h):
				if not h.built:
					h.finish()
				else:
					h.tick(delta)
		var fp := f.global_position
		var deck := _aboard()
		for id in W["ships"]:
			var s: SeaShip = W["ships"][id]
			if is_instance_valid(s) and not s.has_meta("kraken"):   # (one the giant squid holds: posed by it - sea_kraken.gd)
				# (past FAR_POSE_M: posed POSE_FAR_HZ times a second - each pose five wave heights; near, every frame)
				s.pose_acc += delta
				if s != deck and s.pose_acc < 1.0 / (POSE_FAR_HZ if s.global_position.distance_squared_to(fp) > FAR_POSE_M * FAR_POSE_M else POSE_NEAR_HZ):
					continue
				s.pose(t, s.pose_acc)
				s.pose_acc = 0.0
		_cranes_swing(W, t)
	if (load("res://scripts/core/pace.gd") as GDScript).due(self, delta, 60.0, &"_fig_pace") > 0.0:
		_figures(t)
	if check:
		_pilots()
	_walker(delta)


func _harbours(pl: CosmosPlanet, W: Dictionary, fl: Vector3, near: bool) -> void:
	var ports: Array = W["ports"]
	var list: Array = W["harbours"]
	for i in ports.size():
		var p: Dictionary = ports[i]
		var d := fl.distance_to(SeaPorts.frame(p, pl.radius).origin)
		var h: SeaHarbour = list[i]
		if h == null and near and d < NEAR_PORT:
			h = SeaHarbour.new()
			h.setup(pl, p, i)
			pl.add_child(h)
			h.start()
			list[i] = h
		elif h != null and (not near or d > GONE_PORT):
			h.queue_free()
			list[i] = null


func _ships(pl: CosmosPlanet, W: Dictionary, fl: Vector3, near: bool, t: float) -> void:
	var ships: Dictionary = W["ships"]
	var aboard: Node = _aboard()
	var all: Array = []
	for ln in W["lines"]:
		all.append([ln, false])
	for bt in W["boats"]:
		all.append([bt, true])
	for e: Array in all:
		var ln: Dictionary = e[0]
		var is_boat: bool = e[1]
		var id := str(ln["id"])
		if CosmosGame.extra.has("sea_sunk") and load("res://scripts/world/life/sea_kraken.gd").sunk(_key(pl), id, t):   # (sunk by the giant squid: gone till her replacement sails)
			if ships.has(id) and ships[id] != aboard:
				(ships[id] as Node).queue_free()
				ships.erase(id)
			continue
		var s: SeaShip = ships.get(id)
		# (made before the hover ships' speeds: timed again - out of your sight, or lying at its berth; never under you)
		if int(ln.get("fmt", 0)) != SeaTraffic.FMT and (s == null or (s != aboard and (s.moored() or s.global_position.distance_to(cosmos.focus().global_position) > RETIME_FAR))):
			if is_boat:
				SeaTraffic.retime_boat(ln, t)
			else:
				SeaTraffic.retime(ln, pl.radius, t)
		# (one of the sailing ships still: made again as a hover ship - the same, out of sight or at its berth)
		if s != null and is_instance_valid(s) and not s.has_meta("hover") and s != aboard and (s.moored() or s.global_position.distance_to(cosmos.focus().global_position) > RETIME_FAR):
			s.queue_free()
			ships.erase(id)
			s = null
		var st := SeaTraffic.boat_state(ln, t) if is_boat else SeaTraffic.state(ln, t)
		var d := fl.distance_to((st["dir"] as Vector3) * pl.radius)
		if s == null and near and d < NEAR_SHIP:
			var m := meshes_for(str(ln["empire"]), str(ln["kind"]), int(ln.get("seed", 0)))
			if m.is_empty():
				continue   # (its kind's meshes on a worker: next look)
			s = SeaShip.new()
			s.sea = self
			s.setup(pl, ln, m, is_boat)
			pl.add_child(s)
			s.pose(t, 0.0)
			ships[id] = s
		elif s != null and s != aboard and (not near or d > GONE_SHIP):
			s.queue_free()
			ships.erase(id)
		if s != null and is_instance_valid(s):   # (shadows only near)
			_ship_crew(s)
			var cast := d < 260.0
			for c in s.get_children():
				if c is MeshInstance3D:
					(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast and c.visible else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A kind's meshes (shared): made on a worker the first time - {} until they're in.
static func meshes_for(empire: String, kind: String, _seed := 0) -> Dictionary:
	var key := "hover|%s|%s" % [empire, kind]   # (since 2026-12-08 the hover ships: hover_ship_look.gd - SeaShipLook's sailing ships before)
	if _meshes.has(key):
		return _meshes[key]
	if not _mesh_jobs.has(key):
		var out := {}
		var look: GDScript = load(HOVER_LOOK)
		_mesh_jobs[key] = [Jobs.add(func(): out["d"] = look.call("build", absi(hash(key)), {"kind": kind, "empire": empire}), false, "sea ship"), out]
		return {}
	var j: Array = _mesh_jobs[key]
	if not Jobs.done(int(j[0])):
		return {}
	if not j[1].has("made"):
		Jobs.wait(int(j[0]))
		j[1]["made"] = {}
	var d: Dictionary = j[1]["d"]
	var made: Dictionary = j[1]["made"]
	var mk := func(arr: Array) -> ArrayMesh:
		var am := ArrayMesh.new()
		if arr[Mesh.ARRAY_VERTEX] != null and not (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return am
	for part in ["hull", "sail", "furled", "lamps", "glow"]:   # (sent a piece a look: two ships' at once were a frame of 25 ms)
		if d.has(part) and not made.has(part):
			made[part] = mk.call(d[part])
			return {}
	_mesh_jobs.erase(key)
	made["oars"] = (d["oars"] as Array).map(mk)
	made["deck"] = d["deck"]
	_meshes[key] = made
	return made


## Every kind's meshes made now (tests, shots, the warm-up).
static func meshes_now(empire: String, kind: String) -> Dictionary:
	var m := meshes_for(empire, kind)
	while m.is_empty():
		var key := "hover|%s|%s" % [empire, kind]
		if _mesh_jobs.has(key):
			Jobs.wait(int(_mesh_jobs[key][0]))
			_mesh_jobs[key][0] = -999   # (done: Jobs.done of an unknown id is true)
		m = meshes_for(empire, kind)
	return m


static func crane_mesh(empire: String) -> ArrayMesh:
	if not _cranes.has(empire):
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, HarbourLook.crane(empire))
		_cranes[empire] = am
	return _cranes[empire]


## The wake's strip: x across (the beam's), z back from the stern (the length's), spreading.
static func wake_mesh() -> ArrayMesh:
	if _wake_mesh == null:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var n := PackedVector3Array()
		var ix := PackedInt32Array()
		var N := 16
		for k in N + 1:
			var a := float(k) / N
			var z := a * SeaShip.WAKE_LEN
			var w := 0.45 + a * 1.6
			for side: float in [-1.0, 1.0]:
				v.append(Vector3(side * w, 0.0, z))
				uv.append(Vector2(0.5 + side * 0.5, a))
				n.append(Vector3.UP)
		for k in N:
			var i := k * 2
			ix.append_array([i, i + 2, i + 1, i + 1, i + 2, i + 3])
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = ix
		_wake_mesh = ArrayMesh.new()
		_wake_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _wake_mesh


static func wake_material() -> ShaderMaterial:
	if _wake_mat == null:
		_wake_mat = ShaderMaterial.new()
		_wake_mat.shader = load("res://shaders/world/sea_wake.gdshader")
	return _wake_mat


## The ship you're aboard (SeaShip), or null.
func _aboard() -> SeaShip:
	var w: Node = cosmos.get("walker") if cosmos else null
	if w == null or not is_instance_valid(w):
		return null
	var d: Variant = w.get("deck")
	if d == null or not is_instance_valid(d) or not (d is SeaShip):
		return null
	return d


## Line `id` of world `pl` (or {}).
func line_of(pl: CosmosPlanet, id: String) -> Dictionary:
	for ln in world(pl).get("lines", []):
		if str(ln["id"]) == id:
			return ln
	return {}


# --- Goods ----------------------------------------------------------------------------------

## The goods moved since its last look: each ship that cast off loaded at its town, each that came in unloaded.
func _goods(pl: CosmosPlanet, W: Dictionary, t: float) -> void:
	var cw := CosmosCaravans.world_of(pl)
	if cw.is_empty():
		return   # (its towns' stocks not made yet: the roads' life - nothing to carry)
	var t0 := float(W["t_goods"])
	W["t_goods"] = t
	if t0 < 0.0 or t < t0:
		return
	var ports: Array = W["ports"]
	for ln: Dictionary in W["lines"]:
		trade(ln, ports, cw, W["cargo"], maxf(t0, t - float(ln["cycle"]) * 2.0), t)


## (Pure: tests) Line `ln`'s trade between `t0` and `t1`: its loads and unloads into the stocks of
## `cw` (CosmosCaravans' world: stock, makes), its hold kept in `cargo` (id -> goods).
static func trade(ln: Dictionary, ports: Array, cw: Dictionary, cargo: Dictionary, t0: float, t1: float) -> void:
	var id := str(ln["id"])
	var hold := int(SeaTraffic.KINDS[str(ln["kind"])]["hold"])
	for ev: Array in SeaTraffic.events(ln, t0, t1):
		var here_i := int(ports[int(ev[2])]["town"])
		var other_port := int(ln["b"]) if int(ev[2]) == int(ln["a"]) else int(ln["a"])
		var there_i := int(ports[other_port]["town"])
		if here_i >= (cw["stock"] as Array).size() or there_i >= (cw["stock"] as Array).size():
			continue
		if str(ev[1]) == "depart":
			if cargo.has(id):
				SeaTraffic.unload(cargo[id], cw["stock"][here_i])   # (anything still aboard: ashore again first)
			cargo[id] = SeaTraffic.load(cw["stock"][here_i], cw["stock"][there_i], cw["makes"][here_i], hold)
		elif cargo.has(id):
			SeaTraffic.unload(cargo[id], cw["stock"][here_i])
			cargo.erase(id)


# --- The cranes, the people -----------------------------------------------------------------

func _cranes_swing(W: Dictionary, t: float) -> void:
	for h in W["harbours"]:
		if h == null or not is_instance_valid(h) or not h.built:
			continue
		var busy := {}
		for id in W["ships"]:
			var s: SeaShip = W["ships"][id]
			if is_instance_valid(s) and s.gang_down() and not s.boat and int(s.st.get("port", -1)) == h.index:
				busy[int(s.ln["berth"][0 if h.index == int(s.ln["a"]) else 1])] = s
		for c: Array in h.cranes:
			var pv: Node3D = c[0]
			var side: float = c[1]
			var yaw := 0.0
			if busy.has(int(c[2])):
				yaw = side * (PI * 0.5 + (0.5 + 0.5 * sin(t * 0.21 + float(c[2]))) * 1.6)
			pv.rotation.y = lerp_angle(pv.rotation.y, yaw, 0.02)


## The people near you: the harbourmasters, each near ship's crew, its dockers while it loads,
## its passengers - wanted where their clocks say; made (nearest first, up to MAX_FIGS), put, freed.
func _figures(t: float) -> void:
	var f: Node3D = cosmos.focus()
	var want := {}   # key -> [global at, up, face, clip, empire, seed, CosmosPlanet]
	for pl in _w:
		if not is_instance_valid(pl):
			continue
		var W: Dictionary = _w[pl]
		for h in W.get("harbours", []):
			if h == null or not is_instance_valid(h) or not h.built or h.global_position.distance_to(f.global_position) > FIG_NEAR + 120.0:
				continue
			var P := SeaPorts.plan(h.port)
			var at: Vector3 = P["master"]
			var g: Vector3 = pl.to_global(SeaPorts.to_world(h.port, pl.radius, at))
			want["hm:%d" % h.index] = [g, (g - pl.global_position).normalized(), pl.global_basis * SeaPorts.dir_world(h.port, pl.radius, at, Vector3(-1, 0, 0)), "idle", str(h.port["empire"]), int(h.port["seed"]) + 11, pl]
		for id in W.get("ships", {}):
			var s: SeaShip = W["ships"][id]
			if not is_instance_valid(s) or s.global_position.distance_to(f.global_position) > FIG_NEAR:
				continue
			_ship_people(s, t, want)
	# (the nearest first)
	var keys: Array = want.keys()
	keys.sort_custom(func(a, b): return (want[a][0] as Vector3).distance_squared_to(f.global_position) < (want[b][0] as Vector3).distance_squared_to(f.global_position))
	keys = keys.slice(0, MAX_FIGS)
	var keep := {}
	for k in keys:
		keep[k] = true
	for k in _figs.keys():
		if not keep.has(k) or not is_instance_valid(_figs[k]):
			if is_instance_valid(_figs[k]):
				_figs[k].queue_free()
			_figs.erase(k)
	var made := 0
	for k in keys:
		var w: Array = want[k]
		var fg: SeaFigure = _figs.get(k)
		if fg == null:
			if made >= 1:
				continue   # (one new a frame)
			made += 1
			fg = SeaFigure.new()
			fg.setup(k, str(w[4]), int(w[5]))
			(w[6] as Node).add_child(fg)
			_figs[k] = fg
		fg.put(w[0], w[1], w[2], w[3])


## A ship's people: its crew at their places (the helmsman at the stern); moored and its gangway
## down, its dockers carrying its cargo (off it for the first half of its stay, onto it after);
## its passengers - those it brought walking off into town, those it takes walking down from the
## gate to the quay's benches, then aboard to the benches on its deck; at sea, sat there.
func _ship_people(s: SeaShip, t: float, want: Dictionary) -> void:
	var emp := str(s.ln["empire"])
	var up := s.global_basis.y
	var id := str(s.ln["id"])
	if s.boat:
		return
	var seats: Array = s.deck["seats"]
	var k0 := int(s.st.get("k", 0))
	var stay := float(s.ln["stay"])
	var into := float(s.st.get("into", 0.0))
	var ferry := str(s.ln["kind"]) == "ferry"
	var nb := func(k: int) -> int: return (1 + absi(hash("%s#%d" % [id, k])) % 4) if ferry else absi(hash("%s#%d" % [id, k])) % 2
	if not s.moored():
		for i in mini(nb.call(k0), seats.size()):   # (at sea: sat on its benches)
			var seat: Array = seats[i]
			want["px:%s:%d:%d" % [id, k0, i]] = [s.to_global(seat[0]), up, s.global_basis * (seat[1] as Vector3), "sit", emp, hash("%s%d%d" % [id, k0, i]), s.planet]
		return
	if s.port.is_empty():
		return
	var P := SeaPorts.plan(s.port)
	var pl := s.planet
	var R := pl.radius
	var G := func(d: Vector3) -> Vector3: return pl.to_global(SeaPorts.to_world(s.port, R, d))
	var gz := float(s.deck["gang_z"])
	var step := s.to_global(Vector3(float(s.deck.get("steps_x", 0.0)) * s.gang_side, float(s.deck["y"]), gz))   # (the boarding steps' foot, the rail's top over them)
	var top := s.to_global(Vector3(float(s.deck["rail_x"]) * s.gang_side, s.rail_top(), gz))
	var foot := s.to_global(s.gang_end)
	var gate: Vector3 = G.call(P["gate"] + Vector3(0, 0, 4))
	var waits: Array = P["wait"]
	var bench: Vector3 = G.call((waits[absi(hash(id)) % waits.size()] as Vector3) + Vector3(0, 0, 0.8))
	var gang_ok := s.gang_k > 0.99
	# Those it brought: off and away into town.
	for i in mini(nb.call(k0), seats.size()):
		var seat: Array = seats[i]
		var key := "px:%s:%d:%d" % [id, k0, i]
		var c0 := 14.0 + i * 7.0
		if into < c0 or not gang_ok and into < 30.0:
			want[key] = [s.to_global(seat[0]), up, s.global_basis * (seat[1] as Vector3), "sit", emp, hash("%s%d%d" % [id, k0, i]), pl]
			continue
		var path := [s.to_global(seat[0]), step, top, foot, gate]
		var a := SeaFigure.along(path, into - c0)
		if not a[2]:
			want[key] = [a[0], up, a[1], "walk", emp, hash("%s%d%d" % [id, k0, i]), pl]
	# Those it takes: in from the gate, a wait on the bench, aboard.
	var k1 := k0 + 1
	for i in mini(nb.call(k1), seats.size()):
		var seat: Array = seats[i]
		var key := "px:%s:%d:%d" % [id, k1, i]
		var a0 := stay - 170.0 + i * 7.0
		var b0 := stay - 80.0 + i * 9.0
		var sd := hash("%s%d%d" % [id, k1, i])
		if into < a0:
			continue
		if into < b0:
			var a := SeaFigure.along([gate, bench + (s.global_basis.x * (i * 0.7))], into - a0)
			want[key] = [a[0], up, a[1] if not a[2] else s.global_position - (a[0] as Vector3), "walk" if not a[2] else "idle", emp, sd, pl]
			continue
		var path := [bench + s.global_basis.x * (i * 0.7), foot, top, step, s.to_global(seat[0])]
		var a := SeaFigure.along(path, into - b0)
		want[key] = [a[0], up, a[1] if not a[2] else s.global_basis * (seat[1] as Vector3), "walk" if not a[2] else "sit", emp, sd, pl]
	# The dockers: its cargo off it, then aboard.
	if gang_ok and str(s.ln["kind"]) == "merchant":
		var cargo: Array = s.deck["cargo"]
		var bi: int = s.ln["berth"][0 if int(s.st["port"]) == int(s.ln["a"]) else 1]
		var stacks: Array = P["stacks"]
		var stack: Vector3 = G.call(stacks[bi % stacks.size()] + Vector3(0, 0, 1.4))
		for k in 2:
			var c: Vector3 = cargo[k % maxi(cargo.size(), 1)] if not cargo.is_empty() else Vector3.ZERO
			var path := [s.to_global(c + Vector3(0, -0.8, 0) + Vector3(0, 0, 1.2)), step, top, foot, stack]
			var L := SeaFigure.length_of(path)
			var cyc := L / 1.2 * 2.0 + 6.0
			var tt := fposmod(into - 12.0 - k * 9.0, cyc)
			var unloading := into < stay * 0.5
			var out_leg := tt < L / 1.2 + 3.0
			var p2 := path.duplicate()
			if not out_leg:
				p2.reverse()
				tt -= L / 1.2 + 3.0
			var a := SeaFigure.along(p2, tt - 1.5, 1.2)
			var carrying := (out_leg and unloading) or (not out_leg and not unloading)
			want["dk:%s:%d" % [id, k]] = [a[0], up, a[1], ("carry" if not a[2] else "carry_idle") if carrying else ("walk" if not a[2] else "idle"), emp, int(s.ln["seed"]) + 40 + k, pl]


# --- You: aboard, ashore, your passage -------------------------------------------------------

func _walker(delta: float) -> void:
	var w: CosmosWalker = cosmos.get("walker")
	_rest_check()
	if not _restore.is_empty():
		_restore_aboard(w if w != null and is_instance_valid(w) else null)
		return
	if w == null or not is_instance_valid(w):
		CosmosGame.extra.erase("sea")
		return
	var s := _aboard()
	if s:
		var l := s.to_local(w.global_position)
		# Off the gangway's foot onto the pier.
		if s._on_gang(l) and absf(l.x) > absf(s.gang_end.x) - 0.25 and w.velocity.dot(s.global_basis.x * s.gang_side) > 0.2:
			w.planet = s.planet
			w.set_deck(null)
			_ashore(s)
			return
		# Over the side: into the sea.
		if s.floorless(l) and l.y < float(s.deck["y"]) - 0.6:
			w.planet = s.planet
			w.set_deck(null)
			if w.seat.size() > 0:
				w.stand_up()
			cosmos.hud.flash("Overboard! Swim for it - the %s won't wait" % _title(s.ln), 4.0)
			return
		_note_t -= delta
		if _note_t <= 0.0:
			_note_t = 0.5
			CosmosGame.extra["sea"] = {"planet": str(s.planet.rec.get("name", "")), "line": str(s.ln["id"]), "dl": [l.x, l.y, l.z]}
			CosmosGame.extra["sea_ticket"] = ticket.duplicate()
		return
	CosmosGame.extra.erase("sea")
	if w.deck != null or w.planet == null:
		return
	# Up a gangway from the pier: a ship you've passage on (its crew turn anyone else back).
	var W := world(w.planet)
	for id in W.get("ships", {}):   # (their hulls solid from outside)
		var x: SeaShip = W["ships"][id]
		if is_instance_valid(x) and x.global_position.distance_to(w.global_position) < float(x.deck["len"]) * 0.6 + 2.0:
			_hull_out(w, x)
	for id in W.get("ships", {}):
		var x: SeaShip = W["ships"][id]
		if not is_instance_valid(x) or not x.gang_down():
			continue
		var l := x.to_local(w.global_position)
		var foot := x.gang_end
		if Vector2(l.x - foot.x, l.z - foot.z).length() > 1.3 or absf(l.y - foot.y) > 1.2:
			if _stopped_at == id and Vector2(l.x - foot.x, l.z - foot.z).length() > 4.0:
				_stopped_at = ""
			continue
		if w.velocity.dot(-x.global_basis.x * x.gang_side) < 0.2:
			continue
		if not _has_passage(x):
			if _stopped_at != id:
				_stopped_at = id
				cosmos.hud.flash("The %s's bosun bars the gangway: \"Passage first - the harbourmaster sells it.\"" % _title(x.ln), 4.0)
			continue
		w.set_deck(x)
		cosmos.hud.flash("Up the gangway of the %s" % _title(x.ln))
		return


## The NPC ships flying near you: each its pilot in its cockpit's seat (vessel_crew.gd's "Crew" on its hull's holder,
## seen through the canopy - its design's layout "pilot": his eyes) while it flies; none down on a pad (its crew are
## inside then - ShipCrew), none on a hired ride (its pilot's the one who was hired) - nor far off.
func _pilots() -> void:
	var f: Node3D = cosmos.focus()
	var list: Variant = cosmos.get("npc_ships")
	if f == null or not list is Array:
		return
	for x in list:
		if not is_instance_valid(x):
			continue
		var hold := (x as Node3D).get_node_or_null("Hull") as Node3D
		if hold == null:
			continue
		var c := hold.get_node_or_null("Crew")
		if x.global_position.distance_to(f.global_position) > 400.0:
			if c:
				hold.remove_child(c)
				c.queue_free()
			continue
		var lay: Dictionary = ShipRig.layout(x)
		if not lay.has("pilot"):
			continue
		var eye: Vector3 = lay["pilot"]
		c = VC.ensure(x, [{"role": "pilot", "at": eye + Vector3(0, -1.2, -0.03), "face": Vector3(0, 0, -1), "clip": "sit", "title": "pilot"}],
			str(x.get("faction")) if str(x.get("faction")) != "" else "minoa", x.get_instance_id() % 100000, hold)
		var flying: bool = float(x.get("_gear_k")) < 0.05 and (x.get("hire") as Dictionary).is_empty()
		c.set_meta("on", flying)


## A ship's crew aboard (vessel_crew.gd - a child "Crew", made if missing): its helmsman at the helm aft, his hands
## on the steering oars' tiller; its deckhands at their places (SeaShipLook's deck["crew"]).
func _ship_crew(s: SeaShip) -> void:
	var cr: Array = s.deck.get("crew", [])
	var spots: Array = []
	for k in cr.size():
		if k == 0:
			var helm := {"role": "helm", "at": cr[0], "face": Vector3(0, 0, -1), "clip": "console", "title": "helmsman"}
			if not s.has_meta("hover"):
				helm["prop"] = "tiller"   # (a sailing ship's steering oars: their tiller under his hands; a hover ship's console's its look's)
			spots.append(helm)
		else:
			spots.append({"role": "hand", "at": cr[k], "face": Vector3(1 if k % 2 == 0 else -1, 0, 0.6), "clip": "idle", "title": "fisherman" if s.boat else "deckhand"})
	VC.ensure(s, spots, str(s.ln["empire"]), int(s.ln.get("seed", 0)))


## A ship's hull solid against you from outside (on a pier, in the water): put out of its box - not on its gangway, nor
## at its rail over the boarding steps where it's let down.
func _hull_out(w: Node3D, x: SeaShip) -> void:
	var l := x.to_local(w.global_position)
	var L := float(x.deck["len"])
	var B := float(x.deck["beam"])
	if l.y > x.rail_top() + 0.05 or l.y + 1.8 < -float(x.deck["draft"]):
		return
	if x._on_gang(l) or (x.gang_side != 0.0 and absf(l.z - float(x.deck["gang_z"])) < 0.9 and l.x * x.gang_side > 0.0):
		return
	var gx := B * 0.5 + CosmosWalker.BODY_R
	var gz := L * 0.5 + CosmosWalker.BODY_R
	if absf(l.x) >= gx or absf(l.z) >= gz:
		return
	if gx - absf(l.x) < gz - absf(l.z):
		l.x = gx * (1.0 if l.x >= 0.0 else -1.0)
	else:
		l.z = gz * (1.0 if l.z >= 0.0 else -1.0)
	w.global_position = x.to_global(l)


## Where a ship is bound (its harbour's name): moored, the next; under way, the one it's making for.
func dest_name(x: SeaShip) -> String:
	var pi := int(x.st.get("from" if x.moored() else "port", -1))
	return str(port_rec(x.planet, pi).get("name", "the next harbour")) if pi >= 0 else "the fishing grounds"


## What one of a ship's people says.
func _crew_line(x: SeaShip, k: int) -> Array:
	var c := VC.of(x)
	var spots: Array = c.get_meta("spots", []) if c else []
	var role := str(spots[k].get("role", "")) if k < spots.size() else ""
	var title := str(spots[k].get("title", "deckhand")) if k < spots.size() else "deckhand"
	if x.boat:
		return ["The " + title, "Out to the grounds and home with the catch - same as every day. The sea's kind today."]
	if role == "helm":
		return ["The " + title, "The %s, bound for %s. I keep her head to the wind - you keep off my tiller." % [_title(x.ln), dest_name(x)]]
	return ["The " + title, "Bound for %s. Mind the lines on deck." % dest_name(x)]


func _title(ln: Dictionary) -> String:
	return "%s %s" % [str(SeaTraffic.KINDS[str(ln["kind"])]["title"]), str(ln["name"])]


func _has_passage(x: SeaShip) -> bool:
	return not ticket.is_empty() and str(ticket.get("line", "")) == str(x.ln["id"]) and str(ticket.get("planet", "")) == _key(x.planet)


## Off a ship onto a pier: the passage done if it's the harbour you were bound for.
func _ashore(s: SeaShip) -> void:
	var at := int(s.st.get("port", -1))
	var name := str(port_rec(s.planet, at).get("name", "the quay"))
	if not ticket.is_empty() and int(ticket.get("to", -1)) == at:
		ticket = {}
		CosmosGame.extra.erase("sea_ticket")
		cosmos.hud.flash("Down the gangway at %s - your passage done" % name, 4.0)
	else:
		cosmos.hud.flash("Down the gangway onto the pier of %s" % name)
	CosmosGame.extra.erase("sea")


## (A save made aboard) Back aboard: set down on its world where its ship is now, then onto its deck.
func _restore_aboard(w: Variant) -> void:
	var pl: CosmosPlanet = null
	for p: CosmosPlanet in cosmos.planets:
		if str(p.rec.get("name", "")) == str(_restore.get("planet", "")):
			pl = p
	if pl == null:
		_restore = {}
		return
	var W := _world(pl)
	if not W["ready"]:
		return
	var ln := line_of(pl, str(_restore.get("line", "")))
	if ln.is_empty():
		_restore = {}
		return
	var s: SeaShip = (W["ships"] as Dictionary).get(str(ln["id"]))
	if s == null or not is_instance_valid(s) or w == null:
		if not _restore.has("placed"):
			_restore["placed"] = true
			var st := SeaTraffic.state(ln, Galaxy.time)
			var at: Vector3 = (st["dir"] as Vector3) * (pl.radius + 2.0)
			cosmos.call("_set_down_on_world", str(pl.rec.get("name", "")), [at.x, at.y, at.z])
		return
	var dl: Array = _restore.get("dl", [0, 0, 0])
	w.planet = pl
	w.set_deck(s)
	w.global_position = s.to_global(s.on_deck(Vector3(float(dl[0]), float(dl[1]), float(dl[2]))))
	w.set_deck(s)
	w.velocity = Vector3.ZERO
	_restore = {}
	cosmos.hud.flash("Aboard the %s" % _title(ln))


## Resting on a bench at sea: the hours pass REST_SCALE times quicker - till you get up or it's in.
func _rest_check() -> void:
	var w: CosmosWalker = cosmos.get("walker") if cosmos else null
	var s := _aboard()
	var want: bool = w != null and s != null and not w.seat.is_empty() and w.seat.get("sea", false) and not s.moored() and int(s.st.get("leg", 0)) == 3
	if want != _resting:
		_resting = want
		Engine.time_scale = REST_SCALE if want else 1.0
		if want:
			cosmos.hud.flash("Resting on the bench - the hours pass (move to get up)", 3.0)
		elif w != null and s != null and not w.seat.is_empty():
			cosmos.hud.flash("Coming into harbour")


# --- Talking and doing (Cosmos.terminal_here / use_terminal) ---------------------------------

## What a click does here, if anything to do with the sea: [text, "sea:..."], or [].
func prompt() -> Array:
	var w: CosmosWalker = cosmos.get("walker")
	if w == null:
		return []
	var rv := get_node_or_null("Rivers")   # (aboard a river barge: river_boats.gd)
	if rv and rv.has_method("prompt"):
		var r: Array = rv.prompt()
		if not r.is_empty():
			return r
	var s := _aboard()
	if s:
		if not w.seat.is_empty():
			return ["Get up from the bench", "sea:stand"]
		var l := s.to_local(w.global_position)
		var who := VC.near(s, l)
		if not who.is_empty():
			return ["Talk to the %s" % str(who["title"]), "sea:crew:%s:%d" % [str(s.ln["id"]), int(who["k"])]]
		var seats: Array = s.deck["seats"]
		for i in range(seats.size() - 1, -1, -1):
			var at: Vector3 = seats[i][0]
			if Vector2(l.x - at.x, l.z - at.z).length() < 1.2:
				return ["Sit on the bench" + (" and rest (the voyage passes quicker)" if not s.moored() else ""), "sea:sit:%d" % i]
		return []
	if w.deck != null or w.planet == null:
		return []
	for id in world(w.planet).get("ships", {}):   # (in the water by a ship's side: climb aboard)
		var x: SeaShip = world(w.planet)["ships"][id]
		if not is_instance_valid(x) or x.global_position.distance_to(w.global_position) > float(x.deck["len"]) * 0.6 + 3.0:
			continue
		var l := x.to_local(w.global_position)
		if absf(l.x) < float(x.deck["beam"]) * 0.5 + 1.6 and absf(l.z) < float(x.deck["len"]) * 0.45 and l.y < float(x.deck["y"]) - 0.4 \
				and absf(float(x.st.get("speed", 0.0))) < CLIMB_V:
			return ["Climb aboard the %s" % _title(x.ln), "sea:climb:%s" % id]
	for h in world(w.planet).get("harbours", []):
		if h == null or not is_instance_valid(h) or not h.built:
			continue
		var g := w.planet.to_global(SeaPorts.to_world(h.port, w.planet.radius, SeaPorts.plan(h.port)["master"]))
		if g.distance_to(w.global_position) < 3.2:
			return ["Talk to the harbourmaster", "sea:master:%d" % h.index]
	return []


func use(id: String) -> void:
	var w: CosmosWalker = cosmos.get("walker")
	if w == null:
		return
	if id.begins_with("sea:river:"):   # (a river barge's: river_boats.gd)
		var rv := get_node_or_null("Rivers")
		if rv:
			rv.use(id.trim_prefix("sea:"))
		return
	if id == "sea:stand":
		w.stand_up()
	elif id.begins_with("sea:sit:"):
		var s := _aboard()
		if s:
			var seat: Array = s.deck["seats"][int(id.trim_prefix("sea:sit:"))]
			w.sit({"kind": "sit", "face": seat[1], "who": null, "sea": true}, seat[0])
	elif id.begins_with("sea:crew:"):
		var parts := id.trim_prefix("sea:crew:").rsplit(":", true, 1)
		var x: SeaShip = world(w.planet).get("ships", {}).get(parts[0]) if w.planet else null
		if x != null and is_instance_valid(x) and parts.size() == 2:
			cosmos.converse([_crew_line(x, int(parts[1]))], [])
	elif id.begins_with("sea:climb:"):
		var x: SeaShip = world(w.planet).get("ships", {}).get(id.trim_prefix("sea:climb:")) if w.planet else null
		if x != null and is_instance_valid(x):
			w.set_deck(null)
			w.global_position = x.to_global(x.on_deck(x.to_local(w.global_position)))
			w.set_deck(x)
			w.velocity = Vector3.ZERO
			cosmos.hud.flash("Up over the side of the %s" % _title(x.ln))
	elif id.begins_with("sea:master:"):
		talk_master(w.planet, int(id.trim_prefix("sea:master:")))


## The ships serving harbour `pi` of `pl` and when: [[line, "in port till ..." / "due ...", departs (time), fare]].
func timetable(pl: CosmosPlanet, pi: int, t: float) -> Array:
	var out: Array = []
	for ln: Dictionary in world(pl).get("lines", []):
		if int(ln["a"]) != pi and int(ln["b"]) != pi:
			continue
		var dep := SeaTraffic.next_sailing(ln, pi, t)
		var st := SeaTraffic.state(ln, t)
		var here := bool(st["moored"]) and int(st["port"]) == pi
		out.append([ln, here, dep, SeaTraffic.fare(ln)])
	out.sort_custom(func(a, b): return float(a[2]) < float(b[2]))
	return out


static func _mins(s: float) -> String:
	var m := roundi(s / 60.0)
	return "in a minute or so" if m <= 1 else "in %d minutes" % m


func talk_master(pl: CosmosPlanet, pi: int) -> void:
	var p := port_rec(pl, pi)
	if p.is_empty():
		return
	var who := "The harbourmaster of %s" % str(p["name"])
	var t: float = Galaxy.time
	var tt := timetable(pl, pi, t)
	var ports: Array = ports_of(pl)
	var lines := [[who, "Welcome to %s. Ships, cargo and passage - what'll it be?" % str(p["name"])]]
	if tt.is_empty():
		lines.append([who, "No ship calls here - our boats fish, that's all. The sea's no road from this shore."])
		cosmos.converse(lines, [])
		return
	var said := []
	for e: Array in tt:
		var ln: Dictionary = e[0]
		var other := int(ln["b"]) if int(ln["a"]) == pi else int(ln["a"])
		var dest := str(ports[other]["name"])
		said.append("the %s %s for %s - %s, sails %s (%d dr)" % [str(SeaTraffic.KINDS[str(ln["kind"])]["title"]), str(ln["name"]), dest,
			"in now" if e[1] else "due in before", _mins(float(e[2]) - t), int(e[3])])
	lines.append([who, "Sailing from here: " + "; ".join(said) + "."])
	var ship_note := _ship_note(pl)
	if ship_note != "":
		lines.append([who, ship_note])
	var choices: Array = []
	for e: Array in tt:
		var ln: Dictionary = e[0]
		var other := int(ln["b"]) if int(ln["a"]) == pi else int(ln["a"])
		var dest := str(ports[other]["name"])
		var fare := int(e[3])
		choices.append(["Passage to %s on the %s (%d dr)" % [dest, str(ln["name"]), fare], func(): _buy(pl, ln, pi, other, fare, who)])
	if not ticket.is_empty():
		choices.append(["My passage?", func():
			cosmos.converse([[who, "Your passage: the %s to %s. Up her gangway when she's in - she's at the pier on her day, the crew'll know you." % [str(ticket.get("name", "")), str(ticket.get("dest", ""))]]], [])])
	choices.append(["Farewell", func(): cosmos.converse([[who, "Fair winds."]], [])])
	cosmos.converse(lines, choices)


## What the harbourmaster says of your own ship if you'd be leaving it behind, else "".
func _ship_note(pl: CosmosPlanet) -> String:
	if not CosmosGame.has_ship() or cosmos.get("ship_elsewhere"):
		return ""
	var sh: Node3D = cosmos.get("ship")
	if sh == null or not is_instance_valid(sh):
		return ""
	if sh.global_position.distance_to(pl.global_position) > pl.radius * 1.5:
		return ""
	return "Your own ship stays where you left it - it'll be there when you come back for it."


func _buy(pl: CosmosPlanet, ln: Dictionary, from: int, to: int, fare: int, who: String) -> void:
	if not CosmosGame.data.spend(fare):
		cosmos.converse([[who, "That's %d drachmas - come back when your purse is fuller." % fare]], [])
		return
	var ports := ports_of(pl)
	ticket = {"planet": _key(pl), "line": str(ln["id"]), "from": from, "to": to, "fare": fare, "name": str(ln["name"]), "dest": str(ports[to]["name"])}
	CosmosGame.extra["sea_ticket"] = ticket.duplicate()
	var dep := SeaTraffic.next_sailing(ln, from, Galaxy.time)
	var where := "at the pier now - up her gangway" if bool(SeaTraffic.state(ln, Galaxy.time)["moored"]) and int(SeaTraffic.state(ln, Galaxy.time)["port"]) == from else "due in - wait on the quay"
	cosmos.converse([[who, "Done: %d drachmas, passage to %s on the %s. She's %s; she sails %s." % [fare, str(ports[to]["name"]), str(ln["name"]), where, _mins(dep - Galaxy.time)]]], [])


# --- The maps, the compass, the walker's floors ----------------------------------------------

## The harbours on the compass near you: [[global, name]].
static func marks(c: Node) -> Array:
	var out: Array = []
	var w: Node = c.get("walker") if c else null
	if w == null or w.get("planet") == null:
		return out
	var pl: CosmosPlanet = w.planet
	for p in ports_of(pl):
		var g := pl.to_global(SeaPorts.frame(p, pl.radius).origin)
		if g.distance_to(w.global_position) < 3500.0:
			out.append([g, str(p["name"])])
	return out


static func _live(pl: CosmosPlanet) -> Array:
	var c: Node = pl.get_parent() if pl and pl.is_inside_tree() else null
	while c != null and c.get_node_or_null("Sea") == null:
		c = c.get_parent()
	var sea := of(c) if c else null
	if sea == null or not sea._w.has(pl):
		return []
	return sea._w[pl]["harbours"]


## A harbour's stone under planet-local `local` (its quays, piers, steps, the yard): metres over
## the world's radius, or -INF.
static func floor_at(pl: CosmosPlanet, local: Vector3) -> float:
	if pl == null or pl.shape == null or pl.shape.sea != 1:
		return -INF
	var best := -INF
	for h in _live(pl):
		if h == null or not is_instance_valid(h) or not h.built:
			continue
		var d: Vector3 = h.design_of(local)
		if d == Vector3.INF or absf(d.x) > 140.0 or d.z < -90.0 or d.z > 260.0:
			continue
		var top: float = h.floor_top(d)
		if top > -INF:
			best = maxf(best, SeaPorts.QUAY_H + top)
	return best


## The walker kept out of a harbour's buildings and stacks.
static func push_walker(w: CosmosWalker) -> void:
	var pl := w.planet
	if pl == null or pl.shape == null or pl.shape.sea != 1:
		return
	for h in _live(pl):
		if h == null or not is_instance_valid(h) or not h.built:
			continue
		var local := pl.to_local(w.global_position)
		var d: Vector3 = h.design_of(local)
		if d == Vector3.INF or absf(d.x) > 140.0 or d.z < -90.0 or d.z > 260.0:
			continue
		var mv: Vector3 = h.push(d, CosmosWalker.BODY_R)
		if mv != Vector3.ZERO:
			w.global_position = pl.to_global(SeaPorts.to_world(h.port, pl.radius, d + mv))
