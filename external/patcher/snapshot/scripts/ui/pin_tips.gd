class_name PinTips
extends CanvasLayer
## The game's one tooltip, everywhere (the autoload Tips: the title, the menus, the HUD, the Automaton,
## Talos, the Mod Editor, the Live Editor). It takes over every tooltip (a control's tooltip_text or
## _get_tooltip(), or a "tip_fn" meta Callable(local_pos) -> String for per-item tips) - Godot's own
## never shows (project.godot: gui/timers/tooltip_delay_sec far off) - and draws its own:
##   - after HOVER seconds over a control: its tooltip (title, shortcut, description) with a bar
##     filling toward pinning;
##   - after PIN more seconds: the tooltip pins - it stays (and can be clicked) until its ✕ is
##     pressed, it's right-clicked, you click outside it, or another tooltip opens;
##   - one at a time: a new one closes the one before (pinned or not), and waits its full HOVER
##     (and GAP more after one has just closed) - never one straight after another;
##   - none in a work area marked "no_tip" (the code and the previews);
##   - about the thing under the mouse: the control itself (or what it lets the mouse through to
##     that isn't a container) - never the panel or row around it (a panel's tooltip is on its title);
##   - every tooltip links to the documentation (EditorDocs): the section its title is about and
##     the screen's own - a screen says which with install() (a Scope under it).
## Tooltip text format: "Title      [keys]\nDescription..." (EditorIcons.tip).

const HOVER := 0.45
const GAP := 0.3                    # (more seconds before the next, after one has just closed)
const PIN := 12.0                   # seconds of hovering (after it shows) until it pins
const WIDTH := 460.0
const PIC := 280.0                  # an item's picture in its tooltip
const TipView := preload("res://scripts/ui/tip_view.gd")

## The documentation section for the screen under the mouse (always linked), and its book.
var screen_doc := "guide"
var book := EditorDocs.GAME
var _text := ""                     # the tooltip under the mouse
var _t := 0.0
var _panel: PanelContainer
var _bar: ColorRect
var _pinned_text := ""             # don't re-show the one just pinned until the mouse leaves
var _src: Control                   # the control the tooltip belongs to
var _used: Control                  # just clicked: no tooltip for it until the mouse leaves it


## A screen's say in the tooltips over it: the documentation they link to (its section, its book)
## and F1's page. The one nearest above the control under the mouse counts; none: the game's guide.
class Scope extends Node:
	var screen_doc := "overview"
	var book := EditorDocs.GAME
	## F1 opens the guide at the page this returns (paused or not).
	var f1_page := Callable()


## The tooltips over `owner` link to `doc` in `book_file` (EditorDocs.FILE - the editor screens - or
## EditorDocs.GAME - the game). Returns its Scope (screen_doc changed as the screen's tool changes).
static func install(owner: Node, doc: String, book_file := EditorDocs.FILE) -> Scope:
	var sc := Scope.new()
	sc.name = "TipScope"
	sc.screen_doc = doc
	sc.book = book_file
	owner.add_child(sc)
	owner.set_meta("tip_scope", sc)
	return sc


## The one tooltip (the autoload).
static func one() -> PinTips:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_node_or_null("Tips") as PinTips if t else null


var _scope: Scope                   # the screen's, over the control under the mouse (null: the game's guide)
## (tests: the control under the mouse - a headless run has no mouse)
var probe: Control
var _wait := HOVER                  # (hovering till this one shows: HOVER, and GAP more after one has just closed)


func _ready() -> void:
	layer = 125   # (over every screen and the documentation window; under the CRT filter and the fades)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	# Typing hides the tooltip that's waiting or showing (pinned ones stay).
	if event is InputEventKey and event.pressed and not Keybinds.pressed(event, "help"):
		var f := get_viewport().gui_get_focus_owner()
		if f is LineEdit or f is TextEdit:
			_hide()
			_t = 0.0
	# Pinned tooltips close on a right-click (anywhere), or a click outside them.
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		# Using a control: its tooltip goes away until the mouse leaves it.
		_hide()
		_t = 0.0
		if _src != null and is_instance_valid(_src) and _src.get_global_rect().has_point(mb.position):
			_used = _src
	if mb and mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		var on_tip := false
		for n in get_tree().get_nodes_in_group("pin_tip"):
			if n == _panel or n.is_queued_for_deletion():
				continue
			var inside: bool = (n as Control).get_global_rect().has_point(mb.position)
			if mb.button_index == MOUSE_BUTTON_RIGHT or not inside:
				n.queue_free()
				_pinned_text = ""
			if inside:
				on_tip = true
		if on_tip and mb.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()   # (that right-click was for the tooltip)
		return
	var k := event as InputEventKey
	var f1: Callable = _scope.f1_page if _scope and is_instance_valid(_scope) else Callable()
	if f1.is_valid() and k and k.pressed and not k.echo and Keybinds.pressed(k, "help"):
		var page: String = f1.call()
		if page != "":
			EditorDocs.open(self, page, book)
			get_viewport().set_input_as_handled()


