extends RefCounted
## The automaton's and the people's equipment as worn (Gear.FOOT's weapons and armour): every piece a mesh of
## its own, made here by code, each in the space of the bone it rides on - EquipRig skins them onto a character's
## skeleton (one draw for the solid pieces, one for an energy shield's field). Loaded by path (no class name).
##   helmets on "head" (Y up, Z forward, X the character's left) - sized to the head (FIT): bronze_helmet (a
##     hoplite's dome, cheek guards, a nose guard), crested_helmet (that under a tall crest - recolourable: the
##     people's accent), visor_helmet (a sealed gunmetal shell, a glowing visor band - their glow colour);
##   arm guards on both "fore.L" / "fore.R" (Y down the forearm to the wrist): bronze_vambraces (a bronze sleeve,
##     rolled rims, a ridge), plated_vambraces (three overlapping steel lames, gold rivets, a glowing stud);
##   energy shields on "fore.L": an emitter on the outside of the forearm and its field - a shallow lens of light
##     ("field": drawn by equip_field.gdshader) - buckler_field (small), aegis_field (as big as an aspis);
##   weapons on "gun" (the bone the clips hold a rifle by: Y the barrel / haft, Z its top, the grip at the
##     origin): bolt_pistol, plasma_pistol, marksman_rifle; labrys, storm_labrys (the double axe: its haft along
##     Y, its two crescent blades either side, along Z); dory_spear, lightning_spear.
## Physically based (pbr_vc's vertex format - CharacterModels' own): COLOR the albedo (linear), CUSTOM0 metal,
## roughness, glow, recolour slot (1 main, 2 accent, 3 glow - the people's colours). No textures.
## build(seed, params) - params: item (a gear kind), fit (FIT's entry for the model wearing it) - returns
## {parts: [{bone, arrays, field}], span: [haft's lowest, highest] (a weapon's, along Y), muzzle (a gun's)}.
## Edited live in Morpheas: the "Equipment" entry (its item, its wearer).

# --- Materials: [albedo (sRGB), metal, roughness, glow, recolour slot] ---
const BRONZE := [Color(0.9, 0.66, 0.38), 0.8, 0.36, 0.0, 0]
const BRONZE_DARK := [Color(0.76, 0.52, 0.27), 0.8, 0.42, 0.0, 0]
const GOLD := [Color(0.95, 0.76, 0.38), 1.0, 0.24, 0.0, 0]
const STEEL := [Color(0.72, 0.74, 0.78), 0.9, 0.3, 0.0, 0]
const BLUE_STEEL := [Color(0.5, 0.57, 0.68), 0.9, 0.26, 0.0, 0]
const GUNMETAL := [Color(0.17, 0.19, 0.22), 0.85, 0.32, 0.0, 0]
const POLYMER := [Color(0.09, 0.10, 0.11), 0.0, 0.55, 0.0, 0]
const LEATHER := [Color(0.30, 0.18, 0.10), 0.0, 0.72, 0.0, 0]
const ASH_WOOD := [Color(0.58, 0.44, 0.29), 0.0, 0.62, 0.0, 0]
const CREST := [Color(0.62, 0.08, 0.06), 0.0, 0.86, 0.0, 2]          # (horsehair: the people's accent colour)
const VISOR := [Color(0.35, 0.85, 1.0), 0.0, 0.2, 2.2, 3]           # (the people's glow colour)
const GLOW_CYAN := [Color(0.4, 0.88, 1.0), 0.0, 0.3, 2.0, 0]
const GLOW_ORANGE := [Color(1.0, 0.55, 0.2), 0.0, 0.3, 2.2, 0]
const GLOW_GREEN := [Color(0.6, 1.0, 0.5), 0.0, 0.3, 1.8, 0]
const GLOW_STORM := [Color(0.55, 0.8, 1.0), 0.0, 0.25, 2.6, 0]

