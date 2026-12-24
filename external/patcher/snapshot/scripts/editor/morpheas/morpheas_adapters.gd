class_name MorpheasAdapters
extends RefCounted
## Morpheas's registry: every procedural generator of the game it can preview,
## each an adapter -
##   {id, label, category, source (the script it runs - the one edited), about,
##    empires (the looks it comes in, [] none), params [[key, default, lo, hi] |
##    [key, default, [options]] | [key, Color] | [key, bool]],
##    build: func(script, ctx) -> result}
## build() runs on a worker with the compiled copy of `source` (the code as
## edited - MorpheasCompile) and ctx {seed, emp, params}; it calls the generator's
## own entry point and returns plain data:
##   {surfaces: [{arrays, material (a CustomAssets name, or a Callable the main
##    thread calls), format, custom (a one-instance MultiMesh's custom data: the
##    shaders that read INSTANCE_CUSTOM), xform (where it sits), instance (instance
##    uniforms)}], node (made off the tree: a station,
##    an animal), size (m, for framing), note}
## and the main thread makes the meshes (a surface a frame, big ones in pieces).
## Generators that need the game round them get a small stand-in: the bridges a
## PlanetShape of their own (StubShape - a river between two banks) and a road
## over it; the plants a planet's look; the animals no planet (they move in place:
## MorpheasAnim plays their rigs, gaits and shaders).
## Assets of your own (CustomAssets, data/assets.json) are adapters too.

const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates", ""]
const CATEGORIES := ["Ships", "Stations", "Interiors", "Monsters", "Towns", "Roads", "Building", "Planets", "Underwater", "Flora", "Fauna",
	"Characters", "Weapons", "Rocks", "Minerals", "Space", "Effects", "Items", "Textures", "Custom"]


