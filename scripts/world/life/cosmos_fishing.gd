extends Node
## Fishing on foot: from a world's shore, a lake's or a river's bank, a town's canal, a quay or a pier, a ship's deck
## on the water. With a fishing rod (the item Fish.ROD - a town's market traders sell it) you aim at the water within
## REACH and click (the left click on foot: "Cast a line" at the crosshair): the automaton swings the rod (its clip
## fish_cast), the line arcs out and the float lands where you aimed. A while later (BITE_S, quicker at a higher
## fishing level) the float dips - click in time ("Strike") and it's hooked; then the fight: hold the left button to
## reel, let go to give line - keep the line's tension in its band (the bar under the crosshair: the band narrower
## for a strong fish), the fish's surges pulling it about; in the band you win line, too slack and it takes line back
## (a moray, a conger, a grouper, a lobster back into the rocks), too taut for too long and the line breaks. Landed:
## its reveal - the animal turning in a window (FishLook's model at its real size, AssetView), its name, its size
## and weight - and it's in your inventory ("fish:<id>") and your fishing log (Fish: the biggest of each, the
## experience and the level). What bites is Fish.pick's: by the water (sea, a river's mouth, a river, a lake, a
## canal), its depth under the float, how far the shore is, the climate (the latitude), the time of day, a lamp.
## Moving off, swimming, boarding, a click while it waits: the line reeled in.
## One node, a child of the Cosmos ("Fishing" - of(): made the first time it's asked for, after a hot reload too). The
## rod is gear of its own (build.gd GEAR "fishing_rod": held, never merged on - put in the automaton's hand here).
## No class_name (loaded by path - live code).

const Fish := preload("res://scripts/sim/fish.gd")
const LOOK := preload("res://scripts/world/looks/fish_look.gd")
const ASSET_VIEW := "res://scripts/ui/asset_view.gd"
const Characters := preload("res://scripts/world/models/android/characters.gd")
const REACH := 26.0           # m: the farthest cast (along the ground)
const REACH_MIN := 2.5
const STEP := 0.35            # m: the aim's march along the camera's ray
const LET_GO := 13.0 / 30.0   # s into fish_cast the line is let go (its mark "cast")
const FLY := 0.75             # s: the float's flight
const BITE_S := [4.0, 13.0]   # s: the wait for a bite (at level 0)
const WINDOW := 1.1           # s: the float down - strike in it
const STRAY := 1.3            # m: moved this far from where you cast - the line reeled in
const REVEAL_S := 7.0         # s: the catch's window up
const BAND_MID := 0.55        # the tension band's middle (0 slack .. 1 breaking)
const AIM_EVERY := 0.12       # s: the aim looked at again this often (the HUD asks ten times a second)
const FLOAT_SCALE := 1.8      # (the float drawn bigger than life: seen from the shore at twenty metres)

var cosmos: Node = null
var state := ""               # "" / cast / wait / bite / fight / reveal
var t := 0.0                  # s in this state
var planet: Node3D = null
var target := Vector3.ZERO    # planet-local: where the float sits (on the water)
var spot := Vector3.ZERO      # where you stood (planet-local, or the deck's own)
var spot_deck: Node3D = null
var water := {}               # the cast's water (water_at)
var species := ""
var size: Array = [0.0, 0.0]
var fight := {}
var tension := 0.4
var progress := 0.25
var over_t := 0.0             # s too taut
var surge := 0.0              # the fish's pull now (0..1)
var surge_t := 0.0
var bite_at := 0.0
var lvl := 0
var drive := {}               # (tests: {"reel": bool} - the button held)
var rng := RandomNumberGenerator.new()
var _aim_t := 0.0
var _aim: Dictionary = {}
var _rod: Node3D = null
var _rod_axis := Vector3.UP   # (the rod's own: along it, from the grip)
var _rod_len := 3.0
var _rod_task := -1
var _float: MeshInstance3D = null
var _line: MeshInstance3D = null
var _hud: CanvasLayer = null
var _bar: Control = null
var _reveal: Control = null


