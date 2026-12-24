class_name CosmosModels
extends RefCounted
## The characters' models for the 3D game, made cheap to draw: Stage3D's
## model (made by the game's code, Stage3D.Characters - one surface a material: the pirate has 18)
## merged, once a run, into one physically based surface - each part's
## albedo in its vertices (COLOR), its metallic, roughness and glow in CUSTOM0
## (Stage3D.surface_look), the old ink outline left out - drawn by pbr_vc.
## Skinning kept (bones, weights, the same skin). A crowd of characters is
## one draw each instead of a dozen and more.
## Clean, as new (pbr_vc): each part exactly its own colour - nothing baked into the
## vertices but the look; each vertex at rest in CUSTOM1 - the surfaces' fine relief
## (brushed metal, rubber, cloth) stays put on the parts as they move; the shared
## noise (Cosmos.noise_ready) given to the materials once it's made.
## Recolourable: each vertex's slot in CUSTOM0.w (1 armour, 2 accent, 3 glow)
## - apply(root, id, colours) gives the model a material that sets them
## (pbr_vc's recolor_* parameters): the towns' people in their empire's colours.
##   CosmosModels.apply(model_root, "pirate")
##   CosmosModels.apply(model_root, "player", [main, accent, glow])
## Modular: `hide` leaves out the parts whose material starts with one of
## its prefixes - the Minoan android carries its rifle, bow or labrys (gear of their own, merged on)
##   CosmosModels.apply(root, "minoan", [], ["MIN_Bow", "MIN_Axe"])
## - and "gear:<id>" leaves out that gear (the automaton's rifle, another weapon in its hands: EquipRig), "bone:<name>"
## whatever rides on that bone (the pirate's own gun, "bone:gun": a kit's weapon in its stead).

const PBR := preload("res://shaders/pbr_vc.gdshader")

static var _meshes := {}         # id -> ArrayMesh


## A character's merged meshes and its table forgotten (its model.json changed: the mesh editor
## saved its materials) - made again the next time one is dressed.
static func forget(id: String) -> void:
	if Stage3D.is_gear(id):   # (a gear changed: the characters wearing it merged anew)
		for who in Stage3D.info(id).get("for", []):
			if str(who) != id:
				forget(str(who))
	for k in _meshes.keys():
		if str(k) == id or str(k).begins_with(id + "|"):
			_meshes.erase(k)
	Stage3D._infos.erase(id)
static var _mats: Array = []
static var _tinted := {}         # str(colours) -> ShaderMaterial
static var _noise: Texture3D = null


## Gives the model under `root` (its "Body" mesh) the merged mesh.
static func apply(root: Node, id: String, recolor: Array = [], hide: Array = []) -> void:
	var mi: MeshInstance3D = root.find_child("Body", true, false)
	if mi == null:
		return
	root.set_meta("model_id", id)   # (which character it is: the Live Editor's Animation tab)
	var src: Mesh = mi.mesh
	var extra := _bound_parts(root, mi)
	var gear: Array = []
	if extra.is_empty():
		hide = hides_in(src, hide, id)   # (only what it has, as merged() keeps it: looked for by any other name it was never
		                                 # found, and each person made had its whole body and gear merged again - 13-70 ms)
	if not _meshes.has(id + ("|" + ",".join(hide) if not hide.is_empty() else "")):
		gear = gear_parts(id, hide, mi.get_node_or_null(mi.skeleton) as Skeleton3D)   # (its gear - assets of their own: merged with it, one draw)
		extra.append_array(gear)
	if not extra.is_empty():
		# (parts added in the mesh editor and skinned to its skeleton: drawn as the Body, merged into it)
		if not _meshes.has(id + ("|" + ",".join(hide) if not hide.is_empty() else "")):
			src = _with_parts(mi, extra)
		for e: MeshInstance3D in extra:
			e.visible = false
	for g: MeshInstance3D in gear:
		g.free()   # (read: its mesh is in the merge)
	var m := merged(id, src, hide, _off_bones(mi, hide))
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON   # (stands on the ground: its shadow under it - the sun's reaches 140 m on foot)
	if _mats.is_empty():
		var m0 := ShaderMaterial.new()
		m0.shader = PBR
		_mats = [m0]
	var mat: ShaderMaterial = _mats[0]
	if not recolor.is_empty():
		var key := str(recolor)
		if not _tinted.has(key):
			var mt := ShaderMaterial.new()
			mt.shader = PBR
			for k in 3:
				var c: Color = recolor[k]
				var l := c.srgb_to_linear()
				mt.set_shader_parameter(["recolor_main", "recolor_accent", "recolor_glow"][k], Color(l.r, l.g, l.b, c.a))
			if _noise != null:
				_grain(mt)
			_tinted[key] = mt
		mat = _tinted[key]
	_give_noise()
	for i in m.get_surface_count():
		mi.set_surface_override_material(i, mat)


