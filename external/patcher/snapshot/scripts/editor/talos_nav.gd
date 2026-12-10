class_name TalosNav
extends RefCounted
## (Since 2026-12-09 the rail is gone from Talos's screens: each screen's header - header() - starts with an X that
## leaves Talos and its name as a drop-down of every tool; wrap() keeps the shortcuts. rail() stays for the Library.)
## Talos's navigation rail: one column down the left of every Talos screen
## listing every tool by icon and name - Morpheas first (the procedural assets,
## live: their code and their preview), the 3D tools (Meshes, Animation, Effects),
## then the data editor's pages (Dialogue, Chapters, Lore, Citizens) and,
## at the foot, the way out to the title screen. (The patch notes are the title
## screen's own: Patch Notes; the Mod Editor - Talos's tools on a mod - too.) The tool
## you're in is lit. Click another and you're there - no going back to a hub
## first (each screen asks about unsaved changes before it lets you go).
##   var root := TalosNav.wrap(UI.modal(...), "mesh", func(id): _guard(func(): TalosNav.open(get_tree(), id)))
##   (the screen's own header and body then go in `root`)

const EDITOR := "res://scenes/editor/editor.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"
## The rail's size, the same on every screen: it never moves or resizes
## (fixed font, text clipped, never scaled by the text-size setting).
const WIDTH := 92
const ITEM_H := 64
## Where it sits on screen (the full-screen frames' inside corner; the
## Library places its own rail there too).
const AT := Vector2(44, 44)

## [id, name, icon, keys, what it is]; "" separates the groups.
const TOOLS := [
	["morpheas", "Morpheas", "morpheas", "{key:talos_morpheas} / {key:talos_mesh}", "Morpheas: the game's assets - its procedural generators (ships, stations, monsters, towns, plants,\nanimals, rocks and your own: their code beside a viewport that rebuilds as you type, an inspector, a\ndebugger) and its models as ECurve objects (modelled with ECurves: objects of faces, edges and vertices;\nprimitives, materials, variants - {key:talos_mesh}). Saves into the game (or, in the Mod Editor, into your mod)."],
	"",
	["anim", "Animation", "anim", "{key:talos_anim}", "The animation editor: a character's clips on a timeline - pose its bones, key them,\nmake new clips. Saves into the game (or, in the Mod Editor, into your mod)."],
	["proteas", "Proteas", "text", "{key:talos_proteas}", "Proteas: the game's own code - a browser of every GDScript file, the code editor (completion, go to\ndefinition, find / replace, find in files), each file checked by GDScript's compiler as you type.\nSaves into the game (or your mod); the running game hot reloads it."],
	"",
	["fx", "Effects", "effects", "{key:talos_fx}", "The effects editor: the game's particle effects (explosions, dust, sparks, impacts) - their emitters,\ncolours over life, sizes, speeds - played as you change them. Saves into the game (or your mod)."],
	"",
	["dialogue", "Dialogue", "dialogue", "{key:talos_dialogue}", "Each stage of the main quest: its objective, rewards and the dialogue\nthat plays when it starts. Preview the dialogue in the game's own box."],
	["chapters", "Chapters", "ui_journal", "{key:talos_chapters}", "The titles of the main quest's chapters, as shown in the Automaton."],
	["lore", "Lore", "lore", "{key:talos_lore}", "The lore entries the player unlocks during the quest (titles and BBCode text)."],
	["citizens", "Citizens", "chat", "{key:talos_citizens}", "What Minoan citizens say when you click them: the Minoan words\nand their translation (shown in the event log)."],
]
## The pages the talos_* actions (Ctrl+1... by default) go to: Morpheas, then the data editor's pages, then Proteas
## (Ctrl+7 - Ctrl+6, the 2D game's sprites' page once, is free).
const PAGES := ["morpheas", "dialogue", "chapters", "lore", "citizens", "", "proteas"]
## The data editor's pages, in its tab order (DevMode.TABS; `page` indexes them).
const DATA_PAGES := ["dialogue", "chapters", "lore", "citizens"]
const SCENES := {"morpheas": "res://scenes/editor/morpheas.tscn", "fx": "res://scenes/editor/fx_editor.tscn", "anim": "res://scenes/editor/anim_editor.tscn", "proteas": "res://scenes/editor/proteas.tscn", "menu": MENU}
## The tools with scenes of their own (the host builds each the first time it's opened).
const TOOL_IDS := ["morpheas", "fx", "anim", "proteas"]
## Ids that name a part of a tool: "mesh" (F6, and what opened the ECurves editor before it was a part of
## Morpheas) - Morpheas, modelling.
const ALIASES := {"mesh": "morpheas"}