static func of(c: Node) -> Node:
	var n := c.get_node_or_null("Fishing")
	if n == null:
		n = load("res://scripts/world/life/cosmos_fishing.gd").new()
		n.name = "Fishing"
		n.cosmos = c
		c.add_child(n)
	return n


func _ready() -> void:
	rng.randomize()


# --- what a click does ------------------------------------------------------------------------------------------

## The left click's prompt here ([text, "fish:..."]) or [].
func prompt() -> Array:
	var w: Node3D = _walker()
	if w == null:
		return []
	match state:
		"cast", "wait":
			return ["Reel in", "fish:reel"]
		"bite":
			return ["Strike", "fish:strike"]
		"fight":
			return ["Reel", "fish:hold"]
		"reveal":
			return ["Keep it", "fish:keep"]
	if not has_rod() or not _can_cast(w):
		return []
	_aim_t -= get_process_delta_time()
	if _aim_t <= 0.0:
		_aim_t = AIM_EVERY
		_aim = aim()
		_rod_ensure()
	return [] if _aim.is_empty() else ["Cast a line", "fish:cast"]


func use(id: String) -> void:
	match id:
		"fish:cast":
			var a := _aim if not _aim.is_empty() else aim()
			if not a.is_empty():
				cast_at(a)
		"fish:reel":
			stop()
		"fish:strike":
			strike()
		"fish:keep":
			_end_reveal()


func has_rod() -> bool:
	var d: Object = CosmosGame.data
	return d != null and is_instance_valid(d) and int(d.count(Fish.ROD)) > 0


func _walker() -> Node3D:
	if cosmos == null or not is_instance_valid(cosmos):
		return null
	var w = cosmos.get("walker")
	return w if w != null and is_instance_valid(w) else null


func _can_cast(w: Node3D) -> bool:
	if bool(w.get("swimming")) or bool(w.get("diving")) or bool(w.get("climbing")) or bool(w.get("downed")) or bool(w.get("carrying")):
		return false
	if not bool(w.get("on_ground")) or w.get("planet") == null:
		return false
	var dk = w.get("deck")
	return dk == null or dk is SeaShip


# --- the water ----------------------------------------------------------------------------------------------------

## Where the camera's middle points on the water within reach: {"planet", "at" (planet-local, on the surface),
## "water" (water_at's)} - or {} (land, too far, nothing).
func aim() -> Dictionary:
	var w := _walker()
	if w == null:
		return {}
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return {}
	var c := get_viewport().get_visible_rect().size * 0.5
	return aim_ray(w.get("planet"), cam.project_ray_origin(c), cam.project_ray_normal(c), w.global_position)


## The ray from `o` along `dir` (global) marched over `pl` from beside `from` (the walker): the first thing it meets -
## water (within reach of `from`): {"planet", "at", "water"}; land, or nothing in reach: {}.
func aim_ray(pl: Node3D, o: Vector3, dir: Vector3, from: Vector3) -> Dictionary:
	if pl == null or not is_instance_valid(pl) or pl.get("shape") == null:
		return {}
	var s0 := maxf((from - o).dot(dir), 0.0)
	var up := (from - pl.global_position).normalized()
	var k := 0.0
	while k < REACH + 18.0:
		var p := o + dir * (s0 + k)
		k += STEP
		var hz := (p - from) - up * (p - from).dot(up)
		if hz.length() > REACH + 2.0:
			return {}
		var wt := water_at(pl, pl.to_local(p))
		if wt.is_empty():
			continue
		if str(wt.get("hit", "")) == "land":
			return {}
		var at: Vector3 = wt["surface"]
		var d := (pl.to_global(at) - from)
		d -= up * d.dot(up)
		if d.length() < REACH_MIN or d.length() > REACH:
			return {}
		return {"planet": pl, "at": at, "water": wt}
	return {}


