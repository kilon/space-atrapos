extends PanelContainer
## Morpheas's tutorial: changing a character (the header's character icon). A small panel over the viewport
## (it never stops anything) walks you through changing the automaton's code - open it, recolour its armour, add a
## part that moves with it, watch a clip, save it into the game, put it back (or keep it) - one step at a time. The UI element each step uses is outlined (a pulsing frame: TutorialHighlight);
## a step is done when you've done it (its check, polled a few times a second) and the next one comes up by itself.
## Show me opens the tab or panel the step is in; Back / Skip move by hand; the corner button moves the panel when it
## covers what you need; Close (or the header's button again) ends it - opened again, it carries on where it was.
## No class name, loaded by path (hot reload: Morpheas makes it when it's missing - Morpheas.toggle_tutorial).
##   var t = load("res://scripts/editor/morpheas/morpheas_tutorial.gd").new()
##   t.setup(morpheas)      # added under Morpheas, shown on step 1

const ACCENT := Color(1.0, 0.62, 0.3)
const DONE_COL := Color(0.55, 1.0, 0.55)
const WIDTH := 440.0
const POLL := 0.25          # s between the checks
const NEXT_AFTER := 1.2     # s a done step stays shown before the next comes up
## The character the tutorial suggests (any character's entry - "char_<id>" - is accepted).
const CHARACTER := "char_player"
## The kit's part makers (a line calling one: a part added).
const MAKERS := ["box", "ball", "tube", "loft", "lofted", "plate", "bolt", "bolts", "surf", "shell", "way", "vent", "piston", "bellows"]

## [id, title, what to do]. Their targets: target_of(id); their checks: is_done(id).
const STEPS := [
	["open", "Open the automaton",
		"Assets (the first button of the viewport's toolbar, or {key1:morpheas_assets}) opens the asset browser: double-click the Characters folder, then Automaton - the one you walk as. Every character is made by the game's own code - its skin script (scripts/world/models/android/skins/automaton.gd); the viewport shows what it builds - its body on its skeleton, in the game's materials."],
	["colour", "Recolour the armour",
		"In the skin's script (scripts/world/models/android/skins/automaton.gd), find materials(): each line is a material - \"AUT_Armor\", \"#e8cc9c\" is the cream armour. Type another colour in place of #e8cc9c (#5a8fd0 is a blue). AUT_Red is the accent, AUT_Glow the lights."],
	["part", "Add a part that moves with it",
		"In the skin's build() (near the end of the file), add two lines after detail():  k.bone(\"head\")  and  k.box(\"MyCrest\", Vector3(0.02, 0.14, 0.07), Vector3(0, 0.02, 1.93), {\"mat\": \"red\"})  - a part is made on the bone named before it (here the head), so it moves with it. Sizes and places are in metres, the feet at 0, the face towards -Y."],
	["clip", "Watch it move",
		"Back in Morpheas, in the bar under the viewport, pick a Clip - walk, run, the fighting moves - and Play: your crest turns with the head. The clips are the game's code too (moves.gd: each a list of key poses)."],
	["save", "Save it into the game",
		"{key:talos_save} (or Save in the top toolbar). The skin's file is written; the game notices its characters' code changed and makes them again (a few seconds, in the background) - the game under Talos, and a game you play, dress you in it from then on."],
	["undo", "Put it back - or keep it",
		"{key1:talos_undo} in the code until the colour and the crest are gone, then {key:talos_save} again: the automaton as it was. Or keep it - it's the game's code now, yours to change (git keeps the original)."],
]

var m: Node                       # Morpheas
var step := 0
var done := {}                    # id -> true
var _src := ""                    # the character's skin script (its entry's source)
var _orig := ""                   # its text when it was opened
var _clip0 := "?"                 # the clip shown when the clip step came up
var _t0 := 0                      # when the tutorial began (Unix time): a save after it counts
var _poll := 0.0
var _advance := -1.0              # s till the next step comes up (a step just done)
var _flash := 0.0                 # (Show me: the outline drawn bolder for a moment)
var _corner := 0                  # 0 bottom right, 1 top right, 2 bottom left (of the viewport's side)
var _title: Label
var _count: Label
var _text: Label
var _status: Label
var _back: Button
var _skip: Button
var _show: Button
var _hl: Control


## Built under Morpheas `host`, on step 1.
func setup(host: Node) -> void:
	m = host
	name = "MorpheasTutorial"
	_t0 = int(Time.get_unix_time_from_system())
	host.add_child(self)


