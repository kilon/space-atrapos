extends RefCounted
## ECurve materials (design §5): the registry of material ids, their permanent numbers, the definitions (a base + a
## stack of up to 8 generator layers) and the table texture the one shader reads them from - plus the palettes (an
## empire's colours as a ShaderMaterial's uniforms). No class_name: `preload("res://scripts/world/ecurve/ec_materials.gd")`.
##
## - An id is "<family>.<name>" ("empire.main", "building.wall"); a face's material is `mats[fm[f]]` of its object.
## - `number_of(id)`: the id's permanent number - data/ecurve/material_ids.json (append-only, the game's under 4096);
##   an id not there gets one from 4096 up, kept in user://ecurve/material_ids.json (mods', the user's).
## - The number is the material's row in the table texture and the mesher's CUSTOM0.x, so meshes cached on disk keep
##   their materials across sessions.
## - The table (§5.3): an RGBA32F image 64 texels wide, a row a material: 8 texels of base + 8 layers x 7 texels
##   (ROW_* below). One ImageTexture for the whole game, set on every palette material's `ec_table` sampler: a
##   definition changed (`define`) rewrites its row in place (`ImageTexture.update`) and shows everywhere at once - no
##   shader recompile, no new material.
## - Why a per-material sampler and not a `global uniform`: a global must be declared in project.godot before any
##   shader using it compiles - a running game (live reload) never sees a new project setting, and the shader would fail
##   to compile there. One shared ImageTexture on each material gives the same "edit once, seen everywhere".
## - Palettes (§5.3): `palette_mat(empire, kind)` - the same colours as EmpireKit.mat / LOOKS ("hull", "inside",
##   "station", "glass"); one ShaderMaterial per palette, shared; recolouring stays a parameter change.
## Static and plain data; `number_of`, `row_of`, `def_of` are safe on workers (a mutex round the registry).

const SHADER_PATH := "res://shaders/world/ecurve/ec_material.gdshader"
const GLASS_PATH := "res://shaders/world/ecurve/ec_glass.gdshader"
const IDS_PATH := "res://data/ecurve/material_ids.json"
## The user's own materials (Morpheas's Materials tool; design §5.5): {"v": 1, "materials": [definition JSON...]} -
## "mine.<name>" ids and game ids redefined. Read at first use; written by the tool (EditTarget: the game or a mod).
const MINE_PATH := "res://data/ecurve/materials.json"
const USER_IDS := "user://ecurve/material_ids.json"
const USER_FROM := 4096

## empire.gdshader's zones 0..14 (EmpireKit's enum MAIN .. ACCENT2), in order: a zone number is its index here.
const EMPIRE_ZONES := ["empire.main", "empire.accent", "empire.iron", "empire.steel", "empire.lamp", "empire.screen",
	"empire.roundel", "empire.banner", "empire.leather", "empire.cloth", "empire.leaves", "empire.hazard",
	"empire.frieze", "empire.gold", "empire.second"]
## building.gdshader's slots 0..25 (CosmosTown: WALL .. ROOF, 12 the kit's flames, 13 / 14 the town lamps' metal and
## flame, PIC .. LAWN, 25 a lit window), in order: a slot number is its index here.
const BUILDING_SLOTS := ["building.wall", "building.stone", "building.pale", "building.red", "building.black",
	"building.fresco", "building.trim", "building.dark", "building.horns", "building.wood", "building.jar",
	"building.roof", "building.flame", "building.lamp_metal", "building.lamp_flame", "building.picture",
	"building.gilt", "building.glass", "building.leaf", "building.bloom", "building.beam_ends", "building.painted",
	"building.water", "building.earth", "building.lawn", "building.lit_window"]

## The palette's colour slots (a colour parameter "p:<name>"; their index is the table's slot code) and the shader
## uniform each is: "p_<name>".
const PALETTE := ["main", "accent", "second", "iron", "steel", "gold", "lamp", "screen", "emblem_ground", "emblem_ink",
	"frieze_ground", "frieze_ink"]

## The layer kinds (§5.2) - their number in the table - and each kind's parameters, in the order they're stored
## (up to 7: texels 4 and 5). Appended only (numbers and param orders kept: rows already written stay valid). Track M
## added plaster, wood, flame and screen (the empires' and towns' lamps, radars and walls) and each kind's roughness /
## metal targets after its own params. `coord`: 0 UV (metres along the face), 1 UV2 (the face's 0..1), 2 the object's
## plane (metres); a gradient's also 3 height (object y), 4 x, 5 z. An index -1: the palette's (`emblem`, `frieze`).
const KINDS := ["", "solid", "gradient", "noise", "rect", "circle", "stripes", "grid", "hazard", "dots", "emblem",
	"frieze", "ashlar", "marble", "picture", "wear", "plaster", "wood", "flame", "screen"]
const PARAMS := {
	"solid": ["rough", "metal", "emit"],
	"gradient": ["mode", "coord", "angle", "start", "end", "rough", "metal"],
	"noise": ["type", "scale", "octaves", "lo", "hi", "rough", "metal"],
	"rect": ["x", "y", "w", "h", "soft", "coord", "rough"],
	"circle": ["x", "y", "r", "soft", "coord", "rough", "metal"],
	"stripes": ["width", "gap", "angle", "soft", "coord", "rough", "metal"],
	"grid": ["spacing", "width", "depth", "coord", "rough", "metal", "tone"],
	"hazard": ["width", "angle", "coord", "rough", "metal"],
	"dots": ["spacing", "r", "coord", "soft", "rough", "metal"],
	"emblem": ["index", "size", "style", "coord", "rough", "rim"],
	"frieze": ["index", "repeats", "coord", "rough"],
	"ashlar": ["w", "h", "joint", "tone", "style", "depth", "rough"],
	"marble": ["scale", "contrast", "rough", "palette"],
	"picture": ["index", "coord"],
	"wear": ["grime", "chips", "streaks", "scale"],
	"plaster": ["scale", "spall", "depth", "rough", "style"],
	"wood": ["scale", "rings", "rough"],
	"flame": ["flicker", "speed", "beacon", "tone", "strength"],
	"screen": ["rings", "grid", "sweep", "style"]}
## A new layer's parameters (the "Add layer" menu; a param missing from a definition reads as its default here).
const DEFAULTS := {
	"solid": {"rough": 0.6, "metal": 0.0, "emit": 0.0},
	"gradient": {"mode": 0.0, "coord": 1.0, "angle": 90.0, "start": 0.0, "end": 1.0, "rough": 0.6, "metal": 0.0},
	"noise": {"type": 0.0, "scale": 0.5, "octaves": 3.0, "lo": 0.3, "hi": 0.7, "rough": 0.7, "metal": 0.0},
	"rect": {"x": 0.5, "y": 0.5, "w": 0.6, "h": 0.3, "soft": 0.0, "coord": 1.0, "rough": 0.5},
	"circle": {"x": 0.5, "y": 0.5, "r": 0.3, "soft": 0.0, "coord": 1.0, "rough": 0.5, "metal": 0.0},
	"stripes": {"width": 0.1, "gap": 0.1, "angle": 0.0, "soft": 0.0, "coord": 0.0, "rough": 0.5, "metal": 0.0},
	"grid": {"spacing": 0.0, "width": 0.0, "depth": 0.003, "coord": 2.0, "rough": 0.6, "metal": 0.0, "tone": 1.0},
	"hazard": {"width": 0.15, "angle": 45.0, "coord": 2.0, "rough": 0.6, "metal": 0.0},
	"dots": {"spacing": 0.2, "r": 0.04, "coord": 0.0, "soft": 0.0, "rough": 0.5, "metal": 0.0},
	"emblem": {"index": -1.0, "size": 0.82, "style": 0.0, "coord": 1.0, "rough": 0.5, "rim": 1.0},
	"frieze": {"index": -1.0, "repeats": 0.0, "coord": 0.0, "rough": 0.5},
	"ashlar": {"w": 0.95, "h": 0.42, "joint": 0.009, "tone": 1.0, "style": 0.0, "depth": 1.0, "rough": 0.85},
	"marble": {"scale": 1.0, "contrast": 1.0, "rough": 0.22, "palette": 0.0},
	"picture": {"index": 1.0, "coord": 1.0},
	"wear": {"grime": 1.0, "chips": 1.0, "streaks": 1.0, "scale": 1.0},
	"plaster": {"scale": 1.0, "spall": 1.0, "depth": 1.0, "rough": 0.95, "style": 0.0},
	"wood": {"scale": 1.0, "rings": 9.0, "rough": 0.4},
	"flame": {"flicker": 1.0, "speed": 1.0, "beacon": 0.0, "tone": 0.0, "strength": 3.2},
	"screen": {"rings": 4.0, "grid": 1.0, "sweep": 1.0, "style": 0.0}}
## A new layer's colours and channels by kind (A, B; the channels it writes).
const KIND_LOOK := {
	"solid": ["p:main", Color(0, 0, 0), ["albedo", "rough", "metal"]],
	"gradient": ["p:main", "p:accent", ["albedo"]],
	"noise": [Color(0.45, 0.45, 0.45), Color(0.55, 0.55, 0.55), ["albedo"]],
	"rect": ["p:accent", Color(0, 0, 0), ["albedo"]],
	"circle": ["p:accent", Color(0, 0, 0), ["albedo"]],
	"stripes": ["p:accent", Color(0, 0, 0), ["albedo"]],
	"grid": [Color(0.7, 0.7, 0.7), Color(0, 0, 0), ["albedo", "height"]],
	"hazard": [Color(0.95, 0.85, 0.35), Color(0.25, 0.25, 0.25), ["albedo"]],
	"dots": ["p:steel", Color(0, 0, 0), ["albedo"]],
	"emblem": ["p:emblem_ink", "p:emblem_ground", ["albedo", "emit"]],
	"frieze": ["p:frieze_ink", "p:frieze_ground", ["albedo", "emit"]],
	"ashlar": [Color(0.55, 0.53, 0.5), Color(0, 0, 0), ["albedo", "rough", "height"]],
	"marble": [Color(0.73, 0.73, 0.73), Color(0, 0, 0), ["albedo", "rough"]],
	"picture": [Color(1, 1, 1), Color(0, 0, 0), ["albedo", "rough", "metal"]],
	"wear": [Color(0.73, 0.73, 0.73), "p:steel", ["albedo", "rough", "metal"]],
	"plaster": [Color(0.6, 0.55, 0.5), Color(0, 0, 0), ["albedo", "rough", "height"]],
	"wood": [Color(0.67, 0.52, 0.36), Color(0.55, 0.39, 0.27), ["albedo", "rough"]],
	"flame": ["p:lamp", Color(0, 0, 0), ["albedo", "rough", "emit"]],
	"screen": ["p:screen", Color(0, 0, 0), ["albedo", "rough", "metal", "emit"]]}
## The kinds a mask can be (ec_layers.gdshaderinc ec_mask: solid = faces turned up, gradient = height, noise, the
## shapes on UV / UV2, wear = grime's patches) - p0, p1 each's two numbers.
const MASK_KINDS := ["solid", "gradient", "noise", "rect", "circle", "stripes", "grid", "hazard", "dots", "wear"]
const BLENDS := ["mix", "multiply", "add", "screen", "overlay", "height"]
const CHANNELS := ["albedo", "rough", "metal", "emit", "height"]
const FLAGS := ["sway", "wind", "clean", "night", "day_fold", "lamp"]   # (night / day_fold / lamp: a town's lamps - lamp_lit, track D3)

## The table's row: 64 texels, RGBA32F.
const ROW := 64
const BASE := 8               # texels of base, then the layers
const LAYER_TEXELS := 7
const MAX_LAYERS := 8
## Base texels: 0 albedo (r, g, b, slot) - 1 (metal, rough, emit, alpha) - 2 emission colour (r, g, b, slot) -
## 3 (layer count, family 0 opaque / 1 glass, flags bits, layout version) - 4..7 free.
## A layer's texels (from BASE + 7 i): 0 (kind, on, blend, opacity) - 1 channels (albedo, rough, metal, emit) -
## 2 colour A (r, g, b, slot) - 3 colour B (r, g, b, slot) - 4 params 0..3 - 5 (params 4..6, the height channel) -
## 6 mask (kind, invert, p0, p1). A colour's slot: -1 the literal colour, else the PALETTE index.
const LAYOUT_V := 1

