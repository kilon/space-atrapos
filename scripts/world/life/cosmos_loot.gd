class_name CosmosLoot
extends Node3D
## What the dead leave behind (the 3D game): every enemy, person and animal
## that dies drops its loot by its body - a leather pouch tied with cord, its
## bronze clasp glinting now and then (one small mesh, shared; loot.gdshader) -
## its contents by what it was (contents_for):
##   animals - game meat, raw hides, bones; the alien ones (the worlds' own
##     designs, the glowing, the insects) cybernetic matter, a monster's titan
##     bones and void crystals; a caravan's pack animal its load too;
##   pirates and raiders - drachmas, rifle charges, weapon parts, ore;
##   the dead of the caves and dungeons - old coins (drachmas), relic shards,
##     Linear tablets, amber; the demons chimera embers (their lord: a hoard);
##   townsfolk and the road's people - their goods: a trader's wares, a
##     courier's letters, a pilgrim's incense, a guard's charges and pay.
## Walk up to it and take it (the prompt "Loot the ...": Cosmos.terminal_here ->
## prompt(); use_terminal "loot" -> take()): into your inventory, what fits, the
## event log noting it; what doesn't fit stays in it. Gone after LAST s (a road's
## wreck - CosmosCaravans - after LAST_WRECK). Nothing of it saved.
## It finds the dead itself (the creatures' and npcs' lists, a few times a
## second); Cosmos.creature_died / npc_died may call drop_for too (once a body).

const REACH := 2.3              # m: close enough to take it
const LAST := 240.0             # s it lies there
const LAST_WRECK := 900.0       # (a caravan's remains, robbed out of your sight)
const LOOT_CLASS := "res://scripts/world/life/cosmos_loot.gd"
const SHADER := preload("res://shaders/world/loot.gdshader")

static var _mesh: ArrayMesh
static var _mat: ShaderMaterial

var cosmos: Node
var drops: Array = []           # {node, contents: {id: n}, title, t, pl}
var _scan := 0.0
var _rng := RandomNumberGenerator.new()


## The Cosmos's loot (made, as its child, the first time it's asked for).
static func of(c: Node) -> CosmosLoot:
	var n := c.get_node_or_null("Loot") as CosmosLoot
	if n == null:
		n = load(LOOT_CLASS).new()
		n.name = "Loot"
		n.cosmos = c
		c.add_child(n)
	return n


## The prompt for the loot in reach ([text, "loot"]), or [] (Cosmos.terminal_here).
static func prompt(c: Node) -> Array:
	var e: Dictionary = of(c).near()
	if e.is_empty():
		return []
	return ["Loot %s" % the_(str(e["title"])), "loot"]


func _ready() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.2
		if cosmos:
			for list in [cosmos.get("creatures"), cosmos.get("npcs")]:
				if list == null:
					continue
				for x in list:
					if is_instance_valid(x) and x.get("dead") and not x.has_meta("loot_dropped"):
						drop_for(x)
	_pieces(delta)
	var i := 0
	while i < drops.size():
		var e: Dictionary = drops[i]
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) <= 0.0 or not is_instance_valid(e["node"]):
			if is_instance_valid(e["node"]):
				(e["node"] as Node).queue_free()
			drops.remove_at(i)
		else:
			i += 1


## The loot of `body` (a CosmosCreature or CosmosNpc that's died) dropped by it - once.
func drop_for(body: Node3D) -> Dictionary:
	if body == null or not is_instance_valid(body) or body.has_meta("loot_dropped"):
		return {}
	body.set_meta("loot_dropped", true)
	var pl: CosmosPlanet = body.get("planet")
	var parent: Node3D = body.get("dungeon") if body.get("dungeon") != null else pl
	if parent == null:
		return {}
	var up: Vector3 = body.up() if body.has_method("up") else Vector3.UP
	var at := body.global_position
	if pl and body.get("dungeon") == null and not body.get("in_cave"):
		var local := at - pl.global_position
		var d := local.normalized()
		at = pl.global_position + d * (pl.radius + maxf(pl.shape.height(pl.dir_local(d)), 0.0))   # (on the ground - a bird's fallen)
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	at += side * 0.5
	var g = body.get("goods")
	var big: bool = body.has_meta("goods") or (g is Dictionary and not (g as Dictionary).is_empty()) or not (body.get_meta("stolen", {}) as Dictionary).is_empty()
	return scatter(parent, at, up, title_of(body), contents_for(body, _rng), pl)


