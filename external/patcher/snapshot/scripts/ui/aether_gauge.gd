extends Control
## The aether gauge (the HUD's, made by spell_caster.gd): a slim bar over the toolbar, on foot, once you know a
## spell - the aether your spells draw on (spell_caster.gd: AETHER_MAX, back by itself), its number to its left.
## In the GUI palette (NeonTheme), in the arcana's blue.
## No class_name (loaded by path: hot-reloaded).

const COL := Color(0.45, 0.72, 1.0)
const BAR_H := 8.0
const GAP := 6.0

var _shown := -1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_TOP_LEFT)


func _caster() -> Node:
	var c = get_meta("caster", null)
	return c if c != null and is_instance_valid(c) else null


## Shown on foot, with the automaton's bar up and a spell learned.
func _wanted(c: Node) -> bool:
	var hud := get_parent()
	var tb: Control = hud.get("toolbar") if hud else null
	if c == null or tb == null or not tb.is_visible_in_tree() or not bool(tb.get("foot")):
		return false
	var data: Object = CosmosGame.data
	if data == null:
		return false
	var st = data.get("skills")
	if not st is Dictionary or not st.get("ranks") is Dictionary:
		return false
	for id in c.CASTABLE:
		if int(st["ranks"].get(id, 0)) > 0:
			return true
	return false


func _process(_delta: float) -> void:
	var c := _caster()
	var want := _wanted(c)
	if visible != want:
		visible = want
	if not want:
		return
	var tb: Control = get_parent().get("toolbar")
	var r := tb.get_global_rect()
	var label_w := _label_w()
	position = Vector2(r.position.x - label_w - GAP, r.position.y - BAR_H - GAP - 2.0)
	size = Vector2(r.size.x + label_w + GAP, BAR_H + 4.0)
	var v := float(c.aether)
	if absf(v - _shown) > 0.05:
		_shown = v
		queue_redraw()


## Room for its words at their widest ("AETHER 100") at the HUD's text size.
func _label_w() -> float:
	return NeonTheme.heavy_font().get_string_size("AETHER 100", HORIZONTAL_ALIGNMENT_LEFT, -1, Settings.fs("hud", 15)).x + 4.0


func _draw() -> void:
	var c := _caster()
	if c == null:
		return
	var font := NeonTheme.heavy_font()
	var fs := Settings.fs("hud", 15)
	var label_w := _label_w()
	var bar := Rect2(Vector2(label_w + GAP, 2.0), Vector2(size.x - label_w - GAP, BAR_H))
	var k := clampf(float(c.aether) / float(c.AETHER_MAX), 0.0, 1.0)
	draw_rect(bar.grow(2.0), Color(NeonTheme.BG, 0.85))
	draw_rect(bar, Color(COL.darkened(0.7), 0.9))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), COL)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, 2.0)), COL.lightened(0.5))
	draw_rect(bar.grow(2.0), Color(COL, 0.55), false, 1.0)
	var txt := "AETHER %d" % roundi(float(c.aether))
	var base := Vector2(0, bar.position.y + BAR_H * 0.5 + fs * 0.36)
	draw_string_outline(font, base, txt, HORIZONTAL_ALIGNMENT_RIGHT, label_w, fs, 4, Color(0, 0, 0, 0.9))
	draw_string(font, base, txt, HORIZONTAL_ALIGNMENT_RIGHT, label_w, fs, COL.lightened(0.3))
