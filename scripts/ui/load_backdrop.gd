extends Control
## The loading screens' background (LoadVeil when a game starts from the title; the boot screen when the game itself
## starts - scripts/ui/boot_veil.gd): pictures taken inside the game (assets/loading/: SHOTS - the worlds and their towns,
## on foot and from the air) cut from one to the next every SLIDE (12) seconds (real time: a slow loading frame never holds it
## back), no fades; the place and a line about its world in the upper left; along the bottom a tip on how to play - a
## different one each picture (the tutorial's own steps - CosmosTutor.STEPS - and EXTRA_TIPS). The first picture is of
## where you're bound (set_place) when there's one of it. Each next picture is loaded on a loader thread meanwhile.

const SLIDE := 12.0   # s each (a picture and its tip)

## [file under assets/loading/, the place, its world's id (Planets)]
const SHOTS := [
	["mochlos_field.jpg", "Mochlos's landing field", "thalassa"],
	["mochlos_air.jpg", "Over Mochlos", "thalassa"],
	["akrotiri.jpg", "The fire hills of Akrotiri", "akrotiri"],
	["kamares.jpg", "The crystal plains of Kamares", "selene"],
	["mochlos_1.jpg", "The meadows by Mochlos", "thalassa"],
	["ida.jpg", "The snowfields of Ida", "krystallos"],
	["akrotiri_air.jpg", "Over Akrotiri's lava seas", "akrotiri"],
	["mochlos_air2.jpg", "Mochlos from the hills", "thalassa"],
	["kamares_2.jpg", "Kamares's coral spires", "selene"],
	["ida_air.jpg", "Over Ida's dark forests", "krystallos"],
]
const DIR := "res://assets/loading/"

## Tips beyond the tutorial's steps.
const EXTRA_TIPS := [
	"{key1:help} opens the guide: every control, every system of the game.",
	"{key1:computer} opens the Automaton - your map, cargo, gear and missions.",
	"{key1:pause} opens the menu: save, load, settings - the game pauses meanwhile.",
	"L hides the event log; it keeps what happened, with the time.",
	"{key1:tutor} hides the tutorial's panel - or shows it again.",
	"Every ship can be boarded: walk up its ramp at the stern.",
]

var _i := 0                 # the picture showing (in _order)
var _order: Array = []      # SHOTS' indices, in the order shown
var _tips: Array = []
var _tip_i := 0
var _shown_at := 0
var _next_path := ""        # the picture being loaded for the next cut
var _pic: TextureRect
var _label: Label
var _desc: Label
var _tip: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pic = TextureRect.new()
	_pic.name = "Picture"
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_pic)
	var shade := ColorRect.new()   # (a little darker: the words read over any picture)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(NeonTheme.BG, 0.25)
	add_child(shade)
	add_child(_plate("Plate"))
	add_child(_plate("InfoPlate"))
	add_child(_plate("TipPlate"))
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 28)
	_label.add_theme_color_override("font_color", Color(NeonTheme.CYAN, 0.95))
	add_child(_label)
	_desc = Label.new()
	_desc.add_theme_font_size_override("font_size", 18)
	_desc.add_theme_color_override("font_color", Color(NeonTheme.HEAD, 0.9))
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(520, 0)
	add_child(_desc)
	_tip = Label.new()
	_tip.add_theme_font_size_override("font_size", 20)
	_tip.add_theme_color_override("font_color", Color(NeonTheme.HEAD, 0.95))
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_tip)
	for st in preload("res://scripts/sim/tutor_steps.gd").STEPS:
		_tips.append("%s: %s" % [st[1], st[2]])
	_tips.append_array(EXTRA_TIPS)
	_tips.shuffle()
	_order = range(SHOTS.size())
	_order.shuffle()
	resized.connect(_layout)
	_cut(0)


func _plate(nm: String) -> Panel:
	var plate := Panel.new()
	plate.name = nm
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(NeonTheme.BG, 0.72)
	sb.set_corner_radius_all(12)
	plate.add_theme_stylebox_override("panel", sb)
	return plate


## Where you're bound: a picture of that world first, if there's one. (The system isn't pictured.)
func set_place(_system_id: String, planet_id: String) -> void:
	for k in _order.size():
		if str(SHOTS[_order[k]][2]) == planet_id:
			var at: int = _order[k]
			_order.remove_at(k)
			_order.insert(_i, at)
			_cut(_i)
			return


## Shows picture `k` of the order now - its place, its world's line, the next tip - and asks for the one after.
func _cut(k: int) -> void:
	_i = k % _order.size()
	var shot: Array = SHOTS[_order[_i]]
	var path: String = DIR + str(shot[0])
	var tex: Texture2D = null
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
		tex = ResourceLoader.load_threaded_get(path)
	elif ResourceLoader.exists(path):
		tex = load(path)   # (the first, or one not in yet: small - 80 KB)
	_pic.texture = tex
	var rec: Dictionary = Planets.get_planet(str(shot[2]))
	_label.text = str(shot[1]).to_upper()
	_desc.text = "%s - %s" % [str(rec.get("name", "")), str(rec.get("desc", ""))] if not rec.is_empty() else ""
	_tip.text = "TIP  ·  " + Keybinds.fill(str(_tips[_tip_i % _tips.size()]))   # (the keys as bound now)
	_tip_i += 1
	_shown_at = Time.get_ticks_msec()
	_next_path = DIR + str(SHOTS[_order[(_i + 1) % _order.size()]][0])
	if ResourceLoader.exists(_next_path) and not ResourceLoader.has_cached(_next_path) \
			and ResourceLoader.load_threaded_get_status(_next_path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_request(_next_path)
	_layout()


func _layout() -> void:
	var s := size if size != Vector2.ZERO else get_viewport_rect().size
	var plate := get_node_or_null("Plate")
	if plate:   # (behind the loading screen's own words - its title, bar and stage - in the middle)
		plate.size = Vector2(760, 200)
		plate.position = s * 0.5 - plate.size * 0.5
	if _label == null:
		return
	var tw := minf(s.x - 160.0, 1100.0)
	_tip.custom_minimum_size = Vector2(tw, 0)
	_tip.size = Vector2(tw, 0)   # (its width first: a wrapped label's height follows from it)
	var th := float(maxi(_tip.get_line_count(), 1) * _tip.get_line_height()) + 4.0
	_tip.size = Vector2(tw, th)
	_tip.position = Vector2((s.x - tw) * 0.5, s.y - 40.0 - th)
	var tp := get_node("TipPlate") as Panel
	tp.position = _tip.position - Vector2(18, 12)
	tp.size = Vector2(tw + 36, th + 24)
	_label.position = Vector2(48, 48)
	_desc.position = Vector2(48, 88)
	_desc.reset_size()
	var ip := get_node("InfoPlate") as Panel
	ip.position = Vector2(32, 36)
	ip.size = Vector2(maxf(560.0, _label.get_combined_minimum_size().x + 32.0), 64.0 + _desc.get_combined_minimum_size().y)


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() - _shown_at < int(SLIDE * 1000.0):
		return
	if ResourceLoader.load_threaded_get_status(_next_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return   # (the next picture not in yet: a moment more on this one, never a frame stopped for it)
	_cut(_i + 1)


func _exit_tree() -> void:
	if _next_path != "" and ResourceLoader.load_threaded_get_status(_next_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(_next_path)   # (a loader thread's request always collected)
