class_name CosmosMonster
extends Node3D
## A space monster (the 3D game): the 2D game's unique creatures
## (EnemyTypes.MONSTERS) in 3D, met at the system's monster signals - "Unknown
## bio-signature" - Void Leviathan, Cetus, Charybdis, Skylla, the Hydra,
## Cerberus, the Chimera, Echidna, the Minotaur. Each is a model -
## art/models/monsters/<kind>.glb, an ECurve object (its parts tubes swept along their paths, fins extruded - heads
## with jaws, eyes, horns, crowns, teeth, armour bands; modelled in Morpheas) - loaded on a worker, its parts merged
## as ONE mesh (once a kind, shared), and moves in its shader (monster.gdshader): every vertex carries how it sways
## (its parts' finish wrote it - CUSTOM0: its phase along its limb, how far, which way - swimming waves, writhing
## tentacles, beating fins, striding legs, a turning vortex) - so a 400 m creature is one draw.
## Head toward -z. Its length is the 2D game's (px) in metres.
##
## It swims about its lair; within SIGHT of you it comes for you, keeping
## its distance, and attacks in patterns of slow glowing orbs (rings round
## its aim with a gap in the middle, fans, a spiral, a bloom) - each
## telegraphed by its glow gathering (CHARGE) - and rams you if you come too
## close. Shields soak hits and come back; at no hull it dies: a bounty, the
## signal done. Hit anywhere along its body (spheres along the rings of the parts that take hits - their finish's
## "hit": every how many rings).

const SIGHT := 3500.0
const CHARGE := 0.9
const PAUSE := 1.8
const ORB_SPEED := 260.0
const SHADER := preload("res://shaders/world/monster.gdshader")
const KINDS := ["void_leviathan", "cetus", "charybdis", "skylla", "hydra", "cerberus", "chimera", "echidna", "minotaur"]

var kind := "void_leviathan"
var cosmos: Node
var label := ""
var length := 300.0
var reach := 60.0              # (the HUD: its rough size)
var shield := 0.0
var max_shield := 0.0
var hull := 900.0
var max_hull := 900.0
var damage := 14.0
var mult := 1.0
var hostile := true
var dead := false
var velocity := Vector3.ZERO
var signal_rec := {}           # the signal it's met at (done when it dies)
var lair := Vector3.ZERO       # (global, kept up with the floating origin by Cosmos)
var color := Color(0.45, 1.0, 0.55)
var built := false
var _spheres: Array = []       # [local centre, radius] along its body (hits)
var _mat: ShaderMaterial
var _task := -1
var _out := {}
var _rng := RandomNumberGenerator.new()
var _since_hit := 99.0
var _next := 2.0               # (the next attack)
var _charge := 0.0
var _pattern := ""
var _spiral := 0.0
var _ram_cd := 0.0
var _swim := 0.0
var _flash := 0.0


func setup(k: String, c: Node, seed: int, sig: Dictionary) -> void:
	kind = k
	cosmos = c
	signal_rec = sig
	_rng.seed = seed
	var info: Dictionary = EnemyTypes.MONSTERS.get(k, {})
	label = str(info.get("name", k.capitalize()))
	length = float(info.get("length", 300.0))
	mult = float(SignalSites.level_info(sig).get("mult", 1.0)) if not sig.is_empty() else 1.0
	max_hull = float(info.get("hull", 900.0)) * mult
	max_shield = float(info.get("shields", 0.0)) * mult
	damage = float(info.get("damage", 14.0)) * mult
	color = info.get("color", color)
	hull = max_hull
	shield = max_shield
	reach = length * 0.3
	name = label.replace(" ", "_")
	add_to_group("cam_solid")
	set_meta("cam_reach", length)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("glow_color", color)
	_mat.set_shader_parameter("speed", 0.9 if length > 400 else 1.1)
	start(k)


func poll() -> void:
	if built:
		return
	if _out.is_empty():
		_out = _made_of(kind)
	if _out.is_empty():
		if _task >= 0:
			if not Jobs.done(_task):
				return
			Jobs.wait(_task)
			_task = -1
			_out = _made_of(kind)
		else:
			var ps := ModelParts.loaded(model_path(kind))
			if ps == null:
				return
			var k := kind
			var parts := ModelParts.parts(ps)
			if ModelParts.kept(parts):
				_task = Jobs.add(func(): _merged(k, parts), false, "monster")
				return
			_merged(k, parts)   # (a model imported without its parts' data: read here, once - the renderer asked)
			_out = _made_of(kind)
		if _out.is_empty():
			return
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = _out["mesh"]
	mi.material_override = _mat
	mi.extra_cull_margin = length * 0.15   # (it sways out of its bounds)
	add_child(mi)
	LodDriver.bind(mi)   # (its levels' slide measured from its box)
	_spheres = _out["spheres"]
	_out = {}
	built = true


