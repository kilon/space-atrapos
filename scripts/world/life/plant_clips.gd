extends RefCounted
## The plants' "wind" clips played by the game (2026-12-11, animation-control track B). The Animation editor's plant rigs
## (plant_rig.gd: ids "plant_<species>") hold a looping "wind" clip; whatever the user keys and saves there
## (art/plant_<species>_3d/clips/wind.tres - the game's, or a mod's) plays in the game. A species with no saved clip keeps
## the shader's own sway (flora.gdshaderinc), which IS the default clip (the generated default was made from it), so
## nothing looks different until an edit.
## How: the game draws thousands of plants as instanced meshes, so no skeleton per plant. The clip is baked, once a species,
## on a worker: the rig posed at each of F frames of the loop, the skinned vertices' displacement averaged by height (W
## bins up the plant) - one small half-float texture for all species (W x (F + 1) rows a species: `atlas`). A game mesh
## carries its species' row in UV.y (row x ROW_K + the sway height: `pack`, made at CosmosFlora.design); the shader reads
## the displacement at (height, game time + the plant's own phase) and scales it by the weather's wind. The impostor and
## the species without a clip keep the procedural sway. The branches' own bones are averaged by height: an edit to one
## bone moves its share of the plant at those heights.
## - `tick(planet)` (CosmosWeatherFx, each frame - nearly free): looks at the planet's species, bakes (a worker) what has a
##   saved clip and changed (CreatureClips polls the files: a saved clip reaches the running game within seconds), sets the
##   atlas on the planet's flora materials. Planets entered after a script reload get the rows in their meshes (a planet's
##   meshes already built keep UV.y as it was: the procedural sway there till it's left).
## No class_name: load by path. State is static (the script reloads live).

const CC_PATH := "res://scripts/world/life/creature_clips.gd"
const PR_PATH := "res://scripts/world/life/plant_rig.gd"
const K := 256.0        # UV.y = row x K + the sway height (the shader's ROW_K)
const W := 32           # height bins (CLIP_W)
const F := 90           # frames of the loop (CLIP_F): a block has F + 1 rows (the last = the first: the sampler blends across the loop)
const BLOCK := F + 1
const ROWS := 40        # species rows the atlas and the shader's clip_hl have (row 0: none)
const POLL_MS := 1000

static var _data := PackedByteArray()   # the atlas: W x (ROWS x BLOCK) half-float RGBA
static var _tex: ImageTexture
static var _hl := PackedVector2Array()   # per row: [profile height (m), loop (s)] (loop 0: no clip)
static var _baked := {}      # design -> clip stamp baked
static var _task := -1
static var _task_for := ""
static var _task_stamp := 0
static var _result := {}     # (the worker's)
static var _next_ms := 0
static var _version := 0     # what the atlas was changed to (a material compares)


static func row_of(design: String) -> int:
	var i: int = (CosmosFlora.KIND_OF.keys() as Array).find(design)
	return i + 1 if i >= 0 and i + 1 < ROWS else 0


## `sp` (a CosmosFlora species): its game meshes' UV.y given the species' row (once).
static func pack(sp: Dictionary) -> void:
	var row := row_of(str(sp.get("design", "")))
	if row <= 0 or sp.get("clip_row", 0) == row:
		return
	sp["clip_row"] = row
	var off := float(row) * K
	if sp.has("arrays"):
		sp["arrays"] = _shift(sp["arrays"], off)
	if sp.has("lods"):
		for e: Array in sp["lods"]:
			e[0] = _shift(e[0], off)


static func _shift(arr: Array, off: float) -> Array:
	var u: Variant = arr[Mesh.ARRAY_TEX_UV]
	if u == null:
		return arr
	var uv: PackedVector2Array = (u as PackedVector2Array).duplicate()
	for i in uv.size():
		uv[i].y += off
	var a := arr.duplicate()
	a[Mesh.ARRAY_TEX_UV] = uv
	return a


## A packed UV.y: [row, sway height].
static func unpack(y: float) -> Vector2:
	var row := floorf(y / K + 0.0001)
	return Vector2(row, y - row * K)