## The tooltip of the control under the mouse (taking it over from Godot).
## True while you're busy with the GUI: a drop-down list or menu is open,
## or a mouse button is held (dragging a slider, scrolling, drawing...).
func _busy() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)


## The window under the mouse: a menu's, a pop-up's, a dialog's (an embedded window) or the game's own.
func _window() -> Viewport:
	var root := get_tree().root
	var ws := root.get_embedded_subwindows()
	for i in range(ws.size() - 1, -1, -1):
		var w: Window = ws[i]
		if w == _tip_win:
			continue
		# (asked of the window itself: the game's window doesn't follow the mouse while it's over a menu)
		if w.visible and Rect2(Vector2.ZERO, Vector2(w.size)).has_point(w.get_mouse_position()):
			return w
	return root


## A tooltip over a menu or a pop-up (an embedded window - drawn over the game's): in a window of its own over it,
## never taking the focus (the menu stays open) - one inside the menu's own would be cut off at its edges.
var _tip_win: Window
var _src_win: Window   # (a menu's item the tooltip's about: the menu)


## The mouse over a menu, in the game's window: from the menu itself (the game's window doesn't follow the mouse
## while it's over a menu - its own idea of it is where the mouse was before).
func _mouse_over_menu() -> Vector2:
	var w: Window = _src_win if _src_win != null and is_instance_valid(_src_win) else null
	if w == null and _src != null and is_instance_valid(_src):
		w = _src.get_viewport() as Window
	if w != null and w != get_tree().root:
		return Vector2(w.position) + w.get_mouse_position()
	return get_tree().root.get_mouse_position()


func _tip_window() -> Window:
	if _tip_win == null or not is_instance_valid(_tip_win):
		_tip_win = Window.new()
		_tip_win.name = "PinTipWindow"
		_tip_win.borderless = true
		_tip_win.unfocusable = true
		_tip_win.transparent = true
		_tip_win.transparent_bg = true
		_tip_win.popup_window = false
		_tip_win.visible = false
		_tip_win.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child(_tip_win)
	_tip_win.always_on_top = true   # (over the menu it's about - never under it)
	return _tip_win


func _hovered_tip() -> String:
	var vp := _window()
	if _busy():
		return ""
	_src_win = null
	if vp is PopupMenu and (probe == null or not is_instance_valid(probe)):
		# (a menu's item: its own tooltip - titled by the item's words when it has no title of its own)
		var pm := vp as PopupMenu
		var it := pm.get_focused_item()
		if it < 0 or pm.get_item_tooltip(it) == "":
			return ""
		_src = null
		_src_win = pm
		var tip := pm.get_item_tooltip(it)
		return tip if tip.contains("\n") else "%s\n%s" % [pm.get_item_text(it), tip]
	var c := probe if probe != null and is_instance_valid(probe) else vp.gui_get_hovered_control()
	# Typing into a field: no tooltip for it (nor for the spin box around it).
	var focus := vp.gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		var n: Node = c
		while n != null:
			if n == focus or n == focus.get_parent() and n is SpinBox:
				return ""
			n = n.get_parent()
	set_meta("pic_fn", null)
	set_meta("view_fn", null)
	if c == null or _is_ours(c):
		return ""
	# A work area marked bare ("no_tip" - the code, the previews): no tooltip anywhere in it.
	var bare: Node = c
	while bare != null:
		if bare.has_meta("no_tip"):
			return ""
		bare = bare.get_parent()
	# The control under the mouse - and up from it only through what's part of it (an icon, a label in a
	# button), never into a container: a panel's or a row's tooltip is on its title, not over its space.
	var start := c
	while c != null:
		if (c is Container or c is Panel) and not c.has_meta("tip_fn"):
			# (a panel or a row: its own tooltip only on the label naming it - over its space, nothing)
			return _row_label_tip(c) if c == start else ""
		var t := _tip_of(c)
		if t != "" or c is ItemList or c is Tree or c is TabBar or c.has_meta("tip_fn"):
			return t   # (a list between its items, a tab bar between its tabs: nothing - not the list's own)
		c = c.get_parent() as Control
	return ""


