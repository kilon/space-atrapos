extends RefCounted
## The fitted devices and the tools, each a small model of its own: your ship's guns and systems, its modules, the
## automaton's weapon mods, cores, armours and passives, the medkit, the can, the missile, the tools in the toolbar.
## Their pictures (ui/item_render.gd) are taken of these. A model a SHAPE, built of ECurve objects as the loot's
## (loot_items_look.gd - its materials: loot.tint* / gem / glow take the item's two colours: casing and light).
## Origin at the middle of its foot, Y up, faces +Z, about 0.3 m. No class_name: loaded by path. Edited in Morpheas:
## Items > Devices.

const K := preload("res://scripts/world/ecurve/ec_kit.gd")

const LAYERS := [["body", "Device"]]
const SHAPES := ["medkit", "can", "missile", "scope", "amplifier", "cellpack", "gyro", "cuirass", "core", "injector", "heatsink",
	"lining", "eye", "truss", "pulse", "plasma", "launcher", "tesla", "beam", "bouncer", "engine", "emitter", "projector",
	"cloak", "energizer", "refinery", "fabricator", "probe", "claw", "lens", "computer", "armour", "mesh", "rack", "tank",
	"cutter", "drill", "blocks", "scanner",
	"drillbit", "motor", "bearing", "piston", "pump", "waterwheel", "girder", "airlock", "processor", "dish", "brain", "gearclock",
	"torus", "mine", "grenade", "vase", "necklace", "pearl", "welder", "toolkit", "cheese", "column", "brazier", "ammo",
	"missilebox", "pellets", "wings", "lance", "tools", "timber", "bolts", "chair", "cakes", "shot",
	"sp_lance", "sp_fire", "sp_bolt", "sp_chain", "sp_dome", "sp_eidola"]

const T := "loot.tint"
const T2 := "loot.tint2"
const TM := "loot.tint_metal"
const GEM := "loot.gem"
const GLOW := "loot.glow"
const DARK := "pirate.gunmetal"
const BRASS := "pirate.bronze"
const GOLD := "empire.gold"
const STEEL := "empire.steel"

const AMBER := Color(1.0, 0.55, 0.16)
const ICE := Color(0.35, 0.85, 1.0)
const IVORY := Color(0.82, 0.79, 0.72)
const SLATE := Color(0.3, 0.32, 0.36)

## item (its id; a gear's or module's kind; a toolbar's tool) -> [shape, casing, light].
const OF := {
	"field_medkit": ["medkit", IVORY, Color(1.0, 0.22, 0.16)], "energy_drink": ["can", Color(0.9, 0.42, 0.08), Color(1.0, 0.8, 0.3)],
	"missile": ["missile", IVORY, Color(1.0, 0.4, 0.12)],
	# the automaton's
	"scope": ["scope", SLATE, ICE], "amplifier": ["amplifier", SLATE, AMBER], "capacitor": ["cellpack", SLATE, ICE],
	"stabiliser": ["gyro", IVORY, AMBER],
	"bronze_plating": ["cuirass", Color(0.72, 0.46, 0.2), AMBER], "ceramic_carapace": ["cuirass", IVORY, ICE],
	"insulated_shell": ["cuirass", Color(0.28, 0.36, 0.46), Color(1.0, 0.6, 0.25)], "blast_harness": ["cuirass", Color(0.36, 0.3, 0.24), Color(1.0, 0.3, 0.12)],
	"standard_core": ["core", IVORY, ICE], "servo_core": ["core", Color(0.45, 0.5, 0.42), Color(0.5, 1.0, 0.45)],
	"fusion_core": ["core", SLATE, Color(1.0, 0.45, 0.12)],
	"med_injector": ["injector", IVORY, Color(0.4, 1.0, 0.5)], "heat_sink": ["heatsink", Color(0.62, 0.6, 0.58), Color(1.0, 0.35, 0.1)],
	"thermal_lining": ["lining", Color(0.75, 0.55, 0.28), Color(1.0, 0.5, 0.15)], "lead_lining": ["lining", Color(0.34, 0.37, 0.42), Color(0.7, 1.0, 0.3)],
	"targeting_ai": ["eye", SLATE, Color(1.0, 0.25, 0.12)], "reinforced_frame": ["truss", Color(0.6, 0.6, 0.62), AMBER],
	# your ship's guns and systems (Items.EQUIPMENT)
	"laser": ["pulse", SLATE, ICE], "plasma_cannon": ["plasma", SLATE, Color(0.45, 1.0, 0.4)], "missile_launcher": ["launcher", IVORY, Color(1.0, 0.4, 0.12)],
	"electro": ["tesla", SLATE, Color(0.55, 0.65, 1.0)], "beam": ["beam", IVORY, Color(1.0, 0.3, 0.2)], "bouncer": ["bouncer", SLATE, Color(0.85, 0.4, 1.0)],
	"afterburner": ["engine", Color(0.5, 0.42, 0.36), Color(1.0, 0.5, 0.12)], "shield_booster": ["emitter", IVORY, ICE],
	"projection_array": ["projector", SLATE, Color(0.4, 0.9, 1.0)], "cloak": ["cloak", Color(0.22, 0.24, 0.3), Color(0.6, 0.5, 1.0)],
	"star_energizer": ["energizer", Color(0.75, 0.6, 0.35), Color(1.0, 0.8, 0.3)], "refinery": ["refinery", Color(0.6, 0.5, 0.38), Color(1.0, 0.45, 0.1)],
	"fabricator": ["fabricator", SLATE, AMBER], "probe_scanner": ["probe", IVORY, ICE], "salvage_rig": ["claw", Color(0.8, 0.52, 0.14), AMBER],
	# its modules (Shipyard.MODULES)
	"shield_generator": ["emitter", SLATE, Color(0.3, 0.65, 1.0)], "hull_reinforcement": ["armour", Color(0.6, 0.6, 0.62), AMBER],
	"cargo_rack": ["rack", Color(0.72, 0.48, 0.18), AMBER], "thruster_upgrade": ["engine", IVORY, ICE], "shield_cell_bank": ["cellpack", IVORY, Color(0.3, 0.65, 1.0)],
	"gimbal_mounts": ["gyro", SLATE, ICE], "heat_amplifier": ["amplifier", Color(0.45, 0.32, 0.26), Color(1.0, 0.3, 0.1)],
	"focusing_lens": ["lens", Color(0.68, 0.5, 0.26), ICE], "capacitor_bank": ["cellpack", Color(0.55, 0.38, 0.2), AMBER],
	"targeting_computer": ["computer", SLATE, AMBER], "ablative_plating": ["armour", Color(0.42, 0.34, 0.3), Color(1.0, 0.45, 0.15)],
	"reactive_armour": ["armour", Color(0.4, 0.44, 0.34), Color(1.0, 0.25, 0.12)], "heat_shield": ["armour", Color(0.2, 0.2, 0.22), Color(1.0, 0.35, 0.1)],
	"cryo_baffles": ["heatsink", Color(0.68, 0.76, 0.82), ICE], "fuel_tank": ["tank", Color(0.72, 0.5, 0.2), AMBER], "faraday_mesh": ["mesh", Color(0.75, 0.5, 0.25), Color(0.5, 0.65, 1.0)],
	# the toolbar's
	"tool:beam": ["cutter", IVORY, ICE], "tool:digger": ["drill", Color(0.8, 0.52, 0.14), AMBER], "tool:build": ["blocks", IVORY, AMBER],
	"tool:scanner": ["scanner", SLATE, ICE],
	# the spells
	"skill:lance": ["sp_lance", Color(0.9, 0.7, 0.3), Color(1.0, 0.85, 0.45)], "skill:phlox": ["sp_fire", Color(0.95, 0.3, 0.06), Color(1.0, 0.7, 0.2)],
	"skill:keraunos": ["sp_bolt", Color(0.3, 0.36, 0.48), Color(0.55, 0.8, 1.0)], "skill:chain_lightning": ["sp_chain", Color(0.35, 0.5, 0.75), Color(0.6, 0.75, 1.0)],
	"skill:aegis": ["sp_dome", Color(0.75, 0.62, 0.4), Color(0.35, 0.75, 1.0)], "skill:eidola": ["sp_eidola", Color(0.4, 0.5, 0.7), Color(0.5, 0.95, 1.0)],
	# goods (the others keep their own colours: GOODS)
	"upkit_1": ["toolkit", Color(0.66, 0.42, 0.2), AMBER], "upkit_2": ["toolkit", Color(0.55, 0.58, 0.62), ICE], "upkit_3": ["toolkit", Color(0.75, 0.6, 0.26), Color(1.0, 0.4, 0.85)],
	"machinery": ["motor", Color(0.62, 0.42, 0.2), AMBER], "electronics": ["processor", Color(0.12, 0.34, 0.24), ICE], "weapons": ["ammo", Color(0.34, 0.38, 0.3), Color(1.0, 0.35, 0.15)],
	"ammunition": ["ammo", Color(0.4, 0.36, 0.24), AMBER], "missile_crates": ["missilebox", IVORY, Color(1.0, 0.4, 0.12)],
	"processors": ["processor", Color(0.2, 0.24, 0.34), ICE], "circuit_boards": ["processor", Color(0.12, 0.36, 0.2), Color(0.5, 1.0, 0.45)],
	"automaton_brains": ["brain", Color(0.5, 0.36, 0.2), AMBER], "nav_computers": ["computer", IVORY, ICE], "med_scanners": ["scanner", IVORY, Color(0.4, 1.0, 0.6)],
	"sensor_arrays": ["dish", IVORY, AMBER], "comm_relays": ["dish", SLATE, ICE], "signal_boosters": ["amplifier", IVORY, ICE], "targeting_scopes": ["scope", Color(0.4, 0.34, 0.26), Color(1.0, 0.25, 0.12)],
	"antikythera_engines": ["gearclock", Color(0.66, 0.44, 0.18), AMBER], "reactor_coils": ["torus", Color(0.7, 0.42, 0.2), Color(1.0, 0.55, 0.16)],
	"pumps": ["pump", Color(0.3, 0.42, 0.5), ICE], "water_mills": ["waterwheel", Color(0.5, 0.38, 0.24), Color(0.62, 0.48, 0.3)],
	"bearings": ["bearing", Color(0.66, 0.67, 0.7), AMBER], "servos": ["motor", SLATE, ICE], "pistons": ["piston", Color(0.62, 0.62, 0.64), AMBER],
	"welding_rigs": ["welder", Color(0.7, 0.4, 0.14), Color(0.4, 0.75, 1.0)], "rivets": ["bolts", Color(0.6, 0.6, 0.62), AMBER], "airlocks": ["airlock", IVORY, Color(0.4, 1.0, 0.5)],
	"hull_plates": ["armour", Color(0.5, 0.52, 0.56), ICE], "girders": ["girder", Color(0.5, 0.3, 0.2), AMBER], "drill_heads": ["drillbit", Color(0.55, 0.55, 0.58), Color(0.95, 0.6, 0.2)],
	"stim_packs": ["injector", IVORY, Color(1.0, 0.35, 0.25)], "bone_knitters": ["medkit", Color(0.42, 0.5, 0.56), Color(0.4, 1.0, 0.7)],
	"holo_projectors": ["projector", SLATE, ICE], "shield_emitters": ["emitter", IVORY, Color(0.3, 0.65, 1.0)], "capacitors": ["cellpack", Color(0.62, 0.56, 0.3), Color(0.7, 1.0, 0.3)],
	"fusion_pellets": ["pellets", SLATE, AMBER], "space_mines": ["mine", Color(0.34, 0.3, 0.3), Color(1.0, 0.25, 0.12)], "grenades": ["grenade", Color(0.34, 0.4, 0.24), AMBER],
	"drone_wings": ["wings", IVORY, Color(1.0, 0.35, 0.15)], "plasma_lances": ["lance", IVORY, Color(0.85, 0.4, 1.0)], "armour_plates": ["cuirass", Color(0.56, 0.57, 0.6), AMBER],
	"tools": ["tools", Color(0.5, 0.5, 0.53), AMBER], "timber": ["timber", Color(0.78, 0.6, 0.38), Color(0.6, 0.42, 0.24)], "furniture": ["chair", Color(0.62, 0.16, 0.12), Color(0.45, 0.3, 0.17)],
	"cheese": ["cheese", Color(0.92, 0.78, 0.42), Color(0.72, 0.5, 0.2)], "marble": ["column", Color(0.8, 0.78, 0.74), AMBER], "incense": ["brazier", Color(0.6, 0.42, 0.2), Color(1.0, 0.45, 0.12)],
	"soap": ["cakes", Color(0.76, 0.74, 0.56), Color(0.5, 0.56, 0.36)], "sling_bullets": ["shot", Color(0.42, 0.43, 0.47), AMBER],
	"red_figure_vases": ["vase", Color(0.07, 0.06, 0.06), Color(0.8, 0.36, 0.14)], "pottery": ["vase", Color(0.66, 0.38, 0.22), Color(0.86, 0.74, 0.54)],
	"jewellery": ["necklace", Color(0.85, 0.66, 0.25), Color(0.3, 0.9, 0.75)], "pearls": ["pearl", Color(0.82, 0.79, 0.76), Color(0.6, 0.48, 0.46)]}

## A shape's side to the camera: [turned (degrees), looked down on (degrees)] - the others VIEW.
const VIEW := [-32.0, 22.0]
const VIEWS := {"cuirass": [-22.0, 6.0], "can": [-20.0, 12.0], "medkit": [-26.0, 20.0], "missile": [-28.0, 10.0], "computer": [-24.0, 14.0],
	"lens": [-28.0, 8.0], "eye": [-30.0, 10.0], "armour": [-24.0, 14.0], "mesh": [-24.0, 12.0], "engine": [-40.0, 14.0], "launcher": [-36.0, 16.0],
	"pulse": [-42.0, 18.0], "plasma": [-42.0, 18.0], "beam": [-42.0, 16.0], "bouncer": [-36.0, 20.0], "scope": [-40.0, 14.0], "amplifier": [-40.0, 14.0],
	"sp_lance": [-12.0, 6.0], "sp_fire": [-12.0, 6.0], "sp_bolt": [-16.0, 6.0], "sp_chain": [-10.0, 6.0], "sp_eidola": [-14.0, 16.0],
	"processor": [-28.0, 12.0], "airlock": [-28.0, 10.0], "gearclock": [-26.0, 10.0], "torus": [-30.0, 12.0], "bearing": [-30.0, 18.0], "wings": [-28.0, 34.0],
	"lance": [-14.0, 6.0], "tools": [-14.0, 6.0], "necklace": [-20.0, 10.0], "vase": [-20.0, 14.0], "column": [-26.0, 14.0], "piston": [-32.0, 14.0], "waterwheel": [-38.0, 14.0]}


static func _entry(id: String) -> Array:
	if OF.has(id):
		return OF[id]
	if Gear.is_gear(id):
		return OF.get(Gear.kind_of(id), [])
	if Hardpoints.is_weapon(id):
		var p := Hardpoints.parse(id)
		return OF.get(str(p[0]), []) if not p.is_empty() else []
	return []


## The shape item `id` is pictured as ("" - none here).
static func shape_of(id: String) -> String:
	var e := _entry(id)
	return "" if e.is_empty() else str(e[0])


static func colours_of(id: String) -> Array:
	var e := _entry(id)
	return [IVORY, AMBER] if e.is_empty() else [e[1], e[2]]


