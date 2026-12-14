extends RefCounted
## The game's own screens inside the docs (DocExample's `::gui` - the user, 2026-12-14: "when you describe a gui element,
## put the gui in the 2d viewport and a slow blinking glow rectangle with round corners highlight the locations of the
## element"). A screen is made by the game's code, as the game makes it, in a 1920 x 1080 SubViewport of its own - shown,
## never used: its input off, so nothing on it can start a game or change a setting - and kept: every `::gui` of that
## screen (several on a page, the same one on another page) shows the one copy, each drawing its own highlights over it
## (DocExample); the last KEEP screens kept, the oldest let go. The viewports live under /root/DocWarm ("Gui" children).
##   ::gui <screen>[:<state>] <element> [<element>...] | caption
## An element: a node's name ("StartButton"; the HUD screen also registers drawn parts by name), or what it says ("\"Load game\"" - quoted when it has spaces), or the start
## of its tooltip ("tip:Undo"). Screens (SCREENS): their state after the colon (a settings tab, a book...).
## No class name (loaded by path - live reload).

const SIZE := Vector2i(1920, 1080)
const KEEP := 3
## id -> what it is (the screens a page can show).
const SCREENS := {
	"title": "The title screen (its buttons; nothing behind it starts).",
	"settings": "The title's Settings - `settings:<tab number>` (0 the first: Display...).",
	"slots": "The title's Load screen (the save slots).",
	"archive": "The Archive (this window) - `archive:<book id>`.",
	"console": "The console (bottom left in the game) - `console:proteas` its Proteas tab.",
	"mods": "The title's Mods screen.",
	"patcher": "The title's Patch Notes.",
	"morpheas": "Talos: Morpheas - `morpheas:edit` its modelling in Edit mode (a box picked). A still (STILLS).",
	"anim": "Talos: the Animation editor. A still (STILLS).",
	"fx": "Talos: the Effects editor. A still (STILLS).",
	"proteas": "Talos: the Proteas IDE. A still (STILLS).",
	"hud": "The in-game HUD - `hud:flight` (your ship, the default) or `hud:foot` (on foot): the game's own parts on a stand-in world (DocHud). Drawn parts by name: Compass, Sights, VEL, ALT, Readout, Minimap, MinimapRange; controls: HealthGauge, EventLog, Toolbar (on foot), InventoryButton, MapButton, TutorialButton, TutorialPanel (QuestColumn), Message.",
}
## Screens shown as a still: Talos is too big to keep a second copy of running (1.4 s to make, ~270 MB, and it takes
## over the game's state as it opens): made once - the game's state put back after - its picture and where every
## control is kept, the copy freed; the last KEEP_STILLS kept (1280 x 720 each).
const STILLS := ["morpheas", "anim", "fx", "proteas"]
const KEEP_STILLS := 6
const STILL_SIZE := Vector2i(1280, 720)

static var _stills := {}        # key -> {tex, items: [[name, text, tip, rect]...]}
static var _still_order: Array = []
static var _making := ""

static var _order: Array = []   # screen keys, the least recently shown first


## A still screen (STILLS) if it's made: {tex, items} - else {} (and it's being made: a frame or two after it's asked).
static func still(tree: SceneTree, key: String) -> Dictionary:
	if _stills.has(key):
		_still_order.erase(key)
		_still_order.append(key)
		return _stills[key]
	if _making == "":
		_making = key
		_make_still.call_deferred(tree, key)
	return {}


static func is_still(key: String) -> bool:
	return key.get_slice(":", 0) in STILLS


static func _make_still(tree: SceneTree, key: String) -> void:
	await tree.process_frame   # (the page shows first - "Building" - then the one long frame)
	await tree.process_frame
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.process_mode = Node.PROCESS_MODE_ALWAYS
	var host_node: Node = load("res://scripts/ui/doc_warm.gd").node(tree)
	host_node.add_child(vp)
	var screen := Control.new()
	screen.name = "Screen"
	screen.size = Vector2(SIZE)
	vp.add_child(screen)
	var was_active: bool = Galaxy.active
	var was_empire: String = NeonTheme.empire
	var id := key.get_slice(":", 0)
	var state := key.get_slice(":", 1) if key.contains(":") else ""
	var ed: Control = load("res://scenes/editor/editor.tscn").instantiate()
	ed.set_meta("doc_view", true)
	screen.add_child(ed)
	ed.remove_from_group("talos_host")   # (not the Talos the game talks to)
	Galaxy.active = was_active
	NeonTheme.set_empire(was_empire)
	if id != "morpheas":
		ed.show_tool(id)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1500:
		await tree.process_frame
	var tool: Node = ed.tools.get(id) if "tools" in ed else null
	if id == "morpheas" and state == "edit" and tool != null:
		tool.focus("model")
		await tree.process_frame
		var t: Node = tool.model.ed
		t.add_primitive("box")
		t.select_part(t.parts()[0])
		t.curve_tools.set_edit_mode(true)
	while tool != null and int(tool.get("_task") if "_task" in tool else -1) >= 0 and Time.get_ticks_msec() - t0 < 10000:
		await tree.process_frame   # (its build done: the viewport shows the asset, not a bar)
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 4000:   # (its build's report faded: the screen as you'd work in it)
		await tree.process_frame
	var img: Image = null if DisplayServer.get_name() == "headless" else vp.get_texture().get_image()   # (headless: the elements alone)
	if img:
		img.resize(STILL_SIZE.x, STILL_SIZE.y, Image.INTERPOLATE_LANCZOS)
	var k := float(STILL_SIZE.x) / SIZE.x
	var items: Array = []
	for n in screen.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 2.0:
			continue
		var tx: Variant = c.get("text") if "text" in c else ""
		items.append([str(c.name), str(tx) if tx is String else "", c.tooltip_text, c.get_global_rect()])
	if tool != null and "dirty" in tool:
		tool.set("dirty", false)   # (nothing to ask about saving: a copy)
	vp.queue_free()
	Galaxy.active = was_active
	NeonTheme.set_empire(was_empire)
	_stills[key] = {"tex": ImageTexture.create_from_image(img) if img else null, "items": items}
	_still_order.erase(key)
	_still_order.append(key)
	while _still_order.size() > KEEP_STILLS:
		_stills.erase(_still_order.pop_front())
	_making = ""


