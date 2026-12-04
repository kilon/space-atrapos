class_name AssetProps
extends RefCounted
## A generated asset's properties: what it's like - for a ship its wings' type and shape, its cockpit, its frame's
## width, its emblem's size... - each a slider in Morpheas's inspector (by category, each with its default back).
## A generator declares them as a constant of its script (the file Morpheas shows for it):
##
##   const PROPS := [
##       ["Frame", [
##           ["frame_width", 1.0, 0.5, 2.0, "The main frame's width (x its own)."],     # a number: [key, default, min, max, about]
##           ["ribs", 6, 2, 12, "Ribs along the frame."],                                # an int default: whole steps
##           ["wing_type", 0, ["the empire's own", "delta", "swept"], "The wings' type."],   # a type: [key, index, [names], about]
##       ]],
##       ["Wings", [...]],
##   ]
##
## and reads them from the build's params - values(script, params): every key, the default where not set. The
## defaults are the asset as the game makes it (the game calls the generator without any): a property changes
## the asset only when it's moved. No shared state: the values travel with the build (builds run on workers, the
## game's beside Morpheas's).

const MIN_PROPS := 36          # each asset's at least (the user's rule, 2026-12-03)
const MIN_CATEGORIES := 3


## The script whose PROPS and PARTS `s` has: its own, or the one its PROPS_FROM names (one set of properties for two
## assets - a ship and its insides: what's changed on one is changed on the other).
static func source_of(s: Script) -> Script:
	if s == null:
		return null
	var k: Dictionary = s.get_script_constant_map()
	if k.get("PROPS_FROM") is String and ResourceLoader.exists(str(k["PROPS_FROM"])):
		var o: Variant = load(str(k["PROPS_FROM"]))
		if o is Script:
			return o
	return s


## The group the asset's values are kept in (the script with its PROPS): assets sharing one share their values.
static func group_of(s: Script) -> String:
	var src := source_of(s)
	return src.resource_path if src else ""


## The asset's properties as its collection shows them: its PROPS, then each part's own (its categories titled
## "<part> - <category>").
static func of(s: Script) -> Array:
	var src := source_of(s)
	if src == null:
		return []
	var p: Variant = src.get_script_constant_map().get("PROPS", [])
	var out: Array = (p as Array).duplicate() if p is Array else []
	if src != s:   # (sharing another's: its own after them - an insides' layout after its ship's)
		var own: Variant = s.get_script_constant_map().get("PROPS", [])
		if own is Array:
			out.append_array(own)
	for pt in AssetParts.of(s):
		if pt is Array and pt.size() >= 4:
			for c in pt[3]:
				if c is Array and c.size() >= 2:
					out.append(["%s - %s" % [str(pt[1]), str(c[0])], c[1]])
	return out


## Everything a build reads: the asset's properties and each part's shared ones.
static func full(s: Script) -> Array:
	return of(s) + AssetParts.all_generic(AssetParts.of(s))


## Every property as [category, its row] in order.
static func flat(schema: Array) -> Array:
	var out: Array = []
	for c in schema:
		if c is Array and c.size() >= 2 and c[1] is Array:
			for d in c[1]:
				out.append([str(c[0]), d])
	return out


static func count(schema: Array) -> int:
	return flat(schema).size()


## A row's default.
static func default_of(d: Array) -> Variant:
	return d[1]


## Whether a row is a type (a pick among names: its value the index).
static func is_choice(d: Array) -> bool:
	return d.size() >= 3 and d[2] is Array


static func defaults(schema: Array) -> Dictionary:
	var out := {}
	for e in flat(schema):
		out[str(e[1][0])] = e[1][1]
	return out


## The values a build uses: the defaults, then what `params` sets (as the row's kind: an int row whole, a type's
## index clamped to its names, a number clamped to its range).
static func values(s: Script, params: Dictionary) -> Dictionary:
	var out := values_of(full(s), params)
	for k in params:   # (a part instance's shape and warp - "wings#L.twist": its kind's row)
		var key := str(k)
		if key.ends_with("." + AssetParts.CAGE_KEY):   # (a part's shape curves: its cage's offsets, as they are)
			if not AssetParts.cage_of(params, key.trim_suffix("." + AssetParts.CAGE_KEY)).is_empty():
				out[key] = params[k]
		elif "#" in key and "." in key:
			var row := _generic_row(key.get_slice(".", 1))
			if not row.is_empty():
				out[key] = clean(row, params[k])
	return out


