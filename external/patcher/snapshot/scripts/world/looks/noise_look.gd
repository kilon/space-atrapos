class_name NoiseLook
extends RefCounted
## The game's shared 3D noise (Cosmos.noise_images: most world shaders sample it - noise_tex):
## NOISE_SIZE slices, NOISE_SIZE px square, seamless. Edited live in Morpheas (Talos): this file
## is the "Shared 3D noise" entry's source; its properties (PROPS) change the pattern and its
## tone - at their defaults (the game sets none) it's the noise as it always was.

const NOISE_SIZE := 64
const FEATURES := 4.0           # (blobs across a slice: the frequency, 4 / NOISE_SIZE)
const OCTAVES := 3
const SKIRT := 0.1              # (the seams' blend)

const TYPES := [FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.TYPE_SIMPLEX, FastNoiseLite.TYPE_PERLIN,
	FastNoiseLite.TYPE_CELLULAR, FastNoiseLite.TYPE_VALUE_CUBIC, FastNoiseLite.TYPE_VALUE]
const FRACTALS := [FastNoiseLite.FRACTAL_FBM, FastNoiseLite.FRACTAL_RIDGED, FastNoiseLite.FRACTAL_PING_PONG, FastNoiseLite.FRACTAL_NONE]

## What the noise is like (AssetProps).
const PROPS := [
	["Pattern", [
		["noise_type", 0, ["smooth simplex (its own)", "simplex", "Perlin", "cells", "cubic values", "values"], "The kind of noise: smooth blobs, sharper simplex, Perlin, cells, or blocky values."],
		["fractal", 0, ["layered (its own)", "ridged", "ping-pong", "one layer"], "How its layers stack: soft layers, sharp ridges, bands folded back and forth, or one layer alone."],
		["frequency", 1.0, 0.25, 6.0, "How many blobs across a slice (x its own 4): finer or broader."],
		["octaves", 3, 1, 8, "Layers of finer and finer detail."],
		["lacunarity", 2.0, 1.2, 4.0, "How much finer each layer is than the one before."],
		["gain", 0.5, 0.1, 1.0, "How strong each finer layer is against the one before."],
		["weighted", 0.0, 0.0, 1.0, "The finer layers weaker where the broad ones are low: smoother valleys."],
		["noise_seed", 0, 0, 999, "Another pattern of the same kind."],
		["offset_x", 0.0, -100.0, 100.0, "The pattern slid along x."],
		["offset_y", 0.0, -100.0, 100.0, "The pattern slid along y."],
		["offset_z", 0.0, -100.0, 100.0, "The pattern slid through the slices."],
		["warp", 0.0, 0.0, 60.0, "The pattern bent and swirled (how far, px)."],
	]],
	["Tone", [
		["contrast", 1.0, 0.0, 4.0, "Darks darker and lights lighter (over 1), or all towards grey."],
		["brightness", 0.0, -0.5, 0.5, "Everything lighter or darker."],
		["gamma", 1.0, 0.25, 4.0, "The middle tones lifted (over 1) or sunk."],
		["invert", 0, ["no", "yes"], "Light and dark swapped."],
		["floor", 0.0, 0.0, 0.9, "Everything below this black, the rest stretched to fill."],
		["ceiling", 1.0, 0.1, 1.0, "Everything above this white, the rest stretched to fill."],
		["levels", 0, 0, 16, "Flat steps of grey instead of smooth tones (how many; 0 smooth)."],
		["ridges", 0.0, 0.0, 1.0, "Folded into sharp ridges where it was mid-grey."],
		["billow", 0.0, 0.0, 1.0, "Folded into soft billows, dark where it was mid-grey."],
		["fold", 0.0, 0.0, 1.0, "Folded into rings of tone, like contour lines."],
		["spikes", 0.0, 0.0, 1.0, "Only the brightest left bright: sparse peaks."],
		["holes", 0.0, 0.0, 0.8, "Everything darker than this cut to black: holes."],
	]],
	["Layers", [
		["detail", 0.0, 0.0, 1.0, "A finer noise mixed in (four times as fine)."],
		["cells", 0.0, 0.0, 1.0, "A cell pattern mixed in."],
		["stripes", 0.0, 0.0, 1.0, "Stripes across the slices mixed in."],
		["rings", 0.0, 0.0, 1.0, "Rings round each slice's middle mixed in."],
		["edges", 0.0, 0.0, 1.0, "Where the tone changes fastest, brightened: outlines."],
		["grain", 0.0, 0.0, 0.3, "Fine grain over it all."],
		["smooth", 0, 0, 4, "Blurred, this many times."],
		["skirt", 0.1, 0.0, 0.5, "How wide the seams' blend is (the slices tile)."],
	]],
	["Layout", [
		["resolution", 0, ["64 (its own)", "32", "128"], "Its size: slices and pixels a side."],
		["slice_shift", 0, 0, 63, "The slices rolled round: another slice first."],
		["flip", 0, ["none", "across", "upside down"], "Each slice mirrored across or upside down."],
		["transpose", 0, ["no", "yes"], "Turned on its side: the slices cut the other way."],
	]],
]


