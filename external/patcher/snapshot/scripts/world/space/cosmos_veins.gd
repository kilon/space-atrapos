class_name CosmosVeins
extends Node3D
## Mineral veins in a world's ground (a child of Cosmos): ore bodies buried a few
## metres down - a winding chain of a mineral, far richer than a deposit on the
## surface - found round you a cell at a time (on a worker, as CosmosDeposits'),
## mined by digging into them with the terrain digger (CosmosDeposits._dig: each
## carve that cuts into one yields its ore). The scanner (CosmosSandbox.scan)
## shows the ones near you as a ghost through the ground for a minute - where to
## dig. What's left of each is kept in the save (CosmosGame.extra "veins").
## Scanned, each is shown as a hologram through the ground (holo_mesh: its ore body a
## glowing glass tube under a wireframe cage, vein_holo.gdshader) - its 3D shape at a
## glance - for the scan's minute, dimmed by what's left of it. The terrain shader
## knows them too (`vein_*`, sent by _send): the dug ground's walls (the voxels) solid
## ore inside a vein.

const CELL := 70.0               # m: one vein at most a cell
const NEAR := 220.0              # m: the veins known round you
const CHANCE := 0.4
const SEEN := 160.0              # m: the scanner shows those within this
const GHOST_TIME := 60.0         # s
const PER_CARVE := 4             # units a carve that cuts into it
const SENT := 16                 # the veins the terrain shader knows (the nearest; its VEINS)
const SENT_PTS := 384            # their points (its vein_pts: each vein its chains one after another, a break (radius -1) between)
const FADE := 6.0                # s: the ghost fading out at its end

var cosmos: Node
var planet: CosmosPlanet
var veins := {}                  # key -> {key, pts (planet-local), r, mineral, units, max}
var _at := Vector3(INF, INF, INF)
var _task := -1
var _found: Array = []
var _check := 0.0
var ghosted := {}                # key -> true: the veins the scanner's shown (till ghost_until)
var ghost_until := 0.0           # (s, ticks)
var ghost_k := 0.0               # the ghost's strength now (the shader's)
var _sent_mat: ShaderMaterial    # (the planet's terrain material the veins were sent to)
var _sent_at := Vector3(INF, INF, INF)
var _holo: MeshInstance3D        # (the scanned veins' hologram: a child of their world)


func _ready() -> void:
	name = "Veins"


func _exit_tree() -> void:
	if _task != -1:   # (let go, not waited for: a wait here, the Cosmos freed, could stall the frame for good behind the
		Jobs.drop(_task)   # pool's queued work - the job writes only into the array it captured)
		_task = -1
	if _sent_mat and is_instance_valid(_sent_mat):
		_sent_mat.set_shader_parameter("vein_n", 0)
		_sent_mat.set_shader_parameter("ghost_k", 0.0)
	if is_instance_valid(_holo):
		_holo.queue_free()


func _pid() -> String:
	return str(planet.rec.get("id", planet.name)) if planet else ""


func _process(delta: float) -> void:
	var w: Node3D = cosmos.walker if cosmos else null
	var pl: CosmosPlanet = w.get("planet") if w else null
	if pl != planet:   # (another world, or none: its veins forgotten)
		planet = pl
		veins = {}
		_at = Vector3(INF, INF, INF)
		_clear_ghosts()
		_send(Vector3.ZERO)
	if planet == null or w.get("deck") != null:
		return
	var local: Vector3 = planet.to_local(w.global_position)
	if not ghosted.is_empty():   # (the ghost: on for its minute, fading out at the end)
		var now := Time.get_ticks_msec() / 1000.0
		var k := clampf((ghost_until - now) / FADE, 0.0, 1.0)
		if k <= 0.0:
			_clear_ghosts()
			_send(local)
		elif absf(k - ghost_k) > 0.004:
			ghost_k = k
			for m: ShaderMaterial in holo_mats():
				m.set_shader_parameter("k", k)
	if local.distance_to(_sent_at) > 25.0:
		_send(local)   # (walked on: the nearest veins again)
	_check -= delta
	if _task != -1 and Jobs.done(_task):
		Jobs.wait(_task)
		_task = -1
		_place(_found, local)
		_send(local)
	elif _task == -1 and _check <= 0.0 and local.distance_to(_at) > 30.0:
		_check = 0.5
		_at = local
		var dug: Dictionary = CosmosGame.extra.get("veins", {}).get(_pid(), {})
		var out := []
		_found = out
		var shape: PlanetShape = planet.shape
		var r: float = planet.radius
		var sd := int(shape.look.get("seed", 0.0) * 1000.0) + 7
		var mix: Dictionary = CosmosDeposits.MIX.get(str(planet.rec.get("type", "")), CosmosDeposits.MIX[""])
		var dd := dug.duplicate()
		_task = Jobs.add(func(): out.append_array(_find(shape, r, sd, mix, local, dd)), false, "veins")