static func view_of(shape: String) -> Array:
	return VIEWS.get(shape, VIEW)


static func build(seed: int, params := {}) -> Dictionary:
	var shape := str(params.get("shape", "core"))
	if not SHAPES.has(shape):
		shape = "core"
	var M := K.start("device_" + shape, LAYERS)
	var size: Vector3 = (load("res://scripts/world/looks/device_look.gd") as GDScript).call("_" + shape)
	return {"model": K.finish(M), "size": size}


# --- helpers ------------------------------------------------------------------------------------------------------

static func _m(id: String) -> PackedStringArray:
	return PackedStringArray([id])


static func _xf(at: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(sc), at)


## A rounded box: its middle, its size, its material; turned (degrees).
static func _b(at: Vector3, size: Vector3, mat: String, r := 0.004, rot := Vector3.ZERO) -> Dictionary:
	return K.box("box", size, _xf(at, rot), {"round": r, "mats": _m(mat)} if r > 0.0 else {"mats": _m(mat)})


## A round rod from a to b.
static func _t(a: Vector3, b: Vector3, r1: float, r2: float, mat: String, seg := 12) -> Dictionary:
	return K.tube("rod", a, b, r1, r2, seg, {"mats": _m(mat)})


## A turned part: [radius, height] pairs, stood at `at`, turned.
static func _r(pts: Array, at: Vector3, mat: String, rot := Vector3.ZERO, seg := 16, sc := Vector3.ONE) -> Dictionary:
	var pr := PackedVector3Array()
	for p: Array in pts:
		pr.append(Vector3(p[0], p[1], 0.0))
	var o := K.revolve("turned", pr, Vector3.UP, seg, {"mats": _m(mat)})
	return K.place(o, _xf(at, rot, sc))


## A band round an axis: inner and outer radius, height.
static func _ring(at: Vector3, r0: float, r1: float, h: float, mat: String, rot := Vector3.ZERO, seg := 16) -> Dictionary:
	var k := minf((r1 - r0) * 0.3, h * 0.3)
	var pr := PackedVector3Array()
	for p in [[r0, -h * 0.5], [r1 - k, -h * 0.5], [r1, -h * 0.5 + k], [r1, h * 0.5 - k], [r1 - k, h * 0.5], [r0, h * 0.5], [r0, -h * 0.5]]:
		pr.append(Vector3(p[0], p[1], 0.0))
	var o := K.revolve("ring", pr, Vector3.UP, seg, {"mats": _m(mat), "caps": "open"})
	return K.place(o, _xf(at, rot))


static func _ball(at: Vector3, r: float, mat: String, sc := Vector3.ONE, res := 2) -> Dictionary:
	return K.quad_sphere("ball", r, _xf(at, Vector3.ZERO, sc), res, {"mats": _m(mat)})


## A flat piece cut to an outline (x, y), `depth` thick, standing in the XY plane at `at`.
static func _cut(pts: Array, depth: float, at: Vector3, mat: String, rot := Vector3.ZERO) -> Dictionary:
	var o := PackedVector2Array()
	for p: Array in pts:
		o.append(Vector2(p[0], p[1]))
	return K.extrude("cut", o, _xf(at, rot), depth, {"both": true, "mats": _m(mat)})


static func _pipe(path: Array, r: float, mat: String) -> Dictionary:
	var c := PackedVector2Array()
	for i in 8:
		c.append(Vector2.from_angle(TAU * i / 8.0) * r)
	return K.sweep("pipe", c, PackedVector3Array(path), {"mats": _m(mat)})


static func _around(n: int, r: float, y: float, turn := 0.0) -> Array:   # ([place, degrees round Y])
	var out := []
	for i in n:
		var a := TAU * i / n + turn
		out.append([Vector3(cos(a) * r, y, sin(a) * r), -rad_to_deg(a)])
	return out


# --- kits, cans, missiles ------------------------------------------------------------------------------------------

## A case: ribs round it, a lit cross on its face, a carrying handle, two latches.
static func _medkit() -> Vector3:
	_b(Vector3(0, 0.09, 0), Vector3(0.26, 0.17, 0.1), T, 0.018)
	for x in [-0.1, 0.1]:
		_b(Vector3(x, 0.09, 0), Vector3(0.024, 0.18, 0.11), DARK, 0.006)
	_b(Vector3(0, 0.125, 0), Vector3(0.264, 0.006, 0.104), DARK, 0.002)
	_r([[0, -0.006], [0.054, -0.006], [0.054, 0.004], [0.048, 0.007], [0, 0.007]], Vector3(0, 0.078, 0.05), DARK, Vector3(90, 0, 0))
	_b(Vector3(0, 0.078, 0.058), Vector3(0.07, 0.022, 0.008), GLOW, 0.003)
	_b(Vector3(0, 0.078, 0.058), Vector3(0.022, 0.07, 0.009), GLOW, 0.003)
	_pipe([Vector3(-0.055, 0.17, 0), Vector3(-0.052, 0.2, 0), Vector3(-0.03, 0.212, 0), Vector3(0.03, 0.212, 0), Vector3(0.052, 0.2, 0), Vector3(0.055, 0.17, 0)], 0.008, STEEL)
	for x in [-0.1, 0.1]:
		_b(Vector3(x, 0.125, 0.056), Vector3(0.018, 0.026, 0.008), GOLD, 0.002)
	return Vector3(0.27, 0.22, 0.12)


## A drink's can: its shoulders, its rims, a lit band, the tab.
static func _can() -> Vector3:
	_r([[0, 0.004], [0.042, 0.004], [0.05, 0.016], [0.05, 0.15], [0.042, 0.168], [0, 0.168]], Vector3.ZERO, TM)
	_ring(Vector3(0, 0.006, 0), 0.034, 0.045, 0.012, STEEL)
	_ring(Vector3(0, 0.17, 0), 0.036, 0.044, 0.008, STEEL)
	_r([[0, 0.0], [0.037, 0.0], [0.037, 0.003], [0, 0.003]], Vector3(0, 0.166, 0), STEEL)
	_ring(Vector3(0, 0.1, 0), 0.049, 0.0515, 0.01, GLOW)
	_ring(Vector3(0, 0.055, 0), 0.049, 0.0512, 0.03, T2)
	_b(Vector3(0, 0.174, 0.008), Vector3(0.014, 0.003, 0.028), GOLD, 0.001)
	return Vector3(0.1, 0.18, 0.1)


## A missile: its body, a pointed seeker with a lit eye, four fins fore and aft, the nozzle.
static func _missile() -> Vector3:
	var up := Vector3(0, 0, -52)
	var at := Vector3(0, 0.13, 0)
	var B := Basis.from_euler(up * PI / 180.0)
	_r([[0, -0.13], [0.03, -0.13], [0.03, 0.09], [0.026, 0.115], [0.014, 0.15], [0.004, 0.17], [0, 0.17]], at, TM, up)
	for y in [-0.06, 0.03]:
		_ring(at + B * Vector3(0, y, 0), 0.028, 0.0325, 0.012 if y < 0 else 0.02, T2 if y > 0 else DARK, up)
	_ring(at + B * Vector3(0, 0.094, 0), 0.024, 0.031, 0.006, GLOW, up)
	_r([[0, -0.03], [0.026, -0.03], [0.018, 0.0], [0, 0.0]], at + B * Vector3(0, -0.13, 0), DARK, up)
	_ball(at + B * Vector3(0, -0.158, 0), 0.017, GLOW)
	for k in 4:
		var q := Basis(B * Vector3.UP, PI * 0.5 * k + PI * 0.25) * B
		for f in [[[0.026, -0.125], [0.075, -0.14], [0.075, -0.1], [0.026, -0.045]], [[0.026, 0.02], [0.052, 0.012], [0.052, 0.03], [0.026, 0.06]]]:
			var o := PackedVector2Array()
			for p: Array in f:
				o.append(Vector2(p[0], p[1]))
			K.extrude("fin", o, Transform3D(q, at), 0.005, {"both": true, "mats": _m(T2)})
	return Vector3(0.3, 0.26, 0.12)


# --- the automaton's ----------------------------------------------------------------------------------------------

## A long sight: its tube stepped, a lit lens, turrets on it, its clamp.
static func _scope() -> Vector3:
	var y := 0.085
	_r([[0, -0.15], [0.026, -0.15], [0.026, -0.1], [0.018, -0.085], [0.018, 0.05], [0.034, 0.08], [0.034, 0.145], [0.03, 0.15], [0, 0.15]], Vector3(0, y, 0), TM, Vector3(90, 0, 0))
	_ring(Vector3(0, y, 0.148), 0.026, 0.037, 0.014, DARK, Vector3(90, 0, 0))
	_ball(Vector3(0, y, 0.142), 0.027, GLOW, Vector3(1, 1, 0.4))
	_ring(Vector3(0, y, -0.12), 0.024, 0.029, 0.02, DARK, Vector3(90, 0, 0))
	for z in [-0.06, 0.03]:
		_ring(Vector3(0, y, z), 0.016, 0.024, 0.02, DARK, Vector3(90, 0, 0))
		_b(Vector3(0, 0.045, z), Vector3(0.022, 0.05, 0.02), DARK, 0.003)
	_b(Vector3(0, 0.016, -0.015), Vector3(0.036, 0.02, 0.16), T, 0.005)
	_t(Vector3(0, y + 0.012, -0.015), Vector3(0, y + 0.042, -0.015), 0.016, 0.014, GOLD)
	_t(Vector3(0.012, y, -0.015), Vector3(0.042, y, -0.015), 0.014, 0.012, GOLD)
	return Vector3(0.09, 0.13, 0.31)


## An amplifier: lit rods in a cage of cooling rings, its two collars.
static func _amplifier() -> Vector3:
	var y := 0.06
	for z in [-0.12, 0.12]:
		_r([[0, -0.02], [0.05, -0.02], [0.056, -0.01], [0.056, 0.012], [0.046, 0.022], [0, 0.022]], Vector3(0, y, z), TM, Vector3(90.0 if z > 0 else -90.0, 0, 0))
	_t(Vector3(0, y, -0.11), Vector3(0, y, 0.11), 0.022, 0.022, GLOW)
	for i in 7:
		_ring(Vector3(0, y, -0.078 + i * 0.026), 0.02, 0.046, 0.009, T if i % 2 else GOLD, Vector3(90, 0, 0))
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var d := Vector3(cos(a), sin(a), 0) * 0.05
		_t(Vector3(0, y, -0.12) + d, Vector3(0, y, 0.12) + d, 0.006, 0.006, STEEL, 8)
	_t(Vector3(0, y, 0.13), Vector3(0, y, 0.17), 0.02, 0.016, DARK)
	return Vector3(0.12, 0.12, 0.31)


## A bank of cells: three cans with lit crowns on a base, their strap and leads.
static func _cellpack() -> Vector3:
	_b(Vector3(0, 0.016, 0), Vector3(0.24, 0.03, 0.1), DARK, 0.008)
	for i in 3:
		var x: float = (i - 1) * 0.074
		_r([[0, 0.03], [0.033, 0.03], [0.033, 0.15], [0.028, 0.158], [0, 0.158]], Vector3(x, 0, 0), TM)
		_ring(Vector3(x, 0.125, 0), 0.031, 0.036, 0.014, GLOW)
		_r([[0, 0], [0.024, 0], [0.018, 0.016], [0, 0.016]], Vector3(x, 0.158, 0), GOLD)
		_b(Vector3(x, 0.075, 0.033), Vector3(0.022, 0.05, 0.004), GLOW, 0.001)
	_b(Vector3(0, 0.095, 0), Vector3(0.228, 0.014, 0.076), DARK, 0.004)
	_pipe([Vector3(-0.074, 0.17, 0), Vector3(-0.06, 0.192, 0), Vector3(-0.014, 0.192, 0), Vector3(0, 0.17, 0)], 0.005, BRASS)
	_pipe([Vector3(0, 0.17, 0), Vector3(0.014, 0.192, 0), Vector3(0.06, 0.192, 0), Vector3(0.074, 0.17, 0)], 0.005, BRASS)
	return Vector3(0.24, 0.2, 0.1)


## A gyroscope: a lit ball spinning in three rings, on its foot.
static func _gyro() -> Vector3:
	var c := Vector3(0, 0.14, 0)
	_ring(c, 0.105, 0.12, 0.016, TM, Vector3(90, 0, 0), 20)
	_ring(c, 0.083, 0.097, 0.014, GOLD, Vector3(68, 38, 0), 20)
	_ring(c, 0.062, 0.075, 0.012, T, Vector3(24, -30, 12), 20)
	_ball(c, 0.036, GLOW)
	_ring(c, 0.034, 0.05, 0.012, DARK, Vector3(8, 0, 18))
	_t(c + Vector3(0, -0.1, 0), Vector3(0, 0.014, 0), 0.012, 0.02, DARK)
	_r([[0, 0], [0.07, 0], [0.07, 0.01], [0.05, 0.02], [0, 0.02]], Vector3.ZERO, DARK)
	for x in [-1.0, 1.0]:
		_t(c + Vector3(0.09 * x, 0, 0), c + Vector3(0.13 * x, 0, 0), 0.01, 0.01, STEEL, 8)
	return Vector3(0.26, 0.27, 0.24)


## A breastplate: the chest over a banded waist, shoulder plates, the collar, a lit roundel, its edges in gold.
static func _cuirass() -> Vector3:
	var fl := Vector3(1, 1, 0.62)
	_r([[0, 0.0], [0.092, 0.0], [0.084, 0.03], [0.086, 0.07], [0.112, 0.13], [0.122, 0.18], [0.108, 0.222], [0.06, 0.244], [0, 0.244]], Vector3.ZERO, TM, Vector3.ZERO, 20, fl)
	for y in [0.018, 0.05]:
		var o := _ring(Vector3.ZERO, 0.08, 0.094, 0.016, DARK, Vector3.ZERO, 20)
		K.place(o, _xf(Vector3(0, y, 0), Vector3.ZERO, fl))
	for s in [-1.0, 1.0]:
		_b(Vector3(0.047 * s, 0.17, 0.062), Vector3(0.088, 0.07, 0.03), TM, 0.012, Vector3(-6, 20.0 * s, -5.0 * s))
		_ball(Vector3(0.13 * s, 0.205, 0), 0.05, T, Vector3(0.86, 0.72, 1.0))
		_ring(Vector3(0.142 * s, 0.186, 0), 0.036, 0.048, 0.01, GOLD, Vector3(0, 0, 24.0 * s))
		for k in 2:
			_b(Vector3(0.026 * s, 0.112 - k * 0.032, 0.064 - k * 0.006), Vector3(0.042, 0.026, 0.016), TM, 0.006, Vector3(-10, 12.0 * s, 0))
	var col := _ring(Vector3.ZERO, 0.046, 0.062, 0.026, GOLD)
	K.place(col, _xf(Vector3(0, 0.25, 0), Vector3.ZERO, Vector3(1, 1, 0.8)))
	_r([[0, 0], [0.026, 0], [0.026, 0.008], [0, 0.008]], Vector3(0, 0.168, 0.074), DARK, Vector3(90, 0, 0))
	_r([[0, 0], [0.018, 0], [0.014, 0.007], [0, 0.007]], Vector3(0, 0.168, 0.081), GLOW, Vector3(90, 0, 0))
	return Vector3(0.34, 0.27, 0.16)


