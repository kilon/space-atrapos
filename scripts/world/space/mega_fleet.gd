extends Node
## The megaship's fleet in this system (the 3D game): the megaship itself (megaship.gd - one of Cosmos's stations:
## docked at, its ports walked, its market and the rest), sailed where its way puts it at the galaxy's time
## (Megaships.leg: high over a world - one of its towns, a gas giant's clouds - then over the whole system on
## to the next, rising out and setting down, turning to its course and back), carrying what's aboard or close by
## with it (your ship on its pads or in its ports, the camera, the traders on its decks: moved as it moves); its
## escorts - the empire's warships in formation round it, breaking off to fight the raiders and invaders that come
## near it; its pod of space whales swimming in its wake; and the lifts between its ports and its city
## (mega_city.gd). Made the first time it's asked for (`of`: Cosmos's build, and its towns' tick - after a hot reload
## too). A script of its own, no class name: loaded by path. Its state in `s` (new keys need no restart).

const MS := "res://scripts/sim/megaships.gd"
const SHIP := "res://scripts/world/space/megaship.gd"
const CITY := "res://scripts/world/space/mega_city.gd"
const BELLY := 8000.0           # m: its belly over the highest ground under it (2026-12-22, the user, twice: "do not allow the megaship to come so close to planets")
const GAS_OFF := 8000.0         # m: its fins' tips over a gas giant's cloud tops
const KEEP := 8600.0            # m: its middle never nearer any world's ground level than this, wherever it is (under BELLY + UNDER: its holds stand outside it)
const OVER := 34000.0           # m: how far its way arches over the plane the worlds go round in
const ASIDE := 620.0            # m: its middle off to the side of the town it visits (its landing field clear)
const UNDER := 650.0            # m: from its middle down to the tips of its fins
const ESCORT_NEAR := 30000.0    # m: its escorts made within this of you
const FIGHT := 9000.0           # m round it: raiders and invaders its escorts go for
const SLOTS := [Vector3(-1500, 400, -1300), Vector3(1500, 400, -1300), Vector3(-1700, -350, 800), Vector3(1700, -350, 800),
	Vector3(0, 900, 2600), Vector3(0, -1000, -2300)]
## The whales of its pod: [where (its own space: astern and over it), species, length].
const WHALES := [[Vector3(-1100, 900, 2900), 0, 520.0], [Vector3(1000, 1150, 3500), 0, 440.0], [Vector3(-400, 1400, 4200), 1, 300.0],
	[Vector3(1500, 750, 2500), 2, 260.0]]
const LIFT_TIME := 1.4          # s in the lift

var cosmos: Node
var s := {}


static func of(c: Node) -> Node:
	var f := c.get_node_or_null("MegaFleet")
	if f == null:
		f = load("res://scripts/world/space/mega_fleet.gd").new()
		f.name = "MegaFleet"
		f.cosmos = c
		c.add_child(f)
	return f


## The megaship here (made if missing), or null where none sails.
func mega() -> Node3D:
	var m = s.get("mega")
	return m if m != null and is_instance_valid(m) else null


## The system's build (cw_base): its megaship made a piece a loading step - its scripts, its parts laid out, their
## solids, its city - not all in one frame.
func build_staged() -> void:
	if cosmos == null or cosmos.planets.is_empty() or mega() != null:
		return
	var rec: Dictionary = load(MS).record(str(cosmos.system_id))
	if rec.is_empty():
		return
	var S: GDScript = load(SHIP)
	await cosmos._stage()
	var C: GDScript = load(CITY)
	await cosmos._stage()
	var m: Node3D = S.new()
	m.setup(rec, true)
	cosmos.world.add_child(m)
	cosmos.stations.append(m)
	s["mega"] = m
	m.global_transform = _target()
	await cosmos._stage()
	m.finish()
	await cosmos._stage()
	var city: Node3D = C.new()
	city.setup(str(rec.get("empire", "")), hash(str(rec["id"])))
	m.add_child(city)
	city.position = m.CITY_AT