## Morpheas opened (standalone) for modelling: its ECurves first (read and cleared as it starts).
static var focus_model := false

## The data editor's page to open on (set when another tool sends you to one).
static var page := 0
## The tool Talos opens on (Morpheas; a data page when another screen sends you to one).
static var start := "morpheas"


## The rail, `current` lit; clicking a tool calls go(id) ("menu": the title screen).
## `keys`: the rail also answers the tools' shortcuts (Keybinds' talos_* actions: Ctrl+1-7, F4, F6, F7 by default)
## - not for the data editor, which has its own.
static func rail(current: String, go: Callable, keys := true) -> VBoxContainer:
	_warm()
	var box := VBoxContainer.new()
	box.name = "TalosNav"
	if keys:
		var k := Keys.new()
		k.go = go
		k.current = current
		box.add_child(k)
	box.custom_minimum_size.x = WIDTH
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.set_meta("fixed_font", true)   # (UI.scale_fonts leaves it alone)
	box.add_theme_constant_override("separation", 4)
	for t in TOOLS:
		if t is String:
			var sep := HSeparator.new()
			sep.add_theme_constant_override("separation", 10)
			box.add_child(sep)
			continue
		box.add_child(_item(t[0], t[1], t[2], EditorIcons.tip(t[1], t[3], t[4]), go))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	if SaveGame.talos_return:   # (opened from a game: leaving goes back to it)
		box.add_child(_item("menu", "Back", "exit", EditorIcons.tip("Back to the game", Keybinds.ref("talos_back"), "Back to your game, where you left it. Each tool asks about unsaved changes first;\nwhat you changed here applies to it.")
			, go))
	else:
		box.add_child(_item("menu", "Exit", "exit", EditorIcons.tip("Exit Talos", Keybinds.ref("talos_back"), "Back to the title screen. Each tool asks about unsaved changes first;\nedits already made apply to games started from here on.")
			, go))
	select(box, current)
	return box


static func _item(id: String, name: String, icon: String, tip: String, go: Callable) -> Button:
	var b := Button.new()
	b.name = "Nav_" + id
	b.text = name
	b.icon = EditorIcons.get_icon(icon)
	IconAnim.attach(b, icon)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(WIDTH, ITEM_H)
	b.clip_text = true   # (a long name can't widen the rail)
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", 14)
	EditorIcons.compact(b, 3)   # (tight insides: every tool's name fits the rail)
	b.tooltip_text = tip
	b.set_meta("talos_nav", id)
	b.pressed.connect(func():
		select(b.get_parent(), str(b.get_parent().get_meta("current", "")))   # (lit only when you get there)
		go.call(id))
	return b