## A reactor's heart: a lit ball between two caps, three ribs bent round it, bolts.
static func _core() -> Vector3:
	var c := Vector3(0, 0.13, 0)
	_ball(c, 0.062, GLOW)
	for s in [-1.0, 1.0]:
		_r([[0, 0.112], [0.05, 0.112], [0.066, 0.1], [0.07, 0.078], [0.052, 0.056], [0, 0.056]], c, TM, Vector3(0, 0, 0 if s > 0 else 180))
		_ring(c + Vector3(0, 0.082 * s, 0), 0.066, 0.076, 0.014, GOLD)
	for e in _around(5, 0.0, 0, 0.4):
		var q := Basis(Vector3.UP, deg_to_rad(float(e[1])))
		_pipe([c + q * Vector3(0.062, -0.08, 0), c + q * Vector3(0.09, -0.045, 0), c + q * Vector3(0.1, 0, 0), c + q * Vector3(0.09, 0.045, 0), c + q * Vector3(0.062, 0.08, 0)], 0.0085, DARK)
	_ring(c, 0.094, 0.108, 0.016, T, Vector3.ZERO, 20)
	_r([[0, 0], [0.062, 0], [0.056, 0.016], [0, 0.016]], Vector3.ZERO, DARK)
	return Vector3(0.22, 0.25, 0.22)


## An injector: a lit vial in a frame, the plunger, the needle.
static func _injector() -> Vector3:
	var up := Vector3(0, 0, -48)
	var at := Vector3(0, 0.13, 0)
	var B := Basis.from_euler(up * PI / 180.0)
	_r([[0, -0.06], [0.026, -0.06], [0.026, 0.055], [0, 0.055]], at, GLOW, up)
	for y in [-0.068, 0.062]:
		_r([[0, -0.012], [0.036, -0.012], [0.036, 0.012], [0, 0.012]], at + B * Vector3(0, y, 0), TM, up)
	for k in 3:
		var d := Basis(Vector3.UP, TAU * k / 3.0 + 0.5) * Vector3(0.031, 0, 0)
		_t(at + B * (d + Vector3(0, -0.06, 0)), at + B * (d + Vector3(0, 0.06, 0)), 0.005, 0.005, STEEL, 8)
	_t(at + B * Vector3(0, -0.08, 0), at + B * Vector3(0, -0.12, 0), 0.012, 0.012, STEEL)
	_r([[0, -0.007], [0.032, -0.007], [0.032, 0.007], [0, 0.007]], at + B * Vector3(0, -0.126, 0), DARK, up)
	_r([[0, 0.0], [0.022, 0.0], [0.01, 0.026], [0.003, 0.034], [0.0022, 0.09], [0, 0.09]], at + B * Vector3(0, 0.074, 0), STEEL, up)
	_b(at + B * Vector3(0, -0.02, 0.03), Vector3(0.02, 0.05, 0.012), T, 0.003, up)
	return Vector3(0.28, 0.27, 0.08)


## A heat sink: a block of fins, a lit pipe looped through them.
static func _heatsink() -> Vector3:
	_b(Vector3(0, 0.014, 0), Vector3(0.22, 0.026, 0.14), DARK, 0.006)
	for i in 9:
		_b(Vector3(-0.092 + i * 0.023, 0.075, 0), Vector3(0.009, 0.1, 0.13), TM, 0.003)
	for z in [-0.035, 0.035]:
		_t(Vector3(-0.125, 0.08, z), Vector3(0.125, 0.08, z), 0.011, 0.011, GLOW)
	for x in [-0.128, 0.128]:
		_pipe([Vector3(x, 0.08, -0.035), Vector3(x * 1.14, 0.08, -0.02), Vector3(x * 1.14, 0.08, 0.02), Vector3(x, 0.08, 0.035)], 0.013, BRASS)
	return Vector3(0.3, 0.13, 0.15)


## A lining: three quilted sheets, one on another, a lit seam between.
static func _lining() -> Vector3:
	for k in 3:
		var y := 0.02 + k * 0.034
		var tw := (k - 1) * 9.0
		_b(Vector3(0, y, 0), Vector3(0.22, 0.02, 0.17), TM if k != 1 else T, 0.009, Vector3(0, tw, 0))
		if k < 2:
			_b(Vector3(0, y + 0.017, 0), Vector3(0.19, 0.01, 0.14), GLOW, 0.003, Vector3(0, tw + 4.0, 0))
	var top := Basis(Vector3.UP, deg_to_rad(9.0))
	for i in 3:
		for j in 2:
			var p := top * Vector3((i - 1) * 0.064, 0.0, (j - 0.5) * 0.074)
			_b(Vector3(p.x, 0.1, p.z), Vector3(0.056, 0.014, 0.064), TM, 0.0065, Vector3(0, 9, 0))
	return Vector3(0.25, 0.11, 0.21)


## A targeting eye: a ball in its yoke, the iris in rings, lit.
static func _eye() -> Vector3:
	var c := Vector3(0, 0.12, 0)
	_ball(c, 0.082, TM)
	_ring(c + Vector3(0, 0, 0.056), 0.04, 0.066, 0.03, DARK, Vector3(90, 0, 0))
	_ring(c + Vector3(0, 0, 0.07), 0.034, 0.044, 0.018, GOLD, Vector3(90, 0, 0))
	_ball(c + Vector3(0, 0, 0.056), 0.034, GLOW, Vector3(1, 1, 0.7))
	for s in [-1.0, 1.0]:
		_r([[0, 0], [0.036, 0], [0.03, 0.018], [0, 0.018]], c + Vector3(0.076 * s, 0, 0), DARK, Vector3(0, 0, -90.0 * s))
		_b(Vector3(0.1 * s, 0.07, 0), Vector3(0.016, 0.14, 0.036), T, 0.005)
	_b(Vector3(0, 0.012, 0), Vector3(0.22, 0.024, 0.07), T, 0.007)
	_t(c + Vector3(0.03, 0.07, -0.02), c + Vector3(0.05, 0.13, -0.03), 0.004, 0.002, STEEL, 8)
	return Vector3(0.23, 0.25, 0.17)


## A length of frame: three beams braced across, end plates, a lit strip.
static func _truss() -> Vector3:
	var ps := [Vector3(-0.05, 0.03, 0.045), Vector3(0.05, 0.03, 0.045), Vector3(0, 0.12, -0.03)]
	var L := 0.13
	for p: Vector3 in ps:
		var q := Vector3(p.z, p.y, p.x)
		_t(Vector3(-L, q.y, q.z), Vector3(L, q.y, q.z), 0.014, 0.014, TM)
	for i in 4:
		var x: float = -L + (i + 0.5) * L * 0.5
		var s := 1.0 if i % 2 else -1.0
		for k in 3:
			var a := Vector3(ps[k].z, ps[k].y, ps[k].x)
			var b := Vector3(ps[(k + 1) % 3].z, ps[(k + 1) % 3].y, ps[(k + 1) % 3].x)
			_t(Vector3(x - 0.03 * s, a.y, a.z), Vector3(x + 0.03 * s, b.y, b.z), 0.007, 0.007, GOLD, 8)
	for x in [-L, L]:
		_cut([[-0.075, 0.0], [0.075, 0.0], [0.075, 0.05], [0.03, 0.15], [-0.03, 0.15], [-0.075, 0.05]], 0.014, Vector3(x, 0.0, 0.005), DARK, Vector3(0, 90, 0))
	_b(Vector3(0, 0.03, 0.062), Vector3(0.2, 0.01, 0.006), GLOW, 0.002)
	return Vector3(0.28, 0.15, 0.16)


# --- your ship's guns ----------------------------------------------------------------------------------------------

## A gun's mount: a ring on the hull, the turning head, its cheeks.
static func _mount(w := 0.13, h := 0.07) -> void:
	_r([[0, 0], [0.105, 0], [0.105, 0.012], [0.088, 0.024], [0, 0.024]], Vector3(0, 0, -0.03), DARK)
	_ring(Vector3(0, 0.03, -0.03), 0.06, 0.08, 0.012, GOLD)
	_b(Vector3(0, 0.036 + h * 0.5, -0.04), Vector3(w, h, 0.13), T, 0.014)
	for s in [-1.0, 1.0]:
		_b(Vector3((w * 0.5 + 0.008) * s, 0.04 + h * 0.45, -0.04), Vector3(0.018, h * 0.7, 0.09), TM, 0.006)


## Twin pulse cannons: their barrels stepped, slotted jackets, lit muzzles.
static func _pulse() -> Vector3:
	_mount()
	for s in [-1.0, 1.0]:
		var x: float = 0.034 * s
		_r([[0, 0], [0.024, 0], [0.024, 0.06], [0.016, 0.07], [0.016, 0.15], [0.021, 0.155], [0.021, 0.185], [0, 0.185]], Vector3(x, 0.078, 0.015), TM, Vector3(90, 0, 0))
		_ring(Vector3(x, 0.078, 0.2), 0.01, 0.019, 0.014, GLOW, Vector3(90, 0, 0), 12)
		for k in 3:
			_ring(Vector3(x, 0.078, 0.098 + k * 0.02), 0.014, 0.02, 0.007, DARK, Vector3(90, 0, 0), 12)
	_b(Vector3(0, 0.116, -0.03), Vector3(0.05, 0.02, 0.08), DARK, 0.006)
	_b(Vector3(0, 0.127, -0.03), Vector3(0.016, 0.005, 0.06), GLOW, 0.002)
	return Vector3(0.21, 0.13, 0.35)


## A plasma cannon: one fat barrel, lit coils round it, a bottle of plasma over the breech.
static func _plasma() -> Vector3:
	_mount(0.13, 0.066)
	var y := 0.082
	_r([[0, 0], [0.044, 0], [0.044, 0.04], [0.03, 0.055], [0.03, 0.14], [0.046, 0.16], [0.05, 0.19], [0.038, 0.194], [0, 0.17]], Vector3(0, y, 0.015), TM, Vector3(90, 0, 0))
	for k in 3:
		_ring(Vector3(0, y, 0.084 + k * 0.026), 0.028, 0.043, 0.013, GLOW, Vector3(90, 0, 0))
	_ball(Vector3(0, y, 0.195), 0.034, GLOW, Vector3(1, 1, 0.6))
	_ball(Vector3(0, 0.128, -0.045), 0.034, GLOW)
	for z in [-0.075, -0.015]:
		_ring(Vector3(0, 0.122, z), 0.018, 0.036, 0.014, DARK, Vector3(90, 0, 0))
	return Vector3(0.21, 0.165, 0.36)


## A missile launcher: a box of six tubes, a head in each, tilted up on its yoke.
static func _launcher() -> Vector3:
	_mount(0.09, 0.05)
	var q := _xf(Vector3(0, 0.13, 0.0), Vector3(-16, 0, 0))
	K.box("pod", Vector3(0.2, 0.13, 0.2), q, {"round": 0.012, "mats": _m(T)})
	K.box("band", Vector3(0.206, 0.136, 0.03), q * _xf(Vector3(0, 0, -0.05)), {"round": 0.006, "mats": _m(DARK)})
	for i in 3:
		for j in 2:
			var p := Vector3((i - 1) * 0.06, (j - 0.5) * 0.058, 0.1)
			K.place(_ring(Vector3.ZERO, 0.02, 0.0275, 0.02, DARK, Vector3.ZERO, 12), q * _xf(p, Vector3(90, 0, 0)))
			var pr := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.019, 0, 0), Vector3(0.014, 0.016, 0), Vector3(0.004, 0.03, 0), Vector3(0, 0.03, 0)])
			K.place(K.revolve("head", pr, Vector3.UP, 12, {"mats": _m(GLOW)}), q * _xf(p - Vector3(0, 0, 0.012), Vector3(90, 0, 0)))
	return Vector3(0.22, 0.22, 0.26)


## A lightning emitter: a wound column, a ball held in three prongs.
static func _tesla() -> Vector3:
	_r([[0, 0], [0.09, 0], [0.09, 0.014], [0.07, 0.03], [0, 0.03]], Vector3.ZERO, DARK)
	_r([[0, 0.03], [0.045, 0.03], [0.03, 0.15], [0, 0.15]], Vector3.ZERO, TM)
	for k in 5:
		_ring(Vector3(0, 0.045 + k * 0.021, 0), 0.026, 0.056 - k * 0.0035, 0.01, BRASS)
	_ball(Vector3(0, 0.2, 0), 0.042, GLOW)
	for e in _around(3, 0.0, 0, 0.5):
		var q := Basis(Vector3.UP, deg_to_rad(float(e[1])))
		_pipe([q * Vector3(0.03, 0.145, 0), q * Vector3(0.066, 0.165, 0), q * Vector3(0.072, 0.205, 0), q * Vector3(0.05, 0.25, 0)], 0.008, STEEL)
	_ring(Vector3(0, 0.15, 0), 0.028, 0.044, 0.014, GOLD)
	return Vector3(0.19, 0.26, 0.19)


## A beam emitter: a long lens barrel between two rails, its crystal lit.
static func _beam() -> Vector3:
	_mount(0.12, 0.06)
	var y := 0.085
	_t(Vector3(0, y, 0.0), Vector3(0, y, 0.2), 0.014, 0.014, GLOW)
	for s in [-1.0, 1.0]:
		_b(Vector3(0.03 * s, y, 0.1), Vector3(0.014, 0.036, 0.22), TM, 0.005)
	for z in [0.05, 0.12, 0.19]:
		_ring(Vector3(0, y, z), 0.018, 0.028, 0.012, GOLD, Vector3(90, 0, 0), 12)
	_ball(Vector3(0, y, 0.215), 0.02, GLOW, Vector3(1, 1, 1.5))
	_r([[0, 0], [0.034, 0], [0.026, 0.05], [0, 0.05]], Vector3(0, y + 0.03, -0.05), DARK, Vector3(-70, 0, 0))
	return Vector3(0.21, 0.13, 0.36)


## A bouncer: a wide-mouthed mortar, its ball of plasma in the mouth.
static func _bouncer() -> Vector3:
	_mount(0.11, 0.05)
	var up := Vector3(52, 0, 0)
	var at := Vector3(0, 0.09, 0.0)
	var B := Basis.from_euler(up * PI / 180.0)
	_r([[0, -0.05], [0.04, -0.05], [0.052, -0.03], [0.05, 0.03], [0.072, 0.075], [0.076, 0.1], [0.06, 0.102], [0, 0.07]], at, TM, up)
	_ring(at + B * Vector3(0, 0.03, 0), 0.046, 0.062, 0.014, GOLD, up)
	_ring(at + B * Vector3(0, 0.1, 0), 0.06, 0.08, 0.012, DARK, up)
	_ball(at + B * Vector3(0, 0.105, 0), 0.052, GLOW)
	return Vector3(0.21, 0.24, 0.3)


# --- its systems ---------------------------------------------------------------------------------------------------