## Its megaship made if this system has one (and isn't yet), and put where it is now.
func ensure() -> void:
	if cosmos == null or cosmos.planets.is_empty():
		return
	var rec: Dictionary = load(MS).record(str(cosmos.system_id))
	var m := mega()
	if rec.is_empty():
		if m:
			cosmos.stations.erase(m)
			m.queue_free()
			s.erase("mega")
		return
	if m:
		return
	m = load(SHIP).new()
	m.setup(rec, false)
	cosmos.world.add_child(m)
	cosmos.stations.append(m)
	s["mega"] = m
	m.global_transform = _target()
	var city: Node3D = load(CITY).new()
	city.setup(str(rec.get("empire", "")), hash(str(rec["id"])))
	m.add_child(city)
	city.position = m.CITY_AT


const Pace := preload("res://scripts/core/pace.gd")
const FLEET_NEAR := 12000.0
const FLEET_HZ := 20.0


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	if cosmos == null or not cosmos.built or get_tree().paused:
		return
	s["ens_t"] = float(s.get("ens_t", 0.0)) - delta
	if float(s["ens_t"]) <= 0.0:   # (twice a second, not each frame: its record looked up - the system's planets listed)
		s["ens_t"] = 0.5
		ensure()
	var m := mega()
	if m == null:
		return
	# (far off - past FLEET_NEAR m of its hull - its fleet flown FLEET_HZ times a second: a pixel or less a step)
	if cosmos.focus() != null and m.global_position.distance_to(cosmos.focus().global_position) > FLEET_NEAR:
		delta = Pace.due(m, delta, FLEET_HZ)
		if delta <= 0.0:
			return
	_move(m, delta)
	_foes(m, delta)
	_escorts(m, delta)
	_whales(m)
	_lift(m, delta)
	s["rec_t"] = float(s.get("rec_t", 0.0)) - delta
	if float(s["rec_t"]) <= 0.0:   # (its record's place on the map: the economy's, the missions')
		s["rec_t"] = 2.0
		var p: Vector3 = m.global_position + cosmos.origin
		m.record["pos"] = Vector2(p.x, p.z) / PlanetShape.PX_TO_M
		var w = cosmos.walker
		var aboard: bool = (cosmos.dock_station == m and (cosmos.docked or cosmos.is_docking())) or (cosmos.hangar != null and is_instance_valid(cosmos.hangar) and cosmos.hangar.station == m) \
			or (w != null and w.deck != null and w.deck.get_parent() == m)
		var hull := m.get_node_or_null("Hull") as MeshInstance3D
		var bare := hull != null and (hull.mesh == null or hull.mesh.get_surface_count() == 0)   # (its hull came out empty: older code)
		if (int(m.get_meta("design", 1)) != int(load(SHIP).DESIGN) or bare) and not aboard:   # (an older design of it - a live change: built again)
			cosmos.stations.erase(m)
			m.queue_free()
			s.erase("mega")


# --- Its way ---------------------------------------------------------------------------------------------------

## Where it is now (the world's): held over a world, or between two.
func _target() -> Transform3D:
	var pin: Array = s.get("pin", [])   # (a session's own: held over one spot of a world - [world id, its frame there])
	if pin.size() == 2 and _planet(str(pin[0])) != null:
		return _planet(str(pin[0])).global_transform * (pin[1] as Transform3D)
	var L: Dictionary = load(MS).leg(str(cosmos.system_id), Galaxy.time + float(s.get("shift", 0.0)))   # (shift: a session's own - its way ahead or behind, never saved)
	var A := _planet(str(L.get("from", "")))
	var m := mega()
	if A == null:
		return m.global_transform if m else Transform3D(Basis.IDENTITY, Vector3(0, 0, 40000))
	var n := int(L["n"])
	var ha := _hold(A, n)
	ha.origin = _keep_off(ha.origin)
	var B := _planet(str(L["to"]))
	if bool(L["hold"]) or B == null:
		return ha
	var hb := _hold(B, n + 1)
	hb.origin = _keep_off(hb.origin)
	var k := float(L["k"])
	var u := smoothstep(0.0, 1.0, k)
	var outa := (ha.origin - A.global_position).normalized()
	var outb := (hb.origin - B.global_position).normalized()
	var p0 := ha.origin
	var p3 := hb.origin
	# (over the system, not across it: the worlds go round in one plane - it climbs away from its world and out of the
	# plane, passes high over the rest and comes down on the next)
	var side := 1.0 if outa.y + outb.y >= 0.0 else -1.0
	var lift := Vector3.UP * side * OVER
	var p1 := p0 + outa * OVER * 0.9 + lift
	var p2 := p3 + outb * OVER * 0.9 + lift
	var v := 1.0 - u
	var pos := _keep_off(p0 * v * v * v + p1 * 3.0 * v * v * u + p2 * 3.0 * v * u * u + p3 * u * u * u)
	var chord := p3 - p0
	var upm := outa + outb
	if upm.length() < 0.01:
		upm = Vector3.UP
	if absf(chord.normalized().dot(upm.normalized())) > 0.98:
		upm = upm.cross(Vector3.RIGHT)
	var qm := Basis.looking_at(chord.normalized(), upm.normalized()).get_rotation_quaternion()
	var qa := ha.basis.get_rotation_quaternion()
	var qb := hb.basis.get_rotation_quaternion()
	var q := qm
	if k < 0.2:
		q = qa.slerp(qm, smoothstep(0.0, 0.2, k))
	elif k > 0.8:
		q = qm.slerp(qb, smoothstep(0.8, 1.0, k))
	return Transform3D(Basis(q), pos)