## Each wearer's head and forearms (from its model's vertices on those bones - equip_probe): head - the dome's
## middle (head space) and its radii (x across, y up, z front to back); fore - the forearm's middle across (x, z)
## and its radius; back - how far behind the chest a slung weapon rides (m). "" is anyone else's.
const FIT := {
	"": {"head": [Vector3(0, 0.2, 0.0), Vector3(0.15, 0.15, 0.17)], "fore": [Vector2(0.0, 0.0), 0.075], "back": 0.2},
	"player": {"head": [Vector3(0, 0.2, -0.02), Vector3(0.138, 0.13, 0.165)], "fore": [Vector2(0.0, 0.004), 0.072], "back": 0.17},
	"minoan": {"head": [Vector3(0, 0.36, -0.04), Vector3(0.17, 0.15, 0.2)], "fore": [Vector2(0.0, 0.0), 0.088], "back": 0.25},
	"guard": {"head": [Vector3(0, 0.36, -0.04), Vector3(0.17, 0.15, 0.2)], "fore": [Vector2(0.0, 0.0), 0.088], "back": 0.22},
	"spartan": {"head": [Vector3(0, 0.3, 0.0), Vector3(0.16, 0.15, 0.19)], "fore": [Vector2(0.0, 0.0), 0.088], "back": 0.22},
	"athenian": {"head": [Vector3(0, 0.3, 0.0), Vector3(0.16, 0.15, 0.19)], "fore": [Vector2(0.0, 0.0), 0.088], "back": 0.22},
	"mycenaean": {"head": [Vector3(0, 0.3, 0.06), Vector3(0.15, 0.14, 0.19)], "fore": [Vector2(0.0, 0.0), 0.088], "back": 0.22},
	"ionian": {"head": [Vector3(0, 0.33, 0.0), Vector3(0.15, 0.15, 0.2)], "fore": [Vector2(0.0, 0.0), 0.088], "back": 0.22},
	"cycladic": {"head": [Vector3(0, 0.3, 0.0), Vector3(0.15, 0.15, 0.19)], "fore": [Vector2(0.0, 0.0), 0.088], "back": 0.22},
	"pirate": {"head": [Vector3(0, 0.22, 0.0), Vector3(0.15, 0.14, 0.17)], "fore": [Vector2(0.0, 0.0), 0.085], "back": 0.22},
	"kilon": {"head": [Vector3(0, 0.19, 0.02), Vector3(0.13, 0.13, 0.16)], "fore": [Vector2(0.0, 0.0), 0.076], "back": 0.2},
}
const FORE_LEN := 0.27          # m: the forearm bone (elbow to wrist)
const SEGS := 28                # round a helmet
const ARM_SEGS := 18            # round an arm guard
const CLEAR := 1.07             # a helmet's shell this much over the head it's sized to
## The labrys's blades (m, along the haft from the grip / out from it): their middle, half their height at the
## horns, how far out the horns reach, how far the edge bulges past them.
const BLADE_MID := 0.66
const BLADE_HALF := 0.21
const BLADE_OUT := 0.26
const BLADE_BULGE := 0.07

## The bones' rest places on the automaton (model space: Morpheas's preview lays the pieces where they're worn).
const REST := {
	"head": Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0)),
	"fore.L": Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3(0.24, 1.2, 0)),
	"fore.R": Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3(-0.24, 1.2, 0)),
	"gun": Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0, 1.2, 0.4)),
}


## A piece's mesh parts. params: item (Gear kind), fit (FIT entry; default the automaton's), wearer (FIT key).
static func build(seed: int = 0, params: Dictionary = {}) -> Dictionary:
	var item := str(params.get("item", "bronze_helmet"))
	var fit: Dictionary = params.get("fit", FIT.get(str(params.get("wearer", "player")), FIT[""]))
	var out := {"parts": [], "span": [0.0, 0.0], "muzzle": Vector3.ZERO}
	match item:
		"bronze_helmet", "crested_helmet", "visor_helmet":
			_helmet(out, item, fit, seed)
		"bronze_vambraces", "plated_vambraces":
			for side in ["L", "R"]:
				_vambrace(out, item, fit, side)
		"buckler_field", "aegis_field":
			_shield(out, item, fit)
		"bolt_pistol", "plasma_pistol", "marksman_rifle":
			_gun(out, item)
		"labrys", "storm_labrys":
			_labrys(out, item)
		"dory_spear", "lightning_spear":
			_spear(out, item)
	return out


## The kinds of gear that have a look here.
static func has_look(kind: String) -> bool:
	return kind in ["bronze_helmet", "crested_helmet", "visor_helmet", "bronze_vambraces", "plated_vambraces",
		"buckler_field", "aegis_field", "bolt_pistol", "plasma_pistol", "marksman_rifle", "labrys", "storm_labrys",
		"dory_spear", "lightning_spear"]


# --- Helmets ---------------------------------------------------------------------------------------------