## A thruster: a bell lit within, its throat, the pumps and pipes round it.
static func _engine() -> Vector3:
	var y := 0.1
	var fwd := Vector3(90, 0, 0)
	_r([[0.034, 0.0], [0.046, 0.03], [0.07, 0.07], [0.086, 0.125], [0.079, 0.127], [0.063, 0.075], [0.04, 0.034], [0.03, 0.004], [0.0, 0.004]], Vector3(0, y, 0.02), TM, fwd, 20)
	_ring(Vector3(0, y, 0.147), 0.077, 0.092, 0.014, GOLD, fwd, 20)
	_ball(Vector3(0, y, 0.06), 0.042, GLOW, Vector3(1, 1, 1.2))
	_r([[0, 0], [0.05, 0], [0.066, 0.02], [0.066, 0.1], [0.046, 0.12], [0, 0.12]], Vector3(0, y, -0.11), T, fwd)
	_ring(Vector3(0, y, -0.05), 0.062, 0.076, 0.02, DARK, fwd)
	for e in [40.0, 140.0, 270.0]:
		var d := Vector3(cos(deg_to_rad(e)), sin(deg_to_rad(e)), 0)
		_pipe([Vector3(0, y, -0.09) + d * 0.066, Vector3(0, y, -0.05) + d * 0.088, Vector3(0, y, 0.02) + d * 0.082, Vector3(0, y, 0.062) + d * 0.058], 0.009, BRASS)
	return Vector3(0.19, 0.2, 0.28)


## A shield emitter: a lit pearl over a dished foot, held by three curved arms.
static func _emitter() -> Vector3:
	_r([[0, 0], [0.1, 0], [0.104, 0.014], [0.08, 0.034], [0.04, 0.044], [0, 0.044]], Vector3.ZERO, TM, Vector3.ZERO, 20)
	_ring(Vector3(0, 0.03, 0), 0.07, 0.09, 0.012, GLOW, Vector3.ZERO, 20)
	_ball(Vector3(0, 0.14, 0), 0.05, GLOW)
	_ring(Vector3(0, 0.14, 0), 0.056, 0.068, 0.012, GOLD, Vector3(18, 0, 12), 20)
	for e in _around(3, 0.0, 0, 0.52):
		var q := Basis(Vector3.UP, deg_to_rad(float(e[1])))
		_pipe([q * Vector3(0.082, 0.02, 0), q * Vector3(0.112, 0.08, 0), q * Vector3(0.108, 0.15, 0), q * Vector3(0.076, 0.206, 0), q * Vector3(0.05, 0.222, 0)], 0.011, T)
		_ball(q * Vector3(0.05, 0.222, 0), 0.014, STEEL, Vector3.ONE, 1)
	_t(Vector3(0, 0.04, 0), Vector3(0, 0.092, 0), 0.022, 0.012, DARK)
	return Vector3(0.23, 0.24, 0.23)


## A projector: a drum with a lens up, over it a ship of light.
static func _projector() -> Vector3:
	_r([[0, 0], [0.09, 0], [0.096, 0.02], [0.09, 0.05], [0.064, 0.064], [0, 0.064]], Vector3.ZERO, TM, Vector3.ZERO, 20)
	_ring(Vector3(0, 0.066, 0), 0.034, 0.056, 0.014, GOLD)
	_ball(Vector3(0, 0.066, 0), 0.034, GLOW, Vector3(1, 0.5, 1))
	for e in _around(4, 0.09, 0.03, PI * 0.25):
		_b(e[0], Vector3(0.02, 0.036, 0.03), DARK, 0.004, Vector3(0, e[1], 0))
	for s in [-1.0, 1.0]:
		var x: float = 0.052 * s
		_cut([[0.0, 0.07], [0.016, 0.012], [0.05, -0.03], [0.016, -0.03], [0.0, -0.042], [-0.016, -0.03], [-0.05, -0.03], [-0.016, 0.012]], 0.012,
			Vector3(x, 0.17 + 0.03 * s, 0.02 * s), GLOW, Vector3(-58, 0, 0))
	return Vector3(0.22, 0.25, 0.2)


## A cloak: a dark faceted jewel half sunk in a split shell of plates.
static func _cloak() -> Vector3:
	var c := Vector3(0, 0.13, 0)
	_ball(c, 0.06, GLOW)
	for e in _around(6, 0.082, 0.13, 0.2):
		for s in [-1.0, 1.0]:
			_b((e[0] as Vector3) * Vector3(0.86, 1, 0.86) + Vector3(0, 0.044 * s, 0), Vector3(0.02, 0.07, 0.07), TM, 0.006, Vector3(0, e[1], 28.0 * s))
	for s in [-1.0, 1.0]:
		_r([[0, 0.084], [0.04, 0.084], [0.05, 0.096], [0.03, 0.114], [0, 0.114]], c, DARK, Vector3(0, 0, 0 if s > 0 else 180))
	_r([[0, 0], [0.056, 0], [0.05, 0.016], [0, 0.016]], Vector3.ZERO, DARK)
	return Vector3(0.21, 0.245, 0.21)


## A star energizer: a small sun over a dish of petals.
static func _energizer() -> Vector3:
	_r([[0, 0], [0.05, 0], [0.04, 0.02], [0.018, 0.04], [0.018, 0.07], [0, 0.07]], Vector3.ZERO, DARK)
	for e in _around(8, 0.075, 0.1, 0.0):
		_petal(e[0], float(e[1]), GOLD)
	_ball(Vector3(0, 0.155, 0), 0.044, GLOW)
	_ring(Vector3(0, 0.155, 0), 0.054, 0.064, 0.01, T, Vector3(20, 0, 14), 20)
	_ball(Vector3(0, 0.082, 0), 0.03, DARK, Vector3(1, 0.6, 1))
	return Vector3(0.27, 0.2, 0.27)


static func _petal(at: Vector3, turn: float, mat: String) -> void:
	_b(at, Vector3(0.1, 0.01, 0.044), mat, 0.004, Vector3(0, turn, 28))
	_b(at + Vector3(0, 0.006, 0), Vector3(0.07, 0.008, 0.008), GLOW, 0.002, Vector3(0, turn, 28))


## A refinery: a hopper into a furnace with a lit door, a column, the pipes between.
static func _refinery() -> Vector3:
	_b(Vector3(0, 0.012, 0), Vector3(0.28, 0.022, 0.16), DARK, 0.005)
	_b(Vector3(-0.055, 0.075, 0), Vector3(0.13, 0.11, 0.13), T, 0.014)
	_b(Vector3(-0.055, 0.066, 0.064), Vector3(0.07, 0.05, 0.012), DARK, 0.005)
	_b(Vector3(-0.055, 0.066, 0.071), Vector3(0.052, 0.032, 0.006), GLOW, 0.002)
	_r([[0, 0], [0.026, 0], [0.066, 0.055], [0.07, 0.066], [0.058, 0.064], [0, 0.03]], Vector3(-0.055, 0.128, 0), TM)
	_r([[0, 0.02], [0.044, 0.02], [0.044, 0.17], [0.032, 0.19], [0, 0.196]], Vector3(0.078, 0, -0.01), TM)
	for y in [0.06, 0.11, 0.155]:
		_ring(Vector3(0.078, y, -0.01), 0.042, 0.05, 0.01, GOLD)
	_pipe([Vector3(-0.01, 0.12, -0.03), Vector3(0.02, 0.15, -0.03), Vector3(0.03, 0.15, -0.02), Vector3(0.05, 0.14, -0.01)], 0.011, BRASS)
	_t(Vector3(0.078, 0.19, -0.01), Vector3(0.078, 0.23, -0.01), 0.011, 0.014, DARK)
	_b(Vector3(0.078, 0.085, 0.036), Vector3(0.014, 0.09, 0.006), GLOW, 0.002)
	return Vector3(0.29, 0.23, 0.17)


## A fabricator: an open frame, its head on a rail, a part growing on the bed.
static func _fabricator() -> Vector3:
	_b(Vector3(0, 0.02, 0), Vector3(0.23, 0.04, 0.19), T, 0.01)
	for x in [-0.1, 0.1]:
		for z in [-0.08, 0.08]:
			_b(Vector3(x, 0.12, z), Vector3(0.018, 0.17, 0.018), TM, 0.004)
	_b(Vector3(0, 0.212, 0), Vector3(0.23, 0.022, 0.19), T, 0.008)
	_b(Vector3(0, 0.165, 0.0), Vector3(0.2, 0.012, 0.012), STEEL, 0.003)
	_b(Vector3(0.02, 0.158, 0.0), Vector3(0.044, 0.036, 0.044), DARK, 0.006)
	_r([[0, 0.0], [0.004, 0.0], [0.014, 0.022], [0, 0.022]], Vector3(0.02, 0.12, 0), GOLD)
	_r([[0, 0], [0.056, 0], [0.056, 0.007], [0, 0.007]], Vector3(0, 0.04, 0), DARK)
	_r([[0, 0], [0.036, 0], [0.036, 0.014], [0.026, 0.02], [0.026, 0.05], [0.03, 0.058], [0, 0.058]], Vector3(0, 0.047, 0), GLOW)
	_b(Vector3(0, 0.022, 0.096), Vector3(0.12, 0.012, 0.004), GLOW, 0.001)
	return Vector3(0.24, 0.225, 0.2)


## A probe: a drum with a dish, two panels out on arms, its aerial.
static func _probe() -> Vector3:
	var c := Vector3(0, 0.12, 0)
	_r([[0, -0.06], [0.03, -0.06], [0.046, -0.044], [0.046, 0.04], [0.034, 0.058], [0, 0.058]], c, TM)
	_ring(c, 0.044, 0.051, 0.022, GOLD)
	for s in [-1.0, 1.0]:
		_t(c + Vector3(0.045 * s, 0, 0), c + Vector3(0.08 * s, 0, 0), 0.006, 0.006, STEEL, 8)
		_b(c + Vector3(0.13 * s, 0, 0), Vector3(0.1, 0.078, 0.008), DARK, 0.002, Vector3(-18, 0, 0))
		for i in 3:
			for j in 2:
				var p := Vector3((0.099 + i * 0.031) * s, (j - 0.5) * 0.035, 0.0055)
				_b(c + Basis(Vector3.RIGHT, deg_to_rad(-18.0)) * p, Vector3(0.026, 0.03, 0.004), GLOW, 0.001, Vector3(-18, 0, 0))
	_r([[0, 0.0], [0.014, 0.0], [0.05, 0.026], [0.054, 0.034], [0.046, 0.03], [0, 0.01]], c + Vector3(0, 0.062, 0), T, Vector3(24, 0, 0))
	_t(c + Vector3(0, 0.07, 0.004), c + Vector3(0, 0.112, 0.022), 0.003, 0.003, STEEL, 8)
	_ball(c + Vector3(0, 0.114, 0.023), 0.009, GLOW, Vector3.ONE, 1)
	_ball(c + Vector3(0, -0.02, 0.043), 0.014, GLOW, Vector3(1, 1, 0.6), 1)
	_r([[0, 0], [0.018, 0], [0.028, -0.024], [0, -0.024]], c + Vector3(0, -0.06, 0), DARK)
	return Vector3(0.37, 0.24, 0.12)


## A salvage claw: a jointed arm, three hooked fingers round a lit cutter.
static func _claw() -> Vector3:
	_r([[0, 0], [0.062, 0], [0.062, 0.018], [0.046, 0.03], [0, 0.03]], Vector3(-0.09, 0, 0), DARK)
	var a := Vector3(-0.09, 0.05, 0)
	var b := Vector3(-0.04, 0.19, 0)
	var c := Vector3(0.07, 0.17, 0)
	for p in [a, b, c]:
		_r([[0, -0.024], [0.026, -0.024], [0.026, 0.024], [0, 0.024]], p, DARK, Vector3(90, 0, 0), 12)
		_r([[0, 0.0], [0.013, 0.0], [0.013, 0.006], [0, 0.006]], p + Vector3(0, 0, 0.024), GOLD, Vector3(90, 0, 0), 12)
	_t(a, b, 0.019, 0.016, T)
	_t(b, c, 0.017, 0.015, T)
	_t(a + Vector3(0.03, 0.01, 0), b + Vector3(0.03, -0.045, 0), 0.007, 0.007, STEEL, 8)
	_r([[0, 0.02], [0.026, 0.02], [0.03, -0.01], [0, -0.01]], c + Vector3(0.012, -0.032, 0), DARK)
	for e in _around(3, 0.0, 0, 0.3):
		var q := Basis(Vector3.UP, deg_to_rad(float(e[1])))
		var o := c + Vector3(0.012, -0.036, 0)
		_pipe([o + q * Vector3(0.018, 0, 0), o + q * Vector3(0.056, -0.022, 0), o + q * Vector3(0.056, -0.068, 0), o + q * Vector3(0.02, -0.1, 0)], 0.0085, TM)
	_t(c + Vector3(0.012, -0.042, 0), c + Vector3(0.012, -0.1, 0), 0.009, 0.003, GLOW)
	return Vector3(0.3, 0.22, 0.13)


# --- its modules ---------------------------------------------------------------------------------------------------

## A focusing lens: a great crystal in a geared ring on a stand.
static func _lens() -> Vector3:
	var c := Vector3(0, 0.14, 0)
	_ring(c, 0.078, 0.1, 0.03, TM, Vector3(90, 0, 0), 20)
	_ring(c, 0.07, 0.082, 0.04, GOLD, Vector3(90, 0, 0), 20)
	_ball(c, 0.074, GLOW, Vector3(1, 1, 0.24))
	for k in 12:
		var a := TAU * k / 12.0
		_b(c + Vector3(cos(a), sin(a), 0) * 0.102, Vector3(0.016, 0.018, 0.022), DARK, 0.003, Vector3(0, 0, rad_to_deg(a)))
	_b(Vector3(0, 0.03, 0), Vector3(0.05, 0.05, 0.04), T, 0.008)
	_b(Vector3(0, 0.008, 0), Vector3(0.14, 0.016, 0.08), DARK, 0.004)
	return Vector3(0.22, 0.25, 0.08)


## A targeting computer: a slanted screen in a housing, a reticle lit on it, keys.
static func _computer() -> Vector3:
	_b(Vector3(0, 0.02, 0.01), Vector3(0.24, 0.036, 0.16), T, 0.01)
	var q := _xf(Vector3(0, 0.12, -0.03), Vector3(-14, 0, 0))
	K.box("housing", Vector3(0.24, 0.165, 0.05), q, {"round": 0.012, "mats": _m(TM)})
	K.box("glass", Vector3(0.2, 0.126, 0.006), q * _xf(Vector3(0, 0.002, 0.024)), {"round": 0.002, "mats": _m("pirate.dark")})
	for r in [[0.034, 0.04], [0.016, 0.02]]:
		var o := _ring(Vector3.ZERO, r[0], r[1], 0.005, GLOW, Vector3.ZERO, 20)
		K.place(o, q * _xf(Vector3(-0.03, 0.002, 0.028), Vector3(90, 0, 0)))
	for b in [[-0.03, 0.05, 0.004, 0.02], [-0.03, -0.046, 0.004, 0.02], [-0.078, 0.002, 0.02, 0.004], [0.018, 0.002, 0.02, 0.004], [0.066, 0.036, 0.044, 0.009], [0.06, 0.014, 0.032, 0.009], [0.07, -0.008, 0.05, 0.009], [0.056, -0.03, 0.024, 0.009]]:
		K.box("mark", Vector3(b[2], b[3], 0.004), q * _xf(Vector3(b[0], b[1], 0.028)), {"mats": _m(GLOW)})
	for i in 6:
		_b(Vector3(-0.08 + i * 0.032, 0.04, 0.058), Vector3(0.022, 0.008, 0.02), GOLD if i == 5 else DARK, 0.002)
	return Vector3(0.25, 0.2, 0.18)


