extends SceneTree
## Contact sheets of every icon family, to judge them by eye (a development tool): each icon at its real
## size - on the dark of a panel, and (the button icons) on a lit button as the mouse makes it - and at
## three times that. Each family twice: `<family>_1x.png`, a 1080p screen's pixels, and `<family>_2x.png`,
## a 4K screen's (the layout at twice the pixels: what's blurry there shows). In a window (drawn pictures):
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/icon_sheet.gd -- --bot --mute --out=DIR [family ...]
## Families: gui, mesh, curve (the editors' and menus' button icons), widgets (the theme's own), map (the
## maps' and the compass's marks, drawn), compass (the compass bar's atlas), items, goods, hud.
## (class_name scripts are load()ed here: a tool run with -s can't name them.)

const BGC := Color(0.05, 0.032, 0.02)
const LIT := Color(1.0, 0.5, 0.1)
const TEXT := Color(1.0, 0.89, 0.76)
const INK := Color(0.07, 0.035, 0.0)
const LABEL := Color(0.72, 0.6, 0.48)
const WEATHER := ["clear", "clear night", "cloudy", "cloudy night", "rain", "storm", "snow", "blizzard", "ash", "ash storm"]
const MAP_KINDS := ["star", "planet", "moon", "gas", "ringed", "station", "gate", "asteroid", "rock", "signal", "lair", "trader", "pirate",
	"monster", "ship", "you", "village", "city", "temple", "cave", "dungeon", "camp", "mountain", "ore", "vein", "creature", "package",
	"quest", "warning"]

var _out := "user://icon_sheet"
var _want: Array = []
var _font: Font


func _initialize() -> void:
	_run()


func _cls(path: String) -> GDScript:
	return load(path) as GDScript


func _has(fam: String) -> bool:
	return _want.is_empty() or fam in _want


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif not a.begins_with("--"):
			_want.append(a)
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 4:
		await process_frame
	_font = ThemeDB.fallback_font
	var ei := _cls("res://scripts/editor/editor_icons.gd")
	var names: Array = ei.get_script_constant_map()["NAMES"]
	var general := names.filter(func(n): return not str(n).begins_with("m_"))
	var mesh := names.filter(func(n): return str(n).begins_with("m_") and not str(n).begins_with("m_cv_"))
	var curve: Array = (_cls("res://scripts/editor/mesh/curve_icons.gd").get_script_constant_map()["NAMES"] as Array).duplicate()
	if _has("gui"):
		await _sheet("gui", _gui_cells(ei, general), 9)
	if _has("mesh"):
		await _sheet("mesh", _gui_cells(ei, mesh), 9)
	if _has("curve"):
		await _sheet("curve", _gui_cells(ei, curve), 9)
	if _has("widgets"):
		await _sheet("widgets", _widget_cells(ei), 6)
	if _has("map"):
		await _sheet("map", _map_cells(), 8)
	if _has("compass"):
		await _sheet("compass", await _compass_cells(), 8)
	if _has("items"):
		await _sheet("items", await _item_cells(_item_ids()), 8, true)
	if _has("goods"):
		await _sheet("goods", await _item_cells(_good_ids()), 8, true)
	if _has("hud"):
		await _sheet("hud", _hud_cells(), 6)
	print("icon_sheet: done -> ", _out)
	quit()


# --- The families' cells: {name, w, h (the real size), paint: (ci, rect, modulate), states} ---

func _tex_cell(nm: String, tex: Texture2D, states := false) -> Dictionary:
	if tex == null:
		return {"name": nm + " (none)", "w": 20.0, "h": 20.0, "paint": func(_ci, _r, _m): pass, "states": false}
	var sz := tex.get_size()
	return {"name": nm, "w": sz.x, "h": sz.y, "states": states,
		"paint": func(ci: CanvasItem, r: Rect2, m: Color): ci.draw_texture_rect(tex, r, false, m)}


func _gui_cells(ei: GDScript, names: Array) -> Array:
	var out := []
	for n in names:
		out.append(_tex_cell(str(n), ei.call("get_icon", str(n)), true))
	return out


