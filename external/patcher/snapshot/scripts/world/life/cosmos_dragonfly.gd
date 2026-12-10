class_name CosmosDragonfly
extends RefCounted
## The dragonfly (CosmosFauna "dragonfly", kind "model": "dragonfly") - its own
## model, not the generic flyer: a true Anisoptera at the species' size, in one
## shared mesh of two surfaces (one draw call each, every dragonfly the same mesh):
##  - the body: a head that is mostly two wrap-around compound eyes (their facets
##    drawn by the shader from UV2), a face, short antennae; a robust slanted
##    thorax; six thin jointed legs folded forward under it; a long abdomen of ten
##    tapering segments (UV.x: how far along it - its flex; UV.y: segment + place
##    in it - the joints and spots); the claspers at its tip. COLOR: r eye, g dark
##    chitin, b thorax. Metallic and iridescent (dragonfly.gdshader).
##  - the wings: four long narrow ones, the hind pair broader at the base, glassy,
##    veined, a dark stigma near each tip (dragonfly_wing.gdshader); UV: (along
##    the span, across the chord), UV2: (side, 0 fore / 1 hind) - the shader beats
##    them round their hinges, fore and hind out of phase.
## Built on a worker (start() when the species is designed; mesh() waits for it).
## Unit space: CosmosCreature scales it by the species' size; forward is -z.

const BODY_SHADER := preload("res://shaders/world/dragonfly.gdshader")
const WING_SHADER := preload("res://shaders/world/dragonfly_wing.gdshader")
## The ECurve cages (track D6; creature_ec.gd - off unless its Engine meta "creature_ec" says so).
const CEC := preload("res://scripts/world/life/creature_ec.gd")
const WING_LEN := 0.9
const FORE_HINGE := Vector3(0.028, 0.112, -0.44)
const HIND_HINGE := Vector3(0.028, 0.106, -0.335)
const ABDOMEN := [0.045, 0.092, 0.122, 0.12, 0.118, 0.116, 0.112, 0.1, 0.08, 0.06]   # (the ten segments' lengths)
const ABD_START := -0.275
const ABD_END := 0.8

## What it's like (AssetProps - Morpheas's sliders; each at its default the game's dragonfly): its colours' marks.
const PROPS := [
	["Colours", [
		["eye_colour", 1.0, 0.0, 1.0, "How strongly the compound eyes are coloured (x their own)."],
		["dark_amount", 1.0, 0.0, 1.0, "How much of it is dark chitin: the legs, the mouthparts, the claspers (x its own)."],
		["thorax_tint", 1.0, 0.0, 1.0, "How strongly the thorax is tinted (x its own)."],
	]],
]