## `c`'s own tooltip, the part under the mouse's for a list, a tree, a tab bar or a "tip_fn" (and its picture).
func _tip_of(c: Control) -> String:
	if c is ItemList and not c.has_meta("tip_fn"):
		# (a list's items: each its own tooltip, its picture big - the list's own never over them; it's on
		# the list's tab)
		var il := c as ItemList
		if il.tooltip_text != "":
			il.tooltip_text = ""
		var i := il.get_item_at_position(il.get_local_mouse_position(), true)
		if i < 0 or il.get_item_tooltip(i) == "":
			return ""
		_src = c
		var pf: Callable = (func(): return (il.get_meta("tip_pic") as Callable).call(i)) if il.has_meta("tip_pic") else (func(): return il.get_item_icon(i))
		set_meta("pic_fn", pf)
		if il.has_meta("tip_view"):
			set_meta("view_fn", func(): return (il.get_meta("tip_view") as Callable).call(i))
		return il.get_item_tooltip(i)
	var at := c.get_local_mouse_position()
	if c.has_meta("tip_fn"):
		var t: String = (c.get_meta("tip_fn") as Callable).call(at)
		if t != "":
			_src = c
			var cc := c
			if c.has_meta("tip_pic"):
				set_meta("pic_fn", func(): return (cc.get_meta("tip_pic") as Callable).call(at))
			if c.has_meta("tip_view") and (cc.get_meta("tip_view") as Callable).call(at, true) == true:
				set_meta("view_fn", func(): return (cc.get_meta("tip_view") as Callable).call(at, false))
		return t
	if c.tooltip_text != "":
		c.set_meta("tip", c.tooltip_text)
		c.tooltip_text = ""   # (kept by us: Godot's own never shows it)
	if c.has_meta("tip") and str(c.get_meta("tip")) != "":
		if c is Tree or c is TabBar:
			pass   # (theirs only over an item: below)
		else:
			_src = c
			return _titled(c, str(c.get_meta("tip")))
	# A control's own words for the part under the mouse (a tab's, a tree row's, a code line's: _get_tooltip()).
	var g := c.get_tooltip(at)
	if g != "":
		_src = c
	return g


## A plain tooltip (one line, no title of its own - the game's menus') titled by its control's own words
## (a button's "START GAME": "Start Game"), the line under it - every tooltip in one form.
static func _titled(c: Control, tip: String) -> String:
	if tip.contains("\n"):
		return tip
	var words = c.get("text")
	if words is String and (words as String).strip_edges() != "" and (words as String).length() <= 40 and (words as String).strip_edges() != tip.strip_edges():
		return "%s\n%s" % [(words as String).strip_edges().capitalize(), tip]
	return tip


## A row's tooltip over the label naming it (a label lets the mouse through to its row): the row's own
## tooltip when the mouse is on a label in it that has none - over the row's empty space, nothing.
func _row_label_tip(row: Control) -> String:
	if row is PanelContainer or row is ScrollContainer or row is TabContainer or row is SplitContainer or row is Panel:
		return ""   # (a panel: its tooltip on its title)
	var own := ""
	if row.tooltip_text != "":
		row.set_meta("tip", row.tooltip_text)
		row.tooltip_text = ""
	own = str(row.get_meta("tip", ""))
	var m := row.get_global_mouse_position()
	for k in row.get_children():
		if k is Label and (k as Label).is_visible_in_tree() and (k as Label).get_global_rect().has_point(m):
			var lt := (k as Label).tooltip_text if (k as Label).tooltip_text != "" else str(k.get_meta("tip", ""))
			if lt != "":
				_src = row
				return lt
			if own != "":
				_src = row
				return own
	return ""


## The screen under the mouse's Scope (the nearest above its control) - its docs for the tooltip.
func _pick_scope() -> void:
	var n: Node = _src if _src != null and is_instance_valid(_src) else (probe if probe != null and is_instance_valid(probe) else _window().gui_get_hovered_control())
	_scope = null
	while n != null:
		if n.has_meta("tip_scope") and is_instance_valid(n.get_meta("tip_scope")):
			_scope = n.get_meta("tip_scope")
			break
		n = n.get_parent()
	screen_doc = _scope.screen_doc if _scope else "guide"
	book = _scope.book if _scope else EditorDocs.GAME