## `p` moved out of every world's KEEP (and well off the star), the nearest way out: where nothing's near, as it is.
func _keep_off(p: Vector3) -> Vector3:
	for pass_ in 3:   # (two worlds near each other: out of one may be into the other's)
		var moved := false
		for pl: CosmosPlanet in cosmos.planets:
			var d := p - pl.global_position
			var keep := pl.radius + KEEP
			if d.length_squared() < keep * keep:
				p = pl.global_position + (d.normalized() if d.length() > 1.0 else Vector3.UP) * keep
				moved = true
		if cosmos.star:
			var d: Vector3 = p - cosmos.star.global_position
			var keep := float(cosmos.star.radius) * 2.0 + 8000.0
			if d.length_squared() < keep * keep:
				p = cosmos.star.global_position + (d.normalized() if d.length() > 1.0 else Vector3.UP) * keep
				moved = true
		if not moved:
			break
	return p


func _planet(id: String) -> CosmosPlanet:
	for p: CosmosPlanet in cosmos.planets:
		if str(p.rec.get("id", "")) == id:
			return p
	return null


## Its hold over world `pl` on leg `n` (the world's frame, worked out once a hold): over one of its towns, a little
## to the side, its belly BELLY over the highest ground round it - or a gas giant's cloud tops, its keel in them.
func _hold(pl: CosmosPlanet, n: int) -> Transform3D:
	var key := "%s:%d" % [str(pl.rec.get("id", "")), n]
	var holds: Dictionary = s.get_or_add("holds", {})
	if not holds.has(key):
		if holds.size() > 8:
			holds.clear()
		holds[key] = hold_local(pl, n)
	return pl.global_transform * (holds[key] as Transform3D)


static func hold_local(pl: CosmosPlanet, n: int) -> Transform3D:
	var R := pl.radius
	var sh: PlanetShape = pl.shape
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [str(pl.rec.get("id", "")), n])
	var a := rng.randf() * TAU
	var d := Vector3(cos(a), rng.randf_range(-0.35, 0.35), sin(a)).normalized()
	var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := t1.rotated(d, rng.randf() * TAU)
	if sh.kind == "gas":
		return Transform3D(Basis.looking_at(fwd, d), d * (R + UNDER + GAS_OFF))
	if not pl.towns.is_empty():   # (beside one of its towns: over its roofs' edge, its landing field clear)
		var t: Dictionary = pl.towns[posmod(n, pl.towns.size())]
		var td: Vector3 = t["dir"]
		fwd = (t["t1"] as Vector3).rotated(td, rng.randf() * TAU)
		d = (td * R + fwd.cross(td).normalized() * ASIDE).normalized()
		fwd = (fwd - d * fwd.dot(d)).normalized()
	var side := fwd.cross(d).normalized()
	var top := 0.0   # (its belly over the highest ground under it - the sea's top at least)
	for i in 5:
		for j in 5:
			var o := side * (i - 2) * 240.0 + fwd * (j - 2) * 1250.0
			top = maxf(top, sh.height((d * R + o).normalized()))
	return Transform3D(Basis.looking_at(fwd, d), d * (R + top + BELLY + UNDER))


