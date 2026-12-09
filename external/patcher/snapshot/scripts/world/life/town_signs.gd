extends Node
## The towns' signposts: a post and a board by every service building's door - the logistics house, the ore buyer
## and the local pilot by the landing field, the mayor's hall, the guardhouse, the market hall, the shrine, the
## storehouse, the palace - its name on both faces, in the town's look (the building shader's slots: a wooden post,
## the trim's frame, a painted panel). Made only near you: a town's signs when you come within NEAR of it (all at
## once - a handful of boxes and labels), let go when you leave. Each a child of its town (its node "Signs"), so it
## moves with it. One node, a child of the Cosmos (made by Cosmos._towns_tick - after a hot reload too); no class
## name (loaded by path).

const NEAR := 160.0           # (m past a town's edge: its signs made)
const PICK_EVERY := 0.5       # (s: which towns are near, looked at this often)
const VERSION := 3            # (a town's signs made by an older version of this: made again - 3: a city's temple's)
const BOARD_W := 1.7          # m: the board
const BOARD_H := 0.62
const TOP := 2.35             # m: the board's top over the ground
const SEE := 90.0             # m: the signs drawn this near
const TEXT := Color(1.0, 0.86, 0.55)   # (the letters: gilt)
## The services' names on their boards.
const NAMES := {"palace": "Palace", "shrine": "Shrine", "store": "Storehouse", "logistics": "Logistics house",
	"vendor": "Ore buyer", "pilot": "Local pilot", "hall": "Mayor's hall", "guard": "Guardhouse", "market": "Market hall"}

static var _meshes := {}      # empire -> the signpost's ArrayMesh (shared)

var cosmos: Node = null
var _t := 0.0


static func of(c: Node) -> Node:
	var n := c.get_node_or_null("TownSigns")
	if n == null:
		n = load("res://scripts/world/life/town_signs.gd").new()
		n.name = "TownSigns"
		n.cosmos = c
		c.add_child(n)
	return n


func _process(dt: float) -> void:
	if cosmos == null or not is_instance_valid(cosmos):
		return
	var todo: Array = get_meta("todo", [])   # (a town's signs put up two a frame: all at once was a 19 ms frame)
	if not todo.is_empty():
		for i in 2:
			if todo.is_empty():
				break
			var it: Array = todo.pop_front()
			var hd: Node3D = it[0]
			if is_instance_valid(hd):
				hd.add_child(_sign(str(it[1]), it[2], it[3], str(it[4])))
		return
	_t -= dt
	if _t > 0.0:
		return
	_t = PICK_EVERY
	var f: Variant = _focus()
	var towns: Dictionary = cosmos.get("_towns") if cosmos.get("_towns") != null else {}
	var made := false
	for pl in towns:
		for t in towns[pl]:
			if t == null or not is_instance_valid(t) or not t.built:
				continue
			var holder := t.get_node_or_null("Signs") as Node3D
			var near := false
			if f != null:
				var lf: Vector3 = t.to_local(f)
				var r := float(t.site.get("r", 100.0))
				near = absf(lf.x) < r + NEAR and absf(lf.z) < r + NEAR and absf(lf.y) < 150.0
			if not near:
				if holder:
					holder.queue_free()   # (far from this town: its signs let go)
				continue
			if holder and int(holder.get_meta("v", 0)) == VERSION:
				continue
			if made:
				continue   # (one town's signs a look - no hitch)
			if holder:
				holder.name = "SignsOld"
				holder.queue_free()
			_put_up_staged(t)
			made = true


## Town `t`'s signs put up (its node "Signs").
static func put_up(t: Node3D) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Signs"
	holder.set_meta("v", VERSION)
	var emp := str(t.site.get("empire", ""))
	for s: Array in signs_of(t):
		holder.add_child(_sign(str(s[0]), s[1], s[2], emp))
	t.add_child(holder)
	return holder


