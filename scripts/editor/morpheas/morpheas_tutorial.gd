extends PanelContainer
## Morpheas's tutorial: changing a character (the header's character icon). A small panel over the viewport
## (it never stops anything) walks you through making a variant of the automaton - open it, work in a variant,
## recolour its armour, add a part that moves with it, save, see it as the game draws it, compare and keep or
## throw it away - one step at a time. The UI element each step uses is outlined (a pulsing frame: TutorialHighlight);
## a step is done when you've done it (its check, polled a few times a second) and the next one comes up by itself.
## Show me opens the tab or panel the step is in; Back / Skip move by hand; the corner button moves the panel when it
## covers what you need; Close (or the header's button again) ends it - opened again, it carries on where it was.
## No class name, loaded by path (hot reload: Morpheas makes it when it's missing - Morpheas.toggle_tutorial).
##   var t = load("res://scripts/editor/morpheas/morpheas_tutorial.gd").new()
##   t.setup(morpheas)      # added under Morpheas, shown on step 1

const MeshIO := preload("res://scripts/editor/mesh/mesh_io.gd")
const ModelOverride := preload("res://scripts/world/models/model_override.gd")
const ACCENT := Color(1.0, 0.62, 0.3)
const DONE_COL := Color(0.55, 1.0, 0.55)
const WIDTH := 440.0
const POLL := 0.25          # s between the checks
const NEXT_AFTER := 1.2     # s a done step stays shown before the next comes up
## The character the tutorial suggests (any Blender character - art/<id>_3d - is accepted).
const CHARACTER := "res://art/player_3d/player.glb"

## [id, title, what to do]. Their targets: target_of(id); their checks: is_done(id).
const STEPS := [
	["open", "Open the automaton",
		"Assets > Static (the first icon over the assets) lists the models, the characters first. Double-click player - the automaton you walk as. It opens in Morpheas's modelling: its body is one mesh object with a surface for each material, on its skeleton (the bones drawn over it)."],
	["variant", "Work in a variant",
		"Click Add variant (the + beside the variants list, in the header). A variant is your copy of the model in art/overrides/ - the latest one is what the game draws. The original, art/player_3d/player.glb, is the Blender export: Save on the Original writes over it, and the next Blender build writes over your work."],
	["colour", "Recolour the armour",
		"Tools > Materials (the fourth tab under the assets). Pick AUT_Armor in its list (its info says recolour slot) and drag Colour. AUT_Red is the accent, AUT_Glow the lights; Metallic, Roughness and Glow work too. The colours are saved into the variant's own model.json."],
	["part", "Add a part that moves with it",
		"Assets > Primitives (the shapes icon). Double-click a box (or drag it into the view), then move it onto a shoulder or the head (G to move, S to scale). A part added to a character binds itself to the skeleton - the parts list says (bound) - so it walks and fights with the body. Tools > Modelling > Bind to bone pins it to one bone instead."],
	["save", "Save into the variant",
		"Ctrl+S (or Save in the header). The variant folder gets the model (.glb), its materials (model.json) and its edges (.curves.json): art/overrides/art/player_3d/player.glb.variants/<n>/. The game under Talos forgets its old copy: characters dressed from now on wear yours."],
	["game", "See it as the game draws it",
		"Click Show me: the character opens the way the game dresses it - every part merged into one physically based surface, the recolour slots, its gear - on its skeleton. Pick a Clip in the bar under the viewport (walk, run, the fighting moves) to watch your part move. (The play icon in the viewport's toolbar, Preview in game, sets it down in the world instead.)"],
	["compare", "Compare, then keep or throw away",
		"Open player again (Assets > Static), then in VARIANTS under the assets double-click player - original to compare with the Blender export. Keep your variant (the game uses the latest) - or open it and click Erase variant in the header; Revert to original deletes every variant. The original file was never touched."],
]

