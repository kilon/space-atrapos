shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// A city's farmland (town_farms.gd, farmland_look.gd): the fields' ground draped over the world's, the standing
// grain, the vines' and the olive trees' leaves, the low dry-stone walls, posts and trunks - one material. Each
// vertex carries its colour (COLOR.rgb: the planet's soil, the crop's ripeness - made on the worker) and what it is
// (COLOR.a * 16: 0 ploughed soil, 1 standing grain from afar, 2 a plain leaf, 3 dry stone, 4 wood, 5 grass, 6 a crop's
// rows on the soil, 7 stubble, 8 a veined leaf, 9 a lamp, 10 a grape - glossy -, 11 an ear, 12 straw, 13 metal, 14 cloth, 15 trodden earth);
// UV in metres (across the rows, along them; a leaf's 0..1). The ground's soil and turf are the planet's own baked
// layers (ground_tex), the stones and wood the buildings' (surface_tex); the furrows and rows made here. Pulled towards the camera a little with distance (the
// roads' depth bias): never lost under the coarser ground far off.

#include "res://shaders/world/relief.gdshaderinc"
#include "res://shaders/world/surface.gdshaderinc"

uniform sampler2DArray ground_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;   // (tools/make_ground_textures.py: 0 soil, 1 turf, 4 gravel)

uniform float row_gap = 1.5;      // m between a crop's painted rows (kind 6)
uniform float furrow = 0.75;      // m between the plough's furrows (kind 0)

// The wind in the olive trees, the standing grain and the vines (farm_rig.gd: the Animation editor's "wind" clip of farm_olive /
// farm_grain / farm_vine - its amount and pace as these globals; 1 / 0 = the default wind). What sways has its own material
// (FarmSite.sway_material: `farm_sway` 2 grain, 3 vine; the olive trees are the flora's); the ground, the walls and the rest never move.
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif
global uniform float farm_sway_olive;
global uniform float farm_sway_grain;
global uniform float farm_sway_vine;
global uniform float farm_t_olive;
global uniform float farm_t_grain;
global uniform float farm_t_vine;
uniform int farm_sway = 0;

varying vec2 v_m;
varying flat float v_kind;   // (flat: interpolated, a constant came out 5.9999 on some pixels and 6 on others - each pixel its own pattern, a shimmer)
varying vec3 v_col;
varying float v_d;

void vertex() {
	if (farm_sway > 0) {
		// (plant_rig.gd's sway_at: the bend grows with the height over the plant's stiff part - a breeze of 0.5)
		float amp = farm_sway == 1 ? farm_sway_olive : (farm_sway == 2 ? farm_sway_grain : farm_sway_vine);
		float gt = game_time + (farm_sway == 1 ? farm_t_olive : (farm_sway == 2 ? farm_t_grain : farm_t_vine));
		float stiff = farm_sway == 1 ? 0.8 : (farm_sway == 2 ? 0.1 : 0.3);
		float swayk = farm_sway == 1 ? 0.5 : (farm_sway == 2 ? 1.2 : 0.7);
		float k = amp * 1.15 * 0.04 * pow(max(max(VERTEX.y - stiff, 0.0) * swayk, 0.0), 1.3);
		float ph = MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.53;   // (each plant in its own phase)
		VERTEX.x += sin(1.7 * gt + ph) * k;
		VERTEX.z += cos(1.3 * gt + ph) * k * 0.7;
	}
	v_m = UV;
	v_kind = floor(COLOR.a * 16.0);
	v_col = v_kind == 9.0 ? COLOR.rgb : pow(COLOR.rgb, vec3(1.6));
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
	float d = length(vp);
	v_d = d;
	if (v_kind == 0.0 || v_kind == 5.0 || v_kind == 6.0 || v_kind == 7.0 || v_kind == 15.0) {   // (the ground's: drawn over the world's)
		// Only its depth pulled nearer: x, y and w kept, so its UVs interpolate true (pulling the whole position by a
		// different amount at each corner bent them a little in every triangle - a moire of its own in each).
		vec4 pp = PROJECTION_MATRIX * vec4(vp * (max(d - min(0.05 + d * 0.01, d * 0.5), 0.05) / max(d, 0.001)), 1.0);
		POSITION.z = pp.z / pp.w * POSITION.w;
	}
}

