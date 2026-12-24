extends Control
## The loading screen - one for all: the game's start (boot_veil.gd), a new game, Continue, a save (LoadVeil). A picture
## taken in the game fills it (load_backdrop.gd); over it, all drawn here: lower left what's loading and where it leaves
## you; on the right each step (load_steps.gd) - done with its time, the one at work with its count and what it's on, those
## to come; along the bottom the bar, marked where each step ends, with the percentage, the time gone and the time left;
## under it a tip. One Control's _draw, so it costs next to nothing beside the loading. No class name: load by path.

const STEPS := preload("res://scripts/core/load_steps.gd")
const EDGE := 64.0
const ROW := 34.0
const LIST_W := 560.0

var title := "Loading"
var under := ""           # the line under it: the save's date, ship, purse
var splash := false       # (tools/boot_splash.gd: the start's first moment - no picture, tip or clock)
var _bd: Control
var _bar := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP   # (no clicks through while it loads)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bd = load("res://scripts/ui/load_backdrop.gd").new()
	_bd.name = "Backdrop"
	_bd.show_behind_parent = true
	_bd.set("still", splash)
	add_child(_bd)


## Where you're bound: a picture of that world first.
func set_place(system_id: String, planet_id: String) -> void:
	_bd.call("set_place", system_id, planet_id)


func _process(delta: float) -> void:
	_bar = maxf(_bar, move_toward(_bar, STEPS.share(), maxf(delta, 0.016) * 1.5))
	queue_redraw()


## What it's on, in a line (also for the tools that time a load).
static func now_text() -> String:
	for r: Dictionary in STEPS.rows():
		if r["state"] == "now":
			return "%s%s" % [r["title"], ("  ·  " + _detail(r)) if _detail(r) != "" else ""]
	return ""


static func _detail(r: Dictionary) -> String:
	var bits: Array = []
	if int(r["total"]) > 0:
		bits.append("%d / %d" % [mini(int(r["done"]), int(r["total"])), int(r["total"])])
	if str(r["what"]) != "":
		bits.append(str(r["what"]))
	return "  ·  ".join(bits)