## `v`'s properties that aren't at their defaults ({} - none: the noise as it is).
static func moved(v: Dictionary) -> Dictionary:
	var out := {}
	for c: Array in PROPS:
		for d: Array in c[1]:
			if v.has(d[0]) and v[d[0]] != d[1]:
				out[d[0]] = v[d[0]]
	return out


static func val(m: Dictionary, k: String) -> Variant:
	if m.has(k):
		return m[k]
	for c: Array in PROPS:
		for d: Array in c[1]:
			if d[0] == k:
				return d[1]
	return null


## (Any thread) The slices (`params`: its properties - none, the game's noise).
static func images(params := {}) -> Array[Image]:
	var m := moved(params)
	var size := NOISE_SIZE
	if m.has("resolution"):
		size = [NOISE_SIZE, 32, 128][int(m["resolution"])]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = FEATURES / NOISE_SIZE
	n.fractal_octaves = OCTAVES
	if m.is_empty():
		return n.get_seamless_image_3d(NOISE_SIZE, NOISE_SIZE, NOISE_SIZE, false, SKIRT)
	var f := func(k: String) -> float: return float(val(m, k))
	n.noise_type = TYPES[int(val(m, "noise_type"))]
	n.fractal_type = FRACTALS[int(val(m, "fractal"))]
	n.frequency = FEATURES / size * f.call("frequency")
	n.fractal_octaves = int(val(m, "octaves"))
	n.fractal_lacunarity = f.call("lacunarity")
	n.fractal_gain = f.call("gain")
	n.fractal_weighted_strength = f.call("weighted")
	n.seed = int(val(m, "noise_seed"))
	n.offset = Vector3(f.call("offset_x"), f.call("offset_y"), f.call("offset_z"))
	if f.call("warp") > 0.0:
		n.domain_warp_enabled = true
		n.domain_warp_amplitude = f.call("warp")
	var imgs: Array[Image] = n.get_seamless_image_3d(size, size, size, int(val(m, "invert")) == 1, f.call("skirt"))
	var extra := {}   # (the layers mixed in: their slices)
	if f.call("detail") > 0.0:
		var d := n.duplicate() as FastNoiseLite
		d.frequency *= 4.0
		d.seed += 1
		extra["detail"] = d.get_seamless_image_3d(size, size, size, false, f.call("skirt"))
	if f.call("cells") > 0.0:
		var c := FastNoiseLite.new()
		c.noise_type = FastNoiseLite.TYPE_CELLULAR
		c.frequency = n.frequency * 1.5
		extra["cells"] = c.get_seamless_image_3d(size, size, size, false, f.call("skirt"))
	var tone := ["contrast", "brightness", "gamma", "floor", "ceiling", "levels", "ridges", "billow", "fold", "spikes", "holes",
		"detail", "cells", "stripes", "rings", "grain"].any(func(k): return m.has(k))
	var jit := RandomNumberGenerator.new()
	jit.seed = 4242
	var k_detail: float = f.call("detail")
	var k_cells: float = f.call("cells")
	var k_stripes: float = f.call("stripes")
	var k_rings: float = f.call("rings")
	var k_ridges: float = f.call("ridges")
	var k_billow: float = f.call("billow")
	var k_fold: float = f.call("fold")
	var k_spikes: float = f.call("spikes")
	var k_contrast: float = f.call("contrast")
	var k_bright: float = f.call("brightness")
	var k_gamma: float = 1.0 / f.call("gamma")
	var k_floor: float = f.call("floor")
	var k_span := maxf(f.call("ceiling") - k_floor, 0.01)
	var k_holes: float = f.call("holes")
	var k_levels := float(int(val(m, "levels")) - 1)
	var k_grain: float = f.call("grain")
	for z in imgs.size():
		var im: Image = imgs[z]
		if im.get_format() != Image.FORMAT_L8:
			im.convert(Image.FORMAT_L8)
		if tone:
			var data := im.get_data()
			var ex := {}
			for k in extra:
				var e: Image = extra[k][z]
				if e.get_format() != Image.FORMAT_L8:
					e.convert(Image.FORMAT_L8)
				ex[k] = e.get_data()
			for i in data.size():
				var t := data[i] / 255.0
				var x := i % size
				var y := i / size
				if k_detail > 0.0:
					t = lerpf(t, ex["detail"][i] / 255.0, k_detail)
				if k_cells > 0.0:
					t = lerpf(t, ex["cells"][i] / 255.0, k_cells)
				if k_stripes > 0.0:
					t = lerpf(t, 0.5 + 0.5 * sin(TAU * 4.0 * (y + z) / size), k_stripes)
				if k_rings > 0.0:
					t = lerpf(t, 0.5 + 0.5 * sin(TAU * 4.0 * Vector2(x - size * 0.5, y - size * 0.5).length() / size), k_rings)
				if k_ridges > 0.0:
					t = lerpf(t, 1.0 - absf(2.0 * t - 1.0), k_ridges)
				if k_billow > 0.0:
					t = lerpf(t, absf(2.0 * t - 1.0), k_billow)
				if k_fold > 0.0:
					t = lerpf(t, 0.5 + 0.5 * sin(t * TAU * 3.0), k_fold)
				if k_spikes > 0.0:
					t = lerpf(t, pow(t, 4.0), k_spikes)
				t = (t - 0.5) * k_contrast + 0.5 + k_bright
				t = pow(clampf(t, 0.0, 1.0), k_gamma)
				t = clampf((t - k_floor) / k_span, 0.0, 1.0)
				if t < k_holes:
					t = 0.0
				if k_levels > 0.0:
					t = roundf(t * k_levels) / k_levels
				if k_grain > 0.0:
					t += jit.randf_range(-1.0, 1.0) * k_grain
				data[i] = clampi(int(t * 255.0), 0, 255)
			im.set_data(size, size, false, Image.FORMAT_L8, data)
		if m.has("edges"):
			var src := im.duplicate() as Image
			for y in size:
				for x in size:
					var c0 := src.get_pixel(x, y).r
					var g := absf(src.get_pixel((x + 1) % size, y).r - c0) + absf(src.get_pixel(x, (y + 1) % size).r - c0)
					im.set_pixel(x, y, Color.from_hsv(0, 0, clampf(c0 + g * 4.0 * f.call("edges"), 0.0, 1.0)))
		for s in int(val(m, "smooth")):
			var half := im.duplicate() as Image
			half.resize(maxi(size / 2, 1), maxi(size / 2, 1), Image.INTERPOLATE_BILINEAR)
			half.resize(size, size, Image.INTERPOLATE_BILINEAR)
			im.copy_from(half)
		match int(val(m, "flip")):
			1:
				im.flip_x()
			2:
				im.flip_y()
	if int(val(m, "slice_shift")) != 0:
		var k := int(val(m, "slice_shift")) % imgs.size()
		var rolled: Array[Image] = []
		rolled.append_array(imgs.slice(k))
		rolled.append_array(imgs.slice(0, k))
		imgs = rolled
	if int(val(m, "transpose")) == 1:
		var out: Array[Image] = []
		for x in size:
			var im := Image.create(size, size, false, Image.FORMAT_L8)
			for y in size:
				for z in size:
					im.set_pixel(z, y, imgs[z].get_pixel(x, y))
			out.append(im)
		imgs = out
	return imgs
