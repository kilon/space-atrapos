extends RefCounted
## The god's statue in a city's temple (town_temple.gd keeps the temple; this file only the look): a colossus, the
## empire's own god on a stepped base - drawn into the town's builder (CosmosTown.Builder: its palette slots, one
## mesh with the town), solid to walk round:
##   Minoa - the Great Goddess (Potnia): a flounced skirt of red and gold tiers, a tight bodice, her arms raised
##     holding two bronze snakes, a tall gold crown; horns of consecration on her base;
##   Athens - Athena, gold and ivory: a gilt peplos in deep folds, the aegis on her breast with the Gorgon's face, a
##     crested helmet; a winged Victory on her right palm, her left hand on a great shield, the spear in its crook;
##   Sparta - Apollo of Amyklai: a bronze pillar of a body, a crested helmet over the face, a spear upright in
##     his right hand, a gilt bow in his left;
##   Mycenae - Hera enthroned: a high-backed throne, her robe falling over her knees to a footstool, a tall crown and
##     a veil, a gold sceptre in her left hand, a pomegranate in her right;
##   Ionia - Artemis of Ephesos: an ebony face and hands, her body a sheath of panels in lapis and marble, rows of
##     gold ornaments on her breast, a towered crown before a gold disc, her forearms held out, woollen fillets
##     hanging from her hands to the ground;
##   the Cyclades - Apollo of Delos: a marble youth, a step forward, fists at his sides, long hair, a laurel wreath
##     of gold, a gilt bow in his left hand.
## Shapes are lofts through ellipses (a robe's folds rippled round them), tubes and blobs - smooth normals, no
## textures: the town's building shader colours each slot (marble, gold, bronze, the empire's colours).
## No class name (the live-code rule): load("res://scripts/world/looks/temple_statue_look.gd").
## Edited live in Morpheas (Talos > Morpheas > Towns > "Temple statues": this file is its source).

const HEIGHT := 7.0          # m: the figure, its feet (a throne's foot) to the top of its crown
const PLINTH := 1.2          # m: the base it stands on
const BASE_W := 4.6          # m: the base across its front
const BASE_D := 4.4          # m: and deep
const SEGS := 16             # round a limb's or a head's loft
const ROBE_SEGS := 48        # round a robe (its folds want them)
const FOLDS := 12            # a robe's folds round it
## Whose statue stands in each empire's temple.
const GOD_OF := {"minoa": "potnia", "athens": "athena", "sparta": "amyklaios", "mycenae": "hera", "ionia": "ephesia",
	"cyclades": "delios", "": "potnia"}
## Each figure's top (its own units: a standing figure's head is at 1.0): the figure is scaled to HEIGHT by it.
const TOP := {"potnia": 1.08, "athena": 1.06, "amyklaios": 1.14, "hera": 0.88, "ephesia": 1.13, "delios": 1.01}

const UP := Vector3.UP