func _draw() -> void:
	var body := NeonTheme.body_font()
	var bold := NeonTheme.heavy_font()
	var amber := NeonTheme.CYAN
	var dim := Color(NeonTheme.TEXT, 0.6)
	var w := size.x
	var h := size.y
	var rows := STEPS.rows()

	# The bar.
	var bar := Rect2(EDGE, h - 112.0, w - EDGE * 2.0, 6.0)
	draw_rect(bar, Color(amber, 0.18))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _bar, bar.size.y)), amber)
	for r: Dictionary in rows:   # (where each step ends)
		var x := bar.position.x + bar.size.x * float(r["ends"])
		if float(r["ends"]) < 0.999:
			draw_rect(Rect2(x - 1.0, bar.position.y - 3.0, 2.0, bar.size.y + 6.0), Color(NeonTheme.PINK, 0.9) if _bar >= float(r["ends"]) else Color(amber, 0.45))
	var head := Vector2(bar.position.x + bar.size.x * _bar, bar.position.y)
	draw_rect(Rect2(head.x - 2.0, head.y - 6.0, 4.0, bar.size.y + 12.0), NeonTheme.PINK)

	# Over it: what it's on - and how far, how long.
	draw_string(body, Vector2(EDGE, bar.position.y - 20.0), now_text(), HORIZONTAL_ALIGNMENT_LEFT, w - EDGE * 2.0 - 420.0, 20, NeonTheme.TEXT)
	var pc := "%d%%" % int(_bar * 100.0)
	var pw := bold.get_string_size(pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(bold, Vector2(w - EDGE - pw, bar.position.y - 18.0), pc, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, amber)
	var s := STEPS.left()
	var clock := "%.1f s" % STEPS.elapsed()
	if _bar < 0.995:
		clock += "  ·  %s" % ("about %d s left" % ceili(s) if s > 1.0 else "nearly there")
	var cw := body.get_string_size(clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	if not splash:
		draw_string(body, Vector2(w - EDGE - pw - 24.0 - cw, bar.position.y - 20.0), clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, dim)

	# Under it: a tip.
	var tip := str(_bd.get("tip")) if is_instance_valid(_bd) and not splash else ""
	if tip != "":
		draw_multiline_string(body, Vector2(EDGE, bar.end.y + 34.0), tip, HORIZONTAL_ALIGNMENT_LEFT, w - EDGE * 2.0, 18, 2, dim)

	# What's loading.
	var y := bar.position.y - 100.0
	if under != "":
		draw_string(body, Vector2(EDGE, y), under, HORIZONTAL_ALIGNMENT_LEFT, w - EDGE * 3.0 - LIST_W, 20, Color(NeonTheme.TEXT, 0.85))
		y -= 38.0
	draw_string(bold, Vector2(EDGE - 2.0, y), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w - EDGE * 3.0 - LIST_W, 56, NeonTheme.PINK)
	draw_rect(Rect2(EDGE, y - 66.0, 72.0, 4.0), amber)

	# The picture's place, up in the corner.
	var place := str(_bd.get("place")) if is_instance_valid(_bd) else ""
	if place != "":
		draw_string(bold, Vector2(EDGE, 74.0), place.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(NeonTheme.PINK, 0.9))
		draw_multiline_string(body, Vector2(EDGE, 102.0), str(_bd.get("line")), HORIZONTAL_ALIGNMENT_LEFT, 620.0, 17, 3, Color(NeonTheme.TEXT, 0.75))

	# The steps.
	if rows.is_empty():
		return
	var ph := rows.size() * ROW + 34.0
	var box := Rect2(w - EDGE - LIST_W, bar.position.y - 84.0 - ph, LIST_W, ph)
	draw_rect(box, Color(NeonTheme.BG, 0.45))   # (see-through: the picture behind it)
	draw_rect(Rect2(box.position, Vector2(3.0, box.size.y)), Color(amber, 0.8))
	y = box.position.y + 17.0
	for r: Dictionary in rows:
		var mid := Vector2(box.position.x + 28.0, y + ROW * 0.5)
		var base := mid.y + 6.0
		var col := NeonTheme.TEXT
		var side := ""
		match str(r["state"]):
			"done":
				draw_polyline(PackedVector2Array([mid + Vector2(-6, 0), mid + Vector2(-2, 5), mid + Vector2(7, -5)]), amber, 2.5, true)
				col = Color(NeonTheme.TEXT, 0.72)
				side = "%.1f s" % (int(r["took"]) / 1000.0) if int(r["took"]) >= 50 else ""
			"now":
				draw_rect(Rect2(box.position.x + 3.0, y, box.size.x - 3.0, ROW), Color(amber, 0.16))
				draw_rect(Rect2(box.position.x + 3.0, y + ROW - 2.0, (box.size.x - 3.0) * float(r["far"]), 2.0), amber)
				draw_arc(mid, 7.0, 0.0, TAU, 24, Color(amber, 0.35), 2.5, true)
				var a := Time.get_ticks_msec() * 0.007
				draw_arc(mid, 7.0, a, a + 1.9, 12, amber, 2.5, true)
				col = NeonTheme.PINK
				side = "%d / %d" % [mini(int(r["done"]), int(r["total"])), int(r["total"])] if int(r["total"]) > 0 else "%d%%" % int(float(r["far"]) * 100.0)
			_:
				draw_circle(mid, 2.5, Color(NeonTheme.TEXT, 0.35), true, -1.0, true)
				col = Color(NeonTheme.TEXT, 0.42)
		draw_string(body, Vector2(box.position.x + 52.0, base), str(r["title"]), HORIZONTAL_ALIGNMENT_LEFT, LIST_W - 170.0, 18, col)
		if side != "":
			draw_string(body, Vector2(box.end.x - 118.0, base), side, HORIZONTAL_ALIGNMENT_RIGHT, 100.0, 16, Color(col, 0.8))
		y += ROW
