extends RefCounted
## The farmland's plants as rigs for the Animation editor and Morpheas (2026-12-11, animation-control track G): the olive tree,
## the standing grain and the vine of the cities' farms (farmland_look.gd olive_tree / grain_tuft / vine_clump, drawn by
## farm.gdshader). A provider of Stage3D.RIG_PROVIDERS like plant_rig.gd: ids "farm_olive", "farm_grain", "farm_vine"; each is
## ECurve objects of quad faces BY PART (trunk, limbs, crowns; stalks and ears; stem, leaves, grapes) on a skeleton, one
## looping "wind" clip - plant_rig.gd's own bend, so the default is the generic sway. Edit the parts in Morpheas ("Farm crops
## and olive trees", Flora), key the wind in the Animation editor.
## The game: `tick(delta)` (MoreClips.tick, once a frame) reads a saved wind clip of each (CreatureClips polls the files) as
## how much it moves against the default (amp) and how fast (speed), and puts the global shader floats farm_sway_<kind> (amp)
## and farm_t_<kind> (the integrated pace) that farm.gdshader's vertex sway reads (instances marked `farm_sway` 1 olive,
## 2 grain, 3 vine - FarmSite.mark). No saved clip: amp 1, pace 1 - the default wind.
## No class_name: load by path. Static state only.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const NEC := preload("res://scripts/world/models/nature_ec.gd")
const PR := "res://scripts/world/life/plant_rig.gd"
const CLIPS := "res://scripts/world/life/creature_clips.gd"
const PREFIX := "farm_"
const KINDS := ["olive", "grain", "vine"]
const GLOBALS := {"farm_sway_olive": 1.0, "farm_sway_grain": 1.0, "farm_sway_vine": 1.0, "farm_t_olive": 0.0, "farm_t_grain": 0.0, "farm_t_vine": 0.0}
const OLIVE_LEAF := Color(0.42, 0.47, 0.32)
const TRUNK := Color(0.36, 0.31, 0.26)
const WHEAT := Color(0.8, 0.64, 0.3)
const VINE := Color(0.27, 0.4, 0.13)

static var _cache := {}
static var _scenes := {}
static var _shift := {}
static var _motion := {}      # kind -> [stamp, amp, speed]


static func ids() -> Array:
	var out: Array = []
	for k in KINDS:
		out.append(PREFIX + k)
	return out


static func is_farm(id: String) -> bool:
	return id.begins_with(PREFIX) and KINDS.has(id.trim_prefix(PREFIX))


# --- the parts (ECurve objects of quads) ------------------------------------------------------------------------------

static func _obj(name: String, col: Color, mat := "leaf") -> Dictionary:
	var o := ECO.make(name.to_lower().replace(" ", "_"), name, PackedStringArray([NEC.MAT.get(mat, NEC.MAT["leaf"])]), 1)
	o["fa"] = PackedColorArray()
	o["gen"] = "plant"
	return o


static func _face(o: Dictionary, a: int, b: int, c: int, d: int, col: Color) -> void:
	ECO.add_face(o, a, b, c, d)
	var fa: PackedColorArray = o["fa"]
	fa[fa.size() - 1] = col
	o["fa"] = fa


## An open tube through `pts` (radii `rs`), `sides` quads round, the quads' normals out.
static func _tube(o: Dictionary, pts: Array, rs: Array, sides: int, col: Color) -> void:
	var rings: Array = []
	for k in pts.size():
		var a: Vector3 = pts[k]
		var ax: Vector3 = ((pts[mini(k + 1, pts.size() - 1)] as Vector3) - (pts[maxi(k - 1, 0)] as Vector3)).normalized()
		var s := ax.cross(Vector3.FORWARD if absf(ax.z) < 0.9 else Vector3.RIGHT).normalized()
		var t := ax.cross(s)
		var ring: Array = []
		for i in sides:
			ring.append(ECO.add_point(o, a + (s * cos(TAU * i / sides) + t * sin(TAU * i / sides)) * float(rs[k])))
		rings.append(ring)
	for k in pts.size() - 1:
		for i in sides:
			var j := (i + 1) % sides
			_face(o, rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], col)


