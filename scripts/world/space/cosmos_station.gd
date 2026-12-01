class_name CosmosStation
extends Node3D
## A space station (the 3D game): big - ~2.5 km across - each empire's its own
## design, from its reference sheet (the Minoans', Athens', Sparta's, Mycenae's,
## Ionia's, the Cyclades', the Sea Peoples'; the independents': a tower, a ring,
## solar wings) in the empire's look (EmpireKit): its model - an ECurve object
## (StationLook: art/models/stations/<empire>.glb, modelled in Morpheas) - and
## four landing platforms out from its ring (a platform model each: big ones
## for the largest freighters, three pads on the small), each pad a lift down
## a lit shaft closed by sliding shutters, guns at the platforms' corners.
## Docking is flown by hand: ask for a pad (Cosmos.request_dock), fly to it,
## set down on it - its lift takes the ship into the hangar. Other ships use
## the pads too (CosmosNpcShip). Its solid parts are boxes and cylinders, kept
## as data (~400 a station - no nodes) on the models' solids ("atrapos_hit":
## moved or deleted with them in Morpheas, not reshaped): the camera and the
## ships bump into them (push_out, cam_hit).

const PAD_SMALL := 90.0        # m across: ships up to ~70 m
const PAD_LARGE := 230.0       # the big freighters
## Each model's platforms: [the radius they stand out from, their decks' height] (its ring's outer face, as baked).
const LAYOUT := {"minoa": [893.8, -43.0], "athens": [946.3, -24.0], "sparta": [1044.5, -38.0], "mycenae": [921.5, -38.0],
	"ionia": [912.5, -14.0], "cyclades": [872.4, -14.0], "pirates": [934.9, -30.0], "": [920.0, -23.0]}

var record := {}
var reach := 1300.0            # (the HUD, clearances)
var bay := Vector3.ZERO        # (kept for old callers: the first pad)
## The pads: [{id, at (local, its top's middle), size, owner (a node or null), label}]
var pads: Array = []
var _ring: Node3D              # (kept for the solids' maths: nothing turns)
var _mats := {}
## The parts ships bump into: [in the ring?, centre, bound, inverse transform, half size, cylinder?, basis]
var _solids: Array = []
var _bound := 0.0
## Its landing platforms - each over a port (a hangar module under it: CosmosHangar):
## [{centre, yaw, pd (deep, outward), pw (wide, along its pads), big, pads: [ids]}]
var platforms: Array = []
## The port module's numbers (platform space: x out, z along its pads, y up from the platform's middle).
const PORT_FLOOR := 12.4 - 60.0        # the port's floor: a pad's top, LIFT_DEPTH down (= Cosmos.LIFT_DEPTH)
const PORT_CEIL := -14.0               # its hall's ceiling (the platform's underside: -12)
const PORT_INSET := 6.0                # m in from the platform's inner edge (where it meets the ring) the port's inner wall stands - clear of the ring
const PORT_ROOMS := 40.0               # m out past the platform: the concourse, the rooms, their windows
var _finished := false
var _emp := ""


## `staged`: only its layout now (a loading step: its models asked for on
## workers) - `finish` puts them in (its solids, the pads' lights) in the next.
func setup(st: Dictionary, staged := false) -> void:
	record = st
	add_to_group("cam_solid")   # (the camera stops short of its parts)
	set_meta("cam_reach", 2200.0)
	name = str(st.get("name", "Station")).replace(" ", "_")
	set_meta("edit_key", "station/%s/%s" % [str(st.get("empire", "")), str(st.get("id", name))])   # (the Live Editor's edits: this station)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(st.get("id", name)))
	var emp := str(st.get("empire", ""))
	_emp = emp if EmpireKit.LOOKS.has(emp) and LAYOUT.has(emp) else ""
	var lamp: Color = EmpireKit.look(_emp)["lamp"]
	_mats = {"pad": _mat(Color(0.2, 0.21, 0.23), 0.4, 0.7), "dark": EmpireKit.zone_mat(EmpireKit.IRON, "station", _emp),
		"glow": _mat(lamp, 0.0, 0.5, lamp * 3.0), "lights": _mat(lamp, 0.0, 0.5, lamp * 2.4)}
	_ring = Node3D.new()
	_ring.name = "Ring"
	add_child(_ring)
	for id in [_emp, "platform_big", "platform_small", "turret"]:
		StationLook.request(id)   # (on workers - at the title already, usually: CosmosWarm)
	var at: Array = LAYOUT[_emp]
	_ring_platforms(float(at[0]), float(at[1]))
	reach = float(at[0]) + PAD_LARGE + 80.0
	rotation.y = rng.randf() * TAU
	if not staged:
		finish()


