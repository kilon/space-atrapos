extends Node
## The pirates' director on a planet (no class_name: loaded by path; a child of the Cosmos made if missing -
## PirateDirector.of). Builds a camp (small: a palisade, a few tents and shacks, crates, a mast, a fire - and its lord's
## ship landed beside it, legs out and the ramp down, clear ground before the ramp), turns the camp's People out as real
## NPCs when you come near (the first three the camp's guard, the rest bands of up to five), and drives each band.
##
## THE CONTRACT with the fighting AI: the director drives members ONLY through these metas on each pirate CosmosNpc -
##   "person"      People id (String)           "camp"      camp id, "camp:<planet>:<n>" (String)
##   "band"        band id ("" = home guard)    "band_mode" "camp" | "roam" | "hunt" | "return"
##   "band_goal"   Vector3, the planet's local space - where the band heads
##   "band_target" the Node hunted, or null     "band_lead" bool - the band's leader
## Moving to band_goal and fighting is the AI's job. Out of sight a band is numbers (PirateEmpire.abstract_raid).
## State is in metas (live-reload: no member variables).

const PE := "res://scripts/sim/pirate_empire.gd"
const DIR := "res://scripts/world/life/pirate_director.gd"
const SPAWN_R := 330.0           # m: a camp's people turn out this near you (LIFE_GONE frees them past 390)
const GUARDS := 3                # the home guard (the lord and the captains first)
const BAND_MAX := 5
const ROAM_TIME := 150.0
const SIGHT := 120.0             # m: a band's lead sees a target this near (you: further)
const HURT := 0.35


static func of(c: Node) -> Node:
	var d := c.get_node_or_null("PirateDirector")
	if d == null:
		d = (load(DIR) as GDScript).new()
		d.name = "PirateDirector"
		c.add_child(d)
	return d


func _st() -> Dictionary:
	if not has_meta("st"):
		set_meta("st", {"npc": {}, "bands": {}, "t": 0.0})
	return get_meta("st")


func _cosmos() -> Node:
	return get_parent()


# --- The camp itself -------------------------------------------------------------------------

## The camp at planet-local `at` on `pl`: its props and palisade (a node of the planet's), its ship landed.
static func build_camp(c: Node, pl: CosmosPlanet, at: Vector3) -> Node3D:
	var idx := -1
	var cs: Array = c.camps_of(pl)
	for i in cs.size():
		if (cs[i][0] as Vector3).is_equal_approx(at):
			idx = i
	var key: String = load(PE).key_of(str(pl.rec.get("id", "")), idx)
	var rec: Dictionary = load(PE).camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
	var n := Node3D.new()
	n.name = "PirateCamp"
	n.add_to_group("cam_solid")
	n.set_meta("cam_reach", 30.0)
	n.set_meta("camp_key", key)
	pl.add_child(n)
	var u := at.normalized()
	var fwd := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis.looking_at(fwd, u), at)
	var h0 := pl.shape.height(u)
	# The ships (the lord's, the captains') are made on workers - CosmosHull.ready_design starts the design's build, the
	# director's tick sets each one down when its task is done, one at a time. Their sizes alone (hull_of) set the layout.
	var plan := _plan(key, rec)
	var lay: Dictionary = plan["lay"]
	var ok: Array = plan["ok"]
	n.set_meta("layout", lay)
	n.set_meta("designs", ok)
	n.set_meta("ships_made", 0)
	if not ok.is_empty():
		CosmosHull.ready_design(str(ok[0]))   # (its build started now, at the approach)
		var d := of(c)
		var st: Dictionary = d._st()
		if not st.has("camps"):
			st["camps"] = []
		st["camps"].append(n)
	var cloth := CosmosStation._mat(Color(0.45, 0.12, 0.1), 0.0, 0.9)
	var metal := CosmosStation._mat(Color(0.3, 0.3, 0.32), 0.6, 0.5)
	var wood := CosmosStation._mat(Color(0.4, 0.3, 0.2), 0.0, 0.9)
	var rock := CosmosStation._mat(Color(0.35, 0.33, 0.3), 0.0, 0.95)
	var crates := 0
	for o in lay["props"]:
		var m := MeshInstance3D.new()
		var lp: Vector3 = o["pos"]
		var rr: float = o["r"]
		match str(o["kind"]):
			"tent":
				var tm := CylinderMesh.new()
				tm.top_radius = 0.05
				tm.bottom_radius = rr
				tm.height = rr
				tm.radial_segments = 6
				m.mesh = tm
				m.material_override = cloth
				lp.y = rr * 0.5
			"shack":
				m.mesh = CosmosStation._box(Vector3(rr * 1.3, 2.2, rr))
				m.material_override = wood
				lp.y = 1.1
			"crate":
				crates += 1
				m.mesh = CosmosStation._box(Vector3(rr, rr, rr))
				m.material_override = wood if crates % 2 else metal
				lp.y = rr * 0.5
			"rock":
				m.mesh = CosmosStation._sphere(rr)
				m.material_override = rock
				m.scale = Vector3(1.2, 0.7, 1.0)
				lp.y = rr * 0.3
			"mast":
				m.mesh = CosmosStation._cyl(0.12, 0.12, 8.0, 6)
				m.material_override = metal
				lp.y = 4.0
				var lamp := MeshInstance3D.new()
				lamp.mesh = CosmosStation._sphere(0.35)
				lamp.material_override = CosmosStation._mat(Color(1, 0.2, 0.1), 0.0, 0.5, Color(1.0, 0.15, 0.08) * 8.0)
				lamp.position = Vector3(0, 4.2, 0)
				m.add_child(lamp)
			"fire":
				m.mesh = CosmosStation._sphere(0.6)
				m.material_override = CosmosStation._mat(Color(1, 0.5, 0.1), 0.0, 0.5, Color(1.0, 0.45, 0.1) * 5.0)
				lp.y = 0.3
		lp.y += _ground(pl, n, lp, h0)
		m.position = lp
		m.rotation.y = float(o["yaw"])
		n.add_child(m)
	var posts: Array = lay["posts"]
	if not posts.is_empty():   # (the palisade: one multimesh of stakes)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = CosmosStation._cyl(0.15, 0.1, 2.4, 5)
		mm.instance_count = posts.size()
		for i in posts.size():
			var pp: Vector3 = posts[i]
			pp.y = 1.2 + _ground(pl, n, pp, h0)
			mm.set_instance_transform(i, Transform3D(Basis(), pp))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = wood
		n.add_child(mi)
	return n


