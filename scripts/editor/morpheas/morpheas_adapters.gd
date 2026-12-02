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
	"Characters", "Rocks", "Minerals", "Space", "Effects", "Items", "Textures", "Custom"]


## Every adapter: the game's generators, then your own assets (`registry`: data/assets.json - or a mod's).
static func all(registry := CustomAssets.REGISTRY) -> Array:
	var out: Array = [
		{"id": "ship", "label": "Empire ships", "category": "Ships", "source": "res://scripts/world/models/empire_hulls.gd",
			"about": "The empires' ships (EmpireHulls.design, built with ShipKit): each empire's two designs, small (fighters, patrols, raiders) or big (traders) - or at a class's true size (Size) - as they fly or landed: legs out, wings folded, the stern's door down as the boarding ramp (Pose).",
			"empires": EMPIRES, "params": [["size", "small", ["small", "big", "fighter", "patrol", "shuttle", "trader", "freighter", "hauler"]], ["design", "1", ["1", "2"]], ["pose", "flying", ["flying", "landed"]]], "build": _ship},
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
		{"id": "flora_lods", "label": "Plants' levels of detail", "category": "Flora", "source": "res://scripts/world/life/flora_lods.gd",
			"about": "A plant's chain of levels (FloraLods.chain): zoom out to watch it simplify, as the game's shader picks them.",
			"empires": [], "params": [["design", "oak", CosmosFlora.KIND_OF.keys()]], "build": _flora_lods},
		{"id": "fauna", "label": "Animals", "category": "Fauna", "source": "res://scripts/world/life/cosmos_fauna.gd",
			"about": "An animal species (CosmosFauna.species) built as the game builds it (CosmosCreature): the kit's parts on pivots, moving with its gait (no skeleton) - or a rigged model's skeleton and Rig.",
			"empires": [], "params": [["species", "goat", CosmosFauna.SPECIES.keys()]], "build": _fauna},
		{"id": "mammoth", "label": "Mushroom mammoth", "category": "Fauna", "source": "res://scripts/world/life/cosmos_mammoth.gd",
			"about": "The mushroom mammoth's own model (CosmosMammoth: its body, the fungus on its back, mammoth.gdshader's skin) on its skeleton (BONES), moved by its Rig.",
			"empires": [], "params": _beast_params("mykelephas"), "build": _beast.bind("mykelephas")},
		{"id": "fox", "label": "Fox", "category": "Fauna", "source": "res://scripts/world/life/cosmos_fox.gd",
			"about": "The fox's own model (CosmosFox) on its skeleton (BONES), moved by its Rig.",
			"empires": [], "params": _beast_params("fox"), "build": _beast.bind("fox")},
		{"id": "dragonfly", "label": "Dragonfly", "category": "Fauna", "source": "res://scripts/world/life/cosmos_dragonfly.gd",
			"about": "The dragonfly's own model (CosmosDragonfly): its body and its wings, beating in their shader.",
			"empires": [], "params": _beast_params("dragonfly"), "build": _beast.bind("dragonfly")},
		{"id": "aeromanta", "label": "Aeromanta", "category": "Fauna", "source": "res://scripts/world/life/cosmos_aeromanta.gd",
			"about": "The aeromanta's own model (CosmosAeromanta): the gliding disc, its wings' wave in its shader.",
			"empires": [], "params": _beast_params("aeromanta"), "build": _beast.bind("aeromanta")},
		{"id": "character", "label": "Characters (Blender)", "category": "Characters", "source": "res://scripts/world/models/cosmos_models.gd",
			"about": "A character made in Blender (art/<id>_3d), as the game draws it (CosmosModels.apply - this code: merged, physically based) on its skeleton, its clips played. Its geometry, bones and moves are read-only here: they come from external/blender/automaton (moves.py).",
			"empires": [], "params": [["character", "player", _characters()]], "build": _character},
		{"id": "rock", "label": "Asteroids", "category": "Rocks", "source": "res://scripts/world/space/cosmos_rocks.gd",
			"about": "A lumpy asteroid (CosmosRocks._rock_mesh) in its field's mineral tone.",
			"empires": [], "params": [["kind", "iron", ["iron", "titanium", "platinum"]], ["size", 20.0, 2.0, 80.0]], "build": _rock},
	]
	out.append_array(MorpheasAdaptersWorld.list())   # (the rest of the game's looks: interiors, planets, underwater... - its own file)
	out.append_array(MorpheasAdaptersTex.list())   # (the procedural textures: their own file)
	for a in CustomAssets.list(registry):
		out.append(custom(a))
	return out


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
			out["params"] = orig["params"]
			out["kit_of"] = str(a["from"])
			out["build"] = orig["build"]
	return out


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
	var dz: Dictionary = s.call("design", emp, big, v, reach)
	var landed := str(c["params"].get("pose", "flying")) == "landed"
	var sf: Array = [{"arrays": dz["core" if landed else "full"], "material": "hull:" + emp, "name": "Hull"}]
	if not (dz["glass"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		sf.append({"arrays": dz["glass"], "material": "glass", "name": "Glass"})
	if landed:   # (its moving parts where they stand on the ground: ShipKit.frames)
		var fr := ShipKit.frames(dz["parts"], {"gear": 1.0, "ramp": 1.0})
		for i in (dz["parts"] as Array).size():
			var p: Dictionary = dz["parts"][i]
			if not (p["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				sf.append({"arrays": ShipKit.placed(p["arrays"], fr[i]), "material": "hull:" + emp, "name": str(p["name"])})
	var n := (dz["full"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return {"surfaces": sf, "size": reach, "note": "design %d - %.0f m long, %d triangles, %d moving parts" % [v + 1, reach * 2.0, n, (dz["parts"] as Array).size()]}


static func _minoan(s: GDScript, c: Dictionary) -> Dictionary:
	var d: Dictionary = s.call("build")
	var landed := str(c["params"].get("pose", "flying")) == "landed"
	var sf: Array = [{"arrays": d["core" if landed else "full"], "material": "hull:minoa", "name": "Hull"}, {"arrays": d["glass"], "material": "glass", "name": "Windows"}]
	if landed:
		var fr := ShipKit.frames(d["parts"], {"gear": 1.0})
		for i in (d["parts"] as Array).size():
			sf.append({"arrays": ShipKit.placed(d["parts"][i]["arrays"], fr[i]), "material": "hull:minoa", "name": str(d["parts"][i]["name"])})
	return {"surfaces": sf, "size": 32.0}


static func _station(s: GDScript, c: Dictionary) -> Dictionary:
	var n: Node3D = s.new()
	n.setup({"id": "morpheas-%d" % int(c["seed"]), "name": "Station", "empire": str(c["emp"])})   # (laid out and finished off the tree: its bake on a worker of its own)
	n.rotation = Vector3.ZERO
	return {"node": n, "size": float(n.get("reach")) if n.get("reach") != null else 1300.0}


static func _monster(s: GDScript, c: Dictionary) -> Dictionary:
	var kind := str(c["params"].get("kind", "cetus"))
	var info: Dictionary = EnemyTypes.MONSTERS.get(kind, {})
	var L := float(info.get("length", 300.0))
	var col: Color = info.get("color", Color(0.45, 1.0, 0.55))
	var k: Dictionary = s.get_script_constant_map()
	var body: Variant = k["Body"].new()
	body.rng.seed = int(c["seed"])
	body.call("_" + kind, L, col)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = body.verts
	arr[Mesh.ARRAY_NORMAL] = body.norms
	arr[Mesh.ARRAY_COLOR] = body.cols
	arr[Mesh.ARRAY_CUSTOM0] = body.custom
	arr[Mesh.ARRAY_INDEX] = body.idx
	var shader: Shader = k.get("SHADER")
	var mat := func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("glow_color", col)
		m.set_shader_parameter("speed", 0.9 if L > 400 else 1.1)
		return m
	return {"surfaces": [{"arrays": arr, "material": mat, "format": Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, "name": "Body"}],
		"size": L * 0.6, "note": "%s, %d m" % [str(info.get("name", kind)), int(L)]}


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
	var lay: Dictionary = s.call("layout", kind)
	var half: float = lay["half"]
	if kind == "city":
		b.palace(Vector3.ZERO)
	b.shrine(lay["shrine"])
	b.storehouse(lay["store"])
	if lay.has("logistics"):
		b.logistics(lay["logistics"])
	b.streets(kind)
	b.blocks(kind)
	var port: Vector3 = lay["port"]
	b.box(Vector3(-half, -0.6, -half), Vector3(half, 0.04, half), int(k["PALE"]), false)
	b.box(port - Vector3(34, 0.6, 34), port + Vector3(34, 0.05, 34), int(k["STONE"]), false)
	TownLamps.place(b, kind, emp)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.verts
	arr[Mesh.ARRAY_NORMAL] = b.norms
	arr[Mesh.ARRAY_COLOR] = b.cols
	arr[Mesh.ARRAY_INDEX] = b.idx
	return {"surfaces": [{"arrays": arr, "material": func(): return s.call("material", emp), "name": "Town"}], "size": half + 90.0}


## A ground of its own for the bridges: a river `river` m wide between banks `banks` m high
## (the road runs along x round the planet's top; the water at 0).
class StubShape extends PlanetShape:
	var river := 80.0
	var banks := 4.0

	func height(d: Vector3) -> float:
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
	road["bridges"] = s.call("of_road", sh, road, str(c["emp"]))
	if (road["bridges"] as Array).is_empty():
		return {"error": "no bridge: the road never crosses water this deep"}
	var made: Array = s.call("piece", sh, road, 0, n - 1, Vector3(0, sh.radius, 0))
	if made.is_empty():
		return {"error": "the bridge's piece came out empty"}
	var emp := str(c["emp"])
	return {"surfaces": [{"arrays": made[0], "material": func(): return CosmosTown.material(emp), "name": "Bridge"}], "size": reach * 0.7,
		"note": "%d bridge(s) over a %d m river" % [(road["bridges"] as Array).size(), int(sh.river)]}


## A planet's look for the plants (their colours lean to its land's).
const FLORA_LOOK := {"land_mid": Color(0.36, 0.42, 0.24)}


static func _flora(s: GDScript, c: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var sp: Dictionary = s.call("_species", str(c["params"].get("design", "olive")), rng, FLORA_LOOK, str(c["params"].get("world", "ocean")))
	return _plant(sp)


static func _flora_lods(s: GDScript, c: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var sp: Dictionary = CosmosFlora._species(str(c["params"].get("design", "oak")), rng, FLORA_LOOK, "ocean")
	if not sp.has("lods"):
		return {"error": "%s has no chain of levels (grasses and flowers fade out instead)" % str(sp.get("design", ""))}
	s.call("chain", sp)   # (again, by the code as edited)
	return _plant(sp)


## A plant drawn as the planet draws it: each level of its chain a one-plant MultiMesh (its size and
## reach in the custom data: the shader picks the level by distance), or its one mesh.
static func _plant(sp: Dictionary) -> Dictionary:
	var h := maxf(float(sp.get("h", 3.0)), 0.5)
	var sf: Array = []
	if sp.has("lods"):
		var i := 0
		for e: Array in sp["lods"]:
			sf.append({"arrays": e[0], "material": "flora:leaf", "format": FloraLods.FMT if e[0][Mesh.ARRAY_CUSTOM0] != null else 0,
				"custom": Color(h, 100000.0, 0.0, 0.0), "name": "Level %d (%d-%d)" % [i, int(e[1]), int(e[2])]})
			i += 1
	else:
		sf.append({"arrays": sp["arrays"], "material": "flora:plain", "custom": Color(h, 100000.0, 0.0, 0.0), "name": str(sp.get("design", "plant"))})
	return {"surfaces": sf, "size": h * 1.2, "note": "%s (%s)" % [str(sp.get("design", "")), str(sp.get("kind", ""))]}


static func _fauna(s: GDScript, c: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var id := str(c["params"].get("species", "goat"))
	var k: Dictionary = s.call("species", id, rng)
	var cr := CosmosCreature.new()
	cr.setup(k, null, int(c["seed"]))
	var run := float(k.get("run", 2.0))
	var anim := {"kind": "creature", "node": cr, "inputs": [["speed", 0.0, 0.0, snappedf(run * 1.5, 0.1)], ["idle", true], ["alarm", false]],
		"tips": {"speed": "Its speed (m/s): it walks %.1f, runs %.1f." % [float(k.get("walk", 1.0)), run], "idle": "Standing about (a rigged one does its acts).", "alarm": "Upset: fleeing or hunting."}}
	return {"node": cr, "size": maxf(2.0, float(k.get("size", 1.0)) * float(k.get("scale", 1.0)) * 2.5), "note": str(k.get("name", id)), "anim": anim}


## An animal with a model of its own (CosmosMammoth, CosmosFox, CosmosDragonfly, CosmosAeromanta):
## its colours, the species' as the default.
static func _beast_params(species: String) -> Array:
	var sp: Array = CosmosFauna.SPECIES[species]
	return [["c1", sp[8]], ["c2", sp[9]]]


## Its mesh as the edited script makes it (its own mesh(): a copy's statics, made fresh each
## compile), each surface with its material (material(c1, c2), or the dragonfly's materials()).
## In motion: a model on a skeleton of its own (BONES, skeleton(), skin(), rig() - the mammoth,
## the fox) comes skinned to it with its Rig, warmed up here on the worker to the preview's time
## and inputs (an edit of Rig.step comes back moving where it was; a breakpoint in it stops here,
## as the build's other code does - the preview's frames, on the main thread, never stop). The
## dragonfly and the aeromanta move in their shaders: the preview drives their uniforms (MorpheasAnim).
static func _beast(s: GDScript, c: Dictionary, species: String) -> Dictionary:
	var m: ArrayMesh = s.call("mesh")
	var c1: Color = c["params"].get("c1", CosmosFauna.SPECIES[species][8])
	var c2: Color = c["params"].get("c2", CosmosFauna.SPECIES[species][9])
	var keep := 0   # (the custom channels' formats, and 8 weights: what add_surface_from_arrays needs again)
	for k in 4:
		keep |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + k * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	keep |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var names := ["Body", "Wings"]
	var sf: Array = []
	for i in m.get_surface_count():
		var arrays := m.surface_get_arrays(i)
		var idx := i
		var mat := func() -> Material:
			if _has_fn(s, "materials"):
				return (s.call("materials", c1, c2) as Array)[idx]
			return s.call("material", c1, c2)
		sf.append({"arrays": arrays, "material": mat, "format": m.surface_get_format(i) & keep, "name": names[i] if i < names.size() else "Surface %d" % i})
	var box := m.custom_aabb if m.custom_aabb.size != Vector3.ZERO else m.get_aabb()
	var out := {"surfaces": sf, "size": maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.5)), "note": "%d surface(s)" % sf.size()}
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
			"actions": [["call_out", "Trumpet"]] if rig.has_method("call_out") else [],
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


## The characters made in Blender: art/<id>_3d with its model and model.json.
static func _characters() -> Array:
	var out: Array = []
	for d in DirAccess.get_directories_at("res://art"):
		if d.ends_with("_3d") and Stage3D.has_model(d.trim_suffix("_3d")):
			out.append(d.trim_suffix("_3d"))
	return out


## A Blender-made character as the game dresses it (this code's apply(): its parts merged into one
## physically based surface, as CosmosNpc and the walker do), on its skeleton, with its clips
## (the preview plays them: MorpheasAnim - their loops set as the game sets them, Stage3D).
static func _character(s: GDScript, c: Dictionary) -> Dictionary:
	var id := str(c["params"].get("character", "player"))
	if not Stage3D.has_model(id):
		return {"error": "no model art/%s_3d" % id}
	var ps: PackedScene = Stage3D._scene(id)
	if ps == null:
		return {"error": "art/%s_3d/%s.glb doesn't load" % [id, id]}
	var model: Node3D = ps.instantiate()
	model.name = id.capitalize()
	var mats: Dictionary = Stage3D.info(id).get("materials", {})
	var hide: Array = ["MIN_Bow", "MIN_Axe"] if mats.keys().any(func(k): return str(k).begins_with("MIN_")) else []   # (the Minoan body's other weapons: as the game's rifle-carriers)
	s.call("apply", model, id, [], hide)
	var body: MeshInstance3D = model.find_child("Body", true, false)
	if body:
		body.extra_cull_margin = 4.0   # (posed far from its rest box)
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var clips := Array(ap.get_animation_list()).filter(func(x): return str(x) != "RESET").size() if ap else 0
	return {"node": model, "size": float(Stage3D.info(id).get("stand_m", 1.89)) * 0.7,
		"note": "%d bones, %d clips" % [sk.get_bone_count() if sk else 0, clips], "anim": {"kind": "clips", "model_id": id}}


static func _rock(s: GDScript, c: Dictionary) -> Dictionary:
	var made: Array = s.call("_rock_mesh", int(c["seed"]))
	var m: ArrayMesh = made[0]
	var kind := str(c["params"].get("kind", "iron"))
	var k: Dictionary = s.get_script_constant_map()
	var tone: Color = (k.get("TONES", {}) as Dictionary).get(kind, Color(0.42, 0.36, 0.31))
	var shader: Shader = k.get("SHADER")
	var size := float(c["params"].get("size", 20.0))
	var mat := func() -> Material:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("noise_tex", Cosmos.noise_ready())
		sm.set_shader_parameter("tone", tone)
		return sm
	return {"surfaces": [{"mesh": m, "material": mat, "custom": Color(0.5, 0.5, 0.5, 0.5), "scale": size, "name": "Rock"}], "size": size * 1.3}


static func _custom(s: GDScript, c: Dictionary) -> Dictionary:
	var r := CustomAssets.make(s, int(c["seed"]), c["params"])
	if r.has("error"):
		return r
	var i := 0
	for sf: Dictionary in r["surfaces"]:
		sf["name"] = "Surface %d" % i
		i += 1
	return {"surfaces": r["surfaces"], "size": float(r.get("size", 0.0))}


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