## (Worker) The veins within NEAR of `local`: [key, points, radius, mineral, units, max].
static func _find(shape: PlanetShape, radius: float, sd: int, mix: Dictionary, local: Vector3, dug: Dictionary) -> Array:
	var out := []
	if shape.kind != "rocky":
		return out
	var c0 := (local / CELL).floor()
	var n := int(ceil(NEAR / CELL))
	var total := 0.0
	for m in mix:
		total += float(mix[m])
	for x in range(-n, n + 1):
		for y in range(-n, n + 1):
			for z in range(-n, n + 1):
				var cell := c0 + Vector3(x, y, z)
				var cc := (cell + Vector3(0.5, 0.5, 0.5)) * CELL
				if absf(cc.length() - radius) > CELL * 1.5 or cc.distance_to(local) > NEAR + CELL:
					continue
				var key := "%d,%d,%d" % [cell.x, cell.y, cell.z]
				var left := float(dug.get(key, 1.0))   # (a mined-out one still there: its ore gone, its walls seen)
				var rng := RandomNumberGenerator.new()
				rng.seed = hash([sd, key, "vein"])
				if rng.randf() > CHANCE:
					continue
				var d := ((cell + Vector3(rng.randf(), rng.randf(), rng.randf())) * CELL).normalized()
				var h := shape.height(d)
				if (shape.sea > 0 and h < 1.0) or shape.cleared(d):
					continue
				var start := d * (radius + h - rng.randf_range(3.0, 10.0))
				if (start / CELL).floor() != cell:
					continue
				var pick := rng.randf() * total
				var mineral: String = mix.keys()[0]
				for mm in mix:
					pick -= float(mix[mm])
					if pick <= 0.0:
						mineral = mm
						break
				var body := _shape(rng, start, shape, radius)
				var pts: Array = []
				for q: Vector4 in body[0][0]:
					pts.append(Vector3(q.x, q.y, q.z))
				var units := roundi(float(body[1]) * rng.randf_range(4.0, 7.0) + 40.0)
				out.append([key, pts, rng.randf_range(0.9, 1.7), mineral, maxi(1, roundi(units * left)) if left > 0.0 else 0, units, body])
	return out


## (Worker) A vein's body (VeinsLook's - edited in Morpheas): [chains, length].
static func _shape(rng: RandomNumberGenerator, start: Vector3, shape: PlanetShape, radius: float) -> Array:
	return VeinsLook.body(rng, start, shape, radius)


static func chains_of(v: Dictionary) -> Array:
	return VeinsLook.chains_of(v)


static func holo_mats() -> Array:
	return VeinsLook.holo_mats()


static func holo_mesh(list: Array) -> ArrayMesh:
	return VeinsLook.holo_mesh(list)


func _place(found: Array, local: Vector3) -> void:
	var keep := {}
	for f in found:
		keep[f[0]] = true
		if not veins.has(f[0]):
			veins[f[0]] = {"key": f[0], "pts": f[1], "r": float(f[2]), "mineral": f[3], "units": int(f[4]), "max": int(f[5]), "chains": f[6][0]}
	for k in veins.keys():
		if not keep.has(k) and (veins[k]["pts"][0] as Vector3).distance_to(local) > NEAR + 60.0:
			veins.erase(k)


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## The vein a carve at planet-local `c` (radius `r`) cuts into, or {}.
func vein_at(c: Vector3, r: float) -> Dictionary:
	for k in veins:
		var v: Dictionary = veins[k]
		if int(v["units"]) <= 0:
			continue
		for ch: Array in chains_of(v):
			for i in ch.size() - 1:
				var a: Vector4 = ch[i]
				var b: Vector4 = ch[i + 1]
				if _seg_dist(c, Vector3(a.x, a.y, a.z), Vector3(b.x, b.y, b.z)) < maxf(a.w, b.w) + r:
					return v
	return {}


