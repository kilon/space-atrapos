extends Node
## The shipwrecks on the sea worlds' floors (WreckLook): the ships the giant squid dragged down (sea_kraken.gd adds
## them - lying where they sank, for WRECK_S: many game days) and a few old ones on every sea world (OLD, chosen by its
## seed: in water you can dive to). Round each its loot strewn over the sand - amphorae, crates, copper ingots, spilled
## coins (a MultiMesh a kind) - and its treasure chests (one; three on a rich one); dive down and take them (the
## click: "Take ...", "Open the chest"). What's been taken stays taken (CosmosGame.extra "sea_wreck_taken").
## Sharks patrol them - blue sharks and makos, a great white over a rich one (FishLook's sharks, Fish's sizes): circling
## over the wreck, they come at a swimmer near it and bite (the walker's hurt); shoot them or strike them and they die
## (group "bolt_foe": CosmosBolt, the melee). They're only there round a wreck you're near.
## Known: the wrecks you've seen (within SEEN_M) or heard of (a market trader's rumour - rumour()) are on the compass
## (marks(): CosmosHud). Saved: CosmosGame.extra "sea_wrecks" (the sunk ones), "sea_wreck_taken", "sea_wreck_seen".
## One node, "Wrecks", a child of the Kraken (sea_kraken.gd makes it). No class_name (loaded by path - live code).

const LOOK := preload("res://scripts/world/looks/wreck_look.gd")
const FISH_LOOK := preload("res://scripts/world/looks/fish_look.gd")
const Fish := preload("res://scripts/sim/fish.gd")
const KRAKEN := "res://scripts/world/life/sea_kraken.gd"
const WRECK_S := 17280.0        # s (twelve game days): a sunk ship's wreck lies this long
const OLD := 3                  # old wrecks on every sea world
const OLD_DEPTH := [9.0, 45.0]  # m of water over them
const NEAR := 650.0             # m: a wreck built within this of you
const GONE := 900.0
const SEEN_M := 260.0           # m: come this near and it's known
const REACH := 2.4              # m: a piece within this of you to take it
const CHECK_S := 0.5
const SHARKS := {"normal": [["galazios_karcharias", 2], ["isouros", 1]], "rich": [["galazios_karcharias", 2], ["isouros", 1], ["karcharias", 1]]}
const SHARK_HP := {"galazios_karcharias": 140.0, "isouros": 190.0, "karcharias": 480.0}
const BITE := {"galazios_karcharias": 9.0, "isouros": 13.0, "karcharias": 24.0}
const PATROL := [12.0, 24.0]    # m round the wreck
const HUNT_M := 30.0            # m: a swimmer this near the wreck is hunted
const GOODS := {"amphora": ["wine", "olive_oil", "garum", "honey"], "crate": ["figs", "saffron", "dittany", "luxury_goods", "cheese"]}

var cosmos: Node = null
var live := {}                  # wreck id -> {rec, pl, node, job, out, sharks [], mm {kind: MultiMeshInstance3D}, chests [], pieces []}
var rng := RandomNumberGenerator.new()
var _t := 0.0
static var _old := {}           # world key -> [records] (worked out once a session)
static var _old_jobs := {}      # world key -> [job, out]


## A shark: it circles the wreck, hunts a swimmer near it, bites; hit enough, it dies and sinks.
class Shark extends Node3D:
	var sp := ""
	var reach := 1.2
	var dead := false
	var hp := 150.0
	var bite := 10.0
	var centre := Vector3.ZERO  # (planet-local: the wreck's floor)
	var up_v := Vector3.UP      # (planet-local up there)
	var ring := 16.0
	var ang := 0.0
	var dir := 1.0
	var height := 6.0
	var speed := 3.0
	var mode := "patrol"        # patrol / hunt / turn (away after a bite) / dead
	var mode_t := 0.0
	var bite_t := 0.0
	var flash := 0.0
	var body: MeshInstance3D
	var wrecks: Node = null

	func hurt(dmg: float, _from: Variant = null) -> void:
		if dead:
			return
		hp -= dmg
		flash = 1.0
		mode = "hunt"   # (hurt: it turns on you)
		if hp <= 0.0:
			dead = true
			mode = "dead"
			mode_t = 0.0
			GameLog.post("%s killed" % str(Fish.SPECIES[sp]["name"]), "good")

	func up() -> Vector3:
		return Vector3.ZERO