static func _helmet(out: Dictionary, item: String, fit: Dictionary, seed: int) -> void:
	var m := Mesher.new()
	var c: Vector3 = fit["head"][0]
	var r: Vector3 = (fit["head"][1] as Vector3) * CLEAR
	var visor := item == "visor_helmet"
	# The shell's lower edge (its polar angle from the crown) round the head: the brow in front, the cheek guards
	# at the sides, the neck guard behind; the visor helmet sealed lower all round.
	var low := func(a: float) -> float:
		var f := pow(maxf(cos(a), 0.0), 2.0)
		var back := pow(maxf(-cos(a), 0.0), 2.0)
		return (0.66 if visor else 0.63) * PI - f * (0.1 if visor else 0.21) * PI - back * 0.02 * PI
	var shell := func(a: float, t: float, k: float) -> Vector3:
		return c + Vector3(r.x * sin(t) * sin(a), r.y * cos(t), r.z * sin(t) * cos(a)) * k
	var mat: Array = GUNMETAL if visor else BRONZE
	var nu := SEGS
	var nv := 12
	# (outer and inner skins; the rim joins them)
	for k in [1.0, 0.95]:
		m.grid(nu, nv, func(u: float, v: float) -> Vector3:
			var a := u * TAU
			return shell.call(a, v * low.call(a), k), mat, true, k < 1.0)
	m.grid(nu, 1, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var t: float = low.call(a)
		return shell.call(a, t, lerpf(1.0, 0.95, v)) + Vector3(0, -0.004, 0), BRONZE_DARK if not visor else GUNMETAL, true, false, true)
	# A rolled rim round the edge (bronze), a band over the brow.
	m.tube_loop(SEGS, func(u: float) -> Vector3:
		var a := u * TAU
		return shell.call(a, low.call(a), 1.015), 0.009, GOLD if visor else BRONZE_DARK)
	if not visor:
		# The nose guard: a tapering bar down from the brow.
		var top: Vector3 = shell.call(0.0, low.call(0.0) - 0.04, 1.02)
		var bot: Vector3 = shell.call(0.0, low.call(0.0) + 0.17, 1.02) + Vector3(0, 0, 0.012)
		m.slab_between(top, bot, Vector3(1, 0, 0), 0.026, 0.016, 0.008, BRONZE)
		# A ridge over the crown, front to back.
		m.tube_path(_arc(func(s: float) -> Vector3: return shell.call(0.0 if s < 0.0 else PI, absf(s), 1.012), -0.35 * PI, 0.55 * PI, 14), 0.006, BRONZE_DARK)
	else:
		# The visor band across the front, glowing; a low fin over the crown.
		m.grid(14, 2, func(u: float, v: float) -> Vector3:
			var a := lerpf(-0.42, 0.42, u) * PI
			var t := lerpf(0.33, 0.43, v) * PI
			return shell.call(a, t, 1.03), VISOR, false)
		m.slab_between(shell.call(0.0, 0.05, 1.0), shell.call(PI, 0.4 * PI, 1.0), Vector3(1, 0, 0), 0.012, 0.012, 0.03, GUNMETAL)
	if item == "crested_helmet":
		# The crest: a tall arc of horsehair from the brow over the crown to the nape, on a bronze holder.
		var pts := []
		var n := 20
		for i in n + 1:
			var s := lerpf(-0.3, 0.62, float(i) / n) * PI
			var base: Vector3 = shell.call(0.0 if s < 0.0 else PI, absf(s), 1.02)
			var nrm := (base - c).normalized()
			var f := float(i) / n
			var h := 0.14 * sin(clampf(f * 1.15, 0.0, 1.0) * PI * 0.92 + 0.12) + 0.02
			pts.append([base, base + nrm * h + Vector3(0, 0, -0.04 * f * f)])
		m.ribbon(pts, 0.034, CREST)
		m.tube_path(pts.map(func(p): return p[0]), 0.008, BRONZE)
	out["parts"].append({"bone": "head", "arrays": m.arrays(), "field": false})


## Points along curve `f` (s from s0 to s1).
static func _arc(f: Callable, s0: float, s1: float, n: int) -> Array:
	var out := []
	for i in n + 1:
		out.append(f.call(lerpf(s0, s1, float(i) / n)))
	return out


# --- Arm guards --------------------------------------------------------------------------------------------

static func _vambrace(out: Dictionary, item: String, fit: Dictionary, side: String) -> void:
	var m := Mesher.new()
	var fc: Vector2 = fit["fore"][0]
	var fr: float = fit["fore"][1]
	var outward := Vector3(-1, 0, 0) if side == "L" else Vector3(1, 0, 0)   # (the outside of the forearm, bone space)
	var y0 := FORE_LEN * 0.22
	var y1 := FORE_LEN * 0.92
	var rad := func(y: float) -> float: return (fr + 0.012) * lerpf(1.06, 0.86, (y - y0) / (y1 - y0))
	var at := func(a: float, y: float, k: float) -> Vector3:
		var rr: float = rad.call(y) * k
		return Vector3(fc.x + cos(a) * rr * 1.04, y, fc.y + sin(a) * rr * 0.94)
	if item == "bronze_vambraces":
		for k in [1.0, 0.9]:
			m.grid(ARM_SEGS, 6, func(u: float, v: float) -> Vector3: return at.call(u * TAU, lerpf(y0, y1, v), k), BRONZE, true, k < 1.0)
		for y in [y0, y1]:
			m.tube_loop(ARM_SEGS, func(u: float) -> Vector3: return at.call(u * TAU, y, 1.02), 0.008, BRONZE_DARK)
		# (a ridge along its outside)
		var a_out := 0.0 if side == "R" else PI
		m.tube_path([at.call(a_out, y0 + 0.01, 1.04), at.call(a_out, y1 - 0.01, 1.04)], 0.0055, GOLD)
	else:
		# Three overlapping lames, each a little cone, the lower over the upper.
		for i in 3:
			var ya := lerpf(y0, y1, i / 3.0) - 0.008
			var yb := lerpf(y0, y1, (i + 1) / 3.0) + 0.006
			for k in [1.0, 0.92]:
				m.grid(ARM_SEGS, 2, func(u: float, v: float) -> Vector3:
					return at.call(u * TAU, lerpf(ya, yb, v), k * lerpf(1.0 + i * 0.012, 1.05 + i * 0.012, v)), STEEL, true, k < 1.0)
			m.tube_loop(ARM_SEGS, func(u: float) -> Vector3: return at.call(u * TAU, yb, 1.06 + i * 0.012), 0.005, GOLD)
			for j in 4:   # (rivets round it)
				var a := TAU * (j + 0.5) / 4.0
				m.ball(at.call(a, lerpf(ya, yb, 0.5), 1.07 + i * 0.012), 0.006, GOLD)
		m.ball(Vector3(fc.x, FORE_LEN * 0.55, fc.y) + outward * (fr + 0.03), 0.011, GLOW_CYAN)
	out["parts"].append({"bone": "fore." + side, "arrays": m.arrays(), "field": false})