## A carve of the terrain digger at planet-local `c`: what it cuts out of a vein - into your pack. Units got.
func dig(c: Vector3, r: float) -> int:
	var v := vein_at(c, r)
	if v.is_empty():
		return 0
	var data: Node = CosmosGame.data
	var n := mini(mini(PER_CARVE, int(v["units"])), int(data.room_for(str(v["mineral"]))))
	if n <= 0:
		return -1   # (your pack's full)
	v["units"] = int(v["units"]) - n
	data.add_item(str(v["mineral"]), n)
	if ghosted.has(v["key"]):
		_send(_sent_at)   # (what's left of it: its ghost the dimmer)
		if is_instance_valid(_holo):   # (its hologram and its mark: what's left now - the hologram made again, its mark's count)
			_holo.queue_free()
			_holo = null
			_show_holo()
		_relabel(v)
	var all: Dictionary = CosmosGame.extra.get("veins", {})
	var mine: Dictionary = all.get(_pid(), {})
	mine[v["key"]] = snappedf(float(v["units"]) / maxf(1.0, float(v["max"])), 0.001)
	all[_pid()] = mine
	CosmosGame.extra["veins"] = all
	return n


## Vein `v`'s scan mark (CosmosSandbox.scan_marks - its first point's): its label as reveal gives it, with what's
## left now - mined out: "mined out".
func _relabel(v: Dictionary) -> void:
	var sb: Variant = cosmos.get("sandbox") if cosmos else null
	if sb == null or not (sb.get("scan_marks") is Array):
		return
	var top: Vector3 = (v["pts"] as Array)[0]
	for m: Array in sb.scan_marks:
		if m.size() > 2 and m[0] is Vector3 and (m[0] as Vector3).is_equal_approx(top):
			m[2] = _label(v, top)


func _label(v: Dictionary, top: Vector3) -> String:
	var down := planet.radius + planet.shape.height(top.normalized()) - top.length() if planet else 0.0
	if int(v["units"]) <= 0:
		return "%s - mined out" % name_of(v)
	return "%s (%d) - %d m down" % [name_of(v), int(v["units"]), roundi(down)]


static func name_of(v: Dictionary) -> String:
	return "%s vein" % Items.info(str(v["mineral"])).get("name", v["mineral"])


## The scanner's pulse: the veins within SEEN of `me` (global) shown through the
## ground as a ghost for a minute (the terrain shader's glow - see _send); the
## ones with ore left, their [planet-local point, label] for its marks.
func reveal(me: Vector3) -> Array:
	var out := []
	if planet == null:
		return out
	var local := planet.to_local(me)
	_clear_ghosts()
	for k in veins:
		var v: Dictionary = veins[k]
		var pts: Array = v["pts"]
		if (pts[0] as Vector3).distance_to(local) > SEEN:
			continue
		ghosted[k] = true   # (mined out ones too: grey)
		if int(v["units"]) <= 0:
			continue
		var top: Vector3 = pts[0]
		out.append([top, _label(v, top)])
	if not ghosted.is_empty():
		ghost_until = Time.get_ticks_msec() / 1000.0 + GHOST_TIME
		ghost_k = 1.0
		_show_holo()
	_send(local)
	return out


## The scanned veins' hologram (one mesh, two surfaces: the skin and the cage), on their world.
func _show_holo() -> void:
	var list: Array = []
	for key in ghosted:
		var v: Dictionary = veins.get(key, {})
		if v.is_empty():
			continue
		var lk: Array = CosmosDeposits.LOOK.get(str(v["mineral"]), CosmosDeposits.LOOK["iron_ore"])
		var c: Color = lk[0]
		c.a = clampf(float(v["units"]) / maxf(1.0, float(v["max"])), 0.0, 1.0)
		if int(v["units"]) <= 0:
			c = Color(0.55, 0.58, 0.62, 0.0)   # (dug out: grey)
		list.append({"chains": chains_of(v), "col": c})
	if list.is_empty() or planet == null:
		return
	_holo = MeshInstance3D.new()
	_holo.name = "VeinHologram"
	_holo.mesh = holo_mesh(list)
	_holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mats := holo_mats()
	_holo.set_surface_override_material(0, mats[0])
	_holo.set_surface_override_material(1, mats[1])
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("k", ghost_k if ghost_k > 0.0 else 1.0)   # (made again mid-fade: as faded)
		if planet.material and planet.material.get_shader_parameter("cut_n") != null:   # (what's been dug already: grey in it - and as you dig, CosmosPlanet._send_cuts)
			m.set_shader_parameter("cuts", planet.material.get_shader_parameter("cuts"))
			m.set_shader_parameter("cut_n", planet.material.get_shader_parameter("cut_n"))
	planet.add_child(_holo)