func _ready() -> void:
	rng.randomize()


func _process(dt: float) -> void:
	if cosmos == null:
		var k := get_parent()
		cosmos = k.get("cosmos") if k else null
		if cosmos == null:
			return
	_t -= dt
	if _t <= 0.0:
		_t = CHECK_S
		_check()
	for id in live:
		var e: Dictionary = live[id]
		if e["node"] == null:
			if int(e["job"]) >= 0 and Jobs.done(int(e["job"])):
				Jobs.wait(int(e["job"]))
				e["job"] = -1
				_build(e)
			continue
		for s: Shark in e["sharks"]:
			if is_instance_valid(s):
				_shark_step(s, dt)


# --- the records ----------------------------------------------------------------------------------------------------

## A wreck the squid made (sea_kraken.gd): {world, d, fwd, kind, empire, name, t, rich, seed} - known at once.
func add(rec: Dictionary) -> void:
	var W: Array = CosmosGame.extra.get("sea_wrecks", [])
	rec["id"] = "sunk:%s:%d" % [str(rec.get("name", "")), int(rec.get("seed", 0))]
	W.append(rec)
	CosmosGame.extra["sea_wrecks"] = W
	_seen(str(rec["id"]))


## Every wreck of world `key` lying there now: the sunk ones not yet gone, the old ones ({} till they're worked out).
func of_world(key: String, pl: Node3D = null) -> Array:
	var out: Array = []
	var W: Array = CosmosGame.extra.get("sea_wrecks", [])
	for i in range(W.size() - 1, -1, -1):
		var r: Dictionary = W[i]
		if Galaxy.time - float(r.get("t", 0.0)) > WRECK_S:
			W.remove_at(i)   # (rotted away, sanded over)
			continue
		if str(r.get("world", "")) == key:
			out.append(r)
	if pl != null:
		out.append_array(old_of(pl))
	return out


## A sea world's old wrecks (worked out on a worker the first time: places with OLD_DEPTH of water over them).
static func old_of(pl: Node3D) -> Array:
	var key: String = load(KRAKEN).key_of(pl)
	if _old.has(key):
		return _old[key]
	if not _old_jobs.has(key):
		var out := {}
		var sh = pl.get("shape")
		var seed := absi(hash(key + "|wrecks"))
		_old_jobs[key] = [Jobs.add(func(): out["w"] = _old_make(sh, key, seed), false, "old wrecks"), out]
		return []
	var j: Array = _old_jobs[key]
	if not Jobs.done(int(j[0])):
		return []
	Jobs.wait(int(j[0]))
	_old[key] = j[1].get("w", [])
	_old_jobs.erase(key)
	return _old[key]


static func old_now(pl: Node3D) -> Array:
	var w := old_of(pl)
	var key: String = load(KRAKEN).key_of(pl)
	while not _old.has(key):
		if _old_jobs.has(key):
			Jobs.wait(int(_old_jobs[key][0]))
		w = old_of(pl)
	return w