## Hull armour: three six-sided plates overlapping, bolted, a lit seam behind.
static func _armour() -> Vector3:
	var hexa := []
	for k in 6:
		var a := TAU * k / 6.0 + PI / 6.0
		hexa.append([cos(a) * 0.082, sin(a) * 0.082])
	var small := hexa.map(func(p): return [p[0] * 0.74, p[1] * 0.74])
	for p in [Vector3(-0.073, 0.078, 0.0), Vector3(0.073, 0.078, 0.004), Vector3(0, 0.204, 0.008)]:
		_cut(hexa, 0.012, p - Vector3(0, 0, 0.012), GLOW)
		_cut(hexa.map(func(q): return [q[0] * 0.95, q[1] * 0.95]), 0.024, p, TM)
		_cut(small, 0.012, p + Vector3(0, 0, 0.016), T)
		for k in 6:
			var a := TAU * k / 6.0 + PI / 6.0
			_ball(p + Vector3(cos(a) * 0.066, sin(a) * 0.066, 0.013), 0.0065, GOLD, Vector3.ONE, 1)
	return Vector3(0.3, 0.29, 0.05)


## A mesh screen: woven bars in a frame, sparks where they cross.
static func _mesh() -> Vector3:
	for s in [-1.0, 1.0]:
		_b(Vector3(0.115 * s, 0.12, 0), Vector3(0.022, 0.24, 0.03), DARK, 0.006)
		_b(Vector3(0, 0.12 + 0.109 * s, 0), Vector3(0.23, 0.022, 0.03), DARK, 0.006)
	for i in 5:
		var t := (i - 2) * 0.037
		_t(Vector3(t, 0.02, 0.005), Vector3(t, 0.22, 0.005), 0.0055, 0.0055, TM, 8)
		_t(Vector3(-0.108, 0.12 + t, -0.005), Vector3(0.108, 0.12 + t, -0.005), 0.0055, 0.0055, TM, 8)
	for p in [[-1, 1], [1, 1], [0, 0], [-1, -1], [1, -1]]:
		_ball(Vector3(p[0] * 0.037, 0.12 + p[1] * 0.037, 0.006), 0.012, GLOW, Vector3.ONE, 1)
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			_b(Vector3(0.115 * x, 0.12 + 0.109 * y, 0.004), Vector3(0.036, 0.036, 0.034), GOLD, 0.008)
	return Vector3(0.26, 0.25, 0.04)


## A cargo rack: a frame of two shelves, crates strapped in.
static func _rack() -> Vector3:
	for x in [-0.12, 0.12]:
		for z in [-0.06, 0.06]:
			_b(Vector3(x, 0.115, z), Vector3(0.016, 0.23, 0.016), TM, 0.004)
	for y in [0.012, 0.118, 0.224]:
		_b(Vector3(0, y, 0), Vector3(0.25, 0.014, 0.14), DARK, 0.004)
	for c in [[-0.054, 0.064, 0.096, T], [0.056, 0.058, 0.09, BRASS], [-0.062, 0.166, 0.078, BRASS], [0.044, 0.17, 0.112, T]]:
		var h := 0.082 if c[1] > 0.1 else 0.088
		var y0 := 0.125 if c[1] > 0.1 else 0.019
		_b(Vector3(c[0], y0 + h * 0.5, 0), Vector3(c[2], h, 0.11), c[3], 0.008)
		_b(Vector3(c[0], y0 + h * 0.5, 0), Vector3(c[2] * 0.16, h + 0.003, 0.114), DARK, 0.002)
		_b(Vector3(c[0] + c[2] * 0.28, y0 + h * 0.68, 0.055), Vector3(c[2] * 0.24, 0.012, 0.004), GLOW, 0.001)
	return Vector3(0.26, 0.235, 0.14)


## A fuel tank: a capsule in two straps on a cradle, its gauge lit, the valve.
static func _tank() -> Vector3:
	var y := 0.115
	var lie := Vector3(0, 0, 90)
	_r([[0, -0.15], [0.03, -0.147], [0.062, -0.124], [0.074, -0.09], [0.074, 0.09], [0.062, 0.124], [0.03, 0.147], [0, 0.15]], Vector3(0, y, 0), TM, lie, 20)
	for x in [-0.066, 0.066]:
		_ring(Vector3(x, y, 0), 0.072, 0.082, 0.022, DARK, lie, 20)
		_b(Vector3(x, 0.02, 0), Vector3(0.03, 0.04, 0.13), DARK, 0.006)
	_b(Vector3(0, y, 0.074), Vector3(0.08, 0.02, 0.008), DARK, 0.003)
	_b(Vector3(-0.008, y, 0.079), Vector3(0.056, 0.01, 0.004), GLOW, 0.001)
	_t(Vector3(0, y + 0.07, 0), Vector3(0, y + 0.1, 0), 0.014, 0.012, BRASS)
	_ring(Vector3(0, y + 0.106, 0), 0.02, 0.03, 0.009, GOLD)
	_t(Vector3(-0.026, y + 0.106, 0), Vector3(0.026, y + 0.106, 0), 0.0045, 0.0045, GOLD, 8)
	_ring(Vector3(0.142, y, 0), 0.02, 0.034, 0.014, GOLD, lie)
	return Vector3(0.3, 0.235, 0.17)


# --- the tools -----------------------------------------------------------------------------------------------------

## A tool's body in the hand: grip and housing, along +X, its muzzle that way.
static func _hand(mat := T) -> void:
	_cut([[-0.09, 0.09], [0.05, 0.09], [0.08, 0.11], [0.08, 0.145], [0.05, 0.165], [-0.07, 0.165], [-0.1, 0.15], [-0.1, 0.105]], 0.05, Vector3.ZERO, mat)
	_cut([[-0.075, 0.0], [-0.03, 0.0], [-0.012, 0.09], [-0.066, 0.09]], 0.036, Vector3.ZERO, DARK)
	_b(Vector3(0.012, 0.07, 0), Vector3(0.012, 0.034, 0.014), GOLD, 0.003, Vector3(0, 0, 14))
	_b(Vector3(-0.02, 0.17, 0), Vector3(0.1, 0.012, 0.024), DARK, 0.004)


## The mining beam: three prongs round a lit crystal, the coil behind it.
static func _cutter() -> Vector3:
	_hand()
	var c := Vector3(0, 0.128, 0)
	_t(c + Vector3(0.075, 0, 0), c + Vector3(0.115, 0, 0), 0.03, 0.024, DARK)
	_ring(c + Vector3(0.095, 0, 0), 0.026, 0.036, 0.012, GOLD, Vector3(0, 0, 90))
	_r([[0, 0], [0.013, 0.0], [0.018, 0.02], [0.012, 0.06], [0.002, 0.085], [0, 0.085]], c + Vector3(0.112, 0, 0), GLOW, Vector3(0, 0, -90), 8)
	for k in 3:
		var a := TAU * k / 3.0 + PI * 0.5
		var d := Vector3(0, sin(a), cos(a))
		_pipe([c + Vector3(0.1, 0, 0) + d * 0.026, c + Vector3(0.135, 0, 0) + d * 0.044, c + Vector3(0.175, 0, 0) + d * 0.038, c + Vector3(0.2, 0, 0) + d * 0.018], 0.0075, TM)
	_b(Vector3(-0.02, 0.128, 0.026), Vector3(0.08, 0.014, 0.006), GLOW, 0.002)
	return Vector3(0.31, 0.18, 0.09)


## The digger: a drill, its bit cut in turning steps, a motor's ribs, a lit ring.
static func _drill() -> Vector3:
	_hand()
	var c := Vector3(0, 0.128, 0)
	_t(c + Vector3(0.07, 0, 0), c + Vector3(0.105, 0, 0), 0.044, 0.05, DARK)
	_ring(c + Vector3(0.108, 0, 0), 0.03, 0.053, 0.01, GLOW, Vector3(0, 0, 90))
	var n := 6
	for k in n:
		var r := 0.047 * (1.0 - float(k) / n)
		var x: float = 0.112 + k * 0.019
		_r([[0, 0], [r * 0.72, 0], [r, 0.007], [r * 0.66, 0.02], [0, 0.02]], c + Vector3(x, 0, 0), STEEL if k % 2 == 0 else TM, Vector3(0, 0, -90), 12)
	for i in 4:
		_b(Vector3(-0.055 + i * 0.024, 0.128, 0.026), Vector3(0.01, 0.046, 0.008), DARK, 0.002)
	return Vector3(0.33, 0.18, 0.11)


## The builder: dressed blocks laid in courses, the next one a block of light.
static func _blocks() -> Vector3:
	for p in [[-0.075, 0.034, T], [0.075, 0.034, T], [-0.075, 0.176, T], [0.0, 0.105, T], [-0.115, 0.105, T]]:
		var w := 0.14 if p[0] != -0.115 else 0.07
		if p[0] == -0.115:
			_b(Vector3(-0.112, p[1], 0), Vector3(w, 0.064, 0.12), p[2], 0.007)
		else:
			_b(Vector3(p[0], p[1], 0), Vector3(w, 0.064, 0.12), p[2], 0.007)
	_b(Vector3(0.111, 0.105, 0), Vector3(0.066, 0.064, 0.12), T, 0.007)
	var c := Vector3(0.08, 0.196, 0)
	var h := Vector3(0.068, 0.032, 0.06)
	for y in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_t(c + h * Vector3(-1, y, z), c + h * Vector3(1, y, z), 0.005, 0.005, GLOW, 8)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_t(c + h * Vector3(x, -1, z), c + h * Vector3(x, 1, z), 0.005, 0.005, GLOW, 8)
		for y in [-1.0, 1.0]:
			_t(c + h * Vector3(x, y, -1), c + h * Vector3(x, y, 1), 0.005, 0.005, GLOW, 8)
	for p in [[-0.075, 0.066], [0.0, 0.137], [0.075, 0.066]]:
		_b(Vector3(p[0], p[1] + 0.0035, 0), Vector3(0.12, 0.006, 0.11), DARK, 0.001)
	return Vector3(0.3, 0.23, 0.13)


## The scanner: a hand set with a screen, over it a dish throwing rings of light.
static func _scanner() -> Vector3:
	_b(Vector3(0, 0.09, 0), Vector3(0.12, 0.18, 0.036), T, 0.012)
	for s in [-1.0, 1.0]:
		_b(Vector3(0.062 * s, 0.085, 0), Vector3(0.016, 0.13, 0.044), DARK, 0.005)
	_b(Vector3(0, 0.115, 0.017), Vector3(0.094, 0.09, 0.006), "pirate.dark", 0.002)
	for r in [[0.032, 0.036], [0.016, 0.02]]:
		_ring(Vector3(0, 0.115, 0.021), r[0], r[1], 0.004, GLOW, Vector3(90, 0, 0), 20)
	_b(Vector3(0.012, 0.127, 0.021), Vector3(0.036, 0.004, 0.004), GLOW, 0.001, Vector3(0, 0, 45))
	_ball(Vector3(-0.02, 0.125, 0.021), 0.005, GLOW, Vector3.ONE, 1)
	for i in 3:
		_b(Vector3(-0.03 + i * 0.03, 0.042, 0.019), Vector3(0.02, 0.014, 0.008), GOLD if i == 1 else DARK, 0.003)
	_t(Vector3(0, 0.18, 0), Vector3(0, 0.2, 0), 0.012, 0.01, DARK)
	_r([[0, 0.0], [0.012, 0.0], [0.036, 0.018], [0.04, 0.026], [0.032, 0.022], [0, 0.008]], Vector3(0, 0.2, 0), TM)
	for k in 2:
		_ring(Vector3(0, 0.24 + k * 0.026, 0), 0.03 + k * 0.018, 0.036 + k * 0.018, 0.005, GLOW, Vector3.ZERO, 20)
	return Vector3(0.14, 0.27, 0.11)


# --- trade goods that are devices, parts and wares of their own ------------------------------------------------------

## A gear wheel: its rim cut in teeth, spokes, a hub.
static func _wheel(at: Vector3, r: float, h: float, teeth: int, mat: String, rot := Vector3.ZERO, hub := GOLD) -> void:
	var q := _xf(at, rot)
	K.place(_ring(Vector3.ZERO, r * 0.72, r * 0.9, h, mat, Vector3.ZERO, 20), q)
	for k in teeth:
		var a := TAU * k / teeth
		K.box("tooth", Vector3(r * 0.18, h * 0.96, r * 0.2), q * _xf(Vector3(cos(a), 0, sin(a)) * r * 0.94, Vector3(0, -rad_to_deg(a), 0)), {"round": r * 0.03, "mats": _m(mat)})
	for k in 4:
		var a := TAU * k / 4.0
		K.box("spoke", Vector3(r * 0.66, h * 0.6, r * 0.13), q * _xf(Vector3(cos(a), 0, sin(a)) * r * 0.42, Vector3(0, -rad_to_deg(a), 0)), {"round": r * 0.02, "mats": _m(mat)})
	var pr := PackedVector3Array([Vector3(0, -h * 0.7, 0), Vector3(r * 0.24, -h * 0.7, 0), Vector3(r * 0.24, h * 0.7, 0), Vector3(0, h * 0.7, 0)])
	K.place(K.revolve("hub", pr, Vector3.UP, 12, {"mats": _m(hub)}), q)


## A drill head: a tapering crown of cutters on a flange.
static func _drillbit() -> Vector3:
	_r([[0, 0], [0.09, 0], [0.09, 0.022], [0.06, 0.03], [0.06, 0.05], [0, 0.05]], Vector3.ZERO, DARK)
	for k in 6:
		_b(Vector3(cos(TAU * k / 6.0), 0, sin(TAU * k / 6.0)) * 0.075 + Vector3(0, 0.026, 0), Vector3(0.016, 0.01, 0.016), GOLD, 0.003)
	for k in 5:
		var r := 0.078 - k * 0.0145
		var y := 0.05 + k * 0.034
		_r([[0, 0], [r * 0.8, 0], [r, 0.01], [r * 0.7, 0.036], [0, 0.036]], Vector3(0, y, 0), TM, Vector3.ZERO, 12)
		for e in _around(4, r * 0.92, y + 0.012, k * 0.4):
			_b(e[0], Vector3(0.018, 0.016, 0.01), T2, 0.003, Vector3(0, e[1], 0))
	return Vector3(0.18, 0.23, 0.18)


## A motor: a ribbed drum lying down, its shaft, a cog on it, the lit terminal box.
static func _motor() -> Vector3:
	var lie := Vector3(0, 0, -90)
	_r([[0, -0.1], [0.056, -0.1], [0.066, -0.088], [0.066, 0.06], [0.05, 0.074], [0, 0.074]], Vector3(0, 0.09, 0), T, lie)
	for i in 6:
		_ring(Vector3(-0.074 + i * 0.024, 0.09, 0), 0.062, 0.073, 0.009, TM, lie)
	_t(Vector3(0.06, 0.09, 0), Vector3(0.15, 0.09, 0), 0.013, 0.013, STEEL)
	_wheel(Vector3(0.118, 0.09, 0), 0.052, 0.022, 10, GOLD, lie, DARK)
	_b(Vector3(-0.01, 0.168, 0), Vector3(0.07, 0.036, 0.05), DARK, 0.006)
	_b(Vector3(-0.01, 0.17, 0.026), Vector3(0.05, 0.012, 0.004), GLOW, 0.001)
	_b(Vector3(-0.01, 0.012, 0), Vector3(0.17, 0.022, 0.11), DARK, 0.004)
	return Vector3(0.27, 0.19, 0.15)