## A pouch of `contents` at `at` (global) on `parent` (it moves with it).
func drop(parent: Node3D, at: Vector3, up: Vector3, title: String, contents: Dictionary, last := LAST, size := 1.0, pl: CosmosPlanet = null) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.name = "Loot"
	mi.mesh = mesh()
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 160.0
	parent.add_child(mi)
	var f := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized().rotated(up, _rng.randf() * TAU)
	mi.global_transform = Transform3D(Basis.looking_at(f, up).scaled(Vector3.ONE * size), at)
	var e := {"node": mi, "contents": contents, "title": title, "t": last, "pl": pl}
	drops.append(e)
	return e


## The loot of the dead as pieces (one a kind of thing in it): each a small pouch with the thing's own picture floating over
## it (Items.icon_texture - a billboard), popped out of the body to fall round it; you near (MAGNET_R), each with room for
## it in your inventory flies to you and is yours at a touch (COLLECT_R) - the event log noting it. Left lying: still
## looted by hand (near / take), gone after LAST s. Returns the first piece's entry.
const MAGNET_R := 7.0
const COLLECT_R := 0.8
const PULL := 16.0            # m/s at most, flying to you
const PIECE_SIZE := 0.55
const POP := 3.2              # m/s up, out of the body
const FALL := 11.0
func scatter(parent: Node3D, at: Vector3, up: Vector3, title: String, contents: Dictionary, pl: CosmosPlanet = null) -> Dictionary:
	var first := {}
	var ids := contents.keys()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	for k in ids.size():
		var id := str(ids[k])
		var n := int(contents[id])
		if n <= 0:
			continue
		var e := drop(parent, at, up, title, {id: n}, LAST, PIECE_SIZE, pl)
		var node: MeshInstance3D = e["node"]
		node.name = "LootPiece"
		var tex: Texture2D = Items.icon_texture(id) if id != "credits" else Items.icon_texture("credits")
		if tex:
			var sp := Sprite3D.new()
			sp.texture = tex
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.shaded = false
			sp.pixel_size = 0.34 / maxf(1.0, float(tex.get_height())) / PIECE_SIZE
			sp.position = Vector3(0, 0.75, 0)
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sp.visibility_range_end = 60.0
			node.add_child(sp)
		var dir := side.rotated(up, TAU * float(k) / maxf(1.0, float(ids.size())) + _rng.randf() * 0.6)
		e["piece"] = true
		e["base"] = at   # (global then: kept as the parent's local - the ground it falls back to)
		e["base_l"] = parent.to_local(at)
		e["vel"] = parent.global_basis.inverse() * (up * POP * _rng.randf_range(0.8, 1.2) + dir * _rng.randf_range(1.0, 2.2))
		e["up_l"] = (parent.global_basis.inverse() * up).normalized()
		e["full"] = false
		if first.is_empty():
			first = e
	return first


