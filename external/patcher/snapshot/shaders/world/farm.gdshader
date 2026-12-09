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

varying vec2 v_m;
varying float v_kind;
varying vec3 v_col;

void vertex() {
	v_m = UV;
	v_kind = floor(COLOR.a * 8.0 + 0.5);
	v_col = COLOR.rgb;
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(vp);
	if (v_kind == 0.0 || v_kind == 5.0 || v_kind == 6.0 || v_kind == 7.0) {   // (the ground's: drawn over the world's)
		vp *= max(d - min(0.05 + d * 0.01, d * 0.5), 0.05) / max(d, 0.001);
	}
	POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
}

float n2(vec2 p) {
	return rl_noise2(p).x;
}

// The surface's height (m) at metres `m` for kind `k`: the relief its normal follows.
float relief(vec2 m, float k) {
	if (k == 0.0) {   // (furrows across, clods)
		float f = 0.5 + 0.5 * cos(m.x / furrow * 6.2832);
		return f * 0.06 + n2(m * 3.0) * 0.02 + n2(m * 9.0) * 0.008;
	}
	if (k == 1.0) {   // (the grain's ears: rows along, tufts)
		return n2(m * vec2(2.5, 5.0)) * 0.08 + n2(m * 11.0) * 0.04;
	}
	if (k == 2.0) {   // (leaves)
		return n2(m * 4.0) * 0.06 + n2(m * 13.0) * 0.03;
	}
	if (k == 3.0) {   // (dry stones in rough courses)
		vec2 q = m * vec2(3.0, 4.5);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 f = fract(q);
		float e = min(min(f.x, 1.0 - f.x) / 3.0, min(f.y, 1.0 - f.y) / 4.5);
		return smoothstep(0.0, 0.03, e) * 0.04 + n2(m * 7.0) * 0.02;
	}
	if (k == 6.0) {   // (a crop's rows: mounded, its plants along them)
		float a = 0.5 + 0.5 * cos(m.x / row_gap * 6.2832);
		return a * (0.05 + 0.05 * n2(m * vec2(1.5, 3.0)));
	}
	if (k == 7.0) {   // (stubble: short rows of cut stalks)
		return (0.5 + 0.5 * cos(m.x / 0.3 * 6.2832)) * 0.015 + n2(m * 6.0) * 0.015;
	}
	return n2(m * 5.0) * 0.02 + n2(m * 17.0) * 0.008;
}

void fragment() {
	float k = v_kind;
	vec2 m = v_m;
	vec3 c = v_col;
	float na = n2(m * 0.35);
	float nb = n2(m * 2.3);
	float nc = n2(m * 8.0);
	float rough = 0.92;
	if (k == 0.0) {
		float f = 0.5 + 0.5 * cos(m.x / furrow * 6.2832);
		c *= (0.72 + 0.32 * f) * (0.88 + 0.22 * na) * (0.94 + 0.12 * nc);
		rough = 0.96;
	} else if (k == 1.0) {
		float ear = smoothstep(0.45, 0.8, n2(m * vec2(3.0, 7.0)));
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
		float tone = rl_hash2(floor(q));
		c *= (0.75 + 0.4 * tone) * (0.9 + 0.15 * nc);
		c *= mix(0.45, 1.0, smoothstep(0.0, 0.025, e));
		rough = 0.95;
	} else if (k == 4.0) {
		c *= 0.8 + 0.3 * n2(m * vec2(1.0, 14.0));
		rough = 0.88;
	} else if (k == 6.0) {
		float a = 0.5 + 0.5 * cos(m.x / row_gap * 6.2832);
		float plant = smoothstep(0.35, 0.75, a) * smoothstep(0.25, 0.6, n2(m * vec2(1.2, 2.2)) + 0.15);
		vec3 soil = c * vec3(0.62, 0.5, 0.4) * (0.85 + 0.3 * na);
		vec3 leaf = vec3(0.2, 0.36, 0.11) * (0.75 + 0.5 * nb) * (0.85 + 0.3 * nc);
		c = mix(soil, leaf, plant);
		rough = mix(0.96, 0.8, plant);
	} else if (k == 7.0) {
		float s = 0.5 + 0.5 * cos(m.x / 0.3 * 6.2832);
		c *= (0.75 + 0.3 * s) * (0.85 + 0.25 * na) * (0.9 + 0.15 * nc);
		rough = 0.93;
	} else {
		c *= (0.78 + 0.35 * na) * (0.9 + 0.2 * nb) * (0.92 + 0.14 * nc);
		rough = 0.95;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	float px = max(fwidth(m.x), fwidth(m.y));
	float e = clamp(px * 0.8, 0.005, 0.08);
	float h0 = relief(m, k);
	float hx = relief(m + vec2(e, 0.0), k);
	float hy = relief(m + vec2(0.0, e), k);
	float fine = 1.0 / (1.0 + px * px * 400.0);
	NORMAL_MAP = normalize(vec3((h0 - hx) / e * fine, (h0 - hy) / e * fine, 1.0)) * 0.5 + 0.5;
}