var m: Node                       # Morpheas
var step := 0
var done := {}                    # id -> true
var _char := ""                   # the character opened (its model's path)
var _variant := 0                 # the variant made in it
var _parts0 := -1                 # its parts when the variant was made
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
		_text.text = "That's the whole round trip: a variant of a Blender character, recoloured, with a part of your own bound to its skeleton, saved into art/overrides/ and drawn by the game. The shape of the generated body, its bones and its clips stay Blender's (external/blender/automaton; your own Blender parts: external/blender_overrides); the clips are edited in Animation (F7); who wears which model and an empire's colours are the game's code (CosmosNpc.PEOPLE, CosmosTown.LOOKS). F1: Saving - variants."
		_status.text = "Steps done: %d of %d." % [done.size(), STEPS.size()]
		_skip.disabled = true
		_show.disabled = true
		_back.disabled = false
		return
	var s: Array = STEPS[step]
	_count.text = "%d / %d" % [step + 1, STEPS.size()]
	_title.text = str(s[1])
	_text.text = str(s[2])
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
	var tabs := m.find_child("ToolTabs", true, false) as TabContainer
	match id:
		"open":
			return ed._files if ed.left_tab == "models" else ed._tab_btns.get("models")
		"variant":
			return ed._variant_btns[0] if not ed._variant_btns.is_empty() else null
		"colour":
			if tabs == null:
				return null
			var mt := tabs.get_node_or_null("Materials") as Control
			return mt if mt and tabs.get_current_tab_control() == mt else tabs.get_tab_bar()
		"part":
			return (ed.get_meta("prims") if ed.has_meta("prims") else null) if ed.left_tab == "shapes" else ed._tab_btns.get("shapes")
		"save":
			return ed._save_btn
		"game":
			return _show if str(m.adapter.get("id", "")) != "character" else m.find_child("PreviewBar", true, false)
		"compare":
			return ed.get_meta("variant_browser") if ed.left_tab == "models" else ed._tab_btns.get("models")
	return null


## Whether step `id` has been done.
func is_done(id: String) -> bool:
	var ed := _ed()
	if ed == null:
		return false
	var p := str(ed.path)
	match id:
		"open":
			if MeshIO.is_character(p) and p.get_file().get_basename() in Stage3D.characters():
				_char = p
				return true
		"variant":
			if _char != "" and p == _char and int(ed.variant) > 0:
				_variant = int(ed.variant)
				_parts0 = ed.parts().size()
				return true
		"colour":
			return _char != "" and p == _char and _recoloured(ed)
		"part":
			return _char != "" and p == _char and (ed.parts().any(func(q): return q.has_meta("bound_part")) or (_parts0 >= 0 and ed.parts().size() > _parts0))
		"save":
			if _char == "" or _variant <= 0 or p != _char or ed.dirty:
				return false
			return ModelOverride.saved_at(_char, _variant) >= _t0
		"game":
			return str(m.adapter.get("id", "")) == "character" and m.model.scene_is_gen()
		"compare":
			if _char == "":
				return false
			return (p == _char and int(ed.variant) != _variant) or (_variant > 0 and not _variant in ModelOverride.variants(_char))
	return false


## A material of the open character changed here (ECurves marks those it writes into model.json).
static func _recoloured(ed: Control) -> bool:
	for q in ed.parts():
		var mi := q as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mt := mi.get_surface_override_material(s)
			if mt == null:
				mt = mi.mesh.surface_get_material(s)
			if mt and mt.has_meta("mesh_editor_own"):
				return true
	return false


## Show me: the tab or panel step `step` is in opened (modelling in focus), its control outlined.
func show_me() -> void:
	if step >= STEPS.size():
		return
	var ed := _ed()
	if ed == null:
		return
	var id := str(STEPS[step][0])
	match id:
		"open", "compare":
			if m.model.stage != "model":
				m.focus("model")
			ed.set_left_tab("models")
		"variant", "save":
			m.focus("model")
		"colour":
			m.focus("model")
			var tabs := m.find_child("ToolTabs", true, false) as TabContainer
			var mt := tabs.get_node_or_null("Materials") if tabs else null
			if mt:
				tabs.current_tab = mt.get_index()
		"part":
			m.focus("model")
			ed.set_left_tab("shapes")
		"game":
			var id_ := _char.get_file().get_basename() if _char != "" else CHARACTER.get_file().get_basename()
			m.select("character", {"character": id_})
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
