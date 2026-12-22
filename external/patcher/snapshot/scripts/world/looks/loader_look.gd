extends RefCounted
## A station port's cargo loader's look (scripts/world/station/hover_loader.gd drives it): a hover sled - no wheels,
## it rides half a metre over the deck on six hover pads (their faces lit, a pulsing plume of blue under each) and two
## thrusters at its stern. A long, low armoured hull, its flat deck forward (a container rides on it - ContainerLook,
## its length along the sled), a low cab at its stern with a dark visor (a light strip at its foot), headlights at the nose, an amber beacon on
## the roof, hazard bands; a clamp at each end of the deck that rises out of its slot and closes on the container's
## end rail. Meshes: the hull, a clamp's jaw (two of them, the rear one turned round), the plumes (another material:
## additive light, plume_mat) - the hull in the empire's paint (EmpireKit zones). In metres, its forward -z, its
## origin on the floor under its middle (resting: hovering HOVER up).
## No class name (the live-code rule: a new script loaded by path) - load("res://scripts/world/looks/loader_look.gd").
## Edited live in Morpheas (Talos): this file is the "Cargo loader" entry's source.

const HOVER := 0.5             # its hull's underside over the deck at rest
const DECK_H := 1.0            # its deck's top over the floor at rest (a container's bottom when it carries one)
const DECK_Z := -0.45          # a carried container's middle (z)
const DECK_W := 1.5            # the deck's width (it slips between a rack's beams - a container's 2.2 m over it)
const NOSE_Z := -2.15          # the nose
const CAB_Z := 1.3             # where the cab starts
const TAIL_Z := 2.7            # the stern
const CAB_W := 1.0             # the cab's half width
const CAB_H := 1.9             # its roof's height
const PADS := [Vector2(-0.52, -1.5), Vector2(0.52, -1.5), Vector2(-0.52, 0.35), Vector2(0.52, 0.35), Vector2(-0.72, 2.0), Vector2(0.72, 2.0)]
const PAD_R := 0.26            # a hover pad's lit face
const CLAMP_OPEN := Vector3(0, -0.24, -0.22)   # a jaw's way down into its slot and out, open (its own frame)
const LIFT_MAX := 6.6          # how high its thrusters lift its deck over the rest (the warehouse's top rack, a high hatch)
const LIFT_MIN := -0.3         # how low it sinks (just off the deck)

## (Spline cages - props_ec.gd, always) Its ECM's layers: the hull, and its clamp jaw (the moving piece).
const DRESS := "res://scripts/world/looks/hover_dress.gd"   # (the hover craft's pads)
const LAND := "res://scripts/world/looks/land_dress.gd"     # (its lights)
const PEC := "res://scripts/world/models/props_ec.gd"
const LAYERS := [["body", "Loader"], ["glow", "Plumes"], ["part:clamp#*", "Clamps"]]

static var _plume_mat: StandardMaterial3D