func _widget_cells(ei: GDScript) -> Array:
	var out := []
	var theme: Theme = _cls("res://scripts/ui/neon_theme.gd").call("build")
	for e in [["CheckBox", ["unchecked", "checked", "unchecked_disabled", "checked_disabled", "radio_unchecked", "radio_checked",
			"radio_unchecked_disabled", "radio_checked_disabled"]],
			["CheckButton", ["unchecked", "checked", "unchecked_disabled", "checked_disabled"]],
			["HSlider", ["grabber", "grabber_highlight", "grabber_disabled"]], ["VSlider", ["grabber", "grabber_highlight"]],
			["OptionButton", ["arrow"]], ["Tree", ["arrow", "arrow_collapsed", "checked", "unchecked"]],
			["SpinBox", ["updown", "up", "down"]], ["PopupMenu", ["checked", "unchecked", "radio_checked", "radio_unchecked", "submenu"]],
			["TabContainer", ["increment", "increment_highlight", "decrement"]], ["TabBar", ["close"]], ["LineEdit", ["clear"]],
			["CodeEdit", ["can_fold", "folded"]], ["Window", ["close", "close_pressed"]]]:
		for k in e[1]:
			if theme.has_icon(k, e[0]):
				out.append(_tex_cell("%s.%s" % [e[0], k], theme.get_icon(k, e[0])))
	out.append(_tex_cell("reset", _cls("res://scripts/ui/ui.gd").call("reset_icon")))
	out.append(_tex_cell("knife cursor", ei.call("knife_cursor")))
	return out


func _map_cells() -> Array:
	var mi := _cls("res://scripts/ui/map_icons.gd")
	var unified := mi.get_script_constant_map().has("KINDS")   # (the planet map's and the compass's kinds drawn by it too)
	var out := []
	for k in MAP_KINDS:
		var kind := str(k)
		var col := Color(1.0, 0.72, 0.4)
		out.append({"name": kind, "w": 20.0, "h": 20.0, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
			var s := r.size.x * 0.5 * 0.8
			if not unified and kind in ["village", "city", "cave", "dungeon", "camp", "ship", "you"]:
				_legacy_place(ci, kind, r.get_center(), r.size.x / 20.0, col)
			else:
				mi.call("glyph", ci, r.get_center(), s, col, kind)})
	for k in ["station", "planet", "pirate", "quest"]:
		var kind := str(k)
		out.append({"name": "badge " + kind, "w": 36.0, "h": 36.0, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
			mi.call("badge", ci, r.get_center(), r.size.x * 0.5 * 0.72, Color(0.42, 0.7, 1.0) if kind != "pirate" else Color(1.0, 0.25, 0.2), kind)})
	return out


func _compass_cells() -> Array:
	var ci_s := _cls("res://scripts/world/player/compass_icons.gd")
	var kinds: Array = ci_s.get_script_constant_map()["KINDS"]
	var cell := float(ci_s.get_script_constant_map()["CELL"])
	var atlas: Texture2D = ci_s.call("make", root)
	for i in 4:
		await process_frame
	var out := []
	for i in kinds.size():
		var src: Rect2 = ci_s.call("cell", i)
		var tint := Color(1.0, 0.25, 0.2) if kinds[i] in ["pirate", "monster", "lair", "camp"] else (Color(1.0, 0.82, 0.3) if kinds[i] in ["ore", "vein"] else Color(1.0, 0.6, 0.2))
		out.append({"name": str(kinds[i]), "w": cell, "h": cell, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
			ci.draw_texture_rect_region(atlas, r, src, tint)})
	return out