static func _old_make(sh, key: String, seed: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var out: Array = []
	var kinds := ["merchant", "merchant", "ferry", "fisher"]
	var emps := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]
	for tries in 1500:
		if out.size() >= OLD:
			break
		var d := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
		var depth: float = float(sh.water_level(d)) - float(sh.height(d))
		if depth < OLD_DEPTH[0] or depth > OLD_DEPTH[1]:
			continue
		var far := true
		for o: Dictionary in out:
			if Vector3(o["d"][0], o["d"][1], o["d"][2]).angle_to(d) < 0.05:
				far = false
		if not far:
			continue
		var fw := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized().rotated(d, r.randf() * TAU)
		var i := out.size()
		out.append({"id": "old:%s:%d" % [key, i], "world": key, "d": [d.x, d.y, d.z], "fwd": [fw.x, fw.y, fw.z], "kind": kinds[r.randi() % kinds.size()],
			"empire": emps[r.randi() % emps.size()], "name": "", "t": -1.0, "rich": r.randf() < 0.35, "seed": r.randi(), "old": true})
	return out


static func _taken(id: String) -> Dictionary:
	var T: Dictionary = CosmosGame.extra.get("sea_wreck_taken", {})
	return T.get(id, {"p": [], "c": []})


static func _take(id: String, what: String, i: int) -> void:
	var T: Dictionary = CosmosGame.extra.get("sea_wreck_taken", {})
	var e: Dictionary = T.get(id, {"p": [], "c": []})
	(e[what] as Array).append(i)
	T[id] = e
	CosmosGame.extra["sea_wreck_taken"] = T


static func _seen(id: String) -> void:
	var S: Dictionary = CosmosGame.extra.get("sea_wreck_seen", {})
	S[id] = true
	CosmosGame.extra["sea_wreck_seen"] = S


static func known(id: String) -> bool:
	return bool(CosmosGame.extra.get("sea_wreck_seen", {}).get(id, false))


static func _frame(pl: Node3D, rec: Dictionary) -> Transform3D:
	var d := Vector3(rec["d"][0], rec["d"][1], rec["d"][2]).normalized()
	var fw := Vector3(rec["fwd"][0], rec["fwd"][1], rec["fwd"][2])
	fw = (fw - d * fw.dot(d)).normalized()
	var R := float(pl.get("radius"))
	return Transform3D(Basis.looking_at(fw, d), d * (R + float(pl.get("shape").height(d))))


# --- near you -------------------------------------------------------------------------------------------------------

func _walker() -> Node3D:
	return cosmos.get("walker") if cosmos else null


func _check() -> void:
	var f: Node3D = cosmos.focus() if cosmos.has_method("focus") else null
	var want := {}
	if f != null:
		for pl in cosmos.get("planets"):
			if not is_instance_valid(pl) or pl.shape == null or int(pl.shape.sea) != 1:
				continue
			var fl: Vector3 = pl.to_local(f.global_position)
			if fl.length() > float(pl.radius) + 9000.0:
				continue
			for rec: Dictionary in of_world(load(KRAKEN).key_of(pl), pl):
				var at := _frame(pl, rec).origin
				var dd := fl.distance_to(at)
				var id := str(rec["id"])
				if dd < SEEN_M and not known(id):
					_seen(id)
					GameLog.post("A shipwreck on the sea floor%s" % (" - the %s" % str(rec["name"]) if str(rec.get("name", "")) != "" else ""), "info")
				if dd < NEAR or (live.has(id) and dd < GONE):
					want[id] = [rec, pl]
	for id in live.keys():
		if not want.has(id):
			_drop(id)
	for id in want:
		if not live.has(id):
			_start(want[id][0], want[id][1])