func _is_ours(c: Control) -> bool:
	var n: Node = c
	while n != null:
		if n == self or n.is_in_group("pin_tip") or n.is_in_group("archive_window"):
			return true
		n = n.get_parent()
	return false


func _process(delta: float) -> void:
	# Over Talos opened over a game (SaveGame.open_talos: its layer and every one in it lifted by TALOS_LAYER) the
	# tooltip is lifted too - else it was drawn under the editor, never seen.
	var lift := SaveGame.TALOS_LAYER if SaveGame.talos_overlay() != null else 0
	if layer != 125 + lift:
		layer = 125 + lift
	# A tooltip over a menu: its window as big as the tooltip (it grows as its text lays out), inside the game's.
	if _tip_win and is_instance_valid(_tip_win) and _tip_win.visible:
		for n in _tip_win.get_children():
			if n is Control and not n.is_queued_for_deletion():
				var nc := n as Control
				if not nc.size.is_equal_approx(nc.get_combined_minimum_size()):
					nc.reset_size()   # (shrunk to its text once that's laid out)
				var want := Vector2i(nc.size.ceil())
				if _tip_win.size != want:
					_tip_win.size = want
				var rv := get_tree().root.get_visible_rect().size
				var at := Vector2(_tip_win.position)
				at.x = minf(at.x, rv.x - 8 - want.x)
				at.y = minf(at.y, rv.y - 8 - want.y)
				var to := Vector2i(at.max(Vector2(8, 8)))
				if _tip_win.position != to:
					_tip_win.position = to   # (kept inside the game's window, all of it)
	# A tooltip over a menu goes with the menu (its window hidden once no menu / pop-up is open).
	if _tip_win and is_instance_valid(_tip_win) and _tip_win.visible:
		var any_popup := get_tree().root.get_embedded_subwindows().any(func(w): return w != _tip_win and w.visible and w is Popup)
		if not any_popup:
			for n in _tip_win.get_children():
				n.queue_free()
			_tip_win.hide()
			if _panel and _panel.get_parent() == _tip_win:
				_panel = null
	# Pinned tooltips close with the screen their control was on.
	for n in get_tree().get_nodes_in_group("pin_tip"):
		if n != _panel and n.has_meta("src"):
			var sc: Variant = n.get_meta("src")
			if not is_instance_valid(sc) or not (sc as Control).is_visible_in_tree():
				n.queue_free()
	var tip := _hovered_tip()
	if tip.contains("{key"):
		tip = Keybinds.fill(tip)   # (a shortcut named by its action: its key now - rebound in Settings > Controls, read right)
	_pick_scope()
	if _used != null and (not is_instance_valid(_used) or _src != _used or tip == ""):
		if not _busy():
			_used = null    # the mouse left the control you used
	if _used != null and is_instance_valid(_used) and _src == _used:
		tip = ""
	if tip != _text:
		_text = tip
		_t = 0.0
		_wait = HOVER + (GAP if _panel != null else 0.0)   # (one just closed: a breath before the next)
		_hide()
		if tip != _pinned_text:
			_pinned_text = ""
	if _text == "" or _text == _pinned_text:
		return
	_t += delta
	if _t >= _wait and _panel == null:
		_close_pinned()   # a new tooltip replaces the one pinned before
		_panel = _make(_text, false)
		_place(_panel)
	_update_pics()
	if _panel:
		var k := clampf((_t - _wait) / PIN, 0.0, 1.0)
		_bar.size.x = (_panel.size.x - 20.0) * k
		if k >= 1.0:
			_pin(_panel)
			_pinned_text = _text
			_panel = null


## How many of the screen's pixels one of the interface's is (a big screen, the interface scaled up: 2...).
static func screen_scale(n: Node) -> float:
	var w := n.get_tree().root
	var s := w.content_scale_factor
	if w.content_scale_size.y > 0 and w.content_scale_mode != Window.CONTENT_SCALE_MODE_DISABLED:
		s *= float(w.size.y) / float(w.content_scale_size.y)
	return maxf(s, 1.0)


