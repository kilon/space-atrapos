## The system's megaship pinned over where you stand, for this session (MegaFleet's s["pin"] - never saved): it stays
## there. Back on its way: mega_route.gd.  python3 tools/live.py run -f external/live_scripts/mega_over_me.gd
func run():
	var c = tree.current_scene
	var f = c.get_node_or_null("MegaFleet")
	var w = c.get("walker")
	if f == null or f.mega() == null:
		return "no megaship in this system"
	if w == null or w.planet == null:
		return "not on a world"
	var pl = w.planet
	var d: Vector3 = pl.to_local(w.global_position).normalized()
	var fwd := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var side := fwd.cross(d).normalized()
	var top := 0.0   # (its belly over the highest ground under it)
	for i in 5:
		for j in 5:
			top = maxf(top, pl.shape.height((d * pl.radius + side * (i - 2) * 270.0 + fwd * (j - 2) * 400.0).normalized()))
	f.s["pin"] = [str(pl.rec["id"]), Transform3D(Basis.looking_at(fwd, d), d * (pl.radius + top + f.BELLY + f.UNDER))]
	return "the %s over you" % f.mega().record.get("name")
