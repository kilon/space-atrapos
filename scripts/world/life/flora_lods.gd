class_name FloraLods
extends RefCounted
## The plants' levels of detail and their reach (CosmosFlora's meshes,
## CosmosPlanet's patches): the forests and the maquis drawn out to the
## horizon, each plant at the detail its size on screen needs.
##
## A chain of meshes a species, from every branch and leaf down to a handful
## of triangles: near (twigs and leaf cards), mid (clumps fringed with cards),
## far (coarse clumps), low (a few lobes and a trunk - made here from the far
## mesh: its leaves clustered into ellipsoids) and the impostor (three crossed
## cards and one across the top - the far mesh drawn into an atlas here, on the
## design's worker, from the side and from above). Which one draws a plant is
## chosen per plant, every frame, in the shader (flora.gdshaderinc): its
## distance over its size (`size_m`) - so a big plane tree keeps its leaves
## further than a small olive - through the bands LOD_K; next to a band's edge
## both meshes draw, each a complementary dither of the screen's pixels, so one
## melts into the next. Which plants each mesh is handed is CosmosPlanet's near
## field (gathered round the camera on a worker); the patches draw the impostors.
##
## Reach: every plant has a distance it fades out by (a dither too). Near, all
## of them; further, a share falling as 1 / distance (D0) - a forest stays a
## forest to the horizon at a fraction of the plants. The quadtree carries them:
## each patch (from level `top` down) owns the plants whose reach falls in its
## band (LEVEL_REACH x its size - beyond where its children take over, short of
## where its parent does), and hands them down - a patch's plants are its
## parent's (those on it) and its own. So a patch and its children draw the
## same plants where both could be seen: nothing appears or jumps when the
## ground refines. Coarse patches set each plant on their own (coarse) ground.
##   FloraLods.chain(sp)                       # (CosmosFlora._species) sp["lods"], "low", "h", "reach"
##   var atlas := FloraLods.bake(species)      # the impostors: {image, grid}, sp["imp"]
##   FloraLods.own(...) / inherit(...) / build(...)   # (CosmosPlanet's workers)

## Levels: the same tree with fewer parts. Distance / size (x, times the Detail
## setting) is a continuous detail value; every part that goes (a leaf card, a twig,
## a small limb, a clump of the far crown) has the x it is gone by and shrinks to
## nothing into where it grows from over a window before it - leaves into their
## twig, twigs into their branch - while the leaves left grow a little to keep the
## crown full; the crown's clumps grow from their centres as the last leaves go,
## then the small ones shrink away and the big ones swell, down to a few lobes. The
## meshes (LOD_K: the x each starts at) are nested cuts of one ranked tree: each
## holds the parts alive somewhere in its band - what one lacks, the one before has
## already shrunk away by the switch, so the swap changes nothing on screen. Then
## the impostor (IMP), the tree a few dozen pixels tall. The shader's copies:
## flora.gdshaderinc LK and the X_ constants.
const LOD_K := [0.0, 2.5, 4.0, 6.0, 8.5, 12.0, 16.0, 22.0, 28.0]
const LOD_T := 0.0             # (no blend between levels: the shrinking parts carry it)
const IMP := 8                 # (the impostor's level: LOD_K.size() - 1)
const LOW := 7
const FAR := 4                 # (the far tier - CosmosPlanet's gathering: levels from here)
const X_C0 := 1.5              # leaf cards (and their twigs) go from here...
const X_C1 := 12.0             # ...to here, a twig's at a time (its rank)
                               # its leaves still on, its trees were a third of a forest's triangles (120 fps, 2026-12-23)
const W_C := 1.0               # (a card shrinks over this much x)
const P_C := 2.0               # (the cards' ranks spread: most go early - share left 1 - u^(1/P_C))
const CARD_GROW := 1.9         # (the leaves left grow this much at most)
const X_G0 := 6.0              # the crown's clumps grow from their centres from here...
const X_G1 := 11.5            # ...to here, the biggest first
const W_G := 2.5
const X_M0 := 13.0             # the small clumps shrink away from here...
const X_M1 := 22.0             # ...to here, the smallest first - LOBES left
const W_M := 2.0
const LOBES := 4
const X_B0 := 4.0              # the smallest limbs (depth 0) gone by here, the next (depth 1) by X_B1 - at
const X_B1 := 12.0             # levels' starts (LOD_K): no level carries limbs gone all through it
const W_B := 2.0
const BODY := [1.0, 0.85, 0.7, 0.55, 0.42, 0.3, 0.22, 0.15]   # (the body - trunk, big limbs, a spire's column - simplified level by level: LodKit)

const LIMB_GIRTH := 0.7   # (a simplified limb keeps this much of its bark's area at least: a thinner one is seen to lose its wood)
const LIMBS := [0.8, 0.45, 0.4, 0.33, 0.3, 0.25, 0.2, 0.2]   # (the limbs, likewise: whole at every level they were two
                               # thirds of a tree 100 m off, inside its crown - a forest's dearest triangles)

## The Detail setting (Settings.detail: the error allowed on screen, px - CosmosPlanet
## keeps this as it): every band's distances divided by it (finer under 1, coarser over).
static var detail := 1.0
const D0 := 120.0              # m: every plant drawn this near; beyond, D0 / distance of them
const TREE_REACH := 3500.0     # m: the furthest trees
const BUSH_REACH := 320.0
const OTHER_REACH := 900.0     # (crystals, fungi, cacti)
const LEVEL_REACH := 2.6       # a patch's plants reach this many of its sizes at most
static var fast_pics := true   # (false: the scripts' own pictures - the tests')
const CELL := 64               # px: an impostor's view in the atlas
const COLS := 9
const VIEWS := 8               # an impostor's views around it (and one from above: VIEWS + 1 cells a stand)
const LEAF_SHADE := 0.965      # (the crown's clumps' mean shade in the shader - its grain - as sRGB: baked in)
const REC := 15                # floats a plant record: a, b, dir xyz, h, sink, sc, turn, lean xz, squash xyz, reach
const LOW_SPRAY := 1.6         # (an ellipsoid's radii: this many of its points' spread)

## The chain's properties (AssetProps - Morpheas's Properties tab: chain's `lp`), each at a default that is the
## chain as the game makes it (the game passes none - and the shader, flora.gdshaderinc, keeps its own copies of
## these: here they change which parts each level's mesh carries, and when they go): where each level starts, its
## parts' (PARTS) - how the wood is simplified and when the limbs and twigs go, when the leaves and the crown's
## clumps go and come.
const PROPS := [
	["Levels", [
		["levels_scale", 1.0, 0.4, 2.5, "Every level starting further off (over 1) or nearer (x its distance over the plant's size)."],
		["level_1", 1.0, 0.4, 1.5, "Where level 1 starts (the leaves thinning: x its own)."],
		["level_2", 1.0, 0.4, 1.5, "Where level 2 starts (x its own)."],
		["level_3", 1.0, 0.4, 1.5, "Where level 3 starts (x its own)."],
		["level_4", 1.0, 0.4, 1.5, "Where level 4 starts: the far tier (x its own)."],
		["level_5", 1.0, 0.4, 1.5, "Where level 5 starts (x its own)."],
		["level_6", 1.0, 0.4, 1.5, "Where level 6 starts (x its own)."],
		["level_7", 1.0, 0.4, 1.3, "Where level 7 starts: a few lobes on a trunk (x its own)."],
	]],
]