## What's at planet-local point `lp` of world `pl`: {} (open air over it), {"hit": "land"} (it's in the ground), or
## the water it's in: {"hit": "water", "kind" (sea / estuary / river / lake / canal), "surface" (planet-local, on the
## water over it), "level", "depth" (m of water there), "d" (its direction)} - the sea's, a lake's or a river's
## (PlanetShape.water_level), a town's canal (its "wet" rects, at TownCanal's water). Frozen or lava: land.
func water_at(pl: Node3D, lp: Vector3) -> Dictionary:
	var sh = pl.get("shape")
	var R := float(pl.get("radius"))
	var d := lp.normalized()
	var alt := lp.length() - R
	# (a town's canal: its own still water, below the quays)
	var cn := _canal_at(pl, pl.to_global(lp))
	if not cn.is_empty():
		if float(cn["y"]) > TownPlaces.WATER_Y + 0.02:
			return {}
		if int(sh.sea) == 2:
			return {"hit": "land"}
		var surf: Vector3 = pl.to_local((cn["town"] as Node3D).to_global(Vector3(cn["x"], TownPlaces.WATER_Y, cn["z"])))
		return {"hit": "water", "kind": "canal", "surface": surf, "level": surf.length() - R, "depth": TownPlaces.WATER_Y - TownPlaces.BED_Y, "d": d}
	var g: float = sh.height(d)
	var wl: float = sh.water_level(d) if int(sh.sea) == 1 else -INF
	var top := maxf(g, wl)
	if alt > top:
		return {}
	if wl <= g + 0.25:
		return {"hit": "land"}
	var kind := "sea"
	var wt = sh.get("water")
	if wt != null:
		if wt.lake_at(d) >= 0 and absf(wl) > 0.01:
			kind = "lake"
		else:
			var rv: Dictionary = wt.river_at(d)
			if not rv.is_empty() and absf(float(rv.get("level", wl)) - wl) < 0.3:
				kind = "estuary" if wl < 3.0 else "river"
	return {"hit": "water", "kind": kind, "surface": d * (R + wl), "level": wl, "depth": wl - g, "d": d}


## Is global point `p` over a town's canal (its "wet" rects)? {"town", "x", "y", "z" (town-local)} or {}.
func _canal_at(pl: Node3D, p: Vector3) -> Dictionary:
	var towns: Dictionary = cosmos.get("_towns") if cosmos and cosmos.get("_towns") is Dictionary else {}
	for t in towns.get(pl, []):
		if t == null or not is_instance_valid(t) or (t.get("wet") as Array).is_empty():
			continue
		var l: Vector3 = (t as Node3D).to_local(p)
		var r := float((t.get("site") as Dictionary).get("r", 100.0))
		if absf(l.x) > r + 10.0 or absf(l.z) > r + 10.0 or absf(l.y) > 8.0:
			continue
		for rc: Rect2 in t.get("wet"):
			if rc.has_point(Vector2(l.x, l.z)):
				return {"town": t, "x": l.x, "y": l.y, "z": l.z}
	return {}


## The cast's water filled in: how far the shore is (m - dry ground round the float), its climate, the time of day,
## a lamp near (a town's, a ship's).
func describe(pl: Node3D, wt: Dictionary, deck := false) -> Dictionary:
	var out := wt.duplicate()
	var sh = pl.get("shape")
	var R := float(pl.get("radius"))
	var d: Vector3 = wt["d"]
	var lv := float(wt["level"])
	var shore := 40.0
	if str(wt["kind"]) == "canal":
		shore = 2.0
	else:
		var tan := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var bit := d.cross(tan)
		for r: float in [3.0, 6.0, 10.0, 15.0, 22.0, 32.0]:
			var found := false
			for a in 8:
				var ang := TAU * a / 8.0
				var q := (d * R + (tan * cos(ang) + bit * sin(ang)) * r).normalized()
				if float(sh.height(q)) >= lv - 0.3:
					found = true
					break
			if found:
				shore = r
				break
	out["shore"] = shore
	out["climate"] = Fish.climate_at(d)
	var sun := _sun_elev(pl, d)
	out["night"] = sun < -0.06
	out["dusk"] = sun >= -0.12 and sun < 0.18
	out["lamp"] = deck or str(wt["kind"]) == "canal" or _near_town(pl, pl.to_global(d * R), 60.0)
	return out