## A lumpy ball as a cube pushed out to a sphere (every face a proper quad, no poles), `n` quads a side.
static func _blob(o: Dictionary, c: Vector3, r: float, rng: RandomNumberGenerator, col: Color, n := 3) -> void:
	var mp := {}
	var pt := func(p: Vector3) -> int:
		var k := Vector3i(roundi(p.x * 1e3), roundi(p.y * 1e3), roundi(p.z * 1e3))
		if not mp.has(k):
			mp[k] = ECO.add_point(o, c + p.normalized() * r * rng.randf_range(0.85, 1.12) * Vector3(1, 0.8, 1))
		return mp[k]
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			var w := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			v[(ax + 2) % 3] = 1.0
			w[ax] = sg
			for i in n:
				for j in n:
					var f := func(a: int, b: int) -> Vector3:
						return w + u * (2.0 * a / n - 1.0) + v * (2.0 * b / n - 1.0)
					var q: Array = [pt.call(f.call(i, j)), pt.call(f.call(i + 1, j)), pt.call(f.call(i + 1, j + 1)), pt.call(f.call(i, j + 1))]
					if sg < 0.0:   # (counter-clockwise seen from outside)
						q = [q[0], q[3], q[2], q[1]]
					_face(o, q[0], q[1], q[2], q[3], col)


static func _card(o: Dictionary, c: Vector3, n: Vector3, t: Vector3, l: float, w: float, col: Color) -> void:
	var s := t.normalized() * l * 0.5
	var b := n.cross(t).normalized() * w * 0.5
	_face(o, ECO.add_point(o, c - s - b), ECO.add_point(o, c + s - b), ECO.add_point(o, c + s + b), ECO.add_point(o, c - s + b), col)


static func _bone(bones: Array, name: String, parent: int, head: Vector3, tail: Vector3) -> int:
	bones.append({"name": name, "parent": parent, "head": head, "tail": tail})
	return bones.size() - 1


static func _finish(o: Dictionary, bone: String) -> Dictionary:
	if ECO.face_count(o) == 0:
		return {}
	o["bone"] = bone   # (a part is rigid on its bone)
	return o