## Its parts (AssetParts): the wood (the trunk - "wood#trunk", each stem "wood#trunk<n>" - and each limb, "wood#<n>")
## and the foliage (each clump of leaves with its twigs, "foliage#<n>"), as CosmosFlora's entities.
const PARTS := [
	["wood", "Wood", "Tree wood levels", [
		["Limbs", [
			["small_limbs_gone", 1.0, 0.3, 3.0, "How far off the smallest limbs are gone by (x its own)."],
			["big_limbs_gone", 1.0, 0.3, 2.5, "How far off the next limbs are gone by (x its own)."],
			["small_limbs_spread", 0.0, 0.0, 6.0, "The smallest limbs going one by one over this much further, not all at once."],
			["big_limbs_spread", 0.0, 0.0, 6.0, "The next limbs going one by one over this much further, not all at once."],
			["limb_order", 0, ["the design's own (the smallest first)", "all together", "the biggest first", "never"], "Which limbs go first."],
			["limbs_kept", 0, 0, 20, "The longest limbs that never go: a far tree's bare bones."],
			["limb_linger", 0.0, -2.0, 6.0, "Every limb staying this much further off (over 0) or going this much nearer."],
			["body_least", 200, 20, 300, "The fewest triangles the trunk and the big limbs need before the far levels simplify them."],
		]],
		["Twigs", [
			["twigs_first", 1.0, 0.2, 4.0, "How far off the first twigs and their leaves go (x its own)."],
			["twigs_last", 1.0, 0.4, 2.0, "How far off the last twigs and their leaves go (x its own)."],
			["twig_ranks", 2.0, 0.5, 5.0, "How early most twigs go: over 1, most of them soon after the first."],
			["twig_linger", 1.0, 0.0, 6.0, "How long a twig stays after its leaves have gone (x its own)."],
			["twig_order", 0, ["the design's own (at random)", "the lowest first", "the outermost first", "the smallest clumps' first"], "Which twigs go first."],
			["twig_variant", 0, 0, 30, "Another random order for the twigs to go in."],
			["twigs_kept", 0, 0, 40, "The twigs that never go (the last to go, kept): leaves to the last level."],
		]],
	]],
	["foliage", "Foliage", "Tree foliage levels", [
		["Leaves", [
			["card_lead", 1.0, 0.0, 4.0, "How long before its twig each leaf goes (x its own)."],
			["card_window", 1.0, 0.0, 4.0, "How long a leaf takes to shrink away (x its own): the first twigs' go later with it."],
		]],
		["Crown", [
			["clumps_from", 1.0, 0.4, 1.8, "How far off the crown's clumps start growing in (x its own)."],
			["clumps_to", 1.0, 0.5, 1.8, "How far off the last of them has grown in (x its own)."],
			["clump_window", 1.0, 0.0, 2.5, "How long each clump takes to grow in (x its own)."],
			["shrink_from", 1.0, 0.4, 1.6, "How far off the small clumps start going (x its own)."],
			["shrink_to", 1.0, 0.5, 1.6, "How far off the last of them has gone (x its own)."],
			["shrink_window", 1.0, 0.0, 3.0, "How long each small clump takes to go (x its own)."],
			["lobes", 4, 1, 12, "The clumps that never go: the crown's lobes at the last level."],
			["clump_order", 0, ["the design's own (the biggest first)", "the smallest first", "highest first", "at random"], "Which clumps grow in first (and go last)."],
		]],
		["Far clumps", [
			["far_clump_size", 1.0, 0.4, 2.0, "How big the crown's clumps are seen from afar (x their own)."],
			["far_clump_flat", 1.0, 0.4, 2.0, "How tall they are against their width (x their own)."],
			["far_clump_shade", 0.0, -0.5, 0.5, "Their colour lighter (over 0) or darker (under 0)."],
			["far_clump_lift", 0.0, -1.0, 1.5, "Them raised (over 0) or lowered, as much of their size."],
			["far_clump_detail", 0, ["the design's own (coarse)", "fine"], "How finely they're made: a few big facets, or rounder."],
		]],
	]],
]


static func is_stand(sp: Dictionary) -> bool:
	return not (str(sp["kind"]) in ["grass", "flower"])


## The share of plants drawn at `d` m.
static func share(d: float) -> float:
	return 1.0 if d <= D0 else D0 / d


## The continuous level at `x` = distance / size (the shader's lod_t).
static func lod_t(x: float) -> float:
	for k in range(LOD_K.size() - 1, -1, -1):
		if x >= float(LOD_K[k]):
			var w: float = (float(LOD_K[k + 1]) - float(LOD_K[k])) if k + 1 < LOD_K.size() else float(LOD_K[k])
			return k + (x - float(LOD_K[k])) / w
	return 0.0


## The distance / size at level `t` (lod_t's inverse).
static func x_of(t: float) -> float:
	var k := clampi(int(floor(t)), 0, LOD_K.size() - 1)
	var w: float = (float(LOD_K[k + 1]) - float(LOD_K[k])) if k + 1 < LOD_K.size() else float(LOD_K[k])
	return maxf(float(LOD_K[k]) + (t - k) * w, 0.0)


## The distances / size the meshes of levels lo..hi draw at, their blends either side included.
static func band_x(lo: int, hi: int) -> Vector2:
	return Vector2(0.0 if lo == 0 else x_of(lo - LOD_T * 0.5), INF if hi + 1 >= LOD_K.size() else x_of(hi + 1 + LOD_T * 0.5))


## The level a plant `size` m big draws `d` m off at the Detail setting (no crossfade).
static func level_for(d: float, size: float) -> int:
	return level_at(d * detail / maxf(size, 0.05))


## The level drawn at `x` (no crossfade): 0 near .. IMP the impostor.
static func level_at(x: float) -> int:
	return mini(int(lod_t(x)), LOD_K.size() - 1)


# --- The chain -------------------------------------------------------------------

## (Worker) A species' chain of meshes: sp["lods"] = [[arrays, lo, hi], ...] -
## its levels (organic()), its low mesh, its size (m, for the bands) and how far
## it's seen.
## `lp`: its properties (AssetProps.values - none: as the game makes it; Morpheas's).
static func chain(sp: Dictionary, lp := {}) -> void:
	var far: Array = sp["far"]
	sp["lods"] = organic(sp, lp)
	sp["low"] = _low(far)
	var b := _bounds(far)
	sp["h"] = maxf(b.y, b.x * 1.4)   # (its size on screen: the larger of its height and (most of) its spread)
	if str(sp["design"]) in ["phrygana", "rockrose"]:   # (knee-high: their leaves kept half as far again - you stand right over them)
		sp["h"] = float(sp["h"]) * 1.5
	var kind := str(sp["kind"])
	sp["reach"] = TREE_REACH if kind in ["tree", "spire"] else BUSH_REACH if kind == "bush" else OTHER_REACH


## The ranked tree (its near mesh - or its mid one, a plant without - and its parts
## from CosmosFlora.M) as nested level meshes, levels 0..LOW: [[arrays, lo, hi], ...]
## - each with CUSTOM0 (where each vertex's part grows from, and when it goes:
## part_code) for the shader to shrink and grow the parts by. A species tracking its entities (CosmosFlora's
## props): each level its vertices' entities too ([arrays, lo, hi, ents] - Morpheas's parts). `lp`: the chain's
## properties (none: as the game makes it).
static func organic(sp: Dictionary, lp := {}) -> Array:
	var base: Array = sp["near"] if sp.has("near") else sp["arrays"]
	var parts: Array = sp.get("parts0" if sp.has("near") else "parts1", [PackedInt32Array(), []])
	var t := _Tree.new(base, parts[0], parts[1], hash(str(sp["design"])), parts[2] if parts.size() > 2 else PackedInt32Array(), lp, sp.get("props", {}),
		sp.get("bark0" if sp.has("near") else "bark1", PackedFloat32Array()))
	return t.levels()


## A part's timing in one float (CUSTOM0.w): 1 + floor(born x 8) x 1024 + gone
## (born 0: always there; gone 999: never goes - by x 1023).
static func part_code(born: float, gone: float) -> float:
	return 1.0 + floor(born * 8.0) * 1024.0 + minf(gone, 1022.0)


## A part's scale at x (the shader's sums - flora.gdshaderinc part_scale): growing from
## `born` over `w_in`, gone by `gone` over `w_out`.
static func part_scale(x: float, born: float, gone: float, w_in: float, w_out: float) -> float:
	var s := 1.0 - smoothstep(gone - w_out, gone, x)
	if born > 0.0:
		s *= smoothstep(born, born + w_in, x)
	return s


## A level mesh's arrays with its parts posed as at x (shrunk, grown - as the
## shader draws them).
static func posed(arr: Array, x: float) -> Array:
	var cu = arr[Mesh.ARRAY_CUSTOM0]
	if cu == null:
		return arr
	var o := arr.duplicate()
	var vs: PackedVector3Array = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var u2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var c: PackedFloat32Array = cu
	for v in vs.size():
		var w := c[v * 4 + 3]
		if w < 0.5:
			continue
		var a := Vector3(c[v * 4], c[v * 4 + 1], c[v * 4 + 2])
		vs[v] = a + (vs[v] - a) * shrink_of(w, u2[v].x > 2.5 and u2[v].x < 6.5, x)
	o[Mesh.ARRAY_VERTEX] = vs
	return o


## Whether a part gone by `out_x` is a small limb (they go at X_B0 or X_B1 - over W_B).
static func is_limb(out_x: float) -> bool:
	return absf(out_x - X_B0) < 0.01 or absf(out_x - X_B1) < 0.01