func _sun_elev(pl: Node3D, d: Vector3) -> float:
	var st = cosmos.get("star") if cosmos else null
	if st == null or not is_instance_valid(st):
		return 1.0
	var up: Vector3 = pl.global_transform.basis * d
	return up.normalized().dot(((st as Node3D).global_position - pl.global_position).normalized())


func _near_town(pl: Node3D, p: Vector3, pad: float) -> bool:
	var towns: Dictionary = cosmos.get("_towns") if cosmos and cosmos.get("_towns") is Dictionary else {}
	for t in towns.get(pl, []):
		if t != null and is_instance_valid(t):
			var l: Vector3 = (t as Node3D).to_local(p)
			var r := float((t.get("site") as Dictionary).get("r", 100.0))
			if absf(l.x) < r + pad and absf(l.z) < r + pad and absf(l.y) < 60.0:
				return true
	return false


# --- the cast, the bite, the fight ------------------------------------------------------------------------------

## A cast to aim `a` (aim()'s): the swing, then the float flies out.
func cast_at(a: Dictionary) -> void:
	var w := _walker()
	if w == null or a.is_empty():
		return
	planet = a["planet"]
	target = a["at"]
	var dk = w.get("deck")
	spot_deck = dk if dk is Node3D else null
	spot = spot_deck.to_local(w.global_position) if spot_deck else planet.to_local(w.global_position)
	water = describe(planet, a["water"], spot_deck != null)
	lvl = Fish.level(CosmosGame.data)
	state = "cast"
	t = 0.0
	species = ""
	# (turned to face the water)
	var up: Vector3 = (w.global_position - planet.global_position).normalized()
	var to: Vector3 = planet.to_global(target) - w.global_position
	to -= up * to.dot(up)
	if to.length() > 0.1:
		w.set("facing", to.normalized())
	w.set_meta("pose_clip", "fish_cast")
	_rod_ensure()
	_show_gear(true)
	Sfx.play("skill/whoosh", -10.0, 0.15)


## The click while it bites: hooked - the fight begins. (Else: nothing.)
func strike() -> void:
	if state != "bite":
		return
	if species == "":
		species = Fish.pick(water, rng, lvl)
	if species == "":
		stop()
		return
	size = Fish.roll_size(species, rng)
	fight = Fish.fight_of(species, float(size[1]), lvl)
	state = "fight"
	t = 0.0
	tension = BAND_MID
	progress = 0.3
	over_t = 0.0
	surge = 0.0
	surge_t = 0.4
	var w := _walker()
	if w:
		w.set_meta("pose_clip", "fish_reel")
	_hud_show(true)


## The line reeled in (or lost): back to standing.
func stop() -> void:
	state = ""
	t = 0.0
	var w := _walker()
	if w and w.has_meta("pose_clip"):
		w.remove_meta("pose_clip")
	_show_gear(false)
	_hud_show(false)


## Landed: into the inventory and the log, and the reveal.
func land() -> Dictionary:
	var data: Object = CosmosGame.data
	var sp := species
	var res := {}
	if data != null:
		data.add_item(Fish.item_of(sp), 1)
		res = Fish.note_catch(data, sp, float(size[0]), float(size[1]))
		GameLog.post("Caught a %s (%s) - %s" % [str(Fish.SPECIES[sp]["name"]), str(Fish.SPECIES[sp]["en"]).to_lower(), Fish.size_text(sp, float(size[0]), float(size[1]))], "loot")
		if bool(res.get("level_up", false)):
			Sfx.play("skill/levelup", -6.0)
	var w := _walker()
	if w and planet and is_instance_valid(planet):
		_splash(planet.to_global(target), 1.0)
	stop()
	state = "reveal"
	t = 0.0
	_show_reveal(sp, float(size[0]), float(size[1]), res)
	return res