func _start(rec: Dictionary, pl: Node3D) -> void:
	var out := {}
	var fr := _frame(pl, rec)
	var sh = pl.get("shape")
	var R := float(pl.get("radius"))
	var age := 1.0 if rec.get("old", false) else clampf((Galaxy.time - float(rec.get("t", 0.0))) / WRECK_S, 0.0, 1.0)
	var params := {"kind": rec.get("kind", "merchant"), "empire": rec.get("empire", "minoa"), "rich": rec.get("rich", false), "age": age}
	var seed := int(rec.get("seed", 1))
	var job := Jobs.add(func():
		var d := LOOK.build(seed, params)
		# (each piece and chest on the floor where it lies: planet-local)
		var place := func(x: float, z: float, yaw: float, tilt: float, lift: float) -> Transform3D:
			var p := fr * Vector3(x, 0, z)
			var u := p.normalized()
			var fw := (fr.basis.z - u * fr.basis.z.dot(u)).normalized().rotated(u, yaw)
			var b := Basis.looking_at(fw, u) * Basis(Vector3(1, 0, 0), tilt)
			return Transform3D(b, u * (R + float(sh.height(u)) + lift))
		var pieces: Array = []
		for pc: Dictionary in d["layout"]["pieces"]:
			var lying := absf(float(pc["tilt"])) > 1.0
			pieces.append(place.call(float(pc["x"]), float(pc["z"]), float(pc["yaw"]), float(pc["tilt"]), 0.17 if lying and pc["k"] == "amphora" else -0.03))
		var chests: Array = []
		for c: Dictionary in d["layout"]["chests"]:
			chests.append(place.call(float(c["x"]), float(c["z"]), float(c["yaw"]), 0.0, -0.05))
		d["at_pieces"] = pieces
		d["at_chests"] = chests
		out["d"] = d, false, "shipwreck")
	live[str(rec["id"])] = {"rec": rec, "pl": pl, "node": null, "job": job, "out": out, "sharks": [], "mm": {}, "chests": [], "pieces": [], "frame": fr}


func _drop(id: String) -> void:
	var e: Dictionary = live[id]
	if int(e["job"]) >= 0:
		Jobs.drop(int(e["job"]))   # (let go, not waited for: it writes only into its holder - a wait here froze the game up to 1.6 s)
	if e["node"] != null and is_instance_valid(e["node"]):
		(e["node"] as Node).queue_free()
	for s in e["sharks"]:
		if is_instance_valid(s):
			(s as Node).queue_free()
	live.erase(id)


## Its pieces put down: the hull, a MultiMesh a loot kind, the chests, its sharks.
func _build(e: Dictionary) -> void:
	var d: Dictionary = e["out"].get("d", {})
	var pl: Node3D = e["pl"]
	if d.is_empty() or not is_instance_valid(pl):
		return
	var rec: Dictionary = e["rec"]
	var id := str(rec["id"])
	var n := Node3D.new()
	n.name = "Wreck"
	pl.add_child(n)
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	if not (d["hull"] as Array).is_empty():
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d["hull"])
		hull.mesh = am
	hull.material_override = EmpireKit.mat("wreck", str(rec.get("empire", "minoa")))
	hull.transform = e["frame"]
	hull.visibility_range_end = 900.0
	n.add_child(hull)
	var taken := _taken(id)
	var lay: Dictionary = d["layout"]
	var by_kind := {}
	for i in (lay["pieces"] as Array).size():
		var k := str(lay["pieces"][i]["k"])
		if not by_kind.has(k):
			by_kind[k] = []
		(by_kind[k] as Array).append(i)
	var mat := FISH_LOOK.material()
	var pieces: Array = []
	pieces.resize((lay["pieces"] as Array).size())
	for k in by_kind:
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d["loot"][k])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = am
		var list: Array = by_kind[k]
		mm.instance_count = list.size()
		for j in list.size():
			var i: int = list[j]
			var xf: Transform3D = d["at_pieces"][i]
			pieces[i] = {"k": k, "mm": mm, "slot": j, "at": xf.origin, "taken": (taken["p"] as Array).has(i)}
			mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), xf.origin) if pieces[i]["taken"] else xf)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Loot_" + k
		mi.multimesh = mm
		mi.material_override = mat
		mi.visibility_range_end = 260.0
		n.add_child(mi)
		e["mm"][k] = mi
	var chests: Array = []
	var cb := ArrayMesh.new()
	cb.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d["chest"]["body"])
	var cl := ArrayMesh.new()
	cl.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d["chest"]["lid"])
	for i in (d["at_chests"] as Array).size():
		var c := Node3D.new()
		c.name = "Chest%d" % i
		c.transform = d["at_chests"][i]
		var body := MeshInstance3D.new()
		body.mesh = cb
		body.material_override = mat
		c.add_child(body)
		var lid := MeshInstance3D.new()
		lid.name = "Lid"
		lid.mesh = cl
		lid.material_override = mat
		lid.position = Vector3(0, 0.54, -0.3)
		c.add_child(lid)
		n.add_child(c)
		var open := (taken["c"] as Array).has(i)
		_lid(c, open)
		chests.append({"node": c, "open": open})
	e["node"] = n
	e["pieces"] = pieces
	e["chests"] = chests
	# Its sharks.
	var fr: Transform3D = e["frame"]
	var sharks: Array = []
	for row: Array in SHARKS["rich" if bool(rec.get("rich", false)) else "normal"]:
		for q in int(row[1]):
			sharks.append(_shark(str(row[0]), pl, fr, sharks.size()))
	e["sharks"] = sharks