func _exit_tree() -> void:
	if _task >= 0:
		Jobs.wait(_task)
		_task = -1


func up() -> Vector3:
	return global_basis.y


## A bolt's segment a -> a + dir * L: does it meet the body? (CosmosBolt)
func bolt_hit(a: Vector3, dir: Vector3, L: float) -> bool:
	if global_position.distance_to(a) > length + L:
		return false
	for s in _spheres:
		var c: Vector3 = to_global(s[0])
		var t := clampf((c - a).dot(dir), 0.0, L)
		if (a + dir * t).distance_to(c) < float(s[1]):
			return true
	return false


## How far `p` is inside its body (radius r) - for ramming, and the camera.
func overlap(p: Vector3, r: float) -> float:
	var best := 0.0
	for s in _spheres:
		var d := to_global(s[0]).distance_to(p)
		best = maxf(best, float(s[1]) + r - d)
	return best


func hurt(dmg: float, _from: Variant = null) -> void:
	if dead:
		return
	_since_hit = 0.0
	_flash = 0.4
	var sd := minf(shield, dmg)
	shield -= sd
	hull -= dmg - sd
	if hull <= 0.0:
		dead = true
		if cosmos:
			cosmos.monster_died(self)
		CosmosBoom.at(cosmos, global_position, length * 0.3)
		queue_free()


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if dead or cosmos == null:
		return
	poll()
	_since_hit += delta
	_flash = maxf(0.0, _flash - delta)
	if _since_hit > 3.0 and max_shield > 0.0:
		shield = minf(max_shield, shield + 40.0 * mult * delta)
	var ship: Node3D = cosmos.ship
	var to: Vector3 = ship.global_position - global_position if ship else Vector3.ZERO
	var d := to.length()
	var angry: bool = ship != null and cosmos.walker == null and ship.state == "fly" and not cosmos.docked and d < SIGHT
	var want: Vector3
	var spd: float
	if angry:
		# Keep 0.6-1.2 of its length away, circling; now and then a lunge.
		var keep := length * (0.9 if _pattern == "" else 1.3)
		var side := to.cross(Vector3.UP).normalized()
		want = (to / d * clampf((d - keep) / 300.0, -1.0, 1.0) + side * 0.5).normalized()
		spd = clampf(absf(d - keep) * 0.5, 40.0, 220.0)
		_attack(delta, to, d)
	else:
		# Swimming round its lair.
		_swim += delta * 0.05
		var round := lair + Vector3(cos(_swim), sin(_swim * 0.7) * 0.2, sin(_swim)) * length * 2.0
		want = (round - global_position).normalized()
		spd = 50.0
		_charge = maxf(0.0, _charge - delta)
	var f := -global_basis.z
	var ang := f.angle_to(want)
	if ang > 0.001:
		var axis := f.cross(want)
		if axis.length() < 0.001:
			axis = global_basis.y
		global_basis = (Basis(axis.normalized(), minf(ang, 0.5 * delta)) * global_basis).orthonormalized()
	velocity = velocity.move_toward(-global_basis.z * spd, 60.0 * delta)
	global_position += velocity * delta
	# Ramming: your ship in its body takes it, and is thrown off.
	_ram_cd -= delta
	if ship and built and ship.state == "fly" and _ram_cd <= 0.0:
		var o := overlap(ship.global_position, CosmosShip.HULL_R)
		if o > 0.0:
			_ram_cd = 1.0
			ship.hurt(damage * 3.0, global_position)
			ship.velocity += (ship.global_position - global_position).normalized() * 120.0
	_mat.set_shader_parameter("charge", _charge / CHARGE)
	_mat.set_shader_parameter("flash", _flash)
	_mat.set_shader_parameter("wave", 1.0 + (0.6 if angry else 0.0))