func _lost(why: String) -> void:
	var hud = cosmos.get("hud") if cosmos else null
	if hud:
		hud.flash(why, 2.5)
	stop()


func _process(dt: float) -> void:
	if state == "":
		if _rod and _rod.visible:
			_show_gear(false)
		return
	t += dt
	if state == "reveal":
		if t > REVEAL_S:
			_end_reveal()
		return
	var w := _walker()
	if w == null or planet == null or not is_instance_valid(planet) or not _can_cast(w) or w.get("planet") != planet:
		stop()
		return
	var dk = w.get("deck")
	if (dk if dk is Node3D else null) != spot_deck or (spot_deck and not is_instance_valid(spot_deck)):
		stop()
		return
	var here: Vector3 = spot_deck.to_local(w.global_position) if spot_deck else planet.to_local(w.global_position)
	if here.distance_to(spot) > STRAY:
		stop()
		return
	if planet.to_global(target).distance_to(w.global_position) > REACH + 14.0:
		_lost("The line ran out")
		return
	match state:
		"cast":
			if t >= LET_GO + FLY:
				state = "wait"
				t = 0.0
				bite_at = rng.randf_range(BITE_S[0], BITE_S[1]) * (1.0 - 0.045 * lvl)
				w.set_meta("pose_clip", "fish_wait")
				_splash(planet.to_global(target), 0.35)
				Sfx.play("skill/land", -20.0, 0.3)
		"wait":
			if t >= bite_at:
				species = Fish.pick(water, rng, lvl)
				if species == "":
					bite_at = t + 30.0   # (nothing lives here: no bite)
				else:
					state = "bite"
					t = 0.0
					_splash(planet.to_global(target), 0.4)
		"bite":
			if t > WINDOW + 0.03 * lvl:
				state = "wait"   # (it took the bait and went: another, a while later)
				t = 0.0
				species = ""
				bite_at = rng.randf_range(BITE_S[0], BITE_S[1]) * (1.0 - 0.045 * lvl)
		"fight":
			_fight_step(dt, bool(drive.get("reel", false)) or (drive.is_empty() and Input.is_action_pressed("attack")))
	if state != "" and state != "reveal":
		_draw_gear()


## The fight a frame: the button held (`reel`) pulls the tension up, let go it falls; the fish's surges pull it up
## and about; in the band the line comes in, slack it goes out (into the rocks: faster), taut too long - it breaks.
func _fight_step(dt: float, reel: bool) -> void:
	var pull := float(fight.get("pull", 0.4))
	surge_t -= dt
	if surge_t <= 0.0:
		surge = rng.randf_range(0.4, 1.0) * pull if surge <= 0.05 else 0.0
		surge_t = rng.randf_range(0.35, 0.8) if surge > 0.0 else rng.randf_range(0.5, 1.8) * (1.2 - pull * 0.5)
	tension += (0.85 if reel else -0.75) * dt
	tension += surge * 1.1 * dt
	tension = clampf(tension, 0.0, 1.0)
	var half := float(fight.get("zone", 0.3)) * 0.5
	var long := float(fight.get("time", 6.0))
	if absf(tension - BAND_MID) <= half:
		progress += dt / long
	elif tension > BAND_MID:
		progress += dt / long * 0.35
	else:
		progress -= dt / long * (0.55 + pull * 0.6) * (1.7 if bool(fight.get("rocks", false)) else 1.0)
	over_t = over_t + dt if tension >= 0.97 else maxf(0.0, over_t - dt * 0.5)
	if over_t > float(fight.get("snap", 1.0)):
		_lost("The line broke")
		return
	if progress <= 0.0:
		_lost("Into the rocks - it got away" if bool(fight.get("rocks", false)) else "It got away")
		return
	if progress >= 1.0:
		land()
		return
	if _bar:
		_bar.queue_redraw()


# --- the gear: the rod, the line, the float -----------------------------------------------------------------------