## A vertex's scale about its part's anchor at x - the shader's sums (flora.gdshaderinc
## vertex()): `w` its CUSTOM0.w, `card` whether it's on a leaf card.
static func shrink_of(w: float, card: bool, x: float) -> float:
	if w < 0.5:
		return 1.0
	var c := w - 1.0
	var bq := floorf(c / 1024.0)
	var born := bq / 8.0
	var out_x := c - bq * 1024.0
	var w_out := W_M if born > 0.0 else (W_B if not card and is_limb(out_x) else W_C)
	var s := 1.0 - smoothstep(out_x - w_out, out_x, x)
	if born > 0.0:
		s *= smoothstep(born, born + W_G, x)
	if card:
		s *= card_growth(x)
	elif born > 0.0:
		s *= clump_growth(x)
	return s


## The share of a tree's leaf cards left at x (their ranks spread so: most go early).
static func card_share(x: float) -> float:
	return 1.0 - pow(clampf((x - X_C0) / (X_C1 - X_C0), 0.0, 1.0), 1.0 / P_C)


## The leaves left grow as the others go (their crown's coverage held - area x
## share - up to CARD_GROW): at x.
static func card_growth(x: float) -> float:
	return minf(1.0 / sqrt(maxf(card_share(x), 0.0001)), CARD_GROW)


## The crown's clumps swell as the small ones go.
static func clump_growth(x: float) -> float:
	return 1.0 + 0.45 * smoothstep(X_M0, X_M1, x)


