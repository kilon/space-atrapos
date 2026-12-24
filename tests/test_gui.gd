extends TestCase
## The GUI keeps one look everywhere (the reference console: teal glass,
## cyan borders, orange highlights) - it no longer follows the empire.


func teardown() -> void:
	NeonTheme.set_empire("")


func test_one_palette_everywhere() -> void:
	var main := NeonTheme.CYAN
	for e in ["", "minoa", "athens", "sparta", "mycenae", "pirates"]:
		NeonTheme.set_empire(e)
		check_eq(NeonTheme.empire, "", e + ": no empire palette")
		check(NeonTheme.CYAN.is_equal_approx(main), e + ": the same main colour")
		var box := ThemeDB.get_default_theme().get_stylebox("panel", "PanelContainer") as NeonBox
		check(box != null, e + ": panel style is a NeonBox")
		if box:
			check(box.border_color.is_equal_approx(Color(NeonTheme.CYAN, box.border_color.a)), e + ": panel border in the main colour")
			check(box.accent.is_equal_approx(Color(NeonTheme.CYAN, box.accent.a)) and box.accent.a > 0.5, e + ": bracket corners and hatch in the main colour")
	check(NeonTheme.CYAN.r > 0.9 and NeonTheme.CYAN.g > 0.35 and NeonTheme.CYAN.g < 0.65 and NeonTheme.CYAN.b < 0.25, "the main colour is amber")
	check(NeonTheme.INFO.b > NeonTheme.INFO.r + 0.3, "the second colour is steel blue")
	check(UI.panel_style(Color.RED).border_color.is_equal_approx(Color(NeonTheme.CYAN, 0.7)), "code-built panels: the theme's border, whatever was asked")


## The Helm look: buttons rest dark with a lit rail and light up solid amber
## (ink-dark text) under the mouse; the selected tab is lit too.
func test_helm_buttons_and_tabs() -> void:
	NeonTheme.apply_look({})
	var t := ThemeDB.get_default_theme()
	var normal := t.get_stylebox("normal", "Button") as NeonBox
	var hover := t.get_stylebox("hover", "Button") as NeonBox
	check(normal != null and normal.rail > 0.0 and not normal.fill_solid, "a resting button: dark, with the rail")
	check(hover != null and hover.fill_solid, "a hovered button lights up")
	check(t.get_color("font_hover_color", "Button").get_luminance() < 0.2, "dark ink text on it")
	var bar := UI.tab_bar(["A", "B"], func(_i): pass)
	var sel := (bar.get_child(0) as Button).get_theme_stylebox("pressed") as NeonBox
	check(sel != null and sel.fill_solid, "the selected tab is lit")
	bar.free()
	var sec := UI.section("HEADING")
	check(sec.get_theme_color("font_color").is_equal_approx(NeonTheme.HEAD), "section headings in the heading amber")
	sec.free()


func test_minoan_portraits() -> void:
	for sp in ["gunner", "archer", "android"]:
		check(not ResourceLoader.exists("res://data/sprites/npc_minoan_%s_portrait.png" % sp), "no old head picture for " + sp)
		var p := Portrait.new().setup("t-" + sp, "minoa", sp)
		var bust: Node = p.get_node_or_null("Bust")
		check(p.get_meta("art3d", "") == Portrait.MINOAN_ART[sp] and bust != null and bust.get("kind") == "character" and bust.get("id") == Portrait.MINOAN_ART[sp],
			"a Minoan contact is their 3D character, head and shoulders: " + sp)
		check(p.person_name != "", "Minoan name")
		p.free()
	var o := Portrait.new().setup("someone", "athens")
	check(not o.has_meta("art3d") and o.get_node_or_null("Bust") == null, "other empires keep their own portraits")
	o.free()
	var f := Portrait.new().setup("x", "minoa", "archer")
	check(f.person_name in Portrait.MINOAN_FEMALE_NAMES, "the archer gets a female name")
	f.free()


## The event log keeps its newest line in view: lines that came while it was hidden (or
## wrapped over two rows) never leave it scrolled a line short - it lost the bottom for good then.
func test_event_log_follows_new_lines() -> void:
	var el := GameLog.new()
	el.size = Vector2(440, 220)
	tree.root.add_child(el)
	Engine.remove_meta("event_log_min")
	el._apply_min()
	check(el.folded() and not (el.get("_text") as Control).visible, "it starts folded to its header")
	el.toggle()
	check(not el.folded() and (el.get("_text") as Control).visible, "L opens it")
	el.toggle()
	check(el.folded() and el.visible, "L again folds it")
	el.toggle()
	for i in 3:
		await tree.process_frame
	var t: RichTextLabel = el.get("_text")
	var bar := t.get_v_scroll_bar()
	for f in 30:
		el.visible = not (f >= 8 and f < 18)   # (hidden for a while: no layout then)
		for i in 2:
			el._add("Line %d - a long line that wraps over two rows in the narrow event log panel" % (f * 2 + i), "info")
		await tree.process_frame
	el.visible = true
	el._add("The last line", "info")
	for i in 4:
		await tree.process_frame
	check(bar.max_value > bar.page, "the log overflows (a scroll bar)")
	check(bar.value >= bar.max_value - bar.page - 1.0, "at the bottom: the newest line in view (%.0f of %.0f, page %.0f)" % [bar.value, bar.max_value, bar.page])
	el.free()
	Engine.remove_meta("event_log_min")
