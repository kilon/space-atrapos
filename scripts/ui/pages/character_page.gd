extends VBoxContainer
## Automaton tab: CHARACTER - your automaton's attributes as it's equipped now (LoadoutPanel's: its weapon, health,
## shield, accuracy, healing, speed, each resistance, the sets worn), each a coloured bar filled as far as it goes
## toward a good top value (FULL), its number inside the bar. Rebuilt on every refresh (the gear changed: new numbers).
## No class_name (live reload): ship_menu.gd's PAGES loads it by path. (2026-12-17, the user's: "make a new tab called
## character ... nice graphics with colored bars for every attribute described with their numbers inside those bars")

var data: Node
var ship: Node2D

const BAR_H := 34.0
const BAR_W := 640.0
const NAME_W := 230.0

## [name, value, the top the bar fills to, the number as it reads, colour] - one an attribute.
static func attributes(lo: Dictionary) -> Array:
	var w := Gear.weapon_stats(str(lo.get("weapon", Gear.DEFAULT_LOADOUT["weapon"])))
	var fx := Gear.loadout_effects(lo)
	var dmg: float = w["damage"] * (1.0 + float(fx.get("damage_mult", 0.0)))
	var rate: float = 1.0 / (w["interval"] * maxf(0.25, 1.0 + float(fx.get("fire_rate_mult", 0.0))))
	var melee: bool = w["melee"]
	var reach: float = float(w["reach"]) if melee else w["range"] * (1.0 + float(fx.get("range_mult", 0.0)))
	var hp := 100.0 + float(fx.get("max_hp", 0.0))
	var sh := 60.0 + float(fx.get("shield_capacity", 0.0))
	var acc := clampf(Accuracy.BASE_FOOT + float(fx.get("accuracy", 0.0)), 0.2, 0.99)
	var heal := float(fx.get("regen_mult", 0.0))
	var spd := float(fx.get("speed_mult", 0.0))
	var out: Array = [
		["Damage", dmg, 60.0, "%.0f %s" % [dmg, str(Gear.TYPE_NAMES[w["type"]]).to_lower()], Color(0.95, 0.3, 0.22)],
		["Blows a second" if melee else "Shots a second", rate, 10.0, "%.1f /s" % rate, Color(1.0, 0.58, 0.18)],
		["Reach", reach, 6.0 if melee else 1200.0, ("%.1f m" if melee else "%.0f") % reach, Color(0.98, 0.84, 0.3)],
		["Health", hp, 300.0, "%.0f" % hp, Color(0.35, 0.85, 0.4)],
		["Energy shield", sh, 300.0, "%.0f" % sh, Color(0.3, 0.75, 1.0)],
		["Accuracy", acc, 1.0, "%d%%" % roundi(acc * 100.0), Color(0.75, 0.82, 0.95)],
		["Healing", heal, 1.0, "+%d%%" % roundi(heal * 100.0), Color(0.5, 1.0, 0.7)],
		["Speed", spd, 0.5, "+%d%%" % roundi(spd * 100.0), Color(0.55, 0.95, 0.95)],
	]
	var cols := {"energy": Color(0.4, 0.9, 1.0), "kinetic": Color(0.78, 0.74, 0.68), "explosive": Color(1.0, 0.5, 0.2),
		"heat": Color(1.0, 0.36, 0.2), "cold": Color(0.6, 0.85, 1.0), "electric": Color(0.95, 0.9, 0.35), "beam": Color(0.85, 0.5, 1.0)}
	for t: String in Gear.DAMAGE_TYPES:
		var r := clampf(float(fx.get("resist_" + t, 0.0)), 0.0, Gear.RESIST_CAP)
		out.append(["%s resistance" % Gear.TYPE_NAMES[t], r, Gear.RESIST_CAP, "%d%%" % roundi(r * 100.0), cols.get(t, Color.WHITE)])
	return out


func _ready() -> void:
	add_theme_constant_override("separation", 6)


func refresh() -> void:
	UI.clear(self)
	var lo: Dictionary = data.loadout if data != null else {}
	add_child(UI.section("AUTOMATON  ·  ATTRIBUTES"))
	var rows := attributes(lo)
	for i in rows.size():
		if i == 8:
			add_child(UI.section("RESISTANCES"))
		var a: Array = rows[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var nm := UI.label(str(a[0]), 18, Color.WHITE)
		nm.custom_minimum_size = Vector2(NAME_W, BAR_H)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(nm)
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(BAR_W, BAR_H)
		bar.set_meta("v", clampf(float(a[1]) / maxf(float(a[2]), 1e-6), 0.0, 1.0))
		bar.set_meta("text", str(a[3]))
		bar.set_meta("col", a[4])
		bar.draw.connect(_draw_bar.bind(bar))
		row.add_child(bar)
		add_child(row)
	var sets: Array = Gear.sets_worn(lo)
	if not sets.is_empty():
		add_child(UI.section("SETS WORN"))
		add_child(UI.label(", ".join(sets.map(func(s): return str(Gear.SET_NAMES.get(s, s)))), 18, UI.GOLD))
	UI.scale_fonts(self, "menu")


## One bar: a dark trough, the fill in its colour (lighter at its top edge), the number inside - on the fill when it's
## wide enough, else just past it.
func _draw_bar(bar: Control) -> void:
	var sz := bar.size
	var v: float = bar.get_meta("v")
	var col: Color = bar.get_meta("col")
	var r := Rect2(Vector2.ZERO, sz)
	bar.draw_rect(r, Color(0.04, 0.03, 0.03, 0.85))
	if v > 0.0:
		var f := Rect2(Vector2.ZERO, Vector2(maxf(sz.x * v, 3.0), sz.y))
		bar.draw_rect(f, col.darkened(0.25))
		bar.draw_rect(Rect2(f.position, Vector2(f.size.x, sz.y * 0.4)), Color(col.lightened(0.2), 0.55))
	bar.draw_rect(r, Color(col, 0.7), false, 1.5)
	var font := bar.get_theme_font("font", "Label")
	var fs := Settings.fs("menu", 18)
	var txt: String = bar.get_meta("text")
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var inside := sz.x * v >= tw + 20.0
	var x := 10.0 if inside else sz.x * v + 10.0
	var y := (sz.y + font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	bar.draw_string_outline(font, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
	bar.draw_string(font, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
