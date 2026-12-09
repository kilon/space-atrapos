extends Node3D
## A farm vehicle at work (town_farms.gd's plan, farm_site.gd makes it near you; no class name - loaded by path): a
## hover tiller, harvester, sprayer or loader (farm_hover_look.gd - shared meshes a kind and empire, the barges' glow) riding
## over its city's fields on its pads - where its round has it (a function of the galaxy's clock: parked by its
## farmhouse, out along the field's track to the gateway, pass after pass up and down the rows, home again), its
## height and tilt the ground's under it, its heading eased round its turns. Its farmer at the helm while it's out
## (vessel_crew.gd: the "console" clip, at its console); parked, he's off on foot (farm_site.gd's folk).
## Its frame its farm's (town-local). Solid to the camera (cam_hit) and to you on foot (farm_site.gd: push).
##   const FV := preload("res://scripts/world/life/farm_vehicle.gd")
##   FV.round_of(v, fd, cycle)      # its round this cycle: {pts [Vector2], cum [float], speeds, work, period}
##   FV.at(r, t)                     # where it is `t` s into its round: {p: Vector2, fwd: Vector2, phase}

const VC := preload("res://scripts/world/life/vessel_crew.gd")
const PARK := 20.0             # s parked by its farmhouse a round (out at work the most of the day)
const TRANSIT := 5.5           # m/s to and from its field
const WORK := 3.0              # m/s along the rows
const PASSES := 6              # passes a round
const LOOK_AHEAD := 2.5        # m: its heading the way from this far behind to this far ahead


## Made with its meshes ({hull, glow, deck}: farm_site.gd's shared ones) in `emp`'s look.
func setup(meshes: Dictionary, emp: String, seed: int) -> void:
	var deck: Dictionary = meshes["deck"]
	set_meta("deck", deck)
	set_meta("emp", emp)
	set_meta("seed", seed)
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = meshes["hull"]
	hull.material_override = EmpireKit.mat("hull", emp if EmpireKit.LOOKS.has(emp) else "minoa")
	hull.visibility_range_end = 1500.0
	add_child(hull)
	var gl := MeshInstance3D.new()
	gl.name = "Glow"
	gl.mesh = meshes["glow"]
	gl.material_override = load("res://scripts/world/sea/barge_meshes.gd").glow_mat()
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gl.visibility_range_end = 700.0
	add_child(gl)
	add_to_group("cam_solid")
	add_to_group("farm_vehicle")
	set_meta("cam_reach", float(deck.get("len", 8.0)) + 6.0)
	var helm: Dictionary = deck.get("helm", {})
	VC.ensure(self, [{"role": "helm", "at": helm.get("at", Vector3.ZERO), "face": helm.get("face", Vector3(0, 0, -1)), "clip": "console", "title": "farmer"}], emp, seed)


## Its farmer at the helm (`on`) - or off on foot (parked).
func driver(on: bool) -> void:
	var c := VC.of(self)
	if c:
		c.set_meta("on", on)


## (A hover loader's) Its container on its bed (`on`: loaded; `style` its paint's variant - container_look.gd, the
## spaceport's own containers) - or its bed bare. A child "Cargo" of its own, made the first time.
func cargo(on: bool, style := 0) -> void:
	var c := get_node_or_null("Cargo") as MeshInstance3D
	if c == null:
		if not on:
			return
		var BX := load("res://scripts/world/looks/container_look.gd") as GDScript
		var bed: Dictionary = (get_meta("deck", {}) as Dictionary).get("bed", {"y": 1.2, "z": -0.9})
		c = MeshInstance3D.new()
		c.name = "Cargo"
		c.material_override = BX.call("material")
		c.position = Vector3(0, float(bed["y"]), float(bed["z"]))
		c.visibility_range_end = 1200.0
		add_child(c)
	if on and int(c.get_meta("style", -1)) != style:
		c.set_meta("style", style)
		c.mesh = (load("res://scripts/world/looks/container_look.gd") as GDScript).call("mesh_of", style)
	c.visible = on


## Its body's box (its own frame): the camera's and your obstacle.
func box() -> AABB:
	var d: Dictionary = get_meta("deck", {})
	var L := float(d.get("len", 6.0))
	var B := float(d.get("beam", 2.4))
	var hv := float(d.get("hover", 0.6))
	var top := float(d.get("top", 3.0))
	return AABB(Vector3(-B * 0.5, hv, -L * 0.5), Vector3(B, top - hv, L))


## The camera's line (Cosmos.camera_clear): where it meets its box, or INF.
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var lo := to_local(o)
	var ld := global_basis.inverse() * dir
	var b := box()
	var t0 := 0.0
	var t1 := limit
	for a in 3:
		if absf(ld[a]) < 1e-8:
			if lo[a] < b.position[a] or lo[a] > b.end[a]:
				return INF
			continue
		var ta := (b.position[a] - lo[a]) / ld[a]
		var tb := (b.end[a] - lo[a]) / ld[a]
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
		if t0 > t1:
			return INF
	return maxf(t0 - 0.3, 0.05) if t0 > 0.0 else INF


# --- Its round ------------------------------------------------------------------------------------------------------