## The entry point (Morpheas): the statue of `params.empire`'s god on its base, by itself - {mesh, tris, solids}.
static func build(seed: int, params: Dictionary) -> Dictionary:
	var b := CosmosTown.Builder.new()
	b.rng.seed = seed
	var emp := str(params.get("empire", "minoa"))
	b.emp = emp
	b.taper = float((CosmosTown.LOOKS.get(emp, CosmosTown.LOOKS[""]) as Array)[12])
	draw(b, Vector3.ZERO, Vector3.BACK, float(params.get("height", HEIGHT)), emp)
	if CosmosTown.use_ec():   # (as an ECurve cage - track D3, town_ec.gd)
		var arr: Array = load("res://scripts/world/life/town_ec.gd").look_arrays(_arr(b), {}, "statue")
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return {"mesh": m, "tris": (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, "solids": b.solids}
	return {"mesh": b.mesh(), "tris": b.idx.size() / 3, "solids": b.solids}


static func _arr(b) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.verts
	a[Mesh.ARRAY_NORMAL] = b.norms
	a[Mesh.ARRAY_COLOR] = b.cols
	a[Mesh.ARRAY_INDEX] = b.idx
	return a


## Empire `emp`'s god into builder `b`: its base's foot's middle at `at`, facing `face` (level), the figure `h` m tall
## over its base. Solid: its base, the figure's bulk.
static func draw(b, at: Vector3, face: Vector3, h: float, emp: String) -> void:
	var god: String = GOD_OF.get(emp, "potnia")
	var f := Vector3(face.x, 0, face.z).normalized()
	var r := UP.cross(f).normalized()
	_base(b, at, f, r, emp)
	var F := {"o": at + UP * PLINTH, "r": r, "f": f, "s": h / float(TOP[god])}
	match god:
		"athena":
			_athena(b, F)
		"amyklaios":
			_amyklaios(b, F)
		"hera":
			_hera(b, F)
		"ephesia":
			_ephesia(b, F)
		"delios":
			_delios(b, F)
		_:
			_potnia(b, F)
	# (the figure's bulk: one solid over the base's top - nothing walks into the god)
	var s: float = F["s"]
	_solid(b, F["o"], r * (0.2 * s), UP * (float(TOP[god]) * s), f * (0.2 * s))


## How tall `emp`'s god stands over its base (m) - HEIGHT.
static func height_of(_emp: String) -> float:
	return HEIGHT


# --- The base -----------------------------------------------------------------------------

## A stepped base: a low step, the block (the empire's band round it: its fresco slot), a gilt moulding, its top.
static func _base(b, at: Vector3, f: Vector3, r: Vector3, emp: String) -> void:
	var w := BASE_W * 0.5
	var d := BASE_D * 0.5
	_obox(b, at + UP * 0.12, r * (w + 0.3), UP * 0.12, f * (d + 0.3), CosmosTown.STONE)
	_obox(b, at + UP * (0.24 + (PLINTH - 0.46) * 0.5), r * w, UP * ((PLINTH - 0.46) * 0.5), f * d, CosmosTown.PALE if emp != "sparta" else CosmosTown.STONE)
	_obox(b, at + UP * (PLINTH * 0.55), r * (w + 0.03), UP * 0.16, f * (d + 0.03), CosmosTown.FRESCO)
	_obox(b, at + UP * (PLINTH - 0.11), r * (w + 0.12), UP * 0.11, f * (d + 0.12), CosmosTown.GILT)
	_solid(b, at, r * (w + 0.3), UP * PLINTH, f * (d + 0.3))
	if emp == "minoa" or emp == "":   # (the horns of consecration on its front)
		var p := at + f * (d + 0.02) + UP * (PLINTH * 0.3)
		for sd: float in [-1.0, 1.0]:
			var pts: Array = []
			var rad: Array = []
			for k in 6:
				var q := k / 5.0
				pts.append(p + r * sd * (0.3 + 0.18 * q * q) + UP * (0.5 * q) + f * 0.06)
				rad.append(lerpf(0.09, 0.03, q))
			b.tube(pts, rad, 8, CosmosTown.GILT)
		_obox(b, p + f * 0.06 + UP * 0.02, r * 0.55, UP * 0.06, f * 0.08, CosmosTown.GILT)


# --- The gods -----------------------------------------------------------------------------

## The Great Goddess: flounced skirt, bodice, arms raised with the snakes, a tall crown.
static func _potnia(b, F: Dictionary) -> void:
	var tiers := 5
	for i in tiers:   # (the flounces: each a bell over the next, red and gold by turns)
		var y0 := 0.6 - i * 0.12
		var y1 := y0 - 0.135
		var r0 := 0.07 + i * 0.012
		var r1 := r0 + 0.028
		var rings := [_ring(F, y0, r0, r0 * 0.82), _ring(F, lerpf(y0, y1, 0.6), r0 + 0.012, (r0 + 0.012) * 0.82, 0.03),
			_ring(F, y1, r1, r1 * 0.82, 0.04), _ring(F, y1 - 0.004, r1 - 0.012, (r1 - 0.012) * 0.82)]
		_loft(b, rings, ROBE_SEGS, CosmosTown.RED if i % 2 == 0 else CosmosTown.GILT, FOLDS)
	_toes(b, F, 0.115, CosmosTown.PALE)
	# (the bodice: a narrow waist, a gilt belt; the shoulders bare, the skin ivory)
	_loft(b, [_ring(F, 0.58, 0.07, 0.056), _ring(F, 0.64, 0.066, 0.052), _ring(F, 0.72, 0.084, 0.058), _ring(F, 0.77, 0.09, 0.056)], SEGS, CosmosTown.RED, 0, 1)
	_loft(b, [_ring(F, 0.6, 0.073, 0.059), _ring(F, 0.63, 0.072, 0.058)], SEGS, CosmosTown.GILT)
	_shoulders(b, F, CosmosTown.PALE, 0.77)
	_head(b, F, CosmosTown.PALE, CosmosTown.DARK, true)
	# (the crown: a tall gold polos, a band of rosettes)
	_loft(b, [_ring(F, 0.975, 0.047, 0.05, 0.0, 0.0, -0.004), _ring(F, 1.03, 0.05, 0.053, 0.0, 0.0, -0.004), _ring(F, 1.08, 0.056, 0.058, 0.0, 0.0, -0.004)], SEGS, CosmosTown.GILT, 0, 2)
	for k in 5:
		var a := -0.9 + k * 0.45
		b.disc(_p(F, sin(a) * 0.051, 1.02, cos(a) * 0.054 - 0.004), (F["r"] * sin(a) + F["f"] * cos(a)).normalized(), 0.008 * F["s"], 0.004 * F["s"], CosmosTown.RED, 6)
	# (her arms raised from the elbows, a snake in each fist)
	for sd: float in [-1.0, 1.0]:
		var w := _arm(b, F, sd, [Vector3(0.1, 0.785, 0.0), Vector3(0.17, 0.74, 0.04), Vector3(0.2, 0.9, 0.07)], CosmosTown.PALE, CosmosTown.PALE)
		_fist(b, F, w, Vector3(0, 1, 0.1), sd, CosmosTown.PALE)
		var pts: Array = []
		var rad: Array = []
		for k in 9:   # (its body down from the fist, round, and up out of it to its head)
			var q := k / 8.0
			pts.append(_p(F, sd * (0.2 + 0.025 * sin(q * 9.0)), 0.84 + 0.2 * q, 0.07 + 0.02 * cos(q * 7.0)))
			rad.append(lerpf(0.008, 0.012, sin(q * PI)) * F["s"])
		b.tube(pts, rad, 6, TownLamps.BRONZE)
		_blob(b, _p(F, sd * (0.2 + 0.025 * sin(9.0)), 1.045, 0.075), F["r"] * (0.012 * F["s"]), UP * (0.009 * F["s"]), F["f"] * (0.018 * F["s"]), TownLamps.BRONZE, 8, 4)


## Athena, gold and ivory: the peplos, the aegis, the helmet; Victory on her palm, the shield, the spear.
static func _athena(b, F: Dictionary) -> void:
	_robe(b, F, CosmosTown.GILT)
	_toes(b, F, 0.1, CosmosTown.PALE)
	# (the aegis over her breast and shoulders: gilt scales, the Gorgon's face in ivory)
	_loft(b, [_ring(F, 0.68, 0.082, 0.06), _ring(F, 0.74, 0.094, 0.064), _ring(F, 0.79, 0.11, 0.062), _ring(F, 0.825, 0.074, 0.046)], SEGS, TownLamps.BRONZE, 8)
	b.disc(_p(F, 0.0, 0.745, 0.064), F["f"], 0.026 * F["s"], 0.006 * F["s"], CosmosTown.PALE, 10)
	_head(b, F, CosmosTown.PALE, CosmosTown.GILT, false)
	_helmet(b, F, CosmosTown.GILT, CosmosTown.RED, false)
	# (her right arm forward, Victory on its palm)
	var w := _arm(b, F, 1.0, [Vector3(0.1, 0.79, 0.0), Vector3(0.14, 0.66, 0.03), Vector3(0.15, 0.62, 0.16)], CosmosTown.GILT, CosmosTown.PALE)
	_palm(b, F, w, 1.0, CosmosTown.PALE)
	_victory(b, F, Vector3(0.15, 0.635, 0.2), 0.13)
	# (her left hand on the shield's rim; the spear in the crook of her arm)
	w = _arm(b, F, -1.0, [Vector3(0.1, 0.79, 0.0), Vector3(0.155, 0.66, -0.01), Vector3(0.21, 0.56, 0.02)], CosmosTown.GILT, CosmosTown.PALE)
	_fist(b, F, w, Vector3(-0.3, -0.5, 0.1), -1.0, CosmosTown.PALE)
	var sc: Vector3 = _p(F, -0.27, 0.27, 0.02)
	var sn: Vector3 = (-(F["r"] as Vector3) * 0.94 + F["f"] * 0.34).normalized()
	b.disc(sc, sn, 0.24 * F["s"], 0.025 * F["s"], CosmosTown.GILT, 20)
	b.disc(sc + sn * (0.025 * F["s"]), sn, 0.19 * F["s"], 0.01 * F["s"], CosmosTown.RED, 18)
	b.disc(sc + sn * (0.035 * F["s"]), sn, 0.05 * F["s"], 0.012 * F["s"], CosmosTown.PALE, 10)   # (the Gorgon on it)
	_spear(b, F, Vector3(-0.2, 0.0, -0.05), Vector3(-0.17, 1.04, -0.03))


## Apollo of Amyklai: a bronze pillar, the helmet, a spear and a bow.
static func _amyklaios(b, F: Dictionary) -> void:
	var M := TownLamps.BRONZE
	_loft(b, [_ring(F, 0.0, 0.1, 0.085), _ring(F, 0.05, 0.096, 0.082), _ring(F, 0.4, 0.09, 0.078), _ring(F, 0.62, 0.088, 0.072),
		_ring(F, 0.72, 0.096, 0.07), _ring(F, 0.8, 0.104, 0.062), _ring(F, 0.83, 0.07, 0.044), _ring(F, 0.85, 0.03, 0.03)], ROBE_SEGS, M, 24)
	for k in 4:   # (bands round the pillar: gilt)
		var y := 0.1 + k * 0.14
		_loft(b, [_ring(F, y, 0.096, 0.083), _ring(F, y + 0.02, 0.096, 0.083)], ROBE_SEGS, CosmosTown.GILT)
	_toes(b, F, 0.095, M)
	_neck(b, F, M)
	_head(b, F, M, M, false)
	_helmet(b, F, CosmosTown.GILT, CosmosTown.RED, true)
	var w := _arm(b, F, 1.0, [Vector3(0.1, 0.79, 0.0), Vector3(0.15, 0.66, 0.04), Vector3(0.17, 0.6, 0.12)], M, M)
	_fist(b, F, w, Vector3(0, 0, 1), 1.0, M)
	_spear(b, F, Vector3(0.17, 0.0, 0.14), Vector3(0.17, 1.14, 0.14))
	w = _arm(b, F, -1.0, [Vector3(0.1, 0.79, 0.0), Vector3(0.15, 0.66, 0.04), Vector3(0.17, 0.6, 0.12)], M, M)
	_fist(b, F, w, Vector3(0, 0, 1), -1.0, M)
	_bow(b, F, Vector3(-0.17, 0.6, 0.14), 0.3)


## Hera enthroned: the throne, her robe, the crown and veil, the sceptre and the pomegranate.
static func _hera(b, F0: Dictionary) -> void:
	var s: float = F0["s"]
	var r: Vector3 = F0["r"]
	var f: Vector3 = F0["f"]
	var F := F0.duplicate()   # (set back on its base: the throne behind her, the footstool before)
	F["o"] = (F0["o"] as Vector3) - f * (0.06 * s)
	# (the throne: its seat, legs, arms, a tall back with a gilt frame; the footstool)
	_obox(b, _p(F, 0, 0.25, -0.03), r * (0.17 * s), UP * (0.025 * s), f * (0.15 * s), CosmosTown.WOOD)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_obox(b, _p(F, sx * 0.15, 0.115, -0.03 + sz * 0.13), r * (0.018 * s), UP * (0.115 * s), f * (0.018 * s), CosmosTown.GILT)
		_obox(b, _p(F, sx * 0.165, 0.37, -0.03), r * (0.015 * s), UP * (0.012 * s), f * (0.14 * s), CosmosTown.GILT)
		_obox(b, _p(F, sx * 0.165, 0.32, 0.1), r * (0.012 * s), UP * (0.05 * s), f * (0.012 * s), CosmosTown.GILT)
	_obox(b, _p(F, 0, 0.56, -0.17), r * (0.18 * s), UP * (0.3 * s), f * (0.025 * s), CosmosTown.RED)
	_obox(b, _p(F, 0, 0.56, -0.175), r * (0.195 * s), UP * (0.31 * s), f * (0.022 * s), CosmosTown.GILT)
	_obox(b, _p(F, 0, 0.88, -0.17), r * (0.12 * s), UP * (0.02 * s), f * (0.028 * s), CosmosTown.GILT)
	_obox(b, _p(F, 0, 0.018, 0.25), r * (0.14 * s), UP * (0.018 * s), f * (0.075 * s), CosmosTown.WOOD)
	# (her robe: from the shoulders to the lap, over the knees, falling to her feet)
	var R := CosmosTown.RED
	_loft(b, [_ring(F, 0.27, 0.11, 0.1, 0.0, 0.0, -0.02), _ring(F, 0.34, 0.096, 0.07, 0.01, 0.0, -0.03), _ring(F, 0.42, 0.075, 0.054, 0.0, 0.0, -0.03),
		_ring(F, 0.5, 0.086, 0.058, 0.0, 0.0, -0.03), _ring(F, 0.57, 0.1, 0.054, 0.0, 0.0, -0.035), _ring(F, 0.6, 0.07, 0.042, 0.0, 0.0, -0.035),
		_ring(F, 0.62, 0.03, 0.03, 0.0, 0.0, -0.03), _ring(F, 0.66, 0.026, 0.028, 0.0, 0.0, -0.03)], ROBE_SEGS, R, FOLDS)
	var lap: Array = []
	for k in 5:   # (the lap and knees: a loft forward)
		var q := k / 4.0
		lap.append([_p(F, 0, 0.3, -0.04 + 0.24 * q), r * (0.1 * s), UP * (lerpf(0.05, 0.045, q) * s), 0.02])
	_loft(b, lap, SEGS * 2, R, 6, 3, f)
	var fall: Array = []
	for k in 5:   # (and down from the knees, a fan of folds to the footstool)
		var q := k / 4.0
		fall.append([_p(F, 0, lerpf(0.3, 0.04, q), 0.2 + 0.02 * q), r * (lerpf(0.1, 0.12, q) * s), f * (0.05 * s), lerpf(0.02, 0.05, q)])
	_loft(b, fall, ROBE_SEGS, R, FOLDS, 0)
	for sd: float in [-1.0, 1.0]:   # (her feet on the footstool)
		_blob(b, _p(F, sd * 0.045, 0.045, 0.27), r * (0.022 * s), UP * (0.012 * s), f * (0.04 * s), CosmosTown.PALE, 8, 4)
	# (her head and crown, the veil behind)
	var dy := -0.22
	var H := {"o": (F["o"] as Vector3) + UP * (dy * s) - f * (0.03 * s), "r": r, "f": f, "s": s}
	_head(b, H, CosmosTown.PALE, CosmosTown.DARK, true)
	_loft(b, [_ring(H, 0.97, 0.048, 0.052, 0.0, 0.0, -0.004), _ring(H, 1.02, 0.052, 0.055, 0.0, 0.0, -0.004), _ring(H, 1.06, 0.058, 0.06, 0.0, 0.0, -0.004)], SEGS, CosmosTown.GILT, 0, 2)
	_loft(b, [_ring(H, 1.0, 0.06, 0.05, 0.0, 0.0, -0.02), _ring(H, 0.9, 0.08, 0.05, 0.02, 0.0, -0.05), _ring(H, 0.8, 0.12, 0.05, 0.03, 0.0, -0.08)], SEGS * 2, CosmosTown.PALE, 8)
	# (the sceptre raised in her left hand; a pomegranate in her right, on her knee)
	var w := _arm(b, H, -1.0, [Vector3(0.1, 0.79, 0.0), Vector3(0.17, 0.67, 0.05), Vector3(0.18, 0.77, 0.15)], R, CosmosTown.PALE)
	_fist(b, H, w, Vector3(0, 1, 0), -1.0, CosmosTown.PALE)
	var sp := (w as Vector3) + f * (0.0 * s)
	b.tube([sp - UP * (0.5 * s), sp + UP * (0.32 * s)], [0.008 * s, 0.008 * s], 8, CosmosTown.GILT)
	b.lathe(sp + UP * (0.32 * s), [Vector2(0.008 * s, 0.0), Vector2(0.03 * s, 0.025 * s), Vector2(0.02 * s, 0.05 * s), Vector2(0.0, 0.06 * s)], 10, CosmosTown.GILT)
	w = _arm(b, H, 1.0, [Vector3(0.1, 0.79, 0.0), Vector3(0.14, 0.65, 0.07), Vector3(0.12, 0.55, 0.2)], R, CosmosTown.PALE)
	_palm(b, H, w, 1.0, CosmosTown.PALE)
	_blob(b, (w as Vector3) + UP * (0.03 * s) + f * (0.03 * s), r * (0.022 * s), UP * (0.02 * s), f * (0.022 * s), CosmosTown.RED, 10, 6)


## Artemis of Ephesos: the sheath of panels, the ornaments on her breast, the towered crown, the fillets.
static func _ephesia(b, F: Dictionary) -> void:
	var s: float = F["s"]
	var r: Vector3 = F["r"]
	var f: Vector3 = F["f"]
	_loft(b, [_ring(F, 0.0, 0.09, 0.08), _ring(F, 0.04, 0.086, 0.076), _ring(F, 0.58, 0.078, 0.066), _ring(F, 0.6, 0.074, 0.062)], SEGS * 2, CosmosTown.GILT, 0, 2)
	for row in 5:   # (the sheath's panels: beasts in relief - lapis and marble by turns, three across her front, one each side)
		var y := 0.1 + row * 0.095
		var wd := lerpf(0.085, 0.078, y / 0.58)
		for col in 3:
			var x := (col - 1) * 0.052
			var slot := CosmosTown.RED if (row + col) % 2 == 0 else CosmosTown.PALE
			_obox(b, _p(F, x, y, wd * 0.93), r * (0.022 * s), UP * (0.038 * s), f * (0.012 * s), slot)
		for sd: float in [-1.0, 1.0]:
			_obox(b, _p(F, sd * wd * 1.06, y, 0.0), r * (0.012 * s), UP * (0.038 * s), f * (0.03 * s), CosmosTown.RED if row % 2 == 1 else CosmosTown.PALE)
	_toes(b, F, 0.09, CosmosTown.DARK)
	# (her breast: a lapis robe, rows of gold ornaments, a garland)
	_loft(b, [_ring(F, 0.58, 0.075, 0.063), _ring(F, 0.66, 0.08, 0.06), _ring(F, 0.74, 0.09, 0.06), _ring(F, 0.8, 0.104, 0.058)], SEGS * 2, CosmosTown.RED)
	for row in 3:
		var y := 0.63 + row * 0.04
		var n := 5 - row % 2
		for k in n:
			var x := (k - (n - 1) * 0.5) * 0.03
			_blob(b, _p(F, x, y, 0.062 + 0.004 * row), r * (0.013 * s), UP * (0.017 * s), f * (0.012 * s), CosmosTown.GILT, 8, 4)
	_loft(b, [_ring(F, 0.775, 0.096, 0.066, 0.0, 0.0, 0.004), _ring(F, 0.79, 0.098, 0.067, 0.0, 0.0, 0.004)], SEGS * 2, CosmosTown.GILT)
	_shoulders(b, F, CosmosTown.RED, 0.8, CosmosTown.DARK)
	_head(b, F, CosmosTown.DARK, CosmosTown.DARK, true)
	# (the gold disc behind her head; the towered crown)
	b.disc(_p(F, 0.0, 0.95, -0.065), -f, 0.12 * s, 0.012 * s, CosmosTown.GILT, 24)
	_loft(b, [_ring(F, 0.975, 0.048, 0.051, 0.0, 0.0, -0.004), _ring(F, 1.1, 0.058, 0.06, 0.0, 0.0, -0.004)], SEGS, CosmosTown.GILT, 0, 2)
	for k in 8:   # (its towers)
		var a := TAU * k / 8.0
		_obox(b, _p(F, sin(a) * 0.058, 1.115, cos(a) * 0.06 - 0.004), r * (0.011 * s), UP * (0.015 * s), f * (0.011 * s), CosmosTown.GILT)
	# (her forearms held out, palms up; the fillets from her hands to the ground)
	for sd: float in [-1.0, 1.0]:
		var w := _arm(b, F, sd, [Vector3(0.1, 0.79, 0.0), Vector3(0.125, 0.67, 0.0), Vector3(0.14, 0.66, 0.15)], CosmosTown.RED, CosmosTown.DARK)
		_palm(b, F, w, sd, CosmosTown.DARK)
		var top: Vector3 = (w as Vector3) + f * (0.02 * s) - UP * (0.01 * s)
		b.tube([top, top - UP * (0.3 * s) + f * (0.01 * s), _p(F, sd * 0.15, 0.0, 0.19)], [0.006 * s, 0.006 * s, 0.008 * s], 6, CosmosTown.GILT)


## Apollo of Delos: a marble youth - a step forward, fists at his sides, his hair long, a laurel wreath, a bow.
static func _delios(b, F: Dictionary) -> void:
	var s: float = F["s"]
	var r: Vector3 = F["r"]
	var f: Vector3 = F["f"]
	var M := CosmosTown.PALE
	for sd: float in [-1.0, 1.0]:   # (his legs: the left a step forward)
		var z := 0.05 if sd < 0.0 else 0.0
		_loft(b, [_ring(F, 0.05, 0.026, 0.03, 0.0, sd * 0.05, z), _ring(F, 0.16, 0.034, 0.038, 0.0, sd * 0.05, z * 0.8), _ring(F, 0.27, 0.036, 0.036, 0.0, sd * 0.05, z * 0.55),
			_ring(F, 0.4, 0.05, 0.05, 0.0, sd * 0.052, z * 0.3), _ring(F, 0.5, 0.056, 0.056, 0.0, sd * 0.05, 0.0)], SEGS, M)
		_obox(b, _p(F, sd * 0.05, 0.02, z + 0.03), r * (0.026 * s), UP * (0.02 * s), f * (0.06 * s), M)
	# (his body: a short chiton with a blue hem, the chest, the shoulders)
	_loft(b, [_ring(F, 0.38, 0.105, 0.07, 0.04), _ring(F, 0.44, 0.1, 0.068, 0.03), _ring(F, 0.53, 0.094, 0.064, 0.02), _ring(F, 0.6, 0.08, 0.056, 0.01)], ROBE_SEGS, M, FOLDS)
	_loft(b, [_ring(F, 0.375, 0.106, 0.071, 0.04), _ring(F, 0.395, 0.105, 0.0705, 0.04)], ROBE_SEGS, CosmosTown.RED, FOLDS)
	_loft(b, [_ring(F, 0.6, 0.08, 0.056), _ring(F, 0.66, 0.078, 0.054), _ring(F, 0.73, 0.092, 0.06), _ring(F, 0.79, 0.11, 0.058)], SEGS * 2, M, 0, 0)
	_shoulders(b, F, M, 0.79)
	_head(b, F, M, CosmosTown.STONE, true)
	_loft(b, [_ring(F, 0.955, 0.05, 0.056, 0.0, 0.0, -0.004), _ring(F, 0.975, 0.05, 0.056, 0.0, 0.0, -0.004)], SEGS, CosmosTown.GILT, 10)   # (the wreath)
	for sd: float in [-1.0, 1.0]:
		var w := _arm(b, F, sd, [Vector3(0.112, 0.785, 0.0), Vector3(0.13, 0.62, -0.01), Vector3(0.125, 0.47, 0.03)], M, M)
		_fist(b, F, w, Vector3(0, -1, 0.15), sd, M)
	_bow(b, F, Vector3(-0.125, 0.45, 0.07), 0.36)


# --- Body parts -------------------------------------------------------------------------------

## A long robe from the hem to the shoulders (the peplos): folds all the way down, belted.
static func _robe(b, F: Dictionary, slot: int) -> void:
	_loft(b, [_ring(F, 0.0, 0.112, 0.09, 0.05), _ring(F, 0.04, 0.108, 0.086, 0.05), _ring(F, 0.18, 0.1, 0.078, 0.045), _ring(F, 0.33, 0.094, 0.072, 0.04),
		_ring(F, 0.47, 0.09, 0.067, 0.03), _ring(F, 0.54, 0.092, 0.065, 0.02), _ring(F, 0.62, 0.076, 0.056, 0.012), _ring(F, 0.7, 0.086, 0.06, 0.01),
		_ring(F, 0.77, 0.096, 0.058, 0.006), _ring(F, 0.81, 0.106, 0.054, 0.0)], ROBE_SEGS, slot, FOLDS)
	_loft(b, [_ring(F, 0.6, 0.08, 0.059), _ring(F, 0.625, 0.08, 0.059)], SEGS * 2, CosmosTown.RED)   # (the belt)
	_shoulders(b, F, slot, 0.81)


## The shoulders' roll from `y` in to the neck (`slot`), the neck (`neck`).
static func _shoulders(b, F: Dictionary, slot: int, y: float, neck := CosmosTown.PALE) -> void:
	_loft(b, [_ring(F, y, 0.106, 0.054), _ring(F, y + 0.022, 0.098, 0.05), _ring(F, y + 0.04, 0.066, 0.04), _ring(F, y + 0.052, 0.03, 0.03)], SEGS * 2, slot, 0, 2)
	_neck(b, F, neck)


static func _neck(b, F: Dictionary, slot: int) -> void:
	_loft(b, [_ring(F, 0.82, 0.032, 0.032), _ring(F, 0.86, 0.027, 0.029), _ring(F, 0.9, 0.027, 0.029)], SEGS, slot)


## The head (`skin`): a blob, a nose, eyes, lips; the hair (`hair`) over its crown and - `long` - down the back.
static func _head(b, F: Dictionary, skin: int, hair: int, long: bool) -> void:
	var s: float = F["s"]
	var r: Vector3 = F["r"]
	var f: Vector3 = F["f"]
	_blob(b, _p(F, 0, 0.932, 0.006), r * (0.045 * s), UP * (0.062 * s), f * (0.053 * s), skin, SEGS, 10)
	_blob(b, _p(F, 0, 0.898, 0.03), r * (0.03 * s), UP * (0.03 * s), f * (0.03 * s), skin, 10, 5)   # (the jaw, the chin)
	_obox(b, _p(F, 0, 0.928, 0.058), r * (0.0075 * s), UP * (0.018 * s), f * (0.008 * s), skin)   # (the nose)
	for sd: float in [-1.0, 1.0]:
		b.disc(_p(F, sd * 0.018, 0.944, 0.052), (f + r * sd * 0.25).normalized(), 0.0075 * s, 0.002 * s, CosmosTown.DARK, 8)
	_obox(b, _p(F, 0, 0.903, 0.053), r * (0.011 * s), UP * (0.0035 * s), f * (0.004 * s), CosmosTown.RED if skin != CosmosTown.DARK else CosmosTown.DARK)
	_blob(b, _p(F, 0, 0.952, -0.012), r * (0.049 * s), UP * (0.053 * s), f * (0.052 * s), hair, SEGS, 8)
	if long:
		_loft(b, [_ring(F, 0.95, 0.044, 0.032, 0.0, 0.0, -0.03), _ring(F, 0.88, 0.05, 0.03, 0.06, 0.0, -0.035), _ring(F, 0.81, 0.058, 0.022, 0.08, 0.0, -0.04)], SEGS * 2, hair, 10, 1)


## A helmet over the head (`slot`), its crest (`crest`): pushed back off the face - or `closed`, over it (eye slits).
static func _helmet(b, F: Dictionary, slot: int, crest: int, closed: bool) -> void:
	var s: float = F["s"]
	var r: Vector3 = F["r"]
	var f: Vector3 = F["f"]
	if closed:
		_blob(b, _p(F, 0, 0.93, 0.006), r * (0.051 * s), UP * (0.07 * s), f * (0.059 * s), slot, SEGS, 10)
		for sd: float in [-1.0, 1.0]:
			_obox(b, _p(F, sd * 0.019, 0.944, 0.058), r * (0.012 * s), UP * (0.005 * s), f * (0.004 * s), CosmosTown.DARK)
		_obox(b, _p(F, 0, 0.915, 0.063), r * (0.004 * s), UP * (0.03 * s), f * (0.004 * s), slot)   # (its nose guard)
	else:
		_loft(b, [_ring(F, 0.945, 0.053, 0.06, 0.0, 0.0, -0.006), _ring(F, 0.98, 0.054, 0.061, 0.0, 0.0, -0.006), _ring(F, 1.0, 0.045, 0.052, 0.0, 0.0, -0.008),
			_ring(F, 1.012, 0.026, 0.03, 0.0, 0.0, -0.01), _ring(F, 1.016, 0.0, 0.0, 0.0, 0.0, -0.01)], SEGS, slot)
		_obox(b, _p(F, 0, 0.95, 0.056), r * (0.045 * s), UP * (0.006 * s), f * (0.006 * s), slot)   # (its brow)
	var top := 1.015 if not closed else 1.0
	_obox(b, _p(F, 0, top + 0.004, -0.008), r * (0.006 * s), UP * (0.012 * s), f * (0.05 * s), slot)   # (the crest's holder)
	var pts: Array = []
	var rad: Array = []
	for k in 7:   # (the crest: a horsehair plume from the brow over to the nape)
		var a := PI * (0.15 + 0.7 * k / 6.0)
		pts.append(_p(F, 0, top + 0.035 + 0.02 * sin(a), 0.07 * cos(a) - 0.01))
		rad.append(0.016 * s * (0.6 + 0.4 * sin(a)))
	b.tube(pts, rad, 6, crest)


## An arm on side `sd` (1 its right, -1 its left) through `j` (shoulder, elbow, wrist - its own units, x mirrored):
## the upper arm in `sleeve`, the forearm in `skin`. Its wrist (world).
static func _arm(b, F: Dictionary, sd: float, j: Array, sleeve: int, skin: int) -> Vector3:
	var s: float = F["s"]
	var p: Array = j.map(func(q: Vector3): return _p(F, sd * q.x, q.y, q.z))
	b.tube([p[0], p[0].lerp(p[1], 0.5), p[1]], [0.034 * s, 0.03 * s, 0.026 * s], 10, sleeve)
	b.tube([p[1] + ((p[1] as Vector3) - p[0]).normalized() * (-0.01 * s), p[1], p[1].lerp(p[2], 0.5), p[2]], [0.027 * s, 0.027 * s, 0.024 * s, 0.018 * s], 10, skin)
	_blob(b, p[0], F["r"] * (0.036 * s), UP * (0.036 * s), F["f"] * (0.036 * s), sleeve, 10, 5)   # (the shoulder's ball)
	_blob(b, p[1], F["r"] * (0.026 * s), UP * (0.026 * s), F["f"] * (0.026 * s), skin, 8, 4)    # (the elbow)
	return p[2]


## A closed fist at wrist `w`, its knuckles along `dir` (its own units: x mirrored by `sd`).
static func _fist(b, F: Dictionary, w: Vector3, dir: Vector3, sd: float, skin: int) -> void:
	var s: float = F["s"]
	var d := ((F["r"] as Vector3) * dir.x * sd + UP * dir.y + (F["f"] as Vector3) * dir.z).normalized()
	var side := d.cross(UP if absf(d.y) < 0.9 else (F["f"] as Vector3)).normalized()
	_blob(b, w + d * (0.022 * s), side * (0.017 * s), d * (0.026 * s), side.cross(d).normalized() * (0.022 * s), skin, 10, 5)


## An open hand, palm up, at wrist `w` reaching forward.
static func _palm(b, F: Dictionary, w: Vector3, _sd: float, skin: int) -> void:
	var s: float = F["s"]
	var f: Vector3 = F["f"]
	_blob(b, w + f * (0.035 * s), F["r"] * (0.024 * s), UP * (0.008 * s), f * (0.04 * s), skin, 10, 5)
	_blob(b, w + f * (0.015 * s) + (F["r"] as Vector3) * (0.02 * s) + UP * (0.006 * s), F["r"] * (0.007 * s), UP * (0.007 * s), f * (0.02 * s), skin, 6, 3)


## Toes under a hem `z` out in front: the feet's fronts.
static func _toes(b, F: Dictionary, z: float, skin: int) -> void:
	var s: float = F["s"]
	for sd: float in [-1.0, 1.0]:
		_blob(b, _p(F, sd * 0.036, 0.008, z - 0.012), F["r"] * (0.022 * s), UP * (0.012 * s), F["f"] * (0.03 * s), skin, 8, 4)


## A spear from `a` to `b2` (own units): a shaft, a bronze head, a butt-spike.
static func _spear(b, F: Dictionary, a: Vector3, b2: Vector3) -> void:
	var s: float = F["s"]
	var p0 := _p(F, a.x, a.y, a.z)
	var p1 := _p(F, b2.x, b2.y, b2.z)
	var d := (p1 - p0).normalized()
	b.tube([p0, p1], [0.009 * s, 0.008 * s], 8, CosmosTown.WOOD)
	b.tube([p1 - d * (0.01 * s), p1 + d * (0.03 * s), p1 + d * (0.08 * s)], [0.012 * s, 0.018 * s, 0.0005 * s], 8, CosmosTown.GILT)


## A bow held upright at `g` (own units, its grip), `L` long: a gilt arc, its string.
static func _bow(b, F: Dictionary, g: Vector3, L: float) -> void:
	var s: float = F["s"]
	var pts: Array = []
	var rad: Array = []
	for k in 9:
		var q := k / 8.0 - 0.5
		pts.append(_p(F, g.x, g.y + q * L, g.z + 0.05 * cos(q * PI) - 0.02))
		rad.append(lerpf(0.008, 0.004, absf(q) * 2.0) * s)
	b.tube(pts, rad, 6, CosmosTown.GILT)
	b.tube([pts[0], pts[8]], [0.0015 * s, 0.0015 * s], 4, CosmosTown.PALE)


## Victory on a palm (`at` own units, `k` tall): a small gilt figure, its wings spread back.
static func _victory(b, F: Dictionary, at: Vector3, k: float) -> void:
	var G := {"o": _p(F, at.x, at.y, at.z), "r": F["r"], "f": F["f"], "s": float(F["s"]) * k}
	_loft(b, [_ring(G, 0.0, 0.09, 0.07, 0.04), _ring(G, 0.5, 0.08, 0.06, 0.02), _ring(G, 0.8, 0.1, 0.055), _ring(G, 0.86, 0.03, 0.03)], SEGS, CosmosTown.GILT, 8, 2)
	_blob(b, _p(G, 0, 0.93, 0.0), G["r"] * (0.05 * G["s"]), UP * (0.065 * G["s"]), G["f"] * (0.055 * G["s"]), CosmosTown.GILT, 10, 6)
	for sd: float in [-1.0, 1.0]:
		var root := _p(G, sd * 0.05, 0.75, -0.05)
		var tip := _p(G, sd * 0.32, 1.15, -0.35)
		var mid := root.lerp(tip, 0.5)
		_obox(b, mid, (tip - root) * 0.5, UP * (0.18 * G["s"]), (G["r"] as Vector3).cross(tip - root).normalized() * (0.01 * G["s"]), CosmosTown.GILT)


# --- Shapes -----------------------------------------------------------------------------------

## A point of figure `F` (own units: x its right, y up, z its front).
static func _p(F: Dictionary, x: float, y: float, z: float) -> Vector3:
	var s: float = F["s"]
	return (F["o"] as Vector3) + (F["r"] as Vector3) * (x * s) + UP * (y * s) + (F["f"] as Vector3) * (z * s)


## A ring of a loft: an ellipse at height `y` (own units), half-widths `rx` (across) and `rz` (front to back), its
## folds' depth `fold` (of its radius), its middle `x`, `z` off the figure's axis.
static func _ring(F: Dictionary, y: float, rx: float, rz: float, fold := 0.0, x := 0.0, z := 0.0) -> Array:
	var s: float = F["s"]
	return [_p(F, x, y, z), (F["r"] as Vector3) * (rx * s), (F["f"] as Vector3) * (rz * s), fold]


## A loft through `rings` ([middle, half-axis a, half-axis b, fold]...), `segs` round, `nf` folds round it (each
## ring's fold its depth); `caps`: 1 its first ring closed, 2 its last. Smooth normals (out from each ring's middle).
## `axis` given: the rings' second half-axis is the loft's vertical (a lap's) - normals still out from the middle.
static func _loft(b, rings: Array, segs: int, slot: int, nf := 0, caps := 0, _axis := Vector3.ZERO) -> void:
	var col := Color(slot / 255.0, b.rng.randf(), 0.0)
	var n := rings.size()
	var P: Array = []
	for i in n:
		var R: Array = rings[i]
		var c: Vector3 = R[0]
		var ax: Vector3 = R[1]
		var az: Vector3 = R[2]
		var fo: float = float(R[3]) if R.size() > 3 else 0.0
		var row: Array = []
		for k in segs:
			var a := TAU * k / segs
			var m := 1.0 + fo * cos(nf * a) if nf > 0 else 1.0
			row.append(c + (ax * cos(a) + az * sin(a)) * m)
		P.append(row)
	var N: Array = []
	for i in n:
		var along: Vector3 = (rings[mini(i + 1, n - 1)][0] as Vector3) - (rings[maxi(i - 1, 0)][0] as Vector3)
		var row: Array = []
		for k in segs:
			var ti: Vector3 = (P[mini(i + 1, n - 1)][k] as Vector3) - (P[maxi(i - 1, 0)][k] as Vector3)
			var tk: Vector3 = (P[i][(k + 1) % segs] as Vector3) - (P[i][(k - 1 + segs) % segs] as Vector3)
			var nn := tk.cross(ti)
			var out: Vector3 = (P[i][k] as Vector3) - (rings[i][0] as Vector3)
			if out.length_squared() < 1e-10:
				out = along * (1.0 if i == n - 1 else -1.0)
			if nn.length_squared() < 1e-12:
				nn = out
			if nn.dot(out) < 0.0:
				nn = -nn
			row.append(nn.normalized())
		N.append(row)
	for i in n - 1:
		for k in segs:
			var k1 := (k + 1) % segs
			b.quad_n(P[i][k], P[i][k1], P[i + 1][k1], P[i + 1][k], N[i][k], N[i][k1], N[i + 1][k1], N[i + 1][k], col)
	for e in [[0, 1, -1.0], [n - 1, 2, 1.0]]:
		var i: int = e[0]
		if not (caps & int(e[1])):
			continue
		var c: Vector3 = rings[i][0]
		var d: Vector3 = (rings[mini(i + 1, n - 1)][0] as Vector3) - (rings[maxi(i - 1, 0)][0] as Vector3)
		var cn := d.normalized() * float(e[2]) if d.length_squared() > 1e-12 else UP * float(e[2])
		for k in segs:
			b.quad(c, P[i][k], P[i][(k + 1) % segs], c, cn, col)


## An ellipsoid at `c`, half-axes `ax`, `ay` (its poles), `az`.
static func _blob(b, c: Vector3, ax: Vector3, ay: Vector3, az: Vector3, slot: int, segs := 12, rows := 6) -> void:
	var rings: Array = []
	for j in rows + 1:
		var a := -PI * 0.5 + PI * j / rows
		rings.append([c + ay * sin(a), ax * cos(a), az * cos(a), 0.0])
	_loft(b, rings, segs, slot)


## A box at `c` with half-axes `ax`, `ay`, `az` (any orientation; not solid).
static func _obox(b, c: Vector3, ax: Vector3, ay: Vector3, az: Vector3, slot: int) -> void:
	var col := Color(slot / 255.0, b.rng.randf(), fposmod(c.y, 8.0) / 8.0)
	for e in [[ax, ay, az], [-ax, ay, -az], [az, ay, -ax], [-az, ay, ax], [ay, az, ax], [-ay, az, -ax]]:
		var n: Vector3 = e[0]
		var u: Vector3 = e[1]
		var v: Vector3 = e[2]
		var m := c + n
		b.quad(m - u - v, m - u + v, m + u + v, m + u - v, n.normalized() if n.length_squared() > 1e-12 else UP, col)


## A solid round the box at `at` (its foot) with half-axes `ax`, `az` across and `ay` its whole height.
static func _solid(b, at: Vector3, ax: Vector3, ay: Vector3, az: Vector3) -> void:
	var mn := at
	var mx := at
	for c in [at - ax - az, at + ax - az, at + ax + az, at - ax + az]:
		mn = mn.min(c)
		mx = mx.max(c + ay)
	b.solids.append(AABB(mn, mx - mn))
