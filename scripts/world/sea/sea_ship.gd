class_name SeaShip
extends Node3D
## A sea ship near you (CosmosSea makes it within NEAR, frees it past GONE - further off it's
## only SeaTraffic's numbers): its hull, sail (set at sea, brailed up in harbour), oars, lanterns
## (lit by night), wake - SeaShipLook's meshes, shared by every ship of its empire and kind - put
## each frame where its timetable says (SeaTraffic.state: a function of the galaxy's clock),
## riding the waves (heave, pitch and roll from the sea's own wave function at its bow, stern
## and sides - CosmosWaters.wave_height, the water shader's), heeling a little under sail.
## Moored, its gangway goes down to the pier (the berth's side) once it's in, and up before it
## casts off. A deck you walk (CosmosWalker's `deck`: floor_y, ceiling_y, confine, floorless):
## inside its bulwark, out over the gangway when it's down, over the rail - jumped - and into
## the sea. A child of its world (planet-local): it turns with it.

const WAKE_LEN := 3.2            # x its length
var sea: Node                    # (CosmosSea)
var planet: CosmosPlanet
var ln: Dictionary               # its line (SeaTraffic.lines) or boat (SeaTraffic.boats)
var boat := false
var deck: Dictionary             # SeaShipLook's deck numbers
var st: Dictionary = {}          # its state now (SeaTraffic.state)
var port: Dictionary = {}        # the harbour it lies at (SeaPorts.sites' record), moored; {} at sea
var gang_side := 0.0             # (ship-local x's sign: the gangway's side; 0 none)
var gang_k := 0.0                # 0 up .. 1 down
var gang_end := Vector3.ZERO     # (ship-local: the gangway's foot on the pier)
var speed_k := 0.0
var _hull: MeshInstance3D
var _sail: MeshInstance3D
var _furled: MeshInstance3D
var _lamps: MeshInstance3D
var _oars: Array = []            # [pivot Node3D, side]
var _gang: Node3D
var _wake: MeshInstance3D
var _spray_t := 0.0
var _run := 0.0
var _heel := 0.0


## Its parts from its kind's meshes (CosmosSea.meshes_for: {hull, sail, furled, lamps, oars, deck}).
func setup(pl: CosmosPlanet, line: Dictionary, meshes: Dictionary, is_boat: bool) -> void:
	planet = pl
	ln = line
	boat = is_boat
	deck = meshes["deck"]
	name = "SeaShip_%s" % str(line["id"])
	var emp := str(line["empire"])
	var mat := EmpireKit.mat("hull", emp)
	_hull = _mi(meshes["hull"], mat, 2600.0)
	_sail = _mi(meshes["sail"], mat, 2600.0)
	_furled = _mi(meshes["furled"], mat, 1200.0)
	_lamps = _mi(meshes["lamps"], mat, 1600.0)
	_lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var oars: Array = meshes.get("oars", [])
	for i in oars.size():
		var side := -1.0 if i == 0 else 1.0
		var line_at: Array = SeaShipLook.thole_line(SeaShipLook.KINDS[str(deck["kind"])], side)
		var pv := Node3D.new()
		pv.position = line_at[0]
		add_child(pv)
		var mi := MeshInstance3D.new()
		mi.mesh = oars[i]
		mi.material_override = mat
		mi.position = -(line_at[0] as Vector3)
		mi.visibility_range_end = 900.0
		pv.add_child(mi)
		_oars.append([pv, side])
	if meshes.has("glow"):   # (a hover ship - hover_ship_look.gd: its pads' and thrusters' light)
		set_meta("hover", true)
		var gl := MeshInstance3D.new()
		gl.name = "Glow"
		gl.mesh = meshes["glow"]
		gl.material_override = (load("res://scripts/world/sea/barge_meshes.gd") as GDScript).call("glow_mat")
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gl.visibility_range_end = 1400.0
		add_child(gl)
	_gang = _gangway(mat)
	add_child(_gang)
	_gang.visible = false
	_wake = MeshInstance3D.new()
	_wake.mesh = CosmosSea.wake_mesh()
	_wake.material_override = CosmosSea.wake_material()
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wake.visibility_range_end = 900.0
	add_to_group("cam_solid")
	set_meta("cam_reach", float(deck["len"]) + 10.0)


