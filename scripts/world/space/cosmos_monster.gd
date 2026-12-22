class_name CosmosMonster
extends Node3D
## A space monster (the 3D game): the 2D game's unique creatures
## (EnemyTypes.MONSTERS) in 3D, met at the system's monster signals - "Unknown
## bio-signature" - Void Leviathan, Cetus, Charybdis, Skylla, the Hydra,
## Cerberus, the Chimera, Echidna, the Minotaur. Each is built from a kit of
## procedural parts (Body: tubes lofted along curves - bodies, necks,
## tentacles, legs, tails - heads with jaws, eyes, horns, crowns, fins, teeth,
## armour bands) on a worker, as ONE mesh, and moves in its shader
## (monster.gdshader): every vertex carries how it sways - its phase along
## its limb, how far, which way (swimming waves, writhing tentacles, beating
## fins, striding legs, a turning vortex) - so a 400 m creature is one draw.
## Head toward -z. Its length is the 2D game's (px) in metres.
##
## It swims about its lair; within SIGHT of you it comes for you, keeping
## its distance, and attacks in patterns of slow glowing orbs (rings round
## its aim with a gap in the middle, fans, a spiral, a bloom) - each
## telegraphed by its glow gathering (CHARGE) - and rams you if you come too
## close. Shields soak hits and come back; at no hull it dies: a bounty, the
## signal done. Hit anywhere along its body (spheres along its spine).

const SIGHT := 3500.0
const CLIPS := preload("res://scripts/world/life/creature_clips.gd")   # (the clips saved in the Animation editor: sweep and pace)
const CHARGE := 0.9
const PAUSE := 1.8
const ORB_SPEED := 260.0
const SHADER := preload("res://shaders/world/monster.gdshader")
## The ECurve cages (track D6, on since S4: creature_ec.gd).
const CEC := preload("res://scripts/world/life/creature_ec.gd")
const KINDS := ["void_leviathan", "cetus", "charybdis", "skylla", "hydra", "cerberus", "chimera", "echidna", "minotaur"]

## What a monster is like (AssetProps: sliders in Morpheas; the defaults are the kind as the game makes it). The
## whole beast's here; each part's own in PARTS (Body.kv reads them).
const PROPS := [
	["Whole beast", [
		["beast_length", 1.0, 0.3, 3.0, "The beast's length (x its kind's own): all of it grown or shrunk."],
		["bulk", 1.0, 0.4, 2.5, "How thick every body, limb and head is (x their own)."],
		["smoothness", 3, 1, 6, "How finely the lofted tubes curve between their points (cuts a span)."],
		["stretch", 1.0, 0.5, 2.0, "Drawn out from head to tail (over 1) or squashed (under 1)."],
	]],
	["Skin", [
		["skin_hue", 0.0, -0.5, 0.5, "The skin's colours turned round the colour wheel."],
		["skin_saturation", 1.0, 0.0, 2.0, "How rich the skin's colours are (x their own)."],
		["skin_value", 1.0, 0.3, 2.0, "How light the skin is (x its own)."],
		["accent_hue", 0.0, -0.5, 0.5, "The glow's colour - eyes, veins, the vortex - turned round the colour wheel."],
	]],
	["Pose", [
		["arch", 0.0, -0.3, 0.3, "The whole beast bowed up (over 0) or down in its middle, as much of its length."],
		["coil", 0.0, -0.3, 0.3, "The whole beast curved to one side, as much of its length."],
	]],
]

## Its parts (AssetParts): the body, the head, the jaw (and its teeth), the eyes, the fins (and the limbs and
## tentacles of the kinds that have them), the tail (its flukes).
const PARTS := [
	["body", "Body", "Monster bodies", [
		["Loft", [
			["body_girth", 1.0, 0.4, 2.5, "How thick the body is (x its own)."],
			["body_flat", 1.0, 0.4, 1.6, "The body flattened (under 1) or deepened (over 1) top to bottom."],
			["body_sides", 0, -6, 12, "Sides round the body's tube, more or fewer than its own."],
			["body_detail", 1.0, 0.5, 2.0, "Points along the body's spine (x its own)."],
			["body_taper", 1.0, 0.2, 2.0, "The body narrower (under 1) or fuller (over 1) towards its tail."],
			["body_swell", 0.0, -0.5, 1.0, "The body swollen (over 0) or pinched in its middle."],
			["body_ribs", 0.0, 0.0, 0.4, "Ribbed: the body's girth rising and falling along it."],
		]],
		["Underside and back", [
			["body_belly", 0.0, 0.0, 1.0, "How far the belly sags below the body's round."],
			["body_ridge", 0.0, 0.0, 1.0, "How sharp a ridge runs along the body's back."],
			["body_knobs", 0, 0, 16, "Knobs along the body's back."],
			["body_veins", 0, 0, 4, "Glowing veins along the body's back."],
		]],
		["Armour bands", [
			["band_spacing", 0, -1, 6, "The armour bands further apart (over 0) or closer (spine points between them)."],
			["band_width", 1.0, 0.3, 3.0, "How wide each armour band is (x its own)."],
			["band_height", 1.0, 0.0, 4.0, "How far the bands stand off the body (x their own)."],
			["band_shade", 0.0, -0.8, 0.8, "The bands lighter (over 0) or darker (under 0)."],
		]],
	]],
	["head", "Head", "Monster heads", [
		["Skull", [
			["skull_girth", 1.0, 0.4, 2.5, "How thick the skull is (x its own)."],
			["skull_flat", 1.0, 0.4, 1.8, "The skull flattened (under 1) or deepened (over 1)."],
			["skull_sides", 0, -4, 12, "Sides round the skull's tube, more or fewer than its own."],
			["snout_length", 1.0, 0.4, 2.5, "How long the snout reaches (x its own) - the jaw with it."],
			["skull_bulb", 1.0, 0.4, 2.5, "How full the back of the skull is (x its own)."],
			["skull_taper", 1.0, 0.2, 3.0, "How thick the snout's tip is (x its own)."],
			["head_drop", 0.0, -0.6, 0.6, "The snout's tip turned down (over 0) or up."],
			["skull_shade", 0.0, -0.8, 0.8, "The skull lighter (over 0) or darker (under 0) than the body."],
		]],
		["Features", [
			["brow", 0.0, 0.0, 1.5, "A heavy brow over the eyes (its size)."],
			["cheeks", 0.0, 0.0, 1.5, "Cheeks swelling either side (their size)."],
			["nostrils", 0.0, 0.0, 1.5, "Nostrils at the snout's tip (their size)."],
			["head_crest", 0, 0, 8, "Spikes along the top of the skull."],
			["frills", 0, 0, 12, "Spikes round the back of the head, a frill."],
			["horns_extra", 0, 0, 6, "Horns curving back from the head, more than its own."],
			["tusks", 0, 0, 2, "Pairs of tusks out of the upper jaw."],
		]],
	]],
	["jaw", "Jaw", "Monster jaws", [
		["Jaw", [
			["jaw_length", 1.0, 0.4, 2.0, "How far forward the lower jaw reaches (x its own)."],
			["jaw_gape", 0.0, -0.5, 2.0, "The jaw hanging open (over 0) or clamped shut."],
			["jaw_girth", 1.0, 0.4, 2.5, "How thick the lower jaw is (x its own)."],
			["jaw_flat", 1.0, 0.4, 2.0, "The jaw flattened (under 1) or deepened (over 1)."],
			["jaw_sides", 0, -4, 8, "Sides round the jaw's tube, more or fewer than its own."],
			["jaw_back", 0.0, -0.3, 0.5, "The jaw's hinge further back (over 0) or forward."],
			["chin", 0.0, 0.0, 1.5, "A chin at the jaw's tip (its size)."],
		]],
		["Teeth", [
			["teeth", 4, 0, 12, "Teeth down each side of the upper jaw."],
			["tooth_length", 1.0, 0.2, 3.0, "How long the teeth are (x their own)."],
			["tooth_width", 1.0, 0.3, 3.0, "How thick the teeth are (x their own)."],
			["tooth_spread", 1.0, 0.3, 2.0, "How far apart the two rows of teeth are (x their own)."],
			["tooth_spacing", 1.0, 0.5, 2.0, "How far apart the teeth along a row are (x their own)."],
			["lower_teeth", 0, 0, 10, "Teeth pointing up from each side of the lower jaw."],
			["fangs", 0.0, 0.0, 1.5, "Two great fangs at the front (their size)."],
			["tooth_shade", 0.0, -0.8, 0.5, "The teeth whiter (over 0) or stained darker (under 0)."],
		]],
	]],
	["eyes", "Eyes", "Monster eyes", [
		["Eyes", [
			["eye_size", 1.0, 0.3, 3.0, "How big the eyes are (x their own)."],
			["eye_apart", 1.0, 0.3, 2.5, "How far apart the eyes are (x their own)."],
			["eye_height", 0.0, -2.0, 3.0, "The eyes higher (over 0) or lower on the head (eye sizes)."],
			["eye_forward", 0.0, -3.0, 3.0, "The eyes further forward (over 0) or back (eye sizes)."],
			["eye_bulge", 0.0, 0.0, 2.0, "The eyes standing out from the head (eye sizes)."],
			["eye_rows", 0, ["its own pair", "two pairs", "three pairs"], "How many pairs of eyes it has."],
			["eye_length", 1.0, 0.4, 2.5, "The eyes drawn out along their axis (over 1) or flattened."],
			["eye_tilt", 0.0, -90.0, 90.0, "The eyes turned up or down about their axis (degrees)."],
			["eye_detail", 0, -2, 10, "Sides round each eye, more or fewer than its own."],
			["eye_shade", 0.0, -0.8, 0.5, "The eyes paler (over 0) or deeper (under 0) in colour."],
		]],
		["Surrounds", [
			["eye_lids", 0.0, 0.0, 1.5, "Heavy lids over the eyes (their size)."],
			["pupils", 0.0, 0.0, 1.0, "Dark pupils in the eyes (their size)."],
			["eye_rings", 0.0, 0.0, 1.0, "Rings round the eyes (their thickness)."],
			["eye_sockets", 0.0, 0.0, 1.0, "Dark sockets behind the eyes (their size)."],
			["eye_stalks", 0.0, 0.0, 3.0, "The eyes raised on stalks (their length, in eye sizes)."],
		]],
	]],
	["fins", "Fins and limbs", "Monster fins", [
		["Blades", [
			["fin_reach", 1.0, 0.3, 3.0, "How far the fins reach from their roots (x their own)."],
			["fin_sweep", 0.0, -1.0, 2.0, "The fins' tips swept back (over 0) or forward."],
			["fin_root", 1.0, 0.3, 3.0, "How long the fins' roots are (x their own)."],
			["fin_thickness", 1.0, 0.2, 5.0, "How thick the fins' blades are (x their own)."],
			["fin_tilt", 0.0, -60.0, 60.0, "The fins leaning about their roots (degrees)."],
			["fin_shape", 0, ["its own blade", "broad", "hooked"], "The fins' outline."],
			["fin_shade", 0.0, -0.8, 0.8, "The fins lighter (over 0) or darker (under 0)."],
			["fin_rays", 0, 0, 8, "Spines along each fin's leading edge."],
		]],
		["Row", [
			["fin_spacing", 0, -1, 6, "The fins further apart along the back (over 0) or closer."],
			["fin_first", 0, -2, 8, "The first fin further back (over 0) or forward (spine points)."],
			["fin_last", 0, -8, 3, "The last fin further back (over 0) or forward (spine points)."],
			["fin_rows", 0, ["its own row", "paired", "three rows"], "The fins down the back: one row, a pair either side, or both."],
			["fin_lift", 0.0, -0.6, 0.6, "The fins' roots higher (over 0) or lower on the back (body sizes)."],
			["fin_stagger", 0.0, 0.0, 1.0, "Every other fin taller (how much)."],
			["fin_taper", 1.0, 0.0, 2.0, "The fins shorter (under 1) or taller (over 1) towards the tail."],
			["side_fins", 0, 0, 4, "Pairs of fins out of the body's flanks."],
		]],
	]],
	["tail", "Tail", "Monster tails", [
		["Flukes", [
			["fluke_reach", 1.0, 0.3, 3.0, "How far the flukes reach from the tail (x their own)."],
			["fluke_sweep", 0.0, -1.0, 2.0, "The flukes' tips swept back (over 0) or forward."],
			["fluke_root", 1.0, 0.3, 3.0, "How long the flukes' roots are (x their own)."],
			["fluke_thickness", 1.0, 0.2, 5.0, "How thick the flukes are (x their own)."],
			["fluke_tilt", 0.0, -60.0, 60.0, "The flukes turned about their roots (degrees)."],
			["fluke_shape", 0, ["its own blade", "broad", "hooked"], "The flukes' outline."],
			["fluke_shade", 0.0, -0.8, 0.8, "The flukes lighter (over 0) or darker (under 0)."],
			["fluke_rays", 0, 0, 8, "Spines along each fluke's leading edge."],
			["fluke_droop", 0.0, -1.0, 1.0, "The flukes' tips drooping (over 0) or raised."],
			["fluke_split", 0.0, 0.0, 3.0, "The two flukes' roots apart (how far)."],
			["fluke_offset", 0.0, -1.0, 1.0, "The flukes further back (over 0) or forward along the tail."],
		]],
		["Tip", [
			["tail_stalk", 0.0, 0.0, 1.0, "A narrow stalk drawing the tail out behind (its length)."],
			["tail_club", 0.0, 0.0, 1.5, "A club at the tail's end (its size)."],
			["tail_spikes", 0, 0, 8, "Spikes round the tail's end."],
			["tail_fin", 0.0, 0.0, 1.5, "An upright fin at the tail's end (its size)."],
		]],
	]],
]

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
	_mat.set_shader_parameter("scale", 400.0 / maxf(length, 1.0))   # (its skin's detail sized to it)
	var s := seed
	var col := color
	_task = Jobs.add(func(): _out = Body.make(k, length, col, s), false, "monster")