## A camp's plan: its ships (design ids that fit) and its layout - from the designs' sizes alone (no ship made).
static func _plan(key: String, rec: Dictionary) -> Dictionary:
	var designs: Array = load(PE).ships_of(key) if People.populated else (rec["ships"] as Array).duplicate()
	var halves: Array = []
	var ok: Array = []
	for dsg in designs:
		if ShipDesigns.types().has(dsg):
			halves.append(float(ShipDesigns.hull_of(str(dsg))["reach"]))
			ok.append(dsg)
	if halves.is_empty():
		halves = [12.0]
	var lay: Dictionary = load(PE).layout(hash(key), int(rec["size"]), halves, maxf(6.0, float(halves[0]) * 0.4), 2.5)
	return {"lay": lay, "ok": ok.slice(0, (lay["ships"] as Array).size())}


const GROUND_MARGIN := 8.0       # m: the camp's cleared, level ground reaches this far past its palisade
const GROUND_BLEND := 25.0       # m: and the ground is blended back to the land's over this

## A planet's camps' ground: each camp a PlanetShape flat - level at the camp's own height, nothing growing (trees, plants,
## rock scatter keep off `cleared`) past its palisade plus a margin - as the towns' are. The flats are set again (the
## planet's others kept, the camps' tagged "camp") when they're not all there (a world's flats set again by something
## else wipes them: self-healing), and the ground near you rebuilt in place (CosmosPlanet._rebuild_near: queued, a few
## patches a frame, on workers). Returns true when it changed them.
static func ensure_ground(pl: CosmosPlanet, camps: Array, here: Vector3) -> bool:
	var sh: PlanetShape = pl.shape
	var now := Time.get_ticks_msec()
	if now - int(pl.get_meta("camp_ground_t", -99999)) < 10000 and int(pl.get_meta("camp_ground_n", -1)) == camps.size():
		return false   # (looked at lately: the plans worked out every ten seconds, not each tick)
	pl.set_meta("camp_ground_t", now)
	pl.set_meta("camp_ground_n", camps.size())
	var want: Array = []
	var sig := ""
	for i in camps.size():
		var cp: Vector3 = camps[i][0]
		var key: String = load(PE).key_of(str(pl.rec.get("id", "")), i)
		var rec: Dictionary = load(PE).camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
		var rr: float = float((_plan(key, rec)["lay"] as Dictionary)["radius"]) + GROUND_MARGIN
		want.append([cp.normalized(), cos(rr / pl.radius), cos((rr + GROUND_BLEND) / pl.radius), cp.length() - pl.radius, cos((rr + 4.0) / pl.radius), null, "camp"])
		sig += "%s:%d;" % [key, roundi(rr)]
	var have := 0
	var mine := ""
	for f in sh.flats:
		if f.size() > 6 and str(f[6]) == "camp":
			have += 1
	mine = str(pl.get_meta("camp_ground", ""))
	if have == want.size() and mine == sig:
		return false
	var list: Array = []
	for f in sh.flats:
		if not (f.size() > 6 and str(f[6]) == "camp"):
			list.append(f)
	list.append_array(want)
	sh.set_flats(list)
	pl.set_meta("camp_ground", sig)
	for i in camps.size():   # (the ground and its plants near you built again: on workers, queued)
		var cp: Vector3 = camps[i][0]
		if cp.distance_to(here) < 2500.0:
			pl._rebuild_near(cp, float(cos_to_m(want[i][1], pl.radius)) + GROUND_BLEND + 10.0)
	return true


