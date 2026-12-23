class_name CosmosLoot
extends Node3D
## What the dead leave behind (the 3D game): every enemy, person and animal
## that dies drops its loot by its body - each thing as itself (coins, a haunch,
## a rolled hide, bones, ore, a jar, a blade...: loot_items_look.gd, a model a
## shape, shared, built on workers; each item's two colours its own material -
## item_mesh / item_material; each hovering a hand over the ground, turning slowly,
## its rim glowing in its own colour - _float, loot_glow.gdshader) - its contents by
## what it was (contents_for):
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
## event log noting it; what doesn't fit stays in it. It never goes (the user's call,
## 2026-12-16: loot stays on the ground forever): every drop on a world is kept in the
## save (CosmosGame.extra "loot": world id -> [{at (planet-local), up, title, contents}])
## and laid down again where it lay whenever you come back to that world (_restore).
## (LAST / LAST_WRECK: no longer used.)
## It finds the dead itself (the creatures' and npcs' lists, a few times a
## second); Cosmos.creature_died / npc_died may call drop_for too (once a body).

const REACH := 2.3              # m: close enough to take it
const LAST := 240.0             # s it lies there
const LAST_WRECK := 900.0       # (a caravan's remains, robbed out of your sight)
const LOOT_CLASS := "res://scripts/world/life/cosmos_loot.gd"
const DEVICE_LOOK := "res://scripts/world/looks/device_look.gd"
const ITEMS_LOOK := "res://scripts/world/looks/loot_items_look.gd"
const GLOW_SHADER := "res://shaders/world/loot_glow.gdshader"
const HOVER := 0.32              # m over the ground each thing floats
const ITEM_SCALE := 2.0          # the things drawn twice their modelled size (2026-12-16, the user's call: seen better)
const BOB := 0.04                # m up and down
const SPIN := 0.6                # rad/s it turns
const FLOAT_NEAR := 160.0        # m: as far as it's drawn (SEEN) - all you can see turns and bobs (the user, 2026-12-17)
const SEEN := 160.0              # m: drawn within this (visibility_range_end)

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
		_fill()
		_restore()
		if cosmos:
			for list in [cosmos.get("creatures"), cosmos.get("npcs")]:
				if list == null:
					continue
				for x in list:
					if is_instance_valid(x) and x.get("dead") and not x.has_meta("loot_dropped"):
						drop_for(x)
	_pieces(delta)
	_float(delta)
	var i := 0
	while i < drops.size():   # (never timed out: gone only with its world - unloaded; kept in the save, laid again on return)
		if not is_instance_valid(drops[i]["node"]):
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
		var dl := pl.dir_local(d)
		at = pl.global_position + d * (pl.radius + maxf(pl.shape.height(dl), maxf(pl.shape.water_level(dl), 0.0)))   # (on the ground - a bird's fallen - or on the water: it floats, WaterTouch)
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	at += side * 0.5
	var g = body.get("goods")
	var big: bool = body.has_meta("goods") or (g is Dictionary and not (g as Dictionary).is_empty()) or not (body.get_meta("stolen", {}) as Dictionary).is_empty()
	return scatter(parent, at, up, title_of(body), contents_for(body, _rng), pl)


## `contents` lying at `at` (global) on `parent` (they move with it): each kind of thing as itself (a model of its
## own - _thing), a few round the spot (no more than THINGS of them shown).
const THINGS := 6
func drop(parent: Node3D, at: Vector3, up: Vector3, title: String, contents: Dictionary, last := LAST, size := 1.0, pl: CosmosPlanet = null) -> Dictionary:
	var root := Node3D.new()
	root.name = "Loot"
	parent.add_child(root)
	var f := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized().rotated(up, _rng.randf() * TAU)
	root.global_transform = Transform3D(Basis.looking_at(f, up).scaled(Vector3.ONE * size), at)
	var ids := contents.keys()
	var shown := mini(ids.size(), THINGS)
	for k in shown:
		var off := Vector3.ZERO
		if shown > 1:
			var a := TAU * k / shown
			off = Vector3(cos(a), 0.0, sin(a)) * 0.22 * ITEM_SCALE
		_thing(root, str(ids[k]), off)
	var e := {"node": root, "contents": contents, "title": title, "t": last, "pl": pl}
	if pl != null and is_instance_valid(pl):   # (kept in the save: it stays there for good)
		var lp: Vector3 = pl.to_local(at)
		var lu: Vector3 = (pl.global_basis.inverse() * up).normalized()
		var rec := {"at": [lp.x, lp.y, lp.z], "up": [lu.x, lu.y, lu.z], "title": title, "contents": contents, "size": size}
		records(pid_of(pl)).append(rec)
		e["rec"] = rec
	drops.append(e)
	return e