## {body (the hull), clamp (one jaw: its inner face at z 0 - the front's turned forward, the rear's turned round),
## plumes (the hover pads' and thrusters' glow, plume_mat's), deck_h, deck_z, hover, clamp_open, clamp_z (the jaws'
## places closed, from the deck's middle), lift_max, lift_min, half (its half size), len}.
## `params`: {empire} (the zones' paint is the material's: EmpireKit.mat("hull", empire)).
static func build(_seed := 0, _params := {}) -> Dictionary:
	var csz: Vector3 = (load("res://scripts/world/looks/container_look.gd") as GDScript).get("SIZE")
	var out := {"body": _body(), "clamp": _clamp(), "plumes": _plumes(), "deck_h": DECK_H, "deck_z": DECK_Z, "hover": HOVER,
		"clamp_open": CLAMP_OPEN, "clamp_z": csz.z * 0.5, "lift_max": LIFT_MAX, "lift_min": LIFT_MIN,
		"half": Vector3(CAB_W, CAB_H * 0.5, (TAIL_Z - NOSE_Z) * 0.5), "len": TAIL_Z - NOSE_Z}
	if (out["body"] as Resource).has_meta("ec_objects"):
		var cz := csz.z * 0.5   # (the jaws closed: the front one at the deck's middle - cz, the rear turned round at + cz)
		var flip := Basis(Vector3.UP, PI)
		out["model"] = load(PEC).model("loader", [["body", "Loader", out["body"]], ["glow", "Plumes", out["plumes"]],
			["part:clamp#F", "Front clamp", out["clamp"], {"part": "clamp#F", "xf": Transform3D(Basis(), Vector3(0, 0, DECK_Z - cz)),
				"pivot": {"at": Vector3(0, 0, DECK_Z - cz), "moves": "slide", "open": CLAMP_OPEN}}],
			["part:clamp#R", "Rear clamp", out["clamp"], {"part": "clamp#R", "xf": Transform3D(flip, Vector3(0, 0, DECK_Z + cz)),
				"pivot": {"at": Vector3(0, 0, DECK_Z + cz), "moves": "slide", "open": flip * CLAMP_OPEN}}]])
	return out


## The plumes' material (shared): additive light, unshaded, its vertex colours the glow (bright at the pad, nothing at
## the tip) - no shadows, no depth writes.
static func plume_mat() -> StandardMaterial3D:
	if _plume_mat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.albedo_color = Color(0.45, 0.75, 1.0)
		_plume_mat = m
	return _plume_mat