## Tooltips' pictures: the item's better picture once it's made (a big one drawn in the background).
func _update_pics() -> void:
	for n in get_tree().get_nodes_in_group("pin_tip"):
		if not n.has_meta("pic"):
			continue
		var pic = n.get_meta("pic")
		if not is_instance_valid(pic):
			continue
		var fn: Callable = (pic as Node).get_meta("pic_fn")
		if not fn.is_valid():
			continue
		var tex = fn.call()
		if tex is Texture2D and tex != (pic as TextureRect).texture:
			(pic as TextureRect).texture = tex
			(pic as Control).visible = true


## Closes every pinned tooltip.
func _close_pinned() -> void:
	for n in get_tree().get_nodes_in_group("pin_tip"):
		if n != _panel:
			n.queue_free()


func _hide() -> void:
	if _panel:
		_panel.queue_free()
		_panel = null
	if _tip_win and is_instance_valid(_tip_win) and _tip_win.visible:
		var left := _tip_win.get_children().filter(func(n): return not n.is_queued_for_deletion())
		if left.is_empty():
			_tip_win.hide()


## Shrinks a panel to its content once its text has wrapped (rich text
## measures its height only after it knows its width).
func _fit(p: Control) -> void:
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(p):
			return
		p.reset_size()


## Shows a pinned tooltip once it has shrunk to its content.
func _reveal(p: Control) -> void:
	await _fit(p)
	if is_instance_valid(p):
		p.modulate.a = 1.0


func _place(p: Control) -> void:
	await _fit(p)
	if not is_instance_valid(p):
		return
	if p.get_parent() == _tip_win:
		# (over a menu: its own window at the mouse, kept inside the game's)
		var root := get_tree().root
		var rv := root.get_visible_rect().size
		var mouse := _mouse_over_menu()
		var at := mouse + Vector2(18, 22)
		var mw: Window = _src_win if _src_win != null and is_instance_valid(_src_win) else (_src.get_viewport() as Window if _src != null and is_instance_valid(_src) else null)
		if mw != null and mw != root and mw.visible:
			# (beside the menu, level with the item under the mouse: right of it - no room, left of it - never over it)
			var mr := Rect2(Vector2(mw.position), Vector2(mw.size))
			at = Vector2(mr.end.x + 8, mouse.y - 14)
			if at.x + p.size.x > rv.x - 8:
				at.x = mr.position.x - 8 - p.size.x
			if at.x < 8:
				at = mouse + Vector2(18, 22)   # (no room either side: by the mouse)
			if at.y + p.size.y > rv.y - 8:
				at.y = rv.y - 8 - p.size.y
		else:
			if at.x + p.size.x > rv.x - 8:
				at.x = rv.x - 8 - p.size.x
			if at.y + p.size.y > rv.y - 8:
				at.y = mouse.y - p.size.y - 12
		p.position = Vector2.ZERO
		_tip_win.size = Vector2i(p.size.ceil())
		_tip_win.position = Vector2i(at.max(Vector2(8, 8)))
		_tip_win.show()
		p.modulate.a = 1.0
		return
	var w := p.get_viewport()
	var vp := w.get_visible_rect().size
	var m := w.get_mouse_position() + Vector2(18, 22)
	if m.x + p.size.x > vp.x - 8:
		m.x = vp.x - 8 - p.size.x
	if m.y + p.size.y > vp.y - 8:
		m.y = w.get_mouse_position().y - p.size.y - 12
	p.position = m.max(Vector2(8, 8))
	p.modulate.a = 1.0


## Parses "Title      [keys]\nbody" -> [title, keys, body].
static func parse(tip: String) -> Array:
	var lines := tip.split("\n", true, 1)
	var head := lines[0]
	var keys := ""
	var i := head.find("      [")
	if i >= 0 and head.ends_with("]"):
		keys = head.substr(i + 7, head.length() - i - 8)
		head = head.substr(0, i)
	if keys.contains("{key"):
		keys = Keybinds.fill(keys)
	return [head.strip_edges(), keys, lines[1] if lines.size() > 1 else ""]