## The tools' scenes, loaded in the background once Talos is open, so the
## first visit to each doesn't wait for its scripts and scene to load
## (~0.4-1 s the first time; then they're ready).
static func _warm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for path in [EDITOR] + SCENES.values():
		if path != MENU and not ResourceLoader.has_cached(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(path)


## Lights `current`'s button.
static func select(box: Node, current: String) -> void:
	if box == null or not is_instance_valid(box):
		return
	box.set_meta("current", current)
	for b in box.get_children():
		if b is Button:
			b.set_pressed_no_signal(b.get_meta("talos_nav", "") == current)


## A screen's column (since 2026-12-09 no rail beside it: the header's title is the drop-down that switches tools, its X
## leaves Talos): `root` (a full-screen modal's box) gets a column for the screen, which is returned - it keeps
## `current` and `go` (metas: the header finds them) and the tools' shortcuts (Keys).
static func wrap(root: VBoxContainer, current: String, go: Callable, keys := true) -> VBoxContainer:
	_warm()
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	root.add_child(row)
	var col := VBoxContainer.new()
	col.name = "TalosColumn"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	col.set_meta("talos_current", current)
	col.set_meta("talos_go", go)
	row.add_child(col)
	if keys:
		var k := Keys.new()
		k.name = "TalosKeys"
		k.go = go
		k.current = current
		col.add_child(k)
	return col


## (Live) A header whose switcher was made before it was a title-sized button with icons (no Arrow in it): the
## switcher made again in place (the screen's `_title`, if it keeps one, pointed at it); its Undo / Redo added if missing.
static func heal_title(screen: Node) -> void:
	var t := screen.find_child("TalosTitle", true, false) as MenuButton
	if t == null:
		return
	undo_buttons(t.get_parent())   # (the header's Undo / Redo: made if missing)
	if t.get_node_or_null("Arrow") != null:
		return
	var h := t.get_parent()
	var nh: HBoxContainer = header(t.text, "", t.get_theme_color("font_color"))[0]
	var nt := nh.get_node("TalosTitle")
	nh.remove_child(nt)
	h.add_child(nt)
	h.move_child(nt, t.get_index())
	h.remove_child(t)
	t.queue_free()
	nh.free()
	if screen.get("_title") == t:
		screen.set("_title", nt)


## (Live) A screen made with the rail before: the rail gone, its keys and its way to go kept on the screen's column,
## the header's title made the tools' drop-down and the X put before it. Nothing to do on a screen made after.
static func heal(screen: Node) -> void:
	if screen == null or not is_instance_valid(screen):
		return
	heal_title(screen)
	var rail := screen.find_child("TalosNav", true, false)
	if rail == null or rail.get_parent() == null:
		return
	var row := rail.get_parent()
	var col: Node = null
	for c in row.get_children():
		if c is VBoxContainer and c != rail:
			col = c
	if col == null:
		return
	var keys: Node = null
	for c in rail.get_children():
		if c is Keys:
			keys = c
	if keys != null:
		col.set_meta("talos_go", keys.go)
		rail.remove_child(keys)
		col.add_child(keys)
	elif not col.has_meta("talos_go"):
		return   # (no way to go known: left as it is)
	col.set_meta("talos_current", str(rail.get_meta("current", "")))
	for c in row.get_children():
		if c is VSeparator:
			row.remove_child(c)
			c.queue_free()
	row.remove_child(rail)
	rail.queue_free()
	var t := col.find_child("TalosTitle", true, false)
	if t is Label:
		var h := t.get_parent()
		var at := t.get_index()
		var built := header((t as Label).text, "", (t as Label).get_theme_color("font_color"))
		var nh: HBoxContainer = built[0]
		for n in ["TalosExit", "TalosTitle"]:
			var c := nh.get_node(n)
			nh.remove_child(c)
			h.add_child(c)
			h.move_child(c, at)
			at += 1
		nh.free()
		h.remove_child(t)
		t.queue_free()
		for n in ["TalosExit", "TalosTitle"]:
			_settle(h.get_node(n))


## The Talos host (editor_screen.gd: every tool kept, switched by showing
## one), or null when a tool runs as a scene of its own (tests).
static func host(tree: SceneTree) -> Node:
	var s := tree.current_scene
	if s != null and s.has_method("show_tool"):
		return s
	return tree.get_first_node_in_group("talos_host")   # (Talos over a game)


## The rail's click from a tool: in the host, straight there (the tool stays
## as it is, so nothing to ask); on its own, `guard` first (it asks about
## unsaved changes, then calls what it's given), then the tool's scene.
static func go(tree: SceneTree, id: String, guard := Callable()) -> void:
	var h := host(tree)
	if h:
		h.show_tool(id)
	elif guard.is_valid():
		guard.call(func(): open(tree, id))
	else:
		open(tree, id)


## A tool's scene: the one loaded in the background (_warm) if it's there.
static func scene(path: String) -> PackedScene:
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		var r := ResourceLoader.load_threaded_get(path)
		if r is PackedScene:
			return r
	return load(path)


## Leaves Talos: back to the game it was opened from (SaveGame.open_talos),
## else to the title screen.
static func leave(tree: SceneTree) -> void:
	if SaveGame.close_talos():
		return   # (Talos was over the game: the game, as it was)
	if SaveGame.talos_return and SaveGame.return_from_talos():
		return
	tree.change_scene_to_file(MENU)


## Goes to tool `id` (a data-editor page, a tool, or "menu").
static func open(tree: SceneTree, id: String) -> void:
	var h := host(tree)
	if h:
		h.show_tool(id)   # ("menu": the host's exit - it asks about unsaved changes, then leave())
		return
	if id == "menu":
		leave(tree)
		return
	if ALIASES.has(id):
		focus_model = id == "mesh"
		id = ALIASES[id]
	if id in DATA_PAGES:
		page = DATA_PAGES.find(id)
		start = id
		tree.change_scene_to_file(EDITOR)
	elif SCENES.has(id):
		tree.change_scene_to_file(SCENES[id])


## A screen's header: an X (leaves Talos, as Esc does), its name - in Talos the drop-down that switches between its
## tools - and a line beside it, `note`, for status messages; the screen's own buttons go after it.
## Out of Talos (the patch notes, the mods screen) the name is a plain title and there's no X.
## Returns [header, note label].
static func header(title: String, note: String, accent: Color) -> Array:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var x := Button.new()
	x.name = "TalosExit"
	x.icon = EditorIcons.get_icon("close")
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(32, 32)
	x.expand_icon = false
	x.tooltip_text = EditorIcons.tip("Exit Talos", Keybinds.ref("talos_back"), "Back to the title screen (or the game Talos was opened over). Each tool asks about unsaved\nchanges first.")
	x.pressed.connect(func(): _go_from(x, "menu"))
	h.add_child(x)
	# (the tools' switcher: a drop-down button the size of the title it replaced - the tool's icon, its name, an arrow;
	# out of Talos a plain title - _settle)
	var t := MenuButton.new()
	t.name = "TalosTitle"
	t.flat = false
	t.focus_mode = Control.FOCUS_NONE
	t.add_theme_font_size_override("font_size", TITLE_PX)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		t.add_theme_color_override(st, accent)
	t.add_theme_constant_override("h_separation", 8)
	t.tooltip_text = EditorIcons.tip("Switch tool", "{key:talos_morpheas}-{key:talos_proteas} / {key:talos_fx} / {key:talos_mesh} / {key:talos_anim}", "Talos's tools: pick one to go there (each keeps what it has open).")
	var arrow := TextureRect.new()
	arrow.name = "Arrow"
	arrow.texture = big_icon("down", 20)
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	arrow.offset_left = -ARROW_W
	arrow.offset_right = -6
	t.add_child(arrow)
	set_title(t, title)
	var pop := t.get_popup()
	pop.add_theme_font_size_override("font_size", 16)
	var ids: Array = []
	for e in TOOLS:
		if e is String:
			pop.add_separator()
			continue
		pop.add_icon_item(EditorIcons.get_icon(str(e[2])), "%s    %s" % [e[1], Keybinds.fill(str(e[3]))], ids.size())
		ids.append(str(e[0]))
	t.set_meta("talos_ids", ids)
	pop.id_pressed.connect(func(i: int): _go_from(t, str(ids[i])))
	t.about_to_popup.connect(func(): _mark_current(t))
	h.add_child(t)
	undo_buttons(h)
	var n := UI.label(note, 14, UI.TEXT_DIM)
	n.name = "TalosNote"
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(n)
	for c in [x, t]:
		c.tree_entered.connect(_settle.bind(c), CONNECT_DEFERRED)
	return [h, n]


## The column of Talos this header is in (wrap's: its `talos_go`) - null out of Talos.
static func _column_of(n: Node) -> Node:
	var p := n.get_parent() if n else null
	while p != null:
		if p.has_meta("talos_go"):
			return p
		p = p.get_parent()
	return null


## The header's Undo and Redo (made if missing, after the tools' switcher): the open tool's history - its
## `undo_steps()` ([the step Undo would take back, the step Redo would do again] by name, null: none), `undo()`,
## `redo()` - each disabled with nothing to take back or do, its tooltip naming the step; hidden where the screen
## has no history. Kept up to date by a timer of the header's (a fifth of a second).
static func undo_buttons(h: Node) -> void:
	if h.get_node_or_null("TalosUndo") != null:
		return
	var t := h.get_node_or_null("TalosTitle")
	var at := t.get_index() + 1 if t else h.get_child_count()
	for d in [["TalosUndo", "undo", true], ["TalosRedo", "redo", false]]:
		var b := Button.new()
		b.name = d[0]
		b.icon = EditorIcons.get_icon(d[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(32, 32)
		b.expand_icon = false
		b.disabled = true
		b.pressed.connect(_undo_from.bind(b, d[2]))
		h.add_child(b)
		h.move_child(b, at)
		at += 1
	var tick := Timer.new()
	tick.name = "TalosUndoTick"
	tick.wait_time = 0.2
	tick.autostart = true
	tick.timeout.connect(undo_state.bind(h))
	h.add_child(tick)
	undo_state.call_deferred(h)


## The screen whose history the header's Undo / Redo act on: the nearest above `n` with `undo_steps` - null none.
static func _undo_target(n: Node) -> Node:
	var p := n.get_parent() if n else null
	while p != null:
		if p.has_method("undo_steps") and p.has_method("undo") and p.has_method("redo"):
			return p
		p = p.get_parent()
	return null


static func _undo_from(b: Node, back: bool) -> void:
	var tg := _undo_target(b)
	if tg == null:
		return
	if back:
		tg.undo()
	else:
		tg.redo()
	undo_state(b.get_parent())


## The header's Undo / Redo brought up to the screen's history: enabled, named, shown.
static func undo_state(h: Node) -> void:
	if h == null or not is_instance_valid(h) or not h.is_inside_tree():
		return
	var u := h.get_node_or_null("TalosUndo") as Button
	var r := h.get_node_or_null("TalosRedo") as Button
	if u == null or r == null:
		return
	var tg := _undo_target(h)
	u.visible = tg != null
	r.visible = tg != null
	if tg == null:
		return
	var st: Array = tg.undo_steps()
	var un: Variant = st[0] if st.size() > 0 else null
	var rn: Variant = st[1] if st.size() > 1 else null
	u.disabled = un == null
	r.disabled = rn == null
	var ut := EditorIcons.tip("Undo: %s" % un if un != null else "Undo", Keybinds.ref("talos_undo"), "Takes back the last edit (in Edit mode: the object's last edit)." if un != null else "Nothing to undo.")
	var rt := EditorIcons.tip("Redo: %s" % rn if rn != null else "Redo", Keybinds.ref("talos_redo"), "Does again what Undo took back." if rn != null else "Nothing to redo.")
	if u.tooltip_text != ut:
		u.tooltip_text = ut
	if r.tooltip_text != rt:
		r.tooltip_text = rt


## The header's title-sized drop-down's font size (the title label's it replaced) and the room its arrow takes.
const TITLE_PX := 24
const ARROW_W := 30


## The switcher's text and its tool's icon (the rail's, as big as the text): `title` - the screen's name.
static func set_title(t: Button, title: String) -> void:
	t.text = title
	if t is MenuButton and not (t as MenuButton).disabled:
		t.icon = big_icon(tool_icon(title), TITLE_PX + 6)


## The icon of the tool called `title` (its TOOLS entry by name; ECurves - Morpheas's) - "" none.
static func tool_icon(title: String) -> String:
	var low := title.strip_edges().to_lower()
	if low == "ecurves":
		return "morpheas"
	for e in TOOLS:
		if e is Array and (str(e[1]).to_lower() == low or str(e[0]) == low):
			return str(e[2])
	return ""


## EditorIcons' icon `name` drawn `px` points square (its high-density picture, sized up for a title) - null none.
static func big_icon(name: String, px: int) -> Texture2D:
	var src := EditorIcons.get_icon(name) if name != "" else null
	if src == null:
		return null
	var img := src.get_image()
	if img == null:
		return src
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(px, px))
	return t


## The X and the title as where they are wants them: in Talos the X and the drop-down; out of it neither (a title).
static func _settle(c: Node) -> void:
	if c == null or not is_instance_valid(c):
		return
	var in_talos := _column_of(c) != null
	if c.name == "TalosExit":
		(c as Control).visible = in_talos
		if in_talos and SaveGame.talos_return:
			(c as Button).tooltip_text = EditorIcons.tip("Back to the game", Keybinds.ref("talos_back"), "Back to your game, where you left it. Each tool asks about unsaved changes first;\nwhat you changed here applies to it.")
	elif c is MenuButton:
		var t := c as MenuButton
		t.disabled = not in_talos
		t.flat = not in_talos   # (out of Talos: a plain title)
		var arrow := t.get_node_or_null("Arrow") as Control
		if arrow:
			arrow.visible = in_talos
		if in_talos and not t.has_meta("arrow_room"):   # (room on the right for its arrow: the theme's boxes, wider)
			t.set_meta("arrow_room", true)
			for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				var sb := t.get_theme_stylebox(st)
				if sb:
					sb = sb.duplicate()
					sb.content_margin_right = maxf(sb.content_margin_right, 0.0) + ARROW_W
					t.add_theme_stylebox_override(st, sb)
		set_title(t, t.text)
		if not in_talos:
			t.icon = null
			t.tooltip_text = ""
			t.set_meta("no_tip", true)   # (a plain title out of Talos: nothing to use, no tooltip - PinTips, test_tooltips)
		elif t.has_meta("no_tip"):
			t.remove_meta("no_tip")


## The drop-down's tool showing ticked.
static func _mark_current(t: MenuButton) -> void:
	var col := _column_of(t)
	var cur := str(col.get_meta("talos_current", "")) if col else ""
	if cur in DATA_PAGES:
		cur = DATA_PAGES[page] if page >= 0 and page < DATA_PAGES.size() else cur
	var ids: Array = t.get_meta("talos_ids", [])
	var pop := t.get_popup()
	for i in pop.item_count:
		var id := pop.get_item_id(i)
		if pop.is_item_separator(i) or id < 0 or id >= ids.size():
			continue
		pop.set_item_disabled(i, str(ids[id]) == cur)


## Goes to tool `id` ("menu": out of Talos) from a header's button: through its screen's `go` (which asks about
## unsaved changes where it must).
static func _go_from(n: Node, id: String) -> void:
	var col := _column_of(n)
	if col == null:
		return
	var go: Callable = col.get_meta("talos_go")
	if go.is_valid():
		go.call(id)


## The tools' shortcuts, wherever you are in Talos (before the tool's own keys:
## Ctrl+digit isn't a room or a zoom here).
class Keys extends Node:
	## The tools' actions (Keybinds, group Talos) and where each goes.
	const TOOL_KEYS := {"talos_morpheas": "morpheas", "talos_dialogue": "dialogue", "talos_chapters": "chapters", "talos_lore": "lore",
		"talos_citizens": "citizens", "talos_proteas": "proteas", "talos_fx": "fx", "talos_mesh": "mesh", "talos_anim": "anim"}
	var go: Callable
	var current := ""

	func _input(event: InputEvent) -> void:
		var k := event as InputEventKey
		if k == null or not k.pressed or k.echo or not is_visible_in_tree_safe():
			return
		var id := ""
		for a in TOOL_KEYS:   # (Keybinds' actions - Settings > Controls)
			if Keybinds.pressed(k, a):
				id = TOOL_KEYS[a]
		if id == "" or id == current:
			return
		get_viewport().set_input_as_handled()
		go.call(id)

	func is_visible_in_tree_safe() -> bool:
		var p := get_parent() as Control
		return p != null and p.is_visible_in_tree()
