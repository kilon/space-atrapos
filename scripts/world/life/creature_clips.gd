extends RefCounted
## The clips the game plays for its creatures (2026-12-11, animation-control track A). The Animation editor's creature rigs
## (creature_rig.gd: ids "creature_<species>", "monster_<kind>", "sea_<fish>", "sky_<whale>") hold clips; whatever the user
## keys and saves there (art/<id>_3d/clips/<clip>.tres - the game's, or a mod's) plays in the game. A creature with no saved
## clip keeps moving by the game's own code, which IS the default clip (the generated defaults were made from that very
## code - `clip()` gives them back, for the editor and the tests), so nothing looks different until an edit.
## - `clip(id, name)` the saved clip, else the generated default; `saved(id)` the saved ones {name: Animation} ({} - none).
## - A saved file changed on disk (or saved by the editor: Stage3D.forget_clips) is noticed within ~2 s (`stamp(id)` counts
##   the reloads) - the running game plays the new one, no restart.
## - `apply(creature, delta, v)` after CosmosCreature._gait: the pivots (legs, knees, head, tail, wings, tentacles) turned to
##   the clip's bone poses; `apply_skeleton(creature, delta, v)` the fox's / mammoth's Skeleton3D posed from the clip;
##   `motion(id)` {amp, speed}: how much the saved clips move and how fast, against the defaults - for what a shader moves
##   (the dragonfly's and manta's wings, monsters, sea and sky creatures).
## Nothing here per frame but dictionary lookups and a few Quaternion samples of creatures that have an edited clip.
## No class_name: load by path. No member variables (static state only: the script reloads live).

const CR_PATH := "res://scripts/world/life/creature_rig.gd"
const RIG_PATH := "Rig/Skeleton3D"
const POLL_MS := 2000

static var _saved := {}      # id -> {name: Animation}
static var _stamp := {}      # id -> reload count
static var _mtime := {}      # id -> newest modified time of its clip files
static var _next := {}       # id -> next time (ms) its files are looked at
static var _defaults := {}   # id -> {name: Animation} (generated)
static var _info := {}       # id -> {bones, hints, plain, index {name: i}, rb [Basis]}
static var _motion := {}     # id/name -> [stamp, {amp, speed}]


static func _cr() -> GDScript:
	return load(CR_PATH)


## The clips saved for `id` ({name: Animation}), looked at again every POLL_MS for changed files.
static func saved(id: String) -> Dictionary:
	var now := Time.get_ticks_msec()
	if not _saved.has(id) or now >= int(_next.get(id, 0)):
		_next[id] = now + POLL_MS
		var m := _newest(id)
		if not _saved.has(id) or m != int(_mtime.get(id, -1)):
			if _saved.has(id):
				Stage3D.forget_clips(id)   # (the files listed and loaded again)
				_stamp[id] = int(_stamp.get(id, 0)) + 1
				_motion.clear()
			_mtime[id] = m
			_saved[id] = Stage3D.custom_clips(id)
		elif not is_same(Stage3D.custom_clips(id), _saved[id]):   # (the editor saved: forget_clips made a new set)
			_saved[id] = Stage3D.custom_clips(id)
			_stamp[id] = int(_stamp.get(id, 0)) + 1
			_motion.clear()
	return _saved[id]


## How many times `id`'s saved clips were reloaded (what a cache of something made from them compares).
static func stamp(id: String) -> int:
	saved(id)
	return int(_stamp.get(id, 0))


static func has_saved(id: String) -> bool:
	return not saved(id).is_empty()


## Forget what was read for `id` (tests; the editor's save): read again at the next ask.
static func refresh(id: String) -> void:
	_saved.erase(id)
	_motion.clear()
	_stamp[id] = int(_stamp.get(id, 0)) + 1
	Stage3D.forget_clips(id)


static func _newest(id: String) -> int:
	var files := Stage3D.clip_files(id)
	var m := 0
	for n in files:
		var f := FileAccess.open(str(files[n]), FileAccess.READ)
		m += int(FileAccess.get_modified_time(str(files[n]))) + (int(f.get_length()) if f else 0)
	return m + files.size() * 7