## (Each frame) The pieces: falling till they lie; flying to you when you're near and have room - yours at a touch.
func _pieces(delta: float) -> void:
	var w: Node3D = cosmos.get("walker") if cosmos else null
	var here: bool = w != null and is_instance_valid(w) and w.get("deck") == null and not w.get("downed")
	var chest: Vector3 = (w.global_position + w.up() * 0.9) if here and w.has_method("up") else Vector3.INF
	for e in drops.duplicate():
		if not e.get("piece", false) or not is_instance_valid(e["node"]):
			continue
		var node: Node3D = e["node"]
		var parent := node.get_parent() as Node3D
		if parent == null:
			continue
		if here and node.global_position.distance_to(chest) < MAGNET_R and _room(e):
			var to := chest - node.global_position
			var d := to.length()
			if d < COLLECT_R:
				give(e, true)
				continue
			var sp := minf(PULL, 3.0 + (MAGNET_R - d) * 3.0)
			node.global_position += to / d * minf(d, sp * delta)
			e["vel"] = Vector3.ZERO
			e["flying"] = true
			continue
		if e.get("flying", false):   # (you went off: it drops where it is)
			e["flying"] = false
			e["base_l"] = node.position - (e["up_l"] as Vector3) * (node.position - (e["base_l"] as Vector3)).dot(e["up_l"])
		var v: Vector3 = e["vel"]
		if v == Vector3.ZERO:
			continue
		var upl: Vector3 = e["up_l"]
		v -= upl * FALL * delta
		var p := node.position + v * delta
		var hgt := (p - (e["base_l"] as Vector3)).dot(upl)
		if hgt <= 0.0 and v.dot(upl) < 0.0:
			p -= upl * hgt
			v = Vector3.ZERO   # (down: lying)
		node.position = p
		e["vel"] = v


## Whether what's in `e` would go into your inventory now (drachmas always; cargo while there's room).
func _room(e: Dictionary) -> bool:
	var data: Node = CosmosGame.data
	for id in (e["contents"] as Dictionary).keys():
		if str(id) == "credits" or data == null or not (data.has_method("room_for") and Items.is_cargo(str(id))):
			return true
		if int(data.room_for(str(id))) > 0:
			return true
	if not e.get("full", false):
		e["full"] = true
		GameLog.post("No room for the %s" % Items.display_name(str((e["contents"] as Dictionary).keys()[0])), "warn")
	return false


## A caravan's remains (CosmosCaravans: robbed where you didn't see): on planet-local `local`.
func drop_wreck(pl: CosmosPlanet, local: Vector3, title: String, contents: Dictionary) -> Dictionary:
	var d := local.normalized()
	var at := pl.to_global(d * (pl.radius + maxf(pl.shape.height(d), 0.0)))
	return drop(pl, at, pl.dir_world(d), title, contents, LAST_WRECK, 1.5, pl)   # (its up the world's: the world's turned)


## The loot within your reach (the nearest), or {}.
func near() -> Dictionary:
	var w: Node3D = cosmos.get("walker") if cosmos else null
	if w == null or w.get("deck") != null:
		return {}
	var best := {}
	var bd := REACH
	for e in drops:
		if not is_instance_valid(e["node"]):
			continue
		var dd := (e["node"] as Node3D).global_position.distance_to(w.global_position)
		if dd < bd:
			bd = dd
			best = e
	return best


## Take the loot in reach: you stoop for it (the walker's pick-up), then it's yours.
func take() -> void:
	var e := near()
	if e.is_empty():
		return
	var w: Node = cosmos.walker
	if w.has_method("hands") and w.has_method("busy") and not w.busy() and not w.get("carrying"):
		w.hands("pick_up", func(): give(e))
	else:
		give(e)


## Its contents into your inventory (what fits; the rest stays in it): the event log notes them.
func give(e: Dictionary, quiet := false) -> String:
	if not drops.has(e):
		return ""
	var data: Node = CosmosGame.data
	var got: Array = []
	var left: Array = []
	var contents: Dictionary = e["contents"]
	for id in contents.keys():
		var n := int(contents[id])
		if n <= 0:
			contents.erase(id)
			continue
		if id == "credits":
			if data:
				data.add_credits(n)
			got.append("%d drachmas" % n)
			contents.erase(id)
			continue
		var k := n
		if data and data.has_method("room_for") and Items.is_cargo(id):
			k = mini(n, int(data.room_for(id)))
		if k > 0 and data:
			data.add_item(id, k)
		if k > 0:
			got.append("%d %s" % [k, Items.display_name(id)])
		if k < n:
			contents[id] = n - k
			left.append(Items.display_name(id))
		else:
			contents.erase(id)
	var text := "Looted %s: %s" % [the_(str(e["title"])), ", ".join(got) if not got.is_empty() else "nothing you have room for"]
	if not left.is_empty():
		text += " (no room for the %s)" % ", ".join(left)
	if quiet:   # (a piece flown to you: a line in the log, no banner - a dozen at once)
		text = "Picked up %s" % ", ".join(got) if not got.is_empty() else text
		GameLog.post(text, "good")
	elif cosmos and cosmos.get("hud"):
		cosmos.hud.flash(text, 4.0)
	else:
		GameLog.post(text, "good")
	if contents.is_empty():
		if is_instance_valid(e["node"]):
			(e["node"] as Node).queue_free()
		drops.erase(e)
	return text


