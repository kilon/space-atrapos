class_name AssetCatalog
extends RefCounted
## Finding the game's asset files. (Once also the catalog of every 2D sprite that the Library's asset
## browser listed - gone with the 2D game's sprites.)


## The first of `paths` that exists ("" if none does).
static func first_file(paths: Array) -> String:
	for p in paths:
		if ResourceLoader.exists(p):
			return p
	return ""