var turrets: Array = []        # its guns (CosmosLaw fires them): Node3D [base, head (turns; its barrels along -z)]


func finish() -> void:
	if _finished:
		return
	_finished = true
	var body := Node3D.new()
	body.name = "Body"
	add_child(body)
	var mat := EmpireKit.mat("station", _emp)
	_put(body, _emp, Transform3D.IDENTITY, mat)
	for pf in platforms:
		_put(body, "platform_big" if pf["big"] else "platform_small", Transform3D(Basis(Vector3.UP, float(pf["yaw"])), pf["centre"]), mat)
	_shutters()
	_turrets()
	bay = pads[0]["at"] if not pads.is_empty() else Vector3.ZERO
	for pd in pads:   # (the pads' decks)
		var deck := pd["deck"] as MeshInstance3D
		var half := (deck.mesh as BoxMesh).size * 0.5
		var xf := deck.transform
		_solids.append([false, xf.origin, half.length(), xf.affine_inverse(), half, false, xf.basis])
		_bound = maxf(_bound, xf.origin.length() + half.length())
	SolidsEdit.installed(self)   # (its solids as edited in the Live Editor, if they were)
	_merge()   # (the pads' lights, a mesh a pad)


## Model `id`'s solids into `body`, placed by `xf` (shared meshes - every station of it draws the same), in the
## station's material (its windows glass); their solid parts into _solids.
func _put(body: Node3D, id: String, xf: Transform3D, mat: Material) -> void:
	for s in StationLook.solids(id):
		var mi := MeshInstance3D.new()
		mi.name = str(s[0])
		mi.mesh = s[1]
		mi.transform = xf * (s[2] as Transform3D)
		mi.material_override = _glass_mat() if str(s[0]).begins_with("Windows") else mat
		if str(s[0]).begins_with("Windows"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)
		for h in s[3]:
			var hx: Transform3D = xf * (h[1] as Transform3D)
			var half: Vector3 = h[2]
			_solids.append([false, hx.origin, half.length(), hx.affine_inverse(), half, bool(h[0]), hx.basis])
			_bound = maxf(_bound, hx.origin.length() + half.length())


static var _glass: StandardMaterial3D


static func _glass_mat() -> StandardMaterial3D:
	if _glass == null:
		_glass = EmpireKit.glass().duplicate() as StandardMaterial3D
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED   # (seen from inside the rooms too)
	return _glass


