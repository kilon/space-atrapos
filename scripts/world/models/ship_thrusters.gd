extends RefCounted
## A ship's manoeuvring thrusters firing: the small nozzles ShipKit.rcs set round its hull (each in its layout's "rcs":
## [mouth, the way its exhaust goes, its size] in the holder's space - up, down, out to a side, fore and aft) puff as the
## ship is pushed that way - lifting (the ones under it), sinking (the ones on top), sliding to a side (the other
## side's), turning (fore and aft on opposite sides). Asked every frame by the ship that flies (CosmosNpcShip - its push
## read from how it moves; CosmosShip - yours, from the thrust you ask for): the puffs a child "Rcs" of its hull's holder,
## made the first time it's near (one cone mesh and one material for every ship - engine.gdshader's plume), gone with a
## new hull. Loaded by path (no class name: live code); its state in the ship's metas ("rcs_p" its place and turn a
## frame ago, "rcs_v" its speed then).

## How far off (m) a ship's puffs are drawn - beyond it nothing is done.
const NEAR := 700.0
## The speed (m/s) across a nozzle's way that fires it full, and the acceleration (m/s²) that does.
const FULL_SPEED := 6.0
const FULL_PUSH := 5.0
## The weakest push (0..1) that shows: under it the nozzle's dark.
const SHOW := 0.12
## A puff's length and width by the nozzle's size (its "rcs" entry's third number).
const LONG := 24.0
const WIDE := 2.6
## How fast a puff comes and goes (1/s).
const EASE := 8.0
## The puffs' colour (a hot white-blue, the same for every empire - cold gas, not the main engines' fire).
const TINT := Color(0.7, 0.85, 1.0)

static var _mat: ShaderMaterial
static var _cone: ArrayMesh


## Fire the thrusters of the ship `root` (its holder "Hull" carries the layout) for this frame. `push`: the push wanted in
## the ship's own space (x right, y up, z back; -1..1 each) - INF: read from how it moved since the last frame.
static func drive(root: Node3D, delta: float, push := Vector3.INF) -> void:
	if root == null or delta <= 0.0 or LodDriver._compat():
		return
	var holder := root.get_node_or_null("Hull") as Node3D
	if holder == null:
		return
	var lay: Dictionary = holder.get_meta("rig", {}).get("lay", {})
	var nz: Array = lay.get("rcs", [])
	if nz.is_empty():
		return
	var vp := root.get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	var far := cam == null or cam.global_position.distance_to(root.global_position) > NEAR
	var xf := root.global_transform
	var spin := Vector3.ZERO
	var vel := Vector3.ZERO
	var acc := Vector3.ZERO
	if root.has_meta("rcs_p"):   # (how it moved: its speed and turn in its own space)
		var was: Transform3D = root.get_meta("rcs_p")
		var inv := xf.basis.orthonormalized().inverse()
		vel = inv * (xf.origin - was.origin) / delta
		var q := (was.basis.orthonormalized().inverse() * xf.basis.orthonormalized()).get_rotation_quaternion()
		spin = q.get_axis() * q.get_angle() / delta if q.get_angle() > 0.0001 else Vector3.ZERO
		acc = (vel - (root.get_meta("rcs_v", vel) as Vector3)) / delta
	root.set_meta("rcs_p", xf)
	root.set_meta("rcs_v", vel)
	var node := holder.get_node_or_null("Rcs") as Node3D
	if far:
		if node and node.visible:
			node.visible = false
		return
	if node == null:
		node = _make(holder, nz)
	node.visible = true
	var kids := node.get_children()
	var k := clampf(delta * EASE, 0.0, 1.0)
	for i in mini(kids.size(), nz.size()):
		var e: Array = nz[i]
		var p: Vector3 = e[0]
		var w: Vector3 = e[1]
		var f := 0.0
		if push != Vector3.INF:   # (asked for: the pilot's - and its turn's share)
			f = -push.dot(w)
		else:   # (what it's doing: its speed across the nozzle's way and its push that way)
			var at := vel + spin.cross(p)
			f = -at.dot(w) / FULL_SPEED - acc.dot(w) / FULL_PUSH * 0.5
		if absf(w.z) > 0.7:
			f *= 0.4   # (fore and aft: the main engines do most of that)
		f = clampf(f, 0.0, 1.0)
		var m := kids[i] as MeshInstance3D
		var now := lerpf(float(m.get_meta("k", 0.0)), f, k)
		m.set_meta("k", now)
		var on := now > SHOW
		if m.visible != on:
			m.visible = on
		if on:
			var s := float(e[2])
			m.scale = Vector3(s * WIDE, s * WIDE, s * LONG * (0.35 + 0.65 * now))
			m.set_instance_shader_parameter("level", 0.6 + 1.4 * now)


## The puffs' node under the hull's holder: a cone at each nozzle's mouth along its exhaust's way, dark.
static func _make(holder: Node3D, nz: Array) -> Node3D:
	var node := Node3D.new()
	node.name = "Rcs"
	holder.add_child(node)
	for e: Array in nz:
		var p: Vector3 = e[0]
		var w: Vector3 = (e[1] as Vector3).normalized()
		var m := MeshInstance3D.new()
		m.mesh = cone()
		m.material_override = mat()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var up := Vector3.UP if absf(w.y) < 0.9 else Vector3.FORWARD
		m.transform = Transform3D(Basis.looking_at(-w, up), p)   # (its +Z the exhaust's way)
		m.visible = false
		node.add_child(m)
	return node


## The puffs' material (engine.gdshader's plume, its own tint - warmed with your ship's engines).
static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/world/engine.gdshader")
		_mat.set_shader_parameter("glow", false)
		_mat.set_shader_parameter("tint", TINT)
	return _mat


## A puff's cone: its mouth a circle of radius 1 at z 0, its point at z 1 (UV.y along it).
static func cone() -> ArrayMesh:
	var fx: GDScript = load("res://scripts/world/fx/fx_ec.gd")
	if fx.call("on"):   # (ECurve: a cone cage - its tip a tiny ring, grid-capped; fx_ec)
		return fx.call("shared", "thruster_cone", func() -> ArrayMesh: return fx.call("cone_rec", 10).call("mesh", ["uv"]))
	if _cone == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 10
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			for v in [[Vector3(cos(a0), sin(a0), 0), Vector2(float(i) / n, 0)], [Vector3(cos(a1), sin(a1), 0), Vector2(float(i + 1) / n, 0)],
					[Vector3(0, 0, 1), Vector2((i + 0.5) / n, 1)]]:
				st.set_uv(v[1])
				st.add_vertex(v[0])
		_cone = st.commit()
	return _cone