static var _lock := Mutex.new()
static var _ids := {}          # id -> number
static var _names := {}        # number -> id
static var _loaded := false
static var _defs := {}         # id -> a definition set by `define` (over the built-in ones)
static var _table: ImageTexture
static var _image: Image
static var _version := 0
static var _written := {}      # number -> true: its row is in the table
static var _grow_due := false
## Held by whoever reads or fills the table (_image, _written, _table): workers ask for numbers and make materials while the
## main thread puts rows in - unheld, now and then a crash (2026-12-24). Taken before _lock, never while holding it.
static var _fill := Mutex.new()
static var _mats := {}


# --- ids and numbers -------------------------------------------------------------------------------------------

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	for path in [IDS_PATH, USER_IDS]:
		if not FileAccess.file_exists(path):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary and (d as Dictionary).get("ids") is Dictionary:
			for k: String in d["ids"]:
				var n := int(d["ids"][k])
				if not _ids.has(k) and not _names.has(n):
					_ids[k] = n
					_names[n] = k
				elif _ids.has(k) and not _names.has(n):
					_names[n] = k   # (the user's number for what's the game's own since: its row kept - meshes are cached with it)
	_load_mine()


## The material's permanent number (its table row). An id never seen gets the next free number from 4096 up, written
## to the user's file at once (append-only: numbers cached on disk stay valid).
static func number_of(id: String) -> int:
	_lock.lock()
	_load()
	var n := int(_ids.get(id, -1))
	if n < 0:
		_merge_game_ids()   # (the game's file grown since it was read - a running game's live reload: its ids first)
		n = int(_ids.get(id, -1))
	if n < 0:
		n = USER_FROM
		while _names.has(n):
			n += 1
		_ids[id] = n
		_names[n] = id
		_save_user()
	_lock.unlock()
	_fill.lock()
	var missing := _image != null and not _written.has(n)
	var ask := missing and not _grow_due
	if ask:
		_grow_due = true
	_fill.unlock()
	if missing:
		if ask:   # (once a frame, however many: a camp's four new ones made the whole table four times - 300 ms)
			(func(): _grow()).call_deferred()   # (on the main thread: the rows past the table's end, or never written, put in)
	return n


## (the lock held) The game's id file read again when it changed since: ids new in it taken (numbers not yet used).
static func _merge_game_ids() -> void:
	var t := FileAccess.get_modified_time(IDS_PATH) if FileAccess.file_exists(IDS_PATH) else 0
	if t == 0 or t == int(Engine.get_meta("ec_ids_mtime", 0)):
		return
	Engine.set_meta("ec_ids_mtime", t)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(IDS_PATH))
	if d is Dictionary and (d as Dictionary).get("ids") is Dictionary:
		for k: String in d["ids"]:
			var n := int(d["ids"][k])
			if not _ids.has(k) and not _names.has(n):
				_ids[k] = n
				_names[n] = k


## The id of a number ("" when none).
static func id_of(n: int) -> String:
	_lock.lock()
	_load()
	var s := str(_names.get(n, ""))
	_lock.unlock()
	return s


## Every id known (the game's and the user's), by number.
static func all_ids() -> PackedStringArray:
	_lock.lock()
	_load()
	var ns := _names.keys()
	ns.sort()
	var out := PackedStringArray()
	for n in ns:
		if int(_ids.get(_names[n], -1)) == int(n):   # (not a second number of one: _load)
			out.append(_names[n])
	_lock.unlock()
	return out


static func _save_user() -> void:
	var mine := {}
	for n: int in _names:
		if n >= USER_FROM:
			mine[_names[n]] = n
	DirAccess.make_dir_recursive_absolute(USER_IDS.get_base_dir())
	var f := FileAccess.open(USER_IDS, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"v": 1, "ids": mine}, " "))


# --- definitions -----------------------------------------------------------------------------------------------

## A solid layer of `col` (a Color or "p:<slot>"), with its roughness, metal and glow.
static func solid(col: Variant, rough := 0.6, metal := 0.0, emit := 0.0) -> Dictionary:
	return {"kind": "solid", "on": true, "blend": "mix", "opacity": 1.0, "channels": ["albedo", "rough", "metal", "emit"],
		"color": col, "params": {"rough": rough, "metal": metal, "emit": emit}, "mask": null}


## A material: a base and its layers (§5.2).
static func material(id: String, layers: Array, family := "opaque", base := {}, flags := {}) -> Dictionary:
	var b := {"albedo": Color(0.5, 0.5, 0.5), "metal": 0.0, "rough": 0.6, "emit": 0.0, "alpha": 1.0, "emit_color": Color(1, 1, 1)}
	b.merge(base, true)
	return {"id": id, "name": id.get_slice(".", 1) if id.contains(".") else id, "family": family, "base": b,
		"flags": flags.duplicate(), "layers": layers}


## The game's own materials (track M): every empire zone, building slot and character material a stack of layers
## whose colours are palette slots, so each empire's / town's / character's look is the palette it's drawn with.
## - empire.*: empire.gdshader's zones - painted plates (mottled, seams on the palette's `panel`, masonry's blocks,
##   marble's veins, wear), iron / steel / gold, lamps and beacons (the face's aux colour: b the light's kind, g a
##   beacon's beat), the radar screen, the roundel's emblem and the banner's, the frieze, leather, cloth, leaves, hazard.
## - building.*: building.gdshader's slots in a town's palette (palette_mat(town, "town"): its 12 colours in PALETTE's
##   order - wall, stone, pale, red, black, fresco, trim, dark, horns, wood, jar, roof): plaster, cut stone (courses or
##   Mycenae's great blocks), paving, the fresco band, flames, pictures, gilt, glowing glass, leaves, water, earth, lawn.
## - char.*: the android kit's materials (data/ecurve/char_materials.json); the recolour ones (AUT_Armor / AUT_Red /
##   AUT_Glow..., the rifle's) palette slots (CHAR_SLOTS - palette_mat(skin, "char")); clean (no wear).
static func builtin(id: String) -> Dictionary:
	if id.begins_with("empire."):
		return _empire(id)
	if id.begins_with("building."):
		return _building(id)
	if id.begins_with("char."):
		return _char(id)
	if id.begins_with("nature.") or id.begins_with("flora."):
		return _nature(id)
	if id.begins_with("creature.") or id.begins_with("monster."):
		return _creature(id)
	if id.begins_with("pirate."):
		return _pirate(id)
	if id.begins_with("loot."):
		return _loot(id)
	return material(id, [])


## loot.* (loot_items_look.gd - what the dead leave, each thing its own model): raw meat, its fat, bone, fired clay,
## papyrus, wicker; and the item's own colours (the material made for it - CosmosLoot.item_material: its palette's main
## and accent its picture's two colours) painted, as metal, as a gem's glossy glow, as a glowing part. (loot.leather /
## cord / bronze: the old pouch's, gone 2026-12-16 - their numbers kept, never reused.)
static func _loot(id: String) -> Dictionary:
	match id:
		"loot.meat":
			return material(id, [solid(Color(0.5, 0.1, 0.08), 0.42), _mottle(9.0, 0.34, 0.66, 2), layer("noise", {"scale": 22.0, "octaves": 1.0, "lo": 0.55, "hi": 0.75},
				{"blend": "multiply", "color": _lin(0.7), "color2": _lin(1.0), "channels": ["albedo"]})], "opaque", {"albedo": Color(0.5, 0.1, 0.08), "rough": 0.42})
		"loot.fat":
			return material(id, [solid(Color(0.8, 0.66, 0.5), 0.5), _mottle(6.0, 0.42, 0.58)], "opaque", {"albedo": Color(0.8, 0.66, 0.5), "rough": 0.5})
		"loot.bone":
			return material(id, [solid(Color(0.82, 0.76, 0.62), 0.62), _mottle(5.0, 0.4, 0.6, 2), _rough_noise(4.0, 0.8)], "opaque", {"albedo": Color(0.82, 0.76, 0.62), "rough": 0.62})
		"loot.clay":
			return material(id, [solid(Color(0.66, 0.38, 0.22), 0.82), _mottle(3.0, 0.4, 0.6, 2)], "opaque", {"albedo": Color(0.66, 0.38, 0.22), "rough": 0.82})
		"loot.paper":
			return material(id, [solid(Color(0.86, 0.79, 0.6), 0.9), _mottle(8.0, 0.4, 0.6, 2)], "opaque", {"albedo": Color(0.86, 0.79, 0.6), "rough": 0.9})
		"loot.wicker":
			return material(id, [solid(Color(0.62, 0.48, 0.28), 0.88), layer("grid", {"spacing": 0.02, "width": 0.004, "depth": 0.002, "coord": 0.0, "tone": 1.0},
				{"blend": "multiply", "color": _lin(0.6), "channels": ["albedo"]})], "opaque", {"albedo": Color(0.62, 0.48, 0.28), "rough": 0.88})
		"loot.tint":
			return material(id, [solid("p:main", 0.6), _mottle(4.0, 0.44, 0.56, 2)], "opaque", {"albedo": "p:main", "rough": 0.6})
		"loot.tint2":
			return material(id, [solid("p:accent", 0.6), _mottle(4.0, 0.44, 0.56, 2)], "opaque", {"albedo": "p:accent", "rough": 0.6})
		"loot.tint_metal":
			return material(id, [solid("p:main", 0.32, 0.85), _mottle(2.0, 0.42, 0.58), _rough_noise(2.0, 0.5)], "opaque", {"albedo": "p:main", "rough": 0.32, "metal": 0.85})
		"loot.gem":
			return material(id, [solid("p:main", 0.08, 0.1, 0.6)], "opaque", {"albedo": "p:main", "rough": 0.08, "metal": 0.1, "emit": 0.6})
		"loot.glow":
			return material(id, [solid("p:accent", 0.3, 0.0, 3.0)], "opaque", {"albedo": "p:accent", "rough": 0.3, "emit": 3.0})
	return material(id, [])


## creature.* / monster.* (track D6 - creature_ec.gd): the animals' and monsters' skins - the colour the face's (the
## game's vertex colours: the albedo a grey under them), a fine mottle; wings thin and a little sheen; the glowing kinds
## (glow-worm) lit. monster.skin flagged "sway" (monster.gdshader's sway of the tentacles and fins).
static func _creature(id: String) -> Dictionary:
	const LOOK := {"creature.skin": [0.5, 0.75, 0.0], "creature.wing": [0.6, 0.45, 0.0], "creature.fox": [0.5, 0.85, 0.0],
		"creature.mammoth": [0.45, 0.9, 0.0], "creature.dragonfly": [0.55, 0.35, 0.0], "creature.aeromanta": [0.55, 0.5, 0.0],
		"creature.sky_whale": [0.5, 0.6, 0.0], "creature.arachne": [0.4, 0.55, 0.0], "creature.fish": [0.55, 0.35, 0.0],
		"creature.kraken": [0.45, 0.45, 0.0], "creature.glowworm": [0.7, 0.4, 1.0], "monster.skin": [0.5, 0.55, 0.0]}
	if id.begins_with("creature.trike_"):
		return _trike(id)
	if id.begins_with("creature.trex_"):
		return _trex(id)
	if not LOOK.has(id):
		return material(id, [])
	var l: Array = LOOK[id]
	var fl := {"sway": true} if id == "monster.skin" else {}
	return material(id, [_mottle(4.0, 0.45, 0.58)], "opaque", {"albedo": _lin(float(l[0])), "rough": float(l[1]),
		"emit": float(l[2])}, fl)