static func _generic_row(name: String) -> Array:
	for c: Array in AssetParts.GENERIC:
		for d: Array in c[1]:
			if str(d[0]) == name:
				return d
	return []


static func values_of(schema: Array, params: Dictionary) -> Dictionary:
	var out := {}
	for e in flat(schema):
		var d: Array = e[1]
		var k := str(d[0])
		out[k] = clean(d, params.get(k, d[1]))
	return out


## `v` as row `d` takes it.
static func clean(d: Array, v: Variant) -> Variant:
	if is_choice(d):
		return clampi(int(v), 0, (d[2] as Array).size() - 1)
	if d.size() < 4:
		return v
	if d[1] is int:
		return clampi(int(round(float(v))), int(d[2]), int(d[3]))
	return clampf(float(v), float(d[2]), float(d[3]))


## A value as it's shown: a type's name, a number to two places, an int whole.
static func shown(d: Array, v: Variant) -> String:
	if is_choice(d):
		var names: Array = d[2]
		return str(names[clampi(int(v), 0, names.size() - 1)])
	if d[1] is int:
		return str(int(v))
	return "%.2f" % float(v)


## What's wrong with a schema ("" - nothing): a row's shape, a default outside its range, a key twice, too few.
static func problems(schema: Array, at_least := MIN_PROPS) -> String:
	var seen := {}
	var cats := 0
	for c in schema:
		if not (c is Array and c.size() >= 2 and c[0] is String and c[1] is Array):
			return "a category isn't [name, [rows]]"
		cats += 1
	for e in flat(schema):
		var d: Array = e[1]
		if d.size() < 3 or not d[0] is String:
			return "a row isn't [key, default, ...]: %s" % str(d)
		var k := str(d[0])
		if seen.has(k):
			return "%s twice" % k
		seen[k] = true
		if is_choice(d):
			if not d[1] is int or int(d[1]) < 0 or int(d[1]) >= (d[2] as Array).size() or (d[2] as Array).size() < 2:
				return "%s: a type's default is an index into 2 or more names" % k
		elif d.size() >= 4:
			if not (d[1] is float or d[1] is int) or float(d[2]) >= float(d[3]) or float(d[1]) < float(d[2]) or float(d[1]) > float(d[3]):
				return "%s: its default %s isn't within %s..%s" % [k, str(d[1]), str(d[2]), str(d[3])]
		else:
			return "%s: a number needs [key, default, min, max, about]" % k
		if d.size() < (4 if is_choice(d) else 5) or str(d[d.size() - 1]).length() < 8:
			return "%s: no description (its last field)" % k
	if seen.size() < at_least:
		return "%d properties - at least %d" % [seen.size(), at_least]
	if cats < MIN_CATEGORIES:
		return "%d categories - at least %d" % [cats, MIN_CATEGORIES]
	return ""


## What's wrong with an asset's properties and its parts' ("" - nothing): its own (problems), each part's own and
## shared (each at least MIN_PROPS), a key twice anywhere.
static func problems_all(s: Script) -> String:
	var why := problems(of(s))
	if why != "":
		return why
	var why2 := problems(full(s), 0)
	if why2 != "":
		return why2
	for pt in AssetParts.of(s):
		if not (pt is Array and pt.size() >= 4 and pt[0] is String and pt[1] is String and pt[2] is String and pt[3] is Array):
			return "a part isn't [id, label, category, [categories]]"
		var w := problems(AssetParts.schema_of(AssetParts.of(s), str(pt[0])), MIN_PROPS)
		if w != "":
			return "part %s: %s" % [str(pt[0]), w]
	return ""


## Values other than the default for row `d` to try (a type: each other one; a number: moved()).
static func others(d: Array) -> Array:
	if is_choice(d):
		return range((d[2] as Array).size()).filter(func(i: int) -> bool: return i != int(d[1]))
	return [moved(d)]


## A value other than the default for row `d` (the end of its range furthest from it; a type: the next one).
static func moved(d: Array) -> Variant:
	if is_choice(d):
		return (int(d[1]) + 1) % (d[2] as Array).size()
	var lo := float(d[2])
	var hi := float(d[3])
	var v := hi if absf(hi - float(d[1])) >= absf(float(d[1]) - lo) else lo
	return int(v) if d[1] is int else v


