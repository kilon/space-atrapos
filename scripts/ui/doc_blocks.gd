extends RefCounted
## A docs page laid out as blocks (EditorDocs.blocks): its text in runs of justified paragraphs, and between them the
## live examples (DocExample: 3D assets you turn, Proteas you run, the game's code, 2D demos). The Archive shows a page
## this way when it has examples (its "Blocks" column, made when missing - live reload); text alone stays one label.
## No class name (loaded by path).

const EXAMPLE := "res://scripts/ui/doc_example.gd"
const FONT := 17


## `col` filled with the page's blocks; links in the text call `on_link(meta)`.
static func fill(col: VBoxContainer, blocks: Array, on_link: Callable) -> void:
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	for b: Dictionary in blocks:
		if b.has("bb"):
			col.add_child(text(str(b["bb"]), on_link))
		else:
			var ex: Control = load(EXAMPLE).make(b)
			if ex != null:
				col.add_child(ex)


## A run of the page's text: as tall as its lines (the column scrolls), lines 1.5 apart.
static func text(bb: String, on_link: Callable) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = true
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style(r, FONT)
	r.set_meta("no_tip", true)
	if on_link.is_valid():
		r.meta_clicked.connect(on_link)
	r.text = bb
	return r


## The page text's look: its size, its lines 1.5 apart.
static func style(r: RichTextLabel, fs: int) -> void:
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "mono_font_size"]:
		r.add_theme_font_size_override(k, fs)
	r.add_theme_constant_override("line_separation", roundi(fs * EditorDocs.LINE_GAP))