func _make(tip: String, pinned: bool) -> PanelContainer:
	var parts := parse(tip)
	var p := PanelContainer.new()
	p.add_to_group("pin_tip")
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(NeonTheme.BG, 0.97)
	sb.border_color = Color(NeonTheme.HEAD, 0.85) if not pinned else Color(1.0, 0.75, 0.3, 0.95)
	sb.set_border_width_all(2 if pinned else 1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(WIDTH, 0)
	p.modulate.a = 0.0   # shown once it's laid out and in place (see _place, _pin)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE if not pinned else Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var t := Label.new()
	t.text = parts[0]
	t.add_theme_font_override("font", NeonTheme.heavy_font())
	t.add_theme_font_size_override("font_size", 16)
	t.add_theme_color_override("font_color", NeonTheme.HEAD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(t)
	if parts[1] != "":
		var k := Label.new()
		k.text = " " + parts[1] + " "
		k.add_theme_font_size_override("font_size", 14)
		k.add_theme_color_override("font_color", Color(0.08, 0.06, 0.02))
		var ks := StyleBoxFlat.new()
		ks.bg_color = Color(1.0, 0.8, 0.4)
		ks.set_corner_radius_all(4)
		ks.set_content_margin_all(2)
		k.add_theme_stylebox_override("normal", ks)
		k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(k)
	if pinned:
		var x := CloseX.new()
		x.pressed.connect(p.queue_free)
		head.add_child(x)
	var pf = get_meta("pic_fn") if has_meta("pic_fn") else null
	var vf = get_meta("view_fn") if has_meta("view_fn") else null
	if vf is Callable and (vf as Callable).is_valid():
		# (the item itself, turning slowly - drawn at the screen's pixels)
		var tv: TextureRect = TipView.new()
		tv.name = "View"
		tv.custom_minimum_size = Vector2(PIC, PIC)
		tv.source = vf
		tv.fallback = (pf as Callable).call() if pf is Callable and (pf as Callable).is_valid() else null
		v.add_child(tv)
		p.set_meta("view_fn", vf)
		p.set_meta("pic_fn", pf)
	elif pf is Callable and (pf as Callable).is_valid():
		# (an item's picture, big: what it is at a glance - a better one swapped in when it's made)
		var pic := TextureRect.new()
		pic.name = "Pic"
		pic.custom_minimum_size = Vector2(PIC, PIC)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.texture = (pf as Callable).call()
		pic.set_meta("pic_fn", pf)
		pic.visible = pic.texture != null
		if pic.texture:
			# (never bigger than its own pixels on the screen: not blurred)
			var sc := screen_scale(self)
			var px := minf(PIC, minf(pic.texture.get_width(), pic.texture.get_height()) / sc)
			pic.custom_minimum_size = Vector2(px, px)
		v.add_child(pic)
		p.set_meta("pic", pic)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(WIDTH - 20, 0)
	body.add_theme_font_size_override("normal_font_size", 14)
	body.add_theme_color_override("default_color", NeonTheme.TEXT)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE if not pinned else Control.MOUSE_FILTER_STOP
	body.text = str(parts[2]).replace("[", "[lb]")
	v.add_child(body)
	# Links to the documentation: the topic, and this screen's section.
	EditorDocs.use(book)
	var links := []
	var topic := EditorDocs.topic(parts[0])
	for id in [topic, screen_doc, "tooltips" if book == EditorDocs.FILE else "guide-tooltips"]:
		if id != "" and EditorDocs.has(id) and not id in links:
			links.append(id)
	var docs := RichTextLabel.new()
	docs.bbcode_enabled = true
	docs.fit_content = true
	docs.scroll_active = false
	docs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	docs.custom_minimum_size = Vector2(WIDTH - 20, 0)
	docs.add_theme_font_size_override("normal_font_size", 14)
	docs.mouse_filter = Control.MOUSE_FILTER_IGNORE if not pinned else Control.MOUSE_FILTER_STOP
	var parts_l := links.map(func(id): return "[url=doc:%s]%s[/url]" % [id, EditorDocs.title(id)])
	docs.text = "[color=#8fa3b8]Documentation:[/color]  [color=#7fd6ff]%s[/color]" % "   ·   ".join(parts_l)
	if not pinned:
		docs.text += "\n[color=#6f7f90][i]Keep hovering to pin this tooltip and click its links.[/i][/color]"
	var bk := book
	docs.meta_clicked.connect(func(m): if str(m).begins_with("doc:"): EditorDocs.open(self, str(m).substr(4), bk))
	v.add_child(docs)
	if not pinned:
		var track := Control.new()
		track.custom_minimum_size = Vector2(0, 3)
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar = ColorRect.new()
		_bar.color = Color(1.0, 0.75, 0.3)
		_bar.size = Vector2(0, 3)
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_child(_bar)
		v.add_child(track)
	_layer_for().add_child(p)
	return p


## Where a tooltip goes: this layer - or, for a control in a dialog window, a layer of that window's
## (a window draws over the game's layers: the tooltip would be under it).
func _layer_for() -> Node:
	var w: Viewport = _src_win if _src_win != null and is_instance_valid(_src_win) else (_src.get_viewport() if _src != null and is_instance_valid(_src) else null)
	if w == null or w == get_tree().root or w == _tip_win:
		return self
	return _tip_window()


## Turns the hovering tooltip into a pinned one (same place).
func _pin(p: PanelContainer) -> void:
	var at := p.position
	var tip := _text
	if p.has_meta("pic") and is_instance_valid(p.get_meta("pic")):
		set_meta("pic_fn", (p.get_meta("pic") as Node).get_meta("pic_fn"))
	if p.has_meta("view_fn"):
		set_meta("view_fn", p.get_meta("view_fn"))
		set_meta("pic_fn", p.get_meta("pic_fn"))
	p.queue_free()
	var q := _make(tip, true)
	q.position = at
	q.set_meta("src", _src)
	_reveal(q)
	# Pinned tooltips can be dragged by their title.
	q.gui_input.connect(func(e):
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			q.position += e.relative)


## The pinned tooltip's close button: a red ✕ that slowly blinks, with an
## orange glow circling around it. Brighter when hovered.
class CloseX extends Control:
	signal pressed
	const BLINK := 1.6               # seconds per blink
	const ORBIT := 2.4               # seconds per turn of the glow
	var _t := 0.0
	var _hover := false
	var _box: StyleBoxFlat

	func _ready() -> void:
		custom_minimum_size = Vector2(34, 34)
		# A bluish button face, like the rest of the GUI.
		_box = StyleBoxFlat.new()
		_box.bg_color = NeonTheme.BG_LIGHT
		_box.border_color = Color(NeonTheme.HEAD, 0.75)
		_box.set_border_width_all(1)
		_box.set_corner_radius_all(6)
		_box.shadow_color = Color(NeonTheme.CYAN, 0.25)
		_box.shadow_size = 3
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_STOP
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mouse_entered.connect(func(): _hover = true)
		mouse_exited.connect(func(): _hover = false)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			pressed.emit()
			accept_event()

	func _draw() -> void:
		var c := size / 2.0
		var blink := 0.5 + 0.5 * sin(_t * TAU / BLINK)      # 0..1, slow
		_box.bg_color = NeonTheme.BG_LIGHT if _hover else NeonTheme.BG_LIGHT
		_box.border_color = Color(NeonTheme.HEAD, 1.0 if _hover else 0.75)
		draw_style_box(_box, Rect2(Vector2(1, 1), size - Vector2(2, 2)))
		var r := 11.0
		# Soft red halo that breathes with the blink.
		for i in 4:
			draw_circle(c, r + 2.0 - i * 2.5, Color(1.0, 0.15, 0.1, 0.05 + 0.05 * blink))
		# The orange glow orbiting: a bright head with a fading tail.
		var a0 := _t * TAU / ORBIT
		var n := 14
		for i in n:
			var k := float(i) / n
			var a := a0 - k * 2.2
			var col := Color(1.0, 0.55 + 0.25 * (1.0 - k), 0.15, (1.0 - k) * 0.85)
			draw_circle(c + Vector2.from_angle(a) * r, 2.6 * (1.0 - k * 0.7), col)
		draw_circle(c + Vector2.from_angle(a0) * r, 4.5, Color(1.0, 0.7, 0.3, 0.35))
		# The ✕, blinking between deep and bright red.
		var x := lerpf(0.45, 1.0, blink) if not _hover else 1.0
		var red := Color(1.0, 0.18, 0.12).lerp(Color(1.0, 0.45, 0.4), 0.0 if not _hover else 0.5) * Color(x, x, x, 1.0)
		red.a = lerpf(0.55, 1.0, blink) if not _hover else 1.0
		var d := 5.5
		for w in [[5.0, Color(red, red.a * 0.35)], [2.6, red]]:
			draw_line(c + Vector2(-d, -d), c + Vector2(d, d), w[1], w[0], true)
			draw_line(c + Vector2(d, -d), c + Vector2(-d, d), w[1], w[0], true)