## The world's id (its record's - as the save keeps it).
static func pid_of(pl: CosmosPlanet) -> String:
	return str(pl.rec.get("id", pl.name))


## World `pid`'s loot in the save (CosmosGame.extra "loot"): [{at, up, title, contents, size}] - the live drops' own.
static func records(pid: String) -> Array:
	var all: Dictionary = CosmosGame.extra.get("loot", {})
	if not CosmosGame.extra.has("loot"):
		CosmosGame.extra["loot"] = all
	if not all.has(pid):
		all[pid] = []
	return all[pid]


## (A few times a second) The world you're on (or low over): its loot in the save laid down where it lay, once each time
## the world is loaded (meta "loot_shown": the world node it was laid on) - a few dozen a tick, the rest next. The live
## drops' places kept in their records (a piece that fell, rolled, was pulled toward you and dropped).
func _restore() -> void:
	for e in drops:
		if e.has("rec") and is_instance_valid(e["node"]) and is_instance_valid(e.get("pl")):
			var lp: Vector3 = (e["pl"] as Node3D).to_local((e["node"] as Node3D).global_position)
			(e["rec"] as Dictionary)["at"] = [lp.x, lp.y, lp.z]
	if cosmos == null or not cosmos.has_method("life_planet"):
		return
	var pl: CosmosPlanet = cosmos.life_planet()
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree():
		return
	var key := "%s|%d" % [pid_of(pl), pl.get_instance_id()]
	if str(get_meta("loot_shown", "")) == key:
		return
	var recs := records(pid_of(pl))
	var live: Array = []
	for e in drops:
		if e.has("rec"):
			live.append(e["rec"])
	var made := 0
	for rec: Dictionary in recs.duplicate():
		if live.any(func(r): return is_same(r, rec)):   # (by identity, not contents: two drops alike are two)
			continue
		var c: Dictionary = rec.get("contents", {})
		if c.is_empty():
			recs.erase(rec)
			continue
		if made >= 40:
			return   # (the rest next tick: the key not set yet)
		made += 1
		var a: Array = rec.get("at", [0, 0, 0])
		var u: Array = rec.get("up", [0, 1, 0])
		var up: Vector3 = (pl.global_basis * Vector3(float(u[0]), float(u[1]), float(u[2]))).normalized()
		var at: Vector3 = pl.to_global(Vector3(float(a[0]), float(a[1]), float(a[2])))
		var e := drop(pl, at, up, str(rec.get("title", "loot")), c, LAST, float(rec.get("size", 1.0)), null)   # (no new record: this one's)
		e["pl"] = pl
		e["rec"] = rec
		live.append(rec)
		if c.size() == 1:   # (a piece: it comes to you as it did)
			e["piece"] = true
			e["base_l"] = pl.to_local(at)
			e["vel"] = Vector3.ZERO
			e["up_l"] = (pl.global_basis.inverse() * up).normalized()
			e["full"] = false
	set_meta("loot_shown", key)