func _lid(c: Node3D, open: bool) -> void:
	var lid := c.get_node("Lid") as Node3D
	lid.rotation = Vector3(-1.9 if open else 0.0, 0, 0)
	var glow := c.get_node_or_null("Glow")
	if not open and glow == null:
		var l := OmniLight3D.new()
		l.name = "Glow"
		l.light_color = Color(1.0, 0.78, 0.35)
		l.light_energy = 1.4
		l.omni_range = 6.0
		l.position = Vector3(0, 1.0, 0)
		c.add_child(l)
	elif open and glow:
		glow.queue_free()


func _shark(sp: String, pl: Node3D, fr: Transform3D, i: int) -> Shark:
	var F: Dictionary = Fish.SPECIES[sp]
	var L := lerpf(float(F["len"][0]), float(F["len"][1]), rng.randf_range(0.45, 0.85))
	var s := Shark.new()
	s.name = "Shark_" + sp
	s.sp = sp
	s.wrecks = self
	s.hp = float(SHARK_HP.get(sp, 150.0))
	s.bite = float(BITE.get(sp, 10.0))
	s.reach = maxf(0.8, L * 0.32)
	s.centre = fr.origin
	s.up_v = fr.origin.normalized()
	s.ring = rng.randf_range(PATROL[0], PATROL[1])
	s.ang = rng.randf() * TAU
	s.dir = 1.0 if i % 2 == 0 else -1.0
	var depth := float(pl.get("shape").water_level(s.up_v)) - float(pl.get("shape").height(s.up_v))
	s.height = clampf(rng.randf_range(3.0, 7.0), 1.5, maxf(1.5, depth - 2.0))
	s.speed = rng.randf_range(2.6, 3.6)
	var mi := MeshInstance3D.new()
	mi.mesh = FISH_LOOK.mesh_of(sp, L, i + 3)
	mi.name = "Body"
	s.add_child(mi)
	s.body = mi
	s.add_to_group("bolt_foe")
	pl.add_child(s)
	s.position = s.centre + s.up_v * s.height
	return s


