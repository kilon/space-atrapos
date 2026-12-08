## You on foot set down on a quay of a Minoan city's canal (the first Minoan city of the system's worlds - or the one
## named in NAME), facing the water; off your ship's deck if you were aboard (your ship stays where it was - call it).
## python3 tools/live.py run -f external/live_scripts/go_to_canal_city.gd
const NAME := "Mochlos"   # (a city's name - "" the first Minoan city found)

func run():
	var c = tree.current_scene
	var w = c.get("walker")
	var pl = null
	var site = null
	for p in c.planets:
		for t in p.towns:
			if str(t.get("empire", "")) == "minoa" and str(t.get("kind", "")) == "city" and (NAME == "" or str(t.get("name", "")) == NAME):
				pl = p
				site = t
				break
		if pl:
			break
	if pl == null:
		return "no Minoan city in this system"
	var cns: Array = TownCanal.plan("city", "minoa", int(site["seed"]), pl.shape.water != null)
	if cns.is_empty():
		return "no canals planned"
	var cn: Dictionary = cns[0]
	var wat: Rect2 = cn["water"]
	var mid := wat.get_center()
	var hw := float(cn["hw"])
	var quay: Vector3
	var face: Vector3
	if int(cn["ax"]) == 0:   # (it runs along x: its quay beside it in z)
		quay = Vector3(mid.x, 0.1, float(cn["c"]) + hw + 1.6)
		face = Vector3(0, 0, -1)
	else:
		quay = Vector3(float(cn["c"]) + hw + 1.6, 0.1, mid.y)
		face = Vector3(-1, 0, 0)
	var fr: Transform3D = CosmosTown.frame(site, pl.radius)
	if w == null:   # (aboard: set down on foot there first)
		var at: Vector3 = fr * quay
		c.call("_set_down_on_world", str(pl.rec.get("name", "")), [at.x, at.y, at.z])
		w = c.get("walker")
		if w == null:
			return "could not set you down"
	if w.deck != null:
		w.set_deck(null)
	w.planet = pl
	w.remove_meta("jet_top")
	if w.has_method("_read_jet"):
		w._read_jet()
	w.set("_flying", false)
	w.velocity = Vector3.ZERO
	w.global_position = pl.global_transform * (fr * quay) + (pl.global_transform.basis * fr.basis.y) * 1.0
	var up: Vector3 = (w.global_position - pl.global_position).normalized()
	var f: Vector3 = pl.global_transform.basis * (fr.basis * face)
	f = (f - up * f.dot(up)).normalized()
	w.global_basis = Basis.looking_at(f, up)
	w.heading = f
	w.facing = f
	return "on a quay of %s's canal (%s), facing the water - %d canals there" % [str(site["name"]), str(pl.name), cns.size()]