static func cos_to_m(c: float, radius: float) -> float:
	return acos(clampf(c, -1.0, 1.0)) * radius


## How far the ground at camp-local `lp` lies above the camp's own (m).
static func _ground(pl: CosmosPlanet, n: Node3D, lp: Vector3, h0: float) -> float:
	var d: Vector3 = (n.transform * lp).normalized()
	return clampf(pl.shape.height(d) - h0, -3.0, 3.0)


## A landed camp ship's each frame (CosmosNpcShip's traffic hook): held to its place in the camp, legs out, ramp down.
func fly(s: CosmosNpcShip, delta: float) -> void:
	var n = s.get_meta("camp_node", null)
	if n == null or not is_instance_valid(n) or not (n as Node3D).is_inside_tree():
		s.set("traffic", null)
		_cosmos().npc_ships.erase(s)
		s.queue_free()
		return
	# Its round (meta "cs": state down / wait - on its spot, legs out, ramp down; up - ramp in, legs in, lifting and climbing away;
	# away - gone (hidden, far over the spot); in - coming down onto the spot, legs out - then down). The spot stays clear.
	var cs: Dictionary = s.get_meta("cs", {"state": "down", "t": 0.0})
	s.set_meta("cs", cs)
	var rest: Transform3D = n.global_transform * (s.get_meta("camp_xf") as Transform3D)
	var u := rest.basis.y
	var out := rest.basis.x.normalized()
	cs["t"] = float(cs["t"]) + delta
	var tt: float = cs["t"]
	match str(cs["state"]):
		"up":
			s._gear_step(1.0 if tt < 6.0 else 0.0, 0.0, delta)
			var h := 0.0
			var o := 0.0
			if tt > 4.0:
				var v := tt - 4.0
				h = minf(v, 8.0) * minf(v, 8.0) * 1.9
				if v > 8.0:
					var w := v - 8.0
					h += 30.0 * w + 6.0 * w * w
					o = 10.0 * w * w
			s.global_transform = Transform3D(rest.basis, rest.origin + u * h + out * o)
			s._engines_glow(0.8 if tt > 3.0 else 0.0)
			if tt > 16.0:
				cs["state"] = "away"
				cs["t"] = 0.0
		"away":
			s.visible = false
			s.global_position = rest.origin + u * 5000.0
			s._engines_glow(0.0)
		"in":
			s.visible = true
			var k := clampf(tt / 20.0, 0.0, 1.0)
			var q := (1.0 - k) * (1.0 - k)
			s.global_transform = Transform3D(rest.basis, rest.origin + u * q * 900.0 + out * q * 1200.0)
			s._gear_step(1.0 if k > 0.3 else 0.0, 0.0, delta)
			s._engines_glow(0.8)
			if k >= 1.0:
				cs["state"] = "down"
				cs["t"] = 0.0
		_:
			s.visible = true
			s.global_transform = rest
			s._gear_step(1.0, 1.0, delta)
			s._engines_glow(0.0)


## One ship a tick at most (the director's _process): the next of a camp's designs, once its worker has made it, set down
## landed - the build's mesh placed here (a wait that's already over), never made here.
func _pump_ships() -> void:
	var st := _st()
	var camps: Array = st.get("camps", [])
	for i in range(camps.size() - 1, -1, -1):
		var n = camps[i]
		if not is_instance_valid(n) or not (n as Node3D).is_inside_tree():
			camps.remove_at(i)
			continue
		var designs: Array = n.get_meta("designs")
		var made: int = n.get_meta("ships_made")
		if made >= designs.size():
			camps.remove_at(i)
			continue
		var id := str(designs[made])
		if not CosmosHull.ready_design(id):
			n.set_meta("ships_pending", designs.size() - made)
			return   # (its worker still at it: asked again next tick)
		_land_ship(n, id, made)
		n.set_meta("ships_made", made + 1)
		n.set_meta("ships_pending", designs.size() - made - 1)
		if made + 1 < designs.size():
			CosmosHull.ready_design(str(designs[made + 1]))   # (the next one's build started)
		return


func _land_ship(n: Node3D, id: String, i: int) -> void:
	var c := _cosmos()
	var pl: CosmosPlanet = n.get_parent()
	var key := str(n.get_meta("camp_key"))
	var lay: Dictionary = n.get_meta("layout")
	var sl: Dictionary = (lay["ships"] as Array)[i]
	var sh := CosmosNpcShip.new()
	sh.setup("pirate", c, hash([key, i]), "pirates", "", id)
	sh.set("traffic", self)
	sh.label = "Pirate %s" % load(PE).ship_name(id)
	sh.name = "CampShip"
	c.world.add_child(sh)
	c.npc_ships.append(sh)
	sh._make_gear()
	sh._gear_k = 1.0
	sh._ramp_k = 1.0
	sh._gear_show()
	var h0 := pl.shape.height(n.transform.origin.normalized())
	var lp: Vector3 = sl["pos"]
	var lx := Transform3D(Basis.from_euler(Vector3(0, float(sl["yaw"]), 0)), lp + Vector3(0, sh.rest_height() + _ground(pl, n, lp, h0), 0))
	sh.set_meta("camp_node", n)
	sh.set_meta("camp_xf", lx)
	sh.global_transform = n.global_transform * lx
	if not n.has_meta("ship"):
		n.set_meta("ship", sh)
	var all: Array = n.get_meta("ships", [])
	all.append(sh)
	n.set_meta("ships", all)


