shader_type spatial;
render_mode cull_back, depth_draw_opaque;
// A city's farmland (town_farms.gd, farmland_look.gd): the fields' ground draped over the world's, the standing
// grain, the vines' and the olive trees' leaves, the low dry-stone walls, posts and trunks - one material. Each
// vertex carries its colour (COLOR.rgb: the planet's soil, the crop's ripeness - made on the worker) and what it is
// (COLOR.a * 8: 0 ploughed soil, 1 standing grain, 2 leaves, 3 dry stone, 4 wood, 5 grass, 6 a crop's rows on the
// soil, 7 stubble); UV in metres (across the rows, along them). The pattern of each made here - furrows, ears,
// leaves, stones in courses - its relief bending the normal. Pulled towards the camera a little with distance (the
// roads' depth bias): never lost under the coarser ground far off.

#include "res://shaders/world/relief.gdshaderinc"

uniform float row_gap = 1.5;      // m between a crop's painted rows (kind 6)
uniform float furrow = 0.75;      // m between the plough's furrows (kind 0)

// The wind in the olive trees, the standing grain and the vines (farm_rig.gd: the Animation editor's "wind" clip of farm_olive /
// farm_grain / farm_vine - its amount and pace as these globals; 1 / 0 = the default wind). The instances to sway are marked
// (FarmSite.mark: `farm_sway` 1 olive tree, 2 grain, 3 vine); the ground, the walls and the rest never move.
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
instance uniform int farm_sway = 0;

varying vec2 v_m;
varying flat float v_kind;   // (flat: interpolated, a constant came out 5.9999 on some pixels and 6 on others - each pixel its own pattern, a shimmer)
varying vec3 v_col;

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
	v_kind = floor(COLOR.a * 8.0 + 0.5);
	v_col = COLOR.rgb;
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
	float d = length(vp);
	if (v_kind == 0.0 || v_kind == 5.0 || v_kind == 6.0 || v_kind == 7.0) {   // (the ground's: drawn over the world's)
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

// The surface's height (m) at metres `m` for kind `k`: the relief its normal follows (each pattern faded out where
// it's finer than the pixels: `px` m a pixel).
float relief(vec2 m, float k, float px) {
	if (k == 0.0) {   // (furrows across, clods)
		return stripe(m.x, furrow, px) * 0.06 + n2f(m, 3.0, px) * 0.02 + n2f(m, 9.0, px) * 0.008;
	}
	if (k == 1.0) {   // (the grain's ears: rows along, tufts)
		return mix(0.5, n2(m * vec2(2.5, 5.0)), keep(5.0, px)) * 0.08 + n2f(m, 11.0, px) * 0.04;
	}
	if (k == 2.0) {   // (leaves)
		return n2f(m, 4.0, px) * 0.06 + n2f(m, 13.0, px) * 0.03;
	}
	if (k == 3.0) {   // (dry stones in rough courses)
		vec2 q = m * vec2(3.0, 4.5);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 f = fract(q);
		float e = min(min(f.x, 1.0 - f.x) / 3.0, min(f.y, 1.0 - f.y) / 4.5);
		return mix(0.8, smoothstep(0.0, max(0.03, px), e), keep(4.5, px)) * 0.04 + n2f(m, 7.0, px) * 0.02;
	}
	if (k == 6.0) {   // (a crop's rows: mounded, its plants along them)
		return stripe(m.x, row_gap, px) * (0.05 + 0.05 * mix(0.5, n2(m * vec2(1.5, 3.0)), keep(3.0, px)));
	}
	if (k == 7.0) {   // (stubble: short rows of cut stalks)
		return stripe(m.x, 0.3, px) * 0.015 + n2f(m, 6.0, px) * 0.015;
	}
	return n2f(m, 5.0, px) * 0.02 + n2f(m, 17.0, px) * 0.008;
}

void fragment() {
	float k = floor(v_kind + 0.5);
	vec2 m = v_m;
	vec3 c = v_col;
	// (A pixel's footprint on the ground, m - its longer side: at a slant the patterns fade before they shimmer.)
	float px = max(length(dFdx(m)), length(dFdy(m)));
	float na = n2f(m, 0.35, px);
	float nb = n2f(m, 2.3, px);
	float nc = n2f(m, 8.0, px);
	float rough = 0.92;
	if (k == 0.0) {
		float f = stripe(m.x, furrow, px);
		c *= (0.72 + 0.32 * f) * (0.88 + 0.22 * na) * (0.94 + 0.12 * nc);
		rough = 0.96;
	} else if (k == 1.0) {
		float ear = smoothstep(0.45, 0.8, mix(0.5, n2(m * vec2(3.0, 7.0)), keep(7.0, px)));
		c *= (0.8 + 0.25 * na) * (0.85 + 0.2 * nb);
		c = mix(c, c * vec3(1.15, 1.08, 0.82), ear * 0.6);
		c *= 0.8 + 0.25 * nc;
		rough = 0.85;
	} else if (k == 2.0) {
		c *= (0.7 + 0.45 * nb) * (0.85 + 0.25 * nc) * (0.9 + 0.2 * na);
		rough = 0.78;
	} else if (k == 3.0) {
		vec2 q = m * vec2(3.0, 4.5);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 f = fract(q);
		float e = min(min(f.x, 1.0 - f.x) / 3.0, min(f.y, 1.0 - f.y) / 4.5);
		float kq = keep(4.5, px);
		float tone = mix(0.5, rl_hash2(floor(q)), kq);
		c *= (0.75 + 0.4 * tone) * (0.9 + 0.15 * nc);
		c *= mix(0.85, mix(0.45, 1.0, smoothstep(0.0, max(0.025, px), e)), kq);
		rough = 0.95;
	} else if (k == 4.0) {
		c *= 0.8 + 0.3 * mix(0.5, n2(m * vec2(1.0, 14.0)), keep(14.0, px));
		rough = 0.88;
	} else if (k == 6.0) {
		float a = stripe(m.x, row_gap, px);
		float plant = smoothstep(0.35, 0.75, a) * smoothstep(0.25, 0.6, mix(0.5, n2(m * vec2(1.2, 2.2)), keep(2.2, px)) + 0.15);
		vec3 soil = c * vec3(0.62, 0.5, 0.4) * (0.85 + 0.3 * na);
		vec3 leaf = vec3(0.2, 0.36, 0.11) * (0.75 + 0.5 * nb) * (0.85 + 0.3 * nc);
		c = mix(soil, leaf, plant);
		rough = mix(0.96, 0.8, plant);
	} else if (k == 7.0) {
		float s = stripe(m.x, 0.3, px);
		c *= (0.75 + 0.3 * s) * (0.85 + 0.25 * na) * (0.9 + 0.15 * nc);
		rough = 0.93;
	} else {
		c *= (0.78 + 0.35 * na) * (0.9 + 0.2 * nb) * (0.92 + 0.14 * nc);
		rough = 0.95;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	float e = clamp(px * 0.8, 0.005, 0.08);
	float h0 = relief(m, k, px);
	float hx = relief(m + vec2(e, 0.0), k, px);
	float hy = relief(m + vec2(0.0, e), k, px);
	NORMAL_MAP = normalize(vec3((h0 - hx) / e, (h0 - hy) / e, 1.0)) * 0.5 + 0.5;
}
