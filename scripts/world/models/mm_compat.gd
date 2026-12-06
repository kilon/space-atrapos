extends RefCounted
## MultiMeshes with custom data in the web's renderer (Compatibility - GLES3): there a MultiMesh's colour and custom
## data share one packed slot, and one with custom data but no colours never has its colour half written - the
## shader's COLOR is multiplied by whatever bits lie there (for the plants: their size and reach read as half floats -
## trees in glowing pinks, yellows and whites). So in that renderer each such MultiMesh carries colours too, all white:
## `prep` before its instance_count is set, then `buffer` on a buffer made without colours (TRANSFORM_3D + custom,
## 16 floats an instance -> 20, white between), or `white` after setting its instances one by one. Elsewhere
## (Forward+, the desktop game) all three do nothing. A script of its own, no class name: loaded by path.

static var ON := RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Before its instance_count: colours too, in the web's renderer.
static func prep(mm: MultiMesh) -> void:
	if ON:
		mm.use_colors = true


## A TRANSFORM_3D + custom buffer (16 floats an instance) as the MultiMesh `prep` made wants it: in the web's
## renderer a white colour put between (20 floats) - with images' blits, not a loop a float at a time.
static func buffer(b: PackedFloat32Array) -> PackedFloat32Array:
	if not ON or b.is_empty():
		return b
	var n := b.size() / 16
	var src := Image.create_from_data(4, n, false, Image.FORMAT_RGBAF, b.to_byte_array())   # (a row an instance: 3 texels of its transform, 1 of its custom)
	var dst := Image.create_empty(5, n, false, Image.FORMAT_RGBAF)
	dst.blit_rect(src, Rect2i(0, 0, 3, n), Vector2i.ZERO)
	dst.fill_rect(Rect2i(3, 0, 1, n), Color.WHITE)
	dst.blit_rect(src, Rect2i(3, 0, 1, n), Vector2i(4, 0))
	return dst.get_data().to_float32_array()


## After its instances are set one by one (set_instance_custom_data): their colours white, in the web's renderer.
static func white(mm: MultiMesh) -> void:
	if ON:
		for i in mm.instance_count:
			mm.set_instance_color(i, Color.WHITE)