func poll() -> void:
	if built or _task < 0 or not Jobs.done(_task):
		return
	Jobs.wait(_task)
	_task = -1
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


## (CosmosWarm) A scrap of a monster - a limb, an eye, a fin - with a mesh's own channels, drawn once at the title.
static func warm_mesh() -> ArrayMesh:
	var b := Body.new()
	b.tube([Vector3(0, 0, -0.3), Vector3(0, 0, 0.3)], [0.15, 0.1], 6, Color.GRAY)
	b.eyes(Vector3(0, 0.1, -0.2), Vector3(0.1, 0, 0), 0.05, Color.GREEN)
	b._blade(Vector3(0, 0.1, 0), Vector3(0, 0, 0.2), Vector3(0, 0.4, 0.2), 0.01, Color.GRAY)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.verts
	arr[Mesh.ARRAY_NORMAL] = b.norms
	arr[Mesh.ARRAY_COLOR] = b.cols
	arr[Mesh.ARRAY_TEX_UV] = b.uvs
	var u2 := PackedVector2Array()   # (as the made ones': how near a join - SkinBlend.grown)
	u2.resize(b.verts.size())
	arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_CUSTOM0] = b.custom
	arr[Mesh.ARRAY_INDEX] = b.idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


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
		var o := overlap(ship.global_position, float(ship.call("hull_r")))
		if o > 0.0:
			_ram_cd = 1.0
			ship.hurt(damage * 3.0, global_position)
			ship.velocity += (ship.global_position - global_position).normalized() * 120.0
	_mat.set_shader_parameter("charge", _charge / CHARGE)
	_mat.set_shader_parameter("flash", _flash)
	var clip := CLIPS.motion("monster_" + kind)   # (the clips saved in the Animation editor: its sway's sweep and pace)
	_mat.set_shader_parameter("wave", (1.0 + (0.6 if angry else 0.0)) * float(clip["amp"]))
	_mat.set_shader_parameter("speed", (0.9 if length > 400 else 1.1) * float(clip["speed"]))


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


# --- The body kit (on a worker) ------------------------------------------------------------

