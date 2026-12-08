extends RefCounted
## A station's cargo loader's look (HangarLoader drives it - scripts/world/station/hangar_loader.gd): a small
## four-wheeled lift truck - a low chassis on its wheels, the counterweight over its rear axle (hazard stripes), a
## driver's seat under a roll cage with its roof, a steering column, a screen, headlights and an amber beacon on
## the roof; at its front the mast (two steel rails, its tilt rams), the inner stage that slides up out of it, and
## the carriage with its two forks that rides up the mast. Three meshes, so the mast and the forks move: the body,
## the inner stage, the forks - in the empire's hull paint (EmpireKit zones). In metres, its forward -z, its
## origin on the floor under the middle of its chassis.
## No class name (the live-code rule: a new script loaded by path) - load("res://scripts/world/looks/loader_look.gd").
## Edited live in Morpheas (Talos): this file is the "Cargo loader" entry's source.

const WHEEL_R := 0.34          # the wheels' radius
const WHEEL_W := 0.26          # their width
const TRACK := 0.72            # the wheels' middles out from the middle (each side)
const AXLES := [-0.75, 0.95]   # the front and rear axles' z
const CHASSIS := Vector3(1.3, 0.5, 2.5)
const CAB_H := 2.25            # its roof's height
const MAST_Z := -1.05          # the mast's rails (z)
const MAST_H := 2.45           # the outer mast's height
const STAGE_H := 2.4           # the inner stage's length
const STAGE_RISE := 2.1        # how far the inner stage slides up out of the mast
const FORK_LEN := 1.2          # the forks' blades
const FORK_GAP := 0.3          # each fork out from the middle
const LIFT_MAX := 4.4          # the forks' top at the most (m over the floor)
const CRATE_AT := -0.62        # a crate's middle on the forks (z, from the carriage's face)


## {body, mast (the inner stage), forks (the carriage, its forks) - ArrayMeshes; mast_at / forks_at (where their
## nodes sit, the forks' top at their origin), fork_len, lift_max, crate_at (a crate's middle on the forks, from
## forks_at), reach (from its origin forward to a crate's middle on the forks), half (its half size)}.
## `params`: {empire} (the zones' paint is the material's: EmpireKit.mat("hull", empire)).
static func build(_seed := 0, _params := {}) -> Dictionary:
	var forks_at := Vector3(0, 0, MAST_Z - 0.17)
	return {"body": _body(), "mast": _stage(), "forks": _forks(), "mast_at": Vector3(0, 0, MAST_Z - 0.06), "forks_at": forks_at,
		"fork_len": FORK_LEN, "lift_max": LIFT_MAX, "crate_at": CRATE_AT, "reach": -(forks_at.z + CRATE_AT),
		"half": Vector3(TRACK + WHEEL_W * 0.5, CAB_H * 0.5, 1.5)}


## Where the inner stage stands for the forks at `h` (their top over the floor): the carriage rides the outer mast
## first, then the stage slides up with it.
static func stage_y(h: float) -> float:
	return clampf(h - (MAST_H - 0.55), 0.0, STAGE_RISE)


