extends Control
## The planet map's plan of the Labyrinth (PlanetMapPage makes it, over its globe's corner): only what you've seen of
## it - its places and the ways between them, charted as you walk it (LabyrinthWalk: CosmosGame.extra
## "labyrinth_seen") - the rest dark: the fog of war over its plan. Its doorway, its treasure rooms (their chests: gold
## while shut), the hall at its heart (red, once seen), you in it (your heading). Shown while its mark is picked or
## you're in it. A script of its own, no class name: loaded by path.

const SIZE := Vector2(380, 412)
const PAD := 16.0
const HEAD := 40.0
const STONE := Color(0.62, 0.56, 0.48)
const WAY := Color(0.45, 0.4, 0.34)
const HALL := Color(0.85, 0.3, 0.24)
const GOLD := Color(1.0, 0.8, 0.3)

var site := {}                  # its site (CosmosCaves.dungeons_of's): its seed, its "dungeon" (frame, door_at)
var seen: Array = []            # Vector2i places seen
var you := Vector3.INF          # you in it (dungeon-local), or INF
var facing := Vector3.ZERO      # your way (dungeon-local)
var opened: Array = []          # its treasure chests opened (bools)
var _L := {}
var _seed := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE


## Shows `s`'s plan as you know it.
func show_site(s: Dictionary, seen_cells: Array, at: Vector3, dir: Vector3, chests_open: Array) -> void:
	site = s
	if int(s.get("seed", -1)) != _seed:
		_seed = int(s.get("seed", -1))
		_L = CosmosDungeon.layout(_seed, true)
	seen = seen_cells
	you = at
	facing = dir
	opened = chests_open
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03, 0.88))
	draw_rect(Rect2(Vector2.ZERO, size), NeonTheme.HEAD * Color(1, 1, 1, 0.6), false, 2.0)
	var font := get_theme_default_font()
	var n := CosmosDungeon.MAZE
	draw_string(font, Vector2(PAD, 26), "THE LABYRINTH", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, NeonTheme.HEAD)
	var all_n: int = (_L["rects"] as Dictionary).size() if not _L.is_empty() else n * n   # (its places: the hall's block one)
	draw_string(font, Vector2(size.x - PAD - 150, 26), "%d of %d charted" % [seen.size(), all_n], HORIZONTAL_ALIGNMENT_RIGHT, 150, 14, UI.TEXT_DIM)
	if _L.is_empty():
		return
	var W: float = _L["w"]
	var box := Rect2(Vector2(PAD, HEAD), Vector2(size.x - PAD * 2.0, size.y - HEAD - PAD))
	var k := minf(box.size.x, box.size.y) / W
	var o := box.position + (box.size - Vector2(W, W) * k) * 0.5
	var at := func(p: Vector2) -> Vector2: return o + p * k
	var known := {}
	for c in seen:
		known[c] = true
	var rects: Dictionary = _L["rects"]
	var parent: Dictionary = _L["parent"]
	var gap := CosmosDungeon.MAZE_GAP
	# The ways between places: from each seen place on (where they lead, if not where to).
	for c in parent:
		var p: Vector2i = parent[c]
		if not known.has(c) and not known.has(p):
			continue
		var a: Vector2 = (rects[c] as Rect2).get_center()
		var b: Vector2 = (rects[p] as Rect2).get_center()
		var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y))
		var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
		var r := Rect2(lo - Vector2(gap, gap) * 0.5, hi - lo + Vector2(gap, gap))
		draw_rect(Rect2(at.call(r.position), r.size * k), WAY)
	var loot: Array = _L.get("loot", [])
	for c in known:
		if not rects.has(c):
			continue
		var r: Rect2 = rects[c]
		var col := HALL if c == _L["hall"] else STONE
		draw_rect(Rect2(at.call(r.position), r.size * k), col)
		var i := loot.find(c)
		if i >= 0:   # (a treasure room: its chest - gold while shut)
			var shut: bool = i >= opened.size() or not opened[i]
			draw_rect(Rect2(at.call(r.position), r.size * k), GOLD, false, 2.0)
			draw_circle(at.call(r.get_center()), 4.0, GOLD if shut else UI.TEXT_DIM)
	# Its doorway: an arrow in from the west.
	var d: Vector3 = _L["door"]
	var dp: Vector2 = at.call(Vector2(d.x, d.z))
	draw_colored_polygon(PackedVector2Array([dp + Vector2(2, 0), dp + Vector2(-10, -7), dp + Vector2(-10, 7)]), GOLD)
	if you != Vector3.INF:
		var yp: Vector2 = at.call(Vector2(you.x, you.z))
		draw_circle(yp, 5.0, Color.WHITE)
		var f := Vector2(facing.x, facing.z)
		if f.length() > 0.1:
			draw_line(yp, yp + f.normalized() * 14.0, Color.WHITE, 2.0)
