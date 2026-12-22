// The sky of a star system in the 3D game (Cosmos): stars (two layers of
// points hashed from the view direction, coloured), the galaxy's band and the
// system's nebulae (the 3D noise, tinted) - no textures to load, a few
// lookups a pixel.
shader_type sky;
render_mode use_half_res_pass;   // (the nebulae, soft: drawn a quarter the pixels; the stars at full size)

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

// (the great one of this sky - nebula.gdshaderinc: where, across and up it, its tangent's half-width; -1: none)
uniform int great_kind = -1;
uniform vec3 great_dir = vec3(0.0, 0.3, -1.0);
uniform float great_turn = 0.4;
uniform float great_size = 0.42;
uniform float great_bright = 0.6;

#include "nebula.gdshaderinc"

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
	float mag = 0.1 + 2.6 * pow(h.y, 6.0);       // (most of them faint, a few that stand out)
	float s = exp(-dd * dd / (r * r) * 2.5) * (r0 * r0) / (r * r) * mag;
	s += exp(-dd * 11.0) * smoothstep(0.42, 0.2, dd) * 0.1 * smoothstep(0.9, 2.4, mag);   // (the brightest: a soft glow round them)
	tint = mix(vec3(1.0), mix(vec3(1.0, 0.75, 0.55), vec3(0.7, 0.82, 1.0), clamp(h.z + star_temperature, 0.0, 1.0)), star_colours);
	return s * star_brightness;
}

// The galaxy's band and the clouds of gas: rgb their light, a how much their dust hides of the stars.
vec4 deep(vec3 d) {
	vec3 ax = normalize(band_axis);
	float off = dot(d, ax);
	vec3 core_at = normalize(cross(ax, vec3(sin(seed), 0.2, cos(seed))));
	float heart = max(dot(d, core_at), 0.0);         // (one way along it the galaxy's middle: wider, golden)
	vec3 q = d * neb_mottle_scale;
	float wob = (nb(d * 1.7 + seed * 0.01) - 0.5) * 0.22;
	float wide = band_width * mix(1.15, 0.72, pow(heart, 3.0));
	float band = exp(-pow((off + wob * 0.4) * wide, 2.0));
	float mott = nb_fbm(q * 0.55);
	float lane = smoothstep(0.47, 0.68, nb_fbm(q * 0.4 + 0.37)) * exp(-pow((off + wob) * wide * 2.3, 2.0));   // (its dust: dark rifts down its middle)
	vec3 bc = mix(band_color, vec3(0.95, 0.72, 0.48), pow(heart, 4.0) * 0.75);
	vec3 col = bc * band * (band_haze + band_mottle * mott * mott * 3.2) * band_brightness * 0.42 * (1.0 + 1.1 * pow(heart, 5.0)) * (1.0 - lane * 0.8);
	// (veils of the system's own gas, in its owner's colours: folded, threaded)
	vec3 w = vec3(nb(d * neb_scale + 0.1), nb(d * neb_scale + 0.4), nb(d * neb_scale + 0.7)) - 0.5;
	vec3 p = d * neb_scale + w * 0.55 + 0.17 + seed * 0.01;
	float n = nb_fbm(p) * 0.7 + nb(d * neb_detail + seed * 0.01) * 0.3;
	float neb = pow(smoothstep(neb_low - 0.02, neb_high - 0.2, n), neb_power);
	float th = nb_web(p * 3.1, 5.0);
	float mx = smoothstep(neb_mix - 0.16, neb_mix + 0.16, nb(p * 2.3 + 0.6));
	col += mix(neb_a.rgb, neb_b.rgb, mx) * neb * (0.65 + 1.5 * th) * neb_bright * 1.5 * neb_strength;
	float hide = max(lane * 0.8, 0.0);
	if (great_kind >= 0) {
		float c = dot(d, great_dir);
		if (c > 0.2) {
			vec3 e1 = normalize(cross(great_dir, vec3(0.31, 0.9, 0.27)));
			vec3 e2 = cross(e1, great_dir);
			vec2 uv = vec2(dot(d, e1), dot(d, e2)) / c / great_size;
			float ct = cos(great_turn);
			float st = sin(great_turn);
			uv = vec2(ct * uv.x + st * uv.y, ct * uv.y - st * uv.x);
			float k = 1.0 - smoothstep(1.1, 1.45, length(uv));
			if (k > 0.0) {
				vec4 g = great_nebula(uv, great_kind, seed, neb_a.rgb, neb_b.rgb);
				col = col * (1.0 - g.a * k) + g.rgb * k * great_bright;
				hide = max(hide, g.a * k);
			}
		}
	}
	return vec4(col, hide);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	if (AT_HALF_RES_PASS) {
		vec4 g = deep(d);
		COLOR = g.rgb;
		ALPHA = 1.0 - g.a;
	} else {
		vec4 g = AT_CUBEMAP_PASS ? deep(d) : HALF_RES_COLOR;
		float seen = AT_CUBEMAP_PASS ? 1.0 - g.a : g.a;
		vec3 t1, t2, t3;
		float band = exp(-pow(dot(d, normalize(band_axis)) * band_width, 2.0));
		vec3 col = stars(d, fine_layer.x, fine_layer.y * (0.75 + band), t1) * t1 * fine_layer.z
			+ stars(d, far_layer.x, far_layer.y * (0.7 + band * 1.6), t2) * t2 * far_layer.z;
		col += band * band * stars(d, band_stars.x, band_stars.y * 1.6, t1) * band_stars.z;
		col *= seen;
		col += stars(d, bright_layer.x, bright_layer.y, t3) * t3 * bright_layer.z;   // (the bright ones: nearer than the clouds)
		COLOR = col + g.rgb;
	}
}
