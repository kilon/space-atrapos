extends TestCase
## The planets' plants (CosmosFlora): on the green worlds Greece's own - olive,
## cypress, pines, plane, oak, carob, fig, fir, palm, the maquis and phrygana,
## grasses and meadow flowers - several distinct tree designs a world, each with
## real branches and (up close) single leaves; a wide range of sizes; plants in
## groves, woods and meadows, each species near its own; deterministic and the
## same on a patch and on its finer patches.


func _shape(type: String) -> Array:
	for r in Cosmos.planet_records(Galaxy.HOME):
		if str(r.get("type", "")) == type:
			return [PlanetShape.of(r, false), int(r.get("seed", 1))]
	var r: Dictionary = Cosmos.planet_records(Galaxy.HOME)[0].duplicate()
	r["type"] = type
	return [PlanetShape.of(r, false), int(r.get("seed", 1))]


func _ocean() -> Array:
	var s := _shape("ocean")
	return [s[0], CosmosFlora.design(s[0], s[1], "ocean")]


static func _tris(arr: Array) -> int:
	return (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3


func test_greek_tree_designs() -> void:
	var o := _ocean()
	var fl: Array = o[1]
	var trees := {}
	for sp: Dictionary in fl:
		if sp["kind"] in ["tree", "spire"]:
			trees[sp["design"]] = sp
	check(trees.size() >= 6, "several tree designs on a green world (%s)" % ", ".join(trees.keys()))
	check(trees.has("olive") and trees.has("cypress"), "olive and cypress on every green world")
	var kinds := {}
	for sp: Dictionary in fl:
		kinds[sp["kind"]] = kinds.get(sp["kind"], 0) + 1
	check(int(kinds.get("grass", 0)) >= 3, "several kinds of grass (%d)" % int(kinds.get("grass", 0)))
	check(int(kinds.get("bush", 0)) >= 3, "maquis and phrygana shrubs (%d)" % int(kinds.get("bush", 0)))
	check(int(kinds.get("flower", 0)) >= 3, "meadow flowers (%d)" % int(kinds.get("flower", 0)))
	# Each tree its own design: different heights, widths, mesh sizes.
	var shapes := {}
	for d in trees:
		var sp: Dictionary = trees[d]
		var vs: PackedVector3Array = sp["arrays"][Mesh.ARRAY_VERTEX]
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for v in vs:
			lo = lo.min(v)
			hi = hi.max(v)
		var sz := hi - lo
		shapes[Vector2i(roundi(sz.y), roundi(maxf(sz.x, sz.z)))] = d
		if d != "snag" and d != "palm":
			check(sp.has("near"), "%s: a near mesh (its branches and leaves)" % d)
			if sp.has("near"):
				check(_tris(sp["near"]) > _tris(sp["far"]) * 2, "%s: the near mesh finer than the far one (%d / %d)" % [d, _tris(sp["near"]), _tris(sp["far"])])
		check(_tris(sp["far"]) <= _tris(sp["arrays"]), "%s: the far mesh no finer than the middle one" % d)
		check(_tris(sp["arrays"]) < 6000, "%s: its crown mesh small enough to scatter (%d triangles)" % [d, _tris(sp["arrays"])])
		var cy: bool = d == "cypress"
		if cy:
			check(sz.y > maxf(sz.x, sz.z) * 4.0, "the cypress a tall narrow column (%s)" % str(sz))
	check(shapes.size() >= 5, "the designs differ in height and spread (%d distinct)" % shapes.size())
	# Its leaves: cards the shader cuts (UV2.x 3..6), and the trees drawn with the leaf shader.
	var cards := 0
	for u: Vector2 in (trees["olive"]["near"][Mesh.ARRAY_TEX_UV2] as PackedVector2Array):
		if u.x > 2.5:
			cards += 1
	check(cards > 200, "the olive's leaves up close (%d card corners)" % cards)
	check(bool(trees["olive"].get("cards", false)), "trees drawn with the leaf shader")


func test_meshes_well_formed() -> void:
	var fl: Array = _ocean()[1]
	for sp: Dictionary in fl:
		for key in ["arrays", "far", "near"]:
			if not sp.has(key):
				continue
			var a: Array = sp[key]
			var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var bad := 0
			for i in ix:
				if i < 0 or i >= n:
					bad += 1
			check(ix.size() % 3 == 0 and bad == 0, "%s %s: indexed triangles in range" % [sp["design"], key])
			check_eq((a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).size(), n, "%s %s: UV2 on every vertex" % [sp["design"], key])
			check_eq((a[Mesh.ARRAY_COLOR] as PackedColorArray).size(), n, "%s %s: a colour on every vertex" % [sp["design"], key])


func test_alien_worlds_keep_their_flora() -> void:
	for type in ["volcanic", "ice", "rocky", "moon"]:
		var s := _shape(type)
		var fl := CosmosFlora.design(s[0], s[1], type)
		var designs := {}
		for sp: Dictionary in fl:
			designs[sp["design"]] = true
		check(not designs.has("olive") and not designs.has("cypress"), "%s: no Greek trees (%s)" % [type, ", ".join(designs.keys())])
		check(designs.has("crystaltree") or designs.has("glowtree") or designs.has("fungustree"), "%s: an alien tree (%s)" % [type, ", ".join(designs.keys())])
	var again := CosmosFlora.design(_shape("ice")[0], 303, "ice")
	check_eq(again.size(), CosmosFlora.design(_shape("ice")[0], 303, "ice").size(), "the same species every time")


func test_sizes_from_saplings_to_giants() -> void:
	var fl: Array = _ocean()[1]
	var sp: Dictionary = fl[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var xs: Array = []
	for i in 4000:
		xs.append(CosmosFlora.size_of(sp, rng))
	xs.sort()
	var s: Vector2 = sp["size"]
	var lo: float = xs[0]
	var hi: float = xs[xs.size() - 1]
	check(hi / lo > 3.0, "saplings to old giants (%.2f .. %.2f)" % [lo, hi])
	check(lo < s.x * 0.65, "some saplings (%.2f)" % lo)
	check(hi > s.y * 1.05, "some giants (%.2f)" % hi)
	var mid := 0
	for x: float in xs:
		if x > lerpf(s.x, s.y, 0.25) and x < lerpf(s.x, s.y, 0.75):
			mid += 1
	check(mid > xs.size() / 2, "most middling (%d of %d)" % [mid, xs.size()])


func test_groves_meadows_and_territories() -> void:
	var o := _ocean()
	var shape: PlanetShape = o[0]
	var fl: Array = o[1]
	var tree: Dictionary = {}
	var grass: Dictionary = {}
	for sp: Dictionary in fl:
		if sp["design"] == "aleppo_pine" or sp["design"] == "oak" or (tree.is_empty() and sp["design"] == "olive"):
			tree = sp
		if sp["design"] == "turf":
			grass = sp
	# Along a line across the land: the trees thick in places and nearly absent in others.
	var d0 := Vector3(0.3, 0.8, 0.5).normalized()
	var ax := d0.cross(Vector3.RIGHT).normalized()
	var tc: Array = []
	var gc: Array = []
	for i in 400:
		var d := d0.rotated(ax, i * 8.0 / shape.radius)   # (every 8 m)
		tc.append(CosmosFlora.cluster(tree, d, shape.radius))
		gc.append(CosmosFlora.cluster(grass, d, shape.radius))
	var thick := tc.filter(func(x): return x > 0.5).size()
	var thin := tc.filter(func(x): return x < 0.1).size()
	check(thick > 20 and thin > 20, "woods and open land along 3 km (%d thick, %d thin of 400)" % [thick, thin])
	# Grass thicker where the trees are thin (meadows and clearings).
	var g_open := 0.0
	var g_wood := 0.0
	var n_open := 0
	var n_wood := 0
	for i in tc.size():
		if tc[i] < 0.1:
			g_open += gc[i]
			n_open += 1
		elif tc[i] > 0.5:
			g_wood += gc[i]
			n_wood += 1
	if n_open > 0 and n_wood > 0:
		check(g_open / n_open > g_wood / n_wood, "more grass in the open than in the woods (%.2f / %.2f)" % [g_open / n_open, g_wood / n_wood])
	# The turf on the green lowlands, not up the hills; the golden grass the other way.
	var golden: Dictionary = fl.filter(func(sp): return sp["design"] == "golden")[0]
	var low := shape.amp * 0.3
	var high := shape.amp * 1.2
	check(CosmosFlora.site(grass, shape, low, 0.05) > CosmosFlora.site(grass, shape, high, 0.05), "turf on the green lowlands")
	check(CosmosFlora.site(golden, shape, high, 0.05) > CosmosFlora.site(golden, shape, low, 0.05), "golden dry grass on the hills")
	check(CosmosFlora.site(tree, shape, low, 0.9) == 0.0, "no trees on a sheer slope")
	var reeds: Dictionary = fl.filter(func(sp): return sp["design"] == "reeds")[0]
	check(CosmosFlora.site(reeds, shape, 2.0, 0.05) > 0.0 and CosmosFlora.site(reeds, shape, high, 0.05) == 0.0, "reeds only by the shore")


func test_scatter_deterministic_and_coarse_matches_fine() -> void:
	var o := _ocean()
	var shape: PlanetShape = o[0]
	var fl: Array = o[1]
	var ax := PlanetShape.face_axes(2)
	var span := 34.0 / shape.radius
	var total := 0
	var found := false
	for k in 40:   # (a stretch of land with plants)
		var a0 := -0.6 + k * 0.03
		var b0 := 0.1 + k * 0.017
		var fine := {}
		var solids: Array = []
		for q in 4:
			var cell := {}
			CosmosFlora.scatter(fl, shape, shape.radius, 1000 + q + k * 10, ax[0], ax[1], ax[2], a0 + span * (q % 2), b0 + span * (q / 2), span, Vector3.ZERO, false, PackedFloat64Array(), cell, solids)
			for s in cell:
				fine[s] = fine.get(s, []) + cell[s]
		var n := 0
		for s in fine:
			n += (fine[s] as Array).size()
		if n < 50:
			continue
		found = true
		total = n
		# Again: the same.
		var again := {}
		CosmosFlora.scatter(fl, shape, shape.radius, 1000 + k * 10, ax[0], ax[1], ax[2], a0, b0, span, Vector3.ZERO, false, PackedFloat64Array(), again, [])
		var first := {}
		CosmosFlora.scatter(fl, shape, shape.radius, 1000 + k * 10, ax[0], ax[1], ax[2], a0, b0, span, Vector3.ZERO, false, PackedFloat64Array(), first, [])
		check_eq(str(again), str(first), "the same plants every time")
		# Coarse: only the solid ones, each where its fine cell has it.
		var coarse := {}
		CosmosFlora.scatter(fl, shape, shape.radius, 1000 + k * 10, ax[0], ax[1], ax[2], a0, b0, span, Vector3.ZERO, true, PackedFloat64Array(), coarse, [])
		for s in coarse:
			check(float(fl[s]["solid"]) > 0.0, "coarse: only the big plants (%s)" % fl[s]["design"])
			for t: Transform3D in coarse[s]:
				check((first[s] as Array).any(func(f): return (f as Transform3D).origin.is_equal_approx(t.origin)), "%s: where the finer patch has it" % fl[s]["design"])
		# Each plant its own turn and lean: no two bases the same.
		var ups := {}
		for s in first:
			for t: Transform3D in first[s]:
				ups[t.basis.x.snapped(Vector3.ONE * 0.001)] = true
		check(ups.size() > 10, "plants turned each their own way")
		break
	check(found, "a stretch of land with plants (%d)" % total)


# --- Levels of detail and reach (FloraLods) ------------------------------------------

func test_lod_chain_per_species() -> void:
	for type in ["ocean", "volcanic", "ice", "rocky"]:
		var s := _shape(type)
		var fl := CosmosFlora.design(s[0], s[1], type)
		var stands := 0
		for sp: Dictionary in fl:
			if not FloraLods.is_stand(sp):
				check(not sp.has("lods"), "%s: the grass and flowers keep their one mesh" % sp["design"])
				continue
			stands += 1
			var lods: Array = sp.get("lods", [])
			check(lods.size() >= (3 if type == "ocean" and sp["kind"] in ["tree", "spire"] and sp["design"] != "snag" else 1), "%s %s: a chain of meshes (%d)" % [type, sp["design"], lods.size()])
			# Contiguous bands from near (0) to low (3); fewer triangles each step down.
			var want := 0
			var last := 1 << 30
			var tris: Array = []
			for e: Array in lods:
				var n := _tris(e[0])
				tris.append(n)
				check_eq(int(e[1]), want, "%s %s: its levels contiguous" % [type, sp["design"]])
				check(n < last, "%s %s: fewer triangles each level down (%s)" % [type, sp["design"], str(tris)])
				last = n
				want = int(e[2]) + 1
				var a: float = (e[0][Mesh.ARRAY_COLOR] as PackedColorArray)[0].a
				check_eq(roundi(a * 255.0), int(e[1]) * 16 + int(e[2]), "%s %s: COLOR.a says its levels" % [type, sp["design"]])
			check_eq(want, FloraLods.IMP, "%s %s: down to the low mesh (the level before the impostor)" % [type, sp["design"]])
			if type == "ocean" and sp["kind"] == "tree" and sp["design"] != "snag":
				check(lods.size() >= 8, "%s: many levels (%s)" % [sp["design"], str(tris)])
			check(int(tris[tris.size() - 1]) <= 300, "%s %s: the low mesh a handful of triangles (%d)" % [type, sp["design"], int(tris[tris.size() - 1])])
			check(float(sp["h"]) > 0.2 and float(sp["reach"]) >= FloraLods.BUSH_REACH, "%s %s: its size and reach" % [type, sp["design"]])
			if sp["kind"] in ["tree", "spire"]:
				check_eq(float(sp["reach"]), FloraLods.TREE_REACH, "%s %s: the trees seen to the horizon" % [type, sp["design"]])
		# (a lava world: no plants - only its two mineral growths, crystal spires and clusters)
		check(stands >= (2 if type == "volcanic" else 3), "%s: trees and shrubs with levels (%d)" % [type, stands])
	check_eq(_tris(FloraLods.impostor_arrays()), 4, "the impostor: two cards (one turned to the view, one across the top), four triangles")


func test_impostors_baked() -> void:
	var fl: Array = _ocean()[1]
	var atlas := FloraLods.bake(fl)
	var img: Image = atlas["image"]
	var grid: Vector2 = atlas["grid"]
	check(img != null and img.has_mipmaps(), "an atlas, mipmapped (far off: its smaller levels)")
	var nimg: Image = atlas["normals"]
	check(nimg != null and nimg.has_mipmaps() and nimg.get_size() == img.get_size(), "its normals: an atlas the same")
	check_eq(img.get_width(), int(grid.x) * FloraLods.CELL, "its grid of cells")
	var seen := {}
	for sp: Dictionary in fl:
		if not FloraLods.is_stand(sp):
			continue
		check(sp.has("imp"), "%s: an impostor" % sp["design"])
		var iv: Vector4 = sp["imp"]
		seen[int(iv.x)] = true
		check(iv.y > 0.3 and iv.z > 0.3 and iv.w > 0.1 and iv.w < 0.95, "%s: its card sizes (%s)" % [sp["design"], str(iv)])
		for view in FloraLods.VIEWS + 1:   # (all round and from above: drawn - a good share of the cell covered - and in the plant's colours)
			var cell := int(iv.x) * (FloraLods.VIEWS + 1) + view
			var ox := (cell % int(grid.x)) * FloraLods.CELL
			var oy := (cell / int(grid.x)) * FloraLods.CELL
			var cover := 0
			var col := Color(0, 0, 0, 0)
			for y in FloraLods.CELL:
				for x in FloraLods.CELL:
					var c := img.get_pixel(ox + x, oy + y)
					if c.a > 0.5:
						cover += 1
						col += c
			var share := cover / float(FloraLods.CELL * FloraLods.CELL)
			check(share > 0.05, "%s view %d: its shape drawn (%.0f%% covered)" % [sp["design"], view, share * 100.0])
			if cover > 0 and sp["kind"] == "tree" and sp["design"] != "snag":
				col /= cover
				check(col.g >= col.b, "%s view %d: leafy colours (%s)" % [sp["design"], view, str(col)])
				var n := Vector3.ZERO   # (its normals: facing the view, mostly)
				for y in FloraLods.CELL:
					for x in FloraLods.CELL:
						var nc := nimg.get_pixel(ox + x, oy + y)
						if img.get_pixel(ox + x, oy + y).a > 0.5:
							n += Vector3(nc.r, nc.g, nc.b) * 2.0 - Vector3.ONE
				var ang := view * TAU / FloraLods.VIEWS
				var toward := Vector3.UP if view == FloraLods.VIEWS else Vector3(sin(ang), 0.0, cos(ang))
				check(n.normalized().dot(toward) > 0.3, "%s view %d: lit from its side (%s)" % [sp["design"], view, str(n.normalized())])
	check(seen.size() >= 6, "each stand its own cell (%d)" % seen.size())


func test_lod_selection_by_screen_size() -> void:
	# The level a plant draws at: by its distance over its size - coarser further out, finer for bigger plants.
	check_eq(FloraLods.level_at(0.0), 0, "up close: every branch and leaf")
	check_eq(FloraLods.level_at(1000.0), FloraLods.IMP, "far off: the impostor")
	var last := -1
	for i in 200:
		var lv := FloraLods.level_at(i * 0.5)
		check(lv >= last, "never finer further out (%.1f: %d)" % [i * 0.5, lv])
		last = lv
	for k in range(1, FloraLods.LOD_K.size()):   # (continuous at each band's edge: no jump in the crossfade)
		var x: float = FloraLods.LOD_K[k]
		check(absf(FloraLods.lod_t(x - 0.001) - FloraLods.lod_t(x)) < 0.01, "the level continuous at %.0f" % x)
		check(is_equal_approx(FloraLods.lod_t(x), float(k)), "band %d starts at %.0f sizes" % [k, x])
	var small := 6.0
	var big := 15.0
	check(FloraLods.level_at(30.0 / big) < FloraLods.level_at(30.0 / small), "a big tree keeps its detail further than a small one")
	# The share of plants drawn falls with distance: all near, fewer far.
	check_eq(FloraLods.share(10.0), 1.0, "every plant near")
	check(FloraLods.share(1000.0) < FloraLods.share(300.0) and FloraLods.share(3000.0) > 0.0, "fewer further, still some at the horizon")


func test_stands_handed_down_the_patches() -> void:
	var o := _ocean()
	var shape: PlanetShape = o[0]
	var fl: Array = o[1]
	var ax := PlanetShape.face_axes(2)
	var R := shape.radius
	# A coarse patch (level 4) over land, its four children, their own and inherited plants.
	var span := 2.0 / 16.0
	var a0 := -1.0
	var b0 := -1.0
	var size := R * span * 0.9
	var hi := FloraLods.LEVEL_REACH * size
	var mine := {}
	for t in 64:   # (a patch over land with trees)
		a0 = -1.0 + (t % 8) * span * 2.0
		b0 = -1.0 + (t / 8) * span * 2.0
		mine = FloraLods.own(fl, shape, R, 11, ax[0], ax[1], ax[2], a0, b0, span, hi * 0.5, hi)
		var cnt := 0
		for k in mine:
			cnt += (mine[k] as PackedFloat32Array).size() / FloraLods.REC
		if cnt > 40:
			break
	var again := FloraLods.own(fl, shape, R, 11, ax[0], ax[1], ax[2], a0, b0, span, hi * 0.5, hi)
	check_eq(str(mine), str(again), "the same plants every time")
	var n := 0
	for k in mine:
		var rec: PackedFloat32Array = mine[k]
		check(FloraLods.is_stand(fl[k]), "%s: only trees and shrubs carried far" % fl[k]["design"])
		for i in range(0, rec.size(), FloraLods.REC):
			n += 1
			var reach := rec[i + 14]
			check(reach >= hi * 0.5 - 0.01 and reach <= hi + 0.01 or reach <= 70.0, "reach within the patch's band (%.0f)" % reach)
	check(n > 20, "a coarse patch carries plants far out (%d)" % n)
	var all := FloraLods.inherit({}, a0, b0, span, mine)
	var handed := 0
	for q in 4:
		var h := span * 0.5
		var ka := a0 + h * (q % 2)
		var kb := b0 + h * (q / 2)
		var kid_own := FloraLods.own(fl, shape, R, 20 + q, ax[0], ax[1], ax[2], ka, kb, h, hi * 0.25, hi * 0.5)
		var kid := FloraLods.inherit(all, ka, kb, h, kid_own)
		for k in all:   # (every parent plant on this quarter is the child's too)
			var src: PackedFloat32Array = all[k]
			var got: PackedFloat32Array = kid.get(k, PackedFloat32Array())
			for i in range(0, src.size(), FloraLods.REC):
				if src[i] >= ka and src[i] < ka + h and src[i + 1] >= kb and src[i + 1] < kb + h:
					handed += 1
					var found := false
					for j in range(0, got.size(), FloraLods.REC):
						if got[j] == src[i] and got[j + 1] == src[i + 1]:
							found = true
							break
					check(found, "the parent's plant handed down to its child")
	check_eq(handed, n, "each parent plant handed to exactly one child")
	# Built on the ground: a buffer per species, custom data (size, reach), the far ones' impostors.
	FloraLods.bake(fl)   # (their impostors: sp["imp"])
	var solids: Array = []
	var res := FloraLods.build(fl, shape, R, all, a0, b0, span, Vector3.ZERO, PackedFloat32Array(), 24, true, PackedFloat64Array(), solids)
	check(res.has("imp"), "the impostors of all the species in one buffer")
	for k in res:
		var e: Array = res[k]
		var buf: PackedFloat32Array = e[0]
		check_eq(buf.size(), int(e[1]) * 16, "16 floats a plant (transform and custom data)")
		if k is int:
			var at := Vector3(buf[3], buf[7], buf[11])
			var gh := shape.height(at.normalized())
			check(absf(at.length() - (R + gh)) < 3.0, "%s: on the ground (%.1f m off)" % [fl[k]["design"], at.length() - R - gh])
			check(buf[12] > 0.1 and buf[13] >= hi * 0.5 - 0.01 or buf[13] <= 70.0, "%s: its size and reach as custom data" % fl[k]["design"])


func _parts_of(arr: Array) -> Dictionary:
	# A level mesh's parts: (anchor, timing) -> its vertices (indices).
	var cu: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var out := {}
	for v in cu.size() / 4:
		if cu[v * 4 + 3] < 0.5:
			continue
		var key := Vector4(cu[v * 4], cu[v * 4 + 1], cu[v * 4 + 2], cu[v * 4 + 3])
		var l: Array = out.get(key, [])
		l.append(v)
		out[key] = l
	return out


static func _card(arr: Array, v: int) -> bool:
	var u: float = (arr[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[v].x
	return u > 2.5 and u < 6.5


func test_organic_parts_ranked_and_anchored() -> void:
	# Every part of a leafy tree: a kind, where it grows from (in the tree), when it goes.
	var fl: Array = _ocean()[1]
	for sp: Dictionary in fl:
		if not sp.has("near") or sp["kind"] != "tree":
			continue
		var parts: Array = sp["parts0"][1]
		var el: PackedInt32Array = sp["parts0"][0]
		check_eq(el.size(), (sp["near"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "%s: every vertex a part (or the body)" % sp["design"])
		var kinds := {}
		var bad := 0
		for i in el:
			if i >= parts.size():
				bad += 1
		for e: Dictionary in parts:
			kinds[e["kind"]] = kinds.get(e["kind"], 0) + 1
			if e["kind"] == "card" and int(e.get("twig", -1)) >= 0 and parts[int(e["twig"])]["kind"] != "twig":
				bad += 1
		check_eq(bad, 0, "%s: parts and their twigs valid" % sp["design"])
		check(int(kinds.get("card", 0)) > 100 and int(kinds.get("twig", 0)) > 10 and int(kinds.get("clump", 0)) >= 3,
			"%s: cards, twigs, clumps (%s)" % [sp["design"], str(kinds)])


## The area of the triangles on the vertices `ix`.
func _girth(arr: Array, ix) -> float:
	var on := {}
	for i in ix:
		on[i] = true
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var li: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var sum := 0.0
	for t in range(0, li.size(), 3):
		if on.has(li[t]):
			sum += (vs[li[t + 1]] - vs[li[t]]).cross(vs[li[t + 2]] - vs[li[t]]).length() * 0.5
	return sum


func _box_of(arr: Array, ix) -> AABB:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var o := AABB(vs[ix[0]], Vector3.ZERO)
	for i in ix:
		o = o.expand(vs[i])
	return o


func test_organic_levels_nested_and_seamless() -> void:
	# Level k+1 lacks only parts already gone at its start, and has only parts not
	# yet come; at the switch the parts both hold sit in the same places.
	var fl: Array = _ocean()[1]
	var checked := 0
	for sp: Dictionary in fl:
		if not sp.has("near") or not sp["design"] in ["olive", "plane", "stone_pine", "oak"]:
			continue
		var lods: Array = sp["lods"]
		check(lods.size() >= 7, "%s: many levels (%d)" % [sp["design"], lods.size()])
		for k in lods.size() - 1:
			var a: Array = lods[k][0]
			var b: Array = lods[k + 1][0]
			var x: float = FloraLods.LOD_K[int(lods[k + 1][1])]
			var pa := _parts_of(a)
			var pb := _parts_of(b)
			var leaks := 0
			var shift := 0.0
			var limb := 0.0
			var thin := 1.0
			for key: Vector4 in pa:
				var v0: int = pa[key][0]
				var s := FloraLods.shrink_of(key.w, _card(a, v0), x)
				if not pb.has(key):
					if s > 1e-4:
						leaks += 1   # (gone from the next level: must be nothing by now)
			for key: Vector4 in pb:
				if not pa.has(key):
					var v0: int = pb[key][0]
					if FloraLods.shrink_of(key.w, _card(b, v0), x) > 1e-4:
						leaks += 1   # (new in the next level: must still be nothing)
				elif pa[key].size() != pb[key].size():   # (a limb simplified between the two: its ends and girth where they were)
					var ba := _box_of(a, pa[key])
					var bb := _box_of(b, pb[key])
					thin = minf(thin, _girth(b, pb[key]) / maxf(_girth(a, pa[key]), 1e-6))
					limb = maxf(limb, maxf(ba.position.distance_to(bb.position), ba.end.distance_to(bb.end)) / float(sp["h"]))
				else:
					var va: Vector3 = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[pa[key][0]]
					var vb: Vector3 = (b[Mesh.ARRAY_VERTEX] as PackedVector3Array)[pb[key][0]]
					shift = maxf(shift, va.distance_to(vb))
			check_eq(leaks, 0, "%s: level %d -> %d at x %.1f: nothing appears or vanishes" % [sp["design"], k, k + 1, x])
			check(shift < 1e-4, "%s: level %d -> %d: the parts both hold in the same places" % [sp["design"], k, k + 1])
			check(thin > 0.65, "%s: level %d -> %d: a simplified limb keeps its girth (%.2f of its bark's area)" % [sp["design"], k, k + 1, thin])
			check(limb < 0.02, "%s: level %d -> %d: a simplified limb reaches where it did (%.4f of the tree's height off)" % [sp["design"], k, k + 1, limb])
			checked += 1
		# Triangles fall level by level - a ramp.
		var last := 1 << 30
		for e: Array in lods:
			var n := _tris(e[0])
			check(n <= last, "%s: fewer triangles each level" % sp["design"])
			last = n
	check(checked > 20, "switches checked (%d)" % checked)


func test_leaf_coverage_holds() -> void:
	# The leaves' area (each card's area x its scale squared) across the leafy range,
	# before the clumps take over: within 25% of all of them up close.
	var fl: Array = _ocean()[1]
	for sp: Dictionary in fl:
		if sp["design"] != "olive" and sp["design"] != "plane":
			continue
		var a: Array = sp["lods"][0][0]
		var parts := _parts_of(a)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var cov := func(x: float) -> float:
			var sum := 0.0
			for key: Vector4 in parts:
				var l: Array = parts[key]
				if l.size() != 4 or not _card(a, l[0]):
					continue
				var area: float = (vs[l[1]] - vs[l[0]]).length() * (vs[l[3]] - vs[l[0]]).length()
				var s := FloraLods.shrink_of(key.w, true, x)
				sum += area * s * s
			return sum
		var c0: float = cov.call(0.0)
		for x in [2.0, 3.0, 4.0, 5.0]:
			var c: float = cov.call(x)
			check(absf(c / c0 - 1.0) < 0.25, "%s: leaf coverage at x %.0f within 25%% (%.2f)" % [sp["design"], x, c / c0])


func test_no_dither_in_flora_shaders() -> void:
	# Level changes are geometry, not pixels thrown away: the flora shader's only
	# discards cut a leaf card to its leaves, a clump to its foliage and an impostor to its outline.
	var src := FileAccess.get_file_as_string("res://shaders/world/flora.gdshaderinc")
	check_eq(src.count("discard"), 4, "four discards: the leaf's outline (seen, and in its shadow), the clump's and the impostor's")
	check(not src.contains("FRAGCOORD") and not src.contains("LOD_T"), "no screen dither, no blend band")


## The wood carries where it is on its limb (CUSTOM1: the bark run up it), each species its own bark; the crowns' pictures are there.
func test_bark_laid_along_the_limbs() -> void:
	for sp: Dictionary in _ocean()[1]:
		if not sp["kind"] in ["tree", "spire"]:
			continue
		var a: Array = sp["lods"][0][0]
		var limb: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
		var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		check_eq(limb.size(), u2.size() * 4, "%s: a place on its limb for every vertex" % sp["design"])
		var bad := 0
		for i in u2.size():
			var wood := u2[i].x < 0.5
			var laid := limb[i * 4 + 3] > 0.5 and absf(Vector2(limb[i * 4], limb[i * 4 + 1]).length() - 1.0) < 0.01
			if wood and not laid:
				bad += 1
			elif wood and roundi(u2[i].x / 0.07) != int(CosmosFlora.BARK_OF.get(sp["design"], 0)):
				bad += 1
		check_eq(bad, 0, "%s: its wood all laid with its own bark" % sp["design"])
	for e: Array in [["LEAVES", 11], ["BARK", 7]]:
		var t: TextureLayered = load((load("res://scripts/world/looks/surface_tex.gd") as GDScript).get_script_constant_map()[e[0]])
		check(t != null and t.get_layers() == int(e[1]), "%s: %d pictures" % e)


## A large tree stands in a gale: its trunk still, its crown only stirring (flora.gdshaderinc's sway, worked out here at full wind).
func test_large_trees_stand_in_a_gale() -> void:
	for sp: Dictionary in _ocean()[1]:
		if not sp["kind"] in ["tree", "spire"]:
			continue
		for l in [0, (sp["lods"] as Array).size() - 1]:
			var a: Array = sp["lods"][l][0]
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var h := 0.0
			for q in v:
				h = maxf(h, q.y)
			var top := 0.0
			var low := 0.0
			for i in v.size():
				if uv[i].x > 0.9:
					continue
				var hs := fmod(uv[i].y, 256.0)
				hs = minf(hs, 2.0) + maxf(hs - 2.0, 0.0) * 0.2
				var k := 1.5 * 0.04 * pow(maxf(hs, 0.0), 1.3) + 0.0015 * pow(clampf(v[i].y, 0.0, 3.0), 1.3)
				top = maxf(top, k)
				if v[i].y < h * 0.4:
					low = maxf(low, k)
			print("SWAY %s lod %d: %.1f m, top %.1f cm, lower part %.1f cm" % [sp["design"], l, h, top * 100.0, low * 100.0])
			if h > 6.0:
				check(top < 0.06, "%s (%.1f m): its top moves %.1f cm in a gale" % [sp["design"], h, top * 100.0])
				check(low < 0.01, "%s (%.1f m): its lower part moves %.1f cm" % [sp["design"], h, low * 100.0])


func test_organic_deterministic() -> void:
	var s := _shape("ocean")
	var a := CosmosFlora.design(s[0], s[1], "ocean")
	var b := CosmosFlora.design(s[0], s[1], "ocean")
	for i in a.size():
		if not a[i].has("lods"):
			continue
		for k in (a[i]["lods"] as Array).size():
			var ca: PackedFloat32Array = a[i]["lods"][k][0][Mesh.ARRAY_CUSTOM0]
			var cb: PackedFloat32Array = b[i]["lods"][k][0][Mesh.ARRAY_CUSTOM0]
			check(ca == cb, "%s level %d: the same every time" % [a[i]["design"], k])


## No plant lives on a lava world: a volcanic one - or any world with lava seas - grows mineral growths only.
func test_lava_worlds_no_plants() -> void:
	var s := _shape("volcanic")
	for sp: Dictionary in CosmosFlora.design(s[0], s[1], "volcanic"):
		check(str(sp["design"]) in ["crystal", "crystaltree"], "a volcanic world: no %s" % sp["design"])
	var o := _shape("ocean")
	var shape: PlanetShape = o[0]
	shape.sea = 3   # (lava seas on an otherwise green world)
	for sp: Dictionary in CosmosFlora.design(shape, o[1], "ocean"):
		check(str(sp["design"]) in ["crystal", "crystaltree"], "a world with lava seas: no %s" % sp["design"])