## One plant's ranked parts and its levels (organic()).
class _Tree:
	extends RefCounted
	var arr: Array
	var el: PackedInt32Array
	var els: Array
	var gone := PackedFloat32Array()   # per part
	var born := PackedFloat32Array()
	var anchor := PackedVector3Array()
	var bark := PackedFloat32Array()   # (each vertex's place on its limb - CosmosFlora.M's bark_uv: CUSTOM1)
	var verts := 0
	var ent := PackedInt32Array()   # (each vertex's entity - CosmosFlora.M's: empty, not tracked)
	var lp := {}                    # (the chain's properties: none - as the game makes it)
	var pp := {}                    # (the plant's: its far clumps')
	var keep := PackedInt32Array()  # (_compact's last: the vertices it kept)

	func _init(a: Array, e: PackedInt32Array, parts: Array, seed: int, en := PackedInt32Array(), lprops := {}, plant := {}, limb := PackedFloat32Array()) -> void:
		arr = a.duplicate(true)   # (its own: the species' near mesh as it was)
		verts = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		bark = limb.duplicate()
		bark.resize(verts * 4)
		lp = lprops
		pp = plant
		ent = en.duplicate() if en.size() == verts else PackedInt32Array()
		el = e.duplicate() if e.size() == verts else PackedInt32Array()
		if el.is_empty():
			el.resize(verts)
			el.fill(-1)
		els = parts.duplicate()
		_rank(seed)
		_clumps()
		_custom()

	## Property `key` of the chain's (its default `d`: not set).
	func k(key: String, d: float) -> float:
		return float(lp.get(key, d))

	## When each part goes (and the clumps come): twigs ranked at random, each one's
	## cards just before it; limbs by size; clumps by size.
	func _rank(seed: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		gone.resize(els.size())
		born.resize(els.size())
		anchor.resize(els.size())
		var twig_x := {}
		var twigs: Array = []
		for i in els.size():
			var e: Dictionary = els[i]
			anchor[i] = e["at"]
			born[i] = 0.0
			gone[i] = 999.0
			if e["kind"] == "twig":
				twigs.append(i)
		var order: Array = []
		var tw_rng := RandomNumberGenerator.new()
		tw_rng.seed = seed + int(k("twig_variant", 0.0))
		var tw_order := int(k("twig_order", 0.0))
		for i in twigs.size():
			var key := rng.randf()
			if int(k("twig_variant", 0.0)) != 0:
				key = tw_rng.randf()
			if tw_order > 0:
				var e: Dictionary = els[twigs[i]]
				var at: Vector3 = e["at"]
				var cl := int(e.get("clump", -1))
				key = at.y if tw_order == 1 else -Vector2(at.x, at.z).length() if tw_order == 2 else ((els[cl]["r"] as Vector3).length() if cl >= 0 else 0.0)
			order.append([key, twigs[i]])
		order.sort()
		var c0 := FloraLods.X_C0 * k("twigs_first", 1.0)
		var c1 := FloraLods.X_C1 * k("twigs_last", 1.0)
		var wc := FloraLods.W_C * k("card_window", 1.0)
		var pc := k("twig_ranks", FloraLods.P_C)
		var lead := 0.6 * k("card_lead", 1.0)
		var kept := int(k("twigs_kept", 0.0))
		for i in order.size():
			twig_x[order[i][1]] = lerpf(c0 + wc, c1, pow((i + 0.5) / order.size(), pc)) if i < order.size() - kept else 999.0
		var loose: Array = []   # (cards on no twig: a spire's sprays)
		for i in els.size():
			var e: Dictionary = els[i]
			match str(e["kind"]):
				"twig":
					gone[i] = minf(float(twig_x[i]) + 0.3 * k("twig_linger", 1.0), 999.0)
				"card":
					var tw: int = e.get("twig", -1)
					if tw >= 0 and twig_x.has(tw):
						gone[i] = float(twig_x[tw]) - rng.randf() * lead
					else:
						loose.append(i)
				"branch":
					var small := int(e.get("depth", 1)) <= 0
					var lo_x := FloraLods.X_B0 * k("small_limbs_gone", 1.0)
					var hi_x := FloraLods.X_B1 * k("big_limbs_gone", 1.0)
					match int(k("limb_order", 0.0)):
						1:
							lo_x = hi_x
						2:
							var t := lo_x
							lo_x = hi_x
							hi_x = t
						3:
							lo_x = 999.0
							hi_x = 999.0
					gone[i] = lo_x if small else hi_x
					if gone[i] < 999.0:
						gone[i] = maxf(gone[i] + k("limb_linger", 0.0), 0.0)
					var spread := k("small_limbs_spread" if small else "big_limbs_spread", 0.0)
					if spread > 0.0 and gone[i] < 999.0:
						gone[i] += spread * float(hash(i) % 1000) / 1000.0
		var lk := int(k("limbs_kept", 0.0))
		if lk > 0:   # (the longest limbs kept)
			var limbs: Array = []
			for i in els.size():
				if str(els[i]["kind"]) == "branch":
					limbs.append([-float(els[i].get("len", 0.0)), i])
			limbs.sort()
			for j in mini(lk, limbs.size()):
				gone[limbs[j][1]] = 999.0
		var lo: Array = []
		for i in loose:
			lo.append([rng.randf(), i])
		lo.sort()
		for j in lo.size():
			gone[lo[j][1]] = lerpf(c0 + wc, c1, pow((j + 0.5) / lo.size(), pc))

	## The far crown: a lumpy clump where each near clump is (its leaves' cloud),
	## grown from its centre - the biggest first - then gone, the smallest first,
	## LOBES left swelling.
	func _clumps() -> void:
		var cl: Array = []
		for i in els.size():
			if els[i]["kind"] == "clump":
				var r: Vector3 = els[i]["r"]
				var order := int(k("clump_order", 0.0))
				var key := -(r.x * r.y * r.z)
				if order == 1:
					key = -key
				elif order == 2:
					key = -(els[i]["at"] as Vector3).y
				elif order == 3:
					key = float(hash(i) % 1000)
				cl.append([key, i])
		if cl.is_empty():
			return
		cl.sort()
		var n := cl.size()
		var m := CosmosFlora.M.new()
		m.lod = 2
		m.far = int(k("far_clump_detail", 0.0)) == 0
		m.p = pp
		m.track = not ent.is_empty()
		var g0 := FloraLods.X_G0 * k("clumps_from", 1.0)
		var g1 := FloraLods.X_G1 * k("clumps_to", 1.0)
		var wg := FloraLods.W_G * k("clump_window", 1.0)
		var m0 := FloraLods.X_M0 * k("shrink_from", 1.0)
		var m1 := FloraLods.X_M1 * k("shrink_to", 1.0)
		var wm := FloraLods.W_M * k("shrink_window", 1.0)
		var lobes := int(k("lobes", float(FloraLods.LOBES)))
		var fs := k("far_clump_size", 1.0)
		var ff := k("far_clump_flat", 1.0)
		var fsh := k("far_clump_shade", 0.0)
		var fl := k("far_clump_lift", 0.0)
		for j in n:
			var i: int = cl[j][1]
			var e: Dictionary = els[i]
			born[i] = lerpf(g0, g1 - wg, float(j) / maxf(n - 1, 1))
			gone[i] = 999.0 if j < lobes else lerpf(m1, m0 + wm, float(j - lobes) / maxf(n - lobes - 1, 1))
			m.cur = i
			m.mass = float(e.get("mass", 1.0))   # (needles on a pine's)
			m.cur_ent = int(e.get("ent", -1))
			var r: Vector3 = e["r"]
			var at: Vector3 = e["at"]
			var col: Color = e["col"]
			if fs != 1.0 or ff != 1.0:
				r = r * Vector3(fs, fs * ff, fs)
			if fl != 0.0:
				at.y += fl * r.y
			if fsh != 0.0:
				col = col.lightened(fsh) if fsh > 0.0 else col.darkened(-fsh)
			CosmosFlora._clump(m, int(e["seed"]), at, r, col, e["cc"], e["cr"], 0, float(e["fleck"]), e["fleck_col"])
		_append(m)

	func _append(m) -> void:
		var base := verts
		var keys := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]
		var src := m.arrays() as Array
		for kk in keys:
			var a = arr[kk]
			a.append_array(src[kk])
			arr[kk] = a
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in (src[Mesh.ARRAY_INDEX] as PackedInt32Array):
			ix.append(base + i)
		arr[Mesh.ARRAY_INDEX] = ix
		el.append_array(m.el)
		if not ent.is_empty():
			ent.append_array(m.ent)
		verts = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()

	func _custom() -> void:
		var cu := PackedFloat32Array()
		cu.resize(verts * 4)
		for v in verts:
			var p: int = el[v]
			if p < 0:
				continue   # (the body: w 0 - stays)
			var a := anchor[p]
			cu[v * 4] = a.x
			cu[v * 4 + 1] = a.y
			cu[v * 4 + 2] = a.z
			cu[v * 4 + 3] = FloraLods.part_code(born[p], gone[p])
		arr[Mesh.ARRAY_CUSTOM0] = cu
		bark.resize(verts * 4)   # (the far clumps' after it: none)
		arr[Mesh.ARRAY_CUSTOM1] = bark

	## Level k: the parts alive somewhere in [LOD_K[k], LOD_K[k + 1]) and the body at
	## its BODY share (LodKit's simplifier) - compacted to the vertices it uses.
	func levels() -> Array:
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var body := PackedInt32Array()
		var limbs := PackedInt32Array()
		var tris_of := {}   # part -> its triangles' indices
		for t in range(0, ix.size(), 3):
			var p: int = el[ix[t]]
			if p < 0:
				body.append_array([ix[t], ix[t + 1], ix[t + 2]])
			elif str(els[p]["kind"]) == "branch":
				limbs.append_array([ix[t], ix[t + 1], ix[t + 2]])
			else:
				var l: PackedInt32Array = tris_of.get(p, PackedInt32Array())
				l.append_array([ix[t], ix[t + 1], ix[t + 2]])
				tris_of[p] = l
		var bodies := _bodies(body, FloraLods.BODY)
		var limbs_at := _bodies(limbs, FloraLods.LIMBS)   # (each its own surface: simplified all at once, every triangle still one limb's)
		var kept := _by_limb(limbs)   # limb -> its triangles' indices at the level before
		var whole := {}               # limb -> its bark's area
		for p in kept:
			whole[p] = _area(kept[p])
		var out: Array = []
		var last_key := ""
		var lk: Array = FloraLods.LOD_K
		if not lp.is_empty():
			lk = lk.duplicate()
			for j in range(1, lk.size()):
				lk[j] = float(lk[j]) * k("levels_scale", 1.0) * k("level_%d" % j, 1.0)
		for j in FloraLods.LOW + 1:
			var a: float = lk[j]
			var b: float = lk[j + 1]
			var li := PackedInt32Array(bodies[j])
			for p in tris_of:
				if gone[p] > a and born[p] < b:
					li.append_array(tris_of[p])
			var by := _by_limb(limbs_at[j])
			for p in kept:   # (a slender limb simplified to a sliver, or to nothing: as the level before has it - never a crown on no wood)
				var l: PackedInt32Array = by.get(p, PackedInt32Array())
				if l.size() < (kept[p] as PackedInt32Array).size() and _area(l) > whole[p] * FloraLods.LIMB_GIRTH:
					kept[p] = l
				if gone[p] > a and born[p] < b:
					li.append_array(kept[p])
			var key := str(li.size()) + ":" + str(hash(li))
			if key == last_key:   # (the same as the level before: that one covers this band too)
				out[out.size() - 1][2] = j
				continue
			last_key = key
			out.append([li, j, j])
		for o: Array in out:
			o[0] = FloraLods._band(_compact(o[0]), o[1], o[2])
			if not ent.is_empty():   # (its vertices' entities: Morpheas's parts)
				var oe := PackedInt32Array()
				oe.resize(keep.size())
				for v in keep.size():
					oe[v] = ent[keep[v]]
				o.append(oe)
		return out

	## The limbs' triangles: limb -> its indices.
	func _by_limb(ix: PackedInt32Array) -> Dictionary:
		var out := {}
		for t in range(0, ix.size(), 3):
			var l: PackedInt32Array = out.get(el[ix[t]], PackedInt32Array())
			l.append_array([ix[t], ix[t + 1], ix[t + 2]])
			out[el[ix[t]]] = l
		return out

	## The area of the triangles `ix`.
	func _area(ix: PackedInt32Array) -> float:
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var sum := 0.0
		for t in range(0, ix.size(), 3):
			sum += (vs[ix[t + 1]] - vs[ix[t]]).cross(vs[ix[t + 2]] - vs[ix[t]]).length() * 0.5
		return sum

	## `body` (the trunk, the limbs) at each level's share: [indices per level].
	func _bodies(body: PackedInt32Array, share: Array) -> Array:
		var out: Array = []
		var n := body.size() / 3
		if n < int(k("body_least", 200.0)):
			for j in FloraLods.LOW + 1:
				out.append(body)
			return out
		var ba := arr.duplicate()
		ba[Mesh.ARRAY_INDEX] = body
		var tg := LodKit._Targeted.new(ba, false)
		var lv := tg.levels(n, 24)
		for j in FloraLods.LOW + 1:
			var want := n * float(share[j])
			if want >= n * 0.98 or lv.is_empty():
				out.append(body)
				continue
			var bi := 0
			for i in lv.size():
				if absf(log(float(lv[i][0]) / want)) < absf(log(float(lv[bi][0]) / want)):
					bi = i
			out.append(tg.indices(lv[bi][1]))
		return out

	## The arrays with only the vertices `li` uses (re-indexed).
	func _compact(li: PackedInt32Array) -> Array:
		var nat := PlanetShape.NATIVE.make(&"AtrPictures") if FloraLods.fast_pics else null
		if nat != null:
			var g: Array = nat.compact(arr, bark, li)
			keep = g[0]
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = g[1]
			a[Mesh.ARRAY_NORMAL] = g[2]
			a[Mesh.ARRAY_COLOR] = g[3]
			a[Mesh.ARRAY_TEX_UV] = g[4]
			a[Mesh.ARRAY_TEX_UV2] = g[5]
			a[Mesh.ARRAY_CUSTOM0] = g[6]
			a[Mesh.ARRAY_CUSTOM1] = g[7]
			a[Mesh.ARRAY_INDEX] = g[8]
			return a
		var remap := PackedInt32Array()
		remap.resize(verts)
		remap.fill(-1)
		keep = PackedInt32Array()
		var ni := PackedInt32Array()
		ni.resize(li.size())
		for i in li.size():
			var v := li[i]
			if remap[v] < 0:
				remap[v] = keep.size()
				keep.append(v)
			ni[i] = remap[v]
		var o := []
		o.resize(Mesh.ARRAY_MAX)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var u1: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var u2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
		var cu: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		var ov := PackedVector3Array(); ov.resize(keep.size())
		var on := PackedVector3Array(); on.resize(keep.size())
		var oc := PackedColorArray(); oc.resize(keep.size())
		var o1 := PackedVector2Array(); o1.resize(keep.size())
		var o2 := PackedVector2Array(); o2.resize(keep.size())
		var ou := PackedFloat32Array(); ou.resize(keep.size() * 4)
		var ob := PackedFloat32Array(); ob.resize(keep.size() * 4)
		for j in keep.size():
			var v := keep[j]
			ov[j] = vs[v]; on[j] = ns[v]; oc[j] = cs[v]; o1[j] = u1[v]; o2[j] = u2[v]
			for q in 4:
				ou[j * 4 + q] = cu[v * 4 + q]
				ob[j * 4 + q] = bark[v * 4 + q]
		o[Mesh.ARRAY_VERTEX] = ov
		o[Mesh.ARRAY_NORMAL] = on
		o[Mesh.ARRAY_COLOR] = oc
		o[Mesh.ARRAY_TEX_UV] = o1
		o[Mesh.ARRAY_TEX_UV2] = o2
		o[Mesh.ARRAY_CUSTOM0] = ou
		o[Mesh.ARRAY_CUSTOM1] = ob
		o[Mesh.ARRAY_INDEX] = ni
		return o