## Its parts (AssetParts): the thorax, the head, the abdomen, two antennae, three claspers (two upper, one lower),
## six legs and four wings - each with its own properties (and the shared shape and warp); each antenna, clasper,
## leg and wing a part of its own.
const PARTS := [
	["thorax", "Thorax", "Animal bodies", [
		["Shape", [
			["thorax_length", 1.0, 0.6, 1.6, "The thorax's length (x its own)."],
			["thorax_front", 0.0, -0.05, 0.08, "The thorax reaching further forward under the head (units)."],
			["thorax_width", 1.0, 0.6, 1.6, "The thorax's width (x its own)."],
			["thorax_height", 1.0, 0.6, 1.6, "The thorax's height (x its own)."],
			["thorax_bulge", 1.0, 0.5, 1.6, "How much the thorax swells in its middle (x its own)."],
			["thorax_peak", 1.0, 0.3, 3.0, "The swell rounder (under 1) or sharper (over 1)."],
			["thorax_waist", 1.0, 0.3, 2.0, "How thick the thorax is at its ends (x its own)."],
		]],
		["Line", [
			["thorax_slant", 1.0, -1.0, 3.0, "How steeply the thorax slants, low in front and high behind (x its own)."],
			["thorax_hump", 1.0, -2.0, 4.0, "The hump along its top (x its own)."],
			["thorax_drop", 0.0, -0.03, 0.04, "The thorax lower (over 0) or higher (under 0) (units)."],
			["thorax_rings", 12, 4, 30, "Rings along the thorax."],
			["thorax_sides", 20, 8, 40, "Points round each of its rings."],
		]],
		["Neck and wing bases", [
			["prothorax_size", 1.0, 0.5, 1.8, "The neck (prothorax) between the head and the thorax (x its own)."],
			["prothorax_drop", 0.0, -0.03, 0.03, "The neck lower (over 0) or higher (under 0) (units)."],
			["wing_humps", 1.0, 0.0, 2.5, "The humps the wings rise from (x their own; 0 none)."],
		]],
	]],
	["head", "Head", "Animal heads", [
		["Eyes", [
			["eye_size", 1.0, 0.6, 1.6, "The compound eyes' size (x their own)."],
			["eye_width", 1.0, 0.6, 1.5, "The eyes' width (x their own)."],
			["eye_height", 1.0, 0.6, 1.5, "The eyes' height (x their own)."],
			["eye_depth", 1.0, 0.6, 1.6, "The eyes' depth, front to back (x their own)."],
			["eye_rings", 18, 6, 36, "Rings round the eyes' dome."],
			["eye_sides", 32, 10, 64, "Points round each of the eyes' rings."],
		]],
		["Face", [
			["face_size", 1.0, 0.4, 1.8, "The face below the eyes (x its own)."],
			["mouth_size", 1.0, 0.3, 2.0, "The mouthparts (x their own)."],
			["occiput_size", 1.0, 0.5, 1.6, "The back of the head (x its own)."],
			["crown_size", 1.0, 0.0, 3.0, "The small crown between the eyes (x its own)."],
			["face_drop", 0.0, -0.03, 0.03, "The face lower (over 0) or higher (under 0) (units)."],
			["mouth_drop", 0.0, -0.03, 0.04, "The mouthparts lower (over 0) or higher (under 0) (units)."],
			["occiput_back", 0.0, -0.03, 0.04, "The back of the head further back (over 0) or forward (under 0) (units)."],
		]],
		["Set", [
			["head_forward", 0.0, -0.03, 0.06, "The head carried further forward (units)."],
			["head_drop", 0.0, -0.04, 0.04, "The head carried lower (over 0) or higher (under 0) (units)."],
		]],
	]],
	["abdomen", "Abdomen", "Animal tails", [
		["Shape", [
			["abdomen_length", 1.0, 0.5, 1.6, "The abdomen's length (x its own)."],
			["abdomen_thickness", 1.0, 0.5, 2.0, "The abdomen's thickness all along (x its own)."],
			["abdomen_base", 1.0, 0.5, 2.0, "The swollen first segments (x their own)."],
			["abdomen_waist", 1.0, 0.5, 2.0, "The narrow waist behind them (x its own)."],
			["abdomen_tip", 1.0, 0.5, 2.0, "The last segments (x their own)."],
			["abdomen_round", 1.0, 0.6, 1.5, "The segments rounder (under 1) or deeper (over 1) in section."],
			["segment_pinch", 1.0, 0.0, 4.0, "How deep the joints between the segments are pinched (x their own)."],
			["abdomen_sides", 12, 5, 24, "Points round each of its rings."],
		]],
		["Line", [
			["abdomen_arch", 1.0, -2.0, 4.0, "The abdomen arched down in the middle (x its own)."],
			["abdomen_lift", 1.0, -3.0, 5.0, "The abdomen's end lifted (x its own)."],
			["abdomen_curl", 0.0, -0.1, 0.15, "The abdomen's tip curled down (units)."],
			["abdomen_swing", 0.0, -0.15, 0.15, "The abdomen's tip swung to one side (units)."],
			["abdomen_drop", 0.0, -0.04, 0.04, "The whole abdomen lower (over 0) or higher (under 0) (units)."],
		]],
		["Segments", [
			["segment_swell", 1.0, 0.6, 1.6, "How thick the segments are between their joints (x their own)."],
			["tip_length", 0.0, -0.03, 0.06, "The claspers set further back from the last segment (units)."],
		]],
	]],
	["antennae", "Antenna", "Animal heads", [
		["Shape", [
			["antenna_length", 1.0, 0.3, 4.0, "The antennae's length (x their own)."],
			["antenna_thickness", 1.0, 0.4, 3.0, "The antennae's thickness (x their own)."],
			["antenna_mid", 1.0, 0.3, 2.5, "How thick the antennae are halfway along (x their own)."],
			["antenna_tip", 1.0, 0.0, 4.0, "How thick the antennae's tips are (x their own)."],
			["antenna_sides", 5, 3, 12, "Points round each of the antennae's rings."],
		]],
		["Line", [
			["antenna_spread", 1.0, -1.0, 4.0, "How far apart the antennae splay (x their own)."],
			["antenna_lift", 1.0, -2.0, 4.0, "How steeply the antennae rise (x their own)."],
			["antenna_reach", 1.0, 0.0, 3.0, "How far forward the antennae reach (x their own)."],
			["antenna_bend", 0.0, -0.02, 0.02, "The antennae's middle raised (over 0) or lowered (under 0) (units)."],
			["antenna_droop", 0.0, -0.03, 0.03, "The antennae's tips lowered (over 0) or raised (under 0) (units)."],
		]],
		["Set", [
			["antenna_gap", 1.0, 0.0, 3.0, "How far apart the antennae's roots are (x their own)."],
			["antenna_base", 0.0, -0.03, 0.03, "The antennae's roots higher (over 0) or lower (under 0) on the face (units)."],
			["antenna_forward", 0.0, -0.03, 0.03, "The antennae's roots further forward (units)."],
		]],
		["Colour", [
			["antenna_dark", 1.0, 0.0, 1.0, "How dark the antennae are."],
			["antenna_pale", 0.0, 0.0, 1.0, "How much of the thorax's tint the antennae take."],
		]],
	], ["L", "R"]],
	["claspers", "Clasper", "Animal tails", [
		["Shape", [
			["clasper_length", 1.0, 0.3, 2.5, "The claspers' length (x their own)."],
			["clasper_size", 1.0, 0.4, 2.5, "The claspers' thickness (x their own)."],
			["clasper_root", 1.0, 0.3, 2.0, "How thick the claspers are at their roots (x their own)."],
			["clasper_mid", 1.0, 0.3, 2.0, "How thick the claspers are halfway along (x their own)."],
			["clasper_tip", 1.0, 0.0, 6.0, "How thick the claspers' tips are (x their own)."],
			["clasper_flat", 1.0, 0.3, 2.0, "The claspers flatter (under 1) or deeper (over 1) in section."],
			["clasper_sides", 6, 3, 16, "Points round each of the claspers' rings."],
		]],
		["Line", [
			["clasper_spread", 1.0, 0.0, 3.0, "How far apart the upper claspers spread (x their own)."],
			["clasper_lift", 1.0, -3.0, 4.0, "How much the claspers curve up and down (x their own)."],
			["clasper_hook", 0.0, -0.03, 0.03, "The claspers' tips hooked forward (over 0) or stretched back (under 0) (units)."],
			["clasper_set", 0.0, -0.02, 0.03, "The upper claspers' roots further back (over 0) or forward (under 0) (units)."],
			["clasper_drop", 0.0, -0.02, 0.02, "The upper claspers lower (over 0) or higher (under 0) (units)."],
		]],
		["Lower clasper", [
			["lower_length", 1.0, 0.0, 2.5, "The lower clasper's length beside the upper ones (x its own)."],
			["lower_drop", 0.0, -0.02, 0.02, "The lower clasper lower (over 0) or higher (under 0) (units)."],
		]],
		["Colour", [
			["clasper_dark", 1.0, 0.0, 1.2, "How dark the claspers are (x their own)."],
		]],
	], ["L", "R", "lower"]],
	["legs", "Leg", "Animal legs", [
		["Length", [
			["leg_length", 1.0, 0.5, 1.8, "All of each leg's length (x its own)."],
			["femur_length", 1.0, 0.5, 1.8, "The femur's length (x its own)."],
			["tibia_length", 1.0, 0.5, 1.8, "The tibia's length (x its own)."],
			["tarsus_length", 1.0, 0.3, 2.5, "The tarsus's length (x its own)."],
			["claw_size", 1.0, 0.0, 3.0, "The claws at the feet (x their own)."],
			["hind_growth", 1.0, 0.0, 2.5, "How much longer each pair is than the one before (x its own)."],
		]],
		["Pose", [
			["leg_spread", 1.0, 0.3, 2.0, "How far out to the sides the legs reach (x their own)."],
			["leg_reach", 1.0, -0.5, 2.0, "How far forward the knees reach (x their own)."],
			["leg_fold", 1.0, -0.5, 2.0, "How far back the shins fold under (x their own)."],
			["leg_spacing", 1.0, 0.5, 1.8, "How far apart the three pairs are (x their own)."],
			["leg_drop", 0.0, -0.02, 0.03, "The legs set lower (over 0) or higher (under 0) under the thorax (units)."],
		]],
		["Build", [
			["leg_thickness", 1.0, 0.5, 2.5, "The legs' thickness (x their own)."],
			["leg_sides", 6, 3, 12, "Points round each leg."],
			["spines", 3, 0, 6, "The spines along each tibia."],
			["spine_length", 1.0, 0.3, 3.0, "The spines' length (x their own)."],
		]],
	], ["FL", "FR", "ML", "MR", "HL", "HR"]],
	["wings", "Wing", "Animal wings", [
		["Span", [
			["wing_length", 1.0, 0.5, 1.6, "The wings' length (x their own)."],
			["hind_span", 1.0, 0.7, 1.3, "The hind wings' length against the fore wings' (x its own)."],
			["wing_gap", 1.0, 0.0, 5.0, "How far from their hinges the wings begin (x their own)."],
			["wing_span_steps", 28, 8, 56, "Steps along each wing."],
			["wing_chord_steps", 7, 2, 16, "Steps across each wing."],
		]],
		["Outline", [
			["wing_chord", 1.0, 0.5, 2.0, "How broad the wings are (x their own)."],
			["wing_root", 1.0, 0.3, 2.5, "How broad the wings are at their roots (x their own)."],
			["tip_shape", 1.0, 0.3, 3.0, "The wings' tips rounder (under 1) or squarer (over 1)."],
			["wing_taper", 1.0, 0.0, 4.0, "How much the wings narrow towards their tips (x their own)."],
			["lead_edge", 1.0, 0.3, 2.5, "How far before the vein the leading edge lies (x its own)."],
			["hind_breadth", 1.0, 0.0, 2.5, "The broad base of the hind wings (x its own)."],
		]],
		["Set", [
			["wing_sweep", 1.0, -2.0, 4.0, "How far back the wings' tips sweep (x their own)."],
			["camber", 1.0, -2.0, 4.0, "The wings' arch across their chord (x its own)."],
			["wing_droop", 1.0, -3.0, 5.0, "How far the wings' tips droop (x their own)."],
			["wing_dihedral", 0.0, -0.1, 0.15, "The wings' tips raised (over 0) or lowered (under 0) (units)."],
		]],
	], ["FL", "HL", "FR", "HR"]],
]