## The rig of `kind` (olive / grain / vine): {ecm, bones, name, h, kind, objects, faces, sway, stiff}.
static func build(kind: String) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var bones: Array = []
	_bone(bones, "root", -1, Vector3.ZERO, Vector3(0, 0.2, 0))
	var layers: Array = []
	var stiff := 0.3
	var sway := 1.0
	var top := 1.0
	match kind:
		"olive":
			stiff = 0.8
			sway = 0.5
			top = 3.9
			var tr_top := Vector3(0.05, 1.4, -0.1)
			var bt := _bone(bones, "trunk", 0, Vector3.ZERO, tr_top)
			var o := _obj("Trunk", TRUNK, "bark")
			_tube(o, [Vector3(0, 0, 0), Vector3(0.15, 0.7, 0.05), tr_top], [0.28, 0.2, 0.17], 8, TRUNK)
			layers.append(ECM.layer("trunk", "Trunk", [_finish(o, "trunk")]))
			var crowns: Array = [[Vector3(-0.8, 2.7, 0.1), 1.2, 0], [Vector3(0.9, 2.8, 0.0), 1.25, 1], [Vector3(0.05, 3.2, -0.2), 1.35, 1], [Vector3(0.1, 2.6, 0.9), 1.0, 0], [Vector3(0.0, 2.5, -1.0), 1.0, 1]]
			var limb_b: Array = []
			for si in 2:
				var side: float = [-1.0, 1.0][si]
				var pts := [Vector3(0.05, 1.35, -0.1), Vector3(side * 0.6, 2.0, 0.2 * side), Vector3(side * 0.9, 2.5, 0.1)]
				limb_b.append(_bone(bones, "limb_%d" % (si + 1), bt, pts[0], pts[2]))
				var lo := _obj("Limb %d" % (si + 1), TRUNK, "bark")
				_tube(lo, pts, [0.14, 0.1, 0.07], 8, TRUNK)
				var objs := [_finish(lo, "limb_%d" % (si + 1))]
				for ci in crowns.size():
					if int(crowns[ci][2]) != si:
						continue
					var bn := "crown_%d" % (ci + 1)
					_bone(bones, bn, limb_b[si], pts[2], crowns[ci][0])
					var co := _obj("Crown %d" % (ci + 1), OLIVE_LEAF)
					var cc: Color = OLIVE_LEAF.lerp(Color(0.62, 0.66, 0.55), 0.25 + 0.1 * ci)
					_blob(co, crowns[ci][0], float(crowns[ci][1]) * 0.95, rng, cc, 3)
					objs.append(_finish(co, bn))
				layers.append(ECM.layer("limb_%d" % (si + 1), "Branch %d" % (si + 1), objs.filter(func(x): return not x.is_empty())))
		"grain":
			stiff = 0.1
			sway = 1.2
			top = 0.95
			var stalks: Array = []
			var ears: Array = []
			for k in 8:
				var ang := TAU * k / 8.0 + rng.randf_range(-0.4, 0.4)
				var dir := Vector3(cos(ang), 0.0, sin(ang))
				var h := rng.randf_range(0.7, 0.92)
				var lean := rng.randf_range(0.04, 0.12)
				var base := dir * rng.randf_range(0.0, 0.06)
				var tip := dir * (lean + 0.03) + Vector3(0, h, 0)
				var bn := "stalk_%d" % (k + 1)
				_bone(bones, bn, 0, base, tip)
				var so := _obj("Stalk %d" % (k + 1), Color(0.62, 0.6, 0.32))
				_tube(so, [base, base.lerp(tip, 0.5) + dir * 0.02, tip], [0.008, 0.006, 0.004], 4, Color(0.62, 0.6, 0.32))
				stalks.append(_finish(so, bn))
				var eo := _obj("Ear %d" % (k + 1), WHEAT)
				var ed := (dir * 0.2 + Vector3(0, 1, 0)).normalized()
				_tube(eo, [tip - ed * 0.02, tip + ed * 0.03, tip + ed * 0.1], [0.008, 0.012, 0.004], 4, WHEAT)
				ears.append(_finish(eo, bn))
			layers.append(ECM.layer("stalks", "Stalks", stalks.filter(func(x): return not x.is_empty())))
			layers.append(ECM.layer("ears", "Ears", ears.filter(func(x): return not x.is_empty())))
		"vine":
			stiff = 0.3
			sway = 0.7
			top = 1.6
			_bone(bones, "stem", 0, Vector3.ZERO, Vector3(0, 0.7, 0.03))
			_bone(bones, "canopy", 1, Vector3(0, 0.7, 0.03), Vector3(0, 1.6, 0))
			var so := _obj("Stem", TRUNK, "bark")
			_tube(so, [Vector3(0, 0, 0), Vector3(0.05, 0.385, 0.0), Vector3(0, 0.7, 0.03)], [0.035, 0.03, 0.025], 6, TRUNK)
			layers.append(ECM.layer("stem", "Stem", [_finish(so, "stem")]))
			var lo := _obj("Leaves", VINE)
			for k in 12:
				var c := Vector3(rng.randf_range(-0.32, 0.32), rng.randf_range(0.7, 1.6), rng.randf_range(-0.22, 0.22))
				var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1.0), rng.randf_range(-1, 1)).normalized()
				_card(lo, c, n, n.cross(Vector3(0.3, 1, 0.2)), rng.randf_range(0.16, 0.24), rng.randf_range(0.16, 0.22), VINE.lerp(Color(0.36, 0.5, 0.16), rng.randf()))
			var go := _obj("Grapes", Color(0.3, 0.12, 0.3))
			for k in 3:
				_blob(go, Vector3(rng.randf_range(-0.2, 0.2), 0.75 + rng.randf_range(0.05, 0.25), rng.randf_range(-0.15, 0.15)), 0.06, rng, Color(0.3, 0.12, 0.3), 2)
			layers.append(ECM.layer("canopy", "Canopy", [_finish(lo, "canopy"), _finish(go, "canopy")].filter(func(x): return not x.is_empty())))
		_:
			return {}
	var ecm := ECM.make("farm_" + kind, layers)
	var bd: Array = []
	for b: Dictionary in bones:
		bd.append({"name": b["name"], "parent": b["parent"], "head": b["head"], "tail": b["tail"]})
	ecm["rig"] = {"bones": bd, "plant": "farm_" + kind}
	var faces := 0
	var n_obj := 0
	for o: Dictionary in ECM.objects(ecm):
		faces += ECO.face_count(o)
		n_obj += 1
	var d := {"ecm": ecm, "bones": bd, "name": "farm_" + kind, "h": top, "kind": kind, "objects": n_obj, "faces": faces, "sway": sway, "stiff": stiff}
	_cache[kind] = d
	return d