## The attacks: a pattern chosen, its charge (the glow gathering), then its orbs.
func _attack(delta: float, to: Vector3, d: float) -> void:
	if _pattern == "spiral":
		_spiral += delta
		var k := int(_spiral / 0.08)
		if k > int((_spiral - delta) / 0.08):
			var aim := _aim()
			var b := Basis.looking_at(aim, Vector3.UP)
			var a := _spiral * 7.0
			_orb(b * Vector3(cos(a) * 0.35, sin(a) * 0.35, -1.0).normalized())
		if _spiral > 2.2:
			_pattern = ""
			_next = PAUSE
		return
	if _charge > 0.0:
		_charge += delta
		if _charge >= CHARGE:
			_charge = 0.0
			_fire(_pattern, _aim())
		return
	_next -= delta
	if _next <= 0.0 and d < SIGHT * 0.8:
		_pattern = ["ring", "fan", "spiral", "bloom"][_rng.randi() % 4]
		_charge = 0.001


func _fire(p: String, aim: Vector3) -> void:
	var b := Basis.looking_at(aim, Vector3.UP)
	match p:
		"ring":   # (round the aim, a gap in the middle: stay put or slip through)
			for i in 18:
				var a := TAU * i / 18.0
				_orb(b * Vector3(cos(a) * 0.16, sin(a) * 0.16, -1.0).normalized())
		"fan":
			for i in 9:
				_orb(b * Vector3((i - 4) * 0.07, _rng.randf_range(-0.02, 0.02), -1.0).normalized())
		"bloom":
			for i in 40:
				var y := 1.0 - 2.0 * (i + 0.5) / 40.0
				var r := sqrt(1.0 - y * y)
				var a := i * 2.39996
				_orb(Vector3(cos(a) * r, y, sin(a) * r))
		"spiral":
			_spiral = 0.0
			return
	_pattern = ""
	_next = PAUSE * _rng.randf_range(0.8, 1.3)


## Its maw: where the orbs come from.
func _muzzle() -> Vector3:
	return global_position - global_basis.z * length * 0.45


## From its maw to your ship.
func _aim() -> Vector3:
	return (cosmos.ship.global_position - _muzzle()).normalized()


func _orb(dir: Vector3) -> void:
	var from := _muzzle()
	CosmosBolt.fire(cosmos, from, dir, "enemy", damage, true, ORB_SPEED, color)


# --- Its model (loaded on a worker, merged there) ------------------------------------------------------------------
# Each part an ECurve solid of the model's own curves (edited in Morpheas: a tube's section swept along its path, a
# fin's outline extruded); finish() below gives each its taper (the radii along its path), its colour and its sway -
# kept in the model, and made again by ECurves after each edit. The game merges the parts into one mesh (one draw).

const MODELS := "res://art/models/monsters/%s.glb"
const FMT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
static var _made := {}        # kind -> {mesh, spheres}: merged once, shared by every one of its kind
static var _lock := Mutex.new()


static func model_path(k: String) -> String:
	return MODELS % k


## (Live reload: model `path` saved in Morpheas) Its kind merged again for the next one made.
static func forget(path: String) -> void:
	if not path.begins_with(MODELS.get_base_dir()):
		return
	_lock.lock()
	_made.erase(path.get_file().get_basename())
	_lock.unlock()


## Its model loaded on a worker now (a lair met: the file read while its creature comes out).
static func start(k: String) -> void:
	ModelParts.request(model_path(k))


static func _made_of(k: String) -> Dictionary:
	_lock.lock()
	var d: Dictionary = _made.get(k, {})
	_lock.unlock()
	return d


## (Any thread, once a kind) Its model's parts merged into one mesh, its hit spheres.
static func _merged(k: String, parts: Array) -> void:
	var out := merge(parts)
	_lock.lock()
	_made[k] = out
	_lock.unlock()


## A model's parts (ModelParts.parts) as one mesh - their colours and sway (CUSTOM0) kept - with its levels of detail,
## and the spheres bolts hit: {mesh, spheres: [[centre, radius]...]} - round every so many rings of each part that
## takes hits (its finish's "hit").
static func merge(parts: Array) -> Dictionary:
	var arr := ModelParts.merged(parts, true)
	var spheres := []
	for p: Array in parts:
		var args := ModelParts.finish_args(p[3])
		var every := int(args.get("hit", 0))
		if every <= 0:
			continue
		var rings := _rings(ECurveKit.arrays_of(p[2]))
		for j in rings.size():
			var r: float = rings[j][1]
			if j % every == 0 and r > 4.0:
				spheres.append([(p[1] as Transform3D) * (rings[j][0] as Vector3), r * 1.1])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, FMT)
	LodKit.later(m, [arr], FMT, true)   # (its levels of detail, morphing - LodKit, LodMorph)
	return {"mesh": m, "spheres": spheres}