func _item_ids() -> Array:
	var items := _cls("res://scripts/sim/items.gd")
	var cm := items.get_script_constant_map()
	var ids: Array = (cm["BASE_ITEMS"] as Dictionary).keys()
	for k in (cm["EQUIPMENT"] as Dictionary).keys():
		if not k in ids:
			ids.append(k)
	ids += (_cls("res://scripts/sim/inventory.gd").get_script_constant_map()["TOOLS"] as Dictionary).keys()
	var skills := _cls("res://scripts/sim/skills.gd")
	for k in (skills.get_script_constant_map()["SKILLS"] as Dictionary).keys():
		ids.append(skills.call("item_of", k))
	var gear := _cls("res://scripts/sim/gear.gd")
	var foot: Dictionary = gear.get_script_constant_map()["FOOT"]
	var seen := {}
	for k in foot:
		var slot := str(foot[k].get("slot", ""))
		if not seen.has(slot):
			seen[slot] = true
			for q in [0, 2, 4]:
				ids.append(gear.call("item_id", k, q))
	var mods: Dictionary = _cls("res://scripts/sim/shipyard.gd").get_script_constant_map()["MODULES"]
	seen = {}
	for k in mods:
		var slot := str(mods[k].get("slot", ""))
		if not seen.has(slot):
			seen[slot] = true
			ids.append(gear.call("item_id", k, 3))
	var hp := _cls("res://scripts/sim/hardpoints.gd")
	var wi := 0
	for k in (cm["WEAPONS"] as Dictionary).keys():
		ids.append(hp.call("item_id", k, wi % 6))
		wi += 1
	var mining := _cls("res://scripts/sim/mining.gd")
	for m in (mining.get_script_constant_map()["MINERALS"] as Dictionary).keys():
		ids.append(mining.call("frag_id", m))
	ids.append(_cls("res://scripts/sim/nav_reports.gd").call("id_for", "knossos"))
	ids.append("credits")
	return ids


func _good_ids() -> Array:
	var goods: Dictionary = _cls("res://scripts/sim/trade_goods.gd").get_script_constant_map()["GOODS"]
	var by_shape := {}
	for k in goods:
		var sh := str(goods[k].get("shape", ""))
		if not by_shape.has(sh):
			by_shape[sh] = []
		if (by_shape[sh] as Array).size() < 3:
			(by_shape[sh] as Array).append(k)
	var ids := []
	for sh in by_shape:
		ids += by_shape[sh]
	return ids


## The items' icons as the slots draw them: their baked textures (waited for).
func _item_cells(ids: Array) -> Array:
	var items := _cls("res://scripts/sim/items.gd")
	var out := []
	for dim in [false]:
		for id in ids:
			items.call("icon_texture", id, dim)
	for i in 900:
		await process_frame
		if ids.all(func(id): return items.call("icon_texture", id, false) != null):
			break
	for id in ids:
		var sid := str(id)
		var tex: Texture2D = items.call("icon_texture", sid, false)
		out.append({"name": sid.trim_prefix("gear:").trim_prefix("weapon:"), "w": 44.0, "h": 44.0, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
			if tex:
				ci.draw_texture_rect(tex, r, false)
			else:
				items.call("draw_icon", ci, sid, r, false)})
	return out


