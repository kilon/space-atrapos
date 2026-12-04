class_name MorpheasAdaptersTex
extends RefCounted
## Morpheas's procedural textures (the Textures category): adapters like the others
## (MorpheasAdapters - the code edited is the generator's; build() runs on the
## worker with the compiled copy), whose result also carries `textures` - each
## {name, kind "image" | "3d" | "viewport", ...} (MorpheasTextures makes the Texture
## on the main thread, shows it in 2D) - and a quad in the 3D preview showing the
## first. The generators:
##   the shared 3D noise (NoiseLook - Cosmos.noise_images), the space sky
##   (SkyLook - Cosmos.sky_material, sky.gdshader - drawn into a viewport), the trees'
##   impostor atlases (ImpostorLook over FloraLods.bake: colours and normals), the planets
##   and suns of the maps (PlanetMapLook / SunMapLook over PlanetGen / StarGen: canvas
##   shaders drawn into a viewport). Each look file holds its PROPS (AssetProps): the
##   build passes their values. (Textures have no parts: no PARTS.) (The
##   empires' emblems and friezes are no textures: empire.gdshader draws them - Ships >
##   Empire looks shows them, the inspector opens the shader.)

const CATEGORY := "Textures"


static func list() -> Array:
	return [
		{"id": "tex_noise", "label": "Shared 3D noise", "category": CATEGORY, "source": "res://scripts/world/looks/noise_look.gd",
			"about": "The game's shared 3D noise (Cosmos.noise_images): 64 slices, seamless - most world shaders sample it (noise_tex).",
			"empires": [], "params": [], "build": _noise, "focus": "images"},
		{"id": "tex_sky", "label": "Space sky", "category": CATEGORY, "source": "res://scripts/world/looks/sky_look.gd",
			"about": "A system's sky (Cosmos.sky_material, sky.gdshader): its nebulae by the seed, in the owner's colour.",
			"empires": MorpheasAdapters.EMPIRES, "params": [["look", "horizon", ["horizon", "up", "down"]]], "build": _sky, "focus": "material"},
		{"id": "tex_impostors", "label": "Tree impostors", "category": CATEGORY, "source": "res://scripts/world/looks/impostor_look.gd",
			"about": "The far trees' pictures (FloraLods.bake): each stand from 8 sides and above - its colours and its normals.",
			"empires": [], "params": [["world", "ocean", ["ocean", "ice", "volcanic", "rocky", "moon"]]], "build": _impostors, "focus": "bake"},
		{"id": "tex_planet", "label": "Planets (maps)", "category": CATEGORY, "source": "res://scripts/world/looks/planet_map_look.gd",
			"about": "A planet as the maps draw it (PlanetGen: planet.gdshader on a canvas) - its template, the seed its variant.",
			"empires": [], "params": [["template", "ocean", PlanetGen.TEMPLATES.keys()]], "build": _planet, "focus": "generate"},
		{"id": "tex_star", "label": "Suns (maps)", "category": CATEGORY, "source": "res://scripts/world/looks/sun_map_look.gd",
			"about": "A sun as the maps draw it (StarGen: star.gdshader on a canvas) - its template, the seed its variant.",
			"empires": [], "params": [["template", "yellow_sun", StarGen.TEMPLATES.keys()]], "build": _star, "focus": "generate"},
	]