## creature.trike_* (triceratops_look.gd): thick reptile hide - pebbled scales from 3D cell noise (darker in the gaps, a
## relief the light catches), big soft patches of rust and charcoal, a pale belly and legs by height (the model's own
## metres: the belly at 1.1, the back at 3.6); the frill's rust and dark fields; ivory horn, dark keratin, the eye.
static func _trike(id: String) -> Dictionary:
	const EARTH := Color(0.37, 0.285, 0.19)
	const RUST := Color(0.70, 0.37, 0.12)
	const CHAR := Color(0.13, 0.10, 0.085)
	const UNDER := Color(0.43, 0.345, 0.245)
	const IVORY := Color(0.76, 0.67, 0.50)
	var scales := layer("noise", {"type": 1.0, "scale": 14.0, "octaves": 2.0, "lo": 0.1, "hi": 0.8},
		{"blend": "overlay", "color": _lin(0.74), "color2": _lin(0.16), "channels": ["albedo", "height"]})
	var plates := layer("noise", {"type": 1.0, "scale": 3.4, "octaves": 1.0, "lo": 0.45, "hi": 1.0},
		{"blend": "overlay", "color": _lin(0.52), "color2": _lin(0.22), "channels": ["albedo", "height"]})
	if id == "creature.trike_hide" or id == "creature.trike_face":
		var hide := id == "creature.trike_hide"
		var rust := solid(RUST, 0.85)
		rust["mask"] = mask("noise", 1.3, 0.57)
		rust["opacity"] = 0.6 if hide else 0.4
		var dark := solid(CHAR, 0.9)
		dark["mask"] = mask("noise", 0.8, 0.52)
		dark["opacity"] = 0.55
		# (the back's markings end where the flank turns under: the belly and the legs earth-brown, a shade lighter)
		var under := solid(UNDER, 0.9)
		under["mask"] = mask("gradient", 2.7, 1.7) if hide else mask("gradient", 2.6, 2.1)
		under["opacity"] = 0.92 if hide else 0.3
		# (the back's colour in broad soft zones under the finer patches)
		var zone := solid(RUST, 0.85)
		zone["mask"] = mask("noise", 0.38, 0.5)
		zone["opacity"] = 0.4 if hide else 0.22
		return material(id, [solid(EARTH, 0.88), zone, rust, dark, under, plates, scales,
			_rough_noise(5.0, 0.97)], "opaque", {"albedo": EARTH, "rough": 0.88})
	if id == "creature.trike_rust" or id == "creature.trike_dark":
		var ground := RUST if id == "creature.trike_rust" else Color(0.24, 0.165, 0.115)
		var other := solid(CHAR if id == "creature.trike_rust" else RUST, 0.85)
		other["mask"] = mask("noise", 1.8, 0.56)
		other["opacity"] = 0.7
		return material(id, [solid(ground, 0.85), other, _mottle(2.4, 0.38, 0.62, 3), plates, scales, _rough_noise(5.0, 0.95)],
			"opaque", {"albedo": ground, "rough": 0.85})
	if id == "creature.trike_horn" or id == "creature.trike_knob":
		var c := IVORY if id == "creature.trike_horn" else Color(0.72, 0.62, 0.45)
		var stain := solid(Color(0.36, 0.27, 0.19), 0.7)
		stain["mask"] = mask("noise", 0.6, 0.5)
		stain["opacity"] = 0.22
		return material(id, [solid(c, 0.5), stain, _mottle(1.4, 0.40, 0.60, 3), _mottle(22.0, 0.45, 0.55, 1), _rough_noise(7.0, 0.7)], "opaque",
			{"albedo": c, "rough": 0.5})
	const PLAIN := {"creature.trike_beak": [Color(0.20, 0.155, 0.12), 0.42], "creature.trike_nail": [Color(0.21, 0.17, 0.14), 0.62],
		"creature.trike_eye": [Color(0.10, 0.055, 0.02), 0.12], "creature.trike_hole": [Color(0.035, 0.025, 0.02), 0.9]}
	if PLAIN.has(id):
		var c2: Color = PLAIN[id][0]
		return material(id, [solid(c2, float(PLAIN[id][1])), _mottle(8.0, 0.42, 0.58, 2)], "opaque", {"albedo": c2,
			"rough": float(PLAIN[id][1])})
	return material(id, [])


## creature.trex_* (trex_look.gd): a great theropod's hide - olive-brown and bronze, darker over the back (the faces
## turned up), sandy under the belly, throat and tail (the faces turned down), dark stripes down the flanks and across
## the tail (the stripes layer's bands along the body: bent and pinched by noise, never ruled), the legs darker toward
## the feet; pebbled scales and larger plates from cell noise. The head mottled; charcoal claws, ivory teeth, a golden eye.
static func _trex(id: String) -> Dictionary:
	const OLIVE := Color(0.53, 0.405, 0.225)
	const BRONZE := Color(0.60, 0.40, 0.17)
	const BACK := Color(0.215, 0.175, 0.105)
	const STRIPE := Color(0.13, 0.10, 0.065)
	const BELLY := Color(0.74, 0.625, 0.445)
	const LEG := Color(0.33, 0.25, 0.15)
	var scales := layer("noise", {"type": 1.0, "scale": 15.0, "octaves": 2.0, "lo": 0.1, "hi": 0.8},
		{"blend": "overlay", "color": _lin(0.70), "color2": _lin(0.26), "channels": ["albedo", "height"]})
	var plates := layer("noise", {"type": 1.0, "scale": 4.2, "octaves": 1.0, "lo": 0.45, "hi": 1.0},
		{"blend": "overlay", "color": _lin(0.52), "color2": _lin(0.33), "channels": ["albedo", "height"]})
	if id == "creature.trex_hide":
		var zone := solid(BRONZE, 0.85)
		zone["mask"] = mask("noise", 0.7, 0.5)
		zone["opacity"] = 0.5
		var back := solid(BACK, 0.9)
		back["mask"] = mask("solid", 0.55, 0.4)
		back["opacity"] = 0.6
		var stripes := layer("stripes", {"width": 0.17, "gap": 0.31, "angle": 9.0, "soft": 0.035, "coord": 5.0},
			{"color": STRIPE, "opacity": 0.8, "channels": ["albedo"], "mask": mask("solid", -0.22, 0.34)})
		var belly := solid(BELLY, 0.9)
		belly["mask"] = mask("solid", -0.32, 0.36, true)
		belly["opacity"] = 0.9
		var low := solid(LEG, 0.9)
		low["mask"] = mask("gradient", 2.0, 1.35)
		low["opacity"] = 0.74
		return material(id, [solid(OLIVE, 0.88), zone, back, stripes, belly, low, plates, scales], "opaque",
			{"albedo": OLIVE, "rough": 0.88})
	if id == "creature.trex_face" or id == "creature.trex_pale":
		var ground := OLIVE if id == "creature.trex_face" else Color(0.55, 0.45, 0.28)
		var zone2 := solid(BRONZE, 0.85)
		zone2["mask"] = mask("noise", 1.6, 0.5)
		zone2["opacity"] = 0.5
		var dark := solid(BACK, 0.9)
		dark["mask"] = mask("noise", 1.0, 0.56)
		dark["opacity"] = 0.45
		var top := solid(BACK, 0.9)
		top["mask"] = mask("solid", 0.55, 0.4)
		top["opacity"] = 0.6 if id == "creature.trex_face" else 0.0
		var under := solid(BELLY, 0.9)
		under["mask"] = mask("solid", -0.3, 0.36, true)
		under["opacity"] = 0.8
		var fine := layer("noise", {"type": 1.0, "scale": 22.0, "octaves": 2.0, "lo": 0.1, "hi": 0.8},
			{"blend": "overlay", "color": _lin(0.72), "color2": _lin(0.17), "channels": ["albedo", "height"]})
		var bumps := layer("noise", {"type": 1.0, "scale": 7.0, "octaves": 1.0, "lo": 0.4, "hi": 1.0},
			{"blend": "overlay", "color": _lin(0.53), "color2": _lin(0.22), "channels": ["albedo", "height"]})
		return material(id, [solid(ground, 0.86), zone2, dark, top, under, bumps, fine, _rough_noise(6.0, 0.95)], "opaque",
			{"albedo": ground, "rough": 0.86})
	if id == "creature.trex_scute" or id == "creature.trex_brow":
		var c := Color(0.31, 0.25, 0.155) if id == "creature.trex_scute" else Color(0.36, 0.25, 0.15)
		var worn := solid(Color(0.40, 0.32, 0.20), 0.7)
		worn["mask"] = mask("solid", 0.75, 0.2)
		worn["opacity"] = 0.3
		return material(id, [solid(c, 0.72), worn, _mottle(3.0, 0.38, 0.62, 2), _mottle(18.0, 0.42, 0.58, 1), _rough_noise(6.0, 0.9)],
			"opaque", {"albedo": c, "rough": 0.72})
	if id == "creature.trex_tooth":
		var stain := solid(Color(0.50, 0.38, 0.22), 0.5)
		stain["mask"] = mask("noise", 2.5, 0.5)
		stain["opacity"] = 0.3
		return material(id, [solid(Color(0.70, 0.63, 0.47), 0.42), stain], "opaque", {"albedo": Color(0.70, 0.63, 0.47), "rough": 0.42})
	const PLAIN := {"creature.trex_claw": [Color(0.075, 0.068, 0.062), 0.36], "creature.trex_eye": [Color(0.66, 0.42, 0.09), 0.08],
		"creature.trex_pupil": [Color(0.012, 0.01, 0.008), 0.05], "creature.trex_mouth": [Color(0.11, 0.035, 0.032), 0.95],
		"creature.trex_hole": [Color(0.035, 0.025, 0.02), 0.9]}
	if PLAIN.has(id):
		var c2: Color = PLAIN[id][0]
		return material(id, [solid(c2, float(PLAIN[id][1])), _mottle(9.0, 0.43, 0.57, 2)], "opaque", {"albedo": c2,
			"rough": float(PLAIN[id][1])})
	return material(id, [])


## nature.* / flora.* (track D5 - nature_ec.gd, flora_ec.gd): rocks, ice, ore, crystals, the veins' hologram; bark,
## leaves, leaf cards, grass, blossoms, glowing plants - the colour the face's (the game's vertex colours: the albedo a
## grey under them), a mottle; the swaying ones (leaf, card, grass, bloom) flagged "wind".
static func _nature(id: String) -> Dictionary:
	const LOOK := {"nature.rock": [0.5, 0.9, 0.0], "nature.ice": [0.85, 0.25, 0.0], "nature.ore": [0.45, 0.6, 0.0],
		"nature.crystal": [0.8, 0.15, 0.6], "nature.vein": [0.9, 0.3, 1.0], "flora.bark": [0.4, 0.9, 0.0],
		"flora.leaf": [0.45, 0.7, 0.0], "flora.card": [0.45, 0.7, 0.0], "flora.grass": [0.5, 0.75, 0.0],
		"flora.bloom": [0.8, 0.6, 0.0], "flora.glow": [0.7, 0.5, 1.0]}
	if not LOOK.has(id):
		return material(id, [])
	var l: Array = LOOK[id]
	var fl := {"wind": true} if id in ["flora.leaf", "flora.card", "flora.grass", "flora.bloom"] else {}
	return material(id, [_mottle(2.0 if id.begins_with("nature.") else 6.0, 0.4, 0.6)], "opaque",
		{"albedo": _lin(float(l[0])), "rough": float(l[1]), "emit": float(l[2])}, fl)