func _hud_cells() -> Array:
	var hi: GDScript = _cls("res://scripts/ui/hud_icons.gd") if ResourceLoader.exists("res://scripts/ui/hud_icons.gd") else null
	var accent := Color(1.0, 0.6, 0.2)
	var out := []
	for st in WEATHER:
		var state := str(st).trim_suffix(" night")
		var day := not str(st).ends_with(" night")
		out.append({"name": str(st), "w": 28.0, "h": 28.0, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
			if hi:
				hi.call("weather", ci, r.get_center(), r.size.x, state, day)
			else:
				_legacy_weather(ci, r.get_center(), r.size.x, state, day)})
	for lv in [0.15, 0.55, 0.95]:
		var level := float(lv)
		var tc := Color(0.55, 0.8, 1.0) if level < 0.3 else (Color(1.0, 0.72, 0.3) if level > 0.8 else accent)
		out.append({"name": "thermo %.2f" % level, "w": 28.0, "h": 28.0, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
			if hi:
				hi.call("thermo", ci, r.get_center(), r.size.x, tc, level)
			else:
				_legacy_thermo(ci, r.get_center(), r.size.x, tc, level)})
	for rising in [true, false]:
		var up: bool = rising
		out.append({"name": "sunrise" if up else "sunset", "w": 28.0, "h": 28.0, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
			var col := Color(1.0, 0.72, 0.3) if up else Color(1.0, 0.5, 0.32)
			if hi:
				hi.call("horizon", ci, r.get_center(), r.size.x, up, col)
			else:
				_legacy_horizon(ci, r.get_center(), r.size.x, up, col)})
	out.append({"name": "radiation", "w": 28.0, "h": 28.0, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
		if hi:
			hi.call("trefoil", ci, r.get_center(), r.size.x * 0.5, accent)
		else:
			_legacy_trefoil(ci, r.get_center(), r.size.x * 0.5, accent)})
	out.append({"name": "grab hand", "w": 40.0, "h": 40.0, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
		var k := r.size.x / 40.0
		ci.draw_set_transform(r.get_center(), 0.0, Vector2(k, k))
		if hi:
			hi.call("hand", ci, Vector2.ZERO, accent)
		else:
			_legacy_hand(ci, Vector2.ZERO, accent)
		ci.draw_set_transform(Vector2.ZERO)})
	out.append({"name": "toolbar lock", "w": 24.0, "h": 24.0, "states": false, "paint": func(ci: CanvasItem, r: Rect2, _m: Color):
		var k := r.size.x / 24.0
		ci.draw_set_transform(r.get_center(), 0.0, Vector2(k, k))
		if hi:
			hi.call("lock", ci, Vector2.ZERO, TEXT)
		else:
			_legacy_lock(ci, Vector2.ZERO, TEXT)
		ci.draw_set_transform(Vector2.ZERO)})
	return out


# --- A sheet: the cells in a grid, drawn at 1x and at 2x pixels ---

func _sheet(fam: String, cells: Array, cols: int, mips := false) -> void:
	if cells.is_empty():
		return
	var cw := 0.0
	var ch := 0.0
	for c in cells:
		var w: float = c["w"] * (5.0 if c["states"] else 4.0) + 34.0
		cw = maxf(cw, maxf(w, 132.0))
		ch = maxf(ch, c["h"] * 3.0 + 34.0)
	var rows := ceili(cells.size() / float(cols))
	var size := Vector2(cw * cols + 16.0, ch * rows + 16.0)
	for s in [1, 2]:
		var vp := SubViewport.new()
		vp.size = Vector2i(size * float(s))
		vp.transparent_bg = false
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if "oversampling_override" in vp:
			vp.set("oversampling_override", float(s))
		var page := Control.new()
		page.size = size
		if mips:
			page.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		page.draw.connect(func():
			page.draw_rect(Rect2(Vector2.ZERO, size), BGC)
			for i in cells.size():
				var c: Dictionary = cells[i]
				var o := Vector2(8.0 + (i % cols) * cw, 8.0 + (i / cols) * ch)
				var real := Vector2(c["w"], c["h"])
				var x := o.x + 6.0
				var mid := o.y + real.y * 1.5 + 4.0
				(c["paint"] as Callable).call(page, Rect2(Vector2(x, mid - real.y * 0.5).round(), real), TEXT if c["states"] else Color.WHITE)
				x += real.x + 8.0
				if c["states"]:
					var plate := Rect2(Vector2(x - 3.0, mid - real.y * 0.5 - 3.0).round(), real + Vector2(6, 6))
					page.draw_rect(plate, LIT)
					(c["paint"] as Callable).call(page, Rect2(plate.position + Vector2(3, 3), real), INK)
					x += real.x + 10.0
				(c["paint"] as Callable).call(page, Rect2(Vector2(x, o.y + 4.0).round(), real * 3.0), TEXT if c["states"] else Color.WHITE)
				page.draw_string(_font, Vector2(o.x + 4.0, o.y + real.y * 3.0 + 22.0), str(c["name"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 6.0, 12, LABEL))
		vp.add_child(page)
		root.add_child(vp)
		vp.canvas_transform = Transform2D(0.0, Vector2(s, s), 0.0, Vector2.ZERO)
		for i in 4:
			await process_frame
		var img := vp.get_texture().get_image()
		img.save_png("%s/%s_%dx.png" % [_out, fam, s])
		vp.queue_free()
		await process_frame
	print("icon_sheet: ", fam, " (", cells.size(), " icons)")


# --- How the HUD's and the planet map's marks were drawn before they had a file of their own (the "before" sheets) ---

func _legacy_place(ci: CanvasItem, kind: String, sp: Vector2, k: float, col: Color) -> void:
	ci.draw_set_transform(sp, 0.0, Vector2(k, k))
	var z := Vector2.ZERO
	match kind:
		"village", "city":
			var rr := 7.0 if kind == "city" else 5.0
			ci.draw_rect(Rect2(z - Vector2(rr, rr), Vector2(rr, rr) * 2.0), Color(col, 0.95), false, 2.0)
			if kind == "city":
				ci.draw_line(z + Vector2(-rr, -rr - 4), z + Vector2(rr, -rr - 4), col, 2.0)
		"cave", "dungeon":
			ci.draw_arc(z, 6.0, PI, TAU, 10, col, 2.0)
			ci.draw_line(z + Vector2(-6, 0), z + Vector2(6, 0), col, 2.0)
		"camp":
			ci.draw_line(z + Vector2(-5, -5), z + Vector2(5, 5), col, 2.0)
			ci.draw_line(z + Vector2(-5, 5), z + Vector2(5, -5), col, 2.0)
		"ship":
			ci.draw_colored_polygon(PackedVector2Array([z + Vector2(0, -9), z + Vector2(7, 7), z + Vector2(-7, 7)]), col)
		"you":
			ci.draw_circle(z, 6.0, Color.WHITE)
			ci.draw_line(z, z + Vector2(0, -16), Color.WHITE, 2.0)
	ci.draw_set_transform(Vector2.ZERO)


func _legacy_cloud(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-s * 0.18, -s * 0.02), s * 0.2, col)
	ci.draw_circle(c + Vector2(s * 0.06, -s * 0.12), s * 0.26, col)
	ci.draw_circle(c + Vector2(s * 0.27, s * 0.02), s * 0.17, col)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.38, 0.0), Vector2(s * 0.82, s * 0.19)), col)