func _exit_tree() -> void:
	EmpireHulls.finish()   # (every design's worker waited for: none left running)


# --- Its people -------------------------------------------------------------------------------

## Each life tick, for the camp `i` of `pl` (cw_life): its people out as real NPCs when you're near.
func camp_tick(pl: CosmosPlanet, i: int, camp: Array, here: Vector3) -> void:
	var c := _cosmos()
	var cp: Vector3 = camp[0]
	var dist := cp.distance_to(here)
	var pe: GDScript = load(PE)
	var key: String = pe.key_of(str(pl.rec.get("id", "")), i)
	if camp.size() < 4:
		camp.append(key)
	ensure_ground(pl, c.camps_of(pl), here)   # (their ground cleared and levelled - every camp of the world at once; healed if wiped)
	if dist > c.CAMP_NEAR * 3.0:
		return
	var rec: Dictionary = pe.camp(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
	rec["live"] = Galaxy.time
	if not People.populated:   # (no people yet - a test, an old start: its three guards as they were, nobody in particular)
		if dist < SPAWN_R and int(camp[2]) < GUARDS:
			camp[2] = int(camp[2]) + 1
			_spawn(pl, cp, "", key, "", camp[2] - 1)
		elif dist > c.CAMP_NEAR * 2.0:
			camp[2] = 0
		return
	if dist > SPAWN_R:
		return
	var st := _st()
	var ids: Array = pe.folk(key, str(pl.rec.get("system", "")), str(pl.rec.get("name", "")))
	for k in ids.size():   # (one a tick: a model each, not all in one frame)
		var pid: String = ids[k]
		var have = st["npc"].get(pid)
		if bool(People.persons[pid].get("away", false)) and Galaxy.time > float(People.persons[pid].get("away_until", 0.0)):
			People.persons[pid]["away"] = false   # (their ship never came back to this camp's ground: home again)
		if is_instance_valid(have) or bool(People.persons[pid].get("away", false)):
			continue
		var band := "" if k < GUARDS else "%s#%d" % [key, (k - GUARDS) / BAND_MAX]
		_spawn(pl, cp, pid, key, band, k)
		return


func _spawn(pl: CosmosPlanet, cp: Vector3, pid: String, key: String, band: String, k: int) -> void:
	var c := _cosmos()
	var npc := CosmosNpc.new()
	npc.cosmos = c
	npc.setup(pl, cp, hash([cp, k, pid]))
	var p: Dictionary = People.person(pid)
	if not p.is_empty():
		npc.pid = pid
		npc.label = load(PE).title_of(p)
		match str(p.get("rank", "raider")):
			"lord":
				npc.max_hp *= 1.5
			"captain":
				npc.max_hp *= 1.25
		npc.hp = npc.max_hp
		if p.has("hp_k"):
			npc.hp = npc.max_hp * float(p["hp_k"])
	npc.set_meta("person", pid)
	if (p.get("stolen", {}) as Dictionary).size() > 0:   # (what he took off you when you fell: he carries it still)
		npc.set_meta("stolen", (p["stolen"] as Dictionary).duplicate())
	npc.set_meta("camp", key)
	npc.set_meta("band", band)
	npc.set_meta("band_mode", "camp")
	npc.set_meta("band_goal", cp)
	npc.set_meta("band_target", null)
	npc.set_meta("band_lead", false)
	c.world.add_child(npc)
	var u := cp.normalized()
	var off := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, k * 2.1) * (6.0 + float(k % 3) * 3.0)
	var bb: Dictionary = _st()["bands"].get(band, {}) if band != "" else {}
	if bb.has("foot") and float(bb.get("foot_t", 0.0)) > Galaxy.time:   # (a band just landed: out down its ramp, not out of thin air)
		off = (bb["foot"] as Vector3) - cp + u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized() * float(k % 3) * 1.2
	var d := (cp + off).normalized()
	npc.global_position = pl.to_global(d * (pl.radius + maxf(pl.shape.height(d), 0.0)))
	var landed = bb.get("landed", null) if bb.has("foot") and float(bb.get("foot_t", 0.0)) > Galaxy.time else null
	if landed != null and is_instance_valid(landed) and npc.has_method("disembark"):
		npc.disembark(landed)   # (out of the ship it came back in: from its door down its ramp - never out of thin air)
	c.npcs.append(npc)
	if pid != "":
		_st()["npc"][pid] = npc
	if band != "":
		var bands: Dictionary = _st()["bands"]
		if not bands.has(band):
			bands[band] = {"camp": key, "mode": "camp", "t": 6.0, "goal": cp, "ids": [], "lost": 0.0, "pl": pl}
		if not pid in bands[band]["ids"]:
			bands[band]["ids"].append(pid)