## A layer of `kind`: its defaults (DEFAULTS, KIND_LOOK) with `params` over them; opts blend, opacity, channels, color,
## color2, mask, on.
static func layer(kind: String, params := {}, opts := {}) -> Dictionary:
	var look: Array = KIND_LOOK.get(kind, ["p:main", Color(0, 0, 0), ["albedo"]])
	var p: Dictionary = (DEFAULTS.get(kind, {}) as Dictionary).duplicate()
	p.merge(params, true)
	return {"kind": kind, "on": bool(opts.get("on", true)), "blend": str(opts.get("blend", "mix")),
		"opacity": float(opts.get("opacity", 1.0)), "channels": (opts.get("channels", look[2]) as Array).duplicate(),
		"color": opts.get("color", look[0]), "color2": opts.get("color2", look[1]), "params": p, "mask": opts.get("mask")}


## A mask (§5.2): `kind` one of MASK_KINDS, its two numbers, inverted or not.
static func mask(kind: String, p0 := 0.0, p1 := 0.0, invert := false) -> Dictionary:
	return {"kind": kind, "invert": invert, "params": [p0, p1]}


## A grey given in linear light (the shader's maths), as the sRGB colour a layer stores.
static func _lin(v: float) -> Color:
	return Color(v, v, v).linear_to_srgb()


## A noise mottle: overlay between `lo` and `hi` (linear greys round 0.5: darker .. lighter), `scale` cycles a metre.
static func _mottle(scale: float, lo: float, hi: float, oct := 1) -> Dictionary:
	return layer("noise", {"type": 0.0, "scale": scale, "octaves": float(oct), "lo": 0.0, "hi": 1.0},
		{"blend": "overlay", "color": _lin(lo), "color2": _lin(hi), "channels": ["albedo"]})


## Roughness wandering from the base toward `to` by noise.
static func _rough_noise(scale: float, to: float) -> Dictionary:
	return layer("noise", {"scale": scale, "octaves": 1.0, "lo": 0.0, "hi": 1.0, "rough": to}, {"channels": ["rough"]})


## empire.gdshader's paint (zones main, accent, second, roundel, frieze): seams on the palette's panels (masonry's
## courses and each block's tone where the palette has `blocks`), marble's veins where it has `marble`, grime,
## streaks and chips to bare steel (the palette's `wear`).
static func _paint_finish() -> Array:
	return [_mottle(0.21, 0.44, 0.56), _rough_noise(1.3, 0.7),
		layer("grid", {"spacing": 0.0, "coord": 2.0, "tone": 1.0, "depth": 0.003}, {"blend": "multiply", "color": _lin(0.45), "channels": ["albedo", "height"]}),
		layer("marble", {"palette": 1.0, "contrast": 1.0, "rough": 0.22}, {"color": _lin(0.5)}),
		layer("wear", {}, {"color": _lin(0.5), "color2": "p:steel"})]


static func _empire(id: String) -> Dictionary:
	match id:
		"empire.main", "empire.accent", "empire.second":
			var slot := "p:" + id.get_slice(".", 1)
			return material(id, [solid(slot, 0.5, 0.0) as Dictionary] + _paint_finish(), "opaque", {"albedo": slot, "rough": 0.55})
		"empire.roundel":
			return material(id, [layer("emblem", {"index": -1.0, "size": 0.82, "style": 0.0, "coord": 1.0, "rim": 1.0})] + _paint_finish(),
				"opaque", {"albedo": "p:emblem_ground", "rough": 0.5})
		"empire.frieze":
			return material(id, [layer("frieze", {"index": -1.0, "repeats": 0.0, "coord": 0.0})] + _paint_finish(),
				"opaque", {"albedo": "p:frieze_ground", "rough": 0.5})
		"empire.banner":
			return material(id, [layer("emblem", {"index": -1.0, "style": 1.0, "coord": 1.0, "rough": 0.85}, {"color": "p:main", "color2": "p:accent"}),
				_mottle(5.0, 0.42, 0.56)], "opaque", {"albedo": "p:accent", "rough": 0.85}, {"sway": true})
		"empire.iron":
			return material(id, [solid("p:iron", 0.35, 0.75), _mottle(0.21, 0.375, 0.625), _rough_noise(1.3, 0.7)],
				"opaque", {"albedo": "p:iron", "rough": 0.35, "metal": 0.75})
		"empire.steel":
			return material(id, [solid("p:steel", 0.22, 0.95), _mottle(1.3, 0.425, 0.55), _rough_noise(0.21, 0.42)],
				"opaque", {"albedo": "p:steel", "rough": 0.22, "metal": 0.95})
		"empire.gold":
			return material(id, [solid("p:gold", 0.24, 0.95), _mottle(1.3, 0.4, 0.55), _rough_noise(0.21, 0.44)],
				"opaque", {"albedo": "p:gold", "rough": 0.24, "metal": 0.95})
		"empire.lamp":
			return material(id, [layer("flame", {"flicker": 0.0, "beacon": 1.0, "tone": 1.0, "strength": 3.2}, {"channels": ["albedo", "rough", "emit"]})],
				"opaque", {"albedo": "p:lamp", "rough": 0.3})
		"empire.screen":
			return material(id, [layer("screen", {"rings": 4.0, "grid": 1.0, "sweep": 1.0, "style": 1.0})], "opaque", {"albedo": Color(0.02, 0.04, 0.06), "rough": 0.08})
		"empire.leather":
			var c := Color(0.86, 0.8, 0.7).linear_to_srgb()
			return material(id, [solid(c, 0.45), _mottle(1.3, 0.4, 0.55), _rough_noise(1.3, 0.65)], "opaque", {"albedo": c, "rough": 0.45})
		"empire.cloth":
			return material(id, [solid("p:accent", 0.8), _mottle(5.0, 0.425, 0.525)], "opaque", {"albedo": "p:accent", "rough": 0.8})
		"empire.leaves":
			var c := Color(0.12, 0.3, 0.08).linear_to_srgb()
			return material(id, [solid(c, 0.6), _mottle(1.3, 0.35, 0.65)], "opaque", {"albedo": c, "rough": 0.6}, {"wind": true})
		"empire.hazard":
			return material(id, [layer("hazard", {"width": 0.14, "angle": 45.0, "coord": 2.0, "rough": 0.6},
				{"color": Color(0.9, 0.7, 0.1).linear_to_srgb(), "color2": _lin(0.05)})], "opaque", {"rough": 0.6})
		"empire.glass":
			return material(id, [], "glass", {"albedo": Color(0.25, 0.32, 0.36), "rough": 0.05, "metal": 0.6, "alpha": 0.28})
		"empire.canopy":
			return material(id, [], "glass", {"albedo": Color(0.2, 0.3, 0.38), "rough": 0.04, "metal": 0.5, "alpha": 0.55})
	return material(id, [])


