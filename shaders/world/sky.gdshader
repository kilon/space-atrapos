// The sky of a star system in the 3D game (Cosmos): stars (two layers of
// points hashed from the view direction, coloured), the galaxy's band and the
// system's nebulae (the 3D noise, tinted) - no textures to load, a few
// lookups a pixel.
shader_type sky;

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec4 neb_a : source_color = vec4(0.3, 0.15, 0.5, 1.0);
uniform vec4 neb_b : source_color = vec4(0.1, 0.35, 0.5, 1.0);
uniform vec3 band_axis = vec3(0.3, 0.9, 0.2);
uniform float seed = 0.0;
uniform float neb_strength = 1.0;
// (the look's numbers - SkyLook's properties set them; these defaults are the game's sky)
uniform float star_density = 1.0;     // every layer's share of cells with a star (x)
uniform float star_brightness = 1.0;
uniform float star_size = 0.16;       // a star's radius (cells)
uniform float star_jitter = 0.7;      // how far off its cell's middle
uniform float star_colours = 1.0;     // 0: all white, 1: warm to cool
uniform float star_temperature = 0.0; // the colours pushed cool (over 0) or warm
uniform vec3 fine_layer = vec3(180.0, 0.05, 1.0);    // cells a radian, density, brightness
uniform vec3 far_layer = vec3(420.0, 0.06, 0.6);
uniform vec3 bright_layer = vec3(75.0, 0.012, 1.5);
uniform float band_width = 3.2;       // (its sharpness: higher, narrower)
uniform float band_brightness = 1.0;
uniform float band_haze = 0.04;
uniform float band_mottle = 0.08;
uniform vec3 band_color = vec3(0.5, 0.55, 0.7);
uniform vec3 band_stars = vec3(600.0, 0.12, 0.5);    // cells a radian, density, brightness
uniform float neb_scale = 0.55;
uniform float neb_detail = 1.3;
uniform float neb_mottle_scale = 3.7;
uniform float neb_low = 0.5;
uniform float neb_high = 0.95;
uniform float neb_power = 1.6;
uniform float neb_bright = 0.16;
uniform float neb_mix = 0.5;          // (where the two colours meet)

vec3 hash3(vec3 p) {
	uvec3 q = uvec3(ivec3(p) + 32768) * uvec3(1597334673u, 3812015801u, 2798796415u);
	q = (q.x ^ q.y ^ q.z) * uvec3(1597334673u, 3812015801u, 2798796415u);
	return vec3(q) * (1.0 / 4294967295.0);
}

// One layer of stars: a star in some of the cells of a 3D grid of k cells a
// radian, round dots never thinner than ~1.3 pixels (PX: a pixel's angle at
// 1080 lines and the game's ~70 degree view) - smaller ones are spread wider
// and dimmed to the same light: no star blinks out between pixels (aliasing).
const float PX = 0.00115;

float stars(vec3 d, float k, float density, out vec3 tint) {
	vec3 p = d * k;
	vec3 id = floor(p);
	vec3 h = hash3(id + seed);
	tint = vec3(1.0);
	if (h.x > density * star_density) return 0.0;
	vec3 c = id + 0.5 + (hash3(id + 7.0) - 0.5) * star_jitter;
	vec3 to = c - p;
	float dd = length(to - d * dot(to, d));      // across the view ray (cells)
	float r0 = star_size;
	float r = max(r0, 1.3 * PX * k);
	float s = exp(-dd * dd / (r * r) * 2.5) * (r0 * r0) / (r * r) * (0.3 + 1.7 * h.y * h.y);
	tint = mix(vec3(1.0), mix(vec3(1.0, 0.75, 0.55), vec3(0.7, 0.82, 1.0), clamp(h.z + star_temperature, 0.0, 1.0)), star_colours);
	return s * star_brightness;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 t1, t2, t3;
	vec3 col = stars(d, fine_layer.x, fine_layer.y, t1) * t1 * fine_layer.z + stars(d, far_layer.x, far_layer.y, t2) * t2 * far_layer.z
		+ stars(d, bright_layer.x, bright_layer.y, t3) * t3 * bright_layer.z;
	float band = exp(-pow(dot(d, normalize(band_axis)) * band_width, 2.0));
	float n = texture(noise_tex, d * neb_detail + seed * 0.01).r;
	float n2 = texture(noise_tex, d * neb_mottle_scale + 0.3).r;
	col += band_color * band * (band_haze + band_mottle * n2) * band_brightness + band * band * stars(d, band_stars.x, band_stars.y, t1) * band_stars.z;
	float nn = texture(noise_tex, d * neb_scale + 0.17).r * 0.7 + n * 0.3;
	float neb = pow(smoothstep(neb_low, neb_high, nn), neb_power);
	col += mix(neb_a.rgb, neb_b.rgb, smoothstep(neb_mix - 0.2, neb_mix + 0.2, n2)) * neb * neb_bright * neb_strength;
	COLOR = col;
}