## Its round in cycle `cycle` (a plan's vehicle `v`: {park, out (the way it faces parked), kind, width}; `fd` its field:
## {a0, a1, r0, r1, gate_a, crop}): parked, to the field's gateway, PASSES passes along the rows (the next ones each
## cycle - the field worked across in turn), back. Town-local 2D points; each leg's speed.
static func round_of(v: Dictionary, fd: Dictionary, cycle: int) -> Dictionary:
	var park: Vector2 = v["park"]
	var a0 := float(fd["a0"])
	var a1 := float(fd["a1"])
	var r0 := float(fd["r0"])
	var r1 := float(fd["r1"])
	var rm := (r0 + r1) * 0.5
	var lanes := lanes_of(fd, float(v.get("width", 3.0)))
	var am := (a0 + a1) * 0.5
	var gate := Vector2(cos(am), sin(am)) * (r0 - 2.0)
	var inside := Vector2(cos(am), sin(am)) * (r0 + 3.0)
	var pts: Array = [park, park + (v.get("out", Vector2.ZERO) as Vector2) * 6.0, gate, inside]
	var speeds: Array = [TRANSIT * 0.5, TRANSIT, TRANSIT * 0.6]
	var n := lanes.size()
	var start := (cycle * PASSES) % maxi(n, 1)
	var lo := r0 + 4.0
	var hi := r1 - 4.0
	var out := true
	var first := pts.size()
	for k in mini(PASSES, n):
		var s: float = lanes[(start + k) % n]
		var a := a0 + s / rm
		var p0 := Vector2(cos(a), sin(a)) * (lo if out else hi)
		var p1 := Vector2(cos(a), sin(a)) * (hi if out else lo)
		pts.append(p0)
		speeds.append(TRANSIT * 0.6 if k == 0 else WORK * 0.7)   # (across the headland to the next row)
		pts.append(p1)
		speeds.append(WORK)
		out = not out
	pts.append(inside)
	speeds.append(TRANSIT * 0.6)
	pts.append(gate)
	speeds.append(TRANSIT * 0.6)
	pts.append(park + (v.get("out", Vector2.ZERO) as Vector2) * 6.0)
	speeds.append(TRANSIT)
	pts.append(park)
	speeds.append(TRANSIT * 0.5)
	var cum: Array = [0.0]
	var tcum: Array = [0.0]
	for i in pts.size() - 1:
		var L := (pts[i + 1] as Vector2).distance_to(pts[i])
		cum.append(float(cum[i]) + L)
		tcum.append(float(tcum[i]) + L / float(speeds[i]))
	return {"pts": pts, "cum": cum, "tcum": tcum, "work0": first, "drive": float(tcum[tcum.size() - 1]), "period": PARK + float(tcum[tcum.size() - 1])}


## Where the passes run across field `fd` for a vehicle `width` m across its work (m from its a0 edge, along the arc
## at its middle): between the vines' rows, between the olive trees' rows, or side by side over the rest.
static func lanes_of(fd: Dictionary, width: float) -> Array:
	var rm := (float(fd["r0"]) + float(fd["r1"])) * 0.5
	var across := (float(fd["a1"]) - float(fd["a0"])) * rm
	var out: Array = []
	match str(fd.get("crop", "")):
		"vines":
			var gap := 3.2   # (FarmlandLook.VINE_GAP: its alleys between the rows)
			var s := 2.0 + gap
			while s < across - 2.5:
				out.append(s)
				s += gap * 2.0
		"olives":
			var s := 4.0 + 8.0
			while s < across - 4.0:
				out.append(s)
				s += 8.0
		_:
			var s := 3.0 + width * 0.5
			while s < across - 3.0:
				out.append(s)
				s += width
	if out.is_empty():
		out.append(across * 0.5)
	return out


## Where it is `t` s into its round `r` (0..period): {p (town-local 2D), fwd (its heading), phase "park" / "drive" /
## "work", s (m along)}.
static func at(r: Dictionary, t: float) -> Dictionary:
	var pts: Array = r["pts"]
	var cum: Array = r["cum"]
	var tc: Array = r["tcum"]
	var drive := float(r["drive"])
	if t >= drive:   # (home: parked, facing the way out)
		var f := ((pts[1] as Vector2) - (pts[0] as Vector2)).normalized()
		return {"p": pts[0], "fwd": f, "phase": "park", "s": 0.0}
	var i := 0
	while i < tc.size() - 2 and t > float(tc[i + 1]):
		i += 1
	var u := clampf((t - float(tc[i])) / maxf(float(tc[i + 1]) - float(tc[i]), 1e-4), 0.0, 1.0)
	var s := lerpf(float(cum[i]), float(cum[i + 1]), u)
	var p := _along(r, s)
	var a := _along(r, maxf(s - LOOK_AHEAD, 0.0))
	var b := _along(r, minf(s + LOOK_AHEAD, float(cum[cum.size() - 1])))
	var f := (b - a)
	if f.length() < 0.01:
		f = ((pts[mini(i + 1, pts.size() - 1)] as Vector2) - (pts[i] as Vector2))
	var phase := "work" if i >= int(r["work0"]) and i < pts.size() - 4 else "drive"
	return {"p": p, "fwd": f.normalized() if f.length() > 1e-4 else Vector2(1, 0), "phase": phase, "s": s}


static func _along(r: Dictionary, s: float) -> Vector2:
	var pts: Array = r["pts"]
	var cum: Array = r["cum"]
	var i := 0
	while i < cum.size() - 2 and s > float(cum[i + 1]):
		i += 1
	var u := clampf((s - float(cum[i])) / maxf(float(cum[i + 1]) - float(cum[i]), 1e-4), 0.0, 1.0)
	return (pts[i] as Vector2).lerp(pts[i + 1], u)