## The rod's model made (on a worker the first time: Characters.ensure) and put in.
func _rod_ensure() -> void:
	if _rod != null:
		return
	if not Characters.ready("fishing_rod"):
		if _rod_task < 0:
			_rod_task = WorkerThreadPool.add_task(func(): Characters.ensure("fishing_rod"), false, "Fishing: the rod")
			return
		if not WorkerThreadPool.is_task_completed(_rod_task):
			return
		WorkerThreadPool.wait_for_task_completion(_rod_task)
		_rod_task = -1
	var ps := Characters.scene("fishing_rod")
	if ps == null:
		return
	_rod = ps.instantiate()
	_rod.name = "Rod"
	_rod.top_level = true
	_rod.visible = false
	add_child(_rod)
	# (its length's way in its own space: the farthest of its mesh's box from the grip)
	var box := AABB()
	var first := true
	for mi in _rod.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var lo := box.position
	var hi := box.end
	var best := Vector3.UP
	var bl := 0.0
	for ax in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		for sg in [1.0, -1.0]:
			var v: Vector3 = ax * sg
			var far := maxf(hi.dot(v), lo.dot(v))
			if far > bl:
				bl = far
				best = v
	_rod_axis = best
	_rod_len = bl


func _show_gear(on: bool) -> void:
	if on:
		_rod_ensure()
		if _float == null:
			_float = MeshInstance3D.new()
			_float.name = "Float"
			_float.mesh = LOOK.float_mesh()
			_float.top_level = true
			_float.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_float)
		if _line == null:
			_line = MeshInstance3D.new()
			_line.name = "Line"
			_line.mesh = ImmediateMesh.new()
			_line.top_level = true
			_line.material_override = LOOK.line_material()
			_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_line)
	if _rod:
		_rod.visible = on
	if _float:
		_float.visible = on and state != "cast"
	if _line:
		_line.visible = on
		if not on:
			(_line.mesh as ImmediateMesh).clear_surfaces()


## The rod in the right hand, pointing out over the water (swung back and over in the cast), the line from its tip to
## the float - slack while it waits, taut in the fight - and the float bobbing (down in a bite, pulled about in the
## fight).
func _draw_gear() -> void:
	var w := _walker()
	if w == null:
		return
	var up: Vector3 = (w.global_position - planet.global_position).normalized()
	var fwd: Vector3 = w.get("facing")
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var side := fwd.cross(up).normalized()
	var hand := w.global_position + up * 1.05 + fwd * 0.4 - side * 0.17
	var sk := w.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk:
		var bi := sk.find_bone("hand.R")
		if bi >= 0:
			hand = sk.global_transform * sk.get_bone_global_pose(bi).origin
	# (the rod's pitch: up at 40 degrees waiting, higher in the fight; in the cast back over the shoulder, then out)
	var pitch := 38.0
	match state:
		"cast":
			var k := clampf(t / LET_GO, 0.0, 1.0)
			pitch = lerpf(38.0, 125.0, smoothstep(0.0, 0.55, k)) if k < 0.62 else lerpf(125.0, 22.0, smoothstep(0.62, 1.0, k))
			if t > LET_GO:
				pitch = lerpf(22.0, 38.0, clampf((t - LET_GO) / 0.6, 0.0, 1.0))
		"fight":
			pitch = 55.0 + 10.0 * surge
		"bite":
			pitch = 42.0
	var dir := (fwd * cos(deg_to_rad(pitch)) + up * sin(deg_to_rad(pitch))).normalized()
	var tip := hand + dir * _rod_len * 0.98
	if _rod:
		var q := Quaternion(_rod_axis, dir)
		_rod.global_transform = Transform3D(Basis(q), hand - dir * 0.08)
		tip = _rod.global_transform * (_rod_axis * _rod_len)
	# The float: flying out in the cast, then on the water.
	var on_water := planet.to_global(target)
	var fpos := on_water
	match state:
		"cast":
			var k := clampf((t - LET_GO) / FLY, 0.0, 1.0)
			fpos = tip.lerp(on_water, k) + up * (sin(PI * k) * 3.5 * clampf(tip.distance_to(on_water) / 15.0, 0.4, 1.2))
		"wait":
			fpos = on_water + up * (0.012 * sin(t * 2.1))
		"bite":
			fpos = on_water - up * (0.09 + 0.05 * sin(t * 26.0)) * smoothstep(0.0, 0.08, t)
		"fight":
			var near := w.global_position + fwd * 2.0
			near = planet.to_global(planet.to_local(near).normalized() * (float(planet.get("radius")) + float(water.get("level", 0.0))))
			fpos = on_water.lerp(near, clampf(progress, 0.0, 1.0) * 0.85) + side * sin(t * 3.1) * 0.6 * float(fight.get("pull", 0.3)) - up * 0.05
	if _float:
		_float.visible = state != "cast" or t > LET_GO
		_float.global_transform = Transform3D(Basis.looking_at(fwd, up).scaled(Vector3.ONE * FLOAT_SCALE), fpos)
	if _line:
		var im := _line.mesh as ImmediateMesh
		im.clear_surfaces()
		if state != "cast" or t > LET_GO:
			_line.global_transform = Transform3D.IDENTITY
			var a := tip
			var b := fpos + up * 0.12
			var dist := a.distance_to(b)
			var sag := dist * (0.08 if state in ["wait", "bite"] else (0.012 if state == "fight" else 0.02))
			im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
			for i in 25:
				var u := i / 24.0
				im.surface_add_vertex(a.lerp(b, u) - up * sag * 4.0 * u * (1.0 - u))
			im.surface_end()