# --- Bands --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var st := _st()
	st["ship_t"] = float(st.get("ship_t", 0.0)) + delta
	if st["ship_t"] > 0.25:
		st["ship_t"] = 0.0
		_pump_ships()
	st["t"] = float(st["t"]) + delta
	if float(st["t"]) < 1.0:
		return
	var dt: float = st["t"]
	st["t"] = 0.0
	_mourn()
	for bid in st["bands"].keys():
		_band(bid, st["bands"][bid], dt)


## The dead among the spawned: People's record dies of it (the camp's places filled); the freed ones noted.
func _mourn() -> void:
	var st := _st()
	var c := _cosmos()
	for pid in st["npc"].keys():
		var n = st["npc"][pid]   # (untyped: a freed one is checked, never assigned to a Node)
		if not is_instance_valid(n):
			st["npc"].erase(pid)
			continue
		if n.get("dead") and not n.has_meta("mourned"):
			n.set_meta("mourned", true)
			var by := ""
			if c.get("walker") and is_instance_valid(c.walker) and c.walker.global_position.distance_to(n.global_position) < 80.0:
				by = "an offworlder"
			load(PE).killed(str(pid), by)
			st["npc"].erase(pid)


func _alive(band: Dictionary) -> Array:
	var out: Array = []
	var npcs: Dictionary = _st()["npc"]
	for pid in band["ids"]:
		var n = npcs.get(pid)
		if is_instance_valid(n) and not n.get("dead"):
			out.append(n)
	return out


func _band(bid: String, b: Dictionary, dt: float) -> void:
	var c := _cosmos()
	var pl: CosmosPlanet = b["pl"] if is_instance_valid(b["pl"]) else null
	var live := _alive(b)
	var pe: GDScript = load(PE)
	if pl == null:
		_st()["bands"].erase(bid)
		return
	if str(b["mode"]) == "away":
		_away(bid, b, dt, pl)
		return
	if b.has("board"):
		_boarding(bid, b, dt, pl, live)
		return
	if live.is_empty():
		# (out of your sight - or all dead: a roaming band resolves by numbers, once)
		if str(b["mode"]) in ["roam", "hunt"]:
			b["lost"] = float(b["lost"]) + dt
			if float(b["lost"]) > 20.0:
				var ids: Array = (b["ids"] as Array).filter(func(i): return People.person(i).get("alive", false))
				if ids.size() >= 2:
					var r := RandomNumberGenerator.new()
					r.seed = hash([bid, int(Galaxy.time)])
					var res: Dictionary = pe.abstract_raid(str(b["camp"]), r, ids)
					_touch_prey(b, pl, res, r)
				b.erase("prey")
				b["mode"] = "camp"
				b["t"] = 30.0
				b["lost"] = 0.0
		elif float(b["lost"]) > 0.0:
			b["lost"] = 0.0
		return
	b["lost"] = 0.0
	var lead: Node = live[0]
	var camp_pos: Vector3 = (lead.get("camp") as Vector3)
	b["t"] = float(b["t"]) - dt
	var hurt := 0
	for n in live:
		if float(n.hp) < float(n.max_hp) * HURT:
			hurt += 1
	var mode: String = b["mode"]
	var target = b.get("target")
	if target != null and not is_instance_valid(target):
		target = null
	match mode:
		"camp":
			b["goal"] = camp_pos
			if float(b["t"]) <= 0.0 and hurt * 2 < live.size() and live.size() >= 2:
				b["mode"] = "roam"
				b["t"] = ROAM_TIME
				var sh = _free_ship(pl, str(b["camp"])) if live.size() >= 3 and randf() < 0.35 else null
				if sh != null:   # (by ship: its raiders walk to the foot of the ramp and up it)
					b["board"] = sh
					b["foot"] = _foot_of(pl, sh)
					b["goal"] = b["foot"]
					b["t"] = 50.0
					(sh.get_meta("cs") as Dictionary)["state"] = "wait"
				else:
					b["goal"] = _pick_goal(pl, camp_pos, c, b)
		"roam":
			var prey: Dictionary = b.get("prey", {})
			if str(prey.get("kind", "")) == "caravan":   # (the road's group moves on: its place followed)
				var g: Dictionary = prey["g"]
				if g.get("gone", false):
					b.erase("prey")
				elif g.has("road") and not CosmosRoads.of(c).roads_of(pl).is_empty():
					b["goal"] = CosmosCaravans.where(pl, CosmosRoads.of(c).roads_of(pl), g, float(g["s"]))
			var seen := _find_prey(pl, lead, c, b)
			if seen != null:
				b["mode"] = "hunt"
				b["target"] = seen
				b["t"] = 60.0
				if str(prey.get("kind", "")) == "caravan" and not prey["g"].get("raid", false):
					prey["g"]["raid"] = true
					prey["g"]["raided"] = true
					GameLog.post("Raiders of the Sea Peoples fall on the %s!" % str(prey["g"]["title"]), "danger")
			elif hurt * 2 >= live.size() or float(b["t"]) <= 0.0:
				b["mode"] = "return"
				b["goal"] = camp_pos
			elif lead.global_position.distance_to(pl.to_global(b["goal"])) < 30.0:
				b["goal"] = _pick_goal(pl, camp_pos, c, b)
		"hunt":
			if target == null or target.get("dead"):
				if target != null and target.get("dead"):   # (the prey down: the lead's kill, the camp's gain)
					pe.kill_credit(str(lead.get_meta("person", "")), str(target.get("label") if target.get("label") != null else "a traveller"))
					_raid_won(b, live, pl, c)
				b["target"] = null
				b["mode"] = "roam"
				b["t"] = maxf(float(b["t"]), 40.0)
				b["goal"] = _pick_goal(pl, camp_pos, c, b)
			elif hurt * 2 >= live.size() or lead.global_position.distance_to(target.global_position) > SIGHT * 2.5 or float(b["t"]) <= 0.0:
				b["target"] = null
				b["mode"] = "return"
				b["goal"] = camp_pos
			else:
				b["goal"] = pl.to_local(target.global_position)
		"return":
			b["goal"] = camp_pos
			if lead.global_position.distance_to(pl.to_global(camp_pos)) < 25.0:
				b["mode"] = "camp"
				b["t"] = 45.0
				b["target"] = null
	for k in live.size():
		var n: Node = live[k]
		n.set_meta("band_mode", b["mode"])
		n.set_meta("band_goal", b["goal"])
		n.set_meta("band_target", b.get("target") if str(b["mode"]) == "hunt" else null)
		n.set_meta("band_lead", k == 0)


