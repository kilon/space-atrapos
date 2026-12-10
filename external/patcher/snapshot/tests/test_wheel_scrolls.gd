extends TestCase
## The mouse wheel only scrolls (scripts/ui/wheel_scrolls.gd): over a number field or a slider in a panel, the panel
## scrolls and the value stays; Settings makes the guard at start.

const WS := preload("res://scripts/ui/wheel_scrolls.gd")


func test_wheel_over_values_scrolls_the_panel() -> void:
	check(Settings.get_node_or_null("WheelScrolls") != null, "Settings made the guard")
	var sc := ScrollContainer.new()
	sc.size = Vector2(300, 200)
	var box := VBoxContainer.new()
	sc.add_child(box)
	var spin := SpinBox.new()
	var slider := HSlider.new()
	var label := Label.new()
	for c in [spin, slider, label]:
		box.add_child(c)
	var filler := Control.new()
	filler.custom_minimum_size = Vector2(10, 2000)
	box.add_child(filler)
	tree.root.add_child(sc)
	await tree.process_frame
	check(WS._over_value(spin) and WS._over_value(slider) and WS._over_value(spin.get_line_edit()), "a number field, its text box and a slider: values")
	check(not WS._over_value(label) and not WS._over_value(sc), "a label, the panel: not")
	check(WS._scroller(spin.get_line_edit()) == sc and WS._scroller(slider) == sc, "the panel round them found")
	sc.free()