## The screen's viewport (made when missing, under /root/DocWarm); null if it's not one the game knows.
static func viewport(tree: SceneTree, key: String) -> SubViewport:
	var host: Node = load("res://scripts/ui/doc_warm.gd").node(tree)
	var name := "Gui_" + key.replace(":", "_").replace("/", "_")
	var vp := host.get_node_or_null(name) as SubViewport
	if vp == null:
		var id := key.get_slice(":", 0)
		if not SCREENS.has(id) or id in STILLS:
			return null
		vp = SubViewport.new()
		vp.name = name
		vp.size = SIZE
		vp.transparent_bg = false
		vp.gui_disable_input = true          # (shown, never used)
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		vp.process_mode = Node.PROCESS_MODE_ALWAYS   # (the Archive pauses a game: its screens still draw)
		vp.set_meta("key", key)
		if id == "hud":
			vp.own_world_3d = true   # (its ship and camera in a world of their own, never the game's)
			vp.disable_3d = true
		if host.is_inside_tree():
			host.add_child(vp)
		else:
			host.add_child.call_deferred(vp)
		_fill.call_deferred(vp, id, key.get_slice(":", 1) if key.contains(":") else "")
	_order.erase(key)
	_order.append(key)
	_trim(host)
	return vp


static func _trim(host: Node) -> void:
	while _order.size() > KEEP:
		var k: String = _order.pop_front()
		var old := host.get_node_or_null("Gui_" + k.replace(":", "_").replace("/", "_"))
		if old != null:
			old.queue_free()   # (a page still showing it shows nothing more - it's not on screen: KEEP pages back)


## The screen made inside its viewport.
static func _fill(vp: SubViewport, id: String, state: String) -> void:
	if not is_instance_valid(vp):
		return
	var host := Control.new()
	host.name = "Screen"
	host.size = Vector2(SIZE)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(host)
	match id:
		"title", "settings", "slots":
			var m: Control = load("res://scenes/ui/main_menu.tscn").instantiate()
			m.set_meta("doc_view", true)   # (MainMenu: none of the title's work - no warm-ups, the game left as it is)
			host.add_child(m)
			if id == "settings":
				m._open_settings()
				if state.is_valid_int():
					m.show_settings_tab(int(state))
			elif id == "slots":
				m._open_slots("load")
		"archive":
			var a: Control = load("res://scripts/ui/archive.gd").new()
			a.set("book", state if state != "" else "guide")
			a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			host.add_child(a)
		"console":
			var log: Control = GameLog.new()
			host.add_child(log)
			log.call_deferred("place", Vector2(440, 220))
			if state == "proteas":
				log.set_deferred("visible", true)
				(func(): GameLog.tab = "proteas"; log.call("show_tab", "proteas")).call_deferred()
		"mods":
			load("res://scripts/ui/mods_screen.gd").open_over(host)
		"patcher":
			load("res://scripts/editor/patcher.gd").open_over(host)
		"hud":
			load("res://scripts/ui/doc_hud.gd").build(host, state)


## The places on `vp`'s screen that `what` names (rects on the 1920 x 1080 screen): a control's name, its text, or "tip:" the
## start of its tooltip - and a drawn part's name the screen registered (its "regions" meta: Rect2s by name - the HUD's compass...).
static func find(vp: SubViewport, what: String) -> Array:
	var out: Array = []
	var root := vp.get_node_or_null("Screen")
	if root == null:
		return out
	var w := what.strip_edges().trim_prefix("\"").trim_suffix("\"")
	var by_tip := w.begins_with("tip:")
	if by_tip:
		w = w.substr(4).strip_edges()
	var low := w.to_lower()
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		if by_tip:
			if c.tooltip_text.to_lower().begins_with(low):
				out.append(c.get_global_rect())
		elif c.name == w:
			out.append(c.get_global_rect())
		elif "text" in c and c.get("text") is String and str(c.get("text")).strip_edges().to_lower() == low:
			out.append(c.get_global_rect())
	if not by_tip and root.has_meta("regions"):
		var reg: Dictionary = root.get_meta("regions")
		if reg.has(w):
			out.append(reg[w])
	return out


## A still's items that `what` names (as find()): their rects (on the 1920 x 1080 screen).
static func find_in(items: Array, what: String) -> Array:
	var out: Array = []
	var w := what.strip_edges().trim_prefix("\"").trim_suffix("\"")
	var by_tip := w.begins_with("tip:")
	if by_tip:
		w = w.substr(4).strip_edges()
	var low := w.to_lower()
	for it: Array in items:
		if (by_tip and str(it[2]).to_lower().begins_with(low)) or (not by_tip and (it[0] == w or str(it[1]).strip_edges().to_lower() == low)):
			out.append(it[3])
	return out


## A `::gui` line's words read with quotes ("Load game" one word).
static func words(args: Array) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string("\"[^\"]*\"|\\S+").search_all(" ".join(args.map(func(a): return str(a)))):
		out.append(m.get_string())
	return out