## A point on the planet's ground 250-700 m from the camp - toward you now and then (they look for you).
func _roam_goal(pl: CosmosPlanet, camp_pos: Vector3, c: Node) -> Vector3:
	var r := RandomNumberGenerator.new()
	r.randomize()
	if c.get("walker") and is_instance_valid(c.walker) and c.walker.planet == pl and r.randf() < 0.4:
		var wl: Vector3 = pl.to_local(c.walker.global_position)
		if wl.distance_to(camp_pos) < 1200.0:
			return wl
	var u := camp_pos.normalized()
	for t in 8:
		var ax := u.cross(Vector3(r.randfn(), r.randfn(), r.randfn())).normalized()
		if ax.length() < 0.5:
			continue
		var d := u.rotated(ax, r.randf_range(250.0, 700.0) / pl.radius)
		var h := pl.shape.height(d)
		if h > 2.0 or pl.shape.sea <= 0:
			return d * (pl.radius + h)
	return camp_pos


## The nearest prey the lead sees: you on foot (further), a townsperson, a traveller - never another pirate.
func _find_prey(pl: CosmosPlanet, lead: Node, c: Node, b: Dictionary = {}) -> Node:
	var best: Node = null
	var bd := SIGHT
	var prey: Dictionary = b.get("prey", {})
	if str(prey.get("kind", "")) == "caravan":   # (the caravan it's after: its people, as the caravans node holds them)
		for x in (prey["g"].get("nodes", []) as Array):
			if x != null and is_instance_valid(x) and not x.get("dead"):
				var dd: float = lead.global_position.distance_to(x.global_position)
				if dd < SIGHT * 1.5 and dd < bd * 1.5:
					bd = dd / 1.5
					best = x
		if best != null:
			return best
	var w: Node3D = c.get("walker") as Node3D
	if w and is_instance_valid(w) and w.get("planet") == pl and not w.get("downed"):
		var d: float = lead.global_position.distance_to(w.global_position)
		if d < SIGHT * 1.5:
			return w
	for list in [c.get("npcs"), c.get("citizens")]:
		if list == null:
			continue
		for x in list:
			if not is_instance_valid(x) or x.get("dead") or str(x.get("role")) == "pirate":
				continue
			if x.get("planet") != pl and x.get("town") == null:
				continue
			var d: float = lead.global_position.distance_to(x.global_position)
			if d < bd:
				bd = d
				best = x
	return best


# --- Raids on the roads and the towns' edges ---------------------------------------------------------