func _mi(m: Mesh, mat: Material, far: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.visibility_range_end = far
	add_child(mi)
	return mi


## The gangway: a plank with cleats and a rope rail each side, hinged at the deck's edge (its node's origin), out along +x.
func _gangway(mat: Material) -> Node3D:
	var n := Node3D.new()
	var m := EmpireKit.Mesher.new()
	m.box(Vector3(1.0, 1.0, 1.0), Transform3D(Basis.from_scale(Vector3(1.0, 0.08, 0.9)), Vector3(0.5, -0.04, 0)), EmpireKit.WOOD)
	for k in 5:
		m.box(Vector3(0.06, 0.05, 0.8), Transform3D(Basis.IDENTITY, Vector3(0.1 + k * 0.2, 0.02, 0)), EmpireKit.WOOD)
	var mi := MeshInstance3D.new()
	mi.mesh = m.commit()
	mi.material_override = mat
	n.add_child(mi)
	return n


func _ready() -> void:
	if planet:
		planet.add_child(_wake)


func _exit_tree() -> void:
	if is_instance_valid(_wake):
		_wake.queue_free()


# --- Where it is ---------------------------------------------------------------------------

var pose_acc := 0.0   # (s since it was last posed: CosmosSea poses far ships less often)


## Put where its timetable has it at `t` (the galaxy's clock), riding the waves; its parts set.
func pose(t: float, delta: float) -> void:
	st = SeaTraffic.boat_state(ln, t) if boat else SeaTraffic.state(ln, t)
	var R := planet.radius
	var d: Vector3 = st["dir"]
	var fw: Vector3 = st["fwd"]
	var up := d
	fw = (fw - up * fw.dot(up)).normalized()
	var right := fw.cross(up).normalized()
	var L := float(deck["len"])
	var B := float(deck["beam"])
	var c := d * R
	var hb := CosmosWaters.wave_height(c + fw * L * 0.38)
	var hs := CosmosWaters.wave_height(c - fw * L * 0.38)
	var hp := CosmosWaters.wave_height(c - right * B * 0.42)
	var hr := CosmosWaters.wave_height(c + right * B * 0.42)
	var hm := CosmosWaters.wave_height(c)
	var heave := (hb + hs + hp + hr + hm * 2.0) / 6.0
	var damp := clampf(14.0 / L, 0.35, 1.2)   # (a big hull bridges the short waves)
	var pitch := atan2(hb - hs, L * 0.76) * damp
	var roll := atan2(hr - hp, B * 0.84) * damp
	var leg := int(st.get("leg", 0))
	var sailing := leg == 3 and not bool(st["moored"])
	_heel = move_toward(_heel, (0.045 if sailing and str(deck["kind"]) != "ferry" else 0.0), delta * 0.02)
	var bas := Basis.looking_at(fw, up)
	if has_meta("hover"):   # (riding over the waves: their swell felt a little; its heading eased - no snap - banked into its turns)
		var pt := float(get_meta("pt", -1e9))
		var dt := clampf(t - pt, 0.0, 0.25)
		var wr := 0.0
		if has_meta("fw") and absf(t - pt) < 1.0 and not bool(st["moored"]):
			var sw: Array = (load("res://scripts/world/sea/river_traffic.gd") as GDScript).call("steer", get_meta("fw"), fw, up, float(get_meta("wr", 0.0)), dt)
			fw = sw[0]
			wr = sw[1]
		set_meta("fw", fw)
		set_meta("wr", wr)
		set_meta("pt", t)
		right = fw.cross(up).normalized()
		var bank := clampf(-wr * absf(float(st.get("speed", 0.0))) / 9.8 * 0.6, -0.14, 0.14)
		bas = Basis.looking_at(fw, up) * Basis(Vector3.RIGHT, pitch * 0.35) * Basis(Vector3.BACK, roll * 0.35 + bank)
		var hv := float(deck.get("hover", 1.0))
		var crest := maxf(maxf(hb, hs), maxf(maxf(hp, hr), hm))
		transform = Transform3D(bas, up * (R + maxf(heave * 0.5, crest - hv + 0.15) + sin(t * 1.3 + float(int(ln.get("seed", 0)) % 13)) * 0.04))
	else:
		bas = bas * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll + _heel)
		transform = Transform3D(bas, up * (R + heave * 0.9))
	var sp := absf(float(st.get("speed", 0.0)))
	speed_k = clampf(sp / maxf(float(ln.get("cruise", 6.0)), 0.5), 0.0, 1.0)
	_run += sp * delta
	# The sail: set on the open sea (a boat's down while it drifts on its grounds), brailed up in harbour.
	var set_sail := sailing
	_sail.visible = set_sail and not has_meta("hover")
	_furled.visible = not set_sail and not has_meta("hover")
	for o: Array in _oars:   # (the oars: out and pulling in harbour and on the way out, shipped when moored)
		var pv: Node3D = o[0]
		var side: float = o[1]
		pv.visible = not bool(st["moored"])
		var stroke := sin(t * 2.6) * 0.16 * (1.0 if leg in [1, 2, 4] else 0.35)
		pv.rotation = Vector3(0, 0, -side * stroke)
	_lamps.visible = TownLamps.night_of(self) > 0.4
	# The wake: flat on the sea behind it, streaming as it goes.
	var wb := Basis.looking_at(fw, up)
	_wake.transform = Transform3D(wb * Basis.from_scale(Vector3(B, 1.0, L)), c + up * 0.3 - fw * L * 0.42)   # (its mesh in units of the beam across, the length along)
	_wake.set_instance_shader_parameter("speed_k", speed_k)
	_wake.set_instance_shader_parameter("run", _run / L)
	_wake.visible = speed_k > 0.02
	# Moored: its gangway down to the pier once it's in, up again before it sails.
	port = {}
	gang_side = 0.0
	if bool(st["moored"]) and not boat:
		var pi := int(st["port"])
		port = sea.port_rec(planet, pi)
		if not port.is_empty():
			var bi: int = ln["berth"][0 if pi == int(ln["a"]) else 1]
			var be: Dictionary = SeaPorts.plan(port)["berths"][bi]
			gang_side = -float(be["side"])
			var foot := Vector3(float(be["edge"]) - float(be["side"]) * 1.5, 0.0, float(be["z"]) + float(deck["gang_z"]))
			gang_end = transform.affine_inverse() * SeaPorts.to_world(port, R, foot)
	var want := 1.0 if gang_side != 0.0 and float(st.get("into", 0.0)) > 8.0 and float(st.get("left", 0.0)) > 10.0 else 0.0
	gang_k = move_toward(gang_k, want, delta * 0.6)
	_gang.visible = gang_k > 0.01
	if _gang.visible:
		var root := Vector3(float(deck["rail_x"]) * gang_side, rail_top(), float(deck["gang_z"]))
		var to := gang_end - root
		var span := Vector2(to.x * gang_side, to.y)
		var ang := atan2(span.y, span.x)
		var lift := lerpf(PI * 0.5, ang, gang_k)   # (swung down from upright)
		_gang.transform = Transform3D(Basis(Vector3.UP, 0.0 if gang_side > 0.0 else PI) * Basis(Vector3.BACK, lift) * Basis.from_scale(Vector3(span.length(), 1.0, 1.0)), root)
	# Spray at the bow when it's under way.
	_spray_t -= delta
	if sp > 2.2 and _spray_t <= 0.0 and sea and sea.cosmos and is_instance_valid(sea.cosmos.cam):
		_spray_t = lerpf(0.9, 0.35, speed_k)
		var bow: Vector3 = to_global(Vector3(0, 0.2, -L * 0.48))
		if bow.distance_to(sea.cosmos.cam.global_position) < 160.0 and DisplayServer.get_name() != "headless":
			Fx.spawn("water_spray", sea.cosmos.world, bow, 0.8 + speed_k * 0.8, Fx.basis_up(global_basis.y))