## The rig's facts (bones, hints) of creature `id` - built once (an ECurve model: a hitch the first time an edited clip
## plays; a creature with no saved clip never asks).
static func info(id: String) -> Dictionary:
	if not _info.has(id):
		var CR := _cr()
		var d: Dictionary = CR.build(id)
		var out := {}
		if not d.is_empty():
			var bones: Array = d["bones"]
			var plain := bool((d["ecm"]["rig"] as Dictionary).get("plain", false))
			var index := {}
			var rb := []
			for i in bones.size():
				index[str(bones[i]["name"])] = i
				rb.append(CR._rest_basis(bones[i], plain))
			out = {"bones": bones, "hints": d["hints"], "plain": plain, "index": index, "rb": rb}
		_info[id] = out
	return _info[id]


## Clip `name` of `id`: the saved one, else the generated default (null when the creature has no such clip).
static func clip(id: String, name: String) -> Animation:
	var s := saved(id)
	if s.has(name):
		return s[name]
	if not _defaults.has(id):
		var d := info(id)
		_defaults[id] = _cr().clips(d["bones"], d["hints"]) if not d.is_empty() else {}
	return _defaults[id].get(name)


## The turn of bone `i` of `id` at time `t` of `anim` track `track` (a world-frame turn relative to the parent's, as the
## editor's clips are made: key = rest_local * (rb^-1 * q * rb)  =>  q = rb_parent * key * rb^-1). Identity when not keyed.
static func turn(id: String, i: int, anim: Animation, track: int, t: float) -> Quaternion:
	if track < 0:
		return Quaternion.IDENTITY
	var d := info(id)
	var rbs: Array = d["rb"]
	var p := int((d["bones"] as Array)[i]["parent"])
	var rbp: Basis = rbs[p] if p >= 0 else Basis()
	var key: Quaternion = anim.rotation_track_interpolate(track, t)
	return (rbp * Basis(key) * (rbs[i] as Basis).inverse()).get_rotation_quaternion()


static func _track(anim: Animation, bone: String, type: int) -> int:
	return anim.find_track(NodePath("%s:%s" % [RIG_PATH, bone]), type)


static func _wrap(t: float, length: float) -> float:
	return fposmod(t, maxf(length, 0.01))


## The nominal stride rate (rad/s) a creature's walk / run clip was made at (CreatureRig.gait at that speed).
static func _nominal(h: Dictionary, name: String) -> float:
	var v := float(h.get("walk", 1.0)) if name == "walk" else float(h.get("run", 2.0))
	return maxf(float(_cr().gait(h, v)["rate"]), 0.5)


# --- the pivots of a CosmosCreature (the kit: legs, knees, head, tail, wings, tentacles) --------------------------------

## What drives which pivot: [{node, bone, rest: Basis, group}] for creature `c`, made once (a meta; again when the saved
## clips are reloaded or the pivots replaced - a restyle).
static func _map(c: Node3D, id: String) -> Array:
	var legs: Array = c.get("_legs")
	var wings: Array = c.get("_wings")
	var key := "%d:%d:%d" % [stamp(id), legs.size(), wings.size()]
	var m: Dictionary = c.get_meta("clip_map", {})
	if m.get("key", "") == key:
		return m["list"]
	var d := info(id)
	var list: Array = []
	if not d.is_empty():
		var bones: Array = d["bones"]
		var find := func(role: String, side: float, idx: int, k: int) -> int:
			for i in bones.size():
				var b: Dictionary = bones[i]
				if str(b["role"]) == role and int(b["k"]) == k and int(b["idx"]) == idx and (side == 0.0 or float(b["side"]) == side):
					return i
			return -1
		for n in legs.size():
			var l: Array = legs[n]
			var side := -1.0 if n % 2 == 0 else 1.0
			var piv := l[0] as Node3D
			if not is_instance_valid(piv):
				continue
			var i0: int = find.call("leg", side, n / 2, 0)
			if i0 >= 0:
				list.append({"node": piv, "bone": i0, "rest": Basis.from_euler(Vector3(0, 0, piv.rotation.z)), "group": "loco"})
			if l.size() > 2 and l[2] != null:
				var i1: int = find.call("leg", side, n / 2, 1)
				if i1 >= 0:
					list.append({"node": l[2], "bone": i1, "rest": Basis(), "group": "loco"})
		var one := func(node: Variant, role: String, group: String, side: float, idx: int) -> void:
			if node == null or not is_instance_valid(node):
				return
			var i: int = find.call(role, side, idx, 0)
			if i >= 0:
				list.append({"node": node, "bone": i, "rest": Basis(), "group": group})
		one.call(c.get("_head"), "head", "loco", 0.0, 0)
		one.call(c.get("_tail"), "tail", "loco", 0.0, 0)
		var seen := {}
		for w: Array in wings:
			var s := float(w[1])
			var n: int = int(seen.get(s, 0))
			seen[s] = n + 1
			one.call(w[0], "wing", "wing", s, n)
		var tents: Array = c.get("_tentacles")
		for n in tents.size():
			one.call((tents[n] as Array)[0], "tentacle", "tent", 0.0, n)
	c.set_meta("clip_map", {"key": key, "list": list})
	return list


