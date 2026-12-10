@abstract
extends "res://scripts/editor/mesh/curve/ct_solids.gd"
## CurveTools 3/11 - every model an ECurve object: solids that aren't yet made of edges converted, a piece a frame.
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

# --- every model an ECurve object: solids that aren't yet made of edges converted -------------------

## The most edges a converted solid may have (more: it stays a mesh - a character's faceted body).
const MAX_CONVERT_EDGES := 600   # (traced edges; the sharp mesh edges before tracing: 8 times this)
## The furthest a converted solid's surface may stray from what it was made from, in metres (and 2% of its size).
const MAX_DEV_M := 0.003


## Parts `ps` that aren't ECurve objects yet (plain meshes - an imported or older model, a game model)
## queued to be made ones: each in its turn on a worker - its edges traced (EdgeNet.trace), each a curve,
## an even mesh of quads made between them and readied for editing - then put in its place. A part with
## no edges to trace stays a mesh (said so).
func convert_parts(ps: Array, batch := {}) -> void:
	ps = ps.filter(func(x): return not (is_instance_valid(x) and x is Node and (x as Node).has_meta("morpheas_part")))   # (a generator's parts: plain meshes, made solids only when asked)
	ps = ps.filter(func(x): return not (x is MeshInstance3D and _all_ink(x)))   # (a character's ink shells: never drawn - not made solids)
	ps = ps.filter(func(x): return not ed.is_mesh_object(x))   # (mesh objects: edited as meshes - made solids only when asked, make_ecurve)
	var q: Array = get_meta("convert_queue", [])
	if not _converting():
		set_meta("convert_done", 0)   # (a new batch: counted from here, for the progress bar)
	if not batch.is_empty():
		# (when all of them are done: what to do - store the object as an ECurve object; nothing to
		# convert - stored as one already: nothing stored again)
		batch["parts"] = ps.filter(func(x): return x is MeshInstance3D and is_instance_valid(x) and not (x as Node).has_meta("curve_solid"))
		if not (batch["parts"] as Array).is_empty():
			var bs: Array = get_meta("convert_batches", [])
			bs.append(batch)
			set_meta("convert_batches", bs)
	for p in ps:
		if p is MeshInstance3D and is_instance_valid(p) and not (p as Node).has_meta("curve_solid") and (p as MeshInstance3D).mesh != null and not (p as Node).has_meta("ecurve_failed") and not p in q:
			q.append(p)
	set_meta("convert_queue", q)


## How the conversion's going: {name (the solid being made), stage, frac (0..1 of it), index, total} -
## {} when nothing's being converted.
func convert_progress() -> Dictionary:
	var q: Array = get_meta("convert_queue", [])
	if not _converting():
		return {}
	var done := int(get_meta("convert_done", 0))
	var later := q.size() + (get_meta("convert_running", []) as Array).size() + (get_meta("convert_ready", []) as Array).size()
	if has_meta("convert_reveal"):
		var rv: Dictionary = get_meta("convert_reveal")
		var nf := int(rv.get("n", 1))
		return {"name": str((rv["p"] as Node).name) if is_instance_valid(rv["p"]) else "", "stage": "face %d of %d" % [mini(int(rv["shown"]), nf), nf],
			"frac": 0.9 + 0.1 * clampf(float(rv["shown"]) / maxf(1.0, nf), 0.0, 1.0), "index": done, "total": done + later + 1, "at_once": (get_meta("convert_running", []) as Array).size()}
	var out := {"name": "", "stage": "waiting", "frac": 0.0, "index": done, "total": done + later, "at_once": (get_meta("convert_running", []) as Array).size()}
	if has_meta("convert_job"):
		var j: Array = get_meta("convert_job")
		var h: Array = j[1]
		out["name"] = str((j[2] as Node).name) if is_instance_valid(j[2]) else ""
		out["frac"] = float(h[1]) if h.size() > 1 else 0.0
		out["stage"] = str(h[2]) if h.size() > 2 else ""
		if j.size() > 3 and str(j[3]) == "split":
			out["stage"] = "finding its pieces"
	return out


## (while a solid's converted) Its edges, as soon as they're traced, drawn over it in the view - orange
## lines, seen through it - so the work shows step by step; gone when it's done.
func _convert_preview(j: Array) -> void:
	var h: Array = j[1]
	var p = j[2]
	if h.size() < 4 or h[3] == null or not (p is MeshInstance3D) or not is_instance_valid(p) or ed.model == null or ed.model.get_parent() == null:
		return
	var made := int(h[4]) if h.size() > 4 else 0
	var mi := _convert_preview_node(p)
	if mi == null:
		return
	if mi.get_meta("made", -1) != made or (mi.get_meta("for") if mi.has_meta("for") else null) != h:
		mi.set_meta("made", made)
		mi.set_meta("for", h)
		mi.mesh = _edge_lines_mesh(h[3], made)
	ed.view.request()


## The preview's node (made once, over part `p`).
func _convert_preview_node(p: MeshInstance3D) -> MeshInstance3D:
	var mi: MeshInstance3D = get_meta("convert_preview") if has_meta("convert_preview") and is_instance_valid(get_meta("convert_preview")) else null
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "ConvertPreview"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ed.model.get_parent().add_child(mi)
		set_meta("convert_preview", mi)
	mi.global_transform = p.global_transform
	return mi


static func _preview_mat(col: Color, through: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = through
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if col.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.albedo_color = col
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


## The traced edges as lines: the first `made` (made curves already) bright, the rest faint.
func _edge_lines_mesh(traced: Array, made: int) -> ArrayMesh:
	var m := ArrayMesh.new()
	for part in 2:
		var v := PackedVector3Array()
		for i in traced.size():
			if (i < made) != (part == 0):
				continue
			var pts: PackedVector3Array = traced[i][0]
			for k in pts.size() - 1:
				v.append(pts[k])
				v.append(pts[k + 1])
			if bool(traced[i][1]) and pts.size() > 2:
				v.append(pts[pts.size() - 1])
				v.append(pts[0])
		if v.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
		m.surface_set_material(m.get_surface_count() - 1, _preview_mat(Color(PICKED_PT_COL, 1.0) if part == 0 else Color(1, 1, 1, 0.35), true))
	return m


## (revealing a converted solid) Its first `shown` faces drawn over it, with all its edges.
func _convert_preview_faces(rv: Dictionary) -> void:
	var p = rv["p"]
	if not (p is MeshInstance3D) or not is_instance_valid(p):
		return
	var mi := _convert_preview_node(p)
	if not rv.has("mat"):
		# (made once: every face's triangles, each with its face's number - the shader shows the first
		# `shown` of them; each frame after that sets one number, nothing rebuilt)
		var r: Dictionary = rv["r"]
		var v: PackedVector3Array = r["v"]
		var t: PackedInt32Array = r["t"]
		var fo: PackedInt32Array = r["face_of"]
		var tv := PackedVector3Array()
		var uv := PackedVector2Array()
		tv.resize(fo.size() * 3)
		uv.resize(fo.size() * 3)
		for ti in fo.size():
			for j in 3:
				tv[ti * 3 + j] = v[t[ti * 3 + j]]
				uv[ti * 3 + j] = Vector2(fo[ti] + 0.5, 0.0)
		var h: Array = rv["h"]
		var m := _edge_lines_mesh(h[3] if h.size() > 3 and h[3] != null else [], 1 << 30)
		var mat := ShaderMaterial.new()
		mat.shader = _reveal_shader()
		mat.set_shader_parameter("col", Color(PICKED_PT_COL, 0.45))
		if not tv.is_empty():
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = tv
			arr[Mesh.ARRAY_TEX_UV] = uv
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			m.surface_set_material(m.get_surface_count() - 1, mat)
		mi.mesh = m
		rv["mat"] = mat
	(rv["mat"] as ShaderMaterial).set_shader_parameter("shown", float(rv["shown"]))
	ed.view.request()


static var _reveal_sh: Shader = null

## The face reveal's shader: a see-through tint on the faces numbered under `shown`, the rest not drawn.
static func _reveal_shader() -> Shader:
	if _reveal_sh == null:
		_reveal_sh = Shader.new()
		_reveal_sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, blend_mix, depth_draw_never;\nuniform vec4 col : source_color;\nuniform float shown = 0.0;\nvarying float face;\nvoid vertex() { face = UV.x; }\nvoid fragment() {\n\tif (face > shown) { discard; }\n\tALBEDO = col.rgb;\n\tALPHA = col.a;\n}\n"
	return _reveal_sh


func _convert_preview_clear() -> void:
	if has_meta("convert_preview"):
		var mi = get_meta("convert_preview")
		if is_instance_valid(mi):
			(mi as Node).queue_free()
		remove_meta("convert_preview")
		if ed and ed.view:
			ed.view.request()


## (on a worker) A mesh's separate pieces (`surfaces`: its surfaces' arrays): triangles of one surface
## (one material) joined through shared points (by place) are one piece; a triangle doubled back to back (a two-sided face) kept once.
## [piece: [per surface: its arrays (only that piece's triangles and points; [] - none there)]], or []
## when it's all one piece.
static func _split_islands(EN: GDScript, surfaces: Array) -> Array:
	var uf := {}
	var root_of := func(k):
		var r = k
		while uf[r] != r:
			uf[r] = uf[uf[r]]
			r = uf[r]
		return r
	var tri_keys := []   # per surface: [keys of each triangle]
	var seen := {}
	var keep := []   # per surface: PackedByteArray - the triangle kept
	for si in surfaces.size():
		var a: Array = surfaces[si]
		var tk := []
		var kp := PackedByteArray()
		if a.is_empty():
			tri_keys.append(tk)
			keep.append(kp)
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		kp.resize(ix.size() / 3)
		for t in range(0, ix.size(), 3):
			# (a point's place and its surface: a piece never spans two materials - each solid keeps its own)
			var ks := [[si, EN.key(v[ix[t]])], [si, EN.key(v[ix[t + 1]])], [si, EN.key(v[ix[t + 2]])]]
			tk.append(ks)
			var sk := ks.duplicate()
			sk.sort()
			var dk := hash(sk)
			if seen.has(dk) or ks[0] == ks[1] or ks[1] == ks[2] or ks[0] == ks[2]:
				continue   # (back to back with one kept, or no area)
			seen[dk] = true
			kp[t / 3] = 1
			for k in ks:
				if not uf.has(k):
					uf[k] = k
			var r0 = root_of.call(ks[0])
			for jj in [1, 2]:
				var rj = root_of.call(ks[jj])
				if rj != r0:
					uf[rj] = r0
		tri_keys.append(tk)
		keep.append(kp)
	var piece_of := {}   # root -> piece index
	for si in surfaces.size():
		for ti in (tri_keys[si] as Array).size():
			if keep[si][ti] == 1:
				var r = root_of.call(tri_keys[si][ti][0])
				if not piece_of.has(r):
					piece_of[r] = piece_of.size()
	if piece_of.size() <= 1:
		return []
	var out := []
	for k in piece_of.size():
		var per := []
		for si in surfaces.size():
			per.append([])
		out.append(per)
	for si in surfaces.size():
		var a: Array = surfaces[si]
		if a.is_empty():
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nv := v.size()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(nv))
		var tris_of := {}   # piece -> [triangle indices]
		for ti in (tri_keys[si] as Array).size():
			if keep[si][ti] == 0:
				continue
			var pc: int = piece_of[root_of.call(tri_keys[si][ti][0])]
			if not tris_of.has(pc):
				tris_of[pc] = PackedInt32Array()
			tris_of[pc].append(ti)
		for pc in tris_of:
			var remap := {}
			var order := PackedInt32Array()
			var nix := PackedInt32Array()
			for ti in (tris_of[pc] as PackedInt32Array):
				for j in 3:
					var vi := ix[ti * 3 + j]
					if not remap.has(vi):
						remap[vi] = order.size()
						order.append(vi)
					nix.append(remap[vi])
			var na := []
			na.resize(Mesh.ARRAY_MAX)
			for at in Mesh.ARRAY_MAX:
				if at == Mesh.ARRAY_INDEX or a[at] == null:
					continue
				var arr = a[at]
				var per_v: int = arr.size() / maxi(nv, 1) if nv > 0 else 0
				if per_v <= 0 or arr.size() != per_v * nv:
					continue
				var dst = arr.duplicate()
				dst.resize(order.size() * per_v)
				for i in order.size():
					for c in per_v:
						dst[i * per_v + c] = arr[order[i] * per_v + c]
				na[at] = dst
			na[Mesh.ARRAY_INDEX] = nix
			out[pc][si] = na
	return out