func _ready() -> void:
	z_index = 20
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", NeonTheme.box(ACCENT))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	box.add_child(top)
	var head := UI.label("TUTORIAL · YOUR OWN CHARACTER", 16, ACCENT)
	head.add_theme_font_override("font", NeonTheme.heavy_font())
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(head)
	_count = UI.label("", 15, NeonTheme.TEXT_DIM)
	top.add_child(_count)
	var mv := _button("Move", "Moves this panel to another corner (when it covers what you need).", _move)
	mv.name = "TutorialMove"
	top.add_child(mv)
	var x := _button("Close", "Closes the tutorial (the header's character icon opens it again, where you were).", close)
	x.name = "TutorialClose"
	top.add_child(x)
	_title = UI.label("", 18, NeonTheme.TEXT)
	_title.name = "TutorialTitle"
	box.add_child(_title)
	_text = UI.label("", 16, NeonTheme.TEXT)
	_text.name = "TutorialText"
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = WIDTH
	box.add_child(_text)
	_status = UI.label("", 15, NeonTheme.TEXT_DIM)
	_status.name = "TutorialStatus"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = WIDTH
	box.add_child(_status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	_back = _button("Back", "The step before.", func(): go(step - 1))
	_back.name = "TutorialBack"
	row.add_child(_back)
	_show = _button("Show me", "Opens the tab or panel this step is in, and outlines what to use.", show_me)
	_show.name = "TutorialShow"
	row.add_child(_show)
	_skip = _button("Skip", "On to the next step without doing this one.", func(): go(step + 1))
	_skip.name = "TutorialSkip"
	row.add_child(_skip)
	_hl = Control.new()
	_hl.name = "TutorialHighlight"
	_hl.top_level = true
	_hl.z_index = 30
	_hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hl.draw.connect(_draw_hl)
	add_child(_hl)
	go(step)


func _button(text: String, tip: String, cb: Callable) -> Button:
	var b := UI.button(text, cb, 15)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	return b


## Step `i` shown (past the last: the end page).
func go(i: int) -> void:
	step = clampi(i, 0, STEPS.size())
	_advance = -1.0
	_refresh()


func _refresh() -> void:
	if _title == null:
		return
	if step >= STEPS.size():
		_count.text = ""
		_title.text = "Done"
		_text.text = "That's the whole round trip: a character's code changed - its colours, a part of your own on a bone - watched in its clips, and saved into the game, which makes its characters again from it. Everything about them is code in scripts/world/models/android/: the kit's part makers (kit.gd), the skeleton (bones.gd), the moves (moves.gd), one skin a character (skins/). Who wears which character and an empire's colours are the game's code too (CosmosNpc.PEOPLE, CosmosTown.LOOKS). F1: Characters."
		_status.text = "Steps done: %d of %d." % [done.size(), STEPS.size()]
		_skip.disabled = true
		_show.disabled = true
		_back.disabled = false
		return
	var s: Array = STEPS[step]
	_count.text = "%d / %d" % [step + 1, STEPS.size()]
	_title.text = str(s[1])
	_text.text = Keybinds.fill(str(s[2]))   # (the keys as bound now - Settings > Controls)
	_back.disabled = step == 0
	_skip.disabled = false
	_show.disabled = false
	_status.text = "Done - next step coming up." if done.has(s[0]) else "Waiting for you to do it (the outlined control)."
	_status.add_theme_color_override("font_color", DONE_COL if done.has(s[0]) else NeonTheme.TEXT_DIM)


func close() -> void:
	visible = false
	if _hl:
		_hl.visible = false


func _move() -> void:
	_corner = (_corner + 1) % 3


## In a corner of Morpheas (over the viewport's side of it): kept there as Morpheas and the text change size.
func _place() -> void:
	custom_minimum_size.x = WIDTH + 24.0
	var area := get_parent_area_size()
	var sz := get_combined_minimum_size()
	if size != sz:
		size = sz
	var x := area.x - sz.x - 40.0
	var y := area.y - sz.y - 44.0
	match _corner:
		1:
			y = 150.0
		2:
			x = 480.0
	var at := Vector2(maxf(0.0, x), maxf(0.0, y))
	if position != at:
		position = at


# --- the steps: what each uses, when it's done ------------------------------------------------------

func _ed() -> Control:
	return m.model.ed if m and m.get("model") and m.model.ed else null


## The UI element step `id` uses (null: none to show now).
func target_of(id: String) -> Control:
	var ed := _ed()
	if ed == null:
		return null
	match id:
		"open":
			var br := m.get_node_or_null("AssetBrowser") as Control
			if br and br.visible and br.get("list") is Control:
				return br.get("list")   # (the browser open: its contents - the Characters folder, the automaton)
			return m.find_child("AssetBrowserButton", true, false)
		"colour", "part", "undo":
			return m.find_child("StatusLine", true, false)   # (no code panel since 2026-12-10: the line naming the asset's file)
		"clip":
			return m.find_child("AnimBar", true, false)
		"save":
			var sv := m.find_child("CodeActions", true, false) as Control
			return sv if sv and sv.is_visible_in_tree() else m.find_child("EditSource", true, false)
	return null


## Whether step `id` has been done.
func is_done(id: String) -> bool:
	if m == null or m.code == null:
		return false
	var open := str(m.adapter.get("id", "")).begins_with("char_")
	if open and _src != str(m.adapter.get("source", "")):   # (a character opened: its code as it was, the base of the checks)
		_src = str(m.adapter.get("source", ""))
		_orig = FileAccess.get_file_as_string(_src)
	match id:
		"open":
			return open
		"colour":
			return _src != "" and _colours(_text_now()) != _colours(_orig)
		"part":
			return _src != "" and _makers(_text_now()) > _makers(_orig)
		"clip":
			var an = m.view.anim if m.get("view") and m.view else null
			if an == null or not open:
				return false
			var c := str(an._clip)
			if _clip0 == "?":
				_clip0 = c
			return c != "" and c != _clip0
		"save":
			return _src != "" and not m.code.is_dirty(_src) and FileAccess.get_modified_time(_src) >= _t0 \
				and FileAccess.get_file_as_string(_src) != _orig
		"undo":
			return _src != "" and not m.code.is_dirty(_src) and FileAccess.get_file_as_string(_src) == _orig
	return false


## The character's code as it is in the editor (its unsaved edits too).
func _text_now() -> String:
	return str(m.code.text_of(_src)) if m.code.docs.has(_src) else FileAccess.get_file_as_string(_src)


## The colours written in `text` ("#rrggbb"), in order.
static func _colours(text: String) -> PackedStringArray:
	var re := RegEx.create_from_string("#[0-9a-fA-F]{6}\\b")
	var out := PackedStringArray()
	for r in re.search_all(text):
		out.append(r.get_string().to_lower())
	return out


## How many lines of `text` make a part (a call of one of the kit's makers).
static func _makers(text: String) -> int:
	var re := RegEx.create_from_string("\\bk\\.(%s)\\(" % "|".join(MAKERS))
	return re.search_all(text).size()


## Show me: the tab or panel step `step` is in opened, its control outlined.
func show_me() -> void:
	if step >= STEPS.size():
		return
	var ed := _ed()
	var id := str(STEPS[step][0])
	match id:
		"open":
			if ed:
				ed.set_left_tab("code")
			if not str(m.adapter.get("id", "")).begins_with("char_"):
				m.select(CHARACTER)
		"colour", "part", "undo", "save":
			if _src != "":
				m.code.show_file(_src)   # (the file Edit source code opens; its button outlined)
		"clip":
			pass
	_flash = 1.0


func _process(delta: float) -> void:
	if not visible or m == null or not is_instance_valid(m):
		if _hl:
			_hl.visible = false
		return
	_place()
	_flash = maxf(0.0, _flash - delta)
	_poll -= delta
	if _poll <= 0.0 and step < STEPS.size():
		_poll = POLL
		var id := str(STEPS[step][0])
		if not done.has(id) and is_done(id):
			done[id] = true
			_advance = NEXT_AFTER
			_refresh()
	if _advance > 0.0:
		_advance -= delta
		if _advance <= 0.0:
			go(step + 1)
	_follow()


## The outline over the step's control (hidden while it isn't on screen).
func _follow() -> void:
	if _hl == null:
		return
	var t: Control = target_of(str(STEPS[step][0])) if step < STEPS.size() else null
	if t == null or not is_instance_valid(t) or not t.is_visible_in_tree() or t.size.x < 2.0:
		_hl.visible = false
		return
	var r := t.get_global_rect().grow(4.0)
	_hl.visible = true
	_hl.global_position = r.position
	_hl.size = r.size
	_hl.queue_redraw()


func _draw_hl() -> void:
	var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	var w := 2.0 + 2.0 * k + _flash * 3.0
	var c := Color(ACCENT, 0.55 + 0.45 * k)
	_hl.draw_rect(Rect2(Vector2.ZERO, _hl.size), c, false, w)
	_hl.draw_rect(Rect2(Vector2.ZERO, _hl.size).grow(-w), Color(ACCENT, 0.08 * k), true)