## Put where its way has it now - and what's aboard or close by carried with it: your ship (on its pads, in its
## ports, flying near), the camera with it, you on foot near it (off its decks: they carry you), the ships near.
func _move(m: Node3D, delta: float) -> void:
	var T := _target()
	var cur: Transform3D = m.global_transform
	var D := T * cur.affine_inverse()
	m.global_transform = T
	s["vel"] = (T.origin - cur.origin) / maxf(delta, 0.001)
	if D.origin.length_squared() < 1e-8 and D.basis.is_equal_approx(Basis.IDENTITY):
		return
	var r: float = float(m.reach) + 600.0
	var c = cosmos
	var esc: Array = s.get("escorts", [])
	var carried := false
	var ship: Node3D = c.ship
	if ship and str(ship.get("state")) != "elsewhere" and (ship.global_position.distance_to(cur.origin) < r or (c.docked and c.dock_station == m)):
		ship.global_transform = D * ship.global_transform
		if ship.get("_land_from") != null:
			ship._land_from = D * ship._land_from
			ship._land_to = D * ship._land_to
		carried = true
	var w: Node3D = c.walker
	var on_world := false   # (you on a world's own ground: it holds you - carried too, the two would fight: the view shakes)
	if w and w.get("planet") != null and bool(w.get("on_ground")):
		var pl: CosmosPlanet = w.planet
		var lp := pl.to_local(w.global_position)
		on_world = lp.length() - pl.radius - pl.shape.height(lp.normalized()) < 3.0
	if w and w.get("deck") == null and not on_world and w.global_position.distance_to(cur.origin) < r:
		w.global_position = D * w.global_position
		carried = true
	elif w and w.get("deck") != null:
		carried = carried or w.global_position.distance_to(cur.origin) < r * 2.0
	if carried and c.cam:
		c.cam.global_transform = D * c.cam.global_transform
	for x in c.npc_ships:
		if is_instance_valid(x) and not esc.has(x) and x.global_position.distance_to(cur.origin) < r:
			x.global_transform = D * x.global_transform


# --- Its escorts ------------------------------------------------------------------------------------------------

## The raiders and invaders near it (its escorts' targets), looked for twice a second.
func _foes(m: Node3D, delta: float) -> void:
	s["foe_t"] = float(s.get("foe_t", 0.0)) - delta
	if float(s["foe_t"]) > 0.0:
		return
	s["foe_t"] = 0.5
	var out: Array = []
	for x in cosmos.npc_ships:
		if is_instance_valid(x) and not x.dead and x.kind in ["pirate", "invader"] and x.global_position.distance_to(m.global_position) < FIGHT:
			if x.has_meta("cs") or x.has_meta("camp_node"):
				continue   # (a pirate camp's ships - landed on their world, or setting down and lifting off there - aren't raiders in space)
			out.append(x)
	s["foes"] = out


func _escorts(m: Node3D, delta: float) -> void:
	var esc: Array = s.get("escorts", [])
	esc = esc.filter(func(x): return is_instance_valid(x) and not x.dead)
	s["escorts"] = esc
	s["esc_t"] = float(s.get("esc_t", 0.0)) - delta
	if float(s["esc_t"]) > 0.0 or esc.size() >= SLOTS.size():
		return
	s["esc_t"] = 1.0
	if cosmos.focus().global_position.distance_to(m.global_position) > ESCORT_NEAR:
		return
	var emp := str(m.record.get("empire", ""))
	if str(s.get("esc_design", "")) == "":   # (the next escort's ship: one of its empire's warships - drawn once, launched once it's made)
		var dr := RandomNumberGenerator.new()
		dr.seed = randi()
		s["esc_design"] = CosmosNpcShip.design_for("patrol", emp, dr)
	if not CosmosHull.ready_design(str(s["esc_design"])):
		return
	var used := {}
	for x in esc:
		used[int(x.get_meta("slot", -1))] = true
	for i in SLOTS.size():
		if used.has(i):
			continue
		var x := CosmosNpcShip.new()
		x.setup("patrol", cosmos, randi(), emp, "", str(s["esc_design"]))
		s.erase("esc_design")
		x.label = "%s escort - the %s" % [Galaxy.EMPIRES.get(emp, {}).get("short", "Fleet"), str(m.record.get("name", ""))]
		x.set_meta("slot", i)
		x.traffic = self
		cosmos.world.add_child(x)
		x.global_transform = m.global_transform * Transform3D(Basis.IDENTITY, SLOTS[i])
		cosmos.npc_ships.append(x)
		esc.append(x)
		return   # (one a second)