## Turns `c`'s pivots to the saved clips' poses (call after CosmosCreature._gait: it still keeps the phase, the body's bob,
## the head's reach). A creature with no saved clip: nothing (one lookup).
static func apply(c: Node3D, delta: float, v: float) -> void:
	var kind: Dictionary = c.get("kind")
	var id: String = c.get_meta("clip_id", "")
	if id == "":
		id = "creature_" + str(kind.get("id", ""))
		c.set_meta("clip_id", id)
	if saved(id).is_empty():
		return
	var list := _map(c, id)
	if list.is_empty():
		return
	var d := info(id)
	var bones: Array = d["bones"]
	var h: Dictionary = d["hints"]
	var moving := v > 0.05 and not (c.get("_legs") as Array).is_empty()
	# the weight of the stride against standing, eased (no snap between a walk and a stand)
	var w := lerpf(float(c.get_meta("clip_w", 0.0)), 1.0 if moving else 0.0, minf(1.0, delta * 8.0))
	c.set_meta("clip_w", w)
	var gname := "run" if v > (float(h.get("walk", 1.0)) + float(h.get("run", 2.0))) * 0.5 else "walk"
	var loco: Animation = clip(id, gname) if w > 0.02 else null
	var idle: Animation = clip(id, "idle") if w < 0.98 else null
	var ti := float(c.get_meta("clip_ti", 0.0)) + delta
	c.set_meta("clip_ti", ti)
	var tl := 0.0
	if loco != null:
		tl = _wrap(float(c.get("_phase")) / _nominal(h, gname), loco.length)
	var fly_clip: Animation = null
	if float(c.get("_alt")) > 0.5 or float(kind.get("alt", 0.0)) > 0.0:
		fly_clip = clip(id, "fly")
	var tw := float(c.get_meta("clip_tw", 0.0)) + delta
	c.set_meta("clip_tw", tw)
	for e: Dictionary in list:
		var i: int = e["bone"]
		var nm := str(bones[i]["name"])
		var q := Quaternion.IDENTITY
		if str(e["group"]) == "wing" and fly_clip != null:
			q = turn(id, i, fly_clip, _track(fly_clip, nm, Animation.TYPE_ROTATION_3D), _wrap(tw, fly_clip.length))
		else:
			if idle != null:
				q = turn(id, i, idle, _track(idle, nm, Animation.TYPE_ROTATION_3D), _wrap(ti, idle.length))
			if loco != null:
				var ql := turn(id, i, loco, _track(loco, nm, Animation.TYPE_ROTATION_3D), tl)
				q = ql if idle == null else q.slerp(ql, w)
		(e["node"] as Node3D).basis = Basis(q) * (e["rest"] as Basis)


# --- the fox's and the mammoth's own skeleton ------------------------------------------------------------------------