## (worker) Each piece's mesh made there ({pieces, bones} from _group_pieces; "meshes" added): putting
## dozens of them in on the editor's thread was a 30 ms frame.
static func _piece_meshes(gp: Dictionary) -> Dictionary:
	var ms := []
	for per in gp["pieces"]:
		ms.append(_piece_mesh(per))
	gp["meshes"] = ms
	return gp


## A piece's arrays (one a surface; [] - none there) as a mesh, its surfaces in order, no materials yet.
static func _piece_mesh(per: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for arr: Array in per:
		if arr.is_empty():
			continue
		var flags := 0
		var w = arr[Mesh.ARRAY_WEIGHTS]
		var vv = arr[Mesh.ARRAY_VERTEX]
		if w != null and vv != null and (w as PackedFloat32Array).size() == (vv as PackedVector3Array).size() * 8:
			flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	return m


## (on a worker) A part's pieces (_split_islands) joined into as few solids as make sense: the pieces of
## one material that move with the same bone (most of their weight on it) one solid - a hand's fingers,
## a boot's buckles - up to GROUP_TRIS triangles a solid (an ECurve object that big is slow to reshape).
## {"pieces": [as _split_islands], "bones": [per piece: its bone's index in the skin, -1: none]}.
const GROUP_TRIS := 6000
const REGION_TRIS := 20000


## A character's body region by a bone's name: Head, Torso, Arm L / R, Leg L / R, Weapon ("" - not a character's).
static func region_of(bone: String) -> String:
	var b := bone.to_lower().replace("_", " ").replace(".", " ").replace("-", " ")
	if b == "":
		return ""
	var side := ""
	var w := b.split(" ", false)
	if not w.is_empty() and w[w.size() - 1] in ["l", "left"]:
		side = " L"
	elif not w.is_empty() and w[w.size() - 1] in ["r", "right"]:
		side = " R"
	for k in ["gun", "rifle", "bow", "axe", "spear", "sword", "weapon", "shield"]:
		if b.contains(k):
			return "Weapon"
	for k in ["head", "neck", "jaw", "skull", "crest", "helm", "eye", "tooth", "teeth", "ear", "brow", "mouth"]:
		if b.contains(k):
			return "Head"
	if side != "":
		for k in ["thigh", "shin", "foot", "toe", "leg", "knee", "calf", "ankle", "heel"]:
			if b.contains(k):
				return "Leg" + side
		return "Arm" + side   # (a side's upper arm, forearm, hand, fingers, pauldron, shoulder...)
	return "Torso"


static func _group_pieces(pieces: Array, bone_names: Array = []) -> Dictionary:
	if pieces.is_empty():
		return {"pieces": [], "bones": [], "regions": []}
	var groups := {}   # [surface, bone] -> [[piece indices], triangles]
	var order := []
	for k in pieces.size():
		var per: Array = pieces[k]
		var si := -1
		for s2 in per.size():
			if not (per[s2] as Array).is_empty():
				si = s2
				break
		if si < 0:
			continue
		var a: Array = per[si]
		var bone := -1
		var bo = a[Mesh.ARRAY_BONES]
		var wt = a[Mesh.ARRAY_WEIGHTS]
		var vv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if bo != null and wt != null and vv.size() > 0 and (bo as PackedInt32Array).size() == (wt as PackedFloat32Array).size():
			var per_v: int = (bo as PackedInt32Array).size() / vv.size()
			var sum := {}
			for i in (bo as PackedInt32Array).size():
				var w: float = wt[i]
				if w > 0.0:
					sum[bo[i]] = float(sum.get(bo[i], 0.0)) + w
			var best := 0.0
			for b in sum:
				if float(sum[b]) > best:
					best = sum[b]
					bone = int(b)
			if per_v <= 0:
				bone = -1
		var tris: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		# (a character's: its pieces of one material in one body region one solid - the head's gold, the left
		# arm's armour - not one a bone; anything else: a bone's)
		var region := region_of(str(bone_names[bone])) if bone >= 0 and bone < bone_names.size() else ""
		var gk: Array = [si, region] if region != "" else [si, bone]
		var cap := REGION_TRIS if region != "" else GROUP_TRIS
		if groups.has(gk) and int(groups[gk][1]) + tris > cap:
			groups[[si, bone, order.size()]] = groups[gk]   # (full: kept under another key, a new one started)
			groups.erase(gk)
		if not groups.has(gk):
			groups[gk] = [[], 0, si, bone, region]
			order.append(groups[gk])
		groups[gk][0].append(k)
		groups[gk][1] = int(groups[gk][1]) + tris
	var out := []
	var bones := []
	var regions := []
	for g in order:
		var ks: Array = g[0]
		var si: int = g[2]
		var per := []
		for s2 in (pieces[ks[0]] as Array).size():
			per.append([])
		per[si] = _join_arrays(ks.map(func(k): return pieces[k][si]))
		out.append(per)
		bones.append(int(g[3]))
		regions.append(str(g[4]))
	return {"pieces": out, "bones": bones, "regions": regions}


## (on a worker) Surfaces' arrays (same format) made one: their points one after another, their
## triangles renumbered.
static func _join_arrays(list: Array) -> Array:
	if list.size() == 1:
		return list[0]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var nv := 0
	var ix := PackedInt32Array()
	for a: Array in list:
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for at in Mesh.ARRAY_MAX:
			if at == Mesh.ARRAY_INDEX or a[at] == null:
				continue
			if out[at] == null:
				out[at] = a[at].duplicate()
			else:
				out[at].append_array(a[at])
		for q in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
			ix.append(q + nv)
		nv += v.size()
	out[Mesh.ARRAY_INDEX] = ix
	return out


## A solid's name from what it is: the bone it moves with ("upper_arm.L" -> "Upper arm L"), else its
## material's name, else its part's - with a number when the collection has one of that name already.
static func _piece_name(bone: String, mat_name: String, fallback: String, taken: Dictionary) -> String:
	var base := ""
	var b := bone
	for pre in ["DEF-", "DEF_", "ORG-", "MCH-", "mixamorig:", "Bone_", "AUT_", "MIN_"]:
		if b.begins_with(pre):
			b = b.substr(pre.length())
	if b != "":
		base = b.replace("_", " ").replace(".", " ").replace("-", " ").strip_edges().capitalize()
	var m := mat_name
	for pre in ["AUT_", "MIN_", "PIR_", "KIL_"]:
		if m.begins_with(pre):
			m = m.substr(pre.length())
	m = m.replace("_", " ").strip_edges().capitalize()
	if base != "" and m != "" and m.to_lower().begins_with(base.to_lower()):
		base = m   # ("Gun" + "Gun Orange": "Gun Orange")
	elif base != "" and m != "" and m.to_lower() != base.to_lower():
		base = "%s %s" % [base, m]
	elif base == "":
		base = m if m != "" else fallback
	var name := base
	var n := 2
	while taken.has(name.to_lower()):
		name = "%s %d" % [base, n]
		n += 1
	taken[name.to_lower()] = true
	return name.validate_node_name()


## A part found to be several pieces made a collection of them (named after it, where it was): each
## piece a solid of its own (its materials, its skin) - then each made an ECurve object in its turn.
## The names of the bones `p`'s vertices point at (by the index its arrays use: the skin's bind, else the skeleton's bone).
func _bone_names_of(p: MeshInstance3D) -> Array:
	var out: Array = []
	var src_bones: PackedStringArray = p.get_meta("src_bones") if p.has_meta("src_bones") else PackedStringArray()
	if not src_bones.is_empty():
		return Array(src_bones)
	var skel: Node = p.get_node_or_null(p.skeleton) if p.skin != null else null
	var skin: Skin = p.skin if p.skin != null else (p.get_meta("src_skin") if p.has_meta("src_skin") and p.get_meta("src_skin") is Skin else null)
	if skin:
		for bi in skin.get_bind_count():
			var n := str(skin.get_bind_name(bi))
			if n == "" and skel is Skeleton3D and skin.get_bind_bone(bi) >= 0:
				n = (skel as Skeleton3D).get_bone_name(skin.get_bind_bone(bi))
			out.append(n)
	elif skel is Skeleton3D:
		for bi in (skel as Skeleton3D).get_bone_count():
			out.append((skel as Skeleton3D).get_bone_name(bi))
	return out


func _split_apply(p: MeshInstance3D, pieces: Array, bones := [], made_meshes := [], regions := []) -> void:
	if not is_instance_valid(p) or not p.is_inside_tree():
		return
	p.set_meta("ecurve_split", true)
	if pieces.is_empty():
		convert_parts([p])   # (all one piece: made an ECurve object as it is)
		var q0: Array = get_meta("convert_queue", [])
		q0.erase(p)
		q0.push_front(p)
		set_meta("convert_queue", q0)
		return
	var parent := p.get_parent()
	var pname := str(p.name)
	p.name = pname + "_was"   # (its collection takes its name)
	var g := Node3D.new()
	# (a character's Body: the game finds its body by that name - the biggest piece keeps it, the
	# collection is its solids)
	g.name = pname + " ECurve objects" if pname == "Body" else pname
	_mark_group(g)
	g.transform = p.transform
	parent.add_child(g)
	parent.move_child(g, p.get_index())
	g.owner = ed.model
	var skel: Node = p.get_node_or_null(p.skeleton) if p.skin != null else null
	var skin: Skin = p.skin if p.skin != null else (p.get_meta("src_skin") if p.has_meta("src_skin") and p.get_meta("src_skin") is Skin else null)
	var taken := {}
	var made := []
	for k in pieces.size():
		var per: Array = pieces[k]
		var m: ArrayMesh = made_meshes[k] if k < made_meshes.size() and made_meshes[k] != null else _piece_mesh(per)
		var surf_i := 0
		for si in per.size():
			if (per[si] as Array).is_empty():
				continue
			var mat: Material = p.get_surface_override_material(si) if si < p.mesh.get_surface_count() and p.get_surface_override_material(si) else (p.mesh.surface_get_material(si) if si < p.mesh.get_surface_count() else null)
			m.surface_set_material(surf_i, mat)
			surf_i += 1
		if m.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		# (named after the bone it moves with and its material: "Forearm L Armor", not "Body 37")
		var bname := ""
		var bi: int = int(bones[k]) if k < bones.size() else -1
		var src_bones: PackedStringArray = p.get_meta("src_bones") if p.has_meta("src_bones") else PackedStringArray()
		if bi >= 0:
			if bi < src_bones.size() and src_bones[bi] != "":
				bname = src_bones[bi]
			elif skin and bi < skin.get_bind_count():
				bname = str(skin.get_bind_name(bi))
				if bname == "" and skel is Skeleton3D and skin.get_bind_bone(bi) >= 0:
					bname = (skel as Skeleton3D).get_bone_name(skin.get_bind_bone(bi))
			elif skel is Skeleton3D and bi < (skel as Skeleton3D).get_bone_count():
				bname = (skel as Skeleton3D).get_bone_name(bi)
		var m0: Material = m.surface_get_material(0)
		var mname := str(m0.resource_name) if m0 else ""
		var region: String = str(regions[k]) if k < regions.size() else ""
		mi.name = _piece_name(region if region != "" else bname, mname, "%s %d" % [pname, k + 1], taken)   # (a character's: "Arm L Armor")
		if bname != "":
			mi.set_meta("ecurve_bone", bname)   # (the bone it moves with: kept in its recipe - the T-pose turns it by it)
		mi.mesh = m
		mi.material_override = p.material_override
		mi.set_meta("ecurve_split", true)
		g.add_child(mi)
		mi.owner = ed.model
		if skel:
			mi.skin = p.skin
			mi.skeleton = mi.get_path_to(skel)
		elif p.has_meta("src_skin"):
			mi.set_meta("src_skin", p.get_meta("src_skin"))
		if p.has_meta("src_bones"):
			mi.set_meta("src_bones", p.get_meta("src_bones"))
		if p.has_meta("taken_from"):
			mi.set_meta("taken_from", p.get_meta("taken_from"))   # (a piece of a generator's part: Revert back to procedural finds it)
		if p.has_meta("paint_src"):
			mi.set_meta("paint_src", p.get_meta("paint_src"))
		elif _has_colors(p.mesh):
			mi.set_meta("paint_src", [[p.mesh, Transform3D.IDENTITY]])   # (its paint: from the whole part)
		made.append(mi)
	if pname == "Body" and not made.is_empty():
		var big: MeshInstance3D = made[0]
		for mi2: MeshInstance3D in made:
			if mi2.mesh.get_faces().size() > big.mesh.get_faces().size():
				big = mi2
		big.name = "Body"
	if ed.part == p:
		ed.part = null
	parent.remove_child(p)
	p.queue_free()
	var q: Array = get_meta("convert_queue", [])
	for i in range(made.size() - 1, -1, -1):
		q.push_front(made[i])
	set_meta("convert_queue", q)
	set_meta("panel_due", true)
	ed.view.request()
	ed._say("%s: %d pieces - each made an ECurve object in turn." % [g.name, made.size()])
	_batch_swap(p, made)


## A part of a batch split into pieces: the pieces stand for it.
func _batch_swap(p: Node, pieces: Array) -> void:
	for b in get_meta("convert_batches", []):
		var ps: Array = b["parts"]
		if p in ps:
			ps.erase(p)
			ps.append_array(pieces)


## (each frame, when nothing's being converted) Each batch whose parts are all done: finished - its object
## stored as an ECurve object (MeshEditor.store_converted), so it isn't converted again.
func _batches_step() -> void:
	var bs: Array = get_meta("convert_batches", [])
	if bs.is_empty() or _converting() or has_meta("join_after") or has_meta("join_job"):
		return   # (its solids joined first, then stored)
	set_meta("convert_batches", [])
	for b in bs:
		ed.store_converted(b)


## Whether parts are being made ECurve objects (queued, on workers, or being shown and put in place).
func _converting() -> bool:
	return has_meta("convert_reveal") or not (get_meta("convert_queue", []) as Array).is_empty() \
		or not (get_meta("convert_running", []) as Array).is_empty() or not (get_meta("convert_ready", []) as Array).is_empty()


## How many solids are made at once: each on a worker of its own - all but two of the machine's cores
## (the editor's frames and the renderer keep theirs).
static func convert_workers() -> int:
	return clampi(OS.get_processor_count() - 2, 1, 16)


## (each frame) Solids finished on their workers taken in (in the order they were queued: shown face by
## face, then put in place, one at a time); more started while workers are free - several at once.
func _convert_step() -> void:
	var run: Array = get_meta("convert_running", [])
	var ready: Array = get_meta("convert_ready", [])
	for j in run.duplicate():
		if not WorkerThreadPool.is_task_completed(int(j[0])):
			continue
		WorkerThreadPool.wait_for_task_completion(int(j[0]))
		run.erase(j)
		if j.size() > 3 and str(j[3]) == "split":
			var gp: Dictionary = j[1][0]
			_split_apply(j[2], gp["pieces"], gp["bones"], gp.get("meshes", []), gp.get("regions", []))
		else:
			ready.append(j)
	# (in the order they were started: a quick small one waits for the big one before it)
	ready.sort_custom(func(x, y): return int(x[4]) < int(y[4]))
	var waiting := (get_meta("convert_queue", []) as Array).size() + run.size() + ready.size()
	if has_meta("convert_reveal"):
		var rv: Dictionary = get_meta("convert_reveal")
		var fo: PackedInt32Array = rv["r"]["face_of"]
		var nf := 0
		for f in fo:
			nf = maxi(nf, f + 1)
		rv["n"] = nf
		var frames := 40.0 if waiting < 4 else (12.0 if waiting < 40 else 3.0)   # (many still to make: quicker)
		rv["shown"] = int(rv["shown"]) + maxi(1, ceili(nf / frames))   # (about two-thirds of a second when few)
		_convert_preview_faces(rv)
		if int(rv["shown"]) >= nf + maxi(1, ceili(nf / frames)) * (6 if waiting < 4 else 1):   # (a moment with all of them shown)
			remove_meta("convert_reveal")
			_convert_preview_clear()
			set_meta("convert_done", int(get_meta("convert_done", 0)) + 1)
			_convert_apply(rv["p"], rv["r"])
	elif not ready.is_empty() and (run.is_empty() or int(ready[0][4]) < int(run.map(func(x): return int(x[4])).min())):
		var j: Array = ready.pop_front()
		var res: Dictionary = j[1][0]
		_convert_preview_clear()
		if res.has("face_of") and is_instance_valid(j[2]):
			# (made: its faces shown one by one over it, then it's put in place)
			set_meta("convert_reveal", {"p": j[2], "r": res, "shown": 0, "h": j[1]})
		else:
			set_meta("convert_done", int(get_meta("convert_done", 0)) + 1)
			_convert_apply(j[2], res)
	var q: Array = get_meta("convert_queue", [])
	var splitting := run.any(func(x): return x.size() > 3 and str(x[3]) == "split")
	var t_start := Time.get_ticks_usec()
	# (a few started a frame - each one's mesh copied here first: two dozen at once was a 60 ms frame)
	while not q.is_empty() and run.size() < convert_workers() and not splitting and Time.get_ticks_usec() - t_start < 4000:
		var p = q.front()
		if not (p is MeshInstance3D) or not is_instance_valid(p) or not (p as Node).is_inside_tree() or (p as Node).has_meta("curve_solid"):
			q.pop_front()
			continue
		if not (p as Node).has_meta("ecurve_split"):
			# (first: its separate pieces - a character's body is dozens of parts in one mesh - each a solid
			# of its own, in a collection named after it; worked out on a worker, the others waiting for it)
			if not run.is_empty():
				break
			q.pop_front()
			var surf := []
			var mm: Mesh = (p as MeshInstance3D).mesh
			for si in mm.get_surface_count():
				surf.append(mm.surface_get_arrays(si) if LodKit.prim(mm, si) == Mesh.PRIMITIVE_TRIANGLES else [])
			var EN0: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
			var hs := [null, 0.0, "finding its pieces"]
			var bnames := _bone_names_of(p)
			var sid := WorkerThreadPool.add_task(func(): hs[0] = _piece_meshes(_group_pieces(_split_islands(EN0, surf), bnames)))
			run.append([sid, hs, p, "split", _next_order()])
			splitting = true
			break
		q.pop_front()
		var src = _flat_copy_mesh((p as MeshInstance3D).mesh)
		if src == null:
			continue
		var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
		var mat: Material = (p as MeshInstance3D).get_surface_override_material(0) if (p as MeshInstance3D).mesh.get_surface_count() > 0 and (p as MeshInstance3D).get_surface_override_material(0) else ((p as MeshInstance3D).mesh.surface_get_material(0) if (p as MeshInstance3D).mesh.get_surface_count() > 0 else null)
		var h := [null, 0.0, "starting", null, 0]   # (its result; how far it's got, at what, its edges once traced, how many made curves - written by the worker)
		var id := WorkerThreadPool.add_task(func(): h[0] = _convert_compute(EN, src, mat, h))
		(p as Node).set_meta("convert_from", (p as MeshInstance3D).mesh)   # (what it was made from: changed meanwhile - not put in)
		run.append([id, h, p, "solid", _next_order()])
	set_meta("convert_queue", q)
	set_meta("convert_running", run)
	set_meta("convert_ready", ready)
	# (the one being made that's next to be put in: its edges drawn over it as they're traced)
	if run.is_empty():
		remove_meta("convert_job")
	else:
		var first: Array = run[0]
		for x in run:
			if int(x[4]) < int(first[4]):
				first = x
		set_meta("convert_job", first)
		if not has_meta("convert_reveal") and str(first[3]) != "split":
			_convert_preview(first)


func _next_order() -> int:
	var n := int(get_meta("convert_order", 0)) + 1
	set_meta("convert_order", n)
	return n


## A part's mesh as one plain surface (points and triangles only - what tracing reads).
static func _flat_copy_mesh(m: Mesh) -> RefCounted:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for si in m.get_surface_count():
		if LodKit.prim(m, si) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var a: Array = m.surface_get_arrays(si)
		var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var sx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(sv.size()))
		var base := v.size()
		v.append_array(sv)
		for i in sx:
			idx.append(base + i)
	if idx.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var out = load("res://scripts/editor/mesh/mesh_data.gd").new()   # (plain arrays: read on a worker safely)
	out.surfaces.append(arr)
	return out