## (Each frame) Town `t`'s signs: its holder now, the signs two a frame (meta "todo").
func _put_up_staged(t: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "Signs"
	holder.set_meta("v", VERSION)
	var emp := str(t.site.get("empire", ""))
	t.add_child(holder)
	var todo: Array = get_meta("todo", [])
	for s: Array in signs_of(t):
		todo.append([holder, s[0], s[1], s[2], emp])
	set_meta("todo", todo)


## Where town `t`'s signs stand: [[name, at (town-local, on the ground), out (the way its board faces)]].
static func signs_of(t: Node) -> Array:
	var out: Array = []
	var kind := str(t.site.get("kind", "village"))
	var lay := CosmosTown.layout(kind)
	var doors: Array = t.doors
	# The palace, the shrine, the storehouse: beside their doorways (the nearest to each).
	var main := [["store", lay["store"], 25.0], ["shrine", lay["shrine"], 25.0]]
	if kind == "city":
		main.push_front(["palace", Vector3.ZERO, 45.0])
	for m: Array in main:
		var d := _door_near(doors, m[1], m[2])
		if not d.is_empty():
			out.append(_beside(NAMES[m[0]], d))
	# A city's logistics house: by its door on the field's side (+x - CosmosTown.Builder.logistics), and the ore buyer's
	# and the local pilot's houses on the field's corners (CosmosSandbox.OFFICES).
	if lay.has("logistics"):
		var c: Vector3 = lay["logistics"]
		out.append(_beside(NAMES["logistics"], [Vector3(c.x + 8.0, 0.0, c.z - 2.0), Vector3.RIGHT, 1.0]))
		for o: Array in CosmosSandbox.OFFICES:   # (their own houses: by their doors)
			var mid := ((o[1] as Vector2) + (o[2] as Vector2)) * 0.5
			var d := _door_near(doors, Vector3(mid.x, 0, mid.y), 8.0)
			if not d.is_empty() and NAMES.has(o[0]):
				out.append(_beside(NAMES[o[0]], d))
	# Its civic buildings: before their fronts, by a corner (out of their porches' way).
	for e: Dictionary in load("res://scripts/world/life/town_civic.gd").of(t):
		if not NAMES.has(str(e.get("role", ""))) or not e.has("o"):
			continue
		var w := int(e["nl"]) * 4.0
		var at: Vector3 = (e["o"] as Vector3) + (e["rt"] as Vector3) * (w * 0.5 - 1.1) - (e["in"] as Vector3) * (float(e["porch"]) + 0.7)
		out.append([NAMES[e["role"]], Vector3(at.x, 0.0, at.z), -(e["in"] as Vector3)])
	var tt: GDScript = load("res://scripts/world/life/town_temple.gd")
	for e: Dictionary in tt.of(t):   # (a city's temple: before its steps, off to one side - its god's name)
		out.append([tt.sign_name(str(t.site.get("empire", ""))), tt.at(e, 8.2, -0.3), -(e["in"] as Vector3)])
	return out


## The doorway nearest `p` (within `reach` m), or [].
static func _door_near(doors: Array, p: Vector3, reach: float) -> Array:
	var best: Array = []
	var bd := reach
	for d: Array in doors:
		var dd := Vector2((d[0] as Vector3).x - p.x, (d[0] as Vector3).z - p.z).length()
		if dd < bd:
			bd = dd
			best = d
	return best


## A sign beside doorway `d` ([threshold, out, size]): a step out from its wall, to its right, facing out.
static func _beside(text: String, d: Array) -> Array:
	var o: Vector3 = (d[1] as Vector3).normalized()
	var k := float(d[2]) if d.size() > 2 else 1.0
	var side := Vector3.UP.cross(o).normalized()
	var at: Vector3 = (d[0] as Vector3) + o * 1.6 - side * (BuildKit.DOOR_W * 0.5 * k + 1.3)
	return [text, at, o]


## One signpost: its mesh (shared) and its name on both faces of its board.
static func _sign(text: String, at: Vector3, out: Vector3, emp: String) -> Node3D:
	var p := Node3D.new()
	p.name = text.replace("'", "").replace(" ", "")
	var z := out.normalized()
	p.basis = Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z)
	p.position = at
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_of(emp)
	mi.material_override = CosmosTown.material(emp)
	mi.visibility_range_end = SEE
	p.add_child(mi)
	var font: Font = NeonTheme.heavy_font()
	var px := 0.0045
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	if wide * px > BOARD_W - 0.3:
		px = (BOARD_W - 0.3) / wide   # (a long name: smaller letters, inside the board)
	for face in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text
		l.font = font
		l.font_size = 64
		l.outline_size = 0
		l.pixel_size = px
		l.modulate = TEXT
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(0, TOP - BOARD_H * 0.5, 0.062 * face)
		l.rotation.y = 0.0 if face > 0.0 else PI
		l.visibility_range_end = SEE * 0.6
		p.add_child(l)
	return p


## The signpost's mesh in `emp`'s look (made once, shared): two posts, the board's frame, a painted panel on each face,
## caps on the posts.
static func mesh_of(emp: String) -> ArrayMesh:
	if _meshes.has(emp):
		return _meshes[emp]
	var b := CosmosTown.Builder.new()
	b.emp = emp
	var hw := BOARD_W * 0.5
	var bot := TOP - BOARD_H
	for sx in [-1.0, 1.0]:
		var x: float = sx * (hw - 0.12)
		b.box(Vector3(x - 0.06, 0.0, -0.06), Vector3(x + 0.06, TOP + 0.12, 0.06), CosmosTown.WOOD, false)
		b.box(Vector3(x - 0.085, TOP + 0.12, -0.085), Vector3(x + 0.085, TOP + 0.18, 0.085), CosmosTown.TRIM, false)
	b.box(Vector3(-hw, bot, -0.045), Vector3(hw, TOP, 0.045), CosmosTown.TRIM, false)   # (its frame)
	b.box(Vector3(-hw + 0.06, bot + 0.06, -0.055), Vector3(hw - 0.06, TOP - 0.06, 0.055), CosmosTown.RED, false)   # (its panels)
	var m := b.mesh()
	_meshes[emp] = m
	return m


## Where you are (the walker on foot, else the ship / the camera) - null when there's nothing.
func _focus() -> Variant:
	if cosmos.has_method("focus"):
		var n = cosmos.focus()
		if n is Node3D and is_instance_valid(n):
			return (n as Node3D).global_position
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	return cam.global_position if cam else null