## A shark's frame: round its ring over the wreck, at a swimmer near it, away after a bite; dead, sinking.
func _shark_step(s: Shark, dt: float) -> void:
	var pl := s.get_parent() as Node3D
	if pl == null:
		return
	s.mode_t += dt
	s.bite_t -= dt
	s.flash = maxf(0.0, s.flash - dt * 3.0)
	var u := s.up_v
	var w := _walker()
	var target := Vector3.INF
	var wl := Vector3.INF
	if w != null and w.get("planet") == pl and not bool(w.get("downed")) and (bool(w.get("diving")) or bool(w.get("swimming"))):
		wl = pl.to_local(w.global_position)
	if s.mode == "dead":
		s.position -= u * dt * 0.6
		s.body.rotation.z = lerpf(s.body.rotation.z, PI, dt * 0.8)
		if s.mode_t > 25.0:
			s.queue_free()
		return
	if wl != Vector3.INF and (wl.distance_to(s.centre) < HUNT_M or s.position.distance_to(wl) < 12.0):
		if s.mode == "patrol":
			s.mode = "hunt"
			s.mode_t = 0.0
	elif s.mode == "hunt":
		s.mode = "patrol"
	var go: Vector3
	var spd := s.speed
	match s.mode:
		"hunt":
			target = wl + u * 0.9
			spd = s.speed * 2.1
			if s.position.distance_to(target) < s.reach + 1.0 and s.bite_t <= 0.0:
				s.bite_t = 1.6
				(w as Object).call("hurt", s.bite, s)
				if DisplayServer.get_name() != "headless":
					Sfx.play("skill/punch", -2.0, 0.15)
				s.mode = "turn"
				s.mode_t = 0.0
				s.dir = -s.dir
		"turn":
			spd = s.speed * 1.6
			if s.mode_t > 2.2:
				s.mode = "patrol" if wl == Vector3.INF else "hunt"
	if target == Vector3.INF:
		s.ang += s.dir * dt * spd / s.ring
		var e1 := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
		var e2 := u.cross(e1)
		var r := s.ring * (1.6 if s.mode == "turn" else 1.0)
		target = s.centre + (e1 * cos(s.ang) + e2 * sin(s.ang)) * r + u * s.height
	go = target - s.position
	var L := go.length()
	if L > 0.01:
		var want := go / L
		var fwd := -s.basis.z
		var nf := fwd.slerp(want, clampf(dt * 2.2, 0.0, 1.0)).normalized() if fwd.dot(want) > -0.98 else want
		s.basis = Basis.looking_at(nf, u)
		s.position += nf * minf(spd * dt, L)
	s.body.rotation.y = sin(Time.get_ticks_msec() * 0.001 * (4.0 + spd) + s.ang * 3.0) * 0.12   # (its swimming: the body swung side to side)


# --- what you take --------------------------------------------------------------------------------------------------

## What the click does here: [text, "wreck:<id>:p|c:<i>"] or [].
func prompt() -> Array:
	var w := _walker()
	if w == null or live.is_empty():
		return []
	for id in live:
		var e: Dictionary = live[id]
		if e["node"] == null or w.get("planet") != e["pl"]:
			continue
		var pl: Node3D = e["pl"]
		var wl := pl.to_local(w.global_position)
		if wl.distance_to((e["frame"] as Transform3D).origin) > 70.0:
			continue
		for i in (e["chests"] as Array).size():
			var c: Dictionary = e["chests"][i]
			if not c["open"] and wl.distance_to((c["node"] as Node3D).position) < REACH:
				return ["Open the chest", "wreck:%s:c:%d" % [id, i]]
		for i in (e["pieces"] as Array).size():
			var p = e["pieces"][i]
			if p != null and not p["taken"] and wl.distance_to(p["at"]) < REACH:
				return [_take_text(str(p["k"])), "wreck:%s:p:%d" % [id, i]]
	return []


func _take_text(k: String) -> String:
	match k:
		"amphora":
			return "Take the amphora"
		"crate":
			return "Take the crate"
		"ingot":
			return "Take the copper ingot"
	return "Take the coins"