# --- Energy shields ----------------------------------------------------------------------------------------

static func _shield(out: Dictionary, item: String, fit: Dictionary) -> void:
	var m := Mesher.new()
	var aegis := item == "aegis_field"
	var fc: Vector2 = fit["fore"][0]
	var fr: float = fit["fore"][1]
	var outward := Vector3(-1, 0, 0)   # (the left forearm's outside, bone space)
	var mid := Vector3(fc.x, FORE_LEN * 0.5, fc.y)
	var face := mid + outward * (fr + 0.012)
	# The emitter: a disc on the outside of the forearm, a glowing ring on it, a strap round the arm.
	var er := 0.065 if aegis else 0.05
	var b := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), outward)   # (its axis out from the arm: local z)
	m.lathe([Vector2(0.0, 0.0), Vector2(er, 0.0), Vector2(er, 0.018), Vector2(er * 0.8, 0.028), Vector2(0.0, 0.03)], 20,
		Transform3D(Basis(b.x, b.z, -b.y).orthonormalized(), face), GUNMETAL)
	m.tube_loop(20, func(u: float) -> Vector3:
		var a := u * TAU
		return face + outward * 0.024 + (b.x * cos(a) + b.y * sin(a)) * er * 0.72, 0.006, GLOW_CYAN)
	if aegis:
		m.tube_loop(20, func(u: float) -> Vector3:
			var a := u * TAU
			return face + outward * 0.012 + (b.x * cos(a) + b.y * sin(a)) * er * 1.02, 0.007, GOLD)
	for y in [FORE_LEN * 0.36, FORE_LEN * 0.66]:
		m.tube_loop(SEGS, func(u: float) -> Vector3:
			var a := u * TAU
			return Vector3(fc.x + cos(a) * (fr + 0.006), y, fc.y + sin(a) * (fr + 0.006)), 0.006, POLYMER)
	out["parts"].append({"bone": "fore.L", "arrays": m.arrays(), "field": false})
	# The field: a shallow lens of light out from the emitter, round, as big as a buckler or an aspis.
	var f := Mesher.new()
	var rad := 0.5 if aegis else 0.34
	var sag := 0.07 if aegis else 0.05
	var o := face + outward * 0.07
	f.grid(36, 7, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var rr := v * rad
		return o + (b.x * cos(a) + b.y * sin(a)) * rr + outward * sag * (1.0 - v * v), [Color(1, 1, 1), 0.0, 0.0, 0.0, 0], true)
	var fa := f.arrays()
	var uvs := PackedVector2Array()   # (the lens's own coordinates, -1..1 across it: the field's lattice)
	for p: Vector3 in fa[Mesh.ARRAY_VERTEX]:
		uvs.append(Vector2((p - o).dot(b.x), (p - o).dot(b.y)) / rad)
	fa[Mesh.ARRAY_TEX_UV] = uvs
	out["parts"].append({"bone": "fore.L", "arrays": fa, "field": true})


# --- Guns (on the gun bone: Y the barrel, Z its top, the grip at the origin) ------------------------------------