func _splash(at: Vector3, k: float) -> void:
	var w := _walker()
	if w and w.has_method("_splash") and planet:
		w.call("_splash", at, (at - planet.global_position).normalized(), k)


# --- the HUD: the tension bar, the catch ------------------------------------------------------------------------

func _layer() -> CanvasLayer:
	if _hud == null:
		_hud = CanvasLayer.new()
		_hud.name = "FishHud"
		_hud.layer = 3
		add_child(_hud)
	return _hud


func _hud_show(on: bool) -> void:
	if on and _bar == null:
		_bar = Control.new()
		_bar.name = "Tension"
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bar.draw.connect(_draw_bar)
		_layer().add_child(_bar)
	if _bar:
		_bar.visible = on
		_bar.queue_redraw()


## The bar: the tension's band (narrower for a stronger fish) on the line's whole range, the breaking end in red,
## the tension's needle, and under it how much of the line is in.
func _draw_bar() -> void:
	if state != "fight":
		return
	var vs := _bar.size
	var W := minf(560.0, vs.x * 0.42)
	var r := Rect2(Vector2((vs.x - W) * 0.5, vs.y * 0.72), Vector2(W, 26))
	_bar.draw_rect(r.grow(3), Color(NeonTheme.BG, 0.9))
	var half := float(fight.get("zone", 0.3)) * 0.5
	var z0 := r.position.x + r.size.x * (BAND_MID - half)
	var z1 := r.position.x + r.size.x * (BAND_MID + half)
	_bar.draw_rect(Rect2(Vector2(z0, r.position.y), Vector2(z1 - z0, r.size.y)), Color(NeonTheme.INFO, 0.45))
	_bar.draw_rect(Rect2(Vector2(r.position.x + r.size.x * 0.9, r.position.y), Vector2(r.size.x * 0.1, r.size.y)), Color(0.9, 0.18, 0.1, 0.55 + 0.4 * clampf(over_t, 0.0, 1.0)))
	_bar.draw_rect(r, Color(NeonTheme.CYAN, 0.8), false, 2.0)
	var nx := r.position.x + r.size.x * tension
	_bar.draw_line(Vector2(nx, r.position.y - 7), Vector2(nx, r.end.y + 7), NeonTheme.PINK, 4.0)
	var pr := Rect2(Vector2(r.position.x, r.end.y + 12), Vector2(r.size.x, 8))
	_bar.draw_rect(pr, Color(NeonTheme.BG, 0.9))
	_bar.draw_rect(Rect2(pr.position, Vector2(pr.size.x * clampf(progress, 0.0, 1.0), pr.size.y)), NeonTheme.CYAN)
	_bar.draw_rect(pr, Color(NeonTheme.CYAN, 0.6), false, 1.0)