static var _mesh: ArrayMesh
static var _task := -1
static var _built: Builder
## What the last build made (the tests read it): {"legs", "wings", "segments", "build_ms"}.
static var made := {}


## Begin making the mesh on a worker (nothing if made or under way).
static func start() -> void:
	if _mesh != null or _task >= 0:
		return
	_built = Builder.new()
	_task = WorkerThreadPool.add_task(_built.run, false, "dragonfly mesh")


## The mesh made (or its task finished: mesh() then costs only the upload).
static func is_ready() -> bool:
	return _mesh != null or (_task >= 0 and WorkerThreadPool.is_task_completed(_task))


static func mesh() -> ArrayMesh:
	if _mesh == null:
		start()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var m := ArrayMesh.new()
		var body: Array = CEC.arrays_of(_built.body)
		var wings: Array = CEC.arrays_of(_built.wings)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wings)
		LodKit.later(m, [body, wings])   # (its levels of detail - LodKit)
		m.custom_aabb = AABB(Vector3(-1.0, -0.4, -0.9), Vector3(2.0, 1.2, 1.9))   # (the beating wings inside)
		made = {"legs": _built.legs, "wings": _built.wing_n, "segments": _built.segments, "build_ms": _built.ms}
		_built = null
		_mesh = m
	return _mesh


## (creature_ec.drop_caches) The shared mesh let go: the next one made as the cages' switch now says.
static func ec_forget() -> void:
	if _task < 0:
		_mesh = null


## (Morpheas: a worker) A dragonfly built with properties `vals` (AssetProps.values - the game's has none) in its
## parts (AssetParts): {"surfaces": [[part id, arrays, surface (0 the body, 1 the wings)]...], "joints"}.
static func build_parts(vals: Dictionary) -> Dictionary:
	var b := Builder.new()
	b.pv = vals
	b.run()
	var out: Array = []
	var objs: Array = []
	for si in 2:
		var p: Part = b.body if si == 0 else b.wings
		var by: Dictionary = CEC.split_of(p)
		for id: String in by:
			out.append([id, by[id], si])
		if p.has_meta("ec"):
			objs.append_array(p.get_meta("ec")["objects"])
	var res := {"surfaces": out, "joints": b.joints()}
	if not objs.is_empty():
		res["ecm"] = CEC.model("dragonfly", objs)
	return res