static func _gun(out: Dictionary, item: String) -> void:
	var m := Mesher.new()
	var grip_b := Basis(Vector3(1, 0, 0), deg_to_rad(-16.0))
	if item != "marksman_rifle":
		m.box(Transform3D(grip_b, Vector3(0, -0.018, -0.02)), Vector3(0.028, 0.034, 0.11), POLYMER)   # the grip
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.028, 0.022)), Vector3(0.008, 0.05, 0.006), GUNMETAL)   # the trigger guard
	if item == "bolt_pistol":
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0.062)), Vector3(0.032, 0.22, 0.05), GUNMETAL)
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.07, 0.092)), Vector3(0.022, 0.18, 0.012), STEEL)
		for sx in [-1.0, 1.0]:
			m.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.0165, 0.07, 0.066)), Vector3(0.002, 0.13, 0.008), GLOW_ORANGE)
		m.lathe([Vector2(0.0, 0.0), Vector2(0.013, 0.0), Vector2(0.013, 0.04), Vector2(0.008, 0.045), Vector2(0.0, 0.045)], 14,
			Transform3D(Basis.IDENTITY, Vector3(0, 0.17, 0.068)), STEEL)
		out["muzzle"] = Vector3(0, 0.22, 0.068)
		out["span"] = [-0.04, 0.22]
	elif item == "plasma_pistol":
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.05)), Vector3(0.034, 0.12, 0.04), GUNMETAL)
		m.lathe([Vector2(0.0, -0.04), Vector2(0.03, -0.04), Vector2(0.036, 0.0), Vector2(0.036, 0.1), Vector2(0.028, 0.12),
			Vector2(0.014, 0.18), Vector2(0.0, 0.185)], 18, Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0.08)), BRONZE_DARK)
		for y in [0.02, 0.05, 0.08]:
			m.tube_loop(18, func(u: float) -> Vector3:
				var a := u * TAU
				return Vector3(cos(a) * 0.038, y, 0.08 + sin(a) * 0.038), 0.005, GLOW_ORANGE)
		out["muzzle"] = Vector3(0, 0.19, 0.08)
		out["span"] = [-0.06, 0.19]
	else:
		# The marksman rifle: stock, grip, receiver, a long barrel with its brake, the scope, the magazine.
		m.box(Transform3D(grip_b, Vector3(0, -0.02, -0.025)), Vector3(0.03, 0.036, 0.1), POLYMER)
		m.box(Transform3D(Basis(Vector3(1, 0, 0), deg_to_rad(4.0)), Vector3(0, -0.24, 0.035)), Vector3(0.036, 0.3, 0.07), POLYMER)
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, -0.39, 0.03)), Vector3(0.04, 0.02, 0.1), LEATHER)
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0.06)), Vector3(0.04, 0.34, 0.06), GUNMETAL)
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.16, 0.012)), Vector3(0.026, 0.07, 0.06), STEEL)   # the magazine
		m.lathe([Vector2(0.0, 0.0), Vector2(0.013, 0.0), Vector2(0.011, 0.68), Vector2(0.0, 0.68)], 12,
			Transform3D(Basis.IDENTITY, Vector3(0, 0.27, 0.065)), STEEL)
		m.lathe([Vector2(0.0, 0.0), Vector2(0.019, 0.0), Vector2(0.019, 0.07), Vector2(0.0, 0.07)], 12,
			Transform3D(Basis.IDENTITY, Vector3(0, 0.95, 0.065)), GUNMETAL)
		m.lathe([Vector2(0.0, -0.02), Vector2(0.026, -0.02), Vector2(0.022, 0.02), Vector2(0.022, 0.26), Vector2(0.027, 0.3), Vector2(0.0, 0.3)], 16,
			Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0.135)), GUNMETAL)
		m.lathe([Vector2(0.0, 0.0), Vector2(0.02, 0.0), Vector2(0.0, 0.004)], 14, Transform3D(Basis.IDENTITY, Vector3(0, 0.282, 0.135)), GLOW_GREEN)
		m.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0.1)), Vector3(0.012, 0.03, 0.025), GUNMETAL)
		for sx in [-1.0, 1.0]:
			m.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.0205, 0.12, 0.06)), Vector3(0.002, 0.18, 0.008), GLOW_GREEN)
		out["muzzle"] = Vector3(0, 1.03, 0.065)
		out["span"] = [-0.4, 1.02]
	out["parts"].append({"bone": "gun", "arrays": m.arrays(), "field": false})


# --- The double axe ----------------------------------------------------------------------------------------