## Item `id` as a thing lying on `root` at `off` (root's space): its shape's model (filled in once its worker has made
## it - _fill), its own colours.
func _thing(root: Node3D, id: String, off: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Thing"
	var shape := str((load(ITEMS_LOOK) as GDScript).call("shape_of", id))
	var dev := str((load(DEVICE_LOOK) as GDScript).call("shape_of", id))   # (a device, a part: the model its icon's taken of)
	if dev != "":
		shape = "dev:" + dev
	mi.set_meta("loot_shape", shape)
	mi.mesh = item_mesh(shape)
	mi.material_override = item_material(id)
	mi.material_overlay = glow_material()   # (its outline glowing in its kind's colour)
	mi.set_meta("loot_id", id)
	mi.set_instance_shader_parameter("glow_color", (load(ITEMS_LOOK) as GDScript).call("glow_of", id))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEEN
	root.add_child(mi)
	mi.set_meta("float_at", off)
	mi.set_meta("float_phase", _rng.randf() * TAU)
	mi.transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * ITEM_SCALE), off + Vector3.UP * HOVER)
	return mi



## (Each frame) The things near you hovering over the ground, bobbing, turning slowly (_thing's metas: where it lies,
## its own beat).
func _float(delta: float) -> void:
	var f: Node3D = null
	if cosmos and cosmos.has_method("focus"):
		f = cosmos.focus()
	elif cosmos and cosmos.get("walker") is Node3D:
		f = cosmos.get("walker")
	var t := Time.get_ticks_msec() * 0.001
	for e in drops:
		var n: Variant = e["node"]
		if not is_instance_valid(n):
			continue
		if f != null and (n as Node3D).global_position.distance_squared_to(f.global_position) > FLOAT_NEAR * FLOAT_NEAR:
			continue
		for c in (n as Node).get_children():
			if not c.has_meta("float_at"):
				continue
			var mi := c as Node3D
			mi.rotation.y = wrapf(mi.rotation.y + SPIN * delta, -PI, PI)
			mi.position = (c.get_meta("float_at") as Vector3) + Vector3.UP * (HOVER + sin(t * 1.7 + float(c.get_meta("float_phase"))) * BOB)


## The glow's material (one for every thing: its colour an instance uniform).
static func glow_material() -> ShaderMaterial:
	if Engine.has_meta("loot_glow_mat"):
		return Engine.get_meta("loot_glow_mat")
	var m := ShaderMaterial.new()
	m.shader = load(GLOW_SHADER)
	Engine.set_meta("loot_glow_mat", m)
	return m


## (A few times a second) The things lying whose model wasn't made yet, given it once it is.
func _fill() -> void:
	for e in drops:
		var n: Variant = e["node"]
		if not is_instance_valid(n):
			continue
		var ids: Array = (e["contents"] as Dictionary).keys()
		var k := 0
		for c in (n as Node).get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh == null and c.has_meta("loot_shape"):
				(c as MeshInstance3D).mesh = item_mesh(str(c.get_meta("loot_shape")))
			if c is MeshInstance3D and c.has_meta("loot_shape") and not c.has_meta("float_at"):   # (laid before things floated: made to)
				var mi := c as MeshInstance3D
				mi.set_meta("float_at", mi.position)
				mi.set_meta("float_phase", _rng.randf() * TAU)
				mi.material_overlay = glow_material()
				mi.set_meta("loot_id", str(ids[mini(k, ids.size() - 1)]) if not ids.is_empty() else "")
			if c is MeshInstance3D and c.has_meta("loot_shape"):   # (twice the size now; its outline in its kind's colour)
				var mi2 := c as MeshInstance3D
				if absf(mi2.scale.x - ITEM_SCALE) > 0.01:
					mi2.scale = Vector3.ONE * ITEM_SCALE
					mi2.set_meta("float_at", (mi2.get_meta("float_at") as Vector3) * ITEM_SCALE)
				var hh := mi2.get_node_or_null("Halo")   # (a halo, made before the outline: gone)
				if hh:
					hh.free()
				if not mi2.has_meta("glow_kind"):   # (its outline in its kind's colour)
					var lid := str(mi2.get_meta("loot_id", str(ids[mini(k, ids.size() - 1)]) if not ids.is_empty() else ""))
					mi2.set_meta("glow_kind", true)
					mi2.set_instance_shader_parameter("glow_color", (load(ITEMS_LOOK) as GDScript).call("glow_of", lid))
			k += 1


