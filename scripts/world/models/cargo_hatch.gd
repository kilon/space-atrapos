extends RefCounted
## A ship's cargo hatch (no class name - loaded by path: CosmosShip, CosmosNpcShip): a doorway in its starboard flank
## into its hold (its hole in the hull ShipKit.fuselage's - the design's lay "hatch"; its passage through to the hold
## the insides' - ShipInteriorLook.hatch_passage), shut by a leaf hinged at its sill that swings out and down level -
## a lip the station's loader sets its crates on (HangarLoader) - and up again. Its leaf a child of the ship's
## ("CargoHatch", made if missing), its state the ship's metas ("cargo_to" where it's going: 0 shut, 1 open;
## "cargo_k" where it is).
##   const Hatch := preload("res://scripts/world/models/cargo_hatch.gd")
##   Hatch.step(ship, holder, hatch, emp, delta)       # each frame
##   Hatch.door_of(hatch, hold_x)                      # its points: at, out, lip, inside

const OPEN_TIME := 2.4        # s from shut to open
const LEAF_T := 0.12          # its leaf's thickness

static var _meshes := {}      # (its leaves, one a size: shared)


## Its points (ship space) from its lay `hatch` ({z0, z1, y0, y1, x}) and the hold's wall's x `hold_x`: {at (its sill's
## middle at the hull's face), out (outward), w, h, lip (the open leaf's outer edge, at its sill's height), inside (on
## the hold's floor, in from its doorway)}.
static func door_of(hatch: Dictionary, hold_x: float) -> Dictionary:
	if hatch.is_empty():
		return {}
	var zc := (float(hatch["z0"]) + float(hatch["z1"])) * 0.5
	var h := float(hatch["y1"]) - float(hatch["y0"])
	var at := Vector3(float(hatch["x"]), float(hatch["y0"]), zc)
	return {"at": at, "out": Vector3.RIGHT, "w": float(hatch["z1"]) - float(hatch["z0"]), "h": h, "lip": at + Vector3(h + LEAF_T, LEAF_T, 0),
		"inside": Vector3(hold_x - 1.0, float(hatch["y0"]), zc)}


## (A mesh) Its leaf `w` along the ship, `h` high, its hinge at 0 (its sill's outer edge), up +y, its outer face at x 0:
## plates in a frame, ribs across its inside (treads, laid down as a lip), hazard stripes along its edges, its hinge's
## knuckles.
static func leaf_mesh(w: float, h: float) -> ArrayMesh:
	var key := "%.2f/%.2f" % [w, h]
	if _meshes.has(key):
		return _meshes[key]
	var m := EmpireKit.Mesher.new()
	var t := LEAF_T
	m.boxat(Vector3(t, h, w), Vector3(-t * 0.5, h * 0.5, 0), EmpireKit.MAIN)
	for sz in [-1.0, 1.0]:   # (its frame)
		m.boxat(Vector3(t + 0.02, h, 0.12), Vector3(-t * 0.5, h * 0.5, sz * (w * 0.5 - 0.06)), EmpireKit.IRON)
	m.boxat(Vector3(t + 0.02, 0.12, w), Vector3(-t * 0.5, h - 0.06, 0), EmpireKit.IRON)
	m.boxat(Vector3(0.02, 0.16, w * 0.8), Vector3(0.005, h * 0.62, 0), EmpireKit.ACCENT)   # (a band across its outside)
	var n := int(h / 0.3)
	for k in n:   # (treads across its inside: a lip to roll crates over once it's down)
		m.boxat(Vector3(0.04, 0.06, w - 0.3), Vector3(-t - 0.02, 0.25 + k * 0.3, 0), EmpireKit.STEEL)
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(0.015, h - 0.2, 0.08), Vector3(-t - 0.01, h * 0.5, sz * (w * 0.5 - 0.2)), EmpireKit.HAZARD)
	for k in 3:   # (its hinge)
		var z := lerpf(-w * 0.5 + 0.3, w * 0.5 - 0.3, k / 2.0)
		m.cyl(Vector3(-t * 0.5, 0, z - 0.2), Vector3(-t * 0.5, 0, z + 0.2), 0.07, 0.07, EmpireKit.STEEL, 8)
	var mesh := m.commit()
	_meshes[key] = mesh
	return mesh