func moored() -> bool:
	return bool(st.get("moored", false))


func gang_down() -> bool:
	return gang_k > 0.99 and gang_side != 0.0


# --- Its deck (CosmosWalker) ----------------------------------------------------------------

## Over the rail on the gangway (down, on its side).
func _on_gang(l: Vector3) -> bool:
	if gang_k < 0.99 or gang_side == 0.0:
		return false
	return absf(l.z - float(deck["gang_z"])) < 0.7 and l.x * gang_side > float(deck["rail_x"]) - 0.08 and l.x * gang_side < absf(gang_end.x) + 0.8


## On the boarding steps up to the rail (either side).
func _on_steps(l: Vector3) -> bool:
	return deck.has("steps_x") and absf(l.z - float(deck["gang_z"])) < 0.6 and absf(l.x) > float(deck["steps_x"]) and absf(l.x) <= float(deck["rail_x"])


func rail_top() -> float:
	return float(deck["y"]) + float(deck["rail"])


func _inside(l: Vector3, m := 0.0) -> bool:
	var hw := SeaShipLook.deck_half(deck, l.z)
	return hw > 0.0 and absf(l.x) <= hw + m and l.z >= float(deck["z0"]) - m and l.z <= float(deck["z1"]) + m


func floor_y(l: Vector3) -> float:
	if _on_gang(l):
		var rx := float(deck["rail_x"])
		var k := clampf((l.x * gang_side - rx) / maxf(absf(gang_end.x) - rx, 0.3), 0.0, 1.0)
		return lerpf(rail_top(), gang_end.y, k)
	if _on_steps(l):
		var x0 := float(deck["steps_x"])
		return lerpf(float(deck["y"]), rail_top(), clampf((absf(l.x) - x0) / maxf(float(deck["rail_x"]) - 0.15 - x0, 0.2), 0.0, 1.0))
	if not _inside(l, 0.25):
		return -1000.0   # (over the side: nothing under you but the sea - CosmosSea lets you go)
	var cab: Array = deck.get("cabin", [])
	if not cab.is_empty():
		var mn: Vector3 = cab[0]
		var mx: Vector3 = cab[1]
		if l.x > mn.x and l.x < mx.x and l.z > mn.z and l.z < mx.z and l.y > mx.y - 0.4:
			return mx.y + 0.1   # (on the cabin's roof)
	return float(deck["y"])