## (CosmosNpcShip's traffic hook) An escort's flight: on its place in the formation, or after a raider near it.
func fly(x: CosmosNpcShip, delta: float) -> void:
	var m := mega()
	if m == null:
		x.traffic = null
		return
	var foe: CosmosNpcShip = null
	var best := INF
	for f in s.get("foes", []):
		if is_instance_valid(f) and not f.dead:
			var d: float = f.global_position.distance_to(x.global_position)
			if d < best:
				best = d
				foe = f
	if foe:
		var to := foe.global_position - x.global_position
		var d := to.length()
		var want := to / maxf(d, 0.01)
		if d < 260.0:
			want = (want * 0.3 + x.global_basis.x).normalized()   # (breaking away, round for another run)
		x._turn_and_fly(want, x.speed_max * (1.3 if d < 3000.0 else 3.0), delta)
		x._fire -= delta
		if x._fire <= 0.0 and d < 1800.0 and (-x.global_basis.z).angle_to(to) < 0.2:
			x._fire = randf_range(0.45, 0.85)
			var lead: Vector3 = foe.global_position + foe.velocity * (d / CosmosBolt.SPACE_SPEED)
			var b := CosmosBolt.fire(cosmos, x.global_position - x.global_basis.z * x.reach * 0.6, (lead - x.global_position).normalized(), "station", 10.0, true)
			b.set_meta("fleet", str(m.record.get("name", "")))
		cosmos.bump_npc(x)
		return
	var goal: Vector3 = m.global_transform * (SLOTS[int(x.get_meta("slot", 0))] as Vector3)
	var vel: Vector3 = s.get("vel", Vector3.ZERO)
	var gap := goal - x.global_position
	x.global_position = x.global_position.move_toward(goal, (vel.length() + 90.0 + gap.length() * 0.6) * delta)
	var q := x.global_basis.get_rotation_quaternion().slerp(m.global_basis.get_rotation_quaternion(), 1.0 - exp(-delta * 0.9))
	x.global_basis = Basis(q)
	x.velocity = vel
	x._engines_glow(clampf(0.55 + vel.length() / 600.0, 0.5, 1.2))


# --- Its whales -------------------------------------------------------------------------------------------------

## Its pod of space whales: astern and over it, swimming with it (children of it: carried), their meshes the sky
## whales' (CosmosGas.whale_mesh - a worker's), lit up out here in the dark.
func _whales(m: Node3D) -> void:
	var pod := m.get_node_or_null("Whales") as Node3D
	if pod == null:
		pod = Node3D.new()
		pod.name = "Whales"
		m.add_child(pod)
		var list: Array = []
		for i in WHALES.size():
			var e: Array = WHALES[i]
			var seed := absi(hash(str(m.record.get("id", "")))) + i * 17
			list.append({"job": CosmosGas.whale_mesh(int(e[1]), seed), "node": null, "slot": e[0], "len": float(e[2]), "ph": float(i) * 1.9 + 0.3, "seed": seed})
		s["whales"] = list
	var any_wait := false
	for w: Dictionary in s.get("whales", []):
		if w["node"] == null:
			var job: Dictionary = w["job"]
			if not job.has("mesh"):
				any_wait = true
				continue
			var mat := SkyWhaleLook.material(job["data"])
			mat.set_shader_parameter("beat", float(int(w["seed"]) % 1000) * 0.37)
			mat.set_shader_parameter("speed", clampf(260.0 / float(w["len"]), 0.45, 1.6))
			mat.set_shader_parameter("dark", 0.85)
			var mi := MeshInstance3D.new()
			mi.name = "SpaceWhale"
			mi.mesh = job["mesh"]
			mi.material_override = mat
			mi.extra_cull_margin = float(w["len"]) * 0.12
			mi.visibility_range_end = 40000.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pod.add_child(mi)
			w["node"] = mi
		var t := Galaxy.time
		var ph := float(w["ph"])
		var at := _swim(w["slot"], ph, t)
		var ahead := _swim(w["slot"], ph, t + 3.0)
		var fwd := (Vector3(0, 0, -1) * 3.0 + (ahead - at).normalized()).normalized()
		(w["node"] as Node3D).transform = Transform3D(Basis.looking_at(fwd, Vector3.UP).scaled(Vector3.ONE * float(w["len"])), at)
	if any_wait:
		CosmosGas._meshes_in()   # (no gas giant's air here to take them in: the pod's done here)


