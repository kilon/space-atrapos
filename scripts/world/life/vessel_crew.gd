extends Node3D
## A vessel's people aboard (no class name - loaded by path): a child "Crew" of the vessel (a river barge, a sea ship,
## a fishing boat, a flying NPC ship's holder), made if missing - its helmsman at the helm (at his console, his hands
## on its controls; at a sea ship's steering oar's tiller; in a ship's pilot's seat), its hands at their places (a
## deckhand at the bow, passengers sat on its benches). Each a child of the Crew node at a place in the vessel's own
## space: moved with it every frame, never sliding, seated ones staying seated. Its people in their empire's dress
## (CosmosNpc.people_id / dress - the character cache's models: Characters; one made a time, never waited for), drawn
## only within NEAR of the camera (the sea's people's reach) - further off, none.
## Solid for the walker on the deck (push: out of their places' circles - the vessel's confine calls it); a word with
## one (prompt: the nearest within reach; the owner says what he says - where the vessel's bound).
##   const VC := preload("res://scripts/world/life/vessel_crew.gd")
##   VC.ensure(vessel, spots, empire, seed)   # spots: [{role, at, face, clip, title, prop?}] (vessel-local)
##   VC.push(vessel, l)                       # a walker's point `l` (vessel-local) kept out of them
##   VC.near(vessel, l, reach)                # the nearest one within reach: {k, role, title} or {}

const SELF := "res://scripts/world/life/vessel_crew.gd"
const NEAR := 180.0            # m from the camera: its people drawn within this
const FAR := 220.0             # ...let go past this
const BODY_R := 0.32           # m: one of them, for the walker (CosmosWalker.BODY_R besides)
const MAKE_EVERY := 0.15       # s between one made and the next


## The Crew of `v` made if missing (or its places changed: set again) - {role, at, face, clip, title, prop}.
static func ensure(v: Node3D, spots: Array, emp: String, seed: int, host: Node3D = null) -> Node3D:
	var at: Node3D = host if host != null else v
	var c := at.get_node_or_null("Crew") as Node3D
	var sig := hash(str(spots) + emp)
	if c != null and int(c.get_meta("sig", 0)) == sig:
		return c
	if c != null:
		at.remove_child(c)
		c.queue_free()
	c = (load(SELF) as GDScript).new()
	c.name = "Crew"
	c.set_meta("sig", sig)
	c.set_meta("spots", spots)
	c.set_meta("emp", emp if emp != "" else "minoa")
	c.set_meta("seed", seed)
	c.set_meta("vessel", v)
	at.add_child(c)
	return c


static func of(v: Node3D) -> Node3D:
	if v == null:
		return null
	var c := v.get_node_or_null("Crew") as Node3D
	if c == null:
		var h := v.get_node_or_null("Hull")
		c = h.get_node_or_null("Crew") as Node3D if h else null
	return c


## A walker's point `l` (the vessel's space) kept out of its people's places (their circles on its deck: theirs and
## the walker's body); `l` as it was where none is near.
static func push(v: Node3D, l: Vector3) -> Vector3:
	var c := of(v)
	if c == null or c.get_parent() != v:
		return l
	var r := BODY_R + CosmosWalker.BODY_R
	var spots: Array = c.get_meta("spots", [])
	for k in spots.size():
		if c.get_node_or_null("M%d" % k) == null:
			continue
		var p: Vector3 = spots[k]["at"]
		if absf(l.y - p.y) > 1.6:
			continue
		var d := Vector2(l.x - p.x, l.z - p.z)
		var dl := d.length()
		if dl < r:
			var dir := d / dl if dl > 0.01 else Vector2(1, 0)
			l.x = p.x + dir.x * r
			l.z = p.z + dir.y * r
	return l


