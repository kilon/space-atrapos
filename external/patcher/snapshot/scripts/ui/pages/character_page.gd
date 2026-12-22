extends VBoxContainer
## Automaton tab: CHARACTER - your automaton's attributes as it's equipped now (LoadoutPanel's: its weapon, health,
## shield, accuracy, healing, speed, each resistance, the sets worn), each a coloured bar of cells lit as far as it goes
## toward a good top value, its number inside the bar; the automaton a hologram beside them, its resistances a radar, the
## weapon in its hand. Rebuilt on every refresh (the gear changed: new numbers).
## No class_name (live reload): ship_menu.gd's PAGES loads it by path. (2026-12-17, the user's: "make a new tab called
## character ... nice graphics with colored bars for every attribute described with their numbers inside those bars")

var data: Node
var ship: Node2D

const BAR_H := 32.0
const BAR_W := 480.0
const NAME_W := 210.0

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


const KIT := preload("res://scripts/ui/page_kit.gd")
const FIGURE := Vector2(570, 716)   # the hologram's
const RADAR := Vector2(460, 400)


func _ready() -> void:
	add_theme_constant_override("separation", 10)


func refresh() -> void:
	UI.clear(self)
	var lo: Dictionary = data.loadout if data != null else {}
	var rows := attributes(lo)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 34)
	add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 9)
	body.add_child(left)
	left.add_child(UI.section("AUTOMATON  ·  ATTRIBUTES"))
	for i in 8:
		left.add_child(_row(rows[i]))
	left.add_child(UI.section("RESISTANCES"))
	for i in range(8, rows.size()):
		left.add_child(_row(rows[i]))
	# The automaton as it's equipped, a hologram: drag to turn it.
	if ModelView.available("player") and DisplayServer.get_name() != "headless":
		var mv := ModelView.new()
		mv.custom_minimum_size = FIGURE
		mv.size_flags_vertical = SIZE_SHRINK_CENTER
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/holo.gdshader")
		mv.material = m
		var pad := KIT.stage(FIGURE)
		pad.set_meta("pad", 0.925)
		pad.add_child(mv)
		body.add_child(pad)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UI.section("PROTECTION"))
	var rd := KIT.radar(RADAR)
	var short := []
	for i in range(8, rows.size()):
		short.append([str(rows[i][0]).trim_suffix(" resistance"), float(rows[i][1]) / float(rows[i][2]), rows[i][3], rows[i][4]])
	rd.set_meta("rows", short)
	right.add_child(rd)
	right.add_child(UI.section("IN HAND"))
	var gun := str(lo.get("weapon", Gear.DEFAULT_LOADOUT["weapon"]))
	var st := KIT.stage(Vector2(RADAR.x, 190))
	st.set_meta("id", gun)
	st.set_meta("big", 1.0)
	right.add_child(st)
	var nm := UI.label(Items.display_name(gun), 18, NeonTheme.TEXT)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(nm)
	var sets: Array = Gear.sets_worn(lo)
	if not sets.is_empty():
		right.add_child(UI.section("SETS WORN"))
		right.add_child(UI.label(", ".join(sets.map(func(s): return str(Gear.SET_NAMES.get(s, s)))), 18, UI.GOLD))
	UI.scale_fonts(self, "menu")


## An attribute's row: its name, its bar.
func _row(a: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var nm := UI.label(str(a[0]), 17, NeonTheme.TEXT)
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
	return row


## One bar: slanted cells lit in its colour as far as its value goes, the number inside.
func _draw_bar(bar: Control) -> void:
	var r := Rect2(Vector2(0, 3), bar.size - Vector2(0, 6))
	KIT.cells(bar, r, float(bar.get_meta("v")), bar.get_meta("col"))
	KIT.figure(bar, r, 14.0, str(bar.get_meta("text")), Settings.fs("menu", 18))