## (on a worker) Mesh `src` made an ECurve object: its edges traced, each a lean curve, an even mesh of
## quads between them, readied (_prepare_edges). {curves (no ids yet), closed, v, t, fv, up, cache, mesh}
## - or {error}.
static func _convert_compute(EN: GDScript, src: RefCounted, mat: Material, progress := [null, 0.0, ""]) -> Dictionary:
	progress[1] = 0.02
	progress[2] = "looking at its edges"
	var t_start := Time.get_ticks_msec()
	var times := {}
	# (a quick look first: how many of its edges are sharp - a faceted body has thousands; tracing those
	# would take long and make nothing worth editing)
	var a0: Array = src.surface_get_arrays(0)
	var v0: PackedVector3Array = a0[Mesh.ARRAY_VERTEX]
	var x0: PackedInt32Array = a0[Mesh.ARRAY_INDEX]
	var weld := {}
	var wi := PackedInt32Array()
	wi.resize(v0.size())
	for i in v0.size():
		var k: Vector3i = EN.key(v0[i])
		if not weld.has(k):
			weld[k] = weld.size()
		wi[i] = weld[k]
	var by_e := {}
	for ti in range(0, x0.size(), 3):
		var n := (v0[x0[ti + 2]] - v0[x0[ti]]).cross(v0[x0[ti + 1]] - v0[x0[ti]]).normalized()
		for j in 3:
			var a := wi[x0[ti + j]]
			var b := wi[x0[ti + (j + 1) % 3]]
			var ek := Vector2i(mini(a, b), maxi(a, b))
			if not by_e.has(ek):
				by_e[ek] = []
			by_e[ek].append(n)
	# (how sharp an edge must be to be one: the least of these that keeps its edges few - a faceted
	# piece's facets are faces, not edges)
	# (from 45°: softer creases are part of a face's curve, not edges of their own - fewer edges, each one
	# that matters)
	var ths := [45.0, 60.0, 75.0, 89.0]
	var counts := [0, 0, 0, 0]
	var open_n := 0
	for ek in by_e:
		var ns: Array = by_e[ek]
		if ns.size() != 2:
			open_n += 1
			continue
		var ang := rad_to_deg((ns[0] as Vector3).angle_to(ns[1]))
		for k in ths.size():
			if ang > ths[k]:
				counts[k] += 1
	var th := -1.0
	for k in ths.size():
		if counts[k] + open_n <= MAX_CONVERT_EDGES * 4:
			th = ths[k]
			break
	if th < 0.0:
		return {"error": "too finely faceted to be made of edges (%d sharp edges even at 89°)" % (counts[ths.size() - 1] + open_n)}
	progress[1] = 0.1
	progress[2] = "tracing its edges"
	var net: Dictionary = EN.trace(src, th)
	if (net["chains"] as Array).is_empty():
		# (smooth all over - an eye, a ball, a rounded cap: a seam round its middle, along its own mesh's
		# edges, is its edge - an ECurve object all the same)
		net = {"chains": _seam_loops(EN, a0)}
		if (net["chains"] as Array).is_empty():
			return {"error": "no edges to trace (smooth all over)"}
	if (net["chains"] as Array).size() > MAX_CONVERT_EDGES:
		# (a sculpted or faceted body - a character's: every facet's edge an edge; no ECurve object worth
		# editing comes of it)
		return {"error": "too finely faceted to be made of edges (%d of them)" % (net["chains"] as Array).size()}
	var must_keep: Dictionary = EN.shared_points(net["chains"])
	times["traced"] = Time.get_ticks_msec() - t_start
	progress[1] = 0.35
	progress[2] = "making its edges curves"
	var traced := []
	for ch: Dictionary in net["chains"]:
		traced.append([(ch["pts"] as PackedVector3Array).duplicate(), bool(ch["closed"])])
	if progress.size() > 3:
		progress[3] = traced   # (shown in the view as they are, while the rest is worked out)
	var cs := []
	var closed := []
	var nch := (net["chains"] as Array).size()
	for ci in nch:
		var ch: Dictionary = net["chains"][ci]
		cs.append(EN.chain_curve(ch["pts"], bool(ch["closed"]), must_keep))
		closed.append(bool(ch["closed"]))
		progress[1] = 0.35 + 0.15 * float(ci + 1) / nch
		progress[2] = "edge %d of %d" % [ci + 1, nch]
		if progress.size() > 4:
			progress[4] = ci + 1
	times["curves"] = Time.get_ticks_msec() - t_start
	# (first its own triangles, exactly as they were, its edges laid along them: nothing moved, nothing
	# lost, as fast as it gets. The safeguard then looks it over against what it was made from - its
	# surface where the old one was, both ways; no triangles turned inside out, no slivers it didn't have,
	# none doubled (z-fighting), no new holes, its shading the way its faces face. Not good enough: an
	# even mesh of quads made between its edges instead, looked over too - the better of the two kept)
	progress[1] = 0.5
	progress[2] = "laying its faces between them"
	var r := {}
	var q := {"ok": false, "score": INF, "issues": ["its edges aren't on its points"]}
	var ex := _exact_mesh(EN, a0, net["chains"], cs)
	if not ex.is_empty():
		# (finer where it's coarse - the same surface, vertices for its edges to bend it with)
		var bx := AABB(ex["v"][0], Vector3.ZERO)
		for qx in (ex["v"] as PackedVector3Array):
			bx = bx.expand(qx)
		var cl := []
		for ch in ex["chains"]:
			cl.append(bool(ch["closed"]))
		# (quads: the model's triangles paired, then split as a subdivision's first step - every face a quad)
		var dn: Array = EN.quadify(ex["v"], ex["t"], _tie_on_chains(ex["v"], ex["t"], ex["fv"], cl), cl, maxf(bx.size.length() / 4.0, 0.003), 1200)
		ex["v"] = dn[0]
		ex["t"] = dn[1]
		ex["fv"] = _tie_on_chains(dn[0], dn[1], dn[2], cl)
		ex["dense"] = true
		progress[1] = 0.7
		progress[2] = "readying it for editing"
		r = _prepare_edges(EN, ex["v"], ex["t"], ex["fv"], ex["chains"], ex["old"], [0, 0, 0], mat, true)
		times["prepared"] = Time.get_ticks_msec() - t_start
		progress[2] = "checking it"
		q = _quality(EN, a0, r)
		times["checked"] = Time.get_ticks_msec() - t_start
	if not bool(q["ok"]) and not ex.is_empty():
		# (its triangles not touched at all: what it was, exactly - seams and all)
		progress[2] = "made again just as it was"
		var r1 := _prepare_edges(EN, ex["v"], ex["t"], ex["fv"], ex["chains"], ex["old"], [0, 0, 0], mat, true, [], true)
		var q1 := _quality(EN, a0, r1)
		if bool(q1["ok"]) or float(q1["score"]) < float(q["score"]):
			r1["first_try"] = q["issues"]
			r = r1
			q = q1
		times["raw"] = Time.get_ticks_msec() - t_start
	if ex.is_empty():
		# (its edges not on its points - a mesh of quads made between them instead)
		progress[1] = 0.75
		progress[2] = "a mesh of quads between them"
		var r2 := _remeshed(EN, src, a0, net["chains"], cs, closed, mat)
		if not r2.is_empty():
			var q2 := _quality(EN, a0, r2)
			r2["fallback"] = q["issues"]
			if bool(q2["ok"]) or float(q2["score"]) < float(q["score"]):
				r = r2
				q = q2
		times["remeshed"] = Time.get_ticks_msec() - t_start
	if r.is_empty():
		return {"error": "its surface couldn't be made of faces"}
	r["quality"] = q
	r["times"] = times
	r["dense"] = 3   # (quads, fine enough already - not made again on its first edit)
	# (its faces, for showing them one by one: each triangle's face, flooded between its edges)
	var featf := {}
	var byc: Dictionary = EN._by_chain(r["fv"])
	for ci in byc:
		var lst: Array = byc[ci]
		for m in lst.size() - 1:
			featf[EN._pk(int(lst[m][1]), int(lst[m + 1][1]))] = true
		if ci < closed.size() and closed[ci] and lst.size() > 2:
			featf[EN._pk(int(lst[lst.size() - 1][1]), int(lst[0][1]))] = true
	EN.corner_edges(r["v"], r["t"], featf)
	r["face_of"] = EN.face_of(r["v"], r["t"], featf)
	progress[1] = 1.0
	r["curves"] = cs
	r["closed"] = closed
	r["up"] = r.get("up", [0, 0, 0])
	return r