static func _body() -> ArrayMesh:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	# The hull: a chamfered loft from the nose to the stern - narrow under the deck (it slips into a rack), wide at the cab.
	var hull := [[NOSE_Z, 0.5, 0.84, HOVER + 0.14, 0.1], [NOSE_Z + 0.22, DECK_W * 0.5, 0.97, HOVER, 0.14], [CAB_Z - 0.12, DECK_W * 0.5, 0.97, HOVER, 0.14],
		[CAB_Z, CAB_W, 1.08, HOVER, 0.18], [TAIL_Z - 0.18, CAB_W, 1.08, HOVER, 0.18], [TAIL_Z, CAB_W - 0.12, 0.98, HOVER + 0.1, 0.14]]
	var hull_zone := func(seg: int, f: int) -> int:
		if f == 4:
			return EmpireKit.IRON
		if f == 2 or f == 6:
			return EmpireKit.ACCENT if seg == 1 or seg == 3 else EmpireKit.MAIN
		return EmpireKit.MAIN
	m.loft(hull, hull_zone)
	# The deck: a steel plate, grip bars across, hazard edges; the clamps' slots at its ends.
	m.boxat(Vector3(DECK_W - 0.08, 0.04, CAB_Z - NOSE_Z - 0.5), Vector3(0, DECK_H - 0.02, (NOSE_Z + 0.22 + CAB_Z - 0.12) * 0.5), EmpireKit.STEEL)
	for k in 9:
		m.boxat(Vector3(DECK_W - 0.3, 0.02, 0.05), Vector3(0, DECK_H - 0.005, NOSE_Z + 0.6 + k * 0.36), EmpireKit.IRON)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.06, 0.03, CAB_Z - NOSE_Z - 0.5), Vector3(sx * (DECK_W * 0.5 - 0.04), DECK_H - 0.01, (NOSE_Z + CAB_Z) * 0.5 + 0.05), EmpireKit.HAZARD)
	for z: float in [DECK_Z - 1.5 - 0.1, DECK_Z + 1.5 + 0.1]:
		m.boxat(Vector3(1.0, 0.02, 0.3), Vector3(0, DECK_H - 0.005, z), EmpireKit.IRON)
	# The hover pads: a housing under the hull each, its lit face down (an engine's blue), a steel ring round it.
	for p: Vector2 in PADS:
		var c := Vector3(p.x, HOVER, p.y)
		load(DRESS).pad(m, c, PAD_R * 0.92, 14)
	# The thrusters: two nozzles in the stern, blue in their throats; a vent grille over them.
	for sx in [-1.0, 1.0]:
		var a := Vector3(sx * 0.55, 0.78, TAIL_Z - 0.1)
		m.cyl(a, a + Vector3(0, 0, 0.22), 0.16, 0.2, EmpireKit.IRON, 14, false)
		m.tone = EmpireKit.LAMP_BLUE
		m.disc(a + Vector3(0, 0, 0.12), Vector3.BACK, Vector3.UP, 0.13, EmpireKit.LAMP, 14)
		m.tone = 0.0
	for k in 4:
		m.boxat(Vector3(1.3, 0.03, 0.03), Vector3(0, 1.0 + k * 0.05, TAIL_Z - 0.02), EmpireKit.STEEL)
	# The cab: low, its visor sloped forward (dark glass), its roof, a sensor bar, the beacon.
	var cab := [[CAB_Z, CAB_W - 0.1, 1.14, 1.06, 0.03], [CAB_Z + 0.5, CAB_W - 0.1, CAB_H, 1.06, 0.16], [TAIL_Z - 0.35, CAB_W - 0.14, CAB_H, 1.06, 0.16],
		[TAIL_Z - 0.2, CAB_W - 0.24, CAB_H - 0.25, 1.06, 0.12]]
	var cab_zone := func(seg: int, f: int) -> int:
		if seg == 0 and (f == 0 or f == 1 or f == 7):
			return EmpireKit.IRON   # (its visor: dark)
		if seg == 1 and (f == 2 or f == 6):
			return EmpireKit.ACCENT
		return EmpireKit.MAIN
	m.loft(cab, cab_zone, false, false)
	var bk: Array = EmpireKit.Mesher.ring(cab[3])   # (its back: armour, louvres and an engine's hatch in it)
	for q: Array in [[0, 1, 2, 7], [7, 2, 3, 6], [6, 3, 4, 5]]:
		m.quad(bk[q[0]], bk[q[1]], bk[q[2]], bk[q[3]], EmpireKit.MAIN, Vector3(0, 1.4, CAB_Z + 0.5))
	m.boxat(Vector3(1.02, 0.4, 0.04), Vector3(0, 1.3, TAIL_Z - 0.19), EmpireKit.IRON)
	for k in 5:
		m.box(Vector3(0.96, 0.02, 0.07), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 1.15 + k * 0.075, TAIL_Z - 0.165)), EmpireKit.STEEL)
	for k in 3:   # (the windscreen: three panes in it, a light along their heads)
		var a := Vector3((k - 1) * 0.58, 1.19, CAB_Z + 0.03)
		var up := Vector3(0, CAB_H - 0.17 - 1.14, 0.5 * (CAB_H - 0.17 - 1.14) / (CAB_H - 1.14))
		var n := Vector3(0, up.z, -up.y).normalized()
		m.panel(a + up * 0.5 + n * 0.02, Vector3(0.25, 0, 0), up * 0.46, EmpireKit.SCREEN if k == 1 else EmpireKit.IRON, n)
	m.boxat(Vector3(1.4, 0.05, 0.12), Vector3(0, CAB_H + 0.02, CAB_Z + 0.55), EmpireKit.HAZARD)
	m.tone = EmpireKit.LAMP_BLUE   # (a light strip along the visor's foot)
	m.boxat(Vector3((CAB_W - 0.1) * 2.0 - 0.1, 0.025, 0.03), Vector3(0, 1.16, CAB_Z + 0.06), EmpireKit.LAMP)
	m.tone = 0.0
	(load(LAND) as GDScript).lights(m, Vector3(0, CAB_H + 0.09, CAB_Z + 0.78), 1.3, 4)
	m.cyl(Vector3(0, CAB_H, CAB_Z + 1.15), Vector3(0, CAB_H + 0.06, CAB_Z + 1.15), 0.09, 0.09, EmpireKit.IRON, 12)
	for k in 4:   # (the beacon: flashing amber)
		var d := Basis(Vector3.UP, k * PI * 0.5) * Vector3(0, 0, 0.065)
		m.panel(Vector3(0, CAB_H + 0.12, CAB_Z + 1.15) + d, Basis(Vector3.UP, k * PI * 0.5) * Vector3(0.06, 0, 0), Vector3(0, 0.06, 0), EmpireKit.LAMP, d, 0.4)
	for sx in [-1.0, 1.0]:   # (its emblem on the cab's flanks)
		m.disc(Vector3(sx * (CAB_W - 0.08), 1.45, CAB_Z + 1.05), Vector3(sx, 0, 0), Vector3.UP, 0.2, EmpireKit.ROUNDEL, 18)
	# (2026-12-22: its armour - inside its old width, so it slips between the racks as before: plates along the deck's
	# flanks with a line of light over them, the windscreen's frame, intakes behind the cab, louvres on its flanks, a fin
	# and an aerial on the roof, petals round its thrusters)
	for sx: float in [-1.0, 1.0]:
		var dx := sx * (DECK_W * 0.5 - 0.004)
		for k in 3:
			var z := NOSE_Z + 0.78 + k * 1.02
			m.boxat(Vector3(0.03, 0.2, 0.9), Vector3(dx, 0.73, z), EmpireKit.MAIN)
			m.boxat(Vector3(0.036, 0.2, 0.1), Vector3(dx, 0.73, z - 0.34), EmpireKit.ACCENT)
			m.boxat(Vector3(0.036, 0.03, 0.6), Vector3(dx, 0.71, z + 0.08), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_BLUE
		m.boxat(Vector3(0.03, 0.018, 3.0), Vector3(dx, 0.87, NOSE_Z + 1.85), EmpireKit.LAMP)
		m.tone = 0.0
		var wx := sx * (CAB_W - 0.13)
		m.cyl(Vector3(wx, 1.13, CAB_Z - 0.01), Vector3(wx - sx * 0.12, CAB_H, CAB_Z + 0.49), 0.035, 0.035, EmpireKit.STEEL, 8)
		m.cyl(Vector3(sx * 0.3, 1.13, CAB_Z - 0.01), Vector3(sx * 0.27, CAB_H, CAB_Z + 0.49), 0.02, 0.02, EmpireKit.STEEL, 6)
		for k in 4:
			m.boxat(Vector3(0.04, 0.03, 0.34), Vector3(sx * (CAB_W - 0.1), 1.24 + k * 0.07, CAB_Z + 0.62), EmpireKit.STEEL)
		m.boxat(Vector3(0.24, 0.05, 0.5), Vector3(sx * (CAB_W - 0.15), 1.1, TAIL_Z - 0.42), EmpireKit.IRON)
		m.boxat(Vector3(0.02, 0.2, 0.62), Vector3(sx * (CAB_W - 0.003), 0.8, CAB_Z + 0.7), EmpireKit.STEEL)
		var tc := Vector3(sx * 0.55, 0.78, TAIL_Z + 0.09)
		for k in 6:
			var q := Basis(Vector3.BACK, TAU * k / 6.0)
			m.box(Vector3(0.12, 0.02, 0.14), Transform3D(q, tc + q * Vector3(0, 0.19, 0)), EmpireKit.STEEL)
		m.boxat(Vector3(0.3, 0.1, 0.05), Vector3(sx * 0.32, 0.7, NOSE_Z + 0.01), EmpireKit.IRON)   # (the headlights' housings)
	for x: float in [-0.42, 0.42]:   # (two low fins along its roof)
		m.boxat(Vector3(0.05, 0.12, 0.62), Vector3(x, CAB_H + 0.04, TAIL_Z - 0.62), EmpireKit.ACCENT)
	m.cyl(Vector3(-0.55, CAB_H - 0.02, CAB_Z + 1.0), Vector3(-0.55, CAB_H + 0.45, CAB_Z + 1.06), 0.015, 0.01, EmpireKit.STEEL, 6)
	# The nose: a hazard band, headlights; tail lamps at the stern.
	m.panel(Vector3(0, 0.78, NOSE_Z - 0.005), Vector3(0.42, 0, 0), Vector3(0, 0.05, 0), EmpireKit.HAZARD, Vector3.FORWARD)
	for sx in [-1.0, 1.0]:
		m.tone = EmpireKit.LAMP_WHITE
		m.panel(Vector3(sx * 0.32, 0.7, NOSE_Z - 0.012), Vector3(0.11, 0, 0), Vector3(0, 0.03, 0), EmpireKit.LAMP, Vector3.FORWARD)
		m.tone = EmpireKit.LAMP_RED
		m.panel(Vector3(sx * 0.85, 0.85, TAIL_Z - 0.17), Vector3(0.07, 0, 0), Vector3(0, 0.05, 0), EmpireKit.LAMP, Vector3.BACK)
		m.tone = 0.0
	return load(PEC).commit(m)


## One clamp jaw (its frame: x across, z inward - toward the container's end - its inner face at z 0; y as the
## sled's): a block that rises out of the deck's slot, a lip over the container's end rail, hazard stripes outside.
static func _clamp() -> ArrayMesh:
	var m: EmpireKit.Mesher = load(PEC).mesher()
	m.boxat(Vector3(0.9, 0.26, 0.12), Vector3(0, DECK_H + 0.07, -0.07), EmpireKit.IRON)
	m.boxat(Vector3(0.9, 0.04, 0.12), Vector3(0, DECK_H + 0.18, 0.04), EmpireKit.STEEL)
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.08, 0.3, 0.16), Vector3(sx * 0.38, DECK_H + 0.04, -0.09), EmpireKit.STEEL)
	m.panel(Vector3(0, DECK_H + 0.07, -0.135), Vector3(0.34, 0, 0), Vector3(0, 0.05, 0), EmpireKit.HAZARD, Vector3.FORWARD)
	return load(PEC).commit(m)