## The arrays again, COLOR.a saying the levels it draws: (lo x 16 + hi) / 255.
static func _band(arr: Array, lo: int, hi: int) -> Array:
	var o := arr.duplicate()
	var c: PackedColorArray = (arr[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	var a := (lo * 16 + hi) / 255.0
	for i in c.size():
		c[i].a = a
	o[Mesh.ARRAY_COLOR] = c
	return o


## The format flags the level meshes need (add_surface_from_arrays): CUSTOM0 the parts', CUSTOM1 where on its limb.
const FMT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)


## Its spread (radius) and height.
static func _bounds(arr: Array) -> Vector2:
	var r := 0.1
	var h := 0.1
	for p: Vector3 in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		r = maxf(r, Vector2(p.x, p.z).length())
		h = maxf(h, p.y)
	return Vector2(r, h)


## The low mesh: the far mesh's leaves clustered (a few ellipsoids, each its
## leaves' colour, shaded as one crown) on a five-sided trunk. Plants without
## leaves: all of it clustered.
static func _low(far: Array) -> Array:
	var vs: PackedVector3Array = far[Mesh.ARRAY_VERTEX]
	var cs: PackedColorArray = far[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = far[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = far[Mesh.ARRAY_TEX_UV2]
	var leaf := PackedInt32Array()
	var wood := PackedInt32Array()
	for i in vs.size():
		if uv2[i].x > 0.5:
			leaf.append(i)
		else:
			wood.append(i)
	var leafy := leaf.size() >= 12
	if not leafy:
		leaf = PackedInt32Array(range(vs.size()))
		wood = PackedInt32Array()
	var m := CosmosFlora.M.new()
	# (its sway: as the far mesh's - UV.y over height)
	var sy := 0.0
	var hy := 0.0
	for i in vs.size():
		sy += uv[i].y
		hy += maxf(vs[i].y, 0.0)
	m.sway = sy / hy if hy > 0.01 else 0.0
	var k := clampi(leaf.size() / 25, 3, 6)
	var km := _kmeans(vs, leaf, k)
	var cl := _clusters(vs, cs, uv, leaf, km[1], km[0])
	var crown := Vector3.ZERO
	for i in leaf:
		crown += vs[i]
	crown /= maxf(leaf.size(), 1)
	var bottom := INF
	m.leaf = 1.0 if leafy else 0.0
	var ico: Array = (load("res://scripts/world/life/flora_ec.gd") as GDScript).call("ball", 0)   # (a quad ball)
	for c: Array in cl:
		var cen: Vector3 = c[0]
		var r: Vector3 = c[1]
		var col: Color = c[2]
		m.glow = c[3]
		bottom = minf(bottom, cen.y - r.y * 0.8)
		var base := m.v.size()
		for e: Vector3 in ico[0]:
			var p := cen + e * r
			var n := (e / r).normalized()
			if leafy:
				n = (n + (p - crown).normalized() * 0.7).normalized()
			m.add(p, n, col * (0.74 + 0.34 * (n.y * 0.5 + 0.5)))
		for f: Array in ico[1]:
			if f.size() == 4:
				m.quad(base + int(f[0]), base + int(f[1]), base + int(f[2]), base + int(f[3]))
			else:
				m.tri(base + int(f[0]), base + int(f[1]), base + int(f[2]))
	m.glow = 0.0
	if leafy and not wood.is_empty() and bottom > 0.3:
		# The trunk: from the ground to inside the crown, as thick as the far mesh's at its foot.
		var foot := 0.0
		var nf := 0
		var top := Vector2.ZERO
		var nt := 0
		var bark := Color(0, 0, 0)
		for i in wood:
			var p := vs[i]
			bark += cs[i]
			if p.y < minf(0.8, bottom * 0.3):
				foot += Vector2(p.x, p.z).length()
				nf += 1
			elif absf(p.y - bottom) < 0.8:
				top += Vector2(p.x, p.z)
				nt += 1
		bark /= wood.size()
		var r0 := clampf(foot / maxf(nf, 1) * 0.9, 0.06, 1.2)
		var tc := top / maxf(nt, 1)
		var y1 := bottom + 0.6
		m.leaf = 0.0
		var base := m.v.size()
		for ring in 2:
			for s in 5:
				var a := TAU * s / 5.0
				var dir := Vector3(cos(a), 0.0, sin(a))
				var p := dir * (r0 if ring == 0 else r0 * 0.55) + (Vector3(tc.x, y1, tc.y) if ring == 1 else Vector3.ZERO)
				m.add(p, dir, bark)
		for s in 5:
			var s1 := (s + 1) % 5
			m.quad(base + s, base + s1, base + 5 + s1, base + 5 + s)
	return m.arrays()


## Points `ids` of `vs` in `k` clusters (k-means from the farthest points - the
## same every time): [centres, each point's cluster]. _clusters: [centre, radii, colour, glow] each.
static func _kmeans(vs: PackedVector3Array, ids: PackedInt32Array, k: int) -> Array:
	var cents: Array = []
	var top := ids[0]
	for i in ids:
		if vs[i].y > vs[top].y:
			top = i
	cents.append(vs[top])
	while cents.size() < k:
		var best := ids[0]
		var bd := -1.0
		for i in ids:
			var dd := INF
			for c: Vector3 in cents:
				dd = minf(dd, vs[i].distance_squared_to(c))
			if dd > bd:
				bd = dd
				best = i
		cents.append(vs[best])
	var own := PackedInt32Array()
	own.resize(vs.size())
	for it in 6:
		var sum: Array = []
		var cnt := PackedInt32Array()
		cnt.resize(k)
		for c in k:
			sum.append(Vector3.ZERO)
		for i in ids:
			var bi := 0
			var bd := INF
			for c in k:
				var dd := vs[i].distance_squared_to(cents[c])
				if dd < bd:
					bd = dd
					bi = c
			own[i] = bi
			sum[bi] += vs[i]
			cnt[bi] += 1
		for c in k:
			if cnt[c] > 0:
				cents[c] = sum[c] / cnt[c]
	return [cents, own]


static func _clusters(vs: PackedVector3Array, cs: PackedColorArray, uv: PackedVector2Array, ids: PackedInt32Array, own: PackedInt32Array, cents: Array) -> Array:
	var out: Array = []
	for c in cents.size():
		var sq := Vector3.ZERO
		var col := Color(0, 0, 0, 0)
		var glow := 0.0
		var n := 0
		for i in ids:
			if own[i] != c:
				continue
			var d: Vector3 = vs[i] - cents[c]
			sq += d * d
			col += cs[i]
			glow += uv[i].x
			n += 1
		if n < 3:
			continue
		var r := Vector3(sqrt(sq.x / n), sqrt(sq.y / n), sqrt(sq.z / n)) * LOW_SPRAY
		col /= n
		col.a = 1.0
		out.append([cents[c], r.max(Vector3.ONE * 0.08), col, glow / n])
	return out


# --- The impostors ---------------------------------------------------------------

## (Worker) Every stand as it is when its impostor takes over drawn into two
## atlases: from VIEWS directions around it and from above (CELL px each) - its
## colours and coverage ("image"; the colours bled past the edges for the
## mipmaps) and its normals ("normals": model space, as 0.5 + n / 2 - the
## impostor lit as the tree is; alpha 1 the crown's clumps - their grain - 0.5 the rest): {"image", "normals": Image (mipmapped), "grid":
## Vector2(cols, rows)}; each stand's sp["imp"] = Vector4(atlas index, width,
## height, the top card's height / height). `stop` [true]: given up ({}).
static func bake(flora: Array, stop: Array = []) -> Dictionary:
	var stands: Array = []
	for sp: Dictionary in flora:
		if is_stand(sp):
			stands.append(sp)
	var w := COLS * CELL   # (a stand's views a row of the atlas: COLS = VIEWS + 1)
	var rows := maxi(stands.size(), 1)
	var data := PackedByteArray()   # (each stand's row - colours, normals - one after the other)
	var ndata := PackedByteArray()
	for i in stands.size():
		var st := _stand_row(stands[i], i, stop)
		if not stop.is_empty() and stop[0]:
			return {}   # (its world gone meanwhile)
		data.append_array(st[0])
		ndata.append_array(st[1])
	if stands.is_empty():
		data.resize(w * CELL * 4)
		ndata.resize(w * CELL * 4)
	var img := Image.create_from_data(w, rows * CELL, false, Image.FORMAT_RGBA8, data)
	img.fix_alpha_edges()   # (the colours bled past the edges: no dark fringe in the mipmaps)
	img.generate_mipmaps()
	var nimg := Image.create_from_data(w, rows * CELL, false, Image.FORMAT_RGBA8, ndata)
	nimg.fix_alpha_edges()
	nimg.generate_mipmaps()
	return {"image": img, "normals": nimg, "grid": Vector2(COLS, rows)}


## (Worker) Stand `i`'s row of the atlases: its VIEWS + 1 views - [colours, normals]
## (PackedByteArray each) - and its sp["imp"].
static func _stand_row(sp: Dictionary, i: int, stop: Array) -> Array:
	var w := COLS * CELL
	var data := PackedByteArray()
	data.resize(w * CELL * 4)
	var ndata := PackedByteArray()
	ndata.resize(w * CELL * 4)
	if not stop.is_empty() and stop[0]:
		return [data, ndata]
	var far: Array = posed(sp["lods"][sp["lods"].size() - 1][0], float(LOD_K[IMP])) if sp.has("parts0") else sp["far"]   # (a leafy tree as it is when the impostor takes over: the swap shows nothing new)
	var b := _bounds(far)
	var r := b.x * 1.08   # (a margin round it: its neighbours' views never sampled)
	var h := b.y * 1.03
	var vs: PackedVector3Array = far[Mesh.ARRAY_VERTEX]
	var uv2: PackedVector2Array = far[Mesh.ARRAY_TEX_UV2]
	var ly := 0.0
	var nl := 0
	for j in vs.size():
		if uv2[j].x > 0.5:
			ly += vs[j].y
			nl += 1
	var topk := clampf((ly / nl) / h if nl > 0 else 0.6, 0.2, 0.9)
	sp["imp"] = Vector4(i, r * 2.0, h, topk)
	var nat := PlanetShape.NATIVE.make(&"AtrPictures") if fast_pics else null
	if nat != null:   # (native/src/town.cpp's row: _raster, every view - a formula changed in both, tests/test_native_ways.gd)
		return nat.row([far, r, h, VIEWS, CELL, COLS, LEAF_SHADE, stop])
	for view in VIEWS + 1:
		_raster(far, view, r, h, data, ndata, w, view * CELL, 0, stop)
	return [data, ndata]


## One view of a mesh into the atlases at (ox, oy): view < VIEWS from around it
## (seen from (sin a, 0, cos a), a = view x TAU / VIEWS: across (cos a, 0, -sin a),
## y up), VIEWS from above (x, z) - each pixel its triangle's colour (the crown's
## clumps at their mean shade in the shader) and its normal there (facing the
## view, as the shader turns a leaf's: both sides lit); bark drawn wherever it
## touches a pixel (a far trunk is thinner than one). (bake() bleeds the colours
## past the edges after: Image.fix_alpha_edges.)
static func _raster(arr: Array, view: int, r: float, h: float, data: PackedByteArray, ndata: PackedByteArray, w: int, ox: int, oy: int, stop: Array = []) -> void:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var u2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var N := CELL
	var top := view >= VIEWS
	var ang := view * TAU / VIEWS
	var toward := Vector3.UP if top else Vector3(sin(ang), 0.0, cos(ang))
	var across := Vector3(cos(ang), 0.0, -sin(ang))
	var px := PackedVector3Array()   # (pixel x, pixel y, depth)
	px.resize(vs.size())
	for i in vs.size():
		var p := vs[i]
		if top:
			px[i] = Vector3((p.x + r) / (2.0 * r) * N, (p.z + r) / (2.0 * r) * N, p.y)
		else:
			px[i] = Vector3((p.dot(across) + r) / (2.0 * r) * N, (h - p.y) / h * N, p.dot(toward))
	var zb := PackedFloat32Array()
	zb.resize(N * N)
	zb.fill(-INF)
	for t in range(0, ix.size(), 3):
		if t % 1500 == 0 and not stop.is_empty() and stop[0]:
			return   # (its world gone: stop mid-way)
		var a := px[ix[t]]
		var b := px[ix[t + 1]]
		var c := px[ix[t + 2]]
		var area := (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
		if absf(area) < 1e-6:
			continue
		var leafy := u2[ix[t]].x > 0.5
		var clump := leafy and u2[ix[t]].x < 2.5 and u2[ix[t]].y <= 0.0
		var tc := (cs[ix[t]] + cs[ix[t + 1]] + cs[ix[t + 2]]) / 3.0 * (LEAF_SHADE if clump else 1.0)
		var cr := clampi(int(tc.r * 255.0), 0, 255)
		var cg := clampi(int(tc.g * 255.0), 0, 255)
		var cb := clampi(int(tc.b * 255.0), 0, 255)
		var na := ns[ix[t]]
		var nb := ns[ix[t + 1]]
		var nc := ns[ix[t + 2]]
		var span := maxf(maxf(a.distance_to(b), b.distance_to(c)), c.distance_to(a))
		var inv := 1.0 / area
		# (bark a pixel long or more drawn wherever it comes within half a pixel - a far trunk is
		# thinner than one; a shrunk part's crumbs and leaves: by the pixels' centres)
		var wide := not leafy and span >= 1.0
		var e0 := 0.5 * Vector2(c.x - b.x, c.y - b.y).length() * absf(inv) if wide else 0.0
		var e1 := 0.5 * Vector2(a.x - c.x, a.y - c.y).length() * absf(inv) if wide else 0.0
		var e2 := 0.5 * Vector2(b.x - a.x, b.y - a.y).length() * absf(inv) if wide else 0.0
		var x0 := maxi(int(floor(minf(a.x, minf(b.x, c.x)) - 0.5)), 0)
		var x1 := mini(int(ceil(maxf(a.x, maxf(b.x, c.x)) + 0.5)), N - 1)
		var y0 := maxi(int(floor(minf(a.y, minf(b.y, c.y)) - 0.5)), 0)
		var y1 := mini(int(ceil(maxf(a.y, maxf(b.y, c.y)) + 0.5)), N - 1)
		var d0 := (b.y - c.y) * inv   # (the edge functions' steps along a row)
		var d1 := (c.y - a.y) * inv
		for y in range(y0, y1 + 1):
			var fy := y + 0.5
			var fx0 := x0 + 0.5
			var r0 := ((b.x - fx0) * (c.y - fy) - (b.y - fy) * (c.x - fx0)) * inv
			var r1 := ((c.x - fx0) * (a.y - fy) - (c.y - fy) * (a.x - fx0)) * inv
			for x in range(x0, x1 + 1):
				var w0 := r0
				var w1 := r1
				r0 += d0
				r1 += d1
				var w2 := 1.0 - w0 - w1
				if w0 < -e0 or w1 < -e1 or w2 < -e2:
					continue
				if wide:
					w0 = maxf(w0, 0.0)
					w1 = maxf(w1, 0.0)
					w2 = maxf(w2, 0.0)
					var ws := w0 + w1 + w2
					w0 /= ws
					w1 /= ws
					w2 /= ws
				var z := a.z * w0 + b.z * w1 + c.z * w2
				var q := y * N + x
				if z > zb[q]:   # (nearest so far: into the atlases)
					zb[q] = z
					var o := ((oy + y) * w + ox + x) * 4
					data[o] = cr
					data[o + 1] = cg
					data[o + 2] = cb
					data[o + 3] = 255
					var n := (na * w0 + nb * w1 + nc * w2).normalized()
					if n.dot(toward) < 0.0:
						n = -n   # (the side facing the view: leaves lit both sides)
					ndata[o] = clampi(int((n.x * 0.5 + 0.5) * 255.0), 0, 255)
					ndata[o + 1] = clampi(int((n.y * 0.5 + 0.5) * 255.0), 0, 255)
					ndata[o + 2] = clampi(int((n.z * 0.5 + 0.5) * 255.0), 0, 255)
					ndata[o + 3] = 255 if clump else 128


## The impostor: one upright card - the shader turns it to the view and shows
## the baked views nearest the view's direction, blended - and one across the
## top at the crown's height (the shader sets it), seen from above (each fades
## by how high the view is) - a unit plant (1 wide, 1 tall: its transform sizes
## it). UV2.x 7 + u, UV2.y -(20 + v) the side card, -(22 + v) the top.
static func impostor_arrays() -> Array:
	return _impostor_ec()


## The impostor as an ECurve cage (fx_ec): the two cards one object, each face's corners the old
## vertices' normal, colour and UV2.
static func _impostor_ec() -> Array:
	var r: RefCounted = (load("res://scripts/world/fx/fx_ec.gd") as GDScript).get_script_constant_map()["Rec"].new("impostor", "fx.glow", 0)
	var col := Color(1, 1, 1, (IMP * 16 + IMP) / 255.0)
	for card in 2:
		var ix := []
		var u2 := []
		for q in 4:
			var u := float(q == 1 or q == 2)
			var t := float(q >= 2)
			ix.append(r.call("point", Vector3(u - 0.5, t, 0.0) if card == 0 else Vector3(u - 0.5, 0.6, t - 0.5)))
			u2.append(Vector2(7.0 + u * 0.999, -((20.0 if card == 0 else 22.0) + t * 0.999)))
		var n := Vector3.BACK if card == 0 else Vector3.UP
		var z := Vector2.ZERO
		r.call("quad_front", ix, -n, [z, z, z, z], [n, n, n, n], u2, [col, col, col, col])
	var a: Array = r.call("arrays", ["own_normal", "uv", "uv2", "color"])
	return a


static func impostor_mesh() -> ArrayMesh:
	var fx: GDScript = load("res://scripts/world/fx/fx_ec.gd")
	return fx.call("shared", "impostor", func() -> ArrayMesh:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, impostor_arrays())
		return m)


# --- Their places on the patches --------------------------------------------------

## (Worker) The plants a patch owns: those whose reach falls in [lo, hi) m - k ->
## PackedFloat32Array of REC-float records. Each species its own seed (the
## patch's and its own), candidates spread over the whole patch as many as its
## density x the share of plants in that band, each kept by the woods' and its
## territories' chance and how well it grows there (CosmosFlora.cluster, site).
static func own(flora: Array, shape: PlanetShape, radius: float, seed: int, n: Vector3, u: Vector3, v: Vector3,
		a0: float, b0: float, span: float, lo: float, hi: float, hs := PackedFloat32Array(), patch := 0, exact := true) -> Dictionary:
	var out := {}
	var G := patch + 3
	var gstep := span / maxf(patch, 1)
	var cell_m := gstep * radius   # (about: a grid cell's side, m)
	var area := pow(span * radius * 0.9, 2.0) / 100.0
	var step := 1.2 / radius
	var rng := RandomNumberGenerator.new()
	var nat := native(shape)
	for k in flora.size():
		var sp: Dictionary = flora[k]
		if not is_stand(sp):
			continue
		var cap: float = sp.get("reach", TREE_REACH)
		var top := minf(hi, cap)
		if lo >= top:
			continue
		var f_lo := share(lo)
		var f_hi := share(top)
		if f_lo - f_hi <= 1e-6:
			continue
		var many := float(sp["density"]) * area * (f_lo - f_hi)
		if nat != null:
			var got := _own_native(nat, sp, shape, radius, hash([seed, k, 77]), n, u, v, a0, b0, span, lo, top, f_lo, f_hi, many, hs, patch, exact, gstep, cell_m, step)
			if not got.is_empty():
				out[k] = got
			continue
		rng.seed = hash([seed, k, 77])
		var cnt := int(many + rng.randf())
		var rec := PackedFloat32Array()
		var tilt: float = sp["tilt"]
		var small: float = float(sp["size"].x) * 0.65
		# (where it grows - its woods and territories, smooth noises - on a grid over the patch
		# when that's fewer lookups than its candidates: cells a quarter of the finer noise's scale)
		var cg := ceili(span * radius / (minf(340.0, float(sp["group"])) * 0.25))
		var grid := PackedFloat32Array()
		if cg <= 32 and (cg + 1) * (cg + 1) * 2 < cnt:
			grid.resize((cg + 1) * (cg + 1))
			for gj in cg + 1:
				for gi in cg + 1:
					grid[gj * (cg + 1) + gi] = CosmosFlora.cluster(sp, PlanetShape.face_dir(n, u, v, a0 + span * gi / cg, b0 + span * gj / cg), radius)
		for i in cnt:
			var a := a0 + rng.randf() * span
			var b := b0 + rng.randf() * span
			var pick := rng.randf()
			var reach_v := lerpf(f_hi, f_lo, rng.randf())
			var ch: float
			if not grid.is_empty():
				var gx := (a - a0) / span * cg
				var gy := (b - b0) / span * cg
				var ix := mini(int(gx), cg - 1)
				var iy := mini(int(gy), cg - 1)
				gx -= ix
				gy -= iy
				var q := iy * (cg + 1) + ix
				ch = lerpf(lerpf(grid[q], grid[q + 1], gx), lerpf(grid[q + cg + 1], grid[q + cg + 2], gx), gy)
				if pick > ch:
					continue   # (no direction worked out for the ones that don't grow)
			var d := PlanetShape.face_dir(n, u, v, a, b)
			if grid.is_empty():
				ch = CosmosFlora.cluster(sp, d, radius)
			if pick > ch:
				continue
			var h: float
			var slope: float
			if not exact and hs.size() == G * G:   # (a coarser patch: from its own heights - its triangles, as build() sets them: no noise to sample)
				var fx := clampf((a - a0) / gstep, 0.0, patch - 0.001)
				var fy := clampf((b - b0) / gstep, 0.0, patch - 0.001)
				var gx := int(fx)
				var gy := int(fy)
				fx -= gx
				fy -= gy
				var q := (gy + 1) * G + gx + 1
				var h00 := hs[q]
				var h10 := hs[q + 1]
				var h01 := hs[q + G]
				var h11 := hs[q + G + 1]
				var dx: float
				var dy: float
				if fx > fy:
					h = h00 + fx * (h10 - h00) + fy * (h11 - h10)
					dx = h10 - h00
					dy = h11 - h10
				else:
					h = h00 + fy * (h01 - h00) + fx * (h11 - h01)
					dx = h11 - h01
					dy = h01 - h00
				slope = sqrt(dx * dx + dy * dy) / maxf(cell_m, 0.01)
			else:
				h = shape.height(d)
				var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
				slope = absf(shape.height((d + t * step).normalized()) - h) / 1.2
			if pick > ch * CosmosFlora.site(sp, shape, h, slope):
				continue
			var sc := CosmosFlora.size_of(sp, rng)
			var reach := clampf(D0 / maxf(reach_v, 1e-4), lo, top)
			if sc < small:
				reach = minf(reach, 70.0)   # (the saplings: only near)
			rec.append_array([a, b, d.x, d.y, d.z, h, 0.06 * sc + slope * 0.4 * sc, sc, rng.randf() * TAU,
				rng.randf_range(-1, 1) * tilt, rng.randf_range(-1, 1) * tilt,
				rng.randf_range(0.88, 1.12), rng.randf_range(0.88, 1.15), rng.randf_range(0.88, 1.12), reach])
		if not rec.is_empty():
			out[k] = rec
	return out


## The native library's side of these (native/src/plants.cpp: own, inherit, build and the planet's near field, the same to
## the last bit: a formula changed here is changed there - tests/test_native_plants.gd), or null: `shape`'s ground isn't native.
static func native(shape: PlanetShape) -> RefCounted:
	if shape == null or shape._nat == null:
		return null
	return (load("res://scripts/core/native.gd") as GDScript).call("make", &"AtrPlants")


static func _own_native(nat: RefCounted, sp: Dictionary, shape: PlanetShape, radius: float, seed: int, n: Vector3, u: Vector3, v: Vector3,
		a0: float, b0: float, span: float, lo: float, top: float, f_lo: float, f_hi: float, many: float, hs: PackedFloat32Array,
		patch: int, exact: bool, gstep: float, cell_m: float, step: float) -> PackedFloat32Array:
	var off: Vector3 = sp["off"]
	var size: Vector2 = sp["size"]
	var c: Color = shape.look.get("land_mid", Color(0.4, 0.4, 0.3))
	return nat.own([shape._nat.handle(), sp["noise"], n, u, v,
		PackedFloat64Array([a0, b0, span, radius, lo, top, f_lo, f_hi, many, float(sp["tilt"]), size.x * 0.65, float(sp["group"]),
			float(sp["wood"]), float(sp["lone"]), off.x, off.y, off.z, maxf(shape.amp, 1.0), float(sp["min_h"]), float(sp["max_h"]),
			float(sp["max_slope"]), float(sp.get("green", 0.0)), clampf((c.g - maxf(c.r, c.b)) * 5.0, 0.0, 1.0), size.x, size.y,
			gstep, cell_m, step, 0.35 if sp["kind"] == "grass" else 0.08]),
		PackedInt32Array([ceili(span * radius / (minf(340.0, float(sp["group"])) * 0.25)), patch, 1 if exact else 0, shape.sea,
			1 if sp["kind"] == "crystal" else 0, 1 if bool(sp.get("shore", false)) else 0, 1 if bool(sp.get("lowland", false)) else 0]),
		hs, seed])


## The records of `all` on the square (a0, b0, span) - and `own` added.
static func inherit(all: Dictionary, a0: float, b0: float, span: float, mine: Dictionary, plain := false) -> Dictionary:
	var out := {}
	var nat: RefCounted = null if plain else (load("res://scripts/core/native.gd") as GDScript).call("make", &"AtrPlants")   # (plain: the tests')
	for k in all:
		if nat != null:
			var got: PackedFloat32Array = nat.inherit([all[k], a0, b0, span, PackedFloat32Array()])
			if not got.is_empty():
				out[k] = got
			continue
		var src: PackedFloat32Array = all[k]
		var rec := PackedFloat32Array()
		for i in range(0, src.size(), REC):
			var a := src[i]
			var b := src[i + 1]
			if a >= a0 and a < a0 + span and b >= b0 and b < b0 + span:
				rec.append_array(src.slice(i, i + REC))
		if not rec.is_empty():
			out[k] = rec
	for k in mine:
		out[k] = (out.get(k, PackedFloat32Array()) as PackedFloat32Array) + (mine[k] as PackedFloat32Array)
	return out


## (Worker) A patch's plants as MultiMesh buffers (`bare`: PlanetShape's ground built over, a snapshot) (TRANSFORM_3D + custom: size m,
## reach, atlas index + the top card's height, glow): {k: [buffer, count, sc min, sc max,
## reach max, AABB]}, "imp": the impostors' (all species, one buffer) - and the solid
## ones' trunks [point, radius, height] in `solids`. Set on the patch's own ground
## (`hs`: its grid, PATCH + 3 a side) unless `exact` (the finest: on the true ground).
static func build(flora: Array, shape: PlanetShape, radius: float, all: Dictionary, a0: float, b0: float, span: float,
		centre: Vector3, hs: PackedFloat32Array, patch: int, exact: bool, digs: PackedFloat64Array, solids: Array, bare: Array = []) -> Dictionary:
	var out := {}
	var imp := PackedFloat32Array()
	var imp_n := 0
	var imp_box := AABB()
	var imp_lo := INF
	var imp_hi := 0.0
	var imp_r := 0.0
	var G := patch + 3
	var step := span / patch
	var nat := native(shape)
	if nat != null and is_same(shape.radius, radius):
		var recs: Array = []
		var P := PackedFloat64Array()
		for k in all:
			var sp: Dictionary = flora[k]
			var iv: Vector4 = sp.get("imp", Vector4(-1, 1, 1, 0.6))
			recs.append(all[k])
			P.append_array(PackedFloat64Array([float(sp["h"]), iv.x, iv.y, iv.z, iv.w, float(sp["solid"]), float(sp["tall"]), float(sp["glow"])]))
		var o: Array = nat.build([shape._nat.handle(), recs, P, PackedFloat64Array([a0, b0, step, x_of(IMP - LOD_T * 0.5)]), centre, hs,
			PackedInt32Array([patch, 1 if exact else 0]), digs, bare])
		var at := 5
		for k in all:
			if not (o[at] as PackedFloat32Array).is_empty():
				out[k] = _bunch(o, at)
			at += 3
		if not (o[2] as PackedFloat32Array).is_empty():
			out["imp"] = _bunch(o, 2)
		if solids != null:
			var sz: PackedFloat64Array = o[1]
			for i in (o[0] as PackedVector3Array).size():
				solids.append([o[0][i], sz[i * 2], sz[i * 2 + 1]])
		return out
	for k in all:
		var sp: Dictionary = flora[k]
		var src: PackedFloat32Array = all[k]
		var ih: float = sp["h"]
		var iv: Vector4 = sp.get("imp", Vector4(-1, 1, 1, 0.6))
		var solid: float = sp["solid"]
		var tall: float = sp["tall"]
		var glow: float = sp["glow"]
		var buf := PackedFloat32Array()
		var cnt := 0
		var smin := INF
		var smax := 0.0
		var rmax := 0.0
		var box := AABB()
		for i in range(0, src.size(), REC):
			var d := Vector3(src[i + 2], src[i + 3], src[i + 4])
			if shape.cleared(d) or _bare(d, bare) or shape.dug_here(d, digs):
				continue
			var h := src[i + 5]
			if not exact and not hs.is_empty():
				var fx := clampf((src[i] - a0) / step, 0.0, patch - 0.001)
				var fy := clampf((src[i + 1] - b0) / step, 0.0, patch - 0.001)
				var gx := int(fx)
				var gy := int(fy)
				fx -= gx
				fy -= gy
				var q := (gy + 1) * G + gx + 1
				var h00 := hs[q]
				var h11 := hs[q + G + 1]
				if fx > fy:   # (the terrain's own triangles: CosmosPlanet._build)
					h = h00 + fx * (hs[q + 1] - h00) + fy * (h11 - hs[q + 1])
				else:
					h = h00 + fy * (hs[q + G] - h00) + fx * (h11 - hs[q + G])
			var sc := src[i + 7]
			var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
			var x := t.rotated(d, src[i + 8])
			var bs := Basis(x, d, x.cross(d)) * Basis.from_euler(Vector3(src[i + 9], 0.0, src[i + 10])) \
				* Basis.from_scale(Vector3(src[i + 11], src[i + 12], src[i + 13]) * sc)
			var at := d * (radius + h - src[i + 6])
			var o := at - centre
			var reach := src[i + 14]
			var size := ih * sc
			_put(buf, bs, o, Vector4(size, reach, maxf(iv.x, 0.0) + iv.w * 0.98, glow))
			cnt += 1
			smin = minf(smin, sc)
			smax = maxf(smax, sc)
			rmax = maxf(rmax, reach)
			var ext := Vector3.ONE * size * 1.2
			var pb := AABB(o - ext, ext * 2.0)
			box = pb if cnt == 1 else box.merge(pb)
			if iv.x >= 0.0 and reach > x_of(IMP - LOD_T * 0.5) * size:
				var ib := bs * Basis.from_scale(Vector3(iv.y, iv.z, iv.y))
				_put(imp, ib, o, Vector4(size, reach, iv.x + iv.w * 0.98, glow))
				imp_box = pb if imp_n == 0 else imp_box.merge(pb)
				imp_n += 1
				imp_lo = minf(imp_lo, size)
				imp_hi = maxf(imp_hi, size)
				imp_r = maxf(imp_r, reach)
			if solid > 0.0 and solids != null and exact:
				solids.append([at, solid * sc, tall * sc])
		if cnt > 0:
			out[k] = [buf, cnt, smin, smax, rmax, box]
	if imp_n > 0:
		out["imp"] = [imp, imp_n, imp_lo, imp_hi, imp_r, imp_box]   # (sizes in m, not scales)
	return out


## A native build's bunch at `i` as build() gives it.
static func _bunch(o: Array, i: int) -> Array:
	var s: PackedFloat64Array = o[i + 1]
	var b: PackedVector3Array = o[i + 2]
	return [o[i], int(s[0]), s[1], s[2], s[3], AABB(b[0], b[1])]


## Ground built over (PlanetShape.bare, from its list as the main thread had it -
## not read while it's being replaced).
static func _bare(d: Vector3, list: Array) -> bool:
	for b in list:
		if d.dot(b[0]) < b[1]:
			continue
		var dirs: PackedVector3Array = b[2]
		var coss: PackedFloat32Array = b[3]
		for i in dirs.size():
			if d.dot(dirs[i]) > coss[i]:
				return true
	return false


static func _put(b: PackedFloat32Array, bs: Basis, o: Vector3, c: Vector4) -> void:
	b.append_array([bs.x.x, bs.y.x, bs.z.x, o.x, bs.x.y, bs.y.y, bs.z.y, o.y, bs.x.z, bs.y.z, bs.z.z, o.z, c.x, c.y, c.z, c.w])


## The distance band (m) a level's meshes draw for plants of size `size` - with
## the crossfade either side: [from, to].
static func band_m(lo: int, hi: int, size_lo: float, size_hi: float) -> Vector2:
	var bx := band_x(lo, hi)
	var a: float = bx.x * size_lo
	var b: float = bx.y * size_hi
	return Vector2(a, b)
