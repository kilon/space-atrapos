extends TestCase
## The towns as ECurve models (TownLook): every look's buildings, the common pieces, the lamps, the landing field, the
## bridges' pieces and the building kit - files that exist, load, are read into pieces (their arrays in the building
## shader's slots), carry their solids' recipes, and open in ECurves as ECurve solids.


func _all() -> Array:
	var out: Array = []
	for look in TownLook.LOOKS:
		out.append_array(TownLook.town_set(look if look != "plain" else ""))
		out.append(TownLook.bridges(look))
	out.append_array(TownLook.kit_set())
	var seen := {}
	return out.filter(func(p):
		if seen.has(p):
			return false
		seen[p] = true
		return true)


## Every model of the family is there and reads into pieces with geometry and the building shader's slots.
func test_every_town_model_reads() -> void:
	var paths := _all()
	check(paths.size() > 60, "the family's models (%d)" % paths.size())
	var missing := paths.filter(func(p): return not ResourceLoader.exists(p))
	check(missing.is_empty(), "every file there (%s)" % str(missing.slice(0, 5)))
	TownLook.now(paths)
	var bad: Array = []
	for p in paths:
		var ps: Dictionary = TownLook.pieces(p)
		if ps.is_empty():
			bad.append(p)
			continue
		for k in ps:
			var a: Array = (ps[k] as Dictionary).get("arrays", [])
			if a.is_empty() or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				bad.append("%s:%s" % [p, k])
			elif not (a[Mesh.ARRAY_COLOR] is PackedColorArray) or (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() != (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				bad.append("%s:%s (no slots)" % [p, k])
	check(bad.is_empty(), "every piece has its geometry and slots (%s)" % str(bad.slice(0, 5)))


## Each look's palace: every part an ECurve solid, its recipe in the file.
func test_buildings_are_ecurve_solids() -> void:
	for look in TownLook.LOOKS:
		var ps := ModelParts.now(TownLook.building(look, "palace"))
		check(ps != null, "%s: its palace loads" % look)
		if ps == null:
			continue
		var parts := ModelParts.parts(ps)
		var solid := parts.filter(func(q): return (q[3] as Dictionary).get("atrapos_curves") is Dictionary)
		check(parts.size() > 3 and solid.size() == parts.size(), "%s palace: every part an ECurve solid (%d of %d)" % [look, solid.size(), parts.size()])


## A town building opens in ECurves as an ECurve object: its solids made of its own curves.
func test_a_house_opens_as_ecurve_solids() -> void:
	var ed: Control = load("res://tests/ecurves_at.gd").open(tree)
	await tree.process_frame
	ed.open_now(TownLook.building("athens", "house_a"))
	for i in 120:
		await tree.process_frame
		if not ed.curve_tools._converting():
			break
	var ps: Array = ed.parts()
	check(not ps.is_empty() and ps.all(func(p): return p.has_meta("curve_solid")), "every part a solid (%d)" % ps.size())
	check(ed.curve_tools.curves.size() >= ps.size(), "its curves (%d)" % ed.curve_tools.curves.size())
	ed.get_parent().queue_free()
	await tree.process_frame