float n2(vec2 p) {
	return rl_noise2(p).x;
}

// How much of a pattern `freq` cycles a metre to keep where a pixel covers `px` m: all of it down to ~4 pixels a
// cycle, none by ~2 (finer than that it only shimmers - faded to its mean).
float keep(float freq, float px) {
	return 1.0 - smoothstep(0.25, 0.5, freq * px);
}

// A noise layer of `freq` cycles a metre, faded to its mean where it's finer than the pixels.
float n2f(vec2 m, float freq, float px) {
	return mix(0.5, n2(m * freq), keep(freq, px));
}

// A stripe (0..1) of period `per` m along x, faded to its mean likewise.
float stripe(float x, float per, float px) {
	return mix(0.5, 0.5 + 0.5 * cos(x / per * 6.2832), keep(1.0 / per, px));
}

// A ground layer at `m` (m), `tile` m across: xy its height's slope, z the height, w the tone (0.5 the ground's own).
vec4 ground(vec2 m, float layer, float tile) {
	vec4 t = texture(ground_tex, vec3(m / tile, layer));
	return vec4(1.0 - t.xy * 2.0, t.z, t.w);
}

// The same near and, further off, larger over it: no tiling seen across a field.
vec4 ground2(vec2 m, float layer) {
	vec4 a = ground(m, layer, 3.2);
	vec4 b = ground(m.yx * vec2(1.0, -1.0) + 7.3, layer, 13.7);
	float k = smoothstep(14.0, 70.0, v_d);
	return vec4(mix(a.xy, b.xy, k * 0.6), a.z, mix(a.w, 0.5, k * 0.5) + (b.w - 0.5) * mix(0.5, 1.1, k));
}

// A stripe's slope along x (`amp` m high).
float dstripe(float x, float per, float px, float amp) {
	return -sin(x / per * 6.2832) * 3.1416 / per * amp * keep(1.0 / per, px);
}