## Bearings: a race of balls stood up, a smaller one lying before it.
static func _bearing() -> Vector3:
	for q in [[Vector3(-0.02, 0.1, -0.02), 1.0, Vector3(90, 0, 0)], [Vector3(0.075, 0.018, 0.075), 0.55, Vector3.ZERO]]:
		var s: float = q[1]
		_ring(q[0], 0.078 * s, 0.1 * s, 0.036 * s, TM, q[2], 20)
		_ring(q[0], 0.034 * s, 0.054 * s, 0.036 * s, TM, q[2], 20)
		var B := Basis.from_euler((q[2] as Vector3) * PI / 180.0)
		for k in 9:
			var a := TAU * k / 9.0
			_ball((q[0] as Vector3) + B * Vector3(cos(a), 0, sin(a)) * 0.066 * s, 0.0145 * s, STEEL if k % 3 else GOLD, Vector3.ONE, 1)
	return Vector3(0.24, 0.2, 0.18)


## A piston: its crown and rings, the pin, the rod with its big end.
static func _piston() -> Vector3:
	_r([[0, 0.14], [0.066, 0.14], [0.07, 0.146], [0.07, 0.232], [0.064, 0.24], [0, 0.24]], Vector3.ZERO, TM)
	for y in [0.2, 0.214, 0.228]:
		_ring(Vector3(0, y, 0), 0.066, 0.0725, 0.005, DARK)
	_t(Vector3(0, 0.165, -0.074), Vector3(0, 0.165, 0.074), 0.017, 0.017, GOLD)
	_b(Vector3(0, 0.1, 0), Vector3(0.026, 0.12, 0.02), STEEL, 0.006)
	_ring(Vector3(0, 0.04, 0), 0.024, 0.042, 0.03, TM, Vector3(90, 0, 0))
	for s in [-1.0, 1.0]:
		_b(Vector3(0.042 * s, 0.04, 0), Vector3(0.014, 0.05, 0.02), GOLD, 0.003)
	return Vector3(0.15, 0.24, 0.15)


## A pump: a coiled casing, its flanged mouths, a motor behind, a lit gauge.
static func _pump() -> Vector3:
	var c := Vector3(0, 0.1, 0)
	_r([[0, -0.03], [0.07, -0.03], [0.082, -0.016], [0.082, 0.016], [0.07, 0.03], [0, 0.03]], c, TM, Vector3(90, 0, 0))
	_t(c + Vector3(0.05, 0, 0), c + Vector3(0.05, 0.11, 0), 0.03, 0.03, TM)
	_r([[0, 0], [0.044, 0], [0.044, 0.014], [0, 0.014]], c + Vector3(0.05, 0.106, 0), DARK)
	_t(c, c + Vector3(0, 0, 0.07), 0.034, 0.034, TM)
	_ring(c + Vector3(0, 0, 0.072), 0.024, 0.05, 0.014, DARK, Vector3(90, 0, 0))
	for k in 6:
		_ball(c + Vector3(cos(TAU * k / 6.0) * 0.041, sin(TAU * k / 6.0) * 0.041, 0.08), 0.0055, GOLD, Vector3.ONE, 1)
	_t(c + Vector3(0, 0, -0.03), c + Vector3(0, 0, -0.12), 0.05, 0.046, T)
	_r([[0, 0], [0.024, 0], [0.024, 0.01], [0, 0.01]], c + Vector3(-0.05, 0.066, 0.01), GOLD, Vector3(70, 0, 0))
	_r([[0, 0], [0.018, 0], [0.018, 0.004], [0, 0.004]], c + Vector3(-0.05, 0.07, 0.0195), GLOW, Vector3(70, 0, 0))
	_b(Vector3(0, 0.012, -0.02), Vector3(0.16, 0.022, 0.16), DARK, 0.005)
	return Vector3(0.18, 0.22, 0.24)


## A water wheel: two rims, paddles between, its axle on two posts.
static func _waterwheel() -> Vector3:
	var c := Vector3(0, 0.13, 0)
	for z in [-0.034, 0.034]:
		_ring(c + Vector3(0, 0, z), 0.094, 0.11, 0.012, TM, Vector3(90, 0, 0), 20)
	for k in 8:
		var a := TAU * k / 8.0
		_b(c + Vector3(cos(a), sin(a), 0) * 0.102, Vector3(0.046, 0.008, 0.07), T2, 0.002, Vector3(0, 0, rad_to_deg(a)))
		if k < 4:
			for z in [-0.034, 0.034]:
				_b(c + Vector3(0, 0, z), Vector3(0.2, 0.011, 0.009), "pirate.wood", 0.002, Vector3(0, 0, rad_to_deg(a)))
	_t(c + Vector3(0, 0, -0.09), c + Vector3(0, 0, 0.09), 0.014, 0.014, GOLD)
	for z in [-0.074, 0.074]:
		_b(Vector3(0, 0.07, z), Vector3(0.03, 0.14, 0.018), DARK, 0.004)
	_b(Vector3(0, 0.008, 0), Vector3(0.13, 0.016, 0.18), DARK, 0.004)
	return Vector3(0.26, 0.26, 0.19)


## Girders: three I-beams stacked.
static func _girder() -> Vector3:
	var pr := [[-0.034, -0.034], [0.034, -0.034], [0.034, -0.022], [0.007, -0.018], [0.007, 0.018], [0.034, 0.022], [0.034, 0.034], [-0.034, 0.034],
		[-0.034, 0.022], [-0.007, 0.018], [-0.007, -0.018], [-0.034, -0.022]]
	for p in [Vector3(0, 0.036, -0.044), Vector3(0, 0.036, 0.044), Vector3(0, 0.106, 0)]:
		_cut(pr, 0.28, p, TM, Vector3(0, 90, 0))
		for x in [-0.1, 0.0, 0.1]:
			_ball(p + Vector3(x, 0.034, 0.02), 0.006, GOLD, Vector3.ONE, 1)
	return Vector3(0.28, 0.14, 0.16)


## An airlock: a round door in a square frame, its wheel, bolts, a lamp.
static func _airlock() -> Vector3:
	_b(Vector3(0, 0.13, 0), Vector3(0.25, 0.25, 0.034), T, 0.014)
	_ring(Vector3(0, 0.13, 0.018), 0.084, 0.106, 0.022, DARK, Vector3(90, 0, 0), 20)
	_r([[0, 0], [0.084, 0], [0.08, 0.012], [0.05, 0.022], [0, 0.022]], Vector3(0, 0.13, 0.014), TM, Vector3(90, 0, 0), 20)
	_ring(Vector3(0, 0.13, 0.05), 0.034, 0.043, 0.008, GOLD, Vector3(90, 0, 0), 20)
	for k in 3:
		_b(Vector3(0, 0.13, 0.05), Vector3(0.072, 0.007, 0.006), GOLD, 0.002, Vector3(0, 0, 60.0 * k))
	_t(Vector3(0, 0.13, 0.03), Vector3(0, 0.13, 0.056), 0.01, 0.01, GOLD, 8)
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		_ball(Vector3(cos(a) * 0.095, 0.13 + sin(a) * 0.095, 0.03), 0.007, STEEL, Vector3.ONE, 1)
	for x in [-1.0, 1.0]:
		_b(Vector3(0.1 * x, 0.234, 0.018), Vector3(0.026, 0.012, 0.008), GLOW, 0.002)
	return Vector3(0.25, 0.26, 0.09)


## A processor stood up: a square of dark glass in a gold-legged frame, a lit die, its traces.
static func _processor() -> Vector3:
	var c := Vector3(0, 0.12, 0)
	_b(c, Vector3(0.2, 0.2, 0.016), T, 0.006)
	_b(c + Vector3(0, 0, 0.01), Vector3(0.12, 0.12, 0.01), TM, 0.004)
	_b(c + Vector3(0, 0, 0.016), Vector3(0.056, 0.056, 0.006), GLOW, 0.002)
	for i in 7:
		var t := (i - 3) * 0.026
		for s in [-1.0, 1.0]:
			_b(c + Vector3(0.106 * s, t, 0), Vector3(0.024, 0.01, 0.006), GOLD, 0.002)
			_b(c + Vector3(t, 0.106 * s, 0), Vector3(0.01, 0.024, 0.006), GOLD, 0.002)
	for s in [-1.0, 1.0]:
		for i in 3:
			_b(c + Vector3(0.079 * s, (i - 1) * 0.03, 0.009), Vector3(0.03, 0.004, 0.003), GLOW, 0.0)
			_b(c + Vector3((i - 1) * 0.03, 0.079 * s, 0.009), Vector3(0.004, 0.03, 0.003), GLOW, 0.0)
	return Vector3(0.24, 0.24, 0.04)


## A relay: a dish on a yoke, its feed lit, the box of works under it.
static func _dish() -> Vector3:
	var up := Vector3(38, 0, 0)
	var at := Vector3(0, 0.14, 0.0)
	var B := Basis.from_euler(up * PI / 180.0)
	_r([[0, 0.0], [0.03, 0.0], [0.08, 0.022], [0.112, 0.056], [0.106, 0.058], [0.074, 0.032], [0, 0.012]], at, TM, up, 20)
	_ring(at + B * Vector3(0, 0.056, 0), 0.104, 0.115, 0.009, GOLD, up, 20)
	for k in 3:
		var d := Basis(Vector3.UP, TAU * k / 3.0 + 0.5) * Vector3(0.09, 0.044, 0)
		_t(at + B * d, at + B * Vector3(0, 0.12, 0), 0.0035, 0.0035, STEEL, 8)
	_ball(at + B * Vector3(0, 0.12, 0), 0.016, GLOW)
	_t(Vector3(0, 0.05, -0.01), at, 0.02, 0.016, DARK)
	_b(Vector3(0, 0.03, -0.01), Vector3(0.13, 0.056, 0.1), T, 0.01)
	_b(Vector3(0, 0.03, 0.041), Vector3(0.08, 0.01, 0.004), GLOW, 0.001)
	return Vector3(0.23, 0.27, 0.23)


## An automaton's brain: two lit lobes under a glass-ribbed dome, on its socket.
static func _brain() -> Vector3:
	for s in [-1.0, 1.0]:
		_ball(Vector3(0.034 * s, 0.12, 0), 0.054, GLOW, Vector3(0.72, 0.9, 1.15))
	for k in 5:
		var z := (k - 2) * 0.03
		var h := sqrt(maxf(0.0, 1.0 - pow(z / 0.088, 2.0)))
		_pipe([Vector3(-0.078 * h, 0.075, z), Vector3(-0.066 * h, 0.13, z), Vector3(-0.03 * h, 0.075 + 0.105 * h, z), Vector3(0.03 * h, 0.075 + 0.105 * h, z), Vector3(0.066 * h, 0.13, z), Vector3(0.078 * h, 0.075, z)], 0.006, TM)
	_r([[0, 0], [0.066, 0], [0.09, 0.03], [0.094, 0.07], [0.082, 0.076], [0, 0.076]], Vector3.ZERO, T, Vector3.ZERO, 20)
	_ring(Vector3(0, 0.066, 0), 0.088, 0.1, 0.014, GOLD, Vector3.ZERO, 20)
	for e in _around(6, 0.088, 0.036, 0.2):
		_b(e[0], Vector3(0.014, 0.03, 0.02), DARK, 0.003, Vector3(0, e[1], 0))
	return Vector3(0.2, 0.19, 0.2)


## The old reckoner: bronze wheels meshed in a wooden case, a dial, a crank.
static func _gearclock() -> Vector3:
	_b(Vector3(0, 0.125, -0.02), Vector3(0.21, 0.25, 0.05), "pirate.wood", 0.008)
	_wheel(Vector3(-0.02, 0.15, 0.016), 0.078, 0.012, 18, TM, Vector3(90, 0, 0))
	_wheel(Vector3(0.056, 0.066, 0.02), 0.042, 0.012, 11, GOLD, Vector3(90, 0, 0), DARK)
	_wheel(Vector3(-0.054, 0.054, 0.014), 0.032, 0.01, 9, BRASS, Vector3(90, 0, 0))
	_ring(Vector3(-0.02, 0.15, 0.026), 0.034, 0.042, 0.006, GLOW, Vector3(90, 0, 0), 20)
	_b(Vector3(-0.006, 0.168, 0.034), Vector3(0.056, 0.006, 0.004), GOLD, 0.001, Vector3(0, 0, 52))
	_t(Vector3(0.1, 0.12, -0.02), Vector3(0.13, 0.12, -0.02), 0.008, 0.008, STEEL, 8)
	_b(Vector3(0.132, 0.144, -0.02), Vector3(0.008, 0.06, 0.014), TM, 0.002)
	_t(Vector3(0.13, 0.168, -0.02), Vector3(0.158, 0.168, -0.02), 0.009, 0.009, "pirate.wood", 8)
	return Vector3(0.27, 0.25, 0.09)


## A reactor coil: a ring of windings round a lit heart.
static func _torus() -> Vector3:
	var c := Vector3(0, 0.12, 0)
	_ring(c, 0.062, 0.1, 0.044, DARK, Vector3(90, 0, 0), 20)
	for k in 12:
		var a := TAU * k / 12.0
		_b(c + Vector3(cos(a), sin(a), 0) * 0.081, Vector3(0.058, 0.026, 0.062), TM, 0.009, Vector3(0, 0, rad_to_deg(a)))
	_ball(c, 0.046, GLOW)
	_b(Vector3(0, 0.012, 0), Vector3(0.14, 0.024, 0.08), T, 0.006)
	return Vector3(0.23, 0.24, 0.08)


## A space mine: a dark ball set with horns, a lit belt.
static func _mine() -> Vector3:
	var c := Vector3(0, 0.13, 0)
	_ball(c, 0.082, TM)
	_ring(c, 0.079, 0.087, 0.014, GLOW, Vector3(0, 0, 14), 20)
	for d in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, -1, 1), Vector3(-1, -1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]:
		var n := (d as Vector3).normalized()
		_t(c + n * 0.076, c + n * 0.1, 0.018, 0.014, DARK, 8)
		_t(c + n * 0.1, c + n * 0.126, 0.007, 0.004, T2, 8)
	return Vector3(0.26, 0.26, 0.26)


## A grenade: a waisted canister in grips, the lever, the ring, its fuse lit.
static func _grenade() -> Vector3:
	_r([[0, 0], [0.044, 0], [0.056, 0.016], [0.058, 0.13], [0.044, 0.156], [0, 0.156]], Vector3.ZERO, TM)
	for y in [0.03, 0.062, 0.114]:
		_ring(Vector3(0, y, 0), 0.054, 0.063, 0.014, DARK)
	_ring(Vector3(0, 0.088, 0), 0.054, 0.0605, 0.014, GLOW)
	_t(Vector3(0, 0.154, 0), Vector3(0, 0.186, 0), 0.022, 0.018, DARK)
	_b(Vector3(0.026, 0.19, 0), Vector3(0.066, 0.009, 0.022), STEEL, 0.003)
	_b(Vector3(0.063, 0.14, 0), Vector3(0.008, 0.1, 0.022), STEEL, 0.003)
	_ring(Vector3(-0.036, 0.176, 0), 0.016, 0.0205, 0.004, GOLD, Vector3(90, 0, 0))
	return Vector3(0.14, 0.2, 0.13)