## The catch's window: the animal turning (its model at its real size - a shark of metres framed the same as a crab
## of centimetres), its Greek name, its English and Latin names, its size and weight, what it is to your log.
func _show_reveal(sp: String, L: float, kg: float, res: Dictionary) -> void:
	if _reveal:
		_reveal.queue_free()
	var s: Dictionary = Fish.SPECIES[sp]
	var panel := PanelContainer.new()
	panel.name = "Catch"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UI.panel_style(NeonTheme.CYAN))
	panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	panel.custom_minimum_size = Vector2(460, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var mg := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mg.add_theme_constant_override("margin_" + side, 16)
	mg.add_child(box)
	panel.add_child(mg)
	var view: Control = load(ASSET_VIEW).new()
	view.custom_minimum_size = Vector2(428, 250)
	box.add_child(view)
	box.add_child(UI.label(str(s["name"]), 30, NeonTheme.HEAD))
	box.add_child(UI.label("%s  ·  %s" % [str(s["en"]), str(s["sci"])], 16, UI.TEXT_DIM))
	box.add_child(UI.label(Fish.size_text(sp, L, kg), 22, Color.WHITE))
	var tags: Array = [Fish.rarity_word(sp)]
	if bool(res.get("new", false)):
		tags.append("New to your log")
	elif bool(res.get("best", false)):
		tags.append("Your biggest yet")
	if bool(res.get("level_up", false)):
		tags.append("Fishing level %d" % Fish.level(CosmosGame.data))
	box.add_child(UI.label("  ·  ".join(tags), 16, NeonTheme.INFO))
	_layer().add_child(panel)
	panel.position = Vector2(panel.get_viewport_rect().size.x - 520, panel.get_viewport_rect().size.y * 0.5 - 230)
	_reveal = panel
	# (the model: its real size - a shark of metres framed as a crab of centimetres is; its side to you as it turns)
	var model := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.rotation_degrees.y = 90.0
	model.add_child(mi)
	_view_put(view, model)
	_fish_mesh_async(mi, sp, L, rng.randi())   # (its cages made on a worker: the reveal opens, the fish fills in)


## `mi`'s mesh: the fish `sp` of length `L` built on a worker (its quad cages meshed there), put in once done.
func _fish_mesh_async(mi: MeshInstance3D, sp: String, L: float, seed: int) -> void:
	var out: Array = []
	var tid := WorkerThreadPool.add_task(func() -> void:
		out.append(LOOK.build(seed, {"species": sp, "length": L})), false, "fish look")
	while not WorkerThreadPool.is_task_completed(tid):
		if not is_inside_tree():
			break
		await get_tree().process_frame
	if not WorkerThreadPool.is_task_completed(tid):
		Jobs.adopt(tid)   # (left the tree first: let go, not waited for - it writes only into `out`)
		return
	WorkerThreadPool.wait_for_task_completion(tid)
	if not out.is_empty() and is_instance_valid(mi):
		mi.mesh = LOOK.mesh_from(out[0])


## A model put in an AssetView by hand (its own pivot, framed by its box).
func _view_put(view: Control, model: Node3D) -> void:
	var pivot := view.get("_pivot") as Node3D
	if pivot == null:
		return
	pivot.add_child(model)
	view.set("_model", model)
	view.set("kind", "fish")
	view.get_script().call("_frame", view.get("_cam"), model, "three_quarter", 428.0 / 250.0)


func _end_reveal() -> void:
	if _reveal:
		_reveal.queue_free()
		_reveal = null
	if state == "reveal":
		state = ""


func _exit_tree() -> void:
	if _rod_task >= 0:
		Jobs.adopt(_rod_task)   # (let go, not waited for: it fills the characters' own cache)
		_rod_task = -1
	var w := _walker()
	if w and w.has_meta("pose_clip"):
		w.remove_meta("pose_clip")