## (worker) Mesh `v` / `t` with its edges' vertices `fv` ([vertex, chain, t]) made finer where it's coarse:
## each triangle cut in four at its sides' middles (the surface exactly as it was - every new point on a
## straight side), again till its longest side is under `max_len` or it'd pass `max_tris`; a new point on an
## edge's side (two of its vertices next to each other along it) joins that edge. An edge then has the
## vertices to bend the surface with - two vertices are a straight line, whatever its curve. [v, t, fv].
static func _densify(v: PackedVector3Array, t: PackedInt32Array, fv: Array, closed: Array, max_len: float, max_tris: int) -> Array:
	var vv := v.duplicate()
	var tt := t.duplicate()
	var ff := fv.duplicate(true)
	for round_ in 4:
		var longest := 0.0
		for i in range(0, tt.size(), 3):
			for j in 3:
				longest = maxf(longest, vv[tt[i + j]].distance_squared_to(vv[tt[i + (j + 1) % 3]]))
		if sqrt(longest) <= max_len or tt.size() / 3 * 4 > max_tris:
			break
		# each point's edges and where along them it is: a side's middle joins an edge both its ends are on
		var on := {}   # vertex -> {chain: t}
		for e in ff:
			var vi := int(e[0])
			if not on.has(vi):
				on[vi] = {}
			on[vi][int(e[1])] = float(e[2])
		var mid := {}
		var nt := PackedInt32Array()
		var mid_of := func(a: int, b: int) -> int:
			var k := "%d|%d" % [mini(a, b), maxi(a, b)]
			if mid.has(k):
				return mid[k]
			var m := vv.size()
			vv.append((vv[a] + vv[b]) * 0.5)
			mid[k] = m
			if on.has(a) and on.has(b):
				var best_c := -1
				var best_d := INF
				var best_t := 0.0
				for ci in on[a]:
					if not (on[b] as Dictionary).has(ci):
						continue
					var ta: float = on[a][ci]
					var tb: float = on[b][ci]
					var d := absf(ta - tb)
					var tm := (ta + tb) * 0.5
					var cl: bool = int(ci) < closed.size() and bool(closed[int(ci)])
					if cl and d > 0.5:
						d = 1.0 - d   # (round the end of a closed edge)
						tm = fposmod(tm + 0.5, 1.0)
					if d < best_d:
						best_d = d
						best_c = int(ci)
						best_t = tm
				if best_c >= 0:
					ff.append([m, best_c, best_t])
			return m
		for i in range(0, tt.size(), 3):
			var a := tt[i]
			var b := tt[i + 1]
			var c := tt[i + 2]
			var ab: int = mid_of.call(a, b)
			var bc: int = mid_of.call(b, c)
			var ca: int = mid_of.call(c, a)
			nt.append_array(PackedInt32Array([a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca]))
		tt = nt
	return [vv, tt, ff]