## The one of them nearest `l` (the vessel's space) within `reach` m: {k, role, title} or {}.
static func near(v: Node3D, l: Vector3, reach := 1.9) -> Dictionary:
	var c := of(v)
	if c == null:
		return {}
	var spots: Array = c.get_meta("spots", [])
	var best := {}
	var bd := reach
	for k in spots.size():
		if c.get_node_or_null("M%d" % k) == null:
			continue
		var p: Vector3 = spots[k]["at"]
		var d := Vector2(l.x - p.x, l.z - p.z).length()
		if d < bd and absf(l.y - p.y) < 2.0:
			bd = d
			best = {"k": k, "role": str(spots[k].get("role", "")), "title": str(spots[k].get("title", "deckhand"))}
	return best


## How many of them are made (drawn) now - and the helmsman's place, at his helm (tests).
func made() -> int:
	var n := 0
	for ch in get_children():
		if ch.name.begins_with("M"):
			n += 1
	return n


# --- Made near the camera, let go far --------------------------------------------------------

func _ready() -> void:
	process_priority = -2   # (after the vessels are posed: they're children - nothing to move, only to make or let go)


func _process(delta: float) -> void:
	var t := float(get_meta("t", 0.0)) - delta
	set_meta("t", t)
	if t > 0.0:
		return
	set_meta("t", 0.25)
	var spots: Array = get_meta("spots", [])
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var d := global_position.distance_to(cam.global_position) if cam else 0.0
	var show := d < NEAR and bool(get_meta("on", true))
	if not show and (d > FAR or not bool(get_meta("on", true))):
		for ch in get_children():
			if ch.name.begins_with("M"):
				ch.queue_free()
				remove_child(ch)
		return
	if not show:
		return
	for k in spots.size():   # (one made a time)
		if get_node_or_null("M%d" % k) == null:
			_make(k, spots[k])
			return


func _make(k: int, s: Dictionary) -> void:
	var emp := str(get_meta("emp", "minoa"))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(get_meta("seed", 0)) * 31 + k * 977
	var id := CosmosNpc.people_id(emp, rng)
	if not Stage3D.has_model(id):
		return   # (its model still being made: the next look)
	var m := Node3D.new()
	m.name = "M%d" % k
	var at: Vector3 = s["at"]
	var f: Vector3 = s.get("face", Vector3(0, 0, -1))
	f.y = 0.0
	if f.length_squared() < 1e-4:
		f = Vector3(0, 0, -1)
	m.transform = Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), at)
	var model: Node3D = Stage3D._scene(id).instantiate()
	model.rotation.y = PI
	m.add_child(model)
	CosmosNpc.dress(model, id, emp, "")
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		var clip := str(s.get("clip", "idle"))
		Stage3D.loop_clips(anim, id, ["idle", "sit", "console", "stool"])
		if not anim.has_animation(clip):
			clip = "idle" if anim.has_animation("idle") else ""
		if clip != "":
			anim.play(clip)
			anim.seek(rng.randf() * 2.0, true)
	if str(s.get("prop", "")) == "tiller":
		m.add_child(_tiller(emp))
	add_child(m)


## A sea ship's helm before its helmsman: a post up from the deck and the tiller bar across it, under his hands.
static func _tiller(emp: String) -> MeshInstance3D:
	var mk := EmpireKit.Mesher.new()
	mk.cyl(Vector3(0, 0, -0.42), Vector3(0, 0.98, -0.42), 0.06, 0.05, EmpireKit.WOOD, 8)
	mk.cyl(Vector3(-0.32, 1.04, -0.36), Vector3(0.32, 1.04, -0.36), 0.035, 0.035, EmpireKit.WOOD, 8)
	mk.cyl(Vector3(0, 0.98, -0.42), Vector3(0, 1.05, -0.36), 0.05, 0.04, EmpireKit.GOLD, 8)
	var mi := MeshInstance3D.new()
	mi.name = "Tiller"
	mi.mesh = mk.commit()
	mi.material_override = EmpireKit.mat("hull", emp)
	return mi