## pirate.* (the pirate camps' props - pirate_camp_look.gd): salvaged timber, hide and sailcloth, rope, stone, scorched
## wood, embers and flame (lit by their own glow - no light), the lamp, rust, bronze. Literal colours (not palette slots).
static func _pirate(id: String) -> Dictionary:
	match id:
		"pirate.wood":
			return material(id, [solid(Color(0.44, 0.31, 0.2), 0.8), layer("wood", {"scale": 3.0, "rings": 9.0, "rough": 0.8}, {"color": Color(0.5, 0.36, 0.23), "color2": Color(0.3, 0.2, 0.12)}),
				_mottle(1.1, 0.4, 0.6), _rough_noise(2.3, 0.9)], "opaque", {"albedo": Color(0.44, 0.31, 0.2), "rough": 0.82})
		"pirate.plank":
			return material(id, [solid(Color(0.5, 0.45, 0.37), 0.9), layer("wood", {"scale": 3.5, "rings": 6.0, "rough": 0.9}, {"color": Color(0.56, 0.5, 0.41), "color2": Color(0.3, 0.26, 0.2)}),
				_mottle(0.7, 0.36, 0.62), _grime_low()], "opaque", {"albedo": Color(0.5, 0.45, 0.37), "rough": 0.9})
		"pirate.hide":
			return material(id, [solid(Color(0.4, 0.29, 0.19), 0.85), _mottle(2.6, 0.32, 0.66, 2), _rough_noise(5.0, 0.95)], "opaque", {"albedo": Color(0.4, 0.29, 0.19), "rough": 0.88})
		"pirate.dyed":
			return material(id, [solid(Color(0.5, 0.17, 0.11), 0.85), _mottle(3.1, 0.34, 0.64, 2), _rough_noise(5.0, 0.95)], "opaque", {"albedo": Color(0.5, 0.17, 0.11), "rough": 0.88})
		"pirate.canvas":
			return material(id, [solid(Color(0.74, 0.67, 0.52), 0.92), _mottle(7.0, 0.38, 0.62, 2), layer("grid", {"spacing": 0.045, "width": 0.004, "depth": 0.001, "coord": 0.0, "tone": 1.0},
				{"blend": "multiply", "color": _lin(0.8), "channels": ["albedo"]}), _grime_low()], "opaque", {"albedo": Color(0.74, 0.67, 0.52), "rough": 0.93})
		"pirate.rope":
			return material(id, [solid(Color(0.6, 0.48, 0.3), 0.95), _mottle(14.0, 0.3, 0.7), layer("stripes", {"width": 0.018, "gap": 0.018, "angle": 55.0, "coord": 0.0},
				{"blend": "multiply", "color": _lin(0.7), "channels": ["albedo"]})], "opaque", {"albedo": Color(0.6, 0.48, 0.3), "rough": 0.95})
		"pirate.stone":   # (warm grey-tan rock, pale where it broke, dark in its pits)
			var pale := solid(Color(0.6, 0.53, 0.43), 0.95)
			pale["mask"] = mask("noise", 0.5, 0.72)
			pale["opacity"] = 0.6
			return material(id, [solid(Color(0.43, 0.375, 0.31), 0.95), pale, _mottle(1.3, 0.3, 0.7, 2), layer("noise", {"scale": 4.0, "octaves": 3.0, "lo": 0.38, "hi": 0.62},
				{"blend": "multiply", "color": _lin(0.66), "color2": _lin(1.0), "channels": ["albedo"]}), _grime_low()], "opaque", {"albedo": Color(0.44, 0.39, 0.32), "rough": 0.95})
		"pirate.char":
			return material(id, [solid(Color(0.07, 0.06, 0.05), 0.95), _mottle(3.0, 0.3, 0.7, 2)], "opaque", {"albedo": Color(0.07, 0.06, 0.05), "rough": 0.95})
		"pirate.dark":
			return material(id, [solid(Color(0.03, 0.025, 0.02), 1.0)], "opaque", {"albedo": Color(0.03, 0.025, 0.02), "rough": 1.0})
		"pirate.rust":
			return material(id, [solid(Color(0.32, 0.2, 0.13), 0.6, 0.55), _mottle(1.6, 0.3, 0.7, 2), _rough_noise(3.0, 0.85)], "opaque", {"albedo": Color(0.32, 0.2, 0.13), "rough": 0.65, "metal": 0.55})
		"pirate.bronze":
			return material(id, [solid(Color(0.8, 0.56, 0.24), 0.36, 0.6), _mottle(2.0, 0.35, 0.62), _rough_noise(1.5, 0.5)], "opaque", {"albedo": Color(0.8, 0.56, 0.24), "rough": 0.36, "metal": 0.6})
		"pirate.flag":
			return material(id, [solid(Color(0.5, 0.07, 0.05), 0.85), _mottle(5.0, 0.34, 0.64, 2), _grime_low()], "opaque", {"albedo": Color(0.5, 0.07, 0.05), "rough": 0.88})
		"pirate.lamp":
			return material(id, [solid(Color(1.0, 0.1, 0.04), 0.3, 0.0, 7.0)], "opaque", {"albedo": Color(1.0, 0.1, 0.04), "rough": 0.3, "emit": 7.0, "emit_color": Color(1.0, 0.1, 0.04)})
		"pirate.ember":
			return material(id, [layer("flame", {"flicker": 1.0, "speed": 0.6, "strength": 1.2}, {"color": Color(1.0, 0.2, 0.02)})], "opaque", {"albedo": Color(0.2, 0.08, 0.04), "rough": 1.0})
		"pirate.flame":
			return material(id, [layer("flame", {"flicker": 1.0, "speed": 1.4, "strength": 3.6}, {"color": Color(1.0, 0.55, 0.12)})], "opaque", {"albedo": Color(0.3, 0.15, 0.05), "rough": 1.0})
		"pirate.stew":
			return material(id, [solid(Color(0.22, 0.12, 0.06), 0.35), _mottle(9.0, 0.3, 0.7)], "opaque", {"albedo": Color(0.22, 0.12, 0.06), "rough": 0.35})
		"pirate.beam":
			return material(id, [solid(Color(1.0, 0.3, 0.04), 0.3, 0.0, 1.7)], "opaque", {"albedo": Color(1.0, 0.3, 0.04), "rough": 0.3, "emit": 1.7, "emit_color": Color(1.0, 0.3, 0.04)})
		"pirate.panel":
			return material(id, [solid(Color(0.6, 0.62, 0.64), 0.45, 0.55), _mottle(1.4, 0.32, 0.68, 2), _rough_noise(2.0, 0.8), _grime_low()], "opaque", {"albedo": Color(0.6, 0.62, 0.64), "rough": 0.5, "metal": 0.55})
		"pirate.hazard":
			return material(id, [solid(Color(0.85, 0.62, 0.05), 0.5, 0.2), layer("stripes", {"width": 0.07, "gap": 0.07, "angle": 45.0, "coord": 0.0},
				{"blend": "multiply", "color": _lin(0.06), "channels": ["albedo"]}), _grime_low()], "opaque", {"albedo": Color(0.85, 0.62, 0.05), "rough": 0.5, "metal": 0.2})
		"pirate.screen":
			return material(id, [solid(Color(0.1, 0.8, 1.0), 0.2, 0.0, 4.0)], "opaque", {"albedo": Color(0.1, 0.8, 1.0), "rough": 0.2, "emit": 4.0, "emit_color": Color(0.1, 0.8, 1.0)})
		"pirate.core":
			return material(id, [solid(Color(0.6, 0.85, 1.0), 0.2, 0.0, 7.0)], "opaque", {"albedo": Color(0.6, 0.85, 1.0), "rough": 0.2, "emit": 7.0, "emit_color": Color(0.55, 0.8, 1.0)})
		"pirate.lantern":
			return material(id, [layer("flame", {"flicker": 0.5, "speed": 0.6, "strength": 2.2}, {"color": Color(1.0, 0.6, 0.22)})], "opaque", {"albedo": Color(0.25, 0.14, 0.06), "rough": 1.0})
		# (the rebuilt camp, 2026-12-15: red sailcloth, the skull banner, rusted steel, concrete, chain-link, glass, gunmetal)
		"pirate.canvas_red":
			var sun := solid(Color(0.52, 0.31, 0.225), 0.95)   # (bleached by the sun in fields)
			sun["mask"] = mask("noise", 0.45, 0.75)
			sun["opacity"] = 0.7
			return material(id, [solid(Color(0.4, 0.13, 0.09), 0.94), sun, _mottle(4.0, 0.34, 0.68, 3), layer("grid", {"spacing": 0.03, "width": 0.004, "depth": 0.001, "coord": 0.0, "tone": 0.4},
				{"blend": "multiply", "color": _lin(0.8), "channels": ["albedo"]}),
				layer("stripes", {"width": 0.035, "gap": 1.1, "angle": 0.0, "soft": 0.006, "coord": 0.0}, {"blend": "multiply", "color": _lin(0.4), "channels": ["albedo", "height"]}), _grime_low()],
				"opaque", {"albedo": Color(0.42, 0.15, 0.1), "rough": 0.93})
		"pirate.banner", "pirate.banner_uv":   # (_uv: the emblem laid by the face's own uv - the camp's banners)
			return material(id, [layer("emblem", {"index": 8.0, "size": 0.82, "style": 0.0 if id == "pirate.banner_uv" else 1.0, "coord": 0.0 if id == "pirate.banner_uv" else 1.0, "rough": 0.9}, {"color": Color(0.86, 0.78, 0.62), "color2": Color(0.5, 0.06, 0.04)}),
				_mottle(5.0, 0.34, 0.64, 2), _grime_low()], "opaque", {"albedo": Color(0.45, 0.07, 0.05), "rough": 0.9}, {"sway": true})
		"pirate.steel":
			var rl := solid(Color(0.47, 0.24, 0.11), 0.85, 0.15)
			rl["mask"] = mask("noise", 0.5, 0.66)
			rl["opacity"] = 0.9
			return material(id, [solid(Color(0.52, 0.47, 0.41), 0.55, 0.3), _mottle(7.0, 0.38, 0.64, 2), rl,
				_rust_spots(3.5, 0.26, 0.4),
				layer("wear", {"grime": 0.6, "chips": 0.15, "streaks": 0.6, "scale": 1.0}, {"color": _lin(0.66), "color2": Color(0.64, 0.58, 0.5)}), _rough_noise(3.0, 0.85)],
				"opaque", {"albedo": Color(0.52, 0.46, 0.4), "rough": 0.6, "metal": 0.3})
		"pirate.sheet", "pirate.sheet_red":
			var red := id == "pirate.sheet_red"
			var pc := Color(0.5, 0.13, 0.08) if red else Color(0.45, 0.42, 0.37)
			var rs := solid(Color(0.42, 0.22, 0.1), 0.9, 0.1)
			rs["mask"] = mask("noise", 0.52, 0.64)
			return material(id, [solid(pc, 0.6, 0.25), _mottle(2.0, 0.34, 0.66, 2), rs,
				layer("stripes", {"width": 0.05, "gap": 0.05, "angle": 0.0, "soft": 0.022, "coord": 0.0}, {"blend": "multiply", "color": _lin(0.42), "channels": ["albedo", "height"]}),
				layer("wear", {"grime": 0.9, "chips": 0.5, "streaks": 2.0, "scale": 1.0}, {"color": _lin(0.6), "color2": Color(0.5, 0.44, 0.38)}), _grime_low()],
				"opaque", {"albedo": pc, "rough": 0.65, "metal": 0.25})
		"pirate.blade":
			return material(id, [solid(Color(0.46, 0.45, 0.43), 0.42, 0.7), _mottle(3.0, 0.36, 0.64)], "opaque", {"albedo": Color(0.46, 0.45, 0.43), "rough": 0.45, "metal": 0.7})
		"pirate.concrete":
			return material(id, [solid(Color(0.52, 0.47, 0.4), 0.9), _mottle(2.2, 0.32, 0.68, 3), layer("noise", {"scale": 14.0, "octaves": 1.0, "lo": 0.5, "hi": 0.7},
				{"blend": "multiply", "color": _lin(0.6), "color2": _lin(1.0), "channels": ["albedo"]}), _grime_low()], "opaque", {"albedo": Color(0.52, 0.47, 0.4), "rough": 0.9})
		"pirate.concrete_red":
			return material(id, [solid(Color(0.52, 0.47, 0.4), 0.9), layer("stripes", {"width": 0.3, "gap": 0.42, "angle": 40.0, "coord": 0.0},
				{"blend": "multiply", "color": Color(0.85, 0.2, 0.14), "channels": ["albedo"]}), _mottle(2.2, 0.32, 0.68, 3), _grime_low()],
				"opaque", {"albedo": Color(0.52, 0.47, 0.4), "rough": 0.9})
		"pirate.mesh":
			return material(id, [solid(Color(0.1, 0.085, 0.075), 0.6, 0.7), layer("grid", {"spacing": 0.045, "width": 0.006, "depth": 0.002, "coord": 0.0, "tone": 1.0},
				{"blend": "multiply", "color": _lin(2.4), "channels": ["albedo"]}), _mottle(3.0, 0.4, 0.62)], "opaque", {"albedo": Color(0.1, 0.085, 0.075), "rough": 0.6, "metal": 0.7})
		"pirate.glass":
			return material(id, [solid(Color(0.16, 0.22, 0.27), 0.14, 0.6), _mottle(1.8, 0.32, 0.68, 2), _grime_low()], "opaque", {"albedo": Color(0.16, 0.22, 0.27), "rough": 0.16, "metal": 0.6})
		"pirate.display":
			return material(id, [layer("screen", {"rings": 4.0, "grid": 1.0, "sweep": 1.0, "style": 1.0}, {"color": Color(0.25, 0.8, 1.0), "channels": ["albedo", "rough", "emit"]})],
				"opaque", {"albedo": Color(0.02, 0.04, 0.06), "rough": 0.1})
		"pirate.display_amber":
			return material(id, [layer("screen", {"rings": 4.0, "grid": 1.0, "sweep": 1.0, "style": 1.0}, {"color": Color(1.0, 0.55, 0.15), "channels": ["albedo", "rough", "emit"]})],
				"opaque", {"albedo": Color(0.05, 0.03, 0.02), "rough": 0.1})
		"pirate.gunmetal":
			return material(id, [solid(Color(0.6, 0.575, 0.53), 0.58, 0.2), _mottle(1.5, 0.34, 0.66, 2), layer("noise", {"scale": 5.0, "octaves": 2.0, "lo": 0.55, "hi": 0.8},
				{"blend": "multiply", "color": _lin(0.7), "color2": _lin(1.0), "channels": ["albedo"]}),
				_rust_spots(2.6, 0.26, 0.4),
				layer("wear", {"grime": 0.6, "chips": 0.15, "streaks": 0.45, "scale": 1.0}, {"color": _lin(0.66), "color2": Color(0.7, 0.66, 0.58)}), _grime_low()], "opaque", {"albedo": Color(0.6, 0.575, 0.53), "rough": 0.6, "metal": 0.2})
	return material(id, [])


## A town's palette slot for building slot `i` < 12 (PALETTE's order).
static func _town_slot(i: int) -> String:
	return "p:" + str(PALETTE[i])


## building.gdshader's mottled plaster / stone (its three lookups of the world's noise) and the grime splashed up
## from the ground (darker under 1.6 m).
static func _town_mottle() -> Dictionary:
	return _mottle(0.22, 0.4, 0.52, 2)   # (0.8 .. 1.04: building.gdshader's (0.86 + 0.24 n) x 0.93)


## Rust breaking through paint in spots, `scale` a metre (more of it the higher `hi`).
static func _rust_spots(scale: float, lo: float, hi: float) -> Dictionary:
	return layer("noise", {"scale": scale, "octaves": 2.0, "lo": lo, "hi": hi},
		{"blend": "multiply", "color": Color(0.8, 0.55, 0.36), "color2": _lin(1.0), "channels": ["albedo"]})


static func _grime_low() -> Dictionary:
	return layer("solid", {"rough": 0.9}, {"blend": "multiply", "color": _lin(0.72), "channels": ["albedo"], "mask": mask("gradient", 1.6, 0.0)})