## Whether solid `p` was converted from a model (its own triangles, made quads here) - not a solid baked from
## a recipe, which has its own grids.
func _from_model(p) -> bool:
	if not (p is Node) or not is_instance_valid(p):
		return false
	var sp: Dictionary = (p as Node).get_meta("curve_solid", {})
	return bool(sp.get("converted", false)) or sp.has("bone_name") or int(sp.get("dense", 0)) > 0 or (p as Node).has_meta("ecurve_skin") or (p as Node).has_meta("weight_src")


## (each frame) Solids made of edges that aren't quads yet - converted before - made so in the background,
## their shapes kept: ~6 ms of them a frame; an edited one made again from its bake in quads (its settle, in
## turn). Looked for once a second.
func _quads_step() -> void:
	if ed == null or ed.model == null or _converting() or not _drag.is_empty() or has_meta("settling") or has_meta("finer_due"):
		return
	var now := Time.get_ticks_msec()
	if not has_meta("quad_queue"):
		if now - int(get_meta("quad_looked", 0)) < 1000:
			return
		set_meta("quad_looked", now)
		var q := []
		for p: MeshInstance3D in ed.parts():
			var sp: Dictionary = p.get_meta("curve_solid", {})
			if str(sp.get("kind", "")) == "edges" and sp.has("mesh") and int(sp.get("dense", 0)) < 3 and _from_model(p):
				q.append(p)
		if q.is_empty():
			return
		set_meta("quad_queue", q)
	var queue: Array = get_meta("quad_queue")
	var t0 := Time.get_ticks_usec()
	var any := false
	while not queue.is_empty() and Time.get_ticks_usec() - t0 < 6000:
		var p = queue.pop_front()
		if not (p is MeshInstance3D) or not is_instance_valid(p) or not (p as Node).is_inside_tree():
			continue
		var edited: bool = ((p as Node).get_meta("curve_solid", {}) as Dictionary).has("orig")
		if _densify_solid(p):
			any = true
			if edited:
				(p as Node).set_meta("force_settle", true)
				set_meta("finer_due", [p, _state()])   # (its edits made again from its bake in quads)
				break
	if queue.is_empty():
		remove_meta("quad_queue")
	if any:
		refresh_solids()


## A baked solid whose edge is picked to be edited, too coarse for its edges to bend it: made finer now
## (its shape as it was, made again from the finer bake - one undo step "Finer mesh"), so the drag that
## follows has vertices to bend it with.
func _finer_for_edit(p) -> void:
	if not (p is MeshInstance3D) or not is_instance_valid(p):
		return
	var sp0: Dictionary = (p as Node).get_meta("curve_solid", {})
	if str(sp0.get("kind", "")) != "edges" or int(sp0.get("dense", 0)) >= 3 or not _from_model(p):
		return
	var before := _state()
	if not _densify_solid(p):
		return
	if ((p as Node).get_meta("curve_solid") as Dictionary).has("orig"):
		(p as Node).set_meta("force_settle", true)   # (its edits made again from the finer bake)
		set_meta("finer_due", [p, before])   # (once its solver's made - _process tries each frame)
	else:
		refresh_solids()
		_record("Finer mesh", before)


## (worker) Edges' vertices `fv` given every mesh point lying on their lines that isn't counted as theirs:
## from each edge's points, along the mesh's sides to points on the line through them (within a thousandth
## of its length) - each put in at its place along the edge. Points on an edge not counted as its are left
## behind when it bends: a saw-tooth along it. The fv, with them.
static func _tie_on_chains(v: PackedVector3Array, t: PackedInt32Array, fv: Array, closed: Array) -> Array:
	var nb := {}
	for i in range(0, t.size(), 3):
		for j in 3:
			var a := t[i + j]
			var b := t[i + (j + 1) % 3]
			if not nb.has(a):
				nb[a] = {}
			if not nb.has(b):
				nb[b] = {}
			nb[a][b] = true
			nb[b][a] = true
	var by_c := {}
	for e in fv:
		if not by_c.has(int(e[1])):
			by_c[int(e[1])] = []
		by_c[int(e[1])].append([float(e[2]), int(e[0])])
	var out := fv.duplicate(true)
	for ci in by_c:
		var lst: Array = by_c[ci]
		lst.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
		if lst.size() < 2:
			continue
		var cl: bool = int(ci) < closed.size() and bool(closed[int(ci)])
		var segs := []   # [a pos, b pos, ta, tb]
		var length := 0.0
		for m in (lst.size() if cl else lst.size() - 1):
			var x: Array = lst[m]
			var y: Array = lst[(m + 1) % lst.size()]
			var tb: float = float(y[0]) if m < lst.size() - 1 else float(y[0]) + 1.0
			segs.append([v[int(x[1])], v[int(y[1])], float(x[0]), tb])
			length += v[int(x[1])].distance_to(v[int(y[1])])
		var tol := maxf(length * 1e-3, 1e-6)
		var mine := {}
		var queue := []
		for x in lst:
			mine[int(x[1])] = true
			queue.append(int(x[1]))
		while not queue.is_empty():
			var q: int = queue.pop_back()
			for n in nb.get(q, {}):
				if mine.has(n):
					continue
				var p := v[n]
				for sg in segs:
					var a3: Vector3 = sg[0]
					var b3: Vector3 = sg[1]
					var cp := Geometry3D.get_closest_point_to_segment(p, a3, b3)
					if cp.distance_to(p) < tol:
						var l := a3.distance_to(b3)
						var u := a3.distance_to(cp) / l if l > 0.0 else 0.0
						var tt := lerpf(float(sg[2]), float(sg[3]), u)
						out.append([int(n), int(ci), fposmod(tt, 1.0) if cl else tt])
						mine[n] = true
						queue.append(n)
						break
	return out


## A baked solid made finer where it's too coarse for its edges to bend it (_densify) - its bake under its
## edits (orig) if it has one, else its mesh; once. True - it was.
func _densify_solid(p: MeshInstance3D) -> bool:
	var spec: Dictionary = p.get_meta("curve_solid", {})
	if str(spec.get("kind", "")) != "edges" or not spec.has("mesh") or int(spec.get("dense", 0)) >= 3:
		return false
	var src: Dictionary = spec["orig"] if spec.has("orig") else spec
	var flat: Array = src["mesh"]["v"]
	var v := PackedVector3Array()
	for i in range(0, flat.size(), 3):
		v.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
	var box := AABB(v[0], Vector3.ZERO) if not v.is_empty() else AABB()
	for q in v:
		box = box.expand(q)
	var closed := []
	for ch in spec.get("chains", []):
		closed.append(bool(ch.get("closed", false)))
	var t0 := PackedInt32Array(src["mesh"]["t"])
	var fv0 := _tie_on_chains(v, t0, src.get("fv", []), closed)   # (the points already on its edges counted as theirs)
	# (made of quads: paired and split - one round when it's fine already, more when it's coarse)
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var fine := int(spec.get("dense", 0)) >= 1
	var r: Array = EN.quadify(v, t0, fv0, closed, INF if fine else maxf(box.size.length() / 4.0, 0.003), 1200)
	r[2] = _tie_on_chains(r[0], r[1], r[2], closed)
	var changed: bool = (r[1] as PackedInt32Array).size() != t0.size() or (r[2] as Array).size() != (src.get("fv", []) as Array).size()
	spec["dense"] = 3
	if not changed:
		p.set_meta("curve_solid", spec)
		return false
	var nflat := []
	for q in (r[0] as PackedVector3Array):
		nflat.append_array([q.x, q.y, q.z])
	src["mesh"] = {"v": nflat, "t": Array(r[1])}
	src["fv"] = r[2]
	if spec.has("orig"):
		_edge_bases().erase(-absi(int(spec.get("net", 0))) - 1)   # (the bake's solver: made again for the finer mesh)
	else:
		_edge_bases().erase(int(spec.get("net", 0)))
		p.remove_meta("curve_solid_key")
	p.remove_meta("settled_key")
	p.remove_meta("hit_tm")
	p.set_meta("curve_solid", spec)
	return true


## (worker) Seams for a smooth surface (`a0`: its arrays) with no edges of its own: where its triangles on
## one side of the plane through its middle across its longest way meet those on the other - closed loops
## along its own mesh's edges (nothing moved). [{pts, closed}].
static func _seam_loops(EN: GDScript, a0: Array) -> Array:
	var sv: PackedVector3Array = a0[Mesh.ARRAY_VERTEX]
	var sx: PackedInt32Array = a0[Mesh.ARRAY_INDEX] if a0[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(sv.size()))
	if sx.size() < 3:
		return []
	var box := AABB(sv[0], Vector3.ZERO)
	for q in sv:
		box = box.expand(q)
	# (across its longest way first, then the others)
	var order := [box.get_longest_axis_index()]
	for k in 3:
		if not k in order:
			order.append(k)
	for ax in order:
		var loops := _seam_across(EN, sv, sx, ax, box.get_center()[ax])
		if not loops.is_empty():
			return loops
	# (too small to cut across: one of its triangles' outline)
	return [{"pts": PackedVector3Array([sv[sx[0]], sv[sx[1]], sv[sx[2]]]), "closed": true}]