## (Morpheas) One part of a character in parts (`mi`: android/build.gd's split) drawn as the game draws the whole: its
## surfaces merged into the physically based one, its own mesh, nothing kept.
static func apply_part(mi: MeshInstance3D, id: String) -> void:
	mi.mesh = _merge(id, mi.mesh, [], {})
	if _mats.is_empty():
		var m0 := ShaderMaterial.new()
		m0.shader = PBR
		_mats = [m0]
	_give_noise()
	for i in mi.mesh.get_surface_count():
		mi.set_surface_override_material(i, _mats[0])


## `id`'s gear (its facts' "gear": the weapons and carried pieces it has - each an asset of its own on its own skeleton,
## made by the game's code: the automaton's rifle, the Minoan's rifle, bow, quiver and labrys, the Minotaur's labrys),
## put on at run time - change a gear and the character stays.
## Their meshes as MeshInstance3Ds outside any tree (free them once merged), bound to `sk` (the character's skeleton):
## a gear on its own skeleton (its facts' "socket") placed on its socket bone at rest - its root on the socket, each
## other bone on the wearer's bone of the same name where it has one (the automaton's rifle folding with its clips),
## else riding the socket; an older gear made on the character's own skeleton bound by its bones' names.
static func gear_parts(id: String, hide: Array = [], sk: Skeleton3D = null) -> Array:
	var out: Array = []
	for g in Stage3D.info(id).get("gear", []):
		if hide.has("gear:" + str(g)):
			continue   # (left out: another weapon in its hands)
		var ps := Stage3D.gear_scene(str(g))
		if ps == null:
			continue
		var socket := str(Stage3D.info(str(g)).get("socket", ""))
		var r := ps.instantiate()
		for n in r.find_children("*", "MeshInstance3D", true, false):
			var p := n as MeshInstance3D
			if p.mesh == null or p.skin == null:
				continue
			var c := MeshInstance3D.new()
			c.set_meta("gear", str(g))
			if socket == "":
				c.mesh = p.mesh
				c.skin = p.skin
			elif sk != null and sk.find_bone(socket) >= 0:
				var on := on_socket(p.mesh, p.skin, sk, socket, str(Stage3D.info(str(g)).get("root", "")))
				c.mesh = on[0]
				c.skin = on[1]
			else:
				c.free()
				continue
			out.append(c)
		r.free()
	return out