void fragment() {
	float k = floor(v_kind + 0.5);
	vec2 m = v_m;
	vec3 c = clamp(v_col, vec3(0.0), vec3(1.0));   // (0 .. 1: at a thin stalk's edge the anti-aliasing reads it past its ends - a flash in the glow)
	// (A pixel's footprint on the ground, m - its longer side: at a slant the patterns fade before they shimmer.)
	float px = max(length(dFdx(m)), length(dFdy(m)));
	vec2 sl = vec2(0.0);   // (the surface's slope along u and v)
	float rough = 0.92;
	float ao = 1.0;
	float spec = 0.3;
	bool plant = k == 2.0 || k == 8.0 || k == 11.0 || k == 12.0;
	if (k == 0.0 || k == 6.0) {   // --- soil: ploughed in furrows / mounded in beds
		vec4 g = ground2(m, 0.0);
		vec2 q = m + g.xy * 0.03;
		float per = k == 0.0 ? furrow : 0.75;
		float amp = k == 0.0 ? 0.075 : 0.12;
		float f = stripe(q.x, per, px);
		vec3 dry = c * vec3(1.12, 1.06, 0.98);
		vec3 wet = c * vec3(0.5, 0.44, 0.4);
		c = mix(wet, dry, clamp(f * 0.7 + (g.z - 0.3) * 0.9, 0.0, 1.0)) * (0.5 + g.w);
		sl = g.xy * 0.95 + vec2(dstripe(q.x, per, px, amp), 0.0);
		ao = mix(0.55, 1.0, clamp(f * 0.6 + g.z, 0.0, 1.0));
		if (k == 6.0) {   // (its beds from afar: each vegetable's green over the soil, where the plants themselves stop)
			float bed = floor((m.x - 1.6) / 6.75);
			float inb = smoothstep(0.0, 0.3, fract((m.x - 1.6) / 6.75) * 6.75) * smoothstep(6.3, 6.0, fract((m.x - 1.6) / 6.75) * 6.75);
			float h = rl_hash2(vec2(bed, 3.0));
			vec3 leaf = mix(vec3(0.16, 0.27, 0.13), vec3(0.24, 0.36, 0.1), h) * (0.6 + 0.8 * g.w);
			float far = smoothstep(60.0, 95.0, v_d);
			c = mix(c, leaf, inb * far * mix(0.8, smoothstep(0.35, 0.6, f), keep(1.0 / per, px)));
		}
		rough = 0.95;
	} else if (k == 1.0) {   // --- standing grain from afar: ears over ears
		vec4 g = ground2(m * vec2(1.6, 1.0), 1.0);
		float drift = ground(m, 1.0, 41.0).w;
		c *= (0.45 + 1.05 * g.w) * (0.72 + 0.56 * drift);
		c = mix(c, c * vec3(1.18, 1.08, 0.8), smoothstep(0.4, 0.8, g.z));
		sl = g.xy * 0.8;
		ao = 0.6 + 0.4 * smoothstep(0.1, 0.6, g.z);
		rough = 0.8;
	} else if (k == 3.0) {   // --- dry stone
		vec4 g = sf_flat(m, dFdx(m), dFdy(m), 10, 1.0);
		float tone = rl_noise2(m * 1.7).x;
		c *= (0.3 + 1.3 * g.w) * (0.86 + 0.26 * tone) * mix(vec3(0.95, 0.99, 1.05), vec3(1.08, 1.0, 0.88), smoothstep(0.3, 0.7, rl_noise2(m * 2.9 + 8.0).x));
		c = mix(c, vec3(0.34, 0.36, 0.17), smoothstep(0.6, 0.85, rl_noise2(m * 0.9 + 4.0).x) * 0.35);   // (lichen)
		sl = g.xy * 1.1;
		ao = 0.35 + 0.65 * smoothstep(0.05, 0.45, g.z);
		rough = 0.93;
	} else if (k == 4.0) {   // --- wood
		vec4 g = sf_flat(m.yx, dFdx(m.yx), dFdy(m.yx), 5, 0.5);
		c *= 0.4 + 1.2 * g.w;
		sl = g.yx * 0.8;
		rough = 0.85;
	} else if (k == 5.0) {   // --- turf
		vec4 g = ground2(m, 1.0);
		float bare = smoothstep(0.62, 0.8, ground(m + 3.0, 0.0, 23.0).w + (0.5 - g.z) * 0.3);
		vec4 e = ground(m, 0.0, 3.2);
		vec3 green = mix(c * vec3(0.72, 0.86, 0.55), c * vec3(1.22, 1.12, 0.8), clamp(g.w * 1.4 - 0.2, 0.0, 1.0)) * (0.55 + 0.9 * g.w);
		c = mix(green, vec3(0.34, 0.25, 0.17) * (0.5 + e.w), bare);
		sl = mix(g.xy, e.xy, bare);
		ao = 0.55 + 0.45 * smoothstep(0.1, 0.5, g.z);
		rough = 0.92;
	} else if (k == 7.0) {   // --- stubble: soil between rows of cut straw, chaff over it
		vec4 g = ground2(m, 0.0);
		vec4 h = ground2(m * vec2(1.0, 0.8) + 1.7, 1.0);
		float row = stripe(m.x - 0.15, 0.375, px);
		float chaff = clamp(row * 0.45 + h.z * 0.9 - g.z * 0.35, 0.0, 1.0);
		c = mix(c * vec3(0.5, 0.42, 0.36), c * vec3(1.12, 1.02, 0.8), smoothstep(0.15, 0.6, chaff)) * (0.5 + mix(g.w, h.w, 0.6));
		sl = mix(g.xy, h.xy, 0.5) + vec2(dstripe(m.x - 0.15, 0.375, px, 0.02), 0.0);
		rough = 0.92;
	} else if (k == 8.0) {   // --- a veined leaf (uv 0..1: across, along)
		float x = abs(m.x - 0.5);
		float rib = 1.0 - smoothstep(0.0, 0.035, x);
		float side = abs(fract((m.y - x * 0.9) * 5.0) - 0.5);
		float vein = max(rib, (1.0 - smoothstep(0.0, 0.09, 0.5 - side)) * 0.6) * keep(7.0, px);
		float mott = rl_noise2(m * 9.0).x;
		c = mix(c * (0.93 + 0.09 * smoothstep(0.0, 0.5, side)) * (0.86 + 0.28 * mott), c * 1.25 + vec3(0.03, 0.04, 0.012), vein * 0.42);
		c *= mix(1.0, 0.8, smoothstep(0.35, 0.5, x));   // (darker to its edge)
		rough = 0.55;
		spec = 0.4;
	} else if (k == 11.0) {   // --- an ear: kernels up it, two abreast
		vec2 q = vec2(m.x * 2.0, m.y * 7.0);
		q.y += step(1.0, q.x) * 0.5;
		vec2 f = fract(q) - 0.5;
		float grain = 1.0 - smoothstep(0.12, 0.5, length(f * vec2(0.9, 1.0)));
		c *= mix(0.95, 0.6 + 0.6 * grain, keep(8.0, px));
		rough = 0.62;
	} else if (k == 12.0) {   // --- straw: fine stalks along it
		float s = mix(0.5, rl_noise2(vec2(m.x * 90.0, m.y * 3.0)).x, keep(90.0, px));
		c *= 0.66 + 0.68 * s;
		rough = 0.7;
	} else if (k == 13.0) {
		rough = 0.42;
		spec = 0.6;
		METALLIC = 0.75;
	} else if (k == 14.0) {   // --- cloth
		vec2 w = abs(fract(m * 90.0) - 0.5);
		c *= mix(1.0, 0.8 + 0.4 * max(w.x, w.y), keep(90.0, px)) * (0.8 + 0.4 * rl_noise2(m * 6.0).x);
		rough = 0.95;
	} else if (k == 10.0) {
		rough = 0.22;
		spec = 0.5;
	} else if (k == 15.0) {   // --- trodden earth: worn hollows, stones, straw trodden in
		vec4 g = ground2(m, 0.0);
		vec4 h = ground2(m + 5.1, 4.0);
		float worn = ground(m, 0.0, 11.0).w;
		float st = smoothstep(0.62, 0.8, h.z) * smoothstep(0.5, 0.72, rl_noise2(m * 0.7).x);
		c = mix(c * (0.45 + 0.95 * g.w) * (0.72 + 0.56 * worn), vec3(0.42, 0.36, 0.28) * (0.5 + h.w), st);
		float chaff = keep(30.0, px) * smoothstep(0.8, 0.9, rl_noise2(vec2(m.x * 9.0 + m.y * 5.0, m.y * 30.0 - m.x * 14.0)).x) * smoothstep(0.45, 0.7, rl_noise2(m * 0.45 + 9.0).x);
		c = mix(c, vec3(0.62, 0.47, 0.2), chaff * 0.7);
		sl = mix(g.xy, h.xy, st) * 0.7;
		ao = 0.65 + 0.35 * smoothstep(0.1, 0.5, g.z);
		rough = 0.94;
	} else if (k == 9.0) {
		EMISSION = c * 3.0;
	}
	if (plant) {
		BACKLIGHT = c * vec3(0.4, 0.45, 0.2);   // (thin: the sun through it)
		if (!FRONT_FACING) NORMAL = -NORMAL;    // (lit as its own side whichever way it's seen)
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.6;
	NORMAL_MAP = normalize(vec3(-sl, 1.0)) * 0.5 + 0.5;
}