static func _seam_across(EN: GDScript, sv: PackedVector3Array, sx: PackedInt32Array, ax: int, mid: float) -> Array:
	var side := {}   # edge (welded keys) -> [in, out] counts
	var pos := {}
	for ti in range(0, sx.size(), 3):
		var c := (sv[sx[ti]] + sv[sx[ti + 1]] + sv[sx[ti + 2]]) / 3.0
		var up := c[ax] > mid
		for j in 3:
			var a := sv[sx[ti + j]]
			var b := sv[sx[ti + (j + 1) % 3]]
			var ka: Vector3i = EN.key(a)
			var kb: Vector3i = EN.key(b)
			if ka == kb:
				continue
			pos[ka] = a
			pos[kb] = b
			var ek := [ka, kb] if ka < kb else [kb, ka]
			if not side.has(ek):
				side[ek] = [0, 0]
			side[ek][0 if up else 1] += 1
	var adj := {}
	for ek in side:
		if int(side[ek][0]) == 1 and int(side[ek][1]) == 1:
			for k in 2:
				if not adj.has(ek[k]):
					adj[ek[k]] = []
				adj[ek[k]].append(ek[1 - k])
	var loops := []
	var used := {}
	for start in adj:
		if used.has(start) or (adj[start] as Array).size() != 2:
			continue
		var pts := PackedVector3Array()
		var cur = start
		var prev = null
		while true:
			used[cur] = true
			pts.append(pos[cur])
			var nxt = null
			for n in adj[cur]:
				if n != prev and not used.has(n):
					nxt = n
					break
			if nxt == null:
				break
			prev = cur
			cur = nxt
		if pts.size() >= 3 and (adj[cur] as Array).has(start):
			loops.append({"pts": pts, "closed": true})
	return loops


## (worker) Solid `a0` made an even mesh of quads between its traced edges (`net_chains`, curves `cs`),
## about as fine as it was made, readied for editing (_prepare_edges) - {} when it can't be.
static func _remeshed(EN: GDScript, src: RefCounted, a0: Array, net_chains: Array, cs: Array, closed: Array, mat: Material) -> Dictionary:
	var area := 0.0
	var sv: PackedVector3Array = a0[Mesh.ARRAY_VERTEX]
	var sx: PackedInt32Array = a0[Mesh.ARRAY_INDEX]
	for ti in range(0, sx.size(), 3):
		area += (sv[sx[ti + 1]] - sv[sx[ti]]).cross(sv[sx[ti + 2]] - sv[sx[ti]]).length() * 0.5
	# (as fine as it was made, about - a small piece isn't made of hundreds of triangles, a big one keeps its detail)
	var target := clampf(sx.size() / 3.0, 24.0, 6000.0)
	var L := clampf(sqrt(area / (target * 0.5)), 0.0005, 1.0)
	var rm: Dictionary = EN.quad_mesh(src, net_chains, L * 0.6)
	var to_quads := false
	if rm.is_empty() or EN._open_edges(rm["t"]) > 0:
		rm = EN.remesh(src, net_chains, L)
		to_quads = true
	if rm.is_empty():
		return {}
	var vv: PackedVector3Array = rm["v"]
	var fv := []
	var chains := []
	var old := {}
	for ci in cs.size():
		chains.append({"id": ci, "closed": closed[ci]})
		old[ci] = cs[ci]
		var vis: Array = (rm["chains"][ci] as Array).filter(func(x): return x >= 0)
		var pts := PackedVector3Array()
		for vi in vis:
			pts.append(vv[vi])
		var ts: PackedFloat32Array = EN.params(pts, cs[ci])
		for j in vis.size():
			fv.append([vis[j], ci, ts[j]])
	var tt: PackedInt32Array = rm["t"]
	if to_quads:
		# (the topology rules: each face between its edges laid out as grids or along its flow - the full layout,
		# on this worker; editor.md "mesh-curves-topology")
		var gq: Dictionary = EN.grid_any(vv, tt, fv, chains, L * 0.55)
		if not gq.is_empty() and EN._open_edges(gq["t"]) <= EN._open_edges(tt):
			vv = gq["v"]
			tt = gq["t"]
			fv = gq["fv"]
	return _prepare_edges(EN, vv, tt, fv, chains, old, rm.get("axis", [0, 0, 0]), mat, false, a0)


## (safe on a worker) How good converted solid `r` ({v, t, shaded}) is against the surface it was made from
## (`a0`: its arrays): {ok, score (0 perfect), issues: [words], dev, mean_dev, back_dev, flipped, slivers,
## doubled, holes, shading}. Distances against the size of the piece (its box's diagonal): the new surface
## at most 2% of it off the old (0.4% on average) and the old one at most 3% from the new (nothing lost);
## under 0.5% of its area facing the wrong way; under 1% slivers (a corner under 1 degree); under 0.5% of
## its corners shaded more than 60 degrees off their face; no triangles doubled; no new holes.
static func _quality(EN: GDScript, a0: Array, r: Dictionary) -> Dictionary:
	var sv: PackedVector3Array = a0[Mesh.ARRAY_VERTEX]
	var sx: PackedInt32Array = a0[Mesh.ARRAY_INDEX] if a0[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(sv.size()))
	var rv: PackedVector3Array = r["v"]
	var rt: PackedInt32Array = r["t"]
	var out := {"ok": true, "score": 0.0, "issues": []}
	if rt.size() < 3 or sx.size() < 3:
		out["ok"] = rt.size() >= 3
		out["score"] = 0.0 if out["ok"] else 1e9
		return out
	var box := AABB(sv[0], Vector3.ZERO)
	for q in sv:
		box = box.expand(q)
	var diag := maxf(box.size.length(), 1e-4)
	# (the old surface's own triangles - corners by place, the way round they run: one of them in the new
	# surface as it was needs no measuring - only what's new is looked at closely)
	var kv := PackedInt32Array()   # (each old point: its welded number)
	kv.resize(sv.size())
	var wk := {}
	for i in sv.size():
		var k: Vector3i = EN.key(sv[i])
		if not wk.has(k):
			wk[k] = wk.size()
		kv[i] = wk[k]
	var own := {}
	for ti in range(0, sx.size(), 3):
		own[_tri_key(kv[sx[ti]], kv[sx[ti + 1]], kv[sx[ti + 2]])] = true
	var rk := PackedInt32Array()   # (each new point: the old point it is, -1: a new one)
	rk.resize(rv.size())
	var new_pts := 0
	for i in rv.size():
		rk[i] = int(wk.get(EN.key(rv[i]), -1))
		if rk[i] < 0:
			new_pts += 1
	var src_grid := {}   # (made only when something new is to be measured)
	var res_grid := {}
	# the new surface where the old one is (its points and its triangles' middles)
	var dmax := 0.0
	var dsum := 0.0
	var dn := 0
	var flipped_area := 0.0
	var area := 0.0
	var slivers := 0
	var looked := 0
	var tstep := maxi(1, rt.size() / 3 / 2500) * 3   # (at most ~2,500 triangles looked at closely: a big solid sampled)
	for ti in range(0, rt.size(), 3):
		var A := rv[rt[ti]]
		var B := rv[rt[ti + 1]]
		var C := rv[rt[ti + 2]]
		var cr := (B - A).cross(C - A)
		var ar := cr.length() * 0.5
		area += ar
		if _min_angle(A, B, C) < 1.0:
			slivers += 1
		if rk[rt[ti]] >= 0 and rk[rt[ti + 1]] >= 0 and rk[rt[ti + 2]] >= 0 and own.has(_tri_key(rk[rt[ti]], rk[rt[ti + 1]], rk[rt[ti + 2]])):
			dn += 1
			continue   # (one of the old surface's own, as it was: on it, facing its way)
		if ti % tstep != 0:
			continue
		looked += 1
		if src_grid.is_empty():
			src_grid = _tri_grid(sv, sx, diag)
		var near := _nearest_on(src_grid, sv, sx, (A + B + C) / 3.0, cr)
		var d: float = near[0]
		dmax = maxf(dmax, d)
		dsum += d
		dn += 1
		if ar > 1e-12 and int(near[1]) >= 0:
			var si: int = near[1]
			var sn := (sv[sx[si + 1]] - sv[sx[si]]).cross(sv[sx[si + 2]] - sv[sx[si]])
			# (facing away from the nearest of the old surface - and nothing of it facing its way as near: a
			# thin shell's two walls face both ways)
			if sn.length_squared() > 1e-20 and cr.normalized().dot(sn.normalized()) < -0.5 and float(near[2]) > d + diag * 0.002:
				flipped_area += ar * tstep / 3.0
	if new_pts > 0:
		if src_grid.is_empty():
			src_grid = _tri_grid(sv, sx, diag)
		for i in range(0, rv.size(), maxi(1, rv.size() / 2500)):
			if rk[i] < 0:
				dmax = maxf(dmax, float(_nearest_on(src_grid, sv, sx, rv[i])[0]))
	# (slivers it didn't have: a model's own thin triangles - fans, lofts' ends - aren't the conversion's)
	var src_slivers := 0
	for ti in range(0, sx.size(), 3):
		if _min_angle(sv[sx[ti]], sv[sx[ti + 1]], sv[sx[ti + 2]]) < 1.0:
			src_slivers += 1
	# the old surface where the new one is (nothing of it lost)
	var bmax := 0.0
	var kept := {}   # (old points still points of the new surface: on it)
	for i in rv.size():
		if rk[i] >= 0:
			kept[rk[i]] = true
	if kept.size() < wk.size():
		res_grid = _tri_grid(rv, rt, diag)
		var step := maxi(1, sv.size() / 2500)
		for i in range(0, sv.size(), step):
			if not kept.has(kv[i]):
				bmax = maxf(bmax, float(_nearest_on(res_grid, rv, rt, sv[i])[0]))
	# doubled triangles (z-fighting) and holes
	var seen := {}
	var seen_at := {}
	var doubled := 0
	var cq := maxf(diag * 2e-4, 1e-5)   # (a triangle on top of another made of other points - laid twice: z-fighting too)
	for ti in range(0, rt.size(), 3):
		var ks := [EN.key(rv[rt[ti]]), EN.key(rv[rt[ti + 1]]), EN.key(rv[rt[ti + 2]])]
		ks.sort()
		var h := hash(ks)
		var cc := (rv[rt[ti]] + rv[rt[ti + 1]] + rv[rt[ti + 2]]) / (3.0 * cq)
		var hc := Vector3i(roundi(cc.x), roundi(cc.y), roundi(cc.z))
		if seen.has(h) or seen_at.has(hc):
			doubled += 1
		seen[h] = true
		seen_at[hc] = true
	var src_doubled := 0   # (its own, if the model had them - decals laid on a surface: not the conversion's)
	var seen_src := {}
	for ti in range(0, sx.size(), 3):
		var cs := (sv[sx[ti]] + sv[sx[ti + 1]] + sv[sx[ti + 2]]) / (3.0 * cq)
		var hs := Vector3i(roundi(cs.x), roundi(cs.y), roundi(cs.z))
		if seen_src.has(hs):
			src_doubled += 1
		seen_src[hs] = true
	# (holes by the open border's length, not its count: a finer mesh's border has more, shorter sides)
	var ol_new := _open_length(EN, rv, rt)
	var ol_old := _open_length(EN, sv, sx)
	var holes := 0 if ol_new <= ol_old * 1.001 + diag * 1e-4 else maxi(1, _open_count(EN, rv, rt) - _open_count(EN, sv, sx))
	# shading: each corner's normal against the face it's on
	var shading := 0
	var sh: Array = r.get("shaded", [])
	if not sh.is_empty() and sh[Mesh.ARRAY_NORMAL] != null:
		var pv: PackedVector3Array = sh[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = sh[Mesh.ARRAY_NORMAL]
		var px: PackedInt32Array = sh[Mesh.ARRAY_INDEX] if sh[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pv.size()))
		for ti in range(0, px.size(), 3):
			var fn := (pv[px[ti + 1]] - pv[px[ti]]).cross(pv[px[ti + 2]] - pv[px[ti]])
			if fn.length_squared() < 1e-20:
				continue
			fn = fn.normalized()
			for j in 3:
				# (Godot's triangles wind clockwise: the face's normal is the other way round)
				if absf(pn[px[ti + j]].dot(fn)) < 0.5:
					shading += 1
	var nt := rt.size() / 3
	out["dev"] = dmax / diag
	out["mean_dev"] = dsum / maxf(dn, 1) / diag
	out["looked"] = looked
	out["back_dev"] = bmax / diag
	out["flipped"] = flipped_area / maxf(area, 1e-12)
	out["slivers"] = float(slivers) / nt
	out["src_slivers"] = float(src_slivers) / maxf(sx.size() / 3, 1)
	out["doubled"] = doubled
	out["holes"] = holes
	out["shading"] = float(shading) / maxf(nt * 3, 1)
	var issues: Array = out["issues"]
	if float(out["dev"]) > 0.02 or float(out["mean_dev"]) > 0.004:
		issues.append("off its old surface by %.1f%%" % (float(out["dev"]) * 100.0))
	elif float(out["dev"]) * diag > MAX_DEV_M:
		# (and in metres: a big solid - a character's region - may stray little; its plates lie millimetres over the
		# body under them: further, they sink into it or fight it - see-through)
		issues.append("off its old surface by %.1f mm" % (float(out["dev"]) * diag * 1000.0))
	if float(out["back_dev"]) > 0.03:
		issues.append("part of it lost (%.1f%%)" % (float(out["back_dev"]) * 100.0))
	if float(out["flipped"]) > 0.005:
		issues.append("%.1f%% of it inside out" % (float(out["flipped"]) * 100.0))
	if slivers - out["src_slivers"] * nt > maxf(4.0, nt * 0.03):
		issues.append("%d slivers" % slivers)
	if doubled > src_doubled:
		issues.append("%d triangles doubled" % (doubled - src_doubled))
	if holes > 0:
		issues.append("%d new open edges" % holes)
	if float(out["shading"]) > 0.005:
		issues.append("shading off on %.1f%%" % (float(out["shading"]) * 100.0))
	out["ok"] = issues.is_empty()
	out["score"] = float(out["dev"]) * 10.0 + float(out["back_dev"]) * 10.0 + float(out["flipped"]) * 50.0 + maxf(0.0, float(out["slivers"]) - float(out["src_slivers"])) * 5.0 + doubled * 0.1 + holes * 0.05 + float(out["shading"]) * 20.0
	return out