## Where a roaming band heads next, and whom: a caravan on a road near its camp (the road's group - CosmosCaravans), the edge
## of a town (its outskirts, where its armed folk meet them), or just ground. Sets b["prey"] ({} none).
func _pick_goal(pl: CosmosPlanet, camp_pos: Vector3, c: Node, b: Dictionary, force := -1.0) -> Vector3:
	b.erase("prey")
	var r := RandomNumberGenerator.new()
	r.randomize()
	var roll := r.randf() if force < 0.0 else force
	if roll < 0.45:
		var cw := CosmosCaravans.world_of(pl)
		var rl: Array = CosmosRoads.of(c).roads_of(pl)
		if not cw.is_empty() and not rl.is_empty():
			var best: Dictionary = {}
			var bat := Vector3.ZERO
			var bd := 1800.0
			for g in cw["groups"]:
				if g.get("gone", false) or str(g["kind"]) == "patrol":
					continue
				var at := CosmosCaravans.where(pl, rl, g, float(g["s"]))
				if at.distance_to(camp_pos) < bd:
					bd = at.distance_to(camp_pos)
					best = g
					bat = at
			if not best.is_empty():
				b["prey"] = {"kind": "caravan", "g": best}
				return bat
	elif roll < 0.75 and not pl.towns.is_empty():
		var bi := -1
		var bd := 3000.0
		for i in pl.towns.size():
			var dd: float = ((pl.towns[i]["dir"] as Vector3) * pl.radius).distance_to(camp_pos)
			if dd < bd:
				bd = dd
				bi = i
		if bi >= 0:
			var s: Dictionary = pl.towns[bi]
			var tu: Vector3 = s["dir"]
			var cu := camp_pos.normalized()
			var ax := tu.cross(cu)
			if ax.length() > 0.001:
				var d := tu.rotated(ax.normalized(), minf(float(s["r"]) * 1.0 / pl.radius, acos(clampf(tu.dot(cu), -1.0, 1.0))))   # (its edge on the camp's side)
				b["prey"] = {"kind": "town", "i": bi}
				return d * (pl.radius + maxf(pl.shape.height(d), 0.0))
	return _roam_goal(pl, camp_pos, c)


## A hunt's prey down: if it was the caravan's last, or a town's edge defender, the band loots - the goods in its members' meta
## "goods" (CosmosLoot drops them on death), the camp's wealth up, the lead's log.
func _raid_won(b: Dictionary, live: Array, pl: CosmosPlanet, c: Node) -> void:
	var prey: Dictionary = b.get("prey", {})
	var goods := {}
	var what := ""
	match str(prey.get("kind", "")):
		"caravan":
			var g: Dictionary = prey["g"]
			for x in (g.get("nodes", []) as Array):
				if x != null and is_instance_valid(x) and not x.get("dead") and str(x.get("role")) != "donkey":
					return   # (some of its people still on their feet)
			for m in g["members"]:
				for good in m["goods"]:
					goods[good] = int(goods.get(good, 0)) + int(m["goods"][good])
				m["goods"] = {}
			what = "the %s" % str(g["title"])
		"town":
			var st: Dictionary = CosmosCaravans.stock_of(pl, int(prey["i"]))
			var top := ""
			for good in st:
				if good != "parcels" and float(st[good]) > float(st.get(top, 0.0)):
					top = str(good)
			if top != "":
				var n := mini(int(float(st[top]) * 0.3), 8)
				st[top] = float(st[top]) - n
				goods[top] = n
			what = "the edge of %s" % str(pl.towns[int(prey["i"])].get("name", "a town"))
		_:
			return
	var value := 40
	for good in goods:
		value += int(goods[good]) * 8
		var each := int(goods[good]) / maxi(1, live.size())
		for n in live:
			var carried: Dictionary = n.get_meta("goods", {})
			carried[good] = int(carried.get(good, 0)) + maxi(each, 1 if live[0] == n else 0)
			n.set_meta("goods", carried)
	load(PE).add_loot(str(b["camp"]), value, what, str(live[0].get_meta("person", "")))
	b.erase("prey")


## A band lost to the numbers: if it was after a caravan and won, that group is robbed for real (CosmosCaravans._far_raid:
## its remains in the road), if a town, its stock lessened.
func _touch_prey(b: Dictionary, pl: CosmosPlanet, res: Dictionary, r: RandomNumberGenerator) -> void:
	if res.is_empty() or not res.get("won", false):
		return
	var prey: Dictionary = b.get("prey", {})
	match str(prey.get("kind", "")):
		"caravan":
			var g: Dictionary = prey["g"]
			var cv = _cosmos().get_node_or_null("Caravans")
			if cv != null and not g.get("gone", false) and not g.get("out", false):
				cv._far_raid(g, pl, CosmosCaravans.where(pl, CosmosRoads.of(_cosmos()).roads_of(pl), g, float(g["s"])), r)
		"town":
			var st: Dictionary = CosmosCaravans.stock_of(pl, int(prey["i"]))
			for good in st:
				if good != "parcels" and float(st[good]) > 8.0:
					st[good] = float(st[good]) - 4.0
					break


# --- Leaving and coming back by ship ------------------------------------------------------------------

## The camp's ship waiting on its spot (round state down), or null.
func _free_ship(pl: CosmosPlanet, key: String) -> Node:
	for ch in pl.get_children():
		if ch.has_meta("camp_key") and str(ch.get_meta("camp_key")) == key:
			for sh in ch.get_meta("ships", []):
				if is_instance_valid(sh) and sh.has_meta("cs") and str((sh.get_meta("cs") as Dictionary).get("state", "down")) == "down" and sh._ramp_k > 0.9:
					return sh
	return null