func _legacy_weather(ci: CanvasItem, c: Vector2, s: float, st: String, day: bool) -> void:
	var sunc := Color(1.0, 0.82, 0.35)
	if st == "clear":
		if day:
			ci.draw_circle(c, s * 0.22, sunc)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				ci.draw_line(c + d * s * 0.3, c + d * s * 0.45, sunc, 2.0)
		else:
			ci.draw_circle(c, s * 0.3, Color(0.85, 0.88, 1.0))
			ci.draw_circle(c + Vector2(s * 0.13, -s * 0.08), s * 0.26, Color(0.05, 0.07, 0.1))
		return
	var ash := st.begins_with("ash")
	var cc := Color(0.55, 0.52, 0.5) if ash else (Color(0.62, 0.66, 0.72) if st in ["storm", "blizzard"] else Color(0.86, 0.9, 0.95))
	if st == "cloudy" and day:
		ci.draw_circle(c + Vector2(s * 0.18, -s * 0.2), s * 0.17, sunc)
	_legacy_cloud(ci, c + Vector2(0, -s * 0.1), s, cc)
	match st:
		"rain", "storm":
			for i in 3:
				var x := -s * 0.22 + i * s * 0.22
				ci.draw_line(c + Vector2(x, s * 0.2), c + Vector2(x - s * 0.08, s * 0.42), Color(0.5, 0.75, 1.0), 2.0)
		"snow", "blizzard":
			for i in 3:
				ci.draw_circle(c + Vector2(-s * 0.22 + i * s * 0.22, s * 0.3 + (i % 2) * s * 0.08), s * 0.05, Color.WHITE)
		"cloudy":
			pass
		_:
			for i in 4:
				ci.draw_circle(c + Vector2(-s * 0.27 + i * s * 0.18, s * 0.3 + (i % 2) * s * 0.07), s * 0.04, Color(0.35, 0.33, 0.3))
	if st in ["storm", "blizzard", "ash storm"]:
		var z := PackedVector2Array([c + Vector2(s * 0.06, s * 0.05), c + Vector2(-s * 0.06, s * 0.27), c + Vector2(s * 0.05, s * 0.27), c + Vector2(-s * 0.05, s * 0.5)])
		ci.draw_polyline(z, Color(1.0, 0.72, 0.3), 2.5)


