extends Node3D
## A pirate's shock grenade in the world (no class_name: loaded by path - `load(SELF).throw(...)`). Thrown by
## NpcTactics (a foe gone behind cover): lobbed on a solved arc at where it was last seen, it bounces off the ground and
## off what the planet's collision space holds (Collide - Jolt: rocks, trunks, camp walls), rolls to a stop, its core
## blinking faster as the fuse runs, then goes off - a blast (BLAST_DMG, falling off to BLAST_R) - and leaves an electric
## field (FIELD_T s, FIELD_R m): jagged arcs crackling from its prongs over the ground and into anyone inside, who is
## hurt a tick at a time (energy: the armour's energy resist) and electrocuted - you tremble (the "shocked" clip), slowed,
## the screen's edge flickering blue and the view jolting (the walker reads its meta "shock_until").
## A child of the planet, moving in planet-local space (the floating origin and the turning world carry it). The look:
## scripts/world/looks/shock_grenade_look.gd (ECurve, built once on a worker; a plain stand-in until it's in).
## A new script (its own members are fine: nothing alive had them).

const LOOK := "res://scripts/world/looks/shock_grenade_look.gd"
const SELF := "res://scripts/world/life/shock_grenade.gd"
const G := 11.0             # the planets' pull, as the walker's
const FUSE := 1.9           # s from the throw
const BLAST_R := 4.5
const BLAST_DMG := 26.0
const FIELD_R := 3.6
const FIELD_T := 2.8
const FIELD_DPS := 10.0
const TICK := 0.25
const SHOCK_HOLD := 0.45    # (s the walker trembles after a tick)
const RAD := 0.06           # its collision radius
const ARC_N := 6            # arcs over the ground
const ARC_EVERY := 0.06
const IMMUNE := ["pirate", "skeleton", "demon", "minotaur", "guardian", "kilon"]

var planet: Node3D
var cosmos: Node
var vel := Vector3.ZERO     # planet-local m/s
var t := 0.0
var state := "fly"          # fly / field / gone
var resting := false
var _tick := 0.0
var _arc_t := 0.0
var _body: Node3D
var _light: OmniLight3D
var _arcs: MeshInstance3D
var _im: ImmediateMesh
var _spin := Vector3.ZERO


## Throws one from `from` (global) to land at `at` (global), `miss` m of error. Returns the grenade.
static func throw(c: Node, pl: Node3D, from: Vector3, at: Vector3, miss := 1.0) -> Node3D:
	var g: Node3D = (load(SELF) as GDScript).new()
	g.name = "ShockGrenade"
	g.planet = pl
	g.cosmos = c
	pl.add_child(g)
	var a := pl.to_local(from)
	var b := pl.to_local(at)
	var up := ((a + b) * 0.5).normalized()
	var side := up.cross(b - a).normalized() if (b - a).length() > 0.1 else Vector3.ZERO
	b += side * randfn(0.0, miss) + (b - a).normalized() * randfn(0.0, miss * 0.7)
	g.position = a
	g.vel = solve(a, b, up)
	g._spin = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
	return g


## The launch velocity from `a` to land at `b` (locally flat ground, `up` the planet's up there): a lob - the longer the
## throw the higher the arc, so it goes over cover rather than into it.
static func solve(a: Vector3, b: Vector3, up: Vector3) -> Vector3:
	var d := (b - a).length()
	var tt := clampf(0.6 + d / 16.0, 0.8, 2.1)
	return (b - a) / tt + up * (0.5 * G * tt)


## The time a throw from `a` to `b` takes (for the fuse): the same as solve's.
static func flight_t(a: Vector3, b: Vector3) -> float:
	return clampf(0.6 + (b - a).length() / 16.0, 0.8, 2.1)


# --- The look ---------------------------------------------------------------------------------------------------------

## The grenade's mesh, built once on a worker (Engine meta "shock_grenade_mesh"); null until it's in (start it early:
## warm()).
static func mesh() -> Mesh:
	var st: Dictionary = Engine.get_meta("shock_grenade_mesh") if Engine.has_meta("shock_grenade_mesh") else {}
	if st.has("mesh"):
		return st["mesh"]
	var ECB = load("res://scripts/world/ecurve/ec_build.gd")
	if not st.has("job"):
		st["job"] = ECB.build(load(LOOK), 1, {}, {}, {"asset": "shock_grenade", "threads": false})
		Engine.set_meta("shock_grenade_mesh", st)
		return null
	if not ECB.done(st["job"]):
		return null
	var job: Dictionary = st["job"]
	st["mesh"] = (job["result"] as Dictionary).get("body") if str(job["state"]) == "done" else null
	if st["mesh"] == null:
		push_error("shock_grenade: the look failed: %s" % job["error"])
		st["mesh"] = _stand_in()
	return st["mesh"]