## The click: a piece taken, a chest opened - what's in it given you.
func use(cmd: String) -> void:
	var parts := cmd.split(":")
	if parts.size() < 4:
		return
	var i := int(parts[parts.size() - 1])
	var what := parts[parts.size() - 2]
	var id := ":".join(parts.slice(1, parts.size() - 2))
	if not live.has(id):
		return
	var e: Dictionary = live[id]
	var data = CosmosGame.data
	var r := RandomNumberGenerator.new()
	r.seed = absi(hash("%s|%s|%d" % [id, what, i]))
	var got: Array = []   # [[item, n]]
	if what == "c":
		var c: Dictionary = e["chests"][i]
		if c["open"]:
			return
		var dr := r.randi_range(900, 2400) * (2 if bool(e["rec"].get("rich", false)) else 1)
		got = [["credits", dr], ["luxury_goods", r.randi_range(1, 3)], [["saffron", "dittany", "honey"][r.randi() % 3], r.randi_range(2, 5)]]
		if not _room(data, got):
			return
		c["open"] = true
		_lid(c["node"], true)
		_take(id, "c", i)
	else:
		var p: Dictionary = e["pieces"][i]
		if p["taken"]:
			return
		match str(p["k"]):
			"amphora":
				got = [[GOODS["amphora"][r.randi() % 4], r.randi_range(2, 4)]]
			"crate":
				got = [[GOODS["crate"][r.randi() % 5], r.randi_range(2, 6)]]
			"ingot":
				got = [["credits", r.randi_range(160, 320)]]
			_:
				got = [["credits", r.randi_range(60, 260)]]
		if not _room(data, got):
			return
		p["taken"] = true
		var mm: MultiMesh = p["mm"]
		mm.set_instance_transform(int(p["slot"]), Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), p["at"]))
		_take(id, "p", i)
	var words: Array = []
	for g: Array in got:
		if data:
			data.add_item(str(g[0]), int(g[1]))
		words.append(("%d drachmas" % int(g[1])) if str(g[0]) == "credits" else "%d %s" % [int(g[1]), Items.display_name(str(g[0]))])
	GameLog.post("From the wreck: " + ", ".join(words), "loot")
	if cosmos and cosmos.get("hud"):
		cosmos.hud.flash(", ".join(words), 2.5)
	if DisplayServer.get_name() != "headless":
		Sfx.play("pirate/loot_take", -4.0, 0.1)


func _room(data, got: Array) -> bool:
	if data == null:
		return true
	for g: Array in got:
		if str(g[0]) != "credits" and data.room_for(str(g[0])) < int(g[1]):
			if cosmos and cosmos.get("hud"):
				cosmos.hud.flash("No room in the hold for it", 2.0)
			return false
	return true


# --- known ----------------------------------------------------------------------------------------------------------

## The known wrecks near you for the compass: [[global, name]].
func marks() -> Array:
	var out: Array = []
	var w := _walker()
	if w == null or w.get("planet") == null:
		return out
	var pl: Node3D = w.planet
	for rec: Dictionary in of_world(load(KRAKEN).key_of(pl), pl):
		if not known(str(rec["id"])):
			continue
		var g := pl.to_global(_frame(pl, rec).origin)
		if g.distance_to(w.global_position) < 4000.0:
			out.append([g, "Wreck of the %s" % str(rec["name"]) if str(rec.get("name", "")) != "" else "Shipwreck"])
	return out


## A market trader's word of an old wreck on this world you don't know of yet: [choice text, callable] or [].
static func rumour(cosmos: Node, say: Callable) -> Array:
	var w: Node3D = cosmos.get("walker") if cosmos and is_instance_valid(cosmos.get("walker")) else null
	if w == null or w.get("planet") == null or int(w.planet.shape.sea) != 1:
		return []
	var pl: Node3D = w.planet
	var near: Dictionary = {}
	var best := INF
	for rec: Dictionary in old_of(pl):
		if known(str(rec["id"])):
			continue
		var dd := pl.to_local(w.global_position).distance_to(_frame(pl, rec).origin)
		if dd < best:
			best = dd
			near = rec
	if near.is_empty():
		return []
	return ["Any wrecks round here?", func():
		_seen(str(near["id"]))
		say.call("The nets snag on an old wreck out there - %.1f km off. The divers say there's still treasure on her, and sharks round her. It's on your compass now." % (best / 1000.0))]