## (Worker) A quad `w` x `h` m standing on the ground (UV 0..1, v down), for a texture's look in 3D.
static func quad(w: float, h: float) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var x := w * 0.5
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-x, h, 0), Vector3(x, h, 0), Vector3(x, 0, 0), Vector3(-x, 0, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	return a


## The result for textures `ts` (descriptions): them, and a quad showing the first (`aspect` w / h).
static func _result(ts: Array, aspect := 1.0, note := "") -> Dictionary:
	var first: Dictionary = ts[0]
	var h := 10.0
	return {"surfaces": [{"arrays": quad(h * aspect, h), "material": func(): return MorpheasTextures.quad_material(first), "name": str(first.get("name", "Texture"))}],
		"textures": ts, "size": h * maxf(aspect, 1.0) * 0.6, "note": note}


# --- The builds (workers) ----------------------------------------------------------------------

static func _noise(s: GDScript, _c: Dictionary) -> Dictionary:
	var imgs: Array = s.call("images", AssetProps.values(s, _c["params"]))
	if imgs.is_empty():
		return {"error": "images() made no slices"}
	for im: Image in imgs:
		if im.get_format() != Image.FORMAT_L8:
			im.convert(Image.FORMAT_L8)
	var f: Image = imgs[0]
	return _result([{"name": "Shared 3D noise", "kind": "3d", "images": imgs}], 1.0, "%d x %d x %d" % [f.get_width(), f.get_height(), imgs.size()])


static func _sky(s: GDScript, c: Dictionary) -> Dictionary:
	var key := "morpheas-%d" % int(c["seed"])
	var emp := str(c["emp"])
	var look := str(c["params"].get("look", "horizon"))
	var vals := AssetProps.values(s, c["params"])
	var make := func() -> Node:
		var tint: Color = Galaxy.empire_color(emp) if emp != "" else Color(0.6, 0.6, 0.65)
		var n := Cosmos.noise_ready()
		if n == null:
			Cosmos.start_noise()
		var m: ShaderMaterial = s.call("material", key, tint, n, vals)
		if n == null:
			MorpheasAdapters._with_noise(m)
		var root := Node3D.new()
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = Sky.new()
		env.sky.sky_material = m
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.1
		we.environment = env
		root.add_child(we)
		var cam := Camera3D.new()
		cam.fov = 100.0
		cam.rotation_degrees = Vector3({"horizon": 0.0, "up": 80.0, "down": -80.0}.get(look, 0.0), 0.0, 0.0)
		root.add_child(cam)
		return root
	return _result([{"name": "Sky (%s)" % look, "kind": "viewport", "size": Vector2i(1024, 512), "make": make, "world_3d": true,
		"shader": "res://shaders/world/sky.gdshader"}], 2.0, "seen from the system's middle")


static func _impostors(s: GDScript, c: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var world := str(c["params"].get("world", "ocean"))
	var flora: Array = []
	for d in CosmosFlora._designs_of(rng, world):
		var sp: Dictionary = CosmosFlora._species(str(d), rng, MorpheasAdapters.FLORA_LOOK, world)
		if sp.has("lods"):
			FloraLods.chain(sp)
		flora.append(sp)
	var atlas: Dictionary = s.call("bake", flora, AssetProps.values(s, c["params"]))
	if not atlas.get("image") is Image:
		return {"error": "bake() made no atlas"}
	var img: Image = atlas["image"]
	var grid: Vector2 = atlas.get("grid", Vector2.ONE)
	return _result([{"name": "Impostors: colours", "kind": "image", "image": img}, {"name": "Impostors: normals", "kind": "image", "image": atlas.get("normals")}],
		float(img.get_width()) / maxf(img.get_height(), 1.0), "%d stands x %d views, %d x %d px" % [int(grid.y), int(grid.x), img.get_width(), img.get_height()])


static func _planet(s: GDScript, c: Dictionary) -> Dictionary:
	var p: Dictionary = s.call("generate", str(c["params"].get("template", "ocean")), absi(int(c["seed"])) % 1000, AssetProps.values(s, c["params"]))
	var make := func() -> Node:
		var n: Control = PlanetGen.make(p, 512.0)
		return n
	return _result([{"name": PlanetGen.describe(p), "kind": "viewport", "size": Vector2i(512, 512), "make": make, "shader": "res://shaders/planet.gdshader"}],
		1.0, PlanetGen.describe(p))


static func _star(s: GDScript, c: Dictionary) -> Dictionary:
	var p: Dictionary = s.call("generate", str(c["params"].get("template", "yellow_sun")), absi(int(c["seed"])) % 1000, AssetProps.values(s, c["params"]))
	var make := func() -> Node:
		var holder := Control.new()
		holder.size = Vector2(512, 512)
		var r: Control = StarGen.make(p, 256.0 * float(p.get("disc", 0.3)))
		r.position += Vector2(256, 256)
		holder.add_child(r)
		return holder
	return _result([{"name": StarGen.describe(p), "kind": "viewport", "size": Vector2i(512, 512), "make": make, "shader": "res://shaders/star.gdshader"}],
		1.0, StarGen.describe(p))