class Body:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()      # albedo, a = 1 - metallic (gold: 0)
	var custom := PackedFloat32Array()  # phase, amplitude, glow, group + 8 x what it's made of
	var uvs := PackedVector2Array()     # along its limb (in rounds of its girth), round it (0..1)
	var idx := PackedInt32Array()
	## What's made next is made of (monster.gdshader): hide, scales, an eye, bone, a fin's membrane, a glowing
	## organ, hair, soft skin, armour plate, wet flesh.
	enum {HIDE, SCALE, EYE, BONE, FIN, GLOW, HAIR, SOFT, PLATE, WET}
	var mat := HIDE
	var lights := 0.0                  # (the lights along the flanks of the skin made next: 0 none)
	var L2 := 0.0                      # (the beast's length: each creature notes its own)
	var _cuts := 0                     # (a tube's spans cut in this many - 0: three, the kit's own)
	var spheres: Array = []
	var rng := RandomNumberGenerator.new()
	# The sway of what's added next: [group, phase at its root, phase along it, amplitude at root, at tip]
	var sway := [0, 0.0, 0.0, 0.0, 0.0]
	var glow := 0.0
	# (Morpheas: its properties - PROPS, PARTS; none: the kind as the game makes it - its length, and its parts:
	# the entity each vertex is part of ("<kind>#<name>": tags into ids) and where they meet - joints)
	var props := {}
	var L := 0.0
	var accent := Color.WHITE
	var split := false
	var part := "body"
	var ids: Array = []
	var tags := PackedInt32Array()
	var joints: Array = []
	var tk := {}               # (the part being lofted's own: girth, flat, sides, belly, ridge - {} none)
	var _ix := {}
	var _spine: Array = []     # (the body's spine and radii - what its extras go along - and its skin)
	var _rr: Array = []
	var _skin := Color.GRAY
	var _tail_end := Vector3.ZERO
	var _heads := 0
	var _fins := 0
	var _posed := false
	var _tint := false

	static func make(kind: String, L: float, accent: Color, seed: int) -> Dictionary:
		var b := Body.new()
		b.rng.seed = seed
		b.call("_" + kind, L, accent)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.verts
		arr[Mesh.ARRAY_NORMAL] = b.norms
		arr[Mesh.ARRAY_COLOR] = b.cols
		arr[Mesh.ARRAY_TEX_UV] = b.uvs
		arr[Mesh.ARRAY_CUSTOM0] = b.custom
		arr[Mesh.ARRAY_INDEX] = b.idx
		# (as ECurve cages: a smooth object a tube, the fins and plates flat)
		arr = b.ec_cages(arr, kind)["arrays"]
		preload("res://scripts/world/looks/skin_blend.gd").grown(arr, 0.45, 70, L * 0.03, true, _bare(arr), 1)   # (its necks, legs and heads grown out of its body, finer and tinted there)
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		LodKit.later(m, [arr], Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, true)   # (its levels of detail, morphing - LodKit, LodMorph)
		return {"mesh": m, "spheres": b.spheres}

	## Its points that aren't skin (belts, plates, hair, horns, fins, eyes): they lie on it, not grown into it.
	static func _bare(arr: Array) -> PackedByteArray:
		var w: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		var out := PackedByteArray()
		out.resize(w.size() / 4)
		for i in out.size():
			out[i] = 0 if int(w[i * 4 + 3] + 0.5) / 8 in [HIDE, SCALE, SOFT, WET] else 1
		return out

	## Its necks, legs and heads grown out of its body (SkinBlend) - no crease where they meet.
	static func _melt(arr: Array, length: float) -> void:
		var bl: Array = preload("res://scripts/world/looks/skin_blend.gd").mesh(arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], arr[Mesh.ARRAY_INDEX], 0.45, 70, length * 0.03, arr[Mesh.ARRAY_COLOR], _bare(arr))
		arr[Mesh.ARRAY_VERTEX] = bl[0]
		arr[Mesh.ARRAY_NORMAL] = bl[1]
		arr[Mesh.ARRAY_COLOR] = bl[2]

	## (Morpheas) Kind `kind` built with properties `vals` (AssetProps.values), in its parts: the body's arrays as
	## {part id: arrays} and its joints - each entity its own part.
	func build_parts(kind: String, length: float, col: Color, vals: Dictionary) -> void:
		props = vals
		L = length
		accent = col
		split = true
		_posed = kv("arch", 0.0) != 0.0 or kv("coil", 0.0) != 0.0 or kv("stretch", 1.0) != 1.0
		_tint = kv("skin_hue", 0.0) != 0.0 or kv("skin_saturation", 1.0) != 1.0 or kv("skin_value", 1.0) != 1.0
		call("_" + kind, length, col)
		_extras()
		if _heads <= 1:   # (one head: its parts plain - "head", "jaw", "eyes#L")
			for i in ids.size():
				ids[i] = _plain(str(ids[i]))
			for j: Array in joints:
				j[0] = _plain(str(j[0]))
				j[1] = _plain(str(j[1]))

	static func _plain(id: String) -> String:
		for k in ["head", "jaw", "eyes"]:
			if id == k + "#1":
				return k
			if id.begins_with(k + "#1"):
				return k + "#" + id.substr(k.length() + 2)
		return id

	## Arrays `arr` (its own) as ECurve cages (creature_ec.to_cages: its tubes' grids, its parts' marks when split) -
	## kept in its meta "ec" ({arrays, objects, marks}; ec_model() its ECM).
	func ec_cages(arr: Array, name := "monster") -> Dictionary:
		var marks: Array = []
		if split:
			for vi in tags.size():
				if vi == 0 or tags[vi] != tags[vi - 1]:
					marks.append([vi, str(ids[tags[vi]])])
		var r: Dictionary = preload("res://scripts/world/life/creature_ec.gd").to_cages(arr, {"grids": get_meta("ec_grids", []), "marks": marks, "mat": "monster.skin",
			"name": name, "nearest": {Mesh.ARRAY_CUSTOM0: [3]}})
		set_meta("ec", r)
		return r

	## Its ECurve model (after ec_cages): a layer a part, every object neutral.
	func ec_model(name := "monster") -> Dictionary:
		return preload("res://scripts/world/life/creature_ec.gd").model(name, (get_meta("ec", {}) as Dictionary).get("objects", []))

	## Its arrays cut by part: {part id: arrays}.
	func by_part() -> Dictionary:
		# (its cages' arrays, cut by their parts' marks)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_CUSTOM0] = custom
		arr[Mesh.ARRAY_INDEX] = idx
		var r := ec_cages(arr)
		_melt(r["arrays"], L)
		return preload("res://scripts/world/life/creature_ec.gd").split(r["arrays"], r["marks"])

	## A property's value (its default when not set: the game's monster).
	func kv(key: String, def: Variant) -> Variant:
		return props.get(key, def)

	## What's made next is part of entity `id`.
	func _at(id: String) -> void:
		part = id

	## The next fin's (or limb's) own part.
	func _fin_id() -> String:
		_fins += 1
		return "fins#%d" % _fins

	## A separate piece growing from the current part - a horn, a tooth, a spike, a claw - made its own part
	## ("<part><name>": head#horn1, jaw#2t3L, fins#4claw1), joined to it at `at`; returns the part to go back to.
	func _piece(name: String, at: Vector3, dir: Vector3, up := Vector3.UP) -> String:
		var was := part
		var id := (was + name) if "#" in was else (was + "#" + name)
		_joint(was, id, at, dir, up)
		part = id
		return was

	## Where entity `child` meets `parent` (its first: an entity made of several pieces keeps the first).
	func _joint(parent: String, child: String, at: Vector3, dir: Vector3, up: Vector3) -> void:
		if not split or parent == child:
			return
		for j: Array in joints:
			if str(j[1]) == child:
				return
		joints.append([parent, child, _pose(at) if _posed else at, dir, up])

	## The whole beast's pose: stretched, arched, curved to a side (as far along it as `p` is).
	func _pose(p: Vector3) -> Vector3:
		var u := clampf(p.z / maxf(L, 1.0) + 0.5, 0.0, 1.0)
		p.z *= float(kv("stretch", 1.0))
		p.y += float(kv("arch", 0.0)) * L * sin(PI * u)
		p.x += float(kv("coil", 0.0)) * L * 4.0 * (u - 0.5) * (u - 0.5)
		return p

	## A colour lighter (`v` over 0) or darker.
	static func _shade(c: Color, v: Variant) -> Color:
		var f := float(v)
		if f == 0.0:
			return c
		return c.lightened(f) if f > 0.0 else c.darkened(-f)

	func _v(p: Vector3, n: Vector3, c: Color, t: float, uv := Vector2.ZERO) -> int:
		if _posed:
			p = _pose(p)
		if _tint and glow <= 0.0:
			c = Color.from_hsv(fposmod(c.h + float(kv("skin_hue", 0.0)), 1.0), clampf(c.s * float(kv("skin_saturation", 1.0)), 0.0, 1.0), clampf(c.v * float(kv("skin_value", 1.0)), 0.0, 1.0), c.a)
		if split:
			if not _ix.has(part):
				_ix[part] = ids.size()
				ids.append(part)
			tags.append(_ix[part])
		verts.append(p)
		norms.append(n)
		cols.append(c)
		uvs.append(uv)
		var amp := lerpf(float(sway[3]), float(sway[4]), pow(t, 1.4))
		custom.append_array([float(sway[1]) + float(sway[2]) * t, amp, glow if glow > 0.0 else lights, float(int(sway[0]) + 8 * mat)])
		return verts.size() - 1

	## A triangle, wound to face its vertices' normals (Godot: clockwise front).
	func _tri(a: int, b: int, c: int) -> void:
		var n := norms[a] + norms[b] + norms[c]
		if (verts[b] - verts[a]).cross(verts[c] - verts[a]).dot(n) > 0.0:
			idx.append_array([a, c, b])
		else:
			idx.append_array([a, b, c])

	## The part about to be lofted's own properties (tk: what tube() does to it) - "" none.
	func _loft(kind: String) -> void:
		tk = {}
		if not split:
			return
		match kind:
			"body":
				tk = {"flat": kv("body_flat", 1.0), "sides": kv("body_sides", 0), "belly": kv("body_belly", 0.0), "ridge": kv("body_ridge", 0.0)}
			"head":
				tk = {"girth": kv("skull_girth", 1.0), "flat": kv("skull_flat", 1.0), "sides": kv("skull_sides", 0)}
			"jaw":
				tk = {"girth": kv("jaw_girth", 1.0), "flat": kv("jaw_flat", 1.0), "sides": kv("jaw_sides", 0)}

	## The body's spine and radii shaped by its own properties (girth, taper, swell, ribs), noted with its skin for
	## what goes along it (extras).
	func _body(spine: Array, rr: Array, skin: Color) -> Array:
		if split:
			var g := float(kv("body_girth", 1.0))
			var tp := float(kv("body_taper", 1.0))
			var sw := float(kv("body_swell", 0.0))
			var rb := float(kv("body_ribs", 0.0))
			if g != 1.0 or tp != 1.0 or sw != 0.0 or rb != 0.0:
				var n := rr.size()
				var out: Array = []
				for i in n:
					var t := float(i) / maxf(n - 1, 1)
					out.append(float(rr[i]) * g * lerpf(1.0, tp, t) * (1.0 + sw * sin(PI * t)) * (1.0 + rb * absf(sin(t * PI * n * 0.5))))
				rr = out
		_spine = spine
		_rr = rr
		_skin = skin
		_tail_end = spine[spine.size() - 1]
		return rr

	## Points along the body's spine: `n` x its own.
	func _n(n: int) -> int:
		var d := float(kv("body_detail", 1.0))
		return n if d == 1.0 else maxi(4, int(round(n * d)))

	## A tube lofted along `pts` with `radii` (an ellipse: `flat` squashes it
	## along its second axis), `seg` round, closed at its tip; `hit`: spheres
	## along it for bolts.
	func tube(pts0: Array, radii0: Array, seg: int, c: Color, flat := 1.0, hit := false, up_hint := Vector3.UP) -> void:
		var sub := 3 if _cuts <= 0 else _cuts
		var belly := 0.0
		var ridge := 0.0
		if split:   # (Morpheas: the whole beast's bulk and smoothness, the part's own loft)
			sub = int(kv("smoothness", 3)) if _cuts <= 0 else mini(_cuts, int(kv("smoothness", 3)))
			var g := float(kv("bulk", 1.0)) * float(tk.get("girth", 1.0))
			if g != 1.0:
				radii0 = radii0.map(func(r): return float(r) * g)
			flat *= float(tk.get("flat", 1.0))
			seg = maxi(3, seg + int(tk.get("sides", 0)))
			belly = float(tk.get("belly", 0.0))
			ridge = float(tk.get("ridge", 0.0))
		# (smoothed: each span of a curve of 4+ points cut in three along a Catmull-Rom spline; more sides round)
		if hit and pts0.size() >= 4:   # (its ends rounded off: no cut barrel)
			var a0: Vector3 = pts0[0]
			var a1: Vector3 = pts0[-1]
			var d0 := (a0 - (pts0[1] as Vector3)).normalized()
			var d1 := (a1 - (pts0[-2] as Vector3)).normalized()
			var r0 := float(radii0[0])
			var r1 := float(radii0[-1])
			pts0 = [a0 + d0 * r0 * 0.78, a0 + d0 * r0 * 0.5] + pts0
			radii0 = [r0 * 0.4, r0 * 0.8] + radii0
			if r1 > r0 * 0.25:
				pts0 = pts0 + [a1 + d1 * r1 * 0.5, a1 + d1 * r1 * 0.78]
				radii0 = radii0 + [r1 * 0.8, r1 * 0.4]
		var pts := pts0
		var radii := radii0
		if pts0.size() >= 4:
			pts = []
			radii = []
			var m := pts0.size()
			for i in m - 1:
				var p0: Vector3 = pts0[maxi(i - 1, 0)]
				var p1: Vector3 = pts0[i]
				var p2: Vector3 = pts0[i + 1]
				var p3: Vector3 = pts0[mini(i + 2, m - 1)]
				for k in sub:
					var t := k / float(sub)
					pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
					radii.append(lerpf(float(radii0[i]), float(radii0[i + 1]), t))
			pts.append(pts0[m - 1])
			radii.append(radii0[m - 1])
		if seg >= 8:
			seg *= 2   # (its cage: every other side, the control rings - creature_ec's `keep`)
		var n := pts.size()
		var N := up_hint
		var rings: Array = []
		preload("res://scripts/world/life/creature_ec.gd").note_grid(self, verts.size(), n, seg + 1, false, range(0, n, sub) + [n - 1] if pts0.size() >= 4 else [])
		# (its skin's map: along it in rounds of its girth - scales as long as they're wide where it's thickest -
		# and round it, the ring's first vertex made again at its end: a seam)
		var girth := 0.001
		for r0: float in radii:
			girth = maxf(girth, r0)
		girth *= TAU * (1.0 + flat) * 0.5
		var run := 0.0
		for i in n:
			var p: Vector3 = pts[i]
			if i > 0:
				run += p.distance_to(pts[i - 1]) / girth
			var T: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			N = (N - T * N.dot(T))
			if N.length() < 0.01:
				N = T.cross(Vector3.RIGHT if absf(T.x) < 0.9 else Vector3.UP)
			N = N.normalized()
			var B := T.cross(N)
			var r: float = radii[i]
			var t := float(i) / (n - 1)
			var ring: Array = []
			for j in seg + 1:
				var a := TAU * (j % seg) / seg
				var dn := N * cos(a) * flat + B * sin(a)
				var dir := N * cos(a) + B * sin(a)
				var q := p + dn * r
				if belly != 0.0 and dn.y < 0.0:   # (the belly sagging, the back drawn to a ridge)
					q.y += dn.y * r * belly
				elif ridge != 0.0 and dn.y > 0.0:
					q.y += pow(dn.y, 6.0) * r * ridge
				ring.append(_v(q, dir, c, t, Vector2(t if mat == EYE else run, float(j) / seg)))   # (an eye: back to front)
			rings.append(ring)
			if hit and r > 4.0 and i % (2 if pts0.size() < 4 else 5) == 0:
				spheres.append([p, r * 1.1])
		for i in n - 1:
			for j in seg:
				var a: int = rings[i][j]
				var b: int = rings[i][j + 1]
				var cc: int = rings[i + 1][j + 1]
				var d: int = rings[i + 1][j]
				_tri(a, b, cc)
				_tri(a, cc, d)
		# Caps: the tip a point beyond, the root a disc.
		var last: Vector3 = pts[n - 1]
		var tdir: Vector3 = (last - (pts[n - 2] as Vector3)).normalized()
		var tip := _v(last + tdir * float(radii[n - 1]) * 0.6, tdir, c, 1.0, Vector2(1.0 if mat == EYE else run + float(radii[n - 1]) * 0.6 / girth, 0.5))
		for j in seg:
			_tri(rings[n - 1][j], rings[n - 1][j + 1], tip)
		var first: Vector3 = pts[0]
		var rdir: Vector3 = (first - (pts[1] as Vector3)).normalized()
		var root := _v(first + rdir * float(radii[0]) * 0.3, rdir, c, 0.0, Vector2(0.0, 0.5))
		for j in seg:
			_tri(rings[0][j], rings[0][j + 1], root)

	## A curve from `a` along `dir`, bending by `bend` (each step turns it
	## round `axis`), `n` points `step` apart.
	static func curve(a: Vector3, dir: Vector3, n: int, step: float, bend := 0.0, axis := Vector3.UP, wiggle := 0.0, rng: RandomNumberGenerator = null) -> Array:
		var out: Array = [a]
		var d := dir.normalized()
		var p := a
		for i in n - 1:
			d = d.rotated(axis, bend)
			if rng and wiggle > 0.0:
				d = d.rotated(d.cross(axis).normalized(), rng.randf_range(-wiggle, wiggle))
			p += d * step
			out.append(p)
		return out

	## Radii along n points: from r0 to r1 by a profile (0 straight, 1 swelling in the middle).
	static func radii(n: int, r0: float, r1: float, swell := 0.0) -> Array:
		var out: Array = []
		for i in n:
			var t := float(i) / (n - 1)
			out.append(lerpf(r0, r1, t) * (1.0 + swell * sin(t * PI)))
		return out

	## A ball (`ax`: its axis and length - none: along z, round; `cuts`: its rings' spans cut in so many - 0 the kit's;
	## `squash`: flattened across its second axis).
	func ball(c: Vector3, r: float, col: Color, seg := 10, ax := Vector3.ZERO, cuts := 0, squash := 1.0, up_hint := Vector3.UP) -> void:
		var pts: Array = []
		var rr: Array = []
		for i in 7:
			var a := PI * (i + 0.5) / 7.0
			pts.append(c + Vector3(0, 0, -r * cos(a)) if ax == Vector3.ZERO else c - ax * (r * cos(a)))
			rr.append(maxf(r * sin(a), r * 0.05))
		var was := _cuts
		_cuts = cuts
		tube(pts, rr, seg, col, squash, false, up_hint)
		_cuts = was

	func cone(base: Vector3, tip: Vector3, r: float, col: Color, seg := 6) -> void:
		tube([base, base.lerp(tip, 0.5), tip], [r, r * 0.55, r * 0.06], seg, col)

	## A fin: a thin blade from root (r long along `along`) out to `tip` - shaped by its part's own (fins or flukes:
	## reach, sweep, root, thickness, tilt, outline, shade, spines).
	func fin(root: Vector3, along: Vector3, tip: Vector3, thick: float, col: Color) -> void:
		var shape := 0
		var rays := 0
		if split:
			var pre := "fluke_" if part.begins_with("tail") else "fin_"
			var o := tip - root
			var moved := false
			var rv := float(kv(pre + "reach", 1.0))
			if rv != 1.0:
				o *= rv
				moved = true
			var sw := float(kv(pre + "sweep", 0.0))
			if sw != 0.0 and along != Vector3.ZERO:
				o += along.normalized() * o.length() * sw
				moved = true
			var tl := float(kv(pre + "tilt", 0.0))
			if tl != 0.0 and along != Vector3.ZERO:
				o = o.rotated(along.normalized(), deg_to_rad(tl))
				moved = true
			if moved:
				tip = root + o
			along *= float(kv(pre + "root", 1.0))
			thick *= float(kv(pre + "thickness", 1.0))
			col = _shade(col, kv(pre + "shade", 0.0))
			shape = int(kv(pre + "shape", 0))
			rays = int(kv(pre + "rays", 0))
		if part.begins_with("fins") or part.begins_with("tail"):   # (a blade's own: on the body, out along it, its chord its up)
			_joint("body", part, root, tip - root, along)
		_blade(root, along, tip, thick, col)
		var o2 := tip - root
		if shape == 1:   # (broad: a second blade filling out its trailing edge)
			_blade(root + along, along * 0.6, root + along + o2 * 0.7, thick, col)
		elif shape == 2:   # (hooked: its tip curling back)
			_blade(tip - o2 * 0.25, along * 0.5, tip + along.normalized() * o2.length() * 0.35 + o2 * 0.1, thick, col)
		for i in rays:   # (spines along its leading edge - each its own)
			var q := root.lerp(tip, (i + 0.5) / rays)
			var w := _piece("ray%d" % (i + 1), q, -along)
			cone(q, q - along.normalized() * o2.length() * 0.18 + o2.normalized() * o2.length() * 0.05, o2.length() * 0.02, col.darkened(0.3), 4)
			part = w

	## A blade - a fin's membrane (FIN): from its root (`along` long) out to `tip`, its leading edge bowed, its
	## trailing edge cut in, its tip rounded; a lens across (thickest at its root's middle, its two faces meeting
	## at its edges). UV: out to the tip, across from the leading edge.
	func _blade(root: Vector3, along: Vector3, tip: Vector3, thick: float, col: Color) -> void:
		const NS := 5
		const NC := 4
		var was := mat
		mat = FIN
		var a := root
		var b := root + along
		var nrm := along.cross(tip - root).normalized()
		var ch := along.normalized()
		var cl := along.length()
		var tip2 := tip + along * 0.1
		var faces: Array = []
		for f: float in [1.0, -1.0]:
			var grid: Array = []
			for i in NS + 1:
				var s := float(i) / NS
				var lead := a.lerp(tip, s) - ch * cl * 0.12 * sin(PI * s)
				var trail := b.lerp(tip2, s) - ch * cl * 0.24 * sin(PI * s) * (1.0 - s * 0.5)
				var row: Array = []
				for j in NC + 1:
					var c := float(j) / NC
					var lens := sin(PI * c)
					var q := lead.lerp(trail, c) + nrm * (f * thick * 2.2 * lens * (1.0 - 0.8 * s))
					var nn := (nrm * f * (0.25 + lens) + ch * (c * 2.0 - 1.0) * (1.0 - lens) * 0.8).normalized()
					row.append(_v(q, nn, col.lerp(col.lightened(0.12), s), s, Vector2(s, c)))
				grid.append(row)
			faces.append(grid)
		for grid: Array in faces:
			for i in NS:
				for j in NC:
					_tri(grid[i][j], grid[i + 1][j], grid[i + 1][j + 1])
					_tri(grid[i][j], grid[i + 1][j + 1], grid[i][j + 1])
		mat = was

	## Eyes: two glowing balls either side of `at` (across `side`) - each its own part, shaped by the eyes' own.
	func eyes(at: Vector3, side: Vector3, r: float, acc: Color) -> void:
		var g := glow
		glow = 2.5
		var mwas := mat
		mat = EYE
		var was := part
		var head := was if was.begins_with("head") else ""
		var parent := was
		var base := "eyes#" + (head.get_slice("#", 1) if head.contains("#") else ("1" if head != "" else ""))
		var col := acc.lightened(0.3)
		var sd := side.normalized()
		var up := (Vector3.UP - sd * Vector3.UP.dot(sd)).normalized()
		if up.length() < 0.5:
			up = Vector3.BACK
		var fw := up.cross(sd)
		var rows := 1
		var seg := 8
		var ax := Vector3.ZERO
		var own_ax := false
		if split:
			r *= float(kv("eye_size", 1.0))
			if float(kv("eye_apart", 1.0)) != 1.0:
				side *= float(kv("eye_apart", 1.0))
			if float(kv("eye_height", 0.0)) != 0.0:
				at += up * r * float(kv("eye_height", 0.0))
			if float(kv("eye_forward", 0.0)) != 0.0:
				at += fw * r * float(kv("eye_forward", 0.0))
			rows += int(kv("eye_rows", 0))
			seg = maxi(3, seg + int(kv("eye_detail", 0)))
			col = _shade(col, kv("eye_shade", 0.0))
			if float(kv("eye_length", 1.0)) != 1.0 or float(kv("eye_tilt", 0.0)) != 0.0:
				ax = Vector3(0, 0, 1).rotated(sd, deg_to_rad(float(kv("eye_tilt", 0.0)))) * float(kv("eye_length", 1.0))
				own_ax = true
		for row in rows:
			var ra := at if row == 0 else at - fw * r * 3.0 * row + up * r * 1.2 * row
			for s in [-1.0, 1.0]:
				var id := base + ("L" if s < 0.0 else "R") + ("" if row == 0 else str(row + 1))
				_at(id)
				var c: Vector3 = ra + side * s
				var root := c
				if split:
					var bu := float(kv("eye_bulge", 0.0))
					if bu != 0.0:
						c += sd * s * r * bu
					var st := float(kv("eye_stalks", 0.0))
					if st > 0.0:
						c += up * r * st
						glow = 0.0
						mat = WET
						tube([root, c], [r * 0.35, r * 0.3], 5, acc.darkened(0.5))
						mat = EYE
						glow = 2.5
					if float(kv("eye_sockets", 0.0)) > 0.0:
						glow = 0.0
						mat = HIDE
						ball(c - fw * r * 0.4, r * 1.25 * float(kv("eye_sockets", 0.0)), Color(0.05, 0.04, 0.05), 6)
						mat = EYE
						glow = 2.5
				if not own_ax:   # (each looks out and ahead: its iris and pupil that way - the ball's front)
					ax = (sd * s * 0.72 + fw * 0.66 + up * 0.18).normalized()
				ball(c, r, col, seg, ax, 2, 1.0, up)
				if split:
					glow = 0.0
					mat = HIDE
					if float(kv("eye_lids", 0.0)) > 0.0:
						ball(c + up * r * 0.45, r * 1.1 * float(kv("eye_lids", 0.0)), acc.darkened(0.7), 6, sd * 1.4)
					if float(kv("pupils", 0.0)) > 0.0:
						ball(c + fw * r * 0.8, r * 0.45 * float(kv("pupils", 0.0)), Color(0.02, 0.02, 0.02), 6)
					if float(kv("eye_rings", 0.0)) > 0.0:
						var ring: Array = []
						for k in 13:
							var a := TAU * k / 12.0
							ring.append(c + fw * r * 0.3 + (sd * cos(a) + up * sin(a)) * r * 1.05)
						tube(ring, radii(13, r * 0.15 * float(kv("eye_rings", 0.0)), r * 0.15 * float(kv("eye_rings", 0.0))), 5, acc.darkened(0.4))
					glow = 2.5
					mat = EYE
				_joint(parent, id, root - sd * s * r, sd * s, up)
		glow = g
		mat = mwas
		part = was

	## A head along `dir` from `at`: a skull tapering to the snout, a lower
	## jaw, eyes; `horns` curving back; teeth - the head, its jaw and each eye parts of their own.
	func head(at: Vector3, dir: Vector3, size: float, skin: Color, acc: Color, horns := 0, jaw := true, snout := 1.0) -> void:
		var was := part
		_heads += 1
		var hid := "head#%d" % _heads
		var d := dir.normalized()
		var side := d.cross(Vector3.UP).normalized()
		if side.length() < 0.5:
			side = Vector3.RIGHT
		var up := side.cross(d).normalized()
		_at(hid)
		_joint(was if was != hid else "body", hid, at, d, up)
		var sn := snout * float(kv("snout_length", 1.0))
		var sk := _shade(skin, kv("skull_shade", 0.0))
		var skin_mat := mat
		# (the skull: from behind its joint, full over the eyes, a muzzle drawn out and a little down to the nose)
		var pts := [at - d * size * 0.18, at + d * size * 0.28, at + d * size * 0.62, at + d * size * 1.0 * sn - up * size * 0.02,
			at + d * size * 1.32 * sn - up * size * 0.05, at + d * size * 1.5 * sn - up * size * 0.07]
		var rad := [size * 0.34, size * 0.5, size * 0.5, size * 0.37, size * 0.29, size * 0.19]
		if split:
			var hd := float(kv("head_drop", 0.0))
			if hd != 0.0:
				pts[3] = (pts[3] as Vector3) - up * size * hd * 0.5
				pts[4] = (pts[4] as Vector3) - up * size * hd * 0.8
				pts[5] = (pts[5] as Vector3) - up * size * hd
			rad[0] = float(rad[0]) * float(kv("skull_bulb", 1.0))
			rad[1] = float(rad[1]) * float(kv("skull_bulb", 1.0))
			rad[4] = float(rad[4]) * lerpf(1.0, float(kv("skull_taper", 1.0)), 0.5)
			rad[5] = float(rad[5]) * float(kv("skull_taper", 1.0))
		_loft("head")
		tube(pts, rad, 10, sk, 0.8, true, up)
		tk = {}
		if jaw:
			var jid := "jaw#%d" % _heads
			_at(jid)
			var jl := float(kv("jaw_length", 1.0))
			# (the lower jaw: hung a little open - its teeth showing)
			var jp := [at - up * size * 0.2, at + d * size * 0.7 * sn * jl - up * size * 0.42, at + d * size * 1.36 * sn * jl - up * size * 0.44]
			if split:
				var gp := float(kv("jaw_gape", 0.0))
				if gp != 0.0:
					jp[1] = (jp[1] as Vector3) - up * size * 0.15 * gp
					jp[2] = (jp[2] as Vector3) - up * size * 0.4 * gp
				if float(kv("jaw_back", 0.0)) != 0.0:
					jp[0] = (jp[0] as Vector3) - d * size * float(kv("jaw_back", 0.0))
			_joint(hid, jid, jp[0], d, up)
			_loft("jaw")
			tube(jp, [size * 0.3, size * 0.26, size * 0.12], 8, skin.darkened(0.25), 0.6, false, up)
			tk = {}
			mat = BONE
			var tooth := _shade(Color(0.92, 0.9, 0.82), kv("tooth_shade", 0.0))
			var tl := float(kv("tooth_length", 1.0))
			var tw := float(kv("tooth_width", 1.0))
			var tsp := float(kv("tooth_spread", 1.0))
			var tsc := float(kv("tooth_spacing", 1.0))
			for k in int(kv("teeth", 4)):
				for s in [-1.0, 1.0]:   # (down from the upper jaw's edge, shorter and closer in to the nose)
					var tb: Vector3 = at + d * size * (0.6 + k * 0.22 * tsc) * sn + side * s * size * (0.25 - 0.03 * k) * tsp - up * size * (0.2 - 0.02 * k)
					var w := _piece("t%d%s" % [k + 1, "L" if s < 0.0 else "R"], tb, -up, d)   # (each tooth its own)
					cone(tb, tb - up * size * (0.2 - 0.015 * k) * tl + d * size * 0.03, size * 0.05 * tw, tooth, 5)
					part = w
			for s in [-1.0, 1.0]:   # (two fangs up from the lower jaw's tip)
				var lb0: Vector3 = (jp[2] as Vector3) + side * s * size * 0.07 + up * size * 0.05 - d * size * 0.1
				cone(lb0, lb0 + up * size * 0.17, size * 0.04, tooth, 5)
			if split:
				var lt := int(kv("lower_teeth", 0))
				for k in lt:
					for s in [-1.0, 1.0]:
						var lb: Vector3 = (jp[0] as Vector3).lerp(jp[2], 0.35 + 0.55 * k / maxf(lt - 1, 1)) + side * s * size * 0.15 * tsp + up * size * 0.1
						var w2 := _piece("u%d%s" % [k + 1, "L" if s < 0.0 else "R"], lb, up, d)
						cone(lb, lb + up * size * 0.15 * tl, size * 0.045 * tw, tooth, 5)
						part = w2
				var fg := float(kv("fangs", 0.0))
				if fg > 0.0:
					for s in [-1.0, 1.0]:
						var fb: Vector3 = at + d * size * 1.25 * sn + side * s * size * 0.14 - up * size * 0.1
						var w3 := _piece("fang" + ("L" if s < 0.0 else "R"), fb, -up, d)
						cone(fb, fb - up * size * 0.45 * fg, size * 0.08 * fg, tooth, 5)
						part = w3
				if float(kv("chin", 0.0)) > 0.0:
					mat = skin_mat
					ball(jp[2], size * 0.16 * float(kv("chin", 0.0)), skin.darkened(0.25), 8)
			mat = skin_mat
			_at(hid)
		eyes(at + d * size * 0.56 + up * size * 0.27, side * size * 0.365, size * 0.1, acc)
		for s in [-1.0, 1.0]:   # (a brow over each eye: hooded)
			ball(at + d * size * 0.56 + up * size * 0.385 + side * s * size * 0.33, size * 0.15, sk.darkened(0.12), 6, (d + side * s * 0.25).normalized() * 1.7, 1, 0.55, up)
		for s in [-1.0, 1.0]:   # (its nostrils)
			ball((pts[5] as Vector3) + side * s * size * 0.08 + up * size * 0.1 - d * size * 0.02, size * 0.045, sk.darkened(0.45), 5, Vector3.ZERO, 1)
		mat = BONE
		for k in horns + int(kv("horns_extra", 0)):
			var s := -1.0 if k % 2 == 0 else 1.0
			var hb := at + up * size * 0.35 + side * s * size * (0.25 + 0.1 * (k / 2))
			var hp := curve(hb, (up + side * s * 0.6 - d * 0.4).normalized(), 6, size * 0.3, -0.25, side * s)
			var wh := _piece("horn%d" % (k + 1), hb, (hp[1] as Vector3) - hb, d)   # (each horn its own)
			tube(hp, radii(6, size * 0.1, size * 0.02), 6, Color(0.85, 0.78, 0.6).darkened(0.2))
			part = wh
		mat = skin_mat
		if split:
			if float(kv("brow", 0.0)) > 0.0:
				ball(at + d * size * 0.5 + up * size * 0.35, size * 0.28 * float(kv("brow", 0.0)), sk, 8, side * 1.6)
			if float(kv("cheeks", 0.0)) > 0.0:
				for s in [-1.0, 1.0]:
					ball(at + d * size * 0.35 + side * s * size * 0.38 - up * size * 0.05, size * 0.2 * float(kv("cheeks", 0.0)), sk, 8)
			if float(kv("nostrils", 0.0)) > 0.0:
				for s in [-1.0, 1.0]:
					ball((pts[3] as Vector3) + side * s * size * 0.08 + up * size * 0.06, size * 0.06 * float(kv("nostrils", 0.0)), sk.darkened(0.3), 6)
			for k in int(kv("head_crest", 0)):
				var cb: Vector3 = at + d * size * (0.9 - 0.2 * k) * sn + up * size * 0.42
				var wc := _piece("crest%d" % (k + 1), cb, up, d)
				cone(cb, cb + up * size * 0.3 - d * size * 0.15, size * 0.06, sk.darkened(0.2), 5)
				part = wc
			var fr := int(kv("frills", 0))
			for k in fr:
				var a := PI * (0.1 + 0.8 * k / maxf(fr - 1, 1))
				var fb2: Vector3 = at + (side * cos(a) + up * sin(a)) * size * 0.45
				var wf := _piece("frill%d" % (k + 1), fb2, side * cos(a) + up * sin(a), d)
				cone(fb2, fb2 + (side * cos(a) + up * sin(a)) * size * 0.4 - d * size * 0.3, size * 0.07, sk.darkened(0.15), 4)
				part = wf
			mat = BONE
			for k in int(kv("tusks", 0)):
				for s in [-1.0, 1.0]:
					var tb2: Vector3 = at + d * size * (1.1 - 0.25 * k) * sn + side * s * size * (0.25 + 0.05 * k) - up * size * 0.15
					var wt := _piece("tusk%d%s" % [k + 1, "L" if s < 0.0 else "R"], tb2, d, up)
					cone(tb2, tb2 + d * size * 0.5 + side * s * size * 0.15 + up * size * 0.1, size * 0.07, Color(0.9, 0.86, 0.74), 6)
					part = wt
			mat = skin_mat
		part = was

	## A crown: a gold band with spikes round `at` (its axis `up`).
	func crown(at: Vector3, up: Vector3, r: float) -> void:
		var gold := Color(0.95, 0.72, 0.25, 0.0)
		var mwas := mat
		mat = PLATE
		var was := _piece("crown", at, up, Vector3.FORWARD)   # (a crown its own part, on the head)
		var side := up.cross(Vector3.FORWARD).normalized()
		if side.length() < 0.5:
			side = Vector3.RIGHT
		var fwd := side.cross(up)
		var pts: Array = []
		for k in 13:
			var a := TAU * k / 12.0
			pts.append(at + (side * cos(a) + fwd * sin(a)) * r)
		tube(pts, radii(13, r * 0.12, r * 0.12), 6, gold)
		for k in 8:
			var a := TAU * k / 8.0
			var b2: Vector3 = at + (side * cos(a) + fwd * sin(a)) * r
			cone(b2, b2 + up * r * 0.6, r * 0.1, gold, 5)
		mat = mwas
		part = was

	## Armour bands round a body tube (rings at intervals along it) - spaced, wide, raised and shaded by the body's own.
	func bands(pts: Array, rr: Array, every: int, col: Color) -> void:
		var wd := 0.35
		var hk := 1.06
		if split:
			every = maxi(1, every + int(kv("band_spacing", 0)))
			wd *= float(kv("band_width", 1.0))
			if float(kv("band_height", 1.0)) != 1.0:
				hk = 1.0 + 0.06 * float(kv("band_height", 1.0))
			col = _shade(col, kv("band_shade", 0.0))
		var n := 0
		var mwas := mat
		var lwas := lights
		mat = PLATE
		lights = 0.0
		for i in range(1, pts.size() - 1, every):
			var p0: Vector3 = pts[i]
			var p1: Vector3 = (pts[i + 1] as Vector3)
			var r: float = rr[i] * hk
			var r1: float = float(rr[i + 1]) * hk
			n += 1
			var was := _piece("band%d" % n, p0, p1 - p0)   # (each band its own: a plate lapping back over the next, its rear edge raised)
			tube([p0, p0.lerp(p1, wd * 0.5), p0.lerp(p1, wd)], [r, lerpf(r, r1, wd * 0.5) * 1.012, lerpf(r, r1, wd) * 1.03], 12, col)
			part = was
		mat = mwas
		lights = lwas

	## (Morpheas) What the parts' own properties add along the body (none at their defaults: the kind as it is) -
	## knobs and veins on its back, fins out of its flanks, the tail's tip (a club, spikes, a fin).
	func _extras() -> void:
		if _spine.size() < 2:
			return
		var n := _spine.size()
		var was := part
		var s0 := sway.duplicate()
		var m0 := mat
		mat = HIDE
		_sway(1, 0.0, 3.0, 0.0, L * 0.02)
		_at("body")
		var kn := int(kv("body_knobs", 0))
		for k in kn:
			var i := clampi(int(round(lerpf(1.0, n - 2.0, (k + 0.5) / kn))), 0, n - 1)
			var kp := (_spine[i] as Vector3) + Vector3(0, float(_rr[i]) * 0.85, 0)
			_piece("knob%d" % (k + 1), kp, Vector3.UP)
			ball(kp, float(_rr[i]) * 0.22, _skin.lightened(0.1), 8, Vector3.ZERO, 1)
			part = "body"
		var vn := int(kv("body_veins", 0))
		if vn > 0:
			glow = 1.6
			mat = GLOW
			for k in vn:
				var a := PI * 0.5 + (k - (vn - 1) * 0.5) * 0.45
				var vein: Array = []
				for i in range(1, n - 1):
					vein.append((_spine[i] as Vector3) + Vector3(cos(a), sin(a), 0) * float(_rr[i]) * 0.9)
				if vein.size() >= 2:
					_piece("vein%d" % (k + 1), vein[0], (vein[1] as Vector3) - (vein[0] as Vector3))
					tube(vein, radii(vein.size(), L * 0.006, L * 0.003), 5, accent)
					part = "body"
			glow = 0.0
			mat = HIDE
		var sf := int(kv("side_fins", 0))
		for k in sf:
			var i := clampi(int(round(lerpf(n * 0.2, n * 0.7, (k + 0.5) / sf))), 0, n - 1)
			var q: Vector3 = _spine[i]
			var r: float = _rr[i]
			for s in [-1.0, 1.0]:
				var id := _fin_id()
				_at(id)
				_sway(2, k * 1.5, 1.0, 0.0, L * 0.05)
				var root := q + Vector3(s * r * 0.8, -r * 0.2, 0)
				fin(root, Vector3(0, 0, L * 0.06), root + Vector3(s * L * 0.14, -L * 0.04, L * 0.08), L * 0.004, _skin.lightened(0.1))
		var club := float(kv("tail_club", 0.0))
		var sp := int(kv("tail_spikes", 0))
		var vf := float(kv("tail_fin", 0.0))
		if club > 0.0 or sp > 0 or vf > 0.0:
			_at("tail#tip")
			_sway(1, 6.0, 0.0, L * 0.08, L * 0.08)
			var te := _tail_end
			var tr := maxf(float(_rr[n - 1]), L * 0.01)
			_joint("body", "tail#tip", te, Vector3.BACK, Vector3.UP)
			if club > 0.0:
				ball(te + Vector3(0, 0, tr * club), tr * 1.6 * club, _skin.darkened(0.15), 10)
			for k in sp:
				var a := TAU * k / sp
				var sb := te + Vector3(cos(a), sin(a), 0) * tr
				_at("tail#tip")
				_piece("spike%d" % (k + 1), sb, Vector3(cos(a), sin(a), 0.5))
				mat = BONE
				cone(sb, sb + Vector3(cos(a), sin(a), 0.5).normalized() * L * 0.04, L * 0.006, Color(0.85, 0.8, 0.7), 4)
				mat = HIDE
			_at("tail#tip")
			if vf > 0.0:
				_piece("fin", te, Vector3.UP, Vector3.BACK)
				_blade(te, Vector3(0, 0, L * 0.03 * vf), te + Vector3(0, L * 0.09 * vf, L * 0.06 * vf), L * 0.004, _skin.lightened(0.1))
		sway = s0
		mat = m0
		part = was

	func _sway(group: int, ph0: float, ph_k: float, a0: float, a1: float) -> void:
		sway = [group, ph0, ph_k, a0, a1]

	# --- The creatures -----------------------------------------------------------------

	## A ball of light in a throat (a fire-breather's): seen between its jaws.
	func _ember(at: Vector3, r: float, acc: Color) -> void:
		var g := glow
		var m := mat
		glow = 1.5
		mat = GLOW
		ball(at, r, acc, 6, Vector3.ZERO, 1)
		glow = g
		mat = m

	## A paw under a leg's end: a broad pad, three claws.
	func _paw(id: String, at: Vector3, r: float, skin: Color) -> void:
		var m := mat
		ball(at + Vector3(0, -r * 0.2, -r * 0.5), r, skin, 8, Vector3(0, 0, 1.35), 1, 0.6)
		mat = BONE
		for c in 3:   # (claws - each its own)
			var cb: Vector3 = at + Vector3((c - 1) * r * 0.55, -r * 0.3, -r * 1.5)
			_at(id)
			_piece("claw%d" % (c + 1), cb, Vector3(0, -0.5, -1))
			cone(cb, cb + Vector3(0, -r * 0.55, -r * 0.9), r * 0.24, Color(0.15, 0.12, 0.1), 4)
		_at(id)
		mat = m

	## A woman's figure rising from `base` (a sea witch's, Echidna's; `k` x its size): hips, a waist, shoulders, a
	## neck, arms out with hands, a head (a chin, a nose, eyes), hair down her back, girdled and collared in gold,
	## crowned. Its arms parts of their own, the head and what's on it.
	func _figure(base: Vector3, k: float, body: Color, hair: Color, acc: Color) -> void:
		var u := L2 * k
		var gold := Color(0.95, 0.72, 0.25, 0.0)
		mat = SOFT
		_sway(1, 0.0, 1.0, 0.0, L2 * 0.01)
		_at("body")
		var torso := [base, base + Vector3(0, u * 0.035, 0), base + Vector3(0, u * 0.08, 0), base + Vector3(0, u * 0.125, -u * 0.004), base + Vector3(0, u * 0.158, 0), base + Vector3(0, u * 0.178, 0)]
		tube(torso, [u * 0.05, u * 0.046, u * 0.033, u * 0.043, u * 0.047, u * 0.02], 12, body, 0.68, true, Vector3.FORWARD)
		tube([base + Vector3(0, u * 0.172, 0), base + Vector3(0, u * 0.2, 0)], [u * 0.015, u * 0.013], 8, body)
		mat = PLATE   # (a girdle where she rises from her coils, a collar)
		tube([base + Vector3(0, u * 0.012, 0), base + Vector3(0, u * 0.03, 0)], [u * 0.054, u * 0.05], 12, gold, 0.72, false, Vector3.FORWARD)
		tube([base + Vector3(0, u * 0.166, 0), base + Vector3(0, u * 0.176, 0)], [u * 0.03, u * 0.019], 10, gold, 0.8, false, Vector3.FORWARD)
		mat = SOFT
		for s in [-1.0, 1.0]:
			_sway(3, s, 1.0, 0.0, L2 * 0.02)
			var sh := base + Vector3(s * u * 0.05, u * 0.155, 0)
			var arm := curve(sh, Vector3(s, 0.25, -0.45), 7, u * 0.027, 0.16, Vector3(0, 0, s))
			var id := _fin_id()
			_at(id)
			_joint("body", id, arm[0], Vector3(s, 0, 0), Vector3.UP)
			ball(sh, u * 0.02, body, 8, Vector3.ZERO, 1)
			tube(arm, [u * 0.016, u * 0.015, u * 0.012, u * 0.0125, u * 0.011, u * 0.008, u * 0.007], 8, body)
			var wrist: Vector3 = arm[6]
			var reach := (wrist - (arm[5] as Vector3)).normalized()
			sway = [3, s + 1.0, 0.0, L2 * 0.02, L2 * 0.02]
			ball(wrist + reach * u * 0.008, u * 0.0095, body, 6, reach * 1.3, 1, 0.6)
			for f in 4:   # (her fingers)
				var fd := (reach + Vector3(0, (f - 1.5) * 0.28, 0)).normalized()
				cone(wrist + reach * u * 0.014 + Vector3(0, (f - 1.5) * u * 0.004, 0), wrist + fd * u * 0.034, u * 0.003, body, 4)
		_sway(0, 0.0, 0.0, 0.0, 0.0)
		_at("head")
		var hc := base + Vector3(0, u * 0.232, 0)
		_joint("body", "head", base + Vector3(0, u * 0.2, 0), Vector3.UP, Vector3.FORWARD)
		# (her head: a chin, a jaw, full over the brow, the crown of her skull - a face's oval)
		var hp := [hc + Vector3(0, -u * 0.04, -u * 0.008), hc + Vector3(0, -u * 0.026, -u * 0.004), hc + Vector3(0, -u * 0.006, 0), hc + Vector3(0, u * 0.016, u * 0.002), hc + Vector3(0, u * 0.034, u * 0.004)]
		tube(hp, [u * 0.011, u * 0.024, u * 0.032, u * 0.031, u * 0.016], 12, body, 0.92, false, Vector3.FORWARD)
		cone(hc + Vector3(0, -u * 0.006, -u * 0.027), hc + Vector3(0, -u * 0.014, -u * 0.04), u * 0.0055, body, 5)   # (her nose)
		eyes(hc + Vector3(0, u * 0.003, -u * 0.0255), Vector3(u * 0.0125, 0, 0), u * 0.005, acc)
		crown(hc + Vector3(0, u * 0.03, u * 0.003), Vector3.UP, u * 0.028)
		mat = HAIR
		_sway(3, 0.0, 2.0, 0.0, L2 * 0.02)
		for i in 9:   # (hair - each lock its own: down her back and over her shoulders)
			var a := PI * 0.08 + PI * 0.84 * i / 8.0
			var lock := curve(hc + Vector3(cos(a) * u * 0.027, u * 0.018, sin(a) * u * 0.026), Vector3(cos(a) * 0.45, -1.0, 0.35 + 0.3 * sin(a)), 7, u * (0.024 + 0.006 * sin(a * 3.0 + 1.0)), 0.09, Vector3.RIGHT)
			sway[1] = i * 0.7
			_at("head")
			_piece("hair%d" % (i + 1), lock[0], (lock[1] as Vector3) - (lock[0] as Vector3))
			tube(lock, radii(7, u * 0.011, u * 0.0025), 5, hair)
		_at("head")
		_sway(0, 0.0, 0.0, 0.0, 0.0)
		ball(hc + Vector3(0, u * 0.012, u * 0.008), u * 0.033, hair, 8, Vector3(0, 0.35, 1.0).normalized() * 0.95, 1)   # (and over her skull)
		_at("body")
		mat = HIDE

	## Void Leviathan: a vast whale-serpent swimming between stars - plated
	## body, glowing veins, two pairs of fins, tentacles round its maw, lights down its flanks.
	func _void_leviathan(L: float, accent: Color) -> void:
		L2 = L
		var skin := Color(0.16, 0.2, 0.26)
		var n := _n(18)
		var spine := curve(Vector3(0, 0, -L * 0.5), Vector3(0, 0, 1), n, L / (n - 1))
		var rr: Array = []
		for i in n:
			var t := float(i) / (n - 1)
			rr.append(L * 0.11 * (0.55 + 0.6 * sin(clampf(t * 1.25, 0.0, 1.0) * PI)) * (1.0 - t * 0.8))
		rr = _body(spine, rr, skin)
		_sway(1, 0.0, 5.0, 0.0, L * 0.06)
		_at("body")
		_loft("body")
		mat = HIDE
		lights = 0.6
		tube(spine, rr, 16, skin, 0.75, true)
		bands(spine, rr, 2, Color(0.28, 0.3, 0.34, 0.6))
		tk = {}
		lights = 0.0
		glow = 1.6
		mat = GLOW
		var vein: Array = []   # (along its back)
		for i in range(1, n - 2):
			vein.append((spine[i] as Vector3) + Vector3(0, float(rr[i]) * 0.72, 0))
		_piece("vein", vein[0], (vein[1] as Vector3) - (vein[0] as Vector3))
		tube(vein, radii(vein.size(), L * 0.008, L * 0.004), 5, accent)
		part = "body"
		glow = 0.0
		mat = HIDE
		var fin_c := skin.lightened(0.1)
		for pair in 2:
			var z := -L * 0.25 + pair * L * 0.4
			var r: float = rr[int((z / L + 0.5) * (n - 1))]
			for s in [-1.0, 1.0]:
				_sway(2, pair * 1.5, 1.0, 0.0, L * 0.07)
				var id := _fin_id()
				_at(id)
				fin(Vector3(s * r * 0.7, -r * 0.2, z), Vector3(0, 0, L * 0.12), Vector3(s * (r + L * 0.22), -r * 0.5, z + L * 0.14), L * 0.005, fin_c)
		_sway(3, 0.0, 4.0, 0.0, L * 0.05)
		mat = WET
		lights = 0.5
		for k in 6:
			var a := TAU * k / 6.0
			var base := Vector3(cos(a) * rr[0] * 0.6, sin(a) * rr[0] * 0.5, -L * 0.5)
			var tp := curve(base, Vector3(cos(a) * 0.4, sin(a) * 0.4, -1.0), 10, L * 0.035, 0.05, Vector3(-sin(a), cos(a), 0), 0.15, rng)
			sway[1] = k * 1.1
			var id := _fin_id()   # (each tentacle its own)
			_at(id)
			_joint("body", id, base, (tp[1] as Vector3) - base, Vector3.UP)
			tube(tp, radii(10, L * 0.018, L * 0.003), 6, skin.lightened(0.15), 1.0, false, Vector3(cos(a), sin(a), 0))
		lights = 0.0
		_sway(0, 0.0, 0.0, 0.0, 0.0)
		_at("body")
		mat = BONE
		for k in 12:   # (the teeth round its maw)
			var a := TAU * (k + 0.5) / 12.0
			var tb := Vector3(cos(a) * float(rr[0]) * 0.8, sin(a) * float(rr[0]) * 0.6, -L * 0.505)
			cone(tb, tb + Vector3(-cos(a) * float(rr[0]) * 0.25, -sin(a) * float(rr[0]) * 0.2, -L * 0.03), L * 0.006, Color(0.9, 0.88, 0.8), 5)
		mat = HIDE
		eyes(Vector3(0, rr[1] * 0.34, -L * 0.42), Vector3(rr[1] * 0.74, 0, 0), L * 0.017, accent)
		# (its flukes - at its tail's end, each its own)
		_sway(1, 5.0, 0.0, L * 0.06, L * 0.06)
		var te: Vector3 = spine[n - 1]
		for s in [-1.0, 1.0]:
			var fid := "tail#" + ("L" if s < 0.0 else "R")
			_at(fid)
			var tp2 := te + Vector3(s * L * 0.12, 0, L * 0.07)
			_joint("body", fid, te - Vector3(0, 0, L * 0.03), tp2 - te, Vector3(0, 0, 1))
			fin(te - Vector3(0, 0, L * 0.03), Vector3(0, 0, L * 0.035), tp2, L * 0.004, fin_c)
		_sway(0, 0.0, 0.0, 0.0, 0.0)
		_at("body")

	## Cetus: an armoured whale-serpent - long, banded in plates, a great
	## head with jaws, a row of dorsal fins, flippers, a tail fluke.
	func _cetus(L: float, accent: Color) -> void:
		L2 = L
		var skin := Color(0.18, 0.26, 0.36)
		var n := _n(24)
		var spine := curve(Vector3(0, 0, -L * 0.42), Vector3(0, 0, 1), n, L * 0.85 / (n - 1), 0.0)
		var rr: Array = []
		for i in n:
			var t := float(i) / (n - 1)
			rr.append(L * 0.075 * (1.0 - t * 0.85) + L * 0.01)
		rr = _body(spine, rr, skin)
		_sway(1, 0.0, 6.0, L * 0.01, L * 0.08)
		_at("body")
		_loft("body")
		mat = HIDE
		lights = 0.45
		tube(spine, rr, 14, skin, 0.85, true)
		bands(spine, rr, 2, Color(0.55, 0.5, 0.42, 0.5))
		tk = {}
		lights = 0.0
		# (the fins down its back - each its own part: spaced, started, ended, in rows, raised, staggered, tapered by their own)
		var step := maxi(1, 2 + int(kv("fin_spacing", 0)))
		var first := clampi(2 + int(kv("fin_first", 0)), 0, n - 1)
		var last := clampi(n - 4 + int(kv("fin_last", 0)), 0, n)
		var rows := int(kv("fin_rows", 0))
		var lift := 0.8 + float(kv("fin_lift", 0.0))
		var stg := float(kv("fin_stagger", 0.0))
		var ftp := float(kv("fin_taper", 1.0))
		for i in range(first, last, step):
			var p: Vector3 = spine[i]
			sway[1] = 6.0 * float(i) / (n - 1)
			var hk := lerpf(1.0, ftp, float(i) / (n - 1)) * (1.0 + stg * float((i / step) % 2))
			var fc := Color(0.3, 0.42, 0.55)
			if rows != 1:
				var id := _fin_id()
				_at(id)
				var root := p + Vector3(0, rr[i] * lift, -L * 0.01)
				fin(root, Vector3(0, 0, L * 0.03), p + Vector3(0, rr[i] + L * 0.05 * hk, L * 0.02), L * 0.003, fc)
			if rows >= 1:
				for s in [-1.0, 1.0]:
					var id2 := _fin_id()
					_at(id2)
					var rt := p + Vector3(s * float(rr[i]) * 0.45, float(rr[i]) * lift * 0.85, -L * 0.01)
					fin(rt, Vector3(0, 0, L * 0.03), rt + Vector3(s * L * 0.025, float(rr[i]) * 0.2 + L * 0.045 * hk, L * 0.03), L * 0.003, fc)
		# (its flukes: each its own part, at the tail's tip - drawn out on a stalk - split, moved, drooping)
		var st := float(kv("tail_stalk", 0.0))
		var tail: Vector3 = spine[n - 1]
		if st > 0.0:
			_at("tail#tip")
			_joint("body", "tail#tip", tail, Vector3.BACK, Vector3.UP)
			tube([tail, tail + Vector3(0, 0, L * 0.075 * st), tail + Vector3(0, 0, L * 0.15 * st)], [float(rr[n - 1]), float(rr[n - 1]) * 0.7, float(rr[n - 1]) * 0.6], 8, skin)
			tail += Vector3(0, 0, L * 0.15 * st)
			_tail_end = tail
		var spl := float(kv("fluke_split", 0.0))
		var foff := float(kv("fluke_offset", 0.0))
		var drp := float(kv("fluke_droop", 0.0))
		for s in [-1.0, 1.0]:
			var fid := "tail#" + ("L" if s < 0.0 else "R")
			_at(fid)
			var rt2 := tail
			if spl != 0.0 or foff != 0.0:
				rt2 = tail + Vector3(s * L * 0.02 * spl, 0, L * 0.05 * foff)
			var tp2 := rt2 + Vector3(s * L * 0.12, 0, L * 0.08)
			if drp != 0.0:
				tp2.y -= L * 0.08 * drp
			_joint("tail#tip" if st > 0.0 else "body", fid, rt2, tp2 - rt2, Vector3(0, 0, 1))
			fin(rt2, Vector3(0, 0, L * 0.02), tp2, L * 0.004, skin.lightened(0.1))
		_sway(0, 0.0, 0.0, 0.0, 0.0)
		_at("body")
		head(Vector3(0, 0, -L * 0.45), Vector3(0, 0, -1), L * 0.13, skin.lightened(0.05), accent, 0, true, 1.0)
		# (its flippers, behind its head - each its own)
		var fi := clampi(int(round((n - 1) * 0.14)), 0, n - 1)
		for s in [-1.0, 1.0]:
			_sway(2, 1.0, 1.0, 0.0, L * 0.035)
			var pid := _fin_id()
			_at(pid)
			var pr: Vector3 = (spine[fi] as Vector3) + Vector3(s * float(rr[fi]) * 0.8, -float(rr[fi]) * 0.45, 0)
			fin(pr, Vector3(0, 0, L * 0.055), pr + Vector3(s * L * 0.1, -L * 0.035, L * 0.1), L * 0.004, skin.lightened(0.08))
		_sway(0, 0.0, 0.0, 0.0, 0.0)
		_at("body")

	## Charybdis: the whirlpool - a ring of flesh and teeth round a turning
	## vortex, tentacles writhing at its rim. (It faces -z: the maw.)
	func _charybdis(L: float, accent: Color) -> void:
		L2 = L
		var skin := Color(0.2, 0.3, 0.32)
		var R := L * 0.3
		var ring: Array = []
		for k in 25:
			var a := TAU * k / 24.0
			ring.append(Vector3(cos(a) * R, sin(a) * R, 0))
		_sway(0, 0.0, 0.0, 0.0, 0.0)
		var rr0 := _body(ring, radii(25, L * 0.07, L * 0.07), skin)
		_at("body")
		_loft("body")
		mat = WET
		lights = 0.5
		tube(ring, rr0, 12, skin, 1.0, true, Vector3.BACK)
		tk = {}
		lights = 0.0
		_at("jaw")
		_joint("body", "jaw", Vector3(0, 0, -L * 0.03), Vector3.FORWARD, Vector3.UP)
		mat = BONE
		for k in 36:   # (the teeth, pointing in)
			var a := TAU * k / 36.0
			var b := Vector3(cos(a), sin(a), 0) * (R - L * 0.05) + Vector3(0, 0, -L * 0.03)
			_at("jaw")
			_piece("t%d" % (k + 1), b, -Vector3(cos(a), sin(a), 0))   # (each tooth its own)
			cone(b, b - Vector3(cos(a), sin(a), 0) * L * 0.07 - Vector3(0, 0, L * 0.02), L * 0.012, Color(0.9, 0.88, 0.8), 5)
		_at("jaw")
		for k in 24:   # (a second row behind them, down its throat)
			var a := TAU * (k + 0.5) / 24.0
			var b := Vector3(cos(a), sin(a), 0) * (R - L * 0.075) + Vector3(0, 0, L * 0.03)
			cone(b, b - Vector3(cos(a), sin(a), 0) * L * 0.05 + Vector3(0, 0, L * 0.02), L * 0.009, Color(0.84, 0.8, 0.7), 4)
		# The vortex: a spinning disc of glowing arms.
		_at("body")
		_sway(4, 0.0, 0.0, 0.0, 0.0)
		glow = 1.2
		mat = GLOW
		for arm in 5:
			var pts: Array = []
			for k in 16:
				var t := k / 15.0
				var a := arm * TAU / 5.0 + t * 4.0
				pts.append(Vector3(cos(a), sin(a), 0) * R * 0.85 * (1.0 - t) + Vector3(0, 0, L * 0.05 * t))
			tube(pts, radii(16, L * 0.03, L * 0.005), 5, accent.darkened(0.2))
		glow = 0.0
		# A body behind: a funnel narrowing away.
		mat = HIDE
		_sway(1, 0.0, 3.0, 0.0, L * 0.03)
		tube([Vector3(0, 0, L * 0.02), Vector3(0, 0, L * 0.25), Vector3(0, 0, L * 0.5)], [R * 0.9, R * 0.5, R * 0.1], 14, skin.darkened(0.2), 1.0, true)
		_sway(3, 0.0, 4.0, 0.0, L * 0.06)
		mat = WET
		lights = 0.4
		for k in 12:
			var a := TAU * k / 12.0
			var base := Vector3(cos(a), sin(a), 0) * (R + L * 0.04)
			var tp := curve(base, Vector3(cos(a), sin(a), -0.6), 10, L * 0.04, 0.08, Vector3(-sin(a), cos(a), 0), 0.2, rng)
			sway[1] = k * 0.9
			var id := _fin_id()
			_at(id)
			_joint("body", id, base, (tp[1] as Vector3) - base, Vector3.BACK)
			tube(tp, radii(10, L * 0.022, L * 0.004), 6, skin.lightened(0.1), 1.0, false, Vector3.FORWARD)
		lights = 0.0
		mat = HIDE

	## Skylla: a sea witch crowned in gold, rising from eight great tentacles.
	func _skylla(L: float, accent: Color) -> void:
		L2 = L
		var skin := Color(0.45, 0.3, 0.4)
		var body := Color(0.7, 0.55, 0.6)
		_sway(1, 0.0, 1.0, 0.0, L * 0.01)
		_at("body")
		mat = WET
		ball(Vector3(0, 0, 0), L * 0.1, skin, 12)
		spheres.append([Vector3.ZERO, L * 0.12])
		_sway(3, 0.0, 4.5, 0.0, L * 0.07)
		lights = 0.4
		for k in 8:
			var a := TAU * k / 8.0
			var base := Vector3(cos(a) * L * 0.06, -L * 0.04, sin(a) * L * 0.06)
			var tp := curve(base, Vector3(cos(a), -0.7, sin(a)), 14, L * 0.035, 0.12, Vector3(-sin(a), 0, cos(a)), 0.08, rng)
			sway[1] = k * 0.8
			var id := _fin_id()
			_at(id)
			_joint("body", id, base, (tp[1] as Vector3) - base, Vector3.UP)
			tube(tp, radii(14, L * 0.03, L * 0.004), 8, skin, 1.0, true)
		lights = 0.0
		# The witch: a torso, arms, a head with flowing hair, a gold crown.
		_figure(Vector3(0, L * 0.06, 0), 1.0, body, Color(0.12, 0.06, 0.1), accent)

	## The Hydra: eight long necks rising from a knot of coils, each a serpent head.
	func _hydra(L: float, accent: Color) -> void:
		L2 = L
		var skin := Color(0.2, 0.36, 0.16)
		_sway(1, 0.0, 3.0, 0.0, L * 0.02)
		var coil: Array = []
		for k in 30:
			var t := k / 29.0
			var a := t * TAU * 2.0
			var cr := L * lerpf(0.065, 0.15, t)   # (from under its necks round and down, wider: loops lying on each other)
			coil.append(Vector3(cos(a) * cr, L * (0.04 - t * 0.13), sin(a) * cr + L * 0.1))
		var crr := _body(coil, radii(30, L * 0.045, L * 0.03, 0.3), skin)
		_at("body")
		_loft("body")
		mat = SCALE
		tube(coil, crr, 12, skin, 1.0, true)
		tk = {}
		var tail := curve(coil[29], Vector3(0, -0.3, 1), 10, L * 0.04, 0.1, Vector3.UP)
		_sway(1, 0.0, 4.0, 0.0, L * 0.05)
		_at("tail")
		_joint("body", "tail", tail[0], Vector3(0, -0.3, 1).normalized(), Vector3.UP)
		tube(tail, radii(10, L * 0.03, L * 0.004), 8, skin)
		for k in 8:
			var a := -PI * 0.5 + (k - 3.5) * 0.28
			var base := Vector3(cos(a) * L * 0.05, L * 0.04, L * 0.08 + sin(a) * L * 0.055)
			var dir := Vector3((k - 3.5) * 0.18, 0.9, -0.8).normalized()
			var neck := curve(base, dir, 10, L * 0.035, -0.07, Vector3(1, 0, 0), 0.05, rng)
			_sway(3, k * 0.9, 3.0, 0.0, L * 0.04)
			_at("head#%d" % (_heads + 1))   # (each neck with its head: a part of its own)
			_joint("body", part, base, dir, Vector3.FORWARD)
			tube(neck, radii(10, L * 0.025, L * 0.016), 8, skin.lightened(0.05), 1.0, true, Vector3(0, 0.6, 1))
			var hd: Vector3 = neck[9]
			sway = [3, k * 0.9 + 3.0, 0.0, L * 0.04, L * 0.04]
			var hdir := ((neck[9] as Vector3) - (neck[8] as Vector3)).normalized().lerp(Vector3(0, 0, -1), 0.6)
			head(hd, hdir, L * 0.03, skin.lightened(0.1), accent, 2 if k % 3 == 0 else 0)
			_at("head#%d" % _heads)   # (a frill either side behind its jaws)
			var hside := hdir.normalized().cross(Vector3.UP).normalized()
			for s in [-1.0, 1.0]:
				_blade(hd + hside * s * L * 0.012 + Vector3(0, L * 0.008, 0), Vector3(0, -L * 0.02, 0), hd + hside * s * L * 0.036 - hdir.normalized() * L * 0.03 + Vector3(0, L * 0.004, 0), L * 0.0012, Color(0.5, 0.42, 0.14))
		mat = HIDE

	## A quadruped (Cerberus, the Chimera): a long body on four legs, a chest,
	## a tail; the legs stride (group 5).
	func _beast(L: float, skin: Color, belly: Color) -> Dictionary:
		var n := _n(8)
		var spine := curve(Vector3(0, L * 0.02, -L * 0.25), Vector3(0, 0, 1), n, L * 0.45 / (n - 1))
		# (deep in the chest, tucked at the loins, full again over the haunches; the back dipping behind the withers)
		var girths := [0.086, 0.112, 0.114, 0.1, 0.084, 0.08, 0.086, 0.068]
		var dips := [0.012, 0.0, -0.004, 0.004, 0.014, 0.018, 0.012, 0.004]
		var pr: Array = []
		for i in n:
			var f := 7.0 * i / maxf(n - 1, 1)
			var k := mini(int(f), 6)
			pr.append(L * lerpf(girths[k], girths[k + 1], f - k))
			spine[i] = (spine[i] as Vector3) + Vector3(0, L * lerpf(dips[k], dips[k + 1], f - k), 0)
		var rr := _body(spine, pr, skin)
		_sway(1, 0.0, 1.0, 0.0, L * 0.008)
		_at("body")
		_loft("body")
		tube(spine, rr, 14, skin, 0.9, true)
		tk = {}
		for leg in 4:
			var front := leg < 2
			var s := -1.0 if leg % 2 == 0 else 1.0
			var hip := Vector3(s * L * 0.06, -L * 0.03, (-L * 0.2 if front else L * 0.16))
			_sway(5, (0.0 if front else PI) + (0.0 if s < 0 else PI * 0.5), 0.5, 0.0, L * 0.04)
			# (a shoulder or a haunch, an elbow or a hock, a pastern - bent as a beast's are)
			var pts := [hip + Vector3(0, L * 0.03, 0), hip + Vector3(0, -L * 0.04, -L * 0.012 if front else L * 0.02), hip + Vector3(0, -L * 0.11, L * 0.004 if front else L * 0.042),
				hip + Vector3(0, -L * 0.17, -L * 0.006 if front else L * 0.02), hip + Vector3(0, -L * 0.205, -L * 0.012)]
			var id := _fin_id()   # (each leg, its claws with it)
			_at(id)
			_joint("body", id, hip, Vector3.DOWN, Vector3.FORWARD)
			tube(pts, [L * 0.05 if front else L * 0.056, L * 0.046 if front else L * 0.05, L * 0.03, L * 0.021, L * 0.022], 8, skin.darkened(0.1), 1.0, true)
			sway = [5, float(sway[1]) + 0.5, 0.0, L * 0.04, L * 0.04]
			_paw(id, hip + Vector3(0, -L * 0.21, -L * 0.012), L * 0.026, skin.darkened(0.2))
		_sway(1, 0.0, 3.0, 0.0, L * 0.05)
		var tail := curve(spine[n - 1], Vector3(0, 0.4, 1), 8, L * 0.035, -0.12, Vector3.RIGHT)
		_sway(0, 0.0, 0.0, 0.0, 0.0)
		_at("tail")
		_joint("body", "tail", spine[n - 1], Vector3(0, 0.4, 1).normalized(), Vector3.UP)
		return {"spine": spine, "rr": rr, "tail": tail}

	## Cerberus: the three-headed hound, armoured in gold, fire in its throats.
	func _cerberus(L: float, accent: Color) -> void:
		L2 = L
		var skin := Color(0.075, 0.065, 0.065)
		mat = HAIR
		var b := _beast(L, skin, skin)
		_sway(1, 0.0, 3.0, 0.0, L * 0.05)
		tube(b["tail"], radii(8, L * 0.02, L * 0.004), 6, skin)
		var chest: Vector3 = b["spine"][0]
		_at("body")
		bands(b["spine"], b["rr"], 3, Color(0.9, 0.7, 0.25, 0.0))
		for k in 3:
			var s := float(k - 1)
			var base := chest + Vector3(s * L * 0.05, L * 0.04, -L * 0.03)
			var neck := curve(base, Vector3(s * 0.5, 0.8, -0.6), 5, L * 0.035, 0.0, Vector3.RIGHT)
			_sway(3, k * 1.7, 1.0, 0.0, L * 0.02)
			_at("head#%d" % (_heads + 1))   # (each neck with its head)
			_joint("body", part, base, Vector3(s * 0.5, 0.8, -0.6).normalized(), Vector3.FORWARD)
			tube(neck, radii(5, L * 0.035, L * 0.03), 8, skin, 1.0, true)
			sway = [3, k * 1.7 + 1.0, 0.0, L * 0.02, L * 0.02]
			var hdir := Vector3(s * 0.2, -0.1, -1)
			head(neck[4], hdir, L * 0.045, skin, accent, 0, true, 1.2)
			_at("head#%d" % _heads)
			_ember((neck[4] as Vector3) + hdir.normalized() * L * 0.03 - Vector3(0, L * 0.012, 0), L * 0.011, accent)
			for e in [-1.0, 1.0]:   # (ears - each its own)
				var eb: Vector3 = (neck[4] as Vector3) + Vector3(e * L * 0.018, L * 0.02, 0)
				_at("head#%d" % _heads)
				_piece("ear" + ("L" if e < 0.0 else "R"), eb, Vector3.UP)
				cone(eb, eb + Vector3(e * L * 0.008, L * 0.03, L * 0.01), L * 0.008, skin, 4)
			_at("head#%d" % _heads)
			crown((neck[2] as Vector3), (neck[3] as Vector3 - (neck[2] as Vector3)).normalized(), L * 0.04)
		mat = HIDE

	## The Chimera: a lion in front (a mane), a goat's head rising from its back,
	## a serpent for a tail; fire in the lion's throat.
	func _chimera(L: float, accent: Color) -> void:
		L2 = L
		var skin := Color(0.62, 0.42, 0.2)
		mat = HAIR
		var b := _beast(L, skin, skin.lightened(0.2))
		var chest: Vector3 = b["spine"][0]
		_sway(3, 0.0, 1.0, 0.0, L * 0.01)
		_at("body")
		var ldir := Vector3(0, -0.15, -1)
		var lat := chest + Vector3(0, L * 0.06, -L * 0.06)
		head(lat, ldir, L * 0.06, skin, accent, 0, true, 0.9)
		_at("head#%d" % _heads)   # (the lion's mane with its head)
		_ember(lat + ldir.normalized() * L * 0.04 - Vector3(0, L * 0.016, 0), L * 0.014, accent)
		var mane := Color(0.35, 0.2, 0.08)
		for k in 18:   # (the mane: locks round the lion's neck, swept back - a second, shorter row inside them)
			var a := TAU * k / 18.0
			var mb := chest + Vector3(cos(a) * L * 0.07, L * 0.05 + sin(a) * L * 0.07, -L * 0.04)
			_at("head#1")
			_piece("mane%d" % (k + 1), mb, Vector3(cos(a), sin(a), 0.6))   # (each lock of the mane its own)
			cone(mb, mb + Vector3(cos(a), sin(a), 0.75).normalized() * L * (0.06 + 0.012 * sin(k * 2.3)), L * 0.017, mane, 5)
			var a2 := a + TAU / 36.0
			var mb2 := chest + Vector3(cos(a2) * L * 0.056, L * 0.05 + sin(a2) * L * 0.056, -L * 0.062)
			cone(mb2, mb2 + Vector3(cos(a2), sin(a2), 0.5).normalized() * L * 0.045, L * 0.016, mane.lightened(0.12), 5)
			part = "head#1"
		_at("body")
		# The goat: a neck from the back, its head, its curving horns.
		var back: Vector3 = b["spine"][4]
		var gneck := curve(back + Vector3(0, L * 0.05, 0), Vector3(0, 1, -0.3), 5, L * 0.03, 0.0, Vector3.RIGHT)
		_sway(3, 2.0, 1.0, 0.0, L * 0.02)
		_at("head#%d" % (_heads + 1))
		_joint("body", part, gneck[0], Vector3(0, 1, -0.3).normalized(), Vector3.FORWARD)
		tube(gneck, radii(5, L * 0.025, L * 0.02), 8, Color(0.55, 0.5, 0.45), 1.0, true)
		sway = [3, 3.0, 0.0, L * 0.02, L * 0.02]
		head(gneck[4], Vector3(0, -0.3, -1), L * 0.035, Color(0.6, 0.56, 0.5), accent, 2, true, 1.1)
		_at("head#%d" % _heads)
		var gb: Vector3 = (gneck[4] as Vector3) + Vector3(0, -L * 0.022, -L * 0.03)   # (its beard)
		cone(gb, gb + Vector3(0, -L * 0.035, L * 0.004), L * 0.008, Color(0.8, 0.78, 0.72), 5)
		# The serpent tail, with its own head.
		var tail: Array = b["tail"]
		_sway(1, 0.0, 3.0, 0.0, L * 0.05)
		_at("tail")
		mat = SCALE
		tube(tail, radii(8, L * 0.022, L * 0.012), 6, Color(0.25, 0.4, 0.15))
		sway = [1, 3.0, 0.0, L * 0.05, L * 0.05]
		head(tail[7], ((tail[7] as Vector3) - (tail[6] as Vector3)).normalized(), L * 0.02, Color(0.25, 0.4, 0.15), accent)
		mat = HIDE

	## Echidna: half woman, half serpent, coiled in gold-banded scales.
	func _echidna(L: float, accent: Color) -> void:
		L2 = L
		var scales := Color(0.22, 0.38, 0.12)
		var body := Color(0.75, 0.6, 0.5)
		var coil: Array = []
		for k in 28:
			var t := k / 27.0
			var a := t * TAU * 1.6
			coil.append(Vector3(cos(a) * L * 0.14 * (1.0 - t * 0.4), -L * 0.12 + t * L * 0.1, sin(a) * L * 0.14 * (1.0 - t * 0.4)))
		coil.reverse()
		_sway(1, 0.0, 4.0, 0.0, L * 0.02)
		var rr := _body(coil, radii(28, L * 0.06, L * 0.012), scales)
		_at("body")
		_loft("body")
		mat = SCALE
		tube(coil, rr, 12, scales, 0.9, true)
		bands(coil, rr, 3, Color(0.9, 0.7, 0.25, 0.0))
		tk = {}
		_figure(coil[0], 1.12, body, Color(0.1, 0.16, 0.07), accent)

	## The Minotaur: the bull-headed giant crowned in bronze, his crest aglow.
	func _minotaur(L: float, accent: Color) -> void:
		L2 = L
		var skin := Color(0.35, 0.2, 0.14)
		var bronze := Color(0.8, 0.5, 0.25, 0.0)
		mat = HIDE
		_sway(1, 0.0, 1.0, 0.0, L * 0.006)
		var torso := [Vector3(0, -L * 0.05, 0), Vector3(0, L * 0.05, 0), Vector3(0, L * 0.14, 0)]
		var trr := _body(torso, [L * 0.07, L * 0.09, L * 0.1], skin)
		_at("body")
		_loft("body")
		tube(torso, trr, 12, skin, 0.7, true, Vector3.FORWARD)
		bands(torso, trr, 1, bronze)
		tk = {}
		# (his neck and the hump of his shoulders, his chest; a kilt hung from his belt)
		tube([Vector3(0, L * 0.13, L * 0.012), Vector3(0, L * 0.165, L * 0.014), Vector3(0, L * 0.19, L * 0.008)], [L * 0.085, L * 0.062, L * 0.045], 10, skin.darkened(0.08), 0.85, false, Vector3.FORWARD)
		for s in [-1.0, 1.0]:
			ball(Vector3(s * L * 0.042, L * 0.105, -L * 0.05), L * 0.046, skin.lightened(0.04), 8, Vector3(s * 0.3, 0.2, 1.0).normalized() * 0.8, 1, 0.85)
		tube([Vector3(0, -L * 0.035, 0), Vector3(0, -L * 0.075, 0), Vector3(0, -L * 0.125, 0)], [L * 0.082, L * 0.106, L * 0.12], 12, Color(0.4, 0.08, 0.06), 0.8, false, Vector3.FORWARD)
		mat = PLATE
		tube([Vector3(0, -L * 0.118, 0), Vector3(0, -L * 0.128, 0)], [L * 0.121, L * 0.122], 12, bronze, 0.8, false, Vector3.FORWARD)
		mat = HIDE
		for s in [-1.0, 1.0]:
			_sway(5, 0.0 if s < 0 else PI, 0.5, 0.0, L * 0.03)
			# (a thigh, a knee, a shank drawn in to the fetlock, a hoof)
			var leg := [Vector3(s * L * 0.045, -L * 0.07, 0), Vector3(s * L * 0.05, -L * 0.13, -L * 0.012), Vector3(s * L * 0.05, -L * 0.175, -L * 0.014), Vector3(s * L * 0.05, -L * 0.225, L * 0.006), Vector3(s * L * 0.05, -L * 0.27, 0)]
			var id := _fin_id()   # (each leg and its hoof)
			_at(id)
			_joint("body", id, leg[0], Vector3.DOWN, Vector3.FORWARD)
			tube(leg, [L * 0.046, L * 0.04, L * 0.03, L * 0.024, L * 0.022], 8, skin, 1.0, true)
			_piece("hoof", leg[4], Vector3(0, -1, -1))
			sway = [5, float(sway[1]) + 0.5, 0.0, L * 0.03, L * 0.03]
			mat = BONE
			tube([(leg[4] as Vector3) + Vector3(0, L * 0.004, 0), (leg[4] as Vector3) + Vector3(0, -L * 0.012, -L * 0.006), (leg[4] as Vector3) + Vector3(0, -L * 0.026, -L * 0.012)], [L * 0.024, L * 0.03, L * 0.034], 8, Color(0.1, 0.08, 0.06))
			mat = HIDE
			_sway(3, 1.0 if s < 0 else 2.5, 1.0, 0.0, L * 0.025)
			var arm := curve(Vector3(s * L * 0.11, L * 0.12, 0), Vector3(s * 0.4, -0.8, -0.4), 6, L * 0.035, 0.0, Vector3.RIGHT)
			arm[3] = (arm[3] as Vector3) + Vector3(s * L * 0.008, 0, L * 0.012)   # (his elbow)
			var id2 := _fin_id()
			_at(id2)
			_joint("body", id2, arm[0], Vector3(s, 0, 0), Vector3.UP)
			ball(arm[0], L * 0.043, skin, 8, Vector3.ZERO, 1)   # (his shoulder)
			tube(arm, [L * 0.034, L * 0.036, L * 0.03, L * 0.024, L * 0.027, L * 0.021], 8, skin, 1.0, true)
			sway = [3, (1.0 if s < 0 else 2.5) + 1.0, 0.0, L * 0.025, L * 0.025]
			ball((arm[5] as Vector3) + Vector3(0, -L * 0.014, -L * 0.006), L * 0.027, skin.darkened(0.1), 8, Vector3.ZERO, 1)   # (his fist)
			mat = PLATE
			tube([arm[3], (arm[3] as Vector3).lerp(arm[4], 0.6)], [L * 0.0275, L * 0.03], 8, bronze)   # (a bracer)
			mat = HIDE
		_sway(1, 0.0, 1.0, 0.0, L * 0.006)
		_at("body")
		var hat := Vector3(0, L * 0.18, L * 0.01)
		var hdir := Vector3(0, -0.2, -1)
		head(hat, hdir, L * 0.07, skin.darkened(0.2), accent, 0, true, 1.0)
		var hc := Vector3(0, L * 0.21, 0)
		_at("head#%d" % _heads)   # (his horns, ears, ring, crown and crest with his head)
		for s in [-1.0, 1.0]:   # (the bull's great horns)
			var hp := curve(hc + Vector3(s * L * 0.04, 0, 0), Vector3(s, 0.3, -0.2), 7, L * 0.025, 0.25 * s, Vector3(0, 0, 1))
			_at("head#%d" % _heads)
			_piece("horn" + ("L" if s < 0.0 else "R"), hp[0], Vector3(s, 0.3, -0.2))
			mat = BONE
			tube(hp, radii(7, L * 0.016, L * 0.002), 6, Color(0.9, 0.85, 0.7))
			mat = HIDE
			_at("head#%d" % _heads)
			var eb := hat + Vector3(s * L * 0.034, L * 0.012, L * 0.006)   # (an ear under each)
			_blade(eb, Vector3(0, L * 0.016, 0), eb + Vector3(s * L * 0.04, -L * 0.004, L * 0.008), L * 0.0015, skin.darkened(0.1))
		_at("head#%d" % _heads)
		mat = PLATE   # (the ring in his nose)
		var np := hat + hdir.normalized() * L * 0.102 - Vector3(0, L * 0.024, 0)
		var nring: Array = []
		for i in 9:
			var a := TAU * i / 8.0
			nring.append(np + Vector3(cos(a) * L * 0.011, -L * 0.008 + sin(a) * L * 0.011, 0))
		tube(nring, radii(9, L * 0.0024, L * 0.0024), 5, Color(0.95, 0.72, 0.25, 0.0))
		mat = HIDE
		crown(hc + Vector3(0, L * 0.02, 0), Vector3.UP, L * 0.04)
		glow = 2.0
		mat = GLOW
		ball(hc + Vector3(0, L * 0.05, -L * 0.01), L * 0.012, accent, 8)
		glow = 0.0
		mat = HIDE