## A fingerprint of what a build made (its surfaces' points - or a node's meshes, multimeshes and children's): the
## same asset, the same number.
static func fingerprint(r: Dictionary) -> int:
	var h := 0
	for sf in r.get("surfaces", []):
		if not sf is Dictionary:
			continue
		if sf.get("arrays") is Array:
			h = hash([h, _arrays_hash(sf["arrays"])])
		if sf.get("mesh") is Mesh:
			h = hash([h, _mesh_hash(sf["mesh"])])
		for k in ["xform", "scale", "custom"]:
			if sf.has(k):
				h = hash([h, var_to_str(sf[k])])
		if sf.get("material") is Material:
			h = hash([h, _mat_hash(sf["material"])])
	for t in r.get("textures", []):
		var tex: Variant = t.get("texture") if t is Dictionary else t
		if tex is Texture2D and (tex as Texture2D).get_image():
			h = hash([h, (tex as Texture2D).get_image().get_data()])
		elif t is Dictionary:
			h = hash([h, var_to_str(t)])
	var n: Variant = r.get("node")
	if n is Node:
		h = hash([h, _node_hash(n)])
	return hash([h, _look_print(r, true)])


## What a build made as a shape: every point (to a millimetre) with its colour, wherever it is - the same however
## it's cut into surfaces or parts, in whatever order (a sum of each point's hash): the game's asset, cut into parts,
## the same number.
static func shape_print(r: Dictionary) -> int:
	var acc := [0]
	for sf in r.get("surfaces", []):
		if not sf is Dictionary:
			continue
		var xf := Transform3D.IDENTITY
		if sf.get("xform") is Transform3D:
			xf = sf["xform"]
		xf = xf * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(sf.get("scale", 1.0))), Vector3.ZERO)
		if sf.get("arrays") is Array:
			_sum_points(sf["arrays"], xf, acc)
		elif sf.get("mesh") is Mesh:
			for i in (sf["mesh"] as Mesh).get_surface_count():
				_sum_points((sf["mesh"] as Mesh).surface_get_arrays(i), xf, acc)
	var n: Variant = r.get("node")
	if n is Node3D:
		for mi: MeshInstance3D in (n as Node).find_children("*", "MeshInstance3D", true, false):
			if mi.mesh:
				for i in mi.mesh.get_surface_count():
					_sum_points(mi.mesh.surface_get_arrays(i), (n as Node3D).transform * AssetParts._to_root(mi, n), acc)
		for mm: MultiMeshInstance3D in (n as Node).find_children("*", "MultiMeshInstance3D", true, false):
			if mm.multimesh:
				acc[0] = acc[0] + hash([mm.multimesh.instance_count, mm.multimesh.buffer])
	for t in r.get("textures", []):
		var tex: Variant = t.get("texture") if t is Dictionary else t
		if tex is Texture2D and (tex as Texture2D).get_image():
			acc[0] = acc[0] + hash((tex as Texture2D).get_image().get_data())
	return int(acc[0]) + _look_print(r)