## A triangle by its corners' numbers, the same whichever corner it's started from (not when turned over).
static func _tri_key(a: int, b: int, c: int) -> Vector3i:
	if a <= b and a <= c:
		return Vector3i(a, b, c)
	if b <= a and b <= c:
		return Vector3i(b, c, a)
	return Vector3i(c, a, b)


## (worker) A grid of a mesh's triangles by place: {cell size, cell -> [triangle starts]}.
static func _tri_grid(v: PackedVector3Array, t: PackedInt32Array, diag: float) -> Dictionary:
	var cs := diag / 24.0
	var cells := {}
	for ti in range(0, t.size(), 3):
		var a := v[t[ti]]
		var b := v[t[ti + 1]]
		var c := v[t[ti + 2]]
		var b0 := AABB(a, Vector3.ZERO).expand(b).expand(c)
		var lo := Vector3i((b0.position / cs).floor())
		var hi := Vector3i((b0.end / cs).floor())
		var span := hi - lo
		if span.x <= 2 and span.y <= 2 and span.z <= 2:
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1):
					for z in range(lo.z, hi.z + 1):
						var k := Vector3i(x, y, z)
						if not cells.has(k):
							cells[k] = PackedInt32Array()
						cells[k].append(ti)
			continue
		# (a big triangle: the cells it passes through, found by points across it half a cell apart -
		# not its whole box: a long diagonal panel's box is mostly empty)
		var n := ceili(maxf((b - a).length(), maxf((c - a).length(), (c - b).length())) / cs * 2.0)
		var put := {}
		for i in n + 1:
			for j in n + 1 - i:
				var k := Vector3i(((a + (b - a) * (float(i) / n) + (c - a) * (float(j) / n)) / cs).floor())
				if put.has(k):
					continue
				put[k] = true
				if not cells.has(k):
					cells[k] = PackedInt32Array()
				cells[k].append(ti)
	return {"cs": cs, "cells": cells}


## (worker) The nearest point of the mesh in grid `g` to `p`: [distance, its triangle's start (-1: none
## near)], a ring of cells further out each time until one's found close enough.
static func _nearest_on(g: Dictionary, v: PackedVector3Array, t: PackedInt32Array, p: Vector3, facing := Vector3.ZERO) -> Array:
	var cs: float = g["cs"]
	var cells: Dictionary = g["cells"]
	var c := Vector3i((p / cs).floor())
	var best := INF
	var bt := -1
	var agree := INF   # (the nearest facing the way `facing` does)
	for ring in 4:
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				for z in range(-ring, ring + 1):
					if maxi(absi(x), maxi(absi(y), absi(z))) != ring:
						continue
					var k := c + Vector3i(x, y, z)
					if not cells.has(k):
						continue
					for ti in (cells[k] as PackedInt32Array):
						var d := p.distance_to(_closest_on_tri(p, v[t[ti]], v[t[ti + 1]], v[t[ti + 2]]))
						if d < best:
							best = d
							bt = ti
						if facing != Vector3.ZERO and d < agree and (v[t[ti + 1]] - v[t[ti]]).cross(v[t[ti + 2]] - v[t[ti]]).dot(facing) > 0.0:
							agree = d
		if bt >= 0 and best <= ring * cs:
			break
	if bt < 0:
		best = cs * 4.0
	return [best, bt, agree]


## The point of triangle abc nearest to p.
static func _closest_on_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / maxf(va + vb + vc, 1e-30)
	return a + ab * (vb * den) + ac * (vc * den)


## A triangle's smallest corner, in degrees.
static func _min_angle(a: Vector3, b: Vector3, c: Vector3) -> float:
	var m := 180.0
	for e in [[a, b, c], [b, c, a], [c, a, b]]:
		var u: Vector3 = e[1] - e[0]
		var w: Vector3 = e[2] - e[0]
		if u.length_squared() < 1e-24 or w.length_squared() < 1e-24:
			return 0.0
		m = minf(m, rad_to_deg(u.angle_to(w)))
	return m


## How many edges of a mesh have one triangle only (its points welded by place).
static func _open_count(EN: GDScript, v: PackedVector3Array, t: PackedInt32Array) -> int:
	var n := {}
	for ti in range(0, t.size(), 3):
		for j in 3:
			var a: Vector3i = EN.key(v[t[ti + j]])
			var b: Vector3i = EN.key(v[t[ti + (j + 1) % 3]])
			if a == b:
				continue
			var h := hash([a, b] if a < b else [b, a])
			n[h] = int(n.get(h, 0)) + 1
	var o := 0
	for h in n:
		if int(n[h]) == 1:
			o += 1
	return o


## How long a mesh's open border is (its sides with one triangle, points welded by place).
static func _open_length(EN: GDScript, v: PackedVector3Array, t: PackedInt32Array) -> float:
	var n := {}
	var len_of := {}
	for ti in range(0, t.size(), 3):
		for j in 3:
			var pa := v[t[ti + j]]
			var pb := v[t[ti + (j + 1) % 3]]
			var a: Vector3i = EN.key(pa)
			var b: Vector3i = EN.key(pb)
			if a == b:
				continue
			var h := hash([a, b] if a < b else [b, a])
			n[h] = int(n.get(h, 0)) + 1
			len_of[h] = pa.distance_to(pb)
	var total := 0.0
	for h in n:
		if int(n[h]) == 1:
			total += float(len_of[h])
	return total


## (worker) An exact copy of the surface in `a0` as a baked solid's mesh: its own points (welded by place)
## and triangles (none with no area, none doubled), the traced edges `net_chains` (curves `cs`) laid along
## it. {v, t, fv, chains, old}, or {} when an edge's points aren't all the surface's points.
static func _exact_mesh(EN: GDScript, a0: Array, net_chains: Array, cs: Array) -> Dictionary:
	var sv: PackedVector3Array = a0[Mesh.ARRAY_VERTEX]
	var sx: PackedInt32Array = a0[Mesh.ARRAY_INDEX] if a0[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(sv.size()))
	var idx := {}
	var v := PackedVector3Array()
	var wi := PackedInt32Array()
	wi.resize(sv.size())
	for i in sv.size():
		var k: Vector3i = EN.key(sv[i])
		if not idx.has(k):
			idx[k] = v.size()
			v.append(sv[i])
		wi[i] = idx[k]
	var t := PackedInt32Array()
	var seen := {}
	for ti in range(0, sx.size(), 3):
		var a := wi[sx[ti]]
		var b := wi[sx[ti + 1]]
		var c := wi[sx[ti + 2]]
		if a == b or b == c or a == c:
			continue
		var ks := [a, b, c]
		ks.sort()
		var h := hash(ks)
		if seen.has(h):
			continue
		seen[h] = true
		t.append_array(PackedInt32Array([a, b, c]))
	var fv := []
	var chains := []
	var old := {}
	for ci in cs.size():
		var pts: PackedVector3Array = net_chains[ci]["pts"]
		var vis := []
		for q in pts:
			var k: Vector3i = EN.key(q)
			if not idx.has(k):
				return {}
			vis.append(idx[k])
		chains.append({"id": ci, "closed": bool(net_chains[ci]["closed"])})
		old[ci] = cs[ci]
		var ts: PackedFloat32Array = EN.params(pts, cs[ci])
		var once := {}
		for j in vis.size():
			if once.has(vis[j]):
				continue
			once[vis[j]] = true
			fv.append([vis[j], ci, ts[j]])
	return {"v": v, "t": t, "fv": fv, "chains": chains, "old": old}