func ceiling_y(_l: Vector3) -> float:
	return float(deck["y"]) + 60.0


func floorless(l: Vector3) -> bool:
	return not _on_gang(l) and not _on_steps(l) and not _inside(l, 0.25)


## `l` kept on its deck (`m` in from the bulwark) - out over the gangway when it's down; over
## the rail when you're up higher than it (a jump: overboard).
func confine(l: Vector3, m: float) -> Vector3:
	var rail := rail_top()
	var gz := float(deck["gang_z"])
	if _on_gang(l) or _on_steps(l):   # (on the steps, over the rail onto the gangway when it's down on that side)
		var lim := absf(gang_end.x) + 0.8 if gang_down() and l.x * gang_side > 0.0 else float(deck["rail_x"]) - m
		return Vector3(clampf(l.x, -lim, lim), l.y, clampf(l.z, gz - 0.42, gz + 0.42))
	if l.y > rail + 0.1 or not _inside(l, 0.6):
		return l
	var z := clampf(l.z, float(deck["z0"]) + m, float(deck["z1"]) - m)
	var hw := maxf(SeaShipLook.deck_half(deck, z) - m, 0.05)
	var x := clampf(l.x, -hw, hw)
	if deck.has("steps_x") and absf(l.z - gz) < 0.42:
		x = clampf(l.x, -(float(deck["rail_x"]) - m), float(deck["rail_x"]) - m)   # (onto the boarding steps)
	var out := Vector3(x, l.y, z)
	var cab: Array = deck.get("cabin", [])
	if not cab.is_empty() and l.y < (cab[1] as Vector3).y - 0.4:   # (the cabin: walked round)
		var mn: Vector3 = (cab[0] as Vector3) - Vector3(m, 0, m)
		var mx: Vector3 = (cab[1] as Vector3) + Vector3(m, 0, m)
		if out.x > mn.x and out.x < mx.x and out.z > mn.z and out.z < mx.z:
			var dl := [out.x - mn.x, mx.x - out.x, out.z - mn.z, mx.z - out.z]
			var k := 0
			for i in 4:
				if float(dl[i]) < float(dl[k]):
					k = i
			match k:
				0: out.x = mn.x
				1: out.x = mx.x
				2: out.z = mn.z
				3: out.z = mx.z
	return (load("res://scripts/world/life/vessel_crew.gd") as GDScript).call("push", self, out)   # (its crew solid on its deck)


## Its point on the deck nearest `l` (ship-local), the deck's height.
func on_deck(l: Vector3) -> Vector3:
	var z := clampf(l.z, float(deck["z0"]) + 0.5, float(deck["z1"]) - 0.5)
	var hw := maxf(SeaShipLook.deck_half(deck, z) - 0.5, 0.1)
	return Vector3(clampf(l.x, -hw, hw), float(deck["y"]), z)


## The camera's way blocked by its hull (below its deck) and its cabin: where, or INF.
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var inv := global_transform.affine_inverse()
	var a := inv * o
	var b := inv * (o + dir * limit)
	var best := INF
	var boxes := [AABB(Vector3(-float(deck["beam"]) * 0.45, -float(deck["draft"]), float(deck["z0"])), Vector3(float(deck["beam"]) * 0.9, float(deck["draft"]) + float(deck["y"]) - 0.1, float(deck["z1"]) - float(deck["z0"])))]
	var cab: Array = deck.get("cabin", [])
	if not cab.is_empty():
		boxes.append(AABB(cab[0], (cab[1] as Vector3) - (cab[0] as Vector3)).grow(0.2))
	for bx: AABB in boxes:
		if bx.has_point(a):
			continue
		var hit: Variant = bx.intersects_segment(a, b)
		if hit != null:
			best = minf(best, maxf(a.distance_to(hit) - 0.3, 0.1))
	return best