## What a build made that isn't points (0 - nothing of the kind): its textures' pictures (each image, each slice) and
## what their viewports draw (the nodes make() makes: their materials' parameters set, their sizes - looked at here,
## on the main thread, then freed), its particles' settings (GPU and CPU: amounts, lifetimes, speeds, their process
## materials, their meshes) - and with `lights`, its lights' (their colours and reach). Values as stored, a shader's
## parameters only where set (a uniform at its default: not there - a shader given new ones prints the same).
static func _look_print(r: Dictionary, lights := false) -> int:
	var h := 0
	var objs: Array = []
	var made: Array = []
	for t in r.get("textures", []):
		if not t is Dictionary:
			continue
		var keys: Array = (t as Dictionary).keys()
		keys.sort()
		for k in keys:
			var v: Variant = t[k]
			var ims: Array = v if v is Array else [v]
			for im in ims:
				if im is Image:
					h = hash([h, str(k), (im as Image).get_size(), (im as Image).get_format(), (im as Image).get_data()])
			if str(k) == "make" and v is Callable and OS.get_thread_caller_id() == OS.get_main_thread_id():
				var nd: Variant = (v as Callable).call()
				if nd is Node:
					made.append(nd)
					objs.append(nd)
					objs.append_array((nd as Node).find_children("*", "", true, false))
	var n: Variant = r.get("node")
	if n is Node:
		for c in [n] + (n as Node).find_children("*", "", true, false):
			if c is GPUParticles3D or c is CPUParticles3D or (lights and c is Light3D):
				objs.append(c)
	if objs.is_empty():
		return h
	# (every object's stored values, the resources they hold looked at in turn - each once)
	var skip := ["emitting", "seed", "light_energy", "script", "resource_path", "resource_name", "code", "owner"]
	var seen := {}
	var i := 0
	while i < objs.size() and i < 4000:
		var o: Object = objs[i]
		i += 1
		if o == null or seen.has(o.get_instance_id()):
			continue
		seen[o.get_instance_id()] = true
		h = hash([h, o.get_class()])
		for pr in o.get_property_list():
			var nm := str(pr["name"])
			if not int(pr["usage"]) & PROPERTY_USAGE_STORAGE or nm in skip or nm.contains("noise_tex"):
				continue
			# (a value, the arrays and dictionaries in it opened: an object in one looked at in turn, never hashed
			# itself - its id differs run to run)
			var vals: Array = [o.get(nm)]
			var j := 0
			while j < vals.size():
				var v: Variant = vals[j]
				j += 1
				if v == null:
					continue
				if v is Object:
					if v is Resource:
						objs.append(v)
					h = hash([h, nm, (v as Object).get_class()])
				elif v is Array:
					vals.append_array(v)
				elif v is Dictionary:
					var ks: Array = (v as Dictionary).keys()
					ks.sort()
					for kk in ks:
						h = hash([h, nm, str(kk)])
						vals.append(v[kk])
				else:
					h = hash([h, nm, v])
	for nd in made:
		(nd as Node).free()
	return h


static func _sum_points(a: Array, xf: Transform3D, acc: Array) -> void:
	if a.size() <= Mesh.ARRAY_VERTEX or not a[Mesh.ARRAY_VERTEX] is PackedVector3Array:
		return
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var cs: Variant = a[Mesh.ARRAY_COLOR] if a.size() > Mesh.ARRAY_COLOR else null
	var has_c: bool = cs is PackedColorArray and (cs as PackedColorArray).size() == vs.size()
	var s := 0
	for i in vs.size():
		var p := Vector3i(((xf * vs[i]) * 1000.0).round())
		s += hash([p, (cs as PackedColorArray)[i].to_rgba32() if has_c else 0])
	acc[0] = acc[0] + s


static func _arrays_hash(a: Array) -> int:
	var v: Variant = a[Mesh.ARRAY_VERTEX] if a.size() > Mesh.ARRAY_VERTEX else null
	var c: Variant = a[Mesh.ARRAY_COLOR] if a.size() > Mesh.ARRAY_COLOR else null
	return hash([hash(v) if v != null else 0, hash(c) if c != null else 0])


static func _mesh_hash(m: Mesh) -> int:
	var h := 0
	for s in m.get_surface_count():
		h = hash([h, _arrays_hash(m.surface_get_arrays(s))])
		var mt := m.surface_get_material(s)
		if mt:
			h = hash([h, _mat_hash(mt)])
	return h


## A material's values: a shader's parameters, a standard material's colour and numbers.
static func _mat_hash(m: Material) -> int:
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var vals := []
		for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
			var v: Variant = (m as ShaderMaterial).get_shader_parameter(str(u["name"]))
			vals.append(var_to_str(v) if not v is Object else str(v.get_class()))
		return hash(vals)
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return hash([b.albedo_color, b.metallic, b.roughness, b.emission, b.emission_energy_multiplier])
	return 0


static func _node_hash(n: Node) -> int:
	var h := 0
	if n is GeometryInstance3D and (n as GeometryInstance3D).material_override:
		h = hash([h, _mat_hash((n as GeometryInstance3D).material_override)])
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		h = hash([h, _mesh_hash((n as MeshInstance3D).mesh)])
		h = hash([h, (n as Node3D).transform])
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		h = hash([h, mm.instance_count, mm.buffer])
		if mm.mesh:
			h = hash([h, _mesh_hash(mm.mesh)])
	elif n is Node3D:
		h = hash([h, (n as Node3D).transform])
	for c in n.get_children():
		h = hash([h, _node_hash(c)])
	return h