# --- What it was, what it leaves -----------------------------------------------------------

## How the prompt names it ("Loot the ...").
static func title_of(body: Node) -> String:
	if body.has_meta("loot_title"):
		return str(body.get_meta("loot_title"))
	if body is CosmosCreature:
		var k: Dictionary = (body as CosmosCreature).kind
		return str(k.get("name", "animal")) if k.has("id") else str(k.get("name", "animal"))
	var role := str(body.get("role"))
	match role:
		"pirate":
			return "pirate"
		"raider":
			return "raider"
		"skeleton":
			return "skeleton warrior"
		"demon":
			return "demon lord" if float(body.get("scale_k")) > 1.5 else "demon"
		"guard":
			return "caravan guard" if body is CosmosTraveller else "guard"
		"trader", "courier", "pilgrim", "vendor", "pilot":
			return role
	return str(body.get("label")) if str(body.get("label")) != "" else "body"   # (a name as it's written: "The Minotaur", "Kilon Alios")


## A body's title in a sentence: "the pirate"; a name as it is ("Kilon Alios"), its own "The" made "the" ("the Minotaur").
static func the_(title: String) -> String:
	if title.begins_with("The "):
		return "the " + title.substr(4)
	if title != "" and title[0] != title[0].to_lower():
		return title
	return "the " + title