func _legacy_thermo(ci: CanvasItem, c: Vector2, s: float, col: Color, level: float) -> void:
	var w := s * 0.16
	var top := c + Vector2(0, -s * 0.42)
	var bulb := c + Vector2(0, s * 0.3)
	ci.draw_rect(Rect2(top - Vector2(w * 0.5, 0), Vector2(w, bulb.y - top.y)), Color(col, 0.35), false, 1.5)
	ci.draw_circle(bulb, s * 0.15, col)
	var fill := lerpf(bulb.y, top.y + 2.0, level)
	ci.draw_rect(Rect2(Vector2(c.x - w * 0.3, fill), Vector2(w * 0.6, bulb.y - fill)), col)


func _legacy_horizon(ci: CanvasItem, c: Vector2, s: float, rising: bool, col: Color) -> void:
	var base := c + Vector2(-s * 0.08, s * 0.16)
	ci.draw_line(base + Vector2(-s * 0.42, 0), base + Vector2(s * 0.42, 0), col, 2.0)
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(base + Vector2.from_angle(PI + PI * i / 12.0) * s * 0.2)
	ci.draw_colored_polygon(pts, col)
	for i in 5:
		var d := Vector2.from_angle(PI + PI * (i + 0.5) / 5.0)
		ci.draw_line(base + d * s * 0.27, base + d * s * 0.37, col, 2.0)
	var ax := c.x + s * 0.4
	var y0 := c.y + (s * 0.2 if rising else -s * 0.3)
	var y1 := c.y + (-s * 0.3 if rising else s * 0.2)
	ci.draw_line(Vector2(ax, y0), Vector2(ax, y1), col, 2.0)
	var tip := Vector2(ax, y1)
	var back := s * (0.12 if rising else -0.12)
	ci.draw_line(tip, tip + Vector2(-s * 0.09, back), col, 2.0)
	ci.draw_line(tip, tip + Vector2(s * 0.09, back), col, 2.0)


func _legacy_trefoil(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for i in 3:
		var a0 := -PI * 0.5 + i * TAU / 3.0 - PI / 6.0
		var pts := PackedVector2Array([c + Vector2.from_angle(a0) * r * 0.3])
		for j in 7:
			pts.append(c + Vector2.from_angle(a0 + PI / 3.0 * j / 6.0) * r)
		pts.append(c + Vector2.from_angle(a0 + PI / 3.0) * r * 0.3)
		ci.draw_colored_polygon(pts, col)
	ci.draw_circle(c, r * 0.17, col)


func _legacy_hand(ci: CanvasItem, c: Vector2, col: Color) -> void:
	var palm := Rect2(c + Vector2(-9, -2), Vector2(18, 16))
	ci.draw_rect(palm, Color(col, 0.25), true)
	ci.draw_rect(palm, col, false, 2.0)
	for k in 4:
		var x := c.x - 8.0 + k * 5.4
		ci.draw_line(Vector2(x, c.y - 2), Vector2(x, c.y - 13 + absf(k - 1.5) * 2.0), col, 3.0)
	ci.draw_line(c + Vector2(-9, 6), c + Vector2(-16, -1), col, 3.0)


func _legacy_lock(ci: CanvasItem, c: Vector2, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, -3), 5.0, PI, TAU, 12, col, 2.0, true)
	ci.draw_rect(Rect2(c + Vector2(-7, -3), Vector2(14, 10)), col)
	ci.draw_circle(c + Vector2(0, 2), 1.8, Color(0.2, 0.2, 0.25))
