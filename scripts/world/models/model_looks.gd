class_name ModelLooks
extends RefCounted
## What ECurves (Morpheas's modelling) does to a model as it opens it so it looks as in the game: a character's ink
## shells (the character kit's KIT_Ink - laid on the surfaces they outlined, since the look has no outlines) drawn by
## nothing, as the game draws them (Stage3D.surface_look: hidden) - shown, they'd z-fight. Each ink material gets a
## hidden stand-in that knows it (meta "ink_of"), so a file is written with the ink itself (strip / unstrip).

static var _hidden_of := {}   # an ink material -> its hidden stand-in


## Model `path`'s parts under `root` as the game draws them (its ink hidden). Always false: nothing else to put on.
static func dress(_path: String, root: Node) -> bool:
	hide_ink(root)
	return false


static func hide_ink(root: Node) -> void:
	for mi: MeshInstance3D in ([root] if root is MeshInstance3D else []) + root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(si)
			if m and not m.has_meta("ink_of") and m.resource_name.to_lower().contains("ink"):
				mi.set_surface_override_material(si, hidden_for(m))


## The hidden stand-in for ink material `ink`.
static func hidden_for(ink: Material) -> ShaderMaterial:
	if not _hidden_of.has(ink):
		var h := ShaderMaterial.new()
		h.shader = Stage3D.HIDDEN
		h.resource_name = ink.resource_name
		h.set_meta("ink_of", ink)
		_hidden_of[ink] = h
	return _hidden_of[ink]


## (Before a model's written) The ink's hiding taken off - its own material back wherever a stand-in is (an override,
## or a surface's own: a part split from a hidden one takes the stand-in into its mesh) - [[part, surface, stand-in,
## override?]...] to put back (unstrip): a file keeps the ink's own material (the game knows ink by it).
static func strip(root: Node) -> Array:
	var out: Array = []
	for mi: MeshInstance3D in ([root] if root is MeshInstance3D else []) + root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var o := mi.get_surface_override_material(si)
			if o and o.has_meta("ink_of"):
				mi.set_surface_override_material(si, null)
				out.append([mi, si, o, true])
			var sm := mi.mesh.surface_get_material(si)
			if sm and sm.has_meta("ink_of"):
				mi.mesh.surface_set_material(si, sm.get_meta("ink_of"))
				out.append([mi, si, sm, false])
	return out


static func unstrip(kept: Array) -> void:
	for e in kept:
		if not is_instance_valid(e[0]):
			continue
		var mi: MeshInstance3D = e[0]
		if bool(e[3]):
			mi.set_surface_override_material(int(e[1]), e[2])
		else:
			mi.mesh.surface_set_material(int(e[1]), e[2])