## A body's loot: item id -> how many ("credits": drachmas). Never empty.
static func contents_for(body: Node, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var add := func(id: String, n: int) -> void:
		if n > 0:
			out[id] = int(out.get(id, 0)) + n
	var carried = body.get_meta("goods") if body.has_meta("goods") else body.get("goods")
	if carried is Dictionary:
		for id in carried:
			add.call(str(id), int(carried[id]))
	var stolen = body.get_meta("stolen", {})   # (what it took off you when you fell - yours again, with its own loot)
	if stolen is Dictionary and not (stolen as Dictionary).is_empty():
		for id in stolen:
			add.call(str(id), int(stolen[id]))
		body.set_meta("stolen", {})
		var pid := str(body.get_meta("person", ""))
		if pid != "" and Engine.get_main_loop().root.has_node("People"):
			(People.person(pid) as Dictionary).erase("stolen")
	if body is CosmosCreature:
		var k: Dictionary = (body as CosmosCreature).kind
		var size := float(k.get("size", 1.0)) * float(k.get("scale", 1.0))
		var legs := int(k.get("legs", 4))
		var alien: bool = not k.has("id") or float(k.get("glow", 0.0)) > 0.0 or legs >= 6
		var monster: bool = k.get("monster", false)
		var drift: bool = float(k.get("alt", 0.0)) > 0.0 and legs == 0
		if not drift:
			add.call("game_meat", maxi(1, roundi(size * rng.randf_range(1.0, 2.0))))
		if legs in [2, 4] and float(k.get("shell", 0.0)) <= 0.0:
			add.call("raw_hide", 1 + (1 if size > 1.3 else 0))
		if legs > 0 or size > 0.8:
			add.call("beast_bone", 1 + (1 if size > 1.6 or rng.randf() < 0.3 else 0))
		if alien:
			add.call("cyber_matter", rng.randi_range(1, 2))
			if rng.randf() < 0.15:
				add.call("xeno_spores", 1)
		if monster:
			add.call("titan_bones", 1)
			if rng.randf() < 0.5:
				add.call("void_crystals", 1)
	else:
		var role := str(body.get("role"))
		var weapon := str(body.get("weapon"))
		var kit: Dictionary = body.get_meta("kit", {})   # (a fighter's arms and armour - CosmosNpc.arm: one piece of it now and then)
		if not kit.is_empty() and rng.randf() < 0.22:
			var pieces: Array = (kit["armour"] as Array).duplicate()
			if str(kit["weapon"]) != "":
				pieces.append(str(kit["weapon"]))
			if not pieces.is_empty():
				add.call(str(pieces[rng.randi() % pieces.size()]), 1)
		match role:
			"pirate", "raider":
				add.call("credits", rng.randi_range(20, 120))
				add.call("rifle_charges", rng.randi_range(1, 3))
				if rng.randf() < 0.5:
					add.call(["scrap_electronics", "targeting_scopes", "capacitors"][rng.randi() % 3], 1)
				if rng.randf() < 0.5:
					add.call(["iron_ore", "copper_ore", "titanium_ore", "tin_ore"][rng.randi() % 4], rng.randi_range(1, 3))
			"skeleton":
				add.call("credits", rng.randi_range(30, 150))
				if rng.randf() < 0.4:
					add.call("relic_shards", 1)
				if rng.randf() < 0.25:
					add.call("linear_tablets", 1)
				if rng.randf() < 0.2:
					add.call("amber", 1)
			"demon":
				if float(body.get("scale_k")) > 1.5:
					add.call("credits", rng.randi_range(600, 1200))
					add.call("void_crystals", rng.randi_range(1, 2))
					add.call("relic_shards", 2)
					add.call("chimera_embers", 2)
				else:
					add.call("credits", rng.randi_range(80, 260))
					add.call("chimera_embers", 1)
					if rng.randf() < 0.5:
						add.call("relic_shards", 1)
			"guard":
				add.call("credits", rng.randi_range(10, 60))
				if weapon == "rifle":
					add.call("rifle_charges", rng.randi_range(1, 2))
				elif weapon == "bow":
					add.call("capacitors", 1)
				if rng.randf() < 0.15:
					add.call("bronze_shields", 1)
			"trader":
				add.call("credits", rng.randi_range(40, 160))
			"courier":
				add.call("credits", rng.randi_range(20, 80))
				add.call("papyrus", 1)
				if rng.randf() < 0.3:
					add.call("star_maps", 1)
			"pilgrim":
				add.call("credits", rng.randi_range(5, 30))
				add.call("incense", rng.randi_range(1, 2))
				if rng.randf() < 0.25:
					add.call("statuettes", 1)
			_:
				add.call("credits", rng.randi_range(15, 90))
				if rng.randf() < 0.4:
					add.call(["wine", "olive_oil", "figs", "honey"][rng.randi() % 4], 1)
	for id in out.keys():   # (only what the catalogue knows)
		if id != "credits" and not Items.exists(id):
			out.erase(id)
	if out.is_empty():
		out["credits"] = rng.randi_range(5, 25)
	return out


# --- Its look ------------------------------------------------------------------------------

## The pouch (shared): LootLook's (its look - edited in Morpheas).
static func mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var PE: GDScript = load("res://scripts/world/models/props_ec.gd")   # (its spline cage made on a worker at the title - props_ec.warm - or waited for now)
	var built: Dictionary = PE.call("soon_now", "loot|ec", func(): return LootLook.build())
	var arr: Array = Recipes.apply_merged("loot", built["arrays"], 0, "Pouch", "loot")   # (generator layers: Recipes - none, as built)
	_mesh = ArrayMesh.new()
	_mesh.set_meta("ec", true)
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	LodKit.later(_mesh, [arr])   # (its levels of detail - LodKit)
	return _mesh


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = LootLook.material()
	return _mat