## Its two materials, one dragonfly's own (its hit flash, its wings' beat): [body, wings].
static func materials(c1: Color, c2: Color, _vals := {}) -> Array:
	var b := ShaderMaterial.new()
	b.shader = BODY_SHADER
	b.set_shader_parameter("c1", c1)
	b.set_shader_parameter("c2", c2)
	b.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	var w := ShaderMaterial.new()
	w.shader = WING_SHADER
	w.set_shader_parameter("tint", c2)
	w.set_shader_parameter("stigma", c1.darkened(0.6))
	w.set_shader_parameter("fore_hinge", FORE_HINGE)
	w.set_shader_parameter("hind_hinge", HIND_HINGE)
	return [b, w]


## One surface's vertices; normals smoothed from its faces at the end.
class Part:
	var v := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var flat_n := PackedVector3Array()   # (given normals: the wings)
	var marks := []                      # ([first vertex, part id]...: what's made after use(id) is that part's - Morpheas's parts)

	## What's made from here on is part `id`'s (AssetParts: the head, the legs...).
	func use(id: String) -> void:
		marks.append([v.size(), id])

	## Arrays `arr` (this one's arrays()) cut by its marks into its parts: {part id: arrays} - each part's own
	## vertices (every per-vertex channel: bones, weights and CUSTOM0 by their strides) and the triangles on them.
	func split(arr: Array) -> Dictionary:
		var n := v.size()
		var owner := PackedInt32Array()
		owner.resize(n)
		var ids: Array = []
		for k in marks.size():
			var id := str(marks[k][1])
			if not id in ids:
				ids.append(id)
			var to: int = int(marks[k + 1][0]) if k + 1 < marks.size() else n
			for i in range(int(marks[k][0]), to):
				owner[i] = ids.find(id)
		if ids.is_empty():
			ids.append("body")
		var out := {}
		for pk in ids.size():
			var remap := PackedInt32Array()
			remap.resize(n)
			var keep := PackedInt32Array()
			for i in n:
				remap[i] = -1
				if owner[i] == pk:
					remap[i] = keep.size()
					keep.append(i)
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			for slot in Mesh.ARRAY_MAX:
				var src: Variant = arr[slot]
				if src == null or slot == Mesh.ARRAY_INDEX:
					continue
				var stride: int = (src.size() / n) if n > 0 else 1
				var dst: Variant = src.duplicate()
				dst.resize(keep.size() * stride)
				for j in keep.size():
					for s in stride:
						dst[j * stride + s] = src[keep[j] * stride + s]
				a[slot] = dst
			var ix := PackedInt32Array()
			var src_i: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, src_i.size(), 3):
				if owner[src_i[t]] == pk:
					ix.append_array([remap[src_i[t]], remap[src_i[t + 1]], remap[src_i[t + 2]]])
			a[Mesh.ARRAY_INDEX] = ix
			out[ids[pk]] = a
		return out

	func add(p: Vector3, c: Color, a: Vector2, b: Vector2) -> int:
		v.append(p)
		col.append(c)
		uv.append(a)
		uv2.append(b)
		return v.size() - 1

	## (given counter-clockwise seen from outside; stored clockwise - Godot's front faces)
	func tri(a: int, b: int, c: int) -> void:
		idx.append_array([a, c, b])

	func arrays() -> Array:
		var n := flat_n
		if n.size() != v.size():
			n = PackedVector3Array()
			n.resize(v.size())
			for i in range(0, idx.size(), 3):
				var a := idx[i]
				var b := idx[i + 1]
				var c := idx[i + 2]
				var f := (v[c] - v[a]).cross(v[b] - v[a])   # (area-weighted, outward)
				n[a] += f
				n[b] += f
				n[c] += f
			for i in n.size():
				n[i] = n[i].normalized() if n[i].length_squared() > 1e-20 else Vector3.UP
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		return arr