## The veins shown by the scanner now.
func ghosts() -> int:
	return ghosted.size() if ghost_k > 0.0 else 0


func _clear_ghosts() -> void:
	ghosted = {}
	ghost_k = 0.0
	if is_instance_valid(_holo):
		_holo.queue_free()
	_holo = null


## The veins round `local` (planet-local) to the planet's terrain shader: the
## shown ones first, then the nearest - their chains (points, radius), colour
## (LOOK's), what's left, metal / glow / crystal; how many are ghosted (the
## first ones), the ghost's strength. Up to SENT of them (SENT_PTS points);
## none on other worlds.
func _send(local: Vector3) -> void:
	var mat: ShaderMaterial = planet.material if planet and planet.shape.kind == "rocky" else null
	if _sent_mat and _sent_mat != mat and is_instance_valid(_sent_mat):
		_sent_mat.set_shader_parameter("vein_n", 0)
		_sent_mat.set_shader_parameter("ghost_k", 0.0)
	_sent_mat = mat
	_sent_at = local
	if mat == null:
		return
	var list: Array = veins.values()
	list.sort_custom(func(a, b):
		var ga := ghosted.has(a["key"])
		if ga != ghosted.has(b["key"]):
			return ga
		return (a["pts"][0] as Vector3).distance_squared_to(local) < (b["pts"][0] as Vector3).distance_squared_to(local))
	var bound := PackedVector4Array()
	var col := PackedVector4Array()
	var look := PackedVector4Array()
	var span := PackedVector4Array()
	var pts := PackedVector4Array()
	var shown := 0
	for v: Dictionary in list:
		var flat: Array = []   # (its chains one after another, a break between: no segment joins them)
		for ch: Array in chains_of(v):
			if not flat.is_empty():
				flat.append(Vector4(0.0, 0.0, 0.0, -1.0))
			flat.append_array(ch)
		if bound.size() >= SENT or pts.size() + flat.size() > SENT_PTS:
			break
		var r := 0.0
		var mid := Vector3.ZERO
		var m := 0
		for q: Vector4 in flat:
			if q.w >= 0.0:
				mid += Vector3(q.x, q.y, q.z)
				r = maxf(r, q.w)
				m += 1
		mid /= maxi(m, 1)
		var reach := 0.0
		for q: Vector4 in flat:
			if q.w >= 0.0:
				reach = maxf(reach, mid.distance_to(Vector3(q.x, q.y, q.z)))
		var lk: Array = CosmosDeposits.LOOK.get(str(v["mineral"]), CosmosDeposits.LOOK["iron_ore"])
		var c: Color = lk[0]
		span.append(Vector4(pts.size(), pts.size() + flat.size(), 0.0, 0.0))
		pts.append_array(flat)
		bound.append(Vector4(mid.x, mid.y, mid.z, reach + r * 2.7 + 0.5))   # (its ghost's halo across the ground; its ore's reach)
		col.append(Vector4(c.r, c.g, c.b, clampf(float(v["units"]) / maxf(1.0, float(v["max"])), 0.0, 1.0)))
		look.append(Vector4(float(lk[1]), float(lk[2]), 1.0 if lk[3] else 0.0, 0.0))
		if ghosted.has(v["key"]):
			shown += 1   # (they come first: the shader's ghost_n)
	var n := bound.size()
	bound.resize(SENT)
	col.resize(SENT)
	look.resize(SENT)
	span.resize(SENT)
	pts.resize(SENT_PTS)
	mat.set_shader_parameter("vein_bound", bound)
	mat.set_shader_parameter("vein_col", col)
	mat.set_shader_parameter("vein_look", look)
	mat.set_shader_parameter("vein_span", span)
	mat.set_shader_parameter("vein_pts", pts)
	mat.set_shader_parameter("vein_n", n)
	mat.set_shader_parameter("ghost_n", 0)   # (no glow over the ground: the scanned ones are holograms now)
	mat.set_shader_parameter("ghost_k", 0.0)