## (Each frame) The hatch of `ship` (its leaf a child of `holder`, made if missing; `hatch` its lay's) moved along: open
## or shut as "cargo_to" says - its leaf swung out and down about its sill.
static func step(ship: Node3D, holder: Node3D, hatch: Dictionary, emp: String, delta: float) -> void:
	if hatch.is_empty() or holder == null:
		return
	var leaf := holder.get_node_or_null("CargoHatch") as MeshInstance3D
	var w := float(hatch["z1"]) - float(hatch["z0"]) + 0.3
	var h := float(hatch["y1"]) - float(hatch["y0"]) + 0.15
	if leaf == null:
		leaf = MeshInstance3D.new()
		leaf.name = "CargoHatch"
		leaf.mesh = leaf_mesh(w, h)
		leaf.material_override = EmpireKit.mat("hull", emp) if emp != "" else EmpireKit.mat("hull")
		holder.add_child(leaf)
	leaf.position = Vector3(float(hatch["x"]) + 0.03, float(hatch["y0"]) - 0.05, (float(hatch["z0"]) + float(hatch["z1"])) * 0.5)
	var to := float(ship.get_meta("cargo_to", 0.0))
	var k := move_toward(float(ship.get_meta("cargo_k", 0.0)), to, delta / OPEN_TIME)
	ship.set_meta("cargo_k", k)
	leaf.rotation = Vector3(0, 0, -PI * 0.5 * smoothstep(0.0, 1.0, k))
	_lamp(holder, hatch, emp, k)


## Its floodlight (a child of `holder`, "CargoLamp", made if missing): a lamp in a hood over the doorway, outside,
## lighting the lip, the deck under it and the loader at work - lit while the hatch is open (or opening); no shadows.
static func _lamp(holder: Node3D, hatch: Dictionary, emp: String, k: float) -> void:
	var lamp := holder.get_node_or_null("CargoLamp") as Node3D
	if lamp == null:
		lamp = Node3D.new()
		lamp.name = "CargoLamp"
		var mi := MeshInstance3D.new()
		mi.name = "Hood"
		mi.mesh = _hood_mesh()
		mi.material_override = EmpireKit.mat("hull", emp) if emp != "" else EmpireKit.mat("hull")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(mi)
		var sp := SpotLight3D.new()
		sp.name = "Flood"
		sp.light_color = Color(1.0, 0.9, 0.75)
		sp.spot_range = 14.0
		sp.spot_angle = 58.0
		sp.spot_attenuation = 0.8
		sp.shadow_enabled = false
		sp.distance_fade_enabled = true   # (out of sight far off: not drawn)
		sp.distance_fade_begin = 120.0
		sp.distance_fade_length = 30.0
		sp.rotation = Vector3(-PI * 0.5 + 0.55, 0, 0)   # (down and out: its -z towards the deck beyond the lip)
		sp.position = Vector3(0, -0.12, 0)
		lamp.add_child(sp)
		holder.add_child(lamp)
	lamp.position = Vector3(float(hatch["x"]) + 0.12, float(hatch["y1"]) + 0.45, (float(hatch["z0"]) + float(hatch["z1"])) * 0.5)
	lamp.rotation = Vector3(0, -PI * 0.5, 0)   # (its -z outward: +x, off the starboard flank)
	var sp := lamp.get_node("Flood") as SpotLight3D
	sp.visible = k > 0.01
	sp.light_energy = 4.0 * smoothstep(0.0, 0.3, k)


static var _hood: ArrayMesh


## (A mesh) The floodlight's hood: a bracket off the hull, a housing, its lit face down and out (its -z outward).
static func _hood_mesh() -> ArrayMesh:
	if _hood == null:
		var m := EmpireKit.Mesher.new()
		m.boxat(Vector3(0.7, 0.08, 0.3), Vector3(0, 0.04, 0.05), EmpireKit.IRON)   # (its bracket on the hull)
		m.boxat(Vector3(0.62, 0.2, 0.36), Vector3(0, -0.04, -0.2), EmpireKit.STEEL)   # (the housing)
		m.tone = EmpireKit.LAMP_WHITE
		m.boxat(Vector3(0.52, 0.03, 0.28), Vector3(0, -0.15, -0.22), EmpireKit.LAMP)   # (its lit face)
		m.tone = 0.0
		_hood = m.commit()
	return _hood