static func _swim(slot: Vector3, ph: float, t: float) -> Vector3:
	return slot + Vector3(sin(t * 0.031 + ph) * 170.0, sin(t * 0.047 + ph * 1.7) * 80.0, cos(t * 0.023 + ph) * 240.0)


# --- Its lifts: the ports and the city -------------------------------------------------------------------------

## Where a megaship's port's lift to its city stands (port-local): at the far end of its concourse.
static func port_lift(h: CosmosHangar) -> Vector3:
	return Vector3((h.xa + h.xb) * 0.5, 0, h.W - 2.2)


func _lift(m: Node3D, delta: float) -> void:
	var w: CosmosWalker = cosmos.walker
	var city := m.get_node_or_null("City")
	var h: CosmosHangar = cosmos.hangar if cosmos.hangar and is_instance_valid(cosmos.hangar) and cosmos.hangar.station == m else null
	if h:
		_lift_door(h)
	if w == null or city == null or not city.built:
		s["lift_t"] = 0.0
		return
	var going := ""
	if w.deck == city and city.in_lift(city.to_local(w.global_position)):
		going = "down"
	elif h and w.deck == h:
		var l := h.to_local(w.global_position)
		var at := port_lift(h)
		if Vector2(l.x - at.x, l.z - at.z).length() < 1.4:
			going = "up"
	if going == "":
		s["lift_t"] = 0.0
		s["lift_said"] = false
		return
	s["lift_t"] = float(s.get("lift_t", 0.0)) + delta
	if not bool(s.get("lift_said", false)):
		s["lift_said"] = true
		cosmos.hud.flash("The lift - %s" % ("up to the city decks" if going == "up" else "down to the ports"), 2.0)
	if float(s["lift_t"]) < LIFT_TIME:
		return
	s["lift_t"] = 0.0
	if going == "up":
		w.global_position = city.to_global(city.ARRIVE)
		w.set_deck(city)
		cosmos.hud.flash("The city decks of the %s - the promenade, the homes, the lounges along the windows" % str(m.record.get("name", "")), 4.0)
	else:
		if h == null:
			cosmos._open_port(m, m.pads[0])
			h = cosmos.hangar
		w.global_position = h.to_global(port_lift(h) - Vector3(0, 0, 3.4))
		w.set_deck(h)
		cosmos.hud.flash("Down in the port of the %s" % str(m.record.get("name", "")), 3.0)


## The lift's doorway at the concourse's far end of a megaship's port (made the first time: a lit frame, a sign).
func _lift_door(h: CosmosHangar) -> void:
	if h.get_node_or_null("CityLift") != null:
		return
	var at := port_lift(h)
	var door := Node3D.new()
	door.name = "CityLift"
	door.position = at
	h.add_child(door)
	var inside := EmpireKit.mat("inside", h.emp)
	var lamp := StandardMaterial3D.new()
	var col: Color = EmpireKit.look(h.emp)["lamp"]
	lamp.albedo_color = col
	lamp.emission_enabled = true
	lamp.emission = col
	lamp.emission_energy_multiplier = 3.0
	for e in [[Vector3(0.4, 3.4, 0.4), Vector3(-2.2, 1.7, 1.6), inside], [Vector3(0.4, 3.4, 0.4), Vector3(2.2, 1.7, 1.6), inside],
			[Vector3(4.8, 0.4, 0.4), Vector3(0, 3.6, 1.6), inside], [Vector3(4.0, 0.12, 0.12), Vector3(0, 3.3, 1.38), lamp],
			[Vector3(4.0, 3.0, 0.1), Vector3(0, 1.5, 1.9), lamp]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = e[0]
		mi.mesh = bm
		mi.position = e[1]
		mi.material_override = e[2]
		door.add_child(mi)
	var sign := Label3D.new()
	sign.text = "CITY DECKS"
	sign.font_size = 64
	sign.pixel_size = 0.01
	sign.position = Vector3(0, 4.3, 1.55)
	sign.rotation.y = PI
	sign.modulate = col.lerp(Color.WHITE, 0.55)
	sign.outline_size = 0
	door.add_child(sign)