static func _building(id: String) -> Dictionary:
	var i := BUILDING_SLOTS.find(id)
	if i < 0:
		return material(id, [])
	var r := _building_rough(i)
	if i < 12:
		var slot := _town_slot(i)
		var L: Array = [solid(slot, r)]
		L.append(_town_mottle())
		match i:
			0:   # (the walls: cut stone where the town's are (ashlar 2, Mycenae's blocks), else plaster)
				L.append(layer("ashlar", {"style": 3.0}, {"color": _lin(0.3)}))
				L.append(layer("plaster", {"style": 1.0}))
			1:   # (the stone: courses of ashlar (Mycenae: its great blocks))
				L.append(layer("ashlar", {"style": 2.0}, {"color": _lin(0.3)}))
			2:   # (pale: paving seen from above - long flagstones)
				L.append(layer("ashlar", {"w": 2.04, "h": 1.2, "style": 0.0, "rough": 0.6}, {"color": _lin(0.25), "mask": mask("solid", 0.7, 0.05)}))
			5:   # (the fresco band: the town's pattern in its ink)
				L.append(layer("frieze", {"index": -2.0, "repeats": 2.0, "coord": 0.0, "rough": 0.75}, {"color": Color(0.93, 0.88, 0.74), "color2": slot, "channels": ["albedo"]}))
			9:   # (wood: its grain streaking along)
				L.append(_mottle(0.6, 0.38, 0.6))
		if i in [0, 1, 2, 3, 5, 6, 9, 10]:
			L.append(_grime_low())
		return material(id, L, "opaque", {"albedo": slot, "rough": r})
	var c := _building_colour(i)
	match i:
		12, 14:   # (a flame - a lamp's, a kiln's mouth - flickering with the noise drifting up; a town lamp's (14) lit by
			# night only - the instance's lamp_lit - and sunk into its bowl by day)
			return material(id, [layer("flame", {"flicker": 1.0, "speed": 1.0, "strength": 3.4}, {"color": c})], "opaque",
				{"albedo": Color(0.2, 0.18, 0.16), "rough": 1.0}, {"night": true, "lamp": true} if i == 14 else {})
		13:
			return material(id, [solid(c, 0.3, 0.92), _mottle(1.3, 0.43, 0.56)], "opaque", {"albedo": c, "rough": 0.3, "metal": 0.92})
		15:   # (a picture painted on its quad: which by the face's aux alpha (1 - n / 64), or the layer's index)
			return material(id, [layer("picture", {"index": -1.0, "coord": 1.0}), _mottle(0.22, 0.37, 0.58)], "opaque", {"albedo": c, "rough": 0.8})
		16:
			return material(id, [solid(c, 0.28, 0.7), _mottle(1.05, 0.4, 0.6), _rough_noise(1.05, 0.48)], "opaque", {"albedo": c, "rough": 0.28, "metal": 0.7})
		17:   # (blue glass lit from within: small panes in their leads)
			var panes := mask("grid", 0.22, 0.03, true)
			return material(id, [layer("solid", {"rough": 0.12, "emit": 1.2}, {"color": c, "channels": ["albedo", "emit"], "mask": panes})],
				"opaque", {"albedo": _lin(0.02), "rough": 0.12})
		18:
			return material(id, [solid(c, 0.7), _mottle(2.9, 0.2, 0.8)], "opaque", {"albedo": c, "rough": 0.7}, {"wind": true})
		19:
			return material(id, [solid(_building_colour(18), 0.7),
				layer("noise", {"scale": 9.0, "octaves": 1.0, "lo": 0.38, "hi": 0.5}, {"color": _building_colour(18), "color2": c, "channels": ["albedo"]})],
				"opaque", {"albedo": c, "rough": 0.7}, {"wind": true})
		20:   # (beam ends: round discs in a row on the trim)
			return material(id, [solid("p:lamp", 0.6), layer("dots", {"spacing": 0.46, "r": 0.095, "coord": 2.0}, {"color": "p:main", "channels": ["albedo", "height"]})],
				"opaque", {"albedo": "p:lamp", "rough": 0.6})
		21:   # (a painted wall: plaster in the house's colour)
			return material(id, [solid("p:main", 0.82), _town_mottle(), layer("plaster", {"style": 0.0}), _grime_low()], "opaque", {"albedo": "p:main", "rough": 0.82})
		22:   # (still water: dark and clear, ripples drifting)
			var w := Color(0.012, 0.045, 0.05).linear_to_srgb()
			return material(id, [solid(w, 0.03),
				layer("noise", {"scale": 0.55, "octaves": 2.0, "lo": 0.0, "hi": 1.0}, {"channels": ["height"], "opacity": 1.0})],
				"glass", {"albedo": w, "rough": 0.03, "alpha": 0.85})
		23:   # (packed earth and gravel: speckled with small stones)
			return material(id, [layer("noise", {"scale": 6.5, "octaves": 2.0, "lo": 0.2, "hi": 0.8, "rough": 0.95},
					{"color": Color(0.36, 0.27, 0.18), "color2": Color(0.78, 0.7, 0.54), "channels": ["albedo", "rough", "height"]}),
				layer("noise", {"scale": 17.0, "octaves": 1.0, "lo": 0.62, "hi": 0.7}, {"blend": "screen", "color": Color(0, 0, 0), "color2": _lin(0.12), "channels": ["albedo"]})],
				"opaque", {"albedo": c, "rough": 0.95})
		24:   # (a lawn: kept grass, mottled)
			return material(id, [layer("noise", {"scale": 0.35, "octaves": 2.0, "lo": 0.0, "hi": 1.0, "rough": 0.92},
					{"color": Color(0.2, 0.33, 0.1), "color2": Color(0.38, 0.5, 0.17), "channels": ["albedo", "rough"]}),
				_mottle(9.0, 0.35, 0.65)], "opaque", {"albedo": c, "rough": 0.92})
		25:   # (a lit window: lamplight within, warm and wavering)
			return material(id, [layer("flame", {"flicker": 0.4, "speed": 0.3, "strength": 0.6}, {"color": Color(1.0, 0.46, 0.16)})],
				"opaque", {"albedo": Color(0.03, 0.022, 0.015), "rough": 1.0}, {"night": true, "day_fold": true})
	return material(id, [solid(c, r)], "opaque", {"albedo": c, "rough": r})


## The android kit's recolour materials -> palette slots (palette_mat(skin, "char"); tools/ec_char_materials.py).
const CHAR_SLOTS := {"AUT_Armor": "main", "AUT_Armor2": "second", "AUT_Red": "accent", "AUT_Red2": "iron", "AUT_Glow": "lamp",
	"AUT_GlowY": "screen", "MIN_RifleBody": "steel", "MIN_RifleDark": "emblem_ground", "MIN_RifleGold": "gold",
	"MIN_RifleGlow": "emblem_ink"}
const CHAR_PATH := "res://data/ecurve/char_materials.json"


## data/ecurve/char_materials.json (read once; kept as an Engine meta - no static var: live reload).
static func char_table() -> Dictionary:
	# (read and stored under the registry's lock: workers meshing at once raced on the meta - it crashed the engine)
	_lock.lock()
	if not Engine.has_meta("ec_char_mats"):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHAR_PATH)) if FileAccess.file_exists(CHAR_PATH) else null
		var t: Dictionary = d if d is Dictionary else {"materials": {}, "palettes": {}}
		Engine.set_meta("ec_char_mats", t)
	var out: Dictionary = Engine.get_meta("ec_char_mats")
	_lock.unlock()
	return out


## The android kit's material name of a char id ("char.aut_armor" -> "AUT_Armor"; "" if none).
static func char_name(id: String) -> String:
	var low := id.trim_prefix("char.")
	for k: String in (char_table().get("materials", {}) as Dictionary):
		if k.to_lower() == low:
			return k
	return ""


## A character part's metal and roughness by its material's name (android kit.gd surface(): the game's rules).
static func _char_surface(name: String) -> Array:
	var n := name.to_lower()
	for k in ["bone", "hide", "wing", "skin", "crest"]:
		if k in n:
			return [0.0, 0.7]
	for k in ["gold", "bronze", "gun", "trim"]:
		if k in n:
			return [0.9, 0.28]
	if "armor" in n or "armour" in n or "horn" in n or "blade" in n:
		return [0.55, 0.32]
	if "grey" in n or "red" in n or "navy" in n or "blue" in n:
		return [0.45, 0.38]
	if "joint" in n or "cable" in n or "claw" in n or "boot" in n:
		return [0.2, 0.6]
	for k in ["leather", "coat", "cape", "hat", "cloth", "quiver", "haft"]:
		if k in n:
			return [0.0, 0.75]
	return [0.4, 0.45]


static func _char(id: String) -> Dictionary:
	var nm := char_name(id)
	if nm == "":
		return material(id, [], "opaque", {}, {"clean": true})
	var rec: Dictionary = char_table()["materials"][nm]
	var c: Array = rec.get("color", [0.8, 0.8, 0.8])
	var col: Variant = ("p:" + str(CHAR_SLOTS[nm])) if CHAR_SLOTS.has(nm) else Color(c[0], c[1], c[2])
	if str(rec.get("kind", "toon")) == "glow":
		var st := float(rec.get("strength", 1.6))
		return material(id, [solid(col, 0.4, 0.0, st)], "opaque", {"albedo": col, "rough": 0.4}, {"clean": true})
	var mr := _char_surface(nm)
	return material(id, [solid(col, float(mr[1]), float(mr[0]))], "opaque", {"albedo": col, "rough": float(mr[1]), "metal": float(mr[0])}, {"clean": true})


static func _building_colour(i: int) -> Color:
	# (CosmosTown.LOOKS[""] for the palette's 12; then flames, lamp metal, picture, gilt, glass, leaf, bloom, beam
	# ends, painted, water, earth, lawn, lit window)
	const C := [[0.9, 0.72, 0.48], [0.78, 0.64, 0.46], [0.9, 0.8, 0.64], [0.75, 0.4, 0.2], [0.25, 0.16, 0.1],
		[0.2, 0.6, 0.6], [0.7, 0.4, 0.2], [0.05, 0.04, 0.03], [0.92, 0.85, 0.72], [0.36, 0.22, 0.12], [0.7, 0.38, 0.2],
		[0.8, 0.66, 0.48], [1.0, 0.55, 0.18], [0.3, 0.26, 0.2], [1.0, 0.6, 0.25], [0.85, 0.8, 0.7], [0.98, 0.7, 0.26],
		[0.1, 0.48, 0.95], [0.2, 0.36, 0.13], [0.95, 0.7, 0.8], [0.45, 0.3, 0.18], [0.9, 0.85, 0.75], [0.1, 0.3, 0.35],
		[0.45, 0.36, 0.26], [0.25, 0.45, 0.18], [1.0, 0.75, 0.4]]
	var c: Array = C[i]
	return Color(c[0], c[1], c[2])


static func _building_rough(i: int) -> float:
	const R := [0.85, 0.9, 0.7, 0.55, 0.5, 0.75, 0.6, 0.9, 0.8, 0.85, 0.8, 0.9]
	return float(R[i]) if i < R.size() else (0.3 if i in [13, 16, 17, 22] else 0.8)


## A material's definition: one set by `define`, else the game's own.
static func def_of(id: String) -> Dictionary:
	_lock.lock()
	var d: Variant = _defs.get(id)
	_lock.unlock()
	return d if d != null else builtin(id)


## Set (or replace) a material's definition: its row rewritten in the table at once (seen everywhere, live).
static func define(d: Dictionary) -> void:
	var id := str(d.get("id", ""))
	if id == "":
		return
	_lock.lock()
	_defs[id] = d
	_version += 1
	_lock.unlock()
	var n := number_of(id)
	_fill.lock()
	if _image != null and n < _image.get_height():
		_write_row(n, row_of(d))
		_table.update(_image)
	elif _image != null:
		_rebuild()
	_fill.unlock()


## Whether a material is see-through (the mesher's "glass" family).
static func is_glass(id: String) -> bool:
	return str(def_of(id).get("family", "opaque")) == "glass"


## A number that changes whenever a definition does (in cache keys: §2.5).
static func table_version() -> int:
	return _version


# --- the table row ---------------------------------------------------------------------------------------------

## A colour parameter as the table's (r, g, b, slot): slot -1 a literal colour, else the PALETTE index of "p:<slot>".
static func colour_code(c: Variant) -> Color:
	if c is String and (c as String).begins_with("p:"):
		return Color(0, 0, 0, float(PALETTE.find((c as String).substr(2))))
	if c is String:
		var s := c as String
		return Color(Color.from_string(s, Color.MAGENTA), -1.0) if s != "" else Color(0, 0, 0, -1.0)
	if c is Array and (c as Array).size() >= 3:
		return Color(float(c[0]), float(c[1]), float(c[2]), -1.0)
	if c is Color:
		var col := c as Color
		return Color(col.r, col.g, col.b, -1.0)
	return Color(1, 1, 1, -1.0)


## The colour parameter a code stands for: "p:<slot>" or a Color.
static func colour_of(code: Color) -> Variant:
	if code.a >= 0.0:
		return "p:" + str(PALETTE[clampi(int(code.a + 0.5), 0, PALETTE.size() - 1)])
	return Color(code.r, code.g, code.b)