## A painted vase standing: black foot and neck, a band of figures in its colour, two handles.
static func _vase() -> Vector3:
	_r([[0, 0], [0.044, 0], [0.046, 0.01], [0.022, 0.022], [0.05, 0.06], [0.076, 0.11], [0.074, 0.15], [0.05, 0.176], [0.03, 0.19], [0.028, 0.226], [0.044, 0.24], [0.036, 0.24], [0, 0.23]],
		Vector3.ZERO, TM, Vector3.ZERO, 20)
	_ring(Vector3(0, 0.126, 0), 0.07, 0.0785, 0.036, T2, Vector3.ZERO, 20)
	for y in [0.098, 0.154]:
		_ring(Vector3(0, y, 0), 0.066, 0.0775 if y < 0.1 else 0.0745, 0.006, GOLD, Vector3.ZERO, 20)
	for k in 7:
		var a := TAU * k / 7.0
		_b(Vector3(cos(a) * 0.078, 0.124, sin(a) * 0.078), Vector3(0.006, 0.022, 0.009), DARK, 0.002, Vector3(0, -rad_to_deg(a), 0))
		_ball(Vector3(cos(a) * 0.079, 0.139, sin(a) * 0.079), 0.005, DARK, Vector3.ONE, 1)
	for s in [-1.0, 1.0]:
		_pipe([Vector3(0.062 * s, 0.158, 0), Vector3(0.088 * s, 0.184, 0), Vector3(0.072 * s, 0.222, 0), Vector3(0.034 * s, 0.222, 0)], 0.007, TM)
	return Vector3(0.18, 0.24, 0.16)


## A necklace on its stand: a chain of beads, a lit stone hanging.
static func _necklace() -> Vector3:
	_b(Vector3(0, 0.012, -0.01), Vector3(0.17, 0.022, 0.1), DARK, 0.006)
	_r([[0, 0], [0.034, 0], [0.066, 0.07], [0.058, 0.13], [0.026, 0.17], [0.024, 0.21], [0, 0.216]], Vector3(0, 0.02, -0.014), "pirate.dark", Vector3.ZERO, 16, Vector3(1.15, 1, 0.66))
	for k in 13:
		var t := (k - 6) / 6.0
		_ball(Vector3(t * 0.05, 0.106 + t * t * 0.066, 0.034 - t * t * 0.02), 0.0085 + 0.003 * (1.0 - absf(t)), TM if k % 2 else GOLD, Vector3.ONE, 1)
	_ball(Vector3(0, 0.078, 0.036), 0.018, GLOW, Vector3(0.9, 1.25, 0.7))
	_ring(Vector3(0, 0.078, 0.036), 0.017, 0.022, 0.008, GOLD, Vector3(90, 0, 0))
	return Vector3(0.17, 0.24, 0.1)


## Pearls: an open shell, the pearl in it, two more before it.
static func _pearl() -> Vector3:
	_r([[0, 0.0], [0.06, 0.004], [0.1, 0.024], [0.104, 0.034], [0.09, 0.03], [0, 0.014]], Vector3.ZERO, T2, Vector3.ZERO, 20)
	_r([[0, 0.0], [0.06, 0.004], [0.1, 0.024], [0.104, 0.034], [0.09, 0.03], [0, 0.014]], Vector3(0, 0.1, -0.088), T2, Vector3(68, 0, 0), 20)
	for k in 7:
		var a := deg_to_rad(-66.0 + k * 22.0)
		_t(Vector3(0, 0.03, -0.082), Vector3(sin(a) * 0.086, 0.09 + cos(a) * 0.086, -0.086 - cos(a) * 0.012), 0.006, 0.009, TM, 8)
	_ball(Vector3(0, 0.046, 0.0), 0.034, TM)
	_ball(Vector3(0.06, 0.036, 0.034), 0.016, TM)
	_ball(Vector3(-0.056, 0.036, 0.036), 0.018, TM)
	return Vector3(0.21, 0.2, 0.22)


## A welding rig: a torch over two bottles in a frame, the flame lit.
static func _welder() -> Vector3:
	for s in [-1.0, 1.0]:
		_r([[0, 0.02], [0.034, 0.02], [0.034, 0.14], [0.018, 0.164], [0.012, 0.18], [0, 0.18]], Vector3(-0.04 + 0.037 * s, 0, -0.02), TM if s < 0 else T2)
		_ring(Vector3(-0.04 + 0.037 * s, 0.184, -0.02), 0.012, 0.018, 0.006, GOLD)
	_b(Vector3(-0.04, 0.012, -0.02), Vector3(0.17, 0.022, 0.09), DARK, 0.005)
	_b(Vector3(-0.04, 0.09, -0.02), Vector3(0.162, 0.016, 0.082), DARK, 0.004)
	_pipe([Vector3(-0.003, 0.19, -0.02), Vector3(0.04, 0.214, 0), Vector3(0.09, 0.19, 0.02), Vector3(0.1, 0.13, 0.03), Vector3(0.085, 0.085, 0.036)], 0.006, "pirate.dark")
	_t(Vector3(0.085, 0.085, 0.036), Vector3(0.1, 0.03, 0.05), 0.012, 0.01, DARK)
	_t(Vector3(0.1, 0.03, 0.05), Vector3(0.126, 0.012, 0.062), 0.006, 0.005, GOLD, 8)
	_r([[0, 0], [0.008, 0.004], [0.006, 0.018], [0, 0.042]], Vector3(0.126, 0.012, 0.062), GLOW, Vector3(0, 0, -76), 8)
	return Vector3(0.3, 0.22, 0.13)


## An upgrade kit: a hard case open, its works lit in foam.
static func _toolkit() -> Vector3:
	_b(Vector3(0, 0.035, 0.02), Vector3(0.27, 0.066, 0.15), T, 0.012)
	_b(Vector3(0, 0.066, 0.02), Vector3(0.246, 0.012, 0.128), "pirate.dark", 0.003)
	_b(Vector3(0, 0.126, -0.066), Vector3(0.27, 0.13, 0.03), T, 0.012, Vector3(-14, 0, 0))
	_b(Vector3(0, 0.128, -0.05), Vector3(0.236, 0.1, 0.012), "pirate.dark", 0.003, Vector3(-14, 0, 0))
	_wheel(Vector3(-0.075, 0.078, 0.02), 0.038, 0.014, 10, GOLD)
	_t(Vector3(-0.012, 0.082, -0.026), Vector3(-0.012, 0.082, 0.066), 0.015, 0.015, GLOW)
	for z in [-0.028, 0.068]:
		_ring(Vector3(-0.012, 0.082, z), 0.012, 0.019, 0.01, STEEL, Vector3(90, 0, 0), 12)
	_b(Vector3(0.066, 0.08, 0.02), Vector3(0.076, 0.02, 0.076), TM, 0.004)
	_b(Vector3(0.066, 0.092, 0.02), Vector3(0.036, 0.008, 0.036), GLOW, 0.002)
	for i in 3:
		_b(Vector3(-0.06 + i * 0.06, 0.13, -0.042), Vector3(0.036, 0.05, 0.006), GLOW if i == 1 else STEEL, 0.002, Vector3(-14, 0, 0))
	for x in [-0.09, 0.09]:
		_b(Vector3(x, 0.046, 0.097), Vector3(0.024, 0.032, 0.008), GOLD, 0.002)
	return Vector3(0.27, 0.2, 0.2)


## A wheel of cheese, a wedge cut and laid by.
static func _cheese() -> Vector3:
	var pr := PackedVector3Array([Vector3(0.002, 0, 0), Vector3(0.1, 0, 0), Vector3(0.112, 0.016, 0), Vector3(0.112, 0.064, 0), Vector3(0.1, 0.08, 0), Vector3(0.002, 0.08, 0), Vector3(0.002, 0, 0)])
	var a := K.revolve("wheel", pr, Vector3.UP, 14, {"mats": _m(T2), "angle": TAU * 0.86})
	K.place(a, _xf(Vector3(-0.02, 0, -0.02), Vector3(0, 100, 0)))
	var q := _xf(Vector3(-0.02, 0, -0.02), Vector3(0, 100, 0))
	for e in [0.0, TAU * 0.86]:
		K.box("face", Vector3(0.106, 0.074, 0.004), q * _xf(Basis(Vector3.UP, e) * Vector3(0.055, 0.04, 0.0), Vector3(0, rad_to_deg(e), 0)), {"mats": _m(T)})
	K.extrude("wedge", PackedVector2Array([Vector2(0, 0), Vector2(0.1, -0.034), Vector2(0.108, 0.0), Vector2(0.1, 0.034)]), _xf(Vector3(0.02, 0.036, 0.09), Vector3(90, 20, 0)), 0.072, {"both": true, "mats": _m(T)})
	return Vector3(0.25, 0.08, 0.24)


## Marble: a fluted column's drum and its capital.
static func _column() -> Vector3:
	_b(Vector3(0, 0.012, 0), Vector3(0.15, 0.024, 0.15), T, 0.004)
	_r([[0, 0.024], [0.066, 0.024], [0.07, 0.034], [0.062, 0.044], [0.054, 0.05], [0.05, 0.17], [0.05, 0.176], [0.066, 0.196], [0.07, 0.206], [0, 0.206]], Vector3.ZERO, T, Vector3.ZERO, 20)
	for k in 14:
		var a := TAU * k / 14.0
		_t(Vector3(cos(a) * 0.053, 0.05, sin(a) * 0.053), Vector3(cos(a) * 0.049, 0.172, sin(a) * 0.049), 0.0068, 0.0064, T, 8)
	_b(Vector3(0, 0.218, 0), Vector3(0.156, 0.024, 0.156), T, 0.004)
	_ring(Vector3(0, 0.183, 0), 0.05, 0.06, 0.007, GOLD, Vector3.ZERO, 20)
	return Vector3(0.156, 0.23, 0.156)


## Incense: a bronze tripod bowl, embers in it, sticks stood in the embers.
static func _brazier() -> Vector3:
	_r([[0, 0.08], [0.04, 0.082], [0.08, 0.11], [0.09, 0.136], [0.08, 0.136], [0, 0.12]], Vector3.ZERO, TM, Vector3.ZERO, 20)
	_ring(Vector3(0, 0.135, 0), 0.078, 0.094, 0.01, GOLD, Vector3.ZERO, 20)
	_r([[0, 0], [0.072, 0], [0.05, 0.012], [0, 0.016]], Vector3(0, 0.124, 0), GLOW)
	for e in _around(3, 0.0, 0, 0.52):
		var q := Basis(Vector3.UP, deg_to_rad(float(e[1])))
		_pipe([q * Vector3(0.078, 0.112, 0), q * Vector3(0.094, 0.07, 0), q * Vector3(0.07, 0.03, 0), q * Vector3(0.09, 0.004, 0)], 0.008, TM)
	for k in 5:
		var a := TAU * k / 5.0
		_t(Vector3(cos(a) * 0.02, 0.13, sin(a) * 0.02), Vector3(cos(a) * 0.046, 0.25, sin(a) * 0.046), 0.0035, 0.003, "pirate.wood", 8)
		_ball(Vector3(cos(a) * 0.046, 0.25, sin(a) * 0.046), 0.006, GLOW, Vector3.ONE, 1)
	return Vector3(0.2, 0.26, 0.2)


## Ammunition: a tin of it, a belt of rounds let down over its side.
static func _ammo() -> Vector3:
	_b(Vector3(-0.02, 0.08, -0.03), Vector3(0.22, 0.15, 0.11), T, 0.01)
	_b(Vector3(-0.02, 0.158, -0.03), Vector3(0.226, 0.016, 0.116), DARK, 0.004)
	_b(Vector3(-0.02, 0.08, 0.027), Vector3(0.13, 0.05, 0.005), GLOW, 0.001)
	_b(Vector3(-0.02, 0.08, 0.029), Vector3(0.12, 0.04, 0.005), DARK, 0.001)
	_pipe([Vector3(-0.07, 0.166, -0.03), Vector3(-0.066, 0.186, -0.03), Vector3(0.026, 0.186, -0.03), Vector3(0.03, 0.166, -0.03)], 0.006, STEEL)
	for k in 9:
		var at := Vector3(-0.1 + k * 0.026, 0.017, 0.058 + 0.004 * sin(k * 1.4))
		_t(at, at + Vector3(0, 0.05, 0), 0.0105, 0.0105, GOLD, 8)
		_r([[0, 0], [0.0098, 0], [0.007, 0.014], [0, 0.024]], at + Vector3(0, 0.05, 0), T2, Vector3.ZERO, 8)
		_b(at + Vector3(0, 0.022, 0), Vector3(0.025, 0.012, 0.024), DARK, 0.002)
	_b(Vector3(0.004, 0.007, 0.058), Vector3(0.25, 0.014, 0.04), DARK, 0.003)
	return Vector3(0.26, 0.19, 0.16)


## Missiles in their crate: three, nose up, in a frame.
static func _missilebox() -> Vector3:
	for i in 3:
		var x := (i - 1) * 0.074
		_r([[0, 0.03], [0.028, 0.03], [0.028, 0.16], [0.02, 0.198], [0.006, 0.226], [0, 0.226]], Vector3(x, 0, 0), TM)
		_ring(Vector3(x, 0.158, 0), 0.024, 0.0305, 0.009, GLOW)
		_ring(Vector3(x, 0.13, 0), 0.024, 0.0305, 0.018, T2)
	_b(Vector3(0, 0.016, 0), Vector3(0.25, 0.03, 0.1), "pirate.wood", 0.005)
	for y in [0.06, 0.106]:
		for z in [-0.042, 0.042]:
			_b(Vector3(0, y, z), Vector3(0.25, 0.024, 0.01), "pirate.wood", 0.003)
	for x in [-0.12, 0.12]:
		_b(Vector3(x, 0.066, 0), Vector3(0.014, 0.12, 0.098), DARK, 0.004)
	return Vector3(0.26, 0.23, 0.1)


## Fusion pellets: a rack of lit beads in cups.
static func _pellets() -> Vector3:
	_b(Vector3(0, 0.026, 0), Vector3(0.23, 0.05, 0.17), T, 0.012)
	for i in 4:
		for j in 3:
			var p := Vector3((i - 1.5) * 0.052, 0.054, (j - 1) * 0.05)
			_ring(p, 0.013, 0.022, 0.012, GOLD, Vector3.ZERO, 12)
			_ball(p + Vector3(0, 0.012, 0), 0.0165, GLOW, Vector3.ONE, 1)
	_b(Vector3(0, 0.026, 0.086), Vector3(0.16, 0.016, 0.004), GLOW, 0.001)
	return Vector3(0.23, 0.085, 0.18)


## A drone's wings: a swept pair on a spar, their edges lit.
static func _wings() -> Vector3:
	_r([[0, -0.07], [0.018, -0.06], [0.026, -0.02], [0.022, 0.05], [0, 0.076]], Vector3(0, 0.09, 0), DARK, Vector3(90, 0, 0), 12)
	for s in [-1.0, 1.0]:
		var o := PackedVector2Array([Vector2(0.02 * s, -0.05), Vector2(0.07 * s, -0.03), Vector2(0.16 * s, 0.03), Vector2(0.165 * s, 0.056), Vector2(0.08 * s, 0.036), Vector2(0.02 * s, 0.046)])
		if s < 0:
			o.reverse()
		K.extrude("wing", o, _xf(Vector3(0, 0.09, 0), Vector3(90, 0, 9.0 * s)), 0.01, {"both": true, "mats": _m(TM)})
		_t(Vector3(0.026 * s, 0.093, 0.05), Vector3(0.158 * s, 0.114, -0.03), 0.0045, 0.0035, GLOW, 8)
		_b(Vector3(0.162 * s, 0.122, -0.042), Vector3(0.008, 0.044, 0.044), T2, 0.003, Vector3(0, 0, -12.0 * s))
	return Vector3(0.34, 0.15, 0.16)