## The loot of the dead as pieces (one a kind of thing in it): each the thing itself (_thing - its own model), popped out
## of the body to fall round it; you near (MAGNET_R), each with room for
## it in your inventory flies to you and is yours at a touch (COLLECT_R) - the event log noting it. Left lying: still
## looted by hand (near / take), gone after LAST s. Returns the first piece's entry.
const MAGNET_R := 3.5           # m: near enough that it flies to you (halved 2026-12-16, the user's call)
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
		var e := drop(parent, at, up, title, {id: n}, LAST, 1.0, pl)
		var node: Node3D = e["node"]
		node.name = "LootPiece"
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
	var w: Node3D = cosmos.get("walker") if cosmos and is_instance_valid(cosmos.get("walker")) else null
	var here: bool = w != null and is_instance_valid(w) and w.get("deck") == null and not w.get("downed")
	var chest: Vector3 = (w.global_position + w.up() * 0.9) if here and w.has_method("up") else Vector3.INF
	for e in drops.duplicate():
		if not is_instance_valid(e["node"]):
			continue
		if not e.get("piece", false):   # (a bundle - your own gear where you fell, a caravan's remains: yours as you come to it, no click - 2026-12-22, the user's call)
			var by: bool = here and (e["node"] as Node3D).global_position.distance_to(w.global_position) < MAGNET_R
			if not by:
				e["tried"] = false
			elif not e.get("tried", false) and _room(e):
				e["tried"] = true   # (what doesn't fit stays in it: tried again once you've been away)
				give(e, true)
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
	var w: Node3D = cosmos.get("walker") if cosmos and is_instance_valid(cosmos.get("walker")) else null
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
		if e.has("rec") and is_instance_valid(e.get("pl")):
			var recs := records(pid_of(e["pl"]))
			for k in recs.size():   # (taken: gone from the save too - this record, by identity)
				if is_same(recs[k], e["rec"]):
					recs.remove_at(k)
					break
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
	var am: Dictionary = load("res://scripts/sim/ammo.gd").npc_loot(body)   # (the rounds it didn't fire)
	for id in am:
		add.call(str(id), int(am[id]))
	if int(body.get_meta("medkits", 0)) > 0:   # (the medkits it didn't use - npc_medic)
		add.call("field_medkit", int(body.get_meta("medkits")))
		body.set_meta("medkits", 0)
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
		# (their own drachmas: someone of People carries their purse - a pirate all of it, anyone else a part of their
		# savings; the nameless their role's handful below. The user: "each npc carries a certain amount of dracmas")
		var pid := str(body.get_meta("person", ""))
		var purse := -1
		if pid != "" and Engine.get_main_loop().root.has_node("People"):
			var p: Dictionary = People.person(pid)
			if not p.is_empty() and p.has("money"):
				var m := maxi(0, int(p["money"]))
				purse = m if role in ["pirate", "raider"] else mini(m, maxi(5, roundi(m * rng.randf_range(0.1, 0.3))))
				p["money"] = m - purse   # (taken off the body: not theirs to drop twice)
				add.call("credits", purse)
		match role:
			"pirate", "raider":
				if purse < 0:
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
				if purse < 0:
					add.call("credits", rng.randi_range(10, 60))
				if weapon == "rifle":
					add.call("rifle_charges", rng.randi_range(1, 2))
				elif weapon == "bow":
					add.call("capacitors", 1)
				if rng.randf() < 0.15:
					add.call("bronze_shields", 1)
			"trader":
				if purse < 0:
					add.call("credits", rng.randi_range(40, 160))
			"courier":
				if purse < 0:
					add.call("credits", rng.randi_range(20, 80))
				add.call("papyrus", 1)
				if rng.randf() < 0.3:
					add.call("star_maps", 1)
			"pilgrim":
				if purse < 0:
					add.call("credits", rng.randi_range(5, 30))
				add.call("incense", rng.randi_range(1, 2))
				if rng.randf() < 0.25:
					add.call("statuettes", 1)
			_:
				if purse < 0:
					add.call("credits", rng.randi_range(15, 90))
				if rng.randf() < 0.4:
					add.call(["wine", "olive_oil", "figs", "honey"][rng.randi() % 4], 1)
	load("res://scripts/sim/ammo.gd").with_guns(out, rng)   # (a gun it leaves: its ammunition with it)
	for id in out.keys():   # (only what the catalogue knows)
		if id != "credits" and not Items.exists(id):
			out.erase(id)
	if out.is_empty():
		out["credits"] = rng.randi_range(5, 25)
	return out