## Starts the look's build (a pirate camp dressed: the grenades ready before the first is thrown).
static func warm() -> void:
	mesh()


static func material() -> Material:
	return load("res://scripts/world/ecurve/ec_materials.gd").call("palette_mat", "pirates", "hull")


static func _stand_in() -> Mesh:
	var m := CapsuleMesh.new()
	m.radius = 0.045
	m.height = 0.11
	return m


## The arcs' material (CosmosWarm draws it at the title): unshaded, added - a white-hot blue.
static func arc_material() -> Material:
	if Engine.has_meta("shock_arc_mat"):
		return Engine.get_meta("shock_arc_mat")
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(3, 3, 3)   # (past white: the glow takes it - the vertex colours, 8-bit, stay under 1)
	Engine.set_meta("shock_arc_mat", m)
	return m


## A node with the grenade's look (in a pirate's hand, or flying): mesh, or the stand-in until it's in.
static func model() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Nade"
	var m := mesh()
	mi.mesh = m if m else _stand_in()
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, -0.055, 0)   # (its centre at the node's)
	return mi


# --- Flight, fuse, field -----------------------------------------------------------------------------------------------

func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	_body.add_child(model())
	_light = OmniLight3D.new()
	_light.light_color = Color(0.55, 0.8, 1.0)
	_light.omni_range = 2.5
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)


func _physics_process(delta: float) -> void:
	if planet == null or not is_instance_valid(planet):
		queue_free()
		return
	t += delta
	match state:
		"fly":
			var n := 3
			for i in n:
				_move(delta / n)
			_body.rotate_x(_spin.x * delta * (0.15 if resting else 1.0))
			_body.rotate_z(_spin.z * delta * (0.15 if resting else 1.0))
			# the core blinking, faster as the fuse runs down
			var left := FUSE - t
			var rate := lerpf(3.0, 14.0, clampf(1.0 - left / FUSE, 0.0, 1.0))
			_light.light_energy = 1.6 if fmod(t * rate, 1.0) < 0.4 else 0.15
			if t >= FUSE:
				_go_off()
		"field":
			_field(delta)


func _move(dt: float) -> void:
	var up := position.normalized()
	if not resting:
		vel -= up * G * dt
	var to := position + vel * dt
	# what the planet's collision space holds (Jolt): a bounce off its face
	var col: Node = planet.get_node_or_null("Collide")
	var sp: Variant = col.get("space") if col else null
	if sp is RID and (sp as RID).is_valid() and (to - position).length() > 0.0005:
		var q := PhysicsRayQueryParameters3D.create(position, to + (to - position).normalized() * RAD, 1 | 2)   # (the world's and the dead's - not a ragdoll's ground patch)
		var hit := PhysicsServer3D.space_get_direct_state(sp).intersect_ray(q)
		if not hit.is_empty():
			var nrm: Vector3 = hit["normal"]
			to = (hit["position"] as Vector3) + nrm * RAD
			vel = vel.bounce(nrm) * 0.35
			if nrm.dot(up) > 0.6 and vel.length() < 0.8:
				resting = true
				vel = Vector3.ZERO
	# the ground
	var dn := to.normalized()
	var gr := float(planet.get("radius")) + maxf(planet.get("shape").height(dn), 0.0) + RAD
	if to.length() < gr:
		to = dn * gr
		var vn := vel.dot(dn)
		if vn < 0.0:
			vel -= dn * vn * 1.3          # (a dull bounce)
		vel -= (vel - dn * vel.dot(dn)) * 0.35   # (the ground's grip)
		if vel.length() < 0.6:
			resting = true
			vel = Vector3.ZERO
	elif resting:
		to = dn * gr
	position = to


func _go_off() -> void:
	state = "field"
	t = 0.0
	var up_g: Vector3 = planet.global_basis * position.normalized()
	Fx.spawn("grenade_blast", planet, global_position, 1.0, Fx.basis_up(up_g))
	Fx.spawn("shock_field", planet, global_position, 1.0, Fx.basis_up(up_g))
	var cam = cosmos.get("cam") if cosmos else null
	for x in _near(BLAST_R + 1.0):
		var d: float = (x as Node3D).global_position.distance_to(global_position)
		var k := clampf(1.0 - d / BLAST_R, 0.0, 1.0)
		if k > 0.0:
			x.call("hurt", BLAST_DMG * (0.35 + 0.65 * k), global_position)
			if x == cosmos.get("walker") and cam and cam.has_method("shake"):
				cam.shake(0.35 + 0.5 * k)
	_body.visible = true   # (the can stays, its prongs throwing the field)
	_im = ImmediateMesh.new()
	_arcs = MeshInstance3D.new()
	_arcs.mesh = _im
	_arcs.material_override = arc_material()
	_arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arcs.top_level = true   # (drawn in world space: the arcs reach the people round it)
	add_child(_arcs)
	_light.omni_range = FIELD_R * 2.2