## The clip `anim` (null: the species' generated default) of `species` baked: {h, len, rows: PackedFloat32Array (BLOCK x W x 3
## displacements, m, at the breeze the clip was made at), n (bones)}. {} when it has no rig. Safe on a worker.
static func bake(species: String, anim: Animation = null) -> Dictionary:
	var PR: GDScript = load(PR_PATH)
	var d: Dictionary = PR.build(species)
	if d.is_empty():
		return {}
	var bones: Array = d["bones"]
	if anim == null:
		anim = PR.wind_clip(bones, float(d["stiff"]), float(d["sway"]))
	var n := bones.size()
	var names := PackedStringArray()
	var gr: Array = []
	var loc: Array = []
	var trk: Array = []
	for i in n:
		var b: Dictionary = bones[i]
		names.append(str(b["name"]))
		var g := Transform3D(PR._basis_along((b["tail"] as Vector3) - (b["head"] as Vector3)), b["head"])
		gr.append(g)
		var pr := int(b["parent"])
		loc.append((gr[pr] as Transform3D).affine_inverse() * g if pr >= 0 else g)
		trk.append(anim.find_track(NodePath("%s:%s" % [PR.RIG_PATH, b["name"]]), Animation.TYPE_ROTATION_3D))
	var arrs: Array = (PR.skinned_mesh(d["ecm"], names) as ArrayMesh).surface_get_arrays(0)
	var vs: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
	var bi: PackedInt32Array = arrs[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = arrs[Mesh.ARRAY_WEIGHTS]
	var h := maxf(float(d["h"]), 0.1)
	var length := maxf(anim.length, 0.2)
	var stride := maxi(1, vs.size() / 1500)
	var rows := PackedFloat32Array()
	rows.resize(BLOCK * W * 3)
	var binof := PackedInt32Array()
	for v in range(0, vs.size(), stride):
		binof.append(roundi(clampf(vs[v].y / h, 0.0, 1.0) * (W - 1)))
	for f in F:
		var t := float(f) / F * length
		var glob: Array = []
		var skin: Array = []
		for i in n:
			var q: Basis = (loc[i] as Transform3D).basis
			if int(trk[i]) >= 0:
				q = Basis(anim.rotation_track_interpolate(trk[i], t))
			var tr := Transform3D(q, (loc[i] as Transform3D).origin)
			var pr := int((bones[i] as Dictionary)["parent"])
			glob.append((glob[pr] as Transform3D) * tr if pr >= 0 else tr)
			skin.append((glob[i] as Transform3D) * (gr[i] as Transform3D).affine_inverse())
		var sums := PackedVector3Array()
		sums.resize(W)
		var cnt := PackedInt32Array()
		cnt.resize(W)
		var j := 0
		for v in range(0, vs.size(), stride):
			var p := vs[v]
			var q := Vector3.ZERO
			for k in 4:
				var w := bw[v * 4 + k]
				if w > 0.0:
					q += (skin[bi[v * 4 + k]] as Transform3D) * p * w
			var bn := binof[j]
			j += 1
			sums[bn] += q - p
			cnt[bn] += 1
		var last := Vector3.ZERO
		for bn in W:
			if cnt[bn] > 0:
				last = sums[bn] / cnt[bn]
			var o := (f * W + bn) * 3
			rows[o] = last.x
			rows[o + 1] = last.y
			rows[o + 2] = last.z
	for i in W * 3:
		rows[F * W * 3 + i] = rows[i]   # (the loop's end = its start)
	return {"h": h, "len": length, "rows": rows, "n": n}


# --- the atlas the game's materials read ------------------------------------------------------------------------

static func _ensure() -> void:
	if _data.is_empty():
		_data.resize(W * ROWS * BLOCK * 8)
		_hl.resize(ROWS)
		_tex = ImageTexture.create_from_image(Image.create_from_data(W, ROWS * BLOCK, false, Image.FORMAT_RGBAH, _data))


static func _put(design: String, prof: Dictionary) -> void:
	_ensure()
	var row := row_of(design)
	if row <= 0:
		return
	var base := (row - 1) * BLOCK * W * 8
	var has := not prof.is_empty()
	var rows: PackedFloat32Array = prof["rows"] if has else PackedFloat32Array()
	for i in BLOCK * W:
		for c in 3:
			_data.encode_half(base + i * 8 + c * 2, rows[i * 3 + c] if has else 0.0)
		_data.encode_half(base + i * 8 + 6, 0.0)
	_hl[row] = Vector2(float(prof["h"]), float(prof["len"])) if has else Vector2.ZERO
	_tex.update(Image.create_from_data(W, ROWS * BLOCK, false, Image.FORMAT_RGBAH, _data))
	_version += 1


## The atlas (a texture) and its per-row heights / loops, as the shader wants them.
static func atlas() -> ImageTexture:
	_ensure()
	return _tex


static func rows_hl() -> PackedVector2Array:
	_ensure()
	return _hl


## The baked displacement (x, y, z) of `design`'s row at frame `f`, bin `b` (what the shader samples; tests).
static func sample(design: String, f: int, b: int) -> Vector3:
	_ensure()
	var row := row_of(design)
	var o := ((row - 1) * BLOCK + f) * W * 8 + b * 8
	return Vector3(_data.decode_half(o), _data.decode_half(o + 2), _data.decode_half(o + 4))


static func version() -> int:
	return _version


## Bake `design`'s saved wind clip now and put it in the atlas (the worker's way, here and waited for: tests, the first sight).
static func bake_now(design: String) -> bool:
	var CC: GDScript = load(CC_PATH)
	var id := "plant_" + design
	var a: Variant = CC.saved(id).get("wind")
	if not (a is Animation):
		_baked.erase(design)
		_put(design, {})
		return false
	_put(design, bake(design, a))
	_baked[design] = CC.stamp(id)
	return true


## Each frame from the weather (CosmosWeatherFx._sway): `planet`'s species with a saved wind clip baked (one on a worker at a
## time), the atlas on its flora materials. Looks at the files once a second.
static func tick(planet: Node) -> void:
	var now := Time.get_ticks_msec()
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			if _result.has("h"):
				_put(_task_for, _result)
				_baked[_task_for] = _task_stamp
			_result = {}
		return
	if planet == null:
		return
	_retrofit(planet, now)
	if now < _next_ms:
		return
	_next_ms = now + POLL_MS
	var CC: GDScript = load(CC_PATH)
	var flora: Array = planet.get("flora") if planet.get("flora") != null else []
	for sp: Dictionary in flora:
		var design := str(sp.get("design", ""))
		if row_of(design) <= 0:
			continue
		var id := "plant_" + design
		var a: Variant = CC.saved(id).get("wind")
		var stamp: int = CC.stamp(id) if a is Animation else -1
		if stamp == int(_baked.get(design, -1)):
			continue
		if a is Animation:
			_task_for = design
			_task_stamp = stamp
			_result = {}
			var anim: Animation = a
			_task = WorkerThreadPool.add_task(func() -> void: _result = bake(design, anim), false, "plant clip " + design)
			return
		_baked.erase(design)
		_put(design, {})   # (its saved clip gone: the procedural sway again)
	for key in ["_flora_mat", "_leaf_mat"]:
		var m: Variant = planet.get(key)
		if m is ShaderMaterial and (m as ShaderMaterial).get_shader_parameter("clip_tex") != atlas():
			(m as ShaderMaterial).set_shader_parameter("clip_tex", atlas())
		if m is ShaderMaterial and (m as ShaderMaterial).get_meta("clip_v", -1) != _version:
			(m as ShaderMaterial).set_shader_parameter("clip_hl", rows_hl())
			(m as ShaderMaterial).set_meta("clip_v", _version)


## A planet built before the rows existed (or before a species had its clip) has meshes whose UV.y carries no row: the
## procedural sway whatever the atlas holds. For a species with a saved wind clip the planet's existing meshes get their row
## put in place - one mesh every 0.25 s (read, shifted, put back), so a saved clip reaches the plants you stand among.
## Progress in the planet's meta "pc_fix" ({design: meshes done}); nothing for a planet whose meshes carry their rows.
static func _retrofit(planet: Node, now: int) -> void:
	if now < int(planet.get_meta("pc_fix_ms", 0)):
		return
	var flora: Array = planet.get("flora") if planet.get("flora") != null else []
	var lods: Array = planet.get("_flora_lods") if planet.get("_flora_lods") != null else []
	var meshes: Array = planet.get("_flora_meshes") if planet.get("_flora_meshes") != null else []
	if flora.is_empty() or lods.size() < flora.size():
		return
	var CC: GDScript = load(CC_PATH)
	var done: Dictionary = planet.get_meta("pc_fix", {})
	for i in flora.size():
		var sp: Dictionary = flora[i]
		var design := str(sp.get("design", ""))
		var row := row_of(design)
		if row <= 0 or int(sp.get("clip_row", 0)) == row or int(done.get(design, 0)) < 0:
			continue
		if not (CC.saved("plant_" + design).get("wind") is Animation):
			continue
		var list: Array = []   # (this species' meshes: its lods, else its one)
		for e: Array in lods[i]:
			list.append(e[0])
		if list.is_empty() and i < meshes.size() and meshes[i] is ArrayMesh:
			list.append(meshes[i])
		var k := int(done.get(design, 0))
		if k >= list.size():
			done[design] = -1
			planet.set_meta("pc_fix", done)
			continue
		_fix_mesh(list[k], float(row) * K)
		done[design] = k + 1
		planet.set_meta("pc_fix", done)
		planet.set_meta("pc_fix_ms", now + 250)
		return


static func _fix_mesh(m: ArrayMesh, off: float) -> void:
	if m == null or m.get_surface_count() == 0:
		return
	var arr := _shift(m.surface_get_arrays(0), off)
	var mat := m.surface_get_material(0)
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, FloraLods.FMT if arr[Mesh.ARRAY_CUSTOM0] != null else 0)
	if mat != null:
		m.surface_set_material(0, mat)