## Where its ramp comes down on the ground (planet-local).
func _foot_of(pl: CosmosPlanet, sh: Node3D) -> Vector3:
	var door: Dictionary = sh.ramp_info()
	var z := float(door.get("z", sh.reach)) + float(door.get("len", 6.0)) * cos(float(door.get("ang", 0.3)))
	var g: Vector3 = sh.to_global(Vector3(0, -sh.rest_height(), z))
	var l: Vector3 = pl.to_local(g)
	return l


## The band walking to the ramp (band_goal = its foot, mode "roam", meta "band_board" the ship): each that gets there goes up
## the ramp - gone aboard; when all are, or the time's up, the ship lifts and the band's raid is the numbers' till it's back.
func _boarding(bid: String, b: Dictionary, dt: float, pl: CosmosPlanet, live: Array) -> void:
	var sh = b["board"]
	if sh == null or not is_instance_valid(sh):
		b.erase("board")
		b["mode"] = "camp"
		return
	b["t"] = float(b["t"]) - dt
	var foot: Vector3 = b["foot"]
	for n in live.duplicate():
		if n.has_meta("boarded") and bool(n.get_meta("boarded")):   # (up the ramp, in at the door, on the deck: CosmosNpc.board_pirate)
			var p: Dictionary = People.person(str(n.get_meta("person", "")))
			if not p.is_empty():
				p["away"] = true
				p["away_until"] = Galaxy.time + 400.0
			_st()["npc"].erase(str(n.get_meta("person", "")))
			live.erase(n)
			n.queue_free()   # (aboard - walked up the ramp and in)
			b["aboard"] = int(b.get("aboard", 0)) + 1
		else:
			n.set_meta("band_mode", "roam")
			n.set_meta("band_goal", foot)
			n.set_meta("band_board", sh)
			n.set_meta("band_target", null)
	if live.is_empty() or float(b["t"]) <= 0.0:
		for n in live:
			n.set_meta("band_mode", "camp")
			n.remove_meta("band_board")
		if int(b.get("aboard", 0)) > 0:
			(sh.get_meta("cs") as Dictionary)["state"] = "up"
			(sh.get_meta("cs") as Dictionary)["t"] = 0.0
			b["mode"] = "away"
			b["away_t"] = randf_range(70.0, 140.0)
		else:
			b["mode"] = "camp"
		b.erase("board")
		b["aboard"] = 0


## The band away by ship: the raid by the numbers, then the ship back down on its spot - its people out down the ramp.
func _away(bid: String, b: Dictionary, dt: float, pl: CosmosPlanet) -> void:
	var sh = b.get("ship_ref", null)
	if sh == null:
		sh = _free_any(pl, str(b["camp"]))
		b["ship_ref"] = sh
	var st: String = str((sh.get_meta("cs", {}) as Dictionary).get("state", "")) if sh != null and is_instance_valid(sh) else "gone"
	if st == "gone":   # (its camp's ground gone from the world meanwhile: they're home)
		_land_band(b, pl, null)
		return
	if st == "away":
		b["away_t"] = float(b.get("away_t", 0.0)) - dt
		if float(b["away_t"]) <= 0.0:
			var r := RandomNumberGenerator.new()
			r.seed = hash([bid, int(Galaxy.time)])
			var ids: Array = (b["ids"] as Array).filter(func(i): return People.person(i).get("alive", false))
			if ids.size() >= 2:
				var res: Dictionary = load(PE).abstract_raid(str(b["camp"]), r, ids)
				_touch_prey(b, pl, res, r)
			b.erase("prey")
			(sh.get_meta("cs") as Dictionary)["state"] = "in"
			(sh.get_meta("cs") as Dictionary)["t"] = 0.0
	elif st == "down" and float(b.get("away_t", 1.0)) <= 0.0:
		_land_band(b, pl, sh)


func _land_band(b: Dictionary, pl: CosmosPlanet, sh) -> void:
	for pid in b["ids"]:
		var p: Dictionary = People.person(pid)
		if not p.is_empty():
			p["away"] = false
	if sh != null:
		b["foot"] = _foot_of(pl, sh)
		b["foot_t"] = Galaxy.time + 60.0
		b["landed"] = sh   # (its raiders come out of it: in at its door, down its ramp - CosmosNpc.disembark)
	b.erase("ship_ref")
	b["mode"] = "camp"
	b["t"] = 25.0


func _free_any(pl: CosmosPlanet, key: String) -> Node:
	for ch in pl.get_children():
		if ch.has_meta("camp_key") and str(ch.get_meta("camp_key")) == key:
			for sh in ch.get_meta("ships", []):
				if is_instance_valid(sh) and str((sh.get_meta("cs", {"state": "down"}) as Dictionary).get("state", "down")) in ["up", "away", "in"]:
					return sh
	return null