class Builder:
	var body := Part.new()
	var wings := Part.new()
	var legs := 0
	var wing_n := 0
	var segments := 0
	var ms := 0.0
	var pv := {}    # (the build's properties - AssetProps.values; {} the game's: each one its default)
	var jl := []    # (where its parts meet: joints())

	func run() -> void:
		var t0 := Time.get_ticks_usec()
		_head()
		_thorax()
		_abdomen()
		_legs()
		for side in [-1.0, 1.0]:
			_wing(side, 0.0)
			_wing(side, 1.0)
		if preload("res://scripts/world/life/creature_ec.gd").on():   # (as ECurve cages)
			preload("res://scripts/world/life/creature_ec.gd").cage_part(body, {"mat": "creature.dragonfly", "name": "body"})
			preload("res://scripts/world/life/creature_ec.gd").cage_part(wings, {"mat": "creature.wing", "name": "wing"})
		ms = (Time.get_ticks_usec() - t0) / 1000.0

	## Property `k` of the build (`d` its default - the game's).
	func pf(k: String, d := 1.0) -> float:
		return float(pv.get(k, d))

	func pn(k: String, d: int) -> int:
		return int(pv.get(k, d))

	## Where its parts meet (AssetParts: [parent, child, at, the way out, up]).
	func joints() -> Array:
		return jl

	## What's made from here on in `p` is part `id`'s, on `parent` at `at` (the way out `dir`, its up `up`).
	func _part(p: Part, id: String, parent: String, at: Vector3, dir: Vector3, up: Vector3) -> void:
		p.use(id)
		if parent != "":
			jl.append([parent, id, at, dir.normalized(), up])

	## A body colour as the asset's properties have it (its own: none moved, as it is).
	func _tint(c: Color) -> Color:
		var e := pf("eye_colour")
		var k := pf("dark_amount")
		var t := pf("thorax_tint")
		if e != 1.0:
			c.r *= e
		if k != 1.0:
			c.g = minf(c.g * k, 1.0)
		if t != 1.0:
			c.b = minf(c.b * t, 1.0)
		return c

	## `keys` (Vector3s) moved `k` times as far from `o` (themselves at 1).
	static func about(keys: Array, o: Vector3, k: float) -> Array:
		if k == 1.0:
			return keys
		return keys.map(func(q): return o + (q - o) * k)

	## `rad` (Vector2s) times `k` (lerped from `k0` at the first to `k1` at the last: a taper).
	static func scaled(rad: Array, k0: float, k1 := INF) -> Array:
		if k1 == INF:
			k1 = k0
		if k0 == 1.0 and k1 == 1.0:
			return rad
		var out := []
		for i in rad.size():
			out.append((rad[i] as Vector2) * lerpf(k0, k1, float(i) / maxf(rad.size() - 1, 1)))
		return out

	## A tube through `pts` (ellipse radii `rad`: x across, y up), `sides` round,
	## its ends closed; per ring a colour, a UV and the UV2 its facets need
	## (`facet` > 0: UV2 = (round, along) / facet).
	func loft(pts: Array, rad: Array, cols: Array, uvs: Array, sides: int, facet := 0.0) -> void:
		var p := body
		var n := pts.size()
		var base := p.v.size()
		preload("res://scripts/world/life/creature_ec.gd").note_grid(p, base, n, sides + 1)
		var t0: Vector3 = (pts[1] - pts[0]).normalized()
		var up := Vector3.UP if absf(t0.y) < 0.9 else Vector3.BACK
		up = (up - t0 * up.dot(t0)).normalized()
		var along := 0.0
		for i in n:
			var t: Vector3
			if i == 0:
				t = t0
			elif i == n - 1:
				t = (pts[i] - pts[i - 1]).normalized()
			else:
				t = (pts[i + 1] - pts[i - 1]).normalized()
			up = (up - t * up.dot(t)).normalized()   # (carried along: no twist)
			var side := up.cross(t).normalized()
			if i > 0:
				along += (pts[i] - pts[i - 1]).length()
			var r: Vector2 = rad[i]
			var c := _tint(cols[i])
			for j in sides + 1:
				var a := TAU * j / sides
				var q: Vector3 = pts[i] + side * cos(a) * r.x + up * sin(a) * r.y
				var f := Vector2.ZERO
				if facet > 0.0:
					f = Vector2(float(j) / sides * TAU * (r.x + r.y) * 0.5, along) / facet
				p.add(q, c, uvs[i], f)
		for i in n - 1:
			for j in sides:
				var a := base + i * (sides + 1) + j
				var b := a + sides + 1
				p.tri(a, a + 1, b)
				p.tri(a + 1, b + 1, b)
		# (the ends: fans - a ring of radius 0 needs none)
		for e in [0, n - 1]:
			var r2: Vector2 = rad[e]
			if r2.length() < 1e-5:
				continue
			var c := p.add(pts[e], _tint(cols[e]), uvs[e], Vector2.ZERO)
			var ring: int = base + e * (sides + 1)
			for j in sides:
				if e == 0:
					p.tri(c, ring + j + 1, ring + j)
				else:
					p.tri(c, ring + j, ring + j + 1)

	## An ellipsoid (radii r) round `at`, its poles along `axis` (`stretch`: its front half's and its back half's
	## reach along the axis, x their own).
	func blob(at: Vector3, r: Vector3, axis: Vector3, col: Color, rings: int, sides: int, facet := 0.0, uv := Vector2(0, -1), stretch := Vector2.ONE) -> void:
		var pts := []
		var rad := []
		var cols := []
		var uvs := []
		axis = axis.normalized()
		var ra := axis.abs().dot(r)   # (its reach along the axis - the same either side)
		var other := Vector2(r.x, r.y) if absf(axis.z) > 0.5 else (Vector2(r.z, r.y) if absf(axis.x) > 0.5 else Vector2(r.x, r.z))
		for i in rings + 1:
			var th := PI * i / rings
			var ct := cos(th)
			if stretch != Vector2.ONE:
				ct *= stretch.x if ct > 0.0 else stretch.y
			pts.append(at - axis * ct * ra)
			rad.append(other * maxf(sin(th), 0.0))
			cols.append(col)
			uvs.append(uv)
		loft(pts, rad, cols, uvs, sides, facet)

	func _head() -> void:
		var o := Vector3(0, 0.0 - pf("head_drop", 0.0), 0.0 - pf("head_forward", 0.0))
		_part(body, "head", "thorax", Vector3(0, 0.0, -0.62) + o, Vector3.FORWARD, Vector3.UP)
		var eye := Color(1, 0, 0)
		var dark := Color(0, 1, 0)
		var plain := Color(0, 0, 0)
		# The two compound eyes - one dome over most of the head, the seam where they
		# meet on top drawn by the shader (the dome's pole hidden in it).
		var er := Vector3(0.094 * pf("eye_width"), 0.074 * pf("eye_height"), 0.07 * pf("eye_depth")) * pf("eye_size")
		blob(Vector3(0, 0.026, -0.664) + o, er, Vector3.UP, eye, pn("eye_rings", 18), pn("eye_sides", 32), 0.0085)
		blob(Vector3(0, -0.012 - pf("face_drop", 0.0), -0.716) + o, Vector3(0.05, 0.042, 0.034) * pf("face_size"), Vector3.BACK, plain, 8, 14)     # (the face: frons and clypeus)
		blob(Vector3(0, -0.05 - pf("mouth_drop", 0.0), -0.705) + o, Vector3(0.034, 0.026, 0.026) * pf("mouth_size"), Vector3.BACK, dark, 5, 12)      # (the mouthparts)
		blob(Vector3(0, 0.012, -0.624 + pf("occiput_back", 0.0)) + o, Vector3(0.06, 0.058, 0.034) * pf("occiput_size"), Vector3.BACK, dark, 6, 14)       # (the back of the head)
		blob(Vector3(0, 0.03, -0.73) + o, Vector3(0.016, 0.012, 0.012) * pf("crown_size"), Vector3.UP, plain, 4, 8)          # (the vertex, between the eyes)
		# Short antennae, bristles forward from the face (each a part of its own).
		var al := pf("antenna_length")
		var asp := pf("antenna_spread")
		var at := pf("antenna_thickness")
		var alift := pf("antenna_lift")
		var areach := pf("antenna_reach")
		var agap := 0.012 * pf("antenna_gap")
		var abase := pf("antenna_base", 0.0)
		var afwd := pf("antenna_forward", 0.0)
		var amid := pf("antenna_mid")
		var atip := pf("antenna_tip")
		var abend := pf("antenna_bend", 0.0)
		var adroop := pf("antenna_droop", 0.0)
		var ac := Color(0, pf("antenna_dark"), pf("antenna_pale", 0.0))
		for side in [-1.0, 1.0]:
			var a := Vector3(side * agap, 0.022 + abase, -0.74 - afwd) + o
			_part(body, "antennae#" + ("L" if side < 0.0 else "R"), "head", a, Vector3(side * 0.3, 0.5, -1), Vector3.UP)
			loft([a, a + Vector3(side * 0.005 * asp, 0.008 * alift, -0.012 * areach) * al + Vector3(0, abend, 0), a + Vector3(side * 0.012 * asp, 0.02 * alift, -0.03 * areach) * al - Vector3(0, adroop, 0)],
				[Vector2(0.003, 0.003) * at, Vector2(0.0018, 0.0018) * at * amid, Vector2(0.0005, 0.0005) * at * atip], [ac, ac, ac],
				[Vector2(0, -1), Vector2(0, -1), Vector2(0, -1)], pn("antenna_sides", 5))

	func _thorax() -> void:
		_part(body, "thorax", "", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		var th := Color(0, 0, 1)
		# The neck (prothorax) and the synthorax - slanted: the legs forward under it, the wings back on top.
		blob(Vector3(0, 0.0 - pf("prothorax_drop", 0.0), -0.59), Vector3(0.042, 0.042, 0.035) * pf("prothorax_size"), Vector3.BACK, Color(0, 0.6, 0.6), 6, 14)
		var pts := []
		var rad := []
		var cols := []
		var uvs := []
		var n := pn("thorax_rings", 12)
		var L := pf("thorax_length")
		var z0 := -0.575 - pf("thorax_front", 0.0)
		var z1 := -0.255
		if L != 1.0:
			z0 = -0.415 + (z0 + 0.415) * L
			z1 = -0.415 + (z1 + 0.415) * L
		var slant := pf("thorax_slant")
		var hump := 0.012 * pf("thorax_hump")
		var drop := pf("thorax_drop", 0.0)
		var ww := 0.02 * pf("thorax_waist")
		var hw := 0.025 * pf("thorax_waist")
		var bw := 0.058 * pf("thorax_bulge") * pf("thorax_width")
		var bh := 0.078 * pf("thorax_bulge") * pf("thorax_height")
		var pk := pf("thorax_peak")
		for i in n + 1:
			var f := float(i) / n
			var z := lerpf(z0, z1, f)
			var y := lerpf(-0.02 * slant, 0.025 * slant, f) + sin(f * PI) * hump - drop
			var bulge := sin(PI * (0.06 + 0.86 * pow(f, 0.85)))
			var w := ww + bw * pow(bulge, 0.6 * pk)
			var h := hw + bh * pow(bulge, 0.55 * pk)
			pts.append(Vector3(0, y, z))
			rad.append(Vector2(w, h))
			cols.append(th)
			uvs.append(Vector2(0, -1))
		loft(pts, rad, cols, uvs, pn("thorax_sides", 20))
		# (the wing bases: small humps)
		var hs := pf("wing_humps")
		for hinge in [FORE_HINGE, HIND_HINGE]:
			for side in [-1.0, 1.0]:
				blob(Vector3(side * hinge.x, hinge.y - 0.008, hinge.z), Vector3(0.018, 0.012, 0.03) * hs, Vector3.BACK, Color(0, 0.7, 0.5), 4, 8)

	func _abdomen() -> void:
		var ab0 := ABD_START
		var ab1 := ABD_END
		var L := pf("abdomen_length")
		if L != 1.0:
			ab1 = ab0 + (ab1 - ab0) * L
		_part(body, "abdomen", "thorax", Vector3(0, 0.012, ab0), Vector3.BACK, Vector3.UP)
		var total := 0.0
		for l in ABDOMEN:
			total += l
		var pts := []
		var rad := []
		var cols := []
		var uvs := []
		var at := 0.0
		# radius per segment (S1-2 swollen, S3 the waist, S7-8 a little wider, then tapering)
		var R := [0.04, 0.042, 0.03, 0.026, 0.026, 0.026, 0.028, 0.03, 0.028, 0.024]
		var kr := [pf("abdomen_base"), pf("abdomen_base"), pf("abdomen_waist"), 1.0, 1.0, 1.0, 1.0, pf("abdomen_tip"), pf("abdomen_tip"), pf("abdomen_tip")]
		var th := pf("abdomen_thickness")
		for s in R.size():
			var k: float = float(kr[s]) * th
			if k != 1.0:
				R[s] = float(R[s]) * k
		var pinch := pf("segment_pinch")
		var p0 := 0.86 if pinch == 1.0 else 1.0 - 0.14 * pinch
		var p1 := 0.97 if pinch == 1.0 else 1.0 - 0.03 * pinch
		var arch := 0.018 * pf("abdomen_arch")
		var lift := 0.01 * pf("abdomen_lift")
		var flat := 1.12 * pf("abdomen_round")
		var curl := pf("abdomen_curl", 0.0)
		var swing := pf("abdomen_swing", 0.0)
		var swell := pf("segment_swell")
		var adrop := pf("abdomen_drop", 0.0)
		for s in ABDOMEN.size():
			var len: float = ABDOMEN[s] / total
			var r0: float = R[s]
			var r1: float = R[mini(s + 1, R.size() - 1)] if s < R.size() - 1 else r0 * 0.8
			for k in [0.0, 0.08, 0.3, 0.7, 0.93]:
				var f: float = (at + len * k)
				var z := lerpf(ab0, ab1, f)
				var r := lerpf(r0, r1, k * k) * (p0 if k == 0.0 else (p1 if k == 0.08 else swell))
				var y := 0.012 - sin(f * PI) * arch + f * f * lift - adrop
				var x := 0.0
				if curl != 0.0 or swing != 0.0:
					y -= curl * f * f * f
					x = swing * f * f
				pts.append(Vector3(x, y, z))
				rad.append(Vector2(r, r * flat))
				cols.append(Color(0, 0, 0))
				uvs.append(Vector2(f, s + k))
			at += len
			segments += 1
		var tip := Vector3(swing, 0.012 - 0 + 0.01 - curl - adrop, ab1 + pf("tip_length", 0.0))
		pts.append(tip)
		rad.append(Vector2(0.012, 0.012) * pf("abdomen_tip"))
		cols.append(Color(0, 0, 0))
		uvs.append(Vector2(1.0, 9.99))
		loft(pts, rad, cols, uvs, pn("abdomen_sides", 12))
		# The claspers: two upper cerci and the lower epiproct (each a part of its own).
		var dark := Color(0, minf(0.85 * pf("clasper_dark"), 1.0), 0)
		var cl := pf("clasper_length")
		var cs := pf("clasper_spread")
		var cz := pf("clasper_size")
		var clift := pf("clasper_lift")
		var hook := pf("clasper_hook", 0.0)
		var cr := pf("clasper_root")
		var cm := pf("clasper_mid")
		var ct := pf("clasper_tip")
		var cf := pf("clasper_flat")
		var cset := pf("clasper_set", 0.0)
		var cdrop := pf("clasper_drop", 0.0)
		var csides := pn("clasper_sides", 6)
		for side in [-1.0, 1.0]:
			var a := tip + Vector3(side * 0.012 * cs, 0.006 - cdrop, -0.012 + cset)
			_part(body, "claspers#" + ("L" if side < 0.0 else "R"), "abdomen", a, Vector3(side * 0.2, 0, 1), Vector3.UP)
			loft([a, a + Vector3(side * 0.008 * cs, 0.002 * clift, 0.035) * cl, a + Vector3(side * 0.004 * cs, -0.006 * clift, 0.065) * cl - Vector3(0, 0, hook)],
				[Vector2(0.008 * cr, 0.007 * cr * cf) * cz, Vector2(0.006 * cm, 0.005 * cm * cf) * cz, Vector2(0.0008 * ct, 0.0008 * ct * cf) * cz], [dark, dark, dark],
				[Vector2(1, -1), Vector2(1, -1), Vector2(1, -1)], csides)
		var e := tip + Vector3(0, -0.01 - pf("lower_drop", 0.0), -0.008)
		var ll := cl * pf("lower_length")
		_part(body, "claspers#lower", "abdomen", e, Vector3.BACK, Vector3.UP)
		loft([e, e + Vector3(0, -0.006 * clift, 0.03) * ll, e + Vector3(0, 0.004 * clift, 0.05) * ll - Vector3(0, 0, hook)],
			[Vector2(0.008 * cr, 0.005 * cr * cf) * cz, Vector2(0.005 * cm, 0.004 * cm * cf) * cz, Vector2(0.0008 * ct, 0.0008 * ct * cf) * cz], [dark, dark, dark],
			[Vector2(1, -1), Vector2(1, -1), Vector2(1, -1)], csides)

	## Six legs folded forward under the thorax (a basket, as in flight): coxa,
	## femur, tibia, tarsus with its claw - the hind ones longest.
	func _legs() -> void:
		var dark := Color(0, 1, 0)
		var ns := Vector2(0, -1)
		var gl := pf("leg_length")
		var kf := pf("femur_length")
		var kt := pf("tibia_length")
		var ka := pf("tarsus_length")
		var kc := pf("claw_size")
		var spread := pf("leg_spread")
		var reach := pf("leg_reach")
		var grow := 0.22 * pf("hind_growth")
		var gap := 0.06 * pf("leg_spacing")
		var drop := pf("leg_drop", 0.0)
		var fold := pf("leg_fold")
		var lt := pf("leg_thickness")
		var sides := pn("leg_sides", 6)
		var spines := pn("spines", 3)
		var sl := pf("spine_length")
		for pair in 3:
			var z := -0.535 + pair * gap
			var g := (1.0 + pair * grow) * gl
			for side in [-1.0, 1.0]:
				var hip := Vector3(side * 0.024, -0.055 + pair * 0.006 - drop, z)
				_part(body, "legs#%s%s" % [["F", "M", "H"][pair], "L" if side < 0.0 else "R"], "thorax", hip, Vector3(side * 0.5, -0.4, -0.6), Vector3.UP)
				var knee := hip + Vector3(side * 0.05 * spread, -0.035, (-0.06 - pair * 0.012) * reach) * g * kf
				var ankle := knee + Vector3(side * 0.006, -0.05, (0.055 + pair * 0.01) * fold) * g * kt
				var toe := ankle + Vector3(0, -0.004, -0.032) * g * ka
				var claw := toe + Vector3(0, 0.006, -0.008) * kc
				loft([hip, hip.lerp(knee, 0.12), hip.lerp(knee, 0.5), knee.lerp(hip, 0.04), knee],
					scaled([Vector2(0.012, 0.012), Vector2(0.009, 0.009), Vector2(0.008, 0.0085), Vector2(0.0075, 0.0075), Vector2(0.006, 0.006)], lt),
					[dark, dark, dark, dark, dark], [ns, ns, ns, ns, ns], sides)
				loft([knee, knee.lerp(ankle, 0.5), ankle],
					scaled([Vector2(0.006, 0.006), Vector2(0.005, 0.005), Vector2(0.004, 0.004)], lt), [dark, dark, dark], [ns, ns, ns], sides)
				loft([ankle, ankle.lerp(toe, 0.5), toe, claw],
					scaled([Vector2(0.0038, 0.0038), Vector2(0.003, 0.003), Vector2(0.0025, 0.0025), Vector2(0.0005, 0.0005)], lt),
					[dark, dark, dark, dark], [ns, ns, ns, ns], maxi(sides - 1, 3))
				legs += 1
				# (the spines along the tibia: a few short bristles)
				for b in spines:
					var at := knee.lerp(ankle, 0.25 + b * 0.25)
					loft([at, at + Vector3(side * 0.004, 0.002, -0.012) * g * sl], [Vector2(0.0018, 0.0018), Vector2(0.0003, 0.0003)],
						[dark, dark], [ns, ns], maxi(sides - 2, 3))

	## The wing's chord at `s` (0 root .. 1 tip): long and narrow, the hind one
	## broader at its base (its anal field).
	static func chord(s: float, hind: float) -> Vector2:
		var root := 0.32 + 0.68 * smoothstep(0.0, 0.16, s)
		var tip := pow(maxf(1.0 - pow(s, 5.0), 0.0), 0.5)
		var c := (0.155 + 0.03 * hind) * root * tip * (1.0 - 0.12 * s)
		var lead := c * 0.22
		var trail := c * 0.78
		if hind > 0.5:
			trail += 0.1 * (1.0 - smoothstep(0.04, 0.42, s)) * smoothstep(0.0, 0.05, s)
		return Vector2(lead, maxf(trail, 0.002))

	## chord() as the build's properties shape it (the game's: chord()).
	func _chord(s: float, hind: float) -> Vector2:
		var kr := pf("wing_root")
		var kt := pf("tip_shape")
		var kn := pf("wing_taper")
		var kl := pf("lead_edge")
		var kb := pf("hind_breadth")
		if kr == 1.0 and kt == 1.0 and kn == 1.0 and kl == 1.0 and kb == 1.0:
			return chord(s, hind) * pf("wing_chord")
		var root := 0.32 * kr + (1.0 - 0.32 * kr) * smoothstep(0.0, 0.16, s)
		var tip := pow(maxf(1.0 - pow(s, 5.0 * kt), 0.0), 0.5)
		var c := (0.155 + 0.03 * hind) * root * tip * (1.0 - 0.12 * kn * s)
		var lead := c * 0.22 * kl
		var trail := c * (1.0 - 0.22 * kl)
		if hind > 0.5:
			trail += 0.1 * kb * (1.0 - smoothstep(0.04, 0.42, s)) * smoothstep(0.0, 0.05, s)
		return Vector2(lead, maxf(trail, 0.002)) * pf("wing_chord")

	func _wing(side: float, hind: float) -> void:
		var p := wings
		wing_n += 1
		var hinge := HIND_HINGE if hind > 0.5 else FORE_HINGE
		var h := Vector3(side * hinge.x, hinge.y, hinge.z)
		_part(p, "wings#%s%s" % ["H" if hind > 0.5 else "F", "L" if side < 0.0 else "R"], "thorax", h, Vector3(side, 0, 0), Vector3.UP)
		var ns := pn("wing_span_steps", 28)
		var nc := pn("wing_chord_steps", 7)
		var base := p.v.size()
		preload("res://scripts/world/life/creature_ec.gd").note_grid(p, base, ns + 1, nc + 1)
		var span := WING_LEN * pf("wing_length") * ((0.96 * pf("hind_span")) if hind > 0.5 else 1.0)
		var sw := pf("wing_sweep")
		var cam := 0.006 * pf("camber")
		var droop := 0.008 * pf("wing_droop")
		var dih := pf("wing_dihedral", 0.0)
		var gap := 0.004 * pf("wing_gap")
		for i in ns + 1:
			var s := float(i) / ns
			s = 1.0 - pow(1.0 - s, 1.25)   # (finer toward the tip's curve)
			var c := _chord(s, hind)
			var sweep := (s * s * 0.03 + (0.025 * s if hind > 0.5 else 0.0)) * sw   # (the tips swept back a little)
			for j in nc + 1:
				var f := float(j) / nc
				var z := h.z + sweep + lerpf(-c.x, c.y, f)
				var y := h.y + sin(f * PI) * cam * (1.0 - s) - s * droop + s * dih   # (a little camber, a little droop)
				p.add(Vector3(h.x + side * (gap + s * span), y, z), Color(1, 1, 1), Vector2(s, f), Vector2(side, hind))
				p.flat_n.append(Vector3.UP)
		for i in ns:
			for j in nc:
				var a := base + i * (nc + 1) + j
				var b := a + nc + 1
				if side > 0.0:   # (facing up)
					p.tri(a, a + 1, b)
					p.tri(a + 1, b + 1, b)
				else:
					p.tri(a, b, a + 1)
					p.tri(a + 1, b, b + 1)