## (safe on a worker) A baked solid's mesh readied as its first drawing would: its edges' points tied in,
## its seams closed, its flat faces quads, lone triangles paired, turned outwards - then its weights,
## solver and shading for editing. {v, t, fv, cache, mesh}.
static func _prepare_edges(EN: GDScript, v: PackedVector3Array, t_in: PackedInt32Array, fv_in: Array, chains: Array, old: Dictionary, up: Array, mat: Material, exact := false, ref := [], raw := false) -> Dictionary:
	# (`raw`: its triangles kept just as they are - no seams closed, none paired - the safeguard's last resort)
	var t := t_in
	var fv := fv_in
	# (an exact copy's edges run through its own points, every one: nothing to tie in - 200 ms saved on a big piece)
	var tied = null if raw or exact else EN.tie_edges(v, t, fv, chains, old)
	if tied != null:
		t = tied["t"]
		fv = tied["fv"]
	var cs0: Dictionary = {} if raw else EN.close_seams(v, t, fv)
	if not cs0.is_empty():
		t = cs0["t"]
		fv = cs0["fv"]
	var area := 0.0
	for i in range(0, t.size(), 3):
		area += (v[t[i + 1]] - v[t[i]]).cross(v[t[i + 2]] - v[t[i]]).length() * 0.5
	var L := clampf(sqrt(area / 380.0), 0.003, 1.0) * 0.6
	var upv := Vector3(up[0], up[1], up[2])
	var feat0: Dictionary = {} if exact else EN.feature_edges(v, t, fv, chains, old)
	var rf: Dictionary = {} if exact or EN._open_edges(t) > 0 else EN.quad_caps(v, t, fv, feat0, L, upv.normalized() if upv != Vector3.ZERO else Vector3.ZERO, chains)
	if not rf.is_empty():
		var csq: Dictionary = EN.close_seams(rf["v"], rf["t"], rf["fv"])
		if EN._open_edges(csq["t"] if not csq.is_empty() else rf["t"]) > 0:
			rf = {}
	if not rf.is_empty():
		v = rf["v"]
		t = rf["t"]
		fv = rf["fv"]
	var cs: Dictionary = {} if raw or exact else EN.close_seams(v, t, fv)   # (after new caps only)
	if not cs.is_empty():
		t = cs["t"]
		fv = cs["fv"]
	# (lone triangles side by side made quads: the solid's edges by their curves' order, real corners)
	var featp: Dictionary = EN._chain_sides_open(fv)
	EN.corner_edges(v, t, featp)
	if not raw:
		t = EN.pair_quads(v, t, featp)
	if not exact:
		t = EN.orient(v, t)   # (an exact copy keeps the way its triangles faced)
		if not ref.is_empty() and _faces_away(v, t, ref):
			for i in range(0, t.size(), 3):
				var k := t[i + 1]
				t[i + 1] = t[i + 2]
				t[i + 2] = k   # (turned outwards the wrong way for an open piece: as the old one faced)
	t = _no_doubles(v, t)
	var all_edge := {}
	for e in fv:
		all_edge[int(e[0])] = true
	var feat: Dictionary = EN.feature_edges(v, t, fv, chains, old)
	var bw: Dictionary = EN.blend_weights(v, t, all_edge, feat, upv)
	var topo: Dictionary = EN.corner_topo(v.size(), t)
	var cache := {"n": v.size() * 3, "v": v, "t": t, "nb": EN.neighbours(t, v.size()), "last": PackedVector3Array(), "edge": all_edge,
		"bw": bw, "cg": EN.cg_setup(v, t, bw), "pv": v, "t_draw": t, "topo": topo, "topo_n": t.size()}
	var shaded: Array = EN.shaded_fast(v, t, topo, null, 40.0, true)
	return {"v": v, "t": t, "fv": fv, "cache": cache, "shaded": shaded, "mesh": with_lods(shaded, mat), "up": up}


## (worker) Triangles `t` without the ones that are another's same corners (either way round - back to
## back): two triangles in one place fight over which is drawn (z-fighting).
static func _no_doubles(v: PackedVector3Array, t: PackedInt32Array) -> PackedInt32Array:
	var seen := {}
	var out := PackedInt32Array()
	for i in range(0, t.size(), 3):
		var ks := [t[i], t[i + 1], t[i + 2]]
		ks.sort()
		var h := hash(ks)
		if seen.has(h):
			continue
		seen[h] = true
		out.append_array(PackedInt32Array([t[i], t[i + 1], t[i + 2]]))
	return out


## (worker) Whether mesh v/t mostly faces the other way from surface `ref` (arrays) where they overlap -
## by area, a few hundred triangles looked at.
static func _faces_away(v: PackedVector3Array, t: PackedInt32Array, ref: Array) -> bool:
	var sv: PackedVector3Array = ref[Mesh.ARRAY_VERTEX]
	var sx: PackedInt32Array = ref[Mesh.ARRAY_INDEX] if ref[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(sv.size()))
	if sx.size() < 3 or t.size() < 3:
		return false
	var box := AABB(sv[0], Vector3.ZERO)
	for q in sv:
		box = box.expand(q)
	var g := _tri_grid(sv, sx, maxf(box.size.length(), 1e-4))
	var same := 0.0
	var away := 0.0
	var step := maxi(1, t.size() / 3 / 300) * 3
	for i in range(0, t.size(), step):
		var cr := (v[t[i + 1]] - v[t[i]]).cross(v[t[i + 2]] - v[t[i]])
		var near := _nearest_on(g, sv, sx, (v[t[i]] + v[t[i + 1]] + v[t[i + 2]]) / 3.0)
		if int(near[1]) < 0:
			continue
		var si: int = near[1]
		var sn := (sv[sx[si + 1]] - sv[sx[si]]).cross(sv[sx[si + 2]] - sv[sx[si]])
		var d := cr.dot(sn)
		if d >= 0.0:
			same += cr.length()
		else:
			away += cr.length()
	return away > same


## A mesh from `arrays` (one surface, material `mat`) with levels of detail (each a coarser copy the renderer switches to as it gets small on
## screen - ImporterMesh's, as the game's imported models have). Safe on a worker.
static func with_lods(arrays: Array, mat: Material) -> ArrayMesh:
	# (its corners that are the same point with the same shading made one - a third the points to draw,
	# to store, to skin)
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	arrays = st.commit_to_arrays()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


## Every surface of `p` ink (a character's KIT_Ink shells - hidden in the game and here: ModelLooks.hide_ink).
static func _all_ink(p: MeshInstance3D) -> bool:
	if p.mesh == null or p.mesh.get_surface_count() == 0:
		return false
	for si in p.mesh.get_surface_count():
		var m := p.mesh.surface_get_material(si)
		if m == null or not m.resource_name.to_lower().contains("ink"):
			return false
	return true


## A finished conversion put in place: the part made an ECurve object - its curves (edges) added, its
## mesh, drawn and ready to edit. A skinned part keeps its skin and its old mesh as where its weights come
## from (put back on its new mesh when the object's saved).
func _convert_apply(p: MeshInstance3D, r: Dictionary) -> void:
	if not is_instance_valid(p) or not p.is_inside_tree():
		return
	var from = p.get_meta("convert_from") if p.has_meta("convert_from") else null
	p.remove_meta("convert_from")
	if p.has_meta("curve_solid") or (from != null and from != p.mesh):
		convert_parts([p])   # (edited while it was worked out: made again from what it is now)
		return
	if r.has("error"):
		p.set_meta("ecurve_failed", str(r["error"]))
		ed._say("%s stays a mesh: %s." % [p.name, r["error"]])
		ed._fill_parts()
		_refresh_panel()
		return
	var ids := []
	var chains := []
	var c0 := {}
	var cs: Array = r["curves"]
	for ci in cs.size():
		var c: Dictionary = _fresh((cs[ci] as Dictionary).duplicate(true))
		c["name"] = "%s edge %d" % [p.name, ci + 1]
		if p != null and p.get_parent() != ed.model:
			pass
		curves.append(c)
		ids.append(int(c["id"]))
		chains.append({"id": int(c["id"]), "closed": bool(r["closed"][ci])})
		c0[str(int(c["id"]))] = to_json([c])[0]
	var vv: PackedVector3Array = r["v"]
	var flat := []
	flat.resize(vv.size() * 3)
	for i in vv.size():
		flat[i * 3] = vv[i].x
		flat[i * 3 + 1] = vv[i].y
		flat[i * 3 + 2] = vv[i].z
	var net_id := int(Time.get_ticks_usec() % 2000000000)
	var spec := {"kind": "edges", "ids": ids, "net": net_id, "chains": chains, "c0": c0, "mesh": {"v": flat, "t": Array(r["t"])}, "fv": r["fv"],
		"tied": true, "qcaps": true, "sealed": true, "paired": true, "oriented": true, "dense": int(r.get("dense", 0)), "converted": true}
	if r.get("up", [0, 0, 0]) != [0, 0, 0]:
		spec["up"] = r["up"]
	if str(p.get_meta("ecurve_bone", "")) != "":
		spec["bone_name"] = str(p.get_meta("ecurve_bone"))
	var m: ArrayMesh = r["mesh"]
	if p.mesh != null and _has_colors(p.mesh) and not p.has_meta("paint_src"):
		p.set_meta("paint_src", [[p.mesh, Transform3D.IDENTITY]])   # (painted - a generator's zones: put back on its new mesh, _paint_step)
	var skin: Skin = p.skin if p.skin != null else (p.get_meta("src_skin") if p.has_meta("src_skin") else null)
	if skin != null:
		# (a skinned part: its old mesh where its weights come from, its skin kept for saving - bone
		# associations; drawn at rest while it's edited)
		p.set_meta("weight_src", p.mesh)
		p.set_meta("ecurve_skin", skin)
		p.skin = null
		spec["bone"] = "auto"
	_edge_bases()[net_id] = r["cache"]
	p.mesh = m
	p.set_meta("curve_solid", spec)
	p.set_meta("curve_solid_key", _solid_key(spec))
	var ja: Array = get_meta("join_after", [])
	ja.append(p)
	set_meta("join_after", ja)   # (once all are made: those meeting along an edge joined)
	layer.queue_redraw()
	ed.view.request()
	# (the lists made again once all are done - not after each of hundreds of pieces)
	if (get_meta("convert_queue", []) as Array).is_empty():
		ed._fill_parts()
		_refresh_panel()
	else:
		set_meta("panel_due", true)