## Every adapter: the game's generators, then your own assets (`registry`: data/assets.json - or a mod's).
static func all(registry := CustomAssets.REGISTRY) -> Array:
	var out: Array = [
		{"id": "ship", "label": "Empire ships", "category": "Ships", "source": "res://scripts/world/models/empire_hulls.gd",
			"about": "The empires' ships (EmpireHulls.design, built with ShipKit): each empire's two designs, small (fighters, patrols, raiders) or big (traders) - or at a class's true size (Size) - as they fly or landed: legs out, wings folded, the stern's door down as the boarding ramp (Pose).",
			"empires": EMPIRES, "params": [["size", "small", ["small", "big", "fighter", "patrol", "shuttle", "trader", "freighter", "hauler"]], ["design", "1", ["1", "2"]], ["pose", "flying", ["flying", "landed"]]], "kind": ["emp", "size", "design"], "build": _ship},
		{"id": "minoan_ship", "label": "Your ship (Minoan hauler)", "category": "Ships", "source": "res://scripts/world/models/minoan_ship.gd",
			"about": "Your ship's hull and its windows (MinoanShip.build, with ShipKit) - as it flies, or landed: its legs out (Pose).", "empires": [], "params": [["pose", "flying", ["flying", "landed"]]], "build": _minoan},
		{"id": "station", "label": "Space stations", "category": "Stations", "source": "res://scripts/world/space/cosmos_station.gd",
			"about": "Each empire's station (CosmosStation._athens, _sparta...): laid out by its seed, its parts baked into one mesh.",
			"empires": EMPIRES, "params": [], "build": _station},
		{"id": "monster", "label": "Space monsters", "category": "Monsters", "source": "res://scripts/world/space/cosmos_monster.gd",
			"about": "The monsters' kit (CosmosMonster.Body): lofted bodies, heads, fins - one mesh swaying in its shader.",
			"empires": [], "params": [["kind", "cetus", CosmosMonster.KINDS]], "build": _monster},
		{"id": "town", "label": "Towns", "category": "Towns", "source": "res://scripts/world/life/cosmos_town.gd",
			"about": "A town by its seed (CosmosTown.Builder): palace, houses, shrine, storehouse, landing field - the empire's architecture.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != ""), "params": [["kind", "village", ["village", "city"]]], "build": _town},
		{"id": "bridge", "label": "Road bridges", "category": "Roads", "source": "res://scripts/world/life/road_bridges.gd",
			"about": "A road's bridge over a river (RoadBridges.of_road, piece) - on a stand-in ground: a river between two banks.",
			"empires": EMPIRES, "params": [["river", 80.0, 20.0, 260.0], ["banks", 4.0, 1.0, 14.0]], "build": _bridge},
		{"id": "flora", "label": "Plants", "category": "Flora", "source": "res://scripts/world/life/cosmos_flora.gd",
			"about": "A plant species (CosmosFlora._species): trees, shrubs, grasses, flowers - with its levels of detail, chosen by distance as in the game.",
			"empires": [], "params": [["design", "olive", CosmosFlora.KIND_OF.keys()], ["world", "ocean", ["ocean", "ice", "volcanic", "rocky", "moon"]]], "build": _flora},
		{"id": "farm_plants", "label": "Farm crops and olive trees", "category": "Flora", "source": "res://scripts/world/life/farm_rig.gd",
			"about": "The cities' farms' olive tree, standing grain and vine (farmland_look.gd, farm.gdshader) as ECurve objects by part on a skeleton - the Animation editor's \"farm_olive\" / \"farm_grain\" / \"farm_vine\" have their wind clip, which the farms play.",
			"empires": [], "params": [["kind", "olive", ["olive", "grain", "vine"]]], "build": _farm_plant},
		{"id": "flora_lods", "label": "Plants' levels of detail", "category": "Flora", "source": "res://scripts/world/life/flora_lods.gd",
			"about": "A plant's chain of levels (FloraLods.chain): zoom out to watch it simplify, as the game's shader picks them.",
			"empires": [], "params": [["design", "oak", CosmosFlora.KIND_OF.keys()]], "build": _flora_lods},
		{"id": "fauna", "label": "Animals", "category": "Fauna", "source": "res://scripts/world/life/cosmos_fauna.gd",
			"about": "An animal species (CosmosFauna.species) built as the game builds it (CosmosCreature): the kit's parts on pivots, moving with its gait (no skeleton) - or a rigged model's skeleton and Rig.",
			"empires": [], "params": [["species", "goat", CosmosFauna.SPECIES.keys()]], "build": _fauna},
		{"id": "mammoth", "label": "Mushroom mammoth", "category": "Fauna", "source": "res://scripts/world/life/cosmos_mammoth.gd",
			"about": "The mushroom mammoth's own model (CosmosMammoth: its body, the fungus on its back, mammoth.gdshader's skin) on its skeleton (BONES), moved by its Rig.",
			"empires": [], "params": _beast_params("mykelephas"), "build": _beast.bind("mykelephas")},
		{"id": "trex_rig", "label": "Tyrannosaur in motion", "category": "Fauna", "source": "res://scripts/world/life/cosmos_trex.gd",
			"about": "The tyrannosaur as the game moves it (cosmos_trex.gd): its look's one skinned mesh on its skeleton (BONES), posed by its Rig - the walk and run on planted feet, its acts standing about, and a button for each move: the roar, the bite (and low, at a man), the prey shaken, the stomp, the tail whip.",
			"empires": [], "params": _beast_params("trex"), "build": _beast.bind("trex")},
		{"id": "triceratops_rig", "label": "Triceratops in motion", "category": "Fauna", "source": "res://scripts/world/life/cosmos_triceratops.gd",
			"about": "The triceratops as the game moves it (cosmos_triceratops.gd): its look's one skinned mesh on its skeleton (BONES), posed by its Rig - the walk and trot on planted feet, browsing, looking round, pawing the ground, and a button for its bellow and its horns' blow.",
			"empires": [], "params": _beast_params("triceratops"), "build": _beast.bind("triceratops")},
		{"id": "fox", "label": "Fox", "category": "Fauna", "source": "res://scripts/world/life/cosmos_fox.gd",
			"about": "The fox's own model (CosmosFox) on its skeleton (BONES), moved by its Rig.",
			"empires": [], "params": _beast_params("fox"), "build": _beast.bind("fox")},
		{"id": "dragonfly", "label": "Dragonfly", "category": "Fauna", "source": "res://scripts/world/life/cosmos_dragonfly.gd",
			"about": "The dragonfly's own model (CosmosDragonfly): its body and its wings, beating in their shader.",
			"empires": [], "params": _beast_params("dragonfly"), "build": _beast.bind("dragonfly")},
		{"id": "aeromanta", "label": "Aeromanta", "category": "Fauna", "source": "res://scripts/world/life/cosmos_aeromanta.gd",
			"about": "The aeromanta's own model (CosmosAeromanta): the gliding disc, its wings' wave in its shader.",
			"empires": [], "params": _beast_params("aeromanta"), "build": _beast.bind("aeromanta")},
		# (the characters: an entry each - its skin's code - after this list)
		{"id": "ec_crate", "label": "Store crates", "category": "Items", "source": "res://scripts/world/looks/ec_crate_look.gd",
			"about": "An empire's store crate made of ECurve objects (the construction kit's example): the shell, its steel posts and roundels in the layer \"body\", the lid a layer of its own - every object neutral, the empire's colours by zone.",
			"empires": EMPIRES, "params": [["red", false]], "build": _ec_look},
		{"id": "pirate_camp", "label": "Pirate camp props", "category": "Items", "source": "res://scripts/world/looks/pirate_camp_look.gd",
			"about": "The pirates' camp pieces as ECurve objects: tents of patched hide and sailcloth, plank-and-hull-plate shacks, crates and barrels, boulders, the signal mast, the cooking fire, a weapon rack, a lean-to, a loot pile, and the scrap-plate fence segment with its emitter pylons and the gate pylon. Pick the piece with kind.",
			"empires": [], "params": [["kind", "tent", ["tent", "shack", "crate", "barrels", "rock", "mast", "fire", "rack", "lean_to", "loot", "stakes", "gatepost", "gate", "lamp_post", "barrier", "generator", "cable"]], ["variant", 0, 0, 4]],
			"build": _ec_look},
		{"id": "rock", "label": "Asteroids", "category": "Rocks", "source": "res://scripts/world/space/cosmos_rocks.gd",
			"about": "A lumpy asteroid (CosmosRocks._rock_mesh) in its field's mineral tone.",
			"empires": [], "params": [["kind", "iron", ["iron", "titanium", "platinum"]], ["size", 20.0, 2.0, 80.0]], "build": _rock},
	]
	out.append_array(_character_entries())   # (the characters, made by the game's code: a skin each)
	out.append_array(_weapon_entries())   # (their weapons and carried pieces: an asset each, on its own skeleton)
	out.append_array(MorpheasAdaptersWorld.list())   # (the rest of the game's looks: interiors, planets, underwater... - its own file)
	out.append_array(MorpheasAdaptersTex.list())   # (the procedural textures: their own file)
	_rig_creatures(out)   # (the animals, monsters, sea and sky creatures: their models rigged - creature_rig.gd)
	for a in CustomAssets.list(registry):
		out.append(custom(a))
	return out


## The creature entries' builds wrapped: each result's ECurve model comes back rigged (objects bound to bones, the rig stored
## in the model - creature_rig.gd; the Animation editor's "creature_<species>" ... read it back).
static func _rig_creatures(list: Array) -> void:
	var cr: GDScript = load("res://scripts/world/life/creature_rig.gd")
	for a: Dictionary in list:
		var aid := str(a["id"])
		if not (aid in cr.ADAPTERS):
			continue
		var orig: Callable = a["build"]
		a["build"] = func(s: GDScript, c: Dictionary) -> Dictionary:
			return cr.call("rig_result", aid, c, orig.call(s, c))


## The adapter of one of your own assets (a copy of a game's generator - "kit", "from" -
## previews its kit the way the original is: the kit is the code edited).
static func custom(a: Dictionary) -> Dictionary:
	var out := {"id": "asset:" + str(a["id"]), "asset": str(a["id"]), "label": str(a.get("label", a["id"])), "category": str(a.get("category", "Custom")),
		"source": str(a["script"]), "about": str(a.get("about", "An asset of your own.")), "empires": [], "params": [], "custom": true, "build": _custom}
	if str(a.get("kit", "")) != "" and str(a.get("from", "")) != "":
		var orig := find(all_builtin(), str(a["from"]))
		if not orig.is_empty():
			out["source"] = str(a["kit"])
			out["script"] = str(a["script"])
			out["empires"] = orig["empires"]
			# (the original's knobs, at the values the copy was made with - its PARAMS: a Fighter duplicated opens a Fighter)
			var dv := copy_defaults(str(a["script"]))
			var ps := []
			for d in orig["params"]:
				var dd: Array = (d as Array).duplicate()
				var v: Variant = dv.get(str(dd[0]))
				if v is Array and not (v as Array).is_empty():
					dd[1] = v[0]
				ps.append(dd)
			out["params"] = ps
			out["kit_of"] = str(a["from"])
			out["build"] = orig["build"]
	return out


## A copied asset's own PARAMS ({name: [value, ...]}), read from its script's text (not loaded: listing the assets
## compiles no kit) - {} none or unreadable.
static func copy_defaults(script_path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(EditTarget.read_path(script_path))
	var at := text.find("const PARAMS := ")
	if at < 0:
		return {}
	var body := text.substr(at + "const PARAMS := ".length())
	var stop := body.find("\n\n")
	var v: Variant = str_to_var(body.substr(0, stop) if stop >= 0 else body)
	return v if v is Dictionary else {}


static var _builtin: Array = []


## The game's own generators' adapters (no assets of your own).
static func all_builtin() -> Array:
	if _builtin.is_empty():
		_builtin = all("res://-none-")
	return _builtin


## (A worker) Adapter `from`'s build with `script` in place of its source: a copied kit's asset in the game.
static func run(from: String, script: Script, ctx: Dictionary) -> Dictionary:
	var a := find(all_builtin(), from)
	if a.is_empty():
		return {"error": "no generator " + from}
	var c := ctx.duplicate()
	var p := defaults(a)
	p.merge(c.get("params", {}), true)
	c["params"] = p
	return (a["build"] as Callable).call(script, c)


static func find(list: Array, id: String) -> Dictionary:
	for a in list:
		if str(a["id"]) == id:
			return a
	return {}


## An adapter's knobs as values (their defaults).
static func defaults(a: Dictionary) -> Dictionary:
	var out := {}
	for p in a.get("params", []):
		out[p[0]] = p[1]
	return out


## Your own asset's knobs, from its PARAMS (the compiled copy's: they follow the code).
static func params_of(s: Script) -> Array:
	var out: Array = []
	var p: Variant = s.get_script_constant_map().get("PARAMS", {}) if s else {}
	if not p is Dictionary:
		return out
	for k in p:
		var v: Variant = p[k]
		if v is Array and v.size() >= 3 and (v[0] is float or v[0] is int):
			out.append([k, v[0], v[1], v[2]])
		elif v is Array and v.size() >= 2 and v[1] is Array:
			out.append([k, v[0], v[1]])
		elif v is Color or v is bool:
			out.append([k, v])
		elif v is Array and v.size() == 1:
			out.append([k, v[0]])
	return out


## A look made of ECurve objects (`build(seed, params) -> {"model": ECM, ...}` - design §3.2): its model is the scene
## (MorpheasModel.after_rebuild: layers of objects, each meshed by the one mesher).
static func _ec_look(s: GDScript, c: Dictionary) -> Dictionary:
	var r: Variant = s.build(int(c.get("seed", 0)), (c.get("params", {}) as Dictionary).duplicate())
	if not r is Dictionary or not (r as Dictionary).get("model") is Dictionary:
		return {"error": "the look gives no ECurve model"}
	var out: Dictionary = (r as Dictionary).duplicate()
	var sz: Variant = out.get("size", 1.0)
	out["size"] = (sz as Vector3).length() * 0.5 if sz is Vector3 else float(sz)
	return out


## Whether an asset opens as the family's own spline cages (every family is built as cages in the game since S1-S8; the
## Engine meta "morpheas_auto_cage" false keeps the generator's plain parts - the tests of the generic preview).
static func cage_wanted() -> bool:
	if Engine.has_meta("plain_threads") and (Engine.get_meta("plain_threads") as Dictionary).has(OS.get_thread_caller_id()):
		return false   # (a build for the docs: the game's look)
	return bool(Engine.get_meta("morpheas_auto_cage", true)) and bool(load("res://scripts/world/ecurve/ec_edited.gd").cages())   # (only with a reason: an edited asset)


## Builds on thread `tid` give the game's plain look, not the cages (`on`), while it builds (DocWarm's worker).
static func plain_thread(tid: int, on: bool) -> void:
	_plain_lock.lock()
	var d: Dictionary = Engine.get_meta("plain_threads", {}).duplicate()
	if on:
		d[tid] = true
	else:
		d.erase(tid)
	Engine.set_meta("plain_threads", d)
	_plain_lock.unlock()
static var _plain_lock := Mutex.new()


## A look's own ECurve model (its result `d` key "model", made by its family's cage recorder) as the asset's result - the
## asset opens as its cages - or {} (no model, or the plain parts asked for): the caller goes on with its surfaces.
static func model_result(d: Variant, size: float, note := "") -> Dictionary:
	if not cage_wanted() or not d is Dictionary or not (d as Dictionary).get("model") is Dictionary:
		return {}
	if str(((d as Dictionary)["model"] as Dictionary).get("format", "")) != "ecm":
		return {}
	return {"model": d["model"], "size": size, "note": note}


# --- The builds (workers) ----------------------------------------------------------------

static func _ship(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"])
	var k: Dictionary = s.get_script_constant_map()
	var size := str(c["params"].get("size", "small"))
	var big := size == "big" or size in ["shuttle", "trader", "freighter", "hauler"]
	var reach := float(k.get("BIG", 40.0) if big else k.get("SMALL", 13.0))
	if not size in ["small", "big"]:
		reach = CosmosHull.size_of(size, emp) * 11.0   # (a class's true size)
	var v := clampi(int(str(c["params"].get("design", "1"))) - 1, 0, int(k.get("VARIANTS", 2)) - 1)   # (each empire's designs: a picker, not the seed)
	var vals: Dictionary = AssetProps.values(s, c["params"])
	if cage_wanted():   # (opens as the ship's spline cages - ShipKit's recorder: a layer the body, each moving part, the glass)
		var cz: Dictionary = s.call("design", emp, big, v, reach, vals, true)   # (in parts: the cages' own design - MorpheasCage.design)
		if cz.get("ecm") is Dictionary:
			var MCg: GDScript = load("res://scripts/editor/morpheas/morpheas_cage.gd")
			MCg.prepare(cz["ecm"], MCg.title_of(emp, c["params"]))
			cz["ecm"]["cage_made"] = true
			if str(c["params"].get("pose", "flying")) == "landed":
				_pose_layers(cz["ecm"], cz["parts"], {"gear": 1.0, "ramp": 1.0})   # (landed: legs out, the door down as the ramp)
			else:
				_stow(cz["ecm"])
			return {"model": cz["ecm"], "size": reach, "note": "design %d - %.0f m long, %d moving parts" % [v + 1, reach * 2.0, (cz["parts"] as Array).size()]}
	vals["fit_try"] = true   # (the reference: the plain triangle build, exact - what Tab turns into a spline cage; the game's ships are cages)
	var dz: Dictionary = s.call("design", emp, big, v, reach, vals, true)
	var landed := str(c["params"].get("pose", "flying")) == "landed"
	# (in its parts - AssetParts: each part's own arrays, its moving parts posed with it - flying: at rest, landed: on the ground)
	var by := {}
	for id in dz["split"]:
		by[id] = [dz["split"][id]]
	var fr := ShipKit.frames(dz["parts"], {"gear": 1.0, "ramp": 1.0} if landed else {})
	for i in (dz["parts"] as Array).size():
		var p: Dictionary = dz["parts"][i]
		var arr: Array = p["arrays"] if landed else p.get("skin_arrays", [])
		if arr.is_empty() or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		if not by.has(str(p["of"])):
			by[str(p["of"])] = []
		by[str(p["of"])].append(ShipKit.placed(arr, fr[i]))
	var sf: Array = []
	for id in by:
		var list: Array = (by[id] as Array).filter(func(a): return not (a as Array).is_empty() and not (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty())
		if not list.is_empty():
			sf.append({"arrays": ShipKit.joined(list), "material": "hull:" + emp, "name": AssetParts.label_of(k.get("PARTS", []), str(id)), "part": str(id)})
	if not (dz["glass"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		sf.append({"arrays": dz["glass"], "material": "glass", "name": "Glass", "part": "cockpit"})
	var n := (dz["full"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return {"surfaces": sf, "size": reach, "joints": dz["joints"], "note": "design %d - %.0f m long, %d triangles, %d moving parts" % [v + 1, reach * 2.0, n, (dz["parts"] as Array).size()]}


## A ship's spline cages (ship_ec.model: each moving part a layer, its "xf" the part's frame at rest) posed - `state` as
## ShipKit.frames takes it ({"gear": 1, "ramp": 1}: landed). A layer is matched to its part by that rest frame and its
## pivot's point (the cages' layers are only the parts that draw something: not one a part, in order).
static func _pose_layers(ecm: Dictionary, parts: Array, state: Dictionary) -> void:
	var f0: Array = ShipKit.frames(parts, {})
	var f1: Array = ShipKit.frames(parts, state)
	for L: Dictionary in ecm.get("layers", []):
		if not (L.get("pivot") is Dictionary and L.get("xf") is Transform3D):
			continue
		for i in f0.size():
			if (f0[i] as Transform3D).is_equal_approx(L["xf"]) and (L["pivot"] as Dictionary).get("at") == (parts[i] as Dictionary).get("at"):
				L["xf"] = f1[i]
				break


## (in flight) The objects folded away - legs, ramp - no part's: Tab on the hull takes only what's drawn as the hull.
static func _stow(ecm: Dictionary) -> void:
	for L: Dictionary in ecm.get("layers", []):
		for o: Dictionary in L.get("objects", []):
			if str(o.get("id", "")) in ecm.get("stowed", []):
				o["part"] = "stowed"


static func _minoan(s: GDScript, c: Dictionary) -> Dictionary:
	if cage_wanted():   # (its spline cages: a layer the body, each moving part, the glass)
		var cd: Dictionary = s.call("build", AssetProps.values(s, c["params"]))
		if cd.get("ecm") is Dictionary:
			if str(c["params"].get("pose", "flying")) == "landed" and cd.get("parts") is Array:
				_pose_layers(cd["ecm"], cd["parts"], {"gear": 1.0})   # (landed: its legs out)
			else:
				_stow(cd["ecm"])
			return {"model": cd["ecm"], "size": 32.0, "note": "your ship"}
	var d: Dictionary = s.call("build", AssetProps.values(s, c["params"]), true)
	var landed := str(c["params"].get("pose", "flying")) == "landed"
	var sf := design_parts(s, d, "hull:minoa", true, landed)
	if not (d["glass"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		sf.append({"arrays": d["glass"], "material": "glass", "name": "Windows", "part": "cockpit#glass"})
	return {"surfaces": sf, "size": 32.0, "joints": d["joints"]}


## A ship's design `d` built in its parts (ShipKit.finish of a split Design - MinoanShip.build, EmpireHulls.design) as a
## surface a part (AssetParts: "part" its id) in `material`: `moving` - its moving parts with them (the legs' doors, the
## radar; `landed`: the legs out), else its body alone.
static func design_parts(s: Script, d: Dictionary, material: String, moving := true, landed := false) -> Array:
	var by := {}
	for id in d["split"]:
		by[id] = [d["split"][id]]
	if moving:
		var fr := ShipKit.frames(d["parts"], {"gear": 1.0} if landed else {})
		for i in (d["parts"] as Array).size():
			var p: Dictionary = d["parts"][i]
			var arr: Array = p["arrays"] if landed else p.get("skin_arrays", [])
			if arr.is_empty() or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			if not by.has(str(p["of"])):
				by[str(p["of"])] = []
			by[str(p["of"])].append(ShipKit.placed(arr, fr[i]))
	var parts := AssetParts.of(s)
	var sf: Array = []
	for id in by:
		sf.append({"arrays": ShipKit.joined(by[id]), "material": material, "name": AssetParts.label_of(parts, str(id)), "part": str(id)})
	return sf


static func _station(s: GDScript, c: Dictionary) -> Dictionary:
	var n := station_node(s, c)
	var r := {"node": n, "size": float(n.get("reach")) if n.get("reach") != null else 1300.0, "joints": n.get("joints")}
	if cage_wanted():   # (its spline cages: the generator's own recorded model - else its parts converted)
		var tm: Dictionary = MorpheasAdaptersWorld.station_model(n, c)
		if not tm.is_empty():
			return {"model": tm, "size": r["size"], "note": "a station"}
	return r


## A station as Morpheas builds it (its properties' values from `c`'s params; in parts - each a mesh of its own,
## tagged, baked now: the same every time), laid out and finished off the tree, unturned.
static func station_node(s: GDScript, c: Dictionary) -> Node3D:
	var n: Node3D = s.new()
	n.setup({"id": "morpheas-%d" % int(c["seed"]), "name": "Station", "empire": str(c["emp"]), "props": AssetProps.values(s, c["params"]), "split": true})
	n.rotation = Vector3.ZERO
	return n


## A space monster as the game builds it (CosmosMonster.Body), shaped by its properties (PROPS, PARTS) and cut
## into its parts - each entity its own (a fin, a tentacle, an eye: "<kind>#<name>") - with where they meet.
static func _monster(s: GDScript, c: Dictionary) -> Dictionary:
	var kind := str(c["params"].get("kind", "cetus"))
	var info: Dictionary = EnemyTypes.MONSTERS.get(kind, {})
	var vals := AssetProps.values(s, c["params"])
	var L := float(info.get("length", 300.0)) * float(vals.get("beast_length", 1.0))
	var col: Color = info.get("color", Color(0.45, 1.0, 0.55))
	if float(vals.get("accent_hue", 0.0)) != 0.0:
		col = Color.from_hsv(fposmod(col.h + float(vals["accent_hue"]), 1.0), col.s, col.v, col.a)
	var k: Dictionary = s.get_script_constant_map()
	var body: Variant = k["Body"].new()
	body.rng.seed = int(c["seed"])
	body.call("build_parts", kind, L, col, vals)
	var shader: Shader = k.get("SHADER")
	var mat := func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("glow_color", col)
		m.set_shader_parameter("speed", 0.9 if L > 400 else 1.1)
		return m
	var labels := {}
	for pt in k.get("PARTS", []):
		labels[str(pt[0])] = str(pt[1])
	var by: Dictionary = body.call("by_part")   # (its cages made: its meta "ec")
	if MorpheasAdapters.cage_wanted():   # (opens as the kit's spline cages - creature_ec: a layer a part)
		return {"model": body.call("ec_model", kind), "size": L * 0.6, "note": "%s, %d m" % [str(info.get("name", kind)), int(L)]}
	var sf: Array = []
	var boxes := {}
	for id: String in by:
		var vs: PackedVector3Array = by[id][Mesh.ARRAY_VERTEX]
		if vs.is_empty():
			continue
		var kd := id.get_slice("#", 0)
		sf.append({"arrays": by[id], "material": mat, "format": Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT,
			"name": str(labels.get(kd, kd)) + ("" if not id.contains("#") else " " + id.get_slice("#", 1)), "part": id})
		var bx := AABB(vs[0], Vector3.ZERO)
		for v in vs:
			bx = bx.expand(v)
		boxes[id] = [bx, vs]
	# (an entity the kind didn't place: on the body, where it comes nearest its middle)
	var joints: Array = (body.get("joints") as Array).duplicate(true)
	var placed := {}
	for j: Array in joints:
		placed[str(j[1])] = true
	if boxes.has("body"):
		var mid: Vector3 = (boxes["body"][0] as AABB).get_center()
		for id: String in boxes:
			if id == "body" or placed.has(id):
				continue
			var near: Vector3 = boxes[id][1][0]
			for v: Vector3 in boxes[id][1]:
				if v.distance_squared_to(mid) < near.distance_squared_to(mid):
					near = v
			var out: Vector3 = (boxes[id][0] as AABB).get_center() - near
			joints.append(["body", id, near, out if out.length() > 0.001 else Vector3.UP, Vector3.UP if absf(out.normalized().y) < 0.9 else Vector3.FORWARD])
	return {"surfaces": sf, "joints": joints, "size": L * 0.6, "note": "%s, %d m" % [str(info.get("name", kind)), int(L)]}


## CosmosTown._make's steps (its pieces as one mesh: no levels of detail, no chunks).
static func _town(s: GDScript, c: Dictionary) -> Dictionary:
	var kind := str(c["params"].get("kind", "village"))
	var emp := str(c["emp"])
	var k: Dictionary = s.get_script_constant_map()
	var looks: Dictionary = k["LOOKS"]
	var b: Variant = k["Builder"].new()
	b.rng.seed = int(c["seed"])
	b.taper = float((looks.get(emp, looks[""]) as Array)[12])
	b.emp = emp
	b.props = AssetProps.values(s, c["params"])
	b.split = true
	b.places_plan(kind, int(c["seed"]))   # (its squares', parks' and canals' lots and channels - TownPlaces)
	var lay: Dictionary = s.call("layout", kind)
	var half: float = lay["half"]
	b.use("ground")   # (the palace and a city's logistics house too: the town's own, standing on it)
	if kind == "city":
		b.begin_as("houses#palace", Vector3.ZERO)   # (its palace: a building as the houses are)
		b.palace(Vector3.ZERO)
	b.begin("shrine", lay["shrine"])
	b.shrine(lay["shrine"])
	b.begin("storehouse", lay["store"])
	b.storehouse(lay["store"])
	b.use("ground")
	if lay.has("logistics"):
		b.begin_as("storehouse#logistics", lay["logistics"])   # (a city's logistics house: a warehouse as the storehouse is)
		b.logistics(lay["logistics"])
		b.use("ground")
	b.streets(kind)
	b.blocks(kind)
	b.use("ground")
	b.places(kind)
	b.use("ground")
	var port: Vector3 = lay["port"]
	var sq := half * float(b.pv("square_size", 1.0))
	var sy := 0.04 + float(b.pv("square_raise", 0.0))
	for q: Rect2 in TownPlaces.cut(Rect2(-sq, -sq, sq * 2.0, sq * 2.0), b.holes):   # (round its canals)
		b.box(Vector3(q.position.x, -0.6 * float(b.pv("square_depth", 1.0)), q.position.y), Vector3(q.end.x, sy, q.end.y), b.paint("square_paint", int(k["PALE"])), false)
	var ps := 34.0 * float(b.pv("port_size", 1.0))
	b.sub("ground", "field", port)   # (the landing field's paving: a part of its own)
	var py := 0.05 + float(b.pv("port_raise", 0.0))
	b.box(port - Vector3(ps, 0.6 * float(b.pv("port_depth", 1.0)), ps), port + Vector3(ps, py, ps), b.paint("port_paint", int(k["STONE"])), false)
	var keep: int = b.rng.state   # (kerbs: the dice kept for the lamps after them)
	for e: Array in [[Vector3.ZERO, sq, sy, float(b.pv("square_kerb", 0.0))], [port, ps, py, float(b.pv("port_kerb", 0.0))]]:
		b.use("ground" if e[0] == Vector3.ZERO else "ground#field")
		if e[3] > 0.0:
			var o: Vector3 = e[0]
			var r: float = e[1]
			for q in [[Vector3(-r, 0, -r), Vector3(r, 0, -r + 0.3)], [Vector3(-r, 0, r - 0.3), Vector3(r, 0, r)], [Vector3(-r, 0, -r), Vector3(-r + 0.3, 0, r)], [Vector3(r - 0.3, 0, -r), Vector3(r, 0, r)]]:
				b.box(o + q[0] + Vector3(0, e[2], 0), o + q[1] + Vector3(0, e[2] + e[3], 0), int(k["STONE"]), false)
	b.rng.state = keep
	TownLamps.place(b, kind, emp)
	var sf: Array = []
	var by: Dictionary = b.parts()
	var feet := {}   # (each lamp's foot: joined to the ground there)
	for id: String in by:
		sf.append({"arrays": by[id], "material": func(): return s.call("material", emp), "name": id, "part": id})
		var vs: PackedVector3Array = by[id][Mesh.ARRAY_VERTEX]
		if vs.size() > 0:
			var bb := AABB(vs[0], Vector3.ZERO)
			for v in vs:
				bb = bb.expand(v)
			feet[id] = Vector3(bb.get_center().x, bb.position.y, bb.get_center().z)
	var up := {}   # (a piece with no faces - a crown the dice left off - dropped: what's on it joined to its parent)
	for j: Array in b.joints:
		up[str(j[1])] = j[0]
	var joints: Array = []
	for j: Array in b.joints:
		if not by.has(str(j[1])):
			continue
		var pa := str(j[0])
		while pa != "ground" and not by.has(pa) and up.has(pa):
			pa = str(up[pa])
		joints.append([pa, j[1], j[2], j[3], j[4]])
	var joined := {}
	for j: Array in joints:
		joined[str(j[1])] = true
	for id: String in by:
		if id != "ground" and not joined.has(id) and feet.has(id):
			joints.append(["ground", id, feet[id], Vector3.UP, Vector3(1, 0, 0)])
	if cage_wanted():   # (opens as the town's spline cages - town_ec: a layer a part, the building shader's slots)
		var tm := _town_cages(sf, emp)
		if not tm.is_empty():
			return {"model": tm, "size": half + 90.0}
	return {"surfaces": sf, "joints": joints, "size": half + 90.0}


## A town's parts' arrays (surfaces `sf`) as one ECM of cages (TownEC.cages: rings of the fewest points, level-0 flat
## quads; a layer a part), or {} when nothing converts.
static func _town_cages(sf: Array, _emp: String) -> Dictionary:
	var TE: GDScript = load("res://scripts/world/life/town_ec.gd")
	var objs: Array = []
	for f: Dictionary in sf:
		var pid := str(f.get("part", ""))
		var arr: Variant = f.get("arrays")
		if not arr is Array or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		var lid := "part:" + pid if pid != "ground" else "body"
		var r: Dictionary = TE.cages(arr, [], {"name": pid.validate_node_name(), "threads": false, "game": true,
			"layer_of": func(_p: String) -> String: return lid, "object_of": func(_p: String) -> String: return pid.replace("#", "_")})
		objs.append_array(r["objects"])
	return TE.call("model", objs, "town") if not objs.is_empty() else {}


## A ground of its own for the bridges: a river `river` m wide between banks `banks` m high
## (the road runs along x round the planet's top; the water at 0).
class StubShape extends PlanetShape:
	var river := 80.0
	var banks := 4.0

	func height(d: Vector3, _cliff := true) -> float:
		var x := absf(atan2(d.x, d.y) * radius)
		return lerpf(-3.0, banks, smoothstep(river * 0.5 - 6.0, river * 0.5 + 14.0, x))

	func water_level(_d: Vector3) -> float:
		return 0.0


static func _bridge(s: GDScript, c: Dictionary) -> Dictionary:
	var sh := StubShape.new()
	sh.radius = 3000.0
	sh.sea = 1
	sh.river = float(c["params"].get("river", 80.0))
	sh.banks = float(c["params"].get("banks", 4.0))
	var reach := sh.river * 0.5 + 140.0
	var pts := PackedVector3Array()
	var cum := PackedFloat32Array()
	var n := int(reach * 2.0 / 1.5)
	for i in n:
		var a := (i * 1.5 - reach) / sh.radius
		pts.append(Vector3(sin(a), cos(a), 0.0))
		cum.append(i * 1.5)
	var road := {"pts": pts, "cum": cum, "width": 4.4, "a": 0, "b": 1, "drawn": Vector2i(0, n - 1)}
	road["bridges"] = s.call("of_road", sh, road, str(c["emp"]), AssetProps.values(s, c["params"]))
	if (road["bridges"] as Array).is_empty():
		return {"error": "no bridge: the road never crosses water this deep"}
	var made: Array = s.call("piece", sh, road, 0, n - 1, Vector3(0, sh.radius, 0), [false], true)
	if made.is_empty():
		return {"error": "the bridge's piece came out empty"}
	var emp := str(c["emp"])
	var sf: Array = []   # (each part its own: the deck, each side's railings, each horns, cutwater, lamp and flame - AssetParts)
	var by: Dictionary = made[5]["parts"]
	for id: String in by:
		var e := {"arrays": by[id], "material": func(): return CosmosTown.material(emp), "name": id.capitalize() if id != "" else "Bridge"}
		if id != "":
			e["part"] = id
		sf.append(e)
	return {"surfaces": sf, "joints": made[5]["joints"], "size": reach * 0.7,
		"note": "%d bridge(s) over a %d m river" % [(road["bridges"] as Array).size(), int(sh.river)]}


## A planet's look for the plants (their colours lean to its land's).
const FLORA_LOOK := {"land_mid": Color(0.36, 0.42, 0.24)}


static func _flora(s: GDScript, c: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	Engine.set_meta("nature_ec_cages", true)   # (the alien plants' builders record their cages only so)
	Engine.set_meta("plant_rig", true)   # (and keep the recorder: plant_rig.gd makes the parts and the skeleton of it)
	var sp: Dictionary = s.call("_species", str(c["params"].get("design", "olive")), rng, FLORA_LOOK, str(c["params"].get("world", "ocean")), AssetProps.values(s, c["params"]))
	Engine.set_meta("nature_ec_cages", false)
	Engine.set_meta("plant_rig", false)
	if cage_wanted() and (sp.has("rec0") or sp.has("rec1") or sp.has("rec2")):
		var pr: Dictionary = (load("res://scripts/world/life/plant_rig.gd") as GDScript).call("from_species", sp, str(sp.get("design", c["params"].get("design", "olive"))))
		if not pr.is_empty():
			return {"model": pr["ecm"], "size": maxf(float(pr["h"]), 0.5) * 1.2,
				"note": "%s (%s): %d ECurve objects by part in layers (trunk, branches with their twigs, leaves), %d bones - the Animation editor's \"plant_%s\" has its wind clip" % [str(sp.get("design", "")), str(sp.get("kind", "")), int(pr["objects"]), (pr["bones"] as Array).size(), str(sp.get("design", ""))]}
	var ck := ""   # (its recorded cage - the near mesh's, else the crown's: layers wood / leaves / cards / grass, an object a loft or a kind)
	for k in ["cage1", "cage0", "cage2"]:
		if sp.has(k):
			ck = k
			break
	if ck != "" and cage_wanted():
		var h := maxf(float(sp.get("h", 3.0)), 0.5)
		return {"model": MorpheasAdaptersWorld._nature_model(sp[ck], MorpheasAdaptersWorld._flora_layer), "size": h * 1.2,
			"note": "%s (%s): %d cage objects" % [str(sp.get("design", "")), str(sp.get("kind", "")), _model_objects(sp[ck])]}
	return _plant(sp, false)


static func _farm_plant(_s: GDScript, c: Dictionary) -> Dictionary:
	var d: Dictionary = (load("res://scripts/world/life/farm_rig.gd") as GDScript).call("build", str(c["params"].get("kind", "olive")))
	if d.is_empty():
		return {"error": "no such farm plant"}
	return {"model": d["ecm"], "size": maxf(float(d["h"]), 0.5) * 1.3,
		"note": "farm %s: %d ECurve objects by part, %d bones - the Animation editor's \"farm_%s\" has its wind clip" % [str(d["kind"]), int(d["objects"]), (d["bones"] as Array).size(), str(d["kind"])]}


static func _model_objects(m: Dictionary) -> int:
	var n := 0
	for L: Dictionary in m.get("layers", []):
		n += (L["objects"] as Array).size()
	return n


static func _flora_lods(s: GDScript, c: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var sp: Dictionary = CosmosFlora._species(str(c["params"].get("design", "oak")), rng, FLORA_LOOK, "ocean", {"_track": true})   # (its entities kept: the parts)
	if not sp.has("lods"):
		return {"error": "%s has no chain of levels (grasses and flowers fade out instead)" % str(sp.get("design", ""))}
	s.call("chain", sp, AssetProps.values(s, c["params"]))   # (again, by the code as edited - with its properties)
	var more: Array = []
	var first: Dictionary = {}
	for k in 3:   # (each level its layers: "L0 wood"...)
		if sp.has("cage%d" % k):
			if first.is_empty():
				first = sp["cage%d" % k]
			else:
				more.append([sp["cage%d" % k], "L%d." % k])
	if not first.is_empty() and cage_wanted():
		var f0 := 0
		for k in 3:
			if sp.has("cage%d" % k):
				f0 = k
				break
		var lk := func(o: Dictionary, pre: String) -> String:
			return "L%s %s" % [pre.trim_prefix("L").get_slice(".", 0) if pre != "" else str(f0), MorpheasAdaptersWorld._flora_layer(o)]
		var h := maxf(float(sp.get("h", 3.0)), 0.5)
		var mm: Dictionary = MorpheasAdaptersWorld._nature_model(first, lk, 1.0, "L%d." % f0, more)
		return {"model": mm, "size": h * 1.2, "note": "%s: %d levels as layers, %d objects" % [str(sp.get("design", "")), more.size() + 1, _model_objects(mm)]}
	return _plant(sp, true)


## A plant drawn as the planet draws it: its chain's levels (each vertex knows the levels it draws at - its
## colour's alpha: the shader picks them by distance) as a one-plant MultiMesh (its size and reach in the custom
## data), or its one mesh - in its parts (AssetParts): each of CosmosFlora's entities its own (a stem, a limb, a
## clump of leaves: "trunk", "branches#3", "foliage#12" - `lods`, the chain's entry: "wood#trunk", "wood#3"...),
## joined where they grow from; a plant without them, its stems and its leaves.
static func _plant(sp: Dictionary, lods := false) -> Dictionary:
	var h := maxf(float(sp.get("h", 3.0)), 0.5)
	var ents: Array = sp.get("ents", [])
	var count := {}
	for e: Dictionary in ents:
		count[e["kind"]] = int(count.get(e["kind"], 0)) + 1
	var ids: Array = []   # (each entity's part id)
	var seen := {}
	for e: Dictionary in ents:
		var kd := str(e["kind"])
		seen[kd] = int(seen.get(kd, 0)) + 1
		var n := int(seen[kd])
		if lods:
			ids.append(("wood#trunk" + (str(n) if int(count[kd]) > 1 else "")) if kd == "trunk" else ("wood#%d" % n) if kd == "branches" else "foliage#%d" % n)
		else:
			ids.append(kd if int(count[kd]) == 1 else "%s#%d" % [kd, n])
	var wood := "wood" if lods else "trunk"
	var order: Array = ids.duplicate()
	order.append_array([wood, "foliage"])   # (the plants without entities: wood and leaves)
	var by := {}   # part id -> [arrays...]
	var levels: Array = []
	if sp.has("lods"):
		for e: Array in sp["lods"]:
			levels.append([e[0], e[3] if e.size() > 3 else PackedInt32Array()])
	else:
		var pt: Array = sp.get("parts1", [])
		levels.append([sp["arrays"], pt[2] if pt.size() > 2 else PackedInt32Array()])
	for lv: Array in levels:
		var arr: Array = lv[0]
		var en: PackedInt32Array = lv[1]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var u2: Variant = arr[Mesh.ARRAY_TEX_UV2]
		var own := PackedInt32Array()
		own.resize(vs.size())
		for i in vs.size():
			if en.size() == vs.size() and en[i] >= 0 and en[i] < ids.size():
				own[i] = en[i]
			else:
				own[i] = ids.size() + (1 if u2 is PackedVector2Array and (u2 as PackedVector2Array)[i].x > 0.5 else 0)
		var cut := split_by_vertex(arr, own, order.size())
		for k in order.size():
			if not (cut[k] as Array).is_empty():
				if not by.has(order[k]):
					by[order[k]] = []
				by[order[k]].append(cut[k])
	var sf: Array = []
	var leafy := sp.has("lods")
	for id: String in order:
		if not by.has(id):
			continue
		var arr: Array = _joined_indexed(by[id])
		sf.append({"arrays": arr, "material": "flora:leaf" if leafy else "flora:plain", "format": FloraLods.FMT if leafy and arr[Mesh.ARRAY_CUSTOM0] != null else 0,
			"custom": Color(h, 100000.0, 0.0, 0.0), "name": AssetParts.label_of(_plant_parts(lods), id), "part": id})
	var joints: Array = []
	for i in ents.size():
		var e: Dictionary = ents[i]
		var pi := int(e["parent"])
		if pi < 0 or pi >= ids.size():
			continue
		var dir: Vector3 = (e["dir"] as Vector3).normalized()
		joints.append([ids[pi], ids[i], e["at"], dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.BACK])
	if ents.is_empty() and by.has(wood) and by.has("foliage"):   # (its leaves on its stems: at their foot, upwards)
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for a: Array in by["foliage"]:
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				lo = lo.min(v)
				hi = hi.max(v)
		joints.append([wood, "foliage", Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5), Vector3.UP, Vector3.BACK])
	var n_lv := (sp["lods"] as Array).size() if sp.has("lods") else 1
	return {"surfaces": sf, "size": h * 1.2, "joints": joints,
		"note": "%s (%s) - %d levels, %d parts" % [str(sp.get("design", "")), str(sp.get("kind", "")), n_lv, sf.size()]}


## The PARTS the plant's parts are named from (CosmosFlora's; the chain's entry: FloraLods's).
static func _plant_parts(lods: bool) -> Array:
	return FloraLods.PARTS if lods else CosmosFlora.PARTS


## Indexed triangle arrays joined into one (each array the first one has, re-indexed).
static func _joined_indexed(list: Array) -> Array:
	if list.size() == 1:
		return list[0]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var first: Array = list[0]
	var idx := PackedInt32Array()
	var base := 0
	for a: Array in list:
		var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for k in Mesh.ARRAY_MAX:
			if k == Mesh.ARRAY_INDEX or first[k] == null or a[k] == null:
				continue
			if out[k] == null:
				out[k] = (a[k] as Variant).duplicate()
			else:
				var o: Variant = out[k]
				o.append_array(a[k])
				out[k] = o
		if a[Mesh.ARRAY_INDEX] is PackedInt32Array:
			for i: int in a[Mesh.ARRAY_INDEX]:
				idx.append(base + i)
		else:
			for i in n:
				idx.append(base + i)
		base += n
	out[Mesh.ARRAY_INDEX] = idx
	return out


static func _fauna(s: GDScript, c: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var id := str(c["params"].get("species", "goat"))
	var k: Dictionary = s.call("shaped", id, rng, AssetProps.values(s, c["params"]))   # (its properties and its parts' - the kit's)
	if MorpheasAdapters.cage_wanted() and str(k.get("model", "")) == "triceratops":   # (its look's ECurve objects, each point on its bones)
		var ds: GDScript = load(CosmosCreature.RIGGED[str(k["model"])])
		var dm: Dictionary = (load("res://scripts/world/life/dino_kit.gd") as GDScript).bound_model(load(str(ds.LOOK)), ds.BONES, ds.bones_of)
		var der := MorpheasAdaptersWorld._ecm_result(dm, 12.0, str(k.get("name", id)))
		if not der.is_empty():
			return der
	elif MorpheasAdapters.cage_wanted() and str(k.get("model", "")) == "trex":   # (its one skin, coarser: ECurve objects of it, each point on its bones - what the Animation editor moves)
		var tm := _trex_cages(str(k.get("name", id)))
		if not tm.is_empty():
			return tm
	elif MorpheasAdapters.cage_wanted() and str(k.get("model", "")) != "":   # (a species with a model of its own: that model's cages)
		var ms: GDScript = load("res://scripts/world/life/cosmos_%s.gd" % str(k["model"]))
		var bc := {"seed": c["seed"], "emp": "", "params": {"c1": k.get("c1", CosmosFauna.SPECIES[id][8]), "c2": k.get("c2", CosmosFauna.SPECIES[id][9])}}
		var br := _beast(ms, bc, id)
		if br.get("model") is Dictionary:
			if br.get("node") is Node:
				(br["node"] as Node).free()
			br["note"] = str(k.get("name", id))
			return br
	var cr := CosmosCreature.new()
	cr.setup(k, null, int(c["seed"]))
	if MorpheasAdapters.cage_wanted():
		for n: Node in [cr] + cr.find_children("*", "Node", true, false):
			if n.has_meta("ec_model"):
				var er := MorpheasAdaptersWorld._ecm_result(n.get_meta("ec_model"), maxf(2.0, float(k.get("size", 1.0)) * 2.0), str(k.get("name", id)))
				if not er.is_empty():
					cr.free()
					return er
	var joints: Array = []
	for n: Node in cr.find_children("*", "Node3D", true, false):
		if n.has_meta("asset_joints"):
			joints = n.get_meta("asset_joints")
	var run := float(k.get("run", 2.0))
	var anim := {"kind": "creature", "node": cr, "inputs": [["speed", 0.0, 0.0, snappedf(run * 1.5, 0.1)], ["idle", true], ["alarm", false]],
		"tips": {"speed": "Its speed (m/s): it walks %.1f, runs %.1f." % [float(k.get("walk", 1.0)), run], "idle": "Standing about (a rigged one does its acts).", "alarm": "Upset: fleeing or hunting."}}
	return {"node": cr, "joints": joints, "size": maxf(2.0, float(k.get("size", 1.0)) * float(k.get("scale", 1.0)) * 2.5), "note": str(k.get("name", id)), "anim": anim}


## The tyrannosaur's skin at a coarse level of detail as ECurve objects bound to its bones.
static func _trex_cages(label: String) -> Dictionary:
	var ts: GDScript = load("res://scripts/world/life/cosmos_trex.gd")
	var mesh: ArrayMesh = ts.mesh()
	var arr := mesh.surface_get_arrays(0)
	var raw := RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var wide: bool = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 65535
	for l: Dictionary in raw.get("lods", []):
		var b: PackedByteArray = l["index_data"]
		var li := PackedInt32Array()
		for i in b.size() / (4 if wide else 2):
			li.append(b.decode_u32(i * 4) if wide else b.decode_u16(i * 2))
		if li.size() >= 3000 and li.size() < idx.size():
			idx = li
	# (only the points it uses)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var at := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var ix := PackedInt32Array()
	var per: int = (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() / (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for i in idx:
		if not at.has(i):
			at[i] = v.size()
			v.append(arr[Mesh.ARRAY_VERTEX][i])
			n.append(arr[Mesh.ARRAY_NORMAL][i])
			var sum := 0.0
			for q in 4:
				sum += arr[Mesh.ARRAY_WEIGHTS][i * per + q]
			for q in 4:
				bo.append(arr[Mesh.ARRAY_BONES][i * per + q])
				we.append(arr[Mesh.ARRAY_WEIGHTS][i * per + q] / maxf(sum, 0.001))
		ix.append(at[i])
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_BONES] = bo
	out[Mesh.ARRAY_WEIGHTS] = we
	out[Mesh.ARRAY_INDEX] = ix
	var CEC: GDScript = load("res://scripts/world/life/creature_ec.gd")
	var r: Dictionary = CEC.to_cages(out, {"bones": CEC.bone_names(ts.BONES), "mat": "creature.trex_hide", "name": "trex"})
	if (r["objects"] as Array).is_empty():
		return {}
	return MorpheasAdaptersWorld._ecm_result(CEC.model("trex", r["objects"]), 12.0, label)


## An animal with a model of its own (CosmosMammoth, CosmosFox, CosmosDragonfly, CosmosAeromanta):
## its colours, the species' as the default.
static func _beast_params(species: String) -> Array:
	var sp: Array = CosmosFauna.SPECIES[species]
	return [["c1", sp[8]], ["c2", sp[9]]]


## Its mesh as the edited script makes it (its own mesh(): a copy's statics, made fresh each
## compile), each surface with its material (material(c1, c2), or the dragonfly's materials()) - or,
## with build_parts(values), in its parts (AssetParts) shaped by its properties (AssetProps), the
## surfaces still skinned to the same skeleton.
## In motion: a model on a skeleton of its own (BONES, skeleton(), skin(), rig() - the mammoth,
## the fox) comes skinned to it with its Rig, warmed up here on the worker to the preview's time
## and inputs (an edit of Rig.step comes back moving where it was; a breakpoint in it stops here,
## as the build's other code does - the preview's frames, on the main thread, never stop). The
## dragonfly and the aeromanta move in their shaders: the preview drives their uniforms (MorpheasAnim).
static func _beast(s: GDScript, c: Dictionary, species: String) -> Dictionary:
	var c1: Color = c["params"].get("c1", CosmosFauna.SPECIES[species][8])
	var c2: Color = c["params"].get("c2", CosmosFauna.SPECIES[species][9])
	var keep := 0   # (the custom channels' formats, and 8 weights: what add_surface_from_arrays needs again)
	for k in 4:
		keep |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + k * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	keep |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var names := ["Body", "Wings"]
	var sf: Array = []
	var out := {}
	if _has_fn(s, "build_parts"):
		# In its parts (AssetParts), with its properties (AssetProps): each part's own arrays of the one mesh, made
		# as the game's mesh stores them (each through an ArrayMesh: its colours as the game's).
		var vals := AssetProps.values(s, c["params"])
		var bp: Dictionary = s.call("build_parts", vals)
		var labels := {}
		for pt in AssetParts.of(s):
			labels[str(pt[0])] = str(pt[1])
		var box := AABB()
		for e: Array in bp["surfaces"]:
			if (e[1][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[1], [], {}, int(bp.get("format", 0)))
			var idx := int(e[2])
			var mat := func() -> Material:
				if _has_fn(s, "materials"):
					return (s.call("materials", c1, c2, vals) as Array)[idx]
				return s.call("material", c1, c2, vals)
			var id := str(e[0])
			var kind := id.get_slice("#", 0)
			var nm := str(labels.get(kind, kind.capitalize())) + ("" if kind == id else " " + id.get_slice("#", 1))
			sf.append({"arrays": am.surface_get_arrays(0), "material": mat, "format": am.surface_get_format(0) & keep, "name": nm, "part": id})
			box = am.get_aabb() if box.size == Vector3.ZERO else box.merge(am.get_aabb())
		out = {"surfaces": sf, "size": maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.5)) * 1.2, "note": "%d parts" % sf.size(), "joints": bp.get("joints", [])}
		# Its cages (the kit's recorder, bones and weights in each object): the model - the rig and the shader's motion aren't in it.
		var er := MorpheasAdaptersWorld._ecm_result(bp.get("ecm"), float(out["size"]), "%s - %d cage objects" % [species, sf.size()])
		if not er.is_empty():
			return er
	else:
		var m: ArrayMesh = s.call("mesh")
		for i in m.get_surface_count():
			var arrays := m.surface_get_arrays(i)
			var idx := i
			var mat := func() -> Material:
				if _has_fn(s, "materials"):
					return (s.call("materials", c1, c2) as Array)[idx]
				return s.call("material", c1, c2)
			sf.append({"arrays": arrays, "material": mat, "format": m.surface_get_format(i) & keep, "name": names[i] if i < names.size() else "Surface %d" % i})
		var box := m.custom_aabb if m.custom_aabb.size != Vector3.ZERO else m.get_aabb()
		out = {"surfaces": sf, "size": maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.5)), "note": "%d surface(s)" % sf.size()}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var sp := CosmosFauna.species(species, rng)
	var size := snappedf(float(sp.get("size", 1.0)) * float(sp.get("scale", 1.0)), 0.01)
	var run := float(sp.get("run", 2.0))
	var was: Dictionary = c.get("anim", {})
	var inp: Dictionary = was.get("inputs", {})
	if s.get_script_constant_map().has("BONES") and _has_fn(s, "skeleton") and _has_fn(s, "rig") and _has_fn(s, "skin"):
		var sk: Skeleton3D = s.call("skeleton")
		sk.name = "Skeleton3D"
		var lift := Node3D.new()   # (raised by the rig's leap - the fox's pounce)
		lift.name = "Rig"
		lift.add_child(sk)
		var rig: Object = s.call("rig", sk, int(c["seed"]))
		var acts: Array = {"mykelephas": ["stand", "graze", "look", "fan", "rest", "dust"], "fox": ["stand", "look", "sniff", "sit", "pounce"]}.get(species, [])
		var rig_consts: Dictionary = (rig.get_script() as Script).get_script_constant_map()
		if acts.is_empty() and rig_consts.get("ACTS") is Array:
			acts = rig_consts["ACTS"]   # (a dinosaur's: its Rig's own list)
		var moves: Array = [["call_out", "Trumpet"]] if rig.has_method("call_out") else []
		if s.get_script_constant_map().get("MOVES") is Array:   # (its moves, a button each: the tyrannosaur's roar, bites, stomp, tail whip)
			moves = []
			for mv: Array in s.get_script_constant_map()["MOVES"]:
				moves.append([str(mv[0]), str(mv[1])])
		var defs: Array = [["speed", 0.0, 0.0, snappedf(run * 1.5, 0.1)], ["size", size, 0.05, 40.0], ["idle", true], ["alarm", false]]
		if "act" in rig and not acts.is_empty():
			defs.append(["act", "(any)", ["(any)"] + acts])
		# The rig warmed up to the preview's time (a debug build: one step - a breakpoint in it stops once).
		var n := 1 if MorpheasDebug.active else clampi(int(minf(float(was.get("t", 0.0)), 3.0) * 30.0), 1, 90)
		for i in n:
			rig.call("step", 1.0 / 30.0, float(inp.get("speed", 0.0)), maxf(float(inp.get("size", size)), 0.01), bool(inp.get("idle", true)), bool(inp.get("alarm", false)))
		for e: Dictionary in sf:
			e["skinned"] = true
		out["node"] = lift
		out["note"] = "%d bones" % sk.get_bone_count()
		out["anim"] = {"kind": "rig", "rig": rig, "skeleton": sk, "skin": s.call("skin"), "lift": lift, "inputs": defs, "bones_const": true,
			"actions": moves,
			"tips": {"speed": "Its speed (m/s) - Rig.step's v: it walks %.1f, runs %.1f." % [float(sp.get("walk", 1.0)), run],
				"size": "Metres a unit of its model (Rig.step's size: the gait's scale) - the species' own by default.",
				"idle": "Standing about: it does its acts.", "alarm": "Upset (Rig.step's alarm): fleeing or charging.",
				"act": "The act it does standing about - its own choosing, or one held."}}
	elif species == "dragonfly":
		out["anim"] = {"kind": "shader", "species": species, "inputs": [["beat", 13.0, 0.0, 30.0], ["flap", 1.0, 0.0, 1.0], ["bend", 0.25, 0.0, 1.0]],
			"tips": {"beat": "The wings' beats a second (dragonfly_wing.gdshader's phase).", "flap": "How far they beat: 1 flying, 0.15 resting.",
				"bend": "The abdomen's flex (dragonfly.gdshader's flex, sway)."}}
	elif species == "aeromanta":
		out["anim"] = {"kind": "shader", "species": species, "inputs": [["wave", 0.75, 0.0, 1.0], ["bend", 0.0, -0.5, 0.5]],
			"tips": {"wave": "How deep the waves along its wings: 1 stroking hard, 0.12 gliding.", "bend": "Its tail and body bent into a turn."}}
	return out


static func _has_fn(s: GDScript, f: String) -> bool:
	return s.get_script_method_list().any(func(d): return d["name"] == f)


## The characters (Stage3D.Characters): who each is, for its entry.
const CHARACTER_LABELS := {"player": "The automaton", "pirate": "Pirate", "kilon": "Kilon Alios", "minoan": "Minoan android",
	"guard": "Palace guard", "athenian": "Athenian android", "spartan": "Spartan android", "mycenaean": "Mycenaean android",
	"ionian": "Ionian android", "cycladic": "Cycladic android", "skeleton": "Skeleton", "demon": "Demon", "minotaur": "The Minotaur"}
const CHARACTER_BUILD := "res://scripts/world/models/android/build.gd"


## A Generated entry for every character: its source its skin (scripts/world/models/android/skins/<skin>.gd - made
## of the kit's parts on the androids' skeleton, its moves from moves.gd), built as the game builds it.
static func _character_entries() -> Array:
	var out: Array = []
	var B = load(CHARACTER_BUILD)
	for id: String in Stage3D.characters():
		out.append({"id": "char_" + id, "label": str(CHARACTER_LABELS.get(id, id.capitalize())), "category": "Characters",
			"source": "res://scripts/world/models/android/skins/%s.gd" % B.skin_name(id),
			"about": "A character made by the game's code: this skin's parts (the kit - scripts/world/models/android/kit.gd) on the androids' skeleton (bones.gd), its clips from moves.gd solved by rig.gd (build.gd puts it together), drawn as the game draws it (CosmosModels.apply: merged, physically based). Change its code and it's made anew - and the game's characters with it once saved.",
			"empires": [], "params": [], "build": _character.bind(id)})
	return out


## Is `s` character `id`'s skin as its file has it (not one being edited)?
static func _skin_saved(s: GDScript, id: String) -> bool:
	var src := FileAccess.get_file_as_string("res://scripts/world/models/android/skins/%s.gd" % load(CHARACTER_BUILD).skin_name(id))
	return src != "" and s.source_code in [src, MorpheasCompile.trial_source(src, true), MorpheasCompile.trial_source(src, false)]


## Characters in their parts as Morpheas shows them, made once from the code as it's saved and kept on disk (4 s made, a
## tenth of one read): by the code's own signature (characters.gd) - whatever makes them changed, made anew.
const SPLITS := "user://cache/characters_split/"

static func _split_file(id: String) -> String:
	return SPLITS + str(load("res://scripts/world/models/android/characters.gd").signature()) + "/" + id


static func _split_kept(s: GDScript, id: String) -> Dictionary:
	var at := _split_file(id)
	if not FileAccess.file_exists(at + ".var") or not FileAccess.file_exists(at + ".scn") or not _skin_saved(s, id):
		return {}
	var f := FileAccess.open_compressed(at + ".var", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var d: Variant = f.get_var() if f != null else null
	var ps: Variant = ResourceLoader.load(at + ".scn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) if d is Dictionary else null
	return {"scene": ps, "info": d["info"], "ecm": d["ecm"]} if ps is PackedScene else {}


static func _keep_split(s: GDScript, id: String, made: Dictionary) -> void:
	if made.is_empty() or made.get("scene") == null or not _skin_saved(s, id):
		return
	var at := _split_file(id)
	for d in DirAccess.get_directories_at(SPLITS) if DirAccess.dir_exists_absolute(SPLITS) else PackedStringArray():   # (what older code made: let go)
		if d != at.get_base_dir().get_file():
			for f in DirAccess.get_files_at(SPLITS + d):
				DirAccess.remove_absolute(SPLITS + d + "/" + f)
			DirAccess.remove_absolute(SPLITS + d)
	DirAccess.make_dir_recursive_absolute(at.get_base_dir())
	if ResourceSaver.save(made["scene"], at + ".tmp.scn", ResourceSaver.FLAG_COMPRESS) != OK:
		return
	var f := FileAccess.open_compressed(at + ".tmp.var", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_var({"info": made.get("info", {}), "ecm": made.get("ecm", {})})
	f.close()
	DirAccess.rename_absolute(at + ".tmp.scn", at + ".scn")
	DirAccess.rename_absolute(at + ".tmp.var", at + ".var")


## Character `id`'s clips as the game has them, when its skin's code (`s`) is the saved file's: what the game made from that
## same code is right ({} - edited, or not made yet: solved from the code).
static func _baked_clips(s: GDScript, id: String) -> Dictionary:
	if not _skin_saved(s, id):
		return {}
	var C: GDScript = load("res://scripts/world/models/android/characters.gd")
	if not C.ready(id) and C.cached(id) == "":
		return {}
	var ps: PackedScene = C.scene(id)
	var facts: Dictionary = C.info(id)
	if ps == null or (facts.get("clips", {}) as Dictionary).is_empty():
		return {}
	var n := ps.instantiate()
	var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
	var anims := {}
	if ap:
		for a in ap.get_animation_list():
			anims[str(a)] = (ap.get_animation(a) as Animation).duplicate()   # (the preview sets its loops: not the game's own)
	n.free()
	return {"anims": anims, "facts": facts["clips"]} if not anims.is_empty() else {}


## A character made from its skin's code as edited (`s`) in its parts (since 2026-12-22, the user: many objects, each made
## ECurves only when it's edited - the game merges them into one, for speed): each drawn as the game draws it, on the one skeleton, with its clips
## (the preview plays them: MorpheasAnim - their loops set as the game sets them, Stage3D). Its body alone: its
## weapons and carried pieces are entries of their own (Weapons), put on in the game.
static func _character(s: GDScript, c: Dictionary, id: String) -> Dictionary:
	var made := _split_kept(s, id)
	if made.is_empty():
		made = load(CHARACTER_BUILD).build(id, s, null, true, _baked_clips(s, id))
		_keep_split(s, id, made)
	if made.is_empty() or made.get("scene") == null:
		return {"error": "%s couldn't be made from its code" % id}
	var em := MorpheasAdaptersWorld._ecm_result(made.get("ecm"), float((made.get("info", {}) as Dictionary).get("stand_m", 1.89)) * 0.7,
		"%s: quad cages with bone weights (layers per material group), %d bones - the rig preview and clips are the game's, not in the model" % [id,
		((made.get("info", {}) as Dictionary).get("bones", []) as Array).size()])
	if not em.is_empty():
		return em
	var model: Node3D = (made["scene"] as PackedScene).instantiate()
	model.name = id.capitalize()
	var facts: Dictionary = made.get("info", {})
	facts["fps"] = float(facts.get("fps", 30))
	facts["stand_m"] = float(facts.get("stand_m", 1.89))
	Stage3D._infos[id] = facts
	# (its cages, made with it, kept for Tab: a part made ECurves at once - no second build of the whole character)
	var cages: Dictionary = made.get("ecm", {})
	var MECM: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
	for l: Dictionary in cages.get("layers", []):
		if (l["objects"] as Array).size() == 1:
			l["objects"][0]["name"] = str(l["name"])   # (one object: named as its part, not its bone)
	MECM.stamp_gen(cages, id)
	load("res://scripts/world/ecurve/ec_model.gd").group_by_kind(cages, str(facts.get("title", id)))
	var parts := 0
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		CosmosModels.apply_part(mi, id)
		mi.extra_cull_margin = 4.0   # (posed far from its rest box)
		parts += 1
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var clips := Array(ap.get_animation_list()).filter(func(x): return str(x) != "RESET").size() if ap else 0
	return {"node": model, "size": float(facts.get("stand_m", 1.89)) * 0.7, "code_model": cages,
		"note": "%d parts, %d bones, %d clips, %d triangles" % [parts, sk.get_bone_count() if sk else 0, clips, int(facts.get("triangles", 0))],
		"anim": {"kind": "clips", "model_id": id}}


## The characters' weapons and carried pieces (build.gd GEAR - each made by a maker of its own, weapons/<name>.gd):
## an entry each, by maker (the Minoan rifle once - its wearers' colours a knob).
const WEAPON_LABELS := {"rifle": "Laser rifle (the automaton's)", "pirate_rifle": "Pirate's heavy rifle", "minotaur_labrys": "The Minotaur's labrys",
	"minoan_rifle": "Minoan laser rifle", "minoan_bow": "Minoan laser bow", "minoan_quiver": "Minoan quiver", "minoan_axe": "Minoan labrys"}


## The weapons made in the pose they're held in, shown ready (at rest) at a clip's time: maker -> [clip, s].
const WEAPON_READY := {"minoan_bow": ["draw", 0.0]}


static func _weapon_entries() -> Array:
	var out: Array = []
	var B = load(CHARACTER_BUILD)
	var makers := {}   # maker -> [gear ids]
	for g: String in B.GEAR:
		var mk := str(B.GEAR[g][0])
		if not makers.has(mk):
			makers[mk] = []
		makers[mk].append(g)
	var names: Array = makers.keys()
	names.sort()
	for mk: String in names:
		var gs: Array = makers[mk]
		var wearers: Array = gs.map(func(g): return str(B.GEAR[g][1]))
		var params: Array = [["wearer", wearers[0], wearers]] if gs.size() > 1 else []
		out.append({"id": "weapon_" + mk, "label": str(WEAPON_LABELS.get(mk, mk.capitalize())), "category": "Weapons",
			"source": "res://scripts/world/models/android/weapons/%s.gd" % mk,
			"about": "A weapon of its own, made by the game's code (its maker: the kit's parts in its wearer's colours) on its own skeleton - its root \"grip\" where it's held and a bone for each moving piece - with its own clips. The game puts it on its wearer at run time, on a socket bone (CosmosModels.gear_parts). Change its code and it's made anew.",
			"empires": [], "params": params, "build": _weapon.bind(gs)})
	return out


## A weapon made from its maker's code as edited (`s`) - the gear of `gs` its wearer knob picks (the first) - on its
## own skeleton, in its own materials, with its clips (the preview plays them).
static func _weapon(s: GDScript, c: Dictionary, gs: Array) -> Dictionary:
	var B = load(CHARACTER_BUILD)
	var gid := str(gs[0])
	var w := str(c.get("params", {}).get("wearer", ""))
	for g in gs:
		if str(B.GEAR[g][1]) == w:
			gid = str(g)
	var made: Dictionary = B.build_gear(gid, s)
	if made.is_empty() or made.get("scene") == null:
		return {"error": "%s couldn't be made from its code" % gid}
	var facts: Dictionary = made.get("info", {})
	# (its cages - char_ec's, bone weights kept per object where the cage stores them: the model is the asset)
	var em := MorpheasAdaptersWorld._ecm_result(made.get("ecm"), 1.2, "%s: %d bones (%s) - quad cages on its wearer's \"%s\" bone" % [gid,
		(facts.get("bones", []) as Array).size(), ", ".join(facts.get("bones", [])), str(facts.get("socket", ""))])
	if not em.is_empty():
		return em
	var model: Node3D = (made["scene"] as PackedScene).instantiate()
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var clips := Array(ap.get_animation_list()).filter(func(x): return str(x) != "RESET").size() if ap else 0
	var out := {"node": model, "size": 1.2,
		"note": "%s: %d bones (%s), %d clips, %d triangles - on its wearer's \"%s\" bone" % [gid, sk.get_bone_count() if sk else 0,
			", ".join(facts.get("bones", [])), clips, int(facts.get("triangles", 0)), str(facts.get("socket", ""))]}
	var rig := model.get_node_or_null("Rig") as Node3D
	if rig:
		lay_down(rig)
	if ap:
		add_rest_clip(ap, sk, WEAPON_READY.get(str(B.GEAR[gid][0]), []))
		out["anim"] = {"kind": "clips", "first": "rest"}
	return out


## A weapon laid down in the preview as it's carried - its barrel / haft forward, its top up - and off the floor: its
## own axes are the hand's (the barrel along Y), which would stand it on end. `rig` holds its skeleton and meshes.
static func lay_down(rig: Node3D) -> void:
	var low := 0.0
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh:
			low = minf(low, (mi as MeshInstance3D).mesh.get_aabb().position.z)
	rig.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.15 - low, 0)) * rig.transform


## A preview's "rest" clip on `ap` (Morpheas opens a weapon on it: every bone of `sk` keyed at its rest - or where
## clip `from` [name, time s] has it, a weapon made in its held pose (the bow drawn) shown ready - so picking it after
## another clip puts the pieces back); its library a copy, the scene's own untouched.
static func add_rest_clip(ap: AnimationPlayer, sk: Skeleton3D, from: Array = []) -> void:
	var src: Animation = ap.get_animation(str(from[0])) if from.size() == 2 and ap.has_animation(str(from[0])) else null
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	var path := str(ap.get_node(ap.root_node).get_path_to(sk))
	for i in sk.get_bone_count():
		var r := sk.get_bone_rest(i)
		var pos := r.origin
		var rot := r.basis.get_rotation_quaternion()
		if src:
			var tp0 := src.find_track(NodePath("%s:%s" % [path, sk.get_bone_name(i)]), Animation.TYPE_POSITION_3D)
			var tr0 := src.find_track(NodePath("%s:%s" % [path, sk.get_bone_name(i)]), Animation.TYPE_ROTATION_3D)
			if tp0 >= 0:
				pos = src.position_track_interpolate(tp0, float(from[1]))
			if tr0 >= 0:
				rot = src.rotation_track_interpolate(tr0, float(from[1]))
		var tp := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(tp, "%s:%s" % [path, sk.get_bone_name(i)])
		a.position_track_insert_key(tp, 0.0, pos)
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, "%s:%s" % [path, sk.get_bone_name(i)])
		a.rotation_track_insert_key(tr, 0.0, rot)
	var lib: AnimationLibrary = ap.get_animation_library("").duplicate() if ap.has_animation_library("") else AnimationLibrary.new()
	if ap.has_animation_library(""):
		ap.remove_animation_library("")
	lib.add_animation("rest", a)
	ap.add_animation_library("", lib)



static func _rock(s: GDScript, c: Dictionary) -> Dictionary:
	var made: Array = s.call("_rock_mesh", int(c["seed"]), AssetProps.values(s, c["params"]))
	var m: ArrayMesh = made[0]
	var kind := str(c["params"].get("kind", "iron"))
	var k: Dictionary = s.get_script_constant_map()
	var tone: Color = (k.get("TONES", {}) as Dictionary).get(kind, Color(0.42, 0.36, 0.31))
	var shader: Shader = k.get("SHADER")
	var size := float(c["params"].get("size", 20.0))
	if m.has_meta("ec_model") and cage_wanted():
		var rm: Dictionary = MorpheasAdaptersWorld._nature_model(m.get_meta("ec_model"), func(_o: Dictionary, _p: String) -> String: return "rock", size)
		return {"model": rm, "size": size * 1.3, "note": "%s asteroid, %.0f m" % [kind, size]}
	var mat := func() -> Material:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("noise_tex", Cosmos.noise_ready())
		sm.set_shader_parameter("tone", tone)
		return sm
	return {"surfaces": [{"mesh": m, "material": mat, "custom": Color(0.5, 0.5, 0.5, 0.5), "scale": size, "name": "Rock", "part": "body"}], "size": size * 1.3}


## (Worker) Indexed triangle arrays cut into `n` by their vertices (`own`: each vertex's piece, -1 dropped): each
## piece its own vertices (re-indexed) and the triangles on them - nothing doubled, nothing lost (a triangle goes
## with its first vertex: the pieces cut where no triangle crosses). [arrays...] (an empty piece: []).
static func split_by_vertex(arr: Array, own: PackedInt32Array, n: int) -> Array:
	var nat: RefCounted = (load("res://scripts/world/looks/skin_blend.gd") as GDScript).call("_nat")
	if nat and arr[Mesh.ARRAY_INDEX] is PackedInt32Array:
		return nat.split(arr, own, n, false)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix: Variant = arr[Mesh.ARRAY_INDEX]
	var remap := PackedInt32Array()
	remap.resize(vs.size())
	var keep: Array = []
	var tris: Array = []
	for k in n:
		keep.append(PackedInt32Array())
		tris.append(PackedInt32Array())
	for i in vs.size():
		var k := own[i]
		if k >= 0 and k < n:
			remap[i] = (keep[k] as PackedInt32Array).size()
			keep[k].append(i)
	var idx: PackedInt32Array = ix if ix is PackedInt32Array else PackedInt32Array(range(vs.size()))
	for t in range(0, idx.size(), 3):
		var k := own[idx[t]]
		if k >= 0 and k < n:
			tris[k].append_array([remap[idx[t]], remap[idx[t + 1]], remap[idx[t + 2]]])
	var out: Array = []
	for k in n:
		var kp: PackedInt32Array = keep[k]
		if kp.is_empty():
			out.append([])
			continue
		var o := []
		o.resize(Mesh.ARRAY_MAX)
		for a in Mesh.ARRAY_MAX:
			if a == Mesh.ARRAY_INDEX or arr[a] == null:
				continue
			var src: Variant = arr[a]
			var per := 1
			if src is PackedFloat32Array or src is PackedInt32Array or src is PackedByteArray:
				per = src.size() / maxi(vs.size(), 1)
			var dst: Variant = src.duplicate()
			dst.resize(kp.size() * per)
			for j in kp.size():
				for q in per:
					dst[j * per + q] = src[kp[j] * per + q]
			o[a] = dst
		o[Mesh.ARRAY_INDEX] = tris[k] if ix is PackedInt32Array else null
		out.append(o)
	return out


static func _custom(s: GDScript, c: Dictionary) -> Dictionary:
	var p: Dictionary = c["params"].duplicate()
	p["_split"] = not AssetParts.of(s).is_empty()   # (one with parts: built in them - each its own surface, "part")
	var r := CustomAssets.make(s, int(c["seed"]), p)
	if r.has("error"):
		return r
	var i := 0
	for sf: Dictionary in r["surfaces"]:
		sf["name"] = str(sf["part"]).capitalize() if sf.has("part") else "Surface %d" % i
		i += 1
	var out := {"surfaces": r["surfaces"], "size": float(r.get("size", 0.0))}
	if r.has("joints"):
		out["joints"] = r["joints"]
	return out


# --- Main thread helpers --------------------------------------------------------------------

## A surface's material (a CustomAssets name - "flora:leaf" too - or a Callable the main thread calls).
static func material(m: Variant) -> Material:
	var out: Material
	if m is Material:
		out = m
	elif m is Callable:
		var r: Variant = (m as Callable).call()
		out = r if r is Material else CustomAssets.material("plain")
	else:
		out = CustomAssets.material(str(m))
	_with_noise(out)
	return out


static var _noise_wait: Array = []   # materials made before the shared noise was: given it once it's in


## The game's shared 3D noise (Cosmos.noise_ready - made at the title in a game; Morpheas
## starts it) on a shader that samples it: now, or as soon as it's made.
static func _with_noise(m: Material) -> void:
	var sm := m as ShaderMaterial
	if sm == null or sm.shader == null or sm.get_shader_parameter("noise_tex") != null:
		return
	if not sm.shader.get_shader_uniform_list().any(func(u): return u["name"] == "noise_tex"):
		return
	var n := Cosmos.noise_ready()
	if n != null:
		sm.set_shader_parameter("noise_tex", n)
		return
	Cosmos.start_noise()
	if _noise_wait.is_empty():
		(Engine.get_main_loop() as SceneTree).process_frame.connect(_noise_poll)
	_noise_wait.append(weakref(sm))


static func _noise_poll() -> void:
	var n := Cosmos.noise_ready()
	if n == null:
		return
	for w in _noise_wait:
		var sm = w.get_ref()
		if sm != null and sm.get_shader_parameter("noise_tex") == null:
			sm.set_shader_parameter("noise_tex", n)
	_noise_wait.clear()
	(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_noise_poll)


## (Worker) Big surfaces cut into pieces of at most `limit` vertices, so no frame makes too big a mesh.
static func split(arrays: Array, limit := 60000) -> Array:
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vs.size() <= limit:
		return [arrays]
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	var tri := PackedInt32Array()
	if idx is PackedInt32Array and not (idx as PackedInt32Array).is_empty():
		tri = idx
	else:
		tri.resize(vs.size() - vs.size() % 3)
		for i in tri.size():
			tri[i] = i
	var out: Array = []
	var remap := {}
	var cur := PackedInt32Array()     # the piece's vertices (old indices)
	var ix := PackedInt32Array()      # its triangles (new indices)
	var t := 0
	while t < tri.size():
		for j in 3:
			var v := tri[t + j]
			if not remap.has(v):
				remap[v] = cur.size()
				cur.append(v)
			ix.append(remap[v])
		t += 3
		if cur.size() >= limit - 3 or t >= tri.size():
			out.append(_pick(arrays, cur, ix))
			remap = {}
			cur = PackedInt32Array()
			ix = PackedInt32Array()
	return out


static func _pick(arrays: Array, verts: PackedInt32Array, ix: PackedInt32Array) -> Array:
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var n: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for k in Mesh.ARRAY_MAX:
		var a: Variant = arrays[k]
		if a == null or k == Mesh.ARRAY_INDEX:
			continue
		var comps := 1
		if typeof(a) >= TYPE_PACKED_BYTE_ARRAY and n > 0 and a.size() > n:
			comps = a.size() / n
		var b: Variant = a.duplicate()
		b.resize(verts.size() * comps)
		for i in verts.size():
			for q in comps:
				b[i * comps + q] = a[verts[i] * comps + q]
		o[k] = b
	o[Mesh.ARRAY_INDEX] = ix
	return o