## Quadratic Bezier point.
static func _bez(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
	return a.lerp(c, t).lerp(c.lerp(b, t), t)


static func _labrys(out: Dictionary, item: String) -> void:
	var m := Mesher.new()
	var storm := item == "storm_labrys"
	var haft: Array = BLUE_STEEL if storm else ASH_WOOD
	m.lathe([Vector2(0.0, -0.36), Vector2(0.024, -0.36), Vector2(0.026, -0.33), Vector2(0.017, -0.31), Vector2(0.017, 0.8),
		Vector2(0.012, 0.84), Vector2(0.0, 0.85)], 12, Transform3D.IDENTITY, haft)
	m.lathe([Vector2(0.0, -0.1), Vector2(0.021, -0.1), Vector2(0.021, 0.12), Vector2(0.0, 0.12)], 12, Transform3D.IDENTITY, LEATHER)
	m.lathe([Vector2(0.0, 0.55), Vector2(0.032, 0.55), Vector2(0.034, 0.58), Vector2(0.03, 0.72), Vector2(0.034, 0.75), Vector2(0.0, 0.76)], 14,
		Transform3D.IDENTITY, GOLD if storm else BRONZE_DARK)
	# The two crescent blades, either side of the socket (along Z), thin at their edges.
	var blade: Array = BLUE_STEEL if storm else BRONZE
	for sz in [-1.0, 1.0]:
		# (y along the haft, z out from it): from the socket a concave sweep up to the upper horn, the edge's wide
		# arc round to the lower horn, a concave sweep back to the socket - the butterfly crescent.
		var poly := PackedVector2Array()
		var n := 10
		var root_top := Vector2(BLADE_MID + 0.055, 0.03)
		var root_bot := Vector2(BLADE_MID - 0.055, 0.03)
		var horn_top := Vector2(BLADE_MID + BLADE_HALF, BLADE_OUT)
		var horn_bot := Vector2(BLADE_MID - BLADE_HALF, BLADE_OUT)
		for i in n + 1:   # socket -> upper horn (concave: a quadratic curve hugging the haft first)
			var t := float(i) / n
			poly.append(_bez(root_top, Vector2(BLADE_MID + 0.07, BLADE_OUT * 0.7), horn_top, t))
		for i in range(1, n):   # the edge, bulging out
			var a := lerpf(0.5, -0.5, float(i) / n) * PI * 0.9
			poly.append(Vector2(BLADE_MID + sin(a) * BLADE_HALF * 1.02, BLADE_OUT + cos(a) * BLADE_BULGE - BLADE_BULGE * cos(0.45 * PI)))
		for i in n + 1:   # lower horn -> socket
			var t := float(i) / n
			poly.append(_bez(horn_bot, Vector2(BLADE_MID - 0.07, BLADE_OUT * 0.7), root_bot, t))
		for k in poly.size():
			poly[k] = Vector2(poly[k].x, poly[k].y * sz)
		m.blade(poly, func(p: Vector2) -> float: return lerpf(0.018, 0.003, clampf((absf(p.y) - 0.03) / (BLADE_OUT + BLADE_BULGE * 0.5), 0.0, 1.0)), blade)
		if storm:   # (lightning in its edge: a glowing inlay along the arc, both faces)
			var pts := []
			for i in 13:
				var a := lerpf(0.42, -0.42, i / 12.0) * PI
				pts.append(Vector2(BLADE_MID + sin(a) * BLADE_HALF * 0.9, (BLADE_OUT * 0.92 + cos(a) * BLADE_BULGE * 0.8 - BLADE_BULGE * 0.8 * cos(0.42 * PI)) * sz))
			for sx in [-1.0, 1.0]:
				m.tube_path(pts.map(func(p: Vector2) -> Vector3: return Vector3(sx * 0.0072, p.x, p.y)), 0.004, GLOW_STORM)
	out["span"] = [-0.36, 0.85]
	out["parts"].append({"bone": "gun", "arrays": m.arrays(), "field": false})


# --- The spear ----------------------------------------------------------------------------------------------

static func _spear(out: Dictionary, item: String) -> void:
	var m := Mesher.new()
	var lightning := item == "lightning_spear"
	m.lathe([Vector2(0.0, -0.75), Vector2(0.016, -0.75), Vector2(0.016, 1.0), Vector2(0.0, 1.0)], 10, Transform3D.IDENTITY,
		GUNMETAL if lightning else ASH_WOOD)
	m.lathe([Vector2(0.0, -0.12), Vector2(0.02, -0.12), Vector2(0.02, 0.14), Vector2(0.0, 0.14)], 10, Transform3D.IDENTITY, LEATHER)
	m.lathe([Vector2(0.0, -0.96), Vector2(0.006, -0.96), Vector2(0.02, -0.78), Vector2(0.02, -0.73), Vector2(0.0, -0.73)], 10,
		Transform3D.IDENTITY, GOLD if lightning else BRONZE_DARK)   # the butt spike
	m.lathe([Vector2(0.0, 0.96), Vector2(0.021, 0.96), Vector2(0.019, 1.08), Vector2(0.012, 1.11), Vector2(0.0, 1.11)], 10,
		Transform3D.IDENTITY, GOLD if lightning else BRONZE_DARK)   # the socket
	# The leaf-shaped head (in the YZ plane, its midrib thick, its edges thin).
	var poly := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var t := float(i) / n
		poly.append(Vector2(lerpf(1.07, 1.46, t), 0.055 * sin(pow(t, 0.7) * PI) * (1.0 - t * 0.25)))
	for i in range(n, -1, -1):
		var t := float(i) / n
		poly.append(Vector2(lerpf(1.07, 1.46, t), -0.055 * sin(pow(t, 0.7) * PI) * (1.0 - t * 0.25)))
	m.blade(poly, func(p: Vector2) -> float: return lerpf(0.02, 0.003, clampf(absf(p.y) / 0.05, 0.0, 1.0)), BLUE_STEEL if lightning else BRONZE)
	if lightning:
		for sx in [-1.0, 1.0]:
			m.tube_path([Vector3(sx * 0.0105, 1.1, 0.0), Vector3(sx * 0.0105, 1.38, 0.0)], 0.004, GLOW_STORM)
		for y in [0.75, 0.83, 0.91]:
			m.tube_loop(12, func(u: float) -> Vector3:
				var a := u * TAU
				return Vector3(cos(a) * 0.02, y, sin(a) * 0.02), 0.004, GLOW_STORM)
	out["span"] = [-0.96, 1.46]
	out["parts"].append({"bone": "gun", "arrays": m.arrays(), "field": false})


# --- The mesher ----------------------------------------------------------------------------------------------

## Collects triangles in pbr_vc's format: positions, normals, colours (linear albedo), CUSTOM0 (metal, roughness,
## glow, slot).
class Mesher:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var c0 := PackedFloat32Array()
	var ix := PackedInt32Array()

	func _vert(p: Vector3, n: Vector3, mat: Array) -> int:
		vs.append(p)
		ns.append(n)
		cs.append((mat[0] as Color).srgb_to_linear())
		c0.append_array([float(mat[1]), float(mat[2]), float(mat[3]), float(mat[4])])
		return vs.size() - 1

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = vs
		a[Mesh.ARRAY_NORMAL] = ns
		a[Mesh.ARRAY_COLOR] = cs
		a[Mesh.ARRAY_CUSTOM0] = c0
		a[Mesh.ARRAY_INDEX] = ix
		return a

	## A grid surface f(u, v) (u, v 0..1), smooth normals (summed from its faces), turned to face out from its
	## middle; `wrap_u`: u closes round; `flip`: faced inwards instead (an inner skin); `both`: drawn both ways.
	func grid(nu: int, nv: int, f: Callable, mat: Array, wrap_u := false, flip := false, both := false) -> void:
		var cols := nu if wrap_u else nu + 1
		var pts := PackedVector3Array()
		for j in nv + 1:
			for i in cols:
				pts.append(f.call(float(i) / nu, float(j) / nv))
		var acc := PackedVector3Array()
		acc.resize(pts.size())
		var tris := PackedInt32Array()
		for j in nv:
			for i in nu:
				var i1 := (i + 1) % cols if wrap_u else i + 1
				var a := j * cols + i
				var b := j * cols + i1
				var c := (j + 1) * cols + i1
				var d := (j + 1) * cols + i
				for t in [[a, b, c], [a, c, d]]:
					var fn := (pts[t[2]] - pts[t[0]]).cross(pts[t[1]] - pts[t[0]])
					for k in t:
						acc[k] += fn
					tris.append_array(PackedInt32Array(t))
		var mid := Vector3.ZERO
		for p in pts:
			mid += p
		mid /= maxf(1.0, pts.size())
		var outward := 0.0
		for k in pts.size():
			outward += acc[k].normalized().dot(pts[k] - mid)
		var turn := (outward < 0.0) != flip
		for pass_i in (2 if both else 1):
			var inv := turn != (pass_i == 1)
			var base := vs.size()
			for k in pts.size():
				var n := acc[k].normalized() if acc[k].length() > 1e-12 else Vector3.UP
				_vert(pts[k], -n if inv else n, mat)
			for k in range(0, tris.size(), 3):
				if inv:
					ix.append_array([base + tris[k], base + tris[k + 2], base + tris[k + 1]])
				else:
					ix.append_array([base + tris[k], base + tris[k + 1], base + tris[k + 2]])

	## A surface of revolution round its local Y: `profile` [(radius, y)...], placed by `xf`.
	func lathe(profile: Array, segs: int, xf: Transform3D, mat: Array) -> void:
		grid(segs, profile.size() - 1, func(u: float, v: float) -> Vector3:
			var fi := v * (profile.size() - 1)
			var i := mini(int(fi), profile.size() - 2)
			var p: Vector2 = (profile[i] as Vector2).lerp(profile[i + 1], fi - i)
			var a := u * TAU
			return xf * Vector3(cos(a) * p.x, p.y, -sin(a) * p.x), mat, true)

	## A tube of radius `r` along points `pts`.
	func tube_path(pts: Array, r: float, mat: Array, sides := 8) -> void:
		if pts.size() < 2:
			return
		grid(sides, pts.size() - 1, func(u: float, v: float) -> Vector3:
			var fi := v * (pts.size() - 1)
			var i := mini(int(fi), pts.size() - 2)
			var p: Vector3 = (pts[i] as Vector3).lerp(pts[i + 1], fi - i)
			var d: Vector3 = ((pts[i + 1] as Vector3) - (pts[i] as Vector3)).normalized()
			var s := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
			var t := s.cross(d)
			var a := u * TAU
			return p + (s * cos(a) + t * sin(a)) * r, mat, true)

	## A closed ring tube through `f(u)` (u 0..1), radius `r`.
	func tube_loop(n: int, f: Callable, r: float, mat: Array) -> void:
		var pts := []
		for i in n + 1:
			pts.append(f.call(float(i % n) / n))
		tube_path(pts, r, mat, 6)

	## A small ball.
	func ball(at: Vector3, r: float, mat: Array) -> void:
		grid(8, 4, func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var t := v * PI
			return at + Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a)) * r, mat, true)

	## A box placed by `xf`, size `s` (flat faces).
	func box(xf: Transform3D, s: Vector3, mat: Array) -> void:
		var h := s * 0.5
		for n in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
			var a: Vector3 = Vector3.UP if absf(n.y) < 0.5 else Vector3.RIGHT
			var b: Vector3 = n.cross(a)
			var c: Vector3 = n * h
			var ea: Vector3 = a * h
			var eb: Vector3 = b * h
			_quad(xf * (c - ea - eb), xf * (c + ea - eb), xf * (c + ea + eb), xf * (c - ea + eb), mat, xf.basis * n)

	## A plate from `a` to `b` (`w` wide along `side`, `t` thick, standing out along side x (b - a)).
	func slab_between(a: Vector3, b: Vector3, side: Vector3, w0: float, w1: float, t: float, mat: Array) -> void:
		var d := b - a
		var out_n := side.cross(d).normalized()
		var bs := Basis(side.normalized(), d.normalized(), out_n)
		box(Transform3D(bs, (a + b) * 0.5 + out_n * t * 0.5), Vector3((w0 + w1) * 0.5, d.length(), t), mat)

	## A flat quad; `face` (if given): the way it faces (its winding turned to match).
	func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, mat: Array, face := Vector3.ZERO) -> void:
		var n := (c - a).cross(b - a).normalized()
		if face != Vector3.ZERO and n.dot(face) < 0.0:
			var t := b
			b = d
			d = t
			n = -n
		var i0 := _vert(a, n, mat)
		_vert(b, n, mat)
		_vert(c, n, mat)
		_vert(d, n, mat)
		ix.append_array([i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3])

	## A blade: polygon `poly` in the YZ plane (x = y, y = z), `thick(p)` across X at each point - both faces
	## and the edge round them (flat: crisp metal).
	func blade(poly: PackedVector2Array, thick: Callable, mat: Array) -> void:
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			return
		for sx in [1.0, -1.0]:
			var pts := []
			for p in poly:
				pts.append(Vector3(sx * float(thick.call(p)) * 0.5, p.x, p.y))
			for k in range(0, tri.size(), 3):
				var a: Vector3 = pts[tri[k]]
				var b: Vector3 = pts[tri[k + 1]]
				var c: Vector3 = pts[tri[k + 2]]
				var n := (c - a).cross(b - a).normalized()
				if n.x * sx < 0.0:
					var tmp := b
					b = c
					c = tmp
					n = -n
				var i0 := _vert(a, n, mat)
				_vert(b, n, mat)
				_vert(c, n, mat)
				ix.append_array([i0, i0 + 1, i0 + 2])
		for k in poly.size():
			var p0 := poly[k]
			var p1 := poly[(k + 1) % poly.size()]
			var t0: float = thick.call(p0) * 0.5
			var t1: float = thick.call(p1) * 0.5
			var a := Vector3(t0, p0.x, p0.y)
			var b := Vector3(t1, p1.x, p1.y)
			var c := Vector3(-t1, p1.x, p1.y)
			var d := Vector3(-t0, p0.x, p0.y)
			var mid := Vector3(0, (p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5)
			var n := (b - a).cross(d - a).normalized()
			var centre := Vector3.ZERO
			for q in poly:
				centre += Vector3(0, q.x, q.y)
			centre /= poly.size()
			if n.dot(mid - centre) < 0.0:
				_quad(a, d, c, b, mat)
			else:
				_quad(a, b, c, d, mat)

	## A strip of hair standing up from a curve: pts [[base, tip]...], `w` wide (across X).
	func ribbon(pts: Array, w: float, mat: Array) -> void:
		var h := Vector3(w * 0.5, 0, 0)
		for k in pts.size() - 1:
			var a0: Vector3 = pts[k][0]
			var a1: Vector3 = pts[k][1]
			var b0: Vector3 = pts[k + 1][0]
			var b1: Vector3 = pts[k + 1][1]
			var taper := 1.0 - 0.6 * float(k) / pts.size()
			var t2 := 1.0 - 0.6 * float(k + 1) / pts.size()
			var up := ((a1 - a0) + (b1 - b0)).normalized()
			_quad(a0 + h, b0 + h, b1 + h * t2, a1 + h * taper, mat, Vector3.RIGHT)
			_quad(a0 - h, b0 - h, b1 - h * t2, a1 - h * taper, mat, Vector3.LEFT)
			_quad(a1 + h * taper, b1 + h * t2, b1 - h * t2, a1 - h * taper, mat, up)
		var e0: Array = pts[0]
		var e1: Array = pts[-1]
		var fwd: Vector3 = (e0[0] as Vector3) - (pts[1][0] as Vector3)
		_quad(e0[0] + h, e0[1] + h, e0[1] - h, e0[0] - h, mat, fwd)
		var back: Vector3 = (e1[0] as Vector3) - (pts[-2][0] as Vector3)
		_quad(e1[0] + h * 0.4, e1[1] + h * 0.4, e1[1] - h * 0.4, e1[0] - h * 0.4, mat, back)
