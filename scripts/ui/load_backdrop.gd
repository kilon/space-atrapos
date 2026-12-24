extends Control
## The loading screen's picture (load_screen.gd draws the words over it): taken inside the game (assets/loading/: SHOTS -
## the worlds and their towns, on foot and from the air), cut from one to the next every SLIDE (12) seconds; its place and
## a line about its world (`place`, `line`), and a tip on how to play (`tip`) - a different one each picture (the
## tutorial's own steps - CosmosTutor.STEPS - and EXTRA_TIPS). The first picture is of where you're bound (set_place) when
## there's one of it. It comes up out of the dark the screen begins as (the start's splash: assets/boot_splash.png).
## Each picture is loaded as it's cut to (small: ~25 ms) - asked for on a loader thread, one still queued behind the
## world's code had to be waited for as the screen closed: 1-3 s of a frozen screen (2026-12-24).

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

const RISE := 0.45           # s: a picture coming up

var place := ""
var line := ""
var tip := ""
var still := false          # no picture (the dark alone)
var _i := 0                 # the picture showing (in _order)
var _order: Array = []      # SHOTS' indices, in the order shown
var _tips: Array = []
var _tip_i := 0
var _shown_at := 0
var _pic: TextureRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(NeonTheme.BG, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_pic = TextureRect.new()
	_pic.name = "Picture"
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pic.modulate.a = 0.0
	add_child(_pic)
	add_child(_shade(Vector2(0, 0), Vector2(0, 1), [0.0, 0.35, 1.0], [0.45, 0.12, 0.96]))   # (dark along the bottom, a little at the top: the words read over any picture)
	add_child(_shade(Vector2(1, 0), Vector2(0, 0), [0.0, 0.5], [0.5, 0.0]))
	for st in preload("res://scripts/sim/tutor_steps.gd").STEPS:
		_tips.append("%s: %s" % [st[1], st[2]])
	_tips.append_array(EXTRA_TIPS)
	_tips.shuffle()
	_order = range(SHOTS.size())
	_order.shuffle()
	_cut(0)


func _shade(from: Vector2, to: Vector2, at: Array, alpha: Array) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(at)
	var cols := PackedColorArray()
	for a: float in alpha:
		cols.append(Color(NeonTheme.BG, a))
	g.colors = cols
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = from
	t.fill_to = to
	t.width = 64
	t.height = 64
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r


## Where you're bound: a picture of that world first, if there's one. (The system isn't pictured.)
func set_place(_system_id: String, planet_id: String) -> void:
	if str(SHOTS[_order[_i]][2]) == planet_id:
		return   # (it's showing one)
	for k in _order.size():
		if str(SHOTS[_order[k]][2]) == planet_id:
			var at: int = _order[k]
			_order.remove_at(k)
			_order.insert(mini(_i, _order.size()), at)
			_cut(mini(_i, _order.size() - 1))
			return


## Shows picture `k` of the order now, with its place, its world's line and the next tip.
func _cut(k: int) -> void:
	_i = k % _order.size()
	_shown_at = Time.get_ticks_msec()
	tip = "TIP  ·  " + Keybinds.fill(str(_tips[_tip_i % _tips.size()]))   # (the keys as bound now)
	_tip_i += 1
	if still:
		return
	var shot: Array = SHOTS[_order[_i]]
	var path: String = DIR + str(shot[0])
	_pic.texture = load(path) if ResourceLoader.exists(path) else null
	var rec: Dictionary = Planets.get_planet(str(shot[2]))
	place = str(shot[1])
	line = str(rec.get("desc", ""))


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() - _shown_at
	_pic.modulate.a = maxf(_pic.modulate.a, clampf(t / (RISE * 1000.0), 0.0, 1.0))
	if t > int(SLIDE * 1000.0):
		_cut(_i + 1)