## A definition as its table row: ROW texels x 4 floats.
static func row_of(d: Dictionary) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	r.resize(ROW * 4)
	var b: Dictionary = d.get("base", {})
	_set_tx(r, 0, colour_code(b.get("albedo", Color(0.5, 0.5, 0.5))))
	_set_tx(r, 1, Color(float(b.get("metal", 0.0)), float(b.get("rough", 0.6)), float(b.get("emit", 0.0)), float(b.get("alpha", 1.0))))
	_set_tx(r, 2, colour_code(b.get("emit_color", Color(1, 1, 1))))
	var layers: Array = d.get("layers", [])
	var flags := 0
	var fl: Dictionary = d.get("flags", {})
	for i in FLAGS.size():
		if bool(fl.get(FLAGS[i], false)):
			flags |= 1 << i
	var count := mini(layers.size(), MAX_LAYERS)
	_set_tx(r, 3, Color(float(count), 1.0 if str(d.get("family", "opaque")) == "glass" else 0.0, float(flags), float(LAYOUT_V)))
	for i in count:
		var L: Dictionary = layers[i]
		var t := BASE + i * LAYER_TEXELS
		var kind := str(L.get("kind", "solid"))
		_set_tx(r, t, Color(float(maxi(KINDS.find(kind), 0)), 1.0 if bool(L.get("on", true)) else 0.0,
			float(maxi(BLENDS.find(str(L.get("blend", "mix"))), 0)), float(L.get("opacity", 1.0))))
		var ch: Array = L.get("channels", ["albedo"])
		_set_tx(r, t + 1, Color(_has(ch, "albedo"), _has(ch, "rough"), _has(ch, "metal"), _has(ch, "emit")))
		_set_tx(r, t + 2, colour_code(L.get("color", Color(1, 1, 1))))
		_set_tx(r, t + 3, colour_code(L.get("color2", Color(0, 0, 0))))
		var names: Array = PARAMS.get(kind, [])
		var p: Dictionary = L.get("params", {})
		var v := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
		var dflt: Dictionary = DEFAULTS.get(kind, {})
		for k in mini(names.size(), 7):
			v[k] = float(p.get(names[k], dflt.get(names[k], 0.0)))
		_set_tx(r, t + 4, Color(v[0], v[1], v[2], v[3]))
		_set_tx(r, t + 5, Color(v[4], v[5], v[6], _has(ch, "height")))
		var m: Variant = L.get("mask")
		if m is Dictionary:
			var mp: Array = (m as Dictionary).get("params", [])
			_set_tx(r, t + 6, Color(float(maxi(KINDS.find(str(m.get("kind", ""))), 0)), 1.0 if bool(m.get("invert", false)) else 0.0,
				float(mp[0]) if mp.size() > 0 else 0.0, float(mp[1]) if mp.size() > 1 else 0.0))
	return r


## A row read back as a definition (`id` given): what `row_of` wrote - the round trip the tests hold it to.
static func def_of_row(id: String, r: PackedFloat32Array) -> Dictionary:
	var t3 := _tx(r, 3)
	var t1 := _tx(r, 1)
	var flags := {}
	for i in FLAGS.size():
		if int(t3.b) & (1 << i):
			flags[FLAGS[i]] = true
	var layers := []
	for i in int(t3.r):
		var t := BASE + i * LAYER_TEXELS
		var h := _tx(r, t)
		var kind := str(KINDS[clampi(int(h.r), 0, KINDS.size() - 1)])
		var c := _tx(r, t + 1)
		var t5 := _tx(r, t + 5)
		var ch := []
		for k in 4:
			if [c.r, c.g, c.b, c.a][k] > 0.5:
				ch.append(CHANNELS[k])
		if t5.a > 0.5:
			ch.append("height")
		var names: Array = PARAMS.get(kind, [])
		var t4 := _tx(r, t + 4)
		var v := [t4.r, t4.g, t4.b, t4.a, t5.r, t5.g, t5.b]
		var p := {}
		for k in mini(names.size(), 7):
			p[names[k]] = v[k]
		var mk := _tx(r, t + 6)
		var mask: Variant = null
		if int(mk.r) > 0:
			mask = {"kind": KINDS[int(mk.r)], "invert": mk.g > 0.5, "params": [mk.b, mk.a]}
		layers.append({"kind": kind, "on": h.g > 0.5, "blend": BLENDS[clampi(int(h.b), 0, BLENDS.size() - 1)], "opacity": h.a,
			"channels": ch, "color": colour_of(_tx(r, t + 2)), "color2": colour_of(_tx(r, t + 3)), "params": p, "mask": mask})
	return {"id": id, "name": id.get_slice(".", 1) if id.contains(".") else id, "family": "glass" if t3.g > 0.5 else "opaque",
		"base": {"albedo": colour_of(_tx(r, 0)), "metal": t1.r, "rough": t1.g, "emit": t1.b, "alpha": t1.a,
			"emit_color": colour_of(_tx(r, 2))}, "flags": flags, "layers": layers}


static func _has(a: Array, k: String) -> float:
	return 1.0 if a.has(k) else 0.0


static func _set_tx(r: PackedFloat32Array, texel: int, c: Color) -> void:
	r[texel * 4] = c.r
	r[texel * 4 + 1] = c.g
	r[texel * 4 + 2] = c.b
	r[texel * 4 + 3] = c.a


static func _tx(r: PackedFloat32Array, texel: int) -> Color:
	return Color(r[texel * 4], r[texel * 4 + 1], r[texel * 4 + 2], r[texel * 4 + 3])


# --- the table texture -----------------------------------------------------------------------------------------

## The one table texture (made at first use: a row for every known id, the user's included). Main thread or not:
## it's a resource - but `define` updates it, so make it on the main thread first (palette_mat does).
static func table() -> ImageTexture:
	if _table == null:
		_fill.lock()
		if _table == null:   # (made by another thread meanwhile)
			_rebuild()
		_fill.unlock()
	return _table


## The table made whole.
static func _rebuild() -> void:
	_fill.lock()
	_image = null
	_written = {}
	_grow()
	_fill.unlock()


## The rows not in the table yet put in it (all of them, there being none), the image made taller when it must be.
static func _grow() -> void:
	_fill.lock()
	_grow_due = false
	_lock.lock()
	_load()
	var names := _names.duplicate()
	_lock.unlock()
	var rows := 1
	for n: int in names:
		rows = maxi(rows, n + 1)
	var taller := _image == null or _image.get_height() < rows
	if taller:
		var img := Image.create_empty(ROW, rows + 32, false, Image.FORMAT_RGBAF)   # (some to spare: the next ones only written)
		if _image != null:
			img.blit_rect(_image, Rect2i(Vector2i.ZERO, _image.get_size()), Vector2i.ZERO)
		_image = img
	for n: int in names:
		if not _written.has(n):
			_write_row(n, row_of(def_of(names[n])))
	if _table == null:
		_table = ImageTexture.create_from_image(_image)
	elif taller:
		_table.set_image(_image)   # (the same resource: every material holding it sees the new rows)
	else:
		_table.update(_image)
	_version += 1
	_fill.unlock()


static func _write_row(n: int, r: PackedFloat32Array) -> void:
	_written[n] = true
	for t in ROW:
		_image.set_pixel(t, n, _tx(r, t))


## The row of a number as the table holds it now (tests).
static func table_row(n: int) -> PackedFloat32Array:
	table()
	var r := PackedFloat32Array()
	r.resize(ROW * 4)
	if n < _image.get_height():
		for t in ROW:
			_set_tx(r, t, _image.get_pixel(t, n))
	return r


# --- palettes --------------------------------------------------------------------------------------------------

## An empire's palette as the shader's material: `kind` "hull" (worn, outside), "inside" (cleaner, no mirror metal,
## banners stirring), "station" (plates at its scale, floodlit), "glass" (the see-through family's shader) - the same
## colours and devices as EmpireKit.mat (LOOKS). Shared: one material a palette.
static func palette_mat(name := "minoa", kind := "hull") -> ShaderMaterial:
	var key := name + "|" + kind
	_fill.lock()
	var had: ShaderMaterial = _mats.get(key)
	_fill.unlock()
	if had != null:
		if had.get_shader_parameter("noise_tex") == null:   # (made before the world's noise was ready: given it now)
			var nz: Variant = Cosmos.noise_ready()
			if nz:
				had.set_shader_parameter("noise_tex", nz)
		return had
	var m := make_palette(name, kind)
	_fill.lock()
	if _mats.get(key) != null:   # (another thread's, made meanwhile: one a palette)
		m = _mats[key]
	_mats[key] = m
	_fill.unlock()
	return m


## A palette material of its own (not shared), as `palette_mat`. Kinds: an empire's "hull", "inside", "station",
## "glass" (EmpireKit.LOOKS); a town's "town" / "town_glass" (`name` a CosmosTown.LOOKS key: its 12 colours in
## PALETTE's order, its cut stone, its fresco band); a character's "char" / "char_glass" (`name` a skin:
## char_materials.json's palette - CHAR_SLOTS).
static func make_palette(name := "minoa", kind := "hull") -> ShaderMaterial:
	var L: Dictionary = EmpireKit.look(name)
	var m := ShaderMaterial.new()
	m.shader = load(GLASS_PATH if kind == "glass" or kind.ends_with("_glass") else SHADER_PATH)
	m.set_shader_parameter("ec_table", table())
	var nz: Variant = Cosmos.noise_ready()
	if nz:
		m.set_shader_parameter("noise_tex", nz)
	var pc := palette_of(name, kind)
	for k: String in pc:
		m.set_shader_parameter("p_" + k, pc[k])
	m.set_shader_parameter("emblem", int(L["emblem"]))
	m.set_shader_parameter("frieze", int(L["frieze"]))
	m.set_shader_parameter("wear", float(L["wear"]) * (0.35 if kind == "inside" else 1.0))
	m.set_shader_parameter("inside", 1.0 if kind == "inside" else 0.0)
	m.set_shader_parameter("blocks", float(L["blocks"]))
	m.set_shader_parameter("marble", float(L["marble"]))
	m.set_shader_parameter("panel", float(L["panel"]) * (4.0 if kind == "station" else 1.0))
	m.set_shader_parameter("flood", 0.45 if kind == "station" else 0.0)
	m.set_shader_parameter("sway", 0.18 if kind == "inside" else (1.4 if kind == "station" else 0.0))
	m.set_shader_parameter("glow", 1.0)
	if kind.begins_with("town"):
		# (CosmosTown.material's: cut stone 1 the stone, 2 the walls too, 0 none; Mycenae's great blocks; the band)
		m.set_shader_parameter("t_ashlar", 0.0 if name == "cave" else (2.0 if name in ["dungeon", "athens", "ionia", "sparta", "mycenae"] else 1.0))
		m.set_shader_parameter("t_cyclopean", 1.0 if name == "mycenae" else 0.0)
		m.set_shader_parameter("t_band", int(CosmosTown.BANDS.get(name, 0)))
		var tl: Array = CosmosTown.LOOKS.get(name, CosmosTown.LOOKS[""])
		var ink: Array = tl[6] if name in ["sparta", "mycenae"] else [0.93, 0.88, 0.74]
		m.set_shader_parameter("t_band_ink", Color(ink[0], ink[1], ink[2]).srgb_to_linear())   # (as CosmosTown.material)
		m.set_shader_parameter("wear", 0.0)
	elif kind.begins_with("char"):
		m.set_shader_parameter("wear", 0.0)
	m.set_meta("ec_palette", key_of(name, kind))
	return m


