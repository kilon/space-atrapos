class_name CompassIcons
## The compass bar's icons (CosmosHud): one for each kind of thing it marks - in space the star, a
## world, a moon, a gas giant, a station, a jump gate, a trader, a pirate, a monster, a lair, your
## ship; on foot a village, a city, a cave, a dungeon, a pirate camp, ore, a vein, a creature, the
## package's destination. The maps' own marks (MapIcons.glyph - one drawing a kind, wherever it shows)
## in white (tinted when drawn: the theme's orange, hostile red, ore gold), each in a square of one
## atlas CELL points a side - drawn once into a small viewport (make()) at PX pixels a point, so a mark
## is sharp on a 4K screen too; then each mark is one draw_texture_rect_region (cell() is its square in
## the atlas, in pixels; it's drawn CELL points wide).

const CELL := 20
const KINDS := ["star", "planet", "moon", "gas", "station", "gate", "trader", "pirate", "monster", "lair",
	"ship", "village", "city", "cave", "dungeon", "camp", "ore", "vein", "creature", "package", "port", "rock"]
const COLS := 7
const PX := 2   # pixels painted per point (a 4K screen's two)


## The atlas: a viewport drawn once (kept under `parent`); its texture.
static func make(parent: Node) -> Texture2D:
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.size = Vector2i(CELL * COLS, CELL * ceili(KINDS.size() / float(COLS))) * PX
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	var c := Control.new()
	c.size = Vector2(vp.size)
	c.draw.connect(func():
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(PX, PX))
		for i in KINDS.size():
			paint(c, KINDS[i], cell(i).get_center() / PX))
	vp.add_child(c)
	parent.add_child(vp)
	return vp.get_texture()


## Where kind number i sits in the atlas (in its pixels).
static func cell(i: int) -> Rect2:
	return Rect2((i % COLS) * CELL * PX, (i / COLS) * CELL * PX, CELL * PX, CELL * PX)


static func index(kind: String) -> int:
	var i := KINDS.find(kind)
	return i if i >= 0 else KINDS.size() - 1


## One icon round `p` (about 8 px from its middle to its edge): MapIcons' mark for the kind, in white.
static func paint(ci: CanvasItem, kind: String, p: Vector2) -> void:
	MapIcons.glyph(ci, p, 8.0, Color.WHITE, kind)