## A gear's mesh (`mesh`, skinned by `skin` to its own skeleton - its root `root` at the origin) on skeleton `sk`'s bone
## `socket`: [the mesh moved to where the socket is at rest, a Skin naming `sk`'s bones - the root's and every bone the
## skeleton hasn't on the socket, the others on their namesakes - each bind the inverse of that bone's rest].
static func on_socket(mesh: Mesh, skin: Skin, sk: Skeleton3D, socket: String, root := "") -> Array:
	var at := _global_rest(sk, sk.find_bone(socket))
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for k in vs.size():
			vs[k] = at * vs[k]
		a[Mesh.ARRAY_VERTEX] = vs
		if a[Mesh.ARRAY_NORMAL] != null:
			var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for k in ns.size():
				ns[k] = (at.basis * ns[k]).normalized()
			a[Mesh.ARRAY_NORMAL] = ns
		a[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_name(i, mesh.surface_get_name(i))
		out.surface_set_material(i, mesh.surface_get_material(i))
	var s := Skin.new()
	for k in skin.get_bind_count():
		var nm := str(skin.get_bind_name(k))
		var b := sk.find_bone(nm) if nm != root else -1
		if b < 0:
			nm = socket
			b = sk.find_bone(socket)
		s.add_named_bind(nm, _global_rest(sk, b).affine_inverse())
	return [out, s]


## Bone `b`'s rest in its skeleton's space (its parents' rests down to it - read off the tree too).
static func _global_rest(sk: Skeleton3D, b: int) -> Transform3D:
	var t := Transform3D.IDENTITY
	while b >= 0:
		t = sk.get_bone_rest(b) * t
		b = sk.get_bone_parent(b)
	return t


## `model` (character `id`'s, unmerged - its own materials: the menus' model view, the stage) with its gear on: each a
## MeshInstance3D on its skeleton, in the gear's own materials (apply() merges them instead, in play). `hide`: as
## apply()'s ("gear:<id>" - that one left off; a prefix - a gear all of whose materials start with it left off).
static func wear(model: Node, id: String, hide: Array = []) -> void:
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null:
		return
	for g: MeshInstance3D in gear_parts(id, hide, sk):
		var gid := str(g.get_meta("gear", id))
		var names: Array = (Stage3D.info(gid).get("materials", {}) as Dictionary).keys()
		if not names.is_empty() and names.all(func(nm): return hide.any(func(h): return str(nm).begins_with(str(h)))):
			g.free()   # (a weapon hidden by its materials' prefix: the Minoan's other two)
			continue
		g.name = "Gear"
		sk.add_child(g)
		g.skeleton = NodePath("..")
		var mats := Stage3D.materials(gid, g.mesh)
		for i in mats.size():
			g.set_surface_override_material(i, mats[i])


## The materials of the gear character `id` wears (their names: MIN_RifleBody...).
static func gear_materials(id: String) -> Array:
	var out: Array = []
	for g in Stage3D.info(id).get("gear", []):
		out.append_array((Stage3D.info(str(g)).get("materials", {}) as Dictionary).keys())
	return out


## The other meshes under `root` skinned to the Body's skeleton (parts saved with weights).
static func _bound_parts(root: Node, body: MeshInstance3D) -> Array:
	var out := []
	var sk := body.get_node_or_null(body.skeleton)
	if sk == null or body.skin == null:
		return out
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var p := n as MeshInstance3D
		if p == body or p.mesh == null or p.skin == null or p.get_node_or_null(p.skeleton) != sk:
			continue
		out.append(p)
	return out


## The Body's mesh with parts `extra`'s surfaces added - their bones named as the Body's skin
## names them, as many a vertex as the Body's.
static func _with_parts(body: MeshInstance3D, extra: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	var src: Mesh = body.mesh
	var per := 4
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i)
		var nv: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if a[Mesh.ARRAY_BONES] != null and nv > 0:
			per = (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / nv
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(i))
	var skin: Skin = body.skin
	var sk := body.get_node(body.skeleton) as Skeleton3D
	var bind_of := {}   # bone -> the Body's bind
	for k in skin.get_bind_count():
		var b := skin.get_bind_bone(k)
		bind_of[b if b >= 0 else sk.find_bone(skin.get_bind_name(k))] = k
	for p: MeshInstance3D in extra:
		var map := PackedInt32Array()   # its bind -> the Body's
		for k in p.skin.get_bind_count():
			var b := p.skin.get_bind_bone(k)
			if b < 0:
				b = sk.find_bone(p.skin.get_bind_name(k))
			map.append(bind_of.get(b, 0))
		for i in p.mesh.get_surface_count():
			var a := p.mesh.surface_get_arrays(i)
			var nv: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			if a[Mesh.ARRAY_BONES] == null or nv == 0:
				continue
			var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var pp := bs.size() / nv
			var same := pp == per
			for k in map.size():
				if map[k] != k:
					same = false
					break
			if same:
				# (skinned with the Body's own skin - an ECurve object's solids: its bones as they are, no
				# vertex by vertex renumbering - 90 ms saved on a character of ninety solids)
				a[Mesh.ARRAY_TANGENT] = null
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
				out.surface_set_material(out.get_surface_count() - 1, p.mesh.surface_get_material(i))
				continue
			var nb := PackedInt32Array()
			var nw := PackedFloat32Array()
			for v in nv:
				for k in per:
					nb.append(map[bs[v * pp + k]] if k < pp and bs[v * pp + k] < map.size() else 0)
					nw.append(ws[v * pp + k] if k < pp else 0.0)
			a[Mesh.ARRAY_BONES] = nb
			a[Mesh.ARRAY_WEIGHTS] = nw
			a[Mesh.ARRAY_TANGENT] = null
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
			out.surface_set_material(out.get_surface_count() - 1, p.mesh.surface_get_material(i))
	return out


## The noise for the surfaces' fine relief, once Cosmos has made it (till then pbr_vc's own).
static func _give_noise() -> void:
	if _noise != null:
		return
	_noise = Cosmos.noise_ready()
	if _noise == null:
		return
	for m in _mats + _tinted.values():
		_grain(m)


static func _grain(m: ShaderMaterial) -> void:
	m.set_shader_parameter("noise_tex", _noise)
	m.set_shader_parameter("has_noise", 1.0)


static func merged(id: String, src: Mesh, hide: Array = [], off := {}) -> ArrayMesh:
	hide = hides_in(src, hide, id)   # (only what it has: a model with no such parts shares its plain merge)
	var key := id + ("|" + ",".join(hide) if not hide.is_empty() else "")
	if _meshes.has(key):
		return _meshes[key]
	var out := _merge(id, src, hide, off)
	_meshes[key] = out
	return out


## Of prefixes `hide`, those some surface of `src` is named by (its material) - or, `id` given, some material of the
## gear `id` wears (merged on with it: the Minoan's weapons) - what hiding them changes.
static func hides_in(src: Mesh, hide: Array, id := "") -> Array:
	if hide.is_empty() or src == null:
		return []
	var out: Array = []
	var worn: Array = gear_materials(id) if id != "" else []
	for h in hide:
		if str(h).begins_with("gear:") or str(h).begins_with("bone:"):
			out.append(h)   # (a gear or a bone's parts left out: kept - it's a variant of its own)
			continue
		if worn.any(func(nm): return str(nm).begins_with(str(h))):
			out.append(h)
			continue
		for i in src.get_surface_count():
			var mt := src.surface_get_material(i)
			if mt and mt.resource_name.begins_with(str(h)):
				out.append(h)
				break
	return out


## (worker) A character's merged mesh made from its scene `ps` - its Body and the parts skinned with it
## (an ECurve object's solids) - nothing remembered: Stage3D.warm makes it there, keep() keeps it.
## Stage3D.info(id) read before (on the main thread).
static func premerge(ps: PackedScene, id: String, hide: Array = []) -> ArrayMesh:
	if ps == null:
		return null
	var root := ps.instantiate()
	var body: MeshInstance3D = root.find_child("Body", true, false)
	var out: ArrayMesh = null
	if body and body.mesh:
		var extra := _bound_parts(root, body)
		var gear := gear_parts(id, hide, body.get_node_or_null(body.skeleton) as Skeleton3D)
		extra.append_array(gear)
		out = _merge(id, _with_parts(body, extra) if not extra.is_empty() else body.mesh, hide, _off_bones(body, hide))
		for g: MeshInstance3D in gear:
			g.free()
	root.free()
	return out


## A merged mesh premerge() made kept as `id`'s (`hide`: the variant with those parts hidden) - unless
## one's been made meanwhile.
static func keep(id: String, m: ArrayMesh, hide: Array = []) -> void:
	var key := id + ("|" + ",".join(hide) if not hide.is_empty() else "")
	if m != null and not _meshes.has(key):
		_meshes[key] = m


## (Loading) Your own body merged on a worker while the world's set up (230 ms of a frame as you were set down):
## [task, [mesh, hide]...] - body_in takes them, waiting if it must.
static func body_ahead() -> Array:
	var todo: Array = []
	for hide: Array in [[], ["gear:rifle"]]:
		if not _meshes.has("player" + ("|" + ",".join(hide) if not hide.is_empty() else "")):
			todo.append([null, hide])
	if todo.is_empty() or not Stage3D.has_model("player"):
		return []
	var ps := Stage3D._scene("player")
	Stage3D.info("player")   # (read here, on the main thread; its gear's too)
	gear_materials("player")
	for g in Stage3D.info("player").get("gear", []):
		Stage3D.info(str(g))
		Stage3D.gear_scene(str(g))
	return [Jobs.add(func():
		for t in todo:
			t[0] = premerge(ps, "player", t[1]), true, "your body"), todo]


static func body_in(ahead: Array) -> void:
	if ahead.is_empty():
		return
	Jobs.wait(ahead[0])
	for t in ahead[1]:
		keep("player", t[0], t[1])


## (Loading) `id`'s variants with parts hidden (`hides`: each a list of prefixes - a person's weapons)
## merged on a worker, as merged() would make them in play - the first armed android out in a town was
## a frame of 20 ms. Only the variants its model has parts for (hides_in); awaitable.
static func warm_variants(tree: SceneTree, id: String, ps: PackedScene, hides: Array) -> void:
	if ps == null:
		return
	var names: Array = (Stage3D.info(id).get("materials", {}) as Dictionary).keys() + gear_materials(id)   # (its surfaces' materials and its gear's; read here: _merge reads it too)
	var want: Array = []
	for h: Array in hides:
		var hh: Array = h.filter(func(x): return names.any(func(nm): return str(nm).begins_with(str(x))))
		var key := id + ("|" + ",".join(hh) if not hh.is_empty() else "")
		if not hh.is_empty() and not _meshes.has(key) and not want.any(func(w): return w == hh):
			want.append(hh)
	if want.is_empty():
		return
	var got: Array = []
	got.resize(want.size())
	var tk := WorkerThreadPool.add_task(func():
		for i in want.size():
			got[i] = premerge(ps, id, want[i]), false, "CosmosModels: a person's variants")
	while not WorkerThreadPool.is_task_completed(tk):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(tk)
	for i in want.size():
		keep(id, got[i], want[i])


## The mesh's bone indices (its skin's binds, or its skeleton's bones) that hide's "bone:<name>" entries leave out.
static func _off_bones(mi: MeshInstance3D, hide: Array) -> Dictionary:
	var off := {}
	var names: Array = hide.filter(func(h): return str(h).begins_with("bone:")).map(func(h): return str(h).trim_prefix("bone:"))
	if names.is_empty():
		return off
	var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	for nm in names:
		var bi := sk.find_bone(nm) if sk else -1
		if mi.skin == null:
			if bi >= 0:
				off[bi] = true
			continue
		for b in mi.skin.get_bind_count():
			if str(mi.skin.get_bind_name(b)) == nm or (bi >= 0 and mi.skin.get_bind_bone(b) == bi):
				off[b] = true
	return off


static func _merge(id: String, src: Mesh, hide: Array, off_bones := {}) -> ArrayMesh:
	var table: Dictionary = Stage3D.info(id).get("materials", {})
	for g in Stage3D.info(id).get("gear", []):   # (its gear's colours: theirs where it hasn't the material itself)
		var gt: Dictionary = Stage3D.info(str(g)).get("materials", {})
		if not gt.is_empty():
			table = table.duplicate()
			for k in gt:
				if not table.has(k):
					table[k] = gt[k]
	var parts: Array = []
	for i in src.get_surface_count():
		var nm := src.surface_get_material(i).resource_name if src.surface_get_material(i) else ""
		var look := Stage3D.surface_look(nm, str(table.get(nm, {}).get("kind", "toon")))
		# (a material edited in the mesh editor: its own metal, roughness and glow - model.json's
		# table has them - over the look its name gives)
		var row: Dictionary = table.get(nm, {})
		for k in [["metal", "metal"], ["rough", "rough"], ["emit", "emit"]]:
			if row.has(k[0]):
				look = look.duplicate()
				look[k[1]] = float(row[k[0]])
		if not look["hidden"] and not hide.any(func(h): return nm.begins_with(h)):
			parts.append([i, look, table.get(nm, {})])
	var out := ArrayMesh.new()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var custom := PackedFloat32Array()
	var rest := PackedFloat32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var idx := PackedInt32Array()
	for part in parts:
		var a := src.surface_get_arrays(part[0])
		var nm: String = src.surface_get_material(part[0]).resource_name if src.surface_get_material(part[0]) else ""
		var look: Dictionary = part[1]
		var c: Array = part[2].get("color", [0.8, 0.8, 0.8])
		var col := Color(c[0], c[1], c[2]).srgb_to_linear()   # (vertex colours are linear)
		var emit := float(look["emit"]) * float(part[2].get("strength", 1.0))
		var base := verts.size()
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		verts.append_array(vs)
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		norms.append_array(ns)
		bones.append_array(a[Mesh.ARRAY_BONES])
		weights.append_array(a[Mesh.ARRAY_WEIGHTS])
		var slot := 1.0 if nm.begins_with("AUT_Armor") else (2.0 if nm.begins_with("AUT_Red") else (3.0 if nm.begins_with("AUT_Glow") else 0.0))
		# (whole arrays at once, not a vertex at a time)
		var pc := PackedColorArray()
		pc.resize(vs.size())
		pc.fill(col)
		cols.append_array(pc)
		var four := PackedFloat32Array([look["metal"], look["rough"], emit, slot])
		while four.size() < vs.size() * 4:
			four.append_array(four)
		four.resize(vs.size() * 4)
		custom.append_array(four)
		rest.append_array(vs.to_byte_array().to_float32_array())
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if not off_bones.is_empty() and vs.size() > 0:
			var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bs.size() / vs.size()
			for t in range(0, ix.size(), 3):   # (a triangle on a bone left out - its first corner's main bone - dropped)
				var v := ix[t] * per
				var best := 0
				for j in per:
					if ws[v + j] > ws[v + best]:
						best = j
				if not off_bones.has(bs[v + best]):
					idx.append_array([ix[t] + base, ix[t + 1] + base, ix[t + 2] + base])
			continue
		if base == 0:
			idx.append_array(ix)
			continue
		var at0 := idx.size()
		idx.append_array(ix)
		for k in range(at0, idx.size()):
			idx[k] += base
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_CUSTOM0] = custom
	arr[Mesh.ARRAY_CUSTOM1] = rest
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = idx
	var fmt := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	out.surface_set_name(0, "pbr")
	LodKit.later(out, [arr], fmt)   # (its levels of detail: made on a worker, swapped in - LodKit)
	return out