static func default_clip(kind: String) -> Animation:
	var d := build(kind)
	return (load(PR) as GDScript).call("wind_clip", d["bones"], float(d["stiff"]), float(d["sway"]))


# --- the editor's model (Stage3D's provider calls) --------------------------------------------------------------------------

static func scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		var d := build(id.trim_prefix(PREFIX))
		if d.is_empty():
			return null
		_scenes[id] = (load(PR) as GDScript).call("scene_of", id, d)
	return _scenes[id]


static func info(id: String) -> Dictionary:
	var d := build(id.trim_prefix(PREFIX))
	var PRS: GDScript = load(PR)
	return {"fps": float(PRS.FPS), "clips": {"wind": {"n": int(float(PRS.LOOP_S) * float(PRS.FPS)), "loop": true}}, "materials": {}, "stand_m": float(d.get("h", 2.0)) if not d.is_empty() else 2.0}


# --- the game ---------------------------------------------------------------------------------------------------------------

## Makes the global shader floats when the running game has none yet.
static func ensure() -> void:
	if Engine.has_meta("farm_globals"):
		return
	Engine.set_meta("farm_globals", true)
	for g: String in GLOBALS:
		if not ProjectSettings.has_setting("shader_globals/" + g):
			RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, float(GLOBALS[g]))


## How much a saved wind clip of `kind` moves against the default, and how fast: [amp, speed] ([1, 1] with no saved clip).
static func motion(kind: String) -> Array:
	var id := PREFIX + kind
	var CC: GDScript = load(CLIPS)
	var a: Variant = (CC.call("saved", id) as Dictionary).get("wind")
	if not (a is Animation):
		return [1.0, 1.0]
	var stamp: int = CC.call("stamp", id)
	var m: Array = _motion.get(kind, [])
	if not m.is_empty() and int(m[0]) == stamp:
		return [m[1], m[2]]
	var def := default_clip(kind)
	var s1: float = CC.call("_swing", a)
	var s0: float = CC.call("_swing", def)
	var amp := clampf(s1 / s0, 0.0, 4.0) if s0 > 1e-4 else 1.0
	var speed := clampf(def.length / maxf((a as Animation).length, 0.05), 0.1, 6.0)
	_motion[kind] = [stamp, amp, speed]
	return [amp, speed]


static func _put(g: String, v: float) -> void:
	if not is_equal_approx(float(Engine.get_meta("fr_" + g, GLOBALS[g])), v):
		Engine.set_meta("fr_" + g, v)
		RenderingServer.global_shader_parameter_set(g, v)


## Once a frame (MoreClips.tick): the globals farm.gdshader's sway reads - nothing when no clip of a kind was ever saved.
static func tick(delta: float) -> void:
	ensure()
	for k: String in KINDS:
		var m := motion(k)
		_shift[k] = fmod(float(_shift.get(k, 0.0)) + (float(m[1]) - 1.0) * delta, 3600.0)
		_put("farm_sway_" + k, float(m[0]))
		_put("farm_t_" + k, float(_shift[k]))