# --- Its look ------------------------------------------------------------------------------

## A shape's model (loot_items_look.gd's SHAPES; shared): built on a worker the first time it's asked for - null till
## it's in (_fill gives it then). Engine meta "loot_item_meshes": shape -> {job} / {mesh}.
static func item_mesh(shape: String) -> Mesh:
	if shape.begins_with("dev:"):
		return load("res://scripts/ui/item_render.gd").call("device_mesh", shape.substr(4))
	var all: Dictionary = Engine.get_meta("loot_item_meshes") if Engine.has_meta("loot_item_meshes") else {}
	if not Engine.has_meta("loot_item_meshes"):
		Engine.set_meta("loot_item_meshes", all)
	var st: Dictionary = all.get(shape, {})
	if st.has("mesh"):
		return st["mesh"]
	var ECB: GDScript = load("res://scripts/world/ecurve/ec_build.gd")
	if not st.has("job"):
		st["job"] = ECB.call("build", load(ITEMS_LOOK), 1, {"shape": shape}, {}, {"asset": "loot_items", "threads": false})
		all[shape] = st
		return null
	if not ECB.call("done", st["job"]):
		return null
	var job: Dictionary = st["job"]
	st["mesh"] = (job["result"] as Dictionary).get("body") if str(job["state"]) == "done" else null
	if st["mesh"] == null:
		push_error("CosmosLoot: the %s didn't build: %s" % [shape, job["error"]])
		st["mesh"] = BoxMesh.new()
		(st["mesh"] as BoxMesh).size = Vector3(0.15, 0.1, 0.15)
	st.erase("job")
	return st["mesh"]


## (The title - CosmosWarm; tests) Every shape's model started on the workers, so none is made when the first body
## falls.
static func warm_items() -> void:
	Engine.set_meta("loot_looks", [load(DEVICE_LOOK), load(ITEMS_LOOK)])   # (their scripts kept: let go between two bodies, each
	# load() read and compiled them again - 30 ms as a dungeon's dead dropped its things)
	for sh: String in (load(ITEMS_LOOK) as GDScript).get("SHAPES"):
		item_mesh(sh)


## Item `id`'s material (one an item, shared): the ECurve materials' shader, its palette's main and accent the item's
## two colours (its picture's - loot_items_look.colours_of), the rest the Minoans' (gold, steel); clean (no wear).
static func item_material(id: String) -> ShaderMaterial:
	var all: Dictionary = Engine.get_meta("loot_item_mats") if Engine.has_meta("loot_item_mats") else {}
	if not Engine.has_meta("loot_item_mats"):
		Engine.set_meta("loot_item_mats", all)
	if all.has(id):
		return all[id]
	var by: GDScript = load(DEVICE_LOOK if str((load(DEVICE_LOOK) as GDScript).call("shape_of", id)) != "" else ITEMS_LOOK)
	var cs: Array = by.call("colours_of", id)
	var m: ShaderMaterial = load("res://scripts/world/ecurve/ec_materials.gd").call("make_palette", "minoa", "hull")
	m.set_shader_parameter("p_main", cs[0])
	m.set_shader_parameter("p_accent", cs[1])
	m.set_shader_parameter("wear", 0.0)
	all[id] = m
	return m