## Everyone the grenade can hurt within `r` m: you (on foot, on this world), and the people who aren't the pirates' kind.
func _near(r: float) -> Array:
	var out := []
	if cosmos == null:
		return out
	var w = cosmos.get("walker")
	if w and is_instance_valid(w) and w.get("planet") == planet and w.get("deck") == null and not w.get("downed") \
			and (w as Node3D).global_position.distance_to(global_position) < r:
		out.append(w)
	var npcs = cosmos.get("npcs")
	if npcs is Array:
		for x in npcs:
			if is_instance_valid(x) and not x.get("dead") and str(x.get("role")) not in IMMUNE \
					and (x as Node3D).global_position.distance_to(global_position) < r:
				out.append(x)
	return out


func _field(delta: float) -> void:
	if t >= FIELD_T:
		state = "gone"
		queue_free()
		return
	var fade := clampf((FIELD_T - t) / 0.5, 0.0, 1.0)
	_light.light_energy = (2.0 + randf() * 3.0) * fade
	_tick -= delta
	var inside := _near(FIELD_R)
	if _tick <= 0.0:
		_tick = TICK
		for x in inside:
			x.call("hurt", FIELD_DPS * TICK, global_position)
			Fx.spawn("shock_hit", x, (x as Node3D).global_position + (x as Node3D).global_basis.y * 1.0, 1.0)
			if x == cosmos.get("walker"):
				x.set_meta("shock_until", Time.get_ticks_msec() / 1000.0 + SHOCK_HOLD)
				var cam = cosmos.get("cam")
				if cam and cam.has_method("shake"):
					cam.shake(0.18)
			else:
				x.set_meta("shock_until", Time.get_ticks_msec() / 1000.0 + SHOCK_HOLD)
	_arc_t -= delta
	if _arc_t <= 0.0:
		_arc_t = ARC_EVERY
		_draw_arcs(inside, fade)


## The field's bolts: from the prongs out over the ground (ARC_N, new each ARC_EVERY s) and into everyone inside -
## jagged ribbons (two crossed strips a segment, so they read from any side), white at the core, blue at the ends.
func _draw_arcs(inside: Array, fade: float) -> void:
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var up: Vector3 = planet.global_basis * position.normalized()
	var from := global_position + up * 0.12
	var ax := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var reach := FIELD_R * clampf(t / 0.25, 0.3, 1.0)
	for i in ARC_N:
		var a := randf() * TAU
		var r := randf_range(0.8, reach)
		var to := global_position + ax.rotated(up, a) * r + up * randf_range(-0.1, 0.25)
		_bolt(from, to, up, 0.035, fade)
	for x in inside:
		var to2: Vector3 = (x as Node3D).global_position + (x as Node3D).global_basis.y * randf_range(0.3, 1.4)
		_bolt(from, to2, up, 0.05, fade)
	_im.surface_end()


func _bolt(a: Vector3, b: Vector3, up: Vector3, w: float, fade: float) -> void:
	var n := 7
	var d := b - a
	var side := d.cross(up).normalized()
	if side.length() < 0.5:
		side = up.cross(Vector3.RIGHT).normalized()
	var pts := [a]
	for i in range(1, n):
		var k := float(i) / n
		var j := d.length() * 0.12 * sin(k * PI)
		pts.append(a + d * k + side * randf_range(-j, j) + up * randf_range(-j, j) * 0.7)
	pts.append(b)
	for i in n:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var dir := (p1 - p0).normalized()
		var c0 := Color(0.85, 0.95, 1.0) * fade
		var c1 := Color(0.25, 0.55, 1.0) * (0.7 * fade)
		var col0 := c0.lerp(c1, float(i) / n)
		var col1 := c0.lerp(c1, float(i + 1) / n)
		var ww := w * (1.0 - 0.5 * float(i) / n)
		for s in [dir.cross(up).normalized(), dir.cross(dir.cross(up)).normalized()]:
			var o: Vector3 = s * ww
			_quad(p0 - o, p0 + o, p1 + o, p1 - o, col0, col1)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color) -> void:
	for v in [[a, ca], [b, ca], [c, cb], [a, ca], [c, cb], [d, cb]]:
		_im.surface_set_color(v[1])
		_im.surface_add_vertex(v[0])