## The plumes: a cone of light down from each hover pad to the deck, two short ones out of the thrusters - bright at
## their roots, nothing at their tips (vertex colours; plume_mat adds them).
static func _plumes() -> ArrayMesh:
	var q: Variant = load(PEC).fx() if load(PEC).use_ec() else null   # (spline cages: props_ec.fx_*; the stand-in builds SurfaceTool triangles)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cone := func(a: Vector3, b: Vector3, ra: float, rb: float, ca: Color) -> void:
		if q != null:
			load(PEC).fx_cone(q, a, b, ra, rb, ca, 14)
			return
		var ax := (b - a).normalized()
		var side := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := ax.cross(side)
		var seg := 14
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := side * cos(a0) + up * sin(a0)
			var d1 := side * cos(a1) + up * sin(a1)
			for v: Array in [[a + d0 * ra, ca], [b + d0 * rb, Color(0, 0, 0, 0)], [a + d1 * ra, ca], [a + d1 * ra, ca], [b + d0 * rb, Color(0, 0, 0, 0)], [b + d1 * rb, Color(0, 0, 0, 0)]]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	for p: Vector2 in PADS:
		var c := Vector3(p.x, HOVER - 0.02, p.y)
		cone.call(c, c + Vector3(0, -HOVER + 0.04, 0), PAD_R * 0.95, PAD_R * 1.6, Color(0.35, 0.65, 1.0, 0.85))
		cone.call(c, c + Vector3(0, -HOVER * 0.6, 0), PAD_R * 0.6, PAD_R * 0.3, Color(0.7, 0.88, 1.0, 1.0))
	for sx in [-1.0, 1.0]:
		var a := Vector3(sx * 0.55, 0.78, TAIL_Z + 0.08)
		cone.call(a, a + Vector3(0, 0, 0.7), 0.12, 0.03, Color(0.5, 0.78, 1.0, 0.9))
	if q != null:
		return load(PEC).fx_mesh(q)
	return st.commit()