## Poses creature `c`'s Skeleton3D from the saved walk / run / idle (call after its Rig.step - which keeps its state: the
## phase, the leaps, the acts). A saved clip is whole poses (the editor records the Rig's own).
static func apply_skeleton(c: Node3D, delta: float, v: float) -> void:
	var rig: Variant = c.get("_rig")
	if rig == null:
		return
	var kind: Dictionary = c.get("kind")
	var id: String = c.get_meta("clip_id", "")
	if id == "":
		id = "creature_" + str(kind.get("id", ""))
		c.set_meta("clip_id", id)
	var s := saved(id)
	if s.is_empty():
		return
	var pounce: Variant = rig.get("pounce")
	if pounce != null and float(pounce) >= 0.0:
		return   # (a fox leaping: its own code)
	var sk: Skeleton3D = rig.get("sk")
	if sk == null:
		return
	var gname := "idle"
	if v > 0.2:
		var g: Vector3 = rig.gait
		gname = "run" if (g.z > 0.5 or (g.y + g.z > 0.5 and str(kind.get("model", "")) == "fox")) else "walk"
	var anim: Animation = s.get(gname)
	if anim == null:
		return
	var t := 0.0
	if gname == "idle":
		t = _wrap(float(c.get_meta("clip_ti", 0.0)) + delta, anim.length)
		c.set_meta("clip_ti", t)
	else:
		t = float(rig.phase) * anim.length
	var key := "%d:%s" % [stamp(id), gname]
	var m: Dictionary = c.get_meta("clip_sk", {})
	if m.get("key", "") != key:
		var tracks: Array = []
		for ti in anim.get_track_count():
			var bi := sk.find_bone(str(anim.track_get_path(ti)).get_slice(":", 1))
			if bi >= 0:
				tracks.append([bi, ti, anim.track_get_type(ti)])
		m = {"key": key, "tracks": tracks}
		c.set_meta("clip_sk", m)
	for e: Array in m["tracks"]:
		if e[2] == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(e[0], anim.rotation_track_interpolate(e[1], t))
		elif e[2] == Animation.TYPE_POSITION_3D:
			sk.set_bone_pose_position(e[0], anim.position_track_interpolate(e[1], t))


# --- what a shader moves: monsters, sea and sky creatures, the flyers' wings -----------------------------------------------

## How the saved clips move against the generated defaults, for what the game draws by a shader (it can't pose bones):
## {amp: the clip's swing (summed rotation angles) over the default's, speed: the default's length over the saved one's}
## of clip `name` ("" - the first of fly / swim / sway / slither / glide / idle that's saved). {amp 1, speed 1} when nothing
## is saved. Cached per reload.
static func motion(id: String, name := "") -> Dictionary:
	var s := saved(id)
	var out := {"amp": 1.0, "speed": 1.0}
	if s.is_empty():
		return out
	var ck := id + "/" + name
	var cached: Array = _motion.get(ck, [])
	if not cached.is_empty() and cached[0] == stamp(id):
		return cached[1]
	var pick := name
	if pick == "":
		for n in ["fly", "swim", "sway", "slither", "glide", "idle"]:
			if s.has(n):
				pick = n
				break
	if s.has(pick):
		var d := info(id)
		var def: Animation = (_cr().clips(d["bones"], d["hints"]) as Dictionary).get(pick) if not d.is_empty() else null
		if def != null:
			var a := _swing(s[pick])
			var b := _swing(def)
			out["amp"] = clampf(a / b, 0.0, 4.0) if b > 1e-4 else (1.0 if a < 1e-4 else 2.0)
			out["speed"] = clampf(def.length / maxf((s[pick] as Animation).length, 0.05), 0.1, 6.0)
	_motion[ck] = [stamp(id), out]
	return out


## The sum over a clip's rotation tracks of the largest angle a key is turned from the track's first.
static func _swing(a: Animation) -> float:
	var total := 0.0
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var n := a.track_get_key_count(t)
		if n < 2:
			continue
		var first: Quaternion = a.track_get_key_value(t, 0)
		var worst := 0.0
		for k in n:
			worst = maxf(worst, first.angle_to(a.track_get_key_value(t, k)))
		total += worst
	return total