## The palette's slots -> colours for `kind` (palette_colours for an empire's; a town's / a character's as
## make_palette says).
static func palette_of(name: String, kind := "hull") -> Dictionary:
	if kind.begins_with("town"):
		var tl: Array = CosmosTown.LOOKS.get(name, CosmosTown.LOOKS[""])
		var out := {}
		for i in PALETTE.size():
			var c: Array = tl[i]
			# (CosmosTown.material hands these to building.gdshader already made linear and the renderer makes them
			# linear again - the towns' look as the game has always drawn it: kept)
			out[PALETTE[i]] = Color(c[0], c[1], c[2]).srgb_to_linear()
		return out
	if kind.begins_with("char"):
		var pals: Dictionary = char_table().get("palettes", {})
		var mine: Dictionary = pals.get(name, pals.get("minoan", {}))
		var base: Dictionary = pals.get("minoan", {})
		var out := palette_colours("minoa")
		for k: String in out:
			var c: Variant = mine.get(k, base.get(k))
			if c is Array:
				out[k] = Color(c[0], c[1], c[2])
		return out
	return palette_colours(name)


## The palettes to preview with (Morpheas's drop-down): [[name, kind, label]...] - the empires' hulls, the towns',
## the characters'.
static func palette_choices() -> Array:
	var out := []
	for e: String in EmpireKit.LOOKS:
		out.append([e, "hull", e.capitalize()])
	for e: String in CosmosTown.LOOKS:
		if e != "":
			out.append([e, "town", e.capitalize() + " town"])
	for sk: String in (char_table().get("palettes", {}) as Dictionary):
		out.append([sk, "char", sk.capitalize() + " (character)"])
	return out


## The palette kind a material looks right in: building.* a town's, char.* a character's, the rest an empire's hull.
static func palette_kind_for(id: String) -> String:
	if id.begins_with("building."):
		return "town"
	if id.begins_with("char."):
		return "char"
	return "hull"


static func key_of(name: String, kind: String) -> String:
	return name + "|" + kind


## An empire's palette slots -> colours (EmpireKit.LOOKS; the screen's blue is empire.gdshader's own).
static func palette_colours(name: String) -> Dictionary:
	var L: Dictionary = EmpireKit.look(name)
	return {"main": L["main"], "accent": L["accent"], "second": L["accent2"], "iron": L["iron"], "steel": L["steel"],
		"gold": L["gold"], "lamp": L["lamp"], "screen": Color(1.0, 0.47, 0.1), "emblem_ground": L["e_ground"],
		"emblem_ink": L["e_ink"], "frieze_ground": L["f_ground"], "frieze_ink": L["f_ink"]}


## The empire zone's material id (EmpireKit's zone number -> "empire.<zone>").
static func zone_id(zone: int) -> String:
	return str(EMPIRE_ZONES[clampi(zone, 0, EMPIRE_ZONES.size() - 1)])


## The building slot's material id (CosmosTown's slot number -> "building.<slot>").
static func slot_id(slot: int) -> String:
	return str(BUILDING_SLOTS[clampi(slot, 0, BUILDING_SLOTS.size() - 1)])


# --- the user's own materials (data/ecurve/materials.json) --------------------------------------------------------

## (in _load, the lock held: Mutex is recursive) The file's definitions put over the game's.
static func _load_mine() -> void:
	if not FileAccess.file_exists(MINE_PATH):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(MINE_PATH))
	if not (d is Dictionary):
		return
	for j: Variant in (d as Dictionary).get("materials", []):
		if j is Dictionary and str(j.get("id", "")) != "":
			var def := of_json(j)
			_defs[def["id"]] = def
			if not _ids.has(def["id"]):
				number_of(def["id"])


## The ids the user made ("mine.*") or changed (a game id defined over its built-in look), sorted.
static func mine_ids() -> PackedStringArray:
	_lock.lock()
	_load()
	var out := PackedStringArray()
	for id: String in _defs:
		if id.begins_with("mine.") or row_of(_defs[id]) != row_of(builtin(id)):
			out.append(id)
	_lock.unlock()
	out.sort()
	return out


## The game's own ids (empire.*, building.*, char.*, default), by number.
static func game_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for id in all_ids():
		if number_of(id) < USER_FROM:
			out.append(id)
	return out


## The file's text for the user's materials now (what `save_mine` writes).
static func mine_json() -> String:
	var list := []
	for id in mine_ids():
		list.append(to_json(def_of(id)))
	return JSON.stringify({"v": 1, "materials": list}, "\t") + "\n"


## Writes the user's materials to `path` (the tool passes EditTarget.write_path(MINE_PATH)). OK or an error.
static func save_mine(path := MINE_PATH) -> int:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(mine_json())
	f.close()
	return OK


## Forgets a definition (a "mine.*" gone; a game id back to its built-in look) - its row rewritten.
static func undefine(id: String) -> void:
	_lock.lock()
	_defs.erase(id)
	_version += 1
	_lock.unlock()
	var n := number_of(id)
	_fill.lock()
	if _image != null and n < _image.get_height():
		_write_row(n, row_of(def_of(id)))
		_table.update(_image)
	_fill.unlock()


## A definition as JSON-safe data (colours [r, g, b] in sRGB, rounded).
static func to_json(d: Dictionary) -> Dictionary:
	return _jsonish(d)


static func _jsonish(v: Variant) -> Variant:
	if v is Color:
		var c := v as Color
		return [snappedf(c.r, 0.0001), snappedf(c.g, 0.0001), snappedf(c.b, 0.0001)]
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _jsonish(v[k])
		return o
	if v is Array:
		return (v as Array).map(func(x): return _jsonish(x))
	if v is float:
		return snappedf(v, 0.00001)
	return v


## A definition from its JSON (colours back to Color; the shape `material` gives).
static func of_json(j: Dictionary) -> Dictionary:
	var b: Dictionary = (j.get("base", {}) as Dictionary).duplicate()
	for k in ["albedo", "emit_color"]:
		if b.has(k):
			b[k] = _colour_json(b[k])
	var layers := []
	for L: Variant in j.get("layers", []):
		if not (L is Dictionary):
			continue
		var l: Dictionary = (L as Dictionary).duplicate(true)
		for k in ["color", "color2"]:
			if l.has(k):
				l[k] = _colour_json(l[k])
		var m: Variant = l.get("mask")
		l["mask"] = m if m is Dictionary else null
		layers.append(l)
	var d := material(str(j.get("id", "")), layers, str(j.get("family", "opaque")), b, j.get("flags", {}))
	d["name"] = str(j.get("name", d["name"]))
	return d


static func _colour_json(c: Variant) -> Variant:
	if c is Array and (c as Array).size() >= 3:
		return Color(float(c[0]), float(c[1]), float(c[2]))
	return c


# --- per-face assignment (design §5.1; the ECurve editor's Assign - track E calls these) ----------------------------

## `eco` (an ECurve object) with material `id` on faces `faces` (indices into its faces; out of range ignored): a new
## object - `mats` gains the id if new, `fm` points the faces at it, slots no face uses any more are dropped (the
## rest renumbered, kept in order). A face with no `fm` yet is on slot 0. One call = one undo step for the caller.
static func assign_faces(eco: Dictionary, faces: Variant, id: String) -> Dictionary:
	var o := eco.duplicate()
	var f: PackedInt32Array = o.get("f", PackedInt32Array())
	var nf := f.size() / 4
	var fm := PackedInt32Array(o.get("fm", PackedInt32Array()))
	var mats := PackedStringArray(o.get("mats", PackedStringArray()))
	if mats.is_empty():
		mats.append("default")
	var old := fm.size()
	fm.resize(nf)
	for i in range(old, nf):
		fm[i] = 0
	var slot := mats.find(id)
	if slot < 0:
		mats.append(id)
		slot = mats.size() - 1
	var ngm := PackedInt32Array(o.get("ngm", PackedInt32Array()))   # (the knife's triangles and n-gons: faces nf..)
	for fi: Variant in faces:
		var k := int(fi)
		if k >= 0 and k < nf:
			fm[k] = slot
		elif k >= nf and k - nf < ngm.size():
			ngm[k - nf] = slot
	# (slots in use, in order; the rest dropped)
	var used := {}
	for v in fm:
		used[clampi(v, 0, mats.size() - 1)] = true
	for v in ngm:
		used[clampi(v, 0, mats.size() - 1)] = true
	var remap := PackedInt32Array()
	remap.resize(mats.size())
	var keep := PackedStringArray()
	for s in mats.size():
		if used.has(s):
			remap[s] = keep.size()
			keep.append(mats[s])
		else:
			remap[s] = 0
	for i in nf:
		fm[i] = remap[clampi(fm[i], 0, mats.size() - 1)]
	for i in ngm.size():
		ngm[i] = remap[clampi(ngm[i], 0, mats.size() - 1)]
	o["fm"] = fm
	if o.has("ngm"):
		o["ngm"] = ngm
	o["mats"] = keep
	return o


## Every face of `eco` given material `id`.
static func assign_all(eco: Dictionary, id: String) -> Dictionary:
	var faces := range((eco.get("f", PackedInt32Array()) as PackedInt32Array).size() / 4 + (eco.get("ngm", PackedInt32Array()) as PackedInt32Array).size())
	return assign_faces(eco, faces, id)


## Material `from` replaced by `to` wherever `eco` uses it (a swap: one slot renamed, or merged into `to`'s).
static func replace(eco: Dictionary, from: String, to: String) -> Dictionary:
	return assign_faces(eco, faces_using(eco, from), to)


## The faces of `eco` wearing material `id` ("Select faces using it").
static func faces_using(eco: Dictionary, id: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var mats := PackedStringArray(eco.get("mats", PackedStringArray()))
	var fm := PackedInt32Array(eco.get("fm", PackedInt32Array()))
	var nf := (eco.get("f", PackedInt32Array()) as PackedInt32Array).size() / 4
	if mats.is_empty():
		mats.append("default")
	for i in nf:
		var s := fm[i] if i < fm.size() else 0
		if str(mats[clampi(s, 0, mats.size() - 1)]) == id:
			out.append(i)
	var ngm := PackedInt32Array(eco.get("ngm", PackedInt32Array()))   # (the knife's triangles and n-gons: faces nf..)
	for g in ngm.size():
		if str(mats[clampi(ngm[g], 0, mats.size() - 1)]) == id:
			out.append(nf + g)
	return out


## The materials `eco`'s faces wear, in slot order (unused slots left out).
static func used_ids(eco: Dictionary) -> PackedStringArray:
	var mats := PackedStringArray(eco.get("mats", PackedStringArray()))
	if mats.is_empty():
		mats.append("default")
	var fm := PackedInt32Array(eco.get("fm", PackedInt32Array()))
	var nf := (eco.get("f", PackedInt32Array()) as PackedInt32Array).size() / 4
	var seen := {}
	for i in nf:
		seen[clampi(fm[i] if i < fm.size() else 0, 0, mats.size() - 1)] = true
	for v in PackedInt32Array(eco.get("ngm", PackedInt32Array())):
		seen[clampi(v, 0, mats.size() - 1)] = true
	var out := PackedStringArray()
	for s in mats.size():
		if seen.has(s):
			out.append(mats[s])
	return out


## A swatch colour for material `id` in palette `pal` (its base, or its first solid / colour layer's): sRGB.
static func swatch(id: String, pal: Dictionary) -> Color:
	var d := def_of(id)
	var c: Variant = (d.get("base", {}) as Dictionary).get("albedo", Color(0.5, 0.5, 0.5))
	for L: Dictionary in d.get("layers", []):
		if str(L.get("kind", "")) in ["solid", "noise", "gradient", "emblem", "frieze", "flame", "hazard"] and bool(L.get("on", true)) \
				and str(L.get("blend", "mix")) == "mix" and float(L.get("opacity", 1.0)) > 0.5:
			c = L.get("color2", c) if str(L["kind"]) in ["emblem", "frieze"] else L.get("color", c)
			break
	if c is String and (c as String).begins_with("p:"):
		return pal.get((c as String).substr(2), Color(0.5, 0.5, 0.5))
	var code := colour_code(c)
	return Color(code.r, code.g, code.b)