static func _out(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


## The landing platforms: four out from the ring's outer face at `r_out`, their decks at `y` (each a
## platform model - finish() puts them in), floodlit; their pads.
func _ring_platforms(r_out: float, y: float) -> void:
	var pad_id := 1
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var dir := _out(a)
		var big := i % 2 == 0
		var pw := PAD_LARGE + 60.0 if big else PAD_SMALL * 3.0 + 80.0
		var pd := PAD_LARGE + 60.0 if big else PAD_SMALL + 70.0
		var centre := dir * (r_out + pd * 0.5 - 4.0) + Vector3(0, y, 0)
		var side := dir.cross(Vector3.UP)
		var n := 1 if big else 3
		var holes: Array = []
		for j in n:
			holes.append([(j - (n - 1) * 0.5) * (PAD_SMALL + 20.0), PAD_LARGE if big else PAD_SMALL])
		var rec := {"centre": centre, "yaw": -a, "pd": pd, "pw": pw, "big": big, "pads": [], "holes": holes}
		for h in holes:
			_pad(pad_id, centre + side * float(h[0]) + Vector3(0, 12.4, 0), h[1], -a, (pd - float(h[1])) * 0.5)
			pads[pads.size() - 1]["platform"] = platforms.size()
			pads[pads.size() - 1]["along"] = float(h[0])
			rec["pads"].append(pad_id)
			pad_id += 1
		platforms.append(rec)
		var flood := OmniLight3D.new()
		flood.light_color = (EmpireKit.look(_emp)["lamp"] as Color).lerp(Color(1.0, 0.9, 0.75), 0.6)
		flood.light_energy = 3.0
		flood.omni_range = pw * 1.3
		flood.omni_attenuation = 0.6
		flood.shadow_enabled = false
		flood.position = centre + Vector3(0, 110.0, 0) - dir * pd * 0.3
		add_child(flood)


## The pads' lights merged into one mesh a pad (lit for you); their decks kept
## apart (their lifts move), and the models' solids (in Body: shared meshes).
func _merge() -> void:
	var groups := {}
	for parent: Node3D in [self, _ring]:
		for ch in parent.get_children():
			var mi := ch as MeshInstance3D
			if mi == null or mi.has_meta("keep"):
				continue
			var key := "%s|%s|%s" % [parent.get_instance_id(), mi.material_override.get_instance_id(), str(mi.get_meta("group", ""))]
			if not groups.has(key):
				groups[key] = [parent, mi.material_override, SurfaceTool.new(), mi.get_meta("group", "")]
				(groups[key][2] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			(groups[key][2] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
			parent.remove_child(mi)
			mi.free()
	for key in groups:
		var g: Array = groups[key]
		var mi := MeshInstance3D.new()
		mi.mesh = (g[2] as SurfaceTool).commit()
		mi.material_override = g[1]
		(g[0] as Node3D).add_child(mi)
		if str(g[3]) != "":
			for p in pads:
				if "pad%d" % int(p["id"]) == str(g[3]):
					p["glows"] = [mi]


## The camera's line from `o` along `dir`: where it first meets a part (or INF).
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var lo := to_local(o)
	var ld := global_basis.inverse() * dir
	if lo.length() > _bound + limit:
		return INF
	var ring_inv := _ring.transform.affine_inverse()
	var best := INF
	for s in _solids:
		var q: Vector3 = ring_inv * lo if s[0] else lo
		var qd: Vector3 = ring_inv.basis * ld if s[0] else ld
		var c: Vector3 = s[1]
		var r: float = s[2]
		# (a quick sphere test first)
		var tc := (c - q).dot(qd)
		if (q + qd * clampf(tc, 0.0, limit)).distance_squared_to(c) > r * r:
			continue
		var inv: Transform3D = s[3]
		var a := inv * q
		var d: Vector3 = inv.basis * qd
		var h: Vector3 = s[4]
		var t0 := 0.0
		var t1 := minf(limit, best)
		var hit := true
		for k in 3:
			if absf(d[k]) < 1e-8:
				if absf(a[k]) > h[k]:
					hit = false
					break
				continue
			var ta := (-h[k] - a[k]) / d[k]
			var tb := (h[k] - a[k]) / d[k]
			if ta > tb:
				var x := ta
				ta = tb
				tb = x
			t0 = maxf(t0, ta)
			t1 = minf(t1, tb)
			if t0 > t1:
				hit = false
				break
		if hit and t0 > 0.0:
			best = t0
	return best


## How far to move a ball (at `p`, radius `r`, in the world) to get it out of
## the station's parts: the sum of the pushes (zero when clear).
func push_out(p: Vector3, r: float) -> Vector3:
	var lp := to_local(p)
	if lp.length() > _bound + r:
		return Vector3.ZERO
	var rp := _ring.transform.affine_inverse() * lp
	var total := Vector3.ZERO
	for s in _solids:
		var q: Vector3 = rp if s[0] else lp
		var lim: float = float(s[2]) + r
		if q.distance_squared_to(s[1]) > lim * lim:
			continue
		var l: Vector3 = s[3] * q
		var h: Vector3 = s[4]
		var push := Vector3.ZERO
		if s[5]:
			var rad := Vector2(l.x, l.z)
			var rl := rad.length()
			if absf(l.y) > h.y + r or rl > h.x + r:
				continue
			var side := h.x + r - rl
			var cap := h.y + r - absf(l.y)
			if side < cap:
				push = Vector3(rad.x, 0, rad.y) / maxf(rl, 0.001) * side
			else:
				push = Vector3(0, signf(l.y) if l.y != 0.0 else 1.0, 0) * cap
		else:
			var c := l.clamp(-h, h)
			var d := l - c
			var dl := d.length()
			if dl >= r:
				continue
			if dl > 0.0001:
				push = d / dl * (r - dl)
			else:
				var best := INF
				for a in 3:
					var depth := h[a] - absf(l[a]) + r
					if depth < best:
						best = depth
						push = Vector3.ZERO
						push[a] = depth * (signf(l[a]) if l[a] != 0.0 else 1.0)
		var b: Basis = s[6]
		if s[0]:
			b = _ring.basis * b
		total += global_basis * (b * push)
	return total


## A landing pad: its deck (the lift), its rim lights, its number, and the
## shutters that close its shaft: slats stacked on the platform each side
## (`margin` deep), sliding out over the hole, one under another, to meet in
## the middle (set_hatch).
func _pad(id: int, at: Vector3, size: float, yaw: float, margin := 30.0) -> void:
	var deck := _node(_box(Vector3(size, 2.0, size)), _mats["pad"], at - Vector3(0, 1.0, 0))
	deck.name = "Pad%d" % id
	deck.set_meta("keep", true)
	deck.rotation.y = yaw
	# (its axis painted on it, a chevron at its top end - toward the station: where a ship's nose goes)
	var axis := MeshInstance3D.new()
	axis.mesh = _box(Vector3(size * 0.7, 0.06, 1.4))
	axis.material_override = _mats["glow"]
	axis.position = Vector3(size * 0.05, 1.03, 0)
	deck.add_child(axis)
	for sz in [-1.0, 1.0]:
		var chev := MeshInstance3D.new()
		chev.mesh = _box(Vector3(size * 0.16, 0.06, 1.4))
		chev.material_override = _mats["glow"]
		chev.position = Vector3(-size * 0.34 + size * 0.055, 1.03, sz * size * 0.055)
		chev.rotation.y = sz * PI * 0.25
		deck.add_child(chev)
	var glows: Array = []
	for e in 4:
		var a := yaw + e * PI * 0.5
		var d := Vector3(cos(a), 0, -sin(a))
		var strip := _node(_box(Vector3(size * 0.96, 0.6, 2.0)), _mats["glow"], at + d.cross(Vector3.UP) * (size * 0.5 + 1.6) + Vector3(0, 0.3, 0))
		strip.rotation.y = a
		strip.set_meta("group", "pad%d" % id)
		glows.append(strip)
	var l := Label3D.new()
	l.text = str(id)
	l.font_size = 128             # (not 512: sixteen times the glyphs' pixels to make - a 15 ms frame at the first station)
	l.pixel_size = size / 350.0
	l.position = at + Vector3(0, 0.6, 0)
	l.rotation = Vector3(-PI * 0.5, yaw + PI * 0.5, 0)   # (read coming in from outside)
	l.modulate = Color(1, 1, 1, 0.8)
	add_child(l)
	# The shutters: n slats a side, telescoping (stacked when open, side by side shut) -
	# instances of one mesh for the whole station (_shutters), placed by set_hatch.
	var slats: Array = []
	var half := size * 0.5 + 0.5
	var n := maxi(1, ceili(half / maxf(margin - 5.0, 8.0)))
	var sl := half / n + 1.5
	var b := Basis(Vector3.UP, yaw)
	for sx in [-1.0, 1.0]:
		for j in n:
			# {open (x, y), shut (x, y) - pad space: x across the platform's depth, y over its top; size; lit edge}
			slats.append({"i": _slat_n, "open": Vector2(sx * (half + 1.0 + sl * 0.5), 0.8 + j * 1.25),
				"shut": Vector2(sx * (half - (j + 0.5) * (half / n)), 0.6 + (j % 2) * 0.3), "basis": b,
				"size": Vector3(sl, 1.0, size + 3.0), "edge": _edge_n if j == n - 1 else -1, "side": sx, "j": j, "n": n})
			_slat_n += 1
			if j == n - 1:
				_edge_n += 1
	var p := {"id": id, "at": at, "size": size, "owner": null, "glows": glows, "yaw": yaw, "deck": deck, "label": l, "slats": slats}
	pads.append(p)


## Its guns: a heavy turret at each platform's outer corners - the turret model's base on the deck, its head
## (armoured, twin long barrels: every other solid of it) turning 5 m up - in the empire's look.
func _turrets() -> void:
	var mat := EmpireKit.mat("station", _emp)
	var parts := StationLook.solids("turret")
	for pf in platforms:
		var b := Basis(Vector3.UP, float(pf["yaw"]))
		for sz in [-1.0, 1.0]:
			var at: Vector3 = (pf["centre"] as Vector3) + b * Vector3(float(pf["pd"]) * 0.5 - 9.0, 12.0, sz * (float(pf["pw"]) * 0.5 - 9.0))
			var t := Node3D.new()
			t.name = "Gun%d" % turrets.size()
			t.position = at
			add_child(t)
			var base := MeshInstance3D.new()
			base.name = "Base"
			t.add_child(base)
			var head := Node3D.new()
			head.name = "Head"
			head.position = Vector3(0, 5.0, 0)
			head.rotation.y = float(pf["yaw"]) - PI * 0.5 + sz * 0.4   # (resting: out over the platform's edge)
			t.add_child(head)
			for s in parts:
				var mi := base if str(s[0]) == "Base" else MeshInstance3D.new()
				mi.mesh = s[1]
				mi.material_override = mat
				mi.visibility_range_end = 9000.0
				if mi == base:
					mi.transform = s[2]
				else:
					mi.name = str(s[0])
					mi.transform = Transform3D(Basis.IDENTITY, Vector3(0, -5.0, 0)) * (s[2] as Transform3D)
					head.add_child(mi)
			turrets.append(t)


## Every pad's shutter slats: one MultiMesh (and one of their lit edges), all open.
var _slat_n := 0
var _edge_n := 0
var _slats: MultiMesh
var _edges: MultiMesh


func _shutters() -> void:
	_slats = MultiMesh.new()
	_slats.transform_format = MultiMesh.TRANSFORM_3D
	_slats.mesh = _box(Vector3.ONE)
	_slats.instance_count = _slat_n
	_edges = MultiMesh.new()
	_edges.transform_format = MultiMesh.TRANSFORM_3D
	_edges.mesh = _box(Vector3.ONE)
	_edges.instance_count = _edge_n
	for mm in [[_slats, _mats["dark"], "Shutters"], [_edges, _mats["glow"], "ShutterEdges"]]:
		var mi := MultiMeshInstance3D.new()
		mi.name = mm[2]
		mi.multimesh = mm[0]
		mi.material_override = mm[1]
		add_child(mi)
	for p in pads:
		set_hatch(p, 0.0)


## The pad's shutters: open (0) - stacked beside it - to shut (1), sliding over
## its shaft, the far ones first out of the stack.
func set_hatch(p: Dictionary, k: float) -> void:
	if _slats == null:
		return
	for e in p["slats"]:
		var n: int = e["n"]
		var j: int = e["j"]
		var kj := smoothstep(0.0, 1.0, clampf(k * 1.4 - (n - 1 - j) * 0.4 / n, 0.0, 1.0))
		var o: Vector2 = e["open"]
		var c: Vector2 = e["shut"]
		var y := lerpf(o.y, c.y, smoothstep(0.6, 1.0, kj))   # (along at its stack's height, down into place at the end)
		var b: Basis = e["basis"]
		var at: Vector3 = (p["at"] as Vector3) + b * Vector3(lerpf(o.x, c.x, kj), y, 0)
		var sz: Vector3 = e["size"]
		_slats.set_instance_transform(int(e["i"]), Transform3D(b.scaled_local(sz), at))
		if int(e["edge"]) >= 0:
			var ea := at + b * Vector3(-float(e["side"]) * sz.x * 0.5, 0.3, 0)
			_edges.set_instance_transform(int(e["edge"]), Transform3D(b.scaled_local(Vector3(0.8, 0.5, sz.z)), ea))


## The pad's lift: its deck (and the ship on it) `depth` metres down.
func lower_pad(p: Dictionary, depth: float) -> void:
	(p["deck"] as Node3D).position = (p["at"] as Vector3) - Vector3(0, 1.0 + depth, 0)
	(p["label"] as Node3D).position = (p["at"] as Vector3) + Vector3(0, 0.6 - depth, 0)


## A pad free for a ship `length` long (the smallest that takes it), or {}.
func free_pad(length: float, near := Vector3.ZERO) -> Dictionary:
	var best := {}
	for p in pads:
		if p["owner"] != null and is_instance_valid(p["owner"]):
			continue
		if float(p["size"]) < length * 1.15:
			continue
		if best.is_empty() or float(p["size"]) < float(best["size"]) or (float(p["size"]) == float(best["size"]) and to_global(p["at"]).distance_to(near) < to_global(best["at"]).distance_to(near)):
			best = p
	return best


## A platform's port in the station's space: its floor's middle under the
## platform, x out, z along its pads (CosmosHangar's frame).
func port_transform(i: int) -> Transform3D:
	var pf: Dictionary = platforms[i]
	return Transform3D(Basis(Vector3.UP, float(pf["yaw"])), (pf["centre"] as Vector3) + Vector3(0, PORT_FLOOR, 0))


## The pad's top, as a transform in the world (its up: the station's).
func pad_transform(p: Dictionary) -> Transform3D:
	var b := global_basis * Basis(Vector3.UP, float(p["yaw"]))
	return Transform3D(b, to_global(p["at"]))


## Lights a pad (assigned to you) or dims it.
func light_pad(p: Dictionary, on: bool) -> void:
	for g: MeshInstance3D in p.get("glows", []):
		if is_instance_valid(g):
			g.material_override = _mats["lights"] if on else _mats["glow"]


## A part that's a node of its own (a pad's deck - its lift moves; its lights - lit for you).
func _node(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	return mi


## A plain material (lit, or glowing). The first of each kind is kept for the
## run: the engine makes a standard material's shader for its set of features
## and drops it with the last material that has them - made again (a 10+ ms
## frame, and its pipelines with it) at the next scene's first one.
static var _kept := {}


static func _mat(c: Color, metal: float, rough: float, glow := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
	if not _kept.has(glow != Color.BLACK):
		_kept[glow != Color.BLACK] = m
	return m


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func _cyl(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s