## A tube's rings (its sheet's rows - v = k / (rows - 1), u along the ring: 0..1): [[centre, radius]...] from its root
## to its tip. Its flat ends are left out: their UVs are their points laid flat (not a row's v); the importer may have
## put them anywhere among the rest.
static func _rings(a: Array) -> Array:
	if a.is_empty() or not a[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
		return []
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var UV: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var nv := V.size()
	if UV.size() != nv:
		return []
	# (a row's v is shared by its ring's points: the smallest such above 0 is one row's step)
	var seen := {}
	for i in nv:
		if UV[i].x >= 0.0 and UV[i].x <= 1.0 and UV[i].y > 1e-6 and UV[i].y <= 1.0:
			var key := snappedf(UV[i].y, 1e-5)
			seen[key] = int(seen.get(key, 0)) + 1
	var step := 2.0
	for y: float in seen:
		if int(seen[y]) >= 3 and y < step:
			step = y
	if step > 1.0:
		return []
	var nr := roundi(1.0 / step) + 1
	var row := PackedInt32Array()
	row.resize(nv)
	row.fill(-1)
	var sum := PackedVector3Array()
	sum.resize(nr)
	var cnt := PackedInt32Array()
	cnt.resize(nr)
	for i in nv:
		var f := UV[i].y * (nr - 1)
		if UV[i].x < 0.0 or UV[i].x > 1.0 or f < -0.02 or f > nr - 0.98 or absf(f - roundf(f)) > 0.02:
			continue   # (an end's point)
		row[i] = clampi(roundi(f), 0, nr - 1)
		sum[row[i]] += V[i]
		cnt[row[i]] += 1
	for j in nr:
		sum[j] = sum[j] / maxf(1, cnt[j])
	var rad := PackedFloat32Array()
	rad.resize(nr)
	for i in nv:
		if row[i] >= 0:
			rad[row[i]] = maxf(rad[row[i]], V[i].distance_to(sum[row[i]]))   # (an ellipse: its widest - its radius as made)
	var out := []
	for j in nr:
		if cnt[j] > 0:
			out.append([sum[j], rad[j]])
	return out


## (ECurveKit's finishing step, every part's mesh - in the game, in Morpheas, after each edit in ECurves) A tube's rings
## tapered to its radii (each ring by how far along its path it is - its sheet's rows), its normals round again (the
## sweep creases a few-sided section), a fin's sway by how far out it is; the colour (a: 1 - metallic) and the sway
## (CUSTOM0: phase along the limb, amplitude, glow, group) monster.gdshader reads.
static func finish(m: ArrayMesh, a: Dictionary) -> ArrayMesh:
	var arr := ECurveKit.arrays_of(m)   # (the builder's own data - never surface_get_arrays: on a worker it waits on the renderer)
	var V: PackedVector3Array = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()   # (copies: the builder's data untouched)
	var N: PackedVector3Array = (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var UV: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var nv := V.size()
	var t := PackedFloat32Array()
	t.resize(nv)
	if str(a.get("kind", "tube")) == "fin":
		var root: Vector3 = a["root"]
		var dir: Vector3 = (a["along"] as Vector3).normalized()
		var tip: Vector3 = a["tip"]
		var reach := maxf(((tip - root) - dir * (tip - root).dot(dir)).length(), 1e-4)
		for i in nv:
			var d := V[i] - root
			t[i] = clampf((d - dir * d.dot(dir)).length() / reach, 0.0, 1.0)
	else:
		# (an open path's two flat ends come last - each a run of vertices sharing its normal; the rest is the sheet)
		var ends := [nv, nv]
		if not bool(a.get("closed", false)):
			var e := nv - 1
			while e > 0 and N[e - 1] == N[nv - 1]:
				e -= 1
			var s := e - 1
			while s > 0 and N[s - 1] == N[e - 1]:
				s -= 1
			ends = [s, e]
		# its rings (the sheet's rows - by their v, k / rows): their middles (each point once: not the seam's or a
		# crease's copies - the same u again)
		var miny := 2.0
		for i in ends[0]:
			if UV[i].y > 1e-6 and UV[i].y < miny:
				miny = UV[i].y
		var nr := roundi(1.0 / miny) + 1 if miny <= 1.0 else 1
		var sum := PackedVector3Array()
		sum.resize(nr)
		var cnt := PackedInt32Array()
		cnt.resize(nr)
		var last_u := PackedFloat32Array()
		last_u.resize(nr)
		last_u.fill(-1.0)
		var row := PackedInt32Array()
		row.resize(nv)
		for i in ends[0]:
			var j := clampi(roundi(UV[i].y * (nr - 1)), 0, nr - 1)
			row[i] = j
			var u := UV[i].x
			if u < 0.99999 and u != last_u[j]:
				sum[j] += V[i]
				cnt[j] += 1
			last_u[j] = u
		for i in range(ends[0], nv):
			row[i] = 0 if i < ends[1] else nr - 1
		# each ring's taper (its radii as made - the finish's args -, by how far along it is)
		var radii: Array = a.get("r", [1.0])
		var ref := maxf(float(a.get("ref", 1.0)), 1e-5)
		var scl := PackedFloat32Array()
		scl.resize(nr)
		var rt := PackedFloat32Array()
		rt.resize(nr)
		for j in nr:
			var tt := float(j) / maxf(nr - 1, 1)
			rt[j] = tt
			var f := tt * (radii.size() - 1)
			var k := mini(int(f), maxi(radii.size() - 2, 0))
			scl[j] = lerpf(float(radii[k]), float(radii[mini(k + 1, radii.size() - 1)]), f - k) / ref
			sum[j] = sum[j] / maxf(1, cnt[j])
		if bool(a.get("closed", false)) and nr > 2:
			# (a loop: its last ring is its first again - welded to it exactly)
			var first := {}
			for i in ends[0]:
				if row[i] == 0:
					first[UV[i].x] = i
			for i in ends[0]:
				if row[i] == nr - 1 and first.has(UV[i].x):
					V[i] = V[first[UV[i].x]]
			sum[nr - 1] = sum[0]
		# (an end ring much smaller than the one before it - a point: its normals mostly along the tube, rounding it)
		var tip_ax := [Vector3.ZERO, Vector3.ZERO]
		if not bool(a.get("closed", false)) and nr >= 2:
			if scl[0] < scl[1] * 0.35:
				tip_ax[0] = (sum[0] - sum[1]).normalized()
			if scl[nr - 1] < scl[nr - 2] * 0.35:
				tip_ax[1] = (sum[nr - 1] - sum[nr - 2]).normalized()
		for i in nv:
			var j := row[i]
			t[i] = rt[j]
			var mid := sum[j]
			var d := (V[i] - mid) * scl[j]
			V[i] = mid + d
			if i < ends[0] and d.length_squared() > 1e-12:
				var ax: Vector3 = tip_ax[0] if j == 0 else (tip_ax[1] if j == nr - 1 else Vector3.ZERO)
				N[i] = (d.normalized() * 0.3 + ax).normalized() if ax != Vector3.ZERO else d.normalized()
	var col: Color = a.get("col", Color.WHITE)
	var sw: Array = a.get("sway", [0, 0.0, 0.0, 0.0, 0.0])
	var g := float(a.get("glow", 0.0))
	var cols := PackedColorArray()
	cols.resize(nv)
	cols.fill(col)
	var cus := PackedFloat32Array()
	cus.resize(nv * 4)
	var ph0 := float(sw[1])
	var phk := float(sw[2])
	var a0 := float(sw[3])
	var a1 := float(sw[4])
	var grp := float(sw[0])
	for i in nv:
		cus[i * 4] = ph0 + phk * t[i]
		cus[i * 4 + 1] = a0 if a0 == a1 else lerpf(a0, a1, pow(t[i], 1.4))
		cus[i * 4 + 2] = g
		cus[i * 4 + 3] = grp
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = V
	out[Mesh.ARRAY_NORMAL] = N
	out[Mesh.ARRAY_TEX_UV] = UV
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_CUSTOM0] = cus
	out[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	return ECurveKit.of_arrays(out, FMT)   # (its data kept on it: the merge reads it back on its worker)
