class_name ModelLooks
extends RefCounted
## What a model of the game wears (art/models/<family>/...): the materials the game dresses it in when it loads it - a
## ship in its empire's hull and glass, a station in its empire's, a town's buildings in the building shader's slots,
## a monster in its glow, an animal in its species' skin... The models' files keep their shapes and their zones (COLOR),
## not those materials: ECurves (Morpheas's modelling) dresses a model opened from art/models/ with them, so it looks as
## in the game (the game's own code dresses what it loads - this only mirrors it for the editor).
##   ModelLooks.dress(path, root)   # every part under root: its material_override, if the family has one for it

const DIR := "res://art/models/"


## Every MeshInstance3D under `root` of model `path` (an art/models/ file) in what the game puts on it. False - not a
## model of the game's (nothing done).
static func dress(path: String, root: Node) -> bool:
	hide_ink(root)
	if not path.begins_with(DIR):
		return false
	var any := false
	for mi: MeshInstance3D in ([root] if root is MeshInstance3D else []) + root.find_children("*", "MeshInstance3D", true, false):
		var m := material_for(path, str(mi.name))
		if m:
			mi.material_override = m
			any = true
	return any


static var _hidden: ShaderMaterial


## A character's ink (the Blender kit's KIT_Ink shells - laid on the surfaces they outlined, since the look has no
## outlines): drawn by nothing, as the game draws them (Stage3D.surface_look: hidden) - shown, they'd z-fight.
static func hide_ink(root: Node) -> void:
	for mi: MeshInstance3D in ([root] if root is MeshInstance3D else []) + root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(si)
			if m and m.resource_name.to_lower().contains("ink"):
				if _hidden == null:
					_hidden = ShaderMaterial.new()
					_hidden.shader = Stage3D.HIDDEN
				mi.set_surface_override_material(si, _hidden)


## (Before a model's written) The ink's hiding taken off - [[part, surface]...] to put back (unstrip): a file keeps
## the ink's own material (the game knows ink by it), not the editor's hiding.
static func strip(root: Node) -> Array:
	var out: Array = []
	if _hidden == null:
		return out
	for mi: MeshInstance3D in ([root] if root is MeshInstance3D else []) + root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			if mi.get_surface_override_material(si) == _hidden:
				mi.set_surface_override_material(si, null)
				out.append([mi, si])
	return out


static func unstrip(kept: Array) -> void:
	for e in kept:
		if is_instance_valid(e[0]):
			(e[0] as MeshInstance3D).set_surface_override_material(int(e[1]), _hidden)


## Part `part` of model `path`'s material (null: none of the game's - left as it is).
static func material_for(path: String, part: String) -> Material:
	var rel := path.trim_prefix(DIR)
	var family := rel.get_slice("/", 0)
	var id := path.get_file().get_basename()
	match family:
		"ships":
			if part.begins_with("Glass"):
				return EmpireKit.glass()
			return EmpireKit.mat("hull", _ship_emp(id))
		"stations":
			if part.begins_with("Windows"):
				return CosmosStation._glass_mat()
			return EmpireKit.mat("station", id if EmpireKit.LOOKS.has(id) else "")
		"interiors":
			var emp := id.get_slice("_", 0)
			return EmpireKit.mat("inside", emp if EmpireKit.LOOKS.has(emp) else "minoa")
		"gate":
			if part.begins_with("Band"):
				return CosmosStation._mat(Color(0.6, 0.8, 1.0), 0.0, 0.5, Color(0.6, 0.8, 1.0) * 4.0)
			return CosmosStation._mat(Color(0.5, 0.52, 0.56) if part.begins_with("Ring") else Color(0.3, 0.31, 0.34), 0.7, 0.45)
		"monsters":
			var m := ShaderMaterial.new()
			m.shader = CosmosMonster.SHADER
			var c: Variant = (EnemyTypes.MONSTERS.get(id, {}) as Dictionary).get("color", Color(0.6, 0.9, 0.6))
			m.set_shader_parameter("glow_color", c)
			return m
		"loot":
			return LootLook.material()
		"deposits":
			var d := ShaderMaterial.new()
			d.shader = DepositsLook.SHADER
			return d
		"towns", "build":
			var look := rel.get_slice("/", 1)
			return CosmosTown.material(look if CosmosTown.LOOKS.has(look) else "", family == "build")
		"fauna":
			return _animal(id, part)
		"flora":
			return _flora(part.begins_with("Leaves") or part.begins_with("Clump") or part.begins_with("Card"))
		"sea":
			return _painted()
	return null


## A ship's empire by its file: "<emp>_<small|big>_v<n>" ("independent": the independents'); your ship: the Minoans'.
static func _ship_emp(id: String) -> String:
	if id == "minoan_ship":
		return "minoa"
	var e := id.get_slice("_", 0)
	return "" if e == "independent" else e


## An animal's skin: the four with models of their own (their own shaders, the species' colours), else the kit's.
static func _animal(id: String, part: String) -> Material:
	var sp: Array = CosmosFauna.SPECIES.get({"mammoth": "mykelephas"}.get(id, id), [])
	var c1: Color = sp[8] if sp.size() > 9 else Color(0.6, 0.5, 0.4)
	var c2: Color = sp[9] if sp.size() > 9 else Color(0.4, 0.3, 0.2)
	match id:
		"fox":
			return CosmosFox.material(c1, c2)
		"mammoth":
			return CosmosMammoth.material(c1, c2)
		"aeromanta":
			return CosmosAeromanta.material(c1, c2)
		"dragonfly":
			var ms: Array = CosmosDragonfly.materials(c1, c2)
			return ms[1] if part.begins_with("Wing") and ms.size() > 1 else ms[0]
	if CosmosFauna.SPECIES.has(id):
		var rng := RandomNumberGenerator.new()
		rng.seed = 1
		return CreatureLook.material(CosmosFauna.species(id, rng))
	return _painted()


static var _flora_mats := {}


## A plant's: the planets' plant shaders (CosmosPlanet's) - its leaf cards cut into leaves (leaf_flora), the rest flora.
static func _flora(leaves: bool) -> ShaderMaterial:
	if not _flora_mats.has(leaves):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/world/leaf_flora.gdshader" if leaves else "res://shaders/world/flora.gdshader")
		_flora_mats[leaves] = m
	return _flora_mats[leaves]


static var _paint: StandardMaterial3D


## Their own colours (COLOR as albedo): the sea's life - its game shader draws each one by its instance (a shoal's
## fish, a swaying frond).
static func _painted() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.roughness = 0.8
	return _paint