## A plasma lance: a haft in grips, its long head of light between two tines.
static func _lance() -> Vector3:
	var a := Vector3(-0.13, 0.02, 0)
	var d := Vector3(0.78, 0.62, 0).normalized()
	var ang := Vector3(0, 0, -rad_to_deg(atan2(d.x, d.y)))
	_t(a, a + d * 0.2, 0.012, 0.012, DARK)
	for k in 3:
		_ring(a + d * (0.03 + k * 0.05), 0.01, 0.017, 0.022, T, ang, 12)
	_r([[0, 0], [0.024, 0], [0.03, 0.014], [0.022, 0.034], [0, 0.034]], a + d * 0.19, GOLD, ang, 12)
	_r([[0, 0], [0.011, 0], [0.013, 0.05], [0, 0.13]], a + d * 0.222, GLOW, ang, 8)
	for s in [-1.0, 1.0]:
		var n: Vector3 = Vector3(-d.y, d.x, 0) * s
		_pipe([a + d * 0.205 + n * 0.018, a + d * 0.235 + n * 0.034, a + d * 0.28 + n * 0.03, a + d * 0.32 + n * 0.014], 0.0065, TM)
	return Vector3(0.3, 0.26, 0.06)


## Tools: a hammer and a spanner crossed.
static func _tools() -> Vector3:
	var h := Vector3(0, 0, 40)
	var B := Basis.from_euler(h * PI / 180.0)
	var c := Vector3(0, 0.12, 0)
	_t(c + B * Vector3(0, -0.13, 0.012), c + B * Vector3(0, 0.08, 0.012), 0.013, 0.01, "pirate.wood")
	_b(c + B * Vector3(0, 0.095, 0.012), Vector3(0.1, 0.044, 0.04), TM, 0.008, h)
	_ring(c + B * Vector3(0.05, 0.095, 0.012), 0.012, 0.025, 0.014, TM, h + Vector3(0, 0, 90))
	var w := Vector3(0, 0, -40)
	var W := Basis.from_euler(w * PI / 180.0)
	_b(c + W * Vector3(0, -0.01, -0.014), Vector3(0.026, 0.19, 0.012), STEEL, 0.004, w)
	_ring(c + W * Vector3(0, -0.12, -0.014), 0.015, 0.03, 0.014, STEEL, Vector3(90, 0, 0))
	for s in [-1.0, 1.0]:
		_b(c + W * Vector3(0.022 * s, 0.108, -0.014), Vector3(0.018, 0.052, 0.014), STEEL, 0.005, w + Vector3(0, 0, -12.0 * s))
	_b(c + W * Vector3(0, 0.084, -0.014), Vector3(0.056, 0.024, 0.014), STEEL, 0.005, w)
	return Vector3(0.26, 0.26, 0.06)


## Timber: three trimmed logs, their ends pale.
static func _timber() -> Vector3:
	for p in [[Vector3(0, 0.042, -0.045), 0.042], [Vector3(0.012, 0.044, 0.045), 0.044], [Vector3(-0.01, 0.118, 0.0), 0.041]]:
		var a: Vector3 = p[0]
		var r: float = p[1]
		_t(a - Vector3(0.14, 0, 0), a + Vector3(0.14, 0, 0), r, r * 0.95, "pirate.wood")
		for s in [-1.0, 1.0]:
			_t(a + Vector3(0.139 * s, 0, 0), a + Vector3(0.143 * s, 0, 0), r * 0.9, r * 0.88, T)
			_t(a + Vector3(0.142 * s, 0, 0), a + Vector3(0.1445 * s, 0, 0), r * 0.5, r * 0.48, T2)
	for x in [-0.08, 0.08]:
		_pipe([Vector3(x, 0.0, 0.09), Vector3(x, 0.07, 0.098), Vector3(x, 0.15, 0.036), Vector3(x, 0.164, 0.0), Vector3(x, 0.15, -0.036), Vector3(x, 0.07, -0.094), Vector3(x, 0.0, -0.088)], 0.005, "pirate.rope")
	return Vector3(0.29, 0.17, 0.2)


## Rivets and bolts: a tray of them, one stood up.
static func _bolts() -> Vector3:
	_b(Vector3(0, 0.018, 0), Vector3(0.23, 0.034, 0.17), DARK, 0.008)
	var k := 0
	for p in [[-0.07, 0.04], [-0.02, -0.035], [0.05, 0.045], [0.074, -0.03], [-0.076, -0.04]]:
		var rot := Vector3(82, 37.0 * k + 15.0, 0)
		_r([[0, 0], [0.026, 0], [0.026, 0.014], [0.012, 0.018], [0.012, 0.07], [0, 0.072]], Vector3(p[0], 0.056, p[1]), TM if k % 2 else GOLD, rot, 8)
		k += 1
	_r([[0, 0], [0.034, 0], [0.034, 0.018], [0.0165, 0.022], [0.0165, 0.12], [0, 0.124]], Vector3(0.0, 0.034, 0.0), TM, Vector3.ZERO, 8)
	for i in 5:
		_ring(Vector3(0, 0.084 + i * 0.015, 0), 0.015, 0.0195, 0.006, STEEL, Vector3.ZERO, 12)
	return Vector3(0.23, 0.16, 0.17)


## A chair of the old kind: curved legs, a bowed back.
static func _chair() -> Vector3:
	_b(Vector3(0, 0.12, 0), Vector3(0.14, 0.014, 0.13), T2, 0.005)
	_b(Vector3(0, 0.131, 0), Vector3(0.124, 0.014, 0.112), T, 0.006)
	for x in [-1.0, 1.0]:
		_pipe([Vector3(0.06 * x, 0.12, 0.05), Vector3(0.064 * x, 0.07, 0.066), Vector3(0.07 * x, 0.0, 0.094)], 0.009, "pirate.wood")
		_pipe([Vector3(0.06 * x, 0.24, -0.09), Vector3(0.06 * x, 0.17, -0.062), Vector3(0.062 * x, 0.11, -0.056), Vector3(0.07 * x, 0.0, -0.1)], 0.009, "pirate.wood")
	_pipe([Vector3(-0.07, 0.232, -0.076), Vector3(-0.04, 0.234, -0.096), Vector3(0.04, 0.234, -0.096), Vector3(0.07, 0.232, -0.076)], 0.017, T2)
	for x in [-0.02, 0.02]:
		_b(Vector3(x, 0.18, -0.074), Vector3(0.012, 0.11, 0.006), "pirate.wood", 0.002, Vector3(-14, 0, 0))
	return Vector3(0.18, 0.25, 0.2)


## Cut blocks (soap, cakes of a thing): a stack, stamped.
static func _cakes() -> Vector3:
	for p in [[-0.05, 0.03, 0.0, 6.0], [0.055, 0.03, 0.012, -9.0], [0.0, 0.087, 0.0, 18.0]]:
		_b(Vector3(p[0], p[1], p[2]), Vector3(0.096, 0.054, 0.13), T, 0.014, Vector3(0, p[3], 0))
		_r([[0, 0], [0.028, 0], [0.026, 0.004], [0, 0.004]], Vector3(p[0], p[1] + 0.026, p[2]), T2)
	return Vector3(0.22, 0.12, 0.15)


## Sling bullets: a heap of almond-shaped lead.
static func _shot() -> Vector3:
	var k := 0
	for p in [[-0.06, 0.02, -0.03], [0.0, 0.02, -0.045], [0.062, 0.02, -0.02], [-0.045, 0.02, 0.035], [0.02, 0.02, 0.04], [0.078, 0.02, 0.045], [-0.022, 0.054, -0.005], [0.038, 0.054, 0.008], [0.006, 0.086, 0.0]]:
		_r([[0, -0.046], [0.012, -0.034], [0.022, 0.0], [0.012, 0.034], [0, 0.046]], Vector3(p[0], p[1], p[2]), TM, Vector3(90, 41.0 * k, 0), 8)
		k += 1
	return Vector3(0.22, 0.11, 0.15)


# --- the spells: what each throws, made of light ----------------------------------------------------------------------

const BOLT := [[0.02, 0.27], [-0.075, 0.115], [-0.012, 0.115], [-0.052, -0.02], [0.09, 0.155], [0.022, 0.155], [0.085, 0.27], [0.052, 0.27]]


static func _outline(pts: Array, at: Vector3, sc: float, depth: float, mat: String, rot := Vector3.ZERO) -> void:
	_cut(pts.map(func(p): return [p[0] * sc, p[1] * sc]), depth, at, mat, rot)


## A lance of light: a long shaft through three rings.
static func _sp_lance() -> Vector3:
	var a := Vector3(-0.14, 0.02, 0)
	var d := Vector3(0.8, 0.6, 0)
	var ang := Vector3(0, 0, -rad_to_deg(atan2(d.x, d.y)))
	_r([[0, 0], [0.012, 0.01], [0.022, 0.06], [0.014, 0.26], [0.0, 0.36]], a, GLOW, ang, 12)
	for k in 3:
		var r := 0.062 - k * 0.013
		_ring(a + d * (0.06 + k * 0.085), r - 0.008, r, 0.008, TM, ang, 20)
	_ball(a + d * 0.02, 0.03, GLOW)
	return Vector3(0.32, 0.28, 0.12)


## A ball of fire, its tail of tongues.
static func _sp_fire() -> Vector3:
	var c := Vector3(0.05, 0.08, 0)
	_ball(c, 0.062, GLOW)
	for t in [[Vector3(-0.8, 0.62, 0), 0.24, 0.05], [Vector3(-0.35, 0.95, 0), 0.17, 0.036], [Vector3(-0.98, 0.16, 0), 0.17, 0.036], [Vector3(-0.6, 0.66, 0.45), 0.18, 0.034], [Vector3(-0.66, 0.6, -0.45), 0.19, 0.034]]:
		var d := (t[0] as Vector3).normalized()
		var side := d.cross(Vector3.BACK).normalized()
		var r: float = t[2]
		var L: float = t[1]
		var pr := PackedVector3Array([Vector3(0, 0, 0), Vector3(r, 0.0, 0), Vector3(r * 0.92, L * 0.3, 0), Vector3(r * 0.5, L * 0.64, 0), Vector3(r * 0.1, L, 0), Vector3(0, L, 0)])
		K.place(K.revolve("tongue", pr, Vector3.UP, 12, {"mats": _m(TM)}), Transform3D(Basis(side, d, side.cross(d)), c + d * 0.012))
	for p in [Vector3(-0.13, 0.12, 0.05), Vector3(-0.02, 0.24, 0.03), Vector3(-0.16, 0.2, -0.02)]:
		_ball(p, 0.01, GLOW, Vector3.ONE, 1)
	return Vector3(0.3, 0.28, 0.14)


## A thunderbolt out of a cloud.
static func _sp_bolt() -> Vector3:
	for p in [[Vector3(-0.055, 0.225, 0), 0.05], [Vector3(0.01, 0.245, 0.01), 0.06], [Vector3(0.072, 0.222, 0), 0.046], [Vector3(0.02, 0.215, 0.035), 0.042], [Vector3(-0.03, 0.215, 0.03), 0.04]]:
		_ball(p[0], p[1], T, Vector3(1, 0.78, 0.9))
	_outline(BOLT, Vector3(0, 0.012, 0.03), 0.86, 0.03, GLOW)
	_ring(Vector3(-0.04, 0.004, 0.03), 0.034, 0.042, 0.006, GLOW, Vector3.ZERO, 20)
	return Vector3(0.24, 0.3, 0.12)


## A bolt leaping between three lit beads.
static func _sp_chain() -> Vector3:
	var ps := [Vector3(-0.12, 0.24, 0), Vector3(0.12, 0.17, 0.02), Vector3(-0.06, 0.03, 0.01)]
	for p in ps:
		_ball(p, 0.03, TM)
		_ring(p, 0.032, 0.04, 0.008, GLOW, Vector3(70, 0, 20))
	for k in 2:
		var a: Vector3 = ps[k]
		var b: Vector3 = ps[k + 1]
		var n := (b - a).cross(Vector3.BACK).normalized()
		var q := a
		for i in 4:
			var t := (i + 1) / 4.0
			var e: Vector3 = a.lerp(b, t) + n * (0.0 if i == 3 else (0.034 if i % 2 else -0.034))
			_t(q, e, 0.0095, 0.0085, GLOW, 8)
			_ball(e, 0.0095, GLOW, Vector3.ONE, 1)
			q = e
	return Vector3(0.3, 0.28, 0.08)


## A dome of force: ribs and rings of light over a lit floor, the ward within.
static func _sp_dome() -> Vector3:
	var R := 0.135
	_ring(Vector3(0, 0.012, 0), R - 0.014, R + 0.012, 0.018, TM, Vector3.ZERO, 24)
	for h in [0.42, 0.74]:
		var r: float = R * sqrt(1.0 - h * h)
		_ring(Vector3(0, 0.02 + R * h, 0), r - 0.005, r + 0.003, 0.007, GLOW, Vector3.ZERO, 24)
	for k in 4:
		var q := Basis(Vector3.UP, PI * k / 4.0)
		var path := []
		for i in 9:
			var a := PI * i / 8.0
			path.append(q * Vector3(cos(a) * R, 0.02 + sin(a) * R, 0))
		_pipe(path, 0.0048, GLOW)
	_ball(Vector3(0, 0.155, 0), 0.014, GOLD, Vector3.ONE, 1)
	_r([[0, 0], [0.026, 0.0], [0.02, 0.05], [0.026, 0.062], [0.012, 0.074], [0, 0.074]], Vector3(0, 0.02, 0), T)
	_ball(Vector3(0, 0.106, 0), 0.017, T)
	return Vector3(0.3, 0.17, 0.3)


## Three figures of light risen from their rings.
static func _sp_eidola() -> Vector3:
	for f in [[Vector3(-0.09, 0, -0.03), 0.84, TM], [Vector3(0.09, 0, -0.03), 0.84, TM], [Vector3(0, 0, 0.04), 1.0, GLOW]]:
		var at: Vector3 = f[0]
		var s: float = f[1]
		_ring(at + Vector3(0, 0.006, 0), 0.036 * s, 0.045 * s, 0.007, GLOW, Vector3.ZERO, 20)
		_r([[0, 0.0], [0.006, 0.0], [0.016, 0.06], [0.026, 0.12], [0.04, 0.17], [0.034, 0.188], [0.012, 0.196], [0, 0.196]], at + Vector3(0, 0.01, 0), f[2], Vector3.ZERO, 12, Vector3(s, s, s * 0.7))
		_ball(at + Vector3(0, 0.232 * s, 0), 0.0225 * s, f[2], Vector3(0.9, 1.15, 1))
		for x in [-1.0, 1.0]:
			_pipe([at + Vector3(0.036 * x, 0.182, 0) * s, at + Vector3(0.056 * x, 0.13, 0.012) * s, at + Vector3(0.034 * x, 0.12, 0.05) * s], 0.009 * s, f[2])
	return Vector3(0.28, 0.26, 0.16)