static func _body() -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	# The chassis, its skirts, the counterweight over the rear axle (hazard stripes across its back).
	m.boxat(CHASSIS, Vector3(0, 0.52, 0.1), EmpireKit.MAIN)
	m.boxat(Vector3(CHASSIS.x + 0.04, 0.08, CHASSIS.z - 0.2), Vector3(0, 0.3, 0.1), EmpireKit.IRON)
	m.boxat(Vector3(1.34, 0.78, 0.62), Vector3(0, 0.98, 1.12), EmpireKit.ACCENT)
	m.cyl(Vector3(-0.67, 0.98, 1.43), Vector3(0.67, 0.98, 1.43), 0.39, 0.39, EmpireKit.ACCENT, 16)
	for k in 5:
		m.boxat(Vector3(0.14, 0.62, 0.02), Vector3(-0.52 + k * 0.26, 0.98, 1.83), EmpireKit.HAZARD, 0.0)
	m.boxat(Vector3(1.2, 0.05, 1.1), Vector3(0, 0.79, 0.05), EmpireKit.STEEL)   # (the floor plate)
	# The wheels: tyres, hubs.
	for z: float in AXLES:
		for sx in [-1.0, 1.0]:
			var c := Vector3(sx * TRACK, WHEEL_R, z)
			m.cyl(c - Vector3(WHEEL_W * 0.5, 0, 0), c + Vector3(WHEEL_W * 0.5, 0, 0), WHEEL_R, WHEEL_R, EmpireKit.IRON, 18)
			m.cyl(c + Vector3(sx * WHEEL_W * 0.5, 0, 0), c + Vector3(sx * (WHEEL_W * 0.5 + 0.02), 0, 0), WHEEL_R * 0.55, WHEEL_R * 0.55, EmpireKit.STEEL, 12)
			m.boxat(Vector3(WHEEL_W + 0.08, 0.06, WHEEL_R * 2.3), Vector3(sx * TRACK, WHEEL_R * 2.0 + 0.06, z), EmpireKit.MAIN)   # (its mudguard)
	# The driver's seat, the steering column and wheel, a screen.
	m.boxat(Vector3(0.56, 0.12, 0.5), Vector3(0, 1.08, 0.42), EmpireKit.LEATHER)
	m.boxat(Vector3(0.56, 0.62, 0.12), Vector3(0, 1.42, 0.7), EmpireKit.LEATHER)
	m.cyl(Vector3(0, 0.82, -0.42), Vector3(0, 1.42, -0.18), 0.04, 0.04, EmpireKit.STEEL, 8)
	m.cyl(Vector3(0, 1.43, -0.2), Vector3(0, 1.47, -0.15), 0.19, 0.19, EmpireKit.IRON, 16)
	m.boxat(Vector3(0.9, 0.36, 0.22), Vector3(0, 0.98, -0.5), EmpireKit.STEEL)   # (the dash)
	m.panel(Vector3(0.28, 1.2, -0.47), Vector3(0.1, 0, 0), Vector3(0, -0.07, -0.02), EmpireKit.SCREEN, Vector3(0, 0.3, 1))
	# The roll cage and its roof; headlights at its front posts, the beacon on top.
	for c: Vector2 in [Vector2(-0.6, -0.5), Vector2(0.6, -0.5), Vector2(-0.6, 0.85), Vector2(0.6, 0.85)]:
		m.cyl(Vector3(c.x, 0.78, c.y), Vector3(c.x, CAB_H, c.y + (0.0 if c.y > 0.0 else 0.12)), 0.045, 0.045, EmpireKit.STEEL, 8)
	m.boxat(Vector3(1.36, 0.06, 1.55), Vector3(0, CAB_H + 0.03, 0.2), EmpireKit.MAIN)
	m.boxat(Vector3(1.4, 0.03, 0.08), Vector3(0, CAB_H + 0.07, -0.55), EmpireKit.HAZARD)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.16, 0.1, 0.06), Vector3(sx * 0.6, 1.75, -0.4), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_WHITE
		m.boxat(Vector3(0.12, 0.07, 0.02), Vector3(sx * 0.6, 1.75, -0.435), EmpireKit.LAMP)
		m.tone = EmpireKit.LAMP_RED
		m.boxat(Vector3(0.12, 0.08, 0.02), Vector3(sx * 0.5, 0.62, 1.84), EmpireKit.LAMP)
		m.tone = 0.0
	m.cyl(Vector3(0, CAB_H + 0.06, 0.55), Vector3(0, CAB_H + 0.12, 0.55), 0.09, 0.09, EmpireKit.IRON, 12)
	m.tone = EmpireKit.LAMP_RED
	m.cyl(Vector3(0, CAB_H + 0.12, 0.55), Vector3(0, CAB_H + 0.26, 0.55), 0.07, 0.06, EmpireKit.LAMP, 12)
	m.tone = 0.0
	# The outer mast: two rails up from the front axle, cross members, its tilt rams back to the chassis.
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.12, MAST_H, 0.16), Vector3(sx * 0.42, 0.18 + MAST_H * 0.5, MAST_Z), EmpireKit.STEEL)
		m.cyl(Vector3(sx * 0.42, 1.0, MAST_Z + 0.08), Vector3(sx * 0.5, 0.75, -0.45), 0.05, 0.05, EmpireKit.IRON, 8)
		m.cyl(Vector3(sx * 0.5, 0.75, -0.45), Vector3(sx * 0.5, 0.72, -0.25), 0.035, 0.035, EmpireKit.STEEL, 8)
	for y: float in [0.3, MAST_H + 0.1]:
		m.boxat(Vector3(0.96, 0.1, 0.12), Vector3(0, y, MAST_Z + 0.02), EmpireKit.IRON)
	return m.commit()


## The inner stage: two rails (its foot at y 0), a crossbar at its top and at its foot, the lift chain's sheave.
static func _stage() -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.1, STAGE_H, 0.12), Vector3(sx * 0.31, 0.25 + STAGE_H * 0.5, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.72, 0.1, 0.1), Vector3(0, 0.25 + STAGE_H, 0), EmpireKit.IRON)
	m.boxat(Vector3(0.72, 0.08, 0.1), Vector3(0, 0.3, 0), EmpireKit.IRON)
	m.cyl(Vector3(-0.08, 0.15 + STAGE_H, 0.02), Vector3(0.08, 0.15 + STAGE_H, 0.02), 0.1, 0.1, EmpireKit.ACCENT, 12)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.03, STAGE_H - 0.2, 0.03), Vector3(sx * 0.12, 0.25 + STAGE_H * 0.5, 0.07), EmpireKit.IRON)   # (its chains)
	return m.commit()


## The carriage and its forks (the blades' top at y 0, the carriage's face at z 0; the blades out to -z): a backrest
## of bars, a hazard band, the two forks - each a shank down the carriage and a tapered blade.
static func _forks() -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	m.boxat(Vector3(1.1, 0.14, 0.08), Vector3(0, 0.12, 0.04), EmpireKit.STEEL)
	m.boxat(Vector3(1.1, 0.14, 0.08), Vector3(0, 0.62, 0.04), EmpireKit.STEEL)
	m.boxat(Vector3(1.1, 0.05, 0.085), Vector3(0, 0.37, 0.04), EmpireKit.HAZARD)
	for k in 6:   # (the backrest)
		var x := -0.5 + k * 0.2
		m.boxat(Vector3(0.04, 0.75, 0.04), Vector3(x, 0.9, 0.06), EmpireKit.STEEL)
	m.boxat(Vector3(1.1, 0.06, 0.06), Vector3(0, 1.28, 0.06), EmpireKit.STEEL)
	for sx in [-1.0, 1.0]:
		var x: float = sx * FORK_GAP
		m.boxat(Vector3(0.12, 0.72, 0.06), Vector3(x, 0.32, -0.03), EmpireKit.IRON)
		m.boxat(Vector3(0.12, 0.05, FORK_LEN), Vector3(x, -0.025, -FORK_LEN * 0.5), EmpireKit.IRON)
		m.boxat(Vector3(0.1, 0.012, FORK_LEN - 0.1), Vector3(x, 0.004, -FORK_LEN * 0.5 + 0.02), EmpireKit.STEEL)
	return m.commit()
