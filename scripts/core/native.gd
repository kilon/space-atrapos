extends RefCounted
## The game's native code (C++: native/src, built by native/build.py - Linux and Windows): what's worked out the most often.
## `make(&"AtrGround")` - one of its classes, or null where the library isn't there (then the scripts do it themselves:
## the same results to the last bit, slower). Loaded by up() at the start, on the main thread. No class name: preload it.

const LIB := "res://native/atrapos.gdextension"


static func up() -> bool:
	if ClassDB.class_exists(&"AtrGround"):
		return true
	if OS.get_environment("ATRAPOS_NATIVE") == "0" or not (OS.has_feature("linux") or OS.has_feature("windows")) or not OS.has_feature("x86_64"):
		return false
	if not FileAccess.file_exists(LIB) and not ResourceLoader.exists(LIB):
		return false
	return GDExtensionManager.load_extension(LIB) == GDExtensionManager.LOAD_STATUS_OK


static func make(kind: StringName) -> RefCounted:
	if not ClassDB.class_exists(kind) or OS.get_environment("ATRAPOS_NATIVE") == "0":
		return null
	return ClassDB.instantiate(kind)
